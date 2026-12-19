-- tests/Forever/settings_store_spec.lua (1.0.0 settings, lane A): the settings store in src/Hekili/Engine/Settings.lua.
-- A spec's saved values: common settings (the shared content's) in profile.specs[id].settings, every other setting per
-- priority in profile.specs[id].packSettings[<priority id>]; an unset value is the default (the priority's `defaults`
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

-- (owner 2026-11-29) The store's migrations are numbered steps on the per-spec marker sp.settingsStore: step 1 moves the
-- flat pre-store values per priority name, step 2 moves per-name values onto each priority's stable id. A profile at any
-- older number runs every later step, in order; each step sets the marker to its number.
describe("the store's migration steps", function()
    local ids = { Turret = "t-id", Weave = "w-id", Melee = "m-id" }
    local function ctx(names)
        return {
            entries = {
                { name = "multi", default = false, defaults = { ["w-id"] = true } },
                { name = "depth", default = 50 },
                { name = "stone", default = 30, common = true },
            },
            names = names,
            idOf = function(n)
                return ids[n]
            end,
        }
    end

    it("0 -> 2: clears today's defaults, moves a per-priority value into each priority, then onto its id", function()
        local sp = {
            settings = { multi = false, depth = 20, stone = 30, legacy_key = 3 },
            packSettings = { Melee = { depth = 65 } },
        }
        assert.is_true(E.MigrateStore(sp, ctx({ "Turret", "Weave", "Melee" })))
        assert.are.same({ legacy_key = 3 }, sp.settings) -- stone 30 = its default: unset; the others moved
        assert.are.same(
            { ["t-id"] = { depth = 20 }, ["w-id"] = { depth = 20 }, ["m-id"] = { depth = 65 } },
            sp.packSettings
        )
        assert.are.equal(2, sp.settingsStore)
    end)

    it(
        "0 -> 2: keeps a non-default common value, and a per-priority one equal to another priority's default",
        function()
            local sp = { settings = { stone = 45, multi = true } }
            E.MigrateStore(sp, ctx({ "Turret", "Weave" }))
            assert.are.same({ stone = 45 }, sp.settings)
            -- true is today's value for both: Turret's default is false (kept), Weave's own default is true (left unset)
            assert.are.same({ ["t-id"] = { multi = true } }, sp.packSettings)
            assert.is_true(E.SettingValue(sp, ctx({}).entries[1], "w-id"))
        end
    )

    it("0: waits while the spec has no priority (marks nothing), then runs both steps", function()
        local sp = { settings = { depth = 20 } }
        assert.is_false(E.MigrateStore(sp, ctx({})))
        assert.are.same({ depth = 20 }, sp.settings)
        assert.is_nil(sp.settingsStore)
        assert.is_true(E.MigrateStore(sp, ctx({ "Turret" })))
        assert.are.same({ ["t-id"] = { depth = 20 } }, sp.packSettings)
        assert.are.equal(2, sp.settingsStore)
    end)

    it("1 -> 2: only step 2; a key naming no priority stays as it is", function()
        local sp = {
            settingsStore = 1,
            settings = { depth = 20 }, -- step 1 never runs again: this stays (unread for a per-priority setting)
            packSettings = { Turret = { depth = 1 }, Weave = { multi = true }, Gone = { depth = 2 } },
        }
        assert.is_true(E.MigrateStore(sp, ctx({ "Turret", "Weave" })))
        assert.are.same({ depth = 20 }, sp.settings)
        assert.are.same(
            { ["t-id"] = { depth = 1 }, ["w-id"] = { multi = true }, Gone = { depth = 2 } },
            sp.packSettings
        )
        assert.are.equal(2, sp.settingsStore)
    end)

    it("2 -> 2: nothing runs (idempotent)", function()
        local sp = { settingsStore = 2, settings = { depth = 20 }, packSettings = { Turret = { depth = 1 } } }
        assert.is_true(E.MigrateStore(sp, ctx({ "Turret" })))
        assert.are.same({ settingsStore = 2, settings = { depth = 20 }, packSettings = { Turret = { depth = 1 } } }, sp)
    end)

    it("is one step per number, in order", function()
        assert.are.equal(2, #E.STORE_STEPS)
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

    -- (L2328 decision 3, no-loss rule) the hand-over reaches every saved preset too, live values or none
    it("fill the same priorities in every saved preset", function()
        local sp = {
            presets = {
                list = {
                    A = { packSettings = { Old = { depth = 70 }, New = { depth = 10 } }, store = 2 },
                    B = { settings = { stone = 40 }, store = 2 },
                },
            },
        }
        E.MergePackSettings(sp, "Old", { "New", "Other" })
        assert.are.same({ New = { depth = 10 }, Other = { depth = 70 } }, sp.presets.list.A.packSettings)
        assert.are.same({ settings = { stone = 40 }, store = 2 }, sp.presets.list.B)
        assert.is_nil(rawget(sp, "packSettings"))
    end)
end)

-- (1.2.0 presets, L2328, presets-owner-page.md) A spec's presets: named copies of its two layers (sp.settings,
-- sp.packSettings) in sp.presets.list[name] = { settings, packSettings, store }, the one they came from in
-- sp.presets.selected. Apply clears the live layers and copies the preset in (a missing key is unset: the default);
-- Save copies the live layers into a named preset; "changed" is live differing from the selected one. A saved copy
-- carries the store marker it was saved at: Apply runs the later store steps on a scratch copy first, and every store
-- step also walks the saved copies (MigrateStore).
describe("the spec's presets", function()
    local ids = { Turret = "t-id", Weave = "w-id" }
    local function ctx(names)
        return {
            entries = {
                { name = "multi", default = false, defaults = { ["w-id"] = true } },
                { name = "depth", default = 50 },
                { name = "stone", default = 30, common = true },
            },
            names = names or { "Turret", "Weave" },
            idOf = function(n)
                return ids[n]
            end,
        }
    end

    local function live()
        return {
            settingsStore = 2,
            settings = { stone = 45 },
            packSettings = { ["t-id"] = { depth = 20 }, ["w-id"] = { multi = false } },
        }
    end

    it("saves a copy of the live values with the store marker; later live edits leave it alone", function()
        local sp = live()
        local p = E.SavePreset(sp, "Mine")
        assert.are.same({
            settings = { stone = 45 },
            packSettings = { ["t-id"] = { depth = 20 }, ["w-id"] = { multi = false } },
            store = 2,
        }, p)
        assert.are.equal(p, sp.presets.list.Mine)
        assert.are.equal("Mine", sp.presets.selected)
        sp.settings.stone, sp.packSettings["t-id"].depth = 60, 30
        assert.are.equal(45, p.settings.stone)
        assert.are.equal(20, p.packSettings["t-id"].depth)
    end)

    it("saves only set values: an emptied priority table is not copied", function()
        local sp = live()
        sp.packSettings["w-id"].multi = nil
        assert.are.same(
            { settings = { stone = 45 }, packSettings = { ["t-id"] = { depth = 20 } }, store = 2 },
            E.SavePreset(sp, "Mine")
        )
    end)

    it("applies a preset: the live layers cleared, the preset's values copied in; the live tables stay", function()
        local sp = live()
        local settings = sp.settings -- AceDB's default table: kept, wiped in place
        local preset = { settings = { other = 1 }, packSettings = { ["w-id"] = { depth = 70 } }, store = 2 }
        assert.is_true(E.ApplyPreset(sp, "Theirs", preset, ctx()))
        assert.are.equal(settings, sp.settings)
        assert.are.same({ other = 1 }, sp.settings)
        assert.are.same({ ["w-id"] = { depth = 70 } }, sp.packSettings)
        assert.are.equal("Theirs", sp.presets.selected)
        sp.packSettings["w-id"].depth = 1 -- a copy: the preset keeps its own
        assert.are.equal(70, preset.packSettings["w-id"].depth)
    end)

    it("applies an empty preset (Default): every value unset", function()
        local sp = live()
        assert.is_true(E.ApplyPreset(sp, "Default", {}, ctx()))
        assert.are.same({}, sp.settings)
        assert.is_nil(sp.packSettings)
        assert.are.equal(50, E.SettingValue(sp, ctx().entries[2], "t-id"))
        assert.are.equal(2, sp.settingsStore)
    end)

    it("tells whether the live values differ from a preset (an empty table is no value)", function()
        local sp = live()
        local p = E.SavePreset(sp, "Mine")
        assert.is_false(E.PresetDiffers(sp, p))
        sp.packSettings["t-id"].depth = 21
        assert.is_true(E.PresetDiffers(sp, p))
        sp.packSettings["t-id"].depth = 20
        sp.packSettings["new-id"] = {}
        assert.is_false(E.PresetDiffers(sp, p))
        sp.settings.extra = false -- false is a value
        assert.is_true(E.PresetDiffers(sp, p))
        local empty = { settings = {} }
        assert.is_false(E.PresetDiffers(empty, {}))
        assert.is_true(E.PresetDiffers(sp, {}))
    end)

    -- (L2328 decision 9) a value saved equal to its current default reads as unset in the compare only: a field moved
    -- away and back (the setter saves the default) shows no change; per priority, that priority's default counts
    it("compares a value equal to its current default as unset; the potion too (decisions 1 and 9)", function()
        local c = ctx()
        c.pack, c.potion = "t-id", "tonic"
        local sp =
            { settings = { stone = 30 }, packSettings = { ["t-id"] = { depth = 50 }, ["w-id"] = { multi = true } } }
        assert.is_false(E.PresetDiffers(sp, {}, c))
        assert.is_true(E.PresetDiffers(sp, {})) -- no context: raw values
        assert.is_false(E.PresetDiffers({}, { settings = { stone = 30 } }, c)) -- the preset's side alike
        sp.packSettings["w-id"].multi = false -- w-id's default is true: a set value
        assert.is_true(E.PresetDiffers(sp, {}, c))
        sp.packSettings["w-id"].multi = true
        sp.settings.unregistered = 30 -- no registration: compared raw
        assert.is_true(E.PresetDiffers(sp, {}, c))
        sp.settings.unregistered = nil
        for _, v in ipairs({ "tonic", "default" }) do -- the spec's default potion, or the page's "default" entry
            sp.potion = v
            assert.is_false(E.PresetDiffers(sp, {}, c), v)
        end
        sp.potion = "elixir"
        assert.is_true(E.PresetDiffers(sp, {}, c))
        assert.is_false(E.PresetDiffers(sp, { potion = "elixir" }, c))
        assert.is_true(E.PresetDiffers(sp, { potion = "brew" }, c))
        assert.is_true(E.PresetDiffers({}, { potion = "brew" }, c))
    end)

    it("saves, applies and checks the potion with the two layers (decision 1)", function()
        local sp = live()
        sp.potion = "elixir"
        assert.are.equal("elixir", E.SavePreset(sp, "Mine").potion)
        assert.is_true(E.ApplyPreset(sp, "Default", {}, ctx()))
        assert.is_nil(rawget(sp, "potion")) -- unset: the spec's default
        assert.is_true(E.ApplyPreset(sp, "Mine", sp.presets.list.Mine, ctx()))
        assert.are.equal("elixir", sp.potion)
        assert.is_true(E.ValidPreset({ potion = "elixir", store = 2 }))
        assert.is_false(E.ValidPreset({ potion = 3, store = 2 }))
        assert.is_false(E.ValidPreset({ potion = {}, store = 2 }))
    end)

    it("upgrades an older saved copy on apply (a scratch copy: the saved one stays as it was)", function()
        local sp = live()
        local old = { settings = { stone = 40 }, packSettings = { Turret = { depth = 5 } }, store = 1 }
        assert.is_true(E.ApplyPreset(sp, "Old", old, ctx()))
        assert.are.same({ ["t-id"] = { depth = 5 } }, sp.packSettings) -- step 2 moved it onto the id
        assert.are.same({ stone = 40 }, sp.settings)
        assert.are.same({ settings = { stone = 40 }, packSettings = { Turret = { depth = 5 } }, store = 1 }, old)
    end)

    it("refuses an apply whose upgrade cannot run yet, leaving the live values untouched", function()
        local sp = live()
        local before =
            { settings = { stone = 45 }, packSettings = { ["t-id"] = { depth = 20 }, ["w-id"] = { multi = false } } }
        assert.is_false(E.ApplyPreset(sp, "Ancient", { settings = { depth = 10 }, store = 0 }, ctx({})))
        assert.are.same(before.settings, sp.settings)
        assert.are.same(before.packSettings, sp.packSettings)
        assert.is_nil(sp.presets)
    end)

    it("renames and deletes a preset; the selected one follows a rename and falls back to none on a delete", function()
        local sp = live()
        E.SavePreset(sp, "Mine")
        E.SavePreset(sp, "Other")
        sp.presets.selected = "Mine"
        assert.is_true(E.RenamePreset(sp, "Mine", "Ours"))
        assert.is_nil(sp.presets.list.Mine)
        assert.is_table(sp.presets.list.Ours)
        assert.are.equal("Ours", sp.presets.selected)
        assert.is_false(E.RenamePreset(sp, "Missing", "X"))
        assert.is_false(E.RenamePreset(sp, "Ours", "Other")) -- taken
        assert.is_true(E.DeletePreset(sp, "Other"))
        assert.are.equal("Ours", sp.presets.selected)
        assert.is_true(E.DeletePreset(sp, "Ours"))
        assert.is_nil(sp.presets.selected)
        assert.are.same({}, sp.presets.list)
        assert.are.same({ stone = 45 }, sp.settings) -- the live values stay
    end)

    it("walks every saved copy in each store step, each from its own marker", function()
        local sp = {
            settingsStore = 1,
            packSettings = { Turret = { depth = 1 } },
            presets = {
                list = {
                    A = { packSettings = { Weave = { depth = 2 } }, store = 1 },
                    B = { settings = { depth = 3 }, store = 0 },
                    C = { packSettings = { ["t-id"] = { depth = 4 } }, store = 2 },
                },
                selected = "A",
            },
        }
        assert.is_true(E.MigrateStore(sp, ctx()))
        assert.are.same({ ["t-id"] = { depth = 1 } }, sp.packSettings)
        local list = sp.presets.list
        assert.are.same({ packSettings = { ["w-id"] = { depth = 2 } }, store = 2 }, list.A)
        assert.are.same({ ["t-id"] = { depth = 3 }, ["w-id"] = { depth = 3 } }, list.B.packSettings)
        assert.are.equal(2, list.B.store)
        assert.are.same({ packSettings = { ["t-id"] = { depth = 4 } }, store = 2 }, list.C)
        assert.are.equal(1, E.StoreMarker({ settingsStore = 2, presets = { list = { X = { store = 1 } } } }))
        assert.are.equal(2, E.StoreMarker(sp))
    end)

    it("a later store step (a key renamed) reaches the live values and every saved copy", function()
        E.STORE_STEPS[3] = function(sp) -- a test-only step 3: depth -> reach, in every priority's values
            for _, t in pairs(rawget(sp, "packSettings") or {}) do
                t.reach, t.depth = t.depth, nil
            end
            return true
        end
        local sp = live()
        E.SavePreset(sp, "Mine")
        sp.presets.list.Older = { packSettings = { Turret = { depth = 9 } }, store = 1 }
        assert.is_true(E.MigrateStore(sp, ctx()))
        assert.are.equal(3, sp.settingsStore)
        assert.are.same({ ["t-id"] = { reach = 20 }, ["w-id"] = { multi = false } }, sp.packSettings)
        assert.are.same({ ["t-id"] = { reach = 20 }, ["w-id"] = { multi = false } }, sp.presets.list.Mine.packSettings)
        assert.are.equal(3, sp.presets.list.Mine.store)
        assert.are.same({ ["t-id"] = { reach = 9 } }, sp.presets.list.Older.packSettings)
        assert.are.equal(3, sp.presets.list.Older.store)
        -- an apply of an imported copy from before the step upgrades it first
        assert.is_true(E.ApplyPreset(sp, "Imported", { packSettings = { ["w-id"] = { depth = 8 } }, store = 2 }, ctx()))
        assert.are.same({ ["w-id"] = { reach = 8 } }, sp.packSettings)
    end)

    it("checks an imported copy's shape: tables of plain values, a known store marker", function()
        assert.is_true(
            E.ValidPreset({ settings = { a = 1 }, packSettings = { x = { b = "c", d = false } }, store = 2 })
        )
        assert.is_true(E.ValidPreset({ store = 0 }))
        assert.is_false(E.ValidPreset({ settings = { a = {} }, store = 2 }))
        assert.is_false(E.ValidPreset({ packSettings = { x = 1 }, store = 2 }))
        assert.is_false(E.ValidPreset({ packSettings = { x = { y = {} } }, store = 2 }))
        assert.is_false(E.ValidPreset({ settings = {}, store = 3 }))
        assert.is_false(E.ValidPreset({ settings = {}, store = "2" }))
        assert.is_false(E.ValidPreset({ settings = {} }))
        assert.is_false(E.ValidPreset("x"))
        assert.is_false(E.ValidPreset({ settings = { [1] = function() end }, store = 1 }))
    end)
end)
