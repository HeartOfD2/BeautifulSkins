-- Waypoint UI shows the game's one waypoint; five of its options would take that waypoint from the route:
-- RestedXPSupportEnabled: makes a navigation of its own to RestedXP's target after every step change and reload, because
--   RXP's arrow frame is shown (GuideArrow.lua keeps it shown, only invisible).
-- AutoTrackPlacedPinEnabled: tracks every new waypoint one frame later. When SPF gives an old pin of the player's back
--   untracked, that tracking makes SPF's next guide yield before its first bend (docs/spf-issue-wegpunkt-rueckgabe.md).
--   Read at Waypoint UI's load only (Code/Map/AutoTrackPlacedPin.lua): we set it on its ADDON_LOADED, before it reads;
--   a later change works after /reload.
-- AutoTrackChatLinkPinEnabled: sets and tracks a waypoint from a chat link (only shown with the one above off).
-- CustomMapPinsEnabled: Waypoint UI's own map pins write the game's waypoint and its tracking themselves.
-- PathfindingEnabled: gives PathLab a goal of its own for every tracked waypoint, also for our marker.
-- All are off while our arrow is on (the user's working setup, 12.11.2026); Held.lua gives them back.
local _, ns = ...

local Try = ns.Try

local FLAG = "RestedXP_Waypoint"
local HOLDS = {
    RestedXPSupportEnabled = false, AutoTrackPlacedPinEnabled = false,
    AutoTrackChatLinkPinEnabled = false, CustomMapPinsEnabled = false, PathfindingEnabled = false,
}

local WUI = {}
ns.WaypointUI = WUI

ns.Held.Register("WUI", { db = function() return rawget(_G, "WaypointDB_Global") end })

function WUI.Navigation()
    local api = rawget(_G, "WaypointUIAPI")
    local navigation = type(api) == "table" and api.Navigation
    return type(navigation) == "table" and navigation or nil
end

-- The navigation to RestedXP's target that Waypoint UI made before we switched that off.
local function ClearRestedNavigation()
    local nav = WUI.Navigation()
    if not nav or type(nav.IsUserNavigationFlagged) ~= "function" or type(nav.ClearUserNavigation) ~= "function" then return end
    if Try(nav.IsUserNavigationFlagged, FLAG) then pcall(nav.ClearUserNavigation) end
end

function WUI.Sync()
    if not ns.db then return end
    local on = ns.db.nav.showArrow ~= false
    ns.Held.Apply("WUI", on and HOLDS or {})
    if on then ClearRestedNavigation() end
end

-- Waypoint UI's settings exist from its ADDON_LOADED on (ours runs first there: our frame was made earlier, so Waypoint
-- UI starts with the options already off).
local watch = CreateFrame("Frame")
watch:RegisterEvent("ADDON_LOADED")
watch:SetScript("OnEvent", function(self, _, name)
    if name ~= "WaypointUI" then return end
    self:UnregisterAllEvents()
    Try(WUI.Sync)
end)
