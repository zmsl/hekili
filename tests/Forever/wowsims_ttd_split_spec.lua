-- tests/Forever/wowsims_ttd_split_spec.lua (lane a-ttd, owner rule L1902): which remaining-time term each generated
-- pack line reads. Target-bound lines (value lost if this target dies first: DoTs, debuffs, a cast landing on it, a
-- combo-point dump) read target.time_to_die; fight-length lines (cooldowns, potions, mana, buffs of ours) keep
-- fight_remains. A re-pin that changes a count is adjudicated (fable-ttd-unclear-decision.md), not absorbed.
local PACKS = {
    -- pack file = { target.time_to_die, fight_remains } occurrences in its emitted (non-comment) lines
    -- Balance: Innervate's 380 s claim and its X2 known term (`fight_remains_known` counts as a fight term), R20a retired;
    -- re-pin a4bb3482df (RP-DRU f6c8e9f23; the translator's classes, adjudication pending with the controller): the
    -- three DoT refresh lines (Moonfire at <=2.5 s, Moonfire and Insect Swarm at >8 s) apply a target aura: T;
    -- Hurricane's `active_enemies>=3&fight_remains<14` (no target aura): F, and it never fires while the fight's length is
    -- unknown (fight_remains reads 3600 with several enemies and no time-to-die estimate)
    -- re-pin 09ff1b358c (DRU-110): upstream's new list drops Innervate's 380 s branch and the fight_remains<14
    -- Hurricane line; the three DoT lines stay T
    ["Hekili_Druid/APLs/Balance (wowsims.com).simc"] = { 3, 0 },
    -- lane FMT: its 3 swap lines read target.time_to_die; re-pin a4bb3482df (RP-DRU dc388431f, b1f74bce3; the
    -- translator's classes, adjudication pending): Rake's line reads the target's
    -- (`target.time_to_die>settings.rake_min_fight_left`, as wowsims's timeUntilTargetDies; T stays 8), the short-fight term `(time+fight_remains)` is inlined 12 times (was 8: the new
    -- Howling and Ferocity builder terms carry it) and Innervate's mana cooldown line reads `fight_remains_known&
    -- fight_remains>=settings.mana_cooldown_min_fight_left` (was `fight_remains>=15`): F, fight-length
    ["Hekili_Druid/APLs/Feral (wowsims.com).simc"] = { 8, 14 },
    -- the turrets' F (re-pin 09ff1b358c, HUN-C/HUN-D, L2234): the Aimed Shot "mana behind" line,
    -- `fight_remains_known&mana.pct_lo<(((fight_remains/(time+fight_remains))-0.2)*100)`: our mana against the fight's
    -- remaining share (mana: fight-length, F by L1902's own list)
    ["Hekili_Hunter/APLs/Beast Mastery Turret (wowsims.com).simc"] = { 0, 3 },
    ["Hekili_Hunter/APLs/Marksmanship Turret (wowsims.com).simc"] = { 0, 3 },
    ["Hekili_Hunter/APLs/Survival Turret (wowsims.com).simc"] = { 0, 3 },
    -- MAGE-AF (L2360): the last Arcane Blast line, wowsims's `remainingTime` in its mana-share test,
    -- `mana.pct_lo>=((0.2+((fight_remains/1)*0.013))*100)`: our mana against the fight's length, F by L1902
    ["Hekili_Mage/APLs/Arcane Fire (wowsims.com).simc"] = { 0, 1 },
    -- the Rogues' F: Slice and Dice, and the L4 Gnome Eureka hold (cooldown alignment) on 21 lines a pack (SET-D: two
    -- of them the Use Backstab lines, Backstab and keeping Hemorrhage up); 23 -> 25 at 2ba0dc8425 (ROGUE-REPIN): Thistle
    -- Tea's line gains wowsims's two `remainingTime<=20s` terms (`fight_remains<=20`; our energy consumable: fight-length,
    -- F by L1902, as the ROGUE-REPIN review M3 confirms); T 2 -> 4 at 90ac634298 (ROGUE-112): Death Mark's new
    -- `not Fight About to End` (`!(target.time_to_die<=6)`, its debuff on the target) and Eviscerate's (the target's points)
    ["Hekili_Rogue/APLs/Assassination (wowsims.com).simc"] = { 4, 25 },
    ["Hekili_Rogue/APLs/Combat (wowsims.com).simc"] = { 4, 25 },
    ["Hekili_Rogue/APLs/Subtlety (wowsims.com).simc"] = { 4, 25 },
    ["Hekili_Warlock/APLs/Affliction (wowsims.com).simc"] = { 10, 1 }, -- 1.1.0 WLK (09ff1b358c): the rewrite dropped the Doom-gated and Frozen Heart lines' fight_remains reads
    ["Hekili_Warlock/APLs/Demonology (wowsims.com).simc"] = { 9, 2 },
    ["Hekili_Warlock/APLs/Destruction (wowsims.com).simc"] = { 12, 2 },
    ["Hekili_Warlock/APLs/SM Ruin (wowsims.com).simc"] = { 1, 1 },
    ["Hekili_Warlock/APLs/Shadow Brand (wowsims.com).simc"] = { 8, 2 }, -- 1.1.0 WLK: the Immolate line is hidden upstream
    -- the Warriors' F: 5 each from gear-1's Blackhand's Breadth lines (cd_trinkets; an item line is fight-length, L1902 point 3)
    -- Arms 20 -> 22 at a4bb3482df (RP-WAR): the new berserker_stance_recklessness strict sequence repeats Recklessness's
    -- own cooldown-alignment claim (a cooldown of ours: fight-length, L1902); Fury 2H as Fury (the same lines)
    ["Hekili_Warrior/APLs/Arms (wowsims.com).simc"] = { 0, 22 },
    ["Hekili_Warrior/APLs/Fury (wowsims.com).simc"] = { 0, 22 },
    ["Hekili_Warrior/APLs/Fury 2H (wowsims.com).simc"] = { 0, 22 },
}

local function count(s, term)
    local n, i = 0, 1
    while true do
        local a, b = s:find(term, i, true)
        if not a then
            return n
        end
        n, i = n + 1, b + 1
    end
end

describe("the generated packs' remaining-time terms (owner rule L1902)", function()
    it("read target.time_to_die on target-bound lines, fight_remains elsewhere: 63 / 173", function()
        local got, want, t, f = {}, {}, 0, 0
        local p = assert(io.popen("ls src/Hekili_*/APLs/*"))
        for path in p:read("*a"):gmatch("[^\n]+") do
            local file = assert(io.open(path, "rb"))
            local text = file:read("*a")
            file:close()
            local body = {}
            for line in text:gmatch("[^\n]+") do
                if not line:match("^#") then
                    body[#body + 1] = line
                end
            end
            local s = table.concat(body, "\n")
            local pair = { count(s, "target.time_to_die"), count(s, "fight_remains") }
            if pair[1] + pair[2] > 0 then
                got[path:sub(5)] = pair
                t, f = t + pair[1], f + pair[2]
            end
        end
        p:close()
        for k, v in pairs(PACKS) do
            want[k] = v
        end
        assert.are.same(want, got)
        assert.are.same({ 63, 173 }, { t, f }) -- 172 -> 173: Arcane Fire (MAGE-AF); 189 -> 185: Balance at 09ff1b358c (DRU-110); -> 163 with Warlock (wlk-110); -> 172 with Hunter (hun-110); T 57 -> 63 Rogues at 90ac634298 (ROGUE-112)
    end)
end)

-- X2 review M2: rule 10 drops a line's guards silently where, guarded, the line could never read true while the time is
-- unknown; this pins which long claims (over M.TTD_LONG s) ship without their known term, so a re-pin sees a change.
describe("the generated packs' long time-to-die claims left unguarded (X2, rule 10)", function()
    it("are the Warriors' racial and trinket alignment lines only", function()
        local long = require("tools.wowsims.apl").TTD_LONG
        local KNOWN = { fight_remains = "fight_remains_known&", ["target.time_to_die"] = "target.ttd_known&" }
        local got = {}
        local function scan(name, action, crit, read)
            local r = read:gsub("%.", "%%.")
            for _, shape in ipairs({ "()" .. r .. ">=?(%d+)", "()(%d+)<=?" .. r, "()!%(" .. r .. "<=?(%d+)%)" }) do
                for at, n in crit:gmatch(shape) do
                    if tonumber(n) > long and crit:sub(at - #KNOWN[read], at - 1) ~= KNOWN[read] then
                        got[#got + 1] = name .. " " .. action .. " " .. read .. ">" .. n
                    end
                end
            end
        end
        local p = assert(io.popen("ls src/Hekili_*/APLs/*wowsims.com*"))
        for path in p:read("*a"):gmatch("[^\n]+") do
            for line in io.lines(path) do
                -- every line: a list's first (`=`, no `/`) and a `value=` line too, scanning all after the action
                local action, crit = line:match("^actions[%w_.]*%+?=/?([%w_]+),(.*)$")
                for read in pairs(crit and KNOWN or {}) do
                    scan(path:match("([^/]+) %(wowsims"), action, crit, read)
                end
            end
        end
        p:close()
        table.sort(got)
        assert.are.same({
            "Arms blackhands_breadth fight_remains>310",
            "Arms blackhands_breadth fight_remains>320",
            "Arms elunes_light fight_remains>195",
            "Fury 2H blackhands_breadth fight_remains>310",
            "Fury 2H blackhands_breadth fight_remains>320",
            "Fury 2H elunes_light fight_remains>195",
            "Fury blackhands_breadth fight_remains>310",
            "Fury blackhands_breadth fight_remains>320",
            "Fury elunes_light fight_remains>195",
        }, got)
    end)
end)

-- Acceptance 3 (Fable): with the time to die unknown (3600: no estimate, or the library off) each switched line shape
-- reads as it did on fight_remains, which counts an unknown 3600 down through the look-ahead while
-- target.time_to_die keeps it.
describe("a switched line shape at an unknown time to die", function()
    local headless = require("Game.harness.headless")
    local wl = require("Forever.helpers.warlock_world")
    local SHAPES = {
        "fight_remains<=1", -- Feral's end-of-fight Bite (rule 0)
        "fight_remains<8", -- Feral's Bite over Rip
        "fight_remains>=(8+1)", -- Feral's Rip
        "fight_remains>6", -- Feral's Rake
        "!(fight_remains<=6)", -- the Rogues' Rupture
        "fight_remains<=6", -- the Rogues' Eviscerate
        "fight_remains>12", -- the Warlocks' flat DoT lines
        "fight_remains>=60", -- SM Ruin's Bane of Doom
        "fight_remains>debuff.bane_of_doom.duration", -- the DoT and Bane lines
        "fight_remains<debuff.bane_of_doom.duration", -- Amplify Curse
        "((fight_remains-5)/debuff.bane_of_doom.duration)<1", -- the cooldowns gate
        "(action.shadow_bolt.cast+action.shadow_bolt.travel_time)>fight_remains", -- Death Coil, Searing Pain
        "action.searing_pain.cast>fight_remains", -- Death Coil
    }

    it("reads as today, in the look-ahead too", function()
        local H = headless.new({ character = wl.Destruction.character(), pack = wl.Destruction.PACK })
        assert.are.same({}, H.loadErrors)
        local st = H.Hekili.State
        local function read(s)
            local f = assert(loadstring("return " .. H.Hekili.Scripts.SimToLua(s)))
            return setfenv(f, st)() and true or false
        end
        for _, ahead in ipairs({ 0, 3, 30, 300 }) do
            st.reset()
            st.advance(ahead)
            st.delay = 0.5
            assert.are.same({ 3600, 3600 }, { st.target.time_to_die, st.longest_ttd })
            for _, s in ipairs(SHAPES) do
                local was = read(s)
                assert.are.equal(was, read((s:gsub("fight_remains", "target.time_to_die"))), s .. " at +" .. ahead)
            end
        end
    end)
end)
