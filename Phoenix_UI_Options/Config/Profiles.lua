local _, ns = ...
local L = ns.L
local W, Skin = ns.Widgets, ns.Skin
local Config = ns.Config
local DB, Profiles = ns.DB, ns.Profiles

--[[ Profiles page: switch / create / rename / delete, presets, which profile each character loads, per-spec
    auto switching, export (whole profile or chosen modules) and import with a preview of what changes, as a
    new profile or merged into the active one. Rendered through the schema renderer with a module-like page
    object. ]]
local page = { key = "profiles", label = "PROFILES", desc = "PROFILES_DESC", icon = "profiles", locked = true, db = {} }
local NONE = "\0none"
local ACTION_W = 120 -- the buttons of this page: one width, so they and the boxes before them line up

-- Danger buttons need a second click within 3 s.
local function confirmButton(row, label, action, icon)
    local b = W:Button(row, label, "danger", icon, ACTION_W)
    b.onClick = function(self)
        if self.armed then
            self.armed = nil
            self:SetText(label)
            action()
        else
            self.armed = true
            self:SetText(L.CONFIRM)
            C_Timer.After(3, function()
                if self.armed then self.armed = nil; self:SetText(label) end
            end)
        end
    end
    return b
end

local function nameAndButton(row, buttonLabel, onSubmit, icon)
    local holder = CreateFrame("Frame", nil, row)
    holder:SetSize(W.CONTROL_WIDTH + 96, 28)
    local input = W:Input(holder, W.CONTROL_WIDTH - 8, L.PROFILE_NAME)
    input:SetPoint("LEFT")
    local b = W:Button(holder, buttonLabel, "secondary", icon) -- sized to its label ("Duplicate" was cut at 96 px)
    b:SetWidth(math.max(ACTION_W, b:GetWidth()))
    b:SetPoint("LEFT", input, "RIGHT", 8, 0)
    holder:SetWidth(W.CONTROL_WIDTH + b:GetWidth())
    local function submit()
        local name = strtrim(input:GetText() or "")
        if name ~= "" and onSubmit(name) then
            input:SetValue("")
            input:ClearFocus()
        else
            Config:SetStatus(L.PROFILE_NAME_INVALID, "state.danger")
        end
    end
    b.onClick = submit
    input.onChange = submit
    return holder
end

local function profileValues(includeNone, excludeActive)
    local out = {}
    if includeNone then out[1] = { value = NONE, label = L.NONE, icon = "close" } end
    for _, name in ipairs(DB:GetProfiles()) do
        if not (excludeActive and name == DB:GetProfileName()) then out[#out + 1] = { value = name, label = name, icon = "user" } end
    end
    return out
end

local deleteTarget
local exportBox, importBox, importStatus, importName, pending, exportChips, exportTitle, exportInfo
local applyChips, modeChips, detailText
local shareWhat = "look" -- what the Share tab makes: "look" | "all" | "modules"

local function moduleChips()
    local out = {}
    for _, m in ipairs(ns.moduleList) do
        if not m.hidden then out[#out + 1] = { value = m.key, label = L[m.label] or m.key, icon = m.icon } end
    end
    table.sort(out, function(a, b) return a.label < b.label end)
    return out
end

-- "Title: 4 modules, 23 settings change" with the header line (author, client, version, code)
local function previewText(payload)
    local diff, total = Profiles:Diff(payload), 0
    for _, e in ipairs(diff) do total = total + e.changes end
    local head = L.IMPORT_HEADER:format(tostring(payload.author or "?"), tostring(payload.flavor or "?"),
        tostring(payload.addon or "?"), tostring(payload.code or ""))
    return ns.Theme:Wrap(L.IMPORT_DIFF:format(tostring(payload.title or payload.name), #diff, total), "state.success") .. "\n"
        .. ns.Theme:Wrap(head, "text.muted")
end

local function show(v)
    if type(v) == "table" then return "{…}" end
    return tostring(v)
end

local I = {}

-- The chips of the modules in the string ("Label  n") and the first changed settings of the picked ones.
local function refreshImport()
    Config.RefreshPage() -- the rows about a string show once there is one
    if not pending then
        if applyChips then applyChips:SetItems({}) end
        if detailText then detailText:SetText("") end
        return
    end
    local items, picked = {}, {}
    for _, e in ipairs(Profiles:Diff(pending)) do
        items[#items + 1] = { value = e.key, label = ("%s  %d"):format(e.label, e.changes) }
        picked[e.key] = e.changes > 0 or nil
    end
    applyChips:SetItems(items)
    applyChips:SetValue(picked)
    I.details(picked)
end

function I.details(picked)
    local lines = {}
    for key in pairs(picked) do
        local list, total = Profiles:Changes(pending, key, 4)
        local m = ns.modules[key]
        lines[#lines + 1] = ns.Theme:Wrap((L[m and m.label] or key) .. (" (%d)"):format(total), "text.primary")
        for _, c in ipairs(list) do lines[#lines + 1] = ("  %s: %s > %s"):format(c.path, show(c.mine), show(c.theirs)) end
        if #lines > 14 then break end
    end
    detailText:SetText(table.concat(lines, "\n"))
end

local function clearImport()
    pending = nil
    refreshImport()
    importBox:SetValue("")
    importName:SetValue("")
    importStatus:SetText("")
end

-- A share string of what the tab is set to, with its code and title (nil and a reason: nothing is picked).
local function makeShare()
    local meta = { title = ns.ShareLink.CleanTitle(exportTitle and exportTitle:GetText()), author = UnitName("player") }
    if meta.title == "" then meta.title = DB:GetProfileName() end
    local keys
    if shareWhat == "look" then
        meta.look = Config:GetLook()
    elseif shareWhat == "modules" then
        keys = exportChips and exportChips:GetValue()
        if not keys or not next(keys) then return nil, "SHARE_PICK_FIRST" end
    end
    local text, code = Profiles:Export(keys, meta)
    return text, code, meta.title
end

local function nothingPending() return pending == nil end

local importRow -- the row Config.Import.Open jumps to
-- Somebody's profile from the share window, laid out to pick parts of it.
Config.Import = {}
function Config.Import.Open(payload)
    local pg = Config:Show("profiles")
    clearImport()
    pending = payload
    importStatus:SetText(previewText(payload))
    if type(payload.title or payload.name) == "string" then importName:SetValue(payload.title or payload.name) end
    refreshImport()
    pg:Focus(importRow)
end

local function sharedNow()
    local out = {}
    for i, o in ipairs(ns.ShareLink:Offers()) do out[i] = o.title end
    return #out > 0 and table.concat(out, "  \194\183  ") or L.SHARE_NOTHING
end

local function buildSchema()
    -- EllesmereUI-style page tabs: your profile, which one loads automatically, share
    local schema = {
        { type = "tab", label = "PROFILES_TAB_PROFILE" },
        { type = "header", label = "ACTIVE_PROFILE", icon = "profiles" },
        { type = "select", label = "PROFILE", desc = "PROFILE_DESC", values = function() return profileValues() end,
          get = function() return DB:GetProfileName() end, set = function(_, v) DB:SetProfile(v) end },
        { type = "custom", label = "PROFILE_NEW", desc = "PROFILE_NEW_DESC", build = function(row)
            return nameAndButton(row, L.CREATE, function(name)
                if not DB:NewProfile(name) then return false end
                DB:SetProfile(name)
                return true
            end, "add")
        end },
        { type = "custom", label = "PROFILE_COPY", desc = "PROFILE_COPY_DESC", build = function(row)
            return nameAndButton(row, L.DUPLICATE, function(name)
                if not DB:NewProfile(name, DB:GetProfileName()) then return false end
                DB:SetProfile(name)
                return true
            end, "duplicate")
        end },
        { type = "custom", label = "PROFILE_RENAME", desc = "PROFILE_RENAME_DESC", build = function(row)
            return nameAndButton(row, L.RENAME, function(name) return DB:RenameProfile(DB:GetProfileName(), name) end, "rename")
        end },
        { type = "custom", label = "PROFILE_RESET", desc = "PROFILE_RESET_DESC", build = function(row)
            return confirmButton(row, L.RESET, function()
                DB:ResetProfile()
                Config:SetStatus(L.PROFILE_RESET_DONE, "state.success")
            end, "reset")
        end },
        { type = "select", label = "PROFILE_DELETE", desc = "PROFILE_DELETE_DESC", values = function() return profileValues(true, true) end,
          get = function() return deleteTarget or NONE end, set = function(_, v) deleteTarget = (v ~= NONE) and v or nil end },
        { type = "custom", label = "", build = function(row)
            return confirmButton(row, L.DELETE, function()
                if deleteTarget and DB:DeleteProfile(deleteTarget) then
                    Config:SetStatus(L.PROFILE_DELETED:format(deleteTarget), "state.success")
                    deleteTarget = nil
                    ns.Events:Fire("PUI_PROFILE_CHANGED", DB:GetProfileName())
                end
            end, "delete")
        end },
    }

    schema[#schema + 1] = { type = "button", label = "PRESETS_LINK", desc = "PRESETS_LINK_DESC", button = "PRESETS_OPEN",
        icon = "presets", func = function() Config:ShowLooks() end }

    -- T2-8: modules whose settings are the same in every profile (chat, minimap, bags ... set once)
    schema[#schema + 1] = { type = "header", label = "PROFILE_SHARED", icon = "link", desc = "PROFILE_SHARED_DESC" }
    schema[#schema + 1] = { type = "custom", label = "PROFILE_SHARED_PICK", desc = "PROFILE_SHARED_PICK_DESC", fullWidth = true,
      keywords = "share link same every all profiles mirror sync global", build = function(row)
        local c = W:Chips(row, moduleChips(), true)
        local function current()
            local set = {}
            for _, m in ipairs(ns.moduleList) do if DB:IsShared(m.key) then set[m.key] = true end end
            return set
        end
        c:SetValue(current())
        c.onChange = function(_, set)
            local now, n = current(), 0
            for _, m in ipairs(ns.moduleList) do
                local want = set[m.key] and true or false
                if want ~= (now[m.key] or false) and DB:SetShared(m.key, want) then n = n + 1 end
            end
            if n > 0 then Config:SetStatus(L.PROFILE_SHARED_DONE, "state.success") end
        end
        return c
    end }

    -- T2-8: modules that keep their own settings for each specialization, inside this profile
    local _, _, class = UnitClass("player")
    local count = ns:Supports("specSelection") and class and C_SpecializationInfo.GetNumSpecializationsForClassID(class) or 0
    if count > 1 then
        schema[#schema + 1] = { type = "header", label = "SPEC_OWN", icon = "spec", desc = "SPEC_OWN_DESC" }
        schema[#schema + 1] = { type = "custom", label = "SPEC_OWN_PICK", desc = "SPEC_OWN_PICK_DESC", fullWidth = true,
          combat = true, keywords = "specialization spec talent override own separate healer tank dps", build = function(row)
            local c = W:Chips(row, moduleChips(), true)
            local function current()
                local set = {}
                for _, m in ipairs(ns.moduleList) do if DB:IsSpecOwn(m.key) then set[m.key] = true end end
                return set
            end
            c:SetValue(current())
            c.onChange = function(_, set)
                if InCombatLockdown() then c:SetValue(current()) return end
                local now = current()
                for _, m in ipairs(ns.moduleList) do
                    local want = set[m.key] and true or false
                    if want ~= (now[m.key] or false) then DB:SetSpecOwn(m.key, want) end
                end
                c:SetValue(current())
                Config:SetStatus(L.SPEC_OWN_DONE, "state.success")
            end
            return c
        end }
        schema[#schema + 1] = { type = "custom", label = "SPEC_OWN_NOW", height = 30, get = function()
            local out = {}
            for i = 1, count do
                local id, name = C_SpecializationInfo.GetSpecializationInfo(i)
                if id then out[#out + 1] = ("%s: %d"):format(name or id, DB:SpecCount(id)) end
            end
            return table.concat(out, "  ·  ")
        end, build = function(row)
            local f = CreateFrame("Frame", nil, row)
            f:SetSize(420, 20)
            f.text = W.Text(f, "small", "text.secondary", "RIGHT")
            f.text:SetPoint("RIGHT"); f.text:SetWidth(420)
            function f:SetValue(v) self.text:SetText(v) end
            return f
        end }
        schema[#schema + 1] = { type = "custom", label = "SPEC_OWN_COPY", desc = "SPEC_OWN_COPY_DESC", combat = true,
          keywords = "copy all specializations same", build = function(row)
            return confirmButton(row, L.SPEC_OWN_COPY_BUTTON, function()
                if InCombatLockdown() then return end
                DB:SpecToAll()
                Config:SetStatus(L.SPEC_OWN_COPIED, "state.success")
            end, "duplicate")
        end }
    end

    -- which profile every character of the account loads (this one switches now, the others on their next login)
    schema[#schema + 1] = { type = "tab", label = "PROFILES_TAB_AUTO" }
    local chars = DB:GetCharacters()
    if #chars > 1 then
        schema[#schema + 1] = { type = "header", label = "CHARACTERS", icon = "user", desc = "CHARACTERS_DESC" }
        for _, c in ipairs(chars) do
            schema[#schema + 1] = {
                type = "select", label = c.key, keywords = "character alt",
                desc = c.key == DB.charKey and L.CHARACTER_THIS or nil,
                values = function() return profileValues() end,
                get = function()
                    for _, x in ipairs(DB:GetCharacters()) do if x.key == c.key then return x.profile end end
                end,
                set = function(_, v) DB:SetCharacterProfile(c.key, v) end,
            }
        end
    end

    -- per-spec profiles, where this character can choose a specialization (ns.FEATURES.specSelection)
    local _, _, classID = UnitClass("player")
    local specs = ns:Supports("specSelection") and classID and C_SpecializationInfo.GetNumSpecializationsForClassID(classID) or 0
    if specs > 0 then
        schema[#schema + 1] = { type = "header", label = "SPEC_PROFILES", icon = "spec" }
        schema[#schema + 1] = { type = "toggle", label = "SPEC_PROFILES_ENABLE", desc = "SPEC_PROFILES_ENABLE_DESC",
            get = function() return DB:GetSpecProfiles().enabled end, set = function(_, v) DB:GetSpecProfiles().enabled = v end }
    end
    for spec = 1, specs do
        local _, specName = C_SpecializationInfo.GetSpecializationInfo(spec)
        schema[#schema + 1] = {
            type = "select", label = specName or ("#" .. spec),
            values = function() return profileValues(true) end,
            disabled = function() return not DB:GetSpecProfiles().enabled end,
            get = function() return DB:GetSpecProfiles()[spec] or NONE end,
            set = function(_, v) DB:GetSpecProfiles()[spec] = (v ~= NONE) and v or nil end,
        }
    end

    -- profiles per place (DB:ApplyAutoProfile), over the spec ones
    schema[#schema + 1] = { type = "header", label = "CONTEXT_PROFILES", icon = "spec" }
    schema[#schema + 1] = { type = "toggle", label = "CONTEXT_PROFILES_ENABLE", desc = "CONTEXT_PROFILES_ENABLE_DESC",
      descWithout = { feature = "arena", desc = "CONTEXT_PROFILES_ENABLE_DESC_PLAIN" },
        keywords = "conditional override instance dungeon raid arena battleground zone",
        get = function() return DB:GetContextProfiles().enabled end,
        set = function(_, v) DB:GetContextProfiles().enabled = v; DB:ApplyAutoProfile() end }
    local CTX = { world = { label = "CTX_WORLD" }, party = { label = "CTX_PARTY" }, raid = { label = "CTX_RAID" },
        arena = { label = "CTX_ARENA" }, pvp = { label = "CTX_PVP" } }
    for _, ctx in ipairs(DB.CONTEXTS) do
        schema[#schema + 1] = {
            type = "select", label = CTX[ctx].label, feature = ctx == "arena" and "arena" or nil, -- (no arenas on Forever)
            values = function() return profileValues(true) end,
            disabled = function() return not DB:GetContextProfiles().enabled end,
            get = function() return DB:GetContextProfiles()[ctx] or NONE end,
            set = function(_, v) DB:GetContextProfiles()[ctx] = (v ~= NONE) and v or nil; DB:ApplyAutoProfile() end,
        }
    end

    local rest = {
        { type = "tab", label = "PROFILES_TAB_SHARE" },
        { type = "header", label = "PROFILES_TAB_SHARE", icon = "export", desc = "SHARE_DESC" },
        { type = "custom", label = "SHARE_WHAT", desc = "SHARE_WHAT_DESC", fullWidth = true, keywords = "look theme profile partial",
          build = function(row)
            local f = CreateFrame("Frame", nil, row) -- under its text: the three words are too wide beside it in a small window
            f:SetHeight(28)
            f.natural = true
            local c = W:Segmented(f, { { value = "look", label = L.SHARE_LOOK }, { value = "all", label = L.SHARE_ALL },
                { value = "modules", label = L.SHARE_MODULES } })
            c:SetPoint("LEFT")
            c:SetValue(shareWhat)
            c.onChange = function(_, v) shareWhat = v; Config.RefreshPage() end
            f.pick = c
            return f
        end },
        { type = "custom", label = "EXPORT_MODULES", fullWidth = true,
          keywords = "share partial", hidden = function() return shareWhat ~= "modules" end, build = function(row)
            exportChips = W:Chips(row, moduleChips(), true)
            exportChips.natural = true
            return exportChips
        end },
        { type = "custom", label = "EXPORT_TITLE", desc = "EXPORT_TITLE_DESC", build = function(row)
            exportTitle = W:Input(row, W.CONTROL_WIDTH, L.EXPORT_TITLE)
            return exportTitle
        end },
        { type = "custom", label = "SHARE_CHAT", desc = "SHARE_CHAT_DESC", keywords = "chat link whisper guild party send friend",
          build = function(row)
            local b = W:Button(row, L.SHARE_CHAT_BUTTON, "primary", "link", 170)
            b.onClick = function()
                local text, code, title = makeShare()
                if not text then return Config:SetStatus(L[code], "state.danger") end
                ns.ShareLink:ToChat(ns.ShareLink:Offer(text, code, title))
                Config:SetStatus(L.SHARE_CHAT_READY, "state.success", "link")
                Config.RefreshPage()
            end
            return b
        end },
        { type = "custom", label = "SHARE_NOW", desc = "SHARE_NOW_DESC", fullWidth = true, get = sharedNow, build = function(row)
            local f = CreateFrame("Frame", nil, row)
            f:SetHeight(28)
            f.natural = true
            f.stop = W:Button(f, L.SHARE_STOP, "secondary", "close", 150)
            f.stop:SetPoint("RIGHT")
            f.stop.onClick = function()
                local list = ns.ShareLink:Offers()
                for i = #list, 1, -1 do ns.ShareLink:Withdraw(list[i].code) end
                Config.RefreshPage()
            end
            f.text = W.Text(f, "desc", "text.primary")
            f.text:SetPoint("LEFT"); f.text:SetPoint("RIGHT", f.stop, "LEFT", -12, 0)
            f.text:SetWordWrap(false)
            function f:SetValue(v)
                self.text:SetText(v)
                self.stop:SetEnabledState(#ns.ShareLink:Offers() > 0)
            end
            return f
        end },
        { type = "custom", label = "EXPORT_STRING", desc = "EXPORT_DESC", build = function(row)
            local b = W:Button(row, L.GENERATE, "secondary", "export", 140)
            b.onClick = function()
                local text, code = makeShare()
                if not text then return Config:SetStatus(L[code], "state.danger") end
                exportBox:SetValue(text)
                if exportInfo then exportInfo:SetText(L.EXPORT_INFO:format(code, #text)) end
                exportBox.edit:SetFocus()
                exportBox.edit:HighlightText()
                Config:SetStatus(L.EXPORT_READY, "state.success")
            end
            return b
        end },
        { type = "custom", label = "", fullWidth = true, height = 120, build = function(row)
            exportBox = W:TextArea(row, 600, 80)
            exportBox.edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
            exportInfo = W.Text(row, "small", "text.muted", "LEFT")
            exportInfo:SetPoint("TOPLEFT", exportBox, "BOTTOMLEFT", 0, -6)
            return exportBox
        end },
        { type = "header", label = "IMPORT", icon = "import" },
        { type = "custom", label = "IMPORT_STRING", desc = "IMPORT_DESC", fullWidth = true, height = 160, build = function(row)
            importBox = W:TextArea(row, 600, 90)
            importBox.edit:HookScript("OnTextChanged", function(_, user)
                if not user then return end
                local payload, err = Profiles:Decode(importBox:GetValue())
                if payload and payload.look then -- a look goes over yours as a whole: the window of shared links shows it
                    importBox:SetValue("")
                    return Config:ShowShare({ step = "ready", payload = payload, code = payload.code,
                        author = ns.ShareLink.CleanTitle(payload.author or "?") })
                end
                pending = payload
                if not payload then
                    importStatus:SetText(importBox:GetValue() == "" and "" or ns.Theme:Wrap(L[err], "state.danger"))
                else
                    importStatus:SetText(previewText(payload))
                    if importName:GetText() == "" and type(payload.name) == "string" then importName:SetValue(payload.name) end
                end
                refreshImport()
            end)
            return importBox
        end },
        { type = "custom", label = "IMPORT_AS", height = 84, build = function(row)
            local holder = CreateFrame("Frame", nil, row)
            holder:SetSize(W.CONTROL_WIDTH + 124, 28)
            importName = W:Input(holder, W.CONTROL_WIDTH, L.PROFILE_NAME)
            importName:SetPoint("LEFT")
            local b = W:Button(holder, L.IMPORT, "primary", "import", 116)
            b:SetPoint("LEFT", importName, "RIGHT", 8, 0)
            b.onClick = function()
                if not pending then
                    Config:SetStatus(L.IMPORT_ERR_EMPTY, "state.danger")
                    return
                end
                local name = Profiles:Import(pending, strtrim(importName:GetText() or ""))
                clearImport()
                Config:SetStatus(L.IMPORT_DONE:format(name), "state.success")
            end
            holder.button = b
            row.label:ClearAllPoints()
            row.label:SetPoint("TOPLEFT", 16, -12)
            importStatus = W.Text(row, "desc", "text.secondary")
            importStatus:SetWordWrap(true)
            importStatus:SetMaxLines(3)
            importStatus:SetJustifyV("TOP")
            importStatus:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -6)
            importStatus:SetPoint("RIGHT", row, "RIGHT", -(W.CONTROL_WIDTH + 160), 0)
            Skin:Register(importStatus, function(fs) Skin:Text(fs, "desc", "text.secondary") end)
            return holder
        end },
        { type = "custom", label = "IMPORT_PICK", hidden = nothingPending, desc = "IMPORT_PICK_DESC", fullWidth = true, height = 96,
          build = function(row)
            applyChips = W:Chips(row, {}, true)
            applyChips.onChange = function() if pending then I.details(applyChips:GetValue()) end end
            return applyChips
        end },
        { type = "custom", label = "IMPORT_CHANGES", hidden = nothingPending, fullWidth = true, height = 150, build = function(row)
            detailText = W.Text(row, "desc", "text.secondary", "LEFT")
            detailText:SetPoint("TOPLEFT", 16, -34); detailText:SetPoint("TOPRIGHT", -16, -34)
            detailText:SetJustifyV("TOP"); detailText:SetSpacing(2)
            local holder = CreateFrame("Frame", nil, row); holder:SetSize(10, 10)
            return holder
        end },
        { type = "custom", label = "IMPORT_MODE", hidden = nothingPending, desc = "IMPORT_MODE_DESC", build = function(row)
            modeChips = W:Segmented(row, { { value = "merge", label = L.IMPORT_MODE_MERGE },
                { value = "replace", label = L.IMPORT_MODE_REPLACE } })
            modeChips:SetValue("merge")
            return modeChips
        end },
        { type = "custom", label = "IMPORT_MERGE", hidden = nothingPending, desc = "IMPORT_MERGE_DESC", keywords = "partial combine",
          build = function(row)
            local b = W:Button(row, L.IMPORT_MERGE_BUTTON, "primary", "check", 140)
            b.onClick = function()
                if not pending then
                    Config:SetStatus(L.IMPORT_ERR_EMPTY, "state.danger")
                    return
                end
                local keys = applyChips and applyChips:GetValue() or nil
                if keys and not next(keys) then keys = nil end
                local n = Profiles:Apply(pending, keys, modeChips and modeChips:GetValue() or "merge")
                clearImport()
                Config:SetStatus(L.IMPORT_MERGED:format(n, DB:GetProfileName()), "state.success")
            end
            return b
        end },
    }
    for _, item in ipairs(rest) do
        schema[#schema + 1] = item
        if item.label == "IMPORT_PICK" then importRow = item end
    end
    return schema
end

-- one schema for the page and for search, so a search result focuses the very row it names
local schema
local function getSchema()
    schema = schema or buildSchema()
    return schema
end

Config:RegisterPage("profiles", function(parent)
    return Config.BuildSchemaPage(parent, page, getSchema())
end, { label = page.label, icon = page.icon, object = page, schema = getSchema })
