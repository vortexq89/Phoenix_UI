local _, ns = ...
local Skin, Media, SHAPES = ns.Skin, ns.Media, ns.ShapeData

--[[ The tooltip over the game's own aura buttons (UI/Auras, and the game's frames). It says what the game keeps to itself in a
    fight, so no addon may touch it, but the game puts a background and an edge on it that an addon names (AuraContainerInbound).
    That background is a plain rectangle: the edge's corners are at most so round that it stays inside them. The font comes with
    the tooltip fonts everybody shares. ]]
local M = ns.modules.Tooltip
local PIECE = 14 -- pixels of one piece of an edge picture (tools/media/gen_shapes.py)
local dressed

function M:StyleAuraTips()
    local on = self:IsEnabled() and self.db.skin
    if not (on or dressed) then return end
    dressed = on
    if not on then return AuraContainerInbound.ResetTooltipStyle() end
    local one, back, line = Skin.Pixels(UIParent), self.db.backdrop, self.db.border
    local _, _, thick = Skin:ResolveBorder(line)
    thick = math.floor(thick + 0.5)
    local round = math.min(math.floor(Skin:CornerOf(line) / one + 0.5), SHAPES.edge[thick] or 0)
    local inset = thick * one
    local info = { bgFile = Media.textures.WHITE, insets = { left = inset, right = inset, top = inset, bottom = inset } }
    if round > 0 then
        info.edgeFile, info.edgeSize = Media.textures.EDGE .. thick .. "_" .. round, PIECE * one
    elseif thick > 0 then
        info.edgeFile, info.edgeSize = Media.textures.WHITE, inset
    end
    local r, g, b = Skin:SpecColor(back.color, "bg.raised")
    AuraContainerInbound.SetTooltipBackdrop({ backdropInfo = info, centerColor = CreateColor(r, g, b, back.alpha),
        borderColor = CreateColor(self:BorderColor()) })
end
