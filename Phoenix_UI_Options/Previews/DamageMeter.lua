local _, ns = ...
local L, P = ns.L, ns.Previews

-- The Phoenix meter window with a sample fight, drawn by DamageMeter's own window and rows.
P:Register("damagemeter", {
    module = "DamageMeter",
    height = 190,
    estimate = function(m)
        local db = m.db.meter
        return db.headerHeight + 5 * (db.rowHeight + db.spacing) + 2 * P.MARGIN + 12
    end,
    build = function(stage, m)
        local win, paint = m:BuildPreview(stage)
        win:SetClampedToScreen(false)
        win:SetPoint("CENTER")
        return function(self)
            paint()
            P.Hot(self, win.header, "meter.headerHeight", L.DM_HEADER_HEIGHT,
                { "meter.width", "meter.headerHeight", "meter.headerAlpha" })
            P.Hot(self, win.body, "meter.rowHeight", L.DM_ROW_HEIGHT,
                { "meter.rowHeight", "meter.spacing", "meter.rows", "meter.trackAlpha" })
        end
    end,
})
