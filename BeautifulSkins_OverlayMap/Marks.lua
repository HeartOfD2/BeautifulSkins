-- Marks on the overlay map: the other targets of the navigation's list, the own corpse, flight masters and group members.
-- Read only while the map is visible (Window.lua), each at its own pace.
local _, ns = ...
local G = ns.Geometry
local nav = ns.navigation
local IsNum, Try, CanAccess = nav.IsNum, ns.Try, ns.CanAccess

local Marks = { pool = {}, count = 0 }
ns.Marks = Marks

local EVERY = { targets = 2, corpse = 1, flights = 30, group = 0.2 } -- seconds
local SAME = 2 -- yards: the goal has its own mark
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local SIZE = { targets = 9, corpse = 18, flights = 17, group = 11 } -- pixels
local LEVEL = { corpse = 1 } -- draw sublevel, else -2: the skull lies over the goal's disc (Way.lua), the way leads to the corpse
local WHITE, YELLOW = { 1, 1, 1 }, { 1, 0.82, 0.1 }

local canvas, DISC
local lists = { targets = {}, corpse = {}, flights = {}, group = {} } -- [kind] = marks { x, y, color, texture, atlas }
local ORDER = { "flights", "targets", "corpse", "group" } -- the later ones lie above
local OPTION = { targets = "markTargets", corpse = "markCorpse", flights = "markFlights", group = "markGroup" }
local due = {} -- [kind] = when it is read again
local wanted = {} -- [kind] = its option at the last reading

function Marks.Create(onCanvas)
    canvas = onCanvas
    DISC = "Interface\\AddOns\\" .. nav.packName .. "\\Media\\ring.tga"
end

---------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------

local Read = {}
Marks.sources = Read

function Read.targets(continent, goal)
    local list, accent = {}, { nav.Accent() }
    for _, group in ipairs(nav.Sources.Collect()) do
        for _, target in ipairs(group.goals) do
            if target.cont == continent and not (goal and nav.SamePlace(target, goal, SAME)) then
                list[#list + 1] = { x = target.x, y = target.y, color = accent }
            end
        end
    end
    return list
end

function Read.corpse(continent)
    local corpse = nav.IsDead() and nav.CorpseGoal()
    if corpse and corpse.cont == continent then return { { x = corpse.x, y = corpse.y, color = WHITE, texture = SKULL } } end
    return {}
end

-- The continent's map above the one the player is on.
local function ContinentMap()
    local mapID = Try(C_Map.GetBestMapForUnit, "player")
    local continent = Enum.UIMapType and Enum.UIMapType.Continent
    for _ = 1, 6 do
        local info = IsNum(mapID) and Try(C_Map.GetMapInfo, mapID)
        if type(info) ~= "table" or not CanAccess(info) then return end
        if info.mapType == continent then return mapID end
        mapID = info.parentMapID
    end
end

-- Those of the own faction and the neutral ones. Whether the character has learned them the game does not say on Forever
-- (every node reads as found).
function Read.flights(continent)
    local list = {}
    local mapID = C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap and ContinentMap()
    if not mapID then return list end
    local other = UnitFactionGroup("player") == "Horde" and "Alliance" or "Horde"
    other = Enum.FlightPathFaction and Enum.FlightPathFaction[other]
    for _, node in ipairs(Try(C_TaxiMap.GetTaxiNodesForMap, mapID) or {}) do
        local pos = type(node) == "table" and node.position
        if pos and (other == nil or node.faction ~= other) and not (type(node.name) == "string" and node.name:find("^zz")) then
            local cont, x, y = nav.WorldPos(mapID, pos.x, pos.y)
            if cont == continent then
                local atlas = type(node.atlasName) == "string" and node.atlasName ~= "" and node.atlasName or "flightmaster"
                local known = C_Texture and C_Texture.GetAtlasInfo and Try(C_Texture.GetAtlasInfo, atlas)
                list[#list + 1] = { x = x, y = y, color = known and WHITE or YELLOW, atlas = known and atlas or nil }
            end
        end
    end
    return list
end

local function ClassColor(unit)
    local _, class = UnitClass(unit)
    local color = CanAccess(class) and type(class) == "string" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return color and { color.r, color.g, color.b } or WHITE
end

function Read.group(continent)
    local list = {}
    local raid = IsInRaid()
    local unitKind, last = raid and "raid" or "party", raid and GetNumGroupMembers() or GetNumSubgroupMembers()
    for i = 1, last do
        local unit = unitKind .. i
        local x, y, _, inst = UnitPosition(unit)
        local me = raid and UnitIsUnit(unit, "player")
        if IsNum(x) and IsNum(y) and IsNum(inst) and inst == continent and not (CanAccess(me) and me) then
            list[#list + 1] = { x = x, y = y, color = ClassColor(unit) }
        end
    end
    return list
end

-- Options changed: what is on the map is dressed anew. Only another accent needs new places, those of the targets.
local accent
function Marks.Style()
    for _, mark in ipairs(Marks.pool) do mark.place = nil end
    local now = table.concat({ nav.Accent() }, " ")
    if now ~= accent then accent, due.targets = now, nil end
end

-- The continent changed, or the map was hidden: everything is read again.
function Marks.Fresh()
    wipe(due)
end

-- true = something was read again, so a new picture is due.
function Marks.Read(continent, goal)
    local now, map, changed = GetTime(), ns.db.map, false
    for kind, seconds in pairs(EVERY) do
        local on = map[OPTION[kind]]
        if on ~= wanted[kind] or now >= (due[kind] or 0) then
            due[kind], wanted[kind] = now + seconds, on
            local before = #lists[kind]
            lists[kind] = on and Read[kind](continent, goal) or {}
            changed = changed or before > 0 or #lists[kind] > 0
        end
    end
    return changed
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local function Mark(i)
    local mark = Marks.pool[i]
    if not mark then
        mark = { rim = canvas:CreateTexture(nil, "OVERLAY", nil, -3), face = canvas:CreateTexture(nil, "OVERLAY", nil, -2) }
        mark.rim:SetTexture(DISC)
        mark.rim:SetVertexColor(0.03, 0.03, 0.03, 0.9)
        mark.rim:SetPoint("CENTER", mark.face, "CENTER")
        Marks.pool[i] = mark
    end
    return mark
end

local function Dress(mark, kind, place, size)
    local isDisc = not (place.atlas or place.texture)
    if place.atlas then
        mark.face:SetAtlas(place.atlas)
    else
        mark.face:SetTexture(place.texture or DISC)
        mark.face:SetTexCoord(0, 1, 0, 1)
    end
    mark.kind, mark.place, mark.isDisc = kind, place, isDisc
    mark.face:SetDrawLayer("OVERLAY", LEVEL[kind] or -2)
    mark.face:SetVertexColor(place.color[1], place.color[2], place.color[3])
    mark.face:SetSize(size, size)
    mark.rim:SetSize(size + 4, size + 4)
    mark.rim:SetShown(isDisc)
end

-- As Way.Draw.
function Marks.Draw(x, y, c, s, scale, ox, oy, half, round)
    local n, factor = 0, ns.db.map.markScale
    for _, kind in ipairs(ORDER) do
        local size = SIZE[kind] * factor
        for _, place in ipairs(lists[kind]) do
            local right, up = G.Project(place.x - x, place.y - y, c, s)
            right, up = right * scale + ox, up * scale + oy
            if G.Inside(right, up, half - size / 2, round) then
                n = n + 1
                local mark = Mark(n)
                if mark.place ~= place then Dress(mark, kind, place, size) end
                mark.face:SetPoint("CENTER", canvas, "CENTER", right, up)
                mark.face:Show()
                mark.rim:SetShown(mark.isDisc)
            end
        end
    end
    for i = n + 1, Marks.count do
        Marks.pool[i].face:Hide()
        Marks.pool[i].rim:Hide()
    end
    Marks.count = n
end

function Marks.Clear()
    for i = 1, Marks.count do
        Marks.pool[i].face:Hide()
        Marks.pool[i].rim:Hide()
    end
    Marks.count = 0
end
