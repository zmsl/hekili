-- tests/Forever/settings_migration_spec.lua (1.0.0 settings, lane A fix round 3; owner 2026-11-29: "as long as we're
-- thoroughly testing all permutations of migration"): the settings store keeps a priority's values under its stable id
-- (ns.PackID), never its display name. Each case boots a headless Warrior (Arms) on a saved profile and checks that no
-- value the player set is lost or lands under another priority, and that nothing is read from a stale key.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

local ARMS, PROT = 100011, 100013
local ARMS_ID, PROT_ID = "warrior-arms-wowsims", "warrior-protection-wowsims"

local function boot(profile, character)
    local H = headless.new({
        character = (character or ww).character(),
        pack = character and character.PACK or ww.PACK,
        saved = { profiles = { Default = profile or {} } },
    })
    assert.are.same({}, H.loadErrors)
    return H, H.Hekili.DB.profile
end

local function custom(spec)
    return { builtIn = false, spec = spec, version = 1, date = 1, lists = {}, profile = "" }
end

-- the value in force of setting `key` on spec `id` under priority `name` (the store's read, by the priority's id)
local function value(H, id, key, name)
    local sp = H.Hekili.DB.profile.specs[id]
    return H.Hekili.Engine.SettingValue(sp, assert(H.ns.SettingEntry(id, key)), H.ns.PackID(name or sp.package))
end

-- the keys of a spec's packSettings, sorted
local function keys(sp)
    local out = {}
    for k in pairs(rawget(sp, "packSettings") or {}) do
        out[#out + 1] = k
    end
    table.sort(out)
    return out
end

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

describe("the settings store's migration matrix", function()
    it("(a) a pre-store profile (values flat on the spec) runs steps 1 and 2: each priority's id holds them", function()
        local H, p = boot({
            packs = { Mine = custom(ARMS) },
            specs = { [ARMS] = { settings = { wowsims_recklessness = true, healthstone_health = 45 } } },
        })
        local sp = p.specs[ARMS]
        assert.are.equal(2, sp.settingsStore)
        assert.are.same({ "custom-mine", ARMS_ID }, keys(sp))
        assert.are.same({ healthstone_health = 45 }, sp.settings) -- a common value stays on the spec
        assert.is_true(value(H, ARMS, "wowsims_recklessness"))
        assert.is_true(value(H, ARMS, "wowsims_recklessness", "Mine"))
        assert.are.equal(45, H.Hekili.State.settings.healthstone_health)
        assert.is_true(H.Hekili.State.settings.wowsims_recklessness)
    end)

    it("(b) a profile this branch wrote (step 1, keyed by name) runs step 2 only: the values onto the ids", function()
        local H, p = boot({
            packs = { Mine = custom(ARMS) },
            specs = {
                [ARMS] = {
                    settingsStore = 1,
                    settings = { healthstone_health = 45 },
                    packSettings = {
                        [ww.PACK] = { wowsims_recklessness = true },
                        Mine = { wowsims_stance_dance = true },
                    },
                },
            },
        })
        local sp = p.specs[ARMS]
        assert.are.equal(2, sp.settingsStore)
        assert.are.same({ "custom-mine", ARMS_ID }, keys(sp)) -- no name key left to read
        assert.are.same({ wowsims_recklessness = true }, sp.packSettings[ARMS_ID])
        assert.are.same({ wowsims_stance_dance = true }, sp.packSettings["custom-mine"])
        assert.is_true(value(H, ARMS, "wowsims_recklessness"))
        assert.is_false(value(H, ARMS, "wowsims_stance_dance")) -- Arms's own: the default, not Mine's
        assert.is_true(value(H, ARMS, "wowsims_stance_dance", "Mine"))
        assert.are.equal(45, H.Hekili.State.settings.healthstone_health)
    end)

    it("(c) a renamed custom priority keeps its id, so its values; nothing moves", function()
        local H, p = boot({ packs = { Mine = custom(ARMS) } })
        local sp = p.specs[ARMS]
        H.Hekili:ActivatePack(ARMS, "Mine")
        assert.is_true(H.ns.SetSpecSetting(ARMS, "wowsims_recklessness", true))
        local before = deepcopy(sp.packSettings)
        H.ns.RenamePack("Mine", "Renamed")
        H.Hekili:SettingsChanged()
        assert.are.same(before, sp.packSettings)
        assert.are.equal("Renamed", sp.package)
        assert.are.equal("custom-mine", H.ns.PackID("Renamed"))
        assert.is_true(H.Hekili.State.settings.wowsims_recklessness)
        -- a new priority under the old name is another priority: a new id, none of the renamed one's values
        p.packs.Mine = custom(ARMS)
        assert.are.equal("custom-mine-2", H.ns.PackID("Mine"))
        assert.is_false(value(H, ARMS, "wowsims_recklessness", "Mine"))
    end)

    it("(d) a duplicated priority gets a new id and a copy of the values; each then keeps its own", function()
        local H, p = boot({})
        local sp = p.specs[ARMS]
        assert.is_true(H.ns.SetSpecSetting(ARMS, "wowsims_recklessness", true))
        local copy = deepcopy(p.packs[ww.PACK])
        H.ns.CopyPack(ww.PACK, "Arms (wowsims.com) (2)", copy)
        local id = H.ns.PackID("Arms (wowsims.com) (2)")
        assert.are.equal("custom-arms-wowsims-com-2", id)
        assert.are.same({ wowsims_recklessness = true }, sp.packSettings[id])
        assert.is_true(H.Hekili.Engine.SetSetting(sp, H.ns.SettingEntry(ARMS, "wowsims_recklessness"), id, false))
        assert.is_true(value(H, ARMS, "wowsims_recklessness")) -- the original's stays
        assert.is_false(p.packs["Arms (wowsims.com) (2)"].builtIn)
    end)

    it(
        "(e) an import keeps the id it carries unless taken; over an existing name only that priority's own id keeps its values",
        function()
            local H, p = boot({ packs = { Mine = custom(ARMS), Other = custom(ARMS) } })
            local sp = p.specs[ARMS]
            local E = H.Hekili.Engine
            local reck = H.ns.SettingEntry(ARMS, "wowsims_recklessness")
            E.SetSetting(sp, reck, H.ns.PackID("Mine"), true)
            E.SetSetting(sp, reck, H.ns.PackID("Other"), true)
            -- the same priority again (an export of Mine) over Mine: its id, so its values, stay
            local again = deepcopy(p.packs.Mine)
            H.ns.ImportPack("Mine", again)
            assert.are.equal("custom-mine", H.ns.PackID("Mine"))
            assert.is_true(value(H, ARMS, "wowsims_recklessness", "Mine"))
            -- an export made before 1.0.0 carries no id: over Mine it is Mine from before ids, so Mine's id and values
            -- stay (S9-2, FABLE-FOR-OWNER ruling)
            local preID = deepcopy(p.packs.Mine)
            preID.id = nil
            H.ns.ImportPack("Mine", preID)
            assert.are.equal("custom-mine", H.ns.PackID("Mine"))
            assert.is_true(value(H, ARMS, "wowsims_recklessness", "Mine"))
            -- another priority (Other's export) over Other's name... under a new name: Other's id is taken, so a new one
            local otherCopy = deepcopy(p.packs.Other)
            H.ns.ImportPack("Third", otherCopy)
            assert.are.equal("custom-third", H.ns.PackID("Third"))
            assert.is_false(value(H, ARMS, "wowsims_recklessness", "Third"))
            assert.is_true(value(H, ARMS, "wowsims_recklessness", "Other"))
            -- a different priority over Other's name: Other is replaced, its values go with it (as a delete)
            H.ns.ImportPack("Other", deepcopy(p.packs.Third))
            assert.are.equal("custom-other-2", H.ns.PackID("Other")) -- Third's id is taken: a fresh one
            assert.is_false(value(H, ARMS, "wowsims_recklessness", "Other"))
            assert.is_nil(rawget(sp.packSettings, "custom-other")) -- the replaced priority's values went with it
            -- a built-in's export (its id is the built-in's) never takes the built-in's id
            local builtin = deepcopy(p.packs[ww.PACK])
            builtin.builtIn = false
            H.ns.ImportPack("Arms Import", builtin)
            assert.are.equal("custom-arms-import", H.ns.PackID("Arms Import"))
            -- another class's built-in id (an export of Paladin Protection on this Warrior): not in this class's
            -- taken ids, so only ImportPack's `custom-` pattern refuses it (R3-M1)
            local paladin = deepcopy(p.packs.Mine)
            paladin.id = "paladin-protection-wowsims"
            H.ns.ImportPack("Paladin Import", paladin)
            assert.are.equal("custom-paladin-import", H.ns.PackID("Paladin Import"))
            assert.are.same(
                { "custom-mine" },
                (function()
                    local out = {}
                    for _, k in ipairs(keys(sp)) do
                        if sp.packSettings[k].wowsims_recklessness then
                            out[#out + 1] = k
                        end
                    end
                    return out
                end)()
            )
        end
    )

    it(
        "(e2) an import over a built-in's name is a custom priority; the built-in's values stay and return with it",
        function()
            local H, p = boot({})
            local hk, sp = H.Hekili, p.specs[ARMS]
            assert.is_true(H.ns.SetSpecSetting(ARMS, "wowsims_recklessness", true))
            -- id-less (an export from before ids) and carried-id (a 1.0.0 export of the built-in) alike
            for _, id in ipairs({ false, ARMS_ID }) do
                local copy = deepcopy(p.packs[ww.PACK])
                copy.builtIn, copy.id = false, id or nil
                H.ns.ImportPack(ww.PACK, copy)
                assert.are.equal("custom-arms-wowsims-com", H.ns.PackID(ww.PACK)) -- a built-in's id is never an import's
                assert.is_true(rawget(sp.packSettings, ARMS_ID).wowsims_recklessness) -- kept under the built-in's id
                -- the import's version is its own date (the import UI), so the next RestoreDefaults decodes the built-in
                copy.version = copy.version + 1
                copy.date = copy.version
                hk:RestoreDefaults()
                assert.are.equal(ARMS_ID, H.ns.PackID(ww.PACK))
                assert.is_true(value(H, ARMS, "wowsims_recklessness"))
                assert.is_true(hk.State.settings.wowsims_recklessness)
            end
        end
    )

    it("(e3) an id-less import of another spec over a priority's name is another priority: Mine's values go", function()
        local H, p = boot({ packs = { Mine = custom(ARMS) } })
        local sp = p.specs[ARMS]
        H.Hekili.Engine.SetSetting(sp, H.ns.SettingEntry(ARMS, "wowsims_recklessness"), H.ns.PackID("Mine"), true)
        H.ns.ImportPack("Mine", custom(PROT))
        assert.are_not.equal("custom-mine", H.ns.PackID("Mine"))
        assert.are.same({}, keys(sp)) -- as a replace by a different priority (a delete), not an orphan under Mine's id
    end)

    it("(f) a retired built-in's values go to its successor by id, with or without values of its own", function()
        local H, p = boot({})
        local hk, sp = H.Hekili, p.specs[ARMS]
        p.packs["Old (test)"] = { builtIn = true, spec = ARMS, version = 1, date = 1, lists = {}, profile = "" }
        hk.Class.retiredPacks["Old (test)"] = true
        local old = H.ns.PackID("Old (test)")
        local E, reck = hk.Engine, H.ns.SettingEntry(ARMS, "wowsims_recklessness")
        local stance = H.ns.SettingEntry(ARMS, "wowsims_stance_dance")
        E.SetSetting(sp, reck, old, true)
        E.SetSetting(sp, stance, old, true)
        E.SetSetting(sp, stance, ARMS_ID, false) -- the successor's own value wins
        sp.package = "Old (test)"
        hk:RestoreDefaults()
        assert.are.equal(ww.PACK, sp.package)
        assert.are.same({ ARMS_ID }, keys(sp))
        assert.are.same({ wowsims_recklessness = true, wowsims_stance_dance = false }, sp.packSettings[ARMS_ID])
        assert.is_true(hk.State.settings.wowsims_recklessness)
        -- (without a successor: tests/Forever/retired_packs_spec.lua "the retire hand-over when the spec's default
        -- retires too", both walk orders)
    end)

    it("(h) a deleted priority's values go with it; a new one of that name starts on the defaults", function()
        local H, p = boot({ packs = { Mine = custom(ARMS) } })
        local sp = p.specs[ARMS]
        H.Hekili.Engine.SetSetting(sp, H.ns.SettingEntry(ARMS, "wowsims_recklessness"), H.ns.PackID("Mine"), true)
        H.ns.DeletePack("Mine")
        assert.are.same({}, keys(sp))
        p.packs.Mine = custom(ARMS)
        assert.is_false(value(H, ARMS, "wowsims_recklessness", "Mine"))
    end)

    it("(i) two specs sharing a display name (Warrior and Paladin Protection) keep their values apart", function()
        local pw = require("Forever.helpers.paladin_world")
        local PAL = pw.Protection.SPEC or 100022
        local profile = {
            specs = {
                [PROT] = { settingsStore = 1, packSettings = { ["Protection (wowsims.com)"] = { probe_w = 1 } } },
                [PAL] = { settingsStore = 1, packSettings = { ["Protection (wowsims.com)"] = { probe_p = 2 } } },
            },
        }
        local H, p = boot(deepcopy(profile))
        assert.are.same({ [PROT_ID] = { probe_w = 1 } }, p.specs[PROT].packSettings)
        -- the Paladin's spec waits for its own class: untouched, not moved under the Warrior's id
        assert.are.same({ ["Protection (wowsims.com)"] = { probe_p = 2 } }, p.specs[PAL].packSettings)
        assert.are.equal(1, p.specs[PAL].settingsStore)
        -- the Paladin logs in on that profile: its spec moves onto its own id; the Warrior's stays
        local saved = { profiles = { Default = p } }
        local P = headless.new({ character = pw.Protection.character(), pack = pw.Protection.PACK, saved = saved })
        assert.are.same({}, P.loadErrors)
        local q = P.Hekili.DB.profile
        assert.are.same({ ["paladin-protection-wowsims"] = { probe_p = 2 } }, q.specs[PAL].packSettings)
        assert.are.same({ [PROT_ID] = { probe_w = 1 } }, q.specs[PROT].packSettings)
    end)

    it("(j) running the migration again changes nothing", function()
        local H, p = boot({
            packs = { Mine = custom(ARMS) },
            specs = { [ARMS] = { settingsStore = 1, packSettings = { [ww.PACK] = { wowsims_recklessness = true } } } },
        })
        local before = deepcopy(p.specs)
        H.ns.MigrateSpecSettings(true)
        H.ns.MigrateSpecSettings()
        H.Hekili:RestoreDefaults()
        assert.are.same(before, deepcopy(p.specs))
    end)

    it("(k) a profile switch migrates the other profile; a copied profile reads the same values", function()
        local saved = {
            profiles = {
                Default = { specs = { [ARMS] = { settings = { wowsims_recklessness = true } } } },
                Other = {
                    specs = {
                        [ARMS] = { settingsStore = 1, packSettings = { [ww.PACK] = { wowsims_stance_dance = true } } },
                    },
                },
            },
        }
        local H = headless.new({ character = ww.character(), pack = ww.PACK, saved = saved })
        assert.are.same({}, H.loadErrors)
        local hk = H.Hekili
        assert.is_true(hk.State.settings.wowsims_recklessness)
        hk.DB:SetProfile("Other")
        assert.are.same({ wowsims_stance_dance = true }, hk.DB.profile.specs[ARMS].packSettings[ARMS_ID])
        assert.is_true(hk.State.settings.wowsims_stance_dance)
        assert.is_false(hk.State.settings.wowsims_recklessness)
        hk.DB:SetProfile("Default")
        assert.is_true(hk.State.settings.wowsims_recklessness)
        hk.DB:SetProfile("Copy")
        hk.DB:CopyProfile("Default")
        assert.are.same({ wowsims_recklessness = true }, hk.DB.profile.specs[ARMS].packSettings[ARMS_ID])
        assert.is_true(hk.State.settings.wowsims_recklessness)
    end)
end)
