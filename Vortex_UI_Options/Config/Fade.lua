local _, ns = ...
local Config, Theme = ns.Config, ns.Theme

--[[ The settings window fades from one theme to the next, and shows a theme while the mouse rests on its card.
    Only what is visible in the window is painted along the way, with a token set lent for each painting (Theme:With):
    the game's own frames change once, when a theme is really chosen. A step that takes long makes the steps rarer, so a
    slow machine sees fewer of them and never a stall. With Reduce motion on, the colours change at once. ]]
local F = {}
Config.Fade = F
local TIME, STEP_MS = 0.45, 33
local shown      -- the set on the window now; nil: the tokens in use
local list = {}  -- what was painted with it: it has to be painted back, whatever is visible by then
local run = 0    -- a newer fade ends the one before
local KEY = {}

-- The window to paint: the setup while it is open, else the settings window.
local function root()
    local setup = Config.Installer and Config.Installer.window
    if setup and setup:IsVisible() then return setup end
    local f = Config.frame
    return f and f:IsVisible() and f or nil
end

local function gather(r)
    local seen, out = {}, {}
    for _, source in ipairs({ list, r and ns.Skin:Within(r) or {}, r and ns.Icons:Within(r) or {} }) do
        for _, it in ipairs(source) do
            if not seen[it[1]] then seen[it[1]] = true; out[#out + 1] = it end
        end
    end
    return out
end
local function paint(set)
    Theme:With(set, function() for _, it in ipairs(list) do ns.SafeCall(it[2], it[1]) end end)
end

local function same(a, b)
    for k, x in pairs(a) do
        for i = 1, 4 do if math.abs((x[i] or 1) - (b[k][i] or 1)) > 0.002 then return false end end
    end
    return true
end

-- Fades the window to a token set, or back to the theme in use (nil).
function F:To(set)
    run = run + 1
    local mine, r = run, root()
    local from, to = shown or Theme:Snapshot(), set or Theme:Snapshot()
    if same(from, to) then shown = set; return end
    list = gather(r)
    if r and not ns.Anim:ReduceMotion() then paint(from) end -- (a theme just put on has painted the window already)
    local last, cost = 0, 0
    ns.Anim:Tween(KEY, r and TIME or 0, 0, 1, function(p)
        if mine ~= run then return end
        local now = GetTimePreciseSec() * 1000
        if p < 1 and now - last < math.max(STEP_MS, cost * 3) then return end
        last = now
        if p >= 1 then shown = set else shown = Theme:Blend(from, to, p) end
        paint(shown)
        cost = GetTimePreciseSec() * 1000 - now
        if p >= 1 and not set then list = {} end
    end)
end

-- A theme was put on: everything, the window too, has just been painted with it. The window goes back to where it was
-- (the old theme, or the one being looked at) before the frame is drawn, and fades over from there.
Theme.OnNewColors = function(before)
    shown = shown or before
    F:To(nil)
end

-- Shows a theme on the window while the mouse rests on its card (nil: off it). Crossing a card on the way to another
-- one shows nothing.
local want, ask = nil, 0
function F:Look(preset)
    if want == preset then return end
    want, ask = preset, ask + 1
    local mine = ask
    C_Timer.After(0.12, function()
        if mine == ask then F:To(want and Theme:TokensFor(want) or nil) end
    end)
end
function F:Showing() return shown end
