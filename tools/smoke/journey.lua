-- One made-up player from the first login on. Each stage is a login in a fresh Lua: it boots on the settings the stage
-- before saved (PUI_SV), plays, logs out and writes them again (PUI_SV_OUT), as the game does. tools/journey.py runs
-- the stages in order. On top of the harness's stubs a journey has:
--   * timers that run (J.wait), one clock, real frame places and visibility (tools/smoke/geometry.lua)
--   * combat: moving, showing or changing a protected frame, or one a protected frame hangs on, is refused and counted
--     as an error, as ADDON_ACTION_BLOCKED would be
--   * the game's Edit Mode layouts, saved with the settings; a reload that ends the stage's play
local J = {}
local E, Geo, owned, errors, env, RETAIL
local combat, clock, timers, seq = false, 1000, {}, 0
local protected, byName = setmetatable({}, { __mode = "k" }), {}
local W, H = 2133, 1200 -- a 1440p screen at the game's 64 %

function J.Created(f, name, template)
    if type(template) == "string" and template:find("Secure") then protected[f] = true end
    if name then byName[name] = f end
end

-- A frame is protected when made from a secure template, or when a protected one is its child or hangs on it.
local function isProtected(f)
    if protected[f] then return true end
    for p in pairs(protected) do
        local up, n = Geo.parent[p], 0
        while up and n < 30 do if up == f then return true end up, n = Geo.parent[up], n + 1 end
        for _, pt in ipairs(Geo.points[p] or {}) do if pt.rel == f then return true end end
    end
    return false
end

local function visible(f)
    local n = 0
    while f and n < 40 do
        if f == env.UIParent then return true end
        if not owned[f] then return true end
        if rawget(f, "__shown") == false then return false end
        f, n = Geo.parent[f], n + 1
    end
    return true
end

function J.Install(ctx)
    env, Geo, owned, errors, RETAIL = ctx.env, ctx.Geo, ctx.owned, ctx.errors, ctx.retail
    local fm = ctx.frameMethods
    for _, name in ipairs({ "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize", "SetWidth", "SetHeight", "SetScale", "SetParent",
        "Show", "Hide", "SetShown", "SetAttribute", "EnableMouse", "SetFrameStrata", "SetFrameLevel", "RegisterForClicks" }) do
        local old = fm[name] or function() end
        fm[name] = function(self, ...)
            if combat and owned[self] and isProtected(self) then
                errors[#errors + 1] = "blocked in combat: " .. name .. " " .. debug.traceback("", 2):gsub("\n%s*%[C%][^\n]*", ""):gsub("\nstack traceback:", "")
                    :sub(1, 420)
                return
            end
            return old(self, ...)
        end
    end
    local function scaled(f)
        local l, b, w, h = Geo.Rect(f)
        if not l then return nil end
        local s = Geo.EffectiveScale(f)
        return l / s, b / s, w / s, h / s
    end
    fm.GetCenter = function(f) local l, b, w, h = scaled(f); if l then return l + w / 2, b + h / 2 end end
    fm.GetLeft = function(f) return (scaled(f)) end
    fm.GetBottom = function(f) local _, b = scaled(f); return b end
    fm.GetRight = function(f) local l, _, w = scaled(f); return l and l + w end
    fm.GetTop = function(f) local _, b, _, h = scaled(f); return b and b + h end
    fm.GetEffectiveScale = function(f) return Geo.EffectiveScale(f) end
    fm.GetWidth = function(f) local w = rawget(f, "__w"); if w then return w end local _, _, rw = scaled(f); return rw or 0 end
    fm.GetHeight = function(f) local h = rawget(f, "__h"); if h then return h end local _, _, _, rh = scaled(f); return rh or 0 end
    fm.IsVisible = visible
    fm.GetParent = function(f) if f ~= env.UIParent then return Geo.parent[f] or env.UIParent end end
    for _, name in ipairs({ "CreateTexture", "CreateFontString" }) do -- a texture or text is seen with its frame
        local make = fm[name]
        fm[name] = function(self, ...)
            local r = make(self, ...)
            Geo.parent[r] = self
            return r
        end
    end
    rawset(env, "GetTimePreciseSec", function() return clock end)
    fm.IsProtected = function(f) return isProtected(f) end
    local ui = env.CreateFrame("Frame", nil)
    ui.__w, ui.__h = W, H
    rawset(ui, "__w", W); rawset(ui, "__h", H)
    rawset(env, "UIParent", ui)
    Geo.root, Geo.rootW, Geo.rootH = ui, W, H
    rawset(env, "GetTime", function() return clock end)
    rawset(env, "InCombatLockdown", function() return combat end)
    local function add(delay, fn, every, n)
        seq = seq + 1
        local t = { at = clock + (tonumber(delay) or 0), fn = fn, every = every, left = n, id = seq }
        t.Cancel = function(self) self.off = true end
        t.IsCancelled = function(self) return self.off == true end
        timers[#timers + 1] = t
        return t
    end
    rawset(env, "C_Timer", { After = function(d, fn) add(d, fn) end, NewTimer = function(d, fn) return add(d, fn) end,
        NewTicker = function(d, fn, n) return add(d, fn, math.max(d, 0.05), n) end })
    local function deep(t) if type(t) ~= "table" then return t end local o = {} for k, v in pairs(t) do o[k] = deep(v) end return o end
    J.copy = deep
    rawset(env, "CopyTable", deep)
    -- the game reloads only straight from a click, and changing its layout uses the click up (report of 23 Dec)
    rawset(env, "ReloadUI", function()
        assert(not J.clickUsed, "[ADDON_ACTION_BLOCKED] ReloadUI in a click that is used up")
        J.reloaded = (J.reloaded or 0) + 1
    end)
    -- Edit Mode: three presets, then what the player saved (kept in the settings file, as the server keeps it)
    rawset(env, "Enum", setmetatable({ EditModePresetLayoutsMeta = { NumValues = 3 }, EditModeLayoutType = { Preset = 0, Account = 1, Character = 2 },
        EditModeSystem = { ChatFrame = 8, ObjectiveTracker = 12, MicroMenu = 13, Bags = 14, StatusTrackingBar = 15 },
        EditModeObjectiveTrackerSetting = { Height = 0 },
        EditModeStatusTrackingBarSystemIndices = { StatusTrackingBar1 = 1, StatusTrackingBar2 = 2 } }, { __index = env.Enum }))
    local function sys(system, index, rel, settings)
        return { system = system, systemIndex = index, settings = settings or {}, isInDefaultPosition = true,
            anchorInfo = { point = "BOTTOM", relativeTo = rel or "UIParent", relativePoint = "BOTTOM", offsetX = 0, offsetY = 0 } }
    end
    local function systems()
        local rel = RETAIL and "MicroButtonAndBagsBar" or nil
        return { sys(8), sys(12, nil, nil, { { setting = 0, value = 40 } }), sys(13, nil, rel), sys(14, nil, rel), sys(15, 1), sys(15, 2) }
    end
    rawset(env, "EditModePresetLayoutManager", { GetCopyOfPresetLayouts = function()
        return { { layoutIndex = 0, layoutName = "Modern", layoutType = 0, systems = systems() } }
    end })
    J.server = { activeLayout = 4, layouts = { { layoutName = "Mine", layoutType = 1, systems = systems() } } }
    rawset(env, "C_EditMode", { GetLayouts = function() return deep(J.server) end,
        SaveLayouts = function(i) J.clickUsed = true; J.server.layouts = deep(i.layouts) end,
        SetActiveLayout = function(i) J.clickUsed = true; J.server.activeLayout = i end,
        OnLayoutAdded = function(i, on) if on then J.server.activeLayout = i end end })
    if os.getenv("PUI_SERVER") then
        local f = loadfile(os.getenv("PUI_SERVER"))
        if f then J.server = f() end
    end
    -- the game's own settings are kept from login to login too
    J.server.cvars = J.server.cvars or {}
    local CV = env.C_CVar
    CV.GetCVar = function(k) return J.server.cvars[k] or "1" end
    CV.GetCVarBool = function(k) return (J.server.cvars[k] or "1") ~= "0" end
    CV.SetCVar = function(k, v)
        if combat and k:find("^nameplate") then errors[#errors + 1] = "blocked in combat: SetCVar " .. k return end
        J.server.cvars[k] = tostring(v == true and "1" or v == false and "0" or v)
        return true
    end
    rawset(env, "GetCVar", CV.GetCVar); rawset(env, "GetCVarBool", CV.GetCVarBool); rawset(env, "SetCVar", CV.SetCVar)
    -- values the stubs leave open
    env.C_CurrencyInfo.GetBackpackCurrencyInfo = function(i)
        if i == 1 then return { name = "Valorstones", quantity = 1250, iconFileID = 5868902, currencyTypesID = 3008 } end
    end
    rawset(env, "GetGameTime", function() return 20, 15 end)
    -- what the player wears: a helmet and a sword, each with its own level and stats
    local GEAR = { [1] = 9001, [16] = 9002 }
    rawset(env, "GetInventoryItemID", function(unit, slot) return unit == "player" and GEAR[slot] or nil end)
    rawset(env, "GetInventoryItemLink", function(unit, slot)
        local id = unit == "player" and GEAR[slot]
        return id and ("|cffa335ee|Hitem:%d::::::::80:::::|h[Item %d]|h|r"):format(id, id) or nil
    end)
    env.C_Item = setmetatable({ GetItemInfoInstant = function(id) return id, "Armor", "Plate", "INVTYPE_HEAD", 1, 4, 4 end }, { __index = env.C_Item })
    rawset(env, "BreakUpLargeNumbers", function(v) return tostring(v) end)
    env.C_MythicPlus.GetOwnedKeystoneChallengeMapID = function() return 499 end
    env.C_MythicPlus.GetOwnedKeystoneLevel = function() return 10 end
    env.C_ChallengeMode.GetMapUIInfo = function(id) return "Priory of the Sacred Flame", id, 1950, 525134, 5912547 end
    J.spec = tonumber(os.getenv("PUI_SPEC")) or 1
    if RETAIL then
        env.C_SpecializationInfo.GetSpecialization = function() return J.spec end
        env.C_SpecializationInfo.GetSpecializationInfo = function(i) return 100 + i, "Spec" .. i, "", 0 end
    end
end

-- Lets time pass: timers run in the order they are due.
function J.wait(seconds)
    local stop, guard = clock + seconds, 0
    while guard < 20000 do
        guard = guard + 1
        local best
        for i, t in ipairs(timers) do
            if not t.off and t.at <= stop and (not best or t.at < timers[best].at or (t.at == timers[best].at and t.id < timers[best].id)) then best = i end
        end
        if not best then break end
        local t = timers[best]
        clock = math.max(clock, t.at)
        if t.every and (not t.left or t.left > 1) then
            t.at = t.at + t.every
            if t.left then t.left = t.left - 1 end
        else
            table.remove(timers, best)
        end
        local ok, e = pcall(t.fn, t)
        if not ok then errors[#errors + 1] = "timer: " .. tostring(e) end
    end
    clock = stop
end

---------------------------------------------------------------- saving, as the game writes SavedVariables
local function write(v, out, where)
    local t = type(v)
    if t == "string" then out[#out + 1] = ("%q"):format(v)
    elseif t == "number" then out[#out + 1] = v ~= v and "0/0" or (v == math.huge and "math.huge" or ("%.17g"):format(v))
    elseif t == "boolean" then out[#out + 1] = tostring(v)
    elseif t == "table" then
        assert(getmetatable(v) == nil, "a stub or an object was saved: " .. where)
        out[#out + 1] = "{"
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) if type(a) == type(b) then return a < b end return type(a) == "number" end)
        for _, k in ipairs(keys) do
            assert(type(k) == "string" or type(k) == "number", "a " .. type(k) .. " key was saved in " .. where)
            out[#out + 1] = "["; write(k, out, where); out[#out + 1] = "]="; write(v[k], out, where .. "/" .. k); out[#out + 1] = ",\n"
        end
        out[#out + 1] = "}"
    else error("a " .. t .. " was saved: " .. where) end
end
local SAVED = { "PhoenixUIDB", "PhoenixUIBugsDB" }
local function save(path)
    local f = assert(io.open(path, "w"))
    for _, name in ipairs(SAVED) do
        local v = rawget(env, name)
        if v ~= nil then
            local out = {}
            local ok, e = pcall(write, v, out, name)
            if not ok then errors[#errors + 1] = name .. ": " .. tostring(e) end
            f:write(name, " = ", ok and table.concat(out) or "nil", "\n")
        end
    end
    f:close()
end
local function saveServer(path)
    local out = {}
    write(J.server, out, "the server")
    local f = assert(io.open(path, "w")); f:write("return ", table.concat(out)); f:close()
end

---------------------------------------------------------------- the player
local STAGES = {}
local ns, fire, slashes

local function step(label, fn)
    local ok, e = pcall(fn)
    if not ok then errors[#errors + 1] = label .. ": " .. tostring(e) end
end
local function place(key)
    local e = ns.modules.Movers:GetEntry(key)
    assert(e, "no box for " .. key)
    local x, y, w, h = ns.modules.Movers.CenterOf(e.target)
    assert(x, key .. " has no place")
    return x, y, w, h
end
local function near(a, b, what) assert(math.abs(a - b) <= 1.5, ("%s: %.1f, not %.1f"):format(what, a, b)) end

-- Every event Phoenix listens to, with a plain unit; the way a busy fight looks to an addon.
local function storm(rounds)
    local seen, list = {}, {}
    for _, f in ipairs(J.frames) do for ev, on in pairs(rawget(f, "__events") or {}) do
        if on and not seen[ev] and not ev:find("^PLAYER_LOG") and not ev:find("^ADDON_LOADED") and not ev:find("^PLAYER_REGEN")
            and not ev:find("ENTERING_WORLD") then seen[ev] = true; list[#list + 1] = ev end
    end end
    table.sort(list)
    for _ = 1, rounds do
        for _, ev in ipairs(list) do fire(ev, "player"); fire(ev, "target") end
        for f, s in pairs(J.scripts) do
            if s.OnUpdate and visible(f) then
                local ok, e = pcall(s.OnUpdate, f, 0.1)
                if not ok then errors[#errors + 1] = "OnUpdate: " .. tostring(e) end
            end
        end
        J.wait(0.5)
    end
    return #list
end
local function fight(rounds)
    combat = true
    fire("PLAYER_REGEN_DISABLED")
    local n = storm(rounds)
    combat = false
    fire("PLAYER_REGEN_ENABLED")
    J.wait(1)
    return n
end
local function play(spec)
    J.spec = spec
    fire("ACTIVE_PLAYER_SPECIALIZATION_CHANGED")
    J.wait(1)
end

-- 1. The first login: the setup opens by itself, is walked to the end, and Finish makes the game layout and reloads.
function STAGES.install()
    step("setup opens", function()
        J.wait(5)
        slashes.pui("install")
        local I = ns.Config.Installer
        assert(ns.DB.fresh, "a new player is not seen as new")
        for i = 1, #I.STEPS do assert(I.index == i, "setup stuck on step " .. I.index); if i < #I.STEPS then I:Go(i + 1); J.wait(0.5) end end
        assert(I.gameLayout, "the game layout is not offered")
        I:Finish(false)
        assert(not J.reloaded, "Finish reloaded with a click that is used up")
        J.clickUsed = false
        ns.Widgets:AskReload().go.onClick()
        assert(J.reloaded == 1, "the reload button did nothing")
        assert(#J.server.layouts == 2 and J.server.layouts[J.server.activeLayout - 3].layoutName == "Phoenix UI", "no Phoenix game layout")
        assert(ns.DB.sv.global.ui.setupDone, "the setup would come back")
    end)
end

-- 2. Arranging: two frames attached, one dragged with undo, then a second specialization, then a fight.
function STAGES.arrange()
    local Mv = ns.modules.Movers
    J.wait(3)
    step("no setup again", function() assert(ns.DB.sv.global.ui.setupDone and not (J.reloaded), "the setup came back after the reload") end)
    step("a module is on while it starts", function()
        -- (until 22 Dec 2026 IsEnabled() was false inside OnEnable: about 70 parts stayed off at every login)
        for _, m in ipairs(ns.moduleList) do if not m.placeholder and m:ShouldEnable() then assert(m:IsEnabled(), m.key .. " is off") end end
        local D = ns.modules.DamageMeter
        assert(D.db.engine ~= "phoenix" or not D:MeterAvailable() or J.server.cvars.damageMeterEnabled == "0", "both damage meters are on")
        local m = ns:NewModule("JourneyProbe", { label = "MOVERS", defaults = { enabled = true } })
        m.OnEnable = function(self) self.sawOn = self:IsEnabled() end
        m:Enable()
        assert(m.sawOn, "a module hears that it is off while it starts")
        m:Disable()
        for i = #ns.moduleList, 1, -1 do if ns.moduleList[i] == m then table.remove(ns.moduleList, i) end end
        ns.modules.JourneyProbe = nil
    end)
    step("arrange", function()
        slashes.pui("layout"); J.wait(0.5)
        assert(Mv:IsUnlocked(), "Layout mode did not open")
        local px, py = place("uf.player")
        assert(Mv:SetLink("uf.target", "uf.player"), "could not attach")
        local tx, ty = place("uf.target")
        Mv.Nudge(Mv:GetEntry("uf.player"), -40, 60); J.wait(2)
        local nx, ny = place("uf.player")
        near(nx, px - 40, "player x"); near(ny, py + 60, "player y")
        local fx, fy = place("uf.target")
        near(fx, tx - 40, "target follows x"); near(fy, ty + 60, "target follows y")
        Mv:Undo(); J.wait(2)
        near((place("uf.player")), px, "undo"); near((place("uf.target")), tx, "undo brings the target back")
        Mv:Redo(); J.wait(2)
        near((place("uf.target")), tx - 40, "redo")
        Mv:SetUnlocked(false)
    end)
    if RETAIL then step("a second specialization", function()
        assert(ns.DB:SetSpecOwn("UnitFrames", true) and ns.DB:SetSpecOwn("ActionBars", true), "not marked")
        local x, y = place("uf.player")
        play(2)
        near((place("uf.player")), x, "nothing changed yet")
        ns.DB:Set(ns.modules.UnitFrames, "units.player.width", 300)
        ns.DB:Set(ns.modules.ActionBars, "bars.bar2.enabled", false)
        Mv.SetPosition(Mv:GetEntry("uf.player"), "CENTER", -500, -100); J.wait(1)
        play(1)
        local bx, by, w = place("uf.player")
        near(bx, x, "back in 1: x"); near(by, y, "back in 1: y")
        assert(w ~= 300, "specialization 1 took the width of 2")
        assert(ns.modules.ActionBars.db.bars.bar2.enabled, "specialization 1 lost bar 2")
        play(2)
        local _, _, w2 = place("uf.player")
        near(w2, 300, "back in 2: width")
    end) end
    step("the fight checks work", function()
        -- the journey itself: a protected frame moved in combat has to be caught
        local f, n = ns.modules.Movers:GetEntry("uf.player").target, #errors
        combat = true; f:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0); combat = false
        assert(#errors == n + 1, "a protected frame moved in combat was not caught")
        errors[#errors] = nil
        local count = 0
        for _ in pairs(protected) do count = count + 1 end
        assert(count > 40, "only " .. count .. " protected frames")
    end)
    step("a fight", function() J.events = fight(3); assert(J.events > 150, "only " .. J.events .. " events") end)
    step("combat ends clean", function() J.wait(5) end)
end

-- 3. Back again: all of it is still there. Then modules off and on, an export into a second profile, and back.
function STAGES.back()
    local Mv = ns.modules.Movers
    J.wait(3)
    step("what was saved", function()
        assert(Mv.LinkTarget("uf.target") and Mv.LinkTarget("uf.target").key == "uf.player", "the attachment is gone")
        if RETAIL then
            local _, _, w = place("uf.player")
            near(w, 300, "width of specialization 2 after a login")
            assert(not ns.modules.ActionBars.db.bars.bar2.enabled, "bar 2 came back")
            play(1); assert(ns.modules.ActionBars.db.bars.bar2.enabled, "specialization 1 after a login"); play(2)
        end
    end)
    step("every page", function()
        slashes.pui("")
        for _, g in ipairs(ns.Config:Groups()) do for _, key in ipairs(g.entries) do ns.Config:Show(key); J.wait(0.1) end end
        ns.Config:Toggle()
    end)
    step("modules off and on", function()
        for _, m in ipairs(ns.moduleList) do
            if not m.locked and not m.hidden and m:IsEnabled() then
                ns:SetModuleEnabled(m.key, false); J.wait(0.2)
                ns:SetModuleEnabled(m.key, true); J.wait(0.2)
            end
        end
    end)
    step("a second profile", function()
        local was = ns.DB:GetProfileName()
        local x, y = place("uf.player")
        assert(ns.DB:NewProfile("Raid", was)); ns.DB:SetProfile("Raid"); J.wait(1)
        local cx, cy = place("uf.player")
        near(cx, x, "the copy looks the same"); near(cy, y, "the copy looks the same")
        Mv.SetPosition(Mv:GetEntry("uf.player"), "CENTER", 0, 0); J.wait(1)
        ns.DB:SetProfile(was); J.wait(1)
        near((place("uf.player")), x, "the first profile kept its place")
    end)
    step("the game layout and back", function()
        assert(ns.EditMode:LeavePhoenixLayout(), "could not go back")
        assert(J.server.layouts[J.server.activeLayout - 3].layoutName == "Mine", "not the player's own layout")
        assert(ns.EditMode:UsePhoenixLayout() and #J.server.layouts == 2, "a second Phoenix layout was made")
    end)
    step("another fight", function() fight(2) end)
end

-- 4. Every setting the window lets a player change in a fight, changed in a fight, with the module drawn before and after.
function STAGES.fiddle()
    J.wait(3)
    slashes.pui(""); ns.Config:Toggle()
    local n = 0
    local function value(item, m, key)
        local now = ns.DB:Get(m, key)
        if item.type == "toggle" then return not now end
        if item.type == "range" and type(now) == "number" and type(item.min) == "number" then return now == item.max and item.min or item.max end
    end
    local function change(m, item)
        local locked = item.combat or item.reload
        if type(item.key) ~= "string" or locked or item.set or item.key == "enabled" then return end
        local keys = { item.key }
        if item.key:find("@", 1, true) then
            keys = {}
            for _, row in ipairs(ns.options[m.key]) do
                if row.type == "scope" then
                    for i, v in ipairs(type(row.values) == "function" and row.values(m) or row.values) do
                        if i <= 3 then keys[#keys + 1] = (item.key:gsub("@", v.value)) end -- three frames stand for the rest
                    end
                    break
                end
            end
        end
        for _, key in ipairs(keys) do
            local was, new = ns.DB:Get(m, key), value(item, m, key)
            if new ~= nil then
                local before = #errors
                combat = true; fire("PLAYER_REGEN_DISABLED")
                step("set in combat " .. m.key .. "." .. key, function() ns.DB:Set(m, key, new); J.wait(0.4) end)
                combat = false; fire("PLAYER_REGEN_ENABLED"); J.wait(0.4)
                for i = #errors, before + 1, -1 do errors[i] = m.key .. "." .. key .. ": " .. errors[i] end
                ns.DB:Set(m, key, was); J.wait(0.4)
                n = n + 1
            end
        end
    end
    for _, m in ipairs(ns.moduleList) do
        if m:IsEnabled() then
            for _, item in ipairs(ns.options[m.key] or {}) do
                change(m, item)
                for _, sub in ipairs(item.cog or {}) do change(m, sub) end
            end
        end
    end
    print("settings changed in combat: " .. n)
end

-- 5. Leaving: every module off, Restore the game. What Phoenix changed in the game is back.
function STAGES.leave()
    J.wait(3)
    step("leave", function()
        for _, m in ipairs(ns.moduleList) do if not m.locked then ns:SetModuleEnabled(m.key, false); J.wait(0.2) end end
        ns.Combat.RestoreCVars(); J.wait(1)
        local left = {}
        for k, v in pairs(J.server.cvars) do if v ~= "1" then left[#left + 1] = k .. "=" .. v end end
        table.sort(left)
        assert(#left == 0, "game settings left changed: " .. table.concat(left, ", "))
        assert(ns.EditMode:LeavePhoenixLayout())
    end)
end
-- 6. The login after that: modules that go only with a reload are gone too.
function STAGES.gone()
    J.wait(3)
    step("gone", function()
        local names = {}
        for name, f in pairs(byName) do
            if name:find("^Phoenix") and visible(f) and Geo.Rect(f) and not name:find("Options") then names[#names + 1] = name end
        end
        table.sort(names)
        assert(#names == 0, "still on screen: " .. table.concat(names, ", "))
    end)
end

-- The themes on the Appearance page: rested on, put on and undone, with the window seen through the whole fade.
local function animate(seconds)
    for _ = 1, seconds / 0.05 do
        J.wait(0.05)
        for f, s in pairs(J.scripts) do if s.OnUpdate and visible(f) then s.OnUpdate(f, 0.05) end end
    end
end
local function tryThemes()
    local C, T = ns.Config, ns.Theme
    C:Toggle()
    local page = C:Show("appearance")
    animate(1)
    local cards
    for _, r in ipairs(page.rows) do if r.control and r.control.cards then cards = r.control.cards end end
    assert(cards and #cards == 6, "no theme cards")
    -- what the window wears, read from the colours its own painters ask for
    local color, asked = T.Color, {}
    T.Color = function(self, token) local r, g, b, a = color(self, token); if token == "accent.primary" then asked[r] = true end return r, g, b, a end
    local function worn(seconds) asked = {}; animate(seconds); local n = 0; for _ in pairs(asked) do n = n + 1 end return n end
    local home = T.tokens["accent.primary"][1]
    assert(#ns.Skin:Within(C.frame) > 40, "the window's parts are not found: " .. #ns.Skin:Within(C.frame))
    for _, c in ipairs(cards) do
        local set = T:TokensFor(c.theme.general.preset)["accent.primary"][1]
        J.scripts[c].OnEnter(c)
        local steps = worn(1)
        if set ~= home then
            assert(steps > 5, c.theme.key .. " did not fade in: " .. steps .. " steps")
            assert(C.Fade:Showing()["accent.primary"][1] == set, c.theme.key .. " is not shown while the mouse rests on it")
        end
        assert(T.tokens["accent.primary"][1] == home, "looking at " .. c.theme.key .. " put it on")
        asked = {}
        J.scripts[c].OnClick(c)
        animate(1)
        assert(C:CurrentTheme() == c.theme.key and T.tokens["accent.primary"][1] == set, c.theme.key .. " was not put on")
        J.scripts[c].OnLeave(c)
        animate(1)
        assert(C.Fade:Showing() == nil, c.theme.key .. ": the window did not settle")
        asked = {}; C:UndoPreset(); animate(1)
        assert(T.tokens["accent.primary"][1] == home and C.Fade:Showing() == nil, c.theme.key .. " was not undone")
    end
    T.Color = color
    C:Toggle()
end

-- A login where nothing is touched: tools/journey.py checks that it saves what it loaded.
function STAGES.idle() J.wait(30) end
-- The same with every page looked at: looking is not changing.
function STAGES.look()
    J.wait(3)
    step("look at every page", function()
        slashes.pui("")
        for _, g in ipairs(ns.Config:Groups()) do for _, key in ipairs(g.entries) do ns.Config:Show(key); J.wait(0.1) end end
        ns.Config:Toggle()
    end)
    step("look at every theme", tryThemes)
end

function J.Run(stage, ctx)
    ns, fire, slashes, J.scripts, J.frames = ctx.ns, ctx.fire, ctx.slashes, ctx.scripts, ctx.frames
    ctx.libs.LibEditMode.GetActiveLayoutName = function()
        local i = J.server.activeLayout - 3
        return i > 0 and J.server.layouts[i] and J.server.layouts[i].layoutName or "Modern"
    end
    assert(STAGES[stage], "no stage " .. stage)()
    fire("PLAYER_LOGOUT")
    if os.getenv("PUI_SV_OUT") then save(os.getenv("PUI_SV_OUT")) end
    if os.getenv("PUI_SERVER") then saveServer(os.getenv("PUI_SERVER")) end
end
return J
