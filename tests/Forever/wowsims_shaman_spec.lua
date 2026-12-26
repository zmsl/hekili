-- tests/Forever/wowsims_shaman_spec.lua (wowsims packs plan, Task 10): the Shaman wowsims.com packs against
-- wowsims/forever's own fights (tests/Forever/wowsims/*.log, MIT) and at three levels.
-- Lane gear-2: Elemental's timing fixture gains the pre-pull Headmaster's Charge row (-5.50, scope): the staff
-- is registered (Shared Items.lua) and the pack names it; every other row unchanged.
local ws = require("Forever.helpers.wowsims")
local sw = require("Forever.helpers.shaman_world")

local function content(spec, base, pack, level, extra)
    local o = {
        pack = pack,
        level = level,
        talents = ws.header(spec).talents,
        learn = ws.learn("SHAMAN", spec),
        race = ws.race(spec),
        gear = ws.gear(spec), -- the request's: five pieces of The Spiritcaller's Rage (Stormstrike 7.5 s)
    }
    for k, v in pairs(extra or {}) do
        o[k] = v
    end
    return ws.content(base, o)
end

-- Content `C` with the logged character's spell haste, UnitSpellHaste's percent (replay-only): Elemental's two Arcanum of
-- Rapidity (every log GCD 1.442 s = 1.5 / 1.0404), Enhancement's two and its haste rating (1.426 s = 1.5 / 1.0519;
-- Stormstrike's 1.5 s, the totems' 1 s).
local function hasted(C, percent)
    return setmetatable({
        character = function()
            local c = C.character()
            c.spellHaste = percent
            return c
        end,
    }, { __index = C })
end

-- Flametongue Totem's weapon proc is logged under the totem's ID with Tag 1 (not a choice); every totem cast fills its
-- slot (1 fire, 2 earth, 3 water, 4 air) for its top rank's DB2 duration.
local ENH_REPLAY = {
    -- Fire Nova's nova lines (Tag 1, GCD 0, cost 0) come at the instant of its real cast: the hit, not a choice.
    procs = { ["16387:1"] = true, ["408345:1"] = true, ["10587:1"] = true }, -- and Magma Totem's pulses
    totems = {
        searing_totem = { 1, 55 },
        flametongue_totem = { 1, 300 },
        magma_totem = { 1, 40 }, -- the build's Trial by Fire 2/2 (+20 s; the log recasts it 40 s apart)
        strength_of_earth_totem = { 2, 300 },
        mana_spring_totem = { 3, 300 },
        grace_of_air_totem = { 4, 300 },
        windfury_totem = { 4, 300 },
    },
}

-- Elemental: the Searing Totem's attacks (Tag 1) and Lightning Overload's extra bolts (Tag 6) are not choices.
local ELE_REPLAY = {
    procs = { ["10438:1"] = true, ["10392:6"] = true, ["15208:6"] = true },
    totems = {
        searing_totem = { 1, 55 },
        magma_totem = { 1, 20 },
        strength_of_earth_totem = { 2, 300 },
        mana_spring_totem = { 3, 300 },
        mana_tide_totem = { 3, 13 }, -- the build's talent since 4348258107 (the log: 65.09 to 78.09)
        windfury_totem = { 4, 300 },
    },
}

describe("the Shaman wowsims.com packs #slow #wowsims", function()
    local PACK = "Enhancement (wowsims.com)"
    -- the learn levels are wowsims's SpellLevel (the DB2 at 70707 agrees); the table once had 25/48/58 for Mana Tide
    -- Totem, and lacked its Forever rank 4 (deferral L39). Lava Burst is gone from the game (re-pin 0.7).
    it("learns Mana Tide Totem at wowsims's levels", function()
        local learn = ws.learn("SHAMAN")
        assert.are.same({ 1, 38, 48, 58 }, { learn[16190], learn[17354], learn[17359], learn[1325256] })
    end)

    -- the replay floor, measured (0.602 first; 0.750 with Call of Flame and Stormstrike's cost; 0.784 once the replay
    -- sends shared and talent cooldowns; 0.807 on central fix 6; Fire Nova at 375 was reverted, R2; 0.818 on central
    -- fix 12's five-second-rule mana forecast; 0.909 on central fix 13's cooldown restart; 0.920 on 13 over 12), never lowered
    -- but once: 0.90 on central fix 15 (owner ruling), whose cooldown starts at the cast's own time. The ready time is
    -- now wowsims's own (Stormstrike cast at 51.0 on the replay's clock, the log's 51.5, ready at 59.000, not the fold's
    -- 59.054), and the priority picks differently at that near-tie (0.909: fire_nova -> stormstrike); recover with GAP AB
    -- 0.989 (87/88) once the replay ends a cooldown at its log timestamp (the ready-time ruling). Re-pin e2842f0a78
    -- (lane 15, R56 as amended by R57a): 0.988 (85), was 1.000 (base); floor stays 0.98. At the DB2's 520 for Fire Nova
    -- it was 0.965 (three misses); wowsims's 375 (R57a) leaves one: the Major Mana Potion refill the belief cannot see
    -- (R50 class A; log 121.47, magma_totem -> stormstrike). Re-pin 0.7 (e5a9cd2a2dfc, lane shaman, R6): 0.98 -> 0.96,
    -- 0.969 (97), was 0.988: three single misses, [fire_nova -> lightning_bolt, flame_shock -> stormstrike, magma_totem
    -- -> stormstrike], the repin triage's ties and dry mana (the build's Stormstrike cooldown is now 6 s; the potion
    -- refill the belief cannot see, R50 class A, GAP V, is among them: central); no Stormstrike pattern.
    -- re-pin e5a9cd2a2d -> e4ef929e54 (lane repin-shaman-09, R6): 0.963 (80), was 0.969 (97); floor 0.96 kept. Stormstrike 8 s
    -- (hotfix push 113722) and Maelstrom Weapon's 10 a minute (was 20) leave fewer on-GCD decisions; three single
    -- misses [earth_shock -> flame_shock, flame_shock -> lightning_bolt, flame_shock -> magma_totem]: the Flame Shock
    -- cost crossing (gap BT). The log's 22 Windfury Totem strikes (`Casting {SpellID: 10610}`) map to no ability and are
    -- not scored. With lane mana-09 merged (Stormstrike 122, the log's price): 0.963 (80) unchanged; LIVE60 below 5.8
    -- unchanged
    -- Trinket fix d868ecf6f (L1960, FABLE-FOR-OWNER 2026-11-26, fable-trinket-flash-decision.md): a
    -- `use_items,use_off_gcd=1` line's flag now reaches the trinkets it walks. Timing fixture re-recorded, two rows at log
    -- 0.00, in:grain -> early -0.8 (off-GCD real 0 -> 2, no floor reads off-GCD rows). The trinket (weakness_analyzer):
    -- it now shows ready during the GCD, and wowsims presses it at its GCD's end (generator rule 7, tools/wowsims/apl.lua:
    -- use_off_gcd=1 is the documented deviation from wowsims's GCD wait); off the GCD per the wowsims pin ab0f00e4fc
    -- (shaman_enhancement.log 82: `GCD = 0s`; Items.lua's `gcd = "off"` from the pin's db.json); no live capture yet
    -- (L1973). The direct line (rage_of_the_farseer, its own use_off_gcd=1 line), traced: it read ready (slot 1, wait 0)
    -- from harness 4.20 at base and head alike (decision 5.00); at base the trinket, waiting out the GCD, took slot 1 at
    -- 4.80 (0.2 s left, the early exit) and pushed it to 0.201, which broke timing.lua's b streak, so b read 0; now no
    -- swap, b -0.8 (an existing early reading the swap hid). Decisions, agreement and flicker unchanged.
    -- 0.96 -> 1.00 re-pin ab0f00e4fc -> a4bb3482df (lane rp-sha): 1.000 (81), was 0.975 (80) at the ab0f log; the new build
    -- (builds/default.build.json at a4bb3482df) and list (Earth Shock before the Maelstrom Weapon 5 Lightning Bolt, mana potion at 60%)
    -- leave no miss; the timing fixture is re-recorded; live idle L10 0.0 unchanged, L40 4.4 and L60 6.0 (see LIVE60)
    -- 1.00 -> 0.98 re-pin 09ff1b358c -> 4348258107 (lane SHA-120, L2339): 0.987 (78), was 1.000 (88) (LuaJIT and PUC
    -- alike); one miss, flame_shock -> stormstrike at the GCD's end 69.30: Stormstrike ready (60.30 + 8), the shocks'
    -- shared cooldown 0.3 s later (Earth Shock 64.20 + 5.4); wowsims queues the higher Flame Shock inside its 400 ms spell
    -- queue window (sim/core/spell_queueing.go CanQueue) and casts it at 69.60, we show the ready Stormstrike (the walk's
    -- early exit is 0.2 s); our Flame Shock read ends at the log's 67.90 (traced per tick)
    -- 0.98 -> 1.00 re-pin f93a490633 (REPIN-135-SHAMAN; Phase 1 gear, Stormstrike 7.5 s by its set): 1.000 (82), was 0.987
    -- (78). The world knows the log's ranks only: wowsims's character has no book ranks (Flame Shock 5, 189.75 mana, not
    -- the book's 6, 225.5, which read as two Stormstrikes for a Flame Shock at dry mana)
    it(PACK .. " follows wowsims's casts", function()
        local C = content("shaman_enhancement", sw.Enhancement, PACK, 60)
        -- carries L2343 (FLOORS 1.2.0: OPEN in the ledger; replay weapon range, REPLAY 92ca06cb4 reads the log's
        -- main-hand range only for single-wield logs with >= 10 plain hits, else the content range; off hand L2394)
        ws.gate(PACK, hasted(C, 5.19), "shaman_enhancement", 1.00, ENH_REPLAY)
    end)
    -- the pack's own worst idle at 60, seconds rounded up to 0.1: wowsims's spending runs the mana out (its own log
    -- sits near 170 of 5530 mana from 90 s), so the priority waits for mana with only cheaper ranks usable
    -- 8.0 before the world's parry haste (decision 63: every seeded fight reordered); 8.2 -> 5.2 re-pin e2842f0a78
    -- (lane 15: the build's own list, 6565 mana, Fire Nova at 375; 5.0 at 520); under the 6 s bar (R22) as L10/L40.
    -- 5.2 -> 5.8 re-pin e5a9cd2a2d -> e4ef929e54 (lane repin-shaman-09): Stormstrike 8 s and the Five Thunders gear's 6250 mana (and
    -- regen 25.75 / 12.0): the pool runs dry sooner and the waits for mana run longer; still under the 6 s bar
    -- 5.8 -> 6.0 re-pin ab0f00e4fc -> a4bb3482df (lane rp-sha): the new default gear's 4690 mana (was 6250) and regen
    -- 20.38 / 14.0 from the log; the pool runs dry sooner, L40 2.8 -> 4.4; at the bar, not over it
    -- 6.0 holds at f93a490633 (REPIN-135-SHAMAN: 5350 mana, was 6130; 5.0 before the flip)
    local LIVE60 = 6.0
    for _, level in ipairs({ 10, 40, 60 }) do
        it(PACK .. " stays live at level " .. level, function()
            ws.live(
                PACK,
                content("shaman_enhancement", sw.Enhancement, PACK, level),
                level == 60 and math.max(6, LIVE60) or 6
            )
        end)
    end

    local ELE = "Elemental (wowsims.com)"
    -- the replay floor, measured (0.853 before the translator's multidot, central fix 28; 0.937 of 95 first clean
    -- run), never lowered; the misses are shared gaps (tools/wowsims/specs/shaman_elemental.lua's header). 0.93 -> 0.92
    -- re-pin e2842f0a78 (Task 11, ruling R26): 0.928 (97), was 0.957 (92); the central gaps.md "Travel time" row (3 of
    -- the 7 misses, Revelation spent at Lava Burst's cast end; 0.959 without them) plus gap BL; flicker 0.00/min
    -- Chain Lightning's, Lava Burst's and Mana Tide Totem's costs from wowsims's spell data (lane shamanpin): 0.928 (97) unchanged
    -- Re-pin 0.7 (e5a9cd2a2dfc, lane shaman, R6): 0.92 -> 0.89, 0.896 (96); Lava Burst is gone, Chain Lightning costs
    -- 70% more and mana-gates (`mana.pct_lo>=40`), five APL lines changed. Ten misses, three causes: chain_lightning ->
    -- lightning_bolt 3 (+ flame_shock 1): central, the Major Mana Potion and Demonic Rune refills the belief cannot see
    -- (lo ~2630 under the truth; gaps.md "Potion mana refill"; the floor recovers with that fix); earth_shock ->
    -- lightning_bolt 3: a Revelation charge gained mid-cast is dropped at the cast's end (blocker shaman-1: the belief has
    -- no cast-start hook); lightning_bolt -> searing_totem 3: the kit prices Lightning Bolt at its top rank (198) where
    -- wowsims down-ranks (rank 8, 144 mana, at mana < 20%: gap BL, disagreement 1 of the recipe), so with ~179 mana the
    -- totem (170) is the sooner wait (debug snapshot at t=117.43: Searing Totem usable at 0.89 s, Lightning Bolt at
    -- 5.4 s, cost 198)
    -- 0.89 -> 0.93 re-pin e5a9cd2a2d -> e4ef929e54 (lane repin-shaman-09, R6): 0.937 (95), was 0.896 (96); the request is
    -- unchanged, the log moves with Searing Totem's 2.425 s cadence, the resist constant 8L + 19 and the Weakness
    -- Analyzer's 6 min cooldown; six misses [lightning_bolt -> searing_totem 4 (gap BL: wowsims down-ranks at low
    -- mana), chain_lightning -> flame_shock 1, flame_shock -> lightning_bolt 1] (not traced row by row)
    -- 0.93 -> 0.97 re-pin e4ef929e54 -> ab0f00e4fc (lane repin-ab0f-shaman, R6): 0.980 (98; 96 of 98, truncated), was
    -- 0.937 (95); the build (default.build.json: new gear, imbue 20750, distance 20, 180 s / 1 target) and its list
    -- (Fire Nova above Elemental Mastery, Chain Lightning only at mana.pct_lo > 40 without Elemental Mastery, Earth
    -- Shock on Revelation at any target count) drop the old misses; two left [chain_lightning -> lightning_bolt 1,
    -- lightning_bolt -> searing_totem 1]
    -- Trinket fix d868ecf6f (L1960, FABLE-FOR-OWNER 2026-11-26, fable-trinket-flash-decision.md): a
    -- `use_items,use_off_gcd=1` line's flag now reaches the trinkets it walks. Timing fixture re-recorded, one row:
    -- weakness_analyzer at log 0.00 in:grain -> early -0.8 (off-GCD real 1 -> 2, median 1.430 -> 0.800; no floor reads
    -- off-GCD rows): it now shows ready during the GCD, and wowsims presses it at its GCD's end (generator rule 7,
    -- tools/wowsims/apl.lua: use_off_gcd=1 is the documented deviation from wowsims's GCD wait); off the GCD per the
    -- wowsims pin ab0f00e4fc (shaman_elemental.log 80: `GCD = 0s`; Items.lua's `gcd = "off"` from the pin's db.json); no
    -- live capture yet (L1973). Decisions, agreement and flicker unchanged.
    -- 0.97 -> 0.99 re-pin ab0f00e4fc -> a4bb3482df (lane rp-sha): 0.990 (103), was 0.980 (98); the new defaults.siml list
    -- (recast_totems group, cooldowns and Chain Lightning on 2+ targets, Water Shield gone); the Headmaster's Charge
    -- prepull cast is mapped to use_items but no fixture row scores the item (the replay scores the use_items key); one miss [lightning_bolt -> searing_totem 1, gap BL]; the single-target log runs no 2+ branch
    -- 0.99 -> 0.93 re-pin 09ff1b358c -> 4348258107 (lane SHA-120, L2339): 0.934 (106), was 1.000 (104) (LuaJIT and PUC
    -- alike); seven misses [lightning_bolt -> mana_tide_totem 4, chain_lightning -> mana_tide_totem 2, searing_totem ->
    -- mana_tide_totem 1], all in 50.40-63.00, before wowsims's own Mana Tide at 65.09 (the build's talent since 4348). With
    -- the library off, lo runs 625 under the truth at 50.40: three Water Shield globes (305, a chance: on the top only),
    -- the Demonic Rune's roll over the booked floor (102), and the kit's top ranks where the log casts lower ones (rule 5:
    -- Flame Shock rank 5, 61.1 a cast x 3; Strength of Earth Totem rank 4 before the pull, 37.5). With a Lightning Bolt
    -- being cast, `mana.pct_lo<50` reads lo at its end, after its 103.4: 49.33% (the debug snapshot), the truth 61.6%
    -- 0.93 -> 0.96 (SHA-120 r3): 0.962 (106); the kit prices the cast rank (cast_id: the rank-pricing share of the 625 is
    -- gone, 50.40 agrees) and books Mana Tide in lumps. Four misses left [lightning_bolt -> mana_tide_totem 3,
    -- chain_lightning -> mana_tide_totem 1] in 55.20-61.20: lo 404 under the truth at 55.20 (2582 / 2986), the three
    -- Water Shield globes (305) and the Demonic Rune's roll over the booked floor (102), less the replay's 0.1 s regen
    -- step (lo 2.9 over the stepped truth); random gains stay off lo by rule (no optimistic proc modelling)
    -- 0.96 -> 0.94 re-pin f93a490633 (REPIN-135-SHAMAN; two Arcanum of Rapidity): 0.944 (108), was 0.962 (106); six misses:
    -- before Mana Tide Totem 3 (63.8-67.8, the cause above, one less), and three near ties the faster casts bring: Flame
    -- Shock 2 (its DoT falls 0.02 and 0.12 s after the decision, inside the walk's 0.2 s early exit), Searing Totem 1 (the
    -- old one gone 0.02 s before the decision). Tick agreement 0.910 -> 0.840: 50 ticks chain_lightning -> lightning_bolt,
    -- three hasted Lightning Bolts take 5.77 s, wowsims waits out Chain Lightning's last 0.24 s in its 0.4 s spell queue
    it(ELE .. " follows wowsims's casts", function()
        ws.gate(
            ELE,
            hasted(content("shaman_elemental", sw.Elemental, ELE, 60), 4.04),
            "shaman_elemental",
            0.94,
            ELE_REPLAY
        )
    end)
    -- the pack's own worst idle at 60, seconds rounded up to 0.1: wowsims runs its mana out (the a4bb3482df log's 6145 mana; the
    -- old 6295 log sat under 330 at 100-107 s), so the priority waits for mana. 5.0 -> 5.0 at the re-pin e2842f0a78 (5650 mana) and at
    -- e4ef929e54 (the world's 5950 mana and regen from the new log); L10/L40 keep the 6 s bar, only L60 may follow
    -- LIVE60 (R22, both packs)
    -- 5.0 holds at a4bb3482df (lane rp-sha: 6145 mana, regen 14.62 / 28.23): re-run, no move
    local ELE_LIVE60 = 5.0
    for _, level in ipairs({ 10, 40, 60 }) do
        it(ELE .. " stays live at level " .. level, function()
            ws.live(
                ELE,
                content("shaman_elemental", sw.Elemental, ELE, level),
                level == 60 and math.max(6, ELE_LIVE60) or 6
            )
        end)
    end
end)
