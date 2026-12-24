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
        rawset(box, "ForEachFrame", function(_, fn) for _, r in ipairs(all) do fn(r) end end); rawset(box, "Update", function() end)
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
        rawset(box, "ForEachFrame", function(_, fn) for _, r in ipairs(all) do fn(r) end end); rawset(box, "Update", function() end)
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
end
