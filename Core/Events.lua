local _, ns = ...

--[[ ns.Events — the only game-event dispatcher in Phoenix_UI.
    On(event, owner, fn)              fn(owner, event, ...)
    OnUnit(event, owner, fn, u1, u2)  unit-filtered (RegisterUnitEvent), one frame per owner and unit pair
    Off(event, owner) / OffAll(owner)
    Listen(msg, owner, fn) / Fire(msg, ...)   internal PUI_* messages: fn(owner, msg, ...) ]]
local E = {}
ns.Events = E

local frame = CreateFrame("Frame")
local handlers = {}      -- event -> { [owner] = fn }
local unitFrames = {}    -- owner -> { [unitKey] = frame }, frame.handlers[event] = fn
local listeners = {}     -- message -> { [owner] = fn }
local safecall = ns.SafeCall

-- Midnight: registering the combat log errors for addons (Patch 12.0.0 API changes).
local function assertAllowed(event)
    assert(not event:find("^COMBAT_LOG_EVENT"), "Phoenix_UI: combat-log events are forbidden in 12.x")
end

-- Lua forbids adding keys to a table while next() walks it, so owners that register for the event being
-- dispatched (a module enabled from an ADDON_LOADED handler, say) are added once the walk is over.
local busy, pending = {}, {}

local warned = {} -- events that failed to register, warned once in debug mode
-- handlers that must run after every other handler of an event (owners are walked in no set order)
local finals = {}

local function add(list, owner, fn)
    if busy[list] and list[owner] == nil then
        pending[#pending + 1] = { list, owner, fn }
    else
        list[owner] = fn
    end
end

local function dispatch(map, name, ...)
    local list = map[name]
    if not list then return end
    busy[list] = (busy[list] or 0) + 1
    for owner, fn in pairs(list) do
        safecall(fn, owner, name, ...)
    end
    busy[list] = busy[list] > 1 and busy[list] - 1 or nil
    for _, fn in ipairs(finals[name] or {}) do safecall(fn, nil, name, ...) end
    if #pending > 0 and next(busy) == nil then
        for i = 1, #pending do
            local p = pending[i]
            p[1][p[2]] = p[3]
            pending[i] = nil
        end
    end
end

frame:SetScript("OnEvent", function(_, event, ...)
    dispatch(handlers, event, ...)
end)

local function onUnitEvent(self, event, ...)
    local fn = self.handlers[event]
    if fn then safecall(fn, self.owner, event, ...) end
end

-- fn runs once every handler registered with On for this event has run (the saved settings are cleaned at logout
-- only after everyone who reads them there, the in-game diagnostics included, has finished).
function E:Finally(event, fn)
    if not handlers[event] then
        local ok = pcall(frame.RegisterEvent, frame, event)
        if not ok then return false end
        handlers[event] = {}
    end
    finals[event] = finals[event] or {}
    finals[event][#finals[event] + 1] = fn
    return true
end

function E:On(event, owner, fn)
    assertAllowed(event)
    -- Internal PUI_* messages are not game events; RegisterEvent would throw "unknown event". Route them to the bus.
    if event:find("^PUI_") then return self:Listen(event, owner, fn) end
    local list = handlers[event]
    if not list then
        -- an unknown event (a typo, or a retail-only event on Forever) throws: keep nothing, so a later On retries
        local ok, err = pcall(frame.RegisterEvent, frame, event)
        if not ok then
            if not warned[event] then warned[event] = true; ns:Debug("Events: cannot register %s (%s)", event, tostring(err)) end
            return false, err
        end
        list = {}
        handlers[event] = list
    end
    add(list, owner, fn)
    return true
end

function E:OnUnit(event, owner, fn, unit1, unit2)
    assertAllowed(event)
    local frames = unitFrames[owner]
    if not frames then
        frames = {}
        unitFrames[owner] = frames
    end
    local key = unit2 and (unit1 .. "|" .. unit2) or unit1
    local f = frames[key]
    if not f then
        f = CreateFrame("Frame")
        f.owner, f.handlers = owner, {}
        f:SetScript("OnEvent", onUnitEvent)
        frames[key] = f
    end
    f.handlers[event] = fn
    if unit2 then f:RegisterUnitEvent(event, unit1, unit2) else f:RegisterUnitEvent(event, unit1) end
end

function E:Off(event, owner)
    local list = handlers[event]
    if list and list[owner] then
        list[owner] = nil
        if next(list) == nil then
            handlers[event] = nil
            frame:UnregisterEvent(event)
        end
    end
    for _, f in pairs(unitFrames[owner] or {}) do
        if f.handlers[event] then
            f.handlers[event] = nil
            f:UnregisterEvent(event)
        end
    end
end

function E:OffAll(owner)
    for event, list in pairs(handlers) do
        if list[owner] then self:Off(event, owner) end
    end
    for _, f in pairs(unitFrames[owner] or {}) do
        f:UnregisterAllEvents()
        wipe(f.handlers)
    end
    for _, list in pairs(listeners) do list[owner] = nil end
end

function E:Listen(message, owner, fn)
    listeners[message] = listeners[message] or {}
    add(listeners[message], owner, fn)
end

function E:Fire(message, ...)
    dispatch(listeners, message, ...)
end
