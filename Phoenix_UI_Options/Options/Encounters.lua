local _, ns = ...
local L, Opt = ns.L, ns.Opt
local CVar = ns.Combat.CVarAccessors
local M = ns.modules.Encounters

local function notBars(m) return m.db.timeline.display ~= "phoenix" end
local function notBanner(m) return m.db.warnings.display ~= "phoenix" end
local function ours(m) return m.db.timeline.display == "phoenix" end -- (marks only the game's own timeline has)
local function noVoice(m) return not m.db.countdown.enabled end
local function noEmphasis(m) return notBars(m) or not m.db.timeline.emphasize end
local function noBig(m) return noEmphasis(m) or not m.db.timeline.emphasizeMove end
local function noTimers(m) return not m.db.timeline.timerBars.move end

-- One bar group's rows: size, stack, look and fonts under `p` ("timeline.big", "timeline.timerBars").
local function barRows(p, off, token)
    return { flat = true,
        { type = "range", key = p .. ".width", label = "ENC_WIDTH", min = 120, max = 600, step = 2, disabled = off },
        { type = "range", key = p .. ".height", label = "ENC_HEIGHT", min = 12, max = 60, step = 1, disabled = off },
        { type = "range", key = p .. ".spacing", label = "ENC_SPACING", min = 0, max = 12, step = 1, disabled = off },
        { type = "range", key = p .. ".max", label = "ENC_MAX_BARS", min = 1, max = 10, step = 1, disabled = off },
        { type = "select", key = p .. ".grow", label = "ENC_GROW", disabled = off, values = {
            { value = "UP", label = "ENC_GROW_UP", icon = "arrow-up" },
            { value = "DOWN", label = "ENC_GROW_DOWN", icon = "arrow-down" } } },
        { type = "toggle", key = p .. ".icon", label = "ENC_SHOW_ICON", disabled = off },
        { type = "texture", key = p .. ".texture", label = "BAR_TEXTURE", allowDefault = true, disabled = off },
        { type = "color", key = p .. ".color", label = "ENC_BAR_COLOR", token = token, reset = true, disabled = off },
        Opt.With(Opt.Background(p .. ".background"), { disabled = off }),
        Opt.With(Opt.Border(p .. ".border"), { disabled = off }),
        Opt.Text(p .. ".name", "ENC_NAME_FONT", { max = 32, row = { disabled = off } }),
        Opt.Text(p .. ".time", "ENC_TIME_FONT", { max = 32, row = { disabled = off } }),
    }
end
-- Splices barRows' lists into the page schema.
local function flat(list)
    local out = {}
    for _, row in ipairs(list) do
        if row.flat then for _, r in ipairs(row) do out[#out + 1] = r end else out[#out + 1] = row end
    end
    return out
end

local masterGet, masterSet = CVar("combatWarningsEnabled")

-- Boss modules tab: the picked expansion, instance, boss and ability (this session only).
local pick = { raid = true }
local function rebuild() if ns.Config.RebuildPage then ns.Config:RebuildPage("Encounters") end end
local CHOICES = { { value = "default", label = "ENC_CHOICE_DEFAULT" }, { value = "emph", label = "ENC_CHOICE_EMPH" },
    { value = "sound", label = "ENC_CHOICE_SOUND" }, { value = "count", label = "ENC_CHOICE_COUNT" },
    { value = "hide", label = "ENC_CHOICE_HIDE" } }

-- Blizzard settings shown as rows (the game applies them to its own timeline and banner).
-- row = { label, desc, … } plus the CVar's get/set.
local function cvarToggle(cvar, row)
    row.type, row.combat = "toggle", true
    row.get, row.set = CVar(cvar)
    return row
end

-- One toggle per role / spell-support icon set the timeline can draw (Enum.EncounterTimelineIconSet).
local function iconSet(set, row)
    row.type, row.combat = "toggle", true
    row.get = function(m) return m:IconSetShown(set) end
    row.set = function(m, v) m:SetIconSetShown(set, v) end
    return row
end

local function sounds()
    local out = { { value = "blizzard", label = "ENC_SOUND_GAME" }, { value = "none", label = "NONE" } }
    for _, s in ipairs(ns.Media:List("sound")) do
        if s.value ~= "" then out[#out + 1] = { value = s.value, label = s.label } end
    end
    return out
end

local function voices()
    local out = {}
    for _, v in ipairs(ns.Media.voices) do out[#out + 1] = { value = v.key, label = v.name } end
    return out
end

local function status()
    local mod = M and M:BossMod()
    if mod then return L.ENC_BOSSMOD_NOTE:format(mod) end
    if M and not M:HasFeature("timeline") then return L.ENC_NOTE_TIMERS end
    return L.ENC_NOTE
end

local ICON_SETS = Enum.EncounterTimelineIconSet

-- The test button; what it shows depends on whether this client has the game's timeline (M:Test).
-- t = { desc, status (shown while it runs), feature }
local function testRow(t)
    return { type = "button", label = "ENC_TEST", desc = t.desc, feature = t.feature, button = "ENC_TEST_BUTTON",
        icon = "test", variant = "primary", keywords = "test preview sample boss", func = function(m)
            if m:Test() then ns.Config:SetStatus(L[t.status], "state.success", "test") end
        end }
end

ns:RegisterOptions("Encounters", flat({
    { type = "preview", kind = "encounters" },
    { type = "header", label = "ENC_START", icon = "encounters" },
    { type = "toggle", label = "ENC_MASTER", desc = "ENC_MASTER_DESC", get = masterGet, set = masterSet, combat = true,
      feature = "encounterAlerts", keywords = "boss warnings timeline combat warnings blizzard" },
    testRow({ desc = "ENC_TEST_DESC", status = "ENC_TEST_RUNNING", feature = "encounterTimeline" }),
    -- no game timeline (WoW Forever): the test is a pull bar
    testRow({ desc = "ENC_TEST_TIMERS_DESC", status = "ENC_TEST_PULL_RUNNING", feature = "!encounterTimeline" }),
    { type = "description", text = status },

    { type = "tab", label = "ENC_TAB_TIMELINE", feature = "encounterTimeline", close = "timeline" },
    { type = "header", label = "ENC_TIMELINE", icon = "encounters" },
    { type = "select", key = "timeline.display", label = "ENC_TIMELINE_DISPLAY", desc = "ENC_TIMELINE_DISPLAY_DESC",
      keywords = "boss timers bars timeline bigwigs dbm", values = {
        { value = "phoenix", label = "ENC_DISPLAY_PHOENIX" }, { value = "blizzard", label = "ENC_DISPLAY_BLIZZARD" } } },
    cvarToggle("encounterTimelineHideLongCountdowns", { label = "ENC_HIDE_LONG", desc = "ENC_HIDE_LONG_DESC" }),
    cvarToggle("encounterTimelineHideQueuedCountdowns", { label = "ENC_HIDE_QUEUED", desc = "ENC_HIDE_QUEUED_DESC" }),
    cvarToggle("encounterTimelineHideForOtherRoles", { label = "ENC_HIDE_ROLES", desc = "ENC_HIDE_ROLES_DESC" }),
    cvarToggle("encounterTimelineShowSequenceCount", { label = "ENC_SEQUENCE", desc = "ENC_SEQUENCE_DESC", disabled = ours }),
    cvarToggle("encounterTimelineIconographyEnabled", { label = "ENC_ICONOGRAPHY", desc = "ENC_ICONOGRAPHY_DESC", disabled = ours, cog = {
        iconSet(ICON_SETS.TankAlert, { label = "ENC_ICONS_TANK" }), iconSet(ICON_SETS.HealerAlert, { label = "ENC_ICONS_HEALER" }),
        iconSet(ICON_SETS.DamageAlert, { label = "ENC_ICONS_DAMAGE" }), iconSet(ICON_SETS.Dispel, { label = "ENC_ICONS_DISPEL" }),
        iconSet(ICON_SETS.Enrage, { label = "ENC_ICONS_ENRAGE" }), iconSet(ICON_SETS.Deadly, { label = "ENC_ICONS_DEADLY" }),
    } }),
    { type = "header", label = "ENC_BARS", icon = "textures" },
    { type = "range", key = "timeline.width", label = "ENC_WIDTH", min = 120, max = 500, step = 2, disabled = notBars },
    { type = "range", key = "timeline.height", label = "ENC_HEIGHT", min = 12, max = 40, step = 1, disabled = notBars },
    { type = "range", key = "timeline.spacing", label = "ENC_SPACING", min = 0, max = 12, step = 1, disabled = notBars },
    { type = "range", key = "timeline.max", label = "ENC_MAX_BARS", min = 3, max = 15, step = 1, disabled = notBars },
    { type = "range", key = "timeline.horizon", label = "ENC_HORIZON", desc = "ENC_HORIZON_DESC", min = 0, max = 120,
      step = 5, disabled = notBars },
    { type = "select", key = "timeline.grow", label = "ENC_GROW", disabled = notBars, values = {
        { value = "UP", label = "ENC_GROW_UP", icon = "arrow-up" }, { value = "DOWN", label = "ENC_GROW_DOWN", icon = "arrow-down" } } },
    { type = "toggle", key = "timeline.icon", label = "ENC_SHOW_ICON", disabled = notBars },
    { type = "texture", key = "timeline.texture", label = "BAR_TEXTURE", allowDefault = true, disabled = notBars },
    { type = "color", key = "timeline.color", label = "ENC_BAR_COLOR", token = "accent.primary", reset = true, disabled = notBars },
    { type = "toggle", key = "timeline.emphasize", label = "ENC_EMPHASIZE", desc = "ENC_EMPHASIZE_DESC", disabled = notBars,
      cog = {
        { type = "range", key = "timeline.emphasizeAt", label = "ENC_EMPHASIZE_AT", min = 2, max = 15, step = 1, disabled = noEmphasis },
        { type = "color", key = "timeline.emphasizeColor", label = "ENC_EMPHASIZE_COLOR", token = "state.danger", reset = true,
          disabled = noEmphasis },
      } },
    { type = "toggle", key = "timeline.emphasizeMove", label = "ENC_BIG_MOVE", desc = "ENC_BIG_MOVE_DESC", disabled = noEmphasis,
      keywords = "big bar emphasized emphasised bigwigs second anchor stack" },
    { type = "select", key = "timeline.fill", label = "ENC_FILL", desc = "ENC_FILL_DESC", disabled = notBars,
      keywords = "fill drain direction deplete", values = {
        { value = "drain", label = "ENC_FILL_DRAIN" }, { value = "fill", label = "ENC_FILL_FILL" } } },
    { type = "toggle", key = "timeline.spark", label = "ENC_SPARK", desc = "ENC_SPARK_DESC", disabled = notBars,
      keywords = "spark edge line" },
    { type = "input", key = "timeline.rules", label = "ENC_RULES", desc = "ENC_RULES_DESC", disabled = notBars,
      keywords = "ability spell hide sound emphasize boss mod bigwigs dbm" },
    { type = "button", label = "ENC_RULES_SEEN", desc = "ENC_RULES_SEEN_DESC", button = "ITEMLEVEL_UPGRADES_BUTTON",
      icon = "encounters", disabled = notBars, func = function(m) m:ShowSeenAbilities() end },
    Opt.With(Opt.Background("timeline.background"), { disabled = notBars }),
    Opt.With(Opt.Border("timeline.border"), { disabled = notBars }),
    Opt.Text("timeline.name", "ENC_NAME_FONT", { max = 24, row = { disabled = notBars } }),
    Opt.Text("timeline.time", "ENC_TIME_FONT", { max = 24, row = { disabled = notBars } }),

    -- the emphasised stack, styled on its own (placed in Layout mode as "Emphasised bars")
    { type = "header", label = "ENC_BIG_BARS", icon = "textures" },
    { type = "description", text = "ENC_BIG_BARS_TEXT" },
    barRows("timeline.big", noBig, "state.danger"),

    { type = "tab", label = "ENC_TAB_BOSSES", feature = "encounterTimeline", preview = false },
    { type = "header", label = "ENC_BOSSES", icon = "boss" },
    { type = "description", text = "ENC_BOSSES_TEXT" },
    { type = "button", label = "EJW_OPEN", desc = "EJW_OPEN_DESC", button = "EJW_OPEN_BUTTON", icon = "boss",
      keywords = "journal adventure guide dungeon raid loot forever",
      func = function() local S = ns:GetModule("Skins"); if S and S.OpenJournal then S:OpenJournal() end end },
    { type = "toggle", label = "ENC_BOSS_RAIDS", desc = "ENC_BOSS_RAIDS_DESC", keywords = "raid dungeon littlewigs bigwigs",
      get = function() return pick.raid end,
      set = function(_, v) pick.raid = v and true or false; pick.inst, pick.boss, pick.spell = nil, nil, nil; rebuild() end },
    { type = "select", label = "ENC_BOSS_TIER", values = function(m) return m.JournalTiers() end,
      keywords = "expansion tier boss modules",
      get = function() return pick.tier end,
      set = function(_, v) pick.tier, pick.inst, pick.boss, pick.spell = v, nil, nil, nil; rebuild() end },
    { type = "select", label = "ENC_BOSS_INSTANCE", values = function(m) return m.JournalInstances(pick.tier, pick.raid) end,
      hidden = function() return not pick.tier end,
      get = function() return pick.inst end, set = function(_, v) pick.inst, pick.boss, pick.spell = v, nil, nil; rebuild() end },
    { type = "select", label = "ENC_BOSS_BOSS", values = function(m) return m.JournalBosses(pick.inst) end,
      hidden = function() return not pick.inst end,
      get = function() return pick.boss end, set = function(_, v) pick.boss, pick.spell = v, nil; rebuild() end },
    { type = "select", label = "ENC_BOSS_ABILITY", values = function(m) return m.BossAbilities(pick.boss) end,
      hidden = function() return not pick.boss end,
      get = function() return pick.spell end, set = function(_, v) pick.spell = v; rebuild() end },
    { type = "select", label = "ENC_BOSS_CHOICE", desc = "ENC_BOSS_CHOICE_DESC", values = CHOICES,
      hidden = function() return not pick.spell end,
      get = function(m) return m:AbilityChoice(pick.spell) end, set = function(m, v) m:SetAbilityChoice(pick.spell, v) end },
    { type = "tab", label = "ENC_TAB_WARNINGS", feature = "encounterWarnings", close = "warnings" },
    { type = "header", label = "ENC_WARNINGS", icon = "warning" },
    { type = "select", key = "warnings.display", label = "ENC_WARN_DISPLAY", desc = "ENC_WARN_DISPLAY_DESC",
      keywords = "boss alerts raid warning banner text", values = {
        { value = "phoenix", label = "ENC_DISPLAY_PHOENIX" }, { value = "blizzard", label = "ENC_DISPLAY_BLIZZARD" },
        { value = "hidden", label = "ENC_DISPLAY_HIDDEN" } } },
    { type = "select", label = "ENC_WARN_LEVEL", desc = "ENC_WARN_LEVEL_DESC", combat = true,
      get = function() return tonumber((C_CVar.GetCVar("encounterWarningsLevel"))) or 0 end,
      set = function(_, v) ns.Combat.SetCVar("encounterWarningsLevel", v) end,
      values = { { value = 0, label = "ENC_SEV_LOW" }, { value = 1, label = "ENC_SEV_MEDIUM" }, { value = 2, label = "ENC_SEV_HIGH" } } },
    cvarToggle("encounterWarningsHideIfNotTargetingPlayer", { label = "ENC_WARN_TARGETED", desc = "ENC_WARN_TARGETED_DESC",
      disabled = function(m) return m.db.warnings.display ~= "blizzard" end }),
    { type = "header", label = "ENC_BANNER", icon = "fonts" },
    { type = "toggle", key = "warnings.icon", label = "ENC_SHOW_ICON", disabled = notBanner },
    { type = "range", key = "warnings.lines", label = "ENC_WARN_LINES", desc = "ENC_WARN_LINES_DESC", min = 1, max = 5, step = 1,
      disabled = notBanner, keywords = "lines rows stack" },
    { type = "range", key = "warnings.width", label = "ENC_WARN_WIDTH", desc = "ENC_WARN_WIDTH_DESC", min = 300, max = 900,
      step = 10, disabled = notBanner, keywords = "banner width wide size" },
    { type = "toggle", key = "warnings.flash", label = "ENC_WARN_FLASH", desc = "ENC_WARN_FLASH_DESC", disabled = notBanner,
      keywords = "flash screen edge red critical bigwigs" },
    Opt.Text("warnings.text", "ENC_WARN_FONT", { max = 40, row = { disabled = notBanner } }),

    { type = "tab", label = "ENC_TAB_TIMERS", close = "timers" },
    { type = "header", label = "ENC_PULL", icon = "encounters" },
    { type = "range", key = "pull.seconds", label = "ENC_PULL_SECONDS", min = 3, max = 30, step = 1 },
    { type = "button", label = "ENC_PULL_START", desc = "ENC_PULL_START_DESC", button = "ENC_PULL_BUTTON", icon = "encounters",
      keywords = "pull timer countdown", func = function(m) m:Pull() end },
    { type = "button", label = "ENC_PULL_CANCEL", desc = "ENC_PULL_CANCEL_DESC", button = "ENC_CANCEL", icon = "close",
      func = function(m) m:Pull(0) end },
    -- pull and break bars in their own stack, styled on their own and placed in Layout mode
    { type = "header", label = "ENC_TIMER_BARS", icon = "textures" },
    { type = "toggle", key = "timeline.timerBars.move", label = "ENC_TIMER_MOVE", desc = "ENC_TIMER_MOVE_DESC",
      keywords = "pull break bars anchor stack move layout" },
    barRows("timeline.timerBars", noTimers, "accent.primary"),
    { type = "header", label = "ENC_BREAK", icon = "break" },
    { type = "range", key = "breaks.minutes", label = "ENC_BREAK_MINUTES", min = 1, max = 30, step = 1 },
    { type = "toggle", key = "breaks.sync", label = "ENC_BREAK_SYNC", desc = "ENC_BREAK_SYNC_DESC",
      keywords = "dbm bigwigs share group" },
    { type = "button", label = "ENC_BREAK_START", desc = "ENC_BREAK_START_DESC", button = "ENC_BREAK_BUTTON", icon = "break",
      keywords = "break timer", func = function(m) m:Break() end },
    { type = "button", label = "ENC_BREAK_END", desc = "ENC_BREAK_END_DESC", button = "ENC_CANCEL", icon = "close",
      func = function(m) m:Break(0) end },

    { type = "tab", label = "ENC_TAB_SOUNDS", preview = false },
    { type = "header", label = "ENC_COUNTDOWN", icon = "sound" },
    { type = "toggle", gate = true, key = "countdown.enabled", label = "ENC_VOICE", desc = "ENC_VOICE_DESC",
      keywords = "pull timer countdown voice sound" },
    { type = "select", key = "countdown.voice", label = "ENC_VOICE_PICK", values = voices, disabled = noVoice },
    { type = "range", key = "countdown.from", label = "ENC_VOICE_FROM", min = 3, max = 10, step = 1, disabled = noVoice },
    { type = "toggle", key = "countdown.pull", label = "ENC_VOICE_PULL", desc = "ENC_VOICE_PULL_DESC", disabled = noVoice },
    { type = "toggle", key = "countdown.timers", label = "ENC_VOICE_TIMERS", desc = "ENC_VOICE_TIMERS_DESC", disabled = noVoice,
      feature = "mythicplus" },
    -- (Forever has no keys: the same row names arenas and battlegrounds only)
    { type = "toggle", key = "countdown.timers", label = "ENC_VOICE_TIMERS_PVP", desc = "ENC_VOICE_TIMERS_PVP_DESC",
      disabled = noVoice, feature = "!mythicplus" },
    { type = "toggle", key = "countdown.bars", label = "ENC_VOICE_BARS", desc = "ENC_VOICE_BARS_DESC", disabled = noVoice,
      feature = "encounterTimeline", keywords = "count down ability boss voice emphasized" },
    { type = "button", label = "ENC_VOICE_TEST", desc = "ENC_VOICE_TEST_DESC", button = "MEDIA_PLAY", icon = "sound",
      func = function(m) m:TestCountdown() end },
    { type = "header", label = "ENC_WARN_SOUNDS", icon = "bell", feature = "encounterWarnings" },
    { type = "select", key = "warnings.sounds.high", label = "ENC_SEV_HIGH", values = sounds, disabled = notBanner,
      feature = "encounterWarnings" },
    { type = "select", key = "warnings.sounds.medium", label = "ENC_SEV_MEDIUM", values = sounds, disabled = notBanner,
      feature = "encounterWarnings" },
    { type = "select", key = "warnings.sounds.low", label = "ENC_SEV_LOW", values = sounds, disabled = notBanner,
      feature = "encounterWarnings" },
    { type = "button", label = "ENC_SOUND_TEST", desc = "ENC_SOUND_TEST_DESC", button = "MEDIA_PLAY", icon = "sound",
      feature = "encounterWarnings", func = function(m) m:PlayWarningSound(2) end },

    { type = "tab", label = "ENC_TAB_BIGWIGS", preview = false },
    { type = "header", label = "ENC_BIGWIGS", icon = "addon" },
    { type = "toggle", key = "bigwigs", label = "ENC_BW_STYLE", desc = "ENC_BW_STYLE_DESC", keywords = "bigwigs littlewigs bars style" },
    { type = "description", text = function() return M and M.BigWigs and M.BigWigs:StatusText() or L.ENC_BW_ABSENT end },
}))
