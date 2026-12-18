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
    return { rawget(sp, "settings"), rawget(sp, "packSettings"), rawget(sp, "settingsStore"), rawget(sp, "presets") }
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
            assert.are.same(layers(want[ARMS]), { unpack(layers(p.specs[ARMS]), 1, 3) })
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

    it("keeps the priority choice, Disable and the potion out of a preset", function()
        local H, p = boot({ packs = { Mine = custom(ARMS) } })
        local sp, ns = p.specs[ARMS], H.ns
        ns.SaveSpecPreset(ARMS, "A")
        H.Hekili:ActivatePack(ARMS, "Mine")
        sp.enabled, sp.potion = false, "some_potion"
        ns.ApplySpecPreset(ARMS, "Default")
        assert.are.same({ "Mine", false, "some_potion" }, { sp.package, sp.enabled, sp.potion })
    end)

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
        assert.is_nil((ns.ImportSpecPreset(ARMS, "Bad", { settings = { x = {} }, store = 2 })))
        assert.is_nil((ns.ImportSpecPreset(ARMS, "Future", { settings = {}, store = 99 })))
        assert.are.same({}, H.errors)
    end)
end)
