-- tests/Forever/apl_list_names_spec.lua (1.3.0 lane LIST-WIDTH, owner 12-25: "Percent" stood twice in one list): no list of the APL
-- editors has two entries that read the same: every category, name, property, operator, choice and entry type, over every shipped
-- priority of every class, in the six languages. Several names the contract has one row of words for are one entry: the name the
-- condition's text has, else the first documented; each stays right in a text.
local G = require("Forever.helpers.apl_golden")
local headless = require("Game.harness.headless")

local LOCALES = { "enUS", "deDE", "esES", "frFR", "itIT", "zhCN" }
local function noop() end

local function world(class, locale)
    local new = headless.new
    headless.new = function(o)
        o.locale = locale
        return new(o)
    end
    local ok, H = pcall(G.boot, class)
    headless.new = new
    return assert(ok and H, H)
end

local function model(H, names, text)
    local ns = H.ns
    return ns.AplEditor.ConditionModel.New({
        title = "T",
        text = text,
        contract = ns.Apl,
        names = names,
        strings = ns.AplInput.Strings(),
        pack = ns.AplInput.CodePack(ns.Apl, names),
        onAccept = noop,
        onCancel = noop,
    })
end

-- the model with one check on `category` and the name `key`, and the check's id
local function on(H, names, category, key)
    local m = model(H, names, "moving")
    local id = m:Rows()[1].kind == "group" and m:Rows()[2].id or m:Rows()[1].id
    m:SetCategory(id, category)
    if key then
        m:SetName(id, key)
    end
    return m, id
end

local function keys(list)
    local out = {}
    for _, o in ipairs(list) do
        out[o.key] = o.text
    end
    return out
end

describe("the lists of the APL editors", function()
    it("a property with several names is one entry: the text's own name, else the first documented", function()
        local H = world("ROGUE")
        local pack = H.Hekili.DB.profile.packs[H.PACK]
        local names = H.ns.AplInput.Names(pack.spec, pack.lists)
        for _, case in ipairs({
            { "energy.lo>=40", "pct", "percent" },
            { "energy.pct>=40", "pct", "percent" },
            { "energy.percent>=40", "percent", "pct" },
            { "target.time_to_die>4", "time_to_die", "real_ttd", "true_ttd" },
            { "target.true_ttd>4", "true_ttd", "real_ttd", "time_to_die" },
            { "target.time_to_die>4", "health.pct", "health.percent", "health_pct", "health_percent" },
            { "buff.stealth.up", "stack", "stacks", "react", "count" },
            { "cooldown.vanish.remains>1", "ready", "up" },
            { "cooldown.vanish.remains>1", "recharge_time", "recharge" },
            { "cooldown.vanish.remains>1", "max_charges", "charges_max" },
            { "pet.alive", "up", "active", "exists" },
            { "gcd.remains>1", "max", "duration" },
            { "stealthed.all", "all", "rogue" },
            { "stealthed.all", "all_remains", "remains", "rogue_remains" },
            { "stealthed.remains>1", "remains", "all_remains", "rogue_remains" },
        }) do
            local m = model(H, names, case[1])
            local rows = m:Rows()
            local id = rows[#rows].id
            local offered = keys(m:Properties(id))
            assert.is_string(offered[case[2]], case[1] .. " " .. case[2])
            for i = 3, #case do
                assert.is_nil(offered[case[i]], case[1] .. " " .. case[i])
                -- it stays right in a text, and is then the one offered
                m:SetProperty(id, case[i])
                assert.are.same({}, m.issues, m.text)
                assert.is_truthy(m.text:find(case[i], 1, true))
                assert.are.equal(offered[case[2]], keys(m:Properties(id))[case[i]])
                m = model(H, names, case[1])
                assert.are.equal(case[1], m.text)
            end
        end
    end)

    it("no two entries of a list read the same, in any class and language", function()
        local twice, seen, heads = {}, 0, {}
        for _, locale in ipairs(LOCALES) do
            for _, c in ipairs(G.classes()) do
                local H = world(c.class, locale)
                local ORIGINS = {}
                for _, label in pairs(H.ns.AplInput.Context(H.Hekili.DB.profile.packs[c.packs[1]].spec).origins) do
                    ORIGINS[label] = true
                end
                local function look(where, list)
                    local had = {}
                    for _, o in ipairs(list) do
                        local text = H.Hekili:ResolveTokens(o.text, "plain")
                        if had[text] then
                            twice[#twice + 1] = ("%s %s, %s: %s = %s, %s"):format(
                                locale,
                                c.class,
                                where,
                                text,
                                tostring(had[text]),
                                tostring(o.key)
                            )
                        end
                        had[text] = o.key
                        seen = seen + 1
                    end
                end
                local Docs = H.ns.Apl.Docs
                for what, rows in pairs({ types = Docs.TYPE, options = Docs.KEY }) do
                    local list = {}
                    for key, d in pairs(rows) do
                        list[#list + 1] = { key = key, text = d.label }
                    end
                    look(what, list)
                end
                for _, p in ipairs(c.packs) do
                    local pack = H.Hekili.DB.profile.packs[p]
                    local names = H.ns.AplInput.Names(pack.spec, pack.lists)
                    local m = model(H, names, "moving")
                    look("categories", m:Categories())
                    look("operators", m:Operators())
                    local function all(groups, where)
                        local list, had, order = {}, {}, {}
                        for _, g in ipairs(groups) do
                            local head = g.label and H.Hekili:ResolveTokens(g.label, "plain")
                            local one = #g.items == 1 and H.Hekili:ResolveTokens(g.items[1].text, "plain")
                            if g.sub or groups[2] and not head or had[head or 1] or head and one == head then
                                heads[#heads + 1] = ("%s %s, %s: %s"):format(locale, c.class, where, tostring(head))
                            end
                            had[head or 1] = true
                            order[#order + 1] = head and not ORIGINS[g.label] and { label = head } or nil
                            for _, item in ipairs(g.items) do
                                list[#list + 1] = item
                            end
                        end
                        for i, g in ipairs(H.ns.UIKit.SortGroups(order, { groupSort = "label" })) do -- as entries are sorted
                            if g.label ~= order[i].label then
                                heads[#heads + 1] = ("%s %s, %s: %s out of order"):format(
                                    locale,
                                    c.class,
                                    where,
                                    order[i].label
                                )
                            end
                        end
                        return list
                    end
                    for _, category in ipairs(m:Categories()) do
                        local list = all(m:Names(category.key), category.key)
                        look(category.key, list)
                        -- the properties are the category's, but a state table's are its own
                        for i, item in ipairs(list[1] and list or { {} }) do
                            if i == 1 or item.fields then
                                local one, id = on(H, names, category.key, item.key)
                                look(category.key .. " " .. tostring(item.key), one:Properties(id))
                            end
                            local choices = {}
                            for k, choice in ipairs(item.choices or {}) do
                                choices[k] = { key = choice.write, text = choice.text }
                            end
                            look(tostring(item.key), choices)
                        end
                    end
                    for _, kind in ipairs({
                        "ability",
                        "aura",
                        "list",
                        "variable",
                        "window",
                        "potion",
                        "toggle",
                        "setting",
                    }) do
                        look(kind, all(names.groups(kind), kind))
                    end
                end
            end
        end
        assert.are.same({}, twice)
        -- each heading once and over all, none over one entry of its own name
        assert.are.same({}, heads)
        assert.is_true(seen > 20000, seen)
    end)
end)
