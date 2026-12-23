local _, ns = ...

--[[ One corner for the whole screen. A bar's fill, an icon and a portrait are square pictures the game draws; a mask
    with the frame's rounded outline cuts them to shape. The mask art holds each corner at its exact size in screen
    pixels (tools/media/gen_shapes.py) and is sliced by the game, so the corners keep their pixels at any width.

      Skin:Clip(frame, tex, outer)   tex belongs to frame's shape from now on. outer = it reaches the frame's own edge
                                     (a backdrop); otherwise it is cut one border inside, where the outline starts
      Skin:SetCorners(frame, spec)   the radius a border spec asks for, on everything clipped to frame (Skin:BorderSpec
                                     calls it, so a module only names its textures once, when it builds them)
      Skin:ArtChanged(tex)           after giving a clipped icon a new picture (see below)

    The radius is Appearance > Corners (theme.corners), unless the element has one of its own (spec.round). ]]
local Skin, Theme, Media = ns.Skin, ns.Theme, ns.Media

local shapes = setmetatable({}, { __mode = "k" }) -- frame -> { radius, edge, textures = { [tex] = outer }, inner, outer }
local owner = setmetatable({}, { __mode = "k" })  -- texture -> its shape
local STRETCHED = Enum and Enum.UITextureSliceMode and Enum.UITextureSliceMode.Stretched
local CLAMP = "CLAMPTOBLACKADDITIVE"

-- The mask of a shape: a rounded box `inset` pixels inside the frame.
local function fitMask(frame, sh, key, inset)
    local n, one = Skin.Radius(frame, sh.radius)
    n = math.min(n - inset, ns.ShapeData.mask)
    if n < 1 then return nil end
    local m = sh[key]
    if not m then
        m = frame:CreateMaskTexture()
        sh[key] = m
    end
    if sh[key .. "N"] == n and sh[key .. "Edge"] == inset and sh[key .. "One"] == one then return m end
    sh[key .. "Edge"], sh[key .. "One"] = inset, one
    if sh[key .. "N"] ~= n then
        sh[key .. "N"] = n
        m:SetTexture(Media.textures.ROUND .. n, CLAMP, CLAMP)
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

local function wear(sh, tex, mask)
    local has = sh.worn[tex]
    if has == mask then return end
    -- (the game refuses to touch the pictures of an aura button while auras are restricted: that icon stays square)
    if has then pcall(tex.RemoveMaskTexture, tex, has) end
    sh.worn[tex] = mask and pcall(tex.AddMaskTexture, tex, mask) and mask or nil
end

local function apply(frame, sh)
    local round = sh.radius and sh.radius > 0
    local inner = round and fitMask(frame, sh, "inner", sh.edge) or nil
    local outer = round and fitMask(frame, sh, "outer", 0) or nil
    for tex, isOuter in pairs(sh.textures) do
        if not sh.waiting[tex] then wear(sh, tex, isOuter and outer or inner) end
    end
end

function Skin:Clip(frame, tex, outer)
    if not (frame and tex and tex.AddMaskTexture and frame.CreateMaskTexture) then return end
    local sh = shapes[frame]
    if not sh then
        sh = { edge = 0, textures = setmetatable({}, { __mode = "k" }), worn = setmetatable({}, { __mode = "k" }),
               waiting = setmetatable({}, { __mode = "k" }) }
        shapes[frame] = sh
    end
    outer = outer and true or false
    if sh.textures[tex] == outer then return end
    local before = owner[tex] -- moved from another frame's shape (a power bar taken out of its frame)
    if before and before ~= sh then
        wear(before, tex, nil)
        before.textures[tex] = nil
    end
    sh.textures[tex] = outer
    owner[tex] = sh
    if sh.radius then apply(frame, sh) end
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
function Skin:IsClipped(frame) return shapes[frame] ~= nil end

-- A cooldown's sweep in the icon's shape.
function Skin:Swipe(cooldown, spec)
    if not (cooldown and cooldown.SetSwipeTexture) then return end
    cooldown:SetSwipeTexture(self:CornerOf(spec) > 0 and Media.textures.ROUND_SWIPE or Media.textures.WHITE)
end

function Skin.RefitCorners()
    for frame, sh in pairs(shapes) do if sh.radius and sh.radius > 0 then apply(frame, sh) end end
end

--[[ A masked picture that is still being read from disk draws blank and stays so: nothing paints it again when it
    arrives. An icon that gets a new picture therefore goes without its mask until the game has it. A picture whose state
    is secret counts as loaded. ]]
local function loading(tex)
    if not tex.IsObjectLoaded then return false end
    local ok, done = pcall(tex.IsObjectLoaded, tex)
    if not ok or ns.Secret.IsSecret(done) then return false end
    return done == false
end
local function wait(tex, sh, tries)
    if tries > 0 and loading(tex) then
        C_Timer.After(0.1, function() wait(tex, sh, tries - 1) end)
        return
    end
    sh.waiting[tex] = nil
    if sh.radius and sh.radius > 0 then wear(sh, tex, sh.textures[tex] and sh.outer or sh.inner) end
end
function Skin:ArtChanged(tex)
    local sh = owner[tex]
    if not sh or sh.waiting[tex] or not sh.worn[tex] or not loading(tex) then return end
    sh.waiting[tex] = true
    wear(sh, tex, nil)
    wait(tex, sh, 50)
end
