local _, ns = ...
local L, P = ns.L, ns.Previews

-- The party keystone list with a sample group, painted by MythicPlus.Keystones (the same code as the page).
local SAMPLE = {
    { sample = "PREVIEW_UNIT_PLAYER", class = "MAGE", level = 12, dungeon = L.PREVIEW_KEYS_DUNGEON1, rating = 2875 },
    { sample = "PREVIEW_PARTY_TANK", class = "WARRIOR", level = 14, dungeon = L.PREVIEW_KEYS_DUNGEON2, rating = 3120 },
    { sample = "PREVIEW_PARTY_HEALER", class = "PRIEST", level = 10, dungeon = L.PREVIEW_KEYS_DUNGEON3, rating = 2410 },
    { sample = "PREVIEW_PARTY_DPS1", class = "HUNTER", level = 0, rating = 1980 },
    { sample = "PREVIEW_PARTY_DPS2", class = "ROGUE" },
}


-- The run timer, drawn by MythicPlus:StyleTimer and its renderer on a sample run; beside it the party's keystones and, while it is
-- on, the interrupt tracker. States: how far into the run it stands (at rest it is still in time for +3).
local LATE = { over = 2075, onTime = 1850, plus2 = 1480 } -- (of 1980 seconds)
P:Register("mplustimer", {
    module = "MythicPlus",
    width = 460,
    height = 260,
    states = { { key = "plus2", label = "MPLUS_COLOR_PLUS2", icon = "clock" },
        { key = "onTime", label = "MPLUS_COLOR_ONTIME", icon = "clock" },
        { key = "over", label = "MPLUS_COLOR_OVER", icon = "clock" } },
    build = function(stage, m)
        local f, redraw = m:BuildTimerPreview(stage)
        local keys = m.Keystones:NewList(stage)
        keys:SetSize(170, keys.height)
        local kicks, drawKicks = m:BuildKicksPreview(stage)
        local rows = {}
        for i, s in ipairs(SAMPLE) do
            rows[i] = { name = L[s.sample], class = s.class, level = s.level, rating = s.rating, dungeon = s.dungeon }
        end
        return function(self)
            local at = self.states.over and LATE.over or self.states.onTime and LATE.onTime or self.states.plus2 and LATE.plus2 or nil
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", self, "TOPLEFT", 12, -8)
            f:SetAlpha(m.db.timer and 1 or P.OFF)
            redraw(at)
            P.Hot(self, f, "width", L.MPLUS_TIMER_WIDTH, { "width", "timerForces", "timerBosses", "timerDeaths",
                "timerBest", "timerSplits", "timerChests", "clockAlign" })
            keys:ClearAllPoints()
            keys:SetPoint("TOPLEFT", f, "TOPRIGHT", 14, -4)
            keys:SetShown(m.db.partyKeys and m.db.keysWindow)
            if keys:IsShown() then m.Keystones:Paint(keys, rows) end
            kicks:SetShown(m.db.kicks.show)
            if m.db.kicks.show then
                drawKicks()
                kicks:ClearAllPoints()
                if keys:IsShown() then kicks:SetPoint("TOPLEFT", keys, "BOTTOMLEFT", 0, -8)
                else kicks:SetPoint("TOPLEFT", f, "TOPRIGHT", 14, -4) end
                P.Hot(self, kicks, "kicks.size", L.MPLUS_KICKS, { "kicks.size", "kicks.spacing", "kicks.names", "kicks.text.size" })
            end
        end
    end,
})
