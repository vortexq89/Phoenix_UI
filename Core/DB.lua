local _, ns = ...

--[[ ns.DB — sole owner of SavedVariables (docs/ARCHITECTURE.md §5).
    PhoenixUIDB = { schema, profiles = { [name] = { modules = { [key] = {...} } } },
                    profileKeys = { [char] = name }, specProfiles = { [char] = { enabled, [specIndex] = name } },
                    global = { modules = { [key] = {...} }, layouts = {}, ui = {} } }
    Defaults are merged in on load and stripped at logout, so only user changes are saved. ]]
local DB = {}
ns.DB = DB
local U = ns.Util

local DEFAULT_PROFILE = "Default"

-- T2-8 shared modules (EllesmereUI profile mirror groups): a module marked "same in every profile" keeps one set of
-- settings in global.shared[key], read by every profile; the profiles' own copies stay untouched underneath and
-- come back when the module is unshared.
local function sharedOf(self) return type(self.sv.global.shared) == "table" and self.sv.global.shared or nil end

--[[ T2-8 settings per specialization, inside one profile. A module marked in profile.specModules works on a copy of its
    settings (m.db); the profile's own table underneath stays as it was when the module was marked. Whatever differs is
    kept for the specialization that was on, as steps (U.Diff): profile.specs[specID][key]. So every change made while
    playing a specialization belongs to it, without a mode to turn on, and what no specialization changed stays common.
    profile.specKept[key] holds both when a module is unmarked, so marking it again brings every specialization back. ]]
local bases = {} -- key -> the profile's own table under a marked module, defaults merged in
local function specOwn(self, key)
    local t = self.profile and self.profile.specModules
    return type(t) == "table" and t[key] == true
end
-- The specialization the player is in, nil while the game does not say (first moments of a login, no choice yet).
function DB:CurrentSpec()
    local SI = C_SpecializationInfo
    if not (ns:Supports("specSelection") and SI and SI.GetSpecialization) then return nil end
    local index = SI.GetSpecialization()
    if not index or index < 1 then return nil end
    local id, name = SI.GetSpecializationInfo(index)
    if id and id > 0 then return id, name end
end
local function readSpec(self)
    local t = self:GetSpecProfiles()
    t.current = self:CurrentSpec() or t.current
    self.spec = t.current or 0
end
local function specSteps(self, key, spec)
    local all = self.profile.specs
    local mine = type(all) == "table" and all[spec or self.spec]
    return type(mine) == "table" and type(mine[key]) == "table" and mine[key] or {}
end
local function setSteps(self, key, steps, spec)
    spec = spec or self.spec
    local all = type(self.profile.specs) == "table" and self.profile.specs or {}
    self.profile.specs = all
    all[spec] = type(all[spec]) == "table" and all[spec] or {}
    all[spec][key] = steps and #steps > 0 and steps or nil
    if next(all[spec]) == nil then all[spec] = nil end
end

local function bindModule(self, m)
    local profile, global = self.profile, self.sv.global
    profile.modules = profile.modules or {}
    global.modules = global.modules or {}
    local key = m.key
    local shared = sharedOf(self)
    if shared and type(shared[key]) == "table" then
        shared[key] = U.MergeDefaults(shared[key], m.defaults)
        m.db = shared[key]
    else
        profile.modules[key] = U.MergeDefaults(type(profile.modules[key]) == "table" and profile.modules[key] or {}, m.defaults)
        m.db = profile.modules[key]
        bases[key] = nil
        if specOwn(self, key) then
            bases[key] = m.db
            m.db = U.MergeDefaults(U.Patch(U.DeepCopy(m.db), specSteps(self, key)), m.defaults)
        end
    end
    if m.globalDefaults then
        global.modules[key] = U.MergeDefaults(type(global.modules[key]) == "table" and global.modules[key] or {}, m.globalDefaults)
        m.global = global.modules[key]
    end
end

local function bindModules(self)
    for _, m in ipairs(ns.moduleList) do bindModule(self, m) end
end

-- A module created after login (a load-on-demand or third-party plugin, Core/API.lua) joins the active profile.
function DB:BindModule(m)
    if self.profile then bindModule(self, m) return true end
    return false
end

local function stripModules(self)
    if not self.profile then return end
    local shared = sharedOf(self)
    for _, m in ipairs(ns.moduleList) do
        if bases[m.key] then setSteps(self, m.key, U.Diff(bases[m.key], m.db)); bases[m.key] = nil end
        U.StripDefaults(self.profile.modules[m.key], m.defaults)
        if shared and shared[m.key] then U.StripDefaults(shared[m.key], m.defaults) end
        if m.globalDefaults then U.StripDefaults(self.sv.global.modules[m.key], m.globalDefaults) end
    end
end

-- The active profile as it would be saved now. The live settings are not touched: stripping them in place would empty
-- tables that the theme and the modules hold on to.
local function savedCopy(self)
    for key, base in pairs(bases) do setSteps(self, key, U.Diff(base, ns.modules[key].db)) end
    local copy = U.DeepCopy(self.profile)
    copy.modules = copy.modules or {}
    for _, m in ipairs(ns.moduleList) do U.StripDefaults(copy.modules[m.key], m.defaults) end
    return copy
end

function DB:Init()
    -- fresh: no Phoenix settings at all before this login (first install); the style picker offers itself once
    self.fresh = type(PhoenixUIDB) ~= "table" or next(PhoenixUIDB) == nil
    if type(PhoenixUIDB) ~= "table" then PhoenixUIDB = {} end
    local sv = PhoenixUIDB
    sv.profiles = type(sv.profiles) == "table" and sv.profiles or {}
    sv.profileKeys = type(sv.profileKeys) == "table" and sv.profileKeys or {}
    sv.specProfiles = type(sv.specProfiles) == "table" and sv.specProfiles or {}
    sv.global = type(sv.global) == "table" and sv.global or {}
    sv.global.layouts = type(sv.global.layouts) == "table" and sv.global.layouts or {}
    sv.global.ui = type(sv.global.ui) == "table" and sv.global.ui or {}
    sv.schema = tonumber(sv.schema) or 0
    self.sv = sv
    self.charKey = U.PlayerKey()

    ns.Migrations:Run(sv)

    local name = sv.profileKeys[self.charKey]
    if type(name) ~= "string" or type(sv.profiles[name]) ~= "table" then name = DEFAULT_PROFILE end
    self:Load(name)
    -- last of all logout handlers: anything that reads settings at logout still sees the defaults
    ns.Events:Finally("PLAYER_LOGOUT", function() stripModules(self) end)
end

function DB:Load(name)
    self.sv.profiles[name] = type(self.sv.profiles[name]) == "table" and self.sv.profiles[name] or {}
    self.profile, self.profileName = self.sv.profiles[name], name
    self.sv.profileKeys[self.charKey] = name
    readSpec(self)
    bindModules(self)
end

function DB:GetProfileName() return self.profileName end

function DB:GetProfiles()
    local list = {}
    for name in pairs(self.sv.profiles) do list[#list + 1] = name end
    table.sort(list)
    return list
end

-- Switch the character to another (possibly new) profile and let every module react.
function DB:SetProfile(name)
    if name == self.profileName then return end
    ns.Combat:Run("db.profile", function()
        stripModules(self)
        self:Load(name)
        ns:ReloadModules()
        ns.Events:Fire("PUI_PROFILE_CHANGED", name)
    end)
end

function DB:NewProfile(name, copyFrom)
    if type(name) ~= "string" or name == "" or self.sv.profiles[name] then return false end
    local src = copyFrom and self.sv.profiles[copyFrom]
    if src then
        self.sv.profiles[name] = copyFrom == self.profileName and savedCopy(self) or U.DeepCopy(src)
    else
        self.sv.profiles[name] = {}
    end
    return true
end

function DB:DeleteProfile(name)
    if name == self.profileName or not self.sv.profiles[name] then return false end
    self.sv.profiles[name] = nil
    for char, p in pairs(self.sv.profileKeys) do
        if p == name then self.sv.profileKeys[char] = nil end
    end
    return true
end

function DB:RenameProfile(old, new)
    if type(new) ~= "string" or new == "" or self.sv.profiles[new] or not self.sv.profiles[old] then return false end
    self.sv.profiles[new], self.sv.profiles[old] = self.sv.profiles[old], nil
    for char, p in pairs(self.sv.profileKeys) do
        if p == old then self.sv.profileKeys[char] = new end
    end
    if self.profileName == old then self.profileName = new end
    ns.Events:Fire("PUI_PROFILE_CHANGED", self.profileName)
    return true
end

function DB:ResetProfile()
    ns.Combat:Run("db.reset", function()
        wipe(self.profile)
        bindModules(self)
        ns:ReloadModules()
        ns.Events:Fire("PUI_PROFILE_CHANGED", self.profileName)
    end)
end

-- Returns a stripped deep copy of the active profile (for export), shared modules' settings included.
function DB:SnapshotProfile()
    local copy = savedCopy(self)
    -- as this specialization has them: whoever reads the copy sees the settings in use
    copy.specModules, copy.specs, copy.specKept = nil, nil, nil
    local shared = sharedOf(self) or {}
    for _, m in ipairs(ns.moduleList) do
        if bases[m.key] or shared[m.key] then
            copy.modules[m.key] = U.DeepCopy(m.db)
            U.StripDefaults(copy.modules[m.key], m.defaults)
        end
    end
    -- shared settings of a module that is not loaded
    for key, t in pairs(shared) do if not ns.modules[key] then copy.modules[key] = U.DeepCopy(t) end end
    return copy
end

function DB:IsShared(key) local s = sharedOf(self); return s ~= nil and type(s[key]) == "table" end

-- Shares a module's settings across every profile (on: from the active profile's) or gives each profile its own
-- again (off: the active profile takes the shared settings; the others keep their own from before).
function DB:SetShared(key, on)
    local m = ns.modules[key]
    if not m or not self.profile or (on and true or false) == self:IsShared(key) then return false end
    if on then self:SetSpecOwn(key, false) end -- one set for every profile, or one for each specialization
    ns.Combat:Run("db.share." .. key, function()
        stripModules(self)
        self.sv.global.shared = sharedOf(self) or {}
        local shared = self.sv.global.shared
        if on then
            shared[key] = U.DeepCopy(self.profile.modules[key] or {})
        else
            self.profile.modules[key] = shared[key]
            shared[key] = nil
        end
        bindModules(self)
        ns:ReloadModules()
        ns.Events:Fire("PUI_PROFILE_CHANGED", self.profileName)
    end)
    return true
end

function DB:IsSpecOwn(key) return specOwn(self, key) and not self:IsShared(key) end

-- Marks a module so that each specialization keeps its own settings for it (on), or gives it one set again (off: the
-- settings in use now). Either way nothing on screen changes for the specialization being played.
function DB:SetSpecOwn(key, on)
    local m = ns.modules[key]
    if not m or not self.profile or (on and true or false) == specOwn(self, key) then return false end
    if on and self:IsShared(key) then self:SetShared(key, false) end
    ns.Combat:Run("db.spec." .. key, function()
        local p = self.profile
        stripModules(self)
        p.specModules = type(p.specModules) == "table" and p.specModules or {}
        p.specKept = type(p.specKept) == "table" and p.specKept or {}
        local now = U.MergeDefaults(U.DeepCopy(on and p.modules[key] or m.db or {}), m.defaults)
        if on then
            p.specModules[key] = true
            local kept = p.specKept[key]
            if kept then -- marked before: the other specializations get their settings back
                p.modules[key] = kept.base
                for spec, steps in pairs(kept.steps) do setSteps(self, key, steps, spec) end
                setSteps(self, key, U.Diff(U.MergeDefaults(U.DeepCopy(kept.base), m.defaults), now))
                p.specKept[key] = nil
            end
        else
            local steps = {}
            for spec, t in pairs(p.specs or {}) do steps[spec] = t[key] end
            p.specKept[key] = { base = p.modules[key] or {}, steps = steps }
            for spec in pairs(steps) do setSteps(self, key, nil, spec) end
            p.specModules[key] = nil
            p.modules[key] = now
        end
        bindModules(self)
        ns:ReloadModules()
        ns.Events:Fire("PUI_PROFILE_CHANGED", self.profileName)
    end)
    return true
end

-- Gives every specialization the settings this one has now, for one marked module (nil: for all of them).
function DB:SpecToAll(key)
    if not self.profile then return false end
    for _, m in ipairs(ns.moduleList) do
        if bases[m.key] and (key == nil or key == m.key) then
            bases[m.key] = U.DeepCopy(m.db)
            self.profile.modules[m.key] = bases[m.key]
            for _, mine in pairs(self.profile.specs or {}) do mine[m.key] = nil end
        end
    end
    ns.Events:Fire("PUI_PROFILE_CHANGED", self.profileName)
    return true
end

-- A top-level value this specialization has of its own for a module that is not loaded yet (Core/Plugins.lua).
function DB:SpecValue(key, name)
    if not specOwn(self, key) then return nil end
    for _, s in ipairs(specSteps(self, key)) do
        if type(s.path) == "table" and #s.path == 1 and s.path[1] == name then return s.v end
    end
end

-- How many settings a specialization has of its own, over the marked modules.
function DB:SpecCount(spec)
    local n = 0
    for _, m in ipairs(ns.moduleList) do
        if self:IsSpecOwn(m.key) then
            n = n + (spec == self.spec and bases[m.key] and #U.Diff(bases[m.key], m.db) or #specSteps(self, m.key, spec))
        end
    end
    return n
end

-- The player changed specialization: keep what the last one had, bring up what this one has.
function DB:ApplySpec()
    local id = self:CurrentSpec()
    if not id or not self.profile or id == self.spec then return false end
    local own = next(type(self.profile.specModules) == "table" and self.profile.specModules or {}) ~= nil
    ns.Combat:Run("db.spec", function()
        if own then stripModules(self) end
        readSpec(self)
        if not own then return end
        bindModules(self)
        ns:ReloadModules()
        ns.Events:Fire("PUI_PROFILE_CHANGED", self.profileName)
    end)
    return own
end

-- Replaces the given modules' settings in the active profile ({ [key] = savedTable }) and reloads them.
function DB:ReplaceModules(map)
    ns.Combat:Run("db.merge", function()
        stripModules(self)
        local shared = sharedOf(self)
        for key, values in pairs(map) do
            local m = ns.modules[key]
            if shared and shared[key] then
                shared[key] = U.DeepCopy(values)
            elseif m and specOwn(self, key) then
                local base = U.MergeDefaults(U.DeepCopy(self.profile.modules[key] or {}), m.defaults)
                setSteps(self, key, U.Diff(base, U.MergeDefaults(U.DeepCopy(values), m.defaults)))
            else
                self.profile.modules[key] = U.DeepCopy(values)
            end
        end
        bindModules(self)
        ns:ReloadModules()
        ns.Events:Fire("PUI_PROFILE_CHANGED", self.profileName)
    end)
end

-- Characters that have used Phoenix on this account and the profile each loads ({ { key, profile }, ... }).
function DB:GetCharacters()
    local list = {}
    for char, name in pairs(self.sv.profileKeys) do list[#list + 1] = { key = char, profile = name } end
    table.sort(list, function(a, b) return a.key < b.key end)
    return list
end

-- Which profile a character loads next login (this character switches now).
function DB:SetCharacterProfile(char, name)
    if type(name) ~= "string" or type(self.sv.profiles[name]) ~= "table" then return false end
    if char == self.charKey then self:SetProfile(name) else self.sv.profileKeys[char] = name end
    return true
end

function DB:ImportProfile(name, data)
    self.sv.profiles[name] = data
    self:SetProfile(name)
end

-- The single write path for settings. Fires live updates.
function DB:Set(module, path, value)
    assert(not issecretvalue(value), "Phoenix_UI: secret values cannot be saved")
    U.SetPath(module.db, path, value)
    if module.OnSettingChanged then ns.SafeCall(module.OnSettingChanged, module, path, value) end
    ns.Events:Fire("PUI_SETTING_CHANGED", module.key, path, value)
end

function DB:Get(module, path)
    return U.GetPath(module.db, path)
end

-- Per-specialisation automatic profiles.
function DB:GetSpecProfiles()
    local t = self.sv.specProfiles[self.charKey]
    if type(t) ~= "table" then t = { enabled = false }; self.sv.specProfiles[self.charKey] = t end
    return t
end

--[[ Profiles per place (EllesmereUI's conditional overrides): open world, dungeons, raids, arenas, battlegrounds,
    stored with the spec profiles (t.context = { enabled, world, party, raid, arena, pvp, base }). A place profile
    wins over the spec one; leaving for a place without one brings back the profile from before (base).
    SetProfile waits for the end of combat by itself (ns.Combat:Run). ]]
DB.CONTEXTS = { "world", "party", "raid", "arena", "pvp" }
function DB:CurrentContext()
    local _, kind = IsInInstance()
    if kind == "scenario" then return "party" end
    if kind == "party" or kind == "raid" or kind == "arena" or kind == "pvp" then return kind end
    return "world"
end
function DB:GetContextProfiles()
    local t = self:GetSpecProfiles()
    if type(t.context) ~= "table" then t.context = { enabled = false } end
    return t.context
end
local function specProfile(t)
    if not t.enabled then return nil end
    local SI = C_SpecializationInfo
    local spec = SI and SI.GetSpecialization and SI.GetSpecialization()
    return spec and t[spec]
end
function DB:ApplyAutoProfile()
    local t = self:GetSpecProfiles()
    local c = self:GetContextProfiles()
    local name = c.enabled and c[self:CurrentContext()] or nil
    if type(name) == "string" and self.sv.profiles[name] then
        if c.base == nil and name ~= self.profileName then c.base = self.profileName end
    else
        name = specProfile(t)
        if not (type(name) == "string" and self.sv.profiles[name]) then name, c.base = c.base, nil end
    end
    if type(name) == "string" and self.sv.profiles[name] then self:SetProfile(name); return name end
end
local function auto() DB:ApplyAutoProfile(); DB:ApplySpec() end
ns.Events:On("ACTIVE_PLAYER_SPECIALIZATION_CHANGED", DB, auto)
ns.Events:On("PLAYER_ENTERING_WORLD", DB, auto)
ns.Events:On("ZONE_CHANGED_NEW_AREA", DB, auto)
