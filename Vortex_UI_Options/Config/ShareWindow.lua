local _, ns = ...
local L = ns.L
local W, Skin, Theme = ns.Widgets, ns.Skin, ns.Theme
local Config = ns.Config
local SL = ns.ShareLink

--[[ What opens when you click a "[Vortex UI: …]" link in chat (Core/ShareLink.lua): who shared it, what it is, how
    it looks and how much it would change. Nothing is used before you say so. A look goes over your own and can be
    undone; a profile is added beside yours, or opens on Profiles › Share to pick parts of it. ]]
local WIDTH, PAD = 440, 18
local win

-- The buttons under the window, right to left, the first one lit: { label, fn }.
local function setButtons(list)
    for _, b in ipairs(win.buttons) do b:Hide() end
    local prev
    for i, def in ipairs(list) do
        local b = win.buttons[i]
        b:SetText(def[1])
        b:SetWidth(math.max(96, math.ceil(b.label:GetStringWidth()) + 32))
        b.onClick = def[2]
        b:ClearAllPoints()
        if prev then b:SetPoint("RIGHT", prev, "LEFT", -8, 0) else b:SetPoint("BOTTOMRIGHT", -PAD, 14) end
        b:Show()
        prev = b
    end
end

local function close() win:Hide() end

local function useLook(state)
    local n = Config:ApplyLookValues((Config:LookValues(state.payload)))
    close()
    ns:Print(L.SHARE_LOOK_ON, state.title, n)
    Config.RefreshPage()
end

local function addProfile(state)
    local name = ns.Profiles:Import(state.payload, state.title)
    close()
    ns:Print(L.IMPORT_DONE, name)
    Config.RefreshPage()
end

local function buildWindow()
    win = W:Popup(L.SHARE_WINDOW, WIDTH, 200, "import")
    win.name = W.Text(win, "title", "text.primary")
    win.name:SetPoint("TOPLEFT", PAD, -46); win.name:SetPoint("TOPRIGHT", -PAD, -46)
    win.name:SetWordWrap(false)
    win.by = W.Text(win, "desc", "text.muted")
    win.by:SetPoint("TOPLEFT", PAD, -74); win.by:SetPoint("TOPRIGHT", -PAD, -74)
    win.text = W.Text(win, "body", "text.secondary")
    win.text:SetPoint("TOPLEFT", PAD, -98); win.text:SetWidth(WIDTH - 2 * PAD)
    win.text:SetWordWrap(true); win.text:SetSpacing(3)
    win.bar = CreateFrame("StatusBar", nil, win)
    win.bar:SetHeight(6)
    win.bar:SetPoint("BOTTOMLEFT", PAD, 60); win.bar:SetPoint("BOTTOMRIGHT", -PAD, 60)
    win.bar.bg = W.Texture(win.bar, "BACKGROUND", 0)
    win.bar.bg:SetAllPoints()
    -- the picture: a theme card, repainted for each look
    win.sample = { title = "", general = { preset = "vortex", barTexture = "", uiFont = "", unitFont = "", borderStyle = "vortex" } }
    win.card = Config.LookCard(win, win.sample, WIDTH - 2 * PAD, nil, true)
    win.card:SetPoint("BOTTOMLEFT", PAD, 58)
    win.buttons = {}
    for i = 1, 3 do win.buttons[i] = W:Button(win, "", i == 1 and "primary" or "secondary", nil, 130) end
    Skin:Register(win.bar, function(self) -- (the window's own painter is the popup's)
        self:SetStatusBarTexture(ns.Media:Bar("Flat"))
        self:SetStatusBarColor(Theme:Color("accent.primary"))
        W.Color(self.bg, "bg.sunken")
    end)
    win:SetScript("OnHide", function() SL:Close() end)
end

-- Reasons that can pass: the window offers to try again.
local AGAIN = { SHARE_ERR_SILENT = true, SHARE_ERR_OFFLINE = true, SHARE_ERR_BUSY = true, SHARE_ERR_FAILED = true,
    SHARE_ERR_CLOSED = true }

-- Somebody's theme on the card: their choices where they are texts, Vortex's defaults elsewhere.
local function picture(state, theme)
    local d, g = ns.modules.General.defaults.theme, win.sample.general
    for k in pairs(g) do g[k] = type(theme[k]) == "string" and theme[k] or d[k] end
    local c = theme.custom
    win.sample.custom = type(c) == "table" and type(c.r) == "number" and type(c.g) == "number" and type(c.b) == "number"
        and c or nil
    win.sample.title = state.title
    win.card:Paint()
end

local PAINT = {}
function PAINT.asking(state)
    win.text:SetText(L.SHARE_ASKING:format(state.author))
    win.bar:SetMinMaxValues(0, 1); win.bar:SetValue(0)
    setButtons({ { CANCEL, close } })
end
function PAINT.loading(state)
    win.text:SetText(L.SHARE_LOADING)
    win.bar:SetMinMaxValues(0, state.pieces); win.bar:SetValue(state.got)
    setButtons({ { CANCEL, close } })
end
function PAINT.failed(state)
    win.text:SetText(L[state.reason]:format(state.author))
    local list = { { L.CLOSE, close } }
    if AGAIN[state.reason] then
        table.insert(list, 1, { L.SHARE_AGAIN, function() SL:Open(state.code, state.author) end })
    end
    setButtons(list)
end
function PAINT.ready(state)
    if state.payload.look then
        local _, differ = Config:LookValues(state.payload)
        win.text:SetText(L.SHARE_IS_LOOK:format(differ))
        return setButtons({ { L.SHARE_USE_LOOK, function() useLook(state) end }, { L.SHARE_NOT_NOW, close } })
    end
    win.text:SetText(L.SHARE_IS_PROFILE:format(#ns.Profiles:Diff(state.payload)))
    setButtons({ { L.SHARE_ADD_PROFILE, function() addProfile(state) end },
        { L.SHARE_PICK_PARTS, function() close(); Config.Import.Open(state.payload) end }, { L.SHARE_NOT_NOW, close } })
end

function Config:ShowShare(state)
    if not win then buildWindow() end
    local payload, step = state.payload, state.step
    state.title = payload and SL.CleanTitle(payload.title or payload.name) or state.code
    win.name:SetText(state.title)
    win.by:SetText(L.SHARE_BY:format(state.author, state.code))
    local theme = payload and ns.Util.GetPath(payload.profile, "modules.General.theme")
    if payload and payload.look and type(theme) ~= "table" then theme = {} end -- a look that is all defaults
    local pictured, loading = type(theme) == "table", step == "asking" or step == "loading"
    if pictured then picture(state, theme) end
    win.card:SetShown(pictured)
    win.bar:SetShown(loading)
    PAINT[step](state)
    win:SetHeight(156 + math.ceil(win.text:GetStringHeight()) + (pictured and 120 or 0) + (loading and 24 or 0))
    win:Show()
    win:Raise()
    return win
end
