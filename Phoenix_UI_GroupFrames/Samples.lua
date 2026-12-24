local _, ns = ...
local L, Skin = ns.L, ns.Skin
local M = ns.modules.GroupFrames
local UF = ns.modules.UnitFrames

--[[ Made-up groups for the Test frames and the settings' sample: plain frames from Unit Frames' Build with the group parts, laid out,
    sorted and named the way the headers do it with the real ones.

    M.SampleGroup(n)                              n players, each with something else to show
    M:SampleSize(key, n) -> per, w, h, shown      how many the headers would show, to a line, and the room they take
    M:DrawSampleGroup(parent, key, n, pool, more) draws them; key: a profile or one of M.SMALL; pool: the caller's frames, by
                                                  place; more: { [player] = { state = value } } ]]
local I = "Interface\\Icons\\"
local ICON = { renew = I .. "Spell_Holy_Renew", rejuv = I .. "Spell_Nature_Rejuvenation", shield = I .. "Spell_Holy_PowerWordShield",
    fort = I .. "Spell_Holy_WordFortitude", wall = I .. "Ability_Warrior_ShieldWall", pain = I .. "Spell_Shadow_ShadowWordPain",
    curse = I .. "Spell_Shadow_CurseOfTounges", poison = I .. "Ability_Rogue_DualWeild",
    disease = I .. "Spell_Shadow_AbominationExplosion", stun = I .. "Spell_Frost_Stun" }
M.SAMPLE_ICONS = ICON
local CLASSES = ns:ClassList({ "WARRIOR", "PRIEST", "MAGE", "HUNTER", "ROGUE", "PALADIN", "DRUID", "SHAMAN", "WARLOCK",
    "DEATHKNIGHT", "MONK", "DEMONHUNTER", "EVOKER" })
-- (hunters use mana on WoW Forever)
local POWER = { WARRIOR = "RAGE", ROGUE = "ENERGY", DEATHKNIGHT = "RUNIC_POWER", DEMONHUNTER = "FURY", MONK = "ENERGY",
    HUNTER = ns.flavor ~= "forever" and "FOCUS" or nil }
local PARTY_NAMES = { "PREVIEW_PARTY_TANK", "PREVIEW_PARTY_HEALER", "PREVIEW_UNIT_PLAYER", "PREVIEW_PARTY_DPS1",
    "PREVIEW_PARTY_DPS2" }
local YOU = 3 -- (in the party)

-- What an aura passes: mine, raid (a buff the raid wants), dispel, yours (you could take it off), cc.
local BUFFS = { { icon = ICON.renew, duration = 12, elapsed = 3, mine = true },
    { icon = ICON.rejuv, duration = 15, elapsed = 6, mine = true },
    { icon = ICON.fort, duration = 3600, elapsed = 60, raid = true } }
local DEBUFFS = { { icon = ICON.pain, dispel = "Magic", yours = true, duration = 18, elapsed = 4, count = 2 },
    { icon = ICON.curse, dispel = "Curse", duration = 30, elapsed = 10 },
    { icon = ICON.poison, dispel = "Poison", count = 3 }, { icon = ICON.disease, dispel = "Disease" } }
local STUN = { icon = ICON.stun, duration = 6, elapsed = 2, cc = true }
M.SAMPLE_DEBUFFS = { DEBUFFS[1], DEBUFFS[2], STUN, DEBUFFS[3] }

local HEALER_CLASSES = ns:ClassList({ "PRIEST", "DRUID", "SHAMAN", "MONK", "EVOKER", "PALADIN", "PRIEST", "DRUID" })
local HP = { 0.95, 0.82, 0.64, 0.38, 1, 0.71, 0.22, 0.88, 0.55 }
local READY = { [9] = "summon", [14] = "notready", [17] = "res" }

local function member(i, n, role, class)
    local hpMax = role == "TANK" and 720000 or 480000
    return {
        name = n <= 5 and L[PARTY_NAMES[i]] or L.GF_SAMPLE_NAME:format(i),
        class = class, role = role, level = 90, hp = math.floor(hpMax * HP[((i - 1) % #HP) + 1]), hpMax = hpMax, power = 60,
        powerMax = 100, powerToken = POWER[class] or "MANA", group = tostring(math.floor((i - 1) / 5) + 1),
        leader = i == 1, heal = (i % 4 == 0) and 50000 or 0, absorb = role == "TANK" and 90000 or 0, index = i,
    }
end

-- the states spread over the fake group: your heals, a dispellable debuff, aggro, dead, offline, out of range …
local function states(s, i, n)
    if i % 6 == 2 then s.buffs = BUFFS end
    if i % 4 == 0 then
        local d = DEBUFFS[((i / 4 - 1) % #DEBUFFS) + 1]
        s.debuffs, s.dispel = { d }, d.dispel
    end
    if i == 1 then s.threat = 3; s.marker = 8; s.defensive = { icon = ICON.wall, duration = 8, elapsed = 2 } end
    if i % 11 == 5 then s.dead = true; s.hp = 0 end
    s.offline = i % 13 == 7 or nil
    s.far = (i % 7 == 3 and n > 5) or nil
    s.ready = READY[i]
    s.phase = i == 19 or nil
    if i == 2 then s.healAbsorb = 60000 end
end

function M.SampleGroup(n)
    local out = {}
    local tanks = n <= 5 and 1 or 2
    local healers = n <= 5 and 1 or math.max(2, math.floor(n / 5))
    for i = 1, n do
        local class, role = CLASSES[((i - 1) % #CLASSES) + 1], "DAMAGER"
        if i <= tanks then
            role, class = "TANK", i == 1 and "WARRIOR" or "PALADIN"
        elseif i <= tanks + healers then
            role, class = "HEALER", HEALER_CLASSES[i - tanks] or "PRIEST"
        end
        local s = member(i, n, role, class)
        states(s, i, n)
        out[i] = s
    end
    return out
end

-- The main tanks and a main assist, two pinned players, and somebody's pets, in their own small groups.
local SMALL = {}
function SMALL.tanks(n)
    local own, out = M.db.tanks, {}
    local who = { { "TANK", "WARRIOR" }, { "TANK", "PALADIN" } }
    if own.role then who[#who + 1] = { "TANK", "DRUID" } end -- (has the role, and nobody made them a main tank)
    if own.assist then who[#who + 1] = { "DAMAGER", "ROGUE" } end
    for i = 1, math.min(n, #who) do out[i] = member(i, 40, who[i][1], who[i][2]) end
    return out
end
function SMALL.pinned(n)
    local out = {}
    for i = 1, n do out[i] = member(i + 4, 40, i == 1 and "HEALER" or "DAMAGER", i == 1 and "PRIEST" or "MAGE") end
    return out
end
function SMALL.pets(n)
    local out = {}
    for i = 1, n do out[i] = { name = L.PREVIEW_UNIT_PET, hp = 500 - 120 * i, hpMax = 500, power = 60, powerMax = 100, index = i } end
    return out
end

-- How many a small group shows in a sample: the two main tanks, one more with every tank and one more with the assists.
function M:SmallCount(key)
    local own = self.db[key]
    if key == "tanks" then return 2 + (own.role and 1 or 0) + (own.assist and 1 or 0) end
    return key == "pets" and 3 or 2
end

---------------------------------------------------------------- the order and the room
local function settingsOf(key) return UF.UNIT_SOURCES["group." .. key]() end

-- As the headers sort (M.HeaderAttributes): by what comes first in the chosen list, then up or down.
local function sort(list, p, party)
    local by, down, rank = p.sortBy, p.sortDir == "DESC", {}
    local n = 0
    for word in (by == "role" and p.roleOrder or by == "class" and M.CLASS_ORDER or ""):gmatch("%a+") do n = n + 1; rank[word] = n end
    local function place(s)
        if by == "group" then return party and 0 or tonumber(s.group) end
        return rank[by == "role" and s.role or s.class] or 0
    end
    table.sort(list, function(a, b)
        local x, y = place(a), place(b)
        if x ~= y then return x < y end
        x, y = a.index, b.index
        if by == "name" and a.name ~= b.name then x, y = a.name, b.name end
        if down then return x > y end
        return x < y
    end)
end

function M:SampleSize(key, n)
    local p = settingsOf(key)
    if key == "raid" or key == "large" then n = math.min(n, 5 * M.GroupsShown(p)) end
    if key == "party" and n == 5 and not p.showPlayer then n = 4 end
    local per = SMALL[key] and n or (key == "party" or M.SplitGroups(p)) and 5 or p.perColumn
    local w, h = M.GroupSize(p, n, per)
    return per, w, h, n
end

local function membersOf(key, p, n, shown, more)
    if SMALL[key] then return SMALL[key](n) end
    local list = M.SampleGroup(n)
    for i, states_ in pairs(more or {}) do
        for state, v in pairs(states_) do list[i][state] = v end
    end
    for i = #list, 1, -1 do
        if key == "party" and #list > shown and i == YOU or i > n then table.remove(list, i) end
    end
    sort(list, p, key == "party")
    return list
end

---------------------------------------------------------------- drawing
-- What the game itself draws on a button (private auras): stood in for by an icon in each of its places.
local function private(b, pa)
    for i, slot in ipairs(b.Private.slots) do
        if not slot.icon then
            slot.icon = slot:CreateTexture(nil, "ARTWORK")
            slot.icon:SetAllPoints()
            slot.icon:SetTexture(ICON.curse)
            slot.swipe = CreateFrame("Cooldown", nil, slot, "CooldownFrameTemplate")
            slot.swipe:SetAllPoints()
        end
        slot.icon:SetShown(b.sample.private or false)
        slot.swipe:SetHideCountdownNumbers(not pa.numbers)
        if b.sample.private and pa.countdown then slot.swipe:SetCooldown(GetTime() - 2 * i, 12) else slot.swipe:Clear() end
    end
end

-- "Group 1" over each group of a raid that is split.
local function labels(parent, p, slots, corner, n)
    parent.labels = parent.labels or {}
    local w, h = M.GroupSize(p, 5, 5)
    for i = 1, math.max(math.ceil(n / 5), #parent.labels) do
        local first = slots[(i - 1) * 5 + 1]
        if not parent.labels[i] then
            local over = CreateFrame("Frame", nil, parent)
            over.text = over:CreateFontString(nil, "OVERLAY")
            over.text:SetPoint("BOTTOM", over, "TOP", 0, 2)
            Skin:Text(over.text, "small", "text.secondary")
            parent.labels[i] = over
        end
        local over = parent.labels[i]
        over:SetShown(first ~= nil and n > 0)
        if first then
            over:SetSize(w, h)
            over:ClearAllPoints()
            over:SetPoint(corner, first[1], first[2])
            over.text:SetText(L.GF_GROUP_LABEL:format(i))
        end
    end
end

function M:DrawSampleGroup(parent, key, n, pool, more)
    local p = settingsOf(key)
    local per, _, _, shown = self:SampleSize(key, n)
    local slots = M.Slots(p, shown, per)
    local c = M.Corner(p.growth, p.groupGrowth)
    local list = membersOf(key, p, n, shown, more)
    for i = 1, shown do
        local f = pool[i]
        if not f then
            f = UF:Build(parent, "group." .. key, { sample = list[i] })
            f:EnableMouse(false)
            self:BuildGroupParts(f)
            pool[i] = f
        end
        f.unitKey, f.sample = "group." .. key, list[i]
        f.noPower = not M.PowerFor(p, list[i].role)
        f.layoutDone = nil
        f:ClearAllPoints()
        f:SetPoint(c, parent, c, slots[i][1], slots[i][2])
        f:Show()
        self:UpdateButton(f)
        private(f, p.groupAuras.private)
    end
    for i = shown + 1, #pool do pool[i]:Hide() end
    if key == "raid" or key == "large" then
        labels(parent, p, slots, c, p.groupLabels and M.SplitGroups(p) and shown or 0)
    elseif parent.labels then
        for _, over in ipairs(parent.labels) do over:Hide() end
    end
end

---------------------------------------------------------------- Test frames
local testRoot, testPool
function M:ShowPhoenixTest(show)
    if not self:IsSpawned() then return show and false or true end
    if show then
        if InCombatLockdown() then return false end
        local n = self.db.testSize
        n = (n == 5 or n == 40) and n or 20
        local key = n == 5 and "party" or (n == 40 and "large" or "raid")
        testRoot = testRoot or CreateFrame("Frame", nil, UIParent)
        testPool = testPool or {}
        for _, h in pairs(M.headers) do h:Hide() end
        local p = self:Profile(key)
        local scale = (p.scale or 1) > 0 and p.scale or 1
        testRoot:SetScale(scale)
        testRoot:SetFrameStrata(p.strata or "LOW")
        testRoot:ClearAllPoints()
        testRoot:SetPoint(p.point, UIParent, p.point, p.x / scale, p.y / scale)
        local _, w, h = self:SampleSize(key, n)
        testRoot:SetSize(w, h)
        self:DrawSampleGroup(testRoot, key, n, testPool)
        testRoot:Show()
        return true
    end
    if testRoot then testRoot:Hide() end
    self:Layout() -- the real headers come back (out of combat)
    return true
end
