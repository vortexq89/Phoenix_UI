local _, ns = ...
local L, W, Skin = ns.L, ns.Widgets, ns.Skin
local Config = ns.Config

--[[ Phoenix Studio, step S1 (docs/STUDIO.md): the Unit Frames page as a place where you change the frames by touching
    them. The frames are drawn by the real builder (the "unitframe" preview), Player and Target side by side as in the
    game, on a canvas across the page. Every part the preview marks as a hot spot (name, health text, portrait, health
    and power bars, auras …) is listed on the left and can be clicked on the frame; the chosen part keeps an accent
    outline and its settings, and only its settings, open on the right: the inspector is an ordinary schema page built
    from the Unit Frames rows whose keys belong to that part, scoped to that frame. Nothing here writes a setting
    itself; the rows do, with Undo, exactly as on the full page ("All settings"). ]]
local Studio = {}
Config.Studio = Studio

local PAD, HEAD_H, PICK_H, PARTS_W, GAP = 45, 92, 40, 210, 24
local CANVAS_MIN, CANVAS_MAX = 150, 330
local MODULE = "UnitFrames"

-- The frame's own size and place: the part the frame's body stands for.
local FRAME_KEYS = { "width", "height", "scale", "texture", "point", "x", "y", "strata", "spacing" }

-- The setting keys (under units.@.) a part's hot spot key stands for.
function Studio.PrefixesFor(key)
    local leaf = type(key) == "string" and key:match("^units%.@%.(.+)$")
    if not leaf then return {} end
    if leaf == "width" then return FRAME_KEYS end
    local head = leaf:match("^([^.]+)")
    -- one text: what it shows (tags.health) and its font, size and place (health, exact name: "power" must not
    -- take the power bar's rows)
    if head == "tags" then return { leaf, "=" .. leaf:sub(6) } end
    if head == "bar" then return { "bar", "absorb" } end -- the health bar and the shield drawn on it
    return { head }
end

-- true when a row's key belongs to one of the prefixes: the prefix itself, a field under it (bar.texture) or a
-- longer name made from it (portrait → portraitSize).
function Studio.Matches(itemKey, prefixes)
    local leaf = type(itemKey) == "string" and itemKey:match("^units%.@%.(.+)$")
    if not leaf then return false end
    for _, p in ipairs(prefixes) do
        local exact = p:sub(1, 1) == "="
        if exact then p = p:sub(2) end
        if leaf:sub(1, #p) == p then
            local nextChar = leaf:sub(#p + 1, #p + 1)
            if nextChar == "" or nextChar == "." or (not exact and nextChar:match("%u")) then return true end
        end
    end
    return false
end

local function schemaOf()
    local src = ns.options[MODULE]
    if type(src) == "function" then src = src() end
    return src or {}
end

-- The Unit Frames rows of one part, with the section headers they sit under and the scope row (the "@" rows need
-- it). Tabs and the page preview are left out: the inspector is one plain list.
function Studio.Schema(key)
    local prefixes, out, header = Studio.PrefixesFor(key), {}, nil
    for _, item in ipairs(schemaOf()) do
        local t = item.type
        if t == "scope" then
            out[#out + 1] = item
        elseif t == "header" then
            header = item
        elseif t ~= "tab" and t ~= "preview" and Studio.Matches(item.key, prefixes) then
            if header then out[#out + 1] = header; header = nil end
            out[#out + 1] = item
        end
    end
    return out
end

local function unitValues()
    for _, item in ipairs(schemaOf()) do
        if item.type == "scope" then
            local v = item.values
            if type(v) == "function" then v = v(ns.modules[MODULE]) end
            return v or {}
        end
    end
    return {}
end

local function labelOf(unit)
    for _, v in ipairs(unitValues()) do if v.value == unit then return L[v.label] or v.label end end
    return unit
end

local function partName(key, hot)
    if key == "units.@.width" then return L.STUDIO_FRAME end
    return (hot and hot.tip) or key:match("[^.]+$")
end

---------------------------------------------------------------- the page
local function build(parent)
    local m = ns.modules[MODULE]
    local page = CreateFrame("Frame", nil, parent)
    page.studio = true
    if not m then return page end
    local st = { pages = {}, stages = {}, slots = {}, rows = {} }
    page.st = st

    -- header: title, one line, and the way back to the full list of settings
    local h = CreateFrame("Frame", nil, page)
    h:SetPoint("TOPLEFT"); h:SetPoint("TOPRIGHT"); h:SetHeight(HEAD_H)
    if Config.DragHandle then Config.DragHandle(h) end
    h.title = W.Text(h, "title", "text.primary")
    h.title:SetPoint("TOPLEFT", PAD, -26)
    h.title:SetText(L.STUDIO_UF)
    h.desc = W.Text(h, "desc", "text.secondary")
    h.desc:SetPoint("TOPLEFT", h.title, "BOTTOMLEFT", 0, -6)
    h.desc:SetPoint("TOPRIGHT", h, "TOPRIGHT", -240, -60)
    h.desc:SetJustifyH("LEFT"); h.desc:SetWordWrap(false)
    h.desc:SetText(L.STUDIO_UF_DESC)
    h.all = W:Button(h, L.STUDIO_ALL, "secondary", "cog")
    h.all:SetPoint("TOPRIGHT", -40, -54)
    h.all.onClick = function() Config:Show(MODULE) end
    Skin:Register(h, function(self)
        Skin:Text(self.title, "title", "text.primary", 26)
        Skin:Text(self.desc, "desc", "text.secondary")
    end)
    page.header = h

    -- which frames the canvas shows: Player + Target together, or one other frame
    local picks = { { value = "pair", label = L.STUDIO_PAIR } }
    for _, v in ipairs(unitValues()) do
        if v.value ~= "player" and v.value ~= "target" then picks[#picks + 1] = { value = v.value, label = L[v.label] or v.label } end
    end
    page.picker = W:Chips(page, picks, nil, { segmented = true })
    page.picker:SetPoint("TOPLEFT", PAD, -HEAD_H)
    page.picker:SetValue("pair")

    -- the canvas: a sunken well across the page, the frames at their real size in it
    st.canvas = CreateFrame("Frame", nil, page)
    st.canvas.isSample = true -- the real frames at the player's own sizes (design lint)
    st.canvas:SetPoint("TOPLEFT", PAD, -(HEAD_H + PICK_H))
    st.canvas:SetPoint("TOPRIGHT", -PAD, -(HEAD_H + PICK_H))
    st.canvas:SetHeight(200)
    Skin:Register(st.canvas, function(self)
        Skin:Panel(self, "sunken", { border = "border.subtle", round = W.EUI.radius.card })
    end)

    -- under it: the parts on the left, the chosen part's settings on the right
    st.parts = W:Scroll(page)
    st.parts:SetPoint("TOPLEFT", st.canvas, "BOTTOMLEFT", 0, -16)
    st.parts:SetPoint("BOTTOM", 0, 8)
    st.parts:SetWidth(PARTS_W)
    st.inspect = CreateFrame("Frame", nil, page)
    st.inspect:SetPoint("TOPLEFT", st.canvas, "BOTTOMLEFT", PARTS_W + GAP, -16)
    st.inspect:SetPoint("BOTTOMRIGHT", 0, 0)
    st.inspect.edge = W.Texture(st.inspect, "BORDER")
    st.inspect.edge:SetWidth(1)
    st.inspect.edge:SetPoint("TOPLEFT", -GAP / 2, 0); st.inspect.edge:SetPoint("BOTTOMLEFT", -GAP / 2, 8)
    st.inspect.title = W.Text(st.inspect, "heading", "text.primary")
    st.inspect.title:SetPoint("TOPLEFT", 4, -4)
    st.inspect.hint = W.Text(st.inspect, "desc", "text.muted")
    st.inspect.hint:SetPoint("TOPLEFT", 4, -6)
    st.inspect.hint:SetPoint("TOPRIGHT", -PAD, -6)
    st.inspect.hint:SetJustifyH("LEFT")
    st.inspect.hint:SetText(L.STUDIO_PICK)
    Skin:Register(st.inspect, function(self)
        W.Color(self.edge, "border.subtle")
        Skin:Text(self.title, "heading", "text.primary", 16)
        Skin:Text(self.hint, "desc", "text.muted")
    end)

    -- the outline that stays on the chosen part (a hot spot's own edge shows only while it is hovered)
    st.sel = CreateFrame("Frame", nil, st.canvas)
    st.sel:Hide()
    st.selName = W.Text(st.sel, "small", "accent.primary")
    st.selName:SetPoint("BOTTOMLEFT", st.sel, "TOPLEFT", 1, 3)
    Skin:Register(st.sel, function(self)
        Skin:Border(self, "accent.primary", 2)
        Skin:Text(st.selName, "small", "accent.primary")
    end)

    -- one stage per frame, drawn by the real builder, centred in its own slot of the canvas
    local function stageFor(unit)
        local s = st.stages[unit]
        if s then return s end
        local slot = CreateFrame("Frame", nil, st.canvas)
        st.slots[unit] = slot
        local host = {
            scope = { unit = unit },
            Targets = function() return { unit } end,
            Layout = function() page:Layout() end, -- the stage measured new content: fit it again
        }
        s = ns.Previews:Create("unitframe", slot, m, host)
        s:SetPoint("CENTER", slot, "CENTER", 0, 0)
        s.onHot = function(key, hot) Studio.Select(page, unit, key, hot) end
        -- the parts follow the settings: a part switched off leaves the list, one switched on joins it
        local redraw = s.Redraw
        function s:Redraw(...)
            redraw(self, ...)
            if page:IsVisible() then page:BuildParts() end
        end
        st.stages[unit] = s
        return s
    end

    function page:Units()
        local v = self.picker:GetValue()
        if v == "pair" then return { "player", "target" } end
        return { v }
    end

    function page:Layout()
        local cw = st.canvas:GetWidth() or 0
        if cw <= 0 then return end
        local units = self:Units()
        local shown = {}
        for _, unit in ipairs(units) do shown[unit] = true end
        for unit, slot in pairs(st.slots) do if not shown[unit] then slot:Hide() end end
        -- the frames side by side as in the game; a stage scales itself down only when its frame would not fit
        local slotW = math.floor((cw - GAP * (#units + 1)) / #units)
        local tallest = 0
        for i, unit in ipairs(units) do
            local s = stageFor(unit)
            local slot = st.slots[unit]
            slot:Show()
            local scale = s:Fit(slotW) or 1
            s:SetWidth(slotW / scale)
            tallest = math.max(tallest, (s:GetHeight() or 0) * scale)
            slot:ClearAllPoints()
            slot:SetPoint("TOPLEFT", st.canvas, "TOPLEFT", GAP + (i - 1) * (slotW + GAP), 0)
            slot:SetPoint("BOTTOM", st.canvas, "BOTTOM", 0, 0)
            slot:SetWidth(slotW)
        end
        local ch = math.max(CANVAS_MIN, math.min(CANVAS_MAX, math.ceil(tallest + 56)))
        if math.abs((st.canvas:GetHeight() or 0) - ch) > 1 then st.canvas:SetHeight(ch) end
        self:BuildParts()
        local p = st.current and st.pages[st.current.unit .. "|" .. st.current.key]
        if p and p:IsShown() and p.Layout then p:Layout() end
    end

    -- the parts list: every hot spot of every shown frame, under the frame's name
    function page:BuildParts()
        local c = st.parts.child
        c:SetWidth(PARTS_W)
        for _, r in ipairs(st.rows) do r:Hide() end
        local y, n = 0, 0
        local function row(label, heading)
            n = n + 1
            local r = st.rows[n]
            if not r then
                r = CreateFrame("Button", nil, c)
                r.bg = W.Texture(r, "BACKGROUND", 0)
                r.bg:SetAllPoints()
                r.bar = W.Texture(r, "ARTWORK", 1)
                r.bar:SetWidth(2)
                r.bar:SetPoint("TOPLEFT"); r.bar:SetPoint("BOTTOMLEFT")
                r.text = W.Text(r, "body", "text.secondary")
                r.text:SetPoint("LEFT", 14, 0)
                r.text:SetPoint("RIGHT", -8, 0)
                r.text:SetJustifyH("LEFT"); r.text:SetWordWrap(false)
                r:SetScript("OnEnter", function(self)
                    if self.heading then return end
                    self.bg:SetColorTexture(1, 1, 1, 0.04)
                    if self.hot and self.hot.edge then self.hot.edge:Show() end -- show where the part is
                end)
                r:SetScript("OnLeave", function(self)
                    if self.hot and self.hot.edge then self.hot.edge:Hide() end
                    self:Paint()
                end)
                r:SetScript("OnClick", function(self)
                    if self.heading or not self.hot then return end
                    PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
                    Studio.Select(page, self.unit, self.key, self.hot)
                end)
                function r:Paint()
                    local on = st.current and not self.heading and st.current.unit == self.unit and st.current.key == self.key
                    self.bg:SetColorTexture(1, 1, 1, on and 0.06 or 0)
                    if on then W.Color(self.bar, "accent.primary", 1) else self.bar:SetColorTexture(0, 0, 0, 0) end
                    if self.heading then
                        Skin:Text(self.text, "heading", "text.muted", 11)
                    else
                        Skin:Text(self.text, "body", on and "text.primary" or "text.secondary")
                    end
                end
                st.rows[n] = r
            end
            r.heading, r.unit, r.key, r.hot = heading, nil, nil, nil
            r:SetHeight(heading and 30 or 28)
            r.text:ClearAllPoints()
            r.text:SetPoint(heading and "BOTTOMLEFT" or "LEFT", heading and 2 or 14, heading and 6 or 0)
            r.text:SetPoint(heading and "BOTTOMRIGHT" or "RIGHT", -8, heading and 6 or 0)
            r.text:SetText(heading and label:upper() or label)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -y)
            r:SetPoint("TOPRIGHT", c, "TOPRIGHT", 0, -y)
            r:Show()
            y = y + r:GetHeight()
            return r
        end
        for _, unit in ipairs(self:Units()) do
            local s = st.stages[unit]
            if s then
                row(labelOf(unit), true)
                local seen = {}
                for _, hot in ipairs(s.hots or {}) do
                    if hot:IsShown() and hot.key and not seen[hot.key] then
                        seen[hot.key] = true
                        local r = row(partName(hot.key, hot))
                        r.unit, r.key, r.hot = unit, hot.key, hot
                    end
                end
                y = y + 8
            end
        end
        for i = 1, n do st.rows[i]:Paint() end
        c:SetHeight(math.max(1, y))
        st.parts:UpdateBar()
    end

    page.picker.onChange = function()
        st.current = nil
        st.sel:Hide()
        Studio.Inspect(page)
        page:Layout()
    end
    st.canvas:HookScript("OnSizeChanged", function() if page:IsVisible() then page:Layout() end end)
    function page:Refresh() self:Layout() end
    page:SetScript("OnShow", function() page:Layout() end)
    return page
end

-- Choose a part: outline it on the frame, mark it in the list, open its settings.
function Studio.Select(page, unit, key, hot)
    local st = page.st
    st.current = { unit = unit, key = key }
    if hot and hot:IsShown() then
        st.sel:SetParent(hot:GetParent())
        st.sel:ClearAllPoints()
        st.sel:SetPoint("TOPLEFT", hot, "TOPLEFT", -3, 3)
        st.sel:SetPoint("BOTTOMRIGHT", hot, "BOTTOMRIGHT", 3, -3)
        st.sel:SetFrameLevel(hot:GetFrameLevel() + 2)
        st.selName:SetText(partName(key, hot))
        st.sel:Show()
        Skin:Reapply()
    end
    for _, r in ipairs(st.rows) do if r:IsShown() then r:Paint() end end
    Studio.Inspect(page, unit, key, hot)
end

-- The inspector: the part's rows as a schema page of their own, kept per frame and part.
function Studio.Inspect(page, unit, key, hot)
    local st = page.st
    for _, p in pairs(st.pages) do p:Hide() end
    local box = st.inspect
    if not (unit and key) then
        box.title:SetText("")
        box.hint:Show()
        return
    end
    box.hint:Hide()
    box.title:SetText(labelOf(unit) .. "  \226\128\186  " .. partName(key, hot))
    local id = unit .. "|" .. key
    local p = st.pages[id]
    if not p then
        p = Config.BuildSchemaPage(box, ns.modules[MODULE], Studio.Schema(key))
        p.header:Hide()
        p.headerH = 0
        if p.scope then
            p.scope.unit = unit
            if p.scope.bar then p.scope.bar:Hide() end
        end
        wipe(p.tops)
        p:ClearAllPoints()
        -- the schema page keeps its own page margin (PAD) on the left: pull it back so the rows line up with
        -- the title
        p:SetPoint("TOPLEFT", box, "TOPLEFT", 4 - PAD, -30)
        p:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
        st.pages[id] = p
    end
    p:Show()
    if p.Refresh then p:Refresh() end
    if p.Layout then p:Layout() end
end

Config:RegisterPage("ufstudio", build, { label = "STUDIO_UF", icon = "editmode" })
