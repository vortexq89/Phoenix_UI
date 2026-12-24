local _, ns = ...
local Skin, W, Theme = ns.Skin, ns.Widgets, ns.Theme
local M = ns:GetModule("Skins")

--[[ Adventure Guide, skins plan window 14: dungeons and raids as plain tiles (their picture in a thin frame), bosses, loot and
    search results as Phoenix rows, and the pages of a boss light on the window's own card instead of brown on parchment: the
    game writes them anew at every click, so the ink is turned after each of its own steps. The path at the top is a field
    (Controls.lua). Dungeon pictures, boss portraits, loot icons and the Traveler's Log keep the game's art.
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

M.JOURNAL_LISTS = { { { "instanceSelect", "ScrollBox" }, tile }, { { "encounter", "info", "BossesScrollBox" }, boss },
    { { "encounter", "info", "LootContainer", "ScrollBox" }, loot }, { { "searchResults", "ScrollBox" }, plain } }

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
    if e.instance then M.KeepHidden(e.instance.titleBG, art) end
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
                Skin:Panel(h, open and "raised" or "base", { border = open and "border.strong" or "border.subtle" })
                h.line:SetShown(open)
                W.Color(h.line, "accent.primary")
            end
        end
    end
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
    self:JournalPages()
    local info = ej.encounter and ej.encounter.info
    if not info then return end
    sideTabs(info, dressed())
    -- the way back to the dungeon: its picture in a grey ring instead of a brass one
    for _, get in ipairs({ "GetNormalTexture", "GetHighlightTexture" }) do
        local ring = info.instanceButton and info.instanceButton[get](info.instanceButton)
        if ring then
            ring:SetDesaturated(dressed())
            if dressed() then Skin:TintRegion(ring, Theme:Color("text.secondary")) else Skin:Restore(ring) end
        end
    end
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
