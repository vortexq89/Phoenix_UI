local _, ns = ...
local Skin, W, Theme, Media = ns.Skin, ns.Widgets, ns.Theme, ns.Media
local M = ns:GetModule("Skins")

--[[ Blizzard's own windows in Phoenix's look (title style "Phoenix"). One walk over a window finds what every window of the
    game is made of and swaps the look of it: metal frames, marble, stone and gold filigree fade out, insets become cards, and
    the controls (Controls.lua) wear Phoenix's own; gold rings and icon frames turn grey. The walk goes by the names of the
    game's shared art (Art.lua) and templates, so a window needs no list of its own, and a page Blizzard loads later is dressed
    when it shows. Blizzard's frames, sizes, places and clicks stay as they are: art is faded with alpha (recorded), ours sits on
    child frames. tools/windows.py builds these windows offline and draws them. Off again: M.Undress gives every piece back. ]]

local windows = setmetatable({}, { __mode = "k" }) -- [window] = { on, list = { undo functions } }
local walked = setmetatable({}, { __mode = "k" })  -- [their object] = the window it was dressed for
local known = setmetatable({}, { __mode = "k" })   -- [their control] = the same, once it is clear what it is

local D = M.D
local artName, piece, is = D.artName, D.piece, D.is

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
function M.Word(fs, bare, gold) -- gold: another colour than the theme's own for what the game writes in gold
    Skin:Face(fs)
    if bare == "ink" then return end
    local r, g, b = fs:GetTextColor()
    if not r or ns.Secret.IsSecret(r) then return end
    if Skin.IsGold(r, g, b) then
        fs:SetTextColor(Theme:Color(gold or "text.primary"))
    elseif bare and dark(r, g, b) then
        local _, size = fs:GetFont()
        fs:SetTextColor(Theme:Color((size or 0) >= HEADING and "text.primary" or "text.secondary"))
    end
end
-- Words the game colours again with every page it turns: ours follow each time, while live() says their window is dressed.
local inked = setmetatable({}, { __mode = "k" })
function M.KeepInk(fs, live, gold)
    if type(fs) ~= "table" or inked[fs] then return end
    inked[fs] = true
    local busy = false
    local function again()
        if busy or not live() then return end
        busy = true
        M.Word(fs, true, gold)
        busy = false
    end
    hooksecurefunc(fs, "SetTextColor", again)
    again()
end
-- A page of the game's rich text: every kind of line has a font of its own (and a colour, light where the paper is gone).
local TAGS = { "P", "H1", "H2", "H3" }
local fonts = setmetatable({}, { __mode = "k" }) -- [page] = { [kind of line] = the game's font }
local function page(html, bare)
    local own = fonts[html] or {}
    fonts[html] = own
    for i, tag in ipairs(TAGS) do
        if own[tag] == nil then own[tag] = Skin.PageFont(html, tag) or false end
        if own[tag] then html:SetFontObject(tag, Skin:TwinFont(own[tag])) end
        if bare then html:SetTextColor(tag, Theme:Color(i == 1 and "text.secondary" or "text.primary")) end
    end
end
local function unpage(html)
    for tag, font in pairs(fonts[html] or {}) do if font then html:SetFontObject(tag, font) end end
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
-- (a slot of the bags or the bank is Bags' to dress)
local function isSlot(f) return f.GetContainerSlotID ~= nil or f.UpdateJunkItem ~= nil end
-- (a tooltip inside a window keeps the game's own lines and colours; its look is the Tooltips page's)
local function skipped(window, f, depth)
    return depth > 14 or f.isPhoenix or (f.IsForbidden and f:IsForbidden()) or (M.LEAVE[f] and f ~= window) or is(f, "GameTooltip")
        or isSlot(f)
end
-- What happens to a picture, by the kind of its art (M.ArtKind): each does it and returns the way back. (Controls.lua has more.)
local WEAR = {}
M.WEAR = WEAR
function WEAR.old(r)
    M.KeepHidden(r, true)
    return function() M.KeepHidden(r, false) end
end
-- the same shape in one colour of the theme: gold around something and gold pictures on buttons turn grey, the light on a row
-- (under the pointer, or on the chosen one) takes the accent
local toned = setmetatable({}, { __mode = "k" }) -- [picture] = its colour's token
local function paintTone(r)
    local cr, cg, cb = Theme:Color(toned[r])
    Skin:TintRegion(r, cr, cg, cb, select(4, r:GetVertexColor())) -- (some are half transparent)
end
local function tone(token)
    return function(r)
        local was = r:IsDesaturated()
        toned[r] = token
        r:SetDesaturated(true)
        paintTone(r)
        return function() toned[r] = nil; r:SetDesaturated(was); Skin:Restore(r) end
    end
end
WEAR.gilt, WEAR.light = tone("text.secondary"), tone("accent.primary")
function M:PaintTones() for r in pairs(toned) do paintTone(r) end end
M.RESKINS[#M.RESKINS + 1] = "PaintTones"

-- Looks at a frame's pictures. Each time a page opens: the game gives many of them their art only then, and may give one other
-- art than before (parchment again, once dark pages are off), which must be seen. Returns bare, true from here on if one of them
-- was the paper of dark words.
local worn = setmetatable({}, { __mode = "k" }) -- [picture] = { kind, undo }
local function wear(r, w, kind)
    if w.undo then w.undo() end
    w.kind, w.undo = kind, kind and WEAR[kind](r) or nil
end
local function fade(d, regions, bare)
    for _, r in ipairs(regions) do
        local name = is(r, "Texture") and artName(r)
        local kind = name and M.ArtKind(name)
        local w = worn[r]
        if kind and not w then
            w = {}
            worn[r] = w
            d[#d + 1] = function() wear(r, w); worn[r] = nil end
        end
        if w and name and w.kind ~= kind then wear(r, w, kind) end -- (nothing on it is no news)
        bare = bare or kind == "old" and M.IsPageArt(name)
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
    bare = fade(d, regions, bare)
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
        ring = CreateFrame("Frame", nil, D.host(box))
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
    M.LightRing(face, false)
    return ring
end
function M.LightRing(face, lit) if rings[face] then W.Color(rings[face].line, lit and "accent.primary" or "border.strong") end end

-- Friends and books draw their round picture on the window itself and leave the portrait empty: it moves into the ring too.
local LOOSE = { "battlenet-portrait", "ui-lfr-portrait", "spellbook-icon", "macroframe-icon", "guildcharter-icon" }
local moved = setmetatable({}, { __mode = "k" }) -- [loose picture] = the portrait that shows it, or false
local function moveFace(frame, face, on)
    local loose
    for _, r in ipairs({ frame:GetRegions() }) do
        if is(r, "Texture") and (moved[r] or M.WordIn(artName(r) or "", LOOSE)) then loose = r break end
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
-- M.OVER: a window that darkens the screen behind it with a wash on its own level (sublevel -1): its page goes over that.
local shells = setmetatable({}, { __mode = "k" })
M.UNDER = setmetatable({}, { __mode = "k" })
M.OVER = { HeroTalentsSelectionDialog = 0 }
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
    Skin:Backdrop(s.page, M.db.backdrop, "bg.base", M.OVER[frame:GetName() or ""])
    Skin:Clip(s, s.band)
    Skin:SetCorners(s, { round = round }, 1)
    if s.page ~= s then Skin:SetCorners(s.page, { round = round }, 1) end
    W.Color(s.band, "bg.raised", 0.75)
    W.Color(s.rule, "border.subtle")
    s.rule:SetHeight(Skin.Pixels(s, 1))
end
