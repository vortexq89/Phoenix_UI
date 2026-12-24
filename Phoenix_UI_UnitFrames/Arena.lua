local _, ns = ...
local M = ns.modules.UnitFrames
local unitOf = M.UnitOf

--[[ Arena frames: what the plain unit frames do not know.

    DR      12.x sends diminishing returns only as UNIT_SPELL_DIMINISH_CATEGORY_STATE_UPDATED with a secret payload:
            an addon cannot read the category, the time or the immunity. The game's own arena frames
            (CompactArenaFrame) draw it securely in a SpellDiminishStatusTray per enemy, fed by that event. Phoenix
            takes those trays: each one is re-parented into its Phoenix arena frame's DR holder (out of combat), its
            items get our size, spacing, growth, border, zoom and countdown font (post-hooks of the tray's own
            layout and of each item's UpdateState), and the immunity border follows the secret flag through
            SetAlphaFromBoolean. Nothing is read, compared or written into the game's tables.
    Trinket The game's CcRemoverFrame (ARENA_CROWD_CONTROL_SPELL_UPDATE / ARENA_COOLDOWNS_UPDATE) works where
            C_PvP.GetArenaCrowdControlInfo is secret (rated play), so it is taken the same way into our trinket slot.
    Clicks  Left / right / middle click actions on arena (and arena pet) frames: target, focus, menu, a spell or a
            macro, as secure attributes set out of combat.
    Quick focus  A modifier + left click on any Phoenix unit frame sets focus (secure "focus" type), or, with a
            raid marker picked, runs "/focus" and "/tm" on that unit through a secure macro attribute.
    The game's arena frames are created on entering an arena (CompactArenaFrame_Generate): a post-hook parks them
    and takes their trays then. WoW Forever has no arenas (feature "arena"). ]]

local DR_CVAR = "spellDiminishPVPEnemiesEnabled"
local DR_MINE_CVAR = "spellDiminishPVPOnlyTriggerableByMe"

---------------------------------------------------------------- click actions
local CLICK_BUTTONS = { left = 1, right = 2, middle = 3 }
M.CLICK_ACTIONS = { "target", "focus", "togglemenu", "spell", "macro", "none" }

-- The secure attributes for one click: (type, extra key, extra value) — pure, shared with the smoke test.
function M.ClickAttributes(action, text, token)
    if action == "spell" then
        if type(text) ~= "string" or text == "" then return nil end
        return "spell", "spell", text
    elseif action == "macro" then
        if type(text) ~= "string" or text == "" then return nil end
        return "macro", "macrotext", (text:gsub("@unit", "@" .. (token or "target")))
    elseif action == "target" or action == "focus" or action == "togglemenu" then
        return action
    end
    return nil
end

-- The quick-focus macro for a unit token: focus it, and mark it when a marker (1-8) is picked.
function M.QuickFocusMacro(token, marker)
    marker = tonumber(marker) or 0
    if marker < 1 or marker > 8 then return nil end
    return ("/focus [@%s]\n/tm [@%s] %d"):format(token, token, marker)
end

local MODIFIERS = { shift = true, ctrl = true, alt = true }

-- Applies the click actions to one secure frame (out of combat: SetAttribute on a protected frame).
function M.ApplyClicks(f)
    if not (f and f.SetAttribute) or InCombatLockdown() then return end
    local token = f.token or unitOf(f)
    local key = f.unitKey
    if key == "arena" or key == "arenapet" then
        local c = M:Unit("arena").click
        for name, n in pairs(CLICK_BUTTONS) do
            local kind, extraKey, extraValue = M.ClickAttributes(c[name], c[name .. "Text"], token)
            f:SetAttribute("*type" .. n, kind)
            f:SetAttribute("*spell" .. n, extraKey == "spell" and extraValue or nil)
            f:SetAttribute("*macrotext" .. n, extraKey == "macrotext" and extraValue or nil)
        end
    end
    -- quick focus: modifier + left click
    for mod in pairs(MODIFIERS) do
        f:SetAttribute(mod .. "-type1", nil)
        f:SetAttribute(mod .. "-macrotext1", nil)
    end
    local q = M.db.quickFocus
    if q and MODIFIERS[q.key] and token then
        local macro = M.QuickFocusMacro(token, q.marker)
        if macro then
            f:SetAttribute(q.key .. "-type1", "macro")
            f:SetAttribute(q.key .. "-macrotext1", macro)
        else
            f:SetAttribute(q.key .. "-type1", "focus")
        end
    end
end

function M.ApplyAllClicks()
    if InCombatLockdown() then return end
    for _, key in ipairs(M.UNITS) do
        for _, f in ipairs(M.frames[key] or {}) do M.ApplyClicks(f) end
    end
end

---------------------------------------------------------------- the game's DR trays and trinkets
local trays, removers = {}, {} -- our arena frame index -> the game's tray / CcRemoverFrame
-- (kept in our own weak tables: nothing is written into the game's frames)
local trayIndex, immuneEdge = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local hookedTray = setmetatable({}, { __mode = "k" })
M.adoptedTrays, M.adoptedRemovers = trays, removers

local function arenaFrame(i) return M.frames.arena and M.frames.arena[i] end

-- Re-anchors a tray's shown items in our holder with our look (runs after the tray's own layout).
local function relayoutTray(tray)
    local f = trayIndex[tray] and arenaFrame(trayIndex[tray])
    if not f then return end
    local dr = M:Unit("arena").dr
    local i = 0
    for _, item in ipairs({ tray:GetChildren() }) do
        if item:IsShown() and item.Icon then
            i = i + 1
            M.PlaceDRItem(item, f.DR, i, dr)
            M.StyleDRItem(item, dr)
        end
    end
end
M.RelayoutTray = relayoutTray

-- The immunity border of a game tray item follows its (secret) flag without being read.
function M.OnDRItemState(item, state)
    local edge = immuneEdge[item]
    if not (edge and type(state) == "table") then return end
    if M:Unit("arena").dr.immune then edge:SetAlphaFromBoolean(state.isImmune, 1, 0) else edge:SetAlpha(0) end
end

local function hookItems(tray)
    for _, item in ipairs({ tray:GetChildren() }) do
        if not immuneEdge[item] and item.UpdateState then
            -- our own child frame for the immunity border (the game's role-icon indicator is faded instead)
            local edge = CreateFrame("Frame", nil, item)
            edge:SetAllPoints()
            edge:SetFrameLevel(item:GetFrameLevel() + 4)
            edge:SetAlpha(0)
            immuneEdge[item] = edge
            ns.Skin:BorderSpec(edge, { style = "solid", size = 2, color = false, shadow = "none", round = -1 }, "state.danger")
            hooksecurefunc(item, "UpdateState", function(self, state) ns.SafeCall(M.OnDRItemState, self, state) end)
            if item.ImmunityIndicator then item.ImmunityIndicator:SetAlpha(0) end
        end
    end
end

local function adoptTray(i, tray)
    local f = arenaFrame(i)
    if not (f and tray) or tray:IsForbidden() then return end
    trays[i] = tray
    trayIndex[tray] = i
    tray:SetParent(f.DR)
    tray:ClearAllPoints()
    tray:SetPoint("CENTER", f.DR, "CENTER")
    if not hookedTray[tray] then
        hookedTray[tray] = true
        hooksecurefunc(tray, "RefreshTrayLayout", function(self)
            ns.SafeCall(hookItems, self)
            ns.SafeCall(relayoutTray, self)
        end)
    end
    hookItems(tray)
    relayoutTray(tray)
end

local function adoptRemover(i, remover)
    local f = arenaFrame(i)
    if not (f and remover) or remover:IsForbidden() then return end
    removers[i] = remover
    f.trinketAdopted = true
    remover:SetParent(f.Trinket)
    remover:ClearAllPoints()
    remover:SetAllPoints(f.Trinket)
    if remover.Icon then ns.Skin:IconZoom(remover.Icon, M:Unit("arena").iconZoom or 0.08) end
    -- our own icon stays under it for the Test frames; the game's draws over it while it knows the spell
    f.Trinket.Icon:SetAlpha(0)
end

-- Takes the trays and trinkets of the game's arena frames (when they exist and Phoenix's arena frames are on).
local function adoptAll()
    if InCombatLockdown() or not ns:Supports("arena") then return end
    local u = M:Unit("arena")
    local blizzard = rawget(_G, "CompactArenaFrame")
    if not (u.enabled and type(blizzard) == "table" and blizzard.memberUnitFrames) then return end
    for i, member in ipairs(blizzard.memberUnitFrames) do
        if u.dr.show and member.SpellDiminishStatusTray then adoptTray(i, member.SpellDiminishStatusTray) end
        if u.trinket and member.CcRemoverFrame then adoptRemover(i, member.CcRemoverFrame) end
    end
end
M.AdoptArenaParts = adoptAll

-- The game's DR switches follow ours (out of combat): the tray only runs with its CVar on.
local function syncCVars()
    if InCombatLockdown() or not ns:Supports("arena") or not (C_CVar and C_CVar.SetCVar) then return end
    local u = M:Unit("arena")
    if not (u.enabled and u.dr.show) then -- the player's own values back
        ns.Combat.ReleaseCVar(DR_CVAR); ns.Combat.ReleaseCVar(DR_MINE_CVAR)
        return
    end
    ns.Combat.HoldCVar(DR_CVAR, "1")
    ns.Combat.HoldCVar(DR_MINE_CVAR, u.dr.mineOnly and "1" or "0")
end

local generated
function M:SetupArena()
    if not ns:Supports("arena") then return end
    syncCVars()
    adoptAll()
    if not generated and type(rawget(_G, "CompactArenaFrame_Generate")) == "function" then
        generated = true
        -- the game builds its arena frames on entering an arena: park them and take their trays then
        hooksecurefunc("CompactArenaFrame_Generate", function()
            if not (M:IsEnabled() and M:IsPhoenix() and M:Unit("arena").enabled) then return end
            ns.Combat:Run("uf.arena.adopt", function()
                local fr = rawget(_G, "CompactArenaFrame")
                if fr and fr.SetParent and not fr:IsForbidden() and M.ParkFrame then M.ParkFrame("CompactArenaFrame") end
                adoptAll()
            end)
        end)
    end
end

function M:RefreshArena()
    if not ns:Supports("arena") then return end
    ns.SafeCall(M.LayoutDampening, M)
    ns.Combat:Run("uf.arena.cvars", syncCVars)
    ns.Combat:Run("uf.arena.adopt", adoptAll)
    for _, tray in pairs(trays) do ns.SafeCall(relayoutTray, tray) end
end

---------------------------------------------------------------- dampening and range icons
--[[ Dampening: the game's commentator API gives the arena's dampening percent (plain); a one-second ticker shows
    "Dampening: N%" over the arena frames while a match runs. ]]
local DAMPENING_ID = 110310
local damp, dampTicker
function M.DampeningText(percent)
    if type(percent) ~= "number" or percent <= 0 then return nil end
    local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(DAMPENING_ID) or nil
    if type(name) ~= "string" or not M.plain(name) then name = "Dampening" end
    return ("%s: %d%%"):format(name, percent)
end
local function dampeningPercent()
    local C = rawget(_G, "C_Commentator")
    if not (C and C.GetDampeningPercent) then return nil end
    local ok, p = pcall(C.GetDampeningPercent)
    if ok and M.plain(p) then return p end
    return nil
end
local function updateDampening()
    local u = M:Unit("arena")
    if not damp then return end
    local _, kind = IsInInstance()
    local text = M.testShown and M.DampeningText(15) or (kind == "arena" and M.DampeningText(dampeningPercent()) or nil)
    damp.text:SetText(text or "")
    damp:SetShown(u.enabled and u.dampening.show and text ~= nil)
end
-- The line over the first arena frame; line: one made before.
function M.BuildDampening(parent, over, line)
    if not line then
        line = CreateFrame("Frame", nil, parent)
        line:SetSize(200, 20)
        line.text = line:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        line.text:SetAllPoints()
    end
    local look = M:Unit("arena").dampening.text
    line:ClearAllPoints()
    line:SetPoint("BOTTOM", over, "TOP", 0, look.y or 4)
    ns.Skin:TextSpec(line.text, look, "unit", "text.primary")
    return line
end
function M:LayoutDampening()
    local holder = rawget(_G, "PhoenixUI_UF_arena")
    if not holder then return end
    damp = M.BuildDampening(holder, holder, damp)
    local u = M:Unit("arena")
    local _, kind = IsInInstance()
    local want = u.enabled and u.dampening.show and (kind == "arena" or M.testShown)
    if want and not dampTicker then dampTicker = C_Timer.NewTicker(1, updateDampening)
    elseif not want and dampTicker then dampTicker:Cancel(); dampTicker = nil end
    updateDampening()
end

--[[ Range icons: a check mark when the enemy is in range, a red cross when not (either or both). The in-range
    flag may be secret, so the two icons only ever take it through SetAlphaFromBoolean. ]]
function M.LayoutRangeIcon(f, u)
    local r = u.rangeIcon
    if not r then return end
    if not f.RangeIn then
        f.RangeIn = f:CreateTexture(nil, "OVERLAY", nil, 5)
        f.RangeOut = f:CreateTexture(nil, "OVERLAY", nil, 5)
    end
    for _, t in ipairs({ f.RangeIn, f.RangeOut }) do
        t:ClearAllPoints()
        t:SetSize(r.size, r.size)
        t:SetPoint(r.anchor, f, r.anchor, r.x, r.y)
    end
    f.RangeIn:SetAtlas(r.inAtlas)
    f.RangeOut:SetAtlas(r.outAtlas)
    f.RangeIn:SetShown(r.show and r.mode ~= "out")
    f.RangeOut:SetShown(r.show and r.mode ~= "in")
end
function M.UpdateRangeIcon(f, inRange)
    if not f.RangeIn or not f.RangeIn:IsShown() and not f.RangeOut:IsShown() then return end
    if f.sample then inRange = f.sample.index ~= 2 end
    if M.plain(inRange) then
        f.RangeIn:SetAlpha(inRange and 1 or 0)
        f.RangeOut:SetAlpha(inRange and 0 or 1)
    else
        f.RangeIn:SetAlphaFromBoolean(inRange, 1, 0)
        f.RangeOut:SetAlphaFromBoolean(inRange, 0, 1)
    end
end
