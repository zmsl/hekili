-- tests/Forever/loop_target_if_spec.lua (lane TIF-E, target-if-design.md section 2): the icons stay steady with a Target
-- Condition. A Warrior in a fight against several enemies of unlike lives, the real LibTimeToDie over the harness's
-- LibHiddenValues (arm "ttd"; both plates' health and time to die move as in play), the player following the swap mark
-- and staying there. Counted: how often the first icon's swap goes and is back within 3 s with no press and no target
-- change between, so by the other enemies' facts alone (a time to die round the number, a health read that drops out);
-- and every time the swap comes or goes with no press or target change in the last half second. With `ignores` the player
-- never follows it (the target stays, its GCD nearly always runs): there every change counts, whatever came before it.
local loop = require("Game.harness.loop")
local ab = require("Game.harness.ab")
local ww = require("Forever.helpers.warrior_world")

-- one fight with `line` over a filler: swaps that went and came back, swap icons seen, followed, and every change
local function fight(line, swaps, seed, lives, ignores)
    local L = loop.new(ww)
    for _, H in ipairs({ L.us, L.oracle }) do
        -- nothing beside it but a filler that costs as much or more, so no rage or cooldown moves the icon
        H.Hekili.DB.profile.packs[ww.PACK].lists = {
            default = {
                { action = line[1], target_if = line[2], criteria = line[3], enabled = true },
                { action = "sunder_armor", enabled = true },
            },
        }
        H.Hekili:LoadScripts()
        assert(H.Hekili.Scripts.DB[ww.PACK .. ":default:1"].Other)
    end
    local o = { mobHealths = {}, drains = {}, duration = 90, arm = "ttd", trace = false, stayCycle = not ignores }
    for i, life in ipairs(lives) do -- mob 1 is ours and lives longest: the harness ends combat when it dies
        o.mobHealths[i] = life * (i == 1 and 400 or 100)
        o.drains[i] = { mob = i, dps = 100 }
    end
    local swap, left, why, backs, seen, trail = nil, nil, nil, 0, 0, {}
    local moves, was, since = 0, nil, 0
    o.on = function(run, steps, t)
        for _, st in ipairs(steps) do
            st.H.Hekili.Engine.settings.specs[st.H.Hekili.State.spec.id].cycle = swaps
        end
        if t < loop.PULL then
            return
        end
        local H = steps[1].H
        for i = 1, #lives do
            local k = "nameplate" .. i
            H.ctl.unitIs[k] = H.ctl.guid[k] == H.ctl.guid.target and "target" or nil
            H.ctl.inRange[k] = true
        end
        local out = H.Hekili.Engine.Output.Primary
        local r = out.recs[1]
        local now = out.count > 0 and r.indicator == "cycle" and r.actionName or false
        local cause = run.presses .. " " .. tostring(H.ctl.guid.target)
        seen = seen + (now and 1 or 0)
        if cause ~= was then
            was, since = cause, t
        end
        moves = moves + (swap ~= nil and now ~= swap and (ignores or t - since > 0.5) and 1 or 0)
        if swap and not now then
            left, why = t, cause
        elseif now and not swap and left and t - left < 3 and why == cause then
            backs = backs + 1
            trail[#trail + 1] = ("%.1f-%.1f"):format(left - loop.PULL, t - loop.PULL)
        end
        swap = now
    end
    local record, check = ab.record, ab.check
    ab.record, ab.check = function() end, function() end -- a priority of our own: no row of the pack's is meant
    local ok, run = pcall(loop.run, L, seed, o, { { H = L.us } })
    ab.record, ab.check = record, check
    assert(ok, run)
    assert.are.same({ 0, 0 }, { run.errors, run.raises })
    return backs, seen, run.cyclePresses, table.concat(trail, "; "), moves
end

describe("Target Condition's icons in a fight #loop", function()
    for name, w in pairs({
        ["a debuff and the time to die"] = { { "rend", "refreshable&target.time_to_die>15" }, { 100, 45, 60, 80 } },
        ["the time to die in Conditions"] = {
            { "rend", "refreshable", "target.time_to_die>15" },
            { 100, 45, 60, 80 },
        },
        ["Execute on a low mob"] = { { "execute", "target.health.pct<=20" }, { 100, 60, 45, 80 } },
    }) do
        it(name, function()
            local all, moved, trails = 0, 0, {}
            for seed = 1, 4 do
                local backs, seen, presses, trail, moves = fight(w[1], true, seed, w[2])
                print(
                    ("%s, seed %d: %d swap icons, %d followed, %d came back, %d changes"):format(
                        name,
                        seed,
                        seen,
                        presses,
                        backs,
                        moves
                    )
                )
                moved = moved + moves
                assert.is_true(seen > 0 and presses > 0)
                all, trails[seed] = all + backs, trail
            end
            -- the design's bound: 2 changes a minute (one back is two), over the four 90 s fights
            assert.is_true(all * 2 / 6 <= 2, table.concat(trails, " | "))
            assert.is_true(moved / 6 <= 2, moved .. " changes in 6 minutes")
            assert.are.equal(0, (select(2, fight(w[1], false, 1, w[2]))))

            moved = 0
            for seed = 1, 4 do -- one other enemy, its life about to be too short in the middle of the fight
                local _, seen, _, _, moves = fight(w[1], true, seed, { 100, 60 }, true)
                print(("%s, not followed, seed %d: %d swap icons, %d changes"):format(name, seed, seen, moves))
                assert.is_true(seen > 0)
                moved = moved + moves
            end
            assert.is_true(moved / 6 <= 2, moved .. " changes in 6 minutes, not followed")
        end)
    end
end)
