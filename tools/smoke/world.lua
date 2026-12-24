-- The made-up world behind the pictures of the game screen (PUI_SHOT_HUD=1, tools/smoke/shot.lua): what the game itself
-- gives an addon to work with. World.Before runs before login and puts up Blizzard's own frames (action buttons, a chat
-- window, a minimap, a tooltip), class and power colours, bags, a fight for the damage meter; World.Scenes then plays
-- through the situations a player spends the evening in, and hands each one to the camera.
local World = {}

local CLASS = { DEATHKNIGHT = { .77, .12, .23 }, DEMONHUNTER = { .64, .19, .79 }, DRUID = { 1, .49, .04 }, EVOKER = { .20, .58, .50 },
    HUNTER = { .67, .83, .45 }, MAGE = { .25, .78, .92 }, MONK = { 0, 1, .60 }, PALADIN = { .96, .55, .73 }, PRIEST = { 1, 1, 1 },
    ROGUE = { 1, .96, .41 }, SHAMAN = { 0, .44, .87 }, WARLOCK = { .53, .53, .93 }, WARRIOR = { .78, .61, .43 } }
local POWER = { MANA = { 0, .47, 1 }, RAGE = { 1, .2, .2 }, FOCUS = { 1, .5, .25 }, ENERGY = { 1, 1, .2 }, RUNIC_POWER = { 0, .82, 1 },
    COMBO_POINTS = { 1, .96, .41 }, HOLY_POWER = { .95, .9, .6 }, CHI = { .71, 1, .92 }, SOUL_SHARDS = { .5, .32, .55 },
    ARCANE_CHARGES = { .1, .1, .98 }, ESSENCE = { .2, .75, .7 }, FURY = { .79, .26, .99 }, INSANITY = { .4, 0, .8 },
    MAELSTROM = { 0, .5, 1 }, LUNAR_POWER = { .3, .52, .9 }, PAIN = { 1, .61, 0 } }
local SPELLS = { "Spell_Fire_Flamebolt", "Spell_Fire_Fireball02", "Spell_Fire_MeteorStorm", "Ability_Mage_LivingBomb", "Spell_Fire_SelfDestruct",
    "Spell_Holy_MagicalSentry", "Spell_Frost_FrostNova", "Spell_Arcane_Blink", "Spell_Nature_Purge", "Spell_Frost_IceStorm", "Spell_Holy_Renew",
    "Spell_Arcane_ArcanePotency", "Ability_Mage_FieryPayback", "Spell_Shadow_ShadowWordPain", "INV_Misc_Food_73CinnamonRoll", "Spell_Magic_LesserInvisibilty",
    "Spell_Nature_Lightning", "Spell_Holy_PowerWordShield", "INV_Potion_100", "Ability_Mount_Drake_Red", "Spell_Arcane_PortalDalaran", "INV_Misc_Rune_01" }
local KEYS = { "1", "2", "3", "4", "5", "R", "F", "SQ", "SE", "SF", "M4", "M5" }
local ICON = "Interface\\Icons\\"

local function color(t) return { r = t[1], g = t[2], b = t[3], colorStr = ("ff%02x%02x%02x"):format(t[1] * 255, t[2] * 255, t[3] * 255),
    GetRGB = function() return t[1], t[2], t[3] end, GetRGBA = function() return t[1], t[2], t[3], 1 end } end
local function map(src) local o = {}; for k, v in pairs(src) do o[k] = color(v) end; return o end

local RAIDERS = { { "Thalindra", "MAGE" }, { "Brakkar", "WARRIOR" }, { "Solenne", "PRIEST" }, { "Vexa", "ROGUE" }, { "Oruun", "SHAMAN" },
    { "Kelthas", "PALADIN" }, { "Mirewen", "DRUID" }, { "Drosk", "HUNTER" }, { "Zaliyah", "WARLOCK" }, { "Ihren", "MONK" } }

function World.Before(env, fm, CreateFrame, magic)
    rawset(env, "RAID_CLASS_COLORS", map(CLASS))
    rawset(env, "C_ClassColor", { GetClassColor = function(c) return CLASS[c] and color(CLASS[c]) end })
    rawset(env, "PowerBarColor", map(POWER))
    rawset(env, "UnitName", function(u) return u == "target" and "Ashen Brute" or "Phoenixia", "Realm" end)
    local reaction = {}
    for i, t in ipairs({ { .8, .3, .22 }, { .8, .3, .22 }, { .75, .27, 0 }, { .9, .7, 0 }, { 0, .6, .1 }, { 0, .6, .1 }, { 0, .6, .1 }, { 0, .6, .1 } }) do
        reaction[i] = color(t)
    end
    rawset(env, "FACTION_BAR_COLORS", reaction)
    rawset(env, "SetPortraitTexture", function(tex) tex:SetTexture("PICTURE:PORTRAIT") end)
    World.regionMethods.SetSpriteSheetCell = function(self, cell, rows, cols)
        local r, c = math.floor((cell - 1) / cols), (cell - 1) % cols
        self:SetTexture("PICTURE:MARKS"); self:SetTexCoord(c / cols, (c + 1) / cols, r / rows, (r + 1) / rows)
    end
    rawset(env, "GetActionTexture", function(slot) return slot <= 34 and ICON .. SPELLS[(slot * 7) % #SPELLS + 1] or nil end)
    rawset(env, "GetNumShapeshiftForms", function() return 3 end)
    rawset(env, "GetMoney", function() return 1234567 end)
    rawset(env, "AbbreviateLargeNumbers", function(v)
        if type(v) ~= "number" then return tostring(v) end
        if v >= 1e6 then return ("%.1fM"):format(v / 1e6) elseif v >= 1e3 then return ("%.0fK"):format(v / 1e3) end
        return ("%d"):format(v)
    end)
    rawset(env, "BreakUpLargeNumbers", function(v) return tostring(v) end)
    -- attributes are kept, so the camera can place the buttons as Phoenix's restricted snippet does in the game
    fm.SetAttribute = function(self, k, v) local a = rawget(self, "__attr") or {}; a[k] = v; rawset(self, "__attr", a) end
    fm.GetAttribute = function(self, k) local a = rawget(self, "__attr"); return a and a[k] end
    fm.SetFrameRef = function(self, k, f) local a = rawget(self, "__ref") or {}; a[k] = f; rawset(self, "__ref", a) end
    rawset(env, "SecureHandlerSetFrameRef", function(h, k, f) fm.SetFrameRef(h, k, f) end)

    local function region(f, key, kind, layer)
        local r = f[kind == "text" and "CreateFontString" or "CreateTexture"](f, nil, layer or "ARTWORK")
        rawset(f, key, r)
        return r
    end
    local n = 0
    local function button(name, i, texts)
        local b = CreateFrame("CheckButton", name .. i, env.UIParent)
        rawset(b, "GetObjectType", function() return "CheckButton" end)
        rawset(b, "GetName", function() return name .. i end)
        rawset(b, "GetID", function() return i end)
        rawset(b, "HasAction", function() return rawget(b, "__spell") ~= nil end)
        b:SetSize(45, 45)
        n = n + 1
        local icon = region(b, "icon", "tex", "BACKGROUND")
        icon:SetAllPoints(b)
        for _, k in ipairs({ "NormalTexture", "PushedTexture", "HighlightTexture", "CheckedTexture", "Flash", "Border", "SlotArt", "SlotBackground" }) do
            region(b, k, "tex"):Hide()
        end
        local full = texts and not (i > 9 and name ~= "ActionButton" and n % 3 == 0)
        if full then
            rawset(b, "__spell", true)
            icon:SetTexture(ICON .. SPELLS[(n * 7) % #SPELLS + 1])
        else
            icon:Hide()
        end
        local hk, count, nm = region(b, "HotKey", "text", "OVERLAY"), region(b, "Count", "text", "OVERLAY"), region(b, "Name", "text", "OVERLAY")
        hk:SetText(full and KEYS[(i - 1) % 12 + 1] or "")
        count:SetText(full and n % 9 == 4 and "3" or "")
        nm:SetText("")
        rawset(b, "cooldown", CreateFrame("Cooldown", nil, b))
        return b
    end
    for _, p in ipairs({ "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton", "MultiBarLeftButton",
        "MultiBar5Button", "MultiBar6Button", "MultiBar7Button" }) do
        for i = 1, 12 do button(p, i, true) end
    end
    -- the keys of the first two bars; the others are used by clicking, as most players do
    rawset(env, "GetBindingKey", function(action)
        local bar, i = tostring(action):match("CLICK (%a+)(%d+):")
        i = tonumber(i)
        if bar == "ActionButton" then return KEYS[i] elseif bar == "MultiBarBottomLeftButton" and i <= 6 then return "SHIFT-" .. i end
    end)
    for i = 1, 10 do button("StanceButton", i, i <= 3) end
    for i = 1, 10 do button("PetActionButton", i, i <= 7) end
    rawset(env, "CanExitVehicle", function() return false end) -- on foot: no exit button
    rawset(env, "UnitOnTaxi", function() return false end)

    -- a fight: ten players
    local list = {}
    for i, r in ipairs(RAIDERS) do
        local total = 48.2e6 * (0.94 - (i - 1) * 0.078)
        list[i] = { name = r[1], classFilename = r[2], totalAmount = total, amountPerSecond = total / 161, sourceGUID = "Player-" .. i,
            isLocalPlayer = i == 1, specIconID = 100 + i }
    end
    local fight = { combatSources = list, maxAmount = list[1].totalAmount, totalAmount = 3e8, durationSeconds = 161 }
    rawset(env, "C_DamageMeter", { GetCombatSessionFromType = function() return fight end, GetCombatSessionFromID = function() return fight end,
        GetAvailableCombatSessions = function() return {} end, GetSessionDurationSeconds = function() return 161 end,
        IsDamageMeterAvailable = function() return true end, ResetAllCombatSessions = function() end })

    -- bags: 96 slots, two thirds full
    local ITEMS = { "INV_Sword_39", "INV_Chest_Plate16", "INV_Helmet_74", "INV_Potion_54", "INV_Misc_Herb_19", "INV_Ore_Gold_01", "INV_Jewelry_Ring_38",
        "INV_Misc_Gem_01", "INV_Fabric_Silk_02", "INV_Scroll_03", "INV_Misc_Food_15", "INV_Weapon_Bow_08", "INV_Shoulder_25", "INV_Misc_Bag_08" }
    local C = env.Enum.ItemClass
    local CLASS = { C.Weapon, C.Armor, C.Armor, C.Consumable, C.Tradegoods, C.Tradegoods, C.Armor, C.Gem, C.Tradegoods, C.Consumable, C.Consumable, C.Weapon,
        C.Armor, C.Container }
    local function classOf(id) return CLASS[(tonumber(id) or 0) % #ITEMS + 1] end
    rawset(env, "SEARCH", "Search")
    rawset(env, "NUM_TOTAL_EQUIPPED_BAG_SLOTS", 5)
    rawset(env, "C_Container", {
        GetContainerNumSlots = function(bag) return bag <= 4 and 20 or (bag == 5 and 16 or 0) end,
        GetContainerItemInfo = function(bag, slot)
            local k = bag * 20 + slot
            if k % 3 == 0 or slot > 16 then return nil end
            return { itemID = k, quality = ({ 1, 3, 2, 4, 1, 0, 3, 2 })[k % 8 + 1], stackCount = k % 4 == 0 and k % 19 + 2 or 1,
                iconFileID = ICON .. ITEMS[k % #ITEMS + 1], itemName = "Item " .. k, hyperlink = "x" }
        end,
        GetContainerItemQuestInfo = function() return {} end, GetContainerNumFreeSlots = function(bag)
            local n = 0
            for slot = 1, env.C_Container.GetContainerNumSlots(bag) do if not env.C_Container.GetContainerItemInfo(bag, slot) then n = n + 1 end end
            return n
        end,
        SortBags = function() end, GetSortBagsRightToLeft = function() return false end, SetSortBagsRightToLeft = function() end,
    })
    local MONEY = { "Valorstones", "Weathered Crest", "Carved Crest", "Runed Crest", "Resonance Crystals", "Honor" }
    rawset(env, "C_CurrencyInfo", { GetBackpackCurrencyInfo = function() return nil end, GetCoinTextureString = function() return "123g 45s 67c" end,
        GetCurrencyListSize = function() return #MONEY end, GetCurrencyListInfo = function(i) return { name = MONEY[i], quantity = 120 * i } end,
        GetCurrencyListLink = function(i) return "currency:" .. i end, GetCurrencyIDFromLink = function(link) return tonumber(link:match("%d+")) end,
        GetCurrencyInfo = function(id) return MONEY[id] and { name = MONEY[id], quantity = 120 * id, maxQuantity = 0, iconFileID = ICON .. "INV_Misc_Coin_01" } end })
    -- item facts, read from the bags above
    local function info(loc) return loc and loc.bag and env.C_Container.GetContainerItemInfo(loc.bag, loc.slot) end
    rawset(env, "ItemLocation", { CreateFromBagAndSlot = function(_, bag, slot)
        return { bag = bag, slot = slot, GetBagAndSlot = function() return bag, slot end, IsBagAndSlot = function() return true end } end,
        CreateFromEquipmentSlot = function() return {} end })
    rawset(env, "C_Item", setmetatable({ DoesItemExist = function(loc) return info(loc) ~= nil end,
        GetItemQuality = function(loc) local i = info(loc); return i and i.quality end, IsBound = function() return true end,
        GetCurrentItemLevel = function() return 700 end, GetItemLink = function() return "x" end, GetItemInfo = function() return nil end,
        GetItemID = function(loc) local i = info(loc); return i and i.itemID end,
        GetItemInfoInstant = function(id)
            local class = classOf(id)
            return id, "", "", (class == C.Weapon or class == C.Armor) and "INVTYPE_HEAD" or "", 1, class, 0
        end }, { __index = rawget(env, "C_Item") }))
    env.Enum.ItemQuality = { Poor = 0, Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5 }
    local quality = {}
    for q, t in pairs({ [0] = { .62, .62, .62 }, { 1, 1, 1 }, { .12, 1, 0 }, { 0, .44, .87 }, { .64, .21, .93 }, { 1, .5, 0 } }) do quality[q] = color(t) end
    rawset(env, "ITEM_QUALITY_COLORS", quality)
    World.region, World.magic = region, magic
end

---------------------------------------------------------------- after login
local function placeBars(c)
    local AB = c.ns.modules.ActionBars
    for _, def in ipairs(AB.BARS) do
        local h = AB.BarsEngine.Header(def.key)
        local code = h and h:GetAttribute("pb-layout")
        if code and h:IsShown() ~= false and AB.db.bars[def.key].enabled then
            local w, hh, pad, i = h:GetAttribute("pb-w"), h:GetAttribute("pb-h"), h:GetAttribute("pb-pad") or 0, 0
            for x, y in code:gmatch("([%-%d.]+),([%-%d.]+);") do
                i = i + 1
                local b = (rawget(h, "__ref") or {})["b" .. i]
                if b then
                    c.Geo.parent[b] = h
                    b:ClearAllPoints(); b:SetSize(w, hh); b:SetPoint("TOPLEFT", h, "TOPLEFT", tonumber(x) + pad, tonumber(y) - pad)
                    b:Show()
                end
            end
        end
    end
end

local CHAT = { "|cffffc24b[2. Trade]|r |cff3fc7eb[Thalindra]|r: WTS |cffa335ee[Emberforged Blade]|r, fair price",
    "|cff40ff40[Guild]|r |cfff58cba[Kelthas]|r: raid starts in ten minutes, flasks are in the bank",
    "|cff40ff40[Guild]|r |cff0070de[Oruun]|r: on my way", "|cffaaaaff[Party]|r |cffc79c6e[Brakkar]|r: pulling in 5",
    "|cffff80ff[Solenne] whispers:|r did you see the new Phoenix look?", "|cffffff00You receive loot: |cff0070dd[Band of the Ashen Path]|r|cffffff00.|r",
    "|cff40ff40[Guild]|r |cff00ff98[Ihren]|r: gz!", "|cffaaaaff[Party]|r |cffff7d0a[Mirewen]|r: innervate ready" }

local function chat(c)
    local CreateFrame, UI, M = c.env.CreateFrame, c.UI, c.ns.modules.Chat
    local cf = CreateFrame("Frame", "ChatFramePicture", UI)
    cf:SetSize(430, 190); cf:SetPoint("BOTTOMLEFT", UI, "BOTTOMLEFT", 32, 46)
    pcall(M.StyleWindow, M, cf)
    local fs
    for i = #CHAT, 1, -1 do
        local t = cf:CreateFontString(nil, "ARTWORK")
        t:SetFont(c.ns.Theme:Font("body"), 14, "")
        t:SetJustifyH("LEFT"); t:SetWidth(424); t:SetText(CHAT[i])
        if fs then t:SetPoint("BOTTOMLEFT", fs, "TOPLEFT", 0, 4) else t:SetPoint("BOTTOMLEFT", 2, 2) end
        fs = t
    end
    -- the tabs of the dock, dressed by the module; the first one is open
    local x = 0
    rawset(c.env, "FCFDock_GetSelectedWindow", function() return cf end)
    for i, name in ipairs({ "General", "Guild", "Whisper", "Loot" }) do
        local tab = CreateFrame("Button", nil, UI)
        tab:SetSize(72, 32); tab:SetPoint("BOTTOMLEFT", cf, "TOPLEFT", x - 2, 3); x = x + 73
        local t = tab:CreateFontString(nil, "OVERLAY")
        t:SetPoint("CENTER", 0, -5); t:SetText(name)
        rawset(tab, "GetFontString", function() return t end)
        M:StyleTab(t)
        M:StylePill(tab, i == 1 and cf or { isDocked = true })
    end
    return cf
end

local function minimap(c)
    local mm = c.env.CreateFrame("Frame", nil, c.UI)
    mm:SetSize(198, 198); mm:SetPoint("TOPRIGHT", c.UI, "TOPRIGHT", -28, -34)
    local t = mm:CreateTexture(nil, "BACKGROUND")
    t:SetAllPoints(mm); t:SetTexture("PICTURE:MINIMAP")
    local ring, out = mm:CreateTexture(nil, "OVERLAY"), 198 * (256 / 224 - 1) / 2
    ring:SetTexture(c.ns.Media.textures.MAP_RING); ring:SetPoint("TOPLEFT", -out, out); ring:SetPoint("BOTTOMRIGHT", out, -out)
    return mm
end

local TIP = { { "Emberforged Blade", 1, 14, { .64, .21, .93 } }, { "Item Level 723", 0, 12, { 1, .82, 0 } }, { "Binds when equipped", 0, 12, { 1, 1, 1 } },
    { "Main Hand                                      Sword", 0, 12, { 1, 1, 1 } }, { "4,812 - 8,022 Damage            Speed 2.60", 0, 12, { 1, 1, 1 } },
    { "+1,204 Intellect", 0, 12, { 1, 1, 1 } }, { "+812 Haste", 0, 12, { 0, 1, 0 } }, { "+566 Mastery", 0, 12, { 0, 1, 0 } },
    { "Equip: Your spells have a chance to call an ember of the Phoenix.", 0, 12, { 0, 1, 0 } } }
local function tooltip(c, anchor)
    local M = c.ns.modules.Tooltip
    local tt = c.env.CreateFrame("Frame", nil, c.UI)
    tt:SetSize(286, 214); tt:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMLEFT", -14, 270); tt:SetFrameLevel(200)
    M:StyleFrame(tt)
    local prev
    for i, l in ipairs(TIP) do
        local t = tt:CreateFontString(nil, "OVERLAY")
        c.ns.Skin:TextSpec(t, i == 1 and M.db.header or M.db.body, i == 1 and "body" or "desc")
        t:SetTextColor(l[4][1], l[4][2], l[4][3], 1)
        t:SetJustifyH("LEFT"); t:SetWidth(264); t:SetWordWrap(true); t:SetText(l[1])
        if prev then t:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -4) else t:SetPoint("TOPLEFT", 11, -11) end
        prev = t
    end
    return tt
end

-- item buttons: what Blizzard's template would draw (the icon, the count), under Phoenix's dressing
local function bags(c)
    local B = c.ns.modules.Bags
    local make = c.ctx.frameMethods
    make.Initialize = function(self)
        World.region(self, "icon", "tex", "BORDER"):SetAllPoints(self)
        World.region(self, "Count", "text", "OVERLAY"):SetPoint("BOTTOMRIGHT", -2, 2)
        World.region(self, "IconBorder", "tex", "OVERLAY"):Hide()
    end
    make.SetItemButtonTexture = function(self, tex) self.icon:SetTexture(tex); self.icon:SetShown(tex ~= nil) end
    local keep = B.db.view
    B.db.view = "categories"
    B:EnableWindow()
    local win = B:GetWindow()
    win:Show(); B:Layout(true)
    B.db.view = keep
    return win
end

-- a dungeon pull: boss bars and warnings, the run timer, threat, the quick ring and floating combat text
local function dungeon(c)
    local mods, env = c.ns.modules, c.env
    local E, MP, D, AB = mods.Encounters, mods.MythicPlus, mods.DamageMeter, mods.ActionBars
    local shown = {}
    if MP and MP.BuildTimerPreview then
        local f, draw = MP:BuildTimerPreview(c.UI)
        draw()
        f:ClearAllPoints(); f:SetPoint("TOPLEFT", c.UI, "TOPLEFT", 146, -230) -- its place in the game
        shown[#shown + 1] = f
    end
    if E and E.Bars then
        for i, b in ipairs({ { "Molten Breath", 3.4, 30 }, { "Ashfall", 11, 40 }, { "Summon Embers", 24, 45 }, { "Pull", 8, 10 } }) do
            E.Bars:StartTimer("picture" .. i, b[1], b[2], b[3], ICON .. SPELLS[i * 3])
        end
        if E.Bars.Draw then E.Bars:Draw() end
    end
    if D and c.ns:Supports("threatMeter") then
        rawset(env, "UnitDetailedThreatSituation", function(u) return u == "player", 3, u == "player" and 100 or 62 end)
        rawset(env, "UnitExists", function() return true end)
        rawset(env, "UnitCanAttack", function() return true end)
        rawset(env, "UnitAffectingCombat", function() return true end)
        D:UpdateThreat()
    end
    rawset(env.C_Spell, "GetSpellInfo", function(id)
        return { name = "Living Bomb", spellID = id, iconID = ICON .. SPELLS[id % #SPELLS + 1] }
    end)
    local ring = AB.db.ring
    ring.enabled, ring.list = true, "133, 116, 30451, 2948, 11366, 12472, 1449, 122"
    AB:RefreshRing()
    env.PhoenixUI_Ring:ClearAllPoints()
    env.PhoenixUI_Ring:SetPoint("CENTER", c.UI, "CENTER", 0, -40)
    env.PhoenixUI_Ring:Show()
    for _, f in ipairs(c.frames) do if f.name and f.disc and f == env.PhoenixUI_Ring then f.name:SetText("Living Bomb") end end
    return function()
        for _, f in ipairs(shown) do f:Hide() end
        for i = 1, 4 do if E and E.Bars then E.Bars:StopTimer("picture" .. i) end end
        ring.enabled = false
        AB:RefreshRing()
    end
end

function World.Scenes(c)
    local mods, ns = c.ns.modules, c.ns
    rawset(c.env.C_Spell, "GetSpellName", function(id) return id == 1459 and "Arcane Intellect" or "Living Bomb" end)
    c.window:Hide()
    local function test(name, on, ...) local m = mods[name]; if m and m.ShowTest then local ok, e = pcall(m.ShowTest, m, on, ...); if not ok then print("  " .. name, e) end end end
    placeBars(c)
    local cf, mm = chat(c), minimap(c)
    if mods.DamageMeter and mods.DamageMeter.RefreshMeter then pcall(mods.DamageMeter.RefreshMeter, mods.DamageMeter) end
    -- the clock stands still here: every sample cast is put a good way into its bar
    local function casts()
        for _, f in ipairs(c.frames) do
            local s, total = rawget(f, "sample"), rawget(f, "plainTotal")
            if s and total and rawget(f, "Bar") and rawget(f, "active") then
                f.plainStart = c.env.GetTime() - total * 0.62
                mods.CastBars.OnBarUpdate(f, 1)
            end
        end
    end
    local function shoot(name) casts(); c.settle(); placeBars(c); c.settle(); c.dump(name) end
    local want = os.getenv("PUI_SHOT_SCENES") or "solo,raid,town"
    if want:find("solo") then
        for _, m in ipairs({ "UnitFrames", "Auras", "CastBars", "NamePlates" }) do test(m, true) end
        shoot("hud_solo")
        for _, m in ipairs({ "NamePlates" }) do test(m, false) end
    end
    if want:find("raid") then
        for _, m in ipairs({ "UnitFrames", "Auras", "CastBars", "Tracker" }) do test(m, true) end
        test("GroupFrames", true)
        shoot("hud_raid")
        for _, m in ipairs({ "GroupFrames", "Tracker" }) do test(m, false) end
    end
    if want:find("dungeon") then
        for _, m in ipairs({ "UnitFrames", "Auras", "CastBars" }) do test(m, true) end
        local done = dungeon(c)
        shoot("hud_dungeon")
        done()
    end
    if want:find("town") then
        for _, m in ipairs({ "UnitFrames", "CastBars", "Auras" }) do test(m, false) end
        local win = bags(c)
        c.settle()
        tooltip(c, win)
        shoot("hud_town")
    end
    return cf, mm
end

return World
