-- tests/Forever/helpers/stock_look.lua (1.3.0 lane LOOK-END): what tells one AceGUI widget from another of its kind, for the specs that
-- hold AceGUI's own to be as AceGUI made them after a use of ours (ui_kit_stock_spec, page_controls_spec).
local M = {}

-- the last call of each says how a region looks
local CALLS = {
    "SetTexture",
    "SetAtlas",
    "SetColorTexture",
    "SetTexCoord",
    "SetVertexColor",
    "SetDesaturated",
    "SetBlendMode",
    "SetBackdrop",
    "SetBackdropColor",
    "SetBackdropBorderColor",
    "SetTextColor",
    "SetTextInsets",
    "SetFontObject",
    "SetNormalFontObject",
    "SetScale",
    "SetJustifyH",
    "SetMotionScriptsWhileDisabled",
}
-- a call that asks for what the client gives anyway
local USUAL = {
    SetVertexColor = "1 1 1",
    SetDesaturated = "false",
    SetMotionScriptsWhileDisabled = "false",
}

--- The regions under each frame, in the order they were made; `frames`: all of the client's (W.host.frames).
function M.tree(frames)
    local kids = {}
    for _, f in ipairs(frames) do
        local up = rawget(f, "__parent")
        if up then
            kids[up] = kids[up] or {}
            table.insert(kids[up], f)
        end
    end
    return kids
end

--- One line for each thing that tells `w`'s regions apart from another widget's. LastCall: the harness's (W.PF.LastCall).
function M.look(w, kids, LastCall)
    local out, all, index = {}, {}, {}
    local function walk(f)
        all[#all + 1], index[f] = f, #all + 1
        for _, kid in ipairs(kids[f] or {}) do
            walk(kid)
        end
    end
    walk(w.frame)
    for i, f in ipairs(all) do
        local kind = rawget(f, "__stub")
        local function add(what, value)
            out[#out + 1] = ("%d %s %s = %s"):format(i, kind, what, tostring(value))
        end
        add("parent", index[rawget(f, "__parent")])
        add("shown", f == w.frame or f:IsShown() and true or false) -- the pool's own is hidden
        add("alpha", f:GetAlpha())
        add("mouse", rawget(f, "__mouse"))
        add("wheel", rawget(f, "__wheel"))
        add("level", f:GetFrameLevel() - f:GetParent():GetFrameLevel())
        add("wrap", f:CanWordWrap() and true or false)
        add("size", ("%.2f %.2f"):format(f:GetWidth(), f:GetHeight()))
        for _, name in ipairs(CALLS) do
            local call = LastCall(f, name)
            local value = call
                and (
                    type(call[1]) == "table" and "table"
                    or table.concat({ tostring(call[1]), tostring(call[2]), tostring(call[3]) }, " ")
                )
            if value and USUAL[name] and value:find("^" .. USUAL[name]) then
                value = nil
            end
            add(name, value)
        end
        for name, fn in pairs(rawget(f, "__scripts") or {}) do
            add("script " .. name, fn)
        end
        for n, p in ipairs(f ~= w.frame and rawget(f, "__points") or {}) do
            local places = {}
            for k = 1, 5 do
                places[k] = type(p[k]) == "table" and "region " .. tostring(index[p[k]]) or tostring(p[k])
            end
            add("point " .. n, table.concat(places, " "))
        end
    end
    return out
end

--- The lines of only one of the two.
function M.differ(before, after)
    local count, out = {}, {}
    for _, line in ipairs(before) do
        count[line] = (count[line] or 0) - 1
    end
    for _, line in ipairs(after) do
        count[line] = (count[line] or 0) + 1
    end
    for line, n in pairs(count) do
        if n ~= 0 then
            out[#out + 1] = (n > 0 and "now " or "was ") .. line
        end
    end
    table.sort(out)
    return out
end

return M
