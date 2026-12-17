-- tests/Forever/rogue_settings_spec.lua (ROGUE-112, owner 2026-12-17): the nine advanced Rogue settings built into
-- wowsims's APL as value variables (tools/wowsims/settings/rogue.lua `edit`). Each default is wowsims's behaviour (the
-- oracle's log is the same with or without the edit: the lane report), and each line follows a player's other value.
-- The Subtlety pack ("Death Mark with Slice", the recipe's build); the client's energy and points are plain out of combat.
local headless = require("Game.harness.headless")
local W = require("Forever.helpers.rogue_world")
local C = W.Subtlety

-- the Subtlety character without Death Mark (its talent and its spell), or with Eureka known
local function character(o)
    local ch = C.character()
    if o and o.noDeathMark then
        local talents, known, dm = {}, {}, {}
        for id, rank in pairs(ch.talents) do
            if id ~= 1316709 then
                talents[id] = rank
            end
        end
        for _, id in ipairs(C.IDS.death_mark) do
            dm[id] = true
        end
        for _, id in ipairs(ch.known) do
            if not dm[id] then
                known[#known + 1] = id
            end
        end
        ch.talents, ch.known = talents, known
    end
    if o and o.eureka then
        ch.known[#ch.known + 1], ch.race = 1259812, "Gnome"
    end
    return ch
end

describe("the Rogue's advanced settings in the Subtlety (wowsims.com) pack", function()
    local H, st, t

    local function boot(o)
        H = headless.new({ character = character(o), pack = C.PACK })
        assert.are.same({}, H.loadErrors)
        st = H.Hekili.State
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        t = H.ctl.now
    end

    -- the client's energy and points (plain), one refresh, a fresh sim state; then `debuffs` on the target, `cds` away
    local function at(energy, cp, debuffs, cds)
        H.ctl.power[3], H.ctl.power[4], H.ctl.comboPoints.target = energy, cp, cp
        H.Fire("UNIT_POWER_FREQUENT", "player", "ENERGY")
        H.Fire("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
        t = t + 0.2
        assert(headless.cycle(H, t))
        st.reset("Primary", true)
        for key, d in pairs(debuffs or {}) do
            st.applyDebuff("target", key, d)
        end
        for key, r in pairs(cds or {}) do
            st.setCooldown(key, r)
        end
    end

    -- whether the pack's default-list line of `action` passes its condition now
    local function fires(action)
        for i, e in ipairs(H.Hekili.DB.profile.packs[C.PACK].lists.default) do
            if e.action == action then
                return H.Hekili.Scripts:CheckScript(C.PACK .. ":default:" .. i) == true
            end
        end
        error("no " .. action .. " line")
    end

    local function set(key, v)
        assert.is_true(H.ns.SetSpecSetting(st.spec.id, key, v), key)
    end

    after_each(function()
        assert.are.same({}, H.errors)
    end)

    it("registers the nine, advanced, each default wowsims's", function()
        boot()
        local spec, want =
            H.Hekili.Class.specs[st.spec.id], {
                snd_minimum_energy = 0,
                snd_max_combo_points = 3,
                snd_only_with_bleeds_up = false,
                thistle_tea_during_death_mark = false,
                thistle_tea_only_during_eureka = false,
                shank_energy_cap = 80,
                cooldowns_without_snd_or_death_mark = false,
                preparation_energy_cap = 75,
                preparation_after_vanish = false,
            }
        local entries = {}
        for _, e in ipairs(spec.settings) do
            entries[e.name] = e
        end
        for key, v in pairs(want) do
            assert.is_true(assert(entries[key], key).advanced == true, key)
            assert.are.equal(v, st.settings[key], key)
        end
    end)

    it("Slice and Dice Minimum Energy: waits for the energy with Death Mark, ignored without it", function()
        boot()
        at(40, 2)
        assert.is_true(fires("slice_and_dice"), "default 0")
        set("snd_minimum_energy", 60)
        at(40, 2)
        assert.is_false(fires("slice_and_dice"), "60: under it")
        at(60, 2)
        assert.is_true(fires("slice_and_dice"), "60: at it")
        boot({ noDeathMark = true })
        set("snd_minimum_energy", 60)
        at(40, 2)
        assert.is_true(fires("slice_and_dice"), "no Death Mark: ignored")
    end)

    it("Slice and Dice Combo Point Cap: Death Mark's cap of 3 points follows the setting", function()
        boot()
        at(80, 4)
        assert.is_false(fires("slice_and_dice"), "default 3: 4 points")
        set("snd_max_combo_points", 5)
        at(80, 4)
        assert.is_true(fires("slice_and_dice"), "5: 4 points")
        boot({ noDeathMark = true })
        at(80, 4)
        assert.is_true(fires("slice_and_dice"), "no Death Mark: no cap")
    end)

    it("Slice and Dice Only With Bleeds: waits for Garrote, Death Mark and Rupture with Death Mark", function()
        boot()
        at(80, 2)
        assert.is_true(fires("slice_and_dice"), "default off")
        set("snd_only_with_bleeds_up", true)
        at(80, 2, { garrote = 18, rupture = 12 })
        assert.is_false(fires("slice_and_dice"), "on: Death Mark down")
        at(80, 2, { garrote = 18, rupture = 12, death_mark = 15 })
        assert.is_true(fires("slice_and_dice"), "on: all three up")
        boot({ noDeathMark = true })
        set("snd_only_with_bleeds_up", true)
        at(80, 2)
        assert.is_true(fires("slice_and_dice"), "no Death Mark: ignored")
    end)

    it("Thistle Tea During Death Mark: at 25 energy or less under Death Mark with under 3 points", function()
        boot()
        local up = { death_mark = 15, garrote = 18, rupture = 12 } -- the bleeds long: wowsims's own tea row waits
        at(20, 1, up)
        assert.is_false(fires("thistle_tea"), "default off: wowsims's row")
        set("thistle_tea_during_death_mark", true)
        at(20, 1, up)
        assert.is_true(fires("thistle_tea"), "on")
        at(20, 3, up)
        assert.is_false(fires("thistle_tea"), "on: 3 points")
    end)

    -- the setting needs the Death Mark talent (owner correction 12-17: unguarded it moved Assassination in the sim)
    it("Thistle Tea During Death Mark: without Death Mark the tea row is unchanged", function()
        boot({ noDeathMark = true })
        local rows = { { 10, 1 }, { 20, 1 }, { 40, 4 } }
        local base = {}
        for i, r in ipairs(rows) do
            at(r[1], r[2])
            base[i] = fires("thistle_tea")
        end
        set("thistle_tea_during_death_mark", true)
        for i, r in ipairs(rows) do
            at(r[1], r[2])
            assert.are.equal(base[i], fires("thistle_tea"), "energy " .. r[1])
        end
    end)

    it("Thistle Tea Only During Eureka: with Eureka known, only while it is up; nothing without it", function()
        boot({ eureka = true })
        local away = { eureka = 60 } -- Eureka ready holds every line for its pool (the APL's gate)
        at(10, 1, nil, away)
        assert.is_true(fires("thistle_tea"), "default off")
        set("thistle_tea_only_during_eureka", true)
        at(10, 1, nil, away)
        assert.is_false(fires("thistle_tea"), "on: Eureka down")
        at(10, 1, nil, away)
        st.applyBuff("eureka", 10)
        assert.is_true(fires("thistle_tea"), "on: Eureka up")
        boot()
        at(10, 1)
        local base = fires("thistle_tea")
        set("thistle_tea_only_during_eureka", true)
        at(10, 1)
        assert.are.equal(base, fires("thistle_tea"), "no Eureka: no effect")
    end)

    it("Shank Energy Cap: Shank at or under it", function()
        boot()
        at(90, 2)
        assert.is_false(fires("shank"), "default 80: 90 energy")
        set("shank_energy_cap", 100)
        at(90, 2)
        assert.is_true(fires("shank"), "100: 90 energy")
    end)

    it("Cooldowns Without Slice and Dice: the racial without Slice and Dice or Death Mark up", function()
        boot()
        at(80, 2)
        assert.is_false(fires("berserking"), "default off: neither up")
        set("cooldowns_without_snd_or_death_mark", true)
        at(80, 2)
        assert.is_true(fires("berserking"), "on")
    end)

    -- Preparation's own row: its cooldowns away (Ghostly Strike, Premeditation, Shank), Rupture up with Death Mark
    local AWAY = { ghostly_strike = 10, premeditation = 10, shank = 10 }

    it("Preparation Energy Cap: Preparation at or under it", function()
        boot()
        at(80, 2, { rupture = 12 }, AWAY)
        assert.is_false(fires("preparation"), "default 75: 80 energy")
        set("preparation_energy_cap", 85)
        at(80, 2, { rupture = 12 }, AWAY)
        assert.is_true(fires("preparation"), "85: 80 energy")
    end)

    it("Preparation After Vanish: also waits for Vanish on cooldown", function()
        boot()
        at(50, 2, { rupture = 12 }, AWAY)
        assert.is_true(fires("preparation"), "default off")
        set("preparation_after_vanish", true)
        at(50, 2, { rupture = 12 }, AWAY)
        assert.is_false(fires("preparation"), "on: Vanish ready")
        local away = { vanish = 100 }
        for k, v in pairs(AWAY) do
            away[k] = v
        end
        at(50, 2, { rupture = 12 }, away)
        assert.is_true(fires("preparation"), "on: Vanish away")
    end)
end)
