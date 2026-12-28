-- Options of the overlay map as row data for the host's options window (row types: the host's Settings\Settings.lua,
-- helpers: Settings\Rows.lua). Options write ns.db and ask for a refresh.
local _, ns = ...
local L = ns.L

local kit = ns.host.RowKit(ns, function(opt)
    if opt.restart then ns.Window.Restart() else ns.RefreshAll() end
end)
local Row, ColorRow, ColorOf, Header, Note, Percent = kit.Row, kit.ColorRow, kit.ColorOf, kit.Header, kit.Note, kit.Percent

local On = ns.On
local function Map() return ns.db.map end

local function PercentRow(key, text, min, max, default, opt)
    opt = opt or {}
    local get, set = Percent(default)
    return Row("map", key, "slider", text, { min = min, max = max, step = 5, get = get, set = set, enabled = opt.enabled or On, tip = opt.tip })
end

-- Nothing would ever show it.
function ns.NoWayToSee()
    if not On() or Map().auto ~= "NEVER" then return false end
    return not (GetBindingKey("BSKINS_OVERLAY_HOLD") or GetBindingKey("BSKINS_OVERLAY_TOGGLE") or GetBindingKey("BSKINS_OVERLAY_WHOLE"))
end

local function HalfOf(size) return math.floor((size or 0) / 2 + 0.5) end

-- x or y = nil: stays as it is.
local function PlaceButton(text, x, y)
    return { type = "button", text = L[text], enabled = On, onClick = function()
        Map().x, Map().y = x or Map().x, y or Map().y
        ns.RefreshAll()
    end }
end

ns.ShowChoices = kit.Values({ NEVER = L["Never (keys only)"], ROUTE = L["While there is a route"], ALWAYS = L["Always"] }, { "NEVER", "ROUTE", "ALWAYS" })

local function ShowRows()
    return {
        Header("OVERLAY MAP"),
        Row("map", "enabled", "toggle", "Overlay map", {
            page = true, restart = true, enabled = ns.HasRouter,
            tip = "A second small map over the game: you on it, the ground around you and the way of PathLab or ShortestPathForever. Your minimap stays as it is. It shows neither herbs nor ores, and nothing in dungeons.",
        }),
        { type = "text", get = function()
            if not ns.HasRouter() then return L["The overlay map needs PathLab or ShortestPathForever."] end
            if ns.NoWayToSee() then return L["Give it a key below, or let it show by itself."] end
            return L["It shows the way of PathLab or ShortestPathForever."]
        end },

        Header("KEYS"),
        ns.Keys.Row("BSKINS_OVERLAY_HOLD", "Show while held", "The map is there as long as you hold the key."),
        ns.Keys.Row("BSKINS_OVERLAY_TOGGLE", "Show or hide", "One press shows the map, the next one hides it."),
        ns.Keys.Row("BSKINS_OVERLAY_WHOLE", "Whole route while held", "Zooms out as long as you hold the key, until the whole way on this continent fits."),

        Header("WHEN IT SHOWS"),
        Row("map", "auto", "dropdown", "Show by itself", {
            choices = ns.ShowChoices, enabled = On, restart = true,
            tip = "The key for \"Show or hide\" works with each of them.",
        }),
        Row("map", "hideCombat", "dropdown", "Hide in combat", {
            values = { NEVER = L["No"], ALWAYS = L["Yes"], AFOOT = L["Yes, but not while mounted"] },
            order = { "NEVER", "ALWAYS", "AFOOT" }, enabled = On, restart = true,
            tip = "Travel forms and flight paths count as mounted. A held key shows the map in combat too.",
        }),

        Header("PLACE AND SIZE"),
        Row("map", "locked", "toggle", "Lock the overlay map", {
            enabled = On, page = true,
            tip = "Off: the map stays visible, drag it with the left mouse button and pull its corner to resize it. Locked, clicks go through it.",
        }),
        Row("map", "size", "slider", "Size", { min = ns.SIZE_MIN, max = ns.SIZE_MAX, step = 10, enabled = On }),
        Row("map", "x", "slider", "Sideways", {
            min = -HalfOf(UIParent:GetWidth()), max = HalfOf(UIParent:GetWidth()), step = 1, enabled = On,
            tip = "0 is the middle of the screen, less is further left.",
        }),
        Row("map", "y", "slider", "Up and down", {
            min = -HalfOf(UIParent:GetHeight()), max = HalfOf(UIParent:GetHeight()), step = 1, enabled = On,
            tip = "0 is the middle of the screen, less is further down.",
        }),
        Row("map", "layer", "dropdown", "Layer", {
            values = { LOW = L["Behind bars and windows"], HIGH = L["In front of bars and windows"], DIALOG = L["In front of nearly everything"] },
            order = { "LOW", "HIGH", "DIALOG" }, enabled = On,
            tip = "While you hold its key or while it is not locked, the map is always in front of bars and windows.",
        }),
        PlaceButton("Centre it sideways", 0, nil),
        PlaceButton("Centre it up and down", nil, 0),
        PlaceButton("Back to its first place", ns.DEFAULTS.map.x, ns.DEFAULTS.map.y),
        Row("map", "dragAxis", "dropdown", "Drag with the mouse", {
            values = { FREE = L["In any direction"], X = L["Only sideways"], Y = L["Only up and down"] },
            order = { "FREE", "X", "Y" }, enabled = On, tip = "Counts while the map is not locked.",
        }),

        Header("ZOOM AND VIEW"),
        Row("map", "reach", "slider", "Yards to the edge", {
            min = ns.REACH_MIN, max = 1500, step = 5, enabled = On, -- a longer slider could not be set finely
            get = function(v) return math.floor(v + 0.5) end,
            tip = "The mouse wheel changes this too and goes on to 10,000 yards, most of a continent. The game's minimap goes from 67 to 233 yards.",
        }),
        Row("map", "home", "slider", "Default zoom (yards to the edge)", {
            min = ns.REACH_MIN, max = 1500, step = 5, enabled = On,
            tip = "Hold Shift and right-click the map to go back to this zoom, also while the map is locked.",
        }),
        Row("map", "wheel", "dropdown", "Zoom with the mouse wheel", {
            values = { AUTO = L["Anywhere while a key is held"], OVER = L["Only over the map"], OFF = L["Off"] },
            order = { "AUTO", "OVER", "OFF" }, enabled = On,
            tip = "\"Anywhere while a key is held\" also zooms over the map without a key.",
        }),
        Row("map", "speedZoom", "toggle", "Zoom out when you are fast", {
            enabled = On, tip = "Mounted or in flight you see further ahead.",
        }),
        Row("map", "northUp", "toggle", "North is up", {
            enabled = On, page = true, tip = "Off: up is where you look, and the map turns with you.",
        }),
        PercentRow("ahead", "See more ahead (%)", 0, 70, 0.55, {
            enabled = function() return On() and not Map().northUp end,
            tip = "Moves you down from the middle, so that more of the way ahead is on the map.",
        }),

        Header("LOOK AROUND"),
        { type = "text", text = L["Hold Shift and pull the map with the left mouse button to look somewhere else. This works while it is locked too."] },
        Row("map", "panBack", "slider", "Back to you after (seconds)", {
            min = 1, max = 30, step = 1, enabled = On,
            tip = "Counts from when you let go of the map or last turned the wheel. Then it goes back to your place, with \"See more ahead\" as you set it.",
        }),

        Header("RESET"),
        { type = "button", text = L["Reset to defaults"], enabled = On, onClick = function()
            ns.host.Confirm("overlayReset", L["Reset every option of the overlay map to its default? Your keys stay."], ns.ResetToDefaults)
        end },
    }
end

local function LookRows()
    return {
        Note(L["The overlay map is off. Switch it on under Overlay map > Display & keys."], function() return not On() end),
        Header("MAP"),
        Row("map", "shape", "dropdown", "Shape", {
            values = { SQUARE = L["Square"], ROUND = L["Circle"] }, order = { "SQUARE", "ROUND" }, enabled = On,
        }),
        PercentRow("alpha", "Opacity (%)", 20, 100, 1),
        PercentRow("light", "Brightness of the ground (%)", 30, 100, 0.65),
        PercentRow("ground", "Opacity of the ground (%)", 0, 100, 1),
        PercentRow("panel", "Opacity of the background (%)", 0, 100, 1, { tip = "What lies behind the ground: you see it indoors and where the ground is see-through." }),
        Row("map", "border", "toggle", "Border", { enabled = On }),
        Row("map", "letters", "dropdown", "Points of the compass", {
            values = { NORTH = L["North only"], ALL = L["All four"], OFF = L["Off"] }, order = { "NORTH", "ALL", "OFF" }, enabled = On,
        }),
        Row("map", "markSize", "slider", "Size of your arrow", { min = 14, max = 48, step = 2, enabled = On }),

        Header("LINE"),
        Row("map", "lineColor", "dropdown", "Colour", {
            values = { ACCENT = L["Follow accent colour"], CUSTOM = L["Custom"] }, order = { "ACCENT", "CUSTOM" }, page = true, enabled = On,
        }),
        ColorRow("Custom line colour",
            function() return ColorOf(Map().lineCustom, ns.navigation.FALLBACK_ACCENT) end,
            function(r, g, b) Map().lineCustom = { r = r, g = g, b = b } end,
            { enabled = function() return On() and Map().lineColor == "CUSTOM" end, tip = "Set the colour to \"Custom\" first." }),
        Row("map", "lineWidth", "slider", "Width", { min = 2, max = 12, step = 1, enabled = On }),
        Row("map", "dotted", "toggle", "Dotted", { enabled = On }),

        Header("GOAL"),
        Row("map", "goalPointer", "toggle", "Pointer at the edge", {
            enabled = On, tip = "Shows the direction of the goal while it is not on the map.",
        }),
        Row("map", "showName", "toggle", "Show target name", { enabled = On }),
        Row("map", "showDistance", "toggle", "Show distance", { enabled = On }),
        Row("map", "showTime", "toggle", "Show arrival time", { enabled = On, tip = "Also the next boat, portal or flight." }),
    }
end

local function Caves() return On() and ns.Cave.Available() end

local function PointRows()
    return {
        Note(L["The overlay map is off. Switch it on under Overlay map > Display & keys."], function() return not On() end),
        Header("PLACES"),
        Row("map", "markTargets", "toggle", "Other targets", {
            enabled = On, tip = "The targets of the navigation's target list, beside the one you follow: guide, tracked quests, hunts and more.",
        }),
        Row("map", "markCorpse", "toggle", "Your corpse", { enabled = On }),
        Row("map", "markGroup", "toggle", "Group members", { enabled = On, tip = "In their class colour, while they are on your continent." }),
        Row("map", "markFlights", "toggle", "Flight masters", {
            enabled = On, tip = "Those of your faction and the neutral ones. The game does not tell which of them you know.",
        }),
        PercentRow("markScale", "Size of the places (%)", 60, 200, 1),

        Header("TRAIL"),
        Row("map", "trail", "toggle", "Where you have walked", {
            enabled = On, tip = "Faint dots behind you, also of the time the map was hidden. They are gone after a /reload.",
        }),
        Row("map", "trailMinutes", "slider", "Keep it for (minutes)", {
            min = 1, max = 60, step = 1, enabled = function() return On() and Map().trail end,
        }),

        Header("CAVES"),
        Row("map", "caves", "toggle", "The inside of caves", {
            enabled = Caves, tip = "The game's pictures of caves and underground cities while you are in them. Their places come from the addon OpenMap.",
        }),
        { type = "text", get = function()
            if ns.Cave.Available() then return L["Houses stay without a picture, except right above a cave."] end
            return L["This needs the addon OpenMap, which knows where the pictures lie."]
        end },
    }
end

function ns.OptionModules()
    return { { key = "OverlayMap", title = L["Overlay map"], desc = L["A second small map over the game that shows the way."], pages = {
        { key = "overlay.show", label = L["Display & keys"], rows = ShowRows },
        { key = "overlay.points", label = L["On the map"], rows = PointRows },
        { key = "overlay.look", label = L["Look"], rows = LookRows },
    } } }
end
