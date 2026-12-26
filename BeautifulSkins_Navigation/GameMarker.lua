-- The game's own marker in the world (SuperTrackedFrame, Blizzard_QuestNavigation) as the stand-in for Waypoint UI.
-- Forever places that marker but reports the state Invalid for it, which the game shows at opacity 0. Its own
-- SetTargetAlphaForState changes that. The function is there in 1.60.1 and, meant for addons, in 1.60.2, where
-- C_Navigation is closed to addons; the marker's regions are fields up to 1.60.1 and behind Get functions from 1.60.2 on.
-- Part of the navigation: with "skins only" nothing is touched.
-- With Waypoint UI running nothing is touched: it draws its own marker and hides the game's.
local _, ns = ...

local Try = ns.Try

local GameMarker = {}
ns.GameMarker = GameMarker

local on = false -- the game's marker wears our settings
local textColor -- the distance text's own colour { r, g, b }

local function Frame()
    local f = rawget(_G, "SuperTrackedFrame")
    if type(f) == "table" and type(f.SetTargetAlphaForState) == "function" then return f end
end

-- Whether the option can do anything: this client has the marker and Waypoint UI does not run.
function GameMarker.Available()
    return Frame() ~= nil and not Try(C_AddOns.IsAddOnLoaded, "WaypointUI")
end

local function Region(frame, name)
    local get = frame["Get" .. name]
    local region = frame[name] or type(get) == "function" and Try(get, frame)
    return type(region) == "table" and region or nil
end

local function Show(frame, shown)
    local states = Enum and Enum.NavigationState
    Try(frame.SetTargetAlphaForState, frame, states and states.Invalid or 0, shown and 1 or 0)
end

-- r, g, b of the option, or nothing for the game's own look.
local function Color()
    local nav = ns.db.nav
    if nav.gameMarkerColor == "GAME" then return end
    local c = nav.gameMarkerCustom
    if nav.gameMarkerColor == "CUSTOM" and type(c) == "table" then return c.r, c.g, c.b end
    return ns.Accent()
end

-- A tracked group member has their portrait on the marker.
local function IsPortrait()
    local kinds = Enum and Enum.SuperTrackingType
    local kind = C_SuperTrack and Try(C_SuperTrack.GetHighestPrioritySuperTrackingType)
    return kinds ~= nil and kind ~= nil and ns.CanAccess(kind) and kind == kinds.PartyMember
end

local function Tint(texture, r, g, b)
    if not texture then return end
    Try(texture.SetDesaturated, texture, r ~= nil)
    Try(texture.SetVertexColor, texture, r or 1, g or 1, b or 1)
end

local function Paint(frame, r, g, b)
    if r and IsPortrait() then Tint(Region(frame, "Icon")) else Tint(Region(frame, "Icon"), r, g, b) end
    Tint(Region(frame, "Arrow"), r, g, b)
    local text = Region(frame, "DistanceText")
    if not text then return end
    if r and not textColor then
        local tr, tg, tb = Try(text.GetTextColor, text)
        if ns.CanAccess(tr) and type(tr) == "number" then textColor = { tr, tg, tb } end
    end
    if r then
        Try(text.SetTextColor, text, r, g, b)
    elseif textColor then
        Try(text.SetTextColor, text, textColor[1], textColor[2], textColor[3])
    end
end

-- Region by region: the game measures the marker's place in the frame's own scale.
local function Scale(frame, scale)
    for _, name in ipairs({ "Icon", "Arrow", "DistanceText", "IconBorder" }) do
        local region = Region(frame, name)
        if region then Try(region.SetScale, region, scale) end
    end
end

local watch = CreateFrame("Frame")
watch:SetScript("OnEvent", function()
    local frame = Frame()
    if on and frame then Paint(frame, Color()) end
end)

ns.RegisterRefresh(function()
    if not ns.db then return end
    local want = ns.NavigationOn() and ns.db.nav.gameMarker == true and GameMarker.Available()
    if not want and not on then return end
    local frame = Frame()
    if not frame then return end
    on = want
    Show(frame, want)
    if want then
        watch:RegisterEvent("SUPER_TRACKING_CHANGED")
        Paint(frame, Color())
        Scale(frame, ns.db.nav.gameMarkerScale)
    else
        watch:UnregisterAllEvents()
        Paint(frame)
        Scale(frame, 1)
    end
end)
