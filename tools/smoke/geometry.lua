-- Offline geometry for the smoke harness: records anchors, sizes, scales and parents set on stub frames
-- and resolves them to screen rectangles (UIParent = 0,0 .. w,h), so layout tests can check that the options
-- window keeps its size, stays on screen and that controls do not overlap. Not a WoW layout engine: it
-- handles SetPoint / SetAllPoints / ClearAllPoints with explicit offsets, SetSize, SetScale and parents.
local G = { points = setmetatable({}, { __mode = "k" }), parent = setmetatable({}, { __mode = "k" }),
    scale = setmetatable({}, { __mode = "k" }), root = nil, rootW = 1366, rootH = 768 }

local H = { LEFT = 0, CENTER = 0.5, RIGHT = 1 }
local V = { BOTTOM = 0, CENTER = 0.5, TOP = 1 }
local function split(p)
    p = p or "CENTER"
    local v = p:find("TOP") and 1 or (p:find("BOTTOM") and 0 or 0.5)
    local h = p:find("LEFT") and 0 or (p:find("RIGHT") and 1 or 0.5)
    return h, v
end
G.split = split

-- Does frame a hang (through its anchors) on frame b? The game refuses a SetPoint that would close such a loop
-- ("SetPoint would result in anchor family connection"); the harness raises the same error.
local function hangsOn(a, b, seen)
    if a == nil or type(a) ~= "table" then return false end
    if a == b then return true end
    seen = seen or {}
    if seen[a] then return false end
    seen[a] = true
    for _, pt in ipairs(G.points[a] or {}) do
        local rel = pt.rel
        if rel == nil or type(rel) == "string" then rel = G.parent[a] end
        if hangsOn(rel, b, seen) then return true end
    end
    return false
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
        G.points[self] = list
    end
    frameMethods.ClearAllPoints = function(self) G.points[self] = nil end
    frameMethods.SetAllPoints = function(self, rel)
        local target = rel or G.parent[self]
        if type(target) == "table" and target ~= self and hangsOn(target, self) then
            error("SetAllPoints would result in anchor family connection", 2)
        end
        G.points[self] = { { p = "TOPLEFT", rel = rel, rp = "TOPLEFT", x = 0, y = 0 },
            { p = "BOTTOMRIGHT", rel = rel, rp = "BOTTOMRIGHT", x = 0, y = 0 } }
    end
    frameMethods.SetScale = function(self, s) G.scale[self] = s end
    frameMethods.GetRect = function(self)
        local l, b, w, h = G.Rect(self)
        if not (l and b and w and h) then return nil end
        local s = G.EffectiveScale(self)
        return l / s, b / s, w / s, h / s
    end
    frameMethods.GetScale = function(self) return G.scale[self] or 1 end
    frameMethods.SetParent = function(self, p) G.parent[self] = p end
end

local function eff(f, depth)
    depth = depth or 0
    if not f or depth > 40 then return 1 end
    return (G.scale[f] or 1) * eff(G.parent[f], depth + 1)
end
G.EffectiveScale = eff

-- rect(f) -> left, bottom, width, height in screen units, or nil when it cannot be resolved; and the side it hangs on where only one
-- anchor says where it is (0 left or bottom, 0.5 middle, 1 right or top): a picture without a size is as large as its file
-- Inside G.Measure(fn) nothing moves, so each frame is solved once: without it a chain of frames with two anchors
-- each was solved 2^n times and the layout tests took minutes.
local solved
local rect
function G.Rect(f, depth)
    -- the fill of a status bar (the camera's stand-in, tools/smoke/shot.lua): as much of the bar as its value
    local bar = rawget(f, "__fillOf")
    if bar then
        local l, b, w, h = G.Rect(bar, (depth or 0) + 1)
        local lo, hi, v = rawget(bar, "__min") or 0, rawget(bar, "__max") or 1, rawget(bar, "__sbval") or 0
        if not l or hi <= lo then return nil end
        local fw = w * math.max(0, math.min(1, (v - lo) / (hi - lo)))
        return rawget(bar, "__rev") and l + w - fw or l, b, fw, h
    end
    if not solved or f == nil then return rect(f, depth) end
    local r = solved[f]
    if r == nil then
        r = { rect(f, depth) }
        solved[f] = r
    end
    return r[1], r[2], r[3], r[4], r[5], r[6]
end
function G.Measure(fn)
    if solved then return fn() end
    solved = {}
    local ok, e = pcall(fn)
    solved = nil
    if not ok then error(e, 0) end
end

function rect(f, depth)
    depth = depth or 0
    if f == nil or depth > 40 then return nil end
    if f == G.root then return 0, 0, G.rootW, G.rootH, nil, nil end
    local s = eff(f)
    local w, h = rawget(f, "__w"), rawget(f, "__h")
    local pts = G.points[f]
    if not pts or #pts == 0 then return nil end
    local xs, ys = {}, {}
    for _, pt in ipairs(pts) do
        local rel = pt.rel
        if rel == nil or type(rel) == "string" then rel = G.parent[f] or G.root end
        local l, b, rw, rh = G.Rect(rel, depth + 1)
        if not l then return nil end
        local ph, pv = split(pt.p)
        local rh2, rv2 = split(pt.rp)
        xs[#xs + 1] = { frac = ph, at = l + rw * rh2 + pt.x * s, rank = 1 - pv }
        ys[#ys + 1] = { frac = pv, at = b + rh * rv2 + pt.y * s, rank = ph }
    end
    local function axis(list, size)
        -- two anchors for one edge (LEFT and TOPLEFT): the game takes the first of its nine points, corners at the top and
        -- on the left before the others
        local function first(frac)
            local best
            for _, a in ipairs(list) do if a.frac == frac and (not best or a.rank < best.rank) then best = a end end
            return best
        end
        local lo, hi = first(0), first(1)
        if lo and hi then return lo.at, hi.at - lo.at end
        -- one edge anchor and a centre one (TOPLEFT + RIGHT): the edge places the frame on that axis, as in game, and without a
        -- size of its own it is twice as large as the way between them
        local mid = first(0.5)
        local a = lo or hi or mid
        size = (size or 0) * s
        if size == 0 and mid and a ~= mid then size = 2 * math.abs(mid.at - a.at) end
        return a.at - size * a.frac, size, a.frac
    end
    local l, width, x = axis(xs, w)
    local b, height, y = axis(ys, h)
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
