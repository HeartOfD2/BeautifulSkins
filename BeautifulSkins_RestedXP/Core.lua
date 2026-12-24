-- RestedXP pack core (formerly the addon EUI RestedXP Skin): defaults, look sources and the slash command. Look, language,
-- the options window and the life of a pack (Core/PackCore.lua) belong to the host (ns.host). The arrow and everything
-- about routes is the navigation pack's; /brxp still answers for it.
local addonName, ns = ...
local host = ns.host
host.PackLocale(ns) -- the host chose the language before it loads packs
local L = ns.L

local DB_NAME = "BeautifulSkinsRestedXPDB"

-- Missing keys are filled in recursively on ADDON_LOADED.
ns.DEFAULTS = {
    launches = 0, -- SavedVariables smoke counter for /euirxp probe
    guide = {
        enabled = true, layout = "COMPACT", alpha = 0.90,
        width = 0, -- 0 = keep RXP's current window width; 240-480 = width the user chose
        followAccent = true, customColor = { r = 12 / 255, g = 210 / 255, b = 157 / 255 },
        tint = 0.12, header = true, border = "THIN",
        growth = "UP", -- the window grows upwards (bottom edge stays) or "DOWN" (top edge stays)
        background = { r = 0x16 / 255, g = 0x16 / 255, b = 0x18 / 255 }, -- false = accent-tinted window colour; {r, g, b} = the user's own, default 161618
        upcoming = 3, stepNumbers = true, progress = true,
        lockBoxes = true,
        boxEdge = "AUTO", boxAlong = 0, -- window edge of the step boxes (AUTO|BOTTOM|TOP|LEFT|RIGHT) and the distance along it
        dockParty = true, -- RestedXP's group steps window sits on an edge of the guide window
        partyEdge = "RIGHT", partyAlong = 0, -- its edge (BOTTOM|LEFT|RIGHT) and the distance from the top (left end on TOP/BOTTOM)
        hideCombat = false, hideInstance = false, blockV2 = true, animations = "SUBTLE",
        font = "EUI", -- "EUI" = the font of the EllesmereUI skin, "GAME" = the game's own font (Fonts page)
        sizeTitle = 16, sizeGoal = 15, sizeRow = 14, -- title (12-20), goals of the current step (11-20), upcoming rows (11-16)
        progressColor = false, -- false = accent; {r, g, b} = the user's own colour for the progress bars
    },
}

-- "Reset to defaults": only our SavedVariables. RXP's own settings stay as they are.
function ns.ResetToDefaults()
    if not ns.db then return end
    ns.db.guide = ns.DeepCopy(ns.DEFAULTS.guide)
    ns.RefreshAll()
end

-- Seconds after PLAYER_LOGIN in which EUI's skin callback may still be pending.
local SKIN_GRACE = 3

host.PackCore(ns, {
    db = DB_NAME,
    setup = function(db, fresh)
        if fresh then
            -- first start: take over the settings of the former addon EUI RestedXP Skin (same layout)
            local old = host.ImportedSettings("RestedXP")
            if type(old) == "table" then
                for key, value in pairs(old) do db[key] = value end
                db.importedFrom = "EUI_RestedXP_Skin"
            end
        end
        -- once: hiding the guide in combat or in instances is off by default (older versions saved hideInstance = true)
        if not db.hideDefaultsReset then
            if type(db.guide) == "table" then db.guide.hideCombat, db.guide.hideInstance = false, false end
            db.hideDefaultsReset = true
        end
    end,
    login = function()
        ns.db.launches = ns.db.launches + 1
        -- Once the grace period is over a missing EUI skin callback counts as "skinning off" (ns.SkinningOff), which
        -- switches the guide skin off; nothing else would notice that moment.
        C_Timer.After(SKIN_GRACE + 0.5, ns.RefreshAll)
    end,
})

-- Colour/font source: the EllesmereUI skinning facade S, handed to the
-- callback once per session. ns.Accent/ns.Font read from it with a safe fallback.
ns.FALLBACK_ACCENT = { 12 / 255, 210 / 255, 157 / 255 } -- #0CD29D (the only hard-coded accent)
ns.FALLBACK_FONT = STANDARD_TEXT_FONT
ns.skin = nil
ns.skinRan = false
if EllesmereUI and type(EllesmereUI.RegisterSkin) == "function" then
    EllesmereUI.RegisterSkin(addonName, function(S)
        ns.skin = S
        ns.skinRan = true
        if type(S.OnLooksChanged) == "function" then
            S.OnLooksChanged(function() ns.RefreshAll() end)
        end
        ns.RefreshAll()
    end)
end

local function SkinCall(name)
    local S = ns.skin
    if S and type(S[name]) == "function" then
        local ok, a, b, c = pcall(S[name])
        if ok then return a, b, c end
    end
end

local function IsChannel(v)
    return type(v) == "number" and v >= 0 and v <= 1
end

-- Accent colour r, g, b (0-1): the guide's own colour, else the host's accent (EllesmereUI's, the theme's, the class
-- colour or the one picked in General > Appearance), else the fallback.
function ns.Accent()
    local guide = ns.db and ns.db.guide
    if guide and not guide.followAccent and type(guide.customColor) == "table" then
        local c = guide.customColor
        if IsChannel(c.r) and IsChannel(c.g) and IsChannel(c.b) then return c.r, c.g, c.b end
    end
    local T = host.Theme.Get("user")
    local a = T and T.accent
    if a and IsChannel(a[1]) and IsChannel(a[2]) and IsChannel(a[3]) then return a[1], a[2], a[3] end
    local r, g, b = SkinCall("GetAccentColor")
    if IsChannel(r) and IsChannel(g) and IsChannel(b) then return r, g, b end
    local f = ns.FALLBACK_ACCENT
    return f[1], f[2], f[3]
end

-- Font path and outline flags: the host's font choice (EllesmereUI's font by default when it is loaded), else EUI's
-- skin font, else the game's.
function ns.Font()
    local path, outline = host.Theme.FontPath()
    if type(path) ~= "string" or path == "" then path, outline = SkinCall("GetFont") end
    if type(path) ~= "string" or path == "" then return ns.FALLBACK_FONT, "" end
    return path, type(outline) == "string" and outline or ""
end

-- Is EUI's third-party skinning switched off for us? There is no public getter. Without EllesmereUI or without its
-- Blizzard skin child the pack draws its own look (host accent and font), so only an explicit "off" in EllesmereUI counts.
-- Returns false, or true plus a reason: "MASTER" / "ADDON" (switched off in EUI's saved variables, read-only),
-- "SILENT" (EUI's skin callback never ran although the skin child is loaded).
function ns.SkinningOff()
    if ns.skinRan then return false end
    local isLoaded = C_AddOns and C_AddOns.IsAddOnLoaded
    if not (EllesmereUI and isLoaded and isLoaded("EllesmereUIBlizzardSkin")) then return false end
    if not ns.loginTime or GetTime() - ns.loginTime < SKIN_GRACE then return false end
    local eui = _G.EllesmereUIDB
    if type(eui) == "table" then
        if eui.thirdPartySkinsOff == true then return true, "MASTER" end
        if type(eui.thirdPartySkinAddons) == "table" and eui.thirdPartySkinAddons[addonName] == false then
            return true, "ADDON"
        end
    end
    return true, "SILENT"
end

-- Remembered at file load: had RXP already run OnInitialize (themes table present)?
ns.rxpThemesAtLoad = RXP ~= nil and RXP.themes ~= nil

-- Our pages in the host's options (its own window or the EllesmereUI section).
function ns.OpenOptions(pageKey)
    host.OpenOptions(pageKey or "rxp.general")
end

-- The arrow takes colour, font and "skinning off" from this pack.
ns.RegisterRefresh(function()
    if host.Nav then host.Nav.Refresh() end
end)

-- /brxp nav, lock, unlock, spf and target are the navigation pack's (/bnav); they stay for old macros.
local function Navigation(name, ...)
    local nav = host.Nav
    if nav and nav[name] then return nav[name](...) end
    ns.Say(L["The navigation pack is not running (General > Basics > Skin packs)."])
end

SLASH_BEAUTIFULRESTEDXP1 = "/brxp"
SLASH_BEAUTIFULRESTEDXP2 = "/euirxp"
SlashCmdList["BEAUTIFULRESTEDXP"] = function(msg)
    local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$") -- arg: the rest of the line ("guide set upcoming 2")
    if cmd == "" or cmd == "options" then
        ns.OpenOptions()
    elseif cmd == "probe" then
        ns.Probe()
    elseif cmd == "nav" then
        Navigation("Debug")
    elseif cmd == "lock" or cmd == "unlock" then
        Navigation("Lock", cmd == "lock")
    elseif cmd == "guide" then
        ns.GuideCommand(arg)
    elseif cmd == "place" then
        if ns.Placement then ns.Placement.Toggle() end
    elseif cmd == "spf" then
        Navigation("SkinDebug")
    elseif cmd == "target" then
        Navigation("Switch", arg == "guide")
    else
        ns.Say(L["Usage: /brxp [probe|nav|lock|unlock|guide|place|spf|target [guide]]"])
    end
end

-- Registration with the host: options, status line, quick actions.
host.RegisterPack(ns, {
    key = "RestedXP",
    title = "RestedXP",
    modules = function() return ns.OptionModules() end,
    status = function()
        local off = ns.SkinningOff()
        if off then return L["guide skin off in EllesmereUI"] end
        return ns.db and ns.db.guide.enabled and L["guide window skinned"] or L["guide window skin off"]
    end,
})
