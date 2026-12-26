-- tests/Forever/wowsims_warlock_spec.lua (wowsims packs plan, Task 13): the Warlock wowsims.com packs against
-- wowsims/forever's own fights (tests/Forever/wowsims/*.log, MIT) and at three levels.
local ws = require("Forever.helpers.wowsims")
local ab = require("Game.harness.ab")
local W = require("Forever.helpers.warlock_world")

local function content(spec, base, pack, level, extra)
    local o = {
        pack = pack,
        level = level,
        talents = ws.header(spec).talents,
        learn = ws.learn("WARLOCK", spec),
        race = ws.race(spec),
    }
    for k, v in pairs(extra or {}) do
        o[k] = v
    end
    return ws.content(base, o)
end

-- The logged character's spell haste (UnitSpellHaste's percent), replay-only: Arcanum of Rapidity gives 1% cast speed an
-- enchant (Affliction's and SM Ruin's GCD 1.471 s = 1.5 / 1.02, Shadow Brand's 1.442 s = 1.5 / 1.04; the others' is
-- 1.5 s).
local HASTE = { warlock_affliction = 2, warlock_shadow_brand = 4, warlock_sm_ruin = 2 }

local function hasted(C, haste)
    return haste
            and setmetatable({
                character = function()
                    local c = C.character()
                    c.spellHaste = haste
                    return c
                end,
            }, { __index = C })
        or C
end

-- recipe, world content, pack, the replay floor (the first clean run's; lowered only with its cause beside it),
-- LIVE60: the pack's own worst idle at 60, rounded up to 0.1 s (P8). The classification of each pack's
-- disagreements is in its recipe's header.
-- First runs on 5d62f44c + Task 13: Affliction 0.728 (81), SM Ruin 0.606 (94), Demonology 0.767 (116), Shadow Brand
-- 0.735 (98), Destruction 0.743 (109). Raised on central fix 31 (06eec227): Affliction 0.72 -> 0.87 (0.877) and SM
-- Ruin 0.60 -> 0.70 (0.702), G4 (wowsims's dynamite miss no longer undoes our Corruption); Demonology 0.76 -> 0.77
-- (0.776), G5 (the replay's pet mana: the `pet.mana<115` Life Tap). The rest is mostly API-forced (`fight_remains`
-- 3600 s: wowsims's last-minute Bane of Agony) and G6 (Shadow Bolt's travel, central fix 32).
-- LIVE60 0.2 in every pack: each list ends in Shadow Bolt, then Life Tap under Shadow Bolt's cost (owner 2026-11-12:
-- "Life tap is not a good filler"), so no bracket idles (worst 0.2 s at 10, 40 and 60); no other low-level filler (owner
-- ruling 2026-10-21). The L10/L40 brackets keep 6 s, only L60 may follow LIVE60 (R22).
-- Re-pin e2842f0a78 (Task 11): Affliction 0.87 -> 0.98 (0.988, 84; was 0.989, 87), replay flicker 0.00/min before and
-- after, LIVE60 0.2 -> 0.2.
-- Re-pin e2842f0a78 (Task 16; the four new Human builds and Sesam's lists; the replay answers fight_remains from the
-- log, R42; replay flicker 0.00/min in all five, oracle 0.00). Classes A and C are accepted measured limits (R50):
-- A, the Demonic Rune and Major Mana Potion refills are invisible to the mana belief (gaps "Potion mana refill"), so
-- the new `life_tap,if=mana.pct_lo<30` line fires 20-40 s after each; C, the pre-pull hard cast is omitted
-- (spellTravelTime does not fold). Each history names the floor's own cause; the counts are the traced misses.
--   Affliction 0.98 -> 1.00 (1.000, 84): the kit's fsr seed {33.88, 10.4} -> {38.13, 15.2} (the four Human logs)
--   moves one decision, Wrack at 142.50 (never -> in grain).
--   SM Ruin 0.70 -> 0.78 (0.787, 94): R49's stand-in DoT lines (wowsims gates them on spellExpectedDpet, omitted;
--   without them 0.606); top [shadow_bolt -> life_tap 9 (A); shadow_bolt -> siphon_life 5; shadow_bolt ->
--   corruption 3]: the stand-ins' remains<=cast timing against wowsims's DPET choice.
--   Demonology 0.77 -> 0.89 (0.897, 117): A 6, C 1, 5 Searing Pain / Life Tap near-ties.
--   Shadow Brand 0.73 -> 0.71 (0.718, 103; LOWERED): A 14, C 1, and the Demonic Brand charges class (API-forced: the
--   Succubus's attacks spend the brand's 6 charges, unseen; 8 misses at 157-170 s), larger now the new list leads with
--   the brand's Searing Pain line; without A and C 0.841.
--   Destruction 0.74 -> 0.90 (0.900, 110): A 7, C 1, 3 Immolate refreshes at remains<=cast.
-- Re-pin e5a9cd2a2d (0.7 re-pin, R6; DECISIONS on-GCD, the pack's APL rewritten at 4b0030a44b and the pin move to
-- e5a9cd2a2d changed nothing; replay flicker 0.00/min in all five, oracle 0.00; steady icons on, CN8 C1/D2/S):
--   Affliction 1.00 -> 0.73 (0.733, 60): the omitted Siphon Life line (CN14, spellIsChanneling: wowsims casts it 7
--   times, ours shows the next line down; top [siphon_life -> wrack 5; wrack -> corruption 3; wrack -> life_tap 3])
--   and class A (the Demonic Rune / Major Mana Potion refill is invisible to the mana belief, so the new
--   `life_tap,if=mana.lo<1800` cooldowns line fires on an under-believed lo). Neither is this lane's; not worked around.
--   SM Ruin 0.78 (0.787, 94) unchanged: R49 stand-in DoT lines, CN5 stays unsupported.
--   Demonology 0.89 -> 0.86 (0.863, 117): A and C (the pre-pull cast, spellTravelTime fold held) and the Life Tap line
--   now at mana.pct_lo<35, which fires 5 points earlier on the under-believed lo.
--   Shadow Brand 0.71 (0.718, 103) unchanged: A, C and the Demonic Brand charges class (API-forced).
--   Destruction 0.90 -> 0.89 (0.899, 109): the rewritten list (Immolate refresh inside Incinerate's cast, new
--   cooldowns group), A and C; top [incinerate -> life_tap 6; immolate -> life_tap 2; incinerate -> immolate 2].
--   LIVE60 Destruction 0.2 -> 0.4 (worst idle 0.4 s at 60 with a usable ability, not traced; limit is still 6 s).
-- Second translator lane (translator-2, R6 raises, DECISIONS on-GCD; replay flicker 0.00/min unchanged):
--   Affliction 0.73 -> 0.83 (0.833, 60): CN14 restores the Siphon Life line (its 7 casts now in grain) and the
--   travel-time fold shows the pre-pull Shadow Bolt; two Wrack decisions (35.77, 145.25) are lost: Siphon Life fades
--   0.11 s after the GCD there and the engine ranks that higher line, ready 0.11 s later, over Wrack ready now.
--   Demonology 0.86 -> 0.87 (0.872, 117) and Destruction 0.89 -> 0.90 (0.908, 109): the pre-pull Soul Fire (the
--   travel-time fold) is shown. Shadow Brand 0.71 (0.718) unchanged: its pre-pull Shadow Bolt is shown, the
--   corruption pre-pull line after it is not (the hardcast runs into it); no decision moved.
-- Re-pin e5a9cd2a2d -> e4ef929e54 (0.9, R6, DECISIONS on-GCD; with mana-09 merged, which moves no Warlock cell;
-- replay flicker 0.00/min in all five, oracle 0.00):
--   Affliction 0.83 -> 0.93 (0.935, 62; 0.850 (60) on the same tree at the old log and pack): wowsims's new Wrack APL
--   (202831a0a0: no Bane of Doom on one target, Agony and Amplify Curse no longer wait on Doom, the Cooldowns Wrack
--   line gone, racials on the Amp Agony variables); top [wrack -> life_tap 3; siphon_life -> corruption 1].
--   SM Ruin 0.78 -> 0.85 (0.851, 94), Demonology 0.87 -> 0.94 (0.940, 117), Destruction 0.90 -> 0.95 (0.954, 109),
--   Shadow Brand 0.71 (0.718, 103) unchanged: each identical at the old log and pack on this tree (BASE run; the re-pin
--   moves only the Weakness Analyzer's second use, an unscored item row); the rise predates this re-pin, not bisected;
--   floor follows the measurement (R6). LIVE60 Destruction 0.4 -> 0.2 (worst idle 0.2 s at 60): identical at the old
--   log and pack on this tree (BASE run); the fall predates this re-pin, not bisected; floor follows the measurement
--   (R6).
-- Re-pin e4ef929e54 -> ab0f00e4fc (R6, DECISIONS on-GCD; replay flicker 0.00/min in all five, oracle 0.00): every build
-- carries its own gear and is Orc (wowsims #1048/#1070; owner L1397), so the logs move on the new pools (6311 / 6121 /
-- 5323 / 6294 / 5113), Life Tap gains (712.8 / 594 / 712.8 / 603 / 712.8, Spirit 170, Shadow Brand 179) and the mp5
-- part 12 (was 15.2); the world and the kit's fsr seed follow ({27.5, 12}). Central's measure with the old kit seeds read
-- Affliction 0.954 (65), Demonology 0.940, Destruction 0.927, SM Ruin 0.787, Shadow Brand 0.812 (repin-ab0f-measure.md):
-- the seeds move Demonology and Destruction up; Affliction's rise is not the seeds (the old floor sat below its
-- measurement) and Shadow Brand's is mostly a loose old floor (0.71 against 0.812):
--   Affliction 0.93 -> 0.95 (0.954, 65): the old floor was loose; top [siphon_life -> corruption 1; wrack ->
--   corruption 1; wrack -> life_tap 1].
--   SM Ruin 0.85 -> 0.80 (0.809, 94; traced): the new main hand's Revelation enchant (8217) gives the Revelation buff
--   (1323392; 0 -> 6 gains in the log), which makes wowsims prefer Shadow Bolt over Immolate (8 Immolate misses); the
--   rest is 6 end-of-fight DoT, 2 Bane of Agony, 1 Corruption and 1 early Life Tap; top [shadow_bolt -> immolate 5;
--   shadow_bolt -> siphon_life 4; life_tap -> immolate 3].
--   Demonology 0.94 -> 0.96 (0.966, 117): Life Tap at mana.pct_lo<43 (was 42); top [searing_pain -> life_tap 3].
--   Shadow Brand 0.71 -> 0.82 (0.822, 101): mostly the loose old floor; top [searing_pain -> shadow_bolt 6; shadow_bolt -> life_tap 2].
--   Destruction 0.95 -> 0.97 (0.972, 109): Life Tap at mana.pct_lo<49 (was 48); top [incinerate -> life_tap 3].
-- The replay flicker ceiling (per minute, the last column): plain flicker bars, 0 in all five, measured 0.00/min (oracle
-- 0.00) at the re-pin e2842f0a78. They say nothing about Movement: Demonology and Shadow Brand replay with it ON (R8) but
-- every replay is single-target and the Hellfire line needs active_enemies>=3.
-- Trinket fix d868ecf6f (L1960, FABLE-FOR-OWNER 2026-11-26, fable-trinket-flash-decision.md): a `use_items,use_off_gcd=1`
-- line's flag now reaches the trinkets it walks (they read ready during the GCD). Demonology and Destruction re-recorded
-- one timing row each, the log 1.40 curse_of_the_elements (class first, verdict scope, no floor reads it): its
-- predicted offset a 0.001 -> 0.000. Traced: at the poll before the decision (harness 6.40) slot 1 is the Eye of the
-- Beast, slot 2 the curse; at base the Eye waited the GCD's last 0.0004 s (the flag lost) and the curse read 0.0010;
-- now the Eye reads 0 and the curse its own 0.0004 (the GCD's remains). Observed, not derived from code: only the Eye's
-- wait differs at that poll and the curse's follows it, a direct consequence of the trinket's wait reading 0. Every other row, agreement and flicker unchanged.
-- Re-pin ab0f00e4fc -> a4bb3482df (RP-WLK, R6, DECISIONS on-GCD; replay flicker 0.00/min in all five, oracle 0.00): new
-- pools (6070 / 6466 / 5578 / 5323 / 6259), Life Tap at the pools' shares (30 / 41 / 47; Shadow Brand 42), 13937 mapped
-- to use_items pre-pull in Affliction, Demonology and Destruction (lane gear-2: now registered and unmapped, so the pre-pull
-- line names the staff, headmasters_charge). Each floor's A/B is the old log on this tree (the a4bb pack, world and seeds):
--   Affliction 0.95 -> 0.89 (0.897, 68; old log 0.954, 65; cause rp-wlk@2683c8f0c, the new log, pack A/B neutral). 7 misses:
--   3 Life Tap at mana.pct_lo<30 on an honest low floor (62.06, 68.06, 90.36: lo 467.4, 468.2, 22.2 under the truth, the
--   new log's rune and potion rolls above the belief's floors; the truth sits over 30% there, so wowsims casts Wrack), and 4
--   DoT refreshes ready within 0.2 s (40.77 Corruption +0.06, 51.18 Bane +0.12, 77.01 Bane +0.17 over a true Life Tap line,
--   116.13 Corruption +0.17): the walk stops at a pick ready within EARLY_EXIT (Core.lua), so the lower line never runs;
--   wowsims's !dotIsActive is still false. At ab0f: 2 of the second kind (41.30, 97.48), 1 of the first (76.12).
--   SM Ruin 0.80 -> 0.89 (0.894, 94; old log 0.798; cause rp-wlk@2683c8f0c, the new log): Shadow Bolt over Immolate
--   (5 at the old log) left the top three.
--   Demonology 0.96 -> 0.99 (0.991, 117; old log 0.983; cause rp-wlk@2683c8f0c, the new log).
--   Shadow Brand 0.82 -> 0.83 (0.835, 103; old log 0.822, 101; cause rp-wlk@2683c8f0c, the new log).
--   Destruction 0.97 -> 0.96 (0.964, 110; old log 0.972, 109, 3 Life Tap misses; cause rp-wlk@2683c8f0c, the new log):
--   2 Life Tap at mana.pct_lo<35 on an honest low floor (35.90, 39.40: lo 565 under the truth, the rune's 965.7 and the
--   potion's 1849.9 over their 900 / 1350 floors), and 2 Immolate refreshes at the edge (115.40, 163.90: Immolate's
--   2.00 s left equals Incinerate's 2.00 s cast; ours reads remains < cast at +0.00 and +0.01, wowsims's is false and
--   it casts Incinerate). Traced rp-wlk r2 (DECMISS dumps).
-- Re-pin a4bb3482df -> 09ff1b358c (1.1.0 WLK, L2234, R6, DECISIONS on-GCD; replay flicker 0.00/min in all five, oracle 0.00;
-- each base reading is the a4bb log on this tree, PUC, same VM; each new one the 09ff log):
--   Affliction 0.89 -> 0.96 (0.969, 64; base 0.897, 68; cause: upstream rewrote the rotation, e94215c5 / 2bbc8c24 /
--   356b3c2e: the Cooldowns (Aff) group, Life Tap under 6% mana, Bane of Agony at 6 s): 2 misses, both near
--   ties: 102.36 Siphon Life over our Bane of Agony (Bane faded 0.18 s after the GCD; the walk stops at a pick ready within
--   EARLY_EXIT) and 144.60 Wrack over our Corruption refresh (remains 1.59 s against the line's 1.5 s); top
--   [siphon_life -> bane_of_agony 1; wrack -> corruption 1], a fresh floor with each disagreement classified; timing fixture
--   re-recorded (76 -> 72 decisions; the off-GCD rows of the new group).
--   SM Ruin 0.89 -> 0.90 (0.904, 94; base 0.894): one Shadow Bolt -> corruption row fewer, nothing in the pack moved but the
--   potion line's text; fixture re-recorded (103 -> 102 decisions).
--   Demonology 0.99 (0.991, 117) and Destruction 0.96 (0.964, 110): identical to base (flip only).
--   Shadow Brand 0.83 -> 0.82 (0.827, 98; base 0.835, 103; LOWERED, traced): 17 misses at both (log casts: Immolate 10 -> 0, Shadow
--   Bolt 31 -> 38, Searing Pain 29 -> 32, Life Tap 20 -> 15; the single-target Immolate line is hidden upstream, so 5 fewer
--   on-GCD decisions and the misses share a smaller whole). By class, base / new: `searing_pain -> X` (oracle's second Searing
--   Pain at a brand landing) 11 / 12, the rest 6 / 5. Traced first divergence, log 5.88 (decision 6): the Searing Pain landing
--   at 5.88 puts the brand up (1293696, 6 charges, `Aura gained`) and wowsims casts Searing Pain again in the same instant,
--   because the "Searing Pain for Brand" variable reads the brand with `auraIsActive includeReactionTime` (a4bb the same;
--   the request's reaction floor 10 ms): checked by rerunning the request at the pin with that flag removed, whose first
--   second cast is gone (4.41, then 15.69) while the rest of the log is still the oracle's. The client shows the aura on
--   landing (owner: game accuracy over wowsims; the gap-5 class, not a kit, translator or helper defect: o.reacted
--   (M.reacted) carries only our own auras' reads and a window under the 0.02 s grain here). All 12 rows (5.88, 18.63,
--   30.49, 43.24, 75.79, 88.05, 100.40, 114.13, 126.00, 137.76, 158.94, 171.67) have `Aura gained` at the same stamp as the
--   second Searing Pain's Casting line. The other 5 (Shadow Bolt -> Searing Pain 14.71, 39.32, 60.00; Shadow Bolt -> Life
--   Tap 46.28; Life Tap -> Searing Pain 72.85) are the a4bb classes, the same kinds in the same counts at base; the
--   three Searing Pain rows are the brand's remains 2.64 / 2.64 / 2.65 s at wowsims's Shadow Bolt against the line's 2.5 s
--   (the belief's brand carries the oracle's own 7.35 refresh, so not traced further: a near tie). Not a regression of this
--   pin.
-- Re-pin 09ff1b358c -> 4348258107 (1.2.0 WLK, L2339; each base reading is the 09ff log on this tree, PUC, same VM; replay
-- flicker 0.00/min in all five, oracle 0.00; requests and APLs unchanged, only the logs move):
--   Affliction 0.96 -> 0.95 (0.956, 68; base 0.969, 64): 3 misses, all DoT edge near-ties of the recorded class: Bane of Agony
--   still up 0.12 s at 52.65 and 0.11 s at 80.01 (wowsims casts Wrack, ours Bane: the walk stops at a pick ready within
--   EARLY_EXIT, Core.lua:37), and Corruption 1.59 s from the line's 1.5 s at 71.06 (Shadow Trance's Shadow Bolt there).
--   The fourth miss at the first reading (0.941, 92.89 Life Tap under 6% mana) was the harness: replay.pools took the
--   log's FIRST pool total (5690, before a pre-pull +379.5 max) so `mana.pct_lo<6` read 6.23% where the pool is 6070 (5.85%);
--   fixed in replay.lua (the last total at or before the pull; no other log's pool moves). Potion line: the seeded 4348 log
--   fires no Major Mana Potion, so rule 13's sampling dropped it; the recipe's `extra` restores it.
--   SM Ruin 0.90 -> 0.88 (0.884, 95; base 0.904, 94; a normal floor, sm-ruin-dpet-ruling.md; cause: the pin 4348258107
--   log: request, APL and DPET code identical, Shadow Bolt now rolls its hit (was the average), so the roll stream moved;
--   rows in the recorded DPET class (CN5, R49, L84) 6 -> 8, class A 1 and class B 2 unchanged; pack unchanged): 11 misses, every one a recorded class (recipe header, R49 and A): Life
--   Tap 32.36 (A, the refill-blind mana belief, as at base); Bane of Agony 123.55 (Amplify Curse + Bane, wowsims's omitted
--   swap) and 148.06 (same, as base 124.53, 149.04); siphon_life and corruption we recast where wowsims's DPET gate does
--   not refresh: Siphon Life 96.58 (wowsims lets it fall at 95.69 and casts it at 100.50) and 161.79-173.06 (5), corruption
--   176.98 and 179.43 (the tail, no recast after their last casts). The new log's rolls move the decision times: 6 Siphon
--   Life rows (base 5; 5 after the fade at 161.39, base 4) and 2 Corruption ones (base 1): the same class, one GCD
--   more each (Corruption's last cast 157.37 fades at 175.37, never recast).
--   Demonology 0.99 (0.991, 117) and Destruction 0.96 (0.973, 110; base 0.964): flip only; their timing fixtures re-recorded.
--   Shadow Brand 0.82 (0.848, 99; base 0.827, 98): flicker bar 0 unchanged. The first reading's one flip (0.33/min, log
--   114.8-115.2, life_tap -> shadow_bolt -> life_tap at the 120.0 world tick) was an engine defect, fixed in Scripts.lua:
--   the cooldowns group's `((target.time_to_die-5)/debuff.bane_of_doom.duration)<1` took the generic time_to_ recheck rule,
--   which read a strict `<` like `<=`, so at the replay's fight_remains of exactly 65.0 its recheck was 0, dropped, and the
--   group was skipped; padded 0.01 as L1935's strict `<`, the group defers and Life Tap holds (WLK-120 round 2).
-- Re-pin 4348258107 -> f93a490633 (1.3.5, REPIN-135-WARLOCK; Phase 1 gear, request otherwise and APL unchanged; replay
-- flicker 0.00/min, oracle 0.00). The worlds' Spirit and pool follow the new logs: with the old gear's Spirit our belief
-- booked 30-52 mana too much a Life Tap (Affliction read 0.919, Demonology 0.949, Destruction 0.945).
--   Affliction 0.95 -> 0.93 (0.935, 62; LOWERED, traced): 4 misses (3 of 68 before) of the recorded class: the walk
--   stops at a pick ready within EARLY_EXIT. Bane of Agony fades 0.11 s after the GCD (28.30), Corruption is 1.59 s from its end
--   against the line's 1.5 s (71.06, 147.13, 165.54); wowsims casts Wrack or Shadow Trance's Shadow Bolt.
--   Demonology 0.99 -> 0.98 (0.983, 117; LOWERED, traced): 2 misses (1 before), both the second Searing Pain in the instant
--   the first lands (5.90; and 153.40, where the brand runs out as it lands): Shadow Brand's includeReactionTime class above.
--   Shadow Brand 0.82 -> 0.86 (0.867, 98): 11 second Searing Pains, 45.37 Life Tap on a low floor (1224 under the truth, the
--   rune's and the potion's rolls) and 122.77 Bane of Agony, Bane of Doom fading 0.11 s after the GCD.
--   Destruction 0.96 -> 0.98 (0.982, 110): 39.40 Life Tap on a low floor (761 under, the same rolls), 163.40 the Immolate
--   refresh at remains 2.00 against Incinerate's 2.00 s. LIVE60 0.2 -> 0.4 (one more 0.2 s tick; not traced, the limit is 6 s).
--   SM Ruin stays at 4348258107 (its recipe's header).
local PACKS = {
    { "warlock_affliction", "Affliction", "Affliction (wowsims.com)", 0.93, 0.2, 0 },
    { "warlock_sm_ruin", "SMRuin", "SM Ruin (wowsims.com)", 0.88, 0.2, 0 },
    { "warlock_demonology", "Demonology", "Demonology (wowsims.com)", 0.98, 0.2, 0 },
    { "warlock_shadow_brand", "ShadowBrand", "Shadow Brand (wowsims.com)", 0.86, 0.2, 0 },
    { "warlock_destruction", "Destruction", "Destruction (wowsims.com)", 0.98, 0.4, 0 },
}

describe("the Warlock wowsims.com packs #slow #wowsims", function()
    -- one block per pack: the replay floor, the pack's own worst idle at 60 (LIVE60, measured), and the brackets
    for _, p in ipairs(PACKS) do
        local spec, world, pack, FLOOR, LIVE60, FLICKER = p[1], W[p[2]], p[3], p[4], p[5], p[6]
        it(pack .. " follows wowsims's casts", function()
            local r, line = ws.gate(pack, hasted(content(spec, world, pack, 60), HASTE[spec]), spec, FLOOR)
            ab.check(r.flicker <= FLICKER, pack, line) -- a bar: recorded in a provider arm (providers spec §4.1)
        end)
        for _, level in ipairs({ 10, 40, 60 }) do
            it(pack .. " stays live at level " .. level, function()
                ws.live(pack, content(spec, world, pack, level), level == 60 and math.max(6, LIVE60) or 6)
            end)
        end
    end
end)
