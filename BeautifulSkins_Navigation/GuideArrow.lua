-- RestedXP's own arrow: made invisible, its frame stays shown. RestedXP's "Hide waypoint arrow" (profile.disableArrow)
-- hides the frame, and in a #loop step UpdateGotoSteps reads a hidden frame as "the round is over": every tick it takes the
-- reached waypoints back, so the target jumps between two of them. So disableArrow stays off while our option is on. Our
-- option is account-wide, disableArrow lives in RestedXP's settings profile (usually one per character), so
-- rxpArrowBackup[profileKey] holds, per RestedXP profile, true when the user had switched it on themselves; it goes back when
-- our option is switched off. It does not when the whole navigation goes off (or is reset): then ours is gone too, and
-- nobody would have an arrow; who wants none switches RestedXP's off in our list (OtherArrows.lua). false is what up to
-- 0.2.1 stood for "we switched it on": such a profile gets it switched off again.
-- It is invisible only while ours has a target (Cover): when RestedXP names a place we cannot follow, its arrow is better
-- than none. One the player had switched off in RestedXP never comes up.
local _, ns = ...

local GuideArrow = {}
ns.GuideArrow = GuideArrow

local GIVE_BACK = 1 -- seconds without a target of ours until RestedXP's arrow comes back (steps change in two moves)
local START = 3 -- the same after login, until the guide is there

-- Without our arrow RestedXP's stays, or there would be none; unless the player does not want it (OtherArrows.lua).
local function Hide()
    if ns.NavigationOn() then return ns.db.nav.hideRxpArrow ~= false end
    return ns.OtherArrows.Hidden("RXP")
end

local synced = false
local invisible = false
local mouseHooked = false
local bareSince -- since when our arrow has no target
local covered = true -- ours has one, or had until a moment ago
local watched = false
local ticked = false -- the player has just ticked RestedXP's option (Watch)

-- Hides or shows the arrow's drawing and takes or gives back its mouse, without touching the frame's own Show state.
local function SetInvisible(rxp, on)
    local frame = rxp and rxp.arrowFrame
    if type(frame) ~= "table" or type(frame.EnableMouse) ~= "function" then return end
    invisible = on
    if on and not mouseHooked then
        mouseHooked = true
        -- ShortestPathForever hands the frame its mouse back when a journey ends; an invisible frame must not catch clicks
        hooksecurefunc(frame, "EnableMouse", function(self, enable)
            if invisible and enable then self:EnableMouse(false) end
        end)
    end
    GuideArrow.ApplyAlpha()
    frame:EnableMouse(not on)
end

-- Also after a change of its colours: the client keeps a texture's alpha and that of its colour in one place.
function GuideArrow.ApplyAlpha()
    local rxp = ns.Rxp()
    local frame = rxp and rxp.arrowFrame
    if type(frame) ~= "table" then return end
    local alpha = invisible and 0 or 1
    if type(frame.texture) == "table" then frame.texture:SetAlpha(alpha) end
    if type(frame.text) == "table" then frame.text:SetAlpha(alpha) end
    ns.GuideArrowSkin.SetShown(not invisible)
end

-- RXP's stored settings profiles (AceDB "RXPSettings"), or nothing.
local function StoredProfiles()
    local sv = _G.RXPSettings
    if type(sv) == "table" and type(sv.profiles) == "table" then return sv.profiles end
end

-- Name of RXP's active settings profile; falls back to looking the table up among the stored profiles.
local function ProfileKey(profile, rxp)
    local get = type(rxp.settings) == "table" and rxp.settings.GetSettingsDB
    if type(get) == "function" then
        local ok, key = pcall(get)
        if ok and type(key) == "string" then return key end
    end
    for key, stored in pairs(StoredProfiles() or {}) do
        if stored == profile then return key end
    end
    return "?"
end

-- The remembered values by RXP profile. Up to 0.10.0 one value was kept for the whole account; nobody knows which
-- profile it came from, so it is only taken over by the active profile while that one still carries our mark.
local function Backups(profile, key)
    local backups = ns.db.rxpArrowBackup
    if type(backups) ~= "table" then
        local old = backups
        backups = {}
        ns.db.rxpArrowBackup = backups
        if old ~= nil and profile and profile.disableArrow == true then backups[key] = old == true end
    end
    return backups
end

-- Asks RXP to place its arrow again on its next tick: only that shows the frame after disableArrow went off.
local function RefreshRxp(rxp)
    if type(rxp.UpdateMap) == "function" then pcall(rxp.UpdateMap) end
end

-- Puts every remembered value back into its RXP profile and forgets them. show: RXP's arrow is to be seen instead.
local function ReleaseAll(profile, rxp, show)
    local active = profile and ProfileKey(profile, rxp)
    local backups = Backups(profile, active)
    local stored = StoredProfiles()
    for key, value in pairs(backups) do
        local target = key == active and profile or stored and stored[key]
        if type(target) == "table" then target.disableArrow = value and not show end
        backups[key] = nil
    end
    if profile then RefreshRxp(rxp) end
end

-- Keeps disableArrow off for our hiding: ends our own marks of up to 0.2.1 in every profile and, in the active one, sets
-- aside what the user switched on themselves. The user's value in another profile waits until that profile is active.
local function FreeProfiles(profile, rxp, key, backups)
    local stored = StoredProfiles()
    local changed = false
    for name, value in pairs(backups) do
        if value == false then
            local target = name == key and profile or stored and stored[name]
            if type(target) == "table" and target.disableArrow == true then
                target.disableArrow = false
                changed = changed or target == profile
            end
            backups[name] = nil
        end
    end
    ticked = false
    if profile.disableArrow == true then
        backups[key] = true
        profile.disableArrow = false
        changed = true
    end
    if changed then RefreshRxp(rxp) end
end

-- RXP draws its arrow anew right after its option "Hide waypoint arrow" changed. While we hold that option off, its box is
-- empty although a true is remembered: ticked and taken out again means that the player wants the arrow.
local function Watch(rxp)
    if watched or type(rxp.UpdateArrowData) ~= "function" then return end
    watched = true
    hooksecurefunc(rxp, "UpdateArrowData", function()
        local profile = ns.RxpProfile()
        if not (profile and ns.db and Hide()) then return end
        if profile.disableArrow == true then
            ticked = true
        elseif ticked then
            ticked = false
            Backups(profile, ProfileKey(profile, rxp))[ProfileKey(profile, rxp)] = nil
        end
    end)
end

-- Brings RXP's arrow in line with our options. Returns false while RXP's profile is not ready yet.
function GuideArrow.Sync()
    local profile, rxp = ns.RxpProfile()
    if not (profile and ns.db) then return false end
    local key = ProfileKey(profile, rxp)
    local backups = Backups(profile, key)
    local hide = Hide()
    Watch(rxp)
    if hide then
        FreeProfiles(profile, rxp, key, backups)
    elseif next(backups) ~= nil then
        ReleaseAll(profile, rxp, not ns.NavigationOn())
    end
    SetInvisible(rxp, hide and (covered or backups[key] == true or not ns.NavigationOn()))
    synced = true
    return true
end

function GuideArrow.Available()
    local profile, rxp = ns.RxpProfile()
    return profile ~= nil and type(rxp.arrowFrame) == "table"
end

-- RestedXP itself does not show its arrow ("Hide waypoint arrow").
function GuideArrow.SwitchedOff()
    local profile = ns.RxpProfile()
    return profile ~= nil and profile.disableArrow == true
end

function GuideArrow.SwitchOn()
    if not GuideArrow.SwitchedOff() then return end
    local profile, rxp = ns.RxpProfile()
    profile.disableArrow = false
    RefreshRxp(rxp)
end

-- Five times a second (Nav.lua): whether our arrow has a target.
function GuideArrow.Cover(shown)
    local now = GetTime()
    bareSince = not shown and (bareSince or now) or nil
    local cover = shown or now - bareSince < GIVE_BACK or now - (ns.loginTime or now) < START
    if cover ~= covered then
        covered = cover
        GuideArrow.Sync()
    end
    return covered -- JournalArrow.lua hides its arrow by the same
end

-- "Reset to defaults" (before our SavedVariables are wiped), which also switches the navigation off; the next refresh syncs.
function GuideArrow.Restore()
    local profile, rxp = ns.RxpProfile()
    if ns.db then ReleaseAll(profile, rxp, true) end
    synced = false
end

-- Option changed: apply on the next refresh.
function GuideArrow.OnOptionChanged()
    synced = false
    ns.RefreshAll()
end

ns.OnLoaded(function()
    -- before RestedXP's first tick, so its arrow does not flash up until the login refresh
    if Hide() then SetInvisible(ns.Rxp(), true) end
end)

ns.RegisterRefresh(function()
    if ns.db and ns.loggedIn and not synced then GuideArrow.Sync() end
end)

-- /bnav debug
function GuideArrow.State()
    local profile, rxp = ns.RxpProfile()
    local kept = {}
    if type(ns.db.rxpArrowBackup) == "table" then
        for name, value in pairs(ns.db.rxpArrowBackup) do kept[#kept + 1] = ("%s=%s"):format(name, tostring(value)) end
    end
    table.sort(kept)
    return invisible, rxp and rxp.arrowFrame, profile and ProfileKey(profile, rxp), profile and profile.disableArrow, table.concat(kept, ", ")
end
