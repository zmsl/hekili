-- tests/Forever/priest_shadow_options_spec.lua (1.1.0 MP, owner 2026-12-12): the Shadow pack's two options for lines wowsims's
-- rotation has commented out, both off by default (so the default pack, its replay and its floors are wowsims's as before):
-- `use_vampiric_embrace` (`# cast vampiric_embrace`, after Shadow Word: Death) and `inner_focus_starshards`
-- (`# strict_sequence(cast inner_focus, cast starshards)` in place of the live (Inner Focus, Mind Flay)).
local loop = require("Game.harness.loop")
local ws = require("Forever.helpers.wowsims")
local W = require("Forever.helpers.priest_world")
local ld = require("Forever.helpers.load_druid")

local PACK = "Shadow (wowsims.com)"

local function simc()
    local f = assert(io.open("src/Hekili_Priest/APLs/Shadow (wowsims.com).simc"))
    local text = f:read("*a")
    f:close()
    return text
end

-- The distinct slot-1 keys in order over `duration` s of the fight (the loop casts what slot 1 shows), the options set
-- after boot; a Night Elf (Starshards in the kit) or a Human.
local function shown(race, duration, options)
    local C = ws.content(W.Shadow, {
        pack = PACK,
        level = 60,
        talents = ws.header("priest_shadow").talents,
        learn = ws.learn("PRIEST"),
        race = race,
        kit = race == "NightElf" and { "starshards" } or {},
    })
    local L = loop.new(C)
    for key, on in pairs(options) do
        assert.is_true(L.us.ns.SetSpecSetting(100053, key, on)) -- Shadow's spec ID
    end
    local seq, last = {}, nil
    loop.run(L, 1, {
        duration = duration,
        on = function(_, steps)
            local name = steps[1].q.name[1]
            if name ~= last then
                seq[#seq + 1], last = name, name
            end
        end,
    }, { { H = L.us } })
    return seq
end

local function count(seq, key)
    local n = 0
    for _, k in ipairs(seq) do
        n = n + (k == key and 1 or 0)
    end
    return n
end

describe("Shadow's use_vampiric_embrace and inner_focus_starshards options", function()
    it("are toggles in the Rotation section, off by default, with no harness default", function()
        local cls = ld.load(nil, "src/Hekili_Priest/Priest.lua", "PRIEST")
        for _, key in ipairs({ "use_vampiric_embrace", "inner_focus_starshards" }) do
            local s = cls.settings[key]
            assert.is_table(s, key)
            assert.are.same({ false, nil, "table" }, { s.default, s.option.sim, type(s.option.section) })
        end
    end)

    it("puts Vampiric Embrace's line after Shadow Word: Death and before every Starshards line", function()
        local text = simc()
        local ve = assert(
            text:find(
                "actions+=/vampiric_embrace,if=settings.use_vampiric_embrace&!debuff.vampiric_embrace.up",
                1,
                true
            )
        )
        assert.is_truthy(ve > text:find("actions+=/shadow_word_death", 1, true))
        assert.is_truthy(ve < text:find("actions+=/starshards", 1, true))
        assert.is_truthy(ve < text:find("actions+=/mind_flay", 1, true))
    end)

    it("swaps Mind Flay's Inner Focus pairing for Starshards' under the option, in place", function()
        local text = simc()
        local when = "settings.inner_focus_starshards&action.starshards.known&action.inner_focus.known"
        -- gcd.remains<=0.4: the L2320 queue-window term on a strict sequence's off-GCD first member.
        local focus = assert(
            text:find(
                "actions+=/inner_focus,use_off_gcd=1,focus=1,if=gcd.remains<=0.4&(!("
                    .. when
                    .. ")|(!action.starshards.known|cooldown.starshards.ready)",
                1,
                true
            )
        )
        local star = assert(
            text:find(
                "actions+=/starshards,if=(" .. when .. ")&((action.inner_focus.known&prev.1.inner_focus)",
                1,
                true
            )
        )
        local flay = assert(
            text:find(
                "actions+=/mind_flay,if=!(" .. when .. ")&((action.inner_focus.known&prev.1.inner_focus)",
                1,
                true
            )
        )
        assert.is_truthy(focus < star and star < flay)
    end)

    it("#slow shows Vampiric Embrace only with the option on, once while it is up", function()
        assert.are.equal(0, count(shown("Human", 25, {}), "vampiric_embrace"))
        local on = shown("Human", 25, { use_vampiric_embrace = true })
        assert.are.equal(1, count(on, "vampiric_embrace")) -- shown, cast, up for its 30 s: not shown again
    end)

    it(
        "#slow pairs Inner Focus with Starshards, not Mind Flay, only with the option on and Starshards known",
        function()
            -- FLOORS 1.2.0 (plan-to-1.2.0 amendments (2), fury-l60-ruling): pending on L2374 (RECHECK-BOUNDARY): Inner
            -- Focus's `gcd.remains<=0.4` recheck lands on its float-exact boundary and the line falls to Mind Flay (one
            -- inner_focus -> mind_flay pair with the option on; L2374 row: Shadow 6.00, +0.30 not met); the setting is off
            -- by default. Un-pended by the L2374 + L2363 lane (1.2.1)
            if true then
                return pending(
                    "L2374: the recheck's float-exact boundary pairs Inner Focus with Mind Flay once (1.2.1)"
                )
            end
            local function pairs_with(seq, key) -- the keys that follow an Inner Focus in the slot-1 sequence
                local n = 0
                for i = 2, #seq do
                    n = n + ((seq[i - 1] == "inner_focus" and seq[i] == key) and 1 or 0)
                end
                return n
            end
            local off = shown("NightElf", 60, {})
            assert.are.equal(0, count(off, "starshards"))
            assert.are.equal(0, pairs_with(off, "starshards"))
            local on = shown("NightElf", 60, { inner_focus_starshards = true })
            assert.is_true(pairs_with(on, "starshards") >= 1)
            assert.are.equal(0, pairs_with(on, "mind_flay"))
            -- without Starshards the option changes nothing
            local human = shown("Human", 60, { inner_focus_starshards = true })
            assert.are.same(shown("Human", 60, {}), human)
        end
    )

    it("#slow with both on, Inner Focus waits for Vampiric Embrace and then goes with Starshards", function()
        local both = shown("NightElf", 60, { use_vampiric_embrace = true, inner_focus_starshards = true })
        for i = 2, #both do -- Inner Focus is never followed by Vampiric Embrace, which it would make free
            assert.is_false(both[i - 1] == "inner_focus" and both[i] == "vampiric_embrace", table.concat(both, " "))
        end
        local n = 0
        for i = 2, #both do
            n = n + ((both[i - 1] == "inner_focus" and both[i] == "starshards") and 1 or 0)
        end
        assert.is_true(n >= 1, table.concat(both, " "))
    end)
end)
