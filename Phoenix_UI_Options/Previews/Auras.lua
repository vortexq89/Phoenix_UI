local _, ns = ...
local L, P = ns.L, ns.Previews

--[[ Phoenix mode: the header picked in the scope bar drawn with Auras' own button code (M:Dress / Style /
    ShowSample, used by the real headers and the Test auras) at its grid settings - size, scale, growth, wrap, rows,
    spacing, order, shape, type borders, timers coloured by time left. Nothing reads a unit. The tab "Enchants and more" asks
    for what stands apart (close = "extras"): weapon enchants and the icons of boss mechanics. Blizzard mode: the 2.0 skin on
    plain icons (buffs and debuffs in one row). State: expiring (every timer under the precise threshold). ]]
local AURAS = {
    { icon = 10, duration = "58m" }, { icon = 9, duration = "14m" }, { icon = 4, duration = "2m" },
    { icon = 6, duration = "28s", count = "2" }, { icon = 12, duration = "" },
    { icon = 8, duration = "11s", debuff = true }, { icon = 5, duration = "4s", count = "5", debuff = true },
}
local SIZE, GAP = 32, 8

local function legacy(stage, m)
    local row = CreateFrame("Frame", nil, stage)
    row:SetSize(#AURAS * (SIZE + GAP), SIZE + 16)
    row:SetPoint("CENTER", 0, 4)
    local items = {}
    for i, def in ipairs(AURAS) do
        local a = P.Icon(row, SIZE, def.icon)
        a:SetPoint("TOPLEFT", (i - 1) * (SIZE + GAP) + (def.debuff and 12 or 0), 0)
        a.edge = CreateFrame("Frame", nil, a)
        a.edge:SetAllPoints()
        a.duration = P.Text(row)
        a.duration:SetPoint("TOP", a, "BOTTOM", 0, -3)
        a.count = P.Text(a)
        a.count:SetPoint("BOTTOMRIGHT", -1, 2)
        a.def = def
        items[i] = a
    end
    return row, function()
        for _, a in ipairs(items) do
            if m.db.style then
                m:StyleAura(a.tex, a.edge, a.duration, a.count)
            else
                a.tex:SetTexCoord(0, 1, 0, 1)
                ns.Skin:BorderSpec(a.edge, { style = "none" })
                ns.Skin:Text(a.duration, "number", nil, 11); ns.Skin:Text(a.count, "number", nil, 12)
            end
            if a.def.debuff then ns.Skin:SetBorderColor(a.edge, "state.danger") end
            a.duration:SetText(a.def.duration)
            a.count:SetText(a.def.count or "")
        end
    end
end

-- Weapon enchants (at the head of the buffs, or a row of their own) and boss mechanics, each over its caption.
local function extras(stage, m)
    local box = CreateFrame("Frame", nil, stage)
    box:SetPoint("CENTER")
    local function group(caption)
        local g = CreateFrame("Frame", nil, box)
        g.icons, g.caption = {}, P.Caption(g, caption)
        g.caption:SetPoint("TOP", g, "BOTTOM", 0, -18)
        return g
    end
    local enchants, private = group(L.AURAS_ENCHANTS), group(L.AURAS_PRIVATE)
    local function row(g, n, spec, h, make)
        local step = (spec.size + spec.spacing) * (spec.growth == "RIGHT" and 1 or -1)
        local start = spec.growth == "RIGHT" and "TOPLEFT" or "TOPRIGHT"
        for i = 1, math.max(n, #g.icons) do
            local b = g.icons[i] or make(g)
            g.icons[i] = b
            b:SetShown(i <= n)
            b:SetSize(spec.size, h)
            b:ClearAllPoints()
            b:SetPoint(start, (i - 1) * step, 0)
        end
        g:SetSize(math.max(1, n * spec.size + (n - 1) * spec.spacing), h)
    end
    local function drawEnchants()
        local head, where = m:Header("buffs"), m.db.enchants
        local apart = where == "separate"
        local spec = apart and m.db.enchant or { size = head.size, spacing = head.hSpacing, growth = head.growth }
        row(enchants, 2, spec, apart and spec.size or m.Height(head), function(g)
            return m:Dress(CreateFrame("Button", nil, g), "enchant")
        end)
        for i, b in ipairs(enchants.icons) do
            b:EnableMouse(false)
            m:Style(b)
            m:ShowSample(b, m.ENCHANT_SAMPLES[i], "enchant")
        end
        enchants:SetAlpha(where == "hide" and P.OFF or 1)
        P.Hot(stage, enchants, apart and "enchant.size" or "enchants", L.AURAS_ENCHANTS, { "enchants", "enchant.size", "enchant.spacing" })
    end
    local function drawPrivate()
        local p = m.db.private
        row(private, p.count, p, p.size, function(g)
            local f = P.Icon(g, p.size, #g.icons + 5)
            f.swipe = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
            f.swipe:SetAllPoints()
            return f
        end)
        for i = 1, p.count do -- (the game draws these: its own swipe and its own numbers)
            local swipe = private.icons[i].swipe
            swipe:SetHideCountdownNumbers(not p.numbers)
            if p.countdown then swipe:SetCooldown(GetTime() - 3 * i, 12) else swipe:Clear() end
        end
        private:SetAlpha(p.enabled and 1 or P.OFF)
        P.Hot(stage, private, "private.size", L.AURAS_PRIVATE, { "private.count", "private.size", "private.spacing" })
    end
    return box, function()
        drawEnchants(); drawPrivate()
        local w1, w2 = enchants:GetWidth(), private:GetWidth()
        local h = math.max(enchants:GetHeight(), private:GetHeight())
        box:SetSize(w1 + w2 + 90, h + 34)
        enchants:ClearAllPoints(); private:ClearAllPoints()
        enchants:SetPoint("BOTTOMLEFT", 0, 34)
        private:SetPoint("BOTTOMRIGHT", 0, 34)
    end
end

P:Register("auras", {
    module = "Auras",
    height = 140,
    states = { { key = "expiring", label = "PREVIEW_STATE_EXPIRING", icon = "clock" } },
    build = function(stage, m)
        local old, drawOld = legacy(stage, m)
        local more, drawMore = extras(stage, m)
        local grid = CreateFrame("Frame", nil, stage)
        local pool = {}
        return function(view, scope)
            local phoenix = m.db.mode == "phoenix" and m.Dress ~= nil
            local key = (scope == "debuffs") and "debuffs" or "buffs"
            local apart = phoenix and view.close == "extras" and key == "buffs" -- (they are settings of the buffs)
            old:SetShown(not phoenix)
            more:SetShown(apart)
            grid:SetShown(phoenix and not apart)
            if not phoenix then drawOld(); return end
            if apart then drawMore(); return end
            local h = m:Header(key)
            local list = m:Samples(key)
            -- show up to two rows of the samples, repeated, at the header's own grid
            local perRow = math.max(1, math.min(h.perRow, 8))
            local vh = { size = h.size, perRow = perRow, rows = math.min(h.rows, 2), hSpacing = h.hSpacing,
                vSpacing = h.vSpacing, growth = h.growth, wrap = h.wrap }
            local n = math.min(perRow * vh.rows, #list * 2)
            local w, ht = m.HolderSize(vh)
            grid:SetScale(P.ClampScale(h.scale)) -- (first: the lines of the icons are measured in it)
            grid:SetSize(w, ht)
            grid:ClearAllPoints()
            grid:SetPoint("CENTER", stage, "CENTER", 0, 0)
            grid:SetAlpha(h.enabled and 1 or P.OFF)
            local point = m.Layout(vh)
            for _, b in ipairs(pool) do b:Hide() end
            for i, off in ipairs(m.Slots(vh, n)) do
                local b = pool[i]
                if not b then
                    b = m:Dress(CreateFrame("Button", nil, grid), key)
                    b:EnableMouse(false)
                    pool[i] = b
                end
                b.kind = key
                b:SetSize(h.size, m.Height(h)) -- (first: the corners of an icon go by its size)
                m:Style(b)
                b:ClearAllPoints()
                b:SetPoint(point, grid, point, off[1], off[2])
                local s = list[(i - 1) % #list + 1]
                if view.states.expiring and s.total then
                    local copy = {}
                    for k, v in pairs(s) do copy[k] = v end
                    copy.left = math.min(s.left, math.max(1, m.db.precise - 1) + (i % 3) * 0.7)
                    s = copy
                end
                m:ShowSample(b, s, key)
                b:Show()
                -- drag an icon's edge to size the icons; a click jumps to the size setting
                -- every icon is a hot spot
                P.Hot(stage, b, "headers.@.size", L.UF_SIZE, { "headers.@.size", "headers.@.perRow", "headers.@.rows",
                    "headers.@.hSpacing", "headers.@.vSpacing", "headers.@.growth", "headers.@.sort", "headers.@.scale" })
            end
        end
    end,
})
