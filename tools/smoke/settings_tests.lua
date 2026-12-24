-- Tests of settings that did not do what they say: a picked colour that is taken away again, or painted over by the game, and
-- rows without a say in the look that is picked. (Whether the samples follow is tools/follow.py's to find out.)
return function(T)
    local env, ns, try = T.env, T.ns, T.try

    local function text(...) -- a text that remembers its colour
        local color = { ... }
        return setmetatable({ GetTextColor = function() return unpack(color) end, SetTextColor = function(_, ...) color = { ... } end,
            SetVertexColor = function(_, ...) color = { ... } end, color = function() return color[1] end },
            { __index = function() return function() end end })
    end

    try("a text gets its own colour back when a picked one goes", function()
        local fs, spec = text(0.8, 0.8, 0.8), { size = 12, color = false }
        ns.Skin:TextSpec(fs, spec, "number")
        assert(fs.color() == 0.8, "nobody picked a colour")
        spec.color = { r = 0.1, g = 0.9, b = 0.3, a = 1 }
        ns.Skin:TextSpec(fs, spec, "number")
        ns.Skin:TextSpec(fs, spec, "number")
        assert(fs.color() == 0.1, "the picked colour")
        spec.color = false
        ns.Skin:TextSpec(fs, spec, "number")
        assert(fs.color() == 0.8, "the picked colour stayed: " .. tostring(fs.color()))
        fs:SetTextColor(0.5, 0.5, 0.5)
        ns.Skin:TextSpec(fs, spec, "number")
        assert(fs.color() == 0.5, "its owner's next colour was written over")
    end)

    try("a glow is measured again at another scale", function()
        local frame, scale = env.CreateFrame("Frame", nil, env.UIParent), 1
        local made, keep = {}, frame.CreateTexture
        rawset(frame, "GetEffectiveScale", function() return scale end)
        rawset(frame, "CreateTexture", function(...) local t = keep(...); made[#made + 1] = t; return t end)
        frame:SetSize(120, 50)
        ns.Skin:SetRound(frame, 4)
        ns.Skin:Glow(frame, 10, "Tight", 1, 0, 0, 1)
        local before = made[1]:GetWidth()
        scale = 0.13 -- (the corner is one pixel now, and rounder by that)
        T.fire("UI_SCALE_CHANGED")
        local after = made[1]:GetWidth()
        assert(#made == 8 and after ~= before, "the glow kept the corner of the old scale")
        ns.Skin:Glow(frame, 10, "Tight", 1, 0, 0, 1)
        assert(math.abs(made[1]:GetWidth() - after) < 0.01, "a glow drawn at the new scale looks different")
    end)

    try("a frame with a new scale repaints itself, not the whole addon", function()
        local after, inside, outside = env.C_Timer.After, 0, 0
        local root = env.CreateFrame("Frame", nil, env.UIParent)
        local within, other = env.CreateFrame("Frame", nil, root), env.CreateFrame("Frame", nil, env.UIParent)
        ns.Skin:Register(within, function() inside = inside + 1 end)
        ns.Skin:Register(other, function() outside = outside + 1 end)
        local waiting = {}
        for i = 1, 9 do -- (a timer that never ran is still waited for: nothing runs them here)
            if debug.getupvalue(ns.Skin.Reapply, i) == "waiting" then debug.setupvalue(ns.Skin.Reapply, i, nil) end
        end
        env.C_Timer.After = function(_, fn) waiting[#waiting + 1] = fn end
        ns.Skin:Reapply(root); ns.Skin:Reapply(within)
        assert(#waiting == 1, "asked twice in a frame")
        waiting[1]()
        assert(inside >= 2 and outside == 1, ("painted %d and %d times"):format(inside, outside))
        waiting = {}
        ns.Skin:Reapply()
        waiting[1]()
        env.C_Timer.After = after
        assert(outside == 2, "without a frame it is everything")
    end)

    try("action bars: a key keeps the colour you picked", function()
        local AB = ns.modules.ActionBars
        local db, keep = AB.db, { AB.db.hotkey.color, AB.db.feedback.target }
        local b = AB:Buttons()[1]
        local was = rawget(b, "HotKey")
        rawset(b, "HotKey", text(0, 0, 0))
        local ok, e = pcall(function()
            local function looked(checks, inRange) -- the game paints the key each time it looks at the range
                b.HotKey:SetVertexColor(checks and not inRange and 1 or 0.6, 0, 0)
                AB.OnRange(b, checks, inRange)
                return b.HotKey.color()
            end
            db.hotkey.color, db.feedback.target = { r = 0.1, g = 0.9, b = 0.3, a = 1 }, "icon"
            assert(looked(true, true) == 0.1 and looked(true, true) == 0.1, "in range")
            assert(looked(true, false) == 0.1 and looked(true, false) == 0.1, "out of range: only the icon is to change")
            db.feedback.target = "both"
            assert(looked(true, true) == 0.1, "in range again")
            local red = AB:FeedbackColor("range")
            assert(looked(true, false) == red and looked(true, false) == red, "out of range: the key too")
            assert(looked(true, true) == 0.1, "and back")
        end)
        rawset(b, "HotKey", was)
        db.hotkey.color, db.feedback.target = keep[1], keep[2]
        assert(ok, e)
    end)

    try("cast bars: whom a spell is cast at, in the colour you picked", function()
        local CB = ns.modules.CastBars
        local f = CB:BuildBar(env.UIParent, "target", { preview = true })
        f.Target = text(0, 0, 0)
        local b, s = CB:Bar("target"), { name = "Fireball", total = 2, elapsed = 1, target = "Somebody" }
        local _, class = env.UnitClass("player")
        local keep, show, colors = b.target.color, b.target.show, ns.Theme.settings.classColors
        b.target.show, b.target.color = true, { r = 0.1, g = 0.9, b = 0.3, a = 1 }
        ns.Theme.settings.classColors = { [class] = { r = 0.25, g = 0.5, b = 0.75 } }
        local ok, e = pcall(function()
            CB:StartSample(f, s)
            assert(f.Target.color() == 0.1, "another colour: " .. tostring(f.Target.color()))
            b.target.color = false
            CB:StartSample(f, s)
            assert(f.Target.color() == 0.25, "not in the colour of the class: " .. tostring(f.Target.color()))
        end)
        b.target.color, b.target.show, ns.Theme.settings.classColors = keep, show, colors
        assert(ok, e)
    end)

    try("a border's size is grey where its style has one of its own", function()
        local row = ns.Opt.Border("units.@.border")
        local size, shadow
        for _, item in ipairs(row.cog) do
            if item.key:find("%.size$") then size = item elseif item.key:find("%.shadowSize$") then shadow = item end
        end
        local border = { style = "theme", shadow = "auto" }
        local m = { db = { units = { target = { border = border } } } }
        assert(size.disabled(m, "target"), "as in Appearance: the size is Appearance's")
        border.style = "solid"
        assert(not size.disabled(m, "target") and shadow.disabled(m, "target"), "a plain line has a size and no shadow")
        border.shadow = "soft"
        assert(not shadow.disabled(m, "target"), "a shadow of its own")
        border.style, border.shadow = "shadow", "auto"
        assert(not shadow.disabled(m, "target"), "the style brings one")
    end)

    try("the look of a text is grey while the text shows nothing", function()
        local off = false
        local row = ns.Opt.Text("units.@.info", "UF_INFO_FONT", { tag = "units.@.tags.info", row = { disabled = function() return off end } })
        local m = { db = { units = { target = { tags = { info = "" } } } } }
        assert(row.disabled(m, "target"), "it shows nothing")
        m.db.units.target.tags.info = "[level]"
        assert(not row.disabled(m, "target"), "it shows the level")
        off = true
        assert(row.disabled(m, "target"), "the page's own reason does not count any more")
    end)

    try("sample buffs stand in the order you pick", function()
        local AU = ns.modules.Auras
        local h = AU:Header("buffs")
        local keep = { h.sort, h.direction, h.separateOwn }
        local function first() return AU:Samples("buffs")[1] end
        local ok, e = pcall(function()
            h.sort, h.direction, h.separateOwn = "TIME", "+", 0
            assert(first().left == 4.2, "the shortest comes first")
            h.direction = "-"
            assert(first().left == nil, "the other way round what never ends comes first")
            h.direction, h.separateOwn = "+", 1
            assert(first().mine and first().left == 28, "yours come first")
            h.sort = "INDEX"
            assert(first().mine and first().left == 3400, "yours, as they came")
        end)
        h.sort, h.direction, h.separateOwn = unpack(keep)
        assert(ok, e)
    end)

    try("damage meter: names in the colour you picked", function()
        local DM = ns.modules.DamageMeter
        local db, keep = DM.db, { DM.db.name.color, DM.db.meter.nameClassColor }
        local meter, paint = DM:BuildPreview(env.CreateFrame("Frame"))
        paint()
        local name = meter.windows[1].rows[1].name
        local got
        name.SetTextColor = function(_, r) got = r end
        local ok, e = pcall(function()
            db.name.color, db.meter.nameClassColor = { r = 0.1, g = 0.9, b = 0.3, a = 1 }, false
            paint()
            assert(got == 0.1, "another colour: " .. tostring(got))
            db.meter.nameClassColor = true
            paint()
            assert(got ~= 0.1, "the class colour is on")
        end)
        db.name.color, db.meter.nameClassColor = keep[1], keep[2]
        assert(ok, e)
    end)

    if ns.modules.Encounters then
        try("boss warnings: the icon in the line, the next one under its text", function()
            local EN = ns.modules.Encounters
            local db, keep = EN.db.warnings, EN.db.warnings.icon
            local banner = env.CreateFrame("Frame")
            local lines = {}
            for i, level in ipairs({ "high", "low" }) do
                lines[i] = EN:CreateWarningLine(banner)
                EN:StyleWarningLine(lines[i], level)
            end
            local said
            lines[1].text.SetText = function(_, t) said = t end
            db.icon = true
            EN:SetWarning(lines[1], "Searing Breath on you!", 135812)
            local withIcon = said
            db.icon = false
            EN:SetWarning(lines[1], "Searing Breath on you!", 135812)
            db.icon = keep
            assert(withIcon:find("^|T135812:") and withIcon:find("Searing Breath on you!$"), tostring(withIcon))
            assert(said == "Searing Breath on you!", "the icon is off: " .. tostring(said))
            local on
            lines[2].SetPoint = function(_, _, to) on = to end
            EN.StackWarnings(lines, banner)
            assert(on == lines[1].text, "the second line does not hang on the first one's text")
        end)
    end
    try("a sound for a buff or a debuff", function()
        local M, db = ns.modules.Auras, ns.modules.Auras.db.sounds
        local on, limited, n = {}, false, 0
        local add, remove = env.C_UnitAuras.AddAuraSound, env.C_UnitAuras.RemoveAuraSound
        local limits, after = rawget(env, "C_RestrictedActions"), env.C_Timer.After
        env.C_UnitAuras.AddAuraSound = function(trigger, info)
            assert(not limited, "asked for a sound while the game takes none")
            assert(info.soundFileName and info.throttleSeconds <= 5, "a file, five seconds of silence at most")
            n = n + 1
            on[n] = trigger .. " " .. info.unitToken .. " " .. info.spellID
            return n
        end
        env.C_UnitAuras.RemoveAuraSound = function(id) assert(on[id], "taken away twice"); on[id] = nil end
        rawset(env, "C_RestrictedActions", { IsAddOnRestrictionActive = function() return limited end })
        env.C_Timer.After = function(_, fn) fn() end
        local function all()
            local out = {}
            for _, what in pairs(on) do out[#out + 1] = what end
            table.sort(out)
            return table.concat(out, ", ")
        end
        local function set(key, v) ns.DB:Set(M, "sounds.1." .. key, v) end
        local when = env.Enum.UnitAuraSoundTrigger

        set("spells", "774")
        assert(all() == "", "a sound nobody picked")
        set("sound", ns.Media:List("sound")[3].value)
        assert(all() == when.Added .. " player 774", "yours, when it comes: " .. all())
        set("when", "ended"); set("who", "party")
        assert(all():find(when.Removed .. " party4 774", 1, true) and select(2, all():gsub("774", "")) == 4, "one for each: " .. all())
        limited = true
        set("who", "target")
        assert(all():find("party1", 1, true), "the old ones stay until the game takes new ones")
        limited = false
        T.fire("ADDON_RESTRICTION_STATE_CHANGED")
        assert(all() == when.Removed .. " target 774", "the change was forgotten: " .. all())
        M:StopSounds()
        assert(all() == "", "a sound was left behind")

        db[1].sound, db[1].spells, db[1].who, db[1].when = "", "", "player", "added"
        env.C_UnitAuras.AddAuraSound, env.C_UnitAuras.RemoveAuraSound, env.C_Timer.After = add, remove, after
        rawset(env, "C_RestrictedActions", limits)
    end)

    try("a tab whose settings count for every element says so", function()
        local page = ns.Config:Show("Auras")
        local bar, tabs = page.scope.bar, {}
        for i, tab in ipairs(page.tabList) do tabs[tab.label] = i end
        local function look(label)
            page.tabs.onChange(page.tabs, assert(tabs[ns.L[label]], label))
            page:Layout()
            return bar:IsShown(), bar.copy:IsShown(), bar.shared:IsShown()
        end
        local chips, tools, note = look("TRACKER_TAB_LAYOUT")
        assert(chips and tools and not note, "buffs and debuffs each have a place of their own")
        chips, tools, note = look("TAB_TEXT")
        assert(chips and note and not tools, "one text for both, and nothing to copy")
        assert(not look("ENC_TAB_SOUNDS"), "chips over a tab without a sample")
        assert(look("TRACKER_TAB_LAYOUT"), "the chips come back")
    end)

    try("the sample group stands like the real one", function()
        local GF, root, pool = ns.modules.GroupFrames, env.CreateFrame("Frame", nil, env.UIParent), {}
        local p, raid = GF:Profile("party"), GF:Profile("raid")
        local keep = { p.showPlayer, p.sortBy, p.sortDir, p.roleOrder, raid.groups }
        local function order(key, n)
            GF:DrawSampleGroup(root, key, n, pool)
            local out = {}
            for _, f in ipairs(pool) do if f:IsShown() then out[#out + 1] = f.sample.index end end
            return table.concat(out, " ")
        end
        p.showPlayer, p.sortBy, p.sortDir = true, "group", "ASC"
        assert(order("party", 5) == "1 2 3 4 5", "by place: " .. order("party", 5))
        p.sortDir = "DESC"
        assert(order("party", 5) == "5 4 3 2 1", "the other way round")
        p.showPlayer, p.sortDir = false, "ASC"
        assert(order("party", 5) == "1 2 4 5", "a party without you: " .. order("party", 5))
        p.showPlayer, p.sortBy, p.roleOrder = true, "role", "HEALER,TANK,DAMAGER"
        assert(order("party", 5):find("^2 1 "), "healers first: " .. order("party", 5))
        raid.groups = 2
        assert(select(2, order("raid", 20):gsub("%d+", "")) == 10, "two groups of a raid of twenty")
        assert(select(4, GF:SampleSize("raid", 20)) == 10, "and the room for them")
        p.showPlayer, p.sortBy, p.sortDir, p.roleOrder, raid.groups = unpack(keep, 1, 5)
    end)

    try("nameplates: a plate for every case a tab is about", function()
        local C, NP = ns.Config, ns.modules.NamePlates
        local page, role = C:Show("NamePlates"), NP.db.threatRole
        local function cases(tab, unit)
            page:SelectUnit(unit)
            for i, t in ipairs(page.tabList) do if t.label == ns.L[tab] then page.tabs.onChange(page.tabs, i) end end
            page.preview:Redraw()
            local on = {}
            for _, hot in ipairs(page.preview.hots) do
                if hot.key and hot:IsShown() and hot.part:GetParent():IsShown() then on[hot.key] = true end
            end
            return on
        end
        NP.db.threatRole = "dps"
        local on = cases("NP_TAB_PLATES", "enemy")
        for _, key in ipairs({ "colors.hostile", "threat.warning", "threat.aggro", "colors.neutral", "colors.tapped", "quest.color" }) do
            assert(on[key], "no plate for " .. key)
            assert(C.ItemFor(page, NP, key) or key:find("^threat"), "a click on it leads nowhere: " .. key)
        end
        assert(not on["colors.offTank"], "another tank, for a damage dealer")
        NP.db.threatRole = "tank"
        on = cases("NP_TAB_PLATES", "enemy")
        assert(on["colors.offTank"] and on["threat.safe"], "a tank's plates")
        on = cases("NP_CASTBAR", "enemy")
        assert(on["styles.@.cast.colors.interrupted"] and on["styles.@.cast.colors.notReady"], "how casts end and when you can kick")
        on = cases("NP_TAB_TARGET", "friendly")
        assert(on["focus.marker"] and on["hover.highlight"], "target, focus and the one under the mouse")
        NP.db.threatRole = role
        page:SelectUnit("enemy")
    end)

    try("a page shows what is true, and names nothing twice (24 Dec, from the real game)", function()
        local C, L = ns.Config, ns.L
        rawset(env, "GetNumShapeshiftForms", function() return 0 end)
        for _, m in ipairs(ns.moduleList) do
            local page = not m.placeholder and not m.hidden and C:Show(m.key)
            local units = page and page.scope and (page.scope.all or page.scope.values) or {}
            for _, u in ipairs(units) do
                -- (Layout mode's button for a boss frame opened the player's settings)
                assert(page:SelectUnit(u.value) and page.scope.unit == u.value, m.key .. ": " .. u.value .. " cannot be picked")
                for i, g in ipairs(page.scopeGroups or {}) do
                    for _, unit in ipairs(g.units) do assert(unit ~= u.value or page.tab == i, u.value .. " is picked on another tab") end
                end
            end
            if units[1] then page:SelectUnit(units[1].value) end
            for _, row in ipairs(page and page.rows or {}) do
                local it = row.item
                if it.type == "description" and it.hidden then
                    local away = it.hidden(m, page.scope and page.scope.unit) and true or false
                    assert(row.hiddenState == away, m.key .. ": a note for another case shows: " .. tostring(it.text))
                end
            end
        end
        local page, words = C:Show("Minimap"), {}
        for _, row in ipairs(page.rows) do words[row.item.key or row.item.label] = (row.label or row.text):GetText() end
        assert(words.MINIMAP_CLOCK == L.MINIMAP_CLOCK and words.clock == L.SHOW and words["clockText.font"] == L.FONT, "the clock's rows")
        page = C:Show("DamageMeter")
        local last
        for _, row in ipairs(page.rows) do
            if row.isSubhead then last = row.item.label end
            if row.item.key == "meter.nameX" or row.item.key == "name.font" then assert(last == "DM_NAME_FONT", "under " .. tostring(last)) end
            if row.item.key == "meter.valueFormat" then assert(last == "DM_VALUE_FONT", "under " .. tostring(last)) end
        end
    end)

    try("hold Before: everything as it was, and back", function()
        local C, UF = ns.Config, ns.modules.UnitFrames
        local page = C:Show("UnitFrames")
        page:SelectUnit("player")
        C:ForgetUndo()
        local u = UF.db.units.player
        local width, color = u.width, ns.Util.DeepCopy(u.bar.color)
        local function set(key, value) C.SetRowValue(page, UF, assert(C.ItemFor(page, UF, key), key), value) end
        local function press(script) ns.Config.frame.footer.before:GetScript(script)(ns.Config.frame.footer.before) end
        local ok, e = pcall(function()
            C:ShowBefore(true)
            assert(u.width == width, "nothing changed yet")
            set("units.@.width", width + 10)
            set("units.@.bar.color", color == "class" and "health" or "class")
            C.undo[#C.undo].at = -10 -- (a while ago)
            set("units.@.width", width + 20)
            press("OnMouseDown")
            assert(u.width == width and u.bar.color == color, "held: " .. u.width)
            C:StopLooking()
            assert(u.width == width + 20 and u.bar.color ~= color, "a logout while it is held loses the changes")
            press("OnMouseUp")
            press("OnMouseDown"); press("OnMouseUp")
            assert(u.width == width + 20 and u.bar.color ~= color and #C.undo == 3, "let go: " .. u.width)
            press("OnMouseDown")
            T.fire("PLAYER_REGEN_DISABLED")
            assert(u.width == width + 20, "a fight begins")
            T.fire("PLAYER_REGEN_ENABLED")
            assert(C:Undo(2) and u.bar.color == color and u.width == width + 20 and #C.undo == 2, "one change out of the list")
            while C:CanUndo() do C:Undo() end
            assert(u.width == width and u.bar.color == color, "and undo still works")
            set("units.@.width", width + 10)
            C:ForgetUndo() -- (another profile)
            assert(not C:CanUndo(), "the last profile's changes could be written into this one")
        end)
        u.width, u.bar.color = width, color
        UF:Refresh()
        C:Show("home")
        assert(ok, e)
    end)

    try("a sample dresses for the setting that is being changed", function()
        local C, UF = ns.Config, ns.modules.UnitFrames
        local page = C:Show("UnitFrames")
        page:SelectUnit("player")
        local function change(key, value)
            local item = assert(C.ItemFor(page, UF, key), key)
            local was = C.GetRowValue(page, UF, item)
            C.SetRowValue(page, UF, item, value)
            page.preview:Redraw() -- (nothing is in sight in the test game)
            local f
            for _, hot in ipairs(page.preview.hots) do
                if hot.key == "units.@.width" and hot.part.unitKey == "player" then f = hot.part end
            end
            return f, function() C.SetRowValue(page, UF, item, was) end
        end
        local f, back = change("units.@.icons.ready", true)
        assert(f and f.Ready:IsShown() and f:IsShown(), "a ready check for the ready check icon")
        back()
        f, back = change("units.@.icons.resting", true)
        assert(f.Resting:IsShown() and not f.Combat:IsShown() and not f.Ready:IsShown(), "resting, for that icon")
        back()
        UF.db.resources.enabled = true
        f, back = change("resources.width", 200)
        assert(not f:IsShown(), "the resource bars, for theirs")
        back()
        UF.db.resources.enabled = false
        f, back = change("units.@.height", 50)
        assert(f:IsShown() and f.Combat:IsShown() and not f.Resting:IsShown(), "and the frame again")
        back()
    end)

    try("cooldown samples are drawn by the module, at its sizes", function()
        local T = ns.modules.Tracker
        local v, pool = T:Viewer("essential"), {}
        local holder = env.CreateFrame("Frame", nil, env.UIParent)
        local L_, keep = v.layout, { v.layout.overflow, v.layout.rows, v.position.mode, v.position.scale }
        local w, _, n = T:DrawSamples(holder, "essential", pool)
        assert(n == 10 and w == L_.size * L_.perRow + L_.spacing * (L_.perRow - 1), "a full row: " .. w)
        L_.overflow, L_.rows = "hide", 1
        T:DrawSamples(holder, "essential", pool, nil, { more = true })
        assert(pool[L_.perRow]:IsShown() and not pool[L_.perRow + 1]:IsShown(), "what does not fit in one row is left out")
        v.position.mode, v.position.scale = "mover", 2
        assert(T:DrawSamples(holder, "essential", pool) == 2 * L_.size * L_.perRow + 2 * L_.spacing * (L_.perRow - 1), "its scale")
        L_.overflow, L_.rows, v.position.mode, v.position.scale = unpack(keep)
    end)

    try("quest places that are switched off come back with one click", function()
        local Q, api = ns.modules.Quests, env.C_AddOns
        local data, err, on = Q.data, Q.dataError, false
        Q.data, Q.dataError = nil, nil
        rawset(env, "C_AddOns", setmetatable({ IsAddOnLoaded = function() return false end, EnableAddOn = function() on = true end,
            LoadAddOn = function() if on then return true end return false, "DISABLED" end }, { __index = api }))
        local page = ns.Config:Show("Quests")
        page:Refresh()
        local row
        for _, r in ipairs(page.rows) do if r.item.label == "QUESTS_DATA_OFF" then row = r end end
        assert(row and not row.hiddenState, "the page says nothing")
        rawset(env, "PhoenixUI_QuestData", { slices = {}, quests = {}, npcs = {}, npcNames = {}, questNames = {}, collected = {}, vignettes = {} })
        row.item.func(Q, page)
        assert(Q.data and row.hiddenState, "still off")
        rawset(env, "C_AddOns", api); rawset(env, "PhoenixUI_QuestData", nil)
        Q.data, Q.dataError = data, err
    end)
end
