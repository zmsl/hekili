-- tests/Forever/cooldown_on_event_spec.lua (lane cooldown-on-event, L2012; from PR zmsl/hekili#22, reported by
-- himea-saito): a spell whose cooldown starts when its effect ends (spell attribute 0x02000000, "cooldown on event":
-- Divine Favor, Presence of Mind, Nature's Swiftness, ...) declares the aura with `cooldownAfter`, and the core holds its
-- cooldown while that aura is up and starts it when the aura is spent or runs out: in the read (the belief, in combat)
-- and in the forecast (the simulation).
local headless = require("Game.harness.headless")
local fake = require("Game.State.helpers.fake_api")
local ld = require("Forever.helpers.load_druid")

local SECRET = fake.SECRET
local DIVINE_FAVOR, HOLY_SHOCK, AMPLIFY_CURSE = 20216, 1311606, 18288
local RUNNING = { isActive = true, isOnGCD = false, startTime = SECRET, duration = SECRET } -- the client, in combat

local function boot(C)
    local H = headless.new({ character = C.character(), pack = C.PACK })
    assert.are.same({}, H.loadErrors)
    H.ctl.inRange.target, H.ctl.level.target = true, 60
    H.Fire("PLAYER_TARGET_CHANGED")
    local t = H.ctl.now + 0.2
    assert(headless.cycle(H, t))
    H.Fire("PLAYER_REGEN_DISABLED")
    return H, t
end

local function cast(H, t, n, id)
    H.ctl.now = t
    H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. n, id)
    assert(headless.cycle(H, t + 0.1))
end

local function near(want, got, eps)
    assert(math.abs(want - got) <= (eps or 0.3), ("want %.2f, got %.2f"):format(want, got))
end

describe("a cooldown that starts when its aura ends (cooldownAfter)", function()
    it("is a registered ability field naming an aura", function()
        local H = headless.new({
            character = require("Forever.helpers.paladin_world").HolyShock.character(),
            pack = "Holy Shock (wowsims.com)",
        })
        local row = H.ns.Fields.rows.ability.cooldownAfter
        assert.is_table(row)
        assert.are.equal("aura", row.type)
    end)

    -- the read: Divine Favor pressed in combat is held while its charge is up, then runs 120 s from Holy Shock's spend
    it("holds Divine Favor while its charge is up and runs it from the spend (the read)", function()
        local H, t = boot(require("Forever.helpers.paladin_world").HolyShock)
        local st = H.Hekili.State
        cast(H, t + 1, 1, DIVINE_FAVOR)
        st.reset("Primary", true)
        assert.is_true(st.buff.divine_favor.up)
        assert.is_false(st.cooldown.divine_favor.ready)
        assert.is_true(st.cooldown.divine_favor.remains > 1000, tostring(st.cooldown.divine_favor.remains))

        -- 10 s later Holy Shock spends the charge: the client starts the cooldown then
        t = t + 11
        H.ctl.cooldown[DIVINE_FAVOR] = RUNNING
        cast(H, t, 2, HOLY_SHOCK)
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t + 0.2))
        st.reset("Primary", true)
        assert.is_false(st.buff.divine_favor.up)
        near(120 - 0.2, st.cooldown.divine_favor.remains)

        -- and keeps running (no frozen "ready in 0.5 s")
        t = t + 60
        H.ctl.now = t
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t))
        st.reset("Primary", true)
        near(60, st.cooldown.divine_favor.remains)
        assert.are.same({}, H.errors)
    end)

    -- the client's cooldown edge comes a poll after our spend (the flag still reads ready then): the run is from the spend
    it("runs Divine Favor from the spend when the client's edge comes after it", function()
        local H, t = boot(require("Forever.helpers.paladin_world").HolyShock)
        local st = H.Hekili.State
        cast(H, t + 1, 1, DIVINE_FAVOR)
        t = t + 11
        cast(H, t, 2, HOLY_SHOCK) -- the fake's flag still ready (isActive false)
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t + 0.2))
        H.ctl.now = t + 0.3
        H.ctl.cooldown[DIVINE_FAVOR] = RUNNING
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t + 0.4))
        st.reset("Primary", true)
        near(120 - 0.4, st.cooldown.divine_favor.remains)
        t = t + 30
        H.ctl.now = t
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t))
        st.reset("Primary", true)
        near(90, st.cooldown.divine_favor.remains)
        assert.are.same({}, H.errors)
    end)

    -- the forecast: a press holds it, a spend starts it from the spend
    it("holds Divine Favor after a forecast press and starts it at the forecast spend", function()
        local H, t = boot(require("Forever.helpers.paladin_world").HolyShock)
        local st = H.Hekili.State
        assert(headless.cycle(H, t + 1))
        st.reset("Primary", true)
        assert.is_true(st.cooldown.divine_favor.ready)
        st.setCooldown("divine_favor", 120) -- the forecast's press (Engine/Sim/Core.lua), then its handler
        st.runHandler("divine_favor")
        assert.is_true(st.buff.divine_favor.up)
        assert.is_true(st.cooldown.divine_favor.remains > 1000, tostring(st.cooldown.divine_favor.remains))
        st.advance(5)
        st.runHandler("holy_shock") -- spends the charge
        assert.is_false(st.buff.divine_favor.up)
        near(120, st.cooldown.divine_favor.remains, 0.01)
        assert.are.same({}, H.errors)
    end)

    -- a timed aura: Amplify Curse's 30 s runs out unspent, the cooldown starts at its expiry
    it("starts Amplify Curse's cooldown when its 30 s aura runs out (forecast and read)", function()
        local C = require("Forever.helpers.warlock_world").Affliction
        local H, t = boot(C)
        local st = H.Hekili.State
        assert(headless.cycle(H, t + 1))
        st.reset("Primary", true)
        st.setCooldown("amplify_curse", 180)
        st.runHandler("amplify_curse")
        near(30 + 180, st.cooldown.amplify_curse.remains, 0.01)
        st.advance(40)
        near(170, st.cooldown.amplify_curse.remains, 0.01)

        -- the read: pressed in combat, never spent; the client starts the cooldown at the expiry
        cast(H, t + 2, 1, AMPLIFY_CURSE)
        t = t + 2 + 31
        H.ctl.now = t
        H.ctl.cooldown[AMPLIFY_CURSE] = RUNNING
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t))
        st.reset("Primary", true)
        near(180 - 1, st.cooldown.amplify_curse.remains)
        assert.are.same({}, H.errors)
    end)
end)

-- Each declared holder and one spender its pack models (the `now` in the read, the handler in the forecast): the
-- spend takes the aura down and starts the cooldown from it. Combustion (no spender modelled: its charges go on crits)
-- and Shadowform (only cancelled) have none.
describe("each declared holder's spend", function()
    local CASES = {
        { "mage_world", "Frost", "presence_of_mind", "frostbolt", 180 },
        { "druid_loop_world", "Balance", "natures_swiftness", "wrath", 180 },
        { "druid_loop_world", "Feral", "prowl", "ravage", 10 },
        { "shaman_world", "Elemental", "natures_swiftness", "lightning_bolt", 180 },
        { "rogue_world", "Combat", "cold_blood", "sinister_strike", 180 },
        { "rogue_world", "Subtlety", "stealth", "ambush", 10 },
        { "priest_world", "Shadow", "inner_focus", "mind_blast", 180 },
        { "warlock_world", "Affliction", "amplify_curse", "bane_of_agony", 180 },
    }
    for _, c in ipairs(CASES) do
        local holder, spender, cd = c[3], c[4], c[5]
        it(holder .. " is held, then runs from " .. spender .. " (read and forecast)", function()
            local C = require("Forever.helpers." .. c[1])[c[2]]
            local ch = C.character()
            local H0 = headless.new({ character = ch, pack = C.PACK })
            local ab = H0.Hekili.Class.abilities
            for _, key in ipairs({ holder, spender }) do -- known, whatever the content's kit
                ch.known[#ch.known + 1] = ab[key].id
            end
            local H = headless.new({ character = ch, pack = C.PACK })
            assert.are.same({}, H.loadErrors)
            H.ctl.inRange.target, H.ctl.level.target = true, 60
            H.Fire("PLAYER_TARGET_CHANGED")
            local t = H.ctl.now + 0.2
            assert(headless.cycle(H, t))
            local st = H.Hekili.State
            ab = H.Hekili.Class.abilities

            -- the forecast
            st.reset("Primary", true)
            st.setCooldown(holder, cd)
            st.runHandler(holder)
            assert.is_true(st.cooldown[holder].remains > cd, "forecast hold")
            st.advance(2)
            H.ns.spendResources(spender) -- as the forecast's press does (Engine/Sim/Core.lua): a cost charge's spend
            st.runHandler(spender)
            assert.is_false(st.buff[holder].up, "forecast spend")
            near(cd, st.cooldown[holder].remains, 0.01)

            -- the read (in combat but Prowl and Stealth, used before it)
            if holder ~= "prowl" and holder ~= "stealth" then
                H.Fire("PLAYER_REGEN_DISABLED")
            end
            cast(H, t + 1, 1, ab[holder].id)
            st.reset("Primary", true)
            assert.is_true(st.cooldown[holder].remains > cd, "read hold")
            t = t + 5
            H.ctl.cooldown[H.ns.VirtualState.KnownID(ab[holder].id)] = RUNNING -- the client answers the known rank
            cast(H, t, 2, ab[spender].id)
            H.Fire("SPELL_UPDATE_COOLDOWN")
            assert(headless.cycle(H, t + 0.2))
            st.reset("Primary", true)
            assert.is_false(st.buff[holder].up, "read spend")
            near(cd - 0.2, st.cooldown[holder].remains)
            assert.are.same({}, H.errors)
        end)
    end
end)

-- Every modelled spell of the class (wowsims pin ab0f00e4fc spells_auto_gen.go, Attr[0] & 0x02000000) declares its aura.
describe("the packs' cooldown-on-event spells", function()
    local DECLARED = {
        { "src/Hekili_Paladin/Paladin.lua", "PALADIN", { divine_favor = "divine_favor" } },
        {
            "src/Hekili_Mage/Mage.lua",
            "MAGE",
            { presence_of_mind = "presence_of_mind", combustion = "combustion" },
        },
        { "src/Hekili_Druid/Druid.lua", "DRUID", { natures_swiftness = "natures_swiftness", prowl = "prowl" } },
        { "src/Hekili_Shaman/Shaman.lua", "SHAMAN", { natures_swiftness = "natures_swiftness" } },
        { "src/Hekili_Rogue/Rogue.lua", "ROGUE", { cold_blood = "cold_blood", stealth = "stealth" } },
        { "src/Hekili_Priest/Priest.lua", "PRIEST", { inner_focus = "inner_focus", shadowform = "shadowform" } },
        { "src/Hekili_Warlock/Warlock.lua", "WARLOCK", { amplify_curse = "amplify_curse" } },
    }
    for _, d in ipairs(DECLARED) do
        it(d[2] .. " declares cooldownAfter on each", function()
            local w = ld.load(nil, d[1], d[2])
            for key, aura in pairs(d[3]) do
                assert.are.equal(aura, w.abilities[key] and w.abilities[key].cooldownAfter, key)
            end
        end)
    end
end)

-- The client's held flag (owner probe 2026-11-27, Feral prowling out of combat: C_Spell.GetSpellCooldown(5215) =
-- isEnabled false, isActive false, startTime set, duration 10; FR-1: isEnabled plain in combat; L2013): while a
-- cooldown-on-event effect is held the read is held, not ready, for any spell, declared or not, and the filled
-- startTime/duration are never a running cooldown. The release (isEnabled true, the cooldown running) starts it.
describe("the client's held flag (isEnabled false)", function()
    local FEIGN_DEATH = 5384 -- undeclared: no aura registered (L2014)
    local HELD = { isEnabled = false, isActive = false, isOnGCD = false, startTime = SECRET, duration = SECRET }

    -- Survival's world, Feign Death known (no kit has it)
    local function hunter(world)
        local C = require("Forever.helpers.hunter_world")[world or "Survival"]
        local ch = C.character()
        ch.known[#ch.known + 1] = FEIGN_DEATH
        local H = headless.new({ character = ch, pack = C.PACK })
        assert.are.same({}, H.loadErrors)
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        local t = H.ctl.now + 0.2
        assert(headless.cycle(H, t))
        return H, t
    end

    it("reads an undeclared spell held in combat as not ready, then runs it from the release", function()
        local H, t = hunter()
        local st = H.Hekili.State
        H.Fire("PLAYER_REGEN_DISABLED")
        cast(H, t + 1, 1, FEIGN_DEATH)
        H.ctl.cooldown[FEIGN_DEATH] = HELD
        H.Fire("SPELL_UPDATE_COOLDOWN")
        t = t + 41 -- 40 s held: past the press's 30 s
        H.ctl.now = t
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t))
        st.reset("Primary", true)
        assert.is_false(st.cooldown.feign_death.ready, "held")
        near(30, st.cooldown.feign_death.remains) -- at the earliest a full cooldown from now

        -- the release: the client runs it from now
        t = t + 1
        H.ctl.now = t
        H.ctl.cooldown[FEIGN_DEATH] = RUNNING
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t + 0.2))
        st.reset("Primary", true)
        near(30 - 0.2, st.cooldown.feign_death.remains)
        t = t + 20
        H.ctl.now = t
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t))
        st.reset("Primary", true)
        near(10, st.cooldown.feign_death.remains)
        assert.are.same({}, H.errors)
    end)

    -- no registered length: the belief holds it as the engine does (3600), not ready at now (review m1)
    it("holds a held spell with no registered cooldown in the belief too", function()
        local H, t = hunter()
        local I = H.ns.VirtualStateInternal
        I.ab.obj[I.ab.bySpell[FEIGN_DEATH]].cooldown = 0 -- the belief's copy (Engine/Schema/Tracked.lua)
        H.Fire("PLAYER_REGEN_DISABLED")
        H.ctl.now = t + 1
        H.ctl.cooldown[FEIGN_DEATH] = HELD
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t + 2))
        local rec = H.ns.VirtualState.Cooldown(FEIGN_DEATH, t + 2)
        assert.is_true(rec.est - (t + 2) > 3000, "belief ready in " .. (rec.est - (t + 2)))
        assert.are.same({}, H.errors)
    end)

    -- out of combat the times are plain and filled while held (Prowl's duration 10): never a running cooldown
    it("ignores a held read's filled startTime and duration out of combat", function()
        local H, t = hunter()
        local st = H.Hekili.State
        H.ctl.now = t
        H.ctl.cooldown[FEIGN_DEATH] =
            { isEnabled = false, isActive = false, isOnGCD = false, startTime = t - 25, duration = 30 }
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t + 0.1))
        st.reset("Primary", true)
        assert.is_false(st.cooldown.feign_death.ready, "held")
        near(30, st.cooldown.feign_death.remains) -- not 5 (startTime + duration)
        -- every reader (the displays too) gets the held shape, not the filled times
        local info = H.ns.Facade.C_Spell.GetSpellCooldown(FEIGN_DEATH)
        assert.are.same({ false, 0, 0 }, { info.isEnabled, info.startTime, info.duration })
        assert.are.same({}, H.errors)
    end)

    -- a declared one the belief never saw pressed (a reload mid-hold, in combat): the flag alone holds it, and the
    -- release starts it
    it("holds Divine Favor on the flag alone and runs it from the release", function()
        local H, t = boot(require("Forever.helpers.paladin_world").HolyShock)
        local st = H.Hekili.State
        H.ctl.now = t + 1
        H.ctl.cooldown[DIVINE_FAVOR] = HELD
        H.Fire("SPELL_UPDATE_COOLDOWN")
        t = t + 11
        H.ctl.now = t
        assert(headless.cycle(H, t))
        st.reset("Primary", true)
        assert.is_false(st.buff.divine_favor.up, "no aura believed")
        assert.is_false(st.cooldown.divine_favor.ready, "held")
        t = t + 1
        H.ctl.now = t
        H.ctl.cooldown[DIVINE_FAVOR] = RUNNING
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t + 0.2))
        st.reset("Primary", true)
        near(120 - 0.2, st.cooldown.divine_favor.remains)
        assert.are.same({}, H.errors)
    end)

    -- the belief's aura fell (our spend) but the client still holds it: the release, a fact, starts it, not our fall
    it("runs Divine Favor from the client's release, not a believed fall it did not follow", function()
        local H, t = boot(require("Forever.helpers.paladin_world").HolyShock)
        local st = H.Hekili.State
        cast(H, t + 1, 1, DIVINE_FAVOR)
        H.ctl.cooldown[DIVINE_FAVOR] = HELD
        H.Fire("SPELL_UPDATE_COOLDOWN")
        t = t + 11
        cast(H, t, 2, HOLY_SHOCK) -- the belief takes the charge down here
        st.reset("Primary", true)
        assert.is_false(st.buff.divine_favor.up, "believed spent")
        assert.is_false(st.cooldown.divine_favor.ready, "still held")
        t = t + 5 -- the client releases it 5 s later
        H.ctl.now = t
        H.ctl.cooldown[DIVINE_FAVOR] = RUNNING
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t + 0.2))
        st.reset("Primary", true)
        near(120 - 0.2, st.cooldown.divine_favor.remains)
        assert.are.same({}, H.errors)
    end)

    -- the belief missed the aura's fall (a spend the pack does not model, a cancel): the client's release is the
    -- fact that it was spent, so the believed aura goes down at the edge and nothing holds it on (review I1)
    it("runs Divine Favor from the client's release when the belief missed its aura's fall", function()
        local H, t = boot(require("Forever.helpers.paladin_world").HolyShock)
        local st = H.Hekili.State
        cast(H, t + 1, 1, DIVINE_FAVOR)
        H.ctl.cooldown[DIVINE_FAVOR] = HELD
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t + 1.1))
        t = t + 11 -- the client releases it, no modelled spender
        H.ctl.now = t
        H.ctl.cooldown[DIVINE_FAVOR] = RUNNING
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t + 0.2))
        st.reset("Primary", true)
        assert.is_false(st.buff.divine_favor.up, "taken down at the release")
        near(120 - 0.2, st.cooldown.divine_favor.remains)
        t = t + 130 -- the client reads it ready again
        H.ctl.now = t
        H.ctl.cooldown[DIVINE_FAVOR] = nil
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t))
        st.reset("Primary", true)
        assert.is_true(st.cooldown.divine_favor.ready, "ready after its cooldown")
        assert.are.same({}, H.errors)
    end)

    -- the same without the held flag (a client that reads it ready while held): the ready -> running edge is the release
    it("takes a missed aura down at a flagless client's ready -> running edge", function()
        local H, t = boot(require("Forever.helpers.paladin_world").HolyShock)
        local st = H.Hekili.State
        H.ctl.cooldown[DIVINE_FAVOR] = { isActive = false, isOnGCD = false, startTime = SECRET, duration = SECRET }
        H.Fire("SPELL_UPDATE_COOLDOWN") -- read ready, before the press and all through the hold
        cast(H, t + 1, 1, DIVINE_FAVOR)
        t = t + 11
        H.ctl.now = t
        H.ctl.cooldown[DIVINE_FAVOR] = RUNNING
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t + 0.2))
        st.reset("Primary", true)
        assert.is_false(st.buff.divine_favor.up, "taken down at the release")
        near(120 - 0.2, st.cooldown.divine_favor.remains)
        assert.are.same({}, H.errors)
    end)

    -- L2190 (owner snapshot 2026-12-05, build v0.12.1): a ready -> running edge the belief did not model (a flagless
    -- hold's release, a cast it missed) is the cooldown's start, not a probe "ready in 0.5 s" pushed each poll
    it("starts an unmodelled cooldown at the client's ready -> running edge", function()
        local H, t = hunter()
        local st = H.Hekili.State
        H.Fire("PLAYER_REGEN_DISABLED")
        H.Fire("SPELL_UPDATE_COOLDOWN") -- read ready
        t = t + 1
        H.ctl.now = t
        H.ctl.cooldown[FEIGN_DEATH] = RUNNING -- no cast heard
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t + 0.2))
        for k = 1, 40 do
            H.ctl.now = t + 0.2 + k * 0.5
            H.Fire("SPELL_UPDATE_COOLDOWN")
            assert(headless.cycle(H, H.ctl.now))
        end
        st.reset("Primary", true)
        assert.is_false(st.cooldown.feign_death.ready, "running")
        near(30 - 20.2, st.cooldown.feign_death.remains)
        assert.are.same({}, H.errors)
    end)

    -- M4 (1.0.1 stage-1 review): only the GCD running (isActive and isOnGCD) is no cooldown: it starts none in the belief
    it("starts no cooldown from a read where only the GCD runs", function()
        local H, t = hunter()
        H.Fire("PLAYER_REGEN_DISABLED")
        H.Fire("SPELL_UPDATE_COOLDOWN") -- read ready
        t = t + 1
        H.ctl.now = t
        H.ctl.cooldown[FEIGN_DEATH] = { isActive = true, isOnGCD = true, startTime = SECRET, duration = SECRET }
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t + 0.2))
        for k = 1, 4 do
            H.ctl.now = t + 0.2 + k * 0.5
            H.Fire("SPELL_UPDATE_COOLDOWN")
            assert(headless.cycle(H, H.ctl.now))
        end
        -- the belief's own record (the facade zeroes a GCD-only read, so st.cooldown would pass either way)
        local rec = H.ns.VirtualState.Cooldown(H.ns.VirtualState.KnownID(FEIGN_DEATH), H.ctl.now)
        assert.is_true(rec == nil or rec.est <= H.ctl.now, "no cooldown started")
        assert.are.same({}, H.errors)
    end)

    -- L2196 (1.0.1 Known issue): a login or /reload in combat while a spell's cooldown runs; the only fact is "not ready,
    -- start unknown". Raptor Strike (6 s, ranked high by the Survival list) is never suggested before its ready edge,
    -- and is at that edge's cycle
    it("never suggests a spell whose cooldown ran at the build before its ready edge, and does at the edge", function()
        local H, t = hunter()
        local VS, I = H.ns.VirtualState, H.ns.VirtualStateInternal
        local st, out = H.Hekili.State, H.Hekili.Engine.Output.Primary
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        local RS = VS.KnownID(H.Hekili.Class.abilities.raptor_strike.id)
        assert.are.equal(-1, I.ab.flag[I.ab.bySpell[RS]], "no flag read since the build")
        H.Fire("PLAYER_REGEN_DISABLED")
        H.ctl.cooldown[RS] = RUNNING
        local t0 = t + 0.5
        for k = 0, 10 do -- 5 s: inside the registered 6 s
            H.ctl.now = t0 + k * 0.5
            H.Fire("SPELL_UPDATE_COOLDOWN")
            assert(headless.cycle(H, H.ctl.now))
            for i = 1, out.count do -- a later slot may forecast it, never before the full length's end
                local r = out.recs[i]
                local early = r.actionName == "raptor_strike" and r.time < 6 - k * 0.5 - 0.1
                assert.is_false(early, ("slot %d at +%.1f in %.2f"):format(i, k * 0.5, r.time or -1))
            end
        end
        st.reset("Primary", true)
        near(6 - 5, st.cooldown.raptor_strike.remains)
        -- the ready edge: available at once
        H.ctl.now = t0 + 5.2
        H.ctl.cooldown[RS] = nil
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, H.ctl.now))
        st.reset("Primary", true)
        assert.is_true(st.cooldown.raptor_strike.ready)
        local seen = false
        for i = 1, out.count do
            seen = seen or out.recs[i].actionName == "raptor_strike"
        end
        assert.is_true(seen, "suggested at the ready edge")
        assert.are.same({}, H.errors)
    end)

    -- L2196 F1: built out of combat, the cooldown's times read plain before the pull: the exact ready time, kept once
    -- combat hides the times
    it("keeps the exact ready time a plain read before the pull gave a cooldown running at the build", function()
        local H, t = hunter()
        local VS, I = H.ns.VirtualState, H.ns.VirtualStateInternal
        local st, out = H.Hekili.State, H.Hekili.Engine.Output.Primary
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        local RS = VS.KnownID(H.Hekili.Class.abilities.raptor_strike.id)
        assert.are.equal(-1, I.ab.flag[I.ab.bySpell[RS]], "no flag read since the build")
        local t0 = t + 0.5
        H.ctl.now = t0
        H.ctl.cooldown[RS] = { isActive = true, isOnGCD = false, startTime = t0 - 2, duration = 6 } -- 4 s left
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert.is_false(I.inCombat, "read out of combat")
        assert(headless.cycle(H, t0))
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        H.ctl.cooldown[RS] = RUNNING -- the times secret from here on
        for k = 0, 7 do -- 3.5 s: inside the 4 s left
            H.ctl.now = t0 + k * 0.5
            H.Fire("SPELL_UPDATE_COOLDOWN")
            assert(headless.cycle(H, H.ctl.now))
            st.reset("Primary", true)
            near(4 - k * 0.5, st.cooldown.raptor_strike.remains, 0.05)
            for i = 1, out.count do
                local r = out.recs[i]
                local early = r.actionName == "raptor_strike" and r.time < 4 - k * 0.5 - 0.1
                assert.is_false(early, ("slot %d at +%.1f in %.2f"):format(i, k * 0.5, r.time or -1))
            end
        end
        -- the ready edge: available at once
        H.ctl.now = t0 + 4
        H.ctl.cooldown[RS] = nil
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, H.ctl.now))
        st.reset("Primary", true)
        assert.is_true(st.cooldown.raptor_strike.ready)
        assert.are.same({}, H.errors)
    end)

    -- L8: no shipped spell has charges, so Strider Kick is given two (an 8 s recharge) in Survival Melee's world (its
    -- talent: the Survival build lost it at wowsims 09ff1b358c, HUN H1). Both spent,
    -- the client's flag not ready: the engine's charges count up every poll to the true edge (never frozen at the 0.5 s
    -- probe for the last polls), and the edge brings back one charge, not a phantom second one at the probe's end
    it("counts a charged spell's last recharge down to its edge and credits one charge there (L8)", function()
        local H, t = hunter("SurvivalMelee")
        local VS, st = H.ns.VirtualState, H.Hekili.State
        local SK = H.Hekili.Class.abilities.strider_kick
        SK.charges, SK.recharge = 2, 8
        H.ns.BuildTracked()
        local ID = VS.KnownID(SK.id)
        assert.is_truthy(VS.Charges(ID, t), "the belief built it charged")
        -- the client's answer in combat: a charge spell, its times secret (a plain nil is "no charges" to the facade)
        H.ctl.charges[ID] =
            { currentCharges = SECRET, maxCharges = 2, cooldownStartTime = SECRET, cooldownDuration = SECRET }
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        local t1 = t + 1
        cast(H, t1, 1, ID)
        H.ctl.cooldown[ID] = RUNNING -- the second press takes the last charge; the first's recharge ends at t1 + 8
        cast(H, t1 + 1.5, 2, ID)
        local last = -1
        for k = 0, 9 do -- the last second: the engine's count climbs every poll
            H.ctl.now = t1 + 7 + k * 0.1
            H.Fire("SPELL_UPDATE_COOLDOWN")
            assert(headless.cycle(H, H.ctl.now))
            st.reset("Primary", true)
            local f = st.cooldown.strider_kick.charges_fractional
            assert(f > last, ("frozen at +%.1f: %.3f"):format(7 + k * 0.1, f))
            last = f
        end
        H.ctl.cooldown[ID] = nil -- the edge: one charge back, the next recharge from here
        for k = 0, 75 do
            H.ctl.now = t1 + 8 + k * 0.1
            H.Fire("SPELL_UPDATE_COOLDOWN")
            assert(headless.cycle(H, H.ctl.now))
            st.reset("Primary", true)
            assert.are.equal(1, st.cooldown.strider_kick.charges, ("a phantom charge at +%.1f"):format(8 + k * 0.1))
        end
        H.ctl.now = t1 + 16.1
        assert(headless.cycle(H, H.ctl.now))
        st.reset("Primary", true)
        assert.are.equal(2, st.cooldown.strider_kick.charges)
        assert.are.same({}, H.errors)
    end)

    -- L2190's numbers: a missed earlier press is a full modelled cooldown from its edge, pulled back by the ready read;
    -- then Inner Focus pressed at 7721.62, spent by Mind Blast 1.57 s later, read at 7784.91: running from the spend
    -- (~118 s left), with the client held or flagless
    for _, shape in ipairs({ { "held", HELD }, { "flagless", { isActive = false, isOnGCD = false } } }) do
        it("runs Inner Focus from its spend after a missed press (L2190, " .. shape[1] .. ")", function()
            local C = require("Forever.helpers.priest_world").Shadow
            local ch = C.character()
            ch.known[#ch.known + 1] = 14751
            ch.known[#ch.known + 1] = 8092
            local H, t = boot({
                character = function()
                    return ch
                end,
                PACK = C.PACK,
            })
            local st, ab = H.Hekili.State, H.Hekili.Class.abilities
            local IF = H.ns.VirtualState.KnownID(ab.inner_focus.id)
            local function poll(to, step)
                while H.ctl.now + step <= to do
                    H.ctl.now = H.ctl.now + step
                    H.Fire("SPELL_UPDATE_COOLDOWN")
                    assert(headless.cycle(H, H.ctl.now))
                end
            end
            H.ctl.now = t
            H.ctl.cooldown[IF] = RUNNING -- an earlier press the belief missed
            poll(t + 5, 0.5)
            H.ctl.cooldown[IF] = nil -- ready again
            poll(t + 6, 0.5)
            local t0 = t + 7 -- 7721.62
            H.ctl.now = t0
            H.ctl.cooldown[IF] = shape[2]
            H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", ab.inner_focus.id)
            H.Fire("SPELL_UPDATE_COOLDOWN")
            poll(t0 + 1.5, 0.25)
            H.ctl.now = t0 + 1.57 -- 7723.19: Mind Blast spends it
            H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", ab.mind_blast.id)
            assert(headless.cycle(H, H.ctl.now))
            H.ctl.cooldown[IF] = RUNNING -- the client's release
            poll(t0 + 63.29, 0.25) -- 7784.91
            st.reset("Primary", true)
            assert.is_false(st.cooldown.inner_focus.ready, "running")
            near(180 - (H.ctl.now - t0 - 1.57), st.cooldown.inner_focus.remains)
            assert.are.same({}, H.errors)
        end)
    end

    -- the first item ability by name (a stable pick): its key, ability and the item ID its cooldown reads
    local function itemAbility(H)
        local key
        for k, a in pairs(H.Hekili.Class.abilities) do
            if type(k) == "string" and k:match("^[a-z_]+$") and type(a.item) == "number" and (a.cooldown or 0) > 0 then
                key = (key == nil or k < key) and k or key
            end
        end
        assert.is_string(key, "an item ability")
        local a = H.Hekili.Class.abilities[key]
        H.ctl.inventory[13] = a.item -- worn: the belief reads no unworn item's cooldown (TRK-0)
        H.Fire("PLAYER_EQUIPMENT_CHANGED")
        return key, a, a.itemCd or a.item
    end

    -- an item held until its effect ends (the client's enable 0 with its length filled, Sources/Spellbook.lua
    -- itemReady): held in the read, from now
    it("reads an item's held cooldown (enable 0, a length) as not ready", function()
        local H, t = hunter()
        local st = H.Hekili.State
        local key, a, item = itemAbility(H)
        H.ctl.itemCooldown[item] = { t - 5, 60, 0 }
        H.ctl.now = t
        assert(headless.cycle(H, t + 0.1))
        st.reset("Primary", true)
        assert.is_true(st.cooldown[key].true_remains >= a.cooldown - 0.3, key .. " " .. st.cooldown[key].true_remains)
        assert.are.same({}, H.errors)
    end)

    -- an idle item may read enable 0 / false with no duration (stage-5 review I1: no capture of a worn idle trinket;
    -- ForeverAuras forces the flag on at duration 0): ready, as before the lane, in the read and in the belief
    for _, e in ipairs({ 0, false }) do
        it("reads an idle item (0, 0, " .. tostring(e) .. ") as ready", function()
            local H, t = hunter()
            local st = H.Hekili.State
            local key, _, item = itemAbility(H)
            H.ctl.itemCooldown[item] = { t - 5, 60, 1 } -- running first: the belief learns a ready time
            H.ctl.now = t
            H.Fire("SPELL_UPDATE_COOLDOWN")
            assert(headless.cycle(H, t + 0.1))
            local rec = H.ns.VirtualState.ItemCooldown(item, t + 0.1)
            near(t + 55, rec.est)
            H.ctl.itemCooldown[item] = { 0, 0, e }
            H.ctl.now = t + 0.2
            H.Fire("SPELL_UPDATE_COOLDOWN")
            assert(headless.cycle(H, t + 0.3))
            st.reset("Primary", true)
            near(0, st.cooldown[key].true_remains)
            rec = H.ns.VirtualState.ItemCooldown(item, t + 0.3)
            assert.is_true(rec.est <= t + 0.3, "belief ready in " .. (rec.est - (t + 0.3)))
            assert.are.same({}, H.errors)
        end)
    end

    -- the same for a spell: the flag off with no duration is not a hold (a held read carries its length, as Prowl's 10)
    it("reads an undeclared spell's (0, 0, false) as ready", function()
        local H, t = hunter()
        local st = H.Hekili.State
        H.ctl.now = t
        H.ctl.cooldown[FEIGN_DEATH] =
            { isEnabled = false, isActive = false, isOnGCD = false, startTime = 0, duration = 0 }
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t + 0.1))
        st.reset("Primary", true)
        assert.is_true(st.cooldown.feign_death.ready, tostring(st.cooldown.feign_death.remains))
        local rec = H.ns.VirtualState.Cooldown(FEIGN_DEATH, t + 0.1)
        assert.is_true(rec.est <= t + 0.1, "belief ready in " .. (rec.est - (t + 0.1)))
        assert.are.same({}, H.errors)
    end)

    -- the same with a secret startTime (the policy's path, Facade.lua flags()): a known-zero duration is no hold
    it("reads an undeclared spell's (secret, 0, false) as ready", function()
        local H, t = hunter()
        local st = H.Hekili.State
        H.ctl.now = t
        H.ctl.cooldown[FEIGN_DEATH] =
            { isEnabled = false, isActive = false, isOnGCD = false, startTime = SECRET, duration = 0 }
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t + 0.1))
        local info = H.ns.Facade.C_Spell.GetSpellCooldown(FEIGN_DEATH)
        assert.is_true(info.isEnabled)
        st.reset("Primary", true)
        assert.is_true(st.cooldown.feign_death.ready, tostring(st.cooldown.feign_death.remains))
        assert.are.same({}, H.errors)
    end)

    -- a declared one: (0, 0, false) is ready on its own, held only while its declared aura is up (the pack's field)
    it("reads Divine Favor's (0, 0, false) as ready, and held while its aura is up", function()
        local IDLE = { isEnabled = false, isActive = false, isOnGCD = false, startTime = 0, duration = 0 }
        local H, t = boot(require("Forever.helpers.paladin_world").HolyShock)
        local st = H.Hekili.State
        H.Fire("PLAYER_REGEN_ENABLED") -- plain times: out of combat
        H.ctl.now = t + 0.5
        H.ctl.cooldown[DIVINE_FAVOR] = IDLE
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t + 0.6))
        st.reset("Primary", true)
        assert.is_true(st.cooldown.divine_favor.ready, tostring(st.cooldown.divine_favor.remains))
        cast(H, t + 1, 1, DIVINE_FAVOR)
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t + 1.2))
        st.reset("Primary", true)
        assert.is_true(st.buff.divine_favor.up)
        assert.is_false(st.cooldown.divine_favor.ready, "held through its aura")
        assert.are.same({}, H.errors)
    end)

    -- review M1: plain times with a secret flag: unknown, not held, and no reader gets the secret
    it("answers a secret isEnabled with plain times as unknown, not held", function()
        local H, t = hunter()
        local st = H.Hekili.State
        H.ctl.now = t
        H.ctl.cooldown[FEIGN_DEATH] =
            { isEnabled = SECRET, isActive = false, isOnGCD = false, startTime = 0, duration = 0 }
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert(headless.cycle(H, t + 0.1))
        local info = H.ns.Facade.C_Spell.GetSpellCooldown(FEIGN_DEATH)
        assert.is_false(rawequal(info.isEnabled, SECRET), "the secret passed through")
        assert.are_not.equal(false, info.isEnabled)
        st.reset("Primary", true)
        assert.is_true(st.cooldown.feign_death.ready, tostring(st.cooldown.feign_death.remains))
        assert.are.same({}, H.errors)
    end)
end)
