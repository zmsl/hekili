-- tests/Forever/cdm_layout_spec.lua (lane CDM-2 / C5): the managed Cooldown Manager layout, alone
-- (Options/CooldownManagerLayout.lua against tests/Forever/helpers/cdm_store.lua). Ported from the reviewed
-- LibHiddenValues managed_spec (forever 9d03be787; removed in a1c5a45b9): the caller hands its saved table and a ctx
-- (the wanted auras' entries, their default categories, the items the client built); Manage adds one layout "Hekili" (a
-- copy of the active one with each wanted aura's entry shown), the player reloads, Update checks the result and hides
-- the four viewers (alpha 0) while it holds; Restore puts the player's layouts back (byte-exact when nothing else
-- changed). Plus: an empty store touches nothing; items not built yet keep the check waiting; nothing to arrange.
local Fake = require("Forever.helpers.cdm_store")
local TAG = Fake.TAG

-- 21 is spell A's cooldown (Essential); 22 its aura (a Tracked Buff by default, hidden by the player's layout "Mine");
-- 23 aura B, a Tracked Bar by default; 24 aura C, an icon "Mine" places as a bar; 25 aura D, hidden by "Mine", wanted
-- by nobody at first; 26 aura E, hidden by "Mine", not learned yet. -2: the client's hidden aura category.
local CATALOGUE = { [21] = 0, [22] = 2, [23] = 3, [24] = 2, [25] = 2, [26] = 2 }
local HID = -2

local function playerLayouts()
    return {
        [1] = 5,
        [2] = { [TAG] = 1, [121] = 2 },
        [3] = {
            [TAG] = { [1] = { [1] = { 21, 22, 23, 24 }, [2] = { [3] = { 24 }, [HID] = { 22, 25, 26 } } } },
            [121] = { [2] = { [1] = { 7 } } },
        },
        [4] = { [1] = "Mine", [2] = "Other" },
    }
end

describe("the managed Cooldown Manager layout", function()
    local W, M, store, orig, wanted, hide

    local function ctx(elapsed)
        return { want = wanted, catOf = CATALOGUE, items = W.items, hide = hide, elapsed = elapsed }
    end

    -- The panel's glue: a check tick each second while the check waits (1 s out of combat), else an Update.
    local function tick(n)
        for _ = 1, n or 1 do
            Fake.M.Update(store, ctx(W.combat and 0 or 1))
        end
    end

    local function boot(layouts)
        Fake.new()
        W = Fake.W
        for cd, c in pairs(CATALOGUE) do
            W.catalogue[cd] = c
        end
        W.unlearned = { [26] = true }
        if layouts ~= false then
            W.store = Fake.encode(layouts or playerLayouts())
        end
        orig = W.store
        W.opacity = 0.5 -- the player's Edit Mode opacity (a reload applies it again)
        store, wanted, hide = {}, { { 21, 22 }, { 23 }, { 26 } }, true
        Fake.onLoad = function()
            tick()
        end
        Fake.reload()
        Fake.touched = {}
        M = Fake.M
    end

    local function reload()
        Fake.reload()
        M = Fake.M
    end

    local function mode()
        return { M.Mode() }
    end

    local function layouts()
        return Fake.decode(W.store)
    end

    local function managedAfterReload()
        assert.is_true(M.Manage(store, ctx()))
        reload()
        assert.are.same({ "managed" }, mode())
    end

    after_each(function()
        Fake.restore()
    end)

    it("touches nothing with an empty store: no read, no write, no alpha", function()
        Fake.new()
        W = Fake.W
        local reads, get = 0, Fake.client.C_CooldownViewer.GetLayoutData
        Fake.client.C_CooldownViewer.GetLayoutData = function()
            reads = reads + 1
            return get()
        end
        M = Fake.load()
        for _, st in ipairs({ {}, false }) do
            assert.are.same({ "player" }, { M.Update(st or nil, { want = { { 22 } }, catOf = CATALOGUE }) })
        end
        assert.are.equal(0, reads)
        assert.are.equal(0, W.writes)
        assert.are.same({}, Fake.touched)
        assert.is_false(M.Checking())
    end)

    it("manages: one new layout, the wanted entries shown, a reload, then managed and hidden", function()
        boot()
        assert.are.same({ "player" }, mode())
        assert.are.same({ false }, { M.Pending() })
        assert.is_true(M.Manage(store, ctx()))
        assert.are.same({ true, "manage" }, { M.Pending() })
        assert.are.same({ "pending", "reload" }, mode())
        local t = layouts()
        assert.are.equal(3, t[2][TAG]) -- a new id: the largest + 1, active for the tag
        assert.are.equal(2, t[2][121]) -- another tag's active layout untouched
        assert.are.equal("Hekili", t[4][3])
        -- a copy of "Mine" with 22 (the aura entry, never 21: the cooldown) and 26 (not learned yet) on bars; 23 is one
        assert.are.same({ [1] = { 21, 22, 23, 24 }, [2] = { [3] = { 24, 22, 26 }, [HID] = { 25 } } }, t[3][TAG][3])
        local before = playerLayouts()
        assert.are.same(before[3][TAG][1], t[3][TAG][1])
        assert.are.same(before[3][121], t[3][121])
        assert.are.same(before[4][1], t[4][1])
        assert.are.equal(orig, store.orig) -- the original saved before the write
        assert.are.same({ 0.5, 0.5, 0.5, 0.5 }, Fake.alphas()) -- nothing hidden before the reload
        assert.are.same({}, Fake.touched)

        reload()
        assert.are.same({ false }, { M.Pending() })
        assert.are.same({ "managed" }, mode())
        assert.are.same({ 0, 0, 0, 0 }, Fake.alphas())
        assert.are.same({ 22, 23, 24 }, W.bar) -- 26 is not learned: no item
        assert.are.equal("managed", store.state)
    end)

    it("restores byte-exact after the reload, gives the alpha back, and the next load is the player's", function()
        boot()
        managedAfterReload()
        assert.is_true(M.Restore(store, ctx()))
        assert.are.equal(orig, W.store) -- byte for byte
        assert.are.same({ true, "restore" }, { M.Pending() })
        assert.are.same({ "pending", "reload" }, mode())
        assert.are.same({ 0.5, 0.5, 0.5, 0.5 }, Fake.alphas()) -- given back at once
        assert.are.equal("restoring", store.state) -- the saved original stays until the next load shows it took
        assert.are.equal(orig, store.orig)
        reload()
        assert.are.same({ "player" }, mode())
        assert.is_nil(next(store)) -- the restore took: the saved state is gone
        assert.are.same({ false }, { M.Pending() })
        assert.are.same({ 23, 24 }, W.bar)
        assert.are.same({ 0.5, 0.5, 0.5, 0.5 }, Fake.alphas())
    end)

    it("undoes a manage before the reload with no reload needed", function()
        boot()
        assert.is_true(M.Manage(store, ctx()))
        assert.is_true(M.Restore(store, ctx()))
        assert.are.equal(orig, W.store)
        assert.are.same({ false }, { M.Pending() })
        assert.are.same({ "player" }, mode())
        assert.is_nil(next(store))
    end)

    it("works from an empty store (no layout saved yet) and restores it to empty", function()
        boot(false)
        assert.are.equal("", W.store)
        assert.is_true(M.Manage(store, ctx()))
        local t = layouts()
        assert.are.equal(1, t[2][TAG])
        assert.are.same({ [2] = { [3] = { 22, 26 } } }, t[3][TAG][1]) -- a Tracked Buff with no override is moved to bars
        reload()
        assert.are.same({ "managed" }, mode())
        assert.is_true(M.Restore(store, ctx()))
        assert.are.equal("", W.store)
    end)

    it("reports drift when the player switches to another layout, and manages again to switch back", function()
        boot()
        managedAfterReload()
        -- the player picks "Mine" in the Cooldown Manager's settings: the client saves the store and lays out again
        local t = layouts()
        t[2][TAG] = 1
        W.store = Fake.encode(t)
        Fake.place()
        tick()
        assert.are.same({ "drift", "switched" }, mode())
        assert.are.same({ 0.5, 0.5, 0.5, 0.5 }, Fake.alphas()) -- the player's layout shows: never fought
        assert.is_true(M.Manage(store, ctx())) -- "use the Hekili layout": ours again, same id
        t = layouts()
        assert.are.equal(3, t[2][TAG])
        assert.are.same({ [1] = { 21, 22, 23, 24 }, [2] = { [3] = { 24, 22, 26 }, [HID] = { 25 } } }, t[3][TAG][3])
        assert.are.same({ true, "manage" }, { M.Pending() })
    end)

    it("reports drift when the player deletes the managed layout or turns the Cooldown Manager off", function()
        boot()
        managedAfterReload()
        W.cvar = "0"
        tick()
        assert.are.same({ "drift", "cdm-off" }, mode())
        assert.are.same({ 0.5, 0.5, 0.5, 0.5 }, Fake.alphas())
        W.cvar = "1"
        tick()
        assert.are.same({ "managed" }, mode())
        local t = layouts()
        t[3][TAG][3], t[4][3], t[2][TAG] = nil, nil, 1
        W.store = Fake.encode(t)
        tick()
        assert.are.same({ "drift", "deleted" }, mode())
        -- restore: nothing of ours is left and the store is the original again: no write, no reload
        local n = W.writes
        assert.is_true(M.Restore(store, ctx()))
        assert.are.equal(orig, W.store)
        assert.are.equal(n, W.writes) -- equal bytes are not written again
        assert.are.same({ false }, { M.Pending() })
        assert.are.same({ "player" }, mode())
        assert.is_nil(next(store))
    end)

    it(
        "refuses: 5 of 5, combat, no API, unreadable, a bad store, nothing to arrange, not managed, switched off",
        function()
            local five = playerLayouts()
            five[3][131] = { [3] = {}, [4] = {} }
            five[3][141] = { [5] = {} }
            boot(five)
            assert.are.same({ nil, "cdm-slots-full" }, { M.Manage(store, ctx()) })
            assert.are.equal(orig, W.store)
            assert.is_nil(next(store))
            W.store = Fake.encode(playerLayouts())
            W.combat = true
            assert.are.same({ nil, "cdm-combat" }, { M.Manage(store, ctx()) })
            W.combat = false
            local EU = _G.C_EncodingUtil
            _G.C_EncodingUtil = nil
            assert.are.same({ nil, "cdm-api" }, { M.Manage(store, ctx()) })
            _G.C_EncodingUtil = EU
            W.store = "2|zz"
            assert.are.same({ nil, "cdm-unreadable" }, { M.Manage(store, ctx()) })
            W.store = Fake.encode(playerLayouts())
            assert.are.same({ nil, "store-invalid" }, { M.Manage("x", ctx()) })
            wanted = { { 21 }, { 99 } } -- a cooldown entry and one the game does not offer
            assert.are.same({ nil, "cdm-nothing" }, { M.Manage(store, ctx()) })
            wanted = { { 21, 22 }, { 23 }, { 26 } }
            assert.are.same({ nil, "cdm-not-managed" }, { M.Restore(store, ctx()) })
            assert.are.equal(0, W.writes)
            assert.is_true(M.Manage(store, ctx()))
            W.combat = true
            assert.are.same({ nil, "cdm-combat" }, { M.Restore(store, ctx()) })
            W.combat = false
            W.cvar = "0"
            assert.is_true(M.Restore(store, ctx())) -- restore works with the Cooldown Manager off
            assert.are.same({ nil, "cdm-off" }, { M.Manage(store, ctx()) })
            assert.are.equal(Fake.encode(playerLayouts()), W.store) -- the four layouts this test set, as they were
        end
    )

    it("puts the layouts back when a write does not read back as written", function()
        boot()
        W.badWrite = true
        assert.are.same({ nil, "cdm-write-failed" }, { M.Manage(store, ctx()) })
        W.badWrite = false
        assert.are.equal(orig .. "x", W.store) -- the put-back did not stick either
        assert.are.equal(orig, store.orig) -- so the saved original is kept
        assert.are.same({ false }, { M.Pending() })
        assert.are.same({ "player" }, mode())
        -- restore: the store cannot be read, the saved original goes back raw
        assert.is_true(M.Restore(store, ctx()))
        assert.are.equal(orig, W.store)
        assert.is_nil(next(store))
    end)

    it("forgets the saved original when a failed write was put back", function()
        boot()
        local set = Fake.client.C_CooldownViewer.SetLayoutData
        Fake.client.C_CooldownViewer.SetLayoutData = function(data) -- only our layout fails to stick
            W.badWrite = data ~= orig
            set(data)
        end
        assert.are.same({ nil, "cdm-write-failed" }, { M.Manage(store, ctx()) })
        Fake.client.C_CooldownViewer.SetLayoutData = set
        W.badWrite = false
        assert.are.equal(orig, W.store)
        assert.is_nil(next(store))
    end)

    it("becomes managed when a manage again needs no reload (restore, then manage, in one session)", function()
        boot()
        managedAfterReload()
        assert.is_true(M.Restore(store, ctx()))
        assert.is_true(M.Manage(store, ctx())) -- the same bytes as this load: no reload
        assert.are.same({ false }, { M.Pending() })
        tick()
        assert.are.same({ "managed" }, mode())
        assert.are.same({ 0, 0, 0, 0 }, Fake.alphas())
        reload()
        assert.are.same({ "managed" }, mode())
    end)

    it("keeps the check waiting while the client has built no items, and passes once it has", function()
        boot()
        assert.is_true(M.Manage(store, ctx()))
        W.noItems = true -- the viewers are not filled yet at the load
        reload()
        assert.are.same({ "pending", "checking" }, mode())
        assert.is_true(M.Checking())
        assert.are.same({ 0.5, 0.5, 0.5, 0.5 }, Fake.alphas())
        tick(5)
        assert.are.same({ "pending", "checking" }, mode())
        Fake.place()
        tick()
        assert.are.same({ "managed" }, mode())
        assert.is_false(M.Checking())
        assert.are.same({ 0, 0, 0, 0 }, Fake.alphas())
    end)

    it("checks again when a manage follows a failed check whose cause went away", function()
        boot()
        assert.is_true(M.Manage(store, ctx()))
        W.noItems = true
        reload()
        tick(21)
        assert.are.same({ "player", "check-failed" }, mode())
        assert.is_false(M.Checking()) -- the check ended: the glue's ticker may stop
        Fake.place()
        tick()
        assert.are.same({ "player", "check-failed" }, mode())
        local n = W.writes
        assert.is_true(M.Manage(store, ctx())) -- ours is still active: nothing to write
        assert.are.equal(n, W.writes)
        tick()
        assert.are.same({ "managed" }, mode())
        assert.are.same({ 0, 0, 0, 0 }, Fake.alphas())
    end)

    it("gives up when the layout did not take after the reload, and restore still works", function()
        boot()
        assert.is_true(M.Manage(store, ctx()))
        local written = W.store
        W.store = orig -- the client threw our layout away at the reload
        reload()
        assert.are.same({ "pending", "checking" }, mode())
        assert.are.same({ 0.5, 0.5, 0.5, 0.5 }, Fake.alphas())
        tick(21)
        assert.are.same({ "player", "check-failed" }, mode())
        assert.are.same({ 0.5, 0.5, 0.5, 0.5 }, Fake.alphas())
        assert.is_true(M.Restore(store, ctx()))
        assert.are.equal(orig, W.store)
        assert.are_not.equal(written, W.store)
    end)

    it("keeps the player's edits made while managed: only the managed layout goes", function()
        boot()
        managedAfterReload()
        local t = layouts()
        t[3][121][2][1] = { 7, 8 } -- the player edits a layout of another class
        t[3][TAG][4] = { [2] = { [2] = { 23 } } } -- and adds one
        t[4][4] = "New"
        W.store = Fake.encode(t)
        assert.is_true(M.Restore(store, ctx()))
        local r = layouts()
        assert.are.same({ 7, 8 }, r[3][121][2][1])
        assert.are.same({ [2] = { [2] = { 23 } } }, r[3][TAG][4])
        assert.are.equal("New", r[4][4])
        assert.is_nil(r[3][TAG][3]) -- ours gone
        assert.is_nil(r[4][3])
        assert.are.equal(1, r[2][TAG]) -- the layout active before ours is active again
        assert.are.same(playerLayouts()[3][TAG][1], r[3][TAG][1])
        assert.are.same({ true, "restore" }, { M.Pending() })
    end)

    it("keeps the player's choice when they switched away and edited before restoring", function()
        boot()
        managedAfterReload()
        local t = layouts()
        t[3][TAG][4], t[4][4], t[2][TAG] = { [2] = {} }, "New", 4
        W.store = Fake.encode(t)
        assert.is_true(M.Restore(store, ctx()))
        local r = layouts()
        assert.are.equal(4, r[2][TAG])
        assert.is_nil(r[3][TAG][3])
    end)

    it("asks for an update when a new aura is wanted, and rewrites only its own layout", function()
        boot()
        managedAfterReload()
        wanted[#wanted + 1] = { 25 }
        tick()
        assert.are.same({ "managed", "update" }, mode())
        assert.are.same({ 0, 0, 0, 0 }, Fake.alphas())
        local before = layouts()
        assert.is_true(M.Manage(store, ctx()))
        local t = layouts()
        assert.are.same({ 24, 22, 26, 25 }, t[3][TAG][3][2][3])
        assert.is_nil(t[3][TAG][3][2][HID])
        before[3][TAG][3] = nil
        t[3][TAG][3] = nil
        assert.are.same(before, t) -- nothing else changed
        assert.are.same({ "pending", "reload" }, mode())
        assert.are.same({ 0, 0, 0, 0 }, Fake.alphas()) -- the loaded layout is still ours: hidden until the reload
        local orig0 = store.orig
        reload()
        assert.are.same({ "managed" }, mode())
        assert.are.same({ 22, 23, 24, 25 }, W.bar)
        assert.are.equal(orig0, store.orig) -- the first original is kept
        assert.is_true(M.Restore(store, ctx()))
        assert.are.equal(orig, W.store)
    end)

    -- (owner 2026-11-28, L2039) The player edits the Hekili layout in Cooldown Settings: the client saves the store.
    local function edit(f)
        local t = layouts()
        f(t[3][TAG][3], t)
        W.store = Fake.encode(t)
        Fake.place()
        tick()
    end

    it("stays managed when the player reorders the Hekili layout", function()
        boot()
        managedAfterReload()
        edit(function(ours)
            ours[1] = { 24, 23, 22, 21 }
            ours[2][3] = { 26, 22, 24 }
        end)
        assert.are.same({ "managed" }, mode())
        assert.are.same({ 0, 0, 0, 0 }, Fake.alphas())
    end)

    it("stays managed when the player adds entries of their own to the Hekili layout", function()
        boot()
        managedAfterReload()
        edit(function(ours)
            ours[2][3] = { 24, 22, 26, 25 } -- 25: wanted by nobody
            ours[2][HID] = nil
        end)
        assert.are.same({ "managed" }, mode())
        assert.are.same({ 0, 0, 0, 0 }, Fake.alphas())
    end)

    it("steps back and names a wanted aura the player took off the bars", function()
        boot()
        managedAfterReload()
        edit(function(ours)
            ours[2][3] = { 24, 26 } -- 22 gone: back to its default (a Tracked Buff icon)
        end)
        assert.are.same({ "drift", "missing" }, mode())
        assert.are.same({ 22 }, M.Missing())
        assert.are.same({ 0.5, 0.5, 0.5, 0.5 }, Fake.alphas()) -- the Cooldown Manager shows again
    end)

    it("steps back and names a wanted aura the player hid", function()
        boot()
        managedAfterReload()
        edit(function(ours)
            ours[2][3] = { 24, 26 }
            ours[2][HID] = { 25, 22 }
        end)
        assert.are.same({ "drift", "missing" }, mode())
        assert.are.same({ 22 }, M.Missing())
        assert.are.same({ 0.5, 0.5, 0.5, 0.5 }, Fake.alphas())
        reload() -- still missing at the next load
        assert.are.same({ "drift", "missing" }, mode())
        assert.are.same({ 22 }, M.Missing())
    end)

    it("counts an aura the player put on a bar as one it reads once wanted, and names it when taken off", function()
        boot()
        managedAfterReload()
        edit(function(ours)
            ours[2][3] = { 24, 22, 26, 25 } -- the player shows 25 on a bar
            ours[2][HID] = nil
        end)
        wanted[#wanted + 1] = { 25 } -- then its card is switched on: already on a bar
        tick()
        assert.are.same({ "managed" }, mode())
        edit(function(ours)
            ours[2][3] = { 24, 22, 26 }
        end)
        assert.are.same({ "drift", "missing" }, mode())
        assert.are.same({ 25 }, M.Missing())
    end)

    it("keeps naming a missing aura after a read with fewer wanted auras (an early walk)", function()
        boot()
        managedAfterReload()
        edit(function(ours)
            ours[2][3] = { 24, 26 }
        end)
        local all = wanted
        wanted = {}
        tick()
        wanted = all
        tick()
        assert.are.same({ "drift", "missing" }, mode())
        assert.are.same({ 22 }, M.Missing())
    end)

    it("does not latch a deleted read at the first read of a load (an empty store for a moment)", function()
        boot()
        managedAfterReload()
        local ours = W.store
        W.store = ""
        reload()
        assert.are.same({ "drift", "deleted" }, mode())
        W.store = ours
        tick()
        assert.are.same({ "managed" }, mode())
    end)

    it("updates after a reorder: keeps the player's order and additions, only re-adds the missing aura", function()
        boot()
        managedAfterReload()
        edit(function(ours)
            ours[1] = { 24, 23, 22, 21 }
            ours[2][3] = { 26, 25, 24 } -- reordered, 25 added, 22 removed
            ours[2][HID] = nil
        end)
        assert.are.same({ "drift", "missing" }, mode())
        local before = layouts()
        assert.is_true(M.Manage(store, ctx()))
        local t = layouts()
        assert.are.same({ [1] = { 24, 23, 22, 21 }, [2] = { [3] = { 26, 25, 24, 22 } } }, t[3][TAG][3])
        before[3][TAG][3], t[3][TAG][3] = nil, nil
        assert.are.same(before, t) -- nothing else changed
        assert.are.same({ true, "manage" }, { M.Pending() })
        reload()
        assert.are.same({ "managed" }, mode())
        assert.is_true(M.Restore(store, ctx()))
        assert.are.equal(orig, W.store)
    end)

    it("restores the player's original byte-exact after the player edited the Hekili layout", function()
        boot()
        managedAfterReload()
        edit(function(ours)
            ours[1] = { 23 }
            ours[2][3] = { 26, 22, 24, 25 }
            ours[2][HID] = nil
        end)
        assert.are.same({ "managed" }, mode())
        assert.is_true(M.Restore(store, ctx()))
        assert.are.equal(orig, W.store)
        reload()
        assert.are.same({ "player" }, mode())
        assert.is_nil(next(store))
    end)

    it("never takes a layout named Hekili that the player made after deleting ours", function()
        boot()
        managedAfterReload()
        local t = layouts()
        t[3][TAG][3], t[4][3], t[2][TAG] = nil, nil, 1 -- the player deletes ours
        W.store = Fake.encode(t)
        tick()
        assert.are.same({ "drift", "deleted" }, mode())
        t[3][TAG][3], t[4][3], t[2][TAG] = { [2] = { [3] = { 23 } } }, "Hekili", 3 -- a new one: id 3, named Hekili
        W.store = Fake.encode(t)
        local theirs = W.store
        tick()
        assert.are.same({ "drift", "deleted" }, mode())
        reload()
        assert.are.same({ "drift", "deleted" }, mode())
        assert.is_true(M.Restore(store, ctx()))
        assert.are.equal(theirs, W.store) -- theirs kept
    end)

    it("never moves a cooldown entry", function()
        boot()
        managedAfterReload()
        wanted[#wanted + 1] = { 21 } -- a cooldown entry: nothing to move
        wanted[#wanted + 1] = { 24 } -- a Tracked Bar in ours already
        tick()
        assert.are.same({ "managed" }, mode())
    end)

    it("moves a Tracked Buff with no override to Tracked Bars, never assumes it shown", function()
        boot(false) -- no saved layout: the entries sit in their default categories
        assert.is_true(M.Manage(store, ctx()))
        assert.are.same({ [3] = { 22, 26 } }, layouts()[3][TAG][1][2]) -- 23 is a bar by default and stays
    end)

    it("moves a Tracked Buff that is hidden by default, and the check passes after the reload", function()
        boot(false)
        W.hideDefault = { [22] = true } -- the client builds no item for it until a layout places it
        reload()
        assert.is_true(M.Manage(store, ctx()))
        assert.are.same({ [3] = { 22, 26 } }, layouts()[3][TAG][1][2])
        reload()
        assert.is_true(W.items[22])
        assert.are.same({ "managed" }, mode())
    end)

    it("writes nothing when managing again changes nothing", function()
        boot()
        managedAfterReload()
        local n = W.writes
        assert.is_true(M.Manage(store, ctx()))
        assert.are.equal(n, W.writes)
        assert.are.same({ false }, { M.Pending() })
        assert.are.same({ "managed" }, mode())
    end)

    it("gives the viewers back while the caller says no hiding, and hides them again after", function()
        boot()
        managedAfterReload()
        hide = false -- the debug switch Hekili.cdmOff
        tick()
        assert.are.same({ 0.5, 0.5, 0.5, 0.5 }, Fake.alphas())
        hide = true
        tick()
        assert.are.same({ 0, 0, 0, 0 }, Fake.alphas())
    end)

    it("waits out combat after a reload before it checks, and touches only the viewers' alpha", function()
        boot()
        assert.is_true(M.Manage(store, ctx()))
        Fake.touched = {}
        W.combat, W.reloadInCombat = true, true -- a reload in combat: the addon loads before the fight ends
        reload()
        tick(30)
        assert.are.same({ "pending", "checking" }, mode())
        W.combat = false
        tick()
        assert.are.same({ "managed" }, mode())
        for _, m in ipairs(Fake.touched) do
            assert.are.equal("SetAlpha", m)
        end
        assert.are.equal(4, #Fake.touched)
    end)

    -- The layouts with a layout of the player's own at id 3 (the id ours had), active.
    local function theirsAt3()
        local t = layouts()
        t[3][TAG][3], t[4][3], t[2][TAG] = { [1] = { 23 }, [2] = { [2] = { 23 } } }, "Player New", 3
        W.store = Fake.encode(t)
        Fake.place()
        tick()
        return W.store
    end

    it("never takes a layout of the player that reuses our id for ours (deleted, then a new one)", function()
        boot()
        managedAfterReload()
        local t = layouts()
        t[3][TAG][3], t[4][3], t[2][TAG] = nil, nil, 1 -- the player deletes ours
        W.store = Fake.encode(t)
        tick()
        assert.are.same({ "drift", "deleted" }, mode())
        local theirs = theirsAt3() -- and makes a new layout: the client gives it id 3
        assert.are.same({ "drift", "deleted" }, mode())
        assert.are.same({ 0.5, 0.5, 0.5, 0.5 }, Fake.alphas()) -- their layout shows
        assert.is_true(M.Manage(store, ctx())) -- a new one, theirs untouched
        local r = layouts()
        assert.are.same(Fake.decode(theirs)[3][TAG][3], r[3][TAG][3])
        assert.are.equal("Player New", r[4][3])
        assert.are.equal("Hekili", r[4][4])
        assert.are.equal(4, r[2][TAG])
        assert.is_true(M.Restore(store, ctx())) -- an undo: theirs back, byte for byte
        assert.are.equal(theirs, W.store)
        assert.are.same({ false }, { M.Pending() })
    end)

    it("never touches a layout of the player that took our id while its store was stale", function()
        boot()
        managedAfterReload()
        local stale = {}
        for k, v in pairs(store) do
            stale[k] = v
        end
        assert.is_true(M.Restore(store, ctx()))
        reload()
        assert.is_nil(next(store))
        local theirs = theirsAt3()
        for k, v in pairs(stale) do -- the saved variables from before the restore (a crash)
            store[k] = v
        end
        reload()
        assert.are.same({ "drift", "deleted" }, mode())
        assert.are.same({ 0.5, 0.5, 0.5, 0.5 }, Fake.alphas())
        local n = W.writes
        assert.is_true(M.Restore(store, ctx()))
        assert.are.equal(n, W.writes)
        assert.are.equal(theirs, W.store)
        assert.are.same({ "player" }, mode())
    end)

    it("never takes the player's layout for ours after a failed check", function()
        boot()
        assert.is_true(M.Manage(store, ctx()))
        W.store = orig -- the client threw our layout away at the reload
        reload()
        tick(21)
        assert.are.same({ "player", "check-failed" }, mode())
        local theirs = theirsAt3()
        assert.is_true(M.Manage(store, ctx()))
        local r = layouts()
        assert.are.equal("Player New", r[4][3])
        assert.are.same(Fake.decode(theirs)[3][TAG][3], r[3][TAG][3])
        assert.are.equal(4, r[2][TAG])
        assert.is_true(M.Restore(store, ctx()))
        assert.are.equal(theirs, W.store)
    end)

    it("refuses to restore when the layouts cannot be read, and changes nothing", function()
        boot()
        managedAfterReload()
        local t = layouts()
        t[3][121][2][1] = { 7, 8, 9 } -- the player edits a layout of another class
        local edited = Fake.encode(t)
        W.store = edited
        local CV = Fake.client.C_CooldownViewer
        local get = CV.GetLayoutData
        local n = W.writes
        for _, how in ipairs({ "error", "nil", "secret" }) do
            CV.GetLayoutData = function()
                if how == "error" then
                    error("restricted")
                elseif how == "secret" then
                    W.secretStore = true
                    return get()
                end
            end
            assert.are.same({ nil, "cdm-unreadable" }, { M.Restore(store, ctx()) }, how)
            W.secretStore = nil
        end
        CV.GetLayoutData = get
        assert.are.equal(edited, W.store)
        assert.are.equal(n, W.writes)
        assert.are.equal(orig, store.orig)
        assert.are.same({ "managed" }, mode())
    end)

    it("refuses to restore over layouts it cannot decode, or of another save version", function()
        boot()
        managedAfterReload()
        local t = layouts()
        t[1] = 6
        for _, s in ipairs({ "2|zz", "1|zz", Fake.encode(t) }) do
            W.store = s
            assert.are.same({ nil, "cdm-unreadable" }, { M.Restore(store, ctx()) }, s)
            assert.are.equal(s, W.store)
            assert.are.equal(orig, store.orig)
        end
    end)

    it("refuses to manage layouts of a save version other than 5", function()
        local l = playerLayouts()
        l[1] = 6
        boot(l)
        assert.are.same({ nil, "cdm-unreadable" }, { M.Manage(store, ctx()) })
        assert.are.equal(orig, W.store)
        assert.is_nil(next(store))
    end)

    it("keeps the saved original until the next load shows the restore took, and retries", function()
        boot()
        managedAfterReload()
        local managed = W.store
        assert.is_true(M.Restore(store, ctx()))
        assert.is_true(M.Restore(store, ctx())) -- twice: still one reload pending
        assert.are.same({ true, "restore" }, { M.Pending() })
        assert.are.equal(orig, W.store)
        W.store = managed -- the client wrote its loaded layouts back over the restore before the reload
        reload()
        assert.are.same({ "player", "restore-failed" }, mode())
        assert.are.equal(orig, store.orig)
        assert.are.same({ 0.5, 0.5, 0.5, 0.5 }, Fake.alphas())
        assert.is_true(M.Restore(store, ctx()))
        assert.are.equal(orig, W.store)
        reload()
        assert.are.same({ "player" }, mode())
        assert.is_nil(next(store))
    end)

    it("reads pending, checking during a reload in combat while managed", function()
        boot()
        managedAfterReload()
        W.combat, W.reloadInCombat = true, true
        reload()
        tick(5)
        assert.are.same({ "pending", "checking" }, mode())
        assert.are.same({ 0.5, 0.5, 0.5, 0.5 }, Fake.alphas())
        W.combat = false
        tick()
        assert.are.same({ "managed" }, mode())
        assert.are.same({ 0, 0, 0, 0 }, Fake.alphas())
    end)

    it("restores the saved bytes, not a re-encode, when the client's encoder is not canonical", function()
        boot()
        W.salt = 0
        managedAfterReload()
        assert.is_true(M.Restore(store, ctx()))
        assert.are.equal(orig, W.store) -- a re-encode would carry a salt
        assert.is_true(M.Manage(store, ctx())) -- other bytes than this load's: a reload
        assert.are.same({ true, "manage" }, { M.Pending() })
        reload()
        assert.are.same({ "managed" }, mode())
    end)

    it("clears the pending reload when a restore finds nothing to write", function()
        boot()
        assert.is_true(M.Manage(store, ctx()))
        W.store = orig -- the client wrote its loaded layouts back over ours before the reload
        local n = W.writes
        assert.is_true(M.Restore(store, ctx()))
        assert.are.equal(n, W.writes)
        assert.are.same({ false }, { M.Pending() })
        assert.are.same({ "player" }, mode())
        assert.is_nil(next(store))
    end)

    it("pauses the check's 20 s in combat", function()
        boot()
        assert.is_true(M.Manage(store, ctx()))
        W.store = orig -- the layout does not take
        reload()
        tick(5)
        W.combat = true
        tick(30)
        W.combat = false
        tick(10)
        assert.are.same({ "pending", "checking" }, mode())
        tick(10)
        assert.are.same({ "player", "check-failed" }, mode())
    end)

    it("hides the viewers again after Edit Mode applies its opacity, and gives the latest back", function()
        boot()
        managedAfterReload()
        for _, name in ipairs(Fake.VIEWERS) do
            _G[name].alpha = 0.7 -- Edit Mode applies the player's opacity after the check
        end
        tick()
        assert.are.same({ 0, 0, 0, 0 }, Fake.alphas())
        assert.is_true(M.Restore(store, ctx()))
        assert.are.same({ 0.7, 0.7, 0.7, 0.7 }, Fake.alphas())
    end)

    -- An update written, then the client writes its loaded layouts (ours as before the update) back over it.
    local function updateUndone()
        managedAfterReload()
        local v1 = W.store
        wanted[#wanted + 1] = { 25 }
        tick()
        assert.is_true(M.Manage(store, ctx()))
        assert.are.same({ true, "manage" }, { M.Pending() })
        W.store = v1
    end

    it("still knows its layout as it was before an update the client undid, and restores it", function()
        boot()
        updateUndone()
        assert.is_true(M.Restore(store, ctx()))
        assert.are.equal(orig, W.store)
    end)

    it("still knows its layout after a reload when the client undid an update, and restores it", function()
        boot()
        updateUndone()
        reload()
        tick(21)
        assert.are.same({ "player", "check-failed" }, mode())
        assert.is_true(M.Restore(store, ctx()))
        assert.are.equal(orig, W.store)
    end)

    it("adopts the layout a check passed on when the client undid an update, and restores it later", function()
        boot()
        managedAfterReload()
        local v1 = W.store
        W.unlearned = { [26] = true, [25] = true } -- the new aura is not learned: the check does not count it
        wanted[#wanted + 1] = { 25 }
        tick()
        assert.are.same({ "managed", "update" }, mode())
        assert.is_true(M.Manage(store, ctx()))
        W.store = v1 -- the client writes its loaded layouts back before the reload
        reload()
        assert.are.same({ "managed", "update" }, mode()) -- passed on v1: ours, the update still owed
        tick()
        assert.are.same({ "managed", "update" }, mode()) -- not drift deleted at the next read
        assert.is_true(M.Restore(store, ctx()))
        assert.are.equal(orig, W.store)
    end)

    it("keeps the player's edits when a restore write and its put-back both failed", function()
        boot()
        managedAfterReload()
        local t = layouts()
        t[3][121][2][1] = { 7, 8, 9 } -- the player edits a layout of another class
        W.store = Fake.encode(t)
        W.badWrite = true
        assert.are.same({ nil, "cdm-write-failed" }, { M.Restore(store, ctx()) })
        W.badWrite = false
        assert.is_nil(layouts()) -- our failed write's leftover
        assert.is_true(M.Restore(store, ctx()))
        local r = layouts()
        assert.are.same({ 7, 8, 9 }, r[3][121][2][1]) -- the edit kept, not the original from before the manage
        assert.is_nil(r[3][TAG][3])
        assert.are.equal(1, r[2][TAG])
    end)
end)
