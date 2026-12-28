-- The overlay map's page in the setup window (the navigation pack's Setup.lua): the last one, only next to a route addon.
-- It works at once, so that the player sees the map while choosing.
local _, ns = ...
local L = ns.L
local Kit = ns.Kit

ns.navigation.Setup.AddLast({
    available = function() return ns.db ~= nil and ns.HasRouter() end,
    create = function(page)
        page.intro:SetText(L["A second small map over the game that shows the way. It is off until you switch it on here."])
        local function Changed()
            ns.Window.Restart()
            ns.RereadPage()
            ns.navigation.Setup.Refresh()
        end
        local key = CreateFrame("Frame", nil, page)
        local keyRow = ns.Keys.Row("BSKINS_OVERLAY_TOGGLE", "Show or hide", "One press shows the map, the next one hides it.").build(key)
        page.rows[1] = Kit.ToggleRow(page, L["Overlay map"], function() return ns.db.map.enabled end, function(value)
            ns.db.map.enabled = value
            Changed()
        end)
        page.rows[2] = Kit.DropdownRow(page, L["Show by itself"], ns.ShowChoices, function() return ns.db.map.auto end, function(value)
            ns.db.map.auto = value
            Changed()
        end)
        page.rows[3] = keyRow
        for i, frame in ipairs({ page.rows[1], page.rows[2], key }) do
            frame:SetHeight(i == 3 and 44 or 30)
            frame:SetPoint("TOPLEFT", 0, -40 - (i - 1) * 40)
            frame:SetPoint("RIGHT")
        end
        page.hint = Kit.Text(page, 11, "textDim")
        page.hint:SetPoint("TOPLEFT", key, "BOTTOMLEFT", 4, -6)
        page.hint:SetPoint("RIGHT", -4, 0)
        page.hint:SetWordWrap(true)
    end,
    refresh = function(page)
        page.hint:SetText(ns.NoWayToSee() and L["Give it a key, or let it show by itself."]
            or L["Place, size and look are in the options: Overlay map."])
    end,
})
