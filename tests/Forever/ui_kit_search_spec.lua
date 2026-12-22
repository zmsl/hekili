-- tests/Forever/ui_kit_search_spec.lua (APL editor plan, lane K0; design V86, V18): the kit's search helpers, pure: the
-- accent-folding match lifted out of the check-box grid (the grid filters as before), and K.GroupRows, the one place
-- that groups, filters and sorts items into flat rows. The pure half also runs on PUC.
local function kit()
    local ns = {}
    for _, f in ipairs({ "Style", "Search" }) do
        assert(loadfile("src/Hekili/UI/Kit/" .. f .. ".lua"))("Hekili", ns)
    end
    return ns.UIKit
end

local function shown(rows)
    local out = {}
    for i, r in ipairs(rows) do
        out[i] = r.header and ("[" .. r.text .. (r.sub and "/" .. r.sub or "") .. "]") or r.text
    end
    return table.concat(out, " ")
end

for _, vm in ipairs({ "", " #puc" }) do
    describe("the UI kit search helpers" .. vm, function()
        local K = kit()
        local function item(key, text)
            return { key = key, text = text, icon = key .. ".png" }
        end
        local groups = {
            { label = "Racial", items = { item("w", "Wut"), item("a", "Ärger"), item("b", "Blut") } },
            { label = "Class", sub = "Pets", items = { item("e", "École"), item("z", "Zèle") } },
            { label = "Empty", items = {} },
        }

        it("folds case and the Latin-1 capitals, and matches a plain substring", function()
            assert.are.equal("élan ×", K.Fold("ÉLAN ×")) -- the multiplication sign has no small letter
            assert.is_true(K.Match("", "anything"))
            assert.is_true(K.Match(nil, "anything"))
            assert.is_true(K.Match("ÉL", "Élan vital"))
            assert.is_true(K.Match("a.b", "xA.Bx"))
            assert.is_false(K.Match("a.b", "acb")) -- no pattern
            assert.is_false(K.Match("x", nil))
        end)

        it("keeps the caller's order with no sort; a group with no label has no header; empty groups go", function()
            assert.are.equal("[Racial] Wut Ärger Blut [Class/Pets] École Zèle", shown(K.GroupRows(groups)))
        end)

        it("a group with a second name alone has that as its header", function()
            local rows = K.GroupRows({ { sub = "Pets", items = { item("a", "A") } } })
            assert.are.equal("[Pets] A", shown(rows))
            rows = K.GroupRows(
                { { sub = "B", items = { item("a", "A") } }, { sub = "A", items = { item("b", "B") } } },
                {
                    groupSort = "label",
                }
            )
            assert.are.equal("[A] B [B] A", shown(rows))
        end)

        it("passes each item through whole: the row is the caller's own item, nothing copied or lost", function()
            local one = { key = "k", text = "One", icon = 1, tip = { spell = 2 }, marker = "error", disabled = true }
            local rows = K.GroupRows({ { items = { one } } })
            assert.are.equal(1, #rows)
            assert.are.equal(one, rows[1])
        end)

        it("sorts by shown name, accents beside their letter, equal names in the given order", function()
            local rows = K.GroupRows(groups, { groupSort = "label", itemSort = "label" })
            assert.are.equal("[Class/Pets] École Zèle [Racial] Ärger Blut Wut", shown(rows))
            rows = K.GroupRows({ { items = { item(2, "B"), item(3, "a"), item(1, "B") } } }, { itemSort = "label" })
            assert.are.same({ 3, 2, 1 }, { rows[1].key, rows[2].key, rows[3].key })
            rows = K.GroupRows(groups, {
                itemSort = function(x, y)
                    return x.key > y.key
                end,
                groupSort = "none",
            })
            assert.are.equal("[Racial] Wut Blut Ärger [Class/Pets] Zèle École", shown(rows))
            assert.are.equal("w", groups[1].items[1].key) -- the caller's data keeps its order
        end)

        it("searches and sorts by the names given for texts nobody can read, once sorted never again", function()
            local x, y = { key = "x", text = "{spell:1}" }, { key = "y", text = "{spell:2}" }
            local mine = { { label = "G", items = { x, y } } }
            local names = { [x] = "zeal", [y] = "ambush" }
            local once = K.SortGroups(mine, { itemSort = "label", names = names })
            local rows = K.GroupRows(once, { names = names })
            assert.are.same({ "y", "x" }, { rows[2].key, rows[3].key })
            assert.are.equal(x, mine[1].items[1])
            rows = K.GroupRows(once, { query = "ZE", names = names })
            assert.are.same({ 2, "x" }, { #rows, rows[2].key })
            assert.are.equal(0, #K.GroupRows(once, { query = "spell", names = names }))
        end)

        it("filters by query, filter and chip together, and drops a group left empty", function()
            local rows = K.GroupRows(groups, { query = "E" })
            assert.are.equal("[Racial] Ärger [Class/Pets] École Zèle", shown(rows))
            rows = K.GroupRows(groups, {
                query = "l",
                filter = function(i)
                    return i.key ~= "z"
                end,
                chip = {
                    key = "short",
                    match = function(i)
                        return i.key == "b"
                    end,
                },
            })
            assert.are.equal("[Racial] Blut", shown(rows))
            assert.are.equal(5 + 2, #K.GroupRows(groups, { chip = { key = "all" } })) -- a chip with no match keeps all
            assert.are.same({}, K.GroupRows(groups, { query = "nothing" }))
        end)
    end)
end

describe("the check-box grid's filter", function()
    it("keeps the same items as before the search moved out of it", function()
        local C = require("Forever.helpers.kit_contract").new()
        local g = C.AceGUI:Create("HekiliCheckGrid")
        g:SetItems({
            { key = 1, text = "Élan" },
            { key = 2, text = "elan (nature)", value = true },
            { key = 3, text = "Ñu", value = true },
            { key = 4 },
        })
        g:SetSearch("")
        g:SetSegments({
            { key = "all", text = "All" },
            {
                key = "on",
                text = "On",
                match = function(i)
                    return i.value
                end,
            },
        }, "all")
        local function keys(query, segment)
            g:SetFilter(query, segment)
            local out = {}
            for _, c in ipairs(g.cells) do
                out[#out + 1] = c.shown and c.item.key or nil
            end
            return table.concat(out, " ")
        end
        assert.are.equal("1 2 3 4", keys("", "all"))
        assert.are.equal("1", keys("ÉL", "all"))
        assert.are.equal("2", keys("EL", "all")) -- an accent is a letter of its own here
        assert.are.equal("2 3", keys("", "on"))
        assert.are.equal("3", keys("ñ", "on"))
        assert.are.equal("2", keys("(n", "none")) -- plain text, no pattern; an unknown segment filters nothing
    end)
end)
