local _, ns = ...

--[[ ns.Skin — the only place that turns theme tokens into regions.
    State for every skinned object lives in weak side tables (never as fields on Blizzard frames),
    originals are recorded so Restore() can undo a skin when a module is disabled. ]]
local Sk = {}
ns.Skin = Sk
local Theme, Media = ns.Theme, ns.Media
local WHITE = Media.textures.WHITE

local state = setmetatable({}, { __mode = "k" })      -- obj -> our regions
local originals = setmetatable({}, { __mode = "k" })  -- obj -> recorded Blizzard values
local registry = setmetatable({}, { __mode = "k" })   -- obj -> reapply fn (theme changes)

-- What an object of Blizzard's was before we touched it: every part (alpha, colour, font, crop …) is noted once, by the first
-- who changes it, and Restore gives them all back.
local function record(obj)
    local own = originals[obj]
    if not own then own = {}; originals[obj] = own end
    return own
end

local function st(obj)
    local s = state[obj]
    if not s then s = {}; state[obj] = s end
    return s
end

-- n pixels of the screen in region's own units. (PixelUtil.ConvertPixelsToUIForRegion sounds like it and is not: it answers
-- with the whole number of pixels nearest to n UI units, which is two on a frame at scale 1 of a 1440p screen, and none at
-- all on a small one: the first evening with round corners had lines twice as thick and an error.)
local function px(region, n)
    local scale, factor = region:GetEffectiveScale(), PixelUtil.GetPixelToUIUnitFactor()
    if ns.Secret.IsSecret(scale) or type(scale) ~= "number" or scale <= 0.01 then scale = UIParent:GetEffectiveScale() end
    if type(factor) ~= "number" or factor <= 0 or factor > 10 then factor = 1 end -- (no screen size yet, or minimised)
    if type(scale) ~= "number" or scale <= 0.01 then scale = 1 end
    return (n or 1) * factor / scale
end
Sk.Pixels = px

-- Re-run fn(obj) now and whenever the theme or UI scale changes.
function Sk:Register(obj, fn)
    registry[obj] = fn
    fn(obj)
end

local refit -- borders, rounded pieces and halos (below)
local HALOS = { "shadow", "glow" }
local function reapplyAll()
    refit()
    for obj, fn in pairs(registry) do ns.SafeCall(fn, obj) end
end
-- What is painted on root and visible now (hidden: or not), as { object, painter } pairs. tree(object) says whether an object is
-- inside root; the answers for the frames on the way up are kept, so thousands of objects cost one short walk each.
function Sk.Tree(root, hidden)
    local known = { [root] = true }
    local function inside(f, depth)
        if f == nil or depth > 40 then return false end
        local v = known[f]
        if v == nil then
            v = f.GetParent ~= nil and not (f.IsForbidden and f:IsForbidden()) and inside(f:GetParent(), depth + 1)
            known[f] = v
        end
        return v
    end
    return function(obj)
        if not inside(obj, 0) then return false end
        if hidden then return true end
        local seen = obj:IsVisible()
        return not ns.Secret.IsSecret(seen) and seen or false
    end
end
function Sk:Within(root, hidden)
    local tree, out = Sk.Tree(root, hidden), {}
    for obj, fn in pairs(registry) do
        if tree(obj) then out[#out + 1] = { obj, fn } end
    end
    return out
end
-- Re-measure every skinned object on the next frame (after a frame's own SetScale: borders are converted from
-- screen pixels at that frame's effective scale, so a stale one is 0 or 2 pixels thick). root: only what is in that frame.
-- Several calls in one frame run once.
local waiting -- { [root] = true }, all = true: everything
local function runReapply()
    local roots = waiting
    waiting = nil
    if roots.all then reapplyAll(); return end
    refit()
    for root in pairs(roots) do
        for _, painted in ipairs(Sk:Within(root, true)) do ns.SafeCall(painted[2], painted[1]) end
    end
end
function Sk:Reapply(root)
    if not waiting then
        waiting = {}
        C_Timer.After(0, runReapply)
    end
    waiting[root or "all"] = true
end
ns.Events:Listen("PUI_THEME_CHANGED", Sk, reapplyAll)
ns.Events:On("UI_SCALE_CHANGED", Sk, reapplyAll)
ns.Events:On("DISPLAY_SIZE_CHANGED", Sk, reapplyAll)

---------------------------------------------------------------- borders
local SIDES = { "top", "bottom", "left", "right" }

---------------------------------------------------------------- shapes, one texel to one pixel
--[[ The game samples a texture once per screen pixel and has no mipmaps for addon art, so a corner squeezed out of a
    large picture lost most of its pixels and came out as a staircase. Media/Textures/Shapes holds every corner, corner
    stroke and disc at its exact size in screen pixels (tools/media/gen_shapes.py), and everything round here is measured
    in whole pixels, so each one is drawn as it was painted. A new UI or window scale measures them again (refit).

    A rounded fill is five kinds of piece: the caller's own texture as the full-height middle, a strip down each side
    and four quarter discs; a rounded border is four 1 px lines and four quarter rings. Callers keep using the fill as
    before: colour, alpha, visibility and gradient calls on it reach the other pieces. ]]
local Shapes = ns.ShapeData
local CORNERS = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
local IS_RIGHT, IS_BOTTOM = { TOPRIGHT = true, BOTTOMRIGHT = true }, { BOTTOMLEFT = true, BOTTOMRIGHT = true }
local MAX_R, MAX_DISC = #Shapes.fill, 48

-- n UI units as whole screen pixels at region's scale (at least one), and the size of one such pixel
local function whole(region, n)
    local one = px(region)
    return math.max(1, math.floor(n / one + 0.5)), one
end

-- Shows one picture of the sheet; corner (optional) turns the top-left art to that corner.
local function setShape(tex, kind, n, corner)
    local at = Shapes[kind][n]
    local l, r = at[1] / Shapes.width, (at[1] + n) / Shapes.width
    local top, bottom = at[2] / Shapes.height, (at[2] + n) / Shapes.height
    if IS_RIGHT[corner] then l, r = r, l end
    if IS_BOTTOM[corner] then top, bottom = bottom, top end
    tex:SetTexture(Media.textures.SHAPES)
    tex:SetTexCoord(l, r, top, bottom)
end

local measured = setmetatable({}, { __mode = "k" }) -- frames with a border or rounded pieces, measured again on a new scale
local discs = setmetatable({}, { __mode = "k" })   -- disc texture -> its size in UI units

-- A round texture: size in UI units, drawn at the nearest whole number of pixels.
local function fitDisc(tex)
    local n, one = whole(tex:GetParent() or UIParent, discs[tex])
    n = math.max(2, math.min(MAX_DISC, n))
    setShape(tex, "disc", n)
    tex:SetSize(n * one, n * one)
end
function Sk:Disc(tex, size)
    discs[tex] = size
    fitDisc(tex)
    return tex
end

-- A line exactly as thick as a border: one screen pixel. (One UI unit covers one pixel or two, by where the line falls.)
local hairs = setmetatable({}, { __mode = "k" }) -- line -> the method that sets its thickness
local function fitHair(tex) tex[hairs[tex]](tex, px(tex:GetParent() or UIParent)) end
function Sk:Hairline(tex, upright)
    hairs[tex] = upright and "SetWidth" or "SetHeight"
    fitHair(tex)
    return tex
end

-- The radius that makes both ends of a frame half circles, whatever its height.
Sk.PILL = math.huge

-- Gives a frame a width and height (either may be nil) of whole screen pixels, the height an even number of them: a
-- pill whose height is not one cannot hold two equal round ends, nor a knob in its exact middle.
function Sk:PixelSize(frame, w, h)
    local s = st(frame)
    s.pixelSize = { w = w, h = h }
    measured[frame] = true
    if w then local n, one = whole(frame, w); frame:SetWidth(n * one) end
    if h then local n, one = whole(frame, h / 2); frame:SetHeight(2 * n * one) end
end
-- n UI units as whole screen pixels at region's scale, in UI units again
function Sk.Snap(region, n) local px_, one = whole(region, n); return px_ * one end

-- A radius in whole pixels, never more than the art holds or half the frame's height.
local function known(v) return not ns.Secret.IsSecret(v) and type(v) == "number" and v > 1 end
local function radiusOf(frame, radius)
    local w, h = frame:GetWidth(), frame:GetHeight()
    if radius == Sk.PILL then
        local half, one = whole(frame, math.max(1, (known(h) and h or 2) / 2))
        return math.min(half, MAX_R), one
    end
    local n, one = whole(frame, radius)
    n = math.min(n, MAX_R)
    -- a side the game keeps to itself (aura buttons in restricted combat) or not known yet does not count
    if known(h) then n = math.min(n, math.floor(h / one / 2 + 0.01)) end
    if known(w) then n = math.min(n, math.floor(w / one / 2 + 0.01)) end
    return math.max(1, n), one
end

Sk.Radius = radiusOf -- (frame, radius) -> whole pixels, the size of one pixel

-- Rounds the borders (and Panel fills) made for frame from now on; 0 or nil goes back to square corners.
function Sk:SetRound(frame, radius)
    st(frame).round = (radius and radius > 0) and radius or nil
end
function Sk:GetRound(frame) local s = state[frame]; return s and s.round or 0 end

local function mixColor(a, b, p)
    return CreateColor(a.r + (b.r - a.r) * p, a.g + (b.g - a.g) * p, a.b + (b.b - a.b) * p,
        (a.a or 1) + ((b.a or 1) - (a.a or 1)) * p)
end

-- The gradient of a rounded fill over all its pieces, each with its own share of it.
local function paintGradient(rf)
    local orientation, minC, maxC = rf.grad[1], rf.grad[2], rf.grad[3]
    if orientation == "HORIZONTAL" then
        for _, c in ipairs(CORNERS) do
            local col = IS_RIGHT[c] and maxC or minC
            rf[c]:SetVertexColor(col.r, col.g, col.b, col.a)
        end
        rf.left:SetVertexColor(minC.r, minC.g, minC.b, minC.a)
        rf.right:SetVertexColor(maxC.r, maxC.g, maxC.b, maxC.a)
        return
    end
    local h = rf.frame:GetHeight() - 2 * rf.iy
    local p = h > 0 and math.min(0.5, rf.size / h) or 0.3
    local low, high = mixColor(minC, maxC, p), mixColor(minC, maxC, 1 - p)
    rf.left:SetGradient(orientation, low, high); rf.right:SetGradient(orientation, low, high)
    for _, c in ipairs(CORNERS) do
        if IS_BOTTOM[c] then rf[c]:SetGradient(orientation, minC, low) else rf[c]:SetGradient(orientation, high, maxC) end
    end
end

local function fitFill(rf)
    local frame, tex = rf.frame, rf.tex
    local n, one = radiusOf(frame, rf.radius)
    local R = n * one
    local ix, iy = rf.ix > 0 and whole(frame, rf.ix) * one or 0, rf.iy > 0 and whole(frame, rf.iy) * one or 0
    rf.size = R
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", frame, "TOPLEFT", R + ix, -iy)
    tex:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -R - ix, iy)
    rf.left:ClearAllPoints()
    rf.left:SetPoint("TOPLEFT", frame, "TOPLEFT", ix, -R - iy)
    rf.left:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", R + ix, R + iy)
    rf.right:ClearAllPoints()
    rf.right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -ix, -R - iy)
    rf.right:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", -R - ix, R + iy)
    for _, c in ipairs(CORNERS) do
        setShape(rf[c], "fill", n, c)
        rf[c]:ClearAllPoints()
        rf[c]:SetPoint(c, frame, c, IS_RIGHT[c] and -ix or ix, IS_BOTTOM[c] and iy or -iy)
        rf[c]:SetSize(R, R)
    end
    if rf.grad then paintGradient(rf) end
end

local FORWARD = { "SetAlpha", "Show", "Hide", "SetShown" }
local function roundPieces(frame, tex)
    local layer, sub = tex:GetDrawLayer()
    local rf = { frame = frame, tex = tex, parts = {} }
    for _, key in ipairs({ "left", "right", "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        rf[key] = frame:CreateTexture(nil, layer, nil, sub)
        rf.parts[#rf.parts + 1] = rf[key]
    end
    rf.left:SetTexture(WHITE); rf.right:SetTexture(WHITE)
    -- the fill keeps its API: colour, alpha and visibility follow on the other pieces
    for _, name in ipairs(FORWARD) do
        local orig = tex[name]
        if orig then
            tex[name] = function(self, ...)
                orig(self, ...)
                if rf.active then for _, p in ipairs(rf.parts) do p[name](p, ...) end end
                if rf.pill then rf.left:Hide(); rf.right:Hide() end
            end
        end
    end
    local setVertex, setGradient, setColor = tex.SetVertexColor, tex.SetGradient, tex.SetColorTexture
    tex.SetVertexColor = function(self, ...)
        setVertex(self, ...)
        rf.grad = nil
        if rf.active then for _, p in ipairs(rf.parts) do p:SetVertexColor(...) end end
    end
    if setGradient then
        tex.SetGradient = function(self, orientation, minC, maxC)
            setGradient(self, orientation, minC, maxC)
            rf.grad = { orientation, minC, maxC }
            if rf.active then paintGradient(rf) end
        end
    end
    if setColor then
        tex.SetColorTexture = function(self, r, g, b, a)
            setColor(self, r, g, b, a)
            rf.grad = nil
            if rf.active then for _, p in ipairs(rf.parts) do p:SetVertexColor(r, g, b, a or 1) end end
        end
    end
    -- a piece's share of a gradient depends on the frame's height
    if frame.HookScript then
        frame:HookScript("OnSizeChanged", function() if rf.active and rf.grad then paintGradient(rf) end end)
    end
    return rf
end

-- ix / iy (optional): the rounded fill sits that far inside the frame's left/right and top/bottom edges
function Sk:RoundFill(frame, tex, radius, ix, iy)
    local s = st(frame)
    -- one set of pieces per texture, so a frame can hold several rounded layers (a fill and its shade)
    s.roundFills = s.roundFills or {}
    local rf = s.roundFills[tex]
    if not rf then
        rf = roundPieces(frame, tex)
        s.roundFills[tex] = rf
    end
    measured[frame] = true
    rf.radius, rf.ix, rf.iy, rf.active = radius or s.round or 6, ix or 0, iy or 0, true
    if not rf.grad then
        local r, g, b, a = tex:GetVertexColor()
        for _, p in ipairs(rf.parts) do p:SetVertexColor(r or 1, g or 1, b or 1, a or 1) end
    end
    fitFill(rf)
    for _, p in ipairs(rf.parts) do p:SetShown(tex:IsShown()) end
    rf.pill = rf.radius == Sk.PILL -- the corners meet: there is no side between them
    if rf.pill then rf.left:Hide(); rf.right:Hide() end
    return tex
end

local function fitBorder(frame, s)
    local b = s.border
    local thick = px(frame, b.size)
    local R = 0 -- rounded (Sk:SetRound): the straight lines stop where the corner arcs begin
    if s.round then
        local n, one = radiusOf(frame, s.round)
        R = n * one
        b.arcs = b.arcs or {}
        for _, c in ipairs(CORNERS) do
            local t = b.arcs[c]
            if not t then
                t = frame:CreateTexture(nil, b.layer, nil, 7)
                b.arcs[c] = t
            end
            setShape(t, "ring" .. math.max(1, math.min(3, math.floor(b.size + 0.5))), n, c)
            t:ClearAllPoints(); t:SetPoint(c); t:SetSize(R, R)
        end
    end
    b.top:ClearAllPoints(); b.top:SetPoint("TOPLEFT", R, 0); b.top:SetPoint("TOPRIGHT", -R, 0); b.top:SetHeight(thick)
    b.bottom:ClearAllPoints(); b.bottom:SetPoint("BOTTOMLEFT", R, 0); b.bottom:SetPoint("BOTTOMRIGHT", -R, 0); b.bottom:SetHeight(thick)
    b.left:ClearAllPoints(); b.left:SetPoint("TOPLEFT", 0, -R); b.left:SetPoint("BOTTOMLEFT", 0, R); b.left:SetWidth(thick)
    b.right:ClearAllPoints(); b.right:SetPoint("TOPRIGHT", 0, -R); b.right:SetPoint("BOTTOMRIGHT", 0, R); b.right:SetWidth(thick)
end

function Sk:Border(frame, token, size, layer)
    local s = st(frame)
    local b = s.border
    if not b then
        b = { layer = layer or "BORDER" }
        for _, side in ipairs(SIDES) do
            local t = frame:CreateTexture(nil, b.layer, nil, 7)
            t:SetTexture(WHITE)
            b[side] = t
        end
        s.border = b
    end
    b.size = size or 1
    measured[frame] = true
    fitBorder(frame, s)
    self:SetBorderColor(frame, token or "border.subtle")
    for _, side in ipairs(SIDES) do b[side]:Show() end
    if b.arcs then for _, t in pairs(b.arcs) do t:SetShown(s.round ~= nil) end end
    return b
end

local fitHalo -- (below)
local closed -- a frame could not be measured just now
-- Whether addons may touch that frame: the aura buttons the game fills itself are closed to them while auras are secret.
function Sk.Reachable(frame)
    local open = not frame.CanBeAccessedInContext or frame:CanBeAccessedInContext()
    closed = closed or not open
    return open
end

-- Everything again in whole pixels, after a scale change; a frame whose pixel did not change is left alone.
refit = function()
    closed = nil
    for frame in pairs(measured) do
        local s, one = state[frame], Sk.Reachable(frame) and px(frame)
        if s and one and s.pixel ~= one then
            s.pixel = one
            if s.pixelSize then Sk:PixelSize(frame, s.pixelSize.w, s.pixelSize.h) end
            for _, rf in pairs(s.roundFills or {}) do if rf.active then fitFill(rf) end end
            if s.border then fitBorder(frame, s) end
            for _, slot in ipairs(HALOS) do if s[slot] then fitHalo(frame, s[slot]) end end
        end
    end
    for tex in pairs(discs) do fitDisc(tex) end
    for tex in pairs(hairs) do fitHair(tex) end
    if Sk.RefitCorners then Sk.RefitCorners() end
end
ns.Events:Listen("PUI_COMBAT_END", Sk, function() if closed then refit() end end)

-- hides a border made by Sk:Border, arcs included
local function hideBorder(b)
    for _, side in ipairs(SIDES) do b[side]:Hide() end
    if b.arcs then for _, t in pairs(b.arcs) do t:Hide() end end
end

-- Every texture of a frame's border, for code that colours or shows them itself (the game's aura buttons).
function Sk:BorderPieces(frame)
    local s = state[frame]
    local b, out = s and s.border, {}
    if not b then return out end
    for _, side in ipairs(SIDES) do out[#out + 1] = b[side] end
    if s.round and b.arcs then for _, c in ipairs(CORNERS) do out[#out + 1] = b.arcs[c] end end
    return out
end

function Sk:SetBorderColor(frame, token, ...)
    local b = state[frame] and state[frame].border
    if not b then return end
    local r, g, bl, a
    if type(token) == "number" then r, g, bl, a = token, ... else r, g, bl, a = Theme:Color(token) end
    for _, side in ipairs(SIDES) do b[side]:SetVertexColor(r, g, bl, a or 1) end
    if b.arcs then for _, t in pairs(b.arcs) do t:SetVertexColor(r, g, bl, a or 1) end end
end

---------------------------------------------------------------- panels
local function shapePanel(frame, s, style, opts)
    if opts.round ~= nil then
        Sk:SetRound(frame, opts.round)
    elseif opts.border ~= false and (s.ownRound or not s.round) then
        -- a box nobody shaped: a window takes the theme's corner, a card or a cell inside one a finer one
        s.ownRound = true
        Sk:SetRound(frame, math.min(Sk:CornerOf(), style == "base" and math.huge or 4))
    end
end

-- style: "base" | "raised" | "sunken" | "hover" | "overlay"; opts: { border, shadow, sheen, inset, art, alpha, sub }
--   Every box, dialog and group is a flat theme fill with a 1 px code border in its border token:
--   the colour follows the theme live and the corners meet at any size. opts.art (the old picture frames)
--   is accepted and ignored. alpha = a panel.alpha.* token name ("card", "rail" …) for the fill, fillA = a number.
--   sub: the sublevel of the fill in the background layer (-8, the lowest), for a panel on the same frame level as what it lies on.
function Sk:Panel(frame, style, opts)
    opts = opts or {}
    local s = st(frame)
    if not s.bg then
        s.bg = frame:CreateTexture(nil, "BACKGROUND", nil, opts.sub or -8)
        s.bg:SetTexture(WHITE)
    end
    local inset = opts.inset or 0
    s.bg:ClearAllPoints()
    s.bg:SetPoint("TOPLEFT", inset, -inset)
    s.bg:SetPoint("BOTTOMRIGHT", -inset, inset)
    s.bg:SetTexture(WHITE)
    s.bg:SetTexCoord(0, 1, 0, 1)
    if s.bg.ClearTextureSlice then s.bg:ClearTextureSlice() end
    local r, g, b, a = Theme:Color("bg." .. (style or "base"))
    local pa = ns.Art and ns.Art.PanelAlpha(opts.alpha)
    shapePanel(frame, s, style, opts)
    s.bg:SetVertexColor(r, g, b, opts.fillA or pa or a or 1)
    s.bg:Show()
    if s.round then self:RoundFill(frame, s.bg, s.round)
    elseif s.roundFills and s.roundFills[s.bg] then
        local bgf = s.roundFills[s.bg]
        bgf.active = false -- square again: the extra pieces go
        for _, p in ipairs(bgf.parts) do p:Hide() end
    end
    if opts.border ~= false then
        self:Border(frame, opts.border or "border.subtle")
    elseif s.border then
        hideBorder(s.border)
    end
    if opts.sheen and not s.round then -- (a straight band of light would cut across round corners)
        if not s.sheen then
            s.sheen = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
            s.sheen:SetTexture(Media.textures.FADE_V)
        end
        s.sheen:ClearAllPoints()
        s.sheen:SetPoint("TOPLEFT", px(frame), -px(frame))
        s.sheen:SetPoint("TOPRIGHT", -px(frame), -px(frame))
        s.sheen:SetHeight(opts.sheen == true and 24 or opts.sheen)
        s.sheen:SetVertexColor(1, 1, 1, 0.035)
        s.sheen:Show()
    end
    if opts.shadow then self:Shadow(frame, opts.shadow == true and 10 or opts.shadow) end
    return s.bg
end

-- Takes a Panel away again (fill, rounded pieces and border); the next Panel call brings it back.
function Sk:HidePanel(frame)
    local s = state[frame]
    if not s then return end
    local bgf = s.roundFills and s.bg and s.roundFills[s.bg]
    if bgf then bgf.active = false; for _, p in ipairs(bgf.parts) do p:Hide() end end
    if s.bg then s.bg:Hide() end
    if s.border then hideBorder(s.border) end
end

-- alphaKey: a settings-window panel (UI/Art.lua): the fill lets the background through while Window art is on
function Sk:SetPanelColor(frame, token, alphaKey)
    local s = state[frame]
    if not (s and s.bg) then return end
    local r, g, b, a = Theme:Color(token)
    local pa = ns.Art and ns.Art.PanelAlpha(alphaKey)
    s.bg:SetVertexColor(r, g, b, pa or a or 1)
end

---------------------------------------------------------------- halos: shadows and glows
--[[ Eight pieces around a frame, from one cell of a sheet (tools/media/gen_textures.py). The cells differ in how round the
    corner is that they go around: at full strength right outside the frame's outline, nothing inside it. A see-through
    frame stays clean, and a rounded one has no gap at its corners. ]]
local CELL, CORNER, SHEET_W, SHEET_H = 32, 12, 256, 64
local PIECES = { -- left, right, top, bottom in a cell
    { 0, 12, 0, 12 }, { 12, 20, 0, 12 }, { 20, 32, 0, 12 }, { 0, 12, 12, 20 }, { 20, 32, 12, 20 },
    { 0, 12, 20, 32 }, { 12, 20, 20, 32 }, { 20, 32, 20, 32 },
}

local function haloPieces(frame, slot)
    local s = st(frame)
    measured[frame] = true
    if not s[slot] then
        s[slot] = {}
        for i in ipairs(PIECES) do s[slot][i] = frame:CreateTexture(nil, "BACKGROUND", nil, -8) end
    end
    return s[slot]
end

-- The cell that is as round as the frame, or a little rounder, and how far its corners then reach into the frame. (Never past its
-- middle: two corners over each other are twice as dark.)
local function haloCell(frame, size)
    if not state[frame].round then return 0, 0 end
    local n, one = radiusOf(frame, state[frame].round)
    local w, h = frame:GetWidth(), frame:GetHeight()
    local most = math.min(known(w) and w / 2 or math.huge, known(h) and h / 2 or math.huge) - one
    local cell = math.min(CORNER - 1, math.ceil(CORNER * n * one / (size + n * one) - 0.01))
    while cell > 0 and size * cell / (CORNER - cell) > most do cell = cell - 1 end
    return cell, size * cell / (CORNER - cell)
end

-- kind: "Soft" | "Tight" | "Wide" (Core/TextureData.lua); size: how far it reaches out of the frame
local function halo(frame, slot, kind, size, r, g, b, a)
    local t = haloPieces(frame, slot)
    t.size = size
    for i in ipairs(PIECES) do
        t[i]:SetTexture(Media:Halo(kind))
        t[i]:SetVertexColor(r, g, b, a)
        t[i]:Show()
    end
    fitHalo(frame, t)
end

fitHalo = function(frame, t)
    local size = t.size
    local cell, u = haloCell(frame, size)
    local x0, y0 = cell % 8 * CELL, math.floor(cell / 8) * CELL
    for i, p in ipairs(PIECES) do
        local left, right, top, bottom = p[1], p[2], p[3], p[4]
        if i == 2 then bottom = bottom - cell elseif i == 7 then top = top + cell
        elseif i == 4 then right = right - cell elseif i == 5 then left = left + cell end
        t[i]:SetTexCoord((x0 + left) / SHEET_W, (x0 + right) / SHEET_W, (y0 + top) / SHEET_H, (y0 + bottom) / SHEET_H)
        t[i]:ClearAllPoints()
    end
    local o, k = size, size + u
    t[1]:SetPoint("TOPLEFT", -o, o);                    t[1]:SetSize(k, k)
    t[3]:SetPoint("TOPRIGHT", o, o);                    t[3]:SetSize(k, k)
    t[6]:SetPoint("BOTTOMLEFT", -o, -o);                t[6]:SetSize(k, k)
    t[8]:SetPoint("BOTTOMRIGHT", o, -o);                t[8]:SetSize(k, k)
    t[2]:SetPoint("TOPLEFT", t[1], "TOPRIGHT");         t[2]:SetPoint("BOTTOMRIGHT", t[3], "BOTTOMLEFT", 0, u)
    t[7]:SetPoint("TOPLEFT", t[6], "TOPRIGHT", 0, -u);  t[7]:SetPoint("BOTTOMRIGHT", t[8], "BOTTOMLEFT")
    t[4]:SetPoint("TOPLEFT", t[1], "BOTTOMLEFT");       t[4]:SetPoint("BOTTOMRIGHT", t[6], "TOPRIGHT", -u, 0)
    t[5]:SetPoint("TOPLEFT", t[3], "BOTTOMLEFT", u, 0); t[5]:SetPoint("BOTTOMRIGHT", t[8], "TOPRIGHT")
end

local function hideHalo(frame, slot)
    for _, t in ipairs(state[frame] and state[frame][slot] or {}) do t:Hide() end
end

function Sk:Shadow(frame, size, token, alpha)
    local r, g, b = 0, 0, 0
    if token then r, g, b = Theme:Color(token) end
    halo(frame, "shadow", "Soft", size or 10, r, g, b, alpha or 0.6)
end
function Sk:Glow(frame, size, kind, r, g, b, a) halo(frame, "glow", kind, size or 8, r, g, b, a or 0.9) end
function Sk:HideGlow(frame) hideHalo(frame, "glow") end
function Sk:HideShadow(frame) hideHalo(frame, "shadow") end

---------------------------------------------------------------- gradients
--[[ A shading gradient over a status bar's fill: an overlay pinned to the fill texture, black at one end and
    clear at the other, so it follows the fill and works whatever colour (even a secret one) the bar carries.
    mode: "none" | "HORIZONTAL" (darker at the start of the fill) | "VERTICAL" (darker at the bottom). ]]
function Sk:FillGradient(bar, mode, strength)
    local s = st(bar)
    if mode ~= "HORIZONTAL" and mode ~= "VERTICAL" then
        if s.fillShade then s.fillShade:Hide() end
        return
    end
    if not s.fillShade then
        s.fillShade = bar:CreateTexture(nil, "ARTWORK", nil, 7)
        s.fillShade:SetTexture(WHITE)
    end
    local fill = bar:GetStatusBarTexture()
    s.fillShade:ClearAllPoints()
    if fill then s.fillShade:SetAllPoints(fill) else s.fillShade:SetAllPoints(bar) end
    local a = strength or 0.45
    if mode == "HORIZONTAL" then
        s.fillShade:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, a), CreateColor(0, 0, 0, 0))
    else
        s.fillShade:SetGradient("VERTICAL", CreateColor(0, 0, 0, a), CreateColor(0, 0, 0, 0))
    end
    s.fillShade:Show()
end

function Sk:Gradient(tex, orientation, tokenA, tokenB, alphaA, alphaB)
    local r1, g1, b1, a1 = Theme:Color(tokenA)
    local r2, g2, b2, a2 = Theme:Color(tokenB)
    tex:SetGradient(orientation, CreateColor(r1, g1, b1, alphaA or a1), CreateColor(r2, g2, b2, alphaB or a2))
end

---------------------------------------------------------------- text
local function recordFont(fs)
    local own = record(fs)
    if own.font then return end
    local path, osize, oflags = fs:GetFont()
    own.font, own.fontObject, own.color = { path, osize, oflags }, fs.GetFontObject and fs:GetFontObject(), { fs:GetTextColor() }
end
Sk.RecordFont = recordFont

-- A text takes alignment and colour from its new font object too: what it had stays.
local function wearFont(fs, object)
    local h, v = fs:GetJustifyH(), fs:GetJustifyV()
    local r, g, b, a = fs:GetTextColor()
    fs:SetFontObject(object)
    fs:SetJustifyH(h); fs:SetJustifyV(v)
    fs:SetTextColor(r, g, b, a)
end
Sk.WearFont = wearFont

function Sk:Text(fs, role, colorToken, size, flags)
    recordFont(fs)
    local path, rsize, rflags = Theme:Font(role, size)
    -- Phoenix's own interface text never goes under 12 (user text specs are left alone: see TextSpec)
    fs:SetFont(path, math.max(12, rsize), flags or rflags)
    if flags == nil and rflags == "" then
        fs:SetShadowColor(0, 0, 0, 0.5) -- a hint of depth; stronger, it doubled every stem and read as a smear
        fs:SetShadowOffset(1, -1)
    end
    if colorToken then fs:SetTextColor(Theme:Color(colorToken)) end
end

---------------------------------------------------------------- style specs
--[[ Specs are the saved shapes built by ns.Style (Core/Style.lua) and edited by the options. Modules and
    the option previews both style through these, so a preview is drawn by the same code as the real frame.
    A spec colour of false means "the theme token passed by the caller". ]]
local OUTLINES = { NONE = "", OUTLINE = "OUTLINE", THICK = "THICKOUTLINE", MONO = "OUTLINE, MONOCHROME" }
Sk.OUTLINES = OUTLINES

-- color: { r, g, b[, a] } | { token = "class" } (the player's class colour, kept live) | false (the caller's token)
function Sk:SpecColor(color, token)
    if type(color) == "table" then
        if color.token == "class" then
            local _, classFile = UnitClass("player")
            local r, g, b = ns.Util.ClassColor(classFile)
            return r, g, b, color.a or 1
        end
        return color.r or 1, color.g or 1, color.b or 1, color.a or 1
    end
    return Theme:Color(token or "text.primary")
end

-- spec: { font = key|"", size, outline = NONE|OUTLINE|THICK|MONO, shadow = bool, color = {r,g,b}|false }
-- Without a token and a picked colour the element keeps the colour its owner gives it (reaction, class …), and gets that one back
-- when a picked one is taken away.
local ownColor = setmetatable({}, { __mode = "k" })
function Sk:TextSpec(fs, spec, role, token)
    recordFont(fs)
    local path, size = Theme:Font(role or "unit", spec.size)
    if spec.font and spec.font ~= "" then path = Media:Font(spec.font) end
    fs:SetFont(path, size, OUTLINES[spec.outline] or "")
    if role == "unit" then self:Names(fs) end -- (Core/Fonts.lua)
    if spec.shadow then
        fs:SetShadowColor(0, 0, 0, 0.9)
        fs:SetShadowOffset(1, -1)
    else
        fs:SetShadowColor(0, 0, 0, 0)
        fs:SetShadowOffset(0, 0)
    end
    if type(spec.color) == "table" or token then
        if not (token or ownColor[fs]) then ownColor[fs] = { fs:GetTextColor() } end
        fs:SetTextColor(self:SpecColor(spec.color, token))
    elseif ownColor[fs] then
        fs:SetTextColor(unpack(ownColor[fs]))
        ownColor[fs] = nil
    end
end

local JUSTIFY = { LEFT = "LEFT", TOPLEFT = "LEFT", BOTTOMLEFT = "LEFT", RIGHT = "RIGHT", TOPRIGHT = "RIGHT", BOTTOMRIGHT = "RIGHT" }

-- spec: { anchor = "CENTER"|"LEFT"|..., x, y }. Only for FontStrings we created ourselves.
function Sk:Place(fs, parent, spec)
    local anchor = spec.anchor or "CENTER"
    local inset = (JUSTIFY[anchor] == "LEFT" and 4) or (JUSTIFY[anchor] == "RIGHT" and -4) or 0
    fs:ClearAllPoints()
    fs:SetPoint(anchor, parent, anchor, inset + (spec.x or 0), spec.y or 0)
    fs:SetJustifyH(JUSTIFY[anchor] or "CENTER")
end

--[[ The style library: one spec drives every module's borders, shadows and backdrops (Core/Style.lua).
    border spec: { style, size = px, color = {r,g,b,a}|{token="class"}|false, shadow = "auto"|"none"|"soft"|"hard"|"glow",
      shadowSize = px (0 = sized from the border) }
      phoenix a dark hairline and a soft shadow under it: the recommended look
      theme   follow Appearance (theme.borderStyle, theme.borderSize, and theme.borderColor unless it has its own)
      none    nothing                       pixel   exactly one physical pixel, whatever the size
      solid   size px lines                 thick   double weight (min 2 px)
      inset   lines plus a faint inner highlight, for a pressed-in look
      shadow  lines plus a soft drop shadow glow    tinted outer glow, no lines
      ember   accent lines plus an accent glow (the Phoenix signature)
    A shadow and a glow have pieces of their own, so both can be worn together. A frame that only glows, around another one
    with rounded corners, passes that one's: round = Skin:CornerOf(its border). ]]
local function hideLines(s, key)
    if s and s[key] then for _, side in ipairs(SIDES) do s[key][side]:Hide() end end
end

local function inner(frame, thick, r, g, b, a)
    local s = st(frame)
    local t = s.inner
    if not t then
        t = {}
        for _, side in ipairs(SIDES) do
            local tex = frame:CreateTexture(nil, "BORDER", nil, 6)
            tex:SetTexture(WHITE)
            t[side] = tex
        end
        s.inner = t
    end
    local one = px(frame, 1)
    t.top:ClearAllPoints(); t.top:SetPoint("TOPLEFT", thick, -thick); t.top:SetPoint("TOPRIGHT", -thick, -thick); t.top:SetHeight(one)
    t.bottom:ClearAllPoints(); t.bottom:SetPoint("BOTTOMLEFT", thick, thick); t.bottom:SetPoint("BOTTOMRIGHT", -thick, thick)
    t.bottom:SetHeight(one)
    t.left:ClearAllPoints(); t.left:SetPoint("TOPLEFT", thick, -thick); t.left:SetPoint("BOTTOMLEFT", thick, thick); t.left:SetWidth(one)
    t.right:ClearAllPoints(); t.right:SetPoint("TOPRIGHT", -thick, -thick); t.right:SetPoint("BOTTOMRIGHT", -thick, thick)
    t.right:SetWidth(one)
    for _, side in ipairs(SIDES) do t[side]:SetVertexColor(r, g, b, a); t[side]:Show() end
end

-- The style and size a spec draws with ("theme" resolved through Appearance & General).
-- Its style, its size, and how many pixels its line is thick (0: it has none).
function Sk:ResolveBorder(spec)
    local style, size = spec.style or "solid", spec.size or 1
    if style == "theme" then
        local t = Theme.settings
        style, size = t.borderStyle or "phoenix", t.borderSize or size
        if style == "theme" then style = "phoenix" end
    end
    if style == "none" or style == "glow" then return style, size, 0 end
    return style, size, style == "pixel" and 1 or style == "thick" and math.max(2, size * 2) or size
end

-- The shadow a spec draws with ("auto": the style decides).
function Sk:ShadowOf(spec, style)
    if spec.shadow and spec.shadow ~= "auto" then return spec.shadow end
    style = style or self:ResolveBorder(spec)
    return (style == "shadow" and "soft") or (style == "phoenix" and "rest") or "none"
end

-- The shadow (or outer glow) under a bordered frame.
local function castShadow(self, frame, spec, style, size)
    local kind = self:ShadowOf(spec, style)
    local depth = Theme.settings.shadowAlpha or 0.75
    local fixed = type(spec.shadowSize) == "number" and spec.shadowSize > 0 and spec.shadowSize or nil
    if kind == "rest" then -- the frame lies on the world: close and faint
        self:Shadow(frame, fixed or 5, nil, depth * 0.6)
    elseif kind == "soft" then
        self:Shadow(frame, fixed or 6 + size * 3, nil, depth)
    elseif kind == "hard" then
        halo(frame, "shadow", "Tight", fixed or 3 + size * 2, 0, 0, 0, math.min(1, depth + 0.2))
    elseif kind == "glow" then
        local gr, gg, gb = Theme:Color("accent.glow")
        halo(frame, "shadow", "Wide", fixed or 8 + size * 3, gr, gg, gb, 0.7)
    else
        self:HideShadow(frame)
    end
end

function Sk:BorderSpec(frame, spec, token)
    local style, size, thick = self:ResolveBorder(spec)
    local color = spec.color
    if spec.style == "theme" and type(color) ~= "table" then color = Theme.settings.borderColor end
    local r, g, b, a = self:SpecColor(color, token or "border.black")
    local lines = thick > 0
    self:SetCorners(frame, spec, math.floor(thick + 0.5))
    local s = state[frame]
    hideLines(s, "inner")
    if not lines then
        if s and s.border then hideBorder(s.border) end
    else
        self:Border(frame, nil, thick)
        if style == "ember" and type(color) ~= "table" then
            self:SetBorderColor(frame, "accent.primary")
        else
            self:SetBorderColor(frame, r, g, b, a)
        end
        if style == "inset" then inner(frame, px(frame, thick), 1, 1, 1, 0.08) end
    end
    if style == "glow" then
        self:Glow(frame, 4 + size * 3, "Tight", r, g, b, a)
    elseif style == "ember" then
        local gr, gg, gb = Theme:Color("accent.glow")
        self:Glow(frame, 6 + size * 3, "Soft", gr, gg, gb, 0.85)
    else
        self:HideGlow(frame)
    end
    castShadow(self, frame, spec, style, size)
end

-- spec: { alpha = 0..1, color = {r,g,b}|false, style = "solid"|"gradient"|"glass" }; drawn under everything on frame, or on the
-- sublevel `sub` of its background.
function Sk:Backdrop(frame, spec, token, sub)
    local s = st(frame)
    sub = sub or -8
    if not s.backdrop then
        s.backdrop = frame:CreateTexture(nil, "BACKGROUND", nil, sub)
        s.backdrop:SetTexture(WHITE)
        s.backdrop:SetAllPoints()
        self:Clip(frame, s.backdrop, true)
    end
    local r, g, b = self:SpecColor(spec.color, token or "bg.sunken")
    local alpha = spec.alpha or 0.6
    local style = spec.style or "solid"
    if style == "gradient" then
        -- darker at the bottom, like light falling from above
        s.backdrop:SetVertexColor(1, 1, 1, 1)
        s.backdrop:SetGradient("VERTICAL", CreateColor(r * 0.45, g * 0.45, b * 0.45, alpha), CreateColor(r, g, b, alpha))
    else
        s.backdrop:SetGradient("VERTICAL", CreateColor(r, g, b, alpha), CreateColor(r, g, b, alpha))
    end
    s.backdrop:SetShown(alpha > 0)
    if style == "glass" and alpha > 0 then
        if not s.glass then
            s.glass = frame:CreateTexture(nil, "BACKGROUND", nil, sub + 1)
            s.glass:SetTexture(Media.textures.FADE_V)
            self:Clip(frame, s.glass, true)
        end
        s.glass:ClearAllPoints()
        s.glass:SetPoint("TOPLEFT"); s.glass:SetPoint("TOPRIGHT")
        s.glass:SetHeight(math.max(4, (frame:GetHeight() or 12) * 0.5))
        s.glass:SetVertexColor(1, 1, 1, 0.07)
        s.glass:Show()
    elseif s.glass then
        s.glass:Hide()
    end
end

-- Icon crop: zoom 0 = Blizzard's full art, 0.08 = the usual trim, up to 0.3.
function Sk:IconZoom(tex, zoom)
    local own = record(tex)
    own.texcoord = own.texcoord or { tex:GetTexCoord() }
    local z = zoom or 0.08
    tex:SetTexCoord(z, 1 - z, z, 1 - z)
end

-- A bright 2 px line on a status bar's fill edge (anchored to the fill texture, so no maths on a value that can be
-- secret). `reverse` puts it on the left edge (a reverse-filled bar). Returns the spark texture.
function Sk:FillSpark(bar, on, reverse, alpha)
    local t = bar.puiSpark
    if not on then if t then t:Hide() end; return t end
    if not t then
        t = bar:CreateTexture(nil, "ARTWORK", nil, 7) -- (under the texts, which are OVERLAY)
        t:SetTexture(Media.textures.WHITE)
        t:SetBlendMode("ADD")
        bar.puiSpark = t
    end
    local fill, edge = bar:GetStatusBarTexture(), reverse and "LEFT" or "RIGHT"
    t:ClearAllPoints()
    t:SetPoint("TOP", fill, "TOP" .. edge, 0, 0)
    t:SetPoint("BOTTOM", fill, "BOTTOM" .. edge, 0, 0)
    t:SetWidth(2)
    t:SetVertexColor(1, 1, 1, alpha or 0.9)
    t:Show()
    return t
end

--[[ The Phoenix signature: a bar burns brightest at its live edge. Its colour starts deep and runs to full strength at the
    end that moves, where a fine line of light sits. shade: a white texture of the bar's own (nil: made here); it hangs on the
    fill, so it follows values Phoenix is not allowed to read. strength 0..1 is the element's "Bar shading".
    General > "Ember edge" (theme.liveEdge) off: an even bar, shaded softly from top to bottom.
    o: { reverse, vertical (bottom to top; reverse: top to bottom), line = false for a bar with an edge of its own } ]]
function Sk:LiveEdge(bar, shade, strength, o)
    local fill, lit = bar:GetStatusBarTexture(), Theme.settings.liveEdge ~= false
    strength, o = strength or 0, o or {}
    if not shade then -- (a bar without a shade of its own)
        shade = bar.puiTail or bar:CreateTexture(nil, "ARTWORK", nil, 2)
        shade:SetTexture(WHITE)
        bar.puiTail = shade
    end
    shade:ClearAllPoints()
    shade:SetAllPoints(fill)
    shade:SetShown(strength > 0)
    local deep, clear = CreateColor(0, 0, 0, strength), CreateColor(0, 0, 0, 0)
    if not lit then deep = CreateColor(0, 0, 0, strength * 0.5) end
    local first, last = deep, clear -- left and right, or bottom and top
    if lit and o.reverse then first, last = clear, deep end
    shade:SetGradient((o.vertical or not lit) and "VERTICAL" or "HORIZONTAL", first, last)
    if o.line ~= false then self:FillSpark(bar, lit and strength > 0 and not o.vertical, o.reverse, 0.34) end
end

-- Zoom plus a border for an icon owned by someone else (Blizzard aura buttons): the border lives on a
-- child frame of ours laid over the icon, so the owner's own regions and sizes are never changed.
local iconFrames = setmetatable({}, { __mode = "k" })
function Sk:IconFrame(owner, icon, spec, zoom, token)
    self:IconZoom(icon, zoom)
    local h = iconFrames[icon]
    if not h then
        h = CreateFrame("Frame", nil, owner)
        h:SetAllPoints(icon)
        h:SetFrameLevel(owner:GetFrameLevel() + 2)
        iconFrames[icon] = h
    end
    h:Show()
    self:ClipIcon(h, icon)
    self:BorderSpec(h, spec, token or "border.black")
    self:ArtChanged(icon)
    return h
end

-- Undo IconFrame: our border frame hidden, the icon's own crop restored (live skin switches).
function Sk:HideIconFrame(icon)
    local h = icon and iconFrames[icon]
    if h then h:Hide() end
    if icon then self:Unclip(icon); self:Restore(icon) end
end

---------------------------------------------------------------- status bars
function Sk:StatusBar(bar, opts)
    opts = opts or {}
    local own = record(bar)
    if not own.bar then
        local tex = bar:GetStatusBarTexture()
        own.bar, own.texture, own.atlas = true, tex and tex:GetTexture(), tex and tex:GetAtlas()
    end
    bar:SetStatusBarTexture(opts.texture or Theme:Bar())
    if opts.background ~= false then
        local s = st(bar)
        if not s.barbg then
            s.barbg = bar:CreateTexture(nil, "BACKGROUND", nil, -7)
            s.barbg:SetAllPoints()
            s.barbg:SetTexture(WHITE)
        end
        s.barbg:SetVertexColor(Theme:Color("bg.sunken"))
        s.barbg:Show()
    end
    if opts.border then self:Border(bar, opts.border == true and "border.black" or opts.border) end
end

---------------------------------------------------------------- icons
function Sk:Icon(tex, frameForBorder)
    local own = record(tex)
    own.texcoord = own.texcoord or { tex:GetTexCoord() }
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if frameForBorder then self:Border(frameForBorder, "border.black") end
end

---------------------------------------------------------------- hide regions (non-protected art)
function Sk:HideRegion(region)
    if not region then return end
    local own = record(region)
    own.alpha = own.alpha or (own.vertex and own.vertex[4]) or region:GetAlpha() -- (a tint has an alpha of its own)
    region:SetAlpha(0)
end

-- The same for art the game brings back by itself (a new colour has an alpha of its own, the mouse lights some of it up): it
-- stays out of sight until Restore, whoever asks for that first.
local watched = setmetatable({}, { __mode = "k" })
local function hideAgain(region, alpha)
    local own = originals[region]
    if own and own.kept and (ns.Secret.IsSecret(alpha) or alpha ~= 0) then region:SetAlpha(0) end
end
function Sk:KeepHidden(region)
    if not region then return end
    self:HideRegion(region)
    record(region).kept = true
    if watched[region] or not region.SetVertexColor then return end
    watched[region] = true
    hooksecurefunc(region, "SetVertexColor", function(r) hideAgain(r) end)
    hooksecurefunc(region, "SetAlpha", hideAgain)
end

-- Tints Blizzard art (a frame's metal border, say) toward the theme instead of hiding it, so the window keeps its
-- shape: the original colour is recorded and Restore puts it back.
function Sk:TintRegion(region, r, g, b, a)
    if not (region and region.SetVertexColor) then return end
    local own = record(region)
    if not own.vertex then
        local vr, vg, vb, va = 1, 1, 1, 1
        if region.GetVertexColor then vr, vg, vb, va = region:GetVertexColor() end
        own.vertex = { vr or 1, vg or 1, vb or 1, va or 1 }
    end
    region:SetVertexColor(r, g, b, a or 1)
end

---------------------------------------------------------------- undo
function Sk:Restore(obj)
    if obj == nil then return end -- a window piece this game build does not have
    registry[obj] = nil
    local s = state[obj]
    if s then
        if s.bg then s.bg:Hide() end
        if s.sheen then s.sheen:Hide() end
        if s.barbg then s.barbg:Hide() end
        if s.fillShade then s.fillShade:Hide() end
        if s.border then for _, side in ipairs(SIDES) do s.border[side]:Hide() end end
        if s.backdrop then s.backdrop:Hide() end
        if s.glass then s.glass:Hide() end
        hideLines(s, "inner")
        self:HideShadow(obj)
        self:HideGlow(obj)
    end
    local o = originals[obj]
    if not o then return end
    originals[obj] = nil
    if o.fontObject then
        if obj:GetFontObject() == o.fontObject then -- (a face set over the same object: another one first, or nothing happens)
            obj:SetFontObject(o.fontObject == GameFontNormal and GameFontHighlight or GameFontNormal)
        end
        if obj.GetJustifyH then wearFont(obj, o.fontObject) else obj:SetFontObject(o.fontObject) end
    elseif o.font and o.font[1] then
        obj:SetFont(o.font[1], o.font[2], o.font[3])
    end
    if o.color then obj:SetTextColor(o.color[1], o.color[2], o.color[3], o.color[4]) end
    if o.atlas then
        obj:SetStatusBarTexture(o.atlas)
    elseif o.texture then
        obj:SetStatusBarTexture(o.texture)
    end
    if o.texcoord then obj:SetTexCoord(unpack(o.texcoord)) end
    if o.vertex then obj:SetVertexColor(unpack(o.vertex)) end -- (its alpha first: a colour brings one)
    if o.alpha then obj:SetAlpha(o.alpha) end
end

function Sk:IsSkinned(obj)
    return originals[obj] ~= nil or state[obj] ~= nil
end

---------------------------------------------------------------- replacement windows
-- Puts a Blizzard window out of sight while a Phoenix replacement stands in for it: the window keeps its open
-- state (so Escape, its events and Blizzard's checks like "is the bank open" still work), it only goes see-through,
-- stops taking the mouse, and its child frames wait on a hidden holder of ours. Untuck puts every child back
-- on the window. Never used on a protected window, and never in combat (returns false then) unless anyTime is set:
-- only for windows checked to hold no protected child at all (the loot window), where re-parenting plain frames
-- in combat is allowed and a protected child would still be skipped below.
local tucked = setmetatable({}, { __mode = "k" })
local tuckHolder
-- keepChildren: for windows whose children ask their parent for the window (the guild window's member list and
-- chat call GetParent():UnregisterCallback in OnHide, which broke on our holder, seen on Forever): the children
-- stay, and the window shrinks to a speck instead (scale) as well as going see-through.
function Sk:Tuck(frame, anyTime, keepChildren)
    if type(frame) ~= "table" or not frame.GetChildren or tucked[frame] then return tucked[frame] ~= nil end
    if (InCombatLockdown() and not anyTime) or (frame.IsProtected and frame:IsProtected()) then return false end
    if not tuckHolder then tuckHolder = CreateFrame("Frame"); tuckHolder:Hide() end
    -- the size too: a child that sizes its parent (the bank panel) left the window at the wrong size (6 Dec audit)
    local rec = { mouse = frame.IsMouseEnabled and frame:IsMouseEnabled(), children = {},
        w = frame.GetWidth and frame:GetWidth(), h = frame.GetHeight and frame:GetHeight() }
    if keepChildren then
        rec.scale = frame:GetScale()
        frame:SetScale(0.001)
        frame:SetAlpha(0)
        if frame.EnableMouse then frame:EnableMouse(false) end
        tucked[frame] = rec
        return true
    end
    for _, child in ipairs({ frame:GetChildren() }) do
        if type(child) == "table" and child.SetParent and not (child.IsProtected and child:IsProtected()) then
            rec.children[#rec.children + 1] = { child, child:GetFrameLevel() }
            child:SetParent(tuckHolder)
        end
    end
    frame:SetAlpha(0)
    if frame.EnableMouse then frame:EnableMouse(false) end
    tucked[frame] = rec
    return true
end

function Sk:Untuck(frame, anyTime)
    local rec = tucked[frame]
    if not rec or (InCombatLockdown() and not anyTime) then return false end
    tucked[frame] = nil
    for _, c in ipairs(rec.children) do c[1]:SetParent(frame); c[1]:SetFrameLevel(c[2]) end
    if rec.scale then frame:SetScale(rec.scale) end
    if type(rec.w) == "number" and type(rec.h) == "number" and rec.w > 0 and rec.h > 0 and frame.SetSize then
        frame:SetSize(rec.w, rec.h)
    end
    frame:SetAlpha(1)
    if frame.EnableMouse then frame:EnableMouse(rec.mouse and true or false) end
    return true
end

function Sk:IsTucked(frame) return tucked[frame] ~= nil end
