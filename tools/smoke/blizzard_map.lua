-- The world map with the quest log beside it, as the game opens them (tools/smoke/blizzard_scenes.lua): the map itself is a
-- plain green field.
return function(B, ctx, U)
    local ns = ctx.ns
    local g, icon, title, hide = U.g, U.icon, U.title, U.hide
    local dark = not os.getenv("PUI_BLIZZARD_PLAIN")
    local retail = ns.flavor == "retail"
    local LOG = 333

    -- a frame the map lays over its canvas
    local made = {}
    local function overlay(kind, template, point, to, x, y)
        local f = made[template] or B.Create(kind, nil, g("WorldMapFrame"), template)
        made[template] = f
        f:SetFrameStrata("HIGH")
        f:SetFrameLevel(g("WorldMapFrame").ScrollContainer:GetFrameLevel() + 100)
        if point then f:ClearAllPoints(); f:SetPoint(point, to, point, x, y) end
        f:Show()
        return f
    end

    local function open()
        local map, log = g("WorldMapFrame"), g("QuestMapFrame")
        local border = map.BorderFrame
        map:SetSize(702 + LOG, 534)
        title(border, "Map & Quest Log", "Interface\\QuestFrame\\UI-QuestLog-BookIcon")
        border.Bg:SetParent(map)
        hide(map.BlackoutFrame, map.OverscrollBG, map.ScrollContainer.Child.TiledBackground, border.TopTileStreaks, border.Underlay, border.Tutorial, map.BorderFrame.FrameGlow)
        border.PortraitContainer:Show()
        local bar = map.TitleCanvasSpacerFrame
        bar:SetPoint("BOTTOMRIGHT", map, "TOPRIGHT", -3 - LOG, -67)
        local canvas = map.ScrollContainer
        canvas.field = canvas.field or canvas:CreateTexture(nil, "BACKGROUND")
        canvas.field:SetAllPoints(); canvas.field:SetColorTexture(0.23, 0.3, 0.2)
        local nav = overlay("Frame", "WorldMapNavBarTemplate")
        map.NavBar = nav
        nav:ClearAllPoints(); nav:SetPoint("TOPLEFT", bar, "TOPLEFT", 64, -25); nav:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -4, 9)
        rawset(nav, "navList", { nav.home }); hide(nav.overflow)
        nav.home:SetText("World"); nav.home:ClearAllPoints(); nav.home:SetPoint("LEFT", nav, "LEFT", 0, 0); nav.home:SetWidth(66)
        for i, name in ipairs({ "Quel'Thalas", "Eversong Woods" }) do
            nav.steps = nav.steps or {}
            local step = nav.steps[i] or B.Create("Button", nil, nav, "NavButtonTemplate")
            nav.steps[i] = step
            step:SetText(name); step:ClearAllPoints(); step:SetPoint("LEFT", nav.navList[i], "RIGHT", 0, 0); step:SetWidth(120); nav.navList[i + 1] = step
        end
        local floor = overlay("Button", "WorldMapFloorNavigationFrameTemplate", "TOPLEFT", canvas, 2, 0)
        if floor.Text then floor.Text:SetText("Silvermoon City") end
        local options = overlay("Button", "WorldMapTrackingOptionsButtonTemplate", "TOPRIGHT", canvas, -4, -2)
        hide(options.FilterCounterBanner, options.FilterCounter, options.ResetButton)
        if retail then overlay("Button", "WorldMapTrackingPinButtonTemplate", "TOPRIGHT", canvas, -36, -2) end
        local side = overlay("Frame", "WorldMapSidePanelToggleTemplate", "BOTTOMRIGHT", canvas, -2, 1)
        side.CloseButton:Show(); side.OpenButton:Hide()
        map.SidePanelToggle = side

        log:SetParent(map); log:SetFrameStrata("HIGH")
        log:ClearAllPoints(); log:SetPoint("TOPRIGHT", map, "TOPRIGHT", -3, -25); log:SetPoint("BOTTOMRIGHT", map, "BOTTOMRIGHT", -3, 3)
        log:Show()
        hide(log.EventsFrame, log.MapLegend, log.QuestSessionManagement, log.VerticalSeparator)
        for i, key in ipairs({ "QuestsTab", "EventsTab", "MapLegendTab" }) do
            local tab = log[key]
            tab:SetShown(retail)
            tab.Icon:SetAtlas(({ "questlog-tab-icon-quest", "questlog-tab-icon-event-inactive", "questlog-tab-icon-maplegend-inactive" })[i], true)
            tab.SelectedTexture:SetShown(i == 1); hide(tab.TabGlow)
        end
        log.QuestsTab:ClearAllPoints(); log.QuestsTab:SetPoint("TOPLEFT", log, "TOPRIGHT", 3, -28)
        return map, log
    end

    local GOLD, GREY = { 1, 0.82, 0 }, { 0.8, 0.8, 0.8 }
    B.scenes.worldmap = { window = "WorldMapFrame", fill = function()
        local _, log = open()
        log.QuestsFrame:Show(); hide(log.QuestsFrame.DetailsFrame, log.QuestsFrame.CampaignOverview)
        local list = g("QuestScrollFrame")
        list:Show(); hide(list.NoSearchResultsText, list.EmptyText, list.GamepadSearchFocusIcon, "QuestLogCount")
        list.Contents:SetSize(304, 454)
        local y = -8
        local rows = list.rows or {}
        list.rows = rows
        local n = 0
        local function row(kind, template, height, x)
            n = n + 1
            local r = rows[n] or B.Create(kind, nil, list.Contents, template)
            rows[n] = r
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", list.Contents, "TOPLEFT", x or 8, y); r:Show()
            y = y - height
            return r
        end
        if retail then
            local c = row("Frame", "CampaignHeaderTemplate", 84, 1)
            c.Background:SetAtlas("Campaign_Alliance"); c.Text:SetText("Midnight"); c.Progress:SetText("4/9 Chapters")
            c.CollapseButton.Icon:SetAtlas("questlog-icon-shrink", true); hide(c.SelectedHighlight, c.HighlightTexture, c.NextObjective)
        end
        for _, h in ipairs({ { "Eversong Woods", { { "Shadows on the Shore", { "0/3 Wards relit", "0/12 Drowned Sentries slain" }, GOLD },
            { "A Letter for Thalindra", { "Speak with Thalindra at the Sunspire" }, { 0.25, 0.75, 0.25 } } } },
            { "Den of Nalorakk", { { "The Bear Awakes", { "0/1 Nalorakk defeated" }, { 1, 0.5, 0.25 } } } }, { "World Quests", {} } }) do
            local head = row("Button", "QuestLogHeaderTemplate", 28)
            head:SetText(h[1]); head.CollapseButton.Icon:SetAtlas(#h[2] > 0 and "questlog-icon-shrink" or "questlog-icon-expand", true)
            for i, q in ipairs(h[2]) do
                local r = row("Button", "QuestLogTitleTemplate", 0)
                r.Text:SetText(q[1]); r.Text:SetTextColor(q[3][1] * 0.75, q[3][2] * 0.75, q[3][3] * 0.75)
                hide(r.TagTexture, r.StorylineTexture, r.TagText, r.TaskIcon, r.HighlightTexture)
                if r.Checkbox.CheckMark then r.Checkbox.CheckMark:SetShown(i == 1) end
                local last = r.Text
                local tall = 8 + 14 + 6
                for _, o in ipairs(q[2]) do
                    n = n + 1
                    local line = rows[n] or B.Create("Frame", nil, list.Contents, "QuestLogObjectiveTemplate")
                    rows[n] = line
                    line:ClearAllPoints(); line:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, last == r.Text and -3 or -2); line:SetHeight(12)
                    line.Text:SetText(o); line.Text:SetTextColor(unpack(GREY)); line:Show()
                    last, tall = line, tall + 15
                end
                r:SetHeight(tall); y = y - tall
            end
        end
    end }

    B.scenes.worldmap_quest = { window = "WorldMapFrame", paper = function() return g("QuestMapFrame").QuestsFrame.DetailsFrame.Bg end, fill = function()
        local _, log = open()
        local d = log.QuestsFrame.DetailsFrame
        log.QuestsFrame:Show(); hide("QuestScrollFrame", log.QuestsFrame.CampaignOverview, d.SealMaterialBG, d.DestinationMapButton, d.WaypointMapButton)
        d:Show(); d.Bg:SetAtlas(dark and "QuestDetailsBackgrounds-Accessibility_Dark" or "QuestDetailsBackgrounds")
        d.Bg:SetHeight(440); d.Bg:SetTexCoord(0, 1, 0, 440 / 555) -- (QuestLogQuestDetailsMixin:AdjustBackgroundTexture)
        hide(d.BackFrame.AccountCompletedNotice)
        local page, info, rew = d.ScrollFrame.Contents, g("QuestInfoFrame"), g("QuestInfoRewardsFrame")
        local ink, head = dark and { 0.8, 0.8, 0.8 } or { 0.18, 0.12, 0.06 }, dark and { 1, 1, 1 } or { 0, 0, 0 }
        info:SetParent(page); info:ClearAllPoints(); info:SetAllPoints(page); info:Show()
        local at
        local function put(name, words, color, gap)
            local t = g(name)
            if words then t:SetText(words) end
            t:ClearAllPoints(); t:SetPoint("TOPLEFT", at or page, at and "BOTTOMLEFT" or "TOPLEFT", at and 0 or 5, -(gap or 5)); t:SetWidth(280)
            t:SetTextColor(unpack(color)); t:Show(); at = t
        end
        put("QuestInfoTitleHeader", "Shadows on the Shore", head, 10)
        put("QuestInfoObjectivesText", "Relight the three wards at the lighthouse and return to Archmage Aethas.", ink)
        put("QuestInfoDescriptionHeader", "Description", head, 20)
        put("QuestInfoDescriptionText", "The tide brings more than driftwood these nights. Three of my scouts went to the lighthouse and none came back.", ink)
        for _, n in ipairs({ "QuestInfoQuestType", "QuestInfoRewardText", "QuestInfoRequiredMoneyText", "QuestInfoGroupSize", "QuestInfoAnchor", "QuestInfoObjectivesHeader" }) do hide(n) end
        hide("QuestInfoSealFrame", "QuestInfoSpacerFrame", "QuestInfoObjectivesFrame")
        local box = d.RewardsFrameContainer.RewardsFrame
        d.RewardsFrameContainer:SetHeight(130)
        rew:SetParent(box); rew:ClearAllPoints(); rew:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -42); rew:Show()
        rew.Header:Hide()
        rew.ItemReceiveText:SetText("You will receive:"); rew.ItemReceiveText:Show(); rew.ItemReceiveText:ClearAllPoints()
        rew.ItemReceiveText:SetPoint("TOPLEFT", rew, "TOPLEFT", 0, 0); rew.ItemReceiveText:SetTextColor(unpack(ink))
        for _, k in ipairs({ "HonorFrame", "SkillPointFrame", "ArtifactXPFrame", "WarModeBonusFrame", "TitleFrame", "ItemHighlight", "ItemChooseText", "PlayerTitleText", "XPFrame", "MoneyFrame" }) do hide(rew[k]) end
        local b = rew.RewardButtons[1]
        b:Show(); b:ClearAllPoints(); b:SetPoint("TOPLEFT", rew.ItemReceiveText, "BOTTOMLEFT", 0, -8)
        U.item(b, 41, 3); b.Name:SetText("Lamplighter's Mantle"); hide(b.QuestRewardContextIcon)
        if b.Icon then b.Icon:SetTexture(icon(41)) end
    end }
end
