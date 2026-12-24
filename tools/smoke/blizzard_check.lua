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
    -- every frame and region of a window that is Blizzard's, once
    local function each(f, fn, depth, seen)
        seen = seen or {}
        if seen[f] or rawget(f, "isPhoenix") or (depth or 0) > 16 or f:GetObjectType() == "SimpleHTML" then return end -- (one stand-in text there)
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
    function C.Before(f) local t = {}; each(f, function(o) t[o] = look(o) end); return t end
    function C.Compare(f, was, say)
        each(f, function(o)
            local a, b = was[o], look(o)
            for k in pairs(LOOK) do
                if a and a[k] ~= b[k] then say(("not given back: %s, %s: %s -> %s"):format(nameOf(o), k, a[k], b[k])) end
            end
        end)
    end

    -- the window as it stands in Phoenix's look
    function C.Look(f, say)
        local rows = {}
        each(f, function(o)
            local kind = o:GetObjectType()
            if not shown(o) then return end
            if kind == "Texture" and alpha(o) > 0 and M.IsOldArt(M.D.artName(o)) then say("old art: " .. nameOf(o) .. " " .. M.D.artName(o)) end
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
    return C
end
