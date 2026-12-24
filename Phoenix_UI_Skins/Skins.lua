local _, ns = ...
local Skin, Style, W = ns.Skin, ns.Style, ns.Widgets

--[[ Skins: Blizzard's own windows and dialogs in Phoenix's look, one switch per window. This file knows the windows (M.WINDOWS),
    the shell around each and the tabs; Dress.lua walks what is inside and Controls.lua draws the controls; the other files
    hold what only one window has. Load-on-demand windows (talents, collections, professions, auction house …) are dressed
    when their Blizzard addon loads.

    Safety: art is hidden with alpha only (Skin:HideRegion records the original), our textures and frames are added beside
    it, and state (an open tab, a picked row) follows post-hooks. Nothing is re-parented, resized or written onto a Blizzard
    frame, so secure buttons inside these windows stay untainted. The item slots of the bags and the bank belong to Bags. ]]
local M = ns:NewModule("Skins", {
    label = "SKINS", desc = "SKINS_DESC", category = "interface", order = 5, reloadOnToggle = true,
    -- The game's own windows first: Phoenix's replacement windows (own*) are all off until switched on. What is on dresses
    -- Blizzard's own window and moves nothing.
    defaults = {
        gameMenu = true, microMenu = false, worldMap = true, popups = true, readyCheck = true,
        character = true, inspect = true, spellbook = true, groupFinder = true, collections = true, professions = true,
        auction = true, mail = true, merchant = true, gossip = true, loot = true, achievements = true, journal = true,
        calendar = true, communities = true, friends = true, settings = true, vault = true, keystone = true,
        trade = true, dressUp = true, transmog = true, bags = true, housing = true, pvpMatch = true, others = true, pgf = true,
        alerts = false,
        ownMail = false, ownMerchant = false, merchantWide = false, ownFriends = false, ownAchievements = false,
        ownCalendar = false, ownVault = false, ownCollections = false, ownJournal = false,
        ownCharacter = false, ownGuild = false, ownProfessions = false, ownQuestLog = false,
        ownLoot = false, lootPlace = "blizzard", lootSort = "quality", lootPos = {},
        ownGossip = false, gossipPlace = "blizzard", gossipPos = {}, gossipPortrait = true,
        ownQuest = false, questPlace = "blizzard", questPos = {},
        ownInspect = false,
        backdrop = Style.Background({ alpha = 0.96 }), border = Style.Border({ shadow = "soft" }),
        titleStyle = "phoenix", closeStyle = "phoenix", tabs = true, darkPages = true,
        moveWindows = false, movedWindows = {}, mailAlts = false,
    },
})

-- true while Blizzard's windows wear Phoenix's own look, and not the game's metal frames in Phoenix's colour
function M.OwnLook() return M.db.titleStyle ~= "blizzard" end

-- Dedicated window skins register here: SETUPS run on enable and whenever a Blizzard addon loads (they must be
-- safe to call again), RESKINS run on every settings change (live on / off) and with every theme.
M.SETUPS, M.RESKINS = {}, {}
function M:RunSetups() for _, fn in ipairs(self.SETUPS) do ns.SafeCall(self[fn], self) end end
function M:RunReskins() for _, fn in ipairs(self.RESKINS) do ns.SafeCall(self[fn], self) end end

-- key -> frames (global names), the Blizzard addon that creates them (nil = always loaded), dialog = small
-- panel look (no title strip), still = never moved (the game stacks its bags by itself), feature = client gate (ns:Supports).
M.WINDOWS = {
    { key = "gameMenu", frames = { "GameMenuFrame" }, dialog = true },
    { key = "popups", frames = { "StaticPopup1", "StaticPopup2", "StaticPopup3", "StaticPopup4" }, dialog = true },
    { key = "readyCheck", frames = { "ReadyCheckListenerFrame" }, dialog = true },
    { key = "character", frames = { "CharacterFrame" } },
    { key = "inspect", frames = { "InspectFrame" }, addon = "Blizzard_InspectUI" },
    { key = "spellbook", frames = { "PlayerSpellsFrame" }, addon = "Blizzard_PlayerSpells" },
    { key = "groupFinder", frames = { "PVEFrame" }, addon = "Blizzard_GroupFinder" },
    { key = "groupFinder", frames = { "PVPUIFrame" }, addon = "Blizzard_PVPUI" },
    { key = "groupFinder", frames = { "LFGListingFrame", "LFGBrowseFrame", "LFGWhoListFrame" },
        addon = "Blizzard_GroupFinder_VanillaStyle" }, -- (WoW Forever)
    { key = "groupFinder", frames = { "LFDRoleCheckPopup", "LFGListInviteDialog", "LFGListApplicationDialog", "LFGInvitePopup",
        "PVPReadyDialog", "RolePollPopup" }, dialog = true },
    { key = "collections", frames = { "CollectionsJournal" }, addon = "Blizzard_Collections" },
    { key = "professions", frames = { "ProfessionsFrame", "InspectRecipeFrame" }, addon = "Blizzard_Professions" },
    { key = "professions", frames = { "ProfessionsBookFrame" }, addon = "Blizzard_ProfessionsBook" },
    { key = "professions", frames = { "ProfessionsCustomerOrdersFrame" }, addon = "Blizzard_ProfessionsCustomerOrders" },
    { key = "auction", frames = { "AuctionHouseFrame" }, addon = "Blizzard_AuctionHouseUI" },
    { key = "mail", frames = { "MailFrame", "OpenMailFrame" } },
    { key = "merchant", frames = { "MerchantFrame" } },
    { key = "gossip", frames = { "GossipFrame", "QuestFrame", "ItemTextFrame", "QuestLogPopupDetailFrame" } },
    { key = "loot", frames = { "LootFrame", "GroupLootFrame1", "GroupLootFrame2", "GroupLootFrame3", "GroupLootFrame4",
        "GroupLootHistoryFrame" } },
    { key = "achievements", frames = { "AchievementFrame" }, addon = "Blizzard_AchievementUI" },
    { key = "journal", frames = { "EncounterJournal" }, addon = "Blizzard_EncounterJournal" },
    { key = "calendar", frames = { "CalendarFrame" }, addon = "Blizzard_Calendar" },
    { key = "communities", frames = { "CommunitiesFrame" }, addon = "Blizzard_Communities" },
    { key = "communities", frames = { "GuildControlUI" }, addon = "Blizzard_GuildControlUI" },
    { key = "friends", frames = { "FriendsFrame", "SocialUIFrame" } },
    { key = "friends", frames = { "ChannelFrame" }, addon = "Blizzard_Channels" },
    { key = "settings", frames = { "SettingsPanel", "AddonList" } },
    { key = "vault", frames = { "WeeklyRewardsFrame" }, addon = "Blizzard_WeeklyRewards", feature = "vault" },
    { key = "keystone", frames = { "ChallengesKeystoneFrame" }, addon = "Blizzard_ChallengesUI", feature = "mythicplus" },
    { key = "trade", frames = { "TradeFrame" } },
    { key = "bags", frames = { "ContainerFrameCombinedBags", "ContainerFrame1", "ContainerFrame2", "ContainerFrame3", "ContainerFrame4",
        "ContainerFrame5", "ContainerFrame6", "ContainerFrame7" }, still = true },
    { key = "bags", frames = { "BankFrame" } },
    { key = "bags", frames = { "BankCleanUpConfirmationPopup" }, dialog = true },
    { key = "housing", frames = { "HousingDashboardFrame" } },
    { key = "pvpMatch", frames = { "PVPMatchScoreboard", "PVPMatchResults" }, dialog = true },
    { key = "dressUp", frames = { "DressUpFrame" } },
    -- the small windows and dialogs that belong to the ones above
    { key = "spellbook", frames = { "HeroTalentsSelectionDialog" }, addon = "Blizzard_PlayerSpells" },
    { key = "spellbook", frames = { "ClassTalentLoadoutCreateDialog", "ClassTalentLoadoutEditDialog", "ClassTalentLoadoutImportDialog" },
        addon = "Blizzard_PlayerSpells", dialog = true },
    { key = "groupFinder", frames = { "LFGReadyCheckPopup", "PVPRoleCheckPopup", "PetBattleQueueReadyFrame",
        "QuickJoinRoleSelectionFrame" }, dialog = true },
    { key = "friends", frames = { "BattleNetInviteFrame", "FriendsFriendsFrame", "RecruitAFriendRecruitmentFrame" }, dialog = true },
    { key = "friends", frames = { "CreateChannelPopup" }, addon = "Blizzard_Channels", dialog = true },
    { key = "communities", frames = { "CommunitiesSettingsDialog" }, addon = "Blizzard_Communities", dialog = true },
    { key = "communities", frames = { "GuildRenameFrame" }, addon = "Blizzard_GuildRename" },
    { key = "collections", frames = { "WardrobeCustomSetEditFrame" }, dialog = true },
    -- (not Edit Mode's: what an addon does to its windows would follow the game into its action bars)
    { key = "settings", frames = { "ChatConfigFrame", "QuickKeybindFrame" }, dialog = true },
    { key = "housing", frames = { "HousingCornerstoneFrame" }, addon = "Blizzard_HousingCornerstone" },
    { key = "housing", frames = { "HouseFinderFrame" }, addon = "Blizzard_HousingHouseFinder" },
    { key = "housing", frames = { "HousingModelPreviewFrame" }, addon = "Blizzard_HousingModelPreview" },
    -- the rest of the game's windows, under one switch
    { key = "others", frames = { "TabardFrame", "PetitionFrame", "GuildRegistrarFrame", "TaxiFrame" } },
    { key = "others", frames = { "MacroFrame" }, addon = "Blizzard_MacroUI" },
    { key = "others", frames = { "ClassTrainerFrame" }, addon = "Blizzard_TrainerUI" },
    { key = "others", frames = { "GuildBankFrame" }, addon = "Blizzard_GuildBankUI" },
    { key = "others", frames = { "ItemSocketingFrame" }, addon = "Blizzard_ItemSocketingUI" },
    { key = "others", frames = { "ItemUpgradeFrame" }, addon = "Blizzard_ItemUpgradeUI" },
    { key = "others", frames = { "ItemInteractionFrame" }, addon = "Blizzard_ItemInteractionUI" },
    { key = "others", frames = { "TimeManagerFrame" }, addon = "Blizzard_TimeManager" },
    { key = "others", frames = { "ClickBindingFrame" }, addon = "Blizzard_ClickBindingUI" },
    { key = "others", frames = { "CooldownViewerSettings" }, addon = "Blizzard_CooldownViewer" },
    { key = "others", frames = { "CurrencyTransferMenu", "CurrencyTransferLog" }, addon = "Blizzard_TokenUI" },
    { key = "others", frames = { "LegacySystemFrame" }, addon = "Blizzard_LegacySystem" },
    { key = "others", frames = { "HelpFrame" }, addon = "Blizzard_HelpFrame" },
    { key = "others", frames = { "StableFrame", "PetStableFrame" }, addon = "Blizzard_StableUI" },
    { key = "others", frames = { "DelvesCompanionConfigurationFrame" }, addon = "Blizzard_DelvesCompanionConfiguration", dialog = true },
    { key = "others", frames = { "DelvesCompanionAbilityListFrame" }, addon = "Blizzard_DelvesCompanionConfiguration" },
    { key = "others", frames = { "DelvesDifficultyPickerFrame" }, addon = "Blizzard_DelvesDifficultyPicker", dialog = true },
    { key = "others", frames = { "GenericTraitFrame" }, addon = "Blizzard_GenericTraitUI" },
    { key = "others", frames = { "ArchaeologyFrame" }, addon = "Blizzard_ArchaeologyUI" },
    { key = "others", frames = { "ScrappingMachineFrame" }, addon = "Blizzard_ScrappingMachineUI" },
    { key = "others", frames = { "WowTokenRedemptionFrame" }, addon = "Blizzard_WowTokenUI" },
    { key = "others", frames = { "CooldownViewerLayoutDialog", "CooldownViewerImportLayoutDialog", "CooldownViewerSettingsEditAlert",
        "GroupBuffFilterEditVisualAlert" }, addon = "Blizzard_CooldownViewer", dialog = true },
    { key = "others", frames = { "ModelPreviewFrame" } },
    { key = "others", frames = { "ColorPickerFrame", "OpacityFrame", "ReportCheatingDialog", "ScriptErrorsFrame" }, dialog = true },
    -- other addons' windows (skinned only when that addon is loaded)
    { key = "pgf", frames = { "PremadeGroupsFilterDialog" }, addon = "PremadeGroupsFilter", dialog = true },
}

local ART = { "Border", "NineSlice", "BG", "Bg", "Background", "TopTileStreaks", "PortraitContainer" }
local HEADER_ART = { "LeftBG", "RightBG", "CenterBG" }
local INSET_ART = { "Bg", "NineSlice" }
local CLOSE_ART = { "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }
local TAB_ART = { "Left", "Middle", "Right", "LeftActive", "MiddleActive", "RightActive", "LeftHighlight", "MiddleHighlight",
    "RightHighlight", "SquareBackground", "SquareBackgroundActive", "SquareBackgroundActiveGlow" }

local winOn = setmetatable({}, { __mode = "k" }) -- [window] = it wears Phoenix's look
local extras = setmetatable({}, { __mode = "k" }) -- [blizzard frame] = { strip, glyph … } (our regions)
local skinnedTabs = setmetatable({}, { __mode = "k" })

-- A window's title. Macros, the clock and the socketing window leave theirs empty and write it on a nameless text at the top.
local ownTitle = setmetatable({}, { __mode = "k" }) -- [window] = that text, false where there is none
local function titleOf(frame)
    local tc = frame.TitleContainer
    if tc and ownTitle[frame] == nil then
        ownTitle[frame] = false
        for _, r in ipairs({ frame:GetRegions() }) do
            local point, to, _, _, y = r:GetPoint(1)
            if r:GetObjectType() == "FontString" and point == "TOP" and to == frame and y > -10 then ownTitle[frame] = r end
        end
    end
    return ownTitle[frame] or (tc and tc.TitleText) or frame.TitleText or (frame.Header and frame.Header.Text)
end

-- Phoenix close button: Blizzard's art faded out, our glyph on a child frame of ours.
local function closeButton(button, on)
    if not button then return end
    local e = extras[button]
    if not (on or e) then return end
    if not e then
        local holder = CreateFrame("Frame", nil, button)
        holder.isPhoenix = true
        holder:SetAllPoints()
        holder:SetFrameLevel(button:GetFrameLevel() + 1)
        local glyph = W.Icon(holder, "close", 12, "text.secondary")
        glyph:SetPoint("CENTER")
        e = { holder = holder, glyph = glyph }
        extras[button] = e
        button:HookScript("OnEnter", function() ns.Icons:Tint(glyph, "accent.primary") end)
        button:HookScript("OnLeave", function() ns.Icons:Tint(glyph, "text.secondary") end)
    end
    for _, getter in ipairs(CLOSE_ART) do
        local tex = button[getter] and button[getter](button)
        if tex then if on then Skin:HideRegion(tex) else Skin:Restore(tex) end end
    end
    e.holder:SetShown(on)
end
function M.CloseButton(button, on) if not on or M.db.closeStyle == "phoenix" then closeButton(button, on) end end

-- The window's own small x. (The Settings window's "CloseButton" is a button with the word Close: an x stood on it.)
local function closeOf(frame)
    local x = frame.ClosePanelButton or frame.CloseButton
    return x and not (type(x.Left) == "table" and x.Left.GetObjectType) and x or nil
end

local function tabsOf(frame)
    local out = {}
    if type(frame.Tabs) == "table" then for _, t in ipairs(frame.Tabs) do out[#out + 1] = t end end
    local name = frame:GetName()
    if name and #out == 0 then
        for i = 1, 12 do
            local t = _G[name .. "Tab" .. i]
            if not t then break end
            out[#out + 1] = t
        end
    end
    return out
end

-- The open tab: Blizzard shows its "active" art for it and for no other (a tab that is switched off is disabled as well).
local function isOpen(tab)
    if tab.isSelected ~= nil then return tab.isSelected end
    local art = tab.LeftActive
    if type(art) == "table" and art.IsShown then return art:IsShown() and true or false end
    return tab.IsEnabled ~= nil and not tab:IsEnabled()
end
M.TabIsOpen = isOpen

-- A tab is a rounded key that hangs out from behind its window, or stands on the page it opens (tabs on top): the open one is
-- lighter, a little longer and ends in a line of the accent. Its words keep one height, open or shut.
local keys = setmetatable({}, { __mode = "k" })
local LONGER = 3 -- how much longer the open one is
local function windowOf(tab)
    local up = tab:GetParent()
    for _ = 1, 12 do
        if not up or winOn[up] then return up end
        up = up:GetParent()
    end
end
-- how far a tab's words stand from its middle
local function wordsAt(tab)
    if tab.isTopTab then return -5 end
    return tab.isTabOnTop and -3 or 2
end
local function placeKey(tab, k, open, side)
    local at, longer = wordsAt(tab), open and LONGER or 0
    local high = 2 * ((tab:GetHeight() or 32) / 2 + at)
    k:ClearAllPoints(); k.line:ClearAllPoints()
    if tab.isTopTab or tab.isTabOnTop then
        k:SetPoint("BOTTOMLEFT", side, 0); k:SetPoint("BOTTOMRIGHT", -side, 0); k:SetHeight(high + longer)
        k.line:SetPoint("TOPLEFT", 8, -1); k.line:SetPoint("TOPRIGHT", -8, -1)
    else -- (its upper end is behind the window)
        k:SetPoint("TOPLEFT", side, 2); k:SetPoint("BOTTOMRIGHT", -side, 7 - longer)
        k.line:SetPoint("BOTTOMLEFT", 8, 1); k.line:SetPoint("BOTTOMRIGHT", -8, 1)
        local window = windowOf(tab)
        local low, edge = tab:GetBottom(), window and window:GetBottom()
        if window and not (low and edge and low >= edge) then k:SetFrameLevel(math.max(0, window:GetFrameLevel() - 1)) end
    end
    k.line:SetHeight(2)
    return at
end
-- (the game moves the words of its tabs with each click: its own height is kept for the way back)
local function placeWords(k, fs, at)
    local point, near, to, x, y = fs:GetPoint(1)
    if not point or point ~= "CENTER" then return end
    if y ~= at then k.home = y end
    fs:SetPoint(point, near, to, x, at)
end
local function tabKey(tab)
    local k = keys[tab]
    if k then return k end
    k = CreateFrame("Frame", nil, tab)
    k.isPhoenix = true
    k:SetFrameLevel(math.max(0, tab:GetFrameLevel() - 1))
    k.line = W.Texture(k, "ARTWORK", 2)
    tab:HookScript("OnEnter", function() k.over = true; M.PaintTab(tab) end)
    tab:HookScript("OnLeave", function() k.over = false; M.PaintTab(tab) end)
    keys[tab] = k
    return k
end
local TAB_INK = { open = { "text.primary", "text.primary", "text.primary" },
    closed = { "text.secondary", "text.primary", "text.disabled" } }
-- Windows space their tabs their own way (3 apart, 1 apart, or over each other): the keys are drawn in from the sides until 4 lie
-- between two of them.
local TAB_SPACE = 4
-- how far a tab stands from the one before it, by its anchors (the game puts "top left" over the XML's "left")
local function gapOf(tab)
    local gap
    for i = 1, tab:GetNumPoints() do
        local point, near, at, x = tab:GetPoint(i)
        local beside = type(near) == "table" and type(near.LeftActive) == "table" and point:find("LEFT") and at:find("RIGHT")
        if beside and (point == "TOPLEFT" or not gap) then gap = x end
    end
    return gap
end
local function spaceOf(tab)
    local row = tab:GetParent()
    local space
    for _, c in ipairs({ row:GetChildren() }) do
        space = space or type(c.LeftActive) == "table" and gapOf(c) or nil
    end
    space = space or type(row.spacing) == "number" and row.spacing or 1 -- (a TabSystem lays its tabs out itself)
    return math.max(-24, math.min(TAB_SPACE, space))
end
-- The game sized its tabs for its own words in 10. Ours are 12 where that leaves TAB_EDGE on either side of them, down to 10
-- where it does not, and one size for all tabs of a row.
local TAB_EDGE, TAB_SIZE, TAB_LEAST = 6, 12, 10
local rowSize = setmetatable({}, { __mode = "k" }) -- [the frame the tabs are in] = the size of their words
local function tabWords(tab, open, size)
    -- (the open tab is a disabled button, and so is one that is switched off)
    local fs = tab:GetFontString()
    if fs and Skin:ButtonFonts(tab, size, open and TAB_INK.open or TAB_INK.closed) then return fs end
    fs = fs or tab.Text
    if fs then Skin:Text(fs, "body", (open or keys[tab].over) and "text.primary" or "text.secondary", size) end
    return fs
end
-- the largest size at which the words of a tab fit into its key
local function fitWords(tab, open, room)
    local fs = tabWords(tab, open, TAB_SIZE)
    if not fs then return TAB_SIZE end
    fs:SetWidth(0) -- (as wide as its words are: the game left it the width they had in its own face)
    local words = fs:GetStringWidth()
    if not words or ns.Secret.IsSecret(words) or words <= 0 then return TAB_SIZE end
    return math.max(TAB_LEAST, math.min(TAB_SIZE, math.floor(TAB_SIZE * (room - 2 * TAB_EDGE) / words)))
end
local function settleRow(row)
    local least, was = TAB_SIZE, rowSize[row] or TAB_SIZE
    for tab, k in pairs(keys) do
        if skinnedTabs[tab] and k.fits and tab:GetParent() == row then least = math.min(least, k.fits) end
    end
    rowSize[row] = least
    return least ~= was
end
local function paintTab(tab, again)
    if not skinnedTabs[tab] then return end
    local open, k, row = isOpen(tab), tabKey(tab), tab:GetParent()
    k:Show()
    Skin:Panel(k, open and "raised" or "base", { border = open and "border.strong" or "border.subtle" })
    k.line:SetShown(open)
    W.Color(k.line, "accent.primary")
    local side = (TAB_SPACE - spaceOf(tab)) / 2
    k.fits = fitWords(tab, open, tab:GetWidth() - 2 * side)
    if settleRow(row) and again ~= row then
        for other in pairs(keys) do if other ~= tab and other:GetParent() == row then paintTab(other, row) end end
    end
    local fs = tabWords(tab, open, rowSize[row])
    local at = placeKey(tab, k, open, side)
    if fs then placeWords(k, fs, at) end
end
M.PaintTab = paintTab

local hookedTabs = setmetatable({}, { __mode = "k" })
local function skinTab(tab)
    if not skinnedTabs[tab] then
        skinnedTabs[tab] = true
        if tab.SetTabSelected and not hookedTabs[tab] then -- (tabs of a TabSystem: talents, professions)
            hookedTabs[tab] = true
            for _, fn in ipairs({ "SetTabSelected", "UpdateTabWidth" }) do
                if type(tab[fn]) == "function" then hooksecurefunc(tab, fn, paintTab) end
            end
        end
        for _, key in ipairs(TAB_ART) do Skin:HideRegion(tab[key]) end
        Skin:Register(tab, paintTab)
    else
        paintTab(tab)
    end
end

local function unskinTab(tab)
    if not skinnedTabs[tab] then return end
    skinnedTabs[tab] = nil
    for _, key in ipairs(TAB_ART) do Skin:Restore(tab[key]) end
    Skin:RestoreButtonFonts(tab)
    local fs, k = tab:GetFontString() or tab.Text, keys[tab]
    if fs then
        Skin:Restore(fs)
        if k and k.home then placeWords(k, fs, k.home) end
    end
    Skin:Restore(tab)
    if k then k:Hide() end
end

local function skinTabs(frame)
    for _, tab in ipairs(tabsOf(frame)) do skinTab(tab) end
end

-- Tab buttons a window keeps under other names (not frame.Tabs / <Name>TabN): the same Phoenix tabs, live both
-- ways, and only while Skins > Tabs is on.
function M.SkinTabList(tabs, on)
    for _, tab in ipairs(tabs) do
        if type(tab) == "table" and tab.GetObjectType then
            if on and M.db.tabs then skinTab(tab) else unskinTab(tab) end
        end
    end
end

-- One window or dialog. dialog: a centred panel without a title strip.
local winSeen = setmetatable({}, { __mode = "k" })
local winDialog = setmetatable({}, { __mode = "k" })

-- Window style "blizzard": the window keeps its own frame, metal border and portrait, tinted toward the theme; only the fill
-- behind is Phoenix's.
local NINE = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge", "BottomEdge",
    "LeftEdge", "RightEdge" }
local KEEP = { NineSlice = true, Border = true, PortraitContainer = true }
local function keepsFrame(dialog) return not dialog and M.db.titleStyle == "blizzard" end
local tinted = setmetatable({}, { __mode = "k" })
function M.FrameTinted(frame) return tinted[frame] and true or false end
-- keepCenter: the frame's centre stays as it is (the world map border sits over the map itself)
local function tintFrame(frame, on, keepCenter)
    local nine = frame and frame.NineSlice
    if not nine then return end
    tinted[frame] = on or nil
    local r, g, b = ns.Theme:Color("accent.primary")
    for _, key in ipairs(NINE) do
        local t = nine[key]
        if t then
            if on then Skin:TintRegion(t, 0.55 + r * 0.35, 0.55 + g * 0.35, 0.55 + b * 0.35) else Skin:Restore(t) end
        end
    end
    if nine.Center and not keepCenter then if on then Skin:HideRegion(nine.Center) else Skin:Restore(nine.Center) end end
end

M.TintFrame = function(frame, on) tintFrame(frame, on, true) end

-- the page behind these belongs to their writing (Gossip.lua)
M.PAGES = { GossipFrame = true }
-- windows that are one picture from edge to edge: they stay the game's, only their x is Phoenix's
M.SHOWPIECES = { WeeklyRewardsFrame = true, ChallengesKeystoneFrame = true }
-- windows whose controls are drawn by a file of their own (GameMenu.lua)
M.OWN = { GameMenuFrame = true }

local function hideFrameArt(frame, keep, portrait)
    for _, key in ipairs(ART) do
        local stays = (keep and KEEP[key]) or (portrait and key == "PortraitContainer")
            or (key == "Background" and M.PAGES[frame:GetName() or ""])
        if not stays then Skin:HideRegion(frame[key]) end
    end
    if frame.Header then for _, key in ipairs(HEADER_ART) do Skin:HideRegion(frame.Header[key]) end end
    if frame.Inset then for _, key in ipairs(INSET_ART) do Skin:HideRegion(frame.Inset[key]) end end
end

local function window(frame, dialog)
    if not frame or winOn[frame] then return end
    if Skin:IsSkinned(frame) and not winSeen[frame] then return end -- dressed by another Phoenix module
    winOn[frame], winSeen[frame] = true, true
    winDialog[frame] = dialog or false
    local db = M.db
    local name = frame:GetName() or ""
    if M.SHOWPIECES[name] and M.OwnLook() then
        M.CloseButton(closeOf(frame), true)
        return
    end
    if not dialog and winOn[frame:GetParent()] then return end -- a page of a window (PvP): it is dressed with it
    local keep = keepsFrame(dialog)
    local shell = not dialog and not keep -- Phoenix's own frame around the window (Dress.lua)
    local paper = M.IsPaper(frame.Bg) or (not M.PAGES[name] and M.IsPaper(frame.Background))
    hideFrameArt(frame, keep, shell and db.titleStyle == "phoenix")
    local inset = frame.Inset
    M.CloseButton(closeOf(frame), true)
    Skin:Register(frame, function(self)
        local now = M.db
        if shell then
            M.Shell(self, true, now.titleStyle == "phoenix" and self.TitleContainer ~= nil)
        else
            Skin:Backdrop(self, now.backdrop, "bg.base")
            if keep then tintFrame(self, true) else Skin:BorderSpec(self, now.border, "border.strong") end
            if inset then Skin:Panel(inset, "sunken", { border = "border.subtle", sub = M.D.SUB.card }) end
        end
        local title = titleOf(self)
        if title and not keep then Skin:Text(title, "heading", dialog and "accent.primary" or "text.primary", 14) end
    end)
    if db.tabs and not dialog then skinTabs(frame) end
    if shell or (dialog and M.OwnLook() and not M.OWN[name]) then M.Dress(frame, paper) end
end
M.SkinWindow = window

-- Live switch off: Blizzard's own art and title font back, our pieces hidden (window() redoes it when on).
local function unwindow(frame)
    if not frame or not winOn[frame] then return end
    winOn[frame] = nil
    M.Undress(frame) -- (first: what it keeps out of sight goes back out of sight while it does)
    for _, key in ipairs(ART) do Skin:Restore(frame[key]) end
    tintFrame(frame, false)
    local header = frame.Header
    if header then for _, key in ipairs(HEADER_ART) do Skin:Restore(header[key]) end end
    local inset = frame.Inset
    if inset then
        for _, key in ipairs(INSET_ART) do Skin:Restore(inset[key]) end
        Skin:Restore(inset)
    end
    M.Shell(frame, false)
    closeButton(closeOf(frame), false)
    local title = titleOf(frame)
    if title then Skin:Restore(title) end
    for _, tab in ipairs(tabsOf(frame)) do unskinTab(tab) end
    Skin:Restore(frame)
end
M.UnskinWindow = unwindow

-- Title style, close button style and tabs apply live: every dressed window is undressed and dressed again.
local tabHooked
local function hookTabs()
    if not M.db.tabs or tabHooked or not PanelTemplates_SelectTab then return end
    tabHooked = true
    -- each tab by itself, the ones the game closes too: it opens the new tab before it closes the old one, so painting them
    -- all at that moment left two lit (23 Dec report)
    for _, fn in ipairs({ "PanelTemplates_SelectTab", "PanelTemplates_DeselectTab", "PanelTemplates_SetDisabledTabState",
        "PanelTemplates_TabResize" }) do
        if _G[fn] then hooksecurefunc(fn, paintTab) end
    end
end
function M:Redress()
    hookTabs()
    local list = {}
    for frame in pairs(winOn) do list[#list + 1] = frame end
    for _, frame in ipairs(list) do
        local dialog = winDialog[frame]
        unwindow(frame)
        window(frame, dialog)
    end
    Skin:Reapply()
    return #list
end
function M:OnSettingChanged(path)
    if path == "titleStyle" or path == "closeStyle" or path == "tabs" then self:Redress() end
    self:Refresh()
end
function M.IsWindowOn(frame) return winOn[frame] and true or false end

-- Windows whose switch applies live both ways (the rest restore Blizzard's look after /reload).
M.LIVE = { gameMenu = true, character = true, popups = true, readyCheck = true, groupFinder = true, spellbook = true,
    loot = true, auction = true, professions = true, friends = true, communities = true, journal = true,
    achievements = true, collections = true, mail = true, merchant = true, vault = true, calendar = true, dressUp = true,
    settings = true, gossip = true, trade = true, bags = true, inspect = true, housing = true, pvpMatch = true,
    keystone = true, others = true }
function M:ApplyLive()
    for _, entry in ipairs(self.WINDOWS) do
        if self.LIVE[entry.key] then
            local on = self:IsEnabled() and self:Wanted(entry)
            for _, name in ipairs(entry.frames) do
                if on then window(_G[name], entry.dialog) else unwindow(_G[name]) end
            end
        end
    end
end

function M:Wanted(entry)
    if entry.feature and not ns:Supports(entry.feature) then return false end
    return self.db[entry.key] and true or false
end

local function apply(entry)
    if not M:Wanted(entry) then return end
    for _, name in ipairs(entry.frames) do window(_G[name], entry.dialog) end
end

---------------------------------------------------------------- alerts and toasts (S17)
--[[ Every toast the game shows (achievements, loot, money, garrison, new mounts …) goes through
    AlertFrame:AddAlertFrame(frame); a post-hook fades the frame's own background art and puts a Phoenix panel
    behind it on a child frame of ours. Icons, text and animations stay Blizzard's. ]]
M.ALERT_ART = { "Background", "BG", "Background2", "Background3", "Border", "BackgroundFrame", "ToastBackground" }
local alertPanels = setmetatable({}, { __mode = "k" })
function M.SkinAlert(frame)
    if not (frame and M:IsEnabled() and M.db.alerts) or alertPanels[frame] then return end
    for _, key in ipairs(M.ALERT_ART) do
        local r = frame[key]
        if type(r) == "table" and r.SetAlpha and r.GetObjectType and r:GetObjectType() == "Texture" then Skin:HideRegion(r) end
    end
    local panel = CreateFrame("Frame", nil, frame)
    panel:SetPoint("TOPLEFT", 6, -6)
    panel:SetPoint("BOTTOMRIGHT", -6, 6)
    panel:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))
    alertPanels[frame] = panel
    Skin:Register(panel, function(self)
        Skin:Backdrop(self, M.db.backdrop, "bg.base")
        Skin:BorderSpec(self, M.db.border, "border.strong")
    end)
end

local alertHooked
function M:OnEnable()
    if self.db.alerts and not alertHooked and AlertFrame and AlertFrame.AddAlertFrame then
        alertHooked = true
        hooksecurefunc(AlertFrame, "AddAlertFrame", function(_, frame) M.SkinAlert(frame) end)
    end
    local byAddon = {}
    for _, entry in ipairs(self.WINDOWS) do
        if entry.addon and not C_AddOns.IsAddOnLoaded(entry.addon) then
            byAddon[entry.addon] = entry
        else
            apply(entry)
        end
    end
    local moveByAddon = {}
    for _, entry in ipairs(self.WINDOWS) do if entry.addon and not entry.dialog then moveByAddon[entry.addon] = entry end end
    ns.Events:On("ADDON_LOADED", self, function(_, _, name)
        local entry = byAddon[name]
        if entry then byAddon[name] = nil; apply(entry) end
        if name:find("^Blizzard_") then M:RunSetups() end
        local mv = moveByAddon[name]
        if mv then for _, f in ipairs(mv.frames) do M:HookMovable(f) end end
        -- Layout's window list (Inspect, Guild bank …): hook any that just loaded; already-hooked ones are skipped
        if name:find("^Blizzard_") and M.SetupMoving then
            local movers = ns:GetModule("Movers")
            for _, f in ipairs(movers and movers.WINDOWS or {}) do M:HookMovable(f) end
        end
    end)
    if self.SetupGameMenu then self:SetupGameMenu() end -- GameMenu.lua
    if self.SkinMicroMenu then self:SkinMicroMenu() end -- MicroMenu.lua
    if self.SkinWorldMap then self:SkinWorldMap() end -- WorldMap.lua
    if self.SetupCharacter then self:SetupCharacter() end -- Character.lua
    if self.SetupCharacterLists then self:SetupCharacterLists() end -- CharacterLists.lua
    if self.SetupPopups then self:SetupPopups() end -- Popups.lua
    self:RunSetups()
    if self.SetupMoving then self:SetupMoving() end
    if self.RefreshMailAlts then self:RefreshMailAlts() end
    hookTabs()
    ns.Events:Listen("PUI_THEME_CHANGED", M.RESKINS, function() M:RunReskins() end)
end
