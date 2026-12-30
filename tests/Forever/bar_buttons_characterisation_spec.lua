-- tests/Forever/bar_buttons_characterisation_spec.lua: what the keybind reader (ns.ReadKeybindings,
-- Hekili:GetBindingForAction) and the action bar glow (ns.UI.BarGlow) answer for the bars Hekili supports itself:
-- Blizzard's keyboard bars (with the Druid form and Rogue stealth pages), Bartender4, ElvUI and Dominos. Written against
-- the inherited readers before they moved onto the button-provider registry (ext-api-design.md §5.1 phase 0), so the
-- move is proven behaviour-identical; the corners the move changes on purpose say so where they are pinned.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")
local fake = require("Game.State.helpers.fake_api")

-- The fake client: action slot -> { type, id }; binding command -> raw key; loaded addons by name; the
-- bonus bar on screen (0: none).
local world

local fakeNew = fake.new
local function install()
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
        api.GetBonusBarOffset = function()
            return world.bonus
        end
        return api, ctl
    end
end

local function boot(character, pack)
    install()
    local H = headless.new({ character = character or ww.character(), pack = pack or ww.PACK })
    fake.new = fakeNew
    assert.are.same({}, H.loadErrors)
    H.ns.Facade.C_AddOns.IsAddOnLoaded = function(name)
        return world.loaded[name] == true
    end
    return H
end

local function id(H, name)
    return H.Hekili.Engine.Registry.Abilities()[name].id
end

local function spell(H, name)
    return { "spell", id(H, name) }
end

local function info(H)
    H.ns.ReadKeybindings()
    return H.Hekili.KeybindInfo
end

local function named(name)
    return function()
        return name
    end
end

-- A recording LibCustomGlow, as bar_glow_spec's.
local function recorder()
    local g = { lit = {} }
    function g.ProcGlow_Start(b, opts)
        g.lit[b] = g.lit[b] or {}
        g.lit[b][opts.key] = true
    end
    function g.ProcGlow_Stop(b, key)
        if g.lit[b] then
            g.lit[b][key] = nil
        end
    end
    function g.on(b)
        return g.lit[b] ~= nil and next(g.lit[b]) ~= nil
    end
    return g
end

-- Glows on, following Primary; `put(name)` publishes one record into Primary.
local function glowing(H)
    local BG = H.ns.UI.BarGlow
    local g = recorder()
    BG.Glower = g
    local cfg = H.Hekili.DB.profile.barGlow
    cfg.enabled, cfg.combatOnly, cfg.glowNext = true, false, false
    BG.Apply()
    local function put(name)
        local o = H.ns.Output.Begin("Primary")
        o[1].actionName, o[1].actionID, o[1].texture = name, id(H, name), "tex"
        o[1].time, o[1].exact_time = 1, H.ctl.now + 1
        H.ns.Output.steady = false
        H.ns.Output.Publish("Primary", 1)
    end
    return BG, g, put
end

before_each(function()
    world = { actions = {}, keys = {}, loaded = {}, bonus = 0 }
end)

describe("Blizzard's keyboard bars", function()
    it("read each slot's key from the bar's own binding command, on the bar's page", function()
        local H = boot()
        -- slot -> command (page): 1..12 ACTIONBUTTON (1), 13..24 ACTIONBUTTON (2), 25 MULTIACTIONBAR3 (3), 37 ..4 (4),
        -- 49 ..2 (5), 61 ..1 (6), 73..144 the stance pages on ACTIONBUTTON (7..12), 145 ..5 (13), 157 ..6 (14), 169 ..7 (15)
        local slots = {
            [1] = { "ACTIONBUTTON1", "1", 1 },
            [14] = { "ACTIONBUTTON2", "SHIFT-2", 2 },
            [27] = { "MULTIACTIONBAR3BUTTON3", "CTRL-3", 3 },
            [40] = { "MULTIACTIONBAR4BUTTON4", "ALT-4", 4 },
            [53] = { "MULTIACTIONBAR2BUTTON5", "NUMPAD5", 5 },
            [66] = { "MULTIACTIONBAR1BUTTON6", "F6", 6 },
            [79] = { "ACTIONBUTTON7", "SHIFT-7", 7 },
            [140] = { "ACTIONBUTTON8", "SHIFT-8", 12 },
            [153] = { "MULTIACTIONBAR5BUTTON9", "9", 13 },
            [166] = { "MULTIACTIONBAR6BUTTON10", "0", 14 },
            [179] = { "MULTIACTIONBAR7BUTTON11", "MOUSEWHEELUP", 15 },
        }
        local upper = {}
        for slot, s in pairs(slots) do
            world.actions[slot] = spell(H, "mortal_strike")
            world.keys[s[1]] = s[2]
        end
        local i = info(H)
        for _, s in pairs(slots) do
            upper[s[3]] = i.mortal_strike.upper[s[3]]
        end
        assert.are.same({
            [1] = "1",
            [2] = "S2",
            [3] = "C3",
            [4] = "A4",
            [5] = "N5",
            [6] = "F6",
            [7] = "S7",
            [12] = "S8",
            [13] = "9",
            [14] = "0",
            [15] = "MwU",
        }, upper)
        assert.are.equal("s2", i.mortal_strike.lower[2])
    end)

    it("reads no key for a slot whose command is unbound, nor for an empty slot", function()
        local H = boot()
        world.actions[3] = spell(H, "slam")
        world.keys.ACTIONBUTTON4 = "4"
        local i = info(H)
        assert.is_true(i.slam == nil or next(i.slam.upper) == nil)
    end)

    it("answers the first page in the default order (1-10, 13-15) for a Warrior, upper case by default", function()
        local H = boot()
        world.actions[27], world.actions[79] = spell(H, "mortal_strike"), spell(H, "mortal_strike")
        world.keys.MULTIACTIONBAR3BUTTON3, world.keys.ACTIONBUTTON7 = "SHIFT-3", "7"
        info(H)
        local conf = H.Hekili.DB.profile.displays.Primary
        assert.are.same({ "S3", 3 }, { H.Hekili:GetBindingForAction("mortal_strike", conf, 1) })
        world.actions[2] = spell(H, "mortal_strike")
        world.keys.ACTIONBUTTON2 = "2"
        info(H)
        assert.are.same({ "2", 1 }, { H.Hekili:GetBindingForAction("mortal_strike", conf, 1) })
        assert.are.equal("", H.Hekili:GetBindingForAction("slam", conf, 1))
    end)

    it("glows the eight keyboard bars' buttons by their current action", function()
        local H = boot()
        world.actions[1], world.actions[170] = spell(H, "mortal_strike"), spell(H, "mortal_strike")
        local e = H.env
        e.ActionButton1, e.MultiBar7Button2 = { action = 1 }, { action = 170 }
        e.MultiBarRightButton12 = { action = 3 } -- empty slot
        local BG, g, put = glowing(H)
        BG.Rescan()
        put("mortal_strike")
        assert.is_true(g.on(e.ActionButton1))
        assert.is_true(g.on(e.MultiBar7Button2))
        assert.is_false(g.on(e.MultiBarRightButton12))
    end)

    it("moves the glow on a bar event after the debounce, with no new publish", function()
        local H = boot()
        world.actions[1], world.actions[2] = spell(H, "mortal_strike"), spell(H, "overpower")
        local e = H.env
        e.ActionButton1, e.ActionButton2 = { action = 1 }, { action = 2 }
        local BG, g, put = glowing(H)
        BG.Rescan()
        put("mortal_strike")
        assert.is_true(g.on(e.ActionButton1))
        world.actions[1], world.actions[2] = spell(H, "overpower"), spell(H, "mortal_strike")
        H.Fire("ACTIONBAR_SLOT_CHANGED", 1)
        H.Fire("ACTIONBAR_SLOT_CHANGED", 2)
        H.RunTimers(H.ctl.now + 1)
        assert.is_false(g.on(e.ActionButton1))
        assert.is_true(g.on(e.ActionButton2))
    end)

    it("re-reads the key text on UPDATE_BINDINGS after the debounce", function()
        local H = boot()
        world.actions[1] = spell(H, "mortal_strike")
        world.keys.ACTIONBUTTON1 = "1"
        assert.are.equal("1", info(H).mortal_strike.upper[1])
        world.keys.ACTIONBUTTON1 = "SHIFT-1"
        H.Fire("UPDATE_BINDINGS")
        H.RunTimers(H.ctl.now + 1)
        assert.are.equal("S1", H.Hekili.KeybindInfo.mortal_strike.upper[1])
    end)
end)

describe("the Druid's form pages", function()
    local dlw = require("Forever.helpers.druid_loop_world")

    it("answer the form's page first: cat 7, prowl 8, bear 9, moonkin 10, else page 1", function()
        local H = boot(dlw.Feral.character(), "Feral (wowsims.com)")
        -- one ability on page 1 (slot 5), 7 (slot 74), 8 (slot 88), 9 (slot 99) and 10 (slot 114), a key each
        for _, slot in ipairs({ 5, 74, 88, 99, 114 }) do
            world.actions[slot] = spell(H, "rake")
        end
        world.keys.ACTIONBUTTON5, world.keys.ACTIONBUTTON2 = "5", "2" -- slot 5; slot 74 (page 7, button 2)
        world.keys.ACTIONBUTTON4, world.keys.ACTIONBUTTON3 = "4", "3" -- slot 88 (page 8, button 4); slot 99 (page 9, button 3)
        world.keys.ACTIONBUTTON6 = "6" -- slot 114 (page 10, button 6)
        info(H)
        local conf = H.Hekili.DB.profile.displays.Primary
        local S = H.Hekili.State
        local buff = rawget(S, "buff")
        local function form(cat, bear, owl, prowl)
            rawset(S, "buff", { cat_form = { up = cat }, bear_form = { up = bear }, moonkin_form = { up = owl } })
            rawset(S, "prowling", prowl)
            local text = H.Hekili:GetBindingForAction("rake", conf, 1)
            rawset(S, "buff", buff)
            rawset(S, "prowling", nil)
            return text
        end
        assert.are.equal("5", form(false, false, false, false))
        assert.are.equal("2", form(true, false, false, false))
        assert.are.equal("4", form(true, false, false, true))
        assert.are.equal("3", form(false, true, false, false))
        assert.are.equal("6", form(false, false, true, false))
    end)
end)

describe("the Rogue's stealth pages", function()
    local rw = require("Forever.helpers.rogue_world")

    it("answer page 7 first while stealthed, else page 1", function()
        local H = boot(rw.Combat.character(), rw.Combat.PACK)
        world.actions[5], world.actions[74] = spell(H, "sinister_strike"), spell(H, "sinister_strike")
        world.keys.ACTIONBUTTON5, world.keys.ACTIONBUTTON2 = "5", "2"
        info(H)
        local conf = H.Hekili.DB.profile.displays.Primary
        local S = H.Hekili.State
        local stealthed = rawget(S, "stealthed")
        rawset(S, "stealthed", { all = false })
        assert.are.same({ "5", 1 }, { H.Hekili:GetBindingForAction("sinister_strike", conf, 1) })
        rawset(S, "stealthed", { all = true })
        assert.are.same({ "2", 7 }, { H.Hekili:GetBindingForAction("sinister_strike", conf, 1) })
        rawset(S, "stealthed", stealthed)
    end)
end)

describe("the stance pages of a class with no page order of its own", function()
    -- Slam on button 7 of bonus bar 1 (Battle Stance), 4 of bonus bar 2 (Defensive), 2 of bonus bar 3 (Berserker)
    local function stances()
        local H = boot()
        world.actions[79], world.actions[88], world.actions[98] = spell(H, "slam"), spell(H, "slam"), spell(H, "slam")
        for b = 1, 12 do
            world.keys["ACTIONBUTTON" .. b] = "SHIFT-" .. b
        end
        return H, H.Hekili.DB.profile.displays.Primary
    end

    it("answer the page of the bonus bar on screen first", function()
        local H, conf = stances()
        info(H)
        local want = { { "S7", 7 }, { "S4", 8 }, { "S2", 9 } }
        for _, bonus in ipairs({ 1, 2, 3, 2, 1 }) do
            world.bonus = bonus
            assert.are.same(want[bonus], { H.Hekili:GetBindingForAction("slam", conf, 1) })
        end
    end)

    it("keep the default order without a bonus bar, or on one that is no stance page (Skyriding's 5)", function()
        local H, conf = stances()
        info(H)
        for _, bonus in ipairs({ 0, 5 }) do
            world.bonus = bonus
            assert.are.same({ "S7", 7 }, { H.Hekili:GetBindingForAction("slam", conf, 1) })
        end
    end)

    it("come before page 1, which the bonus bar covers, and leave an ability of another page its key", function()
        local H, conf = stances()
        world.actions[1], world.actions[27] = spell(H, "slam"), spell(H, "mortal_strike")
        world.actions[78] = spell(H, "overpower") -- Battle Stance's page only
        world.keys.MULTIACTIONBAR3BUTTON3 = "3"
        info(H)
        world.bonus = 2
        assert.are.same({ "S4", 8 }, { H.Hekili:GetBindingForAction("slam", conf, 1) })
        assert.are.same({ "3", 3 }, { H.Hekili:GetBindingForAction("mortal_strike", conf, 1) })
        assert.are.same({ "S6", 7 }, { H.Hekili:GetBindingForAction("overpower", conf, 1) })
        world.bonus = 0
        assert.are.same({ "S1", 1 }, { H.Hekili:GetBindingForAction("slam", conf, 1) })
    end)

    it("still come after a provider's page 0 and the player's own text", function()
        local H, conf = stances()
        world.bonus = 2
        H.Hekili:RegisterButtonProvider("Mine", {
            api = 1,
            Scan = function(add)
                add(nil, "spell", id(H, "slam"), "F5")
            end,
        })
        info(H)
        assert.are.same({ "F5", 0 }, { H.Hekili:GetBindingForAction("slam", conf, 1) })
        H.Hekili.DB.profile.specs[H.Hekili.State.spec.id].abilities.slam.keybind = "Mine"
        assert.are.equal("Mine", H.Hekili:GetBindingForAction("slam", conf, 1))
    end)
end)

describe("Bartender4", function()
    it("reads BT4Button<i>'s click binding on page ceil(i/12); its slots keep the Blizzard key out", function()
        local H = boot()
        H.env.Bartender4 = {}
        world.actions[30], world.actions[2] = spell(H, "mortal_strike"), spell(H, "overpower")
        world.keys["CLICK BT4Button30:Keybind"] = "SHIFT-5"
        world.keys.MULTIACTIONBAR3BUTTON6 = "6" -- Blizzard's key for slot 30: claimed by Bartender4, not read
        world.keys.ACTIONBUTTON2 = "2" -- slot 2 has no Bartender4 binding: Blizzard's key is read
        local i = info(H)
        assert.are.same({ [3] = "S5" }, i.mortal_strike.upper)
        assert.are.same({ [1] = "2" }, i.overpower.upper)
    end)

    it("reads nothing from Bartender4 bindings while Bartender4 is not loaded", function()
        local H = boot()
        world.actions[30] = spell(H, "mortal_strike")
        world.keys["CLICK BT4Button30:Keybind"] = "SHIFT-5"
        world.keys.MULTIACTIONBAR3BUTTON6 = "6"
        assert.are.same({ [3] = "6" }, info(H).mortal_strike.upper)
    end)

    -- The inherited stance-page loop checked slot i's claim but read slot i + 1 (slots 73-144): a Bartender4 claim on
    -- slot 72 hid the Blizzard key of slot 73. CHANGED ON PURPOSE by the move to providers (EXT-1): a claim holds its
    -- own slot only.
    it("keeps the Blizzard key of slot 73 when Bartender4 claims slot 72 (the inherited off-by-one, fixed)", function()
        local H = boot()
        H.env.Bartender4 = {}
        world.actions[72], world.actions[73] = spell(H, "slam"), spell(H, "mortal_strike")
        world.keys["CLICK BT4Button72:Keybind"] = "SHIFT-9"
        world.keys.ACTIONBUTTON1 = "1" -- slot 73's key (page 7)
        local i = info(H)
        assert.are.equal("1", i.mortal_strike.upper[7])
        assert.are.equal("S9", i.slam.upper[6])
    end)

    -- The inherited reader gave a macro slot a key only when the macro's id was an ability's (Forever answers a macro
    -- slot with its spell's id); a macro index read nothing. CHANGED ON PURPOSE by the move to providers (EXT-1): keys
    -- resolve as the glow always did, the macro's spell (GetMacroSpell), else its item.
    it("gives a macro slot's key to the macro's spell (the glow's fallback, now the keys' too)", function()
        local H = boot()
        world.actions[5] = { "macro", 3 } -- macro index 3, casting Overpower
        world.keys.ACTIONBUTTON5 = "5"
        H.ns.Facade.GetMacroSpell = function(m)
            return m == 3 and id(H, "overpower") or nil
        end
        assert.are.equal("5", info(H).overpower.upper[1])
    end)

    it("glows a BT4 button by its state action", function()
        local H = boot()
        world.actions[2] = spell(H, "overpower")
        local e = H.env
        e.BT4Button7 = { _state_action = 2, action = 7 }
        local BG, g, put = glowing(H)
        BG.Rescan()
        put("overpower")
        assert.is_true(g.on(e.BT4Button7))
    end)
end)

describe("ElvUI", function()
    local function elv(H, bar, b, fields)
        local name = "ElvUI_Bar" .. bar .. "Button" .. b
        fields.GetName = named(name)
        H.env[name] = fields
        return fields
    end

    it("reads a button's bindstring, keyBoundTarget or click binding on the bar's page", function()
        local H = boot()
        H.env.ElvUI = {}
        world.actions[5], world.actions[6], world.actions[7] =
            spell(H, "mortal_strike"), spell(H, "overpower"), spell(H, "slam")
        elv(H, 1, 1, { _state_action = 5, bindstring = "ELVUIBAR1BUTTON1" })
        elv(H, 2, 1, { _state_action = 6, keyBoundTarget = "ELVUIBAR2BUTTON1" })
        elv(H, 3, 1, { _state_action = 7 })
        world.keys.ELVUIBAR1BUTTON1, world.keys.ELVUIBAR2BUTTON1 = "CTRL-1", "ALT-1"
        world.keys["CLICK ElvUI_Bar3Button1:LeftButton"] = "SHIFT-1"
        local i = info(H)
        assert.are.same({ [1] = "C1" }, i.mortal_strike.upper)
        assert.are.same({ [2] = "A1" }, i.overpower.upper)
        assert.are.same({ [3] = "S1" }, i.slam.upper)
    end)

    it("claims a button's slot even with no key, so Blizzard's key for it is not read", function()
        local H = boot()
        H.env.ElvUI = {}
        world.actions[2] = spell(H, "overpower")
        elv(H, 1, 1, { _state_action = 2 })
        world.keys.ACTIONBUTTON2 = "2"
        local i = info(H)
        assert.is_true(i.overpower == nil or next(i.overpower.upper) == nil)
    end)

    it("reads a disabled bar above 6 through ACTIONBUTTON<b>", function()
        local H = boot()
        H.env.ElvUI = {}
        H.env.ElvUI_Bar7 = { db = { enabled = false } }
        elv(H, 1, 1, {}) -- ElvUI's bars are read only while its first button exists
        world.actions[99] = spell(H, "slam")
        elv(H, 7, 3, { _state_action = 99, bindstring = "ELVUIBAR7BUTTON3" })
        world.keys.ELVUIBAR7BUTTON3, world.keys.ACTIONBUTTON3 = "CTRL-3", "3"
        assert.are.equal("3", info(H).slam.upper[7])
        H.env.ElvUI_Bar7.db.enabled = true
        assert.are.equal("C3", info(H).slam.upper[7])
    end)

    it("lets an unclaimed Blizzard key on the same page overwrite the ElvUI key (last write wins)", function()
        local H = boot()
        H.env.ElvUI = {}
        world.actions[5], world.actions[1] = spell(H, "mortal_strike"), spell(H, "mortal_strike")
        elv(H, 1, 1, { _state_action = 5, bindstring = "ELVUIBAR1BUTTON1" })
        world.keys.ELVUIBAR1BUTTON1, world.keys.ACTIONBUTTON1 = "CTRL-1", "1"
        assert.are.same({ [1] = "1" }, info(H).mortal_strike.upper)
    end)

    it("reads ElvUI bindings only with ElvUI loaded and its first button present", function()
        local H = boot()
        world.actions[5] = spell(H, "mortal_strike")
        elv(H, 1, 2, { _state_action = 5, bindstring = "ELVUIBAR1BUTTON2" })
        world.keys.ELVUIBAR1BUTTON2 = "CTRL-2"
        H.env.ElvUI = {}
        local i = info(H) -- no ElvUI_Bar1Button1
        assert.is_true(i.mortal_strike == nil or next(i.mortal_strike.upper) == nil)
    end)
end)

describe("Dominos", function()
    it("glows a Dominos bar's buttons", function()
        local H = boot()
        world.actions[3] = spell(H, "slam")
        local btn = { action = 3 }
        H.env.DominosFrame4 = { buttons = { btn } }
        local BG, g, put = glowing(H)
        BG.Rescan()
        put("slam")
        assert.is_true(g.on(btn))
    end)
end)

-- Two bar addons at once. The inherited keybind chain was exclusive (Bartender4, else Dominos, else ElvUI) while the
-- glow walked every bar addon. CHANGED ON PURPOSE by the move to providers (owner 12-04, ext-api-design §7 item 10):
-- both count (one priority: neither keeps the other's key out, even on one slot).
describe("two bar addons loaded at once", function()
    it("reads both addons' keys, and glows both addons' buttons", function()
        local H = boot()
        H.env.Bartender4, H.env.ElvUI = {}, {}
        world.actions[30], world.actions[5] = spell(H, "mortal_strike"), spell(H, "slam")
        world.keys["CLICK BT4Button30:Keybind"] = "SHIFT-5"
        H.env.ElvUI_Bar1Button1 =
            { _state_action = 5, bindstring = "ELVUIBAR1BUTTON1", GetName = named("ElvUI_Bar1Button1") }
        world.keys.ELVUIBAR1BUTTON1 = "CTRL-1"
        local i = info(H)
        assert.are.equal("S5", i.mortal_strike.upper[3])
        assert.are.same({ [1] = "C1" }, i.slam.upper) -- ElvUI's key counts too
        local e = H.env
        e.BT4Button30 = { _state_action = 30 }
        local BG, g, put = glowing(H)
        BG.Rescan()
        put("slam")
        assert.is_true(g.on(e.ElvUI_Bar1Button1))
        put("mortal_strike")
        assert.is_true(g.on(e.BT4Button30))
    end)
end)
