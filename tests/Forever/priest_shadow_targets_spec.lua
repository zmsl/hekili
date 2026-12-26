-- tests/Forever/priest_shadow_targets_spec.lua (REPIN-135-PRIEST, wowsims f93a490633): what the Shadow pack shows by the
-- number of enemies. Shadow Word: Pain on up to five of them (multidot, translator rule 17: with Recommend Target Swaps
-- only, never for an enemy the belief cannot tell carries it or not), the potions, and the
-- Shadowform line the pack keeps for a form lost in a fight.
local headless = require("Game.harness.headless")
local pw = require("Forever.helpers.priest_world")
local SECRET = require("Game.State.helpers.fake_api").SECRET

local MANA = 0

-- A Shadow Priest in the form, in combat, both DoTs on the target. `o`: enemies; pain (enemies the belief says carry
-- Shadow Word: Pain, false for unknown); swaps; left (our Pain's seconds); mana (a share of the pool); potions (the toggle
-- on, those items in the bags); creature (the client's type of the target); form (false: out of it). The keys shown, a swap's with a `*`.
local function shown(o)
    local ch = pw.Shadow.character()
    ch.form = o.form == false and 0 or ch.form
    local H = headless.new({ character = ch, pack = pw.Shadow.PACK })
    assert.are.same({}, H.loadErrors)
    H.ctl.level.target, H.ctl.distance.target = 60, 20
    H.ctl.creature.target = o.creature
    local auras = H.Hekili.Class.auras
    for i, key in ipairs({ "shadow_word_pain", "devouring_plague" }) do
        H.ctl.auras.target.HARMFUL[i] = {
            spellId = auras[key].id,
            expirationTime = H.ctl.now + (key == "shadow_word_pain" and o.left or 15),
            duration = 24,
            applications = 1,
            sourceUnit = "player",
        }
    end
    H.Fire("PLAYER_TARGET_CHANGED")
    H.Fire("UNIT_AURA", "target")
    H.ns.getNumberTargets = function()
        return o.enemies, o.enemies
    end
    H.ns.Facade.DebuffCount = function(id)
        if id == auras.shadow_word_pain.id then
            return o.pain or nil
        end
        return 0
    end
    local E = H.Hekili.Engine
    local spec = E.settings.specs[H.Hekili.State.spec.id]
    spec.cycle = o.swaps or false
    if o.potions then
        for _, item in ipairs(o.potions) do
            H.ctl.itemCount[item], H.ctl.itemUsable[item] = 1, true
        end
        H.Hekili:FireToggle("potions", "on")
    end
    H.Fire("PLAYER_REGEN_DISABLED")
    local VS = H.ns.VirtualState
    local power, max = VS.Power, ch.power.max
    local at = (o.mana or 0.9) * max
    local pool = { est = at, lo = at, hi = at, top = at, conf = 1 }
    VS.Power = function(pt, now)
        return pt == MANA and pool or power(pt, now)
    end
    assert.is_true(E.Subscribe("Primary", function() end))
    assert(headless.cycle(H, H.ctl.now + 0.2))
    assert.are.same({}, H.errors)
    local out = {}
    for i = 1, E.Output.Primary.count do
        local r = E.Output.Primary.recs[i]
        out[i] = r.actionName .. (r.indicator == "cycle" and "*" or "")
    end
    spec.cycle = false
    return out
end

local function has(list, key)
    for _, k in ipairs(list) do
        if k == key then
            return true
        end
    end
    return false
end

describe("Shadow by the number of enemies (f93a490633)", function()
    local SWAP = "shadow_word_pain*"

    it("swaps Shadow Word: Pain to an enemy without it, up to five, with Recommend Target Swaps on", function()
        local at = {}
        for _, c in ipairs({ { 1, 1 }, { 2, 1 }, { 2, 2 }, { 5, 4 }, { 5, 5 }, { 7, 4 }, { 7, 5 } }) do
            at[#at + 1] = shown({ enemies = c[1], pain = c[2], swaps = true, left = 15 })[1] == SWAP
        end
        assert.are.same({ false, true, false, true, false, true, false }, at)
    end)

    it("asks for no swap with the option off, nor while it cannot tell who carries it", function()
        assert.is_false(has(shown({ enemies = 5, pain = 1, left = 15 }), SWAP))
        assert.is_false(has(shown({ enemies = 5, pain = false, swaps = true, left = 15 }), SWAP))
    end)

    it("refreshes the current target's own Pain first, as with one enemy", function()
        assert.are.equal("shadow_word_pain", shown({ enemies = 5, pain = 3, swaps = true, left = 0 })[1])
    end)

    it("drinks Major Mana Potion at 25% mana with one enemy, at 50% with two or more", function()
        local at = {}
        for _, c in ipairs({ { 1, 0.26 }, { 1, 0.24 }, { 2, 0.51 }, { 2, 0.49 }, { 5, 0.49 } }) do
            local list = shown({ enemies = c[1], pain = c[1], left = 15, mana = c[2], potions = { 13444 } })
            at[#at + 1] = list[1] == "major_mana_potion"
        end
        assert.are.same({ false, true, false, true, true }, at)
    end)

    it("drinks Major Spellblasting Potion when ready, but a mana potion first when mana is low", function()
        local both = { 13444, 250937 }
        assert.are.equal("major_spellblasting_potion", shown({ enemies = 1, pain = 1, left = 15, potions = both })[1])
        local low = shown({ enemies = 1, pain = 1, left = 15, mana = 0.24, potions = both })
        assert.are.equal("major_mana_potion", low[1])
        assert.is_false(has(low, "major_spellblasting_potion")) -- one cooldown for both
    end)

    -- wowsims: against an elemental only under Elemental Purging's buff (no key here); the type is secret in an instance
    it("keeps Major Spellblasting Potion off an elemental, and drinks it where the game hides the type", function()
        local at = {}
        for _, creature in ipairs({ "elemental", "undead", SECRET }) do
            local list = shown({ enemies = 1, pain = 1, left = 15, potions = { 250937 }, creature = creature })
            at[#at + 1] = has(list, "major_spellblasting_potion")
        end
        assert.are.same({ false, true, true }, at)
    end)

    -- upstream casts Shadowform before the pull only; the recipe's `extra` line keeps it in the fight
    it("shows Shadowform first when the form is lost in a fight, and never in it", function()
        assert.are.equal("shadowform", shown({ enemies = 1, pain = 1, left = 15, form = false })[1])
        assert.is_false(has(shown({ enemies = 1, pain = 1, left = 15 }), "shadowform"))
    end)
end)
