local _, ns = ...
local L = ns.L
local M = ns.modules.GroupFrames
local UF = ns.modules.UnitFrames
local unitOf = UF.UnitOf

--[[ The group parts of a button (on top of Unit Frames' own): its auras (Auras.lua), phase icon, private aura anchors, power bar
    by role and the role icon hidden in combat. The same code draws the header buttons, the Test frames and the options preview
    (plain sample data).

    Range is UnitInRange through SetAlphaFromBoolean (UnitFrames.UpdateRange); the phase reason and roles pass plain() first. ]]

local function plain(v) return M.plain(v) end
local function yes(v) return plain(v) and v and true or false end

---------------------------------------------------------------- build
function M:BuildGroupParts(b)
    b.Phase = b.TextLayer:CreateTexture(nil, "OVERLAY", nil, 3)
    b.Phase:Hide()
    b.Private = CreateFrame("Frame", nil, b)
    b.Private:SetAllPoints(b.Health)
    b.Private:SetFrameLevel(b:GetFrameLevel() + 8)
    b.Private.slots = {}
    b.Spots, b.flows = ns.AuraSet.New(b, b.Health), {}
end

---------------------------------------------------------------- layout
function M:LayoutParts(b, p)
    p = p or UF:Unit(b.unitKey)
    b.Phase:ClearAllPoints()
    b.Phase:SetPoint("CENTER", b, "CENTER", 0, UF.STATE_Y) -- on the status line under the name, never on it
    ns.Icons:Apply(b.Phase, "maps", p.icons.size + 2)
    -- private aura slots on the right edge (the game draws into them)
    local pa = p.groupAuras.private
    for i = 1, math.max(pa.max, #b.Private.slots) do
        local slot = b.Private.slots[i] or CreateFrame("Frame", nil, b.Private)
        b.Private.slots[i] = slot
        slot:SetSize(pa.size, pa.size)
        slot:ClearAllPoints()
        slot:SetPoint("RIGHT", b.Private, "RIGHT", -2 - (i - 1) * (pa.size + 1), 0)
        slot:SetShown(pa.enabled and i <= pa.max)
    end
    self:LayoutAuras(b, p) -- Auras.lua
    b.partsDone = true
    self:AnchorPrivate(b)
end

---------------------------------------------------------------- private auras
function M:AnchorPrivate(b)
    local api = C_UnitAuras
    for _, slot in ipairs(b.Private and b.Private.slots or {}) do
        if slot.anchorID and api and api.RemovePrivateAuraAnchor then pcall(api.RemovePrivateAuraAnchor, slot.anchorID) end
        slot.anchorID = nil
    end
    if b.sample or not unitOf(b) or not (api and api.AddPrivateAuraAnchor) then return end
    local pa = UF:Unit(b.unitKey).groupAuras.private
    if not pa.enabled then return end
    if not b.partsDone then return self:LayoutParts(b) end -- (and that comes back here)
    for i = 1, pa.max do
        local slot = b.Private.slots[i]
        if slot then
            local ok, id = pcall(api.AddPrivateAuraAnchor, {
                unitToken = unitOf(b), auraIndex = i, parent = slot,
                showCountdownFrame = pa.countdown, showCountdownNumbers = pa.numbers,
                iconInfo = { iconWidth = pa.size, iconHeight = pa.size,
                    iconAnchor = { point = "CENTER", relativeTo = slot, relativePoint = "CENTER", offsetX = 0, offsetY = 0 } },
            })
            if ok then slot.anchorID = id end
        end
    end
end

---------------------------------------------------------------- drawing
local function phase(b, p)
    local show = false
    if p.icons.phase then
        if b.sample then
            show = b.sample.phase and true or false
        else
            local reason = UnitPhaseReason(unitOf(b))
            show = (plain(reason) and reason ~= nil) or yes(UnitInOtherParty(unitOf(b)))
        end
    end
    b.Phase:SetShown(show)
end

-- A spell that is missing shows in grey on whoever could have it.
local function missing(b)
    local src = UF:SourceOf(b)
    b.Spots:Missing(not (src:Dead(b) or src:Offline(b)))
end

local function roleIcon(b, p)
    if p.roleCombat and not b.sample and InCombatLockdown() then b.Role:Hide() end
end

-- Everything on one button (live or sample).
function M:UpdateButton(b)
    if not (unitOf(b) or b.sample) or not b.unitKey then return end
    local p = UF:Unit(b.unitKey)
    local src = UF:SourceOf(b)
    if unitOf(b) and not b.sample and not yes(UnitExists(unitOf(b))) then return end
    -- power bar by role: a change re-lays the button out (its power bar is not protected)
    local noPower = not M.PowerFor(p, src:Role(b))
    if noPower ~= (b.noPower or false) then b.noPower = noPower; b.layoutDone = nil end
    UF:UpdateAll(b)
    if not b.layoutDone then return end
    if not b.partsDone then self:LayoutParts(b, p) end
    if b.sample then ns.SafeCall(self.DrawAuraSamples, self, b, p) end -- Auras.lua
    ns.SafeCall(phase, b, p)
    ns.SafeCall(missing, b)
    roleIcon(b, p)
end

-- f.onUnitEvent from UnitFrames.WatchUnit: group parts for the event group that fired
function M.OnUnitEvent(b, group, ev)
    if not b.unitKey then return end
    local p = UF:Unit(b.unitKey)
    if not b.partsDone then return end
    if group == "health" then
        missing(b)
    elseif ev == "UNIT_PHASE" or ev == "UNIT_OTHER_PARTY_CHANGED" then
        phase(b, p)
    elseif ev == "UNIT_IN_RANGE_UPDATE" then
        UF:UpdateRange(b, UF:SourceOf(b))
    elseif group == "texts" then
        local noPower = not M.PowerFor(p, UF:SourceOf(b):Role(b))
        if noPower ~= (b.noPower or false) then M:UpdateButton(b) end
        roleIcon(b, p)
    end
end

---------------------------------------------------------------- samples
local I = "Interface\\Icons\\"
local ICON = { renew = I .. "Spell_Holy_Renew", rejuv = I .. "Spell_Nature_Rejuvenation", shield = I .. "Spell_Holy_PowerWordShield",
    wall = I .. "Ability_Warrior_ShieldWall", pain = I .. "Spell_Shadow_ShadowWordPain", curse = I .. "Spell_Shadow_CurseOfTounges",
    poison = I .. "Ability_Rogue_DualWeild", disease = I .. "Spell_Shadow_AbominationExplosion" }
M.SAMPLE_ICONS = ICON
local CLASSES = ns:ClassList({ "WARRIOR", "PRIEST", "MAGE", "HUNTER", "ROGUE", "PALADIN", "DRUID", "SHAMAN", "WARLOCK",
    "DEATHKNIGHT", "MONK", "DEMONHUNTER", "EVOKER" })
-- (hunters use mana on WoW Forever)
local POWER = { WARRIOR = "RAGE", ROGUE = "ENERGY", DEATHKNIGHT = "RUNIC_POWER", DEMONHUNTER = "FURY", MONK = "ENERGY",
    HUNTER = ns.flavor ~= "forever" and "FOCUS" or nil }
local PARTY_NAMES = { "PREVIEW_PARTY_TANK", "PREVIEW_PARTY_HEALER", "PREVIEW_UNIT_PLAYER", "PREVIEW_PARTY_DPS1",
    "PREVIEW_PARTY_DPS2" }
local DEBUFFS = { { icon = ICON.pain, dispel = "Magic", duration = 18, elapsed = 4 },
    { icon = ICON.curse, dispel = "Curse", duration = 30, elapsed = 10 },
    { icon = ICON.poison, dispel = "Poison", count = 3 }, { icon = ICON.disease, dispel = "Disease" } }

local HEALER_CLASSES = ns:ClassList({ "PRIEST", "DRUID", "SHAMAN", "MONK", "EVOKER", "PALADIN", "PRIEST", "DRUID" })
local HP = { 0.95, 0.82, 0.64, 0.38, 1, 0.71, 0.22, 0.88, 0.55 }
local READY = { [9] = "summon", [14] = "notready", [17] = "res" }

local function member(i, n, role, class)
    local hpMax = role == "TANK" and 720000 or 480000
    return {
        name = n <= 5 and L[PARTY_NAMES[i]] or L.GF_SAMPLE_NAME:format(i),
        class = class, role = role, hp = math.floor(hpMax * HP[((i - 1) % #HP) + 1]), hpMax = hpMax, power = 60,
        powerMax = 100, powerToken = POWER[class] or "MANA", group = tostring(math.floor((i - 1) / 5) + 1),
        leader = i == 1, heal = (i % 4 == 0) and 50000 or 0, absorb = role == "TANK" and 90000 or 0, index = i,
    }
end

-- the states spread over the fake group: your heals, a dispellable debuff, aggro, dead, offline, out of range …
local function states(s, i, n)
    if i % 6 == 2 then
        s.buffs = { { icon = ICON.renew, duration = 12, elapsed = 3 }, { icon = ICON.rejuv, duration = 15, elapsed = 6 } }
    end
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

-- A fake group of n (5, 20 or 40): plain data for UnitFrames' sample source plus the group parts.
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

-- How the headers lay out n players with profile `key`: so many to a line, and the room they take.
function M:SampleSize(key, n)
    local p = self:Profile(key)
    local per = (key == "party" or M.SplitGroups(p)) and 5 or p.perColumn
    return per, M.GroupSize(p, n, per)
end

--[[ Draws a fake group of n with profile `key` into parent (Test frames, the options preview): plain frames from
    UnitFrames:Build, laid out like the headers lay theirs. pool: the caller's frame cache. extra: { [i] = { state = value } },
    more states for player i. ]]
function M:DrawSampleGroup(parent, key, n, pool, extra)
    local p, per = self:Profile(key), (self:SampleSize(key, n))
    local slots = M.Slots(p, n, per)
    local c = M.Corner(p.growth, p.groupGrowth)
    local samples = M.SampleGroup(n)
    for i, more in pairs(extra or {}) do
        for state, v in pairs(more) do samples[i][state] = v end
    end
    for i = 1, n do
        local f = pool[i]
        if not f then
            f = UF:Build(parent, "group." .. key, { sample = samples[i] })
            f:EnableMouse(false)
            self:BuildGroupParts(f)
            pool[i] = f
        end
        if f.unitKey ~= "group." .. key then
            f.unitKey = "group." .. key
        end
        f.sample = samples[i]
        f.noPower = not M.PowerFor(p, samples[i].role)
        f.layoutDone = nil
        f:ClearAllPoints()
        f:SetPoint(c, parent, c, slots[i][1], slots[i][2])
        f:Show()
        self:UpdateButton(f)
    end
    for i = n + 1, #pool do pool[i]:Hide() end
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
