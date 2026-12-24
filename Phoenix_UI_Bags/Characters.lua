local _, ns = ...
local L, W, Skin, H = ns.L, ns.Widgets, ns.Skin, ns.Holdings
local M = ns:GetModule("Bags")

--[[ "Your characters": what every character of the account wears, has in its bags and in its bank, and the Warband bank they share
    (Core/Holdings.lua), in the same sections and the same view as your own bags. It is there to look, to find ("who has my
    flasks?", the field searches everybody at once) and to link; nothing can be taken out, so the tiles are plain frames. ]]
local PAD, TOP, FOOT, LIST, STRIP = W.WINDOW.pad, W.WINDOW.top, 34, 186, 34
local COLS, HEIGHT, ROW = 12, 470, 38
local MOST = 240 -- (what a search shows at most)
local win, grid
local who, place, text = nil, "all", "" -- the character (its key, or H.WARBAND), what of it, what is searched for

---------------------------------------------------------------- the things as records (Sections.lua)
local function petOf(link)
    local species = link and link:match("^battlepet:(%d+)")
    if species then return C_PetJournal.GetPetInfoBySpeciesID(tonumber(species)) end
end

-- the name, once the client has loaded it: asked for once, ITEM_DATA_LOAD_RESULT brings it (or never, for an item that is gone)
local asked = {}
local function nameOf(id, link)
    local name = petOf(link) or C_Item.GetItemNameByID(id)
    if not name and not asked[id] then
        asked[id] = true
        C_Item.RequestLoadItemDataByID(id)
    end
    return name
end

local function record(id, link, n)
    local _, petIcon = petOf(link)
    local body = link or "item:" .. id
    local info = { itemID = id, hyperlink = body, stackCount = n, itemName = nameOf(id, link),
        iconFileID = petIcon or C_Item.GetItemIconByID(id), quality = select(3, C_Item.GetItemInfo(body)) or C_Item.GetItemQualityByID(id) }
    local s = { junk = ns.Marks:IsJunk(info) }
    return { bag = "tile", info = info, s = s, quality = info.quality or -1, level = link and C_Item.GetDetailedItemLevelInfo(link) or 0,
        name = info.itemName or "", cat = M:Categorize(nil, info, nil, s) }
end

-- What a character has in these places: gear one by one, the rest one record for all of it. want(id, link): only those (nil: all).
local function things(key, places, want)
    local out, sum, ids = {}, {}, {}
    for _, p in ipairs(places) do
        for id, v in pairs(H:In(key, p)) do
            if type(v) == "table" then
                for _, link in ipairs(v) do if not want or want(id, link) then out[#out + 1] = record(id, link, 1) end end
            elseif not want or want(id) then
                if not sum[id] then ids[#ids + 1] = id end
                sum[id] = (sum[id] or 0) + v
            end
        end
    end
    for _, id in ipairs(ids) do out[#out + 1] = record(id, nil, sum[id]) end
    table.sort(out, function(a, b)
        if a.info.itemID ~= b.info.itemID then return a.info.itemID < b.info.itemID end
        return a.info.hyperlink < b.info.hyperlink
    end)
    return out
end

local function number(list, slots) -- (each tile of the window is one record)
    for _, rec in ipairs(list) do
        slots[#slots + 1] = rec
        rec.slot, rec.order, rec.id = #slots, #slots, "tile:" .. #slots
    end
    return list
end

---------------------------------------------------------------- what is shown
local PLACES = { all = { "bags", "bank" }, worn = { "worn" }, bags = { "bags" }, bank = { "bank" } }

local function ofOne()
    local slots, out = {}, {}
    if who ~= H.WARBAND and place == "all" then
        local worn = number(things(who, PLACES.worn), slots)
        if #worn > 0 then out[1] = { key = "worn", label = L.CHARS_WORN, slots = worn, count = #worn } end
    end
    local rest = number(things(who, who == H.WARBAND and { "bank" } or PLACES[place]), slots)
    for _, sec in ipairs(M:ByCategory(rest)) do out[#out + 1] = sec end
    return slots, out
end

local function everybody()
    local out = H:Characters()
    if H:WarbandSeen() then out[#out + 1] = { key = H.WARBAND, name = L.BAGS_BANK_WARBAND } end
    return out
end

-- a name in the colour of its class
local function tinted(c)
    if not c.class then return c.name end
    return ("|cff%s%s|r"):format(ns.Util.Hex(ns.Util.TextColor(ns.Util.ClassColor(c.class))), c.name)
end

local hits = {} -- [key] = how many different things of a character the search has found
local function found()
    local slots, out, sum, seen, needle = {}, {}, 0, {}, text:lower()
    local function want(id, link)
        local at = link or id
        if seen[at] == nil then seen[at] = (nameOf(id, link) or ""):lower():find(needle, 1, true) ~= nil end
        return seen[at]
    end
    wipe(hits)
    for _, c in ipairs(everybody()) do
        local list = things(c.key, c.key == H.WARBAND and PLACES.bank or H.PLACES, want)
        hits[c.key] = #list
        for _, rec in ipairs(list) do sum = sum + rec.info.stackCount end
        while #list > 0 and #slots + #list > MOST do list[#list] = nil end
        if #list > 0 then out[#out + 1] = { key = c.key, label = tinted(c), slots = number(list, slots), count = hits[c.key] } end
    end
    return slots, out, sum
end

---------------------------------------------------------------- a tile
local function tip(b)
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    if petOf(b.link) then
        BattlePetToolTip_ShowLink(("|H%s|h[%s]|h"):format(b.link, b.name or ""))
    else
        GameTooltip:SetHyperlink(b.link)
        GameTooltip:Show()
    end
end

local function newTile(parent)
    local b = CreateFrame("Button", nil, parent)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.Count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b:SetScript("OnEnter", tip)
    b:SetScript("OnLeave", function() GameTooltip:Hide(); BattlePetTooltip:Hide() end)
    -- the game's own clicks on a link: into the chat, or the dressing room
    b:SetScript("OnClick", function(self) HandleModifiedItemClick((select(2, C_Item.GetItemInfo(self.link)))) end)
    return b
end

local function paintTile(b, rec)
    local info, n = rec.info, rec.info.stackCount
    b.link, b.name = info.hyperlink, info.itemName
    b.icon:SetTexture(info.iconFileID)
    M.SlotFrame(b, b.icon, info.quality, rec.cat == "quest")
    Skin:TextSpec(b.Count, M.db.count, "number")
    Skin:Place(b.Count, b, M.db.count)
    if n > 999 then n = ns.Numbers.Text(n, "short", 1) end -- (four digits are wider than a tile)
    b.Count:SetText(not rec.line and n ~= 1 and n or "")
    local il = ns:Loaded("ItemLevel")
    if il then il.PaintLink(b, not rec.line and info.hyperlink or nil) end
end

---------------------------------------------------------------- the list of characters
-- "today", "yesterday", "5 days ago"
local DAY = 86400
local function ago(t)
    if not t or t == 0 then return "" end
    local now = date("*t")
    local midnight = time() - now.hour * 3600 - now.min * 60 - now.sec
    if t >= midnight then return L.CHARS_TODAY end
    if t >= midnight - DAY then return L.CHARS_YESTERDAY end
    return L.CHARS_DAYS_AGO:format(math.floor((midnight - t) / DAY) + 1)
end
M.Ago = ago

local function paintRow(b)
    local on = text == "" and b.key == who
    b.fill:SetVertexColor(1, 1, 1, on and 0.09 or b.hover and 0.05 or 0)
    Skin:RoundFill(b, b.fill, 5)
    W.Color(b.bar, "accent.primary", on and 1 or 0)
    Skin:Text(b.name, "body", "text.primary", 13)
    Skin:Names(b.name)
    Skin:Text(b.sub, "small", "text.muted", 11)
    Skin:Text(b.hits, "small", "accent.text", 12)
    b:SetAlpha(text ~= "" and hits[b.key] == 0 and 0.4 or 1)
end

function M.PickCharacter(key)
    who = key
    if text ~= "" then win.search:SetValue(""); text = "" end
    win.scroll:SetVerticalScroll(0)
    M:LayoutCharacters()
end

local function forget(c)
    W.Ask({ title = L.CHARS_FORGET, text = L.CHARS_FORGET_ASK:format(c.name), ok = L.CHARS_FORGET, icon = "delete", onOk = function()
        if who == c.key then who = nil end
        local texts = ns:Loaded("DataTexts") -- (its gold is on the data bar's list)
        if texts then texts:ForgetGold(c.key) end
        H:Forget(c.key)
    end })
end

local function newRow()
    local b = CreateFrame("Button", nil, win.list.child)
    b:SetHeight(ROW - 2)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.fill = W.Texture(b, "BACKGROUND", 1)
    b.bar = W.Texture(b, "ARTWORK", 1)
    b.bar:SetPoint("TOPLEFT", 0, -9); b.bar:SetPoint("BOTTOMLEFT", 0, 9); b.bar:SetWidth(2)
    b.hits = W.Text(b, "small", "accent.text", "RIGHT")
    b.hits:SetPoint("RIGHT", -8, 0)
    b.name = W.Text(b, "body", "text.primary")
    b.name:SetPoint("TOPLEFT", 10, -4); b.name:SetPoint("RIGHT", b.hits, "LEFT", -4, 0)
    b.sub = W.Text(b, "small", "text.muted")
    b.sub:SetPoint("BOTTOMLEFT", 10, 4); b.sub:SetPoint("RIGHT", b.hits, "LEFT", -4, 0)
    b:SetScript("OnEnter", function(self)
        self.hover = true
        paintRow(self)
        local c = self.c
        if c.realm then W.ShowTooltip(self, ("%s - %s"):format(c.name, c.realm), not c.me and L.CHARS_ROW_TIP or nil) end
    end)
    b:SetScript("OnLeave", function(self) self.hover = false; paintRow(self); W.HideTooltip() end)
    b:SetScript("OnClick", function(self, button)
        if button == "LeftButton" then M.PickCharacter(self.key) elseif self.c.realm and not self.c.me then forget(self.c) end
    end)
    Skin:Register(b, function(self) if self:IsShown() then paintRow(self) end end)
    return b
end

local function layoutList()
    local list = everybody()
    for i, c in ipairs(list) do
        local b = win.rows[i] or newRow()
        win.rows[i] = b
        b.c, b.key = c, c.key
        b.name:SetText(tinted(c))
        b.sub:SetText(c.realm and ("%s  %s"):format(L.CHARS_LEVEL:format(c.level), ago(c.seen)) or ago(H:WarbandSeen()))
        b.hits:SetText(text ~= "" and hits[c.key] > 0 and hits[c.key] or "")
        b:SetPoint("TOPLEFT", 0, -(i - 1) * ROW); b:SetPoint("RIGHT", win.list.child, "RIGHT", 0, 0)
        b:Show()
        paintRow(b)
    end
    for i = #list + 1, #win.rows do win.rows[i]:Hide() end
    win.list.child:SetHeight(math.max(1, #list * ROW))
    return list
end

---------------------------------------------------------------- layout
local function layoutFoot(list, sum)
    local c
    for _, e in ipairs(list) do if e.key == who then c = e end end
    local searching = text ~= ""
    for _, b in ipairs(win.tabs) do
        b:SetShown(not searching and who ~= H.WARBAND)
        b:SetOn(b.place == place)
    end
    win.heading:SetShown(searching or who == H.WARBAND)
    win.heading:SetText(searching and L.CHARS_SEARCH_ALL or L.BAGS_BANK_WARBAND)
    local seen = c and (c.realm and c.bankSeen or not c.realm and H:WarbandSeen())
    win.seen:SetText(sum and ("%s: %s"):format(L.TOOLTIP_COUNT_ALL, BreakUpLargeNumbers(sum))
        or seen and L.CHARS_BANK_SEEN:format(ago(seen)) or L.CHARS_BANK_NEVER)
    local gold = ns.DB.sv.global.gold
    gold = not searching and type(gold) == "table" and gold[who]
    win.money:SetText(gold and C_CurrencyInfo.GetCoinTextureString(gold) or "")
end

function M:LayoutCharacters()
    if not (win and win:IsShown()) then return end
    local known = false
    for _, c in ipairs(everybody()) do known = known or c.key == who end
    if not known then who = ns.Util.PlayerKey() end
    local slots, sections, sum
    if text ~= "" then slots, sections, sum = found() else slots, sections = ofOne() end
    grid:Forget()
    local width = grid:Draw(slots, sections, COLS, math.huge)
    win:SetSize(PAD + LIST + 14 + width + 8 + PAD, math.min(HEIGHT, M.MostHeight(win)) + TOP + FOOT)
    win.empty:SetShown(#slots == 0)
    win.empty:SetText(text ~= "" and L.CHARS_NO_HIT or L.CHARS_NOTHING)
    layoutFoot(layoutList(), sum)
    win.scroll:UpdateBar()
end

function M:StyleCharacters()
    if not win then return end
    win:SetScale(ns.Util.SafeScale(self.db.scale))
    W.PaintWindow(win, self.db)
    W.Color(win.footRule, "border.subtle"); W.Color(win.fence, "border.subtle")
    Skin:Text(win.heading, "body", "text.primary", 13)
    Skin:Text(win.seen, "small", "text.muted", 12)
    Skin:Text(win.money, "small", "text.primary", 12)
    Skin:Text(win.empty, "body", "text.muted", 13)
end

---------------------------------------------------------------- the window
local pending
local function soon()
    if pending or not (win and win:IsShown()) then return end
    pending = true
    C_Timer.After(0.2, function() pending = nil; M:LayoutCharacters() end)
end

local function buildStrip()
    win.tabs = {}
    local x = PAD + LIST + 14
    for i, t in ipairs({ { "all", L.CHARS_ALL }, { "worn", L.CHARS_WORN }, { "bags", L.BAGS }, { "bank", L.BAGS_BANK_TITLE } }) do
        local b = W:TabButton(win, t[2], 60)
        b.place = t[1]
        b:SetWidth(math.max(60, math.ceil(b.label:GetStringWidth() + 24)))
        b:SetPoint("TOPLEFT", x, -TOP)
        b.onClick = function() place = b.place; win.scroll:SetVerticalScroll(0); M:LayoutCharacters() end
        win.tabs[i] = b
        x = x + b:GetWidth() + 4
    end
    win.heading = W.Text(win, "body", "text.primary")
    win.heading:SetPoint("LEFT", win, "TOPLEFT", PAD + LIST + 14, -TOP - 13)
end

local function build()
    win = CreateFrame("Frame", "PhoenixUI_Characters", UIParent) -- (a name for UISpecialFrames: Escape closes it)
    tinsert(UISpecialFrames, "PhoenixUI_Characters")
    win:SetFrameStrata("HIGH")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:SetMovable(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:SetPoint("CENTER")
    win:Hide()
    W:WindowHead(win, L.CHARS_TITLE)
    win.close.onClick = function() win:Hide() end
    win.search = W:SearchField(win, 220, L.CHARS_SEARCH, function(t)
        text = strtrim(t)
        win.scroll:SetVerticalScroll(0)
        M:LayoutCharacters()
    end)
    win.search:SetHeight(22)
    win.search:SetPoint("RIGHT", win.close, "LEFT", -8, 0)
    win.rows = {}
    win.list = W:Scroll(win)
    win.list:SetPoint("TOPLEFT", PAD, -TOP); win.list:SetPoint("BOTTOMLEFT", PAD, FOOT + 8)
    win.list:SetWidth(LIST - 8)
    win.fence = W.Texture(win, "BORDER", 2)
    win.fence:SetPoint("TOPLEFT", PAD + LIST + 4, -TOP); win.fence:SetPoint("BOTTOMLEFT", PAD + LIST + 4, FOOT + 8)
    Skin:Hairline(win.fence, true)
    win.scroll = W:Scroll(win)
    win.scroll:SetPoint("TOPLEFT", PAD + LIST + 14, -TOP - STRIP); win.scroll:SetPoint("BOTTOMRIGHT", -PAD - 8, FOOT + 8)
    grid = M.NewGrid({ content = win.scroll.child, again = function() M:LayoutCharacters() end, tile = newTile, paint = paintTile,
        lines = 2 })
    win.grid = grid
    buildStrip()
    win.empty = W.Text(win, "body", "text.muted")
    win.empty:SetPoint("TOPLEFT", win.scroll, "TOPLEFT", 0, -6)
    win.footRule = W.Texture(win, "BORDER", 2)
    Skin:Hairline(win.footRule)
    win.footRule:SetPoint("BOTTOMLEFT", PAD, FOOT); win.footRule:SetPoint("BOTTOMRIGHT", -PAD, FOOT)
    win.seen = W.Text(win, "small", "text.muted")
    win.seen:SetPoint("LEFT", win, "BOTTOMLEFT", PAD + LIST + 14, FOOT / 2)
    win.money = W.Text(win, "small", "text.primary", "RIGHT")
    win.money:SetPoint("RIGHT", win, "BOTTOMRIGHT", -PAD - 2, FOOT / 2)
    win:SetScript("OnShow", function()
        H:Write()
        who = who or ns.Util.PlayerKey()
        ns.Events:On("ITEM_DATA_LOAD_RESULT", grid, function(_, _, id) if asked[id] then soon() end end)
        ns.Events:Listen("PUI_HOLDINGS_CHANGED", grid, soon)
        M:LayoutCharacters()
    end)
    win:SetScript("OnHide", function() ns.Events:OffAll(grid) end)
    Skin:Register(win, function() M:StyleCharacters(); M:LayoutCharacters() end)
end

function M:ToggleCharacters()
    if not win then build() end
    if win:IsShown() then win:Hide() else win:Show() end
end
function M:GetCharactersWindow() return win end

-- The settings, live: whether the characters' things are written down, the buttons that open this window, and its looks.
function M:RefreshCharacters()
    local on = self:IsEnabled() and self.db.characters
    H:Keep("bags", on)
    if not win then return end
    if not on then win:Hide() end
    self:StyleCharacters()
    self:LayoutCharacters()
end

-- the button in the head of the bags and the bank
function M.CharactersButton(parent)
    local b = W:IconButton(parent, "groupframes", 22, L.CHARS_TITLE)
    b.onClick = function() M:ToggleCharacters() end
    return b
end
