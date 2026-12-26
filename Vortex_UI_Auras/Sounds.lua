local _, ns = ...
local M = ns.modules.Auras

--[[ Sounds for buffs and debuffs: a sound of your choice when a spell you picked comes, gains a stack or ends, in fights too. The
    game itself listens and plays (C_UnitAuras.AddAuraSound); we only say what for. It takes that while it restricts nothing (a
    fight, an encounter, a keystone run, a rated match, some maps), so a change made then waits for the end of it.

    db.sounds[i] = { sound = key of ns.Media ("" = none), spells = names or IDs, who = key of WHO, when = key of WHEN } ]]
local WHO = {
    player = { "player" }, target = { "target" }, focus = { "focus" }, pet = { "pet" },
    party = { "party1", "party2", "party3", "party4" }, boss = { "boss1", "boss2", "boss3", "boss4", "boss5" },
}
local WHEN = { added = "Added", stack = "ApplicationsIncreased", ended = "Removed" }
local PAUSE = 0.5 -- (seconds; one spell can leave several auras at once)

local running, late = {}, false -- the game's numbers for ours; true: a change waits

local function listen(s, file, channel)
    ns.SpellAuras.Watch(ns.SpellAuras.In(s.spells)) -- (what it leaves is learned from the next cast)
    local trigger = Enum.UnitAuraSoundTrigger[WHEN[s.when]]
    for aura in pairs(ns.SpellAuras.IDsIn(s.spells)) do
        for _, unit in ipairs(WHO[s.who]) do
            local id = C_UnitAuras.AddAuraSound(trigger,
                { unitToken = unit, spellID = aura, soundFileName = file, outputChannel = channel, throttleSeconds = PAUSE })
            if id then running[#running + 1] = id else late = true end
        end
    end
end

function M:StopSounds()
    for i = #running, 1, -1 do
        C_UnitAuras.RemoveAuraSound(running[i])
        running[i] = nil
    end
end

function M:RefreshSounds()
    late = ns.Secret.Restricted()
    if late then return end
    self:StopSounds()
    if not self:IsEnabled() then return end
    for _, s in ipairs(self.db.sounds) do
        local file = ns.Media:Sound(s.sound)
        if file then ns.SafeCall(listen, s, file, ns.Theme.settings.soundChannel or "Master") end
    end
end

function M:EnableSounds()
    local function again() if late then M:RefreshSounds() end end
    for _, event in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "ADDON_RESTRICTION_STATE_CHANGED" }) do
        ns.Events:On(event, self, function() C_Timer.After(0, again) end)
    end
    ns.Events:Listen("VUI_AURA_IDS", self, function() M:RefreshSounds() end)
    self:RefreshSounds()
end
