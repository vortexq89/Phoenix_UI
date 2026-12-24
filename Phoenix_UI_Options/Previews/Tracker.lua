local _, ns = ...
local P, W = ns.Previews, ns.Widgets

--[[ The viewer or custom bar picked in the scope bar, drawn by the module's own samples (Phoenix_UI_Tracker/Samples.lua: the same
    that Test shows in the world), at its real size. A custom bar shows its own spells and items, which can be edited in place. ]]

-- { patterns of the key, what the samples show while it is being changed }
local WEARS = { { "%.layout%.rows$", { more = true } }, { "%.layout%.overflow$", { more = true } }, { "%.rangeTint$", { far = true } },
    { "%.hideDebuffBorder$", { debuff = true } }, { "%.layout%.keepInPlace$", { gone = true } } }
local function wears(key)
    for _, w in ipairs(WEARS) do if key:find(w[1]) then return w[2] end end
end

--[[ Direct editing of a custom bar in its preview: each icon of the bar's own list
    gets a button over it. Right-click takes the entry out, dragging it onto another icon moves it there, a click
    jumps to the list (where the + tile adds). The change goes through the same path as a settings row, so Undo
    takes it back. ]]
local function editButton(stage, m, a)
    local e = a.editBtn
    if e then return e end
    e = CreateFrame("Button", nil, stage)
    e:SetAllPoints(a)
    e:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    e:RegisterForDrag("LeftButton")
    local function write(parts)
        local path = "viewers." .. e.key .. ".list"
        ns.Config.RecordUndo(m, path, path)
        ns.DB:Set(m, path, table.concat(parts, ", "))
        if ns.Config.UpdateUndo then ns.Config:UpdateUndo() end
        if m.RefreshCustom then m:RefreshCustom() end
    end
    e:SetScript("OnEnter", function(self) W.ShowTooltip(self, ns.L.TRACKER_CUSTOM_LIST, ns.L.SPELLLIST_TIP) end)
    e:SetScript("OnLeave", W.HideTooltip)
    e:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            local parts = ns.Opt.SpellListSplit(m:Viewer(self.key).list)
            table.remove(parts, self.index)
            write(parts)
        elseif stage.onHot then
            stage.onHot("viewers.@.list", stage.items.puiHot)
        end
    end)
    e:SetScript("OnDragStart", function(self) self.dragging = true; a:SetAlpha(0.5) end)
    e:SetScript("OnDragStop", function(self)
        a:SetAlpha(1)
        if not self.dragging then return end
        self.dragging = nil
        local x, y = GetCursorPosition()
        local sc = stage:GetEffectiveScale()
        x, y = x / sc, y / sc
        for _, other in ipairs(stage.items.pool) do
            local o = other.editBtn
            if o and o ~= self and o:IsShown() and o:GetLeft() and x >= o:GetLeft() and x <= o:GetRight()
                and y >= o:GetBottom() and y <= o:GetTop() then
                local parts = ns.Opt.SpellListSplit(m:Viewer(self.key).list)
                local moved = table.remove(parts, self.index)
                if moved then table.insert(parts, math.min(o.index, #parts + 1), moved); write(parts) end
                return
            end
        end
    end)
    a.editBtn = e
    return e
end

-- The spells and items on a custom bar's list, by their icons.
local function ownItems(m, key)
    local own = m.IsCustom(key) and ns.Opt.SpellListSplit(m:Viewer(key).list) or {}
    for i, part in ipairs(own) do own[i] = { icon = (ns.Opt.SpellListLook(part)) } end
    return #own > 0 and own or nil
end

local function placeEdits(stage, m, key, own)
    stage.edits = stage.edits or {}
    for i, item in ipairs(stage.items.pool) do
        local editable = own and own[i] and item:IsShown() or false
        if editable or item.editBtn then
            local e = editButton(stage, m, item)
            e.key, e.index = key, i
            stage.edits[i] = e
            e:SetFrameLevel(stage.items:GetFrameLevel() + 30)
            e:SetShown(editable)
        end
    end
end

P:Register("tracker", {
    module = "Tracker",
    height = 128,
    wears = wears,
    build = function(stage, m)
        local items, bars = CreateFrame("Frame", nil, stage), CreateFrame("Frame", nil, stage)
        for _, holder in ipairs({ items, bars }) do
            holder:SetPoint("CENTER", 0, 4)
            holder.pool = {}
        end
        stage.items = items
        return function(_, unit)
            local key = m.KIND[unit] and unit or "essential"
            local holder, own = m.IsBars(key) and bars or items, ownItems(m, key)
            items:SetShown(holder == items); bars:SetShown(holder == bars)
            local w, h = m:DrawSamples(holder, key, holder.pool, own, P:Wears("tracker", stage.touched))
            holder:SetSize(w, h)
            if holder == items then placeEdits(stage, m, key, own) end
            -- click the bar to jump to its spells (a custom bar) or its icon size; drag an edge to size the icons
            if m.IsCustom(key) then
                P.Hot(stage, holder, "viewers.@.list", ns.L.TRACKER_CUSTOM_LIST)
            else
                P.Hot(stage, holder, holder == bars and "viewers.@.layout.height" or "viewers.@.layout.size", ns.L.UF_SIZE)
            end
        end
    end,
})
