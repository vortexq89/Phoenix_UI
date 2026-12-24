local _, ns = ...
local Skin = ns.Skin
local M = ns:GetModule("Skins")

--[[ Gossip, quests and books, skins plan window 27 (the window itself: the shared skin): the talk options and the quest
    greeting list as plain rows that light up under the mouse, Accept / Complete / Continue as primary buttons and Decline /
    Goodbye as secondary. NPC portraits, icons and rewards are the game's own; choosing an option stays Blizzard's click.

    The page: Blizzard writes quests in dark ink on parchment, and has a setting of its own for light writing on a dark page
    (Accessibility > quest text contrast) that gossip, quests, the quest log and books all follow. With Skins > Dark quest pages
    that setting is held on "dark" and the dark page behind the words makes room for the window's own. A player who picks another
    page in Blizzard's settings turns the switch off with it. Live with Skins > Gossip. ]]
local CVAR, DARK = "questTextContrast", "4"

local function on() return M:IsEnabled() and M.db.gossip and true or false end
local function wantsDark() return on() and M.db.darkPages and M.OwnLook() end

-- true while the game itself writes its quests light on dark
function M.LightWriting() return C_CVar.GetCVar(CVAR) == DARK end

M.QUEST_BUTTONS = { QuestFrameAcceptButton = "primary", QuestFrameCompleteButton = "primary",
    QuestFrameCompleteQuestButton = "primary", QuestFrameDeclineButton = "secondary", QuestFrameGoodbyeButton = "secondary",
    QuestFrameGreetingGoodbyeButton = "secondary" }

M.BOOK_PAPER = { "ItemTextFramePageBg", "ItemTextMaterialTopLeft", "ItemTextMaterialTopRight", "ItemTextMaterialBotLeft",
    "ItemTextMaterialBotRight" }
local bared = false -- the books' paper is out of sight

local function option(row, isOn)
    if row.Icon and row:GetObjectType() == "Button" then M.KitRow(row, isOn, { alpha = 0, bare = true }) end
end

function M:SkinGossip()
    local isOn = on()
    if wantsDark() then
        ns.Combat.HoldCVar(CVAR, DARK)
    else
        ns.Combat.ReleaseCVar(CVAR)
    end
    local gf = _G.GossipFrame
    if gf then
        M.KitScrollBox(M.FramePath(gf, { "GreetingPanel", "ScrollBox" }), on, option)
        M.SkinPopupButton(M.FramePath(gf, { "GreetingPanel", "GoodbyeButton" }), "secondary", isOn)
    end
    for name, variant in pairs(self.QUEST_BUTTONS) do M.SkinPopupButton(_G[name], variant, isOn) end
    -- a book's paper (parchment, stone, marble …): the game writes on all of them in light ink then
    local bare = wantsDark() and M.LightWriting()
    for _, name in ipairs(self.BOOK_PAPER) do
        if _G[name] and (bare or bared) then M.KeepHidden(_G[name], bare) end
    end
    bared = bare
end

local gossipHooked
function M:SetupGossip()
    self:SkinGossip()
    local root = _G.GossipFrame
    if gossipHooked or not root then return end
    gossipHooked = true
    root:HookScript("OnShow", function() M:SkinGossip() end)
    ns.Events:On("CVAR_UPDATE", self, function(_, _, name, value)
        if type(name) ~= "string" or name:lower() ~= CVAR:lower() then return end
        if wantsDark() and tostring(value) ~= DARK then -- (the player's own choice, made in Blizzard's settings)
            M.db.darkPages = false
            ns.Combat.ForgetCVar(CVAR)
        end
        M:RedressPages()
    end)
end

-- The pages change their paper while the windows are dressed: once more from the start.
function M:RedressPages()
    for _, name in ipairs({ "GossipFrame", "QuestFrame", "ItemTextFrame", "WorldMapFrame" }) do
        local f = _G[name]
        if f and M.IsDressed(f) then M.Undress(f); M.Dress(f) end
    end
    Skin:Reapply()
end
M.SETUPS[#M.SETUPS + 1] = "SetupGossip"
M.RESKINS[#M.RESKINS + 1] = "SkinGossip"
