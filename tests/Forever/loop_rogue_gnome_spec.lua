-- tests/Forever/loop_rogue_gnome_spec.lua (GNOME-120, ledger L2317): the Rogue loop worlds as a Gnome (rogue_world's
-- Gnome contents): Eureka! known for a Gnome only, its press landing, and the pool-before-Eureka hold the wowsims
-- packs carry (every line after "Gnome Eureka - Should Cast" waits for energy.lo>=90 while Eureka! is ready).
-- The readings of the three specs are `GNOME_READ=1 busted ...` (printed, not gated).
local headless = require("Game.harness.headless")
local loop = require("Game.harness.loop")
local pack_gate = require("Forever.helpers.pack_gate")
local rw = require("Forever.helpers.rogue_world")

local SPECS = { "Assassination", "Combat", "Subtlety" }
local EUREKA = 1259812 -- the Rogue's Eureka! (Hekili_Shared/Races/Gnome.lua)
local ENERGY = 3

describe("the Gnome Rogue loop worlds", function()
    for _, name in ipairs(SPECS) do
        local C = rw.Gnome[name]
        local function boot(content)
            local H = headless.new({ character = content.character(), pack = content.PACK })
            assert.are.same({}, H.loadErrors)
            return H
        end

        it(name .. ": Eureka! is known for the Gnome only, and the world maps it", function()
            local H = boot(C)
            assert.are.equal("Gnome", C.character().race)
            assert.is_true(H.ctl.known[EUREKA] == true)
            assert.is_true(H.Hekili.State:IsKnown("eureka") and true or false)
            assert.is_function(rw.MAP.eureka.effect)
            local other = boot(rw[name])
            assert.is_nil(other.ctl.known[EUREKA])
            assert.is_falsy(other.Hekili.State:IsKnown("eureka"))
            assert.is_nil(rw[name].character().race)
        end)

        it(name .. ": maps every ability the pack can recommend that the Gnome knows", function()
            local H = boot(C)
            local unmapped = {}
            for _, list in pairs(H.Hekili.DB.profile.packs[C.PACK].lists) do
                for _, entry in ipairs(list) do
                    local a = entry.action and H.Hekili.Class.abilities[entry.action]
                    if a and a.id and H.ctl.known[a.id] and not rw.MAP[entry.action] then
                        unmapped[#unmapped + 1] = entry.action
                    end
                end
            end
            assert.are.same({}, unmapped)
        end)
    end
end)

-- The client's usable answer follows Eureka!'s price: Mutilate (60 energy, 54 with Eureka! up) is usable at 55 with it up,
-- short at 53, and short at 55 without it (round 1: the answer used the boot-time price, the belief capped at a short answer).
describe("the Gnome Rogue usable answers under Eureka!", function()
    it("price a scoped ability with Eureka! up, and an out-of-scope one at full cost", function()
        local C = rw.Gnome.Assassination
        local H = headless.new({ character = C.character(), pack = C.PACK })
        local eureka = H.Hekili.Class.auras.eureka.id
        local function answer(id, up, power)
            for _, row in ipairs(C.usable(H)) do
                if row[1] == id then
                    local usable, short = row[2](nil, { auras = up and { [eureka] = {} } or {} }, power)
                    return usable, short
                end
            end
            error("no answer for " .. id)
        end
        assert.are.same({ true, false }, { answer(1241584, true, 55) })
        assert.are.same({ false, true }, { answer(1241584, true, 53) })
        assert.are.same({ false, true }, { answer(1241584, false, 55) })
        assert.are.same({ true, false }, { answer(1329549, true, 5) }) -- Shank (5) is out of Eureka!'s scope
        assert.are.same({ false, true }, { answer(1329549, true, 4.6) })
    end)
end)

-- One 120 s fight of `C`: { presses of Eureka!, energy before each, guarded presses while Eureka! was ready below 90 }.
local GUARDED = { shank = true, hemorrhage = true, mutilate = true, backstab = true, sinister_strike = true }
local function fight(C, seed)
    local ready, log = 0, { eureka = {}, early = {} }
    local inner = C.resolve
    local wrapped = setmetatable({}, { __index = C })
    function wrapped.resolve(key, H, us)
        local p = inner(key, H, us)
        local effect = p.effect
        function p.effect(W, e)
            local before = W.res(e, ENERGY) + (p.cost or 0)
            if key == "eureka" then
                log.eureka[#log.eureka + 1] = before
                ready = W.t + 120
            elseif GUARDED[key] and W.t >= ready and W.t > loop.PULL and before < 89 then
                log.early[#log.early + 1] = key .. " at " .. before
            end
            return effect(W, e)
        end
        return p
    end
    local L = loop.new(wrapped)
    local run = loop.run(L, seed, { duration = 120 }, { { H = L.us } })
    return run, log
end

describe("the Gnome Rogue presses Eureka! #slow", function()
    for _, name in ipairs({ "Assassination", "Subtlety" }) do
        it(name .. ": the press lands, only at 90 energy or more, and the other lines pool for it", function()
            local run, log = fight(rw.Gnome[name], 1)
            assert.are.equal(0, run.errors + run.raises, name)
            assert.is_true((run.pressedBy.eureka or 0) >= 1, name .. " never pressed Eureka!")
            for _, e in ipairs(log.eureka) do
                assert.is_true(e >= 89, name .. " pressed Eureka! at " .. e)
            end
            assert.are.same({}, log.early, name)
        end)
    end
    it("Combat: the press lands, only at 90 energy or more", function()
        local run, log = fight(rw.Gnome.Combat, 1)
        assert.are.equal(0, run.errors + run.raises)
        assert.is_true((run.pressedBy.eureka or 0) >= 1, "never pressed Eureka!")
        for _, e in ipairs(log.eureka) do
            assert.is_true(e >= 89, "pressed Eureka! at " .. e)
        end
    end)
end)

-- The readings (GNOME_READ=1; GNOME_BASE=1 reads the same worlds as a non-Gnome; GNOME_N / GNOME_SEED0 pick the seeds):
-- the 20-fight line at the default bars (reported through pcall, not asserted) and the stays-live idle at levels 10 / 40 / 60.
local SPEC = { Assassination = "rogue_assassination", Combat = "rogue_combat", Subtlety = "rogue_subtlety" }
describe("the Gnome Rogue readings #gnomeread", function()
    for _, name in ipairs(SPECS) do
        it(name, function()
            if not os.getenv("GNOME_READ") then
                return
            end
            local world = os.getenv("GNOME_BASE") and rw[name] or rw.Gnome[name]
            local ok, err = pcall(
                pack_gate.solo,
                name,
                world,
                tonumber(os.getenv("GNOME_N")) or 20,
                tonumber(os.getenv("GNOME_SEED0"))
            )
            print(
                (os.getenv("GNOME_BASE") and "base " or "Gnome ")
                    .. name
                    .. " bars: "
                    .. (ok and "hold" or tostring(err):sub(1, 700))
            )
            local ws = require("Forever.helpers.wowsims")
            local pack = name .. " (wowsims.com)"
            for _, level in ipairs({ 10, 40, 60 }) do
                local C = ws.content(world, {
                    pack = pack,
                    level = level,
                    talents = ws.header(SPEC[name]).talents,
                    learn = ws.learn("ROGUE"),
                })
                local lok, lerr = pcall(ws.live, pack, C, 6)
                print(
                    ("%s %s live L%d: %s"):format(
                        os.getenv("GNOME_BASE") and "base" or "Gnome",
                        name,
                        level,
                        lok and "within 6 s" or tostring(lerr):sub(1, 300)
                    )
                )
            end
        end)
    end
end)
