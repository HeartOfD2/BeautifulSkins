-- Waypoint UI: the in-world waypoint (icon, beam, distance and arrival text), the pinpoint plate and the off-screen
-- navigator arrow in the accent colour, the texts in the EllesmereUI font. Waypoint UI tints these frames through
-- their own SetTint / SetBeamTint / SetIconRecolor whenever the tracked target changes; post-hooks put the accent back
-- right after. Option "Waypoint UI's colours" leaves the colours alone (quest state colours stay).
-- Layout options (all off / at Waypoint UI's own value by default, back to it when the module is not active):
--   groundBeam*   a line from the pinpoint plate down to the target's projected point (centre of C_Navigation's frame)
--   arrowMode/arrowScale   the three chevrons under the pinpoint plate (Background.Arrow)
--   pinpointHeight   y offset of the pinpoint plate over the navigation frame (Waypoint UI: 75)
--   farBeamWidth/farBeamHeight   size of the far beam over the waypoint icon (Waypoint UI: 50 x 500)
-- Waypoint UI anchors the plate in Waypoint.UpdateAnchors (SetPoint BOTTOM of the navigation frame's TOP) and sizes the
-- beam once at creation; post-hooks on SetPoint, UpdateBeam/SetBeam and the frames' OnShow put our values back.
local _, ns = ...

local FRAMES = { "WUIWaypointFrame", "WUIPinpointFrame", "WUINavigatorFrame" }
local TEXTS = {
    { "WUIWaypointFrame", "Footer", "InfoText" },
    { "WUIWaypointFrame", "Footer", "DistanceText" },
    { "WUIWaypointFrame", "Footer", "ArrivalTimeText" },
    { "WUIPinpointFrame", "Foreground", "Content" },
}

local M = ns.Modules.Register("waypoint", { addon = "WaypointUI", setting = "waypoint", label = "Waypoint UI: colours" })

local Skin = ns.Skin

local PINPOINT_Y, BEAM_W, BEAM_H = 75, 50, 500 -- Waypoint UI's own layout values
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"

local function Settings()
    return ns.db.waypoint
end

local beamColor              -- last colour Waypoint UI (or we) set on the far beam
local navFrame               -- the navigation frame the pinpoint plate hangs on (seen in its SetPoint)
local showHooked = setmetatable({}, { __mode = "k" }) -- frames whose OnShow we hooked
local ground                 -- { frame, line, dot, mask }
local moved = { pinpoint = false, beam = false, arrow = false } -- we changed these: put them back when told to

local function AccentOn()
    return M.status == "active" and Settings().color == "accent"
end

local function Frame(name)
    local f = rawget(_G, name)
    return type(f) == "table" and f or nil
end

local function Tint(frame)
    if not AccentOn() then return end
    local color = ns.AccentTable(1)
    if type(frame.SetTint) == "function" then Skin.Quiet(frame, frame.SetTint, color) end
    if type(frame.SetBeamTint) == "function" then Skin.Quiet(frame, frame.SetBeamTint, color) end
    if Settings().recolorIcon and type(frame.SetIconRecolor) == "function" then
        Skin.Quiet(frame, frame.SetIconRecolor, true)
    end
end

local Layout = {} -- the layout options, filled below

local function Num(v, default, lo, hi)
    v = tonumber(v)
    if not v then return default end
    return math.min(hi, math.max(lo, v))
end

local function HookFrame(frame)
    local after = ns.Guard("waypoint", function(self)
        if Skin.IsBusy(self) then return end
        Tint(self)
    end)
    Skin.Hook(frame, "SetTint", after)
    Skin.Hook(frame, "SetIconRecolor", after)
    -- the ground beam wears the far beam's colour: remember every colour set on it (ours included, set last)
    Skin.Hook(frame, "SetBeamTint", ns.Guard("waypoint", function(self, color)
        if type(color) == "table" then
            beamColor = { r = color.r or 1, g = color.g or 1, b = color.b or 1 }
            Layout.Ground()
        end
        if Skin.IsBusy(self) then return end
        Tint(self)
    end))
end

-- Waypoint UI's text elements carry a font object (CreateFont) that every text of the same kind shares; its face
-- becomes ours, size and outline stay.
local function Fonts()
    if not Settings().font then return end
    local path = ns.Font()
    local seen = {}
    for _, p in ipairs(TEXTS) do
        local frame = Frame(p[1])
        local holder = frame and frame[p[2]]
        local element = type(holder) == "table" and holder[p[3]] or nil
        local fo = type(element) == "table" and element.__fontObject or nil
        if fo and not seen[fo] and type(fo.GetFont) == "function" then
            seen[fo] = true
            local _, size, flags = fo:GetFont()
            pcall(fo.SetFont, fo, path, size or 14, flags or "")
        end
    end
end

-- ------------------------------------------------------------------------------------------------- layout options

local function Nav()
    local fn = C_Navigation and C_Navigation.GetFrame
    if type(fn) == "function" then
        local ok, f = pcall(fn)
        if ok and type(f) == "table" then return f end
    end
    return type(navFrame) == "table" and navFrame or nil
end

-- Pinpoint plate: BOTTOM over the navigation frame's TOP by pinpointHeight (Waypoint UI: 75).
local function PlaceTarget()
    local pin = Frame("WUIPinpointFrame")
    local nav = Nav()
    if not (pin and nav and type(pin.SetPoint) == "function") then return end
    local y = Num(Settings().pinpointHeight, PINPOINT_Y, 0, 150)
    if M.status ~= "active" then y = PINPOINT_Y end
    if y == PINPOINT_Y and not moved.pinpoint then return end
    moved.pinpoint = y ~= PINPOINT_Y
    Skin.Quiet(pin, pin.SetPoint, "BOTTOM", nav, "TOP", 0, y)
end

local function Arrow()
    local pin = Frame("WUIPinpointFrame")
    local bg = pin and pin.Background
    local arrow = type(bg) == "table" and bg.Arrow or nil
    return type(arrow) == "table" and arrow or nil
end

local function Arrows()
    local arrow = Arrow()
    if not arrow then return end
    local s = Settings()
    local show, scale = true, 1
    if M.status == "active" then
        show = s.arrowMode ~= "hide"
        scale = Num(s.arrowScale, 1, 0.5, 2)
    end
    if show and scale == 1 and not moved.arrow then return end
    moved.arrow = not show or scale ~= 1
    if type(arrow.SetShown) == "function" then arrow:SetShown(show) end
    if type(arrow.SetScale) == "function" then arrow:SetScale(scale) end
end

local function FarBeam()
    local wp = Frame("WUIWaypointFrame")
    local beam = wp and wp.Beam
    if type(beam) ~= "table" or type(beam.SetSize) ~= "function" then return end
    local s = Settings()
    local w, h = BEAM_W, BEAM_H
    if M.status == "active" then
        w, h = Num(s.farBeamWidth, BEAM_W, 10, 150), Num(s.farBeamHeight, BEAM_H, 100, 1500)
    end
    if w == BEAM_W and h == BEAM_H and not moved.beam then return end
    moved.beam = w ~= BEAM_W or h ~= BEAM_H
    beam:SetSize(w, h)
end

-- Ground beam: one line texture from the bottom of the plate (its chevrons when shown, else its icon) down to the centre of
-- the navigation frame, plus a dot there. Both ends are anchors, so the client keeps it in place. A child frame of the
-- plate: it fades and hides with it.
local function GroundParts(pin)
    if ground and ground.frame:GetParent() == pin then return ground end
    local f = CreateFrame("Frame", nil, pin)
    f:SetAllPoints(pin)
    local line = f:CreateTexture(nil, "BACKGROUND")
    local dot = f:CreateTexture(nil, "BACKGROUND")
    local mask
    if type(f.CreateMaskTexture) == "function" and type(dot.AddMaskTexture) == "function" then
        mask = f:CreateMaskTexture()
        mask:SetTexture(CIRCLE, "CLAMPTOBORDER", "CLAMPTOBORDER")
        mask:SetAllPoints(dot)
        dot:AddMaskTexture(mask)
    end
    ground = { frame = f, line = line, dot = dot, mask = mask }
    return ground
end

local function GroundOn()
    return M.status == "active" and Settings().groundBeam == true
end

function Layout.Ground()
    local pin = Frame("WUIPinpointFrame")
    if not pin then return end
    if not GroundOn() then
        if ground then ground.frame:Hide() end
        return
    end
    local nav = Nav()
    if not nav then
        if ground then ground.frame:Hide() end
        return
    end
    local g = GroundParts(pin)
    local s = Settings()
    local width = Num(s.groundBeamWidth, 4, 1, 20)
    local alpha = Num(s.groundBeamAlpha, 0.6, 0.1, 1)
    local c = beamColor or { r = 1, g = 1, b = 1 }
    local arrow = Arrow()
    local bg = pin.Background
    local top = (s.arrowMode ~= "hide" and arrow) or (type(bg) == "table" and bg.ContextIcon) or pin
    g.line:ClearAllPoints()
    g.line:SetPoint("TOP", top, "BOTTOM", 0, 0)
    g.line:SetPoint("BOTTOM", nav, "CENTER", 0, 0)
    g.line:SetWidth(width)
    g.line:SetColorTexture(c.r, c.g, c.b, alpha)
    g.dot:ClearAllPoints()
    g.dot:SetPoint("CENTER", nav, "CENTER", 0, 0)
    g.dot:SetSize(width * 3, width * 3)
    g.dot:SetColorTexture(c.r, c.g, c.b, alpha)
    g.frame:Show()
end

function Layout.All()
    PlaceTarget()
    Arrows()
    FarBeam()
    Layout.Ground()
end

local function HookLayout()
    local pin = Frame("WUIPinpointFrame")
    if pin then
        -- Waypoint.UpdateAnchors: SetPoint("BOTTOM", navFrame, "TOP", 0, 75) after every new navigation frame
        Skin.Hook(pin, "SetPoint", ns.Guard("waypoint", function(self, point, rel, relPoint)
            if Skin.IsBusy(self) or point ~= "BOTTOM" or relPoint ~= "TOP" or type(rel) ~= "table" then return end
            navFrame = rel
            PlaceTarget()
            Layout.Ground()
        end))
        if type(pin.HookScript) == "function" and not showHooked[pin] then
            showHooked[pin] = true
            pin:HookScript("OnShow", ns.Guard("waypoint", Layout.All))
        end
        Skin.Hook(Arrow(), "Play", ns.Guard("waypoint", Arrows))
    end
    local wp = Frame("WUIWaypointFrame")
    if wp then
        Skin.Hook(wp, "UpdateBeam", ns.Guard("waypoint", FarBeam))
        Skin.Hook(wp, "SetBeam", ns.Guard("waypoint", FarBeam))
        local beam = wp.Beam
        if type(beam) == "table" and type(beam.HookScript) == "function" and not showHooked[beam] then
            showHooked[beam] = true
            beam:HookScript("OnShow", ns.Guard("waypoint", FarBeam))
        end
    end
end

local function Apply()
    for _, name in ipairs(FRAMES) do
        local frame = Frame(name)
        if frame then
            HookFrame(frame)
            Tint(frame)
        end
    end
    HookLayout()
    Layout.All()
    Fonts()
end

-- Everything of the layout options back to Waypoint UI's own values (module not active).
function M.Revert()
    Layout.All()
end

function M.Enable()
    Apply()
    C_Timer.After(2, ns.Guard("waypoint", Apply)) -- Waypoint UI sets its fonts during its own login work
end

ns.OnRefresh(function()
    if M.status == "active" then ns.Run("waypoint", Apply) else pcall(M.Revert) end
end)
