-- tests/Game/harness/rage_taken.lua: the one damage-taken rage rule the loop worlds opt into through W.takenRage
-- (world.lua), written from wowsims/forever's source, NOT from a class file's `taken` (an independent truth). At PINS
-- (every opting spec's tools/wowsims/export.lua SPEC_PIN is one; warrior_world_spec.lua checks it): sim/core/rage.go:105-135 a
-- landed physical white hit pays 2.5 x (1 - A) x the hit before armor / c, :34-61 A by the attacker's level (rows
-- interpolated, the first row below the table, the last above), :63-66 c. A world adds its own multiplier and gate (Bear
-- Form's bar, Berserker Rage's x2). A crit's or crush's multiplier is inside the amount; no draw.
local M = {}

M.PINS = {
    -- 09ff1b358c (1.1.0, DRU-110): sim/core/rage.go differs from a4bb3482df (where the rule was written) in four
    -- comment lines only
    ["09ff1b358ce507215275f1a429d74ef9694b6c68"] = true,
    -- 4348258107 (1.2.0 RP0-120, L2339): sim/core/rage.go identical to 09ff1b358c's (no commit 09ff1b358c..4348258107)
    ["4348258107ffbd121e01c4e46f3624b9e3f4094b"] = true,
}
local A_LEVEL = { 38, 42, 44, 46, 47, 50, 55, 59, 63 }
local A_REDUCTION = { 0.218, 0.239, 0.31, 0.36, 0.377, 0.38, 0.381, 0.38, 0.40 }

--- The rage a landed white hit of `preArmor` damage (before armor) from an attacker of `level` pays.
function M.amount(preArmor, level)
    local a = A_REDUCTION[#A_REDUCTION]
    if level <= A_LEVEL[1] then
        a = A_REDUCTION[1]
    else
        for i = 2, #A_LEVEL do
            if level <= A_LEVEL[i] then
                a = A_REDUCTION[i - 1]
                    + (A_REDUCTION[i] - A_REDUCTION[i - 1])
                        * (level - A_LEVEL[i - 1])
                        / (A_LEVEL[i] - A_LEVEL[i - 1])
                break
            end
        end
    end
    local c = 0.0091107836 * level * level + 3.225598133 * level + 4.2652911
    return 2.5 * (1 - a) * preArmor / c
end

return M
