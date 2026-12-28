-- Route addons ("engines"): they get our target and plan the way, we show their next point. Every engine answers the
-- same calls, so Nav.lua and the arrow never ask which one it is:
--   key, title
--   Available() -> bool                the addon runs and has the calls we need
--   Version() -> text | nil            its version (route addons only)
--   Holds(on, leading) -> { key = v }  its settings while our arrow is on and this engine leads or not (Held.lua)
--   Submit(goal) -> bool               plan the way to our goal (false: not now, e.g. in combat)
--   Withdraw()                         drop our goal, if it has one of ours
--   TakeOver()                         drop somebody else's goal
--   State() -> state | nil             what it is on: { owner = "us" | "other" | "source" (its own reading of a guide),
--                                      goal = goal or nil (not known yet), pending = still planning }
--   Ended() -> reason | nil            why our last goal is gone: "arrived" | "cleared" (by the player) | "replaced"
--   Read() -> { cont, x, y, yards }    the next point of the way; yards = way left, when it counts that itself
--   Route() -> seconds, vehicle        time left, and { mode, to, wait } at a boat, portal ...
--   Walks() -> list | nil              route addons only, for the overlay map: the way as lines (EnginePathLab.lua)
--   WayLeft() -> yards | nil           route addons only: how much of the walk under way is left
--   Waiting() -> bool                  after login: it may still bring back a journey the player had
-- The last engine is no addon: straight ahead. It also steps in whenever the leading one has no point to give.
local _, ns = ...
local L = ns.L

local ARRIVAL = 10 -- yards: straight ahead a target counts as reached

local Engines = {}
ns.Engines = Engines

function Engines.VersionOf(addon)
    local get = C_AddOns and C_AddOns.GetAddOnMetadata
    local v = get and ns.Try(get, addon, "Version")
    if type(v) == "string" and ns.CanAccess(v) and v ~= "" then return v end
end

local Direct = { key = "DIRECT", title = L["Straight line"] }
Engines.DIRECT = Direct

local goal, ended

function Direct.Available() return true end
function Direct.Holds() return {} end
function Direct.Withdraw() goal, ended = nil, nil end
Direct.TakeOver = Direct.Withdraw
function Direct.Waiting() return false end
function Direct.Route() end

-- Straight ahead a target counts as reached.
function Engines.Reached(target)
    local yards = ns.DistanceTo(target.cont, target.x, target.y)
    return yards ~= nil and yards <= math.max(ARRIVAL, target.radius or 0)
end

function Direct.Submit(new)
    goal, ended = new, nil
    return true
end

function Direct.State()
    if not goal then return end
    if not goal.hold then
        if Engines.Reached(goal) then
            goal, ended = nil, "arrived"
            return
        end
    end
    return { owner = "us", goal = goal }
end

function Direct.Ended() return ended end

function Direct.Read()
    return goal
end

local ORDER = { "SPF", "PATHLAB", "DIRECT" }
Engines.ORDER = ORDER

-- The engine that leads, and the user's setting (AUTO, or an engine that may be missing right now: then as AUTO).
function Engines.Current()
    local configured = ns.db and ns.db.nav.router or "AUTO"
    local engine = Engines[configured]
    if engine and engine.Available() then return engine, configured end
    for _, key in ipairs(ORDER) do
        if Engines[key].Available() then return Engines[key], configured end
    end
end
