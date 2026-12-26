-- tests/Forever/wowsims_mage_spec.lua (wowsims packs plan, Task 12): the Mage wowsims.com packs against
-- wowsims/forever's own fights (tests/Forever/wowsims/*.log, MIT) and at three levels.
local ws = require("Forever.helpers.wowsims")
local W = require("Forever.helpers.mage_world")
local ab = require("Game.harness.ab")

local function content(spec, base, pack, level, extra)
    local o = {
        pack = pack,
        level = level,
        talents = ws.header(spec).talents,
        learn = ws.learn("MAGE"),
        race = ws.race(spec),
        gear = ws.gear(spec),
    }
    for k, v in pairs(extra or {}) do
        o[k] = v
    end
    return ws.content(base, o)
end

-- Content `C` with the logged character's spell haste, UnitSpellHaste's percent: the 1.3.5 pin's gear wears two Arcanum of
-- Rapidity (head and legs, 1% cast speed each; every log's GCD 1.47 s = 1.5 / 1.02). Replay-only, as REPLAY's Spirit.
local function hasted(C)
    return setmetatable({
        character = function()
            local c = C.character()
            c.spellHaste = 2
            return c
        end,
    }, { __index = C })
end

-- The replay's: Fireball's and Pyroblast's DoT parts are their own GCD-0 Casting lines {SpellID: 10151 / 18809,
-- Tag: 1}: procs, neither decisions nor casts.
-- Frostfire Bolt's DoT part likewise {1237313, Tag: 1}.
-- (L2382) The full-share builds' Spirit (UnitStat 5, the pack's `spiritRegen`), from each log's Evocation lines: S = the
-- "from regen buffs" gain a second / 15 = 6.25 + Spirit / 8 (Arcane 414.375 and Frost Med 2 x 207.188: S 27.625, Spirit
-- 171; Arcane Fire 416.25: S 27.75, Spirit 172). Replay-only: the loop worlds' regen is another character's.
local REPLAY = {
    arcane = { stats = { [5] = 171 } },
    fire = { procs = { ["10151:1"] = true, ["18809:1"] = true } },
    frostfire = { procs = { ["1237313:1"] = true, ["18809:1"] = true } },
    arcanefire = { procs = { ["18809:1"] = true }, stats = { [5] = 172 } },
    frostmed = { stats = { [5] = 171 } },
}

-- recipe, world content, pack, the replay floor (never lowered except with a named cause, written below), LIVE60:
-- the pack's own worst idle at 60, rounded up to 0.1 s (P8; the L10/L40 brackets keep 6 s, ruling R22).
-- History (before the re-pin):
-- Floors: Arcane 0.780 (46 of 59), Fire 0.794 (50 of 63), truncated; the classification in each recipe's header.
-- Fire raised 0.79 -> 0.84 on 0ce5d1a4 (0.841, 53 of 63): the replay's cooldown end is the log's timestamp, so Fire
-- Blast's three decisions at its cooldown's end agree (the CD_PROBE disagreement in mage_fire.lua's header).
-- Fire 0.84 -> 0.82 on central fix 26 (0.825, 52 of 63): the Pyroblast at the log's 134.01 follows a Mana Citrine
-- (833 mana, off the GCD, unmodelled in the replay) from about 150 mana; it agreed only through the stale forecast
-- slice that showed a 440-mana cast ready at any mana, so ours now shows Scorch waiting on its 150.
-- Arcane 0.77 -> 0.81 on the same fix (0.814, 48 of 59): wowsims's Frostbolts at the log's 93.87 and 132.37, never
-- shown before (the stale slice showed Arcane Blast ready), now shown; the Arcane Blast at 155.07 no longer early.
-- LIVE60 (then): Arcane 0; Fire 12.6, its mana out by 85 s and waiting on Fire Blast's 340, as wowsims's own fight
-- runs dry (its Evocation then on its 8-minute cooldown, which the gate counts as a usable free ability).
-- The loops' flicker (pack_gate FLICKER; 20 fights: Arcane 1.43/min, oracle 1.41; Fire 1.21/min, oracle 0.40). Fire's
-- excess is measured, not fixed: in 3 fights (seeds 1-3), 7 of its 10 first-icon A-B-A flickers are fire_blast >
-- fireball > fire_blast at Fire Blast's cooldown end (the not-ready flag pushes the believed ready time to now +
-- CD_PROBE each settle while the model's own end is nearer: central, mage_fire.lua's header) and 3 combustion > scorch;
-- the 20-fight line's waits [scorch:unknown 148] are the Scorch line's `debuff.fire_vulnerability.remains<5` edge on
-- the modelled (unreadable) target debuff, a candidate not yet measured as flicker.
-- Frostfire (Task FFB): 0.891 (49 of 55), floor 0.89 (mage_frostfire.lua's header); LIVE60 10.8: as Fire's, its mana
-- spent out by about 80 s, it waits on Frostfire Bolt's 314.5 and Fire Blast's 340 (Evocation on its cooldown).
-- Re-pin e2842f0a78 (Task 10; the misses traced in each recipe's header):
-- Arcane 0.81 -> 0.96 (0.966, 56 of 58; both misses the mana gem's restore not believed), LIVE60 0 -> 10.0 (the Deep
-- Arcane list has no cheap filler: mana dry by about 90 s, waiting on Fire Blast's 340; wowsims's own fight idles
-- 96.40 -> 114.40).
-- Fire 0.82 -> 0.97 (0.974, 76 of 78; 70.50 a replay limit (line position), 87.00 untraced), LIVE60 12.6 -> 6.0
-- (measured).
-- Frostfire 0.89 -> 0.96 (0.965, 55 of 57; the mana gem, the `remains<5` line-position edge), LIVE60 10.8 -> 11.8
-- (mana dry from about 87 s, waiting on Frostfire Bolt's 314.5 and Scorch's 150; wowsims's own fight idles about 10 s
-- at 91.6).
-- The replay's flicker rose (Fire 0 -> 2.66/min, Arcane 0.67 -> 1.33): the belief's cooldown probe push (CD_PROBE)
-- shows the filler one poll at each cooldown end, central (gaps.md CQ), fixed by Task 10b (ruling R21): the replay's
-- flicker ceiling (per minute, the last column) guards it, Fire 2.66 -> 0.67; Arcane 1.33 -> 1.33 (the same four
-- flips at the fix's base and after: 121.0, 142.4 / 142.6, 182.8; 142.4 is Fire Blast's end 0.1 s past the GCD's,
-- which the fix does not cover). The 20-fight loops cannot guard it: their presses land on the 0.2 s poll grid, so a 1.5 s GCD ends half a
-- poll off Fire Blast's end and at the frozen polls the GCD has 0.3 s or more left, where the engine keeps the frozen
-- pick; wowsims's casts line the GCD's end up with the cooldown's, 0.1 s after the last frozen poll.
-- Leveling (R22): Arcane L40 6.4 s and Frostfire L10 6.6 s took recipe `leveling` fillers (the recipes' headers).
-- 0.7 re-pin e5a9cd2a2d + CN8 (lane mage, R6, measured on the new logs, steady icons on): Arcane 0.96 -> 0.95 (0.954, 63 of
-- 66; the Arcane Concentration channel-start roll moved the random stream and the logs, 53b0b6a80e: the remaining
-- misses are arcane_blast / arcane_missiles / arcane_wrath -> evocation at its cooldown end, one each); Fire 0.97 ->
-- 0.96 (0.963, 78 of 81; the same cause: Fire takes Arcane Concentration 5/5, Clearcasting lines 20 -> 25, top
-- arcane_missiles -> arcane_blast, fireball -> scorch, pyroblast -> scorch, one each); Frostfire 0.96 kept (0.964, 55
-- of 57; fire_blast -> frostfire_bolt, fire_blast -> scorch). Flicker ceilings 1.4 / 0.7 -> 0.34 (measured 0.33, S:
-- steady icons on by default; the line rounds up) for Arcane and Fire, Frostfire 0. LIVE60 unchanged (Arcane 10.0,
-- Fire 6.2, Frostfire 11.8: re-measured, the same).
-- Re-pin e4ef929e54 (lane mage 0.9): measured, NOT set (READY FOR FLOORS): Arcane decisions 0.938 (60 of 64) against 0.95,
-- Fire 0.918 (67 of 73) against 0.96, Frostfire 0.981 and Frost 0.944 (clear); flicker 0.67/min Arcane and Fire against
-- 0.34. Candidate cause (misses coincide with belief mana ~1.6k under the truth): the preraid Robe of the Archmage and
-- the mana gems' restores are not believed (repin-mage-09-1.md).
-- Re-pin e5a9cd2a2d -> e4ef929e54 floors (lane mage 0.9, R6; with item-restores-09: the Robe of the Archmage and mana
-- gem restores credited, mana-09 CN22, harness-gcd-edge-09; one logged fight a spec, so one measurement):
-- Arcane 0.95 -> 0.96 (0.969, 62 of 64; the restore credit closes the Evocation misses at 32.50 and the Fire Blast
-- at 139.00; left arcane_blast -> evocation at 45.00 / 46.50 run time: `mana.pct_lo<=10` reads the lower bound, lo
-- 503 / 595 against the truth's 725 / 768 of 6108, the belief's lo band under the truth (gap BQ)).
-- Fire 0.96 -> 0.93 (0.932, 68 of 73): fireball -> scorch 4 (log 16.50, 22.50, 63.50, 82.50) are the 70.50 replay
-- limit (line position, mage_fire.lua's header) at 3.0 = 3.0: the new preraid gear's log casts Fire Blast exactly two
-- GCDs before each of those Fireballs, `cooldown.fire_blast.remains>=action.fireball.cast` is true in wowsims at
-- equality and ours reads remains a few microseconds under 3 because the Fireball's Casting line falls later in its
-- timestamp than Fire Blast's did in its own (lines 28/9, 6/4, 10/3, 10/4; the one agreeing Fireball at 76.50 has 6
-- against 10); scorch -> arcane_blast 1 (log 30.00: Arcane Blast's aura gained 13.50, 18 s, remains = cast 1.5 in
-- wowsims; the 87.00 class of mage_fire.lua's header, untraced past the equality). Mana is not the cause (lo 4266 /
-- 3312 / 3283 / 1180 against Fireball's 395). The restore credit fixed 143.00 (fire_blast -> scorch).
-- The 0.93 is kept: the line-position tie is a replay clock limit whose central fix (the log timestamp as the addon
-- clock, ledger L1296) is deferred, after which the batch re-measures and Fire's floor may rise.
-- Frostfire 0.96 -> 1.00 (1.000, 53 of 53: the restore credit). Frost 0.93 -> 0.96 (0.963, 52 of 54; frostbolt ->
-- cone_of_cold 2; 0.944 on the same log before the restore credit, so the credit's).
-- Flicker Arcane and Fire 0.34 -> 0.67 (0.67/min, two flips a fight, the same before the restore credit): every flip
-- is an A-B-A whose B is the cast wowsims presses at that poll (the replay's flip count takes no presses): Arcane
-- arcane_missiles at log 100.60 and 149.00 (Missile Barrage gained 100.50 / 148.90 on the new log, pressed 100 ms
-- later; fire_blast shown before it and during the channel), Fire pyroblast at log 15.00 (shown the poll before the
-- press, combustion during the GCD before and the cast after) and fire_blast at log 179.10 (Clearcasting's free Fire
-- Blast on a dry pool, scorch waiting before and after). The cause is a replay flicker-metric artefact, not jitter:
-- wowsims presses B inside the next tick (the loops' flips() excuses that through run.pressed; a replay passes no
-- presses). The interim 0.67 ceiling stands until lane replay-flips-09 (ledger L1296) fixes the metric centrally;
-- the batch then re-measures and restores the ceiling: 0.67 -> 0 (Arcane and Fire 0.00/min measured at the batch),
-- replay-flips-09 ade4d6379 (a flip whose middle icon wowsims casts before the next tick is excused, L1317). LIVE60 kept (measured Arcane 8.4 under 10.0, Fire 6.2,
-- Frostfire 11.8, Frost 6.0).
-- Re-pin e4ef929e54 -> ab0f00e4fc (lane repin-ab0f-mage, R6; the new preraid gear, wowsims #1085/#1090, wears 6
-- pieces of Sorcerer's Regalia, whose 4-piece Sudden Insight restores 200 mana at random on a cast: not modelled, owner
-- L1397; the same decisions with and without the ambiguous-crit rule e0804ba84):
-- Arcane 0.96 -> 0.98 (0.983, 59 of 60): arcane_wrath -> evocation at log 32.00, `mana.pct_lo<=10` on lo 595 against
-- the truth's 695 (10% = 651): the belief 200 under from the Sudden Insight at 9.01, half recovered by then.
-- Fire 0.93 -> 0.97 (0.974, 76 of 78): two equality ties at the decision instant, the 30.00 / 70.50 class of
-- mage_fire.lua's header: 52.00 fireball -> arcane_blast (Arcane Blast's aura has exactly the 1.5 s cast left), 58.00
-- fireball -> scorch (Fire Blast's cooldown exactly Fireball's 3.0 s cast).
-- Frostfire 1.00 -> 0.96 (0.963, 52 of 54): 32.50 frostfire_bolt -> scorch and 61.50 fire_blast -> scorch, Fire
-- Vulnerability exactly 5.000 s from its expiry at the decision (the belief agrees to 1 us). Scorch's `remains<5`
-- recheck is 0.010 s away (Scripts.lua `<` pad), within the 0.2 s early exit (Core.lua:974), so the higher Scorch line
-- ends the walk; wowsims evaluates at the instant (false). Not an exact-equality tie in game: Scorch shows whenever FV
-- has remains in (5, ~5.2], by design "ready within 0.2 s". The replay meets it at exact 5.000 because wowsims's casts
-- sit on a 0.5 s grid; the new gear re-times the fight onto it.
-- Frost 0.96 kept (0.966, 56 of 58; frostbolt -> cone_of_cold 2, the old log's class). LIVE60 kept (measured Arcane
-- 8.4, Fire 6.2, Frostfire 11.8, Frost 6.0).
-- Trinket fix d868ecf6f (L1960, FABLE-FOR-OWNER 2026-11-26, fable-trinket-flash-decision.md): a `use_items,use_off_gcd=1`
-- line's flag now reaches the trinkets it walks. Before, the trinket waited out the GCD while the later
-- `combustion,use_off_gcd=1` line read ready, and at 0.2 s left the early exit gave slot 1 back to the trinket: a
-- now<->next swap with no fact. Fire: now flashes and swaps 0.33 -> 0.00/min, flashes 0.67 -> 0.00, tick agreement
-- 0.895 unchanged; decisions and floors unchanged. Timing fixtures re-recorded (in:grain -> early), two row classes:
-- trinkets (Fire eye_of_the_beast log 13.50 -1.4, Frostfire 9.00 -1.3): the flag now reaches the item, so it shows
-- ready during the GCD, and wowsims presses it at its GCD's end (generator rule 7, tools/wowsims/apl.lua: use_off_gcd=1
-- is the documented deviation from wowsims's GCD wait). Off the GCD per the wowsims pin ab0f00e4fc: its logs cast every
-- item with `GCD = 0s` (mage_fire.log 301/305), and Items.lua's `gcd = "off"` comes from the pin's db.json; no live
-- capture yet (L1973). Direct lines (Fire combustion -1.4): its own use_off_gcd=1 line already read ready from log
-- 12.10 at base; the swap poll broke timing.lua's b streak, so b read 0 (an existing early reading the swap hid).
-- Frostfire tick agreement 0.839 (0.848 before gear-1's trinket line; this fix leaves it) is a record, no floor (ruled
-- FABLE-FOR-OWNER, L1931): its 8 disagreeing ticks (harness 12.60-14.00 = log 6.10-7.50) fall in the fifth Scorch's
-- cast (log 6.00-7.50), where we show the trinket from the cast's first poll, waiting out the cast, on the Fire
-- Vulnerability stack projected to the cast's end, through the landing poll; wowsims reads that stack with
-- includeReactionTime (the request's 100 ms), presses Fire Blast at 7.50 and the items at its GCD's end, 9.00
-- (mage_frostfire.log 198-225). The generator drops includeReactionTime by rule (apl.lua rule 5).
-- Re-pin ab0f00e4fc -> a4bb3482df (lane rp-small, R6, the new logs): Arcane 0.98 kept (0.984, 63 of 64; arcane_missiles ->
-- evocation 1), Fire 0.97 -> 0.95 (0.951, 77 of 81: fireball -> arcane_blast at 52.00, fireball -> scorch at 58.00 and
-- 94.00 are the equality ties of mage_fire.lua's header class, Fire Blast cast exactly 3.0 s (two GCDs) before each
-- Fireball, `cooldown.fire_blast.remains>=action.fireball.cast` true in wowsims at equality; fire_blast ->
-- arcane_missiles 1 at the Evocation's window, log 64.00-70, untraced: no Casting line inside it to anchor the tie),
-- Frostfire 0.96 -> 1.00 (1.000, 55 of 55), Frost 0.96 -> 0.98 (0.982, 55 of 56; frostbolt -> cone_of_cold 1).
-- Flicker 0 on all four (measured). LIVE60 Arcane 4.4, Fire 7.0, Frostfire 11.8, Frost 6.0 (limits unchanged; Arcane under).
-- FLOOR-1, cause L2172 (the replay parses the logs' boosted regen lines: Evocation's ticks were dropped): Fire 0.95 ->
-- 0.96 (0.963, 78 of 81: the fire_blast -> arcane_missiles miss in the Evocation window, log 64.00-70, is gone); Arcane
-- 0.984, Frostfire 1.000, Frost 0.982 unchanged (tick agreement Arcane 0.762 -> 0.796, Fire 0.832 -> 0.861, Frostfire
-- 0.890 -> 0.946: records, no floor). Flicker 0 on all four.
-- Re-pin a4bb3482df -> 09ff1b358c (1.1.0, lane MP). Same-VM readings (PUC, decisions on-GCD; the a4bb logs on
-- origin/integ/1.1.0, then the new): Arcane 0.984 (64) -> 0.985 (65; arcane_wrath -> fire_blast 1), Fire 0.963 (81) -> 0.961
-- (77; fireball -> scorch 2, fireball -> arcane_blast 1: the equality-tie class above), Frostfire 1.000 (55) -> 1.000 (55),
-- Frost 0.982 (56) -> 0.964 (56). Tick agreement (records, no floor): Arcane 0.796 -> 0.847, Fire 0.861 -> 0.882, Frostfire
-- 0.946 -> 0.894, Frost 0.941 -> 0.927. The packs' text is unchanged but its data line (the APL, talents and gear are the same
-- at both pins; the logs' pools 6018 -> 6108 and 6513 -> 6618 and the regen tick are the pin's). Arcane 0.98, Fire 0.96 and
-- Frostfire 1.00 kept.
-- Frost 0.98 kept (0.982, 55 of 56: frostbolt -> cone_of_cold at log 13.05, the old class, an impact-time Winter's Chill
-- stack; 43.5 and 86.0 are gone). The flip first read 0.964 (54 of 56) with a new frostbolt -> evocation at log 60.55
-- (wowsims casts its Evocation, `mana.pct_lo<=5`, at 63.05 now, one Frostbolt later than at a4bb; its mana at 60.55 is 354.5,
-- 5.8% of 6108, the line 305.4). Traced (MP-B, per poll): the pack reads lo, and lo was the dearest yes's cost, Frostbolt's
-- 247.0 after the Cone of Cold at 59.05 (+ regen: 269.3), because the Frost world knew no mana ability costing 305.4-354.5.
-- Cause helper (mage_world.lua's Frost kit lacked Fire Blast, which a level-60 Mage knows and the Arcane, Fire and Frostfire
-- kits list): with it the client answers Fire Blast's 340 usable at log 59.9 (truth 343.7), lo pins to 343.1 and the line
-- agrees. Before that lo stood 294.3 under the truth from the restores at log 15.55 (the Ruby's and the Robe's floors,
-- mid - spread, against rolls 69.3 over the mids) and a range rule miss on the other side remains: hi 43.6 under the truth
-- from Sudden Insight's +200 at log 41.06 (450554, unmodelled per owner L1396 / L1397; the same at a4bb, 43.5) until the
-- Fire Blast pin; no decision here reads hi (MP-B report: proposed ledger line).
-- Frostfire's fixture row at log 47.5 (frostfire_bolt) now carries a forecast offset 11.621 (and the fire_blast at 50.0 8.392), no
-- on-GCD miss: the belief there is 123.8 under (est 659.0, truth 782.8) = the Robe's 594.8 against its 500 and the Ruby's
-- 1128.9 against its 1100 (+94.8 +28.9). Inferred from that equality: the forecast crosses the Evocation line one cast early.
-- Not traced inside the forecast. timing.lua's poll now restarts a run only on a poll a tick earlier (the new Arcane log hit
-- two microsecond inversions that dropped every row before them: Fire Blast 8.570 late, never 45).
-- Re-pin 4348258107 -> f93a490633 (1.3.5, REPIN-135-MAGE, R6; the new logs: every gear set takes two Arcanum of Rapidity, so
-- the GCD is 1.47 s; UnitSpellHaste answers 2 in every replay, `hasted` above). LuaJIT, decisions on-GCD, old -> new log:
-- Arcane 1.000 (65) -> 1.000 (60), 0.98 -> 1.00. Flicker 0 -> 0.34 (0.33, one flip at log 131.6-132.0, two facts 0.34 s apart:
-- Arcane Blast's charge fades at 131.54, its price 364 -> 182, and the icon turns from Fire Blast to it; wowsims's Mana Citrine
-- gives 868 at 131.88 and the icon turns back). Tick agreement 0.818 -> 0.754 (a record): the old class, more of it on a fight dry
-- from 80 s: Missile Barrage's roll at our cast's end, and a wait for Fire Blast's 340 that the charge's fade ends early.
-- Fire 0.962 (79) -> 0.974 (76), 0.96 -> 0.97 (Fire Blast's line now asks for 0.2 s or less of its cooldown): 32.82
-- arcane_missiles -> arcane_blast, 139.41 fireball -> scorch on a pool at 395-397 against Fireball's 395.
-- Frostfire 0.982 (55) -> 1.000 (57), 0.98 -> 1.00: the fire_blast -> evocation above is not in the new fight.
-- Frost 0.983 (60) -> 0.952 (62), 0.98 -> 0.95 (new talents too, 203205-3-053500031121331251): all three misses Winter's
-- Chill booked at the Frostbolt's cast end, 0.3 s before its landing (L2365 b): 10.28 and 69.10 believed 5, the log 4;
-- 55.37 believed 4, the log 5 (the Cone before it wiped the flying bolt's stack too, wowsims's lands after it). Not the
-- kit's to mend: `startsAtLanding` reads the old stacks down in flight (0.871); the belief needs a landing-time write.
-- Frost Med 0.952 (63) -> 0.917 (60), 0.95 -> 0.91: the same three, 100.63 likewise, and 74.00 frostbolt -> evocation: `mana.pct_lo<=5`
-- on lo 304 against the truth's 306, the line 305.4 (a low-mana test reads the floor, L2316).
-- Arcane Fire 0.923 (78) -> 0.892 (74), 0.92 -> 0.89: six pyroblasts of the recipe's reaction-time class (8.94, 23.76, 46.40,
-- 67.64, 91.01, 152.60; five before), and 53.76 / 55.23 arcane_blast -> evocation: `mana.pct_lo<=10` (687) on lo 636 / 595, the truth
-- 952 / 818, est 1032 / 897: the Major Mana Potion's roll (1350-2250) leaves the floor under (L2316). Before replay.lua's
-- manaRegen left Evocation's ticks out of the idle rate it read 0.919 on a pool up to 370 over the truth.
-- LIVE60 re-measured, limits kept: Arcane 10.0, Fire 6.8, Frostfire 10.6, Frost 1.4 (the new talents), Arcane Fire 3.6, Frost Med 2.8.
-- LANDING-135 (L2365 b: Winter's Chill counted at the bolt's landing, in the belief and the forecast; default, shipped, bands
-- and live alike): Frost 0.952 (62) -> 1.000, 0.95 -> 1.00; Frost Med 0.917 (60) -> 0.983, 0.91 -> 0.98 (74.00 frostbolt ->
-- evocation left, L2316). Tick agreement 0.948 -> 0.986 and 0.911 -> 0.961 (live 0.899 -> 0.986, 0.864 -> 0.962).
-- Frost Med's LIVE60 2.8 -> 6.2, traced: its bolts fly now (mage_world FLIES, from 8 yd: 4.0 before the mend) and the fight's
-- presses move, so the 120 s end on a dry pool: 115.2-121.4 waits from 84 mana to 264 for a Frostbolt's 260, as wowsims does
-- (its log 124.74-131.14: 6.4 s from 75 to 262, and 6.5 s before every bolt after). Frost 1.4 -> 3.0, the same wait (wowsims's 7.0).
local PACKS = {
    { "mage_arcane", "Arcane", "Arcane (wowsims.com)", 1.00, 10.0, 0.34 },
    -- LIVE60 6.0 -> 6.2 (CN8 D2): the same dry-pool wait for Scorch (96.4-102.4 s, mana 49-153), one poll longer on
    -- the re-timed fight
    -- LIVE60 6.2 -> 7.0 (harness-timing, cause harness: the world charges a cast bar at its landing, L1383): the
    -- Arcane Blast pressed at 36.4 lands at 37.9 after its charge from 19.1 ran out (37.1), so it pays 182, not the
    -- press's 364; the re-timed fight (52 -> 57 presses) meets the same dry-pool Scorch wait at 105.6-112.4 (mana 28-150).
    -- That wait sits on the belief's mana band, not on the world alone: see the Mage mana lo-above-truth deferral (L1499)
    { "mage_fire", "Fire", "Fire (wowsims.com)", 0.97, 7.0, 0 },
    -- Frostfire 1.00 -> 0.98 (CORE-REGEN-LOOPS, L2349 whole-step mana floor; local LuaJIT, base integ a7ecee450 1.000
    -- (55), head 0.982 (54 of 55): fire_blast -> evocation 1): CAUSED by the lane, ACCEPTED (controller 12-19, L2316
    -- class, frost-flicker-ruling A reasoning). Log 48.50 (replay
    -- 52.6): a Frostfire Bolt (314.5) runs from 52.5; the floor is one 1.541 client step under base (716.86 vs 718.40,
    -- est 943.40, the truth 916.98) and `mana.lo<action.pyroblast.cost` (440) read at the cast's end falls under 440
    -- (derived: lo + ~37 regen - 314.5, about 1 under; base about 0.5 over): Evocation early on lo, a LOW mana test on
    -- lo (L2316), the truth there about 640. No lo over the truth; the floor stands ~200 under it (the restores, above)
    { "mage_frostfire", "Frostfire", "Frostfire (wowsims.com)", 1.00, 11.8, 0 },
    -- Frost (new pack, 2026-11-12, R6 first measurement): 0.93 (0.934, 57 of 61; the recipe's header names the misses),
    -- LIVE60 6.0 (the 6 s bar: 6.0 measured, L10 0.2, L40 0.0), flicker 0 (0.00/min measured). LIVE60's cause (traced
    -- 2026-11-13): a dry-pool wait for Frostbolt (117.2-123.0 s; the client answers it unusable, the mana under its
    -- cost), Evocation cooling (424 s left) and Cold Snap spent, as Fire's Scorch wait. Arcane L10/L40 0.4 -> 0.2 s
    -- (47 -> 48, 53 -> 54 presses): Arcane Wrath's learn levels (25/36/48/60) entered learn_mage.lua with this pack;
    -- without those four lines the numbers are forever's again (measured)
    { "mage_frost", "Frost", "Frost (wowsims.com)", 1.00, 6.0, 0 },
    -- Arcane Fire (new pack, MAGE-AF L2360, first measurement at 4348258107): 0.92 (0.923, 72 of 78), every miss named
    -- in mage_arcane_fire.lua's header (5 pyroblast: wowsims's reaction-time read of Heating Up recasts a 6 s Pyroblast
    -- at the instant the Heating Up one lands, rule 5; 1 scorch -> arcane_blast: the Arcane Blast aura's exactly 1.5 s
    -- left against the 1.5 s cast, the equality-tie class). Measured after the replay's casting-rate fix (MAGE-AF,
    -- replay.lua manaRegen: a full casting share read the casting tick a float bit over the idle one, rate 0; 0.859 with
    -- five arcane_blast -> evocation before). LIVE60 3.6 (L10 0.0 with the recipe's Fireball-until-Scorch leveling line,
    -- 6.4 without it; L40 0.4); flicker 0 (measured)
    { "mage_arcane_fire", "ArcaneFire", "Arcane Fire (wowsims.com)", 0.89, 3.6, 0 },
    -- wowsims's Frost Med build (FrostMedBuild talents, mage_frost_med.lua, no pack of its own) through the Frost pack
    -- on its own world (mage_world FrostMed: the log's pool, all the spirit part while casting) (MAGE-AF, first
    -- measurement): 0.95 (0.952, 60 of 63), all three the impact-time Winter's Chill class (the belief adds a stack at
    -- the Frostbolt's cast end, wowsims at its landing about 0.3 s later): frostbolt -> cone_of_cold at log 10.55 and
    -- 92.55 (ours one stack ahead for 0.3 s); cone_of_cold -> frostbolt at 78.55 (the belief reads 4 stacks from 70.70,
    -- the log 5 from 70.85: at the Cone at 59.05 a Frostbolt completes, ours stacks it before the Cone wipes it, wowsims's
    -- lands after it at 59.35, so the belief stays one behind until the next Cone; at Frostbolt ends the forecast adds the
    -- completing bolt and agrees, at Evocation's end at 78.55 none completes). LIVE60 2.8 (8.8 on the Frost Incin world,
    -- whose truth kept half the spirit part while casting and ran dry), L10 0.2, L40 0.2; flicker 0 (measured)
    { "mage_frost_med", "FrostMed", "Frost (wowsims.com)", 0.98, 6.2, 0, "Frost (wowsims.com) on Frost Med" },
}

describe("the Mage wowsims.com packs #slow #wowsims", function()
    -- one block per pack: the replay floor, the brackets (6 s; L60 the pack's own LIVE60 when higher)
    for _, p in ipairs(PACKS) do
        local spec, world, pack, FLOOR, LIVE60, FLICKER = p[1], W[p[2]], p[3], p[4], p[5], p[6]
        local label = p[7] or pack -- a build replayed through another's pack names its build
        it(label .. " follows wowsims's casts", function()
            local r, line = ws.gate(label, hasted(content(spec, world, pack, 60)), spec, FLOOR, REPLAY[p[2]:lower()])
            ab.check(r.flicker <= FLICKER, label, line) -- a bar: recorded in a provider arm (providers spec §4.1)
        end)
        for _, level in ipairs({ 10, 40, 60 }) do
            it(label .. " stays live at level " .. level, function()
                ws.live(label, content(spec, world, pack, level), level == 60 and math.max(6, LIVE60) or 6)
            end)
        end
    end
end)
