-- Options of the RestedXP skin as row data for the host's options window (row types: the host's Settings\Settings.lua,
-- helpers: Settings\Rows.lua): the guide window (General, Fonts, Colors). Options only write ns.db and ask for a refresh;
-- the skin parts apply them (ns.RefreshAll). The arrow's options belong to the Navigation pack.
local _, ns = ...
local L = ns.L

local SKIN_HINT = {
    MISSING = L["EllesmereUIBlizzardSkin is not loaded: the guide window skin is off and the colours use the fallback or custom colour."],
    MASTER = L["Skinning of other addons is switched off in EllesmereUI: the guide window skin is off (it returns after /reload once skinning is on)."],
    ADDON = L["Skinning of BeautifulRestedXP is switched off in EllesmereUI (Third-Party Addons): the guide window skin is off (it returns after /reload once skinning is on)."],
    SILENT = L["EllesmereUI has not applied its skin to BeautifulRestedXP: the guide window skin is off (it returns after /reload once the skin is applied)."],
}

local kit = ns.host.RowKit(ns)
local Row, ColorRow, ColorOf, Header, Percent = kit.Row, kit.ColorRow, kit.ColorOf, kit.Header, kit.Percent

---------------------------------------------------------------------------
-- Guide window
---------------------------------------------------------------------------

local function GeneralRows()
    local off, reason = ns.SkinningOff()
    local tintGet, tintSet = Percent(0.12)
    local skinOn = function() return not ns.SkinningOff() end
    return {
        Header("GUIDE WINDOW"),
        { type = "text", cond = function() return off end,
          text = SKIN_HINT[reason] or SKIN_HINT.SILENT },
        Row("guide", "enabled", "toggle", "Restyle RestedXP", {
            page = true, tip = "Switches the whole guide window skin on or off. Off gives RestedXP's own look back." }),
        { type = "toggle", text = L["Use the theme in RestedXP"], enabled = skinOn,
          tip = L["Sets RestedXP's own theme setting to the BeautifulRestedXP theme. Off: RestedXP's previous theme."],
          get = function() return ns.ThemeActive() and true or false end,
          set = function(on) ns.SetThemeActive(on and true or false) end },

        Header("DISPLAY"),
        Row("guide", "layout", "dropdown", "Layout", {
            values = { COMPACT = L["Compact"], STANDARD = L["RestedXP standard"] }, order = { "COMPACT", "STANDARD" },
            tip = "Compact is the EllesmereUI look; RestedXP standard leaves the window as RestedXP draws it.",
        }),
        Row("guide", "alpha", "slider", "Window opacity", { min = 0.3, max = 1, step = 0.05 }),
        Row("guide", "width", "slider", "Window width", {
            min = 230, max = 480, step = 10,
            get = function(v) return (type(v) == "number" and v >= 240) and v or 230 end,
            set = function(v) return v < 240 and 0 or v end,
            tip = "The lowest position (230) keeps the width RestedXP uses. Higher values set the width in pixels (240 to 480).",
        }),
        Row("guide", "followAccent", "toggle", "Follow the accent colour", {
            page = true, tip = "Off: the accent colour set on the Colors page is used.",
        }),
        Row("guide", "tint", "slider", "Background tint (%)", {
            min = 0, max = 30, step = 1, get = tintGet, set = tintSet,
            tip = "How strongly the accent colour tints the window background.",
        }),
        Row("guide", "header", "toggle", "Show header"),
        Row("guide", "border", "dropdown", "Border", {
            values = { NONE = L["None"], THIN = L["Thin (1 px)"] }, order = { "NONE", "THIN" },
        }),
        Row("guide", "growth", "dropdown", "Window grows", {
            values = { UP = L["Upwards"], DOWN = L["Downwards"] }, order = { "UP", "DOWN" },
            tip = "Which edge of the window stays in place when its height changes.",
        }),

        Header("STEPS"),
        Row("guide", "upcoming", "slider", "Upcoming steps", {
            min = 0, max = 5, step = 1,
            tip = "How many upcoming steps are listed. This also sets the window height; the mouse wheel scrolls through the whole guide.",
        }),
        Row("guide", "stepNumbers", "toggle", "Step numbers"),
        Row("guide", "progress", "toggle", "Progress bar"),
        Row("guide", "lockBoxes", "toggle", "Pin target icons to the window", {
            tip = "Keeps RestedXP's item and target boxes on the edge of the window. Drag a box (Alt, if RestedXP locks its frames) to move it along the edge or to another edge. Changes apply outside of combat.",
        }),
        Row("guide", "boxEdge", "dropdown", "Box position", {
            values = { AUTO = L["Automatic"], BOTTOM = L["Bottom"], TOP = L["Top"], LEFT = L["Left"], RIGHT = L["Right"] },
            order = { "AUTO", "BOTTOM", "TOP", "LEFT", "RIGHT" },
            tip = "Which edge of the window the item and target boxes sit on. Automatic uses the bottom edge unless there is no room under the window.",
        }),
        { type = "button", text = L["Place windows"], onClick = function() if ns.Placement then ns.Placement.Toggle() end end,
            tip = L["Shows placeholders for the item and target boxes and the group steps window, so you can dock them without a group or a quest (/brxp place). RestedXP's \"Lock Frames\" is lifted while it runs."] },
        Row("guide", "dockParty", "toggle", "Dock group steps to the window", {
            tip = "Keeps RestedXP's group steps window on the edge of the guide window, to the right of it by default, and moves it along with the guide window. Drag it along the edge or to another edge. Dropped away from the window it moves freely (this option turns off); dropped next to an edge it docks again (on).",
        }),

        Header("BEHAVIOR"),
        Row("guide", "hideCombat", "toggle", "Hide in combat"),
        Row("guide", "hideInstance", "toggle", "Hide in instances"),
        Row("guide", "blockV2", "toggle", "Block guide window v2 (needs /reload)", {
            tip = "RestedXP's beta window v2 replaces the classic window that BeautifulRestedXP styles. On: v2 is switched off in RestedXP; type /reload afterwards.",
        }),
        Row("guide", "animations", "dropdown", "Animations", {
            values = { OFF = L["Off"], SUBTLE = L["Subtle"] }, order = { "OFF", "SUBTLE" },
        }),

        Header("RESET"),
        { type = "button", text = L["Reset window position"], onClick = function()
            if not ns.GuideSkin.ResetPosition() then ns.Say(L["The guide window is not available."]) end
        end },
        { type = "button", text = L["Reset to defaults"], onClick = function()
            ns.host.Confirm("rxpReset", L["Reset every RestedXP skin option to its default?"], function()
                ns.ResetToDefaults()
                ns.Say(L["BeautifulRestedXP options were reset to the defaults."])
            end)
        end },
    }
end

local function FontRows()
    return {
        Header("FONT"),
        Row("guide", "font", "dropdown", "Font", {
            values = { EUI = L["Follow the skin font"], GAME = L["Game font"] }, order = { "EUI", "GAME" },
            tip = "Follow the skin font uses the font chosen under General > Appearance (with EllesmereUI: its font). The game font is the client's default font.",
        }),
        Header("SIZES"),
        Row("guide", "sizeTitle", "slider", "Title", { min = 12, max = 20, step = 1 }),
        Row("guide", "sizeGoal", "slider", "Current step", { min = 11, max = 20, step = 1 }),
        Row("guide", "sizeRow", "slider", "Upcoming steps text", { min = 11, max = 16, step = 1 }),
    }
end

local function ColorRows()
    local guide = function() return ns.db.guide end
    local ownWindow = function() return type(guide().background) == "table" end
    local ownProgress = function() return type(guide().progressColor) == "table" end
    local WINDOW = { 0x16 / 255, 0x16 / 255, 0x18 / 255 }
    return {
        Header("ACCENT"),
        ColorRow("Accent colour",
            function() return ColorOf(guide().customColor, ns.FALLBACK_ACCENT) end,
            function(r, g, b) guide().customColor = { r = r, g = g, b = b } end,
            { enabled = function() return guide().followAccent == false end,
              tip = "Switch off \"Follow the accent colour\" on the General page to use your own." }),
        { type = "toggle", text = L["Own window colour"], refresh = true,
          tip = L["Off: the window colour comes from the accent tint. Examples: 161618 or 0F172A."],
          get = ownWindow,
          set = function(on)
              guide().background = on and { r = WINDOW[1], g = WINDOW[2], b = WINDOW[3] } or false
              ns.RefreshAll()
          end },
        ColorRow("Window colour",
            function() return ColorOf(guide().background, WINDOW) end,
            function(r, g, b) guide().background = { r = r, g = g, b = b } end,
            { enabled = ownWindow, tip = "Switch on \"Own window colour\" first." }),

        Header("PROGRESS"),
        { type = "toggle", text = L["Own progress colour"], refresh = true,
          tip = L["Off: progress bars use the accent colour."],
          get = ownProgress,
          set = function(on)
              local r, g, b = ns.Accent()
              guide().progressColor = on and { r = r, g = g, b = b } or false
              ns.RefreshAll()
          end },
        ColorRow("Progress colour",
            function() return ColorOf(guide().progressColor, ns.FALLBACK_ACCENT) end,
            function(r, g, b) guide().progressColor = { r = r, g = g, b = b } end,
            { enabled = ownProgress, tip = "Switch on \"Own progress colour\" first." }),
    }
end

---------------------------------------------------------------------------
-- Modules (registered with the host in Core.lua)
---------------------------------------------------------------------------

function ns.OptionModules()
    return {
        {
            key = "RXPGuide", title = L["RestedXP"],
            desc = L["RestedXP Guides in the skin look: window, steps and colors."],
            pages = {
                { key = "rxp.general", label = L["General"], rows = GeneralRows },
                { key = "rxp.fonts", label = L["Fonts"], rows = FontRows },
                { key = "rxp.colors", label = L["Colors"], rows = ColorRows },
            },
        },
    }
end
