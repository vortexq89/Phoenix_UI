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

    -- The game's own list of questions about auras: those it refuses an addon while they are secret, and those it does not answer.
    local REFUSED, SILENT = {}, {}
    do
        local f = assert(io.open(T.ADDONS .. "/Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua"))
        local name
        for line in f:lines() do
            name = line:match('Name = "(%w+)"') or name -- (a function's rules follow its name, before its arguments)
            if line:find("RequiresUnitAuraAccess = true") then REFUSED[name] = true
            elseif line:find("RequiresNonSecretAura = true") then SILENT[name] = true end
        end
        f:close()
        assert(REFUSED.GetUnitAuras and REFUSED.GetAuraDataByIndex and SILENT.GetPlayerAuraBySpellID, "the game's rules read differently now")
    end
    local function guarded(W, answers)
        for name in pairs(REFUSED) do
            local fn = answers[name] or function() end
            answers[name] = function(...) assert(not W.secret, name .. ": auras are secret"); return fn(...) end
        end
        for name in pairs(SILENT) do
            local fn = answers[name] or function() end
            answers[name] = function(...) if not W.secret then return fn(...) end end
        end
        return answers
    end

    -- The buttons of a set's rows that show, as they stand: { { name, x, y, b }, … }, and their names in that order
    local NAME = {} -- picture -> spell
    for _, s in pairs(SPELLS) do NAME[s[2]] = s[1] end
    function T.seen(w, set)
        local out = {}
        for _, line in ipairs(set.lines) do
            for _, b in ipairs(line) do
                local s = w.state(b)
                if s.shown then
                    out[#out + 1] = { name = NAME[w.state(b.Icon or b.bare).texture], x = s.points[1][4], y = s.points[1][5], b = b }
                end
            end
        end
        table.sort(out, function(a, b) if a.y ~= b.y then return a.y < b.y end return a.x < b.x end)
        return out
    end
    function T.names(w, set)
        local out = {}
        for i, s in ipairs(T.seen(w, set)) do out[i] = s.name end
        return table.concat(out, ", ")
    end

    -- A druid in a group, who hides Mark of the Wild (hidden: another list). fn(w): w.W the game's container,
    -- w.auras(unit, { id, mine = , left =, whole =, bad = true, control = true, type = "Magic", flags = {} }, …), w.later() runs
    -- timers, w.fight(on) starts or ends a fight, w.friend[unit] = true, w.cooldowns = { Essential = { T.cooldown(…), … }, … }
    function T.world(fn, hidden)
        local names = { "CreateFrame", "C_Timer", "C_CooldownViewer", "C_UnitAuras", "C_Spell", "InCombatLockdown", "UnitExists", "UnitGUID", "GetTime",
            "AuraContainerSortMethod", "AuraContainerSortDirection", "AnchorUtil", "UnitAffectingCombat", "UnitCanAttack",
            "C_Secrets" }
        local saved = {}
        for _, n in ipairs(names) do saved[n] = rawget(env, n) end
        rawset(env.Enum, "GroupBuffItemFlags", { HideByDefault = 1 })
        rawset(env.Enum, "StatusBarTimerDirection", { ElapsedTime = 0, RemainingTime = 1 })
        local W = dofile(T.ROOT .. "/tools/smoke/aura_container.lua")(T.ADDONS)
        for _, n in ipairs({ "CustomAuraButtonDispelTypeStealableFilter", "CustomAuraButtonDispelTypeTextureStyle" }) do
            rawset(env.Enum, n, W.G.Enum[n]) -- (the same numbers on both sides)
        end
        local w = { W = W, state = W.state, timers = {}, hidden = hidden or { 1126 }, guid = {}, near = {}, combat = false, cooldowns = {}, fighting = {}, friend = {} }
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
        rawset(env, "C_UnitAuras", setmetatable(guarded(W, { GetHiddenGroupBuffs = function() return w.hidden end,
            GetUnitAuras = function(unit) return W.auras[unit] or {} end, GetAuraDataByIndex = function(unit, i) return (W.auras[unit] or {})[i] end,
            GetAuraDataBySpellName = function(unit, name) return w.near[unit] and w.near[unit][name] end }), { __index = saved.C_UnitAuras }))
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
        rawset(env, "UnitCanAttack", function(_, unit) return not w.friend[unit] end)
        local function closed() return W.secret end
        rawset(env, "C_Secrets", { ShouldAurasBeSecret = closed, ShouldSpellAuraBeSecret = closed })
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
        function w.fight(on)
            W.secret, w.combat = on, on
            fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
            w.later()
            W.Tick()
        end
        local instance = 0
        function w.auras(unit, ...)
            W.auras[unit] = {}
            for _, a in ipairs({ ... }) do
                instance = instance + 1
                local flags = { CROWD_CONTROL = a.control }
                for k, v in pairs(a.flags or {}) do flags[k] = v end
                table.insert(W.auras[unit], { auraInstanceID = instance, spellId = a[1], name = SPELLS[a[1]][1], icon = SPELLS[a[1]][2],
                    isHelpful = not a.bad, mine = a.mine ~= false, duration = a.whole or 15, expirationTime = W.now + (a.left or 10),
                    applications = a.count or 0, dispelName = a.type, isStealable = a.steal or false, flags = flags })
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
        for _, m in ipairs({ GF, NP, ns.modules.UnitFrames }) do m.ResetAuras() end
        assert(ok, ok or tostring(e) .. (W.errors[1] and " (in the container: " .. W.errors[1] .. ")" or ""))
        assert(#W.errors == 0, W.errors[1])
    end
end
