local _, ns = ...
local P, Skin, Media = ns.Previews, ns.Skin, ns.Media

--[[ The bar picked in the scope bar shows the spells really on that bar (GetActionTexture, the pet and
    stance info) at its real size; it is only scaled down to fit the panel, and the label says by how much.
    The bar is laid out by ActionBars.Layout (the function the real bars use) and dressed
    by the module's own Dress/StyleButton, with sample states: out of range, not enough power, unusable, on
    cooldown, a proc glow and the assisted-combat highlight. A bar with nothing on it shows sample spells and says so. ]]
local STAGE_W, STAGE_H = 440, 132

-- Retail has these in C_ActionBar, Forever as globals; looked up by name so both flavors lint clean.
local function api(name)
    local ns_ = _G["C_ActionBar"]
    local fn = (type(ns_) == "table" and ns_[name]) or _G[name]
    return type(fn) == "function" and fn or nil
end
local function apiPage() local fn = api("GetActionBarPage"); return fn and fn() end
local function apiTexture(slot) local fn = api("GetActionTexture"); return fn and fn(slot) end

-- What is really in slot i of a bar: { tex, key } or nil for an empty slot.
local function actionSlot(def, i)
    if not def then return nil end
    if def.kind == "pet" then
        if not GetPetActionInfo then return nil end
        local _, tex = GetPetActionInfo(i)
        return tex and { tex = tex } or nil
    elseif def.kind == "stance" then
        if not GetShapeshiftFormInfo or i > (GetNumShapeshiftForms and GetNumShapeshiftForms() or 0) then return nil end
        local tex = GetShapeshiftFormInfo(i)
        return tex and { tex = tex } or nil
    elseif def.kind == "items" then
        return nil
    end
    local page = def.page or (apiPage() or 1) or 1
    local slot = (page - 1) * 12 + i
    local tex = apiTexture(slot)
    if not tex then return nil end
    local real = def.prefix and _G[def.prefix .. i]
    local hk = real and real.HotKey and real.HotKey:GetText()
    if hk == RANGE_INDICATOR then hk = nil end
    return { tex = tex, real = true, keyText = hk }
end

-- An empty bar still shows its shape, with sample spells on it (and a few empty slots when those are asked for).
local function sampleSlot(i, n, empty)
    if empty and i > math.max(1, math.floor(n * 2 / 3)) then return nil end
    return { tex = P.SAMPLE.icons[(i - 1) % #P.SAMPLE.icons + 1] }
end
local function barIsEmpty(def, n)
    for i = 1, n do if actionSlot(def, i) then return false end end
    return true
end

local function button(parent, i)
    local b = P.Icon(parent, 36, i)
    b.hotkey, b.count, b.macro = P.Text(b), P.Text(b), P.Text(b)
    b.shade = b:CreateTexture(nil, "OVERLAY", nil, 1)
    b.shade:SetTexture(Media.textures.WHITE)
    b.shade:SetPoint("BOTTOMLEFT"); b.shade:SetPoint("BOTTOMRIGHT")
    return b
end

local function hotkeyText(m, key)
    if m.db.shortHotkeys then return m.ShortKey(key) end
    return (key:gsub("SHIFT%-", "s-"):gsub("CTRL%-", "c-"):gsub("BUTTON", "M"))
end

local function dress(m, btn, s)
    local db = m.db
    if db.style then
        m:Dress(btn, btn.tex, nil, { btn.shade })
    else
        btn.tex:SetTexCoord(0, 1, 0, 1)
        Skin:BorderSpec(btn, { style = "none", shadow = "none" })
    end
    m:StyleButton(btn, btn.tex, btn.hotkey, btn.count, btn.macro, true)
    btn.tex:SetShown(s ~= nil)
    if s and s.tex then btn.tex:SetTexture(s.tex) end
    btn.hotkey:SetText(s and (s.keyText or (s.key and hotkeyText(m, s.key))) or "")
    btn.hotkey:SetShown(db.hotkeys)
    btn.count:SetText(s and s.count or "")
    btn.macro:SetText(s and s.macro or "")
    btn.macro:SetShown(db.macroText)
end

-- Range, power and unusable tints on the icon, the hotkey or both (power and unusable always tint the icon).
local function feedback(m, btn, s)
    local db = m.db
    local state = s and s.state
    if state == "range" and not db.rangeTint then state = nil end
    local r, g, b = 1, 1, 1
    if state then r, g, b = m:FeedbackColor(state) end
    local target = db.feedback.target
    local onIcon = target ~= "hotkey" or state == "power" or state == "unusable"
    if onIcon then btn.tex:SetVertexColor(r, g, b) else btn.tex:SetVertexColor(1, 1, 1) end
    if state and target ~= "icon" then btn.hotkey:SetTextColor(r, g, b) end
end

local function cooldown(m, btn, part, h)
    local db = m.db
    if part then
        btn.shade:SetHeight(math.max(1, h * part))
        btn.shade:SetVertexColor(0, 0, 0, db.feedback.swipeAlpha)
        btn.shade:Show()
        btn.tex:SetDesaturated(db.desatCooldown)
        btn.tex:SetAlpha(db.cooldownAlpha)
    else
        btn.shade:Hide()
        btn.tex:SetDesaturated(false)
        btn.tex:SetAlpha(1)
    end
end

-- Proc and assist glows; Blizzard's own art is drawn as the closest Phoenix glow in the mock.
local function glows(m, btn, s)
    local fb = m.db.feedback
    if s and s.proc and fb.proc ~= "none" then
        local r, g, b = Skin:SpecColor(fb.procColor, "accent.glow")
        ns.Glow:Show(btn, fb.proc == "blizzard" and "button" or fb.proc, r, g, b, 1)
    else
        ns.Glow:Hide(btn)
    end
    if s and s.assist and fb.assist ~= "none" then
        local r, g, b = Skin:SpecColor(nil, "accent.secondary")
        ns.Glow:Show(btn, fb.assist == "blizzard" and "pixel" or fb.assist, r, g, b, 1, "assist")
    else
        ns.Glow:Hide(btn, "assist")
    end
end

P:Register("actionbar", {
    module = "ActionBars",
    width = STAGE_W,
    height = STAGE_H,
    selfFit = true, -- the bars scale themselves to the stage (no stage measure / zoom on top)
    states = {
        { key = "cooldown", label = "PREVIEW_STATE_COOLDOWN", icon = "clock" },
        { key = "empty", label = "PREVIEW_STATE_EMPTY", icon = "grid" },
    },
    build = function(stage, m)
        local MAX = 4 -- bars drawn at once when several are being edited
        local holders = {}
        for k = 1, MAX do
            local holder = CreateFrame("Frame", nil, stage)
            holder.buttons = {}
            for i = 1, 12 do holder.buttons[i] = button(holder, i) end
            holders[k] = holder
        end
        local scaleText = ns.Widgets.Text(stage, "small", "text.muted", "RIGHT")
        scaleText:SetPoint("BOTTOMRIGHT", -60, 4)
        local note = ns.Widgets.Text(stage, "small", "text.muted", "LEFT")
        note:SetPoint("BOTTOMLEFT", 16, 4)
        note:SetText(ns.L.AB_PREVIEW_SAMPLE)
        -- one bar into one holder: its real layout and dress; returns the holder's unscaled size
        local function drawBar(self, holder, bar)
            local db = m.db
            local b = db.bars[bar] or db.bars.bar1
            local showEmpty = b.showEmpty or self.states.empty
            local def = m.BAR_BY_KEY and m.BAR_BY_KEY[bar]
            local n = math.min(b.buttons, 12)
            local points, W, H, w, h = m.Layout(b, n)
            local pad = b.backdrop.show and b.backdrop.padding or 0
            holder:SetSize(W + pad * 2, H + pad * 2)
            Skin:Backdrop(holder, { alpha = b.backdrop.show and b.backdrop.alpha or 0, color = b.backdrop.color,
                style = b.backdrop.style }, "bg.sunken")
            Skin:BorderSpec(holder, b.border, "border.black")
            holder:SetAlpha(b.vis.alpha)
            local bare = barIsEmpty(def, n)
            self.sampled = self.sampled or bare
            for i, btn in ipairs(holder.buttons) do
                local sample = bare and sampleSlot(i, n, showEmpty) or actionSlot(def, i)
                local p = points[i]
                btn:SetShown(p ~= nil and (sample ~= nil or showEmpty))
                if p then
                    btn:ClearAllPoints()
                    btn:SetPoint("TOPLEFT", holder, "TOPLEFT", pad + p[1], -(pad + p[2]))
                    btn:SetSize(w, h)
                end
                P.Hot(stage, btn, "bars.@.width", ns.L.AB_WIDTH)
                dress(m, btn, sample)
                -- the first button's texts are parts of their own (key, charges, macro name: audit 7)
                if i == 1 then
                    P.Hot(stage, btn.hotkey, "hotkey.size", ns.L.AB_HOTKEY_FONT, { "hotkeys", "hotkey.size", "hotkey.anchor",
                        "hotkey.x", "hotkey.y", "hotkey.outline" })
                    P.Hot(stage, btn.count, "count.size", ns.L.AB_COUNT_FONT, { "count.size", "count.anchor", "count.x",
                        "count.y", "count.outline", "count.shadow" })
                    P.Hot(stage, btn.macro, "macro.size", ns.L.AB_MACRO_FONT, { "macroText", "macro.size", "macro.anchor",
                        "macro.x", "macro.y", "macro.outline" })
                end
                feedback(m, btn, sample)
                cooldown(m, btn, sample and (sample.cooldown or (self.states.cooldown and i == 1 and 0.35)), h)
                glows(m, btn, sample)
            end
            return W + pad * 2, H + pad * 2
        end
        -- the picked bar, or every edited bar stacked (up to MAX), all scaled by one factor to fit the stage
        return function(self, bar, targets)
            local list = {}
            for _, key in ipairs(type(targets) == "table" and #targets > 1 and targets or { bar or "bar1" }) do
                if #list < MAX and m.db.bars[key] then list[#list + 1] = key end
            end
            if #list == 0 then list[1] = "bar1" end
            local sizes, totalH, maxW, GAP = {}, 0, 0, 8
            self.sampled = false
            for k, holder in ipairs(holders) do
                if list[k] then
                    local w, h = drawBar(self, holder, list[k])
                    sizes[k] = h
                    totalH, maxW = totalH + h + (k > 1 and GAP or 0), math.max(maxW, w)
                    holder:Show()
                else
                    holder:Hide()
                end
            end
            local fit = math.min(1, (STAGE_W - 24) / math.max(1, maxW), (STAGE_H - 20) / math.max(1, totalH))
            fit = ns.Previews.ClampScale(math.max(0.2, fit))
            local y = -(STAGE_H / fit - totalH) / 2
            for k = 1, #list do
                local holder = holders[k]
                holder:SetScale(fit)
                holder:ClearAllPoints()
                holder:SetPoint("TOP", stage, "TOP", 0, y)
                y = y - sizes[k] - GAP
            end
            local pct = fit < 1 and string.format("%d%%", math.floor(fit * 100 + 0.5)) or "1:1"
            scaleText:SetText((#list > 1 and (#list .. " x  ") or "") .. pct)
            note:SetShown(self.sampled)
        end
    end,
})
