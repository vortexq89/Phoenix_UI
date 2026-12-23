-- Copyright (c) 2026 VortexQ8 (ABDULRAHMAN ALYOUSEF). All rights reserved. See Media/LICENSE.md.
local _, ns = ...

--[[ The settings window's own art (ns.Art): with Window art on, its panels are glass over the background picture
    (Media/Window) and the accent lights the header and the corners. Game frames take their look from Core/Skin.lua. ]]
local A = {}
ns.Art = A

-- how much of the background a panel covers (text on it keeps 4.5:1)
local PANEL_ALPHA = { card = 0.86, rail = 0.86, header = 0.80, preview = 0.76, section = 0.82, footer = 0.90 }

function A.WindowArt()
    local s = ns.Theme and ns.Theme.settings
    return not (s and s.windowArt == false)
end

-- the fill's opacity for a panel while Window art is on, else nil (the token's own)
function A.PanelAlpha(key) return key and A.WindowArt() and PANEL_ALPHA[key] or nil end

-- pure: texcoords that cover a w x h frame with an image of aspect `aspect` (w / h), anchored TOP / CENTER
function A.CoverCoords(w, h, aspect, anchor)
    if not (w and h) or w <= 0 or h <= 0 then return 0, 1, 0, 1 end
    local fa = w / h
    if fa >= aspect then -- wider frame: crop the image's height
        local vis = aspect / fa
        local top = anchor == "TOP" and 0 or (1 - vis) / 2
        return 0, 1, top, top + vis
    end
    local vis = fa / aspect -- taller frame: crop the sides
    local left = (1 - vis) / 2
    return left, left + vis, 0, 1
end
