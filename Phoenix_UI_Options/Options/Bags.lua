local _, ns = ...
local L, W = ns.L, ns.Widgets
local Opt = ns.Opt

-- A setting owned by another module, mirrored here with a link to its page (no second copy of the setting).
local function mirror(moduleKey, key, row)
    local other = ns.modules[moduleKey]
    local target
    for _, item in ipairs(ns.options[moduleKey] or {}) do if item.key == key then target = item end end
    return Opt.With({ type = "toggle", default = true,
        get = function() return other.db[key] and true or false end, set = function(_, v) ns.DB:Set(other, key, v) end,
        disabled = function() return not other:IsEnabled() end, link = { key = moduleKey, item = target } }, row)
end

local function openLayout()
    local movers = ns:GetModule("Movers")
    if not movers or not movers:IsEnabled() then
        ns.Config:SetStatus(L.AB_LAYOUT_NEEDS_MOVERS, "state.warning", "warning")
        return
    end
    ns.Config.frame:Hide()
    movers:SetUnlocked(true)
end

local function phoenixOff(m) return not m:UsesWindow() end
local function windowsOff(m) return not (m:UsesWindow() or m.db.bankWindow) end
local function categoriesOff(m) return not m:InCategories() end
local function listOff(m) return not m:IsList() end
local function listOn(m) return m:IsList() end
local function skinOff(m) return not m.db.skin end

local VIEWS = {
    { value = "blizzard", label = "BAGS_VIEW_BLIZZARD" }, { value = "combined", label = "BAGS_VIEW_COMBINED" },
    { value = "categories", label = "BAGS_VIEW_CATEGORIES" }, { value = "list", label = "BAGS_VIEW_LIST" },
}
local CAT_SORT = {
    { value = "bag", label = "BAGS_SORT_BAG" }, { value = "quality", label = "BAGS_SORT_QUALITY" },
    { value = "ilvl", label = "BAGS_SORT_ILVL" }, { value = "name", label = "BAGS_SORT_NAME" },
}
local NEW_GLOW = {
    { value = "phoenix", label = "BAGS_NEW_PHOENIX" }, { value = "blizzard", label = "BAGS_NEW_BLIZZARD" },
    { value = "off", label = "OFF" },
}

-- Category chips: drag to reorder, right-click to merge a category into "Other" (dimmed) or bring it back.
local function categoryRow(row, m)
    local h = W:OrderChips(row, {
        order = function() return m:CategoryOrder() end,
        label = function(key) return m:CategoryLabel(key) end,
        dimmed = function(key) return m:CategoryHidden(key) end,
        tip = function(key) return m:OwnCategory(key) and L.BAGS_CATEGORIES_OWN_TIP or L.BAGS_CATEGORIES_TIP end,
        add = { label = L.BAGS_NEW_CATEGORY, onClick = function() m:AskCategory() end },
        onReorder = function(list) ns.DB:Set(m, "categories", table.concat(list, ",")) end,
        onRightClick = function(key, chip)
            if m:OwnCategory(key) then m.HeadingMenu(chip, key)
            elseif key ~= "other" then m:HideCategory(key, not m:CategoryHidden(key)) end
        end,
    })
    ns.Events:Listen("PUI_SETTING_CHANGED", h, function(_, _, key) if key == "Bags" then h:Layout() end end)
    return h
end

-- Everything in the bags, each item once, for the picker of the two lists below.
local function inBags()
    local out, seen = {}, {}
    for bag = BACKPACK_CONTAINER, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and not seen[info.itemID] then
                seen[info.itemID] = true
                out[#out + 1] = { id = info.itemID, name = info.itemName or tostring(info.itemID), icon = info.iconFileID }
            end
        end
    end
    return out
end

-- The items that wear a mark (Core/Marks.lua), as a list of tiles.
local function marked(mark, row)
    row.items, row.rows, row.source, row.default = true, 1, inBags, ""
    row.get = function()
        local ids = {}
        for _, e in ipairs(ns.Marks:List()) do if e.mark == mark then ids[#ids + 1] = e.id end end
        return table.concat(ids, ", ")
    end
    row.set = function(_, text)
        local want = {}
        for id in tostring(text or ""):gmatch("%d+") do want[tonumber(id)] = true end
        for _, e in ipairs(ns.Marks:List()) do if e.mark == mark and not want[e.id] then ns.Marks:Set(e.id, nil) end end
        for id in pairs(want) do ns.Marks:Set(id, mark) end
    end
    return Opt.SpellList(row)
end

ns:RegisterOptions("Bags", {
    { type = "tab", label = "TRACKER_TAB_LAYOUT" },
    { type = "header", label = "BAGS_LAYOUT", icon = "items" },
    { type = "select", key = "view", label = "BAGS_VIEW", desc = "BAGS_VIEW_DESC", values = VIEWS,
      keywords = "combined categories one bag window list names lines baganator" },
    { type = "range", key = "columns", label = "BAGS_COLUMNS", min = 6, max = 24, step = 1, disabled = phoenixOff, hidden = listOn },
    { type = "range", key = "listWidth", label = "BAGS_LIST_WIDTH", desc = "BAGS_LIST_WIDTH_DESC", min = 160, max = 400, step = 5,
      hidden = listOff, keywords = "list names lines" },
    { type = "range", key = "slotSize", label = "BAGS_SLOT_SIZE", min = 24, max = 56, step = 1, disabled = phoenixOff },
    { type = "range", key = "spacing", label = "BAGS_SPACING", min = 0, max = 8, step = 1, disabled = phoenixOff },
    { type = "range", key = "scale", label = "SCALE", min = 0.5, max = 1.5, step = 0.05, percent = true, disabled = phoenixOff },
    { type = "toggle", key = "reagents", label = "BAGS_REAGENTS", desc = "BAGS_REAGENTS_DESC", keywords = "reagent bag crafting",
      hidden = function(m) return m.db.view ~= "combined" end },
    { type = "custom", key = "categories", label = "BAGS_CATEGORIES", desc = "BAGS_CATEGORIES_DESC", fullWidth = true, height = 60,
      resettable = true, keywords = "sections groups order drag", build = categoryRow, disabled = categoriesOff },
    { type = "select", key = "catSort", label = "BAGS_CAT_SORT", desc = "BAGS_CAT_SORT_DESC", values = CAT_SORT,
      disabled = categoriesOff },
    { type = "toggle", key = "flow", label = "BAGS_FLOW", desc = "BAGS_FLOW_DESC", disabled = categoriesOff,
      keywords = "compact smaller sections one line" },
    { type = "toggle", key = "hold", label = "BAGS_HOLD", desc = "BAGS_HOLD_DESC", disabled = categoriesOff,
      keywords = "keep layout while selling jump shift" },
    { type = "toggle", key = "emptySlots", label = "BAGS_EMPTY", desc = "BAGS_EMPTY_DESC", disabled = categoriesOff },
    { type = "header", label = "BAGS_WINDOW", icon = "layout" },
    Opt.With(Opt.Background("backdrop", "BAGS_BACKGROUND", "bg.base"), { disabled = windowsOff }),
    Opt.With(Opt.Border("border", "BAGS_BORDER", "border.strong"), { disabled = windowsOff }),
    Opt.With(Opt.Text("title", "BAGS_TITLE_FONT", { token = "text.primary" }), { disabled = windowsOff }),
    { type = "toggle", key = "search", label = "BAGS_SEARCH", desc = "BAGS_SEARCH_DESC", icon = "search", disabled = phoenixOff },
    { type = "toggle", key = "sortButton", label = "BAGS_SORT_BUTTON", desc = "BAGS_SORT_BUTTON_DESC", disabled = phoenixOff },
    { type = "toggle", label = "BAGS_SORT_REVERSE", desc = "BAGS_SORT_REVERSE_DESC", default = false, keywords = "clean up direction",
      get = function() return C_Container.GetSortBagsRightToLeft and C_Container.GetSortBagsRightToLeft() or false end,
      set = function(_, v) if C_Container.SetSortBagsRightToLeft then C_Container.SetSortBagsRightToLeft(v) end end },
    { type = "toggle", key = "footer", label = "BAGS_FOOTER", desc = "BAGS_FOOTER_DESC", keywords = "gold money", disabled = phoenixOff },
    { type = "toggle", key = "currencies", label = "BAGS_CURRENCIES", desc = "BAGS_CURRENCIES_DESC", disabled = phoenixOff },
    { type = "toggle", key = "freeCount", label = "BAGS_FREE_COUNT", disabled = phoenixOff },
    { type = "toggle", key = "bagBar", label = "BAGS_BAG_BAR", desc = "BAGS_BAG_BAR_DESC", disabled = phoenixOff,
      keywords = "bag bar equipped bags containers highlight" },
    { type = "button", label = "UF_LAYOUT_MODE", desc = "BAGS_MOVE_DESC", button = "AB_LAYOUT_MODE_BUTTON", icon = "movers",
      combat = true, func = openLayout, disabled = phoenixOff, keywords = "move drag unlock position" },
    { type = "tab", label = "TAB_APPEARANCE" },
    { type = "header", label = "BAGS_SLOTS", icon = "border" },
    { type = "toggle", key = "skin", label = "BAGS_SKIN", desc = "BAGS_SKIN_DESC", keywords = "inventory backpack theme" },
    { type = "toggle", key = "quality", label = "BAGS_QUALITY", desc = "BAGS_QUALITY_DESC", keywords = "rarity border color",
      disabled = skinOff },
    Opt.With(Opt.Border("slotBorder", "BAGS_SLOT_BORDER", "border.black"), { disabled = skinOff }),
    Opt.With(Opt.Text("count", "BAGS_COUNT", { max = 18, place = true }), { desc = "BAGS_COUNT_DESC", disabled = skinOff }),
    { type = "toggle", key = "junk", label = "BAGS_JUNK", desc = "BAGS_JUNK_DESC", icon = "gold", keywords = "grey gray coin" },
    { type = "toggle", key = "junkDim", label = "BAGS_JUNK_DIM", desc = "BAGS_JUNK_DIM_DESC" },
    { type = "select", key = "newGlow", label = "BAGS_NEW", desc = "BAGS_NEW_DESC", values = NEW_GLOW, keywords = "new item glow" },
    { type = "toggle", key = "bind", label = "BAGS_BIND", desc = "BAGS_BIND_DESC", keywords = "boe warbound bind on equip" },
    { type = "toggle", key = "cooldowns", label = "BAGS_COOLDOWNS", desc = "BAGS_COOLDOWNS_DESC", disabled = phoenixOff },
    { type = "header", label = "BAGS_INFO", icon = "itemlevel" },
    { type = "toggle", key = "upgrade", label = "BAGS_UPGRADE", desc = "BAGS_UPGRADE_DESC", icon = "arrow-up",
      keywords = "better gear arrow green" },
    { type = "toggle", key = "simArrow", label = "BAGS_SIM_ARROW", desc = "BAGS_SIM_ARROW_DESC", icon = "sim", feature = "sim",
      keywords = "simulationcraft simc dps upgrade", disabled = function(m) return not m.db.upgrade end },
    mirror("ItemLevel", "bags", { label = "BAGS_ILVL", desc = "BAGS_ILVL_DESC", keywords = "item level ilvl" }),
    { type = "tab", label = "TAB_BEHAVIOUR" },
    { type = "header", label = "BAGS_BEHAVIOUR", icon = "automation" },
    { type = "toggle", key = "bankWindow", label = "BAGS_BANK_WINDOW", desc = "BAGS_BANK_WINDOW_DESC",
      keywords = "bank warband own window" },
    { type = "toggle", key = "characters", label = "BAGS_CHARS", desc = "BAGS_CHARS_DESC",
      descWithout = { feature = "warband", desc = "BAGS_CHARS_DESC_PLAIN" },
      keywords = "alts characters account other bags bank items who has search" },
    { type = "button", label = "BAGS_CHARS_OPEN", button = "CHARS_TITLE", icon = "groupframes", func = function(m) m:ToggleCharacters() end,
      disabled = function(m) return not m.db.characters end, keywords = "alts characters account items" },
    { type = "toggle", key = "openAuction", label = "BAGS_OPEN_AUCTION", desc = "BAGS_OPEN_AUCTION_DESC" },
    { type = "toggle", key = "openTrade", label = "BAGS_OPEN_TRADE", desc = "BAGS_OPEN_TRADE_DESC" },
    { type = "toggle", key = "process", label = "BAGS_PROCESS_OPT", desc = "BAGS_PROCESS_OPT_DESC", feature = "bagProcess",
      keywords = "disenchant mill milling prospect prospecting lockpick process quick actions" },
    mirror("Automation", "sellJunk", { label = "BAGS_SELL_JUNK", desc = "BAGS_SELL_JUNK_DESC", keywords = "vendor grey auto sell" }),
    { type = "header", label = "BAGS_MARKS", icon = "lock" },
    marked("keep", { label = "BAGS_KEPT", desc = "BAGS_KEPT_DESC", keywords = "protect protected lock never sell delete safe" }),
    marked("junk", { label = "BAGS_MARKED_JUNK", desc = "BAGS_MARKED_JUNK_DESC", keywords = "sell trash mark junk list" }),
})
