-- Hekili_Shared/Shared/Auras.lua
-- The auras every class shares on Forever (shared-content spec §4.1), through Engine/Schema/Shared.lua into `all`: auras others
-- put on the player, which the player's aura walk reads in combat (lust, Power Infusion, dispellable
-- debuffs), the per-school lockouts, and four id-less stubs for the keys core still reads by name. Lusts and lockouts
-- Forever's DB2 lacks, the target-side reads (a target's auras are secret in combat, but Thunderfury's slow, which a priority names) and the absorbs are left out (spec §4.1);
-- class buffs live in their class files, except the Spirit buffs every class carries from others (below), and racials
-- in the race packs.

local Client = Hekili.Client
local L = Hekili:GetLocale("Hekili_Shared")
local C_LossOfControl = Client.C_LossOfControl
local GetActiveLossOfControlData, GetActiveLossOfControlDataCount =
    C_LossOfControl.GetActiveLossOfControlData, C_LossOfControl.GetActiveLossOfControlDataCount
local GetDebuffDataByIndex, UnpackAuraData = Client.C_UnitAuras.GetDebuffDataByIndex, Client.AuraUtil.UnpackAuraData

-- The classic UnitDebuff over the client's aura rows (Engine/Sim/Utils.lua's, which content does not reach).
local function UnitDebuff(unit, index, filter)
    return UnpackAuraData(GetDebuffDataByIndex(unit, index, filter))
end

local shared = Hekili:NewShared()

-- Per school, whether an interrupt has it locked out at the query time (C10): `locked_out_fire` and so on, from
-- C_LossOfControl (plain; its `lockoutSchool` was seen secret in combat, live 2026-12-05, `startTime` and `duration`
-- are guarded defensively); a lockout's `lockoutSchool` is the mask of the schools it locks (0: no school).
local SCHOOLS = Hekili.SCHOOL
local floor, issecretvalue = math.floor, Client.issecretvalue
for school, mask in pairs(SCHOOLS) do
    local name = _G["STRING_SCHOOL_" .. school:upper()] or school -- the client's own word
    -- shortcut: allocates a table per active lockout per read (C_LossOfControl.GetActiveLossOfControlData); upgrade before a caster APL reads locked_out_* in combat
    shared:RegisterStateExpr("locked_out_" .. school, function()
        local count = GetActiveLossOfControlDataCount()
        if issecretvalue(count) then
            return false
        end
        for i = 1, count do
            local event = GetActiveLossOfControlData(i)
            if issecretvalue(event) then
                return false
            end
            local locks, start, duration =
                event and event.lockoutSchool, event and event.startTime, event and event.duration
            -- a field secret in combat (live 2026-12-05) is unknown: no lockout, as before this read existed
            if
                not (issecretvalue(locks) or issecretvalue(start) or issecretvalue(duration))
                and locks
                and start
                and duration
                and floor(locks / mask) % 2 == 1
                and start + duration > query_time
            then
                return true
            end
        end
        return false
    end, {
        label = L["%s Locked Out"]:format(name),
        doc = L["Yes while an interrupt keeps you from casting spells of this school; no when the game hides it in combat."],
        category = L["Interrupted"],
        type = "bool",
        say = {
            yes = L["Your spells of this school are locked out: %s"]:format(name),
            no = L["Your spells of this school are not locked out: %s"]:format(name),
        },
    })
end

-- The player's first debuff of one dispel type (the RAID filter: ones the player could dispel), as an aura.
local function dispellable(dispelType)
    return function(t)
        local i = 1
        local name, _, count, debuffType, duration, expirationTime = UnitDebuff("player", i, "RAID")

        while name do
            if debuffType == dispelType then
                break
            end

            i = i + 1
            name, _, count, debuffType, duration, expirationTime = UnitDebuff("player", i, "RAID")
        end

        if name then
            t.count = count > 0 and count or 1
            t.expires = expirationTime > 0 and expirationTime or query_time + 5
            t.applied = expirationTime > 0 and (expirationTime - duration) or query_time
            t.caster = "nobody"
            return
        end

        t.count = 0
        t.expires = 0
        t.applied = 0
        t.caster = "nobody"
    end
end

local auras = {
    -- Core reads voidbinding/shadowform by name (State.lua: the cooldown read, `prowling`; the GCD rule reads none of
    -- these); none exists on Forever, so each is a stub with no ID, never up. Smaller than the core edit removing the
    -- reads (spec §4.1).
    voidbinding = {},
    voidform = {},
    shadowform = {},
    adrenaline_rush = {},

    -- State.lua's cooldowns toggle override reads buff.bloodlust.up. Forever's one haste "Bloodlust" (DB2: 3 s cast, no
    -- duration, no class): kept until the checkpoint shows what a Shaman's lust puts on the player (spec §7 Q2).
    bloodlust = {
        alias = { "bloodlust_actual" },
        aliasMode = "first",
        aliasType = "buff",
        duration = 3600,
    },

    bloodlust_actual = {
        id = 1245940,
        duration = 3600, -- until cancelled (DB2 -1); the player walk reads the real expiry
        shared = "player",
        max_stack = 1,
    },

    -- Weapon enchants (C4): the hand's imbue layer (Shaman imbues, probed; poisons, Firestone, Spellstone and scrolls of
    -- imbue inferred from the DB2's effect), never its temporary layer (stones and oils, inferred). Id-less pseudo-auras read from C_Item.GetWeaponEnchantInfo, in combat too, the
    -- charges as stacks; a pack's apply ability `applyBuff`s one to model it between reads. A single imbue or poison
    -- is its pack's own `enchants` aura (buff.windfury_weapon, buff.deadly_poison).
    main_hand_enchant = {
        weaponEnchant = 0,
        duration = 3600,
        max_stack = 1,
    },
    off_hand_enchant = {
        weaponEnchant = 1,
        duration = 3600,
        max_stack = 1,
    },

    -- Another Priest's on the player (State.lua's infusion toggle); 15 s on Forever (DB2).
    power_infusion = {
        id = 10060,
        duration = 15,
        max_stack = 1,
        shared = "player",
        dot = "buff",
    },

    -- Innervate on the player, a Druid's own or another's (DB2 29166, 20 s); its regen is the entry below.
    innervate = {
        id = 29166,
        duration = 20,
        max_stack = 1,
        shared = "player",
        dot = "buff",
    },

    -- Blessing of Wisdom on the player, a Paladin's (every rank; the Paladin pack's own key replaces it there): its
    -- regen is the entry below.
    blessing_of_wisdom = {
        id = 19742,
        copy = { 19850, 19852, 19853, 19854, 25290, 25894, 25918 },
        duration = 300,
        max_stack = 1,
        shared = "player",
        dot = "buff",
    },

    -- The Spirit buffs another class puts on the player, here so every class's belief knows them (the stat split, L971:
    -- a fall in combat takes its Spirit out of what a cast reads, Life Tap's; the regen entries read Spirit only at the
    -- build and the pull), each one's Spirit by the aura's own spell ID, which names its rank (wowsims
    -- spells_auto_gen.go, aura 29 A_MOD_STAT): Divine Spirit misc 4, +17/23/33/40, Prayer of Spirit +40; Mark of the
    -- Wild misc -1 (every stat), +3/5/8/11/14/16 at ranks 2-7 (rank 1 is armor only), Gift of the Wild +14/16. The Priest and Druid packs cast them (their abilities apply these keys).
    divine_spirit = {
        id = 14752,
        copy = { 14818, 14819, 27841, 27681 }, -- 27681: Prayer of Spirit
        duration = 3600,
        max_stack = 1,
        stats = { [5] = { [14752] = 17, [14818] = 23, [14819] = 33, [27841] = 40, [27681] = 40 } },
    },
    mark_of_the_wild = {
        id = 1126,
        -- 1291335/1310503: Forever's own rank 7 (level 60) beside 9885, same name; not in wowsims's data: assumed 9885's
        copy = { 5232, 6756, 5234, 8907, 9884, 9885, 1291335, 1310503 },
        duration = 3600,
        max_stack = 1,
        stats = {
            [5] = {
                [5232] = 3,
                [6756] = 5,
                [5234] = 8,
                [8907] = 11,
                [9884] = 14,
                [9885] = 16,
                [1291335] = 16,
                [1310503] = 16,
            },
        },
    },
    gift_of_the_wild = {
        id = 21849,
        copy = { 21850 },
        duration = 3600,
        max_stack = 1,
        stats = { [5] = { [21849] = 14, [21850] = 16 } },
    },

    -- Thunderfury's slow (the weapon's proc; no cast of ours applies it, so it reads up only from the client: a target's
    -- auras are secret in combat, hence down there): registered so the wowsims priorities' `!debuff.thunderfury.up` term translates.
    thunderfury = {
        reapplies = true, -- L451: it comes back on its own
        id = 27648,
        duration = 12,
        max_stack = 1,
        shared = "target",
    },

    dispellable_curse = { generate = dispellable("Curse") },
    dispellable_poison = { generate = dispellable("Poison") },
    dispellable_disease = { generate = dispellable("Disease") },
    reversible_magic = { generate = dispellable("Magic") },
}

-- The weapon enchant 8217's proc buff (wowsims enchants.go revelationBuffs), one id per class group, 15 s, one charge: the
-- mage, priest, druid, hunter and paladin ones (the Warlock's and Shaman's are their packs' own `revelation`).
for _, id in ipairs({ 1248808, 1323377, 1323400, 1323410, 1323419 }) do
    auras["revelation_" .. id] = { id = id, duration = 15, max_stack = 1, reapplies = true }
end

-- The player's magic debuffs only, as reversible_magic: a target's buffs are secret in combat (spec §4.1, rule 4).
auras.dispellable_magic = { generate = auras.reversible_magic.generate }

for key, def in pairs(auras) do
    shared:RegisterAura(key, def)
end

-- Innervate (DB2 29166), as wowsims/forever e4ef929e54 applies its two effects (sim/core/spelldata/
-- parse_effects_table.go, mana.go:176-183): aura 110 +400% as Innervate's multiplier (the spirit regen and the gear and
-- buff MP5 x 5; a periodic energize such as Mana Spring or Blessing of Wisdom ticks its own amount: an `energize` entry
-- stays x 1) and aura 134 100% (all of the spirit regen while casting), so 5 x (MP5 + the full spirit regen) inside the
-- five-second rule too. On every mana user: the Druid casting it on itself, or another Druid's on the player. Its seconds
-- weigh the calibration. Seen on a non-Druid only through the player's out-of-combat aura walk (an Innervate before the
-- pull): in combat the player's auras are not plain and no cast of ours opens it.
shared:RegisterRegenMod({ resource = "mana", aura = "innervate", spirit = 5, share = 1, mp5Mult = 5 })

-- Blessing of Wisdom (L2350, l2350-ruling.md): a periodic energize every 5 s (wowsims 4348258107 spells_auto_gen.go,
-- A_PERIODIC_ENERGIZE PeriodMs 5000), so Innervate leaves it unscaled: its rank's tick / 5 a second by the aura's own
-- spell ID (12/18/24/30/36/40 a tick at 19742/19850/19852/19853/19854/25290, Greater 25894 36, 25918 40), up to x 1.2
-- with the caster's Improved Blessing of Wisdom (20244/20245, +10% / +20%), which the player cannot see.
shared:RegisterRegenMod({
    resource = "mana",
    aura = "blessing_of_wisdom",
    energize = true,
    mp5Top = 1.2,
    mp5 = {
        [19742] = 2.4,
        [19850] = 3.6,
        [19852] = 4.8,
        [19853] = 6.0,
        [19854] = 7.2,
        [25290] = 8.0,
        [25894] = 7.2,
        [25918] = 8.0,
    },
})
