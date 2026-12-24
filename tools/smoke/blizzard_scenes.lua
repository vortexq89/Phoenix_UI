-- What a player would see in Blizzard's windows (tools/smoke/blizzard.lua builds them): titles, tabs, rows, items. Each scene
-- fills one window, lets Phoenix dress it the way it does in the game and takes its picture, with Phoenix's look and without.
return function(B, ctx)
    local env, ns, Geo = ctx.env, ctx.ns, ctx.Geo
    local function g(name) return rawget(env, name) end
    local function icon(i) return ("Interface\\Icons\\stand_in_%d"):format(i) end

    ---------------------------------------------------------------- shared
    local WRITTEN = { MacroFrame = true, ItemSocketingFrame = true, TimeManagerFrame = true } -- (their title is a text of their own)
    local function title(f, text, portrait)
        if f.TitleContainer and not WRITTEN[f:GetName() or ""] then f.TitleContainer.TitleText:SetText(text) end
        local p = f.PortraitContainer and f.PortraitContainer.portrait
        if p and portrait then if portrait:find("^atlas:") then p:SetAtlas(portrait:sub(7)) else p:SetTexture(portrait) end end
    end
    local function tabs(f, list, picked, disabled)
        f.Tabs = list
        for i, t in ipairs(list) do -- (PanelTabButtonMixin:OnShow)
            t.isDisabled = disabled == i or nil; t:Show()
            env.PanelTemplates_TabResize(t, rawget(f, "tabPadding"), nil, rawget(f, "minTabWidth"), rawget(f, "maxTabWidth"))
        end
        env.PanelTemplates_SetNumTabs(f, #list)
        f.selectedTab = picked == 1 and 2 or 1
        env.PanelTemplates_UpdateTabs(f)
        return function() f.selectedTab = picked; env.PanelTemplates_UpdateTabs(f) end -- the player's click
    end
    -- a scroll list gives out the rows made for it (those of an earlier picture of the same window go)
    local filled = {}
    local function serve(box, list)
        for _, r in ipairs(filled[box] or {}) do r:Hide() end
        filled[box] = list
        rawset(box, "ForEachFrame", function(_, fn) for _, r in ipairs(list) do fn(r) end end)
        rawset(box, "Update", function() end)
    end
    -- rows of a scroll list, as its element template draws them
    local function rows(box, template, n, height, fill, kind)
        local list = {}
        for i = 1, n do
            local r = B.Create(kind or "Button", nil, box, template)
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -(i - 1) * height)
            r:SetPoint("RIGHT", box, "RIGHT", 0, 0); r:SetHeight(height)
            fill(r, i)
            list[i] = r
        end
        serve(box, list)
        return list
    end
    B.rows, B.title, B.tabs = rows, title, tabs

    ---------------------------------------------------------------- Dungeons & Raids
    B.scenes.groupfinder = { window = "PVEFrame", fill = function()
        local f, gf = g("PVEFrame"), g("GroupFinderFrame")
        title(f, "Dungeons & Raids", "atlas:groupfinder-eye-frame")
        local click = tabs(f, { f.tab1, f.tab2, f.tab3 }, 1)
        local names = { "Dungeon Finder", "Raid Finder", "Premade Groups" }
        for i, b in ipairs({ gf.groupButton1, gf.groupButton2, gf.groupButton3 }) do
            b.name:SetText(names[i]); b.icon:SetTexture("Interface\\Icons\\INV_Helmet_08")
            if i > 1 then b:ClearAllPoints(); b:SetPoint("TOP", gf["groupButton" .. (i - 1)], "BOTTOM", 0, -30) end
        end
        gf.groupButton1:SetPoint("TOPLEFT", gf, "TOPLEFT", 10, -101)
        gf.groupButton4:Hide()
        for i = 1, 3 do gf["groupButton" .. i].bg:SetTexCoord(0.00390625, 0.87890625, i == 3 and 0.59179688 or 0.75195313, i == 3 and 0.66992188 or 0.83007813) end
        g("LFDParentFrame"):Hide(); if g("RaidFinderFrame") then g("RaidFinderFrame"):Hide() end
        for _, n in ipairs({ "PVPUIFrame", "ChallengesFrame", "ScenarioFinderFrame" }) do if g(n) then g(n):Hide() end end
        g("LFGListPVEStub"):Show()
        g("LFGListFrame"):ClearAllPoints(); g("LFGListFrame"):SetAllPoints(g("LFGListPVEStub"))
        local sp = g("LFGListFrame").SearchPanel
        sp:Show(); g("LFGListFrame"):Show()
        sp.CategoryName:SetText("Dungeons"); sp.AutoCompleteFrame:Hide()
        for _, k in ipairs({ "SearchingSpinner", "BackToGroupButton" }) do if sp[k] then sp[k]:Hide() end end
        if sp.ScrollBox.NoResultsFound then sp.ScrollBox.NoResultsFound:Hide() end
        if sp.ScrollBox.StartGroupButton then sp.ScrollBox.StartGroupButton:Hide() end
        sp.BackButton:SetText("Back"); sp.SignUpButton:SetText("Sign Up")
        if sp.FilterButton.Text then sp.FilterButton.Text:SetText("Filter") end
        local keys = { "+11 Relaxed", "+17 Relaxed", "+10", "+14 Competitive", "+17 Competitive" }
        local places = { "Den of Nalorakk (Mythic Keystone)", "Temple of Sethraliss (Mythic Keystone)", "The Blinding Vale (Mythic Keystone)",
            "Temple of Sethraliss (Mythic Keystone)", "Ruby Life Pools (Mythic Keystone)" }
        local list = rows(sp.ScrollBox, "LFGListSearchEntryTemplate", 5, 54, function(r, i)
            r.Name:SetText(keys[i]); r.ActivityName:SetText(places[i]); r.Playstyle:SetText(i % 2 == 0 and "Competitive" or "Relaxed")
            for _, k in ipairs({ "ExpirationTime", "PendingLabel", "CancelButton", "Spinner", "VoiceChat" }) do if r[k] then r[k]:Hide() end end
            r.BackgroundTexture:SetShown(i == 2); r.BackgroundTexture:SetAtlas("groupfinder-highlightbar-yellow")
            r.DataDisplay.RoleCount:Hide()
            for n, ic in ipairs(r.DataDisplay.Enumerate.Icons or {}) do ic:SetShown(n <= 1 + i % 4) end
            r.resultID, r.isSelected = i, i == 2
        end)
        rawset(gf, "selectionIndex", 3)
        return function()
            click()
            local G = ns.modules.GroupFinder
            if G and not G.placeholder and G.DecorateEntry then
                G.Record = function(_, id) return { id = id, status = "none", score = 2000 + id * 311, mythicplus = true, bestkey = 13 + id, timed = id % 2 == 0,
                    max = 5, classes = { { class = "MAGE" }, { class = "ROGUE" } }, pvp = 0 } end
                G.Match = function() return true end
                for _, r in ipairs(list) do G:DecorateEntry(r) end
                G:ShowPanel(false)
            end
        end
    end }

    ---------------------------------------------------------------- Character
    B.scenes.character = { window = "CharacterFrame", fill = function()
        local f, pane = g("CharacterFrame"), g("CharacterStatsPane")
        f:ClearAllPoints(); f:SetPoint("TOPLEFT", ctx.UI, "TOPLEFT", 40, -100)
        f:SetSize(540, 424)
        title(f, "Phoenixia", "atlas:groupfinder-eye-frame")
        f.Inset:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", 332, 4)
        f.InsetRight:Show(); pane:Show()
        local click = tabs(f, { g("CharacterFrameTab1"), g("CharacterFrameTab2"), g("CharacterFrameTab3") }, 1)
        for _, n in ipairs({ "ReputationFrame", "TokenFrame", "GearManagerPopupFrame", "CharacterStatsPaneScrollBox" }) do if g(n) then g(n):Hide() end end
        if g("CharacterLevelText") then g("CharacterLevelText"):SetText("Level 90 Flame Mage") end
        local M = ns.modules.Skins
        for i, slot in ipairs(M.PAPERDOLL_SLOTS) do
            local b = g("Character" .. slot .. "Slot")
            if b and b.icon then
                if i ~= 6 and i ~= 7 then b.icon:SetTexture(icon(i)) else b.icon:SetTexture("Interface\\PaperDoll\\UI-PaperDoll-Slot-Shirt") end
                for _, k in ipairs({ "ignoreTexture", "popoutButton", "SocketDisplay", "Cooldown", "RankFrame", "AzeriteTexture", "AvailableTraitFrame",
                    "EnchantBorderTexture", "EnchantBorderHighlight" }) do if b[k] then b[k]:Hide() end end
                for _, r in ipairs({ b:GetRegions() }) do
                    local a = tostring(rawget(r, "__atlas") or ""):lower()
                    if a:find("enchant") or a:find("azerite") then r:Hide() end
                end
                for _, c in ipairs({ b:GetChildren() }) do c:Hide() end
                b.IconBorder:SetShown(i ~= 6 and i ~= 7); b.IconBorder:SetVertexColor(0.64, 0.21, 0.93)
            end
        end
        g("PaperDollSidebarTabs"):Show()
        for i = 1, 3 do
            local t = g("PaperDollSidebarTab" .. i)
            t.Icon:SetTexture(icon(30 + i)); t.Hider:SetShown(i ~= 1); t.Highlight:SetShown(i ~= 1)
        end
        for _, k in ipairs({ "TitleManagerPane", "EquipmentManagerPane" }) do if g("PaperDollFrame")[k] then g("PaperDollFrame")[k]:Hide() end end
        local scene = g("CharacterModelScene")
        for _, k in ipairs({ "ControlFrame", "GearEnchantAnimation" }) do if scene[k] then scene[k]:Hide() end end
        for _, k in ipairs({ "TopRight", "BotLeft", "BotRight" }) do scene["Background" .. k]:Hide() end
        local back = scene.BackgroundTopLeft
        back:ClearAllPoints(); back:SetAllPoints(scene); back:SetColorTexture(0.13, 0.13, 0.15, 1)
        if scene.BackgroundOverlay then scene.BackgroundOverlay:Hide() end
        for _, n in ipairs({ "CharacterRangedSlot", "CharacterAmmoSlot" }) do if g(n) then g(n):Hide() end end
        pane.ClassBackground:SetAtlas("UI-Character-Info-Mage-BG", true)
        pane.ItemLevelCategory.Title:SetText("Item Level"); pane.AttributesCategory.Title:SetText("Attributes")
        pane.EnhancementsCategory.Title:SetText("Enhancements")
        pane.ItemLevelFrame.Value:SetText("712.4"); pane.ItemLevelFrame.Value:SetTextColor(0.64, 0.21, 0.93); pane.ItemLevelFrame.Corruption:Hide()
        local at = pane.AttributesCategory
        at:ClearAllPoints(); at:SetPoint("TOP", pane.ItemLevelFrame, "BOTTOM", 0, 0)
        local rows_ = {}
        local function stat(label, value, n)
            local s = B.Create("Frame", nil, pane, "CharacterStatFrameTemplate")
            s.Label:SetText(label .. ":"); s.Value:SetText(value); s.Background:SetShown(n % 2 == 0)
            s:SetPoint("TOP", at, "BOTTOM", 0, n == 1 and -2 or 0)
            at = s
            rows_[s] = true
        end
        for i, v in ipairs({ { "Intellect", "3,023" }, { "Stamina", "37,498" }, { "Armor", "1,066" } }) do stat(v[1], v[2], i) end
        pane.EnhancementsCategory:ClearAllPoints(); pane.EnhancementsCategory:SetPoint("TOP", at, "BOTTOM", 0, 0); at = pane.EnhancementsCategory
        for i, v in ipairs({ { "Critical Strike", "21%" }, { "Haste", "42%" }, { "Mastery", "38%" }, { "Versatility", "12%" } }) do stat(v[1], v[2], i) end
        rawset(env, "GetInventoryItemQuality", function(_, id) return id and 4 or nil end)
        return function()
            click()
            local I = ns.modules.ItemLevel
            rawset(pane, "statsFramePool", { EnumerateActive = function() return pairs(rows_) end })
            if I and I.StyleStats then I.StyleStats() end
        end
    end }

    ---------------------------------------------------------------- small parts
    local QUALITY = { { 1, 1, 1 }, { 0.12, 1, 0 }, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 }, { 1, 0.5, 0 } }
    local function hide(...)
        for i = 1, select("#", ...) do -- (a part this game does not have is nil)
            local n = select(i, ...)
            local f = type(n) == "string" and g(n) or n
            if type(f) == "table" then f:Hide() end
        end
    end
    -- an item button with an item in it
    local function item(b, i, quality, count)
        local art = b.icon or b.Icon
        art:SetTexture(icon(i)); art:Show()
        if b.IconBorder then
            b.IconBorder:SetTexture("Interface\\Common\\WhiteIconFrame"); b.IconBorder:SetShown(quality ~= nil)
            if quality then b.IconBorder:SetVertexColor(unpack(QUALITY[quality])) end
        end
        for _, k in ipairs({ "IconQuestTexture", "IconOverlay", "IconOverlay2", "ItemContextOverlay", "searchOverlay" }) do if b[k] then b[k]:Hide() end end
        if b.Count then b.Count:SetText(count or ""); b.Count:SetShown(count ~= nil) end
    end
    local function money(f, gold, silver, copper)
        f:Show()
        for k, v in pairs({ GoldButton = gold, SilverButton = silver, CopperButton = copper }) do
            if f[k] then f[k]:SetText(tostring(v)); f[k]:SetShown(v ~= 0); f[k]:SetWidth(8 * #tostring(v) + 14) end
        end
    end
    
    -- the other two pages of the character window
    local function lists(page)
        B.scenes.character.fill()
        for _, n in ipairs({ "PaperDollFrame", "CharacterStatsPane", "ReputationFrame", "TokenFrame" }) do if g(n) then g(n):SetShown(n == page) end end
        local f = g("CharacterFrame")
        f:SetWidth(400); f.InsetRight:Hide(); f.Inset:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -4, 4)
        g("PaperDollSidebarTabs"):Hide()
        local click = tabs(f, { g("CharacterFrameTab1"), g("CharacterFrameTab2"), g("CharacterFrameTab3") }, page == "ReputationFrame" and 2 or 3)
        g(page):SetAllPoints(f)
        return f, click, g(page).ScrollBox
    end
    B.scenes.character_reputation = { window = "CharacterFrame", fill = function()
        local f, click, box = lists("ReputationFrame")
        title(f, "Reputation", "atlas:groupfinder-eye-frame")
        hide(g("ReputationFrame").ReputationDetailFrame)
        local words = { "Midnight", "Keepers of the Last Ward", "The Silvermoon Court", "Amani Tribes", "The War Within", "Council of Dornogal", "The Severed Threads" }
        local top, all = 0, {}
        for i, n in ipairs(words) do
            local head = i == 1 or i == 5
            local r = B.Create("Button", nil, box, head and "ReputationHeaderTemplate" or "ReputationEntryTemplate")
            local h = head and 26 or 24
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -top); r:SetPoint("RIGHT", box, "RIGHT", 0, 0); r:SetHeight(h)
            top = top + h + 2
            if head then r.Name:SetText(n); if i == 1 then r.Right:SetAtlas("Options_ListExpand_Right_Expanded", true) end else
                local c = r.Content
                c:SetAllPoints(r); c.Name:SetText(n); hide(c.AccountWideIcon, c.ParagonIcon, c.BackgroundHighlight)
                local bar = c.ReputationBar
                bar.BarText:SetText(({ "Renown 14", "Honored", "Friendly" })[i % 3 + 1]); bar:SetStatusBarColor(0, 0.6, 0.1); bar:SetMinMaxValues(0, 100); bar:SetValue(20 + i * 10)
            end
            all[i] = r
        end
        serve(box, all)
        return click
    end }
    B.scenes.character_currency = { window = "CharacterFrame", fill = function()
        local f, click, box = lists("TokenFrame")
        title(f, "Currency", "atlas:groupfinder-eye-frame")
        hide(g("TokenFrame").LoadingSpinner)
        local words = { "Midnight", "Voidlight Marl", "Restored Coffer Key", "Season 3", "Adventurer Dawncrest", "Hero Dawncrest", "Myth Dawncrest", "Miscellaneous" }
        local top, all = 0, {}
        for i, n in ipairs(words) do
            local head = i == 1 or i == 4 or i == 8
            local r = B.Create("Button", nil, box, head and "TokenHeaderTemplate" or "TokenEntryTemplate")
            local h = head and 26 or 24
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -top); r:SetPoint("RIGHT", box, "RIGHT", 0, 0); r:SetHeight(h)
            top = top + h + 2
            if head then r.Name:SetText(n) else
                local c = r.Content
                c:SetAllPoints(r); c.Name:SetText(n); c.Count:SetText(tostring(i * 137)); c.CurrencyIcon:SetTexture(icon(300 + i)); hide(c.WatchedCurrencyCheck, c.AccountWideIcon, c.BackgroundHighlight)
            end
            all[i] = r
        end
        serve(box, all)
        return click
    end }

    ---------------------------------------------------------------- talking: gossip and quests
    B.scenes.gossip = { window = "GossipFrame", paper = function() return g("GossipFrame").Background end, fill = function()
        local f = g("GossipFrame")
        title(f, "Archmage Aethas", "atlas:groupfinder-eye-frame")
        local dark = not os.getenv("PUI_BLIZZARD_PLAIN")
        f.Background:SetAtlas(dark and "QuestBG-Parchment-Accessibility4" or "QuestBG-Parchment", true)
        hide(f.FriendshipStatusBar)
        for _, k in ipairs({ "MaterialTopLeft" }) do hide(f.GreetingPanel[k]) end
        local ink = dark and { 0.8, 0.8, 0.8 } or { 0.18, 0.12, 0.06 }
        local lines = { "The wards along the coast are failing, and I have no one left to send. What do you need?", "I want to browse your goods.",
            "Tell me about the wards.", "Shadows on the Shore", "A Matter of Trust" }
        local top = 0
        local list = {}
        local box = f.GreetingPanel.ScrollBox
        for i, words in ipairs(lines) do
            local r = B.Create(i == 1 and "Frame" or "Button", nil, box, i == 1 and "GossipGreetingTextTemplate" or "GossipTitleButtonTemplate")
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -top); r:SetWidth(300); r:SetHeight(i == 1 and 66 or 22)
            top = top + (i == 1 and 66 or 22)
            if i == 1 then
                r.GreetingText:SetText(words); r.GreetingText:SetTextColor(unpack(ink))
            else
                r:SetText(words); r:GetFontString():SetTextColor(unpack(ink))
                r.Icon:SetTexture(i > 3 and "Interface\\GossipFrame\\AvailableQuestIcon" or "Interface\\GossipFrame\\GossipGossipIcon")
            end
            list[i] = r
        end
        serve(box, list)
    end }
    B.scenes.gossip2 = { window = "QuestFrame", paper = function() return g("QuestFrameDetailPanel").Bg end, fill = function()
        local f = g("QuestFrame")
        local dark = not os.getenv("PUI_BLIZZARD_PLAIN")
        title(f, "Archmage Aethas", "atlas:groupfinder-eye-frame")
        g("QuestFramePortrait"):Hide(); hide(f.AccountCompletedNotice, f.FriendshipStatusBar)
        hide("QuestFrameRewardPanel", "QuestFrameProgressPanel", "QuestFrameGreetingPanel")
        local p = g("QuestFrameDetailPanel")
        p:Show()
        p.Bg:SetAtlas(dark and "QuestBG-Parchment-Accessibility4" or "QuestBG-Parchment", true)
        for _, k in ipairs({ "MaterialTopLeft", "MaterialTopRight", "MaterialBotLeft", "MaterialBotRight", "SealMaterialBG" }) do hide(p[k]) end
        local page, info, rew = g("QuestDetailScrollChildFrame"), g("QuestInfoFrame"), g("QuestInfoRewardsFrame")
        local ink, head = dark and { 0.8, 0.8, 0.8 } or { 0.18, 0.12, 0.06 }, dark and { 1, 1, 1 } or { 0, 0, 0 }
        info:SetParent(page); info:SetAllPoints(page); info:Show()
        local at
        local function put(name, words, color, gap)
            local t = g(name)
            if words then t:SetText(words) end
            t:ClearAllPoints(); t:SetPoint("TOPLEFT", at or page, at and "BOTTOMLEFT" or "TOPLEFT", at and 0 or 10, -(gap or 5))
            t:SetTextColor(unpack(color)); t:Show(); at = t
        end
        put("QuestInfoTitleHeader", "Shadows on the Shore", head, 10)
        put("QuestInfoDescriptionText", "The tide brings more than driftwood these nights. Three of my scouts went to the lighthouse and none came back.\n\nGo there, relight the wards and bring me word of what waits in the dark.", ink)
        put("QuestInfoObjectivesHeader", nil, head, 10)
        put("QuestInfoObjectivesText", "Relight the three wards at the lighthouse and return to Archmage Aethas.", ink)
        for _, n in ipairs({ "QuestInfoQuestType", "QuestInfoRewardText", "QuestInfoRequiredMoneyText", "QuestInfoGroupSize", "QuestInfoAnchor", "QuestInfoDescriptionHeader" }) do hide(n) end
        hide("QuestInfoSealFrame", "QuestInfoSpacerFrame", "QuestInfoObjectivesFrame")
        rew:SetParent(page); rew:ClearAllPoints(); rew:SetPoint("TOPLEFT", at, "BOTTOMLEFT", 0, -10); rew:Show()
        rew.Header:SetTextColor(unpack(head))
        rew.ItemReceiveText:SetText("You will receive:"); rew.ItemReceiveText:Show(); rew.ItemReceiveText:ClearAllPoints()
        rew.ItemReceiveText:SetPoint("TOPLEFT", rew.Header, "BOTTOMLEFT", 0, -5); rew.ItemReceiveText:SetTextColor(unpack(ink))
        for _, k in ipairs({ "HonorFrame", "SkillPointFrame", "ArtifactXPFrame", "WarModeBonusFrame", "TitleFrame", "ItemHighlight", "ItemChooseText", "PlayerTitleText" }) do hide(rew[k]) end
        money(rew.MoneyFrame, 34, 12, 0)
        for i, b in ipairs({ rew.RewardButtons[1], B.Create("Button", nil, rew, "LargeQuestRewardItemButtonTemplate") }) do
            b:Show(); b:ClearAllPoints(); b:SetPoint("TOPLEFT", rew.ItemReceiveText, "BOTTOMLEFT", (i - 1) * 147, -8)
            item(b, 40 + i, 3); b.Name:SetText(i == 1 and "Lamplighter's Mantle" or "Tidewatch Signet")
            hide(b.QuestRewardContextIcon)
        end
        rew.XPFrame:ClearAllPoints(); rew.XPFrame:SetPoint("TOPLEFT", rew.RewardButtons[1], "BOTTOMLEFT", 0, -6)
        rew.XPFrame.ValueText:SetText("18,450"); rew.XPFrame.ReceiveText:SetTextColor(unpack(ink))
    end }

    ---------------------------------------------------------------- trade: mail, merchant, trade, loot
    B.scenes.mail = { window = "MailFrame", fill = function()
        title(g("MailFrame"), "Inbox", "atlas:groupfinder-eye-frame")
        local click = tabs(g("MailFrame"), { g("MailFrameTab1"), g("MailFrameTab2") }, 1)
        g("InboxFrame"):Show(); hide("SendMailFrame", "InboxTooMuchMail", "MailFrameTrialError")
        local who = { "Auction House", "Thalindra-Silvermoon", "Brann Bronzebeard", "Auction House", "The Postmaster" }
        local what = { "Auction successful: Resonant Crystal (20)", "Flasks for tonight", "From the Explorers' League", "Outbid on Tidewatch Signet", "Recovered items" }
        for i = 1, 7 do
            local row, b = g("MailItem" .. i), g("MailItem" .. i .. "Button")
            local on = i <= #who
            b:SetShown(on)
            g("MailItem" .. i .. "Sender"):SetText(on and who[i] or ""); g("MailItem" .. i .. "Subject"):SetText(on and what[i] or "")
            g("MailItem" .. i .. "ExpireTime"):SetShown(on)
            if on then
                item(b, 50 + i, i == 3 and 4 or nil)
                g("MailItem" .. i .. "ExpireTime"):SetText((31 - i * 3) .. " Days")
                hide("MailItem" .. i .. "ButtonCOD", "MailItem" .. i .. "ButtonCODBackground", "MailItem" .. i .. "ButtonCount")
                if i == 4 then g("MailItem4Sender"):SetTextColor(0.75, 0.75, 0.75); g("MailItem4Subject"):SetTextColor(0.75, 0.75, 0.75) end
            end
            row:Show()
        end
        return click
    end }
    B.scenes.mail2 = { window = "OpenMailFrame", fill = function()
        local f = g("OpenMailFrame")
        title(f, "Open Mail", "atlas:groupfinder-eye-frame")
        g("OpenMailSender").Name:SetText("Thalindra-Silvermoon"); g("OpenMailSubject"):SetText("Flasks for tonight")
        g("OpenStationeryBackgroundLeft"):SetTexture("Interface\\Stationery\\StationeryTest1"); g("OpenStationeryBackgroundRight"):SetTexture("Interface\\Stationery\\StationeryTest2")
        hide("OpenMailInvoiceFrame", "ConsortiumMailFrame")
        g("OpenMailBodyText"):SetHeight(200)
        g("OpenMailBodyText"):SetText("Four flasks and some food for the raid. Pay me back in stories.\n\nSee you at eight, and do not be late again!")
        for i = 1, 16 do
            local b = g("OpenMailAttachmentButton" .. i)
            b:SetShown(i <= 2)
            if i <= 2 then b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18 + (i - 1) * 44, 36); item(b, 60 + i, 2, i == 1 and 4 or 20) end
        end
        hide("OpenMailLetterButton", "OpenMailMoneyButton")
        g("OpenMailAttachmentText"):ClearAllPoints(); g("OpenMailAttachmentText"):SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 20, 78)
        g("OpenMailScrollFrame"):SetHeight(240)
    end }
    B.scenes.merchant = { window = "MerchantFrame", fill = function()
        local f = g("MerchantFrame")
        title(f, "Provisioner Ellen", "atlas:groupfinder-eye-frame")
        local click = tabs(f, { g("MerchantFrameTab1"), g("MerchantFrameTab2") }, 1)
        hide("BuybackBG", "MerchantMoneyBg", "MerchantItem11", "MerchantItem12", "MerchantGuildBankRepairButton", "MerchantSellAllJunkButton", "MerchantExtraCurrencyInset", "MerchantExtraCurrencyBg")
        local names = { "Refreshing Spring Water", "Thick Spider's Silk", "Lamplighter's Mantle", "Tidewatch Signet", "Rune of Second Wind",
            "Sturdy Fishing Pole", "Baked Rockfish", "Heavy Leather Straps", "Vial of Night Sands", "Compendium of Wards" }
        for i = 1, 10 do
            local row = g("MerchantItem" .. i)
            item(row.ItemButton, 70 + i, (i == 3 or i == 4) and 3 or nil, i % 4 == 1 and 5 or nil)
            row.Name:SetText(names[i])
            hide("MerchantItem" .. i .. "AltCurrencyFrame")
            money(g("MerchantItem" .. i .. "MoneyFrame"), i * 3, 40 + i, i % 2 * 5)
        end
        g("MerchantPageText"):SetText("Page 1 of 3")
        local b = g("MerchantBuyBackItem")
        if b then item(b.ItemButton, 90, 2); b.Name:SetText("Cracked Mirror"); money(g("MerchantBuyBackItemMoneyFrame"), 0, 32, 0); hide("MerchantBuyBackItemAltCurrencyFrame") end
        money(g("MerchantMoneyFrame"), 2817, 34, 12)
        return click
    end }
    B.scenes.trade = { window = "TradeFrame", fill = function()
        local f = g("TradeFrame")
        title(f, "", "atlas:groupfinder-eye-frame")
        hide("TradeHighlightPlayer", "TradeHighlightRecipient", "TradeHighlightPlayerEnchant", "TradeHighlightRecipientEnchant")
        g("TradeFramePlayerNameText"):SetText("Phoenixia"); g("TradeFrameRecipientNameText"):SetText("Thalindra")
        f.RecipientOverlay.portrait:SetAtlas("groupfinder-eye-frame")
        for i = 1, 7 do
            for _, side in ipairs({ "Player", "Recipient" }) do
                local row = "Trade" .. side .. "Item" .. i
                local b = g(row .. "ItemButton")
                local has = (side == "Player" and i <= 2) or (side == "Recipient" and i == 1)
                b.icon:SetShown(has); g(row .. "Name"):SetText(has and ("Resonant Crystal"):sub(1, 16) or "")
                if b.IconBorder then b.IconBorder:Hide() end
                if has then item(b, 100 + i, 3, 20) end
            end
        end
        g("TradeFrameTradeButton"):SetText("Trade"); g("TradeFrameTradeButton"):SetEnabled(false)
        money(g("TradeRecipientMoneyFrame"), 1500, 0, 0)
    end }
    B.scenes.loot = { window = "LootFrame", fill = function()
        local f = g("LootFrame")
        if f.TitleContainer then f.TitleContainer.TitleText:SetText("Items") elseif f.Title then f.Title:SetText("Items") end
        f:SetSize(220, 230); f.ScrollBox:SetWidth(196)
        local names, words = { "Tidewatch Signet", "Resonant Crystal", "Torn Page" }, { "Epic", "Rare", "Common" }
        rows(f.ScrollBox, "LootFrameItemElementTemplate", 3, 50, function(r, i)
            local q = ({ 4, 3, 1 })[i]
            item(r.Item, 110 + i, q); r.Text:SetText(names[i]); r.Text:SetTextColor(unpack(QUALITY[q]))
            r.QualityText:SetText(words[i]); r.QualityStripe:SetVertexColor(unpack(QUALITY[q])); r.BorderFrame:SetVertexColor(unpack(QUALITY[q]))
            hide(r.IconQuestTexture, r.HighlightNameFrame, r.PushedNameFrame)
        end, "Frame")
    end }
    B.scenes.friends = { window = "FriendsFrame", fill = function()
        local f = g("FriendsFrame")
        title(f, "Friends List")
        local list = {}
        for i = 1, 4 do list[i] = g("FriendsFrameTab" .. i) end
        local words = { "Contacts", "Who", "Raid", "Quick Join" }
        for i, t in ipairs(list) do
            t:SetText(words[i])
            if i > 1 then t:ClearAllPoints(); t:SetPoint("LEFT", list[i - 1], "RIGHT", 1, 0) end
        end
        local click = tabs(f, list, 1)
        local box = g("FriendsListFrame") and g("FriendsListFrame").ScrollBox
        if not box then return click end
        g("FriendsListFrame"):Show()
        local head = g("FriendsTabHeader").TabSystem
        head:SetSize(320, 24)
        local own = rawget(head, "__own") or {}
        rawset(head, "__own", own)
        for i, n in ipairs({ "Friends", "Recent Allies", "Recruit A Friend" }) do
            own[i] = own[i] or B.Create("Button", nil, head, "FriendsTabTemplate")
            local t = own[i]
            t:ClearAllPoints(); t:SetPoint("BOTTOMLEFT", head, "BOTTOMLEFT", (i - 1) * 101, 0); t:SetSize(100, 24)
            t.isTabOnTop = true
            hide(t.New, t.Icon, t.SquareBackground, t.SquareBackgroundActive, t.SquareBackgroundActiveGlow, t.LeftActive, t.MiddleActive, t.RightActive)
            t.isSelected = i == 1
            if i == 1 then hide(t.Left, t.Middle, t.Right); t.LeftActive:Show(); t.MiddleActive:Show(); t.RightActive:Show() end
            t.Text:SetText(n)
        end
        hide("WhoFrame", "RaidFrame", "QuickJoinFrame", "IgnoreListFrame", "RecentAlliesFrame", "RecruitAFriendFrame", "FriendsFrameBattlenetFrame")
        local who = { "Thalindra (Moonwhisper)", "Brann (Stonefist)", "Korvas", "Mirelle (Dawnpetal)", "Old Jorund" }
        local where = { "Den of Nalorakk", "Silvermoon City", "Online - Mobile", "Away - The Blinding Vale", "Last online: 2 days ago" }
        rows(box, "FriendsListButtonTemplate", 5, 34, function(r, i)
            r:Show(); r.name:SetText(who[i]); r.info:SetText(where[i])
            r.background:SetColorTexture(i == 5 and 0.588 or 0, i == 5 and 0.588 or 0.694, i == 5 and 0.588 or 0.941, 0.05)
            r.gameIcon:SetTexture(icon(120 + i)); r.gameIcon:SetShown(i ~= 5); r.travelPassButton:SetShown(i == 1 or i == 2); hide(r.summonButton)
            if i == 5 then r.name:SetTextColor(0.5, 0.5, 0.5); r.status:SetTexture("Interface\\FriendsFrame\\StatusIcon-Offline") end
        end)
        return click
    end }

    ---------------------------------------------------------------- the game menu and its questions
    B.scenes.gamemenu = { window = "GameMenuFrame", fill = function()
        local f = g("GameMenuFrame")
        for _, k in ipairs({ "NewOptionsFrame", "NewExternalEventFrame", "FrameGlow" }) do hide(f[k]) end
        if f.Header then f.Header.Text:SetText("Game Menu") end
        -- (the game's own order and numbers: MainMenuFrameTemplates.xml, GameMenuFrame.lua; the last two are Phoenix's)
        local list, top = {}, 48
        for i, part in ipairs({ { "GAMEMENU_OPTIONS", "BLIZZARD_STORE" }, { "ADDONS", "GAMEMENU_NEW_BUTTON", "HUD_EDIT_MODE_MENU", "GAMEMENU_SUPPORT",
            "MACROS" }, { "LOG_OUT", "EXIT_GAME" }, { "RETURN_TO_GAME" }, { ns.L.LAUNCHER_TITLE, ns.L.RELOAD_UI } }) do
            if i > 1 then top = top + 20 end
            for _, n in ipairs(part) do
                local b = B.Create("Button", nil, f, "MainMenuFrameButtonTemplate")
                b:ClearAllPoints(); b:SetPoint("TOP", f, "TOP", 0, -top); b:SetText(g(n) or n)
                top = top + 36
                list[b] = true
            end
        end
        f:SetSize(256, top + 34)
        rawset(f, "buttonPool", { EnumerateActive = function() return pairs(list) end })
        return function()
            local M = ns.modules.Skins
            if not os.getenv("PUI_BLIZZARD_PLAIN") then for b in pairs(list) do M.SkinMenuButton(b) end; M:SkinGameMenu(f) end
        end
    end }
    B.scenes.popups = { window = "StaticPopup1", fill = function()
        local f = g("StaticPopup1")
        f:SetSize(340, 128)
        for _, k in ipairs({ "CoverFrame", "EditBox", "GamepadSequence", "Dropdown", "MoneyFrame", "MoneyInputFrame", "ItemFrame", "DarkOverlay", "Spinner", "AlertIcon", "ExtraButton", "SubText", "ConfirmText",
            "ProgressBarFill", "Separator", "CloseButton" }) do hide(f[k]) end
        f.Text:SetText("Do you want to leave the instance group? You will not be able to come back to this run."); f.Text:SetWidth(280)
        local box = f.ButtonContainer
        box:ClearAllPoints(); box:SetPoint("BOTTOM", f, "BOTTOM", 0, 18); box:SetSize(270, 22)
        for i = 1, 4 do
            local b = box["Button" .. i]
            b:SetShown(i < 3); b:SetText(({ "Leave", "Stay" })[i] or "")
            b:ClearAllPoints(); b:SetPoint("LEFT", box, "LEFT", (i - 1) * 138, 0); b:SetSize(132, 22)
        end
        return function() if not os.getenv("PUI_BLIZZARD_PLAIN") then ns.modules.Skins:SkinPopups() end end
    end }

    B.scenes.readycheck = { window = "ReadyCheckListenerFrame", fill = function()
        local l = g("ReadyCheckListenerFrame")
        g("ReadyCheckFrame"):Show()
        l:SetSize(323, 112)
        for _, k in ipairs({ "FrameGlow", "LeftJumpHint", "RightJumpHint", "FocusJumpHint" }) do hide(l[k]) end
        l.Text:SetText("Vortexqq has initiated a ready check.")
        if l.TitleContainer then l.TitleContainer.TitleText:SetText("Ready Check") end
        if l.PortraitContainer then l.PortraitContainer.Portrait:SetAtlas("groupfinder-eye-frame") end
        return function() if not os.getenv("PUI_BLIZZARD_PLAIN") then ns.modules.Skins:SkinPopups() end end
    end }
    B.scenes.book = { window = "ItemTextFrame", fill = function()
        local f = g("ItemTextFrame")
        for _, k in ipairs({ "ItemTextMaterialTopLeft", "ItemTextMaterialTopRight", "ItemTextMaterialBotLeft", "ItemTextMaterialBotRight",
            "ItemTextStatusBar", "GamepadItemTextPrevPageButton", "GamepadItemTextNextPageButton" }) do hide(g(k)) end
        f.TitleContainer.TitleText:SetText("A Letter from the Lighthouse")
        g("ItemTextCurrentPage"):SetText("Page 1")
        local light = not os.getenv("PUI_BLIZZARD_PLAIN")
        g("ItemTextFramePageBg"):SetAtlas(light and "QuestBG-Parchment-Accessibility4" or "QuestBG-Parchment")
        local t = g("ItemTextPageText")
        t:SetPoint("TOPLEFT", 18, -15); t:SetSize(270, 304)
        local c = light and { 1, 1, 1 } or { 0.18, 0.12, 0.06 }
        for _, tag in ipairs({ "P", "H1", "H2", "H3" }) do t:SetTextColor(tag, c[1], c[2], c[3]) end
        t:SetText("The lamp has burned every night since the harbour closed, and not one ship has answered it.\n\n"
            .. "If this reaches you, bring oil, rope and someone who can climb. The stair is gone above the third landing.")
    end }

    ---------------------------------------------------------------- achievements
    B.scenes.achievements = { window = "AchievementFrame", fill = function()
        local f = g("AchievementFrame")
        f:SetWidth(768)
        local list = { g("AchievementFrameTab1"), g("AchievementFrameTab2"), g("AchievementFrameTab3") }
        for i = 2, 3 do list[i]:ClearAllPoints(); list[i]:SetPoint("LEFT", list[i - 1], "RIGHT", -5, 0) end
        local click = tabs(f, list, 1)
        hide("AchievementFrameSummary", "AchievementFrameStats", "AchievementFrameComparison", "AchievementFrameAchievementsFeatOfStrengthText", f.SearchPreviewContainer, f.SearchResults,
            "AchievementFrameGuildEmblemLeft", "AchievementFrameGuildEmblemRight", f.HeaderDetails.Back)
        g("AchievementFrameAchievements"):Show()
        f.Header.Points:SetText("24,315")
        local names = { "Summary", "Characters", "Quests", "Exploration", "Midnight", "Player vs. Player", "Dungeons & Raids", "Professions", "Reputation", "World Events", "Collections" }
        rows(g("AchievementFrameCategories").ScrollBox, "AchievementCategoryTemplate", #names, 24, function(r, i)
            r.Button:SetWidth(i == 5 and 150 or 165); r.Button.Label:SetText(names[i])
            r.Button.Label:SetFontObject(i == 5 and "GameFontHighlight" or "GameFontNormal")
            rawset(r, "GetElementData", function() return { selected = i == 5 } end)
        end, "Frame")
        local won = { "Keystone Hero: Den of Nalorakk", "Lamplighter of the Coast", "Glory of the Tidewatch Raider", "A Farewell to Wards" }
        local what = { "Complete Den of Nalorakk at Mythic Level 15 or higher, within the time limit.", "Light every beacon between Silvermoon and the Blinding Vale.",
            "Complete the raid achievements listed below.", "Relight 500 wards." }
        rows(g("AchievementFrameAchievements").ScrollBox, "AchievementTemplate", 4, 86, function(r, i)
            r:SetHeight(84)
            local done = i < 3
            r.completed = done
            r.Icon.texture:SetTexture(icon(130 + i)); if not done then r.Icon.texture:SetVertexColor(0.55, 0.55, 0.55) end
            r.Label:SetText(won[i]); r.Description:SetText(what[i]); r.Description:SetWidth(300)
            r.Shield.Points:SetText(i * 5); r.Shield.DateCompleted:SetText("12/21/26"); r.Shield.DateCompleted:SetShown(done)
            r.Shield.Icon:SetTexCoord(0, 0.5, done and 0 or 0.5, done and 0.5 or 1)
            if done then r.Description:SetTextColor(0, 0, 0) else r.Label:SetTextColor(0.65, 0.65, 0.65); r.Description:SetTextColor(1, 1, 1) end
            r.TitleBar:SetTexCoord(0, 1, done and 0.66015625 or 0.91796875, done and 0.73828125 or 0.99609375)
            hide(r.Highlight, r.Tabard, r.Tracked, r.Check, r.HiddenDescription, r.PlusMinus)
            if i == 1 then r.Reward:SetText("Title: the Lamplighter"); r.Reward:Show(); r.RewardBackground:Show() end
        end)
        return click
    end }

    ---------------------------------------------------------------- collections, spells, the adventure guide
    B.scenes.collections = { window = "CollectionsJournal", fill = function()
        local f, mj = g("CollectionsJournal"), g("MountJournal")
        title(f, "Mounts", "atlas:groupfinder-eye-frame")
        local list, t = {}, f.TabContainer or f
        for i, k in ipairs({ "MountsTab", "PetsTab", "ToysTab", "HeirloomsTab", "WardrobeTab", "WarbandScenesTab" }) do
            list[i] = t[k] or g("CollectionsJournalTab" .. i)
            if list[i] then
                list[i]:ClearAllPoints()
                if i == 1 then list[i]:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 11, 2) else list[i]:SetPoint("LEFT", list[i - 1], "RIGHT", 1, 0) end
            end
        end
        local click = list[1].SelectedTexture and function() end or tabs(f, list, 1) -- (Forever: on the window's side)
        hide("PetJournal", "ToyBox", "HeirloomsJournal", "WardrobeCollectionFrame", "WarbandSceneJournal", "WardrobeTransmogFrame", f.TabIndicators)
        mj:Show()
        for _, k in ipairs({ "SlotRequirementLabel", "SuppressedMountEquipmentButton" }) do hide(mj.BottomLeftInset and mj.BottomLeftInset[k]) end
        if mj.BottomLeftInset and mj.BottomLeftInset.SlotLabel then mj.BottomLeftInset.SlotLabel:SetText("Comfortable Rider's Barding") end
        hide(mj.MountDisplay.NoMounts, mj.MountDisplay.NoMountsTex, mj.DynamicFlightFlyoutPopup)
        if mj.MountDisplay.ModelScene then for _, c in ipairs({ mj.MountDisplay.ModelScene:GetChildren() }) do c:Hide() end end
        mj.MountDisplay.YesMountsTex:SetTexCoord(0, 0.78515625, 0, 1)
        if mj.MountCount then mj.MountCount.Label:SetText("Total Mounts"); mj.MountCount.Count:SetText("412") end
        local info = mj.MountDisplay.InfoButton
        if info then info.Name:SetText("Lamplighter's Moth"); info.Source:SetText("Drop: The Tidewatcher"); info.Lore:SetText("It finds its way home by the light of the last ward."); info.Icon:SetTexture(icon(140)) end
        local names = { "Alabaster Hyena", "Armored Bloodwing", "Ashes of Al'ar", "Brown Horse", "Lamplighter's Moth", "Reins of the Grand Expedition Yak", "Swift Spectral Tiger", "Tidewatch Strider" }
        rows(mj.ScrollBox, "MountListButtonTemplate", #names, 46, function(r, i)
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", mj.ScrollBox, "TOPLEFT", 44, -(i - 1) * 46); r:SetWidth(208)
            r.name:SetText(names[i]); r.icon:SetTexture(icon(140 + i)); r.background:SetAtlas("PetList-ButtonBackground", false)
            r.selectedTexture:SetShown(i == 5); r.favorite:SetShown(i == 3); hide(r.new, r.newGlow, r.factionIcon, r.DragButton.ActiveTexture)
            if i > 6 then r.name:SetTextColor(0.5, 0.5, 0.5) end
        end)
        return click
    end }
    local function spells(page)
        local f = g("PlayerSpellsFrame")
        title(f, page == "TalentsFrame" and "Talents" or "Spellbook", "atlas:groupfinder-eye-frame")
        for _, k in ipairs({ "SpecFrame", "TalentsFrame", "SpellBookFrame" }) do f[k]:SetShown(k == page) end
        local sys, names, list = f.TabSystem, { "Specialization", "Talents", "Spellbook" }, {}
        for _, t in ipairs(rawget(sys, "tabs") or {}) do t:Hide() end -- (of the scene before)
        for i, n in ipairs(names) do
            local t = B.Create("Button", nil, sys, "TabSystemButtonTemplate")
            t.Text:SetText(n); t:SetWidth(100)
            t:SetPoint("TOPLEFT", i == 1 and sys or list[i - 1], i == 1 and "TOPLEFT" or "TOPRIGHT", i == 1 and 0 or 1, 0)
            local open = (page == "SpellBookFrame" and i == 3) or (page == "TalentsFrame" and i == 2)
            rawset(t, "isSelected", open)
            for _, k in ipairs({ "Left", "Middle", "Right" }) do t[k]:SetShown(not open); t[k .. "Active"]:SetShown(open) end
            t:SetEnabled(not open)
            list[i] = t
        end
        rawset(sys, "tabs", list); sys:SetSize(310, 32)
        return f, list
    end
    B.scenes.spellbook = { window = "PlayerSpellsFrame", fill = function()
        local f = spells("SpellBookFrame")
        local sb = f.SpellBookFrame
        hide(sb.BookBGHalved, sb.SearchPreviewContainer, sb.SearchBoxIcon, sb.PreviousCategoryIcon, sb.NextCategoryIcon, sb.SettingsTopFaceIcon, sb.BookCornerFlipbook)
        local view = sb.PagedSpellsFrame.View1
        for side = 0, 1 do
            local head = B.Create("Frame", nil, view, "SpellBookHeaderTemplate")
            head:SetPoint("TOPLEFT", sb, "TOPLEFT", 90 + side * 800, -100); head:SetSize(640, 60)
            head.Text:SetText(side == 0 and "Mage" or "Fire")
            for i = 0, 11 do
                local s = B.Create("Frame", nil, view, "SpellBookItemTemplate")
                s:ClearAllPoints(); s:SetPoint("TOPLEFT", head, "BOTTOMLEFT", (i % 3) * 226, -20 - math.floor(i / 3) * 78)
                s.TextContainer.Name:SetText(({ "Fireball", "Pyroblast", "Fire Blast", "Phoenix Flames", "Combustion", "Blazing Barrier" })[i % 6 + 1])
                s.TextContainer.SubName:SetText(i % 5 == 4 and "Passive" or ""); hide(s.TextContainer.RequiredLevel)
                s.Button.Icon:SetTexture(icon(160 + i)); s.Button.Border:SetAtlas("spellbook-item-iconframe", true); s.Button.Border:SetPoint("CENTER")
            end
        end
        return function() end
    end }
    B.scenes.talents = { window = "PlayerSpellsFrame", fill = function()
        local f = spells("TalentsFrame")
        local t = f.TalentsFrame
        for _, k in ipairs({ "Background", "OverlayBackgroundRight", "OverlayBackgroundMid" }) do t[k]:SetAtlas("talents-background-mage-fire", true) end
        for _, k in ipairs({ "Clouds1", "Clouds2", "AirParticlesClose", "AirParticlesFar", "ActivationExpandFx", "ActivationClassFx", "ActivationClassFx2", "ActivationClassFx3", "ActivationClassFx4",
            "ActivationTitansFX", "SearchPreviewContainer", "InspectCopyButton", "PvPTalentList", "UndoButton" }) do hide(t[k]) end
    end }
    B.scenes.journal = { window = "EncounterJournal", fill = function()
        local f = g("EncounterJournal")
        title(f, "Adventure Guide", "atlas:groupfinder-eye-frame")
        hide(f.searchResults, f.encounter, f.MonthlyActivitiesFrame, f.JourneysFrame, f.suggestFrame, f.LootJournalItems, f.LootJournal, f.LootJournalViewDropdown, f.TutorialsFrame)
        local s = f.instanceSelect
        s.ExpansionDropdown:ClearAllPoints(); s.ExpansionDropdown:SetPoint("TOPRIGHT", s, "TOPRIGHT", -24, -12); s.ExpansionDropdown:SetWidth(160)
        if s.ExpansionDropdown.Text then s.ExpansionDropdown.Text:SetText("Midnight") end
        s:Show(); s.Title:SetText("Dungeons"); s.evergreenBg:Hide(); s.bg:SetTexture("Interface\\EncounterJournal\\UI-EJ-Cataclysm"); s.bg:SetAllPoints(s)
        local list = {}
        for _, c in ipairs({ f:GetChildren() }) do if type(rawget(c, "LeftActive")) == "table" then list[#list + 1] = c end end
        for i, t in ipairs(list) do if i > 1 then t:ClearAllPoints(); t:SetPoint("LEFT", list[i - 1], "RIGHT", 1, 0) end end
        local click = tabs(f, list, 4)
        local bar = f.navBar
        for i = 2, #(rawget(bar, "navList") or {}) do bar.navList[i]:Hide() end -- (of an earlier picture)
        rawset(bar, "navList", { bar.home }); hide(bar.overflow)
        bar.home:SetText("Home"); bar.home:ClearAllPoints(); bar.home:SetPoint("LEFT", bar, "LEFT", 0, 0); bar.home:SetWidth(66)
        local names = { "Den of Nalorakk", "Temple of Sethraliss", "The Blinding Vale", "Ruby Life Pools", "Murder Row", "Magisters' Terrace", "Voidscar Arena", "Windrunner Spire" }
        local box, tiles = s.ScrollBox, {}
        for i, n in ipairs(names) do
            local b = B.Create("Button", nil, box, "EncounterInstanceButtonTemplate")
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", box, "TOPLEFT", ((i - 1) % 4) * 184, -math.floor((i - 1) / 4) * 110); b:Show()
            b.name:SetText(n); b.bgImage:SetTexture(icon(180 + i))
            tiles[i] = b
        end
        serve(box, tiles)
        return click
    end }
    B.scenes.journal_boss = { window = "EncounterJournal", fill = function()
        local click = B.scenes.journal.fill()
        local f = g("EncounterJournal")
        hide(f.instanceSelect)
        local e = f.encounter
        e:Show(); hide(e.instance); e.info:Show()
        local i = e.info
        for _, k in ipairs({ "overviewScroll", "detailsScroll", "model", "rightShadow" }) do hide(i[k]) end
        for n, k in ipairs({ "overviewTab", "lootTab", "bossTab", "modelTab" }) do i[k].selected:SetShown(n == 2); i[k].unselected:SetShown(n ~= 2) end
        local step = B.Create("Button", nil, f.navBar, "NavButtonTemplate")
        step:SetText("Den of Nalorakk"); step:SetPoint("LEFT", f.navBar.home, "RIGHT", 0, 0); step:SetWidth(120); f.navBar.navList[2] = step
        for _, b in ipairs(i.creatureButtons or {}) do b:Hide() end
        i.LootContainer:Show()
        i.instanceButton.icon:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask"); i.instanceButton.icon:SetTexture(icon(90))
        i.encounterTitle:SetText("Loot"); i.instanceTitle:SetText("Den of Nalorakk")
        i.instanceTitle:ClearAllPoints(); i.instanceTitle:SetPoint("TOPLEFT", i, "TOPLEFT", 65, -20)
        rows(i.BossesScrollBox, "EncounterBossButtonTemplate", 4, 62, function(r, n)
            r:Show(); r:SetHeight(55); r:SetText(({ "Nalorakk", "The Hoarfrost Twins", "Avatar of the Bear", "Warlord Sezz'jin" })[n]); hide(r.DefeatedOverlay)
        end)
        if i.LootContainer.ScrollBox then
            rows(i.LootContainer.ScrollBox, "EncounterItemTemplate", 6, 52, function(r, n)
                r:SetHeight(45); r.icon:SetTexture(icon(200 + n)); r.name:SetText(({ "Bearhide Shoulders", "Frostbound Signet", "Claw of the Den", "Hoarfrost Wraps", "Drums of the Bear", "Sezz'jin's Oath" })[n])
                r.name:SetTextColor(0.64, 0.21, 0.93); r.slot:SetText("Shoulder"); r.armorType:SetText("Leather"); hide(r.boss, r.bossTexture)
            end)
        end
        return click
    end }

    B.scenes.calendar = { window = "CalendarFrame", fill = function()
        local f = g("CalendarFrame")
        hide("CalendarViewHolidayFrame", "CalendarViewRaidFrame", "CalendarViewEventFrame", "CalendarCreateEventFrame", "CalendarMassInviteFrame", "CalendarTexturePickerFrame", "CalendarClassButtonContainer",
            "CalendarEventPickerFrame")
        g("CalendarMonthName"):SetText("December"); g("CalendarYearName"):SetText("2026")
        for i, d in ipairs({ "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday", "Monday" }) do g("CalendarWeekday" .. i .. "Name"):SetText(d) end
        for i = 1, 42 do
            local n = "CalendarDayButton" .. i
            local b = B.Create("Button", n, f, "CalendarDayButtonTemplate")
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", g("CalendarWeekday1Background"), "BOTTOMLEFT", ((i - 1) % 7) * 91, -math.floor((i - 1) / 7) * 91)
            local tex = b:GetNormalTexture(); tex:SetTexCoord((i % 4) * 0.25, (i % 4) * 0.25 + 0.177, 0, 0.355)
            g(n .. "DateFrameDate"):SetText(tostring((i - 2) % 31 + 1))
            hide(n .. "EventTexture", n .. "EventBackgroundTexture", n .. "PendingInviteTexture", n .. "OverlayFrame", n .. "MoreEventsButton")
            g(n .. "DarkFrame"):SetShown(i > 32 or i < 2)
            if i % 9 == 4 then
                local e = B.Create("Button", n .. "EventButton1", b, "CalendarDayEventButtonTemplate")
                e:SetPoint("BOTTOM", b, "BOTTOM", 0, 6); e:Show(); g(n .. "EventButton1Text1"):SetText("Raid night"); g(n .. "EventButton1Text2"):SetText("20:00")
            end
        end
        local today = g("CalendarTodayFrame")
        today:Show(); today:ClearAllPoints(); today:SetPoint("CENTER", g("CalendarDayButton25"), "CENTER", 0, 0)
    end }

    ---------------------------------------------------------------- the market and the workshop
    B.scenes.auction = { window = "AuctionHouseFrame", fill = function()
        local f = g("AuctionHouseFrame")
        title(f, "Auction House", "atlas:groupfinder-eye-frame")
        for _, k in ipairs({ "WoWTokenResults", "CommoditiesBuyFrame", "ItemBuyFrame", "ItemSellFrame", "ItemSellList", "CommoditiesSellFrame", "CommoditiesSellList", "WoWTokenSellFrame",
            "AuctionsFrame", "DialogOverlay", "BuyDialog", "DummyMoneyDisplayFrame" }) do hide(f[k]) end
        local click = tabs(f, { f.BuyTab, f.SellTab, f.AuctionsTab }, 1)
        f.SearchBar:Show(); f.CategoriesList:Show(); f.BrowseResultsFrame:Show()
        f.SearchBar.SearchButton:SetText("Search")
        local cats = { "WoW Token", "Weapons", "Armor", "Containers", "Gems", "Item Enhancements", "Consumables", "Glyphs", "Trade Goods", "Recipes", "Profession Equipment", "Battle Pets", "Quest Items", "Miscellaneous" }
        rows(f.CategoriesList.ScrollBox, "AuctionCategoryButtonTemplate", #cats, 21, function(r, i)
            r:SetWidth(132); r:SetText(cats[i]); r.Lines:Hide(); r.SelectedTexture:SetShown(i == 9)
        end)
        local list = f.BrowseResultsFrame.ItemList
        hide(list.LoadingSpinner, list.ResultsText)
        local x = 0
        for i, h in ipairs({ { "Current Bid", 140 }, { "Name", 330 }, { "Available", 100 } }) do
            local b = B.Create("Button", nil, list.HeaderContainer, "AuctionHouseTableHeaderStringTemplate")
            b:SetPoint("TOPLEFT", list.HeaderContainer, "TOPLEFT", x, 0); b:SetSize(h[2], 19); b:SetText(h[1]); b.Arrow:SetShown(i == 1); x = x + h[2]
        end
        rows(list.ScrollBox, "AuctionHouseItemListLineTemplate", 12, 20, function(r, i)
            r.NormalTexture:SetAtlas(i % 2 == 0 and "auctionhouse-rowstripe-2" or "auctionhouse-rowstripe-1"); r.SelectedHighlight:SetShown(i == 3)
            local name = r:CreateFontString(nil, "ARTWORK", "Number14FontWhite"); name:SetFontObject("Number14FontWhite")
            name:SetPoint("LEFT", r, "LEFT", 170, 0); name:SetText(({ "Resonant Crystal", "Tidewatch Signet", "Lamplighter's Mantle", "Heavy Leather Straps" })[i % 4 + 1]); name:SetTextColor(unpack(QUALITY[i % 4 + 1]))
            local price = r:CreateFontString(nil, "ARTWORK"); price:SetFontObject("Number14FontWhite"); price:SetPoint("RIGHT", r, "LEFT", 130, 0); price:SetText((i * 37) .. " 50")
        end)
        return click
    end }
    B.scenes.professions = { window = "ProfessionsFrame", fill = function()
        local f = g("ProfessionsFrame")
        f:SetWidth(942)
        title(f, "Blacksmithing", "atlas:groupfinder-eye-frame")
        hide(f.SpecPage, f.OrdersPage)
        local p = f.CraftingPage
        p:Show(); p:SetAllPoints(f)
        for _, k in ipairs({ "ConcentrationDisplay", "TutorialButton", "MinimizedSearchBox", "MinimizedSearchResults", "GamepadCreateMultiple", "GuildFrame", "CraftingOutputLog", "Prof1ToolSlot", "Prof1Gear0Slot",
            "Prof1Gear1Slot", "CookingToolSlot", "CookingGear0Slot", "FishingToolSlot" }) do hide(p[k]) end
        for i, k in ipairs({ "Prof0ToolSlot", "Prof0Gear0Slot", "Prof0Gear1Slot" }) do if p[k] then item(p[k], 220 + i, 3) end end
        p.RankBar.Rank.Text:SetText("Midnight Blacksmithing 87/100"); p.RankBar.Fill:SetAtlas("Skillbar_Fill_Flipbook_Blacksmithing"); p.RankBar.Fill:SetWidth(380); hide(p.RankBar.Flare)
        local list = p.RecipeList
        local names = { "Weapons", "Tidewatch Blade", "Lamplighter's Maul", "Warded Dagger", "Armor", "Plated Mantle", "Coastguard Greaves", "Signet Band", "Tools", "Master's Hammer" }
        local lines, top = {}, 0
        for i, n in ipairs(names) do
            local head = i == 1 or i == 5 or i == 9
            local r = B.Create("Button", nil, list.ScrollBox, head and "ProfessionsRecipeListCategoryTemplate" or "ProfessionsRecipeListRecipeTemplate")
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", list.ScrollBox, "TOPLEFT", head and 0 or 20, -top); r:SetPoint("RIGHT", list.ScrollBox, "RIGHT", 0, 0); r:SetHeight(head and 25 or 20)
            top = top + (head and 27 or 20)
            if head then r:SetText(n); hide(r.RankBar) else
                r.Label:SetText(n); r.SelectedOverlay:SetShown(i == 2); r.Count:SetText(i == 2 and " [4]" or ""); hide(r.LockedIcon, r.SkillUps)
            end
            lines[i] = r
        end
        serve(list.ScrollBox, lines)
        local s = p.SchematicForm
        s:SetSize(655, 553); s:Show()
        if s.Background then s.Background:SetAtlas("Professions-Recipe-Background-Blacksmithing"); s.Background:SetAllPoints(s); s.Background:Show() end
        s.OutputText:SetText("Tidewatch Blade"); s.OutputText:SetTextColor(unpack(QUALITY[4])); s.OutputIcon.Icon:SetTexture(icon(230))
        s.Description:SetText("Forged in the light of the last ward.")
        for _, k in ipairs({ "RecraftingOutputText", "RecraftingDescription", "OutputSubText", "RequiredTools", "RecraftingRequiredTools", "Cooldown", "MinimizedCooldown", "FavoriteButton", "QualityDialog",
            "OptionalReagents", "FinishingReagents", "Concentrate", "Stars", "RecipeLevelBar", "RecipeLevelDropdown", "RecipeSourceButton", "MinimalBackground" }) do hide(s[k]) end
        if p.CreateButton then p.CreateButton:SetText("Create") end
        if p.CreateAllButton then p.CreateAllButton:SetText("Create All [4]") end
    end }

    ---------------------------------------------------------------- people, war and the options
    B.scenes.communities = { window = "CommunitiesFrame", fill = function()
        local f = g("CommunitiesFrame")
        title(f, "Keepers of the Last Ward", "atlas:groupfinder-eye-frame")
        for _, k in ipairs({ "ApplicantList", "PostingExpirationText", "GuildFinderFrame", "CommunityFinderFrame", "Chat", "ChatEditBox", "InvitationFrame", "ClubFinderInvitationFrame", "TicketFrame",
            "GuildBenefitsFrame", "GuildDetailsFrame", "GuildPreferredPlaySettingsFrame", "GuildNameAlertFrame", "GuildNameChangeFrame", "CommunityNameChangeFrame", "GuildPostingChangeFrame", "PortraitOverlay",
            "StreamDropdown", "CommunityMemberListDropdown", "VoiceChatHeadset", "CommunitiesCalendarButton", "AddToChatButton", "RecruitmentDialog", "NotificationSettingsDialog", "EditStreamDialog",
            "CommunitiesListDropdown", "CommunitiesControlFrame" }) do hide(f[k]) end
        for i, k in ipairs({ "ChatTab", "RosterTab", "GuildBenefitsTab", "GuildInfoTab" }) do local t = f[k]; if t then t:Show(); if t.Icon then t.Icon:SetTexture(icon(240 + i)) end end end
        local list = f.CommunitiesList
        rows(list.ScrollBox, "CommunitiesListEntryTemplate", 3, 68, function(r, i)
            r:SetWidth(166); r.Name:SetText(({ "Keepers of the Last Ward", "Moonlit Raiders", "Add / Join Community" })[i]); r.Selection:SetShown(i == 1)
            r.Icon:SetTexture(icon(250 + i)); hide(r.GuildTabardBackground, r.GuildTabardEmblem, r.GuildTabardBorder, r.InvitationIcon, r.FavoriteIcon, r.UnreadNotificationIcon, r.NewCommunityFlash)
            r.Background:SetTexCoord(0.00390625, 0.87890625, 0.75195313, 0.83007813); r.Selection:SetTexCoord(0.00390625, 0.87890625, 0.59179688, 0.66992188)
        end)
        local m = f.MemberList
        m:ClearAllPoints(); m:SetPoint("TOPLEFT", list, "TOPRIGHT", 26, -60); m:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -26, 28)
        m.MemberCount:SetText("8/214 Online"); hide(m.Spinner); m.ShowOfflineButton:Show(); m.ColumnDisplay:Show()
        local names = { "Thalindra", "Brann", "Korvas", "Mirelle", "Jorund", "Sezzara", "Lampwick", "Phoenixia" }
        rows(m.ScrollBox, "CommunitiesMemberListEntryTemplate", 8, 20, function(r, i)
            r.Level:SetText("90"); r.NameFrame.Name:SetText(names[i]); r.NameFrame.Name:SetTextColor(0.25, 0.78, 0.92); r.NameFrame:ClearAllPoints(); r.NameFrame:SetPoint("LEFT", r, "LEFT", 80, 0)
            r.Class:SetTexCoord(0.25, 0.49, 0, 0.25); r.Zone:SetText("Silvermoon City"); r.Rank:SetText(i == 1 and "Guild Master" or "Keeper"); r.Rank:ClearAllPoints(); r.Rank:SetPoint("LEFT", r, "LEFT", 330, 0)
            r.Note:SetText("Raid lead"); r.Note:SetShown(i == 1)
            hide(r.VoiceChatStatusIcon, r.SelfDeafenButton, r.SelfMuteButton, r.MemberMuteButton, r.CancelInvitationButton, r.ProfessionHeader, r.FactionButton, r.NameFrame.PresenceIcon, r.NameFrame.RankIcon, r.GuildInfo)
        end)
    end }
    B.scenes.pvp = { window = "PVEFrame", fill = function()
        local f = g("PVEFrame")
        title(f, "Player vs. Player", "atlas:groupfinder-eye-frame")
        f:SetWidth(749)
        local click = tabs(f, { f.tab1, f.tab2, f.tab3 }, 2)
        hide("GroupFinderFrame", "ChallengesFrame", "ScenarioFinderFrame", "ConquestFrame", "TrainingGroundsFrame", "PlunderstormFrame", "LFGListPVPStub")
        local q = g("PVPQueueFrame")
        g("PVPUIFrame"):Show(); g("HonorFrame"):Show(); hide(q.PrestigePortrait, q.PrestigeLevelDialog, q.NewSeasonPopup)
        for i, n in ipairs({ "Quick Match", "Rated", "Premade Groups", "Training Grounds" }) do
            local b = q["CategoryButton" .. i]
            if b then
                b.Name:SetText(n); b.Icon:SetTexture("Interface\\Icons\\INV_Helmet_08"); b.Background:SetTexCoord(0.00390625, 0.87890625, i == 1 and 0.59179688 or 0.75195313, i == 1 and 0.66992188 or 0.83007813)
                if i > 1 then b:ClearAllPoints(); b:SetPoint("TOP", q["CategoryButton" .. (i - 1)], "BOTTOM", 0, -30) end
            end
        end
        hide(q.CategoryButton5)
        local h = g("HonorFrame")
        hide(h.SpecificScrollBox, h.SpecificScrollBar); h.BonusFrame:Show(); hide(h.ConquestBar.Lock)
        for i, k in ipairs({ "RandomBGButton", "RandomEpicBGButton", "Arena1Button", "BrawlButton" }) do
            local b = h.BonusFrame[k]
            b:SetHeight(70); b.Anchor:SetHeight(70); b.Title:SetText(({ "Random Battleground", "Random Epic Battleground", "Arena Skirmish", "PvP Brawl: Deepwind Dunk" })[i]); b.SelectedTexture:SetShown(i == 1)
        end
        hide(h.BonusFrame.BrawlButton2)
        return click
    end }
    B.scenes.settings = { window = "SettingsPanel", fill = function()
        local f = g("SettingsPanel")
        hide(f.InputBlocker, f.QuestTextPreview, f.AccessibilityFontPreview)
        for i, t in ipairs({ f.GameTab, f.AddOnsTab }) do
            t.Text:SetText(i == 1 and "Game" or "AddOns")
            for _, k in ipairs({ "Left", "Right", "Middle" }) do t[k]:SetAtlas((k == "Middle" and "_" or "") .. "Options_Tab_" .. (i == 1 and "Active_" or "") .. k, true) end
            rawset(t, "IsSelected", function() return i == 1 end); t.Text:SetPoint("BOTTOM", t, "BOTTOM", 0, i == 1 and 6 or 4); t:SetWidth(100)
        end
        f.CloseButton:SetText("Close"); f.ApplyButton:SetText("Apply"); f.ApplyButton:SetEnabled(false)
        if f.NineSlice and f.NineSlice.Text then f.NineSlice.Text:SetText("Options") end
        local names = { "Gameplay", "Controls", "Interface", "Action Bars", "Combat", "Social", "Keybindings", "Accessibility", "General", "Interface", "System", "Graphics", "Audio" }
        f.CategoryList.ScrollBox:ClearAllPoints(); f.CategoryList.ScrollBox:SetPoint("TOPLEFT", f.CategoryList, "TOPLEFT", 0, 0); f.CategoryList.ScrollBox:SetPoint("BOTTOMRIGHT", f.CategoryList, "BOTTOMRIGHT", -20, 0)
        rows(f.CategoryList.ScrollBox, "SettingsCategoryListButtonTemplate", #names, 21, function(r, i)
            r.Label:SetText(names[i]); hide(r.Toggle)
            r.Texture:SetAtlas("Options_List_Active", true); r.Texture:SetShown(i == 3); if i == 3 then r.Label:SetFontObject("GameFontHighlight") end
        end)
        local list = f.Container.SettingsList
        list.Header.Title:SetText("Interface"); list.Header.DefaultsButton:SetText("Defaults"); hide(f.Container.SettingsCanvas)
        list.ScrollBox:ClearAllPoints(); list.ScrollBox:SetPoint("TOPLEFT", list.Header, "BOTTOMLEFT", 0, 0); list.ScrollBox:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", -20, 0)
        local words = { "My Name", "NPC Names", "Show Tutorials", "Chat Bubbles", "Status Text", "Raid Frames: Keep Groups Together" }
        rows(list.ScrollBox, "SettingsListElementTemplate", #words, 40, function(r, i)
            r:SetHeight(26); r.Text:SetText(words[i]); r.Text:ClearAllPoints(); r.Text:SetPoint("LEFT", r, "LEFT", 37, 0)
            if i % 3 ~= 2 then
                local c = B.Create("CheckButton", nil, r, "SettingsCheckboxTemplate"); c:SetPoint("LEFT", r, "CENTER", -80, 0); rawset(c, "__checked", i ~= 3)
                if c:GetCheckedTexture() then c:GetCheckedTexture():SetShown(i ~= 3) end
            else
                local d = B.Create("Button", nil, r, "WowStyle2DropdownTemplate"); d:SetPoint("LEFT", r, "CENTER", -80, 0); d:SetWidth(200)
                if d.Text then d.Text:SetText("Hostile units") end
            end
        end, "Frame")
    end }

    ---------------------------------------------------------------- the map, and the windows WoW Forever has of its own
    B.margin = { WorldMapFrame = 56 } -- (the tabs at a window's side stand outside it: they belong in the picture)
    local U = { g = g, icon = icon, title = title, tabs = tabs, rows = rows, serve = serve, hide = hide, item = item, money = money }
    dofile((ctx.root or ".") .. "/tools/smoke/blizzard_map.lua")(B, ctx, U)
    if ns.flavor == "forever" then dofile((ctx.root or ".") .. "/tools/smoke/blizzard_camelot.lua")(B, ctx, U) end
    dofile((ctx.root or ".") .. "/tools/smoke/blizzard_bags.lua")(B, ctx, U)

    ---------------------------------------------------------------- every other window, as its XML leaves it (no rows)
    local LOOSE = { MacroFrame = true, PetitionFrame = true, TimeManagerFrame = true } -- (a picture of their own in the corner)
    local drawn = {}
    for _, s in pairs(B.scenes) do drawn[s.window] = true end
    for _, n in ipairs({ "LFGListingFrame", "LFGBrowseFrame", "LFGWhoListFrame" }) do drawn[n] = true end -- (pages of one window)
    local list = { { frames = { "TransmogFrame" } } } -- (dressed by a file of its own)
    for _, e in ipairs(ns.modules.Skins.WINDOWS) do list[#list + 1] = e end
    for _, e in ipairs(list) do
        for _, n in ipairs(e.frames) do
            if not drawn[n] then
                B.scenes[n:lower()] = { window = n, fill = function()
                    local f = g(n)
                    if (f:GetWidth() or 0) < 10 then f:SetSize(420, 420) end
                    title(f, (n:gsub("Frame$", ""):gsub("(%l)(%u)", "%1 %2")), not LOOSE[n] and "atlas:groupfinder-eye-frame" or nil)
                    if n == "AddonList" then hide(f.PortraitContainer) end -- (ButtonFrameTemplate_HidePortrait)
                    -- its rows of tabs, wherever they are: the first of each is the open one
                    local clicks, rowsOf = {}, {}
                    local function look(p)
                        for _, c in ipairs({ p:GetChildren() }) do
                            if rawget(c, "LeftActive") then
                                if not rowsOf[p] then rowsOf[p] = {}; clicks[#clicks + 1] = p end
                                table.insert(rowsOf[p], c)
                            else look(c) end
                        end
                    end
                    look(f)
                    for i, p in ipairs(clicks) do clicks[i] = tabs(p, rowsOf[p], 1) end
                    return function() for _, click in ipairs(clicks) do click() end end
                end }
            end
        end
    end
    B.scenes.inspect = B.scenes.inspect or { window = "InspectFrame", fill = function()
        title(g("InspectFrame"), "Thalindra", "atlas:groupfinder-eye-frame")
        hide("InspectPVPFrame", "InspectGuildFrame")
        g("InspectPaperDollFrame").ViewButton:SetWidth(150)
        return tabs(g("InspectFrame"), { g("InspectFrameTab1"), g("InspectFrameTab2"), g("InspectFrameTab3") }, 1)
    end }
    B.scenes.inspectframe = nil

    ---------------------------------------------------------------- the pictures
    local want = os.getenv("PUI_SHOT_BLIZZARD")
    B.Build()
    dofile((ctx.root or ".") .. "/tools/smoke/blizzard_pages.lua")(B, ctx, U)
    local M = ns.modules.Skins
    local order = {}
    for name in pairs(B.scenes) do order[#order + 1] = name end
    table.sort(order)
    local plain, check, art = os.getenv("PUI_BLIZZARD_PLAIN"), os.getenv("PUI_BLIZZARD_CHECK"), os.getenv("PUI_BLIZZARD_ART")
    local C = (check or art) and dofile((ctx.root or ".") .. "/tools/smoke/blizzard_check.lua")(B, ctx)
    -- Phoenix's look on or off, the way the switches on the Skins page do it: all of them off at first, then one window at a time
    local default, switch = { worldMap = M.db.worldMap, transmog = M.db.transmog }, { WorldMapFrame = "worldMap", LFGParentFrame = "groupFinder", TransmogFrame = "transmog" }
    for _, e in ipairs(M.WINDOWS) do
        default[e.key] = M.db[e.key]
        for _, n in ipairs(e.frames) do switch[n] = e.key end
    end
    local function apply()
        M:RunSetups(); M:SetupCharacter(); M:Refresh()
        if ns.modules.ItemLevel then ns.modules.ItemLevel.StyleStats() end
    end
    for key in pairs(default) do M.db[key] = false end
    apply()
    local function dress(window, on)
        M.db[switch[window]] = on and default[switch[window]]
        apply()
    end
    local drawnNow = 0
    for _, name in ipairs(order) do
        local s = B.scenes[name]
        local f = g(s.window)
        if f and B.has[s.window] and (want == "all" or ("," .. want .. ","):find("," .. name .. ",", 1, true)) then
            f:ClearAllPoints(); f:SetPoint("CENTER", ctx.UI, "CENTER", 0, 20)
            local ok, after = pcall(s.fill)
            if not ok then print("  error: " .. name .. ": " .. tostring(after)); after = nil end
            f:Show()
            -- the scripts Phoenix hooked on a window and on all that comes into sight, or goes, with it
            local function run(o, script)
                local fn = ctx.scripts[o] and ctx.scripts[o][script]
                if fn then fn(o) end
                for _, c in ipairs({ o:GetChildren() }) do if c:IsShown() then run(c, script) end end
            end
            local function open() run(f, "OnShow") end
            local was
            if check then
                if after then after() end
                was = C.Before(f)
            end
            open()
            if not plain then dress(s.window, true); ctx.fire("ADDON_LOADED", "Blizzard_GroupFinder") end
            if after then after() end
            if not plain then M:RunReskins(); open() end
            if check then
                local function say(line) print("  check: " .. name .. ": " .. line) end
                if not M.SHOWPIECES[s.window] then C.Look(f, say) end
                if s.paper then C.Paper(f, s.paper(), say) end
                C.Theme(f, say)
                dress(s.window, false)
                C.Compare(f, was, say)
            else
                if art then C.Art(f, function(...) print(("  art: %s\t%s\t%d\t%d\t%s"):format(name, ...)) end)
                else ctx.shoot("blizzard_" .. name, f, s.margin or B.margin[s.window], s.above) end
                if not plain then dress(s.window, false) end
            end
            f:Hide(); run(f, "OnHide")
            if s.done then s.done() end
            drawnNow = drawnNow + 1
        end
    end
    if check then print(("  windows seen: %d"):format(drawnNow)) end
    if not (plain or check or art) then
        B.RunOwn(function(name) return want == "all" or ("," .. want .. ","):find("," .. name .. ",", 1, true) end)
    end
    for name in pairs(ns.Icons.missing) do print("  error: unknown icon: " .. name) end
    -- what Phoenix caught on the way (each error once)
    local told = {}
    for _, e in ipairs(ctx.errors) do
        local line = tostring(e):gsub("%s+", " "):sub(1, 400)
        if not told[line] then told[line] = true; print("  error: " .. line) end
    end
end
