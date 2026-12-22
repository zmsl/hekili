-- tests/Forever/apl_input_spec.lua (L2409 lane A1, code design 2.4, 3.3; matrix V50, V51): what the editors get from the
-- game (src/Hekili/Options/AplInput.lua), on every class as the game loads it, with every shipped priority's saved
-- lists: every name in every condition, value and option is known, and every list to pick from is in order, without
-- doubles and with a name for each row. The code pack, the info entries, the values now and the combat lock.
local G = require("Forever.helpers.apl_golden")
local headless = require("Game.harness.headless")
local SECRET = require("Game.State.helpers.fake_api").SECRET -- a use of it raises

local worlds = {}
local function world(class)
    if not worlds[class] then
        local H = G.boot(class)
        worlds[class] = { H = H, ns = H.ns, Apl = H.ns.Apl, I = H.ns.AplInput, packs = H.Hekili.DB.profile.packs }
    end
    return worlds[class]
end

local KINDS = {
    "ability",
    "aura",
    "talent",
    "setting",
    "variable",
    "list",
    "window",
    "potion",
    "resource",
    "toggle",
    "scalar",
    "table",
}

-- fn( pack, its names, class ) for each shipped priority, under its own spec
local function eachPack(fn)
    for _, c in ipairs(G.classes()) do
        local w = world(c.class)
        for _, p in ipairs(c.packs) do
            local pack = assert(w.packs[p], p)
            fn(w, p, pack.lists, w.I.Names(pack.spec, pack.lists), c.class)
        end
    end
end

-- the names a priority's lists hold that `names` does not know, and how many texts were read
local function unknown(w, lists, names, out)
    local Apl, n = w.Apl, 0
    w.ns.AplVocab.Each(lists, function(e, list, i)
        local at = list .. ":" .. i .. " "
        for key, value in pairs(e) do
            local row = Apl.KEYS[key]
            if row and (row.control == "cond" or row.control == "expr") and value ~= "" then
                n = n + 1
                for _, x in
                    ipairs(Apl.Condition.Check(Apl.ToText(key, tostring(value)), Apl.RestrictFor(key, e), names))
                do
                    if x.code == "unknown_name" then
                        out[#out + 1] = at .. key .. ": " .. tostring(x.args.kind) .. " " .. x.args.name
                    end
                end
            elseif row and row.pick and (key ~= "action" or Apl.TypeOf(e) == "use") and row.types ~= "all" then
                n = n + 1
                if not names.get(row.pick, value) then
                    out[#out + 1] = at .. key .. ": " .. row.pick .. " " .. tostring(value)
                end
            end
        end
    end)
    return n
end

-- SimC's names without `action.` or `target.` that Engine/Sim/State.lua reads
local BARE = {
    "boss",
    "cast_regen",
    "cast_time",
    "charges",
    "charges_fractional",
    "combat",
    "cooldown_react",
    "cooldown_remains",
    "cooldown_up",
    "cost",
    "crit_pct_current",
    "duration",
    "execute_remains",
    "execute_time",
    "executing",
    "full_recharge_time",
    "in_flight",
    "in_flight_remains",
    "in_range",
    "level",
    "max_charges",
    "recharge_time",
    "tick_time",
    "ticks",
    "ticks_remain",
    "time_to_die",
    "time_to_max_charges",
    "travel_time",
}

describe("the editors' input on PUC #puc", function()
    it("knows every name of one class's priorities, and reads a check's value (PUC)", function()
        local w = world("DRUID")
        for p, pack in pairs(w.packs) do
            local out = {}
            assert.is_true(unknown(w, pack.lists, w.I.Names(pack.spec, pack.lists), out) > 0)
            assert.are.same({}, out, p)
        end
        assert(headless.cycle(w.H, w.H.ctl.now + 0.2))
        local p, text = w.H.Hekili.Engine.Output.status.packName, "health.pct"
        for list, entries in pairs(w.packs[p].lists) do
            for i, e in ipairs(entries) do
                if e.criteria and e.criteria:find(text .. "<=", 1, true) then
                    local v = w.I.Evaluate(p, list, i)({ text, text .. "<=50" })
                    assert.are.same({ [text] = 100, [text .. "<=50"] = false }, v)
                    return
                end
            end
        end
        error("no entry reads " .. text)
    end)
end)

describe("the editors' input", function()
    it("knows every name in every shipped priority", function()
        local missing = {}
        eachPack(function(w, p, lists, names, class)
            local out = {}
            local n = unknown(w, lists, names, out)
            assert.is_true(n > 0, p)
            for _, m in ipairs(out) do
                missing[#missing + 1] = class .. " " .. p .. " " .. m
            end
            local none = {}
            unknown(w, lists, w.ns.AplVocab.Names(w.ns.AplVocab.Build({})), none)
            assert.is_true(#none > 0, p .. ": an empty vocabulary must miss names")
        end)
        assert.are.same({}, missing)
    end)

    it("has every list in order, without doubles, each row with a name", function()
        local bad = {}
        eachPack(function(w, p, _, names)
            local fold = w.ns.UIKit.Fold
            for _, kind in ipairs(KINDS) do
                local seen, shown = {}, {}
                for _, g in ipairs(names.groups(kind)) do
                    local last
                    assert.is_true(#g.items > 0, p .. kind)
                    for _, item in ipairs(g.items) do
                        local at = p .. " " .. kind .. " " .. item.key
                        if seen[item.key] then
                            bad[#bad + 1] = at .. " twice"
                        end
                        seen[item.key] = true
                        if
                            type(item.text) ~= "string"
                            or item.text == ""
                            or item.text:sub(1, #(item.label or item.key)) ~= (item.label or item.key)
                        then
                            bad[#bad + 1] = at .. " has no name"
                        end
                        local text, loading = w.H.Hekili:ResolveTokens(item.text, "plain")
                        local order = loading and item.key or text -- an item this client has no name for yet
                        if loading then
                            text = item.text -- once its name is there, two rows of one item read the same
                        elseif text:find("[{}|]") then
                            bad[#bad + 1] = at .. " reads " .. text
                        end
                        if shown[text] then
                            bad[#bad + 1] = at .. " reads as " .. shown[text]
                        end
                        assert.are.equal(kind, item.kind, at)
                        shown[text] = item.key
                        if last and fold(last) > fold(order) then
                            bad[#bad + 1] = at .. " out of order"
                        end
                        last = order
                        assert.is_nil(item.icon, at) -- its token draws one
                        for _, c in ipairs(item.choices or {}) do
                            assert.is_truthy(c.text ~= "" and not c.text:find("|", 1, true), at .. " " .. c.text)
                        end
                        assert.are.equal(item, names.get(kind, item.key))
                    end
                end
            end
        end)
        assert.are.same({}, bad)
    end)

    -- an entry of priority `pack` whose conditions hold `text`
    local function entryWith(text, pack)
        local found
        eachPack(function(w, p, lists, names)
            for name, list in pairs(lists) do
                for i, e in ipairs(list) do
                    if p == pack and e.criteria and e.criteria:find(text, 1, true) then
                        found = { w = w, pack = p, list = name, index = i, entry = e, names = names }
                    end
                end
            end
        end)
        return assert(found, text)
    end

    it("offers nothing the words lane left without words, and only things that can be picked", function()
        eachPack(function(w, p, _, names)
            for _, kind in ipairs(KINDS) do
                for _, g in ipairs(names.groups(kind)) do
                    for _, item in ipairs(g.items) do
                        local at = p .. " " .. kind .. " " .. item.key
                        for _, key in ipairs({ "cast_id", "swap_form", "swap_stance" }) do
                            assert.are_not.equal(key, item.key, at)
                        end
                        if kind ~= "list" and kind ~= "variable" and kind ~= "window" and kind ~= "resource" then
                            assert.is_string(item.label, at) -- the harness has no client power names
                        end
                        if kind == "ability" then
                            assert.are.equal("use", w.Apl.TypeOf({ action = item.key }), at)
                        end
                    end
                end
            end
            assert.is_nil(names.get("setting", "no_such_setting"))
            assert.is_nil(names.get("nokind", "x"))
        end)
        local names = world("DRUID").I.Names(world("DRUID").packs["Feral (wowsims.com)"].spec, {})
        assert.is_not_nil(names.get("scalar", "swap_form")) -- known all the same
        assert.are.equal("minor_cooldowns", names.get("toggle", "essences").key)
        assert.are.equal("bool", names.get("table", "totem").fields["fire.up"].type)
        assert.are.equal("seconds", names.get("scalar", "mainhand_speed").type)
        assert.are.same({}, names.groups("list"))
        -- the harness's player has none of the shipped races: every racial is another's
        assert.is_not_nil(names.get("aura", "war_stomp"))
        for _, kind in ipairs({ "ability", "aura" }) do
            assert.are.same(
                {},
                names.groups(kind, function(i)
                    return i.origin == "racial"
                end)
            )
        end
    end)

    -- one condition per offered name, as a player picks it
    local FORM = {
        ability = "cooldown.%s.up",
        aura = "buff.%s.up",
        talent = "talent.%s.enabled",
        setting = "settings.%s",
        variable = "variable.%s",
        toggle = "toggle.%s",
        window = "window.%s.up",
        resource = "%s>0",
        scalar = "%s",
        table = "%s",
    }

    it("offers no name the compiler refuses, and a choice in the form it reads", function()
        local bad, tried = {}, {}
        eachPack(function(w, p, lists, names, class)
            local n, errors = 0, #w.H.errors
            local function try(text)
                if not tried[class .. text] then
                    tried[class .. text], n = true, n + 1
                    local out =
                        w.H.Hekili.Scripts.ConvertScript({ action = "wait", criteria = text }, false, p .. ":x:1")
                    -- its times too: a class's own name is no resource
                    local ran, raised = pcall(out.Recheck or function() end)
                    if out.Error or not ran or #w.H.errors > errors then
                        errors = #w.H.errors
                        bad[#bad + 1] = class
                            .. " "
                            .. text
                            .. ": "
                            .. tostring(out.Error or raised or w.H.errors[errors]):match("[^\n]*")
                    end
                end
            end
            w.ns.AplVocab.Each(lists, function(e, list, i) -- as Engine.Evaluate does for the priority it reads
                if e.action == "variable" then
                    w.H.Hekili.State:RegisterVariable(e.var_name, p .. ":" .. list .. ":" .. i, list)
                end
            end)
            for kind, form in pairs(FORM) do
                for _, g in ipairs(names.groups(kind)) do
                    for _, item in ipairs(g.items) do
                        local text = form:format(item.key)
                        for field in pairs(item.fields or {}) do
                            text = item.key .. "." .. field
                        end
                        if kind == "scalar" then
                            try(item.key .. ">=1")
                            try("1<=" .. item.key)
                        end
                        if item.choices then
                            for _, c in ipairs(item.choices) do
                                try(text .. "=" .. c.write)
                                local yes = w.H.Hekili:Loadstring("return " .. text .. "==" .. c.write)
                                local held = w.H.Hekili.State.settings[item.key] == c.key -- true on the player's own
                                if not yes or setfenv(yes, w.H.Hekili.State)() ~= held then
                                    bad[#bad + 1] = class .. " " .. text .. "=" .. c.write .. " is never true"
                                end
                            end
                        else
                            try(text)
                        end
                    end
                end
            end
            tried[class] = (tried[class] or 0) + n
        end)
        for _, c in ipairs(G.classes()) do
            assert.is_true(tried[c.class] > 250, c.class .. " " .. tried[c.class])
        end
        assert.are.same({}, bad)
    end)

    it("offers what the registries offer, filed and described as they say", function()
        local withheld, moving, still, capped = {}, 0, 0, 0
        eachPack(function(w, p, _, names)
            local R, spec = w.H.Hekili.Engine.Registry, w.packs[p].spec
            local offered = {}
            for _, kind in ipairs(KINDS) do
                offered[kind] = {}
                for _, g in ipairs(names.groups(kind)) do
                    for _, item in ipairs(g.items) do
                        offered[kind][item.key] = item
                    end
                end
            end
            for key, item in pairs(offered.ability) do
                local a = R.Abilities()[key]
                assert.are.equal(key, a and a.key, p)
                assert.are.equal(rawget(a, "from") ~= 0, item.origin == "class", p .. " " .. key)
                capped = capped + (item.flags and item.flags.excess_cap and 1 or 0)
                local flags = item.flags or {}
                assert.are.equal(
                    (a.funcs and a.funcs.excess_cap or rawget(a, "excess_cap")) ~= nil,
                    flags.excess_cap == true
                )
                assert.are.equal(rawget(a, "healthGate") ~= nil, flags.health_gate ~= nil)
            end
            for key, item in pairs(offered.aura) do
                local id = R.Auras()[key].id
                assert.are.equal(id and id > 0 and id or nil, item.id, p .. " " .. key)
                local shared = R.Specs()[0].auras[key] == R.Auras()[key]
                assert.are.equal(not shared, item.origin == "class", p .. " " .. key)
            end
            for _, e in ipairs(R.Specs()[spec].settings) do
                assert.is_not_nil(names.get("setting", e.name), p)
                if w.ns.SettingsPage.OwnHidden(e.info, { "packs", R.Specs()[spec].key, "core", e.name }) then
                    withheld.setting = true
                    assert.is_nil(offered.setting[e.name], p .. " " .. e.name)
                end
            end
            for key, window in pairs(R.Windows()) do
                if window.unlisted then
                    withheld.window = true
                    assert.is_nil(offered.window[key], p .. " " .. key)
                end
            end
            for _, kind in ipairs({ "scalar", "table" }) do
                for key, item in pairs(offered[kind]) do
                    local words = R.StateWords()[key] or w.Apl.Docs.STATE[key]
                    assert.are.same({ words.doc, words.say, words.label }, { item.doc, item.say, item.label }, p .. key)
                end
            end
            -- and nothing left out: whatever a pack registered with a name to show
            local function listed(kind, key)
                assert.is_not_nil(offered[kind][key], p .. " lists no " .. kind .. " " .. tostring(key))
            end
            local function mine(registry, shared)
                local keys = {}
                for key, thing in pairs(registry) do
                    local id = rawget(thing, "key") == key and shared[key] ~= thing and thing.id
                    if type(id) == "number" and id > 0 and not rawget(thing, "unlisted") then
                        keys[#keys + 1] = key
                    end
                end
                assert.is_true(#keys > 10, p)
                return keys
            end
            for _, key in ipairs(mine(R.Abilities(), R.Specs()[0].abilities)) do
                listed("ability", key)
            end
            for _, key in ipairs(mine(R.Auras(), R.Specs()[0].auras)) do
                listed("aura", key)
            end
            for key in pairs(R.Specs()[spec].talents) do
                listed("talent", key)
            end
            for key in pairs(R.Specs()[spec].resources) do
                listed("resource", key)
            end
            for _, e in ipairs(R.Specs()[spec].settings) do
                if not w.ns.SettingsPage.OwnHidden(e.info, { "packs", R.Specs()[spec].key, "core", e.name }) then
                    listed("setting", e.name)
                end
            end
            for key, window in pairs(R.Windows()) do
                if not window.unlisted then
                    listed("window", key)
                end
            end
            for key in pairs(R.PotionList()) do
                listed("potion", key)
            end
            for _, key in ipairs({
                "cooldowns",
                "minor_cooldowns",
                "defensives",
                "interrupts",
                "potions",
                "custom1",
                "custom2",
            }) do
                listed("toggle", key)
            end
            for _, all in ipairs({ R.StateWords(), w.Apl.Docs.STATE }) do
                for key, words in pairs(all) do
                    if words.label and not words.hidden and not w.ns.GetResourceInfo()[key] then
                        listed(words.fields and "table" or "scalar", key)
                    end
                end
            end
            for list, entries in pairs(w.packs[p].lists) do
                if list ~= "windows" then
                    listed("list", list)
                end
                for _, e in ipairs(entries) do
                    if e.action == "variable" then
                        listed("variable", e.var_name)
                    end
                end
            end
            local moves = R.MovementSpec(spec)
            moving, still = moving + (moves and 1 or 0), still + (moves and 0 or 1)
            assert.are.equal(moves, offered.toggle.movement ~= nil, p)
        end)
        assert.are.same({ setting = true, window = true }, withheld)
        assert.is_true(moving > 0 and still > 0 and capped > 0)
    end)

    it("opens for a spec that is not loaded, and with a talent no spell stands for", function()
        local w = world("WARRIOR")
        local names = w.I.Names(9999, { default = { { action = "variable", var_name = "v" } } })
        assert.is_not_nil(names.get("variable", "v"))
        assert.is_not_nil(names.get("resource", "health"))
        assert.is_not_nil(names.get("ability", "healthstone"))
        assert.are.same({}, names.groups("talent"))
        local spec = w.packs["Arms (wowsims.com)"].spec
        local key, t = next(w.H.Hekili.Engine.Registry.Specs()[spec].talents)
        local id = t[2]
        t[2] = nil
        local ok, got = pcall(w.I.Names, spec, {})
        t[2] = id
        assert.is_true(ok, got)
        assert.are.equal(key, got.get("talent", key).text)
    end)

    it("says what bars a target swap, by the saved lists or the caller's own (TIF-E 6)", function()
        local w = world("WARRIOR")
        local function lists(value)
            return { default = { { action = "variable", var_name = "v", value = value } } }
        end
        local swap = w.I.Names(w.packs["Arms (wowsims.com)"].spec, lists("target.casting")).swap
        local function rend(target)
            return swap({ action = "rend", target_if = target })
        end
        assert.are.same({}, { rend("refreshable&target.health.pct>30&rage>5") })
        assert.are.equal("target.casting", rend("refreshable&target.casting"))
        assert.are.equal("variable.v", rend("variable.v"))
        assert.is_nil(swap({ action = "rend", target_if = "variable.v" }, lists("rage")))
        -- SimC's bare names for the ability's own debuff are no spelling mistake
        local names = w.I.Names(w.packs["Arms (wowsims.com)"].spec, {})
        local text = "refreshable|remains<3&!ticking"
        assert.are.same({}, (w.Apl.Condition.Check(text, nil, names)))
        local say = {}
        for _, row in ipairs(w.Apl.Docs.Describe((w.Apl.Condition.Parse(text)), names)) do
            say[#say + 1] = row.text
        end
        assert.are.equal(
            "Any of these is true: / Own Effect Refreshable is true / All of these are true: / "
                .. "Own Effect Time Left is less than 3 sec / Own Effect Is Up is false",
            table.concat(say, " / ")
        )
        -- nor its other bare names (L2510): what the engine's State answers of the entry's ability; known, not offered
        local offered = {}
        for _, group in ipairs(names.groups("scalar")) do
            for _, item in ipairs(group.items) do
                offered[item.key] = true
            end
        end
        for _, word in ipairs(BARE) do
            local bad = {}
            for _, i in ipairs((w.Apl.Condition.Check(word, { resultType = "value" }, names))) do
                bad[#bad + 1] = i.code
            end
            assert.are.equal("", table.concat(bad, " "), word)
            assert.is_nil(offered[word], word)
            assert.is_string(w.I.Info(w.Apl, names)("kw:" .. word).summary, word)
            assert.are_not.equal(
                "No description for this name yet.",
                w.I.Info(w.Apl, names)("kw:" .. word).summary,
                word
            )
        end
        -- one that does not compile by itself: the engine says so (Scripts:TargetError), before anything that bars a swap
        local S = w.H.Hekili.Scripts
        local real, asked = S.TargetError, nil
        S.TargetError = function(_, entry)
            asked = entry
            return "a message"
        end
        local broken = { action = "rend", criteria = "rage>1", target_if = "target.casting" }
        local got = swap(broken)
        S.TargetError = real
        assert.is_true(got)
        assert.are.equal(broken, asked)
        w = world("PALADIN") -- Exorcism: undead and demons only, and a creature type is not known
        assert.is_false(w.I.Names(9999, {}).swap({ action = "exorcism", target_if = "target.health.pct<=20" }))
    end)

    it("names a custom toggle as the player did", function()
        local w = world("WARRIOR")
        local spec = w.packs["Arms (wowsims.com)"].spec
        local own = w.H.Hekili.DB.profile.specs[spec]
        assert.are.equal("Custom 1", w.I.Names(spec, {}).get("toggle", "custom1").label)
        own.custom1Name = "Burst"
        local got = w.I.Names(spec, {}).get("toggle", "custom1").label
        own.custom1Name = "Custom 1"
        assert.are.equal("Burst", got)
    end)

    it("reads as the client names things: an item is had, a spell known, a choice said by its own label", function()
        local w = world("WARRIOR")
        local names = w.I.Names(w.packs["Arms (wowsims.com)"].spec, {})
        local function say(text)
            return w.Apl.Docs.Describe((w.Apl.Condition.Parse(text)), names)[1].text
        end
        local item
        for _, g in
            ipairs(names.groups("ability", function(i)
                return i.item and i.label:find("{item:", 1, true)
            end))
        do
            item = item or g.items[1]
        end
        assert.are.equal("You have " .. item.label, say("action." .. item.key .. ".known"))
        assert.are.equal("You know {spell:100}", say("action.charge.known"))
        local choices = names.get("setting", "sunder_armor").choices
        assert.are.same({ key = "help", text = "Help", write = "'help'" }, choices[1])
        assert.are.equal(3, #choices)
        local label = names.get("setting", "sunder_armor").label
        for _, c in ipairs(choices) do
            assert.are.equal(label .. " is " .. c.text, say("settings.sunder_armor=" .. c.write))
        end
        assert.are.equal(label .. " is help", say("settings.sunder_armor=help")) -- not the choice: it needs its quotes
        assert.are.equal(label .. " is not Help", say('settings.sunder_armor!="help"'))
        assert.are.equal(label .. " is 'no_such'", say("settings.sunder_armor='no_such'"))
        assert.are.equal("number", names.get("setting", "heroic_strike_rage").type)
        local d = world("DRUID")
        d = d.I.Names(d.packs["Feral (wowsims.com)"].spec, {})
        assert.are.equal("seconds", d.get("setting", "short_fight_length").type)
        assert.are.equal("bool", d.get("setting", "behind").type)
    end)

    it("colours every part of every shipped condition as a known name with a topic", function()
        local pinned
        eachPack(function(w, p, lists, names)
            local pack, info = w.I.CodePack(w.Apl, names), w.I.Info(w.Apl, names)
            w.ns.AplVocab.Each(lists, function(e)
                if e.criteria and e.criteria ~= "" then
                    local text, last = w.Apl.ToText("criteria", e.criteria), 0
                    for _, s in ipairs(pack.tokenize(text)) do
                        assert.is_true(s.from > last and s.to >= s.from and s.to <= #text, p .. " " .. text)
                        last = s.to
                        assert.are_not.equal("unknown", s.kind, p .. " " .. text:sub(s.from, s.to) .. " in " .. text)
                        assert.is_string(pack.colors[s.kind])
                        if s.key then
                            assert.is_string(info(s.key).title, s.key)
                        end
                    end
                end
            end)
            pinned = pinned or { pack = pack, info = info }
        end)
        -- live theme tokens; an unknown word is a warning's colour, as Check says
        assert.are.same({
            namespace = "dim",
            object = "link",
            field = "gold",
            keyword = "gold",
            number = "good",
            string = "good",
            operator = "text",
            bracket = "dim",
            unknown = "advanced",
        }, pinned.pack.colors)
        for kind, token in pairs(pinned.pack.colors) do
            assert.is_table(world("DRUID").ns.UIKit.Theme.color[token], kind)
        end
        local quoted = pinned.pack.tokenize("settings.nobody='help'&rage>30")
        assert.are.same({ from = 17, to = 22, kind = "string", key = "obj:settings.nobody" }, quoted[4]) -- of its setting
        assert.is_nil(pinned.pack.tokenize("'help'=1")[1].key)
        assert.are.same({ from = 29, to = 30, kind = "number" }, quoted[8])
        local spans = pinned.pack.tokenize("!buff.nobody.up&(rage>30")
        assert.are.same({ from = 7, to = 12, kind = "unknown", key = "obj:buff.nobody.up" }, spans[3])
        assert.are.equal("field", spans[4].kind) -- only the part nobody knows is marked
        assert.are.same({ from = 2, to = 5, kind = "namespace", key = "ns:buff.nobody.up" }, spans[2])
        assert.are.same({ from = 1, to = 1, kind = "operator", key = "op:!" }, spans[1])
        assert.are.equal("nothing", pinned.info("kw:nothing").title)
        assert.are.equal("No description for this name yet.", pinned.info("kw:nothing").summary)
    end)

    it("counts the entries that use a thing, and says it in its info", function()
        local w = world("WARRIOR")
        local names = w.I.Names(w.packs["Arms (wowsims.com)"].spec, {
            default = {
                { action = "charge", criteria = "cooldown.charge.up&cooldown.charge.remains<2" },
                { action = "variable", var_name = "v", value = "3" },
                { action = "wait", sec = "variable.v" },
                { action = "charge", criteria = "rage>30&rage.max>50&execute_phase" },
                { action = "wait", sec = "energy_none+rage" },
            },
        })
        assert.are.equal(2, names.get("ability", "charge").used)
        assert.are.equal(2, names.get("resource", "rage").used)
        assert.are.equal(1, names.get("scalar", "execute_phase").used)
        assert.are.equal(1, names.get("variable", "v").used)
        assert.are.equal("Set in the action list default, entry 2.", names.get("variable", "v").doc)
        local info = w.I.Info(w.Apl, names)
        assert.are.equal("Used in 2 |4entry:entries;.", info("obj:cooldown.charge.up").footer)
        assert.are.equal("Set in the action list default, entry 2.", info("obj:variable.v").summary)
        assert.are.equal("Not used yet.", info("obj:cooldown.hamstring.up").footer)
    end)

    it("the target's health says how to write the limit of the class's own ability (TIF-E 6)", function()
        for class, spell in pairs({ WARRIOR = "{spell:5308}", PALADIN = "{spell:24275}", DRUID = false }) do
            local w = world(class)
            for p, pack in pairs(w.packs) do
                local info = w.I.Info(w.Apl, w.I.Names(pack.spec, pack.lists))
                local hint = spell
                        and "For " .. spell .. ", write target.health.pct<=20, not <20: when it becomes usable, Hekili can read exactly 20."
                    or nil
                for _, name in ipairs({ "target.health.pct", "target.health_percent" }) do
                    assert.are.equal(hint, info("field:" .. name).details, p)
                    assert.are.equal(hint, info("kw:" .. name).details, p)
                end
                assert.is_nil(info("field:pet.health_pct").details)
                assert.is_nil(info("ns:target.health.pct").details)
                assert.is_nil(info("field:target.time_to_die").details)
            end
        end
    end)

    -- the icons after one update that the frame budget pauses at its `at`-th chance (nil: never), `read` run in
    -- that pause; and how many chances it had
    local function icons(w, at, read)
        local Hk, f, chances = w.H.Hekili, w.ns.EngineFrame, 0
        local yield = Hk.Yield
        Hk.Yield = function()
            chances = chances + 1
            if chances == at then
                coroutine.yield()
            end
        end
        f.refreshTimer = 10
        f.__scripts.OnUpdate(f, 0.01)
        if at then
            assert.is_true(f:IsThreadActive(), "no pause at " .. at)
            read()
            f.__scripts.OnUpdate(f, 0.01)
        end
        Hk.Yield = yield
        assert.is_falsy(f:IsThreadActive())
        local out, primary = {}, Hk.Engine.Output.Primary
        for i = 1, primary.count do
            out[i] = tostring(primary.recs[i].actionName)
        end
        return table.concat(out, " "), chances
    end

    for _, class in ipairs({ "WARRIOR", "DRUID" }) do
        it("changes no icon when it reads while an update is paused (" .. class .. ")", function()
            local w = world(class)
            local H, Engine = w.H, w.H.Hekili.Engine
            H.ctl.inRange.target, H.ctl.level.target = true, 60
            H.Fire("PLAYER_TARGET_CHANGED")
            icons(w)
            local want, chances = icons(w)
            assert.is_truthy(want:find("%l+ %l+"), want)
            assert.is_true(chances > 20, chances)
            assert.are.equal(want, (icons(w)))
            local pack = Engine.Output.status.packName
            -- an entry's condition with a value to show, read once before the pauses
            local entry, text, now, value = w.packs[pack].lists.default[1], nil, nil, nil
            for i = 1, #w.packs[pack].lists.default do
                for key, v in pairs(Engine.Evaluate(pack, "default", i, nil, {})) do
                    if not text and type(v) == "number" and v > 0 and key:find("^[%l_]+%.[%l_%.]+$") then
                        text, now = key, w.I.Evaluate(pack, "default", i)
                        value = now({ text })[text]
                        text = value and text
                    end
                end
            end
            assert.is_number(value)
            local wrong = { adapter = 0, editor = 0, value = 0 }
            for at = 1, chances do
                if
                    want
                    ~= icons(w, at, function()
                        if now({ text })[text] ~= value then -- the last one stays
                            wrong.value = wrong.value + 1
                        end
                    end)
                then
                    wrong.adapter = wrong.adapter + 1
                end
                -- as the old editor's Conditions box reads for its tooltip (Options.lua, MultilineEditor.lua)
                if
                    want
                    ~= icons(w, at, function()
                        Engine.Evaluate(pack, "default", 1, nil, {})
                        H.Hekili.Scripts:CheckScript(pack .. ":default:1", entry.action)
                    end)
                then
                    wrong.editor = wrong.editor + 1
                end
            end
            assert.are.same({ adapter = 0, editor = 0, value = 0 }, wrong, "of " .. chances .. " pauses")
        end)
    end

    it("shows no value and no yes or no in the old editor's tooltip while an update is paused", function()
        local w = world("WARRIOR")
        local Hk, Tooltip = w.H.Hekili, w.ns.Tooltip
        icons(w)
        local pack = Hk.Engine.Output.status.packName
        -- an entry with something in each box that shows its values
        local boxes = { "criteria", "value", "value_else", "label_if", "icon_if", "strict_if" }
        local entry, saved = w.packs[pack].lists.default[1], {}
        for _, key in ipairs(boxes) do
            saved[key], entry[key] = entry[key] or false, "health.pct>50"
        end
        Hk:LoadScript(pack, "default", 1)
        Hk:EmbedPackOptions()
        Hk:SetPackOption({ "packs", pack, "listName" }, "default")
        Hk:SetPackOption({ "packs", pack, "actionID" }, "0001")
        local function path(group, key) -- to the option `key` under `group`
            for k, o in pairs(group.args or {}) do
                if k == key and o.dialogControl == "HekiliCustomEditor" then
                    return { k }, o
                end
                local at, found = path(o, key)
                if at then
                    table.insert(at, 1, k)
                    return at, found
                end
            end
        end
        local lines
        Tooltip.AddLine = function(_, text)
            lines[#lines + 1] = tostring(text)
        end
        Tooltip.AddDoubleLine = function(_, left, right)
            lines.values[#lines.values + 1] = left .. "=" .. tostring(right)
        end
        local env = w.H.env
        env.HekiliCustomEditor1ScrollFrameScrollBar = env.CreateFrame("Slider") -- its template's, in the client
        local colouring = w.ns.lib.Format
        w.ns.lib.Format = nil -- it needs a real text box
        local box = env.LibStub("AceGUI-3.0"):Create("HekiliCustomEditor")
        w.ns.lib.Format = colouring
        local function hover(key)
            local at, option = path(Hk.Options.args.packs.plugins.packages[pack], key)
            table.insert(assert(at, key), 1, pack)
            table.insert(at, 1, "packs")
            for k, v in pairs({ option = option, options = Hk.Options, path = at, appName = "Hekili" }) do
                box:SetUserData(k, v)
            end
            lines = { values = {} }
            box.editBox.__scripts.OnEnter(box.editBox)
            box.editBox.__scripts.OnLeave(box.editBox)
            return lines
        end
        local rest, paused, texts = {}, {}, 0
        for _, key in ipairs(boxes) do
            rest[key] = #hover(key).values
            icons(w, 30, function()
                local got = hover(key)
                paused[key], texts = #got.values, texts + #got
            end)
        end
        Tooltip.AddLine, Tooltip.AddDoubleLine = nil, nil
        for key, value in pairs(saved) do
            entry[key] = value or nil
        end
        Hk:LoadScript(pack, "default", 1)
        local two, none = {}, {} -- at rest: the yes or no, and the value of health.pct
        for _, key in ipairs(boxes) do
            two[key], none[key] = 2, 0
        end
        assert.are.same(two, rest)
        assert.are.same(none, paused)
        assert.is_true(texts >= #boxes) -- its help stays
        assert.are.same({}, w.H.errors)
    end)

    -- class `class` with its running priority: one update tells the engine which
    local function running(class)
        local w = world(class)
        icons(w)
        return w, w.H.Hekili.Engine.Output.status.packName
    end

    describe("the values now", function()
        it("answers for the running priority only: another one's settings are not the ones in use", function()
            local w, own = running("ROGUE")
            local R, tried = w.H.Hekili.Engine.Registry, 0
            for p, pack in pairs(w.packs) do
                for _, e in ipairs(R.Specs()[pack.spec].settings) do
                    local text = "settings." .. e.name
                    for list, entries in pairs(pack.lists) do
                        for i, entry in ipairs(entries) do
                            if entry.criteria and entry.criteria:find(text .. "$") then
                                tried = tried + 1
                                local v = w.I.Evaluate(p, list, i)({ text })
                                assert.are.equal(p == own, v[text] ~= nil, p .. " " .. list .. ":" .. i)
                            end
                        end
                    end
                end
            end
            assert.is_true(tried > 1)
        end)

        it("answers what the saved entry holds, against a number too, and nothing else", function()
            local _, own = running("DRUID")
            local f = entryWith("health.pct<=settings.", own)
            local read = f.w.I.Evaluate(f.pack, f.list, f.index)
            local v = read({
                "health.pct",
                "health.pct<=50",
                "!(health.pct<=50)",
                "health.pct>=50",
                "health.known",
                "!health.known",
                "health.pct<=settings.x",
                "energy.max>3",
                "a|b",
                "health.pct<=",
            })
            assert.are.same({
                ["health.pct"] = 100,
                ["health.pct<=50"] = false,
                ["!(health.pct<=50)"] = true,
                ["health.pct>=50"] = true,
                ["health.known"] = v["health.known"],
                ["!health.known"] = not v["health.known"],
            }, v)
            assert.are.equal(v, read({}))
            assert.are.same({}, v)
            assert.are.same({}, f.w.I.Evaluate(f.pack, f.list, 999)({ "health.pct" }))
        end)

        it("reads a resource alone as its amount", function()
            local w, p = running("WARRIOR")
            local real = w.H.Hekili.Engine.Evaluate
            local asked
            w.H.Hekili.Engine.Evaluate = function(_, _, _, mod, results)
                asked, results["rage.current"], results["prev[1].charge"], results["mana.current"] = mod, 40, true, 0
            end
            local v = w.I.Evaluate(p, "default", 1, "value")({ "rage>30", "rage", "prev.1.charge", "!rage", "!mana" })
            w.H.Hekili.Engine.Evaluate = real
            local want =
                { ["rage>30"] = true, rage = 40, ["prev.1.charge"] = true, ["!rage"] = false, ["!mana"] = true }
            assert.are.same(want, v)
            assert.are.equal("value", asked)
        end)

        it("reads a calculation with a number as its result", function()
            local w, p = running("WARRIOR")
            local real, hidden = w.H.Hekili.Engine.Evaluate, SECRET
            w.H.Hekili.Engine.Evaluate = function(_, _, _, _, results)
                results.active_enemies, results["rage.current"], results.moving, results.time = 3, 40, true, hidden
            end
            local texts = {
                "active_enemies-2",
                "active_enemies+2",
                "active_enemies*2",
                "active_enemies/2",
                "active_enemies%2",
                "active_enemies<?5",
                "active_enemies>?2",
                "rage-50",
                "!(active_enemies-3)",
                "active_enemies/0", -- raises in the client
                "active_enemies%0",
                "moving+1", -- a yes/no
                "time-2", -- hidden
                "active_enemies-rage",
                "active_enemies^2", -- a yes/no of two yes/no, no calculation
            }
            local v = w.I.Evaluate(p, "default", 1)(texts)
            w.H.Hekili.Engine.Evaluate = real
            assert.are.same({
                ["active_enemies-2"] = 1,
                ["active_enemies+2"] = 5,
                ["active_enemies*2"] = 6,
                ["active_enemies/2"] = 1.5,
                ["active_enemies%2"] = 1,
                ["active_enemies<?5"] = 5,
                ["active_enemies>?2"] = 2,
                ["rage-50"] = -10,
                ["!(active_enemies-3)"] = true,
            }, v)
        end)

        -- the running priority's first entry with `criteria`; its own comes back after `fn( read )`
        local function reading(w, p, criteria, fn)
            local entry = w.packs[p].lists.default[1]
            local own = entry.criteria
            entry.criteria = criteria
            w.H.Hekili:LoadScript(p, "default", 1)
            local ok, err = pcall(fn, w.I.Evaluate(p, "default", 1))
            entry.criteria = own
            w.H.Hekili:LoadScript(p, "default", 1)
            assert(ok, err)
        end

        it("warns of a number out of range now, and lets a calculation in a condition pass or not", function()
            local w, p = running("WARRIOR")
            reading(w, p, "active_enemies-2", function(read)
                local v = read({ "active_enemies", "active_enemies-2" })
                assert.is_number(v.active_enemies)
                assert.are.equal(v.active_enemies - 2, v["active_enemies-2"])
                local m = w.ns.AplEditor.ConditionModel.New({
                    title = "T",
                    text = "active_enemies-2",
                    restrict = { resultType = "integer", min = 50 },
                    contract = w.Apl,
                    names = w.I.Names(w.packs[p].spec, w.packs[p].lists),
                    strings = w.I.Strings(),
                    pack = {},
                    evaluate = read,
                    onAccept = function() end,
                    onCancel = function() end,
                })
                assert.are.equal(0, m.warnings)
                assert.is_true(m:Evaluate())
                assert.are.same({ "range_now", true }, { m.issues[1].code, m.accept })
            end)
        end)

        -- fn() while every enemy lives `ttd` seconds more (3600: nobody knows)
        local function living(w, ttd, fn)
            local Hk = w.H.Hekili
            local one, pct, all = Hk.GetTTD, Hk.GetTimeToPct, Hk.GetGreatestTTD
            local function answer()
                return ttd
            end
            Hk.GetTTD, Hk.GetTimeToPct, Hk.GetGreatestTTD = answer, answer, answer
            local ok, err = pcall(fn)
            Hk.GetTTD, Hk.GetTimeToPct, Hk.GetGreatestTTD = one, pct, all
            assert(ok, err)
        end

        it("has no time to die and no fight's rest while nobody knows it", function()
            local w, p = running("WARRIOR")
            local exists = w.H.ctl.exists
            local was = exists.target
            exists.target = true
            w.H.Fire("PLAYER_TARGET_CHANGED")
            local target = {
                "target.time_to_die",
                "target.time_to_die>10",
                "target.time_to_die-10",
                "target.real_ttd",
                "target.time_to_pct_20",
            }
            local fight = { "fight_remains", "fight_remains<60" }
            local both = { "target.distance", "target.ttd_known", "fight_remains_known" }
            local texts = {}
            for _, list in ipairs({ target, fight, both }) do
                for _, text in ipairs(list) do
                    texts[#texts + 1] = text
                end
            end
            local criteria = "target.time_to_die>10&target.real_ttd>1&target.time_to_pct_20>1&fight_remains<60&target.distance>1"
                .. "&target.ttd_known&fight_remains_known"
            reading(w, p, criteria, function(read)
                living(w, 25, function()
                    local v = read(texts)
                    assert.are.same({ true, true }, { v["target.ttd_known"], v.fight_remains_known })
                    for _, text in ipairs(texts) do
                        assert.is_not_nil(v[text], text)
                    end
                end)
                living(w, 3600, function()
                    local v = read(texts)
                    assert.are.same({
                        ["target.distance"] = v["target.distance"],
                        ["target.ttd_known"] = false,
                        fight_remains_known = false,
                    }, v)
                    assert.is_number(v["target.distance"])
                end)
                -- less what a cast under way takes
                local real = w.H.Hekili.Engine.Evaluate
                w.H.Hekili.Engine.Evaluate = function(_, _, _, _, results)
                    results.fight_remains, results["target.time_to_pct_20"] = 3590.5, 3590.5
                    return results
                end
                local v = read({ "fight_remains", "fight_remains>10", "target.time_to_pct_20" })
                w.H.Hekili.Engine.Evaluate = real
                assert.are.same({}, v)
            end)
            exists.target = was
            w.H.Fire("PLAYER_TARGET_CHANGED")
        end)

        it("has nothing of a target that is not there, nor what was read while an update is paused", function()
            local w, p = running("WARRIOR")
            local exists = w.H.ctl.exists
            w.H.ctl.level.target = 60
            local texts = {
                "target.exists",
                "target.time_to_die",
                "target.time_to_die>10",
                "target.time_to_die-10",
                "target.distance",
                "target.health.pct",
                "target.level",
                "target.within5",
                "!target.within5",
                "active_enemies",
            }
            local criteria = "target.exists&target.time_to_die>10&target.distance>1&target.health.pct>1"
                .. "&target.level>1&target.within5&active_enemies>1"
            local was = exists.target
            reading(w, p, criteria, function(read)
                exists.target = true
                w.H.Fire("PLAYER_TARGET_CHANGED")
                local v
                living(w, 25, function()
                    v = read(texts)
                end)
                assert.is_true(v["target.exists"])
                for _, text in ipairs(texts) do
                    assert.is_not_nil(v[text], text)
                end
                exists.target = nil
                w.H.Fire("PLAYER_TARGET_CHANGED")
                v = read(texts)
                assert.are.same({ ["target.exists"] = false, active_enemies = v.active_enemies }, v)
                assert.is_number(v.active_enemies)
                -- a paused update reads nothing: the values stay those without a target, though there is one again
                icons(w, 5, function()
                    exists.target = true
                    v = read(texts)
                    assert.is_nil(v["target.time_to_die"])
                    assert.is_false(v["target.exists"])
                end)
                -- a target the game hides counts as none, and is not compared
                exists.target = SECRET
                local real = w.H.Hekili.Engine.Evaluate
                w.H.Hekili.Engine.Evaluate = function(_, _, _, _, results)
                    results["target.time_to_die"] = 20
                    return results
                end
                v = read({ "target.time_to_die" })
                w.H.Hekili.Engine.Evaluate = real
                assert.are.same({}, v)
            end)
            exists.target = was
            w.H.Fire("PLAYER_TARGET_CHANGED")
        end)

        it("answers nothing while the player fights, and leaves the engine alone", function()
            local w, p = running("WARRIOR")
            local Facade, Engine = w.ns.Facade, w.H.Hekili.Engine
            local real, evaluate, ran = Facade.InCombatLockdown, Engine.Evaluate, 0
            Engine.Evaluate = function()
                ran = ran + 1
            end
            Facade.InCombatLockdown = function()
                return true
            end
            local v = w.I.Evaluate(p, "default", 1)({ "rage" })
            Facade.InCombatLockdown, Engine.Evaluate = real, evaluate
            assert.are.same({}, v)
            assert.are.equal(0, ran)
        end)

        it("makes no table and no text once warm, and never touches a hidden value", function()
            local w, p = running("WARRIOR")
            local real, hidden = w.H.Hekili.Engine.Evaluate, SECRET
            w.H.Hekili.Engine.Evaluate = function(_, _, _, _, results)
                results["rage.current"], results["buff.a.up"], results["buff.b.up"] = 40, true, hidden
                results["energy"], results["energy.current"] = nil, hidden
            end
            local texts = { "rage>30", "!buff.a.up", "buff.b.up", "!buff.b.up", "buff.b.up>2", "energy>3" }
            local read = w.I.Evaluate(p, "default", 1)
            assert.are.same({ ["rage>30"] = true, ["!buff.a.up"] = false }, read(texts))
            local Facade = w.ns.Facade
            local plain = Facade.issecretvalue
            Facade.issecretvalue = function(v)
                return v == 40 or plain(v)
            end
            local v = read({ "rage", "rage>30", "!rage", "!buff.a.up" })
            Facade.issecretvalue = plain
            assert.are.same({ ["!buff.a.up"] = false }, v)
            collectgarbage()
            collectgarbage("stop")
            local before = collectgarbage("count")
            for _ = 1, 1000 do
                read(texts)
            end
            local grown = collectgarbage("count") - before
            collectgarbage("restart")
            w.H.Hekili.Engine.Evaluate = real
            assert.is_true(grown < 1, grown .. " KB")
        end)
    end)

    it("keeps a dialog read-only while the player fights, until it closes", function()
        local w, got = world("DRUID"), {}
        local function dialog(status)
            return {
                status = status,
                SetReadOnly = function(_, on, why)
                    got[#got + 1] = tostring(on) .. " " .. tostring(why)
                end,
            }
        end
        local dlg = dialog("open")
        w.I.Watch(dlg)
        w.I.Watch(dialog("closed"))
        assert.are.same({}, got)
        w.H.Fire("PLAYER_REGEN_DISABLED")
        w.H.Fire("PLAYER_REGEN_ENABLED")
        dlg.status = "cancelled"
        w.H.Fire("PLAYER_REGEN_DISABLED")
        assert.are.same({ "true Read-only in combat.", "false nil" }, got)
    end)

    it("opens a dialog read-only in a fight", function()
        local w, got = world("DRUID"), nil
        local real = w.ns.Facade.InCombatLockdown
        w.ns.Facade.InCombatLockdown = function()
            return true
        end
        w.I.Watch({
            status = "open",
            SetReadOnly = function(self, on)
                got, self.status = on, "closed"
            end,
        })
        w.ns.Facade.InCombatLockdown = real
        assert.is_true(got)
    end)

    it("has every word the editors ask for", function()
        local w = world("DRUID")
        local strings, editor = w.I.Strings(), w.ns.AplEditor
        assert.are.equal("(" .. strings.implied_group .. ")", w.Apl.Docs.GROUP.implied) -- the group's tag and the summary
        for key, s in pairs(strings) do
            assert.is_true(type(s) == "string" and s ~= "", key)
        end
        for _, key in ipairs(editor and editor.STRINGS or {}) do
            assert.is_string(strings[key], key)
        end
    end)
end)
