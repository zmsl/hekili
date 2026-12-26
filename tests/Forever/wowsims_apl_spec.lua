-- tests/Forever/wowsims_apl_spec.lua (wowsims packs plan, Task 4): the APL translator's rules on a small APL in
-- wowsims/forever's JSON shape (MIT) with a stand-in class context.
local apl = require("tools.wowsims.apl")

local function ctx(r, player, encounter, log)
    local kit = {
        abilities = {
            strike = { key = "strike", id = 100, copy = { 101 }, gcd = "spell" },
            big_hit = { key = "big_hit", id = 200, gcd = "spell" },
            roar = { key = "roar", id = 300, gcd = "off" },
            dot = { key = "dot", id = 400, gcd = "spell" },
            starfire = { key = "starfire", id = 500, cast = 3, gcd = "spell" },
            pyroblast = {
                key = "pyroblast",
                id = 600,
                gcd = "spell",
                cast = function()
                    return 6
                end,
            },
            drain = { key = "drain", id = 700, cast = 5, channeled = true, tick_time = 1, gcd = "spell" },
            bolt = { key = "bolt", id = 800, cast = 2.5, velocity = 20, gcd = "spell" },
            trinket = { key = "trinket", id = -1, item = 555, gcd = "off" },
            stone = { key = "stone", id = -2, items = { 556, 557 }, gcd = "off" },
        },
        auras = {
            dot = { id = 400 },
            fury = { id = 900 },
            stance = { id = 910 },
            proc = { id = 960, icd = 10, icdSpell = 950 },
            sunder = { id = 970, max_stack = 5 },
        },
        talents = { furious = { 2, 900, 1 }, cuts = { 1, 950, 1 } },
    }
    return apl.context(kit, r or { executePhase = "execute_phase", focus = { strike = 1 } }, log, player, encounter)
end
local function cast(id, cond)
    return { action = { castSpell = { spellId = { spellId = id } }, condition = cond } }
end
local function cmp(op, lhs, rhs)
    return { cmp = { op = op, lhs = lhs, rhs = rhs } }
end
local function const(v)
    return { const = { val = v } }
end
local function AND(...)
    return { ["and"] = { vals = { ... } } }
end
local function OR(...)
    return { ["or"] = { vals = { ... } } }
end
local function NOT(x)
    return { ["not"] = { val = x } }
end
-- The truth table's reads: A (big_hit) ready, B (dot) up, the execute phase.
local ready = { spellIsReady = { spellId = { spellId = 200 } } }
local up = { auraIsActive = { auraId = { spellId = 400 } } }
local E = { isExecutePhase = { threshold = "E20" } }
-- The truth table's trees.
local trees = {
    ready,
    NOT(ready),
    AND(ready, E),
    OR(ready, E),
    AND(NOT(ready), E),
    OR(NOT(ready), E),
    NOT(AND(ready, E)),
    NOT(OR(ready, up)),
    AND(OR(ready, up), E),
    OR(AND(ready, up), E),
    AND(OR(ready, up), OR(ready, E)),
    OR(NOT(AND(ready, E)), up),
    NOT(AND(OR(ready, up), NOT(E))),
    -- one key read by several terms of a group: its guard tests the key once
    AND(OR(ready, ready), E),
    OR(AND(OR(ready, ready), NOT(ready)), E),
    NOT(AND(OR(ready, NOT(ready)), OR(up, up))),
    -- a group a constant identity folds to one term (the Rogue 2ba0dc8425 Ghostly Strike / Hemorrhage shapes): the
    -- term keeps the folded group's reading while unlearned, wherever it lands
    AND(OR(ready, const("false")), E),
    OR(AND(ready, const("true")), E),
    OR(NOT(OR(ready, const("false"))), E),
}

describe("the wowsims APL translator", function()
    it("keeps the order, maps keys, flags off-GCD and focus, and guards another ability's reads", function()
        local text, omitted = apl.translate({
            prepullActions = { { action = cast(300).action, doAtValue = const("-1s") } },
            priorityList = {
                cast(100, cmp("OpGe", { spellTimeToReady = { spellId = { spellId = 200 } } }, const("1.5s"))),
                cast(200, { ["not"] = { val = { auraIsActive = { auraId = { spellId = 900 } } } } }),
                cast(400, cmp("OpLe", { dotRemainingTime = { spellId = { spellId = 400 } } }, const("300ms"))),
                { action = { castSpell = { spellId = { itemId = 555 } } } },
                cast(101, { isExecutePhase = { threshold = "E20" } }),
            },
        }, ctx())
        assert.are.equal(
            table.concat({
                "actions.precombat=roar,use_off_gcd=1",
                "actions=strike,focus=1,if=(!action.big_hit.known|cooldown.big_hit.remains>=1.5)",
                "actions+=/big_hit,if=(!talent.furious.enabled|!buff.fury.up)",
                "actions+=/dot,if=debuff.dot.remains<=0.3",
                "actions+=/trinket,use_off_gcd=1",
                "actions+=/strike,focus=1,if=execute_phase",
            }, "\n"),
            text
        )
        assert.are.same({}, omitted)
    end)

    it("puts the recipe's levelingFirst lines before the APL's own and its leveling lines after them", function()
        local text = apl.translate(
            { priorityList = { cast(100) } },
            ctx({ leveling = { "roar,if=!action.big_hit.known" }, levelingFirst = { "dot,if=!buff.dot.up" } })
        )
        assert.are.equal(
            table.concat(
                { "actions=dot,if=!buff.dot.up", "actions+=/strike", "actions+=/roar,if=!action.big_hit.known" },
                "\n"
            ),
            text
        )
    end)

    it("puts the recipe's levelingFirst lines before a pre-pull list's own too", function()
        local pre = cast(100)
        pre.doAtValue = const("-1.5s")
        local text = apl.translate(
            { prepullActions = { pre }, priorityList = { cast(200) } },
            ctx({ levelingFirst = { "dot,if=!buff.dot.up" } })
        )
        assert.are.equal(
            table.concat({
                "actions.precombat=dot,if=!buff.dot.up",
                "actions.precombat+=/strike",
                "actions=dot,if=!buff.dot.up",
                "actions+=/big_hit",
            }, "\n"),
            text
        )
    end)

    it(
        "omits the recipe's prepullSkip actions from the precombat list only, listed, and refuses an unused one",
        function()
            local function at(id, v)
                local e = cast(id)
                e.doAtValue = const(v)
                return e
            end
            local text, omitted = apl.translate(
                { prepullActions = { at(200, "-3s"), at(100, "-1.5s") }, priorityList = { cast(200) } },
                ctx({ prepullSkip = { "big_hit" } })
            )
            assert.are.equal(table.concat({ "actions.precombat=strike", "actions=big_hit" }, "\n"), text)
            assert.are.same({ "precombat #1: prepullSkip (recipe)" }, omitted)
            assert.has_error(function()
                apl.translate({ prepullActions = { at(100, "-1s") } }, ctx({ prepullSkip = { "dot" } }))
            end, "prepullSkip: no dot line in precombat")
        end
    )

    -- lane gear-2: a registered item a recipe keeps out (Guardian's defensive Adaptive Combat Assistant) is omitted
    it("omits the recipe's omitItems entries, as an item with no key", function()
        local function use(item)
            return { action = { castSpell = { spellId = { itemId = item } } } }
        end
        local text, omitted = apl.translate({ priorityList = { use(555), cast(100) } }, ctx({ omitItems = { 555 } }))
        assert.are.equal("actions=strike", text)
        assert.are.same({ "default #1: item 555" }, omitted)
        assert.are.equal(
            "actions=trinket,use_off_gcd=1\nactions+=/strike",
            apl.translate({ priorityList = { use(555), cast(100) } }, ctx({}))
        )
    end)

    it("puts each recipe extra line before the first line of its anchor action, the rest in order", function()
        local text = apl.translate(
            { priorityList = { cast(300), cast(100), cast(200), cast(100) } },
            ctx({ extra = { { before = "strike", line = "dot,if=buff.fury.up" } } })
        )
        assert.are.equal(
            table.concat({
                "actions=roar,use_off_gcd=1",
                "actions+=/dot,if=buff.fury.up",
                "actions+=/strike",
                "actions+=/big_hit",
                "actions+=/strike",
            }, "\n"),
            text
        )
        assert.has_error(function()
            apl.translate({ priorityList = { cast(100) } }, ctx({ extra = { { before = "big_hit", line = "dot" } } }))
        end, "extra: no big_hit line in actions")
    end)

    -- L1808: a recipe's own defensive line goes first in the default list, in recipe order, after the levelingFirst
    -- lines (which lead: a form, the Hunters' pet calls, L1059)
    it("puts recipe extra lines marked `first` at the top of the default list, in recipe order", function()
        local text = apl.translate(
            { priorityList = { cast(100), cast(200) } },
            ctx({
                levelingFirst = { "roar" },
                extra = {
                    { first = true, line = "dot,if=health.known&health.pct<=settings.dot_health" },
                    { before = "big_hit", line = "starfire" },
                    { first = true, line = "drain,if=health.known&health.pct<=settings.drain_health" },
                },
            })
        )
        assert.are.equal(
            table.concat({
                "actions=roar",
                "actions+=/dot,if=health.known&health.pct<=settings.dot_health",
                "actions+=/drain,if=health.known&health.pct<=settings.drain_health",
                "actions+=/strike",
                "actions+=/starfire",
                "actions+=/big_hit",
            }, "\n"),
            text
        )
    end)

    -- L1808 (owner "Setting per line"; Healthstone in every pack): a shared setting named `<action>_health` whose action
    -- the ability set has is a line in every pack's default list, after the recipe's `first` lines, the setting
    -- listed in the header; a pack that casts that action already keeps its own line, the next shared one after it
    it("puts a line for each shared health setting in the default list (rule 25)", function()
        local function build(r, list)
            local c = ctx(r)
            c.set.sharedSettings = {
                { key = "stone_health", default = 30 },
                { key = "trinket_health", default = 25 },
                { key = "nothing_health", default = 10 },
            }
            return apl.translate({ priorityList = list }, c)
        end
        local text, _, toggles = build(
            { extra = { { first = true, line = "dot,if=health.known&health.pct<=settings.dot_health" } } },
            { cast(100) }
        )
        assert.are.equal(
            table.concat({
                "actions=dot,if=health.known&health.pct<=settings.dot_health",
                "actions+=/stone,use_off_gcd=1,if=health.known&health.pct<=settings.stone_health",
                "actions+=/trinket,use_off_gcd=1,if=health.known&health.pct<=settings.trinket_health",
                "actions+=/strike",
            }, "\n"),
            text
        )
        assert.are.same({
            { "stone_health", 30, "player health threshold, percent" },
            { "trinket_health", 25, "player health threshold, percent" },
        }, toggles)
        -- the pack's own stone line (a wowsims line) stays where it is; the next shared line follows it
        text = build({}, { cast(100), { action = { castSpell = { spellId = { itemId = 556 } } } }, cast(200) })
        assert.are.equal(
            table.concat({
                "actions=strike",
                "actions+=/stone,use_off_gcd=1",
                "actions+=/trinket,use_off_gcd=1,if=health.known&health.pct<=settings.trinket_health",
                "actions+=/big_hit",
            }, "\n"),
            text
        )
        -- def-2 review Minor 9 (stick with wowsims): wowsims's own defensive lines (an ability on the Defensives
        -- toggle) keep their order; the shared lines come after the last of them, the pack's own stone line included
        local c = ctx({})
        c.set.sharedSettings = { { key = "stone_health", default = 30 }, { key = "trinket_health", default = 25 } }
        c.set.abilities.big_hit.toggle = "defensives"
        c.set.abilities.stone.toggle = "defensives"
        text = apl.translate({ priorityList = { cast(100), cast(200), cast(300), cast(200), cast(100) } }, c)
        assert.are.equal(
            table.concat({
                "actions=strike",
                "actions+=/big_hit",
                "actions+=/roar,use_off_gcd=1",
                "actions+=/big_hit",
                "actions+=/stone,use_off_gcd=1,if=health.known&health.pct<=settings.stone_health",
                "actions+=/trinket,use_off_gcd=1,if=health.known&health.pct<=settings.trinket_health",
                "actions+=/strike",
            }, "\n"),
            text
        )
        c = ctx({})
        c.set.sharedSettings = { { key = "stone_health", default = 30 }, { key = "trinket_health", default = 25 } }
        c.set.abilities.big_hit.toggle = "defensives"
        c.set.abilities.stone.toggle = "defensives"
        text = apl.translate(
            { priorityList = { { action = { castSpell = { spellId = { itemId = 556 } } } }, cast(200), cast(100) } },
            c
        )
        assert.are.equal(
            table.concat({
                "actions=stone,use_off_gcd=1",
                "actions+=/big_hit",
                "actions+=/trinket,use_off_gcd=1,if=health.known&health.pct<=settings.trinket_health",
                "actions+=/strike",
            }, "\n"),
            text
        )
    end)

    -- INT-1 (owner 2026-12-01: interrupts in 1.0.0, real kicks only): each kick of the set is a line in every pack's
    -- default list after rule 25's lines, by key, the off-GCD one flagged; a pack that casts it already keeps its own
    it("puts a line for each kick of the ability set after the shared health lines (rule 28)", function()
        local c = ctx({})
        c.set.sharedSettings = { { key = "stone_health", default = 30 } }
        c.set.kicks = { "roar", "strike" }
        local text = apl.translate({ priorityList = { cast(200) } }, c)
        assert.are.equal(
            table.concat({
                "actions=stone,use_off_gcd=1,if=health.known&health.pct<=settings.stone_health",
                "actions+=/roar,use_off_gcd=1,if=target.casting",
                "actions+=/strike,if=target.casting",
                "actions+=/big_hit",
            }, "\n"),
            text
        )
        c = ctx({})
        c.set.kicks = { "roar", "strike" }
        text = apl.translate({ priorityList = { cast(200), cast(100) } }, c)
        assert.are.equal(
            table.concat(
                { "actions=roar,use_off_gcd=1,if=target.casting", "actions+=/big_hit", "actions+=/strike" },
                "\n"
            ),
            text
        )
    end)

    it("puts a recipe extra line marked `last` before the last line of its anchor action", function()
        local text = apl.translate(
            { priorityList = { cast(100), cast(200), cast(100) } },
            ctx({ extra = { { before = "strike", last = true, line = "dot" } } })
        )
        assert.are.equal(
            table.concat({ "actions=strike", "actions+=/big_hit", "actions+=/dot", "actions+=/strike" }, "\n"),
            text
        )
    end)

    it("guards a cast entry keyed `<list> #<n>` on that entry's line only, after its own condition", function()
        local text = apl.translate(
            { priorityList = { cast(100), cast(200), cast(100, E) } },
            ctx({
                executePhase = "execute_phase",
                guard = {
                    ["default #1"] = { expect = "strike", cond = "buff.fury.up" },
                    ["default #3"] = { expect = "strike", cond = "time>1" },
                },
            })
        )
        assert.are.equal(
            table.concat({
                "actions=strike,if=buff.fury.up",
                "actions+=/big_hit",
                "actions+=/strike,if=execute_phase&time>1",
            }, "\n"),
            text
        )
    end)

    -- A positional key names an entry by its place: a re-pin that shifts the list must raise, not guard another line.
    it("raises at build when a positional guard's entry is not the action it expects, or names none", function()
        local hidden = { hide = true, action = { castSpell = { spellId = { spellId = 200 } } } }
        local function build(guard, list)
            return apl.translate(
                { priorityList = list or { cast(100), cast(200), cast(100) } },
                ctx({ pack = "Test (wowsims.com)", guard = guard })
            )
        end
        assert.has_error(function()
            build({ ["default #2"] = { expect = "strike", cond = "time>1" } })
        end, "guard: Test (wowsims.com) default #2 is big_hit, not strike")
        assert.has_error(function()
            build({ ["default #2"] = "time>1" })
        end, 'guard: Test (wowsims.com) default #2 names no expected action (expect = "big_hit")')
        assert.has_error(function() -- an omitted entry is checked too
            build({ ["default #2"] = { expect = "strike", cond = "time>1" } }, { cast(100), hidden })
        end, "guard: Test (wowsims.com) default #2 is big_hit, not strike")
        assert.has_no_error(function()
            build({ ["default #2"] = { expect = "big_hit", cond = "time>1" } }, { cast(100), hidden })
        end)
        assert.has_error(function() -- review M2: a group no line calls is never translated, so never checked
            apl.translate(
                { priorityList = { cast(100) }, groups = { { name = "Unused", actions = { cast(100) } } } },
                ctx({ pack = "Test (wowsims.com)", guard = { ["unused #1"] = { expect = "strike", cond = "time>1" } } })
            )
        end, "guard: Test (wowsims.com) unused #1: its list is never translated")
    end)

    it("actionGroupUsed of a group with actions is wowsims's constant: a shown reference to it exists", function()
        local function used(name)
            return { actionGroupUsed = { name = name } }
        end
        local text, omitted = apl.translate({
            priorityList = {
                { action = { groupReference = { groupName = "Weave" } } },
                { hide = true, action = { groupReference = { groupName = "Hidden" } } },
                cast(100, used("Weave")),
                cast(200, used("Hidden")),
                cast(300, used("Nested")),
                cast(400, used("Unreferenced")),
            },
            groups = {
                { name = "Weave", actions = { cast(400), { action = { groupReference = { groupName = "Nested" } } } } },
                { name = "Hidden", actions = { cast(400) } },
                { name = "Nested", actions = { cast(400) } },
                { name = "Unreferenced", actions = { cast(400) } },
            },
        }, ctx())
        assert.are.equal(
            table.concat({
                "actions=call_action_list,name=weave",
                "actions+=/strike,focus=1",
                "actions+=/roar,use_off_gcd=1",
                "actions.weave=dot",
                "actions.weave+=/call_action_list,name=nested",
                "actions.nested=dot",
            }, "\n"),
            text
        )
        assert.are.same({ "default #2: hidden", "default #4: never", "default #6: never" }, omitted)
        local _, unknown = apl.translate({ priorityList = { cast(100, used("Nowhere")) } }, ctx())
        assert.are.same({ "default #1: actionGroupUsed Nowhere" }, unknown)
    end)

    it(
        "multipleCdUsages without a base spell: wowsims's fight-length test as fight_remains (R42), else true",
        function()
            local function mcu(o)
                o.targetSpellId = { spellId = 400 }
                o.offset = const("0ms")
                return { multipleCdUsages = o }
            end
            local text, omitted = apl.translate({
                priorityList = {
                    cast(400, mcu({ alignCdEnd = true })),
                    cast(100, mcu({})),
                    cast(200, mcu({ alignCdEnd = true, baseSpellId = { spellId = 200 } })),
                },
            }, ctx())
            assert.are.equal(
                table.concat({
                    "actions=dot,if=(fight_remains<=buff.dot.duration|fight_remains>(cooldown.dot.duration+(buff.dot.duration/2)))",
                    "actions+=/strike,focus=1",
                }, "\n"),
                text
            )
            assert.are.same({ "default #3: multipleCdUsages with a base spell" }, omitted)
        end
    )

    it("lists a recipe setting a line reads after the APL's own toggles, with its description", function()
        local r = {
            leveling = { "roar,if=settings.roar_filler&!action.big_hit.known" },
            settings = {
                roar_filler = { default = true, desc = "Roar fills the GCD" },
                unread = { default = false, desc = "no line reads it" },
            },
        }
        local text, _, toggles = apl.translate({
            priorityList = { cast(100, { actionGroupUsed = { name = "Big ON/OFF" } }) },
            groups = { { name = "Big ON/OFF", actions = { { action = {} } } } },
        }, ctx(r))
        assert.are.equal(
            "actions=strike,if=settings.wowsims_big\nactions+=/roar,if=settings.roar_filler&!action.big_hit.known",
            text
        )
        assert.are.same({
            { "wowsims_big", false, "wowsims ON/OFF group" },
            { "roar_filler", true, "Roar fills the GCD" },
        }, toggles)
    end)

    -- rule 26 (lane SET-D): a declared wowsims constant is read as its setting, bool or number, never folded; the
    -- header lists it with the request's value as its default, only when an emitted line reads it
    it("reads a declared constant as its setting (rule 26)", function()
        local r = {
            executePhase = "execute_phase",
            variables = { ["Use Big"] = "use_big", ["Big Energy"] = "big_energy", ["Unread"] = "unread_var" },
        }
        local text, omitted, toggles = apl.translate({
            valueVariables = {
                { name = "Use Big", value = const("false") },
                { name = "Big Energy", value = const("40s") },
                { name = "Unread", value = const("true") },
            },
            priorityList = {
                cast(
                    200,
                    AND(
                        { variableRef = { name = "Use Big" } },
                        cmp("OpGe", { currentEnergy = {} }, {
                            variableRef = { name = "Big Energy" },
                        })
                    )
                ),
                cast(100, NOT({ variableRef = { name = "Use Big" } })),
            },
        }, ctx(r))
        assert.are.equal(
            "actions=big_hit,if=(settings.use_big&energy.lo>=settings.big_energy)\nactions+=/strike,if=!settings.use_big",
            text
        )
        assert.are.same({}, omitted)
        assert.are.same({
            { "big_energy", 40, "wowsims variable: Big Energy" },
            { "use_big", false, "wowsims variable: Use Big" },
        }, toggles)
    end)

    -- rule 30 (HS-FORECAST part 2): a declared line threshold reads its setting in that action's line only, by its op;
    -- one number a setting (a second raises)
    it("reads a declared line threshold as its setting (rule 30)", function()
        local th = { ["big_hit energy.lo>="] = "big_energy", ["big_hit energy.lo>"] = "big_energy_more" }
        local text, _, toggles = apl.translate({
            priorityList = {
                cast(
                    200,
                    OR(
                        cmp("OpGe", { currentEnergy = {} }, const("40")),
                        cmp("OpGt", { currentEnergy = {} }, const("60"))
                    )
                ),
                cast(100, cmp("OpGe", { currentEnergy = {} }, const("40"))),
            },
        }, ctx({ thresholds = th }))
        assert.are.equal(
            "actions=big_hit,if=(energy.lo>=settings.big_energy|energy.lo>settings.big_energy_more)\n"
                .. "actions+=/strike,if=energy.lo>=40",
            text
        )
        assert.are.same({
            { "big_energy", 40, "line threshold" },
            { "big_energy_more", 60, "line threshold" },
        }, toggles)
        assert.has_error(function()
            apl.translate({
                priorityList = {
                    cast(200, cmp("OpGe", { currentEnergy = {} }, const("40"))),
                    cast(200, cmp("OpGe", { currentEnergy = {} }, const("50"))),
                },
            }, ctx({ thresholds = th }))
        end, "rule 30: big_energy stands for two numbers (40 and 50)")
    end)

    -- rule 27 (lane SET-D2): wowsims's simple-rotation knobs (a group reference's hide, a constant, a group's cast)
    -- as a class choice setting; the request's value is the harness's, the declared default the game's
    it(
        "shows a group reference under its choice's term, hidden or not, and reads actionGroupUsed as it (rule 27)",
        function()
            local r = {
                executePhase = "execute_phase",
                choices = {
                    {
                        key = "sunder",
                        values = { "none", "help", "maintain" },
                        shows = { Help = { "help", "maintain" }, Keep = { "maintain" } },
                    },
                    { key = "weave", shows = { Weave = true } },
                    { key = "absent", shows = { Nowhere = true } }, -- no target in this APL: no setting
                },
            }
            local text, omitted, toggles = apl.translate({
                priorityList = {
                    {
                        action = {
                            groupReference = { groupName = "Help" },
                            condition = cmp("OpEq", { numberTargets = {} }, const("1")),
                        },
                    },
                    { action = { groupReference = { groupName = "Keep" } }, hide = true },
                    { action = { groupReference = { groupName = "Weave" } } },
                    cast(100, NOT({ actionGroupUsed = { name = "Weave" } })),
                },
                groups = {
                    { name = "Help", actions = { cast(200) } },
                    { name = "Keep", actions = { cast(300) } },
                    { name = "Weave", actions = { cast(400) } },
                },
            }, ctx(r))
            assert.are.equal(
                table.concat({
                    "actions=call_action_list,name=help,if=(settings.sunder!='none'&active_enemies=1)",
                    "actions+=/call_action_list,name=keep,if=settings.sunder='maintain'",
                    "actions+=/call_action_list,name=weave,if=settings.weave",
                    "actions+=/strike,if=!settings.weave",
                    "actions.help=big_hit",
                    "actions.keep=roar,use_off_gcd=1",
                    "actions.weave=dot",
                }, "\n"),
                text
            )
            assert.are.same({}, omitted)
            assert.are.same({
                { "sunder", "help", "choice: none, help, maintain" },
                { "weave", true, "group toggle" },
            }, toggles)
        end
    )

    it(
        "reads a constant and replaces a group's cast under a choice, its default apart from the request's (rule 27)",
        function()
            local r = {
                executePhase = "execute_phase",
                choices = {
                    {
                        key = "judge",
                        values = { "none", "red", "blue" },
                        default = "none",
                        reads = { ["Has judge"] = { "red", "blue" } },
                        casts = { Judge = { red = 200, blue = 400 } },
                    },
                },
            }
            local text, omitted, toggles = apl.translate({
                valueVariables = { { name = "Has judge", value = const("true") } },
                priorityList = {
                    { action = { groupReference = { groupName = "Judge" } } },
                    cast(100, NOT({ variableRef = { name = "Has judge" } })),
                },
                groups = { { name = "Judge", actions = { cast(200, { variableRef = { name = "Has judge" } }) } } },
            }, ctx(r))
            assert.are.equal(
                table.concat({
                    "actions=call_action_list,name=judge",
                    "actions+=/strike,if=settings.judge='none'", -- a `not` of a choice's read is its other values' term
                    "actions.judge=big_hit,if=settings.judge='red'",
                    "actions.judge+=/dot,if=settings.judge='blue'",
                }, "\n"),
                text
            )
            assert.are.same({}, omitted)
            assert.are.same({ { "judge", "none in game, red in the harness", "choice: none, red, blue" } }, toggles)
        end
    )

    -- rule 31 (lane sha-110, owner 2026-12-12): a recipe's `chosen` swaps one pre-pull cast for a line per candidate,
    -- under the setting's term, and keeps the same lines up in combat after the `after` line
    it(
        "turns a pre-pull cast into one line a candidate, before the pull and after a line of the list (rule 31)",
        function()
            local r = {
                executePhase = "execute_phase",
                chosen = {
                    setting = "pick",
                    what = "pick",
                    default = "a",
                    order = { "a", "b" },
                    candidates = { a = "big_hit", b = "dot" },
                    replace = "big_hit",
                    after = "strike",
                },
            }
            local text, _, _, header = apl.translate({
                prepullActions = { { action = cast(200).action, doAtValue = const("-3s") } },
                priorityList = { cast(100), cast(400) },
            }, ctx(r))
            assert.are.equal(
                table.concat({
                    "actions.precombat=big_hit,if=settings.pick='a'&!buff.big_hit.up",
                    "actions.precombat+=/dot,if=settings.pick='b'&!buff.dot.up",
                    "actions=strike",
                    "actions+=/big_hit,if=settings.pick='a'&!buff.big_hit.up",
                    "actions+=/dot,if=settings.pick='b'&!buff.dot.up",
                    "actions+=/dot",
                }, "\n"),
                text
            )
            assert.are.same(
                "# Setting pick (choice of pick: a, b, none), default a in game and in the harness.",
                header[1]
            )
            assert.has_error(function()
                r.chosen.after = "roar"
                apl.translate({
                    prepullActions = { { action = cast(200).action, doAtValue = const("-3s") } },
                    priorityList = { cast(100) },
                }, ctx(r))
            end, "chosen: no roar line")
        end
    )

    -- rule 31's `fallback` (L2234, owner 2026-12-13): the `from` value's line needs its cast known, and the `to` value's
    -- line also takes that value's place while the cast is unknown
    it("falls a chosen value back to another while its cast is unknown (rule 31 fallback)", function()
        local r = {
            executePhase = "execute_phase",
            chosen = {
                setting = "pick",
                what = "pick",
                default = "a",
                order = { "a", "b" },
                candidates = { a = "big_hit", b = "dot" },
                fallback = { from = "a", to = "b" },
                replace = "big_hit",
                after = "strike",
            },
        }
        local text = apl.translate({
            prepullActions = { { action = cast(200).action, doAtValue = const("-3s") } },
            priorityList = { cast(100), cast(400) },
        }, ctx(r))
        assert.is_truthy(
            text:find(
                "actions.precombat=big_hit,if=settings.pick='a'&action.big_hit.known&!buff.big_hit.up\n"
                    .. "actions.precombat+=/dot,if=(settings.pick='b'|settings.pick='a'&!action.big_hit.known)&!buff.dot.up\n",
                1,
                true
            ),
            text
        )
    end)

    -- rule 31's `refresh` (SHA-120, owner 2026-12-18): one candidate's in-combat line also needs an on/off setting (off by
    -- default: before the pull only, as wowsims) and its read under a number setting; its pre-pull line, the other
    -- candidates' lines and the fallback stay as they are
    it("gates one chosen candidate's in-combat line on a toggle and a threshold (rule 31 refresh)", function()
        local r = {
            executePhase = "execute_phase",
            chosen = {
                setting = "pick",
                what = "pick",
                default = "a",
                order = { "a", "b" },
                candidates = { a = "big_hit", b = "dot" },
                fallback = { from = "a", to = "b" },
                refresh = {
                    value = "a",
                    toggle = "pick_refresh",
                    threshold = "pick_refresh_pct",
                    read = "mana.pct_lo",
                    default = 20,
                },
                replace = "big_hit",
                after = "strike",
            },
        }
        local text, _, toggles, header = apl.translate({
            prepullActions = { { action = cast(200).action, doAtValue = const("-3s") } },
            priorityList = { cast(100), cast(400) },
        }, ctx(r))
        local a = "big_hit,if=settings.pick='a'&action.big_hit.known&!buff.big_hit.up"
        local b = "dot,if=(settings.pick='b'|settings.pick='a'&!action.big_hit.known)&!buff.dot.up"
        assert.are.equal(
            table.concat({
                "actions.precombat=" .. a,
                "actions.precombat+=/" .. b,
                "actions=strike",
                "actions+=/" .. a .. "&settings.pick_refresh&mana.pct_lo<settings.pick_refresh_pct",
                "actions+=/" .. b,
                "actions+=/dot",
            }, "\n"),
            text
        )
        assert.are.same({
            { "pick_refresh", false, "in-combat refresh of big_hit" },
            { "pick_refresh_pct", 20, "in-combat refresh of big_hit: under this mana.pct_lo" },
        }, toggles)
        assert.are.same({
            "# Setting pick (choice of pick: a, b, none), default a in game and in the harness.",
            "# Deviation: big_hit: wowsims casts it once before the pull (its in-combat line is commented out); so does this pack at the default: the pick_refresh setting (off by default) also recasts it in combat while mana.pct_lo is under pick_refresh_pct (default 20).",
            "# Deviation: dot: the pick setting's b also keeps it up in combat.",
        }, { header[1], header[2], header[3] })
        r.chosen.refresh.value = "c" -- a typo fails the export
        assert.is_false((pcall(apl.translate, {
            prepullActions = { { action = cast(200).action, doAtValue = const("-3s") } },
            priorityList = { cast(100), cast(400) },
        }, ctx(r))))
    end)

    it("refuses a chosen fallback naming a value outside the order (a typo fails the export)", function()
        local function run(fallback)
            return pcall(
                apl.translate,
                {
                    prepullActions = { { action = cast(200).action, doAtValue = const("-3s") } },
                    priorityList = { cast(100), cast(400) },
                },
                ctx({
                    executePhase = "execute_phase",
                    chosen = {
                        setting = "pick",
                        what = "pick",
                        default = "a",
                        order = { "a", "b" },
                        candidates = { a = "big_hit", b = "dot" },
                        fallback = fallback,
                        replace = "big_hit",
                        after = "strike",
                    },
                })
            )
        end
        assert.is_false((run({ from = "a", to = "c" })))
        assert.is_false((run({ from = "x", to = "b" })))
        assert.is_true((run({ from = "a", to = "b" })))
    end)

    it("refuses a choice the request does not pin to one value, or finds only in part (rule 27)", function()
        local function run(choice, hide)
            return pcall(apl.translate, {
                valueVariables = { { name = "Has judge", value = const("true") } },
                priorityList = { { action = { groupReference = { groupName = "Judge" } }, hide = hide } },
                groups = { { name = "Judge", actions = { cast(200) } } },
            }, ctx({ choices = { choice } }))
        end
        -- the constant says red or blue, the cast says neither
        local ok, err = run({
            key = "j",
            values = { "none", "red", "blue" },
            reads = { ["Has judge"] = { "red", "blue" } },
            casts = { Judge = { red = 100, blue = 400 } },
        })
        assert.is_false(ok)
        assert.matches("rule 27: j: the request agrees with 0 values", err)
        ok, err = run({ key = "j", values = { "none", "red" }, shows = { Judge = { "red" }, Gone = { "red" } } })
        assert.is_false(ok)
        assert.matches("rule 27: j: Gone is not in this APL", err)
    end)

    it("guards each candidate of a choice by its own aura only (rules 1 and 27)", function()
        -- luacheck: read globals applyBuff removeBuff
        local r = {
            choices = {
                { key = "judge", values = { "red", "blue" }, casts = { Judge = { red = 1100, blue = 1200 } } },
            },
        }
        local kit = {
            abilities = {
                red_seal = {
                    key = "red_seal",
                    id = 1100,
                    gcd = "spell",
                    handler = function()
                        removeBuff("blue_seal")
                        applyBuff("red_seal")
                    end,
                },
                blue_seal = {
                    key = "blue_seal",
                    id = 1200,
                    gcd = "spell",
                    handler = function()
                        removeBuff("red_seal")
                        applyBuff("blue_seal")
                    end,
                },
            },
            auras = { red_seal = { id = 1100, duration = 30 }, blue_seal = { id = 1200, duration = 30 } },
            talents = {},
        }
        local text = apl.translate({
            prepullActions = { { action = { groupReference = { groupName = "Judge" } }, doAtValue = const("-1.5s") } },
            priorityList = {},
            groups = { { name = "Judge", actions = { cast(1100) } } },
        }, apl.context(kit, r))
        assert.are.equal(
            table.concat({
                "actions.precombat=call_action_list,name=judge",
                "actions.judge=red_seal,if=!buff.red_seal.up&settings.judge='red'",
                "actions.judge+=/blue_seal,if=!buff.blue_seal.up&settings.judge='blue'",
            }, "\n"),
            text
        )
    end)

    it("leaves a declared variable alone where the APL derives it (rule 26)", function()
        assert.are.equal("actions=strike,if=energy.lo>=energy.lo", (apl.translate({
            valueVariables = { { name = "Derived", value = { currentEnergy = {} } } },
            priorityList = {
                cast(100, cmp("OpGe", { currentEnergy = {} }, { variableRef = { name = "Derived" } })),
            },
        }, ctx({ variables = { Derived = "derived" } }))))
    end)

    it("orders the prepull by doAtValue, earliest first, ties in the APL's order, with no prepull_at", function()
        local function at(id, v, cond)
            local e = cast(id, cond)
            e.doAtValue = type(v) == "table" and v or (v and const(v))
            return e
        end
        local text, omitted = apl.translate({
            prepullActions = {
                at(100, "-1.5s"),
                at(300, "-10s"),
                at(200, "-1.5s", { ["not"] = { val = { auraIsActive = { auraId = { spellId = 900 } } } } }),
                at(400, "0s"),
                at(400),
                at(100, "2s"),
                at(200, { variableRef = { name = "x" } }),
            },
        }, ctx())
        assert.are.equal(
            table.concat({
                "actions.precombat=roar,use_off_gcd=1",
                "actions.precombat+=/strike", -- pre-pull lines carry no tier
                "actions.precombat+=/big_hit,if=(!talent.furious.enabled|!buff.fury.up)",
                "actions.precombat+=/dot",
            }, "\n"),
            text
        )
        assert.are.same({
            "precombat #5: no doAtValue",
            "precombat #6: doAtValue after the pull",
            "precombat #7: doAtValue not a constant",
        }, omitted)
    end)

    describe("the pre-pull guard (rule 1: from what each line's handler does)", function()
        -- A kit whose handlers run in a stub environment, as the engine's (setfenv( f, state )): the translator
        -- records the verbs each handler calls.
        -- luacheck: read globals applyBuff applyDebuff removeBuff summonTotem buff
        local function noop() end
        local leaf = { up = false, down = true, remains = 0 }
        local env = {
            applyBuff = noop,
            applyDebuff = noop,
            removeBuff = noop,
            summonTotem = noop,
            error = error,
            buff = setmetatable({}, {
                __index = function()
                    return leaf
                end,
            }),
        }
        local function h(f)
            return setfenv(f, env)
        end
        -- the engine's shape of a field the kit computes: kept in `funcs`, run on read (Spec/Auras.lua, Abilities.lua)
        local function computed(t, funcs)
            t.funcs = funcs
            return setmetatable(t, {
                __index = function(x, k)
                    if x.funcs[k] then
                        return x.funcs[k]()
                    end
                end,
            })
        end
        local function guardCtx(r)
            local kit = {
                abilities = {
                    shout = {
                        key = "shout",
                        id = 1001,
                        gcd = "spell",
                        cooldown = 0,
                        handler = h(function()
                            applyBuff("shout")
                        end),
                    },
                    mark = {
                        key = "mark",
                        id = 1002,
                        gcd = "spell",
                        cooldown = 0,
                        handler = h(function()
                            applyDebuff("target", "mark")
                        end),
                    },
                    rage = {
                        key = "rage",
                        id = 1003,
                        gcd = "off",
                        cooldown = 60,
                        handler = h(function()
                            applyBuff("rage")
                        end),
                    },
                    move = {
                        key = "move",
                        id = 1004,
                        gcd = "off",
                        cooldown = 15,
                        handler = h(function()
                            applyDebuff("target", "move_stun")
                        end),
                    },
                    totem = {
                        key = "totem",
                        id = 1005,
                        gcd = "spell",
                        cooldown = 0,
                        handler = h(function()
                            summonTotem("totem", "air", 300)
                        end),
                    },
                    seal_a = {
                        key = "seal_a",
                        id = 1006,
                        gcd = "spell",
                        cooldown = 0,
                        handler = h(function()
                            if buff.seal_b.up then
                                removeBuff("seal_b")
                            end
                            applyBuff("seal_a")
                        end),
                    },
                    seal_b = {
                        key = "seal_b",
                        id = 1007,
                        gcd = "spell",
                        cooldown = 0,
                        handler = h(function()
                            if buff.seal_a.up then
                                removeBuff("seal_a")
                            end
                            applyBuff("seal_b")
                        end),
                    },
                    stance = {
                        key = "stance",
                        id = 1008,
                        gcd = "off",
                        cooldown = 1,
                        handler = h(function()
                            removeBuff("other_stance")
                            applyBuff("stance")
                        end),
                    },
                    boom = {
                        key = "boom",
                        id = 1009,
                        gcd = "spell",
                        cooldown = 0,
                        handler = h(function()
                            error("stub lacks x")
                        end),
                    },
                    plain = { key = "plain", id = 1010, gcd = "spell", cooldown = 0 },
                    -- L504: casts with travel (the kit's velocity, its flightTime), no aura of their own
                    bolt = { key = "bolt", id = 1014, gcd = "spell", cooldown = 0, velocity = 20 },
                    dart = { key = "dart", id = 1015, gcd = "spell", cooldown = 0, flightTime = 0.5 },
                    lance = { key = "lance", id = 1016, gcd = "spell", cooldown = 60, velocity = 20 },
                    swing = {
                        key = "swing",
                        id = 1011,
                        gcd = "off",
                        cooldown = 60,
                        handler = h(function()
                            applyBuff("swing")
                        end),
                    },
                    quick = {
                        key = "quick",
                        id = 1012,
                        gcd = "off",
                        cooldown = 60,
                        handler = h(function()
                            applyBuff("quick")
                        end),
                    },
                    -- CN21 (review M1): a computed cooldown (300) longer than the aura (10): moot if it were read
                    slow = computed({
                        key = "slow",
                        id = 1013,
                        gcd = "off",
                        handler = h(function()
                            applyBuff("slow")
                        end),
                    }, {
                        cooldown = function()
                            return 300
                        end,
                    }),
                },
                auras = {
                    shout = { id = 2001, duration = 120 },
                    mark = { id = 2002, duration = 60 },
                    rage = { id = 2003, duration = 10 },
                    move_stun = { id = 2004, duration = 1 },
                    seal_a = { id = 2006, duration = 30 },
                    seal_b = { id = 2007, duration = 30 },
                    stance = { id = 2008, duration = 3600 },
                    other_stance = { id = 2018, duration = 3600 },
                    boom = { id = 2009, duration = 30 },
                    -- CN21: the engine keeps a function duration in `funcs` and runs it on read, in the stub state,
                    -- which raises on a key it lacks (Guardian's prepull Maul: mainhand_speed)
                    swing = setmetatable({
                        id = 2010,
                        funcs = {
                            duration = function()
                                error('stub state lacks "mainhand_speed"')
                            end,
                        },
                    }, {
                        __index = function(t, k)
                            if t.funcs[k] then
                                return t.funcs[k]()
                            end
                        end,
                    }),
                    -- CN21 (review M1): a computed duration (1) under the cooldown (60): moot if it were read
                    quick = computed({ id = 2012 }, {
                        duration = function()
                            return 1
                        end,
                    }),
                    slow = { id = 2013, duration = 10 },
                },
                talents = {},
            }
            return apl.context(kit, r or { executePhase = "execute_phase" })
        end
        local function at(id, v, cond)
            local e = cast(id, cond)
            e.doAtValue = const(v)
            return e
        end

        it("writes each kind: buff, debuff, totem; none when moot, of another key, or no handler", function()
            local text, omitted = apl.translate({
                prepullActions = {
                    at(1001, "-5s"),
                    at(1002, "-5s"),
                    at(1003, "-4s"),
                    at(1004, "-1s"),
                    at(1005, "-4s"),
                    at(1008, "-3s", { isExecutePhase = { threshold = "E20" } }),
                    at(1009, "-2s"),
                    at(1010, "-2s"),
                },
            }, guardCtx())
            assert.are.equal(
                table.concat({
                    "actions.precombat=shout,if=!buff.shout.up",
                    "actions.precombat+=/mark,if=!debuff.mark.up",
                    "actions.precombat+=/rage,use_off_gcd=1",
                    "actions.precombat+=/totem,if=!totem.air.up",
                    "actions.precombat+=/stance,use_off_gcd=1,if=!buff.stance.up&execute_phase",
                    "actions.precombat+=/boom",
                    "actions.precombat+=/plain",
                    "actions.precombat+=/move,use_off_gcd=1",
                }, "\n"),
                text
            )
            assert.are.equal(1, #omitted)
            assert.matches("^precombat #7: no guard: boom's handler raised", omitted[1])
        end)

        -- CN21: a duration the kit computes (a function, run in the stub state) is unknown, never moot: the guard stays,
        -- and its read never raises (Guardian's prepull Maul, whose aura lasts the main hand's swing)
        it("keeps the guard of an aura whose duration is a function, without reading it", function()
            local text, omitted = apl.translate({ prepullActions = { at(1011, "-1s") } }, guardCtx())
            assert.are.equal("actions.precombat=swing,use_off_gcd=1,if=!buff.swing.up", text)
            assert.are.same({}, omitted)
        end)

        -- review M1: the rule, not a guarded read: a computed duration a read would call moot keeps the guard, and so
        -- does a computed cooldown
        it("keeps the guard of a computed duration or cooldown that a read would call moot", function()
            local text, omitted = apl.translate({ prepullActions = { at(1012, "-2s"), at(1013, "-1s") } }, guardCtx())
            assert.are.equal(
                "actions.precombat=quick,use_off_gcd=1,if=!buff.quick.up\n"
                    .. "actions.precombat+=/slow,use_off_gcd=1,if=!buff.slow.up",
                text
            )
            assert.are.same({}, omitted)
        end)

        it(
            "leaves a recipe's levelingFirst line in a pre-pull list unguarded (it carries its own condition)",
            function()
                local text =
                    apl.translate({ prepullActions = { at(1010, "-2s") } }, guardCtx({ levelingFirst = { "shout" } }))
                assert.are.equal(
                    table.concat({ "actions.precombat=shout", "actions.precombat+=/plain", "actions=shout" }, "\n"),
                    text
                )
            end
        )

        -- L102: a condition that already has the guard's term as an `&` term does not take it twice (Enhancement's
        -- `water_shield,if=!buff.water_shield.up&!buff.water_shield.up`)
        it("adds no guard term the line's condition already has", function()
            local down = NOT({ auraIsActive = { auraId = { spellId = 2001 } } })
            local text = apl.translate({
                prepullActions = {
                    at(1001, "-5s", down),
                    at(1001, "-4s", AND(down, { isExecutePhase = { threshold = "E20" } })),
                    at(1001, "-3s", OR(down, { isExecutePhase = { threshold = "E20" } })),
                },
            }, guardCtx())
            assert.are.equal(
                table.concat({
                    "actions.precombat=shout,if=!buff.shout.up",
                    "actions.precombat+=/shout,if=(!buff.shout.up&execute_phase)",
                    "actions.precombat+=/shout,if=!buff.shout.up&(!buff.shout.up|execute_phase)",
                }, "\n"),
                text
            )
        end)

        -- L504: in game the player stays out of combat until the cast lands, so an unguarded line with travel shows
        -- itself again while it flies and hides the next pre-pull line (Shadow Bolt then Corruption at -0.1 s); the term
        -- releases itself once the travel time passed (a miss never blanks the line). The last line has none to hide;
        -- a cooldown already hides it (Soul Fire's 60 s, Charge's).
        it("guards a cast with travel and a later pre-pull line until its travel time has passed (L504)", function()
            local text, omitted = apl.translate({
                prepullActions = {
                    at(1014, "-3s"),
                    at(1015, "-2s"),
                    at(1016, "-1.5s"),
                    at(1010, "-1s"),
                    at(1014, "-0.5s"),
                },
            }, guardCtx())
            assert.are.equal(
                table.concat({
                    "actions.precombat=bolt,if=action.bolt.time_since>action.bolt.travel_time",
                    "actions.precombat+=/dart,if=action.dart.time_since>action.dart.travel_time",
                    "actions.precombat+=/lance",
                    "actions.precombat+=/plain",
                    "actions.precombat+=/bolt",
                }, "\n"),
                text
            )
            assert.are.same({}, omitted)
        end)

        it("guards a mutually exclusive group's first line by every member's aura, later ones by their own", function()
            local text = apl.translate({
                prepullActions = { at(1006, "-3s"), at(1007, "-1.5s") },
            }, guardCtx())
            assert.are.equal(
                table.concat({
                    "actions.precombat=seal_a,if=!buff.seal_a.up&(!action.seal_b.known|!buff.seal_b.up)",
                    "actions.precombat+=/seal_b,if=!buff.seal_b.up",
                }, "\n"),
                text
            )
        end)

        it("reaches a group only the prepull calls, never one the priority also calls, nor the priority", function()
            local text = apl.translate({
                prepullActions = {
                    { action = { groupReference = { groupName = "Move" } }, doAtValue = const("-1s") },
                    { action = { groupReference = { groupName = "Both" } }, doAtValue = const("-1s") },
                },
                priorityList = { cast(1001), { action = { groupReference = { groupName = "Both" } } } },
                groups = {
                    { name = "Move", actions = { cast(1001), cast(1004) } },
                    { name = "Both", actions = { cast(1002) } },
                },
            }, guardCtx())
            assert.are.equal(
                table.concat({
                    "actions.precombat=call_action_list,name=move",
                    "actions.precombat+=/call_action_list,name=both",
                    "actions=shout",
                    "actions+=/call_action_list,name=both",
                    "actions.move=shout,if=!buff.shout.up",
                    "actions.move+=/move,use_off_gcd=1",
                    "actions.both=mark",
                }, "\n"),
                text
            )
        end)
    end)

    it("folds constants, omits hidden and unsupported entries, inlines variables, makes toggles settings", function()
        local text, omitted, toggles = apl.translate({
            priorityList = {
                { hide = true, action = { groupReference = { groupName = "Big ON/OFF" } } },
                { action = { groupReference = { groupName = "Weave ON/OFF" } } },
                cast(100, { ["and"] = { vals = { { actionGroupUsed = { name = "Big ON/OFF" } }, const("true") } } }),
                cast(200, {
                    ["or"] = {
                        vals = {
                            const("false"),
                            { auraIsKnown = { sourceUnit = { type = "Pet" }, auraId = { spellId = 900 } } },
                        },
                    },
                }),
                cast(300, { variableRef = { name = "Low" } }),
                { action = { wait = {} } },
                cast(999),
                { action = { groupReference = { groupName = "Opener" } } },
            },
            groups = {
                { name = "Big ON/OFF", actions = { { action = {} } } },
                { name = "Weave ON/OFF", actions = { { action = {} } } },
                { name = "Opener", actions = { cast(400) } },
            },
            valueVariables = { { name = "Low", value = cmp("OpLt", { currentRage = {} }, const("30")) } },
        }, ctx())
        assert.are.equal(
            table.concat({
                "actions=strike,focus=1,if=settings.wowsims_big",
                "actions+=/roar,use_off_gcd=1,if=rage.lo<30",
                "actions+=/call_action_list,name=opener",
                "actions.opener=dot",
            }, "\n"),
            text
        )
        assert.are.same(
            { "default #1: hidden", "default #4: never", "default #6: wait", "default #7: spell 999" },
            omitted
        )
        -- Weave is a switch no emitted line reads: not listed (ruling L14)
        assert.are.same({ { "wowsims_big", false, "wowsims ON/OFF group" } }, toggles)
    end)

    it("reads a resource's current value on the Pet as pet.<resource>; any other Pet value is unsupported", function()
        local pet = { sourceUnit = { type = "Pet", index = 0, owner = { type = "Self" } } }
        local text, omitted = apl.translate({
            priorityList = {
                cast(100, cmp("OpLt", { currentMana = pet }, const("115"))),
                cast(200, cmp("OpGt", { currentManaPercent = pet }, const("10%"))),
                cast(300, cmp("OpGt", { currentEnergy = pet }, const("40"))),
            },
        }, ctx())
        assert.are.equal(
            table.concat(
                { "actions=strike,focus=1,if=pet.mana<115", "actions+=/roar,use_off_gcd=1,if=pet.energy>40" },
                "\n"
            ),
            text
        )
        assert.are.same({ "default #2: currentManaPercent of Pet" }, omitted)
    end)

    it("writes our mana under a number as that number's share of the kit's pool too (rule 22)", function()
        local mana = { currentMana = {} }
        local rotation = {
            priorityList = {
                cast(100, cmp("OpLt", mana, const("1800"))),
                cast(200, cmp("OpGt", const("1000"), mana)), -- the number first
                cast(300, cmp("OpLe", mana, const("1401"))), -- 35.025 rounds up
                cast(400, cmp("OpGt", mana, const("500"))), -- over: stays absolute
            },
        }
        -- our character's first mana line is the kit's pool; the pet's (" - Imp") is not
        local log = table.concat({
            "[-1.00] [Spec (#1) - Imp] Gained 1.700 mana from {OtherID: 2, Tag: 1} (99.000 --> 99.000) of 100 total.",
            "[-1.00] [Spec (#1)] Gained 1.500 mana from {OtherID: 2, Tag: 1} (4000.000 --> 4000.000) of 4000 total.",
        }, "\n")
        local text, omitted = apl.translate(rotation, ctx(nil, nil, nil, log))
        assert.are.equal(
            table.concat({
                "actions=strike,focus=1,if=(mana.lo<1800&mana.pct_lo<45)",
                "actions+=/big_hit,if=(mana.lo<1000&mana.pct_lo<25)",
                "actions+=/roar,use_off_gcd=1,if=(mana.lo<=1401&mana.pct_lo<=36)",
                "actions+=/dot,if=mana.lo>500",
            }, "\n"),
            text
        )
        assert.are.same({}, omitted)
        -- no log: the kit's pool is unknown, so the entry is omitted
        local _, none = apl.translate({ priorityList = { cast(100, cmp("OpLt", mana, const("1800"))) } }, ctx())
        assert.are.same({ "default #1: currentMana against a number (no log: the kit's pool unknown)" }, none)
    end)

    -- rule 22 with rule 26: the share follows the setting, so a raised setting never binds at the kit's pool
    it("writes our mana under a setting as the setting's share of the kit's pool (rules 22, 26)", function()
        local log =
            "[-1.00] [Spec (#1)] Gained 1.500 mana from {OtherID: 2, Tag: 1} (4000.000 --> 4000.000) of 4000 total."
        local text, omitted = apl.translate({
            valueVariables = { { name = "Low Mana", value = const("1400") } },
            priorityList = { cast(100, cmp("OpLt", { currentMana = {} }, { variableRef = { name = "Low Mana" } })) },
        }, ctx({ executePhase = "execute_phase", variables = { ["Low Mana"] = "low_mana" } }, nil, nil, log))
        assert.are.equal("actions=strike,if=(mana.lo<settings.low_mana&mana.pct_lo<settings.low_mana*100/4000)", text)
        assert.are.same({}, omitted)
        -- the share's arithmetic: setting 2000 at the kit's pool, mana 1900 (47.5%) is under it
        local settings = { low_mana = 2000 }
        local lo, max = 1900, 4000
        assert.is_true(lo < settings.low_mana and 100 * (lo / max) < settings.low_mana * 100 / max)
    end)

    -- X3 (D6, L1885; L2316 low-resource-test-ruling): an "at most N" read of a pool, on a line whose own action
    -- M.CEILING names under that pool, against a number or a setting, reads the ceiling; anything else keeps the floor
    describe("at-most resource reads (rule 29, M.CEILING)", function()
        local saved
        before_each(function()
            saved = apl.CEILING
            apl.CEILING = { rage = { strike = true }, energy = { strike = true }, mana = { strike = true } }
        end)
        after_each(function()
            apl.CEILING = saved
        end)
        local rage, energy = { currentRage = {} }, { currentEnergy = {} }
        local log =
            "[-1.00] [Spec (#1)] Gained 1.500 mana from {OtherID: 2, Tag: 1} (4000.000 --> 4000.000) of 4000 total."

        it("reads hi under `<`/`<=` (either side), lo under `>`/`>=`; a `not` flips the side", function()
            local text, omitted = apl.translate({
                priorityList = {
                    cast(100, cmp("OpLe", rage, const("40"))),
                    cast(100, cmp("OpGe", const("40"), rage)), -- the number first
                    cast(100, cmp("OpGe", rage, const("40"))),
                    cast(100, cmp("OpLt", const("40"), rage)),
                    cast(100, NOT(cmp("OpLe", rage, const("40")))), -- not at most: at least, the floor
                    cast(100, NOT(cmp("OpGt", rage, const("40")))), -- not over: at most, the ceiling
                    cast(100, NOT(NOT(cmp("OpLt", energy, const("25"))))),
                    cast(100, cmp("OpEq", energy, const("25"))), -- neither side: the floor
                    cast(100, cmp("OpLt", { currentManaPercent = {} }, const("30%"))),
                    cast(100, cmp("OpGt", { currentManaPercent = {} }, const("30%"))),
                    -- math around the pool is no direct read: the floor (shortcut in the translator)
                    cast(100, cmp("OpLt", { math = { op = "OpAdd", lhs = rage, rhs = const("10") } }, const("40"))),
                },
            }, ctx())
            assert.are.equal(
                table.concat({
                    "actions=strike,focus=1,if=rage.hi<=40",
                    "actions+=/strike,focus=1,if=40>=rage.hi",
                    "actions+=/strike,focus=1,if=rage.lo>=40",
                    "actions+=/strike,focus=1,if=40<rage.lo",
                    "actions+=/strike,focus=1,if=!(rage.lo<=40)",
                    "actions+=/strike,focus=1,if=!(rage.hi>40)",
                    "actions+=/strike,focus=1,if=!(!(energy.hi<25))",
                    "actions+=/strike,focus=1,if=energy.lo=25",
                    "actions+=/strike,focus=1,if=mana.pct_hi<30",
                    "actions+=/strike,focus=1,if=mana.pct_lo>30",
                    "actions+=/strike,focus=1,if=(rage.lo+10)<40",
                }, "\n"),
                text
            )
            assert.are.same({}, omitted)
        end)

        it("folds our mana under a number on the ceiling, a `not` of it on the floor (rule 22)", function()
            apl.CEILING = { mana = { strike = true, big_hit = true, roar = true } }
            local mana = { currentMana = {} }
            local text = apl.translate({
                priorityList = {
                    cast(100, cmp("OpLt", mana, const("1800"))),
                    cast(200, NOT(cmp("OpLt", mana, const("1800")))),
                    cast(300, cmp("OpLt", mana, { variableRef = { name = "Low Mana" } })),
                },
                valueVariables = { { name = "Low Mana", value = const("1400") } },
            }, ctx(
                { executePhase = "execute_phase", variables = { ["Low Mana"] = "low_mana" } },
                nil,
                nil,
                log
            ))
            assert.are.equal(
                table.concat({
                    "actions=strike,if=(mana.hi<1800&mana.pct_hi<45)",
                    "actions+=/big_hit,if=!(mana.lo<1800&mana.pct_lo<45)",
                    "actions+=/roar,use_off_gcd=1,if=(mana.hi<settings.low_mana&mana.pct_hi<settings.low_mana*100/4000)",
                }, "\n"),
                text
            )
        end)

        it("leaves a pool M.CEILING does not name on the floor", function()
            apl.CEILING = { rage = { strike = true } }
            local text = apl.translate({
                priorityList = {
                    cast(100, cmp("OpLe", rage, const("40"))),
                    cast(200, cmp("OpLe", energy, const("40"))),
                    cast(300, cmp("OpLt", { currentManaPercent = {} }, const("30%"))),
                },
            }, ctx())
            assert.are.equal(
                table.concat({
                    "actions=strike,focus=1,if=rage.hi<=40",
                    "actions+=/big_hit,if=energy.lo<=40",
                    "actions+=/roar,use_off_gcd=1,if=mana.pct_lo<30",
                }, "\n"),
                text
            )
        end)

        -- a read inside a variable counts as its reader line's (as rule 30's): Feral's Shifting Power and Thistle Tea
        -- test their energy in variables only their own lines read (adaptive.apl.siml at 4348258107)
        it("reads a variable's read as its line's: hi on a named line, lo under a `not` and on another line", function()
            local text = apl.translate({
                valueVariables = { { name = "Low", value = cmp("OpLt", rage, const("30")) } },
                priorityList = {
                    cast(100, { variableRef = { name = "Low" } }),
                    cast(100, NOT({ variableRef = { name = "Low" } })),
                    cast(200, { variableRef = { name = "Low" } }),
                },
            }, ctx())
            assert.are.equal(
                table.concat({
                    "actions=strike,focus=1,if=rage.hi<30",
                    "actions+=/strike,focus=1,if=!(rage.lo<30)",
                    "actions+=/big_hit,if=rage.lo<30",
                }, "\n"),
                text
            )
        end)

        -- L2316: only the named line's own at-most read against an amount moves; its at-least reads stay
        it("reads hi only on a named action's line, against a number or a setting", function()
            local text, omitted = apl.translate({
                valueVariables = { { name = "Cap", value = const("80") } },
                priorityList = {
                    cast(100, cmp("OpLe", energy, const("25"))),
                    cast(100, cmp("OpLe", energy, { variableRef = { name = "Cap" } })), -- a setting (rule 26)
                    cast(200, cmp("OpLe", energy, const("25"))), -- not named: the floor
                    cast(100, OR(cmp("OpLe", energy, const("25")), cmp("OpGe", energy, const("90")))),
                    cast(100, NOT(cmp("OpLe", energy, const("25")))), -- one `not`: at least, the floor
                    -- against a cost: the engine's press gate reads lo, so the line splits the cases there too
                    cast(100, cmp("OpLt", energy, { spellCurrentCost = { spellId = { spellId = 200 } } })),
                    cast(100, cmp("OpLt", { math = { op = "OpAdd", lhs = energy, rhs = const("10") } }, const("40"))),
                },
            }, ctx({ executePhase = "execute_phase", focus = { strike = 1 }, variables = { Cap = "cap" } }))
            assert.are.equal(
                table.concat({
                    "actions=strike,focus=1,if=energy.hi<=25",
                    "actions+=/strike,focus=1,if=energy.hi<=settings.cap",
                    "actions+=/big_hit,if=energy.lo<=25",
                    "actions+=/strike,focus=1,if=(energy.hi<=25|energy.lo>=90)",
                    "actions+=/strike,focus=1,if=!(energy.lo<=25)",
                    "actions+=/strike,focus=1,if=(!action.big_hit.known|energy.lo<action.big_hit.cost)",
                    "actions+=/strike,focus=1,if=(energy.lo+10)<40",
                }, "\n"),
                text
            )
            assert.are.same({}, omitted)
        end)

        -- x3-review M2: a strictSequence's condition has no own action, so it never reads hi (its negation as text
        -- would read `!(energy.hi<=N)`); a carried hold (rule 19, L4) is read without an own action too
        it("keeps a strictSequence's condition and a carried hold on the floor", function()
            local function member(id)
                return { castSpell = { spellId = { spellId = id } } }
            end
            local seq = apl.translate({
                priorityList = {
                    {
                        action = {
                            condition = cmp("OpLe", energy, const("25")),
                            strictSequence = { actions = { member(100), member(200) } },
                        },
                    },
                },
            }, ctx())
            assert.is_truthy(seq:find("energy.lo<=25", 1, true), seq)
            assert.is_falsy(seq:find("energy.hi", 1, true), seq)
            local held = apl.translate({
                priorityList = {
                    {
                        action = {
                            condition = cmp("OpLe", energy, const("25")),
                            strictSequence = {
                                actions = { { waitUntil = { condition = cmp("OpGe", energy, const("90")) } } },
                            },
                        },
                    },
                    cast(100),
                },
            }, ctx())
            assert.is_truthy(held:find("energy.lo<=25", 1, true), held)
            assert.is_falsy(held:find("energy.hi", 1, true), held)
        end)

        -- M4: the mana fold stays on the floor while only energy names lines
        it("folds mana on the floor with only energy named", function()
            apl.CEILING = { energy = { strike = true } }
            local text = apl.translate(
                { priorityList = { cast(100, cmp("OpLt", { currentMana = {} }, const("1800"))) } },
                ctx(nil, nil, nil, log)
            )
            assert.are.equal("actions=strike,focus=1,if=(mana.lo<1800&mana.pct_lo<45)", text)
        end)

        it("names exactly the four energy refills the ruling lists, and no other pool", function()
            assert.are.same(
                { energy = { shank = true, thistle_tea = true, adrenaline_rush = true, shifting_power = true } },
                saved
            )
        end)
    end)

    it("reads auraIsKnown as registered on Self or the target; another unit's or player's is false", function()
        local function known(id, unit)
            return { auraIsKnown = { sourceUnit = unit and { type = unit } or nil, auraId = { spellId = id } } }
        end
        local text, omitted = apl.translate({
            priorityList = {
                cast(100, known(900)), -- the talent's aura
                cast(100, known(950)), -- a talent's spell, no aura
                cast(100, known(200, "Self")), -- an ability's
                cast(100, known(910)), -- an aura no talent or ability owns
                cast(100, known(951)), -- the recipe maps it to a talent's key
                cast(100, known(999)), -- nothing registers it
                cast(100, known(910, "CurrentTarget")), -- the target's: the same path
                cast(100, known(910, "Pet")),
                cast(100, { auraIsKnown = { auraId = { spellId = 200, tag = -1 } } }), -- another player's
                -- another player's aura is nil (never registered): dropped, as wowsims drops it
                cast(100, { auraIsActive = { auraId = { spellId = 910, tag = -1 } } }),
                cast(100, {
                    ["and"] = {
                        vals = {
                            { spellIsKnown = { spellId = { spellId = 200 } } },
                            { auraIsActive = { auraId = { spellId = 910, tag = -1 } } },
                        },
                    },
                }),
                cast(100, cmp("OpGt", { auraRemainingTime = { auraId = { spellId = 910, tag = -1 } } }, const("2s"))),
                -- an unresolved ID folds false inside an emitted line: its header note shows the silent fold
                cast(100, { ["or"] = { vals = { known(999), known(200, "Self") } } }),
            },
        }, ctx({ map = { [951] = "cuts" } }))
        assert.are.equal(
            table.concat({
                "actions=strike,if=talent.furious.enabled",
                "actions+=/strike,if=talent.cuts.enabled",
                "actions+=/strike,if=action.big_hit.known",
                "actions+=/strike",
                "actions+=/strike,if=talent.cuts.enabled",
                "actions+=/strike",
                "actions+=/strike",
                "actions+=/strike,if=action.big_hit.known",
                "actions+=/strike",
                "actions+=/strike,if=action.big_hit.known",
            }, "\n"),
            text
        )
        assert.are.same({
            "default #6: never",
            "default #8: never",
            "default #9: never",
            "default #13: auraIsKnown of the unresolved aura 999 folds false",
        }, omitted)
    end)

    it("reads auraIsKnown of an aura the recipe's knownAs names as that talent's enabled", function()
        local text = apl.translate({
            priorityList = { cast(100, { auraIsKnown = { auraId = { spellId = 910 } } }) },
        }, ctx({ knownAs = { [910] = "cuts" } }))
        assert.are.equal("actions=strike,if=talent.cuts.enabled", text)
    end)

    -- batch review M7: a knownAs naming a talent the kit lacks falls through as any other aura, with a header note
    it("notes a knownAs that names a talent the kit lacks, and resolves the aura as any other", function()
        local text, omitted = apl.translate({
            priorityList = { cast(100, { auraIsKnown = { auraId = { spellId = 910 } } }) },
        }, ctx({ knownAs = { [910] = "no_such_talent" } }))
        assert.are.equal("actions=strike", text)
        assert.are.same({
            "default #1: knownAs of the aura 910 names no_such_talent, a talent the kit lacks: read as any other aura",
        }, omitted)
    end)

    it(
        "reads auraIcdIsReady as the declaring aura's icd_ready, by its ID or its proc trigger's (a talent's: guarded)",
        function()
            local function icd(id)
                return { auraIcdIsReady = { auraId = { spellId = id }, includeReactionTime = true } }
            end
            local text, omitted = apl.translate({
                priorityList = {
                    cast(100, icd(960)), -- the proc aura's own ID
                    cast(100, { ["and"] = { vals = { icd(950), const("true") } } }), -- its trigger, a talent's spell
                    cast(100, { ["or"] = { vals = { icd(950), { auraIsActive = { auraId = { spellId = 910 } } } } } }),
                    cast(100, icd(910)), -- an aura declaring no icd
                    cast(
                        100,
                        { auraIcdIsReady = { sourceUnit = { type = "CurrentTarget" }, auraId = { spellId = 960 } } }
                    ),
                },
            }, ctx())
            assert.are.equal(
                table.concat({
                    "actions=strike,focus=1,if=buff.proc.icd_ready",
                    -- the constant folds the `and` to one term: guarded for either position (rule 6)
                    "actions+=/strike,focus=1,if=(!talent.cuts.enabled|(talent.cuts.enabled&buff.proc.icd_ready))",
                    "actions+=/strike,focus=1,if=((talent.cuts.enabled&buff.proc.icd_ready)|buff.stance.up)",
                }, "\n"),
                text
            )
            assert.are.same(
                { "default #4: auraIcdIsReady 910", "default #5: auraIcdIsReady of CurrentTarget" },
                omitted
            )
        end
    )

    it(
        "reads auraShouldRefresh as remains within the overlap (or short of max stacks), cancelAura, autoSwingTime",
        function()
            local function refresh(id, unit, overlap)
                return {
                    auraShouldRefresh = {
                        sourceUnit = unit and { type = unit } or nil,
                        auraId = { spellId = id },
                        maxOverlap = overlap and const(overlap) or nil,
                    },
                }
            end
            local text, omitted = apl.translate({
                priorityList = {
                    cast(400, refresh(400, "CurrentTarget", "6s")), -- its own aura: unguarded
                    cast(100, refresh(970)), -- the target's by default; a stacking aura
                    cast(100, refresh(400, "Self")), -- another ability's aura: guarded
                    { action = { cancelAura = { auraId = { spellId = 910 } } } },
                    cast(100, cmp("OpGt", { autoSwingTime = { autoType = "OffHand" } }, const("0s"))),
                    cast(100, cmp("OpGt", { autoSwingTime = { autoType = "Ranged" } }, const("0s"))),
                    cast(100, refresh(910)), -- no exclusive effect declared
                },
            }, ctx({ focus = { strike = 1 }, exclusive = { [400] = true, [970] = true } }))
            assert.are.equal(
                table.concat({
                    "actions=dot,if=debuff.dot.remains<=6",
                    "actions+=/strike,focus=1,if=(debuff.sunder.remains<=0|debuff.sunder.stack<5)",
                    "actions+=/strike,focus=1,if=(!action.dot.known|buff.dot.remains<=0)",
                    "actions+=/cancel_buff,buff_name=stance",
                    "actions+=/strike,focus=1,if=offhand_speed>0",
                    "actions+=/strike,focus=1,if=ranged_speed>0",
                }, "\n"),
                text
            )
            assert.are.same({ "default #7: auraShouldRefresh 910 (no exclusive effect declared)" }, omitted)
        end
    )

    it("lets a recipe `condition` and `guard` name a cancelAura line as cancel_buff (owner deviation R69)", function()
        local text = apl.translate({
            priorityList = {
                { action = { cancelAura = { auraId = { spellId = 910 } } } },
                cast(100),
            },
        }, ctx({ condition = { cancel_buff = "target.within5" }, guard = { cancel_buff = "time>1" } }))
        assert.are.equal(
            table.concat({
                "actions=cancel_buff,buff_name=stance,if=target.within5&time>1",
                "actions+=/strike",
            }, "\n"),
            text
        )
    end)

    it("casts on another target (castSpell target index 1) as other_target=1, never on the current one", function()
        local function at(target)
            return { action = { castSpell = { spellId = { spellId = 100 }, target = target } } }
        end
        local text, omitted = apl.translate({
            priorityList = {
                at({ index = 1, type = "Target" }), -- wowsims's second target (Bane of Havoc): aura audit C7
                at({ type = "Target" }), -- index 0: the encounter's first target, read as the current one
                { action = { changeTarget = { newTarget = { type = "NextTarget" } } } }, -- never a current-target line
            },
        }, ctx())
        -- ctx()'s recipe gives strike focus tier 1; rule 21 (option D): wowsims's second target is any other one
        assert.are.equal("actions=strike,other_target=1,focus=1\nactions+=/strike,focus=1", text)
        assert.are.same(
            { "default #3: changeTarget NextTarget: no on-all-targets read of a cast before it in this list" },
            omitted
        )
    end)

    it("omits a line whose recipe `condition` is false (owner deviation R69)", function()
        local text, omitted = apl.translate({
            priorityList = {
                { action = { cancelAura = { auraId = { spellId = 910 } } } },
                cast(100),
            },
        }, ctx({ condition = { cancel_buff = false } }))
        assert.are.equal("actions=strike", text)
        assert.are.same({ "default #1: the recipe's condition is false" }, omitted)
    end)

    it("reads percents 0-100, Go durations in seconds, a Target's aura as a debuff, an item list", function()
        local text = apl.translate({
            priorityList = {
                cast(100, cmp("OpGt", { currentManaPercent = {} }, const("10%"))),
                cast(100, cmp("OpLt", { remainingTime = {} }, const("2m"))),
                cast(100, cmp("OpLt", { gcdTimeToReady = {} }, const("1m30.5s"))),
                cast(100, {
                    auraIsActive = { sourceUnit = { type = "Target" }, auraId = { spellId = 400 } },
                }),
                { action = { castSpell = { spellId = { itemId = 557 } } } },
            },
        }, ctx({}))
        assert.are.equal(
            table.concat({
                "actions=strike,if=mana.pct_lo>10",
                "actions+=/strike,if=fight_remains<120",
                "actions+=/strike,if=gcd.remains<90.5",
                "actions+=/strike,if=(!action.dot.known|debuff.dot.up)",
                "actions+=/stone,use_off_gcd=1",
            }, "\n"),
            text
        )
    end)

    it("reads a percent constant as N only against a percent read, N/100 in math or against anything else", function()
        local at = { variableRef = { name = "Execute at" } }
        local function math(op, lhs, rhs)
            return { math = { op = op, lhs = lhs, rhs = rhs } }
        end
        local text, omitted = apl.translate({
            valueVariables = {
                { name = "Execute at", value = const("35%") },
                { name = "Mana", value = math("OpAdd", { currentManaPercent = {} }, const("1")) },
            },
            priorityList = {
                cast(100, cmp("OpLe", const("20%"), { currentManaPercent = {} })), -- either side
                cast(100, cmp("OpLt", { currentManaPercent = {} }, at)), -- a variable, still the direct operand
                -- wowsims's Demonology "In execute": the fight's elapsed plus remaining time scaled by the fraction
                cast(
                    100,
                    cmp(
                        "OpLe",
                        math(
                            "OpSub",
                            { remainingTime = {} },
                            math("OpMul", math("OpAdd", { currentTime = {} }, { remainingTime = {} }), at)
                        ),
                        const("0")
                    )
                ),
                cast(100, cmp("OpGt", { currentManaPercent = {} }, math("OpAdd", const("10%"), const("5")))),
                cast(100, cmp("OpLt", { currentRage = {} }, const("50%"))), -- not a percent read
                -- a percent read inside math or min / max: its scale (0-100 here, 0-1 in wowsims) leaks, unsupported
                cast(100, cmp("OpLt", math("OpSub", { currentManaPercent = {} }, const("10%")), const("20%"))),
                cast(100, cmp("OpLt", math("OpMul", const("2"), at), { variableRef = { name = "Mana" } })),
                cast(100, cmp("OpLt", { min = { vals = { { currentManaPercent = {} }, const("5") } } }, const("20%"))),
            },
        }, ctx({}))
        assert.are.equal(
            table.concat({
                "actions=strike,if=20<=mana.pct_lo",
                "actions+=/strike,if=mana.pct_lo<35",
                "actions+=/strike,if=(fight_remains-((time+fight_remains)*0.35))<=0",
                -- TR-A (L2234): the math against the percent read is wowsims's 0-1, written times 100 on its side
                "actions+=/strike,if=mana.pct_lo>((0.1+5)*100)",
                "actions+=/strike,if=rage.lo<0.5",
            }, "\n"),
            text
        )
        assert.are.same({
            "default #6: a percent read in math",
            "default #7: a percent read in math",
            "default #8: a percent read in min",
        }, omitted)
    end)

    it(
        "writes min / max over the terms wowsims keeps: an unlearned term dropped at run time, nil when all are",
        function()
            local function MIN(...)
                return { min = { vals = { ... } } }
            end
            local function MAX(...)
                return { max = { vals = { ... } } }
            end
            local dot = { dotRemainingTime = { spellId = { spellId = 400 } } }
            local hit = { spellTimeToReady = { spellId = { spellId = 200 } } }
            local gone = { auraRemainingTime = { auraId = { spellId = 12345 } } } -- nothing maps it: nil (rule 12)
            local text, omitted = apl.translate({
                priorityList = {
                    cast(100, cmp("OpLt", MIN(dot, hit), const("3"))), -- two terms, each may be nil
                    cast(100, cmp("OpGt", MAX({ currentRage = {} }, dot, const("5")), const("4"))), -- three, one never nil
                    cast(100, cmp("OpLt", MIN({ currentRage = {} }, gone), const("5"))), -- a dropped term
                    cast(100, cmp("OpLt", MIN(gone, {}), const("5"))), -- all dropped: nil, so the line is unconditional
                },
            }, ctx({}))
            assert.are.equal(
                table.concat({
                    "actions=strike,if=(!(action.dot.known|action.big_hit.known)|min((action.dot.known&debuff.dot.remains),(action.big_hit.known&cooldown.big_hit.remains))<3)",
                    "actions+=/strike,if=max(rage.lo,(action.dot.known&debuff.dot.remains),5)>4",
                    "actions+=/strike,if=rage.lo<5",
                    "actions+=/strike",
                }, "\n"),
                text
            )
            assert.are.same({
                "default #3: dropped the unresolved aura 12345 (its branch only)",
                "default #4: dropped the unresolved aura 12345 (its branch only)",
            }, omitted)
        end
    )

    it(
        "guards a read so an unknown ability drops its term: true in an and, false in an or, flipped by a not",
        function()
            local rage = cmp("OpGt", { currentRage = {} }, const("10"))
            local text = apl.translate({
                priorityList = {
                    cast(100, { ["or"] = { vals = { ready, rage } } }),
                    cast(100, { ["and"] = { vals = { ready, rage, {} } } }),
                    cast(100, { ["or"] = { vals = { { ["not"] = { val = ready } }, rage } } }),
                    cast(100, { ["not"] = { val = { ["or"] = { vals = { up, {}, rage } } } } }),
                    cast(100, { ["and"] = { vals = { { ["not"] = { val = ready } }, rage } } }),
                    -- a group whose every term reads an unlearned ability is nil as a whole, and dropped
                    cast(100, { ["and"] = { vals = { { ["or"] = { vals = { ready, up } } }, rage } } }),
                    cast(100, { ["or"] = { vals = { { ["and"] = { vals = { ready, up } } }, rage } } }),
                    -- a group whose terms all read one ability: that ability's guard, its test once
                    cast(100, AND(OR(ready, ready), rage)),
                },
            }, ctx({}))
            assert.are.equal(
                table.concat({
                    "actions=strike,if=((action.big_hit.known&cooldown.big_hit.ready)|rage.lo>10)",
                    "actions+=/strike,if=((!action.big_hit.known|cooldown.big_hit.ready)&rage.lo>10)",
                    "actions+=/strike,if=((action.big_hit.known&!cooldown.big_hit.ready)|rage.lo>10)",
                    "actions+=/strike,if=!((action.dot.known&buff.dot.up)|rage.lo>10)",
                    "actions+=/strike,if=((!action.big_hit.known|!cooldown.big_hit.ready)&rage.lo>10)",
                    "actions+=/strike,if=((!(action.big_hit.known|action.dot.known)|((action.big_hit.known&cooldown.big_hit.ready)|(action.dot.known&buff.dot.up)))&rage.lo>10)",
                    "actions+=/strike,if=(((action.big_hit.known|action.dot.known)&((!action.big_hit.known|cooldown.big_hit.ready)&(!action.dot.known|buff.dot.up)))|rage.lo>10)",
                    "actions+=/strike,if=((!action.big_hit.known|cooldown.big_hit.ready)&rage.lo>10)", -- `A|A` is A
                }, "\n"),
                text
            )
        end
    )

    -- The truth table, every row: each tree under every (A known, B known, ready, up, execute) against wowsims's
    -- evaluation (sim/core/apl_values_operators.go): a read of an unknown ability is nil; and/or drop nil children
    -- and are nil when all are; not of nil is nil; a nil condition is true (apl_action.go).
    it("evaluates as wowsims does for every learned/unlearned combination (the truth table)", function()
        local function wowsims(n, w)
            local k, v = next(n)
            if k == "spellIsReady" then
                if w.kA then
                    return w.ready
                end
                return nil
            elseif k == "auraIsActive" then
                if w.kB then
                    return w.up
                end
                return nil
            elseif k == "isExecutePhase" then
                return w.E
            elseif k == "const" then
                return v.val == "true"
            elseif k == "not" then
                local x = wowsims(v.val, w)
                if x == nil then
                    return nil
                end
                return not x
            end
            local out
            for _, x in ipairs(v.vals) do
                local r = wowsims(x, w)
                if r ~= nil then
                    if out == nil then
                        out = r
                    elseif k == "and" then
                        out = out and r
                    else
                        out = out or r
                    end
                end
            end
            return out
        end
        local function ours(text, w)
            local cond = text:match(",if=(.*)$")
            if not cond then
                return true
            end
            local V = {
                ["action.big_hit.known"] = w.kA,
                ["action.dot.known"] = w.kB,
                ["cooldown.big_hit.ready"] = w.ready,
                ["buff.dot.up"] = w.up,
                execute_phase = w.E,
            }
            local lua = cond:gsub("[%a_][%w_.]*", function(x)
                return ("V[%q]"):format(x)
            end)
                :gsub("&", " and ")
                :gsub("|", " or ")
                :gsub("!", " not ")
            local f = assert(loadstring("local V = ...; return " .. lua))
            return f(V)
        end
        for i, tree in ipairs(trees) do
            local text = apl.translate({ priorityList = { cast(300, tree) } }, ctx({ executePhase = "execute_phase" }))
            for bits = 0, 31 do
                local w = {}
                for j, name in ipairs({ "kA", "kB", "ready", "up", "E" }) do
                    w[name] = math.floor(bits / 2 ^ (j - 1)) % 2 == 1
                end
                local want = wowsims(tree, w)
                if want == nil then
                    want = true
                end
                assert.are.equal(want, ours(text, w), ("tree %d, %s, row %d"):format(i, text, bits))
            end
        end
    end)

    -- The invariant between rule 6 and tools/check_pack_levels.lua: every line the translator writes passes the
    -- leveling check, over nested guards (a guarded term holding another ability's guard), guards under a not,
    -- group guards and groups whose terms read one ability, and the Feral and Rogue shapes from the wowsims lanes.
    it("writes only lines the leveling check accepts", function()
        local levels = assert(loadfile("tools/check_pack_levels.lua"))()
        local function cost(id)
            return { spellCurrentCost = { spellId = { spellId = id } } }
        end
        local function calc(op, l, r)
            return { math = { op = op, lhs = l, rhs = r } }
        end
        local function known(id)
            return { auraIsKnown = { auraId = { spellId = id } } }
        end
        local energy, cp = { currentEnergy = {} }, { currentComboPoints = {} }
        local remains = { dotRemainingTime = { spellId = { spellId = 400 } } }
        -- Feral's pooling test: energy after A's cost, against B's (two abilities' reads in one comparison)
        local pool = cmp("OpLt", calc("OpAdd", calc("OpSub", energy, cost(200)), const("10")), cost(400))
        local refresh = AND(cmp("OpGe", cp, const("5")), up, cmp("OpLe", remains, const("2s")), pool)
        local spend = OR(
            AND(
                cmp("OpLt", cp, const("5")),
                OR(
                    NOT(cmp("OpLe", remains, const("2s"))),
                    AND(cmp("OpGt", energy, calc("OpAdd", cost(400), cost(100))), NOT(up))
                )
            ),
            cmp("OpGe", energy, const("75"))
        )
        local corpus = {
            pool,
            NOT(pool),
            refresh,
            AND(NOT(OR(refresh, AND(ready, pool))), cmp("OpGe", energy, cost(200))),
            AND(
                OR(NOT(AND(NOT(up), ready)), cmp("OpLt", remains, const("1s"))),
                OR(ready, up, ready),
                NOT(OR(up, up, up))
            ),
            NOT(AND(OR(ready, up), OR(ready, pool), NOT(OR(up, NOT(pool))))),
            spend,
            NOT(spend),
            OR(AND(ready, OR(ready, AND(up, ready))), E),
            -- known tests or-ed inside an and (auraIsKnown of two abilities, of two talents): a condition, not a guard
            AND(OR(known(200), known(400)), E),
            AND(OR(known(900), known(950)), E),
            OR(AND(OR(known(200), known(400)), ready), E),
            OR(AND(known(200), up), E),
            AND(OR(known(400), known(400)), ready),
        }
        for _, t in ipairs(trees) do
            corpus[#corpus + 1] = t
        end
        local function isAbility(k)
            return k == "strike" or k == "big_hit" or k == "roar" or k == "dot"
        end
        for i, tree in ipairs(corpus) do
            local text = apl.translate({ priorityList = { cast(300, tree) } }, ctx({ executePhase = "execute_phase" }))
            local cond = text:match(",if=(.*)$")
            assert.are.same(
                {},
                cond and levels.unguarded(cond, "roar", isAbility) or {},
                ("tree %d: %s"):format(i, text)
            )
        end
    end)

    it(
        "puts a recipe's required talent before each entry it names, in every list, and refuses an unknown one",
        function()
            local levels = assert(loadfile("tools/check_pack_levels.lua"))()
            local rage = cmp("OpGt", { currentRage = {} }, const("10"))
            local rotation = {
                prepullActions = { { action = cast(200).action, doAtValue = const("-1s") } },
                priorityList = {
                    cast(100, OR(ready, rage)),
                    cast(200),
                    cast(100, AND(ready, rage)),
                    cast(300, rage),
                    { action = { groupReference = { groupName = "Big" } } },
                },
                groups = { { name = "Big", actions = { cast(200, NOT(up)) } } },
            }
            local text =
                apl.translate(rotation, ctx({ requires = { strike = "furious", big_hit = "cuts", big = "cuts" } }))
            assert.are.equal(
                table.concat({
                    "actions.precombat=big_hit,if=talent.cuts.enabled",
                    "actions=strike,if=talent.furious.enabled&((action.big_hit.known&cooldown.big_hit.ready)|rage.lo>10)",
                    "actions+=/big_hit,if=talent.cuts.enabled",
                    "actions+=/strike,if=talent.furious.enabled&((!action.big_hit.known|cooldown.big_hit.ready)&rage.lo>10)",
                    "actions+=/roar,use_off_gcd=1,if=rage.lo>10",
                    "actions+=/call_action_list,name=big,if=talent.cuts.enabled",
                    "actions.big=big_hit,if=talent.cuts.enabled&(!action.dot.known|!buff.dot.up)",
                }, "\n"),
                text
            )
            local function isAbility(k)
                return k == "strike" or k == "big_hit" or k == "roar" or k == "dot"
            end
            for line in text:gmatch("[^\n]+") do
                local self, cond = line:match("=/?([%w_]+).-,if=(.*)$")
                assert.are.same({}, levels.unguarded(cond, self, isAbility), line)
            end
            assert.has_error(function()
                apl.translate({ priorityList = { cast(100) } }, ctx({ requires = { strike = "nope" } }))
            end, "requires: nope is not a talent key")
        end
    )

    it(
        "rule 15's maintenance: the cast lines take the setting, the aura's other required reads read 'up or disabled'",
        function()
            local tgt = { type = "CurrentTarget" }
            local on = { auraIsActive = { sourceUnit = tgt, auraId = { spellId = 400 } } }
            local rem =
                cmp("OpGt", { auraRemainingTime = { sourceUnit = tgt, auraId = { spellId = 400 } } }, const("2s"))
            local rage = cmp("OpGt", { currentRage = {} }, const("10"))
            local r = {
                maintenance = { dot = "keep_dot" },
                leveling = {
                    "dot,if=!action.big_hit.known",
                    "strike,if=rage.lo>10&debuff.dot.up",
                    -- under a negation: another line's copied condition (Guardian's Lacerate lines repeat Berserk's)
                    "strike,if=!(cooldown.big_hit.ready&debuff.dot.up)",
                    -- the documented limit: any negated group reads as if the debuff were up (setting off: !(rage>10))
                    "big_hit,if=!(debuff.dot.up&rage.lo>10)",
                },
            }
            local text, _, _, header = apl.translate({
                priorityList = {
                    cast(100, on),
                    cast(200, AND(on, rage)),
                    cast(200, NOT(on)), -- the aura's absence on another line: not a requirement, unchanged
                    cast(100, rem),
                    cast(400, NOT(on)), -- the cast line: the setting, not the rewrite
                    cast(400, OR(rage, rem)),
                    cast(400),
                },
            }, ctx(r))
            assert.are.equal(
                table.concat({
                    "actions=strike,if=(!action.dot.known|debuff.dot.up|!settings.keep_dot)",
                    "actions+=/big_hit,if=((!action.dot.known|debuff.dot.up|!settings.keep_dot)&rage.lo>10)",
                    "actions+=/big_hit,if=(!action.dot.known|!debuff.dot.up)",
                    "actions+=/strike,if=(!action.dot.known|debuff.dot.remains>2|!settings.keep_dot)",
                    "actions+=/dot,if=settings.keep_dot&!debuff.dot.up",
                    "actions+=/dot,if=settings.keep_dot&(rage.lo>10|debuff.dot.remains>2)",
                    "actions+=/dot,if=settings.keep_dot",
                    "actions+=/dot,if=settings.keep_dot&!action.big_hit.known",
                    "actions+=/strike,if=rage.lo>10&(debuff.dot.up|!settings.keep_dot)",
                    "actions+=/strike,if=!(cooldown.big_hit.ready&(debuff.dot.up|!settings.keep_dot))",
                    "actions+=/big_hit,if=!((debuff.dot.up|!settings.keep_dot)&rage.lo>10)",
                }, "\n"),
                text
            )
            assert.are.same(
                { "# Setting keep_dot (maintenance debuff: dot), default off in game, on in the harness." },
                header
            )
            assert.has_error(function()
                apl.translate({ priorityList = { cast(100) } }, ctx({ maintenance = { big_hit = "x" } }))
            end, "maintenance: big_hit matched no line")
        end
    )

    it("rule 16's select: an option-selected cast is one line a candidate, its values read the setting", function()
        local r = {
            select = {
                castAssigned = {
                    setting = "pick",
                    option = "pickOption",
                    zero = "One",
                    candidates = { One = "dot", Two = "big_hit", Off = false },
                    active = "assignedIsActive",
                    is = "isAssigned",
                },
            },
        }
        local player = { warrior = { options = { classOptions = { pickOption = "Two" } } } }
        local isActive = { assignedIsActive = {} }
        local rage = cmp("OpGt", { currentRage = {} }, const("10"))
        local text, _, _, header = apl.translate({
            priorityList = {
                { action = { castAssigned = {}, condition = NOT(isActive) } },
                cast(100, AND(isActive, rage)),
                cast(100, { isAssigned = { pickType = "Off" } }),
                { action = { castAssigned = {} } },
            },
        }, ctx(r, player))
        -- wowsims's IsActive with no spell (the none candidate) is false: no term for it; an unlearned candidate's term
        -- reads false behind its known test (the line's own candidate needs none), which tools/check_pack_levels.lua takes
        local one, two = "(settings.pick='one'&debuff.dot.up)", "(settings.pick='two'&debuff.big_hit.up)"
        local gOne = "(action.dot.known&settings.pick='one'&debuff.dot.up)"
        local gTwo = "(action.big_hit.known&settings.pick='two'&debuff.big_hit.up)"
        local lines = {
            "actions=dot,if=settings.pick='one'&(!(" .. one .. "|" .. gTwo .. "))",
            "actions+=/big_hit,if=settings.pick='two'&(!(" .. gOne .. "|" .. two .. "))",
            "actions+=/strike,if=((" .. gOne .. "|" .. gTwo .. ")&rage.lo>10)",
        }
        local isAbility = function(k)
            return k == "dot" or k == "big_hit" or k == "strike"
        end
        local levels = assert(loadfile("tools/check_pack_levels.lua"))()
        for _, line in ipairs(lines) do
            local self, cond = line:match("^actions[^=]*=/?([%w_]+),if=(.*)$")
            assert.are.same({}, levels.unguarded(cond, self, isAbility), line)
        end
        assert.are.equal(
            table.concat({
                lines[1],
                lines[2],
                lines[3],
                "actions+=/strike,if=settings.pick='off'",
                "actions+=/dot,if=settings.pick='one'",
                "actions+=/big_hit,if=settings.pick='two'",
            }, "\n"),
            text
        )
        assert.are.same({
            "# Setting pick (choice of pickOption: off, one, two), default two in game and in the harness.",
        }, header)
        -- no field is the option's zero value (protojson omits it); an unknown candidate is unsupported (rule 2)
        local zeroText, omitted = apl.translate({
            priorityList = {
                { action = { castAssigned = {} } },
                cast(100, { isAssigned = {} }),
                cast(100, { isAssigned = { pickType = "Three" } }),
            },
        }, ctx(r, player))
        assert.are.equal(
            "actions=dot,if=settings.pick='one'\nactions+=/big_hit,if=settings.pick='two'\nactions+=/strike,if=settings.pick='one'",
            zeroText
        )
        assert.are.same({ "default #3: isAssigned of Three" }, omitted)
        assert.has_error(function()
            apl.translate({ priorityList = { cast(100) } }, ctx(r, player))
        end, "select: castAssigned is not in the APL")
        -- a build without the option holds its zero value (re-pin: 4 of 5 warlock builds omit curseOptions)
        local _, _, _, zeroHeader = apl.translate(
            { priorityList = { { action = { castAssigned = {} } } } },
            ctx(r, {
                warrior = { options = {} },
            })
        )
        assert.are.same({
            "# Setting pick (choice of pickOption: off, one, two), default one in game and in the harness.",
        }, zeroHeader)
        r.select.castAssigned.zero = nil
        assert.has_error(function()
            ctx(r, player)
        end, "select: castAssigned declares no zero candidate")
    end)

    it("rule 17's multidot: the DoT's cast on the current target while its DoT has at most maxOverlap left", function()
        local function multidot(id, overlap, cond)
            local m = { spellId = { spellId = id, rank = 5 }, maxDots = 3, maxOverlap = overlap and const(overlap) }
            return { action = { multidot = m, condition = cond } }
        end
        local text, omitted, _, header = apl.translate({
            priorityList = {
                multidot(400, "0ms"),
                multidot(400, "2s", cmp("OpGt", { currentRage = {} }, const("10"))),
                multidot(400), -- no maxOverlap (protojson's zero value): 0
                multidot(999, "0ms"), -- an unmapped DoT: the whole entry (rule 2)
                -- an empty maxOverlap (upstream's `max_overlap=none`, Balance at a342c253e6, `"maxOverlap": {}`) is
                -- absent too: 0, not an unresolved read that drops the term (re-pin readiness 1.4)
                { action = { multidot = { spellId = { spellId = 400 }, maxDots = 3, maxOverlap = {} } } },
            },
        }, ctx({}))
        assert.are.equal(
            table.concat({
                "actions=dot,cycle_targets=1,max_cycle_targets=3,if=debuff.dot.remains<=0",
                "actions+=/dot,cycle_targets=1,max_cycle_targets=3,if=(rage.lo>10&debuff.dot.remains<=2)",
                "actions+=/dot,cycle_targets=1,max_cycle_targets=3,if=debuff.dot.remains<=0",
                "actions+=/dot,cycle_targets=1,max_cycle_targets=3,if=debuff.dot.remains<=0",
            }, "\n"),
            text
        )
        assert.are.same({ "default #4: spell 999" }, omitted)
        local dev = "multidot keeps the DoT on the first 3 targets in wowsims; here on up to 3, the current one first,"
            .. " with Recommend Target Swaps on."
        assert.are.same({
            "# Deviation: default #1: " .. dev,
            "# Deviation: default #2: " .. dev,
            "# Deviation: default #3: " .. dev,
            "# Deviation: default #5: " .. dev,
        }, header)
    end)

    it("adds a required talent only once: not when the condition already has it as an & term", function()
        local rage = cmp("OpGt", { currentRage = {} }, const("10"))
        local known = { auraIsKnown = { auraId = { spellId = 900 } } } -- the talent furious's spell
        local text = apl.translate({
            priorityList = { cast(100, AND(rage, OR(known, known))), cast(100, known), cast(100, OR(rage, known)) },
        }, ctx({ requires = { strike = "furious" } }))
        assert.are.equal(
            table.concat({
                "actions=strike,if=(rage.lo>10&talent.furious.enabled)",
                "actions+=/strike,if=talent.furious.enabled",
                "actions+=/strike,if=talent.furious.enabled&(rage.lo>10|talent.furious.enabled)",
            }, "\n"),
            text
        )
    end)

    it("appends a recipe's guard to each line of its action, in every list, after a required talent", function()
        local rage = cmp("OpGt", { currentRage = {} }, const("10"))
        local text = apl.translate({
            prepullActions = { { action = cast(200).action, doAtValue = const("-1s") } },
            priorityList = { cast(200, OR(rage, ready)), cast(100), cast(200, rage) },
        }, ctx({ requires = { big_hit = "cuts" }, guard = { big_hit = "buff.fury.remains>1|rage.lo>50" } }))
        assert.are.equal(
            table.concat({
                "actions.precombat=big_hit,if=talent.cuts.enabled&(buff.fury.remains>1|rage.lo>50)",
                "actions=big_hit,if=(talent.cuts.enabled&(rage.lo>10|cooldown.big_hit.ready))&(buff.fury.remains>1|rage.lo>50)",
                "actions+=/strike",
                "actions+=/big_hit,if=talent.cuts.enabled&rage.lo>10&(buff.fury.remains>1|rage.lo>50)",
            }, "\n"),
            text
        )
    end)

    it(
        "replaces each line's condition of a recipe's condition action, before its guard, and refuses an unused one",
        function()
            local rage = cmp("OpGt", { currentRage = {} }, const("10"))
            local text = apl.translate(
                { priorityList = { cast(200, OR(rage, ready)), cast(100, rage), cast(200) } },
                ctx({ condition = { big_hit = "rage.lo>40" }, guard = { big_hit = "buff.fury.up" } })
            )
            assert.are.equal(
                table.concat({
                    "actions=big_hit,if=rage.lo>40&buff.fury.up",
                    "actions+=/strike,if=rage.lo>10",
                    "actions+=/big_hit,if=rage.lo>40&buff.fury.up",
                }, "\n"),
                text
            )
            assert.has_error(function()
                apl.translate({ priorityList = { cast(100) } }, ctx({ condition = { big_hit = "rage.lo>40" } }))
            end, "condition: no big_hit cast line")
        end
    )

    -- L11: the recipe's condition replaces the APL's even where the APL's folds false (it was "never", then a
    -- spurious "condition: no <key> cast line" error)
    it("replaces an APL condition that folds false with the recipe's condition", function()
        local never = AND(ready, const("false"))
        local text, omitted = apl.translate(
            { priorityList = { cast(200, never), cast(100, never) } },
            ctx({ condition = { big_hit = "rage.lo>40" } })
        )
        assert.are.equal("actions=big_hit,if=rage.lo>40", text)
        assert.are.same({ "default #2: never" }, omitted)
    end)

    it("takes the character's ability set: a shared racial is mapped and off the GCD", function()
        local set = require("Forever.helpers.engine").abilitySet("WARRIOR")
        set.sharedSettings, set.kicks = nil, nil -- rules 25 and 28's shared lines: their own tests
        local c = apl.context(set, {})
        for id, key in pairs({
            [20572] = "blood_fury",
            [20554] = "berserking",
            [1259813] = "eureka",
            [1259799] = "elunes_light",
        }) do
            local text = apl.translate({ priorityList = { cast(id) } }, c)
            assert.are.equal("actions=" .. key .. ",use_off_gcd=1", text)
        end
        assert.are.equal("demonic_rune", c.itemKey[12662])
    end)

    it(
        "reads unitDistance against a whole number as the target's within/outside, OpEq omitted, else dropped",
        function()
            local d = { unitDistance = { sourceUnit = { type = "Self" } } }
            local text, omitted = apl.translate({
                priorityList = {
                    cast(100, cmp("OpLe", d, { variableRef = { name = "Melee range" } })),
                    cast(200, cmp("OpGt", d, const("8"))),
                    cast(300, cmp("OpGe", const("11.00"), d)), -- N >= d: within
                    cast(400, cmp("OpEq", d, const("5"))),
                    cast(400, cmp("OpLe", d, const("5.5"))), -- a non-integer: a movement term (rule 18), dropped
                },
                valueVariables = { { name = "Melee range", value = const("5.00") } },
            }, ctx())
            assert.are.equal(
                table.concat({
                    "actions=strike,focus=1,if=target.within5",
                    "actions+=/big_hit,if=target.outside8",
                    "actions+=/roar,use_off_gcd=1,if=target.within11",
                    "actions+=/dot",
                }, "\n"),
                text
            )
            assert.are.same({ "default #4: unitDistance OpEq 5" }, omitted)
        end
    )

    it("drops a call to a group whose entries were all omitted", function()
        local text, omitted = apl.translate({
            priorityList = { { action = { groupReference = { groupName = "Gone" } } }, cast(100) },
            groups = { { name = "Gone", actions = { cast(999) } } },
        }, ctx())
        assert.are.equal("actions=strike,focus=1", text)
        assert.are.same({ "gone #1: spell 999", "default: empty group gone" }, omitted)
    end)

    it("drops only the branch of a read nothing resolves, as wowsims's nil node, and lists its ID", function()
        local lost = { auraIsActive = { auraId = { spellId = 12345 } } } -- no aura, ability or map owns it
        local rage = cmp("OpGt", { currentRage = {} }, const("10"))
        local text, omitted = apl.translate({
            priorityList = {
                cast(100, AND(lost, rage)),
                cast(100, OR(lost, rage)),
                cast(100, NOT(lost)),
                cast(100, AND(NOT(lost), OR(rage, lost), E)),
                cast(100, cmp("OpLt", { spellTimeToReady = { spellId = { spellId = 999 } } }, const("1s"))),
                cast(100, AND({ spellIsReady = { spellId = { itemId = 777 } } }, rage)),
                cast(100, AND({ spellIsKnown = { spellId = { spellId = 999 } } }, rage)), -- wowsims's constant false
                cast(100, { dotIsActive = { spellId = { spellId = 12346 } } }),
                cast(999, rage), -- the action itself: the whole entry
            },
        }, ctx({ executePhase = "execute_phase" }))
        assert.are.equal(
            table.concat({
                "actions=strike,if=rage.lo>10",
                "actions+=/strike,if=rage.lo>10",
                "actions+=/strike",
                "actions+=/strike,if=(rage.lo>10&execute_phase)",
                "actions+=/strike",
                "actions+=/strike,if=rage.lo>10",
                "actions+=/strike",
            }, "\n"),
            text
        )
        assert.are.same({
            "default #1: dropped the unresolved aura 12345 (its branch only)",
            "default #2: dropped the unresolved aura 12345 (its branch only)",
            "default #3: dropped the unresolved aura 12345 (its branch only)",
            "default #4: dropped the unresolved aura 12345 (its branch only)",
            "default #5: dropped the unresolved spell 999 (its branch only)",
            "default #6: dropped the unresolved item 777 (its branch only)",
            "default #7: never",
            "default #8: dropped the unresolved aura 12346 (its branch only)",
            "default #9: spell 999",
        }, omitted)
    end)

    -- A log in the exporter's shape: two autocast cooldowns (one twice), an unmapped one, a pet's, and instant and cast
    -- stat-buff casts.
    local LOG = table.concat({
        "# wowsims 0123 test seed 1 10 s target 63",
        "[-1.00] [Tester (#1)] Casting {ItemID: 555} (Cost = 0.000, Cast Time = 0s, GCD = 0s, Effective Time = 0s)",
        "[-1.00] [Tester (#1)] Completed cast {ItemID: 555}",
        '[-1.00] [Tester (#1)] Gained {"Strength": 50.000,} from {ItemID: 555}.',
        "[0.00] [Tester (#1)] Casting {SpellID: 300} (Cost = 0.000, Cast Time = 0s, GCD = 0s, Effective Time = 0s)",
        "[0.00] [Tester (#1)] Completed cast {SpellID: 300}",
        '[0.00] [Tester (#1)] Gained {"AttackPower": 100.000,} from {SpellID: 300}.',
        "[0.00] [Tester (#1)] Major cooldown used: {SpellID: 300}",
        "[0.00] [Tester (#1)] Major cooldown used: {ItemID: 777}",
        "[1.00] [Tester (#1) - Wolf] Major cooldown used: {SpellID: 200}",
        "[2.00] [Tester (#1)] Major cooldown used: {SpellID: 400}",
        "[3.00] [Tester (#1)] Major cooldown used: {SpellID: 300}",
        "[4.00] [Tester (#1)] Casting {ItemID: 556} (Cost = 0.000, Cast Time = 1.5s, GCD = 1.5s, Effective Time = 1.5s)",
        "[5.50] [Tester (#1)] Completed cast {ItemID: 556}",
        '[5.50] [Tester (#1)] Gained {"AttackPower": 80.000,} from {ItemID: 556}.',
        "[6.00] [Tester (#1)] Casting {SpellID: 100} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
        "[6.00] [Tester (#1)] Completed cast {SpellID: 100}",
        '[6.00] [Tester (#1)] Gained {"AttackPower": 80.000,} from {SpellID: 100}.',
        -- instant but on the GCD (Effective Time 1.5s): wowsims's EffectiveTime() is not 0, no stat-buff cooldown
        "[7.00] [Tester (#1)] Casting {SpellID: 500} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
        "[7.00] [Tester (#1)] Completed cast {SpellID: 500}",
        '[7.00] [Tester (#1)] Gained {"Strength": 80.000,} from {SpellID: 500}.',
        -- off the GCD, but the APL casts it (castFriendlySpell): out of wowsims's automatic set
        "[8.00] [Tester (#1)] Casting {SpellID: 600} (Cost = 0.000, Cast Time = 0s, GCD = 0s, Effective Time = 0s)",
        "[8.00] [Tester (#1)] Completed cast {SpellID: 600}",
        '[8.00] [Tester (#1)] Gained {"Strength": 80.000,} from {SpellID: 600}.',
        -- another ID of strike, which the APL casts itself under 100
        "[9.00] [Tester (#1)] Major cooldown used: {SpellID: 101}",
    }, "\n")

    it("writes a strictSequence as its members' lines, each after the one before it is cast (rule 14)", function()
        local levels = assert(loadfile("tools/check_pack_levels.lua"))()
        local function member(id, cond)
            return { castSpell = { spellId = { spellId = id } }, condition = cond }
        end
        local text, omitted = apl.translate({
            priorityList = {
                {
                    action = {
                        condition = AND({ spellIsReady = { spellId = { spellId = 300 } } }, ready),
                        strictSequence = { actions = { member(300), member(100, up), member(400) } },
                    },
                },
                { action = { strictSequence = { actions = { member(300), { wait = {} } } } } },
            },
        }, ctx())
        local BIG = "(!action.big_hit.known|cooldown.big_hit.ready)"
        -- the sequence's condition, all reads guarded
        local GO = "(!(action.roar.known|action.big_hit.known)|((!action.roar.known|cooldown.roar.ready)&"
            .. BIG
            .. "))"
        local AT_STRIKE = "((action.roar.known&prev.1.roar)|(!action.roar.known&" .. GO .. "))"
        local lines = {
            -- L2320: an off-GCD first member waits for the GCD to come within wowsims's spell queue window
            "actions=roar,use_off_gcd=1,if=gcd.remains<=0.4&" .. GO,
            -- a later member: the condition without roar's readiness (false once roar is cast), then its own
            "actions+=/strike,focus=1,if=" .. AT_STRIKE .. "&" .. BIG .. "&(!action.dot.known|buff.dot.up)",
            "actions+=/dot,if=((action.strike.known&prev.1.strike)|(!action.strike.known&" .. AT_STRIKE .. "))&" .. BIG,
        }
        assert.are.equal(table.concat(lines, "\n"), text)
        assert.are.same({ "default #2: strictSequence of wait" }, omitted)
        local function isAbility(k)
            return k == "strike" or k == "big_hit" or k == "roar" or k == "dot"
        end
        for _, line in ipairs(lines) do
            local key, cond = line:match("[=/]([%w_]+),.-if=(.*)$")
            assert.are.same({}, levels.unguarded(cond, key, isAbility), line)
        end
    end)

    -- L2301: a positional guard of a strictSequence guards the member that opens it, never the later ones (Fury's
    -- Overpower guard landed on its Overpower cast too, and a per-action guard on every Battle Stance line)
    it("puts a strictSequence's positional guard on its first member's line only (rule 7)", function()
        local function member(id)
            return { castSpell = { spellId = { spellId = id } } }
        end
        local rot = { priorityList = { { action = { strictSequence = { actions = { member(300), member(100) } } } } } }
        local guard = { ["default #1"] = { expect = "strictSequence", cond = "time>1" } }
        for _, sequences in ipairs({ false, true }) do
            local text = apl.translate(rot, ctx({ guard = guard, sequences = sequences or nil }))
            -- a strict_sequence line joins its members with `:`
            local first, later = text:match("roar,[^\n:]*"), text:match("[/:]strike[^\n:]*")
            assert.is_truthy(first and first:find("time>1", 1, true), text)
            assert.is_truthy(later and not later:find("time>1", 1, true), text)
        end
    end)

    -- L2320: wowsims holds a strictSequence while the GCD is more than its spell queue window from ready
    -- (sim/core/apl_actions_sequences.go IsReady, MaxSpellQueueWindow 400 ms). An on-GCD first member already waits for
    -- the GCD here, so only an off-GCD one carries the term, on its own line: a later member's fallback for an
    -- unlearned first member does not.
    it("holds an off-GCD first member for the spell queue window, an on-GCD one as it is (rule 14, L2320)", function()
        local function member(id)
            return { castSpell = { spellId = { spellId = id } } }
        end
        local function seq(a, b)
            return { priorityList = { { action = { condition = up, strictSequence = { actions = { a, b } } } } } }
        end
        local UP = "(!action.dot.known|buff.dot.up)"
        assert.are.equal(
            table.concat({
                "actions=roar,use_off_gcd=1,if=gcd.remains<=0.4&" .. UP,
                "actions+=/strike,focus=1,if=((action.roar.known&prev.1.roar)|(!action.roar.known&"
                    .. UP
                    .. "))&"
                    .. UP,
            }, "\n"),
            (apl.translate(seq(member(300), member(100)), ctx()))
        )
        local on = apl.translate(seq(member(100), member(300)), ctx())
        assert.are.equal("actions=strike,focus=1,if=" .. UP, on:match("^[^\n]*"))
        assert.is_falsy(on:find("gcd.remains", 1, true), on)
    end)

    it("keeps two strictSequences sharing a first member apart: neither's later member opens on the other's", function()
        local function member(id)
            return { castSpell = { spellId = { spellId = id } } }
        end
        local text = apl.translate({
            priorityList = {
                { action = { condition = up, strictSequence = { actions = { member(300), member(100) } } } },
                { action = { condition = NOT(up), strictSequence = { actions = { member(300), member(400) } } } },
            },
        }, ctx())
        local strike = text:match("strike,focus=1,if=([^\n]*)")
        local dot = text:match("/dot,if=([^\n]*)")
        -- after the second sequence's roar (dot not up), the first's strike stays shut: it needs dot up too
        local UP = "(!action.dot.known|buff.dot.up)"
        assert.are.equal("((action.roar.known&prev.1.roar)|(!action.roar.known&" .. UP .. "))&" .. UP, strike)
        local DOWN = dot:match("^%(%(action%.roar%.known&prev%.1%.roar%)|%(!action%.roar%.known&(.*)%)%)&(.*)$")
        assert.is_truthy(DOWN and DOWN:find("!buff.dot.up", 1, true), dot) -- its own sequence's: dot down
    end)

    -- MP-110 scope C: the recipe's `seqSwap` ({ [first member's key] = { member, to, when, first } }) swaps one member of a
    -- strictSequence for another ability while `when` holds (a setting), the first member then cast only when `first`
    -- (default: the swapped-in ability is ready); with `when` false every line is the default's, plus the false terms
    it("swaps a strictSequence's member for another ability under the recipe's seqSwap (rule 14)", function()
        local function member(id)
            return { castSpell = { spellId = { spellId = id } } }
        end
        local rot = { priorityList = { { action = { strictSequence = { actions = { member(300), member(100) } } } } } }
        local AT = "((action.roar.known&prev.1.roar)|(!action.roar.known))"
        assert.are.equal(
            "actions=roar,use_off_gcd=1,if=gcd.remains<=0.4\nactions+=/strike,focus=1,if=" .. AT,
            (apl.translate(rot, ctx()))
        )
        local W = "settings.swap&action.dot.known"
        local text = apl.translate(
            rot,
            ctx({ focus = { strike = 1 }, seqSwap = { roar = { member = 2, to = "dot", when = W } } })
        )
        assert.are.equal(
            table.concat({
                "actions=roar,use_off_gcd=1,if=gcd.remains<=0.4&(!(" .. W .. ")|cooldown.dot.ready)",
                "actions+=/dot,if=(" .. W .. ")&" .. AT,
                "actions+=/strike,focus=1,if=!(" .. W .. ")&" .. AT,
            }, "\n"),
            text
        )
        local first = apl.translate(
            rot,
            ctx({ seqSwap = { roar = { member = 2, to = "dot", when = W, first = "cooldown.dot.ready&!buff.dot.up" } } })
        )
        assert.are.equal(
            "actions=roar,use_off_gcd=1,if=gcd.remains<=0.4&(!(" .. W .. ")|cooldown.dot.ready&!buff.dot.up)",
            first:match("^[^\n]*")
        )
    end)

    -- MP-B (review minor 3): the swapped-in line keeps the sequence's condition (`rest`) as the member's own line does,
    -- and a later member opens after either the member or its swap
    it(
        "keeps the sequence's condition on the swapped-in line and opens a later member after either (seqSwap)",
        function()
            local function member(id)
                return { castSpell = { spellId = { spellId = id } } }
            end
            local rot = {
                priorityList = {
                    {
                        action = {
                            condition = up,
                            strictSequence = { actions = { member(300), member(100), member(400) } },
                        },
                    },
                },
            }
            local W = "settings.swap&action.big_hit.known"
            local text = apl.translate(rot, ctx({ seqSwap = { roar = { member = 2, to = "big_hit", when = W } } }))
            local swapped = text:match("/big_hit,if=%(" .. W:gsub("%p", "%%%0") .. "%)&([^\n]*)")
            local own = text:match("/strike,if=!%(" .. W:gsub("%p", "%%%0") .. "%)&([^\n]*)")
            assert.is_truthy(own and own:find("buff.dot.up", 1, true), text) -- the sequence's condition, on the member
            assert.are.equal(own, swapped)
            local AT = "((action.roar.known&prev.1.roar)|(!action.roar.known&(!action.dot.known|buff.dot.up)))"
            local function after(x)
                return "(action." .. x .. ".known&prev.1." .. x .. ")|(!action." .. x .. ".known&" .. AT .. ")"
            end
            assert.are.equal(
                "((" .. W .. ")&(" .. after("big_hit") .. "))|(!(" .. W .. ")&(" .. after("strike") .. "))",
                text:match("/dot,if=%((.*)%)&%(!action%.dot%.known|buff%.dot%.up%)$")
            )
        end
    )

    it("errors on a seqSwap that matches no sequence or member, or under the recipe's `sequences`", function()
        local function member(id)
            return { castSpell = { spellId = { spellId = id } } }
        end
        local rot = { priorityList = { { action = { strictSequence = { actions = { member(300), member(100) } } } } } }
        local swap = { member = 2, to = "dot", when = "settings.swap" }
        assert.has_error(function()
            apl.translate(rot, ctx({ seqSwap = { strike = swap } }))
        end, "seqSwap: no strictSequence opens with strike")
        assert.has_error(function()
            apl.translate(rot, ctx({ seqSwap = { roar = { member = 3, to = "dot", when = "settings.swap" } } }))
        end, "seqSwap: roar's sequence has no member 3 to swap")
        assert.has_error(function()
            apl.translate(rot, ctx({ sequences = true, seqSwap = { roar = swap } }))
        end, "seqSwap: roar's sequence is a strict_sequence line (recipe `sequences`), not supported")
    end)

    it(
        "reads an aura keyed by an ability's spell ID through the recipe's aura-only map, casts through `map`",
        function()
            local hit = { auraIsActive = { auraId = { spellId = 200 } } } -- wowsims's window aura under big_hit's own ID
            local rot =
                { priorityList = { cast(200, hit), cast(100, { auraIsKnown = { auraId = { spellId = 200 } } }) } }
            -- no aura registered under big_hit: an ability's key is an aura read only where the kit has that aura
            -- (rule 12's nil, its branch dropped); its auraIsKnown stays the ability's known test (rule 4)
            assert.are.equal(
                "actions=big_hit\nactions+=/strike,focus=1,if=action.big_hit.known",
                (apl.translate(rot, ctx({ focus = { strike = 1 } })))
            )
            assert.are.equal( -- the cast is still big_hit; the aura reads stance (registered: known, true)
                "actions=big_hit,if=buff.stance.up\nactions+=/strike,focus=1",
                (apl.translate(rot, ctx({ focus = { strike = 1 }, auras = { [200] = "stance" } })))
            )
        end
    )

    it("opens the Rogue Combat recipe with Blood Fury, then Adrenaline Rush once it is cast (rule 14)", function()
        local f = assert(io.open("src/Hekili_Rogue/APLs/Combat (wowsims.com).simc", "rb"))
        local simc = f:read("*a")
        f:close()
        local bf, ar = simc:match( -- consecutive lines
            "\nactions%+=/blood_fury,use_off_gcd=1,if=([^\n]*)\nactions%+=/adrenaline_rush,if=([^\n]*)\n"
        )
        assert.is_truthy(bf and bf:find("cooldown.adrenaline_rush.ready", 1, true)) -- the sequence's condition
        -- L4: both lines end with the Gnome pooling hold (rule 19); the sequence reads Blood Fury's condition without it
        local hold = bf:match("(&%(!%(action%.eureka%.known.*)$")
        assert.is_truthy(hold and ar:sub(-#hold) == hold)
        bf = bf:sub(1, #bf - #hold)
        -- L2320: the queue-window term is Blood Fury's own (an off-GCD first member); the unlearned fallback lacks it
        local term = "gcd.remains<=0.4&"
        assert.are.equal(term, bf:sub(1, #term))
        bf = bf:sub(#term + 1)
        -- split at the first term's known end (the pin's sequence condition nests `))&` inside bf, re-pin e2842f0a78)
        local at = "((action.blood_fury.known&prev.1.blood_fury)|(!action.blood_fury.known&" .. bf .. "))"
        assert.are.equal(at .. "&", ar:sub(1, #at + 1))
        local rest = ar:sub(#at + 2)
        -- the rest of its sequence's condition: Slice and Dice up and Adrenaline Rush ready, not Blood Fury's readiness
        assert.is_truthy(
            rest:find("buff.slice_and_dice.up", 1, true) and rest:find("cooldown.adrenaline_rush.ready", 1, true)
        )
        assert.is_falsy(rest:find("blood_fury", 1, true))
        -- no longer omitted (the pin's Gnome-gated pooling group omits its own strictSequence of a waitUntil)
        assert.is_falsy(simc:find("# Omitted: default #%d+: strictSequence"))
    end)

    -- L1291 (c): rule 14 has landed; no shipped strict_sequence line carries allow_skip (the review's M2 cost)
    it("emits no strict_sequence line with allow_skip in any shipped pack (L1291 c)", function()
        local pipe, strict = assert(io.popen("ls src/Hekili_*/APLs/*.simc")), 0
        for path in pipe:lines() do
            local f = assert(io.open(path, "rb"))
            for line in f:lines() do
                if line:find("/strict_sequence", 1, true) then
                    strict = strict + 1
                    assert.is_falsy(line:match("^[^:]*allow_skip=1"), path .. ": " .. line)
                end
            end
            f:close()
        end
        pipe:close()
        assert.is_true(strict > 0) -- Arms's lines: the check reads real strict lines
    end)

    it("runs prev.1 through the engine: a member is recommended right after its predecessor's prediction", function()
        local headless = require("Game.harness.headless")
        local ww = require("Forever.helpers.warrior_world")
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        local t = H.ctl.now + 0.2
        assert(headless.cycle(H, t))
        local out = H.Hekili.Engine.Output.Primary
        local function recs(after) -- bloodrage, then battle_shout listed first behind `prev.1.<after>`
            H.Hekili.DB.profile.packs[ww.PACK].lists = {
                default = {
                    { enabled = true, action = "battle_shout", criteria = "prev.1." .. after },
                    { enabled = true, action = "bloodrage" },
                },
            }
            H.Hekili:LoadScripts()
            assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
            t = t + 0.2
            assert(headless.cycle(H, t))
            assert.are.same({}, H.errors)
            return { out.recs[1] and out.recs[1].actionName, out.recs[2] and out.recs[2].actionName }
        end
        assert.are.same({ "bloodrage", "battle_shout" }, recs("bloodrage"))
        assert.are.same({ "bloodrage" }, recs("berserker_stance"))
    end)

    it("groups an | condition before a guard's & term, on cast and automatic lines alike", function()
        local early = OR(cmp("OpGe", { currentTime = {} }, const("5s")), cmp("OpGt", { currentRage = {} }, const("10")))
        local kit = {
            abilities = {
                big_hit = { key = "big_hit", id = 200, gcd = "spell" },
                roar = { key = "roar", id = 300, gcd = "off" },
            },
            auras = {},
        }
        local guard = { big_hit = "rage.lo>50", roar = "rage.lo>50|time>9" }
        local text = apl.translate({
            priorityList = { cast(200, early), { action = { autocastOtherCooldowns = {}, condition = early } } },
        }, apl.context(kit, { guard = guard }, LOG))
        assert.are.equal(
            table.concat({
                "actions=big_hit,if=(time>=5|rage.lo>10)&rage.lo>50",
                "actions+=/roar,use_off_gcd=1,if=(time>=5|rage.lo>10)&(rage.lo>50|time>9)",
                "actions+=/use_items,use_off_gcd=1,if=(time>=5|rage.lo>10)", -- TRK-2
            }, "\n"),
            text
        )
    end)

    it("expands wowsims's automatic cooldowns from the log, in place, under the entry's condition", function()
        local levels = assert(loadfile("tools/check_pack_levels.lua"))()
        local r = { focus = { strike = 1 } }
        local rotation = {
            priorityList = {
                cast(200),
                {
                    action = { autocastOtherCooldowns = {}, condition = cmp("OpGe", { currentTime = {} }, const("5s")) },
                },
                { action = { castAllStatBuffCooldowns = { statType1 = 0, statType2 = 14, statType3 = -1 } } },
                { action = { castAllStatBuffCooldowns = { statType1 = 13, statType2 = -1, statType3 = -1 } } },
                cast(100),
                { action = { castFriendlySpell = { spellId = { spellId = 600 } } } },
            },
        }
        local kit = {
            abilities = {
                strike = { key = "strike", id = 100, copy = { 101 }, gcd = "spell" },
                big_hit = { key = "big_hit", id = 200, gcd = "spell" },
                roar = { key = "roar", id = 300, gcd = "off" },
                shout = { key = "shout", id = 500, gcd = "spell" },
                bless = { key = "bless", id = 600, gcd = "off" },
                dot = { key = "dot", id = 400, gcd = "spell" },
                trinket = { key = "trinket", id = -1, item = 555, gcd = "off" },
                stone = { key = "stone", id = -2, items = { 556, 557 }, gcd = "off" },
            },
            auras = {},
        }
        local text, omitted = apl.translate(rotation, apl.context(kit, r, LOG))
        assert.are.equal(
            table.concat({
                "actions=big_hit",
                "actions+=/roar,use_off_gcd=1,if=time>=5", -- off the GCD: flagged; dot (on it) is not
                "actions+=/dot,if=time>=5",
                "actions+=/use_items,use_off_gcd=1,if=time>=5", -- TRK-2: the autocast entry's worn on-use items
                "actions+=/trinket,use_off_gcd=1",
                "actions+=/strike,focus=1",
            }, "\n"),
            text
        )
        assert.are.same({
            "default #2: autocastOtherCooldowns: unmapped item 777",
            "default #2: autocastOtherCooldowns: spell 101 is strike, which the APL casts itself",
            "default #4: castAllStatBuffCooldowns: none in the log",
            "default #6: castFriendlySpell",
        }, omitted)
        -- the friendly cast is what keeps bless out: without it, the off-GCD instant buff is wowsims's to cast
        table.remove(rotation.priorityList)
        local without = apl.translate(rotation, apl.context(kit, r, LOG))
        assert.are.equal(
            "actions+=/trinket,use_off_gcd=1\nactions+=/bless,use_off_gcd=1",
            without:match("actions%+=/trinket.-use_off_gcd=1\n[^\n]+")
        )
        table.insert(rotation.priorityList, { action = { castFriendlySpell = { spellId = { spellId = 600 } } } })
        -- deterministic, and every line passes the leveling check
        assert.are.equal(text, (apl.translate(rotation, apl.context(kit, r, LOG))))
        for line in text:gmatch("[^\n]+") do
            local self, cond = line:match("=/?([%w_]+).-,if=(.*)$")
            if cond then
                assert.are.same(
                    {},
                    levels.unguarded(cond, self, function()
                        return true
                    end),
                    line
                )
            end
        end
        -- without a log the automatic actions are unsupported, as before
        local _, none = apl.translate({ priorityList = { { action = { autocastOtherCooldowns = {} } } } }, ctx())
        assert.are.same({ "default #1: autocastOtherCooldowns (no log)" }, none)
    end)

    -- TRK-2: wowsims's autocast casts every worn on-use item, so each autocast entry ends in one `use_items` line (a
    -- build with no autocast has none); castAllStatBuffCooldowns maps to it too, a named deviation, one a list.
    it("writes use_items where wowsims autocasts the worn on-use items, once a list", function()
        local kit = { abilities = { big_hit = { key = "big_hit", id = 200, gcd = "spell" } }, auras = {} }
        local function lines(rotation)
            return apl.translate(rotation, apl.context(kit, {}, LOG))
        end
        local auto = { action = { autocastOtherCooldowns = {} } }
        local stat = { action = { castAllStatBuffCooldowns = { statType1 = 0, statType2 = -1, statType3 = -1 } } }
        assert.are.equal(
            "actions=big_hit\nactions+=/use_items,use_off_gcd=1",
            lines({ priorityList = { cast(200), auto } })
        )
        assert.are.equal("actions=big_hit", lines({ priorityList = { cast(200) } }))
        assert.are.equal(
            "actions=big_hit\nactions+=/use_items,use_off_gcd=1",
            lines({ priorityList = { cast(200), stat, stat, auto } })
        )
        local text = lines({ priorityList = { stat } })
        assert.are.equal("actions=use_items,use_off_gcd=1", text)
    end)

    -- WAR-120: a recipe extra that is the same line as an emitted one (Protection's TRK-3 `use_items` and rule 13's, once
    -- 4348258107 shows its autocast row) is one line, at the extra's place; the APL entry it replaces is listed omitted.
    it("keeps one line where a recipe extra repeats an emitted line, at the extra's place", function()
        local kit = { abilities = { big_hit = { key = "big_hit", id = 200, gcd = "spell" } }, auras = {} }
        local r = { extra = { { before = "big_hit", line = "use_items,use_off_gcd=1" } } }
        local text, omitted = apl.translate(
            { priorityList = { cast(200), { action = { autocastOtherCooldowns = {} } } } },
            apl.context(kit, r, LOG)
        )
        assert.are.equal("actions=use_items,use_off_gcd=1\nactions+=/big_hit", text)
        assert.is_truthy(table.concat(omitted, "\n"):find("default #2: the recipe's extra line casts it", 1, true))
    end)

    -- trk2-review F5: the no-double guard. A log item the recipe maps to use_items gives exactly one line, an APL that
    -- names use_items itself gets none appended, and a stat entry's header carries the Deviation.
    it("never writes a second use_items line, and names the stat-buff deviation in the header", function()
        local kit = { abilities = { big_hit = { key = "big_hit", id = 200, gcd = "spell" } }, auras = {} }
        local auto = { action = { autocastOtherCooldowns = {} } }
        local stat = { action = { castAllStatBuffCooldowns = { statType1 = 0, statType2 = -1, statType3 = -1 } } }
        local mapped = apl.context(kit, { map = { ["item:777"] = "use_items" } }, LOG)
        local text = apl.translate({ priorityList = { cast(200), auto } }, mapped)
        local _, n = text:gsub("use_items", "")
        assert.are.equal(1, n, text)
        local named = apl.context(kit, { map = { ["item:555"] = "use_items" } }, LOG)
        text = apl.translate(
            { priorityList = { { action = { castSpell = { spellId = { itemId = 555 } } } }, auto } },
            named
        )
        assert.are.equal("actions=use_items", text) -- the APL's own line (this kit has no off-GCD use_items), alone
        local header
        text, _, _, header = apl.translate({ priorityList = { stat } }, apl.context(kit, {}, LOG))
        assert.are.equal("actions=use_items,use_off_gcd=1", text)
        assert.is_truthy(table.concat(header, "\n"):find("# Deviation: default #1: use_items: wowsims casts", 1, true))
    end)

    -- TRK-3 (L2193): a defensive on-use item (the Defensives toggle) wowsims's autocast fired writes no line of its own:
    -- the shared use_defensive_items line offers it under the spec's threshold (a note says so)
    it("writes no autocast line for a defensive on-use item, noting the shared line", function()
        local kit = {
            abilities = {
                big_hit = { key = "big_hit", id = 200, gcd = "spell" },
                ward = { key = "ward", id = -3, item = 777, gcd = "off", toggle = "defensives" },
            },
            auras = {},
        }
        local text, omitted = apl.translate(
            { priorityList = { cast(200), { action = { autocastOtherCooldowns = {} } } } },
            apl.context(kit, {}, LOG)
        )
        assert.are.equal("actions=big_hit\nactions+=/use_items,use_off_gcd=1", text)
        local said = table.concat(omitted, "\n")
        assert.is_truthy(said:find("item 777 is ward, a defensive item: use_defensive_items", 1, true), said)
    end)

    -- TRK-3 (controller ruling: one Defensive Item Threshold a spec): a wowsims line naming a defensive on-use item
    -- keeps wowsims's own health numbers (Guardian's Vigilance Charm: 40, and 30 with Barkskin up), no setting of its own
    it("keeps a defensive item line's health numbers as wowsims wrote them", function()
        local kit = {
            abilities = { ward = { key = "ward", id = -3, item = 777, gcd = "off", toggle = "defensives" } },
            auras = { dot = { id = 400 } },
        }
        local hp = { currentHealthPercent = {} }
        local line = {
            action = {
                castSpell = { spellId = { itemId = 777 } },
                condition = AND(
                    cmp("OpLe", hp, const("40%")),
                    OR(NOT({ auraIsActive = { auraId = { spellId = 400 } } }), cmp("OpLe", hp, const("30%")))
                ),
            },
        }
        local text, omitted, _, header = apl.translate({ priorityList = { line } }, apl.context(kit, {}, LOG))
        assert.are.same({}, omitted)
        assert.are.equal(
            "actions=ward,use_off_gcd=1,if=health.known&(health.pct<=40&(!buff.dot.up|health.pct<=30))",
            text
        )
        assert.is_nil(table.concat(header, "\n"):find("ward_health", 1, true))
    end)

    -- Rule 13's racials: wowsims's autocast uses every racial major cooldown the class can have (sim/core/racials.go),
    -- not only the sampled race's; a defensive one waits for low health, a tank's or not (x4-racials: wowsims's is a
    -- tank's alone).
    it("expands every racial the class can have that wowsims's autocast would use, at the racial's place", function()
        local kit = {
            abilities = {
                roar = { key = "roar", id = 300, gcd = "off" },
                trinket = { key = "trinket", id = -1, item = 555, gcd = "off" },
                stoneform = { key = "stoneform", id = 20594, gcd = "spell" },
                eureka = { key = "eureka", id = 1259813, copy = { 1259812, 1259817, 1259821, 1259823 }, gcd = "off" },
                elunes_light = { key = "elunes_light", id = 1259799, gcd = "off" },
                blood_fury = { key = "blood_fury", id = 20572, gcd = "off" },
                shatter_curse = { key = "shatter_curse", id = 1299026, gcd = "spell" },
                berserking = { key = "berserking", id = 20554, gcd = "off" },
            },
            auras = {},
        }
        local function log(...)
            local out = { "# wowsims 0123 test seed 1 10 s target 63" }
            for i, b in ipairs({ ... }) do
                out[#out + 1] = ("[%d.00] [Tester (#1)] Major cooldown used: {%s}"):format(i, b)
            end
            return table.concat(out, "\n")
        end
        local orc = log("ItemID: 555", "SpellID: 20572", "SpellID: 300") -- the sampled Orc's Blood Fury second
        local auto =
            { action = { autocastOtherCooldowns = {}, condition = cmp("OpGe", { currentTime = {} }, const("5s")) } }
        local function lines(class, text, tank, ...)
            local rotation = { priorityList = { ... } }
            rotation.priorityList[#rotation.priorityList + 1] = auto
            return (apl.translate(rotation, apl.context(kit, {}, text, { class = class }, nil, tank)))
        end
        local function want(...)
            local out = {}
            local list = { ... }
            list[#list + 1] = "use_items,use_off_gcd=1" -- TRK-2: autocast ends with the worn on-use items
            for i, x in ipairs(list) do
                out[i] = (i == 1 and "actions=" or "actions+=/")
                    .. x
                    .. (x:find(",if=", 1, true) and "" or ",if=time>=5")
            end
            return table.concat(out, "\n")
        end
        -- a tank's defensive racial waits for low health (owner 2026-11-24; rule 23's setting, wowsims casts it on
        -- cooldown): the health term outermost, so the core's guard detector reads the whole line as guarded
        local function low(x)
            return x .. ",if=health.known&health.pct<=settings." .. x .. "_health&time>=5"
        end
        -- x4-racials: a non-tank's defensive racial (wowsims autocasts one for a tank alone) is one line a pack, its
        -- health term alone (no autocast entry's condition), first of rule 25's shared health lines
        local function hp(x)
            return x .. ",if=health.known&health.pct<=settings." .. x .. "_health"
        end
        -- every class racial in racials.go's order, where the sampled one was used; Stoneform and Shatter Curse
        -- (defensive) at low health for every class that can be a Dwarf or an Orc: a tank's in the autocast block
        assert.are.equal(
            want(
                hp("stoneform"),
                hp("shatter_curse"),
                "trinket,use_off_gcd=1",
                "eureka,use_off_gcd=1",
                "elunes_light,use_off_gcd=1",
                "blood_fury,use_off_gcd=1",
                "berserking,use_off_gcd=1",
                "roar,use_off_gcd=1"
            ),
            lines("ClassWarrior", orc)
        )
        assert.are.equal(
            want(
                "trinket,use_off_gcd=1",
                low("stoneform"),
                "eureka,use_off_gcd=1",
                "elunes_light,use_off_gcd=1",
                "blood_fury,use_off_gcd=1",
                low("shatter_curse"),
                "berserking,use_off_gcd=1",
                "roar,use_off_gcd=1"
            ),
            lines("ClassWarrior", orc, true)
        )
        -- only the class's races (capabilities_auto_gen.ts CLASS_RACES): a Hunter is never a Gnome
        assert.are.equal(
            want(
                hp("stoneform"),
                hp("shatter_curse"),
                "trinket,use_off_gcd=1",
                "elunes_light,use_off_gcd=1",
                "blood_fury,use_off_gcd=1",
                "berserking,use_off_gcd=1",
                "roar,use_off_gcd=1"
            ),
            lines("ClassHunter", orc)
        )
        -- a sample with no racial (a Human's): the racials lead (registered first, all ready at the pull); a Mage can
        -- be an Orc, never a Dwarf: Shatter Curse alone (x4-racials)
        assert.are.equal(
            want(
                hp("shatter_curse"),
                "eureka,use_off_gcd=1",
                "blood_fury,use_off_gcd=1",
                "berserking,use_off_gcd=1",
                "trinket,use_off_gcd=1",
                "roar,use_off_gcd=1"
            ),
            lines("ClassMage", log("ItemID: 555", "SpellID: 300"))
        )
        -- a Druid is never a Dwarf or an Orc: no defensive racial
        assert.are.equal(
            want("elunes_light,use_off_gcd=1", "trinket,use_off_gcd=1", "roar,use_off_gcd=1"),
            lines("ClassDruid", log("ItemID: 555", "SpellID: 300"))
        )
        -- x4-racials (owner: every pack): a list with no autocast entry still gets them, once a pack however many
        -- autocast entries, after wowsims's own Defensives lines (here none) and before the shared health lines
        assert.are.equal(
            table.concat(
                { "actions=" .. hp("stoneform"), "actions+=/" .. hp("shatter_curse"), "actions+=/roar,use_off_gcd=1" },
                "\n"
            ),
            (apl.translate({ priorityList = { cast(300) } }, apl.context(kit, {}, orc, { class = "ClassWarrior" })))
        )
        assert.are.equal(
            "actions=roar,use_off_gcd=1",
            (apl.translate({ priorityList = { cast(300) } }, apl.context(kit, {}, orc, { class = "ClassDruid" })))
        )
        local twoAuto =
            apl.translate({ priorityList = { auto, auto } }, apl.context(kit, {}, orc, { class = "ClassMage" }))
        local _, n = twoAuto:gsub("shatter_curse,", "")
        assert.are.equal(1, n)
        -- a racial the APL casts itself is not wowsims's to autocast: its own line stands, not repeated, no note
        local text, omitted = apl.translate({
            priorityList = { cast(20572), cast(1259813), auto },
        }, apl.context(kit, {}, orc, { class = "ClassWarrior" }))
        assert.are.equal(
            table.concat({
                "actions=" .. hp("stoneform"), -- x4-racials: a non-tank's defensive racials too
                "actions+=/" .. hp("shatter_curse"),
                "actions+=/blood_fury,use_off_gcd=1",
                "actions+=/eureka,use_off_gcd=1",
                "actions+=/trinket,use_off_gcd=1,if=time>=5",
                "actions+=/elunes_light,use_off_gcd=1,if=time>=5",
                "actions+=/berserking,use_off_gcd=1,if=time>=5",
                "actions+=/roar,use_off_gcd=1,if=time>=5",
                "actions+=/use_items,use_off_gcd=1,if=time>=5", -- TRK-2
            }, "\n"),
            text
        )
        assert.are.same(
            { "default #3: autocastOtherCooldowns: spell 20572 is blood_fury, which the APL casts itself" },
            omitted
        )
        -- a Paladin tank's only racial cooldown is the Dwarf's; no log line at all still gives it, with its setting
        -- (default 50, M.RACIALS) and a deviation line
        assert.are.equal(want(low("stoneform")), lines("ClassPaladin", log(), true))
        local _, _, read, header = apl.translate(
            { priorityList = { auto } },
            apl.context(kit, {}, log(), { class = "ClassPaladin" }, nil, true)
        )
        assert.are.same({ { "stoneform_health", 50, "player health threshold, percent" } }, read)
        assert.are.same({
            "# Deviation: default #1: stoneform: wowsims autocasts it on cooldown for a tank; here at or below "
                .. "settings.stoneform_health, under health.known",
        }, header)
        local core = {}
        assert(loadfile("src/Hekili/Engine/Sim/AplThresholds.lua"))("Hekili", core)
        assert.is_true(core.HealthGuarded(want(low("stoneform")):match(",if=(.*)$")))
        -- a non-tank Paladin gets the same line and setting (x4-racials: was none), its deviation worded for a non-tank
        assert.are.equal(
            "actions=" .. hp("stoneform") .. "\nactions+=/use_items,use_off_gcd=1,if=time>=5",
            lines("ClassPaladin", log())
        )
        _, _, read, header =
            apl.translate({ priorityList = { auto } }, apl.context(kit, {}, log(), { class = "ClassPaladin" }))
        assert.are.same({ { "stoneform_health", 50, "player health threshold, percent" } }, read)
        assert.are.same({
            "# Deviation: stoneform: wowsims autocasts a defensive racial only for a tank (on cooldown); here in every "
                .. "pack, at or below settings.stoneform_health, under health.known",
        }, header)
        assert.is_true(core.HealthGuarded(hp("stoneform"):match(",if=(.*)$")))
        -- L1839 (c): a defensive racial with no low-health default raises (its line would not wait for low health),
        -- a tank's or not
        local stoneform = apl.RACIALS[1]
        assert.are.equal(20594, stoneform.id)
        for _, tank in ipairs({ false, true }) do
            stoneform.health = nil
            local okNoHealth, errNoHealth = pcall(lines, "ClassPaladin", log(), tank)
            stoneform.health = 50
            assert.is_false(okNoHealth)
            assert.matches("rule 13: defensive racial 20594 has no health", errNoHealth)
            -- L1839 (c): the line's threshold goes through M.healthSetting, one threshold an action
            local twice = apl.context(kit, {}, log(), { class = "ClassPaladin" }, nil, tank)
            twice.healthSettings = { stoneform_health = 40 }
            local okTwice, errTwice = pcall(apl.translate, { priorityList = { auto } }, twice)
            assert.is_false(okTwice)
            assert.matches("rule 23: stoneform reads two health thresholds %(40 and 50%)", errTwice)
        end
        -- a non-tank's line takes the recipe guard too, inside the health term (X4: Retribution's Divine Shield wait)
        assert.are.equal(
            "actions=stoneform,if=health.known&health.pct<=settings.stoneform_health&(!action.roar.known|!buff.roar.up)\nactions+=/use_items,use_off_gcd=1,if=time>=5",
            (
                apl.translate(
                    { priorityList = { auto } },
                    apl.context(
                        kit,
                        { guard = { stoneform = "!action.roar.known|!buff.roar.up" } },
                        log(),
                        { class = "ClassPaladin" }
                    )
                )
            )
        )
        -- a recipe guard (rule 7, keyed by the racial's action) is one more term inside the health term, which stays
        -- outermost (owner 2026-11-24, L1808: Protection Paladin's Stoneform waits while Divine Shield is up)
        local shielded = apl.translate(
            { priorityList = { auto } },
            apl.context(
                kit,
                { guard = { stoneform = "!action.roar.known|!buff.roar.up" } },
                log(),
                { class = "ClassPaladin" },
                nil,
                true
            )
        )
        assert.are.equal(
            "actions=stoneform,if=health.known&health.pct<=settings.stoneform_health&(time>=5&(!action.roar.known|!buff.roar.up))\nactions+=/use_items,use_off_gcd=1,if=time>=5",
            shielded
        )
        assert.is_true(core.HealthGuarded(shielded:match(",if=(.*)$")))
        -- a defensive-health threshold or a cooldown timing (the player's `cooldowns`) is not modelled: an error
        local ok, err = pcall(
            apl.translate,
            { priorityList = { auto } },
            apl.context(
                kit,
                {},
                orc,
                { class = "ClassWarrior", cooldowns = { hpPercentForDefensives = 0.4 } },
                nil,
                true
            )
        )
        assert.is_false(ok)
        assert.matches("hpPercentForDefensives", err)
    end)

    -- L1246 (Combat's Blade Flurry for a non-Orc): wowsims takes out of its automatic cooldowns only what the priority
    -- list and the groups cast (sim/core/apl.go allAPLActions: a sequence's members too), never a pre-pull cast; and an
    -- entry whose condition folds false is pruned (apl_action.go newAPLAction), a pruned sequence keeping its members
    -- automatic (castSpellOf is nil for a sequence). A sequence gated on `spellIsKnown` of a racial is pruned for every
    -- other race, so its members stay automatic there: the automatic line waits on that racial being unknown.
    it("keeps a pre-pull or race-pruned sequence's member automatic, gated on the race (L1246)", function()
        local kit = {
            abilities = {
                blade_flurry = { key = "blade_flurry", id = 13877, gcd = "spell" },
                blood_fury = { key = "blood_fury", id = 20572, gcd = "off" },
                roar = { key = "roar", id = 300, gcd = "off" },
            },
            auras = { roar = { id = 300 } },
        }
        local human = table.concat({
            "# wowsims 0123 test seed 1 10 s target 63",
            "[117.53] [Tester (#1)] Major cooldown used: {SpellID: 13877}",
        }, "\n")
        local auto =
            { action = { autocastOtherCooldowns = {}, condition = { auraIsActive = { auraId = { spellId = 300 } } } } }
        local seq = {
            action = {
                condition = AND(
                    { spellIsReady = { spellId = { spellId = 13877 } } },
                    { spellIsKnown = { spellId = { spellId = 20572 } } }
                ),
                strictSequence = { actions = { cast(20572).action, cast(13877).action } },
            },
        }
        local pre = { action = cast(13877).action, doAtValue = const("-3s") }
        local text, omitted =
            apl.translate({ prepullActions = { pre }, priorityList = { seq, auto } }, apl.context(kit, {}, human))
        -- the Orc's sequence stands; for any other race the automatic line casts it, as wowsims's Human log does
        assert.are.equal(
            "actions+=/blade_flurry,if=(!action.roar.known|buff.roar.up)&!action.blood_fury.known",
            text:match("([^\n]+)\n[^\n]+$") -- TRK-2: use_items closes the entry
        )
        assert.are.same({}, omitted)
        -- the pre-pull cast alone does not take it out of the automatic set
        text = apl.translate({ prepullActions = { pre }, priorityList = { auto } }, apl.context(kit, {}, human))
        assert.are.equal(
            "actions.precombat=blade_flurry\nactions=blade_flurry,if=(!action.roar.known|buff.roar.up)\n"
                .. "actions+=/use_items,use_off_gcd=1,if=(!action.roar.known|buff.roar.up)",
            text
        )
        -- a sequence no `spellIsKnown` gates is cast by the APL for every race: no automatic line, the note stays
        seq.action.condition = { spellIsReady = { spellId = { spellId = 13877 } } }
        text, omitted = apl.translate({ priorityList = { seq, auto } }, apl.context(kit, {}, human))
        assert.is_nil(text:find("\nactions+=/blade_flurry,if=(!action.roar", 1, true))
        assert.are.same(
            { "default #2: autocastOtherCooldowns: spell 13877 is blade_flurry, which the APL casts itself" },
            omitted
        )
    end)

    -- Re-pin readiness 2.1 (upstream a342c253e6): Holy Shock's and Retribution's seal choice reads the item swap set
    -- (`{"activeItemSwapSet": {"swapSet": "Main"}}`), Balance's Wrath line `{"spellIsHitCapped": {"spellId": ...}}`.
    it("folds activeItemSwapSet (never swapped: Main) and spellIsHitCapped (the recipe's hitCapped)", function()
        local swap = function(set)
            return { activeItemSwapSet = { swapSet = set } }
        end
        local capped = { spellIsHitCapped = { spellId = { spellId = 500 } } }
        local rotation = {
            priorityList = {
                cast(100, swap("Main")),
                cast(200, swap("Swap1")),
                cast(400, NOT(capped)),
                cast(300, swap()),
            },
        }
        local text, omitted, _, header = apl.translate(rotation, ctx({ focus = {}, hitCapped = false }))
        assert.are.equal("actions=strike\nactions+=/dot", text)
        local main =
            "activeItemSwapSet Main is a constant: Hekili never swaps items, so the main set is always the one on."
        local swap1 =
            "activeItemSwapSet Swap1 is a constant: Hekili never swaps items, so the main set is always the one on."
        local hit = "spellIsHitCapped is the recipe's build constant (false); the client's hit chance is not read."
        assert.are.same({ "default #2: never: " .. swap1, "default #4: activeItemSwapSet nil" }, omitted)
        assert.are.same({ "# Deviation: default #1: " .. main, "# Deviation: default #3: " .. hit }, header)
        -- no recipe hitCapped: unsupported, the entry omitted rather than guessed
        _, omitted = apl.translate({ priorityList = { cast(400, capped) } }, ctx({ focus = {} }))
        assert.are.same({ "default #1: spellIsHitCapped (no recipe hitCapped)" }, omitted)
    end)
end)

-- Re-pin Phase 2 (docs/superpowers/plans/2026-11-03-wowsims-repin.md, Task 3): the reads e2842f0a78's APLs add.
describe("the wowsims APL translator's re-pin reads", function()
    local function one(cond, r)
        return apl.translate({ priorityList = { cast(100, cond) } }, ctx(r or {}))
    end
    local function lines(cond, r)
        return (one(cond, r))
    end
    local function spell(k, id)
        return { [k] = { spellId = { spellId = id } } }
    end

    it("talentIsKnown is the talent's enabled test (rank > 1: its rank); an ID no talent has is false", function()
        local function known(id, rank)
            return { talentIsKnown = { talentId = { spellId = id, rank = rank } } }
        end
        assert.are.equal("actions=strike,if=talent.cuts.enabled", lines(known(950, 1)))
        assert.are.equal("actions=strike,if=talent.cuts.enabled", lines(known(950)))
        assert.are.equal("actions=strike,if=talent.cuts.rank>=3", lines(known(950, 3)))
        assert.are.equal("actions=strike,if=talent.cuts.enabled", lines(known(951), { map = { [951] = "cuts" } }))
        local text, omitted = one(known(999, 1)) -- wowsims's constant false: the talent is not held
        assert.are.equal("", text)
        assert.are.same({ "default #1: never" }, omitted)
    end)

    -- ROGUE-REPIN fix round 1 (owner 12-09): a recipe's `talentHeld` reads one talent's talentIsKnown as held (the term
    -- drops out of its and/or), with the recipe's reason as the line's Deviation; other talents are unchanged
    it("talentHeld folds talentIsKnown of a listed talent to true, with the recipe's reason as a Deviation", function()
        local function known(id)
            return { talentIsKnown = { talentId = { spellId = id } } }
        end
        local rotation = {
            priorityList = {
                cast(100, AND(cmp("OpGe", { currentComboPoints = {} }, const("1")), known(950))),
                cast(200, known(950)),
                cast(300, known(999)),
            },
        }
        local why = "owner ruling: every build maintains it"
        local text, omitted, _, header = apl.translate(rotation, ctx({ focus = {}, talentHeld = { [950] = why } }))
        assert.are.equal("actions=strike,if=combo_points.current>=1\nactions+=/big_hit", text)
        assert.are.same({ "default #3: never" }, omitted)
        assert.are.same({ "# Deviation: default #1: " .. why, "# Deviation: default #2: " .. why }, header)
    end)

    -- ROGUE-FINAL (owner 12-09, I4): a talentHeld entry { why, unless = <spell> } holds the talent only until that spell
    -- is known (levelling: held, then wowsims's own read once the spell is learned)
    it("talentHeld with an unless spell reads held only while the spell is not known", function()
        local rotation = {
            priorityList = {
                cast(100, { talentIsKnown = { talentId = { spellId = 950 } } }),
            },
        }
        local why = "owner ruling: held until the big hit"
        local held = { [950] = { why = why, unless = 200 } }
        local text, _, _, header =
            apl.translate(rotation, ctx({ focus = {}, talentHeld = held, map = { [950] = "cuts" } }))
        assert.are.equal("actions=strike,if=(talent.cuts.enabled|!action.big_hit.known)", text)
        assert.are.same({ "# Deviation: default #1: " .. why }, header)
    end)

    -- ROGUE-112 (owner 12-17, shape A): a recipe's `varRead` reads one APL variable as a wowsims value (the derivation
    -- wowsims's UI writes into it, e.g. "Use Slice and Dice" from a talent's rank), translated by the usual rules, with
    -- the recipe's reason as the reading line's Deviation; a name the APL lacks raises (an upstream rename)
    it("varRead reads an APL variable as the recipe's wowsims value, with its reason as a Deviation", function()
        local rotation = {
            priorityList = { cast(100, { variableRef = { name = "Use It" } }), cast(200, const("true")) },
            valueVariables = { { name = "Use It", value = const("true") } },
        }
        local why = "owner ruling: follows the talent"
        local value = {
            ["or"] = {
                vals = {
                    { talentIsKnown = { talentId = { spellId = 950, rank = 3 } } },
                    { ["not"] = { val = { spellIsKnown = { spellId = { spellId = 200 } } } } },
                },
            },
        }
        local text, _, _, header = apl.translate(
            rotation,
            ctx({ focus = {}, map = { [950] = "cuts" }, varRead = { ["Use It"] = { why = why, value = value } } })
        )
        assert.are.equal("actions=strike,if=(talent.cuts.rank>=3|!action.big_hit.known)\nactions+=/big_hit", text)
        assert.are.same({ "# Deviation: default #1: " .. why }, header)
        assert.has_error(function()
            apl.translate(rotation, ctx({ focus = {}, varRead = { ["Gone"] = { why = why, value = value } } }))
        end, "varRead: no variable Gone in the APL")
    end)

    -- ROGUE-112: a recipe's `aplEditWhy` (its request's APL edited by `aplEdit`) is one header Deviation line
    it("writes a recipe's aplEditWhy as a header Deviation", function()
        local rotation = { priorityList = { cast(100, const("true")) } }
        local _, _, _, header = apl.translate(rotation, ctx({ focus = {}, aplEditWhy = "settings built into the APL" }))
        assert.are.same({ "# Deviation: settings built into the APL" }, header)
    end)

    -- R52: wowsims's tree holds a talent the kit has as an ability (Feral's Shifting Power): the ability's known test
    it(
        "talentIsKnown of an ID that resolves to a kit ability is the ability's known test; an aura's is false",
        function()
            local function known(id, rank)
                return { talentIsKnown = { talentId = { spellId = id, rank = rank } } }
            end
            assert.are.equal("actions=strike,if=action.big_hit.known", lines(known(200)))
            assert.are.equal("actions=strike,if=action.big_hit.known", lines(known(200, 2)))
            assert.are.equal("actions=strike,if=action.strike.known", lines(known(101)))
            assert.are.equal(
                "actions=strike,if=action.big_hit.known",
                lines(known(990), { map = { [990] = "big_hit" } })
            )
            local text, omitted = one(known(910)) -- an aura, no ability: still wowsims's constant false
            assert.are.equal("", text)
            assert.are.same({ "default #1: never" }, omitted)
        end
    )

    it("talentRank is the talent's rank; an ID no talent has reads 0", function()
        local function rank(id)
            return cmp("OpGe", { talentRank = { talentId = { spellId = id } } }, const("2"))
        end
        assert.are.equal("actions=strike,if=talent.cuts.rank>=2", lines(rank(950)))
        assert.are.equal("actions=strike,if=0>=2", lines(rank(999)))
    end)

    it("spellFullCooldown is the ability's cooldown duration, guarded while unlearned", function()
        local full = function(id)
            return cmp("OpGt", spell("spellFullCooldown", id), const("10s"))
        end
        assert.are.equal("actions=strike,if=(!action.big_hit.known|cooldown.big_hit.duration>10)", lines(full(200)))
        assert.are.equal("actions=strike,if=cooldown.strike.duration>10", lines(full(100)))
        local text, omitted = one(full(999))
        assert.are.equal("actions=strike", text)
        assert.are.same({ "default #1: dropped the unresolved spell 999 (its branch only)" }, omitted)
    end)

    it("gcdIsReady is gcd.remains<=0", function()
        assert.are.equal("actions=strike,if=gcd.remains<=0", lines({ gcdIsReady = {} }))
    end)

    -- wowsims reads the named spell's GCD (Arms's Slam line: Slam's 1 s cast against Mortal Strike's 1.5 s GCD), not
    -- the evaluated line's own (`gcd.execute` would read Slam's 1 s there)
    it("spellGcdHastedDuration is the named spell's action.<key>.gcd, guarded while it is unlearned", function()
        local g = function(id)
            return cmp("OpLt", spell("spellGcdHastedDuration", id), const("1.5s"))
        end
        assert.are.equal("actions=strike,if=(!action.big_hit.known|action.big_hit.gcd<1.5)", lines(g(200)))
        assert.are.equal("actions=strike,if=action.strike.gcd<1.5", lines(g(100)))
    end)

    -- rule 23 (owner L1805, replacing L1462's omission): the player's health is read, its line guarded whole by its
    -- enablement term (Facade.Known's `health.known`), through a variable too; another unit's is unsupported
    it(
        "guards a line reading the player's health with health.known (rule 23); another unit's is unsupported",
        function()
            local text, omitted, read = apl.translate({
                valueVariables = { { name = "Low", value = cmp("OpLt", { currentHealthPercent = {} }, const("50%")) } },
                priorityList = {
                    cast(100, cmp("OpLe", { currentHealthPercent = {} }, const("60%"))),
                    cast(200, AND(cmp("OpGt", { currentHealth = {} }, const("1000")), const("true"))),
                    cast(400, { variableRef = { name = "Low" } }), -- through a variable too
                    cast(100, cmp("OpGt", { currentHealth = { sourceUnit = { type = "Pet" } } }, const("1000"))),
                    cast(100, cmp("OpLt", { currentManaPercent = {} }, const("50%"))), -- not health: no guard
                    -- an `|` branch and a `not`: the line's whole condition under the term (false while unknown)
                    cast(600, OR(cmp("OpLt", { currentHealthPercent = {} }, const("40%")), { gcdIsReady = {} })),
                    cast(500, NOT(cmp("OpGt", { currentHealthPercent = {} }, const("80%")))),
                },
            }, ctx({}))
            -- (L1808, owner "Setting per line") each percent threshold is its action's setting, default the number
            assert.are.equal(
                table.concat({
                    "actions=strike,if=health.known&health.pct<=settings.strike_health",
                    "actions+=/big_hit,if=health.known&health.current>1000",
                    "actions+=/dot,if=health.known&health.pct<settings.dot_health",
                    "actions+=/strike,if=mana.pct_lo<50",
                    "actions+=/pyroblast,if=health.known&(health.pct<settings.pyroblast_health|gcd.remains<=0)",
                    "actions+=/starfire,if=health.known&!(health.pct>settings.starfire_health)",
                }, "\n"),
                text
            )
            assert.are.same({ "default #4: currentHealth of Pet" }, omitted)
            local t = "player health threshold, percent"
            assert.are.same({
                { "dot_health", 50, t },
                { "pyroblast_health", 40, t },
                { "starfire_health", 80, t },
                { "strike_health", 60, t },
            }, read)
            assert.has_error(function()
                apl.translate({
                    priorityList = {
                        cast(100, cmp("OpLe", { currentHealthPercent = {} }, const("60%"))),
                        cast(100, cmp("OpLe", { currentHealthPercent = {} }, const("40%"))),
                    },
                }, ctx({}))
            end, "rule 23: strike reads two health thresholds (60 and 40)")
        end
    )

    it("refuses a recipe's own line reading the player's health without health.known (rule 23)", function()
        local function build(line)
            return apl.translate(
                { priorityList = { cast(100) } },
                ctx({ extra = { { before = "strike", line = line } } })
            )
        end
        assert.has_error(
            function()
                build("dot,if=health.pct<30")
            end,
            "rule 23: a line reads the player's health without health.known guarding the whole condition: actions=dot,if=health.pct<30"
        )
        assert.are.equal(
            "actions=dot,if=health.known&health.pct<30\nactions+=/strike",
            (build("dot,if=health.known&health.pct<30"))
        )
        assert.are.equal(
            "actions=dot,if=target.health.pct<30\nactions+=/strike",
            (build("dot,if=target.health.pct<30"))
        )
        assert.is_false(apl.unguarded("actions=dot,if=pet.health.pct<30|target.health.current>1"))
        assert.is_true(apl.unguarded("actions=dot,if=target.health.known&health.deficit>1"))
        assert.is_false(apl.unguarded("actions=dot,if=health.known&health.deficit>1"))
    end)

    -- def-1 review minor 2 (L1808): the enablement term goes outside the "action known" wrapper, so with no reading
    -- the line is off even while the other ability is unlearned
    it("puts health.known outside an action-known wrapper (rule 23)", function()
        local text = apl.translate({
            priorityList = {
                cast(
                    100,
                    cmp("OpLt", { currentHealthPercent = {} }, { spellTimeToReady = { spellId = { spellId = 200 } } })
                ),
            },
        }, ctx({}))
        assert.are.equal(
            "actions=strike,if=health.known&(!action.big_hit.known|health.pct<cooldown.big_hit.remains)",
            text
        )
        assert.is_false(apl.unguarded(text))
    end)

    -- def-1 review minor 1 (L1808): the term must guard the whole condition: first, the rest one group or free of a
    -- top-level `|`; the aliases of the player's health are reads too
    it("refuses a guard that does not cover the whole condition, and the aliases (rule 23)", function()
        for _, line in ipairs({
            "actions=dot,if=!health.known|health.pct<30", -- fires while unknown
            "actions=dot,if=health.known&buff.x.up|health.pct>80", -- the inverted branch unguarded
            "actions=dot,if=health.pct>80|health.known",
            "actions=dot,if=health.pct<30&health.known",
            "actions=dot,if=stat.health_pct<30",
            "actions=dot,if=at_risk",
            "actions=dot,if=health.known&at_risk|buff.x.up",
            "actions=variable,name=low,value=health.pct<30",
        }) do
            assert.is_true(apl.unguarded(line), line)
        end
        for _, line in ipairs({
            "actions=dot,if=health.known&health.pct<30",
            "actions=dot,if=health.known&(health.pct<40|gcd.remains<=0)",
            "actions=dot,if=health.known&!(health.pct>80)",
            "actions=dot,use_off_gcd=1,if=health.known&health.pct<=60&(toggle.movement&target.outside5|target.within5)",
            "actions=dot,if=(health.known&health.pct<30)&!buff.bear_form.up", -- an import's host guard after it
            "actions=dot,if=health.known&stat.health_pct<30",
            "actions=dot,if=target.health.pct<20|mana.pct<30",
        }) do
            assert.is_false(apl.unguarded(line), line)
        end
    end)

    it("auraDuration is the aura's duration on its unit, guarded; another player's is dropped", function()
        local function dur(id, u, tag)
            local v = { auraId = { spellId = id, tag = tag }, sourceUnit = u and { type = u } or nil }
            return cmp("OpGt", { auraDuration = v }, const("5s"))
        end
        assert.are.equal("actions=strike,if=(!talent.furious.enabled|buff.fury.duration>5)", lines(dur(900)))
        assert.are.equal(
            "actions=strike,if=(!action.dot.known|debuff.dot.duration>5)",
            lines(dur(400, "CurrentTarget"))
        )
        assert.are.equal("actions=strike", lines(dur(910, nil, -1)))
    end)

    it("dotBaseDuration is the DoT's duration on the target, guarded while unlearned", function()
        local d = cmp("OpGt", spell("dotBaseDuration", 400), const("10s"))
        assert.are.equal("actions=strike,if=(!action.dot.known|debuff.dot.duration>10)", lines(d))
    end)

    it("spellTravelTime is the ability's travel_time, guarded while unlearned", function()
        local t = cmp("OpLt", spell("spellTravelTime", 200), const("1s"))
        assert.are.equal("actions=strike,if=(!action.big_hit.known|action.big_hit.travel_time<1)", lines(t))
    end)

    it("druidBleedIsActive is the kit's druid_bleed_active", function()
        assert.are.equal("actions=strike,if=druid_bleed_active", lines({ druidBleedIsActive = {} }))
        assert.are.equal("actions=strike,if=!druid_bleed_active", lines(NOT({ druidBleedIsActive = {} })))
    end)

    -- CN4: the APL values upstream added after the pin (apl.proto 13813515ea, 39b31a66ee, baf3cc4c10; read at
    -- upstream/master 4b0030a44b, sim/core apl_values_targets.go, apl_values_aura.go, apl_values_dot.go)
    it(
        "reads the on-all/any-target reads on the current target with a deviation, auraIsActiveOnAnyTarget as active_dot",
        function()
            local aura = function(k, id)
                return { [k] = { auraId = { spellId = id }, includeReactionTime = true } }
            end
            local text, omitted, _, header = apl.translate({
                priorityList = {
                    cast(100, aura("auraIsActiveOnAllTargets", 400)),
                    cast(100, aura("auraIsActiveOnAnyTarget", 400)),
                    cast(100, NOT(spell("dotIsActiveOnAnyTarget", 400))),
                    cast(100, aura("auraIsActiveOnAnyTarget", 999)), -- unresolved: wowsims's nil, dropped
                },
            }, ctx({}))
            assert.are.equal(
                table.concat({
                    "actions=strike,if=(!action.dot.known|debuff.dot.up)",
                    "actions+=/strike,if=(!action.dot.known|active_dot.dot>0)", -- option D: the belief's count
                    "actions+=/strike,if=(!action.dot.known|!debuff.dot.up)",
                    "actions+=/strike",
                }, "\n"),
                text
            )
            assert.are.same({ "default #4: dropped the unresolved aura 999 (its branch only)" }, omitted)
            local all, any =
                'an "on all targets" read is the current target\'s only.',
                'an "on any target" read is the current target\'s only.'
            assert.are.same({
                "# Deviation: default #1: " .. all,
                "# Deviation: default #3: " .. any,
            }, header)
        end
    )

    it("reads the current target as active now and its own time to die; other units unsupported", function()
        local other = { type = "Target", index = 1 }
        local text, omitted = apl.translate({
            priorityList = {
                cast(100, { targetIsActive = {} }),
                cast(
                    200,
                    cmp("OpLe", { timeUntilTargetActive = { targetUnit = { type = "CurrentTarget" } } }, const("0s"))
                ),
                cast(300, cmp("OpGt", { timeUntilTargetDies = {} }, const("20s"))),
                cast(400, { targetIsActive = { targetUnit = other } }),
                cast(400, cmp("OpGt", { timeUntilTargetDies = { targetUnit = other } }, const("1s"))),
                cast(400, cmp("OpGt", { numActiveAdds = {} }, const("0"))),
                cast(400, cmp("OpGt", { remainingCastTime = {} }, const("0s"))),
                cast(400, AND(E, { isExecutePhase = { threshold = "E20", targetUnit = other } })),
            },
        }, ctx())
        assert.are.equal(
            table.concat({
                "actions=strike,focus=1",
                "actions+=/big_hit,if=0<=0",
                "actions+=/roar,use_off_gcd=1,if=target.time_to_die>20",
            }, "\n"),
            text
        )
        assert.are.same({
            "default #4: targetIsActive of Target",
            "default #5: timeUntilTargetDies of Target: Forever gives no other target's time to die", -- CN24
            "default #6: numActiveAdds",
            "default #7: remainingCastTime",
            "default #8: isExecutePhase of Target",
        }, omitted)
    end)

    it("strictMultidot is rule 17's current-target multidot line, with its deviation", function()
        local m = { spellId = { spellId = 400 }, maxDots = 2, maxOverlap = const("1s") }
        local text, omitted, _, header = apl.translate({
            priorityList = { { action = { strictMultidot = m } } },
        }, ctx({}))
        assert.are.equal("actions=dot,cycle_targets=1,max_cycle_targets=2,if=debuff.dot.remains<=1", text)
        assert.are.same({}, omitted)
        assert.are.same({
            "# Deviation: default #1: multidot keeps the DoT on the first 2 targets in wowsims; here on up to 2,"
                .. " the current one first, with Recommend Target Swaps on.",
        }, header)
    end)
end)

describe("the wowsims APL translator's casting, range, curse and cast-time pre-pull reads", function()
    local function one(cond)
        return apl.translate({ priorityList = { cast(100, cond) } }, ctx({}))
    end
    local function spell(k, id)
        return { [k] = { spellId = { spellId = id } } }
    end
    local function mul(x, k)
        return { math = { op = "OpMul", lhs = x, rhs = const(k) } }
    end

    it("spellIsCasting is the ability's executing with a cast time, false for an instant", function()
        local text = apl.translate({ priorityList = { cast(500, NOT(spell("spellIsCasting", 500))) } }, ctx({}))
        assert.are.equal("actions=starfire,if=!action.starfire.executing", text)
        assert.are.equal("actions=strike", (one(NOT(spell("spellIsCasting", 100))))) -- the not of false folds true
        assert.are.equal(
            "actions=strike,if=(!action.starfire.known|!action.starfire.executing)",
            (one(NOT(spell("spellIsCasting", 500))))
        )
        assert.are.equal( -- a cast-time function, read under the stand-in state
            "actions=strike,if=(!action.pyroblast.known|action.pyroblast.executing)",
            (one(spell("spellIsCasting", 600)))
        )
        local text2, omitted = one(spell("spellIsCasting", 999))
        assert.are.equal("actions=strike", text2)
        assert.are.same({ "default #1: dropped the unresolved spell 999 (its branch only)" }, omitted)
    end)

    it("totemRemainingTime with no totemType (TypeUnknownTotem, protojson's zero) is wowsims's nil node", function()
        assert.are.equal("actions=strike", (one(cmp("OpGt", { totemRemainingTime = {} }, const("1")))))
    end)

    it("spellInRange is the ability's in_range, guarded while unlearned", function()
        assert.are.equal("actions=strike,if=action.strike.in_range", (one(spell("spellInRange", 100))))
        assert.are.equal(
            "actions=strike,if=(!action.big_hit.known|action.big_hit.in_range)",
            (one(spell("spellInRange", 200)))
        )
    end)

    it("a doAtValue that folds from the kit's cast time orders its pre-pull line by that constant", function()
        local function at(id, v)
            local e = cast(id)
            e.doAtValue = type(v) == "table" and v or const(v)
            return e
        end
        local castTime = function(id)
            return spell("spellCastTime", id)
        end
        local text, omitted = apl.translate({
            prepullActions = {
                at(100, "-1.5s"),
                at(600, mul(castTime(600), "-1")), -- Pyroblast: -6
                at(300, "-10s"),
                at(200, mul({ math = { op = "OpAdd", lhs = castTime(500), rhs = castTime(600) } }, "-1")), -- -9
                at(400, mul(castTime(100), "-1")), -- an instant: at the pull
                at(500, mul(spell("spellTravelTime", 600), "-1")), -- no velocity: wowsims's 0 s travel, at the pull
                at(500, mul(castTime(999), "-1")), -- an unresolved spell
            },
        }, ctx())
        assert.are.equal(
            table.concat({
                "actions.precombat=roar,use_off_gcd=1",
                "actions.precombat+=/big_hit",
                "actions.precombat+=/pyroblast",
                "actions.precombat+=/strike",
                "actions.precombat+=/dot",
                "actions.precombat+=/starfire",
            }, "\n"),
            text
        )
        assert.are.same({
            "precombat #7: doAtValue not a constant",
        }, omitted)
    end)

    -- CN4: upstream 901c5b8cfd times Arcane's Read Ley Line at -(Arcane Wrath's cast + its own GCD)
    it("a doAtValue that folds a spell's GCD (spellGcdHastedDuration) uses the kit's unhasted GCD, noted", function()
        local function at(id, v)
            local e = cast(id)
            e.doAtValue = v
            return e
        end
        local function neg(x)
            return mul(x, "-1")
        end
        local function add(a, b)
            return { math = { op = "OpAdd", lhs = a, rhs = b } }
        end
        local text, omitted, _, header = apl.translate({
            prepullActions = {
                at(500, neg(spell("spellCastTime", 500))), -- -3
                -- off the GCD: wowsims's floor, max(1 s, hasted 0) (apl_values_spell.go:402-409; 0 only for a spell
                -- that ignores haste, which the kit cannot tell): -1, before the -0.5 line
                at(300, neg(spell("spellGcdHastedDuration", 300))),
                at(200, neg(add(spell("spellCastTime", 500), spell("spellGcdHastedDuration", 200)))), -- -4.5
                at(100, const("-0.5s")),
                at(400, neg(spell("spellGcdHastedDuration", 999))), -- an unresolved spell
            },
        }, ctx({}))
        assert.are.equal(
            table.concat({
                "actions.precombat=big_hit",
                "actions.precombat+=/starfire",
                "actions.precombat+=/roar,use_off_gcd=1",
                "actions.precombat+=/strike",
            }, "\n"),
            text
        )
        assert.are.same({ "precombat #5: doAtValue not a constant" }, omitted)
        local cast, gcd =
            "the pre-pull time uses the kit's base cast time; wowsims uses the hasted cast.",
            "the pre-pull time uses the kit's unhasted GCD (1 s off the GCD, wowsims's floor); wowsims uses the hasted GCD."
        assert.are.same({
            "# Deviation: precombat #3: " .. cast,
            "# Deviation: precombat #3: " .. gcd,
            "# Deviation: precombat #1: " .. cast,
            "# Deviation: precombat #2: " .. gcd,
        }, header)
    end)

    it(
        "a build without curseOptions plays the zero value's curse (Elements); the all-targets reads are this target's",
        function()
            local r = {
                select = {
                    castAssigned = {
                        setting = "pick",
                        option = "pickOption",
                        zero = "Elements",
                        candidates = { Elements = "dot", NoCurse = false },
                        active = "assignedIsActive",
                        activeAll = "assignedIsActiveOnAllTargets",
                        is = "isAssigned",
                    },
                },
            }
            local entries = {
                { action = { castAssigned = {} } },
                cast(100, { isAssigned = { curseType = "NoCurse" } }),
                cast(100, { assignedIsActiveOnAllTargets = {} }),
                cast(100, spell("dotIsActiveOnAllTargets", 400)),
            }
            local text, omitted, _, header =
                apl.translate({ priorityList = entries }, ctx(r, { warlock = { options = { classOptions = {} } } }))
            local dev = 'an "on all targets" read is the current target\'s only.'
            assert.are.equal(
                table.concat({
                    "actions=dot,if=settings.pick='elements'",
                    "actions+=/strike,if=settings.pick='nocurse'",
                    "actions+=/strike,if=((action.dot.known&settings.pick='elements'&debuff.dot.up))", -- rule 16's OR, of one
                    "actions+=/strike,if=(!action.dot.known|debuff.dot.up)",
                }, "\n"),
                text
            )
            assert.are.same({}, omitted)
            assert.are.same({
                "# Setting pick (choice of pickOption: elements, nocurse), default elements in game and in the harness.",
                "# Deviation: default #3: " .. dev,
                "# Deviation: default #4: " .. dev,
            }, header)
            -- a recipe with no select: each select read is unsupported; the Banes have no recipe hook
            local _, none = apl.translate({ priorityList = entries }, ctx({}))
            assert.are.same({
                "default #1: castAssigned",
                "default #2: isAssigned",
                "default #3: assignedIsActiveOnAllTargets",
            }, none)
            local _, bane = one({ warlockBaneIsActiveOnAllTargets = {} })
            assert.are.same({ "default #1: warlockBaneIsActiveOnAllTargets" }, bane)
        end
    )
end)

-- Re-pin plan Task 5 (rule 18, decision 8): movement terms are wowsims's nil; a negated bracket is the opposite one.
describe("the wowsims APL translator's movement terms", function()
    local d = { unitDistance = { sourceUnit = { type = "Self" } } }
    local speed = { unitMovementSpeed = { sourceUnit = { type = "Self" } } }
    local function run(entries, vars)
        return apl.translate({ priorityList = entries, valueVariables = vars }, ctx({}))
    end

    it("drops a walk time (math over yards and run speed) and keeps the timing term", function()
        local walk =
            { math = { op = "OpDiv", lhs = { math = { op = "OpSub", lhs = d, rhs = const("5") } }, rhs = speed } }
        local mh = { autoTimeToNext = { autoType = "MainHandAuto" } }
        local text, omitted, _, header = run({
            cast(
                100,
                AND(
                    cmp("OpLe", { variableRef = { name = "Time to walk in" } }, const("0s")),
                    cmp("OpGt", mh, const("0.5s"))
                )
            ),
        }, { { name = "Time to walk in", value = walk } })
        assert.are.equal("actions=strike,if=mainhand_remains>0.5", text)
        assert.are.same({}, omitted)
        assert.are.same({
            "# Dropped (movement): default #1: unitDistance",
            "# Dropped (movement): default #1: unitMovementSpeed",
            '# Dropped (movement): default #1: variable "Time to walk in"', -- R17: each variable it drops
        }, header)
    end)

    -- R17: yards are a type. A move's rangeFromTarget and a unitDistance comparison make their variables yards (and
    -- what feeds them); math over yards (the old pin's walk time, a yard difference over a run-speed constant) is a
    -- movement term, and so is every variable that depends on it, each listed.
    it("drops math over yards (a yard difference over a speed constant) and every variable that reads it", function()
        local mh = { autoTimeToNext = { autoType = "MainHandAuto" } }
        local rng = { autoTimeToNext = { autoType = "RangedAuto" } }
        local function var(name)
            return { variableRef = { name = name } }
        end
        local yd = { math = { op = "OpSub", lhs = var("Ranged range"), rhs = var("Melee range") } }
        local vars = {
            { name = "Melee range", value = const("5.00") },
            { name = "Ranged range", value = const("11.00") },
            { name = "Start", value = var("Ranged range") },
            {
                name = "Move duration",
                value = {
                    math = {
                        op = "OpMul",
                        lhs = const("1s"),
                        rhs = { math = { op = "OpDiv", lhs = yd, rhs = const("7") } },
                    },
                },
            },
            {
                name = "Auto Shot wait",
                value = { math = { op = "OpAdd", lhs = var("Move duration"), rhs = const("0.2s") } },
            },
        }
        local text, omitted, _, header = run({
            { action = { move = { rangeFromTarget = var("Start") } } },
            cast(100, AND(cmp("OpLe", mh, var("Move duration")), cmp("OpGe", rng, var("Auto Shot wait")))),
            cast(200, cmp("OpLe", d, var("Melee range"))),
            cast(300, cmp("OpGt", mh, const("0.5s"))),
            -- R17 refined: the old pin's Multi-Shot shape keeps its timing addend; a factor still drops the whole term
            cast(
                100,
                cmp("OpLe", {
                    math = {
                        op = "OpAdd",
                        lhs = { spellCastTime = { spellId = { spellId = 100 } } },
                        rhs = var("Move duration"),
                    },
                }, mh)
            ),
            cast(
                200,
                AND(cmp("OpLe", { math = { op = "OpMul", lhs = const("2"), rhs = var("Move duration") } }, mh), up)
            ),
        }, vars)
        assert.are.equal(
            table.concat({
                "actions=strike,if=ranged_remains>=0.2",
                "actions+=/big_hit,if=target.within5",
                "actions+=/roar,use_off_gcd=1,if=mainhand_remains>0.5",
                "actions+=/strike,if=action.strike.cast<=mainhand_remains",
                "actions+=/big_hit,if=(!action.dot.known|buff.dot.up)",
            }, "\n"),
            text
        )
        assert.are.same({ "default #1: move" }, omitted)
        assert.are.same({
            "# Dropped (movement): default #2: yards math",
            '# Dropped (movement): default #2: variable "Move duration"',
            "# Dropped (movement): default #5: yards math",
            '# Dropped (movement): default #5: variable "Move duration"',
            "# Dropped (movement): default #6: yards math",
            '# Dropped (movement): default #6: variable "Move duration"',
        }, header)
    end)

    it("unitIsMoving (any unit) alone is a line with no condition", function()
        local text, omitted, _, header =
            run({ cast(100, { unitIsMoving = { sourceUnit = { type = "CurrentTarget" } } }) })
        assert.are.equal("actions=strike", text)
        assert.are.same({}, omitted)
        assert.are.same({ "# Dropped (movement): default #1: unitIsMoving" }, header)
    end)

    it("a negated bracket is the opposite bracket; yards against a max() drop", function()
        local text, omitted, _, header = run({
            cast(100, NOT(cmp("OpGt", d, const("5")))),
            cast(200, NOT(cmp("OpLt", d, const("8")))),
            cast(300, cmp("OpNe", d, { max = { vals = { const("11"), const("13") } } })),
        })
        assert.are.equal(
            table.concat({
                "actions=strike,if=target.within5",
                "actions+=/big_hit,if=target.outside8",
                "actions+=/roar,use_off_gcd=1",
            }, "\n"),
            text
        )
        assert.are.same({}, omitted)
        assert.are.same({ "# Dropped (movement): default #3: unitDistance" }, header)
    end)

    it("a call of an empty group lists no dropped term", function()
        local text, _, _, header = apl.translate({
            priorityList = {
                { action = { groupReference = { groupName = "Walk" }, condition = { unitIsMoving = {} } } },
                cast(100),
            },
            groups = { { name = "Walk", actions = { { action = { move = {} } } } } },
        }, ctx({}))
        assert.are.equal("actions=strike", text)
        assert.are.same({}, header)
    end)

    it("a pre-pull time folded from the kit's cast time is a deviation (wowsims folds the hasted cast)", function()
        local e = cast(500)
        e.doAtValue =
            { math = { op = "OpMul", lhs = { spellCastTime = { spellId = { spellId = 500 } } }, rhs = const("-1") } }
        local e2 = cast(100)
        e2.doAtValue = const("-1s")
        local _, _, _, header = apl.translate({ prepullActions = { e, e2 } }, ctx({}))
        assert.are.same({
            "# Deviation: precombat #1: the pre-pull time uses the kit's base cast time; wowsims uses the hasted cast.",
        }, header)
    end)
end)

-- Re-pin plan Task 7 (design §2.2, §3a; rulings R4, R7): rule 19, a move's reached entries take
-- `(toggle.movement&<move condition>|<range gate>)`; rule 14b, a wowsims `sequence` is a stepped window.
describe("the wowsims APL translator's move rewrite and sequences as windows", function()
    local d = { unitDistance = {} }
    local mh = { autoTimeToNext = { autoType = "MainHandAuto" } }
    local stance = { auraIsActive = { auraId = { spellId = 910 } } }
    local function move(yd, cond)
        return { action = { move = { rangeFromTarget = const(yd) }, condition = cond } }
    end
    local function waitUntil(gate, cond)
        return { action = { waitUntil = { condition = gate }, condition = cond } }
    end
    local function inRange(id)
        return { spellInRange = { spellId = { spellId = id } } }
    end
    local function lines(t)
        return table.concat(t, "\n")
    end

    it("Feral-shaped: the omitted waitUntil's gate is carried, and the move before it reaches it", function()
        local text, omitted, _, header = apl.translate({
            priorityList = {
                move("5", cmp("OpGt", d, const("5"))),
                waitUntil(NOT(cmp("OpGt", d, const("5"))), cmp("OpGt", d, const("5"))),
                cast(100, stance), -- Review Focus 4: the line's own condition stays outside the gate
            },
        }, ctx({}))
        assert.are.equal("actions=strike,if=buff.stance.up&(toggle.movement&target.outside5|target.within5)", text)
        assert.are.same({ "default #1: move", "default #2: waitUntil" }, omitted)
        assert.are.same({ "# Movement: default #1 reaches default: strike" }, header)
    end)

    -- Q3 ruling A (L2339): Survival's `move $melee_spot if shot_since_swing and hunter_weave_window`; the move emits no
    -- line, so its condition's Deviation is the header's (its reached lines carry the condition)
    it("a move's condition Deviation (hunterWeaveWindow) is the pack header's", function()
        local _, omitted, _, header = apl.translate({
            priorityList = {
                move("5", AND(cmp("OpGt", d, const("5")), { hunterWeaveWindow = {} })),
                waitUntil(NOT(cmp("OpGt", d, const("5"))), cmp("OpGt", d, const("5"))),
                cast(100),
            },
        }, ctx({}))
        assert.are.same({ "default #1: move", "default #2: waitUntil" }, omitted)
        assert.are.same({
            "# Deviation: default #1: hunterWeaveWindow is every weave window taken: wowsims rolls a share of missed"
                .. " weave windows (Weaves Made, 90% by default); here every window is offered, and the request sends"
                .. " missedWeaves 0.",
            "# Movement: default #1 reaches default: strike",
        }, header)
        assert.has_error(
            function()
                apl.translate(
                    { priorityList = { move("5", { hunterWeaveWindow = {} }), cast(100) } },
                    ctx({}, {
                        hunter = { options = { classOptions = { missedWeaves = 0.1 } } },
                    })
                )
            end,
            "hunterWeaveWindow: the request sends missedWeaves 0.1; only 0 translates (Q3 ruling A, every weave window taken)"
        )
    end)

    -- TR-A review finding 3, ruling (a) (DRU-110, L2234): a self-use line on the Defensives toggle (no startsCombat:
    -- Healthstone, Barkskin) needs no melee range, so a held range gate is not carried onto it, nor onto the call of a
    -- list of only such lines; a targeted defensive, a self-use line on another toggle and the rotation keep it.
    it("a held range gate skips self-use Defensives lines (Healthstone, Barkskin) and a call of only those", function()
        local kit = {
            abilities = {
                strike = { key = "strike", id = 100, gcd = "spell" },
                shell = { key = "shell", id = 1000, gcd = "spell", toggle = "defensives", startsCombat = false },
                taunt = { key = "taunt", id = 1100, gcd = "spell", toggle = "defensives", startsCombat = true },
                stone = { key = "stone", id = -2, item = 556, gcd = "off", toggle = "defensives", startsCombat = false },
                charm = { key = "charm", id = -3, item = 558, gcd = "off", toggle = "defensives", startsCombat = false },
                tea = { key = "tea", id = -4, item = 559, gcd = "off", startsCombat = false },
            },
            auras = {},
            talents = {},
        }
        local function item(id)
            return { action = { castSpell = { spellId = { itemId = id } } } }
        end
        local function group(name)
            return { action = { groupReference = { groupName = name } } }
        end
        local text, _, _, header = apl.translate({
            priorityList = {
                move("5", cmp("OpGt", d, const("5"))),
                waitUntil(NOT(cmp("OpGt", d, const("5"))), cmp("OpGt", d, const("5"))),
                cast(1000),
                item(556),
                group("Trinkets"),
                group("Mixed"),
                cast(1100),
                item(559),
                cast(100),
            },
            groups = {
                { name = "Trinkets", actions = { item(558) } },
                { name = "Mixed", actions = { item(558), cast(100) } },
            },
        }, apl.context(kit, {}))
        local g = "(toggle.movement&target.outside5|target.within5)"
        assert.are.equal(
            lines({
                "actions=shell",
                "actions+=/stone,use_off_gcd=1",
                "actions+=/call_action_list,name=trinkets",
                "actions+=/call_action_list,name=mixed,if=" .. g,
                "actions+=/taunt,if=" .. g,
                "actions+=/tea,use_off_gcd=1,if=" .. g,
                "actions+=/strike,if=" .. g,
                "actions.trinkets=charm,use_off_gcd=1",
                "actions.mixed=charm,use_off_gcd=1",
                "actions.mixed+=/strike",
            }),
            text
        )
        assert.are.same({ "# Movement: default #1 reaches default: mixed, taunt, tea, strike" }, header)
    end)

    -- L4 (Rogue x3, Gnome): "Energy Pooling Checks" is `if Should Cast: strictSequence[waitUntil(energy >= 90)]`;
    -- wowsims holds the whole rotation there until 90 energy (apl_actions_timing.go WaitUntil, a controlling action).
    -- The hold is carried onto every later line, the calling list's too: `(!<condition>|<inert>|<wait>)`, inert while
    -- any ability the condition tests ready (spellIsReady) is disabled (its toggle off or ignored), so a Gnome with
    -- Cooldowns off is never held for a Eureka the display will not show.
    it("Rogue-shaped (L4): a strictSequence of one waitUntil holds the later lines, the caller's too", function()
        local should = AND(
            { spellIsKnown = { spellId = { spellId = 300 } } },
            { spellIsReady = { spellId = { spellId = 300 } } }
        )
        local pool = {
            action = {
                condition = { variableRef = { name = "Should Cast" } },
                strictSequence = {
                    actions = { { waitUntil = { condition = cmp("OpGe", { currentEnergy = {} }, const("90")) } } },
                },
            },
        }
        local rotation = {
            valueVariables = { { name = "Should Cast", value = should } },
            priorityList = {
                cast(200),
                { action = { groupReference = { groupName = "Energy Pooling Checks" } } },
                cast(100, stance),
                cast(300),
            },
            groups = { { name = "Energy Pooling Checks", actions = { pool } } },
        }
        local text, omitted = apl.translate(rotation, ctx({}))
        local hold =
            "(!(action.roar.known&(!action.roar.known|cooldown.roar.ready))|(action.roar.known&action.roar.disabled)|energy.lo>=90)"
        assert.are.equal(
            lines({
                "actions=big_hit",
                "actions+=/strike,if=buff.stance.up&" .. hold,
                "actions+=/roar,use_off_gcd=1,if=" .. hold,
            }),
            text
        )
        assert.are.same({
            "energy_pooling_checks #1: strictSequence of waitUntil (held: carried onto the later lines)",
            "default: empty group energy_pooling_checks",
        }, omitted)
        -- a call with its own condition would hold only under it: not carried, an error at build
        rotation.priorityList[2].action.condition = stance
        local ok, err = pcall(apl.translate, rotation, ctx({}))
        assert.is_false(ok)
        assert.matches("energy_pooling_checks", tostring(err))
    end)

    it("weave-shaped: a melee move under a timing condition reaches the strike's bracket", function()
        local text, omitted = apl.translate({
            priorityList = {
                move("5", AND(cmp("OpGt", mh, const("0.5s")), cmp("OpGt", d, const("5")))),
                cast(100, cmp("OpLe", d, const("5"))),
            },
        }, ctx({}))
        assert.are.equal(
            "actions=strike,if=(toggle.movement&(mainhand_remains>0.5&target.outside5)|target.within5)",
            text
        )
        assert.are.same({ "default #1: move" }, omitted)
    end)

    it("R4: a group's move reaches the calling list's entries before the call, by bracket or kit range", function()
        local text, omitted, _, header = apl.translate({
            priorityList = {
                cast(100, cmp("OpLe", d, const("5"))),
                cast(200), -- no bracket: the recipe's DB2 range (0-5)
                { action = { groupReference = { groupName = "Weave" }, condition = E } },
            },
            groups = { { name = "Weave", actions = { move("5", cmp("OpGt", mh, const("0.5s"))), cast(400) } } },
        }, ctx({ executePhase = "execute_phase", ranges = { big_hit = { 0, 5 } } }))
        assert.are.equal( -- R51: the in-range arms in place, the move arms (in line order) where the call is
            lines({
                "actions=strike,if=target.within5",
                "actions+=/big_hit,if=target.within5",
                "actions+=/strike,if=toggle.movement&(execute_phase&mainhand_remains>0.5)",
                "actions+=/big_hit,if=toggle.movement&(execute_phase&mainhand_remains>0.5)",
                "actions+=/call_action_list,name=weave,if=execute_phase",
                "actions.weave=dot",
            }),
            text
        )
        assert.are.same({ "weave #1: move" }, omitted)
        assert.are.same({ "# Movement: weave #1 reaches default: strike, big_hit" }, header)
    end)

    it(
        "R51 Hunter-shaped: a shot above the last-called move group keeps its rank over the strike's move arm",
        function()
            local text, _, _, header = apl.translate({
                priorityList = {
                    cast(100, cmp("OpLe", d, const("5"))),
                    cast(500), -- the shot: no range read, no recipe range
                    { action = { groupReference = { groupName = "Weave" }, condition = E } },
                },
                groups = { { name = "Weave", actions = { move("5", cmp("OpGt", mh, const("0.5s"))) } } },
            }, ctx({ executePhase = "execute_phase" }))
            assert.are.equal(
                lines({
                    "actions=strike,if=target.within5",
                    "actions+=/starfire",
                    "actions+=/strike,if=toggle.movement&(execute_phase&mainhand_remains>0.5)",
                }),
                text
            )
            assert.are.same({ "# Movement: weave #1 reaches default: strike" }, header)
        end
    )

    it("R51: two reached lines right after one move: both arms at the move, in line order, then both gates", function()
        local text = apl.translate({
            priorityList = {
                move("5", cmp("OpGt", mh, const("0.5s"))),
                cast(100, cmp("OpLe", d, const("5"))),
                cast(200, cmp("OpLe", d, const("5"))),
            },
        }, ctx({}))
        assert.are.equal(
            lines({
                "actions=strike,if=toggle.movement&mainhand_remains>0.5",
                "actions+=/big_hit,if=toggle.movement&mainhand_remains>0.5",
                "actions+=/strike,if=target.within5",
                "actions+=/big_hit,if=target.within5",
            }),
            text
        )
    end)

    it("R51: a move above a reached line with an unreached line between puts the arm above that line", function()
        local text = apl.translate({
            priorityList = {
                move("5", cmp("OpGt", mh, const("0.5s"))),
                cast(500),
                cast(100, cmp("OpLe", d, const("5"))),
            },
        }, ctx({}))
        assert.are.equal(
            lines({
                "actions=strike,if=toggle.movement&mainhand_remains>0.5",
                "actions+=/starfire",
                "actions+=/strike,if=target.within5",
            }),
            text
        )
    end)

    it("two moves reaching one strike join their conditions with | in one toggle term", function()
        local text, _, _, header = apl.translate({
            priorityList = {
                move("5", cmp("OpGt", mh, const("0.5s"))),
                move("5", E),
                cast(100, cmp("OpLe", d, const("5"))),
            },
        }, ctx({ executePhase = "execute_phase" }))
        assert.are.equal(
            "actions=strike,if=(toggle.movement&(mainhand_remains>0.5|execute_phase)|target.within5)",
            text
        )
        assert.are.same({
            "# Movement: default #1 reaches default: strike",
            "# Movement: default #2 reaches default: strike",
        }, header)
    end)

    it("a move to another range reaches nothing, and a list with no move is unchanged", function()
        local text, _, _, header = apl.translate({
            priorityList = { move("11", cmp("OpGt", mh, const("0.5s"))), cast(100, cmp("OpLe", d, const("5"))) },
        }, ctx({}))
        assert.are.equal("actions=strike,if=target.within5", text)
        assert.are.same({}, header)
        assert.are.equal(
            "actions=strike,if=target.within5",
            (apl.translate({ priorityList = { cast(100, cmp("OpLe", d, const("5"))) } }, ctx({})))
        )
    end)

    it("Retribution-shaped (S3): each sequence is a stepped window, its trailing gate held while it is up", function()
        local text, omitted, _, header = apl.translate({
            priorityList = {
                { action = { groupReference = { groupName = "Move to melee" }, condition = NOT(inRange(100)) } },
                cast(200),
                cast(100),
            },
            groups = {
                {
                    name = "Move to melee",
                    actions = {
                        {
                            action = {
                                condition = AND(
                                    { talentIsKnown = { talentId = { spellId = 900 } } },
                                    NOT({ sequenceIsComplete = { sequenceName = "move1" } })
                                ),
                                sequence = {
                                    name = "move1",
                                    actions = {
                                        { move = { rangeFromTarget = const("5") } },
                                        { waitUntil = { condition = inRange(200) } },
                                        { castSpell = { spellId = { spellId = 200 } } },
                                        { wait = { duration = { inputDelay = {} } } },
                                        { castSpell = { spellId = { spellId = 400 } } },
                                        { waitUntil = { condition = inRange(100) } },
                                    },
                                },
                            },
                        },
                    },
                },
            },
        }, ctx({}))
        local held = "(toggle.movement&window.move1.up|(!action.strike.known|action.strike.in_range)|!window.move1.up)"
        assert.are.equal(
            lines({
                "actions=call_action_list,name=move_to_melee,if=(!action.strike.known|!action.strike.in_range)",
                "actions+=/big_hit,if=" .. held,
                "actions+=/strike,if=" .. held,
                "actions.move_to_melee=big_hit,if=window.move1.next.big_hit"
                    .. "&(toggle.movement&window.move1.up|action.big_hit.in_range)",
                "actions.move_to_melee+=/dot,if=window.move1.next.dot",
            }),
            text
        )
        assert.are.same({}, omitted)
        assert.are.same({
            "# Window: move1: steps big_hit, dot; on_deviation stay; evaluator talent.furious.enabled (the class registers it).",
            "# Movement: move_to_melee #1 reaches move_to_melee: big_hit; default: big_hit, strike",
        }, header)
    end)

    it("resetSequence is the window's loop; sequenceIsComplete elsewhere reads the window down", function()
        local seq = {
            action = {
                condition = { talentIsKnown = { talentId = { spellId = 950 } } },
                sequence = {
                    name = "HHA",
                    actions = {
                        { castSpell = { spellId = { spellId = 100 } } },
                        { castSpell = { spellId = { spellId = 100 } } },
                        { castSpell = { spellId = { spellId = 200 } } },
                    },
                },
            },
        }
        local done = { sequenceIsComplete = { sequenceName = "HHA" } }
        local text, omitted, _, header = apl.translate({
            priorityList = {
                { action = { resetSequence = { sequenceName = "HHA" }, condition = done } },
                seq,
                cast(400, done),
            },
        }, ctx({}))
        assert.are.equal(
            lines({
                "actions=strike,if=window.hha.next.strike",
                "actions+=/big_hit,if=window.hha.next.big_hit",
                "actions+=/dot,if=!window.hha.up",
            }),
            text
        )
        assert.are.same({ "default #1: resetSequence" }, omitted)
        assert.are.same({
            "# Window: hha: steps strike, strike, big_hit; loop; on_deviation stay; evaluator talent.cuts.enabled (the class registers it).",
        }, header)
    end)

    it("a sequence whose condition the belief cannot read is omitted, and so are its window's readers", function()
        local seq = {
            action = {
                condition = E,
                sequence = { name = "S", actions = { { castSpell = { spellId = { spellId = 100 } } } } },
            },
        }
        local text, omitted = apl.translate({
            priorityList = { seq, cast(400, { sequenceIsComplete = { sequenceName = "S" } }), cast(200) },
        }, ctx({ executePhase = "execute_phase" }))
        assert.are.equal("actions=big_hit", text)
        assert.are.same({
            "default #1: sequence s: its condition is not readable by the belief (execute_phase)",
            "default #2: reads window s, whose sequence was omitted",
        }, omitted)
    end)

    it("a sequence's condition on a choice setting is readable: a quoted value is no read (SET-D3 M3)", function()
        local seq = {
            action = {
                condition = NOT({ variableRef = { name = "Has judge" } }),
                sequence = { name = "S", actions = { { castSpell = { spellId = { spellId = 100 } } } } },
            },
        }
        local _, omitted, _, header = apl.translate(
            {
                valueVariables = { { name = "Has judge", value = const("true") } },
                priorityList = { seq, cast(200) },
            },
            ctx({
                choices = {
                    {
                        key = "judge",
                        values = { "none", "red" },
                        default = "none",
                        reads = { ["Has judge"] = { "red" } },
                    },
                },
            })
        )
        assert.are.same({}, omitted)
        assert.are.same({
            "# Window: s: steps strike; on_deviation stay; evaluator settings.judge='none' (the class registers it).",
        }, header)
    end)

    it("a double not over a bracket is the bracket; a not over and/or with one pushes inside (De Morgan)", function()
        local text = apl.translate({
            priorityList = {
                cast(100, NOT(NOT(cmp("OpGt", d, const("5"))))),
                cast(200, NOT(AND(cmp("OpGt", d, const("5")), stance))),
                cast(300, NOT(OR(cmp("OpLt", d, const("8")), stance))),
            },
        }, ctx({}))
        assert.are.equal(
            lines({
                "actions=strike,if=target.outside5",
                "actions+=/big_hit,if=(target.within5|!buff.stance.up)",
                "actions+=/roar,use_off_gcd=1,if=(target.outside8&!buff.stance.up)",
            }),
            text
        )
    end)

    it("Demonology-shaped: a bracket inside one grouped conjunction is reached; one inside an or is not", function()
        local text, _, _, header = apl.translate({
            priorityList = {
                move("5", AND(E, cmp("OpGt", d, const("5")))),
                cast(200, AND(E, cmp("OpLe", d, const("5")))),
                cast(400, OR(AND(E, cmp("OpLe", d, const("5"))), up)),
            },
        }, ctx({ executePhase = "execute_phase" }))
        assert.are.equal(
            lines({
                "actions=big_hit,if=execute_phase&(toggle.movement&(execute_phase&target.outside5)|target.within5)",
                "actions+=/dot,if=((execute_phase&target.within5)|buff.dot.up)",
            }),
            text
        )
        assert.are.same({ "# Movement: default #1 reaches default: big_hit" }, header)
    end)

    it("weave-shaped: the move back to the shoot spot reaches the shots (outside5 or a DB2 minimum range)", function()
        local spot = { max = { vals = { const("13.19"), const("11.67") } } } -- the hunters' "Shoot spot"
        local text, omitted, _, header = apl.translate({
            priorityList = {
                cast(100, cmp("OpLe", d, const("5"))),
                cast(500, cmp("OpGt", d, const("5"))),
                cast(400), -- no bracket: the recipe's DB2 range (5-35)
                { action = { groupReference = { groupName = "Weave" }, condition = E } },
            },
            groups = {
                {
                    name = "Weave",
                    actions = {
                        move("5", AND(cmp("OpGt", mh, const("0.5s")), cmp("OpGt", d, const("5")))),
                        { action = { move = { rangeFromTarget = spot } } },
                        cast(200),
                    },
                },
            },
        }, ctx({ executePhase = "execute_phase", ranges = { dot = { 5, 35 } } }))
        assert.are.equal( -- R51: weave #1's arm (the strike) before weave #2's (the shots), both where the call is
            lines({
                "actions=strike,if=target.within5",
                "actions+=/starfire,if=target.outside5",
                "actions+=/dot,if=target.outside5",
                "actions+=/strike,if=toggle.movement&(execute_phase&(mainhand_remains>0.5&target.outside5))",
                "actions+=/starfire,if=toggle.movement&execute_phase",
                "actions+=/dot,if=toggle.movement&execute_phase",
                "actions+=/call_action_list,name=weave,if=execute_phase",
                "actions.weave=big_hit",
            }),
            text
        )
        assert.are.same({ "weave #1: move", "weave #2: move" }, omitted)
        assert.are.same({
            "# Movement: weave #1 reaches default: strike",
            "# Movement: weave #2 reaches default: starfire, dot",
        }, header)
    end)
end)

-- Central fix 11: wowsims's OpDiv is division; the engine's script language takes `/` for division and `%` for modulo.
describe("a wowsims division", function()
    local div = cmp("OpGt", { math = { op = "OpDiv", lhs = const("7"), rhs = const("2") } }, const("3"))

    it("is written as /", function()
        local text = apl.translate({ priorityList = { cast(100, div) } }, ctx({}))
        assert.are.equal("actions=strike,if=(7/2)>3", text)
    end)

    it("runs as division through the engine (7 / 2 > 3; modulo would be 1)", function()
        local headless = require("Game.harness.headless")
        local ww = require("Forever.helpers.warrior_world")
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        local t = H.ctl.now + 0.2
        assert(headless.cycle(H, t))
        local cond = apl.translate({ priorityList = { cast(100, div) } }, ctx({})):match(",if=(.*)$")
        H.Hekili.DB.profile.packs[ww.PACK].lists = {
            default = { { enabled = true, action = "berserker_stance", criteria = cond } },
        }
        H.Hekili:LoadScripts()
        local out = H.Hekili.Engine.Output.Primary
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        assert(headless.cycle(H, t + 0.2))
        assert.are.same({}, H.errors)
        assert.are.equal("berserker_stance", out.recs[1] and out.recs[1].actionName)
    end)
end)

-- Re-pin plan Task 8b (spec §3, §3a; rulings R6, R14): the ranged auto-shot clock (C7) and the time since the last
-- swing or shot in `remains` form, so the recheck parser's decreasing-clock branches (Engine/Sim/Scripts.lua)
-- forecast it.
describe("the wowsims APL translator's auto-attack clocks", function()
    local rngSince = { autoTimeSinceLast = { autoType = "RangedAuto" } }
    local mhSince = { autoTimeSinceLast = { autoType = "MainHandAuto" } }
    local function run(entries)
        return apl.translate({ priorityList = entries }, ctx({}))
    end

    it("writes a comparison on the time since the last swing or shot in remains form, either side", function()
        local text, omitted = run({
            cast(100, cmp("OpLt", rngSince, const("0.1s"))),
            cast(200, cmp("OpLt", mhSince, const("0.2s"))),
            cast(300, cmp("OpLe", mhSince, { math = { op = "OpAdd", lhs = const("0s"), rhs = const("0.3s") } })),
            cast(400, cmp("OpGt", const("0.2s"), mhSince)),
            cast(500, cmp("OpGe", rngSince, const("1s"))),
        })
        assert.are.equal(
            table.concat({
                "actions=strike,if=ranged_remains>ranged_speed-0.1",
                "actions+=/big_hit,if=mainhand_remains>mainhand_speed-0.2",
                "actions+=/roar,use_off_gcd=1,if=mainhand_remains>=mainhand_speed-(0+0.3)",
                "actions+=/dot,if=mainhand_remains>mainhand_speed-0.2",
                "actions+=/starfire,if=ranged_remains<=ranged_speed-1",
            }, "\n"),
            text
        )
        assert.are.same({}, omitted)
    end)

    it("keeps the time since as a difference inside math", function()
        local text = run({
            cast(100, cmp("OpGt", { math = { op = "OpAdd", lhs = rngSince, rhs = const("1s") } }, const("2s"))),
        })
        assert.are.equal("actions=strike,if=((ranged_speed-ranged_remains)+1)>2", text)
    end)

    local rngNext = { autoTimeToNext = { autoType = "RangedAuto" } }
    it("reads the next Auto Shot as ranged_remains and the ranged swing time as ranged_speed", function()
        local text, omitted = run({
            cast(100, cmp("OpGt", rngNext, const("0.5s"))),
            cast(200, cmp("OpGe", rngNext, { autoSwingTime = { autoType = "Ranged" } })),
        })
        assert.are.equal(
            "actions=strike,if=ranged_remains>0.5\nactions+=/big_hit,if=ranged_remains>=ranged_speed",
            text
        )
        assert.are.same({}, omitted)
    end)

    -- spec §3a: a variable the recipe's `windowVars` names reads its window: the time since is the window's elapsed
    it(
        "reads a recipe windowVars variable's time since from its window, the same comparison elsewhere on the clock",
        function()
            local rotation = {
                valueVariables = { { name = "Just shot", value = cmp("OpLt", rngSince, const("0.1s")) } },
                priorityList = {
                    cast(100, { variableRef = { name = "Just shot" } }),
                    cast(200, cmp("OpLt", rngSince, const("0.1s"))),
                },
            }
            local r = { focus = {}, windowVars = { ["Just shot"] = "weave" } }
            local text, omitted = apl.translate(rotation, ctx(r))
            assert.are.equal(
                "actions=strike,if=(window.weave.up&window.weave.elapsed<0.1)\n"
                    .. "actions+=/big_hit,if=ranged_remains>ranged_speed-0.1",
                text
            )
            assert.are.same({}, omitted)
            -- a threshold of 0 (wowsims's input delay, 0 here) is `elapsed<0`: never true, folded false
            rotation.valueVariables[1].value = cmp("OpLt", rngSince, { inputDelay = {} })
            rotation.priorityList[2] = cast(200, OR({ variableRef = { name = "Just shot" } }, ready))
            text, omitted = apl.translate(rotation, ctx(r))
            assert.are.equal("actions=big_hit,if=cooldown.big_hit.ready", text)
            assert.are.same({ "default #1: never" }, omitted)
        end
    )

    -- The converted weave build (re-pin e5a9cd2a2d's bm_weave.siml, kept as a fixture: the build and its Beast Mastery
    -- (wowsims.com) pack are retired, L1154), its timing variables read by
    -- a line each: "Windup close" on the ranged clock (the time since inside math as speed - remains), "Just shot"
    -- from the weave window (the recipe's windowVars; folded false at input delay 0), and "Weave fits" on the clocks:
    -- its "Weave done" keeps its timing addends, the walk times (yards over the run speed) drop alone (R17 refined).
    -- No walk term reaches the text; the build's waits and waitUntils give no line -- (decision 9).
    it("translates bm_weave's timing variables on the clocks and the window, no walk term, no wait line", function()
        local json = require("dkjson")
        local f = assert(io.open("tests/Forever/fixtures/hunter_bm_weave_e5a9cd2a2d.build.json", "rb"))
        local player = json.decode(f:read("*a")).player
        f:close()
        -- the retired recipe's translation fields (tools/wowsims/specs/hunter_beast_mastery.lua at e5a9cd2a2d)
        local r = {
            class = "HUNTER",
            pack = "Beast Mastery (wowsims.com)",
            spec = "beast_mastery",
            name = "Beast Mastery",
            map = {},
            focus = { raptor_strike = 1, hunters_mark = 2, serpent_sting = 1 },
            ranges = {
                raptor_strike = { 0, 5 },
                mongoose_bite = { 0, 5 },
                strider_kick = { 0, 5 },
                wing_clip = { 0, 5 },
                arcane_shot = { 8, 35 },
                multi_shot = { 8, 35 },
                serpent_sting = { 8, 35 },
            },
            leveling = { "arcane_shot,if=!action.summon_hawk.known&target.outside8" },
            levelingFirst = { "call_pet,if=!pet_out&!pet.dead&!talent.lone_wolf.enabled", "revive_pet,if=pet.dead" },
        }
        local set = require("Forever.helpers.engine").abilitySet(r.class)
        set.sharedSettings, set.kicks = nil, nil -- rules 25 and 28's shared lines: their own tests
        local rotation = { valueVariables = player.rotation.valueVariables, priorityList = {} }
        for _, name in ipairs({ "Windup close", "Just shot", "Weave fits" }) do
            rotation.priorityList[#rotation.priorityList + 1] = {
                action = {
                    castSpell = { spellId = { spellId = 14287 } },
                    condition = { variableRef = { name = name } },
                },
            }
        end
        -- the recipe's open line wants its raptor_strike; its leveling line (BM's Arcane Shot below Summon Hawk, Task 19)
        -- is not one of the three timing lines under test, nor is its `guard` (a move entry of the full APL; CN12 refuses
        -- a guard key that names nothing), nor are its leading pet lines (levelingFirst, L1059)
        local lines = setmetatable({ extra = {}, leveling = {}, levelingFirst = {}, guard = {} }, { __index = r })
        local text = apl.translate(rotation, apl.context(set, lines, nil, player))
        assert.are.equal(
            table.concat({
                -- x4-racials: a Hunter's defensive racials lead every pack (rule 13; their own test)
                "actions=stoneform,if=health.known&health.pct<=settings.stoneform_health",
                "actions+=/shatter_curse,if=health.known&health.pct<=settings.shatter_curse_health",
                "actions+=/arcane_shot,if=(ranged_remains<=0|ranged_remains>=(ranged_speed-(ranged_speed-ranged_remains)))",
                -- 0.7 re-pin (e5a9cd2a2d, acc6bcb5f8's weave): "Weave fits" no longer carries the walk and swing addends; the
                -- variable keeps its ranged clock term alone
                "actions+=/arcane_shot,if=ranged_remains>ranged_speed-0",
            }, "\n"),
            text
        )
        -- "Just shot" at input delay 0 is `elapsed<0`, never true: folded false, so its line is omitted (never)
        local full, omitted = apl.translate(player.rotation, apl.context(set, r, nil, player))
        assert.is_falsy(full:find("wait", 1, true), full)
        local waits = 0
        for _, o in ipairs(omitted) do
            waits = waits + ((o:find(": wait$") or o:find(": waitUntil$")) and 1 or 0)
        end
        assert.is_true(waits > 0)
    end)
end)

-- CN2 (.siml recipes, L141): upstream moved the Paladin APLs to .apl.siml (2fe0846044). export.lua turns a .siml file
-- into protojson with the CLI's `siml parse -json` (its `siml` step; a recipe `apl` path is CN1's); the translator then
-- reads the request's rotation as it reads a JSON APL. The fixtures are upstream/master 4b0030a44b's
-- ui/specs/paladin/{retribution,protection}/apls/default.apl.siml through a CLI built at that commit (the pin's CLI
-- cannot parse them); Retribution's is a4bb3482df's (wowsims_siml_paladin_retribution_a4bb.apl.json, re-pin RP-PAL,
-- through the CLI built at that pin: its request's build, builds/unsealed_wrath.siml, carries the same list). SIML writes no `rank` fields; the translator ignores ranks
-- (rule 5), so the pack is the same.
describe("the wowsims APL translator on a .siml-parsed APL", function()
    local json = require("dkjson")
    local function slurp(path)
        local f = assert(io.open(path, "rb"))
        local s = f:read("*a")
        f:close()
        return s
    end
    for _, spec in ipairs({ "paladin_retribution", "paladin_protection" }) do
        it(spec .. "'s upstream .apl.siml translates as the checked-in request's JSON APL", function()
            local r = dofile("tools/wowsims/specs/" .. spec .. ".lua")
            local set = require("Forever.helpers.engine").abilitySet(r.class)
            local log = slurp("tests/Forever/wowsims/" .. spec .. ".log")
            local req = json.decode(slurp("tests/Forever/wowsims/" .. spec .. ".json"))
            local player = req.raid.parties[1].players[1]
            local tank = apl.isTank(req) -- as dry.lua translates it: a tank gets rule 13 lines (Protection guards one)
            local want = { apl.translate(player.rotation, apl.context(set, r, log, player, req.encounter, tank)) }
            -- Retribution at the pin reads its a4bb fixture
            local fixture = spec == "paladin_retribution" and spec .. "_a4bb" or spec
            local siml = json.decode(slurp("tests/Forever/fixtures/wowsims_siml_" .. fixture .. ".apl.json"))
            assert.are.equal("TypeAPL", siml.type)
            local got = { apl.translate(siml, apl.context(set, r, log, player, req.encounter, tank)) }
            assert.are.same(want, got)
        end)
    end
end)

-- CN3 (L124): upstream 60b9eec562 gates the Warlocks' curse group on `warlockIsAssignedCurse` (sim/warlock/apl_values.go:
-- the option equals the value's curseType). That is rule 16's `is` value: a recipe whose `select` names it as `is`
-- translates the group; one that does not (every Warlock recipe at the pin) omits the line, leaving the group empty.
-- The group below is upstream/master 4b0030a44b's demo_fire_brand.build.json "Single/Multi Target Curse Logic" #1.
describe("the wowsims APL translator on the Warlocks' assigned-curse check", function()
    it("translates warlockIsAssignedCurse once the recipe's select names it `is`", function()
        local rotation = {
            priorityList = { { action = { groupReference = { groupName = "Single/Multi Target Curse Logic" } } } },
            groups = {
                {
                    name = "Single/Multi Target Curse Logic",
                    actions = {
                        {
                            action = {
                                castWarlockAssignedCurse = {},
                                condition = {
                                    ["and"] = {
                                        vals = {
                                            { ["not"] = { val = { warlockAssignedCurseIsActive = {} } } },
                                            {
                                                ["not"] = {
                                                    val = { warlockIsAssignedCurse = { curseType = "NoCurse" } },
                                                },
                                            },
                                        },
                                    },
                                },
                            },
                        },
                    },
                },
            },
        }
        local r = dofile("tools/wowsims/specs/warlock_demonology.lua")
        local set = require("Forever.helpers.engine").abilitySet(r.class)
        set.sharedSettings, set.kicks = nil, nil -- rules 25 and 28's shared lines: their own tests
        local player = { warlock = { options = { classOptions = {} } } } -- the zero value, Elements
        r.extra, r.guard = nil, nil -- the filler lines anchor on the shipped list's last Life Tap, not in this one
        r.select.castWarlockAssignedCurse.is = nil -- the shipped recipes name it now (CN3, the 0.7 re-pin): drop it for the "before"
        local before, omitted = apl.translate(rotation, apl.context(set, r, nil, player))
        assert.are.equal("", before)
        assert.are.same({
            "single_multi_target_curse_logic #1: warlockIsAssignedCurse",
            "default: empty group single_multi_target_curse_logic",
        }, omitted)
        r.select.castWarlockAssignedCurse.is = "warlockIsAssignedCurse"
        local text, none = apl.translate(rotation, apl.context(set, r, nil, player))
        assert.are.same({}, none)
        local up = "(settings.assigned_curse='elements'&debuff.curse_of_the_elements.up)"
            .. "|(action.curse_of_recklessness.known&settings.assigned_curse='recklessness'&debuff.curse_of_recklessness.up)"
            .. "|(action.curse_of_weakness.known&settings.assigned_curse='weakness'&debuff.curse_of_weakness.up)"
        assert.are.equal(
            "actions=call_action_list,name=single_multi_target_curse_logic\n"
                .. "actions.single_multi_target_curse_logic=curse_of_the_elements,focus=2,"
                .. "if=settings.assigned_curse='elements'&(!("
                .. up
                .. ")&!(settings.assigned_curse='nocurse'))",
            (text:gsub("\nactions%.single_multi_target_curse_logic%+=/.*", ""))
        )
    end)
end)

-- CN12: a recipe `guard`, `requires` or `windowVars` key that names nothing raises, as `condition` does. Upstream
-- renamed the hunters' weave entries ("weave #6" is gone; "Just shot" became 'shot_since_swing' in
-- weave_common.apl.siml at 4b0030a44b), so a re-export would otherwise drop the guard and the window read silently.
describe("the wowsims APL translator's recipe keys", function()
    local rotation = { priorityList = { cast(100) } }
    it("refuses a guard key no line or move entry has", function()
        assert.has_error(function()
            apl.translate(rotation, ctx({ guard = { ["weave #6"] = "window.weave.up" } }))
        end, "guard: no weave #6 line")
        assert.has_error(function()
            apl.translate(rotation, ctx({ guard = { strike = "buff.fury.up", nope = "x" } }))
        end, "guard: no nope line")
    end)
    it("refuses a requires key no line has", function()
        assert.has_error(function()
            apl.translate(rotation, ctx({ requires = { nope = "furious" } }))
        end, "requires: no nope line")
    end)
    -- fix round 1 (review I2, probes P3-P5): the error means only "the APL has no entry of that name"; an entry that
    -- exists but is omitted (folds false, hidden, an unsupported node) matches its key
    it("matches a guard or requires key whose entry exists but is omitted", function()
        local never = AND(ready, const("false"))
        for _, e in ipairs({
            cast(200, never), -- P3: its condition folds false
            { hide = true, action = { castSpell = { spellId = { spellId = 200 } } } }, -- P4: hidden
            cast(200, { brandNewValue = {} }), -- P5: a node the translator does not know
        }) do
            for _, r in ipairs({ { guard = { big_hit = "buff.fury.up" } }, { requires = { big_hit = "furious" } } }) do
                local text = apl.translate({ priorityList = { cast(100), e } }, ctx(r))
                assert.are.equal("actions=strike", text)
            end
        end
    end)

    -- review I2: rule 16's select lines take a guard on a candidate, as every other cast line does
    it("appends a guard to a select candidate's line", function()
        local r = {
            guard = { dot = "buff.fury.up" },
            select = {
                castAssigned = {
                    setting = "pick",
                    option = "pickOption",
                    zero = "Elements",
                    candidates = { Elements = "dot", NoCurse = false },
                },
            },
        }
        local text = apl.translate(
            { priorityList = { { action = { castAssigned = {} } } } },
            ctx(r, { warlock = { options = { classOptions = {} } } })
        )
        assert.are.equal("actions=dot,if=settings.pick='elements'&buff.fury.up", text)
    end)

    -- review M1 (probe P1): a recipe condition on an action cast only inside a group
    it("finds a condition's cast line inside a group", function()
        local text = apl.translate({
            priorityList = { { action = { groupReference = { groupName = "G" } } } },
            groups = { { name = "G", actions = { cast(200) } } },
        }, ctx({ condition = { big_hit = "rage.lo>40" } }))
        assert.are.equal("actions=call_action_list,name=g\nactions.g=big_hit,if=rage.lo>40", text)
    end)

    it("refuses a windowVars variable nothing reads", function()
        assert.has_error(function()
            apl.translate(rotation, ctx({ windowVars = { ["Just shot"] = "weave" } }))
        end, "windowVars: no Just shot read")
    end)
end)

describe("the wowsims APL translator's second-lane reads (CN14, CN16, the travel-time fold)", function()
    local function spell(k, id)
        return { [k] = { spellId = { spellId = id } } }
    end
    local function one(cond, player, encounter, recipe)
        return apl.translate({ priorityList = { cast(100, cond) } }, ctx(recipe or {}, player, encounter))
    end
    local inRange = spell("spellInRange", 100)
    local FACING = "frontOfTarget is the request's in-front setting (behind the target); the client gives no facing."

    -- CN16 (rogue-1.md): Ghostly Strike's `not frontOfTarget | Dirty Deeds Known`
    it("frontOfTarget folds to the request's inFrontOfTarget (absent: false, behind), noted", function()
        local text, omitted, _, header = one(AND(NOT({ frontOfTarget = {} }), inRange))
        assert.are.equal("actions=strike,if=action.strike.in_range", text)
        assert.are.same({}, omitted)
        assert.are.same({ "# Deviation: default #1: " .. FACING }, header)
        local text2, omitted2 = one(AND(NOT({ frontOfTarget = {} }), inRange), { inFrontOfTarget = true })
        assert.are.equal("", text2)
        assert.are.same({
            "default #1: never: frontOfTarget is the request's in-front setting (in front of the target);"
                .. " the client gives no facing.",
        }, omitted2)
        local _, _, _, header3 = one(AND({ frontOfTarget = {} }, inRange), { inFrontOfTarget = true })
        assert.are.same({
            "# Deviation: default #1: frontOfTarget is the request's in-front setting (in front of the target);"
                .. " the client gives no facing.",
        }, header3)
    end)

    -- CN16 (warrior-2.md): Fury #15's Spearing Strike weave for Dragonkin or Giants
    it("targetIsMobType folds against the request's target mob type, noted; no encounter: unknown", function()
        local enc = { targets = { { mobType = "MobTypeGiant" } } }
        local dragon = { targetIsMobType = { mobType = "MobTypeDragonkin" } }
        local giant = { targetIsMobType = { mobType = "MobTypeGiant" } }
        local text, omitted, _, header = one(AND(OR(dragon, giant), inRange), nil, enc)
        assert.are.equal("actions=strike,if=action.strike.in_range", text)
        assert.are.same({}, omitted)
        assert.are.same({
            "# Deviation: default #1: targetIsMobType is the request's target type (giant); the client's creature"
                .. " type is not read.",
        }, header)
        local text2, omitted2 = one(AND(OR(dragon, giant), inRange), nil, {
            targets = { { mobType = "MobTypeMechanical" } },
        })
        assert.are.equal("", text2)
        assert.are.same({
            "default #1: never: targetIsMobType is the request's target type (mechanical); the client's"
                .. " creature type is not read.",
        }, omitted2)
        local text3, omitted3 = one(AND(dragon, inRange)) -- protojson's zero: MobTypeUnknown
        assert.are.equal("", text3)
        assert.are.same({ "default #1: never" }, omitted3)
    end)

    it("a recipe's readMobType reads targetIsMobType from the client", function()
        local dragon = { targetIsMobType = { mobType = "MobTypeDragonkin" } }
        local text, omitted, _, header =
            one(AND({ ["not"] = { val = dragon } }, inRange), nil, nil, { readMobType = true })
        assert.are.equal("actions=strike,if=(!(target.creature_type='dragonkin')&action.strike.in_range)", text)
        assert.are.same({}, omitted)
        assert.are.same({}, header)
        local _, omitted2 = one({ targetIsMobType = {} }, nil, nil, { readMobType = true }) -- protojson's zero: no type to read
        assert.are.same({ "default #1: mobType nil" }, omitted2)
    end)

    -- RP-0 (owner 2026-11-28, L2035): Feral/Guardian's bleed-immune branches at the 1.0.0 pin keep upstream's logic
    it("targetIsBleedImmune is the spec setting bleed_immune, noted; another target's is unsupported", function()
        local text, omitted, _, header = one(AND(NOT({ targetIsBleedImmune = {} }), inRange))
        assert.are.equal("actions=strike,if=(!settings.bleed_immune&action.strike.in_range)", text)
        assert.are.same({}, omitted)
        assert.are.same({
            "# Deviation: default #1: targetIsBleedImmune is the spec setting bleed_immune (default off: /hek set"
                .. " spec bleed_immune); the client gives no immunity.",
        }, header)
        local _, omitted2 = one({ targetIsBleedImmune = { targetUnit = { type = "Player" } } })
        assert.are.same({ "default #1: targetIsBleedImmune of Player" }, omitted2)
    end)

    -- Q3 ruling A (L2339): Survival's weave move `shot_since_swing and hunter_weave_window`
    it("hunterWeaveWindow is true while the request sends missedWeaves 0 (absent), noted; else it raises", function()
        local weave = AND({ hunterWeaveWindow = {} }, inRange)
        local function hunter(missed)
            return { hunter = { options = { classOptions = { missedWeaves = missed, ammo = "ThoriumHeadedArrow" } } } }
        end
        local WEAVE = "# Deviation: default #1: hunterWeaveWindow is every weave window taken: wowsims rolls a share"
            .. " of missed weave windows (Weaves Made, 90% by default); here every window is offered, and the request"
            .. " sends missedWeaves 0."
        for _, player in ipairs({ {}, hunter(nil), hunter(0) }) do
            local text, omitted, _, header = one(weave, player)
            assert.are.equal("actions=strike,if=action.strike.in_range", text)
            assert.are.same({}, omitted)
            assert.are.same({ WEAVE }, header)
        end
        -- a plain string, not unsupported()'s table: a move's condition would swallow that as "reaches nothing"
        assert.has_error(
            function()
                one(weave, hunter(0.1))
            end,
            "hunterWeaveWindow: the request sends missedWeaves 0.1; only 0 translates (Q3 ruling A, every weave window taken)"
        )
    end)

    -- Q3 ruling A: the guard reads the requests that are sent (the *.build.json are upstream's builds, 0.1 at 4348258107)
    it("the five checked-in Hunter requests send no missed weave windows; 0.1 makes Survival's raise", function()
        local json = require("dkjson")
        local sent, survival = {}, nil
        for _, spec in ipairs({
            "hunter_beast_mastery_turret",
            "hunter_marksmanship_turret",
            "hunter_survival",
            "hunter_survival_melee",
            "hunter_survival_turret",
        }) do
            local f = assert(io.open("tests/Forever/wowsims/" .. spec .. ".json", "rb"))
            local req = json.decode(f:read("*a"))
            f:close()
            local o = req.raid.parties[1].players[1].hunter.options.classOptions
            sent[#sent + 1] = spec .. "=" .. tostring(o.missedWeaves or 0)
            survival = spec == "hunter_survival" and req or survival
        end
        assert.are.same({
            "hunter_beast_mastery_turret=0",
            "hunter_marksmanship_turret=0",
            "hunter_survival=0",
            "hunter_survival_melee=0",
            "hunter_survival_turret=0",
        }, sent)
        -- the real request and recipe (the weave move reads the value), its sent value 0.1 in memory
        local r = assert(loadfile("tools/wowsims/export.lua"))().recipe("hunter_survival")
        local set = require("Forever.helpers.engine").abilitySet(r.class)
        local player = survival.raid.parties[1].players[1]
        player.hunter.options.classOptions.missedWeaves = 0.1
        assert.has_error(
            function()
                apl.translate(
                    player.rotation,
                    apl.context(set, r, nil, player, survival.encounter, apl.isTank(survival))
                )
            end,
            "hunterWeaveWindow: the request sends missedWeaves 0.1; only 0 translates (Q3 ruling A, every weave window taken)"
        )
    end)

    -- CN14 (lane-warlock-report.md): Affliction's Siphon Life `not spellIsChanneling(Wrack)`
    it("spellIsChanneling is the ability's channeling for a channeled spell, false otherwise, guarded", function()
        assert.are.equal(
            "actions=strike,if=(!action.drain.known|!action.drain.channeling)",
            (one(NOT(spell("spellIsChanneling", 700))))
        )
        local text = apl.translate({ priorityList = { cast(700, spell("spellIsChanneling", 700)) } }, ctx({}))
        assert.are.equal("actions=drain,if=action.drain.channeling", text)
        assert.are.equal("actions=strike", (one(NOT(spell("spellIsChanneling", 500))))) -- a hard cast: never
        assert.are.equal("actions=strike", (one(NOT(spell("spellIsChanneling", 100))))) -- an instant: never
        local text2, omitted = one(spell("spellIsChanneling", 999))
        assert.are.equal("actions=strike", text2)
        assert.are.same({ "default #1: dropped the unresolved spell 999 (its branch only)" }, omitted)
    end)

    -- L1748 (owner: "if wowsims cuts channels, we should too"): Evocation's 99% mana clip, Wrack's two-tick clips
    it("a channelSpell's interruptIf is the line's interrupt_if; its ticks read only there", function()
        local function channel(ci, cond, recast)
            local e =
                { action = { channelSpell = { spellId = { spellId = 700 }, interruptIf = ci, allowRecast = recast } } }
            e.action.condition = cond
            return apl.translate({ priorityList = { e } }, ctx({}))
        end
        local mana = cmp("OpGe", { currentManaPercent = {} }, const("99%"))
        local ticks = spell("spellChanneledTicks", 700)
        assert.are.equal("actions=drain,interrupt_if=mana.pct_lo>=99", channel(mana))
        assert.are.equal(
            "actions=drain,interrupt_if=floor(5-5*channel_remains/action.drain.cast+0.01)>=2,if=(!action.big_hit.known|cooldown.big_hit.ready)",
            channel(cmp("OpGe", ticks, const("2")), { spellIsReady = { spellId = { spellId = 200 } } })
        )
        assert.are.equal("actions=drain,interrupt_if=1", channel(const("true"))) -- wowsims: cut at every check
        assert.are.equal("actions=drain", channel(const("false")))
        assert.are.equal("actions=drain", channel(nil)) -- none: wowsims's plain cast
        -- an interruptIf the fork cannot read keeps the line and drops the clip, noted
        local text, omitted, _, header = channel({ currentHealthPercent = {} })
        assert.are.equal("actions=drain", text)
        assert.are.same({}, omitted)
        assert.are.same({
            "# Deviation: default #1: the channel's interruptIf is not carried (currentHealthPercent); it runs to"
                .. " its end.",
        }, header)
        local _, _, _, header2 = channel(mana, nil, true)
        assert.are.same({
            "# Deviation: default #1: allowRecast is not carried: the engine never cuts a channel to recast it.",
        }, header2)
        -- the ticks of the running channel: no channel outside an interruptIf (the line goes, rule 2)
        local text3, omitted3 = one(cmp("OpGe", ticks, const("2")))
        assert.are.equal("", text3)
        assert.are.same({ "default #1: spellChanneledTicks outside a channel's interruptIf" }, omitted3)
    end)

    -- the travel fold puts Shadow Bolt in Affliction's precombat: its per-occurrence tiers are the role lines'
    it("a recipe's per-occurrence focus tiers count the rotation's lines, not a pre-pull one", function()
        local pre = cast(200)
        pre.doAtValue = const("-1s")
        local text = apl.translate(
            { prepullActions = { pre }, priorityList = { cast(200), cast(100), cast(200) } },
            ctx({ focus = { big_hit = { 1, 2 } } })
        )
        assert.are.equal(
            "actions.precombat=big_hit\nactions=big_hit,focus=1\nactions+=/strike\nactions+=/big_hit,focus=2",
            text
        )
    end)

    -- Enhancement's AoE line reads Stormstrike's debuff (17364), which the Shaman kit does not register: the ID resolves
    -- to the ability's key, and `debuff.stormstrike.up` was an unknown aura (shaman_spec's registered-names check)
    it("reads an aura through an ability's key only where the kit registers that aura; else rule 12's nil", function()
        local function on(id)
            return { auraIsActive = { auraId = { spellId = id }, sourceUnit = { type = "CurrentTarget" } } }
        end
        local text, omitted = one(AND(on(200), inRange))
        assert.are.equal("actions=strike,if=action.strike.in_range", text)
        assert.are.same({ "default #1: dropped the unresolved aura 200 (its branch only)" }, omitted)
        assert.are.equal("actions=strike,if=(!action.dot.known|debuff.dot.up)", (one(on(400)))) -- dot: both
        -- a recipe's `auras` false: the sim never registers it, and the note says so
        local text2, omitted2 =
            apl.translate({ priorityList = { cast(100, AND(on(200), inRange)) } }, ctx({ auras = { [200] = false } }))
        assert.are.equal(text, text2)
        assert.are.same({
            "default #1: dropped the read of aura 200: wowsims never registers it (its branch only, as in wowsims)",
        }, omitted2)
        -- and over an aura the kit registers under that ID (`dot`)
        local text3, omitted3 =
            apl.translate({ priorityList = { cast(100, AND(on(400), inRange)) } }, ctx({ auras = { [400] = false } }))
        assert.are.equal(text, text3)
        assert.are.same({
            "default #1: dropped the read of aura 400: wowsims never registers it (its branch only, as in wowsims)",
        }, omitted3)
    end)

    -- translator-5.md: Fury #29's Bloodrage (MeleeAuto) and Enhancement's AoE Chain Lightning (AnyAuto)
    it(
        "autoTimeToNext MeleeAuto / AnyAuto is the min of the kit's hand clocks (AnyAuto: and its ranged one)",
        function()
            local function auto(t)
                return cmp("OpGt", { autoTimeToNext = { autoType = t } }, const("0.5s"))
            end
            local c = ctx({})
            c.set.stateExprs = { mainhand_remains = true, offhand_remains = true }
            local function at(t)
                return (apl.translate({ priorityList = { cast(100, auto(t)) } }, c))
            end
            assert.are.equal("actions=strike,if=min(mainhand_remains,offhand_remains)>0.5", at("MeleeAuto"))
            assert.are.equal("actions=strike,if=min(mainhand_remains,offhand_remains)>0.5", at("AnyAuto")) -- no ranged clock
            c.set.stateExprs.ranged_remains = true
            assert.are.equal(
                "actions=strike,if=min(mainhand_remains,offhand_remains,ranged_remains)>0.5",
                at("AnyAuto")
            )
            c.set.stateExprs = { mainhand_remains = true } -- a kit with no off-hand clock: unsupported, as before
            local text, omitted = apl.translate({ priorityList = { cast(100, auto("MeleeAuto")) } }, c)
            assert.are.equal("", text)
            assert.are.same({ "default #1: autoTimeToNext MeleeAuto: the kit has no offhand_remains" }, omitted)
        end
    )

    -- translator-2.md: the Warlocks' `-0.9 * (cast + travel)` pre-pull opener
    it("a doAtValue folds a spell's travel time as the request's distance over the kit's velocity", function()
        local function at(id, v)
            local e = cast(id)
            e.doAtValue = v
            return e
        end
        local opener = {
            math = {
                op = "OpMul",
                lhs = {
                    math = { op = "OpAdd", lhs = spell("spellCastTime", 800), rhs = spell("spellTravelTime", 800) },
                },
                rhs = const("-0.9"),
            },
        }
        local rot = {
            prepullActions = {
                at(200, const("-2.5s")), -- between: -(2.5 + 20/20) * 0.9 = -3.15 at 20 yd, -2.25 at 0 yd
                at(800, opener),
                at(100, { math = { op = "OpMul", lhs = spell("spellTravelTime", 100), rhs = const("-1") } }),
            },
        }
        local text, omitted, _, header = apl.translate(rot, ctx({}, { distanceFromTarget = 20 }))
        assert.are.equal(
            table.concat({
                "actions.precombat=bolt,if=action.bolt.time_since>action.bolt.travel_time", -- rule 1's travel guard (L504)
                "actions.precombat+=/big_hit",
                "actions.precombat+=/strike", -- no velocity: wowsims's 0 s travel, at the pull
            }, "\n"),
            text
        )
        assert.are.same({}, omitted)
        assert.are.same({
            "# Deviation: precombat #2: the pre-pull time uses the kit's base cast time; wowsims uses the hasted cast.",
        }, header)
        local c = ctx({}, { distanceFromTarget = 20 })
        c.set.abilities.bolt.flightTime = 0.5 -- a kit flight time wins over distance / velocity
        assert.are.equal( -- -(2.5 + 0.5) * 0.9 = -2.7: still before big_hit's -2.5
            "actions.precombat=bolt,if=action.bolt.time_since>action.bolt.travel_time\nactions.precombat+=/big_hit\nactions.precombat+=/strike",
            (apl.translate(rot, c))
        )
        c.set.abilities.bolt.flightTime = 0 -- -(2.5 + 0) * 0.9 = -2.25: after big_hit (distance / velocity unused)
        assert.are.equal(
            "actions.precombat=big_hit\nactions.precombat+=/bolt\nactions.precombat+=/strike",
            (apl.translate(rot, c))
        )
        c.set.abilities.bolt.flightTime = nil
        assert.are.equal( -- protojson omits a 0 distance: the travel time is 0 (in game the bolt still flies)
            "actions.precombat=big_hit\nactions.precombat+=/bolt,if=action.bolt.time_since>action.bolt.travel_time\nactions.precombat+=/strike",
            (apl.translate(rot, ctx({})))
        )
    end)
end)

-- Option D (owner 2026-11-11): wowsims's target logic on Recommend Target Swaps. Rule 20: a NextTarget changeTarget
-- on "X up here and not on every target" after a cast of X is that cast's cycle_targets=1; rule 17 (maxDots > 1):
-- cycle_targets with max_cycle_targets; rule 21: a cast on another target (Target index > 0) is other_target=1; CN4's
-- auraIsActiveOnAnyTarget is the belief's count, active_dot.
describe("the wowsims APL translator's target swaps (option D)", function()
    local up = { dotIsActive = { spellId = { spellId = 400 } } }
    local all = { dotIsActiveOnAllTargets = { spellId = { spellId = 400 } } }
    local many = cmp("OpGt", { numberTargets = {} }, const("1"))
    local function swap(cond, kind)
        return { action = { changeTarget = { newTarget = { type = kind or "NextTarget" } }, condition = cond } }
    end
    local CYCLE = "# Cycle: default #2 changeTarget -> #1 dot: cycle_targets=1 (shown with Recommend Target Swaps on)"

    it("rule 20: absorbs the swap after a cast of the DoT into that cast's cycle_targets=1", function()
        local text, omitted, _, header = apl.translate({
            priorityList = { cast(400, NOT(up)), swap(AND(up, NOT(all), many)), cast(100) },
        }, ctx({}))
        assert.are.equal("actions=dot,cycle_targets=1,if=!debuff.dot.up\nactions+=/strike", text)
        assert.are.same({}, omitted)
        assert.are.same({ CYCLE }, header)
    end)

    it("rule 20: absorbs a select's swap (active, activeAll) into every candidate line", function()
        local r = {
            select = {
                castAssigned = {
                    setting = "pick",
                    option = "pickOption",
                    zero = "Elements",
                    candidates = { Elements = "dot", Weakness = "strike", NoCurse = false },
                    active = "assignedIsActive",
                    activeAll = "assignedIsActiveOnAllTargets",
                    is = "isAssigned",
                },
            },
        }
        local text, omitted, _, header = apl.translate({
            priorityList = {
                { action = { castAssigned = {} } },
                swap(AND({ assignedIsActive = {} }, NOT({ assignedIsActiveOnAllTargets = {} }), many)),
            },
        }, ctx(r, { warlock = { options = { classOptions = {} } } }))
        assert.are.equal(
            "actions=dot,cycle_targets=1,if=settings.pick='elements'\n"
                .. "actions+=/strike,cycle_targets=1,if=settings.pick='weakness'",
            text
        )
        assert.are.same({}, omitted)
        assert.are.same(
            "# Cycle: default #2 changeTarget -> #1 dot, strike: cycle_targets=1 (shown with Recommend Target Swaps on)",
            header[2]
        )
    end)

    it("rule 20: names the swap's other terms in one deviation line", function()
        local fury = { auraIsActive = { auraId = { spellId = 900 } } }
        local long = cmp("OpGt", { remainingTime = {} }, { dotBaseDuration = { spellId = { spellId = 400 } } })
        local _, omitted, _, header = apl.translate({
            priorityList = { cast(400, NOT(up)), swap(AND(up, NOT(all), OR(fury, NOT(many)), long)) },
        }, ctx({}))
        assert.are.same({}, omitted)
        assert.are.same({
            CYCLE,
            "# Deviation: default #2: the swap's other terms (auraIsActive, dotBaseDuration, numberTargets,"
                .. " remainingTime) are not carried; the list's order gives them",
        }, header)
    end)

    it("rule 20: omits a swap it cannot absorb, saying why", function()
        local other = { dotIsActive = { spellId = { spellId = 999 } } }
        local text, omitted = apl.translate({
            priorityList = {
                swap(AND(up, NOT(all))), -- no earlier cast of the DoT
                cast(400, NOT(up)),
                swap(AND(OR(up, other), NOT({ warlockBaneIsActiveOnAllTargets = {} }))), -- no on-all read of a cast
                swap(AND(other, NOT(all))), -- the on-all read's DoT is not the one read up here
                swap(nil, "Target"), -- back to the main target
            },
        }, ctx({}))
        assert.are.equal("actions=dot,if=!debuff.dot.up", text)
        local next = "changeTarget NextTarget: no on-all-targets read of a cast before it in this list"
        assert.are.same({
            "default #1: " .. next,
            "default #3: " .. next,
            "default #4: " .. next,
            "default #5: changeTarget Target: no main target in Hekili",
        }, omitted)
    end)

    -- CN24 (API-forced): Forever gives no other target's time to die, so an entry that reads another target's death
    -- (Feral's 2/3-target lists, through their variables) or compares the current target's with the fight's end
    -- is omitted with its reason, never folded into an always-false term. L1902 (the fold dropped): the current
    -- target's death against the fight's end (Guardian's) is the real comparison of the raw estimates, with one enemy
    -- the old fold's constant (false for `<`, `>`, `!=`; true for `<=`, `>=`, `=`; wowsims_ttd_split_spec pins it at
    -- run time), with a deviation line
    it(
        "CN24: omits another target's death and a swap to it; compares the target's death with the fight's end",
        function()
            local next = { timeUntilTargetDies = { targetUnit = { type = "NextTarget" } } }
            local dies = { timeUntilTargetDies = { targetUnit = { type = "CurrentTarget" } } }
            local text, omitted, _, header = apl.translate({
                priorityList = {
                    cast(100, cmp("OpGt", next, const("10s"))),
                    cast(100, { variableRef = { name = "Next target lives" } }),
                    swap({ variableRef = { name = "Next target lives" } }),
                    swap(nil, "PreviousTarget"),
                    cast(200, AND(cmp("OpLt", dies, const("3s")), cmp("OpLt", dies, { remainingTime = {} }))),
                    cast(200, cmp("OpGt", { remainingTime = {} }, { timeUntilTargetDies = {} })),
                    cast(200, cmp("OpLt", dies, const("3s"))),
                    cast(300, OR(cmp("OpLt", dies, { remainingTime = {} }), cmp("OpLt", dies, const("2s")))),
                    cast(
                        400,
                        AND(cmp("OpLe", dies, { remainingTime = {} }), cmp("OpGt", { currentRage = {} }, const("5")))
                    ),
                    cast(500, NOT(cmp("OpLt", dies, { remainingTime = {} }))),
                },
                valueVariables = { { name = "Next target lives", value = cmp("OpGt", next, const("6s")) } },
            }, ctx({}))
            assert.are.equal(
                table.concat({
                    "actions=big_hit,if=(target.time_to_die<3&(active_enemies>1&target.real_ttd<longest_ttd))",
                    "actions+=/big_hit,if=(active_enemies>1&longest_ttd>target.real_ttd)",
                    "actions+=/big_hit,if=target.time_to_die<3",
                    "actions+=/roar,use_off_gcd=1,if=((active_enemies>1&target.real_ttd<longest_ttd)|target.time_to_die<2)",
                    "actions+=/dot,if=((active_enemies<=1|target.real_ttd<=longest_ttd)&rage.lo>5)",
                    "actions+=/starfire,if=!(active_enemies>1&target.real_ttd<longest_ttd)",
                }, "\n"),
                text
            )
            local other = "timeUntilTargetDies of NextTarget: Forever gives no other target's time to die"
            assert.are.same({
                "default #1: " .. other,
                "default #2: " .. other,
                "default #3: changeTarget NextTarget: no on-all-targets read of a cast before it in this list",
                "default #4: changeTarget PreviousTarget: no previous target in Hekili",
            }, omitted)
            local fight = "timeUntilTargetDies against remainingTime: with one enemy both are its one estimate (the"
                .. " comparison's constant); with several, the target's estimate against the longest-living enemy's,"
                .. " before the look-ahead."
            assert.are.same({
                "# Deviation: default #5: " .. fight,
                "# Deviation: default #6: " .. fight,
                "# Deviation: default #8: " .. fight,
                "# Deviation: default #9: " .. fight,
                "# Deviation: default #10: " .. fight,
            }, header)
        end
    )

    it("rule 17: multidot on more than one target is cycle_targets with max_cycle_targets", function()
        local function multidot(dots)
            return { action = { multidot = { spellId = { spellId = 400 }, maxDots = dots, maxOverlap = const("0ms") } } }
        end
        local text, _, _, header = apl.translate({ priorityList = { multidot(3), multidot(1) } }, ctx({}))
        assert.are.equal(
            "actions=dot,cycle_targets=1,max_cycle_targets=3,if=debuff.dot.remains<=0\n"
                .. "actions+=/dot,if=debuff.dot.remains<=0",
            text
        )
        assert.are.same({
            "# Deviation: default #1: multidot keeps the DoT on the first 3 targets in wowsims; here on up to 3,"
                .. " the current one first, with Recommend Target Swaps on.",
            "# Deviation: default #2: multidot keeps the DoT on up to 1 targets in wowsims;"
                .. " this line is for the current target only.",
        }, header)
    end)

    it("keeps a sequence member's swap modifier on that member only (review M2)", function()
        local text = apl.translate({
            priorityList = {
                {
                    action = {
                        strictSequence = {
                            actions = {
                                {
                                    castSpell = { spellId = { spellId = 100 }, target = { index = 1, type = "Target" } },
                                },
                                { castSpell = { spellId = { spellId = 400 } } },
                            },
                        },
                    },
                },
            },
        }, ctx({}))
        local first, second = text:match("^actions=([^\n]*)\nactions%+=/([^\n]*)$")
        assert.is_truthy(first and first:find("^strike,other_target=1"), text)
        assert.is_truthy(second and second:find("^dot"), text)
        assert.is_falsy(second:find("other_target"), text)
    end)

    it("absorbs no swap into a hidden cast (review M2)", function()
        local hidden = cast(400, NOT(up))
        hidden.hide = true
        local text, omitted, _, header = apl.translate({
            priorityList = { hidden, swap(AND(up, NOT(all), many)) },
        }, ctx({}))
        assert.are.equal("", text)
        assert.are.same({
            "default #1: hidden",
            "default #2: changeTarget NextTarget: no on-all-targets read of a cast before it in this list",
        }, omitted)
        assert.are.same({}, header)
    end)

    it("CN4: auraIsActiveOnAnyTarget is the belief's count of enemies carrying it, with no deviation", function()
        local any = { auraIsActiveOnAnyTarget = { auraId = { spellId = 400 } } }
        local text, omitted, _, header = apl.translate({ priorityList = { cast(400, NOT(any)) } }, ctx({}))
        assert.are.equal("actions=dot,if=!(active_dot.dot>0)", text)
        assert.are.same({}, omitted)
        assert.are.same({}, header)
    end)
end)

describe("CN25: a variable of many terms is one variable line, read by name", function()
    -- n `rage.lo<k` reads OR'd: n term occurrences
    local function big(n)
        local t = {}
        for i = 1, n do
            t[i] = cmp("OpLt", { currentRage = {} }, const(tostring(i)))
        end
        return OR(unpack(t))
    end
    local function run(entries, vars)
        return (apl.translate({ priorityList = entries, valueVariables = vars }, ctx({})))
    end

    it("emits a variable of M.HOIST_TERMS terms once, heading the default list, and reads it by name", function()
        local text = run({
            cast(100, { variableRef = { name = "Big one" } }),
            cast(300, NOT({ variableRef = { name = "Big one" } })),
        }, {
            { name = "Big one", value = big(apl.HOIST_TERMS) },
        })
        local lines = {}
        for l in text:gmatch("[^\n]+") do
            lines[#lines + 1] = l
        end
        assert.are.equal(3, #lines)
        assert.is_truthy(lines[1]:find("^actions=variable,name=v_big_one,pure=1,value=%(rage%.lo<1|rage%.lo<2|"))
        assert.are.equal(apl.HOIST_TERMS, apl.terms(lines[1]:match(",value=(.*)$")))
        assert.are.equal("actions+=/strike,if=variable.v_big_one", lines[2])
        assert.are.equal("actions+=/roar,use_off_gcd=1,if=!variable.v_big_one", lines[3])
    end)

    -- fix round 1 (M2): rule 19 reads a line's own range terms (target.within/outside, in_range), so a text holding one
    -- stays in the line
    it("inlines a variable of M.HOIST_TERMS terms that reads the target's range", function()
        local d = { unitDistance = { sourceUnit = { type = "Self" } } }
        local text = run({ cast(100, { variableRef = { name = "Big near" } }) }, {
            { name = "Big near", value = AND(cmp("OpLe", d, const("5")), big(apl.HOIST_TERMS)) },
        })
        assert.is_nil(text:find("variable", 1, true))
        assert.is_truthy(text:find("^actions=strike,if=%(target%.within5&"), text:sub(1, 80))
    end)

    it("inlines a variable under M.HOIST_TERMS terms, as before", function()
        local text = run({ cast(100, { variableRef = { name = "Small" } }) }, {
            { name = "Small", value = big(apl.HOIST_TERMS - 1) },
        })
        assert.is_nil(text:find("variable", 1, true))
        assert.are.equal(apl.HOIST_TERMS - 1, apl.terms(text:match(",if=(.*)$")))
    end)

    it("emits a variable another reads before it, and none an emitted line never reads", function()
        local text = run({
            cast(100, AND({ variableRef = { name = "Outer" } }, cmp("OpGt", { currentRage = {} }, const("5")))),
            cast(999, { variableRef = { name = "Unread" } }), -- omitted: spell 999 is unmapped
        }, {
            { name = "Inner", value = big(apl.HOIST_TERMS) },
            { name = "Outer", value = AND({ variableRef = { name = "Inner" } }, big(apl.HOIST_TERMS)) },
            { name = "Unread", value = big(apl.HOIST_TERMS + 1) },
        })
        local names = {}
        for x in text:gmatch("variable,name=([%w_]+)") do
            names[#names + 1] = x
        end
        assert.are.same({ "v_inner", "v_outer" }, names)
        assert.is_truthy(text:find("value=(variable.v_inner&(rage.lo<1|", 1, true))
        assert.is_truthy(text:find("actions+=/strike,if=(variable.v_outer&rage.lo>5)", 1, true))
    end)
end)

-- Windows design v6 §10 (rulings 14, 30, 31, 35; L1291 c, L1315), Part A of windows Phase 3: with the recipe's
-- `sequences = true` a strictSequence is one `strict_sequence` line (rule 14) and a sequence one `sequence` line
-- (rule 14b), each at its list position, the wowsims options always written.
describe("the wowsims APL translator's sequence lines (recipe sequences = true)", function()
    local d = { unitDistance = {} }
    local mh = { autoTimeToNext = { autoType = "MainHandAuto" } }
    local function member(id, cond)
        return { castSpell = { spellId = { spellId = id } }, condition = cond }
    end
    local function lines(t)
        return table.concat(t, "\n")
    end
    local function on(r)
        r = r or {}
        r.sequences = true
        return ctx(r)
    end
    local BIG = "(!action.big_hit.known|cooldown.big_hit.ready)"

    it("rule 14: a strictSequence is one strict_sequence line in place of the prev.1 chain", function()
        local levels = assert(loadfile("tools/check_pack_levels.lua"))()
        local text, omitted = apl.translate({
            priorityList = {
                {
                    action = {
                        condition = AND({ spellIsReady = { spellId = { spellId = 300 } } }, ready),
                        strictSequence = { actions = { member(300), member(100, up), member(400) } },
                    },
                },
                { action = { strictSequence = { actions = { member(300), { wait = {} } } } } },
                cast(500),
            },
        }, on({ focus = { strike = 1 } }))
        -- the sequence's condition, all reads guarded (no member is the line's own); each member its own line's text
        local GO = "(!(action.roar.known|action.big_hit.known)|((!action.roar.known|cooldown.roar.ready)&"
            .. BIG
            .. "))"
        assert.are.equal(
            lines({
                "actions=strict_sequence,name=roar_dot,start_on_first=1,hold_off_gcd=1,if="
                    .. GO
                    .. ":roar,use_off_gcd=1:strike,focus=1,if=(!action.dot.known|buff.dot.up):dot",
                "actions+=/starfire",
            }),
            text
        )
        assert.are.same({ "default #2: strictSequence of wait" }, omitted)
        assert.is_falsy(text:find("prev.1", 1, true))
        local function isAbility(k)
            return k == "strike" or k == "big_hit" or k == "roar" or k == "dot"
        end
        assert.are.same({}, levels.line(text:match("^actions=(.-)\n"), isAbility))
    end)

    it(
        "rule 14: two strictSequences sharing a first member are told apart by name, each with its own condition",
        function()
            local text = apl.translate({
                priorityList = {
                    { action = { condition = up, strictSequence = { actions = { member(300), member(100) } } } },
                    { action = { condition = NOT(up), strictSequence = { actions = { member(300), member(400) } } } },
                },
            }, on())
            assert.are.equal(
                lines({
                    "actions=strict_sequence,name=roar_strike,start_on_first=1,hold_off_gcd=1,if="
                        .. "(!action.dot.known|buff.dot.up):roar,use_off_gcd=1:strike",
                    "actions+=/strict_sequence,name=roar_dot,start_on_first=1,hold_off_gcd=1,if="
                        .. "(!action.dot.known|!buff.dot.up):roar,use_off_gcd=1:dot",
                }),
                text
            )
        end
    )

    -- (Priest Shadow's Starshards extra: the wowsims entry it stands for, #11, sits before the strict sequence, #13)
    it("rule 7: a recipe extra `before` a sequence's member goes before that sequence's line", function()
        local text = apl.translate({
            priorityList = {
                cast(500),
                { action = { strictSequence = { actions = { member(300), member(100) } } } },
                cast(100),
            },
        }, on({ extra = { { before = "strike", line = "dot" } } }))
        assert.are.equal(
            lines({
                "actions=starfire",
                "actions+=/dot",
                "actions+=/strict_sequence,name=roar_strike,start_on_first=1,hold_off_gcd=1:roar,use_off_gcd=1:strike",
                "actions+=/strike",
            }),
            text
        )
    end)

    it("rule 14: a generated name that repeats in one priority is an error", function()
        local seq = { action = { strictSequence = { actions = { member(300), member(100) } } } }
        local ok, err = pcall(apl.translate, { priorityList = { seq, seq } }, on())
        assert.is_false(ok)
        assert.are.equal("strictSequence: the generated name roar_strike repeats (default #2)", err)
    end)

    it(
        "L1315: a sequence in a group list is written in that list (the engine keeps sequences to Primary and AOE)",
        function()
            local text = apl.translate({
                priorityList = { { action = { groupReference = { groupName = "Evocation" } } }, cast(500) },
                groups = {
                    {
                        name = "Evocation",
                        actions = { { action = { strictSequence = { actions = { member(300), member(400) } } } } },
                    },
                },
            }, on())
            assert.are.equal(
                lines({
                    "actions=call_action_list,name=evocation",
                    "actions+=/starfire",
                    "actions.evocation=strict_sequence,name=roar_dot,start_on_first=1,hold_off_gcd=1:roar,use_off_gcd=1:dot",
                }),
                text
            )
        end
    )

    it(
        "rule 14b: a sequence is one line, mode=continue, repeated members kept; resetSequence a restart line",
        function()
            local done = { sequenceIsComplete = { sequenceName = "HHA" } }
            local text, omitted, _, header = apl.translate({
                priorityList = {
                    { action = { resetSequence = { sequenceName = "HHA" }, condition = done } },
                    {
                        action = {
                            condition = { talentIsKnown = { talentId = { spellId = 950 } } },
                            sequence = { name = "HHA", actions = { member(100), member(100), member(200) } },
                        },
                    },
                    cast(400, done),
                },
            }, on())
            assert.are.equal(
                lines({
                    "actions=restart_sequence,name=hha,if=window.hha.done",
                    "actions+=/sequence,name=hha,mode=continue,if=talent.cuts.enabled:strike:strike:big_hit",
                    "actions+=/dot,if=window.hha.done",
                }),
                text
            )
            assert.are.same({}, omitted)
            assert.are.same({}, header) -- no `# Window:` line: nothing for the class to register (G06)
        end
    )

    it(
        "rule 14b: sequenceIsComplete is window.<n>.done in its own condition; a held gate reads it in progress",
        function()
            local function inRange(id)
                return { spellInRange = { spellId = { spellId = id } } }
            end
            local text, omitted, _, header = apl.translate({
                priorityList = {
                    { action = { groupReference = { groupName = "Move to melee" }, condition = NOT(inRange(100)) } },
                    cast(200),
                    cast(100),
                },
                groups = {
                    {
                        name = "Move to melee",
                        actions = {
                            {
                                action = {
                                    condition = AND(
                                        { talentIsKnown = { talentId = { spellId = 900 } } },
                                        NOT({ sequenceIsComplete = { sequenceName = "move1" } })
                                    ),
                                    sequence = {
                                        name = "move1",
                                        actions = {
                                            { move = { rangeFromTarget = const("5") } },
                                            { waitUntil = { condition = inRange(200) } },
                                            { castSpell = { spellId = { spellId = 200 } } },
                                            { wait = { duration = { inputDelay = {} } } },
                                            { castSpell = { spellId = { spellId = 400 } } },
                                            { waitUntil = { condition = inRange(100) } },
                                        },
                                    },
                                },
                            },
                        },
                    },
                },
            }, on())
            -- a parked sequence stays up, so "the sequence is running" is up and not done
            local held = "(toggle.movement&(window.move1.up&!window.move1.done)|(!action.strike.known|action.strike.in_range)"
                .. "|(!window.move1.up|window.move1.done))"
            assert.are.equal(
                lines({
                    "actions=call_action_list,name=move_to_melee,if=(!action.strike.known|!action.strike.in_range)",
                    "actions+=/big_hit,if=" .. held,
                    "actions+=/strike,if=" .. held,
                    "actions.move_to_melee=sequence,name=move1,mode=continue,if=(talent.furious.enabled&!window.move1.done)"
                        .. ":big_hit,if=(toggle.movement|action.big_hit.in_range):dot",
                }),
                text
            )
            assert.are.same({}, omitted)
            assert.are.same({
                "# Movement: move_to_melee #1 reaches move_to_melee: big_hit; default: big_hit, strike",
            }, header)
        end
    )

    it("rule 19: two sequences' held gate skips the second sequence's line and goes to the caller's lines", function()
        local function inRange(id)
            return { spellInRange = { spellId = { spellId = id } } }
        end
        local function seq(name, id)
            return {
                action = {
                    sequence = {
                        name = name,
                        actions = {
                            { move = { rangeFromTarget = const("5") } },
                            { waitUntil = { condition = inRange(200) } },
                            { castSpell = { spellId = { spellId = id } } },
                            { waitUntil = { condition = inRange(100) } },
                        },
                    },
                },
            }
        end
        local text, _, _, header = apl.translate({
            priorityList = { { action = { groupReference = { groupName = "Move" } } }, cast(200), cast(100) },
            groups = { { name = "Move", actions = { seq("move1", 200), seq("move2", 400) } } },
        }, on())
        local held = "(toggle.movement&((window.move1.up&!window.move1.done)|(window.move2.up&!window.move2.done))"
            .. "|(!action.strike.known|action.strike.in_range)|(!window.move1.up|window.move1.done)&(!window.move2.up|window.move2.done))"
        assert.are.equal(
            lines({
                "actions=call_action_list,name=move",
                "actions+=/big_hit,if=" .. held,
                "actions+=/strike,if=" .. held,
                "actions.move=sequence,name=move1,mode=continue:big_hit,if=(toggle.movement|action.big_hit.in_range)",
                "actions.move+=/sequence,name=move2,mode=continue"
                    .. ":dot,if=(toggle.movement|(!action.big_hit.known|action.big_hit.in_range))",
            }),
            text
        )
        assert.are.same({
            "# Movement: move #1 reaches move: big_hit; default: big_hit, strike",
            "# Movement: move #2 reaches move: dot; default: big_hit, strike",
        }, header)
    end)

    it("rule 14b: a member rule 19 places elsewhere is a reader line there; the member keeps its place", function()
        local text, _, _, header = apl.translate({
            priorityList = {
                { action = { move = { rangeFromTarget = const("5") }, condition = cmp("OpGt", mh, const("0.5s")) } },
                cast(500),
                { action = { sequence = { name = "S", actions = { member(100, cmp("OpLe", d, const("5"))) } } } },
            },
        }, on())
        assert.are.equal(
            lines({
                "actions=strike,if=window.s.next.strike&toggle.movement&mainhand_remains>0.5",
                "actions+=/starfire",
                "actions+=/sequence,name=s,mode=continue:strike,if=target.within5",
            }),
            text
        )
        assert.are.same({ "# Movement: default #1 reaches default: strike" }, header)
    end)

    -- The shipped recipes with sequences, translated with `sequences` set (nothing written): design v6 §10.1's 18 strict
    -- lines and §10.2-10.3's plain ones, every option written as ruling 14 says and none other (L1291 c: no allow_skip),
    -- no prev.1 chain or `# Window:` header left, every part of a line guarded (tools/check_pack_levels.lua).
    it(
        "every shipped recipe's sequences, as lines: the 18 strict lines of §10.1, the plain ones, their options",
        function()
            local ex = assert(loadfile("tools/wowsims/export.lua"))()
            local levels = assert(loadfile("tools/check_pack_levels.lua"))()
            local engine = require("Forever.helpers.engine")
            local forced = setmetatable({
                recipe = function(spec)
                    local r = ex.recipe(spec)
                    r.sequences = true
                    r.seqSwap = nil -- Shadow's (MP-110): the line path errors on a seqSwap (rule 14); none ships with both
                    return r
                end,
            }, { __index = ex })
            local ROGUE = {
                "default strict blood_fury_blade_flurry",
                "default strict blood_fury_adrenaline_rush",
                "default strict elunes_light_adrenaline_rush",
            }
            local want = {
                rogue_assassination = ROGUE,
                rogue_combat = ROGUE,
                rogue_subtlety = ROGUE,
                mage_arcane = {
                    "default strict presence_of_mind_arcane_wrath",
                    "evocation strict read_ley_line_evocation",
                },
                mage_arcane_fire = {
                    "default strict presence_of_mind_arcane_wrath",
                    "evocation strict read_ley_line_evocation",
                },
                mage_fire = { "evocation strict read_ley_line_evocation" },
                mage_frostfire = { "evocation strict read_ley_line_evocation" },
                priest_shadow = { "default strict inner_focus_mind_flay" },
                warrior_arms = { -- a4bb3482df (RP-WAR): Recklessness's Berserker Stance swap joins the two
                    "default strict berserker_stance_recklessness",
                    "default strict battle_stance_overpower",
                    "default strict battle_stance_rend",
                },
                warrior_fury = { -- 4348258107 (WAR-120): the Spearing Strike swap (default #15) on every target
                    "default strict battle_stance_spearing_strike",
                    "default strict battle_stance_rend",
                    "overpower_weaving strict battle_stance_overpower",
                },
                hunter_beast_mastery_turret = { "default plain hha" },
                paladin_retribution = {
                    "move_to_melee plain move1",
                    "move_to_melee plain move2",
                    "move_to_melee plain move3",
                },
            }
            local strict = 0
            for spec, lines in pairs(want) do
                local _, text = apl.render(spec, forced)
                local hasStrict = table.concat(lines, "\n"):find(" strict ", 1, true) ~= nil
                local class = ex.recipe(spec).class
                local abilities = engine.abilitySet(class).abilities
                local function isAb(k)
                    local a = abilities[k]
                    return type(a) == "table" and a.key == k
                end
                local got = {}
                for line in text:gmatch("[^\n]+") do
                    local list, body = line:match("^actions%.?([%w_]*)%+?=/?(.+)$")
                    if body then
                        local headOpts = body:match("^[^:]*")
                        local kind, name = body:match("^(s[%w_]*equence),name=([%w_]+)")
                        if kind then
                            got[#got + 1] = (list == "" and "default" or list)
                                .. (kind == "strict_sequence" and " strict " or " plain ")
                                .. name
                            local opts = headOpts:gsub(",if=.*$", "")
                            if kind == "strict_sequence" then
                                strict = strict + 1
                                assert.are.equal(
                                    "strict_sequence,name=" .. name .. ",start_on_first=1,hold_off_gcd=1",
                                    opts
                                )
                            else
                                assert.are.equal("sequence,name=" .. name .. ",mode=continue", opts)
                            end
                        end
                        assert.is_falsy(body:find("allow_skip", 1, true), line)
                        -- L1270: the hold walks the normal lists only for a window or variable line (holdWalk): none
                        -- in a pack with a strict line (a plain one may carry its close line: Retribution's, L898)
                        assert.is_falsy(
                            hasStrict
                                and (
                                    body:match("^variable,")
                                    or body:match("^open_window")
                                    or body:match("^close_window")
                                ),
                            line
                        )
                        assert.are.same({}, levels.line(body, isAb), line)
                    end
                end
                assert.are.same(lines, got, spec)
                assert.is_falsy(text:find("prev.1.", 1, true), spec)
                assert.is_falsy(text:find("# Window:", 1, true), spec)
            end
            assert.are.equal(22, strict) -- §10.1's 18, Arms's berserker_stance_recklessness (a4bb3482df), Fury's
            -- battle_stance_spearing_strike (4348258107, WAR-120) and Arcane Fire's two (MAGE-AF), Arcane's pair
        end
    )

    -- The engine reads the lines as written: Arms with `sequences` set parses without a warning, compiles with no window
    -- error, and declares its three strict sequences with the two options on and allow_skip off.
    it("the engine parses and compiles the Arms recipe's strict_sequence lines", function()
        local ex = assert(loadfile("tools/wowsims/export.lua"))()
        local headless = require("Game.harness.headless")
        local ww = require("Forever.helpers.warrior_world")
        local _, text = apl.render(
            "warrior_arms",
            setmetatable({
                recipe = function(spec)
                    local r = ex.recipe(spec)
                    r.sequences = true
                    return r
                end,
            }, { __index = ex })
        )
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        local byList = {}
        for line in text:gmatch("[^\n]+") do
            local list = line:match("^actions%.?([%w_]*)%+?=")
            if list then
                list = list == "" and "default" or list
                byList[list] = (byList[list] and (byList[list] .. "\n") or "") .. line
            end
        end
        local lists = {}
        for name, t in pairs(byList) do
            local parsed, warnings = H.Hekili:ParseActionList(t, true)
            assert.are.same({}, warnings or {}, name)
            lists[name] = parsed
        end
        local cw = H.Hekili.Scripts.CheckWindows(lists, "pk")
        assert.are.same({}, cw.errors)
        assert.is_false(cw.holdWalk) -- L1270: no window or variable line, so the hold walks no normal list
        local got = {}
        for _, decl in ipairs(cw.decls) do
            got[#got + 1] =
                { decl.name, decl.strict, decl.start_on_first, decl.hold_off_gcd, decl.allow_skip, #decl.steps }
        end
        assert.are.same({
            { "berserker_stance_recklessness", true, true, true, false, 2 },
            { "battle_stance_overpower", true, true, true, false, 2 },
            { "battle_stance_rend", true, true, true, false, 2 },
        }, got)
    end)

    -- a recipe's translation with `sequences` set in a test copy of the recipe (no shipped recipe sets it); its action
    -- lines by list, and each list through the engine's parser on `H`
    local function sequenced(spec)
        local ex = assert(loadfile("tools/wowsims/export.lua"))()
        local _, text = apl.render(
            spec,
            setmetatable({
                recipe = function(s)
                    local r = ex.recipe(s)
                    r.sequences = true
                    return r
                end,
            }, { __index = ex })
        )
        return text
    end
    local function engineLists(H, text)
        local byList, lists, warn = {}, {}, {}
        for line in text:gmatch("[^\n]+") do
            local list = line:match("^actions%.?([%w_]*)%+?=")
            if list then
                list = list == "" and "default" or list
                byList[list] = (byList[list] and (byList[list] .. "\n") or "") .. line
            end
        end
        for name, t in pairs(byList) do
            local parsed, warnings = H.Hekili:ParseActionList(t, true)
            for _, w in ipairs(warnings or {}) do
                warn[#warn + 1] = name .. ": " .. w
            end
            lists[name] = parsed
        end
        return lists, warn
    end

    -- I1: the Arms lines go through make_pack as a pack (load, encode, decode) unchanged, and the decoded lists, as a
    -- built-in pack loads them (Packs.lua), declare the same three strict sequences
    it("builds the Arms recipe's strict_sequence lines into a pack that declares its three sequences", function()
        local mp = assert(loadfile("tools/make_pack.lua"))("lib")
        local headless = require("Game.harness.headless")
        local ww = require("Forever.helpers.warrior_world")
        local lines = {}
        for line in sequenced("warrior_arms"):gmatch("[^\n]+") do
            if line:match("^actions") then
                lines[#lines + 1] = line
            end
        end
        local root = os.tmpname()
        os.remove(root)
        assert(os.execute("mkdir -p " .. root) == 0)
        local f = assert(io.open(root .. "/packs.lua", "wb"))
        f:write('return { class = "WARRIOR", packs = { "Arms" }, specs = { Arms = "arms" } }\n')
        f:close()
        f = assert(io.open(root .. "/Arms.simc", "wb"))
        f:write("# Arms, sequences on\n" .. table.concat(lines, "\n") .. "\n")
        f:close()
        local ok, packs = pcall(mp.load, "warrior", root .. "/", { src = "" })
        os.execute("rm -r " .. root)
        assert.is_true(ok, tostring(packs))
        local payload = mp.decode(mp.encode(packs[1]))
        local back = {}
        for line in mp.unparse(payload.lists):gmatch("[^\n]+") do
            back[#back + 1] = line
        end
        table.sort(lines)
        table.sort(back)
        assert.are.same(lines, back) -- every line written back byte for byte
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        local cw = H.Hekili.Scripts.CheckWindows(payload.lists, "pk")
        assert.are.same({}, cw.errors)
        local got = {}
        for _, decl in ipairs(cw.decls) do
            got[#got + 1] =
                { decl.name, decl.strict, decl.start_on_first, decl.hold_off_gcd, decl.allow_skip, #decl.steps }
        end
        assert.are.same({
            { "berserker_stance_recklessness", true, true, true, false, 2 },
            { "battle_stance_overpower", true, true, true, false, 2 },
            { "battle_stance_rend", true, true, true, false, 2 },
        }, got)
    end)

    -- M1: the BM and Ret plain sequence lines parse without a warning; until each Part B lane drops the class's Lua
    -- window of the same name, CheckWindows reports exactly that clash (E3) and, for BM, the restart line on it (E1);
    -- after it, nothing (Retribution: L1374)
    for _, case in ipairs({
        {
            "hunter_beast_mastery_turret",
            "Forever.helpers.hunter_world",
            "BeastMasteryTurret",
            {}, -- L1374: the class's hha Lua window is gone
        },
        {
            "paladin_retribution",
            "Forever.helpers.paladin_world",
            "Retribution",
            {}, -- L1374: the class's move1 / move2 Lua windows are gone
        },
    }) do
        it("the engine parses the " .. case[1] .. " recipe's sequence lines", function()
            local C = require(case[2])[case[3]]
            local H = require("Game.harness.headless").new({ character = C.character(), pack = C.PACK })
            local lists, warn = engineLists(H, sequenced(case[1]))
            assert.are.same({}, warn)
            local errs = {}
            for _, x in ipairs(H.Hekili.Scripts.CheckWindows(lists, "pk").errors) do
                errs[#errs + 1] = x.code .. " " .. x.text
            end
            table.sort(errs)
            assert.are.same(case[4], errs)
        end)
    end

    -- L898 / design v6 10.3: a recipe's `sequenceIf` ANDs its term into that sequence's condition and writes the
    -- sequence's close line, `close_window,name=<w>,if=window.<w>.up&!window.<w>.done&!(<term>)`, in default before
    -- the line that reaches the sequence's list (the list is not walked once the term turns false, design 10.3)
    it("sequenceIf: the term in the sequence's condition and its close line before the list's call", function()
        local text = apl.translate({
            priorityList = {
                cast(400),
                { action = { groupReference = { groupName = "Opener" } } },
                cast(200),
            },
            groups = {
                {
                    name = "Opener",
                    actions = {
                        { action = { sequence = { name = "S", actions = { member(100), member(300) } } } },
                    },
                },
            },
        }, on({ sequenceIf = { s = "window.first.up" } }))
        assert.are.equal(
            lines({
                "actions=dot",
                "actions+=/close_window,name=s,if=window.s.up&!window.s.done&!(window.first.up)",
                "actions+=/call_action_list,name=opener",
                "actions+=/big_hit",
                "actions.opener=sequence,name=s,mode=continue,if=window.first.up:strike:roar,use_off_gcd=1",
            }),
            text
        )
        -- a name the APL has no sequence of is an error, as is the field without `sequences`
        assert.has_error(function()
            apl.translate({ priorityList = { cast(400) } }, on({ sequenceIf = { s = "window.first.up" } }))
        end, "sequenceIf: no sequence s in the APL")
        assert.has_error(function()
            apl.translate({ priorityList = { cast(400) } }, on({ sequenceIf = { s = "time>0" } }))
        end, "sequenceIf: no sequence s in the APL")
    end)

    -- L1919 (fable-eng3b-decision.md Q1): the fight-bound term `time>0` goes into the sequence's condition with no close
    -- line (it turns false only at combat end, which closes every row): Beast Mastery's hha
    it("sequenceIf time>0: the term in the sequence's condition, no close line", function()
        local text = apl.translate({
            priorityList = {
                cast(400),
                { action = { sequence = { name = "S", actions = { member(100), member(300) } } } },
                cast(200),
            },
        }, on({ sequenceIf = { s = "time>0" } }))
        assert.are.equal(
            lines({
                "actions=dot",
                "actions+=/sequence,name=s,mode=continue,if=time>0:strike:roar,use_off_gcd=1",
                "actions+=/big_hit",
            }),
            text
        )
    end)

    -- Review M4 (L1374): a sequence in the pre-pull list is omitted and named (none at the pin or at a342c253e6): the
    -- pre-pull guard and focus strip would treat its members as ordinary lines, and the engine runs sequences only in
    -- Primary and AOE's in-combat walk. A re-pin that brings one decides its form then.
    it("a sequence or strictSequence in the pre-pull list is omitted, named", function()
        for _, kind in ipairs({ "sequence", "strictSequence" }) do
            local a = { [kind] = { name = "S", actions = { member(100), member(300) } } }
            for _, opts in ipairs({ on(), ctx() }) do
                local text, omitted = apl.translate({
                    prepullActions = { { action = a, doAtValue = const("-2s") } },
                    priorityList = { cast(400) },
                }, opts)
                assert.are.equal("actions=dot", text)
                assert.are.same({ "precombat #1: a " .. kind .. " in the pre-pull list (not supported)" }, omitted)
            end
        end
    end)

    it("rule 14b: a restart line and a reader of an omitted sequence are omitted with it", function()
        local text, omitted = apl.translate({
            priorityList = {
                { action = { resetSequence = { sequenceName = "S" } } },
                { action = { sequence = { name = "S", actions = { { castFriendlySpell = {} } } } } },
                cast(400, { sequenceIsComplete = { sequenceName = "S" } }),
                cast(200),
            },
        }, on())
        assert.are.equal("actions=big_hit", text)
        assert.are.same({
            "default #2: sequence s of castFriendlySpell",
            "default #1: reads window s, whose sequence was omitted",
            "default #3: reads window s, whose sequence was omitted",
        }, omitted)
    end)
end)

-- L1902 (owner rule, fable-ttd-unclear-decision.md): a remaining-time read whose value is lost if THIS target dies
-- first reads target.time_to_die; a fight-length one keeps fight_remains. Rule 0: timeUntilTargetDies of the current
-- target is the source's own choice. remainingTime, per occurrence (cmp and math): against a target aura's duration or
-- remaining time, or a cast (+ travel) landing on the target; against a flat number on a line whose action applies a
-- target aura (the kit's handler); never on a racial, item or own-cooldown line; the recipe's `targetBound` overrides.
describe("L1902: target-bound remaining time", function()
    -- the kit's handler as the engine runs it (its own environment): applies its own aura on `unit`
    local function lands(key, unit)
        local env = {}
        return setfenv(function()
            if unit == "debuff" then
                env.applyDebuff("target", key)
            else
                env.applyBuff(key)
            end
        end, env)
    end
    local function tctx(r)
        local kit = {
            abilities = {
                rend = { key = "rend", id = 100, gcd = "spell", handler = lands("rend", "debuff") },
                big_hit = { key = "big_hit", id = 200, gcd = "spell" },
                roar = { key = "roar", id = 300, gcd = "off", handler = lands("roar", "buff") },
                bolt = { key = "bolt", id = 800, cast = 2.5, velocity = 20, gcd = "spell" },
                trinket = { key = "trinket", id = -1, item = 555, gcd = "off" },
                mend = { key = "mend", id = 600, gcd = "spell", handler = lands("mend", "buff") },
            },
            auras = { rend = { id = 100 }, dot = { id = 400 }, mend = { id = 600 }, roar = { id = 300 } },
            talents = {},
            racial = { roar = "RaceOrc" },
        }
        return apl.context(kit, r or {})
    end
    local function math(op, lhs, rhs)
        return { math = { op = op, lhs = lhs, rhs = rhs } }
    end
    local function spell(k, id)
        return { [k] = { spellId = { spellId = id } } }
    end
    local rt, dies = { remainingTime = {} }, { timeUntilTargetDies = {} }
    local dur = spell("dotBaseDuration", 400)
    local DEV = "remainingTime is the target's time to die on this line: its value is lost if this target dies first"
        .. " (owner rule, L1902)."

    it("rule 0 and rule 1: the target's death, a target aura, a cast landing, a flat number on a DoT", function()
        local text, omitted, _, header = apl.translate({
            priorityList = {
                cast(200, cmp("OpLe", dies, const("1s"))), -- rule 0: the source's own read, no deviation
                cast(200, cmp("OpGt", rt, dur)),
                cast(200, cmp("OpGt", math("OpAdd", spell("spellCastTime", 800), spell("spellTravelTime", 800)), rt)),
                cast(200, cmp("OpGt", spell("spellCastTime", 800), rt)),
                cast(100, cmp("OpGt", rt, const("12"))), -- a flat number on a line applying a target aura
                cast(100, NOT(cmp("OpLe", rt, const("6s")))),
                cast(200, cmp("OpGt", rt, const("12"))), -- the action applies no aura: the fight
                cast(600, cmp("OpGt", rt, const("12"))), -- a buff of ours: the fight
                cast(100, cmp("OpLe", math("OpAdd", { currentTime = {} }, rt), const("60"))), -- the fight's length
                cast(100, cmp("OpLt", rt, spell("spellTimeToReady", 200))), -- a cooldown's alignment
            },
        }, tctx())
        assert.are.equal(
            table.concat({
                "actions=big_hit,if=target.time_to_die<=1",
                "actions+=/big_hit,if=target.time_to_die>debuff.dot.duration",
                "actions+=/big_hit,if=(!action.bolt.known|(action.bolt.cast+action.bolt.travel_time)>target.time_to_die)",
                "actions+=/big_hit,if=(!action.bolt.known|action.bolt.cast>target.time_to_die)",
                "actions+=/rend,if=target.time_to_die>12",
                "actions+=/rend,if=!(target.time_to_die<=6)",
                "actions+=/big_hit,if=fight_remains>12",
                "actions+=/mend,if=fight_remains>12",
                "actions+=/rend,if=(time+fight_remains)<=60",
                "actions+=/rend,if=(!action.big_hit.known|fight_remains<cooldown.big_hit.remains)",
            }, "\n"),
            text
        )
        assert.are.same({}, omitted)
        assert.are.same({
            "# Deviation: default #2: " .. DEV,
            "# Deviation: default #3: " .. DEV,
            "# Deviation: default #4: " .. DEV,
            "# Deviation: default #5: " .. DEV,
            "# Deviation: default #6: " .. DEV,
        }, header)
    end)

    it("classifies through math and a variable, on a call line too (the Warlocks' cooldowns gate)", function()
        local text = apl.translate({
            valueVariables = { { name = "Dooms left", value = math("OpDiv", math("OpSub", rt, const("5s")), dur) } },
            priorityList = {
                {
                    action = {
                        groupReference = { groupName = "Cooldowns" },
                        condition = cmp("OpLt", { variableRef = { name = "Dooms left" } }, const("1")),
                    },
                },
            },
            groups = { { name = "Cooldowns", actions = { cast(200) } } },
        }, tctx())
        assert.are.equal(
            "actions=call_action_list,name=cooldowns,if=((target.time_to_die-5)/debuff.dot.duration)<1\n"
                .. "actions.cooldowns=big_hit",
            text
        )
    end)

    it("keeps the fight on a racial, an item and an own-cooldown line, whatever the other operand", function()
        local text = apl.translate({
            priorityList = {
                cast(300, cmp("OpGt", rt, dur)),
                { action = { castSpell = { spellId = { itemId = 555 } }, condition = cmp("OpGt", rt, dur) } },
                cast(
                    200,
                    AND(
                        cmp("OpGe", rt, spell("spellFullCooldown", 200)),
                        cmp("OpGt", math("OpSub", rt, dur), const("1"))
                    )
                ),
            },
        }, tctx())
        assert.are.equal(
            table.concat({
                "actions=roar,use_off_gcd=1,if=fight_remains>debuff.dot.duration",
                "actions+=/trinket,use_off_gcd=1,if=fight_remains>debuff.dot.duration",
                "actions+=/big_hit,if=(fight_remains>=cooldown.big_hit.duration&(fight_remains-debuff.dot.duration)>1)",
            }, "\n"),
            text
        )
    end)

    -- rule 26 x L1902 (SET-D r2): a declared constant read as its setting stands where the flat number stood, so a DoT
    -- line against it still reads the target's time to die (SM Ruin's Bane of Doom); a buff of ours keeps the fight
    it("a declared constant's setting counts as the flat number it replaced", function()
        local text, _, _, header = apl.translate({
            valueVariables = { { name = "Doom Tick", value = const("60s") } },
            priorityList = {
                cast(100, cmp("OpGe", rt, { variableRef = { name = "Doom Tick" } })),
                cast(600, cmp("OpGe", rt, { variableRef = { name = "Doom Tick" } })),
            },
        }, tctx({ variables = { ["Doom Tick"] = "doom_tick" } }))
        assert.are.equal(
            -- SET-D review M2: a setting above M.TTD_LONG (60) is X2's long claim, so it waits for a known time
            table.concat({
                "actions=rend,if=((settings.doom_tick<=60|target.ttd_known)&target.time_to_die>=settings.doom_tick)",
                "actions+=/mend,if=((settings.doom_tick<=60|fight_remains_known)&fight_remains>=settings.doom_tick)",
            }, "\n"),
            text
        )
        assert.are.same({ "# Deviation: default #1: " .. DEV }, header)
    end)

    it(
        "the recipe's targetBound: by action and wowsims variable (true: inline); one that matches nothing raises",
        function()
            local vars = { { name = "End near", value = cmp("OpLe", rt, const("6s")) } }
            local text, _, _, header = apl.translate({
                valueVariables = vars,
                priorityList = {
                    cast(200, { variableRef = { name = "End near" } }),
                    cast(600, { variableRef = { name = "End near" } }),
                    cast(600, cmp("OpGt", rt, const("12"))),
                },
            }, tctx({ targetBound = { big_hit = "End near", mend = true } }))
            assert.are.equal(
                table.concat({
                    "actions=big_hit,if=target.time_to_die<=6",
                    "actions+=/mend,if=fight_remains<=6",
                    "actions+=/mend,if=target.time_to_die>12",
                }, "\n"),
                text
            )
            assert.are.same({ "# Deviation: default #1: " .. DEV, "# Deviation: default #3: " .. DEV }, header)
            assert.has_error(function()
                apl.translate({
                    valueVariables = vars,
                    priorityList = { cast(200, { variableRef = { name = "End near" } }) },
                }, tctx({ targetBound = { big_hit = "Other" } }))
            end, "targetBound: big_hit reads no remainingTime of Other")
        end
    )

    it("a hoisted variable whose readers classify its remainingTime differently is a generation error", function()
        local t = { cmp("OpGt", rt, const("12")) }
        for i = 2, apl.HOIST_TERMS do
            t[i] = cmp("OpLt", { currentRage = {} }, const(tostring(i)))
        end
        local big = { { name = "Big", value = AND(unpack(t)) } }
        local same = apl.translate({
            valueVariables = big,
            priorityList = {
                cast(200, { variableRef = { name = "Big" } }),
                cast(600, { variableRef = { name = "Big" } }),
            },
        }, tctx())
        assert.is_truthy(same:find("^actions=variable,name=v_big,pure=1,value=%(fight_remains>12&"))
        assert.has_error(function()
            apl.translate({
                valueVariables = big,
                priorityList = {
                    cast(200, { variableRef = { name = "Big" } }),
                    cast(100, { variableRef = { name = "Big" } }),
                },
            }, tctx())
        end, "CN25: variable Big reads remainingTime that its readers classify differently (L1902)")
    end)

    -- X2 (L1885 D5): a long-fight claim (the time left against a constant above 60 s) waits for a known time to die,
    -- the known term the occurrence's own (fight or target); unknown reads it false. A claim of 60 s or less, a `<`/`<=`,
    -- `!(rt>N)` and a non-constant side are as before; so is every claim of a line the guard would leave no path while
    -- the time is unknown (library-off identity).
    it("X2: a long-fight claim waits for a known time to die, in every spelling", function()
        local mana = cmp("OpLt", { currentManaPercent = {} }, const("40%"))
        local text = apl.translate({
            priorityList = {
                cast(200, OR(AND(cmp("OpGt", rt, const("380s")), mana), AND(mana, cmp("OpGt", rt, const("30s"))))),
                cast(200, OR(mana, cmp("OpGe", rt, const("61")))),
                cast(200, OR(mana, cmp("OpLt", const("61"), rt))),
                cast(200, OR(mana, cmp("OpLe", const("61"), rt))),
                cast(200, OR(mana, NOT(cmp("OpLe", rt, const("61"))))),
                cast(200, OR(mana, NOT(cmp("OpLt", rt, const("61"))))),
                cast(200, OR(mana, NOT(cmp("OpGt", rt, const("61"))))), -- a short claim: as before
                cast(200, OR(mana, cmp("OpGt", rt, const("60")))), -- not above the bound
                cast(200, OR(mana, cmp("OpGt", rt, spell("spellFullCooldown", 200)))), -- not a constant
                cast(100, OR(mana, cmp("OpGt", rt, const("120")))), -- applies a target aura: the target's
                cast(200, OR(mana, cmp("OpGt", dies, const("120")))), -- rule 0's read: the target's
            },
        }, tctx())
        assert.are.equal(
            table.concat({
                "actions=big_hit,if=(((fight_remains_known&fight_remains>380)&mana.pct_lo<40)|(mana.pct_lo<40&fight_remains>30))",
                "actions+=/big_hit,if=(mana.pct_lo<40|(fight_remains_known&fight_remains>=61))",
                "actions+=/big_hit,if=(mana.pct_lo<40|(fight_remains_known&61<fight_remains))",
                "actions+=/big_hit,if=(mana.pct_lo<40|(fight_remains_known&61<=fight_remains))",
                "actions+=/big_hit,if=(mana.pct_lo<40|(fight_remains_known&fight_remains>61))",
                "actions+=/big_hit,if=(mana.pct_lo<40|(fight_remains_known&fight_remains>=61))",
                "actions+=/big_hit,if=(mana.pct_lo<40|!(fight_remains>61))",
                "actions+=/big_hit,if=(mana.pct_lo<40|fight_remains>60)",
                "actions+=/big_hit,if=(mana.pct_lo<40|fight_remains>cooldown.big_hit.duration)",
                "actions+=/rend,if=(mana.pct_lo<40|(target.ttd_known&target.time_to_die>120))",
                "actions+=/big_hit,if=(mana.pct_lo<40|(target.ttd_known&target.time_to_die>120))",
            }, "\n"),
            text
        )
    end)

    it("X2: no guard where it would leave the line no path while the time is unknown (library-off identity)", function()
        local mana = cmp("OpLt", { currentManaPercent = {} }, const("40%"))
        local alone = { name = "Long", value = cmp("OpGt", rt, const("310s")) }
        local text = apl.translate({
            valueVariables = { alone },
            priorityList = {
                cast(200, OR(cmp("OpLe", rt, const("20s")), cmp("OpGt", rt, const("310s")))), -- the end or a long fight
                cast(
                    200,
                    AND(
                        cmp("OpGt", rt, const("15s")),
                        OR(cmp("OpGt", rt, const("195s")), cmp("OpLe", rt, const("30s")))
                    )
                ),
                cast(200, { variableRef = { name = "Long" } }),
                cast(200, AND(mana, { variableRef = { name = "Long" } })),
                cast(200, OR(mana, { variableRef = { name = "Long" } })), -- a path: guarded through the variable
            },
        }, tctx())
        assert.are.equal(
            table.concat({
                "actions=big_hit,if=(fight_remains<=20|fight_remains>310)",
                "actions+=/big_hit,if=(fight_remains>15&(fight_remains>195|fight_remains<=30))",
                "actions+=/big_hit,if=fight_remains>310",
                "actions+=/big_hit,if=(mana.pct_lo<40&fight_remains>310)",
                "actions+=/big_hit,if=(mana.pct_lo<40|(fight_remains_known&fight_remains>310))",
            }, "\n"),
            text
        )
    end)
end)

-- TR-A (1.1.0, L2234; Fable F1 ruling, rp0-110-f1-review.md section 2): gap 3, a build's selected conjured item, and
-- the gap 2 value node, the fight's remaining time as a share of its length.
describe("TR-A: selectedConjured and remainingTimePercent", function()
    local function conjured(id)
        return { selectedConjured = { conjuredId = { itemId = id } } }
    end

    it("folds selectedConjured true where its item maps to a key, so the line's own action decides", function()
        local text, omitted = apl.translate({
            priorityList = {
                cast(100, conjured(556)), -- the kit's stone (items 556, 557)
                cast(200, OR(conjured(557), ready)), -- true absorbs the or
                cast(400, conjured(9001)), -- the recipe's map of the item
                cast(300, conjured(999)), -- an item nothing maps: omitted, as before
                cast(300, conjured(555)), -- the recipe's omitItems: omitted
            },
        }, ctx({ map = { ["item:9001"] = "dot" }, omitItems = { 555 } }))
        assert.are.equal("actions=strike\nactions+=/big_hit\nactions+=/dot", text)
        assert.are.same(
            { "default #4: selectedConjured of item 999", "default #5: selectedConjured of item 555" },
            omitted
        )
    end)

    it("maps Dark Rune (item 20520) to the shared dark_rune key, beside Demonic Rune", function()
        local set = require("Forever.helpers.engine").abilitySet("DRUID")
        set.sharedSettings, set.kicks = nil, nil
        local c = apl.context(set, {})
        assert.are.equal("dark_rune", c.itemKey[20520])
        assert.are.equal("demonic_rune", c.itemKey[12662])
    end)

    -- the turret APL's Aimed Shot line at 09ff1b358c: `not (currentManaPercent < remainingTimePercent - 20%)`
    local pctRead = { currentManaPercent = {} }
    local behind =
        cmp("OpLt", pctRead, { math = { op = "OpSub", lhs = { remainingTimePercent = {} }, rhs = const("20%") } })
    -- the engine's reading of a translated condition: SimC operators as Lua's, dotted reads from `env`
    local function eval(s, env)
        local f = assert(loadstring("return " .. s:gsub("&", " and "):gsub("|", " or "):gsub("!", " not ")))
        return setfenv(f, env)()
    end
    local function world(pct, known)
        return { mana = { pct_lo = pct }, time = 100, fight_remains = 100, fight_remains_known = known }
    end

    it("reads remainingTimePercent from fight_remains and time, on the percent read's 0-100 scale", function()
        local text, omitted, _, header =
            apl.translate({ priorityList = { cast(100, behind), cast(200, NOT(behind)) } }, ctx({}))
        assert.are.same({}, omitted)
        local a = text:match("^actions=strike,if=(.-)\n")
        local b = text:match("\nactions%+=/big_hit,if=(.*)$")
        assert.is_truthy(a and b, text)
        -- 100 s into a 200 s fight: half of it left, so mana under 30% is more than 20% behind
        assert.is_true(eval(a, world(25, true)))
        assert.is_false(eval(a, world(35, true)))
        assert.is_false(eval(b, world(25, true)))
        assert.is_true(eval(b, world(35, true)))
        -- an unknown fight length reads "not behind" either way (the top rank, today's reading)
        assert.is_false(eval(a, world(5, false)))
        assert.is_true(eval(b, world(5, false)))
        assert.is_truthy(
            table.concat(header, "\n"):find("# Deviation: default #1: remainingTimePercent", 1, true),
            table.concat(header, "\n")
        )
    end)

    it("runs through the engine: with no estimate of the fight, a share comparison reads false", function()
        local headless = require("Game.harness.headless")
        local ww = require("Forever.helpers.warrior_world")
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        local t = H.ctl.now + 0.2
        assert(headless.cycle(H, t))
        -- a rage class: the share against a number (the percent read's form is the 0-100 test's above)
        local share = cmp("OpGt", { remainingTimePercent = {} }, const("40%"))
        local text = apl.translate({ priorityList = { cast(100, NOT(share)) } }, ctx({}))
        local criteria = text:match(",if=(.*)$")
        assert(criteria, text) -- (TR-A review minor 1) the line must carry the share, not be omitted
        H.Hekili.DB.profile.packs[ww.PACK].lists = {
            default = { { enabled = true, action = "berserker_stance", criteria = criteria } },
        }
        H.Hekili:LoadScripts()
        local out = H.Hekili.Engine.Output.Primary
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        assert(headless.cycle(H, t + 0.2))
        assert.are.same({}, H.errors)
        assert.are.equal("berserker_stance", out.recs[1] and out.recs[1].actionName)
        -- a known fight length (the replay's answer, loop.lua R42): out of combat (time 0) all of a 100 s fight is
        -- left, a share of 1 > 40%, so the negated line reads false and hides
        H.Hekili.GetGreatestTTD = function()
            return 100
        end
        assert(headless.cycle(H, t + 0.4))
        assert.are.same({}, H.errors)
        assert.is_nil(out.recs[1] and out.recs[1].actionName)
    end)

    -- (TR-A review minor 2) rule 18 drops a walk-time addend alone; what is left of the sum is still wowsims's 0-1
    -- against the percent read, so it is written times 100 too (either side of the sum)
    it("scales a sum that lost its walk-time addend against a percent read", function()
        local walk = { math = { op = "OpDiv", lhs = { unitDistance = {} }, rhs = const("7") } }
        local text = apl.translate({
            priorityList = {
                cast(100, cmp("OpLt", pctRead, { math = { op = "OpAdd", lhs = const("20%"), rhs = walk } })),
                cast(200, cmp("OpLt", pctRead, { math = { op = "OpAdd", lhs = walk, rhs = const("20%") } })),
                cast(400, cmp("OpLt", pctRead, { math = { op = "OpSub", lhs = const("20%"), rhs = walk } })),
            },
        }, ctx({}))
        assert.are.equal(
            table.concat({
                "actions=strike,if=mana.pct_lo<(0.2*100)",
                "actions+=/big_hit,if=mana.pct_lo<(0.2*100)",
                "actions+=/dot,if=mana.pct_lo<(0.2*100)",
            }, "\n"),
            text
        )
        assert.is_true(eval(text:match("^actions=strike,if=(.-)\n"), world(15, true)))
        assert.is_false(eval(text:match("^actions=strike,if=(.-)\n"), world(25, true)))
    end)

    it("reads remainingTimePercent as a 0-1 share against a number, as wowsims does", function()
        local text = apl.translate(
            { priorityList = { cast(100, cmp("OpGt", { remainingTimePercent = {} }, const("40%"))) } },
            ctx({})
        )
        local a = text:match("^actions=strike,if=(.*)$")
        assert.is_true(eval(a, { time = 100, fight_remains = 100, fight_remains_known = true }))
        assert.is_false(eval(a, { time = 150, fight_remains = 50, fight_remains_known = true }))
        assert.is_false(eval(a, { time = 0, fight_remains = 3600, fight_remains_known = false }))
    end)
end)
