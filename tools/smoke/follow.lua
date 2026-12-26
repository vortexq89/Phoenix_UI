-- Does every sample in the settings follow its settings? (PUI_SHOT_FOLLOW=1 or names of modules; tools/follow.py)
-- Each setting on a page with a sample is changed the way a click changes it (Config.SetRowValue), and what the sample draws is
-- compared with what it drew before. Three chances: as the addon comes, with everything on the page switched on, and in each of
-- the sample's own states (low health, casting …). Named are
--     silent   a setting that changes nothing on the sample, for any element of its page, and is not in QUIET below
--     stuck    a setting that leaves something behind on the sample when it goes back; and a sample that is restless: a setting
--              written back as it is draws it another way, so that every setting would seem to be followed (a glow drawn on
--              one look and not on the next let 43 settings of the action bars pass)
-- What a sample puts on for a setting while it is being changed (Previews:Wears) it wears here too, and is compared in it.
-- A setting that was followed for one element of a page is not tried again for the next (PUI_FOLLOW_ALL=1: it is).

-- Settings a sample has no place for, by their module ("*": everywhere): patterns of the key, and why.
local QUIET = {
    ["*"] = {
        { "%.point$", "%.x$", "%.y$", why = "a place on the screen" },
        { "strata$", why = "which of two windows lies on top" },
        { "[sS]mooth$", why = "in motion only" },
    },
    ActionBars = {
        { "^paging%.", why = "which spells are on the bar, and when" }, { "^mode$", why = "whose bars they are, after a reload" },
        { "^bars%.@%.enabled$", why = "when it is there at all" },
        { "^bars%.@%.vis%.combat$", "^bars%.@%.vis%.ooc$", "^bars%.@%.vis%.fade$", "^bars%.@%.vis%.oocAlpha$", "^bars%.@%.vis%.keepActive$",
          "^bars%.@%.vis%.mouseover$", "^bars%.@%.vis%.linked$", "^bars%.@%.vis%.drag$", "^bars%.@%.vis%.spellbook$",
          "^bars%.@%.vis%.hideVehicle$", "^bars%.@%.vis%.macro$", why = "when the bar is there, not how it looks" },
        { "^bars%.@%.clickThrough$", "AB_LOCK$", why = "what a click or a drag does" }, { "^feedback%.hideTooltips$", why = "a tooltip" },
        { "^feedback%.bling$", "^feedback%.hideCast$", why = "in motion only" },
    },
    Auras = {
        { "^cancel$", "^tooltips$", why = "what a click or the pointer does" }, { "^sounds%.", why = "heard, not seen" },
    },
    CastBars = {
        { "%.attach$", why = "what it hangs on" }, { "colors%.success$", why = "a flash as a cast ends" },
        { "^bars%.@%.enabled$", why = "when it is there at all" },
    },
    CombatText = {
        { "scroll%.areas%.@%.duration$", why = "in motion only" }, { "scroll%.subs$", why = "goes by the spells' names" }, { "FCT_AREA_NEW$", why = "a button makes it" },
        { "scroll%.hideBlizzard$", why = "seen on the tab of the game's own text" },
        { "scroll%.mergeWindow$", "scroll%.throttle$", "scroll%.onlyCombat$", why = "when a line comes, not how it looks" },
    },
    DamageMeter = {
        { "meter%.preset$", why = "a button applies it" }, { "meter%.lock$", "meter%.bigTimer%.combatOnly$", why = "in the game only" },
    },
    DataTexts = {
        { "^tooltips$", "^combatTips$", "^goldLedger$", "^goldAccount$", why = "a tooltip" }, { "^currency%d$", why = "lists your own" },
    },
    Encounters = {
        { "timeline%.rules$", why = "goes by a boss's abilities" }, { "warnings%.flash$", why = "on the edges of the screen" },
        { "breaks%.sync$", why = "who else sees it" },
    },
    GroupFrames = {
        { "^hideManager$", why = "a panel of the game's own" }, { "^testSize$", why = "the test group in the world" },
        { "tooltips?$", "%.highlight$", why = "what the pointer does" }, { "%.flash$", why = "in motion only" },
        { "indicators%.%d%.mine$", why = "goes by who cast it" },
        { "%.showSolo$", "%.mythicGroups$", "^markers%.where$", why = "when it is there at all" }, { "%.roleCombat$", why = "in a fight only" },
    },
    Tracker = {
        { "^viewers%.@%.enabled$", why = "when it is there at all" }, { "%.tooltips$", why = "what the pointer does" },
        { "%.hideGCD$", "%.readyTime$", why = "in motion only" }, { "%.position%.mode$", why = "a place on the screen" },
        { " ?COOLDOWN_MANAGER$", why = "the game's own switch" },
    },
    UnitFrames = {
        { "^mode$", why = "from the next login on" }, { "^nicknames$", "auras%.hide$", "auras%.%l+Filter$", why = "goes by who or what it is" },
        { "tooltips?$", "%.highlight", "^quickFocus%.", why = "what the pointer or a key does" },
        { "%.ooc%u%l+$", "%.vis%.", "^units%.@%.enabled$", "^resources%.enabled$", "^resources%.combatOnly$", "^resources%.visibility$",
          "^resources%.hidden%u%l+$", "^resources%.hideMounted$", "^classPower%.fade$", "^classPower%.hideFull$", why = "when it is there at all" },
        { "%.click%.%l+$", why = "what a click does" }, { "%.dr%.mineOnly$", why = "goes by who cast it" },
        { "%.attach$", why = "what it hangs on" }, { "^units%.@%.layout$", why = "writes the settings of a ready-made look" },
    },
    MythicPlus = { { "^autoInsert$", "^reportKey$", "^kicks%.where$", why = "what it does, and where" } },
    NamePlates = {
        { "^click%.", why = "where a click counts" }, { "indicators%.%d%.flash$", why = "in motion only" },
        { "indicators%.%d%.mine$", "auras%.hide$", why = "goes by what it is and who cast it" },
    },
    Tooltip = {
        { "^anchor$", "^cursor[XY]$", why = "a place on the screen" }, { "^hideInCombat$", "^combat%u%l+$", why = "in a fight only" },
        { "^gathering$", "^idKinds%.", why = "tooltips of other things" },
    },
}

-- Timers run in rounds, when later() is called: from before the window is built, or something that is waiting for its timer
-- would wait for ever.
local F, queue = {}, {}
function F.Timers(env)
    local ticker = { Cancel = function() end, IsCancelled = function() return true end }
    rawset(env, "C_Timer", setmetatable({ After = function(_, fn) queue[#queue + 1] = fn end,
        NewTicker = function() return ticker end }, { __index = env.C_Timer })) -- (what moves by itself stands still)
end

function F.Run(c)
    io.stdout:setvbuf("line")
    local ns, env, Geo, C, fm = c.ns, c.env, c.Geo, c.C, c.frameMethods
    local U, Media = ns.Util, ns.Media
    Geo.trust = true
    Geo.Keep()
    -- the frames in the world would be laid out again with every change, and nobody looks at them here
    ns.modules.UnitFrames.Place = function() end

    local function plain(v, step)
        if type(v) == "number" then return (step or "%.2f"):format(v) end
        if type(v) ~= "table" then return tostring(v) end
        local out = {}
        for i = 1, #v do out[i] = plain(v[i], step) end
        return "(" .. table.concat(out, " ") .. ")"
    end

    ---------------------------------------------------------------- the game around it
    local function later() -- (what is left after that many rounds waits for the next call: nothing is lost)
        for _ = 1, 12 do
            local now = queue
            queue = {}
            for _, fn in ipairs(now) do
                local ok, e = pcall(fn)
                if not ok then c.errors[#c.errors + 1] = "timer: " .. tostring(e) end
            end
            if #queue == 0 then return end
        end
    end
    rawset(env, "GetTime", function() return 1000 end) -- (a sample cast stands still)
    rawset(env, "GetGameTime", function() return 20, 15 end)
    rawset(env, "IsXPUserDisabled", function() return false end)
    for name, v in pairs({ UnitXP = 61250, UnitXPMax = 98000, GetXPExhaustion = 21000 }) do rawset(env, name, function() return v end) end
    rawset(env, "UnitLevel", function() return 40 end); rawset(env, "GetMaxLevelForPlayerExpansion", function() return 90 end)
    local cvars = {} -- (switches of the game itself, which some rows are)
    local function cvar(name) return cvars[name] or name:find("Hide") and "0" or "1" end
    local function setCVar(name, value) cvars[name] = value == true and "1" or value == false and "0" or tostring(value); return true end
    rawset(env, "C_CVar", setmetatable({ GetCVar = cvar, GetCVarBool = function(name) return cvar(name) == "1" end, SetCVar = setCVar },
        { __index = env.C_CVar }))
    rawset(env, "GetCVar", cvar); rawset(env, "SetCVar", setCVar)
    fm.IsVisible = function(o)
        while o do
            if rawget(o, "__shown") == false then return false end
            o = Geo.parent[o]
        end
        return true
    end
    -- a frame between two anchors knows its size at once, as in the game (elsewhere it learns it when the picture is taken)
    for name, side in pairs({ GetWidth = 3, GetHeight = 4 }) do
        local was = fm[name]
        fm[name] = function(self)
            local size = #(Geo.points[self] or "") > 1 and select(side, Geo.Rect(self))
            if size and size > 0 then return size / Geo.EffectiveScale(self) end
            return was(self)
        end
    end
    -- the swipe on an icon is no texture: what it was told is what it looks like
    for _, name in ipairs({ "SetCooldown", "SetDrawSwipe", "SetDrawEdge", "SetReverse", "SetHideCountdownNumbers", "SetSwipeColor" }) do
        local was = fm[name]
        fm[name] = function(self, ...)
            local told = rawget(self, "__swipe") or {}
            rawset(self, "__swipe", told)
            told[name] = plain({ ... })
            if was then was(self, ...) end
        end
    end
    local clear = fm.Clear
    fm.Clear = function(self) local told = rawget(self, "__swipe"); if told then told.SetCooldown = nil end; clear(self) end

    ---------------------------------------------------------------- what a sample draws
    local list = {} -- what lies on the stage, found again when something new was made
    local function below(stage)
        local made = c.made() + #c.frames
        if list.of == stage and list.made == made then return list end
        local memo = { [stage] = true }
        local function inside(o)
            if rawget(o, "puiGrip") or rawget(o, "puiNoMeasure") then return false end -- (handles and notes, not the sample)
            if memo[o] == nil then
                local p = Geo.parent[o]
                memo[o] = p ~= nil and inside(p) or false
            end
            return memo[o]
        end
        list = { of = stage, made = made, regions = {}, frames = {} }
        for r in pairs(c.regions) do if inside(r) then list.regions[r] = true end end
        for _, f in ipairs(c.frames) do if inside(f) then list.frames[#list.frames + 1] = f end end
        return list
    end
    local WHITE = { 1, 1, 1, 1 }
    local function drawnOn(stage)
        local on, out = below(stage), {}
        c.sizeTexts(on.regions)
        c.settle(on.frames)
        for _, f in ipairs(on.frames) do -- (whoever has another size now is told, as in the game)
            local w, h, run = f:GetWidth(), f:GetHeight(), c.scripts[f] and c.scripts[f].OnSizeChanged
            if run and (rawget(f, "__told_w") ~= w or rawget(f, "__told_h") ~= h) then
                rawset(f, "__told_w", w); rawset(f, "__told_h", h)
                pcall(run, f, w, h)
            end
        end
        c.sizeTexts(on.regions)
        -- where things are, from the upper left corner of the whole sample: the page centres it, and rounds
        local k, x0, y0 = Geo.EffectiveScale(stage), math.huge, math.huge
        local function at(x, y) return plain((x - x0) / k, "%.1f") .. "," .. plain((y - y0) / k, "%.1f") end
        local items
        Geo.Measure(function()
            items = c.drawn(on.regions, on.frames)
            for _, i in ipairs(items) do
                i.tone = i.vc or i.col or WHITE
                i.strength = i.alpha * (i.tone[4] or 1)
                if i.strength <= 0.02 then -- (nobody sees it)
                elseif i.rect then x0, y0 = math.min(x0, i.rect[1]), math.min(y0, i.rect[2])
                else x0, y0 = math.min(x0, i.xs[1][2]), math.min(y0, i.ys[1][2]) end
            end
            for _, f in ipairs(on.frames) do
                local told = rawget(f, "__swipe")
                if told and told.SetCooldown and told.SetDrawSwipe ~= "(false)" and f:IsVisible() then
                    local fl, fb, fw, fh = Geo.Rect(f)
                    if fl then
                        local words = { "swipe", at(fl, c.height - fb - fh), plain(fw / k), plain(fh / k), told.SetCooldown }
                        for _, how in ipairs({ "SetDrawEdge", "SetReverse", "SetHideCountdownNumbers", "SetSwipeColor" }) do
                            words[#words + 1] = tostring(told[how])
                        end
                        out[#out + 1] = table.concat(words, " ")
                    end
                end
            end
        end)
        for _, i in ipairs(items) do
            if i.strength > 0.02 then
                local words = { i.kind, plain(i.strength), plain(i.tone) }
                local function say(...) for n = 1, select("#", ...) do words[#words + 1] = tostring((select(n, ...))) end end
                if i.kind == "tex" then
                    local r = i.rect
                    say(at(r[1], r[2]), plain(r[3] / k, "%.1f"), plain(r[4] / k, "%.1f"), i.tex, plain(i.tc), plain(i.grad))
                    say(i.blend, i.grey, plain(i.th), plain(i.tv))
                    for _, m in ipairs(i.masks or {}) do say(at(m.rect[1], m.rect[2]), m.tex, plain(m.slice)) end
                else
                    say(i.text)
                    for _, x in ipairs(i.xs) do say(plain(x[1]) .. "x" .. plain((x[2] - x0) / k, "%.1f")) end
                    for _, y in ipairs(i.ys) do say(plain(y[1]) .. "y" .. plain((y[2] - y0) / k, "%.1f")) end
                    say(plain(i.w), plain(i.font), i.jh or "CENTER", i.maxl, plain(i.shadow))
                end
                out[#out + 1] = table.concat(words, " ")
            end
        end
        table.sort(out)
        return table.concat(out, "\n")
    end
    -- ... once it stands still: a sample that needs more room makes its stage smaller, and its lines are measured anew
    local function look(stage, now)
        now = now or drawnOn(stage)
        for _ = 1, 4 do
            stage:MeasureContent()
            later()
            local was = now
            now = drawnOn(stage)
            if now == was then break end
        end
        return now
    end

    ---------------------------------------------------------------- other values
    local function rounded(v, step) return step and step > 0 and math.floor(v / step + 0.5) * step or v end
    local function pick(values, now, most)
        local out = {}
        for _, v in ipairs(values) do
            local value = v
            if type(v) == "table" and v.value ~= nil then value = v.value end
            if #out < most and not U.Equal(value, now) then out[#out + 1] = value end
        end
        return out
    end
    local COLORS = { { r = 0.1, g = 0.9, b = 0.3, a = 1 }, { r = 0.9, g = 0.1, b = 0.8, a = 0.5 } }
    local OTHERS = {
        toggle = function(_, v) return { not v } end,
        range = function(item, v)
            v = tonumber(v) or item.min
            local out = {}
            local low, high = item.min, item.max
            for _, x in ipairs({ v + (high - v) * 0.4, v - (v - low) * 0.4, low + (high - low) * 0.1, high, low }) do
                x = rounded(x, item.step)
                if math.abs(x - v) > 1e-6 then out[#out + 1] = x end
            end
            return out
        end,
        select = function(item, v, m) return pick(type(item.values) == "function" and item.values(m) or item.values, v, 9) end,
        texture = function(_, v) return pick(Media:List("statusbar"), v, 3) end,
        font = function(_, v) return pick(Media:List("font"), v, 3) end,
        style = function(item, v) return pick(item.values or Media:List(item.kind or "border"), v, 4) end,
        color = function() return COLORS end,
        colors = function() return COLORS end,
        input = function(_, v) return { tostring(v or "") .. "x", "[name] [level]" } end,
        custom = function(_, v) return pick({ "774, 139", "589", "" }, v, 2) end, -- (a list of spells)
    }
    -- Settings that count only beside another one: a pattern of the key, the other one's key, and what that one is set to meanwhile.
    local WITH = {
        ActionBars = {
            { "^bars%.@%.height$", "bars.@.square", false }, { "^bars%.@%.square$", "bars.@.height", 64 },
            { "^bars%.@%.wrap$", "bars.@.rows", 2 },
        },
    }
    local WAYS = { color = true, debuffs = true, buffs = true, threatRole = true, style = true, portrait = true, portraitShape = true, shape = true, show = true, position = true,
        previewClass = true }
    local OFF = { off = true, none = true, hide = true, never = true, [""] = true }

    ---------------------------------------------------------------- the settings of a page
    -- { { item =, key = }, … }: every setting that can be changed now on the open tab (whole: on all tabs), those in cogs too (grey
    -- ones cannot). The second answer: are there grey ones?
    local function settings(page, m, whole)
        local out, unit, grey = {}, page.scope and page.scope.unit, false
        local function add(item)
            if not OTHERS[item.type] or item.type == "custom" and not item.source or item.hidden and item.hidden(m, unit) or item.disabled and item.disabled(m, unit) then return end
            for _, key in ipairs(item.keys or { item.key or false }) do out[#out + 1] = { item = item, key = key or nil } end
        end
        for _, row in ipairs(whole and page.items or page.rows) do -- (the rows of a tab are made when it is opened)
            local it = row.item
            if (whole or not row.card or page:OnTab(row.card)) and not (it.hidden and it.hidden(m, unit)) then
                if it.disabled and it.disabled(m, unit) then
                    grey = true -- (its cog stays shut)
                else
                    add(it)
                    if not C.Page.IsInline(it) then for _, sub in ipairs(it.cog or {}) do add(sub) end end -- (those are rows too)
                end
            end
        end
        return out, grey
    end
    local function read(page, m, s)
        if s.item.keys then return U.GetPath(m.db, C.Page.Path(page, s.key)) end
        return C.GetRowValue(page, m, s.item)
    end
    local function write(page, m, s, v) C.SetRowValue(page, m, s.item, U.DeepCopy({ v })[1], s.key) end
    local function name(s) return s.key or tostring(s.item.label) end

    -- Two drawings are the same when every line of one has a partner in the other: the same words, and numbers less than half a
    -- point apart (a size rounded to whole pixels of a sample that was fitted to its room can be reached from above or below).
    -- What is thin, a border, has to be right to a tenth; an icon of ours has the size of the picture that comes nearest.
    local SHEET = "Interface\\AddOns\\Phoenix_UI\\Media\\Icons\\"
    local function sized(line) -- an icon of ours: its size, and the line without the sheet that goes with that size
        local size = line:match("^tex .- (%S+ %S+) " .. SHEET)
        return size, size and line:gsub(SHEET .. "%S+ %b()", "icon")
    end
    local function near(a, b)
        local sizeA, bareA = sized(a)
        local sizeB, bareB = sized(b)
        local slack = 0.5
        if sizeA and sizeB and sizeA ~= sizeB then a, b, slack = bareA, bareB, 1.6 end
        local x, y = a:gmatch("[^%s,()xy]+"), b:gmatch("[^%s,()xy]+")
        while true do
            local v, w = x(), y()
            if v ~= w then
                local n, m = tonumber(v), tonumber(w)
                if not (n and m) or math.abs(n - m) > (math.min(math.abs(n), math.abs(m)) < 4 and 0.1 or slack) then return false end
            end
            if not v then return true end
        end
    end
    local function difference(a, b)
        local function rest(from, other)
            local there, out = {}, {}
            for l in other:gmatch("[^\n]+") do there[l] = (there[l] or 0) + 1 end
            for l in from:gmatch("[^\n]+") do
                if (there[l] or 0) > 0 then there[l] = there[l] - 1 else out[#out + 1] = l end
            end
            return out
        end
        local gone, new = rest(a, b), rest(b, a)
        for i = #gone, 1, -1 do
            for k = #new, 1, -1 do
                if near(gone[i], new[k]) then table.remove(gone, i); table.remove(new, k); break end
            end
        end
        return gone, new
    end
    local function same(a, b)
        if a == b then return true end
        local gone, new = difference(a, b)
        return #gone == 0 and #new == 0
    end
    -- (PUI_FOLLOW_DIFF=1: the lines that differ, for whoever mends it)
    local DIFF = os.getenv("PUI_FOLLOW_DIFF")
    local function show(where, a, b)
        if not DIFF then return end
        print("    " .. where)
        local gone, new = difference(a, b)
        for sign, lines in pairs({ ["-"] = gone, ["+"] = new }) do
            for i = 1, math.min(4, #lines) do print("      " .. sign .. " " .. lines[i]:sub(1, 220)) end
        end
    end

    -- Whether the sample looks different with another value.
    local function follows(page, m, s, base)
        local was, seen = U.DeepCopy({ read(page, m, s) })[1], false
        for _, v in ipairs(OTHERS[s.item.type](s.item, was, m)) do
            write(page, m, s, v)
            later()
            local now = drawnOn(page.preview)
            if not same(now, base) or not same(look(page.preview, now), base) then seen = true; break end
        end
        write(page, m, s, was)
        later()
        return seen
    end

    local function quiet(id)
        local key, setting = id:match("^(%S+) (.+)$")
        for _, rules in ipairs({ QUIET["*"], QUIET[key] or {} }) do
            for _, rule in ipairs(rules) do
                for _, pattern in ipairs(rule) do if setting:find(pattern) then return true end end
            end
        end
        return false
    end

    local tried, stuck, seen, unseen = 0, {}, {}, {}
    local ALL, KEY = os.getenv("PUI_FOLLOW_ALL"), os.getenv("PUI_FOLLOW_KEY")
    local function view(page, m, where)
        local stage = page.preview
        local function still() stage.touched = nil; stage:Redraw(); later(); look(stage); stage:Redraw(); later(); return look(stage) end
        local function id(s) return m.key .. " " .. name(s) end
        local function twin(s) return s.key and s.key:find("%.[2-9]%.") end -- (one of a row of the same: the first stands for all)
        local function fresh(all)
            local out = {}
            for _, s in ipairs(all) do
                if (ALL or not (seen[id(s)] or twin(s) or quiet(id(s)))) and (not KEY or id(s):find(KEY)) then out[#out + 1] = s end
            end
            return out
        end
        local open, grey = settings(page, m)
        open = fresh(open)
        if #open == 0 and not grey then return end
        local base = still()
        local restless
        local function round(todo, now)
            local left = {}
            for i, s in ipairs(todo) do
                local with = now
                if ns.Previews:Wears(stage.kind, s.key) then
                    stage.touched = s.key
                    stage:Redraw(); later()
                    with = look(stage)
                end
                if i == 1 and not restless then -- (the first of each round, written back as it is: that must look like nothing)
                    pcall(write, page, m, s, U.DeepCopy({ read(page, m, s) })[1])
                    later()
                    local null = drawnOn(stage)
                    if not same(null, with) or not same(look(stage, null), with) then
                        restless = true
                        stuck[#stuck + 1] = where .. " (restless: " .. name(s) .. " written back as it is draws the sample another way)"
                        show(stuck[#stuck], with, null)
                    end
                end
                local ok, yes = pcall(follows, page, m, s, with)
                stage.touched = nil
                if with ~= now then stage:Redraw(); later() end
                if not ok then c.errors[#c.errors + 1] = where .. " " .. name(s) .. ": " .. tostring(yes) end
                if yes then seen[id(s)] = true else left[#left + 1] = s end
                local back = drawnOn(stage)
                if back ~= now then back = look(stage, back) end
                if not same(now, back) then
                    stuck[#stuck + 1] = where .. " " .. name(s)
                    show(stuck[#stuck], now, back)
                end
                now = back
            end
            return left
        end
        tried = tried + #open
        local left = round(open, base)
        -- everything on: the silent ones once more, and what was grey until now
        local kept = {}
        for _ = 1, 2 do -- (what one of them opens can hold another)
            for _, s in ipairs((settings(page, m, true))) do
                local v, on = read(page, m, s), nil
                if s.item.type == "toggle" and v == false then on = true
                elseif v == "" and s.item.type == "input" and s.key and s.key:find("tags%.") then on = "[name] [level]"
                elseif v == "" and s.key and s.key:find("%.ticks$") then on = "50"
                elseif v == 0 and s.key and s.key:find("[tT]hreshold$") then on = s.item.min + (s.item.step or 1)
                elseif (s.item.type == "select" or s.item.type == "style") and OFF[v] or s.item.type == "custom" and v == "" then
                    on = OTHERS[s.item.type](s.item, v, m)[1]
                end
                if on ~= nil then kept[#kept + 1] = { s, v }; pcall(write, page, m, s, on) end
            end
            later()
        end
        local was = {}
        local function new(s) -- (a row of several colours is a setting for each: every one of them has its turn)
            local keys = was[s.item] or {}
            was[s.item] = keys
            if keys[s.key or 1] then return false end
            keys[s.key or 1] = true
            return true
        end
        for _, s in ipairs(open) do new(s) end
        local function opened() -- (what is not grey any more)
            for _, s in ipairs(fresh((settings(page, m)))) do
                if new(s) then left[#left + 1] = s; tried = tried + 1 end
            end
        end
        opened()
        if #left > 0 then left = round(left, still()) end
        -- a colour of one's own counts for one way of colouring: that way, and nothing else (the rounds below change every way at
        -- once, and "one colour" may fall on the round that hides the bar). Asked of every tab: a grey row in a cog is not counted.
        for _, s in ipairs((settings(page, m))) do
            local of = s.item.type == "select" and s.key and s.key:match("^(.+)%.color$")
            if of and not seen[m.key .. " " .. of .. ".fixed"] and read(page, m, s) ~= "fixed"
                and U.GetPath(m.db, C.Page.Path(page, of .. ".fixed")) ~= nil then
                local before = read(page, m, s)
                write(page, m, s, "fixed")
                later()
                local own = {}
                for _, x in ipairs(fresh((settings(page, m)))) do if x.key == of .. ".fixed" then own[#own + 1] = x end end
                if #own > 0 then tried = tried + 1; round(own, still()) end
                write(page, m, s, before)
                later()
            end
        end
        -- some only count for one way of colouring, or one shape: the other ways, one after the other
        for n = 2, 6 do
            local any = false
            for _, s in ipairs((#left > 0 or grey) and settings(page, m) or {}) do
                if s.item.type == "select" and s.key and WAYS[s.key:match("%w+$")] then
                    local v = pick(type(s.item.values) == "function" and s.item.values(m) or s.item.values, nil, 9)[n]
                    if v ~= nil then
                        any, kept[#kept + 1] = true, { s, read(page, m, s) }
                        pcall(write, page, m, s, v)
                    end
                end
            end
            later()
            if any then opened(); left = round(left, still()) end
        end
        -- some count only beside another one: with that one set (a row that is grey without it is one of them)
        for _, rule in ipairs(WITH[m.key] or {}) do
            local path, waits = C.Page.Path(page, rule[2]), grey
            for _, s in ipairs(left) do waits = waits or name(s):find(rule[1]) end
            local before = U.GetPath(m.db, path)
            if waits and before ~= nil and not seen[m.key .. " " .. rule[1]:gsub("[%^%$%%]", "")] then
                U.SetPath(m.db, path, rule[3])
                opened()
                if #left > 0 then left = round(left, still()) end
                U.SetPath(m.db, path, before)
                later()
            end
        end
        for _, st in ipairs(ns.Previews:States(stage.kind) or {}) do
            if #left > 0 then
                stage.states[st.key] = true
                left = round(left, still())
                stage.states[st.key] = nil
            end
        end
        for i = #kept, 1, -1 do pcall(write, page, m, kept[i][1], kept[i][2]) end
        later()
        for _, s in ipairs(left) do
            unseen[id(s)] = unseen[id(s)] or {}
            table.insert(unseen[id(s)], where)
        end
        local back = still()
        if not same(base, back) then
            stuck[#stuck + 1] = where .. " (everything on, and off again)"
            show(stuck[#stuck], base, back)
        end
    end

    local groups = ns.modules.GroupFrames.SIZE_OF
    groups.raid, groups.large = 10, 15 -- (enough players for every setting, and a quarter of the time)

    ---------------------------------------------------------------- every page
    local function list(v) return v == "1" and v or " " .. (v or ""):lower():gsub(",", " ") .. " " end
    local only, but, units = list(os.getenv("PUI_SHOT_FOLLOW")), list(os.getenv("PUI_FOLLOW_BUT")), os.getenv("PUI_SHOT_UNIT")
    for _, m in ipairs(ns.moduleList) do
        local name = " " .. m.key:lower() .. " "
        if not m.placeholder and (only == "1" or only:find(name, 1, true)) and not but:find(name, 1, true) then
            local page = C:Show(m.key)
            page:SetAlpha(1) -- (it fades in)
            later()
            if page.preview then
                for _ = 1, 2 do c.arrange(page); later() end
                local t0, before = os.clock(), tried
                local function tabs(unit)
                    for i, tab in ipairs(#page.tabList > 0 and page.tabList or { {} }) do
                        if not tab.noPreview then
                            if page.tabs then page.tabs.onChange(page.tabs, i); later() end
                            view(page, m, m.key .. (unit and " " .. unit or "") .. (tab.label and " [" .. tab.label .. "]" or ""))
                        end
                    end
                end
                if page.scope then
                    for _, u in ipairs(page.scope.all or page.scope.values) do
                        if not units or units == u.value then page:SelectUnit(u.value); later(); tabs(u.value) end
                    end
                else
                    tabs()
                end
                print(("  %s: %d settings, %.0f s"):format(m.key, tried - before, os.clock() - t0))
            end
        end
    end

    ---------------------------------------------------------------- the report
    local silent = {}
    for id, where in pairs(unseen) do
        if not seen[id] and not quiet(id) then silent[#silent + 1] = ("%s   (%s)"):format(id, where[1]:match("%[(.-)%]") or where[1]) end
    end
    table.sort(silent)
    for _, line in ipairs(stuck) do print("  stuck: " .. line) end
    for _, line in ipairs(silent) do print("  silent: " .. line) end
    print(("follow: %d settings, %d silent, %d stuck, %d errors"):format(tried, #silent, #stuck, #c.errors))
end
return F
