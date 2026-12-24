--[[ Blizzard's own windows inside the harness (tools/windows.py): built from the pinned UI source as data
    (tools/smoke/blizzard_xml.py) with their real sizes, anchors, layers, art and fonts, so Phoenix's look on them can be
    seen and checked offline. Blizzard's scripts do not run; the scenes at the end put in what a player would see (texts,
    items, list rows). Only the tab, nine-slice and title code of Blizzard_SharedXML is loaded as it is. ]]
local B = { scenes = {}, made = setmetatable({}, { __mode = "k" }) }
local env, Geo, regions, CreateFrame, data, atlases
local later, names = {}, setmetatable({}, { __mode = "k" })
local api = {} -- every widget method of the client, by name
local function real(self, k, defaults)
    if type(k) ~= "string" then return nil end
    local list = regions[self] and B.ctx.regionMethods or B.ctx.frameMethods
    if list[k] then return list[k] end
    if regions[self] and rawget(B.ctx.regionMethods, k) == nil and B.ctx.frameMethods[k] and Geo.regionToo[k] then return B.ctx.frameMethods[k] end
    if not api[k] then return nil end
    local v = defaults[k]
    return function() if type(v) == "table" then return unpack(v) end return v end
end
local KIND = { FontString = "text", ButtonText = "text", MaskTexture = "mask" }

local function set(o, k, v) rawset(o, k, v) end
local function method(o, k, fn) rawset(o, k, fn) end

local function nameOf(node, parent)
    if not node.n then return nil end
    local up, p = "", parent
    while p do if names[p] then up = names[p]; break end p = Geo.parent[p] end
    return (node.n:gsub("%$[pP]arent", up))
end

local function attach(o, node, parent)
    if parent and node.pk then set(parent, node.pk, o) end
    if parent and node.pa then
        local list = rawget(parent, node.pa)
        if not list then list = {}; set(parent, node.pa, list) end
        list[#list + 1] = o
    end
end

-- "$parent.Inset": from the object's own parent on; "CharacterFrameTab1", "$parentTab1": by name
local function target(o, a)
    if a.key then
        local at
        for step in a.key:gmatch("[^.]+") do
            if step == "$parent" then at = Geo.parent[at or o] else at = at and rawget(at, step) end
            if not at then return nil, a.key end
        end
        return at
    elseif a.to then
        local up, p = "", Geo.parent[o]
        while p do if names[p] then up = names[p]; break end p = Geo.parent[p] end
        local n = a.to:gsub("%$[pP]arent", up)
        return rawget(env, n) or rawget(_G, n), n
    end
    return Geo.parent[o]
end

local function anchor(o, list)
    later[#later + 1] = function()
        for _, a in ipairs(list) do
            local rel = target(o, a)
            if rel then o:SetPoint(a.p or "CENTER", rel, a.rp or a.p or "CENTER", a.x, a.y) end
        end
    end
end

---------------------------------------------------------------- font objects
-- As in the game: a text wears an object (and loses what was set on it by hand), a button three of them.
local Font = {}
Font.__index = Font
local wearers = setmetatable({}, { __mode = "k" }) -- [text] = its font object
local function newFont(name, f)
    f = f or {}
    return setmetatable({ name = name, file = "BLIZZARD", size = f.size or 12, flags = f.outline and "OUTLINE" or "", color = f.color or { 1, 1, 1 },
        jh = f.justifyH or "CENTER", jv = f.justifyV or "MIDDLE", shadow = f.shadow and { 0, 0, 0, 1 } or nil }, Font)
end
local function dressText(fs, o)
    fs:SetFont(o.file, o.size, o.flags)
    fs:SetTextColor(o.color[1], o.color[2], o.color[3], o.color[4] or 1)
    if not rawget(fs, "__ownJ") then set(fs, "__jh", o.jh); set(fs, "__jv", o.jv) end -- (set on the text itself, it stays)
    local s = o.shadow
    fs:SetShadowOffset(s and 1 or 0, s and -1 or 0)
    if s then fs:SetShadowColor(s[1], s[2], s[3], s[4]) end
end
function Font:Changed() for fs in pairs(self.worn or {}) do dressText(fs, self) end end
function Font:GetName() return self.name end
function Font:GetObjectType() return "Font" end
function Font:GetFont() return self.file, self.size, self.flags end
function Font:SetFont(file, size, flags)
    if (size or 0) <= 0 then error(("%s:SetFont(): Invalid font height (%f): height must be > 0"):format(self.name or "?", size or 0), 2) end
    self.file, self.size, self.flags = file, size, flags or ""
    for _, o in pairs(self.down or {}) do o:SetFont(file, size, flags) end
    self:Changed()
end
function Font:GetTextColor() return self.color[1], self.color[2], self.color[3], self.color[4] or 1 end
function Font:SetTextColor(r, g, b, a) self.color = { r, g, b, a or 1 }; self:Changed() end
function Font:SetShadowOffset() end
function Font:SetShadowColor(r, g, b, a) self.shadow = { r, g, b, a or 1 }; self:Changed() end
function Font:GetJustifyH() return self.jh end
function Font:GetJustifyV() return self.jv end
function Font:SetJustifyH(v) self.jh = v end
function Font:SetJustifyV(v) self.jv = v end
function Font:GetFontObjectForAlphabet() return self end
function Font:GetFontObject() return self.behind end
function Font:SetFontObject(o)
    self.behind = o
    self.file, self.size, self.flags, self.color, self.shadow = o.file, o.size, o.flags, o.color, o.shadow
    o.down = o.down or {}
    o.down[#o.down + 1] = self
end
local fontList = {}
local function fontObject(f)
    if type(f) == "table" and getmetatable(f) == Font then return f end
    local name = type(f) == "table" and f.name or f
    if not name then return newFont(nil, f) end
    if not fontList[name] then fontList[name] = newFont(name, data.fonts[name]); rawset(env, name, fontList[name]) end
    return fontList[name]
end
local function wear(fs, o)
    o = fontObject(o)
    local was = wearers[fs]
    if was and was.worn then was.worn[fs] = nil end
    wearers[fs] = o
    o.worn = o.worn or setmetatable({}, { __mode = "k" })
    o.worn[fs] = true
    dressText(fs, o)
end
local function textLook(o, font) if font then wear(o, font) end end

local function string(v) return type(v) == "string" and rawget(env, v) or v end

-- a size as the game answers it: what was set, else what the anchors make of it (0 until they can be solved)
local function sized(o)
    for i, k in ipairs({ "Width", "Height" }) do
        method(o, "Get" .. k, function(self)
            local own = rawget(self, i == 1 and "__w" or "__h")
            if own then return own end
            local v = select(i + 2, Geo.Rect(self))
            return v and v / Geo.EffectiveScale(self) or 0
        end)
    end
end

local region
local function fillRegion(r, node, parent)
    for _, i in ipairs(node.inh or {}) do if data.templates[i] then fillRegion(r, data.templates[i], parent) end end
    if node.t == "FontString" or node.t == "ButtonText" then
        textLook(r, node.font)
        if node.color then r:SetTextColor(node.color[1], node.color[2], node.color[3], 1) end
        if node.text then r:SetText(string(node.text)) end
        if node.wrap ~= nil then r:SetWordWrap(node.wrap) end
        if node.maxl then r:SetMaxLines(node.maxl) end
    else
        if node.file then r:SetTexture(node.file) end
        if node.atlas then r:SetAtlas(node.atlas, node.uas) end
        if node.tc then r:SetTexCoord(node.tc[1], node.tc[2], node.tc[3], node.tc[4]) end
        if node.color then
            local c = node.color
            if node.file or node.atlas or rawget(r, "__tex") then r:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
            else r:SetColorTexture(c[1], c[2], c[3], c[4] or 1) end
        end
        if node.blend then r:SetBlendMode(node.blend) end
        if node.th then r:SetHorizTile(true) end
        if node.tv then r:SetVertTile(true) end
    end
    if node.jh then r:SetJustifyH(node.jh) end
    if node.jv then r:SetJustifyV(node.jv) end
    if node.alpha then r:SetAlpha(node.alpha) end
    if node.hidden ~= nil then r:SetShown(not node.hidden) end
    if KIND[node.t] == "text" then -- a width of 0 means: as wide as the words
        method(r, "SetWidth", function(self, w) set(self, "__w", w and w > 0 and w or nil); set(self, "__autow", nil) end)
    end
    if node.size then if node.size[1] ~= 0 then r:SetWidth(node.size[1]) end if node.size[2] ~= 0 then r:SetHeight(node.size[2]) end end
    if node.anchors then set(r, "__placed", true); anchor(r, node.anchors) end
    if node.all then set(r, "__placed", true); r:SetAllPoints(parent) end
    for _, key in ipairs(node.masked or {}) do
        later[#later + 1] = function() local t = rawget(parent, key); if t then t:AddMaskTexture(r) end end
    end
end

function region(node, parent)
    local kind = KIND[node.t]
    local r
    if kind == "text" then r = parent:CreateFontString(nil, node.layer)
    elseif kind == "mask" then r = parent:CreateMaskTexture()
    else r = parent:CreateTexture(nil, node.layer, nil, node.sub) end
    B.made[r] = true
    set(r, "__real", real)
    local name = nameOf(node, parent)
    if name then names[r] = name; rawset(env, name, r); _G[name] = r end
    method(r, "GetName", function() return name end)
    local ty = kind == "text" and "FontString" or kind == "mask" and "MaskTexture" or "Texture"
    method(r, "GetObjectType", function() return ty end)
    method(r, "IsObjectType", function(_, t) return t == ty or t == "Region" end)
    if kind == "text" then set(r, "__wrap", true) else sized(r) end -- (texts wrap, unless told otherwise)
    fillRegion(r, node, parent)
    attach(r, node, parent)
    -- without anchors a picture fills its frame, and words stand in the middle of it
    if not rawget(r, "__placed") then
        if kind == "text" then r:SetPoint("CENTER", parent, "CENTER", 0, 0) else r:SetAllPoints(parent) end
    end
    local list = rawget(parent, "__regions")
    list[#list + 1] = r
    return r
end

local STATE = { NormalTexture = "Normal", PushedTexture = "Pushed", HighlightTexture = "Highlight", DisabledTexture = "Disabled",
    CheckedTexture = "Checked", DisabledCheckedTexture = "DisabledChecked", ThumbTexture = "Thumb", BarTexture = "Bar" }

local frame
local magic = {}
local function fill(f, node)
    node.t = node.t or rawget(f, "__type")
    for _, i in ipairs(node.inh or {}) do
        if i == "MagicButtonTemplate" then magic[#magic + 1] = f end
        if i == "ResizeLayoutFrame" then method(f, "IgnoreLayoutIndex", function() return true end) end
        if data.templates[i] then fill(f, data.templates[i]) end
    end
    for _, k in ipairs(node.kv or {}) do
        local v = k.v
        if k.ty == "number" then v = tonumber(v) elseif k.ty == "boolean" then v = v == "true"
        elseif k.ty == "global" then v = rawget(env, v) elseif k.ty == "nil" then v = nil end
        set(f, k.k, v)
    end
    if node.size then if node.size[1] ~= 0 then f:SetWidth(node.size[1]) end if node.size[2] ~= 0 then f:SetHeight(node.size[2]) end end
    if node.alpha then f:SetAlpha(node.alpha) end
    if node.scale then f:SetScale(node.scale) end
    if node.hidden ~= nil then f:SetShown(not node.hidden) end
    if node.strata and node.strata ~= "PARENT" then f:SetFrameStrata(node.strata) end
    if node.lvl then f:SetFrameLevel(node.lvl) end
    if node.ulp then f:SetFrameLevel(Geo.parent[f] and Geo.parent[f]:GetFrameLevel() or 1) end
    if node.id then set(f, "__id", node.id) end
    if node.anchors then f:ClearAllPoints(); anchor(f, node.anchors) end
    if node.all then f:SetAllPoints(Geo.parent[f]) end
    for _, r in ipairs(node.layers or {}) do region(r, f) end
    for _, k in ipairs({ "Normal", "Highlight", "Disabled" }) do if node[k .. "Font"] then set(f, "__font" .. k, fontObject(node[k .. "Font"])) end end
    for _, s in ipairs(node.states or {}) do
        if s.state == "ButtonText" then
            s.layer = "ARTWORK"
            set(f, "Text", rawget(f, "Text")) -- (its parentKey wins below)
            local t = region(s, f)
            set(f, "__btext", t)
        elseif s.state == "BarTexture" and node.t == "StatusBar" then
            f:SetStatusBarTexture(s.file or (s.atlas and "atlas:" .. s.atlas))
            local t = f:GetStatusBarTexture()
            method(t, "GetObjectType", function() return "Texture" end)
            if s.color then f:SetStatusBarColor(s.color[1], s.color[2], s.color[3]) end
            if s.pk then set(f, s.pk, t) end
        else
            local which = STATE[s.state]
            s.layer = which == "Highlight" and "HIGHLIGHT" or "ARTWORK"
            local old = rawget(f, "__st" .. which)
            if old then
                if s.anchors then old:ClearAllPoints() end -- (it filled the button)
                fillRegion(old, s, f)
            else
                local t = region(s, f)
                set(f, "__st" .. which, t)
                method(f, "Get" .. s.state, function() return t end)
                if which ~= "Normal" and which ~= "Highlight" and which ~= "Thumb" and which ~= "Bar" then t:Hide() end
            end
        end
    end
    for _, c in ipairs(node.frames or {}) do frame(c, f) end
    if node.text then set(f, "__btxt", string(node.text)) end
    if node.mixin then set(f, "__mixin", node.mixin) end
end

local BUTTON = { Button = true, CheckButton = true }
-- the font object a button's words wear now: resting, under the mouse, disabled
function B.State(f, over)
    local t = rawget(f, "__btext")
    if not t then return end
    local o = (not rawget(f, "__on") and rawget(f, "__fontDisabled")) or (over and rawget(f, "__fontHighlight")) or rawget(f, "__fontNormal")
    if o then wear(t, o) end
end
-- the mouse over a button, or gone again
function B.Hover(f, over)
    local s = B.ctx.scripts[f] and B.ctx.scripts[f][over and "OnEnter" or "OnLeave"]
    if s then s(f) end
    B.State(f, over)
end
function frame(node, parent)
    if node.parent and parent then parent = rawget(env, node.parent) or _G[node.parent] or parent end
    local name = nameOf(node, parent)
    B.building = true
    local f = CreateFrame(node.t, name, parent)
    B.building = false
    B.made[f] = true
    set(f, "__real", real)
    if name then names[f] = name; rawset(env, name, f); _G[name] = f end
    set(f, "__regions", {}); set(f, "__kids", {})
    local list = parent and rawget(parent, "__kids")
    if list then list[#list + 1] = f end
    method(f, "GetName", function() return name end)
    method(f, "GetObjectType", function() return node.t end)
    method(f, "IsObjectType", function(_, t) return t == node.t or t == "Frame" or (t == "Button" and node.t == "CheckButton") end)
    method(f, "GetParent", function(self) return Geo.parent[self] end)
    method(f, "GetID", function(self) return rawget(self, "__id") or 0 end)
    method(f, "SetID", function(self, i) set(self, "__id", i) end)
    method(f, "GetRegions", function(self) return unpack(rawget(self, "__regions")) end)
    method(f, "GetChildren", function(self) return unpack(rawget(self, "__kids")) end)
    method(f, "GetNumRegions", function(self) return #rawget(self, "__regions") end)
    method(f, "GetNumChildren", function(self) return #rawget(self, "__kids") end)
    -- what Phoenix or a script adds is found on the frame too, as in the game
    for _, k in ipairs({ "CreateTexture", "CreateFontString", "CreateMaskTexture" }) do
        method(f, k, function(self, ...)
            local r = B.ctx.frameMethods[k](self, ...)
            local l = rawget(self, "__regions")
            l[#l + 1] = r
            local ty = k == "CreateTexture" and "Texture" or k == "CreateFontString" and "FontString" or "MaskTexture"
            method(r, "GetObjectType", function() return ty end)
            return r
        end)
    end
    method(f, "SetParent", function(self, to)
        local old = Geo.parent[self] and rawget(Geo.parent[self], "__kids")
        for i = old and #old or 0, 1, -1 do if old[i] == self then table.remove(old, i) end end
        B.ctx.frameMethods.SetParent(self, to)
        Geo.Adopt(self, to)
        local new = to and rawget(to, "__kids")
        if new then new[#new + 1] = self end
    end)
    if node.t == "SimpleHTML" then -- (its words as one text, whatever their tag)
        local body
        local function words(self)
            if not body then
                body = self:CreateFontString(nil, "ARTWORK")
                body:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0); body:SetWidth(self:GetWidth()); body:SetWordWrap(true)
                body:SetFontObject("MailTextFontNormal"); body:SetJustifyH("LEFT")
                set(body, "isPhoenix", true)
            end
            return body
        end
        method(f, "SetText", function(self, t) words(self):SetText(t) end)
        method(f, "SetTextColor", function(self, _, ...) words(self):SetTextColor(...) end)
        method(f, "GetTextColor", function(self) return words(self):GetTextColor() end)
        -- As in the game (seen there on 25 Dec): the page has a font of its own for each kind of line, and the game's object is the
        -- one behind it. A kind nobody gave a font has nothing behind it and no height, and takes the font of the plain lines. The
        -- page's own font cannot be handed back to it.
        local kinds = {}
        local function kind(self, tag)
            if not kinds[tag] then
                kinds[tag] = newFont(nil, { size = 0 })
                if tag == "P" then kinds[tag]:SetFontObject(wearers[words(self)]) end
            end
            return kinds[tag]
        end
        method(f, "GetFontObject", function(self, tag) return kind(self, tag or "P") end)
        method(f, "SetFontObject", function(self, tag, o)
            if o == nil then tag, o = "P", tag end
            o = fontObject(o)
            for _, own in pairs(kinds) do
                if o == own then error("SimpleHTML:SetFontObject(): Can't create a font object loop", 2) end
            end
            kind(self, tag):SetFontObject(o)
            if tag ~= "P" then return end
            local w = words(self)
            w:SetFontObject(o); w:SetJustifyH("LEFT")
        end)
    end
    for _, which in ipairs({ "Normal", "Pushed", "Highlight", "Disabled" }) do
        method(f, "Set" .. which .. "Atlas", function(self, atlas)
            local t = rawget(self, "__st" .. which)
            if t then t:SetAtlas(atlas) end
        end)
    end
    set(f, "__on", true)
    method(f, "IsEnabled", function(self) return rawget(self, "__on") end)
    method(f, "SetEnabled", function(self, v)
        v = v and true or false
        local was = rawget(self, "__on")
        set(self, "__on", v)
        B.State(self)
        local s = was ~= v and B.ctx.scripts[self]
        s = s and s[v and "OnEnable" or "OnDisable"]
        if s then s(self) end
    end)
    if node.t == "CheckButton" then
        method(f, "GetChecked", function(self) return rawget(self, "__chk") or false end)
        method(f, "SetChecked", function(self, v)
            set(self, "__chk", v and true or false)
            local mark = rawget(self, "__stChecked")
            if mark then mark:SetShown(v and true or false) end
        end)
    end
    method(f, "Enable", function(self) self:SetEnabled(true) end)
    method(f, "Disable", function(self) self:SetEnabled(false) end)
    method(f, "GetNumPoints", function(self) return Geo.points[self] and #Geo.points[self] or 0 end)
    method(f, "GetPoint", function(self, i)
        local q = Geo.points[self] and Geo.points[self][i or 1]
        if q then return q.p, q.rel or Geo.parent[self], q.rp, q.x, q.y end
    end)
    attach(f, node, parent)
    fill(f, node)
    if node.scrollchild then
        set(f, "__scrolled", true)
        if not Geo.points[f] and not node.anchors then f:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0) end
    end
    if BUTTON[node.t] then
        local function label(self)
            local t = rawget(self, "__btext")
            if not t then
                t = region({ t = "FontString", layer = "ARTWORK" }, self)
                t:SetPoint("CENTER", self, "CENTER", 0, 0)
                set(self, "__btext", t)
                if rawget(self, "Text") == nil then set(self, "Text", t) end
                B.State(self) -- (words made late wear the button's font at once)
            end
            return t
        end
        method(f, "GetFontString", label)
        method(f, "SetText", function(self, t) label(self):SetText(t) end)
        method(f, "GetText", function(self) return label(self):GetText() end)
        method(f, "GetTextWidth", function(self) return label(self):GetStringWidth() end)
        method(f, "GetFontString", function(self) return rawget(self, "__btext") end)
        for _, k in ipairs({ "Normal", "Highlight", "Disabled" }) do
            method(f, "Get" .. k .. "FontObject", function(self) return rawget(self, "__font" .. k) end)
            method(f, "Set" .. k .. "FontObject", function(self, o) set(self, "__font" .. k, fontObject(o)); B.State(self) end)
        end
        if rawget(f, "__btext") or rawget(f, "__btxt") then
            label(f)
            B.State(f)
            if rawget(f, "__btxt") then label(f):SetText(rawget(f, "__btxt")) end
        end
    end
    return f
end

local function place()
    for _, fn in ipairs(later) do fn() end
    later = {}
    for _, f in ipairs(magic) do pcall(env.MagicButton_OnLoad, f) end -- (buttons in a window's corner move in a little)
    magic = {}
end

-- One more frame from a template, as CreateFrame(kind, name, parent, template) makes it.
function B.Create(kind, name, parent, template)
    local f = frame({ t = kind, n = name, inh = { template } }, parent)
    place()
    B.Finish()
    return f
end

-- what Blizzard's OnLoad scripts would have done for the shared pieces
local dressed = setmetatable({}, { __mode = "k" })
function B.Finish()
    for f in pairs(B.made) do
        if not dressed[f] and rawget(f, "__kids") then
            dressed[f] = true
            local up = Geo.parent[f]
            if up and (rawget(up, "NineSlice") == f or rawget(f, "layoutType") and rawget(f, "__mixin") == "NineSlicePanelMixin") then
                local layout = rawget(f, "layoutType") or rawget(up, "layoutType")
                if layout and rawget(env, "NineSliceUtil") then
                    if not Geo.points[f] then f:SetAllPoints(up) end
                    local l = env.NineSliceUtil.GetLayout(layout)
                    if l then local ok, e = pcall(env.NineSliceUtil.ApplyLayout, f, l); if not ok then print("  note: " .. tostring(e)) end end
                end
            end
            if rawget(f, "__mixin") == "PanelTopTabButtonMixin" then set(f, "isTopTab", true) end
            local back = rawget(f, "Background")
            if back and rawget(f, "TabGlow") and rawget(back, "__atlas") == "common-sidetab" and not rawget(f, "__w") then -- (SidePanelTabButtonMixin)
                f:SetSize(rawget(back, "__w"), rawget(back, "__h") - 5)
                f.Icon:ClearAllPoints(); f.Icon:SetPoint("CENTER", f, "CENTER", -3, 0)
            end
            if rawget(f, "LeftActive") and rawget(f, "Text") then env.PanelTemplates_TabResize(f, 0) end
            if rawget(f, "__mixin") == "UIPanelCloseButtonDefaultAnchorsMixin" then env.UIPanelCloseButtonDefaultAnchorsMixin.OnLoad(f) end
            local pane, icon, nine = rawget(f, "backgroundAtlas"), rawget(f, "iconAtlas"), rawget(f, "NineSlice")
            if pane and back and nine then -- (AuctionHouseBackgroundMixin)
                local x, y = rawget(f, "backgroundXOffset") or 0, rawget(f, "backgroundYOffset") or 0
                back:SetAtlas(pane, true); back:SetPoint("TOPLEFT", f, "TOPLEFT", x + 3, y - 3)
                nine:ClearAllPoints(); nine:SetPoint("TOPLEFT", f, "TOPLEFT", x, y); nine:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
            end
            if icon and rawget(f, "Icon") then -- (IconButtonMixin)
                f.Icon:SetAtlas(icon, rawget(f, "useAtlasSize"))
                local size = rawget(f, "iconSize")
                if size then f.Icon:SetSize(size, size) end
            end
            local font, words = rawget(f, "fontName"), rawget(f, "ScrollBox") and rawget(f.ScrollBox, "FontStringContainer")
            if font and words then words.FontString:SetFontObject(font) end -- (ScrollingFontMixin)
            local three = rawget(f, "atlasName") -- (ThreeSliceButtonMixin)
            if three and rawget(f, "Center") then
                f.Left:SetAtlas(three .. "-Left", true); f.Right:SetAtlas(three .. "-Right", true); f.Center:SetAtlas("_" .. three .. "-Center")
            end
        end
    end
end

local function blizzard(path)
    local chunk = assert(loadfile(B.source .. "/Interface/AddOns/" .. path))
    setfenv(chunk, env)
    local ok, e = pcall(chunk, "Blizzard", {})
    if not ok then print("  note: " .. path .. ": " .. tostring(e)) end
end

--[[ ctx: env, Geo, regions, regionMethods, frameMethods. From tools/windows.py: PUI_BLIZZARD_DATA (blizzard_xml.py), _ATLASES
    ({ name = { w, h, flags } }), _STRINGS (GlobalStrings), _WIDGETS (every widget method), _SOURCE (the UI source's root). ]]
function B.Load(ctx)
    -- the check changes the theme twice for every window: a module that has no part in these windows would repaint itself each time
    if os.getenv("PUI_BLIZZARD_CHECK") then
        local PART, off = { Skins = true, ItemLevel = true, GroupFinder = true, Quests = true }, {}
        for _, list in ipairs({ ctx.ns.Plugins.list, ctx.ns.moduleList }) do
            for _, m in ipairs(list) do if not PART[m.key] then off[m.key] = { enabled = false } end end
        end
        rawset(ctx.env, "PhoenixUIDB", { schema = ctx.ns.C.SCHEMA, profiles = { Default = { modules = off } } })
    end
    local files = {}
    for _, k in ipairs({ "data", "atlases", "strings", "widgets", "source" }) do files[k] = os.getenv("PUI_BLIZZARD_" .. k:upper()) end
    env, Geo, regions, CreateFrame = ctx.env, ctx.Geo, ctx.regions, ctx.env.CreateFrame
    B.source, B.ctx = files.source, ctx
    local w = assert(io.open(files.widgets)):read("*a")
    for k in w:gmatch('"([A-Z]%w+)"') do api[k] = true end
    -- placing, showing and fading are the same call on a frame and on a region
    Geo.regionToo = {}
    for _, k in ipairs({ "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize", "SetWidth", "SetHeight", "GetWidth", "GetHeight", "GetSize",
        "Show", "Hide", "SetShown", "IsShown", "SetScale", "GetScale", "SetParent", "GetEffectiveScale", "GetRect" }) do Geo.regionToo[k] = true end
    data, atlases = dofile(files.data), dofile(files.atlases)
    local strings = assert(loadfile(files.strings))
    local keep = setmetatable({}, { __newindex = function(_, k, v) rawset(env, k, v) end })
    rawset(keep, "_G", keep)
    setfenv(strings, keep)
    pcall(strings)
    for name in pairs(data.fonts) do fontObject(name) end
    rawset(env, "CreateFont", function(name) fontList[name] = newFont(name); return fontList[name] end)
    rawset(env, "CreateFontFamily", function(name, members)
        fontList[name] = newFont(name, { size = members[1].height })
        fontList[name]:SetFont(members[1].file, members[1].height, members[1].flags)
        return fontList[name]
    end)
    local rm = ctx.regionMethods
    rm.SetFontObject = wear
    rm.GetFontObject = function(self) return wearers[self] end
    local justify = rm.SetJustifyH
    rm.SetJustifyH = function(self, j) set(self, "__ownJ", true); justify(self, j) end
    local function visible(o) -- (shown, and all that is around it)
        while o and o ~= ctx.UI do if rawget(o, "__shown") == false then return false end; o = Geo.parent[o] end
        return true
    end
    rm.IsVisible, ctx.frameMethods.IsVisible = visible, visible
    rm.GetNumPoints = function(self) return Geo.points[self] and #Geo.points[self] or 0 end
    rm.GetPoint = function(self, i)
        local q = Geo.points[self] and Geo.points[self][i or 1]
        if q then return q.p, q.rel or Geo.parent[self], q.rp, q.x, q.y end
    end
    rm.GetJustifyH = function(self) return rawget(self, "__jh") or "CENTER" end
    rm.GetJustifyV = function(self) return rawget(self, "__jv") or "MIDDLE" end
    rm.SetHorizTile = function(self, v) set(self, "__th", v and true or nil) end
    rm.SetVertTile = function(self, v) set(self, "__tv", v and true or nil) end
    rm.SetAtlas = function(self, name, size)
        local a = atlases[name] or atlases[tostring(name):lower()]
        set(self, "__atlas", name)
        set(self, "__tex", name and "atlas:" .. tostring(name) or nil)
        set(self, "__tc", nil)
        if a and size then self:SetSize(a[1], a[2]) end
    end
    rm.GetAtlas = function(self) return rawget(self, "__atlas") end
    -- Files have IDs: a texture never tells the path it was given (GetTextureFilePath answers "FileData ID 374155").
    local ids, paths, last = {}, {}, 900000000
    local function fileID(path)
        local id = ids[path]
        if id then return id end
        local key = path:lower():gsub("/", "\\"):gsub("%.%w+$", "")
        if not ids[key] then last = last + 1; ids[key], paths[last] = last, path end
        ids[path] = ids[key]
        return ids[key]
    end
    rawset(env, "GetFileIDFromPath", fileID)
    local setTexture = rm.SetTexture
    rm.SetTexture = function(self, t, ...)
        set(self, "__atlas", nil)
        return setTexture(self, paths[tonumber(t) or 0] or t, ...)
    end
    rm.GetTextureFileID = function(self)
        local t = rawget(self, "__tex")
        if type(t) ~= "string" or t == "WHITE" or t:find("^atlas:") then return nil end
        return tonumber(t) or fileID(t)
    end
    rm.GetTexture = rm.GetTextureFileID
    rm.GetTextureFilePath = function(self) local id = self:GetTextureFileID(); return id and "FileData ID " .. id or nil end
    -- (what the pictures are drawn from, for the checks)
    function B.ArtOf(o)
        local t = rawget(o, "__atlas") or rawget(o, "__tex")
        return type(t) == "string" and t ~= "WHITE" and t:lower():gsub("^atlas:", ""):gsub("/", "\\") or nil
    end
    rawset(env, "C_Texture", { GetAtlasInfo = function(name)
        local a = atlases[name] or atlases[tostring(name):lower()]
        return a and { width = a[1], height = a[2], tilesHorizontally = a[3] % 8 >= 4, tilesVertically = a[3] % 4 >= 2, file = a[4],
            leftTexCoord = a[5], rightTexCoord = a[6], topTexCoord = a[7], bottomTexCoord = a[8] } or nil
    end })
    rawset(env, "GetFinalNameFromTextureKit", function(fmt, kit) return kit and fmt:format(kit) or fmt end)
    rawset(env, "GetAppropriateTooltip", function() return { IsOwned = function() return false end } end)
    -- global functions can be hooked by name here
    local hook = env.hooksecurefunc
    rawset(env, "hooksecurefunc", function(t, name, fn)
        if type(t) == "string" then
            local old = rawget(env, t) or _G[t]
            if type(old) == "function" then rawset(env, t, function(...) old(...); name(...) end) end
            return
        end
        -- (an inherited method can be hooked as well: every frame and picture has its own from then on)
        if type(t) == "table" and type(rawget(t, name)) ~= "function" and type(t[name]) == "function" then
            local own = t[name]
            rawset(t, name, function(...) return own(...) end)
        end
        return hook(t, name, fn)
    end)
    local create = env.CreateFrame
    rawset(env, "CreateFrame", function(kind, name, parent, ...)
        local f = create(kind, name, parent, ...)
        local kids = type(parent) == "table" and rawget(parent, "__kids")
        if kids and not B.building then
            kids[#kids + 1] = f
            set(f, "__real", real) -- (what it does not have is nil here too)
            method(f, "GetObjectType", function() return kind end)
            method(f, "GetParent", function(self) return Geo.parent[self] end)
            if not rawget(f, "__regions") then method(f, "GetRegions", function() end); method(f, "GetChildren", function() end) end
        end
        return f
    end)
    blizzard("Blizzard_SharedXML/NineSlice.lua")
    blizzard("Blizzard_SharedXML/Mainline/NineSliceLayouts.lua")
    blizzard("Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.lua")
    if files.source:find("forever") then blizzard("Blizzard_SharedXML/Camelot/SharedUIPanelTemplates.lua") end
end

-- A frame the game keeps for itself: it says that it is, and any other question to it is an error (24 Dec, Retail).
local function closed()
    return setmetatable({ IsForbidden = function() return true end }, { __index = function(_, k)
        return function() error(("calling '%s' on bad self (Attempt to access forbidden object from code tainted by an AddOn)"):format(k), 2) end
    end })
end

function B.Build()
    B.has = {} -- [name] = this game has the window (the harness's own stand-ins do not count)
    for _, w in ipairs(data.windows) do
        if w.closed then
            rawset(env, w.n, closed()); _G[w.n] = rawget(env, w.n)
        else
            local parent = w.parent and (rawget(env, w.parent) or _G[w.parent]) or env.UIParent
            frame(w, parent)
            if w.n then B.has[w.n] = true end
        end
    end
    place()
    B.Finish()
end

B.File = blizzard
B.Region = function(f, kind, layer) return region({ t = kind, layer = layer or "ARTWORK" }, f) end
return B
