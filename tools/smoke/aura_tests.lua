-- Tests of buffs and debuffs on frames through a fight, in a game that answers no question about auras then (aura_world.lua): the
-- unit frames (Phoenix_UI_UnitFrames/Auras.lua), and the party and raid buttons (Phoenix_UI_GroupFrames/Auras.lua).
return function(T)
    local env, ns, try = T.env, T.ns, T.try
    local UF, GF = ns.modules.UnitFrames, ns.modules.GroupFrames
    local world, names, seen = T.world, T.names, T.seen

    local function settings(key, fn) -- the settings of a frame, given back afterwards
        local u = UF:Unit(key)
        local keep = ns.Util.DeepCopy(u)
        UF.ResetAuras()
        local ok, e = pcall(fn, u)
        for k in pairs(u) do u[k] = nil end
        for k, v in pairs(keep) do u[k] = v end
        UF.ResetAuras()
        assert(ok, e)
    end
    local function live(key, unit)
        local f = UF:Build(env.UIParent, key, {})
        UF.WatchUnit(f, unit)
        UF:UpdateAll(f)
        return f
    end
    local function again(f)
        UF.ResetAuras()
        UF:Layout(f)
        UF:UpdateAll(f)
    end
    local function lines(w, set) -- "Moonfire, Rake / Rejuvenation": what stands in each line of icons, from the frame outwards
        local out, y = {}, nil
        for _, s in ipairs(seen(w, set)) do
            if s.y ~= y then out[#out + 1], y = s.name, s.y else out[#out] = out[#out] .. ", " .. s.name end
        end
        return table.concat(out, " / ")
    end

    try("unit frame auras: your target through a fight", function()
        world(function(w) settings("target", function(u)
            local a = u.auras
            a.buffs, a.debuffs, a.buffFilter, a.debuffFilter, a.size, a.spacing, a.gap, a.perRow, a.max = "above", "above", "all", "all", 20, 2, 4, 4, 8
            a.growth, a.desat, a.glow, a.order, a.buffX, a.buffY, a.debuffX, a.debuffY = "RIGHT", true, true, "name", 0, 0, 0, 0
            local f = live("target", "target")
            assert(#f.auras == 1 and f.auras[1].rows.point == "BOTTOMLEFT" and f.auras[1].rows.y == 4, "one flow, from the upper left corner")
            local set = f.auras[1]
            w.auras("target", { 155722, bad = true, mine = false }, { 164815, bad = true, type = "Magic" }, { 774, mine = false }, { 164812, bad = true })
            assert(lines(w, set) == "Moonfire, Sunfire, Rake / Rejuvenation", "yours, others', then the buffs: " .. lines(w, set))
            local at = seen(w, set)
            assert(not w.state(at[1].b.Icon).grey and w.state(at[3].b.Icon).grey and not w.state(at[4].b.Icon).grey, "only others' debuffs are grey")
            w.fight(true)
            w.auras("target", { 1079, bad = true }, { 164812, bad = true, left = 15 }, { 8936, mine = false })
            assert(lines(w, set) == "Moonfire, Rip / Regrowth", "in a fight: " .. lines(w, set))
            w.W.Tick(12)
            assert(w.state(ns.Skin:BorderPieces(seen(w, set)[1].b.glow)[1]).shown, "nothing says that Moonfire can be cast again")
            -- another target, still in the fight
            w.W.auras.target = {}
            w.guid.target = "the next one"
            UF:UpdateAll(f)
            w.W.Tick()
            assert(lines(w, set) == "", "the last target's: " .. lines(w, set))
            w.auras("target", { 164815, bad = true })
            assert(lines(w, set) == "Sunfire", "the new target's: " .. lines(w, set))
            w.fight(false)
            -- a friend: every debuff, whoever it is from, and none in grey
            w.friend.target, w.guid.target = true, "a friend"
            UF:UpdateAll(f)
            w.auras("target", { 164812, bad = true, mine = false }, { 774 })
            assert(lines(w, set) == "Moonfire / Rejuvenation" and not w.state(seen(w, set)[1].b.Icon).grey, "on a friend: " .. lines(w, set))
        end) end)
    end)

    -- (24 Dec, Retail: one listener on the button, and no frame showed a buff or debuff)
    try("unit frame auras: no script of ours on a button of the game's, or on a part of one", function()
        world(function(w) settings("target", function(u)
            u.auras.buffs, u.auras.debuffs, u.auras.buffFilter, u.auras.max = "above", "above", "purge", 8
            w.friend.target = false
            local f = live("target", "target")
            w.auras("target", { 164815, bad = true, type = "Magic" }, { 774, mine = false })
            assert(#w.W.heard == 0, ("%s on a part of an aura button"):format((w.W.heard[1] or {})[2] or ""))
            assert(lines(w, f.auras[1]):find("Sunfire"), "nothing is shown: " .. lines(w, f.auras[1]))
        end) end)
    end)

    try("unit frame auras: where they stand", function()
        world(function(w) settings("target", function(u)
            local a = u.auras
            a.size, a.debuffSize, a.spacing, a.gap, a.perRow, a.max = 20, 0, 2, 4, 4, 8
            a.buffs, a.debuffs, a.growth, a.buffX, a.buffY, a.debuffX, a.debuffY = "left", "right", "RIGHT", 0, 0, 0, 0
            local function flows() UF.ResetAuras(); return UF:AurasOf("target") end
            local function at(r) return ("%s %s %d %d %s"):format(r.point, r.on, r.x, r.y, r.left and "left" or "right") end
            local two = flows()
            assert(#two == 2 and at(two[1]) == "TOPLEFT TOPRIGHT 4 0 right" and at(two[2]) == "TOPRIGHT TOPLEFT -4 0 left", "beside the frame")
            assert(UF:AurasOf("target") == two, "they are made again for every frame")
            a.buffs, a.debuffs, a.growth = "below", "above", "LEFT"
            two = flows()
            assert(at(two[1]) == "BOTTOMRIGHT TOPRIGHT 0 4 left" and at(two[2]) == "TOPRIGHT BOTTOMRIGHT 0 -4 left", "above and below, to the left")
            assert(two[1].up and not two[2].up, "lines go away from the frame")
            -- on one side: a flow each as soon as one is moved by hand, and room for the debuffs' lines between
            a.buffs, a.buffX, a.debuffSize = "above", 7, 30
            two = flows()
            assert(#two == 2 and at(two[2]) == "BOTTOMRIGHT TOPRIGHT 7 68 left", at(two[2]))
            a.buffX, a.debuffs = 0, "off"
            assert(#flows() == 1 and flows()[1].y == 4 and flows()[1][1].kind == "buffs", "no room for what is off")
            a.debuffs, a.debuffSize = "above", 0
            -- out of the way of what else hangs above and below the frame
            local f = live("target", "target")
            local top = f.auras[1]
            assert(top.x == 0 and top.y == 0, "nothing in the way")
            a.debuffs, a.buffs, u.cast.attach, u.cast.height, u.cast.gap = "below", "off", "below", 14, 3
            again(f)
            assert(f.auras[1].y == -17 - UF.Hanging(u), "they lie on the cast bar: " .. f.auras[1].y)
            -- what you never want to see, with the aura the spell leaves
            w.cooldowns = { Essential = { T.cooldown(8921, { links = { 164812 } }) } }
            T.fire("SPELLS_CHANGED"); w.later()
            a.hide, a.tooltips = "8921", true
            again(f)
            w.auras("target", { 164812, bad = true }, { 1079, bad = true })
            assert(names(w, f.auras[1]) == "Rip", names(w, f.auras[1]))
            assert(w.state(seen(w, f.auras[1])[1].b).mouse, "no tooltip on an icon")
            -- off: nothing is left
            a.debuffs = "off"
            again(f)
            w.auras("target", { 1079, bad = true })
            assert(names(w, f.auras[1]) == "", "switched off, and still there")
        end) end)
    end)

    try("unit frame auras: the target's target is looked at again and again", function()
        world(function(w) settings("targettarget", function(u)
            u.auras.debuffs = "below"
            local f = live("targettarget", "targettarget")
            w.W.Tick() -- (it has looked once, and found nothing)
            w.W.auras.targettarget = { { auraInstanceID = 900, spellId = 1079, name = "Rip", icon = 14, mine = true, duration = 0, expirationTime = 0 } }
            UF:UpdateAll(f) -- (the game says nothing about this unit: a timer calls this)
            w.W.Tick()
            assert(names(w, f.auras[1]) == "Rip", "its debuffs came too late")
        end) end)
    end)

    try("unit frame auras: an edge around an enemy's buff that can be purged", function()
        world(function(w) settings("target", function(u)
            local a = u.auras
            a.buffs, a.debuffs, a.buffFilter, a.dispel = "above", "off", "all", true
            local f = live("target", "target")
            local function edges()
                local out = {}
                for i, s in ipairs(seen(w, f.auras[1])) do
                    local edge = w.state(s.b.Dispel)
                    out[i] = s.name .. (edge.shown and " " .. tostring(edge.color[1]) or "")
                end
                return table.concat(out, ", ")
            end
            w.fight(true)
            w.auras("target", { 774, mine = false, type = "Magic", steal = true }, { 8936, mine = false, type = "Magic" }, { 1079, bad = true, type = "Magic" })
            assert(edges() == "Regrowth, Rejuvenation Magic", edges())
            a.dispel = false
            again(f)
            w.fight(false)
            w.auras("target", { 774, mine = false, type = "Magic", steal = true })
            assert(edges() == "Rejuvenation", "switched off: " .. edges())
            a.dispel, a.buffFilter = true, "purge"
            assert(UF:AurasOf("target") and (UF.ResetAuras() or UF:AurasOf("target"))[1][1].filter == "HELPFUL|RAID_PLAYER_DISPELLABLE", "only those")
        end) end)
    end)

    try("auras: twenty enemies at once are not made in one picture", function()
        world(function(w)
            local clock, made, frame, builder = 0, 0, nil, nil
            for f, on in pairs(T.scripts) do
                if on.OnUpdate and debug.getinfo(on.OnUpdate, "S").source:find("UI/Auras/Set.lua", 1, true) then frame, builder = f, on.OnUpdate end
            end
            builder(frame) -- (the picture after whatever came before)
            local was = { rawget(env, "GetTimePreciseSec"), rawget(env, "CreateFrame") }
            rawset(env, "GetTimePreciseSec", function() return clock end)
            rawset(env, "CreateFrame", function(kind, ...)
                if kind == "AuraContainer" then made, clock = made + 1, clock + 0.003 end
                return was[2](kind, ...)
            end)
            local ok, e = pcall(function()
                local a = UF.db.units.target.auras
                local rows = { size = 20, spacing = 2, perRow = 4, gap = 4, point = "BOTTOMLEFT", on = "TOPLEFT", x = 0, y = 4,
                    { filter = "HARMFUL", max = 4, size = 20, style = "icon" } }
                local sets = {}
                for i = 1, 6 do
                    local f = env.CreateFrame("Frame")
                    sets[i] = ns.AuraSet.New(f, f, f)
                    sets[i]:Layout({}, a, rows)
                    sets[i]:SetUnit("nameplate" .. i, "guid" .. i)
                end
                assert(made == 2, "made at once: " .. made)
                sets[4]:SetUnit(nil) -- (gone again before its turn)
                sets[3]:SetUnit("nameplate3", "somebody else")
                assert(frame:IsShown(), "nobody makes the others")
                builder(frame); assert(made == 4, "one picture later: " .. made)
                builder(frame); assert(made == 5, "two pictures later: " .. made)
                builder(frame); assert(made == 5 and not frame:IsShown(), "it never rests")
                sets[4]:SetUnit("nameplate4", "guid4")
                assert(made == 6, "one that comes alone waits")
                w.auras("nameplate5", { 1079, bad = true })
                assert(names(w, sets[5]) == "Rip", "the one that waited: " .. names(w, sets[5]))
            end)
            rawset(env, "GetTimePreciseSec", was[1]); rawset(env, "CreateFrame", was[2])
            assert(ok, e)
        end)
    end)

    try("auras: the rows of one frame are not made in one picture either", function()
        world(function(w)
            local clock, frame, builder = 0, nil, nil
            for f, on in pairs(T.scripts) do
                if on.OnUpdate and debug.getinfo(on.OnUpdate, "S").source:find("UI/Auras/Set.lua", 1, true) then frame, builder = f, on.OnUpdate end
            end
            builder(frame)
            local was = rawget(env, "GetTimePreciseSec")
            rawset(env, "GetTimePreciseSec", function() clock = clock + 0.0021; return clock end)
            local ok, e = pcall(function()
                local rows = { size = 20, spacing = 2, perRow = 4, gap = 4, point = "BOTTOMLEFT", on = "TOPLEFT", x = 0, y = 4 }
                for i, filter in ipairs({ "HARMFUL|PLAYER", "HARMFUL", "HELPFUL", "HELPFUL|PLAYER" }) do
                    rows[i] = { filter = filter, max = 4, size = 20, style = "icon" }
                end
                local f = env.CreateFrame("Frame")
                local set, sets = ns.AuraSet.New(f, f, f), ns.AuraSet.built.sets
                set:Layout({}, UF.db.units.target.auras, rows)
                set:SetUnit("target", "guid")
                assert(#set.lines >= 1 and #set.lines < 4, #set.lines .. " rows in the first picture")
                local pictures = 0
                while #set.lines < 4 and pictures < 9 do
                    local n = #set.lines
                    builder(frame); pictures = pictures + 1
                    assert(#set.lines > n, "a picture went by without a row")
                end
                assert(#set.lines == 4 and pictures > 0, "the rows that waited are missing")
                assert(ns.AuraSet.built.sets == sets + 1, "one frame counts more than once")
                builder(frame); builder(frame)
                assert(not frame:IsShown(), "it never rests")
                w.auras("target", { 1079, bad = true })
                assert(names(w, set):find("Rip", 1, true), "the rows show nothing: " .. names(w, set))
                -- the unit goes while rows wait, and comes back
                local g = env.CreateFrame("Frame")
                local other = ns.AuraSet.New(g, g, g)
                other:Layout({}, UF.db.units.target.auras, rows)
                other:SetUnit("target", "guid"); other:SetUnit(nil)
                for _ = 1, 3 do builder(frame) end
                local n = #other.lines
                assert(n < 4, "rows are made for nobody")
                other:SetUnit("target", "guid")
                for _ = 1, 4 do builder(frame) end
                assert(#other.lines == 4, "the rest never came: " .. #other.lines)
            end)
            rawset(env, "GetTimePreciseSec", was)
            assert(ok, e)
        end)
    end)

    try("unit frame auras: samples, and back to the real unit", function()
        world(function(w) settings("target", function(u)
            local a = u.auras
            a.buffs, a.debuffs, a.debuffFilter, a.desat = "above", "above", "all", true
            local f = live("target", "target")
            w.auras("target", { 164812, bad = true })
            local set = f.auras[1]
            f.sample = UF.SampleData("target")
            f.layoutDone = nil
            UF:UpdateAll(f)
            local kinds = {}
            for _, b in ipairs(set.tiles) do if b:IsShown() then kinds[#kinds + 1] = b.row.kind .. (b.row.grey and " grey" or "") end end
            assert(table.concat(kinds, ", ") == "mine, mine, others grey, buffs, buffs", table.concat(kinds, ", "))
            w.W.Tick()
            assert(names(w, set) == "", "the game's icons lie under the samples")
            f.sample = nil
            UF:UpdateAll(f)
            w.W.Tick()
            for _, b in ipairs(set.tiles) do assert(not b:IsShown(), "a sample stayed") end
            assert(names(w, set) == "Moonfire", "the real ones did not come back: " .. names(w, set))
        end) end)
    end)

    try("unit frame auras: a sample shows icons on a frame that usually has none", function()
        world(function() settings("player", function(u)
            u.auras.buffs, u.auras.debuffs = "above", "off"
            local f = live("player", "player")
            f.sample = UF.SampleData("player")
            f.layoutDone = nil
            UF:UpdateAll(f)
            assert(f.auras[1].tiles[1] and f.auras[1].tiles[1]:IsShown(), "switched on, and nothing to see of it")
        end) end)
    end)

    try("unit frame auras: another profile, another look at once", function()
        world(function() settings("target", function(u)
            u.auras.buffs, u.auras.debuffs = "off", "above"
            local f = live("target", "target")
            local units, other = UF.db.units, ns.Util.DeepCopy(UF.db.units)
            other.target.auras.debuffs = "below"
            UF.db.units = other
            local ok, e = pcall(function()
                UF:Layout(f)
                assert(f.auras[1].rows.where == "below", "still " .. tostring(f.auras[1].rows.where) .. ", as in the last profile")
            end)
            UF.db.units = units
            assert(ok, e)
        end) end)
    end)

    try("arena class icon: what matters most lies on top", function()
        world(function(w) settings("arena", function(u)
            u.classIcon, u.classIconAuras, u.auraGlow, u.auras.debuffs = true, true, true, "off"
            local f = live("arena", "arena1")
            local set = f.ClassIcon.auras
            local function top()
                local best, level
                for i, s in ipairs(set.spots) do
                    local b = w.state(set.theirs[i])
                    if b.shown and (not level or b.level > level) then best, level = s, b.level end
                end
                return best and best.kind
            end
            w.fight(true)
            local IMPORTANT, WALL = { IMPORTANT = true }, { IMPORTANT = true, BIG_DEFENSIVE = true }
            w.auras("arena1", { 774, mine = false, flags = IMPORTANT })
            assert(top() == "important", tostring(top()))
            w.auras("arena1", { 774, mine = false, flags = IMPORTANT }, { 102342, mine = false, flags = WALL })
            assert(top() == "defensive", tostring(top()))
            w.auras("arena1", { 102342, mine = false, flags = WALL }, { 5211, bad = true, control = true })
            assert(top() == "cc", tostring(top()))
            local r, g, b = ns.Skin:SpecColor(UF.db.colors.cc, UF.COLOR_TOKENS.cc)
            local line = w.state(ns.Skin:BorderPieces(set.theirs[3])[1]).color
            assert(math.abs(line[1] - r) + math.abs(line[2] - g) + math.abs(line[3] - b) < 0.01, "its edge does not say what it is")
            w.auras("arena1")
            assert(top() == nil, "the class is still covered")
        end) end)
    end)

    ---------------------------------------------------------------- party and raid buttons
    local function party(fn) -- the party settings, given back afterwards
        local p = GF:Profile("party")
        local keep = ns.Util.DeepCopy(p)
        GF.ResetAuras()
        local ok, e = pcall(fn, p)
        for k in pairs(p) do p[k] = nil end
        for k, v in pairs(keep) do p[k] = v end
        GF.ResetAuras()
        assert(ok, e)
    end
    local buttons = 20
    local function member(unit)
        buttons = buttons + 1
        local h, name = GF.headers.party, "PhoenixUI_GF_partyUnitButton" .. buttons
        local b = env.CreateFrame("Button", name, h)
        h.PhoenixInit(h, name)
        GF:SetButtonUnit(b, unit)
        return b
    end
    local function part(w, b, name, style) -- the shown buttons of a part, the topmost last
        local out = {}
        for i, s in ipairs(b.Spots.spots) do
            if s.part == name and (not style or s.style == style) and w.state(b.Spots.theirs[i]).shown then out[#out + 1] = b.Spots.theirs[i] end
        end
        return out
    end
    local DISPEL = { RAID_PLAYER_DISPELLABLE = true, RAID = true }

    try("raid frame auras: saved \"Corners\" become each spell in its own place", function()
        local function saved(party, raid) return { modules = { GroupFrames = { profiles = {
            party = { groupAuras = { buffs = { mode = party, size = 17 } } }, raid = { groupAuras = { buffs = { mode = raid } } } } } } } end
        local p = saved("corners", "row")
        ns.Migrations:UpgradeProfile(p, 11)
        local g = p.modules.GroupFrames.profiles
        assert(g.party.groupAuras.buffs.mode == "spells" and g.party.groupAuras.buffs.size == 17, "party: " .. tostring(g.party.groupAuras.buffs.mode))
        assert(g.raid.groupAuras.buffs.mode == "row", "a choice that is still there was changed")
        assert(g.large == nil, "a layout nobody saved was made up")
        ns.Migrations:UpgradeProfile({ modules = { GroupFrames = "broken" } }, 11)
    end)

    try("raid frame auras: debuffs, what you can remove and big defensives, through a fight", function()
        world(function(w) party(function(p)
            p.groupAuras.debuffs.mode, p.groupAuras.debuffs.filter, p.groupAuras.debuffs.max, p.groupAuras.debuffs.size = "row", "all", 2, 18
            p.dispel.mode, p.dispel.size = "border", 3
            local b = member("party1")
            local set = b.Spots
            w.fight(true)
            w.auras("party1", { 164812, bad = true, mine = false, type = "Magic", flags = DISPEL }, { 1079, bad = true, mine = false }, { 770, bad = true, mine = false })
            assert(#seen(w, set) == 2 and seen(w, set)[2].x == 19, "two debuffs side by side: " .. names(w, set))
            local edge = part(w, b, "dispel")[1]
            local line = edge and w.state(ns.Skin:BorderPieces(edge)[1])
            assert(line and line.shown and line.color[1] == "Magic", "nothing says that you can remove it")
            w.auras("party1", { 1079, bad = true, mine = false })
            assert(names(w, set) == "Rip" and #part(w, b, "dispel") == 0, "the edge stayed when it was gone")
            -- the bigger one on top, and both over the role icon in that corner
            w.auras("party1", { 774, mine = false, flags = { EXTERNAL_DEFENSIVE = true } }, { 102342, mine = false, flags = { BIG_DEFENSIVE = true } })
            local walls = part(w, b, "defensive")
            assert(#walls == 2 and w.state(walls[2]).level > w.state(walls[1]).level and w.state(walls[1]).level > b.TextLayer:GetFrameLevel()
                and w.state(walls[2].Icon).texture == 7, "a big defensive does not lie on top")
            w.fight(false)
            -- the whole bar in the colour of the type
            p.dispel.mode, p.dispel.alpha = "overlay", 0.3
            GF:Refresh()
            w.auras("party1", { 164812, bad = true, mine = false, type = "Curse", flags = DISPEL })
            local wash = part(w, b, "dispel", "wash")[1]
            assert(wash and w.state(wash).alpha == 0.3 and w.state(wash.cover).color[1] == "Curse", "the bar has no colour")
            p.dispel.mine = true
            assert(GF.DispelFilter(true) == "HARMFUL|RAID", "only what you can remove yourself")
            GF:SetButtonUnit(b, nil)
        end) end)
    end)

    try("raid frame auras: indicators for a kind of aura, one or several in a line", function()
        world(function(w) party(function(p)
            local one, line = p.indicators[1], p.indicators[2]
            one.kind, one.style, one.point, one.size, one.color = "cc", "square", "CENTER", 12, { r = 1, g = 0, b = 0, a = 1 }
            line.kind, line.style, line.point, line.size, line.max, line.grow, line.spacing = "raidbuffs", "icon", "TOPLEFT", 10, 3, "RIGHT", 2
            local b = member("party2")
            w.fight(true)
            local RAID = { RAID = true }
            w.auras("party2", { 5211, bad = true, control = true, mine = false }, { 774, mine = false, flags = RAID }, { 8936, mine = false, flags = RAID })
            local square
            for i, s in ipairs(b.Spots.spots) do if s.slot == 1 then square = b.Spots.theirs[i] end end
            assert(w.state(square).shown and w.state(square).w == 12 and w.state(square.Icon).texture ~= 15, "a square, not a picture")
            assert(#b.flows == 1 and names(w, b.flows[1]) == "Rejuvenation, Regrowth" and seen(w, b.flows[1])[2].x == 12, names(w, b.flows[1]))
            w.auras("party2")
            assert(not w.state(square).shown and names(w, b.flows[1]) == "", "they stayed")
            w.fight(false)
            line.kind = "off"
            GF:Refresh()
            w.auras("party2", { 774, mine = false, flags = RAID })
            assert(names(w, b.flows[1]) == "", "switched off, and still there")
            GF:SetButtonUnit(b, nil)
        end) end)
    end)

    try("raid frame auras: a row of your buffs where the game lists no spells of yours", function()
        world(function(w) party(function(p)
            w.list = {}
            T.fire("SPELLS_CHANGED"); w.later()
            p.groupAuras.buffs.filter, p.groupAuras.buffs.max, p.groupAuras.buffs.size = "mine", 3, 14
            local b = member("party3")
            w.fight(true)
            w.auras("party3", { 774, flags = { RAID_IN_COMBAT = true } }, { 1126, mine = false }, { 8936, flags = { RAID_IN_COMBAT = true } })
            local at = seen(w, b.flows[1])
            assert(names(w, b.flows[1]) == "Regrowth, Rejuvenation" and at[2].x == 0 and at[1].x == -15, "from the right: " .. names(w, b.flows[1]))
            GF:SetButtonUnit(b, nil)
        end) end)
    end)

    ---------------------------------------------------------------- the Cooldown Manager: a bar or a glow for an aura on you
    -- A set that outlives this world begins again: its container belongs to one world only.
    local function forget(set)
        for _, k in ipairs({ "lines", "theirs", "ours", "tiles", "want", "worn", "spots", "rows" }) do set[k] = {} end
        set.native, set.unit, set.buttons = nil, nil, set.theirs
        return set
    end

    try("aura bars: in your order, running, through a fight", function()
        world(function(w)
            local TR = ns.modules.Tracker
            local p = TR.db.auraBars
            local keep = ns.Util.DeepCopy(p)
            local ok, e = pcall(function()
                p.enabled, p.list, p.width, p.height, p.spacing, p.grow = true, "Rip, 774, 8936", 180, 20, 3, "DOWN"
                TR:RefreshAuraBars()
                local set = forget(TR.AuraBarSet()) -- (made in the plain test game)
                TR:RefreshAuraBars()
                w.fight(true)
                w.auras("player", { 8936 }, { 774, left = 6, whole = 12 }, { 1126 })
                local shown = {}
                for r, line in ipairs(set.lines) do
                    for _, b in ipairs(line) do if w.state(b).shown then shown[#shown + 1] = { b = b, row = set.rows[r] } end end
                end
                assert(#shown == 2, #shown .. " bars for two of your three auras")
                local a, b = shown[1].b, shown[2].b
                assert(shown[1].row.ids[774] and shown[2].row.ids[8936], "not in your order")
                assert(w.state(a).points[1][5] == 0 and w.state(b).points[1][5] == -23, "the second one hangs 20 and 3 below")
                assert(w.state(a.Icon).texture == 1 and w.state(a.name).text == "Rejuvenation", "whose bar is it? " .. tostring(w.state(a.name).text))
                assert(w.state(a.time).writer == ns.AuraTime.Formatter("short", 5), "the time is not written like everywhere else")
                assert(w.state(a.timer).duration.whole == 12 and w.state(a.timer).direction == env.Enum.StatusBarTimerDirection.RemainingTime, "the bar stands still")
                w.auras("player", { 8936 })
                assert(not w.state(a).shown and w.state(b).points[1][5] == 0, "the gap stays")
                w.fight(false)
                p.enabled = false
                TR:RefreshAuraBars()
                w.auras("player", { 774 })
                for _, line in ipairs(set.lines) do for _, x in ipairs(line) do assert(not w.state(x).shown, "switched off, and still there") end end
            end)
            for k in pairs(p) do p[k] = nil end
            for k, v in pairs(keep) do p[k] = v end
            forget(TR.AuraBarSet())
            assert(ok, e)
        end)
    end)

    try("aura glows: the icon of a cooldown lights up while an aura is on you, in a fight too", function()
        world(function(w)
            local TR = ns.modules.Tracker
            local keep = TR.db.auraGlows
            TR.db.auraGlows = "8936=774, 8936=1126"
            TR:ResetAuraGlows()
            local holder, now = env.CreateFrame("Frame", nil, env.UIParent), 33763
            local icon = { GetBaseSpellID = function() return 8936 end, GetSpellID = function() return now end }
            local set = TR:LightIcon(icon, "essential", holder)
            local function lit() return w.state(set.theirs[1]).shown end
            w.fight(true)
            w.auras("player", { 48438 })
            assert(not lit(), "lit by any buff")
            for _, id in ipairs({ 774, 1126 }) do
                w.auras("player", { id })
                assert(lit(), "either of the two should do")
            end
            assert(TR:LightIcon(icon, "essential", holder) == set and #set.spots == 1, "made again")
            w.auras("player")
            assert(not lit(), "the light stays on")
            -- another spell takes the icon
            icon.GetBaseSpellID = function() return 1079 end
            TR:LightIcon(icon, "essential", holder)
            w.auras("player", { 774 })
            assert(not lit(), "a light for another spell")
            TR.db.auraGlows = keep
            TR:ResetAuraGlows()
            assert(TR:LightIcon({ GetBaseSpellID = function() return 8936 end }, "essential", holder) == nil, "a set for nothing")
        end)
    end)

    if ns:Supports("specBars") then try("spec bar: time and stacks of the aura your specialization lives by, through a fight", function()
        world(function(w)
            local saved, spec = rawget(env, "C_SpecializationInfo"), 104
            rawset(env, "C_SpecializationInfo", { GetSpecialization = function() return 1 end, GetSpecializationInfo = function() return spec end })
            local ok, e = pcall(function()
                local function spells(id, name) T.SPELLS[id] = { name, 30 } end
                spells(192081, "Ironfur"); spells(203981, "Soul Fragments") -- spellIDs(retail): Ironfur, Soul Fragments
                local f = UF:BuildResources(env.UIParent, {})
                UF:UpdateResources(f)
                local row = f.rows.spec
                assert(row:IsShown() and row.aura, "no row for it")
                w.fight(true)
                w.auras("player", { 192081, count = 3, left = 5, whole = 7 })
                local b = row.aura.theirs[1]
                assert(w.state(b).shown and w.state(b.fill).duration.whole == 7 and w.state(b.text).text == 3, "Ironfur: " .. tostring(w.state(b.text).text))
                w.auras("player")
                assert(not w.state(b).shown, "it is over")
                w.fight(false)
                spec = 581
                UF:UpdateResources(f)
                w.fight(true)
                w.auras("player", { 203981, count = 4 })
                b = row.aura.theirs[1]
                assert(w.state(b).shown and w.state(b.fill).value == 4 and w.state(b.fill).max == 6, "Soul Fragments: a stack is a part of the bar")
            end)
            rawset(env, "C_SpecializationInfo", saved)
            assert(ok, e)
        end)
    end) end

    ---------------------------------------------------------------- who still asks: only while the game answers
    try("reminders: between two pulls of a dungeon run nothing is called missing", function()
        world(function(w)
            local TR = ns.modules.Tracker
            local r = TR.db.reminders
            local keep = r.custom
            r.custom = "774"
            local function missing() return #TR:CustomMissing(r) end
            assert(missing() == 1, "a buff you do not have")
            env.C_UnitAuras.GetPlayerAuraBySpellID = function(id) return not w.W.secret and id == 774 and { spellId = id } or nil end
            assert(missing() == 0, "a buff you have")
            w.W.secret = true -- (no fight, and still no answers)
            assert(missing() == 0, "it asks for a buff you have: the game does not tell")
            r.custom = keep
            assert(#ns.Opt.PlayerBuffs() == 0, "the list of your buffs")
        end)
    end)

    try("paladin blessings: the longest of yours on everybody, through a fight", function()
        world(function(w)
            local A = ns.modules.Automation
            local names = { "GetNumGroupMembers", "IsInRaid", "UnitClass", "UnitName" }
            local saved = {}
            for _, n in ipairs(names) do saved[n] = rawget(env, n) end
            rawset(env, "GetNumGroupMembers", function() return 3 end)
            rawset(env, "IsInRaid", function() return false end)
            rawset(env, "UnitClass", function() return "Paladin", "PALADIN" end)
            rawset(env, "UnitName", function(u) return u end)
            local was = A.db.blessings
            local ok, e = pcall(function()
                A.db.blessings = true
                A:UpdateBlessings()
                local rows = A.BlessingRows()
                for _, r in ipairs(rows) do forget(r.aura) end
                A:UpdateBlessings()
                assert(#rows == 3 and rows[2].name:GetText() == "party1", "a row for everybody")
                w.fight(true)
                -- 774 for a short one, 1126 for a long one, 48438 for an aura that never ends
                w.auras("party1", { 774, left = 10, whole = 12 }, { 48438, left = 0, whole = 0 }, { 1126, left = 800, whole = 900 })
                w.auras("party2", { 48438, left = 0, whole = 0 }, { 774, mine = false })
                local one, two = rows[2].aura.theirs[1], rows[3].aura.theirs[1]
                assert(w.state(one).shown and w.state(one.pic).texture == 6 and w.state(one.name).text == "Mark of the Wild", "not the longest")
                assert(w.state(one).level > rows[2]:GetFrameLevel(), "it does not cover the word below")
                assert(not w.state(two).shown, "an aura that never ends, or somebody else's, is no blessing")
            end)
            A.db.blessings = was
            A:UpdateBlessings()
            for _, r in ipairs(A.BlessingRows() or {}) do forget(r.aura) end
            for _, n in ipairs(names) do rawset(env, n, saved[n]) end
            assert(ok, e)
        end)
    end)
end
