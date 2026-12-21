-- tests/Forever/presets_rogue_spec.lua (PRESETS-B, L2328 / L2336): the Subtlety pack's built-in preset "Long boss
-- fights" = SnD Minimum Energy 100: listed, applied, reverted, switched from chat, and the one a player saved under
-- the same name stays reachable. (The loop readings at this value: the L2336 reading in the lane report.)
local headless = require("Game.harness.headless")
local W = require("Forever.helpers.rogue_world")

local SUB, SUB_ID = 100043, "rogue-subtlety-wowsims"
local NAME = "Long boss fights"

local function boot(saved)
    local H = headless.new({ character = W.Subtlety.character(), pack = W.Subtlety.PACK, saved = saved })
    assert.are.same({}, H.loadErrors)
    return H, H.Hekili.DB.profile
end

local function snd(H)
    return H.Hekili.State.settings.snd_minimum_energy
end

describe("the Subtlety Rogue's built-in preset " .. NAME, function()
    it("is listed after Default, for Subtlety only", function()
        local H = boot()
        local names = {}
        for i, b in ipairs(H.ns.BuiltinPresets(SUB)) do
            names[i] = b.name
        end
        assert.are.same({ "Default", NAME }, names)
        for _, id in ipairs({ 100041, 100042 }) do -- Assassination, Combat
            assert.are.equal(1, #H.ns.BuiltinPresets(id))
        end
        assert.are.same({ [SUB_ID] = { snd_minimum_energy = 100 } }, H.ns.BuiltinPresets(SUB)[2].packSettings)
        assert.is_nil(H.ns.BuiltinPresets(SUB)[2].settings)
        assert.are.same({}, H.errors)
    end)

    it("applies, follows edits, reverts, and gives way to Default", function()
        local H = boot()
        assert.are.equal(0, snd(H))
        assert.is_true(H.ns.ApplySpecPreset(SUB, NAME))
        assert.are.equal(NAME, H.ns.SelectedPreset(SUB))
        assert.are.equal(100, snd(H))
        assert.is_false(H.ns.PresetChanged(SUB))
        assert.is_true(H.ns.SetSpecSetting(SUB, "snd_minimum_energy", 60))
        assert.is_true(H.ns.PresetChanged(SUB))
        assert.are.equal(60, snd(H))
        assert.is_true(H.ns.ApplySpecPreset(SUB, H.ns.SelectedPreset(SUB))) -- Revert
        assert.are.equal(100, snd(H))
        assert.is_false(H.ns.PresetChanged(SUB))
        assert.is_true(H.ns.ApplySpecPreset(SUB, "Default"))
        assert.are.equal(0, snd(H))
        assert.are.same({}, H.errors)
    end)

    it("switches from chat in any case", function()
        local H = boot()
        H.Hekili:CmdLine("set preset long BOSS fights")
        assert.are.equal(NAME, H.ns.SelectedPreset(SUB))
        assert.are.equal(100, snd(H))
        assert.are.same({}, H.errors)
    end)

    it("has a one-line tooltip on the picker while selected", function()
        local H = boot()
        local P = H.ns.SettingsPage
        H.ns.ApplySpecPreset(SUB, NAME)
        local node = P.PresetNode({ key = "k", presets = P.Presets(SUB) })
        assert.truthy(node.texts.tooltip:find(H.ns.PresetDesc(SUB, NAME), 1, true))
        assert.truthy(#H.ns.PresetDesc(SUB, NAME) > 10)
        assert.falsy(H.ns.PresetDesc(SUB, NAME):find("\n", 1, true))
    end)

    it("keeps a player's preset of the same name reachable (renamed once, values untouched)", function()
        local H, p = boot({
            profiles = {
                Default = {
                    specs = {
                        [SUB] = {
                            presets = {
                                list = {
                                    ["long boss FIGHTS"] = {
                                        packSettings = { [SUB_ID] = { snd_minimum_energy = 35 } },
                                        store = 2,
                                    },
                                },
                                selected = "long boss FIGHTS",
                            },
                        },
                    },
                },
            },
        })
        local pr = p.specs[SUB].presets
        assert.is_nil(pr.list["long boss FIGHTS"])
        assert.are.equal(35, pr.list["long boss FIGHTS (2)"].packSettings[SUB_ID].snd_minimum_energy)
        assert.are.equal("long boss FIGHTS (2)", H.ns.MatchPreset(SUB, "long boss fights (2)"))
        assert.is_true(H.ns.ApplySpecPreset(SUB, "long boss FIGHTS (2)"))
        assert.are.equal(35, snd(H))
        assert.is_true(H.ns.ApplySpecPreset(SUB, NAME))
        assert.are.equal(100, snd(H))
        assert.are.same({}, H.errors)
    end)
end)
