local _, ns = ...
local Secret = ns.Secret
local M = ns.modules.UnitFrames

--[[ Which auras a spell has. An aura on a player is found by its spell ID (Spots.lua), and that is not always the ID of the
    spell in the book: some spells leave an aura of their own, and on WoW Forever every rank has one.

    M.GroupSpells()   the spells of yours that stay on other players, as the game lists them for your class and
                      specialization (Cooldown Manager > Group Buffs), without those hidden there:
                      { { id, shown = the rank you use, name, icon, known }, … }
    M.AuraIDs(id)     { [spellID] = true, … }: the spell, its ranks, and what it was seen to leave
    M.WatchAuras(ids) the spells somebody looks for: what they leave is learned when you cast them outside a fight

    PUI_AURA_IDS fires when any of these answers changed. ]]
local groupSpells, signature
local synced = false -- the game has told which group buffs you hide (until then: those it hides by itself)
local ranks = {}     -- name -> { spellID, … }
local textless = {}  -- spells whose rank the client is still loading
local watched = {}   -- name -> true

local function nameOf(id)
    local name = C_Spell.GetSpellName(id)
    return type(name) == "string" and not Secret.IsSecret(name) and name or nil
end

---------------------------------------------------------------- the game's list
local function hidden(items)
    local out = {}
    for _, id in ipairs(C_UnitAuras.GetHiddenGroupBuffs() or {}) do out[id] = true; synced = true end
    if not synced then
        for _, item in ipairs(items) do
            if bit.band(item.flags, Enum.GroupBuffItemFlags.HideByDefault) ~= 0 then out[item.spellID] = true end
        end
    end
    return out
end

function M.GroupSpells()
    if groupSpells then return groupSpells end
    groupSpells, signature = {}, ""
    local items = C_CooldownViewer.GetGroupBuffItems() or {}
    local off = hidden(items)
    for _, item in ipairs(items) do
        if not off[item.spellID] then
            groupSpells[#groupSpells + 1] = { id = item.spellID, shown = item.displaySpellID, name = item.name,
                icon = item.iconID, known = item.isKnown }
            signature = signature .. item.spellID .. ":" .. item.displaySpellID .. (item.isKnown and "+" or "-")
        end
    end
    return groupSpells
end

---------------------------------------------------------------- ranks, and auras of their own
-- "Rejuvenation(Rank 3)" is the spell of that rank in the client's words: its subtext with another number.
local function ranksOf(name, id)
    if ranks[name] then return ranks[name] end
    local out = {}
    local sub = C_Spell.GetSpellSubtext(id)
    if type(sub) ~= "string" or sub == "" then textless[id] = true; return out end
    ranks[name] = out
    for n = 1, sub:find("%d") and 20 or 0 do
        local rank = C_Spell.GetSpellIDForSpellIdentifier(name .. "(" .. sub:gsub("%d+", tostring(n), 1) .. ")")
        if rank then out[#out + 1] = rank end
    end
    return out
end

local function learned() -- name -> { [spellID] = true }, for the account
    local g = ns.DB.sv.global
    g.auraIDs = g.auraIDs or {}
    return g.auraIDs
end

function M.AuraIDs(id)
    local out = { [id] = true }
    for _, spell in ipairs(M.GroupSpells()) do
        if spell.id == id then out[spell.shown] = true end
    end
    local name = nameOf(id)
    if not name then return out end
    if ns:Supports("spellRanks") then for _, rank in ipairs(ranksOf(name, id)) do out[rank] = true end end
    for other in pairs(learned()[name] or {}) do out[other] = true end
    return out
end

function M.WatchAuras(ids)
    for _, id in ipairs(ids) do
        local name = nameOf(id)
        if name then watched[name] = true end
    end
end

-- Your aura of that name on somebody near: an ID that is not the spell's own is kept.
local UNITS = { "target", "player", "mouseover", "focus", "party1", "party2", "party3", "party4" }
local function learn(name, cast)
    for _, unit in ipairs(UNITS) do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, unit, name, "HELPFUL|PLAYER")
        local id = ok and type(aura) == "table" and aura.spellId
        if id and not Secret.IsSecret(id) then
            local all = learned()
            if id ~= cast and not (all[name] and all[name][id]) then
                all[name] = all[name] or {}
                all[name][id] = true
                ns.Events:Fire("PUI_AURA_IDS")
            end
            return
        end
    end
end

---------------------------------------------------------------- events
ns.Events:OnUnit("UNIT_SPELLCAST_SUCCEEDED", watched, function(_, _, _, _, spellID)
    if InCombatLockdown() or not next(watched) or Secret.IsSecret(spellID) then return end
    local name = nameOf(spellID)
    if name and watched[name] then C_Timer.After(0.3, function() learn(name, spellID) end) end
end, "player")

-- The list as it is now: talents, a new rank, another specialization, or a buff hidden in the Cooldown Manager.
local asked = false
local function lookAgain()
    asked = false
    local before = signature
    groupSpells = nil
    wipe(ranks)
    M.GroupSpells()
    if signature ~= before then ns.Events:Fire("PUI_AURA_IDS") end
end
local function changed()
    if asked or not groupSpells then return end -- (nobody asked for the list yet)
    asked = true
    C_Timer.After(0.5, lookAgain)
end
for _, ev in ipairs({ "SPELLS_CHANGED", "PLAYER_SPECIALIZATION_CHANGED" }) do ns.Events:On(ev, watched, changed) end
ns.Events:On("HIDDEN_GROUP_BUFFS_CHANGED", watched, function() synced = true; changed() end)
ns.Events:On("SPELL_TEXT_UPDATE", watched, function(_, _, spellID)
    if not textless[spellID] then return end
    wipe(textless)
    ns.Events:Fire("PUI_AURA_IDS")
end)
