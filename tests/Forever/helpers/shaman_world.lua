-- tests/Forever/helpers/shaman_world.lua (class-completion plan, "The per-pack gate"): the Shaman content of the
-- class-neutral headless loop, in paladin_world.lua's shape, one content per pack (M.Enhancement, M.Elemental: its
-- pack and gate come with the wowsims packs plan's Elemental task): the character the
-- instance logs in as, each ability's press in the world's generic verbs, the client's usability answers. IDs, costs,
-- cooldowns and aura durations come from the class file (load_druid's recording load of Shaman.lua for the character,
-- the booted oracle's Hekili.Class and Hekili.State for the rest). The world's own, restated from the DB2 and
-- wowsims/forever (so the class file's belief is measured against them): the totem slots and durations (W.summonTotem;
-- slot order fire, earth, water, air: checkpoint), the shocks' shared cooldown, Fire Nova needing a fire totem,
-- Maelstrom Weapon stacked by our landed melee (6..10 a minute by talent rank, wowsims's rate) and spent by Lightning
-- Bolt, Windfury Totem's strike (ours standing: a 20% roll on each landed main-hand swing or Stormstrike), Elemental
-- Focus's Clearcasting (10% after a Fire or Nature damage spell, spent by the next one), Lightning Shield's charges
-- spent by the mob's hits on us, mana under the five-second rule; Elemental's casts (Lightning Bolt, Chain Lightning;
-- Lava Burst is gone from the game) shortened by Elemental Alacrity and Elemental Mastery, Convection's cost cut, Chain Lightning's cooldown
-- lifted by Elemental Mastery. Damage amounts, the weapon, the regen parts and the mana pool are UNMEASURED.
-- shortcut: no Revelation proc (the weapon enchant's: its rate is the enchant's, by our crit), so Elemental's
-- Revelation Earth Shock never runs here; add it with the Elemental gate if that gate needs the line.
-- Credit: wowsims/forever (MIT) as the reference for the priorities and the totem, Fire Nova, Maelstrom Weapon and
-- Clearcasting rules; no code copied.
local ld = require("Forever.helpers.load_druid")
local world = require("Game.harness.world")

local M = {}

M.CLIENT_SPEC, M.CLASS_ID = 1489, 7 -- the client's Shaman pseudo-spec
local MANA = 0 -- Enum.PowerType
local GCD = { totem = 1.0, spell = 1.5, off = 0 }
-- The default regen parts (a pack's `fsr` replaces them; the class file declares them per spec, as wowsims's logs).
local FSR = { 20, 3 }
-- Maelstrom Weapon's rate a minute by talent rank: the talent's effect 2 (wowsims e4ef929e54 curve 408498: 6, 7, 8, 9,
-- 10; maelstromWeaponPPM in talents_enhancement.go; was a 20 constant before hotfix push 113722)
local MAELSTROM_PPM = { 6, 7, 8, 9, 10 }
-- Windfury Totem's proc (10612: ProcChance 20, ICDMs 100) on a landed main-hand swing or melee ability of ours while our
-- totem stands: one main-hand weapon strike (10610) on the special table, in the same instant (wowsims e4ef929e54
-- core/buffs/drivers.go NewWindfuryTotemProcTrigger, from hotfix push 114060). The strike stacks no Maelstrom Weapon
-- (talents_enhancement.go: EV-0009), resets no swing and rolls no proc of its own (it lands inside the ICD).
local WINDFURY = { chance = 0.2, icd = 0.1 }
local CLEARCASTING = 0.1 -- Elemental Focus's chance (DB2 16164 ProcChance)
-- Lightning Overload 3/3 (wowsims's curve for 408438: 10/20/30): a Lightning Bolt's chance, a third of it per target a
-- Chain Lightning lands on (one target here). The overload's launch rolls Elemental Focus once more (wowsims PR 1066),
-- spends no Clearcasting; its own damage and mana are not modelled (shortcut: upgrade if a gate measures them).
local OVERLOAD = { lightning_bolt = 0.1, chain_lightning = 0.1 / 3 } -- per talent rank

-- The totems the kit summons at level 60: the slot (1 fire, 2 earth, 3 water, 4 air) and the top rank's duration (DB2).
local TOTEM = {
    searing_totem = { 1, 55 },
    flametongue_totem = { 1, 300 },
    strength_of_earth_totem = { 2, 300 },
    mana_spring_totem = { 3, 300 },
    grace_of_air_totem = { 4, 300 },
    magma_totem = { 1, 20 },
    windfury_totem = { 4, 300 },
    mana_tide_totem = { 3, 13 },
}
-- Mana Tide's buff ticks on us every 3 s while its totem stands, by the summon's rank (wowsims 4348258107 spell data,
-- the class file's MANA_TIDE): four ticks in its 13 s
local MANA_TIDE = { [16190] = 110, [17354] = 166, [17359] = 246, [1325256] = 363 }

-- The mana consumables the player drinks unprompted (sha-110 I1: both logs drink Major Mana Potions and Demonic Runes,
-- Elemental's 4428 mana in 180 s; the pack's own lines sit under the Potions toggle, off by default, so the shipped
-- display never shows them): the key, the item, its use spell and the restore mid +- spread (Consumables.lua's,
-- wowsims's spelldata; a uniform roll), each with its own 120 s item cooldown (the shared partners, healing potions and
-- Dark Rune, are never in the bags). A pack's `drinks` give the share of the pool under which its log's player drinks
-- each (the wowsims APL's mana.pct lines), five of each in the bags.
local DRINKS = {
    { "major_mana_potion", 13444, 17531, 1800, 450, 49 },
    { "demonic_rune", 12662, 16666, 1200, 300, 0 }, -- the last: the item's required level (ItemSparse build 71139)
}

-- Each rank's mana cost (DB2, rank order; where wowsims/forever's spell data differs, its value), the world's truth the class file's costs are measured against; Shamanistic
-- Focus (1223030, DB2 aura 108 misc 14) takes 45% off the shocks' and Lightning Shield's.
local COST = {
    lightning_bolt = { 15, 30, 45, 60, 85, 110, 135, 160, 190, 220 },
    lightning_shield = { 45, 80, 125, 180, 240, 305, 370 },
    earth_shock = { 30, 50, 85, 145, 240, 345, 450 },
    flame_shock = { 55, 95, 160, 250, 345, 410 },
    fire_nova = { 65, 120, 210, 290, 375 }, -- wowsims/forever's spell data (R57a: in game 375; the DB2's 520)
    stormstrike = { 122 }, -- wowsims/forever's: 8% of base mana, 121.6 at 60 to the nearest (the DB2's: 125)
    searing_totem = { 25, 45, 75, 110, 145, 170 },
    flametongue_totem = { 90, 140, 200, 275 },
    strength_of_earth_totem = { 25, 65, 125, 225, 275 },
    mana_spring_totem = { 40, 60, 80, 100 },
    grace_of_air_totem = { 155, 250, 310 },
    chain_lightning = { 245, 360, 425, 495 }, -- wowsims/forever's spell data at 4b0030a44b (the DB2's 225..485)
    magma_totem = { 230, 360, 500, 650 },
    mana_tide_totem = { 10, 20, 30, 60 }, -- wowsims 4348258107's spell data (the log: 60 less Totemic Focus 5/5 = 45)
    windfury_totem = { 115, 175, 250 },
}
local FOCUSED = { earth_shock = true, flame_shock = true, lightning_shield = true }
-- Convection (16039, DB2 aura 108 misc 14): -2% a rank on these.
local CONVECTION = { lightning_bolt = true, chain_lightning = true, earth_shock = true, flame_shock = true }
local SHAMANISTIC_FOCUS = 1223030
-- The casts' times by rank (DB2), Elemental Alacrity's cut by rank (Forever's trait curve, wowsims/forever's data) off
-- both, Elemental Mastery's 0.5 s off Lightning Bolt.
local CAST = {
    lightning_bolt = { 1.5, 2, 2.5, 2.5, 2.5, 2.5, 2.5, 2.5, 2.5, 2.5 },
    chain_lightning = { 2, 2, 2, 2 },
}
local ALACRITY = { 0.17, 0.33, 0.5 }
local MASTERED = { lightning_bolt = true }

-- UNMEASURED: the hits' amounts.
local AMOUNT = {
    stormstrike = 400,
    windfury_strike = 300,
    earth_shock = 500,
    flame_shock = 250,
    lightning_bolt = 550,
    fire_nova = 350,
    chain_lightning = 500,
}
local FIRE = { flame_shock = true, fire_nova = true } -- school 4; the rest Nature's 8

-- The spells Clearcasting covers (the class file's cost modifier) and whose casts roll it (Fire, Nature damage).
local ELEMENTAL = {
    lightning_bolt = true,
    chain_lightning = true,
    earth_shock = true,
    flame_shock = true,
    fire_nova = true,
}

local W0
local function class()
    W0 = W0 or ld.load(nil, "src/Hekili_Shaman/Shaman.lua", "SHAMAN")
    return W0
end

-- Windfury Totem's summon IDs, every rank (the class file's), as a set.
local function windfuryIds()
    local a, set = class().abilities.windfury_totem, {}
    set[a.id] = true
    for _, id in ipairs(a.copy or {}) do
        set[id] = true
    end
    return set
end

local function aura(W, X, dst, key, duration, stacks)
    local a = X.aura[key]
    W.applyAura(dst, a.id, duration or a.duration, stacks or 1, a.max_stack)
end
local function drop(W, e, X, key) -- aura `key` off us, if up
    local id = X.aura[key].id
    if e.auras[id] then
        e.auras[id] = nil
        W.emit({ kind = "aura", dst = e, aura = id, stacks = 0, expires = 0, duration = 0 })
    end
end

-- A melee hit of ours that lands stacks Maelstrom Weapon at its rank's rate a minute (by the main hand's speed); no
-- talent, no roll.
local function maelstrom(W, e, X)
    local ppm = MAELSTROM_PPM[X.maelstromRank or 0]
    if ppm and W.rng.chance(ppm * e.weapons[1][3] / 60) then
        aura(W, X, e, "maelstrom_weapon")
    end
end

-- A landed main-hand melee hit of ours with our Windfury Totem standing (its summon's ID in the air slot) rolls the
-- totem's strike, off its ICD: W.hit's outcome on the special table, no Maelstrom Weapon. The rng draws only then, so a
-- world without the totem or without melee keeps its seeded fights. The hit in progress's `lastHit` is kept (an
-- ability's effect reads its own).
local function windfuryStrike(W, e, X)
    local t = W.totem(e, 4)
    if not (t and X.windfury[t.spell]) or W.t < (e.windfuryReady or 0) then
        return
    end
    if W.rng.chance(WINDFURY.chance) then
        e.windfuryReady = W.t + WINDFURY.icd
        local last = e.lastHit
        W.hit(e, e.target, AMOUNT.windfury_strike, 1, "melee")
        e.lastHit = last
    end
end

-- Water Shield (wowsims 4348258107 sim/shaman/shields.go; 408510: ProcCharges 3, ICDMs 3500, 408511 2% of maximum mana):
-- a hit that lands on us or a crit of a spell we cast spends one globe for its mana, off the shared 3.5 s cooldown.
local WATER_GLOBE = { share = 0.02, icd = 3.5 }
local function waterGlobe(W, e, X)
    local id = X.aura.water_shield.id
    local a = e.auras[id]
    if not a or W.t < (e.globeReady or 0) then
        return
    end
    e.globeReady = W.t + WATER_GLOBE.icd
    a.stacks = a.stacks - 1
    if a.stacks <= 0 then
        e.auras[id] = nil
    end
    W.emit({
        kind = "aura",
        dst = e,
        aura = id,
        stacks = math.max(0, a.stacks),
        expires = a.stacks > 0 and a.expires or 0,
        duration = a.stacks > 0 and a.duration or 0,
    })
    W.gain(e, WATER_GLOBE.share * e.powerMax)
end

-- An elemental damage spell: it spends Clearcasting, then rolls a new one.
local function elemental(W, e, X)
    drop(W, e, X, "clearcasting")
    if W.rng.chance(CLEARCASTING) then
        aura(W, X, e, "clearcasting")
    end
end

-- The cost of `key`'s rank `rank` with Clearcasting (`cc`: up) making an elemental spell free, Shamanistic Focus
-- (`sf`: taken), each of `mw` Maelstrom Weapon stacks taking 20% off Lightning Bolt's, `conv` ranks of Convection and
-- `thunder` ranks of Call of Thunder.
local function costOf(key, rank, cc, mw, sf, conv, thunder, tf)
    if ELEMENTAL[key] and cc then
        return 0
    end
    local list = COST[key]
    if not list then
        return 0 -- a racial (Blood Fury) or Rage of the Farseer: no cost
    end
    local c = #list == 1 and list[1] or assert(list[rank], key .. " has no rank " .. tostring(rank)) -- Stormstrike: one
    if FOCUSED[key] and sf then
        c = c * 0.55
    elseif key == "lightning_bolt" then
        c = c * math.max(0, 1 - 0.2 * mw)
    end
    if CONVECTION[key] then
        c = c * (1 - 0.02 * conv)
    end
    if thunder and (key == "lightning_bolt" or key == "chain_lightning") then
        c = c * (1 - 0.5 * thunder) -- Call of Thunder (wowsims 09ff1b358c)
    end
    if tf and TOTEM[key] then
        c = c * (1 - 0.05 * tf) -- Totemic Focus 16173: -5% a rank on every totem (as the class file's totemAbility)
    end
    return c
end

-- The rank (1-based) of spell `id` among one key's own IDs `ids` (never a shared category's).
local function rankOf(ids, id)
    for i, x in ipairs(ids) do
        if x == id then
            return i
        end
    end
    error("spell " .. tostring(id) .. " is no rank of its key")
end

local function spell(key, extra)
    return {
        effect = function(W, e, p, X)
            local r = W.hit(e, e.target, AMOUNT[key], FIRE[key] and 4 or 8)
            if r and r.flag == "CRITICAL" then -- the cast's own crit (a DoT's ticks and the totems' attacks are none)
                waterGlobe(W, e, X)
            end
            if extra then
                extra(W, e, p, X)
            end
            elemental(W, e, X)
            if
                X.overload > 0
                and OVERLOAD[key]
                and W.rng.chance(OVERLOAD[key] * X.overload)
                and W.rng.chance(CLEARCASTING)
            then
                aura(W, X, e, "clearcasting")
            end
        end,
    }
end
local function totem(key)
    return {
        effect = function(W, e, p, X)
            W.summonTotem(e, TOTEM[key][1], key == "magma_totem" and X.magma or TOTEM[key][2], p.spell)
            if key == "mana_spring_totem" then -- its buff on us for the totem's life
                aura(W, X, e, "mana_spring", TOTEM[key][2])
            elseif key == "mana_tide_totem" then -- the water slot's other totem: Mana Spring's buff goes with its totem
                drop(W, e, X, "mana_spring")
                aura(W, X, e, "mana_tide", TOTEM[key][2])
                local id, amount = X.aura.mana_tide.id, assert(MANA_TIDE[p.spell], "mana_tide_totem rank")
                for k = 1, 4 do
                    W.at(W.t + 3 * k, function()
                        if e.auras[id] then
                            W.gain(e, amount)
                        end
                    end)
                end
            end
        end,
    }
end

-- The avoids each press rolls when not the special melee tables' (world.OUTCOMES, from wowsims/forever's shaman/*.go):
-- the spells are magic hits (OutcomeMagicHitAndCrit); Stormstrike is a special melee hit.
M.OUTCOMES = {
    lightning_bolt = "spell",
    chain_lightning = "spell",
    earth_shock = "spell",
    flame_shock = "spell",
    fire_nova = "spell",
}

-- Each recommendable ability: `effect(W, e, p, X)`, `requires(W, e, X)`. A key missing here fails the loop.
M.MAP = {
    lightning_bolt = spell("lightning_bolt", function(W, e, _, X)
        drop(W, e, X, "maelstrom_weapon")
    end),
    earth_shock = spell("earth_shock", function(W, e, _, X)
        e.cdUntil.flame_shock = W.t + X.shockCd -- the shared category
    end),
    flame_shock = spell("flame_shock", function(W, e, _, X)
        e.cdUntil.earth_shock = W.t + X.shockCd
        if e.lastHit.act == "WOUND" then -- the DoT only when the shock lands
            aura(W, X, e.target, "flame_shock", X.flameShock)
            W.dot(e, e.target, 3, X.flameShock / 3, 80, 4) -- fire
        end
    end),
    fire_nova = { -- around the fire totem up
        effect = spell("fire_nova").effect,
        requires = function(W, e)
            return W.totem(e, 1) ~= nil, "no fire totem"
        end,
    },
    stormstrike = {
        effect = function(W, e, _, X)
            -- rank 2: every cast, rank 1: half of them (the talent's 50% roll), 15 s
            if X.ssChance == 1 or (X.ssChance > 0 and W.rng.chance(X.ssChance)) then
                aura(W, X, e, "improved_stormstrike")
            end
            if W.hit(e, e.target, AMOUNT.stormstrike, 1).act == "WOUND" then
                maelstrom(W, e, X)
                windfuryStrike(W, e, X)
            end
        end,
    },
    lightning_shield = {
        effect = function(W, e, _, X)
            drop(W, e, X, "water_shield") -- one shield at a time
            aura(W, X, e, "lightning_shield", nil, 3)
        end,
    },
    water_shield = {
        effect = function(W, e, _, X)
            drop(W, e, X, "lightning_shield")
            aura(W, X, e, "water_shield", nil, 3)
        end,
    },
    chain_lightning = spell("chain_lightning"), -- one target: no chain
    elemental_mastery = {
        effect = function(W, e, _, X)
            aura(W, X, e, "elemental_mastery")
        end,
    },
    -- The Orc racial wowsims fires (its autocast cooldowns, rule 13): its buff on us, nothing else the world models.
    blood_fury = {
        effect = function(W, e, _, X)
            aura(W, X, e, "blood_fury")
        end,
    },
    -- The talent wowsims fires (its autocast cooldowns, rule 13): its buff on us. shortcut: its +30% attack speed does
    -- not speed our swings (more Maelstrom Weapon for 25 s a fight); upgrade if a gate measures it.
    rage_of_the_farseer = {
        effect = function(W, e, _, X)
            aura(W, X, e, "rage_of_the_farseer")
        end,
    },
    -- The Troll racial (Elemental's build before the re-pin, now Windshaper Skyborne: unused): its buff on us; its haste
    -- on the casts is not modelled.
    berserking = {
        effect = function(W, e, _, X)
            aura(W, X, e, "berserking")
        end,
    },
    searing_totem = totem("searing_totem"),
    flametongue_totem = totem("flametongue_totem"),
    strength_of_earth_totem = totem("strength_of_earth_totem"),
    mana_spring_totem = totem("mana_spring_totem"),
    grace_of_air_totem = totem("grace_of_air_totem"),
    magma_totem = totem("magma_totem"),
    windfury_totem = totem("windfury_totem"),
    mana_tide_totem = totem("mana_tide_totem"),
}
-- (L1808) the kick key casts the same spell
M.MAP.earth_shock_interrupt = M.MAP.earth_shock

-- A build's talents from its export's log header: { [rank-1 spell] = rank } (as hunter_world.lua's).
local function header(spec)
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

-- The packs' worlds: `pack` the priority, `spec` its spec id, `kit` the abilities the character knows (every rank),
-- `talents` the build's ({ [rank-1 spell] = rank }; none: no points), `weapon` the main hand, `distance` ours from the
-- mob (nil: melee), `parry` (true: the build parries, Spirit Weapons), `mana` and `fsr` the pool and regen parts (nil:
-- 5000 and FSR), `uptime` the debuffs reported. The imbues are left out of the kit: the world has no weapon enchant
-- read (shaman_spec covers the reminder).
local PACKS = {
    -- Stormstrike, Maelstrom Weapon and Elemental Focus, a two-hander.
    Enhancement = {
        pack = "Enhancement (wowsims.com)",
        kit = {
            "lightning_bolt",
            "lightning_shield",
            "earth_shock",
            "flame_shock",
            "fire_nova",
            "stormstrike",
            "magma_totem", -- the re-pin build's totems (e2842f0a78; was Searing, Flametongue, Grace of Air)
            "strength_of_earth_totem",
            "mana_spring_totem",
            "windfury_totem",
            "rage_of_the_farseer", -- the build's talent (wowsims's)
        },
        spec = 100072,
        weapon = { 198, 298, 3.7 }, -- Wyr'raendor, the Rotcleaver (278217; wowsims db at f93a490633; was The Unstoppable Force, 3.6 s)
        -- its five pieces of The Spiritcaller's Rage: Stormstrike 7.5 s (at 8 s the dry-mana wait for it ties with Earth
        -- Shock's 247.5 mana, a tie the build does not have)
        items = { [1] = { 280957 }, [3] = { 280956 }, [5] = { 280955 }, [7] = { 280954 }, [8] = { 280953 } },
        parry = true, -- the build's Spirit Weapons (wowsims's applySpiritWeapons: CanParry)
        -- the log header's talents (09ff1b358c: Improved Stormstrike 1/2, so its regen and its cooldown reset are 50%
        -- rolls, not rank 2's always), Maelstrom Weapon 5/5 (the world stacks it on every landed swing, and the pack's
        -- Lightning Bolt line reads the talent), Call of Flame 3/3 (Flame Shock lasts 21 s, the log's; world-1, L2144)
        talents = header("shaman_enhancement"),
        -- wowsims's log (shaman_enhancement.log, f93a490633: Dwarf, 5350 mana; 6130 at 4348258107): 1.200 a tick casting
        -- (12 a second of the build's own parts, the 8 a second of its other regen buff included, + 5 from Mana Spring
        -- Totem, 10494, up while the totem stands); 3.738 outside the five-second rule with the totem, so the spirit part
        -- 37.38 - 17 = 20.38; Improved Stormstrike (1238931, DB2 aura 134 = 50) adds half of it while casting (2.719)
        mana = 5350,
        drinks = { major_mana_potion = 0.75, demonic_rune = 0.7 }, -- the APL's mana.pct<75 / <70 (DRINKS)
        fsr = { 20.38, 12, auras = { [1238931] = { share = 0.5 }, [10494] = { mp5 = 5, energize = true } } },
        uptime = { "flame_shock" },
    },
    -- wowsims/forever's Elemental build (defaults.siml at 4348258107; shaman_elemental.build.json, the log header's talents
    -- 3500331023101351-04-053150001001): the casts, the totems its pre-pull and list summon, Mana Tide Totem and Water
    -- Shield (its Restoration talents since 5ccdf7c064), at a caster's range.
    Elemental = {
        pack = "Elemental (wowsims.com)",
        spec = 100071,
        kit = {
            "lightning_bolt",
            "chain_lightning",
            "earth_shock",
            "flame_shock",
            "fire_nova",
            "elemental_mastery",
            "searing_totem",
            "magma_totem",
            "strength_of_earth_totem",
            "windfury_totem",
            "mana_spring_totem",
            "mana_tide_totem",
            "water_shield",
        },
        -- the log header's, but Elemental Fury at the DB2's one rank (wowsims 5)
        talents = (function()
            local t = header("shaman_elemental")
            t[16089] = 1
            return t
        end)(),
        -- Bandalar's Grasp (278209, build.json's main hand; wowsims 4348258107 db: 62-116, 2.6 s; was Headmaster's Charge)
        weapon = { 62, 116, 2.6 },
        -- wowsims's log (shaman_elemental.log, 4348258107, the same at f93a490633; 6145 / 33.23 / 47.85 at a4bb3482df): 5080 mana, 28.875 a
        -- second while casting (OtherID 2 Tag 1, 2.8875 a tick: Mana Spring Totem and Mindfulness's share included;
        -- 23.875 without the totem's 5, before it stands) and 40.75 outside the five-second rule (Tag 2, 14.507 in
        -- 0.356 s), so the spirit part 40.75 - 28.875 = 11.875. Mana Tide's buff (1325257): 363 every 3 s, 121 a second
        -- (the class file's MANA_TIDE): the totem's own ticks (MANA_TIDE below), not an fsr aura, which the replay would
        -- take out of the logged casting rate as one up all fight
        mana = 5080,
        drinks = { major_mana_potion = 0.8, demonic_rune = 0.7 }, -- the APL's mana.pct<80 / <70 (DRINKS)
        -- the log opens with a Major Spellblasting Potion (250937, the pack's own line since f93a490633) at 0.00, on the
        -- potion category's shared 120 s (wowsims consumable_potion.go), so its Major Mana Potion waits to 120.00
        opened = { major_mana_potion = true },
        fsr = { -- Mindfulness 3/3: 50% (wowsims's curve)
            11.875,
            23.875,
            share = 0.5,
            auras = { [10494] = { mp5 = 5, energize = true } },
        },
        distance = 20, -- the build's distanceFromTarget: the shocks reach 20 yd
        uptime = { "flame_shock" },
    },
}

-- The class data a press reads from a booted instance `H` (once per instance): each aura's ID, duration and stacks,
-- each ability's known rank IDs.
local cache = setmetatable({}, { __mode = "k" })
local function classData(H, C)
    if cache[H] then
        return cache[H]
    end
    local X = { aura = {}, ids = C.IDS }
    cache[H] = X
    for key, a in pairs(H.Hekili.Class.auras) do
        if type(key) == "string" and type(a) == "table" and a.id then
            local d = a.duration
            X.aura[key] = { id = a.id, duration = type(d) == "number" and d or 0, max_stack = a.max_stack }
        end
    end
    -- The world's own talent rules (the booted state's talents), restated from wowdb and wowsims/forever's spell data:
    -- Reverberation -0.2 s a rank on the shocks' 6 s, Call of Flame +3 s a rank on Flame Shock's 12 s, Trial by Fire +10 s a
    -- rank on Magma Totem's 20 s.
    local T = H.Hekili.State.talent
    X.shockCd = 6 - 0.2 * T.reverberation.rank
    X.flameShock = 12 + 3 * T.call_of_flame.rank
    X.magma = TOTEM.magma_totem[2] + 10 * T.improved_fire_nova.rank -- Trial by Fire: +10 s a rank (wowsims spell data)
    X.convection = T.convection.rank
    X.thunder = T.call_of_thunder.rank
    X.totemic = T.totemic_focus.rank
    X.alacrity = ALACRITY[T.elemental_alacrity.rank] or 0
    X.maelstromRank = T.maelstrom_weapon.rank
    X.overload = T.lightning_overload.rank
    X.windfury = windfuryIds()
    -- rank 1: a 50% roll (wowsims 09ff1b358c); rank 2 always (no roll); none: no aura
    X.ssChance = ({ 0.5, 1 })[T.improved_stormstrike.rank] or 0
    return X
end

local function content(name)
    local P = PACKS[name]
    local C = { PACK = P.pack, IDS = {} }
    C.SPEC = P.spec

    function C.character()
        local w = class()
        local known = {}
        for _, key in ipairs(P.kit) do
            local a = assert(w.abilities[key], key)
            local ids = { a.id }
            for _, id in ipairs(type(a.copy) == "table" and a.copy or {}) do
                ids[#ids + 1] = id
            end
            C.IDS[key] = ids
            for _, id in ipairs(ids) do
                known[#known + 1] = id
            end
        end
        return {
            class = "SHAMAN",
            classID = M.CLASS_ID,
            specID = M.CLIENT_SPEC,
            level = 60,
            known = known,
            talents = P.talents or {},
            power = { type = MANA, token = "MANA", max = P.mana or 5000 },
            speed = { P.weapon[3] },
            items = P.items,
        }
    end

    -- The class's world hooks on us, from the class file's aura IDs: our landed swing stacks Maelstrom Weapon; a hit
    -- that lands on us spends a Lightning Shield charge.
    local function hooks(W, us)
        us.health, us.healthMax = 1e9, 1e9 -- never killed: see C.WORLD
        if P.drinks then -- in combat, each drink once the pool is under its share (checked every 0.1 s, between casts)
            local presses = {}
            for i, d in ipairs(DRINKS) do
                presses[i] = { -- off the GCD, free, its item spent at the use (W.press's reagent)
                    spell = d[3],
                    ids = { d[3] },
                    cost = 0,
                    pt = MANA,
                    offGcd = true,
                    reagent = { d[2], 1 },
                    effect = function()
                        us.cdUntil[d[1]] = W.t + 120
                        W.emit({ kind = "itemCooldown", src = us, item = d[2], key = d[1], cd = 120 })
                        W.gain(us, d[4] + (2 * W.rng.next() - 1) * d[5])
                    end,
                }
            end
            local fighting = false
            local function sip()
                -- the pull: the opener's shared cooldown starts, when its category is free (a cooldown the last fight
                -- left running through the gap, loop.run's carry, keeps the opener in the bag)
                if W.combat and not fighting and P.opened then
                    for _, d in ipairs(DRINKS) do
                        if P.opened[d[1]] and W.t >= (us.cdUntil[d[1]] or 0) then
                            us.cdUntil[d[1]] = W.t + 120
                            W.emit({ kind = "itemCooldown", src = us, item = d[2], key = d[1], cd = 120 })
                        end
                    end
                end
                fighting = W.combat
                if W.combat then
                    for i, d in ipairs(DRINKS) do
                        local share = P.drinks[d[1]]
                        if
                            share
                            and (us.level or 60) >= d[6]
                            and us.power < share * us.powerMax
                            and W.t >= (us.cdUntil[d[1]] or 0)
                            and W.items(us, d[2]) > 0
                        then
                            W.press(us, d[1], presses[i])
                        end
                    end
                end
                W.at(W.t + 0.1, sip)
            end
            W.at(W.t, sip)
        end
        local A = class().auras
        local X = { aura = {} }
        for _, key in ipairs({ "maelstrom_weapon", "lightning_shield", "water_shield" }) do
            X.aura[key] = { id = A[key].id, duration = A[key].duration, max_stack = A[key].max_stack }
        end
        X.maelstromRank, X.windfury = (P.talents or {})[408498], windfuryIds()
        local ls = A.lightning_shield.id
        local iss = (P.talents or {})[1223031]
        us.landed = function(W, act, hand)
            if act == "WOUND" then
                maelstrom(W, us, X)
                if hand == 1 then
                    windfuryStrike(W, us, X)
                end
            end
        end
        -- Improved Stormstrike's rank effect 2 (wowsims talents_enhancement.go:218-231): at 2/2 a dodge or parry of an
        -- attack on us resets Stormstrike's cooldown (rank 1: a 50% roll)
        us.took = function(W, _, act)
            if iss and (act == "DODGE" or act == "PARRY") and (iss == 2 or W.rng.chance(0.5)) then
                W.resetCooldown(us, "stormstrike", { A.stormstrike.id })
            end
            if act == "WOUND" or act == "BLOCK" then -- landed (wowsims OutcomeLanded; a partial block is a WOUND here)
                waterGlobe(W, us, X)
            end
            local a = us.auras[ls]
            if a and act == "WOUND" then
                a.stacks = a.stacks - 1
                if a.stacks <= 0 then
                    us.auras[ls] = nil
                end
                W.emit({
                    kind = "aura",
                    dst = us,
                    aura = ls,
                    stacks = math.max(0, a.stacks),
                    expires = a.stacks > 0 and a.expires or 0,
                    duration = a.stacks > 0 and a.duration or 0,
                })
            end
        end
    end

    -- Level 60 against a level 60 mob swinging at us, at the pack's distance (melee unless set), its weapon, its mana
    -- (5000 unless set) full and under the five-second rule. Neither side dies (the mob's health here, ours in `hooks`): each fight ends at its stop, out of
    -- combat. A kill ends the loop before the client sees it, so the next fight's prepull would be believed in combat
    -- and its totem slots never read (a harness quirk every pack shares; the totems are the first to feel it).
    C.WORLD = {
        level = 60,
        weapons = { P.weapon },
        max = P.mana or 5000,
        fsr = { [MANA] = P.fsr or FSR },
        power = P.mana or 5000,
        mobHealth = 1e9,
        distance = P.distance,
        canParry = P.parry == true, -- only with Spirit Weapons (wowsims's talents_enhancement.go)
        bags = P.drinks and { [DRINKS[1][2]] = 5, [DRINKS[2][2]] = 5 },
        script = hooks,
    }

    -- No other power read (mana is secret in combat); our attack speed read out of combat (probe W PR2).
    C.OBSERVE = { powerTokens = { [MANA] = "MANA" }, playerSpeed = true }
    C.SHARED = { earth_shock = "flame_shock", flame_shock = "earth_shock" } -- the shocks' category (resolve's and the replay's)

    -- No power is swing-paid.
    function C.gain()
        return 0
    end

    --- The resolved press of `key` from instance `H` (the oracle's: its state is true): the highest known rank's ID
    --- and every known rank's (a shock's with the other shock's: the client answers the shared cooldown on both), the
    --- cost (Clearcasting and Maelstrom Weapon on the world's us `e`), the cooldown, GCD and cast time, the
    --- mapping's effects. Raises "unmapped key".
    function C.resolve(key, H, e)
        local m = M.MAP[key]
        if not m then
            error("unmapped key " .. tostring(key), 2)
        end
        local a = H.Hekili.Class.abilities[key]
        local X = classData(H, C)
        local S = H.Hekili.State
        local VS = H.ns.VirtualState
        local own = C.IDS[key] or { a.id } -- a racial (the content's race) is no kit key
        local ids = own
        if C.SHARED[key] then
            ids = {}
            local members = { key, C.SHARED[key] }
            table.sort(members) -- the category's ranks in one order whichever member is cast
            for _, k in ipairs(members) do
                for _, id in ipairs(C.IDS[k]) do
                    ids[#ids + 1] = id
                end
            end
        end
        -- Clearcasting and Maelstrom Weapon from the world's us `e` (the loop's, at the press), not the oracle: the
        -- leveling brackets never step the oracle; no world, no aura
        local auras = e and e.auras or {}
        local cc = auras[X.aura.clearcasting.id]
        local mw = auras[X.aura.maelstrom_weapon.id] and auras[X.aura.maelstrom_weapon.id].stacks
        local em = auras[X.aura.elemental_mastery.id] ~= nil
        local spellID = VS.KnownID(a.id)
        local rank = rankOf(own, spellID)
        local cast = 0 -- every press is instant but the casts (CAST), Lightning Bolt's less 20% a Maelstrom stack
        if CAST[key] then
            cast = math.max(0, CAST[key][rank] - X.alacrity - ((em and MASTERED[key]) and 0.5 or 0))
            if key == "lightning_bolt" then
                cast = cast * math.max(0, 1 - 0.2 * (mw or 0))
            end
        end
        local p = {
            spell = spellID,
            ids = ids,
            cost = costOf(
                key,
                rank,
                cc ~= nil,
                mw or 0,
                S.talent.shamanistic_focus.rank > 0,
                X.convection,
                X.thunder,
                X.totemic
            ),
            pt = MANA,
            cooldown = tonumber(a.cooldown) or S.action[key].cooldown or 0,
            restartsSwing = a.restartsSwing,
            gcd = GCD[a.gcd or "spell"],
            offGcd = a.gcd == "off",
            cast = cast,
            refund = world.refundOf(H.Hekili.Class, key), -- an avoid gives back the kit's share (W.hit)
            outcomes = M.OUTCOMES[key], -- nil: the special melee tables
        }
        if cast > 0 then -- a cast bar pays at its landing with the world's auras then (owner, L1383); checked at `cost`
            local sf = S.talent.shamanistic_focus.rank > 0
            p.price = function(_, w)
                local stacks = w.auras[X.aura.maelstrom_weapon.id]
                local free = w.auras[X.aura.clearcasting.id] ~= nil
                return costOf(key, rank, free, stacks and stacks.stacks or 0, sf, X.convection, X.thunder, X.totemic)
            end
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
        end
        return p
    end

    --- The client's usability answers for every known rank of every mapped kit ability: unusable (not for power)
    --- when the mapping's requirement fails in the true world, else usable when mana covers the cost, short when not.
    function C.usable(H)
        local out = {}
        local X = classData(H, C)
        local sf = H.Hekili.State.talent.shamanistic_focus.rank > 0 -- the build's (the booted oracle's talents)
        for key, m in pairs(M.MAP) do
            if H.Hekili.Class.abilities[key] and C.IDS[key] then
                for rank, id in ipairs(C.IDS[key]) do
                    out[#out + 1] = {
                        id,
                        function(W, e, power)
                            if m.requires and not m.requires(W, e, X) then
                                return false, false
                            end
                            local mw = e.auras[X.aura.maelstrom_weapon.id]
                            local cc = e.auras[X.aura.clearcasting.id] ~= nil
                            local c =
                                costOf(key, rank, cc, mw and mw.stacks or 0, sf, X.convection, X.thunder, X.totemic)
                            return power >= c, power < c
                        end,
                    }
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

M.Enhancement = content("Enhancement")
M.Elemental = content("Elemental")

return M
