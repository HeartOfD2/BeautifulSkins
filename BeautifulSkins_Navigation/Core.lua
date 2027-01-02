-- Navigation pack core: defaults, takeover of the settings that lived in the RestedXP pack, look sources, slash command.
-- How the pack works: Sources.lua gives targets, Nav.lua decides which one leads and hands it to a route addon
-- (Engines.lua, EngineSPF.lua, EnginePathLab.lua, or straight ahead), Arrow.lua draws the way to that addon's next point.
-- Held.lua keeps other addons' settings that we change; Marker.lua is all about the game's one waypoint.
local _, ns = ...
local host = ns.host
host.PackLocale(ns) -- the host chose the language before it loads packs
local L = ns.L

local DB_NAME = "BeautifulSkinsNavigationDB"

ns.DEFAULTS = {
    nav = {
        -- The switch of the whole navigation (arrow, target list, marker in the world), the player's choice: off, the pack
        -- only skins and leaves targets, routes and other addons' settings alone (ns.NavigationOn).
        showArrow = false,
        router = "AUTO", -- AUTO | SPF | PATHLAB | DIRECT (Engines.lua)
        followQuest = true, -- without a guide the quest the player tracks is the target
        worldMarker = true, -- the next waypoint also as the game's waypoint (marker in the world, Waypoint UI)
        gameMarker = true, -- the game's own marker in the world, invisible on Forever; only without Waypoint UI (GameMarker.lua)
        gameMarkerColor = "ACCENT", gameMarkerCustom = nil, gameMarkerScale = 1.0, -- ACCENT | GAME | CUSTOM
        transports = true, stepEndOnly = false, hideRxpArrow = true,
        journal = true, -- Forever Dungeon Journal's route leads our arrow, its own goes invisible (Journal.lua)
        style = "CHEVRON", scale = 0.70, color = "ACCENT", customColor = nil, alpha = 1.0,
        showDistance = true, showETA = true, showName = true,
        measure = "AUTO", -- the word behind a distance: AUTO (by language: "m" in German, else "yd") | m | yd
        listButton = "HOVER", -- target list button at the arrow: ALWAYS | HOVER (invisible until the mouse is on it) | OFF
        listSide = "BOTTOM", -- BOTTOM | TOP: under or above the arrow
        pathlabDotsMap = false, pathlabDotsMinimap = false, -- PathLab's way as dots instead of its line (PathLabDots.lua)
        hideCombat = false, locked = true, centerLock = false, point = { "TOP", "UIParent", "TOP", 0, -120 },
    },
    spfSkin = {
        journey = true, -- ShortestPathForever's Journey section in the tracker column in our look
        journeyBackground = 75, -- opacity (%) of the panel behind the Journey; 0 = none
        currentAccent = true, -- the current journey step in the accent colour (off: white)
        compass = true, -- ShortestPathForever's compass in our look
        minimapRoute = true, -- waypoint marks, and ShortestPathForever's routes and markers, in the accent colour
    },
    -- the arrows of RestedXP and PathLab in our look (GuideArrowSkin.lua, PathLabArrow.lua)
    guideArrow = { skin = true, pathlab = true },
    hiddenArrows = {}, -- [key] = true: arrows of other addons the player does not want with "skins only" (OtherArrows.lua)
    -- optIn = the navigation was switched off for everyone once (OptIn below); setupSeen = the setup window was closed (Setup.lua)
    held = {}, -- [addon][key] = { was, set }: settings of other addons we changed (Held.lua)
    choices = {}, -- [character] = the target the player chose (Nav.lua)
    journalReleased = {}, -- [character] = true: the player switched away from the journal's route (Journal.lua)
    quests = {}, -- [character] = the quest the player tracks (Sources.lua)
}

local function RestedXPPack()
    local entry = host.Packs.byKey.RestedXP
    local pack = entry and entry.status == "loaded" and entry.ns
    return type(pack) == "table" and pack or nil
end

---------------------------------------------------------------------------
-- Takeover: up to 0.2.26 the arrow belonged to the RestedXP pack
---------------------------------------------------------------------------

local function Same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for key, value in pairs(a) do
        if not Same(value, b[key]) then return false end
    end
    for key in pairs(b) do
        if a[key] == nil then return false end
    end
    return true
end

-- Nothing of these options was changed yet (missing ones have their default).
local function Untouched(options, defaults)
    if type(options) ~= "table" then return true end
    for key, value in pairs(options) do
        if not Same(value, defaults[key]) then return false end
    end
    return true
end

-- The old notes go below those Held already made on a character without the RestedXP pack: the newer one stays, but where
-- it found the value the old bridge had set, only the old note knows the user's.
local function MergeNotes(db, held)
    if type(db.held) ~= "table" then db.held = {} end
    for addon, notes in pairs(held) do
        local mine = db.held[addon] or {}
        db.held[addon] = mine
        for key, note in pairs(notes) do
            if not mine[key] then
                mine[key] = note
            elseif mine[key].was == note.set then
                mine[key].was = note.was
            end
        end
    end
end

-- Notes of the old bridge about settings that Held keeps now: what the user had before we changed it.
local function TakeNotes(db, old)
    local held = {}
    local spf = type(old.spfBackup) == "table" and ns.DeepCopy(old.spfBackup) or nil
    if spf then
        held.SPF = {}
        for key, ours in pairs({ arrow = true, restedxp = true, journey = true }) do
            if spf[key] ~= nil then held.SPF[key] = { was = spf[key], set = ours } end
            spf[key] = nil
        end
        for key, was in pairs(db.spfBackup or {}) do spf[key] = was end
        db.spfBackup = next(spf) ~= nil and spf or nil
    end
    local wui = type(old.wuiBackups) == "table" and old.wuiBackups or {}
    if old.wuiBackup == true then wui.RestedXPSupportEnabled = true end
    for key, was in pairs(wui) do
        held.WUI = held.WUI or {}
        held.WUI[key] = { was = was ~= "unset" and was or nil, set = false }
    end
    MergeNotes(db, held)
end

-- Up to 0.3.0 the navigation was on from the start, and the saved settings hold every default: "on" does not tell whether
-- the player wanted it. So it goes off once for everyone (look and place stay), and the setup window offers it (Setup.lua).
local function OptIn(db)
    if db.optIn then return end
    db.optIn = true
    if type(db.nav) ~= "table" then return end
    db.nav.showArrow = nil
    if db.nav.listButton == "ALWAYS" then db.nav.listButton = nil end
end

-- The RestedXP pack is there only on characters with RestedXP, so this may come long after our first start: what the user
-- has set up here since then stays, and whether the navigation is on is never taken from there.
local function TakeOver(db)
    if db.takenOver then return end
    local pack = RestedXPPack()
    if pack and pack.Ready then pack.Ready() end
    local old = pack and pack.db or host.ImportedSettings("Navigation")
    if type(old) ~= "table" or type(old.nav) ~= "table" then return end
    db.takenOver = true
    if Untouched(db.spfSkin, ns.DEFAULTS.spfSkin) then db.spfSkin = ns.DeepCopy(old.spfSkin) end
    if db.rxpArrowBackup == nil then db.rxpArrowBackup = ns.DeepCopy(old.rxpArrowBackup) end
    TakeNotes(db, old)
    local on = type(db.nav) == "table" and db.nav.showArrow or nil
    if on then db.nav.showArrow = nil end
    if not Untouched(db.nav, ns.DEFAULTS.nav) then
        db.nav.showArrow = on
        return
    end
    db.nav, db.navScaleMigrated = ns.DeepCopy(old.nav), old.navScaleMigrated
    db.nav.router = db.nav.source == "RXP" and "DIRECT" or "AUTO"
    db.nav.source, db.nav.nextMarker, db.nav.rememberJourney = nil, nil, nil -- options that are gone
    db.nav.showArrow = on
end

-- Up to 0.3.x "metres" was the default in every language and saved as such: only "yards" was a choice.
local function Measure(nav)
    if type(nav) ~= "table" or nav.unit == nil then return end
    if nav.unit == "yd" then nav.measure = "yd" end
    nav.unit = nil
end

host.PackCore(ns, { db = DB_NAME, setup = function(db)
    OptIn(db)
    Measure(db.nav)
    TakeOver(db)
    Measure(db.nav)
end })

---------------------------------------------------------------------------
-- Skins only, or the navigation too
---------------------------------------------------------------------------

function ns.NavigationOn()
    return ns.db and ns.db.nav.showArrow == true or false
end

function ns.SetNavigation(on)
    ns.db.nav.showArrow = on and true or false
    ns.Nav.OnOptionChanged()
    local pack = RestedXPPack()
    if pack then pack.RefreshAll() end -- the target button of the guide window
end

---------------------------------------------------------------------------
-- Look: next to the guide window the arrow keeps its colours, font and "skinning off in EllesmereUI"
---------------------------------------------------------------------------

function ns.Accent()
    local pack = RestedXPPack()
    if pack then return pack.Accent() end
    local a = host.Theme.Get("user").accent
    return a[1], a[2], a[3]
end

function ns.Font()
    local pack = RestedXPPack()
    if pack then return pack.Font() end
    local path, flags = host.Theme.FontPath()
    if type(path) ~= "string" or path == "" then return STANDARD_TEXT_FONT, "" end
    return path, type(flags) == "string" and flags or ""
end

function ns.SkinningOff()
    local pack = RestedXPPack()
    if pack then return pack.SkinningOff() end
    return false
end

-- The user's own window colour r, g, b of the guide window, or nothing.
function ns.CustomBackground()
    local pack = RestedXPPack()
    if pack then return pack.CustomBackground() end
end

ns.PANEL_BG = { 0.069, 0.058, 0.047 }
ns.FALLBACK_ACCENT = { 12 / 255, 210 / 255, 157 / 255 }

---------------------------------------------------------------------------
-- Commands
---------------------------------------------------------------------------

function ns.OpenOptions(pageKey)
    host.OpenOptions(pageKey or "nav.targets")
end

-- "Reset to defaults" of the navigation pages: other addons get their values back first, then ours start again.
function ns.ResetToDefaults()
    if not ns.db then return end
    ns.SPF.RestoreAll()
    ns.GuideArrow.Restore()
    ns.Held.ReleaseAll()
    ns.db.nav = ns.DeepCopy(ns.DEFAULTS.nav)
    ns.db.spfSkin = ns.DeepCopy(ns.DEFAULTS.spfSkin)
    ns.db.guideArrow = ns.DeepCopy(ns.DEFAULTS.guideArrow)
    ns.db.hiddenArrows = {}
    ns.Nav.Reset()
    ns.RefreshAll()
end

SLASH_BEAUTIFULNAVIGATION1 = "/bnav"
SlashCmdList["BEAUTIFULNAVIGATION"] = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(%S*)")
    if cmd == "" or cmd == "options" then
        ns.OpenOptions()
    elseif cmd == "debug" then
        ns.NavDebug()
    elseif cmd == "setup" then
        ns.Setup.Open()
    elseif cmd == "lock" or cmd == "unlock" then
        ns.SetArrowLocked(cmd == "lock")
    elseif cmd == "target" then
        ns.Nav.Switch(false)
    elseif cmd == "auto" then
        ns.Nav.Switch(true)
    elseif cmd == "list" then
        ns.TargetList.Open()
    elseif cmd == "spf" then
        ns.SPFSkinDebug()
    else
        ns.Say(L["Usage: /bnav [setup|list|target|auto|lock|unlock|debug|spf]"])
    end
end

-- What the other packs may use (guide window: header button, tooltip; /brxp keeps its old words).
host.Nav = {
    Active = ns.NavigationOn,
    Switch = function(guideOnly) ns.Nav.Switch(guideOnly) end,
    AddTooltip = function(tooltip) ns.Nav.AddTooltip(tooltip) end,
    OpenList = function(anchor) ns.TargetList.Open(anchor) end,
    Debug = function() ns.NavDebug() end,
    SkinDebug = function() ns.SPFSkinDebug() end,
    Lock = function(locked) ns.SetArrowLocked(locked) end,
    Refresh = function() ns.RefreshAll() end, -- colour, font or skinning of the guide window changed: ours follow it
}

host.RegisterPack(ns, {
    key = "Navigation",
    title = "Navigation",
    modules = function() return ns.OptionModules() end,
    status = function()
        if not ns.db then return "" end
        if not ns.NavigationOn() then return L["skins only"] end
        return L["navigation on, routes: %s"]:format(ns.Engines.Current().title)
    end,
    commands = function()
        return { L["/bnav setup - skins only, or the navigation too"], L["/bnav list - open the target list"], L["/bnav lock | unlock - lock or unlock the arrow"], L["/bnav target | auto - switch the arrow target"] }
    end,
    actions = function()
        local setup = { text = L["Set up navigation"], fn = function() ns.Setup.Open() end }
        if not ns.NavigationOn() then return { setup } end
        local locked = ns.db.nav.locked
        return {
            setup,
            { text = L["Target list"], fn = function() ns.TargetList.Open() end },
            { text = locked and L["Unlock the arrow"] or L["Lock the arrow"], fn = function() ns.SetArrowLocked(not locked) end },
            { text = L["Reset arrow position"], fn = function() ns.ResetArrowPosition() end },
        }
    end,
})
