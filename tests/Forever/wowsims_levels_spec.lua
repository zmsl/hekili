-- tests/Forever/wowsims_levels_spec.lua (wowsims packs plan, Task 4): the leveling rule. A wowsims pack line may read
-- another ability's state only behind a known guard (tools/check_pack_levels.lua), so an ability a character has not
-- learned cannot block it; checked on every "(wowsims.com)" .simc in the repository.
local levels = assert(loadfile("tools/check_pack_levels.lua"))()
local engine = require("Forever.helpers.engine")
local FERAL = {
    "actions+=/shifting_power,if=((action.shifting_power.ready&((buff.clearcasting.up&energy.current<40)|(!buff.clearcasting.up&energy.current<50)))|(((combo_points.current>=5&(!action.rip.known|debuff.rip.up)&fight_remains>=10&(!action.rip.known|debuff.rip.remains>0)&(!action.rip.known|debuff.rip.remains<=2)&(!action.rip.known|(!action.shred.known|((energy.current-action.shred.cost)+10)<action.rip.cost)))|((!action.rake.known|debuff.rake.up)&fight_remains>=9&(!action.rake.known|debuff.rake.remains>0)&(!action.rake.known|debuff.rake.remains<=1)&(!action.rake.known|(!action.shred.known|((energy.current-action.shred.cost)+10)<action.rake.cost))))&action.shifting_power.ready))",
    "actions+=/faerie_fire,if=(!buff.clearcasting.up&(!talent.omen_of_clarity.enabled|buff.clearcasting.icd_ready)&(!action.shifting_power.known|cooldown.shifting_power.remains>=1)&(!action.shred.known|(energy.current+10)<action.shred.cost)&(!((action.rake.known|action.rake.known)|action.rake.known)|(((action.rake.known|action.rake.known)&!((action.rake.known&!debuff.rake.up)|(action.rake.known&debuff.rake.remains<1)))|(action.rake.known&(energy.current+10)<action.rake.cost)))&(!(combo_points.current>=5&fight_remains>=10&(!(action.rip.known|action.rip.known)|((action.rip.known&!debuff.rip.up)|(action.rip.known&debuff.rip.remains<1))))|(action.rip.known&(energy.current+10)<action.rip.cost))&action.faerie_fire.ready)",
    "actions.builders+=/claw,focus=1,if=(!((combo_points.current>=5&(!action.rip.known|debuff.rip.up)&fight_remains>=10&(!action.rip.known|debuff.rip.remains>0)&(!action.rip.known|debuff.rip.remains<=2)&(!action.rip.known|(!action.shred.known|((energy.current-action.shred.cost)+10)<action.rip.cost)))|((!action.rake.known|debuff.rake.up)&fight_remains>=9&(!action.rake.known|debuff.rake.remains>0)&(!action.rake.known|debuff.rake.remains<=1)&(!action.rake.known|(!action.shred.known|((energy.current-action.shred.cost)+10)<action.rake.cost))))&(!action.shred.known|energy.current>=action.shred.cost))",
    "actions+=/faerie_fire,if=(!buff.clearcasting.up&(!talent.omen_of_clarity.enabled|buff.clearcasting.icd_ready)&(!action.shifting_power.known|cooldown.shifting_power.remains>=1)&(!action.shred.known|(energy.current+10)<action.shred.cost)&(!action.rake.known|((action.rake.known&!((action.rake.known&!debuff.rake.up)|(action.rake.known&debuff.rake.remains<1)))|(action.rake.known&(energy.current+10)<action.rake.cost)))&(!(combo_points.current>=5&fight_remains>=10&(!action.rip.known|((action.rip.known&!debuff.rip.up)|(action.rip.known&debuff.rip.remains<1))))|(action.rip.known&(energy.current+10)<action.rip.cost))&action.faerie_fire.ready)",
}

local ABIL = { strike = true, big_hit = true, stance = true }
local function isAbility(k)
    return ABIL[k] == true
end

describe("tools/check_pack_levels.lua", function()
    it("refuses an unguarded read of another ability and accepts the translator's guards", function()
        assert.are.same(
            { "cooldown.big_hit.remains" },
            levels.unguarded("cooldown.big_hit.remains>1.5", "strike", isAbility)
        )
        assert.are.same(
            {},
            levels.unguarded("(!action.big_hit.known|cooldown.big_hit.remains>1.5)", "strike", isAbility)
        )
        assert.are.same(
            {},
            levels.unguarded("!(action.stance.known&buff.stance.up)&rage.current>10", "strike", isAbility)
        )
        assert.are.same({}, levels.unguarded("cooldown.strike.remains<1&debuff.other_aura.up", "strike", isAbility))
        assert.are.same(
            { "buff.stance.up" },
            levels.unguarded("(!action.big_hit.known|cooldown.big_hit.ready)&buff.stance.up", "strike", isAbility)
        )
        assert.are.same({}, levels.unguarded("!action.big_hit.known&rage.current>=45", "strike", isAbility))
    end)

    it("lets a line read the aura Divine Shield and Divine Protection share, unguarded", function()
        local ab = function()
            return true
        end
        assert.are.same({}, levels.unguarded("!buff.divine_shield.up", "lay_on_hands", ab))
        assert.are.same(
            { "cooldown.divine_shield.remains" },
            levels.unguarded("cooldown.divine_shield.remains>0", "lay_on_hands", ab)
        )
    end)

    it("refuses a guard of the wrong polarity, which blocks an unlearned ability like no guard", function()
        assert.are.same(
            { "cooldown.big_hit.remains" },
            levels.unguarded("(action.big_hit.known|cooldown.big_hit.remains>1.5)", "strike", isAbility)
        )
        assert.are.same(
            { "cooldown.big_hit.remains" },
            levels.unguarded("(!action.big_hit.known&cooldown.big_hit.remains>1.5)", "strike", isAbility)
        )
    end)

    it("wants the guard that drops the term: the & form in an or, the | form in an and, flipped by a not", function()
        assert.are.same(
            {},
            levels.unguarded("((action.big_hit.known&cooldown.big_hit.ready)|rage.current>10)", "strike", isAbility)
        )
        assert.are.same(
            { "cooldown.big_hit.ready" },
            levels.unguarded("((!action.big_hit.known|cooldown.big_hit.ready)|rage.current>10)", "strike", isAbility)
        )
        assert.are.same(
            { "cooldown.big_hit.ready" },
            levels.unguarded("((action.big_hit.known&cooldown.big_hit.ready)&rage.current>10)", "strike", isAbility)
        )
        assert.are.same(
            {},
            levels.unguarded("(!(!action.big_hit.known|cooldown.big_hit.ready)|rage.current>10)", "strike", isAbility)
        )
        assert.are.same(
            {},
            levels.unguarded("!((action.big_hit.known&buff.big_hit.up)|rage.current>10)", "strike", isAbility)
        )
        assert.are.same({}, levels.unguarded("(action.big_hit.known&cooldown.big_hit.ready)|x>1", "strike", isAbility))
    end)

    it("holds a group guard to the same position rule", function()
        local G = "(action.big_hit.known&cooldown.big_hit.ready)|(action.stance.known&buff.stance.up)"
        assert.are.same(
            {},
            levels.unguarded("(!(action.big_hit.known|action.stance.known)|(" .. G .. "))&x>1", "s", isAbility)
        )
        assert.are.same(
            {},
            levels.unguarded("((action.big_hit.known|action.stance.known)&(" .. G .. "))|x>1", "s", isAbility)
        )
        assert.are.same(
            { "guard action.big_hit.known|action.stance.known" },
            levels.unguarded("((action.big_hit.known|action.stance.known)&(" .. G .. "))&x>1", "s", isAbility)
        )
    end)

    it("reads a guard nested in another's guarded term, or under a not, at its own position", function()
        local P = "((energy.current-action.big_hit.cost)+10)<action.stance.cost"
        assert.are.same(
            {},
            levels.unguarded("(!action.stance.known|(!action.big_hit.known|" .. P .. "))&x>1", "s", isAbility)
        )
        assert.are.same(
            {},
            levels.unguarded("!((x>1&(!action.stance.known|(!action.big_hit.known|" .. P .. ")))|y>1)", "s", isAbility)
        )
        assert.are.same(
            {},
            levels.unguarded("((action.stance.known&(action.big_hit.known&!(" .. P .. ")))|y>1)", "s", isAbility)
        )
        -- a guard's term may also read as a plain `&`/`|` term (`(K&t)` is a guard or the condition K and t), so
        -- either reading passes; an inner guard misplaced under both is refused
        assert.are.same(
            {},
            levels.unguarded("((action.stance.known&(!action.big_hit.known|" .. P .. "))|y>1)", "s", isAbility)
        )
        assert.are.same(
            { "action.big_hit.cost" },
            levels.unguarded("((action.stance.known&((!action.big_hit.known|" .. P .. ")|z>1))|y>1)", "s", isAbility)
        )
        assert.are.same(
            { "action.big_hit.cost" },
            levels.unguarded("(!action.stance.known|((action.big_hit.known&" .. P .. ")&z>1))&x>1", "s", isAbility)
        )
    end)

    it("takes a group guard of one repeated key as that key's guard", function()
        local T = "((action.big_hit.known|action.big_hit.known)|action.big_hit.known)"
        assert.are.same({}, levels.unguarded("(!" .. T .. "|cooldown.big_hit.ready)&x>1", "s", isAbility))
        assert.are.same({}, levels.unguarded("(" .. T .. "&cooldown.big_hit.ready)|x>1", "s", isAbility))
        assert.are.same(
            { "guard " .. T:sub(2, -2), "cooldown.big_hit.ready" },
            levels.unguarded("(" .. T .. "&cooldown.big_hit.ready)&x>1", "s", isAbility)
        )
        -- a group of two keys guards neither alone
        assert.are.same(
            { "cooldown.big_hit.ready" },
            levels.unguarded("(!(action.big_hit.known|action.stance.known)|cooldown.big_hit.ready)", "s", isAbility)
        )
    end)

    it("accepts a recipe's required talent before a line's guards (wowsims apl.lua rule 7)", function()
        assert.are.same(
            {},
            levels.unguarded("talent.t.enabled&((action.big_hit.known&cooldown.big_hit.ready)|x>1)", "s", isAbility)
        )
        assert.are.same(
            {},
            levels.unguarded("talent.t.enabled&(!action.big_hit.known|cooldown.big_hit.ready)", "s", isAbility)
        )
        assert.are.same(
            { "cooldown.big_hit.ready" },
            levels.unguarded("talent.t.enabled&cooldown.big_hit.ready", "s", isAbility)
        )
    end)

    it("takes known tests or-ed inside an and as a condition when its terms read none of their keys", function()
        assert.are.same({}, levels.unguarded("((action.big_hit.known|action.stance.known)&x>1)", "s", isAbility))
        assert.are.same({}, levels.unguarded("((talent.a.enabled|talent.b.enabled)&x>1)", "s", isAbility))
        assert.are.same(
            { "guard action.big_hit.known|action.stance.known" },
            levels.unguarded(
                "((action.big_hit.known|action.stance.known)&(!action.big_hit.known|cooldown.big_hit.ready))",
                "s",
                isAbility
            )
        )
    end)

    it("takes a min / max argument's (K&t) as its guard (false while unlearned, which min / max skip)", function()
        local M2 = "min((action.big_hit.known&cooldown.big_hit.remains),(action.stance.known&buff.stance.remains))"
        assert.are.same(
            {},
            levels.unguarded("(!(action.big_hit.known|action.stance.known)|" .. M2 .. "<3)", "s", isAbility)
        )
        assert.are.same(
            {},
            levels.unguarded("(max(x,(action.big_hit.known&cooldown.big_hit.remains),5)+1)>4", "s", isAbility)
        )
        -- an unguarded argument, a guard of the wrong polarity, and a (K&t) outside min / max still count
        assert.are.same(
            { "buff.stance.remains" },
            levels.unguarded(
                "max((action.big_hit.known&cooldown.big_hit.remains),buff.stance.remains)>4",
                "s",
                isAbility
            )
        )
        assert.are.same(
            { "cooldown.big_hit.remains" },
            levels.unguarded("max((!action.big_hit.known|cooldown.big_hit.remains),5)>4", "s", isAbility)
        )
        assert.are.same(
            { "cooldown.big_hit.remains" },
            levels.unguarded("((action.big_hit.known&cooldown.big_hit.remains)+1)>4", "s", isAbility)
        )
    end)

    it("reads a ! inside arithmetic as part of its operand, and reports what it cannot parse", function()
        assert.are.same(
            { "cooldown.big_hit.ready" },
            levels.unguarded("x>(10*!y)&cooldown.big_hit.ready", "s", isAbility)
        )
        assert.are.same(
            { "cooldown.big_hit.ready" },
            levels.unguarded("(x*!y)>1|cooldown.big_hit.ready", "s", isAbility)
        )
        assert.are.same(
            { "unparsed )|cooldown.big_hit.ready" },
            levels.unguarded("x>1)|cooldown.big_hit.ready", "s", isAbility)
        )
        assert.are.same({}, levels.unguarded("x!=1&!y", "s", isAbility))
    end)

    -- The five Feral (wowsims.com) lines the old check refused (three distinct; shifting_power and builders claw
    -- twice), as the translator wrote them before group guards named each key once, and faerie_fire as it writes it now.
    it("accepts the Feral lines with nested guards and repeated group keys", function()
        local function isDruid(k)
            return k ~= "clearcasting" -- an aura, not an ability
        end
        for _, line in ipairs(FERAL) do
            local action, criteria = line:match("^actions[%w_.]*%+?=/?([%w_]+).-,if=(.*)$")
            assert.are.same({}, levels.unguarded(criteria, action, isDruid), line)
        end
    end)

    it("checks a dot read of another ability", function()
        assert.are.same({ "dot.big_hit.remains" }, levels.unguarded("dot.big_hit.remains<2", "strike", isAbility))
        assert.are.same({}, levels.unguarded("(!action.big_hit.known|dot.big_hit.remains<2)", "strike", isAbility))
    end)

    -- the translator's held range gate (apl.lua, a sequence's waitUntil on range: a whole wowsims condition, true while
    -- the probe is unlearned, as wowsims's nil condition) carried as a term of the move gate's `|` (Retribution's opener)
    it("accepts the held range gate as a term of an `|`, and only that form", function()
        local gate = "x>1&(toggle.movement&window.w.up|(!action.big_hit.known|action.big_hit.in_range)|!window.w.up)"
        assert.are.same({}, levels.unguarded(gate, "strike", isAbility))
        assert.are.same(
            { "cooldown.big_hit.ready" },
            levels.unguarded("x>1&(y|(!action.big_hit.known|cooldown.big_hit.ready))", "strike", isAbility)
        )
    end)

    it("finds every wowsims pack line guarded", function()
        local pipe, checked = assert(io.popen("ls src")), 0
        for addon in pipe:lines() do
            local root = "src/" .. addon .. "/APLs/"
            local ok, def = pcall(dofile, root .. "packs.lua")
            if ok and def.class then
                local abilities = engine.abilitySet(def.class).abilities
                local function isAb(k)
                    local a = abilities[k]
                    return type(a) == "table" and a.key == k
                end
                for _, name in ipairs(def.packs) do
                    if name:find("(wowsims.com)", 1, true) then
                        assert.are.same({}, levels.file(root .. name .. ".simc", isAb), name)
                        checked = checked + 1
                    end
                end
            end
        end
        pipe:close()
        assert.is_true(checked > 0, "no (wowsims.com) pack checked")
    end)
end)

describe("the character's racials (engine.abilitySet)", function()
    local ws = require("Forever.helpers.wowsims")
    local ww = require("Forever.helpers.warrior_world")
    local RACIAL = { [20572] = "blood_fury", [20554] = "berserking", [1259813] = "eureka", [1259799] = "elunes_light" }

    it("reads the request's race as the client's token", function()
        local dir = os.tmpname()
        os.remove(dir)
        os.execute("mkdir -p '" .. dir .. "'")
        for spec, race in pairs({ orc_test = "RaceOrc", undead_test = "RaceUndead", elf_test = "RaceNightElf" }) do
            local f = assert(io.open(dir .. "/" .. spec .. ".json", "wb"))
            f:write(('{"raid":{"parties":[{"players":[{"race":"%s"}]}]}}'):format(race))
            f:close()
        end
        local saved = ws.DIR
        ws.DIR = dir .. "/"
        local got = { ws.race("orc_test"), ws.race("undead_test"), ws.race("elf_test") }
        ws.DIR = saved
        os.execute("rm -r '" .. dir .. "'")
        assert.are.same({ "Orc", "Scourge", "NightElf" }, got)
    end)

    it("reads the request's target creature type as target.creature_type's key", function()
        local dir = os.tmpname()
        os.remove(dir)
        os.execute("mkdir -p '" .. dir .. "'")
        for spec, mob in pairs({ undead_test = "MobTypeUndead", mech_test = "MobTypeMechanical" }) do
            local f = assert(io.open(dir .. "/" .. spec .. ".json", "wb"))
            f:write(('{"encounter":{"targets":[{"level":63,"mobType":"%s"}]}}'):format(mob))
            f:close()
        end
        local f = assert(io.open(dir .. "/none_test.json", "wb"))
        f:write('{"encounter":{"targets":[{"level":63}]}}')
        f:close()
        local saved = ws.DIR
        ws.DIR = dir .. "/"
        local got = { ws.creatureType("undead_test"), ws.creatureType("mech_test"), ws.creatureType("none_test") }
        ws.DIR = saved
        os.execute("rm -r '" .. dir .. "'")
        assert.are.same({ "undead", "mechanical" }, got)
        assert.is_nil(got[3])
    end)

    it("holds every race's racials as registered, off the GCD", function()
        local set = engine.abilitySet("WARRIOR")
        for id, key in pairs(RACIAL) do
            assert.are.same({ id, "off" }, { set.abilities[key].id, set.abilities[key].gcd })
        end
        assert.are.equal("Orc", set.racial.blood_fury)
        assert.are.same({ blood_fury = "Orc", shatter_curse = "Orc" }, engine.abilitySet("WARRIOR", "Orc").racial)
    end)

    it("knows the content race's racials from level 1, usable, and the replay maps their casts", function()
        local C = ws.content(ww, { level = 10, race = "Orc", learn = {} })
        local c = C.character()
        local known = {}
        for _, id in ipairs(c.known) do
            known[id] = true
        end
        assert.are.same({ "Orc", true, nil }, { c.race, known[20572], known[20554] })
        local H = require("Game.harness.headless").new({ character = c })
        local rows = {}
        for _, row in ipairs(C.usable(H)) do
            rows[row[1]] = true
        end
        assert.is_true(rows[20572])
        local R = require("Game.harness.replay").new(
            table.concat({
                "# wowsims 0123456789abcdef0123456789abcdef01234567 warrior_test seed 101 10 s target 63",
                "[0.00] [Arms (#1)] Casting {SpellID: 20572} (Cost = 0.000, Cast Time = 0s, GCD = 0s, Effective Time = 0s)",
                "[0.00] [Arms (#1)] Completed cast {SpellID: 20572}",
            }, "\n"),
            H
        )
        assert.are.same({ "blood_fury", false }, { R.decisions[1].key, R.decisions[1].gcd })
    end)
end)

describe("the replay character's pools (wowsims.logged)", function()
    it("boots the character with the log's maximum of its power, the world's and the client's pool", function()
        local ws = require("Forever.helpers.wowsims")
        local pw = require("Forever.helpers.paladin_world")
        local c0 = pw.Protection.character()
        assert.are_not.equal(2462, c0.power.max) -- the class world's sheet
        -- "of 2462 total" (re-pin e4ef929e54; was 2627, before that 2597)
        local c = ws.logged(pw.Protection, "paladin_protection").character()
        assert.are.same({ c0.power.type, c0.power.token, 2462 }, { c.power.type, c.power.token, c.power.max })
        assert.are_not.equal(2462, pw.Protection.character().power.max) -- the base's table untouched
    end)
end)
