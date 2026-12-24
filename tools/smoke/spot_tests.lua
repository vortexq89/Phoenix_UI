-- Tests of auras by spell: Phoenix_UI_UnitFrames/Spots.lua and SpellIDs.lua, and what Group Frames makes of them (Spells.lua).
-- The aura container is the game's own code (tools/smoke/aura_container.lua), so what shows here is what its rules let through.
return function(T)
    local env, ns, try, fire = T.env, T.ns, T.try, T.fire
    local UF, GF = ns.modules.UnitFrames, ns.modules.GroupFrames
    local FOREVER = ns.flavor ~= "retail"

    -- id = { name, icon, id of the aura it leaves when that is another one }
    local SPELLS = { [774] = { "Rejuvenation", 1 }, [8936] = { "Regrowth", 2 }, [33763] = { "Lifebloom", 3 }, [48438] = { "Wild Growth", 4 },
        [155777] = { "Germination", 5 }, [1126] = { "Mark of the Wild", 6 }, [102342] = { "Ironbark", 7 }, [1058] = { "Rejuvenation", 1 },
        [1430] = { "Rejuvenation", 1 } }
    local RANKS = { ["Rejuvenation(Rank 1)"] = 774, ["Rejuvenation(Rank 2)"] = 1058, ["Rejuvenation(Rank 3)"] = 1430 }
    local function item(id, known, hide)
        return { spellID = id, displaySpellID = id, name = SPELLS[id][1], iconID = SPELLS[id][2], flags = hide and 1 or 0, isKnown = known }
    end

    -- A druid in a group, who hides Mark of the Wild (hidden: another list). fn(w): w.W the game's container, w.auras(unit, { id, mine = , left =, whole = }, …), w.later() runs timers.
    local function world(fn, hidden)
        local names = { "CreateFrame", "C_Timer", "C_CooldownViewer", "C_UnitAuras", "C_Spell", "InCombatLockdown", "UnitExists", "UnitGUID", "GetTime" }
        local saved = {}
        for _, n in ipairs(names) do saved[n] = rawget(env, n) end
        rawset(env.Enum, "GroupBuffItemFlags", { HideByDefault = 1 })
        rawset(env.Enum, "StatusBarTimerDirection", { ElapsedTime = 0, RemainingTime = 1 })
        local W = dofile(T.ROOT .. "/tools/smoke/aura_container.lua")(T.ADDONS)
        local w = { W = W, state = W.state, timers = {}, hidden = hidden or { 1126 }, guid = {}, near = {}, combat = false }
        w.list = { item(1126, true, true), item(774, true), item(8936, true), item(33763, true), item(48438, true), item(155777, false) }
        rawset(env, "CreateFrame", function(kind, name, parent, template)
            if kind == "AuraContainer" or (type(parent) == "table" and W.state(parent)) then return W.CreateFrame(kind, name, parent, template) end
            return saved.CreateFrame(kind, name, parent, template)
        end)
        rawset(env, "C_Timer", setmetatable({ After = function(_, f) w.timers[#w.timers + 1] = f end }, { __index = saved.C_Timer }))
        rawset(env, "C_CooldownViewer", setmetatable({ GetGroupBuffItems = function() return w.list end }, { __index = saved.C_CooldownViewer }))
        rawset(env, "C_UnitAuras", setmetatable({ GetHiddenGroupBuffs = function() return w.hidden end, GetUnitAuras = function() return {} end,
            GetAuraDataBySpellName = function(unit, name) return w.near[unit] and w.near[unit][name] end }, { __index = saved.C_UnitAuras }))
        rawset(env, "C_Spell", setmetatable({ GetSpellName = function(id) return SPELLS[id] and SPELLS[id][1] end,
            GetSpellTexture = function(id) return SPELLS[id] and SPELLS[id][2] end,
            GetSpellSubtext = function(id) return SPELLS[id] and (FOREVER and "Rank 1" or "") end,
            GetSpellIDForSpellIdentifier = function(s)
                if RANKS[s] then return FOREVER and RANKS[s] or nil end
                for id, sp in pairs(SPELLS) do if sp[1] == s then return id end end
            end }, { __index = saved.C_Spell }))
        rawset(env, "InCombatLockdown", function() return w.combat end)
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
                table.insert(W.auras[unit], { auraInstanceID = instance, spellId = a[1], name = SPELLS[a[1]][1], icon = SPELLS[a[1]][2], isHelpful = true,
                    mine = a.mine ~= false, duration = a.whole or 15, expirationTime = W.now + (a.left or 10), applications = a.count or 0 })
            end
            W.Update(unit)
        end
        fire("SPELLS_CHANGED")
        w.later()
        local ok, e = pcall(fn, w)
        W.secret, w.combat, w.list = false, false, {} -- (nobody's spells again, for whoever comes next)
        fire("SPELLS_CHANGED")
        w.later()
        for _, n in ipairs(names) do rawset(env, n, saved[n]) end
        GF.ResetSpots()
        assert(ok, e)
        assert(#W.errors == 0, W.errors[1])
    end

    local LOOK = GF:Profile("raid").auras
    local GREEN = { r = 0.1, g = 0.9, b = 0.2, a = 1 }
    local function spot(id, o)
        local s = { ids = { [id] = true }, filter = "HELPFUL|PLAYER", icon = SPELLS[id][2], style = "icon", point = "TOPRIGHT", x = -1, y = -1, size = 12,
            length = 30, color = GREEN }
        for k, v in pairs(o or {}) do s[k] = v end
        return s
    end
    local function button(w)
        local b = w.W.CreateFrame("Button")
        local health = w.W.CreateFrame("StatusBar", nil, b)
        health:SetStatusBarTexture("bar")
        return UF.Spots(b, health), b, health
    end

    -- (first of all: until the game has told which buffs you hide, those it hides by itself count)
    try("spots: which auras a spell has", function()
        world(function(w)
            local list = UF.GroupSpells()
            assert(#list == 5 and list[1].id == 774, "a buff the game hides by itself is in the list")
            w.hidden = { 8936 }
            fire("HIDDEN_GROUP_BUFFS_CHANGED", w.hidden); w.later()
            list = UF.GroupSpells()
            local ids = {}
            for _, s in ipairs(list) do ids[s.id] = true end
            assert(not ids[8936] and ids[1126], "the choice in the Cooldown Manager does not count")
            w.hidden = {}
            ids = UF.AuraIDs(774)
            assert(ids[774] and (ids[1430] ~= nil) == FOREVER, "ranks: only on WoW Forever, and all of them")
            -- a spell that leaves an aura with another ID: learned from the first cast outside a fight
            local asked = 0
            ns.Events:Listen("PUI_AURA_IDS", w, function() asked = asked + 1 end)
            UF.WatchAuras({ 102342 })
            assert(not UF.AuraIDs(102342)[999], "known before it was seen")
            w.near.target = { Ironbark = { spellId = 999 } }
            w.combat = true
            fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 102342); w.later()
            assert(not UF.AuraIDs(102342)[999], "auras were read in a fight")
            w.combat = false
            fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 102342); w.later()
            assert(UF.AuraIDs(102342)[999] and asked == 1, "the aura of the spell was not learned")
            fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 102342); w.later()
            assert(asked == 1, "it is learned again with every cast")
            ns.Events:OffAll(w)
            ns.DB.sv.global.auraIDs = nil
        end, {})
    end)

    try("spots: a spell shows in its own place, only yours, and goes when it ends", function()
        world(function(w)
            local set = button(w)
            set:Layout({ spot(774), spot(8936, { point = "BOTTOMRIGHT" }) }, LOOK)
            set:SetUnit("party1", "a")
            w.auras("party1", { 8936 }, { 774, mine = false })
            local rejuv, regrowth = w.state(set.buttons[1]), w.state(set.buttons[2])
            assert(regrowth.shown and not rejuv.shown, "somebody else's spell lit up, or yours did not")
            assert(w.state(set.buttons[2].Icon).texture == 2 and w.state(set.buttons[2].Cooldown).duration.whole == 15, "the icon or its time is wrong")
            assert(regrowth.points[1][1] == "BOTTOMRIGHT" and regrowth.w == 12, "it is not where it belongs")
            w.auras("party1", { 774, count = 3 })
            assert(rejuv.shown and not regrowth.shown and w.state(set.buttons[1].Count).text == 3, "the next aura did not take over")
            w.auras("party1")
            assert(not rejuv.shown, "it stays after the aura is gone")
        end)
    end)

    try("spots: they follow the unit, and the person behind it", function()
        world(function(w)
            local set = button(w)
            set:Layout({ spot(774) }, LOOK)
            w.auras("party1", { 774 })
            set:SetUnit("party1", "a")
            w.W.Tick()
            assert(w.state(set.buttons[1]).shown, "the aura was there before the button")
            set:SetUnit("party2", "b")
            w.W.Tick()
            assert(not w.state(set.buttons[1]).shown, "party1's aura is shown for party2")
            set:SetUnit("party1", "a"); w.W.Tick()
            w.W.auras.party1 = {} -- somebody new is party1 now: the game says nothing about auras
            set:SetUnit("party1", "a"); w.W.Tick()
            assert(w.state(set.buttons[1]).shown, "the same person was read again for nothing")
            set:SetUnit("party1", "c"); w.W.Tick()
            assert(not w.state(set.buttons[1]).shown, "the auras of whoever was party1 before are still shown")
            w.auras("party1", { 774 })
            set:SetUnit(nil); w.W.Tick()
            assert(not set.native:IsEnabled(), "a button nobody is on still listens")
        end)
    end)

    try("spots: in a fight a new spell counts at once, a new look when it is over", function()
        world(function(w)
            local W, set = w.W, button(w)
            set:Layout({ spot(774) }, LOOK)
            set:SetUnit("party1", "a")
            w.auras("party1", { 774 }, { 8936 })
            local b = set.buttons[1]
            W.secret = true
            set:Layout({ spot(8936, { size = 20 }), spot(33763, { point = "TOPLEFT" }) }, LOOK)
            W.Tick()
            assert(w.state(b.Icon).texture == 2 and w.state(b).w == 12, "in the fight: the new spell, the old size")
            assert(set.buttons[2] and w.state(set.buttons[2]).w == 12, "a spot that is new in the fight was not dressed")
            fire("ADDON_RESTRICTION_STATE_CHANGED"); w.later()
            assert(w.state(b).w == 12, "an aura button was touched while auras are secret")
            W.secret = false
            fire("PLAYER_REGEN_ENABLED"); w.later()
            assert(w.state(b).w == 20, "the new size never came")
            set:Layout({ spot(774) }, LOOK); W.Tick()
            assert(w.state(b).shown and w.state(b.Icon).texture == 1 and not w.state(set.buttons[2]).shown and not set.native:IsAuraSlotEnabled("2"),
                "a spot that is no longer wanted is still on")
        end)
    end)

    try("spots: icon, square, bar, the health's colour and an outline", function()
        world(function(w)
            local set, owner, health = button(w)
            local function look(style)
                set:Layout({ spot(774, { style = style, texture = "smooth" }) }, LOOK)
                w.auras("party1", { 774 })
                local b = set.buttons[1]
                return b, w.state(b), w.state(b.Icon), b.bar and w.state(b.bar), b.tint and w.state(b.tint)
            end
            set:SetUnit("party1", "a")
            local b, own, icon = look("icon")
            assert(own.shown and icon.shown and icon.texture == 1, "icon")
            assert(not b.bar and not b.tint and not b.glow and not b.flashIn, "parts were made that this look does not need")
            b, own, icon = look("square")
            assert(icon.shown and icon.texture == ns.Media.textures.WHITE and icon.color[2] == 0.9, "a square is not its colour")
            local bar, tint
            b, own, icon, bar = look("bar")
            assert(bar.shown and not icon.shown and own.w == 30 and own.h == 12 and bar.duration.whole == 15 and bar.direction == env.Enum.StatusBarTimerDirection.RemainingTime, "bar")
            b, own, icon, bar, tint = look("fill")
            assert(tint.shown and not bar.shown and not icon.shown and tint.texture == "smooth" and tint.points[1][2] == health:GetStatusBarTexture(),
                "the colour does not lie on the health that is left")
            assert(own.level == owner:GetFrameLevel() + 2 and w.state(b.Cooldown).duration == nil, "it covers what is drawn over the health")
            b, own, icon, bar, tint = look("edge")
            assert(own.points[1][2] == owner and not tint.shown and not icon.shown and own.level > owner:GetFrameLevel() + 2, "outline")
            b, own, icon, bar, tint = look("icon")
            assert(icon.shown and icon.texture == 1 and icon.color[1] == 1 and not bar.shown and not tint.shown and w.state(b.Cooldown).duration, "back to an icon")
            assert(own.mouse == false, "it takes the mouse from the player under it")
        end)
    end)

    try("spots: a glow while a new cast loses nothing, a flash when it lands", function()
        world(function(w)
            local set = button(w)
            set:Layout({ spot(774, { glow = true, flash = true }) }, LOOK)
            set:SetUnit("party1", "a")
            w.auras("party1", { 774, left = 15 })
            local b = set.buttons[1]
            local edge, fade = w.state(ns.Skin:BorderPieces(b.glow)[1]), w.state(b.flashIn)
            assert(not edge.shown and fade.plays == 1, "it glows from the start, or did not flash")
            w.W.Tick(11)
            assert(edge.shown, "no glow in the last third")
            set:Layout({ spot(774) }, LOOK); w.W.Tick()
            assert(not edge.shown, "the glow stayed on after it was switched off")
            w.auras("party1"); w.auras("party1", { 774 })
            assert(fade.plays <= 2, "it still flashes")
        end)
    end)


    ---------------------------------------------------------------- party and raid buttons
    local function profile(fn) -- the party settings, given back afterwards
        local p = GF:Profile("party")
        local keep = ns.Util.DeepCopy(p)
        local ok, e = pcall(fn, p)
        for k in pairs(p) do p[k] = nil end
        for k, v in pairs(keep) do p[k] = v end
        GF.ResetSpots()
        assert(ok, e)
    end

    try("your spells: a corner for each, picked ones where you put them", function()
        world(function(w) profile(function(p)
            local function where()
                GF.ResetSpots()
                local out = {}
                for i, s in ipairs(GF:SpotsOf("group.party", p)) do out[i] = ("%s %s %d %d %s"):format(s.spell.name, s.point, s.x, s.y, s.style) end
                return table.concat(out, ", ")
            end
            p.groupAuras.buffs.size = 14
            local all = "Rejuvenation TOPRIGHT -1 -1 icon, Regrowth BOTTOMRIGHT -1 1 icon, Lifebloom TOPRIGHT -16 -1 icon, Wild Growth BOTTOMRIGHT -16 1 icon"
            assert(where() == all, where())
            p.groupAuras.buffs.places = 2
            assert(#GF:SpotsOf("group.party", p) == 4 and where() == all:match("^(.-, .-),"), "the number of places does not count")
            p.groupAuras.buffs.places = 6
            local ind = p.indicators[1]
            ind.kind, ind.spells, ind.point, ind.size, ind.style, ind.mine = "spells", "Ironbark, 774", "CENTER", 10, "square", false
            assert(where():find("^Ironbark CENTER 0 0 square, Rejuvenation CENTER %-11 0 square, Regrowth TOPRIGHT %-1 %-1 icon"),
                "a picked spell should leave its corner to the next: " .. where())
            assert(GF:SpotsOf("group.party", p)[1].filter == "HELPFUL", "anybody's")
            ind.point = "TOPRIGHT"
            assert(where():find("Regrowth BOTTOMRIGHT %-1 1 icon, Lifebloom TOPLEFT 1 %-1 icon"), "a corner on the right is taken: " .. where())
            ind.point = "CENTER"
            ind.together = true; where()
            local s = GF:SpotsOf("group.party", p)[1]
            assert(s.ids[774] and s.ids[102342] and GF:SpotsOf("group.party", p)[2].spell.id == 8936, "one place for both")
            ind.together, ind.style = false, "fill"; where()
            s = GF:SpotsOf("group.party", p)
            assert(s[1].ids[774] and s[2].spell.id == 8936 and s[1].texture, "the health has one colour, not one per spell")
            -- a class without such spells: whatever the filter finds, as before
            w.list = {}
            fire("SPELLS_CHANGED"); w.later()
            ind.kind = "off"
            assert(GF.BuffMode(p) == "corners" and where() == "", "no fallback")
        end) end)
    end)

    -- role and defensive above debuffs on the left, your spells on the right, the marker between them
    try("your spells: nothing on a button covers anything else", function()
        world(function(w)
            w.list = { item(774, true), item(8936, true), item(33763, true), item(48438, true), item(155777, true), item(102342, true) }
            fire("SPELLS_CHANGED"); w.later()
            local Geo, UI = T.Geo, env.UIParent
            local was, bad = { Geo.root, Geo.rootW, Geo.rootH }, {}
            Geo.root, Geo.rootW, Geo.rootH = UI, 1366, 768
            for key in pairs(GF.SIZE_OF) do
                local root, pool = env.CreateFrame("Frame", nil, UI), {}
                root:SetPoint("BOTTOMLEFT", UI, "BOTTOMLEFT", 100, 100)
                root:SetSize(400, 400)
                GF:DrawSampleGroup(root, key, 1, pool, { { everySpell = true } })
                local f, parts = pool[1], {}
                local function add(name, o)
                    local l, b, wide, high = Geo.Rect(o)
                    parts[#parts + 1] = { name, assert(l, key .. ": " .. name .. " has no place"), b, l + wide, b + high }
                end
                add("role", f.Role); add("marker", f.Marker); add("defensive", f.Defensive.buttons[1])
                for i = 1, GF:Profile(key).groupAuras.debuffs.max do add("debuff " .. i, f.DebuffRow.buttons[i]) end
                for i = 1, GF:Profile(key).groupAuras.buffs.places do add("spell " .. i, f.Spots.buttons[i]) end
                for i, a in ipairs(parts) do
                    for j = i + 1, #parts do
                        local b = parts[j]
                        local over = math.min(a[4], b[4]) - math.max(a[2], b[2]) > 0.01 and math.min(a[5], b[5]) - math.max(a[3], b[3]) > 0.01
                        if over and not (a[1] == "role" and b[1] == "defensive") then bad[#bad + 1] = ("%s: %s on %s"):format(key, a[1], b[1]) end
                    end
                end
            end
            Geo.root, Geo.rootW, Geo.rootH = was[1], was[2], was[3]
            assert(#bad == 0, table.concat(bad, ", "))
        end)
    end)

    try("your spells: live party buttons follow a cast, a fight and the group", function()
        world(function(w) profile(function(p)
            local h = GF.headers.party
            local name = "PhoenixUI_GF_partyUnitButton9"
            local b = env.CreateFrame("Button", name, h)
            h.PhoenixInit(h, name)
            GF:SetButtonUnit(b, "party1")
            assert(b.Spots.native and #b.Spots.buttons == 4 and not b.HoTs:IsShown(), "no container, or the old corners are on as well")
            w.auras("party1", { 8936 })
            local spots = b.Spots.buttons
            assert(w.state(spots[2]).shown and not w.state(spots[1]).shown, "a heal did not show in its corner")
            -- indicators that track by filter follow the auras too
            p.indicators[1].kind = "hots"
            p.groupAuras.buffs.size, p.groupAuras.private.size = 21, 33
            local anchored
            env.C_UnitAuras.AddPrivateAuraAnchor = function(a) anchored = a.iconInfo.iconWidth; return 1 end
            GF:Refresh()
            assert(w.state(spots[2]).w == 21 and anchored == 33, "a changed size waits for a reload on the real frames")
            local filled = 0
            local fill = GF.FillAuras
            GF.FillAuras = function(...) filled = filled + 1; return fill(...) end
            GF.OnUnitEvent(b, "auras", "UNIT_AURA")
            GF.FillAuras = fill
            assert(filled == 1, "an indicator does not notice new auras")
            -- the group changes: the same unit, another player
            w.W.auras.party1 = {}
            w.guid.party1 = "somebody else"
            fire("GROUP_ROSTER_UPDATE"); w.W.Tick()
            assert(not w.state(spots[2]).shown, "the auras of the player who left are still shown")
            -- another specialization, other spells
            w.list = { item(102342, true) }
            fire("PLAYER_SPECIALIZATION_CHANGED", "player"); w.later()
            w.auras("party1", { 102342 })
            assert(w.state(spots[1]).shown and w.state(spots[1].Icon).texture == 7 and not w.state(spots[2]).shown, "the new spells did not come")
            GF:SetButtonUnit(b, nil)
        end) end)
    end)

    try("your spells: icons on a party button leave every click to the player under them", function()
        profile(function(p)
            p.auras.tooltips = true
            local clicks, pool = {}, {}
            GF:DrawSampleGroup(env.UIParent, "party", 5, pool)
            for _, c in ipairs(pool[4].groupContainers) do
                for _, btn in ipairs(c.buttons or {}) do rawset(btn, "SetMouseClickEnabled", function(_, on) clicks[btn] = on end) end
            end
            pool[4].partsDone = nil
            GF:LayoutParts(pool[4])
            assert(next(clicks), "no icon was looked at")
            for _, on in pairs(clicks) do assert(on == false, "an icon takes the click") end
        end)
    end)
end
