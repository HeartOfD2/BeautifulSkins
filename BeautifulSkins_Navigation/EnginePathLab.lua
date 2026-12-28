-- PathLab as route engine (PathlabAPI, Way.lua). It gives the whole way as lines; the point we aim at is the first one
-- at least 5 yards ahead on the line, as PathLab's own arrow picks it. The way is copied out by PathLab on every call,
-- so it is read once a second and after every change it tells, and the player's place on it is found here. The marker in
-- the world stands at the next bend of the line instead (Bend).
local _, ns = ...

local Try, IsNum = ns.Try, ns.IsNum

local OWNER = "BeautifulSkins"
local AHEAD = 5 -- yards along the line
local DOCK = 30 -- yards of way left before a boat or portal shows as such
local REFRESH = 1
local REACHED = 25 -- yards of way before a bend at which the next one counts (as ShortestPathForever does)
local WIDTH = 6 -- a stretch is straight while the way stays this close to it, in yards
local BEYOND = 20 -- yards looked past the point where a stretch stops being straight, to tell the corner from a wobble
local ON_LINE = 3 -- yards: a bend this close to a point of the line is still on it
-- PathLab's step kinds in the words of our arrow; "transport" is a boat or a zeppelin.
local VEHICLES = { transport = "boat", portal = "portal", tram = "tram", flight = "flight", teleport = "teleport" }

local PathLab = { key = "PATHLAB", title = "PathLab" }
ns.Engines.PATHLAB = PathLab

local function Api()
    local api = rawget(_G, "PathlabAPI")
    if type(api) == "table" and type(api.SetGoal) == "function" and type(api.GetGoal) == "function"
        and type(api.GetRoute) == "function" and type(api.HasRoute) == "function" and type(api.ClearGoal) == "function" then
        return api
    end
end

local function Options()
    return rawget(_G, "PathlabOptions")
end

function PathLab.Version()
    return ns.Engines.VersionOf("Pathlab")
end

function PathLab.Available()
    local options = Options()
    return Api() ~= nil and not (type(options) == "table" and options.enabled == false)
end

ns.Held.Register("PATHLAB", {
    -- only after login: PathLab redraws for a change made through its settings, not for one in its table
    db = function() return ns.loggedIn and Api() and Options() end,
    set = function(key, value)
        -- through its options page PathLab also redraws
        local setting = Settings and Settings.GetSetting and Try(Settings.GetSetting, "Pathlab_" .. key)
        if type(setting) == "table" and type(setting.SetValue) == "function" then pcall(setting.SetValue, setting, value) end
        Options()[key] = value
    end,
})

function PathLab.Holds(on, leading)
    if not on then return ns.OtherArrows.Hidden("PATHLAB") and { arrowPlace = "off" } or {} end
    local holds = { guides = false, arrowPlace = "off" }
    if not leading then holds.corpse = false end
    return holds
end

---------------------------------------------------------------------------
-- Its goal and its way, read at most once a second
---------------------------------------------------------------------------

local dirty = true
local lastRead = -REFRESH
local told -- PathLab's answer (GetGoal)
local state -- ours, made from it
local points, map -- the line under way
local legs -- PathLab's answer (GetRoute), as long as nobody asked for the walks
local walks -- every walk of the way { map, points, now = the one under way } and every flight or other ride that stays on its
-- continent { map, points, ride = true }: a new table with each reading (the overlay map)
local bend -- the bend the marker in the world stands at { cont, x, y }
local myId -- id of our last goal
local ends = false -- our last goal is over once it is reached
local ended = {} -- [id] = event

local function OnEvent(event, id)
    dirty = true
    if event == "route" or not id then return end
    if ends and id == myId and ended[id] == "arrived" then return end -- cleared by us (Refresh)
    ended[id] = event
end

local subscribed = false
local function Subscribe(api)
    if subscribed or type(api.Subscribe) ~= "function" then return end
    subscribed = pcall(api.Subscribe, OnEvent)
end

-- The points that have a place: the same table when all of them do, nil when none does.
local function Places(list)
    local kept = {}
    for _, p in ipairs(list) do
        if type(p) == "table" and IsNum(p.x) and IsNum(p.y) then kept[#kept + 1] = p end
    end
    if #kept == #list then return list end
    return kept[1] and kept or nil
end

local function ReadLine(api)
    points, map, walks = nil, nil, nil
    legs = Try(api.GetRoute)
    if type(legs) ~= "table" then legs = nil end
    local leg = legs and legs[1]
    if type(leg) == "table" and leg.kind == "walk" and not leg.later and type(leg.points) == "table" and leg.points[1] then
        points, map = Places(leg.points), leg.map
    end
end

-- Only the overlay map wants them, and only while it is there.
local function MakeWalks()
    for i, l in ipairs(legs) do
        local ride = type(l) == "table" and l.kind == "ride" and (l.endMap == nil or l.endMap == l.map)
        local places = type(l) == "table" and (l.kind == "walk" or ride) and type(l.points) == "table" and Places(l.points)
        if places then
            walks = walks or {}
            walks[#walks + 1] = { map = l.map, points = places, now = not ride and i == 1 and not l.later, ride = ride or nil }
        end
    end
    legs = nil
end

local function Refresh()
    local api = Api()
    if not api then
        told, state, points = nil, nil, nil
        return
    end
    Subscribe(api)
    local now = GetTime()
    if not dirty and now - lastRead < REFRESH then return api end
    dirty, lastRead = false, now
    local old = told
    told = Try(api.GetGoal)
    if type(told) ~= "table" then
        told, state, points = nil, nil, nil
        return api
    end
    if not old or old.id ~= told.id then bend = nil end
    local owner = told.owner == OWNER and "us" or told.source and "source" or "other"
    local goal = state and old and old.id == told.id and old.x == told.x and old.y == told.y and old.title == told.title
        and state.goal or ns.WorldGoal(told.map, told.x, told.y, told.title)
    if owner == "us" then
        myId = told.id
        if ends and ended[myId] == "arrived" then
            Try(api.ClearGoal, myId)
            told, state, points = nil, nil, nil
            return api
        end
    end
    state = { owner = owner, goal = goal, pending = told.state == "planning" }
    ReadLine(api)
    return api
end

-- The walks and rides of the way, or nothing without a goal or a way.
function PathLab.Walks()
    Refresh()
    if not told then return end
    if legs then MakeWalks() end
    return walks
end

-- Yards of the walk under way.
function PathLab.WayLeft()
    local read = PathLab.Read()
    return read and read.yards
end

function PathLab.State()
    Refresh()
    return state
end

-- Every goal is a held one, also the player's choice, which ends at arrival (Refresh): a goal that is not held belongs to
-- the pin of the game on it (Follow.look), and would be dropped whenever our marker moves on to a dock or goes away.
function PathLab.Submit(goal)
    local api = Api()
    if not api then return false end
    local options = { owner = OWNER, hold = true, noTeleports = ns.db.nav.transports == false or nil }
    -- PathLab tells the arrival at a held goal once: one that was told before is no arrival of this choice
    if not goal.hold and not ends and myId and ended[myId] == "arrived" then Try(api.ClearGoal, myId) end
    local ok, done, id
    if goal.mapID then
        ok, done, id = pcall(api.SetGoal, goal.mapID, goal.mx, goal.my, goal.name, options)
    else
        ok, done, id = pcall(api.SetWorldGoal, goal.cont, goal.x, goal.y, goal.name, options)
    end
    dirty = true
    if not (ok and done == true) then return false end
    if id then ended[id] = nil end
    myId, ends = id, not goal.hold
    return true
end

local function Clear(wanted)
    local api = Refresh()
    if state and state.owner == wanted then Try(api.ClearGoal, told.id) end
    dirty = true
end

function PathLab.Withdraw() Clear("us") end
function PathLab.TakeOver() Clear("other") end

function PathLab.Ended()
    return myId and ended[myId] or nil
end

function PathLab.Waiting() return false end -- its kept goal is back before the first step is handed over

---------------------------------------------------------------------------
-- The next point
---------------------------------------------------------------------------

-- Index of the line's segment nearest to the player, and how far along it (0-1).
local function PlaceOnLine(px, py)
    local best, at, along
    for i = 1, #points - 1 do
        local a, b = points[i], points[i + 1]
        local dx, dy = b.x - a.x, b.y - a.y
        local length2 = dx * dx + dy * dy
        local t = length2 > 0 and math.max(0, math.min(1, ((px - a.x) * dx + (py - a.y) * dy) / length2)) or 0
        local ex, ey = px - (a.x + dx * t), py - (a.y + dy * t)
        local d2 = ex * ex + ey * ey
        if not best or d2 < best then best, at, along = d2, i, t end
    end
    return at, along
end

local function PointAhead(px, py)
    local at, along = PlaceOnLine(px, py)
    if not at then return points[#points] end
    local a, b = points[at], points[at + 1]
    local way = math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2) * (1 - along)
    for i = at + 1, #points do
        if way >= AHEAD or i == #points then return points[i] end
        a, b = points[i], points[i + 1]
        way = way + math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2)
    end
end

function PathLab.Read()
    local api = Refresh()
    if not (api and points) then return end
    local fresh, yards = Try(api.HasRoute)
    if not fresh then return end
    local px, py, inst = ns.PlayerPos()
    if not px or inst ~= map then return end
    local p = PointAhead(px, py)
    return { cont = map, x = p.x, y = p.y, yards = IsNum(yards) and yards or nil, bend = PathLab.Bend() }
end

---------------------------------------------------------------------------
-- The bend the marker in the world shows. PathLab's points are only a few yards apart, so the corners are found here.
---------------------------------------------------------------------------

-- Yards of way from a place on the line (PlaceOnLine) to point i ahead of it.
local function WayTo(i, at, along)
    local way = 0
    for k = at, i - 1 do
        local a, b = points[k], points[k + 1]
        way = way + math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2) * (k == at and 1 - along or 1)
    end
    return way
end

-- The point from first to last - 1 that lies farthest off the straight stretch from (x, y) to a point behind last.
local function Farthest(x, y, first, last)
    local target, way = last, 0
    while target < #points and way < BEYOND do
        local a, b = points[target], points[target + 1]
        target, way = target + 1, way + math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2)
    end
    local dx, dy = points[target].x - x, points[target].y - y
    local length2 = dx * dx + dy * dy
    local best, index = -1, first
    for i = first, last - 1 do
        local ax, ay = points[i].x - x, points[i].y - y
        local t = length2 > 0 and math.max(0, math.min(1, (ax * dx + ay * dy) / length2)) or 0
        local d2 = (ax - dx * t) ^ 2 + (ay - dy * t) ^ 2
        if d2 > best then best, index = d2, i end
    end
    return index
end

-- Index of the next corner after (x, y): the way is followed from point first on for as long as one straight stretch
-- stays within WIDTH of all of it. Each point leaves a range of directions (low to high) for that stretch.
local function NextCorner(x, y, first)
    local direction, low, high, far = nil, -math.pi, math.pi, 0
    for i = first, #points do
        local dx, dy = points[i].x - x, points[i].y - y
        local d = math.sqrt(dx * dx + dy * dy)
        if d < far - WIDTH then return Farthest(x, y, first, i) end -- the way comes back
        if d > WIDTH then
            local angle = math.atan2(dy, dx)
            direction = direction or angle
            local off = (angle - direction + math.pi) % (2 * math.pi) - math.pi
            if off < low or off > high then return Farthest(x, y, first, i) end
            local give = math.asin(WIDTH / d)
            low, high = math.max(low, off - give), math.min(high, off + give)
        end
        far = math.max(far, d)
    end
    return #points
end

-- The first corner after (x, y) that is not reached yet.
local function CornerAhead(x, y, first, at, along)
    local i = NextCorner(x, y, first)
    while i < #points and WayTo(i, at, along) <= REACHED do
        i = NextCorner(points[i].x, points[i].y, i + 1)
    end
    return i
end

-- The bend stays the same until it is reached, the way no longer leads over it, or a new way has a corner well before it
-- (the goal is on every way); then it is the next corner, or the end of the line (dock, portal, or the goal), marked as
-- last.
function PathLab.Bend()
    if not (Refresh() and points) then return end
    local count = #points
    local x, y, inst = ns.PlayerPos()
    local at, along
    if x and inst == map then at, along = PlaceOnLine(x, y) end
    if not at then return { cont = map, x = points[count].x, y = points[count].y, last = true } end
    local first = at + 1
    if bend and bend.cont == map then
        for i = first, count do
            if (points[i].x - bend.x) ^ 2 + (points[i].y - bend.y) ^ 2 <= ON_LINE ^ 2 then
                local way = WayTo(i, at, along)
                if i < count and way <= REACHED then
                    x, y, first = points[i].x, points[i].y, i + 1
                elseif way - WayTo(CornerAhead(x, y, first, at, along), at, along) <= REACHED then
                    return bend
                end
                break
            end
        end
    end
    local i = CornerAhead(x, y, first, at, along)
    bend = { cont = map, x = points[i].x, y = points[i].y, last = i == count }
    return bend
end

function PathLab.Route()
    local api = Refresh()
    if not (api and told) then return end
    local seconds = IsNum(told.seconds) and told.seconds or nil
    local steps = type(told.steps) == "table" and told.steps or {}
    local first, second = steps[1], steps[2]
    local ride = first and VEHICLES[first.kind] and first
    if not ride and first and first.kind == "walk" and second and VEHICLES[second.kind] then
        local fresh, yards = Try(api.HasRoute)
        if fresh and IsNum(yards) and yards < DOCK then ride = second end
    end
    if not ride then return seconds end
    return seconds, { mode = VEHICLES[ride.kind], to = ride.to or ride.name, wait = IsNum(ride.waitSeconds) and ride.waitSeconds or nil }
end
