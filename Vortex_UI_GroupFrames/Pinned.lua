local _, ns = ...
local L, Secret = ns.L, ns.Secret
local M = ns.modules.GroupFrames

--[[ Players you pin have a small group of their own, whatever group they are in and however the raid is sorted: the tank you heal,
    a friend, whoever carries what matters. A right-click on a player pins them, `/vortex pin` your target, and the settings anybody
    in your group. They are kept by their full name in the order they were pinned, and whoever is not here is not shown.

    The secure header compares the names itself (its nameList), so players come and go in a fight too; one you pin or let go in a
    fight shows, or leaves, after it (M:Layout). ]]
M.PINS = 10 -- (its buttons are made ahead of time: none can be made in a fight)

-- "Name-Realm"; nil for a name the game keeps to itself.
function M.FullName(name, realm)
    if Secret.IsSecret(name) or Secret.IsSecret(realm) or type(name) ~= "string" or name == "" then return nil end
    if name:find("-", 1, true) then return name end
    if type(realm) ~= "string" or realm == "" then realm = GetNormalizedRealmName() end
    return realm and name .. "-" .. realm:gsub("[%s%-]", "") or name
end

-- The names as a header compares them: the game leaves out the realm of a player from yours.
function M.NameList(names, home)
    local out = {}
    for _, full in ipairs(names) do
        local name, realm = full:match("^(.-)%-(.+)$")
        if name and realm == home then out[#out + 1] = name end
        out[#out + 1] = full
    end
    return table.concat(out, ",")
end

function M:IsPinned(full)
    for i, name in ipairs(self.db.pinned.names) do if name == full then return i end end
    return nil
end

-- Pins a player or lets go of one. Returns whether that is how it stands now.
function M:Pin(full, on)
    local names = {}
    for _, name in ipairs(self.db.pinned.names) do if name ~= full then names[#names + 1] = name end end
    if on and #names >= self.PINS then ns:Print(L.GF_PINNED_FULL:format(self.PINS)); return false end
    if on then names[#names + 1] = full end
    ns.DB:Set(self, "pinned.names", names)
    self:Layout()
    return true
end

-- Everybody in your group: { full name, name }, in the game's order.
function M.Roster()
    local out, raid = {}, IsInRaid()
    for i = 1, raid and GetNumGroupMembers() or GetNumSubgroupMembers() + 1 do
        local unit = raid and "raid" .. i or i == 1 and "player" or "party" .. (i - 1)
        local name, realm = UnitName(unit)
        local full = M.FullName(name, realm)
        if full then out[#out + 1] = { full, name } end
    end
    return out
end

function M:PinTarget()
    local full = UnitIsPlayer("target") and M.FullName(UnitName("target"))
    if not full then ns:Print(L.GF_PINNED_NOBODY); return end
    local on = not self:IsPinned(full)
    if self:Pin(full, on) then ns:Print((on and L.GF_PINNED_ON or L.GF_PINNED_OFF):format(full)) end
end

---------------------------------------------------------------- the right-click menu
local function addPin(_, root, who)
    if not (M:IsEnabled() and M:IsVortex() and M.db.pinned.enabled) or type(who) ~= "table" then return end
    local full = M.FullName(who.name, who.server)
    if not full then return end
    root:CreateDivider()
    root:CreateCheckbox(L.GF_PIN, function() return M:IsPinned(full) ~= nil end, function() M:Pin(full, not M:IsPinned(full)) end)
end
M.AddPin = addPin

local hooked
function M:WatchMenus()
    if hooked then return end
    hooked = true
    for _, who in ipairs({ "SELF", "PARTY", "RAID_PLAYER" }) do Menu.ModifyMenu("MENU_UNIT_" .. who, addPin) end
end
