-- The target list at the arrow: every target the installed addons know right now (Sources.lua, SourcesAddons.lua),
-- with its distance. A click makes one the player's choice; "Automatic" gives the lead back to guide and quest. With more
-- than one way to plan, the list also switches who does it. The button under or above the arrow names what leads.
local _, ns = ...
local L = ns.L

local Kit = ns.Kit

local MAX_NAME = 34 -- characters of a name; the menu has a fixed greatest width
local SAME = 2 -- yards
local WIDTH, HEIGHT, GAP = 170, 22, 6
local HOVER_LOOK = 0.1

local TargetList = {}
ns.TargetList = TargetList

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------

-- Cuts at a whole character (UTF-8).
local function Short(name)
    local count, last = 0, 0
    for at, char in name:gmatch("()([%z\1-\127\194-\244][\128-\191]*)") do
        count, last = count + 1, at + #char - 1
        if count == MAX_NAME and last < #name then return name:sub(1, last) .. "..." end
    end
    return name
end

local function Distance(goal)
    local yards = ns.DistanceTo(goal.cont, goal.x, goal.y)
    if not yards then return "" end -- another continent
    local unit = ns.db.nav.unit
    return (" · %d %s"):format(math.floor(ns.ToUnit(yards, unit)), unit == "yd" and "yd" or "m")
end

local function Row(goal, checked)
    return {
        text = Short(goal.name or ns.MapName(goal.mapID) or "?") .. Distance(goal), checked = checked,
        func = function() ns.Nav.Choose(goal) end,
    }
end

local function Same(a, b)
    return a and b and ns.SamePlace(a, b, SAME) and (a.name == b.name or a.source == b.source)
end

local function AddRouters(items)
    local current, usable = ns.Engines.Current(), {}
    for _, key in ipairs(ns.Engines.ORDER) do
        if ns.Engines[key].Available() then usable[#usable + 1] = ns.Engines[key] end
    end
    if #usable < 2 then return end
    items[#items + 1] = { text = L["Who plans the way"], title = true }
    for _, engine in ipairs(usable) do
        items[#items + 1] = { text = engine.title, checked = engine == current, func = function()
            ns.db.nav.router = engine.key
            ns.Nav.OnOptionChanged()
        end }
    end
end

-- The rows for Kit.OpenMenu.
function TargetList.Items()
    local choice, last = ns.Nav.Choice(), ns.Nav.Last()
    local automatic = ns.Sources.Guide() or ns.Sources.Quest()
    local items = { {
        text = L["Automatic"] .. (automatic and automatic.name and ": " .. Short(automatic.name) or ""),
        checked = choice == nil, func = function() ns.Nav.Release() end,
    } }
    local listed, any = false, false
    local groups = {}
    for _, group in ipairs(ns.Sources.Collect()) do
        groups[#groups + 1] = { text = group.title, title = true }
        for _, goal in ipairs(group.goals) do
            local checked = not listed and Same(choice, goal) or false
            listed, any = listed or checked, true
            groups[#groups + 1] = Row(goal, checked)
        end
    end
    -- a pin, a journey started elsewhere, or a target that is no longer offered
    if choice and not listed then
        items[#items + 1] = { text = L["Your target"], title = true }
        items[#items + 1] = Row(choice, true)
        any = true
    end
    if last then
        items[#items + 1] = { text = L["Last target"], title = true }
        items[#items + 1] = Row(last, false)
        any = true
    end
    for _, row in ipairs(groups) do items[#items + 1] = row end
    if not any then items[#items + 1] = { text = L["No targets right now."], disabled = true } end
    AddRouters(items)
    items.sections = true
    return items
end

---------------------------------------------------------------------------
-- The button at the arrow (a child of the arrow: same scale, opacity and visibility)
---------------------------------------------------------------------------

local LABELS = {
    guide = function() return "RestedXP" end,
    quest = function() return L["Tracked quest"] end,
    corpse = function() return L["Your corpse"] end,
    choice = function() return L["Your target"] end,
}

-- What leads right now, in one or two words.
function TargetList.Label()
    local _, kind = ns.Nav.Current()
    return LABELS[kind] and LABELS[kind]() or L["Targets"]
end

local arrow = ns.Arrow.frame

local button = Kit.Button(arrow, WIDTH, "", function(self)
    GameTooltip:Hide()
    TargetList.Open(self)
end, HEIGHT)
TargetList.button = button
button.label:SetPoint("RIGHT", -20, 0)
button.down = Kit.Glyph(button, "down", 12, "accent")
button.down:SetPoint("RIGHT", -6, 0)
button:Hide()
Kit.Tooltip(button, { L["Target list"], L["Click: choose where the arrow leads"] })

-- nav.listSide: under the arrow or above it. Above, the arrow keeps room for the button at the top of the screen.
local function Dock()
    local above = ns.db.nav.listSide == "TOP"
    button:ClearAllPoints()
    if above then
        button:SetPoint("BOTTOM", arrow, "TOP", 0, GAP)
    else
        button:SetPoint("TOP", arrow, "BOTTOM", 0, -GAP)
    end
    arrow:SetClampRectInsets(0, 0, above and button:IsShown() and GAP + HEIGHT or 0, 0)
end

-- The list is open and hangs at the button.
local opened = false
local function ListOpen()
    local menu = opened and rawget(_G, ns.host.name .. "Menu")
    opened = type(menu) == "table" and menu:IsShown() or false
    return opened
end

local wait = 0
button:SetScript("OnUpdate", function(self, elapsed) -- lint:ignore (ten looks a second, only while the arrow is shown)
    wait = wait + elapsed
    if wait < HOVER_LOOK then return end
    wait = 0
    local label = TargetList.Label()
    if label ~= self.shownLabel then
        self.shownLabel = label
        self:SetLabel(label)
    end
    local alpha = (ns.db.nav.listButton ~= "HOVER" or self:IsMouseOver() or ListOpen()) and 1 or 0
    if self:GetAlpha() ~= alpha then self:SetAlpha(alpha) end
end)

-- anchor: the frame the list hangs under; without one, the place of the arrow.
function TargetList.Open(anchor)
    if not ns.db or ns.db.nav.showArrow == false then
        ns.Say(L["The arrow is switched off (Navigation > Targets & route)."])
        return
    end
    Kit.OpenMenu(anchor or button, TargetList.Items())
    opened = anchor == nil or anchor == button
end

ns.RegisterRefresh(function()
    if not ns.db then return end
    button:SetShown(ns.db.nav.showArrow ~= false and ns.db.nav.listButton ~= "OFF")
    Dock()
end)
