-- Places: the player, map positions as world points, and goals. World points are UnitPosition's (x north, y west, in
-- yards, on a continent or instance id). Nothing here knows a route addon or draws.
local _, ns = ...
local L = ns.L

local Try = ns.Try

local function IsNum(v)
    return ns.CanAccess(v) and type(v) == "number" and v == v
end
ns.IsNum = IsNum

-- x, y of a map position: Vector2D object (GetXY) or a plain table with x/y (waypoint position on Forever).
local function RawXY(pos)
    if pos.GetXY then return pos:GetXY() end
    return pos.x, pos.y
end

local function PosXY(pos)
    local t = type(pos)
    if t ~= "table" and t ~= "userdata" then return end
    local ok, x, y = pcall(RawXY, pos)
    if ok and IsNum(x) and IsNum(y) then return x, y end
end

-- Map position (uiMapID, 0-1 coordinates) to continent, x, y; nothing when unknown.
function ns.WorldPos(mapID, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    if not (IsNum(mapID) and IsNum(x) and IsNum(y)) then return end
    local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
    if not ok or not IsNum(cont) then return end
    local wx, wy = PosXY(pos)
    if wx then return cont, wx, wy end
end

-- A world point as zone map and 0-1 position. The answer may be the continent map; then the zone under the point is
-- asked for again.
function ns.ZonePos(cont, x, y)
    if not (C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return end
    local world = CreateVector2D(x, y)
    local mapID, pos = Try(C_Map.GetMapPosFromWorldPos, cont, world)
    if not (IsNum(mapID) and pos) then return end
    local info = C_Map.GetMapInfo and Try(C_Map.GetMapInfo, mapID)
    local zoneType = Enum and Enum.UIMapType and Enum.UIMapType.Zone
    if type(info) == "table" and zoneType and info.mapType ~= zoneType and C_Map.GetMapInfoAtPosition then
        local px, py = PosXY(pos)
        local zone = px and Try(C_Map.GetMapInfoAtPosition, mapID, px, py)
        if type(zone) == "table" and zone.mapType == zoneType then
            local zoneID, zonePos = Try(C_Map.GetMapPosFromWorldPos, cont, world, zone.mapID)
            if IsNum(zoneID) and zonePos then mapID, pos = zoneID, zonePos end
        end
    end
    local mx, my = PosXY(pos)
    if mx then return mapID, mx, my end
end

-- Name of a map, or nothing.
function ns.MapName(mapID)
    local info = IsNum(mapID) and C_Map and C_Map.GetMapInfo and Try(C_Map.GetMapInfo, mapID)
    local name = type(info) == "table" and info.name
    if type(name) == "string" and ns.CanAccess(name) and name ~= "" then return name end
end

-- The game's waypoint: uiMapID and 0-1 x, y, or nothing when there is none or it cannot be read (on a restricted map
-- it may come back secret: never indexed or compared then).
function ns.ReadWaypoint()
    local get = C_Map and C_Map.GetUserWaypoint
    local wp = get and Try(get)
    if type(wp) ~= "table" or not ns.CanAccess(wp) or not IsNum(wp.uiMapID) then return end
    local x, y = PosXY(wp.position)
    if x then return wp.uiMapID, x, y end
end

---------------------------------------------------------------------------
-- Player
---------------------------------------------------------------------------

-- x (north), y (west), instance/continent id; nothing when not readable (instance, secret, loading).
function ns.PlayerPos()
    if type(UnitPosition) ~= "function" then return end
    local x, y, _, inst = UnitPosition("player")
    if not (IsNum(x) and IsNum(y) and IsNum(inst)) then return end
    return x, y, inst
end

function ns.PlayerFacing()
    if type(GetPlayerFacing) ~= "function" then return end
    local facing = GetPlayerFacing()
    if IsNum(facing) then return facing end
end

-- uiMapID and 0-1 coordinates of the player.
function ns.PlayerMapPos()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return end
    local mapID = Try(C_Map.GetBestMapForUnit, "player")
    if not IsNum(mapID) then return end
    local x, y = PosXY(Try(C_Map.GetPlayerMapPosition, mapID, "player"))
    if x then return mapID, x, y end
end

-- Straight-line yards from the player to a world point; nil plus a reason otherwise.
function ns.DistanceTo(cont, x, y)
    local px, py, inst = ns.PlayerPos()
    if not px then return nil, "unreadable" end
    if inst ~= cont then return nil, "continent" end
    local dx, dy = x - px, y - py
    return math.sqrt(dx * dx + dy * dy)
end

function ns.IsDead()
    return UnitIsDeadOrGhost("player") and true or false
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------

-- RXP wraps names in colour tokens ("RXP_FRIENDLY_") and escape codes; keep the plain words.
function ns.CleanName(text)
    if type(text) ~= "string" or not ns.CanAccess(text) then return end
    text = text:gsub("RXP_%u+_", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    text = text:match("^%s*(.-)%s*$")
    if text ~= "" then return text end
end

function ns.FormatTime(seconds)
    if not IsNum(seconds) or seconds < 0 then return end
    seconds = math.floor(seconds + 0.5)
    local h, m, s = math.floor(seconds / 3600), math.floor(seconds % 3600 / 60), seconds % 60
    if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
    return ("%d:%02d"):format(m, s)
end

-- A distance in words: only the unit word changes, the number stays the game's yards, as the game's own German client shows
-- it and ShortestPathForever does (Core/Distance.lua).
function ns.UnitWord()
    local measure = ns.db.nav.measure
    if measure == "m" or measure == "yd" then return measure end
    return L["yd"] -- the word of the language
end

function ns.DistanceText(yards)
    return ("%d %s"):format(math.floor(yards), ns.UnitWord())
end

---------------------------------------------------------------------------
-- Goals: { mapID, mx, my (0-1), cont, x, y (world), name, key, and what its source adds: kind, radius, hold, questID }.
-- Read only once made. mapID may be missing (a world point no zone map covers).
---------------------------------------------------------------------------

function ns.MakeGoal(mapID, mx, my, name)
    local cont, x, y = ns.WorldPos(mapID, mx, my)
    if not cont then return end
    return {
        mapID = mapID, mx = mx, my = my, cont = cont, x = x, y = y, name = ns.CleanName(name),
        key = ("%d:%.5f:%.5f"):format(mapID, mx, my),
    }
end

function ns.WorldGoal(cont, x, y, name)
    if not (IsNum(cont) and IsNum(x) and IsNum(y)) then return end
    local mapID, mx, my = ns.ZonePos(cont, x, y)
    return {
        mapID = mapID, mx = mx, my = my, cont = cont, x = x, y = y, name = ns.CleanName(name),
        key = ("w%d:%.1f:%.1f"):format(cont, x, y),
    }
end

-- Two goals (or world points) at one place, within so many yards.
function ns.SamePlace(a, b, yards)
    if not (a and b) or a.cont ~= b.cont then return false end
    local dx, dy = a.x - b.x, a.y - b.y
    return dx * dx + dy * dy <= yards * yards
end

-- The way back to the body. The corpse is read on the map the player is on and then on its parents (a body in the next
-- zone still shows). Nothing while the client has no corpse position (dead, not yet released).
local corpse
function ns.CorpseGoal()
    local get = C_DeathInfo and C_DeathInfo.GetCorpseMapPosition
    local mapID = C_Map and C_Map.GetBestMapForUnit and Try(C_Map.GetBestMapForUnit, "player")
    local guard = 0
    while get and IsNum(mapID) and guard < 6 do
        guard = guard + 1
        local x, y = PosXY(Try(get, mapID))
        if x then
            if not (corpse and corpse.mapID == mapID and corpse.mx == x and corpse.my == y) then
                corpse = ns.MakeGoal(mapID, x, y, L["Your corpse"])
                if corpse then corpse.kind = "corpse" end
            end
            return corpse
        end
        local info = Try(C_Map.GetMapInfo, mapID)
        local parent = type(info) == "table" and ns.CanAccess(info) and info.parentMapID
        mapID = IsNum(parent) and parent ~= 0 and parent or nil
    end
end
