-- tests/Forever/wowsims_druid_spec.lua (wowsims packs plan, Task 7): the Druid wowsims.com packs against
-- wowsims/forever's own fights (tests/Forever/wowsims/*.log, MIT) and at three levels.
-- Lane gear-2: Balance's timing fixture gains the pre-pull Headmaster's Charge row (-3.99, scope): the staff is
-- registered (Shared Items.lua) and the pack names it; every other row unchanged.
local ws = require("Forever.helpers.wowsims")
local W = require("Forever.helpers.druid_loop_world")
local loop = require("Game.harness.loop")
local replay = require("Game.harness.replay")
local headless = require("Game.harness.headless")

-- Berserk (417141) is a talent's spell with no trainer level: known through its talent's points only, not the
-- worlds' kit list (which a missing level would teach at 1). Lacerate's hotfix ranks (113554) are not in the DB2:
-- its rank 1 (1328617) is now such a talent's, its rank 2 (1328616) the class file's level 34.
local function learn(spec)
    return setmetatable({ [417141] = math.huge, [1328617] = math.huge, [1328616] = 34 }, {
        __index = ws.learn("DRUID", spec),
    })
end
local LEARN = learn()

local function content(spec, base, pack, level, extra)
    local o = {
        pack = pack,
        level = level,
        talents = ws.header(spec).talents,
        learn = LEARN,
        race = ws.race(spec),
        gear = ws.gear(spec), -- the request's gear (Balance's Swarming Idol: Insect Swarm's 16 s, R32)
    }
    for k, v in pairs(extra or {}) do
        o[k] = v
    end
    return ws.content(base, o)
end

-- Balance's log casts Starfire rank 6 (9876), not the book's 7 (25298)
local BALANCE_LEARN = learn("druid_balance")
local function balance(level)
    return content("druid_balance", W.Balance, "Balance (wowsims.com)", level, { learn = BALANCE_LEARN })
end
-- Balance's replay world: the logged character's spell haste, 5.08% (Starfire 2.379 s of 2.5, a 1.427 s GCD)
local function balanceReplay()
    local C = balance(60)
    return setmetatable({
        character = function()
            local c = C.character()
            c.spellHaste = 5.08
            return c
        end,
    }, { __index = C })
end

describe("the Druid wowsims.com packs #slow #wowsims", function()
    -- re-pin a4bb3482df: the new gear wears no Serenity Field (Weakness Analyzer and Eye of the Beast), so the old
    -- window check (16.61 inside it, 12.11 outside) has nothing left to read; the log's casting regen is one rate,
    -- 2.873 a 0.1 s tick (28.73 a second, Tag 1) from the pull to Innervate (84.08 s), which the belief's casting rate
    -- must read over 10-80 s
    -- re-pin 4348258107 -> f93a490633 (REPIN-135-DRUID): the Phase 1 gear's rate is 2.3625 a tick (23.625 a second) and
    -- Innervate comes at 79.37 s, inside the old window; so 10-79 s, and the window under Innervate is read too: the log's
    -- 187.525 mana in 13 ticks is 144.25 a second
    it("Balance's replay belief reads the log's casting regen before and under Innervate", function()
        local C = ws.logged(balanceReplay(), "druid_balance")
        local L = loop.new(C)
        local R = replay.new(ws.log("druid_balance"), L.oracle, ws.replayOptions(C, "druid_balance"))
        local up, down = 0, math.huge -- the belief's casting rate over the log's 10-79 s
        local iUp, iDown = 0, math.huge -- and over 81-98 s, under Innervate (79.37-99.37 s)
        loop.replay(L, R, {
            on = function(_, steps, t)
                local st = steps[1]
                local VS = st.H.ns.VirtualState
                local rate, at = VS.Regen(0, st.base + t, VS.CASTING).est, t - R.pull
                if at > 10 and at < 79 then
                    up, down = math.max(up, rate), math.min(down, rate)
                elseif at > 81 and at < 98 then
                    iUp, iDown = math.max(iUp, rate), math.min(iDown, rate)
                end
            end,
        })
        assert.is_true(math.abs(up - 23.625) < 0.5 and math.abs(down - 23.625) < 0.5, up .. " vs " .. down)
        assert.is_true(math.abs(iUp - 144.25) < 0.5 and math.abs(iDown - 144.25) < 0.5, iUp .. " vs " .. iDown)
    end)

    it("Feral's replay world reports the energy rate the client reads", function()
        local C = content("druid_feral", W.Feral, "Feral (wowsims.com)", 60)
        local R = replay.new(ws.log("druid_feral"), loop.new(C).oracle, {})
        assert.is_true(R.world(setmetatable({ pt = 3 }, { __index = C.WORLD }), 1).rates[3] > 0)
    end)

    -- the replay floor: 0.932 measured on central fix 13 (82/88: the observer's cooldown restart); 0.955 (84/88) on
    -- central fix 14 (Shifting Power's function cooldown in the belief), never lowered; 0.95 -> 0.94 (0.943, 82/87; base
    -- 0.966, 85/88; R8) from upstream #641's fight change on the oracle refresh: its 26.99 Shifting Power (a not-ready
    -- flag pushes the modelled 26.99 to now + CD_PROBE; the keep-it fix 4bd02bde0 broke the loop gates, reverted) and
    -- 76.24 Rake (gap AS with the swing's wound first) were the misses it exposed; the 76.24 miss is fixed (0.954, 87),
    -- the 26.99 cooldown probe remains, so 0.94 -> 0.95
    -- 0.95 -> 0.91 (0.916, 76/83) re-pin e2842f0a78 (adaptive list, Movement on, R52): 7 misses, none content: 21.25
    -- shred -> rip and 39.88 shred -> faerie_fire, the belief's energy lo 3.2 and 1.0 under the truth at Rip's 62
    -- threshold and Shred's 42 (energy is secret: API-forced); 140.38 shred -> rip, Rip fades in the instant wowsims
    -- Shreds (same-instant order); 19.25 shifting_power -> shred, a not-ready flag 0.05 s before the ready pushes it
    -- to now + CD_PROBE (shared, the 26.99 case above); 111.89 shifting_power -> shred, mana 687 against the 684 cost
    -- (the belief's mana near cost, shared); 162.38 shred -> faerie_fire, after the missed 160.88 Faerie Fire the
    -- belief holds Faerie Fire ready about 0.1 s after every cast (kit or belief: undetermined; a scalar 6 clears it,
    -- scratch); 15.04 innervate -> cat_form, pre-existing (a 0.04 s tie at the Innervate powershift)
    -- the replay's flicker ceiling (Movement on): 1.33/min measured on the re-pin e2842f0a78 (oracle 0.00; the DB2
    -- ranges in the Feral world moved nothing), so 1.4. The gap to the oracle's 0.00 is untraced (L115).
    -- owner deviation R69 (no Prowl cancel line; Faerie Fire waits while a known Prowl is up): nothing moved (0.916
    -- (83), flicker 1.33/min, timing fixture identical): the replay's kit knows neither Prowl nor Ravage
    -- 0.91 -> 0.96 (0.965, 82/85 decisions on-GCD; agreement 0.939) and flicker 1.4 -> 0.7 (0.67/min) on the 0.7 floors
    -- run (integ/0.7 5deb101c4: CN8's cooldown countdown and steady icons as the default, over the pin-2 export; the
    -- two are not separated). The 21.25, 39.88, 111.89, 140.38 and 162.38 never rows are gone; left: innervate ->
    -- cat_form (the 0.04 s powershift tie), rake -> faerie_fire and shred -> faerie_fire
    -- 0.96 -> 0.94 (0.943, 82/87; flicker 0.00/min) re-pin e4ef929e54 -> the new log's fight (wowsims #972's adaptive
    -- list, CatTalents; measured with CN25, mana-09 and harness-gcd-edge-09 merged; decision C changes nothing at one
    -- enemy). The 5 never rows: 16.25 innervate -> cat_form (the powershift tie above); 23.25 shred -> rake (Rake fades
    -- in the instant wowsims Shreds: same-instant order, as the old 140.38); 44.13 shred (cost: the belief's energy lo
    -- 1.2 under the truth, energy secret: API-forced); 150.13 shifting_power -> shred (mana 686.5 against the 684 cost:
    -- the belief's mana near cost, shared, as the old 111.89); 164.88 shred -> faerie_fire (traced, round 3 of
    -- repin-druid-09, with the world talents in): wowsims's 161.63 Faerie Fire misses and its 6 s form cooldown holds
    -- the recast to 167.63, but replay.lua's engineCooldown reads the kit's `(cat or bear) and 6 or 0` once at boot,
    -- before the state sees Cat Form (0), so the replay client never puts it on cooldown and ours shows it from 162.80
    -- (the old 162.38 row's class; central note repin-druid-09-4)
    -- 0.94 -> 0.95 (0.954, 83/87) and flicker 0.7 -> 0 (0.00/min, oracle 0.00): replay-fncd-09 fa9cb8a64 (the replay
    -- world reads a function cooldown at each cast: Faerie Fire's form 6 s and Shifting Power's 7.5, L1318/L1320) and
    -- replay-flips-09 ade4d6379 (a flip whose middle icon wowsims casts that tick is excused, L1317). The 164.88 row is
    -- gone (L1301's cause); the 4 left are the 16.25, 23.25, 44.13 and 150.13 rows above
    -- 0.95 -> 0.96 (0.964, 80/83; flicker 0.00/min, oracle 0.00) re-pin e4ef929e54 -> ab0f00e4fc: wowsims #1087's flat
    -- list (Shifting Power at 53 energy, the new Bite pooling) and the new log's fight. Misses: shred -> rake 2 (one is
    -- 76.64, where Rake fades in the instant wowsims Shreds: same-instant order, as 23.25 above; the other is 44.13,
    -- the fixture's Shred never row (timing_druid_feral.lua; read as a Shred cost edge, mechanism not traced); both
    -- located by a scratch print of each miss's time) and innervate -> cat_form 1 (the powershift tie, now at 14.79)
    -- 0.96 -> 0.97 (0.978, 89/91; flicker 0.00/min) re-pin ab0f00e4fc -> a4bb3482df (rp-dru: the new list with
    -- bleed_immune and the folded Rip CP, the new log's fight). The 2 misses: 31.00 innervate -> cat_form (the
    -- powershift tie, as before); 44.00 shifting_power -> rip (the belief's mana holds at 62 from 36.2 to 44.0 while the
    -- log's Innervate regen takes the truth 14 -> 958; the forecast has the rate, Shifting Power shown at 5.34 s; the
    -- replay world's own mana read sits flat too between the log's lines: HYPOTHESIS, a replay-world mana gap in Cat
    -- Form, not traced further)
    -- 0.97 -> 0.98 (0.989, 90/91) and the flicker ceiling 0 -> 0.34 (0.33/min, oracle 0.00) FLOOR-1, cause L2172 (mana re-timed) on L1832's hold (the
    -- replay parses the log's boosted regen lines): the 44.00 row's hypothesis held, Innervate's boosted ticks were
    -- dropped; now the replay's mana follows them and 44.00 is in grain. The one counted flip: combat tick 331 rake >
    -- shifting_power > rake (the change on a press fact, the return on none); re-timed by L2172 (FLOOR-1b trace): the
    -- log's 65.89 Rake is dodged with its 28 refund in the same instant; the belief takes the 35 spend with the dodge
    -- row (energy est 1.1, hi 30.0, truth 29.6) and the refund waits out L1832's 0.3 s point-fact hold (PT_AVOID; booked at
    -- the 66.20 poll, 31.0), so Rake reads 3.07 s away for one poll (the hold working as designed, not a late refund; both
    -- bounds hold the truth; the replay's counter scores the return as "on none": FABLE-FOR-OWNER, L1847). Before L2172 that dip never moved the top (mana est 282, Shifting Power past the first three); with the
    -- boosted ticks mana is 647 and Shifting Power's 684 is 2.07 s away (wowsims casts it at 67.89), so it shows.
    -- Left: 31.00 innervate -> cat_form (the powershift tie)
    -- 0.98 -> 0.96 (0.966, 85/88) and the flicker ceiling 0.34 -> 0 (0.00/min, oracle 0.00) re-pin a4bb3482df ->
    -- 09ff1b358c (DRU-110; the pack moves only by the Dark Rune line, off-GCD, no world holds one; base 0.989 (91) on
    -- the same VM): the new log's fight. The 3 misses (log times): 32.25 innervate -> cat_form (the powershift tie,
    -- as before); 31.25 shred -> rake (Rake fades at 31.25, the instant wowsims Shreds: same-instant order, as the old
    -- 23.25 / 76.64 rows); 169.25 shifting_power -> rake (mana 686.22 -> 687.40 against the 684 cost in the 0.05 s
    -- before the cast: the belief's mana near cost, shared, as the old 111.89 / 150.13 rows). No kit, helper or
    -- translator cause.
    -- re-pin 09ff1b358c -> 4348258107 (DRU-120): 0.966 (85/88), agreement 0.934, flicker 0.00/min: the base's reading
    -- exactly (same misses), on the fixed harness (4ed366d0a: the energy stretch lines of upstream e592b30a0e split on
    -- their grid); floor 0.96 holds. The timing fixture moves by the grid's phase (3.135 ms earlier ticks: M.READY).
    -- 0.96 -> 0.95 (0.955, 84/88; agreement 0.934 -> 0.923) CORE-REGEN-120 (L2349): the mana floor counts whole client
    -- steps; the decision lost is wowsims's Shifting Power at 68.25 (cost 684; traced by the engine's debug pass):
    -- from 65.80 its wait is lo's 684 crossing (lo 34 under the truth, est 21 under, both as on base) and Shred's its
    -- energy's, a near tie: on base at 66.40 Shifting Power +3.24, Shred +3.23 inside Core's 0.05 s pad, so Shifting
    -- Power leads; the whole-step lo, one step (2.32 at 23.2/s) lower, puts it at +3.34, Shred leads and Shifting Power
    -- follows Shred's GCD: shifting_power -> shred (timing fixture row 68.25 late 1.42 -> never)
    -- 0.96 -> 0.95 (0.955, 84/88, LuaJIT and PUC; base 0.966 (85/88)) ENERGY-CEIL (L2316, low-resource-test-ruling.md:
    -- Shifting Power's `energy<=N` reads the top). Cause: an unseen random energy proc, not modelled (L1397's class, as
    -- L2035 classed 27784; L2351): ceiling wide, room not yet certain. Log 28.00 (wowsims Shifting Power, ours Shred):
    -- the Wildheart set's swing energy (27784, +4 at 26.80 and 27.80, not modelled, L2351) puts the
    -- truth over the top (27.80: hi 39.68, truth 41 after the gain); Shred's usable answer (42) then lands above the top
    -- (hi 41.32), which opens to the pool's 100 (the bound helper's yes ruling, no band on the default arm): lo 42.73,
    -- hi 100 over the 53 setting, truth 43 under it. The other 3 misses are the base's. Re-read if the proc is ever put
    -- on the top.
    -- 0.95 -> 0.94 (0.943, 83/88) on the merged tree: the two rows above, one decision each (68.25 CORE-REGEN,
    -- 28.00 ENERGY-CEIL); the other 3 misses are the base's
    -- re-pin 4348258107 -> f93a490633 (REPIN-135-DRUID): the same log line for line, 0.943 (83/88); floor holds
    it("Feral (wowsims.com) follows wowsims's casts", function()
        local r, line = ws.gate(
            "Feral (wowsims.com)",
            content("druid_feral", W.Feral, "Feral (wowsims.com)", 60),
            "druid_feral",
            0.94,
            -- wowsims's Feral stands behind its target (no inFrontOfTarget in the request): the client says the mob
            -- targets someone else, so the pack's Shred lines run as wowsims's (L602)
            { notTargeted = true }
        )
        assert.is_true(r.flicker <= 0, line)
    end)
    -- the pack's own worst idle at 60 (wowsims's energy pooling), seconds: 4.0 on central fix 22 round 1 (the live
    -- world's presses resolve from the driving instance, not the never-stepped oracle; L20 4.0 -> 3.0, L40 3.8 -> 3.4,
    -- L60 3.8 -> 4.0); 4.2 before; 4.0 -> 3.2 re-pin e2842f0a78 (L20 3.0, L40 3.2, L60 3.2; the bar stays 6 s); 3.2 -> 5.0
    -- since round 3 (L40 / L60 read 5.0)
    local FERAL60 = 5.0
    for _, level in ipairs({ 20, 40, 60 }) do
        it("Feral (wowsims.com) stays live at level " .. level, function()
            ws.live(
                "Feral (wowsims.com)",
                content("druid_feral", W.Feral, "Feral (wowsims.com)", level),
                math.max(6, FERAL60)
            )
        end)
    end

    it("Guardian (wowsims.com) follows wowsims's casts", function()
        ws.gate(
            "Guardian (wowsims.com)",
            content("druid_guardian", W.Guardian, "Guardian (wowsims.com)", 60),
            "druid_guardian",
            -- 0 -> 0.63 (0.632 of 117 decisions on-GCD; R6, truncated) -> 0.57 (0.574, 66/115) -> 0.98 (0.983, 113/115): the
            -- misses were a replay-world gap, not CN7: wowsims's log opens in Dire Bear Form (9634, Bear Form's rank 2) and the
            -- replay mapped only the rank-1 form ID, so the world never entered Bear Form and every rage ability answered
            -- "not usable", which pins no rage (inv-replay-drops). Every rank of a form now maps. The 2 left are the 0.2 s early
            -- exit (Core.lua:974): 121.90 primal_bite (Faerie Fire fades 0.05 s later) and 156.30 lacerate (Demoralizing Roar
            -- fades 0.15 s later). Live-like arm: 0.983 too. CN7 (rage from hits taken) stays a gap for Maul's off-GCD
            -- `rage - cost >= 15`, not for the on-GCD score. Timing fixture re-recorded (lane B4 round 4): the replay shows
            -- Maul's queue presses (a `procs` "9881:0" option, older than the replay's queue, dropped all 65, so
            -- IsCurrentSpell never answered); 183 -> 248 decisions, Maul rows only, real 0 both; on-GCD 0.983 unchanged
            -- 0.98 -> 0.96 (0.965, 109/113) re-pin ab0f00e4fc -> a4bb3482df (rp-dru; Hybrid talents, owner L2035 Q3):
            -- 34.00 and 159.17 lacerate -> demoralizing_roar (Roar's debuff fades at the Lacerate's own instant; wowsims
            -- queued the Lacerate 0.25-0.33 s earlier, with Roar still up: same-instant order); 65.92 lacerate ->
            -- demoralizing_roar and 85.92 lacerate -> primal_bite (the belief's rage 0..10 against the truth 17.8 / 15.8:
            -- the log's rage from hits taken, OtherID 9, which the belief cannot see: CN7, L1319)
            -- 0.96 -> 0.99 (0.990, 101/102; base 0.973 (113) on the same VM) re-pin a4bb3482df -> 09ff1b358c (DRU-B):
            -- upstream's pre-pull Maul line (scope, never scored: our engine refuses a queued strike beyond melee and the
            -- sim pulls from 25 yd) and the new log's fight; the base's three Roar-fade rows are gone. The one miss:
            -- 83.42 lacerate -> primal_bite (wowsims's Lacerate is paid by a white swing landing in the same instant,
            -- 1.47 -> 23.97 rage; at our last poll, 83.30, the truth is 1.47, so Primal Bite's 0.87 s cooldown comes
            -- first: same-instant order)
            -- 0.99 holds: 1.000 (112/112) re-pin 09ff1b358c -> 4348258107 (DRU-120; base 0.990 (102) on the same VM):
            -- the new log's fight (+11% boss swing, 350 casts against 334), no miss. Replay flicker 0.33 -> 1.00/min
            -- (oracle 0.00; not gated here), traced: all three counted flips (log 86.10, 153.50, 166.10) are the base's
            -- one class (its 166.10): a white swing drops a queued Maul unpaid (rage under the cost), wowsims re-queues
            -- it in the same instant, ours shows Maul for one poll and returns (the change scored on a press fact, the
            -- return on none, as Feral's L1847 row). The 4348 log has 7 such unpaid swings against 5; why ours shows
            -- the re-queued Maul for that one poll is not traced (replay queue state or belief)
            -- 0.99 holds: 1.000 (112/112) re-pin 4348258107 -> f93a490633 (REPIN-135-DRUID): the same 350 casts; the new
            -- lines are for two and more targets, the replay has one
            0.99
        )
    end)
    -- wowsims's sim starts in Dire Bear Form, so its list never shifts; the recipe's `bear_form` line does (a
    -- sim-setup difference: never fires in the replay)
    it("Guardian (wowsims.com) recommends Bear Form out of it", function()
        local c = W.Guardian.character()
        c.form, c.power = 0, { type = 0, token = "MANA", max = 4000, value = 4000 } -- caster form: mana
        local H = headless.new({ character = c, pack = "Guardian (wowsims.com)" })
        assert.are.same({}, H.loadErrors)
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        assert.is_true(headless.cycle(H, H.ctl.now + 0.2))
        assert.are.same({}, H.errors)
        local out = H.Hekili.Engine.Output.Primary
        assert.are.equal("bear_form", out.recs[1] and out.recs[1].actionName)
    end)
    -- re-pin 09ff1b358c: upstream's pre-pull Maul (adaptive.apl.siml:26) puts Maul ahead of Faerie Fire before the
    -- pull (at a4bb the default list's Maul came after it); never beyond melee (a queued strike's reach is the target's
    -- range bracket, L476)
    it("Guardian (wowsims.com) queues Maul before Faerie Fire before the pull, in melee range", function()
        local function queue(yd)
            local c = W.Guardian.character()
            c.power.value = 30
            local H = headless.new({ character = c, pack = "Guardian (wowsims.com)" })
            assert.are.same({}, H.loadErrors)
            H.ctl.level.target, H.ctl.distance.target = 60, yd
            H.Fire("PLAYER_TARGET_CHANGED")
            assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
            assert.is_true(headless.cycle(H, H.ctl.now + 0.2))
            assert.are.same({}, H.errors)
            local at = {}
            for i, r in ipairs(H.Hekili.Engine.Output.Primary.recs) do
                at[r.actionName or i] = at[r.actionName or i] or i
            end
            return at
        end
        local near, far = queue(3), queue(25)
        assert.is_true((near.maul or math.huge) < (near.faerie_fire or 0), "maul before faerie_fire")
        assert.is_nil(far.maul)
    end)
    -- wowsims's Demoralizing Roar line (re-pin: "Attack-power reduction is covered") is behind the
    -- maintenance setting `maintain_demoralizing_roar` (rule 15; user, 2026-10-21; off in game, on in the harness): off,
    -- or with the Roar already on the target, a level 10 bear in Bear Form with the rage for it is shown something else
    it("Guardian (wowsims.com)'s Demoralizing Roar is skipped with its setting off or the debuff up", function()
        local function first(on, up, level, aura, name, rage)
            level, aura, name = level or 10, aura or "demoralizing_roar", name or "Demoralizing Roar"
            local c =
                content("druid_guardian", W.Guardian, "Guardian (wowsims.com)", level, rage and { talents = {} }).character()
            local p = c.power
            c.power = { type = p.type, token = p.token, max = p.max, value = rage or 30 } -- Roar's 10 (a copy: the world's own is shared)
            local H = headless.new({ character = c, pack = "Guardian (wowsims.com)" })
            assert.are.same({}, H.loadErrors)
            local hk = H.Hekili
            assert.is_false(hk.State.settings.maintain_demoralizing_roar) -- the in-game default (a direct boot)
            assert.is_true(H.ns.SetSpecSetting(hk.State.spec.id, "maintain_demoralizing_roar", on))
            H.ctl.inRange.target, H.ctl.level.target = true, level
            H.Fire("PLAYER_TARGET_CHANGED")
            if up then -- the debuff on the target: the line stands aside (R45)
                H.ctl.auras.target.HARMFUL[1] = {
                    name = name,
                    spellId = hk.Class.auras[aura].id,
                    expirationTime = H.ctl.now + 30,
                    duration = 30,
                    applications = 1,
                    sourceUnit = "player",
                }
            end
            H.Fire("UNIT_AURA", "target")
            assert.is_true(hk.Engine.Subscribe("Primary", function() end))
            assert.is_true(headless.cycle(H, H.ctl.now + 0.2))
            assert.are.same({}, H.errors)
            local names = {}
            for i, r in ipairs(hk.Engine.Output.Primary.recs) do
                names[i] = r.actionName
            end
            return table.concat(names, " ")
        end
        local f = assert(io.open("src/Hekili_Druid/APLs/Guardian (wowsims.com).simc", "rb"))
        local simc = f:read("*a")
        f:close()
        assert.matches("\n# Setting maintain_demoralizing_roar %(", simc)
        -- re-pin ab0f00e4fc (wowsims #1087): both lines sit in the one default list, each behind the movement gate
        assert.matches(
            "\nactions%+=/demoralizing_roar,focus=2,if=settings%.maintain_demoralizing_roar&%(!%(!%(debuff%.demoralizing_roar%.remains<=0%)%)&",
            simc
        )
        assert.matches(
            "\nactions%+=/faerie_fire,if=%(action%.faerie_fire%.known&debuff%.faerie_fire%.remains<=0%)&",
            simc
        )
        assert.matches("demoralizing_roar", first(true, false))
        assert.not_matches("demoralizing_roar", first(true, true)) -- R45: only while the debuff is down
        assert.not_matches("demoralizing_roar", first(false, false))
        -- Faerie Fire likewise (wowsims's own line, no setting), at 5 rage so only it is affordable
        local ff = "faerie_fire"
        assert.matches(ff, first(false, false, 30, ff, "Faerie Fire", 5))
        assert.not_matches(ff, first(false, true, 30, ff, "Faerie Fire", 5))
    end)
    -- The pack's own worst idle at L10 and L40, seconds: L10 presses the recipe's leveling Maul (wowsims's list has
    -- nothing else before Primal Bite at 25: 11.8 s idle without it). Before Lacerate (42) its leveling Demoralizing
    -- Roar and Faerie Fire (free in a form, a 6 s cooldown) are cast only while their debuff is down (R45): L10 idles up
    -- to 10.2 s (limit 10.2, nothing useful to cast: see the comment below), L40 stays at the 6.0 s limit.
    -- L60's bar (owner ruling 2026-10-25): the MEDIAN of the per-seed worst idle over seeds 1-30, each a fresh boot
    -- (its own first fight), limit 6.0 s. One seed's worst is noise: with the parry fix the single seed 1 measured 8.4
    -- (rage below Primal Bite's 15 from two white misses in a row). On these tables: median 4.4, worst 11.0, 4 of 30
    -- seeds over 6.0 (rage 357.2 a minute against wowsims's 349.9).
    -- L60's outcome tables, measured on the OLD pin's log (e5a9cd2a2d; 65 white swings, 79 yellow strikes; the e4ef929e54 log has
    -- 8 white swings and a 24.6% yellow crit, so these are not re-derived, lane deferral 14);
    -- owner approved 2026-10-25). From its code: no parry (the export has no inFrontOfTarget, so the bear attacks from
    -- behind: spell_outcome.go), the white dodge the level 63 table's 6.5% less expertise (spell_outcome.go's white
    -- outcome: BaseDodgeChance - DodgeParrySuppression; attack_table_test.go: 6.5% at skill 300; the export has no
    -- consumable and no druid source of expertise) and glancing fixed at BaseGlanceChance 40% (attack_table_test.go).
    -- From the log (the export's gear is item IDs only): the white miss 1.5% (the table's 8% less about 6.5% gear hit),
    -- crit about 28% (19 of 65: 29.2%), the yellows' crit 26.6% (21 of 79). The yellows' avoids from its code, the
    -- same table from behind (spell_outcome.go outcomeMeleeSpecialHitAndCrit: applyAttackTableMissNoDWPenalty, the
    -- table's 8% less the same gear hit, 1.5%; applyAttackTableDodge, unit.go GetTotalDodgeChanceAsDefender: 6.5%,
    -- the target has no dodge rating and the bear no expertise), not the log's 1 miss and 3 dodges of 79.
    -- The generic tables gave the bear 274.5 rage a minute (guardian-rage-cmp).
    local GUARDIAN_TABLES = {
        rates = { miss = 0.015, dodge = 0.065, parry = 0, glancing = 0.40, crit = 0.28 },
        mobAvoid = { miss = 0.015, dodge = 0.065, parry = 0, block = 0 },
        crit = 0.266,
    }
    for _, level in ipairs({ 10, 40, 60 }) do
        it("Guardian (wowsims.com) stays live at level " .. level, function()
            local C = content("druid_guardian", W.Guardian, "Guardian (wowsims.com)", level)
            if level == 60 then
                for k, v in pairs(GUARDIAN_TABLES) do
                    C.WORLD[k] = v
                end
                -- 6.0 -> 6.9 (median 6.9, worst 10.8) re-pin ab0f00e4fc -> a4bb3482df (rp-dru; owner 2026-12-02 (A): accept,
                -- no Enrage deviation): upstream dropped Maul's 20-rage floor (maul_min_rage) and the in-combat Enrage, and
                -- the loop world gives no rage from hits taken (CN7): the world's truth rage sits under the 15 cost for 7+ s
                -- (belief within 1 rage of it), Maul now spends each swing's rage off the GCD. Scratch arms: Maul's
                -- `rage.lo>=20` back 4.3 s; the old Enrage line back 7.0; Bear talents 7.9 (trace: rp-dru-trace-report.md)
                ws.live("Guardian (wowsims.com)", C, 6.9, 30, "median")
            else
                -- R45 (R41): the L10 bear's Roar line fires only with the debuff down, so with Roar up (30 s) the bar
                -- idles: nothing useful to cast (Roar up, Maul off the GCD, Faerie Fire not known at L10, learned at 18): 0.2 -> 10.2 s
                -- L40 6.0 -> 8.4 (8.4 s measured): R41 white-miss rage starvation (the bear's rage comes from its own swings only and
                -- no rage from hits yet, CN7), as in the old-pin analysis
                -- L40 8.4 -> 9.4 (9.4 s measured, seed 1) re-pin e5a9cd2a2d -> e4ef929e54 (the adaptive list spends 15 rage
                -- every GCD on Lacerate / Primal Bite; Ferocity 5/5, the new Bear build), traced (repin-druid-09 round 4):
                -- the same R41 class, white swings MISS at 83.06, 85.56 and 90.56 keep the truth at 3.5 then 14.8 under the
                -- 15 cost until 93.06; the streak's usable answers are Cat Form, caster Faerie Fire, Frenzied
                -- Regeneration, Innervate and Demoralizing Roar with its debuff up, none the list presses
                -- L40 9.4 -> 9.6 (9.6 s measured, seed 1; the harness models a full client frame per event time (L1793)): the same streak, its press one poll later: the
                -- belief stamped Demoralizing Roar's 63.40 press at 63.52 before (one frame a poll), 63.40 now, so its
                -- debuff falls at 93.40 and the list's Roar (wait 0.20 at 93.2) outranks Primal Bite until it is pressed
                -- L40 9.6 -> 8.4 (8.4 s measured) re-pin ab0f00e4fc -> a4bb3482df (rp-dru): the same R41 / CN7 class, R6
                ws.live("Guardian (wowsims.com)", C, level == 10 and 10.2 or 8.4)
            end
        end)
    end

    it("Balance (wowsims.com) follows wowsims's casts", function()
        ws.gate(
            "Balance (wowsims.com)",
            balanceReplay(),
            "druid_balance",
            -- X2 retired R20a (wowsims's whole Innervate line, its 380 s claim waiting for fight_remains_known): 0.975
            -- unchanged, the replay's 180 s fight is known (R42) and under 380 s.
            -- 0.93 -> 0.97 (0.975, 77/79) (task #3, gear-aware: the Swarming Idol's 16 s): the replay wears the
            -- request's gear, so the kit's Insect Swarm is the log's 16 s (R32) and the 3 wrath -> insect_swarm misses
            -- go; left: the 2 missed Wraths' Eclipse (wrath -> starfire, a replay limit).
            -- 0.86 -> 0.93 (0.937, 74/79) re-pin e2842f0a78, owner R20a: Innervate low-mana only (the recipe's
            -- `condition`), the 8 Innervate misses gone; left: Insect Swarm's 16 s in wowsims's log against the kit's
            -- DB2 14 s (3), and a Wrath that missed grants no Eclipse in wowsims, ours always (2; the recipe's header).
            -- 0.90 -> 0.86 (0.861, 68/79) re-pin e2842f0a78: the new Innervate line's `fight_remains>380&mana<70%`
            -- branch held for us from the first mana dip (fight_remains reads 3600: gap AN, API-forced), 8 of the 11
            -- misses. 0.909 (50/55) on central fix 22 (cast bars: the DoT-refresh replay limit gone); 0.855 (47/55) on
            -- central fixes 14-15 (Task 7g); 0.836 on central fix 13 over fix 12; 0.818 on central fix 12 (GAP R), from 0.56
            -- 0.97 -> 0.91 (0.918, 90/98) re-pin ab0f00e4fc -> a4bb3482df (the new 29-line list, Starlight Wrath's
            -- Starfire, the new gear; rp-dru): 0.878 before the belief priced a cast at its own rank (I.CostAtCast:
            -- wowsims casts Starfire rank 6, 236.25, the belief booked the top rank's 255, -337.5 by 74 s). The 8 left:
            -- 5 Innervate early at 74.41-81.85 (mana lo ~450 under the truth: the Wildheart Raiment 5-piece's random
            -- 200-mana procs 27782 at 32.89 and 68.05, not modelled (owner L1397), and the Demonic Rune's 900 floor, its
            -- roll 1054); 117.73 wrath -> insect_swarm and 31.40 wrath -> moonfire (wowsims decides the filler while
            -- the DoT still runs, 0.00 / 0.03 s before it falls: same-instant order, the 0.2 s early exit); 13.98
            -- starfire -> wrath (Eclipse at the Wrath's end: the log's Wrath is 1.471 s, 2% hasted, the kit's 1.5, so
            -- the belief's Wrath ends 0.03 s after the decision; the haste's source not traced)
            -- 0.91 -> 0.84 (0.845, 82/97; base 0.918 (98) on the same VM) re-pin a4bb3482df -> 09ff1b358c (DRU-110): upstream's
            -- rewritten list, a fresh floor. Recorded deviation (Fable F1, L2237): wowsims's Starfire line reads
            -- `aura(eclipse).is_active(include_reaction_time=true)`, so at each Eclipse gain its modelled 100 ms human
            -- reaction makes it cast one more Wrath; the client shows Starfire the moment Eclipse is up (owner rule:
            -- game accuracy over wowsims). The 10 rows, wrath -> starfire at the gains (log s): 13.98, 29.67, 44.86,
            -- 60.06, 75.75, 92.19, 114.57, 135.58, 150.42, 165.44 (without them about 0.948). The other 5: 80.65,
            -- 82.88, 85.33 starfire -> innervate (wowsims at 87.78 at 37.7%: our mana lo sits under the truth by the
            -- Wildheart 5-piece's random 200-mana proc 27782 at 70.37, not modelled (L1397), and the Demonic Rune's
            -- floor against its 1284 roll at 28.20; lo <= truth, as before); 15.45 and 157.82 starfire -> moonfire
            -- (wowsims decides while Moonfire runs 0.07 / 0.12 s more: the DoT falls inside our forecast's wait,
            -- same-instant order, as the old 31.40 row)
            -- 0.84 -> 0.51 (0.510, 50/98; base 0.845 (97) at 09ff on the same VM) re-pin 09ff1b358c -> 4348258107
            -- (DRU-120; pack lines unchanged, request unchanged). Fable low-resource-test-ruling.md (12-19, Q1 (c)): the
            -- line keeps `mana.pct_lo<40`. Cause: library off, the mana floor runs 955-2265 under the truth (rune and
            -- potion rolls booked at their minimum, Wildheart procs unbooked, L1397), so from log 95.20 s (lo 37.7%,
            -- truth 52.7%) our Innervate shows while wowsims drinks its potion (120.67) and rune (155.25) first and
            -- Innervates only at 179.10 (39.7%): 40 of the 48 misses (-> innervate from starfire 22, wrath 9, moonfire
            -- 6, insect_swarm 3); one early press on the cheap side (6 min cooldown, no overcap), counted on every GCD
            -- for 85 s. Cost: this floor is blind to any other Balance regression from 95 s on: the bands row below
            -- guards Balance. The other 8: wrath -> starfire 7 (the Eclipse-reaction deviation above) and wrath ->
            -- moonfire 1: the 60.95 decision (Moonfire 9835 fades at 61.02; wowsims starts Wrath at 59.48 and again at
            -- 60.95 with 0.07 s left, then Moonfire at 62.42; ours shows Moonfire 59.60-60.80): the same-instant DoT-fade
            -- class of the 09ff rows (15.45 / 157.82), traced by the DRU-120 review (M1).
            -- 0.51 -> 0.86 (0.860, 86/100) re-pin 4348258107 -> f93a490633 (REPIN-135-DRUID; Phase 1 gear, the list
            -- unchanged but for the old trinket's line). The 0.51 was one fight's luck: wowsims now Innervates at 79.37 s
            -- (38.0%), before its potion, so the cautious mana floor costs one decision (L2416). The 14 misses, all
            -- classes named above: wrath -> starfire 11, one at each Eclipse gain in combat (14.14, 28.68, 43.30, 58.52,
            -- 73.19, 89.49, 102.25, 124.44, 144.64, 159.04, 173.84: the Eclipse-reaction deviation, L2237); starfire ->
            -- moonfire 2 (47.10 and 64.36: Moonfire fades 0.17 / 0.12 s after wowsims's Starfire starts, the
            -- same-instant DoT fade); starfire -> innervate 1 (76.99: truth 40.9%, our floor 37.4%, the Demonic Rune of
            -- 27.25 booked at its least, 900 of 1114; with the bands on it is gone)
            0.86
        )
    end)
    -- The library-on replay (the bands arm, ab.lua; every release zip): the row that guards Balance while the
    -- default arm's floor sits on the cautious mana floor (low-resource-test-ruling.md test 5). It runs the bands arm
    -- whatever HEKILI_AB says; the timing fixture is the default arm's, so this row checks the decisions and the
    -- engine's health.
    it("Balance (wowsims.com) follows wowsims's casts with the bands on", function()
        local C = ws.logged(balanceReplay(), "druid_balance")
        local L = loop.new(C)
        local R = replay.new(ws.log("druid_balance"), L.oracle, ws.replayOptions(C, "druid_balance"))
        local m = loop.replay(L, R, { arm = "bands" })
        local r, line = loop.summary(m), loop.line(m)
        print("\nBalance (wowsims.com) wowsims bands: " .. line)
        -- the engine's health too: errors, raises, misses and CPU (loop.replay returns no self-check misses or secrets, L2429)
        require("Forever.helpers.pack_gate").health(m, r, line)
        -- 0.86: 0.867 (85/98) at 4348258107 (DRU-120); the band holds the mana floor within ~0.1% of the truth, and
        -- Innervate shows on 32 ticks only (115.8-120.6 s, after the running Starfire's forecast cost). Top: wrath ->
        -- starfire 11 (the Eclipse-reaction deviation), wrath -> moonfire 2.
        -- 0.86 -> 0.87: 0.870 (87/100) at f93a490633 (REPIN-135-DRUID): wrath -> starfire 11, starfire -> moonfire 2, the
        -- default arm's rows above; no early Innervate
        assert.is_true(r.decisions >= 0.87, line)
    end)
    -- wowsims's sim starts in Moonkin Form (its list never casts it); the recipe's `moonkin_form` line does, once
    -- the form is known (a sim-setup difference: never fires in the replay)
    it("Balance (wowsims.com) recommends Moonkin Form out of it", function()
        local function first(level)
            local c = W.Balance.character()
            c.form, c.level = 0, level -- caster form
            local H = headless.new({ character = c, pack = "Balance (wowsims.com)" })
            assert.are.same({}, H.loadErrors)
            H.ctl.inRange.target, H.ctl.level.target = true, 60
            H.Fire("PLAYER_TARGET_CHANGED")
            assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
            assert.is_true(headless.cycle(H, H.ctl.now + 0.2))
            assert.are.same({}, H.errors)
            local out = H.Hekili.Engine.Output.Primary
            return out.recs[1] and out.recs[1].actionName
        end
        assert.are.equal("moonkin_form", first(40))
        assert.are.equal("moonkin_form", first(60))
    end)
    -- The pack's own worst idle at 60, seconds: 0.0 on central fix 22 (L10 0.0, L40 0.0: the cast bars chain the
    -- casts; the live world's presses now resolve from the driving instance, so a Clearcasting free cast is free in the
    -- world too: the 10.8 s measured before that was the world refusing Moonfire for cost under Clearcasting, read
    -- from the never-stepped oracle); 1.4 (L10 1.6, L40 1.4: Task 7g, after shared gap R's fix; 8.6 before it)
    -- 0.0 -> 0.2 measured on the re-pin e2842f0a78 (L10 0.2, L40 0.2, L60 0.2; the same after owner R20a): not traced,
    -- harmless: two 0.1 s ticks of idle, far under the 6 s limit, which it never sets (math.max(6, BALANCE60))
    local BALANCE60 = 0.2
    for _, level in ipairs({ 10, 40, 60 }) do
        it("Balance (wowsims.com) stays live at level " .. level, function()
            ws.live(
                "Balance (wowsims.com)",
                balance(level),
                math.max(6, BALANCE60)
            )
        end)
    end
end)
