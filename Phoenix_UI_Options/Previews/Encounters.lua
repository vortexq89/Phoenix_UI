local _, ns = ...
local L, P = ns.L, ns.Previews

--[[ The boss timers' sample. Each tab shows its own part, at its real size: the timeline its bars (and the emphasised ones, when
    they have a stack of their own), the warnings their banner, the timers the pull and break bars. All of it is built and styled
    by the module's own CreateBar / StyleBar and CreateWarningLine / StyleWarningLine, the code of a real encounter, and follows
    the module's rules: what is hidden, how far ahead it looks, how many bars there are. A click on a part jumps to its settings.
    Sample data only; nothing here touches the encounter APIs. ]]
local EVENTS = { -- the soonest first; off: the game's own switch that leaves such a one out
    { label = "PREVIEW_ENC_1", icon = 3, left = 0, total = 30, off = "encounterTimelineHideQueuedCountdowns" },
    { label = "PREVIEW_ENC_1", icon = 3, left = 3.4, total = 30 },
    { label = "PREVIEW_ENC_2", icon = 5, left = 4.8, total = 40 },
    { label = "PREVIEW_ENC_3", icon = 8, left = 24, total = 45, off = "encounterTimelineHideForOtherRoles" },
    { label = "PREVIEW_ENC_1", icon = 3, left = 33, total = 60 },
    { label = "PREVIEW_ENC_2", icon = 5, left = 51, total = 60 },
    { label = "PREVIEW_ENC_3", icon = 8, left = 84, total = 90, off = "encounterTimelineHideLongCountdowns" },
}
local function from(ability) return L.ENC_CAST_ANNOUNCE:format(L.PREVIEW_MOB_BOSS, L[ability]) end
local WARNINGS = { { "high", L.PREVIEW_ENC_WARN, 6 }, { "medium", from("PREVIEW_ENC_2"), 5 }, { "low", from("PREVIEW_ENC_3"), 8 },
    { "medium", from("PREVIEW_ENC_1"), 3 }, { "low", from("PREVIEW_ENC_2"), 5 } }
local SEVERITY = { low = 0, medium = 1, high = 2 }
local GAP = 30

local function gameShows() return C_CVar.GetCVarBool("combatWarningsEnabled") end -- (its master switch for all boss alerts)

-- The bars of one stack, grown its way.
local function drawStack(m, stack, list, group)
    local db = m:BarGroup(group)
    local n, step = math.min(#list, db.max), db.height + db.spacing
    for i = 1, math.max(n, #stack.bars) do
        local f, e = stack.bars[i], list[i]
        if i <= n and not f then
            f = m:CreateBar(stack)
            stack.bars[i] = f
        end
        f:SetShown(i <= n)
        if i <= n then
            m:StyleBar(f, e.big, group)
            f.icon:SetTexture(P.SAMPLE.icons[e.icon])
            f.bar:SetMinMaxValues(0, e.total)
            f.bar:SetValue(m.BarValue(m.db.timeline.fill, e.left, e.total))
            f.name:SetText(L[e.label])
            f.time:SetText(e.left > 0.05 and m.FormatTime(e.left) or L.ENC_SOON)
            f:ClearAllPoints()
            if db.grow == "DOWN" then f:SetPoint("TOPLEFT", 0, -(i - 1) * step) else f:SetPoint("BOTTOMLEFT", 0, (i - 1) * step) end
        end
    end
    stack:SetShown(n > 0)
    stack:SetSize(db.width, math.max(1, n * step - db.spacing))
end

local function newStack(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.bars = {}
    return f
end

local function timeline(box, m)
    local bars, big = newStack(box), newStack(box)
    return function(stage)
        local db = m.db.timeline
        local small, own = {}, {}
        for _, e in ipairs(EVENTS) do
            if not (e.off and C_CVar.GetCVarBool(e.off)) and (db.horizon <= 0 or e.left <= db.horizon) then
                e.big = db.emphasize and e.left <= db.emphasizeAt
                table.insert(e.big and db.emphasizeMove and own or small, e)
            end
        end
        drawStack(m, bars, small, "bars")
        drawStack(m, big, own, "big")
        bars:ClearAllPoints(); big:ClearAllPoints()
        bars:SetPoint("LEFT")
        big:SetPoint("LEFT", db.width + GAP, 0)
        box:SetSize(db.width + (#own > 0 and GAP + db.big.width or 0), math.max(bars:GetHeight(), #own > 0 and big:GetHeight() or 0))
        box:SetAlpha(db.display == "phoenix" and gameShows() and 1 or P.OFF)
        P.Hot(stage, bars, "timeline.width", L.ENC_PREVIEW_BARS)
        P.Hot(stage, big, "timeline.big.width", L.ENC_BIG_STACK, { "timeline.emphasizeMove", "timeline.emphasize", "timeline.emphasizeAt" })
    end
end

local function warnings(box, m)
    local lines, shown = {}, {}
    return function(stage)
        local db = m.db.warnings
        local least = tonumber((C_CVar.GetCVar("encounterWarningsLevel"))) or 0
        wipe(shown)
        for i, w in ipairs(WARNINGS) do
            local f = lines[i] or m:CreateWarningLine(box)
            lines[i] = f
            f:Hide()
            if #shown < db.lines and SEVERITY[w[1]] >= least then
                shown[#shown + 1] = f
                m:StyleWarningLine(f, w[1])
                m:SetWarning(f, w[2], P.SAMPLE.icons[w[3]])
                f:Show()
            end
        end
        m.StackWarnings(shown, box)
        local h = 0
        for _, f in ipairs(shown) do h = h + f.text:GetStringHeight() + 4 end
        box:SetSize(db.width, math.max(24, h))
        box:SetAlpha(db.display == "phoenix" and gameShows() and 1 or P.OFF)
        P.Hot(stage, box, "warnings.width", L.ENC_PREVIEW_MSG, { "warnings.width", "warnings.lines", "warnings.text.size" })
    end
end

local function timers(box, m)
    local stack = newStack(box)
    stack:SetPoint("CENTER")
    return function(stage)
        local pull, pause = m.db.pull.seconds, m.db.breaks.minutes * 60
        drawStack(m, stack, { { label = "ENC_PULL_BAR", icon = 9, left = pull * 0.42, total = pull },
            { label = "ENC_BREAK_BAR", icon = 2, left = pause * 0.9, total = pause } }, m.db.timeline.timerBars.move and "timers" or "bars")
        box:SetSize(stack:GetSize())
        P.Hot(stage, stack, "timeline.timerBars.width", L.ENC_TIMER_STACK, { "timeline.timerBars.move", "pull.seconds", "breaks.minutes" })
    end
end

P:Register("encounters", {
    module = "Encounters",
    height = 160,
    build = function(stage, m)
        local parts, draw = {}, {}
        for part, make in pairs({ timeline = timeline, warnings = warnings, timers = timers }) do
            parts[part] = CreateFrame("Frame", nil, stage)
            parts[part]:SetPoint("CENTER")
            draw[part] = make(parts[part], m)
        end
        return function(self)
            local open = parts[self.close] and self.close or "timeline"
            for part, box in pairs(parts) do box:SetShown(part == open) end
            draw[open](self)
        end
    end,
})
