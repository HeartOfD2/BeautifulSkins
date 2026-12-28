-- The words under the overlay map: where the way leads, how far and how long, and the next boat or portal. Read twice a
-- second (Window.lua).
local _, ns = ...
local L = ns.L
local nav = ns.navigation

local Info = { rows = {} }
ns.Info = Info

local RIDES = { flight = "Flight path", boat = "Boat", tram = "Tram", portal = "Portal", teleport = "Teleport" }

local function Row(i)
    local row = Info.rows[i]
    if not row then
        row = ns.Window.top:CreateFontString(nil, "OVERLAY")
        row:SetFont(STANDARD_TEXT_FONT, 12, "")
        row:SetShadowOffset(1, -1)
        row:SetShadowColor(0, 0, 0, 1)
        row:SetPoint("TOP", ns.Window.top, "BOTTOM", 0, -4 - (i - 1) * 16)
        Info.rows[i] = row
    end
    return row
end

function Info.Style(font, flags)
    for i = 1, 3 do ns.SetFont(Row(i), font, 12, flags) end
end

function Info.Hide()
    for _, row in ipairs(Info.rows) do row:SetText("") end
end

local function Yards(target, router)
    local yards = router and router.WayLeft()
    if yards then return yards end
    return (nav.DistanceTo(target.cont, target.x, target.y))
end

local function Join(a, b)
    if a and b then return a .. " · " .. b end
    return a or b
end

local function Lines(target, router)
    local map = ns.db.map
    if not target then
        if map.auto == "ALWAYS" or not (map.showName or map.showDistance or map.showTime) then return {} end
        return { L["No route."] }
    end
    local list = {}
    if map.showName and target.name then list[#list + 1] = target.name end
    local seconds, ride
    if router then seconds, ride = router.Route() end
    local yards = map.showDistance and Yards(target, router)
    local far = yards and nav.DistanceText(yards) or nil
    local numbers = Join(far, map.showTime and nav.FormatTime(seconds) or nil)
    if numbers then list[#list + 1] = numbers end
    if ride and map.showTime then
        local text = L[RIDES[ride.mode] or "Transport"]
        if ride.to then text = text .. ": " .. ride.to end
        list[#list + 1] = Join(text, ride.wait and nav.FormatTime(ride.wait) or nil)
    end
    return list
end

-- router = the route addon that leads there, or nil: a straight line.
function Info.Update(target, router)
    local list = Lines(target, router)
    for i = 1, 3 do Row(i):SetText(list[i] or "") end
end
