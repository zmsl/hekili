-- tests/Forever/driver_alloc_spec.lua (audit first wave, Task 2): Hekili.Update run through the real engine frame
-- (Engine/Driver.lua's OnUpdate) as headless Arms. The Driver reuses one coroutine, so a warmed-up Update through it
-- allocates nothing, AddToStack draws only on its pool, every due frame runs exactly one Update body, and the thread
-- is recreated after a snapshot drops it mid-Update or an Update raises.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

describe("Engine/Driver.lua through the engine frame", function()
    local H, f, upd, runs, ran, t

    before_each(function()
        H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        t = H.ctl.now + 0.2
        assert(headless.cycle(H, t))
        f = H.ns.EngineFrame
        upd, runs = H.Hekili.Update, 0
        H.Hekili.Update = function(...)
            runs, ran = runs + 1, coroutine.running()
            return upd(...)
        end
    end)

    after_each(function()
        H.Hekili.Update = upd
        H.Hekili.Engine.settings.specs[ww.SPEC].cycle = false
    end)

    -- The clock and the timers on, then one due refresh: frames until the Driver finishes the Update it starts.
    local function tick()
        t = t + 0.2
        H.ctl.now = t
        H.RunTimers(t)
        f.refreshTimer = 10
        local frames = 0
        repeat
            f.__scripts.OnUpdate(f, 0.01)
            frames = frames + 1
            assert(frames < 1000, "the Update never finished")
        until not f:IsThreadActive()
    end

    -- Bytes per refresh over n refreshes after warm-up. The collector stays stopped across the window: a GC cycle
    -- completing between two refreshes would free what the next one rebuilds once (the thread's stack, interned
    -- strings, VM buffers: a cost per cycle, not per Update) and land it on one measured refresh. As in
    -- tests/Game/State/helpers/alloc.lua: collect, absorb that rebuild through the measured path itself, then measure.
    -- `during` runs between the absorbing refresh and the window (to install a measuring wrapper).
    local function perUpdate(n, during)
        collectgarbage("collect")
        collectgarbage("collect")
        collectgarbage("stop")
        tick()
        if during then
            during()
        end
        local b = collectgarbage("count")
        for _ = 1, n do
            tick()
        end
        local d = (collectgarbage("count") - b) * 1024 / n
        collectgarbage("restart")
        return d
    end

    it("allocates 0 B per Update after warm-up, AddToStack included, and runs one Update body per refresh", function()
        -- warm-up: 35 refreshes, past the Driver's 30-sample FPS window filling (its array grows to 32 slots)
        for _ = 1, 35 do
            tick()
        end
        assert.are.equal(35, runs)
        local add, stackBytes, stackCalls = H.Hekili.AddToStack, 0, 0
        local bytes = perUpdate(45, function()
            H.Hekili.AddToStack = function(...)
                local b = collectgarbage("count")
                add(...)
                stackBytes, stackCalls = stackBytes + (collectgarbage("count") - b), stackCalls + 1
            end
        end)
        H.Hekili.AddToStack = add
        assert.are.equal(81, runs)
        assert.is_true(stackCalls > 0)
        assert.are.equal(0, stackBytes * 1024)
        assert.are.equal(0, bytes)
        assert.are.same({}, H.errors)
    end)

    it("allocates 0 B per Update with label=/label_if= and icon=/icon_if= on every default entry", function()
        local pack = H.Hekili.Engine.Output.Primary.recs[1].pack
        for name, list in pairs(H.Hekili.DB.profile.packs[pack].lists) do
            for id, e in ipairs(list) do
                e.label, e.label_if, e.icon, e.icon_if = "R6", "time>=0", "Interface/Icons/X", "time>=0"
                H.Hekili:LoadScript(pack, name, id)
            end
        end
        for _ = 1, 35 do
            tick()
        end
        local bytes = perUpdate(45)
        local r = H.Hekili.Engine.Output.Primary.recs[1]
        assert.are.equal("R6", r.label)
        assert.are.equal(134400, r.iconOverride) -- the path's file ID (the fake client's answer)
        assert.are.equal(0, bytes)
        assert.are.same({}, H.errors)
    end)

    -- windows design v6 R08: the owner's flapping pair (W09) on top of the priority, an APL window from the `windows`
    -- list: every Update opens and closes it in each slot (two restarts a slot), sends OPEN and CLOSE from slot 1
    -- (VS.WindowOp) and the next Drain replays them; nothing allocates.
    it("allocates 0 B per Update with an open and a close line on an APL window firing in every slot", function()
        local pack = H.Hekili.Engine.Output.Primary.recs[1].pack
        local lists = H.Hekili.DB.profile.packs[pack].lists
        lists.windows = { { action = "window", window_name = "aw", duration = "6", enabled = true } }
        -- precombat is walked first (out of combat its pick would end the walk before the default list)
        table.insert(lists.precombat, 1, { action = "close_window", window_name = "aw", enabled = true })
        table.insert(lists.precombat, 1, { action = "open_window", window_name = "aw", enabled = true })
        H.Hekili:LoadScripts()
        local sent, op = 0, H.ns.VirtualState.WindowOp
        H.ns.VirtualState.WindowOp = function(...)
            sent = sent + 1
            return op(...)
        end
        for _ = 1, 35 do
            tick()
        end
        local bytes = perUpdate(45)
        H.ns.VirtualState.WindowOp = op
        assert.are.equal(2, H.Hekili.Engine.Output.Primary.recs[1].restarts)
        assert.is_true(sent >= 160, tostring(sent)) -- OPEN and CLOSE per Update (Primary and AOE may both send)
        assert.are.equal(0, bytes)
        -- the flapping pair's warning (L1205), once for the session: its message is built only then
        assert.are.equal(1, #H.errors)
        assert.is_truthy(H.errors[1]:find("opened and closed by lines in the same recommendation", 1, true))
    end)

    -- windows design v6 §6: sequences acting in every slot. A bare close line aborts the strict sequence each slot (the
    -- hold's walk of the normal lists, CLOSE, a restart), its start test passes and the final pick opens it (the chosen
    -- OPEN); the plain one parks by its skip line (its member never castable) and its restart_sequence line sends it
    -- back to step 1 (STEP). Precombat, out of combat, as above: in combat this Update allocates about 0.3 B without
    -- any sequence line (measured 2026-11-16, 300 warm-up Updates), a cost outside the sequence paths.
    -- The given lines on top of precombat, applied as an edit; then 35 warm-up Updates and the bytes over 45 more, with
    -- the operations sent in the window counted by code (OPEN, CLOSE, STEP).
    local function sequenceRun(text)
        local pack = H.Hekili.Engine.Output.Primary.recs[1].pack
        local lists = H.Hekili.DB.profile.packs[pack].lists
        local add = H.Hekili:ParseActionList(text, true)
        for i = #add, 1, -1 do
            add[i].enabled = true
            table.insert(lists.precombat, 1, add[i])
        end
        H.Hekili:LoadScripts()
        H.Hekili:ReviewPacks()
        H.Hekili.Scripts:ApplyWindows(pack)
        H.Hekili.State:BuildWindows()
        H.ns.VirtualState.Drain(H.ctl.now)
        local codes, op = { 0, 0, 0 }, H.ns.VirtualState.WindowOp
        H.ns.VirtualState.WindowOp = function(key, code, arg)
            codes[code] = codes[code] + 1
            return op(key, code, arg)
        end
        for _ = 1, 35 do
            tick()
        end
        codes[1], codes[2], codes[3] = 0, 0, 0
        local bytes = perUpdate(45)
        H.ns.VirtualState.WindowOp = op
        return codes, bytes
    end

    it("allocates 0 B per Update with a strict and a plain sequence acting in every slot", function()
        local codes, bytes = sequenceRun(
            "actions+=/restart_sequence,name=p,if=window.p.done\nactions+=/sequence,name=p:defensive_stance,if=time<0\n"
                .. "actions+=/close_window,name=s\nactions+=/strict_sequence,name=s:bloodrage:berserker_stance\n"
        )
        assert.is_true(codes[1] >= 45 and codes[2] >= 45 and codes[3] >= 45, table.concat(codes, " "))
        local restarts = H.Hekili.Engine.Output.Primary.recs[1].restarts
        assert.is_true(restarts >= 3, tostring(restarts))
        assert.are.equal(0, bytes)
        -- the bare close line against the chosen OPEN: the sequence's flapping warning (Fable L1286), once
        assert.are.equal(1, #H.errors)
        assert.is_truthy(H.errors[1]:find("sequence '%s' was closed by a close_window line", 1, true), H.errors[1])
        local keys = H.Hekili.ErrorKeys -- formatted (H.errors holds the template)
        assert.is_truthy(keys[#keys]:find("sequence 's' was closed", 1, true), keys[#keys])
    end)

    -- The held steady state: the strict sequence stays up (nothing is cast), so every slot runs the hold (the normal
    -- lists for window and off-GCD lines, the give-up's test with the GCD ready, the hidden list under the bypass).
    it("allocates 0 B per Update while a strict sequence holds the walk", function()
        local codes, bytes = sequenceRun("actions+=/strict_sequence,name=s:bloodrage:berserker_stance\n")
        assert.are.equal(0, codes[2], table.concat(codes, " ")) -- never given up: both members stay castable
        assert.is_true(codes[1] < 10, table.concat(codes, " ")) -- held: reopened only after its 4 s step_timeout
        assert.is_true(codes[1] >= 1, table.concat(codes, " ")) -- and that reopen falls inside the measured Updates
        assert.are.equal(0, bytes)
        assert.are.same({}, H.errors)
    end)

    -- (review M2) The give-up's allow_skip STEP and its restart in every Update: slot 1 holds bloodrage, the forecast
    -- casts it, and slot 2's give-up steps past member 2 (never castable) to member 3 and restarts the walk there.
    it("allocates 0 B per Update with an allow_skip give-up stepping and restarting in every Update", function()
        local _, bytes = sequenceRun(
            "actions+=/strict_sequence,name=s,start_on_first=1,allow_skip=1,hold_off_gcd=1"
                .. ":bloodrage,use_off_gcd=1:defensive_stance,if=time<0:berserker_stance\n"
        )
        local recs = H.Hekili.Engine.Output.Primary.recs
        assert.are.equal("bloodrage", recs[1].actionName)
        assert.are.equal("berserker_stance", recs[2].actionName)
        assert.are.equal(1, recs[2].restarts)
        assert.are.equal(0, bytes)
        assert.are.same({}, H.errors)
    end)

    -- (review M7) A key's first operation inside the measured window: its snapshot counters were built where the keys
    -- are applied (Scripts.lua ApplyWindows), not on that first send in the walk. Window bw (1 s) opens again and again
    -- through the warm-up, so the send path itself is warm; aw sends first once the gate opens in the window.
    it("allocates 0 B per Update when a window key sends its first operation inside the measured window", function()
        local gate = false
        H.Hekili.Class.kit:RegisterStateExpr("test_gate", function()
            return gate
        end)
        local pack = H.Hekili.Engine.Output.Primary.recs[1].pack
        local lists = H.Hekili.DB.profile.packs[pack].lists
        lists.windows = {
            { action = "window", window_name = "aw", duration = "6", enabled = true },
            { action = "window", window_name = "bw", duration = "1", enabled = true },
        }
        local add = H.Hekili:ParseActionList(
            "actions+=/open_window,name=bw\nactions+=/open_window,name=aw,if=test_gate\n",
            true
        )
        for i = #add, 1, -1 do
            add[i].enabled = true
            table.insert(lists.precombat, 1, add[i])
        end
        H.Hekili:LoadScripts()
        H.Hekili:ReviewPacks()
        H.Hekili.Scripts:ApplyWindows(pack)
        H.Hekili.State:BuildWindows()
        H.ns.VirtualState.Drain(H.ctl.now)
        local aw, bw, op = 0, 0, H.ns.VirtualState.WindowOp
        H.ns.VirtualState.WindowOp = function(key, ...)
            if key:find(":aw#", 1, true) then
                aw = aw + 1
            else
                bw = bw + 1
            end
            return op(key, ...)
        end
        for _ = 1, 35 do
            tick()
        end
        assert.are.equal(0, aw)
        assert.is_true(bw >= 5, tostring(bw))
        local bytes = perUpdate(45, function()
            gate = true
        end)
        H.ns.VirtualState.WindowOp = op
        assert.is_true(aw >= 1, tostring(aw))
        assert.are.equal(0, bytes)
        assert.are.same({}, H.errors)
    end)

    -- Option D review I1: Recommend Target Swaps on, three mobs all carrying the DoT (the feature's resting state): the
    -- swap lines (cycle_targets=1 and other_target=1) find no other target every Update and build nothing. The enemy
    -- count grows each refresh, the count with it (all DoTed), so text built from the counts would be new each time
    -- (an unchanged text is interned once and would read 0 here).
    it("allocates 0 B per Update with Recommend Target Swaps on and every enemy carrying the DoT", function()
        local rendId = H.Hekili.Class.auras.rend.id
        H.Hekili.DB.profile.packs[ww.PACK].lists = {
            default = {
                { enabled = true, action = "rend", criteria = "!debuff.rend.up", cycle_targets = 1 },
                { enabled = true, action = "rend", other_target = 1 },
                { enabled = true, action = "battle_shout" },
            },
        }
        H.Hekili:LoadScripts()
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        H.ctl.power[1] = 100 -- the rage for Rend and Battle Shout
        local enemies = 3
        H.ns.Facade.DebuffCount = function(id)
            return id == rendId and enemies or 0
        end
        H.ns.getNumberTargets = function()
            return enemies, enemies
        end
        H.ctl.auras.target.HARMFUL[1] = {
            name = "Rend",
            spellId = rendId,
            expirationTime = H.ctl.now + 600,
            duration = 21,
            applications = 1,
            sourceUnit = "player",
        }
        H.Fire("UNIT_AURA", "target")
        H.Hekili.Engine.settings.specs[ww.SPEC].cycle = true
        for _ = 1, 35 do
            tick()
        end
        local st = H.Hekili.State
        local setup, setupFn, upd_ = 0, st.SetupCycle, H.Hekili.Update
        local bytes = perUpdate(45, function()
            st.SetupCycle = function(...)
                setup = setup + 1
                return setupFn(...)
            end
            H.Hekili.Update = function(...)
                enemies = enemies + 1
                return upd_(...)
            end
        end)
        st.SetupCycle = setupFn
        assert.is_true(setup >= 90, "both swap lines set up a cycle every Update: " .. setup)
        assert.are.equal("battle_shout", H.Hekili.Engine.Output.Primary.recs[1].actionName)
        assert.are.equal(0, bytes)
        assert.are.same({}, H.errors)
    end)

    it("still sees an allocation of about 100 B per Update", function()
        for _ = 1, 35 do
            tick()
        end
        local sink = {}
        H.Hekili.Update = function(...)
            sink[runs % 2 + 1] = { 1, 2, 3, 4 } -- a table and its 4-slot array: 128 B on 64-bit Lua 5.1
            runs = runs + 1
            return upd(...)
        end
        assert.is_true(perUpdate(45) >= 100)
    end)

    it("starts a fresh thread after a snapshot drops one mid-Update, and never resumes the dropped one", function()
        tick()
        local perf = H.Hekili.Engine.settings.performance
        local budget = perf.frameBudget
        perf.frameBudget = 1e-9 -- yields at every Yield site
        f.refreshTimer = 10
        f.__scripts.OnUpdate(f, 0.01)
        local stale = f.activeThread
        assert.is_true(f:IsThreadActive())
        perf.frameBudget = budget
        H.Hekili.SaveDebugSnapshot = function()
            return false
        end
        H.Hekili:MakeSnapshot()
        assert.is_nil(f.activeThread)
        local out = H.Hekili.Engine.Output.Primary
        local v, n = out.version, runs
        tick()
        assert.are.equal(n + 1, runs)
        assert.are.equal(v + 1, out.version)
        assert.are.equal("suspended", coroutine.status(stale))
        assert.is_truthy(ran) -- the Update ran in a thread, and not the dropped one
        assert.are_not.equal(stale, ran)
    end)

    it("keeps no paused Update when Hekili is switched off, and reads values then", function()
        tick()
        local perf = H.Hekili.Engine.settings.performance
        local budget = perf.frameBudget
        perf.frameBudget = 1e-9 -- yields at every Yield site
        f.refreshTimer = 10
        f.__scripts.OnUpdate(f, 0.01)
        local stale = f.activeThread
        assert.is_true(f:IsThreadActive())
        perf.frameBudget = budget
        H.Hekili:OnDisable()
        assert.is_falsy(f:IsThreadActive())
        assert.is_table((H.Hekili.Engine.Evaluate(ww.PACK, "default", 1, nil, {})))
        H.Hekili:OnEnable()
        local n = runs
        tick()
        assert.are.equal(n + 1, runs)
        assert.are_not.equal(stale, ran)
        assert.are.same({}, H.errors)
    end)

    it("runs the next Update after one raises", function()
        tick()
        local thrown = false
        H.Hekili.Update = function(...)
            runs = runs + 1
            if not thrown then
                thrown = true
                error("TacoDog: injected")
            end
            return upd(...)
        end
        tick()
        assert.is_true(thrown)
        assert.is_true(#H.errors > 0)
        local out = H.Hekili.Engine.Output.Primary
        local v, n = out.version, runs
        tick()
        assert.are.equal(n + 1, runs)
        assert.are.equal(v + 1, out.version)
    end)
end)
