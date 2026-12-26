-- Offline load test for Vortex_UI (Lua 5.1). Not a WoW emulator: every unknown global, frame and
-- method is a permissive stub. It catches load-order mistakes, nil indexing in file scope and in the
-- boot path, and errors while building every settings page.
-- Usage (from the repo root): lua5.1 tools/smoke/harness.lua [root] [retail|forever]
-- "forever" boots the WoW Forever client (Interface 16001, the _Forever TOCs, no encounter timeline or
-- warnings) and checks that retail-only features are gone rather than broken. tools/test.py runs both.
local ROOT = arg and arg[1] or "."
local FLAVOR = arg and arg[2] or os.getenv("VUI_FLAVOR") or "retail"
assert(FLAVOR == "retail" or FLAVOR == "forever", "flavor must be retail or forever")
local RETAIL = FLAVOR == "retail"
local TOC_SUFFIX = RETAIL and "" or "_Forever"
local errors, NAME = {}, "Vortex_UI"
local function errorHandler(e) errors[#errors + 1] = tostring(e) end
local slashes = {}

---------------------------------------------------------------- permissive stubs
local magic
local function newMagic() return setmetatable({}, getmetatable(magic)) end
local defaults = {
    GetWidth = 400, GetHeight = 300, IsObjectLoaded = true, GetScale = 1, GetEffectiveScale = 1, GetAlpha = 1, GetFrameLevel = 1,
    GetLeft = 10, GetRight = 410, GetTop = 310, GetBottom = 10, GetNumPoints = 1, GetCenter = { 210, 160 },
    GetStringWidth = 50, GetUnboundedStringWidth = 50, GetStringHeight = 12, GetLineHeight = 12, GetText = "", GetValue = 0, GetNumber = 0,
    IsShown = false, IsVisible = false, IsForbidden = false, CanBeAccessedInContext = true, IsProtected = false, IsMouseOver = false,
    HasFocus = false, GetChecked = false, IsEnabled = true, GetObjectType = "Frame", GetName = nil,
    GetMinMaxValues = { 0, 1 }, GetTexCoord = { 0, 0, 0, 1, 1, 0, 1, 1 }, GetTextColor = { 1, 1, 1, 1 },
    GetVertexColor = { 1, 1, 1, 1 }, GetFont = { "font", 12, "" }, GetCursorPosition = 0, GetNumLetters = 0,
    GetVerticalScrollRange = 0, GetNumMaskTextures = 0, EnumerateActive = { function() end }, EnumerateValidItems = { function() end }, GetHorizontalScrollRange = 0, GetVerticalScroll = 0, GetNumRegions = 0,
    GetTexture = nil, GetAtlas = nil, GetFontObject = nil, GetParent = nil, GetRegions = {}, GetChildren = {},
}
local scripts = setmetatable({}, { __mode = "k" })
-- Objects Vortex created itself: unknown lowercase fields are nil (they are our own optional fields),
-- unlike Blizzard globals where any child key exists.
local owned = setmetatable({}, { __mode = "k" })
local frames = {}
-- A frame with a script for keys has the keyboard, and takes every key while it is shown: the game switches that on by itself,
-- and nothing switches it off again but EnableKeyboard(false). Seen in the game on 25 Dec 2026: a settings tab with a key to bind
-- on it left Enter and the movement keys dead.
local KEYS = { OnKeyDown = true, OnKeyUp = true, OnChar = true }
local frameMethods = {
    SetScript = function(self, k, fn)
        scripts[self] = scripts[self] or {}; scripts[self][k] = fn
        if fn and KEYS[k] then rawset(self, "__keys", true) end
    end,
    GetScript = function(self, k) return scripts[self] and scripts[self][k] end,
    HookScript = function(self, k, fn)
        scripts[self] = scripts[self] or {}
        local old = scripts[self][k]
        scripts[self][k] = old and function(...) old(...); fn(...) end or fn
        if KEYS[k] then rawset(self, "__keys", true) end
    end,
    EnableKeyboard = function(self, on) rawset(self, "__keys", on and true or false) end,
    IsKeyboardEnabled = function(self) return rawget(self, "__keys") == true end,
    -- the client rejects names it does not know; Vortex's own VUI_* messages must go through ns.Events:Listen
    RegisterEvent = function(self, ev)
        if tostring(ev):find("^VUI_") then error('Attempt to register unknown event "' .. ev .. '"', 2) end
        self.__events = self.__events or {}; self.__events[ev] = true
    end,
    RegisterUnitEvent = function(self, ev) self.__events = self.__events or {}; self.__events[ev] = true end,
    UnregisterEvent = function(self, ev) if self.__events then self.__events[ev] = nil end end,
    UnregisterAllEvents = function(self) self.__events = {} end,
    IsEventRegistered = function(self, ev) return self.__events and self.__events[ev] or false end,
    CreateAnimationGroup = function() return newMagic() end,
    -- visibility is tracked so layout code (collapsed groups, hidden rows) can be asserted
    Show = function(self) rawset(self, "__shown", true) end,
    Hide = function(self) rawset(self, "__shown", false) end,
    SetShown = function(self, v) rawset(self, "__shown", v and true or false) end,
    IsShown = function(self) return owned[self] ~= nil and rawget(self, "__shown") ~= false end,
}
-- Frame-only methods (SimpleFrameAPI, not SimpleRegion/TextureBase): a texture or font string does not have
-- them, so calling one is "attempt to call a nil value" in game and must be one here too.
local FRAME_ONLY = { GetEffectiveAlpha = true, CreateTexture = true, CreateFontString = true, RegisterEvent = true,
    RegisterUnitEvent = true, UnregisterEvent = true, SetFrameLevel = true, GetFrameLevel = true, SetFrameStrata = true,
    EnableMouse = true, SetMovable = true, RegisterForDrag = true, GetChildren = true, SetScript = true, HookScript = true }
local regions = setmetatable({}, { __mode = "k" })
local function newRegion(parent)
    local r = newMagic()
    owned[r] = true
    regions[r] = true
    rawset(r, "__parent", parent)
    return r
end
-- what is written in an edit box is read from it again
frameMethods.SetText = function(self, t) rawset(self, "__text", t ~= nil and tostring(t) or "") end
frameMethods.GetText = function(self) return self and rawget(self, "__text") or "" end -- (C_GossipInfo.GetText has no self)
frameMethods.CreateTexture = function(self) return newRegion(self) end
frameMethods.CreateMaskTexture = frameMethods.CreateTexture
frameMethods.CreateFontString = frameMethods.CreateTexture
-- Approximate font metrics for the layout check: text width = characters * GLYPH_W, wrapped at the width
-- set with SetWidth (anchored widths are not resolved here, as in game until the next layout pass).
local GLYPH_W, LINE_H = 6, 14
local function textLines(r)
    local t = rawget(r, "__text") or ""
    local w = rawget(r, "__w")
    if t == "" then return 0 end
    local n = 0
    for line in (t .. "\n"):gmatch("(.-)\n") do
        n = n + ((rawget(r, "__wrap") and w and w > 0) and math.max(1, math.ceil(#line * GLYPH_W / w)) or 1)
    end
    return n
end
local ATLASES -- the names of the game's atlas pieces, with the reference tables at hand (VUI_REF)
do
    local at = os.getenv("VUI_REF")
    local file = at and io.open(("%s/db2/%s/UiTextureAtlasElement.csv"):format(at, arg and arg[2] or "retail"))
    if file then
        ATLASES = {}
        for line in file:lines() do ATLASES[(line:match("^([^,]+)") or ""):lower()] = true end
        file:close()
    end
end
local regionMethods = {
    GetParent = function(self) return rawget(self, "__parent") end,
    SetText = function(self, t) rawset(self, "__text", t ~= nil and tostring(t) or "") end,
    GetText = function(self) local t = rawget(self, "__text"); return t ~= "" and t or nil end, -- (nothing written: nil, as in the game)
    SetFormattedText = function(self, f, ...)
        local ok, t = pcall(string.format, tostring(f), ...)
        rawset(self, "__text", ok and t or tostring(f))
    end,
    SetWordWrap = function(self, v) rawset(self, "__wrap", v and true or false) end,
    GetStringHeight = function(self) return math.max(1, textLines(self)) * LINE_H end,
    GetUnboundedStringWidth = function(self) return #(rawget(self, "__text") or "") * GLYPH_W end,
    GetStringWidth = function(self)
        local u, w = #(rawget(self, "__text") or "") * GLYPH_W, rawget(self, "__w")
        return w and math.min(u, w) or u
    end,
    SetFont = function(_, _, size) -- (24 Dec: a text without a font has the size 0, and one of those stopped the whole Skins module)
        if type(size) ~= "number" or size <= 0 then error("FontString:SetFont(): Invalid font height (" .. tostring(size) .. "): height must be > 0", 2) end
        return true
    end,
    -- a picture that does not exist draws nothing in the game and says nothing about it
    SetTexture = function(_, file)
        if type(file) == "string" and not file:find("[\\/]") then error("SetTexture: '" .. file .. "' is not a file", 2) end
    end,
    SetAtlas = function(_, name)
        if type(name) == "string" and ATLASES and not ATLASES[name:lower()] then error("SetAtlas: the game has no '" .. name .. "'", 2) end
    end,
}
-- anchors, scales and parents are recorded for the geometry tests (tools/smoke/geometry.lua)
local Geo = dofile((arg and arg[1] or ".") .. "/tools/smoke/geometry.lua")
local function recordSize(self, w, h)
    if w then rawset(self, "__w", w) end
    if h then rawset(self, "__h", h) end
    Geo.Touch()
end
frameMethods.SetWidth = function(self, w) recordSize(self, w) end
frameMethods.SetHeight = function(self, h) recordSize(self, nil, h) end
frameMethods.SetSize = function(self, w, h) recordSize(self, w, h) end
frameMethods.GetWidth = function(self) return rawget(self, "__w") or defaults.GetWidth end
frameMethods.GetHeight = function(self) return rawget(self, "__h") or defaults.GetHeight end
frameMethods.GetSize = function(self) return self:GetWidth(), self:GetHeight() end
Geo.Install(frameMethods)
-- VUI_SHOT_OUT=<dir>: in-game-equivalent screenshots of the settings window (tools/smoke/shot.lua), then exit
local SHOT = os.getenv("VUI_SHOT_OUT")
local Shot = SHOT and dofile((arg and arg[1] or ".") .. "/tools/smoke/shot.lua")
if Shot then Shot.Install({ frameMethods = frameMethods, regionMethods = regionMethods, Geo = Geo, newRegion = newRegion }) end
local mt = {}
-- Methods the settings pages define on themselves: a call before the page defines one must fail as in the game
-- (the catch-all below used to hand back a callable stub; turn 31 shipped a page:Refresh() called too early)
local PAGE_METHODS = { BuildParts = true, Focus = true, FocusKey = true, MarkEditing = true, OnTab = true, Refresh = true,
    RefreshRows = true, SelectUnit = true, SetScopeGroup = true, SetTab = true, Targets = true, Units = true, Layout = true }
mt.__index = function(self, k)
    local real = rawget(self, "__real") -- a window of Blizzard's own (tools/smoke/blizzard.lua): what it does not have is nil
    if real then return real(self, k, defaults) end
    if PAGE_METHODS[k] then return nil end
    if regions[self] and FRAME_ONLY[k] then return nil end
    if regions[self] and regionMethods[k] then return regionMethods[k] end
    if frameMethods[k] then return frameMethods[k] end
    if owned[self] and type(k) == "string" and k:match("^[%l_]") then return nil end
    if type(k) == "string" and defaults[k] ~= nil or (type(k) == "string" and k:match("^Get") and defaults[k] == nil
        and rawget(defaults, k) == nil and false) then
        local v = defaults[k]
        return function() if type(v) == "table" then return unpack(v) end return v end
    end
    if type(k) == "string" and (k:match("^Is") or k:match("^Has") or k:match("^Can")) then
        return function() return false end
    end
    local child = newMagic()
    if owned[self] then owned[child] = true end
    rawset(self, k, child)
    return child
end
mt.__call = function(self)
    local o = newMagic()
    if owned[self] then owned[o] = true end
    return o
end
mt.__concat = function(a, b) return tostring(a) .. tostring(b) end
mt.__tostring = function() return "<stub>" end
mt.__unm = function() return 0 end
for _, op in ipairs({ "__add", "__sub", "__mul", "__div", "__mod", "__pow" }) do mt[op] = function() return 0 end end
mt.__lt = function() return false end
mt.__le = function() return false end
mt.__len = function() return 0 end
magic = setmetatable({}, mt)

-- VUI_JOURNEY=<stage>: one login of a made-up player (tools/smoke/journey.lua, driven by tools/journey.py), then exit
local JOURNEY = os.getenv("VUI_JOURNEY")
local Journey = JOURNEY and dofile((arg and arg[1] or ".") .. "/tools/smoke/journey.lua")

local function CreateFrame(kind, name, parent, template)
    local f = newMagic()
    owned[f] = true
    rawset(f, "__type", tostring(kind))
    if type(parent) == "table" then Geo.Adopt(f, parent) end
    if Journey then Journey.Created(f, name, template) end
    frames[#frames + 1] = f
    if name then _G[name] = f end
    return f
end

---------------------------------------------------------------- environment
-- Globals that must start out nil (libraries create them; SavedVariables start empty).
local NIL = { PhoenixUIDB = true, PhoenixUIBugsDB = true, PhoenixUIDevDB = true, PhoenixUISimDB = true, VortexUIDB = true, VortexUIBugsDB = true, Phoenix_UIDB = true, Phoenix_UIPerCharDB = true, BugGrabber = true,
    VortexUISimDB = true, VortexUISimResults = true }
local postCalls = {} -- TooltipDataProcessor.AddTooltipPostCall registrations
local env_cbor -- last payload given to the CBOR stub, so export -> decode round-trips
local env = setmetatable({}, { __index = function(t, k)
    local v = _G[k]
    if v ~= nil or NIL[k] then return v end
    v = newMagic(); rawset(t, k, v); return v
end })
-- (a stand-in for a frame of Blizzard's hangs on the screen, which hangs on nothing)
frameMethods.GetParent = function(self)
    local p = Geo.parent[self]
    if p or owned[self] or self == env.UIParent then return p end
    return env.UIParent
end
local function band(a, b)
    local r, bit = 0, 1
    while a > 0 and b > 0 do
        if a % 2 == 1 and b % 2 == 1 then r = r + bit end
        a, b, bit = math.floor(a / 2), math.floor(b / 2), bit * 2
    end
    return r
end
local function bor(a, b)
    local r, bit = 0, 1
    while a > 0 or b > 0 do
        if a % 2 == 1 or b % 2 == 1 then r = r + bit end
        a, b, bit = math.floor(a / 2), math.floor(b / 2), bit * 2
    end
    return r
end
local api = {
    CreateFrame = CreateFrame,
    strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    tIndexOf = function(t, v) for i, have in ipairs(t) do if have == v then return i end end end,
    GetTimePreciseSec = function() return 0 end, -- (work takes no time here; a test about time brings a clock of its own)
    tContains = function(t, v) for _, have in ipairs(t) do if have == v then return true end end return false end,
    CopyTable = function(t)
        local function copy(v)
            if type(v) ~= "table" then return v end
            local out = {}
            for k, val in pairs(v) do out[k] = copy(val) end
            return out
        end
        return copy(t)
    end,
    strmatch = string.match, strfind = string.find, strsub = string.sub, strlen = string.len,
    strlower = string.lower, strupper = string.upper, strrep = string.rep, gsub = string.gsub,
    strsplit = function(sep, s)
        local out = {}
        for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = part end
        return unpack(out)
    end,
    tinsert = table.insert, tremove = table.remove, format = string.format,
    -- a hook on an object runs after its method, its own or an inherited one, as in the game; hooks on global functions are ignored
    hooksecurefunc = function(t, name, fn)
        if type(t) == "table" and type(name) == "string" and type(t[name]) == "function" then
            local orig = t[name]
            rawset(t, name, function(...) local r = { orig(...) }; fn(...); return unpack(r) end)
        end
    end,
    -- a file of the game's has an ID, and a texture tells that and no path
    GetFileIDFromPath = (function()
        local ids, last = {}, 800000000
        return function(path)
            path = tostring(path):lower():gsub("/", "\\")
            if not ids[path] then last = last + 1; ids[path] = last end
            return ids[path]
        end
    end)(),
    bit = { band = band, bor = bor },
    NUM_CONTAINER_FRAMES = 6, TIMEMANAGER_AM = "AM", TIMEMANAGER_PM = "PM",
    NUM_BAG_SLOTS = 4, NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5, BACKPACK_CONTAINER = 0, INVSLOT_HEAD = 1, INVSLOT_LAST_EQUIPPED = 19,
    -- WoW's xpcall forwards extra arguments (Lua 5.1's does not).
    xpcall = function(fn, handler, ...)
        local args, n = { ... }, select("#", ...)
        return xpcall(function() return fn(unpack(args, 1, n)) end, handler)
    end,
    issecretvalue = function() return false end, canaccessvalue = function() return true end,
    TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) postCalls[#postCalls + 1] = fn end },
    issecure = function() return false end, InCombatLockdown = function() return false end,
    IsInRaid = function() return false end, GetNumGroupMembers = function() return 0 end, GetNumSubgroupMembers = function() return 0 end,
    AbbreviateNumbers = function(v) -- client: 2.4M / 988K; secret-aware there, plain here
        v = tonumber(v) or 0
        if v >= 1e6 then return ("%.1fM"):format(v / 1e6) elseif v >= 1e3 then return ("%.0fK"):format(v / 1e3) end
        return tostring(math.floor(v))
    end,
    AbbreviateLargeNumbers = function(v) -- the same, rounded below a thousand
        v = tonumber(v) or 0
        if v >= 1e6 then return ("%.1fM"):format(v / 1e6) elseif v >= 1e3 then return ("%.0fK"):format(v / 1e3) end
        return tostring(math.floor(v))
    end,
    GetLocale = function() return "enUS" end, GetTime = function() return os.clock() end,
    GetBuildInfo = RETAIL and function() return "12.1.7", "71263", "Dec 2026", 120107 end
        or function() return "1.60.1", "71139", "Nov 2026", 16001 end,
    UnitName = function() return "Tester", "Realm" end, GetRealmName = function() return "Realm" end,
    GetNormalizedRealmName = function() return "Realm" end,
    BreakUpLargeNumbers = function(n) return tostring(n) end,
    UnitClass = function() return "Mage", "MAGE", 8 end, UnitLevel = function() return 90 end,
    UnitThreatSituation = function() return nil end,
    UnitGUID = function() return "Player-1-0001" end, UnitRace = function() return "Human", "Human" end,
    GetMoney = function() return 12345678 end, GetFramerate = function() return 60 end,
    GetNetStats = function() return 0, 0, 20, 30 end, GetServerTime = function() return os.time() end,
    date = os.date, time = os.time,
    debugstack = function() return "[Interface/AddOns/Vortex_UI/Core/Test.lua]:1: in function <x>\n[C]: ?" end,
    debuglocals = function() return "x = 1" end,
    GetCallstackHeight = function() return 6 end, GetErrorCallstackHeight = function() return 3 end,
    -- a real handler chain: Core/Errors.lua must keep calling the one it replaced
    geterrorhandler = function() return errorHandler end,
    seterrorhandler = function(fn) errorHandler = fn end,
    C_InstanceEncounter = { IsEncounterInProgress = function() return false end },
    securecallfunction = function(fn, ...) return fn(...) end,
    CreateColor = function(r, g, b, a)
        return { r = r, g = g, b = b, a = a, GetRGB = function() return r, g, b end,
                 GetRGBA = function() return r, g, b, a end }
    end,
    NORMAL_FONT_COLOR = { r = 1, g = .82, b = 0, GetRGB = function() return 1, .82, 0 end },
    CopyTable = function(t) local o = {} for k, v in pairs(t) do o[k] = v end return o end,
    RegisterNewSlashCommand = function(fn, ...) for _, cmd in ipairs({ ... }) do slashes[cmd] = fn end end,
    -- (as the game does it: the whole number of pixels nearest to n UI UNITS, so 0 on a very small frame. Not for lines.)
    PixelUtil = { ConvertPixelsToUIForRegion = function(n, o)
                      local s = o:GetEffectiveScale()
                      return math.floor(n * s / (768 / 2160) + 0.5) * (768 / 2160) / s
                  end, SetPoint = function() end,
                  GetPixelToUIUnitFactor = function() return 768 / 2160 end, -- 4K panel
                  SetSize = function() end, SetWidth = function() end, SetHeight = function() end },
    C_AddOns = { GetAddOnMetadata = function() return "@project-version@" end, IsAddOnLoaded = function() return false end },
    C_Timer = { After = function() end, NewTicker = function() return { Cancel = function() end } end,
                NewTimer = function() return { Cancel = function() end } end },
    C_CVar = { GetCVar = function() return "1" end, GetCVarBool = function() return true end, SetCVar = function() end,
               GetCVarBitfield = function() return false end, SetCVarBitfield = function() end },
    -- encounter timeline / warnings (12.x): no events unless a test adds them
    -- (Forever: the APIs exist but the game's timeline and warnings are off, IsFeatureAvailable says so)
    C_EncounterTimeline = { IsFeatureAvailable = function() return RETAIL end,
        GetEventList = function() return {} end, AddEditModeEvents = function() return 30 end,
        CancelEditModeEvents = function() end, GetEventInfo = function() return nil end,
        GetEventState = function() return 0 end, GetEventTimeRemaining = function() return 5 end,
        GetEventTrack = function() return 1 end, IsEventBlocked = function() return false end },
    C_EncounterWarnings = { IsFeatureAvailable = function() return RETAIL end, PlaySound = function() end,
        GetEditModeWarningInfo = function(sev)
        return { text = "Sample %s", casterName = "Boss", targetName = "You", iconFileID = 1, severity = sev, duration = 4 }
    end },
    C_PartyInfo = { DoCountdown = function() return true end },
    C_Secrets = { ShouldAurasBeSecret = function() return false end, ShouldSpellAuraBeSecret = function() return false end },
    -- IsSpecSelectionEnabled is Forever-only; the stub Forever character's class has spec choice switched off
    C_SpecializationInfo = { GetSpecialization = function() return 1 end,
        IsSpecSelectionEnabled = not RETAIL and function() return false end or nil,
        GetNumSpecializationsForClassID = function() return 3 end,
        GetSpecializationInfo = function(i) return i, "Spec" .. i, "", 0 end },
    C_EncodingUtil = { SerializeCBOR = function(t) env_cbor = t; return "x" end, CompressString = function(s) return s end,
        EncodeBase64 = function(s) return s end, DecodeBase64 = function(s) return s end,
        DecompressString = function(s) return s end, DeserializeCBOR = function() return env_cbor end },
    RAID_CLASS_COLORS = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1, colorStr = "ffffffff" } end }),
    LEVEL = "Level", GetGuildInfo = function() return nil end,
    C_MerchantFrame = { GetNumJunkItems = function() return 0 end, SellAllJunkItems = function() end },
    CanMerchantRepair = function() return false end, GetRepairAllCost = function() return 0, false end,
    GetInventoryItemID = function() return nil end, GetInventoryItemLink = function() return nil end, -- (an empty slot)
    C_Container = { GetContainerNumSlots = function() return 0 end, GetContainerItemInfo = function() return nil end,
        GetContainerNumFreeSlots = function() return 0 end, GetBackpackSellJunkDisabled = function() return false end,
        GetBagSlotFlag = function() return false end },
    STANDARD_TEXT_FONT = "font", UNIT_NAME_FONT = "font", DAMAGE_TEXT_FONT = "font",
    READY_CHECK_READY_ATLAS = "UI-LFG-ReadyMark", READY_CHECK_NOT_READY_ATLAS = "UI-LFG-DeclineMark", READY_CHECK_WAITING_ATLAS = "UI-LFG-PendingMark",
    UISpecialFrames = {}, SlashCmdList = {},
    Settings = { RegisterCanvasLayoutCategory = function() return { GetID = function() return 1 end } end,
                 RegisterAddOnCategory = function() end, OpenToCategory = function() end },
    -- (an enum that is not here answers 0 to every name)
    Enum = setmetatable({
        ItemClass = { Consumable = 0, Container = 1, Weapon = 2, Gem = 3, Armor = 4, Reagent = 5, Tradegoods = 7, ItemEnhancement = 8, Recipe = 9,
            Questitem = 12, Key = 13, Miscellaneous = 15, Glyph = 16, Battlepet = 17, WoWToken = 18, Profession = 19 },
        BagIndex = { Accountbanktab = -3, Characterbanktab = -2, Keyring = -1, Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5,
            CharacterBankTab_1 = 6, AccountBankTab_1 = 15 },
        BagSlotFlags = { DisableAutoSort = 1, ClassEquipment = 2, ClassConsumables = 4, ClassProfessionGoods = 8, ClassJunk = 16, ClassQuestItems = 32,
            ExcludeJunkSell = 64, ClassReagents = 128, ExpansionCurrent = 256, ExpansionLegacy = 512 },
    }, { __index = function() return setmetatable({}, { __index = function() return 0 end }) end }),
    Constants = { EditModeConsts = { EditModeMaxLayoutsPerType = 5 } },
}
for k, v in pairs(api) do rawset(env, k, v) end
-- the game menu as Blizzard_GameMenu makes it: its rows come from a pool and are made anew every time it opens
do
    local menu, used = CreateFrame("Frame", "GameMenuFrame"), {}
    menu.buttonPool = { EnumerateActive = function() return next, used end }
    function menu:AddSection() self.gap = true end
    function menu:AddButton(text, fn)
        local b = CreateFrame("Button", nil, self)
        b:SetText(text); b:SetScript("OnClick", fn)
        b.layoutIndex, b.gap, self.gap = #self.rows + 1, self.gap, nil
        self.rows[b.layoutIndex], used[b] = b, true
        return b
    end
    function menu:InitButtons()
        self.rows, self.gap = {}, nil
        for b in pairs(used) do used[b] = nil end
        self:AddButton("Options", function() end)
        self:AddSection()
        self:AddButton("Return to Game", function() end)
    end
    rawset(env, "GameMenuFrame", menu)
end
env._G = env
rawset(env, "getfenv", function(n) if n == 0 then return env end return getfenv(n) end)
rawset(env, "VortexUIDB", nil)

if Journey then Journey.Install({ env = env, frameMethods = frameMethods, Geo = Geo, owned = owned, errors = errors, retail = RETAIL }) end

---------------------------------------------------------------- fake embedded libraries
local libs = {
    ["LibSharedMedia-3.0"] = {
        LOCALE_BIT_western = 1, LOCALE_BIT_ruRU = 2, media = {},
        Register = function(self, kind, name, file)
            self.media[kind] = self.media[kind] or {}; self.media[kind][name] = file; return true
        end,
        Fetch = function(self, kind, name) return self.media[kind] and self.media[kind][name] end,
        List = function(self, kind)
            local out = {}
            for name in pairs(self.media[kind] or {}) do out[#out + 1] = name end
            table.sort(out); return out
        end,
        HashTable = function(self, kind) return self.media[kind] or {} end,
        RegisterCallback = function() end,
    },
    LibEditMode = {
        callbacks = {},
        added = 0,
        AddFrame = function(self) self.added = self.added + 1 end, AddFrameSettings = function() end,
        RegisterCallback = function(self, event, fn)
            self.callbacks[event] = self.callbacks[event] or {}
            table.insert(self.callbacks[event], fn)
        end,
        GetActiveLayoutName = function() return "Modern" end, IsInEditMode = function() return false end,
        SettingType = setmetatable({}, { __index = function(_, k) return k end }),
    },
}
rawset(env, "LibStub", setmetatable({}, { __call = function(_, name, silent)
    if silent then return libs[name] end -- optional libraries embedded by other addons
    return assert(libs[name], "unknown library " .. tostring(name))
end }))

---------------------------------------------------------------- loader
local ns, loaded = {}, 0
local function run(path)
    local chunk, err = loadfile(ROOT .. "/" .. path)
    if not chunk then errors[#errors + 1] = err; return end
    setfenv(chunk, env)
    local ok, e = pcall(chunk, NAME, path:match("^Libs/") and nil or ns)
    if not ok then errors[#errors + 1] = path .. ": " .. tostring(e) end
    loaded = loaded + 1
end

local function readAll(path)
    local f = assert(io.open(ROOT .. "/" .. path, "r"))
    local s = f:read("*a"); f:close(); return s
end

local function walkXml(path)
    local dir = path:match("^(.*)/") or ""
    local text = readAll(path):gsub("<!%-%-.-%-%->", "")
    for tag, file in text:gmatch("<(%a+)%s+file=[\"']([^\"']+)[\"']") do
        local p = (dir ~= "" and dir .. "/" or "") .. file:gsub("\\", "/")
        if p:match("^Libs/") then -- replaced by the fakes above
        elseif tag == "Include" or p:match("%.xml$") then walkXml(p) else run(p) end
    end
end

for line in readAll("Vortex_UI" .. TOC_SUFFIX .. ".toc"):gmatch("[^\r\n]+") do
    if not line:match("^%s*#") and line:match("%S") then
        local p = line:gsub("\\", "/"):gsub("%s+$", "")
        if p:match("^Libs/") then -- replaced by the fakes above
        elseif p:match("%.xml$") then walkXml(p) else run(p) end
    end
end

-- Vortex_UI_Options (settings) and Vortex_UI_Data (quest data): load-on-demand addons, loaded the way the
-- client does it (each its own private table, files run in TOC order) when Vortex_UI calls C_AddOns.LoadAddOn.
local OPTIONS = "Vortex_UI_Options"
local LOD = { Vortex_UI_Options = 0, Vortex_UI_Data = 0, Phoenix_UI = 0 }
-- What the game saved for Phoenix_UI, there from the moment that addon is loaded. VUI_OLD_SV=<file>: a player's own.
local OLD_SAVED = os.getenv("VUI_OLD_SV") and assert(loadfile(os.getenv("VUI_OLD_SV")))
-- plugin folders (Core/Plugins.lua); VUI_NOPLUGINS=1 boots Vortex_UI as if none were installed
local NOPLUGINS = os.getenv("VUI_NOPLUGINS") == "1"
for _, p in ipairs(ns.Plugins and ns.Plugins.list or {}) do
    -- (a plugin that is a retail feature as a whole is not installed on WoW Forever: tools/gen_tocs.py)
    local toc = not NOPLUGINS and io.open(ROOT .. "/" .. p.addon .. "/" .. p.addon .. TOC_SUFFIX .. ".toc")
    if toc then toc:close(); LOD[p.addon] = 0 end
end
local function loadLod(addon)
    LOD[addon] = LOD[addon] + 1
    local private = {}
    if addon == "Phoenix_UI" and OLD_SAVED then setfenv(OLD_SAVED, env)() end
    for line in readAll(addon .. "/" .. addon .. TOC_SUFFIX .. ".toc"):gmatch("[^\r\n]+") do
        if not line:match("^%s*#") and line:match("%S") then
            local path = addon .. "/" .. line:gsub("\\", "/"):gsub("%s+$", "")
            local chunk, err = loadfile(ROOT .. "/" .. path)
            if not chunk then errors[#errors + 1] = err else
                setfenv(chunk, env)
                local ok, e = pcall(chunk, addon, private)
                if not ok then errors[#errors + 1] = path .. ": " .. tostring(e) end
                loaded = loaded + 1
            end
        end
    end
    return true
end
env.C_AddOns.LoadAddOn = function(name)
    if not LOD[name] then return false, "MISSING" end
    if LOD[name] > 0 then return true end
    return loadLod(name)
end
env.C_AddOns.DoesAddOnExist = function(name) return LOD[name] ~= nil end
env.C_AddOns.EnableAddOn = function() end
env.C_AddOns.IsAddOnLoaded = function(name) return LOD[name] ~= nil and LOD[name] > 0 end

-- VUI_SV=<file>: boot with a player's real SavedVariables (Vortex_UI.lua from WTF), to reproduce what only their
-- settings show
if os.getenv("VUI_SV") then
    local chunk = assert(loadfile(os.getenv("VUI_SV")))
    setfenv(chunk, env)
    chunk()
end
---------------------------------------------------------------- boot + exercise
local function fire(event, ...)
    for _, f in ipairs(frames) do
        local s = scripts[f] and scripts[f].OnEvent
        if s and f.__events and f.__events[event] then
            local ok, e = pcall(s, f, event, ...)
            if not ok then errors[#errors + 1] = event .. ": " .. tostring(e) end
        end
    end
end
local World = Shot and dofile(ROOT .. "/tools/smoke/world.lua")
if Shot then Shot.Before(env) end
if World then World.regionMethods = regionMethods; World.Before(env, frameMethods, CreateFrame, newMagic) end
-- tools/windows.py: Blizzard's shared window code is there before any addon, as in the game
local Blizzard = Shot and os.getenv("VUI_SHOT_BLIZZARD") and dofile(ROOT .. "/tools/smoke/blizzard.lua")
if Blizzard then Blizzard.Load({ ns = ns, env = env, Geo = Geo, regions = regions, regionMethods = regionMethods, frameMethods = frameMethods, scripts = scripts }) end
fire("ADDON_LOADED", NAME)
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD", true, false)
if Shot then
    Shot.Run({ errors = errors, World = World, Blizzard = Blizzard, fire = fire, frameMethods = frameMethods, regionMethods = regionMethods, ns = ns, Geo = Geo, frames = frames, regions = regions, scripts = scripts, env = env, slashes = slashes, out = SHOT })
    local said = {}
    for _, e in ipairs(errors) do if not said[e] then said[e] = true; print("  error: " .. e) end end
    if not Shot.Watch then os.exit(#errors == 0 and 0 or 1) end -- VUI_SHOT_WINDOWS: on to the tests that open Vortex's own windows
end

if Journey then
    Journey.Run(JOURNEY, { ns = ns, fire = fire, slashes = slashes, scripts = scripts, frames = frames, libs = libs })
    print(("journey %s: %d files loaded, %d errors"):format(JOURNEY, loaded, #errors))
    for _, e in ipairs(errors) do print("  " .. e) end
    os.exit(#errors == 0 and 0 or 1)
end

-- Core alone (no plugin folders): every plugin is a placeholder, and every page and the plugin manager still open.
if NOPLUGINS then
    local function chk(label, fn, ...)
        local ok, e = pcall(fn, ...)
        if not ok then errors[#errors + 1] = label .. ": " .. tostring(e) end
    end
    chk("core alone", function()
        for _, p in ipairs(ns.Plugins.list) do
            local m = ns.modules[p.key]
            assert(m and m.placeholder and not m:IsEnabled(), p.key .. " is not a placeholder")
            assert(ns.Plugins:State(p) == "missing", p.key .. " should read Not installed")
        end
        slashes.vui("")
        for _, key in ipairs({ "home", "plugins", "profiles", "about" }) do ns.Config:Show(key) end
        for _, m in ipairs(ns.moduleList) do ns.Config:Show(m.key) end
        ns:SetModuleEnabled("DamageMeter", true) -- missing folder: stays a placeholder, no error
        assert(ns.modules.DamageMeter.placeholder, "a missing plugin turned into a module")
    end)
    print(("smoke (core alone): %d files loaded, %d modules, %d errors"):format(loaded, #ns.moduleList, #errors))
    for _, e in ipairs(errors) do print("  " .. e) end
    os.exit(#errors == 0 and 0 or 1)
end

-- VUI_ONLY=<text>: run only the tests whose label contains it (quick iteration; check_flavors runs them all)
local ONLY = os.getenv("VUI_ONLY")
-- VUI_TIMES=1: write the seconds each test took to stderr (sort -rn finds the slow ones)
local TIMES = os.getenv("VUI_TIMES")
-- VUI_PART=sets | layout | rest: tools/test.py runs the long write-back loop ("set <module>.<key>"), the slow layout
-- tests and everything else in three processes side by side. Unset: all of it in one go.
local PART = os.getenv("VUI_PART")
local LAYOUT_TESTS = { ["layout sets"] = true, ["setup cancel and resume"] = true, ["default layout"] = true, ["screen fit"] = true }
local function inPart(label)
    if not PART or PART == "" or label == "load on demand" then return true end
    local part = label:find("^set ") and "sets" or LAYOUT_TESTS[label] and "layout" or "rest"
    return part == PART
end
local function try(label, fn, ...)
    if ONLY and ONLY ~= "" and label ~= "load on demand" and not label:find(ONLY, 1, true) then return end
    if not inPart(label) then return end
    if Shot then
        if not label:find("^vortex .+ window$") then return end
        fn = Shot.Watch(label, fn)
    end
    local t0 = TIMES and os.clock()
    local ok, e = pcall(fn, ...)
    if TIMES then io.stderr:write(("%8.3f %s\n"):format(os.clock() - t0, label)) end
    if not ok then errors[#errors + 1] = label .. ": " .. tostring(e) end
end
-- Features that only exist on retail (ns.FEATURES): the Forever run checks they are gone instead ("flavor").
local function retailTry(label, fn, ...)
    if RETAIL then try(label, fn, ...) end
end
-- the settings window is not loaded at login; the first /vortex loads Vortex_UI_Options once
try("load on demand", function()
    assert(ns.Config and not ns.Config.loaded and LOD[OPTIONS] == 0, "Vortex_UI_Options loaded before it was asked for")
    assert(not ns.Previews and not next(ns.options), "option schemas or previews are in the main addon")
    slashes.vui("")
    assert(ns.Config.loaded and LOD[OPTIONS] == 1, "/vortex did not load Vortex_UI_Options")
    assert(ns.Config.frame:IsShown(), "the first /vortex after a login builds the window and closes it again")
    assert(rawget(env, "VortexUI_Bridge") == nil, "the bridge global outlived the load")
    assert(ns.options.NamePlates and ns.Previews, "options schemas did not register into the main namespace")
    ns.Config:Toggle()
    assert(LOD[OPTIONS] == 1, "Vortex_UI_Options loaded twice")
end)
-- The window starts in the simple view; the tests look at every setting (the pictures too, unless VUI_SIMPLE is set).
if ns.Config and not os.getenv("VUI_SIMPLE") then ns.DB.sv.global.ui.simple = false end
-- A page makes the rows of a tab when it is opened. Most tests ask a page for any of its rows, so from here on every page shown is
-- opened on all its tabs first; "rows are made with their tab", the journey and the pictures open pages as a player does.
local lazyShow = ns.Config and ns.Config.Show
if lazyShow and not Shot then
    function ns.Config:Show(...)
        local page = lazyShow(self, ...)
        if page and type(rawget(page, "built")) == "table" then
            local new = 0
            for t = 1, #page.tabList do
                for _, row in ipairs(page:BuildTab(t) or {}) do row:Refresh(); new = new + 1 end
            end
            if new > 0 then page:Layout() end
        end
        return page
    end
end
if ns.Config then
    try("Config:Toggle", ns.Config.Toggle, ns.Config)
    for _, key in ipairs({ "home", "profiles", "about", "plugins" }) do try("page " .. key, ns.Config.Show, ns.Config, key) end
    for _, m in ipairs(ns.moduleList or {}) do try("page " .. m.key, ns.Config.Show, ns.Config, m.key) end
    for _, m in ipairs(ns.moduleList or {}) do
        try("toggle " .. m.key, ns.SetModuleEnabled, ns, m.key, false)
        try("toggle " .. m.key, ns.SetModuleEnabled, ns, m.key, true)
    end
end
if ns.Profiles then
    try("export", function()
        local s = ns.Profiles:Export()
        assert(type(s) == "string", "export returned " .. tostring(s))
    end)
end
-- write every option back with its current value (exercises OnSettingChanged/Refresh paths)
local function eachItem(list, fn, parent)
    for _, item in ipairs(list or {}) do
        fn(item, parent)
        eachItem(item.cog, fn, item)
    end
end
local function scopeUnits(list, m)
    for _, item in ipairs(list or {}) do
        if item.type == "scope" then
            local out = {}
            local vals = type(item.values) == "function" and item.values(m) or item.values
            for _, v in ipairs(vals) do out[#out + 1] = v.value end
            return out
        end
    end
    return { "player" }
end
for _, m in ipairs(ns.moduleList or {}) do
  -- a plugin this client lacks is a placeholder (Core/Plugins.lua): its options are never shown here
  for _, unit in ipairs(m.placeholder and {} or scopeUnits(ns.options[m.key], m)) do
    eachItem(ns.options[m.key], function(item, parent)
        local owner = (parent and parent.hidden) and parent or item
        local hiddenHere = owner.hidden and item.key and item.key:find("@", 1, true) and owner.hidden(m, unit)
        local key = item.key and not hiddenHere and item.key:gsub("@", unit)
        if key and not (item.get and item.set) then
            try("set " .. m.key .. "." .. key, function()
                local om = item.module and ns.modules[item.module] or m -- a row owned by another module (Config.RowOwner)
                local v = ns.DB:Get(om, key)
                assert(v ~= nil, "option " .. om.key .. "." .. key .. " has no default")
                ns.DB:Set(om, key, v)
            end)
        elseif item.get and item.set then
            try("set " .. m.key .. "." .. tostring(item.label), function() item.set(m, item.get(m)) end)
        end
        if item.disabled then try("disabled " .. m.key, item.disabled, m, unit) end
        if item.hidden then try("hidden " .. m.key, item.hidden, m, unit) end
    end)
  end
end
-- changing a setting must reuse what is there: a frame can never be freed in the game, so one made on every change
-- is a leak. Each module is refreshed twice to settle; a third refresh, and a setting written back, may make nothing.
try("refresh leaks no frames", function()
    local leaks = {}
    for _, m in ipairs(ns.moduleList or {}) do
        if not m.placeholder and m.db and m.db.enabled ~= false and m.Refresh then
            for _ = 1, 2 do pcall(m.Refresh, m) end
            local before = #frames
            pcall(m.Refresh, m)
            if #frames > before then leaks[#leaks + 1] = ("%s +%d per refresh"):format(m.key, #frames - before) end
        end
    end
    for _, key in ipairs({ "theme.reduceMotion", "theme.windowArt" }) do
        local g = ns.modules.General
        for _ = 1, 2 do ns.DB:Set(g, key, ns.DB:Get(g, key)) end
        local before = #frames
        ns.DB:Set(g, key, ns.DB:Get(g, key))
        if #frames > before then leaks[#leaks + 1] = ("General %s +%d"):format(key, #frames - before) end
    end
    for _, m in ipairs(ns.moduleList or {}) do
        ns.Config:Show(m.key)
        local before = #frames
        ns.Config:Show("home"); ns.Config:Show(m.key)
        if #frames > before then leaks[#leaks + 1] = ("page %s +%d per visit"):format(m.key, #frames - before) end
    end
    assert(#leaks == 0, "frames made again and again: " .. table.concat(leaks, "; "))
end)
-- profiles, theme and slash commands
try("profile new", function()
    assert(ns.DB:NewProfile("Smoke", ns.DB:GetProfileName()) ~= false)
    ns.DB:SetProfile("Smoke")
    assert(ns.DB:GetProfileName() == "Smoke", "profile switch failed")
    ns.DB:Set(ns.modules.General, "theme.preset", "frost")
    ns.DB:ResetProfile()
    ns.DB:SetProfile("Default")
    ns.DB:DeleteProfile("Smoke")
end)
-- 11.x settings: chat history and the Mythic+ panel land on their 2.0 keys
try("legacy import", function()
    rawset(env, "Phoenix_UIDB", { profiles = { Old = {
        chat = { history = { enabled = false, lines = 500 } },
        mythicplus = { enabled = true, showTimer = false, showObjectives = false, deathTracker = true, autoGossip = true },
    } } })
    local sv = { profiles = {}, profileKeys = {} }
    ns.Migrations.steps[1].run(sv)
    rawset(env, "Phoenix_UIDB", nil)
    local m = sv.profiles.Old.modules
    assert(m.Chat.keepHistory == false, "chat.history.enabled was not migrated")
    assert(m.MythicPlus.enabled == true and m.MythicPlus.timer == false, "mythicplus.enabled/showTimer were not migrated")
    assert(m.MythicPlus.timerForces == false and m.MythicPlus.timerBosses == false, "showObjectives was not migrated")
    assert(m.MythicPlus.timerDeaths == true and m.MythicPlus.autoGossip == nil, "deathTracker/autoGossip mapping is wrong")
end)
-- the settings of the time when the addon was called Phoenix UI: copied once, with their names inside made new
try("settings from Phoenix UI", function()
    assert(LOD.Phoenix_UI == 1, "a login without settings did not look for the old ones")
    local names = { "VortexUIDB", "VortexUIBugsDB", "VortexUIDevDB", "VortexUISimDB", "PhoenixUIDB", "PhoenixUIBugsDB" }
    local now = {}
    for _, n in ipairs(names) do now[n] = rawget(env, n); rawset(env, n, nil) end
    local old = { schema = 12, profileKeys = { ["A - B"] = "Mine" }, global = { shared = { Skins = { titleStyle = "phoenix" } } },
        profiles = { Mine = { modules = {
            UnitFrames = { mode = "blizzard", totems = { style = "phoenix" } },
            General = { theme = { preset = "phoenix", unitFont = "PhoenixFontBold", uiFont = "InterBold" } } },
            specs = { [270] = { General = { { path = { "theme", "preset" }, v = "phoenix" }, { path = { "x", "style" }, v = "phoenix" } } } } } } }
    rawset(env, "PhoenixUIDB", old)
    rawset(env, "PhoenixUIBugsDB", { installId = "0123456789abcdef", share = false })
    local ok, e = pcall(function()
        assert(ns.InheritSettings() == true, "the old settings were not taken")
        local sv = env.VortexUIDB
        assert(sv ~= old and sv.profiles.Mine ~= old.profiles.Mine, "the old table is used instead of a copy")
        assert(env.VortexUIBugsDB.share == false, "the choice not to send reports got lost")
        ns.Migrations:Run(sv)
        local m, steps = sv.profiles.Mine.modules, sv.profiles.Mine.specs[270].General
        assert(sv.schema == ns.C.SCHEMA and m.UnitFrames.mode == "blizzard" and m.UnitFrames.totems.style == "vortex")
        assert(m.General.theme.preset == "phoenix", "the Phoenix colours somebody picked are gone")
        assert(m.General.theme.unitFont == "VortexFontBold" and m.General.theme.uiFont == "InterBold", "fonts")
        assert(steps[1].v == "phoenix" and steps[2].v == "vortex", "the steps of a specialization")
        assert(sv.global.shared.Skins.titleStyle == "vortex", "shared settings")
        assert(old.profiles.Mine.modules.UnitFrames.totems.style == "phoenix" and old.schema == 12, "the old file was changed")
        assert(ns.InheritSettings() == false, "taken twice")
    end)
    for _, n in ipairs(names) do rawset(env, n, now[n]) end
    assert(ok, e)
    assert(slashes.vortex and slashes.vui == slashes.vortex and slashes.pui == slashes.vortex, "a command is missing")
end)
-- colour values are keyed { r, g, b } end to end: swatch -> saved setting -> theme
try("colour round-trip", function()
    local swatch = ns.Widgets:ColorSwatch(env.CreateFrame("Frame"))
    swatch:SetValue({ r = 0.2, g = 0.4, b = 0.6 })
    local v = swatch:GetValue()
    assert(v.r == 0.2 and v.g == 0.4 and v.b == 0.6, "swatch lost a channel")
    local general = ns.modules.General
    ns.DB:Set(general, "theme.custom", v)
    ns.DB:Set(general, "theme.preset", "custom")
    local r, g, b = ns.Theme:Color("accent.primary")
    assert(r == 0.2 and g == 0.4 and b == 0.6, ("custom accent is %s %s %s"):format(tostring(r), tostring(g), tostring(b)))
    ns.DB:Set(general, "theme.preset", "vortex")
end)
for _, msg in ipairs({ "", "", "profile", "profile Default", "debug", "debug", "general", "nonsense", "reset", "help", "?", "bags", "minimap" }) do
    try("/vortex " .. msg, slashes.vui or error, msg)
end
-- error catcher: the stored shape must match the uploader contract (docs/BUG_REPORTS.md)
try("bugs contract", function()
    local E, db = ns.Errors, env.VortexUIBugsDB
    assert(type(db) == "table" and db.schema == 1, "VortexUIBugsDB missing or wrong schema")
    assert(type(db.installId) == "string" and db.installId:match("^%x+$") and #db.installId == 16, "bad installId")
    assert(db.session == 1, "session should start at 1, got " .. tostring(db.session))
    local before = #errors
    env.geterrorhandler()("Interface/AddOns/Foo/Foo.lua:12: attempt to index a nil value")
    assert(#errors == before + 1, "the handler must chain to the previous one")
    errors[#errors] = nil
    env.geterrorhandler()("Interface/AddOns/Foo/Foo.lua:99: attempt to index a nil value")
    errors[#errors] = nil
    local r = db.reports[#db.reports]
    assert(#db.reports == 1 and r.count == 2, "same error on another line should dedupe to count 2")
    assert(r.kind == "error" and r.source == "Foo" and r.uploaded == false, "bad kind/source/uploaded")
    assert(r.id == ("%s-%d-%d"):format(db.installId, db.session, 1), "bad id " .. tostring(r.id))
    assert(r.hash:match("^%x+$") and #r.hash == 16, "hash must be 16 hex")
    assert(r.interface and r.build and r.locale and r.addonVersion and r.firstSeen and r.lastSeen, "missing field")
    assert(r.stack ~= "" and r.locals == "x = 1", "stack/locals not captured")
    assert(r.flavor == ns.flavor and type(r.zone) == "string" and r.combat == false, "missing flavor/zone/combat")
    try("/vortex bugs count", slashes.vui, "bugs count")
    fire("ADDON_ACTION_BLOCKED", "Bar", "CastSpellByName")
    r = db.reports[#db.reports]
    assert(r.kind == "taint" and r.source == "Bar", "blocked action not recorded")
    fire("LUA_WARNING", "Interface/AddOns/Baz/Baz.lua:3: deprecated")
    assert(db.reports[#db.reports].kind == "warning", "warning not recorded")
    assert(E.Hash("a.lua:1: x", "") == E.Hash("a.lua:2: x", ""), "hash must ignore line numbers")
    assert(E.Source("Interface/AddOns/Blizzard_UIPanels/x.lua:1: y") == "Blizzard", "Blizzard source")
    assert(E.Source("Interface/AddOns/Vortex_UI_Options/Config/Window.lua:118: y") == "Vortex_UI", "a plugin folder is Vortex")
    assert(E.Source("Interface/AddOns/Vortex_UI/x.lua:1: y") == "Vortex_UI", "own source")
    local cap = E.cap
    E.cap = 5
    for i = 1, 8 do E:Record("error", "cap test " .. string.rep("z", i)) end
    assert(#db.reports == 5, "cap not applied: " .. #db.reports)
    local long = E:Record("error", string.rep("m", 5000), string.rep("s\n", 5000))
    assert(#long.message < 2100 and #long.stack < 6100, "string caps not applied")
    E.cap = cap
    local bugs = ns.modules.Bugs
    bugs:OpenViewer()
    local v = bugs:GetViewer()
    v:Select(2)
    assert(#v.header.session:GetItems() >= 3, "session menu")
    v.header.source.onChange(v.header.source, "all")
    local sources = v.header.source:GetItems()
    assert(sources[1].value == "all" and #sources >= 2, "addon menu lists the sources")
    -- open both menus so every item icon is requested (unknown glyph names fail the run)
    E:Record("error", "Interface/AddOns/Blizzard_UIPanels/x.lua:1: y")
    for _, d in ipairs({ v.header.session, v.header.source }) do d:GetScript("OnClick")(d); ns.Widgets.HideDropdownList() end
    local newest = db.reports[#db.reports]
    v.header.source.onChange(v.header.source, newest.source)
    v.detail.mark.onClick(v.detail.mark)
    assert(newest.reported == true, "viewer: mark as reported")
    local n = #db.reports
    v.detail.delete.onClick(v.detail.delete)
    assert(#db.reports == n - 1, "viewer: delete")
    v.header.source.onChange(v.header.source, "all")
    ns.Events:Fire("VUI_BUG", db.reports[1], true)
    E:Clear("all")
    assert(#db.reports == 0, "clear all failed")
end)
-- BugGrabber 12.x owns the handler and announces captures through EventRegistry; Vortex must import what it
-- caught before we loaded, count every announcement once and keep kinds apart. (In game, the 2.0 build listened
-- for the CallbackHandler event that BugGrabber 12.x no longer has, so VortexUIBugsDB stayed empty.)
try("bugs buggrabber", function()
    local saved = { BugGrabber = rawget(env, "BugGrabber"), EventRegistry = rawget(env, "EventRegistry"),
        VortexUIBugsDB = rawget(env, "VortexUIBugsDB") }
    local callbacks = {}
    rawset(env, "EventRegistry", {
        RegisterCallback = function(_, event, fn, owner) callbacks[event] = function(...) return fn(owner, ...) end end,
        UnregisterCallback = function() end, TriggerEvent = function() end,
    })
    local early = { message = "Interface/AddOns/Early/Early.lua:5: attempt to index a nil value", session = 7, counter = 9,
        stack = "[Interface/AddOns/Early/Early.lua]:5: in main chunk", locals = "debuglocals() returned secrets." }
    local old = { message = "Interface/AddOns/Old/Old.lua:1: from yesterday", session = 6, counter = 1 }
    local db = { old, early }
    local addon = {}
    function addon:GetDB() return db end
    function addon:GetSessionId() return 7 end
    function addon:GetErrorByID(id) for _, e in ipairs(db) do if tostring(e) == id then return e end end end
    rawset(env, "BugGrabber", setmetatable({}, { __index = addon, __newindex = function() end, __metatable = false }))
    rawset(env, "VortexUIBugsDB", nil)
    local ns2 = setmetatable({}, { __index = ns })
    local chunk = assert(loadfile(ROOT .. "/Core/Errors.lua"))
    setfenv(chunk, env)
    chunk("Vortex_UI", ns2)
    local E = ns2.Errors
    assert(E.mode == "buggrabber" and E:GetMode() == "buggrabber", "BugGrabber not detected")
    assert(callbacks["BugGrabber.BugGrabbed"], "not subscribed to BugGrabber.BugGrabbed (EventRegistry)")
    E:Open(true)
    local reports = env.VortexUIBugsDB.reports
    assert(#reports == 1 and reports[1].source == "Early" and reports[1].count == 1 and E.imported == 1,
        "this session's BugGrabber errors were not imported (" .. #reports .. ")")
    assert(reports[1].locals == "debuglocals() returned secrets.", "BugGrabber's secret placeholder must be kept as text")
    -- a repeat of a known error, then a new error, a warning and a blocked action, each announced once
    local announce = callbacks["BugGrabber.BugGrabbed"]
    announce(tostring(early))
    assert(#reports == 1 and reports[1].count == 2, "a repeat must count, not add a report")
    local new = { message = "Interface/AddOns/New/New.lua:2: boom", session = 7, counter = 1 }
    local warn = { message = "LUA_WARNING: Interface/AddOns/Warn/Warn.lua:1: deprecated", session = 7, counter = 1 }
    local taint = { message = "[ADDON_ACTION_BLOCKED] AddOn 'Bar' tried to call the protected function 'CastSpellByName'.",
        session = 7, counter = 1 }
    for _, e in ipairs({ new, warn, taint }) do db[#db + 1] = e; announce(tostring(e)) end
    assert(#reports == 4, "new BugGrabber errors were not recorded (" .. #reports .. ")")
    assert(reports[2].kind == "error" and reports[2].source == "New", "error kind/source")
    assert(reports[3].kind == "warning" and not reports[3].message:find("LUA_WARNING", 1, true), "warning kind")
    assert(reports[4].kind == "taint", "blocked-action kind")
    announce("table: nothing") -- unknown id: ignored
    -- scope "vortex": other addons' errors are skipped, ours kept
    E:SetScope("vortex")
    local mine = { message = "Interface/AddOns/Vortex_UI/Core/X.lua:1: ours", session = 7, counter = 1 }
    local theirs = { message = "Interface/AddOns/Other/O.lua:1: theirs", session = 7, counter = 1 }
    db[#db + 1] = mine; announce(tostring(mine))
    db[#db + 1] = theirs; announce(tostring(theirs))
    assert(#reports == 5 and reports[5].source == "Vortex_UI", "the Vortex-only scope let another addon through")
    E:SetScope("all")
    -- viewer actions on the core: delete, mark, sessions
    E:SetReported(reports[2], true)
    assert(reports[2].reported == true, "mark as reported")
    local victim = reports[3]
    E:Delete(victim)
    assert(#reports == 4 and reports[3] ~= victim, "delete")
    assert(#E:Sessions() == 1 and E:Sessions()[1].count == 4, "sessions summary")
    for _, k in ipairs({ "BugGrabber", "EventRegistry", "VortexUIBugsDB" }) do rawset(env, k, saved[k]) end
end)
-- without BugGrabber, errors Blizzard's handler kept before Vortex loaded are taken over once
try("bugs early errors", function()
    local E, db = ns.Errors, env.VortexUIBugsDB
    local saved = rawget(env, "ScriptErrorsFrame")
    rawset(env, "ScriptErrorsFrame", { errorData = {
        { message = "Interface/AddOns/Zed/Zed.lua:3: early", stack = "[Interface/AddOns/Zed/Zed.lua]:3: in main chunk",
          locals = "", count = 3, messageType = 0 },
        { message = "Interface/AddOns/Zed/Zed.lua:9: old api", stack = "", locals = "", count = 1, messageType = 1 },
    } })
    local before, imported = #db.reports, E.imported
    E.ImportBlizzard()
    rawset(env, "ScriptErrorsFrame", saved)
    assert(#db.reports == before + 2 and E.imported == imported + 2, "Blizzard's early errors were not imported")
    local r = db.reports[before + 1]
    assert(r.source == "Zed" and r.count == 3 and r.kind == "error", "early error fields")
    assert(db.reports[before + 2].kind == "warning", "early warning kind")
    assert(E:OwnsHandler() and ns.modules.Bugs:CaptureState() == "handler", "capture state should be handler")
    E:Clear("all")
end)
-- "Send error reports to the author": account-wide in VortexUIBugsDB, on by default, one notice, slash + option
try("bugs share", function()
    local E, db, bugs = ns.Errors, env.VortexUIBugsDB, ns.modules.Bugs
    assert(db.share == true and E:GetShare(), "share must default to true")
    assert(db.shareNotice == true and not E:TakeShareNotice(), "the share notice must show exactly once")
    bugs:OnSlash("share off")
    assert(db.share == false and not E:GetShare(), "/vortex bugs share off")
    bugs:OnSlash("share")
    assert(db.share == true, "/vortex bugs share toggles back on")
    bugs:OnSlash("share maybe")
    assert(db.share == true, "an unknown argument must not change the setting")
    local row
    for _, item in ipairs(ns.options.Bugs) do if item.label == "BUGS_SHARE" then row = item end end
    assert(row and row.type == "toggle" and row.icon and row.get() == true, "share toggle row")
    row.set(bugs, false)
    assert(db.share == false and row.get() == false, "the option row writes VortexUIBugsDB.share")
    row.set(bugs, true)
    db.share = nil -- an install from before the setting: missing means on
    assert(E:GetShare(), "a missing flag reads as on")
    db.share = true
end)
-- privacy: what is stored (and so what the uploader can send) carries no identity
try("bugs scrub", function()
    local E, db = ns.Errors, env.VortexUIBugsDB
    E.ResetIdentity()
    local s = E.Scrub("Tester-Realm hit Player-1-0001ABCD; Vortex#21345 at C:\\Users\\Vorte\\WTF\\Account\\ACC123\\x.lua; Testers stays")
    assert(not s:find("Tester%-") and not s:find("Realm") and s:find("<player>%-<player>"), "name/realm not scrubbed: " .. s)
    assert(s:find("Player%-<guid>") and s:find("<battletag>") and s:find("Users\\<user>") and s:find("Account\\<account>"),
        "guid/battletag/paths not scrubbed: " .. s)
    assert(s:find("Testers stays", 1, true), "only whole-word names are scrubbed: " .. s)
    local l = E.Scrub('unit = "player"\nmsg = "hello there, how are you"\n  name = "Tester"\nn = 4', true)
    assert(l:find('unit = "player"', 1, true) and l:find('msg = "<text, 24 bytes>"', 1, true)
        and l:find('name = "<player>"', 1, true) and l:find("n = 4", 1, true), "locals not scrubbed: " .. l)
    E:Record("error", "Interface/AddOns/Foo/Foo.lua:1: Tester broke it", "Interface/AddOns/Foo/Foo.lua:1: in function", "who = \"Tester\"")
    local r = db.reports[#db.reports]
    assert(r.source == "Foo" and r.message:find("<player> broke it", 1, true) and r.locals == 'who = "<player>"',
        "stored report not scrubbed")
    E:Clear("all")
end)
-- movers: Edit Mode systems are refused, positions round-trip through the profile
try("movers", function()
    local M = ns.modules.Movers
    assert(M.IsManaged({ system = 1 }) and M.IsManaged({ isManagedFrame = true }) and not M.IsManaged({}),
        "Edit Mode detection")
    M:SetUnlocked(true)
    local e = M:GetEntry("Errors")
    assert(e, "UIErrorsFrame entry missing")
    M.Nudge(e, 10, 0)
    assert(M.db.frames.Errors and M.db.frames.Errors.point, "nudge did not save a position")
    M.SetFrameScale(e, 1.2)
    M:ResetFrame("Errors")
    assert(M.db.frames.Errors == nil, "reset did not clear the position")
    M:SetUnlocked(false)
end)
-- mythic+ timer: Edit Mode sample, a live run with splits, completion and personal best
retailTry("mythic+ timer", function()
    local M, LEM = ns.modules.MythicPlus, libs.LibEditMode
    for _, fn in ipairs(LEM.callbacks.enter or {}) do fn() end
    for _, fn in ipairs(LEM.callbacks.exit or {}) do fn() end
    local done, saved = false, {}
    for _, k in ipairs({ "GetWorldElapsedTimers", "GetWorldElapsedTime", "C_Scenario", "C_ScenarioInfo", "C_ChallengeMode" }) do
        saved[k] = rawget(env, k) or false
    end
    local criteria = {
        { description = "Boss A", completed = true, quantity = 1, totalQuantity = 1, criteriaID = 11, quantityString = "1" },
        { description = "Boss B", completed = false, quantity = 0, totalQuantity = 1, criteriaID = 12, quantityString = "0" },
        { description = "Enemy Forces", completed = false, quantity = 40, totalQuantity = 285, criteriaID = 13,
          isWeightedProgress = true, quantityString = "123%" },
    }
    rawset(env, "GetWorldElapsedTimers", function() return 7 end)
    rawset(env, "GetWorldElapsedTime", function() return 0, 600, 0 end) -- the stub Enum maps every value to 0
    rawset(env, "C_Scenario", { GetStepInfo = function() return "Stage", "", #criteria end })
    rawset(env, "C_ScenarioInfo", { GetCriteriaInfo = function(i) return criteria[i] end })
    rawset(env, "C_ChallengeMode", {
        GetActiveChallengeMapID = function() return 500 end,
        GetMapUIInfo = function() return "Test Dungeon", 500, 1800 end,
        GetActiveKeystoneInfo = function() return 10, { 9, 10 }, true end,
        GetAffixInfo = function(id) return "Affix" .. id end,
        GetDeathCount = function() return 2, 10 end,
        GetChallengeCompletionInfo = function()
            return done and { time = 1500000, onTime = true, practiceRun = false } or nil
        end,
    })
    fire("CHALLENGE_MODE_START")
    assert(M.global.run.mapID == 500 and M.global.run.splits["11"] == 600, "boss split not recorded")
    criteria[2].completed = true
    fire("SCENARIO_CRITERIA_UPDATE")
    assert(M.global.run.splits["12"] == 600, "second split not recorded")
    done = true
    fire("CHALLENGE_MODE_COMPLETED")
    assert(M.global.best["500:10"] == 1500, "personal best not stored: " .. tostring(M.global.best["500:10"]))
    local bs = M.global.bestSplits["500:10"]
    assert(bs and bs["11"] == 600 and bs["12"] == 600, "best run splits not stored")
    -- a later run renders deltas against them
    done = false
    M.global.run = { splits = {} }
    fire("CHALLENGE_MODE_RESET")
    fire("CHALLENGE_MODE_START")
    M:RefreshTimer()
    M.global.best["500:10"], M.global.bestSplits["500:10"] = nil, nil
    M.global.run = { splits = {} }
    for k, v in pairs(saved) do rawset(env, k, v or nil) end
end)
-- current pull: summed over hostile nameplates in combat, dropped as soon as one value is secret
retailTry("mythic+ pull", function()
    local M = ns.modules.MythicPlus
    local saved = {}
    for _, k in ipairs({ "UnitAffectingCombat", "UnitCanAttack", "C_ScenarioInfo" }) do saved[k] = rawget(env, k) or false end
    rawset(env, "UnitAffectingCombat", function() return true end)
    rawset(env, "UnitCanAttack", function() return true end)
    rawset(env, "C_ScenarioInfo", { GetUnitCriteriaProgressValues = function(unit) return unit == "nameplate2" and 4 or 3 end })
    fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
    assert(M.PullCount() == 7, "pull sum is " .. tostring(M.PullCount()))
    local isSecret = ns.Secret.IsSecret
    ns.Secret.IsSecret = function(v) return v == 4 end
    local ok, sum = pcall(M.PullCount)
    ns.Secret.IsSecret = isSecret
    assert(ok and sum == nil, "a secret count must drop the pull silently")
    fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
    assert(M.PullCount() == 0, "removed plates still counted")
    for k, v in pairs(saved) do rawset(env, k, v or nil) end
end)
-- party keystones over the LibKeystone protocol: store answers, answer requests, stay quiet in lockdown
retailTry("mythic+ keystones", function()
    local K = ns.modules.MythicPlus.Keystones
    local saved, sent, locked = {}, {}, false
    for _, k in ipairs({ "UnitName", "UnitClass", "IsInGroup", "IsInRaid", "Ambiguate", "C_ChatInfo", "C_MythicPlus" }) do
        saved[k] = rawget(env, k) or false
    end
    rawset(env, "UnitName", function(unit) return unit == "party1" and "Tank" or (unit == "player" and "Me" or nil) end)
    rawset(env, "UnitClass", function() return "Warrior", "WARRIOR" end)
    rawset(env, "IsInGroup", function() return true end)
    rawset(env, "IsInRaid", function() return false end)
    rawset(env, "Ambiguate", function(name) return (name:gsub("%-.*$", "")) end)
    rawset(env, "C_MythicPlus", { GetOwnedKeystoneLevel = function() return 12 end,
        GetOwnedKeystoneChallengeMapID = function() return 501 end })
    rawset(env, "C_ChatInfo", { RegisterAddonMessagePrefix = function() end,
        InChatMessagingLockdown = function() return locked end,
        SendAddonMessage = function(prefix, text, channel) sent[#sent + 1] = prefix .. "|" .. text .. "|" .. channel end })
    fire("CHAT_MSG_ADDON", "LibKS", "14,500,3120", "PARTY", "Tank-Realm")
    assert(K.keys.Tank and K.keys.Tank.level == 14 and K.keys.Tank.mapID == 500, "a party keystone was not stored")
    fire("CHAT_MSG_ADDON", "LibKS", "R", "PARTY", "Tank-Realm")
    assert(sent[#sent] and sent[#sent]:match("^LibKS|12,501,%d+|PARTY$"), "no answer to a request: " .. tostring(sent[#sent]))
    local rows = K:Rows()
    assert(#rows == 2 and rows[1].own and rows[2].level == 14, "keystone rows are wrong")
    locked = true
    local n = #sent
    K:Request(); K:Share()
    assert(#sent == n, "addon messages were sent during chat lockdown")
    fire("CHAT_MSG_ADDON", "LibKS", "garbage", "PARTY", "Tank-Realm")
    K.keys = {}
    for k, v in pairs(saved) do rawset(env, k, v or nil) end
end)
-- this week on Home: vault slots from C_WeeklyRewards, season from the rating summary and run history
retailTry("weekly summary", function()
    local saved = {}
    for _, k in ipairs({ "C_WeeklyRewards", "C_MythicPlus", "C_PlayerInfo" }) do saved[k] = rawget(env, k) or false end
    rawset(env, "C_WeeklyRewards", { GetActivities = function()
        return { { index = 2, threshold = 4, progress = 3, level = 10 }, { index = 1, threshold = 1, progress = 3, level = 12 },
                 { index = 3, threshold = 8, progress = 3, level = 0 } }
    end })
    rawset(env, "C_MythicPlus", { GetRunHistory = function()
        return { { level = 12, thisWeek = true }, { level = 14, thisWeek = true }, { level = 9, thisWeek = true } }
    end, RequestMapInfo = function() end })
    rawset(env, "C_PlayerInfo", { GetPlayerMythicPlusRatingSummary = function() return { currentSeasonScore = 2875 } end })
    local t = ns.Weekly:Track(ns.Weekly.TRACKS[1])
    assert(#t.slots == 3 and t.done == 1 and t.slots[1].threshold == 1, "vault slots are wrong")
    local season = ns.Weekly:Season()
    assert(season.rating == 2875 and season.runs == 3 and season.best == 14, "season summary is wrong")
    ns.Config:Show("home")
    rawset(env, "C_WeeklyRewards", { GetActivities = function() error("not ready") end })
    assert(#ns.Weekly:Track(ns.Weekly.TRACKS[2]).slots == 0, "a failing API must read as no data")
    for k, v in pairs(saved) do rawset(env, k, v or nil) end
end)
-- an unsubstituted packager token (the stub returns one) never reaches the screen
try("version", function()
    assert(type(ns.version) == "string" and not ns.version:find("@", 1, true), "version shows a placeholder: " .. tostring(ns.version))
end)
-- /vortex testerror schedules a labelled error for the bug catcher
try("test error", function()
    local queued
    local after = env.C_Timer.After
    env.C_Timer.After = function(_, fn) queued = fn end
    ns.TestSlash("testerror")
    env.C_Timer.After = after
    assert(queued, "testerror did not schedule an error")
    local ok, e = pcall(queued)
    assert(not ok and tostring(e):find("VORTEX TEST ERROR", 1, true), "wrong test error: " .. tostring(e))
end)
-- /vortex diag probes every bundled texture and stores a report in the SavedVariables
try("diag", function()
    local after = env.C_Timer.After
    env.C_Timer.After = function(_, fn) fn() end
    ns.TestSlash("diag")
    env.C_Timer.After = after
    local report = ns.DB.sv.global.diag
    assert(type(report) == "table" and report.version == ns.version, "diag wrote no report")
    assert(report.total >= 40 and #report.media == report.total, "diag probed " .. tostring(report.total) .. " files")
    assert(type(report.glyphs) == "table", "diag lacks the glyph list")
    assert(#report.glyphs > 0, "diag recorded no glyphs although the settings window was built")
    -- a widget method that throws (or is missing) costs one entry, never the report
    local bad = env.CreateFrame("Frame"):CreateTexture()
    bad.GetSize = function() error("boom") end
    ns.Icons:Apply(bad, "bugs", 16)
    ns.Icons:Tracked()[bad].name = "bugs"
    ns.DB.sv.global.diag = nil
    env.C_Timer.After = function(_, fn) fn() end
    ns.TestSlash("diag")
    env.C_Timer.After = after
    ns.Icons:Tracked()[bad] = nil
    report = ns.DB.sv.global.diag
    assert(type(report) == "table" and report.total >= 40, "a throwing glyph lost the diag report")
end)
-- every translation listed in Locales.xml loads only on its own client, covers every enUS key and keeps format specifiers
try("locales", function()
    local function capture(path, locale)
        local got = {}
        local fake = { RegisterLocale = function(loc, t) got[loc] = t end }
        local chunk = assert(loadfile(ROOT .. "/" .. path))
        local saved = env.GetLocale
        rawset(env, "GetLocale", function() return locale end)
        setfenv(chunk, env)
        local ok, e = pcall(chunk, NAME, fake)
        rawset(env, "GetLocale", saved)
        assert(ok, path .. ": " .. tostring(e))
        return got
    end
    local en = capture("Locales/enUS.lua", "enUS").enUS
    local function specs(v)
        local t = {}
        for sp in v:gmatch("%%[-+ 0#]*%d*%.?%d*[sdifgxXc]") do t[#t + 1] = sp end
        table.sort(t)
        return table.concat(t, ",")
    end
    local n = 0
    for file in readAll("Locales/Locales.xml"):gmatch("file=\"([%a]+)%.lua\"") do
        if file ~= "Locales" and file ~= "enUS" then
            n = n + 1
            assert(next(capture("Locales/" .. file .. ".lua", "enUS")) == nil, file .. " registers on an English client")
            local got = capture("Locales/" .. file .. ".lua", file)
            local t = assert(got[file], file .. " did not register for its own client")
            for k, v in pairs(en) do
                assert(type(t[k]) == "string" and t[k] ~= "", file .. " misses " .. k)
                assert(specs(t[k]) == specs(v), file .. "." .. k .. " changes the format specifiers")
            end
            for k in pairs(t) do assert(en[k], file .. " has unknown key " .. k) end
            if file == "esES" then assert(capture("Locales/esES.lua", "esMX").esMX, "esES strings must also register for esMX") end
        end
    end
    assert(n > 0, "no translations listed in Locales.xml")
end)
-- a representative set of gameplay events with plausible payloads
local events = {
    { "PLAYER_REGEN_DISABLED" }, { "PLAYER_REGEN_ENABLED" }, { "MERCHANT_SHOW" }, { "PLAYER_FLAGS_CHANGED", "player" },
    { "NAME_PLATE_UNIT_ADDED", "nameplate1" }, { "UNIT_HEALTH", "nameplate1" }, { "NAME_PLATE_UNIT_REMOVED", "nameplate1" },
    { "UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 133 }, { "UNIT_SPELLCAST_START", "player", "Cast-2", 133 },
    { "CHALLENGE_MODE_KEYSTONE_RECEPTABLE_OPEN" }, { "CHALLENGE_MODE_COMPLETED" }, { "DUEL_REQUESTED", "Someone" },
    { "ZONE_CHANGED_NEW_AREA" }, { "UI_ERROR_MESSAGE", 1, "x" }, { "BAG_UPDATE_DELAYED" },
}
try("no Reload badge at rest", function()
    local page = ns.Config:Show("Quests")
    local row
    for _, r in ipairs(page.rows) do if r.item.key == "restyle" then row = r end end
    assert(row and row.badge and not row.badge:IsShown(), "a reload row shows a badge before it is changed")
    row:ArmReload()
    assert(row.reloadArmed, "a changed reload row is armed")
    assert(row.badge:IsShown(), "a changed reload row shows its Reload needed button: " .. tostring(row.mode))
    row.reloadArmed = nil; row.badge:Hide()
    -- GUI polish plan §1: the summary has its own line under the title, the full text in its tooltip
    assert(page.header.descArea and page.header.descHit, "the page summary sits on its own line")
end)
try("Buffs links to the reminders; empty previews say so", function()
    local page = ns.Config:Show("Auras")
    local link
    for _, r in ipairs(page.rows) do
        local lb = r.item.label -- (Forever names it without flasks and runes)
        if lb == "AURAS_REMINDERS_LINK" or lb == "AURAS_REMINDERS_LINK_PLAIN" then link = r.item end
    end
    assert(link and link.func, "Buffs has no link to the reminders")
    link.func()
    assert(ns.Config.current == "Tracker", "the reminders link did not open the Cooldown Manager")
    local stage = ns.Previews:Create("unitframe", env.CreateFrame("Frame"), ns.modules.UnitFrames, {})
    assert(stage.MeasureContent, "preview has no measure")
end)
try("Move rows open Layout on their frame", function()
    local movers = ns:GetModule("Movers")
    assert(movers.Focus and ns.EditMode.Focus, "no Layout focus")
    movers:Focus("em.SpellHistory")
    assert(movers:IsUnlocked(), "Focus did not open Layout")
    local e = movers:GetEntry("em.SpellHistory")
    assert(not e or movers:GetSelected() == e, "Focus did not select the frame")
    movers:SetUnlocked(false)
    local page = ns.Config:Show("Movers")
    local row
    for _, r in ipairs(page.rows) do if r.item.key == "moveWindows" then row = r end end
    assert(row, "window moving is not on the Layout page")
    local sk = ns.Config:Show("Skins")
    for _, r in ipairs(sk.rows) do assert(r.item.key ~= "moveWindows", "Skins still has its own window moving") end
end)
try("Vortex frames are Layout only, with a grouped frame list", function()
    assert(env.LibStub("LibEditMode").added == 0, "a Vortex frame was still added to Blizzard Edit Mode")
    local page = ns.Config:Show("Movers")
    local row
    for _, r in ipairs(page.rows) do if r.item.label == "MOVERS_FIND_LIST" then row = r end end
    assert(row, "no frame list on the Layout page")
    local vals = row.item.values(ns:GetModule("Movers"))
    assert(#vals > 5 and vals[1].group, "frame list is empty or ungrouped")
end)
try("Social page owns the friends, guild and group rows", function()
    local page = ns.Config:Show("social")
    assert(page and page.rows, "no Social page")
    local seen = {}
    for _, r in ipairs(page.rows) do if r.item.key then seen[(r.item.module or "?") .. "." .. r.item.key] = true end end
    assert(seen["Skins.ownFriends"] and seen["DataTexts.friends"] and seen["Automation.acceptInvites"], "a social row is missing")
    for _, key in ipairs({ "Skins", "DataTexts", "Automation" }) do
        local p = ns.Config:Show(key)
        for _, r in ipairs(p.rows) do
            assert(not (r.item.key == "ownFriends" or r.item.key == "acceptInvites" or (key == "DataTexts" and r.item.key == "friends")),
                key .. " still has a social row")
        end
    end
end)
try("Quickdraw: macros, bind keys, flat sections (t228)", function()
    local A = ns.modules.Automation
    assert(A.QuickMacros and A.QuickKeyString and A.QuickMakeFromCursor and A.QuickBind, "Quickdraw is missing")
    assert(type(A.QuickMacros()) == "table", "no macro list")
    local page = ns.Config:Show("Automation")
    local found
    for _, r in ipairs(page.rows) do if r.item.label == "QUICKDRAW_BIND" then found = true end end
    assert(found, "no Quickdraw rows on Automation")
    for _, c in ipairs(page.cards) do assert(c.flat, "a settings section still has a box") end
end)
try("Bugs: BugSack parity, send, export", function()
    local B = ns.modules.Bugs
    local list = { { kind = "error", message = "x.lua:1: boom", stack = "a\nb", locals = "", source = "Foo", count = 3 },
        { kind = "warning", message = "w", stack = "", locals = "l", source = "Bar", count = 1 } }
    local back = B.DecodeReports(B.EncodeReports(list))
    assert(#back == 2 and back[1].message == list[1].message and back[1].count == 3 and back[2].locals == "l", "reports do not round-trip")
    local before = #ns.Errors:GetReports()
    assert(B:TakeReceived("Friend", B.EncodeReports(list)) == 2, "received reports not taken")
    assert(#ns.Errors:GetReports() >= before + 1, "received reports not in the sack")
    assert(B.ReportHeader():find("Vortex UI", 1, true), "no client header for a report")
    for _, k in ipairs({ "autoPopup", "popupGap", "muteCombat", "soundMaster", "fontSize", "altWipe" }) do
        assert(B.db[k] ~= nil, "Bugs has no " .. k)
    end
    assert(B.db.soundGap == 10 and B.SOUND_FILES.error and B.SOUND_FILES.fatal, "no Vortex error sounds or quiet time")
    assert(B.SoundDue(1000, 10) and not B.SoundDue(1005, 10) and not B.SoundDue(1014, 10) and B.SoundDue(1025, 10),
        "a burst of errors must make one sound")
    assert(B.PlayPicked("fatal", true) ~= nil, "file sound not playable")
    local ok, why = B:SendBugs("", list)
    assert(not ok and why == "BUGS_SEND_NOBODY", "send without a name was not refused")
end)
try("UF player: visibility, opacity, highlight", function()
    local m = ns.modules.UnitFrames
    local u = m.db.units.player
    assert(u.vis and u.vis.solo and u.highlightAlpha and u.bar.alpha == 1 and u.powerBar.alpha == 1, "player defaults missing")
    assert(m.VisibilityCondition(u) == nil, "all-on visibility should need no driver")
    local v = { vis = { solo = false, party = true, raid = false, mounted = false, vehicle = true } }
    assert(m.VisibilityCondition(v) == "[mounted] hide; [group:raid] hide; [group:party] show; hide", "visibility macro wrong")
    u.bar.alpha = 0.5; u.vis.mounted = false
    m:OnSettingChanged("units.player.bar.alpha", 0.5)
    u.bar.alpha = 1; u.vis.mounted = true
    m:OnSettingChanged("units.player.vis.mounted", true)
end)
try("UF frames 023-028: pet happiness, target border colour", function()
    local m = ns.modules.UnitFrames
    assert(m.db.units.pet.icons.happiness == true and m.db.units.boss.targetBorderColor == false, "023-028 defaults missing")
    local f = { unitKey = "pet", sample = true, Happiness = { SetShown = function() end, SetTexCoord = function() end } }
    local h = m.UpdateHappiness(f, m.db.units.pet.icons)
    assert(h == (m.HasHappiness and 3 or nil), "pet happiness sample wrong")
    f.unitKey = "target"
    assert(m.UpdateHappiness(f, m.db.units.target.icons) == nil, "happiness must be pet only")
    m:OnSettingChanged("units.boss.targetBorderColor", { r = 1, g = 0, b = 0 })
end)
try("UF arena: dampening and range icons", function()
    local m = ns.modules.UnitFrames
    local u = m.db.units.arena
    assert(u.dampening.show == true and u.rangeIcon.show == false, "arena 029 defaults missing")
    assert(m.DampeningText(nil) == nil and m.DampeningText(0) == nil, "no dampening text at 0")
    assert(m.DampeningText(20):find("20%", 1, true), "dampening text wrong")
    assert(m.TAGS["arena:number"].fns[1]({ token = "arena3" }) == "3", "arena number tag wrong")
    u.rangeIcon.show = true
    m:OnSettingChanged("units.arena.rangeIcon.show", true)
    m:ShowTest(true); m:ShowTest(false)
    u.rangeIcon.show = false
    m:OnSettingChanged("units.arena.rangeIcon.show", false)
end)
-- scope bar: "Apply to: All" writes every unit, "Copy settings from" replaces the picked unit's settings
try("scope apply/copy", function()
    local m = ns.modules.UnitFrames
    local page = ns.Config:Show("UnitFrames")
    assert(page.scope and page.scope.unit == "player", "UnitFrames page has no unit scope")
    local row
    for _, r in ipairs(page.rows) do if r.item.key == "units.@.texture" then row = r end end
    page.scope.mode = "all"
    row.control.onChange(row.control, "Aurora")
    for _, u in ipairs(m.UNITS) do
        -- (Forever offers no arena frames, so "All" means the frames it lists)
        local listed = ns:Supports("arena") or (u ~= "arena" and u ~= "arenapet")
        if listed then assert(m.db.units[u].texture == "Aurora", u .. " missed Apply to: All") end
    end
    page.scope.mode = "this"
    row.control.onChange(row.control, "Frost")
    assert(m.db.units.player.texture == "Frost" and m.db.units.target.texture == "Aurora", "Apply to: This leaked")
    page.scope.mode, page.scope.multi = "multi", { focus = true }
    row.control.onChange(row.control, "Glass")
    assert(m.db.units.focus.texture == "Glass" and m.db.units.target.texture == "Aurora", "Apply to: Multiple is wrong")
    page.scope.mode, page.scope.unit = "this", "pet"
    m.db.units.player.name.size = 17
    ns.DB:Set(m, "units.pet", ns.Util.DeepCopy(m.db.units.player))
    assert(m.db.units.pet.name.size == 17 and m.db.units.pet ~= m.db.units.player, "copy settings shares tables")
    assert(m.db.units["@"] == nil, "a scoped key was written literally")
end)
-- no more typing (audit 5 Dec): keys are captured by pressing them, never typed
try("key capture", function()
    local W = ns.Widgets
    local b = W:KeyCapture(UIParent)
    local got
    b.onChange = function(_, v) got = v end
    assert(b.shownText == ns.L.KEY_NOT_BOUND, "an empty key does not read Not bound")
    assert(not b:IsKeyboardEnabled(), "a key to bind takes every key before anybody clicked it")
    b.onClick(b, "LeftButton")
    assert(b.listening and b.shownText == ns.L.KEY_PRESS, "a click does not start listening")
    assert(b:IsKeyboardEnabled(), "it listens without the keyboard")
    b:GetScript("OnKeyDown")(b, "LSHIFT")
    assert(b.listening and got == nil, "a lone modifier ended the capture")
    local was = { rawget(env, "IsAltKeyDown"), rawget(env, "IsControlKeyDown"), rawget(env, "IsShiftKeyDown") }
    local function mods(a, c, sh)
        rawset(env, "IsAltKeyDown", function() return a end)
        rawset(env, "IsControlKeyDown", function() return c end)
        rawset(env, "IsShiftKeyDown", function() return sh end)
    end
    mods(false, true, false)
    b:GetScript("OnKeyDown")(b, "F")
    mods(false, false, false)
    assert(got == "CTRL-F" and b:GetValue() == "CTRL-F" and not b.listening, "Ctrl-F was not captured: " .. tostring(got))
    b.onClick(b, "LeftButton"); b:GetScript("OnKeyDown")(b, "ESCAPE")
    assert(b:GetValue() == "CTRL-F" and not b.listening, "Esc changed the key")
    assert(not b:IsKeyboardEnabled() and b:GetScript("OnKeyDown") == nil, "it keeps the keyboard after it stopped listening")
    b.onClick(b, "LeftButton"); b:GetScript("OnMouseWheel")(b, 1)
    assert(got == "MOUSEWHEELUP", "the wheel was not captured")
    b.onClick(b, "RightButton")
    assert(got == "" and b.shownText == ns.L.KEY_NOT_BOUND, "a right-click did not clear the key")
    assert(ns.modules.Automation.QuickKeyString("X") == "X", "Quickdraw does not share the key string")
    rawset(env, "IsAltKeyDown", was[1]); rawset(env, "IsControlKeyDown", was[2]); rawset(env, "IsShiftKeyDown", was[3])
    -- every key setting is a capture button now, and it writes the module's setting
    local want = { ActionBars = { "items.hotkey", "ring.key" }, DamageMeter = { "meter.toggleKey", "meter.resetKey" },
        Movers = { "unlockKey" } }
    for key, keys in pairs(want) do
        local page = ns.Config:Show(key)
        for _, k in ipairs(keys) do
            local row
            for _, r in ipairs(page.rows) do if r.item.key == k then row = r end end
            assert(row and row.item.type == "key" and row.control.shownText, key .. " " .. k .. " is not a key capture")
        end
    end
    ns.Config:Show("home")
end)
-- long chip rows come in families over the chips, and the page keeps its content tabs (audit 5 Dec)
try("chip families", function()
    for key, want in pairs({ ActionBars = { 3, "bar1", "bar6" }, CastBars = { 3, "player", "target" },
        Tracker = { 2, "essential", "custom1" } }) do
        local page = ns.Config:Show(key)
        local bar = page.scope and page.scope.bar
        assert(bar and bar.families, key .. " has no family switch")
        assert(#page.tabList > 1, key .. " lost its content tabs")
        page:SetScopeGroup(1)
        assert(#page.scope.values <= 5 and page.scope.unit == want[2], key .. " first family is " .. tostring(page.scope.unit))
        page:SetScopeGroup(2)
        assert(page.scope.unit == want[3], key .. " second family is " .. tostring(page.scope.unit))
        -- a hot spot on an element of another family opens that family
        assert(page:SelectUnit(want[2]) and page.scope.unit == want[2], key .. " did not reach " .. want[2])
        page.scope.mode = "all"
        assert(#page:Targets() == #page.scope.all, key .. " Edit all misses other families")
        page.scope.mode = "this"
        bar:Arrange(900)
        local pt = Geo.points[bar.units] and Geo.points[bar.units][1]
        assert(pt and math.abs(pt.y or 0) >= bar.families:GetHeight(), key .. " chips sit over the family switch")
        assert(#page.scope.values <= 5, key .. " shows the whole chip row (" .. #page.scope.values .. ")")
        assert(want[1] == #ns.options[key][1].families, key .. " family count")
    end
end)
-- click casting picks the spell from the spellbook; macro text only for Run a macro (audit 5 Dec, item 4)
try("click casting spell picker", function()
    local m = ns.modules.GroupFrames
    local page = ns.Config:Show("GroupFrames")
    local row
    for _, r in ipairs(page.rows) do if r.item.key == "clickCast.bindings.1.action" then row = r end end
    assert(row and row.cog, "no click cast slot with a cog")
    local b = m.db.clickCast.bindings[1]
    local was = b.action
    local function shown()
        local out = {}
        for _, r in ipairs(row.cogContent.rows) do
            if not r.hiddenState then out[#out + 1] = r.item.type .. ":" .. tostring(r.item.label) end
        end
        return table.concat(out, ",")
    end
    b.action = "spell"; row.cog.onClick(row.cog)
    local s1 = shown()
    assert(s1:find("custom:UF_CLICK_SPELL_PICK", 1, true) and not s1:find("UF_CLICK_MACRO_TEXT", 1, true), "spell: " .. s1)
    b.action = "macro"; row.cog.onClick(row.cog)
    local s2 = shown()
    assert(s2:find("input:UF_CLICK_MACRO_TEXT", 1, true) and not s2:find("SPELL_PICK", 1, true), "macro: " .. s2)
    b.action = "target"; row.cog.onClick(row.cog)
    assert(not shown():find("UF_CLICK_", 1, true), "target still asks for a text")
    b.action = was
    ns.Config:Show("home")
end)
-- buttons kept on the minimap are picked as chips, not typed (audit 5 Dec)
try("minimap buttons picked", function()
    local m = ns.modules.Minimap
    local was, names = m.db.binIgnore, m.BinNames
    rawset(m, "BinNames", function() return { "BugSack", "Details" } end)
    m.db.binIgnore = "details, OldAddon"
    local page = ns.Config:Show("Minimap")
    local row
    for _, r in ipairs(page.rows) do if r.item.key == "binIgnore" then row = r end end
    assert(row and row.item.type == "custom" and row.control and row.control.chips, "the ignore list is still typed")
    row.control:SetValue()
    local set = row.control.chips:GetValue()
    assert(set.Details and set.OldAddon and not set.BugSack, "saved names are not lit")
    set.BugSack = true
    row.control.chips.onChange(row.control.chips, set)
    assert(m.db.binIgnore == "BugSack, Details, OldAddon", "picked buttons not saved: " .. tostring(m.db.binIgnore))
    assert(m.ParseIgnore(m.db.binIgnore).bugsack, "the bin does not read the picked button")
    rawset(m, "BinNames", names); m.db.binIgnore = was
    ns.Config:Show("home")
end)
-- no more typing: what a list entry carries (talent condition, ticks, aura, class or role) is set with controls
try("list entry editor", function()
    local O = ns.Opt
    assert(select(2, O.SpellListSplitExtra("11366=48108", "aura")) == "48108", "aura split")
    assert(O.SpellListSplitExtra("item:123", "rule") == "item:123", "an item: entry was split as a rule")
    assert(O.SpellListJoinExtra("123", "talent", "!45") == "123!45" and O.SpellListJoinExtra("15407", "ticks", "6") == "15407:6",
        "join")
    local talents, buffs = O.TalentSpells, O.PlayerBuffs
    O.TalentSpells = function() return { { id = 456, name = "Talent", icon = 1 } } end
    O.PlayerBuffs = function() return { { id = 48108, name = "Hot Streak", icon = 1 } } end
    local function rowOf(page, key)
        for _, r in ipairs(page.rows) do if r.item.key == key then return r end end
    end
    local function firstTile(r)
        r.control:SetValue()
        local t = r.control.tiles[1]
        t:GetScript("OnClick")(t, "LeftButton")
        return t, r.control.editor
    end
    -- cast bar ticks
    local cb = ns.modules.CastBars
    local was1 = cb.db.customTicks
    cb.db.customTicks = "15407"
    local page = ns.Config:Show("CastBars")
    local r = rowOf(page, "customTicks")
    assert(r and r.item.extra == "ticks", "cast bar ticks have no editor")
    local t, e = firstTile(r)
    assert(e and e.kind == "ticks" and e.slider, "the ticks editor did not open")
    e.slider.onChange(e.slider, 6)
    assert(cb.db.customTicks == "15407:6", "ticks not saved: " .. tostring(cb.db.customTicks))
    r.control:SetValue()
    assert(r.control.tiles[1].badge and t.index == 1, "no badge on the tile")
    cb.db.customTicks = was1
    -- Cooldown Manager: talent condition, aura glow, reminder rule
    local tr = ns.modules.Tracker
    local was2, was3 = tr.db.auraGlows, tr.db.reminders.custom
    tr.db.auraGlows, tr.db.reminders.custom = "11366", "1459"
    page = ns.Config:Show("Tracker")
    r = rowOf(page, "auraGlows")
    assert(r, "no aura glow list")
    do
        t, e = firstTile(r)
        assert(e.kind == "aura", "the aura editor did not open")
        e.cells[1]:GetScript("OnClick")(e.cells[1])
        assert(tr.db.auraGlows == "11366=48108", "aura not saved: " .. tostring(tr.db.auraGlows))
        e.idBox.onChange(e.idBox, "999")
        assert(tr.db.auraGlows == "11366=999", "aura ID not saved")
    end
    r = rowOf(page, "reminders.custom")
    assert(r or not ns:Supports("cdmReminders"), "no custom reminders list")
    if r then
        t, e = firstTile(r)
        e.chips.onChange(e.chips, "TANK")
        assert(tr.db.reminders.custom == "1459:TANK", "role not saved: " .. tostring(tr.db.reminders.custom))
        e.chips.onChange(e.chips, "")
        assert(tr.db.reminders.custom == "1459", "Anyone did not clear the rule")
    end
    tr.db.auraGlows, tr.db.reminders.custom = was2, was3
    local v = tr.db.viewers.custom1
    local was4 = v.list
    v.list = "123"
    page = ns.Config:Show("Tracker")
    page:SelectUnit("custom1")
    r = rowOf(page, "viewers.@.list")
    assert(r and r.item.extra == "talent", "custom bars have no talent editor")
    t, e = firstTile(r)
    e.chips.onChange(e.chips, "?")
    e = r.control.editor
    assert(e.cells[1]:IsShown(), "no talent to pick after With talent")
    e.cells[1]:GetScript("OnClick")(e.cells[1])
    assert(v.list == "123?456", "talent condition not saved: " .. tostring(v.list))
    e.chips.onChange(e.chips, "!")
    assert(v.list == "123!456", "Without talent not saved: " .. tostring(v.list))
    e.chips.onChange(e.chips, "")
    assert(v.list == "123", "Always did not clear the condition")
    v.list = was4
    O.TalentSpells, O.PlayerBuffs = talents, buffs
    ns.Config:Show("home")
end)
-- mounts are picked from the mount journal, favourites first (no names typed)
try("mount picker", function()
    local J = rawget(env, "C_MountJournal")
    rawset(env, "C_MountJournal", {
        GetMountIDs = function() return { 1, 2, 3 } end,
        GetMountInfoByID = function(id)
            local t = { { "Zebra", 11, 1, false, true, 0, false, false, nil, false, true },
                { "Albatross", 12, 1, false, true, 0, true, false, nil, false, true },
                { "Hidden", 13, 1, false, true, 0, false, false, nil, false, false } }
            return unpack(t[id])
        end })
    local list = ns.Opt.Mounts()
    rawset(env, "C_MountJournal", J)
    assert(#list == 2 and list[1].name == "Albatross" and list[2].name == "Zebra", "mounts not listed favourites first")
    local page = ns.Config:Show("Automation")
    local found
    for _, r in ipairs(page.rows) do if r.item.key == "mountFlyer" then found = r.item end end
    assert(found and found.source and found.single and found.store == "name", "the flyer mount is still typed")
    ns.Config:Show("home")
end)

-- T1-3: Layout mode undoes and redoes moves; a new anchor keeps the frame where it is
-- T1-3: a frame attached to another moves with it, keeps its gap when the other is resized, and undoes with it
try("attached frames move together", function()
    local mv = ns.modules.Movers
    local clock, was = 100, rawget(env, "GetTime")
    rawset(env, "GetTime", function() clock = clock + 5; return clock end)
    local keptLinks = mv.db.links
    mv.db.links = {}
    mv:ClearHistory()
    local sw, sh = env.UIParent:GetWidth(), env.UIParent:GetHeight()
    -- plain frames that stand where their store says, as a module's frame does
    local boxes, on = {}, {}
    local function box(key, x, y, w, h)
        local home = { point = "CENTER", x = x, y = y, scale = 1 }
        local b = { pos = env.CopyTable(home), w = w, h = h }
        local f = env.CreateFrame("Frame", nil, env.UIParent)
        f.GetWidth, f.GetHeight = function() return b.w end, function() return b.h end
        f.GetScale, f.GetEffectiveScale = function() return 1 end, function() return env.UIParent:GetEffectiveScale() end
        f.IsVisible, f.IsForbidden, f.IsProtected = function() return true end, function() return false end, function() return false end
        f.GetCenter = function()
            local p = b.pos
            local cx, cy = sw / 2 + p.x, sh / 2 + p.y
            if p.point:find("LEFT") then cx = p.x + b.w / 2 elseif p.point:find("RIGHT") then cx = sw + p.x - b.w / 2 end
            if p.point:find("BOTTOM") then cy = p.y + b.h / 2 elseif p.point:find("TOP") then cy = sh + p.y - b.h / 2 end
            return cx, cy
        end
        b.f, on[key] = f, true
        mv:Register(key, f, key, { active = function() return on[key] end, get = function() return env.CopyTable(b.pos) end,
            set = function(s) for k, v in pairs(s) do b.pos[k] = v end end, apply = function() end,
            reset = function() b.pos = env.CopyTable(home) end })
        boxes[key] = b
        return mv:GetEntry(key)
    end
    local function at(key) local x, y = boxes[key].f:GetCenter(); return math.floor(x - sw / 2 + 0.5), math.floor(y - sh / 2 + 0.5) end
    local function is(key, x, y, what)
        local ax, ay = at(key)
        assert(math.abs(ax - x) <= 1 and math.abs(ay - y) <= 1, ("%s: %s at %d,%d, not %d,%d"):format(what, key, ax, ay, x, y))
    end
    local keep = env.CopyTable
    if not rawget(env, "CopyTable") then
        local function deep(t) if type(t) ~= "table" then return t end local o = {} for k, v in pairs(t) do o[k] = deep(v) end return o end
        rawset(env, "CopyTable", deep)
    end
    local ok, err = pcall(function()
        local a = box("uf.testA", 0, 0, 200, 40)      -- a unit frame
        local b = box("cb.testB", 0, -35, 200, 20)    -- its cast bar, 5 under it
        local c = box("x.testC", 0, -60, 100, 20)     -- a third one under the cast bar
        assert(mv:SetLink("cb.testB", "uf.testA") and mv:SetLink("x.testC", "cb.testB"), "could not attach")
        is("cb.testB", 0, -35, "attaching moved it")
        assert(not mv:SetLink("uf.testA", "x.testC") and not mv:SetLink("uf.testA", "uf.testA"), "a circle was allowed")
        for _, it in ipairs(mv.LinkChoices(a)) do assert(it.value ~= "cb.testB" and it.value ~= "x.testC", "a follower is offered") end
        mv.Nudge(a, 50, 30)
        is("uf.testA", 50, 30, "move"); is("cb.testB", 50, -5, "move"); is("x.testC", 50, -30, "move")
        mv:Undo()
        is("uf.testA", 0, 0, "undo"); is("cb.testB", 0, -35, "undo"); is("x.testC", 0, -60, "undo")
        mv:Redo()
        is("cb.testB", 50, -5, "redo"); is("x.testC", 50, -30, "redo")
        mv:Undo()
        -- far across the screen, where the saved corner changes; no drift after a round trip
        for _ = 1, 5 do mv.Nudge(a, 600, 300); mv.Nudge(a, -600, -300) end
        is("cb.testB", 0, -35, "round trip"); is("x.testC", 0, -60, "round trip")
        -- a follower moved by hand keeps its new distance; its parent stays
        mv.Nudge(b, 0, -10)
        is("uf.testA", 0, 0, "own move"); is("cb.testB", 0, -45, "own move"); is("x.testC", 0, -70, "own move")
        mv.Nudge(a, 10, 0)
        is("cb.testB", 10, -45, "after own move")
        -- the settings make the parent taller: the gap under it stays
        boxes["uf.testA"].h = 60
        local after, timer = nil, env.C_Timer.After
        env.C_Timer.After = function(_, fn) after = fn end
        ns.Events:Fire("VUI_SETTING_CHANGED", "UnitFrames", "units.testA.height", 60)
        env.C_Timer.After = timer
        assert(after, "a changed size is not heard"); after()
        is("cb.testB", 10, -55, "taller parent"); is("x.testC", 10, -80, "taller parent")
        mv:SyncLinks("Chat"); is("cb.testB", 10, -55, "another module's setting")
        -- a follower that is switched off is left alone
        on["x.testC"] = false; mv.Nudge(a, 5, 0); on["x.testC"] = true
        is("x.testC", 10, -80, "switched off")
        -- reset: its own place, on its own; undo brings the attachment back
        mv:ResetFrame("cb.testB")
        assert(mv.LinkTarget("cb.testB") == nil, "still attached after a reset")
        is("cb.testB", 0, -35, "reset")
        mv:Undo()
        assert(mv.LinkTarget("cb.testB") == a, "undo did not attach it again")
        is("cb.testB", 15, -55, "undo of the reset")
        assert(mv:SetLink("cb.testB", nil), "could not detach")
        mv.Nudge(a, 40, 0)
        is("cb.testB", 15, -55, "detached")
        -- a damaged file with a circle in it does not hang
        mv.db.links = { ["uf.testA"] = { to = "cb.testB" }, ["cb.testB"] = { to = "uf.testA" } }
        mv.Nudge(a, 1, 0); mv:SyncLinks(); assert(#mv.Followers("uf.testA") == 1, "circle")
        -- the box popup offers it
        mv.db.links = {}
        local p = mv:OpenPopup(c)
        assert(p.link:IsShown() ~= false and #p.link.items >= 3, "no Moves with picker")
        p.link.onChange(p.link, "uf.testA")
        assert(mv.LinkTarget("x.testC") == a, "the picker did not attach it")
        p.link.onChange(p.link, "")
        assert(mv.LinkTarget("x.testC") == nil, "the picker did not detach it")
        mv:ClosePopup()
    end)
    for key in pairs(boxes) do on[key] = false end
    rawset(env, "CopyTable", keep)
    mv.db.links = keptLinks
    mv:ClearHistory()
    rawset(env, "GetTime", was)
    assert(ok, err)
end)
try("layout undo and anchor", function()
    local mv = ns.modules.Movers
    local x, y = mv.OffsetsFor("TOPRIGHT", 900, 700, 100, 50, 1000, 800)
    assert(x == -50 and y == -75, "TOPRIGHT offsets " .. x .. "," .. y)
    x, y = mv.OffsetsFor("CENTER", 500, 400, 100, 50, 1000, 800)
    assert(x == 0 and y == 0, "CENTER offsets")
    local e
    for _, it in ipairs(mv:GetEntries()) do
        if it.key == "uf.player" or (not e and mv.PositionOf(it)) then e = it end
    end
    assert(e and mv.PositionOf(e), "no movable entry")
    local clock, was = 100, rawget(env, "GetTime")
    rawset(env, "GetTime", function() return clock end)
    mv:ClearHistory()
    local start = mv.PositionOf(e)
    local p0 = { point = start.point, x = start.x, y = start.y }
    mv.SetPosition(e, "CENTER", 10, 20)
    clock = clock + 5
    mv.SetPosition(e, "CENTER", 30, 40)
    assert(mv:CanUndo() and not mv:CanRedo(), "no step to undo")
    clock = clock + 5
    mv:Undo()
    local p = mv.PositionOf(e)
    assert(p.x == 10 and p.y == 20, "undo did not go back one step: " .. p.x .. "," .. p.y)
    mv:Undo()
    p = mv.PositionOf(e)
    assert(p.point == p0.point and p.x == p0.x and p.y == p0.y, "undo did not reach the start")
    assert(mv:CanRedo(), "nothing to redo")
    mv:Redo()
    p = mv.PositionOf(e)
    assert(p.x == 10 and p.y == 20, "redo did not put the move back")
    -- quick changes on one frame are one step
    mv:ClearHistory()
    mv.SetPosition(e, "CENTER", 11, 20); mv.SetPosition(e, "CENTER", 12, 20); mv.SetPosition(e, "CENTER", 13, 20)
    mv:Undo()
    p = mv.PositionOf(e)
    assert(p.x == 10, "quick nudges were not one step: " .. p.x)
    mv:ResetFrame(e.key)
    mv:ClearHistory()
    rawset(env, "GetTime", was)
end)

-- T2-14: search results say what each setting is now and mark the ones that need a reload
try("search shows values", function()
    local C, G = ns.Config, ns.modules.General
    C:Show("home")
    local e = { key = "General", item = { type = "toggle", key = "blizzardFonts" } }
    local was = G.db.blizzardFonts
    G.db.blizzardFonts = false
    assert(C.ResultValue(e) == ns.L.OFF, "a switch that is off does not read Off")
    G.db.blizzardFonts = true
    assert(C.ResultValue(e) == ns.L.ON, "a switch that is on does not read On")
    G.db.blizzardFonts = was
    assert(C.ResultValue({ key = "General", item = { type = "range", key = "scale.value", percent = true } }):find("%%"),
        "a percent slider does not read as a percent")
    assert(C.ResultValue({ key = "UnitFrames", item = { type = "toggle", key = "units.@.enabled" } }) == nil,
        "a per-element setting showed one element's value")
    local valued, reloadSeen = 0, 0
    for _, q in ipairs({ "font", "scale", "reload", "enable", "minimap" }) do
        C:Search(q)
        local f = C.results
        for i = 1, f.count or 0 do
            local row = f.rows[i]
            if row.valueText then valued = valued + 1 end
            local needs = row.entry.item and row.entry.item.reload == true
            assert(row.reload:IsShown() == (needs and true or false), "reload mark wrong on " .. tostring(row.entry.label))
            if needs then reloadSeen = reloadSeen + 1 end
        end
    end
    C:Search("")
    assert(valued > 10, "too few results show a value (" .. valued .. ")")
end)

-- T2-15 clean restore: every game setting Vortex writes is ledgered and Restore puts the first value back
try("restore game settings", function()
    local C = ns.Combat
    local real = rawget(env, "C_CVar")
    local store = { showTimestamps = "none", damageMeterEnabled = "1", loss = "0" }
    rawset(env, "C_CVar", setmetatable({
        GetCVar = function(n) return store[n] end,
        SetCVar = function(n, v) store[n] = tostring(v) end,
        GetCVarBool = function(n) return store[n] == "1" end,
        SetCVarBitfield = function(n) store[n] = "bits" end,
    }, { __index = real }))
    local g = ns.DB.sv.global
    local keepO, keepH = g.cvarOriginal, g.heldCVars
    g.cvarOriginal, g.heldCVars = {}, {}
    C.SetCVar("showTimestamps", "%H:%M ")
    C.SetCVar("showTimestamps", "%I:%M ")
    C.HoldCVar("loss", "1")
    C.SetCVar("damageMeterEnabled", "0")
    assert(store.showTimestamps == "%I:%M " and store.loss == "1" and store.damageMeterEnabled == "0", "writes did not land")
    assert(C.ChangedCVars() == 3, "changed count " .. C.ChangedCVars())
    local n = C.RestoreCVars()
    assert(n == 3, "restored " .. n)
    assert(store.showTimestamps == "none" and store.loss == "0" and store.damageMeterEnabled == "1",
        "a setting did not get its first value back")
    assert(next(g.cvarOriginal) == nil and next(g.heldCVars) == nil and C.ChangedCVars() == 0, "the ledger was not emptied")
    -- the settings page shows the count and the button
    local page = ns.Config:Show("General")
    local found
    for _, r in ipairs(page.rows) do if r.item.label == "GEN_RESTORE_BUTTON" then found = r end end
    assert(found, "no Restore game settings button")
    ns.Config:Show("home")
    g.cvarOriginal, g.heldCVars = keepO, keepH
    rawset(env, "C_CVar", real)
end)

-- T2-8 shared modules: one set of settings for every profile; unsharing hands them to the active profile
-- T2-8: settings per specialization inside one profile
try("settings per specialization", function()
    local DB, U, M, Mv = ns.DB, ns.Util, ns.modules.Minimap, ns.modules.Movers
    local from = { a = 1, b = { c = 2, d = 3 }, list = { 1, 2, 3 }, gone = true }
    local to = { a = 1, b = { c = 5, d = 3, e = { f = 1 } }, list = { 1, 3 } }
    local steps = U.Diff(from, to)
    assert(#steps == 4, "steps: " .. #steps)
    assert(U.Equal(U.Patch(U.DeepCopy(from), steps), to), "a difference put back is not the same table")
    assert(#U.Diff(to, U.DeepCopy(to)) == 0, "equal tables differ")
    assert(#U.Diff({ c = {} }, { b = { d = {} } }) == 0, "an empty table counts as a setting")
    local SI = env.C_SpecializationInfo
    local wasSpec, wasInfo, wasSelect, was = SI.GetSpecialization, SI.GetSpecializationInfo, ns.FEATURES.specSelection, DB:GetProfileName()
    local spec = 1
    SI.GetSpecialization = function() return spec end
    SI.GetSpecializationInfo = function(i) return 100 + i, "Spec" .. i, "", 0 end
    ns.FEATURES.specSelection = function() return true end
    local function play(i) spec = i; ns.Events:Fire("none"); DB:ApplySpec() end
    local ok, err = pcall(function()
        DB:NewProfile("SpecA"); DB:SetProfile("SpecA")
        local other = M.defaults.shape == "SQUARE" and "ROUND" or "SQUARE"
        assert(DB:SetSpecOwn("Minimap", true) and DB:SetSpecOwn("Movers", true) and DB:IsSpecOwn("Minimap"), "not marked")
        -- a change made in a specialization stays with it, also one written straight into the settings (Layout mode)
        DB:Set(M, "shape", other)
        Mv.db.frames["x.spec"] = { point = "CENTER", x = 5, y = 6 }
        play(2)
        assert(M.db.shape == M.defaults.shape, "specialization 2 got the change of 1")
        assert(Mv.db.frames["x.spec"] == nil, "specialization 2 got the place of 1")
        Mv.db.frames["x.spec"] = { point = "TOP", x = 1, y = 2 }
        play(1)
        assert(M.db.shape == other and Mv.db.frames["x.spec"].x == 5, "specialization 1 lost its settings")
        assert(DB:SpecCount(101) >= 2 and DB:SpecCount(102) == 1, "counts " .. DB:SpecCount(101) .. "/" .. DB:SpecCount(102))
        -- a module that is not marked is common
        local C = ns.modules.Chat
        local urls = C.db.urls
        DB:Set(C, "urls", not urls); play(2); assert(C.db.urls == not urls, "an unmarked module changed with the specialization"); play(1)
        -- logout and login: what is on disk brings both back, and holds no defaults
        ns.DB:SetProfile(was); DB:SetProfile("SpecA")
        assert(M.db.shape == other, "lost over a profile switch")
        local saved = DB.sv.profiles.SpecA
        assert(saved.specs[101].Minimap[1].path[1] == "shape", "not saved as a step")
        -- an export carries what is in use, not the machinery
        local snap = DB:SnapshotProfile()
        assert(snap.modules.Minimap.shape == other and snap.specs == nil and snap.specModules == nil, "export")
        assert(M.db.shape == other, "an export changed the settings")
        assert(ns.Theme.settings.preset, "an export emptied the theme in use")
        -- replacing a module (import, Cancel setup) touches this specialization only
        DB:ReplaceModules({ Movers = { frames = { ["x.spec"] = { point = "LEFT", x = 9, y = 9 } } } })
        assert(Mv.db.frames["x.spec"].x == 9, "replace"); play(2); assert(Mv.db.frames["x.spec"].x == 1, "replace reached the other"); play(1)
        -- unmarked: the settings in use stay for all; marked again: each gets its own back
        DB:SetSpecOwn("Movers", false); play(2)
        assert(Mv.db.frames["x.spec"].x == 9, "unmarked module still changes")
        play(1); DB:SetSpecOwn("Movers", true)
        assert(Mv.db.frames["x.spec"].x == 9, "marking changed the settings in use"); play(2)
        assert(Mv.db.frames["x.spec"].x == 1, "specialization 2 did not get its settings back")
        -- copy to all
        DB:SpecToAll(); play(1)
        assert(Mv.db.frames["x.spec"].x == 1 and M.db.shape == M.defaults.shape, "not the same for all")
        assert(DB:SpecCount(101) == 0, "steps left after a copy")
        -- shared by every profile, or per specialization: never both
        DB:SetShared("Minimap", true); assert(not DB:IsSpecOwn("Minimap") and DB:IsShared("Minimap"), "shared and per specialization")
        DB:SetSpecOwn("Minimap", true); assert(DB:IsSpecOwn("Minimap") and not DB:IsShared("Minimap"), "still shared")
        -- the game does not say which specialization yet: the last one played counts, and nothing is thrown away
        DB:Set(M, "shape", other); SI.GetSpecialization = function() return 0 end
        assert(DB:ApplySpec() == false and M.db.shape == other, "an unknown specialization")
        DB:SetProfile(was); DB:SetProfile("SpecA"); assert(M.db.shape == other, "a login before the game knows")
        SI.GetSpecialization = function() return spec end
        -- the page says whose settings these are
        local page = ns.Config:Show("Minimap"); page:Refresh()
        assert(page.header.PaintDesc, "the page does not say whose settings these are")
        -- one profile's marks do not leak into another
        DB:SetProfile(was); assert(not DB:IsSpecOwn("Minimap"), "marks leaked into another profile")
    end)
    play(1)
    SI.GetSpecialization, SI.GetSpecializationInfo, ns.FEATURES.specSelection = wasSpec, wasInfo, wasSelect
    DB:GetSpecProfiles().current = nil
    DB:SetShared("Minimap", false)
    if DB:GetProfileName() ~= was then DB:SetProfile(was) end
    DB:DeleteProfile("SpecA")
    ns.Config:Show("home")
    assert(ok, err)
end)
try("shared modules", function()
    local DB, M = ns.DB, ns.modules.Minimap
    local was = DB:GetProfileName()
    DB:NewProfile("ShareA"); DB:NewProfile("ShareB")
    DB:SetProfile("ShareA")
    ns.DB:Set(M, "shape", "SQUARE")
    assert(DB:SetShared("Minimap", true) and DB:IsShared("Minimap"), "Minimap was not shared")
    DB:SetProfile("ShareB")
    assert(M.db.shape == "SQUARE", "profile B does not see the shared setting: " .. tostring(M.db.shape))
    ns.DB:Set(M, "shape", "ROUND")
    DB:SetProfile("ShareA")
    assert(M.db.shape == "ROUND", "a change in B did not reach A through the share")
    local snap = DB:SnapshotProfile()
    assert(snap.modules.Minimap ~= nil, "an export leaves out a shared module")
    assert(DB:SetShared("Minimap", false) and not DB:IsShared("Minimap"), "unshare refused")
    assert(M.db.shape == "ROUND", "the active profile lost the shared settings")
    DB:SetProfile("ShareB")
    assert(M.db.shape ~= "ROUND" or M.defaults.shape == "ROUND", "profile B kept the shared value after unsharing")
    DB:SetProfile(was)
    DB:DeleteProfile("ShareA"); DB:DeleteProfile("ShareB")
    local page = ns.Config:Show("profiles")
    local found
    for _, r in ipairs(page.rows) do if r.item.label == "PROFILE_SHARED_PICK" then found = r end end
    assert(found, "no shared modules picker on the Profiles page")
    ns.Config:Show("home")
end)

-- T2-12: the Cooldown Manager plays its ready sound when a real cooldown ends, once for cooldowns ending together
try("cooldown ready sound", function()
    local T = ns.modules.Tracker
    local played, was = {}, ns.Media.PlaySound
    ns.Media.PlaySound = function(_, key) played[#played + 1] = key end
    local clock, wasT = 50, rawget(env, "GetTime")
    rawset(env, "GetTime", function() return clock end)
    T.PlayReady({ readySound = "" })
    assert(#played == 0, "a silent row played a sound")
    T.PlayReady({ readySound = "AlertOnYou" })
    T.PlayReady({ readySound = "AlertOnYou" })
    assert(#played == 1 and played[1] == "AlertOnYou", "cooldowns ending together played " .. #played .. " sounds")
    clock = clock + 1
    T.PlayReady({ readySound = "AlertOnYou" })
    assert(#played == 2, "a later cooldown played no sound")
    -- a custom bar icon on a real cooldown plays its row's sound when the swipe ends
    local f = T.customBars and next(T.customBars) and nil
    for _, bar in pairs(T.customBars or {}) do
        for _, icon in ipairs(bar.icons or {}) do f = f or icon end
    end
    if f then
        clock = clock + 1
        local v = T:Viewer("custom1")
        local keep = v.readySound
        v.readySound = "AlertOnYou"
        T.CustomRealCD[f] = "custom1"
        f.Cooldown:GetScript("OnCooldownDone")(f.Cooldown)
        assert(#played == 3 and T.CustomRealCD[f] == nil, "a custom bar cooldown ending played nothing")
        v.readySound = keep
    end
    ns.Media.PlaySound = was
    rawset(env, "GetTime", wasT)
    local page = ns.Config:Show("Tracker")
    local found
    for _, r in ipairs(page.rows) do if r.item.key == "viewers.@.readySound" then found = r end end
    assert(found and found.item.type == "sound", "no ready sound row")
    ns.Config:Show("home")
end)

-- T1-2 click to edit in the world: every Layout box knows its settings page and opens it scoped to its frame
try("layout boxes open their settings", function()
    local mv = ns.modules.Movers
    local missing = {}
    for _, e in ipairs(mv:GetEntries()) do
        local page = mv.SettingsPageOf(e)
        if not (page and ns.options[page]) then missing[#missing + 1] = e.key end
    end
    table.sort(missing)
    assert(#missing == 0, "Layout boxes with no settings page: " .. table.concat(missing, ", "))
    local p1 = mv.OpenSettings({ key = "uf.target" })
    assert(p1 and p1.scope and p1.scope.unit == "target", "uf.target did not open Unit Frames on Target")
    local p2 = mv.OpenSettings({ key = "ab.bar4" })
    assert(p2 and p2.scope and p2.scope.unit == "bar4", "ab.bar4 did not open Bar 4")
    assert(mv.OpenSettings({ key = "em.EncounterWarnings" }), "the warnings banner opened nothing")
    ns.Config:Show("home")
    -- /vortex edit is Vortex's Layout mode; /vortex editmode is Blizzard's Edit Mode
    local opened = false
    local open = ns.EditMode.Open
    ns.EditMode.Open = function() opened = true end
    ns.TestSlash("edit")
    assert(mv:IsUnlocked() and not opened, "/vortex edit did not unlock Layout mode")
    mv:SetUnlocked(false)
    ns.TestSlash("editmode")
    assert(opened, "/vortex editmode did not open Edit Mode")
    ns.EditMode.Open = open
end)
-- every cog popover builds its rows (and none nests another cog); tabs switch
try("cogs and tabs", function()
    local opened = 0
    for _, m in ipairs(ns.moduleList) do
        local page = ns.Config:Show(m.key)
        for _, r in ipairs(page.rows or {}) do
            if r.cog and r.item.cog then -- (link rows reuse the cog slot for their chevron)
                r.cog.onClick(r.cog)
                assert(r.cogContent and #r.cogContent.rows == #r.item.cog, m.key .. ": cog rows missing")
                opened = opened + 1
            end
        end
        if page.tabs then page.tabs.onChange(page.tabs, 2) end
    end
    assert(opened > 10, "expected the style cogs to be reachable, opened " .. opened)
end)
try("an open cog closes up around its rows", function()
    local C, m = ns.Config, ns.modules.GroupFrames
    local page = C:Show("GroupFrames")
    local prefix = "profiles.@.indicators.1."
    local kind, row = C.ItemFor(page, m, prefix .. "kind"), nil
    for _, r in ipairs(page.rows) do if r.item == kind then row = r end end
    local was = ns.Util.DeepCopy(m:Profile("party").indicators[1])
    local function look()
        local out, high = {}, 0
        for _, r in ipairs(row.cogContent.rows) do
            if r:IsShown() then out[(r.item.key or ""):match("[^.]*$")] = true; high = high + r:GetHeight() end
        end
        assert(row.cogContent:GetHeight() == high + 6, ("%d high for %d of rows"):format(row.cogContent:GetHeight(), high))
        return out
    end
    C.SetRowValue(page, m, kind, "hots")
    row.cog.onClick(row.cog)
    assert(look().max and not look().together, "rows of another kind")
    C.SetRowValue(page, m, kind, "spells")
    assert(look().together and not look().max and not look().length, "the rows of picked spells do not come up")
    C.SetRowValue(page, m, C.ItemFor(page, m, prefix .. "style"), "bar")
    assert(look().length, "a bar has a length")
    m:Profile("party").indicators[1] = was
    m.ResetSpots()
    ns.Widgets.HidePopover()
end)
-- the sample plate shows every change, not only when another kind of plate is picked
try("nameplate preview follows the settings", function()
    local M, made = ns.modules.NamePlates, nil
    local build = M.BuildPlate
    M.BuildPlate = function(...) made = build(...); return made end
    local stage = ns.Previews:Create("nameplate", env.CreateFrame("Frame"), M, { scope = { unit = "enemy" } })
    stage:Redraw()
    M.BuildPlate = build
    local was = M:Style("enemy").width
    assert(made.Health:GetWidth() == was, "the sample is not as wide as a plate")
    ns.DB:Set(M, "styles.enemy.width", was + 37)
    stage:Redraw()
    local now = made.Health:GetWidth()
    ns.DB:Set(M, "styles.enemy.width", was)
    assert(now == was + 37, "a wider plate, and the sample stays as it was")
end)
-- search reaches cog sub-options and a result focuses the right tab
try("search", function()
    -- (two words: every word must match, and the module name is part of each row's haystack)
    ns.Config:Search("nameplates outline")
    local rows = ns.Config.results and ns.Config.results.rows or {}
    local hit
    for _, r in ipairs(rows) do
        local k = r.entry and r.entry.item and r.entry.item.key
        if k == "health.outline" or k == "styles.@.health.outline" then hit = hit or r.entry end
    end
    assert(hit, "the nameplate health text outline (a cog option) is not searchable")
    local page = ns.Config:Show("NamePlates")
    page:Focus(hit.item)
    local textTab, n = nil, 0
    for _, item in ipairs(ns.options.NamePlates) do
        if item.type == "tab" then n = n + 1; if item.label == "TAB_TEXT_ICONS" then textTab = n end end
    end
    assert(page.tab == textTab, "focusing a Text-tab option did not switch tabs")
    ns.Config:Search("")
end)
-- layout: the eight parts of the sidebar; every module and built-in page sits in exactly one; every option row is reachable
try("layout coverage", function()
    local C = ns.Config
    local groups, seen = C:Groups(), {}
    assert(#C.GROUPS == 8, "expected 8 parts, have " .. #C.GROUPS)
    local order = {}
    for i, g in ipairs(C.GROUPS) do order[i] = g.key end
    assert(table.concat(order, ",") == "home,layout,frames,bars,combat,windows,helpers,look", "sidebar order " .. table.concat(order, ","))
    for _, g in ipairs(groups) do
        for _, key in ipairs(g.entries) do
            assert(not seen[key], key .. " is listed in two groups")
            seen[key] = g.key
        end
    end
    for _, m in ipairs(ns.moduleList) do
        if not m.hidden then assert(seen[m.key], "module " .. m.key .. " is not in the sidebar") end
    end
    for key in pairs(C.builders) do assert(seen[key], "page " .. key .. " is not in the sidebar") end
    -- every labelled option of every page owns a row (cog options a row in their popover)
    local rows = 0
    for key in pairs(seen) do
        local page = C:Show(key)
        assert(C.navRows[C:RowOf(key)] and C.navRows[C:RowOf(key)]:IsShown(), key .. ": its sidebar row is hidden after Show")
        local schema = ns.options[key] or page.schema
        local owned = {}
        for _, r in ipairs(page.rows or {}) do
            owned[r.item] = true
            for _, sub in ipairs(r.item.cog or {}) do owned[sub] = true end
        end
        for _, item in ipairs(schema or {}) do
            if item.label and item.type ~= "tab" and item.type ~= "header" and item.type ~= "scope" and item.type ~= "preview"
                and item.type ~= "group" then
                assert(owned[item], key .. ": option " .. tostring(item.label) .. " has no row")
                rows = rows + 1
            end
        end
    end
    assert(rows > 200, "only " .. rows .. " option rows reached")
    C:Show("SpellHistory")
    assert(C.navRows.SpellHistory:IsShown(), "showing a page did not unfold its part")
    -- one part is unfolded at a time; a click folds it, another opens the page last seen there
    assert(not C.navRows.UnitFrames:IsShown() and not C.navRows.Chat:IsShown(), "two parts are unfolded")
    C.partRows.bars:GetScript("OnClick")(C.partRows.bars)
    assert(not C.navRows.SpellHistory:IsShown() and C.current == "SpellHistory", "a click on the open part does not fold it")
    C.partRows.windows:GetScript("OnClick")(C.partRows.windows)
    C:Show("Bags"); C:Show("home")
    assert(not C.navRows.Bags:IsShown(), "Home leaves a part unfolded")
    C.partRows.windows:GetScript("OnClick")(C.partRows.windows)
    assert(C.current == "Bags", "a part does not open where you were: " .. tostring(C.current))
    local n = 0
    for _, list in ipairs({ C.navRows, C.partRows }) do for _, r in pairs(list) do if r:IsShown() and r.fixed then n = n + 1 end end end
    assert(n == 8, n .. " things to choose from first")
    C:Show("home")
end)
try("the simple view says what it leaves out", function()
    local C, ui = ns.Config, ns.DB.sv.global.ui
    local page = C:Show("CastBars")
    assert(not (page.more and page.more:IsShown()), "every setting shows, and more are offered")
    C:SetSimple(true)
    assert(page.more and page.more:IsShown(), "nothing says that settings are left out")
    page.more.onClick()
    assert(ui.simple == false and not page.more:IsShown(), "the click does not show them")
    C:Show("home")
end)
-- Vortex Studio (docs/STUDIO.md): the frames on the canvas, their parts listed, a part opens only its rows
try("studio: unit frames", function()
    local C, S = ns.Config, ns.Config.Studio
    local function has(list, v) for _, x in ipairs(list) do if x == v then return true end end end
    assert(has(S.PrefixesFor("units.@.width"), "height") and has(S.PrefixesFor("units.@.bar"), "absorb"), "part prefixes")
    assert(S.Matches("units.@.portraitSize", { "portrait" }) and S.Matches("units.@.bar.texture", { "bar" })
        and not S.Matches("units.@.barrier", { "bar" }), "a part takes its own keys and only those")
    -- a text brings its font, size and place rows, and "power" text never takes the power bar's rows
    local function keysOf(module, id)
        local keys = {}
        for _, it in ipairs(S.Schema(module, id)) do if it.key then keys[it.key] = true end end
        return keys
    end
    local keys = keysOf("UnitFrames", "units.@.tags.power")
    assert(keys["units.@.tags.power"] and keys["units.@.power.font"], "the power text lacks its format or font row")
    for k in pairs(keys) do assert(not k:find("powerBar", 1, true), "the power text took " .. k) end
    assert(keysOf("UnitFrames", "classPower.height")["classPower.show"], "a part of its own section opens nothing")
    local page = S.Open("UnitFrames", "target")
    assert(C.current == "studio" and page.set.view.value == "pair", "a click on Open Studio, with the target picked")
    local st = page.set
    assert(st.stages.player:IsShown() and st.stages.target:IsShown(), "Player and Target are not both on the canvas")
    assert(st.current and st.current.id == "units.@.width", "nothing is open from the start")
    local function row(unit, id)
        for _, r in ipairs(page.rowPool) do if r:IsShown() and r.part.unit == unit and r.part.id == id then return r end end
    end
    for _, k in ipairs({ "player|units.@.width", "player|units.@.bar", "player|units.@.powerBar", "player|units.@.tags.health",
        "target|units.@.tags.name", "target|units.@.portrait" }) do
        assert(row(k:match("^(.-)|(.+)$")), "the parts list misses " .. k)
    end
    -- choosing the target's health bar opens the target's health-bar rows and nothing else
    row("target", "units.@.bar"):Click()
    local p = st.pages["units.@.bar"]
    assert(p and p:IsShown() and p.scope.unit == "target", "the inspector is not the target's")
    local n = 0
    for _, r in ipairs(p.rows) do
        local k = r.item and r.item.key
        if k then
            n = n + 1
            assert(S.Matches(k, { "bar", "absorb" }), "the health bar inspector shows " .. k)
        end
    end
    assert(n >= 6, "the health bar inspector has only " .. n .. " rows")
    assert(page.sel:IsShown(), "the chosen part has no outline")
    -- the wheel over a part sizes it, and opens it
    local text
    for _, hot in ipairs(st.stages.target.hots) do if hot.key == "units.@.tags.health" and hot:IsShown() then text = hot end end
    local u = ns.modules.UnitFrames.db.units.target
    local size = u.health.size
    text:GetScript("OnMouseWheel")(text, 1)
    assert(u.health.size == size + 1 and st.current.id == "units.@.tags.health" and st.current.unit == "target", "the wheel does nothing here")
    text:GetScript("OnMouseWheel")(text, -1)
    -- another frame replaces the pair
    p = st.pages["units.@.tags.health"]
    page:Pick("UnitFrames", "focus")
    assert(st.stages.focus:IsShown() and not st.slots.player:IsShown(), "the frame picker did not swap the canvas")
    assert(st.current.unit == "focus" and not p:IsShown(), "the last frame's settings are still open")
    row("focus", "units.@.bar"):Click()
    assert(st.pages["units.@.bar"].scope.unit == "focus" and st.pages["units.@.bar"]:IsShown(), "the focus shows the target's settings")
    page.header.action.onClick()
    assert(C.current == "UnitFrames" and C.pages.UnitFrames.scope.unit == "focus", "All settings does not lead to the same frame")
    C.pages.UnitFrames:SelectUnit("player")
end)
try("studio: nameplates and group frames", function()
    local C, S = ns.Config, ns.Config.Studio
    for _, case in ipairs({ { "NamePlates", "friendly", "styles.@.nameTag", "UF_TAG_NAME" },
        { "GroupFrames", "raid", "profiles.@.powerBar.height", "UF_POWER_BAR" } }) do
        local module, unit, key, section = unpack(case)
        C:Show(module)
        local h = C.pages[module].header
        assert(h.studio and h.studio:IsShown(), "no way into the Studio from " .. module)
        local page = S.Open(module, unit)
        local st = page.set
        assert(st.kind.module == module and st.view.value == unit and st.slots[unit]:IsShown(), module .. ": another frame is on the canvas")
        assert(S.SectionOf(module, key) == section, tostring(S.SectionOf(module, key)))
        -- a click on the part of the sample
        local stage, hot = st.stages[unit], nil
        for _, x in ipairs(stage.hots) do if x.key == key and x:IsShown() then hot = hot or x end end
        assert(hot, module .. ": no " .. key .. " on the sample")
        stage.onHot(key, hot)
        assert(st.current.id == section and st.pages[section]:IsShown() and page.sel:IsShown(), module .. ": it opens nothing")
        local mine = {}
        for _, r in ipairs(st.pages[section].rows) do mine[r.item.key or ""] = true end
        assert(mine[key] and not mine["styles.@.width"] and not mine["profiles.@.width"], "the rows of that part, and only those")
        -- every part of the list opens
        for i = 1, #page.rowPool do
            local r = page.rowPool[i]
            if r:IsShown() and r.part.id then
                r:Click()
                assert(#st.pages[r.part.id].rows > 0, module .. ": nothing under " .. r.part.label)
            end
        end
    end
    C:Show("home")
end)
-- design v4: the wheel over a preview part sizes it; it knows which setting each part's key means
try("wheel sizes a part", function()
    local D = ns.PreviewDrag
    assert(D.WheelKey("units.@.tags.health")[1] == "units.@.health.size", "a text's wheel does not size its font")
    assert(D.WheelKey("units.@.auras.debuffs")[1] == "units.@.auras.debuffSize", "debuffs do not size their own icons")
    assert(D.WheelKey("bars.@.width")[1] == "bars.@.size", "a bar's wheel does not look for its size")
    local C, m = ns.Config, ns.modules.UnitFrames
    local page = C:Show("UnitFrames")
    local u = m.db.units[page.scope.unit]
    page.scope.mode = "this"
    local before = u.health.size
    assert(D.WheelSize(page, m, "units.@.tags.health", 1), "the wheel found no health text size row")
    assert(u.health.size == before + 1, "the health text size did not grow (" .. tostring(page.scope.unit) .. ")")
    D.WheelSize(page, m, "units.@.tags.health", -1)
    assert(u.health.size == before, "the health text size did not come back")
    C:Show("home")
end)
-- T1-1: the wheel sizes a part on every family's preview, not only Unit Frames (falls back to the part's quick bar)
try("wheel sizes every family", function()
    local D, C = ns.PreviewDrag, ns.Config
    assert(D.WheelKey("bars.@.iconSize", { "bars.@.icon", "bars.@.iconSize" })[1] == "bars.@.iconSize", "own size first")
    local w = D.WheelKey("bars.@.nameLength", { "bars.@.text.show", "bars.@.text.size" })
    assert(w[1] == "bars.@.text.size", "a text part does not wheel its font size")
    local missing, total = {}, 0
    for key, schema in pairs(ns.options) do
        local hasPreview
        for _, it in ipairs(schema) do if it.type == "preview" then hasPreview = true end end
        local m = ns.modules[key]
        if hasPreview and m then
            local page = C:Show(key)
            local pane = page and page.preview
            for _, hot in ipairs(pane and pane.hots or {}) do
                if hot.key and hot.quick then
                    total = total + 1
                    if page.scope then page.scope.mode = "this" end
                    if D.WheelSize(page, m, hot.key, 1, hot.quick) then D.WheelSize(page, m, hot.key, -1, hot.quick)
                    else missing[#missing + 1] = key .. ":" .. hot.key end
                end
            end
        end
    end
    C:Show("home")
    table.sort(missing)
    assert(total > 30, "too few preview parts seen (" .. total .. ")")
    assert(#missing <= math.floor(total / 4), "parts the wheel cannot size: " .. table.concat(missing, ", "))
    if #missing > 0 then print("  wheel: no size for " .. table.concat(missing, ", ")) end
end)
-- buffs and debuffs size and sit on their own (debuffSize 0 = as big as buffs)
try("aura groups apart", function()
    local UF = ns.modules.UnitFrames
    local a = { size = 20, debuffSize = 0 }
    assert(UF.AuraSize(a, "debuffs") == 20 and UF.AuraSize(a, "buffs") == 20, "debuffs did not follow the buff size")
    a.debuffSize = 30
    assert(UF.AuraSize(a, "debuffs") == 30 and UF.AuraSize(a, "buffs") == 20, "the debuff size is not its own")
    local d = UF.defaults.units.player.auras
    assert(d.debuffSize == 0 and d.buffX == 0 and d.debuffY == 0, "the new aura settings change the default look")
end)
-- design v4: a click on a preview part marks its section "Editing: <frame> › <section>"; the next click moves the mark
try("editing mark", function()
    local C = ns.Config
    local page = C:Show("UnitFrames")
    page:SelectUnit("player")
    assert(page:FocusKey("units.@.auras.size"), "no auras size row")
    local a = page.editingCard
    assert(a and a.editingText and a.editingText:IsShown()
        and (rawget(a.editingText, "__text") or ""):find(page.scope:Label(), 1, true),
        "the auras section is not marked as being edited")
    assert(page:FocusKey("units.@.bar.color"), "no health colour row")
    -- the quick-edit bar of a text holds its own controls (show, size, place, offsets, outline), not the bar's
    local pop, n = C.QuickEdit(page, ns.modules.UnitFrames, "units.@.tags.health", page.header)
    assert(pop and n >= 5, "the health text quick bar has " .. tostring(n) .. " controls")
    ns.Widgets.HidePopover()
    local _, nb = C.QuickEdit(page, ns.modules.UnitFrames, "units.@.auras.buffs", page.header)
    assert(nb and nb >= 2, "the buffs quick bar has " .. tostring(nb) .. " controls") -- (player auras start off: the rest wait)
    ns.Widgets.HidePopover()
    assert(page.editingCard ~= a and not a.editingText:IsShown(), "the mark did not move to the next section")
    C:Show("home")
end)
-- design v4 (owner): a text's content is picked from plain choices, never typed as tag codes; a hand-made format
-- stays, as "Custom format" with its box shown only then
try("text pickers", function()
    local Opt, L = ns.Opt, ns.L
    local m = { db = { units = { player = { tags = { health = "[health:percent]" } } } } }
    local pick, custom = Opt.Shows("units.@.tags.health", "UF_SHOWS", "health", "nowhere")
    assert(pick.type == "select" and custom.type == "input", "the picker is not a choice list")
    local list = pick.values(m)
    local labels = {}
    for _, e in ipairs(list) do labels[#labels + 1] = L[e.label] or e.label end
    assert(#list >= 5 and not table.concat(labels, " "):find("%[", 1, false), "a choice reads as a tag code")
    assert(custom.hidden(m, "player"), "the format box shows for a plain choice")
    m.db.units.player.tags.health = "[health:current] / [name]"
    assert(not custom.hidden(m, "player"), "a hand-made format lost its box")
    local C = ns.Config
    local page = C:Show("UnitFrames")
    page:SelectUnit("player")
    local inputs = 0
    for _, row in ipairs(page.rows or {}) do
        local k = row.item.key
        if row.item.type == "input" and k and k:find("tags", 1, true) and not row.hiddenState then inputs = inputs + 1 end
    end
    assert(inputs == 0, inputs .. " tag text boxes show on Unit Frames")
    local _, n = C.QuickEdit(page, ns.modules.UnitFrames, "units.@.tags.health", page.header)
    assert(n and n >= 6, "the health text quick bar lost its picker")
    ns.Widgets.HidePopover()
    C:Show("home")
end)
-- every page opens (with VUI_SV, on a real player's settings): no page errors while it is built or shown
try("every page opens", function()
    local C = ns.Config
    C:Show("home")
    local bad = {}
    local n = 0
    for _, g in ipairs(C:Groups()) do
        for _, key in ipairs(g.entries) do
            n = n + 1
            local ok, e = pcall(C.Show, C, key)
            if not ok then bad[#bad + 1] = key .. ": " .. tostring(e) end
        end
    end
    assert(n > 30, "only " .. n .. " pages listed")
    C:Show("home")
    assert(#bad == 0, table.concat(bad, "\n"))
end)
-- Forever has no Mythic+ (owner, 5 Dec): no row on any listed page names it there
try("nothing forever lacks on forever", function()
    if ns:Supports("mythicplus") then return end
    local C, L = ns.Config, ns.L
    local found = {}
    local function walk(key, list)
        for _, item in ipairs(ns:FilterSchema(list or {})) do
            for _, f in ipairs({ "label", "desc", "text" }) do
                local v = type(item[f]) == "string" and (L[item[f]] or item[f]) or ""
                local low = v:lower()
                -- systems Forever lacks (Core/Flavor.lua): Mythic+, arenas, Great Vault, warband bank, housing, crests
                local hit = v:find("Mythic+", 1, true)
                for _, w in ipairs({ "keystone", "arena", "great vault", "warband", "housing", "crest", "adventure guide",
                    "m+", " rune", "holy power", "upgrade track", "empower", "evoker", "monk", "death knight",
                    "demon hunter" }) do
                    if low:find(w, 1, true) then hit = true end
                end
                if hit then
                    found[#found + 1] = key .. ": " .. tostring(item[f])
                end
            end
            if type(item.cog) == "table" then walk(key, item.cog) end
        end
    end
    for _, g in ipairs(C:Groups()) do
        for _, key in ipairs(g.entries) do
            local ok, schema = pcall(C.SchemaOf, C, key)
            if ok and type(schema) == "table" then walk(key, schema) end
        end
    end
    -- and no class or power Forever does not have in the lists Vortex offers
    for _, c in ipairs(ns.Theme.CLASSES) do
        if c == "DEATHKNIGHT" or c == "MONK" or c == "DEMONHUNTER" or c == "EVOKER" then found[#found + 1] = "class " .. c end
    end
    for _, p in ipairs(ns.Theme.POWERS) do
        if not ns:HasPower(p) then found[#found + 1] = "power " .. p end
    end
    local UF = ns.modules.UnitFrames
    if UF.ClassPowerKind("PALADIN", nil, "MANA") ~= nil then found[#found + 1] = "holy power on Forever" end
    if UF.ResourceSample("HUNTER").powerToken ~= "MANA" then found[#found + 1] = "hunter focus on Forever" end
    assert(#found == 0, "rows naming what Forever lacks:\n  " .. table.concat(found, "\n  "))
end)
-- search: multi-word queries, group names and built-in pages
try("search pages and groups", function()
    local C = ns.Config
    local function find(q, pred)
        C:Search(q)
        for _, r in ipairs(C.results.rows) do if r:IsShown() and pred(r.entry) then return r.entry end end
    end
    assert(find("unit frames texture", function(e) return e.key == "UnitFrames" and e.item end), "multi-word search failed")
    assert(find("export", function(e) return e.key == "profiles" and e.item end), "profiles page rows are not searchable")
    local e = find(ns.L.RAIL_HELPERS:lower(), function(x) return x.key == "Automation" end)
    assert(e, "a rail group name does not find its pages")
    assert(find("hp", function(x) return x.item and (ns.L[x.item.label] or ""):lower():find("health") end),
        "the synonym hp does not find health options")
    -- typed words are highlighted in the results; arrows pick a result and Enter opens it
    local hl = C.SearchHighlight("Health text", { "hea", "ex" })
    assert(hl:find("|cff%x%x%x%x%x%xHea|r") and hl:find("|cff%x%x%x%x%x%xex|r"), "search words are not highlighted: " .. hl)
    assert(C.SearchHighlight("Width", { "zz" }) == "Width", "a label without the word changed")
    C:Search("nameplates")
    C:SearchMove(1); C:SearchMove(1); C:SearchMove(-1)
    assert(C.results.sel == 1 and C.results.rows[1].selected, "arrow keys do not pick a result")
    assert(C:SearchEnter() and not C.results:IsShown(), "Enter did not open the picked result")
    C:Search("")
end)
-- Simple view: fine-tuning rows hide, a jump to one shows it again, switching back shows everything
try("footer fit", function()
    -- the "changes save automatically" sentence gives way when the bar has no room; the slider box grows with the font
    ns.Config:Show("General")
    local ft = ns.Config.frame.footer
    -- design v3: the bar never says "saved" (changes always save); the status line only speaks for a warning
    ft:SetWidth(1300); ft:Arrange()
    assert(not ft.saved and not ft.layout and not ft.test, "the slim footer")
    ns.Config:SetStatus("x", "state.warning")
    assert(ft.status:IsShown(), "a warning shows in the footer")
    ns.Config:SetStatus("x")
    assert(not ft.status:IsShown(), "a plain status stays out of the footer")
    local was = ns.Theme.settings.fontScale
    ns.Theme.settings.fontScale = 1.3
    local sl = ns.Widgets:Slider(ns.Config.frame, 0, 1, 0.05, true)
    assert(sl.box:GetWidth() == 60, "slider box at font x1.3: " .. tostring(sl.box:GetWidth()))
    ns.Theme.settings.fontScale = was
end)

try("simple view", function()
    local C = ns.Config
    assert(C.IsAdvanced({ key = "styles.@.cast.gap" }) and C.IsAdvanced({ key = "units.@.tags.name" })
        and not C.IsAdvanced({ key = "styles.@.width" }) and not C.IsAdvanced({ key = "x", advanced = false }), "advanced rows")
    local page = C:Show("NamePlates")
    local function hidden() local n = 0; for _, r in ipairs(page.rows) do if r.hiddenState then n = n + 1 end end; return n end
    local before = hidden()
    C:SetSimple(true)
    assert(hidden() > before + 5, "Simple view hid nothing")
    local adv
    for _, r in ipairs(page.rows) do if r.hiddenState and C.IsAdvanced(r.item) and r.item.key then adv = r; break end end
    page:Focus(adv.item)
    assert(not adv.hiddenState, "a jump to a hidden row did not show it")
    C:SetSimple(false)
    assert(hidden() == before, "leaving Simple view did not bring every row back")
end)
-- resets: a row, a card and a whole module go back to their defaults; the module keeps its on/off state
try("resets", function()
    local C, U = ns.Config, ns.Util
    local m = ns.modules.NamePlates
    local page = C:Show("NamePlates")
    local row
    for _, r in ipairs(page.rows) do if r.item.key == "bar" then row = r end end
    assert(row and row.reset, "the nameplate texture row has no reset arrow")
    ns.DB:Set(m, "bar", "Neon")
    assert(row:IsModified(), "a changed row is not reported as modified")
    scripts[row].OnMouseUp(row, "RightButton")
    assert(m.db.bar == m.defaults.bar, "right-click did not reset the row")
    ns.DB:Set(m, "bar", "Neon")
    if page.tabs then page.tabs.onChange(page.tabs, 1) end
    page:Layout()
    assert(row.card.reset and row.card.reset:IsShown(), "the card reset button is hidden on a changed card")
    row.card.reset.onClick(row.card.reset); row.card.reset.onClick(row.card.reset)
    assert(m.db.bar == m.defaults.bar, "the card reset did not reset its rows")
    local enabled = m.db.enabled
    ns.DB:Set(m, "bar", "Tube"); ns.DB:Set(m, "health.size", 17)
    local hb = page.header.reset
    hb.onClick(hb); hb.onClick(hb)
    assert(m.db.bar == m.defaults.bar and m.db.health.size == m.defaults.health.size, "module reset missed keys")
    assert(m.db.enabled == enabled, "module reset changed the enabled state")
    assert(U.Equal({ a = 1, b = { 2 } }, { a = 1, b = { 2 } }) and not U.Equal({ a = 1 }, { a = 1, b = 2 }), "U.Equal")
end)
-- hover preview: pointing at a picker entry writes only the profile table, silently, and leaving restores it
try("hover preview", function()
    local C = ns.Config
    local m = ns.modules.NamePlates
    local page = C:Show("NamePlates")
    assert(page.pinned and page.preview, "NamePlates has no pinned preview")
    local row
    for _, r in ipairs(page.rows) do if r.item.key == "bar" then row = r end end
    local before, fired = m.db.bar, 0
    local probe = {}
    ns.Events:Listen("VUI_SETTING_CHANGED", probe, function() fired = fired + 1 end)
    row.control.onHover(row.control, "Neon")
    assert(m.db.bar == "Neon", "hover did not reach the preview's settings")
    row.control.onHover(row.control, "Tube")
    row.control.onHover(row.control, nil)
    assert(m.db.bar == before, "hover was not undone")
    assert(fired == 0, "hover fired VUI_SETTING_CHANGED")
    row.control.onHover(row.control, "Neon")
    C.EndHoverPreview()
    assert(m.db.bar == before, "EndHoverPreview did not restore")
    -- the pinned card folds and sticks
    page.pinned.fold.onClick(page.pinned.fold)
    assert(page.pinned.collapsed and not page.pinned.pane:IsShown(), "the preview did not fold")
    page.pinned.fold.onClick(page.pinned.fold)
    assert(page.pinned:IsShown() and page.pinned.pane:IsShown(), "the preview did not open again")
end)

-- GUI polish plan §8, performance budget: a page is built once and reused (opening it again makes nothing new),
-- no page grows past its frame budget, and nothing in the settings window runs an OnUpdate while it is idle
try("settings window performance budget", function()
    local C = ns.Config
    C:Show("home")
    local function under(fr, root)
        local p = fr
        while p do if p == root then return true end; p = Geo.parent[p] end
        return false
    end
    local function visible(fr)
        local p = fr
        while p do if rawget(p, "__shown") == false then return false end; p = Geo.parent[p] end
        return true
    end
    local FRAME_BUDGET = 2400 -- frames one page may own; Unit Frames has about 2100 since every text lists all its options (design v4)
    local worst, worstKey = 0, nil
    local keys = {}
    for _, g in ipairs(C:Groups()) do for _, key in ipairs(g.entries) do keys[#keys + 1] = key end end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local page = C:Show(key)
        local n = 0
        for _, fr in ipairs(frames) do if under(fr, page) then n = n + 1 end end
        if n > worst then worst, worstKey = n, key end
        -- (the Studio holds the parts of three pages, each made when it is first opened: here, by its test, all of them)
        local budget = key == "studio" and 1.5 * FRAME_BUDGET or FRAME_BUDGET
        assert(n <= budget, ("%s owns %d frames (budget %d)"):format(key, n, budget))
        C:Show("home")
        local f1 = #frames
        C:Show(key)
        assert(#frames == f1, key .. " made new frames when opened again: pages must be reused")
        -- idle: nothing visible on the page runs an OnUpdate, except a live preview's sample (a cast bar filling)
        local busy = {}
        for _, fr in ipairs(frames) do
            if scripts[fr] and scripts[fr].OnUpdate and under(fr, page) and visible(fr)
                and not (page.pinned and under(fr, page.pinned)) then
                busy[#busy + 1] = tostring(rawget(fr, "__type") or "Frame")
            end
        end
        assert(#busy == 0, key .. ": " .. #busy .. " visible frames run an OnUpdate while idle (" .. table.concat(busy, ", ") .. ")")
    end
    print(("  performance budget: %d pages, largest %s with %d frames"):format(#keys, tostring(worstKey), worst))
end)

try("rows are made with their tab", function()
    local C, m = ns.Config, ns.modules.NamePlates
    local kept, last = C.pages.NamePlates, ns.DB.sv.global.ui.lastTab
    if kept then kept:Hide() end
    C.pages.NamePlates, ns.DB.sv.global.ui.lastTab = nil, {}
    local ok, err = pcall(function()
        local page = lazyShow(C, "NamePlates")
        assert(#page.tabList > 2, "a page with tabs is needed here")
        local first, all = #page.rows, 0
        for _, e in ipairs(page.items) do if e.item.type ~= "group" then all = all + 1 end end
        assert(first > 0 and first < all / 2, ("%d of %d rows are made for the first tab"):format(first, all))
        -- what is changed on a tab nobody has opened is counted, and its row found
        local entry
        for _, e in ipairs(page.items) do
            if e.tab == 3 and not e.note and e.item.type == "toggle" and e.item.key and not e.item.key:find("@", 1, true)
                and not C.Page.Hides(page, e) then entry = entry or e end
        end
        if entry then
            assert(not entry.row, "tab 3 is there already")
            local before, was = C.ChangedCount(page), ns.Util.GetPath(m.db, entry.item.key)
            ns.DB:Set(m, entry.item.key, not was)
            assert(math.abs(C.ChangedCount(page) - before) == 1, "a change on an unopened tab is not counted")
            page:FocusKey(entry.item.key)
            assert(page.tab == 3 and entry.row and entry.row:IsShown() and entry.row.card:IsShown(), "its row does not come up")
            assert(entry.row.control.value == not was, "a new row does not show its value")
            ns.DB:Set(m, entry.item.key, was)
        end
        -- another tab: its rows, once, and the order is the schema's whichever tab came first
        page.tabs.onChange(page.tabs, #page.tabList)
        page.tabs.onChange(page.tabs, 2)
        local n = #page.rows
        page.tabs.onChange(page.tabs, #page.tabList)
        assert(#page.rows == n and n > first, "a tab is made again, or not at all")
        local tab = 0
        for _, card in ipairs(page.cards) do
            assert(card.tab >= tab, "the sections are out of order")
            tab = card.tab
            assert(card.tab == page.tab or not card:IsShown(), "a section shows on another tab")
        end
        page:Hide()
    end)
    C.pages.NamePlates, ns.DB.sv.global.ui.lastTab = kept, last
    C:Show("home")
    assert(ok, err)
end)

try("the full report says how long each settings page takes to open", function()
    local timers, was, clock = env.C_Timer, env.C_Timer.NewTicker, 0
    local tick, over
    timers.NewTicker = function(_, fn) tick = fn; return { Cancel = function() over = true end } end
    local precise = rawget(env, "GetTimePreciseSec")
    rawset(env, "GetTimePreciseSec", function() clock = clock + 0.025; return clock end)
    -- right after a login the settings are not loaded yet (25 Dec, Retail: it said it was checking, and did nothing)
    local C, load, groups = ns.Config, ns.Launcher.Load, ns.Config.Groups
    C.loaded, C.Groups = nil, nil
    ns.Launcher.Load = function() C.loaded, C.Groups = true, groups; return true end
    local started = ns.DevDiag:AuditPages(function() end)
    ns.Launcher.Load, C.loaded, C.Groups = load, true, groups
    assert(started, "the page walk does not start before the settings were open once")
    local got
    assert(ns.DevDiag:AuditPages(function(r) got = r end), "the page walk did not start")
    while not over do tick() end
    timers.NewTicker = was; rawset(env, "GetTimePreciseSec", precise)
    local pages = got.perf.pages
    assert(#pages > 30 and pages[1].ms == 25, "no opening times in the report")
    assert(got.text:find(#pages .. " pages open in " .. #pages * 25 .. " ms, the slowest: ", 1, true), "the report does not say it")
end)

-- (25 Dec, Retail: a row of the Combat Text page was called ESSENCE)
try("a power's name in the game's own words", function()
    local names = { POWER_TYPE_ESSENCE = "Essence", COMBO_POINTS = "Combo |4Point:Points;", ARCANE_CHARGES_POWER = "Arcane |4Charge:Charges;",
        MANA = "Mana" }
    local was = {}
    for k, v in pairs(names) do was[k] = rawget(env, k); rawset(env, k, v) end
    was.COMBO_POINTS_POWER, was.ESSENCE = rawget(env, "COMBO_POINTS_POWER"), rawget(env, "ESSENCE")
    rawset(env, "COMBO_POINTS_POWER", nil); rawset(env, "ESSENCE", nil)
    local name = ns.Theme.PowerName
    local got = table.concat({ name("ESSENCE"), name("COMBO_POINTS"), name("ARCANE_CHARGES"), name("MANA"), name("NO_SUCH_POWER") }, ", ")
    for k in pairs(names) do rawset(env, k, was[k]) end
    rawset(env, "COMBO_POINTS_POWER", was.COMBO_POINTS_POWER); rawset(env, "ESSENCE", was.ESSENCE)
    assert(got == "Essence, Combo Points, Arcane Charges, Mana, NO_SUCH_POWER", got)
end)

-- GUI polish plan §8: every text colour reads at 4.5:1 or better on every surface the window uses (WCAG AA)
try("text contrast", function()
    local T = ns.Theme
    local function lum(r, g, b)
        local function ch(v) return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
        return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)
    end
    for _, surface in ipairs({ "bg.base", "bg.raised", "bg.hover", "bg.sunken" }) do
        local br, bg, bb = T:Color(surface)
        for _, token in ipairs({ "text.primary", "text.secondary", "text.muted" }) do
            local r, g, b, a = T:Color(token)
            a = a or 1
            local fr, fg, fb = br + (r - br) * a, bg + (g - bg) * a, bb + (b - bb) * a
            local l1, l2 = lum(fr, fg, fb), lum(br, bg, bb)
            local ratio = (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05)
            assert(ratio >= 4.5, ("%s on %s is %.2f:1 (needs 4.5)"):format(token, surface, ratio))
        end
    end
end)

-- GUI polish plan §8: Undo takes back the last change made in the window; a module that is off shows one banner
try("settings undo and module-off banner", function()
    local C, U = ns.Config, ns.Util
    local page = C:Show("Quests")
    local m = ns.modules.Quests
    local row
    for _, r in ipairs(page.rows) do
        local it = r.item
        if it.type == "toggle" and it.key and not it.set and not it.reload and not it.key:find("@", 1, true)
            and r.control and r.control.onChange and it.key ~= "enabled" then row = r; break end
    end
    assert(row, "no plain toggle row on Quests")
    local key = row.item.key
    local before = U.GetPath(m.db, key)
    for i = #C.undo, 1, -1 do C.undo[i] = nil end
    row.control.onChange(row.control, not before)
    assert(U.GetPath(m.db, key) == not before, "the toggle did not change its setting")
    assert(C:CanUndo() and C.undo[#C.undo].label, "the change was not recorded for Undo")
    assert(C:Undo() and U.GetPath(m.db, key) == before, "Undo did not put the old value back")
    assert(not C:CanUndo() and not C:Undo(), "Undo with nothing left must do nothing")
    -- the banner
    local keep = rawget(m, "IsEnabled")
    m.IsEnabled = function() return false end
    page:Layout()
    assert(page.offBanner and page.offBanner:IsShown(), "a module that is off shows no banner")
    m.IsEnabled = keep
    page:Layout()
    assert(not page.offBanner:IsShown(), "the banner stays after the module is on again")
end)

-- design v2 "Forge": smooth corners keep the fill's API, the window art follows its switch, Arrange opens Layout
try("design v2: rounded fills, window art, arrange my UI", function()
    local Skin = ns.Skin
    local f = env.CreateFrame("Frame"); f:SetSize(100, 40)
    local t = f:CreateTexture(nil, "BACKGROUND")
    Skin:RoundFill(f, t, 6)
    t:Hide()
    t:Show(); t:SetVertexColor(0.2, 0.3, 0.4, 0.5); t:SetAlpha(0.5)
    t:SetGradient("HORIZONTAL", env.CreateColor(1, 0, 0, 1), env.CreateColor(0, 0, 1, 1))
    Skin:Panel(f, "raised", { round = 10, border = "border.subtle" })
    assert(Skin:GetRound(f) == 10, "Panel round")
    Skin:Panel(f, "raised", { round = 0 }); Skin:HidePanel(f)
    assert(Skin:GetRound(f) == 0, "square again")
    local C = ns.Config
    local win = C.frame or C:Build()
    local th = ns.Theme.settings
    th.windowArt = true; win:PaintArt()
    assert(win.surface:IsShown() and win.corners[1]:IsShown(), "window art hidden with Window art on")
    th.windowArt = false; win:PaintArt()
    assert(not win.surface:IsShown() and not win.corners[1]:IsShown(), "window art shown with Window art off")
    th.windowArt = true; win:PaintArt()
    -- Arrange my UI: opens Layout mode (Vortex movers, else Edit Mode); with a reload pending it comes after it
    local mv = ns.modules.Movers
    local unlocked, edited = nil, 0
    local keepSet, keepOpen = mv.SetUnlocked, ns.EditMode.Open
    mv.SetUnlocked = function(_, on) unlocked = on end
    ns.EditMode.Open = function() edited = edited + 1 end
    assert(C:OpenLayout() and (unlocked == true or edited == 1), "Arrange did not open Layout mode")
    local I = ns.Config.Installer or {}
    if I.Finish then
        local keepReload = rawget(env, "ReloadUI")
        local reloaded = false
        rawset(env, "ReloadUI", function() reloaded = true end)
        I.reload = true
        I:Finish(true)
        assert(not reloaded, "Finish reloads by itself: the game blocks that after settings were written (23 Dec report)")
        local ask = ns.Widgets:AskReload(); ask.go.onClick(); ask:Hide()
        assert(reloaded and ns.DB.sv.global.ui.arrangeOnLoad == true, "a pending reload lost the Arrange request")
        ns.DB.sv.global.ui.arrangeOnLoad = nil
        I.reload = false
        rawset(env, "ReloadUI", keepReload)
    end
    mv.SetUnlocked, ns.EditMode.Open = keepSet, keepOpen
end)
-- card pickers: every kind opens, filters, renders cards and picks
try("media pickers", function()
    local W = ns.Widgets
    for _, kind in ipairs({ "font", "statusbar", "sound" }) do
        local d = W:MediaPicker(env.CreateFrame("Frame"), kind, function() return ns.Media:List(kind) end)
        local picked
        d.onChange = function(_, v) picked = v end
        d:SetValue(ns.Media:List(kind)[1].value)
        scripts[d].OnClick(d)
        assert(d.open, kind .. " picker did not open")
        local p = ns.Widgets.MediaPickerPopup()
        assert(#p.visible == #ns.Media:List(kind), kind .. ": not every entry is listed")
        p.filter.onChange(p.filter, p.filters[2].value)
        assert(#p.visible > 0 and #p.visible <= #ns.Media:List(kind), kind .. ": filter emptied the list")
        local card = p.cards[1]
        assert(card and card:IsShown(), kind .. ": no card rendered")
        scripts[card].OnClick(card)
        assert(picked == card.item.value, kind .. ": clicking a card did not pick it")
    end
    assert(ns.Media:List("sound")[1].value == "" and ns.Media:List("sound")[1].label == ns.L.MEDIA_SOUND_NONE,
        "sound lists start with None (silent), so a blank sound shows a label")
    assert(#ns.Media:List("sound") >= 2 and ns.Media:Voice("Jim", 3):find("Countdown\\Jim\\3.ogg", 1, true), "sounds")
end)
-- previews: every kind builds and redraws with its module's settings, and with a unit picked
try("previews", function()
    local n = 0
    for kind, def in pairs(ns.Previews.kinds) do
        local m = assert(ns.modules[def.module], kind .. " preview names no module")
        if not m.placeholder then
            local stage = ns.Previews:Create(kind, env.CreateFrame("Frame"), m, { scope = { unit = "target" } })
            stage:Redraw()
            for _, st in ipairs(ns.Previews:States(kind) or {}) do stage.states[st.key] = true end
            stage:Redraw()
            n = n + 1
        end
    end
    assert(n >= 10, "expected a preview for every module with an on-screen element to style, have " .. n)
    -- a preview only where an on-screen element is styled (as in EllesmereUI); list and behaviour pages carry none
    for _, key in ipairs({ "CooldownText", "CombatText", "NamePlates", "UnitFrames", "ActionBars", "CastBars", "DamageMeter" }) do
        assert(ns.Config:Show(key).pinned, key .. " has no preview")
    end
    for _, key in ipairs({ "SpellHistory", "Minimap", "ItemLevel", "Skins", "AFK", "Chat", "Bags", "Quests" }) do
        if ns.Config:EntryExists(key) then assert(not ns.Config:Show(key).pinned, key .. " has a preview it does not need") end
    end
    -- the samples wear the player's own spells when the bars hold at least four, the stock art otherwise
    do
        local P = ns.Previews
        local stock = P.SAMPLE.icons[1]
        local oa, osp = rawget(env, "C_ActionBar"), rawget(env, "C_Spell")
        local bar = { GetActionInfo = function(slot) if slot <= 6 then return "spell", 1000 + slot end end,
            GetActionTexture = function(slot) return "real" .. slot end }
        rawset(env, "C_ActionBar", bar)
        rawset(env, "C_Spell", setmetatable({ GetSpellName = function(id) return "Spell " .. id end }, { __index = osp }))
        P.UseRealIcons()
        assert(P.real and #P.real == 6 and P.SAMPLE.icons[1] == "real1" and P.SAMPLE.icons[7] == "real1", "real spell icons not used")
        assert(ns.modules.UnitFrames.SAMPLE_ICONS.bolt == "real1", "the named sample icons kept their stock art")
        bar.GetActionInfo = function() end
        P.UseRealIcons()
        assert(not P.real and P.SAMPLE.icons[1] == stock, "stock icons not restored")
        rawset(env, "C_ActionBar", oa); rawset(env, "C_Spell", osp)
    end
    -- a custom Cooldown Manager bar is edited in its preview: right-click an icon takes its entry out, Undo restores it
    do
        local T = ns.modules.Tracker
        local keep = T:Viewer("custom1").list
        ns.DB:Set(T, "viewers.custom1.list", "100, 200, 300")
        local st = ns.Previews:Create("tracker", env.CreateFrame("Frame"), T, { scope = { unit = "custom1" } })
        st:SetSize(600, 128)
        st:Redraw()
        local btn = st.edits and st.edits[2]
        assert(btn, "the custom bar preview has no edit buttons")
        scripts[btn].OnClick(btn, "RightButton")
        assert(T:Viewer("custom1").list == "100, 300", "right-click in the preview did not remove: " .. tostring(T:Viewer("custom1").list))
        ns.Config:Undo()
        assert(T:Viewer("custom1").list == "100, 200, 300", "Undo did not restore the entry")
        ns.DB:Set(T, "viewers.custom1.list", keep)
    end
    -- a tab that styles nothing on the sample hides the band
    local np = ns.Config:Show("NamePlates")
    np.tab = #np.tabList; np:Layout()
    assert(not np.pinned:IsShown(), "the nameplates Game settings tab still shows the preview")
    np.tab = 1; np:Layout()
    assert(np.pinned:IsShown(), "the nameplates Plates tab lost its preview")
end)
-- Auras & Cooldowns: item frames of the Cooldown Manager are dressed (the countdown voice moved to Encounters)
try("tracker", function()
    local M = ns.modules.Tracker
    assert(M and M.db.viewers.bars.texture == "" and M.db.countdown == nil, "tracker defaults")
    local icon = env.CreateFrame("Frame"):CreateTexture()
    M:StyleIcon("essential", icon, env.CreateFrame("Frame"), env.CreateFrame("Frame"):CreateFontString())
    M:StyleBar("bars", env.CreateFrame("StatusBar"), env.CreateFrame("Frame"):CreateFontString())
    local stage = ns.Previews:Create("tracker", env.CreateFrame("Frame"), M, { scope = { unit = "bars" } })
    M.db.viewers.essential.square = false
    stage:Redraw()
    M.db.viewers.essential.square = true
end)
-- Encounters: countdown voice (moved from Tracker), timeline bars, warnings banner, pull / break, CVar
-- ownership, the BigWigs bar style and the first-install module picker
try("encounters", function()
    local M = ns.modules.Encounters
    assert(M and M:IsEnabled() and M.db.countdown.voice == "Jim" and M.db.timeline.display == "vortex", "encounters defaults")
    -- migration: an old profile's Tracker.countdown lands in Encounters and leaves Tracker
    local old = { modules = { Tracker = { countdown = { voice = "David", from = 7 } } } }
    ns.Migrations:UpgradeProfile(old, 3)
    assert(old.modules.Encounters.countdown.voice == "David" and old.modules.Tracker.countdown == nil, "countdown not migrated")
    local played, ticks, cvars, sounds, counts = {}, {}, {}, {}, {}
    local saved = { PlaySoundFile = rawget(env, "PlaySoundFile"), C_Timer = env.C_Timer, C_CVar = env.C_CVar,
        C_EncounterWarnings = env.C_EncounterWarnings, C_PartyInfo = env.C_PartyInfo, GetTime = rawget(env, "GetTime") }
    local now = 100
    rawset(env, "GetTime", function() return now end)
    rawset(env, "PlaySoundFile", function(path) played[#played + 1] = path end)
    rawset(env, "C_Timer", { After = function(_, fn) fn() end,
        NewTicker = function(_, fn) ticks[#ticks + 1] = fn; return { Cancel = function() end } end,
        NewTimer = function() return { Cancel = function() end } end })
    local values = {}
    rawset(env, "C_CVar", { GetCVar = function(k) return values[k] or "1" end,
        GetCVarBool = function(k) return (values[k] or "1") ~= "0" end,
        SetCVar = function(k, v) values[k] = v; cvars[#cvars + 1] = k .. "=" .. v end,
        GetCVarBitfield = function() return false end, SetCVarBitfield = function() end })
    rawset(env, "C_EncounterWarnings", { PlaySound = function(sev) sounds[#sounds + 1] = sev end,
        GetEditModeWarningInfo = saved.C_EncounterWarnings.GetEditModeWarningInfo })
    rawset(env, "C_PartyInfo", { DoCountdown = function(n) counts[#counts + 1] = n; return true end })
    -- countdown voice: secret or missing payloads stay silent
    local isSecret = ns.Secret.IsSecret
    ns.Secret.IsSecret = function(v) return v == 777 end
    fire("START_PLAYER_COUNTDOWN", "guid", 777, 777, false)
    fire("START_PLAYER_COUNTDOWN", "guid", nil)
    assert(#played == 0 and #ticks == 0, "a secret or missing countdown payload must stay silent")
    fire("START_PLAYER_COUNTDOWN", "guid", 3, 10, false)
    assert(#ticks == 1 and played[1] and played[1]:find("Jim\\3.ogg", 1, true), "a 3 s pull did not say three")
    assert(M.Bars:HasTimer("pull"), "a pull did not start the pull bar")
    fire("CANCEL_PLAYER_COUNTDOWN", "guid")
    assert(not M.Bars:HasTimer("pull"), "a cancelled pull kept its bar")
    fire("START_TIMER", env.Enum.StartTimerType and env.Enum.StartTimerType.PlayerCountdown, 3, 10)
    M.db.countdown.enabled = false
    M:StartCountdown(4)
    M.db.countdown.enabled = true
    assert(#played == 1, "the countdown spoke while switched off")
    if RETAIL then
        -- CVars: Vortex owns the Blizzard views it replaces, and gives them back
        M:ApplyCVars()
        assert(values.encounterTimelineEnabled == "0" and values.encounterWarningsEnabled == "0", "Blizzard views not handed over")
        assert(M.global.cvars.timeline == "1", "the player's own timeline value was not kept")
        ns.DB:Set(M, "timeline.display", "blizzard")
        assert(values.encounterTimelineEnabled == "1" and M.global.cvars.timeline == nil, "the timeline CVar was not restored")
        ns.DB:Set(M, "timeline.display", "vortex")
        assert(M:BlizzardValue("timeline") == true, "BlizzardValue should report the player's value")
        -- timeline events become bars; secret names only reach SetText
        fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 41, source = 0, duration = 20, spellName = "Breath", iconFileID = 1 })
        fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 42, source = 2, duration = 8, spellName = "Edit", iconFileID = 2 })
        assert(M.Bars:Draw() == 2, "two timeline events should draw two bars")
        M.db.timeline.horizon = 3
        assert(M.Bars:Draw() == 0, "events beyond the horizon should not draw")
        M.db.timeline.horizon = 0
        fire("ENCOUNTER_TIMELINE_EVENT_REMOVED", 41)
        fire("ENCOUNTER_TIMELINE_EVENT_REMOVED", 42)
        assert(M.Bars:Draw() == 0, "removed events still draw")
        -- warnings: severity is plain, everything else goes to the sinks; secret severity is ignored
        fire("ENCOUNTER_WARNING", { text = "%s breathes on %s", casterName = "Boss", targetName = "You", severity = 2,
            duration = 3, iconFileID = 1 })
        assert(sounds[1] == 2 and M.Warnings:Count() == 1, "a critical warning did not show with the game's sound")
        fire("ENCOUNTER_WARNING", { text = "x", severity = 777, duration = 3 })
        assert(M.Warnings:Count() == 1, "a warning with a secret severity was shown")
        values.encounterWarningsLevel = "2"
        fire("ENCOUNTER_WARNING", { text = "minor", severity = 0, duration = 3 })
        assert(M.Warnings:Count() == 1, "a warning under the minimum severity was shown")
        values.encounterWarningsLevel = nil
    else
        -- no game timeline or warnings (WoW Forever): the game's settings stay untouched, its events draw nothing
        M:ApplyCVars()
        assert(#cvars == 0 and next(M.global.cvars) == nil, "Vortex touched timeline CVars on a client without one")
        assert(not M:Draws("timeline") and not M:Draws("warnings"), "Vortex claims a view this client lacks")
        fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 41, source = 0, duration = 20, spellName = "Breath", iconFileID = 1 })
        assert(M.Bars:Draw() == 0, "a timeline event drew on a client without the timeline")
        fire("ENCOUNTER_TIMELINE_EVENT_REMOVED", 41)
        fire("ENCOUNTER_WARNING", { text = "x", severity = 2, duration = 3 })
        assert(M.Warnings:Count() == 0 and #sounds == 0, "a warning showed on a client without warnings")
        assert(M:Test() and M.Bars:HasTimer("pull"), "test mode should show a pull bar without the timeline")
        M.Bars:StopTimer("pull")
    end
    ns.Secret.IsSecret = isSecret
    -- test mode, pull, break and the D5 break message
    assert(M:Test(), "test mode did not start")
    M:StopTest()
    assert(M:Pull(12) and counts[1] == 12, "pull did not call DoCountdown")
    assert(not M:Pull(90), "a 90 s pull was accepted")
    assert(M:Break(5) and M.Bars:HasTimer("break"), "break did not start a bar")
    assert(M:Break(0) and not M.Bars:HasTimer("break"), "break 0 did not end it")
    fire("CHAT_MSG_ADDON", "D5", "Lead-Realm\t1\tBT\t300", "RAID", "Lead-Realm")
    assert(M.Bars:HasTimer("break"), "a DBM/BigWigs break message did not start the break bar")
    M.Bars:StopTimer("break")
    ns.TestSlash("encounters pull 10")
    assert(counts[#counts] == 10, "/vortex encounters pull 10")
    -- BigWigs bar style: registers through the public API and restores what it changes
    local style
    rawset(env, "BigWigsAPI", { RegisterBarStyle = function(_, key, data) assert(key == "Vortex"); style = data end })
    M.BigWigs.status = "absent"
    M.BigWigs:Enable()
    assert(M.BigWigs.status == "registered" and style and style:GetStyleName() == "Vortex" and style.apiVersion == 1,
        "BigWigs style not registered")
    local bar = env.CreateFrame("Frame")
    bar.candyBarBar = env.CreateFrame("StatusBar")
    bar.candyBarLabel = env.CreateFrame("Frame"):CreateFontString()
    bar.candyBarDuration = env.CreateFrame("Frame"):CreateFontString()
    style.ApplyStyle(bar); style.BarStopped(bar)
    rawset(env, "BigWigsAPI", nil)
    -- preview, options page and the module picker
    local stage = ns.Previews:Create("encounters", env.CreateFrame("Frame"), M, {})
    M.db.timeline.emphasize = false
    stage:Redraw()
    M.db.timeline.emphasize = true
    local picker = ns.Config:ShowModulePicker(true)
    assert(picker and picker.rows and #picker.rows > 10, "module picker has no rows")
    picker.keep.onClick()
    for k, v in pairs(saved) do rawset(env, k, v or nil) end
end)
-- flavour gating: retail-only features are present on retail and cleanly absent on WoW Forever
try("flavor", function()
    local C = ns.Config
    assert(ns.flavor == FLAVOR, "ns.flavor is " .. tostring(ns.flavor) .. " on a " .. FLAVOR .. " client")
    local function sidebar()
        local keys, labels = {}, {}
        for _, g in ipairs(C:Groups()) do
            labels[g.key] = g.label
            for _, key in ipairs(g.entries) do keys[key] = true end
        end
        return keys, labels
    end
    local function rowKeys(key)
        local out = {}
        local function walk(list) for _, item in ipairs(list or {}) do
            out[item.key or item.label or "?"] = true
            walk(item.cog)
        end end
        walk(ns.options[key])
        return out
    end
    local keys, labels = sidebar()
    local tooltip, plates, bags, enc = rowKeys("Tooltip"), rowKeys("NamePlates"), rowKeys("Bags"), rowKeys("Encounters")
    local profiles, specRows = C:Show("profiles"), false
    for _, item in ipairs(profiles.schema or {}) do if item.label == "SPEC_PROFILES" then specRows = true end end
    assert(specRows == RETAIL, "per-spec profiles should show only where a specialization can be chosen")
    local home = C:Show("home")
    local tests = {}
    for _, item in ipairs(ns.options.Encounters) do if item.label == "ENC_TEST" then tests[#tests + 1] = item.desc end end
    assert(#tests == 1 and tests[1] == (RETAIL and "ENC_TEST_DESC" or "ENC_TEST_TIMERS_DESC"),
        "Encounters should have one test button that says what it shows on this client")
    if RETAIL then
        for _, k in ipairs({ "MythicPlus", "Sim" }) do
            local m = ns.modules[k]
            assert(not m.unavailable and not m.hidden and m:IsEnabled() and keys[k], k .. " should be on retail")
        end
        assert(labels.windows == "RAIL_WINDOWS" and labels.helpers == "RAIL_HELPERS" and keys.MythicPlus and keys.Sim, "UI Reskin lost Mythic+ or QoL lost Sim on retail")
        assert(tooltip.mplusRating and tooltip.simLine and plates.forces and plates["forcesText.font"] and bags.simArrow,
            "retail lost a Mythic+ or Sim option")
        assert(enc.ENC_TAB_TIMELINE and enc.ENC_TAB_WARNINGS and enc["timeline.display"] and enc.ENC_MASTER,
            "retail lost the encounter timeline or warnings options")
        assert(home.week, "Home lost its Great Vault card on retail")
        assert(ns.modules.Encounters.desc == "ENCOUNTERS_DESC" and ns.modules.NamePlates.desc == "NAMEPLATES_DESC",
            "retail module descriptions changed")
        return
    end
    -- Forever: the modules exist (profiles stay portable) but never initialize, enable or show
    for _, k in ipairs({ "MythicPlus", "Sim" }) do
        local m = ns.modules[k]
        assert(m and m.unavailable and m.hidden and not m:IsEnabled() and not m:ShouldEnable(), k .. " is not gated")
        assert(not keys[k], k .. " is in the sidebar on Forever")
        ns:SetModuleEnabled(k, true)
        assert(not m:IsEnabled(), k .. " could be switched on on Forever")
        assert(C:Show(k) == C.pages.home, "opening " .. k .. " on Forever did not fall back to Home")
    end
    for _, k in ipairs({ "MythicPlus", "Sim", "GroupFinder" }) do
        assert(ns.modules[k].placeholder and not ns.options[k], k .. " has code or a settings page on Forever")
    end
    ns.modules.Sim.db.mode = "kept" -- (a profile made on retail)
    assert(ns.DB.profile.modules.Sim.mode == "kept", "a plugin this game lacks lost its saved settings")
    ns.modules.Sim.db.mode = nil
    assert(labels.combat == "RAIL_COMBAT" and keys.Encounters and keys.PvP, "Core lost Encounters or PvP on Forever")
    assert(not (tooltip.mplusRating or tooltip.simLine or plates.forces or plates["forcesText.font"] or bags.simArrow),
        "a Mythic+ or Sim option is left on Forever")
    assert(tooltip.ids and plates.healthText and bags.upgrade, "filtering dropped options that Forever has")
    assert(not (enc.ENC_TAB_TIMELINE or enc.ENC_TAB_WARNINGS or enc["timeline.display"] or enc["warnings.display"]
        or enc.ENC_MASTER or enc["warnings.sounds.high"] or enc.ENC_SOUND_TEST), "timeline or warning options left")
    assert(enc.ENC_TAB_TIMERS and enc["pull.seconds"] and enc["countdown.voice"] and enc.ENC_TAB_BIGWIGS,
        "Forever lost the pull, break or countdown options")
    assert(not home.week, "Home shows the Great Vault on Forever")
    assert(ns.modules.Encounters.desc == "ENCOUNTERS_DESC_TIMERS" and ns.modules.NamePlates.desc == "NAMEPLATES_DESC_PLAIN",
        "a module card still promises boss timers or Mythic+ forces")
    C:Search("keystone")
    for _, r in ipairs(C.results.rows) do
        assert(not (r:IsShown() and r.entry and r.entry.key == "MythicPlus"), "search reaches the hidden Mythic+ page")
    end
    C:Search("")
    local picker = C:ShowModulePicker(true)
    for _, row in ipairs(picker.rows) do
        local k = row.module and row.module.key or row.key
        assert(k ~= "MythicPlus" and k ~= "Sim", "the module picker offers " .. tostring(k))
    end
    picker.keep.onClick()
end)
-- unit frames: boss scope, test frames (never in combat), portraits and range fade options exist
try("unit frames depth", function()
    local M = ns.modules.UnitFrames
    assert(M.db.units.boss and M.db.units.target.portrait == "game" and M.db.range.alpha, "unit frame defaults")
    assert(M:ShowTest(true) and M.testShown, "test frames did not show")
    assert(M:ShowTest(false) and not M.testShown, "test frames did not hide")
    local saved = env.InCombatLockdown
    rawset(env, "InCombatLockdown", function() return true end)
    local ok = M:ShowTest(true)
    rawset(env, "InCombatLockdown", saved)
    assert(ok == false and not M.testShown, "test frames must not open in combat")
    for _, mode in ipairs({ "class", "hide", "game" }) do
        M.db.units.target.portrait = mode
        M:Refresh()
    end
    M.db.range.enabled = true; M:Refresh(); M.db.range.enabled = false; M:Refresh()
end)
-- nameplates: target/focus highlight wins, threat colours depend on the role
try("nameplate colours", function()
    local M = ns.modules.NamePlates
    local db = M.db
    local was = { db.threat.enabled, db.highlight.target, db.highlight.focus }
    db.threat.enabled, db.highlight.target, db.highlight.focus = true, true, true
    db.threat.aggro, db.threat.safe, db.threat.warning = { r = 1, g = 0, b = 0 }, { r = 0, g = 1, b = 0 }, { r = 1, g = 1, b = 0 }
    db.highlight.targetColor = { r = 0, g = 0, b = 1 }
    local function rgb(sample)
        local r, g, b = M:PlateColor(nil, sample)
        return r and table.concat({ r, g, b }, ",") or ""
    end
    assert(rgb({ target = true, threat = 3 }) == "0,0,1", "target highlight should win over threat")
    assert(rgb({ threat = 3, tank = true }) == "0,1,0", "a tank holding aggro should be safe")
    assert(rgb({ threat = 0, tank = true }) == "1,0,0", "a tank without aggro should be in danger")
    assert(rgb({ threat = 3 }) == "1,0,0", "a damage dealer with aggro should be in danger")
    assert(rgb({ threat = 1 }) == "1,1,0", "rising threat should warn")
    assert(rgb({ threat = 0 }) == "", "no threat keeps Blizzard's colour")
    db.threat.enabled = false
    assert(rgb({ threat = 3 }) == "", "threat colours while switched off")
    db.threat.enabled, db.highlight.target, db.highlight.focus = was[1], was[2], was[3]
end)
-- aura rows: Blizzard's nameplate and target-frame aura buttons are dressed after Blizzard lays them out
try("aura rows", function()
    local function pool(items)
        return { EnumerateActive = function() local i = 0; return function() i = i + 1; return items[i] end end }
    end
    local function button()
        local b = env.CreateFrame("Frame")
        b.Icon = b:CreateTexture()
        b.Count = b:CreateFontString()
        b.CountFrame = { Count = b.Count }
        b.Cooldown = env.CreateFrame("Cooldown")
        return b
    end
    -- nameplates
    local NP = ns.modules.NamePlates
    local plate = env.CreateFrame("Frame")
    plate.UnitFrame = env.CreateFrame("Frame")
    plate.UnitFrame.healthBar = env.CreateFrame("StatusBar")
    local auras = env.CreateFrame("Frame")
    rawset(auras, "RefreshList", function() end)
    auras.auraItemFramePool = pool({ button(), button() })
    plate.UnitFrame.AurasFrame = auras
    local saved = rawget(env, "C_NamePlate")
    rawset(env, "C_NamePlate", { GetNamePlateForUnit = function() return plate end })
    local styled = 0
    local orig = NP.StyleAuraIcon
    NP.StyleAuraIcon = function(...) styled = styled + 1; return orig(...) end
    -- the 2.0 restyle (Blizzard mode) listens under its own owner, so it can be switched on beside Vortex plates
    NP:EnableBlizzard()
    fire("NAME_PLATE_UNIT_ADDED", "nameplate9")
    auras:RefreshList()
    auras:RefreshList()
    NP.StyleAuraIcon = orig
    rawset(env, "C_NamePlate", saved or nil)
    fire("NAME_PLATE_UNIT_REMOVED", "nameplate9")
    ns.Events:OffAll(NP.BlizzardOwner)
    NP.blizzardOn = nil
    assert(styled == 2, "nameplate aura items styled " .. styled .. " times (each once expected)")
    assert(NP.db.auras.style and NP.db.auras.count and NP.db.auras.timer, "nameplate aura defaults")
    -- unit frames: the container's ApplyLayout post-hook (installed at enable) styles each button once
    local UF = ns.modules.UnitFrames
    assert(UF.db.auras.style and UF.db.auras.count, "unit frame aura defaults")
    local b = button()
    UF:StyleAuraIcon(b, b.Icon, b.Count)
end)
-- data texts: the saved order is normalised (unknown dropped, new segments appended) and drives the bar
try("data text order", function()
    local DT = ns.modules.DataTexts
    local order = DT:Order("clock,nope,fps,clock")
    assert(order[1] == "clock" and order[2] == "fps" and order[3] == "latency", "order normalisation")
    assert(#order == #DT.ORDER, "every segment appears once")
    for _, key in ipairs(DT.ORDER) do assert(DT.db[key] ~= nil, "no default for segment " .. key) end
    assert(DT:Order(DT.defaults.order)[1] == "fps", "default order")
    local was = DT.db.order
    ns.DB:Set(DT, "order", "mail,bags")
    assert(DT:Order()[1] == "mail" and DT:Order()[2] == "bags", "saved order not used")
    ns.DB:Set(DT, "order", was)
end)
-- event tracker: event POIs of the continent and its zones, deduplicated, soonest first; today's holidays only
try("data text events", function()
    local DT = ns.modules.DataTexts
    local saved = {}
    for _, k in ipairs({ "C_Map", "C_AreaPoiInfo", "C_Calendar", "C_DateAndTime" }) do saved[k] = rawget(env, k) or false end
    local savedT = rawget(env.Enum, "UIMapType")
    rawset(env.Enum, "UIMapType", { Cosmic = 0, World = 1, Continent = 2, Zone = 3, Dungeon = 4, Micro = 5 })
    local T = env.Enum.UIMapType
    local maps = { [10] = { mapType = T.Continent, name = "Land" },
        [11] = { mapType = T.Zone, name = "East", parentMapID = 10 },
        [12] = { mapType = T.Zone, name = "West", parentMapID = 10 },
        [13] = { mapType = T.Micro, name = "Inn", parentMapID = 11 } }
    rawset(env, "C_Map", setmetatable({
        GetMapInfo = function(id) return maps[id] end,
        GetBestMapForUnit = function() return 13 end,
        GetMapChildrenInfo = function() return { { mapID = 11, name = "East" }, { mapID = 12, name = "West" } } end,
    }, { __index = saved.C_Map or nil }))
    local events = { [10] = { 1 }, [11] = { 1, 2 }, [12] = { 3 } }
    local names = { "Feast", "Siege", "Storm" }
    local left = { 600, nil, 120 }
    rawset(env, "C_AreaPoiInfo", {
        GetEventsForMap = function(id) return events[id] or {} end,
        GetAreaPOIInfo = function(_, id) return { name = names[id] } end,
        GetAreaPOISecondsLeft = function(id) return left[id] end,
    })
    rawset(env, "C_DateAndTime", { GetCurrentCalendarTime = function() return { year = 2026, month = 10, monthDay = 29 } end })
    rawset(env, "C_Calendar", {
        GetMonthInfo = function() return { year = 2026, month = 9 } end,
        GetNumDayEvents = function(offset, day) return offset == 1 and day == 29 and 2 or 0 end,
        GetDayEvent = function(_, _, i)
            return i == 1 and { calendarType = "HOLIDAY", title = "Hallow's End" } or { calendarType = "PLAYER", title = "Raid" }
        end,
        OpenCalendar = function() end,
    })
    assert(DT.ContinentOf(13) == 10, "continent walk")
    local list = DT:ScanEvents(10)
    assert(#list == 3, "events not deduplicated: " .. #list)
    assert(list[1].name == "Storm" and list[2].name == "Feast" and list[3].name == "Siege", "not soonest first")
    assert(list[1].zone == "West" and list[3].left == nil, "zone / untimed event")
    assert(DT.TodayOffset({ year = 2025, month = 12 }, { year = 2026, month = 1 }) == 1, "month offset across a year")
    local h = DT:Holidays()
    assert(#h == 1 and h[1] == "Hallow's End", "holidays")
    assert(DT.EventTimeText(3900) == "1h 05m" and DT.EventTimeText(125) == "2m" and DT.EventTimeText(9) == "9s", "time text")
    DT.db.events = true
    assert(DT:SyncEvents(), "scan not started")
    local l2, h2 = DT:EventList()
    assert(#l2 == 3 and #h2 == 1, "cached list")
    local title, body = DT:TooltipFor("events")
    assert(title == ns.L.DT_EVENTS and body:find("Storm") and body:find("Hallow"), "tooltip")
    DT.db.events = false
    assert(not DT:SyncEvents(), "scan not stopped")
    assert(#(DT:EventList()) == 0, "cache kept after off")
    for k, v in pairs(saved) do rawset(env, k, v or nil) end
    rawset(env.Enum, "UIMapType", savedT)
end)
-- map reveal (Forever): shipped overlays all decode; explored ones are skipped; tiles follow the game's grid rule
try("map reveal", function()
    local MM = ns.modules.Minimap
    local o = MM.ParseOverlay("300,300,10,-5,2,11.12.13.14")
    assert(o and o.w == 300 and o.y == -5 and o.cols == 2 and #o.fids == 4, "overlay decode")
    assert(MM.ParseOverlay("300,200,10,5,3,11.12") == nil and MM.ParseOverlay("junk") == nil, "malformed accepted")
    local tiles = MM.RevealTiles(o, 256, 256)
    assert(#tiles == 4, "tile count " .. #tiles)
    assert(tiles[2].x == 266 and tiles[2].w == 44 and tiles[2].u == 44 / 64, "last column width / tex coord")
    assert(tiles[3].y == 251 and tiles[3].fid == 13 and tiles[1].u == 1, "row step / file order")
    assert(MM.RevealFileSize(10, 256) == 16 and MM.RevealFileSize(256, 256) == 256, "file size rule")
    if ns.flavor == "forever" then
        local n = 0
        for _, list in pairs(ns.RevealData.arts) do
            for _, s in ipairs(list) do assert(MM.ParseOverlay(s), "bad shipped overlay " .. s); n = n + 1 end
        end
        assert(n > 500, "only " .. n .. " overlays shipped")
    else
        assert(ns.RevealData == nil, "retail builds Forever's overlay table")
    end
    local savedData, savedMap, savedEx = ns.RevealData, rawget(env, "C_Map"), rawget(env, "C_MapExplorationInfo")
    ns.RevealData = { arts = { [77] = { "100,100,0,0,1,5", "100,100,100,0,1,6" } } }
    rawset(env, "C_Map", setmetatable({ GetMapArtID = function() return 77 end }, { __index = savedMap or nil }))
    rawset(env, "C_MapExplorationInfo", { GetExploredMapTextures = function() return { { offsetX = 0, offsetY = 0 } } end })
    local left = MM:UnexploredOverlays(5)
    assert(#left == 1 and left[1].fids[1] == 6, "explored overlay not skipped")
    ns.RevealData = savedData
    rawset(env, "C_Map", savedMap or nil)
    rawset(env, "C_MapExplorationInfo", savedEx or nil)
    MM:DrawReveal()
    MM:HideReveal()
    assert(MM:RevealCount() == 0, "reveal not hidden")
end)
-- minimap bin: LibDBIcon buttons (present now or created later) are collected; hidden ones are skipped
try("minimap bin", function()
    local MM = ns.modules.Minimap
    local buttons, names, cb = {}, {}, nil
    local function make(name, hidden)
        local b = env.CreateFrame("Button")
        b.db = { hide = hidden }
        buttons[name] = b
        names[#names + 1] = name
        return b
    end
    make("Alpha"); make("Beta"); make("Gamma", true)
    libs["LibDBIcon-1.0"] = {
        GetButtonList = function() return names end,
        GetMinimapButton = function(_, name) return buttons[name] end,
        RegisterCallback = function(_, event, fn) if event == "LibDBIcon_IconCreated" then cb = fn end end,
    }
    MM.ScanBin()
    assert(MM:BinCount() == 2, "bin holds " .. MM:BinCount() .. " buttons (2 expected)")
    assert(cb, "no LibDBIcon_IconCreated callback")
    local late = make("Delta")
    cb("LibDBIcon_IconCreated", late, "Delta")
    MM.ScanBin()
    assert(MM:BinCount() == 3, "late button not collected")
    MM:OpenBin()
    libs["LibDBIcon-1.0"] = nil
end)
-- bags: upgrade rule (slot minimum, armour type, usability) and dressing a stub item button
try("bags", function()
    local B = ns.modules.Bags
    local eq = B.equipped
    local saved = {}
    for k, v in pairs(eq) do saved[k] = v end
    eq[1], eq[11], eq[12], eq[16], eq[15] = 680, 690, 670, 700, 0
    local PLATE, CLOTH = 4, 1
    local ARMOR = env.Enum.ItemClass.Armor
    assert(B:IsUpgrade(685, "INVTYPE_HEAD", ARMOR, PLATE, nil, "WARRIOR"), "higher plate helm for a warrior")
    assert(not B:IsUpgrade(685, "INVTYPE_HEAD", ARMOR, CLOTH, nil, "WARRIOR"), "cloth helm is no warrior upgrade")
    assert(not B:IsUpgrade(675, "INVTYPE_HEAD", ARMOR, PLATE, nil, "WARRIOR"), "lower helm")
    assert(B:IsUpgrade(675, "INVTYPE_FINGER", ARMOR, 0, nil, "MAGE"), "ring beats the weaker of two rings")
    assert(B:IsUpgrade(600, "INVTYPE_CLOAK", ARMOR, CLOTH, nil, "WARRIOR"), "any cloak fills an empty back")
    assert(not B:IsUpgrade(800, "INVTYPE_BAG", nil, nil, nil, "MAGE"), "bags are never upgrades")
    for k in pairs(eq) do eq[k] = saved[k] end
    local b = env.CreateFrame("Button")
    b.icon = b:CreateTexture()
    b.Count = b:CreateFontString()
    b.IconBorder = b:CreateTexture()
    B.StyleButton(b, nil)
    B.StyleButton(b, {})
    B:Refresh()
end)
-- every settings row explains itself on hover (description, default, reset, reload/combat notes)
try("row tooltips", function()
    local hovered = 0
    for _, m in ipairs(ns.moduleList) do
        local page = ns.Config:Show(m.key)
        for _, r in ipairs(page.rows or {}) do
            local enter = scripts[r] and scripts[r].OnEnter
            if enter and r.item and r.item.label then enter(r); hovered = hovered + 1 end
        end
    end
    assert(hovered > 150, "only " .. hovered .. " rows show a tooltip")
    for key, schema in pairs(ns.options) do
        for _, item in ipairs(schema) do
            assert(item.type ~= "header" or item.icon, key .. ": card header " .. tostring(item.label) .. " has no icon")
        end
    end
end)
-- presets: one click writes only existing keys, Undo restores them; the picker opens only on a fresh install
try("presets", function()
    local C = ns.Config
    local function snapshot()
        local out = {}
        for _, m in ipairs(ns.moduleList) do out[m.key] = ns.Util.DeepCopy(m.db) end
        return out
    end
    local function keys(t, prefix, out)
        for k, v in pairs(t) do
            local p = prefix .. "." .. tostring(k)
            out[p] = true
            if type(v) == "table" then keys(v, p, out) end
        end
        return out
    end
    local before = snapshot()
    local n = C:ApplyPreset("clean")
    assert(n > 5 and C:CanUndoPreset(), "the clean preset changed only " .. n .. " settings")
    assert(ns.modules.General.db.theme.barTexture == "Flat", "the preset did not set the bar texture")
    local after = snapshot()
    local kb, ka = keys(before, "", {}), keys(after, "", {})
    for k in pairs(ka) do
        if not kb[k] and not k:find("%.r$") and not k:find("%.g$") and not k:find("%.b$") and not k:find("%.a$") then
            error("a preset created the new key " .. k)
        end
    end
    C:UndoPreset()
    assert(ns.Util.Equal(snapshot(), before), "Undo did not restore every setting")
    assert(not C:CanUndoPreset(), "Undo is still offered")
    assert(C:ShowLooks() == C.pages.appearance and C.current == "appearance", "the Appearance page did not open")
    assert(not C.builders.presets, "the Presets page is still registered")
    local ui = ns.DB.sv.global.ui
    local fresh, picked = ns.DB.fresh, ui.stylePicked
    ns.DB.fresh, ui.stylePicked = false, nil
    assert(C:ShowStylePicker() == nil, "the picker opened for an existing install")
    ns.DB.fresh = true
    local pk = C:ShowStylePicker()
    assert(pk and pk == C.Installer.window, "the setup did not open on a fresh install")
    ui.stylePicked = "phoenix"
    assert(C:ShowStylePicker() == nil, "the setup opened again after a look was picked")
    pk:Hide()
    ns.DB.fresh, ui.stylePicked = fresh, picked
end)
-- the themes: each is whole, says when it is in use, and Undo brings back what was there; one repaint per theme
try("themes", function()
    local C, T, G = ns.Config, ns.Theme, ns.modules.General
    local before = ns.Util.DeepCopy(G.db.theme)
    local paints = 0
    ns.Events:Listen("VUI_THEME_CHANGED", C.PRESETS, function() paints = paints + 1 end)
    assert(#C.PRESETS == 7, "seven themes")
    local seen = {}
    for _, p in ipairs(C.PRESETS) do
        local known = false
        for _, a in ipairs(T.presets) do if a.key == p.general.preset then known = true end end
        assert(known, p.key .. " wears a colour that is not there: " .. p.general.preset)
        for _, k in ipairs({ "preset", "barTexture" }) do
            -- (Vortex took over the bars of Phoenix, the look of the addon's first name)
            assert(not seen[k .. p.general[k]] or p.key == "phoenix" and k == "barTexture", p.key .. " shares its " .. k); seen[k .. p.general[k]] = true
        end
        local round = false
        for _, c in ipairs(ns.Opt.CORNERS_GLOBAL) do round = round or c.value == p.general.corners end
        assert(round, p.key .. " has corners the setting does not offer: " .. tostring(p.general.corners))
        paints = 0
        C:ApplyPreset(p.key)
        assert(C:CurrentTheme() == p.key, p.key .. " is not in use after it was put on: " .. tostring(C:CurrentTheme()))
        assert(paints <= 1, p.key .. " painted everything " .. paints .. " times")
        local r = T:Color("accent.primary")
        assert(r == T:TokensFor(p.general.preset)["accent.primary"][1], "the colours in use are " .. p.key .. "'s")
        C:UndoPreset()
        assert(ns.Util.Equal(G.db.theme, before), "Undo of " .. p.key .. " left something")
    end
    ns.Events:OffAll(C.PRESETS)
    C:ApplyPreset("clean"); ns.DB:Set(G, "theme.barTexture", "Gloss")
    assert(C:CurrentTheme() == nil, "a changed theme is a look of your own")
    ns.DB:Set(G, "theme.barTexture", "Flat"); C:UndoPreset()
end)
-- a token set is lent for one painting: nothing else ever sees it, also when the painter fails
try("theme sets", function()
    local T = ns.Theme
    local r = T:Color("accent.primary")
    local azure, now = T:TokensFor("azure"), T:Snapshot()
    local inside
    T:With(azure, function() inside = T:Color("accent.primary"); T:With(nil, function() assert(T:Color("accent.primary") == r) end) end)
    assert(inside == azure["accent.primary"][1] and T:Color("accent.primary") == r, "a lent set leaked")
    local call = ns.SafeCall
    ns.SafeCall = function(fn, ...) return pcall(fn, ...) end
    T:With(azure, function() error("x") end)
    ns.SafeCall = call
    assert(T:Color("accent.primary") == r, "a failed painting kept the set")
    local half = T:Blend(now, azure, 0.5)
    local mid = half["accent.primary"][1]
    assert(math.abs(mid - (now["accent.primary"][1] + azure["accent.primary"][1]) / 2) < 1e-9, "half way")
    assert(half["class.MAGE"] == T.tokens["class.MAGE"], "class colours do not fade")
    for k in pairs(azure) do assert(now[k], "a token only one theme has: " .. k) end
    -- black writing on an accent, and the accent on a panel, stay readable in every theme (4.5 : 1)
    local function lum(c)
        local function f(x) return x <= 0.03928 and x / 12.92 or ((x + 0.055) / 1.055) ^ 2.4 end
        return 0.2126 * f(c[1]) + 0.7152 * f(c[2]) + 0.0722 * f(c[3])
    end
    local function ratio(a, b) a, b = lum(a) + 0.05, lum(b) + 0.05; return math.max(a, b) / math.min(a, b) end
    for _, p in ipairs(ns.Config.PRESETS) do
        local s = T:TokensFor(p.general.preset)
        for _, bg in ipairs({ "bg.base", "bg.raised", "bg.sunken", "bg.hover" }) do
            for _, fg in ipairs({ "text.primary", "text.secondary", "text.muted", "accent.text" }) do
                assert(ratio(s[fg], s[bg]) >= 4.5, ("%s: %s on %s is %.1f"):format(p.key, fg, bg, ratio(s[fg], s[bg])))
            end
        end
        assert(ratio(s["accent.primary"], { 0, 0, 0 }) >= 4.5, p.key .. ": black on its accent")
    end
end)
-- resting on a card shows a theme and saves nothing; leaving brings the old one back; a change fades to its end
try("theme fade", function()
    local C, T, G, F = ns.Config, ns.Theme, ns.modules.General, ns.Config.Fade
    local after = env.C_Timer.After
    env.C_Timer.After = function(_, fn) fn() end
    local saved = ns.Util.DeepCopy(G.db.theme)
    F:Look("violet")
    assert(F:Showing() and F:Showing()["accent.primary"][1] == T:TokensFor("violet")["accent.primary"][1], "the theme is not shown")
    assert(ns.Util.Equal(G.db.theme, saved) and T:Color("accent.primary") == T.tokens["accent.primary"][1], "looking changed something")
    F:Look(nil)
    assert(F:Showing() == nil, "the window did not come back")
    C:ApplyPreset("grove")
    assert(F:Showing() == nil, "the fade did not end on the theme in use")
    C:UndoPreset()
    -- a card only passed on the way to another shows nothing
    local queue = {}
    env.C_Timer.After = function(_, fn) queue[#queue + 1] = fn end
    F:Look("violet"); F:Look(nil); F:Look("silver"); F:Look(nil)
    for _, fn in ipairs(queue) do fn() end
    env.C_Timer.After = after
    assert(F:Showing() == nil and ns.Util.Equal(G.db.theme, saved), "a crossed card left its theme")
end)
-- one sidebar row, six pages behind its tabs; the border settings every element can follow
try("appearance family", function()
    local C, G = ns.Config, ns.modules.General
    local pages = C.FAMILIES[1].pages
    assert(#pages == 6 and C:RowOf("fonts") == "appearance" and C:RowOf("General") == "General", "the family")
    for i, key in ipairs(pages) do
        C:Show(key)
        local bar = C.pages[key].header.tabBar
        assert(bar and #bar.tabs == 6, key .. " lacks the tab strip")
        bar.onChange(bar, pages[i % 6 + 1])
        assert(C.current == pages[i % 6 + 1], "the tab " .. pages[i % 6 + 1] .. " did not open")
    end
    local rows = {}
    for _, r in ipairs(C:Show("appearance").rows) do if r.item.key then rows[r.item.key] = r.item end end
    for _, k in ipairs({ "theme.borderStyle", "theme.borderSize", "theme.borderColor", "theme.shadowAlpha", "theme.windowArt" }) do
        assert(rows[k] and rows[k].module == "General", k .. " is not on the Appearance page")
    end
    -- the colour reaches an element that follows, not one with its own
    local Sk, real = ns.Skin, ns.Skin.SetBorderColor
    local got
    Sk.SetBorderColor = function(_, _, r) got = r end
    local f = env.CreateFrame("Frame", nil, env.UIParent)
    ns.DB:Set(G, "theme.borderColor", { r = 0.25, g = 0.5, b = 0.75, a = 1 })
    Sk:BorderSpec(f, { style = "theme", size = 1, color = false }); assert(got == 0.25, "the border colour is not followed")
    Sk:BorderSpec(f, { style = "solid", size = 1, color = false }); assert(got ~= 0.25, "a border of its own took the colour")
    Sk:BorderSpec(f, { style = "theme", size = 1, color = { r = 0.9, g = 0, b = 0 } }); assert(got == 0.9, "its own colour was lost")
    Sk.SetBorderColor = real
    ns.DB:Set(G, "theme.borderColor", false)
end)
-- Two players in one client: what "Me" whispers arrives as from Me, what goes to Me as from Friend. The game takes ten
-- messages, then one a second (time runs only through the returned tick).
local function twoPlayers(run)
    local SL, saved = ns.ShareLink, {}
    for _, k in ipairs({ "C_ChatInfo", "Ambiguate", "UnitName", "GetTime", "Enum" }) do saved[k] = rawget(env, k) end
    local after, now, timers, room = env.C_Timer.After, 1000, {}, 10
    local net = { closed = false, offline = false, sent = 0, longest = 0, drop = nil }
    local R = { Success = 0, AddonMessageThrottle = 3, ChannelThrottle = 8, GeneralError = 9, AddOnMessageLockdown = 11, TargetOffline = 12 }
    rawset(env, "Enum", setmetatable({ SendAddonMessageResult = R }, { __index = saved.Enum }))
    rawset(env, "Ambiguate", function(n) return (n:gsub("%-Home$", "")) end)
    rawset(env, "UnitName", function() return "Me" end)
    rawset(env, "GetTime", function() return now end)
    local inbox = {}
    rawset(env, "C_ChatInfo", { InChatMessagingLockdown = function() return net.closed end, RegisterAddonMessagePrefix = function() end,
        SendAddonMessage = function(prefix, text, kind, target)
            assert(kind == "WHISPER" and #text <= 255, "a message the game refuses: " .. #text)
            if net.closed then return R.AddOnMessageLockdown elseif net.offline then return R.TargetOffline end
            if room <= 0 then return R.AddonMessageThrottle end
            room, net.sent = room - 1, net.sent + 1
            if not (net.drop and net.drop(text)) then
                inbox[#inbox + 1] = { prefix, text, target == "Friend" and "Me-Home" or "Friend-Home" }
            end
            return R.Success
        end })
    -- strings that carry their table: CBOR by number, padded to a real profile's size
    local tables = {}
    local real, coder = ns.Util.DeepCopy(env.C_EncodingUtil), env.C_EncodingUtil -- (files hold on to the table)
    for k, fn in pairs({
        SerializeCBOR = function(t) tables[#tables + 1] = ns.Util.DeepCopy(t); return #tables .. ";" .. ("x"):rep(net.size or 3000) end,
        DeserializeCBOR = function(t) return ns.Util.DeepCopy(tables[tonumber(t:match("^(%d+);"))]) end,
        CompressString = function(t) return t end, DecompressString = function(t) return t end,
        EncodeBase64 = function(t) return t end, DecodeBase64 = function(t) return t end }) do coder[k] = fn end
    env.C_Timer.After = function(s, fn) timers[#timers + 1] = { now + s, fn } end
    function net.deliver() while inbox[1] do local m = table.remove(inbox, 1); fire("CHAT_MSG_ADDON", m[1], m[2], "WHISPER", m[3]) end end
    function net.tick(seconds)
        for _ = 1, seconds do
            now, room = now + 1, math.min(10, room + 1)
            net.deliver()
            local due = timers; timers = {}
            for _, t in ipairs(due) do if t[1] <= now then t[2]() else timers[#timers + 1] = t end end
            net.deliver()
        end
    end
    local shown = {}
    local show = ns.Config.ShowShare
    ns.Config.ShowShare = function(self, st) shown[#shown + 1] = st.step; net.state = st; return show(self, st) end
    net.shown = shown
    local ok, err = xpcall(function() run(net, SL) end, debug.traceback)
    SL:Close()
    for i = #SL:Offers(), 1, -1 do SL:Withdraw(SL:Offers()[i].code) end
    ns.Config.ShowShare = show
    for k, fn in pairs(real) do coder[k] = fn end
    env.C_Timer.After = after
    for k, v in pairs(saved) do rawset(env, k, v) end
    if not saved.C_ChatInfo then rawset(env, "C_ChatInfo", nil) end
    if not ok then error(err, 0) end
end
try("share a look in chat", function()
    twoPlayers(function(net, SL)
        local C, G, P = ns.Config, ns.modules.General, ns.Profiles
        local before = ns.Util.DeepCopy(G.db.theme)
        -- Friend's look: Moonlight, a coloured border, and a size that is no look
        local cast = ns.modules.CastBars
        local width = cast.db.bars.player.width
        C:ApplyPreset("moonlight"); ns.DB:Set(G, "theme.borderColor", { r = 0.1, g = 0.2, b = 0.3, a = 1 })
        ns.DB:Set(cast, "bars.player.width", width + 40)
        local look = C:GetLook()
        assert(look.modules.General.theme.preset == "silver" and look.modules.General.theme.fontScale == nil, "the look")
        assert(ns.Util.GetPath(look, "modules.CastBars.bars.player.width") == nil, "a size is not a look")
        local text, code = P:Export(nil, { title = "My [cool] |cffff0000look", look = look })
        local line = SL:Offer(text, code, "My [cool] |cffff0000look")
        assert(line == "[Vortex UI: My cool cffff0000look " .. code .. "]", "chat text: " .. line)
        ns.DB:Set(G, "theme.borderColor", false); C:UndoPreset()
        assert(ns.Util.Equal(G.db.theme, before), "test setup")
        -- the line in chat becomes a link to who posted it; other chat is left alone
        local _, out = SL.Filter(nil, "CHAT_MSG_GUILD", "look " .. line .. "!", "Friend-Home")
        assert(out:find("|Haddon:Vortex_UI:share:" .. code .. ":Friend|h[Vortex UI: My cool", 1, true), "link: " .. tostring(out))
        assert(SL.Filter(nil, "CHAT_MSG_GUILD", "hello [Vortex UI: x]", "Friend") == false, "plain chat changed")
        local _, mine = SL.Filter(nil, "CHAT_MSG_WHISPER_INFORM", line, "Friend-Home")
        assert(mine:find(code .. ":Me|h", 1, true), "a whisper you sent is yours")
        -- ask, load past the game's limit, show, use, undo
        SL:Open(code, "Friend")
        assert(net.state.step == "asking")
        net.tick(12)
        assert(net.state.step == "ready", "not loaded: " .. net.state.step .. " " .. tostring(net.state.reason))
        assert(net.sent > 10 and net.shown[3] == "loading", "the limit was not reached, nothing was tested: " .. net.sent .. " " .. table.concat(net.shown, " "))
        local values, differ = C:LookValues(net.state.payload)
        assert(differ > 2, "nothing would change")
        assert(C:ApplyLookValues(values) == differ, "said " .. differ .. " changes")
        assert(G.db.theme.preset == "silver" and G.db.theme.borderColor.b == 0.3, "the look is not on")
        assert(cast.db.bars.player.width == width + 40, "a look changed a size")
        assert(ns.Util.Equal(C:GetLook(), look), "both players do not have the same look")
        C:UndoPreset()
        assert(ns.Util.Equal(G.db.theme, before), "undo")
        ns.DB:Set(cast, "bars.player.width", width)
        -- every setting of a look can travel: its default, and for a colour any colour
        local all = { modules = {} }
        local paths = C:LookPaths()
        assert(#paths > 150, "only " .. #paths .. " look settings")
        for _, p in ipairs(paths) do
            local v = p[3]
            if p[4] and p[4].type == "color" then v = { r = 0.1, g = 0.2, b = 0.3, a = 1 } end
            all.modules[p[1].key] = all.modules[p[1].key] or {}
            if v ~= nil then ns.Util.SetPath(all.modules[p[1].key], p[2], ns.Util.DeepCopy(v)) end
        end
        for _, v in ipairs((C:LookValues({ profile = all, schema = ns.C.SCHEMA }))) do
            assert(ns.Util.Equal(v[3], ns.Util.GetPath(all.modules[v[1].key], v[2])), "does not travel: " .. v[1].key .. " " .. v[2])
        end
        -- values that do not fit are left out, not applied
        local bad = ns.Util.DeepCopy(net.state.payload)
        bad.profile.modules.General.theme = { preset = 5, borderSize = 900, borderStyle = "nope", borderColor = { r = "x" }, classColors = { 1 },
            shadowAlpha = 0 / 0, barTexture = {} }
        C:ApplyLookValues((C:LookValues(bad)))
        local d = G.defaults.theme
        for _, k in ipairs({ "preset", "borderSize", "borderStyle", "borderColor", "classColors", "shadowAlpha", "barTexture" }) do
            assert(ns.Util.Equal(G.db.theme[k], d[k]), "took a bad " .. k)
        end
        C:UndoPreset()
    end)
end)
try("share: refusals", function()
    twoPlayers(function(net, SL)
        local C, S = ns.Config, ns.Share
        local text, code = ns.Profiles:Export(nil, { title = "Mine" })
        local function fails(why, seconds)
            SL:Open(code, "Friend"); net.tick(seconds or 1)
            assert(net.state.step == "failed" and net.state.reason == why, why .. ": " .. net.state.step .. " " .. tostring(net.state.reason))
        end
        fails("SHARE_ERR_GONE")          -- never offered: nobody can fetch what was not shared
        SL:Offer(text, code, "Mine")
        net.closed = true; fails("SHARE_ERR_CLOSED"); net.closed = false
        net.offline = true; fails("SHARE_ERR_OFFLINE"); net.offline = false
        net.drop = function() return true end; fails("SHARE_ERR_SILENT", 30); net.drop = nil
        net.drop = function(t) return t:find("^P#.-:2:") end; net.tick(10); fails("SHARE_ERR_SILENT", 45); net.drop = nil
        -- pieces nobody asked for, and nonsense, change nothing
        net.shown[1] = nil
        fire("CHAT_MSG_ADDON", "VUIShare", "P#" .. code .. ":1:1:evil", "WHISPER", "Stranger-Home")
        fire("CHAT_MSG_ADDON", "VUIShare", "P#x:0:0:", "WHISPER", "Friend-Home")
        fire("CHAT_MSG_ADDON", "VUIShare", "garbage", "WHISPER", "Friend-Home")
        SL:Open(code, "Friend")
        fire("CHAT_MSG_ADDON", "VUIShare", "P#" .. code .. ":1:1:evil", "WHISPER", "Stranger-Home")
        assert(net.state.step == "asking", "a stranger answered")
        -- the right player with the wrong settings: the code is a fingerprint
        fire("CHAT_MSG_ADDON", "VUIShare", "P#" .. code .. ":1:1:evil", "WHISPER", "Friend-Home")
        assert(net.state.step == "failed" and net.state.reason:find("IMPORT_ERR"), "damaged settings were shown")
        -- your own link needs nobody; a withdrawn one is gone
        local n = net.sent
        SL:Open(code, "Me"); assert(net.state.step == "ready" and net.sent == n, "own link")
        SL:Close(); SL:Withdraw(code); net.tick(12); fails("SHARE_ERR_GONE", 3)
        for i = 1, 12 do SL:Offer("t" .. i, ("PX-AAAA-AA%02d"):format(i), "n" .. i) end
        assert(#SL:Offers() == 8 and SL:Offers()[1].title == "n12", "the last eight")
        assert(SL.CleanTitle(("\195\188"):rep(50)) == ("\195\188"):rep(40), "a title cut inside a letter")
        assert(#S.Pieces(("z"):rep(1000)) == 5, "pieces")
        C:Show("profiles")
    end)
end)
try("share window", function()
    twoPlayers(function(net, SL)
        local C = ns.Config
        local text, code = ns.Profiles:Export({ General = true, Chat = true }, { title = "Parts" })
        SL:Offer(text, code, "Parts")
        SL:Open(code, "Me")
        local page = C:Show("profiles")
        C.Import.Open(net.state.payload)
        assert(C.current == "profiles" and page.tab, "the import rows did not open")
        local pick
        for _, r in ipairs(page.rows) do if r.item.label == "IMPORT_PICK" then pick = r end end
        assert(pick and not pick.hiddenState, "the modules to pick are hidden")
        -- the tab: a look, everything, or lit modules; the link lands in the chat box
        local sent
        local util = env.ChatFrameUtil
        rawset(env, "ChatFrameUtil", { GetActiveWindow = function() end, OpenChat = function(t) sent = t end })
        local rows = {}
        for _, r in ipairs(page.rows) do rows[r.item.label or ""] = r end
        rows.SHARE_CHAT.control.onClick()
        assert(sent and sent:find("^%[Vortex UI: .- PX%-%w+%-%w+%]$"), "no link in chat: " .. tostring(sent))
        assert(ns.Profiles:Decode(SL:Offers()[1].text).look, "My look is the first choice")
        rows.SHARE_WHAT.control.pick.onChange(nil, "modules")
        sent = nil; rows.SHARE_CHAT.control.onClick(); assert(sent == nil, "no modules picked, yet a link")
        rows.SHARE_WHAT.control.pick.onChange(nil, "all")
        rows.SHARE_CHAT.control.onClick(); assert(sent and not ns.Profiles:Decode(SL:Offers()[1].text).look, "everything")
        rows.SHARE_NOW.control.stop.onClick(); assert(#SL:Offers() == 0, "sharing did not stop")
        rows.SHARE_WHAT.control.pick.onChange(nil, "look")
        rawset(env, "ChatFrameUtil", util)
    end)
end)
try("bugs sent to a player", function()
    twoPlayers(function(net)
        local B, W, asked = ns.modules.Bugs, ns.Widgets, nil
        local ask, take, got = W.Ask, B.TakeReceived, nil
        W.Ask = function(o) asked = o.onOk end
        B.TakeReceived = function(_, who, data) got = { who, B.DecodeReports(data) } end
        local list = {}
        for i = 1, 20 do list[i] = { kind = "error", message = "x" .. i .. "\n" .. ("s"):rep(400), stack = "a\nb", source = "Foo", count = i } end
        assert(B:SendBugs("Friend-Home", list), "not offered")
        net.tick(1); assert(asked, "the other player was not asked"); assert(got == nil, "sent before it was accepted")
        asked(); net.tick(60)
        W.Ask, B.TakeReceived = ask, take
        assert(got and got[1] == "Me" and #got[2] == 20 and got[2][20].count == 20, "reports lost on the way")
    end)
end)
-- 2.0 -> 2.1: flat size keys move into the per-element style tables
try("style keys move", function()
    local sv = { profiles = { P = { modules = { NamePlates = { textSize = 13 } } } } }
    ns.Migrations.steps[2].run(sv)
    local np = sv.profiles.P.modules.NamePlates
    assert(np.health.size == 13 and np.textSize == nil, "NamePlates.textSize was not moved")
    sv = { profiles = { P = { modules = { ActionBars = { fontSize = 9 }, Auras = { durationSize = 8, countSize = 15 } } } } }
    ns.Migrations.steps[2].run(sv)
    local mods = sv.profiles.P.modules
    assert(mods.ActionBars.hotkey.size == 9 and mods.Auras.duration.size == 8 and mods.Auras.count.size == 15,
        "ActionBars/Auras sizes were not moved")
    sv = { profiles = { P = { modules = { GroupFrames = { nameSize = 13 } } } } }
    ns.Migrations.steps[3].run(sv)
    assert(sv.profiles.P.modules.GroupFrames.name.size == 13, "GroupFrames.nameSize was not moved by step 3")
end)

-- export strings carry the schema; our own strings must import, older ones are upgraded on the way in
try("schema and import", function()
    local steps = ns.Migrations.steps
    assert(steps[#steps].version == ns.C.SCHEMA, "ns.C.SCHEMA is not the last migration step")
    -- C12: a failing step is not stamped, later steps wait, and the next run finishes the job
    do
        local M2, n, boom = ns.Migrations, #steps, true
        local quiet = ns.ErrorHandler
        ns.ErrorHandler = function() end
        steps[n + 1] = { version = n + 1, run = function() if boom then error("x") end end }
        steps[n + 2] = { version = n + 2, run = function() end }
        local sv2 = { schema = n, profiles = {} }
        M2:Run(sv2)
        assert(sv2.schema == n and M2.failed == n + 1, "a failed migration step was stamped: " .. tostring(sv2.schema))
        boom = false
        M2:Run(sv2)
        assert(sv2.schema == n + 2, "the retry did not finish the steps")
        steps[n + 1], steps[n + 2], M2.failed = nil, nil, nil
        ns.ErrorHandler = quiet
    end
    -- C14: repair and sell junk start off; a profile from before keeps doing what it did
    do
        local A = ns.modules.Automation
        assert(A.defaults.repair == "off" and A.defaults.sellJunk == false, "automation that acts for the player must start off")
        local sv3 = { profiles = { Old = { modules = { Automation = { sellJunk = false } } }, Bare = {} } }
        ns.Migrations.KeepAutomation(sv3)
        assert(sv3.profiles.Old.modules.Automation.repair == "player" and sv3.profiles.Old.modules.Automation.sellJunk == false
            and sv3.profiles.Bare.modules.Automation.sellJunk == true, "existing profiles lost their automation choices")
    end
    assert(ns.DB.sv.schema == ns.C.SCHEMA, "saved schema " .. tostring(ns.DB.sv.schema) .. " after migrations")
    local payload, err = ns.Profiles:Decode(ns.Profiles:Export())
    assert(payload, "a fresh export does not decode: " .. tostring(err))
    local old = { schema = 1, name = "Old", profile = { modules = { NamePlates = { textSize = 14 } } } }
    local current = ns.DB:GetProfileName()
    local name = ns.Profiles:Import(old, "Old")
    local np = ns.DB.sv.profiles[name].modules.NamePlates
    assert(np.health and np.health.size == 14 and np.textSize == nil, "an old export was not upgraded on import")
    ns.DB:SetProfile(current)
    ns.DB.sv.profiles[name] = nil
end)

---------------------------------------------------------------- 2.0 S6: settings window v2 and the widget kit
-- chips: single pick, Shift-click extras, multi sets
try("chips", function()
    local W = ns.Widgets
    local shift = false
    local saved = rawget(env, "IsShiftKeyDown")
    rawset(env, "IsShiftKeyDown", function() return shift end)
    local c = W:Chips(env.CreateFrame("Frame"), { { value = "a", label = "A" }, { value = "b", label = "B" }, { value = "c" } })
    local got
    c.onChange = function(_, v, sh) got = { v, sh } end
    scripts[c.chips[2]].OnClick(c.chips[2])
    assert(c:GetValue() == "b" and got[1] == "b" and not got[2], "a chip click did not pick it")
    shift = true
    scripts[c.chips[3]].OnClick(c.chips[3])
    assert(c:GetValue() == "b" and c:GetExtra().c and got[2], "Shift-click did not add an extra chip")
    shift = false
    c:ClearExtra()
    assert(not next(c:GetExtra()), "ClearExtra kept extras")
    local m = W:Chips(env.CreateFrame("Frame"), { { value = "x" }, { value = "y" } }, true)
    scripts[m.chips[1]].OnClick(m.chips[1]); scripts[m.chips[2]].OnClick(m.chips[2]); scripts[m.chips[1]].OnClick(m.chips[1])
    assert(not m:GetValue().x and m:GetValue().y, "multi chips do not toggle a set")
    rawset(env, "IsShiftKeyDown", saved)
end)
-- section gates: the switch sits in the card header and turns the card's other rows off
try("gates", function()
    local C = ns.Config
    local m = ns.modules.NamePlates
    local page = C:Show("NamePlates")
    local gate, colors
    for _, r in ipairs(page.rows) do
        if r.item.key == "threat.enabled" then gate = r end
        if r.item.label == "NP_THREAT_PICK" then colors = r end
    end
    assert(gate and colors and gate.card.gateRow == gate, "the threat switch is not its card's gate")
    page.tabs.onChange(page.tabs, 2)
    page:Layout()
    assert(gate.mode == "gate", "the gate row was not laid out in the card header")
    local swatch = colors.control.swatches[1]
    ns.DB:Set(m, "threat.enabled", false); page:Refresh()
    assert(swatch.disabled, "a gated-off card left its rows enabled")
    ns.DB:Set(m, "threat.enabled", true); page:Refresh()
    assert(not swatch.disabled, "turning the gate on did not enable its rows")
    -- every gate is the first row under a header
    for key, schema in pairs(ns.options) do
        for i, item in ipairs(schema) do
            if item.gate then assert(schema[i - 1] and schema[i - 1].type == "header", key .. ": a gate is not right after a header") end
        end
    end
end)
-- layout check: on every settings page, at a wide and a narrow window, no row's text runs under its control
-- or past its bottom (into the next row). Metrics are approximate (GLYPH_W per character, LINE_H per line).
try("layout: no overlap", function()
    local C, bad, checked = ns.Config, {}, 0
    local keys = {}
    for _, m in ipairs(ns.moduleList) do keys[#keys + 1] = m.key end
    for k in pairs(C.builders or {}) do keys[#keys + 1] = k end
    local function fail(page, r, why) bad[#bad + 1] = ("%s / %s: %s"):format(page, tostring(r.item and (r.item.label or r.item.text)), why) end
    for _, width in ipairs({ 1100, 700 }) do
        for _, key in ipairs(keys) do
            local page = C:Show(key)
            if page and page.Layout and page.scroll then
                rawset(page.scroll.child, "GetWidth", function() return width end)
                local tabs = page.tabList and #page.tabList > 1 and #page.tabList or 1
                for t = 1, tabs do
                    if page.tabs then page.tabs.onChange(page.tabs, t) else page:Layout() end
                    for _, r in ipairs(page.rows or {}) do
                        local rowW, rowH = rawget(r, "__w"), rawget(r, "__h")
                        if r:IsShown() and rowW and rowH and r.mode ~= "gate" then
                            checked = checked + 1
                            if r.isDescription then
                                local tw = rawget(r.text, "__w")
                                if not tw then rawset(r.text, "__w", rowW - 32) end
                                local need = textLines(r.text) * LINE_H + 12
                                if not tw then rawset(r.text, "__w", nil) end
                                if rowH + 1 < need then fail(key, r, ("text needs %d px, row is %d"):format(need, rowH)) end
                            elseif r.desc and r.desc:IsShown() then
                                local dw = rawget(r.desc, "__w") or 0
                                local ctrl = (r.control and not r.item.fullWidth) and (rawget(r.control, "__w") or 0) or 0
                                local indent = r.icon and 38 or 16
                                if dw <= 0 then
                                    fail(key, r, "description has no width (measured as one line)")
                                    rawset(r.desc, "__w", math.max(60, rowW - indent - ctrl - 32)) -- what the anchors give it
                                elseif indent + dw > rowW - ctrl - 16 + 1 then fail(key, r, ("description runs under the control: row %d, text %d, control %d"):format(rowW, dw, ctrl)) end
                                local need = 9 + LINE_H + 4 + textLines(r.desc) * LINE_H + 10
                                if dw <= 0 then rawset(r.desc, "__w", nil) end
                                if rowH + 1 < need then fail(key, r, ("needs %d px, row is %d"):format(need, rowH)) end
                            end
                            if r.label and r.label:IsShown() and not rawget(r.label, "__w") then fail(key, r, "label has no width") end
                        end
                    end
                end
            end
        end
    end
    print(("  layout check: %d rows checked, %d problems"):format(checked, #bad))
    for i = 1, math.min(#bad, tonumber(os.getenv("VUI_LAYOUT_SHOW")) or 15) do print("    " .. bad[i]) end
    assert(#bad == 0, #bad .. " layout problems")
end)
-- default positions: no two Vortex elements that are on out of the box overlap (1366x768 UIParent)
-- T1-5 fresh install: every Vortex frame Layout mode lists, at its default spot, must not overlap another and must
-- stay on screen (the in-game diagnostics of 5 Dec found the defaults stacked). Screens in UI units (768 / scale tall):
-- the game's default scale on 16:9 and 21:9, the owner's 1440p at the 64 % floor, and 1080p pixel-perfect.
-- VUI_LAYOUT_DUMP=1 prints every rect; VUI_LAYOUT_SIZE=WxH tests one screen only.
local LAYOUT_SCREENS = { { 1366, 768 }, { 1792, 768 }, { 1920, 1080 }, { 2133, 1200 }, { 2800, 1200 } }
local function defaultLayout(W, H, all)
    local UI, M = env.UIParent, ns:GetModule("Movers")
    local oldRoot, oldW, oldH = Geo.root, Geo.rootW, Geo.rootH
    local oldUW, oldUH = rawget(UI, "__w"), rawget(UI, "__h")
    Geo.root = UI
    Geo.rootW, Geo.rootH = W, H
    rawset(UI, "__w", W); rawset(UI, "__h", H)
    local function shown(f)
        local x = f
        while x and x ~= UI do
            if rawget(x, "__shown") == false then return false end
            x = Geo.parent[x]
        end
        return true
    end
    -- Vortex's own elements only (not the Blizzard windows Movers can also hold)
    local FAMILY = { ab = true, uf = true, gf = true, cb = true, auras = true, em = true, dm = true, tr = true }
    local list, out = {}, {}
    Geo.Measure(function()
    for _, e in ipairs(M:GetEntries()) do
        local f = e.owned and e.target
        local active = not (e.store and e.store.active) or e.store.active()
        if f and active and shown(f) and FAMILY[e.key:match("^(%a+)%.") or ""] then
            local l, b, w, h = Geo.Rect(f)
            if l and w and w >= 2 and h >= 2 then
                list[#list + 1] = { key = e.key, r = { l, b, w, h } }
                if l < -1 or b < -1 or l + w > W + 1 or b + h > H + 1 then
                    out[#out + 1] = ("%s off screen (%d,%d %dx%d)"):format(e.key, l, b, w, h)
                end
            end
        end
    end
    end)
    -- what Vortex does not move but must leave room for: Blizzard's Cooldown Manager rows at their Edit Mode
    -- defaults (Blizzard_EditMode/Mainline/EditModePresetLayouts.lua, both games: Essential BOTTOM 310 with ten 50 px
    -- icons, Utility 240 with seven 30 px, tracked buffs 370 with four 40 px) and, where the game has it, the threat
    -- meter, which only shows in combat
    local function fixed(key, point, x, y, w, h)
        local px = point:find("LEFT") and 0 or point:find("RIGHT") and W - w or (W - w) / 2
        local py = point:find("BOTTOM") and 0 or point:find("TOP") and H - h or (H - h) / 2
        list[#list + 1] = { key = key, r = { px + x, py + y, w, h } }
    end
    -- the boss timeline's box is one bar: its stack grows from there to the most bars it shows
    local Enc = ns.modules.Encounters
    local tl = Enc and Enc.db and Enc.db.timeline
    for _, x in ipairs(tl and list or {}) do
        if x.key == "em.EncounterBars" then
            local full = tl.max * (tl.height + tl.spacing) - tl.spacing
            if tl.grow == "DOWN" then x.r[2] = x.r[2] + x.r[4] - full end
            x.r[4] = full
        end
    end
    fixed("cdm.essential", "BOTTOM", 0, 310, 518, 50)
    fixed("blizzard.minimap", "TOPRIGHT", 0, 0, 256, 256) -- MinimapCluster (Blizzard_Minimap, both games)
    fixed("blizzard.micro", "BOTTOMRIGHT", -6, 6, 232, 90) -- micro menu and bags: Retail's default (bags end at 96, report of 23 Dec); on Forever where the Vortex game layout puts them
    fixed("cdm.utility", "BOTTOM", 0, 240, 222, 30)
    fixed("cdm.buffs", "BOTTOM", 0, 370, 175, 40)
    local DMod = ns:GetModule("DamageMeter")
    local th = DMod and DMod.db and DMod.db.threat
    local listed = false
    for _, x in ipairs(list) do listed = listed or x.key == "dm.threat" end
    if th and th.enabled and ns:Supports("threatMeter") and not listed then fixed("dm.threat", th.point, th.x, th.y, th.width, 22 + th.rows * 18) end
    local hits = {}
    -- never on screen together: the party frames give way to the raid frames (main tanks show in a raid only)
    -- (the Mythic+ timer runs in five-player keys, where the raid and main tank frames never show)
    local apart = { ["gf.party|gf.raid"] = true, ["gf.party|gf.tanks"] = true,
        ["gf.raid|em.MythicPlusTimer"] = true, ["gf.tanks|em.MythicPlusTimer"] = true,
        ["ab.stance|ab.vehicle"] = true } -- (the stance bar hides in a vehicle, where the exit button shows)
    -- boss-fight overlays are checked from 1080 tall up: a 768-tall screen (1080p at the game's own scale) has no room
    -- left for them beside raid frames, debuffs and boss frames; the setup wizard's screen fit step answers it (T1-4)
    local LATE = { ["em.EncounterWarnings"] = true, ["em.EncounterBars"] = true, ["em.EncounterBarsBig"] = true }
    for i = 1, #list do for j = i + 1, #list do
        local a, b = list[i].r, list[j].r
        if apart[list[i].key .. "|" .. list[j].key] or apart[list[j].key .. "|" .. list[i].key] then a = nil end
        if H < 1080 and not all and (LATE[list[i].key] or LATE[list[j].key]) then a = nil end
        -- (768 tall, standard fit: the meter meets the micro menu; the compact fit narrows it)
        local pair = list[i].key .. "|" .. list[j].key
        if H < 1080 and not all and (pair == "dm.meter1|blizzard.micro" or pair == "blizzard.micro|dm.meter1") then a = nil end
        local ox = a and math.min(a[1] + a[3], b[1] + b[3]) - math.max(a[1], b[1]) or 0
        local oy = a and math.min(a[2] + a[4], b[2] + b[4]) - math.max(a[2], b[2]) or 0
        if ox > 2 and oy > 2 then hits[#hits + 1] = ("%s x %s (%dx%d)"):format(list[i].key, list[j].key, ox, oy) end
    end end
    if os.getenv("VUI_LAYOUT_DUMP") then
        print(("  -- %dx%d"):format(W, H))
        for _, x in ipairs(list) do print(("  %-28s %5d %5d %4dx%-4d"):format(x.key, x.r[1], x.r[2], x.r[3], x.r[4])) end
        for _, h in ipairs(hits) do print("  OVERLAP " .. h) end
        for _, o in ipairs(out) do print("  OUTSIDE " .. o) end
    end
    Geo.root, Geo.rootW, Geo.rootH = oldRoot, oldW, oldH
    rawset(UI, "__w", oldUW); rawset(UI, "__h", oldUH)
    assert(#list > 10, "default layout measured too few frames: " .. #list)
    for _, o in ipairs(out) do hits[#hits + 1] = o end
    return hits
end
-- T1-4 layout sets: each one lays out cleanly on every test screen, switching back gives the defaults, and a value
-- the player set by hand is never moved
try("layout sets", function()
    local was = ns.DB:GetProfileName()
    assert(ns.DB:NewProfile("SetCheck") ~= false, "fresh profile")
    ns.DB:SetProfile("SetCheck")
    local G, UF = ns.modules.General, ns.modules.UnitFrames
    local GF = ns:GetModule("GroupFrames")
    local raid = GF and GF.db and GF.db.profiles.raid
    local keepGroups = raid and raid.groups
    if raid then raid.groups = 4; GF:Layout() end -- the real 20-player state, as in "default layout"
    local bad = {}
    local UI = env.UIParent
    for _, sz in ipairs(LAYOUT_SCREENS) do
        -- a set is put on for the screen in use: the spread is worked out from its width
        local ow, oh = rawget(UI, "__w"), rawget(UI, "__h")
        rawset(UI, "__w", sz[1]); rawset(UI, "__h", sz[2])
        for _, name in ipairs(G.LAYOUT_SET_ORDER) do
            assert(G:ApplyLayoutSet(name), "set " .. name .. " refused")
            local hits = defaultLayout(sz[1], sz[2])
            -- and a 40-player raid (the large profile lent to the raid slot, as in "default layout")
            if raid then
                local profiles = GF.db.profiles
                profiles.raid = profiles.large; GF:Layout()
                for _, h in ipairs(defaultLayout(sz[1], sz[2])) do hits[#hits + 1] = "large: " .. h end
                profiles.raid = raid; GF:Layout()
            end
            if #hits > 0 then bad[#bad + 1] = name .. " " .. sz[1] .. "x" .. sz[2] .. ": " .. table.concat(hits, "; ") end
        end
        G:ApplyLayoutSet("classic")
        rawset(UI, "__w", ow); rawset(UI, "__h", oh)
    end
    if raid then raid.groups = keepGroups; GF:Layout() end
    assert(G.WideSpread(1366) == 0 and G.WideSpread(2133) == 130, "the wide spread does not follow the screen")
    -- every entry names a setting that exists (a wrong path did nothing, silently)
    for name, set in pairs(G.LAYOUT_SETS) do
        for _, e in ipairs(set) do
            if e.module then
                local mod = ns.modules[e.module]
                assert(not mod or ns.Util.GetPath(mod.defaults, e.path) ~= nil, name .. ": no setting " .. e.module .. "." .. e.path)
            end
        end
    end
    local ow = rawget(UI, "__w"); rawset(UI, "__w", 2133)
    G:ApplyLayoutSet("wide")
    rawset(UI, "__w", ow)
    assert(UF.db.units.player.x == -420, "wide did not move the player frame")
    G:ApplyLayoutSet("classic")
    assert(UF.db.units.player.x == UF.defaults.units.player.x, "classic did not bring the player frame back")
    ns.DB:Set(UF, "units.player.x", -300)
    rawset(UI, "__w", 2133)
    G:ApplyLayoutSet("wide")
    rawset(UI, "__w", ow)
    assert(UF.db.units.player.x == -300, "a hand-placed frame was moved by a set")
    G:ApplyLayoutSet("classic")
    ns.DB:SetProfile(was)
    ns.DB:DeleteProfile("SetCheck")
    assert(#bad == 0, "layout set overlaps: " .. table.concat(bad, " | "))
end)

-- T1-4 the setup commits only at Finish: Cancel puts back what it changed; the close button pauses a first setup
try("setup cancel and resume", function()
    local I, G = ns.Installer, ns.modules.General
    local ui = ns.DB.sv.global.ui
    local keep = { ui.setupDone, ui.setupStarted, ui.setupSnapshot, ui.setupStep, ui.stylePicked }
    ui.setupSnapshot, ui.setupDone = nil, false
    local before = G.db.layoutSet
    ns.Config:ShowInstaller(3)
    assert(type(ui.setupSnapshot) == "table" and ui.setupStep == 3, "the setup did not keep its start or step")
    G:ApplyLayoutSet("wide")
    I:Close()
    assert(ui.setupSnapshot and not ui.setupDone, "closing a first setup ended it")
    ns.Config:ShowSetupFinish()
    assert(I.index == 3, "the setup did not come back at its step (" .. tostring(I.index) .. ")")
    I:Cancel()
    assert(G.db.layoutSet == before and ns.modules.UnitFrames.db.units.player.x == ns.modules.UnitFrames.defaults.units.player.x,
        "Cancel did not put the layout back")
    assert(ui.setupSnapshot == nil and ui.setupDone, "Cancel left the setup open")
    ns.Config:ShowInstaller(1)
    G:ApplyLayoutSet("low")
    I:Finish(false)
    assert(ui.setupSnapshot == nil and G.db.layoutSet == "low", "Finish did not keep the choice")
    G:ApplyLayoutSet(before)
    ui.setupDone, ui.setupStarted, ui.setupSnapshot, ui.setupStep, ui.stylePicked = keep[1], keep[2], keep[3], keep[4], keep[5]
end)

try("default layout", function()
    local only = os.getenv("VUI_LAYOUT_SIZE")
    local bad = {}
    -- a fresh profile: what a new install sees, whatever earlier tests changed
    local was = ns.DB:GetProfileName()
    assert(ns.DB:NewProfile("LayoutCheck") ~= false, "fresh profile")
    ns.DB:SetProfile("LayoutCheck")
    for _, sz in ipairs(LAYOUT_SCREENS) do
        local tag = sz[1] .. "x" .. sz[2]
        if not only or only == tag then
            -- the raid frames in both real states: up to 20 players (raid profile, four groups) and 21-40 (large)
            -- (the harness is never in a raid, so the large profile is lent to the raid slot while it is measured)
            local GF = ns:GetModule("GroupFrames")
            local profiles = GF and GF.db and GF.db.profiles
            local raid, keepGroups = profiles and profiles.raid, profiles and profiles.raid.groups
            local hits = {}
            for _, state in ipairs({ { "raid", 4 }, { "large", nil } }) do
                if profiles then
                    profiles.raid = state[1] == "large" and profiles.large or raid
                    raid.groups = state[2] or keepGroups
                    GF:Layout()
                end
                for _, h in ipairs(defaultLayout(sz[1], sz[2])) do hits[#hits + 1] = state[1] .. ": " .. h end
            end
            if profiles then profiles.raid, raid.groups = raid, keepGroups; GF:Layout() end
            if #hits > 0 then bad[#bad + 1] = tag .. ": " .. table.concat(hits, "; ") end
            -- the compact layout fit: everything, the boss-fight overlays too, fits a 768-tall screen
            if sz[2] < 1080 then
                local G = ns.modules.General
                G:ApplyFit("compact")
                hits = {}
                for _, state in ipairs({ { "raid", 4 }, { "large", nil } }) do
                    if profiles then
                        profiles.raid = state[1] == "large" and profiles.large or raid
                        raid.groups = state[2] or keepGroups
                        GF:Layout()
                    end
                    for _, h in ipairs(defaultLayout(sz[1], sz[2], true)) do hits[#hits + 1] = state[1] .. ": " .. h end
                end
                if profiles then profiles.raid, raid.groups = raid, keepGroups; GF:Layout() end
                G:ApplyFit("standard")
                if #hits > 0 then bad[#bad + 1] = tag .. " (compact): " .. table.concat(hits, "; ") end
            end
            -- from 1080 tall up, all three meter windows fit too (a 768-tall screen has room for one)
            local DM = ns:GetModule("DamageMeter")
            if sz[2] >= 1080 and DM and DM.SetupMeter and DM:IsEnabled() and DM.db.engine == "vortex" then
                local keep = DM.db.meter.windows
                DM.db.meter.windows = sz[2] >= 1200 and 3 or 2
                DM:SetupMeter()
                if raid then raid.groups = 4; GF:Layout() end
                hits = defaultLayout(sz[1], sz[2])
                if raid then raid.groups = keepGroups; GF:Layout() end
                DM.db.meter.windows = keep
                DM:SetupMeter()
                if #hits > 0 then bad[#bad + 1] = tag .. " (3 meters): " .. table.concat(hits, "; ") end
            end
        end
    end
    ns.DB:SetProfile(was)
    ns.DB:DeleteProfile("LayoutCheck")
    assert(#bad == 0, "default layout overlaps: " .. table.concat(bad, " | "))
end)
-- the Edit Mode layout made for Vortex: added beside the player's own, never over it, and the way back
try("vortex game layout", function()
    local EM = ns.EditMode
    local saved = {}
    local function lend(name, v) saved[name] = rawget(env, name); rawset(env, name, v) end
    local function sys(system, index, rel, settings)
        return { system = system, systemIndex = index, settings = settings or {}, isInDefaultPosition = true,
            anchorInfo = { point = "BOTTOM", relativeTo = rel or "UIParent", relativePoint = "BOTTOM", offsetX = 0, offsetY = 0 } }
    end
    local function modern(rel)
        return { sys(8), sys(12, nil, nil, { { setting = 0, value = 40 } }), sys(13, nil, rel), sys(14, nil, rel), sys(15, 1), sys(15, 2), sys(20, 1) }
    end
    local micro = "UIParent"
    lend("CopyTable", function(t) local function c(x) if type(x) ~= "table" then return x end
        local o = {} for k, v in pairs(x) do o[k] = c(v) end return o end return c(t) end)
    lend("Enum", setmetatable({ EditModePresetLayoutsMeta = { NumValues = 3 }, EditModeLayoutType = { Preset = 0, Account = 1, Character = 2 },
        EditModeSystem = { ChatFrame = 8, ObjectiveTracker = 12, MicroMenu = 13, Bags = 14, StatusTrackingBar = 15 },
        EditModeObjectiveTrackerSetting = { Height = 0 },
        EditModeStatusTrackingBarSystemIndices = { StatusTrackingBar1 = 1, StatusTrackingBar2 = 2 } }, { __index = env.Enum }))
    lend("Constants", { EditModeConsts = { EditModeMaxLayoutsPerType = 5 } })
    lend("EditModePresetLayoutManager", { GetCopyOfPresetLayouts = function() return { { layoutIndex = 0, layoutName = "Modern", layoutType = 0, systems = modern(micro) } } end })
    local mine = modern(); mine[1].anchorInfo.offsetX = 77
    local server = { activeLayout = 4, layouts = { { layoutName = "A", layoutType = 1, systems = mine }, { layoutName = "Alt", layoutType = 2, systems = modern() } } }
    lend("C_EditMode", { GetLayouts = function() return env.CopyTable(server) end,
        SaveLayouts = function(i) server.layouts = env.CopyTable(i.layouts) end,
        SetActiveLayout = function(i) server.activeLayout = i end,
        OnLayoutAdded = function(i, on) if on then server.activeLayout = i end end })
    local combat, shown = false, false
    lend("InCombatLockdown", function() return combat end)
    lend("EditModeManagerFrame", { IsShown = function() return shown end })
    local g = ns.DB.sv.global
    local places, before = g.layouts["Vortex UI"], g.gameLayoutBefore
    g.layouts["Vortex UI"], g.gameLayoutBefore = nil, nil
    local ok, err = pcall(function()
        combat = true
        assert(select(2, EM:UseVortexLayout()) == ns.L.GEN_GAME_LAYOUT_COMBAT and #server.layouts == 2, "changed the game's layout in combat")
        combat, shown = false, true
        assert(select(2, EM:UseVortexLayout()) == ns.L.GEN_GAME_LAYOUT_EDITING, "changed it under an open Edit Mode")
        shown = false
        assert(EM:UseVortexLayout() == true and #server.layouts == 3, "layout not added")
        local new = server.layouts[2]
        assert(new.layoutName == "Vortex UI" and new.layoutType == 1 and server.activeLayout == 5, "not the active account layout")
        assert(server.layouts[1].layoutName == "A" and server.layouts[1].systems[2].settings[1].value == 40, "the player's layout changed")
        local by = {}
        for _, s in ipairs(new.systems) do by[s.system .. "." .. (s.systemIndex or 0)] = s end
        assert(by["8.0"].anchorInfo.offsetX == 77, "the player's chat window moved")
        assert(by["13.0"].anchorInfo.point == "BOTTOMRIGHT" and by["14.0"].anchorInfo.relativeTo == "MicroMenuContainer", "micro menu left under the bars")
        assert(by["15.1"].anchorInfo.point == "TOP" and by["20.1"].isInDefaultPosition, "experience bar or cooldown rows misplaced")
        -- a second click only switches; the way back is the layout by name
        assert(EM:UseVortexLayout() and #server.layouts == 3, "layout added twice")
        assert(EM:LeaveVortexLayout() and server.activeLayout == 4, "not back on the player's layout")
        -- the tracker fits under the minimap on every screen; Retail's micro menu corner stays the game's own
        micro = "MicroButtonAndBagsBar"
        for _, h in ipairs({ 768, 1080, 1200 }) do
            local set = EM.VortexSystems(modern(micro), nil, h)
            assert(275 + 400 + set[2].settings[1].value * 10 <= h, "tracker taller than the screen at " .. h)
            assert(set[3].anchorInfo.relativeTo == micro and set[4].isInDefaultPosition, "Retail's micro menu was moved")
        end
        -- five account layouts: refused, nothing saved
        server.layouts = {}
        for i = 1, 5 do server.layouts[i] = { layoutName = "L" .. i, layoutType = 1, systems = modern() } end
        assert(select(2, EM:UseVortexLayout()) == ns.L.GEN_GAME_LAYOUT_FULL and #server.layouts == 5, "a sixth account layout was saved")
    end)
    g.layouts["Vortex UI"], g.gameLayoutBefore = places, before
    for name in pairs({ CopyTable = 1, Enum = 1, Constants = 1, EditModePresetLayoutManager = 1, C_EditMode = 1, InCombatLockdown = 1, EditModeManagerFrame = 1 }) do
        rawset(env, name, saved[name])
    end
    assert(ok, err)
end)
-- T1-1 / audit 1: every part of every preview opens a quick-edit bar with its own controls (a hot spot that opened
-- nothing, or the plate's sliders for a text, was the gap)
try("every preview part has a quick bar", function()
    local C = ns.Config
    local empty = {}
    for _, key in ipairs({ "ActionBars", "UnitFrames", "CastBars", "NamePlates", "GroupFrames", "Auras", "Tracker",
        "DataTexts", "Tooltip", "MythicPlus", "Encounters" }) do
        local m = ns.modules[key]
        local page = m and m:IsEnabled() and C:Show(key)
        local stage = page and page.pinned and page.pinned.pane
        if stage then
            if stage.Redraw then stage:Redraw() end
            for _, hot in ipairs(stage.hots or {}) do
                if hot.key and hot:IsShown() and not (hot.part and hot.part.IsShown and not hot.part:IsShown()) then
                    -- a part whose rows are all greyed out here (no class resource for this class) shows no bar;
                    -- what counts is that the settings it names exist on the page, in a row or in a row's cog
                    local known = {}
                    for _, row in ipairs(page.rows) do
                        known[row.item.key or 0] = true
                        for _, sub in ipairs(row.item.cog or {}) do known[sub.key or 0] = true end
                    end
                    local pop, n = C.QuickEdit(page, m, hot.key, hot)
                    if pop and pop.Hide then pop:Hide() end
                    if hot.quick then
                        for _, k in ipairs(hot.quick) do if not known[k] then empty[#empty + 1] = key .. ":" .. hot.key .. " names " .. k end end
                    elseif not (pop and n and n >= 1) then
                        empty[#empty + 1] = key .. ":" .. hot.key
                    end
                end
            end
        end
    end
    assert(#empty == 0, "preview parts with no quick bar: " .. table.concat(empty, ", "))
end)
-- Blizzard's nameplate under a Vortex plate stays faded when CompactUnitFrame sets its alpha back (two plates
-- on each mob in game; 6 Dec audit)
try("blizzard plate stays faded under ours", function()
    local NP = ns.modules.NamePlates
    if not (NP and NP.FadeBlizzardPlate) then return end
    local uf, a = env.CreateFrame("Frame", nil, env.UIParent), 1
    rawset(uf, "SetAlpha", function(_, v) a = v end); rawset(uf, "GetAlpha", function() return a end)
    NP.FadeBlizzardPlate(uf, true)
    uf:SetAlpha(1) -- what CompactUnitFrame_UpdateCenterStatusIcon does on range, phase and flag updates
    assert(uf:GetAlpha() == 0, "Blizzard's plate came back under ours")
    NP.FadeBlizzardPlate(uf, false)
    uf:SetAlpha(0.5)
    assert(uf:GetAlpha() == 0.5, "a released plate is still forced see-through")
end)
-- a new instance: the meter keeps its fights, starts anew (the game's setting) or asks; only a really new run counts
try("damage meter: entering a new instance", function()
    local DM, W, L = ns.modules.DamageMeter, ns.Widgets, ns.L
    local keep = {}
    for _, k in ipairs({ "GetInstanceInfo", "C_CVar", "C_DamageMeter", "time", "C_Timer" }) do keep[k] = rawget(env, k) end
    rawset(env, "C_Timer", setmetatable({ After = function(_, fn) fn() end }, { __index = keep.C_Timer }))
    local ask, asked, resets, now, cvars = W.Ask, nil, 0, 1000, {}
    W.Ask = function(o) asked = o; return {} end
    local at = { "Deadmines", "party", 23, "", 5, 0, false, 36 }
    rawset(env, "GetInstanceInfo", function() return unpack(at) end)
    rawset(env, "time", function() return now end)
    rawset(env, "C_CVar", { GetCVar = function(n) return cvars[n] or "0" end, GetCVarBool = function(n) return cvars[n] == "1" end,
        SetCVar = function(n, v) cvars[n] = v end })
    rawset(env, "C_DamageMeter", { GetAvailableCombatSessions = function() return { {} } end, GetCombatSessionFromType = function() return {} end,
        ResetAllCombatSessions = function() resets = resets + 1 end })
    local function enter(place, login, reload)
        asked = nil
        at = place
        fire("PLAYER_ENTERING_WORLD", login or false, reload or false)
        return asked
    end
    local ok, err = pcall(function()
        DM.global.run = nil
        local CVAR = "damageMeterResetOnNewInstance"
        assert(DM:NewRun() == "keep", "as the game has it")
        DM:SetNewRun("reset")
        assert(cvars[CVAR] == "1" and DM:NewRun() == "reset", "the game's own setting starts it anew")
        local dungeon, world = at, { "Elwynn", "none", 0, "", 0, 0, false, 0 }
        assert(not enter(dungeon), "nobody asks while it is not wanted")
        DM:SetNewRun("ask")
        assert(cvars[CVAR] == "0" and DM:NewRun() == "ask", "asking: the game leaves it alone")
        local q = enter(dungeon)
        assert(q and q.text:find("Deadmines") and q.ok == L.DM_RESET and q.cancel == L.DM_NEW_KEEP, "a question at the first door")
        q.onOk()
        assert(resets == 1, "yes: every fight is gone")
        enter(world); now = now + 60
        assert(not enter(dungeon), "back after a death: the same run")
        at = { "Deadmines", "party", 8, "", 5, 0, false, 36 } -- (the keystone went in)
        enter(world); now = now + 60
        assert(not enter({ "Deadmines", "party", 8, "", 5, 0, false, 36 }), "a started keystone is the same dungeon")
        assert(not enter(dungeon, false, true) and not enter(dungeon, true, false), "never after a reload or a login")
        fire("LFG_COMPLETION_REWARD")
        enter(world)
        assert(enter(dungeon), "the same dungeon after a finished run is a new one")
        enter(world); now = now + 31 * 60
        assert(enter(dungeon), "and half an hour later")
        assert(enter({ "Stockades", "party", 1, "", 5, 0, false, 34 }), "another dungeon")
        local arena = { "Nagrand", "arena", 0, "", 0, 0, false, 559 }
        assert(enter(arena), "an arena"); enter(world)
        assert(enter(arena), "is new every time"); enter(world)
        env.C_DamageMeter.GetAvailableCombatSessions = function() return {} end
        assert(not enter(dungeon), "nothing recorded, nothing to ask")
        DM:SetNewRun("keep")
        env.C_DamageMeter.GetAvailableCombatSessions = function() return { {} } end
        assert(not enter(arena), "off again")
    end)
    W.Ask, DM.global.run = ask, nil
    for k in pairs(keep) do rawset(env, k, keep[k]) end
    DM.db.meter.askNew = false
    DM:SetupNewRun(true); DM:SetupNewRun()
    assert(ok, err)
end)
-- T1-6: on Forever the meter's rate showed as raw decimals ("9.1K (0.0021...)"); values go through
-- AbbreviateLargeNumbers like Blizzard's own meter
try("damage meter values rounded like Blizzard's", function()
    local DM = ns.modules.DamageMeter
    if not (DM and DM.PaintValue) then return end
    local used = {}
    local keepL, keepN = rawget(env, "AbbreviateLargeNumbers"), rawget(env, "AbbreviateNumbers")
    rawset(env, "AbbreviateLargeNumbers", function(v) used[#used + 1] = v; return "L" end)
    rawset(env, "AbbreviateNumbers", function() error("AbbreviateNumbers used for meter values") end)
    local text
    local fs = { SetText = function(_, t) text = t end, SetFormattedText = function(_, f, ...) text = f:format(...) end }
    local ok, err = pcall(DM.PaintValue, fs, {}, "both", 9100, 91)
    rawset(env, "AbbreviateLargeNumbers", keepL); rawset(env, "AbbreviateNumbers", keepN)
    assert(ok, err)
    assert(#used == 2 and text == "L (L)", "meter values not written with AbbreviateLargeNumbers")
    -- a fight left open over a logout counts on for days (8 Dec): no clock, and the total without a "(0.0)" rate
    DM.PaintValue(fs, {}, "both", 9160, 0.036)
    assert(not text:find("(", 1, true), "a rate of nothing was written: " .. text)
    assert(DM.Clock(161) == "2:41" and DM.Clock(4209 * 60 + 26) == nil, "the meter clock shows days")
end)
-- bars 6-8 switched on in the game's settings come over to Vortex once; every Blizzard bar steps aside, so no row of
-- empty boxes stays in the middle of the screen (8 Dec)
try("game bars 6 to 8 taken over", function()
    local AB = ns.modules.ActionBars
    local B, bars = AB.BarsEngine, AB.db.bars
    local keep = { bars.bar6.enabled, bars.bar7.enabled, bars.bar6.follow, bars.bar7.follow, bars.bar8.follow }
    local had = rawget(env, "GetActionBarToggles")
    bars.bar6.enabled, bars.bar7.enabled, bars.bar6.follow, bars.bar7.follow, bars.bar8.follow = false, false, true, true, true
    rawset(env, "GetActionBarToggles", function() return false, false, false, false, false, false, false end)
    B.FollowGame()
    assert(bars.bar6.follow, "taken as answered before the game knew its bars")
    rawset(env, "GetActionBarToggles", function() return true, true, true, true, false, true, false end)
    B.FollowGame()
    assert(bars.bar7.enabled and not bars.bar6.enabled and not bars.bar7.follow, "the game's bar 7 was not taken over")
    bars.bar7.enabled = false
    B.FollowGame()
    assert(not bars.bar7.enabled, "a bar switched off by the player came back")
    bars.bar6.enabled, bars.bar7.enabled, bars.bar6.follow, bars.bar7.follow, bars.bar8.follow = unpack(keep)
    rawset(env, "GetActionBarToggles", had)
end)
-- the two errors of the 8 Dec report
try("search result of a hidden row, window shift without a new anchor", function()
    local C = ns.Config
    local page = C:Show("General")
    for _, row in ipairs(page.rows) do if row.item.key == "scale.value" then rawset(row, "GetTop", function() return nil end) end end
    assert(page:FocusKey("scale.value"), "the UI scale row was not found")
    for _, row in ipairs(page.rows) do if row.item.key == "scale.value" then rawset(row, "GetTop", nil) end end
    local f = C.frame
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 100, -100)
    local set, moved = f.SetPoint, false
    rawset(f, "GetNumPoints", function() return 1 end)
    rawset(f, "GetPoint", function() return "TOPLEFT", env.UIParent, "TOPLEFT", 100, -100 end)
    rawset(f, "SetPoint", function() error("anchored again") end)
    rawset(f, "AdjustPointsOffset", function() moved = true end)
    local ok, err = pcall(C.SnapPosition, f)
    for _, k in ipairs({ "GetNumPoints", "GetPoint", "SetPoint", "AdjustPointsOffset" }) do rawset(f, k, nil) end
    assert(ok and moved and f.SetPoint == set, err or "the window was not shifted")
end)
-- game windows first (owner, 5 Dec): no replacement window by default. The game's own windows wear Vortex's frame (24 Dec), or
-- keep theirs in Vortex's colour (window style "Blizzard"); either way everything comes back when it is switched off
try("skins keep the game's windows", function()
    local S = ns.modules.Skins
    if not (S and S.db and S.SkinWindow) then return end
    for k, v in pairs(S.defaults) do
        if k:match("^own") then assert(v == false, k .. " stands in for a Blizzard window by default") end
    end
    assert(S.defaults.titleStyle == "vortex" and S.defaults.darkPages and S.defaults.others, "the game's windows are not in Vortex's look by default")
    local keep = S.db.titleStyle
    for _, style in ipairs({ "vortex", "minimal", "blizzard" }) do
        S.db.titleStyle = style
        local f = env.CreateFrame("Frame", nil, env.UIParent)
        f.NineSlice = env.CreateFrame("Frame", nil, f)
        f.NineSlice.TopEdge = f.NineSlice:CreateTexture()
        f.NineSlice.Center = f.NineSlice:CreateTexture()
        f.PortraitContainer = env.CreateFrame("Frame", nil, f)
        f.Bg = f:CreateTexture()
        local tint, alpha = 1, { NineSlice = 1, PortraitContainer = 1, Bg = 1 }
        rawset(f.NineSlice.TopEdge, "SetVertexColor", function(_, r) tint = r end)
        for k in pairs(alpha) do rawset(f[k], "SetAlpha", function(_, a) alpha[k] = a end) end
        S.SkinWindow(f, false)
        ns.Skin:Reapply()
        assert(alpha.Bg == 0, style .. ": the window's fill was not replaced")
        if style == "blizzard" then
            assert(alpha.NineSlice == 1 and alpha.PortraitContainer == 1, "the window's own frame or portrait was hidden")
            assert(tint < 1, "the frame was not tinted toward the theme")
        else
            assert(alpha.NineSlice == 0, style .. ": the metal frame is still there")
            assert(alpha.PortraitContainer == (style == "vortex" and 1 or 0), style .. ": the portrait")
        end
        S.UnskinWindow(f)
        assert(alpha.Bg == 1 and alpha.NineSlice == 1 and alpha.PortraitContainer == 1 and tint == 1, style .. ": a piece of the window did not come back")
    end
    S.db.titleStyle = keep
    print("  skins: the game's windows in three styles, and back")
end)
-- art the game brings back by itself (a new colour has its own alpha, the mouse lights it up) stays away, and whoever undoes it
-- first gets the real thing back (24 Dec: a window switched off lost its frame for good)
try("skins: hidden art stays hidden, and comes back once", function()
    local K = ns.Skin
    local t = env.CreateFrame("Frame"):CreateTexture()
    local alpha = 0.7
    rawset(t, "GetAlpha", function() return alpha end)
    rawset(t, "SetAlpha", function(_, a) alpha = a end)
    rawset(t, "SetVertexColor", function(_, _, _, _, a) alpha = a or 1 end)
    rawset(t, "GetVertexColor", function() return 1, 1, 1, alpha end)
    K:HideRegion(t); K:KeepHidden(t)
    t:SetAlpha(1); assert(t:GetAlpha() == 0, "SetAlpha brought it back")
    t:SetVertexColor(1, 1, 1, 1); assert(t:GetAlpha() == 0, "a new colour brought it back")
    K:Restore(t)
    assert(math.abs(t:GetAlpha() - 0.7) < 0.001, "its own alpha did not come back: " .. tostring(t:GetAlpha()))
    K:Restore(t)
    t:SetAlpha(0.4); assert(math.abs(t:GetAlpha() - 0.4) < 0.001, "still held after Restore")
    -- a tint and a fade on one picture: both are undone
    K:TintRegion(t, 0, 0, 0); K:HideRegion(t); K:Restore(t)
    assert(math.abs(t:GetAlpha() - 0.4) < 0.001, "faded after a tint: its alpha was lost")
end)
-- the boss frames share the quest tracker's column: by default the tracker steps aside during a boss fight
try("quest tracker steps aside for boss fights", function()
    local Q, f = ns.modules.Quests, env.ObjectiveTrackerFrame
    if not (Q and Q.TrackerFade and f) then return end
    assert(Q.db.collapse == "boss", "the tracker does not step aside for boss fights by default")
    local alpha
    rawset(f, "SetAlpha", function(_, a) alpha = a end)
    rawset(env, "IsInInstance", function() return true, "party" end)
    Q.TrackerFade(nil, "ENCOUNTER_START")
    assert(alpha ~= 0, "tracker faded in a dungeon (the Mythic+ timer lives there)")
    Q.TrackerFade(nil, "ENCOUNTER_END")
    rawset(env, "IsInInstance", function() return true, "raid" end)
    Q.TrackerFade(nil, "ENCOUNTER_START")
    local during = alpha
    Q.TrackerFade(nil, "ENCOUNTER_END")
    rawset(f, "SetAlpha", nil)
    rawset(env, "IsInInstance", nil)
    assert(during == 0, "tracker still shown in a boss fight")
    assert(alpha == 1, "tracker not back after the fight")
end)
-- screen fit: the scale is one choice (game's own, pixel perfect, custom) and the compact layout fit changes only
-- what is still at its standard value, and comes back
try("screen fit", function()
    local G = ns.modules.General
    local keep = { G.db.scale.enabled, G.db.scale.auto, G.db.scale.value }
    G:SetScaleMode("pixel")
    assert(G.db.scale.enabled and G.db.scale.auto and G:ScaleMode() == "pixel", "pixel perfect")
    G:SetScaleMode("custom")
    assert(G.db.scale.enabled and not G.db.scale.auto and G:ScaleMode() == "custom", "custom")
    G:SetScaleMode("game")
    assert(not G.db.scale.enabled and G:ScaleMode() == "game", "the game's own")
    G.db.scale.enabled, G.db.scale.auto, G.db.scale.value = keep[1], keep[2], keep[3]
    local pw, ph, uw, uh = G.ScreenInfo()
    assert(pw and ph and uw > 0 and uh > 0, "screen info")
    local A = ns.modules.Auras
    if A and A.db then
        ns.DB:Set(A, "headers.debuffs.perRow", 5) -- set by hand: the fit leaves it
        G:ApplyFit("compact")
        assert(G.db.fit == "compact" and A.db.headers.buffs.perRow == 7, "compact buffs")
        assert(A.db.headers.debuffs.perRow == 5, "a value set by hand was changed")
        local p = ns.EditMode:GetPlace("EncounterWarnings")
        assert(p and p.point == "TOP" and p.y == -12, "compact warnings place")
        G:ApplyFit("standard")
        assert(G.db.fit == "standard" and A.db.headers.buffs.perRow == A.defaults.headers.buffs.perRow, "standard back")
        assert(ns.EditMode:GetPlace("EncounterWarnings") == nil, "warnings back to their default place")
        ns.DB:Set(A, "headers.debuffs.perRow", A.defaults.headers.debuffs.perRow)
    end
end)
-- the new default places must not move a frame the player already placed (migration step 11)
try("default layout keeps moved frames", function()
    local sv = { profiles = { P = { modules = {
        UnitFrames = { units = { player = { x = -200 }, target = { width = 300 } } },
        GroupFrames = { profiles = { large = { y = -300 } } },
    } } } }
    ns.Migrations.KeepPlaces(sv)
    local m = sv.profiles.P.modules
    local p = m.UnitFrames.units.player
    assert(p.point == "CENTER" and p.x == -200 and p.y == -190, "a moved player frame keeps its old anchor")
    assert(m.UnitFrames.units.target.point == nil, "a frame never moved takes the new layout")
    local l = m.GroupFrames.profiles.large
    assert(l.point == "TOPLEFT" and l.x == 24 and l.width == 72, "moved large raid frames keep their place and size")
end)
try("movers: default positions do not overlap", function()
    local SW, SH = 1366, 768
    local function rect(name, point, x, y, w, h)
        local ax = point:find("LEFT") and 0 or point:find("RIGHT") and SW or SW / 2
        local ay = point:find("BOTTOM") and 0 or point:find("TOP") and SH or SH / 2
        local cx = ax + x + (point:find("LEFT") and w / 2 or point:find("RIGHT") and -w / 2 or 0)
        local cy = ay + y + (point:find("BOTTOM") and h / 2 or point:find("TOP") and -h / 2 or 0)
        return { name = name, l = cx - w / 2, r = cx + w / 2, b = cy - h / 2, t = cy + h / 2 }
    end
    local list = {}
    local ab = ns.modules.ActionBars.defaults.bars
    for key, b in pairs(ab) do
        if b.enabled then
            local n, rows = b.buttons, b.rows or 1
            local per = math.ceil(n / rows)
            local w, h = per * b.width + (per - 1) * b.spacingX, rows * b.height + (rows - 1) * b.spacingY
            if b.grow == "DOWN" or b.grow == "UP" then w, h = h, w end
            list[#list + 1] = rect("ab." .. key, b.point, b.x, b.y, w, h)
        end
    end
    for key, u in pairs(ns.modules.UnitFrames.defaults.units or {}) do
        if u.enabled ~= false and u.width then list[#list + 1] = rect("uf." .. key, u.point or "CENTER", u.x, u.y, u.width, u.height) end
    end
    for key, v in pairs(ns.modules.Tracker.defaults.viewers) do
        if v.position.mode == "mover" and v.enabled ~= false then
            local n = (v.layout and v.layout.perRow) or 4
            list[#list + 1] = rect("cdm." .. key, v.position.point, v.position.x, v.position.y, 4 * 38, 36)
        end
    end
    local bad = {}
    for i = 1, #list do
        for j = i + 1, #list do
            local a, b = list[i], list[j]
            if a.l < b.r - 0.5 and b.l < a.r - 0.5 and a.b < b.t - 0.5 and b.b < a.t - 0.5 then bad[#bad + 1] = a.name .. " x " .. b.name end
        end
    end
    print(("  default positions: %d elements, %d overlaps"):format(#list, #bad))
    for _, b in ipairs(bad) do print("    " .. b) end
    assert(#list >= 8, "too few elements checked: " .. #list)
    assert(#bad == 0, #bad .. " overlapping defaults")
end)
local function U_GetPath(t, path)
    for part in path:gmatch("[^.]+") do if type(t) ~= "table" then return nil end; t = t[part] end
    return t
end
-- multi-select: shift-selected / Edit all elements all get the edit; positions stay per element; "Copy from"
-- keeps each element's position; rows show "mixed" when the selected elements differ
try("multi-select editing", function()
    local C = ns.Config
    for _, case in ipairs({ { "ActionBars", "bars.@.width", 30 }, { "UnitFrames", "units.@.height", 33 },
                            { "CastBars", "bars.@.height", 21 }, { "NamePlates", "styles.@.width", 111 } }) do
        local key, path, v = case[1], case[2], case[3]
        local m = ns.modules[key]
        local page = C:Show(key)
        local sc = page.scope
        if m and m:IsEnabled() and sc and #sc.values >= 2 then
            local a, b = sc.values[1].value, sc.values[2].value
            local c = (sc.values[3] or sc.values[1]).value
            local root = path:match("^([^.]+)")
            local leaf = path:match("@%.(.+)$")
            if m.db[root][a] and U_GetPath(m.db[root][a], leaf) ~= nil then
                sc.unit, sc.mode, sc.multi = a, "multi", { [b] = true }
                local row
                for _, r in ipairs(page.rows) do if r.item.key == path then row = r end end
                assert(row, key .. ": no row " .. path)
                local old = { U_GetPath(m.db[root][a], leaf), U_GetPath(m.db[root][b], leaf), U_GetPath(m.db[root][c], leaf) }
                local three = sc.values[3] ~= nil
                C.SetRowValue(page, m, row.item, v)
                assert(U_GetPath(m.db[root][a], leaf) == v and U_GetPath(m.db[root][b], leaf) == v, key .. ": multi edit missed an element")
                assert(not three or U_GetPath(m.db[root][c], leaf) == old[3], key .. ": an unselected element changed")
                ns.DB:Set(m, root .. "." .. b .. "." .. leaf, v + 1)
                assert(C.IsMixed(page, m, row.item), key .. ": mixed values not detected")
                local fl = sc.bar.units.lastFlash
                assert(fl and #fl == 2, key .. ": the edited elements did not flash")
                sc.mode = "all"
                C.SetRowValue(page, m, row.item, v)
                for _, e in ipairs(sc.values) do
                    local ev = m.db[root][e.value] and U_GetPath(m.db[root][e.value], leaf)
                    assert(ev == nil or ev == v, key .. ": Edit all missed " .. e.value)
                end
                -- positions are per element even with Edit all
                local xrow
                for _, r in ipairs(page.rows) do if r.item.key == root .. ".@.x" then xrow = r end end
                if xrow and m.db[root][b].x ~= nil then
                    local ax, bx = m.db[root][a].x, m.db[root][b].x
                    C.SetRowValue(page, m, xrow.item, 7)
                    -- relative offsets (action bars) move the group by the same amount; others stay per element
                    local want = xrow.item.relative and bx + (7 - ax) or bx
                    assert(m.db[root][a].x == 7 and m.db[root][b].x == want, key .. ": a position was copied to every element")
                    m.db[root][a].x, m.db[root][b].x = ax, bx
                end
                sc.mode, sc.multi = "this", {}
                ns.DB:Set(m, root .. "." .. a .. "." .. leaf, old[1])
                ns.DB:Set(m, root .. "." .. b .. "." .. leaf, old[2])
                if three then ns.DB:Set(m, root .. "." .. c .. "." .. leaf, old[3]) end
            end
        end
    end
end)
-- previews sit at the top of the page (never in the narrow side dock) so they can show real size
try("preview at top", function()
    local C = ns.Config
    local page = C:Show("ActionBars")
    assert(page.pinned and Geo.parent[page.pinned] == page, "action bar page has no preview of its own")
end)
-- click-to-setting: a preview part jumps to its row
try("preview click to setting", function()
    local C = ns.Config
    local page = C:Show("ActionBars")
    local stage = page.pinned and page.pinned.pane
    assert(stage and stage.onHot, "preview has no click handler")
    stage:Redraw()
    local focused
    local orig = page.Focus
    rawset(page, "Focus", function(self, item) focused = item.key; return orig(self, item) end)
    stage.onHot("bars.@.width")
    rawset(page, "Focus", orig)
    assert(focused == "bars.@.width", "clicking the preview did not focus its setting")
    local any = false
    for _, f in ipairs(stage.hots or {}) do if f.key == "bars.@.width" then any = true end end
    assert(any, "no hotspot over the preview buttons")
    -- and it opens the quick-edit sliders for that part (width, height, buttons …)
    local pop, n = C.QuickEdit(page, ns.modules.ActionBars, "bars.@.width", stage.hots[1])
    assert(pop and n and n >= 2, "clicking the preview opened no size controls")
    for _, k in ipairs({ "ActionBars", "UnitFrames", "CastBars" }) do
        local pg = C:Show(k)
        assert(pg.pinned and pg.pinned.size, k .. ": no Size & position button on the preview")
    end
end)
-- "What's new": not on a first install, once per new version, /vortex whatsnew reopens it
try("whats new popup", function()
    local g = {}
    assert(ns.WhatsNewDue(g) == false and g.seenVersion == ns.version, "first install showed What's new")
    assert(ns.WhatsNewDue(g) == false, "same version showed again")
    g.seenVersion = "0.0.1"
    assert(ns.WhatsNewDue(g) == true, "an update did not show What's new")
    local p = ns.ShowWhatsNew()
    assert(p and p:IsShown() and ns.DB.sv.global.seenVersion == ns.version, "popup did not open or mark the version")
    p.ok.onClick(); assert(not p:IsShown(), "Got it did not close")
    ns.TestSlash("whatsnew"); assert(p:IsShown(), "/vortex whatsnew did not reopen"); p:Hide()
end)
-- Cooldown Manager custom bars: "?ID" shows an entry only with a talent, "!ID" only without it
try("tracker talent condition", function()
    local T = ns.modules.Tracker
    local l = T.ParseList("item:5512 ?108416, 6262 !108416, trinket1")
    assert(l[1].kind == "item" and l[1].id == 5512 and l[1].need == 108416, "?ID not parsed")
    assert(l[2].kind == "spell" and l[2].id == 6262 and l[2].without == 108416, "!ID not parsed")
    assert(l[3].kind == "slot" and not l[3].need, "plain entry got a condition")
end)
-- unit menus: Copy armory link builds the official armory address
try("armory link", function()
    local C = ns.modules.Chat
    local us = C.ArmoryURL("Vortex", "TwistingNether", "US")
    assert(us == "https://worldofwarcraft.blizzard.com/en-us/character/us/twisting-nether/vortex", "bad us url " .. tostring(us))
    for input, want in pairs({ ["Area 52"] = "area-52", Area52 = "area-52", ["Mal'Ganis"] = "malganis", MalGanis = "mal-ganis",
            ["Azjol-Nerub"] = "azjolnerub", AzjolNerub = "azjolnerub", ["Twisting Nether"] = "twisting-nether",
            TwistingNether = "twisting-nether", ["Aggra (Português)"] = "aggra-português", Draenor = "draenor" }) do
        local got = C.RealmSlug(input)
        assert(got == want, input .. " -> " .. tostring(got) .. ", want " .. want)
    end
    assert(C.ArmoryURL("Abc", "Twisting Nether", "EU"):find("/en%-gb/character/eu/twisting%-nether/abc$"), "bad eu url")
    assert(C.ArmoryURL("Abc", "", "EU") == nil and C.ArmoryURL(nil, "x") == nil, "empty input made a url")
    local made = {}
    local root = { CreateDivider = function() end, CreateButton = function(_, label) made[#made + 1] = label end }
    C.AddArmory(nil, root, { name = "Abc", server = "Draenor" })
    assert(made[1] == ns.L.CHAT_ARMORY_LINK, "menu entry not added")
end)
-- merchant bulk buy: stack-sized chunks, capped by money
try("merchant bulk buy", function()
    local A = ns.modules.Automation
    local c = A.BulkChunks(45, 20)
    assert(#c == 3 and c[1] == 20 and c[3] == 5, "45 in stacks of 20")
    assert(#A.BulkChunks(0, 20) == 0 and #A.BulkChunks(5, 0) == 5, "edge chunks")
    assert(A.BulkAffordable(100, 50, 1, 1000) == 20, "money cap")
    assert(A.BulkAffordable(100, 50, 5, 1000) == 100, "per-5 price")
    assert(A.BulkAffordable(7, 0, 1, 0) == 7, "free / currency items not capped")
    A:SetupBulkBuy()
end)
-- rare alert: kill vignettes only, once each; the toast has a secure Target macro and a waypoint
try("rare alert", function()
    local A = ns.modules.Automation
    assert(A.IsRareVignette({ name = "Ruthless Rex", atlasName = "VignetteKill" }), "rare not recognised")
    assert(not A.IsRareVignette({ name = "Chest", atlasName = "VignetteLoot" }), "treasure alerted")
    assert(not A.IsRareVignette({ name = "X", atlasName = "VignetteKill", isDead = true }), "dead rare alerted")
    assert(not A.IsRareVignette(nil), "nil info alerted")
    local t = A:ShowRare("guid-1", { name = "Ruthless Rex" })
    assert(t and t.target and t.way and t.way.onClick, "no Target / Waypoint buttons")
    t:Hide()
end)
-- casts on me: nameplate casts claim a slot, shown through the secret-safe spell-target boolean
try("casts on me", function()
    local CB = ns.modules.CastBars
    assert(CB.IsPlateUnit("nameplate12") and not CB.IsPlateUnit("target") and not CB.IsPlateUnit(nil), "plate unit check")
    local list = { { active = true }, { unitClaim = "nameplate2" }, {} }
    assert(CB.FreeOnMeSlot(list, 3) == list[3], "free slot")
    assert(CB.FreeOnMeSlot(list, 2) == nil, "count limit ignored")
    if CB.SpawnOnMe then CB:SpawnOnMe() end
    assert(CB.bars.onme and #CB.bars.onme == 6, "casts-on-me bars not built")
    assert(CB:Bar("onme").enabled == false and CB:Bar("onme").count == 4, "defaults")
end)
-- already known: the game's own tooltip line decides
try("already known tint", function()
    local A = ns.modules.Automation
    local old = rawget(env, "ITEM_SPELL_KNOWN")
    rawset(env, "ITEM_SPELL_KNOWN", "Already known")
    assert(A.TooltipSaysKnown({ lines = { { leftText = "Recipe" }, { leftText = "Already known" } } }), "known line missed")
    assert(not A.TooltipSaysKnown({ lines = { { leftText = "Recipe" } } }), "unknown item tinted")
    assert(not A.TooltipSaysKnown(nil), "nil data tinted")
    rawset(env, "ITEM_SPELL_KNOWN", old)
    A:SetupAlreadyKnown(); A.PaintKnown()
end)
-- quest item hotkey: key text normalised; binding only set out of combat through the item bar refresh
try("quest item hotkey", function()
    local AB = ns.modules.ActionBars
    assert(AB.NormalizeKey("shift-e") == "SHIFT-E" and AB.NormalizeKey("Ctrl + Q") == "CTRL-Q", "normalise")
    assert(AB.NormalizeKey("") == nil and AB.NormalizeKey("SHIFT-") == nil, "empty / broken key bound")
    AB.db.items.hotkey = "SHIFT-E"; AB.BindItemHotkey()
    assert(AB.itemHotkey == "SHIFT-E", "hotkey not taken")
    AB.db.items.hotkey = ""; AB.BindItemHotkey()
end)
-- movement row: a custom bar filled with the class's movement spells
try("tracker movement row", function()
    local T = ns.modules.Tracker
    local before = T.db.viewers.custom1.list
    local list = T:FillMobility("custom1", "MAGE")
    assert(list == "1953, 212653" and T.db.viewers.custom1.list == list, "mage list not written")
    for class, ids in pairs(T.MOBILITY) do assert(#ids > 0, class .. " has no movement spells") end
    assert(T:FillMobility("custom1", "NOPE") == nil, "unknown class filled")
    ns.DB:Set(T, "viewers.custom1.list", before)
end)
-- smart macros: bodies fit the 255-character limit; the kick macro only with an interrupt
try("smart macros", function()
    local A = ns.modules.Automation
    local list = A.SmartMacros("Counterspell")
    assert(#list == 3, "three macros with an interrupt")
    for _, mac in ipairs(list) do
        assert(#mac.body <= 255 and #mac.name <= 16, mac.name .. " too long")
    end
    assert(list[3].body:find("@focus,exists,harm,nodead", 1, true), "kick macro has no focus condition")
    assert(#A.SmartMacros(nil) == 2, "kick macro without an interrupt")
    assert(A.MountMacro({}):find("SummonByID(0)", 1, true), "random favourite without rules")
    local body = A.MountMacro({ flyer = " Swift Wind ", ground = "Horse;[x]", swimmer = "" })
    assert(body:find("/cast [flyable] Swift Wind; Horsex", 1, true) and #body <= 255, "mount rules: " .. body)
    assert(A.MountMacro({ swimmer = "Seahorse", flyer = "Drake" }):find("/cast [swimming] Seahorse; Drake", 1, true), "swim + fly")
    assert(A.MountMacro({ flyer = "Drake" }):find("/cast Drake", 1, true), "flyer only")
end)
-- aura glows: rules parsed; the update runs without reading aura contents
try("tracker aura glows", function()
    local T = ns.modules.Tracker
    local r = T.ParseAuraGlows("11366=48108, 11366 = 48107; 133=1")
    assert(#r[11366] == 2 and r[133][1] == 1, "aura glow rules not parsed")
    assert(next(T.ParseAuraGlows("junk")) == nil, "junk made a rule")
    T.db.auraGlows = "11366=48108"; T:UpdateAuraGlows(); T.db.auraGlows = ""
end)
-- upgrade planner: the game's own "Upgrade Level: %s %d/%d" line is parsed
try("upgrade planner", function()
    local IL = ns.modules.ItemLevel
    local pat = IL.UpgradePattern("Upgrade Level: %s %d/%d")
    local u = IL.ReadUpgrade({ lines = { { leftText = "Head" }, { leftText = "Upgrade Level: Hero 3/6" } } }, pat)
    assert(u and u.track == "Hero" and u.level == 3 and u.max == 6, "upgrade line not read")
    assert(IL.ReadUpgrade({ lines = { { leftText = "x" } } }, pat) == nil, "no line read as an upgrade")
    local w = IL:ShowUpgrades(); assert(w and w:IsShown(), "planner did not open"); w:Hide()
end)
-- quick ring: list parsing, circle layout, secure buttons set out of combat
try("quick ring", function()
    local AB = ns.modules.ActionBars
    local l = AB.ParseRing("133, item:5512, macro:VUI Heal, Fireball")
    assert(#l == 4 and l[1].type == "spell" and l[1].value == 133 and l[2].value == "item:5512"
        and l[3].type == "macro" and l[3].value == "VUI Heal" and l[4].value == "Fireball", "ring list not parsed")
    local p = AB.RingPoints(4, 90)
    assert(p[1][1] == 0 and p[1][2] == 90 and p[2][1] == 90 and p[3][2] == -90, "ring points")
    AB.db.ring.enabled, AB.db.ring.list, AB.db.ring.key = true, "133, item:5512", "shift-q"
    AB:RefreshRing()
    assert(AB.ringCount == 2 and AB.ringKey == "SHIFT-Q", "ring not built")
    AB.db.ring.enabled, AB.db.ring.list, AB.db.ring.key = false, "", ""
    AB:RefreshRing()
end)
-- BiS list: pasted IDs or a VUI-BIS: string; a matching item gets one tooltip line
try("tooltip bis list", function()
    local T = ns.modules.Tooltip
    local set = T.ParseBiS("VUI-BIS: 212345, 212346 212347")
    assert(set[212345] and set[212346] and set[212347] and not set[1], "BiS list not parsed")
    local lines = {}
    local tt = { AddLine = function(_, text) lines[#lines + 1] = text end }
    T.db.bisList = "212345"
    T:AddBiS(tt, { id = 212345 }); T:AddBiS(tt, { id = 999 })
    T.db.bisList = ""
    assert(#lines == 1 and lines[1] == ns.L.TOOLTIP_BIS_LINE, "BiS line count " .. #lines)
end)
-- auction undercut: the smallest step under the lowest foreign offer
try("auction undercut", function()
    local A = ns.modules.Automation
    assert(A.UndercutPrice(1000, "commodity") == 999, "commodity 1 copper under")
    assert(A.UndercutPrice(123456, "item") == 123300, "item rounds to the silver below")
    assert(A.UndercutPrice(1, "commodity") == nil and A.UndercutPrice(150, "item") == nil and A.UndercutPrice(nil) == nil,
        "nothing to undercut")
    A:SetupUndercut()
end)
-- auction cancel helper: undercut auctions found, unchecked items queued once, one step per click
try("auction cancel helper", function()
    local A = ns.modules.Automation
    local owned = { { auctionID = 1, itemID = 10, price = 500, active = true },
        { auctionID = 2, itemID = 10, price = 400, active = true }, { auctionID = 3, itemID = 11, price = 900, active = true },
        { auctionID = 4, itemID = 12, price = 100, active = true }, { auctionID = 5, itemID = 12, price = 100, active = true },
        { auctionID = 6, itemID = 10, price = 999, active = false } }
    local cancel, check = A.CancelPlan(owned, { [10] = 450, [11] = false })
    assert(#cancel == 1 and cancel[1] == 1, "only the auction above the foreign price")
    assert(#check == 1 and check[1].itemID == 12, "unchecked item queued once")
    assert(A.LowestForeign(function(i) return ({ { containsOwnerItem = true, unitPrice = 5 }, { unitPrice = 7 } })[i] end, 2,
        "unitPrice") == 7, "skips own results")
    local cancelled
    _G.C_AuctionHouse = _G.C_AuctionHouse or {}
    local old = C_AuctionHouse.CancelAuction
    C_AuctionHouse.CancelAuction = function(id) cancelled = id end
    A.CancelStep()
    C_AuctionHouse.CancelAuction = old
    assert(cancelled == nil, "nothing happens before the AH is opened")
    A:Refresh()
end)
-- transmog set list: progress, sorting (closest to complete first, complete last) and the search filter
try("transmog set list", function()
    local S = ns.modules.Skins
    local h, t = S.SetProgress({ { collected = true }, { collected = false }, { collected = true } })
    assert(h == 2 and t == 3, "set progress")
    local rows = { { name = "Done", have = 4, total = 4 }, { name = "Half", have = 2, total = 4 },
        { name = "Almost", have = 3, total = 4 }, { name = "None", have = 0, total = 4 } }
    local s = S.SortSets(rows)
    assert(s[1].name == "Almost" and s[2].name == "Half" and s[4].name == "Done", "set order")
    assert(#S.SortSets(rows, "al") == 2, "search filter")
    local w = S:ShowSets(); assert(w and w:IsShown(), "set list did not open"); w:Hide()
end)
-- encounter ability rules: hide / emph / sound by plain spell ID; secret IDs keep the defaults
try("encounter ability rules", function()
    local E = ns.modules.Encounters
    local r = E.ParseAbilityRules("123=hide, 456 = Emph, 789=sound, 1=bogus")
    assert(r[123] == "hide" and r[456] == "emph" and r[789] == "sound" and r[1] == nil, "rules not parsed")
    E.db.timeline.rules = "123=hide"
    assert(E.RuleFor({ spellID = 123 }) == "hide" and E.RuleFor({ spellID = 5 }) == nil, "rule lookup")
    assert(E.RuleFor({}) == nil, "event without id")
    E.db.timeline.rules = ""
    local w, n = E:ShowSeenAbilities(); assert(w and n >= 2, "seen abilities not listed"); w:Hide()
end)
-- Game Menu skin (plan window 1): glyph map from the game's strings, rows dressed with hover in the accent
try("game menu skin", function()
    local S = ns.modules.Skins
    _G.LOG_OUT, _G.MACROS = _G.LOG_OUT or "Log Out", _G.MACROS or "Macros"
    S.menuIcons = nil
    assert(S.MenuIcon(_G.LOG_OUT) == "user" and S.MenuIcon(_G.MACROS) == "terminal", "menu glyphs")
    assert(S.MenuIcon(ns.L.LAUNCHER_TITLE) == "cat-vortex" and S.MenuIcon("Something else") == nil and S.MenuIcon("") == nil,
        "vortex row and unknown rows")
    local b = CreateFrame("Button", nil, UIParent)
    b.GetText = function() return _G.LOG_OUT end
    S.SkinMenuButton(b); S.SkinMenuButton(b)
    S.PaintMenuRow(b)
    local menu = CreateFrame("Frame", nil, UIParent)
    menu.buttonPool = { EnumerateActive = function() local done; return function() if not done then done = true; return b end end end }
    S:SkinGameMenu(menu)
    ns.Events:Fire("VUI_THEME_CHANGED") -- live accent repaint reaches the rows
    -- the switch reverts live and comes back
    S.db.gameMenu = false; S:Refresh(); S.db.gameMenu = true; S:Refresh(); S:SkinGameMenu(menu)
end)
try("Vortex UI and Reload UI on the game menu", function()
    local menu, L, S = env.GameMenuFrame, ns.L, ns.modules.Skins
    menu:InitButtons()
    local rows = menu.rows
    assert(#rows == 4 and rows[3]:GetText() == L.LAUNCHER_TITLE and rows[3].gap and rows[4]:GetText() == L.RELOAD_UI, "two rows of ours at the end")
    assert(S._MenuRow(rows[4]) and S._MenuRow(rows[4]).icon, "they are dressed like the game's rows")
    local keep, times = rawget(env, "ReloadUI"), 0
    rawset(env, "ReloadUI", function(...) times = times + 1; assert(select("#", ...) == 0, "ReloadUI takes nothing") end)
    rows[4]:GetScript("OnClick")(rows[4], "LeftButton", false)
    rawset(env, "ReloadUI", keep)
    assert(times == 1, "one click reloads")
    ns.Launcher:SetMenuShown(false); menu:InitButtons()
    assert(#menu.rows == 2 and not ns.Launcher:MenuShown(), "off: the menu is the game's alone")
    ns.Launcher:SetMenuShown(true); menu:InitButtons()
    assert(#menu.rows == 4, "and on again")
end)
-- micro menu skin (plan window 2): every known micro button gets one tile with a Vortex glyph, states follow hover
try("micro menu skin", function()
    local S = ns.modules.Skins
    for _, e in ipairs(S.MICRO) do assert(ns.Icons:Has(e[2]), "glyph " .. e[2]) end
    local b = CreateFrame("Button", "CharacterMicroButton", UIParent)
    _G.CharacterMicroButton = b
    local t = S.SkinMicroButton(b, "user")
    assert(t and S.SkinMicroButton(b, "user") == t, "one tile per button")
    assert(S.MicroState(b, true) == "hover" and S.MicroState(b, false) ~= "hover", "hover state")
    S.db.microMenu = false; S:SkinMicroMenu(); S.db.microMenu = true; S:SkinMicroMenu()
    S.PaintMicro(b)
    _G.CharacterMicroButton = nil
end)
-- t156: Blizzard's OnLeave / SetNormal put the micro art back; the skin fades it again, and off restores it
try("micro menu art stays faded after Blizzard updates", function()
    local S = ns.modules.Skins
    local b = CreateFrame("Button", "HelpMicroButton", UIParent)
    local hadBtn = rawget(env, "HelpMicroButton")
    rawset(env, "HelpMicroButton", b)
    local tex = b:CreateTexture()
    local a = 1
    tex.SetAlpha = function(_, v) a = v end; tex.GetAlpha = function() return a end
    b.GetNormalTexture = function() return tex end
    b.SetNormal = function() tex:SetAlpha(1) end
    local hadEnabled = rawget(S, "IsEnabled")
    S.IsEnabled = function() return true end
    S.db.microMenu = true; S:SkinMicroMenu()
    assert(a == 0, "faded on skin")
    b:SetNormal()
    assert(a == 0, "faded again after SetNormal, got " .. tostring(a))
    tex:SetAlpha(1); local fn = b:GetScript("OnLeave"); if fn then fn(b) end
    assert(a == 0, "faded again after OnLeave")
    S.db.microMenu = false; S:SkinMicroMenu()
    assert(a == 1, "art back with the skin off")
    S.db.microMenu = true; S:SkinMicroMenu()
    assert(a == 0, "faded again on")
    S.IsEnabled = hadEnabled
    rawset(env, "HelpMicroButton", hadBtn)
end)
-- t156: merchant modified clicks link / preview instead of buying; quality colour from the link
try("merchant modified clicks and quality names", function()
    local S = ns.modules.Skins
    local keys, saved = { "HandleModifiedItemClick", "IsModifiedClick", "GetMerchantItemLink", "ITEM_QUALITY_COLORS", "C_Item" }, {}
    for i, k in ipairs(keys) do saved[i] = rawget(env, k) end
    local handled
    local ok, err = pcall(function()
    rawset(env, "GetMerchantItemLink", function(i) return "|Hitem:" .. i .. "|h" end)
    rawset(env, "HandleModifiedItemClick", function(link) handled = link; return true end)
    rawset(env, "IsModifiedClick", function() return false end)
    assert(S.MerchantModifiedClick("buy", 3) == false and handled == nil, "plain click buys")
    rawset(env, "IsModifiedClick", function(k) return k == "CHATLINK" end)
    assert(S.MerchantModifiedClick("buy", 3) == true and handled == "|Hitem:3|h", "shift links")
    rawset(env, "ITEM_QUALITY_COLORS", { [4] = { r = 0.6, g = 0.2, b = 0.9 } })
    rawset(env, "C_Item", { GetItemQualityByID = function() return 4 end })
    assert(S.MerchantQualityColor("x").r == 0.6 and S.MerchantQualityColor(nil) == nil, "quality colour")
    end)
    for i, k in ipairs(keys) do rawset(env, k, saved[i]) end
    assert(ok, err)
end)
-- t156: a modified click on a mail attachment links it and never takes it
try("mail attachment modified click", function()
    local S = ns.modules.Skins
    local keys, saved = { "HandleModifiedItemClick", "IsModifiedClick", "GetInboxItemLink" }, {}
    for i, k in ipairs(keys) do saved[i] = rawget(env, k) end
    local handled
    local ok, err = pcall(function()
        rawset(env, "GetInboxItemLink", function(i, s) return i .. ":" .. s end)
        rawset(env, "HandleModifiedItemClick", function(link) handled = link; return true end)
        rawset(env, "IsModifiedClick", function() return false end)
        assert(S.MailModifiedClick(2, 1) == false, "plain click takes")
        rawset(env, "IsModifiedClick", function() return true end)
        assert(S.MailModifiedClick(2, 1) == true and handled == "2:1", "modified click links")
    end)
    for i, k in ipairs(keys) do rawset(env, k, saved[i]) end
    assert(ok, err)
end)
-- t156: calendar week start follows CALENDAR_FIRST_WEEKDAY; weekday names cut by characters, not bytes
try("calendar week start and weekday names", function()
    local S = ns.modules.Skins
    assert(S.CalendarCell(1, 1) == 1 and S.CalendarCell(4, 1) == 4, "Sunday start (old behaviour)")
    -- month starting Sunday, Monday-first week: day 1 sits in the last column
    assert(S.CalendarCell(1, 1, 2) == 7 and S.CalendarCell(2, 1, 2) == 1 and S.CalendarCell(4, 10, 2) == 12, "Monday start")
    assert(S.CalendarColumnDay(1, 2) == 2 and S.CalendarColumnDay(7, 2) == 1 and S.CalendarColumnDay(1, 1) == 1, "header days")
    assert(S.Utf8Head("\208\159\208\190\208\189\208\181", 3) == "\208\159\208\190\208\189", "UTF-8 safe")
    assert(S.Utf8Head("Monday", 3) == "Mon", "ASCII")
    local had = rawget(env, "CALENDAR_FIRST_WEEKDAY")
    rawset(env, "CALENDAR_FIRST_WEEKDAY", 2); local w = S.CalendarWeekStart()
    rawset(env, "CALENDAR_FIRST_WEEKDAY", had)
    assert(w == 2 and (had ~= nil or S.CalendarWeekStart() == 1), "week start from Blizzard")
end)
-- t156: game menu rows: disabled rows muted without hover; hover hooks come back after Blizzard's SetScript
try("game menu disabled rows and re-hooked hover", function()
    local S = ns.modules.Skins
    local b = CreateFrame("Button", nil, UIParent)
    local enabled = true
    b.IsEnabled = function() return enabled end
    S.SkinMenuButton(b)
    local first = b:GetScript("OnEnter")
    assert(first, "hover hooked")
    b:SetScript("OnEnter", function() end) -- what AddButton does for a disabled button with a reason
    S.SkinMenuButton(b)
    b:GetScript("OnEnter")(b)
    assert(S._MenuRow(b).hover == true, "hover tracked again after Blizzard's SetScript")
    b:GetScript("OnLeave")(b)
    assert(S._MenuRow(b).hover == false, "leave tracked")
    enabled = false
    S.PaintMenuRow(b)
    S.UnskinMenuButton(b)
end)
-- the large tabs on a window's side (the quest log's are Frames without OnClick, t156): the line follows the game's own mark
try("side tabs follow the game's selection", function()
    local S = ns.modules.Skins
    local tab = CreateFrame("Frame", nil, UIParent)
    tab.HookScript = function(_, name) if name == "OnClick" then error("Frame doesn't have a OnClick script") end end
    tab.Background, tab.SelectedTexture, tab.Icon = tab:CreateTexture(), tab:CreateTexture(), tab:CreateTexture()
    tab.SelectedTexture:Hide()
    local undo, before = {}, #frames
    S.CONTROLS.sidetab(undo, tab)
    local plate = frames[before + 1]
    assert(plate and plate.line and not plate.line:IsShown(), "a closed tab has the line of the open one")
    tab.SelectedTexture:Show(); assert(plate.line:IsShown(), "the open tab has no line")
    tab.SelectedTexture:SetShown(false); assert(not plate.line:IsShown(), "the line stayed on a closed tab")
    for i = #undo, 1, -1 do undo[i]() end
    assert(not plate:IsShown() and tab.SelectedTexture:GetAlpha() == 1, "the tab did not come back")
end)
-- the chips over the game's combined bag: dimming rule and the row on / off
try("bag chips", function()
    local B = ns.modules.Bags
    assert(B.ChipDims("all", "junk") == false and B.ChipDims("junk", "junk") == false and B.ChipDims("junk", "other") == true,
        "chip dims")
    env.ContainerFrameCombinedBags = CreateFrame("Frame", nil, UIParent)
    B:RefreshChips(); B.activeChip = "equipment"; B.PaintChips(); B.db.skin = false; B:RefreshChips()
    assert(B.activeChip == "all", "chip resets when the skin goes off")
    B.db.skin = true; B:RefreshChips()
    env.ContainerFrameCombinedBags = nil
end)
if ns.modules.Bags then
    dofile(ROOT .. "/tools/smoke/bag_tests.lua")({ env = env, ns = ns, try = try, CreateFrame = CreateFrame, frames = frames, fire = fire })
end
for _, file in ipairs({ "settings_tests", "group_tests" }) do
    dofile(ROOT .. "/tools/smoke/" .. file .. ".lua")({ env = env, ns = ns, try = try, fire = fire })
end
try("borders are measured again on a new scale", function()
    local Skin, PU = ns.Skin, env.PixelUtil
    local keep = PU.GetPixelToUIUnitFactor
    local square, shut = env.CreateFrame("Frame", nil, env.UIParent), env.CreateFrame("Frame", nil, env.UIParent)
    Skin:Border(square, "border.subtle", 2)
    Skin:Border(shut, "border.subtle", 2)
    local before, open = Skin:BorderPieces(shut)[1]:GetHeight(), false
    -- an aura button the game fills itself, while auras are secret
    rawset(shut, "CanBeAccessedInContext", function() return open end)
    rawset(shut, "GetEffectiveScale", function() assert(open, "a closed button was touched"); return 1 end)
    PU.GetPixelToUIUnitFactor = function() return 0.25 end
    local ok, err = pcall(function()
        ns.Events:Fire("VUI_THEME_CHANGED")
        assert(Skin:BorderPieces(square)[1]:GetHeight() == 0.5, "a square border keeps its old thickness")
        assert(Skin:BorderPieces(shut)[1]:GetHeight() == before, "a closed button was changed")
        open = true
        ns.Events:Fire("VUI_COMBAT_END")
        assert(Skin:BorderPieces(shut)[1]:GetHeight() == 0.5, "the closed button is never made up for")
    end)
    PU.GetPixelToUIUnitFactor = keep
    rawset(shut, "GetEffectiveScale", nil)
    ns.Events:Fire("VUI_THEME_CHANGED")
    assert(ok, err)
end)
do -- auras by spell, against the game's own aura container (needs the reference checkouts)
    local ref = os.getenv("VUI_REF")
    if ref and ref ~= "" then
        local T = { env = env, ns = ns, try = try, fire = fire, ROOT = ROOT, Geo = Geo, scripts = scripts,
            ADDONS = ref .. (RETAIL and "/wow-ui-source" or "/wow-ui-source-forever") .. "/Interface/AddOns" }
        for _, file in ipairs({ "aura_world", "spot_tests", "row_tests", "aura_tests" }) do dofile(ROOT .. "/tools/smoke/" .. file .. ".lua")(T) end
    elseif not ONLY then
        print("  auras by spell: not tested, VUI_REF is not set")
    end
end
-- chat skin (plan window 3): pill states, channel colour, pills on/off live
try("chat pill tabs", function()
    local C = ns.modules.Chat
    assert(C.PillState(true, true) == "selected" and C.PillState(false, true) == "alert" and C.PillState(false, false) == "idle",
        "pill states")
    env.ChatTypeInfo = { SAY = { r = 1, g = 1, b = 1 }, CHANNEL2 = { r = 0.2, g = 0.4, b = 0.6 } }
    local r, g = C.ChannelColor("CHANNEL", 2)
    assert(r == 0.2 and g == 0.4 and C.ChannelColor("SAY") == 1 and C.ChannelColor(nil) == nil, "channel colours")
    local tab = CreateFrame("Button", nil, UIParent)
    tab.Left = tab:CreateTexture()
    local cf = CreateFrame("Frame", nil, UIParent)
    C:StylePill(tab, cf); C:StylePill(tab, cf)
    local box = CreateFrame("EditBox", nil, UIParent)
    C:StyleEditBar(box)
    C.db.pillTabs = false; C:StylePill(tab, cf); C:StyleEditBar(box)
    C.db.pillTabs = true; C:StylePill(tab, cf); C:RefreshPills()
    env.ChatTypeInfo = nil
end)
-- the map and the quest log: the map's frame lies over the whole window, so its page must go on the map itself (6 Dec: it covered
-- the map); live off, on, and in the game's own metal
try("map and quest log skin", function()
    local S, Q = ns.modules.Skins, ns.modules.Quests
    local map = CreateFrame("Frame", "WorldMapFrame", UIParent)
    map.BorderFrame = CreateFrame("Frame", nil, map)
    map.ScrollContainer = CreateFrame("Frame", nil, map)
    local qm = CreateFrame("Frame", "QuestMapFrame", map)
    env.WorldMapFrame, env.QuestMapFrame = map, qm
    local border = map.BorderFrame
    border.NineSlice = CreateFrame("Frame", nil, border)
    border.NineSlice.TopEdge = border.NineSlice:CreateTexture()
    local before = #frames
    S:SkinWorldMap()
    assert(S.IsWindowOn(border) and S.IsDressed(map) and not S.FrameTinted(border), "the map's window is not in Vortex's look")
    assert(S.LEAVE[map.ScrollContainer], "the map itself would be walked, pins and all")
    local onMap
    for i = before + 1, #frames do if frames[i].isVortex and Geo.parent[frames[i]] == map then onMap = frames[i] end end
    assert(onMap and onMap:IsShown(), "no page on the map's own frame")
    S.db.worldMap = false; S:SkinWorldMap()
    assert(not S.IsWindowOn(border) and not S.IsDressed(map) and not onMap:IsShown(), "map back to Blizzard live")
    S.db.worldMap, S.db.titleStyle = true, "blizzard"; S:SkinWorldMap()
    assert(S.FrameTinted(border) and not S.IsWindowOn(border), "window style Blizzard: the metal frame in Vortex's colour")
    S.db.titleStyle = "vortex"; S:SkinWorldMap()
    assert(S.IsWindowOn(border) and not S.FrameTinted(border), "back in Vortex's look live")
    local module = { Header = CreateFrame("Frame", nil, UIParent) }
    module.Header.Text = module.Header:CreateFontString()
    Q.HeaderTick(module, true); Q.HeaderTick(module, true); Q.HeaderTick(module, false)
    env.WorldMapFrame, env.QuestMapFrame = nil, nil
end)
-- character skin (plan window 6): quality border colours, slot tiles, live off/on with the window and its tabs
try("character skin", function()
    local S = ns.modules.Skins
    assert(S.SlotQualityColor(nil) == nil and S.SlotQualityColor(1) == nil, "empty / common slots use the theme border")
    env.ITEM_QUALITY_COLORS = env.ITEM_QUALITY_COLORS or {}
    env.ITEM_QUALITY_COLORS[4] = env.ITEM_QUALITY_COLORS[4] or { r = 0.64, g = 0.21, b = 0.93 }
    assert(S.SlotQualityColor(4).r == env.ITEM_QUALITY_COLORS[4].r, "epic border")
    local b = CreateFrame("Button", "CharacterHeadSlot", UIParent)
    env.CharacterHeadSlot = b
    b.icon = b:CreateTexture()
    S.StyleSlot(b); S.StyleSlot(b)
    local cf = CreateFrame("Frame", "CharacterFrame", UIParent)
    env.CharacterFrame = cf
    cf.Tabs = { CreateFrame("Button", nil, cf) }
    S.SkinWindow(cf, false)
    S.db.character = false; S:Refresh()
    assert(not S.IsWindowOn(cf), "character window back live")
    S.db.character = true; S:Refresh()
    assert(S.IsWindowOn(cf), "character window again live")
    env.CharacterHeadSlot, env.CharacterFrame = nil, nil
end)
-- the dressing of the game's own windows, on stand-ins that keep what is set on them
if ns.modules.Skins then
    dofile(ROOT .. "/tools/smoke/dress_tests.lua")({ env = env, ns = ns, try = try, Geo = Geo, CreateFrame = CreateFrame, newRegion = newRegion,
        frames = frames, regions = regions, scripts = scripts, frameMethods = frameMethods, regionMethods = regionMethods })
end
-- popups and ready check (plan window 26): primary first button, secondary others, field, live off/on
try("popup skin", function()
    local S = ns.modules.Skins
    assert(S.PopupVariant(1) == "primary" and S.PopupVariant(2) == "secondary", "button variants")
    local p = CreateFrame("Frame", "StaticPopup1", UIParent)
    env.StaticPopup1 = p
    p.ButtonContainer = { Button1 = CreateFrame("Button", nil, p), Button2 = CreateFrame("Button", nil, p) }
    p.EditBox = CreateFrame("EditBox", nil, p)
    S:SkinPopups(); S:SkinPopups()
    S.PaintPopupButton(p.ButtonContainer.Button1); S.PaintPopupButton(p.ButtonContainer.Button2)
    S.db.popups = false; S:Refresh(); S.db.popups = true; S:Refresh()
    ns.Events:Fire("VUI_THEME_CHANGED")
    env.StaticPopup1 = nil
end)
-- reputation and currency lists (plan window 6): search match, rows styled, live off/on
try("character lists skin", function()
    local S = ns.modules.Skins
    assert(S.ListMatches("Valorstones", "valor") and S.ListMatches("X", "") and not S.ListMatches("Gold", "valor"), "search")
    local row = CreateFrame("Frame", nil, UIParent)
    row.Content = { Name = row:CreateFontString(), ReputationBar = CreateFrame("StatusBar", nil, row) }
    S.StyleListRow(row, "rep", true); S.StyleListRow(row, "currency", true); S.StyleListRow(row, "rep", false)
    local tok = CreateFrame("Frame", "TokenFrame", UIParent)
    tok.ScrollBox = { ForEachFrame = function(_, fn) fn(row) end }
    env.TokenFrame = tok
    S:SkinCharacterLists(); S.db.character = false; S:SkinCharacterLists(); S.db.character = true; S:SkinCharacterLists()
    env.TokenFrame = nil
end)
-- skin kit + group finder (plan window 7): rows, selection, cards, ScrollBox dressing, live off/on
try("group finder skin", function()
    local S = ns.modules.Skins
    local row = CreateFrame("Button", nil, UIParent)
    row.Selected = row:CreateTexture()
    assert(S.RowSelected(row) == true and S.RowSelected(nil) == false, "row selection")
    S.KitRow(row, true); S.KitRow(row, true, { bar = true, barColor = { r = 1, g = 0, b = 0 } }); S.KitRow(row, false)
    local panel = CreateFrame("Frame", nil, UIParent)
    S.KitCard(panel, true, "raised", true); S.KitCard(panel, false)
    local box = { ForEachFrame = function(_, fn) fn(row) end, Update = function() end }
    local seen = 0
    S.KitScrollBox(box, function() return true end, function(_, on) if on then seen = seen + 1 end end)
    assert(seen == 1, "scrollbox rows dressed")
    env.LFGListFrame = { SearchPanel = { ScrollBox = box } }
    env.LFGDungeonReadyDialog = CreateFrame("Frame", nil, UIParent)
    S:SkinGroupFinder(); S.db.groupFinder = false; S:Refresh(); S.db.groupFinder = true; S:Refresh()
    -- details: ring timer, rating cards
    S:ReadyRing(true, true); S:ReadyRing(false); S:RatingCards(true)
    ns.Events:Fire("VUI_THEME_CHANGED")
    env.LFGListFrame, env.LFGDungeonReadyDialog = nil, nil
end)
-- talents & spellbook (plan window 8): ring colour from plain ranks, rings and vignette live off/on
try("talents skin", function()
    local S = ns.modules.Skins
    assert(S.NodeRingToken({ activeRank = 1 }) == "accent.primary" and S.NodeRingToken({ activeRank = 0 }) == "border.subtle"
        and S.NodeRingToken(nil) == "border.subtle", "ring tokens")
    local node = CreateFrame("Button", nil, UIParent)
    node.GetNodeInfo = function() return { activeRank = 2 } end
    local psf = CreateFrame("Frame", "PlayerSpellsFrame", UIParent)
    psf.TalentsFrame = CreateFrame("Frame", nil, psf)
    psf.TalentsFrame.EnumerateAllTalentButtons = function() local d; return function() if not d then d = true; return node end end end
    env.PlayerSpellsFrame = psf
    psf.TalentsFrame.LoadSystem = CreateFrame("Frame", nil, psf.TalentsFrame)
    S:SkinTalents(); S.db.spellbook = false; S:SkinTalents(); S.db.spellbook = true; S:SkinTalents()
    env.PlayerSpellsFrame = nil
end)
-- loot and rolls (plan window 9): quality bars, rows and roll cards live off/on
try("loot skin", function()
    local S = ns.modules.Skins
    assert(S.QualityBar(1) == nil and S.QualityBar(nil) == nil, "no bar below uncommon")
    env.ITEM_QUALITY_COLORS = env.ITEM_QUALITY_COLORS or {}
    env.ITEM_QUALITY_COLORS[3] = env.ITEM_QUALITY_COLORS[3] or { r = 0, g = 0.44, b = 0.87 }
    assert(S.QualityBar(3).b == env.ITEM_QUALITY_COLORS[3].b, "rare bar")
    local row = CreateFrame("Button", nil, UIParent)
    local lf = CreateFrame("Frame", "LootFrame", UIParent)
    lf.ScrollBox = { ForEachFrame = function(_, fn) fn(row) end }
    env.LootFrame = lf
    env.GroupLootFrame1 = CreateFrame("Frame", nil, UIParent)
    S:SkinLoot(); S.db.loot = false; S:Refresh(); S.db.loot = true; S:Refresh()
    env.LootFrame, env.GroupLootFrame1 = nil, nil
end)
try("auction house skin", function()
    local S = ns.modules.Skins
    local row = CreateFrame("Button", nil, UIParent)
    local box = { ForEachFrame = function(_, fn) fn(row) end }
    local ah = CreateFrame("Frame", "AuctionHouseFrame", UIParent)
    ah.CategoriesList = { ScrollBox = box }
    ah.SearchBar = CreateFrame("Frame", nil, ah)
    ah.BuyDialog = CreateFrame("Frame", nil, ah)
    ah.BuyDialog.BuyNowButton = CreateFrame("Button", nil, ah.BuyDialog)
    assert(S.FramePath(ah, { "CategoriesList", "ScrollBox" }) == box and S.FramePath({}, { "Nope", "X" }) == nil, "paths")
    -- the dev self-test sees the missing path, and forgets it once found
    S.missingFrames = {}
    local root = { GetName = function() return "Root" end, A = {} }
    S.FramePath(root, { "A", "B" })
    assert(S.MissingSkinFrames()[1] == "Root.A.B", "missing path recorded")
    root.A.B = {}
    S.FramePath(root, { "A", "B" })
    assert(#S.MissingSkinFrames() == 0, "found path cleared")
    env.AuctionHouseFrame = ah
    ah.BrowseResultsFrame = { ItemList = { HeaderContainer = CreateFrame("Frame", nil, ah) } }
    S:AuctionHeaders(ah, true); S:AuctionHeaders(ah, false)
    S:SkinAuction(); S.db.auction = false; S:Refresh(); S.db.auction = true; S:Refresh()
    env.AuctionHouseFrame = nil
end)
try("professions skin", function()
    local S = ns.modules.Skins
    local row = CreateFrame("Button", nil, UIParent)
    row.Label = row:CreateFontString()
    row.GetElementData = function() return { GetData = function() return { categoryInfo = {} } end } end
    local pf = CreateFrame("Frame", "ProfessionsFrame", UIParent)
    pf.CraftingPage = { RecipeList = { ScrollBox = { ForEachFrame = function(_, fn) fn(row) end } },
        SchematicForm = CreateFrame("Frame", nil, pf), CreateButton = CreateFrame("Button", nil, pf) }
    env.ProfessionsFrame = pf
    local node = CreateFrame("Button", nil, pf)
    pf.SpecPage = { TreeView = { EnumerateAllTalentButtons = function() local d; return function() if not d then d = true; return node end end end } }
    S:SkinProfessions(); S.db.professions = false; S:Refresh(); S.db.professions = true; S:Refresh()
    env.ProfessionsFrame = nil
end)
try("friends skin", function()
    local S = ns.modules.Skins
    local row = CreateFrame("Button", nil, UIParent)
    env.FriendsListFrame = { ScrollBox = { ForEachFrame = function(_, fn) fn(row) end } }
    S:SkinFriends(); S.db.friends = false; S:Refresh(); S.db.friends = true; S:Refresh()
    env.FriendsListFrame = nil
end)
try("guild skin", function()
    local S = ns.modules.Skins
    local row = CreateFrame("Button", nil, UIParent)
    local cf = CreateFrame("Frame", "CommunitiesFrame", UIParent)
    cf.CommunitiesList = { ScrollBox = { ForEachFrame = function(_, fn) fn(row) end } }
    cf.Chat = CreateFrame("Frame", nil, cf)
    row.Icon = row:CreateTexture()
    S.AvatarRing(row, true); S.AvatarRing(row, false); S.AvatarRing({}, true)
    env.CommunitiesFrame = cf
    S:SkinGuild(); S.db.communities = false; S:Refresh(); S.db.communities = true; S:Refresh()
    env.CommunitiesFrame = nil
end)
try("journal phase 3 skin", function()
    local S = ns.modules.Skins
    local f = CreateFrame("Frame", "EncounterJournal", UIParent)
    env.EncounterJournal = f
    S:SkinJournal(); S.db.journal = false; S:Refresh(); S.db.journal = true; S:Refresh()
    env.EncounterJournal = nil
end)
try("achievements phase 3 skin", function()
    local S = ns.modules.Skins
    local f = CreateFrame("Frame", "AchievementFrame", UIParent)
    env.AchievementFrame = f
    S:SkinAchievements(); S.db.achievements = false; S:Refresh(); S.db.achievements = true; S:Refresh()
    env.AchievementFrame = nil
end)
try("collections phase 3 skin", function()
    local S = ns.modules.Skins
    local f = CreateFrame("Frame", "CollectionsJournal", UIParent)
    env.CollectionsJournal = f
    local a, b = S.MountChipFilters("missing")
    assert(a == false and b == true and select(2, S.MountChipFilters("collected")) == false, "mount chip filters")
    local row = CreateFrame("Button", nil, f)
    row.Favorite = row:CreateTexture()
    S.FavouriteStar(row, true); S.FavouriteStar(row, false)
    local set = {}
    env.C_MountJournal = { SetCollectedFilterSetting = function(k, v) set[k] = v end, GetCollectedFilterSetting = function(k) return set[k] ~= false end }
    env.LE_MOUNT_JOURNAL_FILTER_COLLECTED, env.LE_MOUNT_JOURNAL_FILTER_NOT_COLLECTED = 1, 2
    env.MountJournal = CreateFrame("Frame", nil, f)
    S:MountFilterChips(true); S:MountFilterChips(false)
    env.C_MountJournal, env.MountJournal = nil, nil
    S:SkinCollections(); S.db.collections = false; S:Refresh(); S.db.collections = true; S:Refresh()
    env.CollectionsJournal = nil
end)
try("transmog phase 3 skin", function()
    local S = ns.modules.Skins
    local f = CreateFrame("Frame", "TransmogFrame", UIParent)
    env.TransmogFrame = f
    S:SkinTransmog(); S.db.transmog = false; S:Refresh(); S.db.transmog = true; S:Refresh()
    env.TransmogFrame = nil
end)
try("mail phase 3 skin", function()
    local S = ns.modules.Skins
    local f = CreateFrame("Frame", "MailFrame", UIParent)
    env.MailFrame = f
    S:SkinMail(); S.db.mail = false; S:Refresh(); S.db.mail = true; S:Refresh()
    env.MailFrame = nil
end)
try("merchant phase 3 skin", function()
    local S = ns.modules.Skins
    local f = CreateFrame("Frame", "MerchantFrame", UIParent)
    env.MerchantFrame = f
    env.MerchantItem1AltCurrencyFrame = CreateFrame("Frame", nil, f)
    S:SkinMerchant(); S.db.merchant = false; S:Refresh(); S.db.merchant = true; S:Refresh()
    env.MerchantFrame, env.MerchantItem1AltCurrencyFrame = nil, nil
end)
try("vault phase 3 skin", function()
    local S = ns.modules.Skins
    local f = CreateFrame("Frame", "WeeklyRewardsFrame", UIParent)
    env.WeeklyRewardsFrame = f
    assert(S.VaultFraction({ progress = 2, threshold = 4 }) == 0.5 and S.VaultFraction({ progress = 9, threshold = 4 }) == 1
        and S.VaultFraction(nil) == 0, "vault fraction")
    f.Activities = { CreateFrame("Frame", nil, f) }
    f.Activities[1].info = { progress = 1, threshold = 2 }
    S:SkinVault(); S.db.vault = false; S:Refresh(); S.db.vault = true; S:Refresh()
    env.WeeklyRewardsFrame = nil
end)
try("calendar phase 3 skin", function()
    local S = ns.modules.Skins
    local f = CreateFrame("Frame", "CalendarFrame", UIParent)
    env.CalendarFrame = f
    S:SkinCalendar(); S.db.calendar = false; S:Refresh(); S.db.calendar = true; S:Refresh()
    env.CalendarFrame = nil
end)
try("inspect phase 4 skin", function()
    local S = ns.modules.Skins
    local f = CreateFrame("Frame", "InspectFrame", UIParent)
    env.InspectFrame = f; f.unit = "target"
    env.InspectHeadSlot = CreateFrame("Button", "InspectHeadSlot", f)
    S:SkinInspect(); S.db.inspect = false; S:Refresh(); S.db.inspect = true; S:Refresh()
    env.InspectFrame, env.InspectHeadSlot = nil, nil
end)
try("gossip phase 4 skin", function()
    local S = ns.modules.Skins
    local f = CreateFrame("Frame", "GossipFrame", UIParent)
    env.GossipFrame = f
    env.QuestFrameAcceptButton = CreateFrame("Button", nil, UIParent)
    S:SkinGossip(); S.db.gossip = false; S:Refresh(); S.db.gossip = true; S:Refresh()
    env.GossipFrame, env.QuestFrameAcceptButton = nil, nil
end)
try("trade phase 4 skin", function()
    local S = ns.modules.Skins
    local f = CreateFrame("Frame", "TradeFrame", UIParent)
    env.TradeFrame = f
    env.TradePlayerItemsInset = CreateFrame("Frame", nil, f)
    env.TradeFrameTradeButton = CreateFrame("Button", nil, f)
    S:SkinTrade(); S.db.trade = false; S:Refresh(); S.db.trade = true; S:Refresh()
    env.TradeFrame, env.TradePlayerItemsInset, env.TradeFrameTradeButton = nil, nil, nil
end)
try("settings phase 4 skin", function()
    local S = ns.modules.Skins
    local oldSp, oldEm = env.SettingsPanel, env.EditModeManagerFrame
    local sp = CreateFrame("Frame", nil, UIParent)
    local em = CreateFrame("Frame", nil, UIParent)
    env.SettingsPanel, env.EditModeManagerFrame = sp, em
    local sys = CreateFrame("Frame", nil, UIParent); sys.Selection = CreateFrame("Frame", nil, sys)
    em.registeredSystemFrames = { sys }
    S:SkinSettings(); S.db.settings = false; S:Refresh(); S.db.settings = true; S:Refresh()
    env.SettingsPanel, env.EditModeManagerFrame = oldSp, oldEm
end)
try("housing phase 4 skin", function()
    local S = ns.modules.Skins
    local f = CreateFrame("Frame", "HousingDashboardFrame", UIParent)
    env.HousingDashboardFrame = f
    S:SkinHousing(); S.db.housing = false; S:Refresh(); S.db.housing = true; S:Refresh()
    env.HousingDashboardFrame = nil
end)
try("pvp scoreboard phase 4 skin", function()
    local S = ns.modules.Skins
    local sb = CreateFrame("Frame", "PVPMatchScoreboard", UIParent)
    env.PVPMatchScoreboard = sb
    sb.Content = CreateFrame("Frame", nil, sb)
    sb.Content.Background = sb.Content:CreateTexture()
    sb.Content.ScrollCategories = CreateFrame("Frame", nil, sb.Content)
    CreateFrame("Button", nil, sb.Content.ScrollCategories)
    sb.Content.TabContainer = CreateFrame("Frame", nil, sb.Content)
    sb.Content.TabContainer.TabGroup = CreateFrame("Frame", nil, sb.Content.TabContainer)
    sb.Content.TabContainer.TabGroup.Tab1 = CreateFrame("Button", nil, sb.Content.TabContainer.TabGroup)
    local res = CreateFrame("Frame", "PVPMatchResults", UIParent)
    env.PVPMatchResults = res
    res.buttonContainer = CreateFrame("Frame", nil, res)
    res.buttonContainer.leaveButton = CreateFrame("Button", nil, res.buttonContainer)
    S:SetupPvPMatch(); S.db.pvpMatch = false; S:Refresh(); S.db.pvpMatch = true; S:Refresh()
    for _, f in ipairs({ sb, res }) do assert(not f:GetScript("OnUpdate"), "pvp skin added an OnUpdate") end
    env.PVPMatchScoreboard, env.PVPMatchResults = nil, nil
end)
try("stat diminishing returns lines", function()
    local IL = ns.modules.ItemLevel
    local lost, nextGain = IL.StatDRMath(1000, 25, 0.03, 25, 27)
    assert(math.abs(lost - 5) < 1e-9 and nextGain == 2, "dr math")
    local l2, n2 = IL.StatDRMath(1000, 25, 0.03, 30, 33) -- conversion without DR: no next-step guess
    assert(math.abs(l2 - 5) < 1e-9 and n2 == nil, "dr guess")
    assert(IL.StatDRMath(0, 0, 0.03) == nil and IL.StatDRMath(nil, 1, 1) == nil, "dr nil")
    if IL.SetupStatDR then IL:SetupStatDR() end
    local lines = IL.StatDRLines(env.CR_CRIT_MELEE or 9)
    assert(lines == nil or type(lines[1]) == "string", "dr lines")
end)
retailTry("teleport prompt finds the dungeon's teleport by its description", function()
    local G = ns.modules.GroupFinder
    local spells = { { id = 1, name = "Path of A", desc = "Teleport to the entrance to The Stonevault." },
        { id = 2, name = "Path of B", desc = "Teleport to the entrance to Ara-Kara, City of Echoes." } }
    assert(G.TeleportFor("Ara-Kara, City of Echoes", spells).id == 2, "match")
    assert(G.TeleportFor("the stonevault", spells).id == 1, "case")
    assert(G.TeleportFor("Priory", spells) == nil and G.TeleportFor(nil, spells) == nil and G.TeleportFor("ab", spells) == nil)
    assert(type(G.KnownFlyoutSpells()) == "table", "flyouts")
    G:OnJoinedGroup(1)
    local p = G:ShowTeleport("The Stonevault", spells[1])
    assert(p and p.spellID == 1 and p.button, "secure spell button")
    assert(not p:GetScript("OnUpdate"), "no OnUpdate")
    G:HideTeleport()
end)
retailTry("bag process items picks the known spell per item", function()
    local B = ns.modules.Bags
    local have = { [13262] = true, [51005] = true }
    local mill = env.ITEM_MILLABLE or "Millable"
    assert(B.ProcessSpellFor({ [mill] = true }, 7, 1, "", have) == (env.ITEM_MILLABLE and 51005 or nil), "mill")
    assert(B.ProcessSpellFor({}, env.Enum.ItemClass.Armor, 3, "INVTYPE_HEAD", have) == 13262, "disenchant")
    assert(B.ProcessSpellFor({}, env.Enum.ItemClass.Armor, 5, "INVTYPE_HEAD", have) == nil, "legendary kept")
    assert(B.ProcessSpellFor({}, env.Enum.ItemClass.Armor, 3, "INVTYPE_HEAD", {}) == nil, "unknown spell")
    assert(type(B:ProcessableItems()) == "table" and type(B:CanProcess()) == "boolean", "scan")
    B.db.process = true
    local w = B:ToggleProcess()
    if w then assert(not w:GetScript("OnUpdate"), "no OnUpdate"); B:RefreshProcess(); B:ToggleProcess() end
end)
try("quest progress changes", function()
    local Q = ns.modules.Quests
    local old = { complete = false, objectives = { { done = false, n = 4, text = "4/8 Boars" }, { done = false, n = 0, text = "0/1 Key" } } }
    local new = { complete = true, objectives = { { done = false, n = 5, text = "5/8 Boars" }, { done = true, n = 1, text = "1/1 Key" } } }
    local c = Q.QuestChanges(old, new)
    assert(#c == 3 and c[1].kind == "step" and c[2].kind == "done" and c[3].kind == "complete", "changes")
    assert(#Q.QuestChanges(new, new) == 0 and #Q.QuestChanges(nil, new) == 0, "no change")
    Q.LookQuestProgress(); Q.LookQuestProgress()
end)
try("safe scale never hands SetScale a bad value", function()
    local U = ns.Util
    for _, v in ipairs({ 0, -1, 0 / 0, math.huge, "1", false }) do assert(U.SafeScale(v) == 1, tostring(v)) end
    assert(U.SafeScale(nil) == 1 and U.SafeScale(0.01) == 0.05 and U.SafeScale(1.5) == 1.5)
end)
try("shop launcher only", function()
    local found = false
    for _, e in ipairs(ns.modules.Skins.MICRO or {}) do if e[1] == "StoreMicroButton" then found = true end end
    for _, f in ipairs({ "MicroMenu", "GameMenu", "Settings", "Housing", "Skins" }) do
        local h = io.open("Vortex_UI_Skins/" .. f .. ".lua"); local src = h and h:read("*a") or ""; if h then h:close() end
        assert(not src:find("StoreFrame", 1, true), f .. " touches StoreFrame")
    end
    assert(found, "shop tile missing")
end)
try("bags view switches live", function()
    local B = ns.modules.Bags
    local holder = env.ContainerFrameContainer or CreateFrame("Frame", nil, UIParent)
    local had = env.ContainerFrameContainer
    local parent = env.UIParent
    holder = setmetatable({ SetParent = function(_, p) parent = p end, GetParent = function() return parent end },
        { __index = holder })
    env.ContainerFrameContainer = holder
    -- t146: the combined backpack is parented to UIParent, not the holder, and showed behind the Vortex window
    local hadCombined = env.ContainerFrameCombinedBags
    local cparent = env.UIParent
    local combined = setmetatable({ SetParent = function(_, p) cparent = p end, GetParent = function() return cparent end },
        { __index = CreateFrame("Frame", nil, UIParent) })
    env.ContainerFrameCombinedBags = combined
    local old = B.db.view
    B.db.view = "blizzard"; B:Refresh()
    local home = holder:GetParent()
    B.db.view = "categories"; B:Refresh()
    assert(holder:GetParent() ~= home, "Blizzard bags not tucked in the Vortex view")
    assert(cparent ~= env.UIParent, "combined backpack still drawn behind the Vortex bag window")
    cparent = env.UIParent -- Blizzard's fullscreen re-parent
    B._TuckBags()
    assert(cparent ~= env.UIParent, "combined backpack not tucked again after Blizzard re-parented it")
    B.db.view = "blizzard"; B:Refresh()
    assert(holder:GetParent() == home, "Blizzard bags not back after switching live")
    assert(cparent == env.UIParent, "combined backpack not back after switching live")
    assert(not B:GetWindow() or not B:GetWindow():IsShown(), "Vortex bag window still shown")
    B.db.view = old; B:Refresh()
    env.ContainerFrameContainer = had
    env.ContainerFrameCombinedBags = hadCombined
end)
try("vortex mail window", function()
    local S = ns.modules.Skins
    local names = { "MailFrame", "GetInboxNumItems", "GetInboxHeaderInfo", "GetInboxItem", "GetInboxText", "TakeInboxItem",
        "TakeInboxMoney", "GetSendMailItem", "GetSendMailPrice", "ClickSendMailItemButton", "SetSendMailMoney", "SendMail",
        "InboxItemCanDelete", "C_CurrencyInfo", "CloseMail" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    local shown, took, sent = true, {}, nil
    env.MailFrame = setmetatable({ IsShown = function() return shown end }, { __index = CreateFrame("Frame", nil, env.UIParent) })
    local mails = { { "A", "hi", 50, 0, 3, 1 }, { "B", "cod", 0, 900, 2, 1 } }
    env.GetInboxNumItems = function() return #mails, #mails end
    env.GetInboxHeaderInfo = function(i) local m = mails[i]; if m then return 1, 1, m[1], m[2], m[3], m[4], m[5], m[6], false end end
    env.GetInboxItem = function(i, a) if a == 1 and mails[i] and mails[i][6] > 0 then return "Ore", 1, 1, 5, 1, true end end
    env.GetInboxText = function() return "body" end
    env.TakeInboxItem = function(i, a) took[#took + 1] = "item" .. i .. ":" .. a; mails[i][6] = 0 end
    env.TakeInboxMoney = function(i) took[#took + 1] = "money" .. i; mails[i][3] = 0 end
    env.GetSendMailItem = function() return nil end
    env.GetSendMailPrice = function() return 30 end
    env.ClickSendMailItemButton = function() end
    env.SetSendMailMoney = function(c) sent = { money = c } end
    env.SendMail = function(to, sub, body) sent.to, sent.sub, sent.body = to, sub, body end
    env.InboxItemCanDelete = function() return true end
    env.CloseMail = function() shown = false end
    env.C_CurrencyInfo = { GetCoinTextureString = function(v) return tostring(v) end }
    assert(S.MailCopper("2", "3", "4") == 20304 and S.MailCopper("x") == 0, "copper")
    local nxt = S.MailNextTake(2, S.MailHeader, function(i, a) return env.GetInboxItem(i, a) ~= nil end)
    assert(nxt and nxt.index == 1 and nxt.kind == "money", "open all takes gold first and skips COD")
    S.db.ownMail = true; S:SyncMail()
    local win = S:GetMailWindow()
    assert(win and win:IsShown() and ns.Skin:IsTucked(env.MailFrame), "mail window with Blizzard's tucked")
    win.rows[2]:GetScript("OnClick")(win.rows[2])
    S:MailTake(2, 1)
    assert(#took == 0, "COD paid on the first click")
    S:MailTake(2, 1)
    assert(took[1] == "item2:1", "COD second click takes the item")
    win.tabBtns.send.onClick()
    win.send.to.GetText = function() return "Bob" end
    win.send.gold.GetText = function() return "3" end
    S:MailSend()
    assert(sent and sent.to == "Bob" and sent.money == 30000, "send")
    S.db.ownMail = false; S:Refresh()
    assert(not win:IsShown() and not ns.Skin:IsTucked(env.MailFrame), "switch off brings Blizzard's mailbox back live")
    S.db.ownMail = true; S:Refresh()
    assert(win:IsShown(), "switch on again")
    shown = false; S:SyncMail()
    assert(not win:IsShown(), "closing the mailbox")
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
end)
try("vortex merchant window", function()
    local S = ns.modules.Skins
    local names = { "MerchantFrame", "C_MerchantFrame", "GetMerchantNumItems", "GetMerchantItemCostInfo", "GetMerchantItemCostItem",
        "BuyMerchantItem", "GetMerchantItemMaxStack", "GetNumBuybackItems", "GetBuybackItemInfo", "CanMerchantRepair",
        "GetRepairAllCost", "CanGuildBankRepair", "C_CurrencyInfo", "BuybackItem", "CloseMerchant" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    local shown, bought = true, {}
    env.MerchantFrame = setmetatable({ IsShown = function() return shown end }, { __index = CreateFrame("Frame", nil, env.UIParent) })
    env.C_MerchantFrame = { GetItemInfo = function(i)
        return { name = "It" .. i, texture = 1, price = i == 1 and 100 or 0, stackCount = 1, numAvailable = -1,
            isUsable = true, hasExtendedCost = i == 2 } end, GetNumJunkItems = function() return 1 end, SellAllJunkItems = function() end }
    env.GetMerchantNumItems = function() return 15 end
    env.GetMerchantItemCostInfo = function() return 1 end
    env.GetMerchantItemCostItem = function() return 5, 30, "x" end
    env.BuyMerchantItem = function(i, q) bought[#bought + 1] = i .. "x" .. q end
    env.GetMerchantItemMaxStack = function() return 20 end
    env.GetNumBuybackItems = function() return 1 end
    env.GetBuybackItemInfo = function() return "Old", 1, 10, 1 end
    env.CanMerchantRepair = function() return true end
    env.GetRepairAllCost = function() return 500, true end
    env.CanGuildBankRepair = function() return false end
    env.C_CurrencyInfo = { GetCoinTextureString = function(v) return tostring(v) end }
    env.CloseMerchant = function() shown = false end
    local it = S.MerchantItem(2)
    assert(it and it.extended and S.MerchantCost(2, it):find("30", 1, true), "currency cost text")
    S.db.ownMerchant = true; S:SyncMerchant()
    local r = S.MerchantReplacement
    assert(r.win and r.win:IsShown() and ns.Skin:IsTucked(env.MerchantFrame), "merchant window with Blizzard's tucked")
    S:MerchantBuy(1, false); S:MerchantBuy(1, true)
    assert(bought[1] == "1x1" and bought[2] == "1x20", "buy one / a stack")
    S:MerchantBuy(2, false)
    assert(#bought == 2, "currency item bought on the first click")
    S:MerchantBuy(2, false)
    assert(bought[3] == "2x1", "second click buys the currency item")
    r.next.onClick(); r.tabs.buyback.onClick(); r.tabs.buy.onClick()
    S.db.ownMerchant = false; S:Refresh()
    assert(not r.win:IsShown() and not ns.Skin:IsTucked(env.MerchantFrame), "switch off live")
    S.db.ownMerchant = true; S:Refresh()
    assert(r.win:IsShown(), "switch on again")
    r.win.blizz.onClick()
    assert(not r.win:IsShown(), "arrow shows Blizzard's merchant for this visit")
    shown = false; r:Closed()
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
end)
try("vortex loot window", function()
    local S = ns.modules.Skins
    local names = { "LootFrame", "GetNumLootItems", "GetLootSlotInfo", "GetLootSlotLink", "LootSlotHasItem", "LootSlot", "CloseLoot",
        "IsFishingLoot", "InCombatLockdown", "EditModeManagerFrame", "CurrencyContainerUtil" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    local shown, looted, gone, combat, editing = true, {}, {}, false, false
    env.LootFrame = setmetatable({ IsShown = function() return shown end, isOpen = true },
        { __index = CreateFrame("Frame", nil, env.UIParent) })
    env.EditModeManagerFrame = { IsEditModeActive = function() return editing end }
    env.InCombatLockdown = function() return combat end
    local slots = {
        { 1, "Gold", 1, nil, 0, false, false, nil, false, true },
        { 2, "Plain cloth", 3, nil, 1, true, false, nil, false, false },
        { 3, "Epic helm", 1, nil, 4, false, false, nil, false, false },
        { 4, "Odd letter", 1, nil, 1, false, true, 77, false, false },
    }
    env.GetNumLootItems = function() return #slots end
    env.LootSlotHasItem = function(i) return not gone[i] end
    env.GetLootSlotInfo = function(i) return unpack(slots[i]) end
    env.GetLootSlotLink = function(i) return i == 3 and "|Hitem:3|h[Epic helm]|h" or nil end
    env.LootSlot = function(i) looted[#looted + 1] = i end
    env.CloseLoot = function() shown = false end
    env.IsFishingLoot = function() return false end
    local list = S.LootSlots()
    assert(list[1].coin and list[2].slot == 3 and list[3].quality == 1, "gold first, then best quality")
    assert(list[4].quest == "start" or list[3].quest == "start", "quest-start item tagged")
    S.db.lootSort = "slot"
    assert(S.LootSlots()[2].slot == 2, "as dropped keeps the game's order after gold")
    S.db.lootSort = "quality"
    S.db.ownLoot = true
    combat = true
    S:SyncLoot()
    local r = S.LootReplacement
    assert(r.win and r.win:IsShown() and ns.Skin:IsTucked(env.LootFrame), "loot window stands in, also in combat")
    combat = false
    assert(S:LootAll() == 3 and #looted == 3, "loot all takes every slot that is not locked")
    for _, i in ipairs(looted) do assert(i ~= 2, "locked slot skipped") end
    gone[1], gone[3] = true, true
    r:Layout()
    assert(r.list.rows[3] and not r.list.rows[3]:IsShown(), "emptied slots leave the list")
    S.db.lootPlace = "own"; S:SyncLoot()
    assert(r.win:IsShown(), "own place keeps the window")
    S.db.lootPlace = "blizzard"
    env.LootFrame.isOpen = false; r:Closed()
    assert(not r.win:IsShown() and not ns.Skin:IsTucked(env.LootFrame), "window goes as soon as looting ends")
    env.LootFrame.isOpen = true; editing = true; r:Sync()
    assert(not r.win:IsShown(), "Edit Mode's loot placeholder stays Blizzard's")
    editing = false; r:Sync()
    assert(r.win:IsShown(), "back after Edit Mode")
    S.db.ownLoot = false; S:SyncLoot()
    assert(not r.win:IsShown() and not ns.Skin:IsTucked(env.LootFrame), "switch off live")
    S.db.ownLoot = true; S:SyncLoot()
    r.win.close.onClick()
    assert(not shown, "our close button ends looting")
    r:Closed()
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
end)
try("vortex gossip window", function()
    local S = ns.modules.Skins
    local names = { "GossipFrame", "C_GossipInfo", "QuestUtil", "UnitName", "UnitExists", "SetPortraitTexture" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    local shown, picked = true, {}
    env.GossipFrame = setmetatable({ IsShown = function() return shown end }, { __index = CreateFrame("Frame", nil, env.UIParent) })
    env.C_GossipInfo = {
        GetText = function() return "Well met, traveller." end,
        GetAvailableQuests = function() return { { questID = 11, title = "New task" }, { questID = 12, title = "Old task", isTrivial = true } } end,
        GetActiveQuests = function() return { { questID = 21, title = "Done task", isComplete = true } } end,
        GetOptions = function() return { { orderIndex = 2, name = "Train me", icon = 5 }, { orderIndex = 1, name = "Story", icon = 6, flags = 0 } } end,
        SelectAvailableQuest = function(id) picked[#picked + 1] = "a" .. id end,
        SelectActiveQuest = function(id) picked[#picked + 1] = "q" .. id end,
        SelectOptionByIndex = function(i) picked[#picked + 1] = "o" .. i end,
        CloseGossip = function() shown = false end,
    }
    local looks = 0
    env.QuestUtil = { GetQuestIconOfferForQuestID = function() looks = looks + 1; return "QuestNormal", true end,
        GetQuestIconActiveForQuestID = function() looks = looks + 1; return 5, false end }
    env.UnitName = function() return "Innkeeper" end
    env.UnitExists = function() return true end
    env.SetPortraitTexture = function() end
    local rows = S.GossipRows()
    assert(#rows == 8 and rows[1].kind == "header" and rows[2].info.questID == 11, "available quests first under a header")
    assert(rows[5].kind == "active" and rows[7].info.orderIndex == 1, "active quests, then options in the game's order")
    for _, row in ipairs(rows) do S:GossipPick(row) end
    assert(table.concat(picked, ",") == "a11,a12,q21,o1,o2", "each row makes the game's own select call")
    S.db.ownGossip = true
    S:SetupGossipWindow()
    local r = S.GossipReplacement
    r:Opened(); r:Sync()
    assert(r.win and r.win:IsShown() and ns.Skin:IsTucked(env.GossipFrame), "gossip window with Blizzard's tucked")
    assert(looks > 0 and looks % 3 == 0, "each quest row gets the game's own quest icon look")
    S.db.gossipPortrait = false; S:SyncGossip()
    assert(not r.portrait:IsShown(), "portrait switch applies live")
    S.db.gossipPortrait = true
    S.db.ownGossip = false; S:SyncGossip()
    assert(not r.win:IsShown() and not ns.Skin:IsTucked(env.GossipFrame), "switch off live")
    S.db.ownGossip = true; S:SyncGossip()
    r.win.blizz.onClick()
    assert(not r.win:IsShown(), "arrow shows Blizzard's dialog for this visit")
    r.visit = false; r:Sync()
    r.bye.onClick()
    assert(not shown, "Goodbye closes the dialog")
    r:Closed()
    assert(not r.win:IsShown(), "closed with the dialog")
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
end)
try("vortex quest window", function()
    local S = ns.modules.Skins
    local names = { "QuestFrame", "QuestFrameRewardPanel", "QuestFrameProgressPanel", "QuestFrameDetailPanel", "QuestFrameGreetingPanel",
        "GetNumQuestChoices", "GetNumQuestRewards", "GetQuestItemInfo", "GetQuestItemLink", "GetQuestItemInfoLootType", "C_QuestOffer",
        "C_QuestInfoSystem", "GetNumQuestItems", "GetNumQuestCurrencies", "GetRewardMoney", "GetRewardXP", "GetRewardHonor",
        "GetRewardTitle", "GetQuestMoneyToGet", "GetQuestID", "GetQuestReward", "AcceptQuest", "AcknowledgeAutoAcceptQuest",
        "QuestGetAutoAccept", "QuestFlagsPVP", "IsQuestCompletable", "CompleteQuest", "CloseQuest", "GetQuestText", "GetRewardText",
        "GetProgressText", "GetGreetingText", "GetObjectiveText", "GetTitleText", "GetNumActiveQuests", "GetActiveTitle",
        "GetActiveQuestID", "IsActiveQuestTrivial", "GetNumAvailableQuests", "GetAvailableTitle", "GetAvailableQuestInfo",
        "SelectActiveQuest", "SelectAvailableQuest", "C_CurrencyInfo", "C_MajorFactions" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    local page, shown, calls, cost, auto, pvp, completable = "detail", true, {}, 0, false, false, false
    local function call(n) return function(...) calls[#calls + 1] = n .. table.concat({ ... }, ",") end end
    env.QuestFrame = setmetatable({ IsShown = function() return shown end }, { __index = CreateFrame("Frame", nil, env.UIParent) })
    for key, name in pairs({ reward = "QuestFrameRewardPanel", progress = "QuestFrameProgressPanel", detail = "QuestFrameDetailPanel",
        greeting = "QuestFrameGreetingPanel" }) do
        env[name] = { IsShown = function() return shown and page == key end }
    end
    env.GetNumQuestChoices = function() return 3 end
    env.GetNumQuestRewards = function() return 1 end
    env.GetQuestItemInfo = function(kind, i) return kind .. i, 100 + i, i, 3, true end
    env.GetQuestItemLink = function() return nil end
    env.GetQuestItemInfoLootType = function(_, i) return i == 3 and 1 or 0 end
    env.C_QuestOffer = { GetQuestRewardCurrencyInfo = function() return { name = "Crests", texture = 7, quality = 4, totalRewardAmount = 15 } end,
        GetQuestRequiredCurrencyInfo = function() return { name = "Tokens", texture = 8, quality = 1, requiredAmount = 5 } end,
        GetQuestOfferMajorFactionReputationRewards = function() return { { factionID = 1, rewardAmount = 250 } } end }
    env.C_MajorFactions = { GetMajorFactionData = function() return { name = "Council" } end }
    env.C_QuestInfoSystem = { GetQuestRewardCurrencies = function() return { { name = "Coins", texture = 9, quality = 1, totalRewardAmount = 2 } } end,
        GetQuestRewardSpells = function() return { 555 } end,
        GetQuestRewardSpellInfo = function() return { name = "Ride", texture = 10 } end }
    env.GetNumQuestItems = function() return 1 end
    env.GetNumQuestCurrencies = function() return 1 end
    env.GetRewardMoney = function() return 12345 end
    env.GetRewardXP = function() return 5000 end
    env.GetRewardHonor = function() return 0 end
    env.GetRewardTitle = function() return nil end
    env.GetQuestMoneyToGet = function() return cost end
    env.GetQuestID = function() return 42 end
    env.GetQuestReward = call("reward")
    env.AcceptQuest = call("accept")
    env.AcknowledgeAutoAcceptQuest = call("ack")
    env.QuestGetAutoAccept = function() return auto end
    env.QuestFlagsPVP = function() return pvp end
    env.IsQuestCompletable = function() return completable end
    env.CompleteQuest = call("complete")
    env.CloseQuest = function() shown = false end
    for _, n in ipairs({ "GetQuestText", "GetRewardText", "GetProgressText", "GetGreetingText", "GetObjectiveText", "GetTitleText" }) do
        env[n] = function() return n end
    end
    env.GetNumActiveQuests = function() return 1 end
    env.GetActiveTitle = function() return "Done", true end
    env.GetActiveQuestID = function() return 7 end
    env.IsActiveQuestTrivial = function() return false end
    env.GetNumAvailableQuests = function() return 1 end
    env.GetAvailableTitle = function() return "New" end
    env.GetAvailableQuestInfo = function() return false, 0, false, false, 8, false, false end
    env.SelectActiveQuest = call("active")
    env.SelectAvailableQuest = call("available")
    env.C_CurrencyInfo = { GetCoinTextureString = function(v) return tostring(v) end }
    local o = S.QuestOffer()
    assert(#o.choices == 3 and o.choices[3].kind == "currency" and o.choices[3].count == 15, "choices with a currency choice")
    assert(#o.rewards == 3 and o.rewards[2].kind == "currency" and o.rewards[3].kind == "spell", "item, currency and spell rewards")
    assert(#o.required == 2 and o.money == 12345 and o.extras[1]:find("Council", 1, true), "required things, gold and renown")
    assert(S.QuestChoice(0) == 0 and S.QuestChoice(1) == 1 and S.QuestChoice(3) == nil and S.QuestChoice(3, 2) == 2, "reward pick rules")
    S.db.ownQuest = true
    S:SetupQuestWindow()
    local r = S.QuestReplacement
    r:Opened(); r:Sync()
    assert(r.win and r.win:IsShown() and ns.Skin:IsTucked(env.QuestFrame), "quest window with Blizzard's tucked")
    S:QuestPrimary()
    assert(calls[#calls] == "accept", "accept")
    auto = true; r:Layout(); S:QuestPrimary()
    assert(calls[#calls] == "ack" and not r.secondary:IsShown(), "auto-accept quests: acknowledge, no decline")
    auto = false
    page = "progress"; r:Layout(); S:QuestPrimary()
    assert(calls[#calls] == "ack", "progress: nothing until the quest can be completed")
    completable = true; r:Layout(); S:QuestPrimary()
    assert(calls[#calls] == "complete", "progress: continue")
    page = "reward"; r:Layout(); S:QuestPrimary()
    assert(calls[#calls] == "complete", "reward: nothing until a reward is picked")
    r.cards[2].data = o.choices[2]
    r.cards[2]:GetScript("OnClick")(r.cards[2])
    cost = 50; S:QuestPrimary()
    assert(calls[#calls] == "complete", "a quest that costs gold asks for a second click")
    S:QuestPrimary()
    assert(calls[#calls] == "reward2", "second click takes the picked reward")
    cost = 0
    page = "greeting"; r:Layout()
    local qa, qn = S.QuestGreetingRows()
    assert(#qa == 1 and #qn == 1 and qa[1].isComplete, "greeting lists in-progress and new quests")
    r.cards[1]:GetScript("OnClick")(r.cards[1])
    assert(calls[#calls] == "active1", "greeting row selects the quest")
    page, pvp = "detail", true; r:Sync()
    assert(not r.win:IsShown(), "PvP-flagged offers keep Blizzard's window")
    pvp = false; r:Sync()
    S.db.ownQuest = false; S:SyncQuest()
    assert(not r.win:IsShown() and not ns.Skin:IsTucked(env.QuestFrame), "switch off live")
    S.db.ownQuest = true; S:SyncQuest()
    r.secondary.onClick()
    assert(not shown, "decline closes")
    r:Closed()
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
end)
try("vortex inspect window", function()
    local S = ns.modules.Skins
    local names = { "InspectFrame", "C_PaperDollInfo", "GetInventoryItemLink", "GetInventoryItemTexture", "GetInventoryItemQuality",
        "C_Item", "C_SpecializationInfo", "GetSpecializationInfoByID", "GetGuildInfo", "UnitLevel", "UnitName", "UnitClass" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    local shown = true
    env.InspectFrame = setmetatable({ unit = "target", IsShown = function() return shown end },
        { __index = CreateFrame("Frame", nil, env.UIParent) })
    local ids = { HeadSlot = 1, MainHandSlot = 16 }
    env.C_PaperDollInfo = { GetInventorySlotInfo = function(n) return ids[n] or 5, 999 end,
        GetInspectItemLevel = function() return 642.3 end }
    env.GetInventoryItemLink = function(_, id)
        if id == 1 then return "|cffa335ee|Hitem:123:7000:5001:5002::::::|h[Helm]|h|r" end
        if id == 16 then return "|cffa335ee|Hitem:456::::::::|h[Blade]|h|r" end
    end
    env.GetInventoryItemTexture = function(_, id) return 100 + id end
    env.GetInventoryItemQuality = function() return 4 end
    env.C_Item = setmetatable({ GetItemInfo = function(link) return link:match("%[(.-)%]"), nil, 4 end,
        GetDetailedItemLevelInfo = function() return 639 end }, { __index = saved.C_Item })
    env.C_SpecializationInfo = { GetInspectSpecialization = function() return 62 end }
    env.GetSpecializationInfoByID = function() return 62, "Arcane", "", 77 end
    env.GetGuildInfo = function() return "Vortex" end
    env.UnitLevel = function() return 90 end
    env.UnitName = function() return "Tester" end
    env.UnitClass = function() return "Mage", "MAGE" end
    local e, g = S.InspectLinkMarks("|Hitem:123:7000:5001:5002::::::|h")
    assert(e == true and g == 2, "enchant and two gems from the link")
    e, g = S.InspectLinkMarks("|Hitem:456::::::::|h")
    assert(e == false and g == 0 and select(2, S.InspectLinkMarks(nil)) == 0, "no marks, no link")
    local d = S.InspectSlotData("target", "Head")
    assert(d.name == "Helm" and d.quality == 4 and d.texture == 101 and d.sub:find("639", 1, true)
        and d.sub:find(ns.L.INSPECTW_ENCHANTED, 1, true), "a worn item as a card")
    local empty = S.InspectSlotData("target", "Waist")
    assert(empty.dim and empty.texture == 999 and not empty.link, "an empty slot shows its slot art")
    S.db.ownInspect = true
    S:SetupInspectWindow()
    local r = S.InspectReplacement
    r:Opened(); r:Sync()
    assert(r.win and r.win:IsShown() and ns.Skin:IsTucked(env.InspectFrame), "inspect window with Blizzard's tucked")
    assert(r.cards.Head.data.link and r.cards.MainHand.data.name == "Blade" and r.cards.Waist.data.dim, "every slot painted")
    S.db.ownInspect = false; S:SyncInspect()
    assert(not r.win:IsShown() and not ns.Skin:IsTucked(env.InspectFrame), "switch off live")
    S.db.ownInspect = true; S:SyncInspect()
    r.win.blizz.onClick()
    assert(not r.win:IsShown(), "arrow: Blizzard's window for this visit")
    shown = false; r:Closed()
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
end)
try("vortex friends window", function()
    local S = ns.modules.Skins
    local names = { "FriendsFrame", "BNGetNumFriends", "C_BattleNet", "C_FriendList", "C_PartyInfo", "PanelTemplates_GetSelectedTab",
        "FriendsFrame_InviteOrRequestToJoin", "BNInviteFriend", "ChatFrameUtil", "BNRemoveFriend" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    local shown, invited, tabN = true, nil, 1
    env.FriendsFrame = setmetatable({ IsShown = function() return shown end }, { __index = CreateFrame("Frame", nil, env.UIParent) })
    env.PanelTemplates_GetSelectedTab = function() return tabN end
    env.BNGetNumFriends = function() return 2, 1 end
    env.C_BattleNet = { GetFriendAccountInfo = function(i)
        return { accountName = "Acc" .. i, isAFK = i == 2, gameAccountInfo = { isOnline = i == 2, clientProgram = "WoW",
            characterName = "Char", realmName = "Realm", areaName = "Dornogal", gameAccountID = 77, playerGuid = "G" } } end }
    env.C_FriendList = { GetNumFriends = function() return 1 end, GetFriendInfoByIndex = function()
        return { name = "Wow", connected = false } end, AddFriend = function() end }
    env.C_PartyInfo = { InviteUnit = function(n) invited = n end }
    local told
    env.FriendsFrame_InviteOrRequestToJoin = function(guid, id) invited = guid .. ":" .. id end
    env.ChatFrameUtil = { SendBNetTell = function(n) told = n end, SendTell = function() end }
    local list = S.FriendList()
    assert(#list == 3 and list[1].name == "Acc2" and list[1].online, "online friends first")
    assert(S.FriendStatusToken(list[1]) == "state.warning" and S.FriendStatusToken(list[3]) == "text.muted", "status colours")
    S.db.ownFriends = true; S:SyncFriends()
    local r = S.FriendsReplacement
    assert(r.win and r.win:IsShown(), "friends window shown")
    r.rows[1]:GetScript("OnClick")(r.rows[1])
    r.invite.onClick()
    assert(invited == "G:77", "Battle.net invite by game account")
    env.FriendsFrame_InviteOrRequestToJoin = false
    env.BNInviteFriend = function(id) invited = id end
    r.invite.onClick()
    assert(invited == 77, "older BNInviteFriend fallback by game account")
    r.whisper.onClick()
    assert(told == "Acc2", "Battle.net whisper through SendBNetTell")
    -- remove: second click only; Battle.net friends by account ID
    local removed
    env.BNRemoveFriend = function(id) removed = id end
    list[1].bnetAccountID = 9
    S.RemoveFriendRecord(list[1])
    assert(removed == 9, "Battle.net removal by account ID")
    removed = nil
    r.rows[1]:GetScript("OnClick")(r.rows[1])
    r.remove.onClick()
    assert(removed == nil, "remove on the first click")
    -- who and ignore tabs
    local whoSent, ignored, unignored
    env.C_FriendList.GetNumWhoResults = function() return 1, 1 end
    env.C_FriendList.GetWhoInfo = function() return { fullName = "Who-Realm", level = 80, classStr = "Mage", area = "Z" } end
    env.C_FriendList.SetWhoToUi = function() end
    env.C_FriendList.SendWho = function(t) whoSent = t end
    env.C_FriendList.GetNumIgnores = function() return 1 end
    env.C_FriendList.GetIgnoreName = function() return "Bad" end
    env.C_FriendList.AddIgnore = function(n) ignored = n end
    env.C_FriendList.DelIgnoreByIndex = function(i) unignored = i end
    r.tabs.buttons.who.onClick()
    r.add.onChange(r.add, "mage")
    assert(whoSent == "mage" and #S.WhoList() == 1, "who search")
    r.tabs.buttons.ignore.onClick()
    r.add.onChange(r.add, "Troll")
    assert(ignored == "Troll", "add ignore")
    r.rows[1]:GetScript("OnClick")(r.rows[1])
    r.remove.onClick(); r.remove.onClick()
    assert(unignored == 1, "remove ignore on the second click")
    r.tabs.buttons.friends.onClick()
    S.db.ownFriends = false; S:Refresh()
    assert(not r.win:IsShown(), "switch off live")
    S.db.ownFriends = true; shown = false; r:Closed()
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
end)
try("vortex achievements window", function()
    local frameName = "AchievementFrame"
    local names = { "AchievementFrame", "GetCategoryList", "GetCategoryInfo", "GetCategoryNumAchievements", "GetAchievementInfo", "GetAchievementNumCriteria", "GetAchievementCriteriaInfo", "GetTotalAchievementPoints", "GetAchievementLink" }
    local S = ns.modules.Skins
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    local shown = true
    env[frameName] = setmetatable({ IsShown = function() return shown end }, { __index = CreateFrame("Frame", nil, env.UIParent) })
    env.GetCategoryList = function() return { 1, 2, 3 } end
    env.GetCategoryInfo = function(id) return "C" .. id, id == 3 and 1 or -1 end
    env.GetCategoryNumAchievements = function() return 2 end
    env.GetAchievementInfo = function(_, i) return 100 + i, "Ach" .. i, 10, i == 1, 1, 2, 26, "d", 0, 1 end
    env.GetAchievementNumCriteria = function() return 1 end
    env.GetAchievementCriteriaInfo = function() return "c", 0, false, 3, 10 end
    env.GetTotalAchievementPoints = function() return 1234 end
    env.GetAchievementLink = function() return "link" end
    local rail = S.AchievementRail(S.AchievementCategories(), 1)
    assert(#rail == 3 and rail[2].child and rail[2].id == 3, "sub-categories under the open one")
    local rec = S.AchievementRecord(1, 2)
    assert(rec and not rec.completed and math.abs(rec.progress - 0.3) < 0.01, "achievement progress")
    S.db.ownAchievements = true; S:SyncAchievements()
    local r = S.AchievementsReplacement
    assert(r.win and r.win:IsShown() and ns.Skin:IsTucked(env[frameName]), "ownAchievements: window with Blizzard's tucked")
    S.db.ownAchievements = false; S:Refresh()
    assert(not r.win:IsShown() and not ns.Skin:IsTucked(env[frameName]), "ownAchievements: switch off live")
    S.db.ownAchievements = true; S:Refresh()
    assert(r.win:IsShown(), "ownAchievements: on again")
    shown = false; r:Closed()
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
end)
try("vortex calendar window", function()
    local frameName = "CalendarFrame"
    local names = { "CalendarFrame", "C_Calendar", "C_DateAndTime" }
    local S = ns.modules.Skins
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    local shown = true
    env[frameName] = setmetatable({ IsShown = function() return shown end }, { __index = CreateFrame("Frame", nil, env.UIParent) })
    env.C_Calendar = { GetMonthInfo = function() return { month = 10, year = 2026, numDays = 31, firstWeekday = 5 } end,
        GetNumDayEvents = function(_, d) return d == 29 and 1 or 0 end, SetMonth = function() end,
        GetDayEvent = function() return { title = "Raid", startTime = { hour = 20, minute = 0 } } end }
    env.C_DateAndTime = { GetCurrentCalendarTime = function() return { month = 10, year = 2026, monthDay = 29 } end }
    assert(S.CalendarCell(5, 1) == 5, "first day lands on its weekday")
    S.db.ownCalendar = true; S:SyncCalendar()
    local r = S.CalendarReplacement
    assert(r.win and r.win:IsShown() and ns.Skin:IsTucked(env[frameName]), "ownCalendar: window with Blizzard's tucked")
    S.db.ownCalendar = false; S:Refresh()
    assert(not r.win:IsShown() and not ns.Skin:IsTucked(env[frameName]), "ownCalendar: switch off live")
    S.db.ownCalendar = true; S:Refresh()
    assert(r.win:IsShown(), "ownCalendar: on again")
    r.next.onClick(); r.prev.onClick()
    shown = false; r:Closed()
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
end)
try("vortex vault window", function()
    local frameName = "WeeklyRewardsFrame"
    local names = { "WeeklyRewardsFrame", "C_WeeklyRewards" }
    local S = ns.modules.Skins
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    local shown = true
    env[frameName] = setmetatable({ IsShown = function() return shown end }, { __index = CreateFrame("Frame", nil, env.UIParent) })
    rawset(env.Enum, "WeeklyRewardChestThresholdType", rawget(env.Enum, "WeeklyRewardChestThresholdType") or { Raid = 3, Activities = 1, World = 6 })
    local pick = false
    env.C_WeeklyRewards = { GetActivities = function() return { { index = 2, progress = 2, threshold = 4 }, { index = 1, progress = 1, threshold = 1, id = 9 } } end,
        HasAvailableRewards = function() return pick end, GetExampleRewardItemHyperlinks = function() return nil end }
    local slots = S.VaultSlots(1)
    assert(slots[1].index == 1 and slots[2].progress == 2, "vault slots in order")
    S.db.ownVault = true; S:SyncVault()
    local r = S.VaultReplacement
    assert(r.win and r.win:IsShown() and ns.Skin:IsTucked(env[frameName]), "ownVault: window with Blizzard's tucked")
    S.db.ownVault = false; S:Refresh()
    assert(not r.win:IsShown() and not ns.Skin:IsTucked(env[frameName]), "ownVault: switch off live")
    S.db.ownVault = true; S:Refresh()
    assert(r.win:IsShown(), "ownVault: on again")
    pick = true; S:SyncVault()
    assert(not r.win:IsShown(), "rewards to pick: Blizzard's vault")
    shown = false; r:Closed()
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
end)
try("vortex collections window", function()
    local frameName = "CollectionsJournal"
    local names = { "CollectionsJournal", "C_MountJournal", "PanelTemplates_GetSelectedTab", "C_Spell", "C_PetJournal", "C_ToyBox",
        "PlayerHasToy", "C_Heirloom", "C_TransmogCollection" }
    local S = ns.modules.Skins
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    local shown = true
    env[frameName] = setmetatable({ IsShown = function() return shown end }, { __index = CreateFrame("Frame", nil, env.UIParent) })
    local tabN, summoned = 1, nil
    env.PanelTemplates_GetSelectedTab = function() return tabN end
    env.C_MountJournal = { GetNumDisplayedMounts = function() return 2 end,
        GetDisplayedMountInfo = function(i) return "M" .. i, 10 + i, 1, false, true, 0, i == 1, false, nil, false, true, 50 + i end,
        SetSearch = function() end, SummonByID = function(id) summoned = id end, SetIsFavorite = function() end,
        SetCollectedFilterSetting = function() end, GetCollectedFilterSetting = function() return true end }
    env.C_Spell = setmetatable({ GetSpellLink = function() return "l" end }, { __index = saved.C_Spell })
    env.C_PetJournal = { GetNumPets = function() return 1, 1 end, SetSearchFilter = function() end, SetFilterChecked = function() end,
        GetPetInfoByIndex = function() return "P1", 1, true, nil, 5, false, false, "Cat", 1 end }
    env.C_ToyBox = { GetNumFilteredToys = function() return 1 end, GetToyFromIndex = function() return 77 end,
        GetToyInfo = function() return 77, "Toy", 1, false end, SetFilterString = function() end,
        SetCollectedShown = function() end, SetUncollectedShown = function() end }
    env.PlayerHasToy = function() return true end
    env.C_Heirloom = { GetNumDisplayedHeirlooms = function() return 1 end, GetHeirloomItemIDFromDisplayedIndex = function() return 88 end,
        GetHeirloomInfo = function() return "Heir", "", false, 1, 2 end, PlayerHasHeirloom = function() return true end,
        GetHeirloomMaxUpgradeLevel = function() return 6 end, SetSearch = function() end }
    env.C_TransmogCollection = { GetCategoryInfo = function(c) if c == 1 then return "Head" end end,
        GetCategoryCollectedCount = function() return 3 end, GetCategoryTotal = function() return 10 end,
        GetCategoryAppearances = function() return { { visualID = 5, isCollected = true } } end }
    assert(S.MountRecord(1).favorite and S.MountRecord(2).mountID == 52, "mount record")
    S.db.ownCollections = true; S:SyncCollections()
    local r = S.CollectionsReplacement
    assert(r.win and r.win:IsShown() and ns.Skin:IsTucked(env[frameName]), "ownCollections: window with Blizzard's tucked")
    S.db.ownCollections = false; S:Refresh()
    assert(not r.win:IsShown() and not ns.Skin:IsTucked(env[frameName]), "ownCollections: switch off live")
    S.db.ownCollections = true; S:Refresh()
    assert(r.win:IsShown(), "ownCollections: on again")
    r.win:GetScript("OnShow")()
    for _, m in ipairs({ "pets", "toys", "heirlooms", "appearances", "mounts" }) do
        r.tabs.buttons[m].onClick()
        assert(S.CollectionsMode() == m and r.win:IsShown(), "collections tab " .. m)
    end
    assert(#S.AppearanceCategories() == 1, "appearance categories")
    shown = false; r:Closed()
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
end)
try("vortex adventure guide window", function()
    local frameName = "EncounterJournal"
    local names = { "EncounterJournal", "EJ_GetInstanceByIndex", "EJ_GetEncounterInfoByIndex", "EJ_GetNumLoot", "C_EncounterJournal", "EJ_GetCurrentTier", "EJ_GetTierInfo", "EJ_GetNumTiers", "EJ_SelectTier", "EJ_SelectInstance", "EJ_SelectEncounter", "EJ_GetEncounterInfo" }
    local S = ns.modules.Skins
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    local shown = true
    env[frameName] = setmetatable({ IsShown = function() return shown end }, { __index = CreateFrame("Frame", nil, env.UIParent) })
    local tier = 2
    env.EJ_GetInstanceByIndex = function(i) if i <= 3 then return 500 + i, "I" .. i end end
    env.EJ_GetEncounterInfoByIndex = function(i) if i <= 2 then return "B" .. i, "", 700 + i end end
    env.EJ_GetNumLoot = function() return 2 end
    env.C_EncounterJournal = { GetLootInfoByIndex = function(i) return { name = "L" .. i, icon = 1, link = "x" } end }
    env.EJ_GetCurrentTier = function() return tier end
    env.EJ_GetTierInfo = function() return "Midnight" end
    env.EJ_GetNumTiers = function() return 3 end
    env.EJ_SelectTier = function(t) tier = t end
    env.EJ_SelectInstance = function() end
    env.EJ_SelectEncounter = function() end
    env.EJ_GetEncounterInfo = function() return "Boss", "desc" end
    assert(#S.JournalInstances(false) == 3 and #S.JournalBosses() == 2, "instances and bosses")
    S.db.ownJournal = true; S:SyncJournal()
    local r = S.JournalReplacement
    assert(r.win and r.win:IsShown() and ns.Skin:IsTucked(env[frameName]), "ownJournal: window with Blizzard's tucked")
    S.db.ownJournal = false; S:Refresh()
    assert(not r.win:IsShown() and not ns.Skin:IsTucked(env[frameName]), "ownJournal: switch off live")
    S.db.ownJournal = true; S:Refresh()
    assert(r.win:IsShown(), "ownJournal: on again")
    r.next.onClick()
    assert(tier == 3, "tier stepper")
    shown = false; r:Closed()
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
end)
try("vortex window extras", function()
    local S, B = ns.modules.Skins, ns.modules.Bags
    local names = { "GetStatistic", "GetAchievementInfo", "GetLatestCompletedAchievements", "GetCategoryList", "GetCategoryInfo",
        "GetCategoryNumAchievements", "C_EncounterJournal", "C_MajorFactions", "C_Calendar" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    env.GetAchievementInfo = function(a) return a == 7 and 7 or 70, "Ach", 10, true, 1, 2, 26, "d", 0, 1 end
    env.GetStatistic = function() return "42" end
    env.GetLatestCompletedAchievements = function() return 7 end
    env.GetCategoryList = function() return { 92 } end
    env.GetCategoryInfo = function() return "General", -1 end
    env.GetCategoryNumAchievements = function() return 4, 2 end
    assert(S.StatisticRecord(92, 1).value == "42", "statistic value")
    local sum = S.AchievementSummary()
    assert(#sum == 2 and sum[1].completed and sum[2].count == "2 / 4", "achievement summary")
    local sec = { [1] = { title = "A", firstChildSectionID = 2, siblingSectionID = 3 }, [2] = { title = "A1" }, [3] = { title = "B" } }
    env.C_EncounterJournal = { GetSectionInfo = function(id) return sec[id] end }
    assert(#S.JournalSections(1, {}) == 2 and #S.JournalSections(1, { [1] = true }) == 3, "ability tree")
    env.C_MajorFactions = { GetMajorFactionIDs = function() return { 1 } end, GetMajorFactionData = function()
        return { name = "F", renownLevel = 3, renownReputationEarned = 1, renownLevelThreshold = 4 } end }
    assert(S.JournalJourneys()[1].progress == 0.25, "journeys")
    local said = {}
    env.C_Calendar = setmetatable({}, { __index = function(_, k) return function() said[#said + 1] = k end end })
    S.CalendarSendAnswer()
    assert(#said == 0, "no answer without a pending invite")
    assert(#S.CalendarTypes() == 5, "event types")
    assert(B.BankFlagOn(5, 4) and not B.BankFlagOn(5, 2), "bank flags")
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
end)

try("vortex character window", function()
    local names = { "CharacterFrame", "GetAverageItemLevel", "UnitHealthMax", "UnitStat", "UnitArmor", "GetCritChance", "GetHaste",
        "GetMasteryEffect", "C_Reputation", "C_CurrencyInfo", "GetInventoryItemTexture", "GetInventoryItemQuality",
        "GetInventorySlotInfo", "PanelTemplates_GetSelectedTab", "C_SpecializationInfo" }
    local S = ns.modules.Skins
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    local shown = true
    env.CharacterFrame = setmetatable({ IsShown = function() return shown end }, { __index = CreateFrame("Frame", nil, env.UIParent) })
    env.GetAverageItemLevel = function() return 640, 636.4 end
    env.UnitHealthMax = function() return 900000 end
    env.UnitStat = function(_, i) return i * 1000 end
    env.UnitArmor = function() return 5000 end
    env.GetCritChance = function() return 21.5 end
    env.GetHaste = function() return 30 end
    env.GetMasteryEffect = function() return 40 end
    env.C_SpecializationInfo = { GetSpecialization = function() return 1 end,
        GetSpecializationInfo = function() return 62, "Arcane", "", 1, "DAMAGER", 4 end }
    env.GetInventorySlotInfo = function() return 1, "empty" end
    env.GetInventoryItemTexture = function() return 123 end
    env.GetInventoryItemQuality = function() return 4 end
    env.PanelTemplates_GetSelectedTab = function() return 2 end
    local collapsed
    env.C_Reputation = { GetNumFactions = function() return 2 end, IsMajorFaction = function() return false end,
        GetFactionDataByIndex = function(i)
            if i == 1 then return { name = "Head", isHeader = true, factionID = 1 } end
            return { name = "Fac", factionID = 2, reaction = 5, currentStanding = 3000, currentReactionThreshold = 0,
                nextReactionThreshold = 6000, isWatched = true }
        end, CollapseFactionHeader = function(i) collapsed = i end, ExpandFactionHeader = function() end }
    env.C_CurrencyInfo = setmetatable({ GetCurrencyListSize = function() return 1 end, ExpandCurrencyList = function() end,
        GetCurrencyListInfo = function() return { name = "Coin", quantity = 5, maxQuantity = 10, iconFileID = 1 } end },
        { __index = env.C_CurrencyInfo })
    local stats = S.CharacterStats()
    assert(stats[1].value == "636.4" and stats[3].value == (ns.flavor == "forever" and 1000 or 4000), "stats: item level and the spec's primary stat")
    if ns.flavor ~= "forever" then -- t156: enhancements hide at 0, tank rows only for tanks (retail paper-doll rules)
        local hadL, hadR = rawget(env, "GetLifesteal"), rawget(env, "GetSpecializationRole")
        local ok, err = pcall(function()
            rawset(env, "GetSpecializationRole", function() return "DAMAGER" end)
            rawset(env, "GetLifesteal", function() return 0 end)
            local n0 = #S.CharacterStats()
            rawset(env, "GetLifesteal", function() return 5 end)
            local n1 = #S.CharacterStats()
            assert(n1 == n0 + 1, "lifesteal row hides at 0: " .. n0 .. " / " .. n1)
            rawset(env, "GetSpecializationRole", function() return "TANK" end)
            assert(#S.CharacterStats() > n1, "tank gets dodge")
        end)
        rawset(env, "GetLifesteal", hadL); rawset(env, "GetSpecializationRole", hadR)
        assert(ok, err)
    end
    local rep = S.CharacterReputation()
    assert(#rep == 2 and rep[2].progress == 0.5 and rep[2].count == "3000 / 6000", "reputation progress")
    assert(S.CharacterCurrency()[1].max == 10, "currency")
    S.db.ownCharacter = true; S:SyncCharacterWindow()
    local r = S.CharacterReplacement
    assert(r.win and r.win:IsShown() and ns.Skin:IsTucked(env.CharacterFrame), "ownCharacter: window with Blizzard's tucked")
    r.onOpen()
    assert(S.CharacterMode() == "reputation", "opens on Blizzard's selected tab")
    r:Layout()
    r.tabs.buttons.currency.onClick(); r.tabs.buttons.stats.onClick()
    S.CharacterMode("reputation")
    rep = S.CharacterReputation()
    S.db.ownCharacter = false; S:Refresh()
    assert(not r.win:IsShown() and not ns.Skin:IsTucked(env.CharacterFrame), "ownCharacter: switch off live")
    S.db.ownCharacter = true; S:Refresh()
    assert(r.win:IsShown(), "ownCharacter: on again")
    assert(collapsed == nil, "no header change without a click")
    shown = false; r:Closed()
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
end)

try("vortex guild window", function()
    local names = { "CommunitiesFrame", "GetNumGuildMembers", "GetGuildRosterInfo", "IsInGuild", "GetGuildInfo", "C_PartyInfo" }
    local S = ns.modules.Skins
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    local shown, inGuild = true, false
    env.CommunitiesFrame = setmetatable({ IsShown = function() return shown end }, { __index = CreateFrame("Frame", nil, env.UIParent) })
    env.IsInGuild = function() return inGuild end
    env.GetGuildInfo = function() return "Vortex" end
    env.GetNumGuildMembers = function() return 3, 2 end
    local roster = { { "Ann-Realm", "GM", 0, 80, "Mage", "Dornogal", "", "", true, 0, "MAGE" },
        { "Bob-Realm", "Member", 3, 70, "Rogue", "Zone", "alt", "", true, 0, "ROGUE" },
        { "Cid-Realm", "Member", 3, 80, "Priest", "", "", "", false, 0, "PRIEST" } }
    env.GetGuildRosterInfo = function(i) return unpack(roster[i]) end
    local invited
    env.C_PartyInfo = { InviteUnit = function(n) invited = n end }
    S.db.ownGuild = true; S:SyncGuildWindow()
    local r = S.GuildReplacement
    assert(not (r.win and r.win:IsShown()), "not in a guild: Blizzard's communities window")
    inGuild = true; S:SyncGuildWindow()
    assert(r.win and r.win:IsShown() and ns.Skin:IsTucked(env.CommunitiesFrame), "ownGuild: window with Blizzard's tucked")
    local list = S.GuildRoster()
    assert(#list == 2 and list[1].short == "Ann", "online members, rank order")
    S.GuildState("sort", "level"); S.GuildState("offline", true)
    list = S.GuildRoster()
    assert(#list == 3 and list[3].name == "Cid-Realm" and list[2].name == "Bob-Realm", "offline last, level order")
    S.GuildState("search", "alt")
    assert(#S.GuildRoster() == 1, "search matches notes")
    S.GuildState("search", ""); S.GuildState("sort", "rank"); S.GuildState("offline", false)
    r:Layout()
    r.rows = nil
    r.invite.onClick()
    assert(invited == nil, "no invite without a pick")
    r.tabs.buttons.info.onClick(); r.tabs.buttons.roster.onClick()
    S.db.ownGuild = false; S:Refresh()
    assert(not r.win:IsShown() and not ns.Skin:IsTucked(env.CommunitiesFrame), "ownGuild: switch off live")
    S.db.ownGuild = true
    shown = false; r:Closed()
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
end)

try("settings quality pass", function()
    -- one tab vocabulary and order: Layout first, Appearance before Text, Behaviour last; no "Look" tabs
    local problems = {}
    for key, schema in pairs(ns.options) do
        local tabs = {}
        for _, item in ipairs(type(schema) == "table" and schema or {}) do
            if item.type == "tab" then tabs[#tabs + 1] = item.label end
        end
        local at = {}
        for i, label in ipairs(tabs) do at[label] = i end
        if at.TAB_BEHAVIOUR and at.TAB_BEHAVIOUR ~= #tabs then problems[#problems + 1] = key .. ": Behaviour not last" end
        if at.TRACKER_TAB_LAYOUT and at.TRACKER_TAB_LAYOUT ~= 1 then problems[#problems + 1] = key .. ": Layout not first" end
        if at.TAB_APPEARANCE and at.TAB_TEXT and at.TAB_APPEARANCE > at.TAB_TEXT then problems[#problems + 1] = key .. ": Text before Appearance" end
        for _, label in ipairs(tabs) do if tostring(label):find("_LOOK$") then problems[#problems + 1] = key .. ": " .. label end end
    end
    assert(#problems == 0, table.concat(problems, "; "))
    -- v4 Flow window: resizable with a floor, the size it was given (1300 x 946 at first), scale changes re-measure borders
    assert(ns.Config.RAIL_W == 264 and ns.Config.HEAD_H == 122 and ns.Config.FOOTER_H == 56, "design v3 proportions")
    assert(ns.Config.DEFAULT_W == 1300 and ns.Config.DEFAULT_H == 946, "EllesmereUI base size (T008)")
    local C = ns.Config
    local f = C:Build()
    local ft = f.footer
    -- design v4 (owner): the window scale sits with Close in the window tray; the bar ends with Reload UI and Close
    assert(ft.profileDD and ft.scale and ft.reload and ft.closeBtn and f.winTray,
        "footer: profile, Reload UI, Close; scale in the window tray")
    local w, h = f:GetSize()
    assert(w >= C.MIN_W and h >= C.MIN_H, "window under its minimum size " .. tostring(w) .. "x" .. tostring(h))
    assert(type(ns.Skin.Reapply) == "function" and type(C.SnapPosition) == "function", "pixel helpers")
    ns.Skin:Reapply(); ns.Skin:Reapply()
    -- row labels stay on one line; a row with a description may wrap its label (two lines at most, t204)
    local page = C:Show("ActionBars")
    local plain, described = 0, 0
    for _, r in ipairs(page and page.rows or {}) do
        -- setting rows only (they carry controlW); chips, headers and other builders draw their own labels
        if not r.controlW then -- skip
        elseif r.label and r.desc then
            described = described + 1
            assert(rawget(r.label, "__wrap") == true, "described row labels wrap")
        elseif r.label and not r.isDescription then
            plain = plain + 1
            assert(rawget(r.label, "__wrap") == false, "row labels do not wrap")
        end
    end
    assert(plain > 0 and described > 0, "row label wrap checked")
    C:Show("home")
    -- every module page has a preview fed by its settings
    for kind, mod in pairs({ automation = "Automation", movers = "Movers", bugs = "Bugs" }) do
        local m = ns.modules[mod]
        local stage = ns.Previews:Create(kind, CreateFrame("Frame", nil, env.UIParent), m, {})
        stage:Redraw()
        stage:Fit(300)
    end
    local mv = ns.modules.Movers
    local snap = mv.db.snap
    ns.DB:Set(mv, "snap", not snap); ns.DB:Set(mv, "snap", snap)
end)

try("action bar multi-select everywhere", function()
    local C, m = ns.Config, ns.modules.ActionBars
    local page = C:Show("ActionBars")
    local sc = page.scope
    assert(sc, "action bars have a scope")
    -- every bar row (a "@" key) takes part in multi-select: none is single any more
    for _, r in ipairs(page.rows) do
        local k = r.item.key
        if k and k:find("@", 1, true) then assert(not r.item.single, "single bar row " .. k) end
    end
    -- anchor change keeps the spot: offsets re-derived from the bar's rectangle
    local x, y = m.AnchorOffsets("TOPLEFT", 100, 300, 500, 460, 1000, 600)
    assert(x == 100 and y == -100, "TOPLEFT offsets " .. x .. "," .. y)
    x, y = m.AnchorOffsets("CENTER", 100, 300, 500, 460, 1000, 600)
    assert(x == -300 and y == 180, "CENTER offsets")
    -- layout-mode drag of one selected bar moves the others by the same amount
    sc.unit, sc.mode, sc.multi = "bar2", "multi", { bar3 = true }
    local b2, b3, b4 = m.db.bars.bar2, m.db.bars.bar3, m.db.bars.bar4
    local o = { b2.x, b2.y, b3.x, b3.y, b4.x, b4.y }
    local t = m.EditTargets()
    assert(t and #t == 2, "edit targets from the settings selection")
    m.MoveWithSelection("bar2", 10, -5)
    assert(b3.x == o[3] + 10 and b3.y == o[4] - 5 and b4.x == o[5], "selection follows the dragged bar")
    m.MoveWithSelection("bar4", 10, 0)
    assert(b3.x == o[3] + 10, "a bar outside the selection drags alone")
    b3.x, b3.y = o[3], o[4]
    -- colour groups report MIXED across the selection
    for _, r in ipairs(page.rows) do
        if r.item.type == "colors" and r.item.keys and r.item.keys[1]:find("@", 1, true) then
            assert(C.IsMixed(page, m, r.item) ~= nil, "colour mixed check runs")
        end
    end
    -- the preview draws every selected bar
    local stage = ns.Previews:Create("actionbar", CreateFrame("Frame", nil, env.UIParent), m, page)
    stage:Redraw()
    sc.mode, sc.multi = "this", {}
    C:Show("home")
end)

try("nothing takes the keyboard while it only stands there", function()
    -- (an edit box takes keys only while the cursor is in it)
    local function shown(f)
        while f do
            if rawget(f, "__shown") == false then return false end
            f = Geo.parent[f]
        end
        return true
    end
    local function takers(where)
        for _, f in ipairs(frames) do
            if rawget(f, "__keys") and rawget(f, "__type") ~= "EditBox" and owned[f] and shown(f) then
                error(where .. ": a " .. rawget(f, "__type") .. " takes every key while it is shown", 0)
            end
        end
    end
    takers("after the login")
    local C = ns.Config
    local keys = {}
    for _, m in ipairs(ns.moduleList) do keys[#keys + 1] = m.key end
    for k in pairs(C.builders or {}) do keys[#keys + 1] = k end
    for _, key in ipairs(keys) do
        local page = C:Show(key)
        for t = 1, page and page.tabList and math.max(1, #page.tabList) or 1 do
            if page.tabs and t <= #page.tabList then page.tabs.onChange(page.tabs, t) end
            takers("the settings of " .. key .. ", tab " .. t)
        end
        if page and page.tabs and #page.tabList > 1 then page.tabs.onChange(page.tabs, 1) end -- (as the next test expects it)
    end
    C:Show("home")
    local movers = ns.modules.Movers
    local hidden = movers.db.showHidden
    movers.db.showHidden = true -- (nothing counts as visible here: with this every frame gets its box)
    movers:SetUnlocked(true)
    local ok, err = pcall(takers, "Layout mode")
    movers:SetUnlocked(false)
    movers.db.showHidden = hidden
    assert(ok, err)
end)

try("the action bar's sample: a fight, and the moment of the setting in hand", function()
    local M, C, CT = ns.modules.ActionBars, ns.Config, ns.modules.CooldownText
    local db, fb = M.db, M.db.feedback
    local page = C:Show("ActionBars")
    local P = ns.Previews
    assert(page.tabList[#page.tabList].noPreview, "the tab of the extra buttons shows a bar they are not on")
    local b, icon = {}, P.Icon
    P.Icon = function(...) b[#b + 1] = icon(...); return b[#b] end
    local stage = P:Create("actionbar", CreateFrame("Frame", nil, env.UIParent), M, {})
    P.Icon = icon
    local keep = { db.cooldown.size, db.cooldown.charges, db.equippedBorder, db.qualityBorder, fb.gcd, fb.highlight, fb.unusable,
        rawget(env, "C_Item") }
    rawset(env, "C_Item", setmetatable({ GetItemQualityColor = function(q) return q / 10, 0.2, 0.9 end }, { __index = env.C_Item }))
    local sizes, borders, paint, border = {}, {}, CT.PaintCountdown, ns.Skin.SetBorderColor
    CT.PaintCountdown = function(fs, size) sizes[fs] = size end
    ns.Skin.SetBorderColor = function(self, frame, r, ...) borders[frame] = r; return border(self, frame, r, ...) end
    local function draw(touched, state)
        stage.touched, stage.states = touched, { [state or false] = true }
        stage:Redraw()
    end
    local ok, err = pcall(function()
        draw()
        assert(not b[7].look:IsShown() and not b[1].time:IsShown() and not b[7].equip:IsShown() and not b[3].shade:IsShown(),
            "at rest nothing is pressed, cooling or worn")
        -- a fight
        db.cooldown.size, db.cooldown.charges = 0, false
        draw(nil, "combat")
        assert(b[4].look:IsShown() and b[9].look:IsShown(), "a fight shows a key held down and a spell that is switched on")
        assert(b[1].time:IsShown() and b[1].time:GetText() == "12", "a spell that cools down counts in a number")
        assert(sizes[b[1].time] == CT:SizeFor(b[1]:GetWidth()), "the number is not at Cooldown Text's size")
        assert(not b[2].time:IsShown(), "a charge counts though that is switched off")
        db.cooldown.size, db.cooldown.charges = 22, true
        draw(nil, "combat")
        assert(sizes[b[1].time] == 22 and CT:BarSize(40) == 22, "the bars' own number size is not on the sample")
        assert(b[2].time:IsShown() and b[2].time:GetText() == "8", "a charge that comes back does not count")
        -- the setting in hand
        draw("cooldown.size")
        assert(b[1].time:IsShown() and b[1].shade:IsShown(), "changing the number's size shows no number")
        local art
        rawset(b[7].look, "SetAtlas", function(_, atlas) art = atlas end)
        fb.highlight = "blizzard"
        draw("feedback.highlight")
        assert(b[7].look:IsShown() and art == M.ART.highlight, "the look of a button under the pointer is not shown")
        fb.gcd = true
        draw("feedback.gcd")
        assert(b[1].shade:IsShown() and b[3].shade:IsShown() and not b[3].time:IsShown(), "the global cooldown darkens no button")
        fb.gcd = false
        draw("feedback.gcd")
        assert(b[1].shade:IsShown() and not b[3].shade:IsShown(), "the global cooldown darkens though it is switched off")
        db.equippedBorder, db.qualityBorder = true, false
        draw("equippedBorder")
        assert(b[7].equip:IsShown(), "an item you wear has no green frame")
        assert(borders[b[7]] == (M:BorderColor()), "an item wears its quality though that is switched off")
        db.equippedBorder, db.qualityBorder = false, true
        draw("qualityBorder")
        assert(not b[7].equip:IsShown(), "the green frame stays though it is switched off")
        assert(borders[b[7]] == 0.4 and borders[b[3]] == (M:BorderColor()), "an epic item does not wear its colour, or a spell does")
        -- unusable: Vortex's grey when on, the game's when off
        fb.unusable = true
        assert(M:FeedbackColor("unusable") == (ns.Theme:Color("text.muted")), "the unusable tint is not Vortex's")
        fb.unusable = false
        assert(M:FeedbackColor("unusable") == 0.4, "off, the unusable tint is not the game's")
        -- a bar of your own with nothing in its seventh slot (the owner's, 25 Dec): the last slot before it with a spell wears
        local bars = rawget(env, "C_ActionBar")
        rawset(env, "C_ActionBar", setmetatable({ GetActionBarPage = function() return 1 end,
            GetActionTexture = function(slot) return (slot <= 4 or slot == 9) and "Interface\\Icons\\Spell_Nature_Rejuvenation" or nil end,
        }, { __index = env.C_ActionBar }))
        local fine, why = pcall(function()
            draw("feedback.pushed")
            assert(b[4]:IsShown() and not b[7]:IsShown(), "the bar's own spells are not on the sample")
            assert(b[4].look:IsShown() and not b[9].look:IsShown(), "a bar with an empty seventh slot wears nothing")
        end)
        rawset(env, "C_ActionBar", bars)
        assert(fine, why)
    end)
    db.cooldown.size, db.cooldown.charges, db.equippedBorder, db.qualityBorder, fb.gcd, fb.highlight, fb.unusable = unpack(keep, 1, 7)
    rawset(env, "C_Item", keep[8])
    CT.PaintCountdown, ns.Skin.SetBorderColor = paint, border
    C:Show("home")
    assert(ok, err)
end)

try("vortex titles, sets, recipes and quest log", function()
    local S = ns.modules.Skins
    local names = { "GetNumTitles", "IsTitleKnown", "GetTitleName", "GetCurrentTitle", "SetCurrentTitle", "C_EquipmentSet",
        "ProfessionsFrame", "C_TradeSkillUI", "QuestMapFrame", "C_QuestLog", "CollapseQuestHeader" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    env.GetNumTitles = function() return 3 end
    env.IsTitleKnown = function(i) return i ~= 2 end
    env.GetTitleName = function(i) return " Title" .. i .. " " end
    env.GetCurrentTitle = function() return 3 end
    local titles = S.CharacterTitles()
    assert(#titles == 3 and titles[3].current and titles[2].name == "Title1", "known titles, trimmed, current marked")
    env.C_EquipmentSet = { GetEquipmentSetIDs = function() return { 4 } end,
        GetEquipmentSetInfo = function() return "PvP", 1, 4, true, 16, 15, 0, 1, 0 end }
    local sets = S.CharacterSets()
    assert(#sets == 1 and sets[1].equipped and sets[1].lost == 1, "equipment sets")
    -- recipe list overlay over Blizzard's recipe list
    local cp = CreateFrame("Frame", nil, env.UIParent)
    cp.RecipeList = CreateFrame("Frame", nil, cp)
    cp.RecipeList.IsVisible = function() return true end
    local picked
    cp.RecipeList.SelectRecipe = function(_, info) picked = info.recipeID end
    env.ProfessionsFrame = CreateFrame("Frame", nil, env.UIParent)
    env.ProfessionsFrame.CraftingPage = cp
    local fav
    env.C_TradeSkillUI = { GetFilteredRecipeIDs = function() return { 11, 12, 13 } end,
        GetRecipeInfo = function(id) return { recipeID = id, name = "R" .. id, categoryID = id == 13 and 2 or 1, learned = id ~= 12,
            numAvailable = id == 11 and 3 or 0, relativeDifficulty = 1 } end,
        GetCategoryInfo = function(c) return { name = "Cat" .. c } end, SetRecipeFavorite = function(id, v) fav = { id, v } end,
        GetRecipeLink = function() return "link" end }
    S.RecipeState("reset")
    local rows = S.RecipeRows()
    assert(#rows == 5 and rows[1].header and rows[2].count == 3, "recipes under category headers")
    S.RecipeState("learned", true)
    assert(#S.RecipeRows() == 4, "learned only")
    S.RecipeState("close", 1)
    assert(#S.RecipeRows() == 3, "collapsed header")
    S.RecipeState("reset")
    S.db.ownProfessions = true
    local o = S.ProfessionsOverlay
    o:Hook(); o:Sync()
    assert(o.panel and o.panel:IsShown() and ns.Skin:IsTucked(cp.RecipeList), "ownProfessions: our list over Blizzard's")
    o:Layout()
    S.db.ownProfessions = false; S:Refresh()
    assert(not o.panel:IsShown() and not ns.Skin:IsTucked(cp.RecipeList), "ownProfessions: switch off live")
    S.db.ownProfessions = true; S:Refresh()
    assert(picked == nil and fav == nil, "nothing selected without a click")
    -- quest log overlay
    local qm = CreateFrame("Frame", nil, env.UIParent)
    qm.QuestsFrame = CreateFrame("Frame", nil, qm)
    qm.QuestsFrame.IsVisible = function() return true end
    env.QuestMapFrame = qm
    local watched = {}
    env.C_QuestLog = setmetatable({ GetNumQuestLogEntries = function() return 3 end,
        GetInfo = function(i)
            if i == 1 then return { isHeader = true, title = "Zone" } end
            return { questID = 100 + i, title = "Q" .. i, level = 80, frequency = i == 3 and 1 or 0 }
        end,
        GetQuestObjectives = function(id) return { { text = id == 102 and "Kill 5" or "Find it", finished = false } } end,
        IsComplete = function(id) return id == 103 end, GetQuestWatchType = function(id) return watched[id] end,
        AddQuestWatch = function(id) watched[id] = 0 end, RemoveQuestWatch = function(id) watched[id] = nil end },
        { __index = saved.C_QuestLog })
    S.QuestLogSearch("")
    local q = S.QuestRows()
    assert(#q == 3 and q[3].complete and q[3].daily, "quests under their zone")
    S.QuestLogSearch("kill")
    q = S.QuestRows()
    assert(#q == 2 and q[2].id == 102, "search over objectives keeps the header")
    S.QuestLogSearch("nothing")
    assert(#S.QuestRows() == 0, "empty headers dropped while searching")
    S.QuestLogSearch("")
    S.db.ownQuestLog = true
    local ql = S.QuestLogOverlay
    ql:Hook(); ql:Sync()
    assert(ql.panel and ql.panel:IsShown() and ns.Skin:IsTucked(qm.QuestsFrame), "ownQuestLog: our list in the map")
    ql:Layout()
    S.db.ownQuestLog = false; S:Refresh()
    assert(not ql.panel:IsShown() and not ns.Skin:IsTucked(qm.QuestsFrame), "ownQuestLog: switch off live")
    S.db.ownQuestLog = true
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
    S:Refresh()
end)

try("open items: imbues, reward mark, gathering, uprank, threat", function()
    local UF, Q, TT, AB, DM = ns.modules.UnitFrames, ns.modules.Quests, ns.modules.Tooltip, ns.modules.ActionBars,
        ns.modules.DamageMeter
    local l = UF.ImbueList(true, 90000, 5, 1, false)
    assert(#l == 1 and l[1].slot == 16 and l[1].charges == 5, "main hand imbue")
    assert(#UF.ImbueList(true, 1, 0, 1, true, 2, 0) == 2, "both weapons")
    if UF.UpdateImbues then UF:UpdateImbues() end
    -- reward value marker: the dearest choice
    local saved = {}
    for _, n in ipairs({ "GetNumQuestChoices", "GetQuestItemLink", "GetQuestItemInfo", "QuestInfoRewardsFrame" }) do
        saved[n] = rawget(env, n)
    end
    local prices = { 50, 400, 120 }
    env.GetNumQuestChoices = function() return 3 end
    env.GetQuestItemLink = function(_, i) return "item:" .. i end
    env.GetQuestItemInfo = function() return "x", 1, 1 end
    local CI = env.C_Item
    local oldInfo = CI.GetItemInfo
    CI.GetItemInfo = function(link) local i = tonumber(link:match("%d+")); return "x", link, 1, 1, 1, "", "", 1, "", 1, prices[i] end
    assert(Q.BestVendorReward(3) == 2, "dearest reward")
    local buttons = {}
    for i = 1, 3 do buttons[i] = CreateFrame("Button", nil, env.UIParent) end
    env.QuestInfoRewardsFrame = { RewardButtons = buttons }
    Q.db.rewardMark = true
    assert(Q:MarkReward() == buttons[2], "coin on the dearest reward")
    Q.db.rewardMark = false
    assert(Q:MarkReward() == nil, "marker off live")
    Q.db.rewardMark = true
    CI.GetItemInfo = oldInfo
    for n, v in pairs(saved) do rawset(env, n, v) end
    -- gathering skill line
    local skills = { { name = "Mining", rank = 120, max = 150 } }
    local line, ok = TT.GatherLine("Requires Mining 125", skills)
    assert(line and ok == false, "short of the node's skill")
    line, ok = TT.GatherLine("Requires Mining 100", skills)
    assert(line and ok, "can gather")
    assert(TT.GatherLine("Requires Herbalism 1", skills) == nil, "not your skill")
    -- uprank: slots with an older rank of the same spell
    local names = { [10] = "Fireball", [11] = "Fireball", [20] = "Frostbolt" }
    local bars = { [1] = { "spell", 10 }, [2] = { "spell", 20 }, [3] = { "item", 10 }, [4] = { "spell", 11 } }
    local slots = AB.UprankSlots(11, function(id) return names[id] end,
        function(slot) local a = bars[slot]; if a then return a[1], a[2] end end, 10)
    assert(#slots == 1 and slots[1] == 1, "only the old rank's slot")
    -- threat rows: sorted, secret skipped
    local data = { player = { false, 1, 60 }, party1 = { true, 3, 100 }, party2 = { false, 0, 20 } }
    local rows = DM.ThreatRows({ "player", "party1", "party2" }, function(u) local d = data[u]; return d[1], d[2], d[3] end,
        function(u) return u end, function() return "WARRIOR" end)
    assert(#rows == 3 and rows[1].name == "party1" and rows[1].tank and rows[3].pct == 20, "threat sorted")
    if DM.UpdateThreat then DM:UpdateThreat() end
end)

try("flight timer: learned and estimated routes, take-off to landing", function()
    local Q = ns.modules.Quality
    local st = { times = {} }
    assert(Q.FlightKey(5, 7) == "5>7" and Q.FlightKey(nil, 7) == nil, "route key from node IDs")
    local t, exact = Q.FlightEstimate(st, "5>7", 3200)
    assert(t == 100 and not exact, "estimate from length at the default speed")
    assert(Q.FlightEstimate(st, "5>7", nil) == nil, "no length, no time")
    assert(not Q.FlightLearn(st, "5>7", 3, 3200), "a cancelled take-off is not learned")
    assert(Q.FlightLearn(st, "5>7", 80, 3200) and st.times["5>7"] == 80 and st.speed > 32, "landed flight learned")
    t, exact = Q.FlightEstimate(st, "5>7", 3200)
    assert(t == 80 and exact, "learned time wins")
    assert(Q.FlightTimeText(80, true, 20) == "1:00" and Q.FlightTimeText(80, false, 0) == "~1:20", "time left")
    assert(Q.FlightTimeText(nil, false, 42) == "+0:42", "elapsed when unknown")
    -- a whole flight with a stub taxi map: two hops of 1000 and 600 yards
    local names = { "GetTaxiMapID", "C_TaxiMap", "GetNumRoutes", "TaxiGetNodeSlot", "TaxiNodeName", "UnitOnTaxi", "GetTime",
        "C_Timer", "C_Map", "CreateVector2D" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    local now, onTaxi = 100, false
    local pos = { [1] = { 0, 0 }, [2] = { 1000, 0 }, [3] = { 1000, 600 } }
    env.GetTaxiMapID = function() return 1414 end
    env.C_TaxiMap = { GetAllTaxiNodes = function() return {
        { nodeID = 11, slotIndex = 1, name = "Home", state = env.Enum.FlightPathState.Current, position = { slot = 1 } },
        { nodeID = 12, slotIndex = 2, name = "Middle", state = 1, position = { slot = 2 } },
        { nodeID = 13, slotIndex = 3, name = "Far Post", state = 1, position = { slot = 3 } } } end }
    env.GetNumRoutes = function() return 2 end
    env.TaxiGetNodeSlot = function(_, hop, from) return from and hop or hop + 1 end
    env.TaxiNodeName = function() return "?" end
    env.C_Map = setmetatable({ GetWorldPosFromMapPos = function(_, p)
        local xy = pos[p.slot]
        return 1, { GetXY = function() return xy[1], xy[2] end }
    end }, { __index = saved.C_Map })
    env.UnitOnTaxi = function() return onTaxi end
    env.GetTime = function() return now end
    env.C_Timer = setmetatable({ After = function(_, fn) fn() end }, { __index = saved.C_Timer })
    Q.db.flight.enabled = true
    if Q.ForgetFlights then Q:ForgetFlights() end
    local route = Q:FlightRoute(3)
    assert(route.key == "11>13" and route.name == "Far Post" and math.abs(route.yards - 1600) < 0.01, "route from the map")
    onTaxi = false
    Q.FlightPicked(3)
    assert(not Q:FlightActive(), "not under way before the taxi starts")
    onTaxi = true
    Q.FlightControl()
    local f = Q:FlightActive()
    assert(f and f.name == "Far Post" and Q.FlightBar():IsShown(), "bar up at take-off")
    assert(Q:FlightLastName() == "Far Post", "last destination kept for the preview")
    now = 160; onTaxi = false
    Q.FlightControl()
    assert(not Q:FlightActive() and not Q.FlightBar():IsShown(), "bar down on landing")
    assert(Q:FlightCount() == 1 and Q.global.flight.times["11>13"] == 60, "landed time learned")
    -- early landing is not learned
    onTaxi = true; now = 200
    Q.FlightPicked(2); Q.FlightControl()
    Q:FlightActive().early = true
    now = 205; onTaxi = false; Q.FlightControl()
    assert(Q.global.flight.times["11>12"] == nil, "early landing not learned")
    Q.db.flight.enabled = false; Q:ApplyFlight()
    assert(not Q.FlightBar():IsShown(), "switch off live")
    Q.db.flight.enabled = true
    Q:ForgetFlights()
    assert(Q:FlightCount() == 0, "forget clears")
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
end)

try("auto summon pet: choice, blockers, put away by you", function()
    local A = ns.modules.Automation
    local yes = function() return true end
    local how, arg = A.PetChoice("last", "BattlePet-1", yes, true)
    assert(how == "guid" and arg == "BattlePet-1", "last pet when it can be summoned")
    how, arg = A.PetChoice("last", "BattlePet-1", function() return false end, false)
    assert(how == "random" and arg == false, "any random pet when the last one is gone and no favourites")
    assert(select(2, A.PetChoice("favorite", nil, yes, true)) == true, "random favourite")
    local names = { "C_PetJournal", "InCombatLockdown", "UnitAffectingCombat", "UnitIsDeadOrGhost", "IsMounted", "IsFlying",
        "UnitOnTaxi", "UnitInVehicle", "IsStealthed", "IsInInstance", "UnitCastingInfo", "UnitChannelInfo", "C_PetBattles", "C_Timer" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    local out, calls, mounted, inside = nil, {}, false, false
    env.C_PetJournal = {
        GetSummonedPetGUID = function() return out end,
        PetIsSummonable = function() return true end,
        HasFavoritePets = function() return true end,
        SummonPetByGUID = function(g) calls[#calls + 1] = "g:" .. g; if out == g then out = nil else out = g end end,
        SummonRandomPet = function(fav) calls[#calls + 1] = "r:" .. tostring(fav); out = "BattlePet-9" end,
    }
    local no = function() return false end
    env.InCombatLockdown, env.UnitAffectingCombat, env.UnitIsDeadOrGhost, env.IsFlying = no, no, no, no
    env.UnitOnTaxi, env.UnitInVehicle, env.IsStealthed = no, no, no
    env.IsMounted = function() return mounted end
    env.IsInInstance = function() return inside, inside and "party" or "none" end
    env.UnitCastingInfo = function() return nil end
    env.UnitChannelInfo = function() return nil end
    env.C_PetBattles = { IsInBattle = no }
    env.C_Timer = setmetatable({ After = function(_, fn) fn() end }, { __index = saved.C_Timer })
    A.db.petSummon, A.db.petMode = true, "favorite"
    A.petHooked = nil
    A:SetupPetSummon()
    A.global.pets = {}
    assert(A.PetBlocked() == nil, "free to summon")
    mounted = true
    assert(A.PetBlocked() == "moving" and not A:SummonPet(), "never while mounted")
    mounted, inside = false, true
    assert(A.PetBlocked() == "instance", "never in a dungeon")
    inside = false
    assert(A:SummonPet() and calls[1] == "r:true", "random favourite summoned")
    A.PetChanged()
    assert(not A:SummonPet() and #calls == 1, "nothing while a pet is out")
    -- you put it away through the journal: it stays away
    env.C_PetJournal.SummonPetByGUID("BattlePet-9")
    assert(not A:SummonPet() and #calls == 2, "a pet you put away stays away")
    -- you summon one again: remembered as the last pet, and auto summon works again
    env.C_PetJournal.SummonPetByGUID("BattlePet-4")
    A.PetChanged()
    out = nil
    A.db.petMode = "last"
    assert(A:SummonPet() and calls[#calls] == "g:BattlePet-4", "last pet back after it was taken")
    A.db.petSummon, A.db.petMode = false, "favorite"
    out = nil
    assert(not A:SummonPet(), "switch off live")
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
end)

try("loot feed: localized loot lines, stacking, money, currencies, expiry", function()
    local Q = ns.modules.Quality
    local p = Q.LootPattern("You receive loot: %sx%d.")
    local list = { p, Q.LootPattern("You receive loot: %s.") }
    local link, n = Q.LootParse("You receive loot: |cff1eff00|Hitem:2589::|h[Linen Cloth]|h|rx3.", list)
    assert(link == "|cff1eff00|Hitem:2589::|h[Linen Cloth]|h|r" and n == 3, "multiple count from the client format")
    link, n = Q.LootParse("You receive loot: |Hitem:6948::|h[Hearthstone]|h.", list)
    assert(link and link:find("item:6948") and n == 1, "single item")
    assert(Q.LootParse("Bob receives loot: [Thing].", list) == nil, "other players' loot ignored")
    local feed = {}
    Q.LootFeedAdd(feed, { key = "i1", count = 2 }, 10, 3)
    Q.LootFeedAdd(feed, { key = "i2", count = 1 }, 11, 3)
    Q.LootFeedAdd(feed, { key = "i1", count = 3 }, 12, 3)
    assert(#feed == 2 and feed[1].key == "i1" and feed[1].count == 5 and feed[1].at == 12, "same item adds to its card, moves up")
    for i = 3, 6 do Q.LootFeedAdd(feed, { key = "i" .. i, count = 1 }, 12 + i, 3) end
    assert(#feed == 3 and feed[1].key == "i6", "capped at the row count, oldest dropped")
    -- live: chat lines, money and currency into the stack, then expiry
    local names = { "GetMoney", "GetTime", "C_CurrencyInfo", "LOOT_ITEM_SELF", "LOOT_ITEM_SELF_MULTIPLE" }
    local saved = {}
    for _, k in ipairs(names) do saved[k] = rawget(env, k) end
    local cash, now = 1000, 50
    env.GetMoney = function() return cash end
    env.GetTime = function() return now end
    env.LOOT_ITEM_SELF, env.LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %s.", "You receive loot: %sx%d."
    env.C_CurrencyInfo = setmetatable({ GetCoinIcon = function() return 133784 end, GetCoinTextureString = function(v) return v .. "c" end,
        GetCurrencyInfo = function(id) return { name = "Valorstones", iconFileID = 5868902, quality = 2, quantity = 40 } end },
        { __index = saved.C_CurrencyInfo })
    Q.db.feed.enabled = true
    Q:LootFeedClear()
    Q.LootFeedMoney() -- first reading
    cash = 1500
    Q.LootFeedMoney()
    local cards = Q:LootFeedCards()
    assert(#cards == 1 and cards[1].key == "money" and cards[1].amount == 500, "money gain")
    Q.LootFeedCurrency(3008, 5)
    assert(#cards == 2 and cards[1].name == "Valorstones" and cards[1].count == 5, "currency gain")
    Q.LootFeedCurrency(3008, -5)
    assert(#cards == 2, "a spent currency is not a gain")
    Q.LootFeedChat("You receive loot: |Hitem:6948::|h[Hearthstone]|h.")
    assert(#cards == 3 and cards[1].link and cards[1].count == 1, "item line read")
    Q.db.feed.items = false
    Q.LootFeedChat("You receive loot: |Hitem:6948::|h[Hearthstone]|h.")
    assert(#cards == 3, "items switch")
    Q.db.feed.items = true
    now = 50 + Q.db.feed.duration + 1
    Q:LootFeedTick()
    assert(#cards == 0, "cards leave after their time")
    assert(#Q:LootFeedSample() >= 1, "preview keeps the last real gains")
    Q.db.feed.enabled = false; Q:ApplyLootFeed()
    for _, k in ipairs(names) do rawset(env, k, saved[k]) end
end)

try("zone levels on continent maps", function()
    local MM = ns.modules.Minimap
    assert(MM.ZoneLevelText(10, 20) == "10-20" and MM.ZoneLevelText(60, 60) == "60" and MM.ZoneLevelText(0, 0) == nil, "range text")
    local names = { "C_Map", "WorldMapFrame", "GetQuestDifficultyColor" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    local continent = env.Enum.UIMapType.Continent
    env.C_Map = setmetatable({
        GetMapInfo = function(id) return { mapType = id == 1415 and continent or "zone" } end,
        GetMapChildrenInfo = function() return { { mapID = 1429, name = "Elwynn Forest" }, { mapID = 1, name = "No levels" } } end,
        GetMapLevels = function(id) if id == 1429 then return 1, 10 end return 0, 0 end,
        GetMapRectOnMap = function() return 0.4, 0.5, 0.6, 0.8 end,
    }, { __index = saved.C_Map })
    local list = MM:ZoneLevelList(1415)
    assert(#list == 1 and list[1].text == "1-10" and math.abs(list[1].x - 0.45) < 1e-6 and math.abs(list[1].y - 0.7) < 1e-6,
        "zones with levels at their middle")
    assert(#MM:ZoneLevelList(1429) == 0, "only on continent maps")
    local canvas = CreateFrame("Frame", nil, env.UIParent)
    canvas:SetSize(1000, 700)
    env.WorldMapFrame = setmetatable({ GetCanvas = function() return canvas end, IsShown = function() return true end,
        GetCanvasScale = function() return 2 end, GetMapID = function() return 1415 end }, { __index = canvas })
    env.GetQuestDifficultyColor = function() return { r = 0.25, g = 0.75, b = 0.25 } end
    MM.db.zoneLevels = true
    MM:DrawZoneLevels()
    local l = MM:ZoneLevelLabels()[1]
    assert(l and l:IsShown() and not MM:ZoneLevelLabels()[2], "one label per zone with levels")
    MM.db.zoneLevels = false
    MM:DrawZoneLevels()
    assert(not l:IsShown(), "switch off live")
    MM.db.zoneLevels = true
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
end)

try("audit: live switches and idle timers", function()
    local S, TT, DT = ns.modules.Skins, ns.modules.Tooltip, ns.modules.DataTexts
    -- title / close / tabs restyle every dressed window live
    local f = CreateFrame("Frame", nil, env.UIParent)
    S.SkinWindow(f)
    assert(S.IsWindowOn(f), "window dressed")
    S.db.titleStyle = "minimal"
    S:OnSettingChanged("titleStyle")
    assert(S.IsWindowOn(f), "redressed with the new title style")
    S.db.titleStyle = "vortex"
    S:OnSettingChanged("titleStyle")
    S.UnskinWindow(f)
    -- tooltip fonts off and on, live
    TT.db.fonts = false; TT:Refresh()
    TT.db.fonts = true; TT:Refresh()
    -- the data text fader only runs with "Mouseover only" on
    if DT.SyncFader then
        DT.db.mouseover = false
        assert(DT:SyncFader() == false, "fader idle when off")
    end
end)

try("forever extras: stats, fishing, junk", function()
    local S, A = ns.modules.Skins, ns.modules.Automation
    assert(#S.ForeverStats() >= 6, "simplified stats rows")
    local cv = A.FishingCVars(true)
    assert(cv.Sound_SFXVolume == "1" and cv.Sound_MusicVolume == "0" and cv.autoLootDefault == "1", "fishing cvars")
    assert(A.FishingCVars(false).Sound_MusicVolume == nil, "music kept when not quiet")
    assert(A.IsFishingSpell(5, function() return "Fishing" end, "Fishing"), "the fishing channel by name")
    assert(not A.IsFishingSpell(5, function() return "Frostbolt" end, "Fishing"), "other channels ignored")
    -- start / restore round trip
    local store = { Sound_SFXVolume = "0.3", Sound_MusicVolume = "0.5", Sound_AmbienceVolume = "0.4", autoLootDefault = "0" }
    local CV = env.C_CVar
    local og, os_ = CV.GetCVar, CV.SetCVar
    CV.GetCVar = function(k) return store[k] end
    CV.SetCVar = function(k, v) store[k] = v end
    A.db.fishing, A.db.fishingQuiet = true, true
    A.global.fishingSaved = nil
    A:StartFishing()
    assert(store.Sound_SFXVolume == "1" and store.Sound_MusicVolume == "0", "boosted")
    A.RestoreFishing()
    assert(store.Sound_SFXVolume == "0.3" and store.autoLootDefault == "0", "restored")
    CV.GetCVar, CV.SetCVar = og, os_
    -- junk list: greys only, dearest first
    local CC = env.C_Container
    local ons = CC.GetContainerNumSlots
    CC.GetContainerNumSlots = function(bag) return bag == 0 and 3 or 0 end
    local bag = { { quality = 0, hyperlink = "a", stackCount = 2, iconFileID = 1 }, { quality = 1, hyperlink = "b" },
                  { quality = 0, hyperlink = "c", stackCount = 1, iconFileID = 2 } }
    local items, total = A.JunkItems(function(_, slot) return bag[slot] end,
        function(link) return link == "a" and 5 or 30 end)
    CC.GetContainerNumSlots = ons
    assert(#items == 2 and items[1].link == "c" and total == 40, "junk sorted and totalled")
    A:ShowJunk()
end)

try("reload rows: live skin switches and the reload button", function()
    local DM, TT, UF, C = ns.modules.DamageMeter, ns.modules.Tooltip, ns.modules.UnitFrames, ns.Config
    DM.db.skin = false; DM:Refresh()
    DM.db.skin = true; DM:Refresh()
    TT.db.healthBar = false; TT:Refresh()
    TT.db.healthBar = true; TT:Refresh()
    UF.db.texture = false; UF.db.fonts = false; UF:Refresh()
    UF.db.texture = true; UF.db.fonts = true; UF:Refresh()
    -- a reload row's badge turns into a "Reload needed" button once changed
    local page = C:Show("ActionBars")
    local row
    for _, r in ipairs(page.rows) do if r.item.reload and r.ArmReload then row = r; break end end
    assert(row, "a reload row with a badge")
    row:ArmReload()
    assert(row.reloadArmed, "badge armed as a reload button")
    C:Show("home")
end)

try("calendar: edit your own event", function()
    local S = ns.modules.Skins
    local types = { { value = 1 }, { value = 3 } }
    local title, desc, hour, minute, ti = S.CalendarFormFrom({ title = "Raid", description = "MC", eventType = 3,
        time = { hour = 19, minute = 30 } }, types)
    assert(title == "Raid" and desc == "MC" and hour == 19 and minute == 30 and ti == 2, "form from the open event")
    assert(select(3, S.CalendarFormFrom(nil, types)) == 20, "defaults without an event")
end)

try("traveler's log rows", function()
    local S = ns.modules.Skins
    local saved = rawget(env, "C_PerksActivities")
    env.C_PerksActivities = { GetPerksActivitiesInfo = function() return { activities = {
        { ID = 1, activityName = "B", completed = true, thresholdContributionAmount = 50 },
        { ID = 2, activityName = "A", tracked = true, thresholdContributionAmount = 100,
          requirementsList = { { requirementText = "0/5" } } },
        { ID = 3, activityName = "C" } } } end }
    local log = S.TravelersLog()
    assert(#log == 3 and log[1].id == 2 and log[1].req == "0/5" and log[3].done, "tracked first, done last")
    rawset(env, "C_PerksActivities", saved)
end)

try("icon picker", function()
    local W = ns.Widgets
    W.ResetIconList()
    local list = W.IconList(function(t) t[#t + 1] = 11; t[#t + 1] = 12 end, function(t) t[#t + 1] = 13 end)
    assert(#list == 3, "macro and item icons")
    local got
    local p = W:IconPicker()
    p:Open(12, function(v) got = v end)
    assert(p.list[1] == 12 and #p.list == 3, "current icon first, no duplicate")
    p.cells[2]:GetScript("OnClick")(p.cells[2])
    assert(got == 11, "a click picks the icon")
    W.ResetIconList()
end)

-- emblem effects: it turns and a glow breathes, no OnUpdate, off in combat and with the switch
try("emblem effects", function()
    local FX, gen = ns.EmblemFX, ns.modules.General
    local host = CreateFrame("Frame", nil, UIParent); host:Show()
    local tex = host:CreateTexture()
    local f = FX:Attach(tex, 64)
    assert(f and f.glow and f.turn and f.pulse, "effects not built")
    assert(FX:Attach(tex, 64) == f, "attached twice")
    assert(not f:GetScript("OnUpdate"), "effects must not use OnUpdate")
    local real = env.InCombatLockdown
    env.InCombatLockdown = function() return true end
    FX:UpdateAll(); assert(not f.glow:IsShown(), "glow shown in combat")
    env.InCombatLockdown = real
    FX:UpdateAll()
    ns.DB:Set(gen, "theme.emblemFX", false); ns.Theme:Apply(gen.db.theme); FX:UpdateAll()
    assert(not f.glow:IsShown(), "switch off did not hide the glow")
    ns.DB:Set(gen, "theme.emblemFX", true); ns.Theme:Apply(gen.db.theme)
end)
-- share strings v2: header, checksum, short code, setting-level changes, merge vs replace
try("share strings v2", function()
    local P, np = ns.Profiles, ns.modules.NamePlates
    local text, code = P:Export(nil, { title = "My look", author = "Tester" })
    assert(text:sub(1, 6) == "!VUI2!" and code:match("^PX%-%w%w%w%w%-%w%w%w%w$"), "v2 prefix and short code")
    local payload = assert(P:Decode(text))
    assert(payload.title == "My look" and payload.author == "Tester" and payload.code == code and payload.flavor == ns.flavor,
        "header lost")
    assert(P.ShortCode({ modules = { A = { x = 1, y = "z" } } }) == "PX-N8HG-AY94", "short code must match the website")
    payload.sum = payload.sum + 1
    local bad, err = P:Decode(text); payload.sum = payload.sum - 1
    assert(not bad and err == "IMPORT_ERR_CORRUPT", "a wrong checksum must be refused")
    local old = np.db.health.size
    local foreign = { schema = ns.C.SCHEMA, v = 2, profile = { modules = { NamePlates = { health = { size = old + 3 } } } } }
    local list, total = P:Changes(foreign, "NamePlates")
    assert(total == 1 and list[1].path == "health.size" and list[1].theirs == old + 3, "changes list")
    local keepTex = np.db.health.texture
    assert(P:Apply(foreign, nil, "merge") == 1 and np.db.health.size == old + 3 and np.db.health.texture == keepTex,
        "merge must keep the settings the string does not mention")
    ns.DB:Set(np, "health.size", old)
end)
-- group and raid frames stay on screen and can show group numbers (t213 #19)
try("group frames clamp and group numbers", function()
    local gf = ns.modules.GroupFrames
    if not (gf and gf.holders and gf.holders.raid and gf:IsEnabled()) then return end
    local clamped = {}
    for key, h in pairs(gf.holders) do
        rawset(h, "SetClampedToScreen", function(_, on) clamped[key] = on end)
    end
    local ok, err = pcall(function()
        gf:Layout()
        assert(clamped.raid and clamped.party, "group holders are not clamped to the screen")
        assert(gf:Profile("raid").groupLabels == true, "group numbers are not on by default")
        -- solo, "Group 1" to "Group 8" floated on screen with no frames under them (in game, 5 Dec)
        assert(gf.GroupLabelsShown() == 0, "group labels show while not in a raid")
        rawset(env, "IsInRaid", function() return true end)
        rawset(env, "GetNumGroupMembers", function() return 7 end)
        rawset(env, "GetRaidRosterInfo", function(i) return "P" .. i, 0, i <= 5 and 1 or 2 end)
        gf:Layout()
        local n = gf.GroupLabelsShown()
        rawset(env, "IsInRaid", nil); rawset(env, "GetNumGroupMembers", nil); rawset(env, "GetRaidRosterInfo", nil)
        gf:Layout()
        assert(n == 2, "a raid in groups 1 and 2 shows " .. n .. " group labels")
    end)
    print("  group frames: holders clamped, group numbers on")
    for _, h in pairs(gf.holders) do rawset(h, "SetClampedToScreen", nil) end
    assert(ok, err)
end)

-- talent node borders carry the node's state in their colour (green, grey, red, yellow): never tinted (6 Dec audit)
try("talent node borders keep their own colours", function()
    local sk = ns.modules.Skins
    local tinted
    local button = { StateBorder = { SetVertexColor = function(_, r) tinted = r end },
        nodeInfo = { activeRank = 1 } }
    sk.TalentRing(button, true)
    assert(tinted == nil, "talent node border tinted")
end)

-- saved frame spots are placed again after Blizzard's Edit Mode layout pass on login / reload (t213 #23)
try("positions survive a reload", function()
    local mv = ns.modules.Movers
    assert(mv, "no movers")
    local events, On = {}, ns.Events.On
    ns.Events.On = function(self, ev, owner, ...) if owner == mv then events[ev] = true end; return On(self, ev, owner, ...) end
    local ok, err = pcall(mv.OnEnable, mv)
    ns.Events.On = On
    assert(ok, err)
    assert(events.EDIT_MODE_LAYOUTS_UPDATED and events.PLAYER_ENTERING_WORLD, "movers do not re-place after Edit Mode")
end)

-- the settings window always draws Vortex glyphs; no switch to stock game icons (t213 #16)
try("vortex icons only", function()
    ns.DB.sv.global.icons = "game"
    ns.Icons:SetSource("game")
    assert(ns.Icons:Source() == "vortex" and not ns.Icons.game, "game icons still selectable")
    assert(ns.DB.sv.global.icons == nil, "saved game icon choice not cleared")
end)

-- the bug viewer's Upload says what happens (t213 #15)
try("bug upload says what happens", function()
    local L = ns.L
    assert(L.BUGS_UPLOAD_OFF and L.BUGS_UPLOAD_QUEUED and L.BUGS_UPLOAD_QUEUED:format(2):find("2"), "upload texts missing")
end)

-- boxes, dialogs and groups get a code border even when they ask for a picture frame (t213 #4); no tooltip art (#12)
try("code borders on every panel", function()
    local f = CreateFrame("Frame")
    local made, CT = 0, f.CreateTexture
    rawset(f, "CreateTexture", function(self, ...) made = made + 1; return CT(self, ...) end)
    ns.Skin:Panel(f, "raised", { art = "card", round = 0 })
    assert(made == 5, "panel with art = card made " .. made .. " textures, want fill + 4 border sides")
    assert(not (ns.Art and ns.Art.DressTooltip), "tooltip picture panel still present")
end)

-- the micro menu and bag bar are skinned again after Blizzard's own layout passes (lost after /reload, t213 #3)
try("micro menu skin survives a reload", function()
    local sk = ns.modules.Skins
    assert(sk and sk.SkinMicroMenu, "no micro menu skin")
    local events, On = {}, ns.Events.On
    ns.Events.On = function(self, ev, ...) events[ev] = true; return On(self, ev, ...) end
    local was = sk._microPEW
    sk._microPEW = nil
    local ok, err = pcall(sk.SkinMicroMenu, sk)
    ns.Events.On = On
    sk._microPEW = was or sk._microPEW
    assert(ok, err)
    assert(events.EDIT_MODE_LAYOUTS_UPDATED and events.PLAYER_ENTERING_WORLD, "micro menu not skinned again after layout")
end)

-- dragging an action shows empty slots by the secure snippet only; the slot change mid-drag does not relayout (t213 #2)
try("action bars drag grid", function()
    local ab = ns.modules.ActionBars
    local B = ab and ab.BarsEngine
    assert(B and B.Grid, "no drag grid")
    local seen, list = {}, {}
    for _, def in ipairs(ab.BARS) do
        local h = ab.GetHeader(def.key)
        if h and def.kind == nil and not ab.db.bars[def.key].showEmpty then
            list[#list + 1] = h
            rawset(h, "SetAttribute", function(_, k, v) if k == "pb-grid" then seen[h] = v end end)
        end
    end
    local ok, err = pcall(function()
        B.Grid(true)
        for _, h in ipairs(list) do assert(seen[h] == true, "drag grid not on") end
        B.Grid(false)
        for _, h in ipairs(list) do assert(seen[h] == false, "drag grid not off") end
    end)
    for _, h in ipairs(list) do rawset(h, "SetAttribute", nil) end
    assert(ok, err)
end)

-- the AFK preview closes on a mouse move or a click and has no OnUpdate (t213 #14)
try("AFK preview exits with the mouse", function()
    local afk = ns.modules.AFK
    if not afk then return end
    local tick, cx = nil, 0
    local oldT, oldC = rawget(env, "C_Timer"), rawget(env, "GetCursorPosition")
    rawset(env, "C_Timer", setmetatable({ NewTicker = function(_, fn) tick = fn; return { Cancel = function() end } end },
        { __index = oldT }))
    rawset(env, "GetCursorPosition", function() return cx, 0 end)
    local ok, err = pcall(function()
        afk:Show(true)
        local f = afk.frame
        assert(f and tick, "AFK preview did not start its ticker")
        assert(not f:GetScript("OnUpdate"), "AFK screen uses OnUpdate")
        f:Show(); tick()
        assert(f:IsShown(), "AFK preview closed without a mouse move")
        cx = 50; tick()
        assert(not f:IsShown(), "AFK preview did not close on a mouse move")
        afk:Show(true); f:Show()
        f:GetScript("OnMouseDown")(f)
        assert(not f:IsShown(), "AFK preview did not close on a click")
        -- the real one (24 Dec, Retail: it lay over the settings and Layout mode): a key or the mouse, and it is on its way out once
        local fades, anim = 0, ns.Anim.FadeOut
        ns.Anim.FadeOut = function(_, frame) fades = fades + 1; frame:Hide() end
        afk:Show(); f:Show()
        f:GetScript("OnKeyDown")(f, "ENTER")
        assert(not f:IsShown() and fades == 1, "the AFK screen stays when a key is pressed")
        cx = 0; afk:Show(); f:Show()
        cx = 80; tick(); f:Show(); tick()
        ns.Anim.FadeOut = anim
        assert(fades == 2, "the mouse moved and the AFK screen went " .. (fades - 1) .. " times")
    end)
    rawset(env, "C_Timer", oldT); rawset(env, "GetCursorPosition", oldC)
    assert(ok, err)
end)

-- drag the live preview: every module page with a preview gets resize / move grips that drive its own range rows
try("preview drag: an icon hangs on the nearest point", function()
    local C, D, m = ns.Config, ns.PreviewDrag, ns.modules.GroupFrames
    local function at(left, bottom) return ("%s %g %g"):format(D.Nearest(120, 46, 14, 14, left, bottom)) end
    assert(at(0, 32) == "TOPLEFT 0 0" and at(106, 0) == "BOTTOMRIGHT 0 0" and at(53, 16) == "CENTER 0 0" and at(100, 20) == "RIGHT -6 4", at(100, 20))
    local ways = {}
    for i, w in ipairs({ { "LEFT", "LEFT", -24, 0 }, { "RIGHT", "LEFT", -24, 0 }, { "LEFT", "LEFT", 3, 0 }, { "LEFT", "RIGHT", 24, 0 },
        { "LEFT", "TOP", 0, 4 }, { "DOWN", "TOPLEFT", 0, 5 }, { "UP", "TOPLEFT", 0, 0 } }) do ways[i] = D.Way(unpack(w)) end
    assert(table.concat(ways, " ") == "LEFT LEFT RIGHT RIGHT LEFT UP DOWN", "a line grows over the bar, or over the edge: " .. table.concat(ways, " "))
    -- the indicator's settings are in a cog; its sample is drawn at twice its size
    local page, ind = C:Show("GroupFrames"), m:Profile("party").indicators[1]
    local was, timer = ns.Util.DeepCopy(ind), rawget(env, "C_Timer")
    rawset(env, "C_Timer", setmetatable({ NewTicker = function() return { Cancel = function() end } end }, { __index = timer }))
    local function box(l, b, w, h, scale)
        return { GetLeft = function() return l end, GetBottom = function() return b end, GetWidth = function() return w end,
            GetHeight = function() return h end, GetEffectiveScale = function() return scale end }
    end
    local ok, err = pcall(function()
        ind.kind, ind.point, ind.grow, ind.x, ind.y, ind.size = "spells", "TOPRIGHT", "LEFT", 0, 0, 14
        local icon = box(305, 131, 14, 14, 2) -- one unit inside the corner of a health bar at 200, 100
        local hot = { on = box(200, 100, 120, 46, 2), part = icon, first = icon, inset = 1 }
        local drag = assert(D:Begin(page, m, box(0, 0, 14, 14, 1), "move", "profiles.@.indicators.1.", hot), "it cannot be dragged")
        local function is() return ("%s %d %d %s"):format(ind.point, ind.x, ind.y, ind.grow) end
        drag.Move(-10, 0)
        assert(is() == "TOPRIGHT -5 0 LEFT", "it does not keep up with the pointer: " .. is())
        drag.Move(-208, 0)
        assert(is() == "TOPLEFT 0 0 RIGHT", "it should hang on the other corner and grow into the bar: " .. is())
        drag.Move(-104, -31)
        assert(is() == "CENTER 0 0 RIGHT", is())
        drag.Move(-250, -31)
        assert(is() == "LEFT -21 0 LEFT", "beside the bar it should grow away from it: " .. is())
        D:Stop()
        drag = assert(D:Begin(page, m, box(0, 0, 14, 14, 1), "size", "profiles.@.indicators.1.", hot))
        drag.Move(8, -8)
        assert(ind.size == 18, "the corner does not size it: " .. ind.size)
        D:Stop()
        assert(D.WheelSize(page, m, "profiles.@.indicators.1.size", 1) and ind.size == 19, "nor does the wheel")
    end)
    D:Stop()
    rawset(env, "C_Timer", timer)
    m:Profile("party").indicators[1] = was
    m.ResetSpots()
    assert(ok, err)
end)
try("preview drag: a text goes where it is dropped", function()
    local C, D, m = ns.Config, ns.PreviewDrag, ns.modules.UnitFrames
    assert(D.PlaceOf("units.@.tags.health") == "units.@.health." and D.PlaceOf("units.@.width") == "units.@.", "where a part keeps its place")
    assert(D.PlaceOf("styles.@.nameTag", { "styles.@.nameTag", "styles.@.name.size", "styles.@.name.x" }) == "styles.@.name.", "by its quick bar")
    assert(D.PlaceOf("units.@.auras.debuffs").y == "units.@.auras.debuffY", "debuffs have a place of their own")
    local page = C:Show("UnitFrames")
    page:SelectUnit("player")
    local u, timer = m.db.units.player, rawget(env, "C_Timer")
    local was = ns.Util.DeepCopy(u)
    rawset(env, "C_Timer", setmetatable({ NewTicker = function() return { Cancel = function() end } end }, { __index = timer }))
    local function box(l, b, w, h)
        return { GetLeft = function() return l end, GetBottom = function() return b end, GetWidth = function() return w end,
            GetHeight = function() return h end, GetEffectiveScale = function() return 1 end }
    end
    local ok, err = pcall(function()
        u.health.anchor, u.health.x, u.health.y = "RIGHT", 0, 0
        local on = box(100, 100, 200, 40)
        local text = box(196, 114, 100, 12) -- 100 wide, 60 of it words, on the right side
        text.GetStringWidth, text.GetJustifyH, text.GetPoint = function() return 60 end, function() return "RIGHT" end, function() return "RIGHT", on end
        local drag = assert(D:Begin(page, m, box(0, 0, 10, 10), "move", D.PlaceOf("units.@.tags.health"), { part = text }), "it cannot be dragged")
        local function is() return ("%s %d %d"):format(u.health.anchor, u.health.x, u.health.y) end
        drag.Move(-10, 3)
        assert(is() == "RIGHT -10 3", "it does not keep up with the pointer: " .. is())
        drag.Move(-130, 0)
        assert(is() == "LEFT 2 0", "it should hang on the other side: " .. is())
        drag.Move(-66, 12)
        assert(is() == "TOP 0 -2", "it should hang in the middle of the top: " .. is())
        D:Stop()
    end)
    D:Stop()
    rawset(env, "C_Timer", timer)
    for k, v in pairs(was) do u[k] = v end
    m:Refresh()
    assert(ok, err)
end)
try("a look brings its usual place along", function()
    local C, m = ns.Config, ns.modules.NamePlates
    local page, ind = C:Show("NamePlates"), m:Style("enemy").indicators[1]
    local was = ns.Util.DeepCopy(ind)
    ind.kind = "spells"
    local ok, err = pcall(function()
        local look = assert(C.ItemFor(page, m, "styles.@.indicators.1.style"), "the look is not in the cog")
        local function is() return ("%s %s %d %d %d %s"):format(ind.style, ind.point, ind.x, ind.y, ind.size, ind.grow) end
        local start = is()
        C.SetRowValue(page, m, look, "bar")
        assert(is() == "bar BOTTOM 0 0 3 UP" and ind.length == m:Style("enemy").width - 4, "a line along the lower edge: " .. is())
        assert(C:Undo() and is() == start, "one step back takes all of it back: " .. is())
        C.SetRowValue(page, m, look, "square")
        assert(is() == "square LEFT 0 0 8 RIGHT", is())
        ind.x = 40 -- moved by hand
        C.SetRowValue(page, m, look, "icon")
        assert(is() == "icon LEFT 40 0 8 RIGHT", "it left the place it was dragged to: " .. is())
    end)
    for k, v in pairs(was) do ind[k] = v end
    m:Refresh()
    assert(ok, err)
end)
try("preview drag", function()
    local C, D = ns.Config, ns.PreviewDrag
    local ticks, cx, cy, down = {}, 0, 0, true
    local oldT, oldC, oldB = rawget(env, "C_Timer"), rawget(env, "GetCursorPosition"), rawget(env, "IsMouseButtonDown")
    rawset(env, "C_Timer", setmetatable({ NewTicker = function(_, fn) ticks[#ticks + 1] = fn; return { Cancel = function() end } end },
        { __index = oldT }))
    rawset(env, "GetCursorPosition", function() return cx, cy end)
    rawset(env, "IsMouseButtonDown", function() return down end)
    local ok, err = pcall(function()
        local withPreview, sized, none = 0, 0, {}
        for key in pairs(ns.options) do
            local m = ns.modules[key]
            local page = m and C:Show(key)
            local stage = page and page.pinned and page.pinned.pane
            if stage then
                withPreview = withPreview + 1
                assert(stage.vuiGrips and stage.vuiGrips.size and stage.vuiGrips.move, key .. ": preview has no drag grips")
                assert(not stage.vuiGrips.size:GetScript("OnUpdate"), key .. ": grip uses OnUpdate")
                local g = stage.vuiGrips
                assert(g.size:IsShown() == g.size.live and g.move:IsShown() == g.move.live, key .. ": a grip that drives nothing is shown")
                local pick = D.Pick(page, m)
                if pick and (pick.w or pick.h or pick.s) then
                    sized = sized + 1
                    local it = pick.w or pick.s or pick.h
                    local before = tonumber(C.GetRowValue(page, m, it))
                    cx, cy, down, ticks = 0, 0, true, {}
                    local drag = D:Begin(page, m, stage.vuiGrips.size, "size")
                    assert(drag and #ticks == 1, key .. ": drag did not start a ticker")
                    cx, cy = 10000, -10000            -- far past the limits: must clamp to max
                    ticks[1]()
                    local after = tonumber(C.GetRowValue(page, m, it))
                    assert(after == it.max, key .. ": " .. it.key .. " did not clamp to its max (" .. tostring(after) .. ")")
                    cx, cy = -10000, 10000
                    ticks[1]()
                    assert(tonumber(C.GetRowValue(page, m, it)) == it.min, key .. ": " .. it.key .. " did not clamp to its min")
                    down = false; ticks[1]()          -- release stops the drag
                    assert(not D:Active(), key .. ": drag did not stop on release")
                    C.SetRowValue(page, m, it, before)
                else
                    none[#none + 1] = key
                end
            end
        end
        local ab = C:Show("ActionBars").pinned.pane
        ab:Redraw()
        assert(ab.hots and ab.hots[1] and ab.hots[1].vuiEdges, "preview parts have no edge grips")
        assert(ab.hots[1]:GetScript("OnDragStart"), "preview parts cannot be dragged to move")
        assert(withPreview >= 10, "too few preview pages: " .. withPreview)
        assert(sized >= 8, "too few previews can be resized by dragging: " .. sized)
        -- Step: snapping, height grows downward, move offsets
        local pick = { w = { key = "a.width", min = 10, max = 100, step = 5 }, h = { key = "a.height", min = 1, max = 50, step = 1 },
            x = { key = "a.x", min = -50, max = 50, step = 1 }, y = { key = "a.y", min = -50, max = 50, step = 1 } }
        local v = D.Step(pick, { w = 40, h = 10, x = 0, y = 0 }, "size", 12, -7)
        assert(v.w == 50 and v.h == 17, "size step wrong: " .. tostring(v.w) .. "/" .. tostring(v.h))
        v = D.Step(pick, { w = 40, h = 10, x = 0, y = 0 }, "move", 3, -4)
        assert(v.x == 3 and v.y == -4 and v.w == nil, "move step wrong")
        local sc = D.Step({ s = { key = "b.scale", min = 0.5, max = 2, step = 0.05 } }, { s = 1 }, "size", 100, -100)
        assert(math.abs(sc.s - 1.5) < 1e-9, "scale step wrong: " .. tostring(sc.s))
        print(("    preview drag: %d previews, %d resizable, no size rows: %s"):format(withPreview, sized, table.concat(none, ",")))
    end)
    rawset(env, "C_Timer", oldT); rawset(env, "GetCursorPosition", oldC); rawset(env, "IsMouseButtonDown", oldB)
    assert(ok, err)
end)
-- minimap shape applies live; GetMinimapShape follows it (button addons read it)
try("minimap shape live", function()
    local m = ns.modules.Minimap
    assert(m:IsEnabled(), "minimap module is off in the harness")
    local masks = {}
    local map = env.Minimap
    local old = map.SetMaskTexture
    rawset(map, "SetMaskTexture", function(_, t) masks[#masks + 1] = t end)
    assert(m.defaults.shape == "ROUND", "the game's round minimap is not the default")
    ns.DB:Set(m, "shape", "SQUARE")
    assert(env.GetMinimapShape() == "SQUARE" and masks[#masks] ~= m.ROUND_MASK, "Square did not apply live")
    ns.DB:Set(m, "shape", "ROUND")
    assert(env.GetMinimapShape() == "ROUND" and masks[#masks] == m.ROUND_MASK, "Round did not apply live")
    ns.DB:Set(m, "shape", "SQUARE")
    rawset(map, "SetMaskTexture", old)
end)
-- the settings window and its widgets never use OnUpdate (ns.Anim's tween driver is the one allowed) (T015)
try("settings window OnUpdate audit", function()
    local bad = {}
    for _, dir in ipairs({ "UI/Widgets", "Vortex_UI_Options/Config", "Vortex_UI_Options/Previews" }) do
        local p = io.popen('ls "' .. ROOT .. "/" .. dir .. '"')
        for name in p:lines() do
            if name:match("%.lua$") then
                local fh = io.open(ROOT .. "/" .. dir .. "/" .. name)
                local src = fh:read("*a"); fh:close()
                for line in src:gmatch("[^\n]+") do
                    if line:find('SetScript("OnUpdate"', 1, true) and not line:find(", nil)", 1, true) then bad[#bad + 1] = dir .. "/" .. name end
                end
            end
        end
        p:close()
    end
    assert(#bad == 0, "OnUpdate in " .. table.concat(bad, ", "))
end)
-- the global pages lead with their global section and keep General's settings on General
try("global pages", function()
    local C, G = ns.Config, ns.modules.General
    local colors = C:Show("colors")
    local owners, keys = {}, {}
    for _, r in ipairs(colors.rows) do keys[r.item.key or r.item.label] = true; owners[r.item.module or "?"] = true end
    assert(keys["theme.preset"] and keys.GEN_CLASS_COLORS_A and keys.GEN_DISPEL_COLORS and owners.General, "Colors lacks its rows")
    local fonts = C:Show("fonts")
    assert(fonts.rows[1] and fonts.rows[1].item.key == "theme.expressway", "Fonts does not lead with the global font")
    local tex = C:Show("textures")
    assert(tex.rows[1] and tex.rows[1].item.key == "theme.barTexture", "Textures does not lead with the bar texture")
    for _, item in ipairs(ns.options.General) do
        assert(item.key ~= "theme.preset" and item.key ~= "theme.uiFont" and item.key ~= "theme.barTexture",
            "General still lists " .. tostring(item.key))
    end
    -- a moved row still saves on General
    local old = G.db.theme.outline
    for _, r in ipairs(fonts.rows) do
        if r.item.key == "theme.outline" then assert(r:IsModified() == (old ~= G.defaults.theme.outline), "owner reads General") end
    end
    local glows = C.GlowRows()
    local n = 0
    for _, item in ipairs(glows) do if item.link then n = n + 1 end end
    assert(n >= 4, "Glows lists " .. n .. " glow settings") -- 5 on retail, 4 on Forever
    C:Show("glows")
    print(("  global pages: %d glow rows"):format(n))
    -- Profiles: three page tabs
    local pr = C:Show("profiles")
    assert(pr.tabList and #pr.tabList == 3 and pr.tabList[3].label == ns.L.PROFILES_TAB_SHARE, "Profiles tabs")
    -- every General setting is still counted once (SC-002): 21 before the move
    assert(C:SettingsOf("General") >= 21, "General settings lost in the move: " .. C:SettingsOf("General"))
end)
-- a row on a global page writes to the module it names
try("row owner", function()
    local G = ns.modules.General
    local other = { key = "x", db = {} }
    assert(ns.Config.RowOwner(other, { module = "General" }) == G and ns.Config.RowOwner(other, {}) == other, "row owner")
end)
-- sync to all copies a row's value to the settings it lists
try("sync to all", function()
    local m = { key = "SyncTest", label = "x", db = { a = { size = 7 }, b = { size = 1 }, c = { size = 2 } } }
    local item = { type = "range", key = "a.size", label = "x", sync = { "a.size", "b.size", "c.size" } }
    local old = ns.DB.Set
    ns.DB.Set = function(_, mod, path, v) ns.Util.SetPath(mod.db, path, v) end
    local n = ns.Config.SyncRowToAll(m, item)
    ns.DB.Set = old
    assert(n == 2 and m.db.b.size == 7 and m.db.c.size == 7, "sync to all did not copy the value")
end)
-- advanced rows move behind the cog of the row above
try("advanced rows behind the cog", function()
    local a = { type = "toggle", key = "a", label = "A" }
    local b = { type = "range", key = "b", label = "B", advanced = true }
    local c = { type = "select", key = "c", label = "C", advanced = true }
    local h = { type = "header", label = "H" }
    local d = { type = "toggle", key = "d", label = "D", advanced = true }
    local list = { a, b, c, h, d }
    local out = ns:FoldAdvanced(list)
    assert(#out == 3 and out[1] ~= a and out[1].cog[1] == b and out[1].cog[2] == c, "advanced rows did not fold")
    assert(out[2] == h and out[3] == d and a.cog == nil and #list == 5, "a header ends the run; the schema is kept")
    assert(ns:FoldAdvanced({ a }) ~= nil and #ns:FoldAdvanced({ a }) == 1, "a plain schema passes through")
    assert(ns.Config.CountSettings(out) == ns.Config.CountSettings(list), "folding changes the settings count")
end)
-- EllesmereUI flow: one column of sections, folded cards show chips, the header counts changed settings, sub-pages in the rail
try("settings flow", function()
    local C = ns.Config
    local page = C:Show("ActionBars")
    assert(page.header.changed and page.header.move and page.header.reset, "the page header lacks its parts")
    rawset(page.scroll.child, "GetWidth", function() return 1160 end)
    page:Layout()
    -- one column of sections, two-up lines at least 50 high, a hairline between them
    for _, c in ipairs(page.cards) do
        local pt = c:IsShown() and Geo.points[c] and Geo.points[c][1]
        assert(not pt or pt.x == 45, "a section beside another one, at " .. tostring(pt and pt.x))
    end
    local first, R = nil, ns.Widgets.Metrics.row
    for _, c in ipairs(page.cards) do if c:IsShown() and not c.collapsed then first = first or c end end
    local ruled, paired = 0, false
    for _, c in ipairs(page.cards) do for _, r in ipairs(c:IsShown() and c.rows or {}) do
        if r:IsShown() and r.sep and r ~= c.gateRow then
            assert(r:GetHeight() >= R.h or r.item.height, "a settings line under 50 high")
            if r.sep:IsShown() then ruled = ruled + 1 end
            if r:GetWidth() < 600 then paired = true end
        end
    end end
    assert(ruled > 0, "no hairline between two lines")
    assert(paired, "settings never pair up two to a line")
    assert(first and first.header, "a section has no title")
    local card
    for _, c in ipairs(page.cards) do if c:IsShown() and c.fold then card = c; break end end
    assert(card, "no foldable card")
    card.fold:GetScript("OnClick")(card.fold)
    assert(card.collapsed and card:GetHeight() <= 41, "a folded card kept its rows")
    local chips = 0
    for _, ch in ipairs(card.chips or {}) do if ch:IsShown() then chips = chips + 1 end end
    assert(chips > 0, "a folded card shows no summary chips")
    card.fold:GetScript("OnClick")(card.fold)
    assert(not card.collapsed, "the card did not unfold")
    local AB = ns.modules.ActionBars
    local before = C.ChangedCount(page)
    local key
    for _, r in ipairs(page.rows) do
        local k = r.item.key
        if r.item.type == "toggle" and k and not k:find("@", 1, true) and k ~= "enabled" and not r.item.get and r.IsModified and not r:IsModified() then
            key = k; break
        end
    end
    assert(key, "no plain toggle row on Action Bars")
    local U = ns.Util
    local old = U.GetPath(AB.db, key)
    ns.DB:Set(AB, key, not old)
    page:Layout()
    assert(C.ChangedCount(page) == before + 1 and page.header.changed:IsShown(), "the changed-from-default count did not move (" .. key .. ")")
    ns.DB:Set(AB, key, old)
    rawset(page.scroll.child, "GetWidth", nil)
    -- sub-pages are tabs along the page header, and the last one opens again
    if page.tabList and #page.tabList > 1 then
        local bar = page.header.tabBar
        assert(bar and #bar.tabs == #page.tabList, "the header tab bar lists every sub-page")
        assert(page.headerH == ns.Config.HEADER_H + ns.Config.TAB_BAR_H, "the header grows by the 40 px tab bar")
        bar.tabs[2]:GetScript("OnClick")(bar.tabs[2])
        assert(page.tab == 2 and bar:GetValue() == 2, "a header tab did not switch the page")
        assert(ns.DB.sv.global.ui.lastTab.ActionBars == 2, "the open tab is not remembered")
        page:SetTab(1)
        assert(bar:GetValue() == 1, "SetTab did not move the tab bar")
    end
end)

-- spacing: on every page and tab the visible cards never overlap and leave no empty band between them, and the
-- rows inside a card never overlap (tools/smoke/geometry.lua)
try("page spacing", function()
    local C, UI = ns.Config, env.UIParent
    local oldRoot = Geo.root
    Geo.root = UI
    Geo.rootW, Geo.rootH = 1920, 1080
    rawset(UI, "__w", 1920); rawset(UI, "__h", 1080)
    local f = C:Build()
    C.FitToScreen(f)
    local problems, gaps = {}, {}
    local function check(key, label)
        local page = C.pages[key]
        if not page or not page.cards then return end
        local list = {}
        -- cards hang off the scroll child (which has no anchors of its own): measure relative to it
        local child
        for _, c in ipairs(page.cards) do local pt = Geo.points[c]; if pt and pt[1] and type(pt[1].rel) == "table" then child = pt[1].rel; break end end
        Geo.root = child or UI
        for _, c in ipairs(page.cards) do
            if c:IsShown() then
                local l, b, w, h = Geo.Rect(c)
                if l and h and h > 0 then list[#list + 1] = { c = c, top = b + h, bottom = b, l = l, w = w } end
            end
        end
        table.sort(list, function(a, b) return a.top > b.top end)
        for i = 2, #list do
            local up, dn = list[i - 1], list[i]
            local sameCol = dn.l < up.l + up.w - 1 and up.l < dn.l + dn.w - 1
            if sameCol then
                local gap = (up.bottom - dn.top) / (f:GetScale() or 1) -- in page units, whatever the window scale
                gaps[#gaps + 1] = gap
                if gap < -0.5 then problems[#problems + 1] = ("%s: cards overlap by %.0f px"):format(label, -gap) end
                if gap > C.CARD_GAP_MAX then problems[#problems + 1] = ("%s: %.0f px empty gap between cards"):format(label, gap) end
            end
        end
        for _, card in ipairs(page.cards) do
            local rows = {}
            for _, r in ipairs(card.rows or {}) do if r:IsShown() and Geo.Rect(r) then rows[#rows + 1] = r end end
            for i = 1, #rows do for j = i + 1, #rows do
                if Geo.Overlap(rows[i], rows[j], 1) then
                    problems[#problems + 1] = ("%s: rows %s and %s overlap"):format(label, tostring(rows[i].item.key or rows[i].item.label),
                        tostring(rows[j].item.key or rows[j].item.label))
                end
            end end
        end
    end
    for _, g in ipairs(C:Groups()) do
        for _, key in ipairs(g.entries or {}) do
            local page = key ~= "home" and C:Show(key) -- Home lays out its own grid with group headings between
            if page then
                check(key, key)
                for n = 2, #(page.tabList or {}) do
                    page.tabs:SetValue(n); page.tabs.onChange(page.tabs, n)
                    check(key, key .. " tab " .. n)
                end
            end
        end
    end
    Geo.root = oldRoot
    assert(#gaps > 20, "spacing check measured too few cards: " .. #gaps)
    assert(#problems == 0, table.concat(problems, "; "))
end)
-- game-icon mode: small icons are one-colour silhouettes, large ones full-colour art (defect #18)
try("game icons not mixed", function()
    local I = ns.Icons
    local old = I.game
    I.game = true
    local f = CreateFrame("Frame", nil, UIParent)
    local small, big = f:CreateTexture(), f:CreateTexture()
    I:Apply(small, "general", 14); I:Apply(big, "general", 22)
    I.game = old
    assert(not I:IsArt(small), "a 14 px section icon is drawn as colour art")
    assert(I:IsArt(big), "a 22 px module icon lost its art")
end)
-- Vortex layout mode does not open on top of Blizzard Edit Mode (defect #19)
try("layout mode vs edit mode", function()
    local Mv = ns.modules.Movers
    local em = env.EditModeManagerFrame
    local old = rawget(em, "IsShown")
    rawset(em, "IsShown", function() return true end)
    Mv:SetUnlocked(true)
    local blocked = not Mv:IsUnlocked()
    rawset(em, "IsShown", old)
    assert(blocked, "layout mode opened while Edit Mode was shown")
    Mv:SetUnlocked(true)
    assert(Mv:IsUnlocked(), "layout mode did not open without Edit Mode")
    Mv:SetUnlocked(false)
end)
-- settings popup on a mover box: edits the frame's settings live
try("mover popup", function()
    local Mv, AB = ns.modules.Movers, ns.modules.ActionBars
    local e = Mv:GetEntry("ab.bar2")
    assert(e, "no mover for bar 2")
    local p = Mv:OpenPopup(e)
    assert(p and p:IsShown() and p.spec, "popup did not open with a settings set")
    local before = AB.db.bars.bar2.width
    local slider
    for i, def in ipairs(p.spec.rows) do if def[1] == "width" then slider = p.rows[i].slider end end
    assert(slider, "no width slider")
    slider.onChange(slider, 33)
    assert(AB.db.bars.bar2.width == 33, "popup slider did not write the bar")
    ns.DB:Set(AB, "bars.bar2.width", before)
    -- exact position: anchor and X / Y write the frame's saved place; opening the popup alone saves nothing
    local get = function() return e.store and e.store.get() or Mv.db.frames[e.key] end
    local old = get() and ns.Util.DeepCopy(get())
    assert(p.anchor and p.x and p.y, "popup has no anchor / X / Y controls")
    p.anchor.onChange(p.anchor, "BOTTOMLEFT")
    p.x.slider.onChange(p.x.slider, 120)
    p.y.slider.onChange(p.y.slider, 40)
    local s = get()
    assert(s and s.point == "BOTTOMLEFT" and s.x == 120 and s.y == 40,
        "position not saved: " .. tostring(s and s.point) .. " " .. tostring(s and s.x) .. "," .. tostring(s and s.y))
    if e.store then if old then e.store.set(old) else e.store.reset() end else Mv.db.frames[e.key] = old end
    Mv:ClosePopup()
    assert(not p:IsShown(), "popup did not close")
end)
-- setup wizard: style -> modules -> scale and layout; rerunnable from Presets
try("setup wizard", function()
    local C, ui = ns.Config, ns.DB.sv.global.ui
    local gen = ns.modules.General
    local before = gen.db.scale.enabled
    local pk = C:RunSetupWizard()
    assert(pk and pk:IsShown(), "wizard did not start")
    pk.skip.onClick()
    local mp = C:ShowModulePicker(true)
    mp.keep.onClick()
    local f = C:ShowSetupFinish(true)
    assert(f and f:IsShown(), "the last step did not open")
    f.scale.onChange(f.scale, "pixel")
    assert(gen.db.scale.enabled and gen.db.scale.auto, "pixel-perfect choice not applied")
    f.done.onClick()
    assert(ui.setupDone and not f:IsShown(), "finish did not close the wizard")
    assert(C:ShowSetupFinish() == nil, "the last step reopened after it was done")
    ns.DB:Set(gen, "scale.enabled", before)
end)
-- installer: nine steps, live choices, Back/Next/Skip, /vortex install
try("installer", function()
    local C, ui, I = ns.Config, ns.DB.sv.global.ui, ns.Config.Installer
    local gen, ab, ch, sk = ns.modules.General, ns.modules.ActionBars, ns.modules.Chat, ns.modules.Skins
    local saved = { gen.db.theme.preset, gen.db.scale.enabled, ab.db.bars.bar2.enabled, ch.db.urls, sk.db.mail }
    ui.setupDone = nil
    local f = C:ShowInstaller()
    assert(f and f:IsShown() and I.index == 1, "installer did not open on welcome")
    assert(#I.STEPS == 9 and not f.back:IsShown(), "nine steps, no Back on the first")
    for i = 2, #I.STEPS do
        f.next.onClick()
        assert(I.index == i and f.pages[i]:IsShown() and f.previews[i]:IsShown(), "step " .. i .. " did not show")
        assert(f.back:IsShown(), "Back missing on step " .. i)
        local rows = f.pages[i].rows
        if I.STEPS[i].key == "accent" then rows[1].onChange(rows[1], "azure")
            assert(gen.db.theme.preset == "azure", "accent not applied live") end
        if I.STEPS[i].key == "scale" then rows[1].onChange(rows[1], "pixel")
            assert(gen.db.scale.enabled, "scale not applied") end
        if I.STEPS[i].key == "bars" then rows[3].toggle.onChange(rows[3].toggle, not saved[3])
            assert(ab.db.bars.bar2.enabled == not saved[3], "bar toggle not applied") end
        if I.STEPS[i].key == "chat" then rows[3].toggle.onChange(rows[3].toggle, not saved[4])
            assert(ch.db.urls == not saved[4], "chat toggle not applied") end
        if I.STEPS[i].key == "skins" then rows[5].toggle.onChange(rows[5].toggle, not saved[5])
            assert(sk.db.mail == not saved[5], "skin toggle not applied") end
    end
    f.back.onClick(); assert(I.index == 8, "Back")
    C:ShowInstaller(2); f.skip.onClick(); assert(I.index == 9, "Skip goes to the finish")
    -- a first setup offers the game layout switched on; Finish makes it, then reloads
    local EM, reload = ns.EditMode, rawget(env, "ReloadUI")
    local use, made, reloads = EM.UseVortexLayout, 0, 0
    EM.UseVortexLayout = function() made = made + 1; return true end
    rawset(env, "ReloadUI", function() reloads = reloads + 1 end)
    assert(I.gameLayout, "finish does not offer the game layout")
    f.next.onClick()
    EM.UseVortexLayout = use; rawset(env, "ReloadUI", reload); I.reload = false
    assert(made == 1 and reloads == 0 and not I.gameLayout, "finish did not make the game layout once, or reloaded with a click the game no longer takes")
    rawset(env, "ReloadUI", function() reloads = reloads + 1 end)
    local ask = ns.Widgets:AskReload(); ask.go.onClick(); ask:Hide()
    rawset(env, "ReloadUI", reload)
    assert(reloads == 1, "the reload button did nothing")
    assert(ui.setupDone and not f:IsShown(), "finish did not close the installer")
    slashes.vui("install")
    assert(f:IsShown() and I.index == 1, "/vortex install reopens the installer")
    f.close.onClick()
    ns.DB:Set(gen, "theme.preset", saved[1]); ns.Theme:Apply(gen.db.theme)
    ns.DB:Set(gen, "scale.enabled", saved[2]); ns.DB:Set(ab, "bars.bar2.enabled", saved[3])
    ns.DB:Set(ch, "urls", saved[4]); ns.DB:Set(sk, "mail", saved[5])
end)
-- tab consistency: every tab of every module page has settings, no setting appears on two tabs
try("tab consistency", function()
    local C = ns.Config
    local problems = {}
    for _, m in ipairs(ns.moduleList) do
        if not m.hidden and C:EntryExists(m.key) then
            local page = C:Show(m.key)
            -- (tabs made of element groups show every section on every tab: nothing to split)
            if page and page.tabList and #page.tabList > 1 then
                -- at most six tabs a page (docs/BUILD_LOOP.md, page checklist "Organising")
                if #page.tabList > 6 then problems[#problems + 1] = m.key .. " has " .. #page.tabList .. " tabs (six at most)" end
                local perTab, seen = {}, {}
                for _, r in ipairs(page.rows) do
                    local tab = r.card and r.card.tab or 1
                    perTab[tab] = (perTab[tab] or 0) + 1
                    local k = not r.hiddenState and r.item.key -- mode-exclusive rows (hidden) do not count
                    if k and r.item.type ~= "header" and r.item.type ~= "scope" and r.item.type ~= "preview" then
                        if seen[k] and seen[k] ~= tab then problems[#problems + 1] = m.key .. ": " .. k .. " on two tabs" end
                        seen[k] = seen[k] or tab
                    end
                end
                for i = 1, #page.tabList do
                    if (perTab[i] or 0) < 2 then problems[#problems + 1] = m.key .. ": tab " .. i .. " has " .. (perTab[i] or 0) .. " rows" end
                end
            end
        end
    end
    assert(#problems == 0, table.concat(problems, "; "))
end)
-- developer diagnostics (/vortex dev): opt-in, writes VortexUIDevDB with ranked issues and json/text exports
-- dev self-test: walks pages, tabs, preview states and movers; stops when the player moves
-- skins: move Blizzard windows (Shift+drag keeps, Ctrl+drag session only), live off, reset
try("move blizzard windows", function()
    local M = ns.modules.Skins
    local f = _G.CharacterFrame or CreateFrame("Frame", "CharacterFrame", UIParent)
    M.MoveTest.hook(f, "CharacterFrame")
    ns.DB:Set(M, "moveWindows", true)
    M.MoveTest.session.CharacterFrame = nil
    M.db.movedWindows.CharacterFrame = { x = 120, y = -40 }
    f:Show()
    local got
    local old = f.SetPoint
    f.SetPoint = function(_, p, _, _, x, y) got = { p, x, y } end
    f.IsShown = function() return true end
    M.MoveTest.place(f)
    f.SetPoint, f.IsShown = old, nil
    assert(got and got[1] == "CENTER" and got[2] == 120 and got[3] == -40, "saved spot not applied")
    M:ResetWindows()
    assert(next(M.db.movedWindows) == nil, "reset kept positions")
    -- a page that fills another window (PvP in the group finder) moves that window, never itself (24 Dec)
    local window, page, held, started = CreateFrame("Frame", nil, UIParent), nil, {}, {}
    page = CreateFrame("Frame", nil, window)
    rawset(page, "HookScript", function(_, name, fn) held[name] = fn end)
    for name, fr in pairs({ window = window, page = page }) do rawset(fr, "StartMoving", function() started[#started + 1] = name end) end
    local hadPve, hadPvp, hadShift = rawget(env, "PVEFrame"), rawget(env, "PVPUIFrame"), rawget(env, "IsShiftKeyDown")
    env.PVEFrame, env.PVPUIFrame, env.IsShiftKeyDown = window, page, function() return true end
    M:HookMovable("PVPUIFrame")
    held.OnMouseDown(page, "LeftButton"); held.OnMouseUp(page, "LeftButton")
    rawset(env, "PVEFrame", hadPve); rawset(env, "PVPUIFrame", hadPvp); rawset(env, "IsShiftKeyDown", hadShift)
    assert(#started == 1 and started[1] == "window", "the page was pulled out of its window")
    assert(M.db.movedWindows.PVEFrame and not M.db.movedWindows.PVPUIFrame, "the window's spot was not kept")
    M:ResetWindows()
    ns.DB:Set(M, "moveWindows", false)
end)
-- data bar: XP waiting in finished quests is a third fill and shows in the hover text
try("quest xp overlay", function()
    local M = ns.modules.DataTexts
    local d = { kind = "xp", cur = 100, max = 1000, rested = 0, quest = 250 }
    local f = M:NewDataBar(UIParent)
    M:PaintDataBar(f, d, true, true)
    assert(f.quest, "no quest fill")
    local t = M.BarText(d, "percent", true)
    assert(t:find("25"), "hover text lacks the quest share: " .. t)
    assert(type(M.PendingQuestXP()) == "number", "pending quest XP not a number")
end)
-- mail: alts remembered at login are listed for the recipient box (never the current character)
try("mail alts", function()
    local M, H = ns.modules.Skins, ns.Holdings
    local g = ns.DB.sv.global
    local keep = g.holdings
    -- the list the mail window kept by itself until 24 Dec moves over
    g.holdings, g.alts = nil, { Realm = { Zzalt = { class = "MAGE", level = 80, seen = 5 }, Aa = { class = "ROGUE", level = 20, seen = 6 } },
        Elsewhere = { Far = { class = "MAGE", level = 90, seen = 7 } } }
    fire("PLAYER_LOGIN")
    assert(g.alts == nil and #H:Characters() == 4 and H:Characters()[1].me, "the old list was not taken over")
    local list = M:MailAlts()
    assert(#list == 2 and list[1].name == "Zzalt" and list[2].name == "Aa", "this realm's, the highest first, without yourself")
    assert(H:Forget("Aa - Realm") and not H:Forget(ns.Util.PlayerKey()) and #M:MailAlts() == 1, "one forgotten, never the one you play")
    g.holdings = keep
end)
-- previews: a 0-width (not yet laid out) panel never reaches SetScale with 0 or less; it retries later
try("preview zero-width panel", function()
    local P = ns.Previews
    assert(P.ClampScale(-0.75) == P.MIN_SCALE and P.ClampScale(0) == P.MIN_SCALE, "negative/zero not clamped")
    assert(P.ClampScale(0 / 0) == 1 and P.ClampScale(nil) == 1, "NaN/nil not made 1")
    assert(P.ClampScale(0.5) == 0.5, "valid scale changed")
    local bad
    for kind in pairs(P.kinds) do
        local parent = CreateFrame("Frame", nil, UIParent)
        local stage = P:Create(kind, parent, ns.modules[P.kinds[kind].module or ""] or ns.modules.CastBars, {})
        stage.GetWidth = function() return 0 end
        stage.IsVisible = function() return true end
        local ok, err = pcall(stage.Redraw, stage)
        if not ok then bad = kind .. ": " .. tostring(err) end
    end
    assert(not bad, bad)
end)
-- element chips tighten before they wrap (defect #17)
try("chips tighten before wrapping", function()
    local W = ns.Widgets
    local c = W:Chips(CreateFrame("Frame", nil, UIParent), {})
    local items = {}
    for i = 1, 8 do items[i] = { value = i, label = "Bar " .. i } end
    c:SetItems(items)
    c:SetWidth(450); c:Arrange()
    local H = 26 -- one row of the rounded chips (design v2, 8 Nov)
    assert(c.tight and c:GetHeight() == H, "8 chips at 450 px should fit one tight row, height " .. tostring(c:GetHeight()))
    c:SetWidth(2000); c:Arrange()
    assert(not c.tight and c:GetHeight() == H, "wide row should not be tight")
    c:SetWidth(300); c:Arrange()
    assert(c:GetHeight() > H, "a too-narrow row still wraps")
end)
-- a small sample is zoomed to fill the width, and the stage is as tall as its content (t228: no box, no gaps)
try("preview zoom small sample", function()
    local P = ns.Previews
    local stage = P:Create("castbar", CreateFrame("Frame", nil, UIParent), ns.modules.CastBars, {})
    stage.contentW, stage.contentH, stage.innerH = 120, 20, 20 + P.MARGIN * 2
    stage.designWidth = 0
    local s = stage:Fit(600)
    -- real size, as in EllesmereUI (owner, 8 Nov): a small sample is not zoomed up any more
    assert(s == 1 and P.MAX_ZOOM == 1, "a small sample must show at real size: " .. tostring(s))
    assert(math.abs(stage:GetHeight() - stage.innerH) < 0.5, "stage is not sized to its content")
    assert(stage:GetHeight() * s <= P.MAX_HEIGHT + 0.5, "preview taller than the cap")
    stage.contentW, stage.contentH, stage.innerH = 560, 120, 132
    assert(stage:Fit(600) == 1, "a sample that fills the width was zoomed")
end)
-- geometry: the options window keeps its size and scale whatever a setting does, stays within 80% x 85% of
-- the screen at common resolutions, and the top bar's controls never overlap (tools/smoke/geometry.lua)
try("options window geometry", function()
    local C = ns.Config
    local UI = env.UIParent
    local oldW, oldH = rawget(UI, "__w"), rawget(UI, "__h")
    local oldRoot = Geo.root
    Geo.root = UI
    local f = C:Build()
    C:UpdateFooter()
    local pl = f.header.profile:GetValue()
    assert(pl and pl ~= "" and pl == ns.DB:GetProfileName(), "profile dropdown shows no profile: " .. tostring(pl))
    -- every page has room for its title (General and Combat Text showed none: their Reset button had nothing to hang on)
    Geo.rootW, Geo.rootH = 1366, 768
    rawset(UI, "__w", 1366); rawset(UI, "__h", 768)
    C.FitToScreen(f)
    for _, m in ipairs(ns.moduleList) do
        local pg = not m.hidden and C:EntryExists(m.key) and C:Show(m.key)
        if pg and pg.header and pg.header.textArea then
            local _, _, tw = Geo.Rect(pg.header.textArea)
            assert(tw and tw > 100, m.key .. " has no room for its title: " .. tostring(tw))
        end
    end
    local AB = ns.modules.ActionBars
    for _, res in ipairs({ { 1366, 768 }, { 1920, 1080 }, { 4830, 2717 } }) do
        Geo.rootW, Geo.rootH = res[1], res[2]
        rawset(UI, "__w", res[1]); rawset(UI, "__h", res[2])
        C.FitToScreen(f)
        local pg = C:Show("ActionBars")
        local pin = pg and pg.pinned
        local pinH = pin and pin:GetHeight()
        local w, h = f:GetSize()
        local sc = f:GetScale()
        local cw, ch = C.ScreenCap(res[1], res[2])
        assert(w * sc <= cw + 1 and h * sc <= ch + 1,
            ("window %dx%d at %.2f covers too much of %dx%d"):format(w, h, sc, res[1], res[2]))
        for _, v in ipairs({ 12, 1, 24, 6 }) do
            ns.DB:Set(AB, "bars.bar1.buttons", v)
            ns.DB:Set(AB, "bars.bar1.width", v * 6)
            C:Show("ActionBars")
            local w2, h2 = f:GetSize()
            assert(w2 == w and h2 == h and f:GetScale() == sc, "window size changed with an action bar setting")
            if pin then
                pin.pane.needHeight = (pin.pane.baseHeight or 120) * (v / 6 + 1)
                pin:Apply(false)
                assert(math.abs(pin:GetHeight() - pinH) < 0.5, "preview footprint changed with an action bar setting")
            end
        end
        local top = f.header
        assert(Geo.Rect(top.search) and Geo.Rect(top.close), "top bar geometry unresolved")
        local foot = f.footer
        local parts = { top.search, top.close, foot.profileDD, foot.undo, foot.simple, foot.reload, foot.closeBtn }
        assert(#parts == 7, "a control of the window's bars is missing")
        for i = 1, #parts do for j = i + 1, #parts do
            assert(not Geo.Overlap(parts[i], parts[j]), ("top bar controls %d and %d overlap at %dx%d"):format(i, j, res[1], res[2]))
        end end
    end
    ns.DB:Set(AB, "bars.bar1.buttons", AB.defaults.bars.bar1.buttons)
    ns.DB:Set(AB, "bars.bar1.width", AB.defaults.bars.bar1.width)
    rawset(UI, "__w", oldW); rawset(UI, "__h", oldH)
    Geo.root = oldRoot
end)

-- placeholders: in game-icon mode every icon the UI asks for has stock art (no grey dot), and the Vortex
-- atlases know every name requested during the whole run
try("no placeholder icons", function()
    local I = ns.Icons
    local bad = {}
    for _, s in pairs(I:Tracked()) do
        if s.name and not I.GameMapped(s.name) then bad[s.name] = true end
    end
    for _, m in ipairs(ns.moduleList) do if m.icon and not I.GameMapped(m.icon) then bad[m.icon] = true end end
    for _, g in ipairs(ns.Config:Groups()) do if not I.GameMapped(g.icon) then bad[g.icon] = true end end
    local list = {}
    for k in pairs(bad) do list[#list + 1] = k end
    table.sort(list)
    assert(#list == 0, "no game art for: " .. table.concat(list, ", "))
    local miss = {}
    for k in pairs(I.missing) do miss[#miss + 1] = k end
    assert(#miss == 0, "unknown glyphs: " .. table.concat(miss, ", "))
end)
try("dev self-test", function()
    local ST, D = ns.DevDiag.SelfTest, ns.DevDiag
    local old = GetTime
    local now = 0
    GetTime = function() return now end
    assert(ST:Start(), "self-test did not start")
    local guard = 0
    while ST.running and (D:IsEnabled() and (D.Store().selftest.loops or 0) < 1) and guard < 5000 do
        ST:Tick(); now = now + 1; guard = guard + 1
    end
    local st = D.Store().selftest
    assert((st.loops or 0) >= 1, "no full loop")
    local n = 0
    for _, r in pairs(st.pages) do n = n + 1; assert(r.errors == 0, "step error: " .. tostring(r.issues[1] and r.issues[1].detail)) end
    assert(n > 10 and st.pages.movers, "pages not recorded")
    assert(st.pages.installer and st.pages.profiles, "installer / share round trip steps missing")
    assert(st.pages.ActionBars.steps >= 3, "preview drag step missing")
    fire("PLAYER_STARTED_MOVING")
    assert(not ST.running and st.stopReason:find("MOVING"), "moving did not stop it")
    GetTime = old
    local mv = ns.modules.Movers
    if mv.SetUnlocked then mv:SetUnlocked(false) end
end)
try("dev diagnostics", function()
    local D = ns.DevDiag
    env.VortexUIDevDB = nil
    assert(not D:IsEnabled(), "dev mode must be off by default")
    ns.TestSlash("dev on")
    assert(D:IsEnabled(), "/vortex dev on did not enable")
    local r = D:Audit("test")
    assert(r.summary and r.summary.critical and r.json and r.text, "report incomplete")
    assert(r.json:sub(1, 1) == "{" and r.json:find('"summary"', 1, true), "json export malformed")
    assert(env.VortexUIDevDB.last == r, "report not saved")
    assert(#r.modules > 0, "module states missing")
    -- a Blizzard button left at Edit Mode's icon scale must be caught (the 24-vs-40 bug)
    local AB = ns.modules.ActionBars
    local btn = env.ActionButton1
    if AB:IsEnabled() and AB:IsVortex() and btn and env.VortexUI_ActionBar_bar1 then
        local h = env.VortexUI_ActionBar_bar1
        local yes = function() return true end
        local o1, o2, o3 = rawget(btn, "GetScale"), rawget(btn, "IsVisible"), rawget(h, "IsVisible")
        rawset(btn, "GetScale", function() return 0.6 end)
        rawset(btn, "IsVisible", yes); rawset(h, "IsVisible", yes)
        local r2 = D:Audit("test")
        rawset(btn, "GetScale", o1); rawset(btn, "IsVisible", o2); rawset(h, "IsVisible", o3)
        local found = false
        for _, i in ipairs(r2.issues) do if i.kind == "button-scale" then found = true end end
        assert(found, "button scale 0.6 not reported")
    end
    -- a secret IsVisible / IsShown answer (Forever, in game) is read as "not visible", never tested raw
    do
        local SECRET, was = {}, ns.Secret.IsSecret
        ns.Secret.IsSecret = function(v) return v == SECRET end
        local mm = env.VortexUI_MinimapButton
        local o1, o2 = mm and rawget(mm, "IsVisible"), mm and rawget(mm, "IsShown")
        if mm then rawset(mm, "IsVisible", function() return SECRET end); rawset(mm, "IsShown", function() return SECRET end) end
        local rs = D:Audit("test")
        if mm then rawset(mm, "IsVisible", o1); rawset(mm, "IsShown", o2) end
        ns.Secret.IsSecret = was
        for _, i in ipairs(rs.issues) do
            assert(i.kind ~= "diag-failed", "audit step failed on a secret: " .. tostring(i.detail))
            assert(not (i.kind == "hidden-enabled" and i.sev < 4), "a frame hidden by design is a note, not a fault")
        end
        for _, fr in ipairs(rs.frames) do assert(fr.name ~= "minimap button", "a secret-visible frame was measured") end
    end
    -- missing locale keys hit at runtime are counted
    D.HookLocale()
    local _ = ns.L.VUI_DEV_TEST_MISSING_KEY
    local r3 = D:Audit("test")
    local miss = false
    for _, i in ipairs(r3.issues) do if i.kind == "locale-missing" and i.what == "VUI_DEV_TEST_MISSING_KEY" then miss = true end end
    assert(miss, "missing locale key not reported")
    -- severity order
    for k = 2, #r3.issues do assert(r3.issues[k - 1].sev <= r3.issues[k].sev, "issues not ranked") end
    assert(D.JSON({ a = { 1, 2 }, b = "x\"y" }) == '{"a":[1,2],"b":"x\\"y"}', "json encoder")
    ns.TestSlash("dev clear")
    ns.TestSlash("dev off")
    assert(not D:IsEnabled(), "/vortex dev off did not disable")
end)
try("entry points", function()
    local Lc = ns.Launcher
    assert(Lc.Refresh and Lc:IsShown(), "minimap button should be on by default")
    Lc:SetShown(false); assert(not Lc:IsShown(), "minimap button did not hide")
    Lc:SetShown(true); assert(Lc:IsShown(), "minimap button did not come back")
    assert(ns.DB.sv.launcher and ns.DB.sv.launcher.angle, "button angle not saved")
end)
-- paired cells: compact rows sit two per line on a wide card (design v4: every plain control row, its description in
-- the tooltip), one per line on a narrow one
try("paired cells", function()
    local C = ns.Config
    local page = C:Show("UnitFrames")
    if page.tabs then page.tabs.onChange(page.tabs, 1) end -- the Frames tab: size and position rows pair up
    rawset(page.scroll.child, "GetWidth", function() return 1100 end)
    page:Layout()
    local cells = 0
    for _, r in ipairs(page.rows) do if r:IsShown() and r.paired then cells = cells + 1 end end
    assert(cells >= 2, "no paired cells on a wide page")
    rawset(page.scroll.child, "GetWidth", function() return 400 end)
    page:Layout()
    for _, r in ipairs(page.rows) do assert(not (r:IsShown() and r.card and r.card:IsShown()) or not r.paired, "a narrow page still pairs rows") end
    rawset(page.scroll.child, "GetWidth", nil)
end)
-- ⇄ apply to all copies a scoped row to every element
try("apply to all", function()
    local C = ns.Config
    local m = ns.modules.UnitFrames
    local page = C:Show("UnitFrames")
    local row
    for _, r in ipairs(page.rows) do if r.item.key == "units.@.texture" then row = r end end
    assert(row and row.applyAll, "a scoped row has no apply-to-all button")
    ns.DB:Set(m, "units." .. page.scope.unit .. ".texture", "Neon")
    local n = C.ApplyRowToAll(page, m, row.item)
    assert(n == #page.scope.values - 1, "apply to all wrote " .. n .. " elements")
    for _, e in ipairs(page.scope.values) do assert(m.db.units[e.value].texture == "Neon", e.value .. " was not updated") end
    for _, e in ipairs(page.scope.values) do ns.DB:Set(m, "units." .. e.value .. ".texture", m.defaults.units[e.value].texture) end
end)
-- the style library: every border, shadow and backdrop style draws; "theme" follows Appearance & General
try("border styles", function()
    local Skin, Opt = ns.Skin, ns.Opt
    local f = env.CreateFrame("Frame")
    for _, b in ipairs(Opt.BORDER) do
        for _, sh in ipairs(Opt.SHADOW) do Skin:BorderSpec(f, { style = b.value, size = 2, color = false, shadow = sh.value }) end
    end
    for _, bd in ipairs(Opt.BACKDROP) do Skin:Backdrop(f, { alpha = 0.6, color = false, style = bd.value }) end
    local General = ns.modules.General
    ns.DB:Set(General, "theme.borderStyle", "ember"); ns.DB:Set(General, "theme.borderSize", 3)
    local style, size = Skin:ResolveBorder({ style = "theme", size = 1 })
    assert(style == "ember" and size == 3, "a theme border does not follow Appearance & General")
    ns.DB:Set(General, "theme.borderStyle", "solid"); ns.DB:Set(General, "theme.borderSize", 1)
    for _, b in ipairs(Opt.BORDER_GLOBAL) do assert(b.value ~= "theme", "the global border list can point at itself") end
end)
-- colour fields: Class follows the class colour live, Theme returns to the token; a global border colour works
try("class token", function()
    local W, Skin = ns.Widgets, ns.Skin
    local f = W:ColorField(env.CreateFrame("Frame"), false, "border.black")
    local got
    f.onChange = function(_, v) got = v end
    f.chips.onChange(f.chips, "class")
    assert(type(got) == "table" and got.token == "class", "the Class chip did not save a class token")
    local r, g, b = Skin:SpecColor(got)
    assert(r and g and b, "a class token does not resolve to a colour")
    f.chips.onChange(f.chips, "theme")
    assert(got == false, "the Theme chip did not return to the theme")
    local General = ns.modules.General
    ns.DB:Set(General, "theme.borderColor", { token = "class" })
    ns.Theme:Apply(General.db.theme)
    ns.DB:Set(General, "theme.borderColor", false)
    ns.Theme:Apply(General.db.theme)
end)
-- search: the placeholder counts the settings it reaches
try("search count", function()
    local C = ns.Config
    C:InvalidateSearch()
    local n = C:SearchCount()
    assert(n > 300, "search reaches only " .. n .. " settings")
    C:UpdateSearchHint()
end)
-- profiles: export chosen modules, preview an import's changes, merge into the active profile
try("profiles v2", function()
    local P, DB = ns.Profiles, ns.DB
    local np = ns.modules.NamePlates
    local before = np.db.bar
    DB:Set(np, "bar", "Neon")
    local payload = P:Decode(P:Export({ NamePlates = true }))
    assert(payload and payload.partial and payload.profile.modules.NamePlates and not payload.profile.modules.UnitFrames,
        "a module export carried other modules")
    DB:Set(np, "bar", before)
    local diff = P:Diff(payload)
    assert(#diff == 1 and diff[1].key == "NamePlates" and diff[1].changes >= 1, "the import preview missed a change")
    assert(P:Merge(payload) == 1 and np.db.bar == "Neon", "merging did not write the module into this profile")
    DB:Set(np, "bar", before)
    assert(#DB:GetCharacters() >= 1, "no characters listed")
    assert(DB:SetCharacterProfile(DB.charKey, DB:GetProfileName()), "assigning this character's profile failed")
    assert(not DB:SetCharacterProfile("Nobody-Realm", "\0missing"), "a missing profile was assigned")
end)
-- previews stay at the top of the page and fit its width
try("preview fit", function()
    local C = ns.Config
    local f = C.frame
    rawset(f, "GetWidth", function() return 1280 end)
    local page = C:Show("NamePlates")
    assert(page.pinned:GetScale() <= 1, "the preview is not fitted")
    rawset(f, "GetWidth", nil)
    -- stages wider than the dock scale down instead of clipping
    local stage = ns.Previews:Create("nameplate", env.CreateFrame("Frame"), ns.modules.NamePlates, {})
    assert(stage:Fit(300) < 1 and stage:Fit(900) == 1, "stage:Fit does not scale a wide preview")
end)
-- Home: the banner says the worst news first, shows the player's own frame, and its dots wear a theme
try("home", function()
    local C = ns.Config
    local home = C:Show("home")
    local hero = home.hero
    assert(hero.stage.frame and hero.stage.frame.kind == "unitframe", "the player's own frame")
    assert(#hero.stage.dots == #C.PRESETS, "one dot for each theme")
    local toggles = 0
    for _, c in ipairs(home.cards) do assert(c.toggle, c.module.key .. " has no switch on Home"); toggles = toggles + 1 end
    assert(toggles >= 20, "only " .. toggles .. " modules on Home")
    local m = ns.modules.Chat
    local was = m.state
    m.state = "errored"; home:Refresh()
    assert(hero.said[2] == "state.danger", "a stopped module is the first thing Home says")
    m.state = was; home:Refresh()
    local before = C:CurrentTheme()
    local dot = hero.stage.dots[4]
    dot:GetScript("OnClick")(dot)
    assert(C:CurrentTheme() == C.PRESETS[4].key and dot.inUse, "a click wears the theme")
    C:UndoPreset()
    assert(C:CurrentTheme() == before, "and Undo takes it off")
end)

for _, e in ipairs(events) do fire(unpack(e)) end
-- A value written the way WoW writes SavedVariables (sorted keys, array items marked "-- [n]").
local function savedVariable(name, value)
    local out = { name .. " = " }
    local function emit(v, depth)
        local t = type(v)
        if t == "string" then out[#out + 1] = ("%q"):format(v):gsub("\\\n", "\\n")
        elseif t ~= "table" then out[#out + 1] = tostring(v)
        else
            local pad = ("\t"):rep(depth + 1)
            out[#out + 1] = "{\n"
            local keys = {}
            for k in pairs(v) do if type(k) == "string" then keys[#keys + 1] = k end end
            table.sort(keys)
            for _, k in ipairs(keys) do
                out[#out + 1] = pad .. ("[%q] = "):format(k)
                emit(v[k], depth + 1)
                out[#out + 1] = ",\n"
            end
            for i, item in ipairs(v) do
                out[#out + 1] = pad
                emit(item, depth + 1)
                out[#out + 1] = (", -- [%d]\n"):format(i)
            end
            out[#out + 1] = ("\t"):rep(depth) .. "}"
        end
    end
    emit(value, 0)
    out[#out + 1] = "\n"
    return table.concat(out)
end

-- Sim: item export, request shape, and importing what the app writes (uploader/testdata/sim_results.lua is
-- rendered by the Go writer and checked by its tests, so this is the shared file contract)
retailTry("sim", function()
    local M, X = ns.modules.Sim, ns.SimExport
    assert(M and X and M.db.mode == "compare", "sim defaults")
    local function link(fields, name)
        return ("|cffa335ee|Hitem:%s|h[%s]|h|r"):format(table.concat(fields, ":"), name)
    end
    -- id enchant gem1-4 suffix unique level spec mask context | 3 bonus IDs | 2 modifiers | relics, crafter
    local ring = link({ 212400, 7334, 213743, "", "", "", "", "", 90, 63, "", 13, 3, 10390, 11977, 1520,
        2, 9, 90, 29, 36, "", "", "", "" }, "Band of Tests")
    local saved = { C_TradeSkillUI = env.C_TradeSkillUI }
    rawset(env, "C_TradeSkillUI", { GetItemCraftedQualityByItemInfo = function() return 5 end })
    assert(X.Key(ring) == "212400:1520:10390:11977", "item key: " .. tostring(X.Key(ring)))
    local line = X.ItemLine(ring)
    assert(line == ",id=212400,enchant_id=7334,gem_id=213743,bonus_id=10390/11977/1520,drop_level=90,crafted_stats=36,crafting_quality=5",
        "item line: " .. tostring(line))
    assert(X.Split("|Hspell:1|h") == nil and X.ItemLine("junk") == nil, "non-item links must not export")
    -- a full profile and a compare request from stubbed character, equipment and bags
    local old = { link = ring, slot = 11 }
    local plain = link({ 190000, "", "", "", "", "", "", "", 90, 63, "", 13, 1, 1520, 0 }, "Old Ring")
    old.link = plain
    local stub = {
        UnitClass = function() return "Mage", "MAGE", 8 end, UnitRace = function() return "Void Elf", "VoidElf", 29 end,
        UnitLevel = function() return 90 end, GetCurrentRegionName = function() return "EU" end,
        GetProfessions = function() return nil end, CanDualWield = function() return false end,
        GetInventoryItemLink = function(_, slot) return slot == 11 and plain or nil end,
        C_SpecializationInfo = { GetSpecialization = function() return 2 end,
            GetSpecializationInfo = function() return 63 end },
        C_ClassTalents = { GetActiveConfigID = function() return 1 end },
        C_Traits = { GenerateImportString = function() return "CABBBBtest" end },
        ItemLocation = { CreateFromEquipmentSlot = function(_, slot) return { slot = slot } end,
            CreateFromBagAndSlot = function(_, bag, slot) return { bag = bag, bagSlot = slot } end },
        C_Item = { DoesItemExist = function(loc) return loc.slot == 11 or loc.bag == 0 end,
            GetItemLink = function(loc) return loc.slot == 11 and plain or ring end,
            GetCurrentItemLevel = function(loc) return loc.slot and 250 or 263 end,
            GetItemInfoInstant = function(l) return l:find("212400") and 212400 or 190000, nil, nil, "INVTYPE_FINGER", 1, 4, 0 end,
            GetItemQualityByID = function() return 4 end, GetItemInfo = function() return nil end },
        C_Container = { GetContainerNumSlots = function(bag) return bag == 0 and 1 or 0 end,
            GetContainerItemInfo = function(bag) return bag == 0 and { hyperlink = ring, itemID = 212400 } or nil end },
        C_PlayerInfo = { CanUseItem = function() return true end },
    }
    for k, v in pairs(stub) do saved[k] = rawget(env, k); rawset(env, k, v) end
    local profile = X.Profile()
    assert(profile and profile:find('mage="Tester"', 1, true) and profile:find("spec=fire", 1, true)
        and profile:find("race=void_elf", 1, true) and profile:find("talents=CABBBBtest", 1, true)
        and profile:find("finger1=,id=190000", 1, true), "profile:\n" .. tostring(profile))
    local bag = M:BagItems()
    assert(#bag == 1 and bag[1].key == "212400:1520:10390:11977" and bag[1].slot == "finger", "bag gear")
    M.prepared = nil
    assert(select(2, M:Prepare()) == "SIM_ERR_NOTHING", "a compare with nothing ticked was accepted")
    M:Toggle(bag[1].key, true)
    assert(M:SetCount("compare", M:SelectedItems(bag), M:Equipped()) == 2, "a ring compares in both finger slots")
    local id = M:Prepare()
    local req = id and env.VortexUISimDB.requests[id]
    assert(req and req.char == "Tester-Realm" and req.mode == "compare" and #req.items == 1 and #req.equipped == 1
        and req.fight.style == "Patchwerk" and req.items[1].line == line, "request shape")
    assert(M:Status() == "ready", "a prepared request should be ready to send")
    -- the request as WoW saves it, for the app's tests (uploader/testdata/sim_request.lua, read by
    -- TestAddonRequest); VUI_UPDATE_FIXTURES=1 rewrites it
    local fixture = env.CopyTable(req)
    fixture.id, fixture.created = "68f8e510c0ffee", 1761130000
    local sv = savedVariable("VortexUISimDB", { schema = 1, requests = { [fixture.id] = fixture } })
    local path = "uploader/testdata/sim_request.lua"
    if os.getenv("VUI_UPDATE_FIXTURES") == "1" then
        local f = assert(io.open(path, "wb"))
        f:write(sv)
        f:close()
    end
    local f = assert(io.open(path, "rb"), path .. " is missing; run with VUI_UPDATE_FIXTURES=1")
    assert(f:read("*a") == sv, path .. " is stale; run with VUI_UPDATE_FIXTURES=1")
    f:close()
    M.prepared = nil
    assert(M:Status() == "sent", "a request on disk should be sent")
    -- what the app writes: a done compare and a failure, imported once
    rawset(env, "time", function() return 1761130000 + 600 end)
    local chunk = assert(loadfile("uploader/testdata/sim_results.lua"))
    setfenv(chunk, env)
    chunk()
    assert(M:Import() == 2 and env.VortexUISimResults == nil, "results not imported")
    env.VortexUISimResults = nil
    local hist = M:History()
    assert(#hist == 2 and hist[1].state == "done" and hist[1].sets[2].label == "Band of | Tests", "history")
    assert(hist[2].error:find("no talents", 1, true), "the failure text was lost")
    -- the request answered by the fixture is closed (its id differs, so the open one stays)
    assert(env.VortexUISimDB.requests[id], "an unrelated request was closed")
    M.index = nil
    local r = M:ItemResult(ring)
    assert(r and r.pct == 0.42 and r.delta == 960, "item result from the sim")
    assert(M:Describe(r):find("+0.4%", 1, true), "describe: " .. M:Describe(r))
    assert(M:ItemResult(plain) == nil, "an item that was not simmed has no result")
    chunk()
    assert(M:Import() == 0, "the same results imported twice")
    rawset(env, "time", function() return 1761130000 + 40 * 86400 end)
    env.VortexUISimDB.imported = {}
    chunk()
    assert(M:Import() == 0, "results older than the import marks came back")
    rawset(env, "time", function() return 1761130000 + 600 end)
    M:Delete(hist[2].id)
    assert(#M:History() == 1, "delete")
    M:Cancel()
    assert(M:Status() == "idle", "cancel")
    rawset(env, "time", nil)
    M.selected = {}
    for k, v in pairs(saved) do rawset(env, k, v) end
end)

-- action bars (plan v2 S7): pure layout, state drivers, paging macro, short keys, fading, items, glow, depth
try("action bars layout", function()
    local M = ns.modules.ActionBars
    local b = { buttons = 12, rows = 2, width = 40, height = 30, square = false, spacingX = 2, spacingY = 4,
        grow = "RIGHT", wrap = "DOWN", order = "normal" }
    local pts, w, h, bw, bh = M.Layout(b, 12)
    assert(#pts == 12 and w == 6 * 40 + 5 * 2 and h == 2 * 30 + 4 and bw == 40 and bh == 30, "2x6 grid size")
    assert(pts[1][1] == 0 and pts[1][2] == 0 and pts[7][1] == 0 and pts[7][2] == 34, "second row starts under the first")
    b.grow, b.wrap = "LEFT", "UP"
    pts = M.Layout(b, 12)
    assert(pts[1][1] == 5 * 42 and pts[1][2] == 34, "LEFT/UP should start bottom right")
    b.grow, b.wrap, b.rows, b.square = "DOWN", "DOWN", 1, true
    pts, w, h = M.Layout(b, 3)
    assert(w == 40 and h == 3 * 40 + 2 * 4 and pts[3][2] == 88, "vertical bars stack and square uses the width")
    b.order = "reversed"
    pts = M.Layout(b, 3)
    assert(pts[1][2] == 88 and pts[3][2] == 0, "reversed order fills from the last slot")
    assert(#M.Layout(b, 0) == 0, "zero buttons")
    assert(M.BarsEngine.Encode({ { 0, 0 }, { 42.5, -3 } }) == "0.00,0.00;42.50,-3.00;", "snippet encoding")
    -- the restricted snippet's own pattern reads every encoded point back
    local n = 0
    for x, y in ("0.00,0.00;42.50,-3.00;"):gmatch("([%-%d%.]+),([%-%d%.]+);") do n = n + 1; assert(tonumber(x) and tonumber(y)) end
    assert(n == 2, "LAYOUT snippet pattern does not parse the encoding")
    assert(M.BarsEngine.Flyout({ grow = "RIGHT" }, 0, 100, 1024, 768) == "UP", "flyouts near the bottom open up")
    assert(M.BarsEngine.Flyout({ grow = "DOWN" }, 1000, 0, 1024, 768) == "LEFT", "flyouts near the right open left")
end)
try("action bars drivers", function()
    local M = ns.modules.ActionBars
    local vis = { combat = true, ooc = true, hideVehicle = true, macro = "" }
    local d = M.VisibilityDriver({ vis = vis })
    assert(d == "[petbattle] hide; [vehicleui] hide; [overridebar] hide; show", d)
    vis.ooc, vis.hideVehicle = false, false
    assert(M.VisibilityDriver({ vis = vis }, "pet") == "[petbattle] hide; [nopet] hide; [combat] show; hide", "pet combat")
    vis.macro = "  [mod:alt] show; hide "
    assert(M.VisibilityDriver({ vis = vis }):find("; %[mod:alt%] show; hide$"), "a custom macro replaces the rules")
    local p = M.PageDriver({ possess = true, forms = true, sky = true, shift = 2, ctrl = 0, alt = 9 })
    assert(p:find("^%[vehicleui%] vehicle; %[overridebar%] override; %[possessbar%] possess; %[shapeshift%] temp; "), p)
    assert(p:find("[mod:shift] 2", 1, true) and not p:find("mod:alt", 1, true), "modifier pages are range checked")
    assert(p:find("[bar:2] p2", 1, true) < p:find("[bonusbar:1] b1", 1, true), "manual pages win over form pages")
    assert(p:find("[bonusbar:5] b5", 1, true) and p:find("; p1$"), "skyriding and the default page")
    assert(not M.PageDriver({ sky = true }, false):find("bonusbar:5", 1, true), "skyriding without the feature")
    local up = M.BarsEngine.PageMacro(1)
    assert(up == "/changeactionbar [bar:1] 2; [bar:2] 3; [bar:3] 4; [bar:4] 5; [bar:5] 6; 1", up)
    assert(M.BarsEngine.PageMacro(-1):find("^/changeactionbar %[bar:1%] 6; "), "page down wraps to 6")
    local v = { alpha = 1, fade = true, oocAlpha = 0.4, mouseover = false }
    assert(M.TargetAlpha(v, {}) == 0.4 and M.TargetAlpha(v, { combat = true }) == 1, "fade out of combat")
    assert(M.TargetAlpha(v, { active = true }) == 1, "a target or a cast does not bring a faded bar back")
    v.keepActive = false
    assert(M.TargetAlpha(v, { active = true }) == 0.4, "Show while active off still brings the bar back")
    v.keepActive = nil
    v.mouseover = true
    assert(M.TargetAlpha(v, { combat = true }) == 0 and M.TargetAlpha(v, { hover = true }) == 1, "mouseover")
    assert(M.TargetAlpha(v, { reveal = true }) == 1, "dragging a spell reveals the bars")
    local linked = { alpha = 1, linked = true }
    assert(M.TargetAlpha(linked, {}) == 0 and M.TargetAlpha(linked, { hover = true }) == 1, "linked bars: one mouseover group")
    linked.fade, linked.oocAlpha = true, 0.5
    assert(M.TargetAlpha(linked, {}) == 0.5, "linked bars with fade fade instead of hiding")
    assert(M.ShortKey("SHIFT-BUTTON4") == "S-M4" and M.ShortKey("CTRL-ALT-NUMPAD5") == "C-A-N5", "short keys")
    assert(M.ShortKey("MOUSEWHEELUP") == "WU" and M.ShortKey("Q") == "Q" and M.ShortKey("") == nil, "short keys 2")
    local ids = M.ParseItems("5512, 5512 ;abc 171267\n0")
    assert(#ids == 2 and ids[1] == 5512 and ids[2] == 171267, "item list parsing")
    local G = ns.Glow
    local x, y, side = G.Perimeter(0, 40, 20); assert(x == 0 and y == 0 and side == "top", "perimeter start")
    x, y, side = G.Perimeter(50, 40, 20); assert(x == 40 and y == 10 and side == "right", "perimeter right")
    x, y, side = G.Perimeter(110, 40, 20); assert(x == 0 and y == 10 and side == "left", "perimeter wraps")
    local owner = env.CreateFrame("Button")
    for _, style in ipairs({ "pixel", "autocast", "button" }) do
        G:Show(owner, style, 1, 1, 0, 1)
        assert(G:IsShown(owner), style .. " glow did not show")
        G:Hide(owner)
        assert(not G:IsShown(owner), style .. " glow did not hide")
    end
    -- a button of a sample is dressed before it is put down: its glow is drawn at the size it has, not at none
    owner:SetSize(40, 40)
    local glow = G:Show(owner, "pixel", 1, 1, 0, 1)
    assert(glow.dashes[1]:GetWidth() > 2 and glow.dashes[1]:GetHeight() == 2, "a glow on a button without a place is not drawn")
    G:Hide(owner)
end)
try("action bars engine", function()
    local M = ns.modules.ActionBars
    local B = M.BarsEngine
    assert(M.DEFAULTS.mode == "vortex", "Vortex bars are the default (" .. tostring(M.db.mode) .. ")")
    for _, def in ipairs(M.BARS) do
        assert(M.db.bars[def.key] and M.DEFAULTS.bars[def.key], "bar " .. def.key .. " has no saved shape")
        assert(B.Shown(def, M.db.bars[def.key]) <= def.count, "more buttons than the bar holds")
    end
    for _, key in ipairs({ "bar1", "bar2", "bar3" }) do M:RefreshBar(key) end
    M:RefreshButtons(); M:RefreshItems(); M:RefreshExtras(); M:Refresh()
    assert(M:FeedbackColor("range") and M:BorderColor(), "feedback colours")
    -- Layout mode writes bar positions through the store delegate
    local mv = ns.modules.Movers
    local e
    for _, it in ipairs(mv and mv:GetEntries() or {}) do if it.key == "ab.bar2" then e = it end end
    if M:IsVortex() then assert(e and e.store, "bar 2 is not in Layout mode") end
    if e and e.store then
        e.store.set({ point = "BOTTOM", x = 10, y = 333 })
        assert(M.db.bars.bar2.y == 333 and M.db.bars.bar2.x == 10, "a moved bar did not save its offset")
        e.store.reset()
        local d2 = M.DEFAULTS.bars.bar2
        assert(M.db.bars.bar2.y == d2.y and M.db.bars.bar2.x == d2.x, "resetting a bar did not restore the default")
    end
    -- cooldown numbers follow the icon size when scaling is on
    local C = ns.modules.CooldownText
    local size, scale = C.db.size, C.db.scale
    C.db.size, C.db.scale = 16, true
    assert(C:SizeFor(36) == 16 and C:SizeFor(18) == 8 and C:SizeFor(72) == 32 and C:SizeFor(200) == 32, "SizeFor")
    C.db.scale = false
    assert(C:SizeFor(72) == 16, "SizeFor without scaling")
    C.db.size, C.db.scale = size, scale
end)
try("action bars depth", function()
    local Config = ns.Config
    for key, target in pairs({ ActionBars = 112, CooldownText = 12 }) do
        local n = Config.CountSettings(ns.options[key])
        assert(n >= target, ("%s has %d of %d settings"):format(key, n, target))
    end
end)


-- unit frames (S8): tag compiler, number breakpoints, pure geometry, Vortex frames, movers, cast bar hook, depth
try("unit frame tags", function()
    local M = ns.modules.UnitFrames
    local c = M.CompileTags("[name] 100% [health:percent]", 1)
    assert(c.fmt == "%s 100%% %.1f%%", "tag format: " .. tostring(c.fmt))
    assert(#c.getters == 2 and not c.empty, "tag getters")
    assert(M.CompileTags("[nope]", 0).fmt == "[nope]", "unknown tags stay literal")
    assert(M.CompileTags("", 0).empty, "an empty tag string is empty")
    assert(M.CompileTags("[name]", 0) == M.CompileTags("[name]", 0), "compiled tags are cached")
    local many = M.CompileTags(("[name]"):rep(12), 0)
    assert(#many.getters == M.MAX_TAG_VALUES, "more than 8 values are dropped")
    for _, name in ipairs(M.TAG_LIST) do assert(M.TAGS[name], "listed tag missing: " .. name) end
end)
-- tools/gen_tocs.py writes no WoW Forever file list for a plugin that is a retail feature as a whole
try("only the plugins a game can use are installed", function()
    for _, p in ipairs(ns.Plugins.list) do
        assert((LOD[p.addon] ~= nil) == ns:Supports(p.feature), p.addon .. (LOD[p.addon] and " is installed for nothing" or " is not installed"))
    end
end)
-- A builder never lifts or lowers a sample: its layer is that of the window it is shown in (the group sample lay behind the settings)
try("samples stay on the settings window", function()
    local keep, moved = rawget(frameMethods, "SetFrameStrata"), {}
    frameMethods.SetFrameStrata = function(self, s) moved[self] = s end
    local ok, err = pcall(function()
        for _, key in ipairs({ "UnitFrames", "GroupFrames", "CastBars", "NamePlates", "Auras" }) do
            local page = ns.Config:Show(key)
            for _, e in ipairs(page.scope and page.scope.all or { false }) do
                if e then page:SelectUnit(e.value) end
                page.preview:Redraw()
            end
            for frame, strata in pairs(moved) do
                local p = frame
                while p and p ~= page.preview do p = Geo.parent[p] end
                assert(not p, key .. ": a sample frame was put on " .. tostring(strata))
            end
        end
    end)
    frameMethods.SetFrameStrata = keep
    assert(ok, err)
end)
try("names are written in every alphabet", function()
    local Skin, Media = ns.Skin, ns.Media
    local keep, game, made = rawget(env, "CreateFontFamily"), rawget(env, "GameFontNormal"), {}
    rawset(env, "CreateFontFamily", function(name, members) made[#made + 1] = members; return { family = name } end)
    rawset(env, "GameFontNormal", { GetFontObjectForAlphabet = function(_, a) return { GetFont = function() return "Fonts\\" .. a, 12, "" end } end })
    local w = { font = {}, color = { 1, 0, 0, 1 }, shadow = { 0, 0, 0, 0.9 }, side = "LEFT" }
    local fs = { GetFont = function() return unpack(w.font) end, SetFont = function(_, ...) w.font = { ... }; w.object = nil end,
        GetFontObject = function() return w.object end, GetTextColor = function() return unpack(w.color) end, SetTextColor = function(_, ...) w.color = { ... } end,
        GetShadowColor = function() return unpack(w.shadow) end, SetShadowColor = function(_, ...) w.shadow = { ... } end,
        GetShadowOffset = function() return unpack(w.offset or { 0, 0 }) end, SetShadowOffset = function(_, ...) w.offset = { ... } end,
        GetJustifyH = function() return w.side end, SetJustifyH = function(_, v) w.side = v end, GetJustifyV = function() return "MIDDLE" end, SetJustifyV = function() end,
        SetFontObject = function(_, o) w.object, w.color, w.shadow, w.side = o, { 1, 1, 1, 1 }, { 0, 0, 0, 0 }, "CENTER" end }
    local ok, err = pcall(function()
        Skin:TextSpec(fs, { size = 13, font = "BarlowBold", outline = "OUTLINE", shadow = true }, "unit")
        local m = made[1]
        assert(#made == 1 and w.object and #m == 5, "a name wears a family of five alphabets")
        assert(m[1].file == Media:Get("BarlowBold").path and m[1].height == 13 and m[1].flags == "OUTLINE", "Latin in the player's face")
        assert(m[2].file == Media:Get("PTSansNarrowBold").path, "a face without Cyrillic: " .. m[2].file)
        assert(m[3].file == "Fonts\\korean" and m[4].file == "Fonts\\simplifiedchinese" and m[5].height == 13, "the rest is the game's")
        assert(w.color[2] == 0 and w.side == "LEFT" and w.shadow[4] == 0.9, "colour, side and shadow stay")
        Skin:TextSpec(fs, { size = 13, font = "BarlowBold", outline = "OUTLINE" }, "unit")
        assert(#made == 1, "one family for one look")
        Skin:TextSpec(fs, { size = 14 }, "unit")
        assert(#made == 2 and made[2][1].file == made[2][2].file, "Vortex's own font has both")
        fs:SetFont("Interface\\AddOns\\Other\\Face.ttf", 12, ""); Skin:Names(fs)
        assert(made[3][2].file == "Fonts\\russian", "another addon's face: the game's Cyrillic")
        Skin:TextSpec(fs, { size = 13 }, "number")
        assert(#made == 3 and not w.object, "a number needs no family")
        rawset(env, "CreateFontFamily", function() error("no") end)
        Skin:TextSpec(fs, { size = 99 }, "unit")
        assert(w.font[2] == 99 and not w.object, "where the client makes none, the face alone")
    end)
    rawset(env, "CreateFontFamily", keep); rawset(env, "GameFontNormal", game)
    assert(ok, err)
end)
try("numbers are written in one place", function()
    local N = ns.Numbers
    local data = N.AbbrevOptions(1).breakpointData
    assert(#data == 8 and data[1].breakpoint == 1e13 and data[2].fractionDivisor == 10, "abbreviation breakpoints")
    assert(N.AbbrevOptions(0).breakpointData[2].fractionDivisor == 1, "no-decimal breakpoints")
    -- a plain number is rounded first, a secret one goes to the game's own code as it is and is never looked at
    local keep, secret, seen = rawget(env, "BreakUpLargeNumbers"), {}, nil
    local keepSecret = ns.Secret.IsSecret
    ns.Secret.IsSecret = function(v) return v == secret end
    rawset(env, "BreakUpLargeNumbers", function(v) seen = v; return "B" end)
    local a = N.Text(26800.7, "full"); local plain = seen
    local b = N.Text(secret, "full"); local raw = seen
    rawset(env, "BreakUpLargeNumbers", keep); ns.Secret.IsSecret = keepSecret
    assert(a == "B" and plain == 26801 and b == "B" and raw == secret, "whole numbers with separators")
end)
try("unit frame geometry", function()
    local M = ns.modules.UnitFrames
    local u = M.db.units.player
    local g = M.Geometry({ width = 200, height = 40, portrait = "game", portraitPos = "left",
        powerBar = { show = "always", height = 8, position = "inside", gap = 1 } })
    assert(g.portrait[3] == 40 and g.health[1] == 41 and g.health[3] == 159, "portrait on the left")
    assert(g.power[2] == 32 and g.power[4] == 8 and g.health[4] == 31, "inside power bar")
    g = M.Geometry({ width = 200, height = 40, portrait = "hide", powerBar = { show = "off", height = 8 } })
    assert(not g.portrait and not g.power and g.health[3] == 200, "no portrait, no power")
    local pips = M.Pips(5, 100, 2)
    assert(#pips == 5 and pips[1][2] == 18 and pips[5][1] + pips[5][2] == 100, "pips fill the width")
    assert(M.ClassPowerKind("ROGUE") == "ComboPoints" and M.ClassPowerKind("DRUID", nil, "ENERGY") == "ComboPoints"
        and M.ClassPowerKind("DRUID", nil, "MANA") == nil
        and (ns.flavor == "forever" or M.ClassPowerKind("MONK", 268) == "Stagger") -- (no Monks on Forever)
        and M.ClassPowerKind("WARRIOR") == nil, "class power kinds")
    assert(M.KeyOf("boss3") == "boss" and M.KeyOf("targettarget") == "targettarget" and M.KeyOf("raid1") == nil, "KeyOf")
    assert(u.enabled and M.DEFAULTS.units.arena.enabled == false, "arena frames are off by default")
end)
try("unit frames vortex", function()
    local M = ns.modules.UnitFrames
    assert(M:IsVortex(), "Vortex frames are the default")
    for _, key in ipairs({ "player", "target", "targettarget", "focus", "focustarget", "pet", "boss" }) do
        local list = M.frames[key]
        assert(list and list[1] and list[1].layoutDone, key .. " frame was not built")
        assert(list[1].watched, key .. " is not a secure unit button")
    end
    assert(#M.frames.boss == 5, "five boss frames")
    for _, f in ipairs(M.frames.arena or {}) do assert(not f.watched, "an arena frame is watched while off") end
    local movers = ns:GetModule("Movers")
    local e = movers and movers:GetEntry("uf.player")
    assert(e and e.store and e.store.active(), "the player frame has no mover")
    local st = e.store.get()
    e.store.set({ point = st.point, x = st.x + 5, y = st.y }); assert(M.db.units.player.x == st.x + 5, "mover set")
    e.store.reset(); assert(M.db.units.player.x == M.DEFAULTS.units.player.x, "mover reset")
    assert(M:CastBarAnchor("target") and M:CastBarAnchor("boss", 3), "no cast bar anchor for S9")
    -- a sample frame builds, lays out and updates with every element on
    local f = M:Build(env.UIParent, "target", { sample = M.SampleData("target", 1) })
    M:Layout(f); M:UpdateAll(f)
    local u = M.db.units.target
    for _, mode in ipairs({ "class", "reaction", "health", "fixed", "theme" }) do u.bar.color = mode; M:UpdateHealth(f, M.Sample) end
    for _, mode in ipairs({ "model", "class", "hide", "game" }) do u.portrait = mode; M:Layout(f); M:UpdatePortrait(f, M.Sample) end
    u.bar.color = M.DEFAULTS.units.target.bar.color
    local p = M:Build(env.UIParent, "player", { sample = M.SampleData("player", 1) })
    M:Layout(p); M:UpdateAll(p)
    for _, n in ipairs({ "full", "asian", "short" }) do M.db.numbers = n; assert(M:Number(12345) ~= nil, "number " .. n) end
    assert(M:ShowTest(true) and M.testShown and M.frames.boss[2].sample, "Vortex test frames")
    assert(M:ShowTest(false) and not M.testShown and not M.frames.boss[2].sample, "Vortex test frames did not hide")
end)
try("unit frames blizzard fallback", function()
    local M = ns.modules.UnitFrames
    M.db.mode = "blizzard"
    assert(M:ShowTest(true) and M.testShown, "Blizzard-mode test frames")
    assert(M:ShowTest(false) and not M.testShown, "Blizzard-mode test frames did not hide")
    M:RefreshBlizzard(); M:UpdateBlizzardRange()
    M.db.mode = "vortex"
end)
try("unit frames depth (S8)", function()
    local n = ns.Config.CountSettings(ns.options.UnitFrames)
    assert((n >= 359 or not RETAIL), ("UnitFrames has %d of 359 settings"):format(n))
    print(("  UnitFrames settings: %d"):format(n))
end)

-- cast bars (S9): pure helpers, Vortex bars and parking, anchors, test casts, live cast events, depth
try("cast bar helpers", function()
    local M = ns.modules.CastBars
    assert(M.FormatTime("remaining", 1, 1.25, 3) == "1.2" or M.FormatTime("remaining", 1, 1.25, 3) == "1.3", "remaining")
    assert(M.FormatTime("both", 0, 1, 3) == "1 / 3" and M.FormatTime("elapsedTotal", 1, 1, 3) == "2.0 / 3.0", "both / elapsed")
    assert(M.FormatTime("none", 1, 1, 3) == "" and M.FormatTime("elapsed", 0, 0.4, 2) == "2", "none / elapsed")
    local t = M.ParseTicks("15407:4, 5143=3 junk 99:0 12:31")
    assert(t[15407] == 4 and t[5143] == 3 and t[99] == nil and t[12] == nil, "tick list parsing")
    M.db.customTicks = "15407:4"
    assert(M:TickCount(15407) == 4 and M:TickCount(5143) == M.TICKS[5143] and M:TickCount(1) == nil, "custom ticks override")
    M.db.customTicks = ""
    local o = M.TickOffsets(4, 200)
    assert(#o == 3 and o[1] == 50 and o[3] == 150 and #M.TickOffsets(1, 200) == 0, "tick offsets")
    local st = M.StageOffsets({ 0.25, 0.25, 0.5 }, 100)
    assert(#st == 2 and st[1] == 25 and st[2] == 50, "empower stage offsets")
    assert(M.LatencyShare(100, 2) == 0.05 and M.LatencyShare(5000, 2) == 1 and M.LatencyShare(nil, 2) == 0, "latency share")
    assert(M.CutName("Pyroblast", 4) == "Pyro…" and M.CutName("Pyro", 0) == "Pyro", "name cut")
    local g = M.Geometry({ icon = "left", iconGap = 2 }, 200, 20)
    assert(g.icon[3] == 20 and g.bar[1] == 22 and g.bar[3] == 178, "icon inside on the left")
    g = M.Geometry({ icon = "right", iconDetached = true, iconSize = 30, iconGap = 4 }, 200, 20)
    assert(g.icon[1] == 204 and g.icon[2] == -5 and g.bar[3] == 200, "detached icon on the right")
    assert(not M.Geometry({ icon = "off" }, 200, 20).icon, "no icon")
    assert(M.KeyOf("boss2") == "boss" and M.KeyOf("player") == "player" and M.KeyOf("raid1") == nil, "KeyOf")
    for _, kind in ipairs({ "cast", "channel", "locked", "notReady", "interrupted", "success" }) do
        assert(M:StateColor("target", kind), "state colour " .. kind)
    end
end)
try("cast bars vortex", function()
    local M = ns.modules.CastBars
    assert(M:IsVortex(), "Vortex cast bars are the default")
    for _, key in ipairs(M.KEYS) do
        local list = M.bars[key]
        assert(list and #list == (M.COUNT[key] or 1), key .. " bars were not built")
        assert(list[1].layoutDone, key .. " bar was not laid out")
    end
    assert(M:Owns("player") and M:Owns("target") and M:Owns("boss"), "the module owns its bars")
    local movers = ns:GetModule("Movers")
    local e = movers and movers:GetEntry("cb.player")
    assert(e and e.store, "the player cast bar has no mover")
    local before = M.db.bars.player.x
    local st = e.store.get()
    e.store.set({ point = st.point, x = st.x + 7, y = st.y }); assert(M.db.bars.player.x == st.x + 7, "mover set")
    e.store.reset(); assert(M.db.bars.player.x == before or M.db.bars.player.x == M.DEFAULTS.bars.player.x, "mover reset")
    assert(M.AnchorOf("target", 1), "the target bar should sit on the Unit Frames anchor")
    M.db.bars.target.attach = "free"; M:Refresh()
    assert(not M.AnchorOf("target", 1), "a free bar must not use the anchor")
    M.db.bars.target.attach = "frame"; M:Refresh()
    -- test casts on every bar, then off again
    assert(M:ShowTest(true) and M.testShown and M.bars.boss[3].sample, "test casts")
    for _, key in ipairs(M.KEYS) do
        for _, f in ipairs(M.bars[key]) do M.OnBarUpdate(f, 0.2); M.OnBarUpdate(f, 5) end
    end
    assert(M:ShowTest(false) and not M.testShown and not M.bars.boss[3].sample, "test casts did not stop")
    -- the preview path: a frozen sample on a free-standing bar, the interrupted flash, every time format
    local f = M:BuildBar(env.UIParent, "target", { preview = true })
    for _, kind in ipairs(M.TIME_FORMATS) do
        M.db.bars.target.timeFormat = kind
        M:LayoutBar(f, 200, 18)
        M:StartSample(f, { kind = "channel", total = 3, elapsed = 1, kick = 0.5, frozen = true, ticks = 5 })
    end
    M.db.bars.target.timeFormat = "remaining"
    f.sample = nil; M:EndCast(f, "interrupted"); M:EndCast(f, "success")
    local p = M:BuildBar(env.UIParent, "player", { preview = true })
    M:LayoutBar(p, 200, 18)
    M:StartSample(p, { kind = "empower", total = 3, elapsed = 1, stages = { 0.3, 0.3, 0.4 }, frozen = true })
    M:StartSample(p, { kind = "channel", total = 3, elapsed = 1, ticks = 5, latency = 0.1, frozen = true })
    -- live events: the stub client returns opaque values for every cast query; nothing may error
    for _, ev in ipairs(M.CAST_EVENTS) do M:OnCastEvent(M.bars.target[1], ev, "target") end
    M:OnCastEvent(M.bars.player[1], "UNIT_SPELLCAST_START", "player")
    M:OnCastEvent(M.bars.player[1], "UNIT_SPELLCAST_STOP", "player")
    for _, ev in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UNIT_PET", "INSTANCE_ENCOUNTER_ENGAGE_UNIT",
        "ARENA_OPPONENT_UPDATE", "PLAYER_ENTERING_WORLD" }) do fire(ev, "player") end
end)
try("cast bars blizzard fallback", function()
    local M = ns.modules.CastBars
    M.db.mode = "blizzard"
    assert(M:ShowTest(true) and M:ShowTest(false), "Blizzard-mode test casts")
    M:RefreshBlizzard()
    M.db.mode = "vortex"
end)
try("cast bars depth (S9)", function()
    local n = ns.Config.CountSettings(ns.options.CastBars)
    assert(n >= 105, ("CastBars has %d of 105 settings"):format(n))
    print(("  CastBars settings: %d"):format(n))
end)
-- auras (S9): header attributes, slots, time formats, headers and buttons, test auras, depth
try("aura helpers", function()
    local M = ns.modules.Auras
    local h = M:Header("buffs")
    local f = M.Flow(h)
    assert(f.point == "TOPRIGHT" and f.horizontal == "Left" and f.vertical == "Down", "buffs flow left and down")
    assert(f.lineSize == h.perRow * h.size + (h.perRow - 1) * h.hSpacing, "rows wrap after perRow buttons")
    local method, dir = M.SortMethod({ sort = "TIME", separateOwn = 1, direction = "+" })
    assert(method == "Expiration" and dir == "Normal", "time, own first")
    method, dir = M.SortMethod({ sort = "NAME", separateOwn = 0, direction = "-" })
    assert(method == "NameOnly" and dir == "Reverse", "name, mixed, reversed")
    assert(M.SortMethod({ sort = "INDEX", separateOwn = 0 }) == "AuraInstanceIDOnly", "applied order")
    local up = { size = 30, perRow = 4, rows = 2, hSpacing = 2, vSpacing = 10, growth = "RIGHT", wrap = "UP" }
    local point, x, y = M.Layout(up)
    assert(point == "BOTTOMLEFT" and x == 32 and y == 40, "right and up")
    local slots = M.Slots(up, 6)
    assert(#slots == 6 and slots[5][1] == 0 and slots[5][2] == 40 and slots[4][1] == 96, "slots wrap")
    assert(#M.Slots(up, 20) == 8, "slots stop at rows x per row")
    local w, ht = M.HolderSize(up)
    assert(w == 126 and ht == 70, "holder size")
    assert(ns.AuraTime.Text("short", 5, 7300) == "3h" and ns.AuraTime.Text("short", 5, 125) == "3m", "short hours/minutes")
    assert(ns.AuraTime.Text("short", 5, 4.25) == "4.2" or ns.AuraTime.Text("short", 5, 4.25) == "4.3", "tenths")
    assert(ns.AuraTime.Text("clock", 0, 3723) == "1:02:03" and ns.AuraTime.Text("clock", 0, 245) == "4:05", "clock")
    assert(ns.AuraTime.Text("seconds", 0, 844.2) == "845" and ns.AuraTime.Text("short", 0, 0) == "", "seconds / none")
    assert(#ns.AuraTime.Breakpoints("short", 5) >= 3, "duration breakpoints")
    M.db.shape = "wide"; assert(M.Height({ size = 40 }) == 28, "wide buttons"); M.db.shape = "square"
end)
try("auras vortex", function()
    local M = ns.modules.Auras
    assert(M:IsVortex(), "Vortex auras are the default")
    assert(M.containers.buffs and M.containers.debuffs and M.containers.enchants, "the aura containers were not created")
    local movers = ns:GetModule("Movers")
    for _, k in ipairs({ "auras.buffs", "auras.debuffs", "auras.enchants", "auras.private" }) do
        assert(movers and movers:GetEntry(k), "no mover " .. k)
    end
    assert(M:ShowTest(true) and M.testShown, "test auras")
    assert(M:ShowTest(false) and not M.testShown, "test auras did not hide")
    for _, mode in ipairs({ "separate", "hide", "buffs" }) do M.db.enchants = mode; M:Refresh() end
    M.db.private.enabled = false; M:Refresh(); M.db.private.enabled = true; M:Refresh()
    local b = M:Dress(env.CreateFrame("Button"), "debuffs")
    M:Style(b)
    for _, s in ipairs(M:Samples("debuffs")) do M:ShowSample(b, s, "debuffs") end
    -- a container button: the initializer dresses it and hands its widgets to the container
    for _, kind in ipairs({ "buffs", "debuffs", "enchant" }) do
        local btn = env.CreateFrame("Button")
        M.Initializer(kind)(btn)
        assert(btn.vuiNative and M.buttons[btn] == kind, "container button not dressed: " .. kind)
    end
    M.db.shape = "wide"; M.db.typeBorder = true; M.db.buffTypes = true; M:Refresh()
    M.db.shape = "square"; M.db.buffTypes = false; M.db.colorByTime = false; M:Refresh(); M.db.colorByTime = true
end)
try("auras blizzard fallback", function()
    local M = ns.modules.Auras
    M.db.mode = "blizzard"
    assert(M:ShowTest(true) and M:ShowTest(false), "Blizzard-mode test auras")
    M:RefreshBlizzard()
    M.db.mode = "vortex"
end)
try("auras depth (S9)", function()
    local n = ns.Config.CountSettings(ns.options.Auras)
    assert(n >= 41, ("Auras has %d of 41 settings"):format(n))
    print(("  Auras settings: %d"):format(n))
end)

-- nameplates (S10): pure helpers, cast bar source registry, Vortex plates on a stub base, samples, Test, depth
try("nameplate helpers", function()
    local M = ns.modules.NamePlates
    assert(M.ContextOf("party") == "instance" and M.ContextOf("raid") == "instance" and M.ContextOf("scenario") == "instance",
        "instance contexts")
    assert(M.ContextOf("arena") == "pvp" and M.ContextOf("pvp") == "pvp" and M.ContextOf("none") == "world"
        and M.ContextOf(nil) == "world", "pvp / world contexts")
    assert(M.ExecuteOffset(20, 150) == 30 and M.ExecuteOffset(-5, 100) == 0 and M.ExecuteOffset(400, 100) == 100, "execute offset")
    assert(M:ReactionColor(2) == M:Color("hostile") and M:ReactionColor(4) == M:Color("neutral")
        and M:ReactionColor(6) == M:Color("friendly") and M:ReactionColor(nil) == nil, "reaction colours")
    local db = M.db
    local was = db.threat.enabled
    db.threat.enabled = true
    assert(M:ThreatColor(3, true) and M:ThreatColor(0, true, true) == M:Color("offTank"), "tank threat colours")
    assert(M:ThreatColor(0, false) == nil and M:ThreatColor(2, false) and M:ThreatColor(nil, false) == nil, "dps threat colours")
    db.threat.enabled = false
    assert(M:ThreatColor(3, true) == nil, "threat colours while off")
    db.threat.enabled = was
    assert(M:IsTank({ tank = true }) and not M:IsTank({}), "sample tank role")
    for _, kind in ipairs(M.KINDS) do
        local s = M:Style(kind)
        local g = M.Geometry(s)
        assert(g.cast < 0 and g.auras >= s.height / 2 + s.name.y, "the row lies on the name " .. kind)
        assert(M:BarTexture(kind), "bar texture " .. kind)
    end
    assert(M.DEBUFF_FILTERS.mine:find("PLAYER") and M.BUFF_FILTERS.purgeable and M.CC_FILTER:find("CROWD_CONTROL"), "aura filters")
    -- contexts: friendly plates as names only in instances
    db.contexts.enabled = true
    M.context = "instance"
    db.contexts.instance.friendly = "name"
    assert(M:NameOnly("friendly") and not M:NameOnly("enemy"), "instance names only")
    db.contexts.instance.friendly = "show"
    db.contexts.enabled = false
    M.context = nil
    assert(M:Context() == nil, "contexts off")
    M:UpdateContext()
end)
try("nameplate cast bar source", function()
    local CB, M = ns.modules.CastBars, ns.modules.NamePlates
    for _, kind in ipairs(M.KINDS) do
        local s = CB:Bar("plate." .. kind)
        assert(s and s == M:Style(kind).cast, "the cast engine should read plate." .. kind .. " from the NamePlates style")
        assert(s.importantFill ~= nil and s.colors and s.colors.important ~= nil, "important-cast settings " .. kind)
    end
    assert(CB:Bar("target") == CB.db.bars.target, "own bars unchanged")
    -- the important-cast colour on a cast bar sample
    local f = CB:BuildBar(env.UIParent, "plate.enemy", { preview = true })
    CB:LayoutBar(f, 150, 10)
    M:Style("enemy").cast.importantFill = true
    CB:StartSample(f, { kind = "cast", total = 2, elapsed = 1, important = true, frozen = true })
    assert(f.importantOn, "important casts should be flagged")
    CB:StopSample(f)
end)
try("nameplates vortex", function()
    local M = ns.modules.NamePlates
    assert(M:IsVortex(), "Vortex plates are the default")
    -- a live plate on a stub base: added, updated through its unit events, hovered, removed
    local base = env.CreateFrame("Frame")
    base.UnitFrame = env.CreateFrame("Frame")
    rawset(base, "IsForbidden", function() return false end)
    rawset(base.UnitFrame, "IsForbidden", function() return false end)
    local saved = rawget(env, "C_NamePlate")
    rawset(env, "C_NamePlate", { GetNamePlateForUnit = function(u) if u == "nameplate3" then return base end end,
        GetNamePlates = function() return {} end })
    local savedWidgets = rawget(env, "UnitNameplateShowsWidgetsOnly")
    rawset(env, "UnitNameplateShowsWidgetsOnly", function() return false end)
    fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
    local p = M.byBase[base]
    assert(p and M.active.nameplate3 == p and p.unit == "nameplate3", "no Vortex plate on the base")
    assert(p.layoutDone and p.Health and p.Cast and p.auras.enemy, "the plate was not built")
    for _, ev in ipairs({ "UNIT_HEALTH", "UNIT_FLAGS", "UNIT_THREAT_SITUATION_UPDATE", "UNIT_NAME_UPDATE", "UNIT_LEVEL",
        "UNIT_CLASSIFICATION_CHANGED", "UNIT_FACTION", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP" }) do
        fire(ev, "nameplate3")
    end
    for _, ev in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UPDATE_MOUSEOVER_UNIT", "RAID_TARGET_UPDATE",
        "QUEST_LOG_UPDATE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ZONE_CHANGED_NEW_AREA" }) do fire(ev) end
    -- every style switch re-lays the live plate out
    local s = M:Style("enemy")
    for _, effect in ipairs({ "border", "arrows", "glow" }) do M.db.target.effect = effect; M:Refresh() end
    M.db.target.arrows = true; M.db.target.classPower = true; M:Refresh()
    M.db.target.arrows = false; M.db.target.classPower = false
    M.db.execute.enabled = true; M.db.execute.marker = true; M:Refresh()
    s.auras.debuffs = "all"; s.auras.buffs = "all"; M:Refresh()
    s.auras.debuffs = "mine"; s.auras.buffs = "purgeable"; M:Refresh()
    fire("NAME_PLATE_UNIT_REMOVED", "nameplate3")
    rawset(env, "C_NamePlate", saved or nil)
    rawset(env, "UnitNameplateShowsWidgetsOnly", savedWidgets or nil)
    assert(not M.active.nameplate3 and not p.unit, "the plate was not released")
    -- samples: every state draws on a free plate, both kinds
    local free = M:BuildPlate(env.UIParent, { sample = true })
    for _, sample in ipairs(M.Samples()) do
        M:DrawSample(free, sample)
        sample.hp = 1; M:DrawSample(free, sample) -- execute range
    end
    M.db.styles.friendly.nameOnly = true
    M:DrawSample(free, M.Samples()[3])
    M.db.styles.friendly.nameOnly = false
    assert(M:ShowTest(true) and M.testShown and #M.testPlates == #M.Samples(), "test plates")
    assert(M:ShowTest(false) and not M.testShown, "test plates did not hide")
    -- client-wide plate size and stacking go through the combat queue; nothing may error
    M.db.click.enabled = true; M:OnSettingChanged("click.enabled"); M.db.click.enabled = false
    M.SetStacking(1, true); M.GetStacking(1)
end)
try("nameplates blizzard fallback", function()
    local M = ns.modules.NamePlates
    M.db.mode = "blizzard"
    assert(M:ShowTest(true) and M:ShowTest(false), "Blizzard-mode test plates")
    M:RefreshBlizzard()
    M.db.mode = "vortex"
    M.blizzardOn = nil
    ns.Events:OffAll(M.BlizzardOwner)
end)
try("nameplates depth (S10)", function()
    local n = ns.Config.CountSettings(ns.options.NamePlates)
    assert(n >= 100, ("NamePlates has %d of 100 settings"):format(n))
    print(("  NamePlates settings: %d"):format(n))
end)

-- group frames (S11): pure layout helpers, secure headers and their buttons, samples and Test frames, depth
try("group frame helpers", function()
    local M = ns.modules.GroupFrames
    local p = M:Profile("raid")
    local a = M.HeaderAttributes(M:Profile("party"), "party")
    assert(a.point == "TOP" and a.yOffset < 0 and a.xOffset == 0 and a.showParty and not a.showRaid, "party attributes")
    assert(M.GroupGrowth("DOWN", "UP") == "RIGHT" and M.GroupGrowth("RIGHT", "RIGHT") == "DOWN", "group growth crosses units")
    assert(M.Corner("DOWN", "RIGHT") == "TOPLEFT" and M.Corner("UP", "LEFT") == "BOTTOMRIGHT"
        and M.Corner("RIGHT", "UP") == "BOTTOMLEFT" and M.Corner("LEFT", "DOWN") == "TOPRIGHT", "corners")
    p.sortBy = "role"
    local r = M.HeaderAttributes(p, "raid", nil, 4)
    assert(r.groupFilter == "1,2,3,4" and r.groupBy == "ASSIGNEDROLE" and r.unitsPerColumn == 5 and r.maxColumns == 8
        and r.showRaid and r.groupingOrder:find("^TANK"), "sorted raid attributes")
    p.sortBy = "group"
    assert(M.HeaderAttributes(p, "group", 3).groupFilter == "3" and M.SplitGroups(p), "group header")
    p.growth = "RIGHT"
    local h = M.HeaderAttributes(p, "group", 1)
    assert(h.point == "LEFT" and h.xOffset > 0 and h.columnAnchorPoint == "TOP", "horizontal growth")
    p.growth = "DOWN"
    assert(M.ProfileFor(false, 3) == "party" and M.ProfileFor(true, 15) == "raid" and M.ProfileFor(true, 25) == "large",
        "profile by roster size")
    assert(M.GroupsShown(p, 16) == (RETAIL and 4 or 8) and M.GroupsShown(p, 14) == 8, "Mythic groups (retail only)")
    assert(M.PowerFor(p, "HEALER") and M.PowerFor(p, "TANK") and not M.PowerFor(p, "DAMAGER") and not M.PowerFor(p, nil),
        "power by role")
    local slots = M.Slots(p, 10, 5)
    assert(slots[2][1] == 0 and slots[2][2] == -(p.height + p.spacing) and slots[6][1] == p.width + p.groupSpacing
        and slots[6][2] == 0, "slots")
    local w, hh = M.GroupSize(p, 20, 5)
    assert(w == 4 * p.width + 3 * p.groupSpacing and hh == 5 * p.height + 4 * p.spacing, "group size")
    local g = M.SampleGroup(40)
    assert(#g == 40 and g[1].role == "TANK" and g[3].role == "HEALER" and g[40].role == "DAMAGER", "sample raid")
    assert(M.BUFF_FILTERS.mine:find("RAID_IN_COMBAT") and M.DispelFilter(false):find("RAID_PLAYER_DISPELLABLE"), "filters")
end)
try("group frames vortex", function()
    local M, UF = ns.modules.GroupFrames, ns.modules.UnitFrames
    assert(M:IsVortex() and M:IsSpawned(), "Vortex group frames are the default")
    for _, k in ipairs({ "party", "g1", "g8", "raid", "tanks", "pinned", "pets" }) do assert(M.headers[k], "no header " .. k) end
    -- the header's restricted init calls VortexInit: a button gets Unit Frames' build plus the group parts
    local h = M.headers.party
    local b = env.CreateFrame("Button", "VortexUI_GF_partyUnitButton1", h)
    h.VortexInit(h, "VortexUI_GF_partyUnitButton1")
    assert(b.dressed and b.Health and b.Spots and b.flows and b.Private and h.buttons[#h.buttons] == b, "the button was not dressed")
    assert(rawget(env, "ClickCastFrames") and env.ClickCastFrames[b], "the button is not offered to click-cast addons")
    M:SetButtonUnit(b, "party1")
    assert(b.vuiUnit == "party1" and b.layoutDone and b.partsDone, "the button did not lay out for its unit")
    -- C2: the game's ping code reads frame.unit; Vortex must leave that field alone on its pingable frames
    assert(rawget(b, "unit") == nil, "frame.unit was written on a pingable button")
    for _, ev in ipairs({ "UNIT_AURA", "UNIT_PHASE", "UNIT_HEALTH", "UNIT_NAME_UPDATE", "UNIT_IN_RANGE_UPDATE",
        "UNIT_THREAT_SITUATION_UPDATE" }) do fire(ev, "party1") end
    for _, ev in ipairs({ "GROUP_ROSTER_UPDATE", "READY_CHECK", "PLAYER_ROLES_ASSIGNED", "PLAYER_REGEN_DISABLED",
        "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }) do fire(ev) end
    -- every look and layout switch re-lays the buttons out
    local p = M:Profile("party")
    for _, mode in ipairs({ "overlay", "gradient", "off", "border" }) do p.dispel.mode = mode; M:Refresh() end
    for _, mode in ipairs({ "row", "off", "spells" }) do p.groupAuras.buffs.mode = mode; M:Refresh() end
    for _, mode in ipairs({ "center", "off", "row" }) do p.groupAuras.debuffs.mode = mode; M:Refresh() end
    for _, by in ipairs({ "class", "name", "index", "group", "role" }) do M:Profile("raid").sortBy = by; M:Refresh() end
    p.roleCombat = true; M:UpdateButton(b); p.roleCombat = false
    M.db.tanks.enabled, M.db.pets.enabled = true, true; M:Refresh(); M.db.pets.enabled = false
    M:SetButtonUnit(b, nil)
    assert(not b.vuiUnit and rawget(b, "unit") == nil, "the button kept its unit")
    -- movers
    local movers = ns:GetModule("Movers")
    local e = movers and movers:GetEntry("gf.party")
    assert(e and e.store and e.store.active(), "the party frames have no mover")
    local st = e.store.get()
    e.store.set({ point = st.point, x = st.x + 7, y = st.y }); assert(p.x == st.x + 7, "mover set")
    e.store.reset(); assert(p.x == M.DEFAULTS.profiles.party.x, "mover reset")
    -- samples: the preview / Test code draws every state, every profile
    for _, key in ipairs(M.PROFILES) do
        local pool = {}
        local _, w, hh = M:SampleSize(key, M.SIZE_OF[key])
        M:DrawSampleGroup(env.UIParent, key, M.SIZE_OF[key], pool)
        assert(#pool == M.SIZE_OF[key] and w > 0 and hh > 0 and pool[1].layoutDone and pool[1].partsDone, "samples " .. key)
    end
    for _, n in ipairs({ 5, 20, 40 }) do
        assert(M:ShowTest(true, n) and M.testShown, "test group of " .. n)
        assert(M:ShowTest(false) and not M.testShown, "the test group did not hide")
    end
    M.db.testSize = 20
    assert(UF.UNIT_SOURCES["group.tanks"]().width == M.db.tanks.width, "tank frames read their own size")
end)
-- the glow around a frame: who has the enemies, and whether the one you look at comes for you (or, for a tank, leaves)
try("aggro glow", function()
    local UF = ns.modules.UnitFrames
    local names = { "UnitThreatSituation", "UnitCanAttack", "UnitExists", "IsInGroup", "PlayerUtil" }
    local saved, asked = {}, nil
    for _, n in ipairs(names) do saved[n] = rawget(env, n) end
    local status, grouped, pet, tank = 3, true, false, false
    rawset(env, "UnitCanAttack", function(_, u) return u == "target" end)
    rawset(env, "UnitExists", function(u) return u == "pet" and pet or u ~= "pet" end)
    rawset(env, "IsInGroup", function() return grouped end)
    rawset(env, "PlayerUtil", { IsPlayerEffectivelyTank = function() return tank end })
    rawset(env, "UnitThreatSituation", function(a, b) asked = b and a .. " " .. b or a; return status end)
    local function of(unit)
        local f = { unitKey = unit, vuiUnit = unit }
        asked = nil
        return UF:SourceOf(f):Threat(f)
    end
    local ok, err = pcall(function()
        assert(of("party1") == 3 and asked == "party1", "a friend's own aggro: " .. tostring(asked))
        assert(of("target") == 3 and asked == "player target", "your threat on an enemy: " .. tostring(asked))
        grouped = false
        assert(of("target") == nil, "alone every enemy is yours: no light")
        pet = true
        assert(of("target") == 3, "a pet can hold it")
        grouped, tank = true, true
        assert(of("target") == nil, "a tank has it: no light")
        status = 2; assert(of("target") == 1, "it slips")
        status = 0; assert(of("target") == 3, "it is gone")
        status = nil; assert(of("target") == nil, "an enemy that is not fighting")
        assert(of("party1") == nil)
    end)
    for _, n in ipairs(names) do rawset(env, n, saved[n]) end
    assert(ok, err)
end)
-- t169: placeable aura indicators (3x3 grid, growth, icon / square / dispel-colour square), filters only
try("group frames aura indicators", function()
    local M, UF = ns.modules.GroupFrames, ns.modules.UnitFrames
    local p = M.db.profiles.party
    assert(#p.indicators == M.INDICATOR_SLOTS and p.indicators[1].kind == "off", "six slots, all off by default")
    local pt, x, y = UF.IndicatorOffset({ point = "TOPRIGHT", grow = "LEFT", size = 10, spacing = 1, x = 0, y = 0 }, 3)
    assert(pt == "TOPRIGHT" and x == -1 - 22 and y == -1, "grow left from the top right corner")
    pt, x, y = UF.IndicatorOffset({ point = "BOTTOM", grow = "UP", size = 8, spacing = 2, x = 3, y = 0 }, 2)
    assert(pt == "BOTTOM" and x == 3 and y == 1 + 10, "grow up from the bottom middle")
    p.indicators[1].kind, p.indicators[1].style = "hots", "square"
    p.indicators[2].kind, p.indicators[2].style, p.indicators[2].point = "dispellable", "dispel", "CENTER"
    p.indicators[3].kind, p.indicators[3].max = "externals", 3
    M.ResetAuras()
    local what, found = M:AurasOf("group.party", p), {}
    for _, s in ipairs(what.spots) do if s.slot then found[s.slot] = s end end
    assert(found[1].style == "square" and found[1].filter == "HELPFUL|PLAYER|RAID_IN_COMBAT" and not found[1].types, "indicator 1: your heals")
    assert(found[2].style == "square" and found[2].types and found[2].point == "CENTER", "indicator 2: in the colour of its type")
    assert(not found[3] and what.more[1].slot == 3 and what.more[1][1].max == 3 and not found[4], "indicator 3: several in a line; 4 is off")
    -- the first icon of a line sits where a single one would, whichever way the line grows
    for _, grow in ipairs({ "LEFT", "RIGHT", "UP", "DOWN" }) do
        for _, point in ipairs({ "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }) do
            local ind = p.indicators[3]
            ind.point, ind.grow, ind.x, ind.y, ind.size, ind.spacing = point, grow, 3, -2, 14, 2
            M.ResetAuras()
            local rows = M:AurasOf("group.party", p).more[1]
            local places, wide, high = ns.AuraSet.Places(rows, { 3 })
            local function middle(at, w, h) -- the offset of the middle of a box hung on that point of itself
                local dx = at:find("LEFT") and w / 2 or at:find("RIGHT") and -w / 2 or 0
                return dx, at:find("TOP") and -h / 2 or at:find("BOTTOM") and h / 2 or 0
            end
            for i = 1, 3 do
                local _, x, y = UF.IndicatorOffset(ind, i)
                local cx, cy = middle(point, 14, 14)
                -- the line as the engine draws it: its box hangs on rows.point, its icons start in the corner they grow from
                local bx, by = middle(rows.point, wide, high)
                local ix = rows.x + bx + (rows.left and wide / 2 - places[i][1] - 7 or -wide / 2 + places[i][1] + 7)
                local iy = rows.y + by + (rows.up and -high / 2 + places[i][2] + 7 or high / 2 - places[i][2] - 7)
                assert(rows.on == point and math.abs(x + cx - ix) < 0.01 and math.abs(y + cy - iy) < 0.01,
                    ("%s %s, icon %d: %.1f %.1f, not %.1f %.1f"):format(point, grow, i, ix, iy, x + cx, y + cy))
            end
        end
    end
    local pool = {}
    M:DrawSampleGroup(env.UIParent, "party", 5, pool)
    assert(#pool[2].flows == 2 and pool[2].partsDone, "the sample does not wear them (and the row of buffs, without spells of yours)")
    local opts = ns.options and ns.options.GroupFrames
    local found = 0
    for _, r in ipairs(opts or {}) do if type(r.label) == "string" and r.label:find("^GF_IND_SLOT_") then found = found + 1 end end
    assert(opts == nil or found == 6, "six indicator rows on the page, got " .. found)
    for i = 1, 3 do p.indicators[i] = UF.NewIndicator() end
end)
-- t169: resource bars: row orders, power ticks (plain max only), colour modes
try("resource bars order ticks colours", function()
    local UF = ns.modules.UnitFrames
    local r = UF.db.resources
    local rows = UF.ResourceRows(setmetatable({ order = "classTop" }, { __index = r }), { health = true, power = true, class = true })
    assert(rows[1].key == "class", "class resource on top")
    local t = UF.ParseTicks("40, 80 ,x, 0, 120, 1, 2, 3")
    assert(#t == 5 and t[1] == 40 and t[2] == 80 and t[3] == 120, "ticks parse")
    local o = UF.TickOffsets({ 40, 80, 120 }, 100, 200)
    assert(#o == 2 and o[1] == 80 and o[2] == 160, "ticks over the max drop")
    assert(UF.TickOffsets({ 40 }, nil, 200) == nil, "no max, no ticks")
    for _, k in ipairs({ "default", "classTop", "powerTop", "noHealthTop" }) do assert(#UF.RESOURCE_ORDERS[k] == 5, k) end
    r.power.ticks, r.health.color, r.power.color = "50", "fixed", "class"
    local f = UF:BuildResources(env.UIParent, { sample = UF.ResourceSample("ROGUE") })
    UF:LayoutResources(f); UF:UpdateResources(f)
    assert(f.rows.power.ticks and f.rows.power.ticks[1]:IsShown(), "a tick at 50 energy")
    r.power.ticks, r.health.color, r.power.color = "", "class", "type"
end)
try("cooldown manager picker and bars", function()
    local O = ns.Opt
    assert(O.ToggleListSpell("100, 200?300", 200) == "100", "a click takes a spell out (with its condition)")
    local l, added = O.ToggleListSpell("100", 6544)
    assert(l == "100, 6544" and added, "a click adds a spell")
    assert(type(O.SpellbookSpells()) == "table", "spellbook list is safe without the API")
    -- spell lists are tiles: what an entry is, right-click removes, the stored text keeps every typed form
    local d = O.SpellListDescribe
    assert(d("item:5").kind == "item" and d("trinket2").id == 14 and d("11366=48108").id == 11366
        and d("1459:MAGE").kind == "spell" and d("Fireball").kind == "name" and d("77", true).kind == "item", "list entries")
    local AB = ns.modules.ActionBars
    local abPage, listRow = ns.Config:Show("ActionBars"), nil
    for _, r in ipairs(abPage.rows) do if r.item.key == "ring.list" then listRow = r end end
    assert(listRow and listRow.control and listRow.control.tiles, "the ring list is not a tile list")
    local before = AB.db.ring.list
    ns.DB:Set(AB, "ring.list", "100, item:5, Fireball?300")
    listRow.control:SetValue()
    assert(listRow.control.count == 3 and listRow.control.tiles[3]:IsShown(), "three entries, three tiles")
    local t2 = listRow.control.tiles[2]
    scripts[t2].OnClick(t2, "RightButton")
    assert(AB.db.ring.list == "100, Fireball?300", "right-click did not take the entry out: " .. tostring(AB.db.ring.list))
    scripts[listRow.control.add].OnClick(listRow.control.add)
    assert(listRow.control.picker and listRow.control.picker.cells[1], "the + tile opens no picker")
    -- a click on a picker cell adds the spell, a second click takes it out
    local cell = listRow.control.picker.cells[1]
    cell.id, cell.name = 4242, "Test Spell"
    scripts[cell].OnClick(cell)
    assert(AB.db.ring.list == "100, Fireball?300, 4242", "the picker did not add: " .. tostring(AB.db.ring.list))
    scripts[cell].OnClick(cell)
    assert(AB.db.ring.list == "100, Fireball?300", "the picker did not take the spell out again")
    ns.Widgets.HidePopover()
    ns.DB:Set(AB, "ring.list", before)
    -- item lists also split on spaces (the form older builds stored); spell lists keep names with spaces whole
    assert(#O.SpellListSplit("5512 6948, 13444", true) == 3 and #O.SpellListSplit("Arcane Intellect, 1459") == 2, "split")
    local T = ns.modules.Tracker
    assert(T:Viewer("custom1").display == "icons" and T:Viewer("custom1").barWidth == 180, "custom bar display defaults")
    if T.CustomBarPart then
        local f = CreateFrame("Frame", nil, UIParent)
        local b = T.CustomBarPart(f)
        T.FillCustomBar(f, nil)
        assert(b and f.Bar == b, "bar part builds and fills without a duration")
    end
end)

try("aura reminders and aura bars", function()
    local T = ns.modules.Tracker
    local list = T.ParseCustomReminders("1459:MAGE, 25771:tank; junk, 6673")
    assert(#list == 3 and list[1].class == "MAGE" and list[2].role == "TANK" and not list[3].class, "custom rules parse")
    assert(type(T:CustomMissing({ custom = "1459" })) == "table", "custom check is safe")
    assert(type(T:GroupBuffsMissing()) == "table" and T.GroupClasses(), "group buff check is safe")
    local tex, label = T.ReminderIconAndLabel("group:MAGE")
    assert(tex and label, "group reminder has an icon and label")
    assert(T.ReminderIconAndLabel("custom:1459"), "custom reminder has an icon")
    T.db.reminders.style = "banner"
    T:DrawReminderTest()
    T.db.reminders.style = "icons"
    T:DrawReminderTest()
    T:HideReminderTest()
    T.db.auraBars.enabled = true
    T.db.auraBars.list = "1459"
    T:RefreshAuraBars()
    T:DrawAuraBarTest()
    T:HideAuraBarTest()
    T.db.auraBars.enabled = false
    T:RefreshAuraBars()
end)

retailTry("mythic+ timer clock layout", function()
    local MP = ns.modules.MythicPlus
    assert(MP.db.clockAlign == "LEFT", "align default")
    MP.db.clockAlign = "CENTER"
    local f, paint = MP:BuildTimerPreview(CreateFrame("Frame"))
    paint()
    assert(#f.chests == 3 and f.forcesBar, "chest times and forces bar built")
    MP.db.clockAlign = "LEFT"
end)

try("minimap button bin bar mode", function()
    local MM = ns.modules.Minimap
    assert(MM.db.binMode == "flyout" and MM.PlaceBin, "bin mode default")
    MM.db.binMode = "bar"
    MM:Refresh()
    MM.PlaceBin(true)
    MM.db.binMode = "flyout"
    MM:Refresh()
end)

try("auto combat logging", function()
    local A = ns.modules.Automation
    assert(A.db.autoLog == false and A.UpdateAutoLog, "auto log is off by default")
    assert(not A:WantsLog("raid"), "off: never wants a log")
    A.db.autoLog = true
    assert(A:WantsLog("mplus") and A:WantsLog("raid") and not A:WantsLog("dungeon") and not A:WantsLog(nil), "content picks")
    A:UpdateAutoLog()
    A:OnSettingChanged("autoLog", true)
    A.db.autoLog = false
    A:UpdateAutoLog()
end)

try("movement alert", function()
    local T = ns.modules.Tracker
    assert(T.db.mobility.enabled == false and T.MOBILITY.MAGE, "movement alert is off by default")
    assert(T.MobilitySpell("NOPE") == nil, "unknown class: no spell")
    T:RefreshMobility(true)
    T.db.mobility.enabled = true
    T:RefreshMobility()
    T.db.mobility.enabled = false
    T:RefreshMobility()
end)

try("minimap: who pinged", function()
    local MM = ns.modules.Minimap
    MM.db.pingNames = true
    if MM.pingText then MM.pingText:Hide() end
    fire("MINIMAP_PING", "player", 0, 0)
    assert(MM.pingText and MM.pingText:IsShown(), "a ping shows its sender")
    MM.pingText:Hide()
    MM.db.pingNames = false
    fire("MINIMAP_PING", "player", 0, 0)
    assert(not MM.pingText:IsShown(), "off: no name")
    MM.db.pingNames = true
end)

try("data bar: a hairline between shown segments only", function()
    local D = ns.modules.DataTexts
    local o = D:NewBar(UIParent)
    D:StyleBar(o)
    D:FillBar(o, { fps = { "60", "fps" }, latency = { "20", "ms" }, gold = { "5", "g" } }, { "fps", "latency", "gold" })
    local n = 0
    for _, d in pairs(o.dividers) do if d:IsShown() then n = n + 1 end end
    assert(n == 2, "three segments, two dividers, got " .. n)
    D:FillBar(o, { fps = { "60", "fps" } }, { "fps", "latency", "gold" })
    for _, d in pairs(o.dividers) do assert(not d:IsShown(), "one segment has no divider") end
end)

try("reminders: the banner style draws its plate", function()
    local T = ns.modules.Tracker
    local r = T.db.reminders
    local style, on = r.style, r.enabled
    r.enabled, r.style = true, "banner"
    T:DrawReminderTest()
    local holder = _G.VortexUI_CDM_reminders
    assert(holder and holder.banner and holder.banner:IsShown(), "banner plate shown")
    assert(holder.banner:GetWidth() > holder:GetWidth(), "the plate is wider than the icons")
    r.style = "icons"
    T:HideReminderTest(); T:DrawReminderTest()
    assert(not holder.banner:IsShown(), "icons style has no plate")
    T:HideReminderTest()
    r.style, r.enabled = style, on
end)

try("quickdraw: hold mode and cursor", function()
    local AB = ns.modules.ActionBars
    local r = AB.db.ring
    assert(r.mode == "toggle" and r.atCursor == false, "quickdraw defaults")
    r.enabled, r.list, r.key, r.mode, r.atCursor = true, "133, item:5512", "F", "hold", true
    AB:RefreshRing()
    assert(_G.VortexUI_RingToggle and AB.ringHold and AB.ringCursor and AB.ringCount == 2, "hold mode at the cursor")
    r.mode, r.atCursor = "toggle", false
    AB:RefreshRing()
    assert(not AB.ringHold and not AB.ringCursor, "back to press, live")
    r.enabled, r.list, r.key = false, "", ""
    AB:RefreshRing()
end)

try("no feature needs a slash command (t191)", function()
    assert(ns.RaiseTestError and ns.SetDebug and ns.ShowWhatsNew, "shared actions exist")
    ns.SetDebug(true); assert(ns.debug, "debug on from the GUI"); ns.SetDebug(false)
    assert(ns.modules.PvP == nil or ns.modules.PvP.Surrender, "surrender button action")
    local Q = ns.modules.Quests
    assert(Q == nil or Q.db.wayText == "", "waypoint box default")
end)

try("upgrade calculator: crests and average gain", function()
    local IL = ns.modules.ItemLevel
    local c = IL.UpgradeCalc({ Hero = 4, Myth = 2 }, 15, 4)
    assert(c.steps == 6 and c.crests == 90 and c.tracks[1].track == "Hero" and c.tracks[1].crests == 60, "calc totals")
    assert(c.gain == 1.5, "average gain over 16 slots")
    assert(IL.UpgradeCalc(nil).steps == 0, "empty")
    local A = ns.modules.Automation
    assert(A.PickupSmartMacro and A.OpenMacroWindow, "macro pick up and window buttons")
end)

try("what's new: full changelog and auto toggle", function()
    local log = ns.CHANGELOG
    assert(#log > 0 and #log[1].new > 0 and #log[1].fixed > 0, "the newest version has nothing new, or nothing fixed")
    for _, v in ipairs(log) do
        for _, list in ipairs({ v.new, v.fixed or {} }) do
            for _, e in ipairs(list) do
                assert(#e == 3 and #e[2] > 0 and not e[3]:find("…$") and not (e[2] .. e[3]):find("[`*]"), "a cut or raw line: " .. e[2])
            end
        end
    end
    local p = ns.ShowChangelog()
    assert(p:IsShown() and p.scroll.child:GetHeight() > p.scroll:GetHeight(), "the changelog is empty")
    p:Hide()
    local g = { seenVersion = "0", whatsNewOff = true }
    assert(ns.WhatsNewDue(g) == false and g.seenVersion == ns.version, "off skips popup")
end)

try("loot council: drops, wants, window", function()
    local A = ns.modules.Automation
    local id, lvl = A.DecodeWant(A.EncodeWant(212345, 639))
    assert(id == 212345 and lvl == 639, "want round trip")
    assert(A.WantText({ B = 640, A = 626 }) == "A (626), B (640)", "lowest level first")
    for k in pairs(A.lcDrops) do A.lcDrops[k] = nil end
    A:AddDrop(212345, "|cffa335ee|Hitem:212345|h[Thing]|h|r", "Someone", "MAGE")
    A:AddWant(212345, "Me", 610)
    assert(A.lcDrops[1].wants.Me == 610, "want stored")
    assert(A:ShowLootCouncil(), "window")
    for k in pairs(A.lcDrops) do A.lcDrops[k] = nil end; A:RefreshLootCouncil()
end)

try("loadouts: per content talents and gear", function()
    local A = ns.modules.Automation
    A:SetLoadout("raid", "talent", 77); A:SetLoadout("raid", "gear", 3)
    local e = A:LoadoutFor("raid")
    assert(e and e.talent == 77 and e.gear == 3, "stored per spec " .. tostring(e and e.talent) .. " " .. tostring(e and e.gear))
    A:SetLoadout("raid", "talent", 0); A:SetLoadout("raid", "gear", 0)
    assert(A:LoadoutFor("raid") == nil, "cleared")
    assert(A.LoadoutContext() and #A.TalentChoices() >= 1 and #A.GearChoices() >= 1, "choices")
    assert(A:OfferLoadout("raid", { talent = 1 }), "offer window")
end)

try("party mode: manual session survives triggers", function()
    local A = ns.modules.Automation
    A:StartParty(true); assert(A.party.on and A.party.manual, "manual on")
    A:StartParty(false); assert(A.party.manual, "trigger leaves manual alone")
    A:ToggleParty(); assert(not A.party.on, "toggle stops")
    A:StartParty(false); assert(A.party.on and not A.party.manual, "timed")
    A:StopParty()
    assert(A.PartyPaint(3, 0.5), "paint")
end)

try("gamepad: cvars behind GUI controls", function()
    local A = ns.modules.Automation
    assert(type(A.GamepadGet("enable")) == "boolean" and type(A.GamepadGet("yaw")) == "number", "reads")
    assert(A.GamepadSet("bogus", 1) == false, "unknown key refused")
    A.GamepadConnected()
end)

try("combat text: user areas, always in Layout mode (t196)", function()
    local CT = ns.modules.CombatText
    local mv = ns:GetModule("Movers")
    CT.db.scroll.areas.notify.show = false
    CT:EnableScroll()
    local e = mv and mv:GetEntry("fct.notify")
    assert(not mv or (e and e.store.active()), "hidden area still a mover")
    CT.db.scroll.areas.notify.show = true
    local key = CT:AddArea("Big hits")
    assert(CT.IsCustomArea(key) and CT.db.scroll.areas[key].name == "Big hits", "added")
    local keys = CT.AreaKeys()
    assert(keys[#keys] == key, "listed")
    assert(not mv or mv:GetEntry("fct." .. key), "new area is a mover")
    CT.db.scroll.events.hit.area = key
    assert(CT:RemoveArea(key) and CT.db.scroll.events.hit.area == "notify", "removed, events rerouted")
    CT.db.scroll.events.hit.area = "target"
    assert(not CT:RemoveArea("incoming"), "fixed areas stay")
end)

try("combat text: AnimationGroup flight, MSBT styles (t196)", function()
    local CT = ns.modules.CombatText
    CT.db.scroll.enabled = true
    CT:EnableScroll()
    for _, style in ipairs({ "straight", "parabola", "angled", "horizontal", "pow", "static" }) do
        CT.db.scroll.areas.notify.anim = style
        CT.AddLine("notify", { 1, 1, 1 }, "", "123", style == "pow", nil, 1)
    end
    CT.db.scroll.areas.notify.anim = "straight"
    CT:EnableScroll()
end)

try("combat text: an icon on every line (t196)", function()
    local CT = ns.modules.CombatText
    local ic = CT.IconFor({ key = "avoid" }, nil, { r = 1, g = 0, b = 0 })
    assert(type(ic) == "table" and ic.glyph == "check" and ns.Icons:Has(ic.glyph), "avoid glyph")
    for _, g in pairs(CT.GLYPH) do assert(ns.Icons:Has(g), "glyph " .. g) end
    assert(ns.Icons:Has("speed") and ns.Icons:Has("combattext"), "fallbacks")
    CT.db.scroll.glyphIcons = false
    assert(CT.IconFor({ key = "avoid" }) == nil, "off")
    CT.db.scroll.glyphIcons = true
    CT.AddLine("notify", { 1, 1, 1 }, "", "1", false, nil, 1, nil, ic)
end)

try("combat text: no double text with the game's own (t196 step 4)", function()
    local CT = ns.modules.CombatText
    local a = 1
    local mock = { SetAlpha = function(_, v) a = v end }
    _G.CombatText = mock; rawset(env, "CombatText", mock)
    CT.db.scroll.enabled, CT.db.scroll.hideBlizzard = true, true
    CT:Refresh(); assert(a == 0, "hidden")
    CT.db.scroll.hideBlizzard = false
    CT:Refresh(); assert(a == 1, "back")
    CT.db.scroll.hideBlizzard = true
    _G.CombatText = nil; rawset(env, "CombatText", nil)
end)

try("combat text: combat font list (t196 step 5)", function()
    for _, k in ipairs({ "BebasNeueRegular", "OswaldSemiBold", "RussoOneRegular", "BlackOpsRegular", "GrenzeBlack" }) do
        local found
        for _, f in ipairs(ns.FontData or ns.FONTS or {}) do if f.key == k then found = true end end
        assert(found or not (ns.FontData or ns.FONTS), "font " .. k)
    end
    assert(ns.modules.CombatText.db.scroll.font.font == "VortexFontBold", "default")
end)

try("combat text: substitutions (t196 step 4b)", function()
    local CT = ns.modules.CombatText
    local t = CT.ParseSubs("Power Word: Shield = PW:S ; Dodge=Dodged!")
    assert(t["Power Word: Shield"] == "PW:S" and t.Dodge == "Dodged!", "parse")
    CT.db.scroll.subs = "Renew = R"
    assert(CT.Substitute("Renew") == "R" and CT.Substitute("Flash Heal") == "Flash Heal", "apply")
    assert(CT.Substitute(1234) == 1234, "amounts untouched")
    CT.db.scroll.subs = ""
    assert(CT.Substitute("Renew") == "Renew", "cleared")
end)

try("combat text: per-event sticky, icon and message (MSBT parity, t198)", function()
    local CT = ns.modules.CombatText
    local p, s = CT.Template("(%a)", "x", true)
    assert(p == "(" and s == ")", "amount template splits around %a")
    p, s = CT.Template("+", "x", true)
    assert(p == "+" and s == nil, "no %a: the message is the prefix")
    assert(CT.Template("%s!", "Dodge", false) == "Dodge!", "word template")
    assert(CT.Template("", "x", true) == nil, "empty: default text")
    local ev = CT.db.scroll.events.heal
    assert(ev.sticky == false and ev.msg == "" and ev.icon == true, "defaults on every event")
    ev.sticky, ev.msg, ev.icon = true, "+%a", false
    CT.db.scroll.enabled = true; CT:EnableScroll()
    ev.font = "OswaldSemiBold"
    CT.Fire({ key = "heal" }, 1234, false, "HEAL", nil, nil)
    ev.sticky, ev.msg, ev.icon, ev.font = false, "", true, ""
    CT.db.scroll.enabled = false; CT:EnableScroll()
end)

try("data texts: gold ledger (EllesmereUI idea, t198)", function()
    local DT = ns:GetModule("DataTexts")
    local g = ns.DB.sv.global
    DT:SaveGold()
    local s = DT.GoldSession
    s.last = (s.last or 0) + 500 -- as if 500 copper were spent since the last save
    DT:SaveGold()
    assert(s.spent >= 500, "spent counted")
    assert(type(DT.GoldToday()) == "number", "today")
    g.gold["Old Alt - Realm"] = 12345
    g.goldDay = g.goldDay or {}; g.goldDay["Old Alt - Realm"] = { day = "2000-01-01", start = 1 }
    local found
    for _, n in ipairs(DT.GoldCharacters()) do found = found or n == "Old Alt - Realm" end
    assert(found, "listed")
    assert(DT:ForgetGold("Old Alt - Realm") and g.gold["Old Alt - Realm"] == nil and g.goldDay["Old Alt - Realm"] == nil, "forgotten")
    assert(not DT:ForgetGold(ns.Util.PlayerKey()), "never the one logged in")
    DT.db.goldLedger = true
    assert(DT.TIPS.gold():find(ns.L.DT_GOLD_SESSION, 1, true), "the ledger lines are in the tooltip")
end)

try("quality: boss emotes and the quiet scope (BossBlock idea, t198)", function()
    local Q = ns:GetModule("Quality")
    local inside, kind = false, "none"
    rawset(env, "IsInInstance", function() return inside, kind end)
    assert(Q.QuietHere("always") and not Q.QuietHere("instances"), "outside: only everywhere")
    inside, kind = true, "party"
    assert(Q.QuietHere("instances") and not Q.QuietHere("raids"), "dungeon")
    inside, kind = true, "raid"
    assert(Q.QuietHere("raids"), "raid")
    local rw = CreateFrame("Frame", "RaidWarningFrame", UIParent)
    rawset(env, "RaidWarningFrame", rw)
    rw:RegisterEvent("RAID_BOSS_EMOTE"); rw:RegisterEvent("RAID_BOSS_WHISPER"); rw:RegisterEvent("CHAT_MSG_RAID_WARNING")
    Q.db.hideBossEmotes, Q.db.hideWhere = true, "raids"
    Q:ApplyBanners()
    assert(not rw:IsEventRegistered("RAID_BOSS_EMOTE") and rw:IsEventRegistered("CHAT_MSG_RAID_WARNING"), "emotes muted, warnings kept")
    inside, kind = false, "none"
    Q:ApplyBanners()
    assert(rw:IsEventRegistered("RAID_BOSS_EMOTE") and rw:IsEventRegistered("RAID_BOSS_WHISPER"), "back outside the raid")
    -- listed instances only: add the one you are in, quiet there, not in another, remove it again
    local iid, iname = 2652, "The Stonevault"
    rawset(env, "GetInstanceInfo", function() return iname, kind, 8, "Mythic", 5, 0, false, iid end)
    Q.db.hideWhere = "listed"
    assert(Q.CurrentInstance() == nil and not Q.QuietHere(), "listed: nothing outside")
    assert(Q:QuietListAdd() == nil, "cannot add the open world")
    inside, kind = true, "party"
    assert(not Q.QuietHere(), "listed: not yet on the list")
    assert(Q:QuietListAdd() == iname and Q.QuietHere(), "added and quiet")
    assert(not rw:IsEventRegistered("RAID_BOSS_EMOTE") or not Q.db.hideBossEmotes, "applied on add")
    iid, iname = 2660, "Ara-Kara"
    assert(not Q.QuietHere(), "another instance stays loud")
    local list = Q.QuietListEntries()
    assert(#list == 1 and list[1].id == 2652, "one entry")
    assert(Q:QuietListRemove(2652) and not Q:QuietListRemove(2652) and #Q.QuietListEntries() == 0, "removed once")
    -- boss fight sound: only channels that were on, put back at the end and after a crash mid-fight
    local cv = { Sound_EnableMusic = "1", Sound_EnableAmbience = "0", Sound_EnableSFX = "1", Sound_EnableErrorSpeech = "1" }
    local og, os_ = env.C_CVar.GetCVar, env.C_CVar.SetCVar
    env.C_CVar.GetCVar = function(k) return cv[k] end
    env.C_CVar.SetCVar = function(k, v) cv[k] = v end
    Q.db.hideWhere, Q.db.muteMusic, Q.db.muteAmbience, Q.db.muteErrorSpeech = "always", true, true, true
    assert(Q:MuteBossSound() == 2 and cv.Sound_EnableMusic == "0" and cv.Sound_EnableErrorSpeech == "0", "music and speech off")
    assert(cv.Sound_EnableSFX == "1" and cv.Sound_EnableAmbience == "0", "sfx untouched, ambience was already off")
    assert(Q:MuteBossSound() == 0, "a second pull does not double the ledger")
    assert(Q.global.soundLedger.Sound_EnableMusic, "written to the ledger")
    assert(Q:RestoreBossSound() == 2 and cv.Sound_EnableMusic == "1" and cv.Sound_EnableAmbience == "0", "restored exactly")
    Q.db.hideWhere = "raids"
    assert(Q:MuteBossSound() == 0 and cv.Sound_EnableMusic == "1", "outside the quiet scope nothing is muted")
    Q.db.muteMusic, Q.db.muteAmbience, Q.db.muteErrorSpeech = false, false, false
    env.C_CVar.GetCVar, env.C_CVar.SetCVar = og, os_
    inside, kind = false, "none"
    Q.db.hideBossEmotes, Q.db.hideWhere = false, "always"
    Q:ApplyBanners()
end)

try("review 28: encounter frames in Layout mode, big stack, fill, count rule, flash", function()
    local E, Mv = ns.modules.Encounters, ns.modules.Movers
    for _, key in ipairs({ "em.EncounterBars", "em.EncounterWarnings", "em.MythicPlusTimer", "em.DataTexts" }) do
        -- Forever has no Mythic+, so the M+ timer is never built or registered there
        if key ~= "em.MythicPlusTimer" or ns:Supports("mythicplus") then
            assert(Mv:GetEntry(key), "no Layout mode box for " .. key)
        end
    end
    if not ns:Supports("mythicplus") then
        assert(not Mv:GetEntry("em.MythicPlusTimer"), "no M+ timer box on a client without Mythic+")
    end
    local e = Mv:GetEntry("em.EncounterBars")
    local before = e.store.get()
    e.store.set({ point = "CENTER", x = 40, y = -20, scale = 1.2 })
    local p = e.store.get()
    assert(p.point == "CENTER" and p.x == 40 and p.y == -20 and p.scale == 1.2, "layout mode place round trip")
    e.store.reset()
    assert(e.store.get().x == before.x, "reset to the Edit Mode default")
    assert(Mv:GetEntry("em.DataTexts").noScale, "data texts keep their own scale")
    assert(E.BarValue("drain", 3, 10) == 3 and E.BarValue("fill", 3, 10) == 7, "drain / fill")
    assert(E.ParseAbilityRules("42=count")[42] == "count", "count rule")
    E.db.timeline.emphasizeMove = true
    E.Bars:Refresh()
    local clock, now = rawget(env, "GetTime"), env.GetTime() -- the clock stands still: a slow machine let the 2 s bar run out
    rawset(env, "GetTime", function() return now end)
    for _, key in ipairs({ "pull", "break", "layout1", "layout2", "layout3" }) do E.Bars:StopTimer(key) end -- samples other tests started
    E.Bars:StartTimer("t1", "x", 2, 10, E.PULL_ICON)
    E.Bars:StartTimer("t2", "y", 30, 30, E.PULL_ICON)
    assert(E.Bars:Draw() == 2, "one normal and one big bar")
    assert(env.VortexEncounterBarsBig and env.VortexEncounterBarsBig:IsShown(), "big stack shown")
    rawset(env, "GetTime", clock)
    E.Bars:StopTimer("t1"); E.Bars:StopTimer("t2")
    E.db.timeline.emphasizeMove = false
    -- t202: pull / break bars in their own stack, placed in Layout mode
    E.db.timeline.timerBars.move = true
    E.Bars:Refresh()
    E.Bars:StartTimer("t3", "z", 5, 10, E.PULL_ICON)
    assert(E.Bars:Draw() == 1 and env.VortexEncounterTimerBars:IsShown(), "timer stack shown")
    assert(Mv:GetEntry("em.EncounterTimerBars"), "timer stack in Layout mode")
    E.Bars:StopTimer("t3")
    E.db.timeline.timerBars.move = false
    E.Bars:Refresh()
    E.Bars:Draw()
    E:FlashScreen()
    E.db.warnings.lines = 1
    e = Mv:GetEntry("em.EncounterWarnings")
    e.store.preview(true)
    assert(E.Warnings:Count() == 1, "the banner keeps one line")
    e.store.preview(false)
    assert(E.Warnings:Count() == 0, "preview cleared")
    E.db.warnings.lines = 3
end)

try("review 29: minimap info line, difficulty text, vault, tracking menu, fade", function()
    local Mm = ns.modules.Minimap
    assert(Mm.DifficultyText({ isChallengeMode = true, level = 12 }) == "M+12", "keystone text")
    assert(Mm.DifficultyText({ displayHeroic = true, raid = true, size = 20 }) == "20 H", "raid heroic text")
    assert(Mm.DifficultyText({ isLFR = true, raid = true, size = 25 }) == "LFR", "lfr has no size")
    assert(Mm.DifficultyText({}) == "N" and Mm.DifficultyText(nil) == "", "normal / none")
    assert(Mm.InfoText(59.6, 20, 35, "world") == "60 fps  35 ms" and Mm.InfoText(30, 20, 35, "both") == "30 fps  20 / 35 ms",
        "info text")
    assert(Mm.InfoText(30, 1, 2, "none") == "30 fps", "fps only")
    assert(Mm.FadeAlpha({ fadeCombat = true, fadeAlpha = 0.3 }, true, false, false) == 0.3, "faded in combat")
    assert(Mm.FadeAlpha({ fadeCombat = true, fadeAlpha = 0.3 }, true, false, true) == 1, "hover brings it back")
    assert(Mm.FadeAlpha({ fadeMounted = false }, false, true, false) == 1, "mounted fade off")
    assert(type(Mm.TrackingList()) == "table", "tracking list")
    Mm.db.info, Mm.db.difficultyText, Mm.db.vaultButton, Mm.db.fadeCombat = true, true, true, true
    Mm:Refresh()
    Mm:OpenTrackingMenu()
    Mm.db.info, Mm.db.difficultyText, Mm.db.vaultButton, Mm.db.fadeCombat = false, false, false, false
    Mm:Refresh()
    local tt = { lines = 0 }
    function tt.AddLine(self) self.lines = self.lines + 1 end
    function tt.AddDoubleLine(self) self.lines = self.lines + 1 end
    Mm.AddWeeklyLines(tt)
    assert(tt.lines >= 2, "vault / lockout lines")
end)

try("review 30: clickable secure reminders, class buffs, dismiss", function()
    local M = ns.modules.Tracker
    local r = M.db.reminders
    assert(M.PickReminderItem("flask", { { id = 5, class = 0, sub = 3, spell = 1, level = 80 },
        { id = 6, class = 0, sub = 3, spell = 431971, level = 70 } }) == 6, "a known flask wins over any phial")
    assert(M.PickReminderItem("food", { { id = 7, class = 0, sub = 5, spell = 2, level = 10 },
        { id = 8, class = 0, sub = 5, spell = 3, level = 80 }, { id = 9, class = 0, sub = 6, spell = 4, level = 90 } }) == 8,
        "the highest food")
    assert(M.PickReminderItem("oil", { { id = 9, class = 0, sub = 6, spell = 4 } }) == 9, "oil by subclass")
    assert(M.PickReminderItem("rune", { { id = 9, class = 0, sub = 6, spell = 4 } }) == nil, "no rune")
    local keys = { "IsInInstance", "C_UnitAuras", "UnitClass", "C_SpellBook", "C_Item", "C_Container", "InCombatLockdown",
        "IsMounted", "UnitInVehicle", "UnitExists" }
    local saved = {}
    for _, k in ipairs(keys) do saved[k] = rawget(env, k) end
    rawset(env, "IsMounted", function() return false end)
    rawset(env, "UnitInVehicle", function() return false end)
    rawset(env, "UnitExists", function() return true end)
    rawset(env, "IsInInstance", function() return true, "party" end)
    rawset(env, "C_UnitAuras", { GetPlayerAuraBySpellID = function() return nil end, GetAuraDataBySpellName = function() return nil end })
    rawset(env, "UnitClass", function() return "Rogue", "ROGUE", 4 end)
    rawset(env, "C_SpellBook", { IsSpellKnown = function() return true end })
    rawset(env, "C_Container", setmetatable({ GetContainerNumSlots = function(bag) return bag == 0 and 2 or 0 end,
        GetContainerItemID = function(_, slot) return slot == 1 and 1001 or 1002 end }, { __index = saved.C_Container }))
    rawset(env, "C_Item", setmetatable({ GetItemCount = function() return 0 end,
        GetItemInfoInstant = function(id) return id, nil, nil, nil, 1, 0, id == 1001 and 3 or 5 end,
        GetItemSpell = function(id) return "Use", id == 1001 and 431971 or 99 end,
        GetItemInfo = function() return nil, nil, nil, nil, 80 end,
        GetItemIconByID = function() return 134400 end, GetItemNameByID = function() return "Thing" end },
        { __index = saved.C_Item }))
    rawset(env, "InCombatLockdown", function() return false end)
    local missing = {}
    for _, name in ipairs(M:MissingReminders()) do missing[name] = true end
    if RETAIL then
        assert(missing["class:poison"], "a rogue without poison is reminded")
        local act = M:ReminderAction("class:poison")
        assert(act and act.type == "spell" and act.spell == 315584, "the click casts a lethal poison")
        local fl = M:ReminderAction("flask")
        assert(fl and fl.type == "item" and fl.item == 1001, "the click uses the flask in the bags")
        local fd = M:ReminderAction("food")
        assert(fd and fd.item == 1002, "the click eats")
        assert(M:ReminderAction("readyMana") == nil, "mana has no click")
        r.instancesOnly = false
        M:RefreshReminders()
        local b = _G.VortexUI_Reminder1
        assert(b and b:GetAttribute("type1"), "the first reminder icon is armed")
        if b:GetScript("OnEnter") then b:GetScript("OnEnter")(b) end
        local first = b.reminder
        b:GetScript("PostClick")(b, "RightButton")
        assert(M.dismissed[first] and b.reminder ~= first, "a right click hides the reminder")
        for _, name in ipairs(M:MissingReminders()) do assert(not M.dismissed[name], "dismissed stays hidden") end
        fire("ZONE_CHANGED_NEW_AREA")
        assert(next(M.dismissed) == nil, "a new zone brings it back")
        r.glow = "none"; M:RefreshReminders(); r.glow = "pixel"
        r.click = false; M:RefreshReminders(); r.click = true
        r.instancesOnly = true
    else
        assert(not missing["class:poison"], "class buffs are retail-only")
    end
    rawset(env, "InCombatLockdown", function() return true end)
    M:RefreshReminders() -- no secure change in combat
    for _, k in ipairs(keys) do rawset(env, k, saved[k]) end
end)

try("review 31: resource bars spark, gradient, absorbs, threshold, visibility", function()
    local UF = ns.modules.UnitFrames
    local r = UF.db.resources
    local V = UF.ResourceVisible
    local st = { combat = false, target = false, group = false, instance = false, mounted = false }
    assert(V({ visibility = "always" }, st), "always shows")
    assert(not V({ visibility = "combat" }, st) and V({ visibility = "combat" }, { combat = true }), "combat only")
    assert(V({ visibility = "combatTarget" }, { target = true }), "a hostile target shows it")
    assert(not V({ visibility = "group" }, st) and V({ visibility = "instance" }, { instance = true }), "group / instance")
    assert(not V({ visibility = "always", hideMounted = true }, { mounted = true }), "hidden while mounted")
    assert(V({ visibility = "always", hideMounted = true }, { mounted = true, combat = true }), "mounted in combat shows")
    assert(type(UF.ResourceVisState()) == "table", "live state is safe")
    r.gradient, r.power.threshold, r.spark = true, 50, true
    local f = UF:BuildResources(env.UIParent, { sample = UF.ResourceSample("ROGUE") })
    local oa = 0
    f.rows.power.over.SetAlpha = function(_, v) oa = v end
    f.rows.power.over.GetAlpha = function() return oa end
    UF:LayoutResources(f); UF:UpdateResources(f)
    assert(f.rows.health.absorb and f.rows.health.absorb:IsShown(), "absorbs on the health row")
    assert(f.rows.power.over:GetAlpha() == 1, "80 energy is over a 50 threshold")
    assert(f.rows.health.vuiSpark and f.rows.health.vuiSpark:IsShown(), "spark on the fill")
    r.power.threshold = 90; UF:UpdateResources(f)
    assert(f.rows.power.over:GetAlpha() == 0, "under the threshold")
    r.spark, r.health.absorb = false, false
    UF:LayoutResources(f); UF:UpdateResources(f)
    assert(not f.rows.health.absorb:IsShown() and not f.rows.health.vuiSpark:IsShown(), "both off")
    r.gradient, r.power.threshold, r.spark, r.health.absorb = false, 0, true, true
    if UF.resourceBlock then
        r.visibility = "combat"; UF:UpdateResources(UF.resourceBlock)
        r.visibility = "always"; UF:UpdateResources(UF.resourceBlock)
    end
end)

try("macro editor (t193)", function()
    local A = ns:GetModule("Automation")
    assert(A.MacroRoom("abc") == 252 and A.MacroRoom(string.rep("x", 300)) < 0, "room")
    local body, cur = A.InsertSnippet("/cast X", 0, "#showtooltip\n")
    assert(body == "#showtooltip\n/cast X" and cur == 13, "insert")
    assert(#A.MACRO_SNIPPETS > 10, "snippets")
    assert(type(A.MacroList(false)) == "table", "list")
    A:ShowMacroEditor()
end)

try("combat text: money and XP notifications (t196 step 4b)", function()
    local CT = ns.modules.CombatText
    CT.db.scroll.enabled = true
    CT.db.scroll.events.money.show = true
    CT:EnableScroll()
    CT.OnMoney(); CT.OnXP(nil, nil, "player")
    CT.db.scroll.events.money.show = false
    CT:EnableScroll()
    assert(CT.SAMPLE.money and CT.SAMPLE.xp and CT.GLYPH.money == "gold", "samples and glyphs")
end)

try("combat text: user triggers (t196 step 4b)", function()
    local CT = ns.modules.CombatText
    local i = CT:AddTrigger()
    local t = CT.db.scroll.triggers[i]
    t.spell, t.text, t.when = "Bloodlust", "LUST! %s", "buff"
    assert(#CT.MatchTriggers("buff", "bloodlust") == 1, "match, any case")
    assert(#CT.MatchTriggers("fade", "Bloodlust") == 0, "other event")
    assert(CT.TriggerText(t, "Bloodlust") == "LUST! Bloodlust", "text")
    CT.db.scroll.enabled = true; CT:EnableScroll()
    CT.Fire({ key = "buff", prefix = "+" }, "Bloodlust", false, nil, nil, "Bloodlust")
    assert(CT:RemoveTrigger(i) and #CT.db.scroll.triggers == i - 1, "removed")
end)

try("combat text: MSBT import (t196 step 4b)", function()
    local CT = ns.modules.CombatText
    assert(CT:ImportMSBT({}) == nil, "nothing loaded")
    local sv = { profiles = { Default = {
        scrollAreas = { Incoming = { animationStyle = "Parabola", direction = "Down", textAlignIndex = 3, scrollHeight = 900 } },
        events = { INCOMING_HEAL = { colorR = 0, colorG = 1, colorB = 0.5, scrollArea = "Notification", disabled = false } },
        abilitySubstitutions = { ["Power Word: Shield"] = "PWS" } } } }
    local a, h = CT.db.scroll.areas.incoming, CT.db.scroll.events.heal
    local was = { a.anim, a.dir, a.align, a.height, a.show, h.area, h.color, h.show, CT.db.scroll.subs }
    local n = CT:ImportMSBT(sv, { currentProfileName = "Default" })
    assert(n and n >= 8 and a.anim == "parabola" and a.dir == "DOWN" and a.align == "RIGHT" and a.height == 600, "areas")
    assert(h.area == "notify" and h.color.b == 0.5 and CT.db.scroll.subs == "Power Word: Shield = PWS", "events, subs")
    a.anim, a.dir, a.align, a.height, a.show, h.area, h.color, h.show, CT.db.scroll.subs = unpack(was, 1, 9)
    CT:EnableScroll()
    local d = CT.db.scroll.events.damage
    CT:ImportMSBT({ profiles = { Default = { events = {
        INCOMING_DAMAGE = { alwaysSticky = true, message = "(%a)" }, INCOMING_HEAL = { message = "(%n) +%a" } } } } }, {})
    assert(d.sticky == true and d.msg == "(%a)", "always sticky and an %a message")
    assert(h.msg == "", "a message with codes Vortex has no source for is skipped")
    d.sticky, d.msg = false, ""
end)

try("movers: any frame by name or click (MoveAny level, t194)", function()
    local mv = ns:GetModule("Movers")
    local f = CreateFrame("Frame", "VUIAnyTestFrame", UIParent)
    rawset(env, "VUIAnyTestFrame", f); _G.VUIAnyTestFrame = f
    assert(mv.FrameByName("UIParent") == nil and mv.FrameByName("NoSuchFrameXYZ") == nil, "refuses roots and unknown")
    assert(mv:AddAnyFrame(" VUIAnyTestFrame ") == "VUIAnyTestFrame", "added")
    assert(mv:GetEntry(mv.AnyKey("VUIAnyTestFrame")), "an entry")
    assert(mv:AddAnyFrame("VUIAnyTestFrame") and #mv.db.any == 1, "no duplicate")
    assert(mv:RemoveAnyFrame("VUIAnyTestFrame") and #mv.db.any == 0 and not mv:GetEntry(mv.AnyKey("VUIAnyTestFrame")), "removed")
    mv:PickFrame(function() end)
end)

try("movers: hide a frame and a scale per window (MoveAny level, t198)", function()
    local mv = ns:GetModule("Movers")
    local f = CreateFrame("Frame", "VUIHideTestFrame", UIParent)
    rawset(env, "VUIHideTestFrame", f); _G.VUIHideTestFrame = f
    local alpha = 0.8
    rawset(f, "SetAlpha", function(_, v) alpha = v end); rawset(f, "GetAlpha", function() return alpha end)
    assert(mv:AddAnyFrame("VUIHideTestFrame"), "added")
    local key = mv.AnyKey("VUIHideTestFrame")
    assert(mv.CanHide(mv:GetEntry(key)), "an any-frame can hide")
    assert(mv:SetHidden(key, true) and mv.IsHidden(mv:GetEntry(key)) and f:GetAlpha() == 0, "hidden")
    f:SetAlpha(1)
    assert(f:GetAlpha() == 0, "Blizzard's own SetAlpha is answered")
    assert(mv:SetHidden(key, false) and not mv.IsHidden(mv:GetEntry(key)) and f:GetAlpha() > 0, "shown again")
    assert(mv.db.frames[key] == nil, "nothing left saved")
    assert(not mv.CanHide(mv:GetEntry("Alerts")), "frames that animate their alpha do not offer hide")
    mv:OpenPopup(mv:GetEntry(key)); mv:ClosePopup()
    mv:RemoveAnyFrame("VUIHideTestFrame")
    mv.db.windowScale = 1
    mv:SetWindowScale("CharacterFrame", 1.2)
    assert(math.abs(mv.WindowScaleOf("CharacterFrame") - 1.2) < 0.001 and mv.WindowScaleOf("MailFrame") == 1, "own scale wins")
    mv:SetWindowScale("CharacterFrame", 1)
    assert(mv.db.windowScales.CharacterFrame == nil, "the shared value clears it")
end)

try("rare alert: killed / seen today (RareScanner idea, t193)", function()
    local A = ns:GetModule("Automation")
    A.NoteRare("Test Rare XY")
    assert(A.RareStatus("Test Rare XY") == "SEEN", "seen")
    A.NoteRare("Test Rare XY", true)
    assert(A.RareStatus("Test Rare XY") == "KILLED", "killed")
    assert(A.RareStatus("Nobody") == nil, "unknown")
    A:ShowRare("guid-1", { name = "Test Rare XY" })
end)

try("announcements (WindTools idea, t193)", function()
    local A = ns:GetModule("Automation")
    A.db.announceKey, A.db.announceReset, A.db.announceThanks = true, true, true
    A:EnableAnnounce()
    A.OnCompleted(); A.OnKeyBags(); A.OnSystem(nil, nil, "Deadmines has been reset.")
    assert(A.AnnounceSend("") == false, "empty text is not sent")
    A.db.announceKey, A.db.announceReset, A.db.announceThanks = false, false, false
    A:EnableAnnounce()
end)

try("CVar editor (WindTools idea)", function()
    local A = ns:GetModule("Automation")
    assert(A.CVarInfo("") == nil, "empty name")
    A.CVarInfo("autoLootDefault"); A.CVarSet("autoLootDefault", "1"); A.CVarReset("autoLootDefault")
    assert(A.CVarSet("", "1") == false, "no name, no write")
end)

try("nameplates: minor enemies simpler (Tust idea)", function()
    local NP = ns.modules.NamePlates
    assert(NP.db.minor and NP.db.minor.enabled and NP.db.minor.scale == 0.7, "defaults")
    assert(type(NP.IsMinor("nameplate1")) == "boolean", "boolean")
    NP.db.minor.enabled = false
    assert(NP.IsMinor("nameplate1") == false, "off")
    NP.db.minor.enabled = true
end)

try("rare alert: loot marks (RareScanner idea)", function()
    local A = ns:GetModule("Automation")
    assert(A.RareLootStatus("Nobody Rare") == nil, "unknown rare")
    local was = A.ItemCollected
    A.ItemCollected = function(id) if id == 1 then return false elseif id == 2 then return true end end
    A.NoteRareLoot("Test Rare", { 1, 2, 3, 1 })
    local known, missing = A.RareLootStatus("Test Rare")
    assert(known == 2 and missing == 1, "two collectibles, one missing")
    A.ItemCollected = was
    A.RareLootBook()["Test Rare"] = nil
    A.OnRareLoot()
end)

try("encounters: boss modules from the journal, per-ability choices (t201)", function()
    local E = ns.modules.Encounters
    assert(type(E.JournalTiers()) == "table" and type(E.BossAbilities(nil)) == "table", "journal readers")
    assert(E:SetAbilityChoice(12345, "emph") and E:AbilityChoice(12345) == "emph", "choice stored")
    assert(E.RuleFor({ spellID = 12345 }) == "emph", "choice drives the bars")
    assert(E:SetAbilityChoice(12345, "default") and E:AbilityChoice(12345) == "default", "back to default")
    assert(not E:SetAbilityChoice(12345, "bogus"), "unknown choice")
    assert(ns.EncounterData and ns.EncounterData.schema == 1, "data schema")
    -- roles from the data: a tank-only ability is hidden for a damage dealer while the game's role switch is on
    local SI = env.C_SpecializationInfo
    local hadRole, hadSpec = rawget(env, "GetSpecializationRole"), SI.GetSpecialization
    SI.GetSpecialization = function() return 1 end
    rawset(env, "GetSpecializationRole", function() return "DAMAGER" end)
    assert(E.DataRole(428889) == "tank", "data role")
    assert(E.ForOtherRole(428889) and E.RuleFor({ spellID = 428889 }) == "hide", "tank ability hidden for dps")
    assert(not E.ForOtherRole(428668), "ability for everyone stays")
    rawset(env, "GetSpecializationRole", function() return "TANK" end)
    assert(not E.ForOtherRole(428889) and E.RuleFor({ spellID = 428889 }) ~= "hide", "tank sees it")
    rawset(env, "GetSpecializationRole", function() return "DAMAGER" end)
    assert(E:SetAbilityChoice(428889, "emph") and E.RuleFor({ spellID = 428889 }) == "emph", "own choice wins")
    E:SetAbilityChoice(428889, "default")
    rawset(env, "GetSpecializationRole", hadRole); SI.GetSpecialization = hadSpec
end)

try("combat text: name of your last cast on outgoing lines (MSBT attribution)", function()
    local M = ns.modules.CombatText
    local db = M.db.scroll
    local was = db.castNames
    local e = { key = "hit", castIcon = true }
    db.castNames = false
    assert(M.CastSuffix(e) == nil, "off by default")
    db.castNames = true
    M.OnCast(nil, nil, "player", nil, 133)
    local s = M.CastSuffix(e)
    assert(s == nil or (type(s) == "string" and s:find("^ %(")), "suffix shape")
    assert(M.CastSuffix({ key = "buff" }) == nil, "only outgoing lines")
    db.castNames = was
end)

try("combat text: triggers on your casts (MSBT spell cast condition)", function()
    local M = ns.modules.CombatText
    local db = M.db.scroll
    local saved = db.triggers
    db.triggers = { { on = true, when = "cast", spell = "Fireball", text = "%s!", area = "notify" } }
    assert(M.HasCastTrigger() and #M.MatchTriggers("cast", "fireball") == 1, "cast trigger matches by name")
    assert(M.TriggerText(db.triggers[1], "Fireball") == "Fireball!", "message")
    M.RunCastTriggers("Fireball")
    db.triggers = saved
end)

try("group finder: leader's realm in the tooltip (Tust_EUI LFG region)", function()
    local G = ns.modules.GroupFinder
    if not G.LeaderRealm then return end -- Forever placeholder
    assert(G.LeaderRealm("Bob-Kazzak") == "Kazzak", "realm from name")
    assert(G.LeaderRealm("Bob") == nil and G.LeaderRealm(nil) == nil, "own realm or unknown")
end)

try("vendor window: wide, two pages side by side (WindTools merchant pages)", function()
    local S = ns.modules.Skins
    if not S.MerchantCols then return end
    local saved = S.db.merchantWide
    S.db.merchantWide = false; assert(S.MerchantCols() == 2, "two columns")
    S.db.merchantWide = true; assert(S.MerchantCols() == 4, "four columns")
    S:SyncMerchant()
    S.db.merchantWide = saved; S:SyncMerchant()
end)

try("group item levels window (NaowhForever group inspect)", function()
    local M = ns.modules.DamageMeter
    local il = { a = 480, b = nil, c = 470 }
    local rows, avg = M.GroupRows({ "a", "b", "c" }, function(u) return il[u] end, function(u) return u end,
        function() return "MAGE" end)
    assert(rows[1].name == "a" and rows[2].name == "c" and rows[3].ilvl == nil, "highest first, unknown last")
    assert(avg == 475, "average of known values")
    local was = M.db.group.enabled
    M.db.group.enabled = true; M:UpdateGroup()
    M.db.group.enabled = was; M:UpdateGroup()
end)

try("dungeon journal opens on its own (NaowhForever Forever journal)", function()
    local S = ns.modules.Skins
    if not (S and S.OpenJournal) then return end
    S:OpenJournal()
    local ej = S.JournalReplacement
    assert(ej.standalone and ej.Open(), "standalone open")
    if ej.win then ej.win.close.onClick() else ej.standalone = false end
    assert(not ej.standalone, "close ends it")
end)

try("screenshot review 1 Nov: one bug singular, game menu NEW label moved", function()
    assert(ns.L.DT_BUGS_UNIT_ONE and ns.L.DT_BUGS_UNIT_ONE ~= "", "singular unit")
    local S = ns.modules.Skins
    if not (S and S.MenuBadge and CreateFrame("Button").GetChildren) then return end
    local b = CreateFrame("Button")
    local badge = CreateFrame("Frame", nil, b)
    badge.Label = badge:CreateFontString()
    badge:SetPoint("TOPLEFT")
    rawset(b, "GetChildren", function() return badge end)
    local moved
    rawset(badge, "GetNumPoints", function() return 1 end)
    rawset(badge, "GetPoint", function() return "TOPLEFT", b, "TOPLEFT", 4, -2 end)
    rawset(badge, "SetPoint", function(_, point) moved = point end)
    S.MenuBadge(b)
    assert(moved == "RIGHT", "badge at the right end")
    -- the skin switched off gives the label its own place back
    S.MenuBadgeBack(b)
    assert(moved == "TOPLEFT", "the NEW label stayed moved after the skin went off")
end)

try("live bugs 1 Nov: quest log count with two returns, Skin:Restore(nil)", function()
    local saved = rawget(env, "C_QuestLog")
    rawset(env, "C_QuestLog", setmetatable({ GetNumQuestLogEntries = function() return 2, 35 end,
        GetInfo = function() return nil end }, { __index = saved }))
    local Q = ns.modules.Quests
    if Q and Q.LookQuestProgress and Q.db then
        local was = Q.db.progressSound
        Q.db.progressSound = true
        Q.LookQuestProgress()
        Q.db.progressSound = was
    end
    local S = ns.modules.Skins
    if S and S.QuestRows then S.QuestRows() end
    rawset(env, "C_QuestLog", saved)
    ns.Skin:Restore(nil)
end)

try("gear swap bar (NaowhForever gear and trinkets)", function()
    local A = ns.modules.Automation
    local list = A.GearBarEntries(true)
    assert(list[#list].slot == 14, "trinkets last")
    local was = A.db.gearBar
    A.db.gearBar = true; A:UpdateGearBar()
    assert(A:GearBar(), "bar built")
    A.db.gearBar = was; A:UpdateGearBar()
end)

try("recipes to learn (NaowhForever professions)", function()
    local A = ns.modules.Automation
    local rec = A.TrainingStore("recipes")
    local saved = rec.Alchemy
    rec.Alchemy = { { name = "Elixir", level = 0, cost = 50, state = "available" }, { name = "Potion", level = 0, cost = 10, state = "used" } }
    local found = false
    for _, s in ipairs(A.TrainingSkills()) do if s.value == "Alchemy" then found = true end end
    assert(found, "profession listed")
    local lines, cost = A:TrainingLines("Alchemy")
    assert(#lines == 1 and cost == 50, "only unlearned, cost")
    A:OpenTraining("Alchemy"); A:TrainingWindow():Hide()
    rec.Alchemy = saved
end)

try("training planner (NaowhForever)", function()
    local A = ns.modules.Automation
    local svc = { { "Header", nil, "header" }, { "Frostbolt", "Rank 2", "available" }, { "Blizzard", "Rank 1", "unavailable" },
        { "Frostbolt", "Rank 1", "used" } }
    local list = A.TrainingRead(#svc, function(i) return unpack(svc[i]) end, function(i) return ({ 0, 8, 20, 4 })[i] end,
        function(i) return ({ 0, 100, 900, 10 })[i] end)
    assert(#list == 3, "headers left out")
    local now, later, cost = A.TrainingPlan(list, 10)
    assert(#now == 1 and now[1].name == "Frostbolt" and cost == 100, "now and cost")
    assert(#later == 1 and later[1].level == 20, "later by level, learned left out")
    A:OpenTraining()
    assert(A:TrainingWindow():IsShown(), "window")
    A:TrainingWindow():Hide()
end)

try("turn Vortex off (EllesmereUI uninstall)", function()
    local C = ns.Config
    local hadA, hadUI = rawget(env, "C_AddOns"), rawget(env, "C_UI")
    local off, reloaded = {}, false
    rawset(env, "C_AddOns", { GetNumAddOns = function() return 3 end,
        GetAddOnInfo = function(i) return ({ "Vortex_UI", "Vortex_UI_Bags", "BigWigs" })[i] end,
        DisableAddOn = function(name) off[#off + 1] = name end })
    rawset(env, "C_UI", { Reload = function() reloaded = true end })
    assert(C.TurnOffVortex() == 2 and off[1] == "Vortex_UI" and off[2] == "Vortex_UI_Bags", "only Vortex")
    rawset(env, "C_AddOns", hadA); rawset(env, "C_UI", hadUI)
end)

try("profiles per place (EllesmereUI conditional overrides)", function()
    local DB = ns.DB
    local hadInst, hadSet = rawget(env, "IsInInstance"), DB.SetProfile
    local was = DB.profileName
    local picked
    DB.SetProfile = function(_, name) picked = name end
    DB.sv.profiles.CtxRaid = DB.sv.profiles.CtxRaid or {}
    local c = DB:GetContextProfiles()
    c.enabled, c.raid, c.base = true, "CtxRaid", nil
    rawset(env, "IsInInstance", function() return true, "raid" end)
    assert(DB:CurrentContext() == "raid" and DB:ApplyAutoProfile() == "CtxRaid" and picked == "CtxRaid", "raid profile")
    assert(c.base == was, "profile from before kept")
    rawset(env, "IsInInstance", function() return false, "none" end)
    picked = nil
    assert(DB:CurrentContext() == "world" and DB:ApplyAutoProfile() == was and picked == was and c.base == nil, "back")
    rawset(env, "IsInInstance", function() return true, "scenario" end)
    assert(DB:CurrentContext() == "party", "scenario counts as a dungeon")
    c.enabled, c.raid = false, nil
    DB.sv.profiles.CtxRaid = nil
    DB.SetProfile = hadSet; rawset(env, "IsInInstance", hadInst)
end)

try("boss data and important-cast announcements (t201)", function()
    local E = ns.modules.Encounters
    local n = 0
    for _ in pairs(ns.EncounterData.encounters) do n = n + 1 end
    assert(n > 500, "boss data for every expansion")
    assert(E:AnnounceCast("Mob", "Spell", 1, false) == false, "a plain unimportant cast is not announced")
    assert(E:AnnounceCast("Mob", "Spell", 1, nil) == false, "no flag, no line")
    E:AnnounceCast("Mob", "Spell", 1, true)
    local CB = ns.modules.CastBars
    assert(type(CB.AnnounceImportant) == "function", "cast bars announce hook")
    CB.AnnounceImportant({ key = "target" }, { importantAnnounce = false }, "target", "x", 1, 5, 7)
end)

try("one theme migration (t213 #5)", function()
    local T = ns.Theme
    assert(T.presets[1].key == "vortex" and #T.presets == 9, "vortex, six theme colours, class, custom")
    local sv = { profiles = { a = { modules = { General = { artKit = true, chromeStyle = "bevel", art = {},
        theme = { preset = "frost", borderStyle = "ember", glowColor = { r = 1 }, surfaceAlpha = 0.5, fontScale = 1.2 } } } },
        b = { modules = { General = { theme = { preset = "custom" } } } } } }
    ns.Migrations.OneTheme(sv)
    local g = sv.profiles.a.modules.General
    assert(g.theme.preset == nil and g.theme.borderStyle == nil and g.theme.glowColor == nil and g.theme.surfaceAlpha == nil,
        "old presets and overrides cleared")
    assert(g.theme.fontScale == 1.2 and g.artKit == nil and g.chromeStyle == nil and g.art == nil, "fonts kept, art dropped")
    assert(sv.profiles.b.modules.General.theme.preset == "custom", "custom accent kept")
    assert(ns.Migrations.steps[#ns.Migrations.steps].version == ns.C.SCHEMA, "schema matches the last step")
end)
try("Vortex colours migration (step 9)", function()
    local T = ns.Theme
    local p = T:PresetColors("vortex").primary
    assert(math.abs(p[1] - 0x2F / 255) < 0.01 and math.abs(p[2] - 0xD3 / 255) < 0.01 and math.abs(p[3] - 0xF7 / 255) < 0.01,
        "default accent is Vortex aqua 2FD3F7")
    local old = T:PresetColors("phoenix").primary
    assert(old[1] == 1 and math.abs(old[2] - 0x7D / 255) < 0.01, "the Phoenix theme keeps its orange FF7D0A")
    assert(T:PresetColors("eui").primary[2] == p[2], "an unknown old key falls back to the default")
    local r, g, b = T:Color("bg.base")
    assert(r < 0.08 and g < 0.08 and b < 0.14, "dark surfaces")
    assert(T.tokens["bg.control"], "checkbox token exists")
    local green = { r = 0.047, g = 0.824, b = 0.616 }
    local sv = { profiles = {
        a = { modules = { General = { theme = { preset = "eui", custom = { r = green.r, g = green.g, b = green.b } } } } },
        b = { modules = { General = { theme = { preset = "custom", custom = { r = green.r, g = green.g, b = green.b } } } } },
        c = { modules = { General = { theme = { preset = "class" } } } },
        d = { modules = { General = { theme = { custom = { r = 0.2, g = 0.4, b = 0.6 } } } } },
        e = { modules = {} }, f = "junk" } }
    ns.Migrations.VortexColors(sv)
    local P = sv.profiles
    assert(P.a.modules.General.theme.preset == nil and P.a.modules.General.theme.custom == nil, "old default moves to ember")
    assert(P.b.modules.General.theme.preset == "custom" and P.b.modules.General.theme.custom.g == green.g,
        "a chosen custom colour is kept, even the old green")
    assert(P.c.modules.General.theme.preset == "class", "class accent kept")
    assert(P.d.modules.General.theme.custom.r == 0.2, "another custom colour kept")
    local up = ns.Migrations:UpgradeProfile({ modules = { General = { theme = { preset = "eui" } } } }, 8)
    assert(up.modules.General.theme.preset == nil, "imported profiles get the same upgrade")
end)
try("window art and the retired plugin art calls", function()
    local A, th = ns.Art, ns.Theme.settings
    local l, r, t, b = A.CoverCoords(2400, 1000, 2, "TOP")
    assert(l == 0 and r == 1 and t == 0 and math.abs(b - 2 / 2.4) < 1e-9, "a wide window keeps the top, crops the bottom")
    l, r = A.CoverCoords(800, 800, 2, "TOP")
    assert(math.abs(l - 0.25) < 1e-9 and math.abs(r - 0.75) < 1e-9, "a square window crops the sides evenly")
    local was = th.windowArt
    th.windowArt = true
    assert(A.PanelAlpha("card") == 0.86 and A.PanelAlpha("nope") == nil and A.PanelAlpha(nil) == nil, "glass panels")
    th.windowArt = false
    assert(A.PanelAlpha("card") == nil, "Window art off: solid panels")
    th.windowArt = was
    local cw = ns.Config and ns.Config.frame
    if cw then assert(cw.surface and cw.PaintArt, "settings window: its own art") end
    -- a plugin written for the old art kit keeps loading, and is told there is no art to draw over
    local VUI = env.VortexUI
    assert(VUI:Supports(1, 2) and VUI:ArtEnabled() == false, "art calls answer")
    local h = VUI:OverrideArt("Test", { ["background.image"] = "x" })
    h:Set("a", 1); h:Clear("a"); h:Remove()
    assert(VUI:ArtToken("logo.image") == nil and VUI:PaintArt({}, "card") == false and VUI:PaintIcon({}, "x") == false)
    assert(VUI:RegisterIcon("Test_Icon", { file = "x/i" }) == false and VUI:DressArt({}, "Toast.frame") == nil)
    VUI:SetModuleIcon("Chat", "x")
end)
try("switch and look table", function()
    local E = ns.Widgets.Metrics
    assert(E and E.toggle.w == 38 and E.toggle.h == 20 and E.row.h == 50, "look table")
    local tg = ns.Widgets:Toggle(env.UIParent)
    local function near(a, b) return math.abs(a - b) < 0.5 end -- (sizes stand on whole screen pixels)
    assert(near(tg:GetWidth(), 38) and near(tg.knob:GetWidth(), tg:GetHeight() - 2 * E.toggle.pad), "38x20, a knob 3 px inside it")
    tg:SetValue(true)
    assert(tg.progress == 1 and tg:GetValue() == true, "on")
    tg:SetValue(false)
    assert(tg.progress == 0, "off")
end)
try("slider, checkbox and fields", function()
    local W = ns.Widgets
    local setL, getL = frameMethods.SetFrameLevel, frameMethods.GetFrameLevel -- real levels, for the order of the parts
    frameMethods.SetFrameLevel = function(self, l) rawset(self, "__lvlT", l) end
    frameMethods.GetFrameLevel = function(self) return rawget(self, "__lvlT") or 1 end
    local sl = W:Slider(env.UIParent, 0, 10, 1)
    local top, fill, track = sl.knob:GetFrameLevel(), sl.fillFrame:GetFrameLevel(), sl.trackFrame:GetFrameLevel()
    frameMethods.SetFrameLevel, frameMethods.GetFrameLevel = setL, getL
    assert(sl.glow and math.abs(sl.thumb:GetWidth() - W.Metrics.slider.knob) < 0.5 and sl.box:GetWidth() == 46, "14 px knob, halo, 46 px box")
    assert(top > fill and fill > track, "the knob is drawn under its track")
    rawset(sl.bar, "SetScript", function(_, k, fn) assert(k ~= "OnUpdate" or fn == nil, "slider drag must not use OnUpdate") end)
    local down = sl.bar:GetScript("OnMouseDown"); if down then down(sl.bar) end
    assert(sl.dragTicker, "drag follows on a ticker")
    local up = sl.bar:GetScript("OnMouseUp"); if up then up(sl.bar) end
    assert(not sl.dragTicker, "ticker stops on release")
    rawset(sl.bar, "SetScript", nil)
    local cb = W:Checkbox(env.UIParent)
    assert(cb:GetWidth() == 18 and not cb.mark:IsShown(), "18 px box, empty")
    cb:SetValue(true); assert(cb.mark:IsShown() and cb:GetValue(), "checked shows the check mark")
    local dd = W:Dropdown(env.UIParent, { { value = 1, label = "a" }, { value = 2, label = "b" } })
    dd:SetValue(1)
    assert(dd.fill and dd:GetHeight() == 26 and dd.Look, "flat dropdown box")
    dd:GetScript("OnClick")(dd); W.HideDropdownList()
    local sw = W:ColorSwatch(env.UIParent, false, "accent.primary")
    assert(sw.swatch and sw:GetWidth() == 44, "swatch")
    local seg = W:Segmented(env.UIParent, { { value = "a" }, { value = "b" } }); seg:SetValue("a")
    local tabs = W:Tabs(env.UIParent, { { value = 1, label = "One" }, { value = 2, label = "Two" } }); tabs:SetValue(2)
    assert(tabs.tabs[2].bar:IsShown() and not tabs.tabs[1].bar:IsShown(), "open tab underlined")
    -- GUI polish plan §1: tabs that do not fit tighten, then go to "More"; the open tab always stays on the strip
    local many = {}
    for i = 1, 9 do many[i] = { value = i, label = "Sub-page number " .. i } end
    local strip = W:Tabs(env.UIParent, many)
    strip:SetWidth(5000); strip:Arrange()
    assert(not strip.overflow and not strip.more:IsShown() and strip.pad == W.TAB_PAD, "a wide strip shows every tab")
    strip:SetWidth(420); strip:SetValue(9)
    assert(strip.overflow and strip.more:IsShown(), "a narrow strip puts the rest in More")
    assert(strip.tabs[9]:IsShown() and strip.tabs[9].bar:IsShown(), "the open tab stays on the strip")
    local right = 0
    for _, b in ipairs(strip.tabs) do
        if b:IsShown() then right = math.max(right, b.x + b:GetWidth()) end
    end
    assert(strip.more.x >= right and strip.more.x + strip.more:GetWidth() <= 420 + 1, "the tabs and More fit the strip: " .. right)
    local b = W:Button(env.UIParent, "x")
    assert(not b.art and not b.shine, "no picture art on buttons")
end)
try("group frames blizzard fallback", function()
    local M = ns.modules.GroupFrames
    M.db.mode = "blizzard"
    assert(M:ShowTest(true) and M:ShowTest(false), "Blizzard-mode test")
    M:EnableBlizzard(); M:RefreshBlizzard()
    M.db.mode = "vortex"
end)
try("group frames depth (S11)", function()
    local n = ns.Config.CountSettings(ns.options.GroupFrames)
    assert(n >= 67, ("GroupFrames has %d of 67 settings"):format(n))
    print(("  GroupFrames settings: %d"):format(n))
end)

-- cooldown manager (S12): pure layout helpers, the viewers re-laid on Vortex's grid, custom bars (secret-safe),
-- reminders, Test samples, movers, the Cooldown Text claim, depth
try("cooldown manager helpers", function()
    local M = ns.modules.Tracker
    local L = { size = 40, perRow = 4, rows = 2, rowDelta = 0, spacing = 2, growth = "RIGHT", wrap = "DOWN", center = false,
        overflow = "hide" }
    local pos, w, h, left = M.Grid(10, L)
    assert(#pos == 8 and left == 2 and w == 4 * 40 + 3 * 2 and h == 2 * 40 + 2, "grid with a cap")
    assert(pos[1].x == 0 and pos[1].y == 0 and pos[5].x == 0 and pos[5].y == 42 and pos[4].x == 126, "grid positions")
    L.overflow = "row"
    pos, w, h, left = M.Grid(10, L)
    assert(#pos == 10 and left == 0 and h == 3 * 40 + 2 * 2, "overflow adds rows")
    L.center, L.rowDelta = true, -10
    pos = M.Grid(6, L)
    assert(pos[5].size == 30 and pos[5].x == (166 - (2 * 30 + 2)) / 2, "short later rows centre and shrink")
    L.growth, L.wrap, L.center, L.rowDelta = "LEFT", "UP", false, 0
    pos, w, h = M.Grid(5, L)
    assert(pos[1].x == w - 40 and pos[1].y == h - 40 and pos[5].y == 0, "left and up")
    L.growth, L.wrap = "DOWN", "DOWN"
    pos = M.Grid(5, L)
    assert(M.WrapFor("DOWN", "DOWN") == "RIGHT" and pos[2].y == 42 and pos[5].x == 42, "vertical growth wraps right")
    local ys, total = M.Stack(3, { height = 20, spacing = 2, wrap = "UP" })
    assert(total == 64 and ys[1] == 44 and ys[3] == 0, "bars stack up")
    local list = M.ParseList(" 133, Fireball ;item:5512\ntrinket2,, ")
    assert(#list == 4 and list[1].kind == "spell" and list[1].id == 133 and list[2].kind == "name"
        and list[3].kind == "item" and list[3].id == 5512 and list[4].kind == "slot" and list[4].id == 14, "custom list")
    local vis = { mode = "combat", mounted = true, vehicle = true, spec1 = true, spec2 = false, spec3 = true, spec4 = true }
    assert(M.Visible(vis, { combat = true, spec = 1 }) and not M.Visible(vis, { combat = false, spec = 1 }), "combat only")
    assert(not M.Visible(vis, { combat = true, spec = 2 }) and M.Visible(vis, { combat = true }), "spec filter")
    assert(not M.Visible(vis, { combat = true, mounted = true }), "hidden while mounted")
    vis.mode = "combatOrTarget"
    assert(M.Visible(vis, { target = true }) and not M.Visible({ mode = "never" }, {}), "either / never")
    M.db.fade.enabled = true
    assert(M:AlphaFor("essential", { combat = false }) == M.db.fade.alpha and M:AlphaFor("essential", { combat = true }) == 1,
        "fade out of combat")
    M.db.viewers.utility.visibility.mode = "target"
    assert(M:AlphaFor("utility", { combat = true }) == 0, "visibility hides")
    M.db.viewers.utility.visibility.mode, M.db.fade.enabled = "always", false
end)
try("cooldown manager viewers", function()
    local M, CT = ns.modules.Tracker, ns.modules.CooldownText
    local function item(i, bars)
        local f = env.CreateFrame("Frame")
        if bars then -- BuffBar items: an icon frame holding the texture, a status bar with name and duration
            f.Icon = env.CreateFrame("Frame", nil, f)
            f.Icon.Icon = f.Icon:CreateTexture()
            f.Bar = env.CreateFrame("StatusBar", nil, f)
            f.Bar.Name, f.Bar.Duration = f.Bar:CreateFontString(), f.Bar:CreateFontString()
        else
            f.Icon = f:CreateTexture()
        end
        f.Cooldown = env.CreateFrame("Cooldown", nil, f)
        f.layoutIndex = 20 - i
        rawset(f, "SetPoint", function(self, _, _, _, x, y) self.at = { x, y } end)
        rawset(f, "SetAlpha", function(self, a) self.alpha = a end)
        f.RefreshIconDesaturation = function() end
        f.RefreshSpellCooldownInfo = function() end
        f.RefreshIconColor = function() end
        return f
    end
    local made = {}
    for _, def in ipairs(M.VIEWERS) do
        if def.frame then
            local v = env.CreateFrame("Frame", def.frame, env.UIParent)
            rawset(env, def.frame, v)
            v.items = {}
            for i = 1, 10 do v.items[i] = item(i, def.bars) end
            v.itemFramePool = { EnumerateActive = function()
                local i = 0
                return function() i = i + 1; return v.items[i] end
            end }
            v.OnAcquireItemFrame = function() end
            v.Layout = function() end
            made[def.key] = v
        end
    end
    fire("ADDON_LOADED", "Blizzard_CooldownViewer")
    local ess = made.essential
    assert(M.viewerFrames.essential == ess and M.viewerFrames.bars == made.bars, "viewers not hooked")
    for key, v in pairs(made) do for _, f in ipairs(v.items) do v:OnAcquireItemFrame(f) end; v:Layout(); M:LayoutViewer(key) end
    local L = M.db.viewers.essential.layout
    L.perRow, L.rows, L.overflow, L.center = 4, 2, "hide", false
    M:LayoutViewer("essential")
    -- sorted by layoutIndex: item 10 (index 10) first; the two last (items 1, 2) are left over
    assert(ess.items[10].at[1] == 0 and ess.items[10].at[2] == 0, "first icon at the grid's corner")
    assert(ess.items[1].alpha == 0 and ess.items[2].alpha == 0 and ess.items[3].alpha == 1, "overflow hidden")
    L.overflow = "utility"
    M:LayoutViewer("essential")
    assert(#M.essentialOverflow == 2, "overflow handed to Utility")
    L.perRow, L.rows, L.overflow, L.center = 8, 2, "row", true
    -- Edit Mode viewers keep their place; mover mode anchors at the saved point
    M.db.viewers.utility.position.mode = "mover"
    M:LayoutViewer("utility")
    local movers = ns:GetModule("Movers")
    local e = movers and movers:GetEntry("cdm.utility")
    assert(e and e.store.active(), "utility mover")
    e.store.set({ point = "TOP", x = 5, y = -60 })
    assert(M.db.viewers.utility.position.x == 5, "mover set")
    e.store.reset()
    assert(M.db.viewers.utility.position.mode == "mover" and M.db.viewers.utility.position.y == -200, "mover reset")
    M.db.viewers.utility.position.mode = "editmode"
    assert(movers:GetEntry("cdm.custom1") and movers:GetEntry("cdm.reminders"), "custom bar and reminder movers")
    -- countdown numbers: one owner. Cooldown Text by default, the viewer's own font when it claims them
    local cd = ess.items[3].Cooldown
    M.db.viewers.essential.timerSource = "own"
    M.StyleItem("essential", ess.items[3])
    M.db.viewers.essential.timerSource = "cooldowntext"
    M.StyleItem("essential", ess.items[3])
    assert(CT.Claim and cd, "Cooldown Text claim API")
    -- behaviour hooks: GCD swipe, ready glow after a real cooldown, proc glows in every style
    M.db.viewers.essential.hideGCD, M.db.viewers.essential.readyGlow = true, "pixel"
    local f = ess.items[4]
    f.isOnGCD, f.isOnActualCooldown = true, true
    f:RefreshSpellCooldownInfo()
    assert(M.RealReady(f), "real cooldown not noted")
    local done = env.C_Timer
    rawset(env, "C_Timer", { After = function() end, NewTimer = function() return { Cancel = function() end } end,
        NewTicker = function() return { Cancel = function() end } end })
    local script = f.Cooldown:GetScript("OnCooldownDone")
    if script then script(f.Cooldown) end
    rawset(env, "C_Timer", done)
    for _, style in ipairs({ "pixel", "autocast", "button", "none", "blizzard" }) do
        M.db.viewers.essential.procGlow = style
        if env.ActionButtonSpellAlertManager.ShowAlert then env.ActionButtonSpellAlertManager:ShowAlert(f) end
    end
    M.db.viewers.essential.hideGCD, M.db.viewers.essential.readyGlow = false, "none"
    -- every look the pages offer
    for _, key in ipairs({ "essential", "buffs", "bars" }) do
        local v = M.db.viewers[key]
        v.square, v.keybinds = false, true; M:Refresh()
        v.square, v.keybinds = true, false
        v.layout.enabled = false; M:Refresh(); v.layout.enabled = true
    end
    M.db.viewers.bars.layout.iconSide = "RIGHT"; M:LayoutViewer("bars")
    M.db.viewers.bars.layout.iconSide = "OFF"; M:LayoutViewer("bars")
    M.db.viewers.bars.layout.iconSide = "LEFT"; M:Refresh()
end)
try("cooldown manager custom bars", function()
    local M = ns.modules.Tracker
    local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
    local desat, alphaBool, texts = {}, 0, {}
    local saved = {}
    for _, k in ipairs({ "C_Spell", "C_SpellBook", "C_Item", "C_CurveUtil", "C_SpellActivationOverlay", "GetInventoryItemID",
        "issecretvalue", "CooldownFrame_Set" }) do saved[k] = rawget(env, k) end
    local duration = { IsZero = function() return SECRET end }
    rawset(env, "C_Spell", setmetatable({
        GetSpellIDForSpellIdentifier = function(name) return name == "Fireball" and 133 or nil end,
        GetSpellCooldownDuration = function() return duration end,
        GetSpellChargeDuration = function() return duration end,
        GetSpellDisplayCount = function() return SECRET end,
        GetSpellCooldown = function() return { isOnGCD = SECRET } end,
        GetSpellTexture = function() return 135812 end,
        GetSpellName = function() return "Well Fed" end,
    }, { __index = saved.C_Spell }))
    rawset(env, "C_SpellBook", { IsSpellKnown = function() return true end })
    rawset(env, "C_Item", setmetatable({ GetItemCount = function() return 3 end, GetItemSpell = function() return "Use" end,
        GetItemCooldown = function() return 0, 0, 1 end, GetItemIconByID = function() return 134400 end },
        { __index = saved.C_Item }))
    rawset(env, "C_CurveUtil", { EvaluateColorValueFromBoolean = function(b, t, f)
        assert(b == SECRET or type(b) == "boolean", "curve input"); return b == true and t or f end })
    rawset(env, "C_SpellActivationOverlay", { IsSpellOverlayed = function() return SECRET end })
    rawset(env, "GetInventoryItemID", function(_, slot) return slot == 13 and 1234 or nil end)
    rawset(env, "issecretvalue", function(v) return v == SECRET end)
    rawset(env, "CooldownFrame_Set", function() end)
    local Secret = ns.Secret
    local oldIs = Secret.IsSecret
    Secret.IsSecret = env.issecretvalue
    local v = M.db.viewers.custom1
    v.enabled, v.list, v.trinkets, v.readyGlow, v.show, v.keybinds = true, "133, Fireball, item:5512, 99999", true, "pixel",
        "cooldown", true
    M:BuildCustom("custom1")
    local bar = M.customBars.custom1
    -- 133, Fireball (133), item:5512, spell 99999 (known in this stub), trinket 1 (has a use); trinket 2 is empty
    assert(#bar.entries == 5 and bar.entries[2].id == 133 and bar.entries[3].kind == "item" and bar.entries[5].slot == 13,
        "custom entries: " .. #bar.entries)
    local f = bar.icons[1]
    rawset(f.Icon, "SetDesaturation", function(_, d) desat[#desat + 1] = d end)
    rawset(f, "SetAlphaFromBoolean", function(_, b) assert(b == SECRET or type(b) == "boolean"); alphaBool = alphaBool + 1 end)
    rawset(f.Count, "SetText", function(_, t) texts[#texts + 1] = t end)
    M:UpdateCustom()
    assert(#desat >= 1 and alphaBool >= 1 and texts[#texts] == SECRET, "secret readiness reached its sinks only")
    for _, show in ipairs({ "ready", "always" }) do v.show = show; M:UpdateCustom() end
    v.procGlow = "pixel"; M:UpdateCustom()
    v.procGlow = "blizzard"; M:UpdateCustom()
    -- a plain answer: off cooldown, no GCD
    duration.IsZero = function() return true end
    M:UpdateCustom()
    v.list, v.trinkets = "", false
    M:BuildCustom("custom1")
    assert(#M.customBars.custom1.entries == 0 and not bar.icons[1]:IsShown(), "emptied bar")
    v.list, v.trinkets, v.show, v.readyGlow, v.keybinds = "", true, "always", "none", false
    Secret.IsSecret = oldIs
    for k, val in pairs(saved) do rawset(env, k, val) end
    M:RefreshCustom()
    M:ApplyVisibility()
end)
try("cooldown manager reminders", function()
    local M = ns.modules.Tracker
    local r = M.db.reminders
    local saved = { IsInInstance = rawget(env, "IsInInstance"), C_UnitAuras = rawget(env, "C_UnitAuras"),
        UnitClass = rawget(env, "UnitClass"), C_SpellBook = rawget(env, "C_SpellBook"), C_Item = rawget(env, "C_Item"),
        UnitExists = rawget(env, "UnitExists"), InCombatLockdown = rawget(env, "InCombatLockdown"),
        IsMounted = rawget(env, "IsMounted"), UnitInVehicle = rawget(env, "UnitInVehicle") }
    rawset(env, "IsMounted", function() return false end)
    rawset(env, "UnitInVehicle", function() return false end)
    rawset(env, "IsInInstance", function() return true, "party" end)
    rawset(env, "C_UnitAuras", { GetPlayerAuraBySpellID = function() return nil end, GetAuraDataBySpellName = function() return nil end })
    rawset(env, "UnitClass", function() return "Mage", "MAGE", 8 end)
    rawset(env, "C_SpellBook", { IsSpellKnown = function() return true end })
    rawset(env, "C_Item", setmetatable({ GetItemCount = function() return 0 end }, { __index = saved.C_Item }))
    rawset(env, "InCombatLockdown", function() return false end)
    local missing = {}
    for _, name in ipairs(M:MissingReminders()) do missing[name] = true end
    if RETAIL then
        assert(missing.flask and missing.food and missing.raidBuff and not missing.rune, "retail reminders")
    else
        assert(not missing.flask and not missing.raidBuff, "spell-ID reminders are retail-only")
    end
    assert(not missing.pet and not missing.healthstone, "a mage needs no pet and no warlock is near")
    rawset(env, "UnitClass", function() return "Warlock", "WARLOCK", 9 end)
    rawset(env, "UnitExists", function() return false end)
    missing = {}
    for _, name in ipairs(M:MissingReminders()) do missing[name] = true end
    assert(missing.pet and missing.healthstone, "warlock: pet and healthstone")
    rawset(env, "IsInInstance", function() return false, "none" end)
    assert(#M:MissingReminders() == 0, "instances only")
    r.instancesOnly = false
    M:RefreshReminders()
    r.sound = "AlertOnYou"; M:RefreshReminders(); r.sound = ""
    fire("READY_CHECK")
    r.instancesOnly = true
    for k, val in pairs(saved) do rawset(env, k, val) end
    M:RefreshReminders()
end)
try("cooldown manager test and preview", function()
    local M = ns.modules.Tracker
    M.db.viewers.custom2.enabled = true
    assert(M:ShowTest(true) and M.testShown, "Test samples")
    M.db.viewers.essential.procGlow = "autocast"; M:Refresh()
    assert(M:ShowTest(false) and not M.testShown, "Test hides")
    M.db.viewers.custom2.enabled, M.db.viewers.essential.procGlow = false, "blizzard"
    for _, key in ipairs({ "essential", "utility", "buffs", "bars", "custom1", "custom3" }) do
        local stage = ns.Previews:Create("tracker", env.CreateFrame("Frame"), M, { scope = { unit = key } })
        M.db.viewers[key].readyGlow, M.db.viewers[key].keybinds = "pixel", true
        stage:Redraw()
        M.db.viewers[key].readyGlow, M.db.viewers[key].keybinds = "none", false
    end
    fire("PLAYER_REGEN_DISABLED"); fire("PLAYER_REGEN_ENABLED"); fire("PLAYER_TARGET_CHANGED")
    fire("PLAYER_SPECIALIZATION_CHANGED", "player"); fire("SPELL_UPDATE_COOLDOWN"); fire("UPDATE_BINDINGS")
end)
try("cooldown manager depth (S12)", function()
    local n = ns.Config.CountSettings(ns.options.Tracker)
    assert(n >= 59, ("Tracker has %d of 59 settings"):format(n))
    print(("  Tracker settings: %d"):format(n))
end)

-- chat, minimap, tooltips (S13a): pure helpers, restricted-chat filters (secret pass-through), windows and bar,
-- minimap shapes, elements and texts, tooltip extras (secret-safe), previews, depth
try("minimap helpers (S13a)", function()
    local MM = ns.modules.Minimap
    assert(MM.SnapRect(83) == 80 and MM.SnapRect(nil) == 80 and MM.SnapRect(52) == 50, "rectangle heights snap")
    assert(MM.BandInset("RECTANGLE", 80, 200) == 20 and MM.BandInset("SQUARE", 80, 200) == 0, "band inset")
    assert(MM.MaskFor("ROUND") == nil and MM.MaskFor("SQUARE") == ns.Media.textures.WHITE, "round/square masks")
    assert(MM.MaskFor("RECTANGLE", 60) == ns.Media.textures.MINIMAP_RECT60, "rectangle mask")
    assert(MM.FormatCoords(0.4823, 0.617, 1) == "48.2  61.7", "coords one decimal: " .. MM.FormatCoords(0.4823, 0.617, 1))
    assert(MM.FormatCoords(0.4823, 0.617, 0) == "48  62" and MM.FormatCoords(0.5, 0.5, 2) == "50.00  50.00", "coords")
    local ig = MM.ParseIgnore(" Alpha, beta ;Gamma ,, ")
    assert(ig.alpha and ig.beta and ig.gamma and not ig[""], "ignore list")
    local conv = ns.Migrations.CONVERTS[1]
    assert(conv[1] == "Minimap" and conv[2] == "square" and conv[3] == "shape", "minimap convert row")
    assert(conv[4](false) == "ROUND" and conv[4](true) == "SQUARE", "square -> shape values")
end)
try("minimap shapes and elements (S13a)", function()
    local MM = ns.modules.Minimap
    local db = MM.db
    for _, shape in ipairs({ "ROUND", "RECTANGLE", "SQUARE" }) do
        db.shape = shape
        assert(MM:Shape() == shape, "shape " .. shape)
        MM:Refresh()
        ns.Previews:Create("minimap", env.CreateFrame("Frame"), MM, {}):Redraw()
    end
    db.shape = "TRIANGLE"
    assert(MM:Shape() == "SQUARE", "unknown shapes fall back to square")
    db.shape = "SQUARE"
    local cal = env.GameTimeFrame
    db.calendar, db.mail, db.zoomButtons = false, false, false
    MM:ApplyElements()
    if cal then assert(MM:IsTucked(cal), "calendar not tucked") end
    db.calendar, db.mail, db.zoomButtons = true, true, true
    MM:ApplyElements()
    if cal then assert(not MM:IsTucked(cal), "calendar not given back") end
    db.autoZoom, db.coordDecimals, db.zonePvP, db.binSize, db.binIgnore = 5, 2, false, 34, "Alpha"
    MM:Refresh()
    fire("MINIMAP_UPDATE_ZOOM"); fire("MINIMAP_PING", "player", 0, 0)
    fire("ADDON_LOADED", "Blizzard_TimeManager"); fire("ADDON_LOADED", "Blizzard_WorldMap")
    db.autoZoom, db.coordDecimals, db.zonePvP, db.binSize, db.binIgnore = 0, 1, true, 28, ""
    MM:Refresh()
end)
try("chat helpers (S13a)", function()
    local C = ns.modules.Chat
    assert(C.ShortChannel("2. Trade - City") == "2" and C.ShortChannel("Guild") == "Guild", "short channel")
    local words = C.ParseKeywords("keys, , ara-kara", "Vortexia")
    assert(#words == 3, "keywords parsed: " .. #words)
    local out, hit = C.Highlight("ready Vortexia? keys up", words, "ff0000")
    assert(hit and out:find("|cffff0000Vortexia|r", 1, true) and out:find("|cffff0000keys|r", 1, true), "highlight")
    local _, partial = C.Highlight("Vortexias", { "Vortexia" }, "ff0000")
    assert(not partial, "keywords match whole words only")
    local link = "|cffa335ee|Hitem:19019::|h[Vortexia]|h|r"
    assert(C.Highlight(link, { "Vortexia" }, "ff0000") == link, "keywords inside links are left alone")
    local u, uhit = C.URLs("see www.example.com now", function(x) return "<" .. x .. ">" end)
    assert(uhit and u:find("<www.example.com>", 1, true), "urls")
    local d = C.DecorateLinks("|Hitem:19019::|h[Sword]|h", true, true, function() return { level = 684, icon = 123 } end)
    assert(d:find("(684)", 1, true) and d:find("|T123:0|t", 1, true), "item level and icon on links: " .. d)
    assert(C.DecorateLinks("x", false, false) == "x", "decorating off")
    local t = C.NewThrottle()
    assert(not t("a", 1, 0, 10) and not t("a", 1, 0, 10), "first line passes in every window")
    assert(t("a", 2, 5, 10), "repeat inside the window is dropped")
    assert(not t("a", 3, 30, 10), "repeat after the window passes")
    local pts, w, h = C.BarLayout(5, "TOP")
    assert(#pts == 5 and w == 108 and h == 20, "top bar layout")
    _, w, h = C.BarLayout(5, "LEFT")
    assert(w == 20 and h == 108, "left bar layout")
    assert(C.Initial("Say") == "S" and C.Initial("Ärger") == "Ä", "initials (UTF-8)")
    assert(#C.TimestampValues() >= 1, "timestamp values")
end)
try("chat filters (S13a)", function()
    local C = ns.modules.Chat
    local db = C.db
    db.shortChannels, db.throttle, db.keywords = true, 0, "keys"
    C:RefreshMessages()
    local r = { C.Filter(nil, "CHAT_MSG_CHANNEL", "keys tonight", "Bob", "", "2. Trade", "", 0, 2, "", 0, 0, 77, "") }
    assert(r[1] == false and r[5] == "2", "channel shortened through arg4: " .. tostring(r[5]))
    assert(r[2]:find("keys", 1, true), "message kept")
    local SECRET = {}
    local isSecret = ns.Secret.IsSecret
    ns.Secret.IsSecret = function(v) return v == SECRET end
    local s = { C.Filter(nil, "CHAT_MSG_CHANNEL", SECRET, "Bob", "", "2. Trade") }
    assert(#s == 1 and s[1] == false, "secret messages pass untouched")
    assert(C.SenderFilter(nil, SECRET) == nil, "secret sender names pass untouched")
    ns.Secret.IsSecret = isSecret
    db.shortChannels, db.keywords = false, ""
    C:RefreshMessages()
end)
try("chat windows and bar (S13a)", function()
    local C = ns.modules.Chat
    local db = C.db
    db.skinWindows, db.chatBar, db.editBoxTop, db.skinEditBox, db.hideInCombat = true, true, true, true, true
    db.sideButtons, db.scrollButton, db.selectedTabColor, db.maxLines = false, true, { r = 1, g = 0, b = 0 }, 256
    C:Refresh()
    fire("PLAYER_REGEN_DISABLED"); fire("PLAYER_REGEN_ENABLED")
    db.chatBarSide = "LEFT"; C:RefreshBar()
    C.ShowIconPicker(env.CreateFrame("Frame"))
    for _, v in ipairs({ true, false }) do
        db.shortChannels, db.itemLevels, db.roleIcons, db.keywordOwnName = v, v, v, v
        ns.Previews:Create("chat", env.CreateFrame("Frame"), C, {}):Redraw()
    end
    db.skinWindows, db.chatBar, db.editBoxTop, db.skinEditBox, db.hideInCombat = false, false, false, false, false
    db.sideButtons, db.selectedTabColor, db.maxLines, db.chatBarSide = true, false, 0, "TOP"
    db.shortChannels, db.itemLevels, db.roleIcons, db.keywordOwnName = false, true, true, true
    C:Refresh()
end)
try("the tooltip of the game's aura buttons wears the same look", function()
    local M, was = ns.modules.Tooltip, rawget(env, "AuraContainerInbound")
    local keep, reset, got = ns.Util.DeepCopy(M.db), 0, nil
    rawset(env, "AuraContainerInbound", { SetTooltipBackdrop = function(o) got = o end, ResetTooltipStyle = function() reset, got = reset + 1, nil end })
    local ok, e = pcall(function()
        M.db.skin, M.db.border, M.db.backdrop = true, { style = "solid", size = 1, round = 4, color = { r = 1, g = 0, b = 0 } },
            { style = "solid", alpha = 0.7, color = { r = 0, g = 1, b = 0 } }
        M:Refresh()
        local info = got.backdropInfo
        assert(info.edgeFile:find("Edge1_%d$") and info.edgeSize == 14 * info.insets.left, "a round corner: " .. tostring(info.edgeFile))
        assert(got.centerColor.g == 1 and got.centerColor.a == 0.7 and got.borderColor.r == 1, "the colours")
        M.db.border.round, M.db.border.size = 0, 2
        M:Refresh()
        info = got.backdropInfo
        assert(info.edgeFile == ns.Media.textures.WHITE and info.edgeSize == info.insets.left, "a square one")
        M.db.border.style = "none"
        M:Refresh()
        assert(got.backdropInfo.edgeFile == nil and got.backdropInfo.insets.left == 0, "no border")
        got = nil
        ns.Events:Fire("VUI_THEME_CHANGED")
        assert(got, "another theme, and it keeps the old look")
        M.db.skin = false
        M:Refresh(); M:Refresh()
        assert(reset == 1 and not got, "the game's look comes back, once")
    end)
    for k, v in pairs(keep) do M.db[k] = v end
    M:Refresh()
    rawset(env, "AuraContainerInbound", was)
    assert(ok, e)
end)

try("tooltip extras (S13a)", function()
    local T = ns.modules.Tooltip
    local lines, tip = {}, { AddLine = function() end }
    local addColored = env.GameTooltip_AddColoredLine
    rawset(env, "GameTooltip_AddColoredLine", function(_, text) lines[#lines + 1] = text end)
    local creature = env.UnitCreatureID
    rawset(env, "UnitCreatureID", function() return 154424 end)
    T.db.ids = true
    T:AddID(tip, "unit", {}, "mouseover")
    assert(lines[1] == ns.L.TOOLTIP_ID_NPC:format(154424), "npc id from UnitCreatureID: " .. tostring(lines[1]))
    T.db.idKinds.unit = false
    T:AddID(tip, "unit", {}, "mouseover")
    assert(#lines == 1, "an unticked ID kind adds no line")
    T.db.idKinds.unit, T.db.ids = true, false
    rawset(env, "UnitCreatureID", creature); rawset(env, "GameTooltip_AddColoredLine", addColored)
    assert(T.IDLine("spell", 5) == ns.L.TOOLTIP_ID_SPELL:format(5) and T.IDLine("bogus", 1) == nil, "id lines")
    local line = T.CountLine(3, 13, 15)
    assert(line:find("3", 1, true) and line:find("10", 1, true) and line:find("2", 1, true), "count line " .. line)
    assert(T.CountLine(0, 0, 0) == nil, "nothing owned, no line")
    local saved = { env.InCombatLockdown, env.IsModifierKeyDown, env.IsShiftKeyDown }
    rawset(env, "InCombatLockdown", function() return true end)
    T.db.hideInCombat = true
    for mod, want in pairs({ ANY = true, NONE = true, SHIFT = true }) do
        T.db.combatModifier = mod
        rawset(env, "IsModifierKeyDown", function() return false end)
        rawset(env, "IsShiftKeyDown", function() return false end)
        assert(T:CombatHidden() == want, mod .. " without a key held")
    end
    rawset(env, "IsModifierKeyDown", function() return true end)
    T.db.combatModifier = "ANY"
    assert(not T:CombatHidden(), "holding a key shows the tooltip")
    T.db.combatModifier = "NONE"
    assert(T:CombatHidden(), "NONE always hides")
    rawset(env, "InCombatLockdown", saved[1]); rawset(env, "IsModifierKeyDown", saved[2])
    rawset(env, "IsShiftKeyDown", saved[3])
    T.db.hideInCombat, T.db.combatModifier = false, "ANY"
    for _, a in ipairs({ "CURSOR", "CURSOR_LEFT", "CURSOR_TOP", "MOVER", "DEFAULT" }) do
        T.db.anchor = a
        T:Refresh()
    end
    T.db.scale = 1.2; T:Refresh(); T.db.scale = 1; T:Refresh()
    T:OnInspectReady("Player-1-0ABCDEF")
    fire("INSPECT_READY", "Player-1-0ABCDEF")
    T.db.healthText, T.db.hidePvP, T.db.ids = true, true, true
    for _, v in ipairs({ true, false }) do
        T.db.classNames, T.db.guildRank, T.db.realm, T.db.inspect, T.db.mount, T.db.targetedBy = v, v, v, v, v, v
        ns.Previews:Create("tooltip", env.CreateFrame("Frame"), T, {}):Redraw()
    end
    T.db.healthText, T.db.hidePvP, T.db.ids = false, false, false
    T.db.classNames, T.db.guildRank, T.db.realm, T.db.inspect, T.db.mount, T.db.targetedBy = true, true, true, true, true, true
end)
try("chat, minimap and tooltip depth (S13a)", function()
    for key, target in pairs({ Chat = 51, Minimap = 41, Tooltip = 45 }) do
        local n = ns.Config.CountSettings(ns.options[key])
        assert(n >= target, ("%s has %d of %d settings"):format(key, n, target))
        print(("  %s settings: %d"):format(key, n))
    end
end)

-- S13b: bag window categories/sections, layout with stub bags, bank hook, count migration; data text panels and
-- tooltips; experience bar; window skins (load-on-demand and tabs); previews in every state; settings depth
try("bags window (S13b)", function()
    local B = ns.modules.Bags
    local order = B:CategoryOrder("junk,nope,new,junk")
    assert(order[1] == "junk" and order[2] == "new" and #order == #B.CATEGORIES, "category order normalisation")
    B.db.hiddenCats = "junk,other"
    assert(B:CategoryHidden("junk") and not B:CategoryHidden("other"), "Other can never be hidden")
    local info = { itemID = 1, quality = 0, stackCount = 3, itemName = "B" }
    assert(B:Categorize(0, nil, nil, {}) == "free", "empty slot is free")
    assert(B:Categorize(0, info, nil, { new = true }) == "new", "new first")
    assert(B:Categorize(0, info, nil, { junk = true }) ~= "junk", "hidden junk falls through")
    assert(B:Categorize(0, info, { isQuestItem = true }, {}) == "quest", "quest item")
    B.db.hiddenCats = ""
    local recs = {
        { bag = 0, slot = 1, order = 1, cat = "equipment", quality = 3, level = 700, name = "b" },
        { bag = 0, slot = 2, order = 2, cat = "equipment", quality = 4, level = 690, name = "a" },
        { bag = 5, slot = 1, order = 3, cat = "reagents", quality = 1, level = 0, name = "c" },
        { bag = 0, slot = 3, order = 4, cat = "free", quality = -1, level = 0, name = "" },
        { bag = 0, slot = 4, order = 5, cat = "free", quality = -1, level = 0, name = "" },
    }
    B.db.view, B.db.catSort, B.db.emptySlots = "categories", "quality", false
    local secs = B:Sections(recs)
    assert(secs[1].key == "equipment" and secs[1].slots[1].quality == 4, "quality sort inside a section")
    assert(secs[#secs].key == "free" and #secs[#secs].slots == 1, "one free slot kept when empty slots are off")
    B.db.catSort = "ilvl"
    assert(B:Sections(recs)[1].slots[1].level == 700, "item level sort")
    B.db.view, B.db.reagents = "combined", true
    secs = B:Sections(recs)
    assert(#secs == 2 and secs[2].key == "reagentBag" and #secs[1].slots == 4, "reagent bag section in the combined view")
    -- a stub backpack: three items, one free slot; the window lays them out and dresses them
    local saved = { env.C_Container, rawget(env, "NUM_TOTAL_EQUIPPED_BAG_SLOTS"), env.C_CurrencyInfo }
    rawset(env, "NUM_TOTAL_EQUIPPED_BAG_SLOTS", 5)
    rawset(env, "C_Container", setmetatable({
        GetContainerNumSlots = function(bag) return bag == 0 and 4 or (bag == 5 and 2 or 0) end,
        GetContainerItemInfo = function(bag, slot)
            if slot > 3 then return nil end
            return { itemID = slot, quality = slot, stackCount = slot, iconFileID = 1, itemName = "I" .. slot, hyperlink = "x" }
        end,
        GetContainerItemQuestInfo = function() return {} end, GetContainerNumFreeSlots = function() return 1 end,
        SortBags = function() end, GetSortBagsRightToLeft = function() return false end, SetSortBagsRightToLeft = function() end,
    }, { __index = env.C_Container }))
    rawset(env, "C_CurrencyInfo", { GetBackpackCurrencyInfo = function(i) return i == 1 and { iconFileID = 2, quantity = 50 } or nil end,
        GetCoinTextureString = function() return "1g" end })
    for _, view in ipairs({ "combined", "categories" }) do
        B.db.view = view
        B:EnableWindow()
        local win = B:GetWindow()
        assert(win, "window built for " .. view)
        win:Show()
        B:Layout()
        B:RefreshWindow()
        assert(win.free:GetText() ~= nil, "footer free count")
    end
    -- C1: item buttons are protected. In combat no button is created or laid out (a bigger bag looted mid-pull);
    -- the layout runs when combat ends, and a closed window is warmed out of combat.
    do
        local made, realCreate, realCombat = 0, env.CreateFrame, env.InCombatLockdown
        env.CreateFrame = function(kind, ...) if kind == "ItemButton" then made = made + 1 end return realCreate(kind, ...) end
        local slots = 30 -- (more than any test before had: a slot seen once has its button)
        env.C_Container.GetContainerNumSlots = function(bag) return bag == 0 and slots or (bag == 5 and 2 or 0) end
        env.C_Container.GetContainerItemInfo = function(_, slot) -- every slot holds an item (free slots collapse to one)
            return { itemID = slot, quality = 1, stackCount = 1, iconFileID = 1, itemName = "I" .. slot, hyperlink = "x" }
        end
        local win = B:GetWindow()
        win:Show(); B:Layout()
        made, slots = 0, 32
        env.InCombatLockdown = function() return true end
        B:Layout()
        assert(made == 0, "item buttons were created in combat: " .. made)
        env.InCombatLockdown = realCombat
        fire("PLAYER_REGEN_ENABLED")
        assert(made == 2, "the layout did not run after combat: " .. made)
        win:Hide()
        made, slots = 0, 34
        B:Layout()
        assert(made == 0, "a closed window lays out only when asked")
        B:Layout(true)
        assert(made == 2, "the closed window was not warmed: " .. made)
        env.CreateFrame = realCreate
    end
    B.SyncWindow()
    assert(B.BlizzardBagsOpen() == false, "no Blizzard bag frame is open in the harness")
    rawset(env, "C_Container", saved[1]); rawset(env, "NUM_TOTAL_EQUIPPED_BAG_SLOTS", saved[2]); rawset(env, "C_CurrencyInfo", saved[3])
    B.db.view = "blizzard"
    -- bank buttons get the same dressing
    local panel = { EnumerateValidItems = function()
        local done
        return function()
            if done then return nil end
            done = true
            local b = env.CreateFrame("Button")
            b.GetBankTabID = function() return 6 end
            b.GetContainerSlotID = function() return 1 end
            return b
        end
    end }
    B.OnBankItems(panel)
    for _, mode in ipairs({ "vortex", "blizzard", "off" }) do
        B.db.newGlow, B.db.junkDim, B.db.bind = mode, mode == "off", mode ~= "off"
        ns.Previews:Create("bags", env.CreateFrame("Frame"), B, {}):Redraw()
    end
    for _, view in ipairs({ "blizzard", "combined", "categories" }) do
        B.db.view, B.db.skin = view, view ~= "blizzard"
        ns.Previews:Create("bags", env.CreateFrame("Frame"), B, {}):Redraw()
    end
    B.db.view, B.db.skin, B.db.newGlow, B.db.junkDim, B.db.bind = "blizzard", true, "vortex", false, true
    -- 2.0 Bags.countSize moves into the count font spec
    local sv = { profiles = { P = { modules = { Bags = { countSize = 15 } } } } }
    ns.Migrations.steps[6].run(sv)
    assert(sv.profiles.P.modules.Bags.count.size == 15 and sv.profiles.P.modules.Bags.countSize == nil, "Bags.countSize not moved")
end)
try("data text panels (S13b)", function()
    local DT = ns.modules.DataTexts
    DT.db.panel2 = true
    DT.db.order2 = "gold,nope,clock,gold"
    local o2 = DT:Order2()
    assert(#o2 == 2 and o2[1] == "gold" and o2[2] == "clock", "panel 2 order normalisation")
    for _, key in ipairs(DT:Order1()) do assert(key ~= "gold" and key ~= "clock", "panel 1 skips panel 2 segments") end
    DT:MoveToPanel("fps", 2)
    assert(DT:Order2()[3] == "fps", "moved to panel 2")
    DT:MoveToPanel("fps", 1)
    assert(#DT:Order2() == 2, "moved back to panel 1")
    DT.db.panel2 = false
    assert(#DT:Order2() == 0 and #DT:Order1() == #DT.ORDER, "panel 2 off puts everything on panel 1")
    -- every segment and tooltip renders with stubs
    for _, key in ipairs(DT.ORDER) do DT.db[key] = true end
    DT.db.panel2, DT.db.width, DT.db.justify, DT.db.mouseover = true, 600, "CENTER", true
    DT.db.goldCopper, DT.db.clockRealm, DT.db.clock24 = true, true, false
    rawset(env, "GetGameTime", function() return 13, 5 end)
    local h, m = DT.ClockText(true, false)
    assert(h == "1:05" and m ~= "", "12 h realm clock")
    assert(DT.ClockText(true, true) == "13:05", "24 h realm clock")
    DT:Refresh()
    local bars = DT:GetBars()
    assert(bars[1] and bars[2], "two live panels")
    for _, key in ipairs(DT.ORDER) do
        if DT.TIPS[key] then
            local ok, err = pcall(DT.TooltipFor, DT, key)
            assert(ok, key .. " tooltip: " .. tostring(err))
        end
    end
    DT:SaveGold()
    assert(ns.DB.sv.global.gold["Tester - Realm"] == 12345678, "gold saved account-wide")
    -- the experience bar: text modes and the live bar
    local d = { kind = "xp", cur = 25, max = 100, rested = 10 }
    assert(DT.BarText(d, "percent") == "25%", "percent text")
    assert(DT.BarText(d, "mouseover", false) == "" and DT.BarText(d, "mouseover", true) == "25%", "mouseover text")
    assert(DT.BarText(d, "none") == "", "no text")
    DT.db.xpBar = true
    DT:RefreshBar()
    for _, mode in ipairs({ "percent", "current", "remaining", "mouseover", "none" }) do
        DT.db.barTextMode = mode
        ns.Previews:Create("datatexts", env.CreateFrame("Frame"), DT, {}):Redraw()
    end
    DT.db.xpBar = false
    DT:RefreshBar()
    for _, key in ipairs(DT.ORDER) do DT.db[key] = DT.defaults[key] end
    DT.db.panel2, DT.db.order2, DT.db.width, DT.db.justify, DT.db.mouseover = false, "", 0, "LEFT", false
    DT.db.goldCopper, DT.db.clockRealm, DT.db.clock24 = false, false, true
    DT:Refresh()
    assert(not RETAIL == not ns:Supports("mythicplus"), "keystone segment follows the mythicplus feature")
end)
try("window skins (S13b)", function()
    local S = ns.modules.Skins
    local entries = 0
    for _, e in ipairs(S.WINDOWS) do
        entries = entries + 1
        assert(S.db[e.key] ~= nil, "no default for skin " .. e.key)
    end
    assert(entries >= 24, "only " .. entries .. " skinned windows")
    -- a load-on-demand window is dressed when its addon loads
    local f = env.CreateFrame("Frame", "CollectionsJournal")
    env.CollectionsJournal = f
    f.CloseButton = env.CreateFrame("Button")
    f.Tabs = { env.CreateFrame("Button", nil, f), env.CreateFrame("Button", nil, f) }
    fire("ADDON_LOADED", "Blizzard_Collections")
    assert(S.IsWindowOn(f), "Collections not skinned on ADDON_LOADED")
    S.PaintTab(f.Tabs[1])
    env.CollectionsJournal = nil
    -- another addon's window: Premade Groups Filter's dialog is dressed when that addon loads
    local pgf = env.CreateFrame("Frame", "PremadeGroupsFilterDialog")
    env.PremadeGroupsFilterDialog = pgf
    fire("ADDON_LOADED", "PremadeGroupsFilter")
    assert(S.IsWindowOn(pgf), "Premade Groups Filter dialog not skinned")
    env.PremadeGroupsFilterDialog = nil
    for _, title in ipairs({ "vortex", "minimal", "blizzard" }) do
        S.db.titleStyle, S.db.closeStyle, S.db.tabs = title, title == "vortex" and "vortex" or "blizzard", title ~= "blizzard"
        S.db.character = title ~= "minimal"
        S.SkinWindow(env.CreateFrame("Frame"), false)
        ns.Previews:Create("skins", env.CreateFrame("Frame"), S, {}):Redraw()
    end
    S.db.titleStyle, S.db.closeStyle, S.db.tabs, S.db.character = "vortex", "vortex", true, true
    assert(S:Wanted({ key = "vault", feature = "vault" }) == RETAIL, "Great Vault skin is retail-only")
end)
try("bags, data texts and skins depth (S13b)", function()
    for key, target in pairs({ Bags = 42, DataTexts = 47, Skins = 28 }) do
        local n = ns.Config.CountSettings(ns.options[key])
        assert(n >= target, ("%s has %d of %d settings"):format(key, n, target))
        print(("  %s settings: %d"):format(key, n))
    end
end)

-- S14: quest data addon (load on demand, this client's slices only), record decode, availability filter,
-- spot checks against the source data, pins, minimap/arrow maths, automation, tracker dressing, preview, depth
try("quest data (S14)", function()
    local Q = ns.modules.Quests
    assert(Q and Q:IsEnabled(), "Quests module not enabled")
    local D = Q:Data()
    assert(D and env.C_AddOns.IsAddOnLoaded("Vortex_UI_Data"), "Vortex_UI_Data did not load on demand: " .. tostring(Q.dataError))
    local keys = {}
    for _, s in ipairs(D.slices) do keys[s.key] = true end
    if RETAIL then
        assert(keys.midnight and keys.tww and not keys.forever, "retail must load the Midnight and TWW slices only")
    else
        assert(keys.forever and not keys.midnight and not keys.tww, "Forever must load its own slice only")
    end
    assert(D.source and D.source.att and #D.manifest == 3, "manifest/provenance missing")
    local q = Q.Decode("100,5,500,250,10,1,9,8/1,,200/201,1,23,739,536", "tww", 7)
    assert(q.id == 100 and q.npc == 5 and q.x == 0.5 and q.y == 0.25 and q.minLevel == 10 and q.side == 1, "decode")
    assert(q.daily and q.repeatable and not q.weekly and #q.classes == 2 and #q.pre == 2 and q.need == 1, "decode flags")
    assert(q.turnMap == 23 and math.abs(q.turnX - 0.739) < 1e-9, "decode turn-in")
    -- availability against stub quest state
    local completed, logged = { [200] = true }, {}
    local saved = { env.C_QuestLog, env.UnitFactionGroup, env.UnitRace }
    rawset(env, "C_QuestLog", {
        IsQuestFlaggedCompleted = function(id) return completed[id] == true end,
        GetLogIndexForQuestID = function(id) return logged[id] end,
        GetNumQuestLogEntries = function() return 1 end,
        GetInfo = function() return { questID = 300, isHeader = false } end,
        ReadyForTurnIn = function(id) return id == 300 end,
        GetTitleForQuestID = function() return nil end,
        GetQuestObjectives = function() return { { text = "3/4 Boars", numFulfilled = 3, numRequired = 4, finished = false },
            { text = "Talk", finished = true } } end,
        GetQuestDifficultyLevel = function() return 82 end,
        GetQuestTagInfo = function() return { isElite = true } end,
        GetNextWaypoint = function() return nil end, GetQuestsOnMap = function() return {} end,
    })
    rawset(env, "UnitFactionGroup", function() return "Alliance" end)
    rawset(env, "UnitRace", function() return "Human", "Human", 1 end)
    local ctx = Q.Context()
    assert(ctx.side == 1 and ctx.race == 1 and ctx.class == 8 and ctx.level == 90, "context")
    Q.db.hideTrivial = false
    assert(Q:IsAvailable(q, ctx), "quest with one of two prerequisites done should be available")
    q.need = nil
    assert(not Q:IsAvailable(q, ctx), "both prerequisites needed")
    completed[201] = true
    assert(Q:IsAvailable(q, ctx), "prerequisites met")
    q.classes = { 1 }
    assert(select(2, Q:IsAvailable(q, ctx)) == "class", "class filter")
    q.classes, q.side = nil, 2
    assert(select(2, Q:IsAvailable(q, ctx)) == "side", "side filter")
    q.side = 0
    completed[100] = true
    assert(select(2, Q:IsAvailable(q, ctx)) == "done", "completed quests drop off")
    completed[100] = nil
    Q.db.hideTrivial = true
    assert(select(2, Q:IsAvailable(q, ctx)) == "trivial", "level 90 out-levels a TWW (cap 80) quest")
    Q.db.hideTrivial = false
    -- spot checks against the source data (ATT givers, QuestPOI turn-ins)
    if RETAIL then
        local r = Q:Record(86737)
        assert(r and r.npc == 235787 and r.map == 2393 and r.turnMap == 2395, "86737 giver/turn-in")
        assert(Q:NPCName(235787) == "Lor'themar Theron", "NPC names")
        local all = #Q:QuestsOnMap(2393)
        assert(all > 50, "Silvermoon quests")
        Q.db.slices.midnight = false
        assert(#Q:QuestsOnMap(2393) < all, "expansion filter")
        Q.db.slices.tww = false
        assert(#Q:QuestsOnMap(2393) == 0, "every expansion filtered")
        Q.db.slices.midnight, Q.db.slices.tww = true, true
    else
        local r = Q:Record(783)
        assert(r and r.npc == 823 and r.map == 1429 and r.side == 1, "783 giver in Elwynn")
        assert(#Q:QuestsOnMap(1429) > 20, "Elwynn quests")
    end
    -- tooltip lines and progress
    local lines, pct = Q.Progress(300)
    assert(#lines == 2 and pct == 88, "progress percentage " .. tostring(pct))
    local added = {}
    local tt = { AddLine = function(_, text) added[#added + 1] = text end }
    Q:AddQuestLines(tt, q, true)
    assert(#added >= 4, "quest tooltip lines")
    assert(Q.NPCFromGUID("Creature-0-1-2-3-235787-0000") == 235787 and Q.NPCFromGUID("Player-1-2") == nil, "NPC from GUID")
    -- level tag
    assert(Q.LevelTag(300) == "[82+] ", "level tag " .. tostring(Q.LevelTag(300)))
    -- pins: the game's quest lines plus data givers not already listed
    local savedLine = env.C_QuestLine
    rawset(env, "C_QuestLine", { RequestQuestLinesForMap = function() end,
        GetAvailableQuestLines = function() return { { questID = 1, x = 0.1, y = 0.2, questName = "Q", questLineName = "Line" } } end })
    local mapID = RETAIL and 2393 or 1429
    local keepLines, keepTurn = Q.db.questLines, Q.db.turnins
    Q.db.questLines, Q.db.turnins = true, true -- (off by default since 6 Dec: Blizzard's map shows its own)
    local pins = Q:PinsFor(mapID)
    Q.db.questLines, Q.db.turnins = keepLines, keepTurn
    assert(pins[1].questID == 1 and #pins > 5, "pins for map " .. mapID .. ": " .. #pins)
    Q:RefreshPins()
    Q:DrawWorldMap()
    rawset(env, "C_QuestLine", savedLine)
    -- turn-ins come from the data (retail)
    local turn = Q:TurnInsOnMap(23)
    assert(type(turn) == "table", "turn-ins")
    rawset(env, "C_QuestLog", saved[1]); rawset(env, "UnitFactionGroup", saved[2]); rawset(env, "UnitRace", saved[3])
end)
try("quest helper maths and automation (S14)", function()
    local Q = ns.modules.Quests
    local ox, oy = Q.MinimapOffset(0, 0, 50, 0, 100, 70)
    assert(math.abs(ox) < 1e-9 and math.abs(oy - 35) < 1e-9, "north is up")
    ox, oy = Q.MinimapOffset(0, 0, 50, 0, 100, 70, math.pi / 2)
    assert(math.abs(ox - 35) < 1e-6 and math.abs(oy) < 1e-6, "facing west puts north on the right")
    assert(Q.MinimapOffset(0, 0, 500, 0, 100, 70) == nil, "outside the minimap radius")
    local d, b = Q.Bearing(0, 0, 0, 30)
    assert(d == 30 and math.abs(b - math.pi / 2) < 1e-9, "west bearing")
    assert(Q.FormatETA(75) == "1:15" and Q.FormatETA(-1) == nil, "ETA format")
    -- reward picker: highest vendor value (price x count); off leaves it to the player
    local saved = { env.GetNumQuestChoices, env.GetQuestItemLink, env.GetQuestItemInfo, env.C_Item }
    rawset(env, "GetNumQuestChoices", function() return 3 end)
    rawset(env, "GetQuestItemLink", function(_, i) return "item" .. i end)
    rawset(env, "GetQuestItemInfo", function(_, i) return "n", 1, i == 3 and 5 or 1 end)
    local prices = { item1 = 900, item2 = 2000, item3 = 500 }
    rawset(env, "C_Item", { GetItemInfo = function(link) return link, nil, nil, nil, nil, nil, nil, nil, nil, nil, prices[link] end })
    Q.db.reward = "off"
    assert(Q:PickReward() == nil, "off leaves the choice")
    Q.db.reward = "vendor"
    assert(Q:PickReward() == 3, "vendor value x count")
    Q.db.reward = "sim"
    assert(Q:PickReward() == 3, "sim falls back to vendor value without results")
    Q.db.reward = "off"
    rawset(env, "GetNumQuestChoices", saved[1]); rawset(env, "GetQuestItemLink", saved[2])
    rawset(env, "GetQuestItemInfo", saved[3]); rawset(env, "C_Item", saved[4])
    -- gossip: hand in first, Shift pauses
    local picked = {}
    local savedG, savedShift = env.C_GossipInfo, rawget(env, "IsShiftKeyDown")
    rawset(env, "C_GossipInfo", {
        GetActiveQuests = function() return { { questID = 7, isComplete = true } } end,
        GetAvailableQuests = function() return { { questID = 8 } } end,
        SelectActiveQuest = function(id) picked[#picked + 1] = "turnin" .. id end,
        SelectAvailableQuest = function(id) picked[#picked + 1] = "accept" .. id end,
    })
    Q.db.autoAccept, Q.db.autoTurnIn = true, true
    rawset(env, "IsShiftKeyDown", function() return true end)
    fire("GOSSIP_SHOW")
    assert(#picked == 0, "Shift must pause automation")
    rawset(env, "IsShiftKeyDown", function() return false end)
    fire("GOSSIP_SHOW")
    assert(picked[1] == "turnin7", "finished quest handed in first")
    Q.db.autoTurnIn = false
    fire("GOSSIP_SHOW")
    assert(picked[2] == "accept8", "then quests accepted")
    Q.db.autoAccept = false
    rawset(env, "C_GossipInfo", savedG); rawset(env, "IsShiftKeyDown", savedShift)
    -- tracker dressing on a stub module with one quest block and a progress bar
    local fs = env.CreateFrame("Frame"):CreateFontString()
    local line = { Text = env.CreateFrame("Frame"):CreateFontString(), progressBar = { Bar = env.CreateFrame("StatusBar") } }
    local block = { id = 300, HeaderText = fs, ForEachUsedLine = function(_, fn) fn(line) end }
    local module = { Header = { Text = env.CreateFrame("Frame"):CreateFontString() },
        EnumerateActiveBlocks = function(_, fn) fn(block) end }
    Q.DressModule(module)
    Q:RefreshTracker()
    Q:ApplyCollapse()
    -- arrow and preview in every style
    for _, style in ipairs({ "vortex", "blizzard", "minimal" }) do
        Q.db.arrowStyle, Q.db.restyle, Q.db.level = style, style ~= "minimal", style == "vortex"
        Q:SetTarget(2393, 0.5, 0.5, "T")
        Q:RefreshArrow()
        ns.Previews:Create("quests", env.CreateFrame("Frame"), Q, {}):Redraw()
    end
    Q:ClearTarget()
    Q.db.arrowStyle, Q.db.restyle, Q.db.level = "vortex", true, true
end)
try("quests depth (S14)", function()
    local n = ns.Config.CountSettings(ns.options.Quests)
    assert(n >= 27, ("Quests has %d of 27 settings"):format(n))
    print(("  Quests settings: %d"):format(n))
    local inContent = false
    for _, g in ipairs(ns.Config.GROUPS) do
        if g.key == "windows" then for _, e in ipairs(g.entries) do if e == "Quests" then inContent = true end end end
    end
    assert(inContent, "Quests is not among the windows")
    local found = {}
    for _, item in ipairs(ns.options.Quests) do if item.key then found[item.key] = true end end
    assert((found.turnins == true) == RETAIL and (found["slices.forever"] == true) == not RETAIL, "flavour-gated quest rows")
end)

-- S15: group finder: the filter language, records from a stub C_LFGList (secret fields read as unknown), Vortex
-- filters, sort and presets, the game's advanced filter, entry/tooltip/applicant decoration, the panel and its
-- best matches, the secure sign-up helpers (never a sign-up call of ours), preview, depth; Forever: gated off
try("group finder expression (S15)", function()
    if ns.modules.GroupFinder.placeholder then -- Forever: the plugin is not loaded at all
        assert(not RETAIL and ns.modules.GroupFinder.unavailable, "group finder plugin missing on retail")
        return
    end
    local X = ns.GroupFinderExpression
    local W = { tanks = 1, score = 1, age = 1, myrole = 1, voice = 1, heals = 1 }
    local function ev(text, r)
        local fn, err = X.Compile(text, W)
        assert(fn, text .. ": " .. tostring(err and err[1]))
        return fn(r)
    end
    local r = { tanks = 0, score = 2100, age = 12, myrole = true, voice = false, heals = 1 }
    assert(ev("tanks == 0 and score >= 2000", r) == true, "and/compare")
    assert(ev("tanks > 0 or score < 2000", r) == false, "or")
    assert(ev("not voice", r) == true and ev("!voice && myrole", r) == true, "not / && aliases")
    assert(ev("tanks + heals >= 1", r) == true and ev("score / 100 > 20", r) == true, "arithmetic, booleans count 1/0")
    assert(ev("-age < 0", r) == true and ev("(age = 12) ~= false", r) == true, "unary minus, = and ~=")
    assert(ev("score > 9000", { tanks = 0 }) == true, "an unknown field never hides a group")
    local fn, err = X.Compile("tanks == 0 and bogus > 1", W)
    assert(not fn and err[1] == "word" and err[2] == "bogus", "unknown word")
    fn, err = X.Compile("(tanks == 0", W)
    assert(not fn and err[1] == "paren", "open paren")
    fn, err = X.Compile("tanks ==", W)
    assert(not fn and err[1] == "end", "early end")
    fn, err = X.Compile("tanks == 0 0", W)
    assert(not fn and err[1] == "token", "trailing token")
    fn, err = X.Compile("tanks # 1", W)
    assert(not fn and err, "bad character")
    assert(X.Compile("   ", W) == nil, "blank is no filter")
    local G = ns.modules.GroupFinder
    for _, e in ipairs({ { "word", "x" }, { "end" }, { "paren" }, { "token", ")" } }) do
        assert(type(G:ErrorText(e)) == "string", "error text " .. e[1])
    end
    for word in pairs(G.WORDS) do
        assert(X.Compile(word .. " == 1 or true", G.WORDS), "word " .. word .. " does not compile")
    end
end)

local function lfgStub(secret)
    local SECRET = {}
    local results = {
        [11] = { info = { activityIDs = { 501 }, numMembers = 3, age = 240, requiredItemLevel = 690, numBNetFriends = 0,
                 numCharFriends = 0, numGuildMates = 1, voiceChat = "Discord", leaderOverallDungeonScore = 2850,
                 leaderDungeonScoreInfo = { { mapScore = 300, bestRunLevel = 14, finishedSuccess = true } },
                 leaderPvpRatingInfo = {}, isDelisted = false, name = "push" },
                 counts = { TANK = 1, HEALER = 0, DAMAGER = 2, TANK_REMAINING = 0, HEALER_REMAINING = 1, DAMAGER_REMAINING = 1 },
                 players = { { classFilename = "WARRIOR", assignedRole = "TANK", isLeader = true }, { classFilename = "MAGE" },
                             { classFilename = "ROGUE" } } },
        [12] = { info = { activityIDs = { 501 }, numMembers = 4, age = 3000, requiredItemLevel = 0, numBNetFriends = 0,
                 numCharFriends = 0, numGuildMates = 0, voiceChat = "", leaderOverallDungeonScore = 1500,
                 leaderDungeonScoreInfo = { { mapScore = 100, bestRunLevel = 6, finishedSuccess = false } } },
                 counts = { TANK = 1, HEALER = 1, DAMAGER = 2, TANK_REMAINING = 0, HEALER_REMAINING = 0, DAMAGER_REMAINING = 1 },
                 players = { { classFilename = "PALADIN" }, { classFilename = "PRIEST" }, { classFilename = "DRUID" },
                             { classFilename = "HUNTER", isLeaver = true } }, status = "declined" },
        [13] = { info = { activityIDs = { 601 }, numMembers = 12, age = 600, requiredItemLevel = 0, numBNetFriends = 1,
                 numCharFriends = 0, numGuildMates = 0, voiceChat = secret and SECRET or "x",
                 leaderOverallDungeonScore = secret and SECRET or 0 },
                 counts = { TANK = 2, HEALER = 2, DAMAGER = 8, TANK_REMAINING = 0, HEALER_REMAINING = 2, DAMAGER_REMAINING = 12 },
                 players = {}, bosses = { "Boss A", "Boss B" } },
    }
    local activities = {
        [501] = { fullName = "Magisters' Terrace (Mythic Keystone)", shortName = "MT", mapID = 2811, difficultyID = 8,
                  isMythicPlusActivity = true, maxNumPlayers = 5 },
        [601] = { fullName = "The Voidspire (Heroic)", shortName = "", mapID = 2900, difficultyID = 15, isHeroicActivity = true,
                  maxNumPlayers = 30 },
    }
    local saved, applied = {}, {}
    local api = {
        HasSearchResultInfo = function(id) return results[id] ~= nil end,
        GetSearchResultInfo = function(id) return results[id] and results[id].info end,
        GetSearchResults = function() return 3, { 11, 12, 13 } end,
        GetActivityInfoTable = function(id) return activities[id] end,
        GetSearchResultMemberCounts = function(id) return results[id].counts end,
        GetSearchResultPlayerInfo = function(id, i) return results[id].players[i] end,
        GetSearchResultEncounterInfo = function(id) return results[id].bosses end,
        GetApplicationInfo = function(id) return id, results[id].status or "none", false end,
        GetAdvancedFilter = function() return { activities = { 501 }, generalPlaystyle1 = true, difficultyMythicPlus = false } end,
        SaveAdvancedFilter = function(t) saved[#saved + 1] = t end,
        ApplyToGroup = function(...) applied[#applied + 1] = { ... } end,
        GetApplicantMemberInfo = function() return "Name-Realm", "SHAMAN", "Shaman", 90, 702, 0, false, true, true, "HEALER",
            nil, 3100, 0, "Horde", 1, 264, false end,
        GetApplicantDungeonScoreForListing = function() return { bestRunLevel = 16, finishedSuccess = true } end,
        GetActiveEntryInfo = function() return { activityIDs = { 501 } } end,
    }
    return api, saved, applied, SECRET
end

try("group finder records, filters and sort (S15)", function()
    local G = ns.modules.GroupFinder
    assert(G, "GroupFinder module missing")
    if not RETAIL then return end
    assert(G:IsEnabled(), "GroupFinder is not enabled on retail")
    local keep = { env.C_LFGList, rawget(env, "GetSpecializationRole") }
    local api, saved, applied = lfgStub(false)
    rawset(env, "C_LFGList", api)
    rawset(env, "GetSpecializationRole", function() return "DAMAGER" end)
    G:Forget()
    local a = G:Record(11)
    assert(a.members == 3 and a.age == 4 and a.ilvl == 690 and a.guild == 1 and a.friends == 0 and a.voice == true, "record basics")
    assert(a.score == 2850 and a.bestkey == 14 and a.timed and a.mythicplus and a.dungeon and not a.raid, "record leader/activity")
    assert(a.tankfree == 0 and a.healfree == 1 and a.dpsfree == 1 and a.slots == 2 and a.myrole == true, "record roles")
    assert(a.lust and not a.brez and #a.classes == 3 and a.classes[1].leader, "record classes, lust/brez")
    local b, c = G:Record(12), G:Record(13)
    assert(b.declined and b.leavers == 1 and b.brez and b.voice == false and not b.timed, "record 12")
    assert(c.raid and c.heroic and c.bosses == 2 and c.friends == 1 and c.max == 30, "record 13 (raid)")
    -- secret fields: unknown, never a reason to hide
    local sapi, _, _, SECRET = lfgStub(true)
    rawset(env, "C_LFGList", sapi)
    local isSecret = ns.Secret.IsSecret
    ns.Secret.IsSecret = function(v) return v == SECRET end
    G:Forget()
    local s = G:Record(13)
    assert(s.voice == nil and s.score == 0, "secret fields must read as unknown")
    G.db.voice = "without"
    G:BuildFilter()
    assert(G:Match(s), "an unknown voice field hid a group")
    G.db.voice = "any"
    ns.Secret.IsSecret = isSecret
    rawset(env, "C_LFGList", api)
    G:Forget()
    -- filters with reasons
    G.db.hideDeclined = true
    local ok, why = G:Match(G:Record(12))
    assert(not ok and why == "LFG_WHY_DECLINED", "declined groups are dimmed")
    G.db.hideDeclined = false
    G.db.freeHealer = true
    assert(G:Match(G:Record(11)) and not G:Match(G:Record(12)), "free healer place")
    G.db.freeHealer = false
    G.db.minScore = 2000
    ok, why = G:Match(G:Record(12))
    assert(not ok and why == "LFG_WHY_SCORE", "leader score")
    G.db.minScore = 0
    G.db.keyMin, G.db.keyMax = 10, 15
    assert(G:Match(G:Record(11)) and not G:Match(G:Record(12)) and G:Match(G:Record(13)), "key range (raids pass)")
    G.db.keyMin, G.db.keyMax = 0, 0
    G.db.maxAge = 30
    assert(G:Match(G:Record(11)) and not G:Match(G:Record(12)), "age")
    G.db.maxAge = 0
    G.db.bosses = "fresh"
    assert(not G:Match(G:Record(13)) and G:Match(G:Record(11)), "fresh raid")
    G.db.bosses = "progress"
    assert(G:Match(G:Record(13)), "raid in progress")
    G.db.bosses = "any"
    G.db.hasLust, G.db.noLeavers = true, true
    assert(G:Match(G:Record(11)) and not G:Match(G:Record(12)), "lust / leavers")
    G.db.hasLust, G.db.noLeavers = false, false
    G.db.friends = true
    assert(G:Match(G:Record(11)) and G:Match(G:Record(13)) and not G:Match(G:Record(12)), "friends or guild")
    G.db.friends = false
    G.db.expression = "dpsfree > 0 and score >= 2000"
    G:BuildFilter()
    ok, why = G:Match(G:Record(12))
    assert(G:Match(G:Record(11)) and not ok and why == "LFG_WHY_EXPRESSION", "expression filter")
    G.db.expression = "score >>"
    G:BuildFilter()
    assert(G.filterError and G:ErrorText(), "a broken expression reports an error")
    G.db.expression = ""
    G:BuildFilter()
    -- evaluate + sort
    G.db.hideDeclined = true
    local n, total = G:Evaluate()
    assert(n == 2 and total == 3 and G.why[12] == "LFG_WHY_DECLINED", "evaluate")
    G.db.sort, G.db.sortDesc = "score", true
    G:Evaluate()
    assert(G.matches[1].id == 11, "sort by score")
    G.db.sort, G.db.sortDesc = "age", true
    G:Evaluate()
    assert(G.matches[1].id == 11 and G.matches[2].id == 13, "newest first")
    G.db.sort = "fit"
    -- presets reset Vortex filters and set their own
    G.db.minIlvl = 650
    G:ApplyPreset("push")
    assert(G.db.minScore == 2500 and G.db.hasLust and G.db.maxAge == 30 and G.db.minIlvl == 0, "push preset")
    G:ApplyPreset("relaxed")
    assert(G.db.minScore == 0 and G.db.keyMax == 10 and G.db.noLeavers, "relaxed preset resets push")
    for _, p in ipairs(G.PRESETS) do G:ApplyPreset(p.value) end
    G:ApplyPreset("relaxed"); G:ResetFilters()
    assert(G.db.keyMax == 0 and G.db.preset == "none", "reset filters")
    G:BuildFilter()
    -- the game's advanced filter: written only on change, keeps the dungeon picks, needs* by role
    assert(#saved == 0, "Vortex wrote the game's filter without a change")
    ns.DB:Set(G, "diffMythicPlus", true)
    ns.DB:Set(G, "needsMyRole", true)
    local f = saved[#saved]
    assert(f and f.difficultyMythicPlus == true and f.activities[1] == 501 and f.generalPlaystyle1 == true, "advanced filter")
    assert(f.needsDamage == true and f.needsTank == false and f.needsHealer == false, "needs my role (damage)")
    ns.DB:Set(G, "diffMythicPlus", false); ns.DB:Set(G, "needsMyRole", false)
    -- entries: dimmed, outlined, score/key text, class strip; never removed, reordered or signed up
    local function entry(id)
        local e = env.CreateFrame("Button")
        e.resultID = id
        return e
    end
    G:Evaluate()
    local e11, e12 = entry(11), entry(12)
    G:DecorateEntry(e11)
    G:DecorateEntry(e12)
    G.db.nonMatch = "mark"
    G:DecorateEntry(e12)
    G.db.nonMatch = "dim"
    G.db.entryScore, G.db.classBars, G.db.skinEntries, G.db.highlight = false, false, false, false
    G:DecorateEntry(e11)
    G.db.entryScore, G.db.classBars, G.db.skinEntries, G.db.highlight = true, true, true, true
    G:RefreshEntries()
    local lines = {}
    local tt = { AddLine = function(_, t) lines[#lines + 1] = t end, AddDoubleLine = function(_, l) lines[#lines + 1] = l end,
        Show = function() end }
    G:AddTooltipLines(tt, 12)
    assert(#lines >= 3, "tooltip lines: " .. #lines)
    G:AddMembers(tt, 11)
    -- applicants (leader view)
    local member = env.CreateFrame("Button")
    G.db.applicantMinScore = 3000
    G:DecorateApplicant(member, 1, 1)
    G.db.applicantMinScore = 0
    G:DecorateApplicant(member, 1, 1)
    -- panel: opens beside the group finder, best matches, live expression count, reset
    G:ShowPanel(true)
    local P = G:Panel()
    assert(P and P:IsShown(), "panel did not open")
    G:RefreshPanel()
    G:PreviewExpression("score >= 2000")
    G:PreviewExpression("score >=")
    G:PreviewExpression("")
    G:StylePanel()
    G:ShowPanel(false)
    assert(not P:IsShown(), "panel did not close")
    G:FlashEntry(11)
    -- helpers: secure click delegates only
    G:PlaceQuick(e11)
    G:TrackSelection(e11)
    G.db.enterSignUp, G.db.roleCheckKey = true, "SPACE"
    fire("LFG_ROLE_CHECK_SHOW")
    G:RefreshHelpers()
    fire("LFG_ROLE_CHECK_HIDE")
    G.db.enterSignUp, G.db.roleCheckKey = false, "off"
    G:RefreshHelpers()
    assert(#applied == 0, "Vortex called C_LFGList.ApplyToGroup")
    -- every setting round-trips
    for _, item in ipairs(ns.options.GroupFinder) do
        if item.key and not item.key:find("%.") and G.db[item.key] ~= nil then ns.DB:Set(G, item.key, G.db[item.key]) end
    end
    assert(#saved == 0 or saved[#saved].activities, "advanced filter lost its dungeons")
    -- preview with filters on and off
    for _, k in ipairs({ "none", "push", "fresh" }) do
        G:ApplyPreset(k)
        G:BuildFilter()
        ns.Previews:Create("groupfinder", env.CreateFrame("Frame"), G, {}):Redraw()
    end
    G:ResetFilters()
    G:BuildFilter()
    G:Forget()
    rawset(env, "C_LFGList", keep[1]); rawset(env, "GetSpecializationRole", keep[2])
end)

try("group finder depth and gating (S15)", function()
    local G = ns.modules.GroupFinder
    local inContent = false
    for _, g in ipairs(ns.Config.GROUPS) do
        if g.key == "windows" then for _, e in ipairs(g.entries) do if e == "GroupFinder" then inContent = true end end end
    end
    assert(inContent, "Group Finder is not among the windows with its target")
    if RETAIL then
        local n = ns.Config.CountSettings(ns.options.GroupFinder)
        assert(n >= 14, ("GroupFinder has %d of 14 settings"):format(n))
        print(("  GroupFinder settings: %d"):format(n))
        assert(not G.unavailable and not G.hidden, "Group Finder is gated on retail")
        return
    end
    -- Forever: Blizzard_GroupFinder (LFGListFrame) is not part of the client, so the page and module are gone
    assert(G.unavailable and G.hidden and not G:IsEnabled() and not G:ShouldEnable(), "Group Finder is not gated on Forever")
    ns:SetModuleEnabled("GroupFinder", true)
    assert(not G:IsEnabled(), "Group Finder could be switched on on Forever")
    for _, g in ipairs(ns.Config:Groups()) do
        for _, e in ipairs(g.entries) do assert(e ~= "GroupFinder", "Group Finder is in the sidebar on Forever") end
    end
    assert(ns.Config:Show("GroupFinder") == ns.Config.pages.home, "opening Group Finder on Forever did not fall back to Home")
end)

-- S16: remaining modules: pure helpers, live previews, depth targets, Forever gating and the settings consistency rules
try("remaining modules helpers (S16)", function()
    local G = ns.modules.General
    local ids = G.ParseMute("123, 456 abc 789 123")
    assert(#ids == 3 and ids[1] == 123 and ids[3] == 789, "mute list parse")
    assert(#G.ParseMute("") == 0, "empty mute list")
    -- class colour override follows the theme and falls back to the game colour
    local cc = ns.Theme.settings.classColors
    local keep = cc.MAGE
    cc.MAGE = { r = 0.1, g = 0.2, b = 0.3 }
    local r, g, b = ns.Util.ClassColor("MAGE")
    assert(math.abs(r - 0.1) < 1e-6 and math.abs(g - 0.2) < 1e-6 and math.abs(b - 0.3) < 1e-6, "class colour override")
    assert(ns.Util.WrapClass("MAGE", "x"):find("x", 1, true), "WrapClass lost the text")
    cc.MAGE = keep
    local Mv = ns.modules.Movers
    assert(Mv.NormalizeKey("ctrl-shift-m") == "CTRL-SHIFT-M" and Mv.NormalizeKey("") == nil
        and Mv.NormalizeKey("ctrl+m") == nil, "unlock key normalising")
    local x, y = Mv.SnapToEdges(103, 0, 20, 20, { { 0, 0, 180, 40 } })
    assert(x == 100 and y == 0, ("snap to edges gave %s,%s"):format(tostring(x), tostring(y)))
    local A = ns.modules.Automation
    assert(A.WantsAutoLoot(true, false) and A.WantsAutoLoot(false, true), "auto loot")
    assert(not A.WantsAutoLoot(true, true) and not A.WantsAutoLoot(false, false), "auto loot modifier")
    assert(A.SingleGossip({ { gossipOptionID = 7 } }, {}, {}) == 7, "single gossip option")
    assert(A.SingleGossip({ { gossipOptionID = 7 } }, { {} }, {}) == nil, "gossip with a quest must wait")
    assert(A.SingleGossip({ { gossipOptionID = 7 }, { gossipOptionID = 8 } }, {}, {}) == nil, "two gossip options")
    local text = ns.modules.AFK.StatsText(642, 2840, 3, 9)
    assert(text:find("642") and text:find("2840") and text:find("3/9"), "AFK stats line")
    assert(ns.modules.AFK.StatsText(nil, 0, 0, 0) == "", "AFK stats must drop empty parts")
    local IL = ns.modules.ItemLevel
    assert(type(IL.DetailsText(IL.db, "|cffa335ee|Hitem:1::::::::80:::::|h[x]|h|r", 1, "player")) == "string", "details")
end)

try("remaining modules styling and previews (S16)", function()
    local DM = ns.modules.DamageMeter
    local bar = env.CreateFrame("StatusBar")
    DM:StyleBar(bar, bar:CreateFontString(), bar:CreateFontString())
    DM:StyleWindow(env.CreateFrame("Frame"))
    -- combat text scroll: a secret amount only reaches SetFormattedText, merges count up
    local CT = ns.modules.CombatText
    local sc = CT.db.scroll
    local keep = { sc.enabled, sc.merge }
    sc.enabled, sc.merge = true, true
    local secretAmount = setmetatable({}, { __tostring = function() error("secret amount was turned into text") end })
    for area in pairs(sc.areas) do sc.areas[area].show = true end
    CT.AddLine("incoming", { 1, 0, 0 }, "-", secretAmount, false, "k1")
    CT.AddLine("incoming", { 1, 0, 0 }, "-", secretAmount, true, "k1")
    CT.AddLine("notify", "accent.primary", "Dodge", nil, false)
    CT:TestScroll()
    sc.enabled, sc.merge = keep[1], keep[2]
    -- Quality: markers, banners and the combat banner
    local Q = ns.modules.Quality
    Q.db.hideZoneText, Q.db.hideBossBanner = true, true
    Q:ApplyBanners()
    Q.ShowCombatBanner(true); Q.ShowCombatBanner(false)
    Q.db.hideZoneText, Q.db.hideBossBanner = false, false
    Q:ApplyBanners()
    -- Sim: bank and vault items join the picker with their source
    local S = ns.modules.Sim
    if RETAIL and S:IsEnabled() then
        local items = S.FromLinks({ { link = "|cffa335ee|Hitem:2::::::::80:::::|h[y]|h|r", level = 600 } }, "bank")
        assert(#items <= 1 and (not items[1] or items[1].source == "bank"), "bank item lost its source")
        assert(type(S:ExtraItems()) == "table", "extra items")
    end
    local kinds = { "combattext", "cooldowntext" }
    if RETAIL then kinds[#kinds + 1] = "mplustimer" end
    local mods = { combattext = "CombatText", cooldowntext = "CooldownText", mplustimer = "MythicPlus" }
    for _, kind in ipairs(kinds) do
        local stage = ns.Previews:Create(kind, env.CreateFrame("Frame"), ns.modules[mods[kind]], {})
        assert(stage, "no preview " .. kind)
        stage:Redraw()
    end
end)

try("settings consistency (S16)", function()
    -- no page loses settings by accident (retail: Forever lacks the encounter timeline and other APIs)
    for key, target in pairs({ ActionBars = 112, CooldownText = 12, Tracker = 59, UnitFrames = 359, GroupFrames = 67, NamePlates = 100,
        CastBars = 105, Auras = 41, CombatText = 26, DamageMeter = 24, SpellHistory = 12, Chat = 51, Minimap = 41, Tooltip = 45,
        Bags = 42, ItemLevel = 19, DataTexts = 47, Skins = 28, General = 21, profiles = 8, Movers = 11, Quality = 11, Automation = 13,
        AFK = 4, Bugs = 12, MythicPlus = 31, Encounters = 63, PvP = 18, Sim = 8, Quests = 27, GroupFinder = 13, diagnostics = 3 }) do
        if RETAIL and ns.Config:EntryExists(key) then
            local n = ns.Config:SettingsOf(key)
            assert(n >= target, ("%s has %d of %d settings"):format(key, n, target))
        end
    end
    -- one owner per CVar: two pages may link to each other, never both write the same CVar
    local owner, pages = {}, {}
    for _, m in ipairs(ns.moduleList) do pages[m.key] = true end
    for key in pairs(ns.Config.builders) do pages[key] = true end
    for key in pairs(pages) do
        local f = io.open(ROOT .. "/Vortex_UI_Options/Options/" .. key .. ".lua")
        if f then
            local src = f:read("*a")
            f:close()
            for name in src:gmatch('[Cc][Vv]ar%w*%("([%w_]+)"') do
                assert(not owner[name] or owner[name] == key,
                    ("CVar %s is set on both %s and %s"):format(name, tostring(owner[name]), key))
                owner[name] = key
            end
        end
    end
    assert(owner.SpellQueueWindow == "Quality" and owner.nameplateMaxDistance == "NamePlates", "CVar scan found nothing")
    -- every module appears once in the sidebar, and every visible module is in a group
    local seen = {}
    for _, g in ipairs(ns.Config:Groups()) do
        for _, e in ipairs(g.entries) do
            assert(not seen[e], e .. " is listed twice in the settings sidebar")
            seen[e] = true
        end
    end
    for _, m in ipairs(ns.moduleList) do
        if not m.hidden then assert(seen[m.key], m.key .. " is missing from the settings sidebar") end
    end
    if not RETAIL then
        for _, key in ipairs({ "MythicPlus", "GroupFinder" }) do
            assert(not seen[key], key .. " is in the sidebar on Forever")
        end
    end
end)

-- S17: NPC locations (data slices, index, search, /way parsing, tooltips, townsfolk / rare pins, map search) and the
-- opt-in local collector (UnitCreatureID only, open world, out of combat, nothing secret, no names)
try("NPC locations (S17)", function()
    local Q = ns.modules.Quests
    local D = Q:Data()
    assert(D and type(D.npcs) == "table" and type(D.collected) == "table", "NPC tables missing")
    local savedMap = env.C_Map
    local here = RETAIL and 2393 or 1429
    rawset(env, "C_Map", setmetatable({
        GetBestMapForUnit = function() return here end,
        GetPlayerMapPosition = function() return { GetXY = function() return 0.5, 0.5 end } end,
        GetMapInfo = function(id) return { mapID = id, name = "Zone" .. id } end,
        CanSetUserWaypointOnMap = function() return true end, SetUserWaypoint = function() end,
        ClearUserWaypoint = function() end, HasUserWaypoint = function() return false end,
        GetWorldPosFromMapPos = function() return nil end,
    }, { __index = savedMap }))
    Q.npcIndex = nil
    local index = Q:NPCIndex()
    local n = 0
    for _ in pairs(index) do n = n + 1 end
    assert(n > (RETAIL and 1000 or 1000), "NPC index size " .. n)
    local s = Q.DecodeNPC("235787,454,703,1", 2393, "midnight")
    assert(s.id == 235787 and math.abs(s.x - 0.454) < 1e-9 and s.kind == "giver", "decode NPC")
    assert(Q.DecodeNPC("5,1,2,3,9", 1, "collected").kind == "trainer", "collected record with sightings")
    -- spot checks against the source data
    if RETAIL then
        local spot = Q:NPCSpot(235787)
        assert(spot and spot.map == 2393, "Lor'themar in Silvermoon")
        local hits = Q:FindNPCs("lor'themar")
        assert(#hits >= 1 and hits[1].name:find("Lor'themar", 1, true), "search by name")
        local vendors = Q:NPCsOnMap(2393, { vendor = true })
        assert(#vendors > 3, "Silvermoon vendors " .. #vendors)
    else
        local spot = Q:NPCSpot(823)
        assert(spot and spot.map == 1429, "Deputy Willem in Elwynn")
        local vendors = Q:NPCsOnMap(1429, { vendor = true })
        assert(#vendors > 3, "Elwynn vendors " .. #vendors)
        assert(#Q:FindNPCs("Corina") >= 1, "search by name")
    end
    assert(#Q:FindNPCs("823") <= 1 and #Q:FindNPCs("") == 0 and #Q:FindNPCs("zzzzqqqq") == 0, "search edge cases")
    -- /way parsing
    local m, x, y, t = Q.ParseWay("45.3 70.2 Camp", 37)
    assert(m == 37 and math.abs(x - 0.453) < 1e-9 and math.abs(y - 0.702) < 1e-9 and t == "Camp", "way x y title")
    m, x, y, t = Q.ParseWay("#1429 45,3 70,2", 37)
    assert(m == 1429 and math.abs(x - 0.453) < 1e-9 and t == nil, "way #map with decimal commas")
    m, x = Q.ParseWay("45.3, 70.2", 37)
    assert(m == 37 and x, "way comma separated")
    assert(Q.ParseWay("120 30", 37) == nil and Q.ParseWay("hello", 37) == nil and Q.ParseWay("10 20", nil) == nil, "bad way")
    assert(Q:Way("45.3 70.2 Camp") == true, "way sets the arrow")
    local dm, dx, _, dt = Q:Destination()
    assert(dm == here and math.abs(dx - 0.453) < 1e-9 and dt == "Camp", "arrow target from /way")
    assert(Q:Way(RETAIL and "lor'themar" or "823") == true, "/way <npc>")
    assert(Q:Way("nonsense words") == false, "/way usage")
    Q:OnSlash("npc " .. (RETAIL and "lor'themar" or "823"))
    Q:OnSlash("way 10 20")
    Q:OnSlash("collected")
    Q:OnSlash("clear")
    assert(Q:Destination() == nil or select(4, Q:Destination()) ~= "Camp", "clear")
    -- a map pin whose position is a plain { x, y } table (no :GetXY) must not error (live report 55ac78d7)
    do
        local cm = env.C_Map
        local oldHas, oldGet = rawget(cm, "HasUserWaypoint"), rawget(cm, "GetUserWaypoint")
        rawset(cm, "HasUserWaypoint", function() return true end)
        rawset(cm, "GetUserWaypoint", function() return { uiMapID = 2024, position = { x = 0.14, y = 0.31 } } end)
        Q:ClearTarget()
        local pm, px, py = Q:Destination()
        assert(pm == 2024 and math.abs(px - 0.14) < 1e-9 and math.abs(py - 0.31) < 1e-9, "map pin with plain position")
        rawset(cm, "GetUserWaypoint", function() return { uiMapID = 2024 } end)
        Q:Destination()
        rawset(cm, "HasUserWaypoint", oldHas)
        rawset(cm, "GetUserWaypoint", oldGet)
    end
    assert(slashes.way or slashes.pway, "/way registered")
    -- quest tooltip location line, on and off
    local added = {}
    local tt = { AddLine = function(_, text) added[#added + 1] = text end }
    local q = Q:Record(RETAIL and 86737 or 783)
    Q.db.npcLocation = true
    Q:AddQuestLines(tt, q, true)
    local found = false
    for _, line in ipairs(added) do if line:find("Zone", 1, true) then found = true end end
    assert(found, "giver location line")
    added = {}
    Q.db.npcLocation = false
    Q:AddQuestLines(tt, q, true)
    for _, line in ipairs(added) do assert(not line:find("Zone", 1, true), "location line off") end
    Q.db.npcLocation = true
    -- townsfolk / rare pins join the quest pins
    Q.db.townsfolk, Q.db.rares = false, false
    assert(#Q:NPCPinsFor(here) == 0, "NPC pins off")
    Q.db.townsfolk = true
    local pins = Q:NPCPinsFor(here)
    assert(#pins > 3 and pins[1].npc and pins[1].kind ~= "rare", "townsfolk pins")
    Q.db.rares = true
    assert(#Q:NPCPinsFor(here) >= #pins, "rare pins add")
    local all = Q:PinsFor(here)
    local npcPins = 0
    for _, p in ipairs(all) do if p.npc then npcPins = npcPins + 1 end end
    assert(npcPins > 0, "NPC pins in PinsFor")
    Q:DrawWorldMap()
    Q.db.townsfolk, Q.db.rares = false, false
    -- world map search box
    Q:EnableMapSearch()
    if Q.searchBox then
        local hits = Q:SearchMap(RETAIL and "lor'" or "Corina")
        assert(#hits >= 1, "map search results")
        assert(#Q:SearchMap("x") == 0, "map search needs two letters")
    end
    -- preview with every NPC option on and off
    for _, on in ipairs({ true, false }) do
        Q.db.townsfolk, Q.db.rares, Q.db.mapSearch, Q.db.npcLocation = on, on, on, on
        ns.Previews:Create("quests", env.CreateFrame("Frame"), Q, {}):Redraw()
    end
    Q.db.townsfolk, Q.db.rares, Q.db.mapSearch, Q.db.npcLocation = false, false, true, true
    Q:ClearTarget()
    rawset(env, "C_Map", savedMap)
end)
try("local NPC collector (S17)", function()
    local Q = ns.modules.Quests
    local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
    local saved = {}
    for _, k in ipairs({ "C_Map", "UnitCreatureID", "UnitExists", "IsInInstance", "InCombatLockdown", "C_VignetteInfo" }) do
        saved[k] = rawget(env, k)
    end
    local oldIs = ns.Secret.IsSecret
    ns.Secret.IsSecret = function(v) return v == SECRET end
    local npcID, mapX = 424242, 0.25
    rawset(env, "C_Map", setmetatable({
        GetBestMapForUnit = function() return 2393 end,
        GetPlayerMapPosition = function() return { GetXY = function() return mapX, 0.75 end } end,
    }, { __index = saved.C_Map }))
    rawset(env, "UnitCreatureID", function(unit) assert(unit == "npc", "only the NPC you talk to"); return npcID end)
    rawset(env, "UnitExists", function() return true end)
    rawset(env, "IsInInstance", function() return false, "none" end)
    rawset(env, "InCombatLockdown", function() return false end)
    Q:ClearRecorded()
    Q.db.contribute = false
    fire("MERCHANT_SHOW")
    assert(Q:RecordedCount() == 0 and Q:CollectBlocked() == "off", "off by default records nothing")
    Q.db.contribute = true
    fire("MERCHANT_SHOW")
    local r = Q:Recorded()[npcID] and Q:Recorded()[npcID][2393]
    assert(r and r.k == 2 and r.x == 0.25 and r.y == 0.75 and r.n == 1, "merchant recorded")
    mapX = 0.35
    fire("GOSSIP_SHOW")
    r = Q:Recorded()[npcID][2393]
    assert(r.n == 2 and math.abs(r.x - 0.3) < 1e-9 and r.k == 2, "sightings average; gossip keeps the merchant kind")
    for k, v in pairs(r) do assert(k == "x" or k == "y" or k == "k" or k == "n", "only position facts: " .. k); local _ = v end
    -- gates: combat, instances, secret IDs and positions
    rawset(env, "InCombatLockdown", function() return true end)
    npcID = 1001
    fire("QUEST_DETAIL")
    assert(not Q:Recorded()[1001] and Q:CollectBlocked() == "combat", "never in combat")
    rawset(env, "InCombatLockdown", function() return false end)
    rawset(env, "IsInInstance", function() return true, "party" end)
    fire("QUEST_DETAIL")
    assert(not Q:Recorded()[1001] and Q:CollectBlocked() == "instance", "never in instances")
    rawset(env, "IsInInstance", function() return false, "none" end)
    npcID = SECRET
    assert(Q:RecordInteraction("QUEST_DETAIL") == false, "secret NPC IDs are skipped")
    npcID, mapX = 1001, SECRET
    assert(Q:RecordInteraction("QUEST_DETAIL") == false, "secret positions are skipped")
    mapX = 0.5
    assert(Q:RecordInteraction("QUEST_DETAIL") == true and Q:Recorded()[1001][2393].k == 1, "quest giver kind")
    -- recordings join the NPC index and the search by ID
    Q.npcIndex = nil
    assert(Q:NPCSpot(1001, 2393).source == "recorded", "recorded spot in the index")
    -- vignettes: ID and the game's position for them, never the GUID
    rawset(env, "C_VignetteInfo", {
        GetVignettes = function() return { "Vignette-0-1", SECRET } end,
        GetVignetteInfo = function() return { vignetteID = 6001, name = "Rare" } end,
        GetVignettePosition = function() return { GetXY = function() return 0.1, 0.2 end } end,
    })
    fire("VIGNETTES_UPDATED")
    local v = Q.global.vignettes[6001]
    assert(v and v.map == 2393 and v.x == 0.1 and v.y == 0.2 and v.name == nil, "vignette recorded without its name")
    for k in pairs(v) do assert(k == "map" or k == "x" or k == "y", "vignette fields only: " .. k) end
    -- the cap
    local cap = Q.COLLECT_CAP
    Q.COLLECT_CAP = Q:RecordedCount()
    assert(Q:RecordSpot(777, 2393, 0.1, 0.1, 0) == false, "cap reached")
    Q.COLLECT_CAP = cap
    assert(Q:RecordedCount() == 2, "two NPC spots")
    Q:ClearRecorded()
    assert(Q:RecordedCount() == 0 and next(Q.global.vignettes) == nil, "clear")
    Q.db.contribute = false
    ns.Secret.IsSecret = oldIs
    for k, val in pairs(saved) do rawset(env, k, val) end
end)
-- S17: open gap rows (fill gradients, data bar look, honor, currencies, unit frame extras, power / dispel colours)
try("gap rows: bars, data texts and colours (S17)", function()
    -- fill gradient overlay follows the mode and hides again
    local sb = env.CreateFrame("StatusBar")
    ns.Skin:FillGradient(sb, "HORIZONTAL")
    ns.Skin:FillGradient(sb, "VERTICAL", 0.3)
    ns.Skin:FillGradient(sb, "none")
    -- tracker bars viewer gradient reaches its preview
    local T = ns.modules.Tracker
    if T and T.db and T.db.viewers then
        for _, v in pairs(T.db.viewers) do if v.gradient ~= nil then v.gradient = "VERTICAL" end end
        ns.Previews:Create("tracker", env.CreateFrame("Frame"), T, {}):Redraw()
        for _, v in pairs(T.db.viewers) do if v.gradient ~= nil then v.gradient = "none" end end
    end
    -- data bar: honor at the cap, texture / reverse / smooth / gradient, currencies
    local DT = ns.modules.DataTexts
    local db = DT.db
    local saved = {}
    for _, k in ipairs({ "UnitHonor", "UnitHonorMax", "UnitHonorLevel", "UnitLevel", "GetMaxLevelForPlayerExpansion",
        "IsXPUserDisabled", "C_CurrencyInfo" }) do saved[k] = rawget(env, k) or false end
    rawset(env, "IsXPUserDisabled", function() return true end)
    rawset(env, "UnitHonor", function() return 300 end)
    rawset(env, "UnitHonorMax", function() return 1200 end)
    rawset(env, "UnitHonorLevel", function() return 42 end)
    db.barHonor = true
    local d = DT:BarData()
    assert(d and d.kind == "honor" and d.cur == 300 and d.max == 1200 and d.name:find("42"), "honor bar data")
    db.barHonor = false
    assert(not DT:BarData() or DT:BarData().kind ~= "honor", "honor bar off")
    local bar = DT:NewDataBar(env.UIParent)
    for _, combo in ipairs({ { "Satin", true, true, "HORIZONTAL" }, { "", false, false, "none" } }) do
        db.barTexture, db.barReverse, db.barSmooth, db.barGradient = combo[1], combo[2], combo[3], combo[4]
        DT:PaintDataBar(bar, { kind = "xp", cur = 10, max = 100, rested = 5 }, false, false)
        DT:PaintDataBar(bar, { kind = "honor", cur = 1, max = 2 }, true, true)
    end
    local list = { { name = "Head", isHeader = true }, { name = "Valorstones" }, { name = "Bronze" } }
    rawset(env, "C_CurrencyInfo", setmetatable({
        GetCurrencyListSize = function() return #list end,
        GetCurrencyListInfo = function(i) return list[i] end,
        GetCurrencyListLink = function(i) return "currency:" .. (3000 + i) end,
        GetCurrencyIDFromLink = function(link) return tonumber(link:match("(%d+)")) end,
        GetCurrencyInfo = function(id) return id == 3002 and { name = "Valorstones", quantity = 1450, maxQuantity = 2000,
            iconFileID = 1 } or nil end,
    }, { __index = saved.C_CurrencyInfo or nil }))
    local choices = DT.CurrencyChoices()
    assert(#choices == 2 and choices[1].name == "Bronze" and choices[2].id == 3002, "currency choices")
    db.currency1, db.currency2, db.currency3 = 3002, 0, 9999
    local picked = DT:PickedCurrencies()
    assert(#picked == 1 and picked[1].quantity == 1450, "picked currencies")
    for _, on in ipairs({ true, false }) do
        db.currency, db.barHonor = on, on
        ns.Previews:Create("datatexts", env.CreateFrame("Frame"), DT, {}):Redraw()
    end
    db.currency1, db.currency2, db.currency3, db.barTexture, db.barGradient = 0, 0, 0, "", "none"
    db.barReverse, db.barSmooth = false, true
    for k, v in pairs(saved) do rawset(env, k, v or nil) end
    -- power and dispel colour overrides (General) with the game's colours behind them
    local th = ns.Theme.settings
    th.powerColors.MANA = { r = 0.1, g = 0.2, b = 0.3 }
    local r, g, b = ns.Util.PowerColor("MANA")
    assert(math.abs(r - 0.1) < 1e-6 and math.abs(g - 0.2) < 1e-6 and math.abs(b - 0.3) < 1e-6, "power colour override")
    r = ns.modules.UnitFrames.PowerColor("MANA", 0)
    assert(math.abs(r - 0.1) < 1e-6, "unit frames use the power colour override")
    th.powerColors.MANA = nil
    assert(ns.Util.PowerColor(nil) == nil and ns.Util.PowerColor(42) == nil, "power colour of nothing")
    th.dispelColors.Magic = { r = 0.9, g = 0.1, b = 0.5 }
    r = ns.Util.DispelColor("Magic")
    assert(math.abs(r - 0.9) < 1e-6, "dispel colour override")
    th.dispelColors.Magic = nil
    ns.Previews:Create("theme", env.CreateFrame("Frame"), ns.modules.General, {}):Redraw()
    for _, p in ipairs(ns.Theme.POWERS) do assert(ns.Theme.tokens["power." .. p], "power token " .. p) end
    for _, k in ipairs(ns.Theme.DISPELS) do assert(ns.Theme.tokens["dispel." .. k], "dispel token " .. k) end
end)

try("gap rows: unit frame extras (S17)", function()
    local M = ns.modules.UnitFrames
    -- portrait size scales the side square (centred), clamped to half the width
    local base = { width = 200, height = 40, portrait = "game", portraitPos = "left", powerBar = { show = "off", height = 8 } }
    local g = M.Geometry(base)
    assert(g.portrait[3] == 40 and g.portrait[2] == 0, "default portrait")
    base.portraitSize = 1.5
    g = M.Geometry(base)
    assert(g.portrait[3] == 60 and g.portrait[2] == -10 and g.health[1] == 61, "larger portrait")
    base.portraitSize = 0.5
    g = M.Geometry(base)
    assert(g.portrait[3] == 20 and g.portrait[2] == 10, "smaller portrait")
    base.portraitSize, base.width = 2, 100
    assert(M.Geometry(base).portrait[3] == 50, "portrait clamped to half the width")
    -- overheal: only for left-to-right bars, capped at 50 %
    local u = { absorb = { overheal = 0.2 }, bar = {} }
    assert(M.OverhealWidth(u, 200) == 40, "overheal width")
    u.absorb.overheal = 0.9
    assert(M.OverhealWidth(u, 200) == 100, "overheal cap")
    u.bar.reverse = true
    assert(M.OverhealWidth(u, 200) == 0, "overheal on reversed bars")
    assert(M.OverhealWidth({ absorb = {}, bar = {} }, 200) == 0, "no overheal by default")
    -- pip shapes: bars fill the slot, squares / circles centre in it
    local x, y, w, h = M.PipRect("bar", 10, 30, 8)
    assert(x == 10 and y == 0 and w == 30 and h == 8, "bar pip")
    x, y, w, h = M.PipRect("round", 10, 30, 8)
    assert(x == 21 and y == 0 and w == 8 and h == 8, "round pip")
    x, y, w, h = M.PipRect("square", 0, 6, 10)
    assert(x == 0 and y == -2 and w == 6 and h == 6, "square pip")
    -- live frames: overheal, spell cost and pip shapes build and update with sample data
    local pu = M.db.units.player
    local keep = { pu.absorb.overheal, pu.powerBar.cost, pu.portraitSize, M.db.classPower.shape }
    for _, combo in ipairs({ { 0.3, true, 1.4, "round" }, { 0, false, 1, "square" }, { 0.1, true, 0.6, "bar" } }) do
        pu.absorb.overheal, pu.powerBar.cost, pu.portraitSize, M.db.classPower.shape = combo[1], combo[2], combo[3], combo[4]
        local p = M:Build(env.UIParent, "player", { sample = M.SampleData("player", 1) })
        M:Layout(p); M:UpdateAll(p)
        ns.Previews:Create("unitframe", env.CreateFrame("Frame"), M, {}):Redraw()
    end
    -- spell cost from the live source: the cast's cost in the current power, nothing for channels / secrets
    local saved = { UnitCastingInfo = rawget(env, "UnitCastingInfo") or false, C_Spell = rawget(env, "C_Spell") or false }
    rawset(env, "UnitCastingInfo", function() return "Flash Heal", "", 1, 0, 1, false, "x", false, 2061 end)
    rawset(env, "C_Spell", setmetatable({ GetSpellPowerCost = function(id)
        return id == 2061 and { { type = 3, cost = 99 }, { type = 0, cost = 1200 } } or nil end }, { __index = saved.C_Spell or nil }))
    local f = { unit = "player" }
    assert(M.Live:SpellCost(f, 0) == 1200 and M.Live:SpellCost(f, 3) == 99, "spell cost per power type")
    assert(M.Live:SpellCost(f, 1) == nil, "no cost in another power")
    assert(M.Live:SpellCost({ unit = "target" }, 0) == nil, "cost only for the player")
    rawset(env, "UnitCastingInfo", function() return nil end)
    assert(M.Live:SpellCost(f, 0) == nil, "no cast, no cost")
    for k, v in pairs(saved) do rawset(env, k, v or nil) end
    pu.absorb.overheal, pu.powerBar.cost, pu.portraitSize, M.db.classPower.shape = keep[1], keep[2], keep[3], keep[4]
    -- the click casting link opens the game's window when it exists
    local opened = false
    local savedT = rawget(env, "ToggleClickBindingFrame")
    rawset(env, "ToggleClickBindingFrame", function() opened = true end)
    for _, row in ipairs(ns.options.UnitFrames) do
        if row.label == "UF_CLICK_CAST" then row.func() end
    end
    rawset(env, "ToggleClickBindingFrame", savedT)
    assert(opened, "click casting button")
end)

try("gap rows: chat timestamp colour and emotes (S17)", function()
    local C = ns.modules.Chat
    assert(C.TimestampFormat("|cff808080%H:%M |r") == "%H:%M " and C.TimestampFormat("%H:%M ") == "%H:%M ", "strip colour")
    assert(C.ColorTimestamp("%H:%M ", { r = 1, g = 0, b = 0 }) == "|cffff0000%H:%M |r", "colour a format")
    assert(C.ColorTimestamp("|cff00ff00%H:%M |r", { r = 1, g = 0, b = 0 }) == "|cffff0000%H:%M |r", "recolour")
    assert(C.ColorTimestamp("none", { r = 1, g = 0, b = 0 }) == "none" and C.ColorTimestamp("%H ", false) == "%H ", "no colour")
    local cv = { showTimestamps = "%H:%M " }
    local savedCV = rawget(env, "C_CVar")
    rawset(env, "C_CVar", setmetatable({ GetCVar = function(k) return cv[k] end, SetCVar = function(k, v) cv[k] = v end },
        { __index = savedCV }))
    C.db.timestampColor = { r = 0, g = 0.5, b = 1 }
    C:ApplyTimestampColor()
    assert(cv.showTimestamps:find("^|cff0080ff") and cv.showTimestamps:find("|r$"), "timestamp coloured " .. cv.showTimestamps)
    ns.Previews:Create("chat", env.CreateFrame("Frame"), C, {}):Redraw()
    C:ApplyTimestampColor(true)
    assert(cv.showTimestamps == "%H:%M ", "colour removed when off")
    C.db.timestampColor = false
    C:ApplyTimestampColor()
    assert(cv.showTimestamps == "%H:%M ", "no colour, no change")
    rawset(env, "C_CVar", savedCV)
    -- emotes from the game's lists, labelled with their slash command
    local saved = {}
    for _, k in ipairs({ "EmoteList", "TextEmoteSpeechList", "MAXEMOTEINDEX", "EMOTE1_TOKEN", "EMOTE1_CMD1", "EMOTE2_TOKEN",
        "C_ChatInfo" }) do saved[k] = rawget(env, k) or false end
    rawset(env, "EmoteList", { "WAVE", "DANCE" }); rawset(env, "TextEmoteSpeechList", { "HELPME", "WAVE" })
    rawset(env, "MAXEMOTEINDEX", 3); rawset(env, "EMOTE1_TOKEN", "WAVE"); rawset(env, "EMOTE1_CMD1", "/wave")
    rawset(env, "EMOTE2_TOKEN", "DANCE")
    local done
    rawset(env, "C_ChatInfo", setmetatable({ PerformEmote = function(t) done = t end }, { __index = saved.C_ChatInfo or nil }))
    local list = C.EmoteChoices()
    assert(#list == 3 and list[1].label == "/wave" and list[2].label == "/dance" and list[3].token == "HELPME", "emote list")
    assert(C.PerformEmote("DANCE") and done == "DANCE", "perform emote")
    assert(not C.PerformEmote(nil), "no emote")
    local pts, w, h = C.EmoteGrid(5)
    assert(#pts == 5 and pts[5][1] == pts[1][1] and pts[5][2] < pts[1][2] and w > 0 and h > 0, "emote grid")
    for _, on in ipairs({ true, false }) do
        C.db.chatBar, C.db.emotes = on, on
        C:RefreshBar()
        ns.Previews:Create("chat", env.CreateFrame("Frame"), C, {}):Redraw()
    end
    C.ShowEmotes(env.UIParent)
    for k, v in pairs(saved) do rawset(env, k, v or nil) end
    C.db.chatBar, C.db.emotes = false, false
    C:RefreshBar()
end)

try("gap rows: NPC titles and tooltip item extras (S17)", function()
    local UF = ns.modules.UnitFrames
    assert(UF.TitleFromLines({ { leftText = "Bob" }, { leftText = "Innkeeper" } }, "Level") == "Innkeeper", "title line")
    assert(UF.TitleFromLines({ { leftText = "Bob" }, { leftText = "Level 80 Humanoid" } }, "Level") == "", "level line")
    assert(UF.TitleFromLines({ { leftText = "Bob" } }, "Level") == "" and UF.TitleFromLines(nil) == "", "no title")
    local oldIs = ns.Secret.IsSecret
    local SECRET = {}
    ns.Secret.IsSecret = function(v) return v == SECRET end
    assert(UF.TitleFromLines({ {}, { leftText = SECRET } }, "Level") == "", "secret title")
    ns.Secret.IsSecret = oldIs
    local c = UF.CompileTags("[guild:title] [npctitle]", 0)
    assert(#c.getters == 2, "title tags compile")
    local f = { sample = { title = "Innkeeper", guild = "Vortex" } }
    assert(UF.Sample:GuildOrTitle(f) == "Innkeeper" and UF.Sample:Title(f) == "Innkeeper", "sample title")
    assert(ns.modules.NamePlates.DEFAULTS.styles.friendly.infoTag == "[guild:title]", "friendly plates show titles")
    ns.Previews:Create("nameplate", env.CreateFrame("Frame"), ns.modules.NamePlates, {}):Redraw()
    -- tooltip item extras
    local T = ns.modules.Tooltip
    local mapID, level, affixes = T.ParseKeystone("|cffa335ee|Hkeystone:180653:503:12:10:148:9:152|h[Keystone]|h|r")
    assert(mapID == 503 and level == 12 and #affixes == 4 and affixes[2] == 148, "keystone link")
    assert(T.ParseKeystone("|Hitem:180653::::|h") == nil and T.ParseKeystone(nil) == nil, "not a keystone")
    assert(T.Clock(1980) == "33:00" and T.Clock(61.7) == "1:01" and T.Clock(nil) == "0:00", "clock")
    local saved = {}
    for _, k in ipairs({ "C_ToyBox", "PlayerHasToy", "C_MountJournal", "C_PetJournal", "C_TransmogCollection", "C_Item",
        "C_ChallengeMode", "C_MythicPlus", "C_CurrencyInfo", "GameTooltip_AddNormalLine", "GameTooltip_AddColoredLine" }) do
        saved[k] = rawget(env, k) or false
    end
    local added = {}
    rawset(env, "GameTooltip_AddNormalLine", function(_, text) added[#added + 1] = text end)
    rawset(env, "GameTooltip_AddColoredLine", function(_, text) added[#added + 1] = text end)
    rawset(env, "C_ToyBox", { GetToyInfo = function(id) return id == 1 and 1 or nil end })
    rawset(env, "PlayerHasToy", function(id) return id == 1 end)
    rawset(env, "C_MountJournal", { GetMountFromItem = function(id) return id == 2 and 77 or nil end,
        GetMountInfoByID = function() return "Horse", 1, 1, false, true, 0, false, false, 0, false, false end })
    rawset(env, "C_PetJournal", { GetPetInfoByItemID = function(id)
        if id == 3 then return "Cat", 1, 1, 1, "", "", false, false, false, false, false, false, 55 end end,
        GetNumCollectedInfo = function() return 1, 3 end })
    rawset(env, "C_TransmogCollection", { GetItemInfo = function(link) return 1, link == "app" and 9 or nil end,
        PlayerHasTransmogByItemInfo = function() return false end })
    assert(T.Collected(1) == true and T.Collected(2) == false and T.Collected(3) == true, "toy / mount / pet")
    assert(T.Collected(4, "app") == false and T.Collected(4, "other") == nil, "appearance")
    rawset(env, "C_Item", setmetatable({ GetItemInfo = function() return "x", "l", 4, 1, 1, "", "", 1, "", 1, 12345 end },
        { __index = saved.C_Item or nil }))
    rawset(env, "C_CurrencyInfo", setmetatable({ GetCoinTextureString = function(v) return v .. "c" end },
        { __index = saved.C_CurrencyInfo or nil }))
    rawset(env, "C_ChallengeMode", setmetatable({ GetMapUIInfo = function() return "Dungeon", 503, 1980 end },
        { __index = saved.C_ChallengeMode or nil }))
    rawset(env, "C_MythicPlus", setmetatable({ GetSeasonBestForMap = function() return { level = 14, durationSec = 1800 } end },
        { __index = saved.C_MythicPlus or nil }))
    T.db.vendorPrice, T.db.collected, T.db.keystone = true, true, true
    T:ItemExtras({}, { id = 1, lines = {} })
    local joined = table.concat(added, "|")
    assert(joined:find("12345c", 1, true) and joined:find(ns.L.TOOLTIP_COLLECTED, 1, true), "vendor + collected lines")
    added = {}
    local sell = env.Enum.TooltipDataLineType and env.Enum.TooltipDataLineType.SellPrice
    T:ItemExtras({}, { id = 5, lines = { { type = sell } } })
    if sell ~= nil then assert(#added == 0, "no vendor line when the game shows one") end
    added = {}
    T:ItemExtras({}, { id = 180653, hyperlink = "|Hkeystone:180653:503:12:10|h", lines = {} })
    if RETAIL then assert(table.concat(added, "|"):find("33:00", 1, true), "keystone timer line") end
    T.db.vendorPrice, T.db.collected, T.db.keystone = false, false, false
    added = {}
    T:ItemExtras({}, { id = 1, hyperlink = "|Hkeystone:180653:503:12|h", lines = {} })
    assert(#added == 0, "item extras off")
    T.db.vendorPrice, T.db.collected, T.db.keystone = true, true, true
    for k, v in pairs(saved) do rawset(env, k, v or nil) end
    for _, on in ipairs({ true, false }) do
        T.db.vendorPrice, T.db.collected, T.db.keystone, T.db.itemCount = on, on, on, on
        ns.Previews:Create("tooltip", env.CreateFrame("Frame"), T, {}):Redraw()
    end
    T.db.vendorPrice, T.db.collected, T.db.keystone, T.db.itemCount = true, true, true, true
end)


try("gap rows: world map scale, bag bar, stats panel and alert skin (S17)", function()
    local MM = ns.modules.Minimap
    local saved = { WorldMapFrame = rawget(env, "WorldMapFrame") or false }
    local scale, maxed = nil, false
    rawset(env, "WorldMapFrame", { SetScale = function(_, s) scale = s end, IsMaximized = function() return maxed end })
    MM.db.worldMapScale = 1.3
    MM.ApplyMapScale()
    if RETAIL then assert(scale == 1.3, "windowed map scaled") else assert(scale == nil, "Forever leaves the map alone") end
    maxed = true
    MM.ApplyMapScale()
    if RETAIL then assert(scale == 1, "full-screen map back to 1") end
    maxed = false
    MM.ApplyMapScale()
    if RETAIL then assert(scale == 1.3, "windowed again: scaled again") end
    MM.db.worldMapScale = 1
    MM.ApplyMapScale()
    if RETAIL then assert(scale == 1, "reset to 1 once after scaling") end
    scale = nil
    MM.ApplyMapScale()
    assert(scale == nil, "untouched when never scaled")
    rawset(env, "WorldMapFrame", saved.WorldMapFrame or nil)
    -- bag bar
    local B = ns.modules.Bags
    local oldN = rawget(env, "NUM_TOTAL_EQUIPPED_BAG_SLOTS") or false
    rawset(env, "NUM_TOTAL_EQUIPPED_BAG_SLOTS", 5)
    local bars = B.BarBags()
    assert(#bars == 5 and bars[1] == 1 and bars[5] == 5, "bags 1-5 without the backpack")
    rawset(env, "NUM_TOTAL_EQUIPPED_BAG_SLOTS", oldN or nil)
    assert(B.FocusAlpha(2, nil) == 1 and B.FocusAlpha(2, 2) == 1 and B.FocusAlpha(3, 2) == 0.25, "focus dims other bags")
    local win = B:GetWindow()
    if win then
        B.db.bagBar = true
        B:UpdateBagBar()
        assert(win.bagBar and win.bagBar:IsShown() and #win.bagBar.buttons >= 4, "bag bar shown")
        B.db.bagBar = false
        B:UpdateBagBar()
        assert(not win.bagBar:IsShown(), "bag bar hidden")
    end
    local view = B.db.view
    for _, v in ipairs({ "combined", "blizzard" }) do
        for _, on in ipairs({ true, false }) do
            B.db.view, B.db.bagBar = v, on
            ns.Previews:Create("bags", env.CreateFrame("Frame"), B, {}):Redraw()
        end
    end
    B.db.view, B.db.bagBar = view, false
    -- character sheet stats panel
    local IL = ns.modules.ItemLevel
    local CF = env.CreateFrame
    -- stub textures do not keep alpha; a small fake records it
    local function tex(shown)
        local t = { a = 1, shown = shown }
        function t.SetAlpha(self, a) self.a = a end
        function t.GetAlpha(self) return self.a end
        function t.IsShown(self) return self.shown end
        function t.GetObjectType() return "Texture" end
        return t
    end
    local function row(shown)
        local r = CF("Frame")
        r.Background = tex(shown)
        r.Label = r:CreateFontString(); r.Value = r:CreateFontString()
        return r
    end
    local rows = { row(true), row(false) }
    local cat = CF("Frame"); cat.Background = tex(true); cat.Title = cat:CreateFontString()
    local oldPane = rawget(env, "CharacterStatsPane") or false
    rawset(env, "CharacterStatsPane", { AttributesCategory = cat, ItemLevelFrame = row(true),
        statsFramePool = { EnumerateActive = function()
            local i = 0
            return function() i = i + 1; return rows[i] end
        end } })
    local isDressed, dressed = ns.modules.Skins.IsDressed, false
    ns.modules.Skins.IsDressed = function() return dressed end
    IL.db.statsPanel = false
    IL.StyleStats()
    assert(rows[1].Background:GetAlpha() == 1, "stats panel untouched when off")
    IL.db.statsPanel = true
    IL.StyleStats()
    assert(rows[1].Background:GetAlpha() == 0 and cat.Background:GetAlpha() == 0, "Blizzard row and category art faded")
    IL.db.statsPanel = false
    IL.StyleStats()
    assert(rows[1].Background:GetAlpha() == 1 and cat.Background:GetAlpha() == 1, "stats panel back when it is switched off")
    dressed = true -- (a character window in Vortex's look has the panel too)
    IL.StyleStats()
    assert(rows[1].Background:GetAlpha() == 0, "stats of a dressed character window in the game's stone")
    dressed = false; IL.StyleStats(); ns.modules.Skins.IsDressed = isDressed
    rawset(env, "CharacterStatsPane", oldPane or nil)
    for _, on in ipairs({ true, false }) do
        IL.db.statsPanel = on
        ns.Previews:Create("itemlevel", CF("Frame"), IL, {}):Redraw()
    end
    IL.db.statsPanel = false
    -- alert and toast skin
    local SK = ns.modules.Skins
    local toast = CF("Frame")
    toast.Background = tex(true)
    SK.db.alerts = false
    SK.SkinAlert(toast)
    assert(toast.Background:GetAlpha() == 1, "alerts off leaves toasts alone")
    SK.db.alerts = true
    SK.SkinAlert(toast)
    SK.SkinAlert(toast)
    assert(toast.Background:GetAlpha() == 0, "toast art faded")
    SK.db.alerts = false
    for _, on in ipairs({ true, false }) do
        SK.db.alerts = on
        ns.Previews:Create("skins", CF("Frame"), SK, {}):Redraw()
    end
    SK.db.alerts = false
end)
try("arena II helpers (S18)", function()
    local M = ns.modules.UnitFrames
    -- every layout preset writes a consistent shape; an unknown one changes nothing
    for _, name in ipairs(M.ARENA_LAYOUT_ORDER) do
        local u = { powerBar = {}, dr = { size = 24 } }
        assert(M.ApplyArenaLayout(u, name), "preset " .. name)
        local p = M.ARENA_LAYOUTS[name]
        assert(u.width == p.width and u.height == p.height and u.layout == name and u.mirrored == p.mirrored, name)
        assert((u.powerBar.show == "off") == (p.ph == 0), name .. " power")
        assert(u.portraitPos == (p.mirrored and "right" or "left") and u.dr.size >= 16 and u.dr.size <= 36, name .. " sides")
    end
    assert(#M.ARENA_LAYOUT_ORDER == 9 and not M.ApplyArenaLayout({ powerBar = {} }, "nope"), "unknown preset")
    -- the preset row writes through OnSettingChanged
    local a = M.db.units.arena
    local keep = { a.layout, a.width, a.height, a.spacing, a.powerBar.show, a.powerBar.height, a.portrait, a.portraitPos,
                   a.mirrored, a.iconZoom, a.dr.zoom, a.dr.size }
    ns.DB:Set(M, "units.arena.layout", "wide")
    assert(a.width == 260 and a.height == 36, "the layout row did not apply its preset")
    a.layout, a.width, a.height, a.spacing, a.powerBar.show, a.powerBar.height, a.portrait, a.portraitPos, a.mirrored,
        a.iconZoom, a.dr.zoom, a.dr.size = unpack(keep, 1, 12)
    -- sides: icons right of a mirrored frame's DR
    assert(select(1, M.ArenaSides({ mirrored = false })) == "RIGHT" and select(1, M.ArenaSides({ mirrored = true })) == "LEFT", "sides")
    assert(M.AuraReach({ auras = { buffs = "off", debuffs = "left", max = 4, perRow = 8, size = 20, spacing = 2, gap = 4 } }, "LEFT") == 90,
        "aura reach")
    -- clicks
    local kind, k, v = M.ClickAttributes("spell", "Polymorph", "arena1")
    assert(kind == "spell" and k == "spell" and v == "Polymorph", "spell click")
    kind, k, v = M.ClickAttributes("macro", "/cast [@unit] Kick", "arena2")
    assert(kind == "macro" and k == "macrotext" and v == "/cast [@arena2] Kick", "macro click: " .. tostring(v))
    assert(M.ClickAttributes("spell", "", "arena1") == nil and M.ClickAttributes("none") == nil, "empty clicks")
    assert(M.ClickAttributes("target") == "target" and M.ClickAttributes("togglemenu") == "togglemenu", "plain clicks")
    assert(M.QuickFocusMacro("arena1", 8) == "/focus [@arena1]\n/tm [@arena1] 8" and M.QuickFocusMacro("focus", 0) == nil,
        "quick focus macro")
    -- nicknames, hanging parts, health share
    local map = M.ParseNicknames(" Thrall = Go'el ; Jaina=Proud\nbad, =x, y= ")
    assert(map.Thrall == "Go'el" and map.Jaina == "Proud" and map.bad == nil and map.y == nil, "nicknames")
    assert(M.ParseNicknames(nil) and next(M.ParseNicknames(nil)) == nil, "no nicknames")
    local u = { powerBar = { show = "always", position = "below", height = 6, gap = 1 }, strip = { show = true, height = 14, gap = 1 },
                bar = { share = 0.7 } }
    assert(M.Hanging(u) == 8 + 15, "hanging")
    assert(M.SharedPowerHeight(u, 40, 6) == 11 and M.SharedPowerHeight({ bar = { share = 1 }, powerBar = {} }, 40, 6) == 6, "share")
    -- totems, resource rows and samples
    local s = M.TotemSlots(4, 28, 4, "LEFT")
    assert(#s == 4 and s[2][1] == -32 and s[4][1] == -96, "totem slots left")
    s = M.TotemSlots(2, 20, 2, "UP")
    assert(s[2][2] == 22 and s[2][1] == 0, "totem slots up")
    local r = M.db.resources
    local rows, height = M.ResourceRows(r, { health = true, power = true })
    assert(#rows == 2 and height == r.health.height + r.power.height + r.spacing, "collapsed resource rows")
    r.collapse = false
    rows = M.ResourceRows(r, { health = true, power = true })
    r.collapse = true
    assert(#rows >= 4 and rows[3].empty, "uncollapsed resource rows")
    for class in pairs(M.RESOURCE_SAMPLE) do
        local x = M.ResourceSample(class)
        assert(x.class == class and x.hp and x.powerToken, "resource sample " .. class)
    end
    assert(M.ResourceSample("NOPE").class == "PALADIN", "unknown class sample")
    -- Shadowsight countdown
    local P = ns.modules.PvP
    assert(P.ShadowsightText(52, 90, 15) == ns.L.PVP_SHADOWSIGHT_IN:format(0, 38), "shadowsight countdown")
    assert(P.ShadowsightText(95, 90, 15) == ns.L.PVP_SHADOWSIGHT_UP and P.ShadowsightText(120, 90, 15) == nil, "shadowsight up")
    assert(P.ShadowsightText(nil, 90, 15) == nil, "no match clock")
    -- swing range cue: no target, no answer
    local ue = rawget(env, "UnitExists")
    rawset(env, "UnitExists", function() return false end)
    assert(ns.modules.CastBars.SwingOutOfRange() == nil, "range cue without a target")
    rawset(env, "UnitExists", ue)
    local cs = rawget(env, "C_Spell")
    rawset(env, "UnitExists", function() return true end)
    rawset(env, "C_Spell", setmetatable({ IsSpellInRange = function() return false end }, { __index = cs or nil }))
    assert(ns.modules.CastBars.SwingOutOfRange() == true, "range cue out of reach")
    rawset(env, "C_Spell", cs); rawset(env, "UnitExists", ue)
end)

try("arena II frames, previews and adoption (S18)", function()
    local M = ns.modules.UnitFrames
    if not ns:Supports("arena") then -- WoW Forever: no arena frames at all
        for _, k in ipairs(M.UNITS) do assert(k ~= "arena" and k ~= "arenapet", "arena frames listed on Forever") end
        for _, k in ipairs(ns.modules.CastBars.KEYS) do assert(k ~= "arena", "arena cast bars listed on Forever") end
        return
    end
    local a = M.db.units.arena
    local keep = { a.enabled, a.mirrored, a.testCount, M.db.units.arenapet.enabled, M.db.resources.enabled, M.db.totems.style,
                   M.db.quickFocus.key, M.db.quickFocus.marker, M.db.nicknames }
    a.enabled, M.db.units.arenapet.enabled, M.db.resources.enabled, M.db.totems.style = true, true, true, "vortex"
    M.db.quickFocus.key, M.db.quickFocus.marker, M.db.nicknames = "shift", 8, "Vortex=Ash"
    M:Refresh()
    -- live Vortex arena frames: widgets exist, test frames fill them, clicks are set
    local f = M.frames.arena and M.frames.arena[1]
    assert(f and f.ClassIcon and f.Racial and f.DR and f.FocusMark and f.Targets, "arena widgets missing")
    for _, mirrored in ipairs({ false, true }) do
        a.mirrored = mirrored
        M:Refresh()
        assert(M:ShowTest(true), "arena test frames")
        assert(f.DR.side == (mirrored and "RIGHT" or "LEFT"), "DR side with mirrored=" .. tostring(mirrored))
        M:ShowTest(false)
    end
    M.ApplyClicks(f)
    -- the game's tray and trinket are taken over (a stand-in CompactArenaFrame)
    local item = env.CreateFrame("Frame")
    item.Icon = item:CreateTexture()
    item.Cooldown = env.CreateFrame("Cooldown", nil, item)
    item.ImmunityIndicator = item:CreateTexture()
    item.UpdateState = function() end
    item:Show()
    local tray = env.CreateFrame("Frame")
    rawset(tray, "GetChildren", function() return item end)
    tray.RefreshTrayLayout = function() end
    local remover = env.CreateFrame("Frame")
    remover.Icon = remover:CreateTexture()
    rawset(env, "CompactArenaFrame", { memberUnitFrames = { { SpellDiminishStatusTray = tray, CcRemoverFrame = remover } } })
    M.AdoptArenaParts()
    if RETAIL then
        assert(M.adoptedTrays[1] == tray and M.adoptedRemovers[1] == remover and f.trinketAdopted, "tray / trinket not adopted")
    else
        assert(not M.adoptedTrays[1], "Forever has no arenas: nothing to adopt")
    end
    tray:RefreshTrayLayout()
    item:UpdateState({ isImmune = true })
    M.RelayoutTray(tray)
    rawset(env, "CompactArenaFrame", nil)
    -- previews: arena stacks (2-5), arena pets, the resource block for every class, castbar extras, Shadowsight
    local page = { scope = { unit = "arena" } }
    local stage = ns.Previews:Create("unitframe", env.CreateFrame("Frame"), M, page)
    for n = 2, 5 do
        a.testCount = n
        stage.states = { low = n == 3, range = n == 4, combat = n == 5 }
        stage:Redraw()
    end
    page.scope.unit = "arenapet"; stage:Redraw()
    page.scope.unit = "player"
    for class in pairs(M.RESOURCE_SAMPLE) do
        M.db.resources.previewClass = class
        for _, growth in ipairs({ "RIGHT", "LEFT", "UP" }) do
            M.db.totems.growth = growth
            stage.states = { resources = true, low = growth == "LEFT" }
            stage:Redraw()
        end
    end
    M.db.resources.previewClass, M.db.totems.growth = "", "RIGHT"
    stage.states = {}; stage:Redraw()
    local CB = ns.modules.CastBars
    local g, sw = CB.db.gcd, CB.db.swing
    local keepCB = { g.enabled, g.attach, sw.enabled, sw.labels, sw.rangeCue }
    for _, attach in ipairs({ "castbar", "free" }) do
        g.enabled, g.attach, sw.enabled, sw.labels, sw.rangeCue = true, attach, true, attach == "free", true
        CB:Refresh()
        ns.Previews:Create("castbar", env.CreateFrame("Frame"), CB, { scope = { unit = "player" } }):Redraw()
    end
    g.enabled, g.attach, sw.enabled, sw.labels, sw.rangeCue = unpack(keepCB, 1, 5)
    CB:Refresh()
    local P = ns.modules.PvP
    local wasSight = P.db.shadowsight.enabled
    P.db.shadowsight.enabled = true
    P:Refresh()
    ns.Previews:Create("pvp", env.CreateFrame("Frame"), P, {}):Redraw()
    P.db.shadowsight.enabled = wasSight
    P:Refresh()
    -- the resource block and totem bar update live
    M:RefreshResources()
    a.enabled, a.mirrored, a.testCount, M.db.units.arenapet.enabled, M.db.resources.enabled, M.db.totems.style,
        M.db.quickFocus.key, M.db.quickFocus.marker, M.db.nicknames = unpack(keep, 1, 9)
    M:Refresh()
end)

try("arena II depth and Forever gating (S18)", function()
    for key, target in pairs({ UnitFrames = 359, CastBars = 105, PvP = 18 }) do
        local n = ns.Config.CountSettings(ns.options[key])
        -- targets are retail counts; Forever hides the arena-only rows
        assert((n >= target or not RETAIL), ("%s has %d of %d settings"):format(key, n, target))
    end
    -- arena-only rows carry the arena feature (hidden on Forever, which has no arenas)
    local gated = 0
    local function walk(rows)
        for _, r in ipairs(rows) do
            if type(r.key) == "string" and (r.key:find("%.dr%.") or r.key:find("%.click%.") or r.key:find("shadowsight")) then
                assert(r.feature == "arena", r.key .. " is not gated to arenas")
                gated = gated + 1
            end
        end
    end
    walk(ns.options.UnitFrames); walk(ns.options.PvP)
    -- Forever drops feature-gated rows from the schema, so none are left to find there
    assert(gated >= 10 == RETAIL, "arena-gated rows: " .. gated)
    assert(ns.FEATURES.arena and ns.FEATURES.arena.retail and not ns.FEATURES.arena.forever, "arena feature")
    assert(ns.FEATURES.specBars and ns.FEATURES.specBars.retail and not ns.FEATURES.specBars.forever, "specBars feature")
end)

-- coverage (audit 2026-10-29): group frame sorting words, aura edge formats, cooldown text, combat text events
try("group frame sorting and party flags", function()
    local M = ns.modules.GroupFrames
    local p = M:Profile("raid")
    local keep = { p.sortBy, p.sortDir, p.perColumn }
    p.sortBy, p.sortDir = "class", "DESC"
    local a = M.HeaderAttributes(p, "raid", nil, 8)
    assert(a.groupBy == "CLASS" and a.groupingOrder == M.CLASS_ORDER and a.sortDir == "DESC", "class sort")
    p.sortBy = "name"
    a = M.HeaderAttributes(p, "raid", nil, 2)
    assert(a.sortMethod == "NAME" and a.groupBy == nil and a.groupFilter == "1,2", "name sort, two groups")
    p.perColumn = 99
    a = M.HeaderAttributes(p, "raid")
    assert(a.unitsPerColumn == 40 and a.maxColumns == 1, "per column clamps to 40")
    p.perColumn = 0
    assert(M.HeaderAttributes(p, "raid").unitsPerColumn == 1, "per column at least 1")
    assert(M.GroupFilter(0) == "1" and M.GroupFilter(12) == "1,2,3,4,5,6,7,8", "group filter clamps")
    p.sortBy, p.sortDir, p.perColumn = keep[1], keep[2], keep[3]
    local party = M:Profile("party")
    local sp, ss = party.showPlayer, party.showSolo
    party.showPlayer, party.showSolo = false, true
    a = M.HeaderAttributes(party, "party")
    assert(not a.showPlayer and not a.showSolo, "solo needs the player shown")
    party.showPlayer = true
    assert(M.HeaderAttributes(party, "party").showSolo, "solo with the player")
    party.showPlayer, party.showSolo = sp, ss
    for word, f in pairs(M.BUFF_FILTERS) do assert(f:find("^HELPFUL"), "buff filter " .. word) end
    for word, f in pairs(M.DEBUFF_FILTERS) do assert(f:find("^HARMFUL"), "debuff filter " .. word) end
    assert(M.DispelFilter(true) == "HARMFUL|RAID", "dispel: mine")
end)
try("aura duration edges", function()
    local M = ns.modules.Auras
    assert(ns.AuraTime.Text("short", 0, 90000) == "2d", "days round up")
    assert(ns.AuraTime.Text("short", 0, -1) == "" and ns.AuraTime.Text("clock", 0, "x") == "", "bad input is empty")
    assert(ns.AuraTime.Text("seconds", 10, 3.21) == "3.2", "tenths below the precise threshold")
    local b = ns.AuraTime.Breakpoints("clock", 0)
    assert(#b == 3 and b[2].threshold == 60 and b[3].threshold == 3600, "clock breakpoints")
    assert(#ns.AuraTime.Breakpoints("seconds", 0) == 1 and #ns.AuraTime.Breakpoints("seconds", 3) == 2, "seconds breakpoints")
    local h = { size = 20, perRow = 1, rows = 1, hSpacing = 0, vSpacing = 0, growth = "LEFT", wrap = "DOWN" }
    assert(#M.Slots(h, 5) == 1 and M.Slots(h, 0)[1] == nil, "single slot")
end)
try("cooldown text sizes, aura hiding and claims", function()
    local M = ns.modules.CooldownText
    local db = M.db
    local keep = { db.size, db.scale, db.hideAuras }
    db.size, db.scale = 16, true
    assert(M:SizeFor(M.REFERENCE) == 16 and M:SizeFor(72) == 32 and M:SizeFor(200) == 32 and M:SizeFor(9) == 8, "scaled and clamped")
    assert(M:SizeFor(nil) == 16 and M:SizeFor(0) == 16, "no width keeps the size")
    db.scale = false; assert(M:SizeFor(72) == 16, "scaling off")
    local fs = env.CreateFrame("Frame"):CreateFontString()
    local hiddenNow = false
    local cd = { IsForbidden = function() return false end, GetCountdownFontString = function() return fs end,
        GetUseAuraDisplayTime = function() return true end, GetHideCountdownNumbers = function() return hiddenNow end,
        SetHideCountdownNumbers = function(_, v) hiddenNow = v end, GetWidth = function() return 36 end,
        GetParent = function() return nil end, SetCountdownMillisecondsThreshold = function() end,
        SetMinimumCountdownDuration = function() end }
    db.hideAuras = true; M.Style(cd)
    assert(hiddenNow == true, "aura numbers hidden")
    db.hideAuras = false; M.Style(cd)
    assert(hiddenNow == false, "aura numbers restored")
    db.hideAuras = true; M.Style(cd); M:Claim(cd, true)
    assert(hiddenNow == false, "a claim hands numbers back")
    M.Style(cd); assert(hiddenNow == false, "claimed cooldowns are left alone")
    M:Claim(cd, false)
    db.size, db.scale, db.hideAuras = keep[1], keep[2], keep[3]
    M.Style(cd)
end)
try("combat text events: secret types skipped, merges, areas off", function()
    local CT = ns.modules.CombatText
    local sc = CT.db.scroll
    local keep = { sc.enabled, sc.merge, sc.areas.incoming.show, sc.areas.target.show }
    local oldCT, oldIs, oldStyle = rawget(env, "C_CombatText"), ns.Secret.IsSecret, CT.StyleLine
    local SECRET = {}
    rawset(env, "C_CombatText", { GetCurrentEventInfo = function() return SECRET, SECRET end })
    ns.Secret.IsSecret = function(v) return v == SECRET end
    local lines = 0
    CT.StyleLine = function(self, ...) lines = lines + 1; return oldStyle(self, ...) end
    sc.enabled, sc.merge, sc.areas.incoming.show, sc.areas.target.show = true, true, true, true
    CT:EnableScroll()
    lines = 0 -- EnableScroll restyles lines other tests left in flight
    fire("COMBAT_TEXT_UPDATE", SECRET)
    assert(lines == 0, "a secret message type is skipped")
    fire("COMBAT_TEXT_UPDATE", "DAMAGE"); fire("COMBAT_TEXT_UPDATE", "DAMAGE")
    assert(lines == 1, "repeats merge into one line (" .. lines .. ")")
    fire("COMBAT_TEXT_UPDATE", "DODGE")
    assert(lines == 2, "avoidance word")
    fire("COMBAT_TEXT_UPDATE", "NOT_A_KIND")
    assert(lines == 2, "unknown kinds are ignored")
    fire("UNIT_COMBAT", "target", SECRET, "", SECRET)
    fire("UNIT_COMBAT", "player", "WOUND", "", SECRET)
    assert(lines == 2, "secret actions and other units are skipped")
    fire("UNIT_COMBAT", "target", "WOUND", SECRET, SECRET)
    assert(lines == 3, "target wound with secret flags")
    sc.areas.incoming.show, sc.areas.heals.show = false, false
    fire("COMBAT_TEXT_UPDATE", "HEAL")
    assert(lines == 3, "a hidden area adds nothing")
    sc.areas.heals.show = true
    sc.enabled = false; CT:EnableScroll() -- restyles lines still in flight
    local before = lines
    fire("COMBAT_TEXT_UPDATE", "SPELL_DAMAGE")
    assert(lines == before, "disabled scroll adds nothing")
    CT.StyleLine, ns.Secret.IsSecret = oldStyle, oldIs
    rawset(env, "C_CombatText", oldCT)
    sc.enabled, sc.merge, sc.areas.incoming.show, sc.areas.target.show = keep[1], keep[2], keep[3], keep[4]
    CT:EnableScroll()
end)

try("group frames click casting", function()
    local M = ns.modules.GroupFrames
    local A = M.ClickBindingAttributes
    local a = A({ mod = "", button = 1, action = "spell", text = "  Flash Heal " })
    assert(a.type1 == "spell" and a.spell1 == "Flash Heal" and a["*type1"] == nil, "plain left click spell, trimmed")
    a = A({ mod = "shift", button = 2, action = "macro", text = "/cast [@unit] Renew" })
    assert(a["shift-type2"] == "macro" and a["shift-macrotext2"] == "/cast [@mouseover] Renew", "macro uses the clicked unit")
    assert(A({ mod = "alt", button = 3, action = "assist" })["alt-type3"] == "assist", "assist")
    assert(A({ mod = "", button = 1, action = "none" }) == nil and A({ mod = "", button = 1, action = "spell", text = " " }) == nil
        and A({ mod = "meta", button = 1, action = "target" }) == nil and A({ mod = "", button = 9, action = "target" }) == nil
        and A(nil) == nil, "invalid bindings write nothing")
    local cc = M.db.clickCast
    local keep = { cc.enabled, cc.bindings[1].action, cc.bindings[1].text, cc.bindings[2].action }
    local attrs = {}
    local b = { SetAttribute = function(_, k, v) attrs[k] = v end }
    cc.enabled = false
    assert(next(M:ClickAttributeSet()) == nil, "off writes nothing")
    cc.enabled = true
    cc.bindings[1].action, cc.bindings[1].text = "spell", "Flash Heal"
    cc.bindings[2].action = "focus"
    M:ApplyClickCast(b)
    assert(attrs.type1 == "spell" and attrs.spell1 == "Flash Heal" and attrs.type2 == "focus", "bindings written")
    -- changing a click from a spell to a macro drops the old spell
    cc.bindings[1].action, cc.bindings[1].text = "macro", "/cast [@unit] Renew"
    M:ApplyClickCast(b)
    assert(attrs.type1 == "macro" and attrs.spell1 == nil and attrs.macrotext1 == "/cast [@mouseover] Renew", "rewritten")
    -- Clique loaded: Vortex clears what it wrote and writes nothing
    local loaded = env.C_AddOns.IsAddOnLoaded
    env.C_AddOns.IsAddOnLoaded = function(n) return n == "Clique" or loaded(n) end
    M:ApplyClickCast(b)
    assert(attrs.type1 == nil and attrs.type2 == nil and M:ClickCastWritten(b) == nil, "Clique owns the clicks")
    env.C_AddOns.IsAddOnLoaded = loaded
    -- in combat nothing is written; it is queued for combat end
    local inCombat = rawget(env, "InCombatLockdown")
    rawset(env, "InCombatLockdown", function() return true end)
    assert(M:ApplyClickCast(b) == false and attrs.type1 == nil, "no writes in combat")
    M:ApplyAllClickCast()
    rawset(env, "InCombatLockdown", inCombat)
    fire("PLAYER_REGEN_ENABLED")
    cc.enabled, cc.bindings[1].action, cc.bindings[1].text, cc.bindings[2].action = keep[1], keep[2], keep[3], keep[4]
    M:ApplyClickCast(b)
    assert(attrs.type1 == nil and attrs.type2 == nil, "turning it off clears every Vortex binding")
    -- the options page has the tab, the toggle and six bindings
    local n = 0
    for _, r in ipairs(ns.options.GroupFrames) do
        if type(r.key) == "string" and r.key:find("^clickCast%.bindings%.%d%.action$") then n = n + 1 end
    end
    assert(n == M.CLICK_SLOTS, "binding rows: " .. n)
end)

retailTry("interrupt tracker", function()
    local M = ns.modules.MythicPlus
    assert(M.KickFor("ROGUE") == 1766 and M.KickFor("DRUID", 102) == 78675 and M.KickFor("DRUID", 105) == nil
        and M.KickFor("PRIEST") == nil and M.KickFor("PRIEST", 258) == 15487 and M.KickFor("HUNTER", 255) == 187707
        and M.KickFor("PALADIN", 65) == nil and M.KickFor("PALADIN", 66) == 96231, "interrupt per class and spec")
    for _, id in pairs(M.CLASS_KICK) do assert(M.KICK_CD[id], "cooldown for " .. id) end
    for _, id in pairs(M.SPEC_KICK) do assert(id == false or M.KICK_CD[id], "spec interrupt cooldown") end
    assert(M.KICK_CD[57994] == 12 and M.KICK_CD[2139] == 25 and M.KICK_CD[78675] == 60, "base cooldowns")
    assert(M.KicksShownWhere("always", false) and not M.KicksShownWhere("group", false)
        and M.KicksShownWhere("dungeon", true, "party") and not M.KicksShownWhere("dungeon", true, "raid"), "where")
    if not M:IsEnabled() then return end -- Forever: no Mythic+ module
    local k = M.db.kicks
    local keep = k.show
    k.show = true
    M:EnableKicks()
    M:TestKicks(true)
    local st, spell = M:KickState("party2")
    assert(spell == 57994 and st and st[2] == 12, "test icons, one cooling down")
    local oldIs = ns.Secret.IsSecret
    local SECRET = {}
    ns.Secret.IsSecret = function(v) return v == SECRET end
    assert(M.NoteKickCast("party1", SECRET) == false, "a secret spell ID is skipped")
    ns.Secret.IsSecret = oldIs
    assert(M.NoteKickCast("party1", 12345) == false and M.NoteKickCast("party1", 6552) == true, "only interrupts start it")
    assert(M.NoteKickCast("raid7", 6552) == false, "untracked units")
    M:TestKicks(false)
    k.show = keep
    M:EnableKicks()
    assert(not M.kicksHolder:IsShown(), "hidden when off")
end)

try("raid marker bar", function()
    local M = ns.modules.GroupFrames
    -- raid icon -> world marker, as Blizzard's raid manager maps them; every world marker used once
    local seen = {}
    for i = 1, 8 do local w = M.WORLD_OF[i]; assert(w and not seen[w], "world marker " .. i); seen[w] = true end
    assert(M.WORLD_OF[8] == 8 and M.WORLD_OF[6] == 1 and M.WORLD_OF[1] == 5, "skull, square, star")
    local a = M.WorldMarkerAttributes(6)
    assert(a.type1 == "worldmarker" and a.action1 == "set" and a.marker1 == 1 and a.action2 == "clear" and a.marker2 == 1, "square")
    local c = M.WorldMarkerAttributes(nil)
    assert(c.action1 == "clear" and c.marker1 == nil, "clear all")
    assert(M.WorldMarkerAttributes(9) == nil, "no ninth marker")
    assert(M.MarkerVisibility(false, "always") == "hide" and M.MarkerVisibility(true, "always") == "show"
        and M.MarkerVisibility(true, "group"):find("%[group%]") and M.MarkerVisibility(true, "raid"):find("group:raid"), "visibility")
    local mk = M.db.markers
    local keep = { mk.show, mk.vertical, mk.extras }
    mk.show = true
    M:EnableMarkers()
    local bar = M.markerBar
    assert(bar, "bar built")
    local w, h = bar:GetSize()
    mk.vertical = true; M:UpdateMarkers()
    mk.extras = false; M:UpdateMarkers()
    mk.show, mk.vertical, mk.extras = keep[1], keep[2], keep[3]
    M:UpdateMarkers()
    local n = 0
    for _, r in ipairs(ns.options.GroupFrames) do if type(r.key) == "string" and r.key:find("^markers%.") then n = n + 1 end end
    assert(n >= 7, "marker rows: " .. n)
end)

try("quick keybind mode", function()
    local M = ns.modules.ActionBars
    local vis = { alpha = 1, fade = true, oocAlpha = 0.3, mouseover = true, linked = false }
    assert(M.TargetAlpha(vis, { combat = false, hover = false, reveal = false }) == 0, "mouseover bar hidden")
    local shows, hooks = 0, {}
    local frame = env.CreateFrame("Frame")
    rawset(frame, "HookScript", function(_, k, fn) hooks[k] = fn end)
    rawset(frame, "Show", function() shows = shows + 1; if hooks.OnShow then hooks.OnShow() end end)
    local savedF, savedP, savedC = rawget(env, "QuickKeybindFrame"), rawget(env, "ShowUIPanel"), rawget(env, "InCombatLockdown")
    rawset(env, "QuickKeybindFrame", frame); rawset(env, "ShowUIPanel", function(f) f:Show() end)
    rawset(env, "InCombatLockdown", function() return true end)
    local ok, why = M:OpenQuickKeybind()
    assert(not ok and why == "AB_KEYBIND_COMBAT", "not in combat")
    rawset(env, "InCombatLockdown", savedC)
    ok = M:OpenQuickKeybind()
    assert(ok and shows == 1 and M.keybindMode, "opened, bars revealed")
    local h = next(M.BarsEngine.Headers()) and select(2, next(M.BarsEngine.Headers()))
    if h then assert(M.BarsEngine.State(h).reveal, "keybind mode reveals faded bars") end
    hooks.OnHide()
    assert(not M.keybindMode, "closed")
    rawset(env, "QuickKeybindFrame", savedF); rawset(env, "ShowUIPanel", savedP)
    local opened = false
    local old = M.OpenQuickKeybind
    M.OpenQuickKeybind = function() opened = true; return true end
    ns.TestSlash("actionbars kb")
    M.OpenQuickKeybind = old
    assert(opened, "/vortex actionbars kb")
end)

-- one raid marker bar: the Quality of Life bar merged into Group Frames > Markers, its setting migrates
try("raid marker bar merge migration", function()
    local profile = { modules = { Quality = { markers = true }, GroupFrames = {} } }
    ns.Migrations:UpgradeProfile(profile, 6)
    assert(profile.modules.Quality.markers == nil, "old Quality marker setting left behind")
    assert(profile.modules.GroupFrames.markers.show == true, "marker bar setting did not move to Group Frames")
    local kept = { modules = { Quality = { markers = true }, GroupFrames = { markers = { show = false } } } }
    ns.Migrations:UpgradeProfile(kept, 6)
    assert(kept.modules.GroupFrames.markers.show == false, "migration overwrote an existing Group Frames choice")
    assert(ns.modules.Quality.ApplyMarkers == nil and ns.modules.Quality.defaults.markers == nil, "Quality still owns a bar")
end)

-- scrolling combat text: animation paths, per-event routing and switches, crit area, throttle, combat-only
try("scrolling combat text: paths, events, crits, throttle", function()
    local CT = ns.modules.CombatText
    local sc = CT.db.scroll
    local P = CT.Path
    local x0, y0 = P("straight", 0, 200, 240, 1)
    local x1, y1 = P("straight", 1, 200, 240, 1)
    assert(x0 == x1 and y1 > y0, "straight rises without drifting")
    local px1 = P("parabola", 0.5, 200, 240, 1); local px2 = P("parabola", 1, 200, 240, 1)
    assert(px2 > 2 * px1, "parabola bends outward faster as it climbs")
    local ax1, ay1 = P("angled", 0.5, 200, 240, -1)
    assert(ax1 < 0 and ay1 > 0, "angled drifts to its side")
    local _, s0 = P("static", 0.9, 200, 240, 1, 0, 20); local _, s2 = P("static", 0.1, 200, 240, 1, 2, 20)
    assert(s0 == 0 and s2 == 40, "static stacks by slot and does not move")
    local saved = ns.Util.DeepCopy and ns.Util.DeepCopy(sc) or nil
    local oldIs, oldStyle, oldCT = ns.Secret.IsSecret, CT.StyleLine, rawget(env, "C_CombatText")
    local SECRET = {}
    ns.Secret.IsSecret = function(v) return v == SECRET end
    rawset(env, "C_CombatText", { GetCurrentEventInfo = function() return SECRET, SECRET end })
    local got = {}
    CT.StyleLine = function(self, fs, crit, key, ...) got[#got + 1] = key; return oldStyle(self, fs, crit, key, ...) end
    sc.enabled, sc.merge, sc.throttle, sc.onlyCombat = true, false, 0, false
    for _, k in ipairs(CT.AREAS) do sc.areas[k].show = true end
    CT:EnableScroll()
    got = {}
    sc.events.damage.area = "notify"
    fire("COMBAT_TEXT_UPDATE", "DAMAGE")
    assert(got[1] == "notify", "an event goes to the area it is routed to")
    sc.critArea = "crits"
    fire("COMBAT_TEXT_UPDATE", "DAMAGE_CRIT")
    assert(got[2] == "crits", "crits go to the crit area")
    sc.events.heal.show = false
    fire("COMBAT_TEXT_UPDATE", "HEAL")
    assert(#got == 2, "a switched-off event adds nothing")
    got = {}
    sc.throttle = 2
    for _ = 1, 5 do fire("COMBAT_TEXT_UPDATE", "SPELL_DAMAGE") end
    assert(#got == 2, "throttle keeps at most n lines a second (" .. #got .. ")")
    sc.throttle, sc.onlyCombat = 0, true
    got = {}
    fire("COMBAT_TEXT_UPDATE", "SHIELD")
    fire("COMBAT_TEXT_UPDATE", "DAMAGE_SHIELD")
    assert(#got == 0, "only in combat hides lines out of combat")
    sc.onlyCombat = false
    assert(CT:TestScroll(), "test lines run through every event")
    CT.StyleLine, ns.Secret.IsSecret = oldStyle, oldIs
    rawset(env, "C_CombatText", oldCT)
    sc.events.damage.area, sc.critArea, sc.events.heal.show = "incoming", "same", true
    if saved then for k, v in pairs(saved) do sc[k] = v end end
    sc.enabled = false
    CT:EnableScroll()
end)

-- MSBT-style areas: power types, spell icons only from non-secret sources, area colour, unlock
try("combat text areas: power, icons, unlock", function()
    local CT = ns.modules.CombatText
    local sc = CT.db.scroll
    local oldIs, oldStyle, oldCT, oldSpell = ns.Secret.IsSecret, CT.StyleLine, rawget(env, "C_CombatText"), rawget(env, "C_Spell")
    local SECRET = {}
    ns.Secret.IsSecret = function(v) return v == SECRET end
    local info = { 240, "MANA" }
    rawset(env, "C_CombatText", { GetCurrentEventInfo = function() return info[1], info[2] end })
    local asked = {}
    rawset(env, "C_Spell", setmetatable({ GetSpellTexture = function(id)
        local fromCT = debug.traceback():find("CombatText", 1, true)
        if not fromCT then return 135812 end -- other modules (Spell History) are not under test here
        assert(id ~= SECRET, "a secret spell reached GetSpellTexture"); asked[#asked + 1] = id; return 135812 end }, { __index = oldSpell }))
    local got = {}
    CT.StyleLine = function(self, fs, crit, key, ...) got[#got + 1] = { key = key, fs = fs }; return oldStyle(self, fs, crit, key, ...) end
    sc.enabled, sc.merge, sc.throttle, sc.onlyCombat, sc.castIcons = true, false, 0, false, true
    for _, k in ipairs(CT.AREAS) do sc.areas[k].show = true end
    CT:EnableScroll()
    fire("COMBAT_TEXT_UPDATE", "ENERGIZE")
    assert(got[1] and got[1].key == "power", "mana goes to the power area")
    info = { 30, SECRET }
    fire("COMBAT_TEXT_UPDATE", "ENERGIZE")
    assert(#got == 1, "a secret power token is skipped")
    info = { 12, "RAGE" }; sc.events.p_rage.show = false
    fire("COMBAT_TEXT_UPDATE", "PERIODIC_ENERGIZE")
    assert(#got == 1, "a switched-off power type adds nothing")
    sc.events.p_rage.show = true
    -- your last cast gives outgoing lines an icon; a secret cast gives none
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", SECRET)
    fire("UNIT_COMBAT", "target", "WOUND", "", SECRET)
    assert(#asked == 0, "no icon lookup for a secret cast")
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 133)
    fire("UNIT_COMBAT", "target", "WOUND", "", SECRET)
    assert(asked[1] == 133 and got[#got].key == "target", "the last cast's icon is looked up for outgoing damage")
    assert(got[#got].fs.icon:IsShown(), "outgoing line shows its icon")
    sc.areas.target.iconSide = "OFF"
    fire("UNIT_COMBAT", "target", "WOUND", "", SECRET)
    assert(not got[#got].fs.icon:IsShown(), "icon off hides it")
    sc.areas.target.iconSide = "LEFT"
    -- aura names give icons; a secret name does not
    info = { SECRET, nil }
    local n = #asked
    fire("COMBAT_TEXT_UPDATE", "SPELL_AURA_START")
    assert(#asked == n, "a secret aura name is never looked up")
    info = { "Power Infusion", nil }
    fire("COMBAT_TEXT_UPDATE", "SPELL_AURA_START")
    assert(asked[#asked] == "Power Infusion", "an aura name gives the icon")
    -- heals go to their own area
    info = { "Healer", 900 }
    fire("COMBAT_TEXT_UPDATE", "HEAL")
    assert(got[#got].key == "heals", "heals taken have their own area")
    -- every area is a Vortex mover with a per-profile store and a path drawn in its box
    local MV = ns.modules.Movers
    for _, k in ipairs(CT.AREAS) do
        local e = MV:GetEntry("fct." .. k)
        assert(e and e.store, "area " .. k .. " registered as a mover")
        e.store.set({ point = "TOPLEFT", x = 10, y = -20 })
        assert(sc.areas[k].point == "TOPLEFT" and sc.areas[k].x == 10, "mover position saved in the profile")
        e.store.reset()
        assert(sc.areas[k].point == "CENTER", "mover reset")
    end
    local o = CreateFrame("Frame")
    MV:GetEntry("fct.incoming").store.decorate(o, 260, 240)
    assert(o.pathDots and #o.pathDots > 0, "the box shows the scroll path")
    -- sticky crits hold their place
    sc.crit = "sticky"
    fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", SECRET)
    assert(got[#got].key == "target", "sticky crit drawn")
    CT.StyleLine, ns.Secret.IsSecret = oldStyle, oldIs
    rawset(env, "C_CombatText", oldCT); rawset(env, "C_Spell", oldSpell)
    sc.enabled = false
    CT:EnableScroll()
end)

-- Live bugs 2026-10-29: each reproduced exactly as reported, then shown fixed
try("live bugs: VUI_ event bus, keystones, spell history font, preview scale", function()
    local ok, err
    -- 1) no VUI_* message may reach Frame:RegisterEvent; ns.Events:On routes them to the bus
    local got, owner = nil, {}
    ns.Events:On("VUI_HARNESS_PING", owner, function(_, _, v) got = v end)
    ns.Events:Fire("VUI_HARNESS_PING", 7)
    assert(got == 7, "a VUI_ message passed to Events:On did not arrive through the bus")
    ok, err = pcall(ns.Events.Fire, ns.Events, "VUI_SETTING_CHANGED", "General", "theme.emblemFX", true)
    assert(ok, "Emblem FX setting listener failed: " .. tostring(err))
    -- 2) Keystones.lua:22: the keystone API returning nothing (no key owned) must read as 0
    if RETAIL then
        local oldMP = rawget(env, "C_MythicPlus")
        rawset(env, "C_MythicPlus", { GetOwnedKeystoneLevel = function() end, GetOwnedKeystoneChallengeMapID = function() end })
        ok, err = pcall(ns.modules.MythicPlus.Keystones.Own, ns.modules.MythicPlus.Keystones)
        rawset(env, "C_MythicPlus", oldMP)
        assert(ok, "Keystones:Own with no key throws: " .. tostring(err))
    end
    -- 3) SpellHistory.lua:27: SetText before a font is set ("Font not set")
    local SH = ns.modules.SpellHistory
    local f = CreateFrame("Frame"); f.tex = f:CreateTexture()
    local realCFS = f.CreateFontString
    f.CreateFontString = function(...)
        local fs = realCFS(...); local font
        fs.GetFont = function() return font end
        local realSF = fs.SetFont
        fs.SetFont = function(self, path, ...) font = path; if realSF then return realSF(self, path, ...) end end
        fs.SetFontObject = function() font = "obj" end
        local realST = fs.SetText
        fs.SetText = function(self, t) assert(font, "FontString:SetText(): Font not set"); return realST(self, t) end
        return fs
    end
    ok, err = pcall(SH.StyleIcon, SH, f)
    assert(ok, "Spell History icon still sets text before its font: " .. tostring(err))
    -- 4) CastBars preview: SetScale(0) — every preview scale is clamped above zero
    for _, v in ipairs({ 0, -1, 0 / 0, math.huge }) do
        local c = ns.Previews.ClampScale(v)
        assert(type(c) == "number" and c > 0 and c == c, "preview scale " .. tostring(v) .. " not clamped")
    end
    -- 5) the settings window moves from its top border, not only the logo (t213 #22)
    ns.Config:Show("home")
    assert(ns.Config.frame and ns.Config.frame.topDrag, "settings window has no top-border drag strip")
    print("  live bugs: VUI_ bus, keystones, spell history font, preview scale all hold")
end)

-- A "*.soft" token is a tint with its own low alpha; forcing alpha on it paints a solid block (nav rail, t146 a)
try("soft tokens keep their own alpha", function()
    local bad = {}
    local dirs = { "UI", "Vortex_UI_Options", "Modules" }
    for _, p in ipairs(ns.Plugins.list) do dirs[#dirs + 1] = p.addon end
    for _, dir in ipairs(dirs) do
        local pipe = io.popen('grep -rnE "\\"[a-z]+\\.soft\\"[^)]*, *(on and )?[01]\\.?[0-9]*\\)" ' .. ROOT .. "/" .. dir .. " --include=*.lua")
        for line in pipe:lines() do bad[#bad + 1] = line end
        pipe:close()
    end
    assert(#bad == 0, "soft token with a forced alpha:\n" .. table.concat(bad, "\n"))
    local Theme = ns.Theme
    local _, _, _, a = Theme:Color("accent.soft")
    assert(a and a < 0.5, "accent.soft is no longer a tint")
end)

-- t146 c: a single-anchored glyph must get a size, or the game draws the whole atlas sheet
try("icon glyphs are sized", function()
    local f = CreateFrame("Frame")
    local tex = f:CreateTexture()
    local w, h
    tex.GetNumPoints = function() return 1 end
    tex.SetSize = function(_, a, b) w, h = a, b end
    ns.Icons:Apply(tex, "resize", 12)
    assert(w and w == h and math.abs(w - 12) < 1, "Icons:Apply left a one-anchor glyph unsized")
end)

-- t146 e: GameMenu buttons are ThreeSliceButtonTemplate (Left / Center / Right): every piece of the red atlas hides
try("group finder hides the cross-faction tip under the panel", function()
    local G = ns.modules.GroupFinder
    if G.placeholder then return end -- Forever: not loaded
    local saved = { rawget(env, "HelpTip"), rawget(env, "CROSS_FACTION_GROUP_FINDER_HELPTIP") }
    local hidden, acked
    rawset(env, "HelpTip", { Hide = function(_, parent, text) hidden = text end, Acknowledge = function() acked = true end })
    rawset(env, "CROSS_FACTION_GROUP_FINDER_HELPTIP", "tip")
    G._HideTip() -- no panel yet: nothing happens
    assert(hidden == nil, "tip hidden without the Vortex panel")
    rawset(env, "HelpTip", saved[1]); rawset(env, "CROSS_FACTION_GROUP_FINDER_HELPTIP", saved[2])
    assert(not acked, "tutorial acknowledged (it must only be hidden)")
    local src = io.open("Vortex_UI_Skins/GroupFinder.lua"):read("*a")
    for _, k in ipairs({ "SignUpButton", "BackButton" }) do assert(src:find(k, 1, true), k .. " not skinned (t146)") end
end)
-- 23 Dec report: a row of chips that wrapped ("Mythic+") lay over the next heading
try("group finder filters never overlap", function()
    local G = ns.modules.GroupFinder
    if G.placeholder then return end -- Forever: not loaded
    G:ShowPanel(true)
    local p = G:Panel()
    local oldRoot, oldW, oldH = Geo.root, Geo.rootW, Geo.rootH
    Geo.root, Geo.rootW, Geo.rootH = env.UIParent, 1920, 1080
    p:ClearAllPoints(); p:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 0, 0)
    local h0 = p:GetHeight()
    for _, set in ipairs({ p.diffs, p.roles }) do
        for _, c in ipairs(set.chips) do c.fullWidth = 150 end -- a long language: two chips a row
    end
    p:Flow()
    local function span(r)
        local _, b, _, h = Geo.Rect(r)
        return b, b and b + h
    end
    local pairsOf = { { p.diffLabel, p.diffs }, { p.diffs, p.roleLabel }, { p.roleLabel, p.roles }, { p.roles, p.needs } }
    for i, two in ipairs(pairsOf) do
        assert(two[1] and two[2], "part " .. i .. " is missing")
        local bottom = span(two[1])
        local _, top = span(two[2])
        assert(bottom and top, "part " .. i .. " has no place")
        assert(top <= bottom + 0.5, ("part %d lies %.1f over the next one"):format(i, top - bottom))
    end
    assert(p:GetHeight() > h0, "the panel did not grow with its chips")
    Geo.root, Geo.rootW, Geo.rootH = oldRoot, oldW, oldH
    G:ShowPanel(false)
end)

try("bag bar skinned with the micro menu", function()
    local Sk = ns.modules.Skins
    local b = CreateFrame("Button")
    b.icon = b:CreateTexture()
    local masks = 1
    b.CircleMask = {}
    local ours = 0
    b.icon.RemoveMaskTexture = function(_, m) if m == b.CircleMask then masks = masks - 1 else ours = ours - 1 end end
    b.icon.AddMaskTexture = function(_, m) if m == b.CircleMask then masks = masks + 1 else ours = ours + 1 end end
    local n = b:CreateTexture(); local al = 1
    n.SetAlpha = function(_, v) al = v end; n.GetAlpha = function() return al end
    b.GetNormalTexture = function() return n end
    Sk.SkinBagButton(b, true); Sk.SkinBagButton(b, true)
    assert(al == 0 and masks == 0, "bag ring art or circle mask left on (t146)")
    Sk.SkinBagButton(b, false)
    assert(al == 1 and masks == 1 and ours == 0, "bag bar not restored with the skin off")
end)
try("game menu hides the three-slice art", function()
    local b = CreateFrame("Button")
    for _, k in ipairs({ "Left", "Center", "Right" }) do
        local t = b:CreateTexture(); local al = 1
        t.SetAlpha = function(_, v) al = v end; t.GetAlpha = function() return al end
        b[k] = t
    end
    b.GetText = function() return "Options" end
    ns.modules.Skins.SkinMenuButton(b)
    for _, k in ipairs({ "Left", "Center", "Right" }) do
        assert(b[k]:GetAlpha() == 0, "game menu button " .. k .. " art still shows")
    end
end)

-- VUI_DUMP=<file>: the feature catalogue (modules, settings tree, every row, previews)
if os.getenv("VUI_DUMP") then try("dump feature catalogue", function()
    local L = ns.L
    local function str(v) return type(v) == "string" and (L[v] ~= nil and tostring(L[v]) or v) or "" end
    local function q(v) return '"' .. tostring(v):gsub('\\', '\\\\'):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. '"' end
    local out = {}
    local Config = ns.Config
    local where = {}
    for _, g in ipairs(Config.GROUPS) do
        for _, e in ipairs(g.entries) do where[e] = str(g.label) end
    end
    local previews = {}
    for kind, def in pairs(ns.Previews.kinds) do
        local k = def.module or kind
        previews[k] = previews[k] or {}
        table.insert(previews[k], kind)
    end
    local keys = {}
    for k in pairs(ns.options) do keys[#keys + 1] = k end
    for k in pairs(ns.modules) do if not ns.options[k] then keys[#keys + 1] = k end end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local m = ns.modules[k]
        local rows = {}
        local schema = ns.options[k]
        if type(schema) == "function" then local ok, r = pcall(schema, m); schema = ok and r or nil end
        for _, r in ipairs(type(schema) == "table" and schema or {}) do
            if type(r) == "table" and r.type then
                local label = type(r.label) == "function" and "" or str(r.label)
                local desc = type(r.desc) == "function" and "" or str(r.desc)
                rows[#rows + 1] = "{" .. table.concat({ '"t":' .. q(r.type), '"l":' .. q(label), '"d":' .. q(desc),
                    '"k":' .. q(type(r.key) == "string" and r.key or "") }, ",") .. "}"
            end
        end
        local pv = previews[k] and table.concat(previews[k], ",") or ""
        out[#out + 1] = "{" .. table.concat({ '"key":' .. q(k), '"label":' .. q(m and str(m.label) or ""),
            '"desc":' .. q(m and str(m.desc) or ""), '"cat":' .. q(m and m.category or "page"),
            '"where":' .. q(where[k] or ""), '"preview":' .. q(pv), '"rows":[' .. table.concat(rows, ",") .. "]" }, ",") .. "}"
    end
    local f = assert(io.open(os.getenv("VUI_DUMP"), "w"))
    f:write("[" .. table.concat(out, ",\n") .. "]\n"); f:close()
    print("  dumped " .. #out .. " features")
end) end

-- in game the reload after /vortex report full ran the logout diagnostics after the saved settings were stripped of
-- their defaults ("attempt to index local 's'" in General.WantedScale): every logout handler must still see them
local logoutSaw = {}
ns.Events:On("PLAYER_LOGOUT", logoutSaw, function()
    local G = ns.modules.General
    logoutSaw.scale = G and G.db and G.db.scale ~= nil
end)
fire("PLAYER_LOGOUT")
try("logout handlers see the settings before they are stripped", function()
    assert(logoutSaw.scale, "a logout handler ran after the settings were stripped")
    local G = ns.modules.General
    assert(G.db.scale == nil and G:WantedScale() == nil, "stripped scale must read as the game's own scale")
    local D = ns.DevDiag
    if D and D.Audit then
        rawset(env, "time", function() return 1761130000 end)
        local r = D:Audit("pages")
        rawset(env, "time", function() return 1761130060 end)
        D:Audit("logout")
        rawset(env, "time", nil)
        local runs = rawget(env, "VortexUIDevDB") and env.VortexUIDevDB.runs
        assert(runs and runs.pages and runs.logout and runs.pages.time == r.time, "the logout run replaced the page audit")
    end
end)

-- icon system: every name the UI asked for must exist, and tier selection must follow physical pixels
for name in pairs(ns.Icons and ns.Icons.missing or {}) do errors[#errors + 1] = "unknown icon: " .. name end
-- tooltip post-calls run for every tooltip in the game: non-GameTooltips, forbidden ones and secret data are skipped
try("quest tracker stops above the right bars", function()
    local Q, AB = ns.modules.Quests, ns.modules.ActionBars
    local function rect(l, r, top, shown)
        return { GetEffectiveScale = function() return 1 end, GetLeft = function() return l end,
            GetRight = function() return r end, GetTop = function() return top end,
            IsVisible = function() return shown end }
    end
    local f = rect(2290, 2560, 1200)
    local saved, savedOn, savedPh = AB.GetHeader, AB.IsEnabled, AB.IsVortex
    local bars = { bar4 = rect(2510, 2554, 972, true), bar5 = rect(2466, 2510, 972, true), bar1 = rect(1000, 1500, 100, true) }
    AB.GetHeader = function(key) return bars[key] end
    local savedDb = rawget(AB, "db")
    rawset(AB, "db", { bars = { bar1 = {}, bar4 = {}, bar5 = {} } })
    AB.IsEnabled = function() return true end
    AB.IsVortex = function() return true end
    local room = Q.RoomAboveBars(f)
    assert(room and math.abs(room - (1200 - 972 - 8)) < 0.01, "tracker not capped above the right-edge bars (t146): " .. tostring(room))
    bars.bar4 = rect(2510, 2554, 972, false); bars.bar5 = rect(2466, 2510, 972, false)
    assert(Q.RoomAboveBars(f) == nil, "hidden bars still cap the tracker")
    bars.bar4 = rect(2510, 2554, 1150, true)
    assert(Q.RoomAboveBars(f) == nil, "a bar right under the header leaves no useful room: no cap")
    AB.GetHeader, AB.IsEnabled, AB.IsVortex = saved, savedOn, savedPh
    rawset(AB, "db", savedDb)
    -- header art: Blizzard's background hidden and an accent line, both undone with the restyle off
    local h = CreateFrame("Frame", nil, UIParent)
    h.Background = h:CreateTexture()
    local al = 1
    h.Background.SetAlpha = function(_, v) al = v end; h.Background.GetAlpha = function() return al end
    Q.HeaderArt(h, true)
    assert(h.Background:GetAlpha() == 0, "Blizzard's header art still drawn")
    Q.HeaderArt(h, false)
    assert(h.Background:GetAlpha() == 1, "Blizzard's header art not back")
end)
try("tooltip health bar sits flush", function()
    local T = ns.modules.Tooltip
    local tt = CreateFrame("Frame", nil, UIParent)
    local bar = CreateFrame("StatusBar", nil, tt); bar.GetParent = function() return tt end
    T._placeBar(bar, true)
    local pts = Geo.points[bar]
    assert(pts and #pts == 2, "health bar not anchored on both sides")
    for _, p in ipairs(pts) do
        assert(p.rel == tt and p.x == 0 and p.y == 0, "health bar inset or gapped under the tooltip (t146)")
    end
    T._placeBar(bar, false)
    local back = Geo.points[bar]
    assert(back[1].x == 2 and back[1].y == -1 and back[2].x == -2, "Blizzard's bar anchors not restored")
    assert(T:BarColor(nil) == nil and T:BarColor(123) == nil, "bar colour from a missing unit")
end)
try("tooltip hooks", function()
    assert(#postCalls >= 3, "tooltip post-calls not registered (" .. #postCalls .. ")")
    local faults = {}
    local handler = env.geterrorhandler
    rawset(env, "geterrorhandler", function() return function(e) faults[#faults + 1] = tostring(e) end end)
    local plainFrame = { IsForbidden = function() return false end } -- e.g. an embedded or third-party tooltip
    local forbidden = { IsForbidden = function() return true end }
    local SECRET = {}
    local secretTip = setmetatable({ IsForbidden = function() return false end, AddLine = function() end,
        GetUnit = function() return "Tester", SECRET end, GetItem = function() return "x", SECRET end }, { __index = magic })
    local isSecret = ns.Secret.IsSecret
    ns.Secret.IsSecret = function(v) return v == SECRET end
    for _, fn in ipairs(postCalls) do
        fn(plainFrame, {}); fn(forbidden, {}); fn(secretTip, { id = SECRET, hyperlink = SECRET })
    end
    ns.Secret.IsSecret = isSecret
    rawset(env, "geterrorhandler", handler)
    assert(#faults == 0, "a tooltip hook failed: " .. tostring(faults[1]))
end)
try("icon fallback", function()
    local I = ns.Icons
    -- a failed atlas in the diagnostics no longer swaps the window to stock game icons (t213 #16)
    ns.DB.sv.global.diag = { version = ns.version, media = { { kind = "icons", ok = false } } }
    I:SetSource("auto")
    assert(not I.game and I:AtlasFailed(), "a failed atlas switched the window to game icons")
    local probe = env.CreateFrame("Frame"):CreateTexture()
    I:Apply(probe, "close", 16)
    local page = ns.Config:Show("diagnostics")
    assert(ns.Config.DiagReport():find("Vortex UI", 1, true), "diagnostics report is empty")
    assert(page.rows and #page.rows > 5, "diagnostics page has no rows")
end)
try("icon sizes", function()
    -- one picture per size up to 20 px: whatever is asked for there is drawn one texel to one pixel
    local D, sizes = ns.IconData, {}
    for _, t in ipairs(D.tiers) do
        sizes[t.px] = true
        assert(t.width <= 1024 and t.height <= 1024, t.file .. " is " .. t.width .. "x" .. t.height)
        local rows = 0
        for _, i in pairs(D.index) do rows = math.max(rows, math.ceil(i / D.cols)) end
        assert(t.x + D.cols * t.cell <= t.width and t.y + rows * t.cell <= t.height, t.px .. " px block leaves its sheet")
    end
    for px = 9, 20 do assert(sizes[px], "no icons drawn at " .. px .. " px") end
    local probe = env.CreateFrame("Frame"):CreateTexture()
    ns.Icons:Apply(probe, "home", 16) -- 16 / (768/2160) = 45 px on this 4K panel
    local _, px = ns.Icons:GetTier(probe)
    assert(px == 44, "16 pt icon at 4K should use the 44 px picture, got " .. tostring(px))
    assert(ns.Icons:Markup("home", 14):find("IconsLarge", 1, true), "markup should pick the large sheet")
end)

-- 23 Dec, owner: "they look like pixel". The game takes one sample per screen pixel and has no mipmaps for addon art, so a
-- round shape or a small glyph is only clean when its picture has exactly as many texels as it covers pixels.
try("round shapes are drawn pixel for pixel", function()
    local W, Skin, Icons = ns.Widgets, ns.Skin, ns.Icons
    local PU = env.PixelUtil
    local keep = PU.GetPixelToUIUnitFactor
    local keepCreate = frameMethods.CreateTexture
    local made
    frameMethods.CreateTexture = function(self, ...)
        local t = keepCreate(self, ...)
        if made then
            made[t] = self
            for _, m in ipairs({ "SetTexture", "SetTexCoord", "SetSize" }) do
                local orig = t[m]
                rawset(t, m, function(s, ...) rawset(s, "spy" .. m, { ... }); return orig(s, ...) end)
            end
        end
        return t
    end
    local shapes, glyphs = 0, 0
    local ok, err = pcall(function()
        for _, h in ipairs({ 1080, 1440, 2160 }) do
            for _, scale in ipairs({ 0.53, 0.65, 0.71, 0.9, 1 }) do
                local one = 768 / h / scale -- UI units in one screen pixel
                PU.GetPixelToUIUnitFactor = function() return one end -- (the frames' own scale is 1 in this harness)
                made = {}
                local tg = W:Toggle(env.UIParent); tg:SetValue(true)
                W:Checkbox(env.UIParent):SetValue(true)
                W:Slider(env.UIParent, 0, 10, 1):SetValue(4)
                W:Button(env.UIParent, "Save", "primary", "check"); W:Button(env.UIParent, "Close")
                W:Dropdown(env.UIParent, { { value = 1, label = "a" } }):SetValue(1)
                W:Badge(env.UIParent, "New", "accent.primary"); W:Dot(env.UIParent, 6); W:ColorSwatch(env.UIParent)
                local card = env.CreateFrame("Frame", nil, env.UIParent); card:SetSize(300, 120)
                Skin:Panel(card, "raised", { border = "border.subtle", round = W.Metrics.radius.card })
                local even = tg:GetHeight() / one
                assert(math.abs(even / 2 - math.floor(even / 2 + 0.5)) < 0.001, "the switch is not an even number of pixels high")
                for t in pairs(made) do
                    local file, tc, size = rawget(t, "spySetTexture"), rawget(t, "spySetTexCoord"), rawget(t, "spySetSize")
                    file = file and file[1]
                    local sheet
                    if file == ns.Media.textures.SHAPES then sheet = ns.ShapeData; shapes = shapes + 1
                    elseif type(file) == "string" and file:find("\\Icons\\Icons") then
                        for _, d in ipairs(ns.IconData.tiers) do if file:sub(-#d.file) == d.file then sheet = d end end
                        glyphs = glyphs + 1
                    end
                    if sheet then
                        local texW, texH = math.abs(tc[2] - tc[1]) * sheet.width, math.abs(tc[4] - tc[3]) * sheet.height
                        assert(size and math.abs(size[1] / one - texW) < 0.01 and math.abs(size[2] / one - texH) < 0.01,
                            ("%s: %.2f x %.2f px drawn from %.2f x %.2f texels (%d px high, scale %s)"):format(file:match("[^\\]+$"),
                                size and size[1] / one or 0, size and size[2] / one or 0, texW, texH, h, scale))
                    end
                end
            end
        end
    end)
    made = nil
    frameMethods.CreateTexture = keepCreate
    PU.GetPixelToUIUnitFactor = keep
    assert(ok, err)
    assert(shapes > 500 and glyphs > 20, ("only %d shapes and %d glyphs looked at"):format(shapes, glyphs))
    assert(Icons and #ns.ShapeData.fill == 32, "corner sizes missing")
end)

-- The light of a glow has to be where the pieces around a frame are cut from the picture. Two of the old pictures had it further
-- in: the aggro border, the glow of important casts and the one of your target's nameplate were there and could not be seen.
try("halos: shadows and glows", function()
    local Skin = ns.Skin
    for _, h in ipairs(ns.TextureData.halos) do
        local file = assert(io.open(ROOT .. "/Media/Textures/" .. h.file .. ".tga", "rb"))
        local art = file:read("*a")
        file:close()
        local function alpha(x, y) return art:byte(18 + (y * 256 + x) * 4 + 4) end
        for cell = 0, 9 do -- (from the top left corner of each cell of the sheet, as Core/Skin.lua cuts it)
            local x0, y0 = cell % 8 * 32, (1 - math.floor(cell / 8)) * 32 -- (the file starts at its bottom line)
            local edge = alpha(x0 + 11 - cell, y0 + 16)
            assert(edge > (h.key == "Soft" and 80 or 150), ("%s: cannot be seen (cell %d: %d)"):format(h.key, cell, edge))
            assert(alpha(x0, y0 + 16) < 60 and alpha(x0, y0) == 0, h.key .. " ends in a hard edge")
            if cell > 1 then assert(alpha(x0 + 13 - cell, y0 + 16) < 5 and alpha(x0 + 12, y0 + 12) == 0, h.key .. " shines into the frame") end
        end
    end
    -- round corners: the corner pieces reach in under them by as much as the picture leaves out
    local function corner(round, high)
        local f = env.CreateFrame("Frame", nil, env.UIParent)
        f:SetSize(120, high or 50)
        local made, keep = {}, frameMethods.CreateTexture
        frameMethods.CreateTexture = function(...) local t = keep(...); made[#made + 1] = t; return t end
        Skin:SetRound(f, round)
        Skin:Glow(f, 10, "Tight", 1, 0, 0, 1)
        frameMethods.CreateTexture = keep
        assert(#made == 8, "eight pieces")
        return made[1]:GetWidth() - 10
    end
    assert(corner(0) == 0, "a square frame has nothing to reach under")
    for _, round in ipairs({ 2, 4, 7, 11 }) do
        local reach, n, one = corner(round), Skin.Radius(env.UIParent, round)
        local r = n * one
        assert(reach >= r - 0.01 and (reach - r) * 0.3 < 1.5, ("a corner of %g gets %g"):format(r, reach))
    end
    assert(corner(11, 12) <= 6, "two corners of a low bar lie over each other")
end)

-- media: every bundled font and bar resolves to a file of ours, old keys still work, pickers open
try("media", function()
    local M = ns.Media
    assert(#M.fonts >= 80 and #M.bars >= 52, "bundled media lists are short")
    -- shared media names the addon it comes from (the pickers show "Name · ElvUI" and search finds it)
    assert(M.SourceOf("Interface\\AddOns\\ElvUI\\Media\\Textures\\Melli.tga") == "ElvUI"
        and M.SourceOf("interface/addons/SharedMedia/statusbar/Aluminium.tga") == "SharedMedia"
        and M.SourceOf("Interface\\TargetingFrame\\UI-StatusBar") == "Blizzard" and M.SourceOf(nil) == nil, "media source names")
    for _, f in ipairs(M.fonts) do
        assert(M:Font(f.key):find("Vortex_UI", 1, true), "font " .. f.key .. " does not resolve")
        assert(f.name:find("^Vortex "), "font " .. f.key .. " is not registered under Vortex")
    end
    assert(M:Font("Inter") == M:Font("InterBold") and M:Font("Cinzel") == M:Font("CinzelBold"), "2.0 font keys lost")
    for _, b in ipairs(M.bars) do assert(M:Bar(b.key):find("Vortex_UI", 1, true), "bar " .. b.key) end
    local lsm = env.LibStub("LibSharedMedia-3.0")
    assert(lsm:Fetch("font", "Vortex Inter Bold") and lsm:Fetch("statusbar", "Vortex Aurora"), "LSM registration")
    assert(lsm:Fetch("border", "Vortex Solid"), "LSM border")
    local list = M:List("font")
    assert(list[1].font and list[1].group, "font list items lack their sample font or group")
    local d = ns.Widgets:Dropdown(env.CreateFrame("Frame"), function() return M:List("statusbar") end, "bar")
    d:SetValue("Aurora")
    scripts[d].OnClick(d)
end)

-- Vortex Font is the default; Expressway is used by reference when another addon provides it (§3a); ruRU falls
-- back to PT Sans Narrow
-- One corner for the whole screen (Core/Corners.lua): the mask fits the radius, goes with it, and waits for slow pictures
try("corners", function()
    local Skin, T = ns.Skin, ns.Theme
    local keep = T.settings.corners
    local f = env.CreateFrame("Frame"); f:SetSize(120, 40)
    local function picture()
        local t = f:CreateTexture()
        local on = {}
        rawset(t, "AddMaskTexture", function(_, m) on[m] = true end)
        rawset(t, "RemoveMaskTexture", function(_, m) on[m] = nil end)
        rawset(t, "on", on)
        return t
    end
    local art = {}
    rawset(f, "CreateMaskTexture", function(self)
        local m = env.CreateFrame("Frame", nil, self)
        rawset(m, "SetTexture", function(_, p) art[m] = p end)
        return m
    end)
    local function worn(t) local m = next(t.on); return m and art[m] end
    local fill, back = picture(), picture()
    Skin:Clip(f, fill); Skin:Clip(f, back, true)
    assert(not worn(fill), "a frame that was never given corners has a mask")
    T.settings.corners = 4
    Skin:BorderSpec(f, ns.Style.Border(), "border.black")
    local n = Skin.Radius(f, 4)
    assert(worn(back) and worn(back):find("Round" .. n .. "$"), "the backdrop is not cut at the frame's edge: " .. tostring(worn(back)))
    assert(worn(fill) and worn(fill):find("Round" .. (n - 1) .. "$"), "the fill is not cut inside the outline: " .. tostring(worn(fill)))
    assert(Skin:GetRound(f) == 4, "the outline is not round")
    Skin:BorderSpec(f, ns.Style.Border({ round = 0 }), "border.black")
    assert(not worn(fill) and not worn(back) and Skin:GetRound(f) == 0, "an element's own square corners were ignored")
    Skin:BorderSpec(f, ns.Style.Border({ round = 9 }), "border.black")
    assert(worn(fill), "an element's own round corners were ignored")
    -- the game's own icons: a whole mask, never a sliced one (blank icons on every bar, 23 Dec report)
    local icon, masks = picture(), {}
    local make = f.CreateMaskTexture
    rawset(f, "CreateMaskTexture", function(self)
        local m = make(self); masks[m] = true
        rawset(m, "SetTextureSliceMargins", function() rawset(m, "sliced", true) end)
        return m
    end)
    f:SetSize(40, 40)
    Skin:ClipIcon(f, icon)
    Skin:BorderSpec(f, ns.Style.Border({ round = 4 }), "border.black")
    local mask = next(icon.on)
    assert(mask and art[mask]:find("Icon%d+$"), "an icon wears no whole mask: " .. tostring(worn(icon)))
    assert(not rawget(mask, "sliced"), "an icon wears a sliced mask")
    assert(Skin:MaskKind(icon) == "whole" and Skin:MaskKind(fill) == "sliced", "the kinds of mask")
    Skin:Unclip(icon); assert(not worn(icon), "an icon given back keeps its mask")
    -- a mask whose own art is still being read: the picture waits, square, instead of going blank for good
    rawset(mask, "IsObjectLoaded", function() return false end)
    Skin:ClipIcon(f, icon); assert(not worn(icon), "an icon was cut with a mask that is not there yet")
    rawset(mask, "IsObjectLoaded", nil)
    -- one pixel is one pixel at every scale (it was two on a frame at scale 1 of a 1440p screen, and none on a tiny one)
    local PU, factor = env.PixelUtil, env.PixelUtil.GetPixelToUIUnitFactor
    PU.GetPixelToUIUnitFactor = function() return 768 / 1440 end
    local small = env.CreateFrame("Frame")
    for _, s in ipairs({ 0.05, 0.2, 0.64, 1, 1.4 }) do
        rawset(small, "GetEffectiveScale", function() return s end)
        assert(math.abs(Skin.Pixels(small, 1) * s / (768 / 1440) - 1) < 1e-6, "one pixel at scale " .. s .. " is " .. Skin.Pixels(small, 1))
    end
    PU.GetPixelToUIUnitFactor = factor
    -- a frame whose height is unknown (or secret) keeps the radius it asked for
    local bare = env.CreateFrame("Frame")
    rawset(bare, "GetHeight", function() return 0 end)
    assert(Skin.Radius(bare, 4) == n, "an unmeasured frame lost its corners: " .. tostring(Skin.Radius(bare, 4)))
    -- a picture still loading goes without its mask, and gets it back
    rawset(fill, "IsObjectLoaded", function() return false end)
    Skin:ArtChanged(fill)
    assert(not worn(fill), "a loading picture kept its mask (it would stay blank)")
    rawset(fill, "IsObjectLoaded", nil)
    T.settings.corners = keep
end)

-- 23 Dec report: the player's Edit Mode layout had the cooldown rows where Vortex's second bar is
try("cooldown rows keep off the bars", function()
    local Tr, AB = ns.modules.Tracker, ns.modules.ActionBars
    if not (Tr.db.viewers and AB.BarAt and Tr:Viewer("essential").position.mode == "editmode") then return end
    local at, keep = nil, AB.BarAt
    AB.BarAt = function() return true end
    local a = Tr:PlaceAnchor("essential", 300, 40)
    if not a then AB.BarAt = keep; return end
    rawset(a, "GetRect", function() return 10, 10, 300, 40 end)
    rawset(a, "SetPoint", function(_, p, rel, rp, x, y) at = { p, rel, rp, x, y } end)
    Tr:PlaceAnchor("essential", 300, 40)
    assert(at and at[1] == "BOTTOM" and at[5] == 310, "the row stays under the bar")
    AB.BarAt = function() return false end
    Tr:PlaceAnchor("essential", 300, 40)
    assert(at[1] ~= "BOTTOM" or at[5] ~= 310, "a row that is clear was moved")
    AB.BarAt = keep; rawset(a, "GetRect", nil); rawset(a, "SetPoint", nil)
    Tr:PlaceAnchor("essential", 300, 40)
end)

-- Class colours as bar fills: white text stays readable, the hue stays, and the switch gives the game's own colours back
try("calm bar colours", function()
    local U, T = ns.Util, ns.Theme
    local keep = T.settings.softColors
    T.settings.softColors = true
    for _, c in ipairs({ { 1, 1, 1 }, { 1, .96, .41 }, { 0, 1, .6 }, { .67, .83, .45 }, { .25, .78, .92 }, { .77, .12, .23 }, { 0, .44, .87 } }) do
        local r, g, b = U.BarColor(c[1], c[2], c[3])
        local light = 0.299 * r + 0.587 * g + 0.114 * b
        assert(light <= 0.561, "too bright for white text: " .. light)
        assert((c[1] >= c[2]) == (r >= g) and (c[2] >= c[3]) == (g >= b), "the hue changed")
    end
    T.settings.softColors = false
    local r, g, b = U.BarColor(1, 0.96, 0.41)
    assert(r == 1 and g == 0.96 and b == 0.41, "the switch does not give the game's colours back")
    T.settings.softColors = keep
end)

try("vortex font and expressway", function()
    local M, T = ns.Media, ns.Theme
    local own = M:Font("VortexFont")
    assert(own:find("VortexFont%-Regular%.ttf$"), "Vortex Font is not bundled: " .. tostring(own))
    assert(M:Font(T.fontRoles and T.fontRoles.body and T.fontRoles.body.font or "VortexFont"):find("Vortex"), "body role")
    for _, k in ipairs({ "title", "heading", "body", "desc", "number", "small", "unit" }) do
        local r = T.fontRoles and T.fontRoles[k]
        if r then assert(tostring(r.font or r[1]):find("^VortexFont"), k .. " role does not use Vortex Font") end
    end
    local lsm = env.LibStub("LibSharedMedia-3.0")
    local path = "Interface\\AddOns\\SharedMediaX\\Expressway.ttf"
    lsm:Register("font", "Expressway", path)
    M.FontLoads("x") -- makes the probe; the stub font strings report one fixed font, so report what was set
    local probe = M._probe
    local set
    rawset(probe, "SetFont", function(_, p) set = p; return true end)
    rawset(probe, "GetFont", function() return set end)
    M:ResolveExternal()
    assert(M.external and M.external.source == "LibSharedMedia", "Expressway from LibSharedMedia was not picked up")
    assert(M:Font("VortexFont") == own and M:DefaultFontSource() == "vortex", "Vortex draws in its own font until asked otherwise")
    T.settings.expressway = true
    assert(M:Font("VortexFont") == path and M:Font("VortexFontBold") == path, "Vortex Font keys do not prefer Expressway")
    assert(M:DefaultFontSource() == "expressway", "font source")
    T.settings.expressway = false
    assert(M:Font("VortexFont") == own, "the Expressway switch does not turn it off")
    M.needsCyrillic = true
    assert(M:Font("VortexFont") == own and M:DefaultFontSource() == "vortex", "Vortex Font covers Cyrillic: ruRU keeps it")
    assert(M:Font("BarlowCondBold"):find("PTSansNarrow%-Bold"), "a font without Cyrillic falls back on ruRU")
    M.needsCyrillic = false
    local mt = (lsm.MediaTable or lsm.media or {}).font
    if mt then mt.Expressway = nil end
    rawset(probe, "SetFont", nil); rawset(probe, "GetFont", nil)
    M:ResolveExternal()
    assert(not M.external and M:Font("VortexFont") == own, "Expressway stayed after it went away")
    assert(not M.FontLoads("") and not M.FontLoads(nil), "the font probe accepts an empty path")
end)

-- Public plugin API (Core/API.lua, docs/PLUGIN_API.md): a third-party plugin registered after login
try("public plugin API", function()
    for _, mod in ipairs(ns.moduleList) do ns.Util.MergeDefaults(mod.db, mod.defaults) end -- after PLAYER_LOGOUT's strip
    local P = env.VortexUI
    assert(P and P.API_MAJOR == 1 and P:Supports(1, 0) and not P:Supports(2), "API version")
    assert(not pcall(function() env.VortexUI.RegisterPlugin = nil end), "API must be read-only")
    assert(not pcall(P.RegisterPlugin, P, "bad key!", {}), "bad key accepted")
    assert(not pcall(P.RegisterPlugin, P, "Test_Major", { apiMajor = 9 }), "wrong major accepted")
    local enabled, refreshed = 0, 0
    local m = P:RegisterPlugin("Test_Hello", {
        label = "Hello", desc = "Sample plugin", category = "utility", apiMajor = 1,
        defaults = { size = 20, text = { show = true } },
        OnEnable = function() enabled = enabled + 1 end,
        Refresh = function() refreshed = refreshed + 1 end,
    })
    assert(m.db and m.db.size == 20 and m.db.text.show == true, "plugin settings not bound")
    assert(m:IsEnabled() and enabled == 1, "plugin not enabled after login")
    assert(P:GetPlugin("Test_Hello") == m and P:GetPlugin("DamageMeter") == nil, "GetPlugin")
    assert(not pcall(P.RegisterPlugin, P, "Test_Hello", {}), "duplicate key accepted")
    P:RegisterSettings("Test_Hello", {
        { type = "header", label = "General" },
        { type = "range", key = "size", label = "Size", min = 10, max = 40, step = 1 },
    })
    assert(ns.options.Test_Hello and #ns.options.Test_Hello == 2, "plugin settings page")
    ns.DB:Set(m, "size", 30)
    assert(m.db.size == 30 and refreshed >= 1, "setting is not live")
    local f = env.CreateFrame("Frame", nil, env.UIParent)
    assert(P:RegisterMover("Test_Hello.frame", f, "Hello"), "mover")
    local r, g, b = P:Color("accent.primary")
    assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "theme colour")
    local font, size = P:Font("body")
    assert(type(font) == "string" and font:find("Vortex") and size == 15, "font role")
    assert(type(P:BarTexture()) == "string", "bar texture")
    P:StylePanel(f, "raised")
    local t = P:CreateText(f, "small", "text.primary")
    assert(t and t.SetText, "text")
    assert(P:IsSecret(5) == false, "IsSecret")
    local ran = false
    P:AfterCombat("test.api", function() ran = true end)
    assert(ran, "AfterCombat out of combat")
    ns:SetModuleEnabled("Test_Hello", false)
    assert(not m:IsEnabled(), "plugin live off")
    ns:SetModuleEnabled("Test_Hello", true)
    assert(m:IsEnabled() and enabled == 2, "plugin live on")
end)

-- Vortex damage meter (docs/DAMAGE_METER.md): rows from C_DamageMeter, secret amounts and names only reach sinks;
-- breakdown, targets, compare, graph, report, recap, filters, pinning, presets and keys
try("spec icon styles", function()
    local SI = ns.SpecIcon
    assert(#SI.styles >= 13 and SI.byKey.blizzard, "spec icon styles")
    local f = env.CreateFrame("Frame")
    local tex = f:CreateTexture()
    for _, s in ipairs(SI.styles) do SI:Apply(tex, s.key, "MAGE"); SI:Apply(tex, s.key, nil) end
    SI:SetShown(tex, false)
    local G = ns.modules.General
    ns.DB:Set(G, "specIconStyle", "hex"); G:OnSettingChanged("specIconStyle")
    assert(SI.Resolve("global") == "hex" and SI.Resolve("round") == "round" and SI.Resolve("bogus") == "hex", "resolve")
    local strip = SI.Strip(env.CreateFrame("Frame"))
    assert(#strip.cells == #SI.styles, "gallery")
    ns.DB:Set(G, "specIconStyle", "zoomed"); G:OnSettingChanged("specIconStyle")
    assert(#SI.Values(true) == #SI.styles + 1, "values")
end)

try("vortex damage meter", function()
    local DM = ns.modules.DamageMeter
    ns.Util.MergeDefaults(DM.db, DM.defaults) -- PLAYER_LOGOUT above stripped the saved settings
    local function bad(what) return function() error("secret meter value " .. what) end end
    local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end, __lt = bad("compared"),
        __le = bad("compared"), __add = bad("added"), __sub = bad("subtracted"), __div = bad("divided"),
        __mul = bad("multiplied"), __concat = bad("concatenated"), __len = bad("measured") })
    local names = { "C_DamageMeter", "issecretvalue", "AbbreviateNumbers", "AbbreviateLargeNumbers", "C_DeathRecap", "C_ChatInfo", "DEFAULT_CHAT_FRAME",
        "IsControlKeyDown", "IsShiftKeyDown", "UnitAffectingCombat" }
    local saved = {}
    for _, k in ipairs(names) do saved[k] = rawget(env, k) end
    rawset(env, "UnitAffectingCombat", function() return false end)
    local oldIs = ns.Secret.IsSecret
    rawset(env, "issecretvalue", function(v) return v == SECRET end)
    ns.Secret.IsSecret = env.issecretvalue
    rawset(env, "AbbreviateNumbers", function(v) return v == SECRET and SECRET or tostring(v) end)
    rawset(env, "AbbreviateLargeNumbers", env.AbbreviateNumbers)
    local ctrl, shift = false, false
    rawset(env, "IsControlKeyDown", function() return ctrl end)
    rawset(env, "IsShiftKeyDown", function() return shift end)
    local chat, sent = {}, {}
    rawset(env, "DEFAULT_CHAT_FRAME", { AddMessage = function(_, t) chat[#chat + 1] = t end })
    rawset(env, "C_ChatInfo", setmetatable({ SendChatMessage = function(t, ch) sent[#sent + 1] = ch .. ":" .. t end },
        { __index = saved.C_ChatInfo }))
    rawset(env, "C_DeathRecap", { GetRecapEvents = function(id)
        assert(id == 7, "recap id"); return { { spellName = "Fireball", amount = 5000, currentHP = 0 }, { spellName = SECRET, amount = SECRET } }
    end })
    local secretMode, secretAll, resets, count = false, false, 0, 12
    local function src(i)
        if secretMode then
            if secretAll then -- WoW Forever 1.60: class, spec icon and "is me" are secret as well
                return { name = SECRET, sourceGUID = SECRET, totalAmount = SECRET, amountPerSecond = SECRET, classFilename = SECRET,
                    specIconID = SECRET, isLocalPlayer = SECRET, deathRecapID = SECRET }
            end
            return { name = SECRET, sourceGUID = SECRET, totalAmount = SECRET, amountPerSecond = SECRET, classFilename = "MAGE",
                specIconID = 135932, isLocalPlayer = i == count, deathRecapID = 0 }
        end
        return { name = "P" .. i, sourceGUID = "Player-1-" .. i, totalAmount = 1000 / i, amountPerSecond = 100 / i,
            classFilename = "WARRIOR", specIconID = 0, isLocalPlayer = i == count, deathRecapID = 7 }
    end
    local function sources(t)
        if t == 10 then return { { name = "Boss", sourceGUID = "Creature-1", sourceCreatureID = 9, totalAmount = 1 } } end
        local out = {}
        for i = 1, count do out[i] = src(i) end
        return out
    end
    rawset(env, "C_DamageMeter", {
        GetCombatSessionFromType = function(_, t)
            assert(type(t) == "number", "meter type")
            return { combatSources = sources(t), maxAmount = secretMode and SECRET or 1000 }
        end,
        GetCombatSessionFromID = function(_, t) return { combatSources = sources(t), maxAmount = 1000 } end,
        GetCombatSessionSourceFromType = function(_, t, guid)
            assert(not secretMode and type(guid) == "string", "breakdown asked with a secret GUID")
            if t == 10 then
                return { combatSpells = { { spellID = 1, totalAmount = 300, combatSpellDetails = { unitName = "P2" } },
                    { spellID = 2, totalAmount = 200, combatSpellDetails = { unitName = "P3" } } }, maxAmount = 300 }
            end
            return { combatSpells = { { spellID = 133, totalAmount = guid == "Player-1-2" and 600 or 400, amountPerSecond = 60 } },
                maxAmount = 600 }
        end,
        GetAvailableCombatSessions = function() return { { sessionID = 4, name = "Boss", durationSeconds = 95 },
            { sessionID = 5, name = "", durationSeconds = 30 } } end,
        GetSessionDurationSeconds = function() return 75 end,
        ResetAllCombatSessions = function() resets = resets + 1 end,
    })
    local db = DM.db
    local keep = { db.engine, db.meter.windows }
    db.engine, db.meter.windows, db.meter.rows = "vortex", 3, 8
    DM:SetupMeter()
    local w = DM.meterWindows[1]
    assert(w and w:IsShown() and DM.meterWindows[3]:IsShown(), "meter windows not shown")
    assert(w.rows[8]:IsShown() and not (w.rows[9] and w.rows[9]:IsShown()), "rows")
    -- pin yourself: you are 12th of 12, so the last row is you with your real rank
    assert(w.rows[8].src.isLocalPlayer and w.rows[8].rankShown == 12, "pinned self")
    db.meter.pinSelf = false; DM:RefreshMeter()
    assert(not w.rows[8].src.isLocalPlayer, "pin off")
    db.meter.pinSelf = true
    assert(DM.Clock(75) == "1:15" and DM.Clock(SECRET) == nil, "clock")
    -- breakdown, targets, compare (out of combat)
    DM:RowClick(w, w.rows[2], "LeftButton")
    assert(w.view and w.view.kind == "spells" and w.view.name == "P2" and w.rows[1]:IsShown() and not w.rows[2]:IsShown(), "spells")
    DM:RowTooltip(w, w.rows[1])
    DM:RowClick(w, w.rows[1], "RightButton")
    assert(not w.view, "back")
    shift = true; DM:RowClick(w, w.rows[2], "LeftButton"); shift = false
    assert(w.view and w.view.kind == "targets" and rawget(w.rows[1].name, "__text") == "Boss", "targets")
    local t = DM.Targets(DM.db.meter.win1, "P2")
    assert(#t == 1 and t[1].amount == 300, "per-target total")
    DM:RowClick(w, w.rows[1], "RightButton")
    ctrl = true; DM:RowClick(w, w.rows[2], "LeftButton"); DM:RowClick(w, w.rows[3], "LeftButton"); ctrl = false
    assert(w.view and w.view.kind == "compare" and w.view.otherName == "P3", "compare")
    DM:RowClick(w, w.rows[1], "RightButton")
    -- graph, report, death recap, tooltips
    w.view = { kind = "graph" }; DM:RefreshMeter()
    assert(w.bars[2] and w.bars[2]:IsShown(), "graph columns")
    w.view = nil
    local series = DM.FightSeries(0, 12)
    assert(#series == 2 and series[1].amount > 0 and series[2].name ~= "", "fight series")
    DM:Report(w, "SELF")
    assert(#chat == 1 + db.meter.reportLines and chat[2]:find("P1"), "report to own chat")
    DM:Report(w, "GUILD")
    assert(#sent >= 2 and sent[1]:find("^GUILD:"), "report to guild")
    local recap = DM.RecapLines(7, 5)
    assert(#recap == 2 and recap[1].name == "Fireball" and recap[2].name == "?", "recap skips secret fields")
    db.meter.win1.type = 9; DM:RefreshMeter(); DM:RowTooltip(w, w.rows[1]); db.meter.win1.type = 0
    DM:RowTooltip(w, w.rows[1])
    -- in combat: every value is secret; painting only passes them on; detail views refuse
    secretMode = true
    for _, fmt in ipairs(DM.FORMATS) do db.meter.valueFormat = fmt; DM:RefreshMeter() end
    for _, c in ipairs({ "class", "accent", "custom" }) do db.meter.barColor = c; DM:RefreshMeter() end
    db.meter.nameClassColor, db.meter.valueClassColor = true, true
    for id = 0, 10 do db.meter.win1.type = id; DM:RefreshMeter() end
    db.meter.win1.type = 0; DM:RefreshMeter()
    DM:RowClick(w, w.rows[1], "LeftButton")
    assert(not w.view, "a secret GUID opened a breakdown")
    DM:RowTooltip(w, w.rows[1])
    assert(DM.ReportLines(w, 5) == nil, "report with secret values")
    -- Forever bug report (Meter.lua:462): a secret spec icon goes to the texture untouched, a secret "is me" is not me
    secretAll = true
    local gotTex
    local icon = w.rows[1].icon
    local keepSet = rawget(icon, "SetTexture")
    rawset(icon, "SetTexture", function(_, t) gotTex = t end)
    db.meter.specIcon, db.meter.filter = true, "all"
    DM:RefreshMeter()
    rawset(icon, "SetTexture", keepSet)
    assert(gotTex == SECRET, "a secret spec icon must reach the texture")
    assert(DM.IsMine(w.rows[1].src) == false and DM.RoleOfIcon(SECRET) == nil, "secret fields count as unknown")
    db.meter.filter = "DAMAGER"; DM:RefreshMeter(); db.meter.filter = "all"
    secretAll = false
    secretMode = false
    -- an empty row has no name text: the tooltip still opens (Meter.lua:818, SetText(nil))
    local nameText = rawget(w.rows[1].name, "__text")
    rawset(w.rows[1].name, "__text", nil)
    local keepGet = rawget(w.rows[1].name, "GetText")
    rawset(w.rows[1].name, "GetText", function() return nil end)
    local tipText = "unset"
    local keepTip = rawget(env.GameTooltip, "SetText")
    rawset(env.GameTooltip, "SetText", function(_, t) tipText = t end)
    local keepSpell = w.rows[1].spellID; w.rows[1].spellID = nil
    DM:RowTooltip(w, w.rows[1])
    rawset(env.GameTooltip, "SetText", keepTip); rawset(w.rows[1].name, "GetText", keepGet)
    rawset(w.rows[1].name, "__text", nameText); w.rows[1].spellID = keepSpell
    assert(tipText == " ", "a row without a name must not hand nil to the tooltip")
    db.meter.win1.type, db.meter.valueFormat, db.meter.barColor = 0, "both", "class"
    db.meter.nameClassColor, db.meter.valueClassColor = false, false
    -- extras: item level (cached by plain GUID, yours always), offsets, icon border, header colours, big timer
    local inspectedUnits = {}
    local keepIl = { rawget(env, "GetAverageItemLevel"), rawget(env, "NotifyInspect"), rawget(env, "CanInspect"),
        rawget(env, "GetNumGroupMembers"), rawget(env, "UnitGUID"), rawget(env, "UnitIsPlayer"), rawget(env, "IsInRaid"), rawget(env, "InspectFrame") }
    rawset(env, "IsInRaid", function() return false end)
    rawset(env, "InspectFrame", { IsShown = function() return false end })
    rawset(env, "GetAverageItemLevel", function() return 650, 648.6 end)
    rawset(env, "NotifyInspect", function(u) inspectedUnits[#inspectedUnits + 1] = u end)
    rawset(env, "CanInspect", function() return true end)
    rawset(env, "GetNumGroupMembers", function() return 3 end)
    rawset(env, "UnitGUID", function(u) return u == "party1" and "Player-1-2" or u == "party2" and "Player-1-3" or "Player-1-12" end)
    rawset(env, "UnitIsPlayer", function() return true end)
    for k in pairs(DM.ilvlCache) do DM.ilvlCache[k] = nil end -- earlier tests inspected someone
    DM:ScanItemLevels()
    DM.InspectStep(); DM.InspectStep()
    assert(inspectedUnits[1] == "party1" and inspectedUnits[2] == "party2", "inspect queue " .. table.concat(inspectedUnits, ","))
    local keepPD = rawget(env, "C_PaperDollInfo")
    rawset(env, "C_PaperDollInfo", { GetInspectItemLevel = function(u) return u == "party1" and 639.7 or 0 end })
    DM.OnInspectReady(nil, nil, "Player-1-2"); DM.OnInspectReady(nil, nil, "Player-1-3")
    rawset(env, "C_PaperDollInfo", keepPD)
    db.meter.ilvl = "name"; DM:RefreshMeter()
    assert(rawget(w.rows[8].ilvl, "__text") == "648", "your item level on your row")
    assert(rawget(w.rows[2].ilvl, "__text") == "639" and rawget(w.rows[3].ilvl, "__text") == "", "inspected item levels")
    db.meter.nameX, db.meter.valueY, db.meter.iconBorder = 6, 2, "class"; DM:RefreshMeter()
    for _, hc in ipairs({ "theme", "class", "custom", "none" }) do db.meter.headerColor = hc; DM:RefreshMeter() end
    db.meter.bigTimer.enabled, db.meter.bigTimer.combatOnly = true, false; DM:RefreshMeter()
    local bt = DM.bigTimerFrame
    assert(bt and bt:IsShown() and rawget(bt.text, "__text") == "1:15", "big timer")
    secretMode = true; DM:RefreshMeter(); secretMode = false -- secret GUIDs: no item level lookup, no error
    db.meter.bigTimer.enabled, db.meter.ilvl, db.meter.nameX, db.meter.valueY = false, "name", 0, 0
    db.meter.iconBorder, db.meter.headerColor = "none", "theme"
    DM:RefreshMeter()
    assert(not bt:IsShown(), "big timer off")
    rawset(env, "GetAverageItemLevel", keepIl[1]); rawset(env, "NotifyInspect", keepIl[2]); rawset(env, "CanInspect", keepIl[3])
    rawset(env, "GetNumGroupMembers", keepIl[4]); rawset(env, "UnitGUID", keepIl[5]); rawset(env, "UnitIsPlayer", keepIl[6])
    rawset(env, "IsInRaid", keepIl[7]); rawset(env, "InspectFrame", keepIl[8])
    -- role filter: no sample spec maps to a role, so a filter leaves the window empty
    db.meter.filter = "HEALER"; DM:RefreshMeter()
    assert(not w.rows[1]:IsShown() and w.empty:IsShown(), "role filter")
    db.meter.filter = "all"
    -- presets, lock, keys, live settings, preview
    DM:ApplyPreset("raid")
    assert(db.meter.windows == 3 and db.meter.win2.type == 3 and db.meter.win3.type == 9, "raid preset")
    db.meter.lock = true; DM:RefreshMeter(); db.meter.lock = false
    db.meter.toggleKey, db.meter.resetKey = "ctrl-shift-d", "ctrl-shift-r"; DM:RefreshMeter()
    DM:ToggleShown(); assert(not w:IsShown(), "toggle key hides"); DM:ToggleShown(); assert(w:IsShown(), "toggle back")
    db.meter.toggleKey, db.meter.resetKey = "", ""
    db.meter.windows, db.meter.rows = 1, 2
    DM:Refresh()
    assert(not DM.meterWindows[2]:IsShown() and not w.rows[3]:IsShown(), "live window/row count")
    local pw, paint = DM:BuildPreview(env.CreateFrame("Frame"))
    paint()
    local list = pw.windows[1].rows
    assert(list[2] and list[2]:IsShown() and not (list[3] and list[3]:IsShown()), "the sample is as long as the window")
    db.meter.windows, db.meter.rows = 3, 9
    db.meter.win2.type = 5
    paint()
    assert(#pw.windows == 3 and list[9]:IsShown() and pw.windows[3]:IsShown(), "every window has a sample")
    db.meter.windows, db.meter.rows = 1, 2
    paint()
    assert(not pw.windows[2]:IsShown() and not list[9]:IsShown(), "windows and rows go again")
    DM:ResetData()
    assert(resets == 1, "reset")
    db.engine = "blizzard"; DM:Refresh()
    assert(not w:IsShown(), "blizzard engine still shows Vortex windows")
    db.engine = "vortex"; DM:Refresh()
    assert(w:IsShown(), "vortex engine back")
    DM:StopMeter()
    assert(not w:IsShown(), "stop")
    db.engine, db.meter.windows, db.meter.rows = keep[1], keep[2], 8
    DM:ApplyPreset("solo")
    DM:Refresh()
    for _, k in ipairs(names) do rawset(env, k, saved[k]) end
    ns.Secret.IsSecret = oldIs
end)

-- VUI_DEPTH_OUT=<file>: settings each page has now, one "page count" line each (the gap matrix NOW column uses it)
if os.getenv("VUI_DEPTH_OUT") and ns.Config then
    local out = assert(io.open(os.getenv("VUI_DEPTH_OUT"), "w"))
    local keys = {}
    for _, m in ipairs(ns.moduleList or {}) do if not m.hidden then keys[#keys + 1] = m.key end end
    for key in pairs(ns.Config.builders or {}) do if not ns.modules[key] then keys[#keys + 1] = key end end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local ok, now = pcall(ns.Config.Depth, ns.Config, key)
        out:write(key, " ", tostring(ok and now or 0), "\n")
    end
    out:close()
end

-- VUI_VISIBLE_OUT=<file>: every row this client shows (features applied), "page<TAB>label<TAB>desc<TAB>key"; the
-- Forever audit reads it (what Forever lacks must not be offered there)
if os.getenv("VUI_VISIBLE_OUT") and ns.Config then
    local out = assert(io.open(os.getenv("VUI_VISIBLE_OUT"), "w"))
    local function txt(v) return tostring(type(v) == "string" and (ns.L[v] or v) or "") end
    local function walk(page, list)
        for _, item in ipairs(ns:FilterSchema(list or {})) do
            if item.label or item.text then
                out:write(page, "\t", txt(item.label or item.text), "\t", txt(item.desc), "\t", tostring(item.key or item.type), "\n")
            end
            if type(item.cog) == "table" then walk(page, item.cog) end
            if type(item.values) == "table" then
                for _, v in ipairs(item.values) do
                    if type(v) == "table" then out:write(page, "\t  = ", txt(v.label), "\t\t", tostring(item.key), "\n") end
                end
            end
        end
    end
    for _, g in ipairs(ns.Config:Groups()) do
        for _, key in ipairs(g.entries) do
            local ok, schema = pcall(ns.Config.SchemaOf, ns.Config, key)
            if ok and type(schema) == "table" then walk(key, schema) end
        end
    end
    out:close()
end
-- VUI_LABELS_OUT=<file>: every counted row as "page<TAB>header<TAB>label<TAB>key" (the gap-matrix audit reads it)
if os.getenv("VUI_LABELS_OUT") and ns.Config then
    local out = assert(io.open(os.getenv("VUI_LABELS_OUT"), "w"))
    local COUNTED = { toggle = 1, range = 1, select = 1, font = 1, texture = 1, sound = 1, style = 1, color = 1, input = 1,
        colors = 1, custom = 1, button = 1 }
    local function txt(v) return tostring(type(v) == "string" and (ns.L[v] or v) or "") end
    local pages = {}
    for _, m in ipairs(ns.moduleList or {}) do if not m.hidden then pages[m.key] = true end end
    for key in pairs(ns.Config.builders or {}) do pages[key] = true end
    for key in pairs(pages) do
        local ok, schema = pcall(ns.Config.SchemaOf, ns.Config, key)
        local head = ""
        local function walk(list, parent)
            for _, item in ipairs(type(list) == "table" and list or {}) do
                if item.type == "header" or item.type == "tab" then head = txt(item.label) end
                if COUNTED[item.type] then
                    local keyText = item.key or table.concat(item.keys or {}, ",")
                    out:write(key, "\t", head, "\t", parent and (parent .. " > ") or "", txt(item.label), "\t",
                        item.type, ":", tostring(keyText), "\n")
                end
                walk(item.cog, txt(item.label))
            end
        end
        if ok then walk(type(schema) == "function" and schema() or schema) end
    end
    out:close()
end

print(("smoke: %d files loaded, %d modules, %d errors"):format(loaded, #(ns.moduleList or {}), #errors))
for _, e in ipairs(errors) do print("  " .. e) end
os.exit(#errors == 0 and 0 or 1)
