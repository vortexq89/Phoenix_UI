-- © 2026 VortexQ8 / ABDULRAHMAN ALYOUSEF. Phoenix UI. All rights reserved.
local _, ns = ...
local L, Skin = ns.L, ns.Skin
local M = ns.modules.Tracker

--[[ Aura bars: a bar for every aura of your list that is on you, in the order you gave them, with its time running
    (auraBars.list). The game's aura container finds them and fills the bars in, in fights too (UI/Auras/Set.lua). ]]
local NONE = {}
local Look = {} -- how a bar looks, on a button of the container and in a sample
local holder, set

local function db() return M.db.auraBars end

---------------------------------------------------------------- a bar
local function build(b)
    b.Icon = b.bare or b:CreateTexture(nil, "ARTWORK")
    b.Icon:ClearAllPoints()
    b.Icon:SetPoint("TOPLEFT")
    b.timer = CreateFrame("StatusBar", nil, b)
    b.timer:SetPoint("TOPLEFT", b.Icon, "TOPRIGHT", 2, 0)
    b.timer:SetPoint("BOTTOMRIGHT")
    b.timer:SetMinMaxValues(0, 1)
    b.timer:SetValue(1)
    b.time = b.timer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    b.time:SetPoint("RIGHT", -4, 0)
    b.name = b.timer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    b.name:SetPoint("LEFT", 4, 0)
    b.name:SetPoint("RIGHT", b.time, "LEFT", -4, 0)
    b.name:SetJustifyH("LEFT")
    b.name:SetWordWrap(false)
end

function Look.Paint(_, b, s)
    if not b.timer then build(b) end
    b:SetSize(s.width, s.size)
    b.Icon:SetSize(s.size, s.size)
    M:StyleBar("bars", b.timer, b.name, b.time)
    local border = M:Viewer("bars").border
    Skin:IconFrame(b, b.Icon, border, 0.08)
    Skin:LiveEdge(b.timer, nil, 0.5)
    for _, t in ipairs({ b.timer:GetStatusBarTexture(), b.timer.puiTail, b.timer.puiSpark }) do Skin:Clip(b.timer, t) end
    Skin:Backdrop(b.timer, { alpha = 0.7, color = false, style = "solid" }, "bg.sunken")
    Skin:BorderSpec(b.timer, border, "border.black")
end

function Look.Hook(b)
    b:SetIcon(b.Icon)
    b:SetDurationBar(b.timer, { direction = Enum.StatusBarTimerDirection.RemainingTime })
    b:SetSpellName(b.name)
    ns.AuraTime.Hook(b, b.time)
    b:EnableMouse(false)
end

function Look.Fill(b, _, sample)
    b.Icon:SetTexture(sample.icon)
    b.timer:SetMinMaxValues(0, sample.duration)
    b.timer:SetValue(sample.duration - sample.elapsed)
    b.name:SetText(sample.name)
    b.time:SetText(ns.AuraTime.Usual(sample.duration - sample.elapsed))
end

---------------------------------------------------------------- the bars of a list of spells
local function rowsOf(spells)
    local p = db()
    local up = p.grow == "UP"
    local corner = up and "BOTTOMLEFT" or "TOPLEFT"
    local rows = { size = p.width, spacing = p.spacing, perRow = 1, gap = 0, left = false, up = up, point = corner, on = corner,
        x = 0, y = 0 }
    for _, id in ipairs(spells) do
        local ids = ns.SpellAuras.IDs(id)
        for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do -- (on yourself the game finds few harmful ones by their spell: Sated, …)
            rows[#rows + 1] = { ids = ids, filter = filter, max = 1, width = p.width, size = p.height, newLine = #rows > 0, look = Look }
        end
    end
    return rows
end

local function store()
    return {
        active = function() return M:IsEnabled() and db().enabled end,
        get = function() local p = db(); return { point = p.point, x = p.x, y = p.y } end,
        set = function(val)
            local p = db()
            p.point, p.x, p.y = val.point or p.point, val.x or p.x, val.y or p.y
        end,
        apply = function() M:RefreshAuraBars() end,
        reset = function()
            local p, d = db(), M.defaults.auraBars
            p.point, p.x, p.y = d.point, d.x, d.y
            M:RefreshAuraBars()
        end,
    }
end

local function place()
    local p = db()
    if not holder then
        holder = CreateFrame("Frame", "PhoenixUI_CDM_auraBars", UIParent)
        set = ns.AuraSet.New(holder, holder)
        local movers = ns:GetModule("Movers")
        if movers then movers:Register("cdm.auraBars", holder, L.TRACKER_AURABARS, store()) end
    end
    holder:SetSize(p.width, p.height)
    holder:ClearAllPoints()
    holder:SetPoint(p.point, UIParent, p.point, p.x, p.y)
end

function M.AuraBarSet() return set end -- (for the tests)

function M:RefreshAuraBars()
    if self.auraBarTest then return end
    local on = self:IsEnabled() and db().enabled
    if not (on or holder) then return end
    place()
    holder.sample = nil
    holder:SetShown(on)
    set:Layout(NONE, nil, on and rowsOf(ns.SpellAuras.In(db().list)) or NONE)
    set:SetUnit(on and "player" or nil, "player")
end

-- Test frames: the auras of your list, or two examples.
local PICTURES = { 135932, 136078 }
function M:DrawAuraBarTest()
    self.auraBarTest = true
    place()
    holder.sample = true
    holder:Show()
    local spells = ns.SpellAuras.In(db().list)
    local yours = #spells > 0
    if not yours then spells = { 0, 0 } end
    local rows, lists = rowsOf(spells), {}
    for i, id in ipairs(spells) do
        local spell = yours and ns.SpellAuras.Info(id) or { icon = PICTURES[i], name = L.TRACKER_AURABARS }
        lists[2 * i - 1] = { { icon = spell.icon, name = spell.name or "", duration = 30, elapsed = i * 7 % 30 } }
    end
    set:Layout(NONE, nil, rows)
    set:Samples(NONE, lists)
end

function M:HideAuraBarTest()
    self.auraBarTest = nil
    if holder then self:RefreshAuraBars() end
end

function M:EnableAuraBars()
    ns.Events:Listen("PUI_AURA_IDS", Look, function() M:RefreshAuraBars() end)
    self:RefreshAuraBars()
end

function M:DisableAuraBars()
    ns.Events:OffAll(Look)
    if holder then holder:Hide(); set:SetUnit(nil) end
end
