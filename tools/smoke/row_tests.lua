-- Tests of whole rows on the game's aura container (UI/Auras/Set.lua), of what is shown as missing, of indicators
-- that share a place (Picks.lua), and of what the nameplates make of all that (Phoenix_UI_NamePlates/Auras.lua).
return function(T)
    local env, ns, try, fire = T.env, T.ns, T.try, T.fire
    local UF, NP = ns.modules.UnitFrames, ns.modules.NamePlates
    local world, SPELLS, cooldown, seen, names = T.world, T.SPELLS, T.cooldown, T.seen, T.names
    local LOOK = NP:Style("enemy").auras
    local MINE, CC = "HARMFUL|PLAYER|!CROWD_CONTROL", "HARMFUL|CROWD_CONTROL"

    -- Crowd control (two at most), then yours.
    local function rowsOf(o, mine)
        local rows = { size = 20, spacing = 2, perRow = 6, gap = 2, up = true, left = false, point = "BOTTOM", on = "CENTER", x = 0, y = 21,
            { filter = CC, max = 2, sort = "name", style = "icon", size = 20 },
            { filter = MINE, max = 6, sort = "name", style = "icon", size = 20, glow = true, types = true } }
        for k, v in pairs(o or {}) do rows[k] = v end
        for k, v in pairs(mine or {}) do rows[2][k] = v end
        return rows
    end
    local function plate(w)
        local p = w.W.CreateFrame("Frame")
        local health = w.W.CreateFrame("StatusBar", nil, p)
        health:SetStatusBarTexture("bar")
        return ns.AuraSet.New(p, health, health), p, health
    end

    try("rows: crowd control first, then yours, always in the same order, in the middle", function()
        world(function(w)
            local curve, set, tokens = ns.Util.DispelCurve, plate(w), ns.Theme.tokens
            ns.Util.DispelCurve, tokens["dispel.Magic"] = function() return {} end, { 0, 0, 1, 1 } -- (a new theme, a new curve)
            set:Layout({}, LOOK, rowsOf())
            ns.Util.DispelCurve = curve
            set:SetUnit("target", "a")
            local rake, bash = { 155722, bad = true, mine = false }, { 5211, bad = true, control = true, mine = false }
            w.auras("target", { 164815, bad = true, type = "Magic" }, rake, { 164812, bad = true }, bash)
            assert(names(w, set) == "Mighty Bash, Moonfire, Sunfire", names(w, set))
            local at = seen(w, set)
            assert(at[1].x == 0 and at[2].x == 24 and at[3].x == 46, "they do not stand side by side, crowd control a little apart")
            local c = w.state(set.native)
            assert(c.w == 66 and c.h == 20 and #c.points == 1 and c.points[1][1] == "BOTTOM", "the row is not in the middle of what it holds")
            assert(w.state(at[3].b.Dispel).color[1] == "Magic" and w.state(at[3].b.Dispel).shown and not w.state(at[2].b.Dispel).shown,
                "the edge does not have the colour of the type")
            w.auras("target", { 164812, bad = true }, { 164815, bad = true })
            assert(names(w, set) == "Moonfire, Sunfire" and seen(w, set)[1].x == 0, "the order depends on what came first: " .. names(w, set))
        end)
    end)

    try("rows: what you never want to see stays out, others' in grey", function()
        world(function(w)
            local set = plate(w)
            set:Layout({}, LOOK, rowsOf(nil, { hide = { [164812] = true } }))
            set:SetUnit("target", "a")
            w.auras("target", { 164812, bad = true }, { 164815, bad = true })
            assert(names(w, set) == "Sunfire", names(w, set))
            local rows = rowsOf()
            rows[3] = { filter = "HARMFUL|!PLAYER", max = 6, sort = "name", style = "icon", size = 20, grey = true }
            set:Layout({}, LOOK, rows)
            w.auras("target", { 164812, bad = true }, { 155722, bad = true, mine = false })
            assert(names(w, set) == "Moonfire, Rake", "a spell taken off the list is still missing: " .. names(w, set))
            set:Layout({}, LOOK, rowsOf())
            w.W.Tick()
            assert(names(w, set) == "Moonfire", "a row that is gone still shows")
        end)
    end)

    try("rows: each glows from the moment a new cast loses nothing", function()
        world(function(w)
            local set = plate(w)
            set:Layout({}, LOOK, rowsOf())
            set:SetUnit("target", "a")
            w.auras("target", { 164812, bad = true, left = 15 }, { 164815, bad = true, left = 15, whole = 30 })
            local at = seen(w, set)
            local moon, sun = w.state(ns.Skin:BorderPieces(at[1].b.glow)[1]), w.state(ns.Skin:BorderPieces(at[2].b.glow)[1])
            assert(not moon.shown and not sun.shown, "they glow from the start")
            w.W.Tick(7)
            assert(not moon.shown and sun.shown, "the longer one can be cast again now, the other one not yet")
            w.W.Tick(4)
            assert(moon.shown, "no glow in the last third")
        end)
    end)

    -- A plate has a button for everything the game may hand out, but only those that can show are worth their parts.
    try("rows: every button that shows is dressed, and no more than needed", function()
        world(function(w)
            local set = plate(w)
            plate(w):Layout({}, LOOK, rowsOf()) -- (the very first row tells how many buttons the game makes at a time)
            set:Layout({}, LOOK, rowsOf())
            set:SetUnit("target", "a")
            local dressed = 0
            for _, line in ipairs(set.lines) do for _, b in ipairs(line) do if b.dressed then dressed = dressed + 1 end end end
            assert(dressed == 2 + 6, dressed .. " buttons were dressed for a row of 2 and one of 6")
            local all = { 164812, 164815, 155722, 1079, 770, 8921, 93402, 1822 }
            math.randomseed(7)
            for round = 1, 60 do
                local list = {}
                for _, id in ipairs(all) do if math.random() < 0.7 then list[#list + 1] = { id, bad = true } end end
                w.auras("target", unpack(list))
                local at = seen(w, set)
                assert(#at == math.min(6, #list), "round " .. round .. ": " .. #at .. " of " .. #list)
                for _, s in ipairs(at) do assert(s.b.dressed, "a bare button shows in round " .. round) end
            end
            set:Layout({}, LOOK, rowsOf(nil, { max = 8 }))
            w.auras("target", { 164812, bad = true }, { 164815, bad = true }, { 155722, bad = true }, { 1079, bad = true }, { 770, bad = true },
                { 8921, bad = true }, { 93402, bad = true }, { 1822, bad = true })
            local at = seen(w, set)
            assert(#at == 8 and at[7].y == 22, "more icons do not go on in a second line")
            for _, s in ipairs(at) do assert(s.b.dressed, "room for more icons, but nothing on them") end
        end)
    end)

    try("rows: in a fight another choice counts at once, another look when it is over", function()
        world(function(w)
            local set = plate(w)
            set:Layout({}, LOOK, rowsOf())
            set:SetUnit("target", "a")
            w.auras("target", { 164812, bad = true }, { 155722, bad = true, mine = false })
            w.W.secret, w.combat = true, true
            local rows = rowsOf({ size = 30 }, { filter = "HARMFUL|!CROWD_CONTROL", size = 30 })
            set:Layout({}, LOOK, rows)
            w.W.Tick()
            assert(names(w, set) == "Moonfire, Rake", "the new choice waits for the end of the fight")
            assert(w.state(seen(w, set)[1].b).w == 20, "a button was touched that is out of bounds")
            w.W.secret, w.combat = false, false
            fire("PLAYER_REGEN_ENABLED"); w.later()
            assert(w.state(seen(w, set)[1].b).w == 30, "the new look never came")
            -- a plate that appears in the middle of a fight has its icons at once
            w.W.secret, w.combat = true, true
            local late = plate(w)
            late:Layout({}, LOOK, rowsOf())
            late:SetUnit("target", "a")
            w.W.Tick()
            assert(names(w, late) == "Moonfire" and w.state(seen(w, late)[1].b).w == 20, "a plate born in a fight is bare")
        end)
    end)

    try("rows: a frame nobody is on yet has no container, in a fight either", function()
        world(function(w)
            local set = plate(w)
            set:Layout({}, LOOK, rowsOf())
            assert(not set.native, "made for nobody")
            w.W.secret, w.combat = true, true
            w.auras("target", { 164812, bad = true })
            set:SetUnit("target", "a")
            w.W.Tick()
            assert(names(w, set) == "Moonfire", "the first enemy of the evening has no icons")
            set:SetUnit(nil)
            set:Layout({}, LOOK, rowsOf({ size = 24 }))
            set:SetUnit("target", "b")
            w.W.Tick()
            assert(names(w, set) == "Moonfire", "nor has the second")
        end)
    end)

    try("rows: a sample stands exactly as the game lays it out", function()
        world(function(w)
            for _, o in ipairs({ {}, { perRow = 3 }, { perRow = 2, gap = 0, up = false }, { perRow = 4, gap = 7, left = true, point = "BOTTOMRIGHT" } }) do
                local real, sample = plate(w), nil
                local rows = rowsOf(o)
                real:Layout({}, LOOK, rows)
                real:SetUnit("target", "a")
                for cc = 0, 2 do
                    for mine = 0, 6 do
                        local list, all = {}, { 164812, 164815, 155722, 1079, 770, 8921 }
                        for i = 1, cc do list[#list + 1] = { i == 1 and 5211 or 339, bad = true, control = true } end
                        for i = 1, mine do list[#list + 1] = { all[i], bad = true } end
                        w.auras("target", unpack(list))
                        local places, wide, high = ns.AuraSet.Places(rows, { cc, mine })
                        local at = seen(w, real)
                        assert(#at == #places, "how many")
                        local sign, updown = rows.left and -1 or 1, rows.up and 1 or -1
                        local want = {}
                        for i, p in ipairs(places) do want[i] = { x = p[1] * sign, y = p[2] * updown } end
                        table.sort(want, function(a, b) if a.y ~= b.y then return a.y < b.y end return a.x < b.x end)
                        for i, p in ipairs(want) do
                            assert(at[i].x == p.x and at[i].y == p.y, ("%d and %d icons, number %d: %d %d, not %d %d"):format(cc, mine, i, p.x, p.y,
                                at[i].x, at[i].y))
                        end
                        local c = w.state(real.native)
                        assert(cc + mine == 0 or c.w == wide and c.h == high, "the room they take")
                    end
                end
                sample = plate(w)
                sample.owner.sample = true
                sample:Layout({}, LOOK, rows)
                sample:Samples({}, { { { icon = 15 } }, { { icon = 11, duration = 10, elapsed = 8, glow = true, dispel = "Magic" }, { icon = 12 } } })
                assert(#sample.tiles == 3 and w.state(sample.tiles[2].Icon).texture == 11 and not sample.native, "the sample")
                sample:Clear()
                for _, b in ipairs(sample.tiles) do assert(not w.state(b).shown, "a cleared sample still shows") end
            end
            -- another profile: the tables of the last one lose their default values, so nothing may look at them any more
            local set, none, rows, last = plate(w), {}, rowsOf(), ns.Util.DeepCopy(LOOK)
            set.owner.sample = true
            set:Layout(none, last, rows)
            set:Samples({}, { { { icon = 15 } } })
            for k in pairs(last) do last[k] = nil end
            set:Layout(none, LOOK, rows)
            set:Samples({}, { { { icon = 15 }, { icon = 12 } } })
            assert(w.state(set.tiles[2].Icon).texture == 12, "the look of the last profile")
        end)
    end)

    try("spots: grey as long as it is missing", function()
        world(function(w)
            local GREEN = { r = 0.1, g = 0.9, b = 0.2, a = 1 }
            local function spot(id, style, missing)
                return { ids = { [id] = true }, filter = "HARMFUL|PLAYER", icon = SPELLS[id][2], style = style, point = "LEFT", x = 1, y = 0, size = 12,
                    length = 30, color = GREEN, missing = missing }
            end
            local set = plate(w)
            set:Layout({ spot(164812, "icon", true), spot(164815, "icon", false), spot(1079, "fill", true), spot(770, "bar", true) }, LOOK)
            set:SetUnit("target", "a")
            local function shown() local out = {} for i = 1, 4 do out[i] = set.signs[i] and w.state(set.signs[i]).shown and 1 or 0 end return table.concat(out) end
            assert(shown() == "0000", "signs outside a fight")
            set:Missing(true)
            assert(shown() == "1001", "only icons, squares and bars that ask for it: " .. shown())
            local sign, b = w.state(set.signs[1]), w.state(set.buttons[1])
            assert(w.state(set.signs[1].Icon).texture == 11 and sign.level < b.level and sign.w == b.w and sign.points[1][4] == b.points[1][4],
                "the sign does not lie right under its button")
            set:Missing(false)
            assert(shown() == "0000", "the fight is over")
            -- on a sample there is no button to cover it
            local s = plate(w)
            s.owner.sample = true
            s:Layout({ spot(164812, "icon", true), spot(164815, "icon", true) }, LOOK)
            s:Missing(true)
            s:Samples({ { icon = 11 } })
            assert(not w.state(s.signs[1]).shown and w.state(s.signs[2]).shown, "the sample shows both, or neither")
        end)
    end)

    try("indicators never lie on each other", function()
        local function ind(o)
            local i = UF.NewIndicator({ point = "LEFT", x = -24, size = 20, spacing = 3, style = "icon" })
            for k, v in pairs(o or {}) do i[k] = v end
            return i
        end
        local out = {}
        local function add(o)
            local i = ind(o)
            local point, x, y = UF.IndicatorOffset(i, 1)
            UF.KeepApart(out, { point = point, x = x, y = y, size = i.size, length = i.length, style = i.style }, i)
            return out[#out]
        end
        assert(add().x == -23 and add().x == -46 and add({ size = 10 }).x == -59, "icons in the same place do not go on side by side")
        assert(add({ style = "fill" }).x == -23, "the colour of the bar needs no place")
        assert(add({ point = "RIGHT", x = 24 }).x == 23, "another side of the bar is another place")
        assert(add({ grow = "UP", y = 3 }).y == 23, "up, over the first one: " .. out[#out].y)
        assert(add({ style = "bar", point = "BOTTOM", x = 0, size = 3, length = 60 }).y == 1
            and add({ style = "bar", point = "BOTTOM", x = 0, size = 3, length = 90, grow = "UP" }).y == 7, "two lines on the lower edge")
    end)

    try("which spells stay on an enemy", function()
        world(function(w)
            assert(#ns.SpellAuras.Debuffs() == 0, "out of nothing")
            w.cooldowns = {
                Essential = { cooldown(8921, { links = { 164812 } }), cooldown(1822, { aura = false, links = { 155722 } }), cooldown(774),
                    cooldown(93402, { known = false, links = { 164815 } }), cooldown(5211), cooldown(1079, { self = true }) },
                TrackedBuff = { cooldown(1822), cooldown(770) },
            }
            fire("COOLDOWN_VIEWER_DATA_LOADED"); w.later()
            local list, out, more = ns.SpellAuras.Debuffs(), {}, {}
            for i, s in ipairs(list) do out[i] = s.name end
            for i, s in ipairs(list.more) do more[i] = s.name end
            -- (one list does not know that Rake stays, the other one not what it leaves)
            assert(table.concat(out, ", ") == "Moonfire, Rake", table.concat(out, ", "))
            assert(table.concat(more, ", ") == "Sunfire, Mighty Bash, Faerie Fire", "to pick from: " .. table.concat(more, ", "))
            assert(ns.SpellAuras.IDs(8921)[164812] and ns.SpellAuras.IDs(1822)[155722] and not ns.SpellAuras.IDs(8921)[155722], "the auras they leave")
            local fired = 0
            ns.Events:Listen("PUI_AURA_IDS", w, function() fired = fired + 1 end)
            fire("SPELLS_CHANGED"); w.later()
            assert(fired == 0, "nothing changed, and everybody is told to look again")
            w.cooldowns.Essential[4].isKnown = true
            fire("PLAYER_SPECIALIZATION_CHANGED", "player"); w.later()
            assert(fired == 1 and #ns.SpellAuras.Debuffs() == 3, "a new talent")
            ns.Events:OffAll(w)
        end)
    end)

    ---------------------------------------------------------------- the nameplates
    -- The settings of a kind, put back afterwards.
    local function style(kind, fn)
        local s = NP:Style(kind)
        local keep = ns.Util.DeepCopy(s)
        NP.ResetAuras()
        local ok, e = pcall(fn, s)
        for k in pairs(s) do s[k] = nil end
        for k, v in pairs(keep) do s[k] = v end
        NP.ResetAuras()
        assert(ok, e)
    end
    local DOTS = { Essential = { cooldown(8921, { links = { 164812 } }), cooldown(93402, { links = { 164815 } }), cooldown(1822, { links = { 155722 } }),
        cooldown(1079) } }

    try("nameplate auras: what a plate shows", function()
        world(function(w) style("enemy", function(s)
            w.cooldowns = DOTS
            fire("SPELLS_CHANGED"); w.later()
            local function what() NP.ResetAuras(); return NP:AurasOf("enemy") end
            local a = what()
            assert(#a.spots == 0 and #a.rows == 2 and a.rows[1].filter == NP.CC_FILTER and a.rows[2].filter:find("PLAYER") and #a.buffs == 1, "by default")
            assert(NP:AurasOf("enemy") == a, "it is made again for every plate")
            -- a spell with a place of its own leaves the row, one that colours the bar does not
            local i = s.indicators
            i[1].kind, i[1].spells = "spells", "Moonfire"
            assert(what().spots[1].style == "fill" and not what().rows[2].hide[164812], "the bar's colour took the icon away")
            i[1].style = "icon"
            a = what()
            assert(a.spots[1].ids[164812] and a.rows[2].hide[164812] and a.rows[2].hide[8921] and a.left == 23, "in two places at once")
            s.auras.hide = "1079, Sunfire"
            assert(what().rows[2].hide[1079] and what().rows[2].hide[164815], "the list of what never shows, with the auras they leave")
            -- crowd control with an indicator of its own
            i[2].kind, i[2].style = "cc", "square"
            a = what()
            assert(#a.rows == 1 and a.rows[1].filter:find("!CROWD_CONTROL", 1, true) and a.spots[2].filter == NP.CC_FILTER and not a.spots[2].ids,
                "crowd control twice, or nowhere")
            i[1].kind, i[2].kind = "off", "off"
            -- others' debuffs in grey are a row of their own
            s.auras.debuffs, s.auras.desat = "all", true
            a = what()
            assert(#a.rows == 3 and a.rows[3].grey and a.rows[3].filter:find("!PLAYER", 1, true) and not a.rows[3].glow, "others'")
            -- each spell in its own place: in the middle, line by line; crowd control goes over it
            s.auras.debuffs, s.auras.missing, s.auras.perRow, s.auras.hide = "spells", true, 3, ""
            a = what()
            local at = {}
            for n, p in ipairs(a.spots) do at[n] = ("%s %d %d"):format(p.spell.name, p.x, p.y - a.spots[1].y) end
            assert(table.concat(at, ", ") == "Moonfire -22 0, Sunfire 0 0, Rake 22 0, Rip 0 22", table.concat(at, ", "))
            assert(a.spots[1].missing and a.spots[1].glow and #a.rows == 1 and a.rows.y == a.spots[1].y + 44, "crowd control lies on them")
            s.auras.align = "RIGHT"
            a = what()
            assert(a.spots[2].x == -22 and a.spots[2].point == "BOTTOMRIGHT" and a.rows.left, "from the right end of the bar")
            s.auras.max = 2
            assert(#what().spots == 2, "the number of icons")
            -- a class the game lists nothing for
            w.cooldowns = {}
            fire("SPELLS_CHANGED"); w.later()
            assert(NP.DebuffMode(s.auras) == "mine" and #what().rows == 2, "no fallback")
            -- another profile: nothing of the last one stays, although nobody asked the plates to start over
            local size, other = NP:AurasOf("enemy").rows.size, ns.Util.DeepCopy(s)
            other.auras.size = size + 9
            NP.db.styles.enemy = other
            assert(NP:AurasOf("enemy").rows.size == size + 9, "the icons of the last profile")
            NP.db.styles.enemy = s
        end) end)
    end)

    -- from the bar outwards: indicators, the target's arrows, the marker, badges and buffs; above it name, icons, marker
    try("nameplate auras: nothing on a plate covers anything else", function()
        world(function(w) style("enemy", function(s)
            w.cooldowns = DOTS
            fire("SPELLS_CHANGED"); w.later()
            local Geo, UI, target = T.Geo, env.UIParent, NP.db.target
            local was, keep, bad = { Geo.root, Geo.rootW, Geo.rootH }, { target.effect, target.arrows }, {}
            Geo.root, Geo.rootW, Geo.rootH = UI, 1366, 768
            target.effect, target.arrows = "glow", true
            local root = env.CreateFrame("Frame", nil, UI)
            root:SetPoint("BOTTOMLEFT", UI, "BOTTOMLEFT", 600, 300)
            root:SetSize(1, 1)
            local p = NP:BuildPlate(root, { sample = true })
            p:SetPoint("CENTER", root, "CENTER")
            local sample = NP.Samples()[1]
            sample.quest, sample.cc = true, NP.Samples()[2].cc
            local i = s.indicators
            i[1].kind, i[1].spells, i[1].style, i[1].point, i[1].grow, i[1].size = "spells", "Moonfire, Rip", "icon", "LEFT", "LEFT", 14
            i[2].kind, i[2].style, i[2].point, i[2].size = "cc", "square", "RIGHT", 8
            i[1].x, i[2].x, i[2].grow = -18, 12, "RIGHT"
            local count = 0
            for _, marker in ipairs({ "LEFT", "RIGHT", "TOP" }) do
                for _, debuffs in ipairs({ "mine", "spells" }) do
                    for _, align in ipairs({ "LEFT", "CENTER", "RIGHT" }) do
                        s.icons.markerPos, s.auras.debuffs, s.auras.align, s.auras.perRow = marker, debuffs, align, 2
                        NP.ResetAuras()
                        NP:LayoutPlate(p, "enemy")
                        NP:DrawSample(p, sample)
                        local parts, main = {}, p.auras.enemy.main
                        local function add(name, o)
                            if not o:IsShown() then return end
                            local l, b, wide, high = Geo.Rect(o)
                            parts[#parts + 1] = { name, assert(l, name .. " has no place"), b, l + wide, b + high }
                        end
                        for _, k in ipairs({ "Health", "Name", "Marker", "Elite", "Quest", "ArrowL", "ArrowR", "Cast" }) do add(k, p[k]) end
                        for n, b in ipairs(main.buttons) do add("spot " .. n, b) end
                        for n, b in ipairs(main.tiles) do add("icon " .. n, b) end
                        for n, b in ipairs(p.auras.enemy.buffs.tiles) do add("buff " .. n, b) end
                        for n, a in ipairs(parts) do
                            for m = n + 1, #parts do
                                local b = parts[m]
                                if math.min(a[4], b[4]) - math.max(a[2], b[2]) > 0.01 and math.min(a[5], b[5]) - math.max(a[3], b[3]) > 0.01 then
                                    bad[#bad + 1] = ("%s/%s/%s: %s on %s"):format(marker, debuffs, align, a[1], b[1])
                                end
                            end
                        end
                        count = count + #parts
                    end
                end
            end
            Geo.root, Geo.rootW, Geo.rootH = was[1], was[2], was[3]
            target.effect, target.arrows = keep[1], keep[2]
            assert(count > 18 * 12, "only " .. count .. " parts were there to look at")
            assert(#bad == 0, table.concat(bad, ", "))
        end) end)
    end)

    try("nameplate auras: a live plate through a fight, a change of sides and the next mob", function()
        world(function(w) style("enemy", function(s) style("friendly", function(friend)
            w.cooldowns = DOTS
            fire("SPELLS_CHANGED"); w.later()
            s.auras.debuffs, s.auras.missing, friend.nameOnly, friend.auras.debuffs = "spells", true, false, "all"
            local base, hostile = env.CreateFrame("Frame"), true
            base.UnitFrame = env.CreateFrame("Frame")
            rawset(base, "IsForbidden", function() return false end)
            rawset(base.UnitFrame, "IsForbidden", function() return false end)
            local keep = {}
            for _, n in ipairs({ "C_NamePlate", "UnitNameplateShowsWidgetsOnly", "UnitCanAttack" }) do keep[n] = rawget(env, n) end
            rawset(env, "C_NamePlate", { GetNamePlateForUnit = function(u) if u == "nameplate7" then return base end end, GetNamePlates = function() return {} end })
            rawset(env, "UnitNameplateShowsWidgetsOnly", function() return false end)
            rawset(env, "UnitCanAttack", function() return hostile end)
            local ok, e = pcall(function()
                fire("NAME_PLATE_UNIT_ADDED", "nameplate7")
                local p = NP.byBase[base]
                local main = p.auras.enemy.main
                w.auras("nameplate7", { 164815, bad = true }, { 5211, bad = true, control = true, mine = false })
                assert(w.state(main.buttons[2]).shown and not w.state(main.buttons[1]).shown and names(w, main) == "Mighty Bash", "the mob's debuffs")
                assert(not main.signs[1]:IsShown(), "nobody fights yet")
                w.fighting.player = true
                fire("PLAYER_REGEN_DISABLED")
                assert(not main.signs[1]:IsShown(), "it only stands by")
                w.fighting.nameplate7 = true
                fire("UNIT_FLAGS", "nameplate7")
                assert(main.signs[1]:IsShown(), "Moonfire is missing, and nothing says so")
                w.fighting.player = false
                fire("PLAYER_REGEN_ENABLED")
                assert(not main.signs[1]:IsShown(), "the fight is over")
                -- it becomes a friend: the friendly plate has icons of its own
                hostile = false
                fire("UNIT_FACTION", "nameplate7"); w.W.Tick()
                assert(p.kind == "friendly" and not w.state(main.buttons[2]).shown and names(w, p.auras.friendly.main) == "Sunfire, Mighty Bash",
                    "a friend: " .. names(w, p.auras.friendly.main))
                hostile = true
                fire("UNIT_FACTION", "nameplate7"); w.W.Tick()
                assert(w.state(main.buttons[2]).shown and names(w, p.auras.friendly.main) == "", "and back")
                -- gone; the same name for another mob
                fire("NAME_PLATE_UNIT_REMOVED", "nameplate7"); w.W.Tick()
                assert(not main.native:IsEnabled() and p.unit == nil, "a plate nobody sees still listens")
                w.W.auras.nameplate7 = {}
                fire("NAME_PLATE_UNIT_ADDED", "nameplate7"); w.W.Tick()
                assert(main.native:IsEnabled() and not w.state(main.buttons[2]).shown, "the debuffs of the mob before")
                fire("NAME_PLATE_UNIT_REMOVED", "nameplate7")
            end)
            for n, v in pairs(keep) do rawset(env, n, v) end
            assert(ok, e)
        end) end) end)
    end)
end
