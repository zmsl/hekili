-- tests/Forever/apl_open_only_spec.lua (L2409 lane E3V, step 4): only looking changes nothing. A priority with every kind of entry a player's
-- saved settings can hold, not only the shipped ones, is drawn on both tabs and opened in all three windows: cancelled, and accepted
-- unedited; before and after, the whole of the saved settings is compared byte for byte, what is new and what is gone too.
local entries = require("Forever.helpers.entry_editor")

local PACK = "Mine"

local function copy(v)
    if type(v) ~= "table" then
        return v
    end
    local out = {}
    for k, x in pairs(v) do
        out[k] = copy(x)
    end
    return out
end

-- every value under `t`, by its path; a key that is there with an empty table counts too
local function flat(t, path, out)
    out[path] = "{}"
    for k, v in pairs(t) do
        local at = path .. "." .. type(k):sub(1, 1) .. ":" .. tostring(k)
        if type(v) == "table" then
            flat(v, at, out)
        else
            out[at] = type(v) .. " " .. tostring(v)
        end
    end
    return out
end

local function differs(was, now)
    local out = {}
    for path, v in pairs(was) do
        if now[path] ~= v then
            out[#out + 1] = path .. ": " .. v .. " -> " .. tostring(now[path])
        end
    end
    for path, v in pairs(now) do
        if was[path] == nil then
            out[#out + 1] = path .. ": new, " .. v
        end
    end
    table.sort(out)
    return table.concat(out, "\n", 1, math.min(#out, 12))
end

local function widgets(w, out)
    out[#out + 1] = w
    for _, c in ipairs(w.children or {}) do
        widgets(c, out)
    end
    return out
end

local WORDS = "rage.current>30||moving"

-- [kind] = { lists, more = the priority's own fields, spec }
local KINDS = {
    ["an entry that does not say whether it is on, one without an action, an empty one"] = {
        lists = {
            default = {
                { action = "slam" },
                { action = "slam", criteria = WORDS },
                { enabled = true },
                {},
                { {} }, -- what the old plus made
                { action = "", criteria = "", enabled = true },
                { action = "nobody_knows", enabled = true, criteria = "nothing.here" },
            },
            precombat = {},
            opener = { { action = "wait" } },
        },
    },
    ["sequences"] = {
        lists = {
            default = {
                {
                    action = "sequence",
                    window_name = "burst",
                    steps = {
                        { action = "slam", criteria = WORDS, mine = 1 },
                        { action = "rend", enabled = false },
                        {},
                    },
                },
                { action = "strict_sequence", window_name = "b2", enabled = true, steps = { { action = "slam" } } },
                { action = "sequence", window_name = "b3", enabled = true, steps = {} },
                { action = "sequence", enabled = true },
                { action = "restart_sequence", window_name = "burst", enabled = true },
            },
        },
    },
    ["rotation windows"] = {
        lists = {
            windows = {
                { action = "window", window_name = "a", length = "10", criteria = WORDS },
                { action = "window", window_name = "b", enabled = true },
                { action = "window", window_name = "b", enabled = false },
                { action = "window" },
            },
            default = {
                { action = "window", window_name = "c" },
                { action = "open_window", window_name = "a", enabled = true, criteria = WORDS },
                { action = "close_window", window_name = "a" },
            },
        },
    },
    ["|| and other signs in a text"] = {
        lists = {
            default = {
                {
                    action = "overpower",
                    enabled = true,
                    criteria = "  " .. WORDS .. " \n & ( moving ) ",
                    caption = '|cffff0000a||b|r, "c"',
                    description = "one\ntwo, # three || four",
                    target_if = "min:target.time_to_die||moving",
                    line_cd = " 3 ",
                },
                {
                    action = "variable",
                    var_name = "v",
                    op = "setif",
                    value = "1||0",
                    value_else = WORDS,
                    condition = WORDS,
                },
                { action = "pool_resource", extra_amount = "5||6", wait = "1", for_next = 1, enabled = true },
            },
        },
    },
    ["options no window shows, and values of the old fields"] = {
        lists = {
            default = {
                {
                    action = "overpower",
                    enabled = 1,
                    cancel_if = "moving",
                    enable_moving = true,
                    moving = 0,
                    cycle_targets = 0,
                    max_cycle_targets = 3,
                    use_off_gcd = 1,
                    use_while_casting = 0,
                    only_cwc = 1,
                    chain = 1,
                    interrupt = false,
                    focus = 2,
                    foo = "bar",
                    nested = { a = { 1, 2 } },
                    [3] = "by number",
                },
                { action = "overpower", enable_moving = true, strict = 1, strict_if = WORDS, enabled = false },
                { action = "overpower", moving = "1", sec = "3", list_name = "nobody", var_name = "v", enabled = true },
            },
        },
    },
    ["every other type"] = {
        lists = {
            default = {
                { action = "call_action_list", list_name = "more", enabled = true, criteria = WORDS },
                { action = "run_action_list", list_name = "nobody", enabled = true },
                { action = "call_action_list" },
                { action = "variable", var_name = "v", value = "1", enabled = true },
                { action = "variable", op = "reset" },
                { action = "wait", sec = "cooldown.slam.remains", enabled = true },
                { action = "cancel_buff", buff_name = "battle_stance", enabled = true },
                { action = "cancel_action", action_name = "slam", enabled = true },
                { action = "potion", potion = "default", enabled = true },
                { action = "use_items", slots = "trinket1", enabled = true },
                { action = "trinket1", enabled = true },
                { action = "phial", enabled = true },
            },
            more = { { action = "slam", enabled = true } },
            empty = {},
        },
    },
    ["a priority of another class"] = {
        spec = 63,
        lists = {
            default = { { action = "fireball", criteria = "mana.current>30||moving" }, { action = "sequence" } },
            precombat = { { action = "arcane_intellect", enabled = true } },
        },
        more = { profile = "actions=/fireball,if=mana.current>30|moving" },
    },
    ["an old import: # lines, a Source text that is not what runs, fields of other versions"] = {
        lists = {
            default = {
                { action = "slam", enabled = true, description = "first", caption = "one" },
                { action = "rend", criteria = "a&&b", enabled = true },
            },
            precombat = { { action = "battle_shout", enabled = true } },
            cds = { { action = "slam", enabled = true, name = "x", time = 3 } },
        },
        more = {
            profile = '# first\n# one\nactions="slam"\n#not kept\nactions+=/rend,if=a|b\nactions.gone=wait\n\n',
            date = "2019",
            version = 80100,
            source = "https://www.simulationcraft.org",
            author = "somebody",
            warnings = "line 3",
            wasBuiltIn = true,
        },
    },
}

describe("only looking at a saved priority changes nothing", function()
    local P, H, ACD, T, S
    local function settle()
        P.wait(0.1)
        local update = ACD.frame:GetScript("OnUpdate")
        if update then
            update(ACD.frame, 0)
        end
        P.W.settle()
        P.fine()
    end
    setup(function()
        P = entries.client({ size = { 800, 608 } })
        P.window:Hide() -- the real one comes instead
        H = P.H
        P.W.set("GetTextWidth", function(f)
            return f.GetText and #(f:GetText() or "") * 7 or 0
        end)
        ACD = H.env.LibStub("AceConfigDialog-3.0")
        ACD:SetDefaultSize("Hekili", 800, 608)
        H.Hekili:WrapOptionsDialog()
        T, S = P.ns.EntryTab, P.ns.PriorityTab
        -- a plain read of an ability's settings makes its record, of defaults alone (AceDB takes it out again at logout): all are there first
        local settings = H.Hekili.DB.profile.specs[H.Hekili.State.spec.id]
        for key in pairs(H.Hekili.Class.abilities) do
            local _ = settings.abilities[key]
        end
    end)

    -- the option `key` as it stands in the options window now
    local function on(key)
        for _, w in ipairs(widgets(ACD.OpenFrames.Hekili, {})) do
            local path = w.userdata and w.userdata.path
            if path and path[#path] == key and w.frame:IsVisible() then
                return w
            end
        end
    end
    local function tab(key)
        for _, w in ipairs(widgets(ACD.OpenFrames.Hekili, {})) do
            if w.type == "TabGroup" then
                w:SelectTab(key)
                break
            end
        end
        settle()
    end

    local FAST = { ["sequences"] = true, ["options no window shows, and values of the old fields"] = true } -- half a minute a kind
    for kind, given in pairs(KINDS) do
        it("with " .. kind .. (FAST[kind] and "" or " #slow"), function()
            local spec = given.spec or H.Hekili.State.spec.id
            local p = { spec = spec, builtIn = false, lists = copy(given.lists) }
            for k, v in pairs(given.more or {}) do
                p[k] = v
            end
            H.Hekili.DB.profile.packs[PACK] = p
            H.Hekili:LoadScripts()
            for i = #H.errors, 1, -1 do -- the engine's own words on what is broken here on purpose
                H.errors[i] = nil
            end
            H.Hekili:EmbedPackOptions()
            local was, seen = nil, { tabs = 0, accepted = 0 }
            local function same(after)
                local now = flat(H.Hekili.DB.sv, "sv", {})
                was = was or now
                assert.are.equal("", differs(was, now), after)
            end
            same()

            ACD:Open("Hekili")
            H.Hekili:SelectPack(PACK)
            settle()
            same("the options window")
            tab("profile")
            same("the Source tab")
            tab("lists")
            for name, list in pairs(given.lists) do
                local field = on("listName")
                if field then
                    field:Fire("OnValueChanged", name)
                    settle()
                    for i in ipairs(list) do
                        on("actionID"):Fire("OnValueChanged", ("%04d"):format(i))
                        settle()
                        seen.tabs = seen.tabs + 1
                        same("the Action Lists tab, " .. name .. " " .. i)
                    end
                end
            end

            -- cancelled, and accepted as it is
            local function windows(open, what)
                for _, how in ipairs({ "cancel", "accept" }) do
                    local dlg = open()
                    P.W.settle()
                    P.fine()
                    same(what .. " open")
                    P.wait(1) -- the values now
                    dlg:Press(how)
                    if dlg.status == "open" then -- Accept was off
                        dlg:Close()
                    elseif how == "accept" then
                        seen.accepted = seen.accepted + 1
                    end
                    settle()
                    same(what .. ", " .. how)
                end
            end
            local o = { done = function() end }
            for name, list in pairs(given.lists) do
                for i in ipairs(list) do
                    windows(function()
                        return assert(T.Open(PACK, name, i, o))
                    end, "Edit Entry, " .. name .. " " .. i)
                    windows(function()
                        return assert(T.OpenConditions(PACK, name, i, o))
                    end, "Edit Conditions, " .. name .. " " .. i)
                end
            end
            windows(function()
                return assert(S.Open(PACK, {}))
            end, "Edit Priority")
            windows(function() -- each entry looked at in it, and accepted there as it is
                local dlg = assert(S.Open(PACK, {}))
                for _, l in ipairs(dlg.view.m:Lists()) do
                    dlg.view:Show(l.key)
                    for _, row in ipairs(dlg.view.m:Rows()) do
                        dlg.view:OpenEntry(row.id)
                        dlg.children[1]:Press("accept")
                        if dlg.children[1] then
                            dlg.children[1]:Close()
                        end
                    end
                end
                assert.is_false(dlg.view.m.changed)
                return dlg
            end, "Edit Priority with Edit Entry over it")
            assert.is_true(seen.accepted > 0)
            assert.are.equal(given.spec == nil, seen.tabs > 0) -- the options show no priority of another class
            ACD:Close("Hekili")
            settle()
            same("the end")
            H.Hekili.DB.profile.packs[PACK] = nil
        end)
    end
end)
