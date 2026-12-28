-- Caves and underground cities on the overlay map: the game's own minimap pictures of the inside. Which pictures lie where is
-- read from OpenMap while it runs (OpenMap.MapCaveMinimap, MapCaveTerrain, MapCityMinimap); without OpenMap the panel shows,
-- as in a house. A row there: { continent, minX, minY, maxX, maxY, { per picture, lowest floor first: file, centre x, y, side
-- in yards, turned counter-clockwise by (radians), and the texture coordinates 0..u1, v0..1 of that square } }.
local _, ns = ...
local G = ns.Geometry

local floor, min, cos, sin, abs = math.floor, math.min, math.cos, math.sin, math.abs

local Cave = { pictures = {}, count = 0 }
ns.Cave = Cave

local LISTS = { "MapCaveMinimap", "MapCaveTerrain", "MapCityMinimap" }
local PER_PICTURE = 7
local MARGIN = 2 -- yards around a picture that still count as on it
local CLAMP = "CLAMPTOBLACKADDITIVE" -- nothing beyond the picture

local canvas, mask
local current
local masked = false

function Cave.Create(onCanvas, withMask)
    canvas, mask = onCanvas, withMask
end

local function Tables()
    local om = rawget(_G, "OpenMap")
    return type(om) == "table" and om or nil
end

function Cave.Available()
    local om = Tables()
    return om ~= nil and type(om.MapCaveMinimap) == "table"
end

local function Holds(row, x, y, continent)
    return type(row) == "table" and row[1] == continent and type(row[6]) == "table"
        and x >= row[2] and x <= row[4] and y >= row[3] and y <= row[5]
end

-- Whether a place lies on one of the cave's pictures: the box around them all also holds houses beside the cave.
local function OnPicture(list, x, y)
    for at = 0, #list - PER_PICTURE, PER_PICTURE do
        local north, east, half = x - list[at + 2], list[at + 3] - y, list[at + 4] / 2 + MARGIN
        local pc, ps = cos(list[at + 5]), sin(list[at + 5])
        if abs(east * pc + north * ps) <= half and abs(north * pc - east * ps) <= half then return true end
    end
    return false
end

-- The cave at a place: of those with a picture there, the one with the smallest box. A house right above a tunnel cannot be told
-- from it: the game does not say how high the player stands.
function Cave.At(x, y, continent)
    local om = Tables()
    if not om then return end
    local best, area
    for _, name in ipairs(LISTS) do
        for _, row in pairs(type(om[name]) == "table" and om[name] or {}) do
            if Holds(row, x, y, continent) and OnPicture(row[6], x, y) then
                local size = (row[4] - row[2]) * (row[5] - row[3])
                if not area or size < area then best, area = row, size end
            end
        end
    end
    return best
end

local function Paint(picture)
    local map = ns.db.map
    picture:SetVertexColor(map.light, map.light, map.light, map.ground)
end

function Cave.Style(round)
    for _, picture in ipairs(Cave.pictures) do
        if round ~= masked then
            if round then picture:AddMaskTexture(mask) else picture:RemoveMaskTexture(mask) end
        end
        Paint(picture)
    end
    masked = round
end

-- row = a cave (Cave.At), or nil for none.
function Cave.Show(row)
    if row == current then return end
    current = row
    local list = row and row[6] or {}
    local count = floor(#list / PER_PICTURE)
    for i = 1, count do
        local picture = Cave.pictures[i]
        if not picture then
            picture = canvas:CreateTexture(nil, "BORDER")
            if picture.SetSnapToPixelGrid then
                picture:SetSnapToPixelGrid(false)
                picture:SetTexelSnappingBias(0)
            end
            if masked then picture:AddMaskTexture(mask) end
            Paint(picture)
            Cave.pictures[i] = picture
        end
        local at = (i - 1) * PER_PICTURE
        picture:SetDrawLayer("BORDER", min(7, floor((i - 1) * 16 / count) - 8)) -- upper floors above lower ones
        picture:SetTexture(list[at + 1], CLAMP, CLAMP)
        picture:SetTexCoord(0, list[at + 6], list[at + 7], 1)
        picture:Show()
    end
    for i = count + 1, Cave.count do
        Cave.pictures[i]:Hide()
        Cave.pictures[i]:SetTexture(nil)
    end
    Cave.count = count
end

-- As Ground.Draw.
function Cave.Draw(x, y, c, s, scale, ox, oy, edge)
    if not current then return end
    local list = current[6]
    for i = 1, Cave.count do
        local at = (i - 1) * PER_PICTURE
        local half, turned = list[at + 4] / 2 * scale, list[at + 5]
        local right, up = G.Project(list[at + 2] - x, list[at + 3] - y, c, s)
        right, up = right * scale + ox, up * scale + oy
        local pc, ps = cos(turned), sin(turned)
        local tc, ts = c * pc + s * ps, s * pc - c * ps -- the view's angle less the picture's own
        local most = edge + half * (abs(tc) + abs(ts))
        local shown = abs(right) < most and abs(up) < most
        Cave.pictures[i]:SetShown(shown)
        if shown then G.Lay(Cave.pictures[i], canvas, right, up, half, tc, ts) end
    end
end
