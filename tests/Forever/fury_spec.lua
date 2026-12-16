-- tests/Forever/fury_spec.lua: the Fury kit on the headless engine: a booted Fury Warrior (helpers/warrior_world.lua's
-- character plus Bloodthirst) on its default priority, Fury (wowsims.com).
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

local BLOODTHIRST = 23881

local H, st

-- A Fury Warrior in `stance`, in melee with a level 60 target; `pack`: Fury (wowsims.com) by default.
local function boot(stance, pack)
    local c = ww.character()
    c.known[#c.known + 1] = BLOODTHIRST
    local talents = {}
    for k, v in pairs(ww.TALENTS) do
        talents[k] = v
    end
    talents[BLOODTHIRST] = 1
    c.talents, c.form = talents, ww.FORM[stance]
    H = headless.new({ character = c, pack = pack or "Fury (wowsims.com)" })
    assert.are.same({}, H.loadErrors)
    H.ctl.inRange.target, H.ctl.level.target = true, 60
    H.Fire("PLAYER_TARGET_CHANGED")
    assert(headless.cycle(H, H.ctl.now + 0.2))
    st = H.Hekili.State
    st.reset("Primary", true) -- the now-state: the cycle's prediction may have simulated a stance return
    assert.is_true(st.buff[stance].up, stance)
end

describe("the Fury kit", function()
    -- The window (Victorious, 20 s) and the 30 s cooldown run apart: a cast is predicted only while both allow it.
    it("refuses Victory Rush when its cooldown ends after Victorious, and allows it when it ends inside", function()
        boot("berserker_stance")
        st.applyBuff("victorious", 5)
        st.cooldown.victory_rush.expires = st.query_time + 12
        st.advance(12)
        assert.is_true(st.cooldown.victory_rush.ready)
        assert.is_false(st.buff.victorious.up)
        assert.is_false((st:IsUsable("victory_rush")))
        st.reset("Primary", true)
        st.applyBuff("victorious", 5)
        st.cooldown.victory_rush.expires = st.query_time + 3
        st.advance(3)
        assert.is_true(st.cooldown.victory_rush.ready)
        assert.is_true(st.buff.victorious.up)
        assert.is_true((st:IsUsable("victory_rush")))
    end)

    -- The recipe's extra line (the user's ruling, 2026-10-21): Victory Rush, free, just above Bloodthirst.
    it("recommends Victory Rush ahead of Bloodthirst inside Victorious, and never outside it", function()
        boot("berserker_stance")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        H.ctl.auras.target.HARMFUL[1] = { -- Sunder Armor at 5: the list's Sunder lines stand aside
            name = "Sunder Armor",
            spellId = H.Hekili.Class.auras.sunder_armor.id,
            expirationTime = H.ctl.now + 30,
            duration = 30,
            applications = 5,
            sourceUnit = "player",
        }
        H.ctl.auras.target.HARMFUL[2] = { -- Rend up: the rend weave (L2301) stands aside
            name = "Rend",
            spellId = H.Hekili.Class.auras.rend.id,
            expirationTime = H.ctl.now + 21,
            duration = 21,
            applications = 1,
            sourceUnit = "player",
        }
        H.Fire("UNIT_AURA", "target")
        local function first()
            assert(headless.cycle(H, H.ctl.now + 0.2))
            local p = H.Hekili.Engine.Output.Primary
            local names = {} -- the on-GCD queue: an off-GCD line (Bloodrage) rides beside it
            for i = 1, p.count do
                local n = p.recs[i].actionName
                if H.Hekili.Class.abilities[n].gcd ~= "off" then
                    names[#names + 1] = n
                end
            end
            return names
        end
        local function pos(names, n)
            for i, v in ipairs(names) do
                if v == n then
                    return i
                end
            end
        end
        -- re-pin e2842f0a78: wowsims's plain Whirlwind now leads Bloodthirst, so the line sits below it
        local closed = first()
        assert.is_not_nil(pos(closed, "bloodthirst"), table.concat(closed, " "))
        assert.is_nil(pos(closed, "victory_rush"), table.concat(closed, " "))
        H.ctl.usable[402927] = { true, false } -- a kill with XP: the client's usability flips
        H.Fire("SPELL_UPDATE_USABLE")
        local open = first()
        local v, b = pos(open, "victory_rush"), pos(open, "bloodthirst")
        assert.is_true(v ~= nil and (b == nil or v < b), table.concat(open, " "))
    end)

    -- L2301: the Rend weave (wowsims's strict sequence, Battle Stance then Rend) swaps with no Overpower window open;
    -- only overpower_weaving's swap carries the Overpower guard. Fury 2H (wowsims.com) alike (round 2).
    local function rendWeave(pack)
        boot("berserker_stance", pack)
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        H.ctl.auras.target.HARMFUL[1] = { -- Sunder Armor at 5: the list's Sunder lines stand aside
            name = "Sunder Armor",
            spellId = H.Hekili.Class.auras.sunder_armor.id,
            expirationTime = H.ctl.now + 30,
            duration = 30,
            applications = 5,
            sourceUnit = "player",
        }
        H.Fire("UNIT_AURA", "target")
        H.ctl.power[1] = 15 -- a plain read seeds the belief, then rage goes secret (as in combat)
        H.Fire("UNIT_POWER_FREQUENT", "player", "RAGE")
        assert(headless.cycle(H, H.ctl.now + 0.2))
        H.ctl.power[1] = nil
        assert(headless.cycle(H, H.ctl.now + 0.2))
        st.reset("Primary", true)
        assert.is_true(st.buff.berserker_stance.up)
        assert.are.equal(15, st.rage.lo)
        assert.is_false(st.debuff.rend.up)
        assert.is_false(st.buff.overpower_ready.up)
        assert.is_false(st.execute_phase)
        assert.are.equal(1, st.active_enemies)
        assert.is_true(st.cooldown.battle_stance.ready)
        assert.is_true(st.settings.wowsims_rend_weave)
        assert.is_true(st.stance_rage_kept >= st.action.rend.cost)
        local p = H.Hekili.Engine.Output.Primary
        local names = {} -- every line, off-GCD ones too (Battle Stance is use_off_gcd)
        for i = 1, p.count do
            names[i] = p.recs[i].actionName
        end
        assert.are.equal("battle_stance", names[1], table.concat(names, " "))
    end
    it("recommends the Rend weave's Battle Stance with Rend missing and no Overpower window", function()
        rendWeave()
    end)
    it("recommends Fury 2H's Rend weave Battle Stance with Rend missing and no Overpower window", function()
        rendWeave("Fury 2H (wowsims.com)")
    end)
end)

describe("the Fury world's off hand", function()
    local gate = require("Forever.helpers.fury_gate")

    it("pays Dual Wield Specialization by the character's rank", function()
        local ww = require("Forever.helpers.warrior_world")
        local function offHand(level)
            local C = gate.content(level)
            return C.gain(1, 2, 0, "HIT", C.character())
        end
        -- both cuts carry Unbridled Wrath 5/5: a proc's 1 rage on top (the roll stubbed to a proc)
        ww.wrng = {
            chance = function()
                return true
            end,
        }
        assert.is_near(1.73 * 1.5 + 1, offHand(24), 1e-9) -- the L24 cut stops short of the talent
        assert.is_near(1.73 * 1.5 * 1.5 + 1, offHand(60), 1e-9)
        ww.wrng = nil
    end)
end)

-- FURY-WEAPONS (ledger L2131): the world's swing periods are the a4bb log's first main-hand and off-hand pairs under
-- Flurry: the queued Heroic Strike's first two swings (0.05, 2.16: 2.11 s) and the first two Tag 15 white swings
-- (0.75, 1.88: 1.13 s, the Flurry Axe, base 1.5 s).
describe("the Fury world's weapons", function()
    it("swing at the a4bb log's first Flurry periods", function()
        local mh, oh = {}, {}
        for line in io.lines("tests/Forever/wowsims/warrior_fury.log") do
            local t, what = line:match("^%[([%d.]+)%] %[Fury %(#1%)%] Casting {(.-)}")
            if what == "SpellID: 11567, Tag: 1" then
                mh[#mh + 1] = tonumber(t)
            elseif what == "OtherID: 3, Tag: 15" then
                oh[#oh + 1] = tonumber(t)
            end
        end
        local fury = require("Forever.helpers.warrior_world").Fury
        local w = fury.WORLD.weapons
        assert.is_near(mh[2] - mh[1], w[1][3], 0.02)
        assert.is_near(oh[2] - oh[1], w[2][3], 0.02)
        assert.are.same({ w[1][3], w[2][3] }, fury.character().speed)
    end)
end)

-- FURY-WEAPONS fix round 1: a swing pays rage by the weapon's BASE speed (main hand 2.8 s, off hand 1.5 s), not by the
-- Flurry period it lands at: the a4bb log's first crits, Tag 14 "Gained 19.376 rage" and Tag 15 "Gained 7.785 rage".
describe("the Fury world's swing rage", function()
    it("pays the log's crit amounts", function()
        local ww = require("Forever.helpers.warrior_world")
        local gate = require("Forever.helpers.fury_gate")
        local C = gate.content(60)
        ww.wrng = {
            chance = function()
                return false
            end,
        }
        assert.is_near(19.376, C.gain(1, 1, 0, "CRITICAL", C.character()), 0.001)
        assert.is_near(7.785, C.gain(1, 2, 0, "CRITICAL", C.character()), 0.001)
        ww.wrng = nil
    end)
end)

-- FURY-WEAPONS fix round 2: the Fury world tells the addon what it prices by. The client's attack speeds are the Flurry
-- periods (2.11 / 1.13 s) and its melee haste the Flurry's, so the addon's own base read (swingBase = speed x (1 +
-- haste)) is the weapons' base speed the world pays by (2.8 / 1.5), never above it (lo stays a floor).
describe("the Fury world's reads", function()
    it("gives the addon base 2.8 / 1.5 at periods 2.11 / 1.13", function()
        local H = headless.new({ character = ww.Fury.character(), pack = "Fury (wowsims.com)" })
        assert.are.same({}, H.loadErrors)
        assert(headless.cycle(H, H.ctl.now + 0.2))
        local main, off = H.api.UnitAttackSpeed("player")
        assert.are.same({ 2.11, 1.13 }, { main, off })
        local st = H.Hekili.State
        for hand, price in ipairs({ 2.8, 1.5 }) do
            assert.is_near(price, st.swingBase(hand), 0.01)
            assert.is_true(st.swingBase(hand) <= price)
            assert.is_near(price, H.ns.VirtualState.SwingBase(hand), 0.01) -- the belief's own base read
        end
    end)
end)
