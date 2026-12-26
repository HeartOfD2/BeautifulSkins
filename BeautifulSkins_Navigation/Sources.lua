-- Where targets come from: RestedXP's current step, the corpse, the quest the player tracks, and for the target list
-- everything registered here (SourcesAddons.lua adds other addons). Sources only read; Nav.lua decides which one leads.
local _, ns = ...
local L = ns.L

local Try, IsNum = ns.Try, ns.IsNum

local HEALER_APART = 50 -- yards from the corpse: RestedXP then means the spirit healer
local QUEST_REFRESH = 1

local Sources = {}
ns.Sources = Sources

---------------------------------------------------------------------------
-- RestedXP
---------------------------------------------------------------------------

-- A RestedXP waypoint element as goal: zone and x, y in percent, or a world point (instance, wy, wx: RestedXP counts the
-- axes the other way round). The world point is also the way out for a map the client cannot convert.
local function ElementGoal(e)
    local goal
    if IsNum(e.zone) and IsNum(e.x) and IsNum(e.y) then
        goal = ns.MakeGoal(e.zone, e.x / 100, e.y / 100)
    end
    if not goal and IsNum(e.instance) and IsNum(e.wx) and IsNum(e.wy) then
        goal = ns.WorldGoal(e.instance, e.wy, e.wx)
    end
    if not goal then return end -- may be readable again after a loading screen
    local step = type(e.step) == "table" and e.step or nil
    goal.name = ns.CleanName(e.title) or step and (ns.CleanName(step.arrowtext) or ns.CleanName(step.title)) or nil
    goal.radius = IsNum(e.radius) and e.radius > 0 and e.radius or nil
    goal.kind, goal.hold = "guide", true -- RestedXP decides when its step is done
    return goal
end

local guide = {} -- last goal and the element it was made from

local function SameElement(e)
    return guide.e == e and guide.zone == e.zone and guide.x == e.x and guide.y == e.y and guide.wx == e.wx and guide.wy == e.wy
end

local function FromElement(e)
    if SameElement(e) and guide.goal then return guide.goal end
    guide = { e = e, zone = e.zone, x = e.x, y = e.y, wx = e.wx, wy = e.wy, goal = ElementGoal(e) }
    return guide.goal
end

-- The place RestedXP's arrow wants. RestedXP leaves the element of a finished step on its arrow frame: such a one counts
-- only until the pending rebuild (updateMap) names the next, so that the route does not break off in between.
function Sources.Guide()
    local rxp = ns.Rxp()
    local frame = rxp and rxp.arrowFrame
    local e = type(frame) == "table" and frame.element
    if type(e) ~= "table" then return end
    local profile = ns.RxpProfile()
    if profile and profile.showEnabled == false then return end
    if rxp.hideArrow and not frame.wrongContinent then return end
    if type(rxp.activeWaypoints) == "table" and #rxp.activeWaypoints == 0 then return end
    local step = e.step
    if type(step) == "table" and step.active and not e.skip and not e.hidden then return FromElement(e) end
    if rxp.updateMap then return guide.goal end
end

-- A guide is loaded in RestedXP and RestedXP is not hidden, with or without a place to go right now.
function Sources.GuideRunning()
    local profile = ns.RxpProfile()
    if profile and profile.showEnabled == false then return false end
    local rxp = ns.Rxp()
    local current = rxp and rxp.currentGuide
    return type(current) == "table" and not current.empty
end

-- A step of RestedXP that wants its own place also for a ghost (#ignorecorpse, as its UpdateArrow reads it).
local function IgnoresCorpse(rxp)
    for _, e in ipairs(rxp and type(rxp.activeWaypoints) == "table" and rxp.activeWaypoints or {}) do
        local step = type(e) == "table" and e.step
        if type(step) == "table" and step.ignorecorpse then return true end
    end
    return false
end

-- Dead: the corpse, or where RestedXP's step sends a ghost (the spirit healer of a death skip). Second result: the kind.
function Sources.Corpse()
    local corpse = ns.CorpseGoal()
    local rxp = ns.Rxp()
    if IgnoresCorpse(rxp) then
        local goal = Sources.Guide()
        if goal then return goal, "guide" end
    end
    local e = rxp and type(rxp.arrowFrame) == "table" and rxp.arrowFrame.element
    if type(e) == "table" and not e.zone and IsNum(e.instance) and IsNum(e.wx) and IsNum(e.wy) then
        local healer = FromElement(e)
        if healer and not (corpse and ns.SamePlace(healer, corpse, HEALER_APART)) then return healer, "guide" end
    end
    return corpse, "corpse"
end

---------------------------------------------------------------------------
-- Quests
---------------------------------------------------------------------------

local function OnMap(questID, mapID)
    if not (IsNum(mapID) and mapID > 0 and C_QuestLog and C_QuestLog.GetQuestsOnMap) then return end
    for _, quest in ipairs(Try(C_QuestLog.GetQuestsOnMap, mapID) or {}) do
        if quest.questID == questID and IsNum(quest.x) and IsNum(quest.y) then return ns.MakeGoal(mapID, quest.x, quest.y) end
    end
end

-- The quest's own place first; the game's next waypoint may only be a portal on the way.
function Sources.QuestGoal(questID)
    if not (IsNum(questID) and C_QuestLog) then return end
    local goal = OnMap(questID, GetQuestUiMapID and Try(GetQuestUiMapID, questID)) or OnMap(questID, (ns.PlayerMapPos()))
    if not goal and C_QuestLog.GetNextWaypoint then
        local mapID, x, y = Try(C_QuestLog.GetNextWaypoint, questID)
        goal = ns.MakeGoal(mapID, x, y)
    end
    if not goal then return end
    goal.name = ns.CleanName(C_QuestLog.GetTitleForQuestID and Try(C_QuestLog.GetTitleForQuestID, questID)) or ns.MapName(goal.mapID)
    goal.questID, goal.kind, goal.hold = questID, "quest", true
    return goal
end

-- The quest the player tracks. The game forgets it as soon as a waypoint is tracked (also the next point of our own
-- route), so it is kept per character until the player tracks something else (Marker.lua tells) or it leaves the log.
local followed
local quest = { at = -QUEST_REFRESH }

function Sources.FollowQuest(questID)
    followed = IsNum(questID) and questID > 0 and questID or nil
    quest.at = -QUEST_REFRESH
    local guid = UnitGUID("player")
    if ns.db and ns.CanAccess(guid) and type(guid) == "string" then ns.db.quests[guid] = followed end
end

-- After login: the quest the game tracks, else the one of the last session (a waypoint had taken its place).
function Sources.RestoreQuest(tracked)
    if not (IsNum(tracked) and tracked > 0) then
        local guid = UnitGUID("player")
        tracked = ns.CanAccess(guid) and type(guid) == "string" and ns.db.quests[guid] or nil
    end
    if tracked then Sources.FollowQuest(tracked) end
end

local log = CreateFrame("Frame")
log:RegisterEvent("QUEST_REMOVED") -- handed in or abandoned
log:SetScript("OnEvent", function(_, _, questID)
    if followed and questID == followed then Sources.FollowQuest(nil) end
end)

function Sources.Quest()
    if not followed or ns.db.nav.followQuest == false or Sources.GuideRunning() then return end
    local now = GetTime()
    if now - quest.at >= QUEST_REFRESH then
        local goal = Sources.QuestGoal(followed)
        quest.at = now
        if not (goal and quest.goal and quest.goal.key == goal.key and quest.goal.questID == followed) then quest.goal = goal end
    end
    return quest.goal
end

---------------------------------------------------------------------------
-- The target list
---------------------------------------------------------------------------

local MAX_PER_SOURCE = 5 -- the list has no scroll bar

local registered = {}

-- source: { key, title, list = function() -> goals (nearest or most important first) }
function Sources.Register(source)
    registered[#registered + 1] = source
end

-- { { key, title, goals = { ... } }, ... }: only sources that have targets right now.
function Sources.Collect()
    local groups = {}
    for _, source in ipairs(registered) do
        local ok, goals = pcall(source.list)
        if not ok then
            geterrorhandler()(goals)
        elseif type(goals) == "table" and goals[1] then
            while #goals > MAX_PER_SOURCE do goals[#goals] = nil end
            for _, goal in ipairs(goals) do goal.source = source.key end
            groups[#groups + 1] = { key = source.key, title = source.title, goals = goals }
        end
    end
    return groups
end

-- Nearest first; targets on another continent last, in their order.
function Sources.ByDistance(goals)
    local far = {}
    for i, goal in ipairs(goals) do far[goal] = ns.DistanceTo(goal.cont, goal.x, goal.y) or 1e6 + i end
    table.sort(goals, function(a, b) return far[a] < far[b] end)
    return goals
end

-- Every place of RestedXP's current steps.
Sources.Register({ key = "RXP", title = "RestedXP", list = function()
    local rxp = ns.Rxp()
    local goals, seen = {}, {}
    for _, e in ipairs(rxp and type(rxp.activeWaypoints) == "table" and rxp.activeWaypoints or {}) do
        local step = type(e) == "table" and e.step
        if type(step) == "table" and step.active and e.arrow ~= false and not e.skip and not e.hidden then
            local goal = ElementGoal(e)
            if goal and not seen[goal.key] then
                seen[goal.key] = true
                goals[#goals + 1] = goal
            end
        end
    end
    return goals
end })

Sources.Register({ key = "QUESTS", title = L["Tracked quests"], list = function()
    local goals = {}
    if not (C_QuestLog and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetQuestIDForQuestWatchIndex) then return goals end
    for i = 1, Try(C_QuestLog.GetNumQuestWatches) or 0 do
        local goal = Sources.QuestGoal(Try(C_QuestLog.GetQuestIDForQuestWatchIndex, i))
        if goal then goals[#goals + 1] = goal end
    end
    return Sources.ByDistance(goals)
end })
