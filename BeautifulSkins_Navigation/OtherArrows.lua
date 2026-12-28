-- "Skins only": the arrows other addons have on the screen, and which of them the player does not want to see
-- (db.hiddenArrows[key] = true; the setup window and the options list them). Only while the navigation is off: with it on,
-- ours replaces them anyway. Each goes the way its addon offers, the addon keeps working and gets its setting back
-- (Held.lua): RestedXP's is made invisible (GuideArrow.lua), ShortestPathForever's through its API and PathLab's by its
-- option (Nav.lua ApplyHolds), GearQuest's by its option "hide the guide arrow".
-- Not here: arrows that only come when the player asks an addon for the way and that have a close button of their own.
local _, ns = ...

local Try = ns.Try

local OtherArrows = {}
ns.OtherArrows = OtherArrows

local function GearQuest()
    local gq = rawget(_G, "GearQuest")
    local guide = type(gq) == "table" and gq.Guide
    return type(guide) == "table" and type(guide.Apply) == "function" and guide or nil
end

local function SetGearQuest(key, value)
    GearQuestForeverDB.settings[key] = value
    local guide = GearQuest()
    Try(guide.Apply, guide)
end

ns.Held.Register("GEARQUEST", {
    db = function()
        local db = rawget(_G, "GearQuestForeverDB")
        return ns.loggedIn and GearQuest() and type(db) == "table" and db.settings
    end,
    get = function(key) return GearQuestForeverDB.settings[key] end,
    set = SetGearQuest,
    unset = SetGearQuest,
})

-- own(): the addon would show its arrow, going by the player's setting there. RestedXP's is always offered, it is the one
-- that leads through the guide: off() = switched off in RestedXP, on() = switch it on there.
local ARROWS = {
    { key = "RXP", title = "RestedXP", available = function() return ns.GuideArrow.Available() end,
        own = function() return true end, off = ns.GuideArrow.SwitchedOff, on = ns.GuideArrow.SwitchOn },
    { key = "SPF", title = "ShortestPathForever", available = function() return ns.SPF.CanHideArrow() end,
        own = function() return ns.Held.Theirs("SPF", "arrow") ~= false end },
    { key = "PATHLAB", title = "PathLab", available = function() return ns.Engines.PATHLAB.Available() end,
        own = function() return ns.Held.Theirs("PATHLAB", "arrowPlace") ~= "off" end },
    { key = "GEARQUEST", title = "GearQuest", available = function() return GearQuest() ~= nil end,
        own = function() return ns.Held.Theirs("GEARQUEST", "hideGuideArrow") ~= true end },
}
OtherArrows.ALL = ARROWS

-- The player wants this arrow gone, and nobody else replaces it.
function OtherArrows.Hidden(key)
    return ns.db ~= nil and not ns.NavigationOn() and ns.db.hiddenArrows[key] == true
end

-- An arrow the player switched off in its addon is not offered.
function OtherArrows.Found(entry)
    return entry.available() and (ns.db.hiddenArrows[entry.key] == true or entry.own()) and true or false
end

function OtherArrows.List()
    local list = {}
    for _, entry in ipairs(ARROWS) do
        if OtherArrows.Found(entry) then list[#list + 1] = entry end
    end
    return list
end

local function Entry(key)
    for _, entry in ipairs(ARROWS) do
        if entry.key == key then return entry end
    end
end

function OtherArrows.IsShown(key)
    local off = Entry(key).off
    return ns.db.hiddenArrows[key] ~= true and not (off and off())
end

-- The caller applies it (ns.Nav.OnOptionChanged).
function OtherArrows.SetShown(key, shown)
    ns.db.hiddenArrows[key] = not shown and true or nil
    local on = Entry(key).on
    if shown and on then on() end
end

-- From Nav.lua, with the settings of the route addons.
function OtherArrows.Sync()
    ns.Held.Apply("GEARQUEST", OtherArrows.Hidden("GEARQUEST") and { hideGuideArrow = true } or {})
end
