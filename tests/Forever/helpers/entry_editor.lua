-- tests/Forever/helpers/entry_editor.lua (L2409 lane E2V): the real Edit Entry window in a headless client, on the client and
-- the hands of condition_editor.lua.
local editor = require("Forever.helpers.condition_editor")

local M = {}

--- P = condition_editor's player; P.entry( entry, more ) opens the window on `entry` (text form), P.v is its view.
function M.client(o)
    return M.on(editor.client(o))
end

--- The same on a player there is already.
function M.on(P)
    local ns = P.ns

    function P.entry(entry, more)
        if P.dlg then
            P.dlg:Close()
        end
        P.done = {}
        local i = {
            title = P.words.edit_entry,
            entry = entry,
            contract = ns.Apl,
            names = P.names,
            strings = P.words,
            pack = ns.AplInput.CodePack(ns.Apl, P.names),
            info = ns.AplInput.Info(ns.Apl, P.names),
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
        P.dlg = P.E.EditEntry.Open(i)
        P.v = P.dlg and P.dlg.view
        P.W.settle()
        P.fine()
        return P.dlg
    end

    --- Turns the wheel over the form, `turns` down.
    function P.wheel(turns)
        for _ = 1, turns do
            P.v.form.view:GetScript("OnMouseWheel")(P.v.form.view, -1)
        end
        P.W.settle()
    end
    return P
end

return M
