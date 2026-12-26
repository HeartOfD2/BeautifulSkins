-- PathLab's arrow on the screen (its option "Direction arrow": On-screen) in our look, like RestedXP's (GuideArrowSkin.lua).
-- PathLab makes it with the first way it shows (Arrow.lua createFreeArrow): an unnamed frame on UIParent with a fill, an
-- outline and the distance. It is found by the file of its fill. PathLab goes on turning, placing and writing it.
local _, ns = ...

local FILL = "Interface\\AddOns\\Pathlab\\FreeArrow"
local FONT_SIZE = 12 -- PathLab's own
local MAX_REGIONS = 6 -- PathLab's frame has three
local LOOK, LOOK_MAX = 1, 30 -- seconds between two looks for the frame; the pause doubles while it is not there

local arrow -- { fill, outline, label, dress }
local painted = false
local writing = false -- we set a colour ourselves

local function Wanted()
    return ns.db and ns.db.guideArrow.pathlab ~= false and not ns.SkinningOff() and ns.Engines.PATHLAB.Available()
end

local fillFile
local function IsFill(region)
    if fillFile == nil then -- what this client hands out for the file: its path or an id
        local probe = UIParent:CreateTexture(nil, "BACKGROUND")
        probe:Hide()
        probe:SetTexture(FILL)
        fillFile = probe:GetTexture() or false
        probe:SetTexture(nil)
    end
    local file = region:GetTexture()
    return fillFile and ns.CanAccess(file) and file == fillFile
end

local function Parts(frame)
    if frame:IsForbidden() or frame:GetName() ~= nil then return end
    local count = frame:GetNumRegions()
    if not ns.CanAccess(count) or count < 3 or count > MAX_REGIONS then return end
    local fill, outline, label
    for _, region in ipairs({ frame:GetRegions() }) do
        local kind = region:GetObjectType()
        if kind == "FontString" then
            label = label or region
        elseif kind == "Texture" then
            if not fill and IsFill(region) then fill = region else outline = outline or region end
        end
    end
    if fill and outline and label then return { frame = frame, fill = fill, outline = outline, label = label } end
end

local function Find()
    for _, child in ipairs({ UIParent:GetChildren() }) do
        local found = Parts(child)
        if found then return found end
    end
end

local function Paint()
    painted = true
    writing = true
    arrow.dress.On(ns.Accent())
    writing = false
    arrow.outline:SetAlpha(0)
    ns.SetFont(arrow.label, (ns.Font()), FONT_SIZE, "OUTLINE")
end

local function Color(region, key)
    local options = rawget(_G, "PathlabOptions")
    local c = type(options) == "table" and options[key]
    if type(c) == "table" and ns.IsNum(c[1]) and ns.IsNum(c[2]) and ns.IsNum(c[3]) then
        region:SetVertexColor(c[1], c[2], c[3], 1)
    end
end

local function Restore()
    painted = false
    arrow.dress.Off()
    arrow.fill:SetTexture(FILL)
    Color(arrow.fill, "colorArrow")
    arrow.outline:SetAlpha(1)
    Color(arrow.outline, "colorArrowOutline")
    ns.SetFont(arrow.label, STANDARD_TEXT_FONT, FONT_SIZE, "OUTLINE")
end

local function Adopt(found)
    arrow = found
    arrow.dress = ns.DressArrow(arrow.frame, arrow.fill, ns.Try(arrow.fill.GetRotation, arrow.fill), 3)
    -- PathLab's colours; the client keeps a texture's alpha and that of its colour in one place
    hooksecurefunc(arrow.fill, "SetVertexColor", function(self)
        if not painted or writing then return end
        writing = true
        self:SetVertexColor(ns.Accent())
        writing = false
    end)
    hooksecurefunc(arrow.outline, "SetVertexColor", function(self)
        if painted then self:SetAlpha(0) end
    end)
end

-- Only while PathLab has a way to show and its arrow is the one on the screen.
local function Expected()
    local options, api = rawget(_G, "PathlabOptions"), rawget(_G, "PathlabAPI")
    return type(options) == "table" and options.arrowPlace == "free" and ns.Try(api.HasRoute) == true
end

local looking = false
local pause = LOOK
local function Look()
    looking = false
    if arrow or not Wanted() then return end
    if Expected() then
        local found = ns.Try(Find)
        if found then
            Adopt(found)
            ns.Try(Paint)
            return
        end
        pause = math.min(pause * 2, LOOK_MAX)
    else
        pause = LOOK
    end
    looking = true
    C_Timer.After(pause, Look)
end

ns.RegisterRefresh(function()
    if not (ns.db and ns.loggedIn) then return end
    if not arrow then
        if not looking and Wanted() then
            looking, pause = true, LOOK
            C_Timer.After(0, Look)
        end
    elseif Wanted() then
        ns.Try(Paint)
    elseif painted then
        ns.Try(Restore)
    end
end)
