-- The ground of the overlay map: the game's minimap pictures (Tiles.lua: file ids by continent), north up, laid around the
-- player. Where a picture is missing the panel shows.
local _, ns = ...
local G = ns.Geometry

local abs, floor = math.abs, math.floor

local Ground = { tiles = {}, count = 0 }
ns.Ground = Ground

local BATCH = 60 -- pictures given to the game in one frame at most: a whole continent has up to a thousand

local canvas, mask
local places = {} -- [i] = { x, y, key, shown }: centre and cell of picture i
local active, free = {}, {} -- [cell] = i, and the numbers of the pictures not in use
local pending = {} -- cells still without a picture, the nearest last
local block = {} -- the cells in use: list, first and last column and row
local masked, overlap = false, 0.5
local laid = { turn = 0 } -- half, c, s of the last picture, and a number that changes with them

function Ground.Create(onCanvas, withMask)
    canvas, mask = onCanvas, withMask
end

local function Release(key, i)
    active[key] = nil
    free[#free + 1] = i
    places[i].shown = false
    Ground.tiles[i]:Hide()
    Ground.tiles[i]:SetTexture(nil) -- the game may forget the picture
    Ground.count = Ground.count - 1
end

function Ground.Clear()
    for key, i in pairs(active) do Release(key, i) end
    wipe(pending)
    block.list = nil
end

local function Paint(tile)
    local map = ns.db.map
    tile:SetVertexColor(map.light, map.light, map.light, map.ground)
end

local function NewTile()
    local tile = canvas:CreateTexture(nil, "BACKGROUND")
    if tile.SetSnapToPixelGrid then
        tile:SetSnapToPixelGrid(false)
        tile:SetTexelSnappingBias(0)
    end
    if masked then tile:AddMaskTexture(mask) end
    tile:Hide()
    Paint(tile)
    local i = #Ground.tiles + 1
    Ground.tiles[i], places[i] = tile, {}
    return i
end

-- Options changed.
function Ground.Style(round)
    if round ~= masked then
        masked = round
        for _, tile in ipairs(Ground.tiles) do
            if round then tile:AddMaskTexture(mask) else tile:RemoveMaskTexture(mask) end
        end
    end
    overlap = ns.db.map.ground >= 1 and 0.5 or 0 -- see-through pictures would show where they lie over each other
    for _, tile in ipairs(Ground.tiles) do Paint(tile) end
end

local fromX, fromY = 0, 0
local function FarthestFirst(a, b)
    local ax, ay = G.TileCentre(floor(a / 64), a % 64)
    local bx, by = G.TileCentre(floor(b / 64), b % 64)
    return (ax - fromX) ^ 2 + (ay - fromY) ^ 2 > (bx - fromX) ^ 2 + (by - fromY) ^ 2
end

-- Which pictures a circle of so many yards around the middle of the map can touch. One that stays keeps its texture; the
-- new ones come nearest first, a batch in each frame. true = more are to come.
function Ground.Choose(x, y, continent, yards)
    local list = continent and ns.Tiles[continent]
    if not list then
        Ground.Clear()
        return false
    end
    if block.list ~= list then Ground.Clear() end
    local c1, r1 = G.TileAt(x + yards, y + yards)
    local c2, r2 = G.TileAt(x - yards, y - yards)
    if block.list ~= list or block.c1 ~= c1 or block.c2 ~= c2 or block.r1 ~= r1 or block.r2 ~= r2 then
        block.list, block.c1, block.c2, block.r1, block.r2 = list, c1, c2, r1, r2
        for key, i in pairs(active) do
            local column, row = floor(key / 64), key % 64
            if column < c1 or column > c2 or row < r1 or row > r2 then Release(key, i) end
        end
        wipe(pending)
        for column = math.max(0, c1), math.min(63, c2) do
            for row = math.max(0, r1), math.min(63, r2) do
                local key = column * 64 + row
                if list[key] and not active[key] then pending[#pending + 1] = key end
            end
        end
        fromX, fromY = x, y
        table.sort(pending, FarthestFirst)
    end
    for _ = 1, math.min(BATCH, #pending) do
        local key = table.remove(pending)
        local i = table.remove(free) or NewTile()
        active[key] = i
        places[i].x, places[i].y = G.TileCentre(floor(key / 64), key % 64)
        Ground.tiles[i]:SetTexture(list[key])
        Ground.count = Ground.count + 1
    end
    return #pending > 0
end

-- (x, y) lies at (ox, oy) pixels from the middle, edge = from the middle to the edge: what lies outside is left out.
function Ground.Draw(x, y, c, s, scale, ox, oy, edge)
    local half = G.TILE * scale / 2 + overlap -- a little over each other: no seams
    local most = edge + half * (abs(c) + abs(s))
    if laid.half ~= half or laid.c ~= c or laid.s ~= s then
        laid.half, laid.c, laid.s, laid.turn = half, c, s, laid.turn + 1
    end
    for _, i in pairs(active) do
        local tile, place = Ground.tiles[i], places[i]
        local right, up = G.Project(place.x - x, place.y - y, c, s)
        right, up = right * scale + ox, up * scale + oy
        local shown = right < most and right > -most and up < most and up > -most
        if shown ~= place.shown then
            place.shown = shown
            tile:SetShown(shown)
        end
        if shown and place.turn == laid.turn then -- walking straight on, or with north up, a tile only moves
            tile:SetPoint("CENTER", canvas, "CENTER", right, up)
        elseif shown then
            place.turn = laid.turn
            G.Lay(tile, canvas, right, up, half, c, s)
        end
    end
end
