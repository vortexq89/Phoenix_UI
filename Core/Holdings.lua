local _, ns = ...
local U, Marks = ns.Util, ns.Marks

--[[ The characters of this account and what each of them has (PhoenixUIDB.global.holdings): what it wears, its bags, its bank,
    and the Warband bank they share. The one you play writes its own things down, the others are told from what they wrote last:
    the bags two seconds after a change and out of combat, a bank while it is open. Who they are (class, level, when you last
    played them) is always kept; what they carry only while something shows it (H:Keep), today the tooltip and the bags.

    A place is { [itemID] = how many, or a list of links for things that are not all alike (gear, a keystone, a caged pet) }. ]]
local H = {}
ns.Holdings = H
H.PLACES = { "worn", "bags", "bank" }
H.WARBAND = "warband"

---------------------------------------------------------------- the store
local function all()
    local g = ns.DB.sv.global
    if type(g.holdings) ~= "table" then
        g.holdings = { chars = {}, warband = {} }
        -- (the mail window had a list of its own until 24 Dec 2026)
        for realm, names in pairs(type(g.alts) == "table" and g.alts or {}) do
            for name, c in pairs(names) do
                g.holdings.chars[name .. " - " .. realm] = { name = name, realm = realm, class = c.class, level = c.level, seen = c.seen }
            end
        end
        g.alts = nil
    end
    return g.holdings
end

local function me()
    local chars, key = all().chars, U.PlayerKey()
    chars[key] = chars[key] or {}
    return chars[key]
end

local function remember()
    local c = me()
    c.name, c.realm = UnitName("player"), GetRealmName()
    c.class, c.level, c.seen = select(2, UnitClass("player")), UnitLevel("player"), time()
end

-- Every character of the account: { key, name, realm, class, level, seen, bankSeen, me }, the one you play first, then the last played.
function H:Characters()
    local out, own = {}, U.PlayerKey()
    for key, c in pairs(all().chars) do
        out[#out + 1] = { key = key, name = c.name, realm = c.realm, class = c.class, level = c.level or 0, seen = c.seen or 0,
            bankSeen = c.bankSeen, me = key == own }
    end
    table.sort(out, function(a, b)
        if a.me ~= b.me then return a.me end
        if a.seen ~= b.seen then return a.seen > b.seen end
        return a.key < b.key
    end)
    return out
end

-- What lies in a place of a character; key H.WARBAND: the bank they share.
function H:In(key, place)
    if key == H.WARBAND then return all().warband.items or {} end
    local c = all().chars[key]
    return c and c[place] or {}
end
function H:WarbandSeen() return all().warband.seen end

local function many(v) return type(v) == "table" and #v or v or 0 end
H.Many = many

-- Who else has this item: { { key, name, realm, class, worn, bags, bank, total } }, the most first.
function H:Others(itemID)
    local out, own = {}, U.PlayerKey()
    for key, c in pairs(all().chars) do
        if key ~= own then
            local e = { key = key, name = c.name, realm = c.realm, class = c.class, total = 0 }
            for _, place in ipairs(H.PLACES) do
                e[place] = many(c[place] and c[place][itemID])
                e.total = e.total + e[place]
            end
            if e.total > 0 then out[#out + 1] = e end
        end
    end
    table.sort(out, function(a, b) if a.total ~= b.total then return a.total > b.total end return a.key < b.key end)
    return out
end

-- A character you deleted, or no longer play; never the one you are.
function H:Forget(key)
    if key == U.PlayerKey() or not all().chars[key] then return false end
    all().chars[key] = nil
    ns.Events:Fire("PUI_HOLDINGS_CHANGED")
    return true
end

---------------------------------------------------------------- writing it down
-- each of these has its own level and stats
local function single(id) return Marks.IsGear(id) or select(6, C_Item.GetItemInfoInstant(id)) == Enum.ItemClass.Profession end

local function put(out, id, link, n)
    local body = link and link:match("|H(.-)|h")
    if not body or body:find("^item:") and not single(id) then out[id] = many(out[id]) + n return end
    if type(out[id]) ~= "table" then out[id] = {} end
    out[id][#out[id] + 1] = body
end

-- nil when the client does not have these bags (yet)
local function read(bags)
    local out, slots = {}, 0
    for _, bag in ipairs(bags) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            slots = slots + 1
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then put(out, info.itemID, info.hyperlink, info.stackCount or 1) end
        end
    end
    return slots > 0 and out or nil
end

local function readBags()
    local bags = {}
    for bag = BACKPACK_CONTAINER, NUM_TOTAL_EQUIPPED_BAG_SLOTS do bags[#bags + 1] = bag end
    return read(bags)
end

local function readWorn()
    local out = {}
    for slot = INVSLOT_HEAD, INVSLOT_LAST_EQUIPPED do
        local id = GetInventoryItemID("player", slot)
        if id then put(out, id, GetInventoryItemLink("player", slot), 1) end
    end
    return out
end

local function readBank(kind)
    if not C_Bank.CanViewBank(kind) then return nil end
    local tabs = {}
    for _, t in ipairs(C_Bank.FetchPurchasedBankTabData(kind) or {}) do tabs[#tabs + 1] = t.ID end
    return read(tabs)
end

local waiting, dirty, atBank
function H:Write()
    dirty = nil
    remember()
    local c = me()
    c.bags, c.worn = readBags() or c.bags, readWorn()
    ns.Events:Fire("PUI_HOLDINGS_CHANGED")
end
local function later()
    dirty = true
    if waiting then return end
    waiting = true
    C_Timer.After(2, function()
        waiting = nil
        ns.Combat:Run("Holdings", function() if dirty then H:Write() end end)
    end)
end

local function writeBank()
    if not atBank then return end
    local own, shared, c, now = readBank(Enum.BankType.Character), readBank(Enum.BankType.Account), me(), time()
    if own then c.bank, c.bankSeen = own, now end
    if shared then all().warband.items, all().warband.seen = shared, now end
    ns.Events:Fire("PUI_HOLDINGS_CHANGED")
end

local EVENTS = {
    BAG_UPDATE_DELAYED = function() later(); writeBank() end,
    PLAYER_EQUIPMENT_CHANGED = later,
    -- (what lies in the bank comes a moment after it opens)
    BANKFRAME_OPENED = function() atBank = true; C_Timer.After(0.5, writeBank) end,
    BANKFRAME_CLOSED = function() atBank = nil end,
    PLAYER_LOGOUT = function() if dirty then H:Write() end end,
}

-- owner shows what the characters carry (on), or no longer does.
local owners, on = {}, false
function H:Keep(owner, want)
    owners[owner] = want or nil
    if on == (next(owners) ~= nil) then return end
    on = not on
    if not on then
        ns.Events:OffAll(EVENTS)
        waiting, dirty, atBank = nil, nil, nil
        return
    end
    for event, fn in pairs(EVENTS) do ns.Events:On(event, EVENTS, fn) end
    later()
end
function H:IsOn() return on end

ns.Events:On("PLAYER_LOGIN", H, remember)
ns.Events:On("PLAYER_LEVEL_UP", H, function(_, _, level) me().level = level end)
