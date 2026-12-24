local _, ns = ...
local W = ns.Widgets
local M = ns:GetModule("Skins")

--[[ Calendar, skins plan window 21: day cells on sunken Phoenix cells, today outlined in the accent, the event
    view / create / holiday panels as Phoenix dialogs, Create as the primary button. Event icons are the
    game's own; inviting and signing up stay Blizzard's clicks.
    Live both ways with its Skins switch, repainted on theme change (kit rows / cards). ]]

local function on() return M:IsEnabled() and M.db.calendar and true or false end
local DAY = 91 -- the size of a day's cell in the game

-- Today: a frame in the accent around the day's own cell (the game's marker is a wide glow of bright yellow).
local marks = setmetatable({}, { __mode = "k" })
local function markToday(today, art)
    local mark = marks[today]
    if not (art or mark) then return end
    M.KeepHidden(_G.CalendarTodayTextureGlow, art); M.KeepHidden(_G.CalendarTodayTexture, art)
    if not mark then
        mark = CreateFrame("Frame", nil, today)
        mark.isPhoenix = true
        mark:SetPoint("CENTER"); mark:SetSize(DAY - 1, DAY - 1)
        mark.fill = W.Texture(mark, "BACKGROUND", 0); mark.fill:SetAllPoints()
        marks[today] = mark
    end
    mark:SetShown(art)
    W.Color(mark.fill, "accent.primary", 0.08)
    ns.Skin:Border(mark, "accent.primary")
end

-- A day of another month: a plain shade instead of the painted one.
local shades = setmetatable({}, { __mode = "k" })
local function shade(name, art)
    local dark = _G[name .. "DarkFrame"]
    if not dark or not (art or shades[dark]) then return end
    M.KeepHidden(_G[name .. "DarkFrameTop"], art); M.KeepHidden(_G[name .. "DarkFrameBottom"], art)
    if not shades[dark] then
        shades[dark] = W.Texture(dark, "OVERLAY", 7)
        shades[dark]:SetPoint("TOPLEFT", 1, -1); shades[dark]:SetPoint("BOTTOMRIGHT", -1, 1)
    end
    shades[dark]:SetShown(art)
    W.Color(shades[dark], "bg.base", 0.6)
end

function M:SkinCalendar()
    if not _G.CalendarFrame then return end
    local isOn = on()
    local art = isOn and M.OwnLook()
    for i = 1, 42 do
        M.KitCard(_G["CalendarDayButton" .. i], isOn, "sunken", false)
        shade("CalendarDayButton" .. i, art)
    end
    if _G.CalendarTodayFrame then markToday(_G.CalendarTodayFrame, art) end
    for i = 1, 7 do
        local day = _G["CalendarWeekday" .. i .. "Name"]
        if day then if art then ns.Skin:Text(day, "body", "text.secondary", 12) else ns.Skin:Restore(day) end end
    end
    for _, name in ipairs({ "CalendarViewEventFrame", "CalendarCreateEventFrame", "CalendarViewHolidayFrame" }) do
        local f = _G[name]
        if f then if isOn then M.SkinWindow(f, true) else M.UnskinWindow(f) end end
    end
    M.SkinPopupButton(_G.CalendarCreateEventCreateButton, "primary", isOn)
end

local calendarHooked
function M:SetupCalendar()
    self:SkinCalendar()
    local root = _G.CalendarFrame
    if calendarHooked or not root then return end
    calendarHooked = true
    root:HookScript("OnShow", function() M:SkinCalendar() end)
end
M.SETUPS[#M.SETUPS + 1] = "SetupCalendar"
M.RESKINS[#M.RESKINS + 1] = "SkinCalendar"
