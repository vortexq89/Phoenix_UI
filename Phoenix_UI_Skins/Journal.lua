local _, ns = ...
local Skin, W, Theme = ns.Skin, ns.Widgets, ns.Theme
local M = ns:GetModule("Skins")
local D = M.D

--[[ Adventure Guide, skins plan window 14: dungeons and raids as plain tiles (their picture in a thin frame), bosses, loot and
    search results as Phoenix rows, and the pages of a boss light on the window's own card instead of brown on parchment: the
    game writes them anew at every click, so the ink is turned after each of its own steps. The path at the top is a field
    (Controls.lua). A dungeon's painting stands in a thin line without the torn frame around it; journeys, suggestions, item sets
    and the Traveler's Log are cards and rows, what is done in the log with the accent at its left. Dungeon pictures, boss
    portraits, loot icons, ribbons and chests stay the game's.
    Live both ways with its Skins switch, repainted on theme change (kit rows / cards). ]]

local function on() return M:IsEnabled() and M.db.journal and true or false end
local function dressed() return on() and M.OwnLook() end

-- a dungeon or raid to open: its picture, a thin frame, the accent under the mouse
local tiles = setmetatable({}, { __mode = "k" })
local function paintTile(b)
    local t = tiles[b]
    Skin:Border(t, t.over and "accent.primary" or "border.strong")
end
local function tile(b, isOn)
    local art = isOn and dressed()
    if not (art or tiles[b]) then return end
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }) do M.KeepHidden(b[get](b), art) end
    local t = tiles[b]
    if not t then
        t = CreateFrame("Frame", nil, b)
        t.isPhoenix = true
        t:SetPoint("TOPLEFT", 2, -2); t:SetPoint("BOTTOMRIGHT", -2, 2)
        t:SetFrameLevel(b:GetFrameLevel())
        tiles[b] = t
        b:HookScript("OnEnter", function(self) tiles[self].over = true; paintTile(self) end)
        b:HookScript("OnLeave", function(self) tiles[self].over = false; paintTile(self) end)
    end
    t:SetShown(art)
    if art then paintTile(b) end
end

local function boss(row, isOn)
    local art = isOn and dressed()
    M.KeepHidden(row:GetNormalTexture(), art); M.KeepHidden(row:GetPushedTexture(), art)
    M.KitRow(row, isOn, { alpha = 0.6 })
end
local function loot(row, isOn)
    local art = isOn and dressed()
    M.KeepHidden(row.bossTexture, art); M.KeepHidden(row.bosslessTexture, art)
    M.KitRow(row, isOn, { alpha = 0.6 })
    if art then M.Words(row) end
end
local function plain(row, isOn) M.KitRow(row, isOn, { alpha = 0.4 }) end
local function filter(row, isOn) M.KitPage(row, isOn, on) end
local function set(row, isOn) -- (an item set: its name keeps the colour of its quality)
    plain(row, isOn)
    if isOn and dressed() and row.ItemLevel then
        Skin:Face(row.ItemLevel)
        row.ItemLevel:SetTextColor(Theme:Color("text.secondary"))
    end
end

-- An activity of the Traveler's Log: its parchment strip becomes a row. The game writes black on what is done and white on the
-- rest, with every change.
local function activity(row, isOn)
    local art = isOn and dressed()
    local strip, over = row:GetNormalTexture(), row:GetHighlightTexture()
    if not (strip and over) then return end
    M.KeepHidden(strip, art); M.KeepHidden(over, art)
    local done = art and (D.artName(strip) or ""):find("activities-complete", 1, true) ~= nil
    M.KitRow(row, art, { alpha = 0.6, bar = done })
    local text = row.TextContainer
    if art and text then
        M.KeepInk(text.NameText, dressed); M.KeepInk(text.ConditionsText, dressed, "text.secondary")
    end
end
-- A journey to open: a card (the great pictures, delves and hunts, stay as they are).
local function journey(row, isOn)
    local art = isOn and dressed()
    if type(row.GetNormalTexture) ~= "function" then return end -- (a heading between them)
    local face = row:GetNormalTexture()
    if face and (D.artName(face) or ""):find("renown-button", 1, true) then M.KitRow(row, art, { alpha = 1 }) end
end

M.JOURNAL_LISTS = { { { "instanceSelect", "ScrollBox" }, tile }, { { "encounter", "info", "BossesScrollBox" }, boss },
    { { "encounter", "info", "LootContainer", "ScrollBox" }, loot }, { { "searchResults", "ScrollBox" }, plain },
    { { "MonthlyActivitiesFrame", "ScrollBox" }, activity }, { { "MonthlyActivitiesFrame", "FilterList", "ScrollBox" }, filter },
    { { "JourneysFrame", "JourneysList" }, journey }, { { "LootJournalItems", "ItemSetsFrame", "ScrollBox" }, set } }

---------------------------------------------------------------- the pages of a boss
-- A chapter that folds (an ability, a phase): its brown strip becomes a row, its words turn light.
local function chapter(h, art)
    local b = h.button
    if type(b) ~= "table" then return end
    for _, r in ipairs({ b:GetRegions() }) do
        if r:GetObjectType() == "Texture" and r ~= b.abilityIcon then M.KeepHidden(r, art) end
    end
    M.KeepHidden(h.descriptionBG, art); M.KeepHidden(h.descriptionBGBottom, art)
    M.KitRow(b, art, { alpha = 0.8 })
    if not art then return end
    for _, k in ipairs({ "title", "expandedIcon" }) do
        if b[k] then M.Word(b[k]); b[k]:SetTextColor(Theme:Color(h.expanded and "text.primary" or "text.secondary")) end
    end
end
-- A painting of the game's that has something painted around it (a torn, gilded frame; parchment): ours is the painting alone, in
-- a thin frame. make(p): where it stands and which part of the sheet it is, asked once.
local paintings = setmetatable({}, { __mode = "k" }) -- [their picture] = ours
local function painting(page, theirs, art, make)
    local p = theirs and paintings[theirs]
    if not theirs or not (art or p) then return end
    M.KeepHidden(theirs, art)
    if not p then
        p = CreateFrame("Frame", nil, page)
        p.isPhoenix = true
        p:SetFrameLevel(page:GetFrameLevel())
        p.picture = W.Texture(p, "BACKGROUND", 2)
        p.picture:SetAllPoints()
        make(p)
        paintings[theirs] = p
    end
    p:SetShown(art)
    if art then Skin:Border(p, "border.strong") end
    return art and p
end
-- a dungeon's, with a dark band under its name and a shade behind the way to its map
local INSIDE = { 36 / 512, 356 / 512, 47 / 512, 292 / 512 } -- (left, right, top, bottom)
local function story(page, art)
    local theirs = page and page.loreBG
    local p = painting(page, theirs, art, function(p)
        p:SetPoint("TOPLEFT", theirs, "TOPLEFT", 36, -46); p:SetPoint("BOTTOMRIGHT", theirs, "BOTTOMRIGHT", -34, 44)
        p.picture:SetTexCoord(unpack(INSIDE))
        p.band = W.Texture(p, "BACKGROUND", 3)
        p.band:SetPoint("TOPLEFT"); p.band:SetPoint("TOPRIGHT"); p.band:SetHeight(42)
        p.foot = W.Texture(p, "BACKGROUND", 3)
        p.foot:SetPoint("BOTTOMLEFT"); p.foot:SetPoint("BOTTOMRIGHT"); p.foot:SetHeight(56)
        hooksecurefunc(theirs, "SetTexture", function(_, file) p.picture:SetTexture(file) end)
    end)
    local map = page and page.mapButton -- (its own shade is wider than the painting)
    for _, r in ipairs(map and { map:GetRegions() } or {}) do
        if D.is(r, "Texture") and r:GetDrawLayer() == "BACKGROUND" then M.KeepHidden(r, art) end
    end
    if not p then return end
    p.picture:SetTexture(theirs:GetTexture())
    W.Color(p.band, "bg.base", 0.72)
    Skin:Gradient(p.foot, "VERTICAL", "bg.base", "bg.base", 0.85, 0)
end
-- the way back into the game, for who was away for long: a mage, on parchment
local MAGE = { 52, 250, 45, 270 } -- (left, right, top, bottom, in the units of the picture)
local function tutorial(page, art)
    local theirs
    for _, r in ipairs(page and { page:GetRegions() } or {}) do
        if D.is(r, "Texture") and D.artName(r) == "adventureguide-tutorial-rpe" then theirs = r end
    end
    local info = theirs and C_Texture.GetAtlasInfo("adventureguide-tutorial-rpe")
    if not (info and info.file) then return end
    painting(page, theirs, art, function(p)
        local l, r, t, b = unpack(MAGE)
        local x, y = info.leftTexCoord, info.topTexCoord
        local w, h = (info.rightTexCoord - x) / info.width, (info.bottomTexCoord - y) / info.height
        p:SetPoint("TOPLEFT", theirs, "TOPLEFT", l, -t); p:SetSize(r - l, b - t)
        p.picture:SetTexture(info.file)
        p.picture:SetTexCoord(x + l * w, x + r * w, y + t * h, y + b * h)
    end)
end

local paged = false
function M:JournalPages()
    local ej = _G.EncounterJournal
    local e = ej and ej.encounter
    local info = e and e.info
    local art = dressed()
    if not info or not (art or paged) then return end
    paged = art
    for _, r in ipairs({ info:GetRegions() }) do -- the book, and the shadows of its headings
        if r:GetObjectType() == "Texture" and r ~= info.difficultyIcon then M.KeepHidden(r, art) end
    end
    if e.instance then M.KeepHidden(e.instance.titleBG, art); story(e.instance, art) end
    for _, k in ipairs({ "bg", "evergreenBg" }) do M.KeepHidden(ej.instanceSelect[k], art) end
    for _, h in pairs(e.usedHeaders or {}) do chapter(h, art) end
    for _, h in pairs(e.overviewFrame and e.overviewFrame.overviews or {}) do chapter(h, art) end
    if not art then return end
    for _, k in ipairs({ "encounterTitle", "instanceTitle" }) do
        if info[k] then M.Word(info[k]); info[k]:SetTextColor(Theme:Color("text.primary")) end
    end
    for _, k in ipairs({ "overviewScroll", "detailsScroll" }) do if info[k] then M.Words(info[k]) end end
    if e.instance then M.Words(e.instance) end
end

-- What a page shows (overview, loot, abilities, model), as tabs at its side: a plate, the open one on the accent.
local sides = setmetatable({}, { __mode = "k" })
local function sideTabs(info, art)
    for _, k in ipairs({ "overviewTab", "lootTab", "bossTab", "modelTab" }) do
        local tab = info[k]
        local h = tab and sides[tab]
        if tab and (art or h) then
            for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
                M.KeepHidden(tab[get](tab), art)
            end
            if not h then
                h = CreateFrame("Frame", nil, tab)
                h.isPhoenix = true
                h:SetPoint("TOPLEFT", 10, -4); h:SetPoint("BOTTOMRIGHT", 2, 4)
                h:SetFrameLevel(tab:GetFrameLevel())
                h.line = W.Texture(h, "ARTWORK", 2)
                h.line:SetPoint("TOPRIGHT", -1, -8); h.line:SetPoint("BOTTOMRIGHT", -1, 8); h.line:SetWidth(2)
                sides[tab] = h
            end
            h:SetShown(art)
            if art then
                local open = tab.selected ~= nil and tab.selected:IsShown()
                Skin:Panel(h, open and "raised" or "base", { border = open and "border.strong" or "border.subtle", sub = M.D.SUB.control })
                h.line:SetShown(open)
                W.Color(h.line, "accent.primary")
            end
        end
    end
end

-- a round picture held by an iron clasp (a dungeon, the creatures of a boss): a thin ring, in the accent under the mouse
local medals = setmetatable({}, { __mode = "k" })
local function medal(b, art)
    local face = b and (b.icon or b.creature)
    if not face or not (art or medals[b]) then return end
    M.KeepHidden(b:GetNormalTexture(), art); M.KeepHidden(b:GetHighlightTexture(), art)
    local ring = M.Ring(b, face, art)
    if medals[b] then return end
    medals[b] = true
    ring:SetFrameLevel(b:GetFrameLevel()) -- (one lower, and the creature's stage lies over it)
    ring:SetPoint("TOPLEFT", face, "TOPLEFT", -2, 2); ring:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", 2, -2)
    b:HookScript("OnEnter", function() M.LightRing(face, true) end)
    b:HookScript("OnLeave", function() M.LightRing(face, false) end)
end

function M:SkinJournal()
    local ej = _G.EncounterJournal
    if not ej then return end
    local isOn = on()
    for _, entry in ipairs(self.JOURNAL_LISTS) do M.KitScrollBox(M.FramePath(ej, entry[1]), on, entry[2]) end
    M.KitCard(M.FramePath(ej, { "encounter", "info" }), isOn, "sunken", false)
    local suggest = _G.EncounterJournalSuggestFrame
    if suggest then
        for i = 1, 3 do M.KitCard(rawget(suggest, "Suggestion" .. i), isOn, "raised", i == 1) end
    end
    local log = ej.MonthlyActivitiesFrame
    if log then
        M.KitCard(log.FilterList, dressed(), "sunken", false)
        M.KitCard(log.ThresholdContainer, dressed(), "sunken", false)
    end
    local tut = M.FramePath(ej, { "TutorialsFrame", "Contents" })
    M.KitCard(tut, dressed(), "raised", false)
    tutorial(tut, dressed())
    self:JournalPages()
    local info = ej.encounter and ej.encounter.info
    if not info then return end
    sideTabs(info, dressed())
    medal(info.instanceButton, dressed()) -- the way back to the dungeon
    for _, b in ipairs(info.creatureButtons or {}) do medal(b, dressed()) end
end

local journalHooked
-- the game's own steps that write a page
local WRITES = { "EncounterJournal_DisplayInstance", "EncounterJournal_DisplayEncounter", "EncounterJournal_ToggleHeaders",
    "EncounterJournal_SetTab" }
function M:SetupJournal()
    self:SkinJournal()
    local root = _G.EncounterJournal
    if journalHooked or not root then return end
    journalHooked = true
    root:HookScript("OnShow", function() M:SkinJournal() end)
    for _, fn in ipairs(WRITES) do
        if _G[fn] then hooksecurefunc(fn, function() if dressed() then M:SkinJournal() end end) end
    end
end
M.SETUPS[#M.SETUPS + 1] = "SetupJournal"
M.RESKINS[#M.RESKINS + 1] = "SkinJournal"
