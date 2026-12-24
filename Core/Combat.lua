local _, ns = ...

--[[ ns.Combat — combat-lockdown queue. Anything touching protected frames, CVars that the client
    rejects in combat, secure state drivers or Edit Mode goes through Run(). ]]
local C = {}
ns.Combat = C

local queue, order = {}, {}

-- Run fn now if allowed, otherwise once after combat. Same key = latest fn wins (de-duplicated).
function C:Run(key, fn, ...)
    if not InCombatLockdown() then
        return ns.SafeCall(fn, ...)
    end
    if not queue[key] then order[#order + 1] = key end
    queue[key] = { fn = fn, n = select("#", ...), ... }
    return false
end

ns.Events:On("PLAYER_REGEN_ENABLED", C, function()
    local keys = order
    order = {}
    for i = 1, #keys do
        local job = queue[keys[i]]
        queue[keys[i]] = nil
        if job then ns.SafeCall(job.fn, unpack(job, 1, job.n)) end
    end
    ns.Events:Fire("PUI_COMBAT_END")
end)

-- Keys still waiting for combat to end (developer diagnostics: leftovers out of combat are a bug).
function C:Pending()
    local out = {}
    for _, k in ipairs(order) do if queue[k] then out[#out + 1] = tostring(k) end end
    return out
end

-- Held CVars: a game setting Phoenix changes for a feature is first written down account-wide with the player's
-- own value (PhoenixUIDB.global.heldCVars), and Release puts that value back when the feature stops (6 Dec audit:
-- arena DR and nameplate context settings were never given back). Writes are deferred out of combat.
local function held()
    local sv = ns.DB and ns.DB.sv
    if not (sv and sv.global) then return nil end
    sv.global.heldCVars = type(sv.global.heldCVars) == "table" and sv.global.heldCVars or {}
    return sv.global.heldCVars
end
-- T2-15 clean restore: the value each game setting had before Phoenix first wrote it, kept account-wide
-- (PhoenixUIDB.global.cvarOriginal). Every Phoenix CVar write goes through C.SetCVar / C.SetCVarBitfield, so
-- General > Restore the game can put all of them back before Phoenix is removed.
local function originals()
    local sv = ns.DB and ns.DB.sv
    if not (sv and sv.global) then return nil end
    sv.global.cvarOriginal = type(sv.global.cvarOriginal) == "table" and sv.global.cvarOriginal or {}
    return sv.global.cvarOriginal
end
local function remember(name)
    local o, now = originals(), C_CVar.GetCVar(name)
    if o and now ~= nil and o[name] == nil then o[name] = now end
end
function C.SetCVar(name, value)
    remember(name)
    C:Run("cvar." .. name, C_CVar.SetCVar, name, tostring(value))
end
function C.SetCVarBitfield(name, index, on)
    remember(name)
    C:Run("cvar." .. name .. "." .. index, C_CVar.SetCVarBitfield, name, index, on and true or false)
end
-- Every game setting Phoenix changed, back to the value it had first (held ones too). Returns how many.
function C.RestoreCVars()
    local o, h, n = originals() or {}, held() or {}, 0
    for name, was in pairs(h) do if o[name] == nil then o[name] = was end end
    for name, was in pairs(o) do
        if C_CVar.GetCVar(name) ~= was then C:Run("cvar." .. name, C_CVar.SetCVar, name, was); n = n + 1 end
    end
    wipe(o); wipe(h)
    return n
end
function C.ChangedCVars()
    local o, n = originals() or {}, 0
    for name, was in pairs(o) do if C_CVar.GetCVar(name) ~= was then n = n + 1 end end
    return n
end

function C.HoldCVar(name, value)
    local h = held()
    local now = C_CVar.GetCVar(name)
    if now == nil then return end
    if h and h[name] == nil then h[name] = now end
    remember(name)
    if now ~= tostring(value) then C:Run("cvar." .. name, C_CVar.SetCVar, name, tostring(value)) end
end
function C.ReleaseCVar(name)
    local h = held()
    if not (h and h[name] ~= nil) then return end
    local was = h[name]
    h[name] = nil
    if C_CVar.GetCVar(name) ~= was then C:Run("cvar." .. name, C_CVar.SetCVar, name, was) end
end

-- The player changed a held setting himself: what he chose is what it is now.
function C.ForgetCVar(name)
    local h, o = held(), originals()
    if h then h[name] = nil end
    if o then o[name] = nil end
end

-- get/set pair for a CVar exposed as an option (writes are deferred out of combat).
-- kind: "bool" (default), "number" or "string" (the raw value, for CVars that hold a choice).
function C.CVarAccessors(name, kind)
    local numeric, text = kind == "number", kind == "string"
    local function get()
        if numeric then return tonumber((C_CVar.GetCVar(name))) end
        if text then return C_CVar.GetCVar(name) end
        return C_CVar.GetCVarBool(name)
    end
    local function set(_, value)
        local raw = (numeric or text) and tostring(value) or (value and "1" or "0")
        C.SetCVar(name, raw)
    end
    return get, set
end
