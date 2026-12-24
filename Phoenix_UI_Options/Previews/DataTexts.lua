local _, ns = ...
local L, P = ns.L, ns.Previews

-- The data bar with fixed sample readings, built and styled by DataTexts itself.
P:Register("datatexts", {
    module = "DataTexts",
    height = 120,
    states = { { key = "cap", label = "PREVIEW_STATE_CAP", icon = "arrow-up" } },
    wears = function(key) return (key == "xpRep" or key == "barHonor") and { cap = true } or nil end, -- (what the bar is at the last level)
    build = function(stage, m)
        -- (from the top down: the stage takes the height of what stands on it)
        local o = m:NewBar(stage, false)
        o.frame:SetPoint("TOP", 0, -P.MARGIN)
        local o2 = m:NewBar(stage, false)
        o2.frame:SetPoint("TOP", o.frame, "BOTTOM", 0, -8)
        local xp = m:NewDataBar(stage)
        local HONOR = { kind = "honor", cur = 1450, max = 2800, name = L.DT_HONOR_LEVEL:format(42) }
        local REPUTATION_BAR = { kind = "rep", cur = 5400, max = 12000, name = L.PREVIEW_TT_REALM }
        -- what the bar shows at the highest level is a matter of taste: honor, a reputation, or nothing
        local function barOf(db, cap)
            if not cap then return { kind = "xp", cur = 61250, max = 98000, rested = 21000, quest = db.questXP and 9400 or 0 } end
            return db.barHonor and HONOR or db.xpRep and REPUTATION_BAR or nil
        end
        local SAMPLE = {
            fps = { 144, "FPS", "state.success" }, latency = { 38, "ms", "state.success" }, speed = { 100, "%" },
            gold = { "18,240", L.DT_GOLD_UNIT },
            bugs = { 0, L.DT_BUGS_UNIT, "state.success" }, bags = { 24, L.DT_BAGS_UNIT, "state.success" },
            itemlevel = { "712.4", L.DT_ITEMLEVEL_UNIT }, friends = { 7, L.DT_ONLINE_UNIT }, guild = { 31, L.DT_ONLINE_UNIT },
            mail = { L.DT_MAIL_NEW, "", "state.success" }, spec = { L.DT_SAMPLE_SPEC, "" },
            keystone = { "+12", L.DT_SAMPLE_KEY }, coords = { "45.2, 61.8", "" }, volume = { 80, "%" },
            currency = { ns.Icons:Markup("gold", 12) .. " 1,250  " .. ns.Icons:Markup("mythicplus", 12) .. " 34", "" },
        }
        return function(self)
            local db = m.db
            SAMPLE.durability = { 42, L.DT_DURABILITY_UNIT, m.DurabilityColor(42) }
            SAMPLE.events = { db.eventsHolidays and 3 or 2, L.DT_EVENTS_UNIT, "accent.primary" }
            local values = {}
            for _, key in ipairs(m.ORDER) do
                if db[key] then values[key] = SAMPLE[key] end
            end
            for key in pairs(m.FEATURE) do if not ns:Supports(m.FEATURE[key]) then values[key] = nil end end
            if db.clock then -- (the realm is an hour behind)
                local hour = (db.clock24 and 21 or 9) - (db.clockRealm and 1 or 0)
                values.clock = { hour .. ":48", db.clock24 and "" or TIMEMANAGER_PM }
            end
            if db.currency and #m:PickedCurrencies() > 0 then values.currency = { m:CurrencyText(), "" } end
            if db.gold and db.goldCopper then values.gold = { C_CurrencyInfo.GetCoinTextureString(182404567), "" } end
            local scale = P.ClampScale(db.scale)
            o.frame:SetScale(scale) -- (first: its lines are measured in it)
            m:StyleBar(o)
            m:FillBar(o, values, m:Order1())
            o.frame:SetAlpha(db.mouseover and 0.35 or 1)
            o2.frame:SetShown(db.panel2)
            if db.panel2 then
                o2.frame:SetScale(scale)
                m:StyleBar(o2)
                m:FillBar(o2, values, m:Order2())
                o2.frame:SetAlpha(db.mouseover and 0.35 or 1)
            end
            P.Hot(stage, o.frame, "width", L.DT_WIDTH, { "width", "height", "scale", "spacing", "justify", "background",
                "colorValues", "icons" })
            local bar = barOf(db, self.states.cap or P:Wears("datatexts", self.touched) or m.AtCap())
            xp:SetShown(db.xpBar and bar ~= nil)
            if db.xpBar and bar then
                xp:ClearAllPoints()
                xp:SetPoint("TOP", (db.panel2 and o2 or o).frame, "BOTTOM", 0, -10)
                m:PaintDataBar(xp, bar, true, true)
                P.Hot(stage, xp, "barWidth", L.DT_XP_BAR, { "barWidth", "barHeight", "barTextMode" })
            end
        end
    end,
})
