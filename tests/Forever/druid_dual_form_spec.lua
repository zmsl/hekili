-- tests/Forever/druid_dual_form_spec.lua: the form-following Feral and Guardian packs (owner 2026-11-10; design
-- dual-form-druid-apl-research.md B1). APLs/packs.lua imports Guardian's lists into Feral (wowsims.com) as bear* and
-- Feral's into Guardian (wowsims.com) as cat*, entered while that form is up: in Bear Form the Feral pack recommends
-- what the Guardian pack would, in Cat Form the Guardian pack what the Feral pack would, in caster form each its own.
-- The imported lines' setting shows on the importing spec's page below its own, its own stored value.
local W = require("Forever.helpers.druid_loop_world")
local headless = require("Game.harness.headless")
local mp = assert(loadfile("tools/make_pack.lua"))("lib")

local FERAL, GUARDIAN = "Feral (wowsims.com)", "Guardian (wowsims.com)"
local BEAR_KIT =
    { "maul", "swipe_bear", "primal_bite", "lacerate", "demoralizing_roar", "enrage", "frenzied_regeneration" }
local BEAR = { bear_form = true }
local CAT = { cat_form = true, shred = true, claw = true, rake = true, rip = true, ferocious_bite = true }
for _, k in ipairs(BEAR_KIT) do
    BEAR[k] = true
end

-- A world's character in `form` (a druid_loop_world form key, or nil: caster form) with `power`.
local function character(world, form, power)
    local c = world.character()
    c.form, c.power = form and W.FORM[form] or 0, power
    return c
end
local RAGE = { type = 1, token = "RAGE", max = 100, value = 30 }
local ENERGY = { type = 3, token = "ENERGY", max = 100, value = 100 }
local MANA = { type = 0, token = "MANA", max = 4000, value = 4000 }

-- Boots `c` on `pack` (its spec becomes the choice), `combat` or not, and returns H and the queue's action names.
local function boot(c, pack, combat, setup)
    local H = headless.new({ character = c, pack = pack })
    assert.are.same({}, H.loadErrors)
    local hk = H.Hekili
    assert.are.equal(pack, hk.DB.profile.specs[hk.State.spec.id].package)
    if setup then
        setup(H)
    end
    H.ctl.inRange.target, H.ctl.level.target = true, 60
    H.Fire("PLAYER_TARGET_CHANGED")
    if combat then
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
    end
    assert.is_true(hk.Engine.Subscribe("Primary", function() end))
    assert.is_true(headless.cycle(H, H.ctl.now + 0.2))
    assert.are.same({}, H.errors)
    local names = {}
    for i, r in ipairs(hk.Engine.Output.Primary.recs) do
        names[i] = r.actionName
    end
    return H, names
end

local function none(names, set, what)
    for _, n in ipairs(names) do
        assert.is_nil(set[n], what .. ": " .. table.concat(names, " "))
    end
end

-- The Guardian world's bear (it knows every bear rank and cat form), booted on either pack.
local function bear(rage)
    local p = rage and { type = RAGE.type, token = RAGE.token, max = RAGE.max, value = rage } or RAGE
    return character(W.Guardian, "bear_form", p)
end

describe("the form-following Druid packs", function()
    -- rage 0: every bear pick waits on rage while Cat Form (the Feral list's own line) is ready: it must not leak
    for _, case in ipairs({ { true }, { false }, { true, 0 } }) do
        local combat, rage = case[1], case[2]
        local when = (combat and "in combat" or "out of combat") .. (rage and " at " .. rage .. " rage" or "")
        it("Feral (wowsims.com) in Bear Form " .. when .. " recommends what Guardian (wowsims.com) does", function()
            local H, feral = boot(bear(rage), FERAL, combat)
            assert.are.equal("feral", H.Hekili.State.spec.key)
            local G, guardian = boot(bear(rage), GUARDIAN, combat)
            assert.are.equal("guardian", G.Hekili.State.spec.key)
            assert.is_true(#guardian > 0)
            assert.are.same(guardian, feral)
            none(feral, CAT, "a cat ability in Bear Form")
            -- the bear default list, not only its precombat Enrage
            local seen = false
            for _, n in ipairs(feral) do
                seen = seen or n == "lacerate" or n == "primal_bite" or n == "maul"
            end
            assert.is_true(seen, table.concat(feral, " "))
        end)
    end

    it("Guardian (wowsims.com) in Cat Form recommends what Feral (wowsims.com) does", function()
        local G, guardian = boot(character(W.Feral, "cat_form", ENERGY), GUARDIAN, true)
        assert.are.equal("guardian", G.Hekili.State.spec.key)
        local _, feral = boot(character(W.Feral, "cat_form", ENERGY), FERAL, true)
        assert.is_true(#feral > 0)
        assert.are.same(feral, guardian)
        none(guardian, BEAR, "a bear ability in Cat Form")
        -- the imported cat list's builder (Shred / Claw), not only Faerie Fire or Rake (CN25 round 1: L1241)
        local built = false
        for _, n in ipairs(guardian) do
            built = built or n == "shred" or n == "claw"
        end
        assert.is_true(built, table.concat(guardian, " "))
    end)

    it("each pack in caster form runs its own list (its own form)", function()
        local _, feral = boot(character(W.Feral, nil, MANA), FERAL, true)
        none(feral, BEAR, "a bear ability in caster form on Feral")
        local _, guardian = boot(character(W.Guardian, nil, MANA), GUARDIAN, true)
        assert.are.equal("bear_form", guardian[1])
        none(guardian, CAT, "a cat ability in caster form on Guardian")
    end)

    it("leaves a custom priority as its lists say: a Feral-only one in Bear Form gets no bear list", function()
        local f = assert(io.open("src/Hekili_Druid/APLs/" .. FERAL .. ".simc", "rb"))
        local own = f:read("*a"):gsub("#[^\n]*\n", "")
        f:close()
        local _, names = boot(bear(), FERAL, true, function(H)
            local hk = H.Hekili
            local mine = {}
            for k, v in pairs(hk.DB.profile.packs[FERAL]) do
                mine[k] = v
            end
            mine.builtIn, mine.lists = false, mp.parse(own)
            hk.DB.profile.packs.Mine = mine
            hk.DB.profile.specs[hk.State.spec.id].package = "Mine"
            hk:LoadScripts()
        end)
        for _, k in ipairs(BEAR_KIT) do
            none(names, { [k] = true }, "a bear list line in a custom Feral priority")
        end
    end)

    it("reads Feral's own stored Demoralizing Roar setting in Bear Form, Guardian's untouched", function()
        local function names(on)
            local H, out = boot(bear(), FERAL, true, function(H)
                assert.is_true(H.ns.SetSpecSetting(H.Hekili.State.spec.id, "maintain_demoralizing_roar", on))
            end)
            local g, gid
            for id, sp in pairs(H.Hekili.Engine.Registry.Specs()) do
                if sp.key == "guardian" then
                    g, gid = rawget(H.Hekili.DB.profile.specs, id), id
                end
            end
            local entry = H.ns.SettingEntry(gid, "maintain_demoralizing_roar")
            -- Guardian's own value: untouched (unset, its default)
            assert.is_false(H.Hekili.Engine.SettingValue(g, entry, g and g.package))
            return table.concat(out, " ")
        end
        assert.matches("demoralizing_roar", names(true))
        assert.not_matches("demoralizing_roar", names(false))
    end)

    describe("the imported setting on the other spec's page", function()
        local function page(key)
            local H = headless.new({ character = character(W.Feral, "cat_form", ENERGY), pack = FERAL })
            assert.are.same({}, H.loadErrors)
            H.Hekili:EmbedSpecOptions()
            H.Hekili:EmbedPackOptions()
            local settings = H.Hekili.Options.args.packs.plugins.specializations[key].args.core.plugins.settings
            local rows = {}
            for name, o in pairs(settings) do
                if o.order > 100.5 and (o.type ~= "description" or o.name ~= "") then
                    rows[#rows + 1] = { o.order, o.type, name, o.name }
                end
            end
            table.sort(rows, function(a, b)
                return a[1] < b[1]
            end)
            local out = {}
            for i, r in ipairs(rows) do
                out[i] = r[2]
                    .. " "
                    .. ((r[2] == "toggle" or r[2] == "range") and r[3] or (type(r[4]) == "function" and r[4]() or r[4]))
            end
            return out
        end

        it("puts Guardian's Roar on Feral's page below its own, after a divider and what it is for", function()
            assert.are.same(
                { -- (L1808) the shared thresholds first, then Feral's own; its generated cards (SET-D); then
                    -- Bear Form: the settings it reads only through Guardian's lines (SET-D review M3)
                    "range healthstone_health",
                    "range healing_potion_health",
                    "range use_defensive_items_health",
                    "toggle behind",
                    "toggle bleed_immune", -- owner 2026-12-02: beside Always Behind
                    "range barkskin_cat_health",
                    "header Spell 1079",
                    "description When Spell 1079 is applied and refreshed.",
                    "range rip_target_cp",
                    "range rip_preferred_cp",
                    "range rip_min_fight_left",
                    "header Spell 1822",
                    "description When Spell 1822 is applied.",
                    "range rake_min_fight_left",
                    "header Spell 1328618 Timing",
                    "description The combo points and Spell 1079 time a Spell 1328618 needs.",
                    "range bite_min_cp",
                    "range bite_min_cp_blood_frenzy",
                    "range bite_min_rip_remains",
                    "range bite_min_rip_remains_blood_frenzy",
                    "range bite_fight_end_cp",
                    "range bleed_immune_bite_cp",
                    "header Spell 1328618 Energy",
                    "description Energy pooled before a Spell 1328618.",
                    "range bite_energy",
                    "range bite_energy_blood_frenzy_1",
                    "range bite_energy_blood_frenzy_2",
                    "range bite_energy_reduced",
                    "range bite_energy_clearcasting",
                    "range bleed_immune_bite_energy",
                    "header Builders and pooling",
                    "description When a builder that costs energy is used or energy is pooled.",
                    "range builder_energy",
                    "range builder_energy_ferocity",
                    "range builder_energy_howling",
                    "range builder_pool_cp",
                    "header Short fights",
                    "description The Spell 1082 and Spell 1328618 window for fights that end soon.",
                    "range short_fight_rip_remains",
                    "range short_fight_length",
                    "header Energy cooldowns",
                    "description The energy below which Spell 1322605 is used.",
                    "range shifting_power_energy",
                    "range howling_shifting_power_energy",
                    "header Spell 29166",
                    "description When Spell 29166 is used.",
                    "range low_mana",
                    "range mana_cooldown_min_fight_left",
                    "header Spell 5487 (Guardian)",
                    "description These settings come from the Guardian priority. They apply only while you are in Spell 5487.",
                    "range bleed_immune_swipe_rage",
                    "toggle maintain_demoralizing_roar",
                    "range barkskin_health",
                    "range frenzied_regeneration_health",
                },
                page("feral")
            )
        end)

        it("puts the Shred setting the cat lines read on Guardian's page below its own, likewise", function()
            assert.are.same({ -- Guardian's own, then Cat Form: all it reads through Feral's lines
                "range healthstone_health",
                "range healing_potion_health",
                "range use_defensive_items_health",
                "toggle bleed_immune", -- its own Swipe line reads it too: with its own, not in the Cat Form card
                "toggle maintain_demoralizing_roar",
                "range barkskin_health",
                "range frenzied_regeneration_health",
                "header Rage",
                "description The rage a rage spender needs.",
                "range bleed_immune_swipe_rage",
                "header Spell 768 (Feral)",
                "description These settings come from the Feral priority. They apply only while you are in Spell 768.",
                "range rip_target_cp",
                "range rip_preferred_cp",
                "range rip_min_fight_left",
                "range rake_min_fight_left",
                "range bite_min_cp",
                "range bite_min_cp_blood_frenzy",
                "range bite_min_rip_remains",
                "range bite_min_rip_remains_blood_frenzy",
                "range bite_fight_end_cp",
                "range bleed_immune_bite_cp",
                "range bite_energy",
                "range bite_energy_blood_frenzy_1",
                "range bite_energy_blood_frenzy_2",
                "range bite_energy_reduced",
                "range bite_energy_clearcasting",
                "range bleed_immune_bite_energy",
                "range builder_energy",
                "range builder_energy_ferocity",
                "range builder_energy_howling",
                "range builder_pool_cp",
                "range short_fight_rip_remains",
                "range short_fight_length",
                "range shifting_power_energy",
                "range howling_shifting_power_energy",
                "range low_mana",
                "range mana_cooldown_min_fight_left",
                "toggle behind",
                "range barkskin_cat_health",
            }, page("guardian"))
        end)

        it("leaves Balance's page without a section (its own Barkskin, L1808)", function()
            assert.are.same({ -- no Balance line reads behind
                "range healthstone_health",
                "range healing_potion_health",
                "range use_defensive_items_health",
                "range barkskin_health",
            }, page("balance"))
        end)
    end)
end)
