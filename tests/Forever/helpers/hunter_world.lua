-- tests/Forever/helpers/hunter_world.lua (class-completion plan, "The per-pack gate"): the Hunter content of the
-- class-neutral headless loop, in shaman_world.lua's shape, one content per pack (M.Survival, the Turrets,
-- M.SurvivalMelee): the character the instance logs in as, each ability's press in the world's generic verbs, the client's
-- usability answers. IDs, costs, cooldowns and aura durations come from the class file (load_druid's recording load of
-- Hunter.lua for the character, the booted oracle's Hekili.Class and Hekili.State for the rest). The world's own,
-- restated from the DB2 and wowsims/forever (so the class file's belief is measured against them): the shared
-- category cooldowns (Arcane Shot and Summon Hawk, Aimed Shot and Multi-Shot), the ranged casts hasted by Rapid Fire
-- and Quick Shots, Quick Shots off our Auto Shots under Aspect of the Hawk (Deadly Aspects 5/5: 10%), Mongoose Bite's
-- window from our dodge (5 s, spent by the bite), Raptor Strike on the next main-hand swing, Serpent Sting's ticks,
-- mana under the five-second rule, our Auto Shots on the ranged hand (W.startRanged) in the turret worlds. Damage
-- amounts, the weapons, the regen parts and the mana pool are UNMEASURED; the hawks deal nothing here (no read of them
-- exists), ranged haste does not speed the Auto Shots (no priority reads the clock, D5), and our melee swings run in
-- every world unless the world sets a distance (WORLD.distance, W.moveTo: the default worlds set none, so a turret
-- Hunter is in melee too). Each ability's range (DB2 SpellRange) is the client's spell data and the world's press check.
-- Credit: wowsims/forever (MIT) as the reference for the priorities and the Summon Hawk, Sniper Shot, Raptor Strike,
-- Mongoose Bite and Quick Shots rules; no code copied.
local ld = require("Forever.helpers.load_druid")
local world = require("Game.harness.world")

local M = {}

M.CLIENT_SPEC, M.CLASS_ID = 1484, 3 -- the client's Hunter pseudo-spec
local MANA = 0 -- Enum.PowerType
local GCD = { spell = 1.5, off = 0 }
-- The default regen parts (a pack's `fsr` replaces them; the class file declares them per spec, as wowsims's logs).
local FSR = { 18, 3 }
local RESOURCEFULNESS = 1242688 -- its aura: +50% of the spirit regen while casting, 30 s (talent 440529)
-- Its proc rides an ability's own crit (W.hit's roll at W.crit, the row the client shows; the queued Raptor Strike's
-- crit at its swing, `struck`). The worlds' W.crit for a build that has it: the share of its melee and ranged ability
-- hits that crit in its wowsims log (Arcane Shot, Raptor Strike, Strider Kick, Multi-Shot, Wing Clip, Mongoose Bite,
-- Aimed Shot; each crit gave Resourcefulness there: 13, 11 and 7 gains or refreshes). Other worlds keep world.CRIT.
local CRIT = { Survival = 11 / 93, SurvivalRanged = 11 / 93, SurvivalTurret = 7 / 41 }
local DEADLY_ASPECTS = 19552 -- wowsims aspects.go: Quick Shots' chance is Deadly Aspects' 2% a rank (5 ranks: 10%)
local AUTO_SHOT = 75

-- Each rank's mana cost (DB2), lowest rank first, the world's truth the class file's costs are measured against (a
-- level's highest known rank pays its own: the leveling brackets); a percent-of-base cost (PowerCostPct) as the game
-- prices it, the fraction of its base mana (1720), never of the pool (gaps.md CG), to the nearest whole before any cut
-- (wowsims e4ef929e54 mana.go `math.Round`; its cost multipliers then scale the whole cost). Audited by value against
-- the pack's tables and wowsims's logs, each spec's world against its own log (2026-10-31, fix round 5): every rank list
-- is the pack's; every cast ability's logged spend (Efficiency 2/5 BM, Resourcefulness 2/2 MM/SV) matches its world's
-- charge to the mana.
local function pctOfBase(f)
    return math.floor(f * 1720 + 0.5 + 1e-6)
end
local COST = {
    hunters_mark = { 15, 30, 45, 60, 60 },
    aspect_of_the_hawk = { 20, 35, 50, 70, 90, 110, 120 },
    aspect_of_the_beast = { 50, 70, 90, 110 },
    rapid_fire = 100,
    serpent_sting = { 15, 30, 50, 80, 115, 150, 190, 230, 250 },
    arcane_shot = pctOfBase(0.11), -- 189.2: 189, 11% of base mana (wowsims e4ef929e54's CostPct 11; its logs pay 189)
    summon_hawk = pctOfBase(0.11), -- the same 11% (was 80-190 by rank, as Arcane Shot's 25-190)
    aimed_shot = { 75, 115, 160, 210, 260, 310 },
    multi_shot = pctOfBase(0.139), -- 239.08: 239, as wowsims's log (239 MM/SV, 224.66 under BM's Efficiency)
    sniper_shot = 365,
    raptor_strike = { 10, 25, 35, 45, 55, 70, 85, 100 },
    mongoose_bite = { 30, 40, 50, 65 },
    strider_kick = pctOfBase(0.0581), -- 99.93: 100
    wing_clip = { 40, 40, 60, 80 },
    immolation_trap = { 50, 90, 135, 190, 245 },
    blood_fury = 0,
    bestial_wrath = pctOfBase(0.12), -- 206.4: 206 (the pin row CostPct 12; wowsims pays 206.0 in hunter_beast_mastery_turret.log:429)
}

-- UNMEASURED: the hits' amounts.
local AMOUNT = {
    arcane_shot = 300,
    summon_hawk = 150,
    aimed_shot = 600,
    multi_shot = 350,
    sniper_shot = 700,
    mongoose_bite = 250,
    strider_kick = 300,
    wing_clip = 50,
}

-- The ranges in yards (DB2 SpellMisc.RangeIndex -> SpellRange, every rank alike): Hunter Range 8-35, Combat Range 0-5,
-- Vision Range 0-100; Self Only (0) is no range check.
local RANGE = {
    auto_shot = { 8, 35 },
    hunters_mark = { 0, 100 },
    serpent_sting = { 8, 35 },
    arcane_shot = { 8, 35 },
    aimed_shot = { 8, 35 },
    multi_shot = { 8, 35 },
    sniper_shot = { 8, 45 },
    summon_hawk = { 0, 35 },
    raptor_strike = { 0, 5 },
    mongoose_bite = { 0, 5 },
    strider_kick = { 0, 5 },
    wing_clip = { 0, 5 },
    aspect_of_the_hawk = { 0, 0 },
    aspect_of_the_beast = { 0, 0 },
    rapid_fire = { 0, 0 },
    bestial_wrath = { 0, 100 },
    immolation_trap = { 0, 0 },
}

-- The cast times (DB2) the ranged haste shortens: Rapid Fire +40%, Quick Shots +30% (aura 140).
local CAST = { aimed_shot = 2, multi_shot = 0.5, sniper_shot = 4 }

-- The category cooldowns abilities share, each cast at its own length (6 s; Strider Kick's 8 s: DB2 and wowsims, category
-- 2, L2357): a partner key or keys (Aimed Shot's rank 1 key is its category's).
local SHARED = {
    arcane_shot = "summon_hawk",
    summon_hawk = "arcane_shot",
    aimed_shot = { "multi_shot", "aimed_shot_rank1", "strider_kick" },
    aimed_shot_rank1 = { "aimed_shot", "multi_shot", "strider_kick" },
    multi_shot = { "aimed_shot", "aimed_shot_rank1", "strider_kick" },
    strider_kick = { "aimed_shot", "aimed_shot_rank1", "multi_shot" },
}
local function partners(key)
    local p = SHARED[key]
    return type(p) == "table" and p or { p }
end
-- The category recovery a cast puts on its partners where it differs from its own: Improved Arcane Shot shortens Arcane
-- Shot's own cooldown only (live tooltip, ForeverProbe talent export 19454: "Does not affect the cooldown of abilities
-- which share a cooldown with Arcane Shot"; wowsims's 5.4 on Summon Hawk at 2/5 is its resolver's, L2357).
local CATEGORY = { arcane_shot = 6 }

local W0
local function class()
    W0 = W0 or ld.load(nil, "src/Hekili_Hunter/Hunter.lua", "HUNTER")
    return W0
end

local function aura(W, X, dst, key, duration)
    local a = X.aura[key]
    W.applyAura(dst, a.id, duration or a.duration, 1, a.max_stack)
end
local function drop(W, e, X, key) -- aura `key` off us, if up
    local id = X.aura[key].id
    if e.auras[id] then
        e.auras[id] = nil
        W.emit({ kind = "aura", dst = e, aura = id, stacks = 0, expires = 0, duration = 0 })
    end
end

-- Resourcefulness: an ability's crit row (the client sees it: the belief's `onCrit` route) of a build that has the
-- talent gives it at `rate` (rank / 2), one roll on the crit as wowsims (talents_survival.go).
local function resourceful(W, e, rate, X)
    if rate and e.lastHit and e.lastHit.flag == "CRITICAL" and W.rng.chance(rate) then
        aura(W, X, e, "resourcefulness")
    end
end

-- Our dodge of a swing at us within 5 s, after the last bite: Mongoose Bite's window (Defensive State 5302).
local function dodged(W, e)
    for i = #W.truth, 1, -1 do
        local ev = W.truth[i]
        if W.t - ev.t > 5 or ev.t <= (e.bitAt or -1e9) then
            break
        elseif ev.kind == "swing" and ev.dst.guid == e.guid and ev.act == "DODGE" then -- by guid: the observer's
            -- usability answers see a proxy of us, not us
            return true
        end
    end
    return false
end

-- `base`: a rank key's original (its hit's amount).
local function shot(key, crits, base)
    local amount = AMOUNT[base or key]
    return {
        crits = crits, -- a landed hit may give Resourcefulness (C.resolve)
        effect = function(W, e, p, X)
            for _, other in ipairs(partners(key)) do -- the pressed ability's category recovery
                e.cdUntil[other] = W.t + (CATEGORY[key] or p.cooldown)
            end
            if p.partnerIds then -- the client answers the partners' ranks at the category's length
                W.emit({ kind = "cooldown", src = e, ids = p.partnerIds, cd = CATEGORY[key] })
            end
            if amount then
                W.hit(e, e.target, amount, key == "arcane_shot" and 64 or 1) -- the rest physical (DB2)
            end
        end,
    }
end

-- The avoids each press rolls when not the special melee tables' (world.OUTCOMES, from wowsims/forever's hunter/*.go):
-- the shots and Serpent Sting can be missed only (OutcomeRangedHit*), Summon Hawk's hit only crits
-- (OutcomeRangedCritOnly); Raptor Strike, Mongoose Bite, Wing Clip and Strider Kick are special melee hits.
M.OUTCOMES = {
    arcane_shot = "miss",
    aimed_shot = "miss",
    multi_shot = "miss",
    sniper_shot = "miss",
    serpent_sting = "miss",
    summon_hawk = "none",
}

-- Each recommendable ability: `effect(W, e, p, X)`, `requires(W, e, X)`. A key missing here fails the loop.
M.MAP = {
    aspect_of_the_hawk = {
        effect = function(W, e, _, X)
            drop(W, e, X, "aspect_of_the_beast")
            aura(W, X, e, "aspect_of_the_hawk")
        end,
    },
    aspect_of_the_beast = {
        effect = function(W, e, _, X)
            drop(W, e, X, "aspect_of_the_hawk")
            aura(W, X, e, "aspect_of_the_beast")
        end,
    },
    hunters_mark = {
        effect = function(W, e, _, X)
            aura(W, X, e.target, "hunters_mark")
        end,
    },
    rapid_fire = {
        effect = function(W, e, _, X)
            aura(W, X, e, "rapid_fire")
        end,
    },
    serpent_sting = {
        -- the DoT starts at its landing, the world's distance over velocity 40 after the cast (wowsims WaitTravelTime;
        -- L482); no distance: at the cast. The outcome stays rolled and reported at the cast (the old timing).
        effect = function(W, e, _, X)
            if W.hit(e, e.target, nil, 8).act == "WOUND" then
                local v = e.target
                local function land()
                    if not v.dead then
                        aura(W, X, v, "serpent_sting")
                        W.dot(e, v, 3, 5, 60, 8) -- nature
                    end
                end
                if (W.distance or 0) > 0 then
                    W.at(W.t + W.distance / 40, land)
                else
                    land()
                end
            end
        end,
    },
    arcane_shot = shot("arcane_shot", true),
    summon_hawk = shot("summon_hawk"),
    aimed_shot = shot("aimed_shot", true),
    aimed_shot_rank1 = shot("aimed_shot_rank1", true, "aimed_shot"), -- a rank key: its original's shot
    multi_shot = shot("multi_shot", true),
    sniper_shot = shot("sniper_shot", true),
    strider_kick = shot("strider_kick", true),
    wing_clip = shot("wing_clip", true), -- a main-hand special that crits (wowsims wing_clip.go): Resourcefulness
    immolation_trap = {}, -- the trap's burn is unmodelled (no read of it)
    -- the BM talent: its rage is the pet's; no cost cut on us (L2234: The Beast Within unmodelled, wowsims omits it)
    bestial_wrath = {},
    -- the Orc racial (Hekili_Shared, the wowsims build's race): its buff on us; the attack power it adds is unmodelled
    blood_fury = {
        effect = function(W, e, _, X)
            aura(W, X, e, "blood_fury")
        end,
    },
    -- the queued swing's damage over the weapon's; its crit at the swing may give Resourcefulness (hooks' `struck`)
    raptor_strike = { bonus = 100, queued = true, crits = true },
    mongoose_bite = {
        requires = function(W, e)
            return dodged(W, e), "no dodge"
        end,
        crits = true,
        effect = function(W, e)
            e.bitAt = W.t
            W.hit(e, e.target, AMOUNT.mongoose_bite, 1)
        end,
    },
}

M.MAP.serpent_sting_rank4 = M.MAP.serpent_sting -- a rank key (Hunter.lua `rank`): its original's sting

local function header(spec) -- the export's talents: { [rank-1 spell] = rank }
    local f = assert(io.open("tests/Forever/wowsims/" .. spec .. ".log"))
    f:read("*l")
    local line = f:read("*l")
    f:close()
    local out = {}
    for spell, rank in line:gmatch("(%d+)=(%d+)@%d") do
        out[tonumber(spell)] = tonumber(rank)
    end
    return out
end

-- The packs' worlds: `pack` the wowsims.com pack it runs, `kit` the abilities the character knows (every rank; with
-- what the pack recommends), `weapon` the main hand, `ranged` the ranged hand (shooting from the pull), `aspect` the
-- one the character keeps up, `uptime` the debuffs reported, `distance` our yards from the mob (none: every check in
-- range).
local PACKS = {
    -- Melee: a two-hander, no Auto Shots fired (no `ranged`); Auto Shot is still known, as on every Hunter (its 8 yd
    -- minimum gives LibRangeCheck its 8 yd edge).
    Survival = {
        pack = "Survival (wowsims.com)",
        kit = {
            "auto_shot",
            "aspect_of_the_beast",
            "hunters_mark",
            "raptor_strike",
            "mongoose_bite",
            "summon_hawk",
            "wing_clip",
            "aspect_of_the_hawk",
            "serpent_sting",
            "arcane_shot",
            "multi_shot",
            "aimed_shot", -- on in the 09ff1b358c weave (`$use_aimed_shot = true`; its log casts rank 6)
        },
        weapon = { 180, 260, 3.8 }, -- prebis_weave's Arcanite Reaper (wowsims db: 3.8 s)
        aspect = "aspect_of_the_hawk", -- the pack's (its precombat Aspect of the Hawk)
        talents = header("hunter_survival"), -- the export's build (as the turret worlds'; Resourcefulness 2/2)
        -- its log (Pre-BiS weave gear, 09ff1b358c and a4bb3482df alike: 3465 mana, was 3975 at ab0f00e4fc): 1.200 a tick
        -- casting (mp5 part 12.00 a second), 2.875 outside (spirit part 28.75 - 12.00 = 16.75), 2.038 casting under
        -- Resourcefulness (12.00 + 0.5 x 16.75 = 20.375; ab0f00e4fc: 2.950 outside, 2.075)
        fsr = { 16.75, 12, auras = { [RESOURCEFULNESS] = { share = 0.5 } } },
        max = 3465,
        uptime = { "hunters_mark" },
    },
}
-- Strider Kick is a talent (1317257): known only with it (the 09ff1b358c weave build dropped it for Survivalist's Discipline)
if PACKS.Survival.talents[1317257] then
    table.insert(PACKS.Survival.kit, 6, "strider_kick")
end
-- Survival at the weave's range (11 yd) with a ranged weapon (R63): its live bars only. At melee the shots sit
-- inside their 8-35 band and Raptor Strike is off the GCD, so the GCD-idle metric never ends a streak; the loop and
-- replay worlds stay M.Survival.
-- prebis_weave's Bloodseeker (3.3 s)
PACKS.SurvivalRanged = setmetatable({ distance = 11, ranged = { 140, 200, 3.3 } }, { __index = PACKS.Survival })

-- The non-weave builds (owner 2026-11-12, ledger L661): each world takes its export's whole talent string (the log
-- header's), so the costs (Efficiency, Resourcefulness), Improved Arcane Shot's cooldown and Quick Shots' chance (Deadly
-- Aspects) are the build's, and each world runs its own pack. The kit is what the build knows that its list
-- casts. The Turret worlds stand at the list's 12 yd shoot spot, shooting; Survival Melee in melee with two one-handers
-- (prebis_melee's Annihilator 2.4 s and Distracting Dagger 1.3 s; the amounts UNMEASURED) under Aspect of the Beast.
-- Known gap: Quick Strikes (aura 1299448, melee haste) is not modelled. wowsims procs it off our white melee hits under
-- Aspect of the Beast with Deadly Aspects 5/5 (sim/hunter/aspects.go:103-111; 17 gains in hunter_survival_melee.log at e4ef929e54), so
-- the Survival Melee world swings at its base speed where the log's character is hasted for those windows.
-- The turret builds' logs (one gear set, 3765 mana at 09ff1b358c and a4bb3482df, was 3750 at ab0f00e4fc and 3330 before):
-- 1.400 a tick casting with no share (mp5 part 14.00 a second; 15.00 at a4bb3482df), 3.150 outside (spirit part 31.50 -
-- 14.00 = 17.50), 2.275 casting under a 50% share (14.00 + 0.5 x 17.50 = 22.75).
local TURRET_FSR = { 17.5, 14.0 }
local function turret(pack, spec, extra, fsr, uptime)
    local kit = {
        "auto_shot",
        "aspect_of_the_hawk",
        "hunters_mark",
        "rapid_fire",
        "arcane_shot",
        "serpent_sting",
        "aimed_shot",
    }
    for _, k in ipairs(extra) do
        kit[#kit + 1] = k
    end
    return {
        pack = pack,
        distance = 12, -- the list's Shoot spot (walk_in.apl.siml) and the build's distance_from_target
        kit = kit,
        weapon = { 150, 220, 3.2 }, -- prebis_turret's Legionite Glaive (wowsims db: 3.2 s)
        ranged = { 140, 200, 1.8 }, -- its Eaglehorn Long Bow (1.8 s; the quiver's haste unmodelled)
        aspect = "aspect_of_the_hawk",
        talents = header(spec),
        fsr = fsr,
        max = 3765,
        uptime = uptime or { "serpent_sting", "hunters_mark" },
    }
end
PACKS.BeastMasteryTurret = turret(
    "Beast Mastery Turret (wowsims.com)",
    "hunter_beast_mastery_turret",
    { "bestial_wrath", "summon_hawk" }, -- the hawk list (e4ef929e54)
    -- Bestial Discipline 2/2 (19590=2): a static 50% share, so the casting rate 22.75 (the 09ff1b358c log's 2.275 a tick)
    -- and the spirit part outside it (1 - 0.5) x 17.50 = 8.75 (outside 31.50: 3.150); derived from TURRET_FSR so a re-pin
    -- moves one number
    { TURRET_FSR[1] * 0.5, TURRET_FSR[2] + 0.5 * TURRET_FSR[1], share = 0.5 }
)
PACKS.MarksmanshipTurret = turret(
    "Marksmanship Turret (wowsims.com)",
    "hunter_marksmanship_turret",
    { "sniper_shot" },
    -- no Resourcefulness in this build; its Rapid Recuperation 2/2 (the log header's 1223987=2): half the spirit regen
    -- while casting for 15 s after each landed Serpent Sting (the 09ff1b358c log's 2.275 a tick casting under it, 1.400 without)
    { TURRET_FSR[1], TURRET_FSR[2], auras = { [1242512] = { share = 0.5 } } }
)
PACKS.SurvivalTurret = turret(
    "Survival Turret (wowsims.com)",
    "hunter_survival_turret",
    {},
    { TURRET_FSR[1], TURRET_FSR[2], auras = { [RESOURCEFULNESS] = { share = 0.5 } } } -- Resourcefulness 2/2
)
PACKS.SurvivalMelee = {
    pack = "Survival Melee (wowsims.com)",
    distance = 5, -- the build's distance_from_target: in melee
    kit = {
        "auto_shot",
        "aspect_of_the_beast",
        "hunters_mark",
        "rapid_fire",
        "raptor_strike",
        "mongoose_bite",
        "strider_kick",
        "immolation_trap",
        "summon_hawk",
        "wing_clip",
        "serpent_sting",
        "arcane_shot",
        "multi_shot",
    },
    weapon = { 49, 92, 2.4 }, -- prebis_melee's Annihilator (wowsims db and log: 2.4 s)
    offhand = { 49, 92, 1.3 }, -- its Distracting Dagger (1.3 s; the amounts are the old Bonescraper's)
    aspect = "aspect_of_the_beast",
    talents = header("hunter_survival_melee"),
    -- no Resourcefulness in this build; its log (Pre-BiS melee gear, a4bb3482df, 3690 mana, was 3915 at ab0f00e4fc): 1.200 a tick casting
    -- (12.00 a second), 2.875 outside (spirit part 28.75 - 12.00 = 16.75)
    fsr = { 16.75, 12 },
    max = 3690,
    uptime = { "hunters_mark" },
}
-- Survival Melee's live bars only, at the weave's range with a ranged weapon (R63, as SurvivalRanged): in melee at
-- level 10 the GCD-idle metric counts Arcane Shot usable on cost though it is out of range (8-35 yd), and Raptor Strike
-- is off the GCD, so the in-melee world read 116.8 s idle; its loop and replay worlds stay in melee.
PACKS.SurvivalMeleeRanged = setmetatable(
    { distance = 11, ranged = { 140, 200, 2.4 } }, -- prebis_melee's Satyr's Bow (2.4 s)
    { __index = PACKS.SurvivalMelee }
)

-- The class data a press reads from a booted instance `H` (once per instance): each aura's ID, duration and stacks.
local cache = setmetatable({}, { __mode = "k" })
local function classData(H)
    if cache[H] then
        return cache[H]
    end
    local X = { aura = {} }
    cache[H] = X
    for key, a in pairs(H.Hekili.Class.auras) do
        if type(key) == "string" and type(a) == "table" and a.id then
            local d = a.duration
            X.aura[key] = { id = a.id, duration = type(d) == "function" and d() or d or 0, max_stack = a.max_stack }
        end
    end
    return X
end

-- The talents' cost cuts, restated from the DB2 masks and wowsims's data (the world's truth the class file's are
-- measured against), multiplied: Resourcefulness (440529) 30% / 60% a rank, Efficiency (19416) 3% a rank.
local RESOURCEFUL = { raptor_strike = true, mongoose_bite = true, wing_clip = true, immolation_trap = true }
RESOURCEFUL.strider_kick = true -- wowsims's mask word 2 (0x200000) and log (39.6); our DB2 row lacks that word
local EFFICIENT = {
    sniper_shot = true, -- wowsims's MM logs: 321.2 under Efficiency 4/5 (365 x 0.88); our DB2 mask lacks it
    raptor_strike = true,
    mongoose_bite = true,
    wing_clip = true,
    arcane_shot = true,
    multi_shot = true,
    serpent_sting = true,
    aimed_shot = true,
    summon_hawk = true,
    strider_kick = true, -- hotfix 113554 (wowsims: 19416's mask word 2 2105344)
}

-- The rank instance `H`'s character has in the talent whose spell is `spell` (0: untaken), from its traits.
local function talentRank(H, spell)
    local tr = H.ctl.traits
    for i, d in ipairs(tr and tr.defs or {}) do
        if d == spell then
            return tr.nodes[i].activeRank
        end
    end
    return 0
end

-- The cost of `key`'s highest rank instance `H`'s character knows (`ids`: its ranks, lowest first; `upto`: none above
-- that place, a rank's own price), under its talents.
local function costOf(key, ids, H, upto)
    local c = COST[key]
    if type(c) == "table" then
        local rank = upto or #c
        for i = upto or #ids, 1, -1 do
            if H.ctl.known[ids[i]] then
                rank = i
                break
            end
        end
        c = c[rank]
    end
    -- two cost rows multiply, as in game (wowsims spell_mod.go SpellMod_PowerCost_Pct)
    local res = RESOURCEFUL[key] and ({ 0.3, 0.6 })[talentRank(H, 440529)] or 0
    return c * (1 - res) * (1 - (EFFICIENT[key] and 0.03 * talentRank(H, 19416) or 0))
end

-- The ranged haste on us at `now` in belief `VS`: Rapid Fire's 1.4 times Quick Shots' 1.3.
local function haste(VS, now, X)
    local rf, qs = VS.Aura("player", X.aura.rapid_fire.id, now), VS.Aura("player", X.aura.quick_shots.id, now)
    return (rf and 1.4 or 1) * (qs and 1.3 or 1)
end

-- The book ranks (Guide: Serpent Sting IX, Guide: Aspect of the Hawk VII; DB2 level 60) no trainer teaches:
-- wowsims/forever's APL names resolve to the trainer rank (sim/core/spelldata/book_ranks.go; every Hunter log casts
-- 13555 and 14322, Serpent Sting for 230), so the worlds' character has not learned them (as mage_world.lua's).
M.BOOK = { [25295] = true, [25296] = true }

local function content(name)
    local P = PACKS[name]
    local C = { PACK = P.pack, IDS = {} }
    -- Resourcefulness's proc: 50% a rank of a crit (wowsims: 440529 effect 2); nil: the build lacks the talent
    local res = P.talents and P.talents[440529]
    local rate = res and res / 2
    local recup = P.talents and (P.talents[1223987] or 0) > 0 -- Rapid Recuperation (its log header's rank)
    local lacerate = P.talents and (P.talents[1310533] or 0) > 0 -- Lacerating Strikes (its log header's rank)
    C.SPEC = ({
        Survival = 100033,
        SurvivalRanged = 100033,
        BeastMasteryTurret = 100031,
        MarksmanshipTurret = 100032,
        SurvivalTurret = 100033,
        SurvivalMelee = 100033,
        SurvivalMeleeRanged = 100033,
    })[name]
    local quickShots = 0.02 * ((P.talents or {})[DEADLY_ASPECTS] or 5) -- the weave worlds carry no Deadly Aspects: 5/5

    function C.character()
        local w = class()
        local known, ranges = {}, {}
        for _, key in ipairs(P.kit) do
            local a = assert(w.abilities[key], key)
            local ids = { a.id }
            for _, id in ipairs(type(a.copy) == "table" and a.copy or { a.copy }) do
                ids[#ids + 1] = not M.BOOK[id] and id or nil
            end
            C.IDS[key] = ids
            for _, id in ipairs(ids) do
                known[#known + 1] = id
            end
        end
        for key, r in pairs(RANGE) do -- every kit ability's ranks, known or not (the client's spell data)
            local a = w.abilities[key]
            if a then
                for _, id in ipairs({ a.id, unpack(type(a.copy) == "table" and a.copy or { a.copy }) }) do
                    ranges[id] = r
                end
            end
        end
        return {
            class = "HUNTER",
            classID = M.CLASS_ID,
            specID = M.CLIENT_SPEC,
            level = 60,
            known = known,
            talents = P.talents or {},
            power = { type = MANA, token = "MANA", max = P.max },
            speed = { P.weapon[3], P.offhand and P.offhand[3] },
            ranges = ranges,
        }
    end

    -- At the pull: the pack's aspect, if not up (a permanent buff the character carries from one fight to the next,
    -- which each fight's fresh world would otherwise drop under a belief that keeps it); our Auto Shots (the turret
    -- worlds), and Quick Shots rolled on each under Aspect of the Hawk.
    local function hooks(W, us)
        us.health, us.healthMax = 1e9, 1e9 -- never killed: see C.WORLD
        local A = class().auras
        local X = { aura = { resourcefulness = { id = A.resourcefulness.id, duration = A.resourcefulness.duration } } }
        local asp = A[P.aspect]
        if not us.auras[asp.id] then
            W.applyAura(us, asp.id, asp.duration, 1, asp.max_stack)
        end
        us.landed = function() -- the queued Raptor Strike's swing: the next of ours to land
            us.raptorQueued = false
        end
        us.struck = function(W, act, flag) -- the queued Raptor Strike's outcome at its swing: its crit's proc
            if act == "WOUND" and flag == "CRITICAL" and rate and W.rng.chance(rate) then
                aura(W, X, us, "resourcefulness")
            end
        end
        if not P.ranged then
            return
        end
        local hawk, qs = A.aspect_of_the_hawk.id, A.quick_shots
        W.startRanged(us, AUTO_SHOT)
        local function roll() -- after each shot (queued behind it at the same time)
            if not us.rangedOn then
                return
            end
            if us.auras[hawk] and W.rng.chance(quickShots) then
                W.applyAura(us, qs.id, qs.duration, 1, qs.max_stack)
            end
            W.at(W.t + P.ranged[3], roll)
        end
        W.at(W.t, roll)
    end

    -- Level 60 against a level 60 mob in melee range swinging at us, the log's pool full and under the five-second rule.
    -- Neither side dies (the mob's health here, ours in `hooks`): each fight ends at its stop, out of combat. A kill
    -- ends the loop before the client sees it, so the next fight's prepull would be believed in combat (the harness
    -- quirk shaman_world works around the same way).
    C.WORLD = {
        level = 60,
        weapons = { P.weapon, P.offhand },
        ranged = P.ranged,
        max = P.max,
        fsr = { [MANA] = P.fsr or FSR },
        power = P.max,
        mobHealth = 1e9,
        distance = P.distance,
        script = hooks,
        crit = res and CRIT[name], -- nil: world.CRIT
        -- the tamed pet, out and alive from the start in every world: Bestial Wrath needs it out (wowsims's BM and
        -- Survival Melee builds take one; the Lone Wolf builds none, but nothing of theirs reads it)
        pet = { pt = 2, max = 100, power = 100, up = true },
    }

    -- No other power read (mana is secret in combat); our attack speed read out of combat (probe W PR2).
    C.OBSERVE = { powerTokens = { [MANA] = "MANA" }, playerSpeed = true }
    C.SHARED = SHARED -- the category cooldowns, for the wowsims replay (replay.new's o.shared)

    -- No power is swing-paid.
    function C.gain()
        return 0
    end

    --- The resolved press of `key` from instance `H` (the oracle's: its state is true): the highest known rank's ID
    --- and every known rank's (with the cooldown partner's: the client answers the shared cooldown on both), the cost,
    --- the cooldown, GCD and cast time (hasted by the oracle's ranged haste), on-next-swing, the mapping's effects. A
    --- rank key (the class's `rank` on a `variantOf`) presses its own ID at its rank's price, the rest its original's.
    --- Raises "unmapped key".
    function C.resolve(key, H)
        local m = M.MAP[key]
        if not m then
            error("unmapped key " .. tostring(key), 2)
        end
        local a = H.Hekili.Class.abilities[key]
        local X = classData(H)
        local S = H.Hekili.State
        local VS, now = H.ns.VirtualState, H.ctl.now
        -- a key the world's kit lacks (a replay's or a bracket's added ability): every rank the class registers
        local function idsOf(k)
            if C.IDS[k] then
                return C.IDS[k]
            end
            local b = H.Hekili.Class.abilities[k]
            local out = { b.id }
            for _, id in ipairs(type(b.copy) == "table" and b.copy or { b.copy }) do
                out[#out + 1] = id
            end
            return out
        end
        local base = a.rank and a.variantOf or key -- a rank key's original
        local ids, partnerIds = idsOf(base), nil
        if SHARED[key] then
            ids = {}
            for _, id in ipairs(idsOf(base)) do
                ids[#ids + 1] = id
            end
            if CATEGORY[key] then -- the partners' ranks at the category's own length: the effect's "cooldown"
                partnerIds = {}
            end
            for _, k in ipairs(partners(key)) do
                if C.IDS[k] and k ~= base then
                    for _, id in ipairs(C.IDS[k]) do
                        local to = partnerIds or ids
                        to[#to + 1] = id
                    end
                end
            end
        end
        local full = costOf(base, idsOf(base), H, a.rank)
        local p = {
            spell = a.rank and a.id or VS.KnownID(a.id),
            ids = ids,
            partnerIds = partnerIds,
            cost = full,
            pt = MANA,
            -- Improved Arcane Shot (19454): -0.3 s a rank on its own, as the kit (its partners': CATEGORY)
            -- Survivalist's Discipline (1310496): -20% a rank on the trap (the world's truth, restated from the pin's curve)
            cooldown = key == "arcane_shot" and 6 - 0.3 * talentRank(H, 19454)
                or key == "immolation_trap" and 30 * (1 - 0.2 * talentRank(H, 1310496))
                or tonumber(a.cooldown)
                or S.action[key].cooldown
                or 0,
            gcd = GCD[a.gcd or "spell"],
            offGcd = a.gcd == "off",
            onNextSwing = a.onNextSwing,
            restartsSwing = a.restartsSwing,
            range = RANGE[base] and RANGE[base][2] > 0 and RANGE[base] or nil, -- a rank key: its original's (as below)
            -- the ranged haste from the oracle's (true) belief, as shaman_world's Maelstrom Weapon
            cast = CAST[base] and CAST[base] / haste(VS, now, X) or 0,
            refund = world.refundOf(H.Hekili.Class, key), -- an avoid gives back the kit's share (W.hit)
            outcomes = M.OUTCOMES[base], -- nil: the special melee tables
            crits = m.queued and m.crits or nil, -- a queued strike's crit shows at its swing (behaviours)
        }
        if m.bonus then
            local w = P.weapon
            p.amount = { w[1] + m.bonus, w[2] + m.bonus }
        end
        p.requires = function(W, e)
            if m.requires then
                return m.requires(W, e, X)
            end
            return true
        end
        p.effect = function(W, e)
            if m.effect then
                m.effect(W, e, p, X)
            end
            if m.queued then
                e.raptorQueued = true -- the next landed swing of ours is the strike (hooks)
            elseif m.crits and e.lastHit and e.lastHit.act == "WOUND" then
                resourceful(W, e, rate, X)
            end
            -- Rapid Recuperation (1223987, a build that has it: wowsims talents_marksmanship.go): a landed Serpent
            -- Sting gives its 15 s buff (the fsr's aura entry: 25% a rank of the spirit regen while casting) at its
            -- landing, as the DoT's above (MANA-FLOOR)
            if base == "serpent_sting" and recup and e.lastHit and e.lastHit.act == "WOUND" then
                local v = e.target
                local function land()
                    if not v.dead then
                        aura(W, X, e, "rapid_recuperation")
                    end
                end
                if (W.distance or 0) > 0 then
                    W.at(W.t + W.distance / 40, land)
                else
                    land()
                end
            end
            -- Strider Kick's speed (1317257, 3 s) on us with every kick, hit or miss; Lacerating Strikes (1310533, a
            -- build that has it) bleeds the target on a landed Mongoose Bite, a new bite replacing it (wowsims
            -- e4ef929e54 talents_survival.go)
            if key == "strider_kick" then
                aura(W, X, e, "strider_kick")
            elseif key == "mongoose_bite" and lacerate and e.lastHit and e.lastHit.act == "WOUND" then
                aura(W, X, e.target, "lacerating_strikes")
            end
        end
        return p
    end

    --- The client's usability answers for every known rank of every mapped kit ability: unusable (not for power)
    --- when the mapping's requirement fails in the true world, else usable when mana covers that rank's own cost (the
    --- client answers by spell ID: a lower rank is cheaper), short when not.
    function C.usable(H)
        local out = {}
        local X = classData(H)
        for key, m in pairs(M.MAP) do
            if H.Hekili.Class.abilities[key] and C.IDS[key] then
                local function answer(cost)
                    return function(W, e, power)
                        if m.requires and not m.requires(W, e, X) then
                            return false, false
                        end
                        return power >= cost, power < cost
                    end
                end
                for i, id in ipairs(C.IDS[key]) do
                    out[#out + 1] = { id, answer(costOf(key, C.IDS[key], H, i)) }
                end
            end
        end
        table.sort(out, function(x, y)
            return x[1] < y[1]
        end)
        return out
    end

    --- The debuffs whose uptime the loop reports and self-checks: { { key, auraID } } from instance `H`.
    function C.uptime(H)
        local out = {}
        for _, key in ipairs(P.uptime) do
            out[#out + 1] = { key, H.Hekili.Class.auras[key].id }
        end
        return out
    end

    return C
end

M.Survival = content("Survival")
M.SurvivalRanged = content("SurvivalRanged")
M.BeastMasteryTurret = content("BeastMasteryTurret")
M.MarksmanshipTurret = content("MarksmanshipTurret")
M.SurvivalTurret = content("SurvivalTurret")
M.SurvivalMelee = content("SurvivalMelee")
M.SurvivalMeleeRanged = content("SurvivalMeleeRanged")

return M
