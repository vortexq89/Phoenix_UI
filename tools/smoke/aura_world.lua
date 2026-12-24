-- A player with spells, in a game whose aura container is the client's own code (aura_container.lua): for the tests of auras by
-- spell (spot_tests.lua) and of whole rows (row_tests.lua). Sets T.world, T.SPELLS, T.item and T.cooldown.
return function(T)
    local env, ns, fire = T.env, T.ns, T.fire
    local GF, NP = ns.modules.GroupFrames, ns.modules.NamePlates
    local FOREVER = ns.flavor ~= "retail"

    -- id = { name, icon }
    local SPELLS = { [774] = { "Rejuvenation", 1 }, [8936] = { "Regrowth", 2 }, [33763] = { "Lifebloom", 3 }, [48438] = { "Wild Growth", 4 },
        [155777] = { "Germination", 5 }, [1126] = { "Mark of the Wild", 6 }, [102342] = { "Ironbark", 7 }, [1058] = { "Rejuvenation", 1 },
        [1430] = { "Rejuvenation", 1 },
        -- on enemies: the spell in the book, and the aura it leaves
        [8921] = { "Moonfire", 11 }, [164812] = { "Moonfire", 11 }, [93402] = { "Sunfire", 12 }, [164815] = { "Sunfire", 12 },
        [1822] = { "Rake", 13 }, [155722] = { "Rake", 13 }, [1079] = { "Rip", 14 }, [5211] = { "Mighty Bash", 15 }, [770] = { "Faerie Fire", 16 },
        [339] = { "Entangling Roots", 17 } }
    local RANKS = { ["Rejuvenation(Rank 1)"] = 774, ["Rejuvenation(Rank 2)"] = 1058, ["Rejuvenation(Rank 3)"] = 1430 }
    local HARMFUL = { [8921] = true, [93402] = true, [1822] = true, [1079] = true, [5211] = true, [770] = true, [339] = true }
    local CONTROL = { [5211] = true, [339] = true }
    T.SPELLS = SPELLS
    function T.item(id, known, hide)
        return { spellID = id, displaySpellID = id, name = SPELLS[id][1], iconID = SPELLS[id][2], flags = hide and 1 or 0, isKnown = known }
    end
    -- An entry of the Cooldown Manager: o = { known =, aura = it leaves one, self = on you, links = the auras, now = the spell it is now }
    function T.cooldown(id, o)
        o = o or {}
        return { spellID = id, overrideSpellID = o.now or id, isKnown = o.known ~= false, hasAura = o.aura ~= false, selfAura = o.self or false,
            linkedSpellIDs = o.links or {} }
    end

    -- A druid in a group, who hides Mark of the Wild (hidden: another list). fn(w): w.W the game's container,
    -- w.auras(unit, { id, mine = , left =, whole =, bad = true, control = true, type = "Magic" }, …), w.later() runs timers,
    -- w.cooldowns = { Essential = { T.cooldown(…), … }, … }
    function T.world(fn, hidden)
        local names = { "CreateFrame", "C_Timer", "C_CooldownViewer", "C_UnitAuras", "C_Spell", "InCombatLockdown", "UnitExists", "UnitGUID", "GetTime",
            "AuraContainerSortMethod", "AuraContainerSortDirection", "AnchorUtil", "UnitAffectingCombat" }
        local saved = {}
        for _, n in ipairs(names) do saved[n] = rawget(env, n) end
        rawset(env.Enum, "GroupBuffItemFlags", { HideByDefault = 1 })
        rawset(env.Enum, "StatusBarTimerDirection", { ElapsedTime = 0, RemainingTime = 1 })
        local W = dofile(T.ROOT .. "/tools/smoke/aura_container.lua")(T.ADDONS)
        local w = { W = W, state = W.state, timers = {}, hidden = hidden or { 1126 }, guid = {}, near = {}, combat = false, cooldowns = {}, fighting = {} }
        local item = T.item
        w.list = { item(1126, true, true), item(774, true), item(8936, true), item(33763, true), item(48438, true), item(155777, false) }
        for _, n in ipairs({ "AuraContainerSortMethod", "AuraContainerSortDirection", "AnchorUtil" }) do rawset(env, n, W.G[n]) end
        rawset(env, "CreateFrame", function(kind, name, parent, template)
            if kind == "AuraContainer" or (type(parent) == "table" and W.state(parent)) then return W.CreateFrame(kind, name, parent, template) end
            return saved.CreateFrame(kind, name, parent, template)
        end)
        rawset(env, "C_Timer", setmetatable({ After = function(_, f) w.timers[#w.timers + 1] = f end }, { __index = saved.C_Timer }))
        local LISTS = {}
        for i, list in ipairs({ "Essential", "Utility", "TrackedBuff", "TrackedBar", "GroupBuff", "SpecAgnosticEssential", "SpecAgnosticTracked" }) do
            LISTS[list], LISTS[i - 1] = i - 1, list
        end
        rawset(env.Enum, "CooldownViewerCategory", LISTS)
        rawset(env, "C_CooldownViewer", setmetatable({ GetGroupBuffItems = function() return w.list end,
            GetCooldownViewerCategorySet = function(list)
                local out = {}
                for i in ipairs(w.cooldowns[LISTS[list]] or {}) do out[i] = list * 100 + i end
                return out
            end,
            GetCooldownViewerCooldownInfo = function(id) return w.cooldowns[LISTS[math.floor(id / 100)]][id % 100] end,
        }, { __index = saved.C_CooldownViewer }))
        rawset(env, "C_UnitAuras", setmetatable({ GetHiddenGroupBuffs = function() return w.hidden end, GetUnitAuras = function() return {} end,
            GetAuraDataBySpellName = function(unit, name) return w.near[unit] and w.near[unit][name] end }, { __index = saved.C_UnitAuras }))
        rawset(env, "C_Spell", setmetatable({ GetSpellName = function(id) return SPELLS[id] and SPELLS[id][1] end,
            GetSpellTexture = function(id) return SPELLS[id] and SPELLS[id][2] end,
            GetSpellSubtext = function(id) return SPELLS[id] and (FOREVER and "Rank 1" or "") end,
            IsSpellHarmful = function(id) return HARMFUL[id] or false end, IsSpellCrowdControl = function(id) return CONTROL[id] or false end,
            GetSpellIDForSpellIdentifier = function(s)
                if RANKS[s] then return FOREVER and RANKS[s] or nil end
                local found
                for id, sp in pairs(SPELLS) do if sp[1] == s and (not found or id < found) then found = id end end
                return found
            end }, { __index = saved.C_Spell }))
        rawset(env, "InCombatLockdown", function() return w.combat end)
        rawset(env, "UnitAffectingCombat", function(unit) return w.fighting[unit] or false end)
        rawset(env, "GetTime", function() return W.now end)
        rawset(env, "UnitExists", function() return true end)
        rawset(env, "UnitGUID", function(unit) return w.guid[unit] or unit end)
        function w.later()
            for _ = 1, 5 do
                local list = w.timers
                w.timers = {}
                for _, f in ipairs(list) do f() end
            end
        end
        local instance = 0
        function w.auras(unit, ...)
            W.auras[unit] = {}
            for _, a in ipairs({ ... }) do
                instance = instance + 1
                table.insert(W.auras[unit], { auraInstanceID = instance, spellId = a[1], name = SPELLS[a[1]][1], icon = SPELLS[a[1]][2],
                    isHelpful = not a.bad, mine = a.mine ~= false, duration = a.whole or 15, expirationTime = W.now + (a.left or 10),
                    applications = a.count or 0, dispelName = a.type, flags = { CROWD_CONTROL = a.control } })
            end
            W.Update(unit)
        end
        fire("SPELLS_CHANGED")
        w.later()
        local ok, e = pcall(fn, w)
        W.secret, w.combat, w.list, w.cooldowns = false, false, {}, {} -- (nobody's spells again, for whoever comes next)
        fire("SPELLS_CHANGED")
        w.later()
        for _, n in ipairs(names) do rawset(env, n, saved[n]) end
        GF.ResetSpots()
        NP.ResetAuras()
        assert(ok, e)
        assert(#W.errors == 0, W.errors[1])
    end
end
