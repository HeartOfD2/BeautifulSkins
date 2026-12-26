-- RestedXP's windows in EllesmereUI's Unlock Mode: each free window gets a mover there and is dragged like EllesmereUI's own
-- elements. RestedXP stays the only owner of the places: after a move it saves them itself (SaveFramePositions), and
-- closing the mode without saving puts every window back exactly where it was. Windows our skin docks to the guide window
-- (guide.lockBoxes, guide.dockParty) have no mover of their own, they follow the guide window.
-- Without EllesmereUI nothing happens here (ns.Env.AddMovers).
local _, ns = ...
local L = ns.L
local K = ns.GuideSkin.Kit
local PS = ns.PartySkin
local Rxp = ns.Rxp

local NEAR = 0.5 -- a window this close to its place (UIParent units) is not touched

local before = {} -- frame -> its anchors when the mode opened

-- RXP keeps its movable windows by name; some entries are widgets that hold their frame.
local function Window(name)
    local rxp = Rxp()
    local frames = rxp and rxp.enabledFrames
    local entry = type(frames) == "table" and frames[name]
    if type(entry) ~= "table" then return nil end
    local frame = type(entry.frame) == "table" and entry.frame or entry
    return type(frame.GetNumPoints) == "function" and frame or nil
end

local function Option(key)
    local guide = ns.db and ns.db.guide
    return guide ~= nil and guide[key] ~= false
end

local function BoxDocked() return K.Wanted() and Option("lockBoxes") end
local function PartyDocked() return K.Wanted() and Option("dockParty") end

local function Save()
    local rxp = Rxp()
    local settings = rxp and rxp.settings
    if type(settings) == "table" and type(settings.SaveFramePositions) == "function" then
        pcall(settings.SaveFramePositions, settings)
    end
end

-- Runs fn now, or after combat when the client protects the frame (secure buttons are anchored to the guide window).
local function Free(frame, fn)
    if InCombatLockdown() and frame:IsProtected() then ns.Queue(fn) else fn() end
end

local function Place(name, x, y)
    local frame = Window(name)
    if not frame then return end
    Free(frame, function()
        local ratio = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local cx, cy = frame:GetCenter()
        local dx = cx and cx * ratio - UIParent:GetWidth() / 2 - x
        local dy = cy and cy * ratio - UIParent:GetHeight() / 2 - y
        if not dx or math.abs(dx) > NEAR or math.abs(dy) > NEAR then
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", UIParent, "CENTER", x / ratio, y / ratio)
        end
        if name == "RXPFrame" then ns.GuideSkin.HoldWindow() end
        Save()
    end)
end

local WINDOWS = {
    { name = "RXPFrame", label = L["Guide window"], hidden = function() return false end },
    { name = "arrowFrame", label = L["RestedXP's arrow"], hidden = function()
        local profile = ns.RxpProfile()
        return profile ~= nil and profile.disableArrow == true
    end },
    { name = "activeItemFrame", label = L["Active items"], hidden = BoxDocked },
    { name = "activeTargetFrame", label = L["Active targets"], hidden = BoxDocked },
    { name = PS.NAME, label = L["Party steps"], hidden = PartyDocked },
    { name = "levelSplits", label = L["Level splits"], hidden = function() return not Window("levelSplits"):IsShown() end },
}

local function Session(active, saved)
    if active then
        wipe(before)
        for _, window in ipairs(WINDOWS) do
            local frame = Window(window.name)
            if frame and not window.hidden() then
                local points = {}
                for i = 1, frame:GetNumPoints() do points[i] = { frame:GetPoint(i) } end
                before[frame] = points
            end
        end
        return
    end
    for frame, points in pairs(before) do
        if not saved and #points > 0 then
            Free(frame, function()
                frame:ClearAllPoints()
                for _, p in ipairs(points) do frame:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
                Save()
            end)
        end
    end
    wipe(before)
end

ns.OnLoaded(function()
    local movers = {}
    for i, window in ipairs(WINDOWS) do
        movers[i] = {
            key = "BeautifulRXP_" .. window.name, label = window.label, hidden = window.hidden,
            frame = function() return Window(window.name) end,
            place = function(x, y) Place(window.name, x, y) end,
        }
    end
    ns.UnlockMode = { active = ns.Env.AddMovers("RestedXP", movers, Session) }
end)
