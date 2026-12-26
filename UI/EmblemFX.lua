local _, ns = ...

--[[ ns.EmblemFX — the living emblem: it turns slowly round its core, and a soft light behind it breathes. Both are
    Blizzard animation groups, so there is no OnUpdate anywhere; they play only while the emblem is visible, stop in
    combat and whenever General > Emblem effects or Reduce motion say so. The light follows the accent (accent.glow),
    repainted through Skin:Register like every other themed region.
      EmblemFX:Attach(tex, size, sheen)   tex = the emblem (its parent frame owns the effects); sheen = what lies on it ]]
local FX = {}
ns.EmblemFX = FX
local DIR = ns.C and ns.C.TEXTURES or ("Interface\\AddOns\\" .. (ns.ADDON or "Vortex_UI") .. "\\Media\\Textures\\")
local GLOW = DIR .. "EmblemGlow"
local PULSE_TIME, TURN_TIME = 2.4, 36

local all = setmetatable({}, { __mode = "k" }) -- fx frame -> true

local function wanted()
    local s = ns.Theme and ns.Theme.settings or {}
    if s.emblemFX == false or s.reduceMotion then return false end
    return not InCombatLockdown()
end

local function update(f)
    local on = wanted() and f:IsVisible()
    f.glow:SetShown(on)
    for _, group in ipairs({ f.pulse, f.turn }) do
        if not on then group:Stop() elseif not group:IsPlaying() then group:Play() end
    end
end

function FX:UpdateAll() for f in pairs(all) do update(f) end end

function FX:Attach(tex, size, sheen)
    if not (tex and tex.GetParent) then return end
    if tex.vortexFX then return tex.vortexFX end
    local parent = tex:GetParent()
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints(parent)
    f:SetFrameLevel(parent:GetFrameLevel())
    f.glow = parent:CreateTexture(nil, "BACKGROUND", nil, 7)
    f.glow:SetTexture(GLOW)
    f.glow:SetBlendMode("ADD")
    f.glow:SetSize(size * 1.7, size * 1.7)
    f.glow:SetPoint("CENTER", tex, "CENTER")

    f.pulse = f:CreateAnimationGroup()
    f.pulse:SetLooping("BOUNCE")
    local a = f.pulse:CreateAnimation("Alpha")
    a:SetTarget(f.glow); a:SetFromAlpha(0.35); a:SetToAlpha(0.8); a:SetDuration(PULSE_TIME); a:SetSmoothing("IN_OUT")

    f.turn = f:CreateAnimationGroup()
    f.turn:SetLooping("REPEAT")
    for _, part in ipairs({ tex, sheen }) do
        local spin = f.turn:CreateAnimation("Rotation")
        spin:SetTarget(part); spin:SetDegrees(-360); spin:SetDuration(TURN_TIME)
    end

    ns.Skin:Register(f, function(self)
        local r, g, b = ns.Theme:Color("accent.glow")
        self.glow:SetVertexColor(r, g, b, 1)
    end)
    f:SetScript("OnShow", update)
    f:SetScript("OnHide", update)
    all[f] = true
    tex.vortexFX = f
    update(f)
    return f
end

ns.Events:On("PLAYER_REGEN_DISABLED", FX, function() FX:UpdateAll() end)
ns.Events:On("PLAYER_REGEN_ENABLED", FX, function() FX:UpdateAll() end)
ns.Events:Listen("VUI_SETTING_CHANGED", FX, function(_, _, key, path)
    if key == "General" and (path == "theme.emblemFX" or path == "theme.reduceMotion") then FX:UpdateAll() end
end)
