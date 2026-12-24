local _, ns = ...
local L, W, Skin = ns.L, ns.Widgets, ns.Skin

--[[ The Phoenix bank window: the character bank and the Warband bank, drawn from the bank API (C_Bank tab data, C_Container slots)
    with the same head, sections and item marks as the bags (Grid.lua). "All" shows every tab at once by category; a tab's
    icon shows that tab alone, slot by slot. Search, clean-up, deposit, gold where the bank type takes it, a tab's settings (the
    cog: name, icon, which items the game deposits there) and buying the next one are the game's own calls on your click. On
    WoW Forever a tab is a bag: drop one on its icon to put it in the bank, drag the icon out to take it back.
    Bags > "Phoenix bank window" off brings back Blizzard's bank (reskinned), live; the arrow opens it for this visit only.

    Safety: Blizzard's BankFrame stays open the whole visit (so Escape, right-click deposits from the bags and every "is the
    bank open" check behave as usual); Skin:Tuck only makes it see-through and parks its child frames on a hidden holder of
    ours. A tab is bought through the button the game makes for addons (BankPanelPurchaseButtonScriptTemplate). ]]
local M = ns:GetModule("Bags")

local COLS, PAD, TOP, STRIP, FOOT = 14, W.WINDOW.pad, W.WINDOW.top, 36, 40
local win, grid
local kind, tabID -- which bank; which tab of it (nil: all of them)

local function on() return M:IsEnabled() and M.db.bankWindow and true or false end

---------------------------------------------------------------- what the game says
-- Purchased tabs for a bank type: { { ID, name, icon, depositFlags } } (empty when none is bought).
function M.BankTabs(bankType)
    local out = {}
    if bankType == nil then return out end
    for _, t in ipairs(C_Bank.FetchPurchasedBankTabData(bankType) or {}) do
        if type(t) == "table" and t.ID then out[#out + 1] = { ID = t.ID, name = t.name, icon = t.icon, depositFlags = t.depositFlags } end
    end
    return out
end

-- The banks that can be seen from here (a Warband locker shows only the Warband's).
local function banks()
    local out = {}
    for _, b in ipairs({ { kind = Enum.BankType.Character, label = L.BAGS_BANK_CHARACTER },
        { kind = Enum.BankType.Account, label = L.BAGS_BANK_WARBAND } }) do
        if C_Bank.CanViewBank(b.kind) then out[#out + 1] = b end
    end
    return out
end

-- WoW Forever: from the second on, a tab is a bag of yours in a slot of the bank. The "bag" those slots are numbered in; nil elsewhere.
local function bagHolder()
    if not C_Bank.ShouldUsePlayerBagsInBank() then return nil end
    return kind == Enum.BankType.Account and Enum.BagIndex.Accountbanktab or Enum.BagIndex.Characterbanktab
end
local EMPTY_BAG = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag"
-- a tab's icon and name; WoW Forever: those of the bag in that slot, nil without one
local function facesOf(t, n)
    local holder = bagHolder()
    if not holder or n == 1 then return t.icon, t.name end
    local bag = C_Container.GetContainerItemInfo(holder, n)
    if bag then return bag.iconFileID, bag.itemName end
end

local function currentTab()
    for i, t in ipairs(M.BankTabs(kind)) do if t.ID == tabID then return t, i end end
end

---------------------------------------------------------------- parts
local function pickBank(bankType)
    kind, tabID = bankType, nil
    grid:Forget()
    if BankPanel and BankPanel.SetBankType then BankPanel:SetBankType(bankType) end -- (where a right-click in the bags deposits)
    M:LayoutBank()
end

local function pickTab(id)
    tabID = id
    grid:Forget()
    M:LayoutBank()
end

-- A tab's icon in the strip. n: its place among the bank's tabs (WoW Forever: the bag slot)
local function iconTab(n)
    local b = win.icons[n]
    if b then return b end
    b = CreateFrame("Button", nil, win)
    b:SetSize(28, 28)
    b:RegisterForDrag("LeftButton")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    local function bagSlot() local h = bagHolder(); if h and n > 1 and not InCombatLockdown() then return h, n end end
    local function dropBag()
        local h, slot = bagSlot()
        if not h or not M.Carried() then return false end
        C_Container.PickupContainerItem(h, slot)
        return true
    end
    b:SetScript("OnReceiveDrag", dropBag)
    b:SetScript("OnDragStart", function() local h, slot = bagSlot(); if h then C_Container.PickupContainerItem(h, slot) end end)
    b:SetScript("OnClick", function(self) if not dropBag() and self.label then pickTab(self.id) end end)
    b:SetScript("OnEnter", function(self)
        local how = self.label and L.BAGS_BANK_BAG_OUT or L.BAGS_BANK_BAG_IN
        W.ShowTooltip(self, self.label or L.BAGS_BANK_BAG_EMPTY, bagSlot() and how or nil)
    end)
    b:SetScript("OnLeave", W.HideTooltip)
    win.icons[n] = b
    return b
end

local function paintIcon(b, picked)
    Skin:IconFrame(b, b.icon, M.db.slotBorder, 0.08, "border.strong")
    if picked then Skin:SetBorderColor(b, "accent.primary") end
    b.icon:SetAlpha(b.label and (picked and 1 or 0.7) or 0.4)
end

-- The strip under the head: all of it, then the tabs, then the next one to buy.
local function layoutStrip()
    local tabs = M.BankTabs(kind)
    win.all:SetOn(tabID == nil)
    local x = PAD + win.all:GetWidth() + 10
    for i, t in ipairs(tabs) do
        local b, icon, name = iconTab(i), facesOf(t, i)
        b.id, b.label = t.ID, name
        b.icon:SetTexture(icon or EMPTY_BAG)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", x, -TOP)
        paintIcon(b, t.ID == tabID)
        b:Show()
        x = x + 33
    end
    for i = #tabs + 1, #win.icons do win.icons[i]:Hide() end
    local canBuy = C_Bank.CanPurchaseBankTab(kind) and not C_Bank.HasMaxBankTabs(kind)
    win.buy:SetShown(canBuy)
    if canBuy then win.buy:SetAttribute("overrideBankType", kind) end
    win.buy:ClearAllPoints()
    win.buy:SetPoint("TOPLEFT", x, -TOP)
    local tab, n = currentTab()
    win.cog:SetShown(tab ~= nil and not bagHolder())
    win.name:SetText(tab and select(2, facesOf(tab, n)) or "")
    win.empty:SetShown(#tabs == 0)
end

local function layoutFoot()
    local gold = C_Bank.DoesBankTypeSupportMoneyTransfer(kind)
    win.gold:SetShown(gold)
    win.goldIn:SetShown(gold and C_Bank.CanDepositMoney(kind))
    win.goldOut:SetShown(gold and C_Bank.CanWithdrawMoney(kind))
    win.deposit:SetShown(C_Bank.DoesBankTypeSupportAutoDeposit(kind))
    win.deposit:SetText(kind == Enum.BankType.Account and L.BAGS_BANK_DEPOSIT_WARBAND or L.BAGS_BANK_DEPOSIT)
    win.money:SetText(C_CurrencyInfo.GetCoinTextureString(gold and C_Bank.FetchDepositedMoney(kind) or GetMoney()))
end

---------------------------------------------------------------- layout
-- The slots shown now, in their sections.
function M:BankSections()
    local ids = {}
    for _, t in ipairs(M.BankTabs(kind)) do if tabID == nil or t.ID == tabID then ids[#ids + 1] = t.ID end end
    local slots = self:ReadSlots(ids)
    if tabID == nil or self:IsList() then return slots, self:ByCategory(slots) end
    return slots, { { key = "tab", slots = slots, count = #slots } }
end

local function ensureBank()
    local list, ok = banks(), false
    for i, b in ipairs({ win.character, win.warband }) do
        local shown
        for _, e in ipairs(list) do if e.kind == b.kind then shown = true end end
        b:SetShown(shown or false)
        b:SetPoint("LEFT", win.title, "RIGHT", 16 + (i == 2 and win.character:IsShown() and win.character:GetWidth() + 4 or 0), 0)
        if shown and b.kind == kind then ok = true end
    end
    if not ok then kind, tabID = list[1] and list[1].kind, nil end
    if tabID and not currentTab() then tabID = nil end
    win.character:SetOn(kind == win.character.kind)
    win.warband:SetOn(kind == win.warband.kind)
    return kind ~= nil
end

function M:LayoutBank()
    if not (win and win:IsShown()) then return end
    if InCombatLockdown() then -- (item buttons are protected: Grid.lua)
        ns.Combat:Run("Bags.LayoutBank", function() M:LayoutBank() end)
        return
    end
    if not ensureBank() then return end
    local slots, sections = self:BankSections()
    local hold = self.db.hold and tabID == nil and GetTime() > (win.settled or 0)
    local width, height = grid:Draw(slots, sections, COLS, M.MostHeight(win) - STRIP, hold)
    win:SetSize(width + 2 * PAD, TOP + STRIP + height + 4 + FOOT)
    layoutStrip()
    layoutFoot()
    win.chars:SetShown(self.db.characters)
    win.search:SetPoint("RIGHT", self.db.characters and win.chars or win.sort, "LEFT", -8, 0)
    win.search:SetWidth(math.max(80, math.min(200, win:GetWidth() - 454)))
    if win.settings:IsShown() then M:LayoutBankSettings() end
end

function M:StyleBank()
    if not win then return end
    W.PaintWindow(win, self.db)
    W.Color(win.footRule, "border.subtle")
    Skin:Text(win.name, "small", "text.secondary", 12)
    Skin:Text(win.money, "small", "text.primary", 12)
    Skin:Text(win.empty, "body", "text.muted", 12)
end

---------------------------------------------------------------- the window
local function buildHead()
    W:WindowHead(win, L.BAGS_BANK_TITLE)
    win.close.onClick = function() C_Bank.CloseBankFrame() end
    win.blizz = W:IconButton(win, "interface", 22, L.BAGS_BANK_BLIZZARD)
    win.blizz:SetPoint("RIGHT", win.close, "LEFT", -2, 0)
    win.blizz.onClick = function() M:ShowBlizzardBank() end
    win.sort = W:IconButton(win, "sort", 22, L.BAGS_BANK_SORT)
    win.sort:SetPoint("RIGHT", win.blizz, "LEFT", -2, 0)
    win.sort.onClick = function()
        if InCombatLockdown() then return end
        win.settled = GetTime() + 3
        C_Container.SortBank(kind)
    end
    win.chars = M.CharactersButton(win) -- Characters.lua
    win.chars:SetPoint("RIGHT", win.sort, "LEFT", -2, 0)
    win.search = M.SearchField(win, 160)
    for _, b in ipairs({ { "character", Enum.BankType.Character, L.BAGS_BANK_CHARACTER },
        { "warband", Enum.BankType.Account, L.BAGS_BANK_WARBAND } }) do
        local t = W:TabButton(win, b[3], 90)
        t:SetWidth(math.max(80, math.ceil(t.label:GetStringWidth() + 24)))
        t.kind = b[2]
        t.onClick = function() pickBank(t.kind) end
        win[b[1]] = t
    end
end

local function buildStrip()
    win.icons = {}
    win.all = W:TabButton(win, L.BAGS_CAT_ALL, 56)
    win.all:SetWidth(math.max(50, math.ceil(win.all.label:GetStringWidth() + 24)))
    win.all:SetPoint("TOPLEFT", PAD, -TOP - 1)
    win.all.onClick = function() pickTab(nil) end
    -- the button the game makes for addons: a click asks and buys, and only the game may do that
    win.buy = CreateFrame("Button", nil, win, "BankPanelPurchaseButtonScriptTemplate")
    win.buy:SetSize(28, 28)
    win.buy.icon = W.Icon(win.buy, "add", 14, "text.secondary")
    win.buy.icon:SetPoint("CENTER")
    win.buy:HookScript("OnEnter", function(self)
        ns.Icons:Tint(self.icon, "accent.primary")
        local next = C_Bank.FetchNextPurchasableBankTabData(kind)
        W.ShowTooltip(self, L.BAGS_BANK_BUY, next and C_CurrencyInfo.GetCoinTextureString(next.tabCost) or nil)
    end)
    win.buy:HookScript("OnLeave", function(self) ns.Icons:Tint(self.icon, "text.secondary"); W.HideTooltip() end)
    Skin:Register(win.buy, function(self) Skin:Panel(self, "sunken", { border = "border.subtle", round = 4 }) end)
    win.cog = W:IconButton(win, "cog", 22, L.BAGS_BANK_SETTINGS)
    win.cog:SetPoint("TOPRIGHT", -PAD, -TOP - 3)
    win.cog.onClick = function()
        if win.settings:IsShown() then win.settings:Hide() else win.settings:Show(); M:LayoutBankSettings() end
    end
    win.name = W.Text(win, "small", "text.secondary", "RIGHT")
    win.name:SetPoint("RIGHT", win.cog, "LEFT", -6, 0)
end

local function buildFoot()
    win.footRule = W.Texture(win, "BORDER", 2)
    Skin:Hairline(win.footRule)
    win.footRule:SetPoint("BOTTOMLEFT", PAD, FOOT); win.footRule:SetPoint("BOTTOMRIGHT", -PAD, FOOT)
    win.deposit = W:Button(win, L.BAGS_BANK_DEPOSIT, "secondary", "import", 200)
    win.deposit:SetHeight(26)
    win.deposit:SetPoint("BOTTOMLEFT", PAD, 7)
    win.deposit.onClick = function() C_Bank.AutoDepositItemsIntoBank(kind) end
    win.gold = W:Input(win, 90, L.BAGS_BANK_GOLD)
    win.gold:SetNumeric(true)
    win.gold:SetPoint("LEFT", win.deposit, "RIGHT", 12, 0)
    win.goldIn = W:IconButton(win, "import", 22, L.BAGS_BANK_DEPOSIT_GOLD)
    win.goldIn:SetPoint("LEFT", win.gold, "RIGHT", 4, 0)
    win.goldIn.onClick = function() M:BankMoney(true) end
    win.goldOut = W:IconButton(win, "export", 22, L.BAGS_BANK_WITHDRAW_GOLD)
    win.goldOut:SetPoint("LEFT", win.goldIn, "RIGHT", 2, 0)
    win.goldOut.onClick = function() M:BankMoney(false) end
    win.money = W.Text(win, "small", "text.primary", "RIGHT")
    win.money:SetPoint("RIGHT", win, "BOTTOMRIGHT", -PAD - 2, FOOT / 2)
end

-- An item from the bags let go on a heading goes into the bank; one of the bank's own finds its category there (Grid.lua).
local function putIn()
    local at = C_Cursor.GetCursorItem()
    local bag = at and at:GetBagAndSlot()
    if not bag or bag > NUM_TOTAL_EQUIPPED_BAG_SLOTS then return false end
    for _, rec in ipairs((M:BankSections())) do
        if not rec.info then C_Container.PickupContainerItem(rec.bag, rec.slot) return true end
    end
    return false
end

local function build()
    win = CreateFrame("Frame", "PhoenixUI_Bank", UIParent)
    win:SetFrameStrata("MEDIUM")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -110)
    win:Hide()
    buildHead()
    buildStrip()
    buildFoot()
    M:BuildBankSettings()
    win.content = CreateFrame("Frame", nil, win)
    win.content:SetPoint("TOPLEFT", PAD, -TOP - STRIP)
    grid = M.NewGrid({ content = win.content, again = function() M:LayoutBank() end, drop = putIn, lines = 2 })
    win.grid = grid
    win.empty = W.Text(win, "body", "text.muted")
    win.empty:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, -4)
    win.empty:SetText(L.BAGS_BANK_NO_TABS)
    win:SetScript("OnShow", function() M:LayoutBank() end)
    win:SetScript("OnHide", function() win.settings:Hide(); grid:Forget() end)
    Skin:Register(win, function() M:StyleBank() end)
    local movers = ns:GetModule("Movers")
    if movers then movers:Register("bank", win, L.BAGS_BANK_TITLE) end
end

---------------------------------------------------------------- a tab's settings
-- What the game's "Deposit" may put into a tab (Enum.BagSlotFlags names; missing ones are skipped).
M.BANK_FLAGS = { { "ExpansionCurrent", L.BAGS_FLAG_CURRENT }, { "ExpansionLegacy", L.BAGS_FLAG_LEGACY },
    { "ClassEquipment", L.BAGS_CAT_EQUIPMENT }, { "ClassConsumables", L.BAGS_CAT_CONSUMABLES },
    { "ClassProfessionGoods", L.BAGS_FLAG_PROFESSION }, { "ClassReagents", L.BAGS_CAT_REAGENTS },
    { "ClassJunk", L.BAGS_CAT_JUNK }, { "ClassQuestItems", L.BAGS_CAT_QUEST } }

function M.BankFlagOn(flags, bitValue) return bit.band(tonumber(flags) or 0, bitValue) ~= 0 end

function M:BuildBankSettings()
    local s = CreateFrame("Frame", nil, win)
    s:SetPoint("TOPLEFT", win, "TOPRIGHT", 6, 0)
    s:SetFrameLevel(win:GetFrameLevel() + 10)
    s:EnableMouse(true)
    s:SetScript("OnHide", function(self) self.of = nil end)
    s:Hide()
    win.settings = s
    s.title = W.Text(s, "body", "text.primary")
    s.title:SetPoint("TOPLEFT", 14, -14)
    s.title:SetText(L.BAGS_BANK_SETTINGS)
    s.iconBtn = CreateFrame("Button", nil, s)
    s.iconBtn:SetSize(26, 26)
    s.iconBtn:SetPoint("TOPLEFT", 14, -40)
    s.iconBtn.tex = s.iconBtn:CreateTexture(nil, "ARTWORK")
    s.iconBtn.tex:SetAllPoints()
    W.AttachTooltip(s.iconBtn, L.ICON_PICK)
    s.iconBtn:SetScript("OnClick", function()
        local t = currentTab()
        W:IconPicker():Open(s.icon or (t and t.icon), function(icon) s.icon = icon; s.iconBtn.tex:SetTexture(icon) end)
    end)
    s.name = W:Input(s, 178, L.BAGS_BANK_TAB_NAME)
    s.name:SetPoint("LEFT", s.iconBtn, "RIGHT", 8, 0)
    s.about = W.Text(s, "small", "text.muted")
    s.about:SetPoint("TOPLEFT", 14, -80)
    s.about:SetText(L.BAGS_BANK_TAKES)
    s.checks = {}
    local y = -100
    for _, def in ipairs(M.BANK_FLAGS) do
        local value = Enum.BagSlotFlags[def[1]]
        if type(value) == "number" then
            local c = W:Checkbox(s)
            c:SetPoint("TOPLEFT", 14, y)
            c.text = W.Text(s, "small", "text.secondary")
            c.text:SetPoint("LEFT", c, "RIGHT", 9, 0)
            c.text:SetText(def[2])
            c.flag = value
            s.checks[#s.checks + 1] = c
            y = y - 26
        end
    end
    s.save = W:Button(s, SAVE, "primary", nil, 212)
    s.save:SetPoint("TOPLEFT", 14, y - 6)
    s.save.onClick = function() M:SaveBankTab() end
    s:SetSize(240, -y + 48)
    Skin:Register(s, function(self)
        Skin:Panel(self, "base", { border = "border.strong", round = Skin:CornerOf() })
        Skin:Text(self.title, "body", "text.primary", 14)
        Skin:Text(self.about, "small", "text.muted", 11)
        for _, c in ipairs(self.checks) do Skin:Text(c.text, "small", "text.secondary", 12) end
        Skin:Border(self.iconBtn, "border.strong")
    end)
end

function M:LayoutBankSettings()
    local t, s = currentTab(), win.settings
    if not t then s:Hide(); return end
    if s.of == t.ID then return end -- (what the player is changing stays)
    s.of, s.icon = t.ID, nil
    s.name:SetValue(t.name or "")
    s.iconBtn.tex:SetTexture(t.icon)
    for _, c in ipairs(s.checks) do c:SetValue(M.BankFlagOn(t.depositFlags, c.flag)) end
end

function M:SaveBankTab()
    local t, s = currentTab(), win.settings
    if not t then return end
    local flags = tonumber(t.depositFlags) or 0
    for _, c in ipairs(s.checks) do
        if c:GetValue() then flags = bit.bor(flags, c.flag) elseif M.BankFlagOn(flags, c.flag) then flags = flags - c.flag end
    end
    local name = s.name:GetText()
    C_Bank.UpdateBankTabSettings(kind, t.ID, name ~= "" and name or t.name, s.icon or t.icon, flags)
    s:Hide()
end

function M:BankMoney(deposit)
    local copper = (tonumber(win.gold:GetText()) or 0) * 10000
    if copper <= 0 then return end
    if deposit then C_Bank.DepositMoney(kind, copper) else C_Bank.WithdrawMoney(kind, copper) end
    win.gold:SetValue("")
end

---------------------------------------------------------------- open and closed with the game's bank
local visitBlizzard -- the arrow button: Blizzard's bank for the rest of this visit
function M:ShowBlizzardBank()
    visitBlizzard = true
    self:SyncBank()
end

local function bankOpen() return BankFrame and BankFrame:IsShown() and true or false end

local pending
local function soon()
    if pending then return end
    pending = true
    C_Timer.After(0.05, function() pending = nil; M:LayoutBank() end)
end

-- Follows the bank's open state and the switch: our window and a tucked BankFrame, or Blizzard's bank.
function M:SyncBank()
    local want = on() and not visitBlizzard and bankOpen()
    if want then
        if not win then build(); self:StyleBank() end
        if not Skin:Tuck(BankFrame) then want = false end
    end
    if not want then
        if win then win:Hide() end
        if BankFrame then Skin:Untuck(BankFrame) end
        return
    end
    win:Show()
    soon()
end

local listening
function M:SetupBank()
    if listening then self:SyncBank(); return end
    listening = true
    local owner = {} -- distinct owner table for the bank's listeners
    ns.Events:On("BANKFRAME_OPENED", owner, function()
        visitBlizzard, kind, tabID = false, nil, nil
        C_Timer.After(0, function() M:SyncBank() end)
    end)
    ns.Events:On("BANKFRAME_CLOSED", owner, function() visitBlizzard = false; M:SyncBank() end)
    ns.Events:On("PLAYER_REGEN_ENABLED", owner, function() M:SyncBank() end)
    for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED", "PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED",
        "BANK_TABS_CHANGED", "BANK_TAB_SETTINGS_UPDATED", "ACCOUNT_MONEY", "ITEM_LOCK_CHANGED", "INVENTORY_SEARCH_UPDATE",
        "PLAYER_MONEY", "BAG_CONTAINER_UPDATE" }) do
        ns.Events:On(event, owner, soon)
    end
    self:SyncBank()
end

function M:RefreshBank()
    if grid then grid:Forget() end
    self:StyleBank()
    self:SyncBank()
end

function M:GetBankWindow() return win end
