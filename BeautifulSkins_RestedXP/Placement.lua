-- BeautifulRestedXP placement mode (/brxp place): three placeholders in the size and look of RestedXP's step boxes
-- (RXPItemFrame, RXPTargetFrame) and its group window, which the user drags next to the guide window. They dock by the
-- same rules as the real windows (GuideSkin.lua: DropBox / PlaceBox, PartySkin.lua: Drop / Place, shared through
-- ns.GuideSkin.Kit and ns.PartySkin), show the same accent line while dragged and save into the same options
-- (guide.boxEdge / boxAlong, guide.dockParty / partyEdge / partyAlong). The real windows are neither changed nor hidden;
-- when the mode ends they are placed again from those options.
-- While the mode runs RXP's "Lock frames" (profile.lockFrames) is switched off, so the guide window can be dragged, and
-- it is put back afterwards. The old value is kept in our SavedVariables (ns.db.placeLockWas) until it is restored, so a
-- reload or a crash inside the mode is made good at the next load.
-- Our own state lives in `S`, never in fields of RXP's frames.
local addonName, ns = ...
local L = ns.L
local K = ns.GuideSkin.Kit -- shared with GuideSkin.lua: flat boxes, colours, the step boxes' docking
local PS = ns.PartySkin -- shared with PartySkin.lua: the group window's docking

local PANEL_NAME = "BeautifulRestedXPPlacement" -- global name: ESC closes frames listed in UISpecialFrames by name
local PANEL_W, PANEL_H = 420, 112
local PARTY_W, PARTY_H = 265, 105 -- the group window's size when RXP makes it (GuideWindow.lua); its tabs sit above that
local BOX_MIN_W, BOX_MIN_H = 100, 40 -- a step box has no fixed size; never smaller than this (room for the label)
local TAB_PAD = 16 -- RXP sets a tab as wide as its label plus 16
local CENTER = { item = { 0, 140 }, target = { 0, 200 }, party = { 0, 0 } } -- offsets from the screen centre of a free placeholder

local S = {
    active = false, drag = nil, reported = false, starts = 0, stops = 0, built = false,
    item = nil, target = nil, party = nil, panel = nil, done = nil,
}
local driver = CreateFrame("Frame") -- OnUpdate while a placeholder is dragged: the accent line
local Stop -- defined below; the panel's scripts call it

local function Report(err)
    if not S.reported then
        S.reported = true -- one report, not one per event
        geterrorhandler()(err)
    end
end

-- ---------------------------------------------------------------------------------------------------------------
-- RXP's lock on frames (profile.lockFrames)

-- Gives RXP's lock back when we had switched it off and are not in the mode. Without RXP's profile (not ready yet) the
-- note stays in the SavedVariables and the next refresh tries again.
local function RestoreLock()
    if not (ns.db and ns.db.placeLockWas) then return end
    local profile = ns.RxpProfile()
    if profile then
        profile.lockFrames = true
        ns.db.placeLockWas = nil
    end
end

local function Recover()
    if S.active then return end
    RestoreLock()
end

-- ---------------------------------------------------------------------------------------------------------------
-- Reading the real windows

local function Readable(...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) ~= "number" or not ns.CanAccess(v) then return false end
    end
    return true
end

local function RealBox(name)
    local frame = _G[name]
    if type(frame) == "table" and frame.GetLeft and frame.CreateTexture then return frame end
end

local function Corner(frame)
    local x, y = frame:GetLeft(), frame:GetTop()
    if Readable(x, y) then return x, y end
end

-- Scale and size of the window a placeholder stands for, so docking measures the same as for the real one.
local function RealScale(real) -- the placeholder's own scale (its parent is UIParent) that matches the real window's size
    local eff = real and real.GetEffectiveScale and real:GetEffectiveScale()
    local base = UIParent:GetEffectiveScale()
    if Readable(eff, base) and eff > 0 and base > 0 then return eff / base end
    return 1
end

local function RealSize(real, minW, minH)
    local w, h = minW, minH
    if real and real.GetWidth then
        local rw, rh = real:GetWidth(), real:GetHeight()
        if Readable(rw, rh) then w, h = math.max(rw, minW), math.max(rh, minH) end
    end
    return w, h
end

local function PlayerName()
    local ok, name = pcall(UnitName, "player")
    if ok and type(name) == "string" and ns.CanAccess(name) and name ~= "" then return name end
    return "-"
end

-- ---------------------------------------------------------------------------------------------------------------
-- Placeholders

local function Paint(h, c)
    local lift = 0.06
    K.PaintBox(h.box, c.bgR, c.bgG, c.bgB, math.max(c.alpha, 0.9), c.ar, c.ag, c.ab, 0.8)
    ns.SetFont(h.text, c.path, 14, c.flags)
    h.text:SetText(L[h.label])
    h.text:SetTextColor(1, 1, 1, 1)
    local tw = h.text:GetStringWidth()
    if Readable(tw) and h.frame:GetWidth() < tw + 16 then h.frame:SetWidth(tw + 16) end -- the label fits (deDE is longer)
    if h.tab then
        K.PaintBox(K.Box(h.tab), ns.Mix(c.bgR, c.ar, lift + 0.05), ns.Mix(c.bgG, c.ag, lift + 0.05), ns.Mix(c.bgB, c.ab, lift + 0.05),
            math.max(c.alpha, 0.9), c.ar, c.ag, c.ab, 0.8)
        ns.SetFont(h.tabText, c.path, 12, c.flags)
        h.tabText:SetText(PlayerName())
        h.tabText:SetTextColor(1, 1, 1, 1)
        h.tab:SetWidth(math.ceil(h.tabText:GetStringWidth()) + TAB_PAD)
        h.bar:SetColorTexture(c.ar, c.ag, c.ab, 1)
    end
end

local DragStart, DragStop

local function Hook(region, h)
    region:EnableMouse(true)
    region:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then DragStart(h) end
    end)
    region:SetScript("OnMouseUp", function() DragStop(h) end)
end

-- kind "box" (a step box: item or target) or "party" (the group window with its tab strip)
local function NewHolder(key, kind, label)
    local frame = CreateFrame("Frame", nil, UIParent) -- unnamed: a moved named frame would be kept by the client's layout cache
    frame:SetFrameStrata("HIGH")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:Hide()
    local h = { key = key, kind = kind, label = label, frame = frame, box = K.Box(frame), drag = true }
    h.text = frame:CreateFontString(nil, "OVERLAY")
    h.text:SetPoint("CENTER", frame, "CENTER", 0, 0)
    ns.SetFont(h.text, STANDARD_TEXT_FONT, 14, "") -- a font first: a text cannot be set without one
    Hook(frame, h)
    if kind == "party" then
        local tab = CreateFrame("Frame", nil, frame)
        tab:SetHeight(PS.TAB_H)
        tab:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 0)
        h.tab = tab
        h.tabText = tab:CreateFontString(nil, "OVERLAY")
        h.tabText:SetPoint("CENTER", tab, "CENTER", 0, 0)
        ns.SetFont(h.tabText, STANDARD_TEXT_FONT, 12, "")
        h.bar = tab:CreateTexture(nil, "OVERLAY", nil, 3)
        h.bar:SetPoint("TOPLEFT", tab, "TOPLEFT", 0, 0)
        h.bar:SetPoint("TOPRIGHT", tab, "TOPRIGHT", 0, 0)
        h.bar:SetHeight(2)
        Hook(tab, h) -- RXP starts the move on its tabs as well
    end
    return h
end

-- ---------------------------------------------------------------------------------------------------------------
-- The panel with the Done button

local function PaintDone(done, hover)
    local c = done.c
    if not c then return end
    if hover then
        K.PaintBox(done.box, c.ar, c.ag, c.ab, 0.25, c.ar, c.ag, c.ab, 0.9)
    else
        K.PaintBox(done.box, c.bgR, c.bgG, c.bgB, 1, c.ar, c.ag, c.ab, 0.6)
    end
end

local function NewPanel()
    local panel = CreateFrame("Frame", PANEL_NAME, UIParent)
    panel:SetSize(PANEL_W, PANEL_H)
    panel:SetFrameStrata("FULLSCREEN_DIALOG")
    panel:SetPoint("TOP", UIParent, "TOP", 0, -60)
    panel:EnableMouse(true)
    panel:Hide()
    panel.box = K.Box(panel)
    panel.title = panel:CreateFontString(nil, "OVERLAY")
    panel.title:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -10)
    panel.help = panel:CreateFontString(nil, "OVERLAY")
    panel.help:SetPoint("TOPLEFT", panel.title, "BOTTOMLEFT", 0, -6)
    panel.help:SetWidth(PANEL_W - 24)
    panel.help:SetJustifyH("LEFT")
    panel.note = panel:CreateFontString(nil, "OVERLAY")
    panel.note:SetPoint("TOPLEFT", panel.help, "BOTTOMLEFT", 0, -4)
    panel.note:SetWidth(PANEL_W - 110)
    panel.note:SetJustifyH("LEFT")
    for _, fs in ipairs({ panel.title, panel.help, panel.note }) do ns.SetFont(fs, STANDARD_TEXT_FONT, 12, "") end
    local done = CreateFrame("Button", nil, panel)
    done:SetSize(80, 24)
    done:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -10, 10)
    done.box = K.Box(done)
    done.text = done:CreateFontString(nil, "OVERLAY")
    done.text:SetPoint("CENTER", done, "CENTER", 0, 0)
    ns.SetFont(done.text, STANDARD_TEXT_FONT, 12, "")
    done:SetScript("OnClick", function() Stop() end)
    done:SetScript("OnEnter", function(self) PaintDone(self, true) end)
    done:SetScript("OnLeave", function(self) PaintDone(self, false) end)
    panel.done = done
    -- ESC closes the panel, which ends the mode; hiding the whole UI (Alt+Z, a cinematic) hides it too, but that is no end
    panel:SetScript("OnHide", function()
        if UIParent:IsShown() then Stop() end
    end)
    if type(UISpecialFrames) == "table" then
        local listed = false
        for i = 1, #UISpecialFrames do
            if UISpecialFrames[i] == PANEL_NAME then listed = true end
        end
        if not listed then table.insert(UISpecialFrames, PANEL_NAME) end
    end
    return panel
end

local function SkinPanel(c, pinned)
    local panel, done = S.panel, S.done
    K.PaintBox(panel.box, c.bgR, c.bgG, c.bgB, 0.95, c.ar, c.ag, c.ab, 0.8)
    for _, fs in ipairs({ panel.title, panel.help, panel.note, done.text }) do ns.SetFont(fs, c.path, 12, c.flags) end
    ns.SetFont(panel.title, c.path, 15, c.flags)
    panel.title:SetText(L["Placement mode"])
    panel.title:SetTextColor(c.ar, c.ag, c.ab, 1)
    panel.help:SetText(L["Drag the placeholders to where the windows should dock."])
    panel.help:SetTextColor(1, 1, 1, 0.85)
    panel.note:SetText(pinned and "" or L["The step boxes are not pinned to the guide window, so they stay free. Move the real boxes yourself."])
    panel.note:SetTextColor(1, 1, 1, 0.6)
    done.text:SetText(L["Done"])
    done.text:SetTextColor(1, 1, 1, 1)
    done.c = c
    PaintDone(done, false)
end

-- ---------------------------------------------------------------------------------------------------------------
-- Look and place

local function Skin()
    local g = ns.db.guide
    local c = K.Context(g)
    local pinned = c.lockBoxes
    for _, h in ipairs({ S.item, S.target, S.party }) do
        Paint(h, c)
        -- a step box that is not pinned is RXP's to move: its placeholder only shows it
        h.drag = h.kind == "party" or pinned
        h.frame:SetAlpha(h.drag and 1 or 0.6)
    end
    SkinPanel(c, pinned)
end

-- Every placeholder on its place by the options: the pinned boxes on their edge (the second one behind the first), the
-- group window on its edge, unless docking is off (then it stays where it is).
local function Layout()
    if not S.active or S.drag then return end
    local g, f = ns.db and ns.db.guide, _G.RXPFrame
    if not (g and f) then return end
    local c = K.Context(g)
    if c.lockBoxes then
        K.AnchorBox(S.item.frame, f, c, false)
        K.AnchorBox(S.target.frame, S.item.frame, c, true)
    end
    if g.dockParty ~= false then PS.PlaceFrame(S.party.frame) end
end

-- Size and scale of the real window, and where it is now (a free placeholder starts there, else mid-screen).
local function Prepare(h, real, width, height)
    local frame = h.frame
    frame:SetScale(RealScale(real))
    frame:SetSize(width, height)
    frame:ClearAllPoints()
    local x, y
    if real then x, y = Corner(real) end -- (`real and Corner(real)` would drop the second value)
    if x then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", CENTER[h.key][1], CENTER[h.key][2])
    end
end

local function Build()
    if S.built then return end
    S.built = true
    S.item = NewHolder("item", "box", "Active items")
    S.target = NewHolder("target", "box", "Active targets")
    S.party = NewHolder("party", "party", "Party steps")
    S.panel = NewPanel()
    S.done = S.panel.done
end

-- ---------------------------------------------------------------------------------------------------------------
-- Dragging

function DragStart(h)
    if not S.active or S.drag or not h.drag then return end
    S.drag = h
    local x, y = Corner(h.frame)
    h.from = x and { x, y } or nil
    local c = K.Context(ns.db.guide)
    h.opts = h.kind == "party" and PS.DockOptions(c) or { c = c }
    h.frame:StartMoving()
    driver:SetScript("OnUpdate", function()
        local dragged = S.drag
        if not dragged then return end
        if dragged.kind == "party" then
            PS.DockLine(dragged.frame, dragged.opts)
        elseif dragged.key == "item" then
            pcall(K.UpdateEdgeLine, dragged.frame, dragged.opts)
        end
    end)
end

local function Drop(h, moved)
    local g = ns.db and ns.db.guide
    if not g then return end
    if h.kind == "party" then
        local docked = PS.DropFrame(h.frame, moved)
        if docked == false then S.partyFree = true elseif docked == true then S.partyFree = false end
    elseif h.key == "item" and moved then
        K.SaveBoxSpot(h.frame, K.Context(g))
    end -- the second box sits behind the first one: dropped, it snaps back
end

function DragStop(h)
    if S.drag ~= h then return end
    S.drag = nil
    driver:SetScript("OnUpdate", nil)
    K.HideEdgeLine()
    h.frame:StopMovingOrSizing()
    local moved = true -- no start point to compare: treat it as a move
    local from = h.from
    h.from = nil
    local x, y = Corner(h.frame)
    if from and x then moved = math.abs(x - from[1]) >= PS.MOVED or math.abs(y - from[2]) >= PS.MOVED end
    local ok, err = pcall(Drop, h, moved)
    if not ok then Report(err) end
    ok, err = pcall(Layout)
    if not ok then Report(err) end
end

-- ---------------------------------------------------------------------------------------------------------------
-- Start and stop

local function Start()
    if S.active then return end
    if InCombatLockdown() then
        ns.Say(L["Placement mode cannot start in combat."])
        return
    end
    if not (ns.db and ns.db.guide and K.Wanted() and type(_G.RXPFrame) == "table") then
        ns.Say(L["Placement mode needs the guide skin to run."])
        return
    end
    Recover() -- a note left by an earlier run is settled before a new one is made
    local profile = ns.RxpProfile()
    if profile and profile.lockFrames == true then
        ns.db.placeLockWas = true -- the value to give back
        profile.lockFrames = false -- the guide window can be dragged now
    end
    Build()
    S.active = true
    S.starts = S.starts + 1
    local itemW, itemH = RealSize(RealBox("RXPItemFrame"), BOX_MIN_W, BOX_MIN_H)
    local targetW, targetH = RealSize(RealBox("RXPTargetFrame"), BOX_MIN_W, BOX_MIN_H)
    Prepare(S.item, RealBox("RXPItemFrame"), itemW, itemH)
    Prepare(S.target, RealBox("RXPTargetFrame"), targetW, targetH)
    local party = PS.Current() and PS.Current().frame
    local partyW, partyH = RealSize(party, PARTY_W, PARTY_H)
    Prepare(S.party, party, partyW, partyH)
    S.partyFree = false
    Skin()
    Layout()
    for _, h in ipairs({ S.item, S.target, S.party }) do h.frame:Show() end
    S.panel:Show()
end

-- The group placeholder was left free: the real group window goes to that place. When it does not exist (no group),
-- RXP's saved place of it is set instead, which RXP puts back when it makes the window.
local function ApplyFreeParty()
    local g = ns.db and ns.db.guide
    if not (S.partyFree and g and g.dockParty == false) then return end
    local x, y = Corner(S.party.frame)
    if not x then return end
    local ps = S.party.frame:GetEffectiveScale()
    local widget = PS.Current()
    local real = widget and widget.frame
    if real then
        local rs = real:GetEffectiveScale()
        if not (Readable(rs) and rs > 0) then return end
        real:ClearAllPoints()
        real:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x * ps / rs, y * ps / rs)
    else
        local profile = ns.RxpProfile()
        if type(profile) ~= "table" then return end
        local us = UIParent:GetEffectiveScale()
        profile.framePositions = type(profile.framePositions) == "table" and profile.framePositions or {}
        profile.framePositions[PS.NAME] = { { "TOPLEFT", "UIParent", "BOTTOMLEFT", x * ps / us, y * ps / us } }
    end
    S.partyFree = false
end

function Stop(reason)
    if not S.active then return end
    S.active = false
    S.stops = S.stops + 1
    local drag = S.drag
    S.drag = nil
    driver:SetScript("OnUpdate", nil)
    K.HideEdgeLine()
    if drag then pcall(drag.frame.StopMovingOrSizing, drag.frame) end
    for _, h in ipairs({ S.item, S.target, S.party }) do h.frame:Hide() end
    S.panel:Hide()
    RestoreLock()
    local ok, err = pcall(ApplyFreeParty)
    if not ok then Report(err) end
    if reason == "combat" then ns.Say(L["Placement mode ended: combat started."]) end
    -- the real windows take over what was saved
    local guide = ns.GuideSkin
    if guide and guide.RefreshBoxes then guide.RefreshBoxes() end
    if PS.Sync then pcall(PS.Sync) end
    ns.RefreshAll()
end

local function Toggle()
    if S.active then Stop() else Start() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", function()
    if S.active then
        local ok, err = pcall(Stop, "combat")
        if not ok then Report(err) end
    end
end)

ns.Placement = { Toggle = Toggle, Start = Start, Stop = Stop, IsActive = function() return S.active end, state = S,
    Recover = Recover, driver = driver }

ns.OnLoaded(Recover) -- a reload or a crash inside the mode left RXP's lock off

ns.RegisterRefresh(function()
    Recover() -- retried: RXP's profile may not have been ready at load
    if not S.active then return end
    if not (K.Wanted() and type(_G.RXPFrame) == "table") then -- the guide skin went away under the mode
        Stop("skin")
        return
    end
    Skin()
    Layout()
end)
