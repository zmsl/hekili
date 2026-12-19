-- tests/Forever/presets_spec.lua (1.2.0 presets, L2328, presets-owner-page.md): a spec's presets end to end on a
-- headless Warrior (Arms). Saved data from every shipped version loads with its live values untouched (1.2.0 adds no
-- store step; Engine/Settings.lua is the same file at every tag v1.0.0..v1.1.1, so each wrote store marker 2); apply,
-- save, revert, rename and delete round-trip; the built-in Default and a pack's own built-in apply; the saved copies
-- go through the store steps from their own marker at login; /hekili set preset <name>; an AceDB profile copy or
-- reset keeps the presets; Export/Import round-trips, an old-store import upgrading; a switch in combat reaches the
-- simulation's and the belief's settings with no reload.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

local ARMS, ARMS_ID = 100011, "warrior-arms-wowsims"
local ROGUE_SUB = 100043 -- another class's spec: never touched by a Warrior login

local function deepcopy(t)
    if type(t) ~= "table" then
        return t
    end
    local out = {}
    for k, v in pairs(t) do
        out[k] = deepcopy(v)
    end
    return out
end

local function custom(spec, id)
    return { builtIn = false, spec = spec, version = 1, date = 1, lists = {}, profile = "", id = id }
end

local function boot(profile, saved)
    local H = headless.new({
        character = ww.character(),
        pack = ww.PACK,
        saved = saved or { profiles = { Default = profile or {} } },
    })
    assert.are.same({}, H.loadErrors)
    return H, H.Hekili.DB.profile
end

local function value(H, key, pack)
    local sp = H.Hekili.DB.profile.specs[ARMS]
    return H.Hekili.Engine.SettingValue(sp, assert(H.ns.SettingEntry(ARMS, key)), H.ns.PackID(pack or sp.package))
end

local function prints(H)
    local out = {}
    H.Hekili.Print = function(_, s)
        out[#out + 1] = s
    end
    return out
end

-- The saved shape of shipped version `v` (store marker 2 at every tag), with custom values in both layers, a key no
-- registration names any more, a custom priority's own values, and another class's spec.
local VERSIONS = { "1.0.0", "1.0.1", "1.0.2", "1.0.3", "1.0.4", "1.1.0", "1.1.1" }
local function fixture(i)
    return {
        packs = { Mine = custom(ARMS, "custom-mine") },
        specs = {
            [ARMS] = {
                settingsStore = 2,
                potion = "fixture_potion_" .. i,
                settings = { healthstone_health = 40 + i, removed_upstream = "kept" },
                packSettings = {
                    [ARMS_ID] = { wowsims_recklessness = true, wowsims_stance_dance = i % 2 == 0 },
                    ["custom-mine"] = { wowsims_recklessness = i % 2 == 1 },
                },
            },
            [ROGUE_SUB] = {
                settingsStore = 2,
                packSettings = { ["rogue-subtlety-wowsims"] = { snd_minimum_energy = 10 * i } },
            },
        },
    }
end

local function layers(sp)
    return {
        rawget(sp, "settings"),
        rawget(sp, "packSettings"),
        rawget(sp, "settingsStore"),
        rawget(sp, "potion"),
        rawget(sp, "presets"),
    }
end

describe("spec presets", function()
    for i, v in ipairs(VERSIONS) do
        it("loads " .. v .. "'s saved values unchanged (no store step, no preset made)", function()
            local saved = fixture(i)
            local want = deepcopy(saved.specs)
            local H, p = boot(saved)
            for id, sp in pairs(want) do
                assert.are.same(layers(sp), layers(p.specs[id]), v .. " spec " .. id)
            end
            assert.are.equal(40 + i, H.Hekili.State.settings.healthstone_health)
            assert.is_true(H.Hekili.State.settings.wowsims_recklessness)
            -- the upgraded values show as unsaved changes against Default
            assert.are.equal("Default", H.ns.SelectedPreset(ARMS))
            assert.is_true(H.ns.PresetChanged(ARMS))
            -- saving them first, then Default and back, gives the same live values
            assert.are.equal("Mine " .. v, H.ns.SaveSpecPreset(ARMS, "Mine " .. v))
            assert.is_true(H.ns.ApplySpecPreset(ARMS, "Default"))
            assert.is_true(H.ns.ApplySpecPreset(ARMS, "Mine " .. v))
            assert.are.same(layers(want[ARMS]), { unpack(layers(p.specs[ARMS]), 1, 4) })
            assert.are.same({}, H.errors)
        end)
    end

    it("applies, saves, reverts, renames and deletes; Changed follows", function()
        local H, p = boot({})
        local sp, ns = p.specs[ARMS], H.ns
        assert.is_false(ns.PresetChanged(ARMS)) -- nothing set: Default
        assert.is_true(ns.SetSpecSetting(ARMS, "wowsims_recklessness", true))
        assert.is_true(ns.PresetChanged(ARMS))
        assert.are.equal("Burst", ns.SaveSpecPreset(ARMS, "  Burst "))
        assert.are.equal("Burst", ns.SelectedPreset(ARMS))
        assert.is_false(ns.PresetChanged(ARMS))
        assert.is_true(ns.SetSpecSetting(ARMS, "healthstone_health", 55))
        assert.is_true(ns.PresetChanged(ARMS))
        assert.is_true(ns.ApplySpecPreset(ARMS, ns.SelectedPreset(ARMS))) -- Revert
        assert.is_false(ns.PresetChanged(ARMS))
        assert.are.equal(30, H.Hekili.State.settings.healthstone_health)
        assert.is_true(H.Hekili.State.settings.wowsims_recklessness)
        -- Save over the selected one (nil: the selected)
        ns.SetSpecSetting(ARMS, "healthstone_health", 55)
        assert.are.equal("Burst", ns.SaveSpecPreset(ARMS))
        assert.are.same({ healthstone_health = 55 }, sp.presets.list.Burst.settings)
        -- Save on a built-in asks for a name: no name, nothing saved
        ns.ApplySpecPreset(ARMS, "Default")
        local name, err = ns.SaveSpecPreset(ARMS)
        assert.is_nil(name)
        assert.is_string(err)
        -- names: unique in any case, never a built-in's, never empty
        assert.is_string(ns.PresetNameError(ARMS, "burst"))
        assert.is_string(ns.PresetNameError(ARMS, "default"))
        assert.is_string(ns.PresetNameError(ARMS, "   "))
        assert.is_nil(ns.PresetNameError(ARMS, "Burst", "Burst"))
        -- a new name only: an existing one (any case) is refused, never overwritten
        ns.ApplySpecPreset(ARMS, "Burst")
        ns.SetSpecSetting(ARMS, "healthstone_health", 70)
        for _, taken in ipairs({ "Burst", "BURST", " burst" }) do
            assert.is_nil((ns.SaveSpecPreset(ARMS, taken)))
        end
        assert.are.same({ healthstone_health = 55 }, sp.presets.list.Burst.settings)
        -- a name loses control characters and `|` escapes (colours, the drop-down's divider)
        assert.are.equal("Red", ns.SaveSpecPreset(ARMS, "Re\1d|"))
        assert.is_table(sp.presets.list.Red)
        ns.DeleteSpecPreset(ARMS, "Red")
        -- rename keeps the selection; delete of the selected falls back to Default
        ns.ApplySpecPreset(ARMS, "Burst")
        assert.are.equal("Long", ns.RenameSpecPreset(ARMS, "Burst", "Long"))
        assert.are.equal("Long", ns.SelectedPreset(ARMS))
        assert.is_nil((ns.RenameSpecPreset(ARMS, "Long", "DEFAULT")))
        assert.is_false(ns.DeleteSpecPreset(ARMS, "Default")) -- a built-in is never deleted
        assert.is_true(ns.DeleteSpecPreset(ARMS, "Long"))
        assert.are.equal("Default", ns.SelectedPreset(ARMS))
        assert.is_true(ns.PresetChanged(ARMS)) -- the values stay, now unsaved
        assert.is_true(value(H, "wowsims_recklessness"))
        assert.are.same({}, H.errors)
    end)

    it("keeps the priority choice and Disable out of a preset; the potion goes with it (decision 1)", function()
        local H, p = boot({ packs = { Mine = custom(ARMS) } })
        local sp, ns = p.specs[ARMS], H.ns
        sp.potion = "some_potion"
        ns.SaveSpecPreset(ARMS, "A")
        H.Hekili:ActivatePack(ARMS, "Mine")
        sp.enabled = false
        assert.is_false(ns.PresetChanged(ARMS))
        sp.potion = "other_potion"
        assert.is_true(ns.PresetChanged(ARMS))
        ns.ApplySpecPreset(ARMS, "Default")
        assert.are.same({ "Mine", false }, { sp.package, sp.enabled })
        assert.is_nil(rawget(sp, "potion")) -- Default: the spec's own
        ns.ApplySpecPreset(ARMS, "A")
        assert.are.equal("some_potion", sp.potion)
        -- the page's "default" entry, or the spec's own default potion picked, is no change from Default
        ns.ApplySpecPreset(ARMS, "Default")
        sp.potion = "default"
        assert.is_false(ns.PresetChanged(ARMS))
        local options = H.Hekili.Class.specs[ARMS].options
        options.potion, sp.potion = "spec_potion", "spec_potion"
        assert.is_false(ns.PresetChanged(ARMS))
        options.potion = nil
        -- Export and Import carry it
        local hk = H.Hekili
        local name, payload = hk.DeserializePreset(hk.SerializePreset(ARMS, "A"), ARMS)
        assert.are.equal("A (2)", ns.ImportSpecPreset(ARMS, name, payload))
        assert.are.equal("some_potion", sp.presets.list["A (2)"].potion)
        assert.are.same({}, H.errors)
    end)

    -- (decision 9) a field moved away and back saves its default (the setter is unchanged): no unsaved change
    it("counts a value saved equal to its current default as unset when it compares (decision 9)", function()
        local H, p = boot({})
        local ns, E = H.ns, H.Hekili.Engine
        local reck = ns.SettingEntry(ARMS, "wowsims_recklessness")
        ns.SetSpecSetting(ARMS, "healthstone_health", 55)
        ns.SetSpecSetting(ARMS, "healthstone_health", 30)
        ns.SetSpecSetting(ARMS, "wowsims_recklessness", E.SettingDefault(reck, ARMS_ID))
        assert.are.equal(30, p.specs[ARMS].settings.healthstone_health) -- saved, as the setter does
        assert.is_false(ns.PresetChanged(ARMS))
        ns.SetSpecSetting(ARMS, "wowsims_recklessness", not E.SettingDefault(reck, ARMS_ID))
        assert.is_true(ns.PresetChanged(ARMS))
        assert.are.same({}, H.errors)
    end)

    -- (decision 3, no-loss rule) a retired built-in's values reach its successor inside every saved preset too
    it("hands a retired priority's values over inside saved presets, with no live values", function()
        local H, p = boot({})
        local hk = H.Hekili
        p.packs["Retired Test"] =
            { builtIn = true, spec = ARMS, version = 1, date = 1, lists = {}, profile = "", id = "retired-test" }
        local sp = p.specs[ARMS]
        sp.packSettings = nil
        sp.presets = {
            list = { Kept = { packSettings = { ["retired-test"] = { wowsims_recklessness = true } }, store = 2 } },
        }
        hk.Class.retiredPacks["Retired Test"] = true
        hk:RestoreDefaults()
        assert.are.same({ [ARMS_ID] = { wowsims_recklessness = true } }, sp.presets.list.Kept.packSettings)
        assert.are.same({}, H.errors)
    end)

    -- (decision 8) a built-in added later under a name the player saved: theirs is renamed once, values untouched
    it(
        "renames once a saved preset a built-in now names (any case), past a taken number, with one chat line",
        function()
            local H, p = boot({
                specs = {
                    [ARMS] = {
                        presets = {
                            list = {
                                ["test FIGHTS"] = { settings = { healthstone_health = 41 }, store = 2 },
                                ["Test fights (2)"] = { settings = { healthstone_health = 42 }, store = 2 },
                            },
                            selected = "test FIGHTS",
                        },
                    },
                },
            })
            local spec = H.Hekili.Class.specs[ARMS]
            spec:RegisterPreset("Test fights", { packSettings = { [ARMS_ID] = { wowsims_recklessness = true } } })
            local said = prints(H)
            local function mine()
                local out = {}
                for _, s in ipairs(said) do
                    if s:find("test FIGHTS", 1, true) then
                        out[#out + 1] = s
                    end
                end
                return out
            end
            H.Hekili:RestoreDefaults()
            local pr = p.specs[ARMS].presets
            assert.is_nil(pr.list["test FIGHTS"])
            assert.are.same({ settings = { healthstone_health = 41 }, store = 2 }, pr.list["test FIGHTS (3)"])
            assert.are.same({ settings = { healthstone_health = 42 }, store = 2 }, pr.list["Test fights (2)"])
            assert.are.equal("test FIGHTS (3)", pr.selected)
            H.RunTimers(H.ctl.now + 6)
            local lines = mine()
            assert.are.equal(1, #lines)
            assert.truthy(lines[1]:find("test FIGHTS (3)", 1, true), lines[1])
            assert.truthy(lines[1]:find("named |cFFFFD100Test fights|r", 1, true), lines[1]) -- the built-in's label
            H.Hekili:RestoreDefaults() -- once: nothing left to rename
            H.RunTimers(H.ctl.now + 12)
            assert.are.equal(1, #mine())
            rawset(spec, "presets", nil)
            assert.are.same({}, H.errors)
        end
    )

    it("applies a pack's own built-in preset (declared from code, never saved)", function()
        local H, p = boot({})
        local spec = H.Hekili.Class.specs[ARMS]
        spec:RegisterPreset("Test fights", { packSettings = { [ARMS_ID] = { wowsims_recklessness = true } } })
        local ns = H.ns
        assert.are.same(
            { "Default", "Test fights" },
            (function()
                local out = {}
                for i, b in ipairs(ns.BuiltinPresets(ARMS)) do
                    out[i] = b.name
                end
                return out
            end)()
        )
        assert.is_true(ns.ApplySpecPreset(ARMS, ns.MatchPreset(ARMS, "test FIGHTS")))
        assert.are.equal("Test fights", ns.SelectedPreset(ARMS))
        assert.is_true(H.Hekili.State.settings.wowsims_recklessness)
        assert.is_false(ns.PresetChanged(ARMS))
        assert.is_nil(p.specs[ARMS].presets.list["Test fights"]) -- not saved
        assert.is_string(ns.PresetNameError(ARMS, "test fights")) -- a built-in's name is taken
        assert.has_error(function()
            spec:RegisterPreset("Default", {})
        end)
        assert.has_error(function()
            spec:RegisterPreset("Bad", { settings = { x = {} } })
        end)
        rawset(spec, "presets", nil)
    end)

    it("runs the store steps on each saved copy from its own marker at login (a copy keyed by name)", function()
        local H, p = boot({
            specs = {
                [ARMS] = {
                    settingsStore = 2,
                    presets = {
                        list = { Old = { packSettings = { [ww.PACK] = { wowsims_recklessness = true } }, store = 1 } },
                        selected = "Old",
                    },
                },
            },
        })
        local old = p.specs[ARMS].presets.list.Old
        assert.are.equal(2, old.store)
        assert.are.same({ [ARMS_ID] = { wowsims_recklessness = true } }, old.packSettings)
        assert.is_true(H.ns.PresetChanged(ARMS)) -- selected Old, live empty
        assert.is_true(H.ns.ApplySpecPreset(ARMS, "Old"))
        assert.is_true(value(H, "wowsims_recklessness"))
    end)

    it("never gives a new priority an id a saved preset's values hold", function()
        local H, p = boot({
            specs = {
                [ARMS] = { presets = { list = { A = { packSettings = { ["custom-gone"] = { x = 1 } }, store = 2 } } } },
            },
        })
        p.packs.Gone = custom(ARMS)
        assert.are.equal("custom-gone-2", H.ns.PackID("Gone"))
    end)

    describe("/hekili set preset", function()
        it("applies by name in any case, a built-in by its English name, and says so", function()
            local H = boot({})
            local out = prints(H)
            H.ns.SetSpecSetting(ARMS, "wowsims_recklessness", true)
            H.ns.SaveSpecPreset(ARMS, "My Raid  Night")
            H.ns.ApplySpecPreset(ARMS, "Default")
            H.Hekili:CmdLine("set preset   my raid  night ")
            assert.are.equal("My Raid  Night", H.ns.SelectedPreset(ARMS))
            assert.is_true(H.Hekili.State.settings.wowsims_recklessness)
            assert.truthy(out[#out]:find("My Raid  Night", 1, true))
            assert.falsy(out[#out]:find("discarded", 1, true))
            H.Hekili:CmdLine("set preset default")
            assert.are.equal("Default", H.ns.SelectedPreset(ARMS))
            assert.is_false(H.Hekili.State.settings.wowsims_recklessness)
            assert.are.same({}, H.errors)
        end)

        it("applies over unsaved changes and says they were discarded", function()
            local H = boot({})
            local out = prints(H)
            H.ns.SetSpecSetting(ARMS, "healthstone_health", 44)
            H.Hekili:CmdLine("set preset Default")
            assert.are.equal(30, H.Hekili.State.settings.healthstone_health)
            assert.truthy(out[#out]:find("unsaved changes discarded", 1, true))
        end)

        it("lists the presets for an unknown name, changing nothing", function()
            local H = boot({})
            local out = prints(H)
            H.ns.SetSpecSetting(ARMS, "healthstone_health", 44)
            H.ns.SaveSpecPreset(ARMS, "Mine")
            H.Hekili:CmdLine("set preset nope")
            assert.truthy(out[#out]:find("nope", 1, true))
            assert.truthy(out[#out]:find("Default, Mine", 1, true))
            assert.are.equal(44, H.Hekili.State.settings.healthstone_health)
        end)

        it("is in /hekili help", function()
            local H = boot({})
            local out = prints(H)
            H.Hekili:CmdLine("help")
            assert.truthy(table.concat(out, "\n"):find("/hek set preset", 1, true))
        end)

        it("switches in combat with no reload: the simulation's and the belief's settings follow", function()
            local H = boot({})
            H.ns.SetSpecSetting(ARMS, "wowsims_recklessness", true)
            H.ns.SaveSpecPreset(ARMS, "Reck")
            H.ns.ApplySpecPreset(ARMS, "Default")
            H.ctl.combat = true
            assert.is_true(headless.cycle(H, H.ctl.now + 1))
            assert.is_false(H.Hekili.State.settings.wowsims_recklessness)
            H.Hekili:CmdLine("set preset reck")
            assert.is_true(H.Hekili.State.settings.wowsims_recklessness) -- the sim's (Engine.effective)
            assert.is_true(H.ns.VirtualStateInternal.def.settings.wowsims_recklessness) -- the belief's copy
            assert.is_true(headless.cycle(H, H.ctl.now + 1))
            assert.are.same({}, H.errors)
        end)
    end)

    it("keeps the presets through an AceDB profile copy and reset", function()
        local H, p = boot({})
        local hk = H.Hekili
        H.ns.SetSpecSetting(ARMS, "wowsims_recklessness", true)
        H.ns.SaveSpecPreset(ARMS, "Keep")
        p.specs[ROGUE_SUB] = { presets = { list = { Theirs = { store = 2 } } } }
        local want = deepcopy(p.specs[ARMS].presets.list)
        hk.DB:SetProfile("Copy")
        hk.DB:CopyProfile("Default")
        assert.are.same(want, hk.DB.profile.specs[ARMS].presets.list)
        assert.are.equal("Keep", H.ns.SelectedPreset(ARMS))
        hk.DB:ResetProfile()
        local sp = hk.DB.profile.specs[ARMS]
        assert.are.same(want, sp.presets.list)
        assert.is_nil(sp.presets.selected) -- the live values are the defaults again: Default
        assert.is_nil(next(rawget(sp, "packSettings") or {}))
        assert.is_false(hk.State.settings.wowsims_recklessness)
        assert.are.same({ Theirs = { store = 2 } }, hk.DB.profile.specs[ROGUE_SUB].presets.list)
        assert.is_true(H.ns.ApplySpecPreset(ARMS, "Keep"))
        assert.is_true(hk.State.settings.wowsims_recklessness)
        assert.are.same({}, H.errors)
    end)

    it("exports and imports a preset (the priorities' encoding); an old-store import upgrades", function()
        local H = boot({})
        local hk, ns = H.Hekili, H.ns
        ns.SetSpecSetting(ARMS, "wowsims_recklessness", true)
        ns.SetSpecSetting(ARMS, "healthstone_health", 41)
        ns.SaveSpecPreset(ARMS, "Out")
        local s = hk.SerializePreset(ARMS, "Out")
        assert.are.equal("Hekili:", s:sub(1, 7))
        local name, payload = hk.DeserializePreset(s, ARMS)
        assert.are.equal("Out", name)
        assert.are.equal("Out (2)", ns.ImportSpecPreset(ARMS, name, payload))
        local sp = hk.DB.profile.specs[ARMS]
        assert.are.same(sp.presets.list.Out, sp.presets.list["Out (2)"])
        assert.are.equal("Out", ns.SelectedPreset(ARMS)) -- an import is not applied
        -- a built-in exports too
        local dn, dp = hk.DeserializePreset(hk.SerializePreset(ARMS, "Default"), ARMS)
        assert.are.equal("Default", dn)
        assert.are.equal("Default (2)", ns.ImportSpecPreset(ARMS, dn, dp))
        -- an old store's export (keyed by priority name, marker 1) is upgraded on import
        local old = { settings = {}, packSettings = { [ww.PACK] = { wowsims_stance_dance = false } }, store = 1 }
        assert.are.equal("Old", ns.ImportSpecPreset(ARMS, "Old", old))
        assert.are.same({ [ARMS_ID] = { wowsims_stance_dance = false } }, sp.presets.list.Old.packSettings)
        assert.are.equal(2, sp.presets.list.Old.store)
        -- refused: not a preset, another spec's, a bad payload
        assert.is_nil((hk.DeserializePreset("Hekili:nonsense", ARMS)))
        assert.is_nil((hk.DeserializePreset(hk.SerializeActionPack(ww.PACK), ARMS)))
        assert.is_nil((hk.DeserializePreset(s, 100012)))
        -- another class's preset (a Rogue's share key) is refused on the Warrior
        local LibStub = H.env.LibStub
        local LD, AS = LibStub("LibDeflate"), LibStub("AceSerializer-3.0")
        local rogue = "Hekili:"
            .. LD:EncodeForPrint(LD:CompressDeflate(AS:Serialize({
                type = "preset",
                name = "Theirs",
                spec = "ROGUE:subtlety",
                payload = { settings = {}, packSettings = {}, store = 2 },
            })))
        assert.is_nil((hk.DeserializePreset(rogue, ARMS)))
        assert.is_nil((ns.ImportSpecPreset(ARMS, "Bad", { settings = { x = {} }, store = 2 })))
        local none, why = ns.ImportSpecPreset(ARMS, "Future", { settings = {}, store = 99 })
        assert.is_nil(none)
        assert.truthy(why:find("newer Hekili", 1, true), why) -- (review M8) not "This is not a preset."
        assert.are.same({}, H.errors)
    end)

    -- (review M2) an import is a trust boundary: a value of an unknown setting or of another type than the
    -- registration's default is dropped, after the store steps (a renamed key is known by its new name)
    it("drops an imported value of an unknown setting or the wrong type, and counts them", function()
        local H, p = boot({})
        local name, why, dropped = H.ns.ImportSpecPreset(ARMS, "Odd", {
            settings = { healthstone_health = "high", made_up = 1, healing_potion_health = 20 },
            packSettings = { [ARMS_ID] = { wowsims_recklessness = 1, wowsims_stance_dance = true, nope = true } },
            store = 2,
        })
        assert.are.equal("Odd", name)
        assert.is_nil(why)
        assert.are.equal(4, dropped)
        local got = p.specs[ARMS].presets.list.Odd
        assert.are.same({ healing_potion_health = 20 }, got.settings)
        assert.are.same({ [ARMS_ID] = { wowsims_stance_dance = true } }, got.packSettings)
        assert.are.equal(0, select(3, H.ns.ImportSpecPreset(ARMS, "Fine", { settings = {}, store = 2 })))
        assert.are.same({}, H.errors)
    end)

    -- (review M4) a built-in preset's label resolves client spell tokens, as a priority's label does
    it("labels a built-in preset with its spell tokens resolved", function()
        local H = boot({})
        local spec = H.Hekili.Class.specs[ARMS]
        spec:RegisterPreset("Token fights", {})
        local PL = H.env.LibStub("AceLocale-3.0"):GetLocale(H.ns.PackAddon, true)
        rawset(PL, "Token fights", "{spell:12294} fights")
        local resolve = H.Hekili.ResolveTokens
        H.Hekili.ResolveTokens = function(_, text)
            return (text:gsub("{spell:%d+}", "Strike")), false
        end
        assert.are.equal("Strike fights", H.ns.PresetLabel("Token fights"))
        H.Hekili.ResolveTokens = function()
            return "", true -- the client has not the name yet: the key stands
        end
        assert.are.equal("Token fights", H.ns.PresetLabel("Token fights"))
        H.Hekili.ResolveTokens = resolve
        rawset(PL, "Token fights", nil)
        rawset(spec, "presets", nil)
    end)

    -- (review M6) an author's mistake fails at load: a name taken (any case), a setting or priority not registered
    it("refuses a duplicate built-in name or an unknown setting or priority", function()
        local H = boot({})
        local spec = H.Hekili.Class.specs[ARMS]
        spec:RegisterPreset("Twice", { settings = { healthstone_health = 40 } })
        for _, bad in ipairs({
            { "twice", {} },
            { "Unknown setting", { settings = { made_up = 1 } } },
            { "Unknown in a priority", { packSettings = { [ARMS_ID] = { made_up = true } } } },
            { "Unknown priority", { packSettings = { ["no-such-id"] = { wowsims_recklessness = true } } } },
        }) do
            assert.has_error(function()
                spec:RegisterPreset(bad[1], bad[2])
            end, nil, bad[1])
        end
        assert.are.equal(1, #rawget(spec, "presets"))
        rawset(spec, "presets", nil)
    end)

    describe("the settings page's Preset row", function()
        local H, AceGUI, P, asked, answer
        local function render()
            local page = AceGUI:Create("HekiliSettingsPage")
            page:SetCustomData(ARMS)
            page:SetWidth(700)
            return page, page.picker
        end
        before_each(function()
            H = boot({})
            AceGUI = H.env.LibStub("AceGUI-3.0")
            P = H.ns.SettingsPage
            asked = {}
            answer = nil
            P.RealAsk = P.RealAsk or P.Ask
            P.Ask = function(kind, text, default, fn)
                asked[#asked + 1] = { kind, text, default }
                if fn and answer ~= false then
                    fn(answer)
                end
            end
        end)

        it(
            "is the header's third labelled row, with the built-ins locked above a line and the player's under it",
            function()
                H.ns.SaveSpecPreset(ARMS, "Mine")
                local page, w = render()
                local header = page.children[1]
                assert.are.equal("HekiliSpecHeader", header.type)
                assert.are.equal(3, #header.rows)
                assert.are.equal(w, header.rows[3].children[1])
                local n = page.presetNode
                assert.are.same({ "Default", H.ns.UIKit.DIVIDER, "Mine" }, n.order)
                assert.truthy(n.list.Default:find("Padlock", 1, true))
                assert.are.equal("Mine", n.value)
                assert.is_false(n.canSave)
                assert.is_nil(n.menu[2].disabled) -- Rename: the player's own
                AceGUI:Release(page)
                assert.are.same({}, H.errors)
            end
        )

        it("follows the potion: a pick on the page says changed, an apply shows the preset's", function()
            H.Hekili.Engine.Registry.PotionList().test_potion = "Test Potion" -- headless lists only "default"
            H.Hekili:EmbedSpecOptions() -- the spec names the potion's setter (Hekili:SetSpecOption) reads
            local page, w = render()
            local potion
            for _, f in ipairs(page.fields) do
                if f.node.key == "potion" then
                    potion = f.widget
                end
            end
            potion:Fire("OnValueChanged", "test_potion")
            assert.is_true(page.presetNode.canSave)
            assert.are.equal("Mine", H.ns.SaveSpecPreset(ARMS, "Mine"))
            H.ns.ApplySpecPreset(ARMS, "Default")
            assert.are.equal("default", potion:GetValue())
            w:Fire("OnValueChanged", "Mine")
            assert.are.equal("test_potion", potion:GetValue())
            assert.is_false(page.presetNode.canSave)
            AceGUI:Release(page)
            assert.are.same({}, H.errors)
        end)

        it("follows a field edit: the selected entry says changed, Save and Revert act", function()
            local page, w = render()
            assert.is_true(w.save.button.disabled)
            H.ns.SetSpecSetting(ARMS, "healthstone_health", 42) -- elsewhere (chat): the hook refreshes the page
            assert.is_true(page.presetNode.canSave)
            assert.truthy(page.presetNode.list.Default:find("changed", 1, true))
            assert.is_false(w.save.button.disabled or false)
            AceGUI:Release(page)
        end)

        it("asks a name when saving on a built-in; asks before applying over unsaved changes", function()
            local page, w = render()
            H.ns.SetSpecSetting(ARMS, "wowsims_recklessness", true)
            answer = "  Burst "
            w:Fire("OnSave")
            assert.are.equal("name", asked[1][1])
            assert.are.equal("Burst", H.ns.SelectedPreset(ARMS))
            AceGUI:Release(page)
            page, w = render()
            H.ns.SetSpecSetting(ARMS, "healthstone_health", 42)
            answer = false -- the question left unanswered: nothing applied, the drop-down back on the selected one
            w:Fire("OnValueChanged", "Default")
            assert.are.equal("confirm", asked[2][1])
            assert.are.equal("Burst", w:GetValue())
            assert.are.equal(42, H.Hekili.State.settings.healthstone_health)
            answer = nil -- accepted
            w:Fire("OnValueChanged", "Default")
            assert.are.equal("Default", H.ns.SelectedPreset(ARMS))
            assert.are.equal(30, H.Hekili.State.settings.healthstone_health)
            assert.is_false(H.Hekili.State.settings.wowsims_recklessness)
            AceGUI:Release(page)
            -- no unsaved changes: a pick applies at once
            page, w = render()
            w:Fire("OnValueChanged", "Burst")
            assert.are.equal(3, #asked)
            assert.is_true(H.Hekili.State.settings.wowsims_recklessness)
            AceGUI:Release(page)
            assert.are.same({}, H.errors)
        end)

        -- the questions themselves (P.Ask) on a client-shaped StaticPopup (Blizzard_StaticPopup, Forever 1.60.1): OnShow
        -- (dialog, data) fills and selects the box, Accept and Enter in the box run the answer once, `show` has Close only
        it("asks through the client's popup: a box for names and text, Enter accepts, a confirm has none", function()
            local env, shown = H.env, nil
            local function newDialog(which)
                local box = { text = "" }
                local dialog = { which = which }
                function box:SetText(t)
                    self.text = t
                end
                function box:GetText()
                    return self.text
                end
                function box:HighlightText() end
                function box:SetFocus() end
                function box:GetParent()
                    return dialog
                end
                function dialog:GetEditBox()
                    return box
                end
                function dialog:SetFrameStrata(v)
                    self.strata = v
                end
                function dialog:SetFrameLevel() end
                function dialog:Hide()
                    self.hidden = true
                end
                return dialog, box
            end
            rawset(env, "StaticPopup_Show", function(which, text)
                local info = env.StaticPopupDialogs[which]
                local dialog, box = newDialog(which)
                shown = { which = which, text = text, info = info, dialog = dialog, box = box }
                info.OnShow(dialog, nil)
            end)
            local got = {}
            local Ask = P.RealAsk
            Ask("name", "Name it:", "Old", function(v)
                got[#got + 1] = v
            end)
            assert.are.equal("Name it:", shown.text)
            assert.is_truthy(shown.info.hasEditBox)
            assert.are.equal("Old", shown.box.text)
            assert.are.equal("TOOLTIP", shown.dialog.strata) -- over the options window
            assert.are.equal("ACCEPT", shown.info.button1)
            shown.box:SetText("New")
            shown.info.EditBoxOnEnterPressed(shown.box, nil)
            assert.is_true(shown.dialog.hidden)
            assert.are.same({ "New" }, got)
            Ask("paste", "Paste:", "", function(v)
                got[#got + 1] = v
            end)
            shown.box:SetText("Hekili:x")
            assert.is_nil(shown.info.OnAccept(shown.dialog, nil)) -- nil: the client hides the dialog
            assert.are.same({ "New", "Hekili:x" }, got)
            Ask("show", "Copy:", "Hekili:y")
            assert.are.equal("Hekili:y", shown.box.text)
            assert.are.same({ "CLOSE", nil }, { shown.info.button1, shown.info.button2 })
            shown.info.OnAccept(shown.dialog, nil) -- Close runs nothing
            assert.are.equal(2, #got)
            Ask("confirm", "Sure?", nil, function()
                got[#got + 1] = "yes"
            end)
            assert.is_falsy(shown.info.hasEditBox)
            assert.are.equal("HEKILI_PRESET_CONFIRM", shown.which)
            shown.info.OnAccept(shown.dialog, nil)
            assert.are.same({ "New", "Hekili:x", "yes" }, got)
            rawset(env, "StaticPopup_Show", nil)
        end)

        -- (review I1, no-loss) right after the upgrade every older value is an unsaved change to Default: Revert asks
        it("asks before Revert discards unsaved changes: Cancel keeps every value, OK reverts", function()
            H.ns.SetSpecSetting(ARMS, "wowsims_recklessness", true)
            H.ns.SetSpecSetting(ARMS, "healthstone_health", 44)
            local page, w = render()
            answer = false -- Cancel
            w:Fire("OnRevert")
            assert.are.equal(1, #asked)
            assert.are.equal("confirm", asked[1][1])
            assert.is_true(H.Hekili.State.settings.wowsims_recklessness)
            assert.are.equal(44, H.Hekili.State.settings.healthstone_health)
            assert.is_true(H.ns.PresetChanged(ARMS))
            answer = nil -- OK
            w:Fire("OnRevert")
            assert.are.equal(2, #asked)
            assert.is_false(H.Hekili.State.settings.wowsims_recklessness)
            assert.are.equal(30, H.Hekili.State.settings.healthstone_health)
            assert.is_false(H.ns.PresetChanged(ARMS))
            AceGUI:Release(page)
            assert.are.same({}, H.errors)
        end)

        it("says how many imported values it dropped (review M2)", function()
            local page, w = render()
            local LibStub = H.env.LibStub
            local LD, AS = LibStub("LibDeflate"), LibStub("AceSerializer-3.0")
            local text = "Hekili:"
                .. LD:EncodeForPrint(LD:CompressDeflate(AS:Serialize({
                    type = "preset",
                    name = "Odd",
                    spec = H.Hekili.Engine.Registry.SpecShareKey(ARMS),
                    payload = { settings = { healthstone_health = "high", made_up = 1 }, store = 2 },
                })))
            local out = prints(H)
            answer = text
            w:Fire("OnMenu", "import")
            assert.are.same({ "Odd" }, H.ns.PresetNames(ARMS))
            assert.are.equal(1, #out)
            assert.truthy(out[1]:find("Odd", 1, true), out[1])
            assert.truthy(out[1]:find("2", 1, true), out[1])
            AceGUI:Release(page)
            assert.are.same({}, H.errors)
        end)

        it("reverts, saves as new, renames, deletes, exports and imports from the menu", function()
            local page, w = render()
            local function menu(key, a)
                answer = a
                w:Fire("OnMenu", key)
            end
            H.ns.SetSpecSetting(ARMS, "healthstone_health", 50)
            menu("saveas", "Fifty")
            assert.are.equal("Fifty", H.ns.SelectedPreset(ARMS))
            H.ns.SetSpecSetting(ARMS, "healthstone_health", 60)
            w:Fire("OnRevert")
            assert.are.equal("confirm", asked[#asked][1]) -- over unsaved changes: asked first (review I1)
            assert.are.equal(50, H.Hekili.State.settings.healthstone_health)
            menu("rename", "Half")
            assert.are.equal("Fifty", asked[#asked][3]) -- the box holds the old name
            assert.are.equal("Half", H.ns.SelectedPreset(ARMS))
            menu("export")
            local text = asked[#asked][3]
            assert.are.equal("show", asked[#asked][1])
            menu("import", text)
            assert.are.same({ "Half", "Half (2)" }, H.ns.PresetNames(ARMS))
            menu("delete")
            assert.are.equal("confirm", asked[#asked][1])
            assert.are.same({ "Half (2)" }, H.ns.PresetNames(ARMS))
            assert.are.equal("Default", H.ns.SelectedPreset(ARMS))
            assert.are.equal(50, H.Hekili.State.settings.healthstone_health) -- a delete keeps the values
            local out = prints(H)
            menu("import", "not a preset")
            assert.are.equal(1, #out)
            AceGUI:Release(page)
            assert.are.same({}, H.errors)
        end)
    end)
end)
