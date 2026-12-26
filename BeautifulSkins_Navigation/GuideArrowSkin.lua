-- RestedXP's own arrow (RXP.arrowFrame, map.lua) in our look: our chevron (ArrowDress.lua), the accent colour, the skin
-- font. RestedXP turns the texture, moves the frame and writes the text; it sets its look in arrowFrame:UpdateSubTheme()
-- (theme changes), after which ours goes on again; its option for the text size sets only the font.
-- Switched off, the same function gives its look back.
local _, ns = ...

local GuideArrowSkin = {}
ns.GuideArrowSkin = GuideArrowSkin

local painted = false
local hooked = false
local shown = true
local dress
local writing = false -- we set the font ourselves

local function Frame()
    local rxp = ns.Rxp()
    local frame = rxp and rxp.arrowFrame
    if type(frame) == "table" and type(frame.texture) == "table" and type(frame.text) == "table"
        and type(frame.UpdateSubTheme) == "function" then return frame end
end

local function Wanted()
    return ns.db and ns.db.guideArrow.skin ~= false and not ns.SkinningOff()
end

-- GuideArrow.lua makes the arrow invisible and visible again.
function GuideArrowSkin.SetShown(on)
    shown = on
    if dress then dress.SetVisible(on) end
end

local function SetFont(text, size)
    writing = true
    ns.Try(ns.SetFont, text, (ns.Font()), size, "OUTLINE")
    writing = false
end

local function Paint(frame)
    painted = true
    if not dress then
        dress = ns.DressArrow(frame, frame.texture, frame.orientation, 1)
        dress.SetVisible(shown)
    end
    dress.On(ns.Accent())
    local profile = ns.RxpProfile()
    local size = profile and type(profile.arrowText) == "number" and profile.arrowText or 9
    SetFont(frame.text, size)
    frame.text:SetTextColor(1, 1, 1)
    ns.GuideArrow.ApplyAlpha()
end

local function Restore(frame)
    painted = false
    if dress then dress.Off() end
    frame.texture:SetVertexColor(1, 1, 1)
    pcall(frame.UpdateSubTheme, frame)
    ns.GuideArrow.ApplyAlpha()
end

ns.RegisterRefresh(function()
    local frame = Frame()
    if not (frame and ns.loggedIn) then return end
    if not hooked then
        hooked = true
        hooksecurefunc(frame, "UpdateSubTheme", function(self)
            if Wanted() then ns.Try(Paint, self) else ns.GuideArrow.ApplyAlpha() end
        end)
        hooksecurefunc(frame.text, "SetFont", function(self, _, size)
            if painted and not writing and type(size) == "number" then SetFont(self, size) end
        end)
    end
    if Wanted() then
        ns.Try(Paint, frame)
    elseif painted then
        ns.Try(Restore, frame)
    end
end)
