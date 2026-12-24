local _, ns = ...
local W, Skin = ns.Widgets, ns.Skin

--[[ The window that stands in for one of the game's (bags, bank, mail, merchant and the others): a lighter band across the top
    with the title and the window's own tabs and buttons, a hairline under it, and the theme's corners. ]]
local PAD, BAND = 10, 36
W.WINDOW = { pad = PAD, band = BAND, top = BAND + 8 } -- top: where the content starts

function W:WindowHead(win, title)
    win.band = W.Texture(win, "BACKGROUND", 2)
    win.band:SetPoint("TOPLEFT"); win.band:SetPoint("TOPRIGHT")
    win.band:SetHeight(BAND)
    win.rule = W.Texture(win, "BORDER", 2)
    win.rule:SetPoint("TOPLEFT", win.band, "BOTTOMLEFT"); win.rule:SetPoint("TOPRIGHT", win.band, "BOTTOMRIGHT")
    win.title = W.Text(win, "title", "text.primary")
    win.title:SetPoint("LEFT", win.band, "LEFT", PAD + 4, 0)
    win.title:SetText(title)
    win.close = W:IconButton(win, "close", 22, CLOSE)
    win.close:SetPoint("RIGHT", win.band, "RIGHT", -PAD + 2, 0)
end

-- look: the player's own { backdrop, border, title } where a module has settings for them
function W.PaintWindow(win, look)
    Skin:Clip(win, win.band)
    if look then
        Skin:Backdrop(win, look.backdrop, "bg.base")
        Skin:BorderSpec(win, look.border, "border.strong")
        Skin:TextSpec(win.title, look.title, "title", "text.primary")
    else
        local round = Skin:CornerOf()
        Skin:Panel(win, "base", { border = "border.strong", round = round })
        Skin:SetCorners(win, { round = round }, 1)
        Skin:Text(win.title, "title", "text.primary", 15)
    end
    W.Color(win.band, "bg.raised", 0.75)
    W.Color(Skin:Hairline(win.rule), "border.subtle")
end
