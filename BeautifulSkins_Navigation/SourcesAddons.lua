-- Targets of other addons, each read only while that addon is there: GearQuest hunts (which also become our target when
-- GearQuest's arrow is switched on), Forever Dungeon Journal, Blackthornes Tradeskills, BeautifulUnitscan; WhatsTraining
-- gets us as a waypoint provider.
local _, ns = ...

local Try, IsNum = ns.Try, ns.IsNum
local Sources = ns.Sources

local function ArrowOn()
    return ns.db and ns.db.nav.showArrow ~= false or false
end

local function Text(v)
    return type(v) == "string" and ns.CanAccess(v) and v ~= "" and v or nil
end

---------------------------------------------------------------------------
-- GearQuest Forever: "arrow on" for a hunt (GQ.Guide:ShowEntry) is a choice of the player. GearQuest itself only sets a
-- waypoint of the game. While this works, its own arrow stays off (host.GQArrowShared, read by the Extras pack). With our
-- arrow switched off nothing would show the hunt, so GearQuest keeps its own arrow and its waypoint then.
---------------------------------------------------------------------------

local gqHooked = false

local function GearQuest()
    local gq = rawget(_G, "GearQuest")
    return type(gq) == "table" and gq or nil
end

local function HuntGoal(entry)
    local gq = GearQuest()
    if not (gq and type(entry) == "table" and type(gq.Map) == "table") then return end
    local spot = Try(gq.Map.SpotForEntry, gq.Map, entry)
    if type(spot) ~= "table" or not (IsNum(spot.mapId) and IsNum(spot.x) and IsNum(spot.y)) then return end
    local goal = ns.MakeGoal(spot.mapId, spot.x / 100, spot.y / 100) -- GearQuest's spot is in percent
    if goal then goal.name = Text(Try(function() return gq.Data:GetEntryDisplayName(entry) end)) or Text(entry.questName) end
    return goal
end

-- On the host, not on this pack's namespace: the Extras pack reads it through its own fall-through to the host.
function ns.host.GQArrowShared()
    return gqHooked and ArrowOn()
end

local function OnHunt(entry)
    if not ArrowOn() then return end
    local goal = HuntGoal(entry)
    if not goal then return end
    goal.source = "GEARQUEST"
    local gq = GearQuest()
    -- its waypoint would look like a pin of the player
    if type(gq.Guide.ClearForeverPin) == "function" then ns.Marker.Quietly(gq.Guide.ClearForeverPin, gq.Guide) end
    ns.Nav.Choose(goal)
end

-- GearQuest's arrow closed: the hunt ends, any other target stays.
local function OnDismiss()
    ns.Nav.Drop("GEARQUEST")
end

local function HookGearQuest()
    if gqHooked then return end
    local gq = GearQuest()
    local guide = gq and gq.Guide
    if type(guide) ~= "table" or type(guide.ShowEntry) ~= "function" or type(guide.Dismiss) ~= "function" then return end
    gqHooked = true
    hooksecurefunc(guide, "ShowEntry", function(_, entry) Try(OnHunt, entry) end)
    hooksecurefunc(guide, "Dismiss", function() Try(OnDismiss) end)
    ns.RefreshAll() -- the Extras pack drops its own arrow now
end

Sources.Register({ key = "GEARQUEST", title = "GearQuest", list = function()
    local gq = GearQuest()
    local tracker = gq and gq.Tracker
    local goals = {}
    if type(tracker) ~= "table" or type(tracker.GetTrackedEntries) ~= "function" then return goals end
    for _, entry in ipairs(Try(tracker.GetTrackedEntries, tracker) or {}) do
        goals[#goals + 1] = HuntGoal(entry)
    end
    return Sources.ByDistance(goals)
end })

---------------------------------------------------------------------------
-- Addons with one target of their own
---------------------------------------------------------------------------

-- Forever Dungeon Journal: the spot its arrow shows. Its label may go on after a dash, which its arrow leaves out too.
local function SpotName(spot)
    local label = Text(spot.label)
    return label and (Text(label:match("^(.-)%s+\226\128\148")) or label)
end

Sources.Register({ key = "FDJ", title = "Forever Dungeon Journal", list = function()
    local fdj = rawget(_G, "ForeverDungeonJournal_NS")
    local spot = type(fdj) == "table" and type(fdj.WaypointArrowTarget) == "function" and Try(fdj.WaypointArrowTarget)
    if type(spot) ~= "table" then return {} end
    local mapID, x, y = spot.map or spot.mapID or spot.uiMapID, spot.x, spot.y
    if not (IsNum(x) and IsNum(y)) then return {} end
    if x > 1 or y > 1 then x, y = x / 100, y / 100 end
    return { ns.MakeGoal(mapID, x, y, SpotName(spot) or ns.MapName(mapID)) }
end })

-- Blackthornes Tradeskills: where "Show the way" points.
Sources.Register({ key = "BLACKTHORNES", title = "Blackthornes Tradeskills", list = function()
    local bt = rawget(_G, "BlackthornesTS")
    local arrow = type(bt) == "table" and bt.WayArrow
    local place = type(arrow) == "table" and type(arrow.Place) == "function" and Try(arrow.Place, arrow)
    if type(place) ~= "table" then return {} end
    return { ns.MakeGoal(place.map, place.x, place.y, Text(place.name) or Text(place.zone)) }
end })

-- BeautifulUnitscan: the last find.
Sources.Register({ key = "UNITSCAN", title = "BeautifulUnitscan", list = function()
    local bu = rawget(_G, "BeautifulUnitscan")
    local hit = type(bu) == "table" and type(bu.Alert) == "table" and bu.Alert.last
    if type(hit) ~= "table" then return {} end
    return { ns.MakeGoal(hit.mapID, hit.x, hit.y, Text(hit.name)) }
end })

-- WhatsTraining offers the waypoint addons it knows in its trainer menu; ours joins them.
local wtRegistered = false
local function RegisterTraining()
    local api = rawget(_G, "WT_API")
    if wtRegistered or type(api) ~= "table" or type(api.RegisterWaypointProvider) ~= "function" then return end
    wtRegistered = true
    pcall(api.RegisterWaypointProvider, "BeautifulSkins", {
        name = "BeautifulSkins",
        isAvailable = ArrowOn,
        setWaypoint = function(_, mapID, x, y, title)
            local goal = ns.MakeGoal(mapID, x, y, title)
            if goal then ns.Nav.Choose(goal) end
        end,
    })
end

local function Connect()
    HookGearQuest()
    RegisterTraining()
end

ns.OnLoaded(Connect)
ns.RegisterRefresh(Connect) -- these addons may load after us
