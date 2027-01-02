-- /bnav debug: the target, who plans the way, what the arrow shows and what we changed in other addons.
local _, ns = ...

local Try, IsNum = ns.Try, ns.IsNum

local function S(v)
    if not ns.CanAccess(v) then return "secret" end
    return tostring(v)
end

local function Num(v, decimals)
    if not IsNum(v) then return "-" end
    return (("%%.%df"):format(decimals or 1)):format(v)
end

local function Place(p)
    if not p then return "none" end
    if p.mapID then return ("map %s %s / %s"):format(S(p.mapID), Num(p.mx * 100, 2), Num(p.my * 100, 2)) end
    return ("continent %s %s / %s"):format(S(p.cont), Num(p.x), Num(p.y))
end

local function EngineLine(engine, leads)
    if not engine.Available() then return ("%s: not there"):format(engine.title) end
    local state = engine.State()
    return ("%s%s: %s"):format(engine.title, leads and " (leads)" or "", state
        and ("%s to %s '%s'%s"):format(S(state.owner), Place(state.goal), S(state.goal and state.goal.name), state.pending and ", planning" or "")
        or ("idle, our last one %s"):format(S(engine.Ended())))
end

local function HeldLine(addon, notes)
    local list = {}
    for key, note in pairs(notes) do list[#list + 1] = ("%s=%s (yours %s)"):format(key, S(note.set), S(note.was)) end
    table.sort(list)
    return ("held %s: %s"):format(addon, #list > 0 and table.concat(list, "  ") or "-")
end

function ns.NavDebug()
    local say = ns.Say
    if not ns.db then return end
    local engine, configured = ns.Engines.Current()
    say(("router: chosen %s, leads %s"):format(S(configured), engine.key))
    for _, key in ipairs(ns.Engines.ORDER) do say(EngineLine(ns.Engines[key], ns.Engines[key] == engine)) end

    local goal, kind = ns.Nav.Current()
    say(("target: %s %s '%s'  radius %s"):format(S(kind), Place(goal), S(goal and goal.name), S(goal and goal.radius)))
    local t = ns.Target()
    if t then
        local yards, shown, why = ns.ArrowDistances(t)
        say(("aims by %s at %s, continent %s  shows %s yd  target %s"):format(t.source, Num(t.x) .. " / " .. Num(t.y), S(t.cont),
            IsNum(shown) and math.floor(shown) or "-", yards and Num(yards, 0) .. " yd" or S(why))) -- down, as the arrow does
    end
    local vehicle = ns.Transport()
    say(("time left %s  transport %s"):format(S(ns.FormatTime(ns.ETA().seconds)),
        vehicle and ("%s to %s, wait %s s"):format(S(vehicle.mode), S(vehicle.to), Num(vehicle.wait, 0)) or "-"))

    local own, now = ns.Marker.State()
    local tracked = C_SuperTrack and C_SuperTrack.IsSuperTrackingUserWaypoint and Try(C_SuperTrack.IsSuperTrackingUserWaypoint)
    say(("game's waypoint: %s  ours %s  SPF's bend %s  tracked %s"):format(Place(now), Place(own), S(ns.SPF.Bend() ~= nil), S(tracked)))
    local tinted, minimapMark, openMap = ns.SPFSkin.MarkState()
    say(("marks in the accent: %s  minimap mark %s  OpenMap hooked %s"):format(tinted and "on" or "off",
        minimapMark and "shown" or "hidden", S(openMap)))
    for addon, notes in pairs(ns.db.held) do say(HeldLine(addon, notes)) end

    local px, py, inst = ns.PlayerPos()
    say(("player: continent %s  %s / %s  facing %s"):format(S(inst), Num(px), Num(py), Num(ns.PlayerFacing(), 2)))
    local current, style, dist, eta, name = ns.Arrow.State()
    local frame = ns.Arrow.frame
    say(("arrow: shown %s  state %s%s  style %s  angle %s  '%s' '%s' '%s'  scale %.2f  point %s"):format(
        S(frame:IsShown()), current.kind, current.mode and "/" .. current.mode or "", style,
        current.angle and Num(math.deg(current.angle), 0) or "-", S(dist), S(eta), S(name), frame:GetScale(),
        table.concat(ns.db.nav.point, ",")))
    local invisible, rxpFrame, profile, disabled, kept = ns.GuideArrow.State()
    say(("RestedXP's arrow: hide wanted %s  invisible %s  frame shown %s  profile '%s'  disableArrow %s  kept {%s}"):format(
        S(ns.db.nav.hideRxpArrow), S(invisible), S(rxpFrame and rxpFrame:IsShown()), S(profile), S(disabled), kept))
    if ns.Journal.Installed() then
        local spot, source = ns.Journal.Read()
        local frame = ns.Journal.Arrow()
        say(("Dungeon Journal: we follow %s  source %s  spot %s '%s'  given away %s  its arrow: shown %s  invisible %s  fdjHidden %s"):format(
            S(ns.db.nav.journal ~= false), S(source), Place(spot), S(spot and spot.name), S(ns.Journal.Released()),
            S(frame and frame:IsShown()), S(ns.JournalArrow.State()), S(frame and frame.fdjHidden)))
    end
end
