local _, ns = ...
local L = ns.L
local W, Skin = ns.Widgets, ns.Skin

--[[ Movers: positioning for the frames Edit Mode cannot reach (ARCHITECTURE §16).
    * Only a curated list of Blizzard frames, each verified against 12.1.5 FrameXML to be outside Edit Mode
      and the UIParent managed-frame layout, plus Phoenix's own frames (M:Register).
    * A runtime guard refuses anything Edit Mode manages (frame.system, isManagedFrame, or listed in
      EditModeManagerFrame.registeredSystemFrames). Those fields are only read, never written.
    * We never call StartMoving/SetMovable on a Blizzard frame: the user drags a Phoenix overlay and the
      target only receives ClearAllPoints/SetPoint/SetScale/SetAlpha. Protected targets are touched
      out of combat only (ns.Combat:Run); unlock mode itself closes when combat starts.
    * Positions are per profile: db.frames[key] = { point, x, y (UIParent units), scale, alpha }.
      The original anchors are kept in memory so "reset" restores Blizzard's own layout.
    * Snapping to other frames' edges, an arrow-key switch, live coordinates, an unlock key (an override
      binding to our own button, set out of combat) and one scale for Blizzard's UI panel windows (M.WINDOWS,
      none of them Edit Mode systems; scaled on show, protected ones out of combat only).
    * Any named frame, a per-frame hide (alpha 0, kept against Blizzard's own SetAlpha)
      and a scale per Blizzard window on top of the shared one (db.windowScales[name]).
    * A frame can be attached to another so they move together (db.links, Links.lua). ]]
local M = ns:NewModule("Movers", {
    label = "MOVERS", desc = "MOVERS_DESC", category = "interface", order = 95,
    defaults = { showHidden = false, grid = true, gridSize = 32, snap = true, frames = {}, snapFrames = true, arrows = true, coords = true,
        unlockKey = "", windowScale = 1, windowScales = {}, any = {}, links = {} },
})

local OVERLAY_MIN_W, OVERLAY_MIN_H = 48, 20 -- the box matches the frame; tiny frames still get a grabbable box
local SCALE_MIN, SCALE_MAX, ALPHA_MIN = 0.5, 2, 0.2

-- noAlpha: Blizzard animates the frame's alpha itself (fading text, banners, toasts), so a stored alpha
-- would be overwritten. noScale: the visible children are not parented to the frame (alert pool lives on
-- UIParent), so scaling the anchor does nothing. hook: a method that re-anchors the frame.
M.BLIZZARD = {
    { key = "ZoneText", frame = "ZoneTextFrame", label = "MOVERS_ZONE_TEXT", noAlpha = true },
    { key = "SubZoneText", frame = "SubZoneTextFrame", label = "MOVERS_SUBZONE_TEXT", noAlpha = true },
    { key = "Errors", frame = "UIErrorsFrame", label = "MOVERS_ERRORS" },
    { key = "Alerts", frame = "AlertFrame", label = "MOVERS_ALERTS", noAlpha = true, noScale = true },
    { key = "TopWidgets", frame = "UIWidgetTopCenterContainerFrame", label = "MOVERS_TOP_WIDGETS" },
    { key = "BossBanner", frame = "BossBanner", label = "MOVERS_BOSS_BANNER", noAlpha = true },
    { key = "EventToasts", frame = "EventToastManagerFrame", label = "MOVERS_EVENT_TOASTS", noAlpha = true, hook = "UpdateAnchor" },
    { key = "ReadyCheck", frame = "ReadyCheckFrame", label = "MOVERS_READY_CHECK", noAlpha = true },
}

-- UI panel windows "Scale Blizzard windows" applies to (several load on demand; scaled when shown).
M.WINDOWS = { "CharacterFrame", "PVEFrame", "FriendsFrame", "MerchantFrame", "MailFrame", "GossipFrame", "QuestFrame",
    "BankFrame", "PlayerSpellsFrame", "CollectionsJournal", "EncounterJournal", "AchievementFrame", "ProfessionsFrame",
    "AuctionHouseFrame", "WeeklyRewardsFrame", "CommunitiesFrame", "PlayerChoiceFrame",
    -- not in every client, or loaded on demand (those scale when shown)
    "InspectFrame", "TradeFrame", "LootFrame", "ClassTrainerFrame", "FlightMapFrame", "GuildBankFrame", "DressUpFrame",
    "AddonList",
    -- small ones
    "MacroFrame", "TimeManagerFrame", "CalendarFrame", "ItemSocketingFrame", "ItemUpgradeFrame",
    "ChallengesKeystoneFrame", "ArchaeologyFrame", "ScrappingMachineFrame", "ExpansionLandingPage",
    "ProfessionsBookFrame", "ProfessionsCustomerOrdersFrame", "PetStableFrame", "TabardFrame", "BlackMarketFrame",
    "WardrobeFrame", "MajorFactionRenownFrame", "ItemInteractionFrame", "ChatConfigFrame", "TaxiFrame",
    "PetitionFrame" }
-- Windows of systems WoW Forever does not have (no Adventure Guide, Great Vault, keystones, expansion summary,
-- renown, crafting orders, item upgrades, scrapping, archaeology or Black Market there): not offered on Forever.
local RETAIL_WINDOWS = { EncounterJournal = true, WeeklyRewardsFrame = true, ChallengesKeystoneFrame = true,
    ExpansionLandingPage = true, MajorFactionRenownFrame = true, ProfessionsCustomerOrdersFrame = true, ItemUpgradeFrame = true,
    ScrappingMachineFrame = true, ArchaeologyFrame = true, BlackMarketFrame = true }
if ns.flavor == "forever" then
    for i = #M.WINDOWS, 1, -1 do if RETAIL_WINDOWS[M.WINDOWS[i]] then table.remove(M.WINDOWS, i) end end
end

local entries, byKey = {}, {}
for _, e in ipairs(M.BLIZZARD) do entries[#entries + 1] = e; byKey[e.key] = e end

local unlocked, selected = false, nil
local hookAlpha -- (e, f) keeps a hidden frame hidden; defined with the hide code below
local toolbar, grid

---------------------------------------------------------------- targets
local function resolve(e)
    if e.target then return e.target end
    local f = e.frame and _G[e.frame]
    if type(f) == "table" and f.GetObjectType then e.target = f end
    return e.target
end

-- Anything Edit Mode or the managed-frame layout owns is off limits (reading these fields is taint-free).
function M.IsManaged(f)
    if f.system ~= nil or f.isManagedFrame then return true end
    local list = EditModeManagerFrame and EditModeManagerFrame.registeredSystemFrames
    if type(list) == "table" then
        for _, s in ipairs(list) do if s == f then return true end end
    end
    return false
end

local function usable(e)
    local f = resolve(e)
    if not f or f:IsForbidden() then return nil end
    if e.store and e.store.active and not e.store.active() then return nil end
    -- only frames that are on screen get a box (a switched-off module, an empty party frame when solo, a
    -- Blizzard message frame with nothing to say). Test frames (/pui test) make the group and boss frames show.
    if not f:IsVisible() and not M.db.showHidden then return nil end
    if not e.owned and M.IsManaged(f) then
        if not e.refused then e.refused = true; ns:Debug("Movers: %s is managed by Edit Mode, skipped", e.key) end
        return nil
    end
    return f
end

local function uiScale(f) return f:GetEffectiveScale() / UIParent:GetEffectiveScale() end

local function blocked(f) return InCombatLockdown() and f:IsProtected() end

-- Can this frame be measured and placed right now (on screen or not)?
function M.CanPlace(e)
    local f = resolve(e)
    if not f or f:IsForbidden() or blocked(f) or (e.store and e.store.active and not e.store.active()) then return false end
    return e.owned or not M.IsManaged(f)
end

-- Keep Blizzard's own anchors the first time we touch a frame.
local function remember(e, f)
    if e.orig then return end
    local points = {}
    for i = 1, f:GetNumPoints() do points[i] = { f:GetPoint(i) } end
    e.orig = { points = points, scale = f:GetScale(), alpha = f:GetAlpha() }
end

-- A store lets a module keep the position in its own settings (action bars write bars.<key>.point/x/y…) and
-- place the frame itself: { get() -> {point,x,y,scale,alpha}|nil, set(s), apply(), reset(), active(),
-- preview(unlocked) (optional: show or drop a sample when Layout mode opens or closes) }.
local function saved(e)
    if e.store then return e.store.get() end
    return M.db.frames[e.key]
end

local function apply(e)
    if e.store then return e.store.apply() end
    local f = usable(e)
    if not f then return end
    if blocked(f) then return ns.Combat:Run("movers." .. e.key, apply, e) end
    local s = saved(e)
    if not s then return end
    remember(e, f)
    e.applying = true
    if not e.noScale and s.scale then f:SetScale(ns.Util.SafeScale(s.scale)) end
    if not e.noAlpha then
        if s.hidden then f:SetAlpha(0) elseif s.alpha then f:SetAlpha(s.alpha) end
    end
    if s.point then
        local k = uiScale(f) -- offsets are in the frame's own units
        f:ClearAllPoints()
        f:SetPoint(s.point, UIParent, s.point, s.x / k, s.y / k)
    end
    e.applying = false
end

local function restore(e)
    if e.store then return e.store.reset() end
    local f = resolve(e)
    if not f or not e.orig then return end
    if blocked(f) then return ns.Combat:Run("movers." .. e.key, restore, e) end
    f:SetScale(ns.Util.SafeScale(e.orig.scale))
    if not e.noAlpha then f:SetAlpha(e.orig.alpha) end
    f:ClearAllPoints()
    for _, p in ipairs(e.orig.points) do f:SetPoint(unpack(p)) end
    e.orig = nil
end

---------------------------------------------------------------- undo / redo
-- Every move, scale, opacity, exact position and reset in Layout mode is a step that Undo takes back and Redo
-- puts again (Ctrl+Z / Ctrl+Y over a box, or the toolbar). Steps on the same frame within a moment (a drag of the
-- wheel, held arrow keys) are one step. The history is kept for this session only.
local history, future = {}, {}
local MERGE, HISTORY_MAX = 0.8, 100
local function copy(s)
    if type(s) ~= "table" then return nil end
    local t = {}
    for k, v in pairs(s) do t[k] = v end
    return t
end
-- Where entry e is now, with its attachment and the frames attached to it: they follow it, so they go back with it.
local function snapshot(e, time)
    local kids = {}
    for i, kid in ipairs(M.Followers(e.key)) do kids[i] = { key = kid.key, before = copy(saved(kid)) } end
    return { key = e.key, before = copy(saved(e)), link = M.CopyLink(e.key), kids = kids, time = time }
end
-- Called before a change to entry e: remembers where it was.
local function record(e)
    local now = GetTime()
    local last = history[#history]
    if last and last.key == e.key and now - last.time < MERGE then last.time = now; return end
    history[#history + 1] = snapshot(e, now)
    if #history > HISTORY_MAX then table.remove(history, 1) end
    wipe(future)
end
-- Puts entry e back to the saved place s (nil: its default place).
local function setSaved(e, s)
    if s then
        if e.store then e.store.set(copy(s)) else M.db.frames[e.key] = copy(s) end
        apply(e)
    else
        if not e.store then M.db.frames[e.key] = nil end
        restore(e)
    end
end
local function moveStep(from, to)
    local h = table.remove(from)
    if not h then return false end
    local e = byKey[h.key]
    if not e then return false end
    local f = resolve(e)
    if f and blocked(f) then from[#from + 1] = h; return false end
    to[#to + 1] = snapshot(e, 0)
    setSaved(e, h.before)
    M.db.links[h.key] = h.link
    M.WhileFollowing(function()
        for _, k in ipairs(h.kids) do
            local kid = byKey[k.key]
            if kid then setSaved(kid, k.before); if M.AfterStep then M.AfterStep(kid) end end
        end
    end)
    if M.AfterStep then M.AfterStep(e) end
    return true
end
function M:Undo() return moveStep(history, future) end
function M:Redo() return moveStep(future, history) end
function M:CanUndo() return #history > 0 end
function M:CanRedo() return #future > 0 end
function M:ClearHistory() wipe(history); wipe(future) end
M.Record = record

local function hookTarget(e)
    local f = resolve(e)
    if e.hooked or not f or not e.hook or type(f[e.hook]) ~= "function" then return end
    e.hooked = true
    hooksecurefunc(f, e.hook, function()
        if M:IsEnabled() and not e.applying and saved(e) then apply(e) end
    end)
end

function M:ApplyAll()
    for _, e in ipairs(entries) do
        hookTarget(e)
        if e.store then -- the owning module places its own frames
        elseif saved(e) then
            apply(e)
            local f = M.IsHidden(e) and resolve(e)
            if f then hookAlpha(e, f) end
        else restore(e) end
    end
end

-- Phoenix frames (bug indicator, action bars …) join the list at runtime. `store` is optional (see saved()).
function M:Register(key, frame, label, store)
    if byKey[key] then byKey[key].target = frame; byKey[key].store = store or byKey[key].store; return end
    local e = { key = key, target = frame, text = label, owned = true, store = store }
    entries[#entries + 1], byKey[key] = e, e
    if self:IsEnabled() and saved(e) and not store then apply(e) end
end

function M:GetEntries() return entries end
function M:GetEntry(key) return byKey[key] end

-- Opens Layout with one frame selected: every "Move" row in the options comes here, so there is one place to
-- move a frame. Closes the settings window while you place it.
function M:Focus(key)
    if ns.Config and ns.Config.frame then ns.Config.frame:Hide() end
    self:SetUnlocked(true)
    local e = byKey[key]
    if e then self:Select(e) end
    return e ~= nil
end
function M:IsUnlocked() return unlocked end
function M:LabelOf(e) return e.text or L[e.label] end

---------------------------------------------------------------- geometry (UIParent units)
local function centerOf(f)
    local x, y = f:GetCenter()
    if not x or not y then return nil end
    local s = uiScale(f)
    return x * s, y * s, f:GetWidth() * s, f:GetHeight() * s
end

-- Offset of one axis for a frame of `size` centred at c on a screen of `total`: by thirds the nearest edge
-- ("LEFT"/"BOTTOM" = low, "RIGHT"/"TOP" = high) or the middle; the frame's matching edge is anchored.
local function axis(c, size, total, low, high)
    if c < total / 3 then return low, c - size / 2 end
    if c > total * 2 / 3 then return high, c + size / 2 - total end
    return "", c - total / 2
end

-- The {point, x, y} that puts the target's centre on (cx, cy); `s` (optional) is filled in.
local function placement(e, cx, cy, scale, s)
    local f = resolve(e)
    s = s or {}
    scale = scale or s.scale or f:GetScale()
    local ratio = scale / f:GetScale()
    local _, _, w, h = centerOf(f)
    local hx, x = axis(cx, (w or 0) * ratio, UIParent:GetWidth(), "LEFT", "RIGHT")
    local vy, y = axis(cy, (h or 0) * ratio, UIParent:GetHeight(), "BOTTOM", "TOP")
    local point = vy .. hx
    s.point, s.x, s.y = point ~= "" and point or "CENTER", math.floor(x + 0.5), math.floor(y + 0.5)
    return s, scale
end

M.CenterOf = centerOf

-- Save the target so its centre lands on (cx, cy).
local function placeAt(e, cx, cy, scale, alpha)
    local s
    s, scale = placement(e, cx, cy, scale, saved(e))
    if not e.noScale then s.scale = scale end
    if alpha and not e.noAlpha then s.alpha, s.hidden = alpha, nil end -- a chosen opacity shows a hidden frame again
    if e.store then e.store.set(s) else M.db.frames[e.key] = s end
    apply(e)
end
local function commit(e, cx, cy, scale, alpha)
    record(e)
    placeAt(e, cx, cy, scale, alpha)
    M.Moved(e)
end
M.PlaceAt = placeAt

local function snapped(v, origin)
    local g = M.db.gridSize
    if not M.db.snap or g <= 0 then return v end
    return origin + math.floor((v - origin) / g + 0.5) * g
end

-- Edge snapping: pull the dragged box's centre so one of its edges (or its centre line) meets another
-- shown frame's edge when within SNAP px. Returns the adjusted centre.
local SNAP = 10
function M.SnapToEdges(cx, cy, w, h, others)
    local bestX, bestY = SNAP + 1, SNAP + 1
    local nx, ny = cx, cy
    for _, o in ipairs(others) do
        local ox, oy, ow, oh = o[1], o[2], o[3], o[4]
        for _, mine in ipairs({ -w / 2, 0, w / 2 }) do
            for _, theirs in ipairs({ -ow / 2, 0, ow / 2 }) do
                local d = (ox + theirs) - (cx + mine)
                if math.abs(d) < math.abs(bestX) then bestX, nx = d, cx + d end
            end
        end
        for _, mine in ipairs({ -h / 2, 0, h / 2 }) do
            for _, theirs in ipairs({ -oh / 2, 0, oh / 2 }) do
                local d = (oy + theirs) - (cy + mine)
                if math.abs(d) < math.abs(bestY) then bestY, ny = d, cy + d end
            end
        end
    end
    return nx, ny
end

---------------------------------------------------------------- overlays
local overlays = {}

local function paintOverlay(o)
    local sel = selected == o.entry
    -- the frame the selected one is attached to, and the ones attached to it, light up with it
    local kin = selected and not sel and M.AreLinked(o.entry.key, selected.key)
    -- glass rather than a slab: the box is easy to find and grab, and what it covers still shows through
    Skin:Panel(o, "base", { border = (sel or kin) and "accent.primary" or "border.strong", round = W.Metrics.radius.box,
        fillA = o.big and 0.35 or 0.66 })
    o.linkIcon:SetShown(M.LinkTarget(o.entry.key) ~= nil)
    -- big boxes (combat text areas, banners) are mostly empty space: a faint fill keeps the frames under them
    -- readable (they covered half the screen)
    W.Color(o.fill, "accent.primary", sel and 0.22 or (o.big and 0.04 or 0.1))
    Skin:Text(o.label, o.role or "body", sel and "text.primary" or "text.secondary")
end

local function syncOverlay(o)
    local f = resolve(o.entry)
    local cx, cy, w, h = centerOf(f)
    if not cx then o:Hide(); return end
    o:ClearAllPoints()
    o:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx, cy)
    w, h = math.max(OVERLAY_MIN_W, w), math.max(OVERLAY_MIN_H, h)
    o:SetSize(w, h)
    -- the name always fits inside its box: smaller type on small boxes, elided when still too long;
    -- the coordinates line only where there is room for all of it
    local s = saved(o.entry)
    o.state:SetWidth(0)
    o.state:SetText(s and s.point and ("%s  %d, %d"):format(s.point, s.x, s.y) or L.MOVERS_DEFAULT_POS)
    local roomy = h >= 34 and (tonumber(o.state:GetUnboundedStringWidth()) or 0) <= w - 8
    o.role = (w < 120 or h < 26) and "small" or "body"
    Skin:Text(o.label, o.role, selected == o.entry and "text.primary" or "text.secondary")
    o.label:SetText(M.IsHidden(o.entry) and L.MOVERS_HIDDEN_BOX:format(M:LabelOf(o.entry)) or M:LabelOf(o.entry))
    o.label:SetWidth(w - 8)
    o.label:ClearAllPoints()
    -- a big box names itself in its top edge, so boxes that overlap (boss banner over the combat areas) do
    -- not stack their names in the same middle spot
    o.big = w > 360 or h > 160
    if o.big then
        o.label:SetPoint("TOP", 0, -8)
    else
        o.label:SetPoint("CENTER", 0, (roomy and M.db.coords) and 6 or 0)
    end
    paintOverlay(o)
    o.state:SetWidth(w - 8)
    o:SetFrameLevel(60 + math.max(0, 20 - math.floor(w * h / 20000))) -- smaller boxes on top, so each stays clickable
    o.state:SetShown(M.db.coords and roomy)
    -- a registered frame may draw extra guides inside its box (combat text areas draw their scroll path)
    local st = o.entry.store
    if st and st.decorate then ns.SafeCall(st.decorate, o, w, h) end
end

-- Puts a registered frame's box back over the frame (another module moved the frame itself, e.g. the other
-- bars of an action bar multi-selection following the dragged one).
function M:SyncOverlay(key)
    local o = overlays[key]
    if o then syncOverlay(o) end
end

-- After an undo or redo: the box, the toolbar and listeners follow the frame.
function M.AfterStep(e)
    if overlays[e.key] then syncOverlay(overlays[e.key]) end
    if toolbar then toolbar:Update() end
    ns.Events:Fire("PUI_MOVERS")
end

-- Every other shown overlay's box, for edge snapping.
local function otherBoxes(self)
    local out = {}
    for _, other in pairs(overlays) do
        if other ~= self and other:IsShown() and not M.Follows(other.entry.key, self.entry.key) then
            local x, y = other:GetCenter()
            if x then out[#out + 1] = { x, y, other:GetWidth(), other:GetHeight() } end
        end
    end
    -- the screen too: its centre lines and edges pull a box (a frame centred by hand landed a pixel off)
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    out[#out + 1] = { sw / 2, sh / 2, sw, sh }
    return out
end

-- Centre (UIParent units) of the overlay at the end of a drag: grid snap, then edge snap.
local function dropPoint(self)
    local cx, cy = self:GetCenter()
    cx, cy = snapped(cx, UIParent:GetWidth() / 2), snapped(cy, UIParent:GetHeight() / 2)
    if M.db.snapFrames then cx, cy = M.SnapToEdges(cx, cy, self:GetWidth(), self:GetHeight(), otherBoxes(self)) end
    return cx, cy
end

local function selectEntry(e)
    selected = e
    for _, o in pairs(overlays) do paintOverlay(o) end
    if toolbar then toolbar:Update() end
end

local function nudge(e, dx, dy)
    local f = resolve(e)
    if not f or blocked(f) then return end
    local cx, cy = centerOf(f)
    if not cx then return end
    commit(e, cx + dx, cy + dy)
    if overlays[e.key] then syncOverlay(overlays[e.key]) end
    if toolbar then toolbar:Update() end
end
M.Nudge = nudge

-- Exact placement from the popup: the saved {point, x, y} (UIParent units), or for a frame never moved the
-- numbers of where it is now (nothing is saved until a value is changed).
function M.PositionOf(e)
    local s = saved(e)
    if s and s.point then return s end
    local f = resolve(e)
    if not f or blocked(f) then return nil end
    local cx, cy = centerOf(f)
    if not cx then return nil end
    return (placement(e, cx, cy))
end
function M.SetPosition(e, point, x, y)
    local f = resolve(e)
    if not f or blocked(f) then return end
    local s = M.PositionOf(e)
    if not s then return end
    record(e)
    s = saved(e) or s
    if not e.noScale and not s.scale then s.scale = f:GetScale() end
    s.point, s.x, s.y = point or s.point, math.floor((x or s.x) + 0.5), math.floor((y or s.y) + 0.5)
    if e.store then e.store.set(s) else M.db.frames[e.key] = s end
    apply(e)
    M.Moved(e)
    if overlays[e.key] then syncOverlay(overlays[e.key]) end
    if toolbar then toolbar:Update() end
end

-- A new anchor for a frame that stays where it is (the anchor picker): the offsets are worked out from the frame's
-- current place, so picking TOPRIGHT keeps the frame put and only changes which corner its numbers count from.
function M.OffsetsFor(point, cx, cy, w, h, sw, sh)
    local x, y = cx - sw / 2, cy - sh / 2
    if point:find("LEFT") then x = cx - w / 2 elseif point:find("RIGHT") then x = cx + w / 2 - sw end
    if point:find("BOTTOM") then y = cy - h / 2 elseif point:find("TOP") then y = cy + h / 2 - sh end
    return math.floor(x + 0.5), math.floor(y + 0.5)
end
function M.SetAnchorKeepingPlace(e, point)
    local f = resolve(e)
    if not f or blocked(f) then return end
    local cx, cy, w, h = centerOf(f)
    if not cx then return end
    local x, y = M.OffsetsFor(point, cx, cy, w, h, UIParent:GetWidth(), UIParent:GetHeight())
    M.SetPosition(e, point, x, y)
    return x, y
end

local function setScale(e, v)
    local f = resolve(e)
    if e.noScale or not f or blocked(f) then return end
    local cx, cy = centerOf(f)
    if not cx then return end
    commit(e, cx, cy, math.max(SCALE_MIN, math.min(SCALE_MAX, v)))
    if overlays[e.key] then syncOverlay(overlays[e.key]) end
    if toolbar then toolbar:Update() end
end

local function setAlpha(e, v)
    local f = resolve(e)
    if e.noAlpha or not f or blocked(f) then return end
    local cx, cy = centerOf(f)
    if not cx then return end
    commit(e, cx, cy, nil, math.max(ALPHA_MIN, math.min(1, v)))
    if toolbar then toolbar:Update() end
end
M.SetFrameScale, M.SetFrameAlpha = setScale, setAlpha

function M:ResetFrame(key)
    local e = byKey[key]
    if not e then return end
    record(e)
    self.db.links[key] = nil -- its own place again, so attached to nothing
    if not e.store then self.db.frames[key] = nil end
    restore(e)
    M.Moved(e)
    if overlays[key] then syncOverlay(overlays[key]) end
    if toolbar then toolbar:Update() end
    ns.Events:Fire("PUI_MOVERS")
end

---------------------------------------------------------------- any frame
-- Add any named frame to Layout mode, by typing its name or by clicking it on screen. It then moves, scales and
-- fades like the built-in entries (per profile, db.frames["any:<name>"]). Frames Edit Mode manages, forbidden
-- frames and the screen roots are refused; protected ones are placed out of combat only (apply / blocked).
local ROOTS = { UIParent = true, WorldFrame = true }
local function anyKey(name) return "any:" .. name end
M.AnyKey = anyKey

function M.FrameByName(name)
    name = type(name) == "string" and name:match("^%s*(.-)%s*$") or ""
    if name == "" or ROOTS[name] then return nil, "MOVERS_ANY_BAD" end
    local f = _G[name]
    if type(f) ~= "table" or type(f.GetObjectType) ~= "function" or not f.SetPoint then return nil, "MOVERS_ANY_BAD" end
    if f:IsForbidden() then return nil, "MOVERS_ANY_BAD" end
    if M.IsManaged(f) then return nil, "MOVERS_ANY_MANAGED" end
    -- a UI panel window: UIParent's panel layout places those and would fight a saved spot (6 Dec audit)
    if type(UIPanelWindows) == "table" and rawget(UIPanelWindows, name) then return nil, "MOVERS_ANY_MANAGED" end
    return f, name
end

local function registerAny(name)
    local key = anyKey(name)
    if byKey[key] then return byKey[key] end
    local e = { key = key, frame = name, text = name, any = true }
    entries[#entries + 1], byKey[key] = e, e
    return e
end

function M:AddAnyFrame(name)
    local f, clean = M.FrameByName(name)
    if not f then return nil, clean end
    local list = self.db.any
    for _, n in ipairs(list) do if n == clean then return clean end end
    list[#list + 1] = clean
    registerAny(clean)
    ns.Events:Fire("PUI_MOVERS")
    return clean
end

function M:RemoveAnyFrame(name)
    local list, key = self.db.any, anyKey(name or "")
    local found
    for i = #list, 1, -1 do if list[i] == name then table.remove(list, i); found = true end end
    if not found then return false end
    self:ResetFrame(key)
    for child, t in pairs(self.db.links) do if t.to == key then self.db.links[child] = nil end end
    for i = #entries, 1, -1 do if entries[i].key == key then table.remove(entries, i) end end
    byKey[key] = nil
    if overlays[key] then overlays[key]:Hide(); overlays[key] = nil end
    ns.Events:Fire("PUI_MOVERS")
    return true
end

function M:RegisterAnyFrames()
    for _, n in ipairs(self.db.any or {}) do registerAny(n) end
end

-- The named frame under a screen point's mouse focus: the first ancestor with a global name that is usable.
function M.NamedAncestor(f)
    while f and f.GetName do
        local n = f:GetName()
        if n and not ROOTS[n] and _G[n] == f and M.FrameByName(n) then return n end
        f = f.GetParent and f:GetParent()
    end
end

-- Click-to-pick: a full-screen catcher takes the next click, steps aside, and reads what was under the mouse.
local catcher
function M:PickFrame(done)
    if InCombatLockdown() then return false end
    if not catcher then
        catcher = CreateFrame("Button", nil, UIParent)
        catcher:SetAllPoints(UIParent)
        catcher:SetFrameStrata("TOOLTIP")
        catcher.tint = catcher:CreateTexture(nil, "BACKGROUND")
        catcher.tint:SetAllPoints(); catcher.tint:SetColorTexture(1, 0.5, 0.1, 0.08)
        catcher.text = catcher:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        catcher.text:SetPoint("TOP", 0, -120)
        catcher:RegisterForClicks("AnyUp")
    end
    catcher.text:SetText(L.MOVERS_ANY_PICKING)
    catcher:SetScript("OnClick", function(self, button)
        self:Hide()
        if button ~= "LeftButton" then return done(nil) end
        C_Timer.After(0, function()
            local foci = GetMouseFoci and GetMouseFoci() or {}
            local name
            for _, f in ipairs(foci or {}) do name = name or M.NamedAncestor(f) end
            done(name)
        end)
    end)
    catcher:Show()
    return true
end

function M:ResetAll()
    wipe(self.db.links)
    for _, e in ipairs(entries) do
        if not e.store then self.db.frames[e.key] = nil end
        restore(e)
    end
    for _, o in pairs(overlays) do syncOverlay(o) end
    if toolbar then toolbar:Update() end
    ns.Events:Fire("PUI_MOVERS")
end

-- Hide: the frame fades to nothing but keeps its place, its events and its Show/Hide
-- logic, so nothing Blizzard does with it changes. Blizzard code that sets the frame's alpha itself is answered by a
-- post-hook (never in combat on a protected frame). Phoenix's own frames (stores) have their own on/off switches,
-- and noAlpha frames animate their alpha themselves, so neither offers it.
function M.CanHide(e) return e ~= nil and not e.store and not e.noAlpha end
function M.IsHidden(e)
    if not M.CanHide(e) then return false end
    local s = saved(e)
    return s ~= nil and s.hidden == true
end

function hookAlpha(e, f)
    if e.alphaHooked then return end
    e.alphaHooked = true
    hooksecurefunc(f, "SetAlpha", function(frame)
        if e.applying or not M:IsEnabled() or not M.IsHidden(e) or blocked(frame) then return end
        e.applying = true
        frame:SetAlpha(0)
        e.applying = false
    end)
    -- a frame first shown after login (apply skips frames that are not on screen) takes its saved state then
    f:HookScript("OnShow", function() if M:IsEnabled() and saved(e) then apply(e) end end)
end

function M:SetHidden(key, on)
    local e = byKey[key]
    if not M.CanHide(e) then return false end
    local f = resolve(e)
    if not f or f:IsForbidden() or blocked(f) then return false end
    remember(e, f)
    local s = self.db.frames[key] or {}
    s.hidden = on and true or nil
    if next(s) == nil then
        self.db.frames[key] = nil
        restore(e)
    else
        self.db.frames[key] = s
        e.applying = true
        f:SetAlpha(on and 0 or s.alpha or (e.orig and e.orig.alpha) or 1)
        e.applying = false
        apply(e)
    end
    if on then hookAlpha(e, f) end
    if overlays[key] then syncOverlay(overlays[key]) end
    if toolbar then toolbar:Update() end
    ns.Events:Fire("PUI_MOVERS")
    return true
end

local ARROWS = { UP = { 0, 1 }, DOWN = { 0, -1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }

local function overlayFor(e)
    local o = overlays[e.key]
    if o then return o end
    o = CreateFrame("Button", nil, UIParent)
    o.entry = e
    o:SetFrameStrata("DIALOG")
    o:SetFrameLevel(60)
    o:SetClampedToScreen(true)
    o:SetMovable(true)
    o:EnableMouse(true)
    o:EnableMouseWheel(true)
    o:RegisterForDrag("LeftButton")
    o:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    o.fill = W.Texture(o, "BACKGROUND", 1)
    Skin:RoundFill(o, o.fill, W.Metrics.radius.box)
    o.label = W.Text(o, "body", "text.primary", "CENTER")
    o.label:SetPoint("CENTER", 0, 6)
    o.label:SetText(M:LabelOf(e))
    o.state = W.Text(o, "small", "text.muted", "CENTER")
    o.state:SetPoint("TOP", o.label, "BOTTOM", 0, -2)
    -- the cog opens this frame's own settings right on the box (Popup.lua)
    o.cog = W:IconButton(o, "cog", 18, L.MOVERS_SETTINGS)
    o.cog:SetPoint("TOPRIGHT", -2, -2)
    o.cog.onClick = function() selectEntry(e); M:OpenPopup(e, o) end
    o.linkIcon = W.Icon(o, "link", 12, "accent.primary")
    o.linkIcon:SetPoint("TOPLEFT", 4, -4)
    Skin:Register(o, paintOverlay)
    o:SetScript("OnDragStart", function(self)
        if blocked(resolve(e)) then return end
        selectEntry(e)
        self.dragging = true
        -- the boxes of the frames attached to it hang on this one until it is dropped
        local x, y = self:GetCenter()
        for _, kid in ipairs(M.Followers(e.key)) do
            local box = overlays[kid.key]
            local bx, by
            if box and box:IsShown() then bx, by = box:GetCenter() end
            if x and bx then box:ClearAllPoints(); box:SetPoint("CENTER", self, "CENTER", bx - x, by - y) end
        end
        self:StartMoving()
        -- live coordinates while dragging
        if M.db.coords then
            self:SetScript("OnUpdate", function(me)
                local mx, my = me:GetCenter()
                if mx then me.state:SetFormattedText("%d, %d", mx - UIParent:GetWidth() / 2, my - UIParent:GetHeight() / 2) end
            end)
        end
    end)
    o:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self:SetScript("OnUpdate", nil)
        self.dragging = false
        commit(e, dropPoint(self))
        syncOverlay(self)
        for _, kid in ipairs(M.Followers(e.key)) do M:SyncOverlay(kid.key) end
        if toolbar then toolbar:Update() end
        ns.Events:Fire("PUI_MOVERS")
    end)
    o:SetScript("OnClick", function(_, button)
        if button == "RightButton" then M:ResetFrame(e.key) else selectEntry(e) end
    end)
    -- Click to edit in the world: a double-click on a box opens that frame's settings, scoped to it
    o:SetScript("OnDoubleClick", function(_, button)
        if button == "LeftButton" and M.OpenSettings then selectEntry(e); M.OpenSettings(e) end
    end)
    o:SetScript("OnMouseWheel", function(_, delta)
        selectEntry(e)
        local s, f = saved(e) or {}, resolve(e)
        if IsShiftKeyDown() then setAlpha(e, (s.alpha or f:GetAlpha()) + delta * 0.05)
        else setScale(e, (s.scale or f:GetScale()) + delta * 0.05) end
    end)
    local function onKey(_, key)
        local dir = ARROWS[key]
        if dir then
            local step = IsShiftKeyDown() and 10 or 1
            selectEntry(e)
            nudge(e, dir[1] * step, dir[2] * step)
        elseif key == "ESCAPE" then
            M:SetUnlocked(false)
        elseif key == "Z" and IsControlKeyDown() then
            if IsShiftKeyDown() then M:Redo() else M:Undo() end
        elseif key == "Y" and IsControlKeyDown() then
            M:Redo()
        end
    end
    -- Arrow keys nudge the hovered overlay. The keyboard is captured only while the cursor is on it, and so is the script: a frame
    -- with a script for keys has the keyboard by itself, and every overlay took every key of Layout mode until it had been left once.
    o:SetScript("OnEnter", function(self)
        if M.db.arrows and not InCombatLockdown() then
            self:SetScript("OnKeyDown", onKey)
            self:EnableKeyboard(true)
        end
        local to = M.LinkTarget(e.key)
        W.ShowTooltip(self, M:LabelOf(e), (to and L.MOVERS_LINKED_TO:format(M:LabelOf(to)) .. "\n" or "") .. L.MOVERS_OVERLAY_TIP)
    end)
    o:SetScript("OnLeave", function(self)
        self:SetScript("OnKeyDown", nil)
        if not InCombatLockdown() then self:EnableKeyboard(false) end
        W.HideTooltip()
    end)
    overlays[e.key] = o
    return o
end

---------------------------------------------------------------- grid
local function buildGrid()
    local g = CreateFrame("Frame", nil, UIParent)
    g:SetAllPoints(UIParent)
    g:SetFrameStrata("DIALOG")
    g:SetFrameLevel(1)
    g:EnableMouse(false)
    g.lines = {}
    function g:Layout()
        for _, t in ipairs(self.lines) do t:Hide() end
        local size = M.db.gridSize
        local w, h = UIParent:GetWidth(), UIParent:GetHeight()
        local n = 0
        local function line(vertical, offset, center)
            n = n + 1
            local t = self.lines[n] or W.Texture(self, "BACKGROUND", 0)
            self.lines[n] = t
            t:ClearAllPoints()
            if vertical then
                t:SetPoint("TOP", self, "TOP", offset, 0); t:SetPoint("BOTTOM", self, "BOTTOM", offset, 0); Skin:Hairline(t, true)
            else
                t:SetPoint("LEFT", self, "LEFT", 0, offset); t:SetPoint("RIGHT", self, "RIGHT", 0, offset); Skin:Hairline(t)
            end
            W.Color(t, center and "accent.primary" or "border.strong", center and 0.7 or 0.35)
            t:Show()
        end
        for i = 0, math.floor(w / 2 / size) do
            line(true, i * size, i == 0)
            if i > 0 then line(true, -i * size) end
        end
        for i = 0, math.floor(h / 2 / size) do
            line(false, i * size, i == 0)
            if i > 0 then line(false, -i * size) end
        end
    end
    Skin:Register(g, function(self) self:Layout() end)
    g:Hide()
    return g
end

---------------------------------------------------------------- unlock mode
function M.EditModeActive()
    local em = _G.EditModeManagerFrame
    return em ~= nil and em.IsShown ~= nil and em:IsShown() == true
end

function M:SetUnlocked(on)
    if on and InCombatLockdown() then
        ns:Print(L.MOVERS_COMBAT)
        return
    end
    if on and not self:IsEnabled() then return end
    -- Blizzard Edit Mode draws its own grid and labels over the same frames (defect #19): one mode at a time
    if on and M.EditModeActive() then
        ns:Print(L.MOVERS_EDITMODE)
        return
    end
    unlocked = on and true or false
    -- frames that only show now and then (flight timer, threat meter) put up a sample first, so they get a box
    for _, e in ipairs(entries) do
        if e.store and e.store.preview then ns.SafeCall(e.store.preview, unlocked) end
    end
    if unlocked then
        M:SyncLinks()
        grid = grid or buildGrid()
        if self.db.grid then grid:Layout(); grid:Show() else grid:Hide() end
        for _, o in pairs(overlays) do o:Hide() end
        for _, e in ipairs(entries) do
            if usable(e) then
                local o = overlayFor(e)
                o:Show()
                syncOverlay(o)
            end
        end
        toolbar = toolbar or self:BuildToolbar() -- Toolbar.lua
        toolbar:Show()
        if not (selected and usable(selected)) then
            selected = nil
            for _, e in ipairs(entries) do if usable(e) then selected = e; break end end
        end
        selectEntry(selected)
    else
        if grid then grid:Hide() end
        for _, o in pairs(overlays) do
            o:EnableKeyboard(false)
            o:Hide()
        end
        if toolbar then toolbar:Hide() end
        if M.ClosePopup then M:ClosePopup() end
    end
    ns.Events:Fire("PUI_MOVERS")
end

function M:GetSelected() return selected end
function M:Select(e) selectEntry(e) end
M.Usable = usable
function M:ShowGrid(on)
    ns.DB:Set(self, "grid", on and true or false)
end

function M:OnSlash()
    self:SetUnlocked(not unlocked)
end

---------------------------------------------------------------- Blizzard windows scale
local scaledHooks = {}
-- A window's own scale (db.windowScales[name]) wins over the shared one.
function M.WindowScaleOf(name)
    local own = name and M.db.windowScales and M.db.windowScales[name]
    return ns.Util.SafeScale(own or M.db.windowScale)
end
local function scaleWindow(f)
    if not (M:IsEnabled() and type(f) == "table" and f.SetScale) or f:IsForbidden() or M.IsManaged(f) then return end
    local want = M.WindowScaleOf(f:GetName())
    if blocked(f) then return ns.Combat:Run("movers.window", scaleWindow, f) end
    if want == 1 and not scaledHooks[f] then return end
    f:SetScale(want)
end

function M:ApplyWindowScale()
    for _, name in ipairs(M.WINDOWS) do
        local f = rawget(_G, name) -- load-on-demand windows may not exist yet
        if type(f) == "table" and f.HookScript then
            if not scaledHooks[f] and ((self.db.windowScale or 1) ~= 1 or (self.db.windowScales or {})[name]) then
                scaledHooks[f] = true
                f:HookScript("OnShow", scaleWindow)
            end
            if scaledHooks[f] and f:IsShown() then scaleWindow(f) end
        end
    end
end

-- nil (or the shared value) clears the window's own scale.
function M:SetWindowScale(name, v)
    self.db.windowScales = self.db.windowScales or {}
    if v ~= nil and math.abs(v - (self.db.windowScale or 1)) < 0.001 then v = nil end
    self.db.windowScales[name] = v
    self:ApplyWindowScale()
end

---------------------------------------------------------------- unlock key
-- An override binding (ours, owned by a hidden frame) clicks our own toggle button: no Blizzard binding changes.
local keyOwner = CreateFrame("Frame")
local toggleButton = CreateFrame("Button", "PhoenixUI_MoversToggle", UIParent)
toggleButton:Hide()
toggleButton:SetScript("OnClick", function() if not InCombatLockdown() then M:SetUnlocked(not unlocked) end end)

-- "ctrl-shift-m" -> "CTRL-SHIFT-M"; empty or malformed keys bind nothing.
function M.NormalizeKey(text)
    local key = tostring(text or ""):upper():gsub("%s+", "")
    if key == "" or key:find("[^%w%-]") then return nil end
    return key
end

function M:ApplyUnlockKey(off)
    ns.Combat:Run("movers.key", function()
        ClearOverrideBindings(keyOwner)
        local key = not off and M:IsEnabled() and M.NormalizeKey(M.db.unlockKey)
        if key then SetOverrideBindingClick(keyOwner, true, key, toggleButton:GetName(), "LeftButton") end
    end)
end

---------------------------------------------------------------- lifecycle
function M:OnEnable()
    self:WatchLinks()
    self:RegisterAnyFrames()
    self:ApplyAll()
    self:ApplyWindowScale()
    self:ApplyUnlockKey()
    ns.Events:On("PLAYER_REGEN_DISABLED", self, function()
        if unlocked then
            self:SetUnlocked(false)
            ns:Print(L.MOVERS_COMBAT_LOCKED)
        end
    end)
    ns.Events:On("ADDON_LOADED", self, function() self:ApplyAll(); self:ApplyWindowScale() end) -- load-on-demand frames
    -- after login and every /reload Blizzard's Edit Mode lays its frames out again from its own layout, after
    -- Phoenix placed them: the saved spots went back to the defaults. Place them again after it.
    local queued
    local function again()
        if queued then return end
        queued = true
        C_Timer.After(0, function() queued = nil; if self:IsEnabled() then self:ApplyAll() end end)
    end
    ns.Events:On("PLAYER_ENTERING_WORLD", self, again)
    -- "Arrange my UI" in the installer when a module switch needed a reload first: open Layout mode now
    local ui = ns.DB.sv.global.ui
    if ui and ui.arrangeOnLoad then
        ui.arrangeOnLoad = nil
        C_Timer.After(1, function() if self:IsEnabled() and not unlocked then self:SetUnlocked(true) end end)
    end
    ns.Events:On("EDIT_MODE_LAYOUTS_UPDATED", self, again)
    ns.Events:On("UI_SCALE_CHANGED", self, function() if grid and grid:IsShown() then grid:Layout() end end)
    ns.Events:On("DISPLAY_SIZE_CHANGED", self, function() if grid and grid:IsShown() then grid:Layout() end end)
    EventRegistry:RegisterCallback("EditMode.Enter", function() if unlocked then self:SetUnlocked(false) end end, self)
end

function M:OnDisable()
    self:SetUnlocked(false)
    self:ApplyUnlockKey(true)
    EventRegistry:UnregisterCallback("EditMode.Enter", self)
    for _, e in ipairs(entries) do if not e.store then restore(e) end end
    -- windows Phoenix scaled go back to the game's scale (out of combat for protected ones)
    for f in pairs(scaledHooks) do
        if not f:IsForbidden() then ns.Combat:Run("movers.unscale." .. tostring(f), f.SetScale, f, 1) end
    end
end

function M:Refresh()
    self:ApplyAll()
    self:ApplyWindowScale()
    self:ApplyUnlockKey()
    if unlocked then
        if self.db.grid then grid:Layout(); grid:Show() else grid:Hide() end
        for _, o in pairs(overlays) do syncOverlay(o) end
        if toolbar then toolbar:Update() end
    end
end

function M:OnProfileChanged()
    self:ClearHistory() -- those steps belong to the other profile or specialization
    self:RegisterAnyFrames()
    if self:ShouldEnable() then
        if self:IsEnabled() then self:Refresh() else self:Enable() end
    else
        self:Disable()
    end
end
