local _, ns = ...
local L, W = ns.L, ns.Widgets
local M = ns.modules.DamageMeter

--[[ What becomes of the recorded fights when you enter a new instance: they stay, the meter starts anew (the game's own setting,
    damageMeterResetOnNewInstance) or Phoenix asks. "New" for the question: another dungeon or raid than the last one, the same
    one after a finished run or half an hour after you left it, and every battleground and arena. Nothing is asked after a login or
    a reload, or while nothing is recorded. The last run is kept account-wide (global.run), so a reload outside does not forget it. ]]
local OWNER = {}
local CVAR = "damageMeterResetOnNewInstance"
local BREAK = 30 * 60
local RUNS = { party = true, raid = true, scenario = true, pvp = true, arena = true }
local ALWAYS_NEW = { pvp = true, arena = true }
local KEYSTONE, MYTHIC = 8, 23 -- (a started keystone is the same dungeon as before)

-- Which run this is, and its kind; nil outside.
local function place()
    local _, kind, difficulty, _, _, _, _, map = GetInstanceInfo()
    if not RUNS[kind] then return nil end
    return ("%s:%s:%s"):format(ns.Util.PlayerKey(), tostring(map), tostring(difficulty == KEYSTONE and MYTHIC or difficulty)), kind
end

-- Is a run at `key` a new one after `run` ({ key, left = when you went out, done })? (pure)
function M.IsNewRun(run, key, kind, now)
    if ALWAYS_NEW[kind] or type(run) ~= "table" or run.key ~= key or run.done then return true end
    return run.left ~= nil and now - run.left > BREAK
end

local function recorded()
    local list = C_DamageMeter and C_DamageMeter.GetAvailableCombatSessions and C_DamageMeter.GetAvailableCombatSessions()
    return type(list) == "table" and #list > 0
end

function M:AskNewRun()
    if not (self:IsEnabled() and place() and recorded()) then return nil end
    return W.Ask({ title = L.DM_NEW_TITLE, text = L.DM_NEW_QUESTION:format((GetInstanceInfo())), icon = "damagemeter",
        ok = L.DM_RESET, cancel = L.DM_NEW_KEEP, onOk = function() M:ResetData() end })
end

local function entered(_, _, login, reload)
    local g = M.global
    local key, kind = place()
    if not key then
        if type(g.run) == "table" and not g.run.left then g.run.left = time() end
        return
    end
    local new = not (login or reload) and M.IsNewRun(g.run, key, kind, time())
    g.run = { key = key, done = not new and type(g.run) == "table" and g.run.done or nil }
    if new then C_Timer.After(2, function() M:AskNewRun() end) end -- (after the loading screen)
end

local function finished() if type(M.global.run) == "table" then M.global.run.done = true end end

-- "keep", "reset" or "ask"
function M:NewRun()
    if self.db.meter.askNew then return "ask" end
    return C_CVar.GetCVarBool(CVAR) and "reset" or "keep"
end
function M:SetNewRun(value)
    ns.Combat.SetCVar(CVAR, value == "reset" and "1" or "0")
    ns.DB:Set(self, "meter.askNew", value == "ask")
end

local asking
function M:SetupNewRun(off)
    local want = not off and self:MeterAvailable() and self.db.meter.askNew or false
    if want == (asking or false) then return end
    asking = want
    if not want then ns.Events:OffAll(OWNER) return end
    ns.Events:On("PLAYER_ENTERING_WORLD", OWNER, entered)
    ns.Events:On("LFG_COMPLETION_REWARD", OWNER, finished)
    ns.Events:On("CHALLENGE_MODE_COMPLETED", OWNER, finished)
end
