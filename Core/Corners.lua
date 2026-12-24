local _, ns = ...

--[[ One corner for the whole screen. A bar's fill, an icon and a portrait are square pictures the game draws; a mask
    with the frame's rounded outline cuts them to shape. The mask art holds each corner at its exact size in screen
    pixels (tools/media/gen_shapes.py) and is sliced by the game, so the corners keep their pixels at any width.

      Skin:Clip(frame, tex, outer)   tex belongs to frame's shape from now on. outer = it reaches the frame's own edge
                                     (a backdrop); otherwise it is cut one border inside, where the outline starts
      Skin:ClipIcon(frame, icon)     the same for the game's own pictures (spell, item, class and spec icons, atlas art).
                                     They come from big shared sheets, and a sliced mask is laid over the sheet instead of
                                     the picture: the icon draws blank or as one small tile (seen in the game, 23 Dec). They
                                     wear a mask that is drawn whole. Everything else on a sliced mask is a file of ours, a
                                     plain colour or a portrait
      Skin:ClipCircle(frame, tex)    a circle as large as the frame, whatever the corners are set to
      Skin:SetCorners(frame, spec)   the radius a border spec asks for, on everything clipped to frame (Skin:BorderSpec
                                     calls it, so a module only names its textures once, when it builds them)
      Skin:ArtChanged(tex)           after giving a clipped icon a new picture (see below)
      Skin:KeepArt(file)             the picture of an icon that the game fills itself, read ahead of time

    The radius is Appearance > Corners (theme.corners), unless the element has one of its own (spec.round). ]]
local Skin, Theme, Media = ns.Skin, ns.Theme, ns.Media

local shapes = setmetatable({}, { __mode = "k" }) -- frame -> { radius, edge, textures = { [tex] = outer }, inner, outer }
local owner = setmetatable({}, { __mode = "k" })  -- texture -> its shape
local STRETCHED = Enum and Enum.UITextureSliceMode and Enum.UITextureSliceMode.Stretched
local CLAMP = "CLAMPTOBLACKADDITIVE"

-- An aura button of the game's, or a part of one. The game shows and hides those by a secret, which it cannot once a script of ours
-- listens to them; it runs no script of ours there anyway.
local SCRIPTS = Enum and Enum.ForbiddenAspect and Enum.ForbiddenAspect.UntrustedScriptExecution
local function sealed(frame)
    for _ = 1, 4 do
        if not (SCRIPTS and frame and frame.HasAnyForbiddenAspects) then return false end
        local ok, has = pcall(frame.HasAnyForbiddenAspects, frame, SCRIPTS)
        if ok and (ns.Secret.IsSecret(has) or has == true) then return true end
        frame = frame:GetParent()
    end
    return false
end

-- The mask of a shape: a rounded box `inset` pixels inside the frame.
local function fitMask(frame, sh, key, inset)
    local n, one = Skin.Radius(frame, sh.radius)
    n = math.min(n - inset, ns.ShapeData.mask)
    if n < 1 then return nil end
    local m = sh.made[key]
    if not m then
        m = frame:CreateMaskTexture()
        sh.made[key] = m
    end
    if sh[key .. "N"] == n and sh[key .. "Edge"] == inset and sh[key .. "One"] == one then return m end
    sh[key .. "Edge"], sh[key .. "One"] = inset, one
    if sh[key .. "N"] ~= n then
        sh[key .. "N"] = n
        sh.files[m] = Media.textures.ROUND .. n
        m:SetTexture(sh.files[m], CLAMP, CLAMP)
        if m.SetTextureSliceMargins then
            m:SetTextureSliceMargins(n, n, n, n)
            if STRETCHED and m.SetTextureSliceMode then m:SetTextureSliceMode(STRETCHED) end
        end
    end
    if m.SetScale then m:SetScale(one) end -- one texel of the art is one screen pixel
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
    m:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)
    return m
end

-- The whole mask of an icon: 64 texels over the icon's rectangle, with corners in the same proportion.
local ICON_SIDE = 36 -- (pixels: a size the game keeps to itself, or not known yet)
local function plainSide(v) return not ns.Secret.IsSecret(v) and type(v) == "number" and v > 1 and v or nil end
local fitIcon
function fitIcon(frame, sh, inset)
    local n, one = Skin.Radius(frame, sh.radius)
    if n - inset < 1 then return nil end
    local w, h = plainSide(frame:GetWidth()), plainSide(frame:GetHeight())
    local side = (w or h) and math.min(w or h, h or w) / one - 2 * inset
    if side and side > 1 then sh.side = side end
    local k = math.max(1, math.min(ns.ShapeData.icon, math.floor((n - inset) * 64 / (sh.side or ICON_SIDE) + 0.5)))
    local m = sh.made.icon
    if not m then
        m = frame:CreateMaskTexture()
        sh.made.icon = m
        -- (its size often comes after its border)
        if not sh.sealed then
            frame:HookScript("OnSizeChanged", function() if sh.radius and sh.radius > 0 then fitIcon(frame, sh, sh.edge) end end)
        end
    end
    if sh.iconK ~= k then
        sh.iconK = k
        sh.files[m] = Media.textures.ROUND_ICON .. k
        m:SetTexture(sh.files[m], CLAMP, CLAMP)
    end
    if sh.iconInset ~= inset * one then
        sh.iconInset = inset * one
        m:ClearAllPoints()
        m:SetPoint("TOPLEFT", frame, "TOPLEFT", inset * one, -inset * one)
        m:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset * one, inset * one)
    end
    return m
end

local function wear(sh, tex, mask)
    local has = sh.worn[tex]
    if has == mask then return end
    -- (the game refuses to touch the pictures of an aura button while auras are restricted: that icon stays square)
    if has then pcall(tex.RemoveMaskTexture, tex, has) end
    sh.worn[tex] = mask and pcall(tex.AddMaskTexture, tex, mask) and mask or nil
end

--[[ A masked picture that is still being read from disk draws blank and stays so: nothing paints it again when it arrives,
    and the same goes for the mask's own art. So a picture goes without its mask, square, until the game has both. A state
    that is secret counts as loaded. ]]
local function loading(obj)
    if not (obj and obj.IsObjectLoaded) then return false end
    local ok, done = pcall(obj.IsObjectLoaded, obj)
    if not ok or ns.Secret.IsSecret(done) then return false end
    return done == false
end
local function maskFor(sh, tex)
    local kind = sh.textures[tex]
    if kind == "circle" then return sh.circle end
    if not (sh.radius and sh.radius > 0) then return nil end
    if kind == "icon" then return sh.icon elseif kind then return sh.outer end
    return sh.inner
end
-- We cannot take the mask off an icon that the game fills itself (an aura button), so its art has to be there before it
-- shows. The game reads only what it draws: one pixel, next to invisible, keeps it.
local shelf
local kept = {}
function Skin:KeepArt(file)
    if not file or kept[file] then return end
    if not shelf then
        shelf = CreateFrame("Frame", nil, UIParent)
        shelf:SetPoint("BOTTOMLEFT")
        shelf:SetSize(1, 1)
        shelf:SetAlpha(0.01)
    end
    local tex = shelf:CreateTexture(nil, "BACKGROUND")
    tex:SetAllPoints()
    tex:SetTexture(file)
    kept[file] = tex
end
-- (nothing tells us when an aura button shows, and hidden it reads no art: its mask has to be there as well)
local function waits(sh, tex, mask)
    if not sh.sealed then return loading(tex) or loading(mask) end
    Skin:KeepArt(sh.files[mask])
    return loading(kept[sh.files[mask]])
end
-- One queue for everything that waits, looked through ten times a second while it is not empty. After five seconds a
-- picture is left square (the game does not read the art of a hidden frame) and tried again when its frame shows.
local pending, running = {}, false
local apply
local function seat(sh, tex, tries)
    local mask = maskFor(sh, tex)
    if not mask or not waits(sh, tex, mask) then
        pending[tex] = nil
        wear(sh, tex, mask)
        return
    end
    wear(sh, tex, nil)
    pending[tex] = tries or 50
    if running then return end
    running = true
    local function look()
        for t, left in pairs(pending) do
            local own = owner[t]
            if not own then pending[t] = nil
            elseif own.sealed or left > 0 or not waits(own, t, maskFor(own, t)) then seat(own, t, left - 1)
            else pending[t], own.late = nil, true end
        end
        running = next(pending) ~= nil
        if running then C_Timer.After(0.1, look) end
    end
    C_Timer.After(0.1, look)
end

function apply(frame, sh)
    local round = sh.radius and sh.radius > 0
    local inner, outer, icon
    for _, kind in pairs(sh.textures) do
        if kind == "icon" then icon = true elseif kind == true then outer = true elseif not kind then inner = true end
    end
    sh.inner = round and inner and fitMask(frame, sh, "inner", sh.edge) or nil
    sh.outer = round and outer and fitMask(frame, sh, "outer", 0) or nil
    sh.icon = round and icon and fitIcon(frame, sh, sh.edge) or nil
    for tex in pairs(sh.textures) do if not pending[tex] then seat(sh, tex) end end
end

local function clip(frame, tex, kind)
    if not (frame and tex and tex.AddMaskTexture and frame.CreateMaskTexture) then return end
    local sh = shapes[frame]
    if not sh then
        sh = { edge = 0, textures = setmetatable({}, { __mode = "k" }), worn = setmetatable({}, { __mode = "k" }),
               made = {}, files = {}, sealed = sealed(frame) }
        shapes[frame] = sh
        if not sh.sealed then
            pcall(frame.HookScript, frame, "OnShow", function()
                if sh.late then sh.late = nil; apply(frame, sh) end
            end)
        end
    end
    if sh.textures[tex] == kind then return end
    local before = owner[tex] -- moved from another frame's shape (a power bar taken out of its frame)
    if before and before ~= sh then
        wear(before, tex, nil)
        before.textures[tex] = nil
    end
    sh.textures[tex] = kind
    owner[tex] = sh
    if kind == "circle" and not sh.circle then
        sh.circle = frame:CreateMaskTexture()
        sh.circle:SetTexture(Media.textures.MASK_CIRCLE, CLAMP, CLAMP)
        sh.circle:SetAllPoints(frame)
    end
    if sh.radius or sh.circle then apply(frame, sh) end
end
function Skin:Clip(frame, tex, outer) clip(frame, tex, outer and true or false) end
function Skin:ClipIcon(frame, icon) clip(frame, icon, "icon") end
function Skin:ClipCircle(frame, tex) clip(frame, tex, "circle") end

function Skin:Unclip(tex)
    local sh = tex and owner[tex]
    if not sh then return end
    wear(sh, tex, nil)
    sh.textures[tex], owner[tex] = nil, nil
end

-- Whether tex wears a mask that suits it (the tests look at every picture of the game screen).
function Skin:MaskKind(tex)
    local sh = owner[tex]
    return sh and sh.worn[tex] and (type(sh.textures[tex]) == "string" and "whole" or "sliced") or nil
end

-- The corner radius a border spec draws with, in UI units.
function Skin:CornerOf(spec)
    local own = spec and spec.round
    if type(own) == "number" and own >= 0 then return own end
    return Theme.settings.corners or 0
end

-- edge: the outline's thickness in pixels (what the fills stop short of)
function Skin:SetCorners(frame, spec, edge)
    local sh = shapes[frame]
    if not sh then -- only a line (a mark laid over another frame): round when it asks for it
        if type(spec.round) == "number" then self:SetRound(frame, self:CornerOf(spec)) end
        return
    end
    local radius = self:CornerOf(spec)
    sh.radius, sh.edge = radius, edge or 0
    self:SetRound(frame, radius)
    apply(frame, sh)
end

-- A cooldown's sweep in the icon's shape.
function Skin:Swipe(cooldown, spec)
    if not (cooldown and cooldown.SetSwipeTexture) then return end
    cooldown:SetSwipeTexture(self:CornerOf(spec) > 0 and Media.textures.ROUND_SWIPE or Media.textures.WHITE)
end

function Skin.RefitCorners()
    for frame, sh in pairs(shapes) do if sh.radius and sh.radius > 0 and Skin.Reachable(frame) then apply(frame, sh) end end
end

-- After giving a shaped picture new art: it waits without its mask while the game reads the art.
function Skin:ArtChanged(tex)
    local sh = owner[tex]
    if sh and not pending[tex] and sh.worn[tex] and loading(tex) then seat(sh, tex) end
end
