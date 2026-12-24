-- The other pages of the game's large windows (blizzard_scenes.lua fills one page of each), so their paper, frames, rows and
-- words are seen too. What the game's code writes on them is written here the same way, colours included.
return function(B, ctx, U)
    local env = ctx.env
    local g, icon, rows, serve, hide, tabs = U.g, U.icon, U.rows, U.serve, U.hide, U.tabs
    -- "GlobalName.key.key" -> the frame, nil where this game does not have it
    local function at(path)
        local o
        for key in path:gmatch("[^.]+") do
            if o == nil then o = g(key) else o = rawget(o, key) end
            if type(o) ~= "table" then return nil end
        end
        return o
    end
    -- One page of a window whose first page is the scene `base`. p.off, p.on: what the click on its tab hides and shows; p.title:
    -- the window's title then; p.tab: which of its tabs is lit; p.beside: how much of the screen at its right is drawn too.
    -- fill(): what is written on it.
    local function page(name, base, p, fill)
        local from = B.scenes[base]
        if not from or not at(p.on[1]) then return end
        local was = {}
        local function set(list, shown)
            for _, path in ipairs(list or {}) do
                local f = at(path)
                if f then
                    if was[f] == nil then was[f] = f:IsShown() and true or false end
                    f:SetShown(shown)
                end
            end
        end
        B.scenes[name] = { window = from.window, margin = p.beside, fill = function()
            local click = from.fill()
            set(p.off, false); set(p.on, true)
            local again = fill and fill()
            local window = g(from.window)
            if p.title then U.title(window, p.title) end
            return function()
                if click then click() end
                if again then again() end
                if p.tab and window.Tabs then window.selectedTab = p.tab; env.PanelTemplates_UpdateTabs(window) end
            end
        end, done = function()
            for f, shown in pairs(was) do f:SetShown(shown); was[f] = nil end
        end }
    end
    -- a frame made once for a page, on which it is filled anew
    local made = {}
    local function one(key, kind, parent, template)
        made[key] = made[key] or B.Create(kind, nil, parent, template)
        made[key]:Show()
        return made[key]
    end
    local GEAR = { "Aegis of the Last Ward", "Battlegear of the Tidewatch", "Emberforged Plate", "Moonlit Regalia", "Vestments of the Vale" }

    ---------------------------------------------------------------- dungeons and raids, PvP
    local function queue(name, reward, list)
        for i, role in ipairs({ "Tank", "Healer", "DPS", "Leader" }) do
            local b = g(name .. "RoleButton" .. role)
            b:SetNormalAtlas("UI-LFG-RoleIcon-" .. role); b.checkButton:SetChecked(i == 2)
            if b.checkButton:GetCheckedTexture() then b.checkButton:GetCheckedTexture():SetShown(i == 2) end
            hide(g(name .. "RoleButton" .. role .. "IncentiveIcon"))
            local motif = g(name .. "RoleButton" .. role .. "Background")
            if motif then motif:SetAtlas("UI-LFG-RoleIcon-" .. role .. "-Background") end
        end
        if list and list.Text then list.Text:SetText("Random Heroic Dungeon") end
        local r = g(reward)
        if not r then return end
        r:Show(); r.title:SetText("Random Heroic Dungeon"); r.title:SetFontObject("QuestTitleFontBlackShadow")
        r.description:SetText("You are placed into a random heroic dungeon with other players."); r.description:SetTextColor(1, 1, 1)
        r.rewardsDescription:SetText("The first win of the day brings:"); r.rewardsDescription:SetTextColor(1, 1, 1); hide(r.randomList, r.encounterList)
    end
    local QUEUE = { "LFGListPVEStub", "LFDParentFrame", "RaidFinderFrame", "ScenarioFinderFrame" }
    page("groupfinder_dungeon", "groupfinder", { off = QUEUE, on = { "LFDParentFrame", "LFDQueueFrame", "LFDQueueFrameRandom" } }, function()
        hide("LFDQueueFrameSpecific", "LFDQueueFrameFollower", "LFDQueueFramePartyBackfill", "LFDQueueFrameCooldownFrame", "LFDQueueFrameNoLFDWhileLFR")
        queue("LFDQueueFrame", "LFDQueueFrameRandomScrollFrameChildFrame", g("LFDQueueFrameTypeDropdown"))
    end)
    page("groupfinder_raid", "groupfinder", { off = QUEUE, on = { "RaidFinderFrame", "RaidFinderQueueFrame" } }, function()
        hide("RaidFinderFrameRoleBackground", "RaidFinderQueueFramePartyBackfill", "RaidFinderQueueFrameCooldownFrame", "RaidFinderQueueFrameIneligibleFrame")
        hide(g("RaidFinderFrame").NoRaidsCover)
        queue("RaidFinderQueueFrame", "RaidFinderQueueFrameScrollFrameChildFrame", g("RaidFinderQueueFrameSelectionDropdown"))
    end)
    local SEARCH = { "LFGListFrame.SearchPanel" }
    page("groupfinder_premade", "groupfinder", { off = SEARCH, on = { "LFGListFrame.CategorySelection" } }, function() -- (LFGListCategorySelection_AddButton)
        local s = g("LFGListFrame").CategorySelection
        for i, c in ipairs({ { "Quests & Zones", "questing" }, { "Delves", "delves" }, { "Dungeons", "dungeons" }, { "Raids - Midnight", "raids-midnight" },
            { "Raids - Legacy", "raids-war-within" }, { "Custom", "custom-pve" } }) do
            local b = s.CategoryButtons[i] or one("category" .. i, "Button", s, "LFGListCategoryTemplate")
            if i > 1 then b:ClearAllPoints(); b:SetPoint("TOP", s.CategoryButtons[i - 1], "BOTTOM", 0, -3) end
            s.CategoryButtons[i] = b
            b:Show(); b:SetText(c[1]); b.Icon:SetAtlas("groupfinder-button-" .. c[2], true); b.SelectedTexture:SetShown(i == 3)
        end
        return function() s.CategoryButtons[3].SelectedTexture:SetShown(true) end
    end)
    page("groupfinder_new", "groupfinder", { off = SEARCH, on = { "LFGListFrame.EntryCreation" } })
    page("groupfinder_mine", "groupfinder", { off = SEARCH, on = { "LFGListFrame.ApplicationViewer" } })
    page("groupfinder_mythicplus", "groupfinder", { title = "Mythic+ Dungeons", tab = 3, off = { "GroupFinderFrame", "PVEFrameLeftInset" },
        on = { "ChallengesFrame", "ChallengesFrame.WeeklyInfo.Child.WeeklyChest", "ChallengesFrame.WeeklyInfo.Child.DungeonScoreInfo" } }, function()
        local f = g("ChallengesFrame")
        for i = 1, 8 do
            local d = (f.DungeonIcons or {})[i] or one("dungeon" .. i, "Frame", f, "ChallengesDungeonIconFrameTemplate")
            d:ClearAllPoints(); d:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 22 + (i - 1) * 66, 2); d:Show()
            d.Icon:SetTexture(icon(180 + i)); d.HighestLevel:SetText(tostring(8 + i % 5))
        end
    end)
    page("pvp_rated", "pvp", { off = { "HonorFrame", "TrainingGroundsFrame" }, on = { "ConquestFrame" } })
    page("pvp_training", "pvp", { off = { "HonorFrame", "ConquestFrame" }, on = { "TrainingGroundsFrame" } })

    ---------------------------------------------------------------- collections
    local heirlooms = g("HeirloomsJournal") -- (its scripts are not here: the two an addon hooks, with what they write)
    if heirlooms then
        rawset(heirlooms, "UpdateButton", function(_, b)
            if b.iconTexture:IsShown() then b.name:SetTextColor(1, 0.82, 0, 1) else b.name:SetTextColor(0.33, 0.27, 0.20, 1) end
        end)
        rawset(heirlooms, "LayoutCurrentPage", function() end)
    end
    local function cell(b, i, name, own) -- a toy or an heirloom, the way the game writes one
        b:Show(); b.name:SetText(name)
        b.iconTexture:SetTexture(icon(60 + i)); b.iconTextureUncollected:SetTexture(icon(60 + i)); b.iconTextureUncollected:SetDesaturated(true)
        b.iconTexture:SetShown(own); b.iconTextureUncollected:SetShown(not own)
        b.slotFrameCollected:SetShown(own); b.slotFrameUncollected:SetShown(not own); b.slotFrameUncollectedInnerGlow:SetShown(not own)
        if own then b.name:SetTextColor(1, 0.82, 0, 1) else b.name:SetTextColor(0.33, 0.27, 0.20, 1) end
        hide(b.cooldown)
    end
    local COLLECTED = { "MountJournal", "PetJournal", "ToyBox", "HeirloomsJournal", "WardrobeCollectionFrame", "WarbandSceneJournal" }
    page("collections_pets", "collections", { title = "Pet Journal", tab = 2, off = COLLECTED, on = { "PetJournal" } }, function()
        local pj = g("PetJournal")
        local names = { "Alarm-o-Bot", "Baby Elekk", "Crimson Lasher", "Ember Whelpling", "Hearthy", "Lil' Tarecgosa", "Mechanical Squirrel", "Terky" }
        rows(pj.ScrollBox, "CompanionListButtonTemplate", #names, 46, function(r, i)
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", pj.ScrollBox, "TOPLEFT", 44, -(i - 1) * 46); r:SetWidth(208)
            r.name:SetText(names[i]); r.name:SetHeight(12); r.subName:SetText("Level 25"); r.icon:SetTexture(icon(90 + i)); r.selectedTexture:SetShown(i == 4)
            local drag = r.dragButton
            hide(r.petTypeIcon, drag.ActiveTexture, drag.favorite, drag.levelBG, drag.Cooldown)
        end)
        if pj.loadoutBorder then pj.loadoutBorder:SetFrameLevel(pj:GetFrameLevel() + 8) end -- (as its OnLoad does)
        local card = pj.PetCard
        if card then
            local info = card.PetInfo
            hide(card.CannotBattleText, info.favorite); info.name:SetText("Ember Whelpling"); info.icon:SetTexture(icon(94))
            if info.level then info.level:SetText("25") end
            if card.TypeInfo then card.TypeInfo.type:SetText("Dragonkin") end
        end
        for i = 1, 3 do
            local p = pj.Loadout and pj.Loadout["Pet" .. i]
            if p then
                hide(p.helpFrame, p.requirement, p.emptyslot, p.ReadOnlyFrame, p.petTypeIcon, p.setButton, p.favorite)
                p.name:SetText(names[i + 2]); p.icon:SetTexture(icon(91 + i)); p.level:SetText("25"); p.subName:SetText("Rare")
                for n = 1, 3 do local s = p["spell" .. n]; s.icon:SetTexture(icon(98 + 3 * i + n)); hide(s.selected, s.FlyoutArrow, s:GetCheckedTexture()) end
            end
        end
    end)
    page("collections_toys", "collections", { title = "Toy Box", tab = 3, off = COLLECTED, on = { "ToyBox" } }, function()
        local names = { "Aqua Jewel", "B. B. F. Fist", "Celestial Defender's Medallion", "Dazzling Rod", "Ever-Blooming Frond", "Foul Belly", "Gastropod Shell",
            "Hearthstone Board", "Iron Buccaneer's Hat", "Jar of Sunwarmed Sand", "Kaldorei Light Globe", "Leather Pet Bed", "Moonfeather Statue",
            "Nat's Fishing Chair", "Ogre Brewing Kit", "Personal Spotlight", "Rainbow Generator", "Sandbox Tiger" }
        for i, n in ipairs(names) do cell(g("ToyBox").iconsFrame["spellButton" .. i], i, n, i % 3 ~= 0) end
    end)
    page("collections_heirlooms", "collections", { title = "Heirlooms", tab = 4, off = COLLECTED, on = { "HeirloomsJournal" } }, function()
        local f = g("HeirloomsJournal")
        local h = one("heirloomhead", "Frame", f.iconsFrame, "HeirloomHeaderTemplate")
        h:SetPoint("TOP", f.iconsFrame, "TOP", 0, -36); h.text:SetText("Shoulders"); h.text:SetPoint("CENTER", h, "CENTER", 0, 0)
        rawset(f, "heirloomHeaderFrames", { h })
        local names = { "Burnished Pauldrons of Might", "Champion Herod's Shoulder", "Exquisite Sunderseer Mantle", "Gilded Shoulderpads", "Mystical Pauldrons",
            "Preened Ironfeather" }
        for i, n in ipairs(names) do
            local b = one("heirloom" .. i, "CheckButton", f.iconsFrame, "HeirloomSpellButtonTemplate")
            b:SetPoint("TOPLEFT", f.iconsFrame, "TOPLEFT", 40 + ((i - 1) % 3) * 208, -76 - math.floor((i - 1) / 3) * 66); cell(b, i + 20, n, i < 5)
            hide(b.glow, b.glow2, b.bling, b.pendingUpgradeGlow, b.levelBackground, b.special)
            f:UpdateButton(b)
        end
        f:LayoutCurrentPage()
    end)
    local function wardrobe(open) -- its two tabs, at its top
        local f = g("WardrobeCollectionFrame")
        hide(f.ClassDropdown, f.InfoButton)
        return tabs(f, { f.ItemsTab, f.SetsTab }, open)
    end
    page("collections_appearances", "collections", { title = "Appearances", tab = 5, off = { "MountJournal", "WardrobeCollectionFrame.SetsCollectionFrame" },
        on = { "WardrobeCollectionFrame.ItemsCollectionFrame", "WardrobeCollectionFrame" } }, function()
        for i, m in ipairs(g("WardrobeCollectionFrame").ItemsCollectionFrame.Models) do
            m.Border:SetAtlas(i > 12 and "transmog-wardrobe-border-uncollected" or "transmog-wardrobe-border-collected", true)
        end
        return wardrobe(1)
    end)
    page("collections_sets", "collections", { title = "Appearances", tab = 5, off = { "MountJournal", "WardrobeCollectionFrame.ItemsCollectionFrame" },
        on = { "WardrobeCollectionFrame.SetsCollectionFrame", "WardrobeCollectionFrame" } }, function()
        local f = g("WardrobeCollectionFrame").SetsCollectionFrame
        local box = f.ListContainer.ScrollBox
        rows(box, "WardrobeSetsScrollFrameButtonTemplate", #GEAR, 46, function(r, i)
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", box, "TOPLEFT", 44, -(i - 1) * 46); r:SetWidth(208)
            r.Name:SetText(GEAR[i]); r.Label:SetText("Manaforge Omega"); r.SelectedTexture:SetShown(i == 2); r.ProgressBar:SetWidth(204 * (i / 5))
            r.IconFrame.Icon:SetTexture(icon(110 + i)); hide(r.New, r.IconFrame.Favorite, r.IconFrame.Cover)
        end)
        f.DetailsFrame.Name:SetText(GEAR[2]); f.DetailsFrame.Label:SetText("Manaforge Omega")
        return wardrobe(2)
    end)
    page("collections_campsites", "collections", { title = "Campsites", tab = 6, off = COLLECTED, on = { "WarbandSceneJournal" } })

    ---------------------------------------------------------------- the adventure guide
    local GUIDE = { "EncounterJournal.instanceSelect", "EncounterJournal.encounter" }
    page("journal_journeys", "journal", { tab = 1, off = GUIDE, on = { "EncounterJournal.JourneysFrame" } }, function()
        local f = g("EncounterJournal").JourneysFrame
        hide(f.BorderFrame.TopDetail)
        local list = {}
        for i, n in ipairs({ "Council of Dornogal", "Hallowfall Arathi", "The Severed Threads", "The Silvermoon Court" }) do
            local r = one("faction" .. i, "Button", f.JourneysList, "RenownCardButtonTemplate")
            r:SetPoint("TOPLEFT", f.JourneysList, "TOPLEFT", 14 + ((i - 1) % 2) * 380, -150 - math.floor((i - 1) / 2) * 118); hide(r.WatchedFactionToggleFrame, r.RenownCardProgressBar)
            r.RenownCardFactionName:SetText(n); r.RenownCardFactionLevel:SetText("Renown " .. (8 + i)); r.IconFrame.Icon:SetTexture(icon(200 + i)); list[i] = r
        end
        local d = one("delves", "Button", f.JourneysList, "JourneyCardButtonTemplate")
        d:SetPoint("TOPLEFT", f.JourneysList, "TOPLEFT", 14, 20); d.JourneyCardName:SetText("Delves: Season 2"); d.JourneyCardLevel:SetText("Level 6"); list[5] = d
        d.JourneyCardProgressBar:SetMinMaxValues(0, 100); d.JourneyCardProgressBar:SetValue(64)
        serve(f.JourneysList, list)
    end)
    page("journal_traveler", "journal", { tab = 2, off = GUIDE, on = { "EncounterJournal.MonthlyActivitiesFrame" } }, function()
        local f = g("EncounterJournal").MonthlyActivitiesFrame
        local bar, head = f.ThresholdContainer, f.HeaderContainer
        hide(f.RestrictedText, f.BarComplete, bar.BonusThresholdBar, bar.BarBorderGlow, bar.BarBackgroundGlow, bar.BarFillGlow)
        head.Month:SetText("December"); head.TimeLeft:SetText("8 Days Left"); head.TimeLeft:SetPoint("TOPRIGHT", head, "TOPRIGHT", -20, -18)
        bar.ThresholdBar:SetMinMaxValues(0, 1000); bar.ThresholdBar:SetValue(650)
        local names = { "Complete 5 Mythic Keystone dungeons", "Defeat 3 raid bosses on Normal", "Win 2 battlegrounds", "Finish 10 world quests in Quel'Thalas" }
        rows(f.ScrollBox, "MonthlyActivitiesButtonTemplate", #names, 74, function(r, i)
            local done, t = i == 2, r.TextContainer
            r:Show(); r:SetNormalAtlas(done and "activities-complete" or "activities-incomplete"); r:SetHighlightAtlas("activities-incomplete")
            if r:GetHighlightTexture() then r:GetHighlightTexture():Hide() end
            hide(r.TrackingCheckmark, r.CheckmarkFlipbook, r.RibbonStacked, r.HeaderCollapseIndicator); r.Checkmark:SetShown(done); r.Points:SetShown(not done); r.Points:SetText("100")
            t:ClearAllPoints(); t:SetPoint("LEFT", r, "LEFT", 36, 12); t.NameText:ClearAllPoints(); t.NameText:SetPoint("TOPLEFT", t, "TOPLEFT", 0, 0); t.NameText:SetJustifyH("LEFT")
            t.ConditionsText:ClearAllPoints(); t.ConditionsText:SetPoint("TOPLEFT", t.NameText, "BOTTOMLEFT", 0, -2); t.ConditionsText:SetJustifyH("LEFT")
            t.NameText:SetText(names[i]); t.ConditionsText:SetText("Requires Level 80")
            t.NameText:SetFontObject(done and "GameFontBlackMedium" or "GameFontHighlightMedium"); t.ConditionsText:SetFontObject(done and "GameFontBlack" or "GameFontNormal")
            if done then t.NameText:SetTextColor(0, 0, 0); t.ConditionsText:SetTextColor(0, 0, 0) else t.NameText:SetTextColor(1, 1, 1); t.ConditionsText:SetTextColor(1, 0.82, 0) end
        end)
        rows(f.FilterList.ScrollBox, "MonthlyActivitiesFilterListButtonTemplate", 5, 24, function(r, i)
            r.Label:SetText(({ "All", "Dungeons", "Player vs. Player", "Professions", "World" })[i]); hide(r.LockIcon)
            r.Texture:SetAtlas("Options_List_Active", true); r.Texture:SetShown(i == 1); if i == 1 then r.Label:SetFontObject("GameFontHighlight") end
        end)
    end)
    page("journal_suggested", "journal", { tab = 3, off = GUIDE, on = { "EncounterJournal.suggestFrame", "EncounterJournal.suggestFrame.Suggestion1",
        "EncounterJournal.suggestFrame.Suggestion2", "EncounterJournal.suggestFrame.Suggestion3" } }, function()
        for i = 1, 3 do
            local s = g("EncounterJournal").suggestFrame["Suggestion" .. i]
            local d = s.centerDisplay
            if i == 1 then d:ClearAllPoints(); d:SetPoint("TOP", s, "TOP", 0, -130) end
            s.icon:SetTexture(icon(210 + i)); s.reward.icon:SetTexture(icon(216 + i)); hide(s.reward.iconRingHighlight)
            d.title:SetHeight(24); d.title.text:SetText(({ "Den of Nalorakk", "Quel'Thalas Awaits", "Try a Delve" })[i])
            d.description:SetHeight(50); d.description.text:SetText("The spirits of the bear are restless. Gather a group and see to them.")
            local b = s.button or d.button
            b:SetText(i == 1 and "Find Group" or "Show Me")
        end
    end)
    page("journal_sets", "journal", { tab = 6, off = GUIDE, on = { "EncounterJournal.LootJournalItems", "EncounterJournal.LootJournalItems.ItemSetsFrame" } }, function()
        local box = g("EncounterJournal").LootJournalItems.ItemSetsFrame.ScrollBox
        box:ClearAllPoints(); box:SetPoint("TOPLEFT", box:GetParent(), "TOPLEFT", 22, -46); box:SetSize(744, 330)
        rows(box, "LootJournalItemSetButtonTemplate", 5, 46, function(r, i)
            r.SetName:SetText(GEAR[i]); r.SetName:SetTextColor(0.64, 0.21, 0.93); r.ItemLevel:SetText("Item Level 723")
            for _, b in ipairs(r.ItemButtons or {}) do b.Icon:SetTexture(icon(120 + i)) end
        end)
    end)
    page("journal_tutorials", "journal", { tab = 7, off = GUIDE, on = { "EncounterJournal.TutorialsFrame" } })
    page("journal_dungeon", "journal", { off = GUIDE, on = { "EncounterJournal.encounter", "EncounterJournal.encounter.instance", "EncounterJournal.encounter.info" } }, function()
        local e = g("EncounterJournal").encounter
        for _, k in ipairs({ "overviewScroll", "detailsScroll", "model", "rightShadow", "LootContainer", "difficulty", "reset", "difficultyIcon", "encounterTitle" }) do hide(e.info[k]) end
        for _, b in ipairs(e.info.creatureButtons or {}) do b:Hide() end
        for n, k in ipairs({ "overviewTab", "lootTab", "bossTab", "modelTab" }) do e.info[k].selected:SetShown(n == 1); e.info[k].unselected:SetShown(n ~= 1) end
        e.info.instanceTitle:ClearAllPoints(); e.info.instanceTitle:SetPoint("TOPLEFT", e.info, "TOPLEFT", 65, -20)
        e.info.instanceTitle:SetText("Windrunner Spire"); e.instance.title:SetText("Windrunner Spire")
        e.instance.loreBG:SetTexture("Interface\\EncounterJournal\\UI-EJ-LOREBG-WindrunnerSpire"); e.instance.loreBG:SetTexCoord(0, 0.7617187, 0, 0.65625)
        e.info.instanceButton.icon:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask"); e.info.instanceButton.icon:SetTexture(icon(90))
        rows(e.info.BossesScrollBox, "EncounterBossButtonTemplate", 4, 62, function(r, n)
            r:Show(); r:SetHeight(55); r:SetText(({ "Emberdawn", "Derelict Duo", "Commander Kroluk", "The Restless Heart" })[n]); hide(r.DefeatedOverlay)
        end)
    end)
    page("journal_model", "journal_boss", { on = { "EncounterJournal.encounter.info.model" } }, function()
        local i = g("EncounterJournal").encounter.info
        hide(i.LootContainer, i.encounterTitle, i.difficulty, i.rightShadow)
        for n, k in ipairs({ "overviewTab", "lootTab", "bossTab", "modelTab" }) do i[k].selected:SetShown(n == 4); i[k].unselected:SetShown(n ~= 4) end
        i.model.imageTitle:SetText("Nalorakk")
        for n = 1, 3 do
            local b = i.creatureButtons[n]
            if not b then
                b = B.Create("Button", nil, i, "EncounterCreatureButtonTemplate")
                b:SetPoint("TOPLEFT", i.creatureButtons[n - 1], "BOTTOMLEFT", 0, 8); i.creatureButtons[n] = b
            end
            b:Show(); b.creature:SetTexture(icon(60 + n)); b:SetEnabled(n > 1)
        end
    end)

    ---------------------------------------------------------------- friends, guild, mail
    local PEOPLE = { "FriendsListFrame", "RecentAlliesFrame", "WhoFrame", "RaidFrame", "QuickJoinFrame", "RecruitAFriendFrame" }
    local SOCIAL = { "FriendsTabHeader", unpack(PEOPLE) }
    page("friends_who", "friends", { title = "Who List", tab = 2, off = SOCIAL, on = { "WhoFrame" } }, function()
        local x = 4
        for i, w in ipairs({ 83, 105, 32, 92 }) do
            local h = g("WhoFrameColumnHeader" .. i)
            if h then h:ClearAllPoints(); h:SetPoint("BOTTOMLEFT", g("WhoFrameListInset"), "TOPLEFT", x, 0); h:SetWidth(w); x = x + w - 2 end
        end
    end)
    page("friends_raid", "friends", { title = "Raid", tab = 3, off = SOCIAL, on = { "RaidFrame" } })
    page("friends_quickjoin", "friends", { title = "Quick Join", tab = 4, off = SOCIAL, on = { "QuickJoinFrame" } })
    page("friends_allies", "friends", { off = PEOPLE, on = { "RecentAlliesFrame" } })
    page("friends_recruit", "friends", { off = PEOPLE, on = { "RecruitAFriendFrame" } })
    page("friends_ignored", "friends", { on = { "FriendsFrame.IgnoreListWindow" }, beside = 330 })
    local GUILD = { "CommunitiesFrame.MemberList", "CommunitiesFrame.Chat", "CommunitiesFrame.GuildFinderFrame" }
    page("communities_chat", "communities", { on = { "CommunitiesFrame.Chat" } })
    page("communities_finder", "communities", { off = GUILD, on = { "CommunitiesFrame.GuildFinderFrame" } })
    page("communities_benefits", "communities", { off = GUILD, on = { "CommunitiesFrame.GuildBenefitsFrame" } })
    page("communities_info", "communities", { off = GUILD, on = { "CommunitiesFrame.GuildDetailsFrame" } }, function()
        for i, c in ipairs(g("CommunitiesFrame").GuildDetailsFrame.Info.Challenges or {}) do
            c.label:SetText(({ "Dungeon", "Mythic+", "Raid", "Rated Battleground" })[i] or "Scenario"); c.count:SetText(i .. " / 7"); c.check:SetShown(i == 2); c.count:SetShown(i ~= 2)
        end
    end)
    page("mail_send", "mail", { title = "Send Mail", tab = 2, off = { "InboxFrame" }, on = { "SendMailFrame" } })
    local BANK = {}
    for i = 1, 7 do BANK[i] = "GuildBankFrame.Column" .. i end
    page("guildbank_log", "guildbankframe", { off = BANK, on = { "GuildBankFrame.Log" } })
    page("guildbank_info", "guildbankframe", { off = { "GuildBankFrame.Log", unpack(BANK) }, on = { "GuildBankFrame.Info" } })
    page("itemsocketing", "itemsocketingframe", { on = { "ItemSocketingFrame.SocketingContainer" } }, function() -- (GenericItemSocketingFrameMixin:Update)
        local w, look = g("ItemSocketingFrame"), g("ItemSocketingDescription")
        w.SocketingContainer.ApplySocketsButton:ClearAllPoints(); w.SocketingContainer.ApplySocketsButton:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -5, 4)
        if look.NineSlice then look.NineSlice:Hide() end
        for i, kit in ipairs({ "red", "yellow", "meta" }) do
            local s = w.SocketingContainer["Socket" .. i]
            s.Background:SetAtlas("socket-" .. kit .. "-background", true)
            s.BracketFrame.OpenBracket:SetAtlas("socket-" .. kit .. "-open", true); s.BracketFrame.ClosedBracket:SetAtlas("socket-" .. kit .. "-closed", true)
            s.BracketFrame.OpenBracket:SetShown(i ~= 1); s.BracketFrame.ClosedBracket:SetShown(i == 1); s.BracketFrame.ColorText:Hide()
            s.Icon:SetTexture(i == 1 and icon(133251) or nil)
            s.RightFiligree:SetShown(i == 3); s.LeftFiligree:Show(); s:Show()
        end
        w.SocketingContainer.Socket1:ClearAllPoints(); w.SocketingContainer.Socket1:SetPoint("BOTTOM", w.SocketingContainer, "BOTTOM", -75, 33)
        for i, line in ipairs({ { "Tidewatch Signet", .64, .21, .93 }, { "Item Level 639", 1, .82, 0 }, { "Finger", 1, 1, 1 }, { "+412 Intellect", 1, 1, 1 } }) do
            local t = one("socket" .. i, "Frame", look, "BackdropTemplate"):CreateFontString(nil, "ARTWORK", i == 1 and "GameTooltipHeaderText" or "GameTooltipText")
            t:SetPoint("TOPLEFT", look, "TOPLEFT", 10, -10 - (i > 1 and 4 or 0) - (i - 1) * 16); t:SetText(line[1]); t:SetTextColor(line[2], line[3], line[4])
        end
    end)
    ---------------------------------------------------------------- chat settings, hero talents, transmogrification
    local CHAT = { "ChatConfigChannelSettings", "ChatConfigOtherSettings", "ChatConfigTextToSpeechSettings", "ChatConfigTextToSpeechMessageSettingsScroll",
        "ChatConfigTextToSpeechChannelSettings", "ChatConfigCombatSettings", "ChatConfigCategoryFrameButton5", "ChatConfigCategoryFrameButton6",
        "ChatConfigCategoryFrameButton7", "CombatLogDefaultButton", "TextToSpeechDefaultButton", "TextToSpeechCharacterSpecificButton" }
    page("chatconfig", "chatconfigframe", { off = CHAT, on = { "ChatConfigChatSettings" } }, function() -- (ChatConfig_CreateCheckboxes)
        local f, box = g("ChatConfigFrame"), g("ChatConfigChatSettingsLeft")
        f.Header.Text:SetText("Chat Settings"); g("ChatConfigChatSettingsLeftTitle"):SetText("Player Messages")
        local names = { "Say", "Emote", "Yell", "Guild Chat", "Officer Chat", "Guild Announce", "Achievement Announce", "Whisper", "Party", "Raid", "Instance" }
        local ink = { { 1, 1, 1 }, { 1, .5, .25 }, { 1, .25, .25 }, { .25, 1, .25 }, { .25, .75, .25 }, { .25, 1, .25 }, { 1, 1, 0 }, { 1, .5, 1 }, { .67, .67, 1 }, { 1, .5, 0 }, { 1, .5, 0 } }
        box:SetSize(558, #names * 26 + 8)
        for i, n in ipairs(names) do
            local c = one("chat" .. i, "Frame", box, "ChatConfigWideCheckboxWithSwatchTemplate")
            c:ClearAllPoints(); c:SetPoint("TOPLEFT", box, "TOPLEFT", 4, -4 - (i - 1) * 26); hide(c.BlankText)
            c.CheckButton.Text:SetText(n); c.CheckButton:SetChecked(i ~= 5); c.CheckButton:GetCheckedTexture():SetShown(i ~= 5); hide(c.CheckButton:GetDisabledCheckedTexture())
            local swatch = c.ColorSwatch and c.ColorSwatch.Color
            if swatch then swatch:SetVertexColor(unpack(ink[i])) end
        end
        g("ChatConfigCategoryFrameButton1"):LockHighlight()
    end)
    page("herotalents", "herotalentsselectiondialog", { on = { "HeroTalentsSelectionDialog.SpecOptionsContainer" } }, function()
        local d = g("HeroTalentsSelectionDialog")
        for i, n in ipairs({ "Sunfury", "Frostfire" }) do
            local c = one("hero" .. i, "Frame", d.SpecOptionsContainer, "HeroTalentSpecContentTemplate")
            c:ClearAllPoints(); c:SetSize(485, 800); c:SetPoint("TOPLEFT", d.SpecOptionsContainer, "TOPLEFT", (i - 1) * 485, 0)
            c.SpecName:SetText(n); c.SpecImage:SetTexture(icon(190 + i)); c.SpecImageBorderSelected:SetShown(i == 1); c.SpecImageBorder:SetShown(i ~= 1)
            c.Description:SetText("Call down the power of the sun to strengthen your spells and burn whoever stands before you."); c.ActivatedText:SetShown(i == 1)
            c.ActivateButton:SetShown(i ~= 1); hide(c.ApplyChangesButton)
        end
    end)
    page("transmog", "transmogframe", { title = "Transmogrify", off = { "TransmogFrame.WardrobeCollection.TabContent.SetsFrame", "TransmogFrame.WardrobeCollection.TabContent.CustomSetsFrame",
        "TransmogFrame.WardrobeCollection.TabContent.SituationsFrame", "TransmogFrame.OutfitPopup" }, on = { "TransmogFrame.WardrobeCollection.TabContent.ItemsFrame" } }, function()
        local f = g("TransmogFrame")
        local items = f.WardrobeCollection.TabContent.ItemsFrame
        items.ActiveSlotTitle:SetText("Head"); hide(items.SecondaryAppearanceToggle, items.WeaponSheatheDropdown, items.WeaponDropdown)
        f.OutfitCollection.ShowEquippedGearSpellFrame:SetSize(280, 45)
        local preview = f.CharacterPreview
        for i = 1, 3 do local t = preview.ToggleOptions[({ "HideIgnoredToggle", "SheatheWeaponToggle", "PreviewedWeaponToggle" })[i]]; t:ClearAllPoints(); t:SetPoint("TOPLEFT", preview, "TOPLEFT", 25, -25 - (i - 1) * 29) end
    end)
    page("housing_tasks", "housingdashboardframe", { title = "Housing Dashboard", off = { "HousingDashboardFrame.CatalogContent", "HousingDashboardFrame.CollectionContent",
        "HousingDashboardFrame.HouseInfoContent.DashboardNoHousesFrame", "HousingDashboardFrame.HouseInfoContent.ContentFrame.HouseUpgradeFrame" },
        on = { "HousingDashboardFrame.HouseInfoContent", "HousingDashboardFrame.HouseInfoContent.ContentFrame",
            "HousingDashboardFrame.HouseInfoContent.ContentFrame.InitiativesFrame", "HousingDashboardFrame.HouseInfoContent.ContentFrame.InitiativesFrame.InitiativeSetFrame" } }, function()
        local s = g("HousingDashboardFrame").HouseInfoContent.ContentFrame.InitiativesFrame.InitiativeSetFrame
        s.InitiativeName:SetText("Lanterns of the Shore"); s.InitiativeDescription:SetText("Light the way home together with your neighbours.")
        s.InitiativeTimer.TimeRemaining:SetText("12 days left"); hide(s.NeighborhoodGroupText)
        local jobs = { "Complete 5 world quests", "Craft 3 pieces of decor", "Win a pet battle", "Visit two neighbours" }
        rows(s.InitiativeTasks.TaskList, "HousingDashboard_InitiativeTaskTemplate", #jobs, 62, function(r, i)
            r.Title:SetText(jobs[i]); r.ActivityXP:SetText(tostring(i * 25)); r.ActivityXP:SetShown(i ~= 2); r.Checkmark:SetShown(i == 2); r.TrackingCheckmark:SetShown(i == 1)
        end)
        rows(s.InitiativeActivity.ActivityLog, "HousingDashboard_InitiativeTaskActivityEntryTemplate", 3, 62, function(r, i) r.ActivityMessage:SetText("Thalindra completed " .. jobs[i]) end, "Frame")
        for _, o in ipairs({ s.InitiativeActivity:GetRegions() }) do if o:GetObjectType() == "FontString" then o:Hide() end end
    end)
    local INSPECTED = { "InspectPaperDollFrame", "InspectModelFrame", "InspectPaperDollItemsFrame" }
    page("inspect_pvp", "inspect", { tab = 2, off = INSPECTED, on = { "InspectPVPFrame" } })
    page("inspect_guild", "inspect", { tab = 3, off = INSPECTED, on = { "InspectGuildFrame" } })

    ---------------------------------------------------------------- achievements
    local LISTED = { "AchievementFrameAchievements" }
    local function won(r, i, name) -- (a line of the summary, or one side of a comparison)
        r:Show(); r.completed = i < 3
        if r.Label then r.Label:SetText(name); r.Description:SetText("Light every beacon between Silvermoon and the Blinding Vale.") end
        r.Icon.texture:SetTexture(icon(130 + i)); r.Shield.Points:SetText(tostring(i * 5))
        if r.DateCompleted then r.DateCompleted:SetText("12/21/26"); r.DateCompleted:SetShown(i < 3) end
    end
    local WON = { "Lamplighter of the Coast", "Glory of the Tidewatch Raider", "A Farewell to Wards", "Keystone Hero: Den of Nalorakk" }
    page("achievements_summary", "achievements", { off = LISTED, on = { "AchievementFrameSummary" } }, function()
        local parent = g("AchievementFrameSummaryAchievements")
        hide("AchievementFrameSummaryAchievementsEmptyText", "AchievementFrameSummaryCategoriesCategory11", "AchievementFrameSummaryCategoriesCategory12")
        for i = 1, 4 do -- (named as the game names them)
            local n = "AchievementFrameSummaryAchievement" .. i
            made[n] = made[n] or B.Create("Button", n, parent, "SummaryAchievementTemplate")
            local r = made[n]
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", parent, "TOPLEFT", 6, -26 - (i - 1) * 45); r:SetWidth(498)
            won(r, i, WON[i])
        end
    end)
    page("achievements_statistics", "achievements", { tab = 3, off = LISTED, on = { "AchievementFrameStats" } }, function()
        local names = { "Character", "Total deaths", "Total kills", "Quests completed", "Wealth", "Total gold acquired", "Flight paths taken" }
        rows(g("AchievementFrameStats").ScrollBox, "AchievementStatTemplate", #names, 24, function(r, i)
            local head = i == 1 or i == 5
            r:Show(); r.Background:SetShown(i % 2 == 0)
            for _, k in ipairs({ "Left", "Middle", "Right", "Title" }) do r[k]:SetShown(head) end
            r.Title:SetText(head and names[i] or ""); r:SetText(head and "" or names[i]); r.Value:SetText(head and "" or tostring(i * 137))
        end)
    end)
    page("achievements_comparison", "achievements", { off = { "AchievementFrameCategories", unpack(LISTED) }, on = { "AchievementFrameComparison", "AchievementFrameComparison.Summary",
        "AchievementFrameComparison.AchievementContainer", "AchievementFrameComparisonHeader" } }, function()
        g("AchievementFrame"):SetWidth(890)
        rows(g("AchievementFrameComparison").AchievementContainer.ScrollBox, "AchievementComparisonTemplate", 4, 52, function(r, i)
            won(r.Player, i, WON[i]); won(r.Friend, 5 - i, ""); r.Friend.Status:SetText(i > 2 and "12/19/26" or "Incomplete")
        end, "Frame")
        return function() g("AchievementFrame"):SetWidth(890) end
    end)

    ---------------------------------------------------------------- professions, the market
    local CRAFT = { "ProfessionsFrame.CraftingPage" }
    page("professions_specializations", "professions", { off = CRAFT, on = { "ProfessionsFrame.SpecPage" } }, function()
        local s = g("ProfessionsFrame").SpecPage
        g("ProfessionsFrame"):SetWidth(1144)
        hide(s.TreePreview, s.UnlockTabButton, s.ViewTreeButton, s.BackToFullTreeButton, s.ViewPreviewButton, s.UndoButton, s.DetailedView.UnlockPathButton)
        s.TreeView.Background:SetAtlas("Professions-Specializations-Background-Blacksmithing", true)
    end)
    page("professions_orders", "professions", { off = CRAFT, on = { "ProfessionsFrame.OrdersPage" } }, function()
        local b, list = g("ProfessionsFrame").OrdersPage.BrowseFrame, {}
        g("ProfessionsFrame"):SetWidth(1105)
        for i, n in ipairs({ "Public", "Guild", "Patron", "Personal" }) do
            local t = b[({ "PublicOrdersButton", "GuildOrdersButton", "NpcOrdersButton", "PersonalOrdersButton" })[i]]
            t.Text:SetText(n); t:SetWidth(90); list[i] = t
        end
        b.OrdersRemainingDisplay.OrdersRemaining:SetText("Orders remaining: 4")
        return tabs(b, list, 1)
    end)
    page("professions_order", "professions", { off = { "ProfessionsFrame.OrdersPage.BrowseFrame", unpack(CRAFT) },
        on = { "ProfessionsFrame.OrdersPage", "ProfessionsFrame.OrdersPage.OrderView" } }, function() g("ProfessionsFrame"):SetWidth(1105) end)
    page("professions_quality", "professions", { on = { "ProfessionsFrame.CraftingPage.SchematicForm.QualityDialog" } })
    page("professions_log", "professions", { on = { "ProfessionsFrame.CraftingPage.CraftingOutputLog" }, beside = 330 })
    local HOUSE = { "AuctionHouseFrame.SearchBar", "AuctionHouseFrame.CategoriesList", "AuctionHouseFrame.BrowseResultsFrame" }
    local BROWSE = { "AuctionHouseFrame.BrowseResultsFrame" }
    page("auction_sell", "auction", { tab = 2, off = HOUSE, on = { "AuctionHouseFrame.ItemSellFrame", "AuctionHouseFrame.ItemSellList" } })
    page("auction_mine", "auction", { tab = 3, off = HOUSE, on = { "AuctionHouseFrame.AuctionsFrame" } }, function()
        local f = g("AuctionHouseFrame").AuctionsFrame
        hide(f.BidFrame, f.BuyoutFrame, f.BidsList)
        f.BidsTab:ClearAllPoints(); f.BidsTab:SetPoint("LEFT", f.AuctionsTab, "RIGHT", 4, 0)
        return tabs(f, { f.AuctionsTab, f.BidsTab }, 1)
    end)
    page("auction_token", "auction", { off = BROWSE, on = { "AuctionHouseFrame.WoWTokenResults" } })
    page("auction_buy", "auction", { off = BROWSE, on = { "AuctionHouseFrame.ItemBuyFrame" } })
    page("auction_buystack", "auction", { off = BROWSE, on = { "AuctionHouseFrame.CommoditiesBuyFrame" } }, function()
        g("AuctionHouseFrame").CommoditiesBuyFrame.BuyDisplay:SetWidth(262) -- (as wide as what stands in it)
    end)

    ---------------------------------------------------------------- the character, spells, the calendar
    page("spellbook_specializations", "spellbook", { title = "Specialization", off = { "PlayerSpellsFrame.SpellBookFrame" },
        on = { "PlayerSpellsFrame.SpecFrame" } }, function()
        local f = g("PlayerSpellsFrame").SpecFrame
        for i, n in ipairs({ "Arms", "Fury", "Protection" }) do
            local c = one("spec" .. n, "Frame", f, "ClassSpecContentFrameTemplate")
            if not c.SpecImage then return end -- (WoW Forever has none)
            local role = i == 3 and "Tank" or "DPS"
            c:ClearAllPoints(); c:SetPoint("TOPLEFT", f, "TOPLEFT", (i - 1) * 537, 0); c:SetPoint("BOTTOM", f, "BOTTOM", 0, 0); c:SetWidth(537)
            c.SpecImage:SetAtlas("spec-thumbnail-warrior-" .. n:lower()); c.SpecName:SetText(n); c.ColumnDivider:SetShown(i < 3)
            c.Description:SetText("A battle-hardened master of weapons, using mobility and overpowering attacks to strike opponents down.")
            c.RoleIcon:SetAtlas("UI-LFG-RoleIcon-" .. role); c.RoleName:SetText(i == 3 and "Tank" or "Damage")
            for _, k in ipairs({ i == 1 and "ActivateButton" or "ActivatedText", i == 1 and "SpecImageBorderOff" or "SpecImageBorderOn", "HoverSpecImageBorder", "ActivationExpandFx" }) do hide(c[k]) end
        end
    end)
    page("calendar_event", "calendar", { on = { "CalendarCreateEventFrame" }, beside = 330 })
    page("character_sets", "character", { off = { "CharacterStatsPane" }, on = { "PaperDollFrame.EquipmentManagerPane" } })
    page("character_titles", "character", { off = { "CharacterStatsPane" }, on = { "PaperDollFrame.TitleManagerPane" } })
    page("character_faction", "character_reputation", { on = { "ReputationFrame.ReputationDetailFrame" }, beside = 230 }, function()
        local d = g("ReputationFrame").ReputationDetailFrame
        d.Title:SetText("The Silvermoon Court")
        if d.ScrollingDescription then
            d.ScrollingDescription.ScrollBox.FontStringContainer.FontString:SetText("The court of the Sunwell, and those who keep its light.")
        end
    end)
end
