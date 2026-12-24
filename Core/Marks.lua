local _, ns = ...
local L = ns.L

--[[ Marks a player puts on items, by item ID, for the whole account (PhoenixUIDB.global.marks).
    "keep": Phoenix never sells it with the junk, sells it by a right-click in the bags, lets it be deleted or offers to disenchant it.
    "junk": counts as a grey item, in the bags and when junk is sold. Gear cannot be junk: the next piece of that name may be better.
    What the game does by itself stays the game's: its own "Sell all junk" button knows no marks. ]]
local Marks = {}
ns.Marks = Marks

local function all()
    local g = ns.DB.sv.global
    g.marks = type(g.marks) == "table" and g.marks or {}
    return g.marks
end

function Marks:Get(itemID) return itemID and all()[itemID] or nil end

function Marks.IsGear(itemID)
    local _, _, _, equipLoc, _, classID = C_Item.GetItemInfoInstant(itemID)
    return (classID == Enum.ItemClass.Weapon or classID == Enum.ItemClass.Armor) and equipLoc ~= nil and equipLoc ~= ""
end

-- mark: "keep", "junk" or nil (none). false: this item cannot have that mark.
function Marks:Set(itemID, mark)
    if type(itemID) ~= "number" or mark == "junk" and self.IsGear(itemID) then return false end
    if all()[itemID] ~= mark then
        all()[itemID] = mark
        ns.Events:Fire("PUI_MARKS_CHANGED")
    end
    return true
end

-- Every marked item: { { id, mark } }, by ID.
function Marks:List()
    local out = {}
    for id, mark in pairs(all()) do out[#out + 1] = { id = id, mark = mark } end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

-- info: C_Container.GetContainerItemInfo
function Marks:IsJunk(info)
    local mark = self:Get(info.itemID)
    if info.hasNoValue or mark == "keep" then return false end
    return mark == "junk" or info.quality == Enum.ItemQuality.Poor
end

---------------------------------------------------------------- selling junk
local function atMerchant() return MerchantFrame and MerchantFrame:IsShown() and not InCombatLockdown() end

-- the player's own "do not sell junk from here" on a bag (the game's bag menu)
local function leftOut(bag)
    if bag == BACKPACK_CONTAINER then return C_Container.GetBackpackSellJunkDisabled() end
    return C_Container.GetBagSlotFlag(bag, Enum.BagSlotFlags.ExcludeJunkSell)
end

-- the junk in the bags: { bag, slot, itemID }; plain = the marks change nothing about what the game itself would sell
function Marks:Junk()
    local list, plain = {}, true
    for bag = BACKPACK_CONTAINER, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
        for slot = 1, not leftOut(bag) and C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local mark = info and self:Get(info.itemID)
            if mark == "junk" or mark == "keep" and info.quality == Enum.ItemQuality.Poor then plain = false end
            if info and self:IsJunk(info) then list[#list + 1] = { bag, slot, info.itemID } end
        end
    end
    return list, plain
end

local AT_ONCE, PAUSE = 6, 0.25 -- (the server drops what comes faster)
local function sell(list)
    for _ = 1, AT_ONCE do
        local e = table.remove(list, 1)
        if not e or not atMerchant() then return end
        local info = C_Container.GetContainerItemInfo(e[1], e[2])
        if info and info.itemID == e[3] and not info.isLocked then C_Container.UseContainerItem(e[1], e[2]) end
    end
    if #list > 0 then C_Timer.After(PAUSE, function() sell(list) end) end
end

-- Sells the junk at an open merchant and returns how many stacks that is. The game does it in one go; where a mark says
-- otherwise, each stack is sold by itself.
function Marks:SellJunk()
    if not atMerchant() then return 0 end
    local list, plain = self:Junk()
    local n = #list
    if n == 0 then return 0 end
    if plain then C_MerchantFrame.SellAllJunkItems() else sell(list) end
    return n
end

---------------------------------------------------------------- deleting
ns.Events:On("DELETE_ITEM_CONFIRM", Marks, function()
    local kind, id, link = GetCursorInfo()
    if kind ~= "item" or Marks:Get(id) ~= "keep" then return end
    ClearCursor() -- (the game's question closes by itself once the cursor is empty)
    ns:Print(L.MARK_NOT_DELETED, link)
end)
