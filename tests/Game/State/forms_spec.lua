-- tests/Game/State/forms_spec.lua: the forms source (Sources/Forms.lua). Stances are shapeshift forms, not walked
-- auras: the plain form reads put the active form's tracked player aura up with no expiry and the others down, at the
-- first poll after build and on UPDATE_SHAPESHIFT_FORM; a later aura walk that does not list it leaves it up.
local load = require("Game.State.helpers.load")
local fake = require("Game.State.helpers.fake_api")

local FORM_A, FORM_B, OTHER = 2457, 2458, 1099

local function def(ids, error)
    local auras, auraIds = {}, {}
    for i = 1, #ids do
        auras[i], auraIds[i] = { key = "a" .. ids[i], id = ids[i] }, { ids[i] }
    end
    return {
        error = error, -- the core's error channel, carried in the build
        abilities = { { key = "stance" } }, -- the stance cast (ability 1)
        abilityIds = { { FORM_B } },
        abilitySlot = { 0 },
        resources = {},
        auras = auras,
        auraIds = auraIds,
        talents = {},
        units = { "player", "target" },
    }
end

describe("forms", function()
    local VS, I, S, Obs, api, ctl, warnings

    before_each(function()
        api, ctl = fake.new()
        local ns = load.module()
        warnings = {}
        VS, I = ns.VirtualState, ns.VirtualStateInternal
        S, Obs = I.Sources, VS.Obs
        ctl.forms = { FORM_A, FORM_B }
        ctl.form = 1
    end)

    local function warn(msg, ...) -- the core's error channel (Utils.lua's ns.Error), stubbed
        warnings[#warnings + 1] = string.format(msg, ...)
    end

    local function start(ids)
        ctl.now = 1
        I.Build(ids.auras and ids or def(ids, warn), 1)
        VS.Start(api)
    end

    local function poll(t)
        ctl.now = t
        ctl.Tick(t)
        S.RunPolls(t)
        I.Fold(t)
        I.Settle(t)
    end

    it("puts the active form's aura up with no expiry and the others down at the first poll", function()
        start({ FORM_A, FORM_B, OTHER })
        poll(10)
        local rec, stacks, applied = VS.Aura("player", FORM_A, 10)
        assert.are.same({ math.huge, 1, 10, "observed" }, { rec.est, stacks, applied, rec.basis })
        assert.is_nil(VS.Aura("player", FORM_B, 10))
        assert.is_nil(VS.Aura("player", OTHER, 10))
    end)

    it("moves the aura on a form change", function()
        start({ FORM_A, FORM_B })
        poll(10)
        ctl.form = 2
        ctl.now = 11
        ctl.Fire("UPDATE_SHAPESHIFT_FORM")
        poll(11)
        assert.is_nil(VS.Aura("player", FORM_A, 11))
        assert.are.equal(math.huge, VS.Aura("player", FORM_B, 11).est)
        ctl.form = 0
        ctl.now = 12
        ctl.Fire("UPDATE_SHAPESHIFT_FORM")
        poll(12)
        assert.is_nil(VS.Aura("player", FORM_A, 12))
        assert.is_nil(VS.Aura("player", FORM_B, 12))
    end)

    it("keeps the form aura up through a full aura walk that does not list it", function()
        start({ FORM_A, FORM_B, OTHER })
        poll(10)
        local inst = select(4, VS.Aura("player", FORM_A, 10))
        ctl.now = 11
        ctl.auras.player.HELPFUL[1] = { spellId = OTHER, expirationTime = 0, applications = 0 }
        ctl.Fire("UNIT_AURA", "player")
        poll(11)
        assert.are.equal(inst, select(4, VS.Aura("player", FORM_A, 11)))
        ctl.auras.player.HELPFUL[1] = nil
        ctl.Fire("UNIT_AURA", "player")
        poll(12)
        assert.is_nil(VS.Aura("player", OTHER, 12)) -- a walked aura still goes down
        assert.are.equal(inst, select(4, VS.Aura("player", FORM_A, 12)))
    end)

    it("agrees with a walk that lists the form aura (a form that is also a buff)", function()
        start({ FORM_A, FORM_B })
        ctl.now = 10
        ctl.auras.player.HELPFUL[1] = { spellId = FORM_A, expirationTime = 0, applications = 0 }
        ctl.Fire("UNIT_AURA", "player")
        poll(10)
        local rec, stacks, _, inst = VS.Aura("player", FORM_A, 10)
        assert.are.same({ math.huge, 1 }, { rec.est, stacks })
        ctl.now = 11
        ctl.Fire("UPDATE_SHAPESHIFT_FORM")
        poll(11)
        assert.are.equal(inst, select(4, VS.Aura("player", FORM_A, 11)))
    end)

    it(
        "reads the form after a stance cast folded in the same frame (the cast's modelled expiry does not stick)",
        function()
            start({ FORM_A, FORM_B })
            poll(10)
            I.On(Obs.CastSuccess, function(_, t) -- the stance's `now` applyBuff: a modelled 3600 s expiry
                I.AuraModel(1, 2, t, t + 3600, 1, t, Obs.CastSuccess, false)
            end)
            ctl.now, ctl.form = 11, 2
            S.Stage(Obs.CastSuccess, 11, 1) -- staged, as Sources/Casts.lua does
            ctl.Fire("UPDATE_SHAPESHIFT_FORM") -- the same frame
            poll(11)
            assert.are.equal(math.huge, VS.Aura("player", FORM_B, 11).est)
            assert.is_nil(VS.Aura("player", FORM_A, 11))
        end
    )

    it("forgets the form marks on a rebuild: a non-form aura at a form's old index goes down on a walk", function()
        start({ FORM_A, OTHER })
        poll(10)
        I.Build(def({ OTHER, FORM_B }), 10) -- OTHER now has FORM_A's index; no form is active
        ctl.form = 0
        ctl.auras.player.HELPFUL[1] = { spellId = OTHER, expirationTime = 0, applications = 0 }
        ctl.now = 11
        ctl.Fire("UNIT_AURA", "player")
        poll(11)
        assert.is_not_nil(VS.Aura("player", OTHER, 11))
        ctl.auras.player.HELPFUL[1] = nil
        ctl.Fire("UNIT_AURA", "player")
        poll(12)
        assert.is_nil(VS.Aura("player", OTHER, 12))
    end)

    it("leaves the target's walk alone: a target aura at a form's index still goes down", function()
        start({ FORM_A, OTHER })
        poll(10)
        ctl.now = 11
        ctl.auras.target.HELPFUL[1] = { spellId = FORM_A, expirationTime = 0, applications = 0 }
        ctl.Fire("UNIT_AURA", "target")
        poll(11)
        assert.is_not_nil(VS.Aura("target", FORM_A, 11))
        ctl.auras.target.HELPFUL[1] = nil
        ctl.Fire("UNIT_AURA", "target")
        poll(12)
        assert.is_nil(VS.Aura("target", FORM_A, 12))
    end)

    it("hands the form auras back to the walk when a form read is not plain", function()
        start({ FORM_A, FORM_B })
        poll(10)
        ctl.form = fake.SECRET
        ctl.now = 11
        ctl.Fire("UPDATE_SHAPESHIFT_FORM")
        poll(11)
        assert.is_not_nil(VS.Aura("player", FORM_A, 11)) -- a secret read changes nothing by itself
        ctl.Fire("UNIT_AURA", "player") -- a clean walk without it: down
        poll(12)
        assert.is_nil(VS.Aura("player", FORM_A, 12))
    end)

    it("does nothing for a class with no tracked form aura", function()
        start({ OTHER })
        local gen = VS.AuraGen("player")
        poll(10)
        ctl.Fire("UPDATE_SHAPESHIFT_FORM")
        poll(11)
        assert.are.equal(gen, VS.AuraGen("player"))
        assert.are.equal(0, I.log.n)
    end)

    it("warns once per build about a client form whose spell matches no registered aura", function()
        start({ FORM_A })
        poll(10)
        assert.are.same(
            { "Forever: shapeshift form 2 (spell 2458) matches no registered aura; the belief cannot see this form" },
            warnings
        )
        ctl.Fire("UPDATE_SHAPESHIFT_FORM")
        poll(11)
        assert.are.equal(1, #warnings) -- the same build: no repeat
        I.Build(def({ FORM_A }, warn), 11)
        poll(12)
        assert.are.equal(2, #warnings)
    end)

    it("does not warn when every client form is registered", function()
        start({ FORM_A, FORM_B })
        poll(10)
        assert.are.same({}, warnings)
    end)

    -- Lane form-reread (L2037): the form is re-read every poll and logged only when the client's answer changes; a
    -- changed answer that contradicts our own form cast within I.SAME_FRAME waits; a usable ability whose registered
    -- `form` names a form proves it against a 0 answer. Bear stands for FORM_A, Cat for FORM_B.
    local MAUL, SHRED = 3001, 3002
    local function startForms(form, proof)
        local d = def({ FORM_A, FORM_B }, warn)
        d.abilities[2], d.abilityIds[2], d.abilitySlot[2] = { key = "bear" }, { FORM_A }, 0
        if proof then
            d.abilities[3], d.abilityIds[3], d.abilitySlot[3] = { key = "maul", form = "a" .. FORM_A }, { MAUL }, 1
            d.abilities[4], d.abilityIds[4], d.abilitySlot[4] = { key = "shred", form = "a" .. FORM_B }, { SHRED }, 1
            d.resources = { { key = "rage", type = 1, token = "RAGE", max = 100, rest = false } }
        end
        ctl.form = form
        start(d)
    end
    -- our form cast as the client sends it, its `now` as the Druid pack's: the other form down, this one up for 3600 s
    local function cast(spell, t)
        local j = spell == FORM_A and 1 or 2
        I.On(Obs.CastSuccess, function(o, at)
            if I.ab.bySpell[spell] == o.a then
                I.AuraModel(1, 3 - j, at, 0, 0, at, Obs.CastSuccess, false)
                I.AuraModel(1, j, at, at + 3600, 1, at, Obs.CastSuccess, false)
            end
        end)
        ctl.now = t
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. t, spell)
    end
    local function up(id, t)
        local rec = VS.Aura("player", id, t)
        return rec ~= nil and rec.est > t
    end

    it(
        "(a) keeps our Bear cast when the form event's read still says no form, and reads Bear once the client does",
        function()
            startForms(0)
            poll(10)
            cast(FORM_A, 11) -- the client still answers 0 at the form event
            ctl.Fire("UPDATE_SHAPESHIFT_FORM")
            poll(11)
            assert.is_true(up(FORM_A, 11))
            ctl.form = 1 -- the client catches up with no later event
            poll(11.016)
            local rec = VS.Aura("player", FORM_A, 11.016)
            assert.are.same({ math.huge, "observed" }, { rec.est, rec.basis })
        end
    )

    it("(a) keeps our Bear cast while the client's answer stays no form (an unchanged answer is no news)", function()
        startForms(0)
        poll(10)
        cast(FORM_A, 11)
        ctl.Fire("UPDATE_SHAPESHIFT_FORM")
        for _, t in ipairs({ 11, 11.016, 11.2, 12, 20 }) do
            poll(t)
            assert.is_true(up(FORM_A, t), tostring(t))
        end
    end)

    it(
        "(a) keeps a walk's Bear read before our cast against the same frame's no-form read (the snapshot's order)",
        function()
            startForms(0)
            poll(10)
            ctl.now = 11
            ctl.auras.player.HELPFUL[1] = { spellId = FORM_A, expirationTime = 0, applications = 0 }
            ctl.Fire("UNIT_AURA", "player") -- the walk lists Bear Form first: our cast's write is blocked (the read wins)
            cast(FORM_A, 11)
            ctl.Fire("UPDATE_SHAPESHIFT_FORM") -- GetShapeshiftForm still 0
            poll(11)
            assert.is_true(up(FORM_A, 11))
            ctl.auras.player.HELPFUL[1] = nil -- the walk then drops it: a form aura is left to the form reads
            ctl.now = 12
            ctl.Fire("UNIT_AURA", "player")
            poll(12)
            assert.is_true(up(FORM_A, 12))
        end
    )

    it(
        "(b) keeps Cat through a powershift whose only form event reads no form, and reads Cat when the client does",
        function()
            startForms(2)
            poll(10)
            assert.is_true(up(FORM_B, 10))
            ctl.form = 0 -- the cancel: Cat -> caster
            cast(FORM_B, 11) -- -> Cat, the same frame (a powershift macro)
            ctl.Fire("UPDATE_SHAPESHIFT_FORM")
            poll(11)
            assert.is_true(up(FORM_B, 11))
            ctl.form = 2 -- the client catches up a frame later, no event
            poll(11.016)
            assert.is_true(up(FORM_B, 11.016))
            poll(12)
            assert.is_true(up(FORM_B, 12))
        end
    )

    it("(b) reads the drop after our cast's window when the client stays at no form and nothing proves Cat", function()
        startForms(2)
        poll(10)
        ctl.form = 0
        cast(FORM_B, 11)
        ctl.Fire("UPDATE_SHAPESHIFT_FORM")
        poll(11)
        assert.is_true(up(FORM_B, 11))
        local t = 11 + I.SAME_FRAME + 0.01
        poll(t)
        assert.is_false(up(FORM_B, t))
    end)

    it(
        "(b) keeps Cat after a powershift while a Cat-only ability answers usable against a stuck no-form read",
        function()
            startForms(2, true)
            ctl.usable[SHRED] = { true, false }
            poll(10)
            ctl.form = 0
            cast(FORM_B, 11)
            ctl.Fire("UPDATE_SHAPESHIFT_FORM")
            for _, t in ipairs({ 11, 11.016, 11.2, 12 }) do
                poll(t)
                assert.is_true(up(FORM_B, t), tostring(t))
            end
        end
    )

    it("(c) a usable Bear-only ability proves Bear against a no-form read, within one poll", function()
        startForms(0, true)
        poll(10)
        assert.is_false(up(FORM_A, 10))
        ctl.usable[MAUL] = { true, false }
        poll(10.1)
        local rec = VS.Aura("player", FORM_A, 10.1)
        assert.are.same({ math.huge, "observed" }, { rec.est, rec.basis })
        assert.is_false(up(FORM_B, 10.1))
    end)

    it("(c) proves nothing from an ability short of power, from two forms at once, or against a named form", function()
        startForms(0, true)
        poll(10)
        ctl.usable[MAUL] = { false, true } -- short: not a proof
        poll(10.1)
        assert.is_false(up(FORM_A, 10.1))
        ctl.usable[MAUL], ctl.usable[SHRED] = { true, false }, { true, false } -- two forms: void
        poll(10.2)
        assert.is_false(up(FORM_A, 10.2))
        assert.is_false(up(FORM_B, 10.2))
        ctl.usable[SHRED], ctl.form = nil, 2 -- the client names Cat: Maul's answer does not beat it
        ctl.Fire("UPDATE_SHAPESHIFT_FORM")
        poll(10.3)
        assert.is_true(up(FORM_B, 10.3))
        assert.is_false(up(FORM_A, 10.3))
    end)

    it(
        "(d) logs no form Read per poll while nothing changes, nor at a form event whose answer did not change",
        function()
            startForms(1, true)
            ctl.usable[MAUL] = { true, false }
            poll(10)
            local reads = 0
            I.On(Obs.Read, function(o)
                if o.c % I.AURA_STACK == I.ReadOf.Aura and (o.a == 1 or o.a == 2) then
                    reads = reads + 1
                end
            end)
            for k = 1, 5 do
                poll(10 + k * 0.1)
            end
            ctl.now = 11
            ctl.Fire("UPDATE_SHAPESHIFT_FORM")
            poll(11)
            assert.are.equal(0, reads)
            assert.is_true(up(FORM_A, 11))
        end
    )

    it("(e) a real leave of form (cancelform) still reads down, once the form-only ability turns unusable", function()
        startForms(1, true)
        ctl.usable[MAUL] = { true, false }
        poll(10)
        assert.is_true(up(FORM_A, 10))
        ctl.form, ctl.now = 0, 11
        ctl.Fire("UPDATE_SHAPESHIFT_FORM")
        poll(11) -- the usability answer can trail the form by a poll (usable.shows)
        ctl.usable[MAUL] = { false, false }
        poll(11.1)
        assert.is_false(up(FORM_A, 11.1))
        assert.is_false(up(FORM_B, 11.1))
    end)

    it("(e) a leave of form with no form-only ability answering reads down at once", function()
        startForms(1)
        poll(10)
        ctl.form, ctl.now = 0, 11
        ctl.Fire("UPDATE_SHAPESHIFT_FORM")
        poll(11)
        assert.is_false(up(FORM_A, 11))
    end)

    -- Review fix round 1 (L2037)
    local CHARGE = 3003
    it(
        "(c) an ability usable in two forms (a choice `form`) is no proof: really Cat, low energy, client 0 reads no Bear",
        function()
            local d = def({ FORM_A, FORM_B }, warn)
            d.abilities[2], d.abilityIds[2], d.abilitySlot[2] = { key = "bear" }, { FORM_A }, 0
            d.abilities[3], d.abilityIds[3], d.abilitySlot[3] = { key = "charge", form = function() end }, { CHARGE }, 1
            d.resources = { { key = "rage", type = 1, token = "RAGE", max = 100, rest = false } }
            ctl.form = 2
            start(d)
            poll(10)
            ctl.form = 0
            ctl.usable[CHARGE] = { true, false } -- usable in Cat Form too
            cast(FORM_B, 11)
            ctl.Fire("UPDATE_SHAPESHIFT_FORM")
            for _, t in ipairs({ 11, 11.2, 12 }) do
                poll(t)
                assert.is_false(up(FORM_A, t), tostring(t))
            end
        end
    )

    it("(b) another cast inside our form cast's window does not end it", function()
        startForms(2, true)
        poll(10)
        ctl.form = 0
        cast(FORM_B, 11)
        ctl.Fire("UPDATE_SHAPESHIFT_FORM")
        ctl.now = 11.02
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-b", SHRED)
        poll(11.03)
        assert.is_true(up(FORM_B, 11.03))
    end)

    it("(b) a tracked aura that is no form, cast inside our form cast's window, does not end it", function()
        local d = def({ FORM_A, FORM_B, OTHER }, warn)
        d.abilities[2], d.abilityIds[2], d.abilitySlot[2] = { key = "bear" }, { FORM_A }, 0
        d.abilities[3], d.abilityIds[3], d.abilitySlot[3] = { key = "buff" }, { OTHER }, 0
        ctl.form = 2
        start(d)
        poll(10)
        ctl.form = 0
        cast(FORM_B, 11)
        ctl.Fire("UPDATE_SHAPESHIFT_FORM")
        ctl.now = 11.02
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-c", OTHER)
        poll(11.03)
        assert.is_true(up(FORM_B, 11.03))
    end)

    it("(c) a usable answer that turns secret no longer proves its form", function()
        startForms(0, true)
        poll(10)
        ctl.usable[MAUL] = { true, false }
        poll(10.1)
        assert.is_true(up(FORM_A, 10.1))
        ctl.usable[MAUL] = { fake.SECRET, false }
        poll(10.2)
        assert.is_false(up(FORM_A, 10.2))
    end)

    -- C5: a player aura flagged `isStealthed` follows IsStealthed, read at the first poll and after UPDATE_STEALTH.
    local STEALTH = 1784 + 10000 -- any tracked player aura ID
    local function startStealth()
        local d = def({ OTHER, STEALTH })
        d.auras[2].isStealthed = true
        ctl.now = 1
        I.Build(d, 1)
        VS.Start(api)
    end

    it("puts the isStealthed aura up with no expiry while IsStealthed is true and down when it turns false", function()
        startStealth()
        poll(10)
        assert.is_nil(VS.Aura("player", STEALTH, 10))
        ctl.stealthed, ctl.now = true, 11
        ctl.Fire("UPDATE_STEALTH")
        poll(11)
        local rec, stacks = VS.Aura("player", STEALTH, 11)
        assert.are.same({ math.huge, 1, "observed" }, { rec.est, stacks, rec.basis })
        assert.is_nil(VS.Aura("player", OTHER, 11)) -- only the flagged aura
        ctl.Fire("UNIT_AURA", "player") -- a clean walk without it: the stealth read owns it, so it stays up
        poll(12)
        assert.is_not_nil(VS.Aura("player", STEALTH, 12))
        ctl.stealthed, ctl.now = false, 13
        ctl.Fire("UPDATE_STEALTH")
        poll(13)
        assert.is_nil(VS.Aura("player", STEALTH, 13))
    end)

    it(
        "reads nothing from a secret IsStealthed: our cast's modelled state stands, and the walk owns the aura",
        function()
            startStealth()
            ctl.stealthed = true
            poll(10)
            ctl.stealthed, ctl.now = fake.SECRET, 11
            ctl.Fire("UPDATE_STEALTH")
            local n = I.log.n
            poll(11)
            assert.are.equal(n, I.log.n) -- nothing logged from the secret answer
            assert.is_not_nil(VS.Aura("player", STEALTH, 11))
            ctl.Fire("UNIT_AURA", "player") -- the walk owns it again: a clean walk without it takes it down
            poll(12)
            assert.is_nil(VS.Aura("player", STEALTH, 12))
        end
    )
end)
