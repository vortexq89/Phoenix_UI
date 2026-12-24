-- © 2026 VortexQ8 / ABDULRAHMAN ALYOUSEF. Phoenix UI. All rights reserved.
local _, ns = ...
local L, W = ns.L, ns.Widgets
local Errors = ns.Errors
local M = ns:GetModule("Bugs")

--[[ Send bugs in game (BugSack's "Send bugs"): Phoenix to Phoenix through ns.Share.
    The sender offers N reports; the receiver accepts in a popup; then the reports are sent and land in the
    receiver's sack with the sender's name on the source. Caps: 50 reports, 16 KB per report, one transfer per
    sender at a time. Text export and copy-for-a-report (version, client, addon list) live here too. ]]
local TOPIC = "B"
local E = C_EncodingUtil
local MAX_REPORTS, MAX_FIELD = 50, 16000
local FS, RS = "\31", "\30" -- field / report separators
local outgoing = {}

local function clip(s) s = tostring(s or ""); return s:sub(1, MAX_FIELD):gsub("[\30\31]", " ") end

-- reports -> one string; and back (pure, for the harness)
function M.EncodeReports(list)
    local out = {}
    for i = 1, math.min(#list, MAX_REPORTS) do
        local r = list[i]
        out[#out + 1] = table.concat({ clip(r.kind), clip(r.message), clip(r.stack), clip(r.locals), clip(r.source),
            tostring(tonumber(r.count) or 1) }, FS)
    end
    return table.concat(out, RS)
end

function M.DecodeReports(s)
    local out = {}
    for rec in (s or ""):gmatch("[^\30]+") do
        local f = {}
        for v in (rec .. FS):gmatch("(.-)\31") do f[#f + 1] = v end
        if f[2] and f[2] ~= "" and #out < MAX_REPORTS then
            out[#out + 1] = { kind = f[1], message = f[2], stack = f[3] or "", locals = f[4] or "", source = f[5] or "?",
                count = tonumber(f[6]) or 1 }
        end
    end
    return out
end

-- Offers the reports to a player (a name, "Name-Realm" across realms). Returns false and a reason key.
function M:SendBugs(target, list)
    target = (target or ""):gsub("%s", "")
    if target ~= "" then target = ns.Share.Name(target) end
    if target == "" then return false, "BUGS_SEND_NOBODY" end
    if not list or #list == 0 then return false, "BUGS_SEND_EMPTY" end
    local id = tostring(math.random(100000, 999999))
    local o = { target = target, text = M.EncodeReports(list), count = math.min(#list, MAX_REPORTS) }
    outgoing[id] = o
    ns.Share:Message(TOPIC, target, ("O %s %d"):format(id, o.count), function(ok, why)
        if ok then return ns:Print(L.BUGS_SEND_OFFERED, o.count, target) end
        outgoing[id] = nil
        ns:Print(L[why], target)
    end)
    return true
end

local function stream(id, o)
    outgoing[id] = nil
    ns.Share:Send(TOPIC, o.target, id, E.EncodeBase64(E.CompressString(o.text)), function(ok, why)
        if ok then ns:Print(L.BUGS_SEND_DONE, o.count, o.target) else ns:Print(L[why], o.target) end
    end)
end

local function receive(sender, id, n)
    W.Ask({ title = L.BUGS, text = L.BUGS_SEND_ASK:format(sender, n), ok = ACCEPT, icon = "bugs",
        onOk = function()
            ns.Share:Expect(TOPIC, sender, id, { done = function(text, why)
                if not text then return ns:Print(L[why], sender) end
                local ok, reports = pcall(function() return E.DecompressString(E.DecodeBase64(text)) end)
                if ok and reports then M:TakeReceived(sender, reports) end
            end })
            ns.Share:Message(TOPIC, sender, "A " .. id)
        end,
        onCancel = function() ns.Share:Message(TOPIC, sender, "D " .. id) end })
end

-- One whole transfer arrived: the reports join this session's sack, marked with who sent them.
function M:TakeReceived(sender, payload)
    local list = M.DecodeReports(payload)
    for _, r in ipairs(list) do
        Errors:Record(r.kind ~= "" and r.kind or "error", r.message, r.stack, r.locals, ("%s (%s)"):format(r.source, sender), r.count)
    end
    ns:Print(L.BUGS_SEND_GOT:format(#list, sender))
    self:Refresh()
    return #list
end

-- Only the player a transfer was offered to can accept or decline it.
ns.Share:Listen(TOPIC, function(sender, text)
    if not M:IsEnabled() then return end
    local kind, id, n = text:match("^(%u) (%d+) ?(%d*)$")
    if kind == "O" then return receive(sender, id, tonumber(n) or 0) end
    local o = id and outgoing[id]
    if not o or o.target ~= sender then return end
    if kind == "A" then
        stream(id, o)
    elseif kind == "D" then
        outgoing[id] = nil
        ns:Print(L.BUGS_SEND_DECLINED:format(sender))
    end
end)

-- The header of a copied report or export: Phoenix version, client build, locale and the loaded addons.
function M.ReportHeader()
    local _, build = GetBuildInfo()
    local lines = { ("Phoenix UI %s · build %s · %s · %s"):format(ns.version or "?", tostring(build), GetLocale(), date("%Y-%m-%d %H:%M")) }
    local names = {}
    local A = C_AddOns or {}
    local count = A.GetNumAddOns
    local loaded = A.IsAddOnLoaded
    local info = A.GetAddOnInfo
    for i = 1, tonumber(count and count()) or 0 do
        if loaded(i) then names[#names + 1] = (info(i)) end
    end
    lines[2] = L.BUGS_FIELD_ADDONS:format(#names, table.concat(names, ", "))
    return table.concat(lines, "\n")
end
