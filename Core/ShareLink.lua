local ADDON, ns = ...
local L = ns.L

--[[ ns.ShareLink: a look or a profile as a link in chat.

    The game lets only its own links through chat, so what is sent is plain text, "[Phoenix UI: Title PX-XXXX-XXXX]".
    A Phoenix that sees it draws it as a link; for everyone else it is readable as it stands. Clicking asks the
    player who posted it for the settings behind the code (ns.Share) and shows them (Config:ShowShare) before
    anything is used. Only codes this player offered are answered; the last few are kept across logins. ]]
local SL = {}
ns.ShareLink = SL
local Share = ns.Share
local TOPIC = "P"
local KEEP = 8                        -- offers kept, account-wide
local AT_ONCE = 3                     -- players served at the same time
local LINK = "addon:" .. ADDON .. ":share:"
local MARK = "[Phoenix UI: "
local PATTERN = "%[Phoenix UI: ([^%[%]|]-) (PX%-%w%w%w%w%-%w%w%w%w)%]"
local serving, active = {}, 0

-- What may stand in a chat text: no brackets, pipes or line breaks, at most 40 letters (pure).
function SL.CleanTitle(title)
    title = strtrim((tostring(title or ""):gsub("[%[%]|%c]", " "):gsub("%s+", " ")))
    local out, n = {}, 0
    for ch in title:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        n = n + 1
        if n > 40 then break end
        out[n] = ch
    end
    return strtrim(table.concat(out))
end

function SL.ChatText(title, code) return ("%s%s %s]"):format(MARK, title, code) end

local function offers()
    local g = ns.DB.sv.global
    g.shares = type(g.shares) == "table" and g.shares or {}
    return g.shares
end

function SL:Find(code)
    for i, o in ipairs(offers()) do if o.code == code then return o, i end end
end

-- Offers a share string under its code and returns the text for the chat box.
function SL:Offer(text, code, title)
    title = SL.CleanTitle(title)
    if title == "" then title = L.PROFILE end
    local list = offers()
    local _, at = self:Find(code)
    if at then table.remove(list, at) end
    table.insert(list, 1, { code = code, title = title, text = text })
    for i = #list, KEEP + 1, -1 do list[i] = nil end
    return SL.ChatText(title, code)
end

function SL:Offers() return offers() end
function SL:Withdraw(code)
    local _, at = self:Find(code)
    if at then table.remove(offers(), at) end
end

-- Puts a text into the chat box (the one being typed in, else a new one); the player sends it with Enter.
function SL:ToChat(text)
    local box = ChatFrameUtil.GetActiveWindow()
    if box and box:HasFocus() then box:Insert(text) else ChatFrameUtil.OpenChat(text) end
end

---------------------------------------------------------------- reading chat
-- The chat text with its Phoenix texts drawn as links to `author`; the second value says whether there was one (pure).
function SL.Linkify(msg, author)
    if not msg:find(MARK, 1, true) then return msg, false end
    local out, n = msg:gsub(PATTERN, function(title, code)
        return ns.Theme:Wrap(("|H%s%s:%s|h[Phoenix UI: %s]|h"):format(LINK, code, author, title), "accent.primary")
    end)
    return out, n > 0
end

local function filter(_, event, msg, author, ...)
    if ns.Secret.IsSecret(msg) or ns.Secret.IsSecret(author) or type(msg) ~= "string" or type(author) ~= "string" then
        return false
    end
    -- a whisper you sent names the player you sent it to
    local from = event == "CHAT_MSG_WHISPER_INFORM" and UnitName("player") or author
    local out, hit = SL.Linkify(msg, Share.Name(from))
    if not hit then return false end
    return false, out, author, ...
end
SL.Filter = filter

local EVENTS = { "SAY", "YELL", "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER",
    "GUILD", "OFFICER", "WHISPER", "WHISPER_INFORM", "CHANNEL", "COMMUNITIES_CHANNEL" }

---------------------------------------------------------------- asking
-- state: "asking" | "loading" (got, pieces) | "ready" (payload) | "failed" (reason, a locale key)
local function show(state) ns.Config:ShowShare(state) end

local function ready(state, text)
    local payload, err = ns.Profiles:Decode(text)
    if payload and state.code ~= payload.code then payload, err = nil, "IMPORT_ERR_CORRUPT" end
    state.step, state.payload, state.reason = payload and "ready" or "failed", payload, err
    show(state)
end

function SL:Open(code, author)
    local state = { code = code, author = author, step = "asking" }
    self.current = state
    local own = author == UnitName("player") and self:Find(code)
    if own then return ready(state, own.text) end
    local function fail(reason)
        if self.current ~= state then return end
        Share:Cancel(TOPIC, author, code)
        state.step, state.reason = "failed", reason
        show(state)
    end
    if Share.Closed() then return fail("SHARE_ERR_CLOSED") end
    show(state)
    Share:Expect(TOPIC, author, code, {
        progress = function(got, pieces)
            if self.current ~= state then return end
            state.step, state.got, state.pieces = "loading", got, pieces
            show(state)
        end,
        done = function(text, reason)
            if self.current ~= state then return end
            if text then ready(state, text) else fail(reason) end
        end,
    })
    state.fail = fail
    Share:Message(TOPIC, author, "R " .. code, function(ok, reason) if not ok then fail(reason) end end)
end

function SL:Close()
    local s = self.current
    if s and s.step ~= "ready" then Share:Cancel(TOPIC, s.author, s.code) end
    self.current = nil
end

---------------------------------------------------------------- answering
local function serve(sender, code)
    local o = SL:Find(code)
    if not o then return Share:Message(TOPIC, sender, "N " .. code) end
    local key = sender .. "\1" .. code
    if serving[key] then return end
    if active >= AT_ONCE then return Share:Message(TOPIC, sender, "B " .. code) end
    serving[key], active = true, active + 1
    Share:Send(TOPIC, sender, code, o.text, function(ok)
        serving[key], active = nil, active - 1
        if ok then ns:Print(L.SHARE_TAKEN, sender, o.title) end
    end)
end

Share:Listen(TOPIC, function(sender, text)
    local kind, code = text:match("^(%u) (PX%-%w%w%w%w%-%w%w%w%w)$")
    if kind == "R" then return serve(sender, code) end
    local s = SL.current
    if not (kind and s and s.fail and s.code == code and s.author == sender) then return end
    s.fail(kind == "B" and "SHARE_ERR_BUSY" or "SHARE_ERR_GONE")
end)

ns.Events:On("PLAYER_LOGIN", SL, function()
    for _, e in ipairs(EVENTS) do ChatFrameUtil.AddMessageEventFilter("CHAT_MSG_" .. e, filter) end
    EventRegistry:RegisterCallback("SetItemRef", function(_, link)
        if type(link) ~= "string" or link:sub(1, #LINK) ~= LINK then return end
        local code, author = link:sub(#LINK + 1):match("^(PX%-%w+%-%w+):(.+)$")
        if code then SL:Open(code, author) end
    end, SL)
end)
