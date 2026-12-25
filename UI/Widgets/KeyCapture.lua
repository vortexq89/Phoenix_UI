local _, ns = ...
local W = ns.Widgets

--[[ Key capture: a button that shows the bound key ("Ctrl-F", "Not bound").
    Click it and press the key or combination you want; mouse buttons 3-5 and the wheel count too. Esc cancels,
    Backspace or Delete clears, a right-click clears. The value is the game's binding string ("CTRL-F"), the same
    text the old typed boxes held, so every module reads it unchanged. Keyboard capture is never turned on in
    combat (EnableKeyboard on a frame is refused in combat lockdown, as Movers' arrow keys already respect). ]]

local MODS = { LALT = true, RALT = true, LCTRL = true, RCTRL = true, LSHIFT = true, RSHIFT = true, LMETA = true, RMETA = true,
    UNKNOWN = true }
local MOUSE = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }

-- The game's binding string for a key press with the modifiers held now ("ALT-CTRL-SHIFT-F"); nil for a bare
-- modifier. Shared by every key capture (Quickdraw included) so the order of modifiers is the same everywhere.
function W.KeyString(key)
    if not key or MODS[key] then return nil end
    local s = ""
    if IsAltKeyDown() then s = s .. "ALT-" end
    if IsControlKeyDown() then s = s .. "CTRL-" end
    if IsShiftKeyDown() then s = s .. "SHIFT-" end
    return s .. key
end

-- What the button reads: the game's own localized key text ("Ctrl-F", "Mouse Button 4").
function W.KeyText(binding)
    if not binding or binding == "" then return ns.L.KEY_NOT_BOUND end
    local ok, t = pcall(GetBindingText, binding)
    return ok and type(t) == "string" and t ~= "" and t or binding
end

function W:KeyCapture(parent, width)
    local b = W:Button(parent, ns.L.KEY_NOT_BOUND, "secondary", "keyboard")
    b:SetWidth(width or W.CONTROL_WIDTH)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.value = ""

    local function show()
        b.shownText = b.listening and ns.L.KEY_PRESS or W.KeyText(b.value)
        b:SetText(b.shownText)
    end

    local commit
    local function stop()
        b.listening = nil
        b:SetScript("OnKeyDown", nil)
        if not InCombatLockdown() then b:EnableKeyboard(false) end
        b:EnableMouseWheel(false)
        show()
    end
    local function onKey(_, key)
        if key == "ESCAPE" then stop(); return end
        if key == "BACKSPACE" or key == "DELETE" then commit(""); return end
        local s = W.KeyString(key)
        if s then commit(s) end
    end

    function commit(v)
        b.value = v or ""
        stop()
        if b.onChange then b.onChange(b, b.value) end
    end

    local function start()
        if InCombatLockdown() then
            if ns.Config and ns.Config.SetStatus then ns.Config:SetStatus(ns.L.STATUS_COMBAT, "state.warning", "key") end
            return
        end
        b.listening = true
        -- (a frame with this script has the keyboard and takes every key while it is shown: it has it only while it listens)
        b:SetScript("OnKeyDown", onKey)
        b:EnableKeyboard(true)
        b:EnableMouseWheel(true)
        show()
    end

    b:SetScript("OnMouseWheel", function(self, delta)
        if self.listening then commit(W.KeyString(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")) end
    end)
    b:HookScript("OnMouseDown", function(self, button)
        if self.listening and MOUSE[button] then commit(W.KeyString(MOUSE[button])) end
    end)
    b:HookScript("OnHide", function(self) if self.listening then stop() end end)
    -- (it stopped in a fight, where the keyboard cannot be given back: it is given back the next time it shows)
    b:HookScript("OnShow", function(self) if not self.listening and not InCombatLockdown() then self:EnableKeyboard(false) end end)
    b.onClick = function(_, button)
        if button == "RightButton" then commit(""); return end
        if b.listening then stop() else start() end
    end
    W.AttachTooltip(b, ns.L.KEY_CAPTURE, ns.L.KEY_CAPTURE_DESC)

    function b:SetValue(v)
        self.value = v or ""
        if not self.listening then show() end
    end
    function b:GetValue() return self.value end
    b.SetEnabledState = b.SetEnabledState or W.SetEnabledState
    show()
    return b
end
