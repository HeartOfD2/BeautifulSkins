-- The way of ShortestPathForever's journey as lines, for the overlay map. The journey names only the ends of its legs
-- (API.Journey); the bends of a walk are asked for with API.WalkPath, one walk after the other, and kept until the walk
-- leads elsewhere or the player has left it. SPF searches without the journey's preferences there (follow roads, avoid
-- hostile towns), so with those on the line may differ from the one on SPF's own map. Nothing runs unless somebody asks.
local _, ns = ...
local SPF, Try = ns.SPF, ns.Try

local OWNER = "BeautifulSkinsMap" -- a new search under a name ends the one before
local STRAYED = 25 -- yards beside a way at which it is searched again
local PAUSE = 2 -- seconds between two searches
local AGAIN = 15 -- seconds until a walk without an answer is asked for again
local KEEP = 5 -- seconds a found way is kept at least, also when the player stands beside it
local LOST = 60 -- seconds after which a search counts as forgotten
local RIDES = { flight = true, boat = true, zeppelin = true, tram = true, lift = true }

local found = {} -- [end of the walk] = { points = its way or nil, retry = not searched again before }
local version = 0 -- counts answers
local searching, lastSearch = nil, -PAUSE -- the running search: { key, at }
local read, made -- the legs and the version the walks below were made of
local walks -- as PathLab.Walks (EnginePathLab.lua); a ride also stands for a walk whose bends are not known (yet)

local function World(place)
    if type(place) ~= "table" then return end
    local cont, x, y = ns.WorldPos(place.map, place.x, place.y)
    if cont then return { cont = cont, x = x, y = y } end
end

local function Key(place)
    return ("%d:%.4f:%.4f"):format(place.map, place.x, place.y)
end

-- Where on the way a place is: the number of the piece, the point on it, and how far beside it the place lies.
local function PlaceOn(points, x, y)
    local best, index, bx, by
    for i = 1, #points - 1 do
        local a, b = points[i], points[i + 1]
        local dx, dy = b.x - a.x, b.y - a.y
        local length2 = dx * dx + dy * dy
        local t = length2 > 0 and math.max(0, math.min(1, ((x - a.x) * dx + (y - a.y) * dy) / length2)) or 0
        local px, py = a.x + dx * t, a.y + dy * t
        local d2 = (x - px) ^ 2 + (y - py) ^ 2
        if not best or d2 < best then best, index, bx, by = d2, i, px, py end
    end
    if best then return index, bx, by, math.sqrt(best) end
end

local function Rest(points, index, x, y)
    local rest = { { x = x, y = y } }
    for i = index + 1, #points do rest[#rest + 1] = points[i] end
    return rest
end

local function Answered(key, cont, path)
    searching = nil
    local points = {}
    for _, place in ipairs(type(path) == "table" and type(path.waypoints) == "table" and path.waypoints or {}) do
        local p = World(place)
        if p and p.cont == cont then points[#points + 1] = p end
    end
    points = #points > 1 and points or nil
    found[key] = { points = points, retry = GetTime() + (points and KEEP or AGAIN) }
    version = version + 1
end

local function Search(key, cont, from, to)
    local api, now = SPF.Api(), GetTime()
    if not (api and type(api.WalkPath) == "function") or InCombatLockdown() then return end
    if searching and now - searching.at < LOST or now - lastSearch < PAUSE then return end
    local search = { key = key, at = now }
    searching, lastSearch = search, now
    local cancel = Try(api.WalkPath, OWNER, from, to, function(path)
        if searching == search then Answered(key, cont, path) end
    end)
    if not cancel and searching == search then -- refused, no answer will come
        searching = nil
        found[key] = { retry = now + AGAIN }
    end
end

local function Add(points, cont, now, ride)
    walks = walks or {}
    walks[#walks + 1] = { map = cont, points = points, now = now, ride = ride or nil }
end

-- start = where the walk begins: the player on the walk under way.
local function Walk(leg, first, start, to, wish)
    local key = Key(leg.to)
    local way = found[key]
    local index, x, y, beside
    local here = start ~= nil and start.cont == to.cont
    if here and way and way.points then index, x, y, beside = PlaceOn(way.points, start.x, start.y) end
    if index and beside <= STRAYED then
        Add(first and Rest(way.points, index, x, y) or way.points, to.cont, first)
        return key, wish
    end
    if here then Add({ start, to }, to.cont, false, true) end
    if here and not wish and (not way or GetTime() >= way.retry) then
        wish = { key, to.cont, first and "player" or leg.from, leg.to }
    end
    return key, wish
end

local function Make(legs)
    walks = nil
    local px, py, inst = ns.PlayerPos()
    local used, wish = {}, nil
    for i, leg in ipairs(legs) do
        local from, to = World(leg.from), World(leg.to)
        if to and leg.mode == "walk" then
            local first = i == 1
            local start = from
            if first and px then start = { cont = inst, x = px, y = py } end
            local key
            key, wish = Walk(leg, first, start, to, wish)
            used[key] = true
        elseif from and to and RIDES[leg.mode] and from.cont == to.cont then
            Add({ from, to }, to.cont, false, true)
        end
    end
    for key in pairs(found) do
        if not used[key] then found[key] = nil end
    end
    if wish then Search(unpack(wish)) end
end

-- The walks and rides of the journey: a new table with each reading.
function SPF.Walks()
    local legs = SPF.Legs()
    if not legs then return end
    if legs ~= read or version ~= made then
        read, made = legs, version
        Make(legs)
    end
    return walks
end

-- Yards of the walk under way, when its bends are known.
function SPF.WayLeft()
    local list = SPF.Walks()
    local walk = list and list[1]
    if not (walk and walk.now) then return end
    local yards = 0
    for i = 2, #walk.points do
        local a, b = walk.points[i - 1], walk.points[i]
        yards = yards + math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2)
    end
    return yards
end
