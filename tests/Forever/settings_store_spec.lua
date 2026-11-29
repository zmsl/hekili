-- tests/Forever/settings_store_spec.lua (1.0.0 settings, lane A): the settings store in src/Hekili/Engine/Settings.lua.
-- A spec's saved values: common settings (the shared content's) in profile.specs[id].settings, every other setting per
-- priority in profile.specs[id].packSettings[<priority>]; an unset value is the default (the priority's `defaults`
-- entry, else `default`). One resolver, one setter, the effective flat table and the one-time migration.

-- A fresh Settings.lua: returns Hekili.Engine.
local function load()
    local env = setmetatable({ Hekili = { Engine = {} } }, { __index = _G })
    local f = assert(loadfile("src/Hekili/Engine/Settings.lua"))
    setfenv(f, env)
    f("Hekili", {})
    return env.Hekili.Engine
end

local E
before_each(function()
    E = load()
end)

-- registrations: a per-priority toggle with per-priority defaults, a plain range, a common range
local function entries()
    return {
        { name = "multi", default = false, defaults = { Weave = true } },
        { name = "depth", default = 50 },
        { name = "stone", default = 30, common = true },
    }
end

describe("the resolver", function()
    it("answers the default for an unset setting: the priority's own default, else the registration's", function()
        local multi, depth, stone = unpack(entries())
        local sp = { settings = {} }
        assert.is_false(E.SettingValue(sp, multi, "Turret"))
        assert.is_true(E.SettingValue(sp, multi, "Weave"))
        assert.are.equal(50, E.SettingValue(sp, depth, "Turret"))
        assert.are.equal(30, E.SettingValue(sp, stone, "Turret"))
        assert.are.equal(30, E.SettingValue(nil, stone, nil)) -- no profile, no priority: the default
        assert.is_false(E.SettingDefault(multi, "Turret"))
        assert.is_true(E.SettingDefault(multi, "Weave"))
        assert.is_false(E.SettingDefault(multi, nil))
    end)

    it("reads a per-priority setting from that priority's values only, never the spec's", function()
        local multi, depth = unpack(entries())
        local sp = { settings = { multi = true, depth = 10 }, packSettings = { Weave = { multi = false, depth = 70 } } }
        assert.is_false(E.SettingValue(sp, multi, "Weave")) -- a saved false wins over the priority's default true
        assert.are.equal(70, E.SettingValue(sp, depth, "Weave"))
        -- a priority switch: Turret has no values of its own, and the spec-wide 10 / true are not read
        assert.is_false(E.SettingValue(sp, multi, "Turret"))
        assert.are.equal(50, E.SettingValue(sp, depth, "Turret"))
    end)

    it("reads a common setting from the spec's values only, the same under every priority", function()
        local stone = entries()[3]
        local sp = { settings = { stone = 45 }, packSettings = { Weave = { stone = 99 } } }
        assert.are.equal(45, E.SettingValue(sp, stone, "Weave"))
        assert.are.equal(45, E.SettingValue(sp, stone, "Turret"))
    end)
end)

describe("the setter", function()
    it("writes a per-priority value under its priority and a common one on the spec; nil unsets", function()
        local multi, _, stone = unpack(entries())
        local sp = { settings = {} }
        assert.is_true(E.SetSetting(sp, multi, "Weave", false))
        assert.are.same({ Weave = { multi = false } }, sp.packSettings)
        assert.is_true(E.SetSetting(sp, stone, "Weave", 40))
        assert.are.same({ stone = 40 }, sp.settings)
        assert.is_true(E.SetSetting(sp, multi, "Weave", nil)) -- Reset: back to the priority's default
        assert.is_true(E.SettingValue(sp, multi, "Weave"))
        assert.is_true(E.SetSetting(sp, stone, "Turret", nil))
        assert.are.equal(30, E.SettingValue(sp, stone, "Turret"))
    end)

    it("refuses a per-priority write with no priority, and any write with no profile", function()
        local multi, _, stone = unpack(entries())
        local sp = { settings = {} }
        assert.is_false(E.SetSetting(sp, multi, nil, true))
        assert.is_false(E.SetSetting(sp, multi, "(none)", true))
        assert.is_nil(sp.packSettings)
        assert.is_false(E.SetSetting(nil, stone, "Turret", 1))
        assert.is_true(E.SetSetting(sp, stone, nil, 1)) -- a common one needs no priority
    end)
end)

describe("the effective table", function()
    it("holds every registered setting's value and passes other plain saved keys through", function()
        local sp = {
            settings = { stone = 45, legacy_key = 3, multi = true, nested = {} },
            packSettings = { Weave = { depth = 70 } },
        }
        local dst = { stale = 1 }
        local out = E.FillSettings(dst, sp, entries(), "Weave")
        assert.are.equal(dst, out)
        assert.are.same({ multi = true, depth = 70, stone = 45, legacy_key = 3 }, dst) -- multi: Weave's default
        E.FillSettings(dst, sp, entries(), "Turret") -- the priority switch
        assert.are.same({ multi = false, depth = 50, stone = 45, legacy_key = 3 }, dst)
        E.FillSettings(dst, nil, entries(), nil) -- no profile: the defaults
        assert.are.same({ multi = false, depth = 50, stone = 30 }, dst)
    end)
end)

describe("the one-time migration", function()
    it("clears values equal to today's default, moves the rest of a per-priority setting into each priority", function()
        local sp = {
            settings = { multi = false, depth = 20, stone = 30, legacy_key = 3 },
            packSettings = { Melee = { depth = 65 } },
        }
        assert.is_true(E.MigrateSettings(sp, entries(), { "Turret", "Weave", "Melee" }))
        assert.are.same({ legacy_key = 3 }, sp.settings) -- stone 30 = its default: unset; the others moved
        assert.are.same({ Turret = { depth = 20 }, Weave = { depth = 20 }, Melee = { depth = 65 } }, sp.packSettings)
        assert.are.equal(2, sp.settingsStore)
        assert.is_false(E.MigrateSettings(sp, entries(), { "Turret" })) -- once
    end)

    it("keeps a non-default common value, and a per-priority one that equals another priority's default", function()
        local sp = { settings = { stone = 45, multi = true } }
        E.MigrateSettings(sp, entries(), { "Turret", "Weave" })
        assert.are.same({ stone = 45 }, sp.settings)
        -- true is today's value for both: Turret's default is false (kept), Weave's own default is true (left unset)
        assert.are.same({ Turret = { multi = true } }, sp.packSettings)
        assert.is_true(E.SettingValue(sp, entries()[1], "Weave"))
    end)

    it("keeps a spec's values when it has no priority yet, and marks nothing", function()
        local sp = { settings = { depth = 20 } }
        assert.is_false(E.MigrateSettings(sp, entries(), {}))
        assert.are.same({ depth = 20 }, sp.settings)
        assert.is_nil(sp.settingsStore)
    end)
end)

-- (owner 2026-11-29) the class defensive health thresholds became common: a value saved per priority before (store
-- version 1) moves into the spec's slot, the active priority's first, else the default priority's; a different value
-- another priority holds stays where it is (never dropped)
describe("the common-threshold step (store version 2)", function()
    local function guard()
        return { name = "guard", default = 50, common = true }
    end

    it("takes the active priority's value into the spec's slot, keeping a different one elsewhere", function()
        local sp = {
            settingsStore = 1,
            package = "B",
            packSettings = { A = { guard = 10, depth = 1 }, B = { guard = 20 }, C = { guard = 20 } },
        }
        local depth = { name = "depth", default = 50 } -- per priority (a talent threshold off its tree): untouched
        assert.is_true(E.MigrateSettings(sp, { guard(), depth }, { "A", "B", "C" }, "A"))
        assert.are.same({ guard = 20 }, sp.settings)
        assert.are.same({ A = { guard = 10, depth = 1 }, B = {}, C = {} }, sp.packSettings)
        assert.are.equal(2, sp.settingsStore)
        assert.are.equal(20, E.SettingValue(sp, guard(), "A"))
        assert.is_false(E.MigrateSettings(sp, { guard() }, { "A" }, "A")) -- once
    end)

    it("takes the default priority's value when the active one has none, and leaves a spec value alone", function()
        local sp = { settingsStore = 1, package = "B", packSettings = { A = { guard = 10 }, B = {} } }
        E.MigrateSettings(sp, { guard() }, { "A", "B" }, "A")
        assert.are.same({ guard = 10 }, sp.settings)
        assert.are.same({ A = {}, B = {} }, sp.packSettings)
        sp = { settingsStore = 1, package = "B", settings = { guard = 35 }, packSettings = { B = { guard = 20 } } }
        E.MigrateSettings(sp, { guard() }, { "B" }, "B")
        assert.are.same({ guard = 35 }, sp.settings) -- set on the spec already: it stays; B's 20 is kept, unread
        assert.are.same({ B = { guard = 20 } }, sp.packSettings)
    end)

    it("keeps a value saved before the store on the spec (it was never per priority)", function()
        local sp = { package = "B", settings = { guard = 40 } }
        E.MigrateSettings(sp, { guard() }, { "B" }, "B")
        assert.are.same({ guard = 40 }, sp.settings)
        assert.is_nil(sp.packSettings)
        assert.are.equal(2, sp.settingsStore)
    end)
end)

describe("a priority's values follow it", function()
    it("move on a rename, copy on a copy, go on a delete", function()
        local sp = { packSettings = { Mine = { depth = 70 } } }
        E.MovePackSettings(sp, "Mine", "Ours") -- rename
        assert.are.same({ Ours = { depth = 70 } }, sp.packSettings)
        E.MovePackSettings(sp, "Ours", "Ours (2)", true) -- copy: its own table
        sp.packSettings["Ours (2)"].depth = 10
        assert.are.same({ Ours = { depth = 70 }, ["Ours (2)"] = { depth = 10 } }, sp.packSettings)
        E.MovePackSettings(sp, "Ours", nil) -- delete
        assert.are.same({ ["Ours (2)"] = { depth = 10 } }, sp.packSettings)
        E.MovePackSettings(sp, "None", "Other") -- nothing saved: nothing made
        E.MovePackSettings(nil, "Ours (2)", nil)
        assert.are.same({ ["Ours (2)"] = { depth = 10 } }, sp.packSettings)
    end)

    -- (review I-2) a retired built-in's values fill its successor, or every remaining priority, never overwriting
    it("fill the priorities a retired one hands over to, keeping their own values, then go", function()
        local sp = { packSettings = { Old = { depth = 70, multi = true }, New = { depth = 10 } } }
        E.MergePackSettings(sp, "Old", { "New" })
        assert.are.same({ New = { depth = 10, multi = true } }, sp.packSettings)
        sp.packSettings.Old = { depth = 70 }
        E.MergePackSettings(sp, "Old", { "A", "B", "Old", "(none)" }) -- itself and "(none)" take nothing
        assert.are.same({ New = { depth = 10, multi = true }, A = { depth = 70 }, B = { depth = 70 } }, sp.packSettings)
        sp.packSettings.A.depth = 5 -- each its own table
        assert.are.equal(70, sp.packSettings.B.depth)
        E.MergePackSettings(sp, "None", { "A" }) -- nothing saved: nothing made
        E.MergePackSettings(sp, "B", {}) -- no priority to take them: kept, never dropped
        E.MergePackSettings(sp, "B", { "B", "(none)" })
        assert.are.same({ depth = 70 }, sp.packSettings.B)
        E.MergePackSettings(nil, "A", { "B" })
        assert.are.equal(5, sp.packSettings.A.depth)
    end)
end)
