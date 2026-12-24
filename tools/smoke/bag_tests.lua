-- Tests of the bags, the bank and the marks on items (Phoenix_UI_Bags, Core/Marks.lua). The items here lie in slots, are carried
-- by the pointer, sold and marked, as the game's do; how the windows look is tools/windows.py's job (scenes bags, bank …).
return function(T)
    local env, ns, try = T.env, T.ns, T.try
    local B, Marks = ns.modules.Bags, ns.Marks
    local FOREVER = ns.flavor ~= "retail"
    local LAST = FOREVER and 4 or 5 -- (WoW Forever has no reagent bag)
    local Q = { Poor = 0, Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5 }

    ---------------------------------------------------------------- a world of items
    -- id = { name, quality, kind, item level }
    local CLASS = { gear = env.Enum.ItemClass.Armor, food = env.Enum.ItemClass.Consumable, stuff = env.Enum.ItemClass.Tradegoods,
        other = env.Enum.ItemClass.Miscellaneous }
    local THINGS = { [101] = { "Blade", 4, "gear", 720 }, [102] = { "Boots", 2, "gear", 640 }, [103] = { "Tusk", 0, "other" }, [104] = { "Pebble", 0, "other" },
        [105] = { "Flask", 3, "food" }, [106] = { "Tea", 1, "food" }, [107] = { "Ore", 2, "stuff" }, [108] = { "Letter", 1, "other" },
        [109] = { "Key", 1, "other" }, [110] = { "Torn robe", 0, "gear", 5 } }
    local NAMES = { "C_Container", "C_Item", "C_Bank", "C_NewItems", "C_Cursor", "C_CurrencyInfo", "C_MerchantFrame", "ItemLocation", "GetCursorInfo", "ClearCursor",
        "MerchantFrame", "ContainerFrameCombinedBags", "BankFrame", "BankPanel", "InCombatLockdown", "IsAltKeyDown", "NUM_BAG_SLOTS", "NUM_TOTAL_EQUIPPED_BAG_SLOTS",
        "BACKPACK_CONTAINER", "GetMoney", "GetTime", "C_Timer", "CreateFrame", "GetInventoryItemID", "GetInventoryItemLink" }

    -- Runs a test in it: put = { ["bag:slot"] = id }, size = { [bag] = slots }. Everything is as it was afterwards.
    local function world(put, size, fn)
        local saved, w = {}, { held = {}, sold = {}, calls = {}, size = size, combat = false, merchant = false, locked = {}, new = {}, timers = {} }
        for _, n in ipairs(NAMES) do saved[n] = rawget(env, n) end
        local enum = { BankType = rawget(env.Enum, "BankType"), ItemQuality = rawget(env.Enum, "ItemQuality") }
        local db, global = ns.Util.DeepCopy(B.db), ns.Util.DeepCopy(B.global)
        local marks = ns.DB.sv.global.marks
        ns.DB.sv.global.marks = {}
        for at, id in pairs(put) do w.held[at] = { id = id, n = 1 } end
        local function note(what) return function(...) w.calls[#w.calls + 1] = { what, ... } end end
        local function key(bag, slot) return bag .. ":" .. slot end
        local function info(bag, slot)
            local h = w.held[key(bag, slot)]
            local t = h and THINGS[h.id]
            return t and { itemID = h.id, itemName = t[1], quality = t[2], stackCount = h.n, iconFileID = h.id,
                hyperlink = ("|cnIQ%d:|Hitem:%d::%s:|h[%s]|h|r"):format(t[2], h.id, h.gem or "", t[1]),
                isLocked = w.locked[key(bag, slot)] or false, isFiltered = false, isBound = true, hasNoValue = t.priceless or false } or nil
        end
        local function at(l) return l and l.bag and info(l.bag, l.slot) end
        local function idOf(id) return tonumber(tostring(id):match("item:(%d+)") or tostring(id):match("^%d+")) or 0 end
        local function thing(id) return THINGS[idOf(id)] end
        env.Enum.BankType = { Character = 0, Guild = 1, Account = 2 }
        env.Enum.ItemQuality = Q
        for name, value in pairs({
            -- (an item button knows its bag and slot, and is none of the bank's)
            CreateFrame = function(kind, ...)
                local b = T.CreateFrame(kind, ...)
                if kind == "ItemButton" then
                    rawset(b, "GetBankTabID", false)
                    rawset(b, "Initialize", function(_, _, bag, slot)
                        rawset(b, "GetBagID", function() return bag end); rawset(b, "GetID", function() return slot end)
                    end)
                end
                return b
            end,
            NUM_BAG_SLOTS = 4, NUM_TOTAL_EQUIPPED_BAG_SLOTS = LAST, BACKPACK_CONTAINER = 0,
            C_Container = { GetContainerNumSlots = function(bag) return size[bag] or 0 end, GetContainerItemInfo = info,
                GetContainerItemQuestInfo = function(bag, slot) local i = info(bag, slot); return { isQuestItem = i ~= nil and i.itemID == 108, isActive = false } end,
                GetContainerNumFreeSlots = function(bag) local n = 0; for s = 1, size[bag] or 0 do if not info(bag, s) then n = n + 1 end end return n end,
                PickupContainerItem = function(bag, slot)
                    local k = key(bag, slot)
                    local there = w.held[k]
                    w.held[k], w.hand = w.hand and w.hand.item or nil, there and { item = there, bag = bag, slot = slot } or nil
                    note("pick")(bag, slot)
                end,
                UseContainerItem = function(bag, slot) w.sold[#w.sold + 1] = w.held[key(bag, slot)].id; w.held[key(bag, slot)] = nil end,
                SortBags = note("sort"), SortBank = note("sort bank"), SetItemSearch = note("search"),
                GetBackpackSellJunkDisabled = function() return w.leftOut == 0 end, GetBagSlotFlag = function(bag) return w.leftOut == bag end },
            C_Item = { DoesItemExist = function(l) assert(type(l) == "table", "C_Item.DoesItemExist without a location"); return at(l) ~= nil end, GetItemQuality = function(l) local i = at(l); return i and i.quality end,
                GetItemID = function(l) local i = at(l); return i and i.itemID end, GetItemLink = function(l) local i = at(l); return i and i.hyperlink end,
                IsBound = function() return true end, IsBoundToAccountUntilEquip = function() return false end,
                GetCurrentItemLevel = function(l) local i = at(l); return i and THINGS[i.itemID][4] or 0 end,
                GetItemQualityByID = function(id) local t = thing(id); return t and t[2] end,
                GetItemInfo = function(id) local t = thing(id); if t then return t[1], "item:" .. idOf(id), t[2], t[4], 1, "", "", 20 end end,
                GetItemNameByID = function(id) local t = thing(id); return t and t[1] end, RequestLoadItemDataByID = note("load"),
                GetItemIconByID = idOf, GetDetailedItemLevelInfo = function(id) local t = thing(id); return t and t[4] end,
                GetItemCount = function() return 0 end,
                GetItemInfoInstant = function(id)
                    local t = thing(id)
                    if t then return idOf(id), "", "", t[3] == "gear" and "INVTYPE_HEAD" or "", 1, CLASS[t[3]], 0 end
                end },
            ItemLocation = { CreateFromEquipmentSlot = function() return {} end, CreateFromBagAndSlot = function(_, bag, slot)
                return { bag = bag, slot = slot, GetBagAndSlot = function() return bag, slot end }
            end },
            C_NewItems = { IsNewItem = function(bag, slot) return w.new[key(bag, slot)] or false end, RemoveNewItem = function() end },
            C_Cursor = { GetCursorItem = function() return w.hand and w.hand.bag and { GetBagAndSlot = function() return w.hand.bag, w.hand.slot end } or nil end },
            GetCursorInfo = function() if w.hand then return "item", w.hand.item.id, "item:" .. w.hand.item.id end end,
            ClearCursor = function()
                if w.hand and w.hand.bag then w.held[key(w.hand.bag, w.hand.slot)] = w.hand.item end
                w.hand = nil
            end,
            -- (Phoenix's bag window is open while the game's own is)
            ContainerFrameCombinedBags = setmetatable({ IsShown = function() return w.open or false end, IsVisible = function() return false end },
                { __index = T.CreateFrame("Frame", nil, env.UIParent) }),
            MerchantFrame = { IsShown = function() return w.merchant end }, C_MerchantFrame = { SellAllJunkItems = note("sell all") },
            InCombatLockdown = function() return w.combat end, IsAltKeyDown = function() return w.alt or false end,
            GetInventoryItemID = function() end, GetInventoryItemLink = function() end, GetMoney = function() return 12345 end, GetTime = function() return w.now or 100 end,
            C_CurrencyInfo = { GetCoinTextureString = function(v) return tostring(v) end, GetBackpackCurrencyInfo = function() end },
            C_Timer = { After = function(_, f) w.timers[#w.timers + 1] = f end, NewTicker = function() return { Cancel = function() end } end,
                NewTimer = function() return { Cancel = function() end } end },
            C_Bank = { CanViewBank = function() return true end, CanPurchaseBankTab = function() return true end, HasMaxBankTabs = function() return false end,
                FetchPurchasedBankTabData = function(kind)
                    if kind == 0 then return { { ID = 6, name = "One", icon = 1, depositFlags = 0 }, { ID = 7, name = "Two", icon = 2, depositFlags = 0 } } end
                    return { { ID = 13, name = "Ours", icon = 3, depositFlags = 0 } }
                end,
                FetchNextPurchasableBankTabData = function() return { tabCost = 5 } end, ShouldUsePlayerBagsInBank = function() return FOREVER end,
                DoesBankTypeSupportMoneyTransfer = function(kind) return kind == 2 end, DoesBankTypeSupportAutoDeposit = function() return true end,
                CanDepositMoney = function() return true end, CanWithdrawMoney = function() return true end, FetchDepositedMoney = function() return 777 end,
                AutoDepositItemsIntoBank = note("deposit"), CloseBankFrame = note("close"), DepositMoney = note("gold in"), WithdrawMoney = note("gold out"),
                UpdateBankTabSettings = note("tab settings") },
        }) do rawset(env, name, value) end
        function w.run() local t = w.timers; w.timers = {}; for _, f in ipairs(t) do f() end; return #t end -- (the waits that are due)
        function w.said(what) local n = 0; for _, c in ipairs(w.calls) do if c[1] == what then n = n + 1 end end return n end
        B.db.view, B.db.hold, B.db.flow, B.db.emptySlots, B.db.catSort = "categories", true, true, false, "bag"
        B.db.categories, B.db.hiddenCats, B.db.folded = "new,equipment,consumables,reagents,quest,junk,other", "", ""
        B.global.own, B.global.ownCount, B.global.place = {}, 0, {}
        local ok, err = pcall(fn, w)
        w.open, w.merchant, w.combat, w.hand = false, false, false, nil
        B.SyncWindow()
        for _ = 1, 5 do if w.run() == 0 then break end end -- (what still waits would wait for ever)
        for k in pairs(B.db) do B.db[k] = db[k] end
        for k in pairs(B.global) do B.global[k] = nil end
        for k, v in pairs(global) do B.global[k] = v end
        ns.DB.sv.global.marks = marks
        for _, n in ipairs(NAMES) do rawset(env, n, saved[n]) end
        env.Enum.BankType, env.Enum.ItemQuality = enum.BankType, enum.ItemQuality
        B:Refresh()
        if not ok then error(err, 0) end
    end
    local BAGS = { ["0:1"] = 101, ["0:2"] = 102, ["0:3"] = 103, ["0:4"] = 105, ["0:5"] = 106, ["1:1"] = 107, ["1:2"] = 108, ["1:3"] = 109 }
    local SIZE = { [0] = 8, [1] = 6 }
    local function sectionOf(slots, id) for _, rec in ipairs(slots) do if rec.info and rec.info.itemID == id then return rec.cat end end end
    local function blockOf(plan, key)
        for _, band in ipairs(plan.bands) do for _, b in ipairs(band.blocks) do if b.key == key then return b end end end
    end

    ---------------------------------------------------------------- marks
    try("marks on items: what can have which, and what counts as junk", function()
        world(BAGS, SIZE, function()
            local told = 0
            ns.Events:Listen("PUI_MARKS_CHANGED", BAGS, function() told = told + 1 end)
            assert(Marks:Set(101, "keep") and Marks:Get(101) == "keep" and told == 1, "a mark is set and told")
            assert(Marks:Set(101, "keep") and told == 1, "the same mark again is no news")
            assert(not Marks:Set(102, "junk") and Marks:Get(102) == nil, "gear marked as junk: the next pair of those boots would be sold")
            assert(Marks:Set(109, "junk") and not Marks:Set("109", "keep"), "marks go by the item's number")
            local list = Marks:List()
            assert(#list == 2 and list[1].id == 101 and list[2].mark == "junk", "the list of marked items")
            local function junk(id, priceless) return Marks:IsJunk({ itemID = id, quality = THINGS[id][2], hasNoValue = priceless or false }) end
            assert(junk(103) and junk(109) and not junk(106) and not junk(103, true), "grey and marked items are junk, others and worthless ones are not")
            Marks:Set(103, "keep")
            assert(not junk(103), "a kept grey item counts as junk")
            Marks:Set(103, nil)
            assert(Marks:Get(103) == nil and #Marks:List() == 2, "a mark is taken off")
            ns.Events:OffAll(BAGS)
        end)
    end)
    try("marks on items: junk is sold, kept items never", function()
        world(BAGS, SIZE, function(w)
            assert(Marks:SellJunk() == 0, "sold without a merchant")
            w.merchant = true
            assert(Marks:SellJunk() == 1 and w.said("sell all") == 1 and #w.sold == 0, "without marks the game sells its junk itself")
            Marks:Set(103, "keep"); Marks:Set(109, "junk")
            assert(Marks:SellJunk() == 1 and w.said("sell all") == 1 and w.sold[1] == 109 and #w.sold == 1, "with marks: the marked one, not the kept one")
            assert(w.held["0:3"] and w.held["0:3"].id == 103, "the kept grey item is gone")
            assert(Marks:SellJunk() == 0, "nothing left to sell")
        end)
        local many = {}
        for s = 1, 16 do many["0:" .. s] = s % 2 == 0 and 103 or 104 end
        world(many, { [0] = 16 }, function(w)
            Marks:Set(109, "junk"); Marks:Set(104, "keep"); w.merchant = true
            assert(Marks:SellJunk() == 8 and #w.sold == 6, "the server drops what comes too fast: six at once")
            w.held["0:14"] = { id = 101, n = 1 } -- (something else lies there by now)
            w.run()
            assert(#w.sold == 7 and w.held["0:14"].id == 101, "a slot whose item changed was sold")
            w.leftOut = 0
            assert(select(1, Marks:Junk())[1] == nil, "a bag left out of selling junk (the game's bag menu) is sold")
        end)
    end)
    try("marks on items: a kept item is not deleted", function()
        world(BAGS, SIZE, function(w)
            Marks:Set(101, "keep")
            env.C_Container.PickupContainerItem(0, 1)
            T.fire("DELETE_ITEM_CONFIRM", "Blade", 4, 0, 0)
            assert(w.hand == nil and w.held["0:1"].id == 101, "the kept item is still on the pointer, one click from being deleted")
            env.C_Container.PickupContainerItem(0, 2)
            T.fire("DELETE_ITEM_CONFIRM", "Boots", 2, 0, 0)
            assert(w.hand and w.hand.item.id == 102, "any item is kept")
        end)
    end)

    try("marks on items: the tooltip says so", function()
        world(BAGS, SIZE, function()
            local lines = {}
            local tip = { AddLine = function(_, text, r) lines[#lines + 1] = text; assert(type(r) == "number", "a line without its colour") end }
            Marks:Set(101, "keep"); Marks:Set(109, "junk")
            for _, id in ipairs({ 101, 102, 109 }) do ns.modules.Tooltip:AddMark(tip, { id = id }) end
            ns.modules.Tooltip:AddMark(tip, nil)
            assert(#lines == 2 and lines[1] == ns.L.MARK_TIP_KEPT and lines[2] == ns.L.MARK_TIP_JUNK, "lines: " .. table.concat(lines, " / "))
        end)
    end)

    ---------------------------------------------------------------- categories
    try("bags: every item finds its category", function()
        world(BAGS, SIZE, function(w)
            w.new["0:5"] = true
            Marks:Set(109, "junk")
            local slots = B:ReadSlots()
            assert(#slots == 14, "slots read: " .. #slots)
            for id, want in pairs({ [101] = "equipment", [103] = "junk", [105] = "consumables", [106] = "new", [107] = "reagents", [108] = "quest", [109] = "junk" }) do
                assert(sectionOf(slots, id) == want, THINGS[id][1] .. " lies in " .. tostring(sectionOf(slots, id)))
            end
            B:HideCategory("new", true); B:HideCategory("quest", true)
            slots = B:ReadSlots()
            assert(sectionOf(slots, 106) == "consumables" and sectionOf(slots, 108) == "other", "the items of a hidden category")
            assert(B:CategoryHidden("quest") and not B:CategoryHidden("other"), "Other cannot be hidden")
        end)
    end)
    try("bags: categories of your own", function()
        world(BAGS, SIZE, function()
            assert(B:AddCategory("  ") == nil and B:AddCategory(nil) == nil, "a category without a name")
            local key = B:AddCategory("|cffff0000Raid|r night with a very long name")
            assert(key and B:CategoryLabel(key) == "cffff0000Raidr night wit" or B:CategoryLabel(key) and #B:CategoryLabel(key) <= 24, "the name: " .. tostring(B:CategoryLabel(key)))
            assert(not B:CategoryLabel(key):find("|", 1, true), "a colour code got into the name")
            local order = B:CategoryOrder()
            assert(order[1] == "new" and order[2] == key and #order == 8, "it stands right after New: " .. table.concat(order, ","))
            assert(B:Place(105, key) and sectionOf(B:ReadSlots(), 105) == key, "the flask is not in it")
            assert(B:Place(105, "consumables") and next(B.global.place) == nil and sectionOf(B:ReadSlots(), 105) == "consumables", "back on its own heading nothing is remembered")
            B:Place(105, key); B:Place(107, key)
            assert(B:RenameCategory(key, "Flasks") and B:CategoryLabel(key) == "Flasks" and not B:RenameCategory(key, " "), "renamed")
            assert(B:MoveCategory(key, 1) and B:CategoryOrder()[3] == key and not B:MoveCategory("new", -1), "moved down one place")
            assert(B:DeleteCategory(key) and not B:DeleteCategory(key), "deleted once")
            assert(next(B.global.place) == nil and sectionOf(B:ReadSlots(), 107) == "reagents" and not B.db.categories:find(key, 1, true), "its items went home")
            assert(B:AddCategory("Again") ~= key, "a key is used twice: what was put into the old one would come back")
        end)
    end)
    try("bags: what a drop on a heading does", function()
        world(BAGS, SIZE, function()
            local ok, why = B:Place(102, "junk")
            assert(not ok and why == "BAGS_PLACE_GEAR" and Marks:Get(102) == nil, "gear on Junk")
            assert(B:Place(109, "junk") and Marks:Get(109) == "junk" and sectionOf(B:ReadSlots(), 109) == "junk", "the key is junk now")
            assert(B:Place(109, "other") and Marks:Get(109) == nil and sectionOf(B:ReadSlots(), 109) == "other", "and no longer")
            assert(B:Place(103, "other") and Marks:Get(103) == "keep" and sectionOf(B:ReadSlots(), 103) == "other", "a grey item taken out of Junk is kept")
            assert(B:Place(103, "junk") and Marks:Get(103) == nil and sectionOf(B:ReadSlots(), 103) == "junk", "and put back")
            assert(not B:Place(105, "new") and not B:Place(105, "nowhere") and not B:Place(nil, "other"), "places that are none")
        end)
    end)

    ---------------------------------------------------------------- the plan
    -- heights as they are drawn: a heading, the slots, the gap
    local METRICS = { cols = 12, wide = 39, step = 39, gap = 3, between = 14, head = 20, after = 6, label = function() return 60 end, rows = 8 }
    try("bags: sections stand side by side where that saves room", function()
        local seed = 7
        local function random(n) seed = (seed * 1103515245 + 12345) % 2147483648; return seed % n + 1 end
        for _ = 1, 60 do
            local sections, alone = {}, 0
            for i = 1, random(8) do
                local list = {}
                for n = 1, random(3) == 1 and random(40) or random(9) do list[n] = { id = i .. ":" .. n } end
                sections[i] = { key = "s" .. i, label = "x", slots = list, count = #list }
                alone = alone + METRICS.head + METRICS.after + math.ceil(#list / METRICS.cols) * METRICS.step
            end
            local plan = B:Plan(sections, METRICS)
            local at = 0
            for _, band in ipairs(plan.bands) do
                local right = -METRICS.between
                for _, b in ipairs(band.blocks) do
                    at = at + 1
                    assert(b.key == "s" .. at, "the order changed")
                    assert(#b.cells == #sections[at].slots, "slots lost")
                    assert(b.x >= right + METRICS.between - 0.01 or b.x == 0, "two sections over each other")
                    right = b.x + b.width
                    assert(right <= METRICS.cols * METRICS.wide - METRICS.gap + 0.01, "wider than the window: " .. right)
                    assert(b.cols * METRICS.wide - METRICS.gap <= b.width + 0.01 or #band.blocks == 1, "slots stand outside their section")
                end
            end
            assert(at == #sections, "sections lost")
            assert(B.PlanHeight(plan, METRICS) <= alone, "taller than one below the other")
        end
        local two = { { key = "a", label = "x", slots = { 1, 2 }, count = 2 }, { key = "b", label = "x", slots = { 1, 2 }, count = 2 } }
        for _, s in ipairs(two) do for i = 1, 2 do s.slots[i] = { id = s.key .. i } end end
        assert(#B:Plan(two, METRICS).bands == 1, "two small sections on two lines")
        local off = setmetatable({ rows = 0 }, { __index = METRICS })
        assert(#B:Plan(two, off).bands == 2, "side by side although that is switched off")
    end)
    try("bags: nothing moves while the window is open", function()
        world(BAGS, SIZE, function(w)
            local slots = B:ReadSlots()
            local plan = B:Plan(B:Sections(slots), METRICS)
            local food = blockOf(plan, "consumables")
            assert(#food.cells == 2 and food.cells[1] == "0:4" and food.cells[2] == "0:5", "flask and tea")
            -- the flask is drunk: its cell stays, the tea does not move
            w.held["0:4"] = nil
            slots = B:ReadSlots(); B:Hold(plan, slots, B:Sections(slots), METRICS)
            assert(food.cells[1] == "0:4" and food.cells[2] == "0:5", "the free slot keeps the place of the flask")
            -- another item falls into that slot: it goes to its own section, and the cell stays empty
            w.held["0:4"] = { id = 101, n = 1 }
            slots = B:ReadSlots(); B:Hold(plan, slots, B:Sections(slots), METRICS)
            local gear = blockOf(plan, "equipment")
            assert(food.cells[1] == false and food.cells[2] == "0:5" and gear.cells[#gear.cells] == "0:4", "the blade is in " .. tostring(food.cells[1]))
            -- more food takes the empty cell
            w.held["1:5"] = { id = 105, n = 1 }
            slots = B:ReadSlots(); B:Hold(plan, slots, B:Sections(slots), METRICS)
            assert(food.cells[1] == "1:5" and #food.cells == 2, "the new flask")
            -- a new item that is looked at stays where it is
            w.new["1:6"], w.held["1:6"] = true, { id = 106, n = 1 }
            slots = B:ReadSlots(); B:Hold(plan, slots, B:Sections(slots), METRICS)
            local new = blockOf(plan, "new")
            assert(new and new.cells[1] == "1:6" and plan.bands[#plan.bands].blocks[1] == new, "a section that was not there comes last")
            w.new["1:6"] = nil
            slots = B:ReadSlots(); B:Hold(plan, slots, B:Sections(slots), METRICS)
            assert(new.cells[1] == "1:6" and #food.cells == 2, "the tea jumped away under the pointer")
            -- every slot is somewhere, and only once
            local seen, n = {}, 0
            for _, band in ipairs(plan.bands) do for _, b in ipairs(band.blocks) do for _, id in ipairs(b.cells) do
                if id then assert(not seen[id], id .. " stands twice"); seen[id] = true; n = n + 1 end
            end end end
            for _, rec in ipairs(slots) do assert(seen[rec.id] or not rec.info, "slot " .. rec.id .. " is nowhere") end
        end)
    end)

    ---------------------------------------------------------------- the window
    -- the buttons that can be seen, by slot
    local function drawn(win)
        local out = {}
        win.grid:EachShown(function() end)
        for bag, list in pairs(win.grid.buttons) do for slot, b in pairs(list) do if b:IsShown() then out[bag .. ":" .. slot] = b end end end
        return out
    end
    local function openBags(w)
        B:EnableWindow()
        w.open = true
        B.SyncWindow(); B:Layout()
        assert(B:GetWindow():IsShown(), "the window did not open with the game's bags")
        return B:GetWindow()
    end
    try("phoenix bag window", function()
        world(BAGS, SIZE, function(w)
            local win = openBags(w)
            local seen = drawn(win)
            for at in pairs(BAGS) do assert(seen[at], "slot " .. at .. " is not drawn") end
            local n = 0
            for _ in pairs(seen) do n = n + 1 end
            assert(n == 9, "eight items and one tile for the free slots, not " .. n)
            B.db.emptySlots = true; win.grid:Forget(); B:Layout()
            n = 0
            for _ in pairs(drawn(win)) do n = n + 1 end
            assert(n == 14, "all slots, not " .. n)
            B.db.emptySlots = false; win.grid:Forget(); B:Layout()
            -- a section is folded away: its heading stays
            win.grid:Fold("consumables")
            seen = drawn(win)
            assert(not seen["0:4"] and not seen["0:5"] and seen["0:1"] and B:IsFolded("consumables"), "folded")
            win.grid:Fold("consumables")
            assert(drawn(win)["0:4"] and not B:IsFolded("consumables"), "unfolded")
            -- in a fight nothing is made, moved, shown or hidden: a slot only repaints what it holds
            w.combat = true
            local made, before = #T.frames, drawn(win)
            w.held["0:4"], w.held["1:4"] = nil, { id = 105, n = 1 }
            B:Layout()
            assert(#T.frames == made, "a protected button was made in combat")
            local after = drawn(win)
            for at in pairs(before) do assert(after[at], "a button was hidden in combat") end
            for at in pairs(after) do assert(before[at], "a button was shown in combat") end
            w.combat = false
            T.fire("PLAYER_REGEN_ENABLED")
            assert(drawn(win)["1:4"], "after the fight the new flask is there")
        end)
    end)
    try("bags: as a list, every item a line with its name", function()
        world(BAGS, SIZE, function(w)
            B.db.view, B.db.listWidth, B.db.slotSize = "list", 200, 40
            w.held["0:5"].n = 20
            local win = openBags(w)
            local seen, words = drawn(win), B._Lines
            local flask, tea, blade = seen["0:4"], seen["0:5"], seen["0:1"]
            assert(flask and tea and blade and win.grid.m.list, "no list")
            assert(words[flask]:IsShown() and words[flask].name:GetText() == "Flask" and words[flask].info:GetText() == nil, "one flask")
            assert(words[tea].info:GetText() == "20" and not (tea.Count and tea.Count:IsShown()), "twenty teas, said once")
            assert(words[blade].info:GetText() == "720", "the item level of gear")
            local inset
            rawset(tea, "SetHitRectInsets", function(_, _, right) inset = right end)
            win.grid:Forget(); B:Layout()
            rawset(tea, "SetHitRectInsets", nil)
            assert(inset == 24 - 200, "the whole line is not the button: " .. tostring(inset)) -- (an icon of 24 in a line of 200)
            tea:GetScript("OnEnter")(tea)
            assert(words[tea].glow:IsShown(), "the line under the pointer")
            tea:GetScript("OnLeave")(tea)
            assert(not words[tea].glow:IsShown(), "and no longer")
            -- in a fight the words follow what the slot holds
            w.combat, w.held["0:5"] = true, { id = 105, n = 3 }
            B:Layout()
            assert(words[tea].name:GetText() == "Flask" and words[tea].info:GetText() == "3", "the line tells of an item that is gone")
            w.combat = false
            T.fire("PLAYER_REGEN_ENABLED")
            -- too much for one screen: tiles
            local slots, height = B:ReadSlots(), 60
            local sections = B:Sections(slots)
            local _, m = B:PlanWithin(sections, 12, height, 1)
            assert(not m.list, "a list taller than the screen")
            _, m = B:PlanWithin(sections, 12, 2000, 1)
            assert(m.list and m.cols == 1 and m.wide == 216, "a short list needs one column")
            -- back to tiles, live: the words go, the numbers are on the icons again
            B.db.view = "categories"
            B:Refresh(); w.run()
            assert(not win.grid.m.list and not words[tea]:IsShown(), "tiles with words beside them")
        end)
    end)
    try("bags: what the pointer carries can be dropped on the window", function()
        world(BAGS, SIZE, function(w)
            local win = openBags(w)
            T.fire("CURSOR_CHANGED")
            assert(not win.addBox:IsShown() and not win.keepBox:IsShown() and win.money:IsShown(), "places to drop with empty hands")
            env.C_Container.PickupContainerItem(0, 4)
            T.fire("CURSOR_CHANGED")
            assert(win.addBox:IsShown() and win.keepBox:IsShown() and not win.money:IsShown(), "no places to drop")
            win.keepBox:GetScript("OnReceiveDrag")(win.keepBox)
            assert(Marks:Get(105) == "keep" and w.held["0:4"].id == 105 and not w.hand, "kept, and back in its slot")
            -- on a heading
            env.C_Container.PickupContainerItem(1, 3)
            local head
            for _, h in ipairs(win.grid.heads) do if h:IsShown() and h.key == "consumables" then head = h end end
            head:GetScript("OnReceiveDrag")(head)
            assert(sectionOf(B:ReadSlots(), 109) == "consumables" and w.held["1:3"].id == 109, "the key lives with the consumables now")
            -- in a new category
            local W, asked = ns.Widgets, nil
            local ask = W.Ask
            W.Ask = function(o) asked = ask(o); return asked end
            env.C_Container.PickupContainerItem(0, 5)
            win.addBox:GetScript("OnClick")(win.addBox)
            assert(not w.hand, "the item is still on the pointer while the name is asked for")
            W.Ask = ask
            assert(asked and asked:IsShown(), "no question for the name")
            asked.input:SetValue("Tea time"); asked.ok.onClick()
            assert(B:CategoryLabel("own1") == "Tea time" and sectionOf(B:ReadSlots(), 106) == "own1", "the tea is not in its category")
        end)
    end)
    try("bags: a kept item is not sold by a click", function()
        world(BAGS, SIZE, function(w)
            local win = openBags(w)
            local button = win.grid.buttons[0][1]
            local function shieldOf(b) return B._Deco[b].shield end
            assert(not shieldOf(button), "a shield without need")
            Marks:Set(101, "keep"); B:Layout()
            assert(not shieldOf(button) or not shieldOf(button):IsShown(), "a kept item cannot be equipped away from the merchant")
            w.merchant = true
            B:Layout()
            local shield = shieldOf(button)
            assert(shield and shield:IsShown(), "at the merchant a click sells the kept item")
            shield:GetScript("OnClick")(shield, "RightButton")
            assert(#w.sold == 0 and Marks:Get(101) == "keep", "sold")
            w.alt = true
            shield:GetScript("OnClick")(shield, "LeftButton")
            assert(Marks:Get(101) == nil, "Alt-click lets it go")
            w.alt = false; B:Layout()
            assert(not shield:IsShown(), "the shield stayed")
            w.merchant = false
        end)
    end)
    try("bags: the settings know the marked items", function()
        world(BAGS, SIZE, function()
            local rows = {}
            for _, item in ipairs(ns.options.Bags) do rows[item.label or ""] = item end
            local kept, junk = rows.BAGS_KEPT, rows.BAGS_MARKED_JUNK
            assert(kept and junk, "the two lists are not on the page")
            kept.set(B, "101, 105"); junk.set(B, "109, 102")
            assert(Marks:Get(101) == "keep" and Marks:Get(105) == "keep" and Marks:Get(109) == "junk" and Marks:Get(102) == nil, "set from the page")
            assert(kept.get(B) == "101, 105" and junk.get(B) == "109", "read back: " .. kept.get(B) .. " / " .. junk.get(B))
            kept.set(B, "105")
            assert(Marks:Get(101) == nil and Marks:Get(105) == "keep" and Marks:Get(109) == "junk", "one taken off its list")
            assert(#kept.source() == 8, "the picker offers what is in the bags")
        end)
    end)

    ---------------------------------------------------------------- the bank
    -- (WoW Forever: the second tab is a bag in slot 2 of the bank)
    local BANK = { [env.Enum.BagIndex.Characterbanktab .. ":2"] = FOREVER and 109 or nil, ["0:1"] = 101, ["0:2"] = 106, ["6:1"] = 105, ["6:3"] = 107, ["7:2"] = 105, ["13:1"] = 109 }
    local BANK_SIZE = { [0] = 4, [6] = 4, [7] = 4, [13] = 4 }
    local function openBank(w)
        local shown = true
        rawset(env, "BankFrame", setmetatable({ IsShown = function() return shown end }, { __index = T.CreateFrame("Frame", nil, env.UIParent) }))
        w.leave = function() shown = false; B:SyncBank() end
        B.db.bankWindow = true
        B:SyncBank(); w.run()
        return B:GetBankWindow()
    end
    try("phoenix bank window", function()
        world(BANK, BANK_SIZE, function(w)
            assert(#B.BankTabs(0) == 2 and B.BankTabs(0)[1].ID == 6 and #B.BankTabs(nil) == 0, "bank tabs read")
            local win = openBank(w)
            assert(win and win:IsShown() and ns.Skin:IsTucked(env.BankFrame), "the bank window does not stand in for the game's")
            local seen = drawn(win)
            assert(seen["6:1"] and seen["6:3"] and seen["7:2"] and not seen["13:1"], "everything of the character's bank at once")
            win.icons[2]:GetScript("OnClick")(win.icons[2])
            seen = drawn(win)
            assert(seen["7:1"] and seen["7:2"] and seen["7:4"] and not seen["6:1"], "one tab, slot by slot")
            assert(win.cog:IsShown() == not FOREVER, "the settings of a tab (WoW Forever's tabs are bags)")
            win.all.onClick()
            assert(drawn(win)["6:1"], "back to all of them")
            win.warband.onClick()
            seen = drawn(win)
            assert(seen["13:1"] and not seen["6:1"] and win.gold:IsShown(), "the account's bank, which takes gold")
            win.gold:SetValue("3"); win.goldIn.onClick()
            assert(w.said("gold in") == 1 and w.calls[#w.calls][3] == 30000 and win.gold:GetText() == "", "three gold")
            win.deposit.onClick(); win.sort.onClick()
            assert(w.said("deposit") == 1 and w.said("sort bank") == 1 and w.calls[#w.calls][2] == 2, "deposit and clean up are for the open bank")
            win.character.onClick()
            assert(not win.gold:IsShown() and drawn(win)["6:1"], "the character's bank again")
            -- an item from the bags let go on a heading goes into the first free slot
            env.C_Container.PickupContainerItem(0, 2)
            local head
            for _, h in ipairs(win.grid.heads) do if h:IsShown() and h.key == "consumables" then head = h end end
            head:GetScript("OnReceiveDrag")(head)
            assert(w.held["6:2"] and w.held["6:2"].id == 106 and not w.held["0:2"] and not w.hand, "the tea is not in the bank")
            -- live off and on, the arrow, and the end of the visit
            B.db.bankWindow = false; B:Refresh()
            assert(not win:IsShown() and not ns.Skin:IsTucked(env.BankFrame), "switched off, the game's bank is not back")
            B.db.bankWindow = true; B:Refresh()
            assert(win:IsShown(), "switched on again")
            win.blizz.onClick()
            assert(not win:IsShown() and not ns.Skin:IsTucked(env.BankFrame), "the game's bank for this visit")
            T.fire("BANKFRAME_OPENED"); w.run()
            assert(win:IsShown(), "at the next visit Phoenix's is back")
            w.leave()
            assert(not win:IsShown(), "the bank is closed")
        end)
    end)
    if FOREVER then
        try("bags: the bank's tabs are bags on WoW Forever", function()
            world(BANK, BANK_SIZE, function(w)
                local hold = env.Enum.BagIndex.Characterbanktab
                local win = openBank(w)
                win.icons[2]:GetScript("OnDragStart")(win.icons[2])
                assert(w.hand and w.hand.item.id == 109 and not w.held[hold .. ":2"], "the bag does not come out")
                win.icons[2]:GetScript("OnReceiveDrag")(win.icons[2])
                assert(not w.hand and w.held[hold .. ":2"].id == 109, "nor go back in")
                win.icons[1]:GetScript("OnDragStart")(win.icons[1])
                assert(not w.hand, "the first tab is the bank itself")
                w.leave()
            end)
        end)
    else
        try("bags: the settings of a bank tab", function()
            world(BANK, BANK_SIZE, function(w)
                local win = openBank(w)
                win.icons[1]:GetScript("OnClick")(win.icons[1])
                win.cog.onClick()
                assert(win.settings:IsShown() and win.settings.name:GetText() == "One", "the pane of the first tab")
                win.settings.name:SetValue("Raid gear")
                win.settings.checks[3]:SetValue(true)
                win.settings.save.onClick()
                local call = w.calls[#w.calls]
                assert(call[1] == "tab settings" and call[3] == 6 and call[4] == "Raid gear" and call[6] == win.settings.checks[3].flag, "saved: " .. tostring(call[6]))
                assert(not win.settings:IsShown(), "the pane is still there")
                w.leave()
            end)
        end)
    end

    ---------------------------------------------------------------- what every character of the account has (Core/Holdings.lua)
    local H = ns.Holdings
    local ME = ns.Util.PlayerKey()
    -- two others beside the one that is played
    local function people(fn)
        local g = ns.DB.sv.global
        local keep, gold = g.holdings, g.gold
        g.holdings = { warband = {}, chars = {
            ["Aa - Realm"] = { name = "Aa", realm = "Realm", class = "ROGUE", level = 20, seen = 5, bags = { [105] = 3, [101] = { "item:101::7:" } }, worn = {},
                bank = { [105] = 20, [107] = 4 }, bankSeen = 6 },
            ["Bb - Far"] = { name = "Bb", realm = "Far", class = "MAGE", level = 90, seen = 9, bags = { [106] = 1 }, worn = { [101] = { "item:101:::" } } } } }
        g.gold = { ["Aa - Realm"] = 77 }
        local ok, err = pcall(fn, g.holdings)
        g.holdings, g.gold = keep, gold
        if not ok then error(err, 0) end
    end
    try("holdings: a character writes down what it has", function()
        world(BANK, BANK_SIZE, function(w)
            people(function(store)
                rawset(env, "GetInventoryItemID", function(_, slot) return slot == 1 and 102 or nil end)
                rawset(env, "GetInventoryItemLink", function() return "|cnIQ2:|Hitem:102::3:|h[Boots]|h|r" end)
                w.held["0:3"], w.held["0:4"], w.held["0:2"].n = { id = 106, n = 5 }, { id = 101, n = 1, gem = 9 }, 15
                H:Write()
                local bags, worn = H:In(ME, "bags"), H:In(ME, "worn")
                assert(bags[106] == 20, "two stacks of tea are one number")
                assert(type(bags[101]) == "table" and #bags[101] == 2 and bags[101][1] ~= bags[101][2] and bags[101][1]:find("^item:101"), "two blades, each with its own link")
                assert(worn[102][1] == "item:102::3:" and store.chars[ME].class == "MAGE" and store.chars[ME].seen, "what is worn, and who it is")
                -- the bank only while it is open
                H:Keep("bags", false); H:Keep("tooltip", false)
                H:Keep("test", true)
                w.run()
                assert(not store.chars[ME].bank and H:IsOn(), "a bank nobody has opened")
                T.fire("BANKFRAME_OPENED"); w.run()
                assert(H:In(ME, "bank")[105] == 2 and store.chars[ME].bankSeen and H:In(H.WARBAND)[109] == 1 and H:WarbandSeen(), "both banks")
                w.held["6:4"] = { id = 105, n = 7 }
                T.fire("BAG_UPDATE_DELAYED")
                assert(H:In(ME, "bank")[105] == 9, "a deposit is written down at once")
                T.fire("BANKFRAME_CLOSED")
                w.held["6:4"] = nil
                T.fire("BAG_UPDATE_DELAYED")
                assert(H:In(ME, "bank")[105] == 9, "after the visit it stays as it was")
                -- in a fight nothing is read
                w.held["0:2"], w.combat = nil, true
                T.fire("BAG_UPDATE_DELAYED"); w.run()
                assert(H:In(ME, "bags")[106] == 20, "read in combat")
                w.combat = false; T.fire("PLAYER_REGEN_ENABLED")
                assert(H:In(ME, "bags")[106] == 5, "and after it: " .. tostring(H:In(ME, "bags")[106]))
                -- bags the client does not have yet are not empty bags
                local size = w.size[0]; w.size[0] = 0
                H:Write()
                assert(H:In(ME, "bags")[106] == 5, "everything forgotten at a loading screen")
                w.size[0] = size
                H:Keep("test", false)
                assert(not H:IsOn(), "still writing although nobody shows it")
                w.held["0:3"] = nil; T.fire("BAG_UPDATE_DELAYED"); w.run()
                assert(H:In(ME, "bags")[106] == 5, "off is off")
            end)
        end)
        ns.modules.Tooltip:KeepCounts(); B:RefreshCharacters()
    end)
    try("holdings: who else has it, and on the item's tooltip", function()
        world(BAGS, SIZE, function()
            people(function(store)
                H:Write()
                local flasks, blades = H:Others(105), H:Others(101)
                assert(#flasks == 1 and flasks[1].name == "Aa" and flasks[1].total == 23 and flasks[1].bank == 20, "23 flasks with Aa")
                assert(#blades == 2 and #H:Others(104) == 0, "two others have a blade, nobody a pebble")
                local TT, lines = ns.modules.Tooltip, {}
                local tip = { AddDoubleLine = function(_, a, b) lines[#lines + 1] = a .. "=" .. b end, AddLine = function() end }
                TT:AddOthers(tip, 101, 1)
                assert(#lines == 3 and lines[1]:find("Aa=") and lines[2]:find("Bb %(Far%)=") and lines[3]:find("=3$"), "lines: " .. table.concat(lines, ", "))
                lines = {}
                TT:AddOthers(tip, 104, 0)
                assert(#lines == 0, "nobody has it, nothing to say")
                for i = 1, 8 do store.chars["C" .. i .. " - Realm"] = { name = "C" .. i, realm = "Realm", class = "MAGE", bags = { [109] = i } } end
                TT:AddOthers(tip, 109, 1)
                assert(#lines == 8 and lines[1]:find("^C8=") and lines[7]:find("=3$") and lines[8]:find("=37$"), "six of eight, the rest in one line: " .. table.concat(lines, ", "))
                -- a hearthstone: everybody has one of his own
                local info = env.C_Item.GetItemInfo
                env.C_Item.GetItemInfo = function(id) return "Stone", "item:" .. id, 1, 1, 1, "", "", 1, "", 1, 1, 15, 0, env.Enum.ItemBind.OnAcquire end
                lines = {}
                TT:AddOthers(tip, 109, 1)
                env.C_Item.GetItemInfo = info
                assert(#lines == 0, "a line for every hearthstone")
            end)
        end)
    end)
    try("your characters: the window", function()
        world(BAGS, SIZE, function(w)
            people(function()
                local L = ns.L
                B:ToggleCharacters()
                local win = B:GetCharactersWindow()
                win:GetScript("OnShow")(win)
                local function names() local out = {}; for _, r in ipairs(win.rows) do if r:IsShown() then out[#out + 1] = r.c.name end end return table.concat(out, " ") end
                local function tiles()
                    local out = {}
                    for _, b in pairs(drawn(win)) do local n = b.name or "?"; out[n] = (out[n] or 0) + 1 end
                    return out
                end
                assert(win:IsShown() and names() == "Tester Bb Aa", "yourself first, then the last played: " .. names())
                assert(tiles().Blade == 1 and tiles().Flask == 1, "your own things")
                B.PickCharacter("Aa - Realm")
                local t = tiles()
                assert(t.Blade == 1 and t.Flask == 1 and t.Ore == 1 and not t.Tea, "Aa's bags and bank")
                local flask
                for _, b in pairs(drawn(win)) do if b.name == "Flask" then flask = b end end
                assert(flask.Count:GetText() == "23" and win.money:GetText() == "77", "3 in the bags and 20 in the bank; the gold")
                win.tabs[4].onClick()
                assert(not tiles().Blade and tiles().Ore == 1, "the bank alone")
                win.tabs[1].onClick()
                -- one search over everybody
                win.search:SetText("BLA"); win.search:GetScript("OnTextChanged")(win.search, true)
                assert(tiles().Blade == 3 and not tiles().Flask and win.rows[1].hits:GetText() == "1", "three blades with three characters")
                assert(win.seen:GetText():find("3$") and not win.tabs[1]:IsShown(), "how many in all")
                win.search:SetText("xyz"); win.search:GetScript("OnTextChanged")(win.search, true)
                assert(win.empty:IsShown() and win.empty:GetText() == L.CHARS_NO_HIT, "nobody has it")
                win.rows[2]:GetScript("OnClick")(win.rows[2], "LeftButton")
                assert(win.search:GetText() == "" and tiles().Tea == 1 and tiles().Blade == 1, "a click on a name ends the search")
                -- a name the client has not loaded yet is asked for once, and the window follows when it comes
                local nameByID = env.C_Item.GetItemNameByID
                env.C_Item.GetItemNameByID = function(id) if id ~= 107 then return nameByID(id) end end
                B.PickCharacter("Aa - Realm"); B:LayoutCharacters()
                assert(w.said("load") == 1 and not tiles().Ore, "asked " .. w.said("load") .. " times")
                env.C_Item.GetItemNameByID = nameByID
                T.fire("ITEM_DATA_LOAD_RESULT", 107, true); w.run()
                assert(tiles().Ore == 1, "the name has come and the tile does not know it")
                -- forgetting one asks first
                local W, q = ns.Widgets, nil
                local ask = W.Ask
                W.Ask = function(o) q = o end
                win.rows[1]:GetScript("OnClick")(win.rows[1], "RightButton")
                assert(not q, "the one you play is not forgotten")
                win.rows[2]:GetScript("OnClick")(win.rows[2], "RightButton")
                W.Ask = ask
                q.onOk(); w.run()
                assert(names() == "Tester Aa", "Bb is still there: " .. names())
                -- the switch closes the window and takes the buttons away
                B.db.characters = false; B:RefreshCharacters()
                assert(not win:IsShown(), "off")
                B.db.characters = true; B:RefreshCharacters()
                assert(B.Ago(env.time()) == L.CHARS_TODAY and B.Ago(env.time() - 86400) == L.CHARS_YESTERDAY and B.Ago(env.time() - 5 * 86400):find("5"), "how long ago")
            end)
        end)
    end)
end
