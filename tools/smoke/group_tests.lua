-- Tests of the party and raid frames' small groups: main tanks, pinned players (Vortex_UI_GroupFrames/Pinned.lua), pets.
return function(T)
    local env, ns, try = T.env, T.ns, T.try
    local GF = ns.modules.GroupFrames

    -- What a header is asked for by a layout.
    local function asked(key, fn)
        local h, got = GF.headers[key], {}
        local was = rawget(h, "SetAttribute")
        h.SetAttribute = function(_, name, value) got[name] = value end
        local ok, e = pcall(fn)
        rawset(h, "SetAttribute", was)
        assert(ok, e)
        return got
    end

    -- Whom the game's header shows for a list of names, in its order (SecureGroupHeader_Update with sortMethod NAMELIST).
    local function shown(list, roster)
        local place, out, n = {}, {}, 0
        for name in list:gmatch("[^,]+") do n = n + 1; place[name] = place[name] or n end
        for _, name in ipairs(roster) do if place[name] then out[#out + 1] = name end end
        table.sort(out, function(a, b) return place[a] < place[b] end)
        return table.concat(out, " ")
    end

    try("pinned players: by name, in the order you pinned them", function()
        local own, was, printed = GF.db.pinned, ns.Util.DeepCopy(GF.db.pinned), nil
        local keep = {}
        for _, n in ipairs({ "UnitName", "UnitIsPlayer", "GetNormalizedRealmName", "IsInRaid", "GetNumGroupMembers", "GetNumSubgroupMembers" }) do
            keep[n] = rawget(env, n) or false
        end
        local say = ns.Print
        local PEOPLE = { target = { "Bob", "Else" }, player = { "Me" }, party1 = { "Anna", "" }, party2 = { "Bob", "Else" } }
        rawset(env, "UnitName", function(unit) return unpack(PEOPLE[unit] or {}) end)
        rawset(env, "UnitIsPlayer", function(unit) return PEOPLE[unit] ~= nil end)
        rawset(env, "GetNormalizedRealmName", function() return "Home" end)
        rawset(env, "IsInRaid", function() return false end)
        rawset(env, "GetNumSubgroupMembers", function() return 2 end)
        ns.Print = function(_, text) printed = text end
        local mover = ns:GetModule("Movers"):GetEntry("gf.pinned")
        local ok, e = pcall(function()
            own.enabled, own.names = true, {}
            GF:Layout()
            assert(not mover.store.active(), "a box for nobody in Layout mode")
            GF:PinTarget()
            assert(own.names[1] == "Bob-Else" and printed == ns.L.GF_PINNED_ON:format("Bob-Else"), "/vortex pin: " .. tostring(printed))
            GF:Pin(GF.FullName("Anna"), true)
            assert(mover.store.active(), "no box to move them by")
            local a = asked("pinned", function() GF:Layout() end)
            local list = a.nameList
            -- (in a raid the game leaves out your own realm)
            assert(shown(list, { "Me", "Anna", "Bob-Else" }) == "Bob-Else Anna", "who shows: " .. tostring(list))
            assert(shown(list, { "Anna-Else", "Bob" }) == "", "somebody else of that name")
            assert(a.sortMethod == "NAMELIST" and a.showParty and a.showPlayer and a.showRaid and not a.groupFilter and not a.roleFilter,
                "what the header is asked for")
            local people = {}
            for i, who in ipairs(GF.Roster()) do people[i] = who[1] end
            assert(table.concat(people, " ") == "Me-Home Anna-Home Bob-Else", "your group: " .. table.concat(people, " "))
            GF:PinTarget()
            assert(#own.names == 1 and own.names[1] == "Anna-Home" and printed == ns.L.GF_PINNED_OFF:format("Bob-Else"), "again: let go")
            for i = 1, GF.PINS + 3 do GF:Pin("Player" .. i .. "-Home", true) end
            assert(#own.names == GF.PINS and printed == ns.L.GF_PINNED_FULL:format(GF.PINS), "more than there are buttons for")
            -- the right-click menu
            local tick, isOn
            local root = { CreateDivider = function() end, CreateCheckbox = function(_, _, on, set) isOn, tick = on, set end }
            own.names = {}
            GF.AddPin(nil, root, { name = "Anna", server = nil })
            assert(tick and not isOn(), "no pin in the menu")
            tick()
            assert(isOn() and own.names[1] == "Anna-Home", "the menu does not pin")
            tick = nil
            own.enabled = false
            GF.AddPin(nil, root, { name = "Anna" })
            assert(not tick, "switched off, and still in the menu")
        end)
        ns.Print = say
        for n, v in pairs(keep) do rawset(env, n, v or nil) end
        for k, v in pairs(was) do own[k] = v end
        GF:Layout()
        assert(ok, e)
    end)

    try("pinned players: the settings pin and let go", function()
        local own, was = GF.db.pinned, ns.Util.DeepCopy(GF.db.pinned)
        local roster = GF.Roster
        GF.Roster = function() return { { "Me-Home", "Me" }, { "Anna-Home", "Anna" } } end
        local ok, e = pcall(function()
            own.enabled, own.names = true, { "Gone-Else" }
            local page, chips = ns.Config:Show("GroupFrames"), nil
            for _, row in ipairs(page.rows) do if row.item.label == "GF_PINNED_PICK" then chips = row.control; row:GetScript("OnShow")(row) end end
            local names = {}
            for _, c in ipairs(chips.chips) do if c:IsShown() then names[#names + 1] = c.value end end
            assert(table.concat(names, " ") == "Gone-Else Me-Home Anna-Home", "who can be picked: " .. table.concat(names, " "))
            chips.onChange(chips, { ["Gone-Else"] = true, ["Anna-Home"] = true })
            assert(table.concat(own.names, " ") == "Gone-Else Anna-Home", table.concat(own.names, " "))
            chips.onChange(chips, { ["Anna-Home"] = true })
            assert(table.concat(own.names, " ") == "Anna-Home", "one that is not here cannot be let go")
        end)
        GF.Roster = roster
        for k, v in pairs(was) do own[k] = v end
        GF:Layout()
        ns.Config:Show("home")
        assert(ok, e)
    end)

    try("main tanks: every tank, if you like", function()
        local own = GF.db.tanks
        local assist, role = own.assist, own.role
        local function filter() return asked("tanks", function() GF:Layout() end).roleFilter end
        own.assist, own.role = true, false
        local a = filter()
        own.assist, own.role = false, true
        local b = filter()
        -- the sample in the settings shows one more for each of the two
        local few = GF:SmallCount("tanks")
        own.assist = true
        local all, _, _, _, shown = GF:SmallCount("tanks"), GF:SampleSize("tanks", GF:SmallCount("tanks"))
        assert(few == 3 and all == 4 and shown == 4, ("the sample shows %d and %d (%s) tanks"):format(few, all, tostring(shown)))
        own.assist, own.role = assist, role
        GF:Layout()
        assert(a == "MAINTANK,MAINASSIST" and b == "MAINTANK,TANK", tostring(a) .. " / " .. tostring(b))
    end)
end
