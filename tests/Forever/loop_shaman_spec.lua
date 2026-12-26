-- tests/Forever/loop_shaman_spec.lua (class-completion plan, "The per-pack gate"): stock Hekili headless as a level 60
-- Shaman in each pack (tests/Forever/helpers/shaman_world.lua) against the harness's world; the mob swings at us
-- (Lightning Shield's charges spent by its hits), the world keeps the totem slots (W.summonTotem). `make check` runs 3
-- fights a pack (#slow); `make test-shaman` the 20 (#shaman: loop_shaman_enhancement_spec.lua and
-- loop_shaman_elemental_spec.lua). Each gate also asserts its flagged lines ran (review focus 5).
local headless = require("Game.harness.headless")
local pack_gate = require("Forever.helpers.pack_gate")
local sw = require("Forever.helpers.shaman_world")

local PACKS = { "Enhancement", "Elemental" }

describe("the Shaman loop worlds", function()
    -- Each world's pool and regen are its wowsims log's (OtherID 2 regen ticks, 0.1 s apart): the max mana, the casting
    -- tick without and with Mana Spring Totem's 5 a second (Tag 1) and the tick outside the five-second rule (Tag 2)
    for _, key in ipairs(PACKS) do
        it(key .. ": the pool and the five-second rule's rates are its wowsims log's", function()
            local Wd = sw[key].WORLD
            local f = Wd.fsr[0]
            local log = assert(io.open("tests/Forever/wowsims/shaman_" .. key:lower() .. ".log")):read("*a")
            local spirit, mp5, totem = f[1], f[2], f.auras[10494].mp5
            -- the first mana row, not 09ff1b358c's health row at -30
            assert.are.equal(Wd.max, tonumber(log:match("mana from [^\n]*of (%d+) total")))
            for _, t in ipairs({ { 1, mp5 }, { 1, mp5 + totem }, { 2, spirit + mp5 + totem } }) do
                -- wowsims's lazy regen credit logs a run of ticks as one line, a part tick too: its amount is the rate
                -- over its own span
                local lump = ("Gained ([%%d.]+) mana from {OtherID: 2, Tag: %d}[^\n]- from (%%-?[%%d.]+)s to (%%-?[%%d.]+)s"):format(
                    t[1]
                )
                local hit = false
                for g, a, b in log:gmatch(lump) do
                    hit = hit or math.abs(tonumber(g) - t[2] * (tonumber(b) - tonumber(a))) < 1e-3
                end
                -- Elemental never leaves the five-second rule at f93a490633 (no Tag 2 line): its rate outside is
                -- 4348258107's, whose casting rate and pool are the same
                hit = hit or key == "Elemental" and t[1] == 2 and not log:find("{OtherID: 2, Tag: 2}", 1, true)
                assert.is_truthy(hit, ("Tag %d at %.3f a second"):format(t[1], t[2]))
            end
        end)
    end

    -- wowsims e4ef929e54: Maelstrom Weapon's rate is its rank's 6..10 a minute (curve 408498), and our Windfury Totem
    -- standing rolls a weapon strike (20%, a 0.1 s ICD) on a landed main-hand swing, which stacks no Maelstrom Weapon
    it(
        "Enhancement: a landed main-hand swing rolls Maelstrom Weapon by rank and our Windfury Totem's strike",
        function()
            local us = { weapons = { { 180, 260, 3.6 } }, auras = {} }
            local W = { t = 10, rolls = {}, hits = 0, slot = nil, at = function() end } -- `at`: the drinks' check, unrun
            W.rng = {
                chance = function(p)
                    W.rolls[#W.rolls + 1] = p
                    return false
                end,
            }
            W.totem = function(_, slot)
                return slot == 4 and W.slot or nil
            end
            W.hit = function()
                W.hits = W.hits + 1
                return { act = "WOUND" }
            end
            sw.Enhancement.WORLD.script(W, us)
            us.target = {}
            us.landed(W, "WOUND", 1) -- no totem: the Maelstrom Weapon roll only, 10 a minute at 5/5 on a 3.6 s weapon
            assert.are.same({ 0.6 }, W.rolls)
            W.rolls, W.slot = {}, { spell = 10614 } -- Windfury Totem rank 3 in the air slot
            us.landed(W, "WOUND", 2) -- the off hand: no strike roll
            us.landed(W, "DODGE", 1) -- not landed: no roll at all
            assert.are.same({ 0.6 }, W.rolls)
            W.rolls = {}
            W.rng.chance = function(p)
                W.rolls[#W.rolls + 1] = p
                return p == 0.2 -- the strike procs; Maelstrom Weapon does not
            end
            us.landed(W, "WOUND", 1)
            us.landed(W, "WOUND", 1) -- the same instant: inside the 0.1 s ICD
            assert.are.same({ 0.6, 0.2, 0.6 }, W.rolls)
            assert.are.equal(1, W.hits)
            assert.are.same({}, us.auras) -- the strike stacked no Maelstrom Weapon
            W.t, W.slot = 10.1, { spell = 25359 } -- Grace of Air Totem in the air slot: no strike
            W.rolls = {}
            us.landed(W, "WOUND", 1)
            assert.are.same({ 0.6 }, W.rolls)
        end
    )

    -- world-1 (L2144): the Enhancement build (053303102-..., a4bb3482df) carries Call of Flame 3/3, so the world's Flame
    -- Shock lasts the talented kit's 21 s (the log's), not 12
    it("Enhancement: the world's Flame Shock lasts the talented kit's 21 s (Call of Flame 3/3)", function()
        local C = sw.Enhancement
        local H = headless.new({ character = C.character(), pack = C.PACK })
        assert.are.equal(3, H.Hekili.State.talent.call_of_flame.rank)
        local got, dots = nil, {}
        local W = {
            t = 0,
            hit = function(e)
                e.lastHit = { act = "WOUND" }
            end,
            rng = {
                chance = function()
                    return false
                end,
            },
            applyAura = function(_, id, d)
                got = got or { id, d }
            end,
            dot = function(_, _, _, tick)
                dots[#dots + 1] = tick
            end,
        }
        local e = { cdUntil = {}, target = {}, auras = {} }
        C.resolve("flame_shock", H).effect(W, e)
        assert.are.same({ 8050, 21 }, got)
        assert.are.same({ 7 }, dots)
    end)

    -- the Enhancement build is the pin f93a490633's (talents from the log header, Improved Stormstrike 1/2,
    -- Shamanistic Focus, Wyr'raendor 3.7 s, 5350 mana): Improved Stormstrike's regen is a 50% roll a cast at
    -- rank 1 (rank 2: every cast), and the shocks cost the log's 247.5 / 225.5
    it("Enhancement: the world follows the f93a490633 build and Improved Stormstrike rank 1 rolls its regen", function()
        local C = sw.Enhancement
        local H = headless.new({ character = C.character(), pack = C.PACK })
        assert.are.equal(1, H.Hekili.State.talent.improved_stormstrike.rank)
        assert.are.equal(1, H.Hekili.State.talent.shamanistic_focus.rank)
        assert.are.equal(5350, C.character().power.max)
        local rolled, applied = {}, {}
        local W = {
            t = 0,
            hit = function()
                return { act = "MISS" }
            end,
            rng = {
                chance = function(p)
                    rolled[#rolled + 1] = p
                    return #rolled == 2 -- the second cast's roll lands
                end,
            },
            applyAura = function(_, id)
                applied[#applied + 1] = id
            end,
        }
        local e = { cdUntil = {}, target = {}, auras = {} }
        local eff = C.resolve("stormstrike", H).effect
        eff(W, e)
        eff(W, e)
        assert.are.same({ 0.5, 0.5 }, rolled)
        assert.are.same({ 1238931 }, applied)
    end)

    -- sha-110 M6: rank 1's other half, the cooldown reset on a dodge or parry taken (wowsims talents_enhancement.go,
    -- chance EffectN(2) = 50%); a wound never rolls. Rank 0 (no talent): no aura, no roll (shaman_world classData).
    it("Enhancement: Improved Stormstrike rank 1 resets Stormstrike on half the dodges and parries taken", function()
        local C = sw.Enhancement
        local us = { auras = {} }
        local rolled, resets = {}, {}
        local W = {
            at = function() end, -- the drinks' check, unrun
            rng = {
                chance = function(p)
                    rolled[#rolled + 1] = p
                    return #rolled == 2 -- the parry's roll lands
                end,
            },
            resetCooldown = function(_, key)
                resets[#resets + 1] = key
            end,
        }
        C.WORLD.script(W, us)
        us.took(W, nil, "DODGE")
        us.took(W, nil, "PARRY")
        us.took(W, nil, "WOUND")
        assert.are.same({ { 0.5, 0.5 }, { "stormstrike" } }, { rolled, resets })
        local H = headless.new({ character = C.character(), pack = C.PACK })
        H.Hekili.State.talent.improved_stormstrike.rank = 0
        local applied = {}
        local eff = C.resolve("stormstrike", H).effect
        eff({
            t = 0,
            hit = function()
                return { act = "MISS" }
            end,
            rng = { chance = error },
            applyAura = function(_, id)
                applied[#applied + 1] = id
            end,
        }, { cdUntil = {}, target = {}, auras = {} })
        assert.are.same({}, applied)
    end)

    -- A shock's press sends both shocks' ranks (the shared category) but is priced by its own rank: at level 30 the
    -- highest Flame Shock is rank 3 (8053, 160 mana in the DB2; 88 under the build's Shamanistic Focus -45%), not the top
    -- rank's 410.
    it("prices a shock by its own known rank", function()
        local ws = require("Forever.helpers.wowsims")
        local C = ws.content(sw.Enhancement, { level = 30, learn = ws.learn("SHAMAN") })
        local H = headless.new({ character = C.character(), pack = C.PACK })
        local p = C.resolve("flame_shock", H)
        assert.are.same({ 8053, 88 }, { p.spell, p.cost })
        assert.are.equal(13, #p.ids) -- Earth Shock's 7 ranks and Flame Shock's 6
    end)

    -- sha-110: Call of Thunder (-50% on Lightning Bolt and Chain Lightning, wowsims 09ff1b358c); the 4348258107 log prices
    -- rank 10 at 103.4 and Chain Lightning at 232.65 with Convection 3/3
    it("Elemental: the world prices Lightning Bolt and Chain Lightning under Call of Thunder", function()
        local ws = require("Forever.helpers.wowsims")
        local C = ws.content(sw.Elemental, { learn = ws.learn("SHAMAN"), level = 60 })
        local H = headless.new({ character = C.character(), pack = C.PACK })
        assert.are.equal(220 * 0.94 * 0.5, C.resolve("lightning_bolt", H).cost)
        assert.are.equal(495 * 0.94 * 0.5, C.resolve("chain_lightning", H).cost)
    end)

    -- sha-110 I1: the world's player drinks as the log's does (under 80% / 70% mana, each off its own 120 s cooldown),
    -- unprompted: the pack's lines are under the Potions toggle, off by default. Each drink is its use spell's success, the
    -- client's item count and cooldown. The f93a490633 log: a Major Spellblasting Potion at the pull (250937, the potion
    -- category's 120 s), a Demonic Rune at 21.15, the Major Mana Potion at 120.00 and a rune at 141.63; its pool's low is
    -- 1732.497, so the world's must stay over 1000 (a world without the drinks runs dry).
    it("Elemental: the world's player drinks the log's mana potions and runes, and the pool stays up", function()
        local loop = require("Game.harness.loop")
        local L = loop.new(sw.Elemental)
        local low = math.huge
        local run = loop.run(L, 1, {
            on = function(r)
                low = math.min(low, r.us.power)
            end,
        }, { { H = L.oracle, plain = true } })
        local drunk = {}
        for _, ev in ipairs(run.W.truth) do
            if ev.kind == "cast" and (ev.spell == 17531 or ev.spell == 16666) then
                drunk[#drunk + 1] = ev.spell
            elseif ev.kind == "item" then
                drunk[#drunk + 1] = ev.item .. "=" .. ev.count
            end
        end
        assert.are.same({ 16666, "12662=4", 17531, "13444=4", 16666, "12662=3" }, drunk)
        assert.is_true(low > 1000, "the pool ran down to " .. low)
        assert.is_nil(run.pressedBy.major_mana_potion) -- the pack's line is under the Potions toggle (off)
    end)

    -- The Enhancement log drinks as well (Major Mana Potion at 4.50 s and 124.50, Demonic Rune at 31.57 and 152.00, under
    -- its APL's 75% / 70%), still near empty between them (177 mana at 124.5): its world's player drinks the same two each
    -- twice, the first potion within the opening seconds.
    it("Enhancement: the world's player drinks the log's potions and runes twice each, the potion first", function()
        local loop = require("Game.harness.loop")
        local L = loop.new(sw.Enhancement)
        local run = loop.run(L, 1, {}, { { H = L.oracle, plain = true } })
        local drunk, first = {}, nil
        for _, ev in ipairs(run.W.truth) do
            if ev.kind == "cast" and (ev.spell == 17531 or ev.spell == 16666) then
                drunk[ev.spell] = (drunk[ev.spell] or 0) + 1
                first = first or { ev.spell, ev.t - loop.PULL < 10 }
            end
        end
        assert.are.same({ [17531] = 2, [16666] = 2 }, drunk)
        assert.are.same({ 17531, true }, first)
    end)

    -- sha-110c (L2234): the drink script checks each item's required level (ItemSparse build 71139: Major Mana Potion 49, Demonic
    -- Rune none), so the leveling gates (L10, L40) never drink the potion (49); a level 60 player drinks both.
    it("Elemental: the world's player drinks an item only at or above its required level", function()
        local function drinks(level)
            local pressed, at = {}, nil
            local W = {
                t = 10,
                combat = true,
                at = function(_, fn)
                    at = at or fn
                end,
                items = function()
                    return 5
                end,
                press = function(_, key)
                    pressed[#pressed + 1] = key
                end,
                emit = function() end, -- the opener's item cooldown answer
            }
            local us = { level = level, power = 1, powerMax = 1000, cdUntil = {}, auras = {} }
            sw.Elemental.WORLD.script(W, us)
            at() -- the pull: the opener's potion cooldown starts (the pack's `opened`)
            pressed, W.t = {}, W.t + 120
            at()
            return pressed
        end
        assert.are.same({ "demonic_rune" }, drinks(10)) -- the rune has no required level
        assert.are.same({ "demonic_rune" }, drinks(48))
        assert.are.same({ "major_mana_potion", "demonic_rune" }, drinks(49))
        assert.are.same({ "major_mana_potion", "demonic_rune" }, drinks(60))
    end)

    -- A press is priced by the world's us the loop passes (L1233): its auras even once its stop has run (the fight's
    -- last tick); a resolve with no world reads no aura.
    it("Enhancement: prices Lightning Bolt from the passed world's Maelstrom Weapon, stopped or not", function()
        local C = sw.Enhancement
        local H = headless.new({ character = C.character(), pack = C.PACK })
        local us = { auras = { [408505] = { stacks = 5, expires = 1e9 } }, stopped = true }
        assert.are.same({ 0, 0 }, {
            C.resolve("lightning_bolt", H, us).cost,
            C.resolve("lightning_bolt", H, us).cast,
        })
        assert.are.equal(220, C.resolve("lightning_bolt", H).cost)
    end)

    -- The game takes a cast's cost when it completes, with the auras up then (owner, L1383): a Lightning Bolt pressed
    -- with Clearcasting up (free at the press) that lands after Clearcasting ends pays its full cost.
    it("Elemental: charges a cast bar's cost at its landing, with the auras up then", function()
        local scenarios = require("Game.harness.scenarios")
        local C = sw.Elemental
        local H = headless.new({ character = C.character() })
        local W = scenarios.world(setmetatable({ fsr = C.WORLD.fsr }, { __index = C.WORLD }), 1)
        local us = W.ents[1]
        W.t = 1
        W.applyAura(us, H.Hekili.Class.auras.clearcasting.id, 1, 1, 1) -- off at 2, the 2 s cast lands at 3
        local p = C.resolve("lightning_bolt", H, us)
        assert.are.same({ 0, 2 }, { p.cost, p.cast })
        assert.is_true(W.press(us, "lightning_bolt", p))
        W.run(4)
        local paid
        for _, ev in ipairs(W.truth) do
            if ev.kind == "cast" and ev.src == us and ev.spell == p.spell then
                paid = { ev.t, ev.cost }
            end
        end
        assert.are.same({ 3, 220 * 0.94 * 0.5 }, paid) -- Call of Thunder halves it
    end)

    -- Elemental's world without a pack (its pack's gates below): the build boots on its spec, every ability the
    -- character knows is mapped, the casts priced on the true state.
    it("Elemental: boots on its spec, and maps every ability the character knows", function()
        local C = sw.Elemental
        local H = headless.new({ character = C.character() })
        assert.are.same({}, H.loadErrors)
        local unmapped = {}
        for key, a in pairs(H.Hekili.Class.abilities) do
            if type(key) == "string" and a.key == key and a.id and H.ctl.known[a.id] and not sw.MAP[key] then
                unmapped[#unmapped + 1] = key
            end
        end
        table.sort(unmapped)
        assert.are.same({}, unmapped)
        -- the dominant tree picks the spec: settled in the event frame's own OnUpdate (loop_mage_spec.lua's reason)
        for _, f in ipairs(H.frames) do
            local u = f.__scripts.OnUpdate
            if u and debug.getinfo(u, "S").source:find("Engine/Sim/Events.lua", 1, true) then
                for _ = 1, 2 do
                    u(f, 0.016)
                end
            end
        end
        assert.are.equal(C.SPEC, H.Hekili.State.spec.id)
        assert.is_false(pcall(C.resolve, "not_an_ability", H))
        -- the top ranks with Convection 3/3 and Elemental Alacrity 3/3
        local got = {}
        for _, key in ipairs({ "lightning_bolt", "chain_lightning" }) do
            local p = C.resolve(key, H)
            got[#got + 1] = { p.spell, p.cost, p.cast, p.cooldown }
        end
        assert.are.same({
            { 15208, 220 * 0.94 * 0.5, 2, 0 }, -- Call of Thunder 1/1: half the mana
            { 10605, 495 * 0.94 * 0.5, 1.5, 6 },
        }, got)
        assert.is_true(#C.usable(H) > 0)
        assert.are.same({}, H.errors)
    end)

    for _, name in ipairs(PACKS) do
        it(name .. ": boots, and maps every ability the pack can recommend that the character knows", function()
            local C = sw[name]
            local H = headless.new({ character = C.character(), pack = C.PACK })
            assert.are.same({}, H.loadErrors)
            local unmapped = {}
            for _, list in pairs(H.Hekili.DB.profile.packs[C.PACK].lists) do
                for _, entry in ipairs(list) do
                    local a = entry.action and H.Hekili.Class.abilities[entry.action]
                    if a and a.id and H.ctl.known[a.id] and not sw.MAP[entry.action] then
                        unmapped[#unmapped + 1] = entry.action
                    end
                end
            end
            assert.are.same({}, unmapped)
            assert.is_false(pcall(C.resolve, "not_an_ability", H))
        end)
    end
end)

describe("the headless Shaman gates, 3 fights a pack #slow", function()
    for _, name in ipairs(PACKS) do
        it(
            name .. " solo, level 60, one mob, 3 fights of up to 3 minutes: the first icon against the oracle's",
            function()
                local r, line = pack_gate.solo(name, sw[name], 3, nil, "seeds 1-3")
                assert.is_true(r.focus > 0, "no flagged line ran: " .. line)
            end
        )
    end
end)
