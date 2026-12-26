-- Hekili_Shared/Races/HighOrderSkyborne.lua
-- The High Order Skyborne (Alliance; ChrRaces 95: wowsims tools/database/dbc/util.go:44-52, ui/sim/proto/utils.ts:62),
-- one of Forever's two Skyborne races (skill line 2980; the Windshaper, Horde, 96, has no file: its Skysight is a
-- movement utility). Its Forever racial (DB2 build 70707 for the skill line; Read Ley Line and Energized values from wowsims racials.go dev notes, SkillLineAbility 55323: RaceMasks_1 bit 32 only): Read Ley
-- Line (1259705: 0.5 s cast since wowsims #800 (the DB2's 2 s), on the GCD, 120 s), which grants Energized (1270842):
-- on a mana user wowsims multiplies the whole mana regen, mp5 and spirit, by 1.5 for 15 s since the 26 Oct dev notes
-- (sim/core/racials.go; x 2 if Attuned, unreadable: ignored; ends under Innervate, unmodelled).
-- Shared passives (both Skyborne races): Wind Blessed (1259710; wowsims +3% attack and cast speed: the client's haste,
-- Hekili reads it) and Elemental Insight (1259707: +5% damage vs Elementals; no damage model). No resource maximum or
-- cost modifier. The UnitRace token is unconfirmed: the race ID decides (Engine/Schema/Races.lua).

local race = Hekili:NewRace("HighOrderSkyborne", 95)

race:RegisterAbility("read_ley_line", {
    id = 1259705,
    -- DB2 71619: InterruptFlags 0x8; wowsims EV-0334's rule
    restartsSwing = true,
    cast = 0.5,
    cooldown = 120,
    gcd = "spell",
    startsCombat = false,
    toggle = "cooldowns",

    handler = function()
        applyBuff("energized")
    end,
    -- The belief's now-state of the cast (event-facade spec §12a)
    now = function()
        applyBuff("energized")
    end,
})

race:RegisterAura("energized", {
    id = 1270842,
    duration = 15, -- wowsims racials.go (26 Oct dev notes)
    max_stack = 1,
})

-- the whole mana regen x 1.5 while Energized is up; a class with no mana resource (Warrior, Rogue) ignores it
race:RegisterRegenMod({ resource = "mana", aura = "energized", mult = 1.5 })
