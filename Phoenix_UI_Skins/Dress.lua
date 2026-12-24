local _, ns = ...
local Skin, W, Theme, Media = ns.Skin, ns.Widgets, ns.Theme, ns.Media
local M = ns:GetModule("Skins")

--[[ Blizzard's own windows in Phoenix's look (title style "Phoenix"). One walk over a window finds what every window of the
    game is made of and swaps the look of it: metal frames, marble, stone and gold filigree fade out, insets become cards, and
    the controls (Controls.lua) wear Phoenix's own. The walk goes by the names of the game's shared art and templates, so a
    window needs no list of its own, and a page Blizzard loads later is dressed when it shows. Blizzard's frames, sizes, places
    and clicks stay as they are: art is faded with alpha (recorded), ours sits on child frames. tools/windows.py builds these
    windows offline and draws them. Off again: M.Undress gives every piece back. ]]

-- Parts of the names of the game's ornate art (atlas or file, lower case; "$" at the end: the name ends there). Parchment that
-- carries dark writing (quests, letters, achievement rows) is not in the list: the two belong together.
local OLD = {
    -- windows and insets
    "ui-background-marble", "ui-background-rock", "bluemenu", "ui-frame-", "framegeneral\\ui-frame$", "uiframe-",
    "ui-dialogbox", "dialogframe\\dialogframe-",
    "-nineslice-", "toptilestreaks", "common\\moneyframe", "common-input-border", "options_innerframe", "ui-emptyslot",
    "minimap-trackingborder", "whoframe-columntabs", "cs_helptextures", "shadowoverlay-",
    -- character, dungeons and raids, PvP
    "char-paperdoll", "char-stat", "ui-character-info", "ui-character-charactertab", "character-panel-background",
    "ui-character-reputationbar", "ui-character-skills-barborder", "common-framedivider", "common-insideframe",
    "common-stat-bar-bg", "paperdollsidebartabs", "groupfinder-background", "groupfinder-scrollline",
    "groupfinder-roles-background", "groupfinder-stat-stonebg", "pvpqueue-sidebar-background", "pvpqueue-conquestbar-frame",
    "pvpqueue-background", "pvpqueue-button",
    -- spells, professions
    "spellbook-background", "spellbook-corner-flipbook", "spellbook-item-backplate", "spellbook-item-iconframe", "spellbook-divider",
    "spellbook-list-backplate", "spellbookdivider", "spellbook-page-", "talents-background-bottombar", "talents-background-c60",
    "talents-inner-frame", "talents-divider-left", "talents-divider-right", "talents-square-box", "profession-background-template",
    "professions-background-summarylist", "professions-book-",
    "professions-qualitypane-bg", "professions-skillbar-bg", "professions-skillbar-frame", "common-button-list-collapseexpand",
    "options_listexpand",
    -- trade, mail, merchant, auction house, trainer
    "ui-tradeframe$", "ui-merchant-", "ui-questitemnameframe", "ui-pagebutton-background", "mailitemborder", "ui-mailframebg",
    "ui-mailframe-invoiceline", "auctionhouse-background", "auctionhouse-itemheaderframe", "auctionhouse-selltab",
    "auctionhouse-nav-button", "auctionhouse-rowstripe", "trainertextures", "ui-classtrainer-horizontalbar",
    -- friends, communities, collections, calendar, achievements
    "friends-frame-infobg", "friends-frame-toptexbg", "friends-frame-bottomtexbg", "communities-widebackground",
    "communities-ring-gold", "battlenet-friends-main", "mountjournal-bg", "mountequipment-background", "mountequipment-insetshadow",
    "petlist-button", "questbg-parchment-accessibility4", "calendarframe_", "calendar\\calendarbackground",
    "ui-achievement-header", "ui-achievement-metalborder", "ui-achievement-woodborder",
    "ui-achievement-achievementbackground", "ui-achievement-achievementwatermark", "ui-achievement-parchment$",
    -- guild bank, sockets, item upgrades, tabards, trainers
    "guildvaultbg", "ui-guildbankframe-", "guildbankframe\\corners", "ui-tabnameborder", "ui-itemsocketingframe",
    "ui-itemsocketparchementframe", "ui-goldborder", "itemupgrade_toppanel", "itemupgrade_bottompanel", "itemupgrade_totalcostbar",
    "itemupgrade_fx_framedecor", "tabardframecustomizationframe", "tabardframeouterframe", "charactercreate-labelframe",
    "ui-moneyframe-border", "guildframe\\guildframe$",
    -- the map and the quest log
    "questlog-main-background", "questlog-frame", "questlog_line_scrollbar", "questlog-reward-", "questsharing-questlog-background",
    "questdetailsbackgrounds-accessibility_dark", "campaign-questlog-lorebackground-accessibility4",
    "campaign-questlog-lorebottomshadow", "mapcornershadow",
    -- dressing room, housing
    "dressingroom-sideframe", "housing-basic-panel-background", "housing-dashboard-divider", "catalog-main-divider",
    "catalog-corbel" }
-- the same words in art that means something: it stays
local KEEP = { "icon", "checkmark", "star", "arrow", "role", "highlight", "honor", "pullside", "racebg" }
-- of the list above, what dark writing stood on: the writing turns light with it
local PAPER = { "ui-achievement-parchment", "ui-achievement-achievementbackground", "questbg-parchment-accessibility4",
    "professions-book-" }
M.OLD_ART, M.KEEP_ART = OLD, KEEP

local windows = setmetatable({}, { __mode = "k" }) -- [window] = { on, list = { undo functions } }
local walked = setmetatable({}, { __mode = "k" })  -- [their object] = the window it was dressed for
local known = setmetatable({}, { __mode = "k" })   -- [their control] = the same, once it is clear what it is

-- small tools, shared with Controls.lua and the window files
local D = {}
M.D = D

function D.artName(tex)
    local a = tex.GetAtlas and tex:GetAtlas()
    if type(a) == "string" and a ~= "" then return a:lower() end
    local f = tex.GetTextureFilePath and tex:GetTextureFilePath()
    return type(f) == "string" and f:lower() or nil
end
local artName = D.artName

-- the word of a list that is part of the name
local function wordIn(name, list)
    for _, w in ipairs(list) do
        if w:sub(-1) == "$" then
            if name:sub(1 - #w) == w:sub(1, -2) then return w end
        elseif name:find(w, 1, true) then
            return w
        end
    end
end
local judged = {} -- [art name] = true | false: a window has thousands of pictures and few names
function M.IsOldArt(name)
    if name == nil then return false end
    local old = judged[name]
    if old == nil then
        local word = wordIn(name, OLD)
        -- ("spellbook-item-iconframe" is old art although it says icon)
        old = word ~= nil and not wordIn((name:match("([^\\/]+)$") or name):gsub(word:gsub("%p", "%%%0"), ""), KEEP)
        judged[name] = old
    end
    return old
end

function D.piece(t, k) local v = t[k]; return type(v) == "table" and v.GetObjectType ~= nil and v or nil end
function D.is(o, kind) return o ~= nil and o:GetObjectType() == kind end
local piece, is = D.piece, D.is

---------------------------------------------------------------- out of sight
-- (for as long as its window is dressed)
function M.KeepHidden(region, on) if on then Skin:KeepHidden(region) else Skin:Restore(region) end end
-- The washes of plain colour a frame lays over its own art: without the art they are a black hole.
function M.HideWash(frame, on)
    for _, r in ipairs({ frame:GetRegions() }) do
        if is(r, "Texture") and artName(r) == nil then M.KeepHidden(r, on) end
    end
end
-- d: the window's list of undo functions
function D.hide(d, region)
    if not region then return end
    M.KeepHidden(region, true)
    d[#d + 1] = function() M.KeepHidden(region, false) end
end

---------------------------------------------------------------- words
-- Texts take Phoenix's face at their own size; the game's gold becomes the theme's text colour, and dark ink turns light where
-- its paper is gone (bare). A colour the game sets later (declined, offline, a friend) stays the game's.
local HEADING = 15 -- (from this size on, words are a title)
local function dark(r, g, b) return 0.3 * r + 0.59 * g + 0.11 * b < 0.35 end
function M.Word(fs, bare)
    Skin:Face(fs)
    if bare == "ink" then return end
    local r, g, b = fs:GetTextColor()
    if not r or ns.Secret.IsSecret(r) then return end
    if Skin.IsGold(r, g, b) then
        fs:SetTextColor(Theme:Color("text.primary"))
    elseif bare and dark(r, g, b) then
        local _, size = fs:GetFont()
        fs:SetTextColor(Theme:Color((size or 0) >= HEADING and "text.primary" or "text.secondary"))
    end
end
-- A page of the game's rich text: every kind of line has a font of its own (and a colour, light where the paper is gone).
local TAGS = { "P", "H1", "H2", "H3" }
local fonts = setmetatable({}, { __mode = "k" }) -- [page] = { [kind of line] = the game's font }
local function page(html, bare)
    local own = fonts[html] or {}
    fonts[html] = own
    for i, tag in ipairs(TAGS) do
        own[tag] = own[tag] or html:GetFontObject(tag)
        if own[tag] then html:SetFontObject(tag, Skin:TwinFont(own[tag])) end
        if bare then html:SetTextColor(tag, Theme:Color(i == 1 and "text.secondary" or "text.primary")) end
    end
end
local function unpage(html)
    for tag, font in pairs(fonts[html] or {}) do html:SetFontObject(tag, font) end
    fonts[html] = nil
end
-- The same for every text in a frame whose paper is gone, after the game wrote it anew.
function M.Words(f, depth)
    depth = depth or 0
    if f.isPhoenix or depth > 8 or (f.IsForbidden and f:IsForbidden()) then return end
    if is(f, "SimpleHTML") then page(f, true) return end
    for _, r in ipairs({ f:GetRegions() }) do if is(r, "FontString") then M.Word(r, true) end end
    for _, c in ipairs({ f:GetChildren() }) do M.Words(c, depth + 1) end
end

local function text(d, fs, bare)
    if not Skin:IsSkinned(fs) then M.Word(fs, bare) end -- (a window's own file may have been here before)
    d[#d + 1] = function() Skin:Restore(fs) end
end
-- the words of a button, in each of its states; a colour the game gave them by hand stays
local LIGHT = { "text.primary", "text.primary", "text.disabled" }
local function label(d, button, bare)
    local own, fs = button:GetNormalFontObject(), button:GetFontString()
    if not own then return false end
    local r, g, b, a = fs:GetTextColor()
    local r1, g1, b1 = own:GetTextColor()
    Skin:ButtonFonts(button, nil, bare and dark(r1, g1, b1) and LIGHT or nil)
    local byHand = math.abs(r - r1) + math.abs(g - g1) + math.abs(b - b1) > 0.03
    if byHand and not Skin.IsGold(r, g, b) and not (bare and dark(r, g, b)) then fs:SetTextColor(r, g, b, a) end
    d[#d + 1] = function()
        Skin:RestoreButtonFonts(button)
        if byHand then fs:SetTextColor(r, g, b, a) end
    end
    return true
end

---------------------------------------------------------------- the walk
local walk
-- a list makes its rows, and a book its pages, as they are needed: what is new is dressed when the game lays them out
local lists = setmetatable({}, { __mode = "k" })
local function list(window, d, box, depth, bare)
    if lists[box] then return end
    if type(box.ForEachFrame) == "function" and type(box.Update) == "function" then
        lists[box] = true
        hooksecurefunc(box, "Update", function(self)
            if not windows[window].on then return end
            self:ForEachFrame(function(row) if walked[row] ~= window then walk(window, d, row, depth + 1, bare) end end)
        end)
    elseif type(box.DisplayViewsForCurrentPage) == "function" then
        lists[box] = true
        hooksecurefunc(box, "DisplayViewsForCurrentPage", function(self)
            if windows[window].on then walk(window, d, self, depth, bare) end
        end)
    end
end

local WORDS = { button = true, tab = true, head = true } -- controls that write their words themselves
-- Frames in a window that are not walked (the map's own picture with its pins), and lists whose words mean something by their
-- colour (a quest's difficulty): those take our face and keep the game's ink.
M.LEAVE, M.INK = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local function skipped(window, f, depth)
    return depth > 14 or f.isPhoenix or (f.IsForbidden and f:IsForbidden()) or (M.LEAVE[f] and f ~= window)
end
-- Fades the old art among a frame's pictures. Each time a page opens: the game gives many of them their art only then, and may
-- give one other art than before (parchment again, once dark pages are off), which must be seen. Returns bare, true from here
-- on if it was the paper of dark words.
local function fade(window, d, regions, bare)
    for _, r in ipairs(regions) do
        if is(r, "Texture") then
            local name, faded = artName(r), walked[r] == window
            local old = M.IsOldArt(name)
            if old and not faded then
                walked[r] = window
                D.hide(d, r)
                bare = bare or wordIn(name, PAPER) ~= nil
            elseif faded and not old then
                walked[r] = nil
                M.KeepHidden(r, false)
            end
        end
    end
    return bare
end
function walk(window, d, f, depth, bare)
    if skipped(window, f, depth) then return end
    if M.INK[f] then bare = "ink" end
    local new = walked[f] ~= window
    local control = f ~= window and known[f] ~= window and M.ControlOf(f) or nil -- (some get their art when they first show)
    if control == "keep" then return end
    local regions = { f:GetRegions() }
    bare = fade(window, d, regions, bare)
    if control then known[f] = window; M.CONTROLS[control](d, f) end
    if new then
        walked[f] = window
        local own = D.BUTTONS[f:GetObjectType()] and f:GetFontString() or nil
        if own and (WORDS[control or ""] or label(d, f, bare)) then walked[own] = window end
        if is(f, "EditBox") then text(d, f, bare) end
        if is(f, "SimpleHTML") then
            page(f, bare)
            d[#d + 1] = function() unpage(f) end
            return -- (its words are its own lines)
        end
        for _, r in ipairs(regions) do
            if is(r, "FontString") and walked[r] ~= window then text(d, r, bare) end
        end
        list(window, d, f, depth, bare)
    end
    for _, c in ipairs({ f:GetChildren() }) do walk(window, d, c, depth + 1, bare) end
end

-- One part of a dressed window again: what a list made anew.
function M.DressPart(window, part)
    local rec = windows[window]
    if rec and rec.on and part and not InCombatLockdown() then walk(window, rec, part, 1, rec.bare or false) end
end

-- true for a picture of paper that dark writing stands on
function M.IsPaper(region) return is(region, "Texture") and (artName(region) or ""):find("parchment", 1, true) ~= nil end

-- Dresses a window, or what is new in it since the last time. bare: its own page was paper and is gone.
function M.Dress(window, bare)
    local rec = windows[window]
    if not rec then rec = {}; windows[window] = rec end
    rec.on = true
    if bare ~= nil then rec.bare = bare end
    if InCombatLockdown() then -- (secure buttons may be among its children: what is new waits for the end of the fight)
        ns.Combat:Run(rec, function() if rec.on and window:IsShown() then M.Dress(window) end end)
        return
    end
    walk(window, rec, window, 0, rec.bare or false)
    if not rec.hooked then
        rec.hooked = true
        window:HookScript("OnShow", function(self)
            if not windows[self].on then return end
            M.Dress(self)
            C_Timer.After(0, function() if windows[self].on and self:IsShown() then M.Dress(self) end end) -- (pages filled as they open)
        end)
    end
end

function M.IsDressed(window) return windows[window] ~= nil and windows[window].on == true end

function M.Undress(window)
    local rec = windows[window]
    if not (rec and rec.on) then return end
    rec.on = false
    for i = #rec, 1, -1 do rec[i](); rec[i] = nil end
    for _, set in ipairs({ walked, known }) do
        for o, w in pairs(set) do if w == window then set[o] = nil end end
    end
end

---------------------------------------------------------------- the window itself
-- A thin ring around a round picture of the game's, on a disc of the window's own tone (its metal ring is gone). bare: the disc
-- is the window's (Shell).
local rings = setmetatable({}, { __mode = "k" }) -- [picture] = our ring
function M.Ring(box, face, on, bare)
    local ring = face and rings[face]
    if not (on and face) then if ring then ring:Hide() end return end
    if not ring then
        ring = CreateFrame("Frame", nil, box)
        ring.isPhoenix = true
        ring:SetPoint("TOPLEFT", face, "TOPLEFT", -1, 3); ring:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", 1, 1)
        ring:SetFrameLevel(math.max(0, box:GetFrameLevel() - 1))
        ring.back = W.Texture(ring, "BACKGROUND", 0, Media.textures.MASK_CIRCLE)
        ring.back:SetAllPoints()
        ring.line = W.Texture(ring, "BACKGROUND", 1, Media.textures.RING_CIRCLE)
        ring.line:SetPoint("TOPLEFT", -1, 1); ring.line:SetPoint("BOTTOMRIGHT", 1, -1)
        rings[face] = ring
    end
    ring:Show()
    ring.back:SetShown(not bare)
    W.Color(ring.back, "bg.base")
    W.Color(ring.line, "border.strong")
end

-- Friends and books draw their round picture on the window itself and leave the portrait empty: it moves into the ring too.
local LOOSE = { "battlenet-portrait", "ui-lfr-portrait", "spellbook-icon", "macroframe-icon", "guildcharter-icon" }
local moved = setmetatable({}, { __mode = "k" }) -- [loose picture] = the portrait that shows it, or false
local function moveFace(frame, face, on)
    local loose
    for _, r in ipairs({ frame:GetRegions() }) do
        if is(r, "Texture") and (moved[r] or wordIn(artName(r) or "", LOOSE)) then loose = r break end
    end
    if not loose or not on and not moved[loose] then return end
    if moved[loose] == nil then
        hooksecurefunc(loose, "SetTexture", function(self, file) if moved[self] then moved[self]:SetTexture(file) end end)
    end
    moved[loose] = on and face
    face:SetTexture(on and loose:GetTexture() or nil)
    M.KeepHidden(loose, on)
end

-- The shell: one rounded panel with a title band, and the portrait in a ring of its own.
-- M.UNDER: a window whose frame lies over what it holds (the map's), and the frame its page belongs on.
local shells = setmetatable({}, { __mode = "k" })
M.UNDER = setmetatable({}, { __mode = "k" })
function M.Shell(frame, on, band)
    local s = shells[frame]
    local box = piece(frame, "PortraitContainer")
    local face = box and piece(box, "portrait")
    if face then moveFace(frame, face, on) end
    if not on then
        if s then
            s:Hide()
            if s.page ~= s then s.page:Hide() end
            if face then M.Ring(box, face, false) end
        end
        return
    end
    if not s then
        s = CreateFrame("Frame", nil, frame)
        s.isPhoenix = true
        s:SetAllPoints()
        s:SetFrameLevel(frame:GetFrameLevel())
        s.page = s
        if M.UNDER[frame] then
            s.page = CreateFrame("Frame", nil, M.UNDER[frame])
            s.page.isPhoenix = true
            s.page:SetAllPoints()
            s.page:SetFrameLevel(M.UNDER[frame]:GetFrameLevel())
        end
        s.band = W.Texture(s, "BACKGROUND", 2)
        s.band:SetPoint("TOPLEFT"); s.band:SetPoint("TOPRIGHT"); s.band:SetHeight(23)
        s.rule = W.Texture(s, "BACKGROUND", 3)
        s.rule:SetPoint("TOPLEFT", s.band, "BOTTOMLEFT"); s.rule:SetPoint("TOPRIGHT", s.band, "BOTTOMRIGHT")
        if face then -- (over the window's own edge and under every picture that may stand there)
            s.disc = W.Texture(s, "ARTWORK", -8, Media.textures.MASK_CIRCLE)
            s.disc:SetPoint("TOPLEFT", face, "TOPLEFT", -1, 3); s.disc:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", 1, 1)
        end
        shells[frame] = s
    end
    s:Show(); s.page:Show()
    s.band:SetShown(band); s.rule:SetShown(band)
    if face then
        local round = band and box:IsShown()
        M.Ring(box, face, round, true)
        s.disc:SetShown(round)
        W.Color(s.disc, "bg.base")
    end
    local round = Skin:CornerOf()
    Skin:BorderSpec(s, M.db.border, "border.strong")
    Skin:Backdrop(s.page, M.db.backdrop, "bg.base")
    Skin:Clip(s, s.band)
    Skin:SetCorners(s, { round = round }, 1)
    if s.page ~= s then Skin:SetCorners(s.page, { round = round }, 1) end
    W.Color(s.band, "bg.raised", 0.75)
    W.Color(s.rule, "border.subtle")
    s.rule:SetHeight(Skin.Pixels(s, 1))
end
