local _, ns = ...
local L = ns.L
local Skin, W = ns.Skin, ns.Widgets
local M = ns:GetModule("Skins")

--[[ Game Menu (Esc), skins plan window 1: a centred card with the Phoenix emblem and an accent underline in
    the header, and every button as a full-width row with a Phoenix line glyph on the left (menu chrome only),
    the hover in the soft accent and the label turning accent on hover. The buttons come from the menu's own
    pool every time it opens (GameMenuFrame:InitButtons), so a post-hook dresses whatever rows exist; their art
    is faded with alpha, our regions sit on a child frame, and OnClick is never touched, so Logout / Exit stay
    Blizzard's own secure-safe calls. Colours follow the live accent through Skin:Register. ]]

local EMBLEM = "Interface\\AddOns\\Phoenix_UI\\Media\\Textures\\Emblem64"
local BUTTON_ART = { "Left", "Middle", "Center", "Right" } -- ThreeSliceButtonTemplate: Left, Center, Right
local BUTTON_TEX = { "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }

-- Button label (the game's own global strings) -> Phoenix glyph; nil = no glyph, the row still gets the look.
function M.MenuIcon(text)
    if not text or text == "" then return nil end
    local map = M.menuIcons
    if not map then
        map = {}
        local pairsList = {
            { "GAMEMENU_OPTIONS", "cog" }, { "SETTINGS", "cog" }, { "MACROS", "terminal" }, { "ADDONS", "addon" },
            { "GAMEMENU_SUPPORT", "question" }, { "GAMEMENU_HELP", "question" }, { "LOG_OUT", "user" },
            { "EXIT_GAME", "close" }, { "RETURN_TO_GAME", "play" }, { "BLIZZARD_STORE", "gold" },
            { "GAMEMENU_NEW_BUTTON", "bell" }, { "HUD_EDIT_MODE_MENU", "editmode" }, { "GAMEMENU_EDIT_MODE", "editmode" },
            { "KEY_BINDINGS", "keyboard" }, { "GAMEMENU_HOUSING", "home" },
        }
        for _, p in ipairs(pairsList) do
            local s = _G[p[1]]
            if type(s) == "string" then map[s] = p[2] end
        end
        if L.LAUNCHER_TITLE then map[L.LAUNCHER_TITLE] = "skins" end
        M.menuIcons = map
    end
    return map[text]
end

local header
local rows = setmetatable({}, { __mode = "k" }) -- [blizzard button] = our overlay

local function paintRow(button)
    local o = rows[button]
    if not o then return end
    -- t156: Blizzard disables Log Out / Exit while the logout or quit popup is up, and the store and add-ons in
    -- kiosk mode (MainMenuFrameMixin:AddButton, SetEnabled + SetMotionScriptsWhileDisabled). A disabled row is
    -- muted and takes no hover accent, instead of looking like a live button.
    local off = button.IsEnabled and not button:IsEnabled()
    local hover = o.hover and not off
    W.Color(o.bg, hover and "accent.primary" or "bg.raised", hover and 0.16 or (off and 0.6 or 1))
    Skin:SetBorderColor(o, hover and "accent.primary" or "border.subtle")
    W.Color(o.bar, "accent.primary", hover and 1 or 0)
    if o.icon then ns.Icons:Tint(o.icon, hover and "accent.primary" or (off and "text.muted" or "text.secondary"), off and 0.6 or 1) end
    local fs = button.GetFontString and button:GetFontString()
    if fs then Skin:Text(fs, "body", hover and "accent.text" or (off and "text.muted" or "text.primary")) end
end
M.PaintMenuRow = paintRow
M._MenuRow = function(button) return rows[button] end

-- The game's "NEW" label on a menu button (a NewFeatureLabel child) sat over the centred text: move it to the
-- row's right end (1 Nov screenshot review). Only plain child frames with a Label are touched; their own points
-- are kept (weak side table) and given back when the skin is switched off.
local badgeHome = setmetatable({}, { __mode = "k" })
function M.MenuBadge(button)
    if not (button and button.GetChildren) then return end
    for _, c in ipairs({ button:GetChildren() }) do
        if c ~= rows[button] and (c.Label or c.BGLabel) and not (c.IsProtected and c:IsProtected()) then
            if not badgeHome[c] then
                local pts = {}
                for i = 1, (c.GetNumPoints and c:GetNumPoints() or 0) do pts[i] = { c:GetPoint(i) } end
                badgeHome[c] = pts
            end
            c:ClearAllPoints()
            c:SetPoint("RIGHT", button, "RIGHT", -22, 0)
        end
    end
end

function M.MenuBadgeBack(button)
    if not (button and button.GetChildren) then return end
    for _, c in ipairs({ button:GetChildren() }) do
        local pts = badgeHome[c]
        if pts and #pts > 0 then
            c:ClearAllPoints()
            for _, pt in ipairs(pts) do c:SetPoint(unpack(pt)) end
        end
        badgeHome[c] = nil
    end
end

function M.SkinMenuButton(button)
    if not button then return end
    local o = rows[button]
    if not o then
        o = CreateFrame("Frame", nil, button)
        o:SetAllPoints()
        o:SetFrameLevel(math.max(0, button:GetFrameLevel() - 1))
        o.bg = W.Texture(o, "BACKGROUND", 0)
        o.bg:SetPoint("TOPLEFT", 1, -1); o.bg:SetPoint("BOTTOMRIGHT", -1, 1)
        o.bar = W.Texture(o, "ARTWORK", 1)
        o.bar:SetPoint("TOPLEFT", 1, -1); o.bar:SetPoint("BOTTOMLEFT", 1, 1); o.bar:SetWidth(2)
        Skin:Border(o, "border.subtle")
        rows[button] = o
    end
    -- AddButton gives a disabled button with a reason its own OnEnter / OnLeave via SetScript, which drops our
    -- hooks; the button goes back to the pool, so hook again whenever the script is not the one we hooked.
    if button.GetScript and (button:GetScript("OnEnter") ~= o.enterScript or not o.enterScript) then
        button:HookScript("OnEnter", function(self) if rows[self] then rows[self].hover = true; paintRow(self) end end)
        button:HookScript("OnLeave", function(self) if rows[self] then rows[self].hover = false; paintRow(self) end end)
        o.enterScript = button:GetScript("OnEnter")
    end
    o.hidden = {}
    for _, k in ipairs(BUTTON_ART) do if button[k] then o.hidden[#o.hidden + 1] = button[k] end end
    for _, g in ipairs(BUTTON_TEX) do
        local tex = button[g] and button[g](button)
        if tex then o.hidden[#o.hidden + 1] = tex end
    end
    for _, r in ipairs(o.hidden) do Skin:HideRegion(r) end
    o:Show()
    Skin:Register(button, paintRow)
    local name = M.MenuIcon(button.GetText and button:GetText())
    if name and not o.icon then
        o.icon = W.Icon(o, name, 14, "text.secondary", "OVERLAY")
        o.icon:SetPoint("LEFT", 10, 0)
    elseif o.icon and name then
        ns.Icons:Apply(o.icon, name, 14)
    end
    if o.icon then o.icon:SetShown(name and true or false) end
    M.MenuBadge(button)
    o.hover = false
    paintRow(button)
end

local function skinHeader(menu)
    if header then return end
    header = CreateFrame("Frame", nil, menu)
    header:SetPoint("TOPLEFT", 1, -1); header:SetPoint("TOPRIGHT", -1, -1); header:SetHeight(34)
    header:SetFrameLevel(menu:GetFrameLevel() + 1)
    header.emblem = header:CreateTexture(nil, "ARTWORK")
    header.emblem:SetTexture(EMBLEM)
    header.emblem:SetSize(22, 22)
    ns.EmblemFX:Attach(header.emblem, 22)
    header.emblem:SetPoint("LEFT", 10, 0)
    header.line = W.Texture(header, "ARTWORK", 1)
    header.line:SetPoint("BOTTOMLEFT", 8, 0); header.line:SetPoint("BOTTOMRIGHT", -8, 0); header.line:SetHeight(1)
    Skin:Register(header, function(self)
        Skin:Gradient(self.line, "HORIZONTAL", "accent.primary", "accent.secondary", 1, 0.2)
    end)
end

-- Switch off live: Blizzard's button art and label colours back, our rows, header and dividers hidden.
function M.UnskinMenuButton(button)
    local o = rows[button]
    if not o then return end
    for _, r in ipairs(o.hidden or {}) do Skin:Restore(r) end
    local fs = button.GetFontString and button:GetFontString()
    if fs then Skin:Restore(fs) end
    Skin:Restore(button)
    M.MenuBadgeBack(button)
    o:Hide()
end

-- Group breaks: Blizzard leaves a larger gap between sections (Game / Interface / Phoenix / Exit). Given the
-- buttons' { top, bottom } from top to bottom, returns the indexes after which a divider goes.
function M.MenuBreaks(spans)
    local gaps, smallest = {}, math.huge
    for i = 2, #spans do
        local gap = spans[i - 1].bottom - spans[i].top
        gaps[i - 1] = gap
        if gap < smallest then smallest = gap end
    end
    local out = {}
    for i, gap in ipairs(gaps) do
        if gap >= smallest + 6 then out[#out + 1] = i end
    end
    return out
end

local dividers = {}
local function placeDividers(buttons)
    for _, d in ipairs(dividers) do d:Hide() end
    local spans = {}
    for i, b in ipairs(buttons) do
        local top, bottom = b:GetTop(), b:GetBottom()
        if type(top) ~= "number" or type(bottom) ~= "number" then return end
        spans[i] = { top = top, bottom = bottom }
    end
    for n, i in ipairs(M.MenuBreaks(spans)) do
        local d = dividers[n]
        if not d then
            d = W.Texture(header, "ARTWORK", 1)
            d:SetHeight(1)
            dividers[n] = d
        end
        local gap = spans[i].bottom - spans[i + 1].top
        d:ClearAllPoints()
        d:SetPoint("LEFT", buttons[i], "BOTTOMLEFT", 6, -gap / 2)
        d:SetPoint("RIGHT", buttons[i], "BOTTOMRIGHT", -6, -gap / 2)
        W.Color(d, "border.subtle")
        d:Show()
    end
end
M.menuDividers = dividers

function M:SkinGameMenu(menu)
    menu = menu or _G.GameMenuFrame
    if not menu then return end
    local on = self:IsEnabled() and self.db.gameMenu and true or false
    if not on then
        if header then header:Hide() end
        for _, d in ipairs(dividers) do d:Hide() end
        for button in pairs(rows) do M.UnskinMenuButton(button) end
        return
    end
    skinHeader(menu)
    header:Show()
    local pool, buttons = menu.buttonPool, {}
    if pool and pool.EnumerateActive then
        for button in pool:EnumerateActive() do M.SkinMenuButton(button); buttons[#buttons + 1] = button end
    end
    table.sort(buttons, function(a, b)
        local ta, tb = tonumber((a:GetTop())) or 0, tonumber((b:GetTop())) or 0
        if ta ~= tb then return ta > tb end
        return (a.layoutIndex or 0) < (b.layoutIndex or 0)
    end)
    placeDividers(buttons)
end

local menuHooked
function M:SetupGameMenu()
    local menu = _G.GameMenuFrame
    if menuHooked or not menu then return end
    menuHooked = true
    if type(menu.InitButtons) == "function" then
        hooksecurefunc(menu, "InitButtons", function(self) M:SkinGameMenu(self) end)
    end
    menu:HookScript("OnShow", function(self)
        M:SkinGameMenu(self)
        -- the menu lays its buttons out after showing; place the dividers again once positions are final
        if C_Timer then C_Timer.After(0, function() M:SkinGameMenu(self) end) end
    end)
end
