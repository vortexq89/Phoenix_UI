local _, ns = ...
local W, Skin = ns.Widgets, ns.Skin

--[[ ns.PreviewDrag — size and place a module by dragging its live preview.

    Every preview stage gets two grips in its bottom-right corner: "resize" (drag to change the element's width and
    height, or its size / scale when it has no width) and "move" (drag to change its X / Y offset). Parts a preview
    marks with P.Hot also get edge grips of their own: the right edge drives width, the bottom edge height, the
    corner both, and dragging the part's body moves it. Which settings a drag drives is read from the page's own
    range rows (the same rows below the preview), so nothing is mapped by hand per module and a new module gets it
    for free. Every change is written through Config.SetRowValue, the path the sliders take, so it applies live,
    honours multi-select and scope (@), is clamped to the row's min / max and snapped to its step.

    A part may hang on one of nine points of a frame (hot.on, with a "point" setting beside its x and y; a text, with its
    "anchor"): wherever it is dragged, it is measured from the nearest one, so it keeps its place when that frame gets another size.

    No OnUpdate: while a button is held a C_Timer ticker samples the cursor and stops itself on release. ]]
local D = {}
ns.PreviewDrag = D

D.TICK = 0.03
D.LEAF = {
    w = { width = 1, length = 2, barWidth = 3, w = 4 },
    h = { height = 1, barHeight = 2, h = 3 },
    s = { size = 1, iconSize = 2, buttonSize = 3, scale = 9 },
    x = { x = 1, offsetX = 2, xOffset = 3 },
    y = { y = 1, offsetY = 2, yOffset = 3 },
}

-- binSize, worldMapScale, windowScale …: a size / scale row under another name, ranked after the exact names
function D.Suffix(axis, leaf, key)
    if axis == "s" and key == "scale.value" then return 30 end -- General: the UI scale itself
    if axis ~= "s" or leaf:match("^border") or leaf:match("^font") or leaf:match("^shadow") or leaf:match("^text") then return nil end
    if leaf:match("%lSize$") or leaf:match("%lScale$") then return 20 end
end

local function split(key)
    local prefix, leaf = key:match("^(.*%.)([^.]+)$")
    return prefix or "", leaf or key
end

-- A setting next to x and y of the same element, in a row's cog or not.
local function beside(page, m, prefix, leaf) return prefix and (ns.Config.ItemFor(page, m, prefix .. leaf)) or nil end

-- Where a part keeps its place: the prefix of its x and y, or { x = key, y = key }. A text's stand with its font (tags.health ->
-- health.x), buffs and debuffs have a pair of their own, and a quick bar that names an x says whose it is.
function D.PlaceOf(key, quick)
    local auras, kind = key:match("^(.-auras%.)(%a+)s$")
    if auras then return { x = auras .. kind .. "X", y = auras .. kind .. "Y" } end
    for _, k in ipairs(quick or {}) do
        if k:match("%.x$") then return (split(k)) end
    end
    local text, name = key:match("^(.-)tags%.([%w_]+)$")
    return text and text .. name .. "." or (split(key))
end

-- The rows a drag can drive: { w, h, s, x, y } (each a row item or nil), all sharing one element prefix.
-- `prefix` (from a P.Hot part) narrows the search to that element; otherwise the element of the first width /
-- size row on the page wins, so a corner drag never mixes one bar's width with another's height.
function D.Pick(page, m, prefix)
    if not (page and page.items) then return nil end
    if type(prefix) == "table" then
        return { x = ns.Config.ItemFor(page, m, prefix.x), y = ns.Config.ItemFor(page, m, prefix.y) }
    end
    local unit = page.scope and page.scope.unit
    local sets, order = {}, {}
    for _, entry in ipairs(page.items) do
        local it = entry.item
        if it.type == "range" and type(it.key) == "string" and not it.get
            and not (it.hidden and it.hidden(m, unit)) and not (it.disabled and it.disabled(m, unit)) then
            local p, leaf = split(it.key)
            if not prefix or p == prefix then
                for axis, leaves in pairs(D.LEAF) do
                    local rank = leaves[leaf] or D.Suffix(axis, leaf, it.key)
                    if rank then
                        local set = sets[p]
                        if not set then set = { rank = {} }; sets[p] = set; order[#order + 1] = p end
                        if not set[axis] or rank < set.rank[axis] then set[axis], set.rank[axis] = it, rank end
                    end
                end
            end
        end
    end
    for _, p in ipairs(order) do
        local set = sets[p]
        if set.w or set.h or set.s or prefix then
            return { w = set.w, h = set.h, s = set.s, x = set.x, y = set.y, prefix = p }
        end
    end
    -- an element whose settings are in a cog
    local x, y, size = beside(page, m, prefix, "x"), beside(page, m, prefix, "y"), beside(page, m, prefix, "size")
    if not (x or y or size) then return nil end
    return { w = beside(page, m, prefix, "length"), s = size, x = x, y = y, prefix = prefix }
end

local function snap(it, v)
    local step = it.step or 1
    if step > 0 then v = math.floor(v / step + 0.5) * step end
    if it.min then v = math.max(it.min, v) end
    if it.max then v = math.min(it.max, v) end
    if step >= 1 then v = math.floor(v + 0.5) end
    return v
end
D.Snap = snap

-- New values for a drag of (dx, dy) stage units from the start values. mode: "size" | "w" | "h" | "move".
-- Screen Y grows upward, so dragging down (dy < 0) makes the element taller and moves it down.
function D.Step(pick, start, mode, dx, dy)
    local out = {}
    if mode == "move" then
        if pick.x then out.x = snap(pick.x, start.x + dx) end
        if pick.y then out.y = snap(pick.y, start.y + dy) end
        return out
    end
    if (mode == "size" or mode == "w") and pick.w then out.w = snap(pick.w, start.w + dx) end
    if (mode == "size" or mode == "h") and pick.h then out.h = snap(pick.h, start.h - dy) end
    if mode == "size" and pick.s and not pick.w and not pick.h then
        local grow = (dx - dy) / 2
        local _, leaf = split(pick.s.key)
        if leaf == "scale" or leaf == "value" or leaf:match("Scale$") then
            out.s = snap(pick.s, start.s * (1 + grow / 200))
        else
            out.s = snap(pick.s, start.s + grow)
        end
    end
    return out
end

-- Where a part of w x h that stands at left, bottom in a frame of W x H hangs: the nearest of the frame's nine points, and
-- how far it is from there.
function D.Nearest(W_, H, w, h, left, bottom)
    local cx, cy = left + w / 2, bottom + h / 2
    local col = cx < W_ / 3 and "LEFT" or cx > W_ * 2 / 3 and "RIGHT" or ""
    local line = cy < H / 3 and "BOTTOM" or cy > H * 2 / 3 and "TOP" or ""
    local x = col == "LEFT" and left or col == "RIGHT" and left + w - W_ or cx - W_ / 2
    local y = line == "BOTTOM" and bottom or line == "TOP" and bottom + h - H or cy - H / 2
    return line .. col ~= "" and line .. col or "CENTER", x, y
end

-- The same for a part being dragged: hot.on is the frame, hot.first the part its x and y belong to (one of several in a
-- line), hot.inset how far from the edge 0, 0 is.
-- Which way a line of icons there grows: into the frame, or away from it when it stands beside it.
local WAYS = { LEFT = { "LEFT", "RIGHT" }, RIGHT = { "LEFT", "RIGHT" }, UP = { "BOTTOM", "TOP" }, DOWN = { "BOTTOM", "TOP" } }
local TOWARDS = { LEFT = "LEFT", RIGHT = "RIGHT", BOTTOM = "DOWN", TOP = "UP" }
function D.Way(way, at, x, y)
    local low, high = unpack(WAYS[way])
    local off = low == "LEFT" and x or y
    if at:find(low) then return TOWARDS[off < 0 and low or high] end
    if at:find(high) then return TOWARDS[off > 0 and high or low] end
    return way
end

-- A text's box may be wider than its words: { left, bottom, width, height } of what is seen of a part.
local function seen(part)
    local left, bottom, w, h = part:GetLeft(), part:GetBottom(), part:GetWidth(), part:GetHeight()
    if left and part.GetStringWidth then
        local words, side = math.min(w, part:GetStringWidth()), part:GetJustifyH()
        left, w = left + (side == "RIGHT" and w - words or side == "CENTER" and (w - words) / 2 or 0), words
    end
    return left, bottom, w, h
end

local TEXT_INSET = 4 -- (Skin:Place)
local function hanging(page, m, hot, prefix)
    if not hot or type(prefix) ~= "string" then return nil end
    local isText = hot.part.GetStringWidth ~= nil
    local on = hot.on or isText and select(2, hot.part:GetPoint(1))
    local point = on and beside(page, m, prefix, isText and "anchor" or "point")
    if not point then return nil end
    local left, bottom, w, h = seen(hot.first or hot.part)
    if not (left and bottom and on:GetLeft()) then return nil end
    left, bottom = left - on:GetLeft(), bottom - on:GetBottom()
    local inset = isText and TEXT_INSET or hot.inset or 0
    local rise = isText and 0 or inset
    local function where(dx, dy) -- the point, how far from it, and on which side of it
        local at, x, y = D.Nearest(on:GetWidth(), on:GetHeight(), w, h, left + dx, bottom + dy)
        x = x + (at:find("LEFT") and -inset or at:find("RIGHT") and inset or 0)
        y = y + (at:find("TOP") and rise or at:find("BOTTOM") and -rise or 0)
        return at, x, y, at .. (x < 0 and "<" or ">") .. (y < 0 and "v" or "^")
    end
    local get, set, grow = ns.Config.GetRowValue, ns.Config.SetRowValue, beside(page, m, prefix, "grow")
    local _, _, _, was = where(0, 0)
    return function(pick, dx, dy)
        local at, x, y, side = where(dx, dy)
        if get(page, m, point) ~= at then set(page, m, point, at) end
        if grow and side ~= was then
            local way = D.Way(get(page, m, grow), at, x, y)
            if way ~= get(page, m, grow) then set(page, m, grow, way) end
        end
        was = side
        return { x = snap(pick.x, x), y = snap(pick.y, y) }
    end
end

local function cursor(frame)
    local x, y = GetCursorPosition()
    local s = frame:GetEffectiveScale()
    if not s or s <= 0 then s = 1 end
    return (x or 0) / s, (y or 0) / s
end

local active
function D:Stop()
    if not active then return end
    if active.ticker then active.ticker:Cancel() end
    local a = active
    active = nil
    if a.done then a.done() end
end

-- Begins a drag on `frame` (the grip) for `page`; `prefix` narrows it to one element, `hot` is the part it belongs to.
-- Returns the drag or nil.
function D:Begin(page, m, frame, mode, prefix, hot)
    self:Stop()
    local pick = self.Pick(page, m, prefix)
    if not pick then return nil end
    if mode == "move" and not (pick.x or pick.y) then return nil end
    if mode ~= "move" and not (pick.w or pick.h or pick.s) then return nil end
    local get, set = ns.Config.GetRowValue, ns.Config.SetRowValue
    local start = {}
    for _, axis in ipairs({ "w", "h", "s", "x", "y" }) do
        if pick[axis] then start[axis] = tonumber(get(page, m, pick[axis])) or pick[axis].min or 0 end
    end
    local cx, cy = cursor(frame)
    local last = {}
    local drag = { page = page, m = m, pick = pick, mode = mode, start = start }
    -- a sample drawn larger or smaller than life: the part keeps up with the pointer
    local part = hot and hot.part
    local zoom = part and part.GetEffectiveScale and part:GetEffectiveScale() / frame:GetEffectiveScale() or 1
    if not (zoom > 0.05 and zoom < 20) then zoom = 1 end
    local hang = mode == "move" and pick.x and pick.y and hanging(page, m, hot, prefix)
    function drag.Move(nx, ny)
        local dx, dy = (nx - cx) / zoom, (ny - cy) / zoom
        local vals = hang and hang(pick, dx, dy) or D.Step(pick, start, mode, dx, dy)
        for axis, v in pairs(vals) do
            if v ~= (last[axis] or start[axis]) then
                last[axis] = v
                set(page, m, pick[axis], v)
            end
        end
        drag.moved = drag.moved or next(vals) ~= nil and (nx ~= cx or ny ~= cy)
        return vals
    end
    drag.ticker = C_Timer.NewTicker(self.TICK, function()
        if not IsMouseButtonDown("LeftButton") then D:Stop(); return end
        drag.Move(cursor(frame))
    end)
    active = drag
    return drag
end
function D:Active() return active end

---------------------------------------------------------------- grips
local function grip(parent, icon, title, desc, size)
    local b = CreateFrame("Button", nil, parent)
    b.puiGrip = true -- not sample content: the stage's fit-to-content measure skips it
    b:SetSize(size or 18, size or 18)
    b:EnableMouse(true)
    b.icon = b:CreateTexture(nil, "OVERLAY")
    b.icon:SetPoint("CENTER")
    b.icon:SetSize(12, 12)
    ns.Icons:Apply(b.icon, icon, 12)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    Skin:Register(b, function(self)
        W.Color(self.bg, "bg.raised", 0)
        W.Color(self.icon, "text.secondary", 1)
    end)
    b.tipTitle, b.tipDesc = title, desc
    b:SetScript("OnEnter", function(self)
        W.Color(self.icon, "accent.text", 1)
        W.ShowTooltip(self, self.tipTitle, self.tipDesc)
    end)
    b:SetScript("OnLeave", function(self) W.Color(self.icon, "text.secondary", 1); W.HideTooltip() end)
    return b
end

local function wire(b, page, m, mode, prefix)
    b:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        self.drag = D:Begin(page, m, self, mode, prefix and prefix(self), self.hot)
    end)
    b:SetScript("OnMouseUp", function(self)
        if self.drag and active == self.drag then D:Stop() end
        self.drag = nil
    end)
end

-- The two stage grips; shown only while the page has rows they can drive.
function D:Attach(stage, page, m)
    if stage.puiGrips then return stage.puiGrips end
    local size = grip(stage, "resize", ns.L.PREVIEW_DRAG_SIZE, ns.L.PREVIEW_DRAG_SIZE_DESC)
    size:SetPoint("BOTTOMRIGHT", -4, 4)
    size:SetFrameLevel(stage:GetFrameLevel() + 40)
    local move = grip(stage, "movers", ns.L.PREVIEW_DRAG_MOVE, ns.L.PREVIEW_DRAG_MOVE_DESC)
    move:SetPoint("RIGHT", size, "LEFT", -4, 0)
    move:SetFrameLevel(stage:GetFrameLevel() + 40)
    wire(size, page, m, "size")
    wire(move, page, m, "move")
    stage.puiGrips = { size = size, move = move }
    -- a grip with nothing to drive (no size settings on this tab, or their feature is off) is not there
    local function state(b, live)
        b.live = live
        b:SetShown(live)
    end
    function stage.puiGrips:Sync()
        local pick = D.Pick(page, m)
        state(self.size, pick and (pick.w or pick.h or pick.s) and true or false)
        state(self.move, pick and (pick.x or pick.y) and true or false)
    end
    stage.puiGrips:Sync() -- (and with every drawing of the sample: Previews.lua)
    return stage.puiGrips
end

-- A size-like setting name, ranked: a size (font or icon) first, then a scale, then height, then width.
local function sizeRank(k)
    local leaf = (k:match("([^.]+)$")) or k
    if leaf == "size" then return 1 end
    if leaf:match("%lSize$") then return 2 end
    if leaf == "scale" or leaf:match("%lScale$") then return 3 end
    if leaf == "height" or leaf == "barHeight" then return 4 end
    if leaf == "width" or leaf == "barWidth" then return 5 end
end

-- The settings the wheel sizes for a part's key, in order: a text's font size (tags.health -> health.size), the
-- debuffs' or the auras' icon size; the part's own key when it is a size; then the size-like rows of the part's
-- quick bar (the cast bar icon's icon size, the name's font size); last a size or scale beside the key.
function D.WheelKey(key, quick)
    if type(key) ~= "string" then return nil end
    local base, textName = key:match("^(.-)tags%.([%w_]+)$")
    if textName then return { base .. textName .. ".size" } end
    local aBase, kind = key:match("^(.-auras%.)([%w_]+)$")
    if aBase then
        if kind == "debuffs" then return { aBase .. "debuffSize", aBase .. "size" } end
        return { aBase .. "size" }
    end
    local out = {}
    local own = sizeRank(key)
    if own and own <= 3 then out[1] = key end
    local ranked = {}
    for i, k in ipairs(type(quick) == "table" and quick or {}) do
        local r = type(k) == "string" and sizeRank(k)
        if r then ranked[#ranked + 1] = { k = k, r = r, i = i } end
    end
    table.sort(ranked, function(a, b) if a.r ~= b.r then return a.r < b.r end return a.i < b.i end)
    for _, e in ipairs(ranked) do out[#out + 1] = e.k end
    local prefix = key:match("^(.*%.)[^.]+$") or ""
    out[#out + 1] = prefix .. "size"; out[#out + 1] = prefix .. "scale"
    if own and own > 3 then out[#out + 1] = key end
    return out
end

function D.WheelSize(page, m, key, delta, quick)
    local want = D.WheelKey(key, quick)
    if not (want and page and page.items) then return false end
    for _, k in ipairs(want) do
        for _, entry in ipairs(page.items) do
            local it = entry.item
            if it.key == k and it.type == "range" and not ns.Config.Page.Hides(page, entry)
                and not (it.disabled and it.disabled(m, page.scope and page.scope.unit)) then
                local row = page:RowOf(entry)
                local c = row.control
                local step = it.step or 1
                local v = (tonumber(c.value) or it.min or 0) + delta * step
                v = math.max(it.min or v, math.min(it.max or v, v))
                -- a debuff size of 0 means "as big as buffs": the wheel starts it from the buff size
                if k:find("debuffSize", 1, true) and (tonumber(c.value) or 0) == 0 then return false end
                c:SetValue(v)
                if c.onChange then c.onChange(c, v) end
                row:Flash()
                return true
            end
        end
        local it = ns.Config.ItemFor(page, m, k) -- (in a cog: no slider to move)
        if it and it.type == "range" then
            local v = tonumber(ns.Config.GetRowValue(page, m, it)) or it.min or 0
            ns.Config.SetRowValue(page, m, it, snap(it, v + delta * (it.step or 1)))
            return true
        end
    end
    return false
end

-- Edge grips and a draggable body on one P.Hot part (hot.key like "bars.@.width" names the element).
function D:AttachHot(hot, page, m)
    if hot.puiEdges then return end
    local function prefix(b) return split((b.hot or hot).key or "") end
    local function edge(mode, a1, a2, w, h)
        local e = CreateFrame("Button", nil, hot)
        e:SetFrameLevel(hot:GetFrameLevel() + 2)
        e:SetPoint(a1); e:SetPoint(a2)
        if w then e:SetWidth(w) end
        if h then e:SetHeight(h) end
        e.hot = hot
        wire(e, page, m, mode, prefix)
        return e
    end
    hot.puiEdges = {
        w = edge("w", "TOPRIGHT", "BOTTOMRIGHT", 6, nil),
        h = edge("h", "BOTTOMLEFT", "BOTTOMRIGHT", nil, 6),
    }
    local c = edge("size", "BOTTOMRIGHT", "BOTTOMRIGHT", 10, 10)
    hot.puiEdges.corner = c
    c:SetFrameLevel(hot:GetFrameLevel() + 3)
    -- the mouse wheel over a part sizes it (a text's font size, the auras' icon size, a frame's scale)
    hot:EnableMouseWheel(true)
    hot:SetScript("OnMouseWheel", function(self, delta) D.WheelSize(page, m, self.key, delta, self.quick) end)
    -- the body: a press that turns into a drag moves the part; a press that does not stays a click
    hot:RegisterForDrag("LeftButton")
    hot:SetScript("OnDragStart", function(self) self.drag = D:Begin(page, m, self, "move", D.PlaceOf(self.key or "", self.quick), self) end)
    hot:SetScript("OnDragStop", function(self)
        if self.drag and active == self.drag then D:Stop() end
        self.suppress = self.drag and self.drag.moved
        self.drag = nil
    end)
end

