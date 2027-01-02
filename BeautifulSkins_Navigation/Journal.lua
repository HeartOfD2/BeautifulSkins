-- The running route of Forever Dungeon Journal (ForeverDungeonJournal 4.0.3, a foreign addon, only read): the spot its
-- arrow shows is a target that follows every step of the route. Rank and hand-over: Nav.lua. Its own arrow goes
-- invisible in JournalArrow.lua.
--   WaypointArrowTarget() answers spot, source (the dungeon's name, "manual" or "corpse"); spot.x / .y are 0-1 on spot.mapID.
--   A route the player starts is a new wish: post-hooks on StartRoute, FollowChainArrow and ToggleQuestTracking (a quest
--   chain) tell it. A step, another wing of the same route and the state after a login are none.
--   A route the player switched away from stays given away (db.journalReleased, per character) until a new one starts or
--   they take it back; while there is nothing else to point at, it leads anyway.
local _, ns = ...

local Try = ns.Try

local Journal = {}
ns.Journal = Journal

local function IsNum(v) return ns.CanAccess(v) and type(v) == "number" end

local function Fdj()
    local fdj = rawget(_G, "ForeverDungeonJournal_NS")
    return type(fdj) == "table" and fdj or nil
end

function Journal.Installed()
    return Fdj() ~= nil
end

-- We follow the route and hide its arrow: navigation and our option on.
function Journal.On()
    return ns.NavigationOn() and ns.db.nav.journal ~= false
end

-- Its label is "Name — floor — ...": the name alone.
local function SpotName(spot)
    local label = spot.label
    if not (ns.CanAccess(label) and type(label) == "string" and label ~= "") then return end
    local name = label:match("^(.-)%s+\226\128\148") or label
    return name ~= "" and name or nil
end

-- What FDJ's arrow shows: the goal (nil: nothing, or a place we cannot point at), its source, and whether there is a spot.
function Journal.Read()
    local fdj = Fdj()
    if not (fdj and type(fdj.WaypointArrowTarget) == "function") then return end
    local spot, source = Try(fdj.WaypointArrowTarget)
    if type(spot) ~= "table" then return end
    local mapID, x, y = spot.map or spot.mapID or spot.uiMapID, spot.x, spot.y
    if not (IsNum(x) and IsNum(y)) then return nil, source, true end
    if x > 1 or y > 1 then x, y = x / 100, y / 100 end
    return ns.MakeGoal(mapID, x, y, SpotName(spot) or ns.MapName(mapID)), source, true
end

-- FDJ's arrow frame, once it has built it.
function Journal.Arrow()
    local frame = rawget(_G, "ForeverDungeonJournalArrow")
    return type(frame) == "table" and frame or nil
end

-- The step of the route ours is to follow, given away or not. Nothing for FDJ's corpse arrow (ours has its own), and
-- while FDJ keeps its arrow away (fdjHidden, in dungeons).
function Journal.Step()
    if not Journal.On() then return end
    local goal, source = Journal.Read()
    if not goal or source == "corpse" then return end
    local arrow = Journal.Arrow()
    if arrow and arrow.fdjHidden then return end
    goal.kind, goal.hold, goal.source = "journal", true, "FDJ"
    return goal
end

-- FDJ shows a place that we cannot point at: its arrow is better than none.
function Journal.Blind()
    local goal, source, spot = Journal.Read()
    return spot == true and goal == nil and source ~= "corpse"
end

---------------------------------------------------------------------------
-- Given away
---------------------------------------------------------------------------

local function Guid()
    local guid = UnitGUID("player")
    if ns.CanAccess(guid) and type(guid) == "string" then return guid end
end

function Journal.Released()
    local guid = Guid()
    return guid ~= nil and ns.db.journalReleased[guid] == true
end

function Journal.SetReleased(on)
    local guid = Guid()
    if guid then ns.db.journalReleased[guid] = on or nil end
end

-- The step that leads, below the player's own choice. Given away, it still leads while neither guide nor quest has a
-- target: else FDJ's own arrow would come back.
function Journal.Leads()
    local step = Journal.Step()
    if step and (not Journal.Released() or not (ns.Sources.Guide() or ns.Sources.Quest())) then return step end
end

---------------------------------------------------------------------------
-- A new route
---------------------------------------------------------------------------

local function Started()
    if not ns.db then return end
    if Journal.On() then ns.Nav.FollowJournal() else Journal.SetReleased(false) end
end

local function Tracked(name)
    local saved = rawget(_G, "ForeverDungeonJournalCharacterDB")
    local list = type(saved) == "table" and saved.trackedDungeons
    if type(list) ~= "table" then return false end
    for _, tracked in ipairs(list) do
        if tracked == name then return true end
    end
    return false
end

local HOOKS = {
    StartRoute = function(fdj, name)
        if type(fdj.IsRouteOn) == "function" and Try(fdj.IsRouteOn, name) then Started() end
    end,
    FollowChainArrow = function() Started() end,
    -- tracking a quest chain follows it; a dungeon only tracked shows no arrow
    ToggleQuestTracking = function(fdj, name)
        local page = type(fdj.DB) == "table" and name ~= nil and fdj.DB[name]
        if type(page) == "table" and page.questChainPage and page.noArrow ~= true and Tracked(name) then Started() end
    end,
}

local hooked = {}
local function Connect()
    local fdj = Fdj()
    if not fdj then return end
    for name, handler in pairs(HOOKS) do
        if not hooked[name] and type(fdj[name]) == "function" then
            hooked[name] = true
            hooksecurefunc(fdj, name, function(arg) Try(handler, fdj, arg) end)
        end
    end
end

ns.OnLoaded(Connect)
ns.RegisterRefresh(Connect)
