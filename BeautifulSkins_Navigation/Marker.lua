-- The game's one waypoint and its tracking. Two jobs:
-- 1. Without ShortestPathForever (which writes its bends itself) the next point of the way is also set as the game's
--    waypoint: the marker in the world, Waypoint UI and the map show it then. The arrow never reads it.
-- 2. A waypoint that neither we nor a route or guide addon set is a pin of the player, and becomes their target.
local _, ns = ...
local L = ns.L

local Try = ns.Try

local MOVE = 2 -- yards the point has to move before the waypoint is written again
local GAP = 1 -- seconds between two writes
local NEAR = 30 -- yards: the game removes a waypoint one reaches; it is not set again from this close

-- Files whose waypoints are no wish of the player: guides and routers that write them on their own.
local WRITERS = { "RXPGuides", "ShortestPathForever", "Pathlab" }

local Marker = {}
ns.Marker = Marker

local own -- the world point of the waypoint we set (or found where we wanted one)
local lastWrite = -GAP
local quiet = 0 -- > 0 while we (or something we called) write
local judging = false

local ArrowOn = ns.NavigationOn

-- Calls fn; whatever it does to the waypoint counts as ours.
function Marker.Quietly(fn, ...)
    quiet = quiet + 1
    Try(fn, ...)
    quiet = quiet - 1
end

-- The game's waypoint as a world point, or nothing.
local function OnMap()
    local mapID, mx, my = ns.ReadWaypoint()
    return mapID and ns.MakeGoal(mapID, mx, my) or nil
end

local function Track()
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
        Marker.Quietly(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
    end
end

-- Any waypoint of the game, whoever set it.
function Marker.Clear()
    own = nil
    if C_Map and C_Map.HasUserWaypoint and C_Map.ClearUserWaypoint and Try(C_Map.HasUserWaypoint) then
        Marker.Quietly(C_Map.ClearUserWaypoint)
    end
end

-- Ours, if it still stands.
function Marker.Drop()
    if not own then return end
    local now = OnMap()
    if now and ns.SamePlace(now, own, MOVE) then Marker.Clear() end
    own = nil
end

-- Puts the waypoint at a world point.
function Marker.Set(point)
    if judging or ns.InInstance() then return end
    local now = OnMap()
    if now and ns.SamePlace(now, point, MOVE) then
        own = point
        return
    end
    if own and ns.SamePlace(own, point, MOVE) and not now and (ns.DistanceTo(point.cont, point.x, point.y) or 0) < NEAR then
        return
    end
    if GetTime() - lastWrite < GAP then return end
    local mapID, mx, my = point.mapID, point.mx, point.my
    if not mapID then mapID, mx, my = ns.ZonePos(point.cont, point.x, point.y) end
    if not (mapID and UiMapPoint and C_Map.SetUserWaypoint) then return end
    if C_Map.CanSetUserWaypointOnMap and not Try(C_Map.CanSetUserWaypointOnMap, mapID) then return end
    lastWrite = GetTime()
    own = point
    Marker.Quietly(function() C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, mx, my)) end)
    Track()
end

---------------------------------------------------------------------------
-- Who else writes it
---------------------------------------------------------------------------

-- The guide or router whose code makes this call, or nothing (the player, the game, any other addon). Second result:
-- Waypoint UI passes it on (it writes and clears SPF's bends for SPF, also a moment later).
local function Writer()
    local stack = debugstack and debugstack(3, 14, 0) or ""
    if not ns.CanAccess(stack) or type(stack) ~= "string" then return end
    local passedOn = stack:find("AddOns[/\\]WaypointUI[/\\]") ~= nil
    for _, name in ipairs(WRITERS) do
        if stack:find("AddOns[/\\]" .. name .. "[/\\]") then return name, passedOn end
    end
    return nil, passedOn
end

-- One frame after a foreign write: is there a new pin of the player?
local function Judge()
    judging = false
    if not ArrowOn() then return end
    local pin = OnMap()
    if not pin or own and ns.SamePlace(pin, own, MOVE) or ns.SPF.Bend() then return end
    if ns.Engines.Current().key == "SPF" and ns.SPF.Get("mapPinRoutes") == true then return end -- SPF goes there itself
    pin.kind, pin.name = "pin", ns.MapName(pin.mapID) or L["Map pin"]
    ns.Nav.Choose(pin)
end

local function OnSet()
    if quiet > 0 or not ArrowOn() then return end
    local writer, passedOn = Writer()
    if writer ~= "ShortestPathForever" and not passedOn then ns.SPF.OnForeignWaypoint() end
    if writer or judging then return end
    judging = true
    C_Timer.After(0, function() Try(Judge) end)
end

local function OnClear()
    if quiet > 0 or not ArrowOn() then return end
    local writer, passedOn = Writer()
    if writer ~= "ShortestPathForever" and not passedOn then ns.SPF.OnForeignWaypoint() end
    if not writer then ns.Nav.PinRemoved() end
end

-- A quest is tracked. RestedXP does that for the quest of its step whenever that updates, and takes the tracking from the
-- waypoint: SPF would read it as a click of the player and stop marking its way. Put back in the same frame, before
-- anybody reads the event. Any other call is the player's, and names the quest they follow: also while the navigation is
-- off, so that it starts with the quest tracked by then.
local function OnQuest(questID)
    if quiet > 0 then return end
    local writer = Writer()
    if writer == "RXPGuides" then
        if not ArrowOn() then return end
        local now = OnMap()
        if now and (own and ns.SamePlace(now, own, MOVE) or ns.SPF.Bend()) then Track() end
    elseif not writer then
        ns.Sources.FollowQuest(questID)
    end
end

ns.OnLoaded(function()
    if C_Map and C_Map.SetUserWaypoint then hooksecurefunc(C_Map, "SetUserWaypoint", function() Try(OnSet) end) end
    if C_Map and C_Map.ClearUserWaypoint then hooksecurefunc(C_Map, "ClearUserWaypoint", function() Try(OnClear) end) end
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then
        hooksecurefunc(C_SuperTrack, "SetSuperTrackedQuestID", function(questID) Try(OnQuest, questID) end)
    end
end)

-- /bnav debug
function Marker.State()
    return own, OnMap()
end
