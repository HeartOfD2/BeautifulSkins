-- The setup window: skins only, or the navigation too. It comes once by itself, for everybody who has not seen it yet
-- (db.setupSeen, one per account): a few seconds after login, never in combat or in an instance. The pack only loads next to
-- RestedXP, ShortestPathForever or PathLab, so nobody else gets it. Later: Navigation > Targets & route, or /bnav setup.
-- "Skins only" goes on to a list of the other addons' arrows, when there are any (OtherArrows.lua). That page works at once:
-- "Continue" switches the navigation off, so the arrows are there to see, and each switch shows or hides its arrow.
-- Everything else waits for the last button; closing the first page leaves everything as it is.
-- Another pack may add one last page (Setup.AddLast; the overlay map does).
local _, ns = ...
local L = ns.L
local host = ns.host
local Kit, Theme = ns.Kit, ns.Theme

local WIDTH, HEIGHT = 470, 330
local CARD_H = 72
local DELAY = 4 -- seconds after login, combat or a loading screen
local NAME = host.name .. "Setup"

local Setup = {}
ns.Setup = Setup

local win
local draft = {} -- what the window shows, written at the end: on, router, listButton, worldMarker
local last -- { available() -> bool, create(page), refresh(page) }: the page of another pack; it works at once
local arrows = {} -- the arrows found when the window opened: [key] = true

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

-- A choice as a card: mark, title and one or two lines about it.
local function Card(parent, title, text, on)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetHeight(CARD_H)
    function b.chosen() return draft.on == on end
    b.box = Kit.Panel(b, "inputBg", "border", "input")
    b.box:SetSize(16, 16)
    b.box:SetPoint("TOPLEFT", 14, -14)
    b.mark = Kit.Glyph(b.box, "check", 14, "accent")
    b.mark:SetPoint("CENTER")
    b.title = Kit.Text(b, 14, "text")
    b.title:SetPoint("TOPLEFT", b.box, "TOPRIGHT", 12, 1)
    b.title:SetPoint("RIGHT", -12, 0)
    b.title:SetText(title)
    b.text = Kit.Text(b, 12, "textDim")
    b.text:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -5)
    b.text:SetPoint("RIGHT", -12, 0)
    b.text:SetWordWrap(true)
    b.text:SetText(text)
    Theme.Bind(b, function(self, T)
        local chosen = self.chosen()
        Theme.Box(self, T, "control", "border", "button")
        Theme.Edge(self, chosen and T.accent or nil)
        self.mark:SetShown(chosen)
    end)
    b:SetScript("OnClick", function()
        draft.on = on
        Setup.Refresh()
    end)
    return b
end

local function Page(content)
    local page = CreateFrame("Frame", nil, content)
    page:SetPoint("TOPLEFT")
    page:SetPoint("BOTTOMRIGHT", 0, 36)
    page.intro = Kit.Text(page, 12, "textDim")
    page.intro:SetPoint("TOPLEFT", 2, -2)
    page.intro:SetPoint("RIGHT", -2, 0)
    page.intro:SetWordWrap(true)
    return page
end

local function ChoicePage(content)
    local page = Page(content)
    page.intro:SetText(L["Our arrow, the target list and the marker in the world are your choice now. Look and place of the arrow are kept."])
    win.cards = {
        SKINS = Card(page, L["Skins only"], L["Your addons, only prettier. Each one keeps its own arrow, and you choose which of them you see."], false),
        NAVIGATION = Card(page, L["Skins + navigation"],
            L["One arrow for everything, with a target list. Replaces the arrows of the other addons."], true),
    }
    win.cards.SKINS:SetPoint("TOPLEFT", 0, -44)
    win.cards.SKINS:SetPoint("RIGHT")
    win.cards.NAVIGATION:SetPoint("TOPLEFT", win.cards.SKINS, "BOTTOMLEFT", 0, -8)
    win.cards.NAVIGATION:SetPoint("RIGHT")
    page.note = Kit.Text(page, 11, "textDim")
    page.note:SetPoint("BOTTOMLEFT", 2, 4)
    page.note:SetPoint("RIGHT", -2, 0)
    page.note:SetText(L["You can change this at any time: Navigation > Targets & route, or /bnav setup."])
    return page
end

local function NavigationPage(content)
    local page = Page(content)
    page.intro:SetText(L["Three things to choose; everything else is in the options."])
    local function Field(key)
        return function() return draft[key] end, function(value) draft[key] = value end
    end
    local routerGet, routerSet = Field("router")
    local listGet, listSet = Field("listButton")
    local markerGet, markerSet = Field("worldMarker")
    page.rows = {
        Kit.DropdownRow(page, L["Who plans the way"], ns.RouterChoices, routerGet, routerSet),
        Kit.DropdownRow(page, L["Target list button"], ns.ListButtonChoices, listGet, listSet),
        Kit.ToggleRow(page, L["Show a marker at the next waypoint"], markerGet, markerSet),
    }
    local texts = {
        L["Automatic takes ShortestPathForever, else PathLab, else the straight line."],
        L["The button at the arrow opens the list of all your targets."],
        L["A symbol with the distance floats in the world at the place you go to next. The arrow works without it."],
    }
    for i, row in ipairs(page.rows) do
        row:SetHeight(30)
        row:SetPoint("TOPLEFT", 0, -28 - (i - 1) * 66)
        row:SetPoint("RIGHT")
        row.text = Kit.Text(page, 11, "textDim")
        row.text:SetPoint("TOPLEFT", row, "BOTTOMLEFT", 4, -1)
        row.text:SetPoint("RIGHT", -4, 0)
        row.text:SetWordWrap(true)
        row.text:SetText(texts[i])
    end
    return page
end

-- The options window may be open on the same settings.
local function RefreshOptions()
    local options = host.Options
    if options and options.IsShown() then
        local _, form = options.Current()
        if form then form:Refresh() end
    end
end

local function ArrowsPage(content)
    local page = Page(content)
    page.intro:SetText(L["These addons have an arrow of their own. Switch off the ones you do not want to see; the addons keep working."])
    page.rows = {}
    for i, entry in ipairs(ns.OtherArrows.ALL) do
        local key = entry.key
        page.rows[i] = Kit.ToggleRow(page, entry.title, function() return ns.OtherArrows.IsShown(key) end, function(value)
            ns.OtherArrows.SetShown(key, value)
            ns.Nav.OnOptionChanged()
            RefreshOptions()
        end)
        page.rows[i].key = key
    end
    return page
end

-- The rows of the arrows that are there, one below the other.
local function LayoutArrows(page)
    local y = -36
    for _, row in ipairs(page.rows) do
        row:SetShown(arrows[row.key] == true)
        if arrows[row.key] then
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, y)
            row:SetPoint("RIGHT")
            y = y - row.rowHeight - 2
        end
    end
end

-- The page after the choice, or nil: 2 = navigation, 3 = arrows of the other addons.
local function SecondPage()
    if draft.on then return 2 end
    return next(arrows) ~= nil and 3 or nil
end

-- The page after page n, or nil.
local function PageAfter(n)
    local after = n == 1 and SecondPage() or nil
    if not after and n < 4 and last and last.available() then after = 4 end
    return after
end

function Setup.AddLast(page)
    last = page
end

local function Finish()
    if draft.on then
        local nav = ns.db.nav
        nav.router, nav.listButton, nav.worldMarker = draft.router, draft.listButton, draft.worldMarker
    end
    ns.SetNavigation(draft.on)
    win:Hide()
    RefreshOptions()
end

local function Next()
    local after = PageAfter(win.page)
    if after then
        win.page = after
        if after == 3 and ns.NavigationOn() then
            ns.SetNavigation(false)
            RefreshOptions()
        end
        Setup.Refresh()
    else
        Finish()
    end
end

local function Create()
    win = Kit.Window({
        name = NAME, title = L["%s · New: skins and navigation are separate"]:format(host.PACKAGE.title),
        w = WIDTH, h = HEIGHT, minW = WIDTH, minH = HEIGHT, headerHeight = 34, strata = "DIALOG",
        onHide = function(self)
            if self:IsShown() then return end -- the whole interface was hidden, nobody closed it
            ns.db.setupSeen = true
        end,
    })
    win.draft = draft
    win.pages = { ChoicePage(win.content), NavigationPage(win.content), ArrowsPage(win.content) }
    if last then
        win.pages[4] = Page(win.content)
        win.pages[4].rows = {}
        last.create(win.pages[4])
    end
    win.nextButton = Kit.Button(win.content, 120, "", Next, 26, "primary")
    win.nextButton:SetPoint("BOTTOMRIGHT")
    win.backButton = Kit.Button(win.content, 100, L["Back"], function()
        win.page = win.page == 4 and SecondPage() or 1
        Setup.Refresh()
    end, 26)
    win.backButton:SetPoint("RIGHT", win.nextButton, "LEFT", -8, 0)
end

function Setup.Refresh()
    for i, page in ipairs(win.pages) do page:SetShown(i == win.page) end
    for _, card in pairs(win.cards) do Theme.Refresh(card) end
    for i = 2, #win.pages do
        for _, row in ipairs(win.pages[i].rows) do row:Update() end
    end
    LayoutArrows(win.pages[3])
    if win.page == 4 then last.refresh(win.pages[4]) end
    win.backButton:SetShown(win.page > 1)
    win.nextButton:SetLabel(PageAfter(win.page) and L["Continue"] or L["Done"])
end

-- Opens with what is set now.
function Setup.Open()
    if not ns.db then return end
    if not win then Create() end
    local nav = ns.db.nav
    draft.on = ns.NavigationOn()
    draft.router, draft.listButton, draft.worldMarker = nav.router, nav.listButton, nav.worldMarker ~= false
    wipe(arrows)
    for _, entry in ipairs(ns.OtherArrows.List()) do arrows[entry.key] = true end
    win.page = 1
    Setup.Refresh()
    win:Show()
end

function Setup.Close()
    if win then win:Hide() end
end

---------------------------------------------------------------------------
-- Once by itself
---------------------------------------------------------------------------

local watch = CreateFrame("Frame")
local waiting = false

local function Offer()
    waiting = false
    if ns.db.setupSeen then
        watch:UnregisterAllEvents()
    elseif not (InCombatLockdown() or ns.InInstance() or win and win:IsShown()) then
        Setup.Open()
    end
end

local function OfferSoon()
    if waiting or not (ns.db and ns.loggedIn) then return end
    waiting = true
    C_Timer.After(DELAY, Offer)
end

watch:RegisterEvent("PLAYER_REGEN_ENABLED")
watch:RegisterEvent("PLAYER_ENTERING_WORLD")
watch:SetScript("OnEvent", OfferSoon)

local started = false
ns.RegisterRefresh(function() -- the first refresh comes right after login
    if started or not ns.loggedIn then return end
    started = true
    OfferSoon()
end)
