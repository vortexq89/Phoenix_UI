local _, ns = ...

local Skin, Theme, W = ns.Skin, ns.Theme, ns.Widgets
local M = ns:GetModule("ActionBars")

--[[ Quick ring: a key opens a ring of secure buttons (spells, items, macros) in the middle of the screen; a click
    uses one and closes the ring, the key again closes it. Opening and closing run in the secure environment, so
    the ring works in combat; its contents and the key change only out of combat (ns.Combat:Run).
    List: spell IDs or names, item:ID, macro:Name, separated by commas (Action Bars > Quick ring).
    Quickdraw (EllesmereUI parity, original code): mode "hold" opens the ring while the key is held and fires the
    button under the cursor on release (the toggle is a secure action button of type "click"; its wrapped OnClick
    picks the hovered ring button as "clickbutton" in the secure environment). "At cursor" centres the ring on
    the pointer when it opens. ]]
local MAX = 12
local header, ring, toggle
local buttons = {}

-- "133, item:5512, macro:PUI Heal, Fireball" -> { {type="spell",value=133}, {type="item",value="item:5512"}, … }
function M.ParseRing(text)
    local out = {}
    for part in tostring(text or ""):gmatch("[^,;\n]+") do
        part = part:gsub("^%s+", ""):gsub("%s+$", "")
        local item, macro = part:match("^[Ii]tem:(%d+)$"), part:match("^[Mm]acro:(.+)$")
        if item then out[#out + 1] = { type = "item", value = "item:" .. item }
        elseif macro then out[#out + 1] = { type = "macro", value = macro }
        elseif part:match("^%d+$") then out[#out + 1] = { type = "spell", value = tonumber(part) }
        elseif part ~= "" then out[#out + 1] = { type = "spell", value = part } end
        if #out >= MAX then break end
    end
    return out
end

-- Offsets of n buttons evenly on a circle of radius r, the first at the top.
function M.RingPoints(n, r)
    local pts = {}
    for i = 1, n do
        local a = math.pi / 2 - (i - 1) * 2 * math.pi / n
        pts[i] = { math.floor(math.cos(a) * r + 0.5), math.floor(math.sin(a) * r + 0.5) }
    end
    return pts
end

-- icon and name of an entry (the name is written in the middle of the ring while the pointer is on it)
local function lookOf(e)
    if e.type == "item" then
        -- a typed item name has no ID; GetItemIconByID(nil) raises, so it simply shows no icon yet
        local id = tonumber(tostring(e.value or ""):match("%d+"))
        if not id then return nil, e.value end
        return C_Item.GetItemIconByID(id), C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
    end
    if e.type == "macro" then
        local name, icon = GetMacroInfo(e.value)
        return icon, name or e.value
    end
    local ok, info = pcall(C_Spell.GetSpellInfo, e.value)
    if ok and info then return info.iconID, info.name, info.spellID end
end

-- The spells' cooldowns, read each time the ring opens (a duration object: the game draws it, also in combat).
local function cooldowns()
    for _, b in ipairs(buttons) do
        if b:IsShown() then
            local ok, d
            if b.spell then ok, d = pcall(C_Spell.GetSpellCooldownDuration, b.spell) end
            if ok and d then b.cd:SetCooldownFromDurationObject(d) else b.cd:Clear() end
        end
    end
end

-- One button: the action bars' own shape, border and zoom, lit in the accent under the pointer.
local function buildButton(i)
    local b = CreateFrame("Button", "PhoenixUI_RingButton" .. i, ring, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.lit = b:CreateTexture(nil, "HIGHLIGHT")
    b.lit:SetAllPoints()
    b.lit:SetBlendMode("ADD")
    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetAllPoints(b.icon)
    b.cd:EnableMouse(false)
    b:HookScript("OnEnter", function(self) ring.name:SetText(self.label or "") end)
    b:HookScript("OnLeave", function() ring.name:SetText("") end)
    return b
end

local function styleRing()
    W.Color(ring.disc, "bg.sunken", 0.55)
    Skin:Text(ring.name, "body", "text.primary")
    for _, b in ipairs(buttons) do
        M:Dress(b, b.icon, b.cd, { b.lit })
        local r, g, bl = Theme:Color("accent.glow")
        b.lit:SetColorTexture(r, g, bl, 0.3)
    end
end

local function build()
    header = CreateFrame("Frame", "PhoenixUI_RingHeader", UIParent, "SecureHandlerBaseTemplate")
    ring = CreateFrame("Frame", "PhoenixUI_Ring", UIParent, "SecureHandlerShowHideTemplate")
    ring:SetSize(1, 1)
    ring:SetPoint("CENTER")
    ring:SetFrameStrata("DIALOG")
    ring:Hide()
    ring.disc = ring:CreateTexture(nil, "BACKGROUND") -- a dark plate, so the icons read on any landscape
    ring.disc:SetTexture(ns.Media.textures.MASK_CIRCLE)
    ring.disc:SetPoint("CENTER")
    ring.name = W.Text(ring, "body", "text.primary", "CENTER")
    ring.name:SetPoint("CENTER")
    ring:HookScript("OnShow", function() ring.name:SetText(""); cooldowns() end)
    toggle = CreateFrame("Button", "PhoenixUI_RingToggle", UIParent, "SecureActionButtonTemplate")
    toggle:RegisterForClicks("AnyDown", "AnyUp")
    toggle:SetAttribute("type", "click")
    SecureHandlerSetFrameRef(toggle, "ring", ring)
    SecureHandlerSetFrameRef(toggle, "parent", UIParent)
    -- toggle mode: a press flips the ring. hold mode: down opens, up fires the hovered button and closes.
    SecureHandlerWrapScript(toggle, "OnClick", header, [[
        local r = self:GetFrameRef("ring")
        local hold = self:GetAttribute("pui-hold")
        if down and not r:IsShown() then
            if self:GetAttribute("pui-cursor") then
                local p = self:GetFrameRef("parent")
                local x, y = p:GetMousePosition()
                if x and y then
                    local w, h = p:GetWidth(), p:GetHeight()
                    r:ClearAllPoints()
                    r:SetPoint("CENTER", p, "BOTTOMLEFT", x * w, y * h)
                end
            end
            r:Show()
            return false
        end
        if hold then
            if down then return false end
            local hit
            for i = 1, 12 do
                local b = self:GetFrameRef("b" .. i)
                if b and b:IsShown() and b:IsUnderMouse() then hit = b end
            end
            r:Hide()
            if not hit then return false end
            self:SetAttribute("clickbutton", hit)
            return nil
        end
        if down then r:Hide() end
        return false
    ]])
    for i = 1, MAX do
        local b = buildButton(i)
        SecureHandlerWrapScript(b, "OnClick", header, "", [[ self:GetParent():Hide() ]])
        SecureHandlerSetFrameRef(toggle, "b" .. i, b)
        b:Hide()
        buttons[i] = b
    end
    Skin:Register(ring, styleRing)
end

local owner
local function apply()
    local db = M.db.ring
    if not ring then build() end
    owner = owner or CreateFrame("Frame")
    ClearOverrideBindings(owner)
    ring:Hide()
    local list = (M:IsEnabled() and db.enabled) and M.ParseRing(db.list) or {}
    local pts = M.RingPoints(#list, db.radius)
    local across = 2 * db.radius + db.size * 1.5
    ring.disc:SetSize(across, across)
    ring.name:SetWidth(math.max(60, 2 * db.radius - db.size - 12))
    for i, b in ipairs(buttons) do
        local e = list[i]
        if e then
            b:SetSize(db.size, db.size)
            b:ClearAllPoints()
            b:SetPoint("CENTER", ring, "CENTER", pts[i][1], pts[i][2])
            b:SetAttribute("type", e.type)
            b:SetAttribute(e.type, e.value)
            local icon, name, spell = lookOf(e)
            b.icon:SetTexture(icon or 134400)
            b.label, b.spell = name, spell
            b:Show()
        else
            b:SetAttribute("type", nil)
            b:Hide()
        end
    end
    toggle:SetAttribute("pui-hold", db.mode == "hold" or nil)
    toggle:SetAttribute("pui-cursor", db.atCursor or nil)
    if not db.atCursor then ring:ClearAllPoints(); ring:SetPoint("CENTER") end
    local key = M.NormalizeKey and M.NormalizeKey(db.key)
    if key and #list > 0 then SetOverrideBindingClick(owner, true, key, toggle:GetName(), "LeftButton") end
    styleRing()
    M.ringCount, M.ringKey = #list, key
    M.ringHold, M.ringCursor = db.mode == "hold", db.atCursor and true or false
end

function M:RefreshRing() ns.Combat:Run("ab.ring", apply) end
