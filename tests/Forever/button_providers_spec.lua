-- tests/Forever/button_providers_spec.lua: the public button-provider registry (Integrations/Buttons.lua,
-- ext-api-design.md §4 B.1): Hekili:RegisterButtonProvider / UnregisterButtonProvider / ButtonsChanged and
-- Hekili.ButtonProviderAPI. One debounced scan calls every provider's Scan(add) under pcall and builds both the action
-- bar glow's map and the keybind table (ns.hotkeys); Hekili's own bars register through the same call.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")
local fake = require("Game.State.helpers.fake_api")

local world

local fakeNew = fake.new
local function boot()
    fake.new = function(...)
        local api, ctl = fakeNew(...)
        api.GetActionInfo = function(slot)
            local a = world.actions[slot]
            if a then
                return a[1], a[2]
            end
        end
        api.GetBindingKey = function(command)
            return world.keys[command]
        end
        return api, ctl
    end
    local H = headless.new({ character = ww.character(), pack = ww.PACK })
    fake.new = fakeNew
    assert.are.same({}, H.loadErrors)
    assert(headless.cycle(H, H.ctl.now + 0.5))
    return H
end

local function id(H, name)
    return H.Hekili.Engine.Registry.Abilities()[name].id
end

-- A provider whose Scan replays `entries` ({ button, kind, id, binding, page, class }), counting its calls.
local function provider(entries, extra)
    local p = { api = 1, calls = 0 }
    function p.Scan(add)
        p.calls = p.calls + 1
        for i = 1, #entries do
            local e = entries[i]
            add(e[1], e[2], e[3], e[4], e[5], e[6])
        end
    end
    for k, v in pairs(extra or {}) do
        p[k] = v
    end
    return p
end

local function glowList(H, key)
    local list = H.ns.Buttons.map[key]
    local out = {}
    for i = 1, list and list.n or 0 do
        out[i] = list[i]
    end
    return out
end

describe("the button-provider registry", function()
    local H, notices

    before_each(function()
        world = { actions = {}, keys = {} }
        H = boot()
        notices = {}
        H.Hekili.Notify = function(_, msg)
            notices[#notices + 1] = msg
        end
    end)

    it("is version 1 and registers Hekili's own bars through the public call", function()
        assert.are.equal(1, H.Hekili.ButtonProviderAPI)
        local names = {}
        for _, name in ipairs(H.ns.Buttons.Providers()) do
            names[name] = true
        end
        for _, name in ipairs({ "Blizzard", "Gamepad", "Bartender4", "Dominos", "ElvUI", "ConsolePort" }) do
            assert.is_true(names[name], name)
        end
    end)

    it("refuses another API version with one notice and never scans it", function()
        local p = provider({}, { api = 2 })
        assert.is_false(H.Hekili:RegisterButtonProvider("Old", p))
        assert.are.equal(1, #notices)
        H.ns.Buttons.Rescan()
        assert.are.equal(0, p.calls)
    end)

    it("refuses a name another provider holds, and accepts the same provider twice", function()
        local p = provider({})
        assert.is_true(H.Hekili:RegisterButtonProvider("Mine", p))
        assert.is_true(H.Hekili:RegisterButtonProvider("Mine", p))
        assert.is_false(H.Hekili:RegisterButtonProvider("Mine", provider({})))
        assert.are.equal(1, #notices)
        assert.is_false(H.Hekili:RegisterButtonProvider("Blizzard", provider({})))
    end)

    it("raises on a provider without a Scan function", function()
        assert.has_error(function()
            H.Hekili:RegisterButtonProvider("NoScan", { api = 1 })
        end)
    end)

    it("glows a provider's button and stores its raw key on page 0, which GetBindingForAction answers first", function()
        local b = {}
        world.actions[1] = { "spell", id(H, "mortal_strike") }
        world.keys.ACTIONBUTTON1 = "1" -- Blizzard's page 1
        H.Hekili:RegisterButtonProvider("Mine", provider({ { b, "spell", id(H, "mortal_strike"), "SHIFT-1" } }))
        H.ns.Buttons.Rescan()
        assert.are.same({ b }, glowList(H, "mortal_strike"))
        local info = H.Hekili.KeybindInfo.mortal_strike
        assert.are.equal("S1", info.upper[0])
        assert.are.equal("1", info.upper[1])
        local conf = H.Hekili.DB.profile.displays.Primary
        assert.are.same({ "S1", 0 }, { H.Hekili:GetBindingForAction("mortal_strike", conf, 1) })
    end)

    it("resolves action slots, items and macros through the shared lookup, and ignores other kinds", function()
        local a, i, m, x, y = {}, {}, {}, {}, {}
        world.actions[9] = { "spell", id(H, "slam") }
        H.ns.Facade.GetMacroSpell = function(name)
            return name == "MyMacro" and id(H, "overpower") or nil
        end
        H.Hekili:RegisterButtonProvider(
            "Mine",
            provider({
                { a, "action", 9 },
                { i, "item", 5512 }, -- a healthstone
                { m, "macro", "MyMacro" },
                { x, "mount", 12345 },
                { y, "action", "nine" }, -- not a slot number
                { "not a frame", "spell", id(H, "slam") },
            })
        )
        H.ns.Buttons.Rescan()
        assert.are.same({ a }, glowList(H, "slam"))
        assert.are.same({ i }, glowList(H, "healthstone"))
        assert.are.same({ m }, glowList(H, "overpower"))
    end)

    -- Abilities are keyed by spell ID and name too, and packs hold spell IDs inside the macro index range (Heroic
    -- Strike 78): a provider's macro is asked for its own spell, else its item, else it lights nothing.
    it(
        "resolves a provider's macro index or name by the macro's own spell or item, never a colliding ability",
        function()
            local hs = H.Hekili.Engine.Registry.Abilities().heroic_strike
            assert.are.equal(78, hs.id)
            local spells = { [78] = id(H, "overpower"), [hs.name] = id(H, "slam") }
            H.ns.Facade.GetMacroSpell = function(m)
                return spells[m]
            end
            H.ns.Facade.GetMacroItem = function(m)
                if m == 79 then
                    return "Healthstone", "item:5512"
                end
            end
            H.ns.Facade.C_Item.GetItemInfoInstant = function(item)
                return item == "item:5512" and 5512 or nil
            end
            local ms = id(H, "mortal_strike")
            assert.is_nil(spells[ms]) -- a macro numbered as Mortal Strike that casts nothing Hekili knows
            local byIndex, byName, byItem, none = {}, {}, {}, {}
            H.Hekili:RegisterButtonProvider(
                "Mine",
                provider({
                    { byIndex, "macro", 78, "SHIFT-2" },
                    { byName, "macro", hs.name, "SHIFT-3" },
                    { byItem, "macro", 79 },
                    { none, "macro", ms, "SHIFT-4" },
                })
            )
            H.ns.Buttons.Rescan()
            assert.are.same({ byIndex }, glowList(H, "overpower"))
            assert.are.same({ byName }, glowList(H, "slam"))
            assert.are.same({ byItem }, glowList(H, "healthstone"))
            assert.are.same({}, glowList(H, "heroic_strike"))
            assert.are.same({}, glowList(H, "mortal_strike"))
            local keys = H.Hekili.KeybindInfo
            assert.are.equal("S2", keys.overpower.upper[0])
            assert.are.equal("S3", keys.slam.upper[0])
            assert.is_nil(keys.heroic_strike and keys.heroic_strike.upper[0])
            assert.is_nil(keys.mortal_strike and keys.mortal_strike.upper[0])
        end
    )

    it("ignores an add kept and called after its Scan returned", function()
        local kept
        H.Hekili:RegisterButtonProvider("Keeper", {
            api = 1,
            Scan = function(add)
                kept = add
            end,
        })
        H.ns.Buttons.Rescan()
        world.actions[9] = { "spell", id(H, "slam") }
        local version = H.ns.Buttons.version
        assert.has_no.errors(function()
            kept({}, "action", 9, "SHIFT-6")
            kept({}, "spell", id(H, "overpower"), "SHIFT-7")
        end)
        assert.are.same({}, glowList(H, "slam"))
        assert.are.same({}, glowList(H, "overpower"))
        assert.are.equal(version, H.ns.Buttons.version)
        local keys = H.Hekili.KeybindInfo
        assert.is_nil(keys.slam and keys.slam.upper[0])
        assert.is_nil(keys.overpower and keys.overpower.upper[0])
    end)

    it(
        "keeps an action slot's macro answer (Forever: the macro's spell ID) ahead of a macro with that index",
        function()
            local b = {}
            world.actions[9] = { "macro", id(H, "overpower") }
            H.ns.Facade.GetMacroSpell = function()
                return id(H, "slam") -- a macro whose index equals Overpower's spell ID casts Slam
            end
            H.Hekili:RegisterButtonProvider("Mine", provider({ { b, "action", 9, "SHIFT-5" } }))
            H.ns.Buttons.Rescan()
            assert.are.same({ b }, glowList(H, "overpower"))
            assert.are.same({}, glowList(H, "slam"))
            assert.are.equal("S5", H.Hekili.KeybindInfo.overpower.upper[0])
        end
    )

    it(
        "isolates a raising Scan: its entries so far stay, the others scan, the first error alone is reported",
        function()
            local b1, b2 = {}, {}
            local errors = {}
            H.env.geterrorhandler = function()
                return function(err)
                    errors[#errors + 1] = err
                end
            end
            H.Hekili:RegisterButtonProvider("Bad", {
                api = 1,
                priority = 60,
                Scan = function(add)
                    add(b1, "spell", id(H, "slam"))
                    error("boom")
                end,
            })
            H.Hekili:RegisterButtonProvider("Good", provider({ { b2, "spell", id(H, "overpower") } }))
            H.ns.Buttons.Rescan()
            H.ns.Buttons.Rescan()
            assert.are.same({ b1 }, glowList(H, "slam"))
            assert.are.same({ b2 }, glowList(H, "overpower"))
            assert.are.equal(1, #errors)
            assert.is_truthy(tostring(errors[1]):find("boom"))
        end
    )

    it("debounces: 96 notifies in a burst run one scan 0.2 s later", function()
        local p = provider({})
        H.Hekili:RegisterButtonProvider("Mine", p)
        H.RunTimers(H.ctl.now + 1)
        p.calls = 0
        for _ = 1, 96 do
            H.Hekili:ButtonsChanged()
        end
        assert.are.equal(0, p.calls)
        H.RunTimers(H.ctl.now + 0.1)
        assert.are.equal(0, p.calls)
        H.RunTimers(H.ctl.now + 0.3)
        assert.are.equal(1, p.calls)
    end)

    it("skips the providers another one replaces, while it is registered", function()
        local blizz, mine = { action = 1 }, {}
        world.actions[1] = { "spell", id(H, "mortal_strike") }
        world.keys.ACTIONBUTTON1 = "1"
        H.env.ActionButton1 = blizz
        H.ns.Buttons.Rescan()
        assert.are.same({ blizz }, glowList(H, "mortal_strike"))
        local p = provider({ { mine, "spell", id(H, "mortal_strike"), "SHIFT-1" } }, { replaces = { "Blizzard" } })
        H.Hekili:RegisterButtonProvider("Swap", p)
        H.ns.Buttons.Rescan()
        assert.are.same({ mine }, glowList(H, "mortal_strike"))
        assert.is_nil(H.Hekili.KeybindInfo.mortal_strike.upper[1]) -- Blizzard's key is not read
        H.Hekili:UnregisterButtonProvider("Swap")
        H.ns.Buttons.Rescan()
        assert.are.same({ blizz }, glowList(H, "mortal_strike"))
        assert.are.equal("1", H.Hekili.KeybindInfo.mortal_strike.upper[1])
    end)

    it("lets a slot's key from a higher priority keep a lower one's out; equal priorities both count", function()
        local ms, sl = id(H, "mortal_strike"), id(H, "slam")
        world.actions[5], world.actions[6] = { "spell", ms }, { "spell", sl }
        H.Hekili:RegisterButtonProvider("High", provider({ { nil, "action", 5, "SHIFT-1", 1 } }, { priority = 70 }))
        H.Hekili:RegisterButtonProvider("Low", provider({ { nil, "action", 5, "CTRL-1", 2 } }, { priority = 20 }))
        H.Hekili:RegisterButtonProvider("Claim", provider({ { nil, "action", 6, false, 3 } }, { priority = 70 }))
        H.Hekili:RegisterButtonProvider("Low2", provider({ { nil, "action", 6, "ALT-6", 4 } }, { priority = 20 }))
        H.Hekili:RegisterButtonProvider("Peer", provider({ { nil, "action", 5, "ALT-1", 3 } }, { priority = 70 }))
        H.ns.Buttons.Rescan()
        assert.are.same({ [1] = "S1", [3] = "A1" }, H.Hekili.KeybindInfo.mortal_strike.upper)
        local slam = H.Hekili.KeybindInfo.slam
        assert.is_true(slam == nil or next(slam.upper) == nil) -- claimed with no key
    end)

    it("takes a registration or removal made during a scan after it, scanning every other provider once", function()
        local B = H.ns.Buttons
        local late = provider({ { {}, "spell", id(H, "slam") } }, { priority = 100 })
        local adds = { api = 1, calls = 0 }
        function adds.Scan()
            adds.calls = adds.calls + 1
            H.Hekili:RegisterButtonProvider("Late", late) -- scanned first from the next scan on
        end
        local quits = { api = 1, calls = 0 }
        function quits.Scan()
            quits.calls = quits.calls + 1
            H.Hekili:UnregisterButtonProvider("Quits")
        end
        local after = provider({ { {}, "spell", id(H, "mortal_strike") } }, { priority = 40 })
        H.Hekili:RegisterButtonProvider("Adds", adds)
        H.Hekili:RegisterButtonProvider("Quits", quits)
        H.Hekili:RegisterButtonProvider("After", after)
        assert.has_no.errors(function()
            B.Rescan()
        end)
        assert.are.same({ 1, 1, 1, 0 }, { adds.calls, quits.calls, after.calls, late.calls })
        local names = {}
        for _, name in ipairs(B.Providers()) do
            names[name] = true
        end
        assert.is_nil(names.Quits)
        assert.is_true(names.Late)
        assert.are.equal("Late", B.Providers()[1])
        B.Rescan()
        assert.are.same({ 2, 1, 2, 1 }, { adds.calls, quits.calls, after.calls, late.calls })
        assert.are.equal(1, #glowList(H, "slam"))
    end)

    it("bumps the glow version only when the map changed, also for the same slots on other frames", function()
        local B = H.ns.Buttons
        local b1, b2 = {}, {}
        local entries = { { b1, "spell", id(H, "slam") } }
        H.Hekili:RegisterButtonProvider("Mine", provider(entries))
        B.Rescan()
        local v = B.version
        B.Rescan()
        assert.are.equal(v, B.version)
        entries[1][1] = b2
        B.Rescan()
        assert.are.equal(v + 1, B.version)
        entries[1] = nil
        B.Rescan()
        assert.are.equal(v + 2, B.version)
        assert.are.same({}, glowList(H, "slam"))
    end)

    it("allocates nothing in a rescan once the layout has been seen", function()
        local entries = {}
        local names = { "mortal_strike", "overpower", "slam" }
        local keys = { "CTRL-SHIFT-MOUSEWHEELUP", "ALT-CTRL-BUTTON4", "SHIFT-NUMPADPLUS" } -- the longest abbreviations
        for n = 1, 30 do
            entries[n] = { {}, "spell", id(H, names[n % 3 + 1]), keys[n % 3 + 1], n % 4 }
        end
        H.Hekili:RegisterButtonProvider("Mine", provider(entries))
        local B = H.ns.Buttons
        B.Rescan()
        B.Rescan()
        collectgarbage("collect")
        collectgarbage("stop")
        local before = collectgarbage("count")
        for _ = 1, 50 do
            B.Rescan()
        end
        local bytes = (collectgarbage("count") - before) * 1024
        collectgarbage("restart")
        assert.are.equal(0, bytes)
    end)
end)

describe("the keybind build's tail", function()
    it("copies an ability's keys onto its bind aliases, and sets up pet-based target detection", function()
        world = { actions = {}, keys = {} }
        local H = boot()
        local abilities = H.Hekili.Engine.Registry.Abilities()
        abilities.mortal_strike.bind = "ms_alias"
        abilities.slam.bind = { "slam_a", "slam_b" }
        local pets = 0
        H.Hekili.SetupPetBasedTargetDetection = function()
            pets = pets + 1
        end
        H.Hekili:RegisterButtonProvider(
            "Mine",
            provider({
                { nil, "spell", id(H, "mortal_strike"), "SHIFT-1", 1 },
                { nil, "spell", id(H, "mortal_strike"), "PAD1", 2, "pad" },
                { nil, "spell", id(H, "slam"), "CTRL-2", 3 },
            })
        )
        H.ns.Buttons.Rescan()
        local info = H.Hekili.KeybindInfo
        assert.are.equal("S1", info.ms_alias.upper[1])
        assert.are.equal("s1", info.ms_alias.lower[1])
        assert.are.equal("A", info.ms_alias.pad[2])
        assert.are.equal("C2", info.slam_a.upper[3])
        assert.are.equal("C2", info.slam_b.upper[3])
        assert.are.equal(1, pets)
        abilities.mortal_strike.bind, abilities.slam.bind = nil, nil
    end)
end)

describe("a binding's key class (add's optional 6th argument)", function()
    local H

    before_each(function()
        world = { actions = {}, keys = {} }
        H = boot()
    end)

    it(
        "draws a pad binding's key names as controller pictures, modifiers first, and stores no keyboard text",
        function()
            world.actions[5] = { "spell", id(H, "mortal_strike") }
            H.Hekili:RegisterButtonProvider("Pad", provider({ { nil, "action", 5, "PADLTRIGGER PAD1", 2, "pad" } }))
            H.ns.Buttons.Rescan()
            local info = H.Hekili.KeybindInfo.mortal_strike
            assert.are.equal("LTA", info.pad[2]) -- no KEY_ABBR_* globals here: the readable names
            assert.is_nil(info.upper[2])
            H.env.KEY_ABBR_PAD1 = "|A:pad1:14:14|a"
            H.ns.Buttons.Rescan()
            assert.are.equal("LT|A:pad1:14:14|a", info.pad[2])
        end
    )

    it("shows a pad binding given for page 0 (on screen now) ahead of keyboard text", function()
        local conf = H.Hekili.DB.profile.displays.Primary
        world.actions[5] = { "spell", id(H, "mortal_strike") }
        world.keys.ACTIONBUTTON5 = "5"
        H.Hekili:RegisterButtonProvider("Pad", provider({ { nil, "action", 5, "PAD1", nil, "pad" } }))
        H.ns.Buttons.Rescan()
        assert.are.equal("A", H.Hekili.KeybindInfo.mortal_strike.pad[0])
        assert.are.equal("A", (H.Hekili:GetBindingForAction("mortal_strike", conf, 1)))
    end)

    it("stores a console binding as given, sized by the icon, and names its provider", function()
        local conf = H.Hekili.DB.profile.displays.Primary
        world.actions[5] = { "spell", id(H, "mortal_strike") }
        world.keys.ACTIONBUTTON5 = "5"
        assert.is_nil(H.ns.Buttons.consoleBy)
        H.Hekili:RegisterButtonProvider(
            "Pads",
            provider({ { nil, "action", 5, "|TIcons32:16:16:0:0|t", 1, "console" } })
        )
        H.ns.Buttons.Rescan()
        local info = H.Hekili.KeybindInfo.mortal_strike
        assert.are.equal("|TIcons32:0:0:0:0|t", info.console[1])
        assert.are.equal("5", info.upper[1]) -- the keyboard key of the same slot stays
        assert.are.equal("Pads", H.ns.Buttons.consoleBy)
        -- the zoom (0.6) trims 9 px a side of the 32 px texture
        assert.are.equal("|TIcons32:0:0:0:0:32:32:9:23:9:23|t", H.Hekili:GetBindingForAction("mortal_strike", conf, 1))
        conf.classic.keybindings.cPortOverride = false
        assert.are.equal("5", H.Hekili:GetBindingForAction("mortal_strike", conf, 1))
        conf.classic.keybindings.cPortOverride = true
        H.Hekili:UnregisterButtonProvider("Pads")
        H.ns.Buttons.Rescan()
        assert.is_nil(H.ns.Buttons.consoleBy)
        assert.are.equal("5", H.Hekili:GetBindingForAction("mortal_strike", conf, 1))
    end)

    it("lets pad and console bindings neither claim a slot nor lose it to a claim", function()
        local ms, sl = id(H, "mortal_strike"), id(H, "slam")
        world.actions[5], world.actions[6] = { "spell", ms }, { "spell", sl }
        H.Hekili:RegisterButtonProvider(
            "High",
            provider({
                { nil, "action", 5, "SHIFT-1", 1 },
                { nil, "action", 6, "PAD2", 1, "pad" },
                { nil, "action", 6, "|Tc6|t", 1, "console" },
            }, { priority = 70 })
        )
        H.Hekili:RegisterButtonProvider(
            "Low",
            provider({
                { nil, "action", 5, "PAD1", 1, "pad" },
                { nil, "action", 5, "|Tc5|t", 1, "console" },
                { nil, "action", 6, "CTRL-6", 1 },
            }, { priority = 20 })
        )
        H.ns.Buttons.Rescan()
        local info = H.Hekili.KeybindInfo
        assert.are.equal("S1", info.mortal_strike.upper[1])
        assert.are.equal("A", info.mortal_strike.pad[1])
        assert.are.equal("|Tc5|t", info.mortal_strike.console[1])
        assert.are.equal("C6", info.slam.upper[1])
        assert.are.equal("B", info.slam.pad[1])
        assert.are.equal("|Tc6|t", info.slam.console[1])
    end)

    it("ignores the binding of an unknown class and keeps its glow", function()
        local b = {}
        world.actions[5] = { "spell", id(H, "mortal_strike") }
        H.Hekili:RegisterButtonProvider("Odd", provider({ { b, "action", 5, "SHIFT-1", 1, "voice" } }))
        H.ns.Buttons.Rescan()
        assert.are.same({ b }, glowList(H, "mortal_strike"))
        local info = H.Hekili.KeybindInfo.mortal_strike
        assert.is_true(info == nil or (next(info.upper) == nil and next(info.pad) == nil and next(info.console) == nil))
    end)
end)

describe("an item ability registered before the registry has loaded", function()
    it("raises nothing when its item callback asks for a keybind read (Abilities.lua, synchronous at load)", function()
        world = { actions = {}, keys = {} }
        local H = boot()
        local spec, registry = H.Hekili.Class.specs[0], H.ns.Buttons
        H.ns.Buttons = nil -- the load between Engine/Schema/Spec/Abilities.lua and Integrations/Buttons.lua
        -- the harness's ContinueOnItemLoad runs its callback at once, as the client's does for a cached item
        local ok, err = pcall(spec.RegisterAbility, spec, "load_order_probe", {
            item = 999100,
            items = { 999100, 999101 },
            cast = 0,
            cooldown = 0,
            gcd = "off",
        })
        H.ns.Buttons = registry
        assert(ok, tostring(err))
    end)
end)
