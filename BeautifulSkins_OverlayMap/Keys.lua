-- Keys of the overlay map: what the bindings call (Bindings.xml), and the option row that hears a key and binds it. Changing
-- bindings is not allowed in combat.
local _, ns = ...
local L = ns.L

local Keys = { heard = { down = 0, up = 0, downCombat = 0, upCombat = 0, lost = 0, lasted = 0 } }
ns.Keys = Keys

---------------------------------------------------------------------------
-- Pressed and released
---------------------------------------------------------------------------

local since = 0
local told = false
local seenDown = {} -- [held | whole] = the game has reported the key as down since it was pressed

local function Count(state, was)
    local heard, combat = Keys.heard, InCombatLockdown() and 1 or 0
    if state == "up" then
        heard.up, heard.upCombat = heard.up + 1, heard.upCombat + combat
        if was then heard.lasted = GetTime() - since end
    else
        if was then heard.lost = heard.lost + 1 end
        heard.down, heard.downCombat, since = heard.down + 1, heard.downCombat + combat, GetTime()
    end
end

-- which: hold | toggle | whole; state: "down" | "up" (toggle only hears "down").
function BeautifulSkins_OverlayKey(which, state)
    if not ns.db then return end
    local W = ns.Window
    if state == "up" then -- counts even when the map was switched off in between
        local field = which == "whole" and "whole" or "held"
        Count(state, W[field])
        W[field] = false
        return W.Apply()
    end
    if not ns.On() then
        if not told then
            told = true
            ns.Say(ns.HasRouter() and L["The overlay map is off. Switch it on with /boverlay on or in the options."]
                or L["The overlay map needs PathLab or ShortestPathForever."])
        end
        return
    end
    if which == "toggle" then return W.Toggle() end
    local field = which == "whole" and "whole" or "held"
    Count(state, W[field])
    W[field] = true
    seenDown[field] = nil
    W.Apply()
end

local COMMAND = { held = "BSKINS_OVERLAY_HOLD", whole = "BSKINS_OVERLAY_WHOLE" }
local BUTTON = { BUTTON1 = "LeftButton", BUTTON2 = "RightButton", BUTTON3 = "MiddleButton" }

local function Down(command)
    for _, key in ipairs({ GetBindingKey(command) }) do
        local base = key:match("([^%-]+)$") or "-" -- without ALT-, CTRL-, SHIFT-
        local button = base:match("^BUTTON(%d+)$")
        if button then
            if IsMouseButtonDown(BUTTON[base] or "Button" .. button) then return true end
        elseif IsKeyDown(base) then
            return true
        end
    end
    return false
end

-- The game may lose the release of a held key (another window in front, a loading screen). Only a key it has reported as
-- down since the press is believed to be up again: some keys it may never report.
function Keys.Check()
    local W = ns.Window
    for field, command in pairs(COMMAND) do
        if W[field] then
            if Down(command) then
                seenDown[field] = true
            elseif seenDown[field] then
                Keys.heard.lost = Keys.heard.lost + 1
                W[field] = false
                W.Apply()
            end
        end
    end
end

---------------------------------------------------------------------------
-- Binding a key
---------------------------------------------------------------------------

local MODIFIERS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, LMETA = true,
    RMETA = true, UNKNOWN = true }
local MOUSE = { MiddleButton = "BUTTON3" } -- the others are Button4 and up

local function KeyText(command)
    local key = GetBindingKey(command)
    if not key then return L["No key"] end
    return type(GetBindingText) == "function" and GetBindingText(key) or key
end

local function Save()
    SaveBindings(GetCurrentBindingSet())
end

local function Unbind(command, but)
    local list = { GetBindingKey(command) }
    for _, key in ipairs(list) do
        if key ~= but then SetBinding(key) end
    end
end

-- Another row may have lost its key, and the note about keys may be out of date.
function ns.RereadPage()
    local _, form = ns.host.Options.Current()
    if form then form:Refresh() end
end

local function Bind(command, key, done)
    local function Now()
        if InCombatLockdown() then return ns.Say(L["Keys cannot be changed in combat."]) end
        if SetBinding(key, command) then
            Unbind(command, key)
            Save()
        else
            ns.Say(L["The game does not take this key."])
        end
        done()
    end
    local other = GetBindingAction(key)
    if type(other) == "string" and other ~= "" and other ~= command then
        local name = type(GetBindingName) == "function" and GetBindingName(other) or other
        ns.host.Confirm("overlayKey", L["%s is already bound to \"%s\". Use it for the overlay map instead?"]:format(key, name), Now)
    else
        Now()
    end
end

-- Hears one key or mouse button over the whole screen. Made when first needed.
local listener
local function StopListening()
    if not listener then return end
    listener:Hide()
    local done = listener.done
    listener.command, listener.done = nil, nil
    if done then done() end
end

local function Heard(key)
    local command, done = listener.command, listener.done
    StopListening()
    if not command or key == "ESCAPE" then return end
    local prefix = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "")
    Bind(command, prefix .. key, done)
end

local function Listen(command, done)
    if InCombatLockdown() then return ns.Say(L["Keys cannot be changed in combat."]) end
    StopListening()
    if not listener then
        listener = CreateFrame("Frame", nil, UIParent)
        listener:Hide()
        listener:SetAllPoints(UIParent)
        listener:SetFrameStrata("FULLSCREEN_DIALOG")
        listener:EnableMouse(true)
        listener:EnableKeyboard(true)
        listener:SetScript("OnKeyDown", function(_, key)
            if not MODIFIERS[key] then Heard(key) end
        end)
        listener:SetScript("OnMouseDown", function(_, button)
            if button == "LeftButton" or button == "RightButton" then return StopListening() end
            Heard(MOUSE[button] or button:upper())
        end)
        listener:RegisterEvent("PLAYER_REGEN_DISABLED")
        listener:SetScript("OnEvent", StopListening)
        Keys.listener = listener
    end
    listener.command, listener.done = command, done
    listener:Show()
    return true
end

-- An option row: the label, and a button with the bound key. Click and press a key; right-click takes the key away.
function Keys.Row(command, text, tip)
    return {
        type = "custom", height = 44,
        build = function(parent)
            local row
            local function Show() row.control:SetLabel(KeyText(command)) end
            local function Changed()
                Show()
                ns.RereadPage()
            end
            row = ns.Kit.ButtonRow(parent, "", function()
                if not ns.On() then return ns.Say(L["Switch the overlay map on first."]) end
                if Listen(command, Changed) then row.control:SetLabel(L["Press a key ..."]) end
            end, L[tip] .. "\n\n" .. L["Click, then press a key or a mouse button; Escape cancels. Right-click removes the key."], L[text])
            row:SetAllPoints(parent)
            row.control:HookScript("OnMouseUp", function(_, button)
                if button ~= "RightButton" then return end
                if InCombatLockdown() then return ns.Say(L["Keys cannot be changed in combat."]) end
                Unbind(command)
                Save()
                Changed()
            end)
            row.control:HookScript("OnHide", StopListening)
            row.Update = Show
            return row
        end,
    }
end
