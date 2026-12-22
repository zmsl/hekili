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
    H.ctl.power[1] = 100
    H.Hekili.Engine.settings.specs[ww.SPEC].cycle = true
    lines({ "rend" })
    assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
    for k = 1, plates or 1 do
        mw.plate(H, k)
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
