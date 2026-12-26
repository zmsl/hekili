-- tests/Forever/apl_vocab_spec.lua (L2409 lane A1, code design 3.3): the vocabulary alone (src/Hekili/Options/AplVocab.lua,
-- pure) on a small fixture: the lookup, the groups and their order, another word for a thing, what is known but not
-- offered, two things of one name, a caller's own rows, and what a priority's lists name.
local function body(vm)
    local ns = {}
    local chunk = assert(loadfile("src/Hekili/Options/AplVocab.lua"))
    setfenv(chunk, { pairs = pairs, ipairs = ipairs, type = type, math = math, table = table })
    chunk("Hekili", ns)
    local V = ns.AplVocab
    local ROWS = {
        { key = "zap", label = "{spell:1}", name = "Alpha", origin = "class" },
        { key = "bolt", label = "{spell:2}", name = "beta", origin = "class" },
        { key = "gem", label = "{item:3}", name = "Gem", origin = "general", category = "Items" },
        { key = "totem", label = "{spell:4}", name = "Totem", origin = "class", category = "Totems" },
        { key = "roar", label = "{spell:5}", name = "Roar", origin = "racial" },
        { key = "zap_high", label = "{spell:1}", name = "Alpha", origin = "class" },
        { key = "core_only", hidden = true },
        { key = "zap", label = "a second zap" },
    }
    local function names(extra)
        return V.Names(
            V.Build({
                ability = ROWS,
                list = { { key = "aoe" } },
                scalar = {
                    { key = "enemies" },
                    { key = "oh_speed", category = "Weapon Swings" },
                    { key = "swing", category = "Weapon Swings" },
                    { key = "pet", category = "\195\137lan" },
                },
                table = {
                    { key = "threat", label = "Threat", category = "Threat" },
                    { key = "mh_speed", category = "Weapon Swings" },
                },
                alias = { ability = { zap_copy = "zap", lost = "gone" } },
                origins = { class = "Class", racial = "Racial", general = "General" },
            }),
            extra
        )
    end
    local function shape(groups)
        local out = {}
        for _, g in ipairs(groups) do
            local keys = {}
            for _, i in ipairs(g.items) do
                keys[#keys + 1] = i.key
            end
            out[#out + 1] = tostring(g.label) .. ": " .. table.concat(keys, " ")
        end
        return out
    end

    it("groups by category, else by origin, in that order, by shown name inside" .. vm, function()
        assert.are.same({
            "Class: zap zap_high bolt",
            "Racial: roar",
            "Items: gem",
            "Totems: totem",
        }, shape(names().groups("ability")))
        assert.are.same({ "nil: aoe" }, shape(names().groups("list")))
        assert.are.same({}, names().groups("aura"))
        assert.are.same(
            { "Items: gem" },
            shape(names().groups("ability", function(i)
                return i.key == "gem"
            end))
        )
    end)

    it("several kinds and the caller's own are one list: each heading once, General for the rest" .. vm, function()
        local own = { { key = "time" }, { key = "moving" } }
        assert.are.same({
            "General: time moving enemies threat",
            "Weapon Swings: oh_speed swing mh_speed",
            "\195\137lan: pet", -- the fold here is the plain one
        }, shape(names().groups({ "scalar", "table" }, nil, own)))
        -- no other heading: none for these either
        assert.are.same(
            { "nil: time moving threat" },
            shape(names().groups({ "list", "table" }, function(i)
                return i.key == "threat"
            end, own))
        )
    end)

    it("the headings stand by their shown name, as `shown` gives it" .. vm, function()
        local rows = {
            { key = "a", category = "{spell:1}" },
            { key = "b", category = "Sport" },
            { key = "c", category = "\195\137lan" },
            { key = "d", category = "Fin" },
        }
        local shown = { ["{spell:1}"] = "ours", Sport = "sport", ["\195\137lan"] = "elan", Fin = "fin" }
        local vocab = V.Build({ scalar = rows }, nil, function(label)
            return shown[label]
        end)
        assert.are.same(
            { "\195\137lan: c", "Fin: d", "{spell:1}: a", "Sport: b" },
            shape(V.Names(vocab).groups("scalar"))
        )
    end)

    it("an origin nobody knows is a general one" .. vm, function()
        local rows = { { key = "a", origin = "class" }, { key = "b", origin = "moon" } }
        assert.are.same({ "Class: a", "General: b" }, shape(names({ ability = rows }).groups("ability")))
        assert.are.same({ "nil: b" }, shape(names({ ability = { rows[2] } }).groups("ability")))
    end)

    it(
        "a category's one item of its name is a general one, also where its word stands beside the name" .. vm,
        function()
            local rows = {
                { key = "a", label = "Threat", category = "Threat" },
                { key = "b", label = "Threat", category = "Pets" },
            }
            assert.are.equal("Threat (a)", names({ table = rows }).get("table", "a").text)
            assert.are.same({ "General: a", "Pets: b" }, shape(names({ table = rows }).groups("table")))
        end
    )

    it("finds a thing by its word and by another word, and one it does not offer" .. vm, function()
        local n = names()
        assert.are.equal("{spell:2}", n.get("ability", "bolt").text)
        assert.are.equal("ability", n.get("ability", "bolt").kind)
        assert.are.equal(n.get("ability", "zap"), n.get("ability", "zap_copy"))
        assert.are.equal("core_only", n.get("ability", "core_only").text)
        assert.is_nil(n.get("ability", "core_only").label)
        assert.are.equal("aoe", n.get("list", "aoe").text)
        for _, k in ipairs({ "gone", "lost", "Alpha" }) do
            assert.is_nil(n.get("ability", k))
        end
        assert.is_nil(n.get("aura", "zap"))
    end)

    it("shows the word beside two things of one name; the label stays the name" .. vm, function()
        assert.are.equal("{spell:1} (zap)", names().get("ability", "zap").text)
        assert.are.equal("{spell:1} (zap_high)", names().get("ability", "zap_high").text)
        assert.are.equal("{spell:1}", names().get("ability", "zap").label)
        assert.are.equal("{spell:1}", ROWS[1].label)
        assert.is_nil(ROWS[1].text) -- the rows are the caller's
    end)

    it("shows the word beside two rows of one item the client has not loaded" .. vm, function()
        local n = names({
            ability = {
                { key = "aid_strong", label = "{item:7}", name = "aid_strong" },
                { key = "aid", label = "{item:7}", name = "aid" },
                { key = "gem", label = "{item:3}", name = "Gem" },
            },
        })
        assert.are.equal("{item:7} (aid_strong)", n.get("ability", "aid_strong").text)
        assert.are.equal("{item:7} (aid)", n.get("ability", "aid").text)
        assert.are.equal("{item:3}", n.get("ability", "gem").text)
    end)

    it("takes a caller's own rows in place of its kind, for that lookup only" .. vm, function()
        local n = names({ list = { { key = "new" }, { key = "Big" } } })
        assert.are.same({ "nil: Big new" }, shape(n.groups("list")))
        assert.is_nil(n.get("list", "aoe"))
        assert.are.equal("zap", n.get("ability", "zap").key)
        assert.is_not_nil(names().get("list", "aoe"))
    end)

    it("reads what a priority's lists name" .. vm, function()
        local own = V.Own({
            default = {
                { action = "variable", var_name = "b" },
                { action = "variable", var_name = "a" },
                { action = "variable", var_name = "b" },
                { action = "variable" },
                { action = "strict_sequence", window_name = "s", steps = { { action = "variable", var_name = "in" } } },
            },
            aoe = { { action = "open_window", window_name = "x" }, {} },
            windows = { { action = "window", window_name = "w" } },
        }, function(list, place)
            return list .. " " .. place
        end)
        assert.are.same({
            list = { { key = "aoe" }, { key = "default" }, { key = "windows", hidden = true } },
            variable = {
                { key = "b", doc = "default 1" },
                { key = "a", doc = "default 2" },
                { key = "in", doc = "default 5" },
            },
            window = { { key = "s" }, { key = "w" } },
        }, own)
        assert.are.same({ list = {}, variable = {}, window = {} }, V.Own(nil))
    end)
end

describe("the editors' vocabulary", function()
    body("")
end)
describe("the editors' vocabulary on PUC #puc", function()
    body(" (PUC)")
end)
