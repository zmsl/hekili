-- tests/Forever/loop_warlock_nightfall_spec.lua (issue #27, ledger L2415): with our auras secret in combat (ab.lua's
-- live-auras arm: the class's real Cooldown Manager layout, the fixture's), Shadow Trance is seen only through the
-- Cooldown Manager's Nightfall item 199820. While the proc is truly up and the oracle (our auras plain) shows the instant
-- Shadow Bolt, ours shows it too.
local loop = require("Game.harness.loop")
local ab = require("Game.harness.ab")
local w = require("Forever.helpers.warlock_world")

local function procTicks(content, seed)
    local L = loop.new(content)
    local up, shown = 0, 0
    local arm = ab.arm
    ab.arm = function() -- the observer's knobs follow HEKILI_AB's arm (ab.observe), not the run's own
        return "live-auras"
    end
    local ok, err = pcall(loop.fight, L, seed, {
        arm = "live-auras",
        on = function(run, steps, t)
            local n = run.combat
            if n > 0 and steps[1].H == L.us and steps[2] and run.theirs[n] == "shadow_bolt" then
                if loop.auraUp(run.W.ents[1], { 17941 }, t) then
                    up = up + 1
                    shown = shown + (run.ours[n] == "shadow_bolt" and 1 or 0)
                end
            end
        end,
    })
    ab.arm = arm
    assert(ok, err)
    return up, shown
end

-- Affliction only: SM Ruin's filler is the hard-cast Shadow Bolt, so its first icon is Shadow Bolt with or without the
-- proc seen (10 of 13 proc ticks before the fix); the accuracy arms measure it.
describe("Nightfall's Shadow Trance under live aura secrecy #warlock", function()
    it("Affliction shows the instant Shadow Bolt while the proc is up (the Cooldown Manager's Nightfall)", function()
        local up, shown = procTicks(w.Affliction, 1)
        print(("\nlive-auras Affliction seed 1: proc ticks %d, ours shows Shadow Bolt %d"):format(up, shown))
        assert.is_true(up >= 5, "proc ticks " .. up)
        -- before the fix 0 of 161; the copy with the glow read kept 6 of 161 (the false glow takes it down)
        assert.is_true(shown >= 0.8 * up, ("shown %d of %d"):format(shown, up))
    end)
end)
