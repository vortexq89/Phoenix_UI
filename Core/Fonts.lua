local _, ns = ...
local Skin, Theme = ns.Skin, ns.Theme

--[[ The game's font objects in Phoenix's face, for words that stay the game's own (Skins: Blizzard's windows).
    A twin has the size and the outline of the object it stands in for. Latin, Greek and Cyrillic are written in Phoenix's face,
    Korean and Chinese in the game's own, so a friend's name never turns into a row of boxes. A button needs objects: it swaps
    its words between three of them by itself (resting, under the mouse, disabled), and a face set on the text alone is gone at
    the first touch of the mouse. ]]
local ALPHABETS = { "roman", "russian", "korean", "simplifiedchinese", "traditionalchinese" }
local OURS = { "roman", "russian" }
local GOLD = { { 1, 0.82, 0 }, { 0.902, 0.788, 0.671 } }

-- The yellow the game writes titles, labels and button words in, and the tan of the headings on its wood.
function Skin.IsGold(r, g, b)
    for _, c in ipairs(GOLD) do
        if math.abs(r - c[1]) + math.abs(g - c[2]) + math.abs(b - c[3]) < 0.06 then return true end
    end
    return false
end

local twins, count = setmetatable({}, { __mode = "k" }), 0 -- [the game's object] = { [colour token and size] = our object }
local records = {} -- [our object] = what it is made of

local function paintFamily(t, face)
    for _, alphabet in ipairs(OURS) do t.family:GetFontObjectForAlphabet(alphabet):SetFont(face, t.size, t.flags) end
end
local function paint(object)
    local t = records[object]
    local face = Theme:Font("body", t.size)
    if not (t.family and pcall(paintFamily, t, face)) then object:SetFont(face, t.size, t.flags) end
    local r, g, b, a = t.source:GetTextColor()
    if t.token then r, g, b, a = Theme:Color(t.token) elseif Skin.IsGold(r, g, b) then r, g, b, a = Theme:Color("text.primary") end
    object:SetTextColor(r, g, b, a or 1)
    -- the soft shadow of every Phoenix text; none under dark words (on the accent it only smears them)
    object:SetShadowOffset(1, -1)
    object:SetShadowColor(0, 0, 0, 0.3 * r + 0.59 * g + 0.11 * b > 0.35 and 0.5 or 0)
end

local function family(source, size, flags, name)
    local members = {}
    for i, alphabet in ipairs(ALPHABETS) do
        local file, height, own = source:GetFontObjectForAlphabet(alphabet):GetFont()
        members[i] = { alphabet = alphabet, file = file, height = i <= #OURS and size or height, flags = i <= #OURS and flags or own }
    end
    return CreateFontFamily(name, members)
end

-- The twin of a font object of the game. token: its colour from the theme (nil: the game's own, its gold as the theme's text
-- colour); size: another size than the game's.
function Skin:TwinFont(source, token, size)
    if records[source] then return source end -- (one of ours already)
    local list = twins[source]
    if not list then list = {}; twins[source] = list end
    local _, height, flags = source:GetFont()
    size = size or height
    if (size or 0) <= 0 then return source end -- (a font nobody gave a height: there is nothing to stand in for)
    local key = (token or "") .. size
    if not list[key] then
        count = count + 1
        local name = "PhoenixUIFont" .. count
        local object = CreateFont(name)
        local ok, all = pcall(family, source, size, flags or "", name .. "Family")
        if ok and all then object:SetFontObject(all) end
        object:SetJustifyH(source:GetJustifyH()); object:SetJustifyV(source:GetJustifyV())
        records[object] = { source = source, size = size, flags = flags or "", token = token, family = ok and all or nil }
        paint(object)
        list[key] = object
    end
    return list[key]
end
ns.Events:Listen("PUI_THEME_CHANGED", records, function() for object in pairs(records) do paint(object) end end)

-- The game's font object for one kind of line ("P", "H1" …) of a page of rich text. The page keeps a font of its own for each kind,
-- which cannot be handed back to it; the game's object is the one behind that. Nil: a kind of line nobody gave a font.
function Skin.PageFont(html, tag)
    local own = html:GetFontObject(tag)
    return own and own:GetFontObject() or nil
end

---------------------------------------------------------------- names
--[[ A player's name can be written in any of the game's alphabets, whatever language the client speaks. A text that shows names wears
    a family: its own face for Latin letters, and for Cyrillic where the face has them, the game's own for the rest. The client
    picks the member by the text itself, so a secret name is fine. ]]
local families = {} -- [face, size, outline] = the family, or false
local function namesFamily(face, size, flags)
    local key = face .. "|" .. size .. "|" .. flags
    if families[key] == nil then
        local members = {}
        for i, alphabet in ipairs(ALPHABETS) do
            local file = GameFontNormal:GetFontObjectForAlphabet(alphabet):GetFont()
            if i == 1 then file = face elseif i == 2 then file = ns.Media:Cyrillic(face) or file end
            members[i] = { alphabet = alphabet, file = file, height = size, flags = flags }
        end
        count = count + 1
        local ok, made = pcall(CreateFontFamily, "PhoenixUINames" .. count, members)
        families[key] = ok and made or false
    end
    return families[key]
end

-- This text shows names: the font it has now, in every alphabet. To be said again after every SetFont, which knows one face only.
-- (A chat window needs none of this: the game keeps its other alphabets when a face is set on it.)
function Skin:Names(fs)
    local face, size, flags = fs:GetFont()
    if type(face) ~= "string" or ns.Secret.IsSecret(size) or not size or size <= 0 then return end
    local made = namesFamily(face, size, flags or "")
    if not made then return end
    local r, g, b, a = fs:GetShadowColor()
    local x, y = fs:GetShadowOffset()
    self.WearFont(fs, made)
    fs:SetShadowColor(r, g, b, a); fs:SetShadowOffset(x, y)
end

-- Phoenix's face on a text of the game's own: its size, outline, colour and place in its box stay (Skin:Restore undoes it).
function Skin:Face(fs)
    local source = fs:GetFontObject()
    if source and records[source] then return end -- (it wears a twin already)
    local _, size, flags = fs:GetFont()
    if type(size) ~= "number" or ns.Secret.IsSecret(size) or size <= 0 then return end -- (0: a text nobody gave a font yet)
    self.RecordFont(fs)
    if not source then fs:SetFont((Theme:Font("body", size)), size, flags or "") return end
    self.WearFont(fs, self:TwinFont(source))
    local _, now = fs:GetFont()
    if now ~= size then fs:SetFont((Theme:Font("body", size)), size, flags or "") end -- (a size the game set on this text alone)
end

local STATES = { "Normal", "Highlight", "Disabled" }
local buttons = setmetatable({}, { __mode = "k" }) -- [button of the game] = its own three objects

-- The words of a button of the game's in Phoenix's face, in every state. tokens = { resting, hover, disabled }: colours from the
-- theme (nil: the game's own), size: the size of all three. False: the button names no font of its own.
function Skin:ButtonFonts(button, size, tokens)
    local own = buttons[button]
    if not own then
        own = {}
        for i, state in ipairs(STATES) do own[i] = button["Get" .. state .. "FontObject"](button) or false end
        if not own[1] then return false end
        buttons[button] = own
    end
    for i, state in ipairs(STATES) do
        local source = own[i] or (tokens and own[1])
        if source then button["Set" .. state .. "FontObject"](button, self:TwinFont(source, tokens and tokens[i], size)) end
    end
    return true
end

function Skin:RestoreButtonFonts(button)
    local own = buttons[button]
    if not own then return end
    buttons[button] = nil
    for i, state in ipairs(STATES) do button["Set" .. state .. "FontObject"](button, own[i] or own[1]) end
end
