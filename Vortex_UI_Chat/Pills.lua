local _, ns = ...
local Skin, Theme, W = ns.Skin, ns.Theme, ns.Widgets
local M = ns:GetModule("Chat")

--[[ Chat skin: tabs that belong to the chat panel. The open one stands on it as a rounded key with an accent line at its
    foot, the others are quiet words that light up under the pointer, and a dot marks unread messages. The edit box
    carries a bar in the colour of the channel you are typing in. Blizzard's tab art is faded with alpha and ours sits
    on a child frame of the tab, so dragging, docking, renaming and fading stay Blizzard's. ]]

local TAB_ART = { "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight",
    "HighlightLeft", "HighlightMiddle", "HighlightRight", "leftSelectedTexture", "middleSelectedTexture",
    "rightSelectedTexture", "leftHighlightTexture", "middleHighlightTexture", "rightHighlightTexture" }

local pills = setmetatable({}, { __mode = "k" }) -- [tab] = our pill frame
local bars = setmetatable({}, { __mode = "k" })  -- [edit box] = our channel bar

local function artOf(tab)
    local out = {}
    for _, k in ipairs(TAB_ART) do
        local r = tab[k]
        if type(r) == "table" and r.SetAlpha then out[#out + 1] = r end
    end
    return out
end

-- "selected" | "alert" | "idle" for a tab of a chat frame.
function M.PillState(selected, alerting)
    if selected then return "selected" end
    if alerting then return "alert" end
    return "idle"
end

local function selectedOf(cf)
    if not cf then return false end
    if not cf.isDocked then return true end
    return FCFDock_GetSelectedWindow and FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK) == cf or false
end

function M:StylePill(tab, cf)
    if not tab then return end
    local on = self:IsEnabled() and self.db.pillTabs
    local p = pills[tab]
    if not on then
        if p then
            p:Hide()
            for _, r in ipairs(artOf(tab)) do Skin:Restore(r) end
        end
        return
    end
    if not p then
        p = CreateFrame("Frame", nil, tab)
        p:SetPoint("TOPLEFT", 1, -9); p:SetPoint("BOTTOMRIGHT", -1, 1)
        p:SetFrameLevel(math.max(0, tab:GetFrameLevel() - 1))
        p.line = W.Texture(p, "ARTWORK", 1)
        p.line:SetPoint("BOTTOMLEFT", 8, 0); p.line:SetPoint("BOTTOMRIGHT", -8, 0)
        p.line:SetHeight(2)
        p.dot = Skin:Disc(W.Texture(p, "OVERLAY", 2), 6)
        p.dot:SetPoint("TOPRIGHT", -3, -3)
        pills[tab] = p
        Skin:Register(p, function() M:StylePill(tab, cf) end)
        tab:HookScript("OnEnter", function() p.hover = true; M:StylePill(tab, cf) end)
        tab:HookScript("OnLeave", function() p.hover = false; M:StylePill(tab, cf) end)
    end
    for _, r in ipairs(artOf(tab)) do Skin:HideRegion(r) end
    p:Show()
    local alerting = ChatFrameUtil and ChatFrameUtil.IsTabAlerting and ChatFrameUtil.IsTabAlerting(tab)
    local s = M.PillState(selectedOf(cf), alerting)
    local open = s == "selected"
    if open or p.hover then
        local round = math.min(6, Skin:CornerOf({}))
        Skin:Panel(p, open and "sunken" or "hover", { border = false, round = round, fillA = open and 0.7 or 0.35 })
    else
        Skin:HidePanel(p)
    end
    p.line:SetShown(open)
    W.Color(p.line, "accent.primary")
    W.Color(p.dot, "accent.primary", 1)
    p.dot:SetShown(s == "alert")
    -- a tab with a colour of its own (a whisper, or one the player gave it) keeps it
    local fs = tab.GetFontString and tab:GetFontString()
    if fs and not tab.selectedColorTable and not (self.db.whisperTabs and M.IsWhisper(cf)) then
        if not (open and type(self.db.selectedTabColor) == "table") then
            fs:SetTextColor(Theme:Color((open or p.hover) and "text.primary" or "text.secondary"))
        end
    end
end

-- Channel colour of an edit box's current chat type (ChatTypeInfo, the game's own colours).
function M.ChannelColor(chatType, channelTarget)
    local info = ChatTypeInfo and chatType and ChatTypeInfo[chatType]
    if chatType == "CHANNEL" and channelTarget and ChatTypeInfo then
        info = ChatTypeInfo["CHANNEL" .. tostring(channelTarget)] or info
    end
    if info and info.r then return info.r, info.g, info.b end
    return nil
end

function M:StyleEditBar(box)
    if not box then return end
    local on = self:IsEnabled() and self.db.pillTabs
    local bar = bars[box]
    if not on then if bar then bar:Hide() end; return end
    if not bar then
        bar = box:CreateTexture(nil, "OVERLAY", nil, 3)
        bar:SetTexture(ns.Media.textures.WHITE)
        bar:SetWidth(2)
        bar:SetPoint("TOPLEFT", 2, -3); bar:SetPoint("BOTTOMLEFT", 2, 3)
        bars[box] = bar
    end
    local r, g, b = M.ChannelColor(box:GetAttribute("chatType"), box:GetAttribute("channelTarget"))
    if r then bar:SetVertexColor(r, g, b, 1) else W.Color(bar, "accent.primary", 1) end
    bar:Show()
end

function M:RefreshPills()
    if not (ChatFrameUtil and ChatFrameUtil.ForEachChatFrame) then return end
    ChatFrameUtil.ForEachChatFrame(function(cf)
        self:StylePill(_G[cf:GetName() .. "Tab"], cf)
        self:StyleEditBar(cf.editBox)
    end)
end

local pillHooks
function M:HookPills()
    if pillHooks then return end
    pillHooks = true
    -- the channel bar follows the edit box header: 12.x and Forever keep it on the box itself
    -- (ChatFrameEditBoxMixin:UpdateHeader; the old global ChatEdit_UpdateHeader is gone on both games)
    if ChatFrameUtil and ChatFrameUtil.ForEachChatFrame then
        ChatFrameUtil.ForEachChatFrame(function(cf)
            local box = cf.editBox
            if box and type(box.UpdateHeader) == "function" then
                hooksecurefunc(box, "UpdateHeader", function(b) M:StyleEditBar(b) end)
            end
        end)
    elseif _G.ChatEdit_UpdateHeader then
        hooksecurefunc("ChatEdit_UpdateHeader", function(box) M:StyleEditBar(box) end)
    end
    if _G.FCF_StopAlertFlash then
        hooksecurefunc("FCF_StopAlertFlash", function(cf)
            if cf and cf.GetName then M:StylePill(_G[cf:GetName() .. "Tab"], cf) end
        end)
    end
    if _G.FCF_Tab_OnClick then
        hooksecurefunc("FCF_Tab_OnClick", function() M:RefreshPills() end)
    end
end
