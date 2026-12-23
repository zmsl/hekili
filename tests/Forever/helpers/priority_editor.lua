-- tests/Forever/helpers/priority_editor.lua (L2409 lane E3V): the real Edit Priority window in a headless client, on the client and
-- the hands of condition_editor.lua, with a priority as it ships.
local editor = require("Forever.helpers.condition_editor")
local golden = require("Forever.helpers.apl_golden")

local M = {}

-- lists between the saved form and the editors' (the adapter's part, code design 3.2)
local function convert(v, how, key)
    if type(v) ~= "table" then
        return how(key, v)
    end
    local out = {}
    for k, x in pairs(v) do
        out[k] = convert(x, how, k)
    end
    return out
end

--- P = condition_editor's player, of the class `o.class` (WARRIOR); P.priority( name, more ) opens the window on that shipped priority,
--- P.v is its view.
function M.client(o)
    local w = golden.WORLDS[o.class or "WARRIOR"]
    local W = require(w[1])
    o.world = w[2] and W[w[2]] or W
    local P = editor.client(o)
    local ns, H = P.ns, P.H
    if o.picture then
        local item, items = ns.Facade.C_Item.GetItemInfo, {}
        for key, a in pairs(H.Hekili.Class.abilities) do
            if type(key) == "string" and a.item and a.item > 0 then
                items[a.item] = key:gsub("_", " "):gsub("%f[%a]%a", string.upper)
            end
        end
        ns.Facade.C_Item.GetItemInfo = function(id)
            return items[id] or item(id)
        end
        -- a spell or an item the fixtures have no name for gets one of its key: the client has them all
        for key, a in pairs(H.Hekili.Class.abilities) do
            local info = a.id and a.id > 0 and H.env.C_Spell.GetSpellInfo(a.id)
            if
                type(key) == "string"
                and type(a.name) == "string"
                and (a.name:find("^Spell %d") or tonumber(a.name))
            then
                a.name = key:gsub("_", " "):gsub("%f[%a]%a", string.upper)
                if info then
                    o.spells[a.id] = { enUS = a.name }
                end
            end
        end
    end

    function P.priority(name, more)
        if P.dlg then
            P.dlg:Close()
        end
        P.done = {}
        local pack = assert(H.Hekili.DB.profile.packs[name], "no priority " .. name)
        local names = ns.AplInput.Names(H.Hekili.State.spec.id, pack.lists)
        local i = {
            title = P.words.edit_priority,
            subtitle = name,
            notice = P.words.built_in,
            lists = convert(pack.lists, ns.Apl.ToText),
            parseText = function(text)
                local lists = H.Hekili:ImportSimcAPL(nil, nil, text)
                return lists and convert(lists, ns.Apl.ToText)
            end,
            contract = ns.Apl,
            names = names,
            strings = P.words,
            pack = ns.AplInput.CodePack(ns.Apl, names),
            info = ns.AplInput.Info(ns.Apl, names),
            parent = P.host,
            onAccept = function(r)
                P.done[#P.done + 1] = r
            end,
            onCancel = function(how)
                P.done[#P.done + 1] = how
            end,
        }
        for k, v in pairs(more or {}) do
            i[k] = v
        end
        P.dlg = P.E.EditPriority.Open(i)
        P.v = P.dlg and P.dlg.view
        P.W.settle()
        P.fine()
        return P.dlg
    end

    --- The frame of the shown list's entry `n` (nil: the picked one), scrolled into view.
    function P.entryRow(n)
        local v = P.v
        local id = n and v.m:Rows()[n].id or v.m.selected
        for _, f in ipairs(v.list.frames) do
            if f:IsShown() and f.row and f.row.key == id then
                return f
            end
        end
        error("entry " .. tostring(n) .. " is not in view")
    end

    --- The shown list's entry `n`, picked by a click on it.
    function P.choose(n)
        local list, id = P.v.list, P.v.m:Rows()[n].id
        list:SetSelected(id)
        list:Fire("OnSelect", id)
        P.W.settle()
        P.fine()
    end

    --- The tab of the action list `name`, clicked.
    function P.tab(name)
        for i, key in ipairs(P.v.keys) do
            if key == name then
                P.v.tabs.tabs[i]:Fire("OnClick")
                P.W.settle()
                P.fine()
                return
            end
        end
        error("no list " .. name)
    end
    return P
end

return M
