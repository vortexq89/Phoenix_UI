local _, ns = ...
local L, P, Theme, Skin = ns.L, ns.Previews, ns.Theme, ns.Skin

--[[ Three tooltips with the lines Tooltip adds: a player (guild rank, realm, item level, mount, who targets them …) with the
    health bar, a creature, and an item (where you have it, price, keystone time …). The frame, fonts, health bar and wording are
    the module's own. ]]
local WIDTH, LINES = 250, 11

local function newTip(stage)
    local tt = CreateFrame("Frame", nil, stage)
    tt:SetSize(WIDTH, 60)
    tt.header = P.Text(tt)
    tt.header:SetPoint("TOPLEFT", 10, -10)
    tt.lines = {}
    for i = 1, LINES do
        tt.lines[i] = P.Text(tt)
        tt.lines[i]:SetPoint("TOPLEFT", i == 1 and tt.header or tt.lines[i - 1], "BOTTOMLEFT", 0, -3)
    end
    return tt
end

-- lines = { { text, colour token } | false, … }; title and edge: { r, g, b }, edge nil: the border's own colour
local function drawTip(tt, m, title, color, edge, lines)
    local db = m.db
    tt:SetScale(P.ClampScale(db.scale)) -- (first: its border is measured in it)
    if db.skin then
        m:StyleFrame(tt)
        if edge then Skin:SetBorderColor(tt, edge[1], edge[2], edge[3], 1) else Skin:SetBorderColor(tt, m:BorderColor()) end
    else
        Skin:Backdrop(tt, { alpha = 0.92 }, "bg.raised")
        Skin:BorderSpec(tt, { style = "solid", size = 1, shadow = "none" }, "border.strong")
    end
    if db.fonts then
        m:StyleLines(tt.header, tt.lines)
    else
        Skin:Text(tt.header, "body", nil, 14)
        for _, fs in ipairs(tt.lines) do Skin:Text(fs, "desc", nil, 12) end
    end
    tt.header:SetText(title)
    tt.header:SetTextColor(color[1], color[2], color[3])
    local shown, height = 0, 20 + tt.header:GetStringHeight()
    for _, line in ipairs(lines) do
        if line then
            shown = shown + 1
            local fs = tt.lines[shown]
            fs:SetText(line[1])
            fs:SetTextColor(Theme:Color(line[2] or "text.primary"))
            fs:Show()
            height = height + fs:GetStringHeight() + 3
        end
    end
    for i = shown + 1, LINES do tt.lines[i]:Hide() end
    tt:SetHeight(height)
end

local function idLine(m, kind, id) return m.db.ids and m.db.idKinds[kind] and { m.IDLine(kind, id), "text.muted" } or false end
local function white() return { Theme:Color("text.primary") } end

local function playerLines(db)
    local guild = L.PREVIEW_TT_GUILD
    if db.guildRank then guild = guild .. " " .. Theme:Wrap("(" .. L.PREVIEW_TT_RANK .. ")", "text.muted") end
    local targeters = ns.Util.WrapClass("PALADIN", L.PREVIEW_TT_HEALER) .. ", " .. L.PREVIEW_TT_TARGETERS
    return {
        { guild, "state.success" }, { L.PREVIEW_TT_LEVEL }, not db.hidePvP and { PVP } or false,
        db.realm and { L.TOOLTIP_REALM_LINE:format(L.PREVIEW_TT_REALM) } or false,
        db.role and { L.PREVIEW_TT_ROLE } or false,
        db.inspect and { L.TOOLTIP_ILVL_LINE:format("684") } or false,
        db.inspect and { L.TOOLTIP_SPEC_LINE:format(L.PREVIEW_TT_SPEC) } or false,
        db.mount and { L.TOOLTIP_MOUNT_LINE:format(L.PREVIEW_TT_MOUNT) } or false,
        db.mplusRating and ns:Supports("mythicplus")
            and { L.TOOLTIP_MPLUS_LINE:format(Theme:Wrap("3,105", "accent.secondary")) } or false,
        db.target and { L.TOOLTIP_TARGET_LINE:format(Theme:Wrap(L.PREVIEW_MOB_HOSTILE, "state.danger")) } or false,
        db.targetedBy and { L.TOOLTIP_TARGETED_BY:format(2, targeters) } or false,
    }
end

local function itemLines(m, db)
    return {
        { L.PREVIEW_TT_ITEM_LEVEL },
        db.collected and { L.TOOLTIP_NOT_COLLECTED, "text.muted" } or false,
        db.itemCount and { m.CountLine(3, 13, 15), "text.muted" } or false,
        db.itemCount and db.itemCountAlts and { ns.Util.WrapClass("PALADIN", L.PREVIEW_TT_HEALER) .. "  "
            .. m.WhereText({ worn = 0, bags = 5, bank = 20 }), "text.muted" } or false,
        db.vendorPrice and { L.TOOLTIP_VENDOR_PRICE:format(tostring(C_CurrencyInfo.GetCoinTextureString(184520))) } or false,
        db.keystone and ns:Supports("mythicplus") and { L.TOOLTIP_KEY_TIMER:format(12, m.Clock(1980)) } or false,
        db.simLine and ns:Supports("sim")
            and { L.TOOLTIP_SIM_LINE:format(Theme:Wrap("+1.8%", "state.success"), L.SIM_AGE_HOURS:format(2)) } or false,
        idLine(m, "item", 19019),
    }
end

P:Register("tooltip", {
    module = "Tooltip",
    width = 540,
    height = 270,
    build = function(stage, m)
        local tt, item, npc = newTip(stage), newTip(stage), newTip(stage)
        tt.bar = P.Bar(tt, 0.82, 230, 4)
        tt.bar:SetPoint("TOPLEFT", tt, "BOTTOMLEFT", 2, -3)
        tt.bar:SetPoint("TOPRIGHT", tt, "BOTTOMRIGHT", -2, -3)
        tt.hp = P.Text(tt.bar)
        tt.hp:SetPoint("CENTER", tt.bar, "CENTER", 0, 0)
        return function()
            local db = m.db
            local mage = { ns.Util.ClassColor("MAGE") }
            local epic = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[4]
            epic = epic and { epic.r, epic.g, epic.b } or white()
            local foe = FACTION_BAR_COLORS and FACTION_BAR_COLORS[2]
            drawTip(tt, m, L.PREVIEW_UNIT_PLAYER, db.classNames and mage or white(), db.classBorder and mage or nil, playerLines(db))
            drawTip(item, m, L.PREVIEW_TT_ITEM, epic, db.qualityBorder and epic or nil, itemLines(m, db))
            drawTip(npc, m, L.PREVIEW_MOB_HOSTILE, db.reactionNames and foe and { foe.r, foe.g, foe.b } or white(), nil,
                { { UNIT_LEVEL_TEMPLATE:format(80) }, idLine(m, "unit", 36597) })
            local gap = 28 / P.ClampScale(db.scale)
            for _, t in ipairs({ tt, item, npc }) do t:ClearAllPoints() end
            tt:SetPoint("TOPRIGHT", stage, "TOP", -gap / 2, -P.MARGIN)
            item:SetPoint("TOPLEFT", tt, "TOPRIGHT", gap, 0)
            npc:SetPoint("TOPLEFT", item, "BOTTOMLEFT", 0, -gap / 2)
            tt.bar:SetShown(db.healthBar)
            m:StyleHealthBar(tt.bar)
            tt.bar:SetStatusBarColor(Theme:Color("state.success"))
            Skin:Backdrop(tt.bar, { alpha = 0.9 }, "bg.sunken")
            Skin:Text(tt.hp, "small")
            tt.hp:SetText("82%")
            tt.hp:SetShown(db.healthBar and db.healthText)
            P.Hot(stage, tt, "scale", L.SCALE, { "scale", "healthBar", "barHeight", "classBorder", "anchor", "cursorX", "cursorY" })
            P.Hot(stage, item, "qualityBorder", L.TOOLTIP_QUALITY_BORDER, { "qualityBorder", "itemCount", "vendorPrice" })
            P.Hot(stage, npc, "reactionNames", L.TOOLTIP_REACTION_NAMES, { "reactionNames", "ids" })
        end
    end,
})
