-- Maths of the overlay map. World points are UnitPosition's (x north, y west, in yards); facing is 0 to the north and grows
-- counter-clockwise. Places on the map are pixels to the right and up from its middle; "half" is from there to its edge.
local _, ns = ...

local floor, sqrt, abs, max, min, huge = math.floor, math.sqrt, math.abs, math.max, math.min, math.huge

local G = {}
ns.Geometry = G

G.TILE = 1600 / 3 -- yards along one picture

-- An offset from the player (yards north and west) as yards to the right and ahead of the view (c, s = cos, sin of facing).
function G.Project(north, west, c, s)
    return north * s - west * c, north * c + west * s
end

-- Column (grows east) and row (grows south) of the picture under a world point.
-- The other way round: yards to the north and to the west.
function G.Unproject(right, up, c, s)
    return up * c + right * s, up * s - right * c
end

-- A square picture (half = half its side in pixels) laid turned at (right, up), corner by corner, as Questie draws its ways,
-- because SetRotation may turn only the image inside a rectangle that stays upright: the region is the box around the
-- turned square, and its corners are pulled in from there. Order: upper left, lower left, upper right, lower right.
-- c, s = cos and sin of the angle it is turned clockwise (the view's facing, for a picture with north up).
function G.Lay(picture, canvas, right, up, half, c, s)
    local a, b = half * c, half * s
    local box = abs(a) + abs(b)
    picture:SetSize(2 * box, 2 * box)
    picture:SetPoint("CENTER", canvas, "CENTER", right, up)
    picture:SetVertexOffset(1, b - a + box, a + b - box)
    picture:SetVertexOffset(2, box - a - b, b - a + box)
    picture:SetVertexOffset(3, a + b - box, a - b - box)
    picture:SetVertexOffset(4, a - b - box, box - a - b)
end

function G.TileAt(x, y)
    return floor(32 - y / G.TILE), floor(32 - x / G.TILE)
end

function G.TileCentre(column, row)
    return (31.5 - row) * G.TILE, (31.5 - column) * G.TILE
end

-- The part of a line inside a circle around the middle, or nothing.
function G.InCircle(x1, y1, x2, y2, half)
    local dx, dy = x2 - x1, y2 - y1
    local a = dx * dx + dy * dy
    if a == 0 then return end
    local b, c = x1 * dx + y1 * dy, x1 * x1 + y1 * y1 - half * half
    local root = b * b - a * c
    if root <= 0 then return end
    root = sqrt(root)
    local first, last = max(0, (-b - root) / a), min(1, (-b + root) / a)
    if first >= last then return end
    return x1 + dx * first, y1 + dy * first, x1 + dx * last, y1 + dy * last
end

function G.Inside(x, y, half, round)
    if round then return x * x + y * y <= half * half end
    return abs(x) <= half and abs(y) <= half
end

-- Where the ray from a place inside (x, y) towards (dx, dy) meets the edge.
function G.ToEdge(x, y, dx, dy, half, round)
    local way
    if round then
        local a, b = dx * dx + dy * dy, x * dx + y * dy
        if a == 0 then return x, y end
        way = (-b + sqrt(max(0, b * b - a * (x * x + y * y - half * half)))) / a
    else
        way = min(dx ~= 0 and ((dx > 0 and half or -half) - x) / dx or huge, dy ~= 0 and ((dy > 0 and half or -half) - y) / dy or huge)
        if way == huge then return x, y end
    end
    return x + dx * way, y + dy * way
end
