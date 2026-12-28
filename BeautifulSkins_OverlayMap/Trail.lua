-- Where the player has walked, as faint dots on the overlay map. The one thing that is noted while the map is hidden (once a
-- second, and only with the option on): else the trail would have holes. It lasts for the session.
local _, ns = ...
local G = ns.Geometry
local nav = ns.navigation

local sqrt, max, abs = math.sqrt, math.max, math.abs

local Trail = { points = {}, dots = {}, count = 0 }
ns.Trail = Trail

local APART = 5 -- yards between two notes
local MOST = 1500 -- notes kept
local GAP = 7 -- pixels between two dots at least
local MOST_DOTS = 400
local SIZE = 4

local canvas, DISC
local number = 0 -- of the last note
local chosen, drawn = {}, 0 -- the notes on the map

function Trail.Create(onCanvas)
    canvas = onCanvas
    DISC = "Interface\\AddOns\\" .. nav.packName .. "\\Media\\ring.tga"
end

function Trail.Note()
    local map = ns.db.map
    if not (ns.On() and map.trail) then
        if Trail.points[1] then wipe(Trail.points) end
        return
    end
    local points, now = Trail.points, GetTime()
    while points[1] and (now - points[1].at > map.trailMinutes * 60 or #points > MOST) do table.remove(points, 1) end
    if UnitOnTaxi("player") then return end
    local x, y, continent = nav.PlayerPos()
    if not x then return end
    local last = points[#points]
    if last and last.continent == continent and sqrt((x - last.x) ^ 2 + (y - last.y) ^ 2) < APART then return end
    number = number + 1
    points[#points + 1] = { x = x, y = y, continent = continent, at = now, number = number }
end

-- The notes within so many yards of (x, y). Far out only every second, fourth, eighth ... of them: the same ones each time.
function Trail.Select(x, y, continent, yards, scale)
    local stride = 1
    while stride * APART * scale < GAP do stride = stride * 2 end
    local n = 0
    for i = #Trail.points, 1, -1 do
        local p = Trail.points[i]
        if p.number % stride == 0 and p.continent == continent and n < MOST_DOTS and max(abs(p.x - x), abs(p.y - y)) < yards then
            n = n + 1
            chosen[n] = p
        end
    end
    drawn = n
end

-- As Way.Draw.
function Trail.Draw(x, y, c, s, scale, ox, oy, half, round)
    local n = 0
    for i = 1, drawn do
        local right, up = G.Project(chosen[i].x - x, chosen[i].y - y, c, s)
        right, up = right * scale + ox, up * scale + oy
        if G.Inside(right, up, half - SIZE / 2, round) then
            n = n + 1
            local dot = Trail.dots[n]
            if not dot then
                dot = canvas:CreateTexture(nil, "ARTWORK", nil, -2)
                dot:SetTexture(DISC)
                dot:SetVertexColor(1, 1, 1, 0.55)
                dot:SetSize(SIZE, SIZE)
                Trail.dots[n] = dot
            end
            dot:SetPoint("CENTER", canvas, "CENTER", right, up)
            dot:Show()
        end
    end
    for i = n + 1, Trail.count do Trail.dots[i]:Hide() end
    Trail.count = n
end

function Trail.Clear()
    drawn = 0
    for i = 1, Trail.count do Trail.dots[i]:Hide() end
    Trail.count = 0
end
