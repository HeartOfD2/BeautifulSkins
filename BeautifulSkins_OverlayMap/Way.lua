-- The way on the overlay map: the route addon's walks as a line or as dots, its flights and rides always as dots, else a straight line to the navigation's target, and the
-- mark at the goal. EnginePathLab.lua reads PathLab at most once a second; between two readings the player's place on the
-- way is found here.
local _, ns = ...
local G = ns.Geometry

local floor, sqrt, max, min = math.floor, math.sqrt, math.max, math.min

local Way = { lines = {}, rims = {}, dots = {}, dotRims = {}, count = 0, drawn = 0 }
ns.Way = Way

local HEAD = 40 -- yards at the start of the way in which the player's place on it is looked for (read once a second)
local JOIN = 1 -- pixels each piece reaches past its ends, so that bends stay closed
local STEP = 2.5 -- pixels: points of the way closer together than this are left out
local DOT_GAP = 3 -- line widths from one dot to the next
local MAX_DOTS = 600
local RIM = { 0.03, 0.03, 0.03 }

local canvas, MEDIA
local pieces = {} -- near the player, in the order of the way; the tables are used again. rest = yards of way behind its end,
-- ride = carried there
local head = 0 -- the first so many pieces are the start of the way
local goalX, goalY
local color = { 1, 1, 1 }
local width, rim, dotted = 4, 8, false
local shownDots = 0
local goal, goalRim, pointer, pointerRim

local function Disc(size, sublevel)
    local disc = canvas:CreateTexture(nil, "OVERLAY", nil, sublevel)
    disc:SetTexture(MEDIA .. "ring.tga") -- a full disc, for all its name
    disc:SetSize(size, size)
    disc:Hide()
    return disc
end

function Way.Create(onCanvas)
    canvas = onCanvas
    MEDIA = "Interface\\AddOns\\" .. ns.navigation.packName .. "\\Media\\"
    goalRim, goal = Disc(18, -1), Disc(13, 0)
    goalRim:SetVertexColor(RIM[1], RIM[2], RIM[3], 0.9)
    goalRim:SetPoint("CENTER", goal, "CENTER")
    local function Pointer(file, sublevel)
        local mark = canvas:CreateTexture(nil, "OVERLAY", nil, sublevel)
        mark:SetTexture(MEDIA .. file .. ".tga")
        mark:SetSize(22, 22)
        mark:Hide()
        return mark
    end
    pointerRim, pointer = Pointer("chevron_outline", 4), Pointer("chevron", 5)
    pointerRim:SetVertexColor(0, 0, 0, 0.9)
    pointerRim:SetPoint("CENTER", pointer, "CENTER")
    Way.goal, Way.pointer = goal, pointer
end

local function PaintLine(line, isRim)
    line:SetThickness(isRim and rim or width)
    if isRim then line:SetColorTexture(RIM[1], RIM[2], RIM[3], 0.8) else line:SetColorTexture(color[1], color[2], color[3]) end
end

local function PaintDot(dot, isRim)
    local size = isRim and width * 2 + 3 or width * 2
    dot:SetSize(size, size)
    if isRim then dot:SetVertexColor(RIM[1], RIM[2], RIM[3], 0.8) else dot:SetVertexColor(color[1], color[2], color[3]) end
end

-- Options changed.
function Way.Style()
    local map = ns.db.map
    local own = map.lineColor == "CUSTOM" and map.lineCustom
    if own then
        color[1], color[2], color[3] = own.r, own.g, own.b
    else
        color[1], color[2], color[3] = ns.navigation.Accent()
    end
    width, rim, dotted = map.lineWidth, map.lineWidth + 4, map.dotted
    for i = 1, #Way.lines do
        PaintLine(Way.rims[i], true)
        PaintLine(Way.lines[i])
    end
    for i = 1, #Way.dots do
        PaintDot(Way.dotRims[i], true)
        PaintDot(Way.dots[i])
    end
    goal:SetVertexColor(color[1], color[2], color[3])
    pointer:SetVertexColor(color[1], color[2], color[3])
end

---------------------------------------------------------------------------
-- Selection
---------------------------------------------------------------------------

local kept, rests = {}, {} -- of one walk, from its end to its start: the points used, and the yards from there to the end

local function Thin(points, step)
    local n = 1
    kept[1], rests[1] = points[#points], 0
    for i = #points - 1, 1, -1 do
        local a, b = points[i], kept[n]
        local yards = sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
        if yards >= step or (i == 1 and yards > 0) then
            n = n + 1
            kept[n], rests[n] = a, rests[n - 1] + yards
        end
    end
    return n
end

local function AddPiece(x1, y1, x2, y2, rest, ride)
    Way.count = Way.count + 1
    local p = pieces[Way.count]
    if not p then
        p = {}
        pieces[Way.count] = p
    end
    p.x1, p.y1, p.x2, p.y2, p.rest, p.ride = x1, y1, x2, y2, rest, ride
end

-- The pieces within so many yards of (x, y), the middle of the map. The points are thinned from the end of a walk, so that the same ones stay
-- while the player goes along it. target = { cont, x, y }: the goal; straight = a straight line leads there.
function Way.Select(walks, target, straight, x, y, continent, yards, scale)
    Way.count, head, goalX, goalY = 0, 0, nil, nil
    for _, walk in ipairs(walks or {}) do
        if walk.map == continent then
            local n, way = Thin(walk.points, STEP / scale), 0
            for i = n, 2, -1 do
                local a, b = kept[i], kept[i - 1]
                local start = walk.now and way < HEAD
                if start or (max(a.x, b.x) > x - yards and min(a.x, b.x) < x + yards
                    and max(a.y, b.y) > y - yards and min(a.y, b.y) < y + yards) then
                    AddPiece(a.x, a.y, b.x, b.y, rests[i - 1], walk.ride)
                    if start then
                        head = Way.count
                        way = way + rests[i] - rests[i - 1]
                    end
                end
            end
        end
    end
    if target and target.cont == continent then
        goalX, goalY = target.x, target.y
        if straight then AddPiece(x, y, goalX, goalY, 0) end
    end
    Way.straight = straight and goalX ~= nil
end

function Way.Clear()
    Way.count, head, goalX, goalY, Way.straight = 0, 0, nil, nil, false
    Way.Draw(0, 0, 1, 0, 1, 0, 0, 1, false)
end

-- Yards from the player to the farthest point of the way and to the goal on this continent; nothing without either.
function Way.Farthest(walks, target, x, y, continent)
    local far = 0
    for _, walk in ipairs(walks or {}) do
        if walk.map == continent then
            for _, p in ipairs(walk.points) do far = max(far, (p.x - x) ^ 2 + (p.y - y) ^ 2) end
        end
    end
    if target and target.cont == continent then far = max(far, (target.x - x) ^ 2 + (target.y - y) ^ 2) end
    return far > 0 and sqrt(far) or nil
end

-- The piece of the start of the way the player is on, and the place on it: PathLab was read up to a second ago.
local function PlaceOnWay(x, y)
    local best, index, px, py
    for i = 1, head do
        local p = pieces[i]
        local dx, dy = p.x2 - p.x1, p.y2 - p.y1
        local length2 = dx * dx + dy * dy
        local t = length2 > 0 and max(0, min(1, ((x - p.x1) * dx + (y - p.y1) * dy) / length2)) or 0
        local qx, qy = p.x1 + dx * t, p.y1 + dy * t
        local d2 = (x - qx) ^ 2 + (y - qy) ^ 2
        if not best or d2 < best then best, index, px, py = d2, i, qx, qy end
    end
    return index, px, py
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local function PoolLine(pool, i, sublevel)
    local line = pool[i]
    if not line then
        line = canvas:CreateLine(nil, "ARTWORK", nil, sublevel)
        pool[i] = line
        PaintLine(line, pool == Way.rims)
    end
    return line
end

local function PoolDot(pool, i, sublevel)
    local dot = pool[i]
    if not dot then
        dot = canvas:CreateTexture(nil, "ARTWORK", nil, sublevel)
        dot:SetTexture(MEDIA .. "ring.tga")
        pool[i] = dot
        PaintDot(dot, pool == Way.dotRims)
    end
    return dot
end

local function Stroke(line, x1, y1, x2, y2)
    line:SetStartPoint("CENTER", canvas, x1, y1)
    line:SetEndPoint("CENTER", canvas, x2, y2)
    line:Show()
end

local function DrawPiece(n, x1, y1, x2, y2)
    local dx, dy = x2 - x1, y2 - y1
    local length = sqrt(dx * dx + dy * dy)
    if length <= 0.01 then return n end
    n = n + 1
    dx, dy = dx / length * JOIN, dy / length * JOIN
    Stroke(PoolLine(Way.rims, n, 0), x1 - dx, y1 - dy, x2 + dx, y2 + dy)
    Stroke(PoolLine(Way.lines, n, 1), x1 - dx, y1 - dy, x2 + dx, y2 + dy)
    return n
end

-- Dots lie a fixed way from the end of the walk, so they stay where they are on the ground while the player goes on.
-- far = yards of way from its start to the end of the walk, rest = from its end.
local function DrawDots(n, x1, y1, x2, y2, far, rest, gap, half, round)
    local length = far - rest
    if length <= 0 then return n end
    -- only the part that can be on the map: a straight line may lead thousands of yards further
    local cx1, cy1, cx2, cy2 = G.InCircle(x1, y1, x2, y2, half * 1.4143)
    if not cx1 then return n end
    local yards = length / sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) -- per pixel
    local first = far - sqrt((cx1 - x1) ^ 2 + (cy1 - y1) ^ 2) * yards
    local last = max(rest, far - sqrt((cx2 - x1) ^ 2 + (cy2 - y1) ^ 2) * yards - 0.001)
    local at = floor(first / gap + 0.0001) * gap
    while at >= last and n < MAX_DOTS do
        if at < far then
            local t = (far - at) / length
            local x, y = x1 + (x2 - x1) * t, y1 + (y2 - y1) * t
            if G.Inside(x, y, half, round) then
                n = n + 1
                local dotRim, dot = PoolDot(Way.dotRims, n, 0), PoolDot(Way.dots, n, 1)
                dotRim:SetPoint("CENTER", canvas, "CENTER", x, y)
                dot:SetPoint("CENTER", canvas, "CENTER", x, y)
                dotRim:Show()
                dot:Show()
            end
        end
        at = at - gap
    end
    return n
end

local function HideRest(first, last, one, two)
    for i = first, last do
        one[i]:Hide()
        two[i]:Hide()
    end
end

local function DrawGoal(x, y, c, s, scale, ox, oy, half, round)
    local inside, right, up = false, nil, nil
    if goalX then
        right, up = G.Project(goalX - x, goalY - y, c, s)
        right, up = right * scale + ox, up * scale + oy
        inside = G.Inside(right, up, half - 8, round)
    end
    goal:SetShown(inside)
    goalRim:SetShown(inside)
    if inside then goal:SetPoint("CENTER", canvas, "CENTER", right, up) end
    local away = goalX ~= nil and not inside and ns.db.map.goalPointer
    pointer:SetShown(away)
    pointerRim:SetShown(away)
    if away then
        -- seen from the player, or from the middle while the player is not on the map
        local fx, fy = ox, oy
        if not G.Inside(ox, oy, half - 14, round) then fx, fy = 0, 0 end
        local ex, ey = G.ToEdge(fx, fy, right - fx, up - fy, half - 14, round)
        pointer:SetPoint("CENTER", canvas, "CENTER", ex, ey)
        local turn = math.atan2(fx - right, up - fy)
        pointer:SetRotation(turn)
        pointerRim:SetRotation(turn)
    end
end

-- The player (x, y) stands (ox, oy) pixels from the middle; half = from the middle to the edge.
function Way.Draw(x, y, c, s, scale, ox, oy, half, round)
    local n, dots, gap = 0, 0, DOT_GAP * width / scale
    local at, px, py = PlaceOnWay(x, y)
    if Way.straight then at, px, py = 1, x, y end
    local edge = half + rim
    for i = at or 1, Way.count do
        local p = pieces[i]
        local ax, ay = i == at and px or p.x1, i == at and py or p.y1
        local x1, y1 = G.Project(ax - x, ay - y, c, s)
        local x2, y2 = G.Project(p.x2 - x, p.y2 - y, c, s)
        x1, y1, x2, y2 = x1 * scale + ox, y1 * scale + oy, x2 * scale + ox, y2 * scale + oy
        if max(x1, x2) > -edge and min(x1, x2) < edge and max(y1, y2) > -edge and min(y1, y2) < edge then
            if dotted or p.ride then
                local length = sqrt((p.x2 - ax) ^ 2 + (p.y2 - ay) ^ 2)
                dots = DrawDots(dots, x1, y1, x2, y2, p.rest + length, p.rest, gap, half - (round and width or 0), round)
            elseif round then
                x1, y1, x2, y2 = G.InCircle(x1, y1, x2, y2, half - rim / 2)
                if x1 then n = DrawPiece(n, x1, y1, x2, y2) end
            else
                n = DrawPiece(n, x1, y1, x2, y2)
            end
        end
    end
    HideRest(n + 1, Way.drawn, Way.rims, Way.lines)
    HideRest(dots + 1, shownDots, Way.dotRims, Way.dots)
    Way.drawn, shownDots = n, dots
    DrawGoal(x, y, c, s, scale, ox, oy, half, round)
end
