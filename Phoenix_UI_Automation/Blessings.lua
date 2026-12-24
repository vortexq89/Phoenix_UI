-- © 2026 VortexQ8 / ABDULRAHMAN ALYOUSEF. Phoenix UI. All rights reserved.
local _, ns = ...
local L, W, Skin, Theme = ns.L, ns.Widgets, ns.Skin, ns.Theme
local M = ns.modules.Automation

--[[ Paladin blessings: for paladins, a small window with you and your group, and your blessing on each one with the time it has
    left, or "Missing". The game's aura container finds the blessing, in fights too (UI/Auras/Set.lua): the one of yours that
    lasts longest, without auras that never end. It covers the word "Missing". Click a row to target that member (a secure target
    button, made and placed out of combat). ]]

local OWNER = {}
local ROW_H, ROWS = 18, 40
local win

local function members()
    local out = { "player" }
    local n = tonumber((GetNumGroupMembers())) or 0
    if IsInRaid() then
        out = {}
        for i = 1, n do out[#out + 1] = "raid" .. i end
    else
        for i = 1, math.max(0, n - 1) do out[#out + 1] = "party" .. i end
    end
    return out
end

function M.IsPaladin() local _, c = UnitClass("player"); return c == "PALADIN" end

---------------------------------------------------------------- the blessing on a row
local Look = {}
function Look.Paint(set, b)
    if not b.time then
        b.ground = b:CreateTexture(nil, "BACKGROUND")
        b.ground:SetAllPoints()
        b.pic = b:CreateTexture(nil, "ARTWORK")
        b.pic:SetPoint("LEFT", 2, 0)
        b.pic:SetSize(ROW_H - 6, ROW_H - 6)
        b.time = W.Text(b, "small", "text.primary", "RIGHT")
        b.time:SetPoint("RIGHT", -4, 0)
        b.name = W.Text(b, "small", "text.secondary", "LEFT")
        b.name:SetPoint("LEFT", b.pic, "RIGHT", 5, 0)
        b.name:SetPoint("RIGHT", b.time, "LEFT", -5, 0)
        b.name:SetWordWrap(false)
    end
    b:SetFrameLevel(set.owner:GetFrameLevel() + 3)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", set.owner.value, "TOPLEFT")
    b:SetPoint("BOTTOMRIGHT", set.owner)
    b.ground:SetColorTexture(Theme:Color("bg.raised"))
    Skin:IconZoom(b.pic, 0.08)
end

function Look.Hook(b)
    b:SetIcon(b.pic)
    b:SetSpellName(b.name)
    ns.AuraTime.Hook(b, b.time)
    b:EnableMouse(false)
end

local HOURS = 3600
local SPOTS = { { filter = "HELPFUL|PLAYER", within = 8 * HOURS, sort = "last", look = Look } }

local function row(i)
    local r = CreateFrame("Button", nil, win, "SecureActionButtonTemplate")
    r:RegisterForClicks("AnyUp", "AnyDown")
    r:SetAttribute("type", "target")
    r:SetHeight(ROW_H - 2)
    r:SetPoint("TOPLEFT", 4, -20 - (i - 1) * ROW_H)
    r:SetPoint("RIGHT", -4, 0)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.bg:SetColorTexture(0, 0, 0, 0.35)
    r.value = CreateFrame("Frame", nil, r) -- (its left edge is where the blessing begins)
    r.value:SetPoint("TOPRIGHT")
    r.value:SetPoint("BOTTOMRIGHT")
    r.missing = W.Text(r, "small", "state.danger", "RIGHT")
    r.missing:SetPoint("RIGHT", -4, 0)
    r.missing:SetText(L.BLESS_MISSING)
    r.name = W.Text(r, "small", "text.primary", "LEFT")
    r.name:SetPoint("LEFT", 4, 0)
    r.name:SetPoint("RIGHT", r.value, "LEFT", -4, 0)
    r.name:SetWordWrap(false)
    r.aura = ns.AuraSet.New(r, r)
    win.rows[i] = r
    return r
end

local function build()
    win = CreateFrame("Frame", "PhoenixUI_Blessings", UIParent)
    win.rows = {}
    win.title = W.Text(win, "small", "text.secondary", "LEFT")
    win.title:SetPoint("TOPLEFT", 6, -5)
    win.title:SetText(L.BLESS_TITLE)
    Skin:Register(win, function(self) Skin:Panel(self, "base", { border = "border.subtle" }) end)
    local movers = ns:GetModule("Movers")
    if movers then
        movers:Register("auto.blessings", win, L.BLESS_TITLE, {
            active = function() return M:IsEnabled() and M.db.blessings and M.IsPaladin() end,
            get = function() local d = M.db; return { point = d.blessPoint, x = d.blessX, y = d.blessY } end,
            set = function(v)
                local d = M.db
                d.blessPoint, d.blessX, d.blessY = v.point or d.blessPoint, v.x or d.blessX, v.y or d.blessY
            end,
            apply = function() M:UpdateBlessings() end,
            preview = function() M:UpdateBlessings() end,
            reset = function()
                local d, f = M.db, M.defaults
                d.blessPoint, d.blessX, d.blessY = f.blessPoint, f.blessX, f.blessY
                M:UpdateBlessings()
            end,
        })
    end
end

local function paint(list)
    for i, r in ipairs(win.rows) do
        local u = list[i]
        if u and r:IsShown() then
            local _, class = UnitClass(u)
            local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
            if c then r.name:SetTextColor(c.r, c.g, c.b) else W.Color(r.name, "text.primary") end
            r.name:SetText(UnitName(u) or "?")
            r.aura:Layout(SPOTS)
            r.aura:SetUnit(u, UnitGUID(u))
        end
    end
end

function M.BlessingRows() return win and win.rows end -- (for the tests)

function M:UpdateBlessings()
    local d = self.db
    local want = d.blessings and self:IsEnabled() and M.IsPaladin()
    if not want then
        if win and not InCombatLockdown() then win:Hide() end
        return
    end
    if not win then
        if InCombatLockdown() then return end
        build()
    end
    local list = members()
    if not InCombatLockdown() then
        local shown = math.min(#list, ROWS)
        for i = 1, shown do
            local r = win.rows[i] or row(i)
            r:SetAttribute("unit", list[i])
            r.value:SetWidth(d.blessWidth * 0.6)
            r:Show()
        end
        for i = shown + 1, #win.rows do win.rows[i]:Hide() end
        win:SetSize(d.blessWidth, 24 + math.max(1, shown) * ROW_H)
        win:ClearAllPoints()
        win:SetPoint(d.blessPoint, UIParent, d.blessPoint, d.blessX, d.blessY)
        win:Show()
    end
    paint(list)
end

function M:SetupBlessings()
    if self.blessHooked then return end
    self.blessHooked = true
    local function update() ns.SafeCall(M.UpdateBlessings, M) end
    for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }) do
        ns.Events:On(e, OWNER, update)
    end
    update()
end

-- live: a changed blessings setting applies at once
local previous = M.OnSettingChanged
function M:OnSettingChanged(key, ...)
    if previous then previous(self, key, ...) end
    if type(key) == "string" and key:find("^bless") then ns.SafeCall(M.UpdateBlessings, self) end
end
