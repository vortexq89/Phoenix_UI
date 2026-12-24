-- Offline geometry for the smoke harness: records anchors, sizes, scales and parents set on stub frames
-- and resolves them to screen rectangles (UIParent = 0,0 .. w,h), so layout tests can check that the options
-- window keeps its size, stays on screen and that controls do not overlap. Not a WoW layout engine: it
-- handles SetPoint / SetAllPoints / ClearAllPoints with explicit offsets, SetSize, SetScale and parents.
local G = { points = setmetatable({}, { __mode = "k" }), parent = setmetatable({}, { __mode = "k" }),
    scale = setmetatable({}, { __mode = "k" }), root = nil, rootW = 1366, rootH = 768 }

-- G.Keep(): from now on what was solved once stays solved until something moves (G.Touch: whoever changes an anchor, a size, a
-- scale, a parent or the value of a bar says so). Inside G.Measure(fn) nothing moves at all.
local solved, scales, kept, dirty, still
function G.Keep() kept, dirty = true, true end
function G.Touch() dirty = true end
local function fresh()
    if kept and dirty and not still then solved, scales, dirty = {}, {}, false end
end

-- who hangs in whom, asked much more often than it changes
local children, family = nil, 0
function G.Adopt(child, parent)
    G.parent[child] = parent
    family, dirty = family + 1, true
end
function G.Children(parent)
    if not children or children.of ~= family then
        children = { of = family }
        for o, p in pairs(G.parent) do
            children[p] = children[p] or {}
            table.insert(children[p], o)
        end
    end
    return children[parent] or {}
end

-- "TOPLEFT" -> 0, 1: how far across and how far up the point lies
local ACROSS, UP = {}, {}
local function split(p)
    p = p or "CENTER"
    if not UP[p] then
        UP[p] = p:find("TOP") and 1 or (p:find("BOTTOM") and 0 or 0.5)
        ACROSS[p] = p:find("LEFT") and 0 or (p:find("RIGHT") and 1 or 0.5)
    end
    return ACROSS[p], UP[p]
end
G.split = split

-- Does frame a hang (through its anchors) on frame b? The game refuses a SetPoint that would close such a loop
-- ("SetPoint would result in anchor family connection"); the harness raises the same error.
local seen, walk = setmetatable({}, { __mode = "k" }), 0
local function hangs(a, b)
    if a == b then return true end
    if type(a) ~= "table" or seen[a] == walk then return false end
    seen[a] = walk
    local pts = G.points[a]
    for i = 1, pts and #pts or 0 do
        local rel = pts[i].rel
        if rel == nil or type(rel) == "string" then rel = G.parent[a] end
        if rel ~= nil and hangs(rel, b) then return true end
    end
    return false
end
local function hangsOn(a, b)
    if G.trust then return false end -- (somebody who does the same thousands of times: tools/smoke/follow.lua)
    walk = walk + 1
    return a ~= nil and hangs(a, b)
end
G.HangsOn = hangsOn

function G.Install(frameMethods)
    frameMethods.SetPoint = function(self, p, rel, rp, x, y)
        if type(rel) == "number" then rel, rp, x, y = nil, p, rel, rp end
        if type(rp) == "number" then rp, x, y = p, rp, x end -- SetPoint(point, relativeTo, x, y)
        if rp == nil and type(rel) ~= "string" and type(rel) ~= "table" then rp = p end
        local target = rel
        if target == nil or type(target) == "string" then target = G.parent[self] end
        if type(target) == "table" and target ~= self and hangsOn(target, self) then
            error("SetPoint would result in anchor family connection", 2)
        end
        local list = G.points[self] or {}
        for i = #list, 1, -1 do if list[i].p == p then table.remove(list, i) end end
        list[#list + 1] = { p = p, rel = rel, rp = rp or p, x = tonumber(x) or 0, y = tonumber(y) or 0 }
        G.points[self], dirty = list, true
    end
    frameMethods.ClearAllPoints = function(self) G.points[self], dirty = nil, true end
    frameMethods.SetAllPoints = function(self, rel)
        local target = rel or G.parent[self]
        if type(target) == "table" and target ~= self and hangsOn(target, self) then
            error("SetAllPoints would result in anchor family connection", 2)
        end
        G.points[self] = { { p = "TOPLEFT", rel = rel, rp = "TOPLEFT", x = 0, y = 0 },
            { p = "BOTTOMRIGHT", rel = rel, rp = "BOTTOMRIGHT", x = 0, y = 0 } }
        dirty = true
    end
    frameMethods.SetScale = function(self, s) G.scale[self], dirty = s, true end
    frameMethods.GetRect = function(self)
        local l, b, w, h = G.Rect(self)
        if not (l and b and w and h) then return nil end
        local s = G.EffectiveScale(self)
        return l / s, b / s, w / s, h / s
    end
    frameMethods.GetScale = function(self) return G.scale[self] or 1 end
    frameMethods.SetParent = G.Adopt
end

local function eff(f)
    fresh()
    local all, depth = scales and scales[f], 0
    if all then return all end
    local o = f
    all = 1
    while o and depth <= 40 do
        all = all * (G.scale[o] or 1)
        o, depth = G.parent[o], depth + 1
    end
    if scales and f then scales[f] = all end
    return all
end
G.EffectiveScale = eff

-- rect(f) -> left, bottom, width, height in screen units, or nil when it cannot be resolved; and the side it hangs on where only one
-- anchor says where it is (0 left or bottom, 0.5 middle, 1 right or top): a picture without a size is as large as its file
-- Inside G.Measure(fn) nothing moves, so each frame is solved once: without it a chain of frames with two anchors
-- each was solved 2^n times and the layout tests took minutes.
local rect
-- the fill of a status bar: as much of the bar as its value
function G.Fill(bar, depth)
    local l, b, w, h = G.Rect(bar, depth)
    local lo, hi, v = rawget(bar, "__min") or 0, rawget(bar, "__max") or 1, rawget(bar, "__sbval") or 0
    if not l or hi <= lo then return nil end
    local share, back = math.max(0, math.min(1, (v - lo) / (hi - lo))), rawget(bar, "__rev")
    if rawget(bar, "__upright") then return l, back and b + h * (1 - share) or b, w, h * share end
    return back and l + w * (1 - share) or l, b, w * share, h
end
function G.Rect(f, depth)
    local bar = rawget(f, "__fillOf") -- (the camera's stand-in, tools/smoke/shot.lua)
    if bar then return G.Fill(bar, (depth or 0) + 1) end
    fresh()
    if not solved or f == nil then return rect(f, depth) end
    local r = solved[f]
    if r == nil then
        r = { rect(f, depth) }
        solved[f] = r
    end
    return r[1], r[2], r[3], r[4], r[5], r[6]
end
function G.Measure(fn)
    if still then return fn() end
    fresh()
    if not kept then solved, scales = {}, {} end
    still = true
    local ok, e = pcall(fn)
    still = false
    if not kept then solved, scales = nil, nil end
    if not ok then error(e, 0) end
end

-- Where a frame begins on one axis, how large it is and the side it hangs on, from the anchors that say something about it.
local function axis(lo, hi, mid, size)
    if lo and hi then return lo, hi - lo end
    -- one edge anchor and a centre one (TOPLEFT + RIGHT): the edge places the frame on that axis, as in game, and without a
    -- size of its own it is twice as large as the way between them
    local at, frac = lo or hi or mid, lo and 0 or hi and 1 or 0.5
    if size == 0 and mid and at ~= mid then size = 2 * math.abs(mid - at) end
    return at - size * frac, size, frac
end

function rect(f, depth)
    depth = depth or 0
    if f == nil or depth > 40 then return nil end
    if f == G.root then return 0, 0, G.rootW, G.rootH, nil, nil end
    local pts = G.points[f]
    if not pts or #pts == 0 then return nil end
    local s = eff(f)
    -- Two anchors for one edge (LEFT and TOPLEFT): the game takes the first of its nine points, corners at the top and on the left
    -- before the others.
    local x0, x1, xm, y0, y1, ym                  -- where an anchor holds the left, the right, the middle …
    local x0r, x1r, xmr, y0r, y1r, ymr = 9, 9, 9, 9, 9, 9 -- … and how early that point comes
    for i = 1, #pts do
        local pt = pts[i]
        local rel = pt.rel
        if rel == nil or type(rel) == "string" then rel = G.parent[f] or G.root end
        local l, b, rw, rh = G.Rect(rel, depth + 1)
        if not l then return nil end
        local ph, pv = split(pt.p)
        local rh2, rv2 = split(pt.rp)
        local x, y = l + rw * rh2 + pt.x * s, b + rh * rv2 + pt.y * s
        local late = 1 - pv
        if ph == 0 then if late < x0r then x0, x0r = x, late end
        elseif ph == 1 then if late < x1r then x1, x1r = x, late end
        elseif late < xmr then xm, xmr = x, late end
        if pv == 0 then if ph < y0r then y0, y0r = y, ph end
        elseif pv == 1 then if ph < y1r then y1, y1r = y, ph end
        elseif ph < ymr then ym, ymr = y, ph end
    end
    local l, width, x = axis(x0, x1, xm, (rawget(f, "__w") or 0) * s)
    local b, height, y = axis(y0, y1, ym, (rawget(f, "__h") or 0) * s)
    return l, b, width, height, x, y
end

function G.Overlap(a, b, slack)
    slack = slack or 0.5
    local al, ab, aw, ah = G.Rect(a)
    local bl, bb, bw, bh = G.Rect(b)
    if not (al and bl) then return false end
    return al + aw - slack > bl and bl + bw - slack > al and ab + ah - slack > bb and bb + bh - slack > ab
end

return G
