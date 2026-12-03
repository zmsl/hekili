-- tests/Forever/settings_spec.lua (restructure plan, Task 6): the profile port, src/Hekili/Engine/Settings.lua.
-- Configure hands the engine the profile's subtables by reference (an edit inside one is live) and copies its
-- scalars (a scalar edit needs another Configure); the headless boot runs OnInitialize -> InitializeProfile ->
-- Configure from the fresh AceDB profile, and the engine recommends from it.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

local SUBTABLES =
    { "specs", "packs", "toggles", "displays", "performance", "notifications", "specChoice", "specMigrated" }
local SCALARS = { "enabled", "screenshot" }

-- A fresh Settings.lua: returns Hekili.Engine.
local function load()
    local env = setmetatable({ Hekili = { Engine = {} } }, { __index = _G })
    local f = assert(loadfile("src/Hekili/Engine/Settings.lua"))
    setfenv(f, env)
    f("Hekili", {})
    return env.Hekili.Engine
end

local function profile()
    -- autoSnapshot: a key saved profiles may still hold (the option is gone, audit item 18a); the engine ignores it
    local p = { enabled = true, autoSnapshot = true, screenshot = false }
    for _, k in ipairs(SUBTABLES) do
        p[k] = {}
    end
    p.toggles.cooldowns = { value = false }
    return p
end

describe("Engine.Configure (pure)", function()
    local Engine
    before_each(function()
        Engine = load()
    end)

    it("swaps every subtable by identity, copies every scalar and bumps the version", function()
        local s = Engine.settings
        assert.are.equal(0, s.version)
        for n, p in ipairs({ profile(), profile() }) do
            p.screenshot = n == 2
            Engine.Configure(p)
            assert.are.equal(s, Engine.settings) -- the one preallocated table
            assert.are.equal(n, s.version)
            for _, k in ipairs(SUBTABLES) do
                assert.are.equal(p[k], s[k], k)
            end
            for _, k in ipairs(SCALARS) do
                assert.are.equal(p[k], s[k], k)
            end
            assert.is_nil(s.autoSnapshot)
        end
    end)

    it("sees a toggle flipped in the Options-held table with no second call", function()
        local p = profile()
        Engine.Configure(p)
        p.toggles.cooldowns.value = true
        assert.is_true(Engine.settings.toggles.cooldowns.value)
    end)

    it("does not see a scalar changed in the profile until Configure runs again", function()
        local p = profile()
        Engine.Configure(p)
        p.enabled = false
        assert.is_true(Engine.settings.enabled)
        Engine.Configure(p)
        assert.is_false(Engine.settings.enabled)
    end)
end)

describe("Engine.Configure (headless Arms boot)", function()
    it("runs once from the fixture profile through OnInitialize -> InitializeProfile", function()
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        local s, p = H.Hekili.Engine.settings, H.Hekili.DB.profile
        assert.are.equal(1, s.version)
        for _, k in ipairs(SUBTABLES) do
            assert.are.equal(p[k], s[k], k)
        end
        for _, k in ipairs(SCALARS) do
            assert.are.equal(p[k], s[k], k)
        end
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        assert.is_true(headless.cycle(H, H.ctl.now + 0.2))
        assert.is_string(H.Hekili.Engine.Output.Primary.recs[1].actionName)
        assert.are.same({}, H.errors)
        assert.are.same({}, headless.unexpected(H, "run"))
    end)

    -- The class pack loads in OnInitialize before the profile (Engine/Content.lua): its spec's defaults are in the
    -- AceDB defaults from the start, so nothing re-registers them and every early holder of a profile subtable keeps
    -- the live one (LibDBIcon's iconStore: the minimap button's position and lock).
    it("keeps a saved spec setting and the minimap button's db (an all-default iconStore) across the boot", function()
        local saved = {
            profiles = {
                Default = { specs = { [100011] = { settings = { wowsims_recklessness = true } } }, iconStore = {} },
            },
        }
        local H = headless.new({ character = ww.character(), pack = ww.PACK, saved = saved })
        assert.are.same({}, H.loadErrors)
        local p = H.Hekili.DB.profile
        -- the settings store's migration moved it under the spec's priority; the default stays unset
        assert.is_true(p.specs[100011].packSettings["warrior-arms-wowsims"].wowsims_recklessness)
        assert.is_true(H.Hekili.State.settings.wowsims_recklessness)
        assert.is_true(H.Hekili.State.settings.wowsims_stance_dance) -- a default the spec registered (on since a4bb3482df)
        assert.are.equal(p.iconStore, saved.profiles.Default.iconStore)
        local icon = H.env.LibStub("LibDBIcon-1.0", true)
        local button = icon and icon:GetMinimapButton("Hekili")
        assert.is_not_nil(button)
        assert.are.equal(p.iconStore, button.db)
    end)
end)

-- (1.0.0 settings, lane A) Unset means default: nothing seeds a registered default into the profile; the simulation,
-- the belief's copy and the option read the settings store (Engine/Settings.lua), which answers the default.
describe("the settings store at the boot", function()
    local function boot(saved)
        local H = headless.new({ character = ww.character(), pack = ww.PACK, saved = saved })
        assert.are.same({}, H.loadErrors)
        return H, H.Hekili.State.spec.id
    end

    it("seeds no default into the profile, at the spec load or the options build", function()
        local H, id = boot()
        H.Hekili:EmbedSpecOptions()
        local sp = H.Hekili.DB.profile.specs[id]
        for _, e in ipairs(H.Hekili.Class.specs[id].settings) do
            assert.is_nil(rawget(sp.settings, e.name), e.name)
        end
        assert.is_nil(rawget(sp, "packSettings"))
        -- and every reader answers the registered default
        assert.is_true(H.Hekili.State.settings.wowsims_stance_dance)
        assert.is_true(H.Hekili.Engine.effective.wowsims_stance_dance)
        assert.are.equal(30, H.Hekili.State.settings.healthstone_health) -- a common (shared content) setting
    end)

    it("reads a value saved for the selected priority; another priority keeps its own", function()
        local H, id = boot()
        local hk = H.Hekili
        assert.is_true(H.ns.SetSpecSetting(id, "wowsims_stance_dance", false))
        assert.are.same(
            { ["warrior-arms-wowsims"] = { wowsims_stance_dance = false } },
            hk.DB.profile.specs[id].packSettings
        )
        assert.is_false(hk.State.settings.wowsims_stance_dance)
        -- the priority switch (another priority of the spec, activated): its own values, the default here
        hk.DB.profile.packs.Other = { spec = id, lists = {}, builtIn = false }
        hk:ActivatePack(id, "Other")
        assert.is_true(hk.State.settings.wowsims_stance_dance)
        hk:ActivatePack(id, ww.PACK)
        assert.is_false(hk.State.settings.wowsims_stance_dance)
        assert.is_true(H.ns.SetSpecSetting(id, "wowsims_stance_dance", nil)) -- Reset
        assert.is_true(hk.State.settings.wowsims_stance_dance)
        assert.is_nil(hk.DB.profile.specs[id].packSettings["warrior-arms-wowsims"].wowsims_stance_dance)
    end)

    it("saves a common setting on the spec, the same under every priority", function()
        local H, id = boot()
        local hk = H.Hekili
        assert.is_true(H.ns.SetSpecSetting(id, "healthstone_health", 45))
        assert.are.equal(45, hk.DB.profile.specs[id].settings.healthstone_health)
        hk.DB.profile.packs.Other = { spec = id, lists = {}, builtIn = false }
        hk:ActivatePack(id, "Other")
        assert.are.equal(45, hk.State.settings.healthstone_health)
    end)

    it("migrates a saved profile once: seeded defaults cleared, a chosen value kept under each priority", function()
        local saved = {
            profiles = {
                Default = {
                    specs = {
                        [100011] = {
                            settings = {
                                wowsims_recklessness = true, -- chosen (default off)
                                wowsims_stance_dance = true, -- seeded (the default since a4bb3482df)
                                healthstone_health = 30, -- seeded (common)
                                healing_potion_health = 40, -- chosen (common)
                            },
                        },
                    },
                },
            },
        }
        local H, id = boot(saved)
        local sp = H.Hekili.DB.profile.specs[id]
        assert.are.same({ healing_potion_health = 40 }, sp.settings)
        assert.are.same({ ["warrior-arms-wowsims"] = { wowsims_recklessness = true } }, sp.packSettings)
        assert.are.equal(2, sp.settingsStore)
        local s = H.Hekili.State.settings
        assert.are.same({ true, true, 30, 40 }, {
            s.wowsims_recklessness,
            s.wowsims_stance_dance,
            s.healthstone_health,
            s.healing_potion_health,
        })
    end)

    it("keeps an old profile's saved Stance Dance false as chosen under the new default true", function()
        local saved = {
            profiles = { Default = { specs = { [100011] = { settings = { wowsims_stance_dance = false } } } } },
        }
        local H, id = boot(saved)
        local sp = H.Hekili.DB.profile.specs[id]
        assert.is_false(sp.packSettings["warrior-arms-wowsims"].wowsims_stance_dance)
        assert.is_false(H.Hekili.State.settings.wowsims_stance_dance)
    end)

    it("follows a profile switch", function()
        local H, id = boot()
        local hk = H.Hekili
        H.ns.SetSpecSetting(id, "wowsims_stance_dance", false)
        hk.DB:SetProfile("Other")
        H.RunTimers(H.ctl.now + 10)
        assert.is_true(hk.State.settings.wowsims_stance_dance)
        hk.DB:SetProfile("Default")
        H.RunTimers(H.ctl.now + 20)
        assert.is_false(hk.State.settings.wowsims_stance_dance)
    end)
end)

describe("the harness's setting values", function()
    it("are set on both instances' profiles by the loop unless the content says game", function()
        local loop = require("Game.harness.loop")
        local L = loop.new(ww)
        for _, H in ipairs({ L.us, L.oracle }) do
            assert.is_true(H.Hekili.State.settings.maintain_thunder_clap)
        end
        L = loop.new(setmetatable({ SCENARIO = "game" }, { __index = ww }))
        for _, H in ipairs({ L.us, L.oracle }) do
            assert.is_false(H.Hekili.State.settings.maintain_thunder_clap)
        end
    end)

    it("leave no `sim` in a registration: refused at load", function()
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        local id = H.Hekili.State.spec.id
        assert.error_matches(function()
            H.Hekili.Class.specs[id]:RegisterSetting("probe_sim", false, { type = "toggle", name = "P", sim = true })
        end, "RegisterSetting probe_sim: `sim` is gone", 1, true)
    end)
end)

-- A choice setting (central fix 25): RegisterSetting with an AceConfig `select` (`values`: candidate key -> display
-- name, `sorting`: their order), a default (and any per-priority default) among them. A priority reads it as
-- `settings.<key>='<candidate>'` (the script language passes the quoted string through: no parser rule).
describe("a choice setting", function()
    local alloc = require("Game.State.helpers.alloc")
    local CHOICES = { alpha = "Alpha", beta = "Beta", none = "None" }
    local ORDER = { "alpha", "beta", "none" }

    -- the booted Arms instance with `pick` registered; `set(v)` saves it through the settings store
    local function boot()
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        local toggles = H.Hekili.DB.profile.toggles -- (L1808) one display: the snapshot read below is Primary's
        toggles.defensives.separate, toggles.interrupts.separate = false, false
        local id = H.Hekili.State.spec.id
        local spec = H.Hekili.Class.specs[id]
        local option = { type = "select", name = "Pick", desc = "A choice.", values = CHOICES, sorting = ORDER }
        spec:RegisterSetting("pick", "beta", option)
        H.Hekili:SpecializationChanged()
        local function set(v)
            assert.is_true(H.ns.SetSpecSetting(id, "pick", v))
        end
        return H, set, option, spec
    end

    it("answers its default unset, leaves the option text alone and the profile empty", function()
        local H, _, option = boot()
        assert.are.equal("beta", H.Hekili.State.settings.pick)
        assert.are.equal("A choice.", option.desc)
        assert.is_nil(rawget(H.Hekili.DB.profile.specs[H.Hekili.State.spec.id].settings, "pick"))
    end)

    it("refuses a default or a per-priority default that is not a candidate", function()
        local _, _, _, spec = boot()
        assert.error_matches(function()
            spec:RegisterSetting("bad", "gamma", { type = "select", name = "B", values = CHOICES, sorting = ORDER })
        end, "RegisterSetting bad: gamma is not one of its values", 1, true)
        assert.error_matches(function()
            spec:RegisterSetting(
                "bad2",
                "alpha",
                { type = "select", name = "B", values = CHOICES, defaults = { [ww.PACK] = "gamma" } }
            )
        end, "RegisterSetting bad2: gamma is not one of its values", 1, true)
    end)

    it("answers each candidate's condition, allocation-free once warm", function()
        local H, set = boot()
        local lists = H.Hekili.DB.profile.packs[ww.PACK].lists
        local list = next(lists)
        for i, k in ipairs(ORDER) do
            table.insert(
                lists[list],
                i,
                { action = "battle_shout", criteria = "settings.pick='" .. k .. "'", enabled = true }
            )
        end
        H.Hekili:LoadScripts()
        local function fired()
            assert.is_true(headless.cycle(H, H.ctl.now + 1))
            H.Hekili.State.reset()
            local out = {}
            for i = 1, #ORDER do
                out[i] = H.Hekili.Scripts:CheckScript(ww.PACK .. ":" .. list .. ":" .. i)
            end
            return out
        end
        assert.are.same({ false, true, false }, fired())
        set("alpha")
        assert.are.same({ true, false, false }, fired())
        set("none")
        assert.are.same({ false, false, true }, fired())
        assert.are.same({}, H.errors)
        local id = ww.PACK .. ":" .. list .. ":3"
        assert.are.equal(
            0,
            alloc.bytes(function()
                H.Hekili.Scripts:CheckScript(id)
            end, 500)
        )
    end)

    -- lane SET-D2 (translator rule 27): a choice is also read as `!='<candidate>'`, negated, and as an or of `=` terms
    it("answers the not-equal, negated and either-of forms", function()
        local H, set = boot()
        local lists = H.Hekili.DB.profile.packs[ww.PACK].lists
        local list = next(lists)
        local forms = {
            "settings.pick!='none'",
            "!(settings.pick!='none')&active_enemies>0",
            "(settings.pick='alpha'|settings.pick='none')",
            "!(settings.pick='beta')",
        }
        for i, f in ipairs(forms) do
            table.insert(lists[list], i, { action = "battle_shout", criteria = f, enabled = true })
        end
        H.Hekili:LoadScripts()
        local function fired()
            assert.is_true(headless.cycle(H, H.ctl.now + 1))
            H.Hekili.State.reset()
            local out = {}
            for i = 1, #forms do
                out[i] = H.Hekili.Scripts:CheckScript(ww.PACK .. ":" .. list .. ":" .. i)
            end
            return out
        end
        assert.are.same({ true, false, false, false }, fired()) -- beta
        set("alpha")
        assert.are.same({ true, false, true, true }, fired())
        set("none")
        assert.are.same({ false, true, true, true }, fired())
        assert.are.same({}, H.errors)
    end)

    -- Fix 31 G1: the debug printer skips quoted literals, so a snapshot renders the term with its value and never reads
    -- the candidate as a state key ("Unknown key 'alpha'").
    it("renders the term with its value in a snapshot, never reading the quoted candidate", function()
        local H, set = boot()
        local hk = H.Hekili
        hk.Engine.settings.screenshot = false -- the harness has no Screenshot()
        local lists = hk.DB.profile.packs[ww.PACK].lists
        table.insert(
            lists.precombat,
            1,
            { action = "battle_shout", criteria = "settings.pick='alpha'", enabled = true }
        )
        table.insert(lists.precombat, 2, { action = "battle_shout", criteria = 'settings.pick="none"', enabled = true })
        hk:LoadScripts()
        assert.is_true(headless.cycle(H, H.ctl.now + 1))
        local before = #H.ns.snapshots
        hk:MakeSnapshot()
        assert.is_true(#H.ns.snapshots > before)
        assert.are.same({}, H.errors)
        local log = H.ns.snapshots[before + 1].log
        assert.is_truthy(log:find("settings.pick[beta]='alpha'", 1, true))
        assert.is_truthy(log:find("settings.pick[beta]='none'", 1, true)) -- a double-quoted one prints single-quoted
        assert.is_truthy(log:find("pick = beta", 1, true)) -- the settings block: the default, unset in the profile
        set("none") -- and the double-quoted one evaluates too
        hk.State.reset()
        assert.is_true(hk.Scripts:CheckScript(ww.PACK .. ":precombat:2"))
    end)

    it("is a dropdown on the spec's settings page, and /hekili set spec picks a candidate", function()
        local H = boot()
        local s = H.Hekili.State.settings
        H.Hekili:EmbedSpecOptions()
        H.Hekili:EmbedPackOptions()
        local key = H.Hekili.State.spec.key
        local o = H.Hekili.Options.args.packs.plugins.specializations[key].args.core.plugins.settings.pick
        assert.are.same({ "select", CHOICES, ORDER }, { o.type, o.values, o.sorting })
        local info = { "packs", key, "core", "pick" }
        assert.are.equal("beta", o.get(info))
        o.set(info, "alpha")
        assert.are.equal("alpha", s.pick)
        assert.are.equal("alpha", o.get(info))
        H.Hekili:CmdLine("set spec pick none")
        assert.are.equal("none", s.pick)
        H.Hekili:CmdLine("set spec pick gamma") -- not a candidate: unchanged
        assert.are.equal("none", s.pick)
    end)
end)

-- (owner 2026-11-29) Warrior's defensive thresholds show only where a priority reads them, common there: Shield Wall
-- (baseline) and Last Stand (a Protection talent) on Protection; Stoneform and Shatter Curse (racials) on every spec
-- (x4-racials: every pack's line)
describe("the Warrior's health thresholds", function()
    it("are common, where a priority reads them", function()
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        local out = {}
        for _, t in ipairs(H.Hekili.Class.kit.trees) do
            for _, key in ipairs({
                "shield_wall_health",
                "stoneform_health",
                "shatter_curse_health",
                "last_stand_health",
            }) do
                local e = H.ns.SettingEntry(t.id, key)
                out[#out + 1] = t.key .. " " .. key .. " " .. (e and (e.common and "common" or "priority") or "none")
            end
        end
        assert.are.same({
            "arms shield_wall_health none",
            "arms stoneform_health common", -- x4-racials: every Warrior pack's racial lines read them
            "arms shatter_curse_health common",
            "arms last_stand_health none",
            "fury shield_wall_health none",
            "fury stoneform_health common",
            "fury shatter_curse_health common",
            "fury last_stand_health none",
            "protection shield_wall_health common",
            "protection stoneform_health common",
            "protection shatter_curse_health common",
            "protection last_stand_health common",
        }, out)
    end)
end)

-- (1.0.0 settings, lane A) /hekili set spec through the settings store: the exact key first, then the one key it begins;
-- several: the candidates listed, nothing changed. A toggle flips the value in force (an unset default-on one goes off).
describe("/hekili set spec", function()
    local function boot()
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        local spec = H.Hekili.Class.specs[H.Hekili.State.spec.id]
        spec:RegisterSetting("probe", true, { type = "toggle", name = "Probe" })
        spec:RegisterSetting("probe_more", false, { type = "toggle", name = "More" })
        spec:RegisterSetting("probe_extra", 5, { type = "range", name = "Extra", min = 0, max = 10 })
        H.Hekili:SpecializationChanged()
        H.said = {}
        H.Hekili.Print = function(_, ...)
            H.said[#H.said + 1] = table.concat({ ... }, " ")
        end
        return H, H.Hekili.State.settings
    end

    -- (SET-G final review m1) a choice's entry may name a spell by token; the chat line shows the client's plain name
    it("prints a choice's entry as plain text, never its {spell:id} token", function()
        local H = boot()
        local spec = H.Hekili.Class.specs[H.Hekili.State.spec.id]
        spec:RegisterSetting("probe_pick", "a", {
            type = "select",
            name = "Pick",
            values = { a = "None", b = "{spell:6343}" },
            sorting = { "a", "b" },
        })
        H.Hekili:SpecializationChanged()
        H.said = {}
        H.Hekili:CmdLine("set spec probe_pick b")
        local out = table.concat(H.said, "\n")
        assert.is_truthy(out:find("probe_pick", 1, true))
        assert.is_nil(out:find("{spell:", 1, true), out)
        assert.is_truthy(out:find(H.Hekili:ResolveTokens("{spell:6343}", "plain"), 1, true), out)
    end)

    -- (SET-G final review m2) the old page resolves a token of any kind, not only a numeric argument
    it("shows a non-numeric token as its plain text on the old options page", function()
        local H = boot()
        H.Hekili:RegisterToken("tag", function(arg)
            return "<" .. arg .. ">"
        end)
        local spec = H.Hekili.Class.specs[H.Hekili.State.spec.id]
        spec:RegisterSetting("probe_tag", true, { type = "toggle", name = "Use {tag:abc}", desc = "Keeps {tag:xyz}" })
        H.Hekili:SpecializationChanged()
        H.Hekili:EmbedSpecOptions()
        H.Hekili:EmbedPackOptions()
        local key = H.Hekili.State.spec.key
        local o = H.Hekili.Options.args.packs.plugins.specializations[key].args.core.plugins.settings.probe_tag
        assert.are.same({ "Use <abc>", "Keeps <xyz>" }, { o.name, o.desc })
    end)

    it("toggles the value in force: an unset setting whose default is on goes off", function()
        local H, s = boot()
        assert.is_true(s.probe)
        H.Hekili:CmdLine("set spec probe")
        assert.is_false(s.probe)
        H.Hekili:CmdLine("set spec probe")
        assert.is_true(s.probe)
    end)

    it("takes the exact key over a prefix, a unique prefix, and lists several without a change", function()
        local H, s = boot()
        H.Hekili:CmdLine("set spec probe off") -- exact, though probe_more and probe_extra begin with it too
        assert.are.same({ false, false, 5 }, { s.probe, s.probe_more, s.probe_extra })
        H.Hekili:CmdLine("set spec probe_m on") -- the one key it begins
        assert.is_true(s.probe_more)
        local n = #H.said
        H.Hekili:CmdLine("set spec probe_ 7") -- probe_more and probe_extra: listed, nothing set
        assert.are.same({ false, true, 5 }, { s.probe, s.probe_more, s.probe_extra })
        local out = table.concat(H.said, "\n", n + 1)
        assert.is_truthy(out:find("probe_more", 1, true) and out:find("probe_extra", 1, true))
        assert.are.equal(n + 1, #H.said) -- the list only, no "Invalid spec setting" after it (review M-2)
    end)

    -- (review M-1) with no priority selected a per-priority value has nowhere to go: say so, never "set to"
    it("says a value was not saved while the spec runs no priority", function()
        local H, s = boot()
        H.Hekili.DB.profile.specs[H.Hekili.State.spec.id].package = "(none)"
        H.Hekili:CmdLine("set spec probe_extra 7")
        assert.are.equal(5, s.probe_extra)
        assert.is_falsy(H.said[#H.said]:find("set to", 1, true), H.said[#H.said])
        assert.is_truthy(H.said[#H.said]:find("not saved", 1, true), H.said[#H.said])
        H.Hekili:CmdLine("set spec probe")
        assert.is_true(s.probe)
        assert.is_truthy(H.said[#H.said]:find("not saved", 1, true), H.said[#H.said])
    end)

    it("answers a missing name as an invalid setting", function()
        local H = boot()
        H.Hekili:CmdLine("set spec")
        assert.are.same({}, H.errors)
        assert.is_truthy(H.said[#H.said]:find("Invalid spec setting", 1, true))
    end)

    it("lists every setting with its value in force, an unset range included", function()
        local H = boot()
        local n = #H.said
        H.Hekili:CmdLine("set")
        local out = table.concat(H.said, "\n", n + 1)
        assert.is_truthy(out:find("probe_extra", 1, true))
        assert.is_truthy(out:find("5.00", 1, true))
        assert.are.same({}, H.errors)
    end)
end)

-- (1.0.0 settings, lane A) The registry fields beside AceConfig's (owner-approved, L2071): `advanced`, `defaults`,
-- `unit`, `showIf`, and `section` as the card. Taken out of the AceConfig option, kept on the entry, checked at load.
describe("a setting's registry fields", function()
    local function spec()
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        return H.Hekili.Class.specs[H.Hekili.State.spec.id], H
    end

    it("keeps each on the entry and out of the AceConfig option", function()
        local s, H = spec()
        s:RegisterSetting("base", false, { type = "toggle", name = "Base" })
        local o = {
            type = "range",
            name = "Depth",
            min = 0,
            max = 100,
            advanced = true,
            unit = "seconds",
            item = 5509,
            defaults = { ["warrior-arms-wowsims"] = 20, Other = 30 },
            showIf = { key = "base", value = true },
            section = { name = "Card", desc = "Text." },
        }
        s:RegisterSetting("depth", 10, o)
        local e = s.settings[#s.settings]
        assert.are.same({
            "depth",
            10,
            true,
            "seconds",
            5509,
            { ["warrior-arms-wowsims"] = 20, Other = 30 },
            { key = "base", value = true },
        }, {
            e.name,
            e.default,
            e.advanced,
            e.unit,
            e.item,
            e.defaults,
            e.showIf,
        })
        assert.are.equal("Card", e.section.name)
        for _, k in ipairs({ "advanced", "unit", "item", "defaults", "showIf", "section" }) do
            assert.is_nil(o[k], k)
        end
        -- the selected priority supplies the default
        H.Hekili:SettingsChanged()
        assert.are.equal(20, H.Hekili.State.settings.depth)
    end)

    it("refuses a bad one at load", function()
        local s = spec()
        s:RegisterSetting("base", false, { type = "toggle", name = "Base" })
        local function refused(key, value, o, msg)
            assert.error_matches(function()
                s:RegisterSetting(key, value, o)
            end, "RegisterSetting " .. key .. ": " .. msg, 1, true)
        end
        refused("t1", { a = 1 }, { type = "toggle", name = "T" }, "the default is a table")
        refused("t2", false, { type = "toggle", name = "T", advanced = "yes" }, "advanced is not a boolean")
        refused("t3", 1, { type = "range", name = "T", unit = "" }, 'unit "" is not a unit kind')
        -- (owner 11-30) a kind, never a translated word: the page says it in the player's language
        refused("t3u", 1, { type = "range", name = "T", unit = "Sekunden" }, 'unit "Sekunden" is not a unit kind')
        refused("t3d", false, { type = "toggle", name = "T", disabled = true }, "`disabled` is not honoured")
        refused("t3b", 1, { type = "range", name = "T", item = "5509" }, "item is not an item id")
        refused("t3s", 1, { type = "range", name = "T", spell = 53 }, "spell is not an ability key")
        refused("t3c", 1, { type = "range", name = "T", spells = { a = "x" } }, "spells is not a choice's table")
        refused(
            "t3d",
            "a",
            { type = "select", name = "T", values = { a = "A" }, spells = { b = "x" } },
            "b is not one of its values"
        )
        refused(
            "t3e",
            "a",
            { type = "select", name = "T", values = { a = "A" }, spells = { a = 5 } },
            "spells[a] is not an ability key"
        )
        refused("t4", 1, { type = "range", name = "T", defaults = 5 }, "defaults is not a table")
        refused("t5", 1, { type = "range", name = "T", defaults = { [1] = 2 } }, "a defaults key is not a priority id")
        refused("t6", 1, { type = "range", name = "T", defaults = { P = true } }, "defaults[P] is not a number")
        refused("t7", 1, { type = "range", name = "T", showIf = { key = "later" } }, "showIf names no setting")
        refused("t8", 1, { type = "range", name = "T", showIf = { key = "base", value = 1 } }, "showIf.value is not")
        refused(
            "t9",
            1,
            { type = "range", name = "T", showIf = { key = "base", value = true, talent = 1 } },
            "showIf.talent"
        )
    end)
end)
