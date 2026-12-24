local _, ns = ...
local Skin = ns.Skin
local M = ns:GetModule("Skins")

--[[ Talents & spellbook, skins plan window 8 (window chrome and the main tabs: shared window skin): the bar under the talent
    tree in the window's own colours, the spellbook's category tabs as Phoenix tabs, and the specializations on the window's page
    with their paintings in thin frames. The tree, talent choices, loadouts and drag to bars stay Blizzard's.
    Live with Skins > Talents & spellbook. ]]

local rings = setmetatable({}, { __mode = "k" })

local function on() return M:IsEnabled() and M.db.spellbook and true or false end

-- Ring colour for a node from its plain node info (ranks are not secret values).
function M.NodeRingToken(info)
    if type(info) ~= "table" then return "border.subtle" end
    local rank = tonumber(info.activeRank) or tonumber(info.currentRank) or 0
    return rank > 0 and "accent.primary" or "border.subtle"
end

-- Talent nodes are round (passive), square (active) and octagonal (choice): a square 1 px ring sat wrongly on
-- every round and octagonal node (t213 #10). The node's own state border follows its shape, so it is tinted
-- instead; only a node without one gets the square ring.
local tinted = setmetatable({}, { __mode = "k" })
-- 6 Dec: the node borders' colours carry meaning (green can be chosen, grey locked, red error, yellow spent), and
-- tinting them hid that: rings are never drawn now, and any tint from an older build is put back.
local RINGS = false
local function ringFor(button, isOn)
    isOn = isOn and RINGS
    local r = rings[button]
    local edge = rawget(button, "StateBorder")
    if not isOn then
        if r then r:Hide() end
        if edge and tinted[button] then edge:SetVertexColor(1, 1, 1, 1); tinted[button] = nil end
        return
    end
    local info = button.GetNodeInfo and select(2, pcall(button.GetNodeInfo, button)) or button.nodeInfo
    local token = M.NodeRingToken(info)
    if type(edge) == "table" and edge.SetVertexColor then
        if r then r:Hide() end
        edge:SetVertexColor(ns.Theme:Color(token))
        tinted[button] = true
        return
    end
    if not r then
        r = CreateFrame("Frame", nil, button)
        r:SetPoint("TOPLEFT", -1, 1); r:SetPoint("BOTTOMRIGHT", 1, -1)
        r:SetFrameLevel(button:GetFrameLevel() + 2)
        Skin:Border(r, "border.subtle")
        rings[button] = r
    end
    Skin:SetBorderColor(r, token)
    r:Show()
end
M.TalentRing = ringFor

-- A specialization: its painting in a thin line, in the accent for the one you play and under the mouse.
local thumbs = setmetatable({}, { __mode = "k" }) -- [their column] = our frame
local LINES = { "SpecImageBorderOff", "SpecImageBorderOn", "HoverSpecImageBorder", "ActivatedSpecImageBorder" }
local function specialization(c, art)
    local h = thumbs[c]
    if not (art or h) then return end
    for _, k in ipairs(LINES) do M.KeepHidden(c[k], art) end
    if not h then
        h = CreateFrame("Frame", nil, c)
        h.isPhoenix = true
        h:SetPoint("TOPLEFT", c.SpecImage); h:SetPoint("BOTTOMRIGHT", c.SpecImage)
        h:SetFrameLevel(c:GetFrameLevel() + 1)
        thumbs[c] = h
        h.paint = function()
            local lit = c.SpecImageBorderOn:IsShown() or c.HoverSpecImageBorder:IsShown()
            Skin:Border(h, lit and "accent.primary" or "border.strong")
        end
        for _, k in ipairs({ "SpecImageBorderOn", "HoverSpecImageBorder" }) do
            for _, fn in ipairs({ "Show", "Hide", "SetShown" }) do
                hooksecurefunc(c[k], fn, function() if h:IsShown() then h.paint() end end)
            end
        end
    end
    h:SetShown(art)
    if art then h.paint() end
end

function M:SkinTalents()
    local psf = _G.PlayerSpellsFrame
    if not psf then return end
    local isOn = on()
    local specs, art = psf.SpecFrame, isOn and M.OwnLook()
    if specs then
        M.KeepHidden(specs.BlackBG, art)
        for _, c in ipairs({ specs:GetChildren() }) do if c.SpecImage and c.SpecImageBorderOn then specialization(c, art) end end
    end
    local tf = psf.TalentsFrame
    if tf then
        -- (6 Dec: the dark wash over the tree art is gone; Blizzard's art shows as drawn)
        if tf.EnumerateAllTalentButtons then
            local n = 0
            for button in tf:EnumerateAllTalentButtons() do
                n = n + 1
                if n > 600 or type(button) ~= "table" then break end -- a tree has ~120 nodes; never loop forever
                ringFor(button, isOn)
            end
        end
    end
    -- loadout bar: the loadout picker and its buttons on a raised Phoenix card along the bottom bar
    if tf then
        M.KitCard(M.FramePath(tf, { "LoadSystem" }), isOn, "raised", false)
        M.SkinPopupButton(rawget(tf, "ApplyButton"), "primary", isOn)
        self:TalentBar(tf, isOn and M.OwnLook())
    end
    local sb = psf.SpellBookFrame
    local ts = sb and sb.CategoryTabSystem
    if ts and type(ts.tabs) == "table" then
        for _, tab in ipairs(ts.tabs) do
            if isOn then M.PaintTab(tab) else Skin:Restore(tab) end
        end
    end
end

-- The bar under the tree (loadout, search, Apply): a band of the window's own in the place of the game's stone one.
local bands = setmetatable({}, { __mode = "k" }) -- [talents page] = our band
function M:TalentBar(page, isOn)
    local art, band = page.BottomBar, bands[page]
    if not art or not (isOn or band) then return end
    if not band then
        band = CreateFrame("Frame", nil, page)
        band.isPhoenix = true
        band:SetFrameLevel(page:GetFrameLevel())
        band:SetPoint("TOPLEFT", art); band:SetPoint("BOTTOMRIGHT", art)
        band.fill = ns.Widgets.Texture(band, "BACKGROUND", 6); band.fill:SetAllPoints()
        band.rule = ns.Widgets.Texture(band, "BACKGROUND", 7)
        band.rule:SetPoint("TOPLEFT"); band.rule:SetPoint("TOPRIGHT")
        bands[page] = band
    end
    band:SetShown(isOn)
    ns.Widgets.Color(band.fill, "bg.raised"); ns.Widgets.Color(band.rule, "border.strong")
    band.rule:SetHeight(Skin.Pixels(band, 1))
end

local talentsHooked
function M:SetupTalents()
    self:SkinTalents()
    local psf = _G.PlayerSpellsFrame
    if talentsHooked or not psf then return end
    talentsHooked = true
    psf:HookScript("OnShow", function() M:SkinTalents() end)
    local function later() if psf:IsShown() and C_Timer then C_Timer.After(0, function() M:SkinTalents() end) end end
    -- t156: Blizzard builds the node buttons in TalentFrameBaseMixin:LoadTalentTree, run from the talents
    -- frame's own OnShow (switching from the spellbook tab does not show PlayerSpellsFrame again) and on a spec
    -- or loadout change, from a button pool. Re-skin after both so every node has its ring.
    if psf.SpecFrame then psf.SpecFrame:HookScript("OnShow", later) end -- (its columns are made the first time it opens)
    local tf = psf.TalentsFrame
    if tf then
        tf:HookScript("OnShow", later)
        if type(tf.LoadTalentTreeInternal) == "function" then hooksecurefunc(tf, "LoadTalentTreeInternal", later) end
    end
    ns.Events:On("TRAIT_CONFIG_UPDATED", self, later)
    ns.Events:On("TRAIT_NODE_CHANGED", self, later)
    ns.Events:Listen("PUI_THEME_CHANGED", rings, function() if psf:IsShown() then M:SkinTalents() end end)
end
M.SETUPS[#M.SETUPS + 1] = "SetupTalents"
M.RESKINS[#M.RESKINS + 1] = "SkinTalents"
