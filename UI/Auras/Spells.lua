local _, ns = ...
local Secret = ns.Secret
local S = {}
ns.SpellAuras = S

--[[ Which auras a spell has. An aura is found by its spell ID (Set.lua), and that is not always the ID of the spell in the
    book: some spells leave an aura of their own, and on WoW Forever every rank has one. The game's Cooldown Manager knows most
    of it, for the class and specialization you play.

    ns.SpellAuras
        .Group()     the spells of yours that stay on other players (Cooldown Manager > Group Buffs), without those hidden
                     there: { { id, shown = the rank you use, name, icon, known }, … }
        .Debuffs()   what you fight with and that stays on an enemy, without crowd control, in the order of the Cooldown
                     Manager: { { id, name, icon }, … }; .more = the rest of what stays on an enemy, for a list to pick from
        .Info(id)    { id, name, icon }
        .IDs(id)     { [spellID] = true, … }: the spell, its ranks, what the game says it leaves, and what it was seen to leave
        .In(text)    the spells a list names: "774, Regrowth" -> { 774, 8936 }
        .IDsIn(text) the auras of all of them
        .Watch(ids)  the spells somebody looks for on players: what they leave is learned when you cast them outside a fight
        .Report()    what the Cooldown Manager says about the spells you know, a line for each (for /vortex report)

    VUI_AURA_IDS fires when any of these answers changed. ]]
local groupSpells, signature
local book            -- what the Cooldown Manager says: { links = { [spellID] = { auraID, … } }, debuffs = { … }, signature = "" }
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

function S.Group()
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

-- Its other lists, those with what you fight with first.
local LISTS, FIGHT = { "Essential", "TrackedBar", "SpecAgnosticEssential", "Utility", "TrackedBuff", "SpecAgnosticTracked" }, 3

local function entries()
    local out = {}
    for n, list in ipairs(LISTS) do
        for _, id in ipairs(C_CooldownViewer.GetCooldownViewerCategorySet(Enum.CooldownViewerCategory[list], true) or {}) do
            local e = C_CooldownViewer.GetCooldownViewerCooldownInfo(id)
            if e and e.spellID then
                out[#out + 1] = { id = e.spellID, shown = e.overrideSpellID or e.spellID, known = e.isKnown, fight = n <= FIGHT,
                    links = e.linkedSpellIDs, stays = e.hasAura and not e.selfAura }
            end
        end
    end
    return out
end

local function readBook()
    local all, links, stays, seen = entries(), {}, {}, {}
    for _, e in ipairs(all) do -- (one list may know about a spell what another does not)
        stays[e.id] = stays[e.id] or e.stays
        links[e.id] = links[e.id] or {}
        links[e.shown] = links[e.shown] or links[e.id]
        for _, aura in ipairs(e.links) do table.insert(links[e.id], aura) end
    end
    book = { links = links, debuffs = { more = {} }, signature = "" }
    for _, e in ipairs(all) do
        local name = stays[e.id] and C_Spell.IsSpellHarmful(e.shown) and nameOf(e.shown)
        if name and not seen[name] then
            seen[name] = true
            local fight = e.fight and e.known and not C_Spell.IsSpellCrowdControl(e.shown)
            table.insert(fight and book.debuffs or book.debuffs.more, { id = e.id, name = name, icon = C_Spell.GetSpellTexture(e.shown) })
            book.signature = book.signature .. e.shown .. (fight and "+" or "-")
        end
    end
end

function S.Debuffs()
    if not book then readBook() end
    return book.debuffs
end

function S.Report()
    local out = {}
    for _, e in ipairs(entries()) do
        if e.known then
            local harm = C_Spell.IsSpellHarmful(e.shown)
            out[#out + 1] = ("%d %s:%s%s%s > %s"):format(e.id, tostring(nameOf(e.shown)), e.fight and " fight" or "",
                e.stays and " stays" or "", harm and " harmful" or "", table.concat(e.links, " "))
        end
    end
    return out
end

function S.Info(id)
    for _, s in ipairs(S.Group()) do if s.id == id then return s end end
    return { id = id, name = C_Spell.GetSpellName(id), icon = C_Spell.GetSpellTexture(id) }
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

function S.IDs(id)
    local out = { [id] = true }
    for _, spell in ipairs(S.Group()) do
        if spell.id == id then out[spell.shown] = true end
    end
    if not book then readBook() end
    for _, aura in ipairs(book.links[id] or {}) do out[aura] = true end
    local name = nameOf(id)
    if not name then return out end
    if ns:Supports("spellRanks") then for _, rank in ipairs(ranksOf(name, id)) do out[rank] = true end end
    for other in pairs(learned()[name] or {}) do out[other] = true end
    return out
end

function S.In(text)
    local out = {}
    for part in tostring(text or ""):gmatch("[^,;\n]+") do
        part = strtrim(part)
        local id = tonumber(part) or part ~= "" and C_Spell.GetSpellIDForSpellIdentifier(part)
        if id then out[#out + 1] = id end
    end
    return out
end

function S.IDsIn(text)
    local out = {}
    for _, id in ipairs(S.In(text)) do for aura in pairs(S.IDs(id)) do out[aura] = true end end
    return out
end

function S.Watch(ids)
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
                ns.Events:Fire("VUI_AURA_IDS")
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

-- The lists as they are now: talents, a new rank, another specialization, or a buff hidden in the Cooldown Manager.
local asked = false
local function lookAgain()
    asked = false
    local before, knew = signature, book and book.signature
    groupSpells, book = nil, nil
    wipe(ranks)
    S.Group()
    if knew then readBook() end
    if signature ~= before or knew and book.signature ~= knew then ns.Events:Fire("VUI_AURA_IDS") end
end
local function changed()
    if asked or not (groupSpells or book) then return end -- (nobody asked for a list yet)
    asked = true
    C_Timer.After(0.5, lookAgain)
end
for _, ev in ipairs({ "SPELLS_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "COOLDOWN_VIEWER_DATA_LOADED",
    "COOLDOWN_VIEWER_TABLE_HOTFIXED" }) do ns.Events:On(ev, watched, changed) end
ns.Events:On("HIDDEN_GROUP_BUFFS_CHANGED", watched, function() synced = true; changed() end)
ns.Events:On("SPELL_TEXT_UPDATE", watched, function(_, _, spellID)
    if not textless[spellID] then return end
    wipe(textless)
    ns.Events:Fire("VUI_AURA_IDS")
end)
