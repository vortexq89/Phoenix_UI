-- In-game-equivalent screenshots of the settings window, offline (PUI_SHOT_OUT=<dir> lua5.1 tools/smoke/harness.lua .).
-- The harness runs the real Phoenix_UI code; this records what it draws (textures with their colour, gradient, file
-- and tex coords; font strings with text, font file, size, colour and anchors), lays the window out at its real
-- size and writes one JSON scene per page. tools/smoke/shot_render.py paints a scene with the bundled fonts and
-- icon atlases. Not part of the checks: nothing here runs unless PUI_SHOT_OUT is set.
local S = {}
local utf8codes -- defined below
local seq = 0
local function nextSeq() seq = seq + 1; return seq end

function S.Install(ctx)
    local fm, rm, Geo = ctx.frameMethods, ctx.regionMethods, ctx.Geo
    local newRegion = ctx.newRegion
    local keep = {} -- a text nobody else holds is still on the screen (the registries are weak: it was missing here)
    local function region(kind)
        return function(self, _, layer, _, sub)
            local r = newRegion()
            keep[#keep + 1] = r
            Geo.Adopt(r, self)
            rawset(r, "__kind", kind); rawset(r, "__layer", layer or "ARTWORK"); rawset(r, "__sub", tonumber(sub) or 0)
            rawset(r, "__seq", nextSeq())
            return r
        end
    end
    fm.CreateTexture = region("tex")
    fm.CreateFontString = region("text")
    -- (a level is kept as the step from the parent's: the game moves the children of a frame along with it)
    fm.SetFrameLevel = function(self, l)
        local p = Geo.parent[self]
        rawset(self, "__up", l - (p and p:GetFrameLevel() or -1))
    end
    fm.SetFrameStrata = function(self, s) rawset(self, "__strata", s) end
    fm.GetFrameStrata = function(self)
        while self and not rawget(self, "__strata") do self = Geo.parent[self] end
        return self and rawget(self, "__strata") or "MEDIUM"
    end
    fm.GetFrameLevel = function(self) -- (UIParent is on 0, a window on it on 1: the game's own frames say so)
        local p = Geo.parent[self]
        return (p and p:GetFrameLevel() or -1) + (rawget(self, "__up") or 1)
    end
    -- the light of a row stays on while the game holds it (the chosen one)
    fm.LockHighlight = function(self) rawset(self, "__lit", true) end
    fm.UnlockHighlight = function(self) rawset(self, "__lit", nil) end
    -- Where a frame is, in its own units (nil until its anchors can be solved), and what it holds: the previews measure their
    -- sample with it and a jump to a setting finds its row.
    local function side(of)
        return function(self)
            local l, b, w, h = Geo.Rect(self)
            return l and b and w and h and of(l, b, w, h) / Geo.EffectiveScale(self) or nil
        end
    end
    for name, of in pairs({ GetLeft = function(l) return l end, GetRight = function(l, _, w) return l + w end,
        GetBottom = function(_, b) return b end, GetTop = function(_, b, _, h) return b + h end }) do
        fm[name] = side(of); rm[name] = fm[name]
    end
    local function held(self, kind)
        local out = {}
        for _, o in ipairs(Geo.Children(self)) do if (rawget(o, "__kind") ~= nil) == kind then out[#out + 1] = o end end
        return unpack(out)
    end
    fm.GetChildren = function(self) return held(self, false) end
    fm.GetRegions = function(self) return held(self, true) end
    rm.GetObjectType = function(self) return rawget(self, "__kind") == "text" and "FontString" or "Texture" end
    -- a scrolled child hangs as much higher; the range is known once the sizes are
    fm.GetVerticalScrollRange = function(self)
        local h, view = self.child and rawget(self.child, "__h"), rawget(self, "__h")
        return h and view and math.max(0, h - view) or 0
    end
    fm.GetVerticalScroll = function(self) return rawget(self, "__scroll") or 0 end
    fm.SetVerticalScroll = function(self, v)
        rawset(self, "__scroll", v)
        local pts = self.child and Geo.points[self.child]
        if pts then pts[1].y = v; Geo.Touch() end
    end
    -- edit boxes draw their own text
    fm.SetText = function(self, t) rawset(self, "__text", t ~= nil and tostring(t) or "") end
    fm.GetText = function(self) return rawget(self, "__text") or "" end
    fm.SetFont = function(self, path, size, flags) rawset(self, "__font", { path, size, flags }); return true end
    fm.SetTextColor = function(self, r, g, b, a) rawset(self, "__tcol", { r or 1, g or 1, b or 1, a or 1 }) end
    fm.SetTextInsets = function(self, l, r) rawset(self, "__ins", { l or 0, r or 0 }) end
    fm.SetJustifyH = function(self, j) rawset(self, "__jh", j) end
    fm.GetJustifyH = function(self) return rawget(self, "__jh") or "LEFT" end
    -- status bars: texture, colour and fill
    fm.SetStatusBarTexture = function(self, t) rawset(self, "__sbtex", type(t) == "string" and t or "WHITE") end
    -- the fill is a texture of its own (sparks hang on it, masks are put on it): one per bar, sized by the camera
    fm.GetStatusBarTexture = function(self)
        local t = rawget(self, "__sbfill")
        if not t then
            t = fm.CreateTexture(self, nil, "ARTWORK", nil, -1)
            rawset(t, "__kind", "fill"); rawset(t, "__fillOf", self)
            rawset(self, "__sbfill", t)
        end
        return t
    end
    -- a cooldown writes the seconds that are left itself, on a text it hands out (where somebody asked for that text)
    fm.GetCountdownFontString = function(self)
        local t = rawget(self, "__numbers")
        if not t then
            t = fm.CreateFontString(self, nil, "OVERLAY")
            t:SetPoint("CENTER")
            t:SetFont("BLIZZARD", 14, "OUTLINE")
            rawset(self, "__numbers", t)
        end
        return t
    end
    local function count(self)
        local t, cd = rawget(self, "__numbers"), rawget(self, "__cooldown")
        local left = cd and not rawget(self, "__noNumbers") and cd[1] + cd[2] - S.env.GetTime() or 0
        if t then t:SetText(left <= 0 and "" or left >= 90 and ("%dm"):format(math.floor(left / 60 + 0.5)) or ("%d"):format(math.ceil(left))) end
    end
    fm.SetCooldown = function(self, start, duration) rawset(self, "__cooldown", { tonumber(start) or 0, tonumber(duration) or 0 }); count(self) end
    fm.Clear = function(self) rawset(self, "__cooldown", nil); count(self) end
    fm.SetHideCountdownNumbers = function(self, v) rawset(self, "__noNumbers", v and true or false); count(self) end
    -- masks: the rounded boxes of Core/Corners.lua
    rm.AddMaskTexture = function(self, m) local l = rawget(self, "__masks") or {}; l[m] = true; rawset(self, "__masks", l) end
    rm.RemoveMaskTexture = function(self, m) local l = rawget(self, "__masks"); if l then l[m] = nil end end
    rm.SetMask = function(self, file) rawset(self, "__cut", type(file) == "string" and file ~= "" and file or nil) end -- (over the whole picture)
    fm.CreateMaskTexture = function(self)
        local t = fm.CreateTexture(self, nil, "ARTWORK")
        rawset(t, "__kind", "mask")
        return t
    end
    rm.SetShadowColor = function(self, _, _, _, a) rawset(self, "__sha", a or 1) end
    rm.SetShadowOffset = function(self, x, y) rawset(self, "__shx", x or 0); rawset(self, "__shy", y or 0) end
    rm.GetShadowColor = function(self) return 0, 0, 0, rawget(self, "__sha") or 1 end
    rm.GetShadowOffset = function(self) return rawget(self, "__shx") or 0, rawget(self, "__shy") or 0 end
    rm.SetTextureSliceMargins = function(self, n) rawset(self, "__slice", n) end
    fm.SetStatusBarColor = function(self, r, g, b, a) -- (the colour of its texture, which a gradient or another tint may have now)
        rawset(self, "__sbcol", { r or 1, g or 1, b or 1, a or 1 })
        local fill = rawget(self, "__sbfill")
        if fill then fill:SetVertexColor(r, g, b, a) end
    end
    fm.SetMinMaxValues = function(self, lo, hi) rawset(self, "__min", tonumber(lo) or 0); rawset(self, "__max", tonumber(hi) or 1); Geo.Touch() end
    fm.GetMinMaxValues = function(self) return rawget(self, "__min") or 0, rawget(self, "__max") or 1 end
    fm.SetValue = function(self, v) rawset(self, "__sbval", tonumber(v)); Geo.Touch() end
    fm.GetValue = function(self) return rawget(self, "__sbval") or 0 end
    fm.SetReverseFill = function(self, v) rawset(self, "__rev", v and true or false); Geo.Touch() end
    fm.SetOrientation = function(self, v) rawset(self, "__upright", v == "VERTICAL"); Geo.Touch() end
    fm.SetClipsChildren = function(self, v) rawset(self, "__clips", v and true or false) end
    fm.SetAlpha = function(self, a) rawset(self, "__alpha", a) end
    fm.GetAlpha = function(self) return rawget(self, "__alpha") or 1 end
    rm.SetVertexColor = function(self, r, g, b, a) rawset(self, "__vc", { r or 1, g or 1, b or 1, a or 1 }); rawset(self, "__grad", nil) end
    rm.GetVertexColor = function(self) local c = rawget(self, "__vc") or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] end
    rm.SetColorTexture = function(self, r, g, b, a)
        rawset(self, "__tex", "WHITE"); rawset(self, "__ct", { r or 1, g or 1, b or 1, a or 1 }); rawset(self, "__grad", nil)
        rawset(self, "__vc", { 1, 1, 1, 1 })
    end
    rm.SetGradient = function(self, o, c1, c2)
        local function rgba(c) if type(c) == "table" and c.r then return { c.r, c.g, c.b, c.a or 1 } end return { 1, 1, 1, 1 } end
        rawset(self, "__grad", { o, rgba(c1), rgba(c2) })
    end
    rm.SetTexture = function(self, t)
        rawset(self, "__atlas", nil)
        rawset(self, "__tex", type(t) == "string" and t or (t and tostring(t)) or nil)
    end
    rm.GetTexture = function(self) return rawget(self, "__tex") end
    rm.SetBlendMode = function(self, m) rawset(self, "__blend", m) end
    rm.SetAtlas = function(self, a)
        rawset(self, "__atlas", a); rawset(self, "__tex", type(a) == "string" and "atlas:" .. a or nil); rawset(self, "__tc", nil)
    end
    rm.SetDesaturated = function(self, v) rawset(self, "__grey", v and true or nil) end
    -- four numbers (left, right, top, bottom) or the eight of the corners, which is also what the game hands back
    rm.SetTexCoord = function(self, a, b, c, d, ...)
        if select("#", ...) > 0 then rawset(self, "__tc", { a, (...), b, d }) else rawset(self, "__tc", { a, b, c, d }) end
    end
    rm.GetTexCoord = function(self)
        local t = rawget(self, "__tc") or { 0, 1, 0, 1 }
        return t[1], t[3], t[1], t[4], t[2], t[3], t[2], t[4]
    end
    rm.SetDrawLayer = function(self, l, sub) rawset(self, "__layer", l); rawset(self, "__sub", tonumber(sub) or 0) end
    rm.GetDrawLayer = function(self) return rawget(self, "__layer") or "ARTWORK", rawget(self, "__sub") or 0 end
    rm.GetParent = function(self) return Geo.parent[self] end
    rm.SetAlpha = fm.SetAlpha
    rm.GetAlpha = fm.GetAlpha
    local checked = rm.SetFont
    rm.SetFont = function(self, path, size, flags) checked(self, path, size); rawset(self, "__font", { path, size, flags }); return true end
    rm.GetFont = function(self) local f = rawget(self, "__font"); if f then return f[1], f[2], f[3] end return nil, 0, "" end
    rm.SetTextColor = function(self, r, g, b, a) rawset(self, "__tcol", { r or 1, g or 1, b or 1, a or 1 }) end
    rm.GetTextColor = function(self) local c = rawget(self, "__tcol") or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] end
    rm.SetJustifyH = function(self, j) rawset(self, "__jh", j) end
    rm.GetJustifyH = function(self) return rawget(self, "__jh") or "CENTER" end
    rm.SetJustifyV = function(self, j) rawset(self, "__jv", j) end
    rm.SetMaxLines = function(self, n) rawset(self, "__maxl", tonumber(n) or 0) end
    -- "|4item:items;" is the word that goes with the number before it: the game writes it while it draws
    local function counted(t)
        return (t:gsub("(%d+)([^%d|]*)|4([^:;]*):([^;]*);", function(n, between, one, many)
            return n .. between .. (tonumber(n) == 1 and one or many)
        end))
    end
    for _, name in ipairs({ "SetText", "SetFormattedText" }) do
        local was = rm[name]
        rm[name] = function(self, ...)
            was(self, ...)
            local t = rawget(self, "__text")
            if t and t:find("|4", 1, true) then rawset(self, "__text", counted(t)) end
        end
    end
    -- text measured with the real advance widths (PUI_SHOT_METRICS, tools/smoke/shot_metrics.py)
    local mpath = os.getenv("PUI_SHOT_METRICS")
    local metrics = mpath and dofile(mpath) or {}
    -- (a picture in the text takes as many no-break spaces as fit in its width: shot_render.py does the same and draws it there)
    local function plain(t, size)
        return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T[^:|]*:(%d+):?(%d*).-|t", function(h, w)
            local wide = tonumber(w) or 0
            return ("\194\160"):rep(math.max(2, math.floor((wide > 0 and wide or tonumber(h)) / (size * 0.25) + 0.5)))
        end))
    end
    local function measure(self, line)
        local f = rawget(self, "__font")
        local size = f and tonumber(f[2]) or 12
        local m = f and metrics[(tostring(f[1]):match("([^\\/]+)$"))]
        if not m then return #line * size * (f and f[1] == "BLIZZARD" and 0.6 or 0.5) end
        local w = 0
        for _, cp in utf8codes(line) do w = w + (m.adv[cp] or m.adv[0] or m.adv[32] or m.upm / 2) end
        return w * size / m.upm
    end
    local function lines(self)
        local font = rawget(self, "__font")
        local t = plain(rawget(self, "__text"), font and tonumber(font[2]) or 12)
        if t == "" then return {} end
        local w = rawget(self, "__w")
        local out = {}
        for para in (t .. "\n"):gmatch("(.-)\n") do
            if rawget(self, "__wrap") and w and w > 0 and not rawget(self, "__autow") then
                local line = ""
                for word in para:gmatch("%S+") do
                    local test = line == "" and word or (line .. " " .. word)
                    if measure(self, test) > w and line ~= "" then out[#out + 1] = line; line = word else line = test end
                end
                out[#out + 1] = line
            else
                out[#out + 1] = para
            end
        end
        return out
    end
    rm.GetUnboundedStringWidth = function(self)
        local best = 0
        for _, l in ipairs(lines(self)) do best = math.max(best, measure(self, l)) end
        return best
    end
    rm.GetStringWidth = function(self)
        local u, w = rm.GetUnboundedStringWidth(self), rawget(self, "__w")
        if w and not rawget(self, "__autow") then return math.min(u, w) end
        return u
    end
    rm.GetStringHeight = function(self)
        local f = rawget(self, "__font")
        local size = f and tonumber(f[2]) or 12
        return math.max(1, #lines(self)) * math.floor(size * 1.18 + 0.5)
    end
    S.measure = rm
end

-- iterates the code points of a UTF-8 string (Lua 5.1 has no utf8 library)
function utf8codes(str)
    local i, n = 1, #str
    return function()
        if i > n then return nil end
        local c = str:byte(i)
        local cp, len
        if c < 0x80 then cp, len = c, 1
        elseif c < 0xE0 then cp, len = (c % 0x20) * 64 + (str:byte(i + 1) or 0) % 64, 2
        elseif c < 0xF0 then cp, len = ((c % 0x10) * 64 + (str:byte(i + 1) or 0) % 64) * 64 + (str:byte(i + 2) or 0) % 64, 3
        else cp, len = 0x3F, 4 end
        local at = i
        i = i + len
        return at, cp
    end
end

---------------------------------------------------------------- dump
local function esc(s)
    return '"' .. tostring(s):gsub('[%c"\\]', function(c)
        if c == '"' then return '\\"' elseif c == "\\" then return "\\\\" elseif c == "\n" then return "\\n" end
        return string.format("\\u%04x", c:byte())
    end) .. '"'
end
local function json(v)
    local t = type(v)
    if t == "table" then
        if #v > 0 or next(v) == nil then
            local out = {}
            for i = 1, #v do out[i] = json(v[i]) end
            return "[" .. table.concat(out, ",") .. "]"
        end
        local out = {}
        for k, x in pairs(v) do out[#out + 1] = esc(k) .. ":" .. json(x) end
        return "{" .. table.concat(out, ",") .. "}"
    elseif t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return "0" end
        return string.format("%.3f", v)
    elseif t == "boolean" then return tostring(v)
    elseif t == "string" then return esc(v) end
    return "null"
end

-- Before login: the player is a healer, so the raid frames have spells to show, and fights with three spells that stay on an enemy,
-- so a nameplate has a place for each.
function S.Before(env)
    S.env = env
    -- the game's own words, where the reference checkouts are at hand (AGENTS.md 2): without them such a text reads "<stub>"
    local words = loadfile((os.getenv("PUI_REF") or "") .. "/bir/Resources/GlobalStrings/enUS.lua")
    if words then
        local all = {}
        all._G = all
        setfenv(words, all)()
        all._G = nil
        for name, text in pairs(all) do if rawget(env, name) == nil then rawset(env, name, text) end end
    end
    local list = {}
    for i, icon in ipairs({ "Spell_Nature_Rejuvenation", "Spell_Nature_ResistNature", "INV_Misc_Herb_Felblossom", "Ability_Druid_Flourish" }) do
        list[i] = { spellID = i, displaySpellID = i, name = icon, iconID = "Interface\\Icons\\" .. icon, flags = 0, isKnown = true }
    end
    local dots = { { 589, "Shadow Word: Pain", "Spell_Shadow_ShadowWordPain" }, { 34914, "Vampiric Touch", "Spell_Holy_Stoicism" },
        { 335467, "Devouring Plague", "Spell_Shadow_DevouringPlague" } }
    local byID = {}
    for _, d in ipairs(dots) do byID[d[1]] = d end
    local essential = env.Enum.CooldownViewerCategory.Essential
    rawset(env, "C_CooldownViewer", setmetatable({ GetGroupBuffItems = function() return list end,
        GetCooldownViewerCategorySet = function(category) return category == essential and { 1, 2, 3 } or {} end,
        GetCooldownViewerCooldownInfo = function(n)
            return dots[n] and { spellID = dots[n][1], isKnown = true, hasAura = true, selfAura = false, linkedSpellIDs = {} }
        end }, { __index = env.C_CooldownViewer }))
    local spell = env.C_Spell
    rawset(env, "C_Spell", setmetatable({
        GetSpellName = function(id) if byID[id] then return byID[id][2] end return spell.GetSpellName(id) end,
        GetSpellTexture = function(id) if byID[id] then return "Interface\\Icons\\" .. byID[id][3] end return spell.GetSpellTexture(id) end,
        IsSpellHarmful = function(id) return byID[id] ~= nil end,
        IsSpellCrowdControl = function() return false end }, { __index = spell }))
    -- the colours of the qualities of an item, as the game has them
    local quality = { [0] = { 0.62, 0.62, 0.62 }, { 1, 1, 1 }, { 0.12, 1, 0 }, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 }, { 1, 0.5, 0 } }
    rawset(env, "C_Item", setmetatable({ GetItemQualityColor = function(q)
        local c = quality[q] or quality[1]
        return c[1], c[2], c[3], ("ff%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255)
    end }, { __index = env.C_Item }))
end

function S.Run(ctx)
    local ns, Geo, frames, regions, scripts = ctx.ns, ctx.Geo, ctx.frames, ctx.regions, ctx.scripts
    local env, out = ctx.env, ctx.out
    local UI = env.UIParent
    local W0, H0 = 1600, 960
    -- PUI_SHOT_GAME=2560x1440@0.65: that screen at that UI scale, the window at the scale it really takes there and every
    -- "one screen pixel" a real one, so shot_render.py draws what the player sees, pixel for pixel
    local gw, gh, gs = (os.getenv("PUI_SHOT_GAME") or ""):match("^(%d+)x(%d+)@([%d.]+)$")
    local px = 1
    gs = tonumber(gs) or 1
    local function scale(o) return gs * Geo.EffectiveScale(o) end
    ctx.frameMethods.GetEffectiveScale, ctx.regionMethods.GetEffectiveScale = scale, scale
    rawset(UI, "GetEffectiveScale", scale)
    if gw then
        gw, gh = tonumber(gw), tonumber(gh)
        W0, H0, px = 768 / gh * gw / gs, 768 / gs, gh * gs / 768
        rawset(env, "GetPhysicalScreenSize", function() return gw, gh end)
        env.PixelUtil.GetPixelToUIUnitFactor = function() return 768 / gh end
    else
        env.PixelUtil.GetPixelToUIUnitFactor = function() return 1 end -- (one unit, one pixel of the picture)
    end
    ns.Events:Fire("PUI_THEME_CHANGED")
    local short = env.AbbreviateNumbers
    rawset(env, "AbbreviateNumbers", function(v, how) -- (with the steps the caller asks for)
        for _, step in ipairs(type(v) == "number" and how and how.breakpointData or {}) do
            if v >= step.breakpoint then
                return ("%g%s"):format(math.floor(v / step.significandDivisor) / step.fractionDivisor, step.abbreviation)
            end
        end
        return short(v, how)
    end)
    if type(rawget(env, "UnitExists")) ~= "function" then rawset(env, "UnitExists", function(u) return u == "player" end) end -- (you stand there alone)
    local ROLE = { TANK = "Tank", HEALER = "Healer", DAMAGER = "DPS" }
    rawset(env, "GetMicroIconForRole", function(role) return "UI-LFG-RoleIcon-" .. (ROLE[role] or "DPS") .. "-Micro-GroupFinder" end)
    -- the game's named colours (wago.tools: GlobalColor)
    local at = os.getenv("PUI_REF")
    local named = at and io.open(("%s/db2/%s/GlobalColor.csv"):format(at, ns.flavor == "retail" and "retail" or "forever"))
    for line in named and named:lines() or function() end do
        local name, argb = line:match("^%d+,(DEBUFF_TYPE_[%u_]+),(-?%d+)")
        if name then
            local v = tonumber(argb) % 2 ^ 32
            rawset(env, name, { r = math.floor(v / 65536) % 256 / 255, g = math.floor(v / 256) % 256 / 255, b = v % 256 / 255, a = 1 })
        end
    end
    if named then named:close() end
    local THREAT = { [0] = { 0.69, 0.69, 0.69 }, { 1, 1, 0.47 }, { 1, 0.6, 0 }, { 1, 0, 0 } }
    rawset(env, "GetThreatStatusColor", function(status) return unpack(THREAT[status]) end)
    rawset(env, "SetRaidTargetIconTexture", function(tex, i)
        local r, c = math.floor((i - 1) / 4), (i - 1) % 4
        tex:SetTexCoord(c / 4, (c + 1) / 4, r / 4, (r + 1) / 4)
    end)
    Geo.root, Geo.rootW, Geo.rootH = UI, W0, H0
    rawset(UI, "__w", W0); rawset(UI, "__h", H0)
    -- PUI_SHOT_LOCALE=deDE: the settings in that language (its strings over enUS, as the client does)
    local loc = os.getenv("PUI_SHOT_LOCALE")
    if loc and loc ~= "enUS" then
        local chunk = assert(loadfile((ctx.root or ".") .. "/Locales/" .. loc .. ".lua"))
        local got
        local saved = env.GetLocale
        rawset(env, "GetLocale", function() return loc end)
        setfenv(chunk, env)
        chunk("Phoenix_UI", { RegisterLocale = function(_, t) got = t end, L = ns.L })
        rawset(env, "GetLocale", saved)
        for k, v in pairs(got or {}) do ns.L[k] = v end
    end
    -- PUI_SHOT_FONTSCALE=1.2: General > Font scale
    local fs = tonumber(os.getenv("PUI_SHOT_FONTSCALE") or "")
    if fs then ns.Theme.settings.fontScale = fs; ns.Events:Fire("PUI_THEME_CHANGED") end
    -- PUI_SHOT_SIZE=1100x700: the window size the player gave it
    local sw, sh = (os.getenv("PUI_SHOT_SIZE") or ""):match("^(%d+)x(%d+)$")
    if sw then ns.DB.sv.global.ui.w, ns.DB.sv.global.ui.h, ns.DB.sv.global.ui.v = tonumber(sw), tonumber(sh), 4 end
    -- PUI_SHOT_FOLLOW=1: does every sample follow its settings? (tools/follow.py)
    local Follow = os.getenv("PUI_SHOT_FOLLOW") and dofile((ctx.root or ".") .. "/tools/smoke/follow.lua")
    if Follow then Follow.Timers(env) end
    ctx.slashes.pui("")
    local C = ns.Config
    local f = C:Build()
    if not gw then f:SetScale(1) end
    f:ClearAllPoints()
    f:SetPoint("CENTER", UI, "CENTER", 0, 0)
    local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3, HIGHLIGHT = 4 }

    local function ancestors(o)
        local list, p = {}, Geo.parent[o]
        while p do list[#list + 1] = p; p = Geo.parent[p] end
        return list
    end
    local function shown(o)
        if rawget(o, "__shown") == false then return false end
        for _, p in ipairs(ancestors(o)) do
            if rawget(p, "__shown") == false then return false end
            if p == f then return true end
        end
        return o == f
    end
    -- frames sized by two anchors report their real size, as GetWidth does in game after a layout pass (all of them, or a list)
    local function settle(some)
        for _ = 1, 3 do
            Geo.Measure(function() -- (a frame gets the size it has: nothing moves)
                for _, fr in ipairs(some or frames) do
                    local pts = Geo.points[fr]
                    if pts and #pts >= 2 then
                        local _, _, w, h = Geo.Rect(fr)
                        local s = Geo.EffectiveScale(fr)
                        if w and w > 0 then rawset(fr, "__w", w / s) end
                        if h and h > 0 then rawset(fr, "__h", h / s) end
                    end
                end
            end)
            Geo.Touch()
            -- scroll children hang at the scroll frame's top-left
            for _, fr in ipairs(some or frames) do
                local child = rawget(fr, "child")
                if child and rawget(fr, "__type") == "ScrollFrame" then
                    if not Geo.points[child] then
                        Geo.points[child] = { { p = "TOPLEFT", rel = fr, rp = "TOPLEFT", x = 0, y = fr:GetVerticalScroll() } }
                    end
                    if rawget(fr, "__w") then rawset(child, "__w", rawget(fr, "__w")) end
                end
            end
        end
    end

    -- a font string without a set size is as large as its text, as in game (all of them, or a set)
    local function sizeTexts(some)
        for r in pairs(some or regions) do
            if rawget(r, "__kind") == "text" then
                if rawget(r, "__autow") then rawset(r, "__w", nil); rawset(r, "__autow", nil) end
                if rawget(r, "__autoh") then rawset(r, "__h", nil); rawset(r, "__autoh", nil) end
                local pts = Geo.points[r] or {}
                local hasX, hasY = 0, 0
                for _, pt in ipairs(pts) do
                    local h, v = Geo.split(pt.p)
                    if h == 0 or h == 1 then hasX = hasX + (h == 0 and 1 or 2) end
                    if v == 0 or v == 1 then hasY = hasY + (v == 0 and 1 or 2) end
                end
                if not rawget(r, "__w") and hasX ~= 3 then
                    rawset(r, "__w", S.measure.GetUnboundedStringWidth(r)); rawset(r, "__autow", true)
                end
                if not rawget(r, "__h") and hasY ~= 3 then
                    rawset(r, "__h", S.measure.GetStringHeight(r)); rawset(r, "__autoh", true)
                end
            end
        end
        Geo.Touch()
    end

    local function textAnchor(r)
        local pts = Geo.points[r]
        if not pts or #pts == 0 then return nil end
        local s = Geo.EffectiveScale(r)
        local xs, ys, rank = {}, {}, {}
        for _, pt in ipairs(pts) do
            local rel = pt.rel
            if rel == nil or type(rel) == "string" then rel = Geo.parent[r] or Geo.root end
            local l, b, rw, rh = Geo.Rect(rel)
            if not l then return nil end
            local ph, pv = Geo.split(pt.p)
            local rh2, rv2 = Geo.split(pt.rp)
            local x, y = { ph, l + rw * rh2 + pt.x * s }, { pv, H0 - (b + rh * rv2 + pt.y * s) }
            xs[#xs + 1], ys[#ys + 1], rank[x], rank[y] = x, y, 1 - pv, ph
        end
        -- (as in geometry.lua: an edge places it before a centre does, and of two anchors for one edge the game takes the corner at
        -- the top or on the left)
        local function byRank(a, c)
            if (a[1] == 0.5) ~= (c[1] == 0.5) then return c[1] == 0.5 end
            return rank[a] < rank[c]
        end
        table.sort(xs, byRank); table.sort(ys, byRank)
        return xs, ys
    end

    -- a scroll frame cuts off what it scrolls and nothing else (Blizzard's: a search field stands above its list)
    local function clipOf(o)
        local box
        local below = o
        for _, p in ipairs(ancestors(o)) do
            local scrolls = rawget(p, "__type") == "ScrollFrame" and (not rawget(p, "__real") or rawget(below, "__scrolled"))
            below = p
            if rawget(p, "__clips") or scrolls then
                local l, b, w, h = Geo.Rect(p)
                if l then
                    local r = { l, H0 - b - h, l + w, H0 - b }
                    if not box then box = r
                    else box = { math.max(box[1], r[1]), math.max(box[2], r[2]), math.min(box[3], r[3]), math.min(box[4], r[4]) } end
                end
            end
            if p == f then break end
        end
        return box
    end

    -- The game's own pictures under a sliced mask draw blank or as one small tile (Core/Corners.lua). The renderer cannot
    -- show that, so it is an error here (tools/screen.py stops on it).
    local function gameArt(r)
        local t = rawget(r, "__tex")
        return (t == nil and rawget(r, "__atlas") ~= nil) or (t ~= nil and t:find("^atlas:") ~= nil) or (t ~= nil and (t:find("^Interface\\Icons") or t:find("^%d+$")) ~= nil)
    end
    -- What is drawn, as a list: of everything, or of a set of regions and a list of frames.
    local function drawn(someRegions, someFrames)
        local items, behind = {}, nil
        local STRATA = { BACKGROUND = 0, LOW = 1, MEDIUM = 2, HIGH = 3, DIALOG = 4, FULLSCREEN = 5, FULLSCREEN_DIALOG = 6, TOOLTIP = 7 }
        local function level(o) -- (strata first, then the level in it)
            if not o.GetFrameLevel then return 1 end
            return o:GetFrameLevel() + 10000 * (STRATA[o:GetFrameStrata()] or 2)
        end
        local function alpha(o)
            local a = rawget(o, "__alpha") or 1
            for _, p in ipairs(ancestors(o)) do a = a * (rawget(p, "__alpha") or 1) end
            return a
        end
        -- a colour texture's own colour times its vertex colour, as the game multiplies them
        local function tint(r)
            local vc, ct = rawget(r, "__vc"), rawget(r, "__ct")
            if not ct or rawget(r, "__tex") ~= "WHITE" then return vc end
            vc = vc or { 1, 1, 1, 1 }
            return { ct[1] * vc[1], ct[2] * vc[2], ct[3] * vc[3], ct[4] * vc[4] }
        end
        local function masksOf(r)
            local list
            for m in pairs(rawget(r, "__masks") or {}) do
                local l, b, w, h = Geo.Rect(m)
                if l and rawget(m, "__tex") and w > 0 and h > 0 then
                    list = list or {}
                    list[#list + 1] = { rect = { l, H0 - b - h, w, h }, tex = rawget(m, "__tex"), slice = rawget(m, "__slice") or 0 }
                end
            end
            if rawget(r, "__cut") then
                local l, b, w, h = Geo.Rect(r)
                list = list or {}
                if l then list[#list + 1] = { rect = { l, H0 - b - h, w, h }, tex = rawget(r, "__cut"), slice = 0 } end
            end
            return list
        end
        for r in pairs(someRegions or regions) do
            local kind = rawget(r, "__kind")
            local parent = Geo.parent[r]
            local lit = rawget(r, "__layer") ~= "HIGHLIGHT" or rawget(parent, "__lit") -- (drawn under the pointer only)
            if kind and kind ~= "mask" and kind ~= "fill" and lit and shown(r) then
                local item = { kind = kind, lvl = level(parent), layer = LAYER[rawget(r, "__layer")] or 2,
                    sub = rawget(r, "__sub") or 0, seq = rawget(r, "__seq") or 0, alpha = alpha(r), clip = clipOf(r) }
                if kind == "tex" then
                    local l, b, w, h, x, y = Geo.Rect(r)
                    -- (a picture of the game's without a size is as large as its file: shot_render.py knows the files)
                    local own = l and rawget(r, "__real") and (w == 0 and x or h == 0 and y) and w >= 0 and h >= 0
                    if own then item.natx, item.naty, item.nats = w == 0 and x or nil, h == 0 and y or nil, Geo.EffectiveScale(r) end
                    if l and w and h and (own or w > 0 and h > 0) then
                        item.rect = { l, H0 - b - h, w, h }
                        item.th = rawget(r, "__th"); item.tv = rawget(r, "__tv"); item.grey = rawget(r, "__grey")
                        item.tex = rawget(r, "__tex"); item.tc = rawget(r, "__tc"); item.vc = tint(r); item.masks = masksOf(r); item.grad = rawget(r, "__grad"); item.blend = rawget(r, "__blend")
                        if item.tex or item.grad then items[#items + 1] = item end -- (a tint without a picture is nothing)
                    end
                else
                    local t = rawget(r, "__text")
                    local xs, ys = textAnchor(r)
                    if t and t ~= "" and xs then
                        item.text = t:gsub("|n", "\n"); item.xs = xs; item.ys = ys
                        item.sub = item.sub + 100 -- (words lie over every picture of their layer)
                        item.w = (not rawget(r, "__autow")) and rawget(r, "__w") or nil
                        item.h = (not rawget(r, "__autoh")) and rawget(r, "__h") or nil
                        item.font = rawget(r, "__font"); item.col = rawget(r, "__tcol"); item.jh = rawget(r, "__jh"); item.jv = rawget(r, "__jv")
                        item.wrap = rawget(r, "__wrap"); item.scale = Geo.EffectiveScale(r)
                        item.maxl = rawget(r, "__maxl")
                        local sx, sy = rawget(r, "__shx") or 0, rawget(r, "__shy") or 0
                        if sx ~= 0 or sy ~= 0 then item.shadow = { sx, sy, rawget(r, "__sha") or 1 } end
                        -- text on a preview sample: a real frame at the player's own sizes, not the window's text
                        for _, p in ipairs(ancestors(r)) do if rawget(p, "isSample") then item.sample = true; break end end
                        if item.sample and item.lvl < level(f) then behind = behind or item.text end
                        items[#items + 1] = item
                    end
                end
            end
        end
        for _, fr in ipairs(someFrames or frames) do
            if rawget(fr, "__type") == "StatusBar" and shown(fr) then
                local l, b, w, h = Geo.Fill(fr)
                if l and b and w > 0 and h > 0 and type(rawget(fr, "__sbval")) == "number" then
                    local fill = rawget(fr, "__sbfill")
                    items[#items + 1] = { kind = "tex", lvl = level(fr), layer = 2, sub = -1, seq = 0, alpha = alpha(fill or fr), clip = clipOf(fr),
                        rect = { l, H0 - b - h, w, h }, tex = rawget(fr, "__sbtex") or "WHITE",
                        vc = tint(fill or fr) or rawget(fr, "__sbcol") or { 0.4, 0.8, 0.4, 1 }, masks = fill and masksOf(fill),
                        grad = fill and rawget(fill, "__grad") }
                end
            end
        end
        for _, fr in ipairs(someFrames or frames) do
            local t = rawget(fr, "__text")
            if rawget(fr, "__type") == "EditBox" and t and t ~= "" and shown(fr) then
                local l, b, w, h = Geo.Rect(fr)
                if l and b and w > 0 then
                    local ins = rawget(fr, "__ins") or { 0, 0 }
                    local jh = rawget(fr, "__jh") or "LEFT"
                    items[#items + 1] = { kind = "text", text = t, lvl = level(fr) + 1, layer = 3, sub = 0, seq = 0, alpha = alpha(fr),
                        clip = clipOf(fr), xs = { { 0, l + ins[1] }, { 1, l + w - ins[2] } }, ys = { { 0.5, H0 - (b + h / 2) } },
                        font = rawget(fr, "__font"), col = rawget(fr, "__tcol"), jh = jh, scale = Geo.EffectiveScale(fr) }
                end
            end
        end
        return items, behind
    end
    local function dump(name)
        for r in pairs(regions) do
            if rawget(r, "__kind") == "tex" and gameArt(r) and ns.Skin:MaskKind(r) == "sliced" and shown(r) then
                print(("  error: %s: game art under a sliced mask: %s"):format(name, tostring(rawget(r, "__tex"))))
            end
        end
        local items, behind = drawn()
        local l, b, w, h = Geo.Rect(f)
        local fh = assert(io.open(out .. "/" .. name .. ".json", "w"))
        fh:write(json({ px = px, window = { l, H0 - b - h - (S.above or 0), w + (S.beside or 0), h + (S.above or 0) }, screen = { W0, H0 }, items = items }))
        fh:close()
        if behind then ctx.errors[#ctx.errors + 1] = ("%s: the sample (%s) lies behind the window"):format(name, behind) end
        print(("  shot %s: %d items, window %dx%d"):format(name, #items, w, h))
    end

    -- the sample of a page stays in its band: under the tools above it, over the settings below it
    local function checkBand(page, name)
        local card, stage = page.pinned, page.preview
        if not (card and shown(card) and shown(stage)) then return end
        local _, low = Geo.Rect(card)
        local _, b, _, h = Geo.Rect(stage)
        if not (low and b) then return end
        b = b + (stage.contentRise or 0) * Geo.EffectiveScale(stage) -- (the stage is moved so that the sample sits in the middle)
        local over, under = 0, 0
        for r in pairs(regions) do
            local kind = rawget(r, "__kind")
            if (kind == "text" or kind == "tex") and (rawget(r, "__tex") or rawget(r, "__atlas") or rawget(r, "__text")) and shown(r) then
                local mine, seen = false, rawget(r, "__alpha") or 1
                for _, p in ipairs(ancestors(r)) do
                    seen = seen * (rawget(p, "__alpha") or 1)
                    if p == stage then mine = true; break end
                end
                local _, rb, rw, rh = Geo.Rect(r)
                if mine and seen > 0.05 and rb and rh and rw > 1 and rh > 1 then
                    over, under = math.max(over, rb + rh - (b + h) - 12), math.max(under, low - rb)
                end
            end
        end
        if over > 2 then ctx.errors[#ctx.errors + 1] = ("%s: the sample reaches %.0f px into the tools above it"):format(name, over) end
        if under > 2 then ctx.errors[#ctx.errors + 1] = ("%s: the sample reaches %.0f px into the settings under it"):format(name, under) end
    end

    -- a page as the game lays it out: the sizes, the page's own layout with them, and the sizes that come out of it
    local function arrange(page)
        sizeTexts()
        settle()
        if page.scroll and scripts[page.scroll] and scripts[page.scroll].OnSizeChanged then
            scripts[page.scroll].OnSizeChanged(page.scroll, rawget(page.scroll, "__w"), rawget(page.scroll, "__h"))
        end
        -- (as the game does once a sample has a size; the Studio has several)
        for _, s in pairs(page.preview and { page.preview } or page.set and page.set.stages or {}) do s:Redraw(); s:MeasureContent() end
        if page.Layout then page:Layout() end
        C:LayoutSidebar()
        -- the game fires OnSizeChanged once anchors give a frame its real size (tab strips measure then)
        settle()
        for _, fr in ipairs(frames) do
            local sc = scripts[fr] and scripts[fr].OnSizeChanged
            if sc and fr ~= page.scroll and shown(fr) then pcall(sc, fr, rawget(fr, "__w"), rawget(fr, "__h")) end
        end
    end
    local function shoot(key, name)
        local page = C:Show(key)
        page:SetAlpha(1)
        -- PUI_SHOT_FOCUS="units.@.health.font": the page scrolled to that setting, as a click on the preview does
        local focus = os.getenv("PUI_SHOT_FOCUS")
        for pass = 1, 3 do
            if pass == 3 then
                if not (focus and focus ~= "" and page.FocusKey) then break end
                page:FocusKey(focus)
            end
            arrange(page)
        end
        sizeTexts()
        settle()
        -- sliders place their fill from the bar width, which is only known now
        for _, fr in ipairs(frames) do
            if rawget(fr, "fill") and rawget(fr, "thumb") and rawget(fr, "bar") and rawget(fr, "value") and fr.SetValue then
                pcall(fr.SetValue, fr, rawget(fr, "value"))
            end
        end
        sizeTexts()
        settle()
        checkBand(page, name)
        dump(name)
    end
    -- The windows beside the settings: one scene per setup step (setup_look), and shared links: PUI_SHOT_PAGES="setup", and with ALL
    local function setup()
        local window = f
        C:Toggle()
        f = C:ShowInstaller(1)
        f:SetScale(1); f:ClearAllPoints(); f:SetPoint("CENTER", UI, "CENTER", 0, 0)
        local function scene(name)
            for _ = 1, 2 do
                sizeTexts(); settle()
                for _, fr in ipairs(frames) do
                    local sc = scripts[fr] and scripts[fr].OnSizeChanged
                    if sc and shown(fr) then pcall(sc, fr, rawget(fr, "__w"), rawget(fr, "__h")) end
                end
            end
            dump(name)
        end
        for i, st in ipairs(C.Installer.STEPS) do C:ShowInstaller(i); scene("setup_" .. st.key) end
        f:Hide()
        -- the window a chat link opens, in each of its states
        local look = { look = true, schema = ns.C.SCHEMA, title = "Moonlit raid", profile = { modules = { General = {
            theme = { preset = "silver", barTexture = "Glass", borderStyle = "pixel" } } } } }
        local whole = { schema = ns.C.SCHEMA, title = "Healer, everything", profile = { modules = { General = {}, Chat = {}, Bags = {} } } }
        for _, st in ipairs({ { step = "asking" }, { step = "loading", got = 5, pieces = 12 }, { step = "failed", reason = "SHARE_ERR_SILENT" },
            { step = "ready", payload = look, name = "look" }, { step = "ready", payload = whole, name = "profile" } }) do
            st.author, st.code = "Thalindra-Silvermoon", "PX-7K2M-Q9XA"
            f = C:ShowShare(st)
            sizeTexts(); C:ShowShare(st)
            scene("setup_share_" .. (st.name or st.step))
        end
        f:Hide(); f = window
    end
    -- the small windows over the game: an open list, the reload question, what is new and Layout mode's toolbar (with ALL, or "over")
    local function over()
        local window = f
        local function scene(name, frame)
            f = frame
            for _ = 1, 2 do sizeTexts(); settle() end
            dump("over_" .. name)
        end
        local box = env.CreateFrame("Frame", nil, UI)
        box:SetSize(300, 60); box:SetPoint("CENTER", UI, "CENTER", 0, 100)
        local dd = ns.Widgets:Dropdown(box, { { value = 1, label = "Phoenix frames" }, { value = 2, label = "Blizzard frames" },
            { value = 3, label = "None" } })
        dd:SetPoint("CENTER"); dd:SetValue(1)
        local cb = ns.Widgets:Checkbox(box); cb:SetPoint("LEFT", 8, 0); cb:SetValue(true)
        sizeTexts(); settle()
        scripts[dd].OnClick(dd)
        for _, fr in ipairs(frames) do if rawget(fr, "owner") == dd and fr ~= dd then scene("list", fr) end end
        scene("box", box); box:Hide()
        local ask = ns.Widgets:AskReload(); scene("reload", ask); ask:Hide()
        local news = ns.ShowWhatsNew(); scene("news", news); news:Hide()
        local log = ns.ShowChangelog(); scene("changelog", log); log:Hide()
        local bar = ns.modules.Movers and ns.modules.Movers:BuildToolbar()
        if bar then bar:Show(); if bar.Update then bar:Update() end; scene("layout", bar); bar:Hide() end
        local E, stack = ns.Errors, "[Core/Fonts.lua]:113: in function 'Face'\n[Phoenix_UI_Skins/Dress.lua]:41: in function <Dress.lua:38>"
        E:Record("error", "Core/Fonts.lua:113: FontString:SetFont(): Invalid font height (0.000000): height must be > 0", stack, "size = 0")
        E:Record("taint", "Interface action failed because of an AddOn", stack, "", "Phoenix_UI_Skins", 12)
        local bugs = ns.modules.Bugs:GetViewer(); bugs:Open(); scene("bugs", bugs); bugs:Hide()
        -- what was searched for, over a page with a title, tabs and a sample (25 Dec, Retail: all three showed through)
        local under = C:Show("GroupFrames")
        under:SetAlpha(1); arrange(under); sizeTexts(); settle()
        C:Search("pinned"); scene("search", window); C:Search("")
        f = window
    end
    if Follow then
        Follow.Run({ ns = ns, env = env, Geo = Geo, C = C, frames = frames, regions = regions, frameMethods = ctx.frameMethods,
            errors = ctx.errors, arrange = arrange, sizeTexts = sizeTexts, settle = settle, drawn = drawn, height = H0,
            made = function() return seq end, scripts = scripts })
        return
    end
    -- PUI_SHOT_HUD=1: the game screen itself, every part in its test state (needs PUI_SHOT_GAME)
    if os.getenv("PUI_SHOT_HUD") then
        if os.getenv("PUI_SHOT_THEME") then C:ApplyPreset(os.getenv("PUI_SHOT_THEME")) end
        ctx.World.Scenes({ ns = ns, env = env, ctx = ctx, UI = UI, frames = frames,
            scripts = scripts, Geo = Geo, settle = function() for _ = 1, 2 do sizeTexts(); settle() end end,
            dump = function(name) f = UI; dump(name) end, window = f })
        return
    end
    -- PUI_SHOT_BLIZZARD="groupfinder,character" | "all": Blizzard's own windows with Phoenix's look on them (tools/windows.py)
    if os.getenv("PUI_SHOT_BLIZZARD") then
        if os.getenv("PUI_SHOT_THEME") then C:ApplyPreset(os.getenv("PUI_SHOT_THEME")) end
        C:Toggle()
        dofile(os.getenv("PUI_SCENES") or (ctx.root or ".") .. "/tools/smoke/blizzard_scenes.lua")(ctx.Blizzard, { ns = ns, env = env, Geo = Geo, UI = UI, frames = frames, scripts = scripts,
            regions = regions, regionMethods = ctx.regionMethods, frameMethods = ctx.frameMethods, fire = ctx.fire, errors = ctx.errors,
            shoot = function(name, frame, beside, above) -- (how much stands to the right of the window, or on it, and belongs to it)
                f, S.beside, S.above = frame, beside, above
                for _ = 1, 2 do
                    sizeTexts(); settle()
                    for _, fr in ipairs(frames) do
                        local sc = scripts[fr] and scripts[fr].OnSizeChanged
                        if sc and shown(fr) then pcall(sc, fr, rawget(fr, "__w"), rawget(fr, "__h")) end
                    end
                end
                dump(name)
            end })
        return
    end
    -- PUI_SHOT_WINDOWS=1: Phoenix's versions of Blizzard's windows, each taken as its own test leaves it on the screen
    if os.getenv("PUI_SHOT_WINDOWS") then
        if os.getenv("PUI_SHOT_THEME") then C:ApplyPreset(os.getenv("PUI_SHOT_THEME")) end
        C:Toggle()
        local fm = ctx.frameMethods
        local hide, setShown = fm.Hide, fm.SetShown
        function S.Watch(label, fn)
            local name = "win_" .. label:gsub("^phoenix ", ""):gsub(" window$", ""):gsub(" ", "_")
            return function(...)
                local best = 0
                -- the fullest picture of the window wins: a test opens it, fills it and closes it, often more than once
                local function take(frame)
                    if Geo.parent[frame] ~= UI or rawget(frame, "__shown") == false or (frame:GetWidth() or 0) < 220 then return end
                    f = frame
                    local _, b = Geo.Rect(frame)
                    if not b then Geo.points[frame] = { { p = "CENTER", rel = UI, rp = "CENTER", x = 0, y = 0 } } end -- (hung on a stand-in)
                    for _ = 1, 2 do
                        sizeTexts(); settle()
                        for _, fr in ipairs(frames) do
                            local sc = scripts[fr] and scripts[fr].OnSizeChanged
                            if sc and shown(fr) then pcall(sc, fr, rawget(fr, "__w"), rawget(fr, "__h")) end
                        end
                    end
                    local n = 0
                    for r in pairs(regions) do if rawget(r, "__kind") and shown(r) then n = n + 1 end end
                    if n > best then best = n; dump(name) end
                end
                fm.Hide = function(self) take(self); return hide(self) end
                fm.SetShown = function(self, on) if not on then take(self) end; return setShown(self, on) end
                local ok, e = pcall(fn, ...)
                fm.Hide, fm.SetShown = hide, setShown
                if not ok then error(e, 0) end
            end
        end
        return
    end
    -- PUI_SHOT_THEME="moonlight": the pages in that theme
    if os.getenv("PUI_SHOT_THEME") then C:ApplyPreset(os.getenv("PUI_SHOT_THEME")) end
    local keys, named = {}, { home = "home" } -- named: a page's key by its name in small letters
    for _, g in ipairs(C:Groups()) do for _, key in ipairs(g.entries) do keys[#keys + 1] = key end end
    if not C:GroupOf("home") then keys[#keys + 1] = "home" end
    table.sort(keys)
    for _, key in ipairs(keys) do named[key:lower()] = key end
    for key in pairs(C.builders) do named[key:lower()] = named[key:lower()] or key end
    -- PUI_SHOT_PAGES="ALL": every page of the sidebar and every tab of each (page__tabN), for tools/smoke/layout_lint.py
    -- PUI_SHOT_LUA: Lua to run first (ns, env), such as another setting; PUI_SHOT_UNIT: the element to pick on the page
    if os.getenv("PUI_SHOT_LUA") then assert(loadstring("local ns, env = ...; " .. os.getenv("PUI_SHOT_LUA")))(ns, env) end
    local unit = os.getenv("PUI_SHOT_UNIT")
    local want = os.getenv("PUI_SHOT_PAGES") or ""
    if want == "ALL" then
        for _, key in ipairs(keys) do
            local ok, err = pcall(function()
                local page = C:Show(key)
                local n = page and page.tabs and #page.tabList or 1
                for i = 1, n do
                    if n > 1 then page.tabs.onChange(page.tabs, i) end
                    shoot(key, key:lower() .. (n > 1 and ("__tab" .. i) or ""))
                end
                if n > 1 then page.tabs.onChange(page.tabs, 1) end
            end)
            if not ok then ctx.errors[#ctx.errors + 1] = "picture of " .. key .. ": " .. tostring(err) end
        end
        setup()
        over()
        return
    end
    -- PUI_SHOT_PAGES="DamageMeter,UnitFrames__tab2,setup,over": those, one scene each (named as asked, in small letters)
    for word in want:gmatch("[^,%s]+") do
        local base, tab = word:match("^(.-)__tab(%d+)$")
        local key = named[(base or word):lower()]
        if word == "over" then
            over()
        elseif word == "setup" then
            setup()
        elseif not key then
            ctx.errors[#ctx.errors + 1] = "there is no page called " .. word
        else
            local page = C:Show(key)
            if unit and page.SelectUnit then page:SelectUnit(unit) end
            if tab and page.tabs then page.tabs.onChange(page.tabs, tonumber(tab)) end
            shoot(key, word:lower())
            if tab and page.tabs then page.tabs.onChange(page.tabs, 1) end
        end
    end
end

return S
