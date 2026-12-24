-- What a player sees in the windows WoW Forever has of its own (Blizzard's folders call the game Camelot): the character with its
-- side tabs, inspect, talents and spell book, professions, collections and the social window. Same rules as blizzard_scenes.lua, whose
-- helpers come in as T.
return function(B, ctx, T)
    local env, ns = ctx.env, ctx.ns
    local g, icon, title, hide, item = T.g, T.icon, T.title, T.hide, T.item

    -- the large tabs on a window's side
    local function sides(list, picked)
        for i, t in ipairs(list) do
            t:Show()
            t:SetSize(55, 55); t.Background:SetAtlas("common-sidetab", true); t.SelectedTexture:SetAtlas("common-sidetab-selected", true)
            t.Icon:ClearAllPoints(); t.Icon:SetPoint("CENTER", -3, 0); t.Icon:SetSize(50, 50); t.Icon:SetTexture(icon(40 + i))
            hide(t.TabGlow); t.SelectedTexture:SetShown(i == picked)
        end
        return function() -- the player's click
            for i, t in ipairs(list) do t.SelectedTexture:SetShown(i == picked); if type(rawget(t, "SetChecked")) == "function" then t:SetChecked(i == picked) end end
        end
    end
    B.margin.CharacterFrame = 56
    local PAGES = { "PaperDollFrame", "ReputationFrame", "SkillsFrame", "PVPRankFrame", "TokenFrame", "StatisticsFrame" }
    local function character(page, name)
        local f = g("CharacterFrame")
        f:SetSize(631, 484)
        title(f, name, "atlas:groupfinder-eye-frame")
        for _, n in ipairs(PAGES) do if g(n) then g(n):SetShown(n == page); g(n):SetAllPoints(f) end end
        hide("CharacterStatsPaneScrollBox", "CharacterStatsPanePetScrollBox", "CharacterStatsPane", "PaperDollSidebarTabs", "GearManagerPopupFrame", f.TabIndicators)
        local list, picked = {}, 1
        for i = 1, 6 do list[i] = g("CharacterFrameModeTab" .. i); if PAGES[i] == page then picked = i end end
        for i, t in ipairs(list) do
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", i == 1 and f.ModeTabs or list[i - 1], i == 1 and "TOPLEFT" or "BOTTOMLEFT", 0, i == 1 and 0 or -2)
        end
        return f, sides(list, picked)
    end
    -- rows of the lists on the left: heads and entries
    local function entries(box, words, heads, head, entry, fill)
        local top, all = 0, {}
        for i, n in ipairs(words) do
            local isHead = heads[i]
            local r = B.Create("Button", nil, box, isHead and head or entry)
            local h = isHead and 28 or 30
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -top); r:SetPoint("RIGHT", box, "RIGHT", 0, 0); r:SetHeight(h)
            top = top + h + 2
            if isHead then
                r.Name:SetText(n); r.StateIcon:SetAtlas(i == 1 and "common-button-list-minus" or "common-button-list-plus", true)
            else
                r.Content:SetAllPoints(r); r.Content.Name:SetText(n); hide(r.Content.BackgroundHighlight)
                fill(r.Content, i)
            end
            all[i] = r
        end
        T.serve(box, all)
    end
    local function bar(b, words, part, r, gr, bl)
        b.Text:SetText(words)
        b.Fill:ClearAllPoints(); b.Fill:SetPoint("LEFT", b.FillArea, "LEFT", 0, 0); b.Fill:SetSize(148 * part, 15); b.Fill:SetVertexColor(r, gr, bl)
        hide(b.BonusIcon)
    end

    B.scenes.character = { window = "CharacterFrame", fill = function()
        local f, click = character("PaperDollFrame", "Phoenixia")
        g("CharacterLevelText"):SetText("Level 60 Mage")
        for i, slot in ipairs({ "Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist", "Hands", "Waist", "Legs", "Feet", "Finger0", "Finger1",
            "Trinket0", "Trinket1", "MainHand", "SecondaryHand", "Ranged" }) do
            local b = g("Character" .. slot .. "Slot")
            if b then
                for _, c in ipairs({ b:GetChildren() }) do if c ~= b.BorderFrame then c:Hide() end end
                for _, r in ipairs({ b:GetRegions() }) do r:Hide() end
                item(b, i, i ~= 6 and i ~= 7 and (i % 3 == 0 and 4 or 3) or nil)
                if i == 6 or i == 7 then b.icon:SetTexture("Interface\\PaperDoll\\UI-PaperDoll-Slot-Shirt") end
            end
        end
        local scene = g("CharacterModelScene")
        hide(scene.ControlFrame, scene.GearEnchantAnimation, scene.BackgroundTopRight, scene.BackgroundBotLeft, scene.BackgroundBotRight,
            "PetPaperDollPetHappinessInfo", "PetPaperDollFrameExpBar", "PaperDollPetLevelInfo", g("PaperDollFrame").TabIndicators, scene.GamepadFocusIndicator)
        local back = scene.BackgroundTopLeft
        back:ClearAllPoints(); back:SetAllPoints(scene); back:SetColorTexture(0.13, 0.13, 0.15, 1)
        for _, k in ipairs({ "TitleManagerPane", "EquipmentManagerPane" }) do hide(g("PaperDollFrame")[k]) end
        g("PaperDollSidebarTabs"):Show()
        for i = 1, 4 do
            local t = g("PaperDollSidebarTab" .. i)
            t.Icon:SetTexture(icon(30 + i)); t:SetShown(i < 4); t:SetChecked(i == 1)
        end
        local pane = g("CharacterStatsPaneScrollBox")
        pane:Show(); pane.ClassBackground:SetAtlas("UI-Character-Info-Mage-BG", true)
        local box, top, all = pane.ScrollBox, 0, {}
        for i, v in ipairs({ "Attributes", { "Strength", "30" }, { "Agility", "41" }, { "Stamina", "214" }, { "Intellect", "322" }, { "Spirit", "145" },
            "Spells", { "Spell Damage", "486" }, { "Spell Crit", "18.4%" }, { "Spell Hit", "6%" }, "Defense", { "Armor", "1,066" }, { "Dodge", "7.1%" } }) do
            local head = type(v) == "string"
            local r = B.Create("Frame", nil, box, head and "CharacterStatFrameCategoryScrollBoxElementTemplate" or "CharacterStatFrameScrollBoxLabelElementTemplate")
            r:ClearAllPoints(); r:SetPoint("TOP", box, "TOP", 0, -top)
            if head then r.Title:SetText(v); r:SetSize(197, 32); top = top + 34
            else r.Label:SetText(v[1] .. ":"); r.Value:SetText(v[2]); r.Background:SetShown(i % 2 == 0); r:SetSize(187, 18); top = top + 18 end
            all[i] = r
        end
        T.serve(box, all)
        rawset(env, "GetInventoryItemQuality", function(_, id) return id and 4 or nil end)
        return function()
            click()
            if ns.modules.ItemLevel then ns.modules.ItemLevel.StyleStats() end
        end
    end }
    B.scenes.character_reputation = { window = "CharacterFrame", fill = function()
        local _, click = character("ReputationFrame", "Reputation")
        local rf = g("ReputationFrame")
        if rf.filterDropdown.Text then rf.filterDropdown.Text:SetText("All") end
        entries(rf.ScrollBox, { "Alliance", "Stormwind", "Ironforge", "Darnassus", "Steamwheedle Cartel", "Booty Bay", "Ratchet" }, { [1] = true, [5] = true },
            "ReputationHeaderTemplate", "ReputationEntryTemplate", function(c, i)
                hide(c.ParagonIcon, c.AccountWideIcon)
                bar(c.ReputationBar, ({ "Honored", "Friendly", "Neutral" })[i % 3 + 1], 0.2 + i * 0.1, 0, 0.6, 0.1)
            end)
        local d = rf.ReputationDetailFrame
        d:Show(); d.Title:SetText("Stormwind"); d.Subtitle:SetText("Alliance"); hide(d.EmptyText); d.Footer:SetHeight(86)
        bar(d.StandingBar, "Honored", 0.6, 0, 0.6, 0.1)
        return click
    end }
    B.scenes.character_pvp = { window = "CharacterFrame", fill = function()
        local _, click = character("PVPRankFrame", "PvP")
        local p = g("PVPRankFrame")
        p.SeasonTimerField:SetText("12 days left"); hide(p.DetailFrame)
        local m = p.MainInfoFrame
        m.CurrentSeasonField:SetText("Season 1"); m.CurrentRankField:SetText("Sergeant"); m.CurrentRankProgressField:SetText("1,240 / 3,000")
        local r = m.RankProgressBarDisplay
        r.Bar:SetAtlas("UI-Character-Info-Honor-Bar"); r.Background:SetAtlas("UI-Character-Info-Honor-Bar-BG-Alliance", true)
        r.FactionBadge:SetAtlas("UI-Character-Info-Honor-Icon-3", true); hide(r.DropDown)
        return click
    end }
    B.scenes.character_skills = { window = "CharacterFrame", fill = function()
        local _, click = character("SkillsFrame", "Skills")
        entries(g("SkillsFrame").ScrollBox, { "Professions", "Alchemy", "Herbalism", "Secondary Skills", "Cooking", "First Aid", "Fishing", "Weapon Skills", "Staves", "Wands" },
            { [1] = true, [4] = true, [8] = true }, "SkillsHeaderTemplate", "SkillsEntryTemplate", function(c, i)
                bar(c.SkillsBar, (i * 27) .. " / 300", i * 0.09, 0.2, 0.4, 0.9)
            end)
        local d = g("SkillsFrame").SkillDetailFrame
        d:Show(); d.Title:SetText("Alchemy"); d.Subtitle:SetText("Profession"); hide(d.EmptyText)
        bar(d.RankBar, "54 / 300", 0.18, 0.2, 0.4, 0.9)
        return click
    end }

    ---------------------------------------------------------------- talents and spell book
    local function pages(page, name)
        local f = g("PlayerSpellsFrame")
        title(f, name, "atlas:groupfinder-eye-frame")
        for _, k in ipairs({ "SpecFrame", "TalentsFrame", "SpellBookFrame" }) do f[k]:SetShown(k == page) end
        f:SetSize(page == "TalentsFrame" and 1218 or 1154, page == "TalentsFrame" and 708 or 728)
        local sys, list = f.TabSystem, {}
        for _, t in ipairs(rawget(sys, "tabs") or {}) do t:Hide() end -- (of the scene before)
        for i, n in ipairs({ "Talents", "Spellbook" }) do
            local t = B.Create("Button", nil, sys, "TabSystemButtonTemplate")
            t.Text:SetText(n); t:SetWidth(100)
            t:SetPoint("TOPLEFT", i == 1 and sys or list[1], i == 1 and "TOPLEFT" or "TOPRIGHT", i == 1 and 0 or 1, 0)
            local open = (page == "TalentsFrame") == (i == 1)
            rawset(t, "isSelected", open)
            for _, k in ipairs({ "Left", "Middle", "Right" }) do t[k]:SetShown(not open); t[k .. "Active"]:SetShown(open) end
            t:SetEnabled(not open)
            list[i] = t
        end
        rawset(sys, "tabs", list); sys:SetSize(210, 32)
        return f
    end
    -- tabs that stand on a page (a TabSystem with its tabs on top)
    local function top(sys, words, picked, width)
        sys:SetSize(#words * (width + 1), 32)
        for i, n in ipairs(words) do
            local t = B.Create("Button", nil, sys, "TabSystemButtonTemplate")
            t.isTabOnTop = true; t.isSelected = i == picked
            t:ClearAllPoints(); t:SetPoint("BOTTOMLEFT", sys, "BOTTOMLEFT", (i - 1) * (width + 1), 0); t:SetSize(width, 32)
            for _, k in ipairs({ "Left", "Middle", "Right" }) do t[k]:SetShown(i ~= picked); t[k .. "Active"]:SetShown(i == picked) end
            t.Text:SetText(n)
        end
    end
    B.scenes.spellbook = { window = "PlayerSpellsFrame", fill = function()
        local sb = pages("SpellBookFrame", "Spellbook").SpellBookFrame
        hide(sb.BookBGHalved, sb.SearchPreviewContainer, sb.SearchBoxIcon, sb.PreviousCategoryIcon, sb.NextCategoryIcon, sb.SettingsTopFaceIcon, sb.BookCornerFlipbook,
            sb.AssistedCombatRotationSpellFrame)
        sb:ClearAllPoints(); sb:SetPoint("BOTTOMLEFT", g("PlayerSpellsFrame"), "BOTTOMLEFT", 3, 4)
        top(sb.CategoryTabSystem, { "Mage", "General" }, 1, 90)
        for side = 1, 2 do
            local view = sb.PagedSpellsFrame["View" .. side]
            local head = B.Create("Frame", nil, view, "SpellBookHeaderTemplate")
            head:ClearAllPoints(); head:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0); head:SetSize(440, 50)
            head.Text:SetText(side == 1 and "Fire" or "Frost")
            for i = 0, 7 do
                local s = B.Create("Frame", nil, view, "SpellBookItemTemplate")
                s:ClearAllPoints(); s:SetPoint("TOPLEFT", head, "BOTTOMLEFT", (i % 2) * 226, -14 - math.floor(i / 2) * 72)
                s.TextContainer.Name:SetText(({ "Fireball", "Pyroblast", "Fire Blast", "Scorch", "Flamestrike", "Fire Ward" })[i % 6 + 1])
                s.TextContainer.SubName:SetText("Rank " .. (i % 5 + 1)); hide(s.TextContainer.RequiredLevel)
                s.Button.Icon:SetTexture(icon(160 + i)); s.Button.Border:SetAtlas("spellbook-item-iconframe", true); s.Button.Border:SetPoint("CENTER")
            end
        end
    end }
    B.scenes.talents = { window = "PlayerSpellsFrame", fill = function()
        local t = pages("TalentsFrame", "Talents").TalentsFrame
        t:ClearAllPoints(); t:SetPoint("BOTTOM", g("PlayerSpellsFrame"), "BOTTOM", 0, 4)
        for _, k in ipairs({ "ClassBackground", "OverlayBackgroundRight", "OverlayBackgroundMid" }) do t[k]:SetAtlas("talents-background-mage-fire", true) end
        for _, k in ipairs({ "Clouds1", "Clouds2", "AirParticlesClose", "AirParticlesFar", "ActivationExpandFx", "ActivationClassFx", "ActivationClassFx2",
            "ActivationClassFx3", "ActivationClassFx4", "ActivationTitansFX", "HeroTalentsContainer", "SearchPreviewContainer", "SearchBoxIcon", "InspectCopyButton",
            "GamepadPrimaryTabIcon", "GamepadSecondaryTabIcon", "SettingsTopFaceIcon", "GamepadUndoButton", "UndoButton", "FxModelScene" }) do hide(t[k]) end
        hide(t.ActiveSpec.ActivateButton)
        t.ActiveSpec.ActiveLabel:SetText("Active")
        t.ClassCurrencyDisplay.UnspentLabel:SetText("Unspent"); t.ClassCurrencyDisplay.CurrentAmountContainer.CurrencyAmount:SetText("4")
        t.ClassCurrencyDisplay:SetSize(170, 45)
        top(t.TabSystem, { "Primary", "Secondary" }, 1, 110)
        t.SearchBox:ClearAllPoints(); t.SearchBox:SetPoint("LEFT", t.LoadSystem, "RIGHT", 40, 0); t.SearchBox:SetSize(180, 20)
    end }

    ---------------------------------------------------------------- windows with tabs on their side
    B.margin.InspectFrame, B.margin.CollectionsJournal, B.margin.ProfessionsFrame = 56, 56, 56
    local function beside(window, list, at)
        for i, t in ipairs(list) do t:ClearAllPoints(); t:SetPoint("TOPLEFT", window, "TOPRIGHT", 0, at - (i - 1) * 57) end
        return sides(list, 1)
    end
    B.scenes.inspect = { window = "InspectFrame", fill = function()
        local f = g("InspectFrame")
        title(f, "Thalindra", "atlas:groupfinder-eye-frame")
        hide("InspectFrameTab1", "InspectFrameTab2", "InspectFrameTab3", f.TabIndicators, "InspectPVPFrame", "InspectGuildFrame")
        g("InspectPaperDollFrame").ViewButton:SetWidth(150)
        return beside(f, { g("InspectFrameModeTab1"), g("InspectFrameModeTab2"), g("InspectFrameModeTab3") }, -30)
    end }
    B.scenes.journal, B.scenes.journal_boss, B.scenes.character_currency = nil, nil, nil -- (Retail's)
    local collections = B.scenes.collections.fill
    B.scenes.collections = { window = "CollectionsJournal", fill = function()
        collections()
        local f = g("CollectionsJournal")
        hide(g("MountJournal").MountDisplay.NoMounts)
        local c = f.TabContainer
        return beside(f, { c.MountsTab, c.PetsTab, c.ToysTab, c.HeirloomsTab, c.WardrobeTab }, -60)
    end }
    local professions = B.scenes.professions.fill
    B.scenes.professions = { window = "ProfessionsFrame", fill = function()
        local after = professions()
        local f, list = g("ProfessionsFrame"), {}
        f:SetSize(673, 594)
        list[1] = f.ProfessionsOverviewTab
        for i = 1, 4 do list[i + 1] = f["Professions" .. i .. "Tab"] end
        for i = 5, 7 do hide(f["Professions" .. i .. "Tab"]) end
        hide(f.TabIndicators, f.BookPage)
        local click = beside(f, list, -60)
        return function() if after then after() end; click() end
    end }

    local made = {}
    local function one(key, kind, parent, template)
        made[key] = made[key] or B.Create(kind, nil, parent, template)
        return made[key]
    end
    ---------------------------------------------------------------- the group finder: one window around three pages
    B.margin.LFGParentFrame = 56
    local CLASS = { "warrior", "priest", "mage", "rogue", "hunter", "druid" }
    local INK = { warrior = { .78, .61, .43 }, priest = { 1, 1, 1 }, mage = { .25, .78, .92 }, rogue = { 1, .96, .41 }, hunter = { .67, .83, .45 }, druid = { 1, .49, .04 } }
    local function finder(page)
        local w, list = g("LFGParentFrame"), {}
        for _, n in ipairs({ "LFGListingFrame", "LFGBrowseFrame", "LFGWhoListFrame" }) do
            g(n):SetShown(n == page); g(n):ClearAllPoints(); g(n):SetAllPoints(w); title(g(n), "Looking For Group")
        end
        hide(w.Tab1, w.Tab2, w.Tab3)
        local eye = g("LFGParentFramePortrait")
        eye:Show(); hide(eye.EyeInitial, eye.EyeSearchingLoop, eye.EyeMouseOver, eye.EyePokeInitial, eye.EyePokeLoop, eye.EyePokeEnd)
        for i, k in ipairs({ "ListingTab", "BrowsingTab", "WhoListingTab" }) do list[i] = w[k] end
        local click = sides(list, page == "LFGListingFrame" and 1 or page == "LFGBrowseFrame" and 2 or 3)
        for _, t in ipairs(list) do t.Icon:SetSize(30, 30) end
        return g(page), click
    end
    B.scenes.lfgbrowse = { window = "LFGParentFrame", fill = function() -- (LFGBrowseSearchEntry_Update)
        local f, click = finder("LFGBrowseFrame")
        f.CategoryDropdown.Text:SetText("Dungeons"); f.ActivityDropdown.Text:SetText("All Activities")
        f.CategoryDropdown:SetSize(150, 25); f.ActivityDropdown:SetSize(150, 25)
        hide(f.NoResultsFound, f.SearchingSpinner)
        local list, top = {}, 0
        local function row(kind, height, fill)
            local r = one(kind .. #list, "Button", f.ScrollBox, kind)
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", f.ScrollBox, "TOPLEFT", 0, -top); r:SetPoint("RIGHT", f.ScrollBox, "RIGHT", 0, 0); r:SetHeight(height)
            top = top + height; list[#list + 1] = r
            r:Show(); fill(r)
        end
        local function head(words) row("LFGBrowseSearchEntryGroupingTemplate", 36, function(r) r.CategoryLabel:SetText(words); hide(r.Highlight) end) end
        local function group(i, name, what, solo, picked)
            row("LFGBrowseSearchEntryTemplate", 52, function(r)
                local class = CLASS[i]
                r.Name:SetText(name); r.Name:SetTextColor(unpack(INK[class])); r.ActivityName:SetText(what); r.ActivityName:SetTextColor(.5, .5, .5)
                hide(r.NewPlayerFriendlyIcon, r.DiscordIcon, r.Highlight); r.Selected:SetShown(picked or false); r.PartyIcon:SetShown(not solo)
                r.Level:SetShown(solo or false); r.ClassIcon:SetShown(solo or false); r.Level:SetText("Lvl 5" .. i); r.Level:SetTextColor(.5, .5, .5)
                r.Name:ClearAllPoints(); r.Name:SetPoint("TOPLEFT", r.PartyIcon, solo and "TOPLEFT" or "TOPRIGHT", solo and 5 or 0, 0)
                r.Level:ClearAllPoints(); r.Level:SetPoint("BOTTOMLEFT", r.Name, "BOTTOMRIGHT", 4, 0); r.ClassIcon:SetAtlas("groupfinder-icon-class-" .. class)
                local d = r.DataDisplay
                hide(d.Comment, d.RoleCount, d.PlayerCount, d.DelistButton); d.Solo:SetShown(solo or false); d.Enumerate:SetShown(not solo)
                for k, role in ipairs({ "tank", "heal", "dps" }) do
                    d.Solo.Roles[k]:SetShown(k == 2 or k == i % 3 + 1); d.Solo.Roles[k]:SetAtlas("groupfinder-icon-role-micro-" .. role)
                end
                for k = 1, 5 do
                    d.Enumerate.Icons[k]:SetAtlas(k > i and "groupfinder-icon-role-large-" .. (k == 5 and "tank" or k == 4 and "heal" or "dps") or "groupfinder-icon-emptyslot")
                end
            end)
        end
        head("Groups")
        group(1, "Brann", "Blackrock Depths"); group(2, "Thalindra", "Stratholme", false, true); group(3, "Sezzara", "Scholomance")
        head("Solo Players")
        group(4, "Lampwick", "Dire Maul: East", true); group(5, "Korvas", "3 activities", true)
        T.serve(f.ScrollBox, list)
        return click
    end }
    local function listing(view)
        local f, click = finder("LFGListingFrame")
        for _, k in ipairs({ "CategoryView", "ActivityView", "LockedView" }) do f[k]:SetShown(k == view) end
        for i, k in ipairs({ "Tank", "Healer", "DPS" }) do
            local b = f.SoloRoleButtons[k]
            b.CheckButton:SetChecked(i == 2); b.CheckButton:GetCheckedTexture():SetShown(i == 2); hide(b.cover, b.CheckButton:GetDisabledCheckedTexture())
            b.Background:SetAtlas("UI-LFG-RoleIcon-" .. k .. "-Background", true)
        end
        hide(f.NewPlayerFriendlyButton.CheckButton:GetCheckedTexture(), f.NewPlayerFriendlyButton.CheckButton:GetDisabledCheckedTexture())
        f.PostButton:SetText("List Self"); f.DividerFrame.Divider:SetRotation(math.pi / 2)
        return f, click
    end
    B.scenes.lfglisting = { window = "LFGParentFrame", fill = function()
        local f, click = listing("CategoryView")
        local art = { "dungeons", "raids-warlords", "questing", "battlegrounds", "custom-pve" }
        for i, n in ipairs({ "Dungeons", "Raids", "Quests & Zones", "Player vs. Player", "Custom" }) do
            local b = f.CategoryView.CategoryButtons[1]
            if i > 1 then
                b = one("category" .. i, "Button", f.CategoryView, "LFGListingCategoryTemplate")
                b:ClearAllPoints(); b:SetPoint("TOP", f.CategoryView.CategoryButtons[i - 1] or f.CategoryView.CategoryButtons[1], "BOTTOM", 0, -4)
                f.CategoryView.CategoryButtons[i] = b
            end
            b:SetSize(418, 67); b:SetText(n); b.Label:SetText(n); b.Icon:SetAtlas("groupfinder-button-" .. art[i])
        end
        return click
    end }
    B.scenes.lfglisting_activities = { window = "LFGParentFrame", fill = function()
        local f, click = listing("ActivityView")
        local v = f.ActivityView
        v.PlayStyleDropdown.Text:SetText("Fun (Relaxed)"); v.VoiceChatDropdown:SetSize(220, 25); v.VoiceChatDropdown.Text:SetText("None")
        v.VoiceChatLabel:ClearAllPoints(); v.VoiceChatLabel:SetPoint("RIGHT", v.VoiceChatDropdown, "LEFT", -8, 0)
        v.Comment:ClearAllPoints(); v.Comment:SetPoint("BOTTOM", 0, 55); v.Comment.EditBox.Instructions:SetText("Description of your group")
        v.ScrollBox:ClearAllPoints(); v.ScrollBox:SetPoint("TOPLEFT", 0, -46); v.ScrollBox:SetPoint("BOTTOMRIGHT", -28, 124)
        v.LevelRangesCheckbox.Checkbox:GetCheckedTexture():SetShown(true)
        T.rows(v.ScrollBox, "LFGListingActivityRowTemplate", 8, 24, function(r, i)
            local top = i == 1 or i == 6
            r.ExpandOrCollapseButton:SetShown(top); r.ExpandOrCollapseButton:SetNormalTexture("Interface\\Buttons\\UI-" .. (i == 6 and "PlusButton-Up" or "MinusButton-Up"))
            r.CheckButton:SetChecked(i == 1 or i == 3); r.CheckButton:GetCheckedTexture():SetShown(i == 1 or i == 3); hide(r.CheckButton:GetDisabledCheckedTexture())
            if i == 1 then r.CheckButton:GetCheckedTexture():SetTexture("Interface\\Buttons\\UI-MultiCheck-Up") end
            r.NameButton.Name:SetText(({ "Eastern Kingdoms", "Blackrock Depths", "Stratholme", "Scholomance", "Sunken Temple", "Kalimdor", "Dire Maul: East", "Maraudon" })[i])
            r.NameButton.Name:SetFontObject(top and "LFGActivityHeader" or i == 5 and "LFGActivityEntryTrivial" or "LFGActivityEntry")
            r.Level:SetShown(not top); r.Level:SetText(({ "", "(52-60)", "(58-60)", "(58-60)", "(50-56)", "", "(56-60)", "(46-55)" })[i])
        end)
        return click
    end }
    B.scenes.lfgwho = { window = "LFGParentFrame", fill = function() -- (LFGWhoListButtonMixin:InitButton)
        local f, click = finder("LFGWhoListFrame")
        f.WhoFrameTotals:SetText("4 people found (4 shown)")
        T.rows(f.ScrollBox, "LFGWhoListButtonTemplate", 4, 74, function(r, i)
            r:SetHeight(69); r.Selected:SetShown(i == 2)
            r.Name:SetText(({ "Brann", "Thalindra", "Sezzara", "Lampwick" })[i]); r.Level:SetText("Level 6" .. (i - 1) % 2); r.Race:SetText(({ "Dwarf", "Night Elf", "Troll", "Gnome" })[i])
            r.Class:SetText(CLASS[i]:gsub("^%l", string.upper)); r.Class:SetTextColor(unpack(INK[CLASS[i]])); r.Variable:SetText("Silvermoon City"); r.GuildName:SetText("<Keepers of the Last Ward>")
        end)
        return click
    end }

    ---------------------------------------------------------------- the legacy window: rewards, challenges, the tree
    B.margin.LegacySystemFrame = 56
    local function legacy(page, name)
        local f, click = g("LegacySystemFrame"), nil
        title(f, name, "atlas:groupfinder-eye-frame")
        for i, k in ipairs({ "RewardTrackPage", "ChallengesPage", "TreePage" }) do
            f[k]:SetShown(k == page)
            if k == page then click = sides({ f.LegacyRewardTrackTab, f.LegacyChallengeTab, f.LegacyTreeTab }, i) end
        end
        hide(f.TabIndicators)
        return f[page], click
    end
    B.scenes.legacysystemframe = nil
    B.scenes.legacy_rewards = { window = "LegacySystemFrame", fill = function()
        local p, click = legacy("RewardTrackPage", "Legacy Rewards")
        local track, bar = p.LegacyRewardProgressFrame, p.LegacyRewardProgressBar
        p.Points:SetText("1240"); bar:SetMinMaxValues(0, 100); bar:SetValue(63); track:Show(); hide(track.ClipFrame.ParagonLevelFrame)
        for i, n in ipairs({ "Reins of the Old Road", "Title: the Patient", "Satchel of the First Ward", "Lantern of Lordaeron" }) do
            local c = one("card" .. i, "Frame", track, "LegacyRewardCardTemplate")
            local kind = i < 3 and "earned" or i == 3 and "lastEarned" or ""
            local function art(key) return rawget(c, kind == "" and key:sub(1, 1):lower() .. key:sub(2) or kind .. key) or rawget(c, "earned" .. key) end
            c:ClearAllPoints(); c:SetPoint("TOP", track, "TOPLEFT", 849 * ({ 0.12, 0.38, 0.63, 0.88 })[i], -14)
            c.RewardCardBG:SetAtlas(art("BackgroundFrameAtlas"), true); c.IconBorder:SetAtlas(art("IconBorderAtlas")); c.LevelSquare:SetAtlas(art("LevelSquareFrameAtlas"), true)
            c.Icon:SetTexture(icon(160 + i)); c.Icon:SetDesaturated(i == 4); c.Level:SetText(tostring(i * 400)); c.RewardName:SetText(n); c.EarnedCheckmark:SetShown(i < 4)
            for _, k in ipairs({ "Level", "RewardName" }) do c[k]:SetTextColor(i < 4 and 1 or 0.5, i < 4 and 1 or 0.5, i < 4 and 1 or 0.5) end
        end
        return click
    end }
    B.scenes.legacy_challenges = { window = "LegacySystemFrame", fill = function()
        local p, click = legacy("ChallengesPage", "Legacy Challenges")
        local s = p.LegacyChallengePointSummary
        s.PointsBar:SetMinMaxValues(0, 100); s.PointsBar:SetValue(41); s.PointsBar.Text:SetText("410 / 1000"); s.Shield.Points:SetText("41")
        T.rows(p.CategoryList.ScrollBox, "LegacyChallengeCategoryTemplate", 6, 26, function(r, i)
            r:SetWidth(296); r.ButtonText:SetText(({ "Dungeons", "Leveling", "Professions", "Player vs. Player", "Exploration", "Seasonal" })[i])
            r.ButtonText:SetTextColor(0.5, 0.5, 0.5); hide(r.NotificationIcon); if i > 2 then hide(r.CollapseButton) end
        end)
        T.rows(p.DetailPane.ScrollBox, "LegacyChallengeTemplate", 4, 127, function(r, i)
            local won = i < 3
            r:SetHeight(122); r.completed = won
            r.Label:SetText(({ "The Long Way Round", "No Rest for the Wary", "Five Lanterns", "Master of None" })[i])
            r.Description:SetText("Reach level 60 without dying, by foot or by flight master alone."); r.Description:SetWidth(400)
            r.Background:SetAtlas(won and "Legacy-Challenge-Cards" or "Legacy-Challenge-Cards-Disable")
            r.TitleBar:SetAtlas(won and "Legacy-Challenge-Cards-Ribbon-Brown" or "Legacy-Challenge-Cards-Ribbon-Brown-Disable")
            r.SelectedOverlay:SetShown(i == 1); r.Icon.texture:SetTexture(icon(170 + i)); r.Icon.texture:SetDesaturated(not won)
            r.Shield.Points:SetText(tostring(i * 5)); r.Shield.Check:SetShown(won); r.Shield.CheckBackground:SetShown(won); r.Shield.DateCompleted:SetText("12/19/26"); r.Shield.DateCompleted:SetShown(won)
            for _, k in ipairs({ "Label", "Description" }) do r[k]:SetTextColor(won and 1 or 0.5, won and 1 or 0.5, won and 1 or 0.5) end
        end)
        return click
    end }
    B.scenes.legacy_tree = { window = "LegacySystemFrame", fill = function()
        local p, click = legacy("TreePage", "Legacy Tree")
        local s, t = p.LegacyTreeSelectionPanel.TreeSelections, p.LegacyTreeTraitPanel
        p.LegacyTreePointSummary.AvailablePointsLabel:SetText("12 points available"); p.LegacyTreePointSummary.Shield.Points:SetText("41")
        for i = 1, 3 do
            local b = one("tree" .. i, "CheckButton", s, "LegacyTreeButtonTemplate")
            b:ClearAllPoints(); b:SetPoint("TOP", s, "TOP", 0, -(i - 1) * 100); b:SetSize(67, 67)
            b.Ring:SetAtlas("Legacy-Tree-Frame-Card-Ring", true); b:GetNormalTexture():SetTexture(icon(176 + i)); b.SelectedGlow:SetShown(i == 1)
            hide(b.DisabledOverlay, b.New, b.Flash, b:GetCheckedTexture())
        end
        t.SelectedTreeIcon.SelectedTreeLabel:SetText("The Wanderer"); t.SelectedTreeIcon:SetSize(120, 120)
        t.SelectedTreeIcon.Ring:SetAtlas("Legacy-Tree-Frame-Ring-Big", true); t.SelectedTreeIcon:GetNormalTexture():SetTexture(icon(177))
        hide(t.SelectedTreeIcon.DisabledOverlay, t.SelectedTreeIcon.New, t.SelectedTreeIcon.Flash, t.SelectedTreeIcon:GetCheckedTexture(), t.UndoButton)
        t.SpentPointsFrame.Text:SetText("7")
        return click
    end }
end
