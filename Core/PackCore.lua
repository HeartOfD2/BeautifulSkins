-- What several packs share on top of the host: small helpers without state, and the life of a pack (SavedVariables,
-- the start at whichever event comes first, refresh at most once per frame). A pack calls ns.PackCore(pack, options) in
-- its Core.lua and gets RegisterRefresh, RefreshAll, OnLoaded and Ready on its own namespace.
local _, ns = ...

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

function ns.Clamp(value, low, high, default)
    if type(value) ~= "number" then return default end
    return math.max(low, math.min(high, value))
end

function ns.Mix(base, target, amount)
    return base + (target - base) * amount
end

-- pcall that returns the first four results, or nothing on an error.
function ns.Try(fn, ...)
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return a, b, c, d end
end

-- SetFont with the game font as fallback when the path cannot be loaded.
function ns.SetFont(fs, path, size, flags)
    if not fs:SetFont(path, size, flags) then fs:SetFont(STANDARD_TEXT_FONT, size, flags) end
end

-- Inside a dungeon, raid, battleground, arena or scenario (not the open world); false when unreadable.
function ns.InInstance()
    local ok, inside, kind = pcall(IsInInstance)
    if not ok or not ns.CanAccess(inside) or not inside then return false end
    return not (ns.CanAccess(kind) and kind == "none")
end

function ns.DeepCopy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = ns.DeepCopy(v) end
    return copy
end

-- RestedXP's namespace table; its active settings profile (and RestedXP itself), or nothing while they are not ready.
function ns.Rxp()
    local rxp = _G.RXP
    if type(rxp) == "table" then return rxp end
end

function ns.RxpProfile()
    local rxp = ns.Rxp()
    local settings = rxp and rxp.settings
    local profile = type(settings) == "table" and settings.profile
    if type(profile) == "table" then return profile, rxp end
end

---------------------------------------------------------------------------
-- The life of a pack
---------------------------------------------------------------------------

-- Missing keys are filled in recursively. A false the user chose where the default is a table ("no own colour") stays.
local function Fill(db, defaults)
    for key, value in pairs(defaults) do
        if db[key] == nil then
            db[key] = ns.DeepCopy(value)
        elseif type(value) == "table" and type(db[key]) == "table" then
            Fill(db[key], value)
        end
    end
end

-- options: db = name of the pack's SavedVariables; setup(db, fresh) runs once before the pack's own hooks (fresh: there
-- were no saved settings); login() runs at PLAYER_LOGIN. pack.DEFAULTS holds the defaults.
-- SavedVariables exist only from ADDON_LOADED on. A pack loads on demand inside the host's ADDON_LOADED, so its own
-- ADDON_LOADED is queued and the client may hand it PLAYER_LOGIN first (seen on the first start of the Forever release,
-- 04.11.2026): the setup runs from whichever event arrives first, or when another pack asks for it (Ready), once.
function ns.PackCore(pack, options)
    local frame = CreateFrame("Frame")
    local refreshers, loadedHooks = {}, {}
    local refreshQueued = false

    function pack.RegisterRefresh(fn)
        refreshers[#refreshers + 1] = fn
    end

    -- Runs every refresher in registration order, at most once per frame however often it is requested.
    function pack.RefreshAll()
        if refreshQueued then return end
        refreshQueued = true
        C_Timer.After(0, function()
            refreshQueued = false
            for i = 1, #refreshers do
                local ok, err = pcall(refreshers[i])
                if not ok then geterrorhandler()(err) end
            end
        end)
    end

    -- Work that needs pack.db; runs once when the settings are there.
    function pack.OnLoaded(fn)
        loadedHooks[#loadedHooks + 1] = fn
    end

    function pack.Ready()
        if pack.db then return end
        local db = _G[options.db]
        local fresh = type(db) ~= "table"
        if fresh then db = {} end
        if options.setup then db = options.setup(db, fresh) or db end
        Fill(db, pack.DEFAULTS)
        _G[options.db] = db
        pack.db = db
        frame:UnregisterEvent("ADDON_LOADED")
        for i = 1, #loadedHooks do
            local ok, err = pcall(loadedHooks[i])
            if not ok then geterrorhandler()(err) end
        end
    end

    frame:SetScript("OnEvent", function(_, event, name)
        if event == "ADDON_LOADED" then
            if name == pack.packName then pack.Ready() end
            return
        end
        pack.Ready()
        pack.loggedIn = true
        pack.loginTime = GetTime()
        if options.login then options.login() end
        pack.RefreshAll()
    end)
    frame:RegisterEvent("ADDON_LOADED")
    frame:RegisterEvent("PLAYER_LOGIN")
end
