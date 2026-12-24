local _, ns = ...

--[[ ns.Secret — the single gate for Midnight secret values (Patch 12.0.0, "Secret values" on warcraft.wiki.gg).
    A value reported secret may be passed to display sinks (SetText, SetValue, SetTexture …) but never
    compared, tested, used in arithmetic or stored. ]]
ns.Secret = {
    -- Forever 1.60.1 has issecretvalue too; the fallback keeps an older or stripped client from erroring
    IsSecret = issecretvalue or function() return false end,
}

-- In a fight, an encounter, a Mythic+ run and a PvP match auras are closed to addons: asking for one by its number is an error, and
-- a question for a certain spell gets no answer, which looks like "not there". (To show auras then: UI/Auras/Set.lua.)
function ns.Secret.AurasClosed() return C_Secrets.ShouldAurasBeSecret() end
-- Whether the game takes no orders about auras (and other things) just now: the same times, and on some maps.
local LIMITS = { "Combat", "Encounter", "ChallengeMode", "PvPMatch", "Map" }
function ns.Secret.Restricted()
    for _, kind in ipairs(LIMITS) do
        if C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType[kind]) then return true end
    end
    return InCombatLockdown()
end
function ns.Secret.AuraClosed(spellID) return C_Secrets.ShouldSpellAuraBeSecret(spellID) end -- (a few spells never are)
