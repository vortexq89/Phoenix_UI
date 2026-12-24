local _, ns = ...
local L, W, Skin = ns.L, ns.Widgets, ns.Skin

--[[ "What's new" after an update: once per version, a few lines on what changed (L.WHATS_NEW_BODY), shown a few seconds after
    login, never in combat and never on a first install. About > What's new opens it again.
    The full changelog: what is new and fixed in this version, and what the ones before it brought (Core/Changelog.lua, written
    from CHANGES.md).

    ns.ShowWhatsNew() / ns.ShowChangelog() -> the window
    ns.WhatsNewDue(g)                       whether it opens by itself (g: the account's settings) ]]
local news, changelog

function ns.ShowWhatsNew()
    if not news then
        news = W:Popup(L.WHATS_NEW_TITLE:format(ns.version), 460, 250, "bell")
        news:SetHeight(50 + W:Points(news, L.WHATS_NEW_BODY):Place(18, 50, 424) + 64)
        news.ok = W:Button(news, L.WHATS_NEW_OK, "primary", "check", 120)
        news.ok:SetPoint("BOTTOMRIGHT", -16, 14)
        news.ok.onClick = function() news:Hide() end
        news.all = W:Button(news, L.WHATS_NEW_ALL, "ghost", "bell", 150)
        news.all:SetPoint("RIGHT", news.ok, "LEFT", -8, 0)
        news.all.onClick = function() news:Hide(); ns.ShowChangelog() end
    end
    ns.DB.sv.global.seenVersion = ns.version
    news:Show()
    return news
end

function ns.WhatsNewDue(g)
    if g.whatsNewOff then g.seenVersion = ns.version; return false end -- the user turned the popup off
    if not g.seenVersion then g.seenVersion = ns.version; return false end -- first install: nothing is "new"
    return g.seenVersion ~= ns.version
end

local WIDTH, INDENT = 556, 18
local GROUPS = { { list = "new", label = "CHANGELOG_NEW" }, { list = "fixed", label = "CHANGELOG_FIXED" } }

-- The log as one column: a version, what is new and what is fixed in it, each with a title, a sentence and its day.
local function write(sheet, log)
    local lines, y = {}, 0
    local function line(gap, x, role, token, text)
        y = y + gap
        local fs = W.Text(sheet, role, token)
        fs:SetWordWrap(true)
        fs:SetPoint("TOPLEFT", x, -y)
        fs:SetWidth(WIDTH - x - (x > 0 and 60 or 0)) -- (the day stands on the right)
        fs:SetText(text)
        lines[#lines + 1] = { fs, role, token }
        y = y + fs:GetStringHeight()
        return fs
    end
    for v, version in ipairs(log) do
        line(v > 1 and 32 or 0, 0, "title", "text.primary", version.version)
        for _, group in ipairs(GROUPS) do
            local list = version[group.list] or {}
            if #list > 0 then line(16, 0, "heading", "accent.primary", L[group.label]) end
            for _, entry in ipairs(list) do
                local day, title, text = unpack(entry)
                local head = line(12, INDENT, "body", "text.primary", title)
                head.dot = W:Dot(sheet, 5)
                head.dot:SetPoint("CENTER", head, "TOPLEFT", -11, -8)
                head.day = W.Text(sheet, "desc", "text.muted", "RIGHT")
                head.day:SetPoint("TOPRIGHT", sheet, "TOPRIGHT", -6, -(y - head:GetStringHeight()) - 1)
                head.day:SetText(day)
                lines[#lines + 1] = { head.day, "desc", "text.muted" }
                if text ~= "" then line(2, INDENT, "desc", "text.secondary", text) end
            end
        end
    end
    sheet:SetSize(WIDTH, y + 12)
    Skin:Register(sheet, function()
        for _, l in ipairs(lines) do
            Skin:Text(l[1], l[2], l[3])
            if l[1].dot then W.Color(l[1].dot, "accent.primary") end
        end
    end)
end

function ns.ShowChangelog()
    if not changelog then
        changelog = W:Popup(L.WHATS_NEW_ALL, WIDTH + 44, 520, "bell")
        local s = W:Scroll(changelog)
        s:SetPoint("TOPLEFT", 18, -52); s:SetPoint("BOTTOMRIGHT", -26, 16)
        write(s.child, ns.CHANGELOG)
        s:UpdateBar()
        changelog.scroll = s
    end
    changelog:Show()
    return changelog
end
