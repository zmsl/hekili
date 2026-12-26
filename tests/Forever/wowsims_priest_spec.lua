-- tests/Forever/wowsims_priest_spec.lua (wowsims packs plan, Task 14): the Priest wowsims.com packs against
-- wowsims/forever's own fights (tests/Forever/wowsims/*.log, MIT) and at three levels.
-- Lane gear-2: Shadow's timing fixture gains the pre-pull Headmaster's Charge row (-3.00, scope): the staff is
-- registered (Shared Items.lua) and the pack names it; every other row unchanged.
local ws = require("Forever.helpers.wowsims")
local W = require("Forever.helpers.priest_world")

local function content(spec, base, pack, level, extra)
    local o = {
        pack = pack,
        level = level,
        talents = ws.header(spec).talents,
        learn = ws.learn("PRIEST"),
        race = ws.race(spec),
    }
    for k, v in pairs(extra or {}) do
        o[k] = v
    end
    return ws.content(base, o)
end

local REPLAY = {}

-- recipe, world content, pack, the replay floor (the first clean run's, never lowered), LIVE60: the pack's own worst
-- idle at 60, rounded up to 0.1 s (P8; the L10/L40 brackets keep 6 s, ruling R22).
-- Re-pin e2842f0a78 (Task 11): Shadow 1.00 -> 1.00 (1.000, 85 of 85; the new log's gear moves no decision, with Greater
-- Blessing of Wisdom at rank 1 or at the top rank, R25), replay flicker 0.67/min before and after, LIVE60 1.8 -> 1.8.
-- Smite 0.93 -> 0.93 (0.932, 41 of 44 before and after; the log is unchanged, R25's top-rank blessing), replay flicker
-- 1.00/min before and after, LIVE60 0.2 -> 0.2.
-- Re-pin e5a9cd2a2d -> e4ef929e54 (Priest lane): both floors hold, Shadow 1.00 (1.000, 86 of 86), Smite 0.93 (0.932, 41 of
-- 44), LIVE60 1.8 / 0.2 unchanged. The new logs differ (Shadow 640 lines, Smite 96) with no kit record, APL or request change;
-- the upstream cause of the shifted log lines is not traced (no floor moved on it). Timing fixtures re-recorded.
-- Re-pin ab0f00e4fc -> a4bb3482df (lane rp-small): the Smite pack is dropped (upstream deleted its build, owner 2026-11-28);
-- its replay floor 0.93, ready floor { 0.70, 11 } and LIVE60 0.2 went with it. Shadow 1.00 kept (1.000, 86 of 86), LIVE60 1.8.
-- L2320 (the translator's queue-window term on Inner Focus, the off-GCD first member of a strictSequence): fixture exact;
-- replay flicker 0.00 -> 0.67/min (ungated): two one-poll flips, 6.20 shadow_word_pain and 9.20 shadow_word_death ->
-- inner_focus -> back, the pick 0.30 s from ready (the walk's EARLY_EXIT 0.2 against wowsims's 0.4 window, ENG-QW)
-- (the readings above at 09ff1b358c). At 4348258107 (merged with integ/1.2.0's re-pin, LuaJIT, LJ_JIT=off) the term moves
-- one fixture row, Inner Focus 4.50 first shown -1.30 -> -0.30 s (inside the 0.4 s window); replay agreement 0.961 ->
-- 0.968, flicker 0.00 -> 0.33/min (ungated; the one flip not located)
-- L2374 (TIMING-130, step 1: a `<=` time limit's recheck lands inside it): 0.968 -> 0.961, flicker 0.33 -> 0.00/min: the
-- line shows through the whole GCD now, where a rounding error had hidden it at about half the polls
-- FLOORS 1.2.0 (L2356, controller ruling shadow-regen-bisect.md): the Shadow replay's mana lo over the truth (max 68.87
-- on the tip) is a HARNESS defect, no floor move: the replay answers the regen read with ticks under Dark Inspiration
-- (M.manaRegen's modal tick) and the belief applies Dark Inspiration again; raised by the 4348 log re-pin 63309b5cd, no
-- code regression. In game the belief stores only reads with Dark Inspiration down. Fix: 1.2.1 replay row (DI-free ticks)
-- Re-pin 4348258107 -> f93a490633 (REPIN-135-PRIEST): 1.00 holds (1.000, 84 of 84), replay agreement 0.961 -> 0.971,
-- flicker 0.00, LIVE60 1.8 kept (0.0 read); the replay starts out of Shadowform, which the log casts at -60 s
local PACKS = {
    { "priest_shadow", "Shadow", "Shadow (wowsims.com)", 1.00, 1.8 },
}

describe("the Priest wowsims.com packs #slow #wowsims", function()
    -- one block per pack: the replay floor (measured on the first clean run, never lowered), the brackets (6 s; L60
    -- the pack's own LIVE60 when higher)
    for _, p in ipairs(PACKS) do
        local spec, world, pack, FLOOR, LIVE60 = p[1], W[p[2]], p[3], p[4], p[5]
        it(pack .. " follows wowsims's casts", function()
            local C = content(spec, world, pack, 60)
            local character = C.character
            function C.character() -- out of Shadowform: the log's pre-pull casts it
                local c = character()
                c.form = 0
                return c
            end
            ws.gate(pack, C, spec, FLOOR, REPLAY[p[2]:lower()])
        end)
        for _, level in ipairs({ 10, 40, 60 }) do
            it(pack .. " stays live at level " .. level, function()
                ws.live(pack, content(spec, world, pack, level), level == 60 and math.max(6, LIVE60) or 6)
            end)
        end
    end
end)
