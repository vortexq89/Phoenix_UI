--[[ The game's own aura container (Blizzard_AuraContainer) at work offline. Its slots, filters, checks and buttons are the
    client's code, read from the pinned UI source; only what the client does in C is stood in for here: auras on units,
    durations, the wall between the game's part of a frame and ours, and the ban on aura buttons while auras are secret.

    local W = dofile("tools/smoke/aura_container.lua")(ADDONS)   ADDONS: …/Interface/AddOns of one of the reference checkouts
    W.CreateFrame(kind, name, parent, template)    a strict widget; an "AuraContainer" with the template is the game's
    W.auras[unit] = { { auraInstanceID =, spellId =, name =, icon =, isHelpful =, mine =, duration =, expirationTime =,
                        applications =, flags = { RAID = true } }, … }
    W.Update(unit, info)       the game says that auras of a unit changed (UNIT_AURA; info nil = all of them)
    W.Tick(seconds)            time goes on, and what the game does on the next frame
    W.secret = true            a fight: whoever touches an aura button gets an error
    W.now, W.errors            the clock; errors in our callbacks (the game passes them to its error handler)
    W.heard                    { widget, script }: every script of ours on one of its widgets
    W.G                        the globals the container's code sees
    W.state(widget)            what became of a widget: shown, alpha, texture, text, color, level, points, duration, plays … ]]
return function(ADDONS)
    local W = { auras = {}, secret = false, now = 1000, errors = {}, heard = {} }
    local state = setmetatable({}, { __mode = "k" }) -- widget -> its insides
    local private = setmetatable({}, { __mode = "k" }) -- a container or aura button as we see it -> as the game sees it
    local public = setmetatable({}, { __mode = "k" })
    local inside = 0 -- the game's own code is running
    local containers = {}
    function W.state(o) return state[public[o] or o] end

    ---------------------------------------------------------------- widgets
    local methods = {} -- those that do something here; every other method of the client's widgets does nothing
    local DOC = ADDONS .. "/Blizzard_APIDocumentationGenerated/"
    for _, file in ipairs({ "SimpleFrameScriptObject", "SimpleObject", "SimpleScriptRegion", "SimpleScriptRegionResizing", "SimpleRegion",
        "SimpleFrame", "SimpleButton", "SimpleTexture", "SimpleTextureBase", "SimpleMaskTexture", "SimpleFontString", "SimpleStatusBar", "SimpleAnim",
        "SimpleAnimGroup", "SimpleAnimAlpha", "FrameAPICooldown" }) do
        local f = assert(io.open(DOC .. file .. (file:find("^Simple") and "API" or "") .. "Documentation.lua"), file)
        for name in f:read("*a"):gmatch('Name = "(%u%w+)",%s+Type = "Function"') do methods[name] = function() end end
        f:close()
    end
    local function up(o) return state[o] and state[o].parent end
    local function allowed(o, k)
        if W.secret and inside == 0 and state[o].banned then error(("calling '%s' on a forbidden object"):format(k), 3) end
    end
    local mt = { __index = function(_, k)
        local fn = methods[k]
        return fn and function(self, ...)
            allowed(self, k)
            return fn(self, ...)
        end
    end }
    local function widget(kind, parent)
        local o = setmetatable({}, mt)
        local over = up and parent and state[parent]
        state[o] = { kind = kind, parent = parent, shown = true, alpha = 1, points = {}, level = over and over.level + 1 or 1, plays = 0 }
        return o
    end
    local function set(k) return function(o, v) state[o][k] = v end end
    methods.GetParent = up
    methods.GetObjectType = function(o) return state[o].kind end
    methods.IsObjectType = function(o, kind)
        local k = state[o].kind
        local region = k == "Texture" or k == "FontString" or k == "MaskTexture"
        return k == kind or kind == "Region" and k ~= "AnimationGroup" and k ~= "Alpha" or kind == "Animation" and k == "Alpha"
            or kind == "Frame" and not region
    end
    methods.IsForbidden = function() return false end
    methods.IsProtected = function() return false, false end
    methods.GetDebugName = function(o) return state[o].kind end
    methods.Show = function(o) state[o].shown = true end
    methods.Hide = function(o) state[o].shown = false end
    methods.SetShown = function(o, on)
        -- (an aura is there or not by a secret, which the game must not tell to a script of ours)
        if inside > 0 and state[o].kind == "AuraButton" and (state[o].OnShow or state[o].OnHide) then
            error("Button:SetShown(): Cannot be called with secrets due to existing script handlers.", 0)
        end
        state[o].shown = on and true or false
    end
    methods.HookScript = function(o, script, fn) state[o][script] = fn; W.heard[#W.heard + 1] = { o, script } end
    methods.SetScript = methods.HookScript
    methods.HasAnyForbiddenAspects = function(o)
        while o do if state[o].kind == "AuraButton" then return true end o = up(o) end
        return false
    end
    methods.IsShown = function(o) return state[o].shown end
    methods.IsVisible = function(o)
        while o and state[o] do if not state[o].shown then return false end o = up(o) end
        return true
    end
    methods.SetAlpha, methods.SetFrameLevel, methods.SetTexture, methods.SetText = set("alpha"), set("level"), set("texture"), set("text")
    methods.EnableMouse, methods.SetMouseClickEnabled, methods.SetDesaturated = set("mouse"), set("clicks"), set("grey")
    methods.GetFrameLevel = function(o) return state[o].level end
    methods.GetTexture = function(o) return state[o].texture end
    methods.GetText = function(o) return state[o].text end
    methods.SetVertexColor = function(o, ...) state[o].color = { ... } end
    methods.SetStatusBarColor = methods.SetVertexColor
    methods.GetVertexColor = function(o) return unpack(state[o].color or { 1, 1, 1, 1 }) end
    methods.SetSize = function(o, w, h) state[o].w, state[o].h = w, h end
    methods.GetWidth = function(o) return state[o].w or 0 end
    methods.GetHeight = function(o) return state[o].h or 0 end
    methods.GetEffectiveScale = function() return 1 end
    methods.GetNumPoints = function(o) return #state[o].points end
    methods.ClearAllPoints = function(o) state[o].points = {} end
    methods.SetPoint = function(o, ...) table.insert(state[o].points, { ... }) end
    methods.SetAllPoints = function(o, to) state[o].points = { { "ALL", to or up(o) } } end
    methods.GetFont = function() return "font", 12, "" end
    methods.CreateTexture = function(o) return widget("Texture", o) end
    methods.CreateMaskTexture = function(o) return widget("MaskTexture", o) end
    methods.CreateFontString = function(o) return widget("FontString", o) end
    methods.IsObjectLoaded = function() return true end
    methods.SetStatusBarTexture = function(o, file) state[o].bar = state[o].bar or widget("Texture", o); state[o].bar:SetTexture(file) end
    methods.GetStatusBarTexture = function(o) return state[o].bar end
    methods.SetValue, methods.SetHideCountdownNumbers, methods.SetDrawSwipe = set("value"), set("noNumbers"), set("swipe")
    methods.SetMinMaxValues = function(o, a, b) state[o].min, state[o].max = a, b end
    methods.SetTimerDuration = function(o, duration, _, direction) state[o].duration, state[o].direction = duration, direction end
    methods.SetCooldownFromDurationObject = function(o, duration, clear)
        if not duration:IsZero() then state[o].duration = duration elseif clear then state[o].duration = nil end
    end
    methods.Clear = function(o) state[o].duration = nil end
    methods.CreateAnimationGroup = function(o)
        local g = widget("AnimationGroup", o)
        state[g].list = {}
        return g
    end
    methods.CreateAnimation = function(o, kind)
        local a = widget(kind, o)
        table.insert(state[o].list, a)
        return a
    end
    methods.GetAnimations = function(o) return unpack(state[o].list) end
    methods.GetTarget = function(o) return up(up(o)) end
    methods.Play = function(o) state[o].plays, state[o].playing = state[o].plays + 1, true end
    methods.Stop = function(o) state[o].playing = false end
    methods.RegisterEvent = function(o, ev) state[o].events = state[o].events or {}; state[o].events[ev] = true end
    methods.RegisterUnitEvent = function(o, ev, ...)
        state[o].events = state[o].events or {}
        state[o].events[ev] = {}
        for _, unit in ipairs({ ... }) do state[o].events[ev][unit] = true end
    end
    methods.UnregisterEvent = function(o, ev) if state[o].events then state[o].events[ev] = nil end end
    methods.SetOnUpdateMode = set("update")
    methods.GetInheritableForbiddenAspects = function() return 0 end
    methods.AddAccessRestrictions = function(o) state[o].banned = true end

    ---------------------------------------------------------------- the client's functions
    local function copy(v)
        if type(v) ~= "table" or getmetatable(v) then return v end -- (a frame, another object of the client)
        local out = {}
        for k, x in pairs(v) do out[copy(k)] = copy(x) end
        return out
    end
    local function soft() return setmetatable({}, { __index = function() return function() end end }) end
    local numbers = 0
    local enum = setmetatable({}, { __index = function(t, kind)
        local e = setmetatable({}, { __index = function(e, k) numbers = numbers + 1; rawset(e, k, numbers); return numbers end })
        rawset(t, kind, e)
        return e
    end })
    local G = {}
    W.G, G._G = G, G
    for _, k in ipairs({ "type", "assert", "error", "pairs", "ipairs", "next", "select", "tostring", "tonumber", "unpack", "rawget",
        "rawset", "setmetatable", "getmetatable", "math", "pcall", "print" }) do G[k] = _G[k] end
    G.string = setmetatable({ join = function(sep, ...) return table.concat({ ... }, sep) end,
        split = function(seps, s)
            local out = {}
            for part in (s .. seps:sub(1, 1)):gmatch("([^" .. seps:gsub("|", "%%|") .. "]*)[" .. seps:gsub("|", "%%|") .. "]") do out[#out + 1] = part end
            return unpack(out)
        end }, { __index = string })
    G.strsplit = G.string.split
    for _, kind in ipairs({ "MAGIC", "CURSE", "DISEASE", "POISON", "BLEED", "NONE" }) do
        G["DEBUFF_TYPE_" .. kind .. "_COLOR"] = { GetRGBA = function() return 1, 0, 0, 1 end }
    end
    G.table = setmetatable({ create = function() return {} end,
        keys = function(t) local out = {} for k in pairs(t) do out[#out + 1] = k end return out end,
        contains = function(t, v) for _, x in pairs(t) do if x == v then return true end end return false end,
        removevalue = function(t, v) for i, x in ipairs(t) do if x == v then return table.remove(t, i) end end end }, { __index = table })
    G.tInsert, G.tRemove, G.tinsert, G.tremove, G.wipe = table.insert, table.remove, table.insert, table.remove,
        function(t) for k in pairs(t) do t[k] = nil end return t end
    local function bits(op) return function(a, b)
        local out, at = 0, 1
        while a > 0 or b > 0 do
            local x, y = a % 2, b % 2
            if op(x, y) then out = out + at end
            a, b, at = (a - x) / 2, (b - y) / 2, at * 2
        end
        return out
    end end
    local band, bor = bits(function(x, y) return x + y == 2 end), bits(function(x, y) return x + y > 0 end)
    G.bit = { band = band, bor = function(a, ...) for _, b in ipairs({ ... }) do a = bor(a, b) end return a end,
        lshift = function(a, n) return a * 2 ^ n end, bnot = function(a) return 2 ^ 32 - 1 - a end }
    G.Mixin = function(o, ...)
        for _, m in ipairs({ ... }) do for k, v in pairs(m) do o[k] = v end end
        return o
    end
    G.CreateFromMixins = function(...) return G.Mixin({}, ...) end
    G.mapvalues = function(fn, ...) for i = 1, select("#", ...) do fn((select(i, ...))) end end
    G.securecopy, G.secretwrap, G.secretunwrap, G.settablesecurity = copy, function(...) return ... end, function(...) return ... end, function() end
    G.CreateSecureDelegate = function(fn) return fn end
    G.GetGlobalEnvironment = function() return G end
    G.SwapToGlobalEnvironment = function() end
    G.issecure, G.IsLoggedIn = function() return true end, function() return true end
    G.GetTime = function() return W.now end
    G.CreateCounter = function() local n = 0 return function() n = n + 1; return n end end
    G.geterrorhandler = function() return function(e) table.insert(W.errors, tostring(e)) end end
    G.SetErrorCallstackHeight, G.GetCallstackHeight = function() end, function() return 1 end
    G.Enum = enum
    G.INVSLOT_MAINHAND, G.INVSLOT_OFFHAND, G.INVSLOT_RANGED = 16, 17, 18
    G.SECONDS_PER_MIN, G.SECONDS_PER_HOUR, G.SECONDS_PER_DAY = 60, 3600, 86400
    G.QUESTION_MARK_ICON = "?"
    G.C_StringUtil = { CreateSecondsFormatter = soft }
    G.C_CurveUtil = { CreateCurve = soft }
    G.CVarCallbackRegistry, G.EventRegistry, G.PrivateAurasTooltipMixin = soft(), soft(), {}
    G.C_AuraContainerUtil = setmetatable({ -- (its defaults: AuraContainerUtilDocumentation.lua)
        ProcessCustomAuraButtonDispelTypeTextureOptions = function(o)
            if o.showWhenHarmful == nil then o.showWhenHarmful = true end
            return o
        end,
        ProcessCustomAuraButtonApplicationBarOptions = function(o) o.minApplications = o.minApplications or 0; return o end,
    }, { __index = function() return function(o) return o or {} end end })
    G.C_FunctionContainers = { CreateCallback = function(fn) return fn end }
    G.C_DurationUtil = { CreateDurationTextBinding = function() -- who writes the time on a text
        local writer, text = nil, nil
        local function note() if text then state[text].writer = writer end end
        return setmetatable({ SetFormatter = function(_, f) writer = f; note() end, SetFontString = function(_, t) text = public[t] or t; note() end },
            { __index = function() return function() end end })
    end, CreateDuration = function()
        return { SetTimeFromEnd = function(d, ends, whole) d.ends, d.whole = ends, whole end,
            SetTimeSpan = function(d) d.ends, d.whole = nil, nil end, IsZero = function(d) return d.ends == nil end }
    end }
    local signals = {}
    G.C_Timer = { NewTimedSignalMap = function(fn)
        return { SignalAt = function(_, key, at) signals[key] = { at = at, fn = fn } end, CancelSignal = function(_, key) signals[key] = nil end }
    end }
    G.C_Secrets = { GetSpellAuraSecrecy = function() return enum.SecrecyLevel.Contextual end }
    G.UnitIsPlayerControlledOrGroupMember = function(unit) return not unit:find("target") and not unit:find("boss") and not unit:find("nameplate") end
    G.UnitCanAssist = function(_, unit) return G.UnitIsPlayerControlledOrGroupMember(unit) end
    G.UnitIsUnit = function(a, b) return a == b end
    G.UnitAffectingCombat = function() return W.secret end

    -- auras
    local function passes(aura, filter)
        for word in filter:gmatch("[^| ]+") do
            local no = word:sub(1, 1) == "!"
            if no then word = word:sub(2) end
            local yes
            if word == "HELPFUL" then yes = aura.isHelpful elseif word == "HARMFUL" then yes = not aura.isHelpful
            elseif word == "INCLUDE_NAME_PLATE_ONLY" then yes = true
            elseif word == "PLAYER" then yes = aura.mine else yes = aura.flags and aura.flags[word] end
            if (yes and true or false) == no then return false end
        end
        return true
    end
    local function find(unit, id) for _, a in ipairs(W.auras[unit] or {}) do if a.auraInstanceID == id then return a end end end
    G.C_UnitAuras = {
        GetUnitAuraInstanceIDs = function(unit, filter)
            local out = {}
            for _, a in ipairs(W.auras[unit] or {}) do if passes(a, filter) then out[#out + 1] = a.auraInstanceID end end
            return out
        end,
        GetAuraDataByAuraInstanceID = function(unit, id)
            local a = copy(find(unit, id))
            if a then a.isHarmful, a.applications, a.sourceUnit = not a.isHelpful, a.applications or 0, a.mine and "player" or "party2" end
            return a
        end,
        IsAuraFilteredOutByInstanceID = function(unit, id, filter) local a = find(unit, id) return not (a and passes(a, filter)) end,
        GetAuraCasterGUID = function() return "Player-1-0001" end,
        GetRefreshCarryOverDuration = function(unit, id) local a = find(unit, id) return a and (a.duration or 0) * 0.3 end,
        GetAuraDispelTypeColor = function(unit, id) return { GetRGBA = function() return find(unit, id).dispelName, 1, 1, 1 end } end,
    }
    G.C_UnitAurasPrivate = { AddPrivateAuraUpdateCallback = function() end, RemovePrivateAuraUpdateCallback = function() end,
        GetAllPrivateAuraInstanceIDs = function() return {} end }

    ---------------------------------------------------------------- the two sides of a frame
    local function toGame(v) return private[v] or v end
    local function toUs(v) return public[v] or v end
    local function mapped(fn, ...)
        local list, n = { ... }, select("#", ...)
        for i = 1, n do list[i] = fn(list[i]) end
        return unpack(list, 1, n)
    end
    local function gameRuns(fn, ...)
        inside = inside + 1
        local r = { pcall(fn, ...) }
        inside = inside - 1
        if not r[1] then error(r[2], 0) end
        return unpack(r, 2, table.maxn(r))
    end
    G.GetForbiddenObjectTable = toGame
    G.securecallfunction = function(fn, ...) -- a callback of ours: its errors go to the error handler
        local was = inside
        inside = 0
        local ok, e = pcall(fn, mapped(toUs, ...))
        inside = was
        if not ok then table.insert(W.errors, tostring(e)) end
    end
    local S = setmetatable({}, { __index = G }) -- the environment the container's code runs in

    local function partition(kind, parent, privateMixin, inboundMixin)
        local pub = widget(kind, parent)
        local own = setmetatable({}, { __index = function(_, k)
            if k == "GetObjectTable" then return function() return pub end end
            local fn = type(k) == "string" and pub[k]
            return type(fn) == "function" and function(_, ...) return mapped(toGame, gameRuns(fn, pub, mapped(toUs, ...))) end or nil
        end })
        private[pub], public[own] = own, pub
        private[own] = own
        G.Mixin(own, privateMixin)
        for name, fn in pairs(inboundMixin) do
            if type(fn) == "function" then
                rawset(pub, name, function(self, ...)
                    allowed(self, name)
                    return mapped(toUs, gameRuns(own[name], private[self], mapped(toGame, ...)))
                end)
            end
        end
        return pub, own
    end

    function W.CreateFrame(kind, _, parent, template)
        parent = toUs(parent)
        if kind == "AuraContainer" and template == "CustomAuraContainerTemplate" then
            local pub, own = partition(kind, parent, S.CustomAuraContainerPrivateMixin, S.CustomAuraContainerInboundMixin)
            own.enabled, own.unitToken, own.editModePreviewEnabled = true, "none", true
            gameRuns(own.OnLoad_Intrinsic, own)
            gameRuns(own.OnLoad, own)
            containers[#containers + 1] = own
            return pub
        elseif kind == "AuraButton" then
            local inbound = G.CreateFromMixins(S.AuraButtonInboundMixin, S.CustomAuraButtonInboundMixin) -- (of the intrinsic, of the template)
            local _, own = partition(kind, parent, S.CustomAuraButtonPrivateMixin, inbound)
            own.tooltipAnchorPoint, own.tooltipOffsetX, own.tooltipOffsetY, own.tooltipHideInCombat = "ANCHOR_BOTTOMLEFT", 0, 0, false
            gameRuns(own.OnLoad_Intrinsic, own)
            return own
        end
        return widget(kind, parent)
    end
    G.CreateFrame = W.CreateFrame

    ---------------------------------------------------------------- loading
    local addon = {}
    local function run(path, env)
        local chunk = assert(loadfile(ADDONS .. "/" .. path))
        setfenv(chunk, env)("Blizzard", addon)
    end
    for _, f in ipairs({ "Mixin", "ErrorUtil", "TableUtil", "FunctionUtil", "Flags", "EnumUtil", "AnchorUtil", "TimerUtil", "FrameUtil" }) do
        run("Blizzard_SharedXMLBase/" .. f .. ".lua", G)
    end
    run("Blizzard_SharedXML/MixinUtil.lua", G)
    run("Blizzard_FrameXMLUtil/AuraUtil.lua", G)
    G.RegionUtil = { IsDescendantOf = function(o, owner)
        local p = up(toUs(o))
        while p do if toGame(p) == owner then return true end p = up(p) end
        return false
    end }
    for line in io.lines(ADDONS .. "/Blizzard_AuraContainer/Blizzard_AuraContainer.toc") do
        local file = line:match("^(Blizzard_[%w_]+%.lua)")
        if file and not line:find("Environment global") then run("Blizzard_AuraContainer/" .. file, S) end
    end

    ---------------------------------------------------------------- what happens in the game
    function W.Tick(seconds)
        W.now = W.now + (seconds or 0)
        for key, s in pairs(signals) do
            if W.now >= s.at then signals[key] = nil; gameRuns(s.fn, key) end
        end
        for _, own in ipairs(containers) do
            local pub = public[own]
            if state[pub].update and methods.IsVisible(pub) then
                state[pub].update = nil
                gameRuns(own.OnUpdate, own, seconds or 0)
            end
        end
    end
    function W.Update(unit, info)
        for _, own in ipairs(containers) do
            local units = state[public[own]].events
            units = units and units.UNIT_AURA
            if units and units[unit] and methods.IsVisible(public[own]) then gameRuns(own.OnEvent_Intrinsic, own, "UNIT_AURA", unit, info) end
        end
        W.Tick()
    end
    return W
end
