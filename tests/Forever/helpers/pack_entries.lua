-- tests/Forever/helpers/pack_entries.lua: a built pack list's entries for a check that walks every line. `flat(entries)`
-- gives each entry and, right after a sequence line, its members (make_pack's `steps`, as Options.lua ParseActionList
-- builds them), so a member is checked like any line. `LINE`: the engine's window-line actions, never an ability.
-- `SHARED`: the shared content's lines every pack carries (translator rule 25, L1808) and the settings they read, which
-- a class-file-only registry lacks; and every on-use item's key (Hekili_Shared/Shared/Items.lua's generated ON_USE,
-- TRK-1), the translator's direct lines for a named item cast.
local SHARED = {
    healthstone = true,
    healing_potion = true,
    healthstone_health = true,
    healing_potion_health = true,
    demonic_rune = true, -- Hekili_Shared/Shared/Consumables.lua (Balance's autocast cooldowns at a4bb3482df)
    dark_rune = true, -- TR-A (L2234): beside it at 09ff1b358c (Balance, Feral)
    thistle_tea = true, -- TR-A: Feral's selectedConjured line
    use_defensive_items = true, -- TRK-3: the defensive on-use items' line (rule 25) and its threshold
    use_defensive_items_health = true,
    adaptive_combat_assistant_offensive = true, -- TRK-3: Items.lua's OFFENSIVE_TOO keys (Protection Warrior)
    defenders_grip_stabilizer_offensive = true,
}
local f = assert(io.open("src/Hekili_Shared/Shared/Items.lua"))
for key in f:read("*a"):gmatch('\n    { %d+, "([%w_]+)"') do
    SHARED[key] = true
end
f:close()

return {
    SHARED = SHARED,
    LINE = { sequence = true, strict_sequence = true, restart_sequence = true, open_window = true, close_window = true },
    flat = function(entries)
        local out = {}
        for _, e in ipairs(entries) do
            out[#out + 1] = e
            for _, m in ipairs(e.steps or {}) do
                out[#out + 1] = m
            end
        end
        return out
    end,
}
