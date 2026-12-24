-- BeautifulRestedXP group window: RestedXP's "Active Party Steps" window and its "Leveling Report" (both are widgets of
-- the AceGUI type RXPV2ActivePartyStepsFrame) in the look of the guide window, and the docking of the group window to
-- the guide window (guide.dockParty).
--
-- Method (as GuideSkin.lua): RXP stays in charge of content and layout. We make its fills and borders invisible by their
-- own alpha (RXP only shows and hides them), draw flat boxes of our own next to them, and restyle fonts. Everything
-- runs from hooksecurefunc post-hooks and is idempotent. The widget type is never registered again (RXP registers it only
-- when no equal or newer version exists): we hook the methods of the instances once they exist. AceGUI recycles
-- widgets, tabs and step items, so every pass looks at what exists now; the objects we touched are remembered in weak
-- tables, and switching the skin off gives them back to RXP's own repaint.
-- Header: RXP shows one tab per player. We show the active one only, stretched over the row above the window; a click on it
-- opens the list of players (Kit.OpenMenu). It stays RXP's button, so moving, saving and RXP's right-click menu still work.
-- Height: the group window is always as high as its steps. RXP does that only until the grip is pulled once (then its
-- profile keeps activePartyStepsV2AutoSize = false for good); with our skin the grip sets the width.
-- Docking: the window sits on one edge of RXPFrame (guide.partyEdge / guide.partyAlong, the distance from the top of the
-- window, tabs included; never the top edge, where RXP's step list sits), found again after every move; RXP saves the
-- anchor itself. Dropped next to an edge it docks there (docking on), dropped far away it moves freely (docking off). Nothing is protected here, but a
-- protected frame is left alone in combat like the step boxes (DropBox).
-- Our own state lives in `pd` / `S`, never in fields of RXP's frames.
local addonName, ns = ...
local K = ns.GuideSkin.Kit -- shared with GuideSkin.lua: flat boxes, colours, docking helpers

local TAB_ACTIVE_H = 24 -- RXP's active tab height (Core.lua activeTabHeight): the strip above the frame that counts as part of the window
local CLOSE = 24 -- our close button: as high as the header row
local HEADER_GAP = 2 -- between the header row and the close button
local CHROME_H = 19 -- RXP's OnHeightSet: 5 px above and 14 px (the footer) below the steps
local MIN_H = 60 -- never lower than this
local PARTY_NAME = "RXPActivePartyStepsFrame" -- RXP's global name of the group window (position key of its settings)
local EDGES = { BOTTOM = true, LEFT = true, RIGHT = true } -- not TOP: RXP's step list sits above the guide window
local ORDER = { -- the saved edge first, then where the window goes when the screen or the step boxes leave no room
    RIGHT = { "RIGHT", "LEFT", "BOTTOM" }, LEFT = { "LEFT", "RIGHT", "BOTTOM" }, BOTTOM = { "BOTTOM", "RIGHT", "LEFT" },
}
local DOCK_RANGE = 40 -- dropped this close to an edge (guide window units) it docks; farther away it moves freely
local MOVED = 2 -- a mouse up after less movement than this is a click (a tab), not a drop

local pd = setmetatable({}, { __mode = "k" }) -- our state per RXP frame or table
local widgets = setmetatable({}, { __mode = "k" }) -- every widget we hooked (the group window, the report, recycled ones)
local tabs = setmetatable({}, { __mode = "k" }) -- tabs, step items and cards we painted: switching off clears them all
local items = setmetatable({}, { __mode = "k" })
local cards = setmetatable({}, { __mode = "k" })
local S = {
    applying = false, reported = false, dragging = nil, placeQueued = false, skinned = false,
    menuOwner = nil, fitting = false, hooks = {}, skins = 0, placed = 0, drops = 0, undocks = 0, unpins = 0, dragFrom = nil, sizing = false,
}

local function P(object)
    local d = pd[object]
    if not d then
        d = {}
        pd[object] = d
    end
    return d
end

local function Report(err)
    if not S.reported then
        S.reported = true -- one report, not one per RXP update
        geterrorhandler()(err)
    end
end

-- ---------------------------------------------------------------------------------------------------------------
-- RXP access

local function Current() -- the live group window (nil while nobody is in the group)
    local rxp = ns.Rxp()
    local v2 = rxp and rxp.v2
    local state = type(v2) == "table" and v2.state
    local widget = type(state) == "table" and state.activePartyStepFrame
    if type(widget) == "table" and widget.frame then return widget end
end

local function ReportWindow() -- the Leveling Report (the same widget type, never docked)
    local rxp = ns.Rxp()
    local tracker = rxp and rxp.tracker
    local widget = type(tracker) == "table" and tracker.reportFrame
    if type(widget) == "table" and widget.frame then return widget end
end

local function IsReport(widget)
    return ReportWindow() == widget
end

-- Same tint as the guide's current-step panels (SkinStepFrame): accent over the window colour while our theme is
-- active, white or the theme's text colour otherwise.
local function Tint(c)
    if not c.ours then return c.tr, c.tg, c.tb, K.STEP_TINT_NEUTRAL end
    if c.custom then return 1, 1, 1, K.STEP_TINT_NEUTRAL end
    return c.ar, c.ag, c.ab, K.STEP_TINT
end

local function Mark(c) -- colour of the step badges and the active tab's line
    if c.ours then return c.ar, c.ag, c.ab end
    return c.tr, c.tg, c.tb
end

-- ---------------------------------------------------------------------------------------------------------------
-- Pieces

-- RXP's flat fill and border of a frame (ApplyFrameBackdrop) are textures it recolours on every theme update; their own
-- alpha makes them invisible and survives that. The frame shadow of the window is muted the same way.
local function MuteGroup(group, muted)
    local list = type(group) == "table" and group.textures
    if type(list) ~= "table" then return end
    for i = 1, #list do list[i]:SetAlpha(muted and 0 or 1) end
end

local function MuteBackdrop(frame, muted)
    if not frame then return end
    MuteGroup(frame.rxpBackground, muted)
    MuteGroup(frame.rxpBorder, muted)
    local shadow = frame.rxpShadow
    if shadow and shadow.SetAlpha then
        local d = P(shadow)
        if muted then
            if d.alpha == nil then d.alpha = shadow:GetAlpha() end
            shadow:SetAlpha(0)
        elseif d.alpha ~= nil then
            shadow:SetAlpha(d.alpha)
            d.alpha = nil
        end
    end
end

-- Our font on a font string, once per change. RXP sets its theme font again on every theme update, which shows as a
-- different path; the size stays RXP's own (it follows RXP's guide font size). True when the font changed (heights
-- and widths must be measured again then).
local function SetFace(fs, c)
    if not (fs and fs.GetFont) then return false end
    local path, size, flags = fs:GetFont()
    if not size then return false end
    local d = P(fs)
    if d.setPath ~= nil and path == d.setPath and flags == d.setFlags then return false end
    ns.SetFont(fs, c.path, size, c.flags)
    d.setPath, d.setFlags = fs:GetFont()
    return true
end

local function ForgetFace(fs)
    local d = fs and pd[fs]
    if d then d.setPath, d.setFlags = nil, nil end
end

local function PaintClose(btn)
    local d = P(btn)
    local c = d.c
    if not (c and d.box) then return end
    if d.hover then
        K.PaintBox(d.box, 1, 1, 1, 0.06, c.ar, c.ag, c.ab, 0.9)
    else
        K.PaintBox(d.box, c.bgR, c.bgG, c.bgB, c.alpha, 1, 1, 1, 0.12)
    end
    d.x:SetTextColor(1, 1, 1, d.hover and 1 or 0.7)
end

local function SkinClose(widget, c)
    local btn = widget.closebutton
    if not (btn and widget.frame) then return end
    local d = P(btn)
    d.c = c
    if not d.points then -- RXP's anchor and size, given back when the skin goes off
        d.points = {}
        for i = 1, btn:GetNumPoints() do d.points[i] = { btn:GetPoint(i) } end
        d.w, d.h = btn:GetWidth(), btn:GetHeight()
    end
    for _, getter in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }) do
        local tex = btn[getter](btn)
        if tex then tex:SetAlpha(0) end
    end
    -- in the tab row, at the right end of the window
    btn:ClearAllPoints()
    btn:SetPoint("BOTTOMRIGHT", widget.frame, "TOPRIGHT", 0, 0)
    btn:SetSize(CLOSE, CLOSE)
    if not d.box then
        d.box = K.Box(btn)
        d.x = btn:CreateFontString(nil, "OVERLAY")
        ns.SetFont(d.x, STANDARD_TEXT_FONT, 16, "")
        d.x:SetPoint("CENTER", 0, 0)
        d.x:SetText("\195\151") -- multiplication sign
        btn:HookScript("OnEnter", function(self)
            P(self).hover = true
            PaintClose(self)
        end)
        btn:HookScript("OnLeave", function(self)
            P(self).hover = false
            PaintClose(self)
        end)
    end
    ns.SetFont(d.x, c.path, 16, c.flags)
    d.x:Show()
    PaintClose(btn)
end

local function RestoreClose(widget)
    local btn = widget.closebutton
    local d = btn and pd[btn]
    if not (d and d.points) then return end
    for _, getter in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }) do
        local tex = btn[getter](btn)
        if tex then tex:SetAlpha(1) end
    end
    if d.box then K.PaintBox(d.box) end
    if d.x then d.x:Hide() end
    btn:ClearAllPoints()
    for i = 1, #d.points do btn:SetPoint(unpack(d.points[i])) end
    btn:SetSize(d.w, d.h)
    d.points, d.hover = nil, false
end

local function SkinSizer(widget, c)
    local sizer = widget.sizer
    local tex = sizer and sizer.GetNormalTexture and sizer:GetNormalTexture()
    if not tex then return end
    tex:SetDesaturated(true)
    tex:SetVertexColor(c.ar, c.ag, c.ab, 0.8)
end

local function RestoreSizer(widget)
    local sizer = widget.sizer
    local tex = sizer and sizer.GetNormalTexture and sizer:GetNormalTexture()
    if not tex then return end
    tex:SetDesaturated(false)
    tex:SetVertexColor(1, 1, 1, 1)
end

-- The footer strip: no fill (RXP's is muted), a hairline above it, our font on its text. Returns true when a font changed.
local function SkinFooter(widget, c)
    local footer = widget.footer
    if not footer then return false end
    if widget.footerBackground then widget.footerBackground:SetAlpha(0) end
    local d = P(footer)
    if not d.line then
        d.line = footer:CreateTexture(nil, "ARTWORK")
        d.line:SetPoint("TOPLEFT", footer, "TOPLEFT", 0, 0)
        d.line:SetPoint("TOPRIGHT", footer, "TOPRIGHT", 0, 0)
        d.line:SetHeight(1)
    end
    d.line:SetColorTexture(1, 1, 1, 0.06)
    d.line:Show()
    local text = widget.footertext
    if not text then return false end
    text:SetTextColor(1, 1, 1, 0.35)
    return SetFace(text, c)
end

local function RestoreFooter(widget)
    local footer = widget.footer
    local d = footer and pd[footer]
    if d and d.line then d.line:Hide() end
    if widget.footerBackground then widget.footerBackground:SetAlpha(1) end
    if widget.footertext then
        widget.footertext:SetTextColor(0.65, 0.65, 0.7, 1) -- RXP's own colour (Core.lua, constructor of the widget)
        ForgetFace(widget.footertext)
    end
end

-- The tab of the player on show, as the header row of the window: name on the left, the arrow of a list on the right while
-- there is somebody else to choose. RXP anchors the tabs again in SetTabs and measures them in RefreshTabTheme; both are
-- hooked, so this runs after them.
local function PaintHeader(widget, tab, choice, c)
    local d = P(tab)
    tabs[tab] = true
    MuteBackdrop(tab, true)
    tab:ClearAllPoints()
    tab:SetPoint("BOTTOMLEFT", widget.frame, "TOPLEFT", 0, 0)
    tab:SetPoint("BOTTOMRIGHT", widget.frame, "TOPRIGHT", -(CLOSE + HEADER_GAP), 0)
    tab:SetHeight(TAB_ACTIVE_H)
    if not d.arrow then d.arrow = ns.Kit.Glyph(tab, "down", 10, "textDim") end
    d.arrow:ClearAllPoints()
    d.arrow:SetPoint("RIGHT", tab, "RIGHT", -9, -1)
    d.arrow:SetShown(choice)
    local text = tab.text
    if text then
        SetFace(text, c)
        text:ClearAllPoints()
        text:SetPoint("LEFT", tab, "LEFT", 10, -1)
        text:SetPoint("RIGHT", tab, "RIGHT", choice and -26 or -10, -1) -- a longer name is cut with "..."
        text:SetJustifyH("LEFT")
        text:SetTextColor(1, 1, 1, 1)
        d.header = true
    end
    local fr, fg, fb, k = Tint(c)
    local lift = k + 0.05
    K.PaintBox(K.Box(tab), ns.Mix(c.bgR, fr, lift), ns.Mix(c.bgG, fg, lift), ns.Mix(c.bgB, fb, lift),
        math.max(c.alpha, 0.85), c.border and 1 or nil, 1, 1, 0.08)
    if not d.bar then
        d.bar = tab:CreateTexture(nil, "OVERLAY", nil, 3)
        d.bar:SetPoint("TOPLEFT", tab, "TOPLEFT", 0, 0)
        d.bar:SetPoint("TOPRIGHT", tab, "TOPRIGHT", 0, 0)
        d.bar:SetHeight(2)
    end
    d.bar:SetColorTexture(Mark(c))
    d.bar:Show()
    tab:Show()
end

-- The players of the window in RXP's order (its last SetTabs; by name while we have not seen one).
local function Players(widget)
    local buttons, list = widget.tabButtons or {}, {}
    local known = {}
    for _, player in ipairs(P(widget).order or {}) do
        if buttons[player] and not known[player] then
            known[player] = true
            list[#list + 1] = player
        end
    end
    local rest = {}
    for player in pairs(buttons) do if not known[player] then rest[#rest + 1] = player end end
    table.sort(rest)
    for _, player in ipairs(rest) do list[#list + 1] = player end
    return list
end

local function SkinHeader(widget, c)
    local players, buttons = Players(widget), widget.tabButtons or {}
    local shown = buttons[widget.activeTab or false] or buttons[players[1] or false]
    for _, player in ipairs(players) do
        if buttons[player] ~= shown then buttons[player]:Hide() end
    end
    if shown then PaintHeader(widget, shown, #players > 1, c) end
end

-- The list of players under the header. The choice goes the way of RXP's own tab click.
local function OpenPlayers(widget, anchor)
    local players = Players(widget)
    if #players < 2 then return end
    local entries = {}
    for i, player in ipairs(players) do
        entries[i] = { text = player, checked = player == widget.activeTab, func = function()
            S.menuOwner = nil
            if not (widget.tabButtons and widget.tabButtons[player]) then return end -- left the group meanwhile
            widget:SetActiveTab(player)
            widget:Fire("OnTabSelected", player)
        end }
    end
    S.menuOwner = widget
    ns.Kit.OpenMenu(anchor, entries)
end

local function ReleaseTab(tab)
    local d = pd[tab]
    if not d then return end
    MuteBackdrop(tab, false)
    K.PaintBox(K.Box(tab))
    if d.bar then d.bar:Hide() end
    if d.arrow then d.arrow:Hide() end
    local text = tab.text
    if text and d.header then -- RXP's anchor (Core.lua, SetTabs); unlimited, so RXP measures the full name
        text:ClearAllPoints()
        text:SetPoint("CENTER", tab, 0, -1)
        text:SetJustifyH("CENTER")
        text:SetWidth(0)
        d.header = nil
    end
    ForgetFace(text)
end

-- One step item of the group window (RXPV2ActivePartyStepItem): the card in the tint of the guide's current step and
-- the small "Step n" badge on its top edge.
local function SkinItem(item, c)
    local card, title, titletext = item.card, item.title, item.titletext
    if not (card and title and titletext) then return false end
    items[item] = true
    MuteBackdrop(card, true)
    MuteBackdrop(title, true)
    local fr, fg, fb, k = Tint(c)
    local r, g, b = ns.Mix(c.bgR, fr, k), ns.Mix(c.bgG, fg, k), ns.Mix(c.bgB, fb, k)
    K.PaintBox(K.Box(card), r, g, b, c.alpha, c.border and 1 or nil, 1, 1, 0.06)
    local text = titletext:GetText()
    local box = K.Box(title)
    if type(text) == "string" and text ~= "" then
        K.PaintBox(box, r, g, b, c.alpha, c.border and 1 or nil, 1, 1, 0.06)
    else
        K.PaintBox(box) -- RXP shows an empty badge as a small stub
    end
    titletext:SetTextColor(Mark(c))
    local changed = false
    if SetFace(titletext, c) then
        changed = true
        if type(text) == "string" and text ~= "" then title:SetSize(math.ceil(titletext:GetStringWidth()) + 12, 18) end
    end
    local label = item.stepTextLabel
    if label and SetFace(label.label, c) then changed = true end
    return changed
end

local function ReleaseItem(item)
    MuteBackdrop(item.card, false)
    MuteBackdrop(item.title, false)
    if item.card then K.PaintBox(K.Box(item.card)) end
    if item.title then K.PaintBox(K.Box(item.title)) end
    ForgetFace(item.titletext)
    local label = item.stepTextLabel
    if label then ForgetFace(label.label) end
end

-- A section card of the Leveling Report (a SimpleGroup whose frame RXP gives a backdrop on each theme update).
local function SkinCard(card, c)
    local frame = card.frame
    if not (frame and frame.rxpBackground) then return end
    cards[card] = true
    MuteBackdrop(frame, true)
    local fr, fg, fb, k = Tint(c)
    K.PaintBox(K.Box(frame), ns.Mix(c.bgR, fr, k), ns.Mix(c.bgG, fg, k), ns.Mix(c.bgB, fb, k), c.alpha,
        c.border and 1 or nil, 1, 1, 0.06)
end

local function ReleaseCard(card)
    local frame = card.frame
    if not frame then return end
    MuteBackdrop(frame, false)
    K.PaintBox(K.Box(frame))
end

-- ---------------------------------------------------------------------------------------------------------------
-- Docking

local function SamePoint(frame, point, relative, relativePoint, x, y)
    local p, r, rp, px, py = frame:GetPoint(1)
    return frame:GetNumPoints() == 1 and p == point and r == relative and rp == relativePoint
        and math.abs((px or 0) - x) < 0.01 and math.abs((py or 0) - y) < 0.01
end

-- Edges the window never takes: the top (RXP's step list), and the bottom while the pinned step boxes sit there (both
-- would run along the same width). A side edge the boxes use stays open: it reaches over the screen's whole height, so
-- the two are put at different heights.
local function Skip()
    local skip = { TOP = true }
    if K.BoxesEdge() == "BOTTOM" then skip.BOTTOM = true end
    return skip
end

local function DockOptions(c)
    return { gap = K.BOX_GAP, tab = TAB_ACTIVE_H, fromTop = true, c = c, skip = Skip() }
end

-- Is `widget` the group window, with the guide skin running? (Docked or not: a drop can switch docking on or off.)
local function Tracked(widget)
    return ns.db ~= nil and ns.db.guide ~= nil and widget == Current() and K.Wanted() and _G.RXPFrame ~= nil
end

-- ... and with docking on?
local function Dockable(widget)
    return Tracked(widget) and ns.db.guide.dockParty ~= false
end

local function Locked(frame)
    return InCombatLockdown() and frame.IsProtected and frame:IsProtected() and true or false
end

local function Corner(frame)
    local x, y = frame:GetLeft(), frame:GetTop()
    if x and y and ns.CanAccess(x) and ns.CanAccess(y) then return x, y end
end

-- Is there room on the screen for the window on `edge` of the guide window? (Unknown geometry counts as room.)
local function Fits(frame, f, edge)
    local wl, wr, wb = f:GetLeft(), f:GetRight(), f:GetBottom()
    local sl, sr, sb = UIParent:GetLeft() or 0, UIParent:GetRight(), UIParent:GetBottom() or 0
    if not (wl and wr and wb and sr and ns.CanAccess(wl) and ns.CanAccess(wr) and ns.CanAccess(wb)) then return true end
    local fs, bs, us = f:GetEffectiveScale(), frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local gap = K.BOX_GAP * bs
    if edge == "RIGHT" then return wr * fs + gap + frame:GetWidth() * bs <= sr * us end
    if edge == "LEFT" then return wl * fs - gap - frame:GetWidth() * bs >= sl * us end
    return wb * fs - gap - (frame:GetHeight() + TAB_ACTIVE_H) * bs >= sb * us
end

-- The edge the window takes: the saved one, unless the step boxes sit there or the screen has no room beside it; then
-- the next one in ORDER. The saved edge stays the user's choice (the window goes back when there is room again).
local function UseEdge(frame, f, saved, skip)
    local first
    for _, edge in ipairs(ORDER[saved]) do
        if not skip[edge] then
            first = first or edge
            if Fits(frame, f, edge) then return edge end
        end
    end
    return first or saved
end

-- Docking off (or the skin off): the window must not stay anchored to the guide window, or it keeps following it and
-- RXP saves that anchor ("RXPFrame") at logout. It is held at the same place on the screen instead.
local function Unpin(widget)
    local frame = widget and widget.frame
    if not (frame and frame:GetNumPoints() > 0) then return end
    local _, relative = frame:GetPoint(1)
    if relative ~= _G.RXPFrame or relative == nil then return end
    local x, y = Corner(frame)
    if not x then return end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    S.unpins = S.unpins + 1
end

-- Puts a frame on its edge of the guide window (guide.partyEdge, guide.partyAlong): the group window, or the placeholder
-- of Placement.lua. True when it was moved (or counted as placed).
local function PlaceFrame(frame)
    local f, g = _G.RXPFrame, ns.db and ns.db.guide
    if not (f and g) then return false end
    if not EDGES[g.partyEdge] then -- unknown or the top edge (allowed before): right of the window, top aligned
        g.partyEdge, g.partyAlong = "RIGHT", 0
    end
    local opts = DockOptions()
    local edge = UseEdge(frame, f, g.partyEdge, opts.skip)
    local saved = tonumber(g.partyAlong) or 0
    if (edge == "BOTTOM") ~= (g.partyEdge == "BOTTOM") then saved = 0 end -- the distance runs the other way there
    local along = K.ClampAlong(f, frame, edge, saved, opts)
    local point, rpoint, x, y = K.EdgeAnchor(frame, f, nil, edge, along, opts)
    if SamePoint(frame, point, f, rpoint, x, y) then return false end
    frame:ClearAllPoints()
    frame:SetPoint(point, f, rpoint, x, y)
    S.placed = S.placed + 1
    return true
end

-- Puts the window on its edge. Not while the user is moving or sizing it (it snaps when the mouse is released). With
-- docking off it is only freed from the guide window.
local function Place(widget)
    if S.dragging or S.sizing then return end
    if not Dockable(widget) then
        if widget == Current() then Unpin(widget) end
        return
    end
    local frame = widget.frame
    if Locked(frame) then
        S.placeQueued = true -- redone when combat ends
        return
    end
    PlaceFrame(frame)
end

-- A frame was dropped (RXP moved it freely with StartMoving). Next to an edge of the guide window (DOCK_RANGE) it
-- docks there: edge and distance along it are kept and docking is switched on. Farther away docking is switched off
-- and the frame stays where it was left (RXP saved that place on the same mouse up). A click without a move (a tab)
-- changes nothing. Returns true when it docked, false when it was left free, nil when nothing was decided.
local function DropFrame(frame, moved)
    local g = ns.db and ns.db.guide
    if not g then return nil end
    if not moved then
        if g.dockParty ~= false then PlaceFrame(frame) end
        return nil
    end
    local edge, along, near = K.DropSpot(frame, DockOptions(K.Context(g)))
    if not edge then return nil end
    S.drops = S.drops + 1
    if near and near <= DOCK_RANGE then
        g.dockParty = true
        g.partyEdge = edge
        g.partyAlong = math.floor(along + 0.5)
        PlaceFrame(frame)
        return true
    elseif g.dockParty ~= false then
        g.dockParty = false
        S.undocks = S.undocks + 1
    end
    return false
end

-- The group window was dropped.
local function Drop(widget, moved)
    if not Tracked(widget) then return end
    local frame = widget.frame
    if Locked(frame) then return end
    if not moved then
        Place(widget)
        return
    end
    DropFrame(frame, true)
end

-- While a frame is dragged near an edge (DOCK_RANGE), an accent line on that edge shows where it will dock.
local function DockLine(frame, opts)
    local ok, edge, _, near = pcall(K.DropSpot, frame, opts)
    if ok and edge and near and near <= DOCK_RANGE then
        pcall(K.UpdateEdgeLine, frame, opts)
    else
        K.HideEdgeLine()
    end
end

local driver = CreateFrame("Frame")

local function DragStart(widget)
    if not Tracked(widget) then return end
    S.dragging = widget
    local x, y = Corner(widget.frame)
    S.dragFrom = x and { x, y } or nil
    local opts = DockOptions(K.Context(ns.db.guide))
    -- while the window is dragged near an edge, an accent line on that edge shows where it will dock
    driver:SetScript("OnUpdate", function()
        local dragged = S.dragging
        if not dragged then return end
        if not dragged.frame:IsShown() then -- the window went away while it was dragged: no mouse up will come
            S.dragging = nil
            driver:SetScript("OnUpdate", nil)
            K.HideEdgeLine()
            return
        end
        DockLine(dragged.frame, opts)
    end)
end

local function DragStop(widget)
    if S.dragging ~= widget then return end
    S.dragging = nil
    driver:SetScript("OnUpdate", nil)
    K.HideEdgeLine()
    local moved = true -- no start point to compare: treat it as a move
    local from = S.dragFrom
    S.dragFrom = nil
    local x, y = Corner(widget.frame)
    if from and x then moved = math.abs(x - from[1]) >= MOVED or math.abs(y - from[2]) >= MOVED end
    local ok, err = pcall(Drop, widget, moved)
    if not ok then Report(err) end
end

-- RXP starts the move on the window and on each tab and saves the place on mouse up (SaveFrameStatus); our hooks run
-- after its scripts. A tab's right button opens RXP's menu instead of moving.
local function HookDrag(region, widget)
    local d = P(region)
    if d.dragHooked then return end
    d.dragHooked = true
    region:HookScript("OnMouseDown", function(_, button)
        if button ~= "RightButton" then DragStart(widget) end
    end)
    region:HookScript("OnMouseUp", function() DragStop(widget) end)
end

-- RXP moves the window with its tabs, so a click counts only when the window stayed where it was. Measured in OnMouseUp,
-- before the docking snaps it, or in OnClick when that comes first.
local function HookHeader(tab, widget)
    local d = P(tab)
    if d.clickHooked then return end
    d.clickHooked = true
    local function Moved()
        local x, y = Corner(widget.frame)
        if not (x and d.pressX) then return false end
        return math.abs(x - d.pressX) >= MOVED or math.abs(y - d.pressY) >= MOVED
    end
    tab:HookScript("OnMouseDown", function()
        d.pressX, d.pressY = Corner(widget.frame)
        d.moved = nil
    end)
    tab:HookScript("OnMouseUp", function() d.moved = Moved() end)
    tab:HookScript("OnClick", function(_, button)
        if button == "RightButton" or not P(widget).skinned then return end
        local moved = d.moved
        if moved == nil then moved = Moved() end
        if moved then return end
        local ok, err = pcall(OpenPlayers, widget, tab)
        if not ok then Report(err) end
    end)
end

-- ---------------------------------------------------------------------------------------------------------------
-- Height

local function ActiveContainer(widget)
    local containers = widget.playerContainers
    return type(containers) == "table" and widget.activeTab ~= nil and containers[widget.activeTab] or nil
end

-- The group window as high as the steps on show (not while the grip is held; the report keeps its own size).
local function FitHeight(widget)
    if S.sizing or S.fitting or widget ~= Current() or not P(widget).skinned then return end
    local container = ActiveContainer(widget)
    local content = type(container) == "table" and container.content
    if not (content and widget.frame and type(widget.SetHeight) == "function") or Locked(widget.frame) then return end
    local height = content:GetHeight()
    if not (height and height > 0) then return end
    local want = math.max(math.ceil(height) + CHROME_H, MIN_H)
    if math.abs(widget.frame:GetHeight() - want) < 0.5 then return end
    S.fitting = true
    local ok, err = pcall(widget.SetHeight, widget, want)
    S.fitting = false
    if not ok then Report(err) end
end

-- RXP's scroll frame lays its steps out again on its own (next frame, when its bar comes or goes). It is recycled by
-- AceGUI, so the hook asks each time whether it is the one on show.
local function HookContainer(container)
    if type(container) ~= "table" or type(container.LayoutFinished) ~= "function" then return end
    local d = P(container)
    if d.hooked then return end
    d.hooked = true
    hooksecurefunc(container, "LayoutFinished", function()
        local widget = Current()
        if widget and ActiveContainer(widget) == container then FitHeight(widget) end
    end)
end

-- ---------------------------------------------------------------------------------------------------------------
-- Skin and restore

local function ForItems(widget, fn)
    local containers = widget.playerContainers
    if type(containers) ~= "table" then return end
    for _, container in pairs(containers) do
        local children = type(container) == "table" and container.children
        if type(children) == "table" then
            for i = 1, #children do fn(children[i]) end
        end
    end
end

local function ForCards(fn)
    local rxp = ns.Rxp()
    local tracker = rxp and rxp.tracker
    local ui = type(tracker) == "table" and tracker.ui
    if type(ui) ~= "table" then return end
    for _, trackerUi in pairs(ui) do
        local sections = type(trackerUi) == "table" and trackerUi.reportSections
        if type(sections) == "table" then
            for i = 1, #sections do fn(sections[i]) end
        end
    end
end

local function Skin(widget)
    local g = ns.db.guide
    local frame = widget.frame
    if not frame then return end
    local c = K.Context(g)
    local changed = false

    MuteBackdrop(frame, true)
    local box = K.Box(frame)
    if not frame.rxpBackground or frame.rxpBackground:IsShown() then
        K.PaintBox(box, c.bgR, c.bgG, c.bgB, c.alpha, c.border and 1 or nil, 1, 1, 0.08)
    else
        K.PaintBox(box) -- RXP's "Hide background": nothing of the window is drawn
    end
    if SkinFooter(widget, c) then changed = true end
    SkinClose(widget, c)
    SkinSizer(widget, c)

    for _, tab in pairs(widget.tabButtons or {}) do
        HookHeader(tab, widget) -- before HookDrag: its OnMouseUp docks the window
        HookDrag(tab, widget)
    end
    SkinHeader(widget, c)
    if IsReport(widget) then
        ForCards(function(card) SkinCard(card, c) end)
    else
        ForItems(widget, function(item)
            if type(item) == "table" and SkinItem(item, c) then changed = true end
        end)
        for _, container in pairs(widget.playerContainers or {}) do HookContainer(container) end
    end

    P(widget).skinned = true
    S.skinned = true
    S.skins = S.skins + 1
    if changed and widget.RefreshActiveContent then pcall(widget.RefreshActiveContent, widget) end
    FitHeight(widget)
    Place(widget)
end

local function Release(widget)
    local frame = widget.frame
    local d = pd[widget]
    if not (frame and d and d.skinned) then return end
    d.skinned = false
    MuteBackdrop(frame, false)
    K.PaintBox(K.Box(frame))
    RestoreFooter(widget)
    RestoreClose(widget)
    RestoreSizer(widget)
end

-- RXP's tab row again: its own SetTabs shows, chains and measures the tabs.
local function RestoreTabs(widget)
    local players = Players(widget)
    if #players > 0 and type(widget.SetTabs) == "function" then widget:SetTabs(players, widget.activeTab) end
end

local function RestoreAll()
    S.applying = true
    for widget in pairs(widgets) do pcall(Release, widget) end
    for tab in pairs(tabs) do pcall(ReleaseTab, tab) end
    for widget in pairs(widgets) do pcall(RestoreTabs, widget) end
    for item in pairs(items) do pcall(ReleaseItem, item) end
    for card in pairs(cards) do pcall(ReleaseCard, card) end
    S.skinned = false
    local party = Current()
    if party then pcall(Unpin, party) end -- without our skin nothing keeps it on the guide window
    -- RXP paints its own look again: its theme update recolours everything it owns
    local rxp = ns.Rxp()
    if rxp then
        if type(rxp.v2) == "table" and type(rxp.v2.UpdateActiveStepTheme) == "function" then
            pcall(rxp.v2.UpdateActiveStepTheme, rxp.v2)
        end
        local tracker = rxp.tracker
        if type(tracker) == "table" and tracker.reportFrame and type(tracker.UpdateTheme) == "function" then
            pcall(tracker.UpdateTheme, tracker)
        end
    end
    S.applying = false
end

local function Apply(widget)
    if S.applying or not (ns.db and ns.db.guide) then return end
    if K.Wanted() then
        S.applying = true
        local ok, err = pcall(Skin, widget)
        S.applying = false
        if not ok then Report(err) end
    elseif S.skinned then
        local ok, err = pcall(RestoreAll)
        S.applying = false
        if not ok then Report(err) end
    end
end

-- ---------------------------------------------------------------------------------------------------------------
-- Hooks: RXP's methods, never replaced

local function HookWidget(widget)
    local d = P(widget)
    if d.hooked then return end
    d.hooked = true
    widgets[widget] = true
    if type(widget.SetTabs) == "function" then -- first: the skin pass below reads the order
        hooksecurefunc(widget, "SetTabs", function(_, players)
            if type(players) ~= "table" then return end
            d.order = {}
            for i = 1, #players do d.order[i] = players[i] end
        end)
    end
    if type(widget.RefreshActiveContent) == "function" then
        hooksecurefunc(widget, "RefreshActiveContent", function() FitHeight(widget) end)
    end
    -- the instance's own copies of the widget methods (RXP copies them into each widget table)
    for _, name in ipairs({ "UpdateSubTheme", "SetTabs", "SetActiveTab" }) do
        if type(widget[name]) == "function" then
            hooksecurefunc(widget, name, function() Apply(widget) end)
        end
    end
    if type(widget.ApplyStatus) == "function" then
        hooksecurefunc(widget, "ApplyStatus", function()
            if S.applying then return end
            FitHeight(widget)
            pcall(Place, widget) -- RXP put its saved place back (or the centre)
        end)
    end
    if widget.frame then
        HookDrag(widget.frame, widget)
        -- RXP fits the height to the steps (FitToActiveContent): the place along the edge is clamped again
        widget.frame:HookScript("OnSizeChanged", function()
            if not S.applying then pcall(Place, widget) end
        end)
        widget.frame:HookScript("OnHide", function() -- the list goes with its window, a held grip gets no mouse up
            S.sizing = false
            if S.menuOwner == widget then
                S.menuOwner = nil
                ns.Kit.CloseMenu()
            end
        end)
    end
    if widget.sizer then
        widget.sizer:HookScript("OnMouseDown", function() S.sizing = true end)
        widget.sizer:HookScript("OnMouseUp", function() -- sizing re-anchors the frame on the screen (BS-15): dock again
            S.sizing = false
            if S.applying then return end
            -- the new width wraps the steps anew, then the height follows them
            if widget == Current() and P(widget).skinned and widget.RefreshActiveContent then
                pcall(widget.RefreshActiveContent, widget)
            end
            pcall(Place, widget)
        end)
    end
end

-- Hooks the group window and the report as soon as they exist, then applies the skin to every widget we know.
local function Sync()
    local party, report = Current(), ReportWindow()
    if party then HookWidget(party) end
    if report then HookWidget(report) end
    for widget in pairs(widgets) do Apply(widget) end
end

local function HookMethod(target, name)
    if S.hooks[target] and S.hooks[target][name] then return end
    if type(target) == "table" and type(target[name]) == "function" then
        S.hooks[target] = S.hooks[target] or {}
        S.hooks[target][name] = true
        hooksecurefunc(target, name, Sync)
    end
end

local function InstallHooks()
    local rxp = ns.Rxp()
    if not rxp then return end
    local v2 = rxp.v2
    if type(v2) == "table" then
        -- creation, new steps, tabs, theme changes, and the release of the window when the group is gone
        for _, name in ipairs({ "GetActivePartyStepsFrame", "RenderActivePartyStepsFrame", "RefreshActivePartyTabs",
            "UpdateActiveStepTheme", "HideUnusedActiveStepFrames" }) do
            HookMethod(v2, name)
        end
    end
    local tracker = rxp.tracker
    if type(tracker) == "table" then
        for _, name in ipairs({ "CreateGui", "ShowReport", "UpdateReport", "UpdateTheme" }) do HookMethod(tracker, name) end
    end
    -- RXP puts a saved place back with LoadFramePosition (creation, profile change, reset): docked, it is overridden
    local settings = rxp.settings
    if type(settings) == "table" and not (S.hooks[settings] and S.hooks[settings].LoadFramePosition)
        and type(settings.LoadFramePosition) == "function" then
        S.hooks[settings] = S.hooks[settings] or {}
        S.hooks[settings].LoadFramePosition = true
        hooksecurefunc(settings, "LoadFramePosition", function(_, name, frame)
            if name == PARTY_NAME and type(frame) == "table" and frame.frame and not S.applying then
                FitHeight(frame)
                pcall(Place, frame)
            end
        end)
    end
end

-- A move that was held back in combat (a protected frame) is done afterwards.
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function()
    if not S.placeQueued then return end
    S.placeQueued = false
    local widget = Current()
    if widget then pcall(Place, widget) end
end)

-- Debug line of /brxp guide.
local function Describe()
    local g = ns.db and ns.db.guide
    local party = Current()
    local frame = party and party.frame
    local point, relative, rpoint, x, y
    if frame and frame:GetNumPoints() > 0 then
        point, relative, rpoint, x, y = frame:GetPoint(1)
    end
    return ("party: window %s skinned %s dock %s (edge %s along %s) placed %d dropped %d undocked %d unpinned %d skins %d  anchor %s"):format(
        party and (frame:IsShown() and "shown" or "hidden") or "none", tostring(S.skinned),
        tostring(g and g.dockParty), tostring(g and g.partyEdge), tostring(g and g.partyAlong), S.placed, S.drops, S.undocks, S.unpins,
        S.skins, point and ("%s %s %s %.0f %.0f"):format(tostring(point),
            relative and relative.GetName and tostring(relative:GetName()) or "-", tostring(rpoint), x or 0, y or 0) or "-")
end

-- What Placement.lua shares: the docking rules for any frame (its placeholder of the group window) and their constants.
ns.PartySkin = { HeaderArrow = function(tab) return P(tab).arrow end, state = S, Sync = Sync, Place = Place, Describe = Describe, driver = driver,
    PlaceFrame = PlaceFrame, DropFrame = DropFrame, DockLine = DockLine, DockOptions = DockOptions, Current = Current,
    TAB_H = TAB_ACTIVE_H, MOVED = MOVED, DOCK_RANGE = DOCK_RANGE, NAME = PARTY_NAME }

ns.OnLoaded(function()
    InstallHooks()
    Sync()
end)

ns.RegisterRefresh(function()
    InstallHooks() -- retried: RXP may not have had its tables ready yet
    Sync()
end)
