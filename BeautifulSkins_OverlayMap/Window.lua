-- The overlay map's window: when it is there (a held key, toggled, by itself), its place, size, zoom and look, and one
-- picture after the other while it is visible. Nothing is worked out while it is hidden; only "with a route" looks twice
-- a second whether there is one.
local _, ns = ...
local L = ns.L
local G, Ground, Cave, Way, Trail, Marks = ns.Geometry, ns.Ground, ns.Cave, ns.Way, ns.Trail, ns.Marks
local nav = ns.navigation

local floor, sqrt, abs, max, min, cos, sin = math.floor, math.sqrt, math.abs, math.max, math.min, math.cos, math.sin

local W = { held = false, whole = false }
ns.Window = W

local DISC = "Interface\\AddOns\\" .. ns.packName .. "\\Media\\disc.tga"
local SELECT_EVERY = 0.5 -- seconds: selection of the way near the player, and the look whether we are indoors
local STILL = 0.1 -- pixels: less than that is no reason for a new picture
local BACK_PACE = 8 -- a map that was pulled away gets so much of the way back done per second
local KEY_EVERY = 0.2 -- seconds: is the held key still down
local MARGIN = 30 -- yards around the map that are kept ready between two selections
local ZOOM_STEP = 1.25 -- one notch of the mouse wheel
local ZOOM_PACE = 10 -- the zoom gets so much of what is left done per second
local RUN = 7 -- yards per second on foot
local SPEED_MOST = 2.5 -- times further out at most when the player is fast
local MANY = 100 -- pictures: more are not kept while the map is hidden
local BORDER_LINES = 72 -- of the round border

---------------------------------------------------------------------------
-- Frames: root is there while the map is wanted, window only while the game tells place and view
---------------------------------------------------------------------------

local root = CreateFrame("Frame", nil, UIParent)
root:SetFrameStrata("HIGH") -- Apply sets the wanted one
root:SetClampedToScreen(true)
root:EnableMouse(false)
root:Hide()

local window = CreateFrame("Frame", nil, root)
window:SetAllPoints(root)
window:Hide()

local panel = window:CreateTexture(nil, "BACKGROUND")
panel:SetAllPoints(window)

local clip = CreateFrame("Frame", nil, window)
clip:SetAllPoints(window)
clip:SetClipsChildren(true)
local canvas = CreateFrame("Frame", nil, clip) -- clipping counts for child frames, not for the frame's own regions
canvas:SetAllPoints(clip)
local mask = canvas:CreateMaskTexture()
mask:SetTexture(DISC, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
mask:SetAllPoints(canvas)

local top = CreateFrame("Frame", nil, window) -- border, letters and texts: above the clipped part
top:SetAllPoints(window)
top:SetFrameLevel(canvas:GetFrameLevel() + 5)

Ground.Create(canvas, mask)
Cave.Create(canvas, mask)
Trail.Create(canvas)
Marks.Create(canvas)
Way.Create(canvas)

local function PlayerMark(file, sublevel)
    local mark = canvas:CreateTexture(nil, "OVERLAY", nil, sublevel)
    mark:SetTexture("Interface\\AddOns\\" .. nav.packName .. "\\Media\\" .. file .. ".tga")
    return mark
end
local markRim, mark = PlayerMark("chevron_outline", 2), PlayerMark("chevron", 3)
markRim:SetVertexColor(0, 0, 0, 0.9)

local letters = {}
for i, spec in ipairs({ { "N", 1, 0 }, { "E", 0, -1 }, { "S", -1, 0 }, { "W", 0, 1 } }) do
    local text = top:CreateFontString(nil, "OVERLAY")
    text:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
    letters[i] = { text = text, key = spec[1], north = spec[2], west = spec[3] }
end

W.root, W.window, W.canvas, W.top, W.mark, W.letters, W.border = root, window, canvas, top, mark, letters, {}

---------------------------------------------------------------------------
-- Look and place
---------------------------------------------------------------------------

local half, round = 140, false
local reach = 100 -- yards from the centre to the edge right now; it follows the wanted one
local wait = 0 -- seconds until the next selection
local seen = {} -- what the last picture was made of

local function Redraw()
    wait, seen.x = 0, nil
end

-- After a time without pictures: the places are read again too.
local function Fresh()
    Redraw()
    Marks.Fresh()
end

local function Border(shown)
    local count, r, g, b = 0, nil, nil, nil
    if shown then
        count = round and BORDER_LINES or 4
        r, g, b = nav.Accent()
    end
    for i = 1, count do
        local line = W.border[i]
        if not line then
            line = top:CreateLine(nil, "ARTWORK")
            W.border[i] = line
        end
        local x1, y1, x2, y2
        if round then
            local a, z = (i - 1) / count * 2 * math.pi, i / count * 2 * math.pi
            x1, y1, x2, y2 = half * cos(a), half * sin(a), half * cos(z), half * sin(z)
        else
            local corner = { { -1, 1, 1, 1 }, { 1, 1, 1, -1 }, { 1, -1, -1, -1 }, { -1, -1, -1, 1 } }
            local c = corner[i]
            x1, y1, x2, y2 = half * c[1], half * c[2], half * c[3], half * c[4]
        end
        line:SetThickness(round and 2 or 1.5)
        line:SetColorTexture(r, g, b, 1)
        line:SetStartPoint("CENTER", top, x1, y1)
        line:SetEndPoint("CENTER", top, x2, y2)
        line:Show()
    end
    for i = count + 1, #W.border do W.border[i]:Hide() end
end

local function Place()
    local map = ns.db.map
    root:ClearAllPoints()
    root:SetPoint("CENTER", UIParent, "CENTER", map.x, map.y)
end

local function Size()
    half = ns.db.map.size / 2
    root:SetSize(2 * half, 2 * half)
    Border(ns.db.map.border)
    W.PlaceGrip(half, round)
    Redraw()
end

local function Style()
    local map = ns.db.map
    round = map.shape == "ROUND"
    root:SetAlpha(map.alpha)
    local bg = nav.PANEL_BG
    if round then
        panel:SetTexture(DISC)
        panel:SetVertexColor(bg[1], bg[2], bg[3], map.panel)
    else
        panel:SetColorTexture(bg[1], bg[2], bg[3], map.panel)
        panel:SetVertexColor(1, 1, 1, 1)
    end
    Ground.Style(round)
    Cave.Style(round)
    Way.Style()
    Marks.Style()
    mark:SetSize(map.markSize, map.markSize)
    markRim:SetSize(map.markSize, map.markSize)
    local font, flags = nav.Font()
    local r, g, b = nav.Accent()
    for i, letter in ipairs(letters) do
        ns.SetFont(letter.text, font, 12, flags ~= "" and flags or "OUTLINE")
        letter.text:SetText(L[letter.key])
        letter.text:SetTextColor(i == 1 and r or 0.9, i == 1 and g or 0.9, i == 1 and b or 0.9)
        letter.text:SetShown(map.letters == "ALL" or map.letters == "NORTH" and i == 1)
    end
    ns.Info.Style(font, flags)
    Size()
end

---------------------------------------------------------------------------
-- What there is to show
---------------------------------------------------------------------------

-- The goal, whether a straight line leads to it (a target of the navigation that no route addon plans for), and the route addon.
local function Target()
    local router, state = ns.Router()
    if router then return state.goal, false, router end
    if nav.NavigationOn() then
        local goal = nav.Nav.Current()
        if goal and goal.cont and goal.x then return goal, true end
    end
end

local function Route()
    local goal, straight, router = Target()
    return router and router.Walks() or nil, goal, straight, router
end
W.Route = Route

---------------------------------------------------------------------------
-- Zoom
---------------------------------------------------------------------------

local speed = { factor = 1 }

-- Called once per selection: how fast the player is, from two places (the game's own number is secret in combat).
local function Speed(x, y)
    local now, factor = GetTime(), 1
    if ns.db.map.speedZoom and speed.x and now > speed.at and now - speed.at < 2 then
        local pace = sqrt((x - speed.x) ^ 2 + (y - speed.y) ^ 2) / (now - speed.at)
        factor = max(1, min(SPEED_MOST, pace / RUN))
        if factor < 1.1 then factor = 1 end
    end
    speed.x, speed.y, speed.at, speed.factor = x, y, now, factor
end

local function WantedReach()
    if W.whole and W.fit then return W.fit end
    local own = ns.db.map.reach
    return max(own, min(own * speed.factor, ns.REACH_MAX)) -- no further than the wheel goes
end

function W.Zoom(delta)
    W.pan.back = GetTime() + ns.db.map.panBack
    if W.whole then return end
    local map = ns.db.map
    map.reach = ns.Clamp(map.reach * ZOOM_STEP ^ -delta, ns.REACH_MIN, ns.REACH_MAX, 100)
end

-- Back to the default zoom of the options.
function W.ZoomHome()
    if W.whole then return end
    local map = ns.db.map
    map.reach = ns.Clamp(map.home, ns.REACH_MIN, ns.REACH_MAX, 100)
    ns.RereadPage()
end

function W.Reach() return reach end

---------------------------------------------------------------------------
-- One picture
---------------------------------------------------------------------------

local function DrawPlayer(facing, ox, oy)
    local inside = G.Inside(ox, oy, half, round)
    mark:SetShown(inside)
    markRim:SetShown(inside)
    local turn = ns.db.map.northUp and facing or 0
    mark:SetRotation(turn)
    markRim:SetRotation(turn)
    mark:SetPoint("CENTER", canvas, "CENTER", ox, oy)
    markRim:SetPoint("CENTER", canvas, "CENTER", ox, oy)
end

local function DrawLetters(c, s)
    for _, letter in ipairs(letters) do
        if letter.text:IsShown() then
            local right, up = G.Project(letter.north, letter.west, c, s)
            local x, y = G.ToEdge(0, 0, right, up, half - 10, round)
            letter.text:SetPoint("CENTER", top, "CENTER", x, y)
        end
    end
end

-- Without a place or a view: nothing, but while the map is being moved its empty panel.
local blank = false -- everything is cleared already
local function DrawNothing()
    Fresh()
    window:SetShown(not ns.db.map.locked)
    if blank then return end
    blank = true
    Ground.Clear()
    Cave.Show(nil)
    Way.Clear()
    Trail.Clear()
    Marks.Clear()
    ns.Info.Hide()
end

-- The place in the middle of the map: ahead of the player as the options say, or where the player pulled it with Shift and
-- the mouse. Some seconds later it glides back.
local pan = { on = false, x = 0, y = 0, back = 0 } -- W.dragging = "pan" while it is pulled
W.pan = pan
local function Middle(x, y, c, s, scale, down, elapsed)
    local north, west = G.Unproject(0, down / scale, c, s)
    local homeX, homeY = x + north, y + west
    if not pan.on then return homeX, homeY end
    if W.dragging ~= "pan" and GetTime() >= pan.back then
        local left = 1 - min(1, elapsed * BACK_PACE)
        pan.x, pan.y = homeX + (pan.x - homeX) * left, homeY + (pan.y - homeY) * left
        if max(abs(pan.x - homeX), abs(pan.y - homeY)) * scale < 0.5 then
            pan.on = false
            return homeX, homeY
        end
    end
    return pan.x, pan.y
end

-- The map is pulled by so many pixels.
function W.Pull(right, up)
    if not seen.c then return end
    if not pan.on then pan.on, pan.x, pan.y = true, seen.cx, seen.cy end
    local north, west = G.Unproject(right / seen.scale, up / seen.scale, seen.c, seen.s)
    pan.x, pan.y = pan.x - north, pan.y - west
end

local function Draw(elapsed)
    local map = ns.db.map
    local x, y, continent = nav.PlayerPos()
    local facing = x and nav.PlayerFacing()
    if not facing then return DrawNothing() end
    window:Show()
    blank = false
    local walks, target, straight, router = Route()
    wait = wait - elapsed
    if W.whole and (not seen.whole or wait <= 0 or walks ~= seen.walks or target ~= seen.target) then -- it looks at every point
        local far = Way.Farthest(walks, target, x, y, continent)
        W.fit = far and max(ns.REACH_MIN, min(ns.REACH_MAX, far * 1.15)) or nil
    end
    seen.whole = W.whole
    local wanted = WantedReach()
    if abs(wanted - reach) > wanted * 0.003 then
        reach = reach + (wanted - reach) * min(1, elapsed * ZOOM_PACE)
        seen.x = nil
    elseif wanted ~= reach then
        reach, seen.x = wanted, nil
    end
    local down = (map.northUp or W.whole) and 0 or map.ahead * half
    local scale = half / reach
    local c, s = 1, 0
    if not map.northUp then c, s = cos(facing), sin(facing) end
    if continent ~= seen.continent then
        pan.on = false
        Marks.Fresh()
    end
    local moved = Marks.Read(continent, target)
    local cx, cy = Middle(x, y, c, s, scale, down, elapsed)
    local yards = reach * (round and 1 or 1.4143)
    if wait <= 0 or walks ~= seen.walks or target ~= seen.target or continent ~= seen.continent
        or reach > seen.reach * 1.25 or reach < seen.reach * 0.7
        or max(abs(cx - seen.selX), abs(cy - seen.selY)) > yards * 0.2 + MARGIN / 2 then
        if wait <= 0 then
            Speed(x, y)
            ns.Info.Update(target, router)
            seen.indoors = type(IsIndoors) == "function" and IsIndoors() and true or false
            seen.cave = seen.indoors and map.caves and Cave.At(x, y, continent) or nil
        end
        wait = SELECT_EVERY
        Way.Select(walks, target, straight, cx, cy, continent, yards * 1.3 + MARGIN, scale)
        if map.trail then Trail.Select(cx, cy, continent, yards * 1.3 + MARGIN, scale) else Trail.Clear() end
        seen.walks, seen.target, seen.continent, seen.reach = walks, target, continent, reach
        seen.selX, seen.selY = cx, cy
    elseif seen.x and not (seen.loading or moved) and max(abs(x - seen.x), abs(y - seen.y), abs(cx - seen.cx), abs(cy - seen.cy)) * scale < STILL
        and abs(facing - seen.facing) * half < STILL then
        return
    end
    seen.x, seen.y, seen.facing, seen.cx, seen.cy, seen.c, seen.s, seen.scale = x, y, facing, cx, cy, c, s, scale
    local ox, oy = G.Project((x - cx) * scale, (y - cy) * scale, c, s)
    -- indoors the pictures would show the roof; the whole route is about the land. While zooming out: what it will need.
    seen.loading = Ground.Choose(cx, cy, (W.whole or not seen.indoors) and continent or nil, yards * max(1, wanted / reach))
    Ground.Draw(x, y, c, s, scale, ox, oy, half)
    Cave.Show(not W.whole and seen.cave or nil)
    Cave.Draw(x, y, c, s, scale, ox, oy, half)
    Trail.Draw(x, y, c, s, scale, ox, oy, half, round)
    Way.Draw(x, y, c, s, scale, ox, oy, half, round)
    Marks.Draw(x, y, c, s, scale, ox, oy, half, round)
    DrawPlayer(facing, ox, oy)
    DrawLetters(c, s)
end

-- for /boverlay info
W.cost = { pictures = 0, sum = 0, most = 0 }
local look = 0
root:SetScript("OnUpdate", function(_, elapsed) -- lint:ignore (only while the map is shown; it has to turn smoothly)
    look = look + elapsed
    if look >= KEY_EVERY then
        look = 0
        ns.Keys.Check()
        if not root:IsShown() then return end
    end
    local start = debugprofilestop()
    Draw(elapsed)
    local took, cost = debugprofilestop() - start, W.cost
    cost.pictures, cost.sum, cost.most = cost.pictures + 1, cost.sum + took, max(cost.most, took)
end)

---------------------------------------------------------------------------
-- When it is there
---------------------------------------------------------------------------

root:SetScript("OnHide", function()
    if Ground.count > MANY then Ground.Clear() end -- the whole route: hundreds of pictures nobody looks at
end)

-- What the toggle key said against byItself, until that changes (a route begins or ends) or the options do: true | false | nil
local override
local byItself = false -- whether it would show by itself, as of the last look
local fighting = false
local called = false -- the toggle key brought it back for this fight
local TRAVEL = { [3] = true, [4] = true, [16] = true, [27] = true, [29] = true } -- forms: travel, aquatic, ghost wolf, flight

local function Riding()
    if IsMounted() or UnitOnTaxi("player") then return true end
    local form = type(GetShapeshiftFormID) == "function" and GetShapeshiftFormID()
    return nav.IsNum(form) and TRAVEL[form] == true
end

-- Hidden because of the fight.
local function Away()
    local hide = ns.db.map.hideCombat
    return fighting and not called and (hide == "ALWAYS" or hide == "AFOOT" and not Riding())
end

local function ByItself()
    local auto = ns.db.map.auto
    if auto == "ALWAYS" then return true end
    if auto ~= "ROUTE" then return false end
    return Target() ~= nil
end

local function Stays()
    local now = ByItself()
    if now ~= byItself then byItself, override = now, nil end
    if override ~= nil then return override end
    return byItself
end

local wheelAnywhere = CreateFrame("Frame", nil, UIParent) -- while a key is held the wheel zooms wherever the mouse is
wheelAnywhere:SetAllPoints(UIParent)
wheelAnywhere:SetFrameStrata("FULLSCREEN_DIALOG")
wheelAnywhere:EnableMouse(false)
wheelAnywhere:EnableMouseWheel(true)
wheelAnywhere:SetScript("OnMouseWheel", function(_, delta) W.Zoom(delta) end)
wheelAnywhere:Hide()
W.wheelAnywhere = wheelAnywhere

local function Apply()
    if not ns.db then return end
    local map = ns.db.map
    if not ns.On() then W.held, W.whole = false, false end
    local held = W.held or W.whole
    local stays = ns.On() and Stays() -- asked in any case: it notices routes that begin and end
    local on = held or ns.On() and (not map.locked or not Away() and stays) or false
    if on and not root:IsShown() then
        Fresh()
        speed.x, speed.factor, reach = nil, 1, map.reach
        seen.reach, seen.selX, seen.selY = reach, 0, 0
        pan.on = false
    end
    -- a map that was called for or is being moved never lies behind the bars
    root:SetFrameStrata(map.layer == "DIALOG" and "DIALOG" or map.layer == "LOW" and not held and map.locked and "LOW" or "HIGH")
    root:SetShown(on)
    wheelAnywhere:SetShown(held and map.wheel == "AUTO")
end
W.Apply = Apply

function W.Toggle()
    if Away() then
        called = true
        if not Stays() then override = true end
    else
        override = not Stays()
        if override == byItself then override = nil end
    end
    Apply()
end

-- The options about when it is there changed: what the toggle key said is over.
function W.Restart()
    override = nil
    fighting, called = InCombatLockdown() and true or false, false
    ns.RefreshAll()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("LOADING_SCREEN_ENABLED") -- a key let go behind it may never be reported
events:SetScript("OnEvent", function(_, event)
    if event == "LOADING_SCREEN_ENABLED" then
        W.held, W.whole = false, false
        return Apply()
    end
    fighting, called = event == "PLAYER_REGEN_DISABLED", false
    Apply()
end)

---------------------------------------------------------------------------
-- Moving, size and wheel
---------------------------------------------------------------------------

local mouse = CreateFrame("Frame", nil, window) -- over the map; locked it only hears the wheel, clicks go to the world
mouse:SetAllPoints(window)
mouse:SetFrameLevel(top:GetFrameLevel() + 1)
mouse:SetScript("OnMouseWheel", function(_, delta) W.Zoom(delta) end)

-- Shift makes the locked map take the mouse; else clicks go through it.
local function TakeMouse()
    if ns.db then mouse:EnableMouse(not ns.db.map.locked or W.dragging ~= nil or IsShiftKeyDown() and true or false) end
end
mouse:RegisterEvent("MODIFIER_STATE_CHANGED")
mouse:SetScript("OnEvent", TakeMouse)
mouse:SetScript("OnShow", TakeMouse)

local function Cursor()
    local x, y = GetCursorPosition()
    local uiScale = root:GetEffectiveScale()
    if nav.IsNum(x) and nav.IsNum(y) and uiScale > 0 then return x / uiScale, y / uiScale end
end

local dragged = {} -- the mouse, and the map's place when it was pressed

-- From the middle of the screen, as far as the map stays on it.
local function OnScreen(at, screen)
    local most = max(0, (screen - 2 * half) / 2)
    return floor(max(-most, min(most, at)) + 0.5)
end

local function EndDrag()
    if not W.dragging then return end
    if W.dragging == "pan" then
        pan.back = GetTime() + ns.db.map.panBack
    else
        ns.RereadPage()
    end
    W.dragging = nil
    mouse:SetScript("OnUpdate", nil)
    TakeMouse()
end

local function Drag()
    if not IsMouseButtonDown("LeftButton") then return EndDrag() end
    local x, y = Cursor()
    if not x then return end
    if W.dragging == "pan" then
        W.Pull(x - dragged.x, y - dragged.y)
        dragged.x, dragged.y = x, y
        return
    end
    local map = ns.db.map
    if map.dragAxis ~= "Y" then map.x = OnScreen(dragged.mapX + x - dragged.x, UIParent:GetWidth()) end
    if map.dragAxis ~= "X" then map.y = OnScreen(dragged.mapY + y - dragged.y, UIParent:GetHeight()) end
    Place()
end

mouse:SetScript("OnMouseDown", function(_, button)
    local map = ns.db.map
    local kind = button == "LeftButton" and (IsShiftKeyDown() and "pan" or not map.locked and "move") or nil
    local x, y = Cursor()
    if not kind or not x then return end
    W.dragging = kind
    dragged.x, dragged.y, dragged.mapX, dragged.mapY = x, y, map.x, map.y
    mouse:SetScript("OnUpdate", Drag) -- lint:ignore (only while the mouse button is down)
end)
mouse:SetScript("OnMouseUp", function(_, button)
    if button == "LeftButton" then
        EndDrag()
    elseif button == "RightButton" and IsShiftKeyDown() then
        W.ZoomHome()
    elseif button == "RightButton" and not ns.db.map.locked then
        ns.db.map.locked = true
        ns.RefreshAll()
        ns.RereadPage()
    end
end)
mouse:SetScript("OnHide", EndDrag)
W.mouse = mouse

local grip = CreateFrame("Button", nil, mouse) -- at the lower right; the middle of the map stays where it is
grip:SetSize(18, 18)
grip:SetFrameLevel(mouse:GetFrameLevel() + 1)
local gripRim, gripFace = grip:CreateTexture(nil, "ARTWORK", nil, 0), grip:CreateTexture(nil, "ARTWORK", nil, 1)
for size, texture in pairs({ [16] = gripRim, [12] = gripFace }) do
    texture:SetTexture(DISC)
    texture:SetSize(size, size)
    texture:SetPoint("CENTER")
end
gripRim:SetVertexColor(0.03, 0.03, 0.03, 0.9)
W.grip = grip

function W.PlaceGrip(edge, isRound)
    local at = isRound and edge * 0.7071 or edge
    grip:SetPoint("CENTER", mouse, "CENTER", at, -at)
end

local function FollowMouse()
    local cx, cy = Cursor()
    local x, y = root:GetCenter()
    if not (cx and nav.IsNum(x) and nav.IsNum(y)) then return end
    local dx, dy = cx - x, y - cy
    local edge = round and sqrt(dx * dx + dy * dy) or max(dx, dy)
    ns.db.map.size = ns.Clamp(floor(edge * 2 + 0.5), ns.SIZE_MIN, ns.SIZE_MAX, ns.DEFAULTS.map.size)
    Size()
end
grip:SetScript("OnMouseDown", function(self) self:SetScript("OnUpdate", FollowMouse) end) -- lint:ignore (only while the grip is pulled)
grip:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
grip:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)

local help = top:CreateFontString(nil, "OVERLAY")
help:SetFont(STANDARD_TEXT_FONT, 12, "")
help:SetShadowOffset(1, -1)
help:SetPoint("BOTTOM", top, "TOP", 0, 6)
W.help = help

local function Unlocked()
    local map = ns.db.map
    local open = not map.locked
    TakeMouse()
    mouse:EnableMouseWheel(open or map.wheel ~= "OFF")
    grip:SetShown(open)
    gripFace:SetVertexColor(nav.Accent())
    ns.SetFont(help, nav.Font(), 12, "")
    help:SetText(L["Drag to move, pull the corner to resize, mouse wheel to zoom, right-click when done"])
    help:SetShown(open)
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------

ns.RegisterRefresh(function()
    if not ns.db then return end
    if ns.On() then
        Place()
        Style()
        Unlocked()
    end
    Apply()
end)

ns.host.Theme.OnChange(function() ns.RefreshAll() end)

ns.OnLoaded(function()
    fighting = InCombatLockdown() and true or false
    local wasOn = ns.On()
    C_Timer.NewTicker(SELECT_EVERY, function()
        local on = ns.On()
        if on ~= wasOn then -- also: a route addon that was there later than we were, or is gone
            wasOn = on
            ns.RefreshAll()
        end
        if not on then return end
        local map = ns.db.map
        if map.auto == "ROUTE" or fighting and map.hideCombat == "AFOOT" then Apply() end -- a route, or getting on and off
    end)
    C_Timer.NewTicker(1, Trail.Note)
end)

function W.Info()
    local say, cost, keys = ns.Say, W.cost, ns.Keys.heard
    say(("overlay map: %s  shown %s  size %d %s  reach %.0f yd"):format(ns.On() and "on" or "off", tostring(window:IsShown()),
        ns.db.map.size, ns.db.map.shape, reach))
    say(("key: pressed %d (in combat %d)  released %d (in combat %d)  release missed %d  last held %.1f s"):format(
        keys.down, keys.downCombat, keys.up, keys.upCombat, keys.lost, keys.lasted))
    say(("cost: %d pictures  average %.3f ms  most %.3f ms  (since the last info)"):format(
        cost.pictures, cost.pictures > 0 and cost.sum / cost.pictures or 0, cost.most))
    cost.pictures, cost.sum, cost.most = 0, 0, 0
    say(("drawn last: %d tiles  %d cave pictures (OpenMap %s)  %d lines of %d pieces  %d marks  %d trail dots"):format(
        Ground.count, Cave.count, Cave.Available() and "yes" or "no", Way.drawn, Way.count, Marks.count, Trail.count))
    local x, y, continent = nav.PlayerPos()
    if not x then return say("no position from the game") end
    local column, row = G.TileAt(x, y)
    local list = ns.Tiles[continent]
    say(("here: continent %d  %.1f / %.1f  facing %s  tile %d_%d = %s  indoors %s"):format(continent, x, y,
        tostring(nav.PlayerFacing()), column, row, tostring(list and list[column * 64 + row]), tostring(seen.indoors)))
end
