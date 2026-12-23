local _, ns = ...

--[[ ns.Share: data from one Phoenix to another over the game's addon messages (whispers), for shared looks and
    profiles (ShareLink.lua) and bug reports (Modules/Bugs/Share.lua).

    The game takes about ten messages at once and then one a second, and answers each with a result: a message it
    puts off (AddonMessageThrottle, ChannelThrottle) is kept and tried again, never lost. In a boss fight, a key or
    a rated match addon messages are closed (AddOnMessageLockdown): a transfer ends there and says so.
    Data is taken only when this client is waiting for it from that player (S:Expect); all else is dropped.

    Wire format, one letter per topic:  "P:text"  a short message;  "P#id:i:n:data"  piece i of n. ]]
local S = {}
ns.Share = S
local PREFIX = "PUIShare"
local CHUNK = 225          -- of the 255 bytes a message may hold
local MAX_PIECES = 800     -- about 175 KB; a whole profile is a few KB
local SILENCE = 20         -- seconds without a piece before a transfer counts as lost
local RETRY = 1.05
S.CHUNK = CHUNK

local listeners, incoming = {}, {}
local queue = {}           -- transfers { target, texts, sent, done }, each sending one piece in turn
local waiting = false

-- One spelling per player, whoever's list it comes from: no realm on your own realm.
function S.Name(name) return Ambiguate(name, "none") end

function S.Closed() return C_ChatInfo.InChatMessagingLockdown() and true or false end

local function pump()
    if waiting then return end
    local R = Enum.SendAddonMessageResult
    while queue[1] do
        local t = queue[1]
        local result = C_ChatInfo.SendAddonMessage(PREFIX, t.texts[t.sent + 1], "WHISPER", t.target)
        if result == R.AddonMessageThrottle or result == R.ChannelThrottle then
            waiting = true
            C_Timer.After(RETRY, function() waiting = false; pump() end)
            return
        end
        table.remove(queue, 1)
        local reason
        if result == R.Success then
            t.sent = t.sent + 1
            if t.sent < #t.texts then queue[#queue + 1] = t end
        else
            reason = result == R.AddOnMessageLockdown and "SHARE_ERR_CLOSED"
                or result == R.TargetOffline and "SHARE_ERR_OFFLINE" or "SHARE_ERR_FAILED"
        end
        if t.done and (reason or t.sent == #t.texts) then ns.SafeCall(t.done, not reason, reason) end
    end
end

-- A short message to a player's Phoenix, before any transfer that is running. done(ok, reason) is optional.
function S:Message(topic, target, text, done)
    table.insert(queue, 1, { target = target, texts = { topic .. ":" .. text }, sent = 0, done = done })
    pump()
end

-- Splits a text into message-sized pieces (pure).
function S.Pieces(text)
    local out = {}
    for i = 1, #text, CHUNK do out[#out + 1] = text:sub(i, i + CHUNK - 1) end
    return out
end

-- Sends a text of any size; the other side must be waiting for this id (S:Expect). done(ok, reason) at the end.
function S:Send(topic, target, id, text, done)
    local pieces = S.Pieces(text)
    if #pieces == 0 or #pieces > MAX_PIECES then return done(false, "SHARE_ERR_SIZE") end
    for i, p in ipairs(pieces) do pieces[i] = ("%s#%s:%d:%d:%s"):format(topic, id, i, #pieces, p) end
    queue[#queue + 1] = { target = target, texts = pieces, sent = 0, done = done }
    pump()
end

-- fn(sender, text) for the short messages of a topic (one listener per topic).
function S:Listen(topic, fn) listeners[topic] = fn end

local function slot(topic, sender, id) return topic .. "\1" .. S.Name(sender) .. "\1" .. id end

local function watch(key, t)
    C_Timer.After(5, function()
        if incoming[key] ~= t then return end
        if GetTime() - t.last < SILENCE then return watch(key, t) end
        incoming[key] = nil
        ns.SafeCall(t.on.done, nil, "SHARE_ERR_SILENT")
    end)
end

-- Waits for a text from a player. on = { done = fn(text or nil, reason), progress = fn(got, pieces) or nil }.
function S:Expect(topic, sender, id, on)
    local key = slot(topic, sender, id)
    local t = { on = on, parts = {}, got = 0, last = GetTime() }
    incoming[key] = t
    watch(key, t)
end

function S:Cancel(topic, sender, id) incoming[slot(topic, sender, id)] = nil end

local function onPiece(topic, sender, id, i, n, data)
    local key = slot(topic, sender, id)
    local t = incoming[key]
    i, n = tonumber(i), tonumber(n)
    if not t or i < 1 or i > n or n > MAX_PIECES or (t.pieces or n) ~= n then return end
    t.last, t.pieces = GetTime(), n
    if t.parts[i] then return end
    t.parts[i] = data
    t.got = t.got + 1
    if t.got < n then
        if t.on.progress then ns.SafeCall(t.on.progress, t.got, n) end
        return
    end
    incoming[key] = nil
    ns.SafeCall(t.on.done, table.concat(t.parts))
end

function S:OnMessage(prefix, text, _, sender)
    if ns.Secret.IsSecret(prefix) or prefix ~= PREFIX then return end
    if ns.Secret.IsSecret(text) or ns.Secret.IsSecret(sender) then return end
    local topic, id, i, n, data = text:match("^(%a)#([%w%-]+):(%d+):(%d+):(.*)$")
    if topic then return onPiece(topic, sender, id, i, n, data) end
    local short
    topic, short = text:match("^(%a):(.*)$")
    if topic and listeners[topic] then ns.SafeCall(listeners[topic], S.Name(sender), short) end
end

ns.Events:On("PLAYER_LOGIN", S, function() C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end)
ns.Events:On("CHAT_MSG_ADDON", S, function(self, _, ...) self:OnMessage(...) end)
