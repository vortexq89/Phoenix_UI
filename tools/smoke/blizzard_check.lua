-- Checks on Blizzard's own windows (tools/windows.py --check): what must hold for every one of them in Phoenix's look, and that
-- switching the look off gives every piece back. Uses the windows tools/smoke/blizzard.lua builds.
return function(B, ctx)
    local ns, Geo = ctx.ns, ctx.Geo
    local M = ns.modules.Skins
    local C = {}

    local function nameOf(o)
        local up = Geo.parent[o]
        if type(o.GetName) == "function" and type(o:GetName()) == "string" then return o:GetName() end
        for k, v in pairs(up or {}) do if v == o and type(k) == "string" and k:sub(1, 2) ~= "__" then return nameOf(up) .. "." .. k end end
        return (up and nameOf(up) or "?") .. ".?"
    end
    local function shown(o)
        while o and o ~= ctx.UI do if rawget(o, "__shown") == false then return false end; o = Geo.parent[o] end
        return true
    end
    local function alpha(o)
        local a = 1
        while o do a = a * (rawget(o, "__alpha") or 1); o = Geo.parent[o] end
        return a
    end
    -- (the slots of the bags and the bank are Bags')
    local function isSlot(f) return rawget(f, "GetContainerSlotID") or rawget(f, "UpdateJunkItem") end
    -- every frame and region of a window that is Blizzard's, once
    local function each(f, fn, depth, seen)
        seen = seen or {}
        local kind = f:GetObjectType() -- (one stand-in text in a SimpleHTML; a tooltip is the Tooltips page's)
        if seen[f] or rawget(f, "isPhoenix") or (depth or 0) > 16 or kind == "SimpleHTML" or kind == "GameTooltip" then return end
        if isSlot(f) then return end
        seen[f] = true
        fn(f)
        for _, r in ipairs({ f:GetRegions() }) do if not seen[r] then seen[r] = true; fn(r) end end
        for _, c in ipairs({ f:GetChildren() }) do each(c, fn, (depth or 0) + 1, seen) end
    end

    -- the look of a piece, as the game's own calls tell it
    local function flat(...)
        local t = {}
        for i = 1, select("#", ...) do
            local v = select(i, ...)
            t[i] = type(v) == "number" and ("%.2f"):format(v) or tostring(v)
        end
        return table.concat(t, ",")
    end
    local LOOK = {
        alpha = function(o) return flat(o:GetAlpha()) end,
        shown = function(o) return flat(o:IsShown()) end,
        colour = function(o) if o:GetObjectType() == "Texture" then return flat(o:GetVertexColor()) end end,
        grey = function(o) if o:GetObjectType() == "Texture" then return flat(rawget(o, "__grey") and true or false) end end,
        words = function(o) if o:GetObjectType() == "FontString" then return flat(o:GetTextColor()) .. " " .. flat(o:GetFont()) .. " " .. flat(o:GetJustifyH()) end end,
    }
    local function look(o)
        local out = {}
        for k, read in pairs(LOOK) do out[k] = read(o) end
        return out
    end
    -- what the game's code would read of ours is tainted for it: no field of ours on its frames, and nothing of ours in a frame
    -- that sizes itself to its children (Phoenix_UI_Skins/Art.lua, D.host)
    local function fields(o)
        local t = {}
        for k, v in pairs(o) do if type(k) == "string" and k:sub(1, 2) ~= "__" and type(v) ~= "function" then t[k] = true end end
        return t
    end
    local function own(o, was, say, window)
        for k in pairs(fields(o)) do if not was[k] then say("a field of ours on the game's: " .. nameOf(o) .. "." .. k) end end
        -- (a popup has its plate and its lines on itself: they lie inside what it measures)
        if o ~= window and type(o.IgnoreLayoutIndex) == "function" and o:IgnoreLayoutIndex() then
            for _, c in ipairs({ o:GetChildren() }) do if rawget(c, "isPhoenix") then say("a frame of ours in one that sizes itself: " .. nameOf(o)) end end
            for r in pairs(ctx.regions) do if Geo.parent[r] == o and not B.made[r] then say("a picture of ours in a frame that sizes itself: " .. nameOf(o)) end end
        end
    end
    function C.Before(f) local t = {}; each(f, function(o) t[o] = look(o); t[o].fields = fields(o) end); return t end
    function C.Compare(f, was, say)
        each(f, function(o)
            local a, b = was[o], look(o)
            if a then own(o, a.fields, say, f) end
            for k in pairs(LOOK) do -- (what is out of sight before and after may have any colour)
                if a and a[k] ~= b[k] and not (a.shown == "false" and b.shown == "false") then say(("not given back: %s, %s: %s -> %s"):format(nameOf(o), k, a[k], b[k])) end
            end
        end)
    end

    -- the window as it stands in Phoenix's look
    function C.Look(f, say)
        local rows = {}
        each(f, function(o)
            local kind = o:GetObjectType()
            if not shown(o) then return end
            -- (by its real name: a file that is missing in ArtFiles.lua has none for Phoenix)
            local art = kind == "Texture" and alpha(o) > 0 and B.ArtOf(o)
            if art and M.IsOldArt(art) then say("old art: " .. nameOf(o) .. " " .. art) end
            if kind == "FontString" and alpha(o) > 0 and (rawget(o, "__text") or "") ~= "" then
                local face, c = rawget(o, "__font"), rawget(o, "__tcol")
                if not (face and tostring(face[1]):find("Phoenix_UI", 1, true)) then say("the game's face: " .. nameOf(o) .. " \"" .. tostring(rawget(o, "__text")):sub(1, 30) .. '"') end
                local on = Geo.parent[o] -- (dark words belong on a button in the accent only)
                if c and 0.3 * c[1] + 0.59 * c[2] + 0.11 * c[3] < 0.22 and not (M.HasButtonFace and M.HasButtonFace(on)) then
                    say(("dark words: %s %.2f %.2f %.2f"):format(nameOf(o), c[1], c[2], c[3]))
                end
            end
            if rawget(o, "LeftActive") and M.TabIsOpen then
                local row = Geo.parent[o]
                rows[row] = rows[row] or { n = 0, lit = 0 }
                rows[row].n = rows[row].n + 1
                for _, c in ipairs(ctx.frames) do
                    local line = Geo.parent[c] == o and rawget(c, "isPhoenix") and rawget(c, "line")
                    if line and line:IsShown() and c:IsShown() then rows[row].lit = rows[row].lit + 1 end
                end
            end
        end)
        for row, t in pairs(rows) do if t.lit ~= 1 then say(("%d of %d tabs lit: %s"):format(t.lit, t.n, nameOf(row))) end end
    end
    -- the page behind a quest: out of sight while the game writes light on dark, back when it is parchment again (dark ink)
    function C.Paper(f, bg, say)
        local dark = bg:GetAtlas()
        if bg:GetAlpha() ~= 0 then say("the dark page is still there: " .. tostring(dark)) end
        bg:SetAtlas((dark:gsub("%-Accessibility.*$", "")))
        M.Dress(f)
        if bg:GetAlpha() == 0 then say("parchment stays hidden: dark words on a dark page") end
        bg:SetAtlas(dark)
        M.Dress(f)
        if bg:GetAlpha() ~= 0 then say("the dark page came back") end
    end
    -- another theme while the window is open, and back: nothing of it may keep the accent of the one before
    local function inside(o, f)
        while o and not isSlot(o) do if o == f then return true end; o = Geo.parent[o] end
        return false
    end
    function C.Theme(f, say)
        for _, theme in ipairs({ "moonlight", "ember" }) do
            local r, g, b = ns.Theme:Color("accent.primary")
            local function old(c) return type(c) == "table" and math.abs(c[1] - r) + math.abs(c[2] - g) + math.abs(c[3] - b) < 0.02 end
            ns.Config:ApplyPreset(theme)
            for o in pairs(ctx.regions) do
                if (old(rawget(o, "__vc")) or old(rawget(o, "__tcol"))) and inside(o, f) and shown(o) and alpha(o) > 0 then
                    say(("keeps the accent of the theme before %s: %s %s"):format(theme, nameOf(o), tostring(rawget(o, "__text") or rawget(o, "__tex"))))
                end
            end
        end
    end
    -- the game's pictures that are still in sight on a dressed window, on its closed pages too: say(name, width, height, where)
    function C.Art(f, say)
        each(f, function(o)
            if o:GetObjectType() ~= "Texture" or alpha(o) == 0 then return end
            local a = B.ArtOf(o)
            if not a or a:find("phoenix_ui", 1, true) or a:find("white8x8", 1, true) then return end
            local _, _, w, h = Geo.Rect(o)
            say(a, w or 0, h or 0, nameOf(o))
        end)
    end

    return C
end
