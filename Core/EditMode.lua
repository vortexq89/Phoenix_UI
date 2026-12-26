local _, ns = ...

--[[ ns.EditMode — puts Vortex-owned frames into Vortex's Layout mode (Movers). They were also in Blizzard Edit
    Mode via LibEditMode until Layout became the one way to move them; LibEditMode is still used for the
    active Edit Mode layout name, so saved spots follow Blizzard's layout switch as before (the encounter bars and
    warnings, M+ timer, spell history, XP bar and data text panels were only in Edit Mode).
    Positions are stored per Edit Mode layout in VortexUIDB.global.layouts[layout][key]; a place set in Layout
    mode also carries the frame's scale and opacity. Blizzard's own systems are never moved by Vortex_UI: the player
    can switch to a game layout made for it (EM:UseVortexLayout), and the game places them. ]]
local LEM = LibStub("LibEditMode")
local EM = {}
ns.EditMode = EM
local registered = {}

local function store(layoutName)
    local layouts = ns.DB.sv.global.layouts
    layoutName = layoutName or LEM:GetActiveLayoutName() or "Default"
    layouts[layoutName] = layouts[layoutName] or {}
    return layouts[layoutName]
end

local function apply(entry, layoutName)
    local pos = store(layoutName)[entry.key] or entry.default
    local f = entry.frame
    local scale = tonumber(pos.scale) or 1
    if pos.scale then f:SetScale(ns.Util.SafeScale(scale)) end
    if pos.alpha then f:SetAlpha(pos.alpha) end
    -- Layout mode saves offsets in UIParent units (pos.ui); LibEditMode in the frame's own
    local k = pos.ui and scale or 1
    f:ClearAllPoints()
    f:SetPoint(pos.point, UIParent, pos.point, pos.x / k, pos.y / k)
end

-- The same place as a Layout mode store (Modules/Movers/Movers.lua `saved` / `apply`).
local function moverStore(entry, opts)
    return {
        active = opts.active,
        preview = opts.preview,
        get = function()
            local p = store()[entry.key] or entry.default
            local k = p.ui and 1 or (tonumber(p.scale) or 1)
            return { point = p.point, x = p.x * k, y = p.y * k, scale = p.scale, alpha = p.alpha }
        end,
        set = function(v)
            local p = store()[entry.key] or entry.default
            store()[entry.key] = { point = v.point or p.point, x = v.x or p.x, y = v.y or p.y, ui = true,
                scale = v.scale or p.scale, alpha = v.alpha or p.alpha }
        end,
        apply = function() apply(entry) end,
        reset = function()
            local old = store()[entry.key]
            store()[entry.key] = nil
            if old and old.scale then entry.frame:SetScale(1) end
            if old and old.alpha then entry.frame:SetAlpha(1) end
            apply(entry)
        end,
    }
end

local function moverLabel(name)
    local prefix = (ns.title or "") .. " – "
    if type(name) == "string" and name:sub(1, #prefix) == prefix then return name:sub(#prefix + 1) end
    return name
end

-- opts = { key, name, default = { point, x, y }, settings = { LibEditMode SettingObjects },
--         active() (Layout mode: false = no box), preview(unlocked) (Layout mode: show a sample while unlocked),
--         noScale / noAlpha (the frame has its own scale / opacity setting, so Layout mode leaves them alone) }
function EM:Register(frame, opts)
    if registered[opts.key] then
        registered[opts.key].frame = frame
        apply(registered[opts.key])
        return
    end
    local entry = { key = opts.key, frame = frame, default = opts.default }
    registered[opts.key] = entry
    frame.editModeName = opts.name
    -- Layout only: Vortex frames are not part of Blizzard's Edit Mode, so each frame
    -- has one way to move. Saved spots stay where they were (per Edit Mode layout name, read by apply()).
    local movers = ns.GetModule and ns:GetModule("Movers")
    if movers and movers.Register then
        movers:Register("em." .. opts.key, frame, moverLabel(opts.name), moverStore(entry, opts))
        local e = movers.GetEntry and movers:GetEntry("em." .. opts.key)
        if e then e.noScale, e.noAlpha = opts.noScale, opts.noAlpha end
    end
    apply(entry)
end

-- A Vortex frame's saved place in the active layout ({ point, x, y } in UIParent units), nil when at its default.
function EM:GetPlace(key)
    local p = store()[key]
    if not p then return nil end
    local k = p.ui and 1 or (tonumber(p.scale) or 1)
    return { point = p.point, x = p.x * k, y = p.y * k }
end

-- Sets a Vortex frame's place in the active layout (nil: back to its default), whether or not it is loaded yet.
function EM:SetPlace(key, pos)
    store()[key] = pos and { point = pos.point, x = pos.x, y = pos.y, ui = true } or nil
    local entry = registered[key]
    if entry then
        if not pos then entry.frame:SetScale(1); entry.frame:SetAlpha(1) end
        apply(entry)
    end
end

-- Layout with this Vortex frame selected (the frames are in Layout as "em.<key>").
function EM:Focus(key)
    local movers = ns.GetModule and ns:GetModule("Movers")
    if movers and movers.Focus then return movers:Focus("em." .. key) end
    self:Open()
end

function EM:Open()
    ns.Combat:Run("editmode.open", function()
        if EditModeManagerFrame and not EditModeManagerFrame:IsShown() then ShowUIPanel(EditModeManagerFrame) end
    end)
end

-- Layout profiles: Vortex frame spots are kept per Blizzard Edit Mode layout, so switching
-- layouts there switches them here. These let the Layout page show the set in use and copy one set to another.
function EM:ActiveLayout() return LEM:GetActiveLayoutName() or "Default" end

function EM:Layouts()
    local out, active = {}, self:ActiveLayout()
    for name, set in pairs(ns.DB.sv.global.layouts or {}) do
        if name ~= active and type(set) == "table" and next(set) then out[#out + 1] = name end
    end
    table.sort(out)
    return out
end

function EM:CopyLayout(from)
    local src = (ns.DB.sv.global.layouts or {})[from]
    if type(src) ~= "table" or from == self:ActiveLayout() then return false end
    local dst = store()
    for key, pos in pairs(src) do
        local copy = {}
        for k, v in pairs(pos) do copy[k] = v end
        dst[key] = copy
    end
    for _, entry in pairs(registered) do ns.SafeCall(apply, entry) end
    return true
end

-- A game layout made for Vortex. Blizzard's own pieces (quest tracker, cooldown rows, micro menu, bags, experience
-- bar) stand where the active Edit Mode layout puts them; one made for another UI runs them through Vortex's frames,
-- and Forever's own default has the micro menu under the action bars. This one is the
-- game's Modern layout with those pieces moved clear and the player's own chat window. It is added beside the
-- player's layouts, never over one, through C_EditMode only; the caller reloads at once, so nothing Blizzard's Edit
-- Mode ran inside this click stays tainted.
local VORTEX_LAYOUT, OLD_LAYOUT = "Vortex UI", "Phoenix UI" -- (made before the addon got its new name)

local function presetCount() return Enum.EditModePresetLayoutsMeta.NumValues end
-- where a saved layout is: its place in the list, and the index the game counts it by (the presets come first)
local function findLayout(info, name)
    for i, l in ipairs(info.layouts) do if l.layoutName == name then return i, presetCount() + i end end
end
local function busy()
    if InCombatLockdown() then return ns.L.GEN_GAME_LAYOUT_COMBAT end
    if EditModeManagerFrame and EditModeManagerFrame:IsShown() then return ns.L.GEN_GAME_LAYOUT_EDITING end
end

function EM:VortexLayoutActive()
    local name = self:ActiveLayout()
    return name == VORTEX_LAYOUT or name == OLD_LAYOUT
end

local function moveSystem(systems, system, index, point, relativeTo, relativePoint, x, y)
    for _, s in ipairs(systems) do
        if s.system == system and (index == nil or s.systemIndex == index) then
            s.anchorInfo = { point = point, relativeTo = relativeTo, relativePoint = relativePoint, offsetX = x, offsetY = y }
            s.isInDefaultPosition = false
            return s
        end
    end
end

-- The systems of the Vortex layout. mine: the layout in use (nil: a preset); height: the screen in UI units.
local TRACKER_TOP, TRACKER_BOTTOM = 275, 96 -- below the minimap; above the micro menu and bags
function EM.VortexSystems(systems, mine, height)
    local S = Enum.EditModeSystem
    local tracker = moveSystem(systems, S.ObjectiveTracker, nil, "TOPRIGHT", "UIParent", "TOPRIGHT", -110, -TRACKER_TOP)
    -- the setting counts from 400 in steps of 10; taller than the room left, the game pushes it over the minimap
    local steps = math.floor((height - TRACKER_TOP - TRACKER_BOTTOM - 400) / 10)
    for _, set in ipairs(tracker and tracker.settings or {}) do
        if set.setting == Enum.EditModeObjectiveTrackerSetting.Height then set.value = math.max(0, math.min(60, steps)) end
    end
    -- the experience and reputation bars go to the top edge: the bottom one is Vortex's data texts and bars
    local bars = Enum.EditModeStatusTrackingBarSystemIndices
    moveSystem(systems, S.StatusTrackingBar, bars.StatusTrackingBar1, "TOP", "UIParent", "TOP", 0, 0)
    moveSystem(systems, S.StatusTrackingBar, bars.StatusTrackingBar2, "TOP", "UIParent", "TOP", 0, -17)
    for i, s in ipairs(systems) do
        -- Forever: from the bottom centre to the corner Retail has them in
        if s.system == S.MicroMenu and s.anchorInfo.relativeTo == "UIParent" then
            moveSystem(systems, S.MicroMenu, nil, "BOTTOMRIGHT", "UIParent", "BOTTOMRIGHT", -6, 4)
            moveSystem(systems, S.Bags, nil, "BOTTOMRIGHT", "MicroMenuContainer", "TOPRIGHT", 0, 4)
        elseif s.system == S.ChatFrame then
            for _, own in ipairs(mine or {}) do if own.system == S.ChatFrame then systems[i] = CopyTable(own) end end
        end
    end
    return systems
end

-- Makes the layout when it is not there yet and switches to it. Returns true (the caller must reload), or false and
-- the reason to show: in combat, Blizzard's Edit Mode is open, or the account has its five layouts already.
function EM:UseVortexLayout()
    local why = busy()
    if why then return false, why end
    local info = C_EditMode.GetLayouts()
    local before = info.activeLayout
    local current = info.layouts[before - presetCount()]
    local _, index = findLayout(info, VORTEX_LAYOUT)
    if not index then _, index = findLayout(info, OLD_LAYOUT) end
    if index then
        C_EditMode.SetActiveLayout(index)
    else
        local Account = Enum.EditModeLayoutType.Account
        local at = 0
        for i, l in ipairs(info.layouts) do if l.layoutType == Account then at = i end end
        if at >= Constants.EditModeConsts.EditModeMaxLayoutsPerType then return false, ns.L.GEN_GAME_LAYOUT_FULL end
        local layout = EditModePresetLayoutManager:GetCopyOfPresetLayouts()[1]
        layout.layoutIndex = nil
        layout.layoutName, layout.layoutType = VORTEX_LAYOUT, Account
        EM.VortexSystems(layout.systems, current and current.systems, UIParent:GetHeight())
        table.insert(info.layouts, at + 1, layout) -- account layouts first, then the character's, as the game keeps them
        C_EditMode.SaveLayouts(info)
        C_EditMode.OnLayoutAdded(presetCount() + at + 1, true, false)
    end
    -- Vortex's own frames keep their places, which are saved per game layout
    local layouts = ns.DB.sv.global.layouts
    if layouts[VORTEX_LAYOUT] == nil and layouts[self:ActiveLayout()] then
        layouts[VORTEX_LAYOUT] = CopyTable(layouts[self:ActiveLayout()])
    end
    if before ~= index then
        local g = ns.DB.sv.global
        g.gameLayoutBefore = g.gameLayoutBefore or {}
        g.gameLayoutBefore[ns.DB.charKey] = { index = before, name = current and current.layoutName }
    end
    return true
end

-- Back to the layout this character used before. Same returns.
function EM:LeaveVortexLayout()
    local why = busy()
    if why then return false, why end
    local was = (ns.DB.sv.global.gameLayoutBefore or {})[ns.DB.charKey] or {}
    local _, index = findLayout(C_EditMode.GetLayouts(), was.name)
    if not index and not was.name and was.index and was.index <= presetCount() then index = was.index end
    C_EditMode.SetActiveLayout(index or 1)
    return true
end

LEM:RegisterCallback("layout", function(layoutName)
    for _, entry in pairs(registered) do ns.SafeCall(apply, entry, layoutName) end
end)
