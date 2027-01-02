-- Options of the navigation as row data for the host's options window (row types: the host's Settings\Settings.lua,
-- helpers: Settings\Rows.lua): targets and route, the arrow with a live preview, and only next to ShortestPathForever
-- (SPF) the pages for its map drawing, compass and journey; PathLab adds its line to the map page. Options write ns.db and ask for a refresh; rows of SPF's own
-- settings go through ns.SPF, which remembers the value of before.
local _, ns = ...
local L = ns.L

-- After a change: route = targets and routes change (Nav.lua), guideArrow = RestedXP's arrow, spf = SPF's counterpart
-- follows ({ key, value }).
local function Changed(opt)
    if opt.spf then ns.SPF.Set(opt.spf()) end
    if opt.guideArrow then ns.GuideArrow.OnOptionChanged() end
    if opt.route then ns.Nav.OnOptionChanged() else ns.RefreshAll() end
end

local kit = ns.host.RowKit(ns, Changed)
local Row, ColorRow, ColorOf, Header, Note, Percent = kit.Row, kit.ColorRow, kit.ColorOf, kit.Header, kit.Note, kit.Percent

local function Nav() return ns.db.nav end
local ArrowOn = ns.NavigationOn
local function HasSPF() return ns.SPF.Loaded() end
local function HasPathLab() return ns.Engines.PATHLAB.Available() end
local function HasJournal() return ns.Journal.Installed() end
local function HasRXP() return ns.Rxp() ~= nil end
local function GameMarkerOn() return ArrowOn() and Nav().gameMarker == true and ns.GameMarker.Available() end
local function Leads(key) return ns.Engines.Current().key == key end

-- A setting that lives in SPF. kind: toggle | slider | dropdown (values/order as Row; the value is SPF's string).
local function SpfRow(key, kind, text, opt)
    opt = opt or {}
    local row = {
        type = kind, text = L[text], tip = opt.tip and L[opt.tip] or nil,
        min = opt.min, max = opt.max, step = opt.step,
        enabled = function() return ns.SPF.Has(key) end,
        get = function()
            local v = ns.SPF.Get(key)
            if kind == "toggle" then return v == true end
            if kind == "dropdown" then return type(v) == "string" and v or opt.default end
            return type(v) == "number" and v or opt.min
        end,
        set = function(v) ns.SPF.Set(key, v) end,
    }
    if kind == "dropdown" then row.values = kit.Values(opt.values, opt.order) end
    return row
end

---------------------------------------------------------------------------
-- Targets & route
---------------------------------------------------------------------------

-- Also for the setup window (Setup.lua): labels by key, and their order.
ns.RouterChoices = kit.Values({ AUTO = L["Automatic"], SPF = "ShortestPathForever", PATHLAB = "PathLab", DIRECT = L["Straight line"] },
    { "AUTO", "SPF", "PATHLAB", "DIRECT" })
ns.ListButtonChoices = kit.Values({ ALWAYS = L["Always"], HOVER = L["On mouseover"], OFF = L["Off"] },
    { "ALWAYS", "HOVER", "OFF" })

-- Who plans the way right now, and why it is not the chosen one.
local function RouterText()
    if not ArrowOn() then return L["Skins only: other addons keep their own targets, arrows and settings."] end
    local engine, configured = ns.Engines.Current()
    local version = engine.Version and engine.Version()
    local text = L["Planned by: %s"]:format(engine.title .. (version and " " .. version or ""))
    if configured ~= "AUTO" and configured ~= engine.key then
        text = text .. "\n" .. L["%s is not running, so the automatic order applies."]:format(ns.Engines[configured].title)
    end
    return text
end

-- "Skins only": one switch for each arrow another addon has on the screen.
local function OtherArrowRow(index)
    local entry = ns.OtherArrows.ALL[index]
    return {
        type = "toggle", text = L["Show the arrow of %s"]:format(entry.title),
        cond = function() return ns.OtherArrows.Found(entry) end,
        enabled = function() return not ArrowOn() end,
        get = function() return ns.OtherArrows.IsShown(entry.key) end,
        set = function(value)
            ns.OtherArrows.SetShown(entry.key, value)
            ns.Nav.OnOptionChanged()
        end,
        tip = L["Counts while the navigation is off. Off only hides the arrow: the addon keeps working and gets its setting back when you switch this on again."],
    }
end

local function TargetRows()
    local sizeGet, sizeSet = Percent(1)
    return {
        Header("NAVIGATION"),
        { type = "toggle", text = L["Navigation"], refresh = true, get = ns.NavigationOn, set = ns.SetNavigation,
            tip = L["One arrow for everything, with a target list and a marker in the world: it always points at the next waypoint on the way to your target. While it is on, ShortestPathForever and PathLab set no targets of their own, their arrows and RestedXP's are hidden, and Waypoint UI's \"RestedXP support\", \"Auto-Track Pin\", \"Use Waypoint UI Map Pins\" and \"Enable Pathfinding\" are off. Off: only the skins, and all of them get their settings back."] },
        { type = "button", text = L["Set up navigation"], onClick = function() ns.Setup.Open() end,
            tip = L["Opens the small window that asks whether you want the navigation, who plans the way, and how much of it you see."] },

        Header("ROUTE"),
        Row("nav", "router", "dropdown", "Who plans the way", {
            choices = ns.RouterChoices, page = true, route = true, enabled = ArrowOn,
            tip = "Automatic takes ShortestPathForever, else PathLab, else the straight line. A switch takes effect at once; your target moves along.",
        }),
        { type = "text", get = RouterText },
        Row("nav", "transports", "toggle", "Use teleports and the hearthstone", {
            enabled = function() return ArrowOn() and not Leads("DIRECT") end, route = true,
            spf = function() return "teleports", Nav().transports == true end,
            tip = "Off: the way is planned without teleports and hearthstone. Boats, zeppelins and flight paths are always used.",
        }),
        Row("nav", "stepEndOnly", "toggle", "Aim at the end of each walk only", {
            cond = HasSPF, enabled = function() return ArrowOn() and Leads("SPF") end,
            spf = function() return "guideStops", Nav().stepEndOnly == true end,
            tip = "ShortestPathForever marks only the end of each walking stretch instead of every bend.",
        }),

        Header("MARKER IN THE WORLD"),
        Row("nav", "worldMarker", "toggle", "Show a marker at the next waypoint", {
            route = true, enabled = ArrowOn,
            tip = "A symbol with the distance floats in the world at the place you go to next. Waypoint UI draws it, or the game's own marker. The arrow works without it.",
        }),
        Row("nav", "gameMarker", "toggle", "Show the game's marker", {
            page = true, enabled = function() return ArrowOn() and ns.GameMarker.Available() end,
            tip = "The game has a marker with the distance of its own, but keeps it invisible. This shows it: a stand-in for Waypoint UI, and only available while Waypoint UI is not running. It marks everything the game tracks, also quests and your own pins.",
        }),
        Row("nav", "gameMarkerColor", "dropdown", "Marker colour", {
            values = { ACCENT = L["Follow accent colour"], GAME = L["As in the game"], CUSTOM = L["Custom"] },
            order = { "ACCENT", "GAME", "CUSTOM" }, page = true, enabled = GameMarkerOn,
        }),
        ColorRow("Custom marker colour",
            function() return ColorOf(Nav().gameMarkerCustom, ns.FALLBACK_ACCENT) end,
            function(r, g, b) Nav().gameMarkerCustom = { r = r, g = g, b = b } end,
            { enabled = function() return GameMarkerOn() and Nav().gameMarkerColor == "CUSTOM" end, tip = "Set the colour to \"Custom\" first." }),
        Row("nav", "gameMarkerScale", "slider", "Marker size (%)", {
            min = 50, max = 200, step = 5, get = sizeGet, set = sizeSet, enabled = GameMarkerOn,
        }),

        Header("TARGETS"),
        Note(L["Your own choice leads first: a target from the list, a pin on the map or a journey started in the route addon. Then a running route of the Dungeon Journal, the step of the guide and the quest you track."]),
        Row("nav", "journal", "toggle", "Lead the Dungeon Journal route with our arrow", {
            cond = HasJournal, route = true, enabled = ArrowOn,
            tip = "A route of Forever Dungeon Journal leads our arrow, step by step, and its golden arrow turns invisible. Its step list and its buttons stay. Off: the journal shows its own arrow again.",
        }),
        Row("nav", "followQuest", "toggle", "Follow the tracked quest", {
            route = true, enabled = ArrowOn,
            tip = "Without a running guide the arrow leads to the quest you track.",
        }),

        Header("ARROWS OF OTHER ADDONS", function() return #ns.OtherArrows.List() > 0 end),
        Row("guideArrow", "skin", "toggle", "Restyle RestedXP's arrow", {
            cond = HasRXP,
            tip = "RestedXP's own arrow with our shape, the accent colour and the skin font. You see it while the navigation is off, or when our arrow has no target. Size and place are set in RestedXP.",
        }),
        OtherArrowRow(1), OtherArrowRow(2), OtherArrowRow(3), OtherArrowRow(4),
        Row("guideArrow", "pathlab", "toggle", "Restyle PathLab's arrow", {
            cond = HasPathLab,
            tip = "PathLab's arrow on the screen with our shape, the accent colour and the skin font. Its place is set in PathLab.",
        }),
        Row("nav", "hideRxpArrow", "toggle", "Hide RestedXP's own arrow", {
            cond = HasRXP, guideArrow = true, enabled = ArrowOn,
            tip = "Makes RestedXP's arrow invisible while ours has a target, so only one arrow is shown. RestedXP keeps working behind it. Off shows it again and puts your previous RestedXP setting back.",
        }),

        Header("RESET"),
        { type = "button", text = L["Reset to defaults"], onClick = function()
            ns.host.Confirm("navReset", L["Reset every navigation option to its default?"], function()
                ns.ResetToDefaults()
                ns.Say(L["The navigation options were reset to the defaults."])
            end)
        end },
    }
end

---------------------------------------------------------------------------
-- The arrow
---------------------------------------------------------------------------

local function PreviewRow()
    return {
        type = "custom", height = ns.ARROW_PREVIEW_HEIGHT or 176,
        build = function(parent)
            local _, preview = ns.BuildArrowHeader(parent, 12)
            return preview
        end,
    }
end

local function ArrowRows()
    local scaleGet, scaleSet = Percent(0.70)
    return {
        PreviewRow(),
        Note(L["The navigation is off. Switch it on under Navigation > Targets & route or with /bnav setup."], function() return not ArrowOn() end),
        Header("LOOK"),
        Row("nav", "style", "dropdown", "Arrow style", {
            values = { CHEVRON = L["Chevron"], RING = L["Ring"], PILL = L["Pill"], CLASSIC = L["Classic"] },
            order = { "CHEVRON", "RING", "PILL", "CLASSIC" }, enabled = ArrowOn,
        }),
        Row("nav", "scale", "slider", "Size (%)", {
            min = 50, max = 200, step = 5, get = scaleGet, set = scaleSet, enabled = ArrowOn,
        }),
        Row("nav", "color", "dropdown", "Colour", {
            values = { ACCENT = L["Follow accent colour"], DIRECTION = L["By direction"], CUSTOM = L["Custom"] },
            order = { "ACCENT", "DIRECTION", "CUSTOM" }, page = true, enabled = ArrowOn,
        }),
        ColorRow("Custom arrow colour",
            function() return ColorOf(Nav().customColor, ns.FALLBACK_ACCENT) end,
            function(r, g, b) Nav().customColor = { r = r, g = g, b = b } end,
            { enabled = function() return ArrowOn() and Nav().color == "CUSTOM" end, tip = "Set the colour to \"Custom\" first." }),
        Row("nav", "alpha", "slider", "Opacity", { min = 0.2, max = 1, step = 0.05, enabled = ArrowOn }),

        Header("TEXTS"),
        Row("nav", "showDistance", "toggle", "Show distance", { enabled = ArrowOn }),
        Row("nav", "showETA", "toggle", "Show arrival time", { enabled = ArrowOn }),
        Row("nav", "showName", "toggle", "Show target name", { enabled = ArrowOn }),
        Row("nav", "listButton", "dropdown", "Target list button", {
            choices = ns.ListButtonChoices, enabled = ArrowOn,
            tip = "The button at the arrow that opens the list of all targets. The list also opens with a key, a right-click on the target button of the guide window and /bnav list. \"On mouseover\": invisible until you point at its place.",
        }),
        Row("nav", "listSide", "dropdown", "Place of the target list", {
            values = { BOTTOM = L["Below the arrow"], TOP = L["Above the arrow"] }, order = { "BOTTOM", "TOP" },
            enabled = function() return ArrowOn() and Nav().listButton ~= "OFF" end,
        }),
        Row("nav", "measure", "dropdown", "Unit", {
            values = { AUTO = L["Like the language (yards)"], m = L["Metres"], yd = L["Yards"] }, order = { "AUTO", "m", "yd" },
            spf = function() return "metres", ns.UnitWord() == "m" end,
        }),

        Header("POSITION"),
        Row("nav", "locked", "toggle", "Lock position", {
            enabled = ArrowOn,
            tip = "Off: drag the arrow with the left mouse button; right-click centres it horizontally.",
        }),
        Row("nav", "centerLock", "toggle", "Keep arrow centred", {
            enabled = ArrowOn,
            tip = "Keeps the arrow on the vertical centre line of the screen. When unlocked, dragging only moves it up and down.",
        }),
        Row("nav", "hideCombat", "toggle", "Hide in combat", { enabled = ArrowOn }),
        { type = "button", text = L["Reset arrow position"], onClick = function() ns.ResetArrowPosition() end },
    }
end

---------------------------------------------------------------------------
-- The maps (waypoint marks, and what ShortestPathForever and PathLab draw there), SPF's compass and journey section
---------------------------------------------------------------------------

local function PathLabRows()
    local tip = "PathLab's way as dots instead of its line. Colours and line width stay as set in PathLab, which also decides whether it shows the way there at all."
    return {
        Header("PATHLAB'S LINE"),
        Row("nav", "pathlabDotsMap", "toggle", "Dotted line on the world map", { tip = tip }),
        Row("nav", "pathlabDotsMinimap", "toggle", "Dotted line on the minimap", { tip = tip }),
    }
end

-- The accent colour of the marks: with ShortestPathForever its routes too, without it the waypoint marks alone.
local function AccentRow()
    if HasSPF() then
        return Row("spfSkin", "minimapRoute", "toggle", "Route and markers in the accent colour", {
            tip = "The route, its stops and its waypoint marks take the accent colour on the minimap, the world map, the compass and the screen, instead of one colour per way of travel, and so do the boat and zeppelin lines of a hovered dock. Transport and flight master icons keep their look. Every waypoint takes it too, on OpenMap's map and on the minimap. Off gives the addons' own colours back.",
        })
    end
    return Row("spfSkin", "minimapRoute", "toggle", "Waypoint marks in the accent colour", {
        tip = "The mark of the game's waypoint takes the accent colour on the minimap and on OpenMap's map. A route addon's line keeps its own colours.",
    })
end

local function SpfMapRows()
    return {
        Header("MAP"),
        AccentRow(),
        SpfRow("mapRoutes", "toggle", "Show routes on the world map", {
            tip = "Boat and zeppelin routes, drawn while you point at a dock.",
        }),
        SpfRow("pins", "toggle", "Show boats and zeppelins", { tip = "On the world map." }),
        SpfRow("mapPinScale", "slider", "Pin size (%)", { min = 25, max = 200, step = 5 }),
        SpfRow("transit", "toggle", "Show lifts and tram"),
        SpfRow("portals", "toggle", "Show portals"),
        SpfRow("mapFlightMasters", "toggle", "Show flight masters"),
        SpfRow("flightPinScale", "slider", "Flight master size (%)", { min = 25, max = 200, step = 5 }),
        SpfRow("keepOriginalMapIcons", "toggle", "Keep original map icons when routing", {
            tip = "Put the journey's destination pin behind the original world map icon.",
        }),
        Header("WALKING LINE"),
        SpfRow("routeStyle", "dropdown", "Line style", {
            values = { dotted = L["Dotted"], solid = L["Solid"] }, order = { "dotted", "solid" }, default = "dotted",
            tip = "The walking line on the world map and the minimap.",
        }),
        SpfRow("mapLine", "toggle", "Line on the world map", {
            tip = "Draws the walking route on the world map. With it off, the destination pin, arrow and tracker still guide you.",
        }),
        SpfRow("laterLegs", "toggle", "Line to later stops", {
            tip = "Draws the legs after the current stop, faded, on the world map. Off, only the current leg and the pins stay.",
        }),
        Header("MINIMAP"),
        SpfRow("minimapPins", "toggle", "Show minimap pins"),
        SpfRow("minimapPinScale", "slider", "Minimap pin size (%)", { min = 25, max = 200, step = 5 }),
        SpfRow("minimapLine", "toggle", "Show minimap trail", {
            tip = "Draws the walking route on the minimap. With it off, the destination pin, arrow and tracker still guide you.",
        }),
        SpfRow("minimapRouteScale", "slider", "Minimap walking route size (%)", {
            min = 25, max = 100, step = 5, tip = "Sizes the walking dots on the minimap.",
        }),
    }
end

local function MapRows()
    local rows = HasSPF() and SpfMapRows() or { Header("MAP"), AccentRow() }
    if HasPathLab() then
        for _, row in ipairs(PathLabRows()) do rows[#rows + 1] = row end
    end
    return rows
end

local function CompassRows()
    local skinned = function() return ns.db.spfSkin.journey end
    return {
        Header("COMPASS BAR"),
        SpfRow("compass", "toggle", "Show compass bar"),
        SpfRow("compassWithoutJourney", "toggle", "Keep the compass visible without a journey", {
            tip = "Shows your heading when there are no directions to follow. Requires Show the compass.",
        }),
        SpfRow("compassScale", "slider", "Compass size (%)", { min = 50, max = 200, step = 10 }),
        SpfRow("compassBackground", "slider", "Compass background (%)", { min = 0, max = 80, step = 10 }),
        SpfRow("compassTime", "toggle", "Show the time left under the compass"),
        Row("spfSkin", "compass", "toggle", "Restyle the compass", {
            tip = "Ticks, letters and the centre mark in the skin look: accent colour for north, the centre and the walking marks, the skin font, the window colour behind the band. Off gives ShortestPathForever's own look back.",
        }),
        Header("JOURNEY"),
        SpfRow("journeyTracker", "toggle", "Show journey in tracker", {
            tip = "ShortestPathForever's Journey section in the objective tracker column: where you are going, the time left and each step.",
        }),
        Row("spfSkin", "journey", "toggle", "Restyle the journey", {
            page = true,
            tip = "The Journey section in the look of the quest tracker: header in the accent colour with a thin line, matching fonts and text colours, a dark panel behind it. Off gives ShortestPathForever's own look back.",
        }),
        Row("spfSkin", "journeyBackground", "slider", "Journey background (%)", {
            min = 0, max = 100, step = 5, enabled = skinned,
            tip = "Opacity of the panel behind the Journey. Its colour is the one of the EllesmereUI quest tracker, otherwise the window colour. 0 shows no panel.",
        }),
        Row("spfSkin", "currentAccent", "toggle", "Current step in the accent colour", {
            enabled = skinned, tip = "Off: the current step is white.",
        }),
        SpfRow("trackerHeight", "slider", "Journey tracker height", {
            min = 100, max = 400, step = 20,
            tip = "Limits the Journey section to this height; longer journeys scroll inside it.",
        }),
    }
end

---------------------------------------------------------------------------
-- Module (registered with the host in Core.lua)
---------------------------------------------------------------------------

function ns.OptionModules()
    local pages = {
        { key = "nav.targets", label = L["Targets & route"], rows = TargetRows },
        { key = "nav.arrow", label = L["Arrow"], rows = ArrowRows },
    }
    pages[#pages + 1] = { key = "nav.map", label = L["Way on the map"], rows = MapRows }
    if HasSPF() then
        pages[#pages + 1] = { key = "nav.compass", label = L["Compass & journey"], rows = CompassRows }
    end
    return { { key = "Navigation", title = L["Navigation"], desc = L["One arrow to the next waypoint: targets, route and look."], pages = pages } }
end
