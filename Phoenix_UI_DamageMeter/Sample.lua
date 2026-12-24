local _, ns = ...
local L, W = ns.L, ns.Widgets
local M = ns.modules.DamageMeter

-- The meter in the settings: as many windows as are set, each with its own list, and the big timer over them. Built, laid out and
-- painted by the code of the real windows, from a made-up fight.
local PER_SECOND, GAP = 90, 10 -- (the fight lasted that long)
local SAMPLE = { -- name, class, spec icon (file ids: Fire, Retribution, Beast Mastery, Protection, Holy, Holy, Guardian)
    { "PREVIEW_PARTY_DPS1", "MAGE", 135810 }, { "PREVIEW_UNIT_PLAYER", "PALADIN", 135873 }, { "PREVIEW_PARTY_DPS2", "HUNTER", 461112 },
    { "PREVIEW_PARTY_TANK", "WARRIOR", 132341 }, { "PREVIEW_PARTY_HEALER", "PRIEST", 237542 }, { "PREVIEW_TT_HEALER", "PALADIN", 135920 },
    { "PREVIEW_TT_TARGETERS", "DRUID", 132276 },
}

-- Player i of a raid as large as the window is long.
local function source(i, mode)
    local s, share = SAMPLE[(i - 1) % #SAMPLE + 1], 0.86 ^ (i - 1)
    local total = (mode.count or mode.deaths) and math.ceil(14 * share) or 2410000 * share
    return { name = i <= #SAMPLE and L[s[1]] or L.GF_SAMPLE_NAME:format(i), classFilename = s[2], specIconID = s[3],
        isLocalPlayer = i == 2, totalAmount = total, amountPerSecond = total / PER_SECOND }
end

local function paintWindow(win)
    local db, cfg = M.db.meter, M.db.meter["win" .. win.id]
    local mode = M.Mode(cfg.type)
    local width = M:LayoutWindow(win)
    win.mode:SetLabel(L[mode.text])
    win.segment:SetLabel(cfg.overall and L.DM_SEG_OVERALL or L.DM_SEG_CURRENT)
    win.clock:SetText(db.clock and "2:41" or "")
    win.empty:Hide()
    for i = 1, math.max(db.rows, #win.rows) do
        local r = win.rows[i] or M.MakeRow(win, i)
        r:SetShown(i <= db.rows)
        if i <= db.rows then
            r.styleGen = nil -- (the fonts are new with every setting, also while the module is off)
            M:StyleRow(r, (i - 1) * (db.rowHeight + db.spacing), width)
            M:PaintSource(r, mode, source(i, mode), source(1, mode).totalAmount, i)
            if db.ilvl == "name" then r.ilvl:SetText(690 - 3 * i); W.Color(r.ilvl, i < 3 and "state.success" or "text.primary") end
        end
    end
end

-- Returns the frame that holds it all, and the function that paints it.
function M:BuildPreview(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.windows = {}
    f.timer = M.NewTimer(nil, f)
    f.timer:SetPoint("TOP")
    return f, function()
        local db = self.db.meter
        local top = db.bigTimer.enabled and 1 or 0
        f.timer:SetShown(top == 1)
        self:DressTimer(f.timer, "2:41")
        top = top * (f.timer:GetHeight() + (db.bigTimer.label and 16 or 0) + GAP) -- (its caption hangs under it)
        for i = 1, math.max(db.windows, #f.windows) do
            local win = f.windows[i] or M.BuildWindow(i, f)
            f.windows[i] = win
            win:SetClampedToScreen(false)
            win:SetShown(i <= db.windows)
            if i <= db.windows then
                paintWindow(win)
                win:ClearAllPoints()
                win:SetPoint("TOPLEFT", (i - 1) * (db.width + GAP), -top)
            end
        end
        f:SetSize(db.windows * (db.width + GAP) - GAP, top + f.windows[1]:GetHeight())
    end
end
