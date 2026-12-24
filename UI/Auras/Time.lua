local _, ns = ...
local Time = {}
ns.AuraTime = Time

--[[ The time an aura has left, written the same way everywhere: "short" 2h / 14m / 28 / 4.2, "clock" 1:02:03 / 4:05 / 28 / 4.2,
    "seconds" 845 / 4.2; tenths below `precise` seconds.

    ns.AuraTime
        .Text(kind, precise, seconds)   a number we know (samples, weapon enchants)
        .Formatter(kind, precise)       the same for the game to write with, where the number is secret (SetDurationText)
        .Breakpoints(kind, precise)     what that one is made of
        .Hook(b, text)                  a button of the container writes it on a text of its look, the usual way
        .Usual(seconds)                 what stands there on a sample ]]
local USUAL, TENTHS = "short", 5

function Time.Text(kind, precise, s)
    if type(s) ~= "number" or s <= 0 then return "" end
    precise = precise or 0
    if s < precise then return ("%.1f"):format(s) end
    if kind == "seconds" then return ("%d"):format(math.ceil(s)) end
    if kind == "clock" then
        if s >= 3600 then return ("%d:%02d:%02d"):format(math.floor(s / 3600), math.floor(s % 3600 / 60), math.floor(s % 60)) end
        if s >= 60 then return ("%d:%02d"):format(math.floor(s / 60), math.floor(s % 60)) end
        return ("%d"):format(math.ceil(s))
    end
    if s >= 86400 then return ("%dd"):format(math.ceil(s / 86400)) end
    if s >= 3600 then return ("%dh"):format(math.ceil(s / 3600)) end
    if s >= 60 then return ("%dm"):format(math.ceil(s / 60)) end
    return ("%d"):format(math.ceil(s))
end

function Time.Breakpoints(kind, precise)
    local R = Enum.NumericRuleFormatRounding or { Nearest = 0, Up = 1, Down = 2 }
    local out = {}
    if (precise or 0) > 0 then out[#out + 1] = { threshold = 0, format = "%.1f", rounding = R.Nearest } end
    out[#out + 1] = { threshold = precise or 0, step = 1, rounding = R.Up, format = "%d" }
    if kind == "seconds" then return out end
    if kind == "clock" then
        out[#out + 1] = { threshold = 60, format = "%d:%02d", rounding = R.Down,
            components = { { div = 60, step = 1, rounding = R.Down }, { mod = 60, step = 1, rounding = R.Down } } }
        out[#out + 1] = { threshold = 3600, format = "%d:%02d:%02d", rounding = R.Down,
            components = { { div = 3600, step = 1, rounding = R.Down }, { div = 60, mod = 60, step = 1, rounding = R.Down },
                           { mod = 60, step = 1, rounding = R.Down } } }
        return out
    end
    out[#out + 1] = { threshold = 60, format = "%dm", rounding = R.Up, components = { { div = 60, step = 1, rounding = R.Up } } }
    out[#out + 1] = { threshold = 3600, format = "%dh", rounding = R.Up, components = { { div = 3600, step = 1, rounding = R.Up } } }
    out[#out + 1] = { threshold = 86400, format = "%dd", rounding = R.Up, components = { { div = 86400, step = 1, rounding = R.Up } } }
    return out
end

local made = {}
function Time.Formatter(kind, precise)
    local key = kind .. precise
    if made[key] == nil then
        local ok, f = pcall(function()
            local fmt = C_StringUtil.CreateNumericRuleFormatter()
            fmt:SetBreakpoints(Time.Breakpoints(kind, precise))
            return fmt
        end)
        made[key] = ok and f or false
    end
    return made[key] or nil -- (nil: the game writes it its own way)
end

function Time.Hook(b, text)
    b.timeText = true -- (Looks.Unhook)
    b:SetDurationText(text, { textFormatter = Time.Formatter(USUAL, TENTHS) })
end

function Time.Usual(seconds) return Time.Text(USUAL, TENTHS, seconds) end
