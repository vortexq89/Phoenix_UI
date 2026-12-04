local _, ns = ...
local L, W, Skin = ns.L, ns.Widgets, ns.Skin
local Config = ns.Config

--[[ Phoenix Hall (prototype, docs/STUDIO.md): your real character and your current target stand on a lit stage in
    3D (plain PlayerModel frames, the same model the character sheet shows: race, gear and transmog), with their
    Phoenix unit frames floating above them, drawn by the real frame builder. Click a frame to edit it in Studio;
    drag a model to turn it, wheel over it to zoom. The models exist only while the page is shown: events are
    registered on show and the models are cleared on hide, so the Hall costs nothing in play. ]]
local HEAD_H, PAD = 92, 45
local MODEL_W, MODEL_H = 330, 430
local FACE = 0.42 -- the two models turn toward each other

local function model(parent, unit, face)
    local m = CreateFrame("PlayerModel", nil, parent)
    m:SetSize(MODEL_W, MODEL_H)
    m.unit, m.face, m.zoom = unit, face, 1
    m:EnableMouse(true)
    m:EnableMouseWheel(true)
    -- the pedestal: a warm pool of light under the feet
    m.pool = W.Texture(parent, "BACKGROUND", 2, ns.Media.textures.SOFT_GLOW)
    m.pool:SetSize(MODEL_W * 0.9, 70)
    m.pool:SetPoint("CENTER", m, "BOTTOM", 0, 26)
    m.pool:SetBlendMode("ADD")
    m.ring = W.Texture(parent, "BACKGROUND", 3, ns.Media.textures.RING_CIRCLE)
    m.ring:SetSize(MODEL_W * 0.6, 30)
    m.ring:SetPoint("CENTER", m, "BOTTOM", 0, 26)
    function m:Load()
        if self.unit == "player" or UnitExists(self.unit) then
            self:SetUnit(self.unit)
            self:SetRotation(self.face)
            self:SetCamDistanceScale(self.zoom)
            self:Show(); self.pool:Show(); self.ring:Show()
            return true
        end
        self:ClearModel()
        self:Hide(); self.pool:Hide(); self.ring:Hide()
        return false
    end
    -- drag to turn (a C_Timer ticker while the button is held, no OnUpdate), wheel to zoom
    m:SetScript("OnMouseDown", function(self)
        self.lastX = GetCursorPosition()
        if self.ticker then self.ticker:Cancel() end
        self.ticker = C_Timer.NewTicker(0.016, function()
            local x = GetCursorPosition()
            self.face = self.face + (x - (self.lastX or x)) * 0.012
            self.lastX = x
            self:SetRotation(self.face)
        end)
    end)
    m:SetScript("OnMouseUp", function(self)
        if self.ticker then self.ticker:Cancel(); self.ticker = nil end
    end)
    m:SetScript("OnMouseWheel", function(self, delta)
        self.zoom = math.max(0.6, math.min(1.6, self.zoom - delta * 0.08))
        self:SetCamDistanceScale(self.zoom)
    end)
    m:SetScript("OnEnter", function(self) W.ShowTooltip(self, L.HALL, L.HALL_DRAG_HINT) end)
    m:SetScript("OnLeave", function() W.HideTooltip() end)
    return m
end

local function build(parent)
    local page = CreateFrame("Frame", nil, parent)
    local hall = { models = {}, stages = {} }
    page.hall = hall

    local h = CreateFrame("Frame", nil, page)
    h:SetPoint("TOPLEFT"); h:SetPoint("TOPRIGHT"); h:SetHeight(HEAD_H)
    if Config.DragHandle then Config.DragHandle(h) end
    h.title = W.Text(h, "title", "text.primary")
    h.title:SetPoint("TOPLEFT", PAD, -26)
    h.title:SetText(L.HALL)
    h.desc = W.Text(h, "desc", "text.secondary")
    h.desc:SetPoint("TOPLEFT", h.title, "BOTTOMLEFT", 0, -6)
    h.desc:SetPoint("RIGHT", -240, 0)
    h.desc:SetJustifyH("LEFT"); h.desc:SetWordWrap(false)
    h.desc:SetText(L.HALL_DESC)
    h.studio = W:Button(h, L.STUDIO_OPEN, "primary", "editmode")
    h.studio:SetPoint("TOPRIGHT", -60, -28)
    h.studio.onClick = function() Config:Show("ufstudio") end
    Skin:Register(h, function(self)
        Skin:Text(self.title, "title", "text.primary", 26)
        Skin:Text(self.desc, "desc", "text.secondary")
    end)
    page.header = h

    -- the stage: a dark room lit from above, the two characters on it
    local stage = CreateFrame("Frame", nil, page)
    stage:SetPoint("TOPLEFT", 0, -HEAD_H)
    stage:SetPoint("BOTTOMRIGHT")
    stage.light = W.Texture(stage, "BACKGROUND", 1, ns.Media.textures.SOFT_GLOW)
    stage.light:SetBlendMode("ADD")
    stage.light:SetPoint("TOP", 0, 120)
    stage.hint = W.Text(stage, "small", "text.muted", "CENTER")
    stage.hint:SetText(L.HALL_NO_TARGET)
    hall.stage = stage

    hall.models.player = model(stage, "player", FACE)
    hall.models.target = model(stage, "target", -FACE)

    -- the unit frames float over their characters; a click opens that frame in Studio
    local m = ns.modules.UnitFrames
    local function openStudio(unit, key)
        Config:Show("ufstudio")
        local sp = Config.pages and Config.pages.ufstudio
        if not (sp and sp.st and Config.Studio) then return end
        for _, r in ipairs(sp.st.rows) do
            if r:IsShown() and r.unit == unit and r.key == key and r.hot then Config.Studio.Select(sp, unit, key, r.hot); return end
        end
    end
    if m then
        for _, unit in ipairs({ "player", "target" }) do
            local slot = CreateFrame("Frame", nil, stage)
            slot:SetSize(MODEL_W + 60, 120)
            slot:SetFrameLevel(hall.models[unit]:GetFrameLevel() + 10)
            local s = ns.Previews:Create("unitframe", slot, m, { scope = { unit = unit }, Targets = function() return { unit } end })
            s:SetPoint("CENTER")
            s:SetWidth(MODEL_W + 60)
            s.onHot = function(key) openStudio(unit, key) end
            hall.stages[unit] = { slot = slot, stage = s }
        end
    end

    Skin:Register(stage, function(self)
        local r, g, b = ns.Theme:Color("accent.primary")
        self.light:SetVertexColor(r, g, b, 0.14)
        for _, md in pairs(hall.models) do
            md.pool:SetVertexColor(r, g, b, 0.5)
            md.ring:SetVertexColor(r, g, b, 0.45)
        end
        Skin:Text(self.hint, "small", "text.muted")
    end)

    function page:Layout()
        local w, hgt = stage:GetWidth() or 0, stage:GetHeight() or 0
        if w <= 0 or hgt <= 0 then return end
        stage.light:SetSize(w * 0.9, hgt * 1.1)
        local gap = math.max(40, math.floor((w - 2 * MODEL_W) / 3))
        local y = math.min(-140, -(hgt - MODEL_H) + 10)
        for i, unit in ipairs({ "player", "target" }) do
            local md = hall.models[unit]
            md:ClearAllPoints()
            md:SetPoint("TOPLEFT", stage, "TOPLEFT", gap + (i - 1) * (MODEL_W + gap), y)
            local st = hall.stages[unit]
            if st then
                st.slot:ClearAllPoints()
                st.slot:SetPoint("BOTTOM", md, "TOP", 0, -8)
                st.stage:Fit(MODEL_W + 60)
                st.stage:Redraw()
            end
        end
        stage.hint:ClearAllPoints()
        stage.hint:SetPoint("CENTER", hall.models.target, "CENTER", 0, 0)
    end

    function page:Refresh()
        hall.models.player:Load()
        local has = hall.models.target:Load()
        stage.hint:SetShown(not has)
        if hall.stages.target then hall.stages.target.slot:SetShown(has) end
        self:Layout()
    end

    -- live only while shown: gear, transmog and target changes reload the models
    local events = CreateFrame("Frame", nil, page)
    events:SetScript("OnEvent", function(_, event, unit)
        if event == "PLAYER_TARGET_CHANGED" or unit == "player" or unit == "target" then page:Refresh() end
    end)
    page:SetScript("OnShow", function()
        events:RegisterEvent("PLAYER_TARGET_CHANGED")
        events:RegisterEvent("UNIT_MODEL_CHANGED")
        page:Refresh()
    end)
    page:SetScript("OnHide", function()
        events:UnregisterAllEvents()
        for _, md in pairs(hall.models) do
            if md.ticker then md.ticker:Cancel(); md.ticker = nil end
            md:ClearModel()
        end
    end)
    stage:HookScript("OnSizeChanged", function() if page:IsVisible() then page:Layout() end end)
    return page
end

Config:RegisterPage("hall", build, { label = "HALL", icon = "home" })
