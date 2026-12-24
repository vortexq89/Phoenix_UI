local _, ns = ...
local L, W, Skin, Marks = ns.L, ns.Widgets, ns.Skin, ns.Marks

--[[ The Phoenix bag window (every Bags "view" but "blizzard"): one window for the backpack, the bags and the reagent bag, with
    search, clean-up, sections by category (Sections.lua, Grid.lua), gold and currencies. While something is dragged its foot
    offers two places to drop it: a new category, and "keep" (Core/Marks.lua). Opened and closed by Blizzard's own bag calls: we
    post-hook them and follow whether Blizzard's bag frames are open, so keybinds, the bag bar, vendors, mail and the bank keep working.

    Safety: Blizzard's bag frames (each ContainerFrame, the combined backpack and their holder) are tucked away by parenting them
    to a hidden frame of ours; they are never moved, hidden or written to. Sorting is C_Container.SortBags; categories only change
    where buttons are drawn, never where items sit. S17: an optional bag bar beside the title shows the equipped bags (icon, the
    game's item tooltip); hovering one dims every slot of the other bags. ]]
local M = ns:GetModule("Bags")

local win, grid
local PAD, TOP, FOOT = W.WINDOW.pad, W.WINDOW.top, 34

function M.AtMerchant() return MerchantFrame and MerchantFrame:IsShown() or false end

---------------------------------------------------------------- the foot: free slots, currencies, gold; places to drop
local function freeCount()
    local free = 0
    for _, bag in ipairs(M.BagList()) do free = free + (C_Container.GetContainerNumFreeSlots(bag) or 0) end
    return free
end

function M:UpdateFooter()
    if not win then return end
    local db = self.db
    local parts = {}
    if db.currencies then
        for i = 1, 3 do
            local c = C_CurrencyInfo.GetBackpackCurrencyInfo(i)
            if c and c.iconFileID then
                parts[#parts + 1] = ("|T%d:12:12|t %s"):format(c.iconFileID, BreakUpLargeNumbers(c.quantity or 0))
            end
        end
    end
    win.currencies:SetText(table.concat(parts, "   "))
    win.money:SetText(db.footer and C_CurrencyInfo.GetCoinTextureString(GetMoney()) or "")
    win.free:SetText(db.freeCount and L.BAGS_FREE:format(freeCount()) or "")
end

-- A box in the foot that takes what the pointer carries. onDrop(itemID)
local function dropBox(icon, text, onDrop)
    local b = CreateFrame("Button", nil, win)
    b:SetHeight(24)
    b:SetFrameLevel(win:GetFrameLevel() + 4)
    b.icon = W.Icon(b, icon, 13, "accent.primary")
    b.icon:SetPoint("LEFT", 8, 0)
    b.text = W.Text(b, "small", "text.primary")
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0); b.text:SetPoint("RIGHT", -6, 0)
    b.text:SetText(text)
    local function take()
        local id = M.Carried()
        ClearCursor()
        if id then onDrop(id) end
    end
    b:SetScript("OnReceiveDrag", take)
    b:SetScript("OnClick", take)
    b:Hide()
    Skin:Register(b, function(self)
        Skin:Panel(self, "raised", { border = "accent.primary", round = W.EUI.radius.control })
        Skin:Text(self.text, "small", "text.primary", 11)
    end)
    return b
end

-- Asks for a name; the item, when there is one, moves in.
function M:AskCategory(itemID)
    return W.Ask({ title = L.BAGS_NEW_CATEGORY, text = L.BAGS_NEW_CATEGORY_ASK, ok = L.BAGS_NEW_CATEGORY_OK, icon = "add", input = "",
        onOk = function(name)
            local key = M:AddCategory(name)
            if key and itemID then M:Place(itemID, key) end
        end })
end

local function keepItem(itemID)
    Marks:Set(itemID, "keep")
    ns:Print(L.MARK_KEPT, select(2, C_Item.GetItemInfo(itemID)) or "")
end

-- What the pointer carries changed: the foot offers its places, the headings light up.
local function onCursor()
    if not (win and win:IsShown()) then return end
    local carried = M.Carried() ~= nil
    win.addBox:SetShown(carried and M:InCategories())
    win.keepBox:SetShown(carried)
    for _, r in ipairs({ win.free, win.currencies, win.money }) do r:SetShown(not carried) end
    grid:PaintHeads()
end

---------------------------------------------------------------- layout
-- Slots the pool was last laid out for, so a closed window is warmed again only when the bags changed size.
local warmed
local function slotTotal()
    local n = 0
    for _, bag in ipairs(M.BagList()) do n = n + (C_Container.GetContainerNumSlots(bag) or 0) end
    return n
end

-- the tallest a window of ours may get: most of the screen, in its own units
function M.MostHeight(frame)
    return UIParent:GetHeight() * 0.86 / math.max(0.05, frame:GetScale() or 1) - TOP - FOOT - 2 * PAD
end

-- the search field takes what the title and the buttons leave
local function arrangeHead()
    local left = win.bagBar and win.bagBar:IsShown() and win.bagBar or win.title
    local from = win.process:IsShown() and win.process or win.sort:IsShown() and win.sort or win.cog
    win.chars:SetShown(M.db.characters)
    if M.db.characters then
        win.chars:SetPoint("RIGHT", from, "LEFT", -2, 0)
        from = win.chars
    end
    win.search:ClearAllPoints()
    win.search:SetPoint("RIGHT", from, "LEFT", -8, 0)
    win.search:SetWidth(math.max(80, math.min(210, win:GetWidth() - PAD * 2 - left:GetWidth() - 130
        - (left == win.title and 0 or win.title:GetWidth()))))
end

-- Lays every button out for the current view; cheap enough for BAG_UPDATE_DELAYED (one pass, no new frames once every slot has been
-- seen). force = lay out while the window is closed (the pool is built out of combat: at login and when the bags change size, so a
-- bag opened in combat already has its buttons). In combat only what each button shows is painted (Grid.lua).
function M:Layout(force)
    if not win then return end
    if InCombatLockdown() then
        if win:IsShown() then grid:Repaint(self:ReadSlots()); self:UpdateFooter() end
        ns.Combat:Run("Bags.Layout", function() M:Layout(true) end)
        return
    end
    if not (force or win:IsShown()) then return end
    warmed = slotTotal()
    local slots = self:ReadSlots()
    local hold = win:IsShown() and self.db.hold and self:InCategories() and GetTime() > (win.settled or 0)
    local width, height = grid:Draw(slots, self:Sections(slots), self.db.columns, M.MostHeight(win), hold)
    win:SetSize(width + 2 * PAD, TOP + height + 4 + FOOT)
    self:UpdateFooter()
    self:UpdateBagBar()
    arrangeHead()
end

function M:StyleWindow()
    if not win then return end
    local db = self.db
    win:SetScale(ns.Util.SafeScale(db.scale))
    W.PaintWindow(win, db)
    W.Color(win.footRule, "border.subtle")
    win.search:SetShown(db.search)
    win.sort:SetShown(db.sortButton)
    Skin:Text(win.free, "small", "text.muted", 12)
    Skin:Text(win.currencies, "small", "text.secondary", 12)
    Skin:Text(win.money, "small", "text.primary", 12)
    M.PaintAnew()
    self:UpdateBagBar()
end

---------------------------------------------------------------- the window
-- The search of the game's own bags: it filters every bag and bank window, so ours say the same in all their fields.
local fields = {}
local function search(text, from)
    for _, e in ipairs(fields) do if e ~= from and e:GetText() ~= text then e:SetValue(text) end end
    C_Container.SetItemSearch(text)
end
function M.SearchField(parent, width)
    local e
    e = W:SearchField(parent, width, SEARCH, function(text) search(text, e) end)
    e:SetHeight(22)
    fields[#fields + 1] = e
    return e
end
function M.EndSearch()
    for _, e in ipairs(fields) do if e:GetText() ~= "" then search("") return end end
end

local function build()
    win = CreateFrame("Frame", "PhoenixUI_Bags", UIParent)
    win:SetFrameStrata("MEDIUM")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -84, 160) -- clear of the damage meter and of bars 4 and 5
    win:Hide()
    W:WindowHead(win, L.BAGS)
    win.close.onClick = function() CloseAllBags() end
    win.cog = W:IconButton(win, "cog", 22, L.BAGS_SETTINGS)
    win.cog:SetPoint("RIGHT", win.close, "LEFT", -2, 0)
    win.cog.onClick = function() ns.Config:Show("Bags") end
    win.sort = W:IconButton(win, "sort", 22, L.BAGS_SORT)
    win.sort:SetPoint("RIGHT", win.cog, "LEFT", -2, 0)
    win.sort.onClick = function()
        if InCombatLockdown() then return end
        win.settled = GetTime() + 3 -- (the game moves the items over a few seconds)
        C_Container.SortBags()
    end
    -- Process items (Process.lua): shown only when you know a processing spell
    win.process = W:IconButton(win, "process", 22, L.BAGS_PROCESS)
    win.process:SetPoint("RIGHT", win.sort, "LEFT", -2, 0)
    win.process.onClick = function() M:ToggleProcess() end
    win.chars = M.CharactersButton(win) -- Characters.lua
    win.search = M.SearchField(win, 160)
    win.content = CreateFrame("Frame", nil, win)
    win.content:SetPoint("TOPLEFT", PAD, -TOP)
    grid = M.NewGrid({ content = win.content, again = function() M:Layout() end })
    win.grid = grid
    win.footRule = W.Texture(win, "BORDER", 2)
    Skin:Hairline(win.footRule)
    win.footRule:SetPoint("BOTTOMLEFT", PAD, FOOT); win.footRule:SetPoint("BOTTOMRIGHT", -PAD, FOOT)
    win.free = W.Text(win, "small", "text.muted")
    win.free:SetPoint("LEFT", win, "BOTTOMLEFT", PAD + 2, FOOT / 2)
    win.money = W.Text(win, "small", "text.primary", "RIGHT")
    win.money:SetPoint("RIGHT", win, "BOTTOMRIGHT", -PAD - 2, FOOT / 2)
    win.currencies = W.Text(win, "small", "text.secondary", "RIGHT")
    win.currencies:SetPoint("RIGHT", win.money, "LEFT", -14, 0)
    win.gold = CreateFrame("Frame", nil, win)
    win.gold:SetAllPoints(win.money)
    win.gold:EnableMouse(true)
    -- the gold of all your characters, as the data bar tells it
    win.gold:SetScript("OnEnter", function(self)
        local texts = ns:Loaded("DataTexts")
        if texts then W.ShowTooltip(self, texts:TooltipFor("gold")) end
    end)
    win.gold:SetScript("OnLeave", W.HideTooltip)
    win.addBox = dropBox("add", L.BAGS_NEW_CATEGORY, function(id) M:AskCategory(id) end)
    win.addBox:SetPoint("BOTTOMLEFT", PAD, 5); win.addBox:SetPoint("BOTTOMRIGHT", win, "BOTTOM", -3, 5)
    win.keepBox = dropBox("lock", L.BAGS_KEEP, keepItem)
    win.keepBox:SetPoint("BOTTOMRIGHT", -PAD, 5); win.keepBox:SetPoint("BOTTOMLEFT", win, "BOTTOM", 3, 5)
    win:SetScript("OnShow", function()
        win.process:SetShown(M.CanProcess and M:CanProcess() or false)
        grid:Forget()
        M:Layout()
        onCursor()
    end)
    win:SetScript("OnHide", function() M.EndSearch(); grid:Forget() end)
    Skin:Register(win, function() M:StyleWindow() end)
    local movers = ns:GetModule("Movers")
    if movers then movers:Register("bags", win, L.BAGS) end
end

-- Right-click on a heading. key: its category
function M.HeadingMenu(owner, key)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    local function order() local o = M:CategoryOrder(); return o[1], o[#o] end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        local first, last = order()
        root:CreateTitle(M:CategoryLabel(key))
        root:CreateButton(M:IsFolded(key) and L.BAGS_UNFOLD or L.BAGS_FOLD, function() M:Fold(key, not M:IsFolded(key)); M:Refresh() end)
        if key ~= first then root:CreateButton(L.BAGS_MOVE_UP, function() M:MoveCategory(key, -1); M:Refresh() end) end
        if key ~= last then root:CreateButton(L.BAGS_MOVE_DOWN, function() M:MoveCategory(key, 1); M:Refresh() end) end
        local mine = M:OwnCategory(key)
        if mine then
            root:CreateButton(L.BAGS_RENAME, function()
                W.Ask({ title = L.BAGS_RENAME, text = L.BAGS_NEW_CATEGORY_ASK, ok = SAVE, icon = "rename", input = mine.name,
                    onOk = function(name) M:RenameCategory(key, name) end })
            end)
            root:CreateButton(L.BAGS_DELETE_CATEGORY, function() M:DeleteCategory(key); M:Refresh() end)
        elseif key ~= "other" then
            root:CreateButton(L.BAGS_MERGE, function() M:HideCategory(key, true); M:Refresh() end)
        end
        root:CreateDivider()
        root:CreateButton(L.BAGS_NEW_CATEGORY, function() M:AskCategory() end)
        root:CreateButton(L.BAGS_SETTINGS, function() ns.Config:Show("Bags") end)
    end)
end

---------------------------------------------------------------- bag bar (S17)
-- The equipped bag containers the bar shows (bags 1-4 and the reagent bag), without the backpack.
function M.BarBags()
    local out = {}
    for bag = 1, NUM_TOTAL_EQUIPPED_BAG_SLOTS or 4 do out[#out + 1] = bag end
    return out
end

-- Alpha of a slot of `bag` while `focus` is hovered (nil: no bag hovered; pure).
function M.FocusAlpha(bag, focus)
    if focus == nil or bag == focus then return 1 end
    return 0.25
end

-- Inventory slot holding the bag container (nil when the client cannot say).
function M.BagSlot(bag)
    local toInv = C_Container and C_Container.ContainerIDToInventoryID
    return toInv and toInv(bag) or nil
end

local function focusBag(bag)
    M.focusBag = bag
    for b, list in pairs(grid.buttons) do
        for _, btn in pairs(list) do btn:SetAlpha(M.FocusAlpha(b, bag)) end
    end
end

local function buildBagBar()
    local bar = CreateFrame("Frame", nil, win)
    bar:SetPoint("LEFT", win.title, "RIGHT", 10, 0)
    bar.buttons = {}
    for i, bag in ipairs(M.BarBags()) do
        local b = CreateFrame("Button", nil, bar)
        b:SetSize(18, 18)
        b:SetPoint("LEFT", (i - 1) * 21, 0)
        b.bag = bag
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        b:SetScript("OnEnter", function(self)
            focusBag(self.bag)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            local slot = M.BagSlot(self.bag)
            local link = slot and GetInventoryItemLink("player", slot)
            if link then GameTooltip:SetHyperlink(link) else GameTooltip:SetText(EQUIP_CONTAINER) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() focusBag(nil); GameTooltip:Hide() end)
        bar.buttons[i] = b
    end
    bar:SetSize(#bar.buttons * 21, 18)
    win.bagBar = bar
end

function M:UpdateBagBar()
    if not win then return end
    if not self.db.bagBar then
        if win.bagBar then win.bagBar:Hide() end
        return
    end
    if not win.bagBar then buildBagBar() end
    for _, b in ipairs(win.bagBar.buttons) do
        local slot = M.BagSlot(b.bag)
        local tex = slot and GetInventoryItemTexture("player", slot)
        -- item art is always the game's: the equipped bag's icon, or the game's empty bag-slot art
        if ns.Icons:Owns(b.icon) then ns.Icons:Release(b.icon) end
        b.icon:SetTexture(tex or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag")
        b.icon:SetAlpha(tex and 1 or 0.6)
        Skin:IconFrame(b, b.icon, self.db.slotBorder, 0.08, "border.strong")
    end
    win.bagBar:Show()
end

---------------------------------------------------------------- open / close follow Blizzard's bag frames
local function blizzardOpen()
    if ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown() then return true end
    for i = 1, NUM_CONTAINER_FRAMES do
        local f = _G["ContainerFrame" .. i]
        if f and f:IsShown() then return true end
    end
    return false
end
M.BlizzardBagsOpen = blizzardOpen

local syncPending
local function sync()
    syncPending = nil
    if not win then return end
    local open = blizzardOpen()
    if open and not win:IsShown() then win:Show() elseif not open and win:IsShown() then win:Hide() end
end
local function soonSync()
    if syncPending then return end
    syncPending = true
    C_Timer.After(0, sync)
end
M.SyncWindow = sync

local pending
local function soonLayout()
    if pending then return end
    pending = true
    C_Timer.After(0.05, function()
        pending = nil
        M:Layout(win and not win:IsShown() and warmed ~= slotTotal())
    end)
end

local tuckParent
local homes = {} -- frame -> the parent Blizzard gave it
-- Blizzard parents every bag frame (ContainerFrame1..N and ContainerFrameCombinedBags) to UIParent, or to the
-- fullscreen panel of the moment (ContainerFrame_SetFullScreenFrame), not to ContainerFrameContainer, so
-- each frame is tucked on its own and again after Blizzard moves them (t146: the combined backpack showed
-- behind the Phoenix window). They still open, close and report IsShown; they just draw nowhere.
local function bagFrames()
    local list = {}
    for i = 1, NUM_CONTAINER_FRAMES or 0 do
        local f = _G["ContainerFrame" .. i]
        if f then list[#list + 1] = f end
    end
    if ContainerFrameCombinedBags then list[#list + 1] = ContainerFrameCombinedBags end
    if ContainerFrameContainer then list[#list + 1] = ContainerFrameContainer end
    return list
end
local tucked
local function tuck()
    if not tucked then return end
    for _, f in ipairs(bagFrames()) do
        local parent = f:GetParent()
        if parent ~= tuckParent then
            homes[f] = parent
            f:SetParent(tuckParent)
        end
    end
end
M._TuckBags = tuck
function M:UsesWindow() return self.db.view ~= "blizzard" end

local hooked
function M:EnableWindow()
    if not self:UsesWindow() then return end
    if not win then build() end
    if not tuckParent then
        tuckParent = CreateFrame("Frame")
        tuckParent:Hide()
    end
    tucked = true
    tuck()
    if not hooked then
        hooked = true
        for _, name in ipairs({ "OpenAllBags", "CloseAllBags", "ToggleAllBags", "OpenBackpack", "CloseBackpack",
            "ToggleBackpack", "OpenBag", "CloseBag", "ToggleBag" }) do
            if _G[name] then hooksecurefunc(name, soonSync) end
        end
        -- Blizzard re-parents the bag frames when a fullscreen panel opens or closes
        for _, name in ipairs({ "ContainerFrame_SetFullScreenFrame", "ContainerFrame_ClearFullScreenFrame" }) do
            if _G[name] then hooksecurefunc(name, tuck) end
        end
    end
    for _, event in ipairs({ "BAG_UPDATE_DELAYED", "BAG_CONTAINER_UPDATE", "BAG_NEW_ITEMS_UPDATED", "QUEST_ACCEPTED",
        "UNIT_QUEST_LOG_CHANGED", "MERCHANT_SHOW", "MERCHANT_CLOSED", "INVENTORY_SEARCH_UPDATE", "ITEM_LOCK_CHANGED" }) do
        ns.Events:On(event, win, soonLayout)
    end
    ns.Events:On("BAG_UPDATE_COOLDOWN", win, function() if win:IsShown() then grid:Cooldowns() end end)
    ns.Events:On("CURSOR_CHANGED", win, onCursor)
    ns.Events:On("PLAYER_MONEY", win, function() M:UpdateFooter() end)
    ns.Events:On("CURRENCY_DISPLAY_UPDATE", win, function() M:UpdateFooter() end)
    sync()
end

-- Back to Blizzard's bag windows, live: every frame returns to its parent, our window hides and stops listening.
function M:DisableWindow()
    tucked = false
    for f, parent in pairs(homes) do
        if f:GetParent() == tuckParent then f:SetParent(parent or UIParent) end
        homes[f] = nil
    end
    if not win then return end
    ns.Events:OffAll(win)
    win:Hide()
end

function M:RefreshWindow()
    if not self:UsesWindow() or not self:IsEnabled() then self:DisableWindow(); return end
    if not win or (ContainerFrameContainer and ContainerFrameContainer:GetParent() ~= tuckParent) then self:EnableWindow() end
    if not win then return end
    grid:Forget()
    self:StyleWindow()
    self:Layout()
end

function M:GetWindow() return win end
