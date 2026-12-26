-- Settings of other addons that we change while our arrow leads (their own targets off, their own arrow off ...). The
-- user's value is noted in ns.db.held[addon][key] = { was = the user's value (nil: never saved), set = ours } and goes
-- back when it is no longer needed and at every logout, so that nothing stays changed once this addon is gone. At the
-- next login ours are set again, before the other addon starts its work.
-- ns.db.spfBackup is something else: values the user changed on our own pages (EngineSPF.lua).
local _, ns = ...

local Held = {}
ns.Held = Held

-- addon key -> { db = function() -> its settings table or nil, get(key), set(key, value), unset(key) }; get and set default
-- to the table itself, unset (back to "never saved") is for an addon that has to be told.
local addons = {}

function Held.Register(addon, access)
    addons[addon] = access
end

local function DB(addon)
    local access = addons[addon]
    local db = access and access.db()
    return type(db) == "table" and db or nil, access
end

local function Get(addon, key)
    local db, access = DB(addon)
    if access.get then return access.get(key) end
    return db[key]
end

local function Set(addon, key, value)
    local db, access = DB(addon)
    -- a value that was never saved, or an addon that has not started yet: straight into its table
    if value == nil and access.unset and ns.loggedIn then
        access.unset(key)
    elseif value ~= nil and access.set and ns.loggedIn then
        access.set(key, value)
    else
        db[key] = value
    end
end

local function Notes(addon, make)
    local all = ns.db.held
    if not all[addon] and make then all[addon] = {} end
    return all[addon]
end

-- Our value stands, the user's latest one is noted. Where our former value still stands, the note already has theirs.
local function Hold(addon, key, value)
    local current = Get(addon, key)
    if current == value then return end
    local notes = Notes(addon, true)
    local note = notes[key]
    local was = current
    if note and current == note.set then was = note.was end
    notes[key] = { was = was, set = value }
    Set(addon, key, value)
end

local function Release(addon, key)
    local notes = Notes(addon)
    local note = notes and notes[key]
    if not note then return end
    -- changed since then: that was the user, and it stays
    if Get(addon, key) == note.set then Set(addon, key, note.was) end
    notes[key] = nil
end

-- What the user has set there, also while ours stands (nil: never saved, or the addon is missing).
function Held.Theirs(addon, key)
    if not (ns.db and DB(addon)) then return end
    local current, notes = Get(addon, key), Notes(addon)
    local note = notes and notes[key]
    if note and current == note.set then return note.was end
    return current
end

-- wanted = { key = our value }: these stand, every other noted value goes back. Nothing happens while the addon is
-- missing (the notes stay). Outside combat only: an addon may react to its setting.
function Held.Apply(addon, wanted)
    if not (ns.db and DB(addon)) then return end
    if ns.loggedIn and InCombatLockdown() then
        ns.Queue(function() Held.Apply(addon, wanted) end)
        return
    end
    for key in pairs(ns.DeepCopy(Notes(addon) or {})) do
        if wanted[key] == nil then Release(addon, key) end
    end
    for key, value in pairs(wanted) do Hold(addon, key, value) end
end

function Held.ReleaseAll()
    for addon in pairs(addons) do Held.Apply(addon, {}) end
end

-- Logout and /reload: the other addon's file gets the user's values; the notes stay for the next login.
local function GiveBack()
    if not ns.db then return end
    for addon, notes in pairs(ns.db.held) do
        local db = addons[addon] and DB(addon)
        if db then
            for key, note in pairs(notes) do
                if db[key] == note.set then db[key] = note.was end
            end
        end
    end
end

local watch = CreateFrame("Frame")
watch:RegisterEvent("PLAYER_LOGOUT")
watch:SetScript("OnEvent", GiveBack)
