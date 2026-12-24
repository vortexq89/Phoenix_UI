local _, ns = ...
local L, P = ns.L, ns.Previews

-- The Phoenix meter with a sample fight, drawn by DamageMeter's own windows, rows and big timer.
P:Register("damagemeter", {
    module = "DamageMeter",
    height = 190,
    estimate = function(m)
        local db = m.db.meter
        return db.headerHeight + db.rows * (db.rowHeight + db.spacing) + 2 * P.MARGIN + 4
    end,
    build = function(stage, m)
        local meter, paint = m:BuildPreview(stage)
        meter:SetPoint("CENTER")
        return function(self)
            paint()
            meter:SetAlpha(m.db.engine == "phoenix" and 1 or P.OFF) -- (else the game draws its own)
            for i, win in ipairs(meter.windows) do
                P.Hot(self, win.header, "meter.headerHeight", L.DM_HEADER_HEIGHT,
                    { "meter.width", "meter.headerHeight", "meter.headerAlpha", "meter.win" .. i .. ".type" })
                P.Hot(self, win.body, "meter.rowHeight", L.DM_ROW_HEIGHT,
                    { "meter.rowHeight", "meter.spacing", "meter.rows", "meter.trackAlpha" })
            end
            P.Hot(self, meter.timer, "bigTimerText.size", L.DM_BIGTIMER, { "bigTimerText.size", "meter.bigTimer.label" })
        end
    end,
})
