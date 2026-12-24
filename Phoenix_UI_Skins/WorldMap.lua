local _, ns = ...
local M = ns:GetModule("Skins")

--[[ The world map with the quest log beside it, live both ways through the Skins > World map switch.
    The map's frame (BorderFrame) lies over the whole window, map and log included, so its page goes on the map's own frame
    (M.UNDER) and only the outline, the title band and the ring lie on top. The map itself with its pins is left alone; the
    quest log beside it is dressed like any window, and its rows keep the game's colours: they tell a quest's difficulty. ]]

local function rows() local log = _G.QuestScrollFrame; return log and log.Contents end

-- The map grows to the whole screen and back: its portrait comes and goes, and the title band ends where it stood.
local hooked
local function hook(map, border)
    if hooked then return end
    hooked = true
    local function again() if M.IsWindowOn(border) then M.Shell(border, true, M.db.titleStyle == "phoenix") end end
    if border.SetPortraitShown then hooksecurefunc(border, "SetPortraitShown", again) end
    if _G.QuestLogQuests_Update then -- (the list is made anew with every quest)
        hooksecurefunc("QuestLogQuests_Update", function()
            if M.IsDressed(map) and map:IsShown() then M.DressPart(map, rows()) end
        end)
    end
end

function M:SkinWorldMap()
    local map = _G.WorldMapFrame
    local border = map and map.BorderFrame
    if not border then return end
    local on = self:IsEnabled() and self.db.worldMap and true or false
    local own = on and M.OwnLook()
    M.UNDER[border], M.LEAVE[border] = map, true
    if map.ScrollContainer then M.LEAVE[map.ScrollContainer] = true end
    if rows() then M.INK[rows()] = true end
    hook(map, border)
    if rows() then M.KitCard(rows().StoryHeader, own, "raised", false) end -- (how far the zone's story is told)
    if own then
        M.TintFrame(border, false)
        M.SkinWindow(border)
        M.Dress(map)
    else -- (the game's metal frame in Phoenix's colour, or the game's own look)
        M.UnskinWindow(border)
        M.Undress(map)
        M.TintFrame(border, on)
    end
end
