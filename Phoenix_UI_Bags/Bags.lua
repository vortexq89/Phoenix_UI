local _, ns = ...
local L, W, Theme, Skin, Style, Marks = ns.L, ns.Widgets, ns.Theme, ns.Skin, ns.Style, ns.Marks

--[[ Bags: the item slots of the bags and the bank, in Phoenix's own windows (Window.lua, Bank.lua) and in the game's (whose
    frames are dressed by Skins), and an upgrade arrow on gear that beats what you wear. Item level numbers come from the
    ItemLevel module. When the Sim module has a recent result for an item, the sim decides: the arrow shows (in the accent colour)
    only when the sim found a DPS gain, and hides when it found a loss, whatever the item level says. Selling junk and repairing
    belong to Automation; the settings page only mirrors them. Alt-click keeps an item (Core/Marks.lua).

    Safety: the game's item buttons are dressed after its own UpdateItems runs (post-hook only). Art is hidden with alpha, and
    every new region or frame is ours, kept in weak side tables keyed by the Blizzard button; no field is written on a Blizzard
    frame and nothing is re-anchored or resized, so using items from the bags stays untainted. Item levels are plain numbers (no
    secret values). ]]
local M = ns:NewModule("Bags", {
    label = "BAGS", desc = "BAGS_DESC", icon = "items", category = "interface", order = 72, reloadOnToggle = true,
    defaults = {
        enabled = true, skin = true, quality = true, upgrade = true, simArrow = true,
        -- window: "categories", "list" or "combined" (the Phoenix window) or "blizzard" (Blizzard's windows, restyled)
        view = "categories", columns = 12, slotSize = 36, spacing = 3, listWidth = 230, scale = 1, reagents = true,
        categories = "new,equipment,consumables,reagents,quest,junk,other", hiddenCats = "", folded = "", catSort = "quality",
        flow = true, hold = true, emptySlots = false, search = true, sortButton = true, footer = true, currencies = true, freeCount = true,
        bagBar = false,                                    -- the equipped bags beside the title
        backdrop = Style.Background({ alpha = 0.92 }), border = Style.Border(), title = Style.Text(15),
        slotBorder = Style.Border({ shadow = "none" }),
        count = Style.Text(12, { outline = "OUTLINE", anchor = "BOTTOMRIGHT", x = -2, y = 2 }),
        junk = true, junkDim = false, newGlow = "phoenix", bind = true, cooldowns = true,
        bankWindow = true, characters = true, openAuction = false, openTrade = false, process = true,
    },
    -- the player's own categories and the items put into one, for every character (Sections.lua)
    globalDefaults = { own = {}, ownCount = 0, place = {} },
})

local deco = setmetatable({}, { __mode = "k" }) -- [button] = { frame, arrow, bg }
M._Deco = deco -- (for the tests)

---------------------------------------------------------------- upgrade check
-- Inventory type -> equipment slots it can go in. Weapons only compare against the main hand when
-- two-handed, so a dual-wield off-hand is never called an upgrade over a two-hander by mistake.
local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
    INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
    INVTYPE_RANGED = { 16 }, INVTYPE_RANGEDRIGHT = { 16 },
}
M.SLOTS = SLOTS
-- The armour type each class wears from level 50 (cloaks are cloth for everyone and are exempt).
local ARMOR = { WARRIOR = 4, PALADIN = 4, DEATHKNIGHT = 4, HUNTER = 3, SHAMAN = 3, EVOKER = 3,
    ROGUE = 2, DRUID = 2, MONK = 2, DEMONHUNTER = 2, MAGE = 1, PRIEST = 1, WARLOCK = 1 }
M.ARMOR = ARMOR

local equipped = {} -- [slot] = item level (0 when empty)
local function readEquipped()
    for slot = INVSLOT_HEAD, INVSLOT_LAST_EQUIPPED do
        local loc = ItemLocation:CreateFromEquipmentSlot(slot)
        equipped[slot] = C_Item.DoesItemExist(loc) and C_Item.GetCurrentItemLevel(loc) or 0
    end
end
M.equipped = equipped

-- level, equipLoc, classID, subclassID, itemID -> true when the item would raise an equipped slot.
function M:IsUpgrade(level, equipLoc, classID, subclassID, itemID, classFile)
    local slots = SLOTS[equipLoc]
    if not (slots and level and level > 1) then return false end
    if classID == Enum.ItemClass.Armor and equipLoc ~= "INVTYPE_CLOAK" and subclassID and subclassID >= 1 and subclassID <= 4 then
        if ARMOR[classFile] and subclassID ~= ARMOR[classFile] then return false end
    end
    if itemID and not C_PlayerInfo.CanUseItem(itemID) then return false end
    local lowest
    for _, slot in ipairs(slots) do
        local have = equipped[slot] or 0
        if not lowest or have < lowest then lowest = have end
    end
    return lowest ~= nil and level > lowest
end

---------------------------------------------------------------- dressing
local QUALITY_MIN = Enum.ItemQuality.Uncommon
local QUEST_YELLOW = NORMAL_FONT_COLOR -- (the game's own yellow, as on its quests)

local function decoFor(button)
    local d = deco[button]
    if d then return d end
    d = {}
    d.bg = button:CreateTexture(nil, "BACKGROUND", nil, -8)
    d.bg:SetTexture(ns.Media.textures.WHITE)
    d.bg:SetAllPoints()
    d.over = CreateFrame("Frame", nil, button)
    d.over:SetAllPoints()
    d.over:SetFrameLevel(button:GetFrameLevel() + 3)
    d.arrow = ns.Icons:Create(d.over, "arrow-up", 14, "state.success")
    d.arrow:SetPoint("TOPLEFT", 1, -1)
    d.arrow:Hide()
    d.coin = ns.Icons:Create(d.over, "gold", 12, "state.warning")
    d.coin:SetPoint("TOPLEFT", 2, -2)
    d.coin:Hide()
    d.bind = d.over:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    d.bind:SetPoint("BOTTOMLEFT", 2, 2)
    d.plate = W.Texture(d.over, "ARTWORK", 1) -- (a thin lock is lost on a busy icon)
    d.plate:SetPoint("BOTTOMLEFT", 1, 1)
    d.lock = ns.Icons:Create(d.over, "lock", 11, "accent.primary", "OVERLAY")
    d.lock:SetPoint("CENTER", Skin:Disc(d.plate, 17), "CENTER", 0, 0)
    d.quest = d.over:CreateTexture(nil, "OVERLAY") -- the game's "!": this item starts a quest
    d.quest:SetAtlas("QuestNormal")
    d.quest:SetSize(14, 14)
    d.quest:SetPoint("TOPLEFT", 1, -1)
    d.quest:Hide()
    d.glow = CreateFrame("Frame", nil, button)
    d.glow:SetAllPoints()
    d.glow:SetFrameLevel(button:GetFrameLevel() + 2)
    d.glow:Hide()
    button:HookScript("OnClick", function(self, mouse) if mouse == "LeftButton" and IsAltKeyDown() then M.ToggleKeep(self) end end)
    deco[button] = d
    return d
end

-- The bag and slot of an item button: ours, Blizzard's in a bag, or Blizzard's in the bank.
local function slotOf(button)
    if button.GetBankTabID and button.GetContainerSlotID then return button:GetBankTabID(), button:GetContainerSlotID() end
    return button:GetBagID(), button:GetID()
end

function M.ToggleKeep(button)
    local info = C_Container.GetContainerItemInfo(slotOf(button))
    if not info then return end
    local kept = Marks:Get(info.itemID) == "keep"
    Marks:Set(info.itemID, not kept and "keep" or nil)
    ns:Print(kept and L.MARK_RELEASED or L.MARK_KEPT, info.hyperlink)
end

-- At a merchant a click would sell: a kept item has a pane of ours over it that only shows its tooltip.
local function shield(button, d, kept)
    local on = kept and M.AtMerchant()
    if on and not d.shield then
        d.shield = CreateFrame("Button", nil, d.over)
        d.shield:SetAllPoints()
        d.shield:SetFrameLevel(d.over:GetFrameLevel() + 6)
        d.shield:RegisterForClicks("AnyUp")
        d.shield:SetScript("OnClick", function()
            if IsAltKeyDown() then return M.ToggleKeep(button) end
            local info = C_Container.GetContainerItemInfo(slotOf(button))
            if info then ns:Print(L.MARK_NOT_SOLD, info.hyperlink) end
        end)
        d.shield:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetBagItem(slotOf(button))
            GameTooltip:Show()
        end)
        d.shield:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    if d.shield then d.shield:SetShown(on) end
end

-- What a slot holds, read once per update: quality, junk, new, bind label (all plain values).
local function slotInfo(location)
    local out = {}
    if not (location and C_Item.DoesItemExist(location)) then return out end
    out.exists = true
    out.quality = C_Item.GetItemQuality(location)
    local bag, slot
    if location.GetBagAndSlot then bag, slot = location:GetBagAndSlot() end
    if not slot then bag = nil end
    local info = bag and C_Container.GetContainerItemInfo(bag, slot)
    out.keep = Marks:Get(C_Item.GetItemID(location)) == "keep"
    if info then out.junk = Marks:IsJunk(info) else out.junk = out.quality == Enum.ItemQuality.Poor and not out.keep end
    out.new = bag and C_NewItems.IsNewItem(bag, slot) or false
    local quest = bag and C_Container.GetContainerItemQuestInfo(bag, slot)
    out.quest = quest and (quest.isQuestItem or quest.questID ~= nil) or false
    out.starts = quest and quest.questID ~= nil and not quest.isActive or false
    if not C_Item.IsBound(location) then
        if C_Item.IsBoundToAccountUntilEquip(location) then
            out.bind = L.BAGS_WUE
        else
            local link = C_Item.GetItemLink(location)
            local bindType = link and select(14, C_Item.GetItemInfo(link))
            if bindType == Enum.ItemBind.OnEquip then out.bind = L.BAGS_BOE end
        end
    end
    return out
end
M.SlotInfo = slotInfo

-- Junk coin and dimming, new-item glow, bind label and (own buttons) cooldown visibility.
local function marks(button, d, s, own)
    local db = M.db
    d.coin:SetShown(db.junk and s.junk or false)
    d.lock:SetShown(s.keep or false)
    d.plate:SetShown(s.keep or false)
    W.Color(d.plate, "bg.sunken", 0.85)
    d.quest:SetShown(db.skin and s.starts or false)
    if db.skin then Skin:HideRegion(button.IconQuestTexture) else Skin:Restore(button.IconQuestTexture) end
    shield(button, d, s.keep)
    if button.icon and db.junkDim and s.junk then button.icon:SetDesaturated(true) end
    -- new items: Blizzard's pulsing glow, the Phoenix accent glow, or nothing
    local phoenixNew = s.new and db.newGlow == "phoenix"
    if db.newGlow ~= "blizzard" then
        Skin:HideRegion(button.NewItemTexture)
        Skin:HideRegion(button.flash)
    end
    if phoenixNew then Skin:BorderSpec(d.glow, { style = "ember", size = 1, round = db.slotBorder.round }) end
    d.glow:SetShown(phoenixNew or false)
    Skin:Text(d.bind, "small", "text.secondary", 9, "OUTLINE")
    d.bind:SetText(db.bind and own ~= "line" and s.bind or "") -- (a line has room for it)
    d.bind:SetPoint("BOTTOMLEFT", s.keep and 19 or 2, 2)
    if own and button.Cooldown and not db.cooldowns then button.Cooldown:Hide() end
end

-- up, simmed: a sim result for this exact item decides (gain or not); otherwise item level does.
local function upgradeOf(location, exists)
    local db = M.db
    if not (db.upgrade and exists) then return false, false end
    local Sim = db.simArrow and ns:Loaded("Sim")
    local r = Sim and Sim.active and Sim:ItemResult(C_Item.GetItemLink(location))
    if r then return r.pct > 0, true end
    local itemID = C_Item.GetItemID(location)
    local _, _, _, equipLoc, _, classID, subclassID = C_Item.GetItemInfoInstant(itemID)
    if not SLOTS[equipLoc] then return false, false end
    local _, classFile = UnitClass("player")
    return M:IsUpgrade(C_Item.GetCurrentItemLevel(location), equipLoc, classID, subclassID, itemID, classFile), false
end

-- The frame of an item's icon: the player's border, in the colour of its quality, or yellow for a quest.
function M.SlotFrame(button, icon, quality, quest)
    local db, spec = M.db, {}
    for k, v in pairs(db.slotBorder) do spec[k] = v end
    local color = db.quality and type(quality) == "number" and quality >= QUALITY_MIN and ITEM_QUALITY_COLORS[quality]
    if quest then color = QUEST_YELLOW end
    if color then
        spec.color = { r = color.r, g = color.g, b = color.b }
        spec.size = math.max(2, spec.size or 1) -- (one line of colour is lost beside a busy icon)
    end
    return Skin:IconFrame(button, icon, spec, 0.08, "border.black")
end

-- own: a button of a Phoenix window ("tile" or "line"): its count may be placed and its cooldown hidden.
local function styleButton(button, location, own)
    local db = M.db
    local d = decoFor(button)
    local s = slotInfo(location)
    local exists, quality = s.exists, s.quality
    if db.skin then
        Skin:HideRegion(button:GetNormalTexture())
        Skin:KeepHidden(button.IconBorder) -- (a new item gives it a new colour, and with it its alpha back)
        Skin:HideRegion(button.Background) -- (the wing art of an empty slot in the bank)
        d.bg:SetVertexColor(Theme:Color("bg.sunken"))
        d.bg:Show()
        if button.icon then
            Skin:Clip(M.SlotFrame(button, button.icon, quality, s.quest), d.bg, true)
            -- an empty slot's icon is Blizzard's emptyBackgroundAtlas (bags-item-slot64, the wing art); the
            -- skinned slot is the flat sunken square instead
            button.icon:SetAlpha(exists and 1 or 0)
        end
        if button.Count then
            Skin:TextSpec(button.Count, db.count, "number")
            if own then Skin:Place(button.Count, button, db.count) end
        end
    else
        -- switched off live: Blizzard's slot art, quality border, icon crop and count font back
        d.bg:Hide()
        Skin:Restore(button:GetNormalTexture())
        Skin:Restore(button.IconBorder)
        Skin:Restore(button.Background)
        if button.icon then Skin:HideIconFrame(button.icon); button.icon:SetAlpha(1) end
        if button.Count then Skin:Restore(button.Count) end
    end
    marks(button, d, s, own)
    local up, simmed = upgradeOf(location, exists)
    if up then ns.Icons:Tint(d.arrow, simmed and "accent.primary" or "state.success") end
    d.arrow:SetShown(up)
    if up then d.coin:Hide() end
end
M.StyleButton = styleButton

local function onUpdateItems(frame)
    if not M:IsEnabled() then return end
    for _, button in frame:EnumerateValidItems() do
        styleButton(button, ItemLocation:CreateFromBagAndSlot(button:GetBagID(), button:GetID()))
        if M.DimSlot then M.DimSlot(button, button:GetBagID(), button:GetID()) end -- Chips.lua
    end
end
M.OnBagItems = onUpdateItems

local function eachBag(fn)
    for i = 1, NUM_CONTAINER_FRAMES do
        local frame = _G["ContainerFrame" .. i]
        if frame and frame.UpdateItems then fn(frame) end
    end
    if ContainerFrameCombinedBags then fn(ContainerFrameCombinedBags) end
end

---------------------------------------------------------------- bank (Blizzard's window, same slot look)
local function onBankItems(panel)
    if not M:IsEnabled() then return end
    local il = ns:Loaded("ItemLevel")
    for button in panel:EnumerateValidItems() do
        local location = ItemLocation:CreateFromBagAndSlot(button:GetBankTabID(), button:GetContainerSlotID())
        styleButton(button, location)
        if il and il.PaintButton then il.PaintButton(button, location) end
    end
end
M.OnBankItems = onBankItems

local function paintBags() eachBag(function(frame) if frame:IsVisible() then onUpdateItems(frame) end end) end

function M:Refresh()
    M.PaintAnew()
    paintBags()
    if BankPanel and BankPanel:IsShown() then onBankItems(BankPanel) end
    if self.RefreshWindow then self:RefreshWindow() end
    if self.RefreshChips then self:RefreshChips() end -- Chips.lua
    if self.RefreshBank then self:RefreshBank() end
    if self.RefreshCharacters then self:RefreshCharacters() end
end

local hooked
function M:OnEnable()
    readEquipped()
    ns.Events:On("PLAYER_EQUIPMENT_CHANGED", self, function() readEquipped(); M:Refresh() end)
    ns.Events:On("PLAYER_LEVEL_UP", self, function() M:Refresh() end)
    ns.Events:Listen("PUI_SIM_RESULTS", self, self.Refresh)
    ns.Events:Listen("PUI_THEME_CHANGED", self, self.Refresh)
    ns.Events:Listen("PUI_MARKS_CHANGED", self, self.Refresh)
    -- (a kept item is not sold by a click: its slot looks at whether the merchant is there once his window is)
    for _, event in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED" }) do
        ns.Events:On(event, self, function() C_Timer.After(0, paintBags) end)
    end
    ns.Events:On("AUCTION_HOUSE_SHOW", self, function() if M.db.openAuction then OpenAllBags() end end)
    ns.Events:On("TRADE_SHOW", self, function() if M.db.openTrade then OpenAllBags() end end)
    if self.EnableWindow then self:EnableWindow() end
    if self.RefreshChips then self:RefreshChips() end -- Chips.lua
    if self.SetupProcess then self:SetupProcess() end -- Process.lua
    if self.SetupBank then self:SetupBank() end -- Bank.lua
    if self.RefreshCharacters then self:RefreshCharacters() end -- Characters.lua
    if hooked then self:Refresh(); return end
    hooked = true
    eachBag(function(frame) hooksecurefunc(frame, "UpdateItems", onUpdateItems) end)
    if BankPanel then
        hooksecurefunc(BankPanel, "GenerateItemSlotsForSelectedTab", onBankItems)
        hooksecurefunc(BankPanel, "RefreshAllItemsForSelectedTab", onBankItems)
    end
end

function M:OnDisable()
    for _, d in pairs(deco) do
        for _, r in ipairs({ d.arrow, d.bg, d.coin, d.lock, d.plate, d.quest, d.glow }) do r:Hide() end
        if d.shield then d.shield:Hide() end
        d.bind:SetText("")
    end
    self:RefreshCharacters()
end
