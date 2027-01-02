-- The target list at the arrow: every target the installed addons know right now (Sources.lua, SourcesAddons.lua),
-- with its distance. A click makes one the player's choice (the Dungeon Journal's entry follows its route instead);
-- "Automatic" gives the lead back to guide and quest. With more
-- than one way to plan, the list also switches who does it. The button under or above the arrow names what leads.
-- Shift-click on the arrow goes round the same targets one by one; a tooltip on the arrow tells which one is next.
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
    return " · " .. ns.DistanceText(yards)
end

local function Row(goal, checked)
    return {
        text = Short(goal.name or ns.MapName(goal.mapID) or "?") .. Distance(goal), checked = checked,
        func = function() -- the journal's entry follows its route, it keeps no place
            if goal.kind == "journal" then ns.Nav.FollowJournal() else ns.Nav.Choose(goal) end
        end,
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
    local route = choice == nil and ns.Journal.Leads() ~= nil
    local items = { {
        text = L["Automatic"] .. (automatic and automatic.name and ": " .. Short(automatic.name) or ""),
        checked = choice == nil and not route, func = function() ns.Nav.Release() end,
    } }
    local listed, any = false, false
    local groups = {}
    for _, group in ipairs(ns.Sources.Collect()) do
        groups[#groups + 1] = { text = group.title, title = true }
        for _, goal in ipairs(group.goals) do
            local checked = not listed and Same(choice, goal) or false
            if goal.kind == "journal" then checked = route end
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
-- Round all targets: what guide and quest lead to, the list, and a target of the player's that is on no list (a pin)
---------------------------------------------------------------------------

local STANDING = 40 -- yards: route addons call a target this close reached
local round -- the target the last Shift-click chose

local function Stops()
    local stops = {}
    local function Add(goal, title, more)
        if not (more and more.journal) then -- the route is a stop of its own, also at the guide's place
            for _, stop in ipairs(stops) do
                if Same(stop.goal, goal) then return end
            end
        end
        more = more or {}
        more.goal, more.title = goal, title
        stops[#stops + 1] = more
    end
    local guide = ns.Sources.Guide()
    local automatic = guide or ns.Sources.Quest()
    if automatic then Add(automatic, guide and "RestedXP" or L["Tracked quest"], { automatic = true }) end
    for _, group in ipairs(ns.Sources.Collect()) do
        for _, goal in ipairs(group.goals) do Add(goal, group.title, goal.kind == "journal" and { journal = true } or nil) end
    end
    local choice, last = ns.Nav.Choice(), ns.Nav.Last()
    if choice then Add(choice, L["Your target"], { own = true }) end
    if last then Add(last, L["Your target"], { own = true }) end
    return stops
end

-- The target the next Shift-click leads to { goal, title, automatic, journal, own }, its place in the round, how many
-- there are, and the player's own one that must not get lost on the way. No target when there is no other.
function TargetList.Next()
    local stops, choice = Stops(), ns.Nav.Choice()
    local route = choice == nil and ns.Journal.Leads() ~= nil
    local automatic = choice == nil and not route -- guide or quest lead
    local at = automatic and stops[1] and stops[1].automatic and 1 or 0
    -- a target one stands at is over as soon as it is chosen: the round goes on behind it
    local from = choice
    if not from and not route and round and (ns.DistanceTo(round.cont, round.x, round.y) or STANDING + 1) <= STANDING then from = round end
    local own
    for i, stop in ipairs(stops) do
        if stop.own and not own then own = stop.goal end
        if route and stop.journal then at = i end
        if from and Same(stop.goal, from) then at, from = i, nil end
    end
    if #stops == 0 then return end
    local n = at % #stops + 1
    if automatic and stops[n].automatic then n = n % #stops + 1 end -- it leads already
    if n == at and not automatic or automatic and stops[n].automatic then return end
    return stops[n], n, #stops, own
end

function TargetList.Cycle()
    local stop, _, _, own = TargetList.Next()
    if not stop then
        if ns.Nav.Choice() then ns.Say(L["There is no other target right now."]) else ns.Nav.Switch(true) end
        return
    end
    round = not (stop.automatic or stop.journal) and stop.goal or nil
    if stop.automatic then
        ns.Nav.Release(own)
    elseif stop.journal then
        ns.Nav.FollowJournal(own)
    else
        ns.Nav.Choose(stop.goal, own ~= stop.goal and own or nil)
    end
    TargetList.HintAnew()
end

---------------------------------------------------------------------------
-- The button at the arrow (a child of the arrow: same scale, opacity and visibility)
---------------------------------------------------------------------------

local LABELS = {
    journal = function() return "Forever Dungeon Journal" end,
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

---------------------------------------------------------------------------
-- The tooltip on the arrow. A locked arrow takes no mouse, so that clicks reach the world: we look where the mouse is.
---------------------------------------------------------------------------

local HINT_LOOK, HINT_REST, HINT_AGAIN = 0.1, 0.4, 1 -- seconds: between looks, until it shows, until it is told anew

function TargetList.ShowHint()
    local goal = ns.Nav.Current()
    GameTooltip:SetOwner(arrow, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:SetText(goal and Short(goal.name or ns.MapName(goal.mapID) or "?") .. Distance(goal) or L["Targets"], 1, 0.82, 0.45)
    local stop, n, count = TargetList.Next()
    if stop then
        local to = stop.goal
        GameTooltip:AddLine(L["Shift-left-click: next target"], 1, 1, 1)
        GameTooltip:AddDoubleLine(stop.title .. ": " .. Short(to.name or ns.MapName(to.mapID) or "?") .. Distance(to), n .. "/" .. count,
            1, 1, 1, 0.7, 0.7, 0.7)
    else
        GameTooltip:AddLine(L["There is no other target right now."], 0.7, 0.7, 0.7)
    end
    GameTooltip:Show()
end

local hint = CreateFrame("Frame", nil, arrow)
TargetList.hint = hint
local hinted, rest, age, look = false, 0, 0, 0

local function HintUp()
    return GameTooltip:IsShown() and GameTooltip:GetOwner() == arrow
end

local function HideHint()
    if hinted and HintUp() then GameTooltip:Hide() end
    hinted, rest = false, 0
end

-- The mouse is on the arrow, with no window in between and not turning the camera.
local function Pointed()
    if not arrow:IsMouseOver() or IsMouselooking and IsMouselooking() then return false end
    local foci = GetMouseFoci and GetMouseFoci()
    local top = type(foci) == "table" and ns.CanAccess(foci) and foci[1] or nil
    return top == nil or top == arrow or top == WorldFrame or top == UIParent
end

hint:SetScript("OnUpdate", function(_, elapsed) -- lint:ignore (ten looks a second, only while the arrow is shown)
    look = look + elapsed
    if look < HINT_LOOK then return end
    local passed, shift = look, IsShiftKeyDown()
    look = 0
    if not Pointed() or InCombatLockdown() and not shift then
        HideHint()
        return
    end
    rest, age = rest + passed, age + passed
    local show
    if hinted and HintUp() then
        show = age >= HINT_AGAIN
    else -- somebody else's tooltip stays, unless Shift asks for ours
        show = shift or not hinted and rest >= HINT_REST and not GameTooltip:IsShown()
    end
    if show then
        hinted, age = true, 0
        TargetList.ShowHint()
    end
end)
hint:SetScript("OnHide", HideHint)

-- After a click the tooltip tells the next one at once.
function TargetList.HintAnew()
    if hinted and HintUp() then TargetList.ShowHint() end
end

-- anchor: the frame the list hangs under; without one, the place of the arrow.
function TargetList.Open(anchor)
    if not ns.NavigationOn() then
        ns.Say(L["The navigation is off. Switch it on under Navigation > Targets & route or with /bnav setup."])
        return
    end
    Kit.OpenMenu(anchor or button, TargetList.Items())
    opened = anchor == nil or anchor == button
end

ns.RegisterRefresh(function()
    if not ns.db then return end
    button:SetShown(ns.NavigationOn() and ns.db.nav.listButton ~= "OFF")
    Dock()
end)
