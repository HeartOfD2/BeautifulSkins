-- PathLab's way as dots instead of a line, on the world map and on the minimap (PathLab itself only knows the line).
-- PathLab draws both with a pen of its own (Lines.lua createPen): one unnamed frame per map with pooled Line regions and
-- round ends, a dark one (level 0) under each coloured one (level 1), and its marks above. We let it draw, make its lines
-- and round ends invisible and lay our dots along the coloured lines, in the same frame below its marks. Place, clipping,
-- colours, width and the end of the way thus stay PathLab's. Nothing is saved in PathLab; off gives its line back.
-- Since 3.4 the pen only sets again what changed since its last drawing, so any single change counts as a new drawing.
local _, ns = ...

local LINE_FILE, DOT_FILE = "Interface\\AddOns\\Pathlab\\Line", "Interface\\AddOns\\Pathlab\\Dot"
local CORE, RIM, SPACING = 4 / 3, 2, 3 -- in widths of PathLab's line: dot, its dark rim, from dot to dot
local RIM_COLOR = { 0.03, 0.03, 0.03, 0.8 } -- as PathLab's dark line
local MAX_DOTS = 1500 -- per map
-- in widths of the line: two pieces this close belong together. PathLab lets both reach past a gentle corner (up to 60
-- degrees), which leaves their ends up to 0.27 apart.
local JOINED = 0.3
local FIND_EVERY, LOOK_EVERY = 1, 0.1 -- seconds
local FIRST_REGIONS = 8 -- PathLab's frame has a Line among its first regions as soon as it has drawn

local floor, sqrt, abs, max, min = math.floor, math.sqrt, math.abs, math.max, math.min

local function Number(v)
    return ns.CanAccess(v) and type(v) == "number"
end

---------------------------------------------------------------------------
-- The two maps
---------------------------------------------------------------------------

-- layer: PathLab's frame; lines: its Line regions; known: [region] = its opacity; pool: our dots; anchors: a dot of each
-- stretch as a place on the ground, so that the dots stay where they are while the player walks along them.
local function View(fields)
    fields.lines, fields.pool, fields.anchors, fields.used, fields.wait = {}, {}, {}, 0, 0
    fields.known = setmetatable({}, { __mode = "k" })
    return fields
end

local world = View({ option = "pathlabDotsMap" })
local mini = View({ option = "pathlabDotsMinimap" })
local views = { world, mini }

function world.Parent()
    local map = rawget(_G, "WorldMapFrame")
    if type(map) == "table" and type(map.GetCanvas) == "function" and map:IsVisible() then return map:GetCanvas() end
end

-- The part of the canvas on the screen, in the canvas's own units from its top left corner (y grows up).
local function VisibleBox()
    local map = rawget(_G, "WorldMapFrame")
    local canvas = world.Parent()
    local window = canvas and map.ScrollContainer
    if type(window) ~= "table" then return nil end
    local own, outer = canvas:GetEffectiveScale(), window:GetEffectiveScale()
    local x, y = canvas:GetLeft(), canvas:GetTop()
    local left, right, bottom, top = window:GetLeft(), window:GetRight(), window:GetBottom(), window:GetTop()
    if not (Number(own) and Number(outer) and Number(x) and Number(y) and Number(left) and Number(right)
        and Number(bottom) and Number(top)) or own <= 0 then
        return nil
    end
    local f = outer / own
    return left * f - x, right * f - x, bottom * f - y, top * f - y
end

-- Dots only around what the map shows: a way across the continent has thousands. Half a window more on each side.
function world.Capture(view)
    local left, right, bottom, top = VisibleBox()
    if left then
        local w, h = (right - left) / 2, (top - bottom) / 2
        view.left, view.right, view.bottom, view.top = left - w, right + w, bottom - h, top + h
    else
        view.left = nil
    end
end

-- The player moved the map out of the part that has dots (PathLab does not draw again for that).
function world.Moved(view)
    if not view.left then return false end
    local left, right, bottom, top = VisibleBox()
    return left ~= nil and (left < view.left or right > view.right or bottom < view.bottom or top > view.top)
end

function world.ToGround(_, x, y) return x, y end -- the canvas is the ground
world.FromGround = world.ToGround

function mini.Parent()
    local map = rawget(_G, "Minimap")
    return type(map) == "table" and map:IsVisible() and map:GetParent() or nil
end

-- Where the player stood and looked when PathLab drew (Lines.lua minimapView). UnitPosition: x grows north, y west.
function mini.Capture(view)
    view.scale = nil
    local x, y = ns.PlayerPos()
    local yards = C_Minimap and C_Minimap.GetViewRadius and C_Minimap.GetViewRadius()
    local width = Minimap:GetWidth()
    if not (x and Number(yards) and yards > 0 and Number(width) and width > 0) then return end
    local facing = 0
    if GetCVar("rotateMinimap") == "1" then
        facing = ns.PlayerFacing()
        if not facing then return end
    end
    view.x, view.y, view.cos, view.sin, view.scale = x, y, math.cos(facing), math.sin(facing), width / 2 / yards
end

function mini.ToGround(view, x, y)
    if not view.scale then return nil end
    local east, north = x * view.cos - y * view.sin, x * view.sin + y * view.cos
    return view.x + north / view.scale, view.y - east / view.scale
end

function mini.FromGround(view, x, y)
    if not view.scale then return nil end
    local east, north = (view.y - y) * view.scale, (x - view.x) * view.scale
    return east * view.cos + north * view.sin, north * view.cos - east * view.sin
end

---------------------------------------------------------------------------
-- PathLab's own regions
---------------------------------------------------------------------------

-- [what GetTexture reports] = "line" | "dot": a path or a file id, whichever this client hands out.
local files
local function KindOf(region)
    if type(region.GetTexture) ~= "function" then return nil end
    if not files then
        files = {}
        local probe = UIParent:CreateTexture(nil, "BACKGROUND")
        probe:Hide()
        for path, kind in pairs({ [LINE_FILE] = "line", [DOT_FILE] = "dot" }) do
            probe:SetTexture(path)
            local id = probe:GetTexture()
            if id ~= nil then files[id] = kind end
        end
        probe:SetTexture(nil)
    end
    local file = region:GetTexture()
    return file ~= nil and files[file] or nil
end

-- A region's opacity and the alpha of its colour are one value in the client: every new colour of PathLab's shows the
-- region again, so this runs after each of them.
local function Veil(view, region)
    local alpha = region:GetAlpha()
    if alpha == 0 then return end
    view.known[region] = alpha
    region:SetAlpha(0)
end

local function Dirty(view)
    if view.dirty then return end
    view.dirty = true
    view:Capture()
end

local function Adopt(view)
    local count = view.layer:GetNumRegions()
    if count == view.count then return end
    view.count = count
    for _, region in ipairs({ view.layer:GetRegions() }) do
        if view.known[region] == nil then
            local kind = KindOf(region)
            view.known[region] = kind and region:GetAlpha() or false
            if kind then
                hooksecurefunc(region, "SetVertexColor", function(self)
                    if not view.on then return end
                    Veil(view, self)
                    if kind == "line" then Dirty(view) end
                end)
                Veil(view, region)
            end
            if kind == "line" then
                view.lines[#view.lines + 1] = region
                local function Drawn()
                    if view.on then Dirty(view) end
                end
                for _, method in ipairs({ "SetStartPoint", "SetEndPoint", "SetThickness", "SetDrawLayer", "Show", "Hide" }) do
                    hooksecurefunc(region, method, Drawn)
                end
            end
        end
    end
end

local function HasLine(frame)
    if frame:IsForbidden() or frame:GetName() ~= nil then return false end
    for i = 1, min(frame:GetNumRegions(), FIRST_REGIONS) do
        local region = select(i, frame:GetRegions())
        if region:GetObjectType() == "Line" and KindOf(region) == "line" then return true end
    end
    return false
end

local function Find(view)
    local parent = view.Parent()
    if not parent then return end
    for _, child in ipairs({ parent:GetChildren() }) do
        if HasLine(child) then
            view.layer = child
            Dirty(view)
            return
        end
    end
end

---------------------------------------------------------------------------
-- Dots
---------------------------------------------------------------------------

local function NewTexture(view, level)
    local texture = view.layer:CreateTexture(nil, "ARTWORK", nil, level)
    texture:SetTexture(DOT_FILE)
    texture:SetSnapToPixelGrid(false)
    texture:SetTexelSnappingBias(0)
    view.known[texture] = false -- not PathLab's
    view.count = view.count + 1
    return texture
end

local function Place(view, x, y, line)
    if view.used >= MAX_DOTS then return end
    view.used = view.used + 1
    local dot = view.pool[view.used]
    if not dot then
        dot = { rim = NewTexture(view, 0), core = NewTexture(view, 1) }
        dot.rim:SetVertexColor(RIM_COLOR[1], RIM_COLOR[2], RIM_COLOR[3], RIM_COLOR[4])
        view.pool[view.used] = dot
    end
    if dot.width ~= line.width then
        dot.width = line.width
        dot.rim:SetSize(RIM * line.width, RIM * line.width)
        dot.core:SetSize(CORE * line.width, CORE * line.width)
    end
    if dot.r ~= line.r or dot.g ~= line.g or dot.b ~= line.b then
        dot.r, dot.g, dot.b = line.r, line.g, line.b
        dot.core:SetVertexColor(line.r, line.g, line.b, 1)
    end
    dot.rim:SetPoint("CENTER", view.layer, line.point, x, y)
    dot.core:SetPoint("CENTER", view.layer, line.point, x, y)
    if view.used > (view.shown or 0) then
        view.shown = view.used
        dot.rim:Show()
        dot.core:Show()
    end
end

local function HideRest(view)
    for i = view.used + 1, view.shown or 0 do
        view.pool[i].rim:Hide()
        view.pool[i].core:Hide()
    end
    view.shown, view.used = view.used, 0
end

local pieces = {} -- the coloured lines of one drawing in PathLab's order; the tables are used again

local function ReadPieces(view)
    local count = 0
    for _, line in ipairs(view.lines) do
        if line:IsShown() and select(2, line:GetDrawLayer()) == 1 then
            local point, _, x1, y1 = line:GetStartPoint()
            local _, _, x2, y2 = line:GetEndPoint()
            local width = line:GetThickness()
            if Number(x1) and Number(y1) and Number(x2) and Number(y2) and Number(width) and width > 0 then
                count = count + 1
                local p = pieces[count] or {}
                pieces[count] = p
                p.point, p.x1, p.y1, p.x2, p.y2, p.width = point, x1, y1, x2, y2, width
                p.r, p.g, p.b = line:GetVertexColor()
                p.length = sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
            end
        end
    end
    return count
end

-- How far along the pieces first..last the point lies; nil when it is not on them.
local function Along(first, last, x, y, tolerance)
    local best, at, way = tolerance * tolerance, nil, 0
    for i = first, last do
        local p = pieces[i]
        if p.length > 0 then
            local dx, dy = (p.x2 - p.x1) / p.length, (p.y2 - p.y1) / p.length
            local along = max(0, min(p.length, (x - p.x1) * dx + (y - p.y1) * dy))
            local offX, offY = p.x1 + along * dx - x, p.y1 + along * dy - y
            local off = offX * offX + offY * offY
            if off < best then best, at = off, way + along end
        end
        way = way + p.length
    end
    return at
end

local function PointAt(first, last, way)
    for i = first, last do
        local p = pieces[i]
        if (way <= p.length or i == last) and p.length > 0 then
            local t = min(1, way / p.length)
            return p.x1 + t * (p.x2 - p.x1), p.y1 + t * (p.y2 - p.y1)
        end
        way = way - p.length
    end
end

-- Nothing between the two points can be in the part of the map that gets dots.
local function Outside(view, x1, y1, x2, y2)
    return view.left and (max(x1, x2) < view.left or min(x1, x2) > view.right
        or max(y1, y2) < view.bottom or min(y1, y2) > view.top)
end

-- One stretch without a gap. The dots go on from the dot remembered of it, which is changed for one further on before
-- the player reaches it. Returns the dot to remember.
local function LayStretch(view, first, last)
    local length = 0
    for i = first, last do length = length + pieces[i].length end
    local spacing = SPACING * pieces[first].width
    local phase, kept, keptAt = 0, nil, nil
    for _, anchor in ipairs(view.anchors) do
        local x, y = view:FromGround(anchor[1], anchor[2])
        keptAt = x and Along(first, last, x, y, spacing / 5)
        if keptAt then
            kept, phase = anchor, keptAt % spacing
            break
        end
    end
    if not kept or keptAt < length / 5 or keptAt > length * 4 / 5 then
        local middle = phase + max(0, floor((length / 2 - phase) / spacing + 0.5)) * spacing
        if middle <= length and not (kept and abs(middle - keptAt) < spacing / 2) then
            local x, y = PointAt(first, last, middle)
            if x then x, y = view:ToGround(x, y) end
            if x then kept = { x, y } end
        end
    end

    local way, nextDot = 0, phase
    for i = first, last do
        local p = pieces[i]
        local stop = way + p.length
        if Outside(view, p.x1, p.y1, p.x2, p.y2) then
            if nextDot <= stop then nextDot = nextDot + (floor((stop - nextDot) / spacing) + 1) * spacing end
        else
            while nextDot <= stop and p.length > 0 do
                local t = (nextDot - way) / p.length
                local x, y = p.x1 + t * (p.x2 - p.x1), p.y1 + t * (p.y2 - p.y1)
                if not Outside(view, x, y, x, y) then Place(view, x, y, p) end
                nextDot = nextDot + spacing
            end
        end
        way = stop
    end
    return kept
end

local function Lay(view)
    view.dirty = false
    Adopt(view)
    local count, first, anchors = ReadPieces(view), 1, {}
    for i = 1, count do
        local p, after = pieces[i], i < count and pieces[i + 1] or nil
        local gap = p.width * JOINED
        if not after or abs(after.x1 - p.x2) > gap or abs(after.y1 - p.y2) > gap then
            anchors[#anchors + 1] = LayStretch(view, first, i)
            first = i + 1
        end
    end
    view.anchors = anchors
    HideRest(view)
end

---------------------------------------------------------------------------
-- On and off
---------------------------------------------------------------------------

local function TurnOn(view)
    view.on, view.wait = true, 0
    if not view.layer then return end
    for region, alpha in pairs(view.known) do
        if alpha then Veil(view, region) end
    end
    Dirty(view)
end

local function TurnOff(view)
    view.on, view.dirty = false, false
    for region, alpha in pairs(view.known) do
        if alpha then region:SetAlpha(alpha) end
    end
    view.used = 0
    HideRest(view)
end

local function Update(view, elapsed)
    view.wait = view.wait - elapsed
    if view.wait <= 0 then
        view.wait = view.layer and LOOK_EVERY or FIND_EVERY
        if not view.layer then
            Find(view)
        elseif view.Moved and view:Moved() then
            Dirty(view)
        end
    end
    if not view.layer then return end
    if view.layer:GetNumRegions() ~= view.count then Dirty(view) end -- a longer way, the pieces before it as they were
    if view.dirty then Lay(view) end
end

local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function(_, elapsed) -- lint:ignore (PathLab draws the minimap anew with every step)
    for _, view in ipairs(views) do
        if view.on then
            local ok, err = pcall(Update, view, elapsed)
            if not ok then -- one report, and PathLab's line is back
                view.failed = true
                TurnOff(view)
                geterrorhandler()(err)
            end
        end
    end
end)
ns.PathLabDots = { frame = driver }

ns.RegisterRefresh(function()
    if not ns.db then return end
    local any = false
    for _, view in ipairs(views) do
        local on = ns.db.nav[view.option] == true and not view.failed and ns.Engines.PATHLAB.Available()
        if on ~= (view.on or false) then
            if on then TurnOn(view) else TurnOff(view) end
        end
        any = any or on
    end
    driver:SetShown(any)
end)
