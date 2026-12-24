-- The bags and the bank with things in them, on the game's real item buttons (its templates, its code): the game's own windows
-- (scenes gamebags, onebag, gamebank, buytab) and Phoenix's (B.RunOwn: bags, bags_drag, bags_list, bank, bank_list, bank_tab,
-- bank_warband, and everybody's: chars, chars_warband, chars_find, chars_list).
-- python3 tools/windows.py retail|forever --out DIR --windows gamebags,bags
return function(B, ctx, U)
    local env, ns = ctx.env, ctx.ns
    local g, title = U.g, U.title
    local forever = ns.flavor ~= "retail"

    ---------------------------------------------------------------- things
    local ICON = "Interface\\Icons\\stand_in_%d"
    local E = env.Enum.ItemClass
    local CLASS = { gear = E.Armor, food = E.Consumable, stuff = E.Tradegoods, quest = E.Questitem, other = E.Miscellaneous }
    -- name, quality, kind, stack, item level
    local THINGS = {
        { "Emberforged Blade", 4, "gear", 1, 723 }, { "Helm of Quiet Ash", 4, "gear", 1, 717 }, { "Band of the Ashen Path", 3, "gear", 1, 704 },
        { "Cloak of Cinders", 3, "gear", 1, 701 }, { "Sunward Leggings", 4, "gear", 1, 720 }, { "Old Boots", 2, "gear", 1, 640 },
        { "Flask of the Phoenix", 3, "food", 8 }, { "Healing Potion", 1, "food", 24 }, { "Feast of Stars", 2, "food", 12 }, { "Oil of Dawn", 3, "food", 5 },
        { "Drums of the Bear", 1, "food", 3 }, { "Spiced Tea", 1, "food", 40 }, { "Midnight Ore", 2, "stuff", 180 }, { "Bright Silk", 1, "stuff", 96 },
        { "Hoarfrost Petal", 2, "stuff", 61 }, { "Living Bark", 1, "stuff", 14 }, { "Storm Essence", 3, "stuff", 7 }, { "Keeper's Letter", 1, "quest", 1 },
        { "Signal Flare", 1, "quest", 4 }, { "Hearthstone", 1, "other", 1 }, { "Skeleton Key", 1, "other", 6 }, { "Cracked Tusk", 0, "other", 9 },
        { "Torn Banner", 0, "other", 2 }, { "Dull Pebble", 0, "other", 17 } }
    local COLOR = { [0] = { .62, .62, .62 }, { 1, 1, 1 }, { .12, 1, 0 }, { 0, .44, .87 }, { .64, .21, .93 }, { 1, .5, 0 } }
    local held = {} -- ["bag:slot"] = item ID
    local size = {}
    local function fill(bag, slots, skip)
        size[bag] = slots
        for slot = 1, slots do
            local n = bag * 7 + slot * 5
            if n % skip ~= 0 then held[bag .. ":" .. slot] = n % #THINGS + 1 end
        end
    end
    local LAST = forever and 4 or 5
    for bag = 0, LAST do fill(bag, bag == 0 and 20 or 16, 3) end
    for tab = 6, 9 do fill(tab, forever and (tab == 6 and 24 or 16) or 98, 2 + tab % 3) end
    for tab = 15, 16 do fill(tab, forever and 16 or 98, 2) end

    local function infoOf(bag, slot)
        local id = held[bag .. ":" .. slot]
        local t = THINGS[id]
        if not t then return nil end
        return { itemID = id, itemName = t[1], quality = t[2], stackCount = t[4], iconFileID = ICON:format(id * 7), hyperlink = "item:" .. id,
            isBound = t[3] ~= "gear" or id % 2 == 0, hasNoValue = false, isLocked = false, isFiltered = false }
    end
    local function at(loc) return loc and loc.bag and infoOf(loc.bag, loc.slot) end
    -- a part of the game's API: what is written here, then the harness's own, then a call that says nothing
    local function api(name, calls)
        local was = rawget(env, name)
        rawset(env, name, setmetatable(calls, { __index = function(_, k) return was and was[k] or function() end end }))
    end
    local function world()
        rawset(env, "NUM_TOTAL_EQUIPPED_BAG_SLOTS", LAST)
        api("C_Container", { GetContainerNumSlots = function(bag) return size[bag] or 0 end, GetContainerItemInfo = infoOf,
            GetContainerNumFreeSlots = function(bag) local n = 0 for s = 1, size[bag] or 0 do if not held[bag .. ":" .. s] then n = n + 1 end end return n end,
            GetContainerItemQuestInfo = function(bag, slot)
                local t = THINGS[held[bag .. ":" .. slot] or 0]
                return { isQuestItem = t and t[3] == "quest" or false, questID = t and t[1] == "Keeper's Letter" and 5 or nil, isActive = false }
            end,
            GetContainerItemCooldown = function() return 0, 0, 1 end, IsBattlePayItem = function() return false end, GetBagSlotFlag = function() return false end,
            GetBackpackSellJunkDisabled = function() return false end, SetItemSearch = function() end })
        rawset(env, "C_NewItems", { IsNewItem = function(bag, slot) return bag == 0 and slot > 2 and slot < 6 end, RemoveNewItem = function() end })
        rawset(env, "ItemLocation", { CreateFromEquipmentSlot = function() return {} end, CreateFromBagAndSlot = function(_, bag, slot)
            return { bag = bag, slot = slot, GetBagAndSlot = function() return bag, slot end, IsValid = function() return at({ bag = bag, slot = slot }) ~= nil end }
        end })
        local function thing(id) return THINGS[tonumber(tostring(id):match("%d+")) or 0] end
        api("C_Item", { DoesItemExist = function(l) return at(l) ~= nil end, GetItemQuality = function(l) local i = at(l) return i and i.quality end,
            IsBound = function(l) local i = at(l) return i and i.isBound end, IsBoundToAccountUntilEquip = function() return false end,
            GetCurrentItemLevel = function(l) local i = at(l) return i and THINGS[i.itemID][5] or 0 end, GetItemLink = function(l) local i = at(l) return i and i.hyperlink end,
            GetItemNameByID = function(id) local t = thing(id) return t and t[1] end, GetItemIconByID = function(id) return ICON:format(id * 7) end,
            GetDetailedItemLevelInfo = function(id) local t = thing(id) return t and t[5] end,
            GetItemID = function(l) local i = at(l) return i and i.itemID end, GetItemQualityByID = function(id) local t = thing(id) return t and t[2] end,
            GetItemInfo = function(id) local t = thing(id) if t then return t[1], "item:" .. id, t[2], t[5], 1, "", "", 1, "", 1, 100, CLASS[t[3]], 0, t[3] == "gear" and 2 or 0 end end,
            GetItemInfoInstant = function(id)
                local t = thing(id)
                if t then return tonumber(tostring(id):match("%d+")), "", "", t[3] == "gear" and "INVTYPE_HEAD" or "", 1, CLASS[t[3]], 0 end
            end })
        local colors = {}
        for q, c in pairs(COLOR) do colors[q] = { r = c[1], g = c[2], b = c[3], GetRGB = function() return c[1], c[2], c[3] end } end
        rawset(env, "ITEM_QUALITY_COLORS", colors)
        api("C_CurrencyInfo", { GetCoinTextureString = function() return "12,345g 67s 89c" end,
            GetBackpackCurrencyInfo = function(i) local c = ({ 640, 1250 })[i] return c and { iconFileID = 1, quantity = c } end })
        rawset(env, "GetMoney", function() return 123456789 end)
        rawset(env, "GetTime", function() return 100 end)
        api("C_Bank", { CanViewBank = function() return true end, CanPurchaseBankTab = function() return true end, HasMaxBankTabs = function() return false end,
            FetchPurchasedBankTabData = function(kind)
                local out = {}
                for id = kind == 0 and 6 or 15, kind == 0 and 9 or 16 do
                    out[#out + 1] = { ID = id, name = ({ "Raid gear", "Potions", "Herbs and ore", "Odds and ends" })[#out + 1], icon = ICON:format(40 + id), depositFlags = 0 }
                end
                return out
            end,
            FetchNextPurchasableBankTabData = function() return { tabCost = 25000000, canAfford = true } end, ShouldUsePlayerBagsInBank = function() return forever end,
            DoesBankTypeSupportMoneyTransfer = function(kind) return kind ~= 0 end, DoesBankTypeSupportAutoDeposit = function() return true end,
            CanDepositMoney = function() return true end, CanWithdrawMoney = function() return true end, FetchDepositedMoney = function() return 5e7 end })
        env.Enum.BankType = { Character = 0, Guild = 1, Account = 2 }
        for k, v in pairs({ SEARCH = "Search", TEXTURE_ITEM_QUEST_BANG = "Interface\\ContainerFrame\\UI-Icon-QuestBang",
            TEXTURE_ITEM_QUEST_BORDER = "Interface\\ContainerFrame\\UI-Icon-QuestBorder", ItemButtonConstants = { ContextMatch = { Standard = 1, RuneForging = 2 } },
            ItemButtonUtil = setmetatable({ ItemContextMatchResult = { Match = 1, Mismatch = 2, DoesNotApply = 3 },
                GetItemContextMatchResultForItem = function() return 3 end }, { __index = function() return function() end end }) }) do rawset(env, k, v) end
    end

    ---------------------------------------------------------------- the game's item buttons
    local MIXINS = { ContainerFrameItemButtonTemplate = { "ItemButtonMixin", "EnchantingItemButtonAnimMixin", "ItemSlotDropStateMixin",
        "ContainerFrameItemButtonMixin" }, BankItemButtonTemplate = { "ItemButtonMixin", "BankPanelItemButtonMixin" },
        CamelotBankItemButtonTemplate = { "ItemButtonMixin", "BankPanelItemButtonMixin" }, BankItemButtonBagTemplate = { "ItemButtonMixin" } }
    local ready
    local function realButton(name, parent, template)
        if not ready then
            ready = true
            env.Constants = env.Constants or {}
            env.Constants.InventoryConstants = { NumBagSlots = 4, NumReagentBagSlots = LAST - 4 }
            api("C_ActionBar", {})
            rawset(env, "InputUtil", { IsGamepadUIEnabled = function() return false end })
            for _, f in ipairs({ "ItemButton/Shared/ItemButtonTemplate", "ItemButton/Mainline/ItemButtonTemplate",
                "UIPanels_Game/Mainline/ContainerFrame", "UIPanels_Game/Mainline/BankFrameTemplates" }) do B.File("Blizzard_" .. f .. ".lua") end
        end
        local b = B.Create("ItemButton", name, parent, template)
        for _, m in ipairs(MIXINS[template]) do
            for k, fn in pairs(rawget(env, m) or {}) do if type(fn) == "function" and k ~= "SetAlpha" then rawset(b, k, fn) end end
        end
        for _, k in ipairs({ "newitemglowAnim", "flashAnim" }) do
            rawset(b, k, { IsPlaying = function() return true end, Play = function() end, Stop = function() end })
        end
        b:ClearAllPoints()
        return b
    end
    local function realButtons()
        local create = env.CreateFrame
        rawset(env, "CreateFrame", function(kind, name, parent, template)
            if MIXINS[template or ""] then return realButton(name, parent, template) end
            return create(kind, name, parent, template)
        end)
        return function() rawset(env, "CreateFrame", create) end
    end

    ---------------------------------------------------------------- the game's own windows
    -- what ContainerFrameMixin:UpdateItems and BankPanelItemButtonMixin:Refresh show on a slot
    local function fillSlot(b, bag, slot)
        local info = infoOf(bag, slot)
        local icon = info and info.iconFileID
        b:SetItemButtonTexture(icon)
        b:SetItemButtonQuality(info and info.quality, info and info.hyperlink, false, info and info.isBound)
        b.Count:SetText(info and info.stackCount > 1 and info.stackCount or ""); b.Count:SetShown(info ~= nil and info.stackCount > 1)
        b.icon:SetShown(icon ~= nil)
        for _, k in ipairs({ "Cooldown", "ItemContextOverlay", "IconOverlay", "IconOverlay2", "BattlepayItemTexture", "ExtendedSlot", "BagIndicator" }) do
            if b[k] then b[k]:Hide() end
        end
        if b.UpdateNewItem then
            b:SetHasItem(icon); b:UpdateNewItem(info and info.quality); b:UpdateJunkItem(info and info.quality, false)
        end
        local quest = env.C_Container.GetContainerItemQuestInfo(bag, slot)
        b.IconQuestTexture:SetShown(info ~= nil and quest.isQuestItem)
        if quest.isQuestItem then b.IconQuestTexture:SetTexture(quest.questID and env.TEXTURE_ITEM_QUEST_BANG or env.TEXTURE_ITEM_QUEST_BORDER) end
    end
    local function coins(f)
        f:Show()
        for k, v in pairs({ GoldButton = 12345, SilverButton = 67, CopperButton = 89 }) do
            local b = f[k]
            if b then b:Show(); b:SetText(v); if b.Text then b.Text:SetText(v) end end
        end
    end
    -- a bag window: its slots from the bottom right up, `cols` wide
    local function bagSlots(f, bags, cols, from, y)
        local list = {}
        for _, bag in ipairs(bags) do
            for slot = size[bag], 1, -1 do
                local b, n = realButton(nil, f, "ContainerFrameItemButtonTemplate"), #list
                b:SetPoint("BOTTOMRIGHT", from, from == f and "BOTTOMRIGHT" or "TOPRIGHT", (from == f and -7 or 0) - (n % cols) * 42, y + math.floor(n / cols) * 42)
                rawset(b, "bagID", bag); b:SetID(slot)
                rawset(b, "GetBagID", function() return bag end); rawset(b, "GetID", function() return slot end)
                fillSlot(b, bag, slot)
                b:Show()
                list[n + 1] = b
            end
        end
        rawset(f, "EnumerateValidItems", function() return ipairs(list) end)
        return math.ceil(#list / cols) * 42 - 5
    end
    local function search(f)
        local e, b = g("BagItemSearchBox"), g("BagItemAutoSortButton")
        e:SetParent(f); e:ClearAllPoints(); e:SetPoint("TOPLEFT", f, "TOPLEFT", 42, -37); e:SetWidth(96); e:Show()
        if e.Instructions then e.Instructions:SetText("Search") end
        if e.clearButton then e.clearButton:Hide() end
        b:SetParent(f); b:ClearAllPoints(); b:SetPoint("TOPRIGHT", f, "TOPRIGHT", -9, -34); b:Show()
    end
    local function foot(f)
        f.MoneyFrame:ClearAllPoints(); f.MoneyFrame:SetPoint("BOTTOMLEFT", 8, 8); f.MoneyFrame:SetPoint("BOTTOMRIGHT", -8, 8); f.MoneyFrame:SetHeight(16)
        coins(f.MoneyFrame)
    end
    local function small(f) -- (ContainerFrame_OnLoad: SetPortraitTextureSizeAndOffset, SetTitleOffsets)
        local p, t = f.PortraitContainer.portrait, f.TitleContainer
        p:SetSize(36, 36); p:ClearAllPoints(); p:SetPoint("TOPLEFT", f, "TOPLEFT", -4, 1)
        t:SetPoint("TOPLEFT", f, "TOPLEFT", 35, -1)
    end
    local plain = os.getenv("PUI_BLIZZARD_PLAIN") or os.getenv("PUI_BLIZZARD_CHECK") or os.getenv("PUI_BLIZZARD_ART") -- (the slots are Bags')
    local function dressed(f) return function() if not plain then ns.modules.Bags.OnBagItems(f) end end end
    B.scenes.gamebags = { window = "ContainerFrameCombinedBags", above = 24, fill = function()
        local f = g("ContainerFrameCombinedBags")
        world()
        f:SetWidth(430)
        title(f, "Combined Backpack", "Interface\\Icons\\Inv_misc_bag_08")
        small(f); search(f); foot(f)
        local bags = {}
        for bag = LAST, 0, -1 do bags[#bags + 1] = bag end
        f:SetHeight(bagSlots(f, bags, 10, f.MoneyFrame, 4) + 24 + 75 + 12)
        if f.SearchBoxIcon then f.SearchBoxIcon:Hide() end
        if f.CountContainer then f.CountContainer:Hide() end
        local dress = dressed(f)
        return function()
            dress()
            if plain then return end
            ns.modules.Bags:RefreshChips()
            for _, row in ipairs(ctx.frames) do -- (made at login, on what stood for the bag then)
                if rawget(row, "chips") and rawget(row, "process") then
                    row:SetParent(f); row:ClearAllPoints()
                    row:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 2, 7); row:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -2, 7)
                end
            end
        end
    end }
    B.scenes.backpack = { window = "ContainerFrame1", fill = function()
        local f = g("ContainerFrame1")
        world()
        f:SetWidth(178)
        title(f, "Backpack", "Interface\\Icons\\Inv_misc_bag_08")
        small(f); search(f); foot(f)
        f.Background1Slot:Hide()
        f:SetHeight(bagSlots(f, { 0 }, 4, f.MoneyFrame, 4) + 24 + 75 + 12)
        return dressed(f)
    end }
    B.scenes.onebag = { window = "ContainerFrame2", fill = function()
        local f = g("ContainerFrame2")
        world()
        f:SetWidth(178)
        title(f, "Weavercloth Bag", "Interface\\Icons\\stand_in_9")
        small(f)
        f.Background1Slot:Hide()
        f.FilterIcon:Show()
        f:SetHeight(bagSlots(f, { 1 }, 4, f, 9) + 57)
        return dressed(f)
    end }
    -- the bank: a tab of 98 slots (WoW Forever: all of them on a page, with the bags that hold them below)
    local function bankSlot(panel, bag, slot, list)
        local b = realButton(nil, panel, forever and "CamelotBankItemButtonTemplate" or "BankItemButtonTemplate")
        rawset(b, "GetBankTabID", function() return bag end); rawset(b, "GetContainerSlotID", function() return slot end)
        fillSlot(b, bag, slot)
        b:Show()
        list[#list + 1] = b
        return b
    end
    local function retailSlots(panel, list)
        local top, last
        for slot = 1, 98 do
            local b, col = bankSlot(panel, 7, slot, list), math.floor((slot - 1) / 7)
            if slot == 1 then b:SetPoint("TOPLEFT", 26, -63); top = b
            elseif slot % 7 == 1 then b:SetPoint("TOPLEFT", top, "TOPRIGHT", col % 2 == 0 and 19 or 8, 0); top = b
            else b:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -10) end
            last = b
        end
    end
    local function foreverSlots(panel, list)
        for tab = 6, 7 do
            for slot = 1, size[tab] do
                local n = #list
                bankSlot(panel, tab, slot, list):SetPoint("TOPLEFT", 47 + n % 8 * 50, -63 - math.floor(n / 8) * 47)
            end
        end
        for i = 1, 6 do
            local b = realButton(nil, g("BankFrame"), "BankItemButtonBagTemplate")
            b:SetPoint("LEFT", g("BankFrame"), "BOTTOMLEFT", 200 + (i - 1) * 50, 115)
            b.icon:SetTexture(i < 4 and ICON:format(50 + i) or nil); b.icon:SetShown(i < 4)
            b.DisabledOverlay:SetShown(i > 4); b.HighlightTexture:Hide()
            for _, k in ipairs({ "Cooldown", "IconBorder", "IconOverlay", "IconOverlay2", "ItemContextOverlay", "Count" }) do if b[k] then b[k]:Hide() end end
            b:Show()
        end
    end
    local function sideTabs(f, panel)
        local last
        for i = 1, 5 do
            local t = i < 5 and B.Create("Button", nil, panel, "BankPanelTabTemplate") or panel.PurchaseTab
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", last or f, last and "BOTTOMLEFT" or "TOPRIGHT", last and 0 or 2, last and -17 or -25)
            if i < 5 then t.Icon:SetTexture(ICON:format(46 + i)) else t.Icon:SetAtlas("Garr_Building-AddFollowerPlus") end
            t.SelectedTexture:SetShown(i == 2); t.SearchOverlay:Hide()
            t:Show()
            last = t
        end
    end
    local function pageTabs(f)
        for i = 1, 2 do
            local t = B.Create("Frame", nil, f, "BankPageTabTemplate")
            t:ClearAllPoints(); t:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, -60 - (i - 1) * 56)
            t.Icon:SetTexture(i == 1 and "Interface\\ICONS\\INV_SideTab_Bank_c60" or "Interface\\ICONS\\UI_Warbands")
            t.SelectedTexture:SetShown(i == 1)
            t:Show()
        end
    end
    local function bankFrame(prompt)
        local f, panel = g("BankFrame"), g("BankPanel")
        world()
        title(f, forever and "Bank" or "Raid gear", "Interface\\Icons\\stand_in_11")
        panel:Show()
        U.hide(panel.PurchasePrompt, panel.LockPrompt, panel.TabSettingsMenu, panel.PurchaseTab, g("BankFrameTitleText"))
        local e = g("BankItemSearchBox")
        if e.Instructions then e.Instructions:SetText("Search") end
        if e.clearButton then e.clearButton:Hide() end
        local list = {}
        if forever then
            f:SetSize(480, 460); foreverSlots(panel, list); pageTabs(f)
            f.BagText:SetText("Bag Slots:"); f.BagCost:SetText("Cost:")
            coins(panel.MoneyDisplay); panel.PurchaseButton:SetText("Purchase")
            U.hide(panel.AutoDepositFrame, panel.Header)
        else
            if not prompt then retailSlots(panel, list) end
            sideTabs(f, panel)
            panel.Header.Text:SetText("Raid gear")
            local a = panel.AutoDepositFrame
            a.DepositButton:SetText("Deposit All Warbound Items"); a.IncludeReagentsCheckbox:SetShown(not prompt)
            if a.IncludeReagentsCheckbox.Text then a.IncludeReagentsCheckbox.Text:SetText("Include Reagents") end
            a:SetShown(not prompt)
        end
        local m = panel.MoneyFrame
        if m then
            coins(m.MoneyDisplay)
            m.WithdrawButton:SetText("Withdraw"); m.DepositButton:SetText("Deposit")
        end
        rawset(panel, "EnumerateValidItems", function() local i = 0; return function() i = i + 1; return list[i] end end)
        return function() if not plain then ns.modules.Bags.OnBankItems(panel) end end
    end
    B.margin.BankFrame = 56
    B.scenes.gamebank = { window = "BankFrame", fill = function() return bankFrame() end }
    if not forever then
        B.scenes.buytab = { window = "BankFrame", fill = function()
            local after, p = bankFrame(true), g("BankPanel").PurchasePrompt
            p:Show()
            p.Title:SetText("Purchase a new bank tab"); p.PromptText:SetText("Each tab holds 98 items. Do you want to buy the next one?")
            local c = p.TabCostFrame
            if c then
                if c.TabCost then c.TabCost:SetText("Cost:") end
                if c.MoneyDisplay then coins(c.MoneyDisplay) end
                if c.PurchaseButton then c.PurchaseButton:SetText("Purchase") end
            end
            return after
        end }
    end

    ---------------------------------------------------------------- the pictures
    -- (each fills its window and returns it, and what to do afterwards)
    local M = function() return ns.modules.Bags end
    B.own = {}
    local function bagWindow(view)
        M().db.view = view or "categories"
        M():EnableWindow()
        M():StyleWindow()
        local win = M():GetWindow()
        win:Show(); M():Layout()
        return win
    end
    function B.own.bags() ns.Marks:Set(2, "keep"); return bagWindow() end
    function B.own.bags_drag()
        M():AddCategory("Raid night")
        M():Place(7, "own1"); M():Place(9, "own1")
        M().db.folded = "reagents"
        rawset(env, "GetCursorInfo", function() return "item", 3, "item:3" end)
        local win = bagWindow()
        ctx.fire("CURSOR_CHANGED")
        return win, function() rawset(env, "GetCursorInfo", function() end); M().db.folded = "" end
    end
    local function bankWindow(tab)
        rawset(env, "BankFrame", env.CreateFrame("Frame", nil, env.UIParent))
        rawset(env.BankFrame, "IsShown", function() return true end)
        M():SyncBank()
        local win = M():GetBankWindow()
        M():LayoutBank()
        if tab then win.icons[tab]:GetScript("OnClick")(win.icons[tab]) end
        return win
    end
    function B.own.bags_list() ns.Marks:Set(2, "keep"); return bagWindow("list"), function() M().db.view = "categories" end end
    function B.own.bank() return bankWindow() end
    function B.own.bank_list()
        M().db.view = "list"; M().PaintAnew()
        return bankWindow(), function() M().db.view = "categories"; M().PaintAnew() end
    end
    function B.own.bank_tab()
        local win = bankWindow(2)
        if win.cog:IsShown() then win.cog.onClick() end -- (WoW Forever: a tab that is a bag has nothing to set)
        return win, nil, win.settings:IsShown() and 260 or nil
    end
    function B.own.bank_warband()
        local win = bankWindow()
        win.warband.onClick()
        return win
    end
    -- everybody's things: seven characters, two of them on another realm
    local function people()
        local chars, now = {}, env.time()
        for i, c in ipairs({ { "Solaria", "PRIEST", 90 }, { "Emberlynn", "PALADIN", 90 }, { "Brontus", "WARRIOR", 88 }, { "Vexa", "WARLOCK", 80 },
            { "Quill", "ROGUE", 71 }, { "Tidecaller", "SHAMAN", 80, "Silvermoon" }, { "Mosswick", "DRUID", 45, "Silvermoon" } }) do
            local e = { name = c[1], realm = c[4] or "Realm", class = c[2], level = c[3], seen = now - (i - 1) ^ 2 * 86400, bags = {}, worn = {}, bank = {} }
            for id, t in ipairs(THINGS) do
                local n = (id * 7 + i * 11) % 5
                if t[3] == "gear" then
                    if n > 0 then e.worn[id] = { "item:" .. id .. "::::" .. i } end
                    if n > 2 then e.bags[id] = { "item:" .. id, "item:" .. id .. "::::9" } end
                else
                    if n > 1 then e.bags[id] = t[4] * n end
                    if n % 2 == 1 and i < 6 then e.bank[id] = t[4] * (n + 7) end
                end
            end
            if i < 6 then e.bankSeen = e.seen - 86400 * i end
            chars[c[1] .. " - " .. e.realm] = e
        end
        local shared = {}
        for id, t in ipairs(THINGS) do if t[3] ~= "gear" and id % 3 > 0 then shared[id] = t[4] * 31 end end
        rawset(env, "UnitName", function() return "Solaria" end); rawset(env, "GetRealmName", function() return "Realm" end)
        rawset(env, "UnitClass", function() return "Priest", "PRIEST" end); rawset(env, "GetInventoryItemID", function() end)
        ns.DB.sv.global.holdings = { chars = chars, warband = { items = shared, seen = now } }
        ns.DB.sv.global.gold = { ["Solaria - Realm"] = 123456789, ["Vexa - Realm"] = 5e7 }
    end
    local function charsWindow(key, search, view)
        people()
        ns.Holdings.Write = function() end -- (nobody is played here)
        M().db.view = view or "categories"
        local win = M():GetCharactersWindow()
        if not (win and win:IsShown()) then M():ToggleCharacters() end
        win = M():GetCharactersWindow()
        M().PickCharacter(key)
        if search then win.search:SetText(search); win.search:GetScript("OnTextChanged")(win.search, true) end
        M():StyleCharacters(); M():LayoutCharacters()
        return win, function() M().db.view = "categories"; M().PickCharacter(key) end
    end
    function B.own.chars() return charsWindow("Solaria - Realm") end
    function B.own.chars_warband() return charsWindow("warband") end
    function B.own.chars_find() return charsWindow("Solaria - Realm", "o") end
    function B.own.chars_list() return charsWindow("Emberlynn - Realm", nil, "list") end
    function B.RunOwn(wanted)
        local names = { "bags", "bags_drag", "bags_list", "bank", "bank_list", "bank_tab", "bank_warband", "chars", "chars_warband", "chars_find",
            "chars_list" }
        local any = false
        for _, name in ipairs(names) do any = any or wanted(name) end
        if not any then return end
        world()
        local back = realButtons()
        for _, name in ipairs(names) do
            if wanted(name) then
                local ok, win, after, beside = pcall(B.own[name])
                if not ok then
                    print("  error: " .. name .. ": " .. tostring(win))
                else
                    win:ClearAllPoints(); win:SetPoint("CENTER", ctx.UI, "CENTER", 0, 20)
                    ctx.shoot("blizzard_" .. name, win, beside)
                    win:Hide()
                    if after then after() end
                end
            end
        end
        back()
    end
end
