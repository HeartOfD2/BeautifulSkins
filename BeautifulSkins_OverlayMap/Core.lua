-- Overlay map: a second small map over the game, the player on it, the game's own minimap pictures as the ground and
-- the way of PathLab or ShortestPathForever above them. The real minimap is not touched. Off until the player switches it
-- on, and it needs one of the two.
-- Tiles.lua (generated) names the pictures, Geometry.lua has the maths, Ground.lua, Cave.lua, Way.lua,
-- Trail.lua and Marks.lua draw, Window.lua decides when
-- the map is there and moves it, Info.lua writes under it, Keys.lua is about key bindings, Setup.lua is its page in
-- the setup window. Places, targets and the route addons
-- come from the navigation pack (ns.navigation), which the host loads first (Package.lua: needs).
local _, ns = ...
local host = ns.host
host.PackLocale(ns) -- the host chose the language before it loads packs
local L = ns.L

ns.navigation = host.Packs.byKey.Navigation.ns

ns.REACH_MIN, ns.REACH_MAX = 10, 10000 -- yards from the centre to an edge (the game's minimap: 67 to 233 outdoors)
ns.SIZE_MIN, ns.SIZE_MAX = 150, 800

ns.DEFAULTS = {
    map = {
        enabled = false,
        auto = "NEVER", -- shows by itself: NEVER (keys only) | ROUTE (while there is a way) | ALWAYS
        hideCombat = "NEVER", -- NEVER | ALWAYS | AFOOT (not while mounted); a held key shows it all the same
        size = 150, shape = "SQUARE", -- SQUARE | ROUND
        x = 0, y = -207, -- its centre from the middle of the screen
        dragAxis = "FREE", -- how the mouse moves it: FREE | X (sideways) | Y (up and down)
        layer = "HIGH", -- LOW (behind bars and windows) | HIGH (over them) | DIALOG (over nearly everything)
        locked = true,
        panBack = 2, -- seconds until a map pulled with Shift and the mouse goes back to the player
        home = 100, -- the default zoom: Shift and a right-click on the map go back to it
        reach = 100, wheel = "AUTO", -- AUTO (anywhere while a key is held, else over the map) | OVER | OFF
        speedZoom = true, -- further out while the player is fast
        northUp = false, ahead = 0.55, -- the player so far below the centre (0-0.7 of the way to the edge); not with north up
        lineColor = "ACCENT", lineCustom = nil, lineWidth = 2, dotted = false,
        goalPointer = true, showName = true, showDistance = true, showTime = true,
        alpha = 1, light = 0.65, ground = 1, panel = 1, -- opacity of all; brightness and opacity of the ground; opacity behind it
        border = true, letters = "NORTH", -- NORTH | ALL | OFF
        markSize = 20,
        markTargets = true, markCorpse = true, markGroup = true, markFlights = false, markScale = 1, -- other places (Marks.lua)
        trail = true, trailMinutes = 10, -- where the player has walked (Trail.lua)
        caves = true, -- the inside of caves, from OpenMap (Cave.lua)
    },
}

host.PackCore(ns, { db = "BeautifulSkinsOverlayMapDB", setup = function(db)
    local map = db.map
    if type(map) == "table" and type(map.hideCombat) == "boolean" then map.hideCombat = map.hideCombat and "ALWAYS" or "NEVER" end -- once a yes or no
end })

local ROUTERS = { "PATHLAB", "SPF" }

-- One of the route addons is there. Without one there is no way to show, and the map stays off.
function ns.HasRouter()
    for _, key in ipairs(ROUTERS) do
        if ns.navigation.Engines[key].Available() then return true end
    end
    return false
end

-- The route addon whose way is shown, and what it is on: the one the navigation leads with, else the first with a goal.
function ns.Router()
    local engines = ns.navigation.Engines
    local leading = ns.navigation.NavigationOn() and engines.Current() or nil
    local state = leading and leading.Walks and leading.State()
    if state and state.goal then return leading, state end
    for _, key in ipairs(ROUTERS) do
        local engine = engines[key]
        state = engine ~= leading and engine.Available() and engine.State()
        if state and state.goal then return engine, state end
    end
end

function ns.On()
    return ns.db and ns.db.map.enabled == true and ns.HasRouter() or false
end

function ns.ResetToDefaults()
    if not ns.db then return end
    local on = ns.db.map.enabled
    ns.db.map = ns.DeepCopy(ns.DEFAULTS.map)
    ns.db.map.enabled = on
    ns.Window.Restart()
end

local function Lock(locked)
    ns.db.map.locked = locked
    ns.RefreshAll()
end

SLASH_BEAUTIFULOVERLAY1 = "/boverlay"
SlashCmdList["BEAUTIFULOVERLAY"] = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(%S*)")
    if cmd == "" or cmd == "options" then
        host.OpenOptions("overlay.show")
    elseif cmd == "on" and not ns.HasRouter() then
        ns.Say(L["The overlay map needs PathLab or ShortestPathForever."])
    elseif cmd == "on" or cmd == "off" then
        ns.db.map.enabled = cmd == "on"
        ns.RefreshAll()
        if ns.NoWayToSee() then
            ns.Say(L["The overlay map is on. Give it a key in the options (/boverlay), or let it show by itself there."])
        end
    elseif cmd == "toggle" then
        BeautifulSkins_OverlayKey("toggle", "down")
    elseif cmd == "lock" or cmd == "unlock" then
        Lock(cmd == "lock")
    elseif cmd == "info" then
        ns.Window.Info()
    else
        ns.Say(L["Usage: /boverlay [on|off|toggle|lock|unlock|info]"])
    end
end

host.RegisterPack(ns, {
    key = "OverlayMap",
    title = "Overlay map",
    modules = function() return ns.OptionModules() end,
    status = function() return ns.On() and L["on"] or L["off"] end,
    commands = function()
        return { L["/boverlay on | off - switch the overlay map on or off"], L["/boverlay toggle - show or hide it"],
            L["/boverlay lock | unlock - lock it, or move and resize it"] }
    end,
    actions = function()
        if not ns.On() then return {} end
        local locked = ns.db.map.locked
        return {
            { text = L["Show or hide the overlay map"], fn = function() BeautifulSkins_OverlayKey("toggle", "down") end },
            { text = locked and L["Move the overlay map"] or L["Lock the overlay map"], fn = function() Lock(not locked) end },
        }
    end,
})
