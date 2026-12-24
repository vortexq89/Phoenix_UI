local _, ns = ...
local L, Skin = ns.L, ns.Skin
local M = ns:GetModule("GroupFrames")

--[[ Raid marker bar.
    Row 1, target markers: click puts raid icon 1-8 on your target (SetRaidTarget, not protected), right click
    removes it; the last button clears every target marker. Row 2, world markers: SecureActionButtons with the game's
    own "worldmarker" action (PlaceRaidMarker is protected): left click places that marker at the cursor, right
    click clears it, the last button clears them all. Extras: ready check and a 10 s pull countdown (the game's own;
    leader or assist only). Icons are the game's raid icon sheet. Secure parts are made and moved out of combat only
    (ns.Combat:Run); showing "in a group only" is a state driver, so it also works in combat. Off by default. ]]

local SHEET = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
-- raid icon (1 star … 8 skull) -> world marker index (1 blue square … 8 white skull), as Blizzard's raid manager
-- maps them (WORLD_RAID_MARKER_ORDER over its reversed button order)
local WORLD_OF = { 5, 6, 3, 2, 7, 1, 4, 8 }
M.WORLD_OF = WORLD_OF

local bar -- { frame =, target = { nine buttons }, world = { nine }, extra = { ready check, pull } }

local function iconCoords(tex, i)
    local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
    tex:SetTexture(SHEET)
    tex:SetTexCoord(col * 0.25, col * 0.25 + 0.25, row * 0.25, row * 0.25 + 0.25)
end

-- Secure attributes for world-marker button i (1-8 raid icon order) or the clear-all button (i = nil). Pure.
function M.WorldMarkerAttributes(i)
    if i == nil then
        return { type1 = "worldmarker", action1 = "clear", type2 = "worldmarker", action2 = "clear" }
    end
    local w = WORLD_OF[i]
    if not w then return nil end
    return { type1 = "worldmarker", marker1 = w, action1 = "set", type2 = "worldmarker", marker2 = w, action2 = "clear" }
end

-- The visibility state driver text for a "where" setting.
function M.MarkerVisibility(show, where)
    if not show then return "hide" end
    if where == "always" then return "show" end
    if where == "raid" then return "[group:raid] show; hide" end
    return "[group] show; hide"
end

local function tip(b, text)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(text)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- glyph: one of our icons, drawn as sharp as the button's size allows (arrange); otherwise the picture fills the button.
local function newButton(parent, secure, glyph)
    local b = CreateFrame("Button", nil, parent, secure and "SecureActionButtonTemplate" or nil)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.glyph = glyph
    if glyph then
        b.tex:SetPoint("CENTER")
    else
        b.tex:SetPoint("TOPLEFT", 2, -2)
        b.tex:SetPoint("BOTTOMRIGHT", -2, 2)
    end
    return b
end

-- The buttons of a marker bar. live: they do what they say; otherwise they only look like it (the settings' sample).
local function newBar(frame, live)
    local set = { frame = frame, target = {}, world = {}, extra = {} }
    for i = 1, 9 do
        local clear = i == 9 and "close" or nil
        set.target[i], set.world[i] = newButton(frame, nil, clear), newButton(frame, live, clear)
        if i <= 8 then iconCoords(set.target[i].tex, i); iconCoords(set.world[i].tex, i) end
    end
    local ready, pull = newButton(frame, nil, "check"), newButton(frame)
    pull.text = pull:CreateFontString(nil, "OVERLAY")
    pull.text:SetPoint("CENTER")
    set.extra[1], set.extra[2] = ready, pull
    return set
end

local function onClick(b, text, fn)
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnClick", fn)
    tip(b, text)
end

local function build()
    local frame = CreateFrame("Frame", "PhoenixUI_Markers", UIParent, "SecureHandlerStateTemplate")
    M.markerBar = frame
    bar = newBar(frame, true)
    for i = 1, 8 do
        onClick(bar.target[i], L.GF_MARK_TARGET_TIP, function(_, button) SetRaidTarget("target", button == "RightButton" and 0 or i) end)
    end
    onClick(bar.target[9], L.GF_MARK_CLEAR_TARGETS, function() RemoveRaidTargets() end)
    for i, b in ipairs(bar.world) do
        b:RegisterForClicks("AnyUp", "AnyDown")
        for k, v in pairs(M.WorldMarkerAttributes(i <= 8 and i or nil)) do b:SetAttribute(k, v) end
        tip(b, i <= 8 and L.GF_MARK_WORLD_TIP or L.GF_MARK_CLEAR_WORLD)
    end
    onClick(bar.extra[1], L.GF_MARK_READY, function()
        if C_PartyInfo and C_PartyInfo.DoReadyCheck then C_PartyInfo.DoReadyCheck() end
    end)
    onClick(bar.extra[2], L.GF_MARK_PULL, function(_, button)
        if C_PartyInfo and C_PartyInfo.DoCountdown then C_PartyInfo.DoCountdown(button == "RightButton" and 0 or 10) end
    end)
end

-- Puts the buttons of a bar where the settings want them: a row each, the extras behind the first one.
local function arrange(set)
    local s = M.db.markers
    local step = s.size + s.spacing
    for _, list in ipairs({ set.target, set.world, set.extra }) do for _, b in ipairs(list) do b:Hide() end end
    local function put(b, along, across)
        b:SetSize(s.size, s.size)
        b:ClearAllPoints()
        if s.vertical then b:SetPoint("TOPLEFT", across * step, -along * step) else b:SetPoint("TOPLEFT", along * step, -across * step) end
        Skin:Border(b, "border.strong")
        if b.glyph then ns.Icons:Apply(b.tex, b.glyph, s.size - 4) end
        b:Show()
    end
    local rows, longest = {}, 0
    if s.target then rows[#rows + 1] = set.target end
    if s.world then rows[#rows + 1] = set.world end
    for r, list in ipairs(rows) do
        for i, b in ipairs(list) do put(b, i - 1, r - 1) end
        longest = math.max(longest, #list)
    end
    if s.extras then
        for i, b in ipairs(set.extra) do put(b, longest + i - 1, 0) end
        local pull = set.extra[2].text
        Skin:Text(pull, "number", "text.primary", math.max(9, math.floor(s.size * 0.45)))
        pull:SetText("10")
        longest = longest + #set.extra
    end
    local along, across = math.max(1, longest) * step - s.spacing, math.max(1, #rows) * step - s.spacing
    if s.vertical then set.frame:SetSize(across, along) else set.frame:SetSize(along, across) end
end

-- (out of combat)
local function layout()
    local s = M.db.markers
    arrange(bar)
    bar.frame:ClearAllPoints()
    bar.frame:SetPoint(s.point, UIParent, s.point, s.x, s.y)
    RegisterStateDriver(bar.frame, "visibility", M.MarkerVisibility(M:IsEnabled() and s.show, s.where))
end

-- The settings' sample of the bar: the frame, and the function that lays it out.
function M:BuildMarkerPreview(parent)
    local set = newBar(CreateFrame("Frame", nil, parent))
    return set.frame, function() arrange(set) end
end

function M:UpdateMarkers()
    if not self.db.markers.show and not bar then return end
    ns.Combat:Run("groupframes.markers", function()
        if not bar then build() end
        layout()
    end)
end

local function store()
    return {
        active = function() return M:IsEnabled() and M.db.markers.show end,
        get = function() local t = M.db.markers; return { point = t.point, x = t.x, y = t.y } end,
        set = function(v) local t = M.db.markers; t.point, t.x, t.y = v.point or t.point, v.x or t.x, v.y or t.y end,
        apply = function() M:UpdateMarkers() end,
        reset = function()
            local d, t = M.defaults.markers, M.db.markers
            t.point, t.x, t.y = d.point, d.x, d.y
            M:UpdateMarkers()
        end,
    }
end

function M:EnableMarkers()
    self:UpdateMarkers()
    if bar and not self.markersRegistered then
        self.markersRegistered = true
        local movers = ns:GetModule("Movers")
        if movers then movers:Register("gf.markers", bar.frame, L.GF_MARKERS, store()) end
    end
end
