-- tools/wiki/collect/entry.lua: the fields of the Edit Entry window, from the contract the window itself draws them from
-- (Engine/Schema/Apl.lua, AplDocs.lua).
local boot = require("tools.wiki.boot")

local M = {}

local CARDS = { "action", "conditions", "modifiers", "display" }

--- One row a field, card by card, by its label: { card, field, shown for (entry types), description }.
function M.rows()
    local ns = boot.get().ns
    local A, strings, rows = ns.Apl, ns.AplInput.Strings(), {}
    local order = {}
    for i, card in ipairs(CARDS) do
        order[card] = i
    end
    for key, row in pairs(A.KEYS) do
        if row.section and not row.hidden then
            local words, takes, not_ = A.Docs.KEY[key], {}, {}
            for _, t in ipairs(A.TYPES) do
                if not t.readOnly then
                    local list = (row.types == "all" or row.types[t.key]) and takes or not_
                    list[#list + 1] = A.Docs.TYPE[t.key].label
                end
            end
            local types = table.concat(takes, "; ")
            if #not_ < #takes then
                types = "Every type" .. (not_[1] and " but " .. table.concat(not_, " and ") or "")
            end
            local label = words.label
            if row.parent then
                label = label .. " (under " .. A.Docs.KEY[row.parent].label .. ")"
            end
            rows[#rows + 1] = {
                order[row.section] .. label,
                strings[row.section],
                label,
                types,
                (words.tip:gsub("\n.*", "")),
            }
        end
    end
    table.sort(rows, function(a, b)
        return a[1] < b[1]
    end)
    for _, r in ipairs(rows) do
        table.remove(r, 1)
    end
    return rows
end

--- The window's words a page may name in bold, put into `out`: its fields, entry types, cards and buttons.
function M.labels(out)
    local ns = boot.get().ns
    for _, words in ipairs({ ns.Apl.Docs.KEY, ns.Apl.Docs.TYPE }) do
        for _, w in pairs(words) do
            out[w.label] = true
        end
    end
    for _, s in pairs(ns.AplInput.Strings()) do
        out[s] = true
    end
    return out
end

return M
