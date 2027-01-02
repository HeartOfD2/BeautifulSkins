-- Forever Dungeon Journal's golden arrow (frame ForeverDungeonJournalArrow): invisible while ours does its job, as
-- RestedXP's (GuideArrow.lua). The journal flies only with a shown arrow (RouteAuto.lua, fdjHidden is not ours to touch)
-- and docks its step list only under one with an alpha of its own above 0.05 (TrackerDockTick). So the frame is neither
-- hidden nor faded: it moves under a holder of ours with alpha 0, which takes all it draws out of sight, and it takes no
-- mouse. Its buttons that nothing else stands in for (next spawn, skip now, share the skip, use the quest item) stay
-- visible and usable. The list, the boxes around it and the flights go on as before.
local _, ns = ...

local JournalArrow = {}
ns.JournalArrow = JournalArrow

local BUTTONS = { "nextSpawn", "skipNow", "shareSkip", "fdjItem" }

local covered = true -- our arrow has a target, or had until a moment ago (GuideArrow.Cover)
local holder
local moved -- { frame, parent } while the frame is under the holder
local muted = setmetatable({}, { __mode = "k" }) -- [part of the arrow] = true: we took its mouse
local lifted = setmetatable({}, { __mode = "k" }) -- [button] = true: it stays visible
local hooked = false

local function Wanted()
    return covered and ns.Journal.On() and not ns.Journal.Blind()
end

-- The frame's mouse comes back with every redraw after a dungeon, a flight or an error.
local function HookMouse(frame)
    if hooked then return end
    hooked = true
    hooksecurefunc(frame, "EnableMouse", function(self, enable)
        if moved and moved.frame == self and enable then self:EnableMouse(false) end
    end)
end

local function Lift(button, on)
    if type(button.SetIgnoreParentAlpha) ~= "function" then return end
    if on == (lifted[button] == true) then return end
    lifted[button] = on or nil
    button:SetIgnoreParentAlpha(on)
end

local function Reparent(frame, parent)
    local strata, level = frame:GetFrameStrata(), frame:GetFrameLevel()
    frame:SetParent(parent)
    frame:SetFrameStrata(strata)
    frame:SetFrameLevel(level)
end

local function Hide(frame)
    if not holder then
        holder = CreateFrame("Frame", nil, UIParent)
        holder:SetAllPoints(UIParent)
        holder:SetAlpha(0)
    end
    if not moved then moved = { frame = frame, parent = frame:GetParent() or UIParent } end
    HookMouse(frame)
    if frame:GetParent() ~= holder then Reparent(frame, holder) end
    if frame:IsMouseEnabled() then frame:EnableMouse(false) end
    local keep = {}
    for _, key in ipairs(BUTTONS) do
        local button = frame[key]
        if type(button) == "table" then
            keep[button] = true
            Lift(button, not frame.fdjHidden) -- in a dungeon the journal hides all of it
        end
    end
    for _, part in ipairs({ frame:GetChildren() }) do -- some are made only when first needed
        if not keep[part] and part.IsMouseEnabled and part:IsMouseEnabled() then
            muted[part] = true
            part:EnableMouse(false)
        end
    end
end

local function Restore()
    local frame, parent = moved.frame, moved.parent
    moved = nil
    Reparent(frame, parent)
    frame:EnableMouse(not frame.fdjHidden)
    for part in pairs(muted) do
        muted[part] = nil
        part:EnableMouse(true)
    end
    for button in pairs(lifted) do Lift(button, false) end
end

-- Five times a second (Nav.lua) and after an option: shown = our arrow has a target (nil: as before).
function JournalArrow.Sync(shown)
    if shown ~= nil then covered = shown end
    if not ns.db then return end
    local hide = (moved ~= nil or ns.Journal.Installed()) and Wanted()
    local frame = moved and moved.frame or ns.Journal.Arrow()
    if not frame or not (hide or moved) then return end
    if InCombatLockdown() and frame.IsProtected and frame:IsProtected() then return end -- not one today
    if hide then Hide(frame) else Restore() end
end

-- /bnav debug
function JournalArrow.State()
    return moved ~= nil
end
