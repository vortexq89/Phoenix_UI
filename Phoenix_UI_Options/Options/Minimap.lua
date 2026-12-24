local _, ns = ...
local L, Opt = ns.L, ns.Opt
local W = ns.Widgets

-- Buttons to keep on the minimap: every addon button Phoenix knows is a chip; a lit
-- chip stays on the minimap edge. The setting stays the comma separated names the bin already reads; a name saved
-- earlier for an addon not loaded now is kept as its own chip.
local function ignoreRow(row, m, page)
    local h = CreateFrame("Frame", nil, row)
    h:SetSize(W.CONTROL_WIDTH * 2, 30)
    h.chips = W:Chips(h, {}, true)
    h.chips:SetPoint("TOPLEFT")
    h.none = W.Text(h, "desc", "text.muted")
    h.none:SetPoint("TOPLEFT", 0, -6)
    h.none:SetText(L.MINIMAP_BIN_NONE)
    local function names()
        local list, seen = m.BinNames and m:BinNames() or {}, {}
        for _, n in ipairs(list) do seen[n:lower()] = true end
        for word in tostring(m.db.binIgnore or ""):gmatch("[^,;]+") do
            word = word:gsub("^%s+", ""):gsub("%s+$", "")
            if word ~= "" and not seen[word:lower()] then seen[word:lower()] = true; list[#list + 1] = word end
        end
        return list
    end
    function h:SetValue()
        local list, set = names(), {}
        local kept = m.ParseIgnore(m.db.binIgnore)
        local items = {}
        for i, n in ipairs(list) do
            items[i] = { value = n, label = n, tip = L.MINIMAP_BIN_IGNORE_DESC }
            if kept[n:lower()] then set[n] = true end
        end
        self.chips:SetItems(items)
        self.chips:SetValue(set)
        self.chips:SetWidth(math.max(120, (row:GetWidth() or 400) - 40))
        self.chips:Arrange()
        self.none:SetShown(#list == 0)
        self:SetHeight(#list == 0 and 24 or self.chips:GetHeight())
    end
    h.chips.onChange = function(_, set)
        local out = {}
        for _, n in ipairs(names()) do if set[n] then out[#out + 1] = n end end
        ns.Config.SetRowValue(page, m, { key = "binIgnore" }, table.concat(out, ", "))
    end
    h.SetEnabledState = function(self, on) self.chips:SetEnabledState(on) end
    h:SetValue()
    return h
end

-- Size lives in Edit Mode (EditModeMinimapSetting.Size, 50-200 %). Writing Edit Mode layouts from an
-- addon only takes effect after Edit Mode reloads them, and touching the system frame would taint it,
-- so this row reports the current size and opens Edit Mode.
local function sizeRow(row, m)
    local holder = CreateFrame("Frame", nil, row)
    holder:SetSize(W.CONTROL_WIDTH, 28)
    holder.open = W:Button(holder, L.OPEN_EDIT_MODE, "secondary", "editmode", 112)
    holder.open:SetPoint("RIGHT")
    holder.open.onClick = function() ns.EditMode:Open() end
    holder.badge = W:Badge(holder, "", "accent.primary")
    holder.badge:SetPoint("RIGHT", holder.open, "LEFT", -10, 0)
    function holder:SetValue()
        local size = m:GetEditModeSize()
        self.badge:Set(size and ("%d%%"):format(size) or "—", "accent.primary")
    end
    EventRegistry:RegisterCallback("EditMode.Exit", function() holder:SetValue() end, holder)
    return holder
end

local function round(m) return m.db.shape == "ROUND" end
local function notRect(m) return m.db.shape ~= "RECTANGLE" end
local function off(key) return function(m) return not m.db[key] end end
local RECTS = {}
for _, pct in ipairs({ 50, 60, 70, 80, 90 }) do RECTS[#RECTS + 1] = { value = pct, label = ("%d%%"):format(pct) } end

ns:RegisterOptions("Minimap", {
    { type = "tab", label = "TAB_APPEARANCE" },
    { type = "header", label = "MINIMAP_SHAPE", icon = "minimap" },
    { type = "select", key = "shape", label = "MINIMAP_SHAPE_PICK", desc = "MINIMAP_SHAPE_PICK_DESC",
      keywords = "square round circle rectangle", values = {
        { value = "ROUND", label = "MINIMAP_SHAPE_ROUND" }, { value = "SQUARE", label = "MINIMAP_SHAPE_SQUARE" },
        { value = "RECTANGLE", label = "MINIMAP_SHAPE_RECTANGLE" },
    } },
    { type = "select", key = "rectHeight", label = "MINIMAP_RECT_HEIGHT", desc = "MINIMAP_RECT_HEIGHT_DESC", values = RECTS,
      disabled = notRect, keywords = "rectangle band height crop" },
    { type = "custom", label = "MINIMAP_SIZE", desc = "MINIMAP_SIZE_DESC", get = function() return true end,
      keywords = "scale bigger smaller zoom", build = sizeRow },
    Opt.With(Opt.Border("border", "MINIMAP_BORDER", "border.black"), { disabled = round }),
    { type = "header", label = "MINIMAP_TEXTS", icon = "fonts" },
    { type = "group", label = "MINIMAP_ZONE_TEXT" },
    { type = "toggle", key = "zoneText", label = "MINIMAP_ZONE_TEXT", desc = "MINIMAP_ZONE_TEXT_DESC",
      keywords = "zone name header" },
    { type = "toggle", key = "zoneMouseover", label = "MINIMAP_ZONE_MOUSEOVER", desc = "MINIMAP_ZONE_MOUSEOVER_DESC",
      disabled = off("zoneText"), keywords = "zone hover mouseover hide" },
    Opt.Text("zone", "MINIMAP_ZONE_FONT", { max = 20, token = "accent.primary", row = { disabled = off("zoneText") } }),
    { type = "toggle", key = "zonePvP", label = "MINIMAP_ZONE_PVP", desc = "MINIMAP_ZONE_PVP_DESC",
      disabled = off("zoneText"), keywords = "sanctuary contested hostile friendly colour color" },
    { type = "group", label = "MINIMAP_CLOCK" },
    { type = "toggle", key = "clock", label = "MINIMAP_CLOCK", desc = "MINIMAP_CLOCK_DESC", keywords = "time" },
    Opt.Text("clockText", "MINIMAP_CLOCK_FONT", { max = 20, row = { disabled = off("clock") } }),
    { type = "group", label = "MINIMAP_COORDS" },
    { type = "toggle", key = "coords", label = "MINIMAP_COORDS", desc = "MINIMAP_COORDS_DESC", keywords = "coordinates position" },
    { type = "toggle", key = "coordsMouseover", label = "MINIMAP_COORDS_MOUSEOVER", desc = "MINIMAP_COORDS_MOUSEOVER_DESC",
      disabled = off("coords"), keywords = "coordinates hover mouseover hide" },
    { type = "select", key = "coordDecimals", label = "MINIMAP_COORD_DECIMALS", desc = "MINIMAP_COORD_DECIMALS_DESC",
      disabled = off("coords"), values = {
        { value = 0, label = "48  62" }, { value = 1, label = "48.2  61.7" }, { value = 2, label = "48.23  61.70" },
    } },
    Opt.Text("coordsText", "MINIMAP_COORDS_FONT", { max = 20, place = true, row = { disabled = off("coords") } }),
    { type = "header", label = "MINIMAP_INFO", icon = "fps" },
    { type = "toggle", key = "info", label = "MINIMAP_INFO_ENABLE", desc = "MINIMAP_INFO_ENABLE_DESC",
      keywords = "fps frame rate latency ms ping lag performance vault lockouts",
      descWithout = { feature = "vault", desc = "MINIMAP_INFO_ENABLE_DESC_PLAIN" } },
    { type = "select", key = "infoLatency", label = "MINIMAP_INFO_LATENCY", disabled = off("info"), values = {
        { value = "world", label = "MINIMAP_INFO_WORLD" }, { value = "home", label = "MINIMAP_INFO_HOME" },
        { value = "both", label = "MINIMAP_INFO_BOTH" }, { value = "none", label = "NONE" } } },
    { type = "range", key = "infoInterval", label = "MINIMAP_INFO_INTERVAL", min = 1, max = 5, step = 1, disabled = off("info") },
    Opt.Text("infoText", "MINIMAP_INFO_FONT", { max = 20, place = true, row = { disabled = off("info") } }),
    { type = "header", label = "MINIMAP_FADE", icon = "opacity" },
    { type = "toggle", key = "fadeCombat", label = "MINIMAP_FADE_COMBAT", desc = "MINIMAP_FADE_DESC",
      keywords = "fade hide combat opacity" },
    { type = "toggle", key = "fadeMounted", label = "MINIMAP_FADE_MOUNTED", desc = "MINIMAP_FADE_DESC",
      keywords = "fade hide mount opacity" },
    { type = "range", key = "fadeAlpha", label = "MINIMAP_FADE_ALPHA", min = 0, max = 0.9, step = 0.05, percent = true,
      disabled = function(m) return not (m.db.fadeCombat or m.db.fadeMounted) end },
    { type = "tab", label = "MINIMAP_TAB_BUTTONS" },
    { type = "header", label = "MINIMAP_BUTTONS", icon = "minimap" },
    { type = "toggle", key = "calendar", label = "MINIMAP_CALENDAR", desc = "MINIMAP_CALENDAR_DESC",
      keywords = "calendar invites events" },
    { type = "toggle", key = "tracking", label = "MINIMAP_TRACKING", desc = "MINIMAP_TRACKING_DESC",
      keywords = "tracking herbs ore" },
    { type = "toggle", key = "mail", label = "MINIMAP_MAIL", desc = "MINIMAP_MAIL_DESC",
      keywords = "mail letter" },
    { type = "toggle", key = "craftingOrder", label = "MINIMAP_CRAFTING", desc = "MINIMAP_CRAFTING_DESC",
      feature = "craftingOrders", keywords = "crafting orders profession" },
    { type = "toggle", key = "difficulty", label = "MINIMAP_DIFFICULTY", desc = "MINIMAP_DIFFICULTY_DESC",
      keywords = "instance difficulty heroic mythic badge", disabled = function(m) return m.db.difficultyText end },
    { type = "toggle", key = "difficultyText", label = "MINIMAP_DIFF_TEXT", desc = "MINIMAP_DIFF_TEXT_DESC",
      descWithout = { feature = "mythicplus", desc = "MINIMAP_DIFF_TEXT_DESC_PLAIN" },
      keywords = "instance difficulty text heroic mythic keystone level" },
    Opt.Text("difficultyFont", "MINIMAP_DIFF_FONT", { max = 20, place = true, row = { disabled = off("difficultyText") } }),
    { type = "toggle", key = "vaultButton", label = "MINIMAP_VAULT", desc = "MINIMAP_VAULT_DESC", feature = "vault",
      keywords = "great vault weekly chest rewards" },
    { feature = "landingPage", type = "toggle", key = "expansion", label = "MINIMAP_EXPANSION", desc = "MINIMAP_EXPANSION_DESC",
      keywords = "expansion landing page housing renown" },
    { type = "toggle", key = "compartment", label = "MINIMAP_COMPARTMENT", desc = "MINIMAP_COMPARTMENT_DESC",
      keywords = "addon compartment list" },
    { type = "header", label = "MINIMAP_CLICKS", icon = "cog" },
    { type = "toggle", key = "rightTracking", label = "MINIMAP_RIGHT_TRACKING", desc = "MINIMAP_RIGHT_TRACKING_DESC",
      keywords = "right click tracking menu herbs ore" },
    { type = "toggle", key = "middleCalendar", label = "MINIMAP_MIDDLE_CALENDAR", desc = "MINIMAP_MIDDLE_CALENDAR_DESC",
      keywords = "middle click calendar" },
    { type = "toggle", key = "clockTip", label = "MINIMAP_CLOCK_TIP", desc = "MINIMAP_CLOCK_TIP_DESC",
      keywords = "clock tooltip lockouts vault saved instances",
      descWithout = { feature = "vault", desc = "MINIMAP_CLOCK_TIP_DESC_PLAIN" } },
    { type = "header", label = "MINIMAP_ZOOM", icon = "search" },
    { type = "toggle", key = "wheelZoom", label = "MINIMAP_WHEEL", desc = "MINIMAP_WHEEL_DESC", keywords = "mouse wheel scroll zoom" },
    { type = "toggle", key = "zoomButtons", label = "MINIMAP_ZOOM_BUTTONS", desc = "MINIMAP_ZOOM_BUTTONS_DESC",
      keywords = "plus minus zoom" },
    { type = "range", key = "autoZoom", label = "MINIMAP_AUTO_ZOOM", desc = "MINIMAP_AUTO_ZOOM_DESC", min = 0, max = 60, step = 5,
      keywords = "zoom out reset seconds" },
    { type = "header", label = "MINIMAP_BIN", icon = "bin" },
    { type = "toggle", key = "bin", label = "MINIMAP_BIN_ENABLE", desc = "MINIMAP_BIN_DESC", reload = true,
      keywords = "addon buttons libdbicon collect hide clutter" },
    { type = "range", key = "binColumns", label = "MINIMAP_BIN_COLUMNS", desc = "MINIMAP_BIN_COLUMNS_DESC", min = 1, max = 8, step = 1,
      disabled = off("bin") },
    { type = "range", key = "binSize", label = "MINIMAP_BIN_SIZE", desc = "MINIMAP_BIN_SIZE_DESC", min = 18, max = 40, step = 1,
      disabled = off("bin") },
    { type = "custom", key = "binIgnore", label = "MINIMAP_BIN_IGNORE", desc = "MINIMAP_BIN_IGNORE_DESC", disabled = off("bin"),
      fullWidth = true, resettable = true, build = ignoreRow, keywords = "exclude keep on minimap" },
    { type = "select", key = "binMode", label = "MINIMAP_BIN_MODE", desc = "MINIMAP_BIN_MODE_DESC",
      values = { { value = "flyout", label = "MINIMAP_BIN_FLYOUT" }, { value = "bar", label = "MINIMAP_BIN_BAR" } },
      disabled = function(m) return not m.db.bin end },
    { type = "toggle", key = "binMouseover", label = "MINIMAP_BIN_MOUSEOVER", desc = "MINIMAP_BIN_MOUSEOVER_DESC",
      disabled = off("bin") },
    { type = "button", label = "MINIMAP_BIN_OPEN", desc = "MINIMAP_BIN_OPEN_DESC", button = "MINIMAP_BIN_SHOW", icon = "bin",
      disabled = function(m) return not (m.db.bin and m:BinCount() > 0) end,
      func = function(m) m:OpenBin() end },
    { type = "header", label = "MINIMAP_EXTRAS", icon = "maps" },
    { type = "toggle", key = "pingNames", label = "MINIMAP_PING_NAMES", desc = "MINIMAP_PING_NAMES_DESC", keywords = "ping who" },
    { type = "toggle", key = "worldMapCoords", label = "MINIMAP_MAP_COORDS", desc = "MINIMAP_MAP_COORDS_DESC",
      feature = "worldMapCoords", keywords = "world map cursor coordinates" },
    { type = "range", key = "worldMapScale", label = "MINIMAP_MAP_SCALE", desc = "MINIMAP_MAP_SCALE_DESC", min = 0.5, max = 1.5,
      step = 0.05, percent = true, feature = "worldMapCoords", keywords = "world map scale size smaller bigger" },
    { type = "toggle", key = "zoneLevels", label = "MINIMAP_ZONE_LEVELS", desc = "MINIMAP_ZONE_LEVELS_DESC",
      keywords = "zone level range continent world map leveling" },
    { type = "toggle", key = "mapReveal", label = "MINIMAP_REVEAL", desc = "MINIMAP_REVEAL_DESC", feature = "mapReveal",
      keywords = "reveal unexplored fog world map explore" },
    { type = "toggle", key = "revealTint", label = "MINIMAP_REVEAL_TINT", desc = "MINIMAP_REVEAL_TINT_DESC", feature = "mapReveal",
      keywords = "tint colour unexplored", disabled = function(m) return not m.db.mapReveal end },
    { type = "range", key = "revealAlpha", label = "MINIMAP_REVEAL_ALPHA", min = 0.2, max = 1, step = 0.05, percent = true,
      feature = "mapReveal", keywords = "opacity unexplored", disabled = function(m) return not m.db.mapReveal end },
})
