local _, ns = ...
local M = ns.modules.GroupFrames
local UF = ns.modules.UnitFrames
local unitOf = UF.UnitOf

--[[ The group parts of a button (on top of Unit Frames' own): its auras (Auras.lua), phase icon, private aura anchors, power bar
    by role and the role icon hidden in combat. The same code draws the header buttons, the Test frames and the options preview
    (plain sample data).

    Range is UnitInRange through SetAlphaFromBoolean (UnitFrames.UpdateRange); the phase reason and roles pass plain() first. ]]

local function plain(v) return M.plain(v) end
local function yes(v) return plain(v) and v and true or false end

---------------------------------------------------------------- build
function M:BuildGroupParts(b)
    b.Phase = b.TextLayer:CreateTexture(nil, "OVERLAY", nil, 3)
    b.Phase:Hide()
    b.Private = CreateFrame("Frame", nil, b)
    b.Private:SetAllPoints(b.Health)
    b.Private:SetFrameLevel(b:GetFrameLevel() + 8)
    b.Private.slots = {}
    b.Spots, b.flows = ns.AuraSet.New(b, b.Health), {}
end

---------------------------------------------------------------- layout
function M:LayoutParts(b, p)
    p = p or UF:Unit(b.unitKey)
    b.Phase:ClearAllPoints()
    b.Phase:SetPoint("CENTER", b, "CENTER", 0, UF.STATE_Y) -- on the status line under the name, never on it
    ns.Icons:Apply(b.Phase, "maps", p.icons.size + 2)
    -- private aura slots on the right edge (the game draws into them)
    local pa = p.groupAuras.private
    for i = 1, math.max(pa.max, #b.Private.slots) do
        local slot = b.Private.slots[i] or CreateFrame("Frame", nil, b.Private)
        b.Private.slots[i] = slot
        slot:SetSize(pa.size, pa.size)
        slot:ClearAllPoints()
        slot:SetPoint("RIGHT", b.Private, "RIGHT", -2 - (i - 1) * (pa.size + 1), 0)
        slot:SetShown(pa.enabled and i <= pa.max)
    end
    self:LayoutAuras(b, p) -- Auras.lua
    b.partsDone = true
    self:AnchorPrivate(b)
end

---------------------------------------------------------------- private auras
function M:AnchorPrivate(b)
    local api = C_UnitAuras
    for _, slot in ipairs(b.Private and b.Private.slots or {}) do
        if slot.anchorID and api and api.RemovePrivateAuraAnchor then pcall(api.RemovePrivateAuraAnchor, slot.anchorID) end
        slot.anchorID = nil
    end
    if b.sample or not unitOf(b) or not (api and api.AddPrivateAuraAnchor) then return end
    local pa = UF:Unit(b.unitKey).groupAuras.private
    if not pa.enabled then return end
    if not b.partsDone then return self:LayoutParts(b) end -- (and that comes back here)
    for i = 1, pa.max do
        local slot = b.Private.slots[i]
        if slot then
            local ok, id = pcall(api.AddPrivateAuraAnchor, {
                unitToken = unitOf(b), auraIndex = i, parent = slot,
                showCountdownFrame = pa.countdown, showCountdownNumbers = pa.numbers,
                iconInfo = { iconWidth = pa.size, iconHeight = pa.size,
                    iconAnchor = { point = "CENTER", relativeTo = slot, relativePoint = "CENTER", offsetX = 0, offsetY = 0 } },
            })
            if ok then slot.anchorID = id end
        end
    end
end

---------------------------------------------------------------- drawing
local function phase(b, p)
    local show = false
    if p.icons.phase then
        if b.sample then
            show = b.sample.phase and true or false
        else
            local reason = UnitPhaseReason(unitOf(b))
            show = (plain(reason) and reason ~= nil) or yes(UnitInOtherParty(unitOf(b)))
        end
    end
    b.Phase:SetShown(show)
end

-- A spell that is missing shows in grey on whoever could have it.
local function missing(b)
    local src = UF:SourceOf(b)
    b.Spots:Missing(not (src:Dead(b) or src:Offline(b)))
end

local function roleIcon(b, p)
    if p.roleCombat and not b.sample and InCombatLockdown() then b.Role:Hide() end
end

-- Everything on one button (live or sample).
function M:UpdateButton(b)
    if not (unitOf(b) or b.sample) or not b.unitKey then return end
    local p = UF:Unit(b.unitKey)
    local src = UF:SourceOf(b)
    if unitOf(b) and not b.sample and not yes(UnitExists(unitOf(b))) then return end
    -- power bar by role: a change re-lays the button out (its power bar is not protected)
    local noPower = not M.PowerFor(p, src:Role(b))
    if noPower ~= (b.noPower or false) then b.noPower = noPower; b.layoutDone = nil end
    UF:UpdateAll(b)
    if not b.layoutDone then return end
    if not b.partsDone then self:LayoutParts(b, p) end
    if b.sample then ns.SafeCall(self.DrawAuraSamples, self, b, p) end -- Auras.lua
    ns.SafeCall(phase, b, p)
    ns.SafeCall(missing, b)
    roleIcon(b, p)
end

-- f.onUnitEvent from UnitFrames.WatchUnit: group parts for the event group that fired
function M.OnUnitEvent(b, group, ev)
    if not b.unitKey then return end
    local p = UF:Unit(b.unitKey)
    if not b.partsDone then return end
    if group == "health" then
        missing(b)
    elseif ev == "UNIT_PHASE" or ev == "UNIT_OTHER_PARTY_CHANGED" then
        phase(b, p)
    elseif ev == "UNIT_IN_RANGE_UPDATE" then
        UF:UpdateRange(b, UF:SourceOf(b))
    elseif group == "texts" then
        local noPower = not M.PowerFor(p, UF:SourceOf(b):Role(b))
        if noPower ~= (b.noPower or false) then M:UpdateButton(b) end
        roleIcon(b, p)
    end
end
