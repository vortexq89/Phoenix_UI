local _, ns = ...

local Opt = ns.Opt
local function unskinned(m) return not m.db.skin end
local function noFonts(m) return not m.db.fonts end
local function notCursor(m) return m.db.anchor ~= "CURSOR" and m.db.anchor ~= "CURSOR_LEFT" end
local function noCombat(m) return not m.db.hideInCombat end

-- One toggle per ID kind, under the IDs cog.
local idCog = {
    { type = "toggle", key = "idKinds.spell", label = "TOOLTIP_IDK_SPELL" },
    { type = "toggle", key = "idKinds.item", label = "TOOLTIP_IDK_ITEM" },
    { type = "toggle", key = "idKinds.unit", label = "TOOLTIP_IDK_NPC" },
    { type = "toggle", key = "idKinds.aura", label = "TOOLTIP_IDK_AURA" },
    { type = "toggle", key = "idKinds.currency", label = "TOOLTIP_IDK_CURRENCY" },
    { type = "toggle", key = "idKinds.quest", label = "TOOLTIP_IDK_QUEST" },
    { type = "toggle", key = "idKinds.achievement", label = "TOOLTIP_IDK_ACHIEVEMENT" },
    { type = "toggle", key = "idKinds.mount", label = "TOOLTIP_IDK_MOUNT" },
}

ns:RegisterOptions("Tooltip", {
    { type = "preview", kind = "tooltip" },
    { type = "tab", label = "TAB_APPEARANCE" },
    { type = "header", label = "TOOLTIP_STYLE", icon = "theme" },
    { type = "toggle", gate = true, key = "skin", label = "TOOLTIP_SKIN", desc = "TOOLTIP_SKIN_DESC", reload = true },
    Opt.With(Opt.Background("backdrop", nil, "bg.raised"), { disabled = unskinned }),
    Opt.With(Opt.Border("border", nil, "border.strong"), { disabled = unskinned }),
    { type = "toggle", key = "healthBar", label = "TOOLTIP_HEALTHBAR", desc = "TOOLTIP_HEALTHBAR_DESC",
      cog = {
          { type = "texture", key = "barTexture", label = "BAR_TEXTURE", allowDefault = true },
          { type = "range", key = "barHeight", label = "TOOLTIP_BAR_HEIGHT", min = 2, max = 12, step = 1 },
      } },
    { type = "toggle", key = "classBorder", label = "TOOLTIP_CLASS_BORDER", desc = "TOOLTIP_CLASS_BORDER_DESC" },
    { type = "toggle", key = "qualityBorder", label = "TOOLTIP_QUALITY_BORDER", desc = "TOOLTIP_QUALITY_BORDER_DESC" },
    { type = "header", label = "TOOLTIP_TEXT", icon = "fonts" },
    { type = "toggle", key = "fonts", label = "TOOLTIP_FONTS", desc = "TOOLTIP_FONTS_DESC" },
    Opt.Text("header", "TOOLTIP_HEADER_FONT", { max = 24, colorless = true, row = { disabled = noFonts } }),
    Opt.Text("body", "TOOLTIP_BODY_FONT", { max = 20, colorless = true, row = { disabled = noFonts } }),
    { type = "tab", label = "TAB_CONTENT" },
    { type = "header", label = "TOOLTIP_BEHAVIOUR", icon = "cog" },
    { type = "select", key = "anchor", label = "TOOLTIP_ANCHOR", desc = "TOOLTIP_ANCHOR_DESC", values = {
        { value = "DEFAULT", label = "TOOLTIP_ANCHOR_DEFAULT" }, { value = "CURSOR", label = "TOOLTIP_ANCHOR_CURSOR" },
        { value = "CURSOR_LEFT", label = "TOOLTIP_ANCHOR_CURSOR_LEFT" },
        { value = "CURSOR_TOP", label = "TOOLTIP_ANCHOR_CURSOR_TOP" },
        { value = "MOVER", label = "TOOLTIP_ANCHOR_MOVER" },
    }, keywords = "mouse position mover" },
    { type = "range", key = "cursorX", label = "TOOLTIP_CURSOR_X", min = 0, max = 80, step = 1, disabled = notCursor },
    { type = "range", key = "cursorY", label = "TOOLTIP_CURSOR_Y", min = -40, max = 80, step = 1, disabled = notCursor },
    { type = "range", key = "scale", label = "SCALE", min = 0.5, max = 1.6, step = 0.05, percent = true },
    { type = "toggle", key = "hideInCombat", label = "TOOLTIP_HIDE_COMBAT", desc = "TOOLTIP_HIDE_COMBAT_DESC" },
    { type = "select", key = "combatModifier", label = "TOOLTIP_COMBAT_MODIFIER", desc = "TOOLTIP_COMBAT_MODIFIER_DESC",
      disabled = noCombat, values = {
        { value = "ANY", label = "TOOLTIP_MOD_ANY" }, { value = "SHIFT", label = "TOOLTIP_MOD_SHIFT" },
        { value = "CTRL", label = "TOOLTIP_MOD_CTRL" }, { value = "ALT", label = "TOOLTIP_MOD_ALT" },
        { value = "NONE", label = "TOOLTIP_MOD_NONE" },
    } },
    { type = "select", key = "combatScope", label = "TOOLTIP_COMBAT_SCOPE", desc = "TOOLTIP_COMBAT_SCOPE_DESC",
      disabled = noCombat, values = {
        { value = "units", label = "TOOLTIP_SCOPE_UNITS" }, { value = "all", label = "TOOLTIP_SCOPE_ALL" },
    } },
    { type = "header", label = "TOOLTIP_UNITS", icon = "heart" },
    { type = "toggle", key = "classNames", label = "TOOLTIP_CLASS_NAMES", desc = "TOOLTIP_CLASS_NAMES_DESC" },
    { type = "toggle", key = "reactionNames", label = "TOOLTIP_REACTION_NAMES", desc = "TOOLTIP_REACTION_NAMES_DESC" },
    { type = "toggle", key = "guildRank", label = "TOOLTIP_GUILD_RANK", desc = "TOOLTIP_GUILD_RANK_DESC" },
    { type = "toggle", key = "realm", label = "TOOLTIP_REALM", desc = "TOOLTIP_REALM_DESC" },
    { type = "toggle", key = "hidePvP", label = "TOOLTIP_HIDE_PVP", desc = "TOOLTIP_HIDE_PVP_DESC" },
    { type = "toggle", key = "healthText", label = "TOOLTIP_HEALTH_TEXT", desc = "TOOLTIP_HEALTH_TEXT_DESC" },
    { type = "header", label = "TOOLTIP_LINES", icon = "tooltip" },
    { type = "toggle", key = "target", label = "TOOLTIP_TARGET", desc = "TOOLTIP_TARGET_DESC" },
    { type = "toggle", key = "targetedBy", label = "TOOLTIP_TARGETED", desc = "TOOLTIP_TARGETED_DESC" },
    { type = "toggle", key = "role", label = "TOOLTIP_ROLE", desc = "TOOLTIP_ROLE_DESC" },
    { type = "toggle", key = "inspect", label = "TOOLTIP_INSPECT", desc = "TOOLTIP_INSPECT_DESC",
      keywords = "item level ilvl gear score spec specialization" },
    { type = "toggle", key = "mount", label = "TOOLTIP_MOUNT", desc = "TOOLTIP_MOUNT_DESC" },
    { type = "toggle", key = "itemCount", label = "TOOLTIP_ITEM_COUNT", desc = "TOOLTIP_ITEM_COUNT_DESC",
      keywords = "bags bank warband count", descWithout = { feature = "warband", desc = "TOOLTIP_ITEM_COUNT_DESC_PLAIN" } },
    { type = "toggle", key = "itemCountAlts", label = "TOOLTIP_ITEM_COUNT_ALTS", desc = "TOOLTIP_ITEM_COUNT_ALTS_DESC",
      keywords = "alts characters account count who has", disabled = function(m) return not m.db.itemCount end },
    { type = "toggle", key = "vendorPrice", label = "TOOLTIP_VENDOR", desc = "TOOLTIP_VENDOR_DESC",
      keywords = "vendor sell price gold money" },
    { type = "toggle", key = "gathering", label = "TOOLTIP_GATHER_SHOW", desc = "TOOLTIP_GATHER_DESC",
      keywords = "herb ore mining herbalism skinning fishing node skill" },
    { type = "toggle", key = "collected", label = "TOOLTIP_COLLECT", desc = "TOOLTIP_COLLECT_DESC",
      keywords = "collected known transmog appearance toy mount pet" },
    { type = "toggle", key = "keystone", label = "TOOLTIP_KEYSTONE", desc = "TOOLTIP_KEYSTONE_DESC", feature = "mythicplus",
      keywords = "keystone mythic plus timer best dungeon" },
    { type = "button", label = "LFG_TOOLTIP", desc = "TOOLTIP_LFG_LINK_DESC", button = "AUTO_OPEN_PAGE", icon = "link",
      feature = "lfgList", keywords = "group finder premade listing tooltip",
      func = function() ns.Config:Show("GroupFinder") end },
    { type = "toggle", key = "mplusRating", label = "TOOLTIP_MPLUS", desc = "TOOLTIP_MPLUS_DESC", feature = "mythicplus",
      keywords = "mythic plus score rating io keystone" },
    { type = "toggle", key = "simLine", label = "TOOLTIP_SIM", desc = "TOOLTIP_SIM_DESC", feature = "sim",
      keywords = "simulationcraft simc dps upgrade sim" },
    -- the items shown as tiles with their icons (bag picker, or IDs and PUI-BIS: strings in the picker's text box)
    ns.Opt.SpellList({ key = "bisList", label = "TOOLTIP_BIS", desc = "TOOLTIP_BIS_DESC", items = true, rows = 2,
      keywords = "bis best in slot import list" }),
    { type = "toggle", key = "ids", label = "TOOLTIP_IDS", desc = "TOOLTIP_IDS_DESC", keywords = "spellid itemid npcid idtip",
      cog = idCog },
})
