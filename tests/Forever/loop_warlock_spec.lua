-- tests/Forever/loop_warlock_spec.lua (class-completion plan, "The per-pack gate"): the Warlock loop worlds
-- (tests/Forever/helpers/warlock_world.lua) boot as a level 60 Warlock on their spec and map every ability the
-- character knows, its casts and channels resolved; a cast bar, a channel and a DoT's ticks in the world; and the solo
-- gates of the five wowsims.com packs, one pack a file (loop_warlock_<pack>_spec.lua): `make check` runs 3 fights a pack
-- (#slow), `make test-warlock` the 20 (#warlock). Each gate also asserts its flagged (focus) lines ran.
local headless = require("Game.harness.headless")
local scenarios = require("Game.harness.scenarios")
local ww = require("Forever.helpers.warlock_world")

-- The pet's spends in the truth after event `n0`: each fall of its power between two pet events (from `start`, its
-- power at `n0`).
local function petSpends(W, n0, start)
    local out, last = {}, start
    for i = n0 + 1, #W.truth do
        local ev = W.truth[i]
        if ev.kind == "pet" or ev.kind == "petPower" then
            if last and ev.petPower < last then
                out[#out + 1] = math.floor(last - ev.petPower + 0.5)
            end
            last = ev.petPower
        end
    end
    return out
end

describe("the Warlock loop worlds", function()
    for _, name in ipairs({ "Affliction", "Demonology", "Destruction", "SMRuin", "ShadowBrand" }) do
        it(name .. ": boots on its spec, and maps every ability the character knows", function()
            local C = ww[name]
            local H = headless.new({ character = C.character() })
            assert.are.same({}, H.loadErrors)
            local unmapped = {}
            for key, a in pairs(H.Hekili.Class.abilities) do
                if type(key) == "string" and a.key == key and a.id and H.ctl.known[a.id] and not ww.MAP[key] then
                    unmapped[#unmapped + 1] = key
                end
            end
            table.sort(unmapped)
            assert.are.same({}, unmapped)
            -- the dominant tree of the preset build picks the spec: the pick settles in the event frame's own
            -- OnUpdate (Engine/Sim/Events.lua; the harness's cycle does not run it), as spec_choice_spec.lua settles it
            for _, f in ipairs(H.frames) do
                local u = f.__scripts.OnUpdate
                if u and debug.getinfo(u, "S").source:find("Engine/Sim/Events.lua", 1, true) then
                    for _ = 1, 2 do
                        u(f, 0.016)
                    end
                end
            end
            assert.are.equal(C.SPEC, H.Hekili.State.spec.id)
            assert.is_false(pcall(C.resolve, "not_an_ability", H))
            -- the channels at their lengths and ticks
            local dl, ds = C.resolve("drain_life", H), C.resolve("drain_soul", H)
            assert.are.same({ 5, 1, 15, 3 }, { dl.channel.length, dl.channel.tick, ds.channel.length, ds.channel.tick })
            -- a cast press: its top rank's cost and cast time on the true state (Bane 5/5 in every build but
            -- Affliction's 35/11/5; Cataclysm 3/3 in Destruction's, 2/2 in SM Ruin's at the re-pin e2842f0a78)
            local p = C.resolve("shadow_bolt", H)
            local cost = ({ Destruction = 342, SMRuin = 380 * (1 - 0.06) })[name] or 380
            assert.are.same({ cost, name == "Affliction" and 3 or 2.5, 0 }, { p.cost, p.cast, p.cooldown })
            assert.is_true(#C.usable(H) > 0)
            assert.are.same({}, H.errors)
        end)
    end

    -- The oracle reads the target's debuff rows raw (loop.RAW): another source's DODGE that closes our curse's ticket
    -- (an avoid pays any open ticket) must not take down the curse its raw row shows, applied at the cast (inv
    -- crowd-drops H2: the core's missable tracker removed it at every reset, the whole fight).
    it(
        "Affliction: the loop's oracle keeps a curse its raw row shows after a foreign dodge closes our ticket",
        function()
            local loop = require("Game.harness.loop")
            local C = ww.Affliction
            local H = loop.new(C).oracle
            local S, ctl = H.Hekili.State, H.ctl
            ctl.inRange.target, ctl.level.target, ctl.exists.target = true, 60, true
            H.Fire("PLAYER_TARGET_CHANGED")
            ctl.combat = true
            H.Fire("PLAYER_REGEN_DISABLED")
            local t = ctl.now + 1
            assert.is_true(headless.cycle(H, t))
            ctl.now = t
            H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", C.resolve("curse_of_the_elements", H).spell)
            ctl.auras.target.HARMFUL[1] = {
                name = "Curse of the Elements",
                spellId = 440892,
                applications = 1,
                duration = 300,
                expirationTime = t + 300,
                sourceUnit = "player",
                isFromPlayerOrPlayerPet = true,
            }
            H.Fire("UNIT_AURA", "target")
            assert.is_true(headless.cycle(H, t + 0.1))
            S.reset("Primary", true)
            assert.is_true(S.debuff.curse_of_the_elements.up) -- before the row: up
            ctl.now = t + 0.15
            H.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            assert.is_true(headless.cycle(H, t + 0.4))
            S.reset("Primary", true)
            assert.is_true(S.debuff.curse_of_the_elements.up)
            assert.are.same({}, H.errors)
        end
    )

    -- The presses in the world: Corruption's instant cast and its ticks on the target, then Wrack's channel and its
    -- debuff.
    it("Affliction: casts Corruption instantly, ticks it, and channels Wrack with its debuff", function()
        local C = ww.Affliction
        local H = headless.new({ character = C.character() })
        local W = scenarios.world(setmetatable({ fsr = C.WORLD.fsr, power = 5000 }, { __index = C.WORLD }), 1)
        local us = W.ents[1]
        W.t = 1
        local cor = C.resolve("corruption", H)
        assert.are.same({ 340, 0 }, { cor.cost, cor.cast }) -- Improved Corruption 5/5: 2 - 2.0
        assert.is_true(W.press(us, "corruption", cor))
        local cast = false
        for _, ev in ipairs(W.truth) do
            cast = cast or (ev.kind == "cast" and ev.src == us and math.abs(ev.t - 1) < 1e-9)
        end
        assert.is_true(cast)
        local landed = us.target.auras[172] ~= nil -- a missed one (the spell table) leaves none
        W.run(20)
        local ticks = 0
        for _, ev in ipairs(W.truth) do
            ticks = ticks + ((ev.kind == "tick" and ev.src == us and ev.school == 32) and 1 or 0)
        end
        assert.are.equal(landed and 6 or 0, ticks) -- every 3 s for its 18 s, the last at the expiry
        local n0 = #W.truth
        W.t = W.t + 1
        local wr = C.resolve("wrack", H)
        assert.are.same({ 200, 6, 1 }, { wr.cost, wr.channel.length, wr.channel.tick })
        assert.is_true(W.press(us, "wrack", wr))
        assert.is_truthy(us.target.auras[1316697]) -- the channel's debuff
        W.run(W.t + 6.5)
        local ticks, stop = 0, false
        for i = n0 + 1, #W.truth do
            local ev = W.truth[i]
            ticks = ticks + ((ev.kind == "tick" and ev.src == us) and 1 or 0)
            stop = stop or ev.kind == "channelStop"
        end
        assert.are.same({ 6, true }, { ticks, stop })
    end)

    -- Wrack at e4ef929e54 (wowsims wrack.go): while the channel runs, our Corruption on the target also ticks on the half
    -- points of its own 3 s grid; the expiry stays. Corruption is instant (Improved Corruption 5/5): pressed off the
    -- whole seconds Wrack's own ticks fall on.
    it("Affliction: under Wrack's channel, Corruption also ticks on its half points", function()
        local C = ww.Affliction
        local H = headless.new({ character = C.character() })
        local W = scenarios.world(setmetatable({ fsr = C.WORLD.fsr, power = 5000 }, { __index = C.WORLD }), 1)
        local us = W.ents[1]
        W.t = 1.2
        assert.is_true(W.press(us, "corruption", C.resolve("corruption", H)))
        W.run(3)
        assert.is_truthy(us.target.auras[172], "the seed lands Corruption")
        local landed
        for _, ev in ipairs(W.truth) do
            landed = landed or (ev.kind == "cast" and ev.src == us and ev.t) -- the instant cast: the landing
        end
        assert.are.equal(1.2, landed)
        local n0 = #W.truth
        assert.is_true(W.press(us, "wrack", C.resolve("wrack", H))) -- channels 3 .. 9
        W.run(9.5)
        local at = {}
        for i = n0 + 1, #W.truth do
            local ev = W.truth[i]
            if ev.kind == "tick" and ev.src == us and math.abs(ev.t - math.floor(ev.t + 0.5)) > 1e-6 then
                at[#at + 1] = math.floor((ev.t - landed) * 10 + 0.5) / 10 -- Wrack's own ticks fall on whole seconds
            end
        end
        -- 4.5 and 7.5 the channel's half points (1.5, at 2.7, falls before the channel), 3 and 6 the normal grid
        assert.are.same({ 3, 4.5, 6, 7.5 }, at)
    end)

    -- Fix 27's world: the Soul Shards in the bags (wowsims's 32), the demon and its mana, the Spirit Life Tap reads.
    it(
        "declares the shards, the demon and Spirit; the shard spells take a reagent, the summons and Sacrifice the pet",
        function()
            -- the a4bb3482df logs' Life Tap (424 + Spirit, x Improved Life Tap): Spirit 150 in Shadow Brand and SM Ruin
            assert.are.same({ [5] = 150 }, ww.ShadowBrand.WORLD.stats)
            assert.are.same({ [5] = 150 }, ww.SMRuin.WORLD.stats)
            for _, name in ipairs({ "Affliction", "Demonology", "Destruction" }) do
                local C = ww[name]
                assert.are.same({ [6265] = 32 }, C.WORLD.bags, name)
                -- the re-pin a4bb3482df Orc builds read Spirit 172 (Shadow Brand and SM Ruin 150, above)
                assert.are.same({ [5] = 172 }, C.WORLD.stats, name)
                local pet = C.WORLD.pet
                -- wowsims's logs at 60: the Imp 2180 mana, 85.2 mp5; the Succubus 1871, 28.4 mp5; Affliction's Imp is
                -- sacrificed (no demon out)
                local want = ({
                    Affliction = { 0, 2180, 2180, 17.04, 2, false },
                    Demonology = { 0, 2180, 2180, 17.04, 2, true },
                })[name] or { 0, 1871, 1871, 5.68, 2, true }
                assert.are.same(want, { pet.pt, pet.max, pet.power, pet.regen, pet.tick, pet.up }, name)
            end
            -- Affliction: the sacrificed Imp's Burning Wish from the pull, no demon to sacrifice
            local A = ww.Affliction
            local HA = headless.new({ character = A.character() })
            local WA = scenarios.world(setmetatable({ power = 5000 }, { __index = A.WORLD }), 1)
            local ua = WA.ents[1]
            WA.run(1)
            assert.are.same({ false, true }, { ua.pet.up, ua.auras[18789] ~= nil })
            WA.t = WA.t + 0.1
            assert.is_false(WA.press(ua, "demonic_sacrifice", A.resolve("demonic_sacrifice", HA)))
            local C = ww.Destruction
            local H = headless.new({ character = C.character() })
            for _, key in ipairs({ "shadowburn", "soul_fire", "summon_succubus", "summon_felhunter" }) do
                assert.are.same({ 6265, 1 }, C.resolve(key, H).reagent, key)
            end
            local imp = C.resolve("summon_imp", H)
            assert.are.same({ true, "summon" }, { imp.reagent == nil, imp.pet })
            assert.are.equal("dismiss", C.resolve("demonic_sacrifice", H).pet)
        end
    )

    it(
        "Destruction: the Succubus out from the pull spends Lash of Pain; a Felhunter replaces it for a shard",
        function()
            local C = ww.Destruction
            local H = headless.new({ character = C.character() })
            local W = scenarios.world(setmetatable({ power = 5000 }, { __index = C.WORLD }), 1)
            local us = W.ents[1]
            local n0 = #W.truth
            W.run(1 + 13) -- the pull, then 13 s
            assert.are.same({ 160, 160 }, petSpends(W, n0, 1871)) -- Lash of Pain's 160 at the pull and 12 s later
            local fh = C.resolve("summon_felhunter", H)
            W.t = W.t + 1
            assert.is_true(W.press(us, "summon_felhunter", fh))
            W.run(W.t + fh.cast + 0.05)
            assert.are.same({ 31, true, "felhunter" }, { us.bags[6265], us.pet.up, us.demon })
            n0 = #W.truth
            W.run(W.t + 25)
            assert.are.same({}, petSpends(W, n0)) -- the Felhunter casts nothing of its own here
            assert.are.same({}, H.errors)
        end
    )

    it(
        "Demonology: Sacrifice takes the Imp out from the pull; a new Imp ends only its own effect (Demonic Pact)",
        function()
            local C = ww.Demonology
            local H = headless.new({ character = C.character() })
            local W = scenarios.world(setmetatable({ power = 5000 }, { __index = C.WORLD }), 1)
            local us = W.ents[1]
            local n0 = #W.truth
            W.run(1 + 3) -- the pull, then 3 s
            assert.are.same({ 115, 115 }, petSpends(W, n0, 2180)) -- the Imp's Firebolt, 115 a 2 s cast
            assert.are.same({ true, "imp", true }, { us.pet.up, us.demon, us.auras[18791] ~= nil }) -- Touch of Fire
            W.t = W.t + 1.5
            assert.is_true(W.press(us, "demonic_sacrifice", C.resolve("demonic_sacrifice", H)))
            W.run(W.t + 0.1)
            assert.are.same({ false, true, false }, { us.pet.up, us.auras[18789] ~= nil, us.auras[18791] ~= nil })
            W.t = W.t + 0.1
            assert.is_false(W.press(us, "demonic_sacrifice", C.resolve("demonic_sacrifice", H))) -- no demon out now
            local imp = C.resolve("summon_imp", H)
            W.t = W.t + 1.5
            assert.is_true(W.press(us, "summon_imp", imp))
            W.run(W.t + imp.cast + 0.05)
            -- no shard for the Imp; with Demonic Pact the Imp's summon ends Burning Shadow, its own demon's effect
            assert.are.same({ 32, true, false }, { us.bags[6265], us.pet.up, us.auras[18789] ~= nil })
            assert.are.same({}, H.errors)
        end
    )
end)
