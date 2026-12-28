-- ShortestPathForever (SPF) as route engine, and everything else that touches SPF: its settings (rows on our pages with
-- the previous value remembered), its own arrow (hidden while ours is on) and the wake-up of the parts that skin frames
-- SPF makes only for a journey.
-- The next point comes straight from SPF's guidance (API.Guidance), not from the game's waypoint: SPF writes that one only
-- on the player's own map, only with its arrow setting on, and quests or other addons take it away.
local _, ns = ...
local L = ns.L

local Try, IsNum = ns.Try, ns.IsNum

local OWNER = "BeautifulSkins" -- our name for SPF's journeys
local REFRESH = 1 -- seconds between two looks at the whole journey (SPF tells changes in between)
local DOCK = 30 -- yards to the next point before a boat or portal shows as such
local RESUME_WAIT = 10 -- seconds after login SPF has to bring back a kept journey (it needs two)
local VEHICLES = {
    flight = true, boat = true, zeppelin = true, lift = true, tram = true,
    portal = true, passage = true, teleport = true,
}
-- Owners that are SPF's own reading of a source we read ourselves: no wish of the player.
local SOURCES = { RestedXP = true }

local SPF = { key = "SPF", title = "ShortestPathForever" }
ns.SPF = SPF
ns.Engines.SPF = SPF

---------------------------------------------------------------------------
-- Presence
---------------------------------------------------------------------------

function SPF.Loaded()
    local isLoaded = C_AddOns and C_AddOns.IsAddOnLoaded
    return isLoaded and Try(isLoaded, "ShortestPathForever") == true or false
end

-- ShortestPathForever.API, only when it has the calls we use.
function SPF.Api()
    local spf = _G.ShortestPathForever
    local api = type(spf) == "table" and spf.API
    if type(api) == "table" and type(api.NavigateRoute) == "function" and type(api.CurrentStop) == "function"
        and type(api.Journey) == "function" and type(api.Guidance) == "function" and type(api.Cancel) == "function" then
        return api
    end
end

function SPF.Version()
    return ns.Engines.VersionOf("ShortestPathForever")
end

function SPF.Available()
    return SPF.Api() ~= nil
end

-- SPF gives directions right now, on any journey or corpse run.
function SPF.Guiding()
    local api = SPF.Api()
    return api ~= nil and type(api.Active) == "function" and Try(api.Active) == true
end

---------------------------------------------------------------------------
-- SPF's settings
---------------------------------------------------------------------------

-- Settings our pages show, with their type.
local SPF_TYPE = {
    teleports = "boolean", guideStops = "boolean", metres = "boolean",
    compass = "boolean", pins = "boolean", mapRoutes = "boolean", minimapPins = "boolean",
    compassScale = "number", compassBackground = "number", mapPinScale = "number",
    transit = "boolean", portals = "boolean", mapFlightMasters = "boolean",
    flightPinScale = "number", minimapPinScale = "number", -- only where this SPF version has them (Write checks)
    journeyTracker = "boolean", compassTime = "boolean",
    compassWithoutJourney = "boolean", keepOriginalMapIcons = "boolean", mapLine = "boolean", minimapLine = "boolean",
    laterLegs = "boolean", routeStyle = "string",
    minimapRouteScale = "number", trackerHeight = "number",
}

-- Settings that only take the values SPF offers (a string outside the list would break its line drawing).
local SPF_CHOICES = { routeStyle = { dotted = true, solid = true } }

local function Accepts(key, value)
    if SPF_TYPE[key] == nil or type(value) ~= SPF_TYPE[key] then return false end
    local choices = SPF_CHOICES[key]
    return choices == nil or choices[value] == true
end

local reloadHinted = false

local function SettingObject(key)
    local get = Settings and Settings.GetSetting
    local s = get and Try(get, "ShortestPathForever_" .. key)
    if type(s) == "table" and type(s.GetValue) == "function" and type(s.SetValue) == "function" then return s end
end

function SPF.Has(key)
    return SPF.Loaded() and SPF.Get(key) ~= nil
end

function SPF.Get(key)
    local s = SettingObject(key)
    if s then
        local ok, value = pcall(s.GetValue, s)
        if ok then return value end
    end
    local db = _G.ShortestPathForeverDB
    if type(db) == "table" then return db[key] end
end

-- Writes through the Settings API so SPF runs its own callbacks; without it, straight into SPF's DB plus a /reload hint.
local function Write(key, value)
    local previous = SPF.Get(key)
    if previous == value then return true end
    local s = SettingObject(key)
    if s and pcall(s.SetValue, s, value) then
        -- SPF ran its own refresh. It may have normalized the value (a slider's step, a clamp): SPF's answer wins.
        -- Only a setting that left the value unchanged did not reach SPF's DB, and the DB is written below.
        local now = SPF.Get(key)
        if now == value or now ~= previous then return true end
    end
    local db = _G.ShortestPathForeverDB
    if type(db) ~= "table" or db[key] == nil then return false end -- never invent a key this SPF version does not know
    db[key] = value
    if not reloadHinted then
        reloadHinted = true
        ns.Say(L["ShortestPathForever settings were saved directly. Type /reload to apply them."])
    end
    return true
end

-- Set an SPF setting on behalf of the user; deferred until combat ends (settings callbacks stay out of combat). The
-- previous value is stored once in ns.db.spfBackup.
function SPF.Set(key, value)
    if not Accepts(key, value) or not SPF.Loaded() then return false end
    ns.Queue(function()
        local previous = SPF.Get(key)
        if previous ~= nil and previous ~= value then
            ns.db.spfBackup = ns.db.spfBackup or {}
            if ns.db.spfBackup[key] == nil then ns.db.spfBackup[key] = previous end
        end
        Write(key, value)
    end)
    return true
end

-- "Reset to defaults": write all remembered values back and forget them.
function SPF.RestoreAll()
    local backup = ns.db and ns.db.spfBackup
    if type(backup) ~= "table" or not SPF.Loaded() then return end
    ns.db.spfBackup = nil
    ns.Queue(function()
        for key, value in pairs(backup) do
            if Accepts(key, value) then Write(key, value) end
        end
    end)
end

ns.Held.Register("SPF", {
    db = function() return SPF.Loaded() and _G.ShortestPathForeverDB end,
    get = SPF.Get,
    set = Write,
})

-- restedxp, focusedQuest: we hand over the guide's step and the tracked quest ourselves. Other guides SPF knows (Guidelime,
-- OpenXP ...) keep their way: their journeys lead like any the player starts.
-- mapPinRoutes: an SPF that does not lead would take every marker we set (Marker.lua) for a pin of the player and start a
-- journey there; real pins become a target through Marker.lua.
-- arrow: SPF writes its bends as the game's waypoint only with its arrow on (the arrow itself is hidden below).
-- restedxpArrow (navigation off): with its arrow hidden for "skins only", SPF would still put RestedXP's away for it.
function SPF.Holds(on, leading)
    local holds = {}
    if not on then
        if ns.OtherArrows.Hidden("SPF") and ns.Held.Theirs("SPF", "restedxpArrow") == "shortestPath" then
            holds.restedxpArrow = "restedxp"
        end
        return holds
    end
    holds.restedxp, holds.focusedQuest = false, false
    if leading then
        holds.journey = true
        holds.arrow = ns.db.nav.worldMarker ~= false
    else
        holds.corpse = false
        holds.arrow = false
        holds.mapPinRoutes = false
    end
    -- never a key this SPF version does not know
    for key in pairs(holds) do
        if SPF.Get(key) == nil then holds[key] = nil end
    end
    return holds
end

function SPF.CanHideArrow()
    local api = SPF.Api()
    return api ~= nil and type(api.SetArrowShown) == "function"
end

-- SPF's own screen arrow would be a second one beside ours. SetArrowShown is forgotten with a reload.
local arrowHidden = false
function SPF.HideArrow(hide)
    local api = SPF.Api()
    if hide == arrowHidden or not api or type(api.SetArrowShown) ~= "function" then return end
    if Try(api.SetArrowShown, OWNER, not hide) then arrowHidden = hide end
end

---------------------------------------------------------------------------
-- The game's waypoint is SPF's bend, the next turn of its route: for the minimap mark, OpenMap's marker and Marker.lua.
-- SPF keeps its last write in ShortestPathForeverCharDB.guideWaypoint and clears it when it stops guiding. Any other
-- waypoint is not SPF's, also when it gave one back to the player. Same tolerance as SPF's SameWaypoint: one yard.
-- Returns uiMapID, x, y, continent, world x, world y of the waypoint, or nothing.
---------------------------------------------------------------------------

function SPF.Bend()
    local db = rawget(_G, "ShortestPathForeverCharDB")
    local saved = type(db) == "table" and db.guideWaypoint
    if type(saved) ~= "table" then return end
    local mapID, x, y = ns.ReadWaypoint()
    if not mapID then return end
    local cont, wx, wy = ns.WorldPos(mapID, x, y)
    if not cont then return end
    local sc, sx, sy = ns.WorldPos(saved.uiMapID, saved.x, saved.y)
    if not (sc and sc == cont) then return end
    local dx, dy = sx - wx, sy - wy
    if dx * dx + dy * dy <= 1 then return mapID, x, y, cont, wx, wy end
end

---------------------------------------------------------------------------
-- The journey, read at most once a second and after every change SPF tells
---------------------------------------------------------------------------

local dirty = true
local lastRead = -REFRESH
local journey -- SPF's answer (API.Journey)
local state -- ours, made from it
local submitted -- the goal we handed over last
local kept -- SPF had a journey of the player's at login that it brings back

local function Refresh()
    local api = SPF.Api()
    if not api then
        journey, state = nil, nil
        return
    end
    local now = GetTime()
    if not dirty and now - lastRead < REFRESH then return api end
    dirty, lastRead = false, now
    local reason
    journey, reason = Try(api.Journey)
    local ours = Try(api.CurrentStop, OWNER) ~= nil
    if type(journey) == "table" and type(journey.goal) == "table" then
        kept = false
        local g = journey.goal
        local owner = ours and "us" or SOURCES[journey.owner or ""] and "source" or "other"
        local goal = state and state.goal
        if not (goal and goal.mapID == g.map and goal.mx == g.x and goal.my == g.y and goal.title == g.title) then
            goal = ns.MakeGoal(g.map, g.x, g.y, g.title)
            if goal then goal.title = g.title end
        end
        state = { owner = owner, goal = goal }
    else
        journey = nil
        -- planning: whose journey it is can be told, where another one goes cannot
        state = reason == "loading" and { owner = ours and "us" or "other", goal = ours and submitted or nil, pending = true } or nil
        dirty = state ~= nil
    end
    return api
end

function SPF.State()
    Refresh()
    return state
end

-- The legs of the journey from the one under way on: a new table with each reading (SPFWalks.lua).
function SPF.Legs()
    Refresh()
    return journey and type(journey.legs) == "table" and journey.legs or nil
end

function SPF.Submit(goal)
    local api = SPF.Api()
    if not api or not goal.mapID or InCombatLockdown() then return false end
    -- A waypoint left on the map stands in SPF's way: SPF keeps one it finds as the player's, and gives it back later
    if ns.db.nav.worldMarker ~= false and not SPF.Bend() then ns.Marker.Clear() end
    local ok, done = pcall(api.NavigateRoute, OWNER, { {
        map = goal.mapID, x = goal.mx, y = goal.my, title = goal.name,
        hold = goal.hold and true or nil, questID = goal.questID,
    } })
    dirty = true
    if not (ok and done) then return false end
    -- SPF plans nothing new for the place it already goes to, and a guidance that stopped there stays stopped
    if submitted and ns.SamePlace(submitted, goal, 1) and not SPF.Guiding() then Try(api.Resume, OWNER) end
    submitted = goal
    return true
end

function SPF.Withdraw()
    local api = SPF.Api()
    if api then Try(api.Cancel, OWNER) end
    dirty = true
end

-- SPF lets go only of journeys under a name, and the player's own have none: the journey first becomes ours, which
-- plans nothing (same place), and is then cancelled.
function SPF.TakeOver()
    Refresh()
    local goal = state and state.owner ~= "us" and state.goal
    if goal and SPF.Submit(goal) then SPF.Withdraw() end
end

function SPF.Ended()
    local api = SPF.Api()
    local reason = api and type(api.Ended) == "function" and Try(api.Ended, OWNER)
    return type(reason) == "string" and reason or nil
end

-- The player's own journey survives a reload: SPF brings it back two seconds after the loading screen, unless another
-- one was started before that.
function SPF.Waiting()
    if kept == nil then
        local db = rawget(_G, "ShortestPathForeverCharDB")
        kept = type(db) == "table" and type(db.journey) == "table"
            and (db.journey.map ~= nil or db.journey.stops ~= nil) -- one goal, or the stops of its editor
    end
    return kept and GetTime() - (ns.loginTime or 0) < RESUME_WAIT
end

---------------------------------------------------------------------------
-- The next point
---------------------------------------------------------------------------

local disturbed = false -- someone else changed the game's waypoint since SPF guided last

-- A foreign change of the game's waypoint ends SPF's guidance while the journey stands. Guidance goes on then; a pause the
-- player asked for (no change of the waypoint) stays.
local function GoOn(api)
    if not disturbed or InCombatLockdown() or type(api.Resume) ~= "function" or SPF.Guiding() then return end
    if not (state and state.owner == "us") then return end
    ns.Marker.Clear()
    Try(api.Resume, OWNER)
    disturbed = false
end

-- Marker.lua: neither we nor SPF wrote or cleared the game's waypoint.
function SPF.OnForeignWaypoint()
    disturbed = true
end

function SPF.Read()
    local api = Refresh()
    if not api then return end
    local guidance, reason = Try(api.Guidance)
    local point = type(guidance) == "table" and guidance.point
    if type(point) == "table" then
        disturbed = false
        local cont, x, y = ns.WorldPos(point.map, point.x, point.y)
        if cont then return { cont = cont, x = x, y = y } end
        return
    end
    if reason == "paused" then GoOn(api) end
end

-- What SPF knows about a boat or portal beyond the journey's legs: where to, and how long until it leaves.
local detail = { at = -REFRESH }
local function Detail(api, mode)
    local now = GetTime()
    if now - detail.at >= REFRESH and type(api.EstimateDetail) == "function" and not InCombatLockdown() then
        detail.at, detail.to, detail.wait = now, nil, nil
        local mapID, mx, my = ns.PlayerMapPos()
        local goal = state and state.goal
        local estimate = mapID and goal and Try(api.EstimateDetail, mapID, mx, my, goal.mapID, goal.mx, goal.my)
        for _, leg in ipairs(type(estimate) == "table" and type(estimate.legs) == "table" and estimate.legs or {}) do
            if leg.mode == mode then
                detail.to = type(leg.to) == "string" and leg.to or nil
                detail.wait = IsNum(leg.wait) and leg.wait or nil -- only from a minute up
                break
            end
        end
    end
    return detail.to, detail.wait
end

function SPF.Route()
    local api = Refresh()
    if not (api and journey and type(journey.legs) == "table" and journey.legs[1]) then return end
    local seconds = IsNum(journey.secondsLeft) and journey.secondsLeft or nil
    local first, second = journey.legs[1], journey.legs[2]
    local ride = VEHICLES[first.mode] and first.mode or first.mode == "walk" and second and VEHICLES[second.mode] and second.mode
    if not ride then return seconds end
    local guidance, reason = Try(api.Guidance)
    local point = type(guidance) == "table" and guidance.point
    local yards
    if type(point) == "table" then
        local cont, x, y = ns.WorldPos(point.map, point.x, point.y)
        yards = cont and ns.DistanceTo(cont, x, y)
    end
    -- at the dock; on board SPF gives no point or one far ahead, and "cast" is a teleport to use here
    local there = yards and yards < DOCK or reason == "cast" or VEHICLES[first.mode] and (not point or Try(UnitOnTaxi, "player") == true)
    if not there then return seconds end
    local to, wait = Detail(api, ride)
    return seconds, { mode = ride, to = to, wait = wait }
end

---------------------------------------------------------------------------
-- Looking for frames SPF makes only for a journey (its compass, tracker section and screen pin). A looker runs every
-- `every` seconds while SPF guides; it stops for good once look() returns true.
-- Nothing runs without SPF or between journeys: SPF's bursts (API.Subscribe; they come a frame after the change) wake the
-- lookers when guidance starts, and our refresh and load catch an SPF that loaded late or a change of our options.
---------------------------------------------------------------------------

local lookers = {}

local function Wanted(looker)
    return not looker.done and SPF.Guiding()
end

-- true once the looker is done (look found what it looks for); an error ends it too, reported once.
local function Look(looker)
    local ok, found = pcall(looker.look)
    if not ok then geterrorhandler()(found) end
    if found == true or not ok then looker.done = true end
    return looker.done
end

local function StopLooking(looker)
    if looker.ticker then
        looker.ticker:Cancel()
        looker.ticker = nil
    end
end

local function WakeLookers()
    for _, looker in ipairs(lookers) do
        if not Wanted(looker) then
            StopLooking(looker)
        elseif not looker.ticker and not Look(looker) then
            looker.ticker = C_Timer.NewTicker(looker.every, function()
                if not Wanted(looker) or Look(looker) then StopLooking(looker) end
            end)
        end
    end
end

function SPF.LookWhileGuiding(every, look)
    lookers[#lookers + 1] = { every = every, look = look }
end

local subscribed = false
local function Subscribe()
    if subscribed then return end
    local api = SPF.Api()
    if api and type(api.Subscribe) == "function" then
        subscribed = pcall(api.Subscribe, function()
            dirty = true
            WakeLookers()
        end)
    end
end

local function Wake()
    Subscribe()
    WakeLookers()
end

ns.OnLoaded(Wake)
ns.RegisterRefresh(Wake)
