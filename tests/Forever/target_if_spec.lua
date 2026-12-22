-- tests/Forever/target_if_spec.lua (lane TIF-E, target-if-design.md revision 3): the Target Condition (`target_if`).
-- The current target first, else another enemy that surely meets it (the swap mark), else the entry is skipped. The
-- bed: a headless Arms instance with plates (helpers/map_world.lua) in the open world ("A") and a dungeon under the Map
-- restriction ("C"), its priority replaced by the lines of each case over a Battle Shout filler. Nothing is stubbed but
-- the two libraries: the plates' health and time to die are what `lib` says.
local headless = require("Game.harness.headless")
local mw = require("Forever.helpers.map_world")
local ww = require("Forever.helpers.warrior_world")

local H, st, scripts, t, lib

-- An entry from `key=value` text; `if` its Conditions.
local function entry(line)
    local e = { enabled = true, action = line[1] }
    for k, v in pairs(line) do
        if k ~= 1 then
            e[k == "C" and "criteria" or k == "T" and "target_if" or k] = v
        end
    end
    return e
end

local function lines(...)
    local list = {}
    for i, l in ipairs({ ... }) do
        list[i] = entry(l)
    end
    list[#list + 1] = entry({ "battle_shout" })
    H.Hekili.DB.profile.packs[ww.PACK].lists = { default = list }
    H.Hekili:LoadScripts()
end

local function script(i)
    return scripts.DB[ww.PACK .. ":default:" .. (i or 1)]
end

local function tick(dt)
    t = math.max(t, H.ctl.now) + (dt or 0.2)
    assert.is_true(headless.cycle(H, t))
    assert.are.same({}, H.errors)
end

-- The queue as text: the action, `@cycle` for a swap.
local function shown(n)
    local out, s = H.Hekili.Engine.Output.Primary, {}
    for i = 1, math.min(n or 1, out.count) do
        local r = out.recs[i]
        s[i] = r.actionName .. (r.indicator and r.indicator ~= "" and "@" .. r.indicator or "")
    end
    return table.concat(s, " ")
end

-- The two libraries: `lib.health[k]` = { lo, hi } or nil (priming), `lib.ttd[k]` seconds or nil.
local function install()
    lib = { health = {}, ttd = {}, watches = 0, open = {} }
    local stub = rawget(H.env, "LibStub")
    local hv = {}
    function hv:IsAvailable()
        return false, "unavailable", "unproven"
    end
    function hv:GetSelfTest() end
    function hv:Watch(owner, spec)
        assert(owner == "Hekili Target Condition" and spec.kind == "health" and spec.step == 5)
        if lib.refuse then
            return nil, "pool-limit"
        end
        local k = tonumber(spec.unit:match("%d+"))
        lib.watches = lib.watches + 1
        lib.open[k] = (lib.open[k] or 0) + 1
        return {
            State = function()
                return lib.health[k] and "live" or "priming"
            end,
            Get = function()
                return lib.health[k][1], lib.health[k][2]
            end,
            Release = function()
                lib.open[k] = lib.open[k] - 1
            end,
        }
    end
    stub.libs["LibHiddenValues-1.0"], stub.minors["LibHiddenValues-1.0"] = hv, 99
    local td = {}
    function td:Track(_, unit)
        local k = tonumber(unit:match("%d+")) or 0
        return {
            Get = function()
                local v = lib.ttd[k]
                return v, v, v, v and "live" or "priming", nil, k + 1
            end,
            Release = function() end,
        }
    end
    function td:HintBelow()
        return true
    end
    stub.libs["LibTimeToDie-1.0"], stub.minors["LibTimeToDie-1.0"] = td, 99
end
local function cell(k, lo)
    lib.health[k] = lo and { lo, lo + (lo == 100 and 0 or 5) }
end

local function range(k, on)
    H.ctl.inRange["nameplate" .. k] = on
end

-- time enough for the hold, and for the published set
local function settle(dt)
    for _ = 1, 4 do
        tick(dt or 0.2)
    end
end

local casts = 0
local function cast(id)
    casts = casts + 1
    H.ctl.now = H.ctl.now + 0.05
    H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ti" .. casts, id)
    tick()
end

local function boot(world, plates)
    H = mw.new(world)
    st, scripts, t = H.Hekili.State, H.Hekili.Scripts, H.ctl.now
    if world == "A" then
        H.ctl.combat, H.ctl.auraError.target = true, true
        H.Fire("PLAYER_REGEN_DISABLED")
    end
    install()
    H.ctl.power[1] = 100
    H.Hekili.Engine.settings.specs[ww.SPEC].cycle = true
    lines({ "rend" })
    assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
    for k = 1, plates or 1 do
        mw.plate(H, k)
        range(k, true)
    end
    mw.target(H, 1)
    tick()
end

describe("Target Condition on the current target (steps 1 and 3)", function()
    it("is part of the entry's condition: both must be met", function()
        boot("A")
        for _, c in ipairs({
            { T = "rage>=50", shows = "rend" },
            { T = "rage<50", shows = "battle_shout" },
            { T = "rage>=50", C = "active_enemies=1", shows = "rend" },
            { T = "rage>=50", C = "active_enemies>1", shows = "battle_shout" },
            { T = "rage<50|active_enemies=1", C = "rage>=50", shows = "rend" },
            { T = "active_enemies=1", C = "rage<50|rage>90 -- why", shows = "rend" },
            { T = "active_enemies=2 -- why\n", C = "rage<50|rage>90", shows = "battle_shout" },
            { T = "first:rage>=50", shows = "rend" },
        }) do
            lines({ "rend", T = c.T, C = c.C })
            assert.is_nil(script().Error, c.T)
            tick()
            assert.are.equal(c.shows, shown(), c.T .. " / " .. tostring(c.C))
        end
    end)

    -- the help and the wiki say so: at its limit the client's own answer makes the health exactly 20
    it("Execute at its limit: the health reads exactly 20, so `<=20` shows it and `<20` does not", function()
        for _, world in ipairs({ "A", "C" }) do
            boot(world)
            local usable = H.ctl.usable or {}
            H.ctl.usable = usable
            local function answer(yes)
                for _, id in ipairs({ 5308, 20658, 20660, 20661, 20662 }) do
                    usable[id] = { yes, false }
                end
                tick()
                tick()
            end
            for _, c in ipairs({ { "<=20", "execute" }, { "<20", "battle_shout" } }) do
                for _, key in ipairs({ "T", "C" }) do
                    lines({ "execute", [key] = "target.health.pct" .. c[1] })
                    answer(false)
                    assert.are.equal("battle_shout", shown(), world .. c[1])
                    assert.is_true(st.target.health.pct > 20)
                    answer(true)
                    assert.are.equal(20, st.target.health.pct)
                    assert.are.equal(c[2], shown(), world .. key .. c[1])
                end
            end
        end
    end)

    it("leaves the stored entry as it is", function()
        boot("A")
        lines({ "rend", T = "refreshable", C = "rage>50" })
        local e = H.Hekili.DB.profile.packs[ww.PACK].lists.default[1]
        assert.are.same({ "refreshable", "rage>50" }, { e.target_if, e.criteria })
        assert.are.equal("(refreshable)&(rage.current>50)", script().SimC)
    end)

    it("adds its own recheck times: Rend comes back when it runs low", function()
        boot("A")
        lines({ "rend", T = "refreshable" })
        cast(H.Hekili.Class.abilities.rend.id)
        assert.are.equal("battle_shout", shown())
        lines({ "rend", T = "refreshable", C = "rage>1" })
        H.Hekili.DB.profile.packs[ww.PACK].lists.default[2] = nil
        H.Hekili:LoadScripts()
        tick(8)
        tick()
        local r = H.Hekili.Engine.Output.Primary.recs[1]
        assert.are.equal("rend", r.actionName)
        assert.is_true(r.exact_time - H.ctl.now > 1)
    end)

    it("is no condition when it compares enemies or makes a number", function()
        boot("A")
        for _, T in ipairs({
            "min:target.time_to_die",
            " max:debuff.rend.remains",
            "min:rage<50",
            "debuff.rend.remains",
            "remains",
            "(stack)",
            "target.time_to_die+5",
            "1",
            "",
            "  ",
        }) do
            lines({ "rend", T = T, C = "rage>50" })
            assert.are.equal("rage.current>50", script().SimC, T)
            tick()
            assert.are.equal("rend", shown(), T)
        end
    end)

    it(
        "counts as none when it does not compile by itself: the entry's Conditions stay, and the load goes on",
        function()
            boot("A", 2)
            local function load(...)
                lines(...)
                for i in ipairs(H.errors) do -- the parser's notes on a text it cannot read, as ever
                    H.errors[i] = nil
                end
            end
            for _, T in ipairs({
                "rage>500)|(rage<3", -- balances once the two are joined
                "(rage>5",
                "druid.rip.ticks_gained_on_refresh",
                "combo_points>3",
                "rage>5 rage",
            }) do
                local e = entry({ "rend", T = T, C = "rage>50" })
                assert.is_string(scripts:TargetError(e), T) -- what the editor asks
                assert.is_string(scripts:TargetError(entry({ "rend", T = T })), T)
                load({ "rend", T = T, C = "rage>50" }, { "rend", T = T })
                assert.is_nil(script(2).Other, T) -- alone it is the entry's own condition, and its error
                assert.is_string(script(2).Error, T)
                assert.is_nil(script().Error, T)
                assert.is_nil(script().TargetIf, T)
                assert.are.equal("rage.current>50", script().SimC, T)
                settle()
                assert.are.equal("rend", shown(), T)
                load({ "rend", T = T }) -- without Conditions: skipped
                settle()
                assert.are.equal("battle_shout", shown(), T)
                load({ "rend", T = T, C = "rage<50" })
                settle()
                assert.are.equal("battle_shout", shown(), T)
            end
            for _, T in ipairs({ "refreshable", "rage>5", "min:rage", "" }) do
                assert.is_nil(scripts:TargetError(entry({ "rend", T = T, C = "rage>1" })), T)
            end
            -- broken Conditions are the entry's own error, not made whole by the join
            load({ "rend", T = "rage>5", C = "(rage>1" }, { "rend", T = "rage<5", C = "rage>1)|(rage<3" })
            assert.is_string(script().Error)
            assert.are.equal("rage.current>1)|(rage.current<3", script(2).SimC) -- as without a Target Condition
        end
    )

    it("is read on an ability's entry only", function()
        boot("A")
        lines({ "pool_resource", T = "rage<50", C = "rage>5000" })
        assert.are.equal("rage.current>5000", script().SimC)
    end)

    it("declares its thresholds and guards, unless it is no condition", function()
        boot("A")
        lines({ "execute", T = "target.health.pct<=35", C = "rage>1" }, { "rend", T = "min:target.health.pct<35" })
        assert.is_table(script(1).Bands)
        assert.is_nil(script(2).Bands)
        lines({ "rend", T = "health.known&health.pct<50" }, { "rend", T = "target.casting" }, { "rend", T = "rage>1" })
        assert.is_true(script(1).NeedsHealth)
        assert.is_true(script(2).NeedsCast)
        assert.is_false(script(3).NeedsHealth or script(3).NeedsCast)
    end)
end)

for _, world in ipairs({ "A", "C" }) do
    describe("Target Condition on another enemy (step 2), world " .. world, function()
        local REND

        local function up(plates)
            boot(world, plates or 3)
            REND = H.Hekili.Class.abilities.rend.id
        end

        -- Rend cast on mob k, then the target back on mob 1
        local function rendOn(k)
            mw.target(H, k)
            tick()
            cast(REND)
            mw.target(H, 1)
            tick()
        end

        it("shows the swap when the current target does not meet it and another surely does", function()
            up()
            lines({ "rend", T = "refreshable" })
            settle()
            assert.are.equal("rend", shown())
            rendOn(1)
            settle()
            assert.are.equal("rend@cycle", shown())
            rendOn(2)
            settle()
            assert.are.equal("rend@cycle", shown())
            rendOn(3)
            settle()
            assert.are.equal("battle_shout", shown())
        end)

        it("needs Allow Target Swaps, and a second enemy", function()
            up()
            lines({ "rend", T = "refreshable" })
            rendOn(1)
            H.Hekili.Engine.settings.specs[ww.SPEC].cycle = false
            settle()
            assert.are.equal("battle_shout", shown())
            H.Hekili.Engine.settings.specs[ww.SPEC].cycle = true
            settle()
            assert.are.equal("rend@cycle", shown())
            mw.unplate(H, 2)
            mw.unplate(H, 3)
            settle()
            assert.are.equal("battle_shout", shown())
        end)

        it("one clean mob is one swap in the forecast", function()
            up(2)
            lines({ "rend", T = "refreshable" })
            rendOn(1)
            settle()
            assert.are.equal("rend@cycle battle_shout", (shown(3):gsub("^(%S+ %S+).*", "%1")))
            assert.is_nil(shown(3):find("@cycle.*@cycle"))
        end)

        it("judges both parts on the same enemy, and tries nobody else when the current target meets it", function()
            up()
            lines({ "rend", T = "!debuff.rend.up&target.health.pct>30", C = "target.health.pct>60" })
            rendOn(1)
            cell(2, 40)
            cell(3, 10)
            settle()
            assert.are.equal("battle_shout", shown())
            cell(2, 65)
            settle()
            assert.are.equal("rend@cycle", shown())
            lines({ "rend", T = "debuff.rend.up", C = "rage<5" }) -- the current target meets it, C fails
            settle()
            assert.are.equal("battle_shout", shown())
        end)

        it("Execute: the low mob, by the cell's both ends, whatever the client says of the current target", function()
            up()
            H.ctl.usable = H.ctl.usable or {}
            lines({ "execute", T = "target.health.pct<=20" })
            for _, c in ipairs({ { 25 }, { 20 }, { 15, "execute@cycle" }, { 0, "execute@cycle" }, { nil } }) do
                cell(2, c[1])
                settle(0.3) -- a read that drops out keeps its last cell for up to a second
                assert.are.equal(c[2] or "battle_shout", shown(), tostring(c[1]))
            end
            H.ctl.level.nameplate2 = 59
            lines({ "execute", T = "target.level<60&target.is_add" }) -- no health named: the ability's own gate asks for it
            cell(2, 20)
            settle()
            assert.are.equal("battle_shout", shown())
            cell(2, 15)
            settle()
            assert.are.equal("execute@cycle", shown())
        end)

        it("a health cell must pass at both ends", function()
            up(2)
            rendOn(1)
            for _, c in ipairs({
                { "<18", 15 },
                { "<18", 10, true },
                { ">=40", 35 },
                { ">=40", 40, true },
                { ">42", 40 },
                { "=100", 100, true },
            }) do
                lines({ "rend", T = "debuff.rend.down&target.health_pct" .. c[1] })
                cell(2, c[2])
                settle()
                assert.are.equal(c[3] and "rend@cycle" or "battle_shout", shown(), c[1] .. " at " .. c[2])
            end
        end)

        it("unknown is no, through ! and | too", function()
            up(2)
            rendOn(1)
            for _, T in ipairs({
                "debuff.rend.down&!target.health.pct<50",
                "debuff.rend.down&(target.health.pct>50|rage>1)",
                "debuff.rend.down&!target.time_to_die<10",
                "debuff.rend.down&(target.time_to_die>10|rage>1)",
                "debuff.rend.down&!target.ttd_known",
            }) do
                lines({ "rend", T = T })
                settle()
                assert.are.equal("battle_shout", shown(), T)
            end
            cell(2, 80)
            lib.ttd[2] = 40
            lines({ "rend", T = "debuff.rend.down&target.health.pct>50&target.time_to_die>10" })
            settle()
            assert.are.equal("rend@cycle", shown())
            H.Hekili.bandOff = true
            settle()
            H.Hekili.bandOff = false
            assert.are.equal("battle_shout", shown())
            settle()
            assert.are.equal("rend@cycle", shown())
        end)

        it("a name that cannot be detected bars the swap, not the current target", function()
            up(2)
            local packs = H.Hekili.DB.profile.packs[ww.PACK]
            for _, n in ipairs({
                "target.casting",
                "target.creature_type=undead",
                "target.distance<9",
                "target.time_to_pct_20>3",
                "target.brand_new_name",
                "debuff.sunder_armor.stack_pct>1",
                "debuff.thunder_clap.up", -- any warrior's
                "action.rend.in_range",
                "action.rend.ready_time<1",
                "boss",
                "ticks_remain>1",
                "variable.low",
                "variable.nested",
                "brand_new",
            }) do
                for _, place in ipairs({ "T", "C" }) do
                    lines({
                        "rend",
                        T = place == "T" and "refreshable|" .. n or "refreshable",
                        C = place == "C" and "rage>1|" .. n or nil,
                    })
                    table.insert(
                        packs.lists.default,
                        { action = "variable", var_name = "low", enabled = true, value = "target.health.pct<50" }
                    )
                    table.insert(
                        packs.lists.default,
                        { action = "variable", var_name = "nested", enabled = true, value = "variable.low" }
                    )
                    H.Hekili:LoadScripts()
                    assert.is_nil(script().Other, n .. " in " .. place)
                end
            end
            lines({
                "rend",
                T = "refreshable&variable.rich",
                C = "rage>1&buff.battle_shout.down|active_dot.rend<9&cooldown.execute.up",
            })
            table.insert(
                packs.lists.default,
                { action = "variable", var_name = "rich", enabled = true, value = "rage>50" }
            )
            H.Hekili:LoadScripts()
            assert.is_table(script().Other)
        end)

        it("bare `boss` is the current target outside an encounter: no swap for the add beside it", function()
            up(2)
            H.ctl.level.target, H.ctl.level.nameplate1 = -1, -1
            lines({ "rend", T = "refreshable", C = "boss" })
            tick()
            assert.are.equal("rend", shown())
            rendOn(1)
            settle()
            assert.are.equal("battle_shout", shown())
        end)

        it("holds an enemy half a second before it draws a swap, and drops it at once", function()
            up(2)
            lines({ "rend", T = "refreshable" })
            range(2, false)
            rendOn(1)
            settle()
            assert.are.equal("battle_shout", shown())
            range(2, true)
            tick(0.3)
            tick(0.1)
            assert.are.equal("battle_shout", shown())
            settle()
            assert.are.equal("rend@cycle", shown())
            range(2, false)
            tick()
            tick()
            assert.are.equal("battle_shout", shown())
        end)

        it("a plate flapping at the range edge every 0.3 s draws no swap", function()
            up(2)
            lines({ "rend", T = "refreshable" })
            rendOn(1)
            for i = 1, 30 do -- 9 s: Rend on the current target lasts longer
                range(2, i % 2 == 0)
                tick(0.3)
                if i > 3 then
                    assert.are.equal("battle_shout", shown(), i)
                end
            end
        end)

        it("range: a strike on the next swing asks the distance, a self-centred spell draws no swap", function()
            up(2)
            H.ctl.level.nameplate2 = 59
            H.ctl.distance.target, H.ctl.distance.nameplate1 = 3, 3
            local function ranges(key, r)
                local a = H.Hekili.Class.abilities[key]
                H.ctl.ranges[a.id] = r
                for _, id in ipairs(a.copy) do
                    H.ctl.ranges[id] = r
                end
            end
            ranges("heroic_strike", { 0, 100 }) -- the client answers yes at any distance
            ranges("thunder_clap", { 0, 0 }) -- it has no answer, for any enemy
            for _, c in ipairs({
                { "rend", 9 },
                { "rend", 3, true },
                { "heroic_strike", 9 },
                { "heroic_strike", 3, true },
                { "heroic_strike", 3, true, 9 },
                { "thunder_clap", 9 },
                { "thunder_clap", 3 },
            }) do
                lines({ c[1], T = "target.level<60" })
                H.ctl.distance.nameplate2, H.ctl.distance.target = c[2], c[4] or 3
                settle(0.3)
                assert.are.equal(c[3] and c[1] .. "@cycle" or "battle_shout", shown(), c[1] .. " at " .. c[2])
            end
        end)

        it("the current target's range filter is not the swap's", function()
            up(2)
            local range = H.Hekili.DB.profile.displays.Primary.classic.range
            range.enabled, range.type = true, "xclude"
            H.ctl.level.nameplate2 = 59
            lines({ "rend", T = "target.level<60" }, { "rend" })
            H.ctl.inRange.target = nil
            settle()
            assert.are.equal("rend@cycle", shown())
            H.ctl.level.nameplate2 = 60
            settle()
            assert.are.equal("", shown()) -- the filter is on: not even the filler
        end)

        it("an enemy that may be the current target draws no swap", function()
            up(2)
            H.ctl.level.nameplate2 = 59
            lines({ "rend", T = "target.level<60" })
            settle()
            assert.are.equal("rend@cycle", shown())
            H.ctl.unitIs.nameplate2, H.ctl.unitIs.target = mw.SECRET, mw.SECRET
            settle()
            assert.are.equal("battle_shout", shown())
        end)

        it("a dead enemy draws no swap from the next update on, though the count holds its fall for one", function()
            up(2)
            rendOn(1)
            lines({ "rend", T = "refreshable" })
            settle()
            assert.are.equal("rend@cycle", shown())
            H.ctl.dead.nameplate2 = true
            tick()
            assert.are.equal("battle_shout", shown())
        end)

        it("single-target mode suggests no swap", function()
            up(2)
            lines({ "rend", T = "refreshable" })
            rendOn(1)
            settle()
            assert.are.equal("rend@cycle", shown())
            H.Hekili.Engine.settings.toggles.mode.value = "single"
            settle()
            assert.are.equal("battle_shout", shown())
        end)

        it("judges the enemy at the time of the press: its time to die runs down meanwhile", function()
            up(2)
            rendOn(1)
            lib.ttd[1], lib.ttd[2] = 60, 10
            lines({ "rend", T = "refreshable&target.time_to_die>12" })
            settle(0.5)
            assert.are.equal("battle_shout", shown())
            lib.ttd[2] = 14
            cast(H.Hekili.Class.abilities.battle_shout.id) -- 1.5 s until the next press
            tick()
            assert.are.equal("battle_shout", shown())
            settle(0.5)
            assert.are.equal("rend@cycle", shown())
        end)

        it("a debuff's stacks and one without an end", function()
            up(2)
            rendOn(1)
            rendOn(2)
            local C, answer = H.ns.Facade.C_UnitAuras, nil
            local real = C.GetDebuffDataByIndex
            C.GetDebuffDataByIndex = function(unit, i)
                local a = real(unit, i)
                if not a or unit ~= "nameplate2" then
                    return a
                end
                return setmetatable(answer, { __index = a })
            end
            for _, c in ipairs({
                { "debuff.rend.stack<3", { applications = 2 }, "rend@cycle" },
                { "debuff.rend.stack<3", { applications = 3 }, "battle_shout" },
                { "debuff.rend.down|debuff.rend.remains<15", { expirationTime = 0 }, "battle_shout" },
            }) do
                answer = c[2]
                lines({ "rend", T = "rage<1|" .. c[1], other_target = 1 })
                settle()
                assert.are.equal(c[3], shown(), c[1])
            end
            C.GetDebuffDataByIndex = real
        end)

        it("a condition that raises for another enemy is no", function()
            up(2)
            lines({ "rend", T = "refreshable" })
            rendOn(1)
            settle()
            assert.are.equal("rend@cycle", shown())
            local faults = scripts.Faults
            H.faultsExpected = true
            script().Other.T = function()
                error("test")
            end
            for _ = 1, 4 do
                t = t + 0.2
                assert.is_true(headless.cycle(H, t))
            end
            assert.are.equal("battle_shout", shown())
            assert.is_true(scripts.Faults > faults)
        end)

        it("the current target takes the entry back when it will meet it by the time of the press", function()
            up(2)
            local auras = H.Hekili.Class.auras
            cast(H.Hekili.Class.abilities.battle_shout.id)
            local shout = H.ctl.now + auras.battle_shout.duration
            rendOn(1)
            local rend = H.ctl.now + auras.rend.duration
            settle(0.5)
            rend, shout = rend - t - 0.8, shout - t - 0.8
            for _, c in ipairs({ { 3, "rend@cycle" }, { 1.6, "rend" } }) do
                H.Hekili.DB.profile.packs[ww.PACK].lists = {
                    default = {
                        entry({
                            "rend",
                            -- the other enemy now, this one later (told by no recheck time of its own)
                            T = ("debuff.rend.remains/60<%.4f"):format((rend - c[1]) / 60),
                            C = ("buff.battle_shout.remains<%.2f"):format(shout - 2.2), -- the player in between
                        }),
                    },
                }
                H.Hekili:LoadScripts()
                settle() -- past the hold
                assert.is_true(H.Hekili.Engine.Output.Primary.recs[1].delay > 0.5)
                assert.are.equal(c[2], shown(), c[1])
            end
        end)

        it("a list called for the current target: its call asks that one, its lines each enemy", function()
            up(2)
            rendOn(1)
            H.ctl.level.nameplate2 = 59
            for _, c in ipairs({ { "target.level=60", "rend@cycle" }, { "target.level<60", "battle_shout" } }) do
                H.Hekili.DB.profile.packs[ww.PACK].lists = {
                    default = {
                        { enabled = true, action = "call_action_list", list_name = "dots", criteria = c[1] },
                        entry({ "battle_shout" }),
                    },
                    dots = { entry({ "rend", T = "refreshable&target.level<60" }) },
                }
                H.Hekili:LoadScripts()
                H.Hekili:ReviewPacks() -- the new list is active
                settle()
                assert.are.equal(c[2], shown(), c[1])
            end
        end)

        it("the armed swap outlives an event handled in between, and ends with the cycle", function()
            up(2)
            lines({ "execute", T = "target.health.pct<=20" })
            st.SetupSwap(script())
            local expires, minTTD, maxTTD, aura, swap = st.GetCycleInfo()
            st.SetupCycle(H.Hekili.Class.abilities.rend, true)
            st.SetCycleInfo(expires, minTTD, maxTTD, aura, swap)
            assert.are.equal(script(), st.cycleInfo.swap)
            assert.is_true(st.IsCycling(nil, true))
            st.ClearCycle()
            assert.is_nil(st.cycleInfo.swap)
        end)

        it("an ability's own `usable` still counts for a swap, unless it is about the target's health", function()
            up(2)
            lines({ "rend", T = "refreshable" })
            rendOn(1)
            settle()
            assert.are.equal("rend@cycle", shown())
            local funcs = H.Hekili.Class.abilities.rend.funcs
            local old = funcs.usable
            funcs.usable = function()
                return false, "test"
            end
            settle()
            funcs.usable = old
            assert.are.equal("battle_shout", shown())
        end)

        it("a dead mob neither draws a swap nor blocks one", function()
            up(3)
            lines({ "rend", T = "refreshable" })
            rendOn(1)
            H.ctl.dead.nameplate2 = true
            settle()
            assert.are.equal("rend@cycle", shown()) -- mob 3
            rendOn(3)
            settle()
            assert.are.equal("battle_shout", shown()) -- the corpse is clean, and no enemy
            H.ctl.dead.nameplate3 = true -- it carried Rend
            mw.plate(H, 4)
            range(4, true)
            settle()
            settle()
            assert.are.equal("rend@cycle", shown())
        end)

        it("an enemy about to die draws none: 6 s for a debuff, 2 s without one", function()
            up(2)
            lines({ "rend", T = "refreshable" })
            rendOn(1)
            lines({ "rend", T = "refreshable&target.time_to_die>1" })
            lib.ttd[2] = 12
            settle()
            for _, c in ipairs({
                { 12, "rend@cycle" }, -- long held in range: from here on the time alone decides
                { 5, "battle_shout" },
                { 6.5, "battle_shout" }, -- not surely more than 6
                { 7, "rend@cycle" },
                { 5.6, "rend@cycle" }, -- shown: until it is surely less
                { 5.4, "battle_shout" },
            }) do
                lib.ttd[2] = c[1]
                settle()
                assert.are.equal(c[2], shown(), c[1])
            end
            lines({ "execute", T = "target.time_to_die>0&target.health.pct<=20" })
            cell(2, 10)
            for _, c in ipairs({ { 1.5, "battle_shout" }, { 5, "execute@cycle" } }) do
                lib.ttd[2] = c[1]
                settle(0.1)
                assert.are.equal(c[2], shown())
            end
        end)

        it(
            "other_target=1 leaves the current target out; max_cycle_targets caps; cycle_targets adds nothing",
            function()
                up(3)
                lines({ "rend", T = "refreshable", other_target = 1 })
                settle()
                assert.are.equal("rend@cycle", shown())
                lines({ "rend", T = "refreshable", max_cycle_targets = 1 })
                rendOn(1)
                settle()
                assert.are.equal("battle_shout", shown())
                lines({ "rend", T = "refreshable", max_cycle_targets = 2 })
                settle()
                assert.are.equal("rend@cycle", shown())
                lines({ "rend", T = "target.level>99", cycle_targets = 1 }) -- no longer by the bare count
                settle()
                assert.are.equal("battle_shout", shown())
            end
        )

        it("believes no `none` while the belief cannot tell who carries the debuff", function()
            up(3)
            lines({ "rend", T = "debuff.rend.down" })
            rendOn(1)
            settle()
            assert.are.equal("rend@cycle", shown())
            local real = H.ns.Facade.DebuffCount
            H.ns.Facade.DebuffCount = function() end
            settle()
            H.ns.Facade.DebuffCount = real
            assert.are.equal("battle_shout", shown())
        end)

        it("a plate's token given to another mob: what was known of the first is not its", function()
            up(3)
            lines({ "rend", T = "refreshable" })
            range(3, false)
            rendOn(2)
            rendOn(1)
            settle()
            assert.are.equal("battle_shout", shown()) -- both carry it
            mw.unplate(H, 2) -- in the same frame
            mw.plate(H, 2)
            H.ctl.guid.nameplate2 = world == "A" and "Creature-new" or H.ctl.guid.nameplate2
            H.Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
            range(2, true)
            settle()
            settle()
            assert.are.equal("rend@cycle", shown()) -- a clean mob stands there now
            lines({ "execute", T = "target.health.pct<=20" })
            cell(2, 10)
            settle()
            assert.are.equal("execute@cycle", shown())
            mw.unplate(H, 2)
            mw.plate(H, 2)
            cell(2, nil) -- the library starts the token over
            tick()
            assert.are.equal("battle_shout", shown())
        end)

        it("cast on another enemy, back on the first before it is known: it carries it", function()
            up(2)
            lines({ "rend", T = "refreshable" })
            rendOn(1)
            settle()
            assert.are.equal("rend@cycle", shown())
            mw.target(H, 2)
            tick()
            casts = casts + 1
            H.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", "Cast-ti" .. casts, REND)
            H.ctl.now = H.ctl.now + 0.05
            mw.target(H, 1) -- no update in between
            H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ti" .. casts, REND)
            tick()
            tick()
            assert.are.equal("battle_shout", shown())
            settle()
            assert.are.equal("battle_shout", shown())
        end)

        it("two debuffs on three mobs: each line swaps for its own", function()
            up(3)
            local HAMSTRING = H.Hekili.Class.abilities.hamstring.id
            lines({ "rend", T = "refreshable" }, { "hamstring", T = "refreshable&debuff.rend.up" })
            local function both()
                return shown(1)
            end
            rendOn(1)
            rendOn(2)
            settle()
            assert.are.equal("rend@cycle", both()) -- mob 3 lacks it
            rendOn(3)
            settle()
            assert.are.equal("hamstring", both())
            cast(HAMSTRING)
            settle()
            assert.are.equal("hamstring@cycle", both())
            for k = 2, 3 do
                mw.target(H, k)
                tick()
                cast(HAMSTRING)
                mw.target(H, 1)
                settle()
                assert.are.equal(k == 2 and "hamstring@cycle" or "battle_shout", both(), k)
            end
        end)

        it("a secret level or class bars what names it, on that enemy only", function()
            up(3)
            rendOn(1)
            for _, c in ipairs({
                { "refreshable&target.level>1", "level" },
                { "refreshable&!target.is_boss", "level" },
                { "refreshable&!target.is_boss", "classification" },
                { "refreshable&!(target.level>90)", "level" },
            }) do
                lines({ "rend", T = c[1] })
                local of = H.ctl[c[2]]
                local was = { of.nameplate2, of.nameplate3 }
                of.nameplate2 = mw.SECRET
                settle()
                assert.are.equal("rend@cycle", shown(), c[1]) -- mob 3
                of.nameplate3 = mw.SECRET
                settle()
                assert.are.equal("battle_shout", shown(), c[1] .. " " .. c[2])
                of.nameplate2, of.nameplate3 = was[1], was[2]
            end
        end)

        it("a time to die wobbling round the number moves the icon once, not with every reading", function()
            up(2)
            rendOn(1)
            lines({ "rend", T = "refreshable&target.time_to_die>12" })
            -- mob k's estimate counts down from 16 to 8, up to 0.8 s off, over 8 s
            local function changes(k)
                local n, last = 0, shown()
                for i = 1, 40 do
                    lib.ttd[k] = 16 - 0.2 * i + (i % 2 == 0 and 0.8 or -0.8)
                    tick()
                    n, last = n + (shown() ~= last and 1 or 0), shown()
                end
                return n, last
            end
            lib.ttd[1], lib.ttd[2] = 60, 40
            settle()
            assert.are.equal("rend@cycle", shown())
            assert.are.same({ 1, "battle_shout" }, { changes(2) }) -- another enemy's
            lines({ "rend", T = "target.time_to_die>12" })
            lib.ttd[0], lib.ttd[1], lib.ttd[2] = 40, 40, 60
            settle()
            assert.are.equal("rend", shown())
            assert.are.same({ 1, "rend@cycle" }, { changes(0) }) -- the current target's: LibTimeToDie's own track of it
        end)

        -- The first icon while mob k's estimate alternates between `a` and `b` for 10 s, a filler pressed every 1.6 s
        -- (`idle`: never): its changes, how often its GCD still ran, and the last one.
        local function wobble(k, a, b, idle)
            local n, last, waiting = 0, shown(), 0
            local FILLER = H.Hekili.Class.abilities.battle_shout.id
            for i = 1, 50 do
                lib.ttd[k] = i % 2 == 0 and a or b
                if not idle and i % 8 == 1 then
                    cast(FILLER)
                else
                    tick()
                end
                waiting = waiting + (H.Hekili.Engine.Output.Primary.recs[1].exact_time > H.ctl.now + 0.05 and 1 or 0)
                n, last = n + (shown() ~= last and 1 or 0), shown()
            end
            assert.is_true(idle or waiting > 20, waiting)
            return n, last
        end

        it(
            "a time to die wobbling round the number while the player's casts run: no flicker, in T, in C and in both",
            function()
                for _, c in ipairs({
                    { "refreshable&target.time_to_die>12" },
                    { "refreshable", "target.time_to_die>12" },
                    { "refreshable&target.time_to_die>12", "target.time_to_die>12" },
                }) do
                    for _, idle in ipairs({ false, true }) do
                        up(2)
                        rendOn(1)
                        lib.ttd[1], lib.ttd[2] = 60, 40
                        lines({ "rend", T = c[1], C = c[2] })
                        settle()
                        assert.are.equal("rend@cycle", shown())
                        local what = c[1] .. " / " .. tostring(c[2]) .. (idle and " idle" or "")
                        -- showing: it stays while the number may still be met
                        assert.are.same({ 0, "rend@cycle" }, { wobble(2, 12.9, 13.9, idle) }, what)
                        cast(REND) -- or it would soon be due on the current target
                        -- gone below it, and no way back without a sure yes
                        assert.are.same({ 1, "battle_shout" }, { wobble(2, 10.5, 11.3, idle) }, what)
                    end
                end
            end
        )

        it("the current target's own estimate wobbling while the player's casts run", function()
            for _, idle in ipairs({ false, true }) do
                up(2)
                lines({ "rend", T = "target.time_to_die>12" })
                lib.ttd[0], lib.ttd[1], lib.ttd[2] = 10, 10, 60
                settle()
                assert.are.equal("rend@cycle", shown())
                assert.are.same({ 0, "rend@cycle" }, { wobble(0, 11.5, 12.6, idle) })
                lib.ttd[0] = 40 -- surely long enough: the current target's again, at once
                tick()
                assert.are.equal("rend", shown())
            end
        end)

        it("a health read that drops out for a moment keeps the swap; a longer one ends it", function()
            up(2)
            lines({ "execute", T = "target.health.pct<=20" })
            cell(2, 10)
            settle()
            for i = 1, 20 do
                cell(2, i % 3 == 0 and 10 or nil)
                tick()
                assert.are.equal("execute@cycle", shown(), i)
            end
            cell(2, nil)
            settle(0.3)
            assert.are.equal("battle_shout", shown())
        end)

        it("lets go of the plates' health when no line asks, and when the pull ends", function()
            up(2)
            lines({ "execute", T = "target.health.pct<=20" })
            cell(2, 50)
            settle()
            assert.are.equal(1, lib.open[2])
            lines({ "rend", T = "refreshable" })
            assert.are.equal(0, lib.open[2])
            lines({ "execute", T = "target.health.pct<=20" })
            settle()
            assert.are.equal(1, lib.open[2])
            H.Hekili.Engine.settings.specs[ww.SPEC].cycle = false
            settle()
            assert.are.equal(0, lib.open[2]) -- no swap to ask for
            H.Hekili.Engine.settings.specs[ww.SPEC].cycle = true
            settle()
            assert.are.equal(1, lib.open[2])
            H.ctl.combat = false
            H.Fire("PLAYER_REGEN_ENABLED")
            settle()
            assert.are.equal(0, lib.open[2])
        end)
    end)
end

-- The engine's own cost of it. LuaJIT's compiler allocates while it compiles, so the pass there runs with it off (LJ_JIT=off).
describe("Target Condition's cost", function()
    -- bytes one update makes, and its microseconds, over `n` updates after a warm-up
    local function measure(n)
        for _ = 1, 40 do
            tick()
        end
        local function run(times)
            for _ = 1, times do
                t = t + 0.01
                H.ctl.now = t
                H.ns.TargetIf.Update()
                H.ns.TargetIf.Choose(script(), false)
                if st.cycleInfo.swap then
                    scripts:CheckScript(ww.PACK .. ":default:1")
                end
                st.ClearCycle()
            end
        end
        run(5)
        collectgarbage("collect")
        collectgarbage("stop")
        run(5)
        local before, at = collectgarbage("count"), os.clock()
        run(n)
        local us, bytes = (os.clock() - at) / n * 1e6, (collectgarbage("count") - before) * 1024 / n
        collectgarbage("restart")
        return bytes, us
    end

    for _, plates in ipairs({ 2, 6, 16 }) do
        it("allocates nothing with " .. (plates - 1) .. " other plates", function()
            boot("A", plates)
            lines(
                { "rend", T = "refreshable&target.level>1", C = "rage>5" },
                { "heroic_strike", T = "target.level>1" } -- asks each plate's distance
            )
            cast(H.Hekili.Class.abilities.rend.id)
            st.this_action, st.scriptID = "rend", ww.PACK .. ":default:1"
            local bytes, us = measure(200)
            print(("target_if: %d other plates, %.1f us, %.1f B"):format(plates - 1, us, bytes))
            assert.are.equal(0, bytes)
        end)
    end

    it("a priority without one never samples the plates", function()
        boot("A", 3)
        lines({ "rend", C = "refreshable" }, { "rend", T = "min:target.time_to_die" })
        assert.is_false(H.ns.TargetIf.on)
        H.ns.TargetIf.Update = function()
            error("sampled")
        end
        settle()
    end)
end)
