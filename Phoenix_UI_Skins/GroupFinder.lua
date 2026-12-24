local _, ns = ...
local Skin, W = ns.Skin, ns.Widgets
local M = ns:GetModule("Skins")

--[[ Group Finder / PvE / PvP, skins plan window 7 (window chrome and tabs: the shared window skin): premade
    search results and applicants as Phoenix rows (selected outlined in the accent), the dungeon and raid
    lists as rows, PvP's queue buttons and the dungeon-ready dialog as Phoenix buttons (Enter primary, Leave
    secondary) on a Phoenix dialog card. Queue / sign-up / enter clicks stay Blizzard's own. Live both ways
    with Skins > Group Finder. ]]

local function on() return M:IsEnabled() and M.db.groupFinder and true or false end

-- A group in the search list: the picked one in the accent instead of the game's yellow bar. Its green and red bars (applied,
-- no longer fitting the filter) mean something and stay.
local function group(row, isOn)
    local bar, over = row.BackgroundTexture, row.Highlight
    local picked = isOn and row.isSelected == true
    if bar then if picked then Skin:HideRegion(bar) else Skin:Restore(bar) end end
    if over then if isOn then Skin:HideRegion(over) else Skin:Restore(over) end end
    M.KitRow(row, isOn, { selected = picked })
end

local function lists()
    local out = {}
    local lfg = _G.LFGListFrame
    if lfg then out[#out + 1] = M.FramePath(lfg, { "ApplicationViewer", "ScrollBox" }) end
    local lfd = _G.LFDQueueFrame
    if lfd then out[#out + 1] = M.FramePath(lfd, { "Specific", "ScrollBox" }) end
    return out
end

M.LFG_BUTTONS = {
    { { "SearchPanel", "SignUpButton" }, "primary" }, { { "SearchPanel", "BackButton" }, "secondary" },
    { { "SearchPanel", "BackToGroupButton" }, "secondary" },
    { { "CategorySelection", "FindGroupButton" }, "primary" }, { { "CategorySelection", "StartGroupButton" }, "secondary" },
    { { "EntryCreation", "ListGroupButton" }, "primary" }, { { "EntryCreation", "CancelButton" }, "secondary" },
    { { "ApplicationViewer", "BrowseGroupsButton" }, "secondary" }, { { "ApplicationViewer", "EditButton" }, "secondary" },
    { { "ApplicationViewer", "RemoveEntryButton" }, "secondary" },
}
function M:SkinGroupFinder()
    local isOn = on()
    for _, box in pairs(lists()) do M.KitScrollBox(box, on, function(row, o) M.KitRow(row, o) end) end
    if _G.LFGListFrame then M.KitScrollBox(M.FramePath(_G.LFGListFrame, { "SearchPanel", "ScrollBox" }), on, group) end
    local ready = _G.LFGDungeonReadyDialog
    if ready then
        if isOn then M.SkinWindow(ready, true) else M.UnskinWindow(ready) end
        M.SkinPopupButton(ready.enterButton or _G.LFGDungeonReadyDialogEnterDungeonButton, "primary", isOn)
        M.SkinPopupButton(ready.leaveButton or _G.LFGDungeonReadyDialogLeaveQueueButton, "secondary", isOn)
    end
    M.SkinPopupButton(_G.LFDQueueFrameFindGroupButton, "primary", isOn)
    M.SkinPopupButton(_G.RaidFinderFrameFindRaidButton, "primary", isOn)
    -- t146: the premade group pages kept Blizzard's red / grey buttons (Back, Sign Up, ...)
    local lfg = _G.LFGListFrame
    for _, spec in ipairs(M.LFG_BUTTONS) do
        local b = lfg and M.FramePath(lfg, spec[1])
        if b then M.SkinPopupButton(b, spec[2], isOn) end
    end
    for _, pvp in ipairs({ _G.HonorFrame or false, _G.TrainingGroundsFrame or false }) do
        if pvp then M.SkinPopupButton(pvp.QueueButton, "primary", isOn) end
    end
    local conq = _G.ConquestFrame
    if conq then M.SkinPopupButton(conq.JoinButton, "primary", isOn) end
    self:GroupMenu()
    self:VanillaFinder(isOn)
    self:ReadyRing(isOn, false)
    self:RatingCards(isOn)
end

-- The menus at the left (dungeons and raids, player against player): cards, the open page's one lit and on the accent, its
-- picture in a thin ring. The game tells them apart by the piece of its blue bar it shows behind them.
local OPEN_ART = 0.7 -- (the lit bar is cut from above this, the resting one from below)
local cards = setmetatable({}, { __mode = "k" })
local paintCard
local function card(b)
    local c = CreateFrame("Frame", nil, b)
    c.isPhoenix = true
    c:SetPoint("TOPLEFT", 0, -1); c:SetPoint("BOTTOMRIGHT", 0, 1)
    c:SetFrameLevel(b:GetFrameLevel())
    c.line = W.Texture(c, "ARTWORK", 2)
    c.line:SetPoint("TOPRIGHT", -1, -10); c.line:SetPoint("BOTTOMRIGHT", -1, 10); c.line:SetWidth(2)
    c.ring = W.Texture(b, "ARTWORK", 3, ns.Media.textures.RING_CIRCLE)
    c.ring:SetAllPoints(b.icon or b.Icon)
    b:HookScript("OnEnter", function() c.over = true; paintCard(b) end)
    b:HookScript("OnLeave", function() c.over = false; paintCard(b) end)
    cards[b] = c
    return c
end
function paintCard(b)
    local isOn = M.IsDressed(_G.PVEFrame)
    local c = cards[b] or (isOn and card(b))
    if not c then return end
    c:SetShown(isOn); c.ring:SetShown(isOn)
    if not isOn then return end
    local _, top = (b.bg or b.Background):GetTexCoord()
    local open = top < OPEN_ART
    Skin:Panel(c, open and "hover" or "raised", { border = (open or c.over) and "border.strong" or "border.subtle", sub = M.D.SUB.control })
    c.line:SetShown(open)
    W.Color(c.line, "accent.primary")
    W.Color(c.ring, open and "accent.primary" or "border.strong")
    Skin:Text(b.name or b.Name, "heading", nil, 15)
end
function M:GroupMenu()
    local pve, pvp = _G.GroupFinderFrame, _G.PVPQueueFrame
    for i = 1, 5 do
        local b, q = pve and pve["groupButton" .. i], pvp and pvp["CategoryButton" .. i]
        if b then paintCard(b) end
        if q then paintCard(q) end
    end
end

-- WoW Forever's group finder: its three pages (list yourself, groups, who) are windows of their own (M.WINDOWS); the tabs at the
-- side and the x are the frame's around them.
local function entry(row, isOn) -- (the headings among the groups are plates: Controls.lua)
    if row.CategoryLabel then return end
    M.KeepHidden(row.ResultBG, isOn and M.OwnLook())
    M.KitRow(row, isOn, { alpha = 0.6 })
end
function M:VanillaFinder(isOn)
    local parent, art = _G.LFGParentFrame, isOn and M.OwnLook()
    if not parent then return end
    if art then M.Dress(parent) else M.Undress(parent) end
    for _, page in ipairs({ _G.LFGBrowseFrame, _G.LFGWhoListFrame }) do M.KitScrollBox(page.ScrollBox, on, entry) end
    M.KitCard(_G.LFGWhoListFrame.ScrollBox, art, "sunken") -- (the other two pages have an inset)
    M.SkinPopupButton(M.FramePath(_G.LFGBrowseFrame, { "GroupInviteButton" }), "primary", isOn)
    M.SkinPopupButton(M.FramePath(_G.LFGListingFrame, { "PostButton" }), "primary", isOn)
end

---------------------------------------------------------------- details
-- Role ring timer: a Cooldown (native swipe animation, no OnUpdate) around the role icon of the ready
-- dialog, in the accent, counting the proposal's 40 seconds.
M.PROPOSAL_SECONDS = 40
local ringTimer
function M:ReadyRing(isOn, start)
    local ready = _G.LFGDungeonReadyDialog
    local icon = ready and (ready.roleIcon or _G.LFGDungeonReadyDialogRoleIcon)
    if type(icon) ~= "table" or not icon.GetObjectType then return end
    if not isOn then if ringTimer then ringTimer:Hide() end; return end
    if not ringTimer then
        ringTimer = CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")
        ringTimer:SetPoint("TOPLEFT", -4, 4); ringTimer:SetPoint("BOTTOMRIGHT", 4, -4)
        ringTimer:SetSwipeTexture(ns.Media.textures.RING_CIRCLE)
        ringTimer:SetDrawEdge(false)
        ringTimer:SetHideCountdownNumbers(false)
    end
    local r, g, b = ns.Theme:Color("accent.primary")
    ringTimer:SetSwipeColor(r, g, b, 0.9)
    if start then ringTimer:SetCooldown(GetTime(), M.PROPOSAL_SECONDS) end
    ringTimer:Show()
end

-- PvP: every activity of the quick and the rated page as a row of its own, the picked one in the accent.
M.RATED_BUTTONS = { "Arena2v2", "Arena3v3", "RatedBG", "RatedSoloShuffle", "RatedBGBlitz" }
M.QUICK_BUTTONS = { "RandomBGButton", "RandomEpicBGButton", "Arena1Button", "BrawlButton", "BrawlButton2" }
function M:RatingCards(isOn)
    local conq = _G.ConquestFrame
    if conq then for _, key in ipairs(self.RATED_BUTTONS) do M.KitRow(conq[key], isOn, { alpha = 0.6 }) end end
    local quick = _G.HonorFrame and _G.HonorFrame.BonusFrame
    if quick then for _, key in ipairs(self.QUICK_BUTTONS) do M.KitRow(quick[key], isOn, { alpha = 0.6 }) end end
end

local gfHooked, readyHooked, menuHooks = nil, nil, {}
function M:SetupGroupFinder()
    self:SkinGroupFinder()
    if not readyHooked then
        readyHooked = true
        ns.Events:On("LFG_PROPOSAL_SHOW", self, function() M:SkinGroupFinder(); M:ReadyRing(on(), true) end)
    end
    for _, fn in ipairs({ "GroupFinderFrame_SelectGroupButton", "PVPQueueFrame_SelectButton" }) do -- (the second loads later)
        if _G[fn] and not menuHooks[fn] then menuHooks[fn] = true; hooksecurefunc(fn, function() M:GroupMenu() end) end
    end
    if gfHooked or not _G.PVEFrame then return end
    gfHooked = true
    _G.PVEFrame:HookScript("OnShow", function() M:SkinGroupFinder() end)
    if _G.LFGListSearchEntry_Update then
        hooksecurefunc("LFGListSearchEntry_Update", function(row) if on() then group(row, true) end end)
    end
end
M.SETUPS[#M.SETUPS + 1] = "SetupGroupFinder"
M.RESKINS[#M.RESKINS + 1] = "SkinGroupFinder"
