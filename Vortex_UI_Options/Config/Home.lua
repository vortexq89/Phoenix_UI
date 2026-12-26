local _, ns = ...
local L = ns.L
local W, Theme, Skin, Media = ns.Widgets, ns.Theme, ns.Skin, ns.Media
local Config = ns.Config
--[[ Home: who you are and whether all is well, your own player frame in the look you wear, and the themes under it
    (point at one to see it, click to wear it). Below, packed into columns without gaps: this week (Great Vault and
    Mythic+ season), health, one card per sidebar group with a switch for each of its modules, and what's new. ]]
local PAD, GAP, ROW_H, WEEK_H, HERO_H = 45, 14, 34, 132, 176
local THREE_AT, TWO_AT = 980, 640
local STAGE_SCALE = 1.25 -- the frame on Home is a portrait: a little larger than life

-- One module row in a group card: icon, name, the on/off switch; click opens the page.
local function moduleRow(parent, m)
    local c = CreateFrame("Button", nil, parent)
    c:SetHeight(ROW_H)
    c.module = m
    c.bg = W.Texture(c, "BACKGROUND", 0)
    c.bg:SetPoint("TOPLEFT", 6, 0); c.bg:SetPoint("BOTTOMRIGHT", -6, 0)
    c.icon = W.Icon(c, m.icon, 14)
    c.icon:SetPoint("CENTER", c, "LEFT", 23, 0)
    c.label = W.Text(c, "body", "text.primary")
    c.label:SetPoint("LEFT", 40, 0)
    c.label:SetText(L[m.label])
    c.label:SetWordWrap(false)
    c.toggle = W:Toggle(c)
    c.toggle:SetPoint("RIGHT", -16, 0)
    c.toggle.onChange = function(_, v) ns:SetModuleEnabled(m.key, v) end
    c.label:SetPoint("RIGHT", c.toggle, "LEFT", -24, 0)
    c.dot = W:Dot(c, 6) -- only when something is wrong
    c.dot:SetPoint("RIGHT", c.toggle, "LEFT", -10, 0)
    c.sep = W:Separator(c)
    c.sep:SetPoint("TOPLEFT", 16, 0); c.sep:SetPoint("TOPRIGHT", -16, 0)

    function c:Paint()
        local on = m:IsEnabled()
        W.Color(self.bg, "bg.hover", self.hover and 0.9 or 0)
        W.Color(self.icon, on and (self.hover and "accent.primary" or "text.secondary") or "text.muted")
        Skin:Text(self.label, "body", on and "text.primary" or "text.muted")
        local token = (m.state == "errored" and "state.danger") or (m.needsReload and "state.warning")
        self.dot:SetShown(token ~= nil)
        if token then W.Color(self.dot, token) end
        self.toggle:SetValue(m.db.enabled)
    end
    Skin:Register(c, c.Paint)
    c:SetScript("OnEnter", function(self)
        self.hover = true
        self:Paint()
        W.ShowTooltip(self, L[m.label], L[m.desc] .. "\n\n" .. L.SETTINGS_COUNT:format(Config:SettingsOf(m.key)))
    end)
    c:SetScript("OnLeave", function(self) self.hover = false; self:Paint(); W.HideTooltip() end)
    c:SetScript("OnClick", function() PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON); Config:Show(m.key) end)
    return c
end

---------------------------------------------------------------- health and news
local function sideLine(parent, icon)
    local r = CreateFrame("Frame", nil, parent)
    r:SetHeight(22)
    r.icon = W.Icon(r, icon, 13)
    r.icon:SetPoint("LEFT", 0, 0)
    r.text = W.Text(r, "body", "text.secondary")
    r.text:SetPoint("LEFT", r.icon, "RIGHT", 10, 0)
    r.text:SetPoint("RIGHT")
    r.text:SetWordWrap(false)
    function r:Set(text, token)
        self.text:SetText(text)
        W.Color(self.icon, token or "text.muted")
        Skin:Text(self.text, "body", "text.secondary")
    end
    return r
end

-- What is wrong, worst first: { text, token } lines; the banner says the first one, the card all of them.
local function healthReport()
    local errored, reload, on, total = 0, 0, 0, 0
    for _, m in ipairs(ns.moduleList) do
        if m.state == "errored" then errored = errored + 1 end
        if m.needsReload then reload = reload + 1 end
        if not m.locked and not m.hidden then
            total = total + 1
            if m:IsEnabled() then on = on + 1 end
        end
    end
    local bugs = ns.modules.Bugs
    local unique = bugs and bugs:IsEnabled() and bugs:Counts() or 0
    return {
        running = errored > 0 and { L.HOME_HEALTH_ERRORED:format(errored), "state.danger" } or { L.HOME_HEALTH_OK, "state.success" },
        reload = reload > 0 and { L.HOME_HEALTH_RELOAD:format(reload), "state.warning" } or { L.HOME_HEALTH_NO_RELOAD, "state.success" },
        bugs = unique > 0 and { unique == 1 and L.HOME_HEALTH_BUG1 or L.HOME_HEALTH_BUGS:format(unique), "state.warning" }
            or { L.HOME_HEALTH_NO_BUGS, "state.success" },
        combat = InCombatLockdown() and { L.STATUS_COMBAT, "state.warning" } or { L.HOME_HEALTH_COMBAT_OK, "state.success" },
        count = L.MODULES_ON_COUNT:format(on, total),
    }
end

local HEALTH = { { "running", "success" }, { "reload", "reload" }, { "bugs", "bugs" }, { "combat", "lock" } }
local LINE_H, CARD_TOP = 24, 46

local function healthCard(parent)
    local c = W:Card(parent, L.HOME_HEALTH, "success")
    c.lines = {}
    for i, h in ipairs(HEALTH) do
        local line = sideLine(c, h[2])
        line:SetPoint("TOPLEFT", 16, -(CARD_TOP + (i - 1) * LINE_H)); line:SetPoint("TOPRIGHT", -16, -(CARD_TOP + (i - 1) * LINE_H))
        c.lines[i] = line
    end
    c:SetHeight(CARD_TOP + #HEALTH * LINE_H + 12)
    function c:Update(report)
        for i, h in ipairs(HEALTH) do self.lines[i]:Set(unpack(report[h[1]])) end
    end
    return c
end

-- The things most people come for, each one click away.
local START = {
    { label = "HOME_START_MOVE", icon = "movers", open = function() Config:OpenLayout() end },
    { label = "HOME_START_THEME", icon = "palette", open = function() Config:Show("appearance") end },
    { label = "HOME_START_TEXT", icon = "fonts", open = function() Config:Show("fonts") end },
    { label = "HOME_START_HEAL", icon = "groupframes", open = function() Config:Show("GroupFrames") end },
    { label = "HOME_START_SHARE", icon = "profiles", open = function() Config:Show("profiles") end },
    { label = "HOME_START_SETUP", icon = "test", open = function() Config:RunSetupWizard() end },
}
local START_ROW = 38

local function startCard(parent)
    local c = W:Card(parent, L.HOME_START, "search")
    c.links = {}
    for i, s in ipairs(START) do
        local b = W:Button(c, L[s.label], "secondary", s.icon)
        b:SetHeight(32)
        b.onClick = s.open
        c.links[i] = b
    end
    function c:Arrange(width)
        local cols = width >= 760 and 3 or 2
        local w = math.floor((width - 32 - (cols - 1) * 8) / cols)
        for i, b in ipairs(self.links) do
            local col, line = (i - 1) % cols, math.floor((i - 1) / cols)
            b:SetWidth(w)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 16 + col * (w + 8), -(CARD_TOP + 2 + line * START_ROW))
        end
        self:SetHeight(CARD_TOP + 2 + math.ceil(#self.links / cols) * START_ROW + 8)
    end
    return c
end

local function newsCard(parent)
    local c = W:Card(parent, L.HOME_NEW, "bell")
    c.points = W:Points(c, L.WHATS_NEW_BODY)
    c.all = W:Button(c, L.WHATS_NEW_ALL, "ghost", "bell")
    c.all:SetPoint("BOTTOMLEFT", 6, 8)
    c.all.onClick = function() ns.ShowChangelog() end
    function c:Arrange(width)
        self:SetHeight(CARD_TOP + self.points:Place(16, CARD_TOP, width - 32) + 48)
    end
    return c
end

---------------------------------------------------------------- banner
-- A theme as a dot in its own colours: point at it to see the window in it, click to wear it.
local function themeDot(parent, p)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(28, 28)
    b.ring = Skin:Disc(W.Texture(b, "BACKGROUND", 0), 26)
    b.gap = Skin:Disc(W.Texture(b, "BACKGROUND", 1), 22)
    b.fill = Skin:Disc(W.Texture(b, "ARTWORK", 0), 18)
    for _, t in ipairs({ b.ring, b.gap, b.fill }) do t:SetPoint("CENTER") end
    function b:Paint()
        local c = Theme:PresetColors(p.general.preset)
        local top, bottom = c.secondary, c.primary
        self.fill:SetVertexColor(1, 1, 1, 1)
        self.fill:SetGradient("VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], 1), CreateColor(top[1], top[2], top[3], 1))
        self.inUse = Config:CurrentTheme() == p.key
        W.Color(self.ring, "text.primary", self.inUse and 1 or (self.hover and 0.45 or 0))
        W.Color(self.gap, "bg.base", 1)
    end
    Skin:Register(b, b.Paint)
    W.AttachTooltip(b, L[p.label], function(self) return L[p.desc] .. (self.inUse and "" or "\n" .. L.THEME_CARD_TIP) end)
    b:HookScript("OnEnter", function(self) self.hover = true; self:Paint(); Config.Fade:Look(p.general.preset) end)
    b:HookScript("OnLeave", function(self) self.hover = false; self:Paint(); Config.Fade:Look(nil) end)
    b:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        Config:ApplyPreset(p.key)
        Config:SetStatus(L.THEME_IN_USE:format(L[p.label]), "state.success", "presets")
    end)
    return b
end

-- The player's own frame, drawn by the module itself (Previews/UnitFrames.lua) on the light the page previews stand on.
local function buildStage(h)
    local s = CreateFrame("Frame", nil, h)
    s:SetPoint("TOPRIGHT"); s:SetPoint("BOTTOMRIGHT")
    s:SetPoint("LEFT", h, "CENTER", -30, 0)
    s.pool = W.Texture(s, "BACKGROUND", 2, Media.textures.SOFT_GLOW)
    s.pool:SetBlendMode("ADD")
    s.pool:SetPoint("CENTER", 0, -14); s.pool:SetSize(460, 60)
    local m = ns.modules.UnitFrames
    if m and m:IsEnabled() and ns.Previews.kinds.unitframe then
        local box = CreateFrame("Frame", nil, s)
        box:SetScale(STAGE_SCALE)
        box:SetPoint("TOPLEFT", 0, -6); box:SetPoint("BOTTOMRIGHT", 0, 48)
        local pane = ns.Previews:Create("unitframe", box, m, { scope = { unit = "player" }, portrait = true })
        pane:SetPoint("LEFT"); pane:SetPoint("RIGHT")
        s.frame = pane
        -- a click on the frame opens its page
        local hit = CreateFrame("Button", nil, s)
        hit:SetAllPoints(box)
        hit:SetFrameLevel(pane:GetFrameLevel() + 40)
        hit:SetScript("OnClick", function() Config:Show("UnitFrames") end)
        W.AttachTooltip(hit, L[m.label], L.HOME_FRAME_TIP)
    end
    s.dots = {}
    local n = #Config.PRESETS
    for i, p in ipairs(Config.PRESETS) do
        local d = themeDot(s, p)
        d:SetPoint("BOTTOM", s, "BOTTOM", (i - (n + 1) / 2) * 34, 16)
        s.dots[i] = d
    end
    return s
end

local function buildHero(parent)
    local h = CreateFrame("Frame", nil, parent)
    h:SetHeight(HERO_H)
    h.stage = buildStage(h)
    h.hello = W.Text(h, "title", "text.primary")
    h.hello:SetPoint("TOPLEFT", 24, -28); h.hello:SetPoint("RIGHT", h.stage, "LEFT", 0, 0)
    h.hello:SetWordWrap(false)
    h.lamp = W:Dot(h, 8)
    h.lamp:SetPoint("TOPLEFT", 25, -71)
    h.state = W.Text(h, "body", "text.secondary")
    h.state:SetPoint("LEFT", h.lamp, "RIGHT", 9, 0); h.state:SetPoint("RIGHT", h.stage, "LEFT", 0, 0)
    h.state:SetWordWrap(false)
    h.edit = W:Button(h, L.AB_LAYOUT_MODE_BUTTON, "primary", "editmode")
    h.edit:SetPoint("BOTTOMLEFT", 24, 22)
    h.edit.onClick = function() Config:OpenLayout() end
    h.themes = W:Button(h, L.APPEARANCE, "secondary", "theme")
    h.themes:SetPoint("LEFT", h.edit, "RIGHT", 8, 0)
    h.themes.onClick = function() Config:ShowLooks() end
    Skin:Register(h, function(self)
        Skin:Panel(self, "raised", { border = "border.subtle", round = W.Metrics.radius.card, alpha = "section" })
        Skin:Text(self.hello, "title", "text.primary", 24)
        Skin:Text(self.state, "body", "text.secondary")
        local r, g, b = Theme:Color("accent.primary")
        self.stage.pool:SetVertexColor(r, g, b, 0.5)
    end)
    function h:Update(report)
        self.hello:SetText(L.HOME_HELLO:format(UnitName("player") or ""))
        local line = report.running
        for _, key in ipairs({ "running", "reload", "bugs" }) do
            if report[key][2] ~= "state.success" then line = report[key]; break end
        end
        W.Color(self.lamp, line[2])
        self.state:SetText(line[1] .. "  \194\183  " .. report.count)
        self.said = line
        for _, d in ipairs(self.stage.dots) do d:Paint() end
    end
    return h
end

---------------------------------------------------------------- this week (ns.Weekly)
local PIP = 14

local function weekCard(parent)
    local c = W:Card(parent, L.HOME_WEEK, "clock")
    c:SetHeight(WEEK_H)
    c.tracks = {}
    for i, track in ipairs(ns.Weekly.TRACKS) do
        local r = CreateFrame("Frame", nil, c)
        r:SetSize(10, 22)
        r:SetPoint("TOPLEFT", 16, -(CARD_TOP + (i - 1) * 26))
        r:SetPoint("RIGHT", c, "CENTER", 0, 0)
        r.label = W.Text(r, "body", "text.secondary")
        r.label:SetPoint("LEFT")
        r.label:SetWidth(96)
        r.label:SetText(L[track.label])
        r.pips = {}
        for p = 1, 3 do
            local t = Skin:Disc(W.Texture(r, "ARTWORK"), PIP)
            t:SetPoint("LEFT", r.label, "RIGHT", (p - 1) * (PIP + 6), 0)
            r.pips[p] = t
        end
        r.value = W.Text(r, "number", "text.primary")
        r.value:SetPoint("LEFT", r.pips[3], "RIGHT", 12, 0)
        r.value:SetPoint("RIGHT", r, "RIGHT", 0, 0)
        r.value:SetJustifyH("LEFT")
        r.track = track
        c.tracks[i] = r
    end
    c.rating = W.Text(c, "number", "text.primary", "RIGHT")
    c.rating:SetPoint("TOPRIGHT", -16, -CARD_TOP)
    c.ratingLabel = W.Text(c, "small", "text.muted", "RIGHT")
    c.ratingLabel:SetPoint("TOPRIGHT", c.rating, "BOTTOMRIGHT", 0, -4)
    c.ratingLabel:SetText(L.HOME_SEASON_RATING)
    c.runs = W.Text(c, "small", "text.secondary", "RIGHT")
    c.runs:SetPoint("TOPRIGHT", c.ratingLabel, "BOTTOMRIGHT", 0, -10)
    Skin:Register(c.tracks[1], function() -- (an object has one painter, and the card's own paints its panel)
        local self = c
        Skin:Text(self.rating, "number", "text.primary", 26)
        Skin:Text(self.ratingLabel, "small", "text.muted")
        Skin:Text(self.runs, "small", "text.secondary")
        for _, r in ipairs(self.tracks) do
            Skin:Text(r.label, "body", "text.secondary")
            Skin:Text(r.value, "number", "text.primary")
        end
        if self.data then self:Paint(self.data) end
    end)

    -- data: { tracks = { [key] = Weekly:Track() }, season = Weekly:Season() }; sample data for previews works too
    function c:Paint(data)
        self.data = data
        for _, r in ipairs(self.tracks) do
            local t = data.tracks[r.track.key] or { slots = {}, progress = 0, done = 0 }
            for p, pip in ipairs(r.pips) do
                local slot = t.slots[p]
                -- earned: accent; open slot: a visible muted square; no data yet: a faint outline tone
                -- (all three used to be near-black on the card and read as blank squares)
                if slot and slot.done then W.Color(pip, "accent.primary", 1)
                elseif slot then W.Color(pip, "text.muted", 0.45)
                else W.Color(pip, "border.strong", 0.35) end
            end
            local nextSlot = t.slots[t.done + 1]
            if nextSlot then
                r.value:SetFormattedText("%d / %d", math.min(t.progress, nextSlot.threshold), nextSlot.threshold)
                r.value:SetTextColor(Theme:Color("text.primary"))
            elseif #t.slots > 0 then
                r.value:SetText(L.HOME_VAULT_DONE)
                r.value:SetTextColor(Theme:Color("state.success"))
            else
                r.value:SetText("—")
                r.value:SetTextColor(Theme:Color("text.muted"))
            end
        end
        local s = data.season
        self.rating:SetText(s.rating > 0 and BreakUpLargeNumbers(math.floor(s.rating)) or "—")
        local color = s.rating > 0 and C_ChallengeMode.GetDungeonScoreRarityColor(s.rating)
        if color and color.GetRGB then self.rating:SetTextColor(color:GetRGB()) else
            self.rating:SetTextColor(Theme:Color("text.muted")) end
        if s.runs > 0 then
            self.runs:SetText(L.HOME_RUNS_WEEK:format(s.runs) .. "  ·  " .. L.HOME_BEST_WEEK:format(s.best))
        else
            self.runs:SetText(L.HOME_NO_RUNS)
        end
        -- the rating column keeps its own room: the track rows end where it starts (it ran over the World row
        -- in long locales), and a runs line wider than half the card wraps under the rating instead
        local half = math.max(120, (self:GetWidth() or 400) / 2 - 24)
        self.runs:SetWidth(0)
        self.runs:SetWordWrap(true)
        if self.runs:GetUnboundedStringWidth() > half then self.runs:SetWidth(half) end
        local col = math.max(self.rating:GetUnboundedStringWidth(), self.ratingLabel:GetUnboundedStringWidth(),
            math.min(half, self.runs:GetUnboundedStringWidth()))
        for _, r in ipairs(self.tracks) do
            r:SetPoint("RIGHT", self, "RIGHT", -math.floor(col + 36), 0)
        end
    end

    function c:Update()
        local data = { tracks = {}, season = ns.Weekly:Season() }
        for _, track in ipairs(ns.Weekly.TRACKS) do data.tracks[track.key] = ns.Weekly:Track(track) end
        self:Paint(data)
    end
    return c
end


---------------------------------------------------------------- page
local function build(parent)
    local page = CreateFrame("Frame", nil, parent)
    page.scroll = W:Scroll(page)
    page.scroll:SetPoint("TOPLEFT")
    page.scroll:SetPoint("BOTTOMRIGHT", -10, 0)
    local child = page.scroll.child

    page.hero = buildHero(child)
    page.hero:SetPoint("TOPLEFT", PAD, -PAD)
    page.hero:SetPoint("TOPRIGHT", -PAD, -PAD)
    -- Great Vault and Mythic+ only exist on retail (ns.FEATURES)
    if ns:Supports("vault") then
        page.week = weekCard(child)
        local function weekly() if page:IsVisible() then page.week:Update() end end
        ns.Events:On("WEEKLY_REWARDS_UPDATE", page.week, weekly)
        ns.Events:On("CHALLENGE_MODE_MAPS_UPDATE", page.week, weekly)
    end
    page.start = startCard(child)
    page.health = healthCard(child)
    page.news = newsCard(child)

    -- one card per sidebar group, its module rows inside
    page.groupCards, page.cards = {}, {}
    for _, g in ipairs(Config:Groups()) do
        local gc
        for _, key in ipairs(#g.entries > 1 and g.entries or {}) do
            local m = ns.modules[key]
            if m and not m.hidden and not m.locked then
                if not gc then
                    gc = W:Card(child, L[g.label] or g.label, g.icon)
                    gc.rows = {}
                    page.groupCards[#page.groupCards + 1] = gc
                end
                local c = moduleRow(gc, m)
                local n = #gc.rows
                c:SetPoint("TOPLEFT", gc, "TOPLEFT", 0, -(40 + n * ROW_H)); c:SetPoint("TOPRIGHT", gc, "TOPRIGHT", 0, -(40 + n * ROW_H))
                c.sep:SetShown(n > 0)
                gc.rows[n + 1] = c
                gc:SetHeight(40 + (n + 1) * ROW_H + 8)
                page.cards[#page.cards + 1] = c
            end
        end
    end

    function page:Layout()
        local w = self.scroll:GetWidth() - PAD * 2
        if w <= 0 then return end
        self.start:SetPoint("TOPLEFT", child, "TOPLEFT", PAD, -(PAD + HERO_H + GAP))
        self.start:SetWidth(w)
        self.start:Arrange(w)
        local y = PAD + HERO_H + GAP + self.start:GetHeight() + GAP
        local cols = w >= THREE_AT + 160 and 3 or (w >= TWO_AT and 2 or 1) -- two calm columns at the usual size
        local cw = math.floor((w - (cols - 1) * GAP) / cols)
        self.news:Arrange(cw)
        local blocks = { self.health }
        if self.week then
            self.week:SetHeight(cols > 1 and self.health:GetHeight() or WEEK_H) -- side by side, they end on one line
            table.insert(blocks, 1, self.week)
        end
        for _, gc in ipairs(self.groupCards) do blocks[#blocks + 1] = gc end
        blocks[#blocks + 1] = self.news
        -- in order, each into the shortest column: no gaps under short cards
        local colY = {}
        for i = 1, cols do colY[i] = y end
        for _, b in ipairs(blocks) do
            local col = 1
            for i = 2, cols do if colY[i] < colY[col] then col = i end end
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", child, "TOPLEFT", PAD + (col - 1) * (cw + GAP), -colY[col])
            if col == cols then b:SetPoint("TOPRIGHT", child, "TOPRIGHT", -PAD, -colY[col]) else b:SetWidth(cw) end
            colY[col] = colY[col] + b:GetHeight() + GAP
        end
        local bottom = y
        for i = 1, cols do bottom = math.max(bottom, colY[i]) end
        child:SetHeight(bottom - GAP + PAD) -- room under the last card above the footer
        self.scroll:UpdateBar()
    end

    function page:Refresh()
        local report = healthReport()
        self.hero:Update(report)
        self.health:Update(report)
        for _, c in ipairs(self.cards) do c:Paint() end
        if self.week then
            ns.Weekly:Request()
            self.week:Update()
        end
        self:Layout()
        local frame = self.hero.stage.frame
        if frame then frame:Fit(frame:GetWidth()); frame:Redraw() end
    end
    ns.Events:Listen("VUI_THEME_CHANGED", page, function() if page:IsShown() then page:Refresh() end end)
    page.scroll:HookScript("OnSizeChanged", function() page:Layout() end)
    return page
end

Config:RegisterPage("home", build, { label = "HOME", icon = "home" })
