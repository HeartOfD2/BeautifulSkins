-- Our chevron on another addon's arrow: that addon goes on turning, showing and placing its own texture; the dark edge and
-- the shaded left half are textures of ours that follow it (GuideArrowSkin.lua, PathLabArrow.lua).
local addonName, ns = ...

local MEDIA = "Interface\\AddOns\\" .. addonName .. "\\Media\\"
local EDGE, SHADE = 0.7, 0.22 -- as on our own arrow (Arrow.lua)

local function Part(frame, texture, file, layer, sublevel, alpha)
    local part = frame:CreateTexture(nil, layer, nil, sublevel)
    part:SetTexture(MEDIA .. file .. ".tga")
    part:SetAllPoints(texture)
    part:SetVertexColor(0, 0, 0, alpha)
    part:Hide()
    return part
end

-- angle: how the texture is turned right now. Returns { On(r, g, b), Off(), SetVisible(shown) }; Off leaves giving the
-- texture its own look back to the caller. sublevel: that of the shaded half, above the texture.
function ns.DressArrow(frame, texture, angle, sublevel)
    local parts = {
        Part(frame, texture, "chevron_outline", "BACKGROUND", 0, EDGE),
        Part(frame, texture, "chevron_relief", "ARTWORK", sublevel, SHADE),
    }
    local on, visible = false, true
    local dress = {}

    local function Turn(_, turned)
        for _, part in ipairs(parts) do part:SetRotation(turned) end
    end
    -- only together with the arrow itself: its addon, or a third one, may hide the texture alone
    local function Follow()
        local shown = on and visible and texture:IsShown()
        for _, part in ipairs(parts) do part:SetShown(shown) end
    end
    if type(angle) == "number" then Turn(nil, angle) end
    hooksecurefunc(texture, "SetRotation", Turn)
    for _, method in ipairs({ "Show", "Hide", "SetShown" }) do hooksecurefunc(texture, method, Follow) end

    function dress.On(r, g, b)
        on = true
        texture:SetTexture(MEDIA .. "chevron.tga")
        texture:SetVertexColor(r, g, b)
        Follow()
    end
    function dress.Off()
        on = false
        Follow()
    end
    function dress.SetVisible(shown)
        visible = shown
        Follow()
    end
    return dress
end
