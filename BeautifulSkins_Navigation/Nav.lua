-- Which target leads, who plans the way there, and where the arrow aims. Five times a second:
--   1. target: the way back to the body > the player's choice > the route of the Dungeon Journal (Journal.lua) >
--      RestedXP's step > the tracked quest
--   2. it is handed to the leading route addon (Engines.lua) once, and again when it moves
--   3. the arrow aims at that addon's next point, but only while the addon really goes to our target; otherwise (it still
--      plans, found no way, may not plan in combat) straight at the target. So the arrow never shows a foreign way.
-- A choice is what the player picked: in the target list, as a pin on the map, a GearQuest hunt, or a journey started in
-- a route addon itself ("foreign": it stays that addon's). It leads until it is reached, cleared or switched away.
local _, ns = ...
local L = ns.L

local Try = ns.Try

local TICK = 0.2
local MOVED = 2 -- yards a target may move before it is handed over again (RestedXP corrects its points a little)
local SAME_WAY = 30 -- yards between our target and the engine's destination: still the same way
local LAST_LEG = 3 -- yards: the engine's next point is its destination
local RETRY = 1 -- seconds between two hand-overs
local GONE = 0.5 -- seconds without a target before the route is taken back (RestedXP changes steps in two moves)
local START = 3 -- the same after login, until guides and quests are there
local BACK_TO_LIFE = 2 -- seconds after a resurrection until the route addons are back from their corpse run

local Nav = {}
ns.Nav = Nav

local choice -- the player's target
local other -- the choice the last switch left, to switch back to
local leftRoute -- the last switch left the journal's route, not a target of the player's
local dismissed -- the foreign journey the player switched away from: not a choice again while it still runs
local cleared -- a guide or quest target whose journey the player ended in the route addon
local handed -- { engine, goal, transports } what the leading engine got from us
local current, currentKind
local aim, eta, vehicle -- what the arrow shows
local lead -- the engine of the last tick
local taken = {} -- [engine key] = the journey taken over from the engine that does not lead
local lastTry, goneSince, deadUntil = -RETRY, nil, 0
local restored = false

local ArrowOn = ns.NavigationOn

---------------------------------------------------------------------------
-- The choice, kept per character
---------------------------------------------------------------------------

local KEEP = { "mapID", "mx", "my", "cont", "x", "y", "name", "kind", "questID", "radius", "source" }

local function Remember()
    local guid = UnitGUID("player")
    if not ns.CanAccess(guid) or type(guid) ~= "string" then return end
    local kept
    if choice and choice.kind ~= "foreign" then -- a foreign one is its addon's to keep
        kept = {}
        for _, key in ipairs(KEEP) do kept[key] = choice[key] end
    end
    ns.db.choices[guid] = kept
end

local function Restore()
    restored = true
    local guid = UnitGUID("player")
    local kept = ns.CanAccess(guid) and type(guid) == "string" and ns.db.choices[guid]
    if type(kept) ~= "table" or choice then return end
    local goal = kept.mapID and ns.MakeGoal(kept.mapID, kept.mx, kept.my, kept.name) or ns.WorldGoal(kept.cont, kept.x, kept.y, kept.name)
    if goal then
        goal.kind, goal.questID, goal.radius, goal.source = kept.kind, kept.questID, kept.radius, kept.source
        choice = goal
    end
end

-- Our own copy: a choice ends at arrival, also when the same place is a guide's or quest's elsewhere.
local function AsChoice(goal, kind)
    local copy = {}
    for key, value in pairs(goal) do copy[key] = value end
    copy.kind, copy.hold = kind, nil
    return copy
end

local function SetChoice(goal)
    choice, cleared = goal, nil
    Remember()
end

function Nav.Choice()
    return choice
end

-- The target the last switch left, for the way back.
function Nav.Last()
    return other
end

function Nav.Current()
    return current, currentKind
end

---------------------------------------------------------------------------
-- What the route addons tell
---------------------------------------------------------------------------

local function Others(engine)
    local list = {}
    for _, key in ipairs(ns.Engines.ORDER) do
        local e = ns.Engines[key]
        if e ~= engine and e.Available() then list[#list + 1] = e end
    end
    return list
end

-- A journey started in the leading engine leads; when it is gone there, the choice is over.
local function FollowForeign(state)
    if state and state.owner == "other" then
        local goal = state.goal
        if not goal then return end -- still planning: whereto is not known yet
        if dismissed and ns.SamePlace(dismissed, goal, MOVED) then return end
        if choice and choice.kind == "foreign" and ns.SamePlace(choice, goal, MOVED) then return end
        local foreign = AsChoice(goal, "foreign")
        foreign.name = goal.name or ns.MapName(goal.mapID)
        other, dismissed, handed = nil, nil, nil
        SetChoice(foreign)
        return
    end
    dismissed = nil
    if choice and choice.kind == "foreign" then SetChoice(nil) end
end

-- Our own journey is gone from the leading engine: reached, or the player ended it there.
local function NoticeEnd(engine, state)
    if not handed or state and state.owner == "us" then return end
    if state and state.pending then return end
    local reason = engine.Ended()
    local goal = handed.goal
    handed = nil
    if reason ~= "arrived" and reason ~= "cleared" then return end -- replaced, or unknown: handed over again
    if choice and choice.kind ~= "foreign" and ns.SamePlace(choice, goal, MOVED) then
        SetChoice(nil)
        other = nil
    elseif reason == "cleared" then
        cleared = goal
    end
end

-- A journey started in an engine that does not lead moves over to the one that does.
local function Collect(engine)
    for _, e in ipairs(Others(engine)) do
        local state = e.State()
        local goal = state and state.goal
        if state and state.owner == "us" and not state.pending then
            e.Withdraw()
        elseif state and state.owner == "other" and goal then
            local before = taken[e.key]
            if not (before and ns.SamePlace(before, goal, MOVED)) then
                taken[e.key] = goal
                other = nil
                local own = AsChoice(goal, "list")
                own.name = goal.name or ns.MapName(goal.mapID)
                SetChoice(own)
            end
            if not InCombatLockdown() then e.TakeOver() end
        elseif not state then
            taken[e.key] = nil
        end
    end
end

---------------------------------------------------------------------------
-- Handing over
---------------------------------------------------------------------------

local function Decide()
    if ns.IsDead() then
        local goal, kind = ns.Sources.Corpse()
        if goal then return goal, kind end
    end
    if choice then return choice, "choice" end
    local step = ns.Journal.Leads()
    if step then return step, "journal" end
    local guide = ns.Sources.Guide()
    if guide then return guide, "guide" end
    local quest = ns.Sources.Quest()
    if quest then return quest, "quest" end
end

local function HandOver(engine, goal, kind, state)
    local transports = ns.db.nav.transports
    local same = handed and handed.engine == engine and ns.SamePlace(handed.goal, goal, MOVED)
    -- the same place again when it ends otherwise (a guide's target the player also chose) or teleports were switched
    if same and not handed.goal.hold == not goal.hold and handed.transports == transports then return end
    if kind == "choice" and goal.kind == "foreign" then return end -- it is there already
    if cleared then
        if kind ~= "choice" and ns.SamePlace(cleared, goal, MOVED) then return end
        cleared = nil
    end
    if state and state.pending and state.owner == "other" then return end -- a journey of the player's is being planned
    local now = GetTime()
    if now - lastTry < RETRY and (same or not (handed and handed.engine == engine)) then return end
    lastTry = now
    if engine.Submit(goal) then handed = { engine = engine, goal = goal, transports = transports } end
end

-- A choice the engine did not take (no way for it, or combat) has nobody else who notices the arrival.
local function EndUnhanded()
    if currentKind ~= "choice" or choice.kind == "foreign" or handed and ns.SamePlace(handed.goal, choice, MOVED) then return end
    if not ns.Engines.Reached(choice) then return end
    SetChoice(nil)
    other = nil
    current, currentKind = Decide()
end

local function TakeBack(engine, state)
    local now = GetTime()
    goneSince = goneSince or now
    if now - goneSince < GONE or now - (ns.loginTime or 0) < START then return end
    handed = nil
    if state and state.owner == "us" then engine.Withdraw() end
end

---------------------------------------------------------------------------
-- Where the arrow aims
---------------------------------------------------------------------------

local function Aim(engine, state, goal)
    local point
    local there = state and state.goal
    if there and ns.SamePlace(there, goal, SAME_WAY) then point = engine.Read() end
    if not point then
        aim = { source = "DIRECT", cont = goal.cont, x = goal.x, y = goal.y, goal = goal }
        eta, vehicle = nil, nil
        return
    end
    if ns.SamePlace(point, there, LAST_LEG) then point = { cont = goal.cont, x = goal.x, y = goal.y, yards = point.yards, bend = point.bend } end
    aim = { source = engine.key, cont = point.cont, x = point.x, y = point.y, yards = point.yards, bend = point.bend, goal = goal }
    eta, vehicle = engine.Route()
end

local function Mark(engine, goal, kind)
    if engine.key == "SPF" or ns.db.nav.worldMarker == false or not goal or kind == "quest" then
        ns.Marker.Drop() -- a tracked quest has the game's own marker
        return
    end
    ns.Marker.Set(aim and aim.bend or goal)
end

---------------------------------------------------------------------------
-- The tick
---------------------------------------------------------------------------

local function Tick()
    if not ns.loggedIn or not ArrowOn() then return end
    if not restored then Restore() end
    local engine = ns.Engines.Current()
    if lead and lead ~= engine then
        lead.Withdraw()
        if choice and choice.kind == "foreign" then taken[lead.key] = nil end
        handed, cleared = nil, nil
    end
    lead = engine
    local now = GetTime()
    local dead = ns.IsDead()
    if dead then deadUntil = now + BACK_TO_LIFE end
    local state = engine.State()
    local alive = now >= deadUntil
    if alive then -- a corpse run replaces what the engines show, and nothing of that is a wish of the player
        FollowForeign(state)
        NoticeEnd(engine, state)
        Collect(engine)
    end
    current, currentKind = Decide()
    if not current then
        aim, eta, vehicle = nil, nil, nil
        TakeBack(engine, state)
    else
        goneSince = nil
        if alive and not engine.Waiting() then
            HandOver(engine, current, currentKind, state)
            EndUnhanded()
            state = engine.State()
        end
        if current then Aim(engine, state, current) else aim, eta, vehicle = nil, nil, nil end
    end
    Mark(engine, current, currentKind)
end

local reported = false
local function SafeTick()
    local ok, err = pcall(Tick)
    ns.JournalArrow.Sync(ns.GuideArrow.Cover(ok and aim ~= nil and ns.Arrow.State().kind ~= "ERROR"))
    if ok or reported then return end
    reported = true -- one report, not five a second
    geterrorhandler()(err)
end

-- What the arrow shows: { source = "SPF" | "PATHLAB" | "DIRECT", cont, x, y, goal, yards = way left if the engine counts
-- it }; seconds left; and the boat or portal at hand { mode, to, wait }.
function ns.Target() return aim end
function ns.ETA() return { seconds = eta } end
function ns.Transport() return vehicle end

---------------------------------------------------------------------------
-- What the player does
---------------------------------------------------------------------------

local function Changed()
    lastTry = -RETRY
    SafeTick()
    if ns.Arrow then ns.RefreshAll() end
end

local function Kept(goal)
    return AsChoice(goal, goal.kind == "foreign" and "list" or goal.kind)
end

-- A target of the player's: leads at once. keep: one of theirs that stays at hand meanwhile (Nav.Last).
function Nav.Choose(goal, keep)
    if not (goal and ArrowOn()) then return end
    local foreign = choice and choice.kind == "foreign" and choice
    if foreign then dismissed = foreign end -- its journey still runs until ours replaces it
    other = keep and Kept(keep) or nil
    SetChoice(AsChoice(goal, goal.kind == "pin" and "pin" or "list"))
    Changed()
end

local function EndChoice()
    if choice and choice.kind == "foreign" then dismissed = choice end
    SetChoice(nil)
    Changed()
end

-- The journal's route, while it is not given away: it leads when there is no choice.
local function RouteRuns()
    local step = ns.Journal.Step()
    return step ~= nil and not ns.Journal.Released(), step
end

-- The player gives the lead back to guide and quest: their target and the journal's route both step back. The target
-- stays at hand (Nav.Last), or the one to keep.
function Nav.Release(keep)
    local left = choice
    local route = RouteRuns()
    if route then ns.Journal.SetReleased(true) end
    if left then
        leftRoute = false
        EndChoice()
        other = Kept(keep or left)
    elseif route then
        leftRoute = true
        if keep then other = Kept(keep) end
        Changed()
    end
end

-- The journal's route leads again: asked for in the list or with the switch, or newly started. A choice steps back and
-- stays at hand, as in Nav.Release.
function Nav.FollowJournal(keep)
    if not ArrowOn() then return end
    ns.Journal.SetReleased(false)
    local left = choice
    cleared, handed = nil, nil
    if left then
        leftRoute = false
        EndChoice()
        other = Kept(keep or left)
    else
        if keep then other = Kept(keep) end
        Changed()
    end
end

-- A source takes its own target back; any other stays.
function Nav.Drop(source)
    if other and other.source == source then other = nil end
    if choice and choice.source == source then EndChoice() end
end

function Nav.PinRemoved()
    if choice and choice.kind == "pin" then EndChoice() end
end

-- Whether the switch goes back to a given away route rather than to a target left.
local function BackToRoute(step)
    return step ~= nil and ns.Journal.Released() and currentKind ~= "journal" and (leftRoute or not other)
end

-- Guide's (or quest's) target <-> the player's own one: a target of theirs, or the journal's route (which runs below
-- such a target). guideOnly always goes to the guide's, and plans the way there again: the way out when the player ended
-- that journey in the route addon.
function Nav.Switch(guideOnly)
    if not ArrowOn() then
        ns.Say(L["The navigation is off. Switch it on under Navigation > Targets & route or with /bnav setup."])
        return
    end
    local route, step = RouteRuns()
    if choice and route and not guideOnly then -- back to the route underneath
        local left = choice
        leftRoute = false
        EndChoice()
        other = Kept(left)
    elseif choice or route then
        Nav.Release()
    elseif not guideOnly and BackToRoute(step) then
        Nav.FollowJournal()
    elseif other and not guideOnly then
        local back = other
        Nav.Choose(back)
    else
        cleared, handed = nil, nil
        Changed()
        if not current then ns.Say(L["There is no target right now."]) end
    end
end

-- Tooltip lines for every button that switches.
function Nav.AddTooltip(tooltip)
    tooltip:AddLine(L["Switch target"], 1, 0.82, 0.45)
    local function Named(text, goal) return text .. (goal and goal.name and ": " .. goal.name or "") end
    local function ShiftLine() tooltip:AddLine(L["Shift-click: the guide's target"], 0.7, 0.7, 0.7, true) end
    local route, step = RouteRuns()
    if choice and route then
        tooltip:AddLine(Named(L["Click: the Dungeon Journal route"], step), 1, 1, 1, true)
        ShiftLine()
    elseif choice or route then
        tooltip:AddLine(Named(L["Click: the guide's target"], ns.Sources.Guide() or ns.Sources.Quest()), 1, 1, 1, true)
    elseif BackToRoute(step) then
        tooltip:AddLine(Named(L["Click: back to the Dungeon Journal route"], step), 1, 1, 1, true)
        ShiftLine()
    elseif other then
        tooltip:AddLine(Named(L["Click: back to your target"], other), 1, 1, 1, true)
        ShiftLine()
    else
        tooltip:AddLine(Named(L["Click: plan the way again"], current), 1, 1, 1, true)
    end
    tooltip:AddLine(L["Right-click: target list"], 0.7, 0.7, 0.7, true)
end

---------------------------------------------------------------------------
-- Options
---------------------------------------------------------------------------

local function ApplyHolds()
    local on = ArrowOn()
    local engine = ns.Engines.Current()
    for _, key in ipairs({ "SPF", "PATHLAB" }) do
        ns.Held.Apply(key, ns.Engines[key].Holds(on, engine.key == key))
    end
    ns.SPF.HideArrow(on or ns.OtherArrows.Hidden("SPF"))
    ns.OtherArrows.Sync()
    ns.WaypointUI.Sync()
end

-- After a change of an option that decides about targets and routes.
function Nav.OnOptionChanged()
    if not ns.db then return end
    ApplyHolds()
    ns.GuideArrow.OnOptionChanged()
    ns.JournalArrow.Sync() -- given back at once
    if ArrowOn() then
        Changed()
    else
        for _, key in ipairs(ns.Engines.ORDER) do
            local engine = ns.Engines[key]
            local state = engine.Available() and engine.State()
            if state and state.owner == "us" then engine.Withdraw() end
        end
        ns.Marker.Drop()
        lead, handed, current, currentKind, aim, eta, vehicle = nil, nil, nil, nil, nil, nil, nil
    end
    ns.RefreshAll()
end

-- "Reset to defaults"
function Nav.Reset()
    other, dismissed, cleared, leftRoute = nil, nil, nil, nil
    ns.Journal.SetReleased(false)
    SetChoice(nil)
    Nav.OnOptionChanged()
end

---------------------------------------------------------------------------
-- Buttons and keys
---------------------------------------------------------------------------

local TRACKER_NAME = "ShortestPathForeverObjectiveTracker" -- SPF's Journey section
local ICON = "Interface\\Buttons\\UI-RefreshButton"
local trackerButton
local trackerHover = false

-- Accent coloured like the guide window's cog: the desaturated icon tinted, the same texture added on top for full
-- brightness; lighter towards white under the mouse.
local function PaintTrackerButton()
    local r, g, b = ns.Accent()
    local k = trackerHover and 0.35 or 0
    r, g, b = r + (1 - r) * k, g + (1 - g) * k, b + (1 - b) * k
    trackerButton.icon:SetVertexColor(r, g, b, 1)
    trackerButton.glow:SetVertexColor(r, g, b, trackerHover and 0.6 or 0.4)
end

local function MakeTrackerButton(header)
    local b = CreateFrame("Button", nil, header)
    b:SetSize(16, 16)
    b:SetFrameLevel(header:GetFrameLevel() + 2)
    local anchor = header.MinimizeButton
    if type(anchor) == "table" and anchor.GetObjectType then
        b:SetPoint("RIGHT", anchor, "LEFT", -4, 0)
    else
        b:SetPoint("RIGHT", header, "RIGHT", -24, 0)
    end
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexture(ICON)
    b.icon:SetDesaturated(true)
    b.glow = b:CreateTexture(nil, "OVERLAY")
    b.glow:SetAllPoints(b.icon)
    b.glow:SetTexture(ICON)
    b.glow:SetBlendMode("ADD")
    b.glow:SetDesaturated(true)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, button)
        if button == "RightButton" then ns.TargetList.Open(self) else Nav.Switch(IsShiftKeyDown()) end
    end)
    b:SetScript("OnEnter", function(self)
        trackerHover = true
        PaintTrackerButton()
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        Nav.AddTooltip(GameTooltip)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        trackerHover = false
        PaintTrackerButton()
        if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
    end)
    return b
end

local function RefreshTrackerButton()
    if not trackerButton then
        local module = _G[TRACKER_NAME]
        local header = type(module) == "table" and module.Header
        if type(header) ~= "table" or type(header.GetFrameLevel) ~= "function" then return end
        trackerButton = MakeTrackerButton(header)
    end
    PaintTrackerButton()
    trackerButton:SetShown(ArrowOn() and ns.SPF.Available())
end

-- Key bindings (Bindings.xml) need real globals; the names are those of before, so that keys the player bound still work.
BINDING_HEADER_BRXP = "BeautifulSkins"
BINDING_NAME_BRXP_SWITCH_TARGET = L["Switch target (guide / your own)"]
BINDING_NAME_BRXP_GUIDE_TARGET = L["Set the guide's target again"]
BINDING_NAME_BRXP_TARGET_LIST = L["Open the target list"]

function BeautifulRestedXP_SwitchTarget()
    Nav.Switch(false)
end

function BeautifulRestedXP_GuideTarget()
    Nav.Switch(true)
end

function BeautifulRestedXP_TargetList()
    ns.TargetList.Open()
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------

ns.OnLoaded(function()
    ApplyHolds() -- before the others start their work at login
    C_Timer.NewTicker(TICK, SafeTick)
end)

local questRead = false
ns.RegisterRefresh(function()
    if not ns.db then return end
    if ns.loggedIn and not questRead then
        questRead = true
        ns.Sources.RestoreQuest(C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and Try(C_SuperTrack.GetSuperTrackedQuestID))
    end
    ApplyHolds()
    RefreshTrackerButton()
end)
