local _, ns = ...
local L = ns.L
local M = ns:GetModule("Movers")

--[[ Attached frames: a frame that moves with another one ("Moves with" on its box in Layout mode).
    db.links[child key] = { to = parent key, mx, px, dx, my, py, dy, at = {...} }: on each axis an edge or the middle
    of the child (mx: -0.5 low, 0 middle, 0.5 high) keeps its distance dx to an edge or the middle of the parent.
    The game's own anchors are never chained: a protected frame hung on a plain one makes that one protected too, and
    every module places its own frames against the screen. The child's saved place is worked out again and stored when
    its parent is moved, scaled or reset in Layout mode, or resized in the settings. So a place is always a place on the
    screen: nothing here runs while playing, and a frame whose module is off simply stays where it was. ]]

-- Frames whose size comes from the settings alone. The others grow and shrink while playing (auras, reminders), so
-- they are followed when moved by hand and never because their size differs.
local STEADY = { ab = "ActionBars", uf = "UnitFrames", cb = "CastBars" }
local function steady(key) return STEADY[key:match("^(%a+)%.") or ""] end

local following = false
function M.IsFollowing() return following end
function M.WhileFollowing(fn)
    if following then return fn() end
    following = true
    ns.SafeCall(fn)
    following = false
end

function M.CopyLink(key)
    local t = M.db.links[key]
    return t and CopyTable(t)
end
-- The entry this frame moves with, nil when it stands alone (or that frame is not there in this session).
function M.LinkTarget(key)
    local t = M.db.links[key]
    return t and M:GetEntry(t.to)
end
function M.AreLinked(a, b)
    local la, lb = M.db.links[a], M.db.links[b]
    return (la and la.to == b) or (lb and lb.to == a) or false
end
-- Does `key` move when `ancestor` moves, directly or through others?
function M.Follows(key, ancestor)
    local seen = {}
    while key and not seen[key] do
        seen[key] = true
        local t = M.db.links[key]
        key = t and t.to
        if key == ancestor then return true end
    end
    return false
end
-- Every frame that moves with this one, each after the one it is attached to.
function M.Followers(key)
    local out, queue, seen = {}, { key }, { [key] = true }
    while queue[1] do
        local parent = table.remove(queue, 1)
        for _, e in ipairs(M:GetEntries()) do
            local t = M.db.links[e.key]
            if t and t.to == parent and not seen[e.key] then
                seen[e.key] = true
                out[#out + 1], queue[#queue + 1] = e, e.key
            end
        end
    end
    return out
end

-- { centre x, centre y, width, height } in UIParent units, nil when it cannot be placed now.
local function rect(e)
    if not M.CanPlace(e) then return nil end
    local x, y, w, h = M.CenterOf(e.target)
    return x and { x, y, w, h }
end

-- One axis: a child beside the parent keeps the gap between the facing edges; one that overlaps the parent's span
-- keeps the edge or middle that lines up best. Returns the child's edge, the parent's edge and the distance.
local function hold(c, cs, p, ps)
    if c - cs / 2 >= p + ps / 2 - 1 then return -0.5, 0.5, (c - cs / 2) - (p + ps / 2) end
    if c + cs / 2 <= p - ps / 2 + 1 then return 0.5, -0.5, (c + cs / 2) - (p - ps / 2) end
    local edge, best
    for _, k in ipairs({ 0, -0.5, 0.5 }) do
        local d = (c + k * cs) - (p + k * ps)
        if not best or math.abs(d) < math.abs(best) then edge, best = k, d end
    end
    return edge, edge, best
end
M.HoldAxis = hold

local function stamp(t, c, p) t.at = { p[1], p[2], p[3], p[4], c[1], c[2], c[3], c[4] } end

-- Takes the distance between the two frames as they stand now.
local function learn(e)
    local t, parent = M.db.links[e.key], M.LinkTarget(e.key)
    local c, p = rect(e), parent and rect(parent)
    if not c or not p then return false end
    t.mx, t.px, t.dx = hold(c[1], c[3], p[1], p[3])
    t.my, t.py, t.dy = hold(c[2], c[4], p[2], p[4])
    stamp(t, c, p)
    return true
end

-- Puts a child back at its distance from its parent.
local function follow(e)
    local t, parent = M.db.links[e.key], M.LinkTarget(e.key)
    local c, p = rect(e), parent and rect(parent)
    if not c or not p then return end
    if not t.dx then learn(e) return end
    M.PlaceAt(e, p[1] + t.px * p[3] + t.dx - t.mx * c[3], p[2] + t.py * p[4] + t.dy - t.my * c[4])
    stamp(t, rect(e) or c, p)
    M:SyncOverlay(e.key)
end

-- After a move, rescale or reset of e by the player: a new distance to its own parent, and its followers come along.
function M.Moved(e)
    if following then return end
    M.WhileFollowing(function()
        if M.LinkTarget(e.key) then learn(e) end
        for _, kid in ipairs(M.Followers(e.key)) do follow(kid) end
    end)
end

-- Attaches a frame to another, where both stand (to = nil: on its own again). Refuses a circle.
function M:SetLink(key, to)
    local e = self:GetEntry(key)
    if not e or key == to or (to and (not self:GetEntry(to) or M.Follows(to, key))) then return false end
    M.Record(e)
    local old = self.db.links[key]
    self.db.links[key] = to and { to = to } or nil
    if to and not learn(e) then self.db.links[key] = old; return false end
    M.AfterStep(e)
    if self:GetSelected() then self:Select(self:GetSelected()) end -- the boxes show who belongs together
    return true
end

-- What a frame can be attached to: every frame on screen that does not already move with it.
function M.LinkChoices(e)
    local out, now = {}, M.LinkTarget(e.key)
    for _, other in ipairs(M:GetEntries()) do
        if other ~= e and (other == now or M.Usable(other)) and not M.Follows(other.key, e.key) then
            out[#out + 1] = { value = other.key, label = M:LabelOf(other) }
        end
    end
    table.sort(out, function(a, b) return a.label < b.label end)
    table.insert(out, 1, { value = "", label = L.MOVERS_LINK_NONE })
    return out
end

-- Settings can move or resize a frame too (a bar's size, a layout set). A parent that changed takes its children
-- along; a child moved on its own keeps its new distance.
local function differs(a, b, from, to)
    for i = from, to do if math.abs(a[i] - b[i]) > 1 then return true end end
    return false
end
local function sync(e, module, moved)
    local t, parent = M.db.links[e.key], M.LinkTarget(e.key)
    if parent and moved[parent.key] then moved[e.key] = true; return follow(e) end
    if not parent or not steady(parent.key) then return end
    if module and steady(parent.key) ~= module and steady(e.key) ~= module then return end
    local c, p = rect(e), rect(parent)
    if not c or not p or not t.at then return end
    local now = { p[1], p[2], p[3], p[4], c[1], c[2], c[3], c[4] }
    if differs(now, t.at, 1, 4) or (steady(e.key) and differs(now, t.at, 7, 8)) then follow(e); moved[e.key] = true
    elseif differs(now, t.at, 5, 6) then learn(e); moved[e.key] = true end
end
function M:SyncLinks(module)
    if not next(self.db.links) then return end
    local done, moved = {}, {}
    M.WhileFollowing(function()
        for _, e in ipairs(self:GetEntries()) do
            -- from the frames that stand alone down, so a chain settles in one pass
            if not self.db.links[e.key] and not done[e.key] then
                done[e.key] = true
                for _, kid in ipairs(M.Followers(e.key)) do sync(kid, module, moved) end
            end
        end
    end)
end

local waiting = {}
function M:WatchLinks()
    ns.Events:Listen("PUI_SETTING_CHANGED", self, function(_, _, module)
        if following or waiting[module] or not next(self.db.links) then return end
        local known = false
        for _, name in pairs(STEADY) do known = known or name == module end
        if not known then return end
        waiting[module] = true
        C_Timer.After(0.1, function() -- after the module laid its frames out
            waiting[module] = nil
            if self:IsEnabled() then ns.Combat:Run("movers.links." .. module, self.SyncLinks, self, module) end
        end)
    end)
end
