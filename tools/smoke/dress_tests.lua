-- Tests of Phoenix's look on the game's own windows (Phoenix_UI_Skins: Art, Dress, Controls, Kit and the files of single windows).
-- The stand-ins here keep what is set on them and have nothing but what a test gives them, as the game's frames do. The real
-- windows go through the same checks in tools/windows.py --check, where the game's files are at hand.
return function(T)
    local env, ns, try, Geo = T.env, T.ns, T.try, T.Geo
    local S, Skin, Theme = ns.modules.Skins, ns.Skin, ns.Theme
    local KEYS = { titleStyle = S.db.titleStyle }

    ---------------------------------------------------------------- stand-ins
    local regionsOf, kidsOf = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
    local function nothing() end
    local function real(self, k) -- (what it does not have is nil: a stub that answers to every name would hide a wrong one)
        if type(k) ~= "string" then return nil end
        local own = T.regions[self] and T.regionMethods[k] or T.frameMethods[k]
        if own then return own end
        return k:find("^%u%l+%u") and (k:find("^Set") or k:find("^Clear") or k:find("^Enable") or k:find("^Unregister")) and nothing or nil
    end
    -- two calls for one property; what is set is what is read
    local function property(o, set, get, ...)
        local v = { ... }
        rawset(o, set, function(_, ...) v = { ... } end)
        rawset(o, get, function() return unpack(v) end)
    end
    local function region(owner, kind, key)
        local r = T.newRegion()
        rawset(r, "__real", real); Geo.Adopt(r, owner)
        rawset(r, "GetObjectType", function() return kind end); rawset(r, "GetParent", function() return owner end)
        rawset(r, "SetShown", function(_, on) rawset(r, "__shown", on and true or false) end)
        rawset(r, "Show", function(self) self:SetShown(true) end); rawset(r, "Hide", function(self) self:SetShown(false) end)
        rawset(r, "IsShown", function() return rawget(r, "__shown") ~= false end)
        table.insert(regionsOf[owner], r)
        if key then rawset(owner, key, r) end
        return r
    end
    local function picture(owner, key, art) -- (its alpha is the fourth of its colour, as in the game)
        local r = region(owner, "Texture", key)
        local c, grey = { 1, 1, 1, 1 }, false
        rawset(r, "SetVertexColor", function(_, x, y, z, a) c = { x, y, z, a or 1 } end); rawset(r, "GetVertexColor", function() return unpack(c) end)
        rawset(r, "SetAlpha", function(_, a) c[4] = a end); rawset(r, "GetAlpha", function() return c[4] end)
        rawset(r, "SetDesaturated", function(_, on) grey = on and true or false end); rawset(r, "IsDesaturated", function() return grey end)
        local atlas, file -- ("Interface\\…": a file, of which the texture tells the ID alone)
        rawset(r, "SetAtlas", function(_, a) atlas, file = a, nil end); rawset(r, "GetAtlas", function() return atlas end)
        rawset(r, "SetTexture", function(_, f) atlas, file = nil, type(f) == "string" and env.GetFileIDFromPath(f) or f end)
        rawset(r, "GetTexture", function() return file end); rawset(r, "GetTextureFileID", function() return file end)
        if art:find("^Interface") then r:SetTexture(art) else r:SetAtlas(art) end
        return r
    end
    local function words(owner, key, r, g, b)
        local fs = region(owner, "FontString", key)
        property(fs, "SetTextColor", "GetTextColor", r or 1, g or 1, b or 1, 1)
        property(fs, "SetFont", "GetFont", "Fonts\\FRIZQT__.TTF", 12, ""); property(fs, "SetFontObject", "GetFontObject")
        property(fs, "SetJustifyH", "GetJustifyH", "CENTER")
        return fs
    end
    local function their(kind, parent, key)
        local f = T.CreateFrame(kind, nil, parent or env.UIParent)
        rawset(f, "__real", real); regionsOf[f], kidsOf[f] = {}, {}
        if kidsOf[parent or 0] then table.insert(kidsOf[parent], f) end
        if key then rawset(parent, key, f) end
        rawset(f, "GetObjectType", function() return kind end); rawset(f, "GetName", nothing)
        rawset(f, "GetRegions", function() return unpack(regionsOf[f]) end); rawset(f, "GetChildren", function() return unpack(kidsOf[f]) end)
        rawset(f, "GetParent", function() return Geo.parent[f] end)
        rawset(f, "IsVisible", function() return f:IsShown() end); rawset(f, "IsEnabled", function() return true end)
        rawset(f, "GetFrameStrata", function() return "MEDIUM" end)
        property(f, "SetFrameLevel", "GetFrameLevel", 1); property(f, "SetAlpha", "GetAlpha", 1)
        for _, state in ipairs(kind:find("Button") and { "Normal", "Pushed", "Highlight", "Disabled", "Checked" } or {}) do
            property(f, "Set" .. state .. "Texture", "Get" .. state .. "Texture")
        end
        if kind:find("Button") then rawset(f, "GetFontString", nothing); rawset(f, "GetNormalFontObject", nothing) end
        return f
    end
    -- what Phoenix put into (or, for a frame that sizes itself, beside) one of theirs
    local function ours(f, n)
        local list = {}
        for _, c in ipairs(T.frames) do if Geo.parent[c] == f and rawget(c, "isPhoenix") then list[#list + 1] = c end end
        return n and list[n] or list
    end
    local function near(a, b) return math.abs((a or 0) - (b or 0)) < 0.004 end
    local function wears(r, token)
        local x, y, z = r:GetVertexColor()
        local tx, ty, tz = Theme:Color(token)
        return near(x, tx) and near(y, ty) and near(z, tz)
    end
    local function phoenixLook(fn)
        KEYS.titleStyle, S.db.titleStyle = S.db.titleStyle, "phoenix"
        local ok, e = pcall(fn)
        S.db.titleStyle = KEYS.titleStyle
        if not ok then error(e, 0) end
    end
    local function test(name, fn) try("dressing: " .. name, function() phoenixLook(fn) end) end

    ---------------------------------------------------------------- art by its name
    test("what a picture is, by the name of its art", function()
        for name, kind in pairs({
            ["ui-frame-metal-cornertopleft"] = "old", ["spellbook-item-iconframe"] = "old", ["interface\\guildframe\\guildframe"] = "old",
            ["gold-divide"] = "gilt", ["interface\\buttons\\ui-listbox-highlight2"] = "light", ["ui-lfg-roleicon-tank"] = "medal",
            ["ui-lfg-roleicon-healer-disabled"] = "medal",
        }) do assert(S.ArtKind(name) == kind, ("%s: %s, not %s"):format(name, tostring(S.ArtKind(name)), kind)) end
        for _, name in ipairs({ "ui-lfg-roleicon-incentive", "transmog-icon-add", "quest-campaign-available", "interface\\icons\\inv_misc_note_01",
            "groupfinder-button-dungeons", "interface\\guildframe\\guildframe-emblem" }) do
            assert(S.ArtKind(name) == nil, name .. " means something and is " .. tostring(S.ArtKind(name)))
        end
        assert(S.ArtKind(nil) == nil and not S.IsOldArt(nil), "a colour without a picture is no art")
        assert(S.IsPageArt("ui-achievement-parchment") and not S.IsPageArt("ui-frame-metal-edgetop"), "the paper of dark words")
        assert(S.WordIn("a-b-c", { "b-" }) == "b-" and S.WordIn("a-b", { "a$" }) == nil and S.WordIn("a-b", { "-b$" }) == "-b$", "words in a name")
    end)

    test("a text without a font, and a window that fails, stop nobody (24 Dec, Retail)", function()
        local w = their("Frame")
        local empty, after = words(w), words(w, nil, 1, 0.82, 0)
        rawset(empty, "GetFont", function() return nil, 0, "" end)
        rawset(empty, "SetFont", function(_, _, size) if (size or 0) <= 0 then error("Invalid font height") end end)
        S.Dress(w)
        assert(after:GetTextColor() ~= 1 or select(3, after:GetTextColor()) ~= 0, "the texts after it were left as they are")
        S.Undress(w)
        -- a window the game keeps for itself (buying something): any question to it is an error
        local closed = setmetatable({ IsForbidden = function() return true end },
            { __index = function(_, k) return function() error("forbidden: " .. k) end end })
        S.SkinWindow(closed)
        rawset(env, "PhoenixTestClosed", closed); ns.WindowDrag:Hook("PhoenixTestClosed"); rawset(env, "PhoenixTestClosed", nil)
        -- one of the module's parts breaks while it starts: the ones after it still run, and the module stays on
        local parts, ran, handler = S.PARTS, false, ns.ErrorHandler
        S.PARTS = { "TestBreaks", "TestRuns" }
        S.TestBreaks, S.TestRuns = function() error("on purpose") end, function() ran = true end
        ns.ErrorHandler = function() end
        local ok = pcall(S.OnEnable, S)
        ns.ErrorHandler, S.PARTS, S.TestBreaks, S.TestRuns = handler, parts, nil, nil
        assert(ok and ran, "one broken part took the rest with it")
    end)

    test("pictures fade, change colour and come back", function()
        local w = their("Frame")
        local metal, ring = picture(w, nil, "UI-Frame-Metal-EdgeTop"), picture(w, nil, "gold-divide")
        local light, icon = picture(w, nil, "Interface\\Buttons\\UI-Listbox-Highlight2"), picture(w, nil, "Quest-Campaign-Available")
        local stone, note = picture(w, nil, "Interface\\FrameGeneral\\UI-Background-Rock"), picture(w, nil, "Interface\\Icons\\INV_Misc_Note_01")
        ring:SetVertexColor(0.9, 0.8, 0.7, 0.5); light:SetVertexColor(0.11, 0.33, 0.48)
        S.Dress(w)
        assert(metal:GetAlpha() == 0, "the metal is still in sight")
        metal:SetAlpha(1); assert(metal:GetAlpha() == 0, "the game brought its metal back")
        assert(ring:IsDesaturated() and wears(ring, "text.secondary") and ring:GetAlpha() == 0.5, "gold did not turn grey in its own strength")
        assert(light:IsDesaturated() and wears(light, "accent.primary"), "the light on a row has no accent")
        assert(not icon:IsDesaturated() and icon:GetAlpha() == 1 and near((icon:GetVertexColor()), 1), "a picture that means something changed")
        assert(stone:GetAlpha() == 0 and note:GetAlpha() == 1, "a file is not known by its ID")
        metal:SetAtlas("Quest-Campaign-Available"); S.Dress(w)
        assert(metal:GetAlpha() == 1, "a picture that got other art is still hidden")
        metal:SetAtlas("UI-Frame-Metal-EdgeTop"); S.Dress(w)
        ns.Config:ApplyPreset("moonlight"); assert(wears(light, "accent.primary"), "the light keeps the accent of another theme")
        ns.Config:UndoPreset(); assert(wears(light, "accent.primary"), "the light keeps the accent of another theme")
        S.Undress(w)
        assert(metal:GetAlpha() == 1 and ring:GetAlpha() == 0.5 and not ring:IsDesaturated() and near((ring:GetVertexColor()), 0.9), "gold or metal not given back")
        assert(not light:IsDesaturated() and near((light:GetVertexColor()), 0.11), "the light on a row not given back")
        metal:SetAlpha(0.4); assert(metal:GetAlpha() == 0.4, "still held after the look went")
    end)

    test("a game that does not know our files says so in the report", function()
        local lost, all = S.LostFiles()
        assert(lost == 0 and all > 250, "the list of files is not read")
        local ids, was = env.GetFileIDFromPath, env.PhoenixUIDevDB
        env.GetFileIDFromPath = function() return 0 end
        local issues, said = ns.DevDiag:Audit("test").issues, false
        env.GetFileIDFromPath = ids; S.LostFiles(); env.PhoenixUIDevDB = was
        for _, i in ipairs(issues) do said = said or i.kind == "skin-files" end
        assert(said, "307 files without an ID, and not a word")
    end)

    ---------------------------------------------------------------- controls
    local function button(parent, state, art)
        local b = their("Button", parent)
        if state then b["Set" .. state .. "Texture"](b, picture(b, nil, art)) end
        return b
    end
    -- one of every kind, by its parts
    local MADE = {
        button = function(p) local b = their("Button", p); picture(b, "Left", "UI-Panel-Button-Up-Left") return b end,
        check = function(p) return button(p, "Normal", "checkbox-minimal") end,
        radio = function(p) return button(p, "Normal", "Interface\\Buttons\\UI-RadioButton") end,
        expand = function(p) return button(p, "Normal", "Interface\\Buttons\\UI-PlusButton-Up") end,
        item = function(p) return button(p, "Normal", "Interface\\Buttons\\UI-Quickslot2") end,
        up = function(p) return button(p, "Normal", "Interface\\MainMenuBar\\UI-MainMenu-ScrollUpButton-Up") end,
        dropdown = function(p) local b = their("Button", p); picture(b, "Background", "common-dropdown-c-button") return b end,
        fold = function(p) local b = their("Button", p); picture(b, "CollapseIcon", "common-button-list-collapse-minus"); picture(b, "ExpandIcon", "common-button-list-collapse-plus") return b end,
        treecard = function(p) local b = their("Button", p); picture(b, "Background", "legacy-tree-frame-card"); picture(b, "SelectedGlow", "legacy-tree-frame-card-glow"):Hide() return b end,
        banner = function(p) local b = their("Button", p); picture(b, "Cover", "groupfinder-button-cover"); picture(b, "Icon", "groupfinder-button-raids"); picture(b, "SelectedTexture", "groupfinder-button-select"):Hide() return b end,
        reward = function(p) local f = their("Frame", p); picture(f, "RewardCardBG", "ui-journeys-reward-card") return f end,
        rankbar = function(p) local f = their("Frame", p); picture(f, "BGMiddle", "x"); picture(f, "capLeft", "x") return f end,
        textbox = function(p) local f = their("Frame", p); picture(f, "TopLeftTex", "common-input-border-tl"); picture(f, "MiddleTex", "common-input-border-m") return f end,
        meter = function(p) local f = their("StatusBar", p); picture(f, nil, "UI-Character-ReputationBar") return f end,
        slider = function(p)
            local f = their("Slider", p); local thumb = picture(f, nil, "Minimal_SliderBar_Button")
            rawset(f, "GetOrientation", function() return "HORIZONTAL" end); rawset(f, "GetThumbTexture", function() return thumb end)
            picture(f, "Left", "Minimal_SliderBar_Left") return f
        end,
        inset = function(p) local f = their("Frame", p); their("Frame", f, "NineSlice"); picture(f, "Bg", "UI-Background-Marble") return f end,
        dialog = function(p) local f = their("Frame", p); picture(f, "TopLeftCorner", "UI-Frame-DiamondMetal-CornerTopLeft") return f end,
    }
    test("every control is known by its parts, wears our plate and takes it off", function()
        for kind, make in pairs(MADE) do
            local w = their("Frame")
            local c = make(w)
            assert(S.ControlOf(c) == kind, ("%s is taken for %s"):format(kind, tostring(S.ControlOf(c))))
            S.Dress(w)
            local plate = ours(c, 1)
            assert(plate and plate:IsShown(), kind .. ": no plate of ours")
            for _, r in ipairs(regionsOf[c]) do assert(not S.IsOldArt(S.D.artName(r)) or r:GetAlpha() == 0, kind .. ": the game's plate is still there") end
            S.Undress(w)
            assert(not plate:IsShown(), kind .. ": our plate stays")
            for _, r in ipairs(regionsOf[c]) do assert(r:GetAlpha() == 1, kind .. ": the game's art is not given back") end
            S.Dress(w)
            assert(#ours(c) == #ours(c) and ours(c, 1) == plate and plate:IsShown(), kind .. ": dressed again, it made a second plate")
            S.Undress(w)
        end
        assert(S.ControlOf(their("Frame")) == nil and S.ControlOf(their("Button")) == nil, "a frame without parts is no control")
        local map = their("Button"); picture(map, "Border", "Interface\\Minimap\\MiniMap-TrackingBorder"); picture(map, "Icon", "x")
        assert(S.ControlOf(map) == "round", "a round button")
    end)

    test("signs follow what the game shows", function()
        local w = their("Frame")
        local seen, apply = {}, ns.Icons.Apply
        ns.Icons.Apply = function(self, tex, name, ...) seen[tex] = name; return apply(self, tex, name, ...) end
        local two, plus = MADE.fold(w), MADE.expand(w)
        S.Dress(w)
        local a, b = ours(two, 1).icon, ours(plus, 1).icon
        assert(seen[a] == "chevron-down" and seen[b] == "chevron-right", "an open heading points down, a shut line to the right")
        two.CollapseIcon:Hide(); assert(seen[a] == "chevron-right", "a heading that was shut still points down")
        two.CollapseIcon:Show(); assert(seen[a] == "chevron-down", "a heading that was opened still points right")
        local minus = picture(plus, nil, "Interface\\Buttons\\UI-MinusButton-Up")
        plus:SetNormalTexture(minus)
        assert(seen[b] == "chevron-down" and minus:GetAlpha() == 0, "the minus of an open line is not ours")
        ns.Icons.Apply = apply
        S.Undress(w)
    end)

    test("the picked one is marked in the accent", function()
        local w = their("Frame")
        local card, tree = MADE.banner(w), MADE.treecard(w)
        local lines, border, panel = {}, Skin.Border, Skin.Panel
        Skin.Border = function(self, f, token, ...) lines[f] = token; return border(self, f, token, ...) end
        Skin.Panel = function(self, f, style, opts, ...) lines[f] = opts and opts.border; return panel(self, f, style, opts, ...) end
        S.Dress(w)
        local a, b = ours(card, 1), ours(tree, 1)
        assert(lines[a] ~= "accent.primary" and not a.bar:IsShown(), "a category is marked before one is picked")
        card.SelectedTexture:Show(); tree.SelectedGlow:Show()
        assert(lines[a] == "accent.primary" and a.bar:IsShown() and lines[b] == "accent.primary", "the picked one has no accent")
        card.SelectedTexture:Hide(); tree.SelectedGlow:Hide()
        assert(lines[a] ~= "accent.primary" and lines[b] ~= "accent.primary", "the accent stays on what is no longer picked")
        Skin.Border, Skin.Panel = border, panel
        S.Undress(w)
    end)

    test("the main button of a window keeps its accent", function()
        local w = their("Frame")
        local main, other = MADE.button(w), MADE.button(w)
        S.SkinPopupButton(main, "primary", true)
        S.Dress(w)
        assert(ours(main, 1).variant == "primary", "the walk over the window made the main button a plain one")
        assert(ours(other, 1).variant == "secondary" and S.HasButtonFace(other), "a button has no face")
        S.Undress(w)
        assert(not S.HasButtonFace(other), "the plain button keeps its face")
        assert(S.HasButtonFace(main), "the walk took a face it did not put on")
        S.SkinPopupButton(main, nil, false); assert(not S.HasButtonFace(main) and main.Left:GetAlpha() == 1, "the main button is not given back")
    end)

    ---------------------------------------------------------------- where ours lives
    -- (the game's layout code reads a mark on the children of a frame that sizes itself: ours there would taint it)
    test("nothing of ours in a frame that sizes itself", function()
        local up = their("Frame"); local f = their("Frame", up)
        rawset(f, "IgnoreLayoutIndex", function() return true end)
        assert(S.D.host(up) == up, "a frame of a fixed size holds ours itself")
        local host = S.D.host(f)
        assert(host ~= f and Geo.parent[host] == up and S.D.host(f) == host and host:IsShown(), "no place beside the frame")
        S.KitCard(f, true, "sunken"); S.KitRow(f, true); S.KitPlate(f, true, "sunken", nothing)
        assert(#ours(f) == 0 and #ours(host) == 3, "a frame of ours in one that sizes itself")
        for _, c in ipairs(ours(host)) do assert(rawget(c, "ignoreInLayout") == nil, "a mark the game's layout code reads") end
        T.scripts[f].OnHide(f); assert(not host:IsShown(), "ours stays when the frame goes")
        T.scripts[f].OnShow(f); assert(host:IsShown(), "ours does not come back with the frame")
        S.KitCard(f, false); S.KitRow(f, false); S.KitPlate(f, false)
    end)

    -- Frames of one window may share a level: the sublevels keep page < card < row < control < main button.
    test("the order on one frame level", function()
        local made, at, create = {}, {}, T.frameMethods.CreateTexture -- [frame] = its lowest sublevel, and all of them
        T.frameMethods.CreateTexture = function(self, name, layer, tmpl, sub)
            if layer == "BACKGROUND" then
                made[self], at[self] = math.min(made[self] or 8, sub or 0), at[self] or {}
                at[self][sub or 0] = true
            end
            return create(self, name, layer, tmpl, sub)
        end
        local w = their("Frame"); local card, row, box = their("Frame", w), their("Button", w), MADE.check(w)
        local main = MADE.button(w)
        rawset(row, "CreateTexture", T.frameMethods.CreateTexture)
        S.Shell(w, true, true); S.KitCard(card, true, "sunken"); S.KitRow(row, true); S.SkinPopupButton(main, "primary", true); S.Dress(w)
        local page = made[ours(w, 1)]
        local order = { page, made[ours(card, 1)], made[row], made[ours(box, 1)], made[ours(main, 1)] }
        for i = 2, #order do assert(order[i] > order[i - 1], "drawn in the wrong order: " .. table.concat(order, " ")) end
        assert(page == -8 and not at[ours(w, 1)][0], "the page is not the lowest: " .. tostring(page))
        -- a window with a wash over the whole screen on its own level (sublevel -1): the page goes over that
        local hero = their("Frame"); rawset(hero, "GetName", function() return "HeroTalentsSelectionDialog" end)
        S.Shell(hero, true, true)
        assert(at[ours(hero, 1)][0], "the page is under the wash")
        T.frameMethods.CreateTexture = create
        S.Shell(hero, false); S.Undress(w); S.Shell(w, false); S.KitCard(card, false); S.KitRow(row, false); S.SkinPopupButton(main, nil, false)
    end)

    ---------------------------------------------------------------- parts of a window
    test("a title without a name is found", function()
        local w = their("Frame")
        local own = words(their("Frame", w, "TitleContainer"), "TitleText")
        local written, below = words(w), words(w)
        written:SetPoint("TOP", w, "TOP", 0, -5); below:SetPoint("TOP", w, "TOP", 0, -40)
        for _, fs in ipairs({ written, below }) do
            rawset(fs, "GetPoint", function() local q = Geo.points[fs][1]; return q.p, q.rel, q.rp, q.x, q.y end)
        end
        S.SkinWindow(w, false)
        local function size(fs) return (select(2, fs:GetFont())) end
        assert(size(written) == 14 and size(below) == 12, "the title is not written like one")
        assert(size(own) == 12, "the empty title was taken for it")
        S.UnskinWindow(w)
        assert(size(written) == 12, "the title is not given back")
    end)

    test("the open page of a list stands out", function()
        local on = true
        local row = their("Button"); picture(row, "Texture", "Options_List_Active"); words(row, "Label")
        S.KitPage(row, true, function() return on end)
        local r = row.Label:GetTextColor(); local lit = Theme:Color("text.primary")
        assert(row.Texture:GetAlpha() == 0 and near(r, lit), "the open page is not lit")
        row.Texture:SetAtlas("Options_List_Hover"); S.KitPage(row, true, function() return on end)
        assert(near((row.Label:GetTextColor()), (Theme:Color("text.secondary"))), "a page that is not open is lit")
        on = false; S.KitPage(row, false, function() return on end)
        assert(row.Texture:GetAlpha() == 1, "the game's bar is not given back")
    end)

    ---------------------------------------------------------------- single windows
    test("mail: rows follow the page of the inbox", function()
        local mail, inbox = env.MailFrame, env.InboxFrame
        env.MailFrame, env.InboxFrame = their("Frame"), their("Frame")
        rawset(env.InboxFrame, "Update", nothing)
        S:SetupMail()
        local painted, paint = 0, S.SkinMail
        S.SkinMail = function() painted = painted + 1 end
        env.InboxFrame:Update()
        S.SkinMail, env.MailFrame, env.InboxFrame = paint, mail, inbox
        assert(painted == 1, "a page was turned and the rows kept the marks of the one before")
    end)

    if ns.FEATURES == nil or ns.flavor ~= "forever" then
        test("housing: tasks are rows, the preview stands on a card", function()
            local hd = their("Frame"); local at = hd
            for _, k in ipairs({ "HouseInfoContent", "ContentFrame", "InitiativesFrame", "InitiativeSetFrame", "InitiativeTasks", "TaskList" }) do at = their("Frame", at, k) end
            local task = their("Button", at)
            rawset(at, "ForEachFrame", function(_, fn) fn(task) end); rawset(at, "Update", nothing)
            local preview = their("Frame", their("Frame", hd, "CatalogContent"), "PreviewFrame")
            local was = env.HousingDashboardFrame
            env.HousingDashboardFrame = hd
            S:SkinHousing()
            assert(ours(task, 1) and ours(task, 1):IsShown() and ours(preview, 1):IsShown(), "no rows or no card")
            assert(#ours(hd.HouseInfoContent) == 0, "a card covers the whole page")
            S.db.housing = false; S:SkinHousing(); S.db.housing = true
            assert(not ours(task, 1):IsShown() and not ours(preview, 1):IsShown(), "not given back")
            env.HousingDashboardFrame = was
        end)
    else
        test("forever: groups are rows, their headings are not", function()
            local names, was = { "LFGParentFrame", "LFGBrowseFrame", "LFGWhoListFrame", "LFGListingFrame" }, {}
            for _, n in ipairs(names) do was[n] = rawget(env, n); env[n] = their("Frame") end
            local browse = env.LFGBrowseFrame
            local group, head = their("Button", browse), their("Button", browse)
            picture(group, "ResultBG", "groupfinder-highlightbar-blue"); words(head, "CategoryLabel")
            for _, n in ipairs({ "LFGBrowseFrame", "LFGWhoListFrame" }) do
                local box = their("Frame", env[n], "ScrollBox")
                rawset(box, "ForEachFrame", function(_, fn) if n == "LFGBrowseFrame" then fn(group); fn(head) end end); rawset(box, "Update", nothing)
            end
            local invite, post = MADE.button(browse), MADE.button(env.LFGListingFrame)
            rawset(browse, "GroupInviteButton", invite); rawset(env.LFGListingFrame, "PostButton", post)
            S:VanillaFinder(true)
            assert(ours(group, 1):IsShown() and group.ResultBG:GetAlpha() == 0 and #ours(head) == 0, "a group is no row, or its heading is one")
            assert(ours(invite, 1).variant == "primary" and ours(post, 1).variant == "primary", "the main buttons have no accent")
            S:VanillaFinder(false)
            assert(not S.HasButtonFace(invite) and not S.HasButtonFace(post) and not S.IsDressed(env.LFGParentFrame), "not given back")
            for _, n in ipairs(names) do env[n] = was[n] end
        end)
    end
end
