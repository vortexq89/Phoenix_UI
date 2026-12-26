local _, ns = ...
local M = ns:GetModule("Skins")

--[[ The game's own windows by the names of their art, for Dress.lua's walk: which pictures go, which change colour and which stay
    (M.ArtKind), and what kind of control a frame is (M.ControlOf; Controls.lua draws them). The words are parts of the names of
    the game's shared art (atlas or file, lower case; "$" at the end: the name ends there). A new window, or a page Blizzard
    adds, is dressed as soon as its art is in these lists; tools/windows.py --art prints what is still in sight on every page. ]]

-- small tools, shared with Dress.lua, Controls.lua and the window files
local D = {}
M.D = D
D.BUTTONS = { Button = true, CheckButton = true, DropdownButton = true, ItemButton = true }
D.ARROW = "common-dropdown-a-button" -- (the small arrow a list without words opens from)
-- Many parts of the game's windows share one frame level, and what we add stands on theirs. The sublevels of the background layer
-- keep the order there: the window's own page (-8), a card or an inset, a row, a control, the accent of a primary button.
D.SUB = { card = -6, row = -5, control = -4, primary = -3 }

-- The name of a picture, in lower case. A texture that was given a file tells no more than the file's ID: the files that a list
-- below knows are in ArtFiles.lua (M.ART_FILES), and the game turns their paths into IDs. nil: a plain colour.
local files -- [file ID] = path
local lost, all = 0, 0
local function readFiles()
    files, lost, all = {}, 0, 0
    for folder, names in pairs(M.ART_FILES) do
        for name in names:gmatch("[^|]+") do
            local path = ("interface\\%s\\%s"):format(folder, name)
            local id = GetFileIDFromPath(path) or 0
            if id > 0 then files[id] = path else lost = lost + 1 end
            all = all + 1
        end
    end
end
local function fileName(id)
    if not files then readFiles() end
    return files[id] or "file " .. id
end
-- For /vortex report full: how many of them have no ID in this game. (Retail lacks 9 that only WoW Forever has.)
function M.LostFiles() readFiles(); return lost, all end
local function plain(v) return not ns.Secret.IsSecret(v) and v or nil end
function D.artName(tex)
    local a = tex.GetAtlas and plain(tex:GetAtlas())
    if type(a) == "string" and a ~= "" then return a:lower() end
    local id = tex.GetTextureFileID and plain(tex:GetTextureFileID())
    if type(id) == "number" and id ~= 0 then return fileName(id) end
    local f = tex.GetTexture and plain(tex:GetTexture()) -- (a portrait has a name and no file)
    return type(f) == "string" and f:lower() or nil
end
function D.piece(t, k) local v = t[k]; return type(v) == "table" and v.GetObjectType ~= nil and v or nil end
function D.is(o, kind) return o ~= nil and o:GetObjectType() == kind end
local artName, piece, is = D.artName, D.piece, D.is

--[[ Where a frame of ours for `frame` lives: in the frame itself; but one that sizes itself to its children (ResizeLayoutFrame)
    must hold nothing of ours. It would measure ours too, and leaving ours out means a mark (ignoreInLayout) that the game's own
    code reads, which taints it. There ours lives in the next frame around it, in the same place, shown and hidden with it. ]]
local hosts = setmetatable({}, { __mode = "k" })
local function grows(f) return type(f.IgnoreLayoutIndex) == "function" and f:IgnoreLayoutIndex() and true or false end
function D.host(frame)
    if not grows(frame) then return frame end
    local g = hosts[frame]
    if g then return g end
    local up = frame:GetParent() or UIParent
    while grows(up) do up = up:GetParent() or UIParent end
    g = CreateFrame("Frame", nil, up)
    g.isVortex = true
    g:SetAllPoints(frame)
    local function show()
        g:SetFrameStrata(frame:GetFrameStrata()); g:SetFrameLevel(frame:GetFrameLevel())
        g:Show()
    end
    frame:HookScript("OnShow", show)
    frame:HookScript("OnHide", function() g:Hide() end)
    if frame:IsVisible() then show() else g:Hide() end
    hosts[frame] = g
    return g
end

---------------------------------------------------------------- pictures

-- ornate: metal, stone, parchment, filigree and the shadows that belong to them
local OLD = {
    -- windows and insets
    "ui-background-marble", "ui-background-rock", "bluemenu", "ui-frame-", "framegeneral\\ui-frame$",
    "framegeneral\\_ui-frame$", "uiframe-", "ui-dialogbox", "dialogframe\\dialogframe-", "-nineslice-", "toptilestreaks",
    "common\\moneyframe", "common-input-border", "common-search-border", "options_innerframe", "ui-emptyslot",
    "minimap-trackingborder", "whoframe-columntabs", "cs_helptextures", "shadowoverlay-", "insetshadow", "ui-scrollbar-",
    "ui-character-scrollbar", "talentframe\\talentframe-", "pettalent-shadowoverlay", "collapsibleheader",
    "ui-button-borders", "ui-silver-button", "ui-chatinputborder", "parchmentpopup-", "macropopup-",
    -- character, dungeons and raids, PvP
    "char-paperdoll", "char-stat", "ui-character-info", "ui-character-charactertab", "character-panel-background",
    "ui-character-reputationbar", "ui-character-reputation-detailbackground", "ui-character-skills-barborder",
    "ui-classtrainer-filterborder", "common-framedivider", "common-insideframe", "common-stat-bar-bg",
    "paperdollsidebartabs", "groupfinder-background", "groupfinder-scrollline", "groupfinder-roles-background",
    "roleicon-tank-background", "roleicon-healer-background", "roleicon-dps-background", "groupfinder-stat-stonebg",
    "ui-lfg-background-questpaper", "ui-lfg-background-dungeonwall", "ui-lfg-background-heroic", "ui-lfg-bluebg",
    "ui-lfg-scenario-random", "challengemode-runebg", "challengemode-runes-", "pvpqueue-sidebar-background",
    "pvpqueue-sidebar-honorbar-background", "pvpqueue-conquestbar-frame", "pvpqueue-conquestbar-background",
    "pvpqueue-background", "pvpqueue-button",
    -- spells, professions
    "spellbook-background", "spellbook-corner-flipbook", "spellbook-item-backplate", "spellbook-item-iconframe",
    "spellbook-divider", "spellbook-list-backplate", "spellbookdivider", "spellbook-page-", "spec-background",
    "talents-background-bottombar", "talents-background-c60", "talents-inner-frame", "talents-divider-",
    "talents-square-box", "profession-background-template", "professions-background-summarylist", "professions-book-",
    "professions-qualitypane-bg", "professions-minimizedview-qualitypane", "common-button-list-large",
    "professions-qualitywindow-background", "professions-recrafting-panel", "professions-specializations-background-dial",
    "professions-specializations-background-footer", "professions-specializations-divider", "profession-overview-card",
    "professions-currency-shadow", "professions-equipment-divider", "professions-skillbar-bg",
    "professions-skillbar-frame", "craftingorder-divider", "craftingorder-remainingorders-frame",
    "craftingorders-noteframenarrow", "craftingorders-categories-background", "craftingorders-header-frame",
    "tab-divider-top", "ui_bg_npcreward", "common-button-list-collapseexpand", "options_listexpand",
    -- trade, mail, merchant, auction house, trainer
    "ui-tradeframe$", "ui-merchant-", "ui-questitemnameframe", "ui-pagebutton-background", "mailitemborder",
    "ui-mailframebg", "ui-mailframe-invoiceline", "auctionhouse-background", "auctionhouse-itemheaderframe",
    "auctionhouse-selltab", "auctionhouse-nav-button", "auctionhouse-rowstripe", "ui-auctionpost-", "trainertextures",
    "ui-classtrainer-horizontalbar", "questitemborder", "transfer-panel-background", "transfer-log-background",
    -- friends, communities
    "friends-frame-infobg", "friends-frame-toptexbg", "friends-frame-bottomtexbg", "battlenet-friends-main",
    "glues-characterselect-searchbar", "recruitafriend_frame_stonedivider", "recruitafriend_splash_parchment",
    "recruitafriend_splash_pictureframe", "recruitafriend_splash_cornerbracket", "recruitafriend_claimpane_parchment",
    "recruitafriend_claimpane_cornerbracket", "friends-raf-headerbg", "voicechat-channellist-category-background",
    "communities-widebackground", "communities-ring-gold", "guildfinder-card$", "questframe\\questportrait",
    -- collections, the adventure guide, calendar, achievements
    "collections-background-", "collections-itemborder-", "collections-slotheader", "mountjournal-bg",
    "mountjournal-nomounts", "mountequipment-background", "mountequipment-insetshadow", "mountequipment-slot-background",
    "mountequipment-slot-corners", "petlist-button", "petjournal-battleslot-iconborder", "petjournal-battleslot-",
    "petjournal-battleslotframe", "petjournal-battleslottitle", "battleslotframe-", "battleslottitle-",
    "petjournal-petcard-", "petjournal-expbar-", "spellbook-parts", "petjournal-healthbar-",
    "petjournal-petbattleachievementbg", "transmog-set-iconrow-background", "transmog-set-model-cutoff-fade",
    "activities-background", "activities-bar-background", "activities-bar-border", "activities-coindecal",
    "activities-container", "activities-divider", "adventureguide-pane-", "adventureguide-tutorial-",
    "loottab-background", "loottab-set-background", "ui-ej-bossmodelpaperframe", "ui-journeys-bg",
    "ui-journeys-progressbar-bg", "ui-journeys-progressbar-frame", "ui-journeys-renown-progressbar-bg",
    "ui-journeys-renown-progressbar-frame", "ui-journeys-renown-button", "ui-journeys-renown-highlight-bar",
    "ui-journeys-delve-level-bar", "ui-journeys-delve-card", "ui-journeys-delve-companion-button", "calendarframe_",
    "calendar\\calendarbackground", "calendar\\calendarshadows", "ui-achievement-header", "ui-achievement-metalborder",
    "ui-achievement-woodborder", "ui-achievement-achievementbackground", "ui-achievement-achievementwatermark",
    "ui-achievement-parchment", "ui-achievement-comparisonheader", "ui-achievement-progressbar-border",
    "ui-achievement-recentheader", "ui-achievement-rightddlinset", "ui-achievement-statsbackground",
    "ui-achievement-statscomparisonbackground", "ui-achievement-stat-buttons", "ui-achievement-statwatermark",
    "ui-achievement-borders", "ui-achievement-category-", "ui-achievement-iconframe", "ui-achievement-reward-background",
    "ui-achievement-tsunami", "ui-guildachievement-parchment", "accountlevel-achievementheader",
    -- bank, guild bank, sockets, item upgrades, tabards, trainers
    "bank-frame-background", "bank-frame-shadow-", "bank-frame-vert-shadow", "bank-frame-horiz-shadow", "bank-divider",
    "bank-frame-bag-slot-bg", "guildvaultbg", "ui-guildbankframe-", "guildbankframe\\corners", "guildbankframe\\horiztile",
    "guildbankframe\\verttile", "ui-tabnameborder", "ui-itemsocketingframe", "ui-itemsockets",
    "ui-itemsocketparchementframe", "ui-goldborder", "itemupgrade_toppanel", "itemupgrade_bottompanel",
    "itemupgrade_totalcostbar", "itemupgrade_fx_framedecor", "tabardframecustomizationframe", "tabardframeouterframe",
    "charactercreate-labelframe", "ui-moneyframe-border", "guildframe\\guildframe$",
    -- the map and the quest log
    "questbg-parchment-accessibility4", "questlog-main-background", "questlog-frame", "questlog_line_scrollbar",
    "questlog-reward-", "questsharing-questlog-background", "questdetailsbackgrounds-accessibility_dark",
    "campaign-questlog-lorebackground-accessibility4", "campaign-questlog-lorebottomshadow", "storyheader-bg",
    "questlog-empty-quest-background", "questlog-tab$", "map-filter-banner", "mapcornershadow",
    -- dressing room, housing
    "dressingroom-sideframe", "housing-basic-panel-background", "housing-dashboard-divider", "housing-dashboard-filigree",
    "housing-dashboard-foliage", "housing-dashboard-woodsign", "housing-dashboard-fillbar-bar-bg",
    "house-upgrade-shadow-corbel", "house-upgrade-reward-track-bg", "house-upgrade-header-divider",
    "catalog-main-divider", "catalog-corbel", "catalog-list-preview-bg", "blueprints-list-preview-bg",
    "house-upgrade-reward-largetile-bg", "housing-dashboard-initiatives-tasks-listitem-bg",
    "housefinder_neighborhood-list-bg", "housefinder_header-bg-gradient", "housing-simple-wood-frame",
    "housing-dashboard-bg-activity", "housing-dashboard-timertag-bg", "housingdashboardinitiativesdividervert",
    "housing-foliage-", "housing-basic-panel-innerblackbox", "house-chest-nav-", "house-chest-parent-category-bg",
    "house-upgrade-radial-leaf",
    -- transmogrification, the stable, delves, archaeology, friends you recruit, script errors
    "common-currencybox-a", "common-searchbar-a$", "transmog-outfit-darkbg", "transmog-outfit-bottomtexture",
    "transmog-outfit-toptexture", "transmog-tabs-frame", "transmog-situations-containerbg", "wood-topper", "pet-list-bg",
    "footer-bg", "delves-companion-shadow", "archeology\\arch-book", "archeology\\arch-progress-bg",
    "recruitafriend_rewardpane_cornerbracket", "recruitafriend_v3_watermark", "ui-gearmanager-border",
    "ui-gearmanager-title-background",
    -- WoW Forever's legacy window
    "legacy-challenge-bg", "legacy-tree-frame-background", "legacy-tree-frame-divider", "legacy-tree-frame-points-bar",
    "legacy-rewards-tracker-background", "legacy-rewards-tracker-cards", "legacy-progressbar-bg",
    "legacy-progressbar-frame", "legacy-challenge-cards", "legacy-tree-frame-card$" }
-- the same words in art that means something: it stays
local KEEP = { "icon", "checkmark", "star", "arrow", "role", "highlight", "honor", "pullside", "racebg" }
-- of the list above, what dark writing stood on: the writing turns light with it
local PAPER = {
    "ui-achievement-parchment", "ui-achievement-achievementbackground", "ui-achievement-statsbackground",
    "questbg-parchment-accessibility4", "professions-book-", "ui-guildachievement-parchment", "parchmentpopup-",
    "ui-lfg-background-questpaper", "adventureguide-pane-", "collections-background-tile", "loottab-background",
    "recruitafriend_splash_parchment", "recruitafriend_claimpane_parchment", "archeology\\arch-book" }
-- gold and brass around something (rings, icon frames) and gold pictures on buttons: they keep their place and turn grey
local GILT = {
    "honorsystem-bar-rewardborder", "pvpqueue-rewardring", "pvptalents-talentborder", "pvptalents-selectedarrow",
    "talents-warmode-ring", "challengemode-affixring", "challengemode-dungeoniconframe", "mythicplus-popup-ring",
    "adventureguide-ring", "adventureguide-rewardring", "ui-journeys-delve-companion-ring",
    "ui-journeys-delve-level-ring", "ui-journeys-paragon-level-frame", "ui-journeys-delve-arrow-",
    "ui-journeys-renown-radial-bar", "activities-reward-border", "petjournal-levelbubble",
    "mountequipment-slot-iconborder", "recruitafriend_claimpane_sepiaring", "recruitafriend_claimpane_goldring",
    "friends-raf-circframe", "voicechat-portrait-ring", "event-scheduler-title-tab",
    "event-scheduler-ongoing-events-card-", "equipmentmanager-spec-border", "house-upgrade-reward-icon-frame",
    "house-upgrade-reward-level-plaque", "house-upgrade-radial-windowframe", "housing-dashboard-fillbar-icon-frame",
    "legacy-tree-frame-card-ring", "legacy-tree-frame-icon-frame$", "legacy-tree-frame-ring-big",
    "legacy-rewards-tracker-icons-frame", "talents-main-ring", "spellbook-tab-frame-c60",
    "ui-character-info-outfiticon-frame", "common-icon-backarrow", "common-icon-forwardarrow", "friendship-parts-",
    "professions-recrafting-frame-item", "itemupgrade_slotborder", "specdial_center_innerring",
    "specdial_center_outerring", "specdial_divider$", "specdial_outer_", "legacy-tree-frame-level-circle",
    "ui-horizontalbreak", "common\\help-i", "common-icon-undo", "ui-rotationleft-button", "ui-rotationright-button",
    "transmog-wardrobe-border-collected", "auctionhouse-ui-filter-redx", "optionsicon-brown", "minimal_sliderbar_button_",
    "delves-companion-portrait-frame", "gold-divide", "housing-dashboard-activity-listitem-",
    "housing-dashboard-tasks-listitem-flag", "housing-dashboard-timertag-clock-icon", "housing-dashboard-icon-xp",
    "ui-journeys-delve-rewardicon-square-frame", "garr_building-addfollowerplus",
    "bankslot-icon-lock" }

-- the light on a row, under the pointer or on the chosen one: it takes the accent
local LIGHT = { "ui-listbox-highlight", "ui-questtitlehighlight", "ui-questlogtitlehighlight", "calendar\\highlights",
    "calendar\\eventhighlight", "talents-heroclass-ring-selectionpane-yellow", "house-upgrade-bg-radial-glow-center" }

-- the word of a list that is part of the name
local function wordIn(name, list)
    for _, w in ipairs(list) do
        if w:sub(-1) == "$" then
            if name:sub(1 - #w) == w:sub(1, -2) then return w end
        elseif name:find(w, 1, true) then
            return w
        end
    end
end
M.WordIn = wordIn

-- a role in its gold rim: tank, healer, damage, leader (on, or switched off)
local function isMedal(name)
    local role = name:gsub("%-disabled$", ""):match("^ui%-lfg%-roleicon%-(%a+)$")
    return role ~= nil and role ~= "incentive"
end
local judged = {} -- [art name] = "old" | "gilt" | "light" | "medal" | false: a window has thousands of pictures and few names
function M.ArtKind(name)
    if name == nil then return nil end
    local kind = judged[name]
    if kind == nil then
        local word = wordIn(name, OLD)
        -- ("spellbook-item-iconframe" is old art although it says icon)
        local stays = word and wordIn((name:match("([^\\/]+)$") or name):gsub(word:gsub("%p", "%%%0"), ""), KEEP)
        kind = word and not stays and "old" or wordIn(name, GILT) and "gilt" or wordIn(name, LIGHT) and "light"
            or isMedal(name) and "medal" or false
        judged[name] = kind
    end
    return kind or nil
end
function M.IsOldArt(name) return M.ArtKind(name) == "old" end
-- true for the art that dark words were written on
function M.IsPageArt(name) return wordIn(name, PAPER) ~= nil end

---------------------------------------------------------------- controls
-- a control by the picture of its resting state
local BY_ART = { { "bags-button-autosort", "sort" }, { "ui-checkbox", "check" }, { "checkbox-minimal", "check" },
    { "radiobutton", "radio" }, { "bank-frame-bag-slotframe", "item" },
    { "squarebutton", "square" }, { "common-button-tertiary-square", "square" }, { "redbutton-exit", "close" },
    { "redbutton-expand", "grow" }, { "redbutton-condense", "shrink" }, { "redbutton-minicondense", "tuck" }, { "ui-quickslot2", "item" },
    { "nextpage", "nextpage" }, { "prevpage", "prevpage" }, { "ui-dialogbox-button", "button" },
    { "questcollapse-show", "nextpage" }, { "questcollapse-hide", "prevpage" }, { "common-button-list-collapse", "plate" },
    { "ui-plusbutton", "expand" }, { "ui-minusbutton", "expand" }, { "ui-mainmenu-scrollup", "up" },
    { "ui-mainmenu-scrolldown", "down" }, { "common-button-square-gray", "square" }, { "common-button-tertiary-normal", "button" } }
-- a control by its picture, for those that are one
local BY_ICON = { { "questlog-icon-shrink", "collapse" }, { "questlog-icon-expand", "collapse" }, { "questlog-icon-setting", "cog" } }
-- a control by one of its pictures: its key in the frame, and a word of its art
local BY_PART = { { "Background", "common-dropdown", "dropdown" }, { "Background", "legacy-tree-frame-card", "treecard" },
    { "Cover", "groupfinder-button-cover", "banner" }, { "CollapseIcon", "common-button-list", "fold" },
    { "StateIcon", "common-button-list", "fold" }, { "Arrow", D.ARROW, "arrow" }, { "Icon", D.ARROW, "arrow" },
    { "Border", "spellbook-item-iconframe", "spell" }, { "Border", "actionbarflyoutbutton", "spell" } }
-- a control by its left end, for those drawn in three parts
local BY_LEFT = { { "ui-panel-button", "button" }, { "redbutton", "button" }, { "ui-silver-button", "button" },
    { "whoframe-columntabs", "head" }, { "options_tab", "minitab" }, { "options_listexpand", "fold" } }
local function byName(name, list)
    if name then for _, a in ipairs(list) do if name:find(a[1], 1, true) then return a[2] end end end
end
local function wears(f, word) -- (no word: any of the old art)
    for _, r in ipairs({ f:GetRegions() }) do
        local name = is(r, "Texture") and artName(r)
        if name and (word and name:find(word, 1, true) or not word and M.IsOldArt(name)) then return true end
    end
    return false
end
local function nameOf(f, k)
    local t = piece(f, k)
    return is(t, "Texture") and artName(t) or nil
end

-- a box, by the frame around it: a dialog, the one an icon is picked from, a question on a black floor, a window in another
-- window, an inset (with a floor of its own, or for text), or the frame around the quest log's lists
local function boxOf(f)
    if piece(f, "BorderBox") and piece(f, "IconSelector") then return "chooser" end
    if piece(f, "TopLeftInner") and piece(f, "Background") then return "prompt" end
    if (nameOf(f, "TopLeftCorner") or ""):find("diamondmetal", 1, true) then
        return f:GetAlpha() > 0 and "dialog" or nil -- (a window's own frame is out of sight already)
    end
    local nine = piece(f, "NineSlice") or piece(f, "BackgroundNineSlice")
    if nine and piece(f, "TitleContainer") then return "window" end
    if nine then
        if is(piece(f, "Bg"), "Texture") or M.IsOldArt(nameOf(f, "Background")) then return "inset" end
        if (nameOf(nine, "TopLeftCorner") or ""):find("tooltip-nineslice", 1, true) then return "inset" end
    end
    return wordIn(nameOf(f, "Border") or "", { "questlog-frame", "common-insideframe" }) and "inset" or nil
end

local SIZERS = { grow = true, shrink = true, tuck = true } -- (they follow the style of the x beside them)
local function buttonKind(f)
    if piece(f, "LeftActive") then return M.db.tabs and "tab" or "keep" end
    local kind = byName(nameOf(f, "Left") or nameOf(f, "TopLeft"), BY_LEFT)
    if kind then return kind end
    for _, a in ipairs(BY_PART) do
        if (nameOf(f, a[1]) or ""):find(a[2], 1, true) then return a[3] end
    end
    if (nameOf(f, "Border") or ""):find("minimap-trackingborder", 1, true) and piece(f, "Icon") then return "round" end
    kind = byName(nameOf(f, "Icon"), BY_ICON)
    if kind then return kind end
    local rest = f.GetNormalTexture and f:GetNormalTexture()
    kind = byName(rest and artName(rest), BY_ART)
        or ((is(f, "CheckButton") or piece(f, "SelectedTexture")) and wears(f, "skilllinetab") and "side") or nil
    return SIZERS[kind] and M.db.closeStyle ~= "vortex" and "keep" or kind
end

-- What kind of control a frame is, by its parts ("keep": a part of the game that stays as it is).
function M.ControlOf(f)
    if M.IsSlot(f) then return nil end -- (it wears our look already: only what is left of the old art goes)
    local kind = f:GetObjectType()
    if (nameOf(f, "Background") or ""):find("common-sidetab", 1, true) and piece(f, "SelectedTexture") then return "sidetab" end
    if D.BUTTONS[kind] then return buttonKind(f) end
    if kind == "EditBox" then return ((piece(f, "Left") and piece(f, "Right")) or wears(f)) and "field" or nil end
    if piece(f, "BGMiddle") and piece(f, "capLeft") then return "rankbar" end
    if piece(f, "RewardCardBG") then return "reward" end
    if piece(f, "TopLeftTex") and piece(f, "MiddleTex") then return "textbox" end
    if piece(f, "FillArea") and (nameOf(f, "Fill") or ""):find("common-stat-bar", 1, true) then return "progress" end
    local track = piece(f, "Track")
    if track and piece(track, "Thumb") and piece(f, "Back") then return "scroll" end
    if piece(f, "home") and piece(f, "overflow") then return "navbar" end
    if kind == "StatusBar" then return wears(f) and "meter" or nil end
    if kind == "Slider" then return f:GetOrientation() == "HORIZONTAL" and "slider" or nil end
    return boxOf(f)
end
