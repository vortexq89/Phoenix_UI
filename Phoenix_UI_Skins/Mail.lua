local _, ns = ...
local Skin = ns.Skin
local M = ns:GetModule("Skins")

--[[ Mail, skins plan window 18: inbox rows as Phoenix rows (cash-on-delivery mail with a danger-coloured bar),
    letters light on the window's own page, Send / Open all / Reply as primary buttons. Attachment icons are the
    game's own; taking, sending and returning stay Blizzard's clicks.
    Live both ways with its Skins switch, repainted on theme change (kit rows / cards). ]]

local function on() return M:IsEnabled() and M.db.mail and true or false end

-- Inbox rows: COD mail outlined in the danger colour (plain boolean from GetInboxHeaderInfo).
function M.MailRowToken(hasCOD) return hasCOD and "state.danger" or nil end

-- A letter, read or written: its stationery makes room for the window's own page, and the ink turns light with it.
local PAPER = { "OpenStationeryBackgroundLeft", "OpenStationeryBackgroundRight", "SendStationeryBackgroundLeft",
    "SendStationeryBackgroundRight" }
local ink -- what the game writes in: { colour of a letter, colour of the form, the letter's font }
local function letter(isOn)
    local read, write = _G.OpenMailBodyText, _G.SendMailBodyEditBox
    if not (read and write) or (not isOn and not ink) then return end
    for _, name in ipairs(PAPER) do if isOn then Skin:HideRegion(_G[name]) else Skin:Restore(_G[name]) end end
    ink = ink or { { read:GetTextColor("P") }, { write:GetTextColor() }, Skin.PageFont(read, "P") }
    local r, g, b = ns.Theme:Color("text.primary")
    if isOn then
        if ink[3] then read:SetFontObject("P", Skin:TwinFont(ink[3])) end
        read:SetTextColor("P", r, g, b); write:SetTextColor(r, g, b)
    else
        if ink[3] then read:SetFontObject("P", ink[3]) end
        read:SetTextColor("P", unpack(ink[1])); write:SetTextColor(unpack(ink[2]))
        ink = nil
    end
end
-- the brown line under each letter of the inbox (a colour, not a picture)
local function rule(row, isOn)
    for _, r in ipairs({ row:GetRegions() }) do
        if r:GetObjectType() == "Texture" and r:GetHeight() < 3 then
            if isOn then Skin:HideRegion(r) else Skin:Restore(r) end
        end
    end
end

function M:SkinMail()
    if not _G.MailFrame then return end
    local isOn = on()
    local page = (_G.InboxFrame and rawget(_G.InboxFrame, "pageNum")) or 1
    for i = 1, 7 do
        local row = _G["MailItem" .. i]
        M.KitRow(row, isOn, { alpha = 0.45 })
        if row then rule(row, isOn) end
        if row and isOn and GetInboxHeaderInfo then
            local index = (page - 1) * 7 + i
            local cod = select(6, GetInboxHeaderInfo(index))
            local tok = M.MailRowToken(type(cod) == "number" and cod > 0)
            if tok then
                local r, g, b = ns.Theme:Color(tok)
                M.KitRow(row, true, { alpha = 0.45, bar = true, barColor = { r = r, g = g, b = b } })
            end
        end
    end
    letter(isOn and M.OwnLook())
    M.SkinPopupButton(_G.SendMailMailButton, "primary", isOn)
    M.SkinPopupButton(_G.SendMailCancelButton, "secondary", isOn)
    M.SkinPopupButton(_G.OpenAllMail, "primary", isOn)
    M.SkinPopupButton(_G.OpenMailReplyButton, "primary", isOn)
end

local hooked -- (the window its rows are followed for)
function M:SetupMail()
    self:SkinMail()
    local root = _G.MailFrame
    if not root or hooked == root then return end
    hooked = root
    root:HookScript("OnShow", function() M:SkinMail() end)
    -- page turns and buyback refill the same rows: repaint after Blizzard's own update
    local inbox = _G.InboxFrame
    if inbox and inbox.Update then hooksecurefunc(inbox, "Update", function() M:SkinMail() end) end
end
M.SETUPS[#M.SETUPS + 1] = "SetupMail"
M.RESKINS[#M.RESKINS + 1] = "SkinMail"
