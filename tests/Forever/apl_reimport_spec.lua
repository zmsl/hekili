-- tests/Forever/apl_reimport_spec.lua (L2426, L2482, L2462, L2434 M4): text that Hekili wrote itself reads back as what it
-- was written from. For any lists `p` a priority can hold, import(Unparse(p)) means the same as p, and a second import
-- changes nothing more. Held on every shipped priority, on every variant line of the APL goldens (as a player types it
-- into the options' fields, unspaced or spaced, and as the importer stores it), on entries made with the options' own
-- button and setters, and on hand-made texts per fault. The scaled run (APL_VARIANTS_SCALE) covers more variants.
local G = require("Forever.helpers.apl_golden")

local SCALE = tonumber(os.getenv("APL_VARIANTS_SCALE") or "") or 1

local booted = {}
local function boot(class, vm)
    local key = class .. vm
    booted[key] = booted[key] or G.boot(class)
    return booted[key]
end

local function dump(lists)
    return table.concat(G.serialize("l", lists), "\n")
end

local function import(H, text)
    return (H.Hekili:ImportSimcAPL(nil, nil, text))
end

-- `lists` as the booted character's own priority: its canonical compile
local function compile(H, lists)
    local pack = H.Hekili.DB.profile.packs[H.PACK]
    local saved = pack.lists
    pack.lists = lists
    local ok, err = pcall(H.Hekili.LoadScripts, H.Hekili)
    local out = ok and table.concat(G.compileDump(H, H.PACK), "\n")
    pack.lists = saved
    return out or error(err, 0)
end

local function upvalue(f, name)
    for i = 1, 200 do
        local n, v = debug.getupvalue(f, i)
        if n == name or not n then
            return v
        end
    end
end

local function body(vm)
    describe("the importer reads back what Hekili wrote" .. vm, function()
        it("every shipped priority: the same lists and scripts from its own text, and again" .. vm, function()
            local packs, entries, hits = 0, 0, {}
            for _, c in ipairs(G.classes()) do
                local H = boot(c.class, vm)
                local Apl, all = H.ns.Apl, H.Hekili.DB.profile.packs
                local first, again = {}, {}
                for _, name in ipairs(c.packs) do
                    local p = all[name]
                    packs = packs + 1
                    for _, es in pairs(p.lists) do
                        entries = entries + #es
                    end
                    first[name] = import(H, p.profile)
                    again[name] = import(H, Apl.Unparse(first[name]))
                    local own = import(H, Apl.Unparse(p.lists)) -- the shipped lists themselves (unspaced)
                    if dump(first[name]) ~= dump(again[name]) or dump(first[name]) ~= dump(own) then
                        hits[#hits + 1] = name
                    end
                end
                local function compiled(lists)
                    local saved, out = {}, {}
                    for _, name in ipairs(c.packs) do
                        saved[name], all[name].lists = all[name].lists, lists[name]
                    end
                    H.Hekili:LoadScripts()
                    for _, name in ipairs(c.packs) do
                        out[#out + 1] = table.concat(G.compileDump(H, name), "\n")
                        all[name].lists = saved[name]
                    end
                    return table.concat(out, "\n")
                end
                if compiled(first) ~= compiled(again) then
                    hits[#hits + 1] = c.class .. ": scripts"
                end
                H.Hekili:LoadScripts()
            end
            assert.are.same({}, hits)
            assert.is_true(packs >= 20 and entries > 1200, packs .. " " .. entries)
        end)

        it("every variant line: its import's own text imports to the same lists, and again" .. vm, function()
            local n, hits = 0, {}
            for _, g in ipairs(G.groups(SCALE)) do
                local H = boot(g.class, vm)
                for _, v in ipairs(g.variants) do
                    local first = import(H, v.text)
                    local text = H.ns.Apl.Unparse(first)
                    local again = import(H, text)
                    n = n + 1
                    local a, b = dump(first), dump(again)
                    if a ~= b then
                        hits[#hits + 1] = G.quote(v.text) .. "\n wrote " .. G.quote(text) .. "\n read " .. b
                    end
                end
            end
            print(("\napl_reimport: %d variant lines, %d differ"):format(n, #hits))
            assert.is_true(n > 2100, n)
            assert.are.equal(0, #hits, table.concat(hits, "\n", 1, math.min(40, #hits)))
        end)

        it(
            "every variant line as a player types it into the fields compiles the same after Unparse and Import" .. vm,
            function()
                local n, hits, out = 0, {}, {}
                -- a compiled text without its spaces, the yes/no and number wraps, and the brackets that change nothing: round
                -- the whole, round brackets, round one name or number, or its `not`
                local function bare(s)
                    s = tostring(s):gsub("%f[%w_]and%f[^%w_]", "&"):gsub("%f[%w_]or%f[^%w_]", "|")
                    s = s:gsub("%f[%w_]not%f[^%w_]", "!")
                        :gsub("%s", "")
                        :gsub("safebool%f[(]", "")
                        :gsub("safenum%f[(]", "")
                    local was
                    repeat
                        was = s
                        s = " " .. s:gsub("%((%b())%)", "%1")
                        s = s:gsub("([^%w_])%((!*[%w_.%[%]]+)%)", "%1%2"):gsub("([^%w_])%((!+%b())%)", "%1%2"):sub(2)
                        s = s:match("^%b()$") and s:sub(2, -2) or s
                    until s == was
                    return s
                end
                -- Two compiled scripts, `s` typed and `t` imported. The compiler reads some kinds by their spaces, which Import
                -- sets: a yes/no compared with a number (an error unspaced, wrapped once spaced: the same text but for the
                -- wrap, "healed"), <? and >? beside a bracket (L2490), and the one of the test "`!` before `!`" below
                local function compare(s, t)
                    local healed = s.Error and not t.Error
                    -- (an error both ways: the line does nothing either way)
                    if
                        t.Error and not s.Error
                        or not t.Error and (bare(s.Lua) ~= bare(t.Lua) or bare(s.Emulated) ~= bare(t.Emulated))
                    then
                        return false, healed, "if: " .. tostring(s.Emulated) .. " / " .. tostring(t.Emulated)
                    end
                    for key in pairs(boot(G.SYNTH_CLASS, vm).ns.Apl.KEYS) do
                        local p, q = (s.ModEmulates or {})[key], (t.ModEmulates or {})[key]
                        if
                            bare(p) ~= bare(q)
                            and not (key == "op" and p == nil and q == "'set'")
                            -- (both raise when they are read: the option does nothing either way)
                            and not (p and q and not pcall(s.Modifiers[key]) and not pcall(t.Modifiers[key]))
                        then
                            return false, healed, key .. ": " .. tostring(p) .. " / " .. tostring(q)
                        end
                    end
                    return true, healed
                end
                local groups = G.groups(SCALE)
                -- lines the scale 181 run found, at every scale
                groups[#groups + 1] = {
                    class = G.SYNTH_CLASS,
                    variants = {
                        {
                            text = "actions=variable,name=v_t0,value=(!  !  prev.1.battle_stance%settings.overpower_weaving)  ",
                        },
                        { text = "actions=thunder_clap,if= (!  action.revenge.known<= 12.5)  " },
                        {
                            text = "actions=variable,name=v_t0,value=(! (target.health.pct )=cooldown.revenge.remains <= "
                                .. " action.execute.cost^ target.health.pct) ",
                        },
                        { text = "actions=variable,name=v_t0,value=(  ! ( !rage )>  gcd.max) " },
                    },
                }
                for _, g in ipairs(groups) do
                    local H = boot(g.class, vm)
                    local Apl, convert = H.ns.Apl, H.Hekili.Scripts.ConvertScript
                    for _, v in ipairs(g.variants) do
                        for text in v.text:gmatch("[^\n]+") do
                            local b = text:match("^actions[%w_.]*%+?=/?(.+)$")
                            -- left out, counted: SimC lines the importer rewrites by name; an operator with a space in it, which
                            -- the compiler does not read in every place; `//`, an error the importer reads as modulo
                            local why = b
                                and (
                                    (b:find("^jab") or b:find("^fists_of_fury") or b:find("^wait_for_cooldown"))
                                        and "simc"
                                    or b:find("[<>!=] +[=?]") and "split"
                                    or b:find("/ */") and "slashes"
                                )
                            if why then
                                out[why] = (out[why] or 0) + 1
                            elseif b then
                                local e = Apl.ParseLine(b)
                                e.enabled = true
                                local got = import(H, "actions=" .. Apl.LineText(e) .. "\n").default[1]
                                for k = 0, #(e.steps or {}) do
                                    local x, y = k == 0 and e or e.steps[k], k == 0 and got or got.steps[k]
                                    n = n + 1
                                    local s, t = convert(x, true, "x:default:1"), convert(y, true, "x:default:1")
                                    local same, healed, which = compare(s, t)
                                    -- the blank after a bracket (the named exception above; a typed error too): trimmed as Import
                                    -- trims it, the typed text must compile to what Import's does
                                    if not same and (healed or b:find("!%s*!")) then
                                        local trimmed = {}
                                        for key, v in pairs(x) do
                                            trimmed[key] = type(v) == "string" and v:trim() or v
                                        end
                                        if compare(convert(trimmed, true, "x:default:1"), t) then
                                            same, out.notnot = true, (out.notnot or 0) + 1
                                        end
                                    end
                                    if same then
                                        out.healed = (out.healed or 0) + (healed and 1 or 0)
                                    elseif b:find("[<>]%?") then
                                        out.minmax = (out.minmax or 0) + 1
                                    else
                                        hits[#hits + 1] = b
                                            .. "\n  "
                                            .. which
                                            .. "\n  "
                                            .. tostring(s.Lua)
                                            .. "\n  "
                                            .. tostring(t.Lua)
                                    end
                                end
                            end
                        end
                    end
                end
                print(
                    ("\napl_reimport: %d typed lines compiled twice, %d differ, %d errors healed, %d <? >?, %d ! !"):format(
                        n,
                        #hits,
                        out.healed or 0,
                        out.minmax or 0,
                        out.notnot or 0
                    )
                )
                assert.is_true((out.healed or 0) + (out.minmax or 0) + (out.notnot or 0) < n / 500)
                assert.is_true(n > 2300, n)
                if SCALE == 1 then
                    assert.are.same({ simc = 12, split = 51, slashes = 3, healed = 1, notnot = 2 }, out)
                end
                assert.are.equal(0, #hits, table.concat(hits, "\n", 1, math.min(40, #hits)))
            end
        )

        it(
            "`!` before `!` in a bracket: the compiler reads it by a blank after the bracket, which Import trims" .. vm,
            function()
                -- named exception (compiler, Scripts.lua EmulateSyntax): with the blank it is (not not a) / b, without it
                -- not ((not a) / b), in any spacing inside. When this case fails because both read the same, drop it and `notnot`
                local H = boot(G.SYNTH_CLASS, vm)
                local function value(text)
                    local e = { action = "variable", var_name = "v", value = text }
                    return (H.Hekili.Scripts.ConvertScript(e, true, "x:default:1").ModEmulates.value:gsub("%s", ""))
                end
                local RIGHT = "(safenum(not(not(rage.up)))/rage.current)"
                local WRONG = "(not(safenum(not(rage.up))/rage.current))"
                assert.are.equal(RIGHT, value("(!  !  rage.up/rage) "))
                for _, text in ipairs({ "(!  !  rage.up/rage)", "(!!rage.up/rage)", "( ! ! rage.up / rage )" }) do
                    assert.are.equal(WRONG, value(text), text)
                end
                local e = { action = "variable", var_name = "v", value = "(!  !  rage.up/rage) " }
                local got = import(H, "actions=" .. H.ns.Apl.LineText(e) .. "\n").default[1].value
                assert.are.equal("( ! ! rage.up / rage )", got)
                assert.are.equal(WRONG, value(got))
            end
        )

        local WARRIOR = G.SYNTH_CLASS
        -- one line's text (after `actions=`) through the importer; its first line and its own text
        local function line(text)
            local H = boot(WARRIOR, vm)
            local e = import(H, "actions=" .. text .. "\n").default[1]
            return e, H.ns.Apl.LineText(e), H
        end
        local function criteria(text)
            return (line("slam,if=" .. text)).criteria
        end

        it("operators and brackets with a space beside them stay (L2426 F1)" .. vm, function()
            local C = "( rage > 30 & buff.battle_stance.up ) || ! ( rage < 90 )"
            for _, t in ipairs({
                "(rage>30&buff.battle_stance.up)|!(rage<90)",
                "( rage > 30 & buff.battle_stance.up ) | ! ( rage < 90 )",
                "(  rage >30 &buff.battle_stance.up)  |  !(rage< 90 )",
                "(rage>30 & buff.battle_stance.up) || !( rage<90)",
            }) do
                assert.are.equal(C, criteria(t), t)
            end
            assert.are.equal("rage - - 5 > 0", criteria("rage - -5 > 0"))
            assert.are.equal("rage >= 30 & rage <= 60 & rage != 40", criteria("rage >= 30 & rage < = 60 & rage ! = 40"))
            assert.are.equal("rage > 30 and rage < 60", criteria("rage>30 and rage<60"))
            assert.are.equal("rage > 30 || rage < 5", criteria("rage>30 | | rage<5"))
            assert.are.equal(
                "rage > 30 & ( rage < 5 || rage > 9 ) & time > 5",
                criteria("rage > 30 & ( rage<5 | | rage > 9 ) & time > 5")
            )
            for _, t in ipairs({ "rage!===30", "rage !=  =   =30", "rage!==30", "rage ! === 30" }) do
                assert.are.equal("rage != 30", criteria(t), t) -- as the compiler reads them
            end
            assert.are.equal("rage >= 30", criteria("rage>===30"))
            assert.are.equal("rage = 30", criteria("rage====30"))
            assert.are.equal("rage > 30 || | rage < 5", criteria("rage>30|||rage<5"), "a slip stays an error")
            assert.are.equal("min ( rage,60 ) > 1", criteria("min( rage, 60 ) > 1"))
            assert.are.equal("()", criteria("()"):gsub(" ", ""), "an error stays one, not an empty condition")
            assert.are.equal('settings["a b"] = "x > -- y"', criteria('settings["a b"]="x > -- y"'))
            assert.are.equal("gcd.max > 1 & settings.x = 'gcd'", criteria("gcd>1&settings.x='gcd'"))
        end)

        it("a condition's % is written %%, SimC's modulo, and reads back as it was (L2426)" .. vm, function()
            for _, c in ipairs({ { "rage%%7=1", "rage % 7 = 1" }, { "rage%7=1", "rage / 7 = 1" } }) do
                local e, text = line("slam,if=" .. c[1])
                assert.are.equal(c[2], e.criteria)
                local again, same = line(text)
                assert.are.equal(c[2], again.criteria)
                assert.are.equal(text, same)
            end
            assert.are.equal(
                "slam,if=rage%%7=1",
                (select(3, line("slam"))).ns.Apl.LineText({
                    action = "slam",
                    criteria = "rage%7=1",
                })
            )
        end)

        it("a comment goes with its words, and only a comment does (L2482)" .. vm, function()
            for _, c in ipairs({
                { "slam,if=rage<3 -- note", "slam,if=rage < 3" },
                { "slam,if=rage<3 -- it's (a note, see if, or not", "slam,if=rage < 3" },
                { "slam,if=min(rage,5)<3 -- (a, b,focus=2", "slam,focus=2,if=min ( rage,5 ) < 3" },
                { "slam,use_off_gcd=1 -- note,if=rage<3 -- note\r", "slam,use_off_gcd=1,if=rage < 3" },
                { "slam -- note", "slam" },
                { "slam,interrupt_if=rage>1 -- note", "slam,interrupt_if=rage>1" },
                { 'slam,if="rage<3" -- note', "slam,if=rage < 3" },
                { "slam,label=Now -- go,if=rage<3", "slam,label=Now -- go,if=rage < 3" },
                { "slam,if=rage<3& -- a, b", "slam,if=rage < 3 &" },
                { "slam,if=rage--3>1", "slam,if=rage - - 3 > 1" },
                { "slam,if=rage>30|||rage<5", "slam,if=rage > 30 ||| rage < 5" },
                { "slam,if=-- all of it", "slam,if=-- all of it" }, -- an error, not a line that always passes
                {
                    "sequence,name=x,if=rage>1 -- a:slam,if=rage<3 -- b:heroic_strike",
                    "sequence,name=x,if=rage > 1:slam,if=rage < 3:heroic_strike",
                },
            }) do
                assert.are.equal(c[2], (select(2, line(c[1]))), c[1])
            end
            -- a "# Caption::Description" goes on the line after the comment
            local H = boot(WARRIOR, vm)
            local e = import(H, "# Burst::now\nactions=slam,if=rage<3 -- note\n").default[1]
            assert.are.same({ "rage < 3", "Burst", "now" }, { e.criteria, e.caption, e.description })
            -- a stored condition of several lines with comments: written as one line without them
            assert.are.equal(
                "slam,if=rage>30  & rage<90  ",
                H.ns.Apl.LineText({ action = "slam", criteria = "rage>30 -- a\n& rage<90 -- b\n" })
            )
            assert.are.equal(
                "slam,interrupt_if=rage>1 ",
                H.ns.Apl.LineText({ action = "slam", interrupt_if = "rage>1 -- a" })
            )
        end)

        it("Apl.Uncomment is the compiler's own rule (Scripts.lua uncomment)" .. vm, function()
            local H = boot(WARRIOR, vm)
            local theirs = assert(upvalue(H.Hekili.Scripts.SimToLua, "uncomment"))
            local PARTS =
                { "rage", " ", "--", "-", "\n", "\r\n", "'", '"', ")", "(", ">", "5", " -- a", "é", "%", "\t" }
            local seed, n = 7, 0
            for _ = 1, 20000 do
                local t = {}
                for k = 1, 9 do
                    seed = (seed * 16807) % 2147483647
                    t[k] = PARTS[seed % #PARTS + 1]
                end
                local s = table.concat(t)
                n = n + (theirs(s) ~= s and 1 or 0)
                if theirs(s) ~= H.ns.Apl.Uncomment(s) then
                    assert.are.equal(theirs(s), H.ns.Apl.Uncomment(s), G.quote(s))
                end
            end
            assert.is_true(n > 2000, n)
        end)

        it("interrupt_if is in every text writer (L2426 F2)" .. vm, function()
            local text = "slam,value=1,interrupt_if=rage>1|rage<5,if=rage>2"
            local e = select(3, line("slam")).ns.Apl.ParseLine(text)
            assert.are.equal(text, select(3, line("slam")).ns.Apl.LineText(e))
            local mp = assert(loadfile("tools/make_pack.lua"))("lib")
            assert.are.equal("actions=" .. text .. "\n", mp.unparse(mp.parse("actions=" .. text .. "\n")))
        end)

        it("moving= with no number is no option; true and false are 1 and 0 (L2426 F3, L2462)" .. vm, function()
            for _, c in ipairs({
                { "slam,moving=", { enabled = true } },
                { "slam,moving=true", { enabled = true, moving = 1, enable_moving = true } },
                { "slam,moving=false", { enabled = true, moving = 0, enable_moving = true } },
                { "slam,enabled=false", { enabled = false } },
                { "slam,enabled=0", { enabled = false } },
                { "slam,enabled=true", { enabled = true } },
                { "slam,enabled=1", { enabled = true } },
                { "slam,use_off_gcd=true,use_while_casting=false", { enabled = true, use_off_gcd = 1 } },
                {
                    "slam,cycle_targets=true,other_target=true,only_cwc=1",
                    { enabled = true, cycle_targets = 1, other_target = 1, only_cwc = 1 },
                },
                { "slam,cycle_targets=false,only_cwc=false", { enabled = true, cycle_targets = 0 } },
                { "slam,only_cwc=rage>1", { enabled = true, only_cwc = "rage>1" } },
            }) do
                c[2].action = "slam"
                local e, text = line(c[1])
                assert.are.same(c[2], e, c[1])
                assert.are.same(c[2], (line(text)), text)
            end
            for _, key in ipairs({ "hold_off_gcd", "reset_on_target_change", "wait_on_ready", "refresh", "pure" }) do
                local e = line("slam," .. key .. "=true")
                assert.are.equal("1", e[key], key)
                assert.are.equal("0", (line("slam," .. key .. "=false"))[key], key)
            end
            local e = line("strict_sequence,name=y,start_on_first=true,allow_skip=false:slam")
            assert.are.same({ "1", "0", true }, { e.start_on_first, e.allow_skip, e.enabled })
            assert.are.equal("1", (line("variable,name=v,pure=true,value=1")).pure)
        end)

        it("a text that would split its line is written in quotes and reads back (L2434 M4)" .. vm, function()
            local H = boot(WARRIOR, vm)
            local VALUES = {
                "Now, go",
                "(open",
                "shut)",
                "a (b, c)",
                "a; b",
                "a, b; c",
                'say "hi"',
                '"hi"',
                "a: b:slam",
                "x -- y",
                "actions=x",
                "||cffff0000red||r",
                "100%",
                '"Now" go',
                '"Now" go, then',
                ' "Now" go',
                '"Now',
                '""',
                'x"',
                'a "b", c "d": e',
                'x ="a, b"',
                "(a: b -- c)",
            }
            for _, key in ipairs({ "label", "caption", "description", "icon" }) do
                for _, v in ipairs(VALUES) do
                    for _, head in ipairs({ "slam", "sequence" }) do
                        if key == "caption" then
                            v = v:gsub("||", "|")
                        end
                        -- quotes in the condition too: a text must not close at one of them
                        local e = { action = head, [key] = v, criteria = 'settings.mode = "aoe"', enabled = true }
                        if head == "sequence" then
                            e.window_name = "s"
                            e.steps = { { action = "slam", label = "x: y" }, { action = "slam" } }
                        end
                        local text = H.ns.Apl.Unparse({ default = { e } })
                        local got = import(H, text).default
                        if head == "sequence" and key ~= "caption" and key ~= "description" then
                            got[1].enabled = true -- a sequence line takes no label= (E7): refused, not lost
                        end
                        assert.are.same({ e }, got, text)
                    end
                end
            end
            -- a text that opens with a quote and a later one that ends with one are two texts
            local two = { action = "slam", label = '"Now', description = 'it"', enabled = true }
            assert.are.same({ two }, import(H, H.ns.Apl.Unparse({ default = { two } })).default)
            assert.are.equal("Now, go", (line('slam,if=rage>1,label="Now, go"\r')).label:gsub("\r", ""))
            -- quotes round a plain value, as SimC writes a name, are no part of it
            assert.are.equal(
                "t0",
                import(H, 'actions=call_action_list,name="t0"\nactions.t0=slam\n').default[1].list_name
            )
        end)

        it("what a changed action left on its line does not come back as something else" .. vm, function()
            local Apl = boot(WARRIOR, vm).ns.Apl
            local steps = { { action = "slam" } }
            assert.are.equal("slam,window_name=x", Apl.LineText({ action = "slam", window_name = "x", steps = steps }))
            local e = line(Apl.LineText({ action = "call_action_list", name = "old", list_name = "default" }))
            assert.are.equal("default", e.list_name)
            e = line(Apl.LineText({ action = "slam", target_if = "rage>1", cancel_if = "rage>2" }))
            -- no condition, as it was; a lone cancel_if does nothing in the engine, and Import would make it interrupt_if
            assert.are.same(
                { criteria = "", target_if = "rage > 1" },
                { criteria = e.criteria, target_if = e.target_if }
            )
            assert.is_nil(e.interrupt_if)
            assert.is_nil(e.cancel_if)
            e = line(Apl.LineText({ action = "slam", interrupt_if = "rage>1", cancel_if = "rage>2" }))
            assert.are.same({ "rage>1", "rage>2" }, { e.interrupt_if, e.cancel_if })
            assert.is_nil((line(Apl.LineText({ {} }))).action)
        end)

        it("named exceptions: heroism and bloodlust come back off, `==` as `=`" .. vm, function()
            -- the importer switches these two off unless the text says enabled=1; neither is an ability of this client, so the
            -- line does nothing either way. `==` and `=` compile to the same comparison
            local H = boot(WARRIOR, vm)
            assert.is_false(
                import(H, H.ns.Apl.Unparse({ default = { { action = "heroism", enabled = true } } })).default[1].enabled
            )
            assert.is_true((line("heroism,enabled=1")).enabled)
            for _, name in ipairs({ "heroism", "bloodlust" }) do
                assert.is_nil(rawget(H.Hekili.Class.abilities, name))
            end
            local convert = H.Hekili.Scripts.ConvertScript
            local two = convert({ action = "slam", criteria = "rage==30" }, true, "x:default:1").Lua
            assert.are.equal(convert({ action = "slam", criteria = "rage=30" }, true, "x:default:1").Lua, two)
            assert.are.equal("rage = 30", criteria("rage==30"))
        end)

        it("entries made with the options' button and setters mean the same after Unparse and Import" .. vm, function()
            local H = boot(WARRIOR, vm)
            local Hk, pack = H.Hekili, H.Hekili.DB.profile.packs[H.PACK]
            local saved = pack.lists
            -- (an empty precombat list would gain the importer's switched-off Wait)
            pack.lists = {
                default = { { action = "slam", enabled = true } },
                precombat = { { action = "wait", enabled = false } },
            }
            Hk:LoadScripts()
            local LINES = {
                {
                    action = "heroic_strike",
                    criteria = "rage>30&(buff.battle_stance.up|rage%7=1)",
                    use_off_gcd = true,
                    focus = 2,
                },
                { action = "heroic_strike", criteria = "rage > 30\n  & rage < 90 -- not at the cap" },
                { action = "slam", enable_moving = true },
                { action = "slam", enable_moving = true, moving = 1, line_cd = "2.5", enabled = false },
                {
                    action = "slam",
                    label = "Now, go",
                    label_if = "rage>50",
                    icon = "136006",
                    caption = "a, b; c",
                    description = "x||y, z",
                },
                { action = "cleave", cycle_targets = true, max_cycle_targets = "3", only_cwc = true },
                { action = "variable", var_name = "v", op = "max", value = "rage/2", value_else = "0" },
                { action = "call_action_list", list_name = "precombat", strict = true, strict_if = "rage>1" },
                { action = "pool_resource", for_next = true, extra_amount = "10" },
                { action = "wait", sec = "cooldown.slam.remains", criteria = "" },
                {},
            }
            for _, o in ipairs(LINES) do
                local _, at = G.pressPlus(H, H.PACK, "default")
                local function set(k, v)
                    Hk:SetPackOption({ "packs", H.PACK, "lists", "entry", k }, v)
                end
                set("actionID", ("%04d"):format(at))
                if o.action then
                    set("action", o.action)
                end
                for k, v in pairs(o) do
                    if k ~= "action" then
                        set(k, v)
                    end
                end
            end
            local mine = pack.lists
            local again = import(H, H.ns.Apl.Unparse(mine))
            pack.lists = saved
            assert.are.equal(dump(again), dump(import(H, H.ns.Apl.Unparse(again))))
            assert.are.equal(#LINES + 1, #again.default)
            -- the compiled text, spaces, comments and a number's string form apart
            local function lua(lists)
                local out = {}
                for l in compile(H, lists):gmatch("[^\n]+") do
                    if
                        l:match("^%.Lua =")
                        or l:match("^%.ModEmulates")
                        or l:match("^%[script")
                        or l:match("^%.Error")
                    then
                        l = l:gsub("%-%- not at the cap", "")
                            :gsub("\\n", "")
                            :gsub("%s", "")
                            :gsub("safebool(%b())", "%1")
                        out[#out + 1] = l:gsub("%((%d)%)", "%1")
                    end
                end
                return out
            end
            local want, got = lua(mine), lua(again)
            Hk:LoadScripts()
            assert.is_true(#want > 20, table.concat(want, "\n"))
            assert.are.same(want, got)
        end)

        -- `text` in the Source box, then the options' Import button; the lists it makes
        local function button(text)
            local H = boot(WARRIOR, vm)
            H.Hekili:EmbedPackOptions()
            local p = H.Hekili.DB.profile.packs[H.PACK]
            local saved, profile, date, warnings = p.lists, p.profile, p.date, p.warnings
            p.lists, p.profile = {}, text
            local seen = {}
            local function find(t, name)
                if type(t) ~= "table" or seen[t] then
                    return
                end
                seen[t] = true
                if type(t[name]) == "table" then
                    return t[name]
                end
                for _, v in pairs(t) do
                    local r = find(v, name)
                    if r then
                        return r
                    end
                end
            end
            local node = find(H.Hekili.Options.args.packs, H.PACK)
            seen = {}
            find(node, "reimport").func()
            local got = p.lists
            p.lists, p.profile, p.date, p.warnings = saved, profile, date, warnings
            H.Hekili:LoadScripts()
            return got, H
        end

        it("the Import button keeps quotes inside a condition or a label" .. vm, function()
            local got = button(
                'actions=slam,label=say "hi",if=settings["x"]=1\nactions+=/call_action_list,name="t0"\n'
                    .. 'actions+="/slam,if=rage>1"\nactions.t0="slam"\n'
                    .. 'actions+=/slam,if=rage>2", "copied out of source code\n'
            )
            assert.are.same({
                { action = "slam", label = 'say "hi"', criteria = 'settings["x"] = 1', enabled = true },
                { action = "call_action_list", list_name = "t0", enabled = true },
                { action = "slam", criteria = "rage > 1", enabled = true },
                { action = "slam", criteria = "rage > 2", enabled = true },
            }, got.default)
            assert.are.same({ { action = "slam", enabled = true } }, got.t0)
        end)

        it("the Import button reads quoted lines and conditions as it did when it dropped every quote" .. vm, function()
            for _, c in ipairs({
                { 'actions=slam,if="rage>1" ', "rage > 1" },
                { 'actions=slam,if= "rage>1"', "rage > 1" },
                { 'actions=slam,if= "min(rage,5)>1" ,use_off_gcd=1', "min ( rage,5 ) > 1" },
                { 'actions=slam,if=("rage>1")', "( rage > 1 )" },
                { 'actions=slam,if=!"rage>1"', "! rage > 1" },
                { 'actions=slam,if="rage>1"&"rage<5"', "rage > 1 & rage < 5" },
                { 'actions=slam,if="rage>1"&settings.mode="aoe"', 'rage > 1 & settings.mode = "aoe"' },
                { 'actions=slam,if="settings["x"]=1"', 'settings["x"] = 1' },
                { 'actions=slam,if="rage>1" -- note', "rage > 1" },
                { 'actions=slam,if="rage>1"\r', "rage > 1" },
                { "actions=slam,if='rage>1'", "rage > 1" },
                { "actions=slam,if='\"rage>1\"'", "rage > 1" },
                { 'actions=slam,if=rage>="30"', "rage >= 30" },
                -- beside a number, or a number itself: no string, which would never be equal
                { 'actions=slam,if=rage!="30"', "rage != 30" },
                { 'actions=slam,if="rage"!=30', "rage != 30" },
                { 'actions=slam,if="buff.battle_stance.up"!=1', "buff.battle_stance.up != 1" },
                { 'actions=slam,if=rage="30"', "rage = 30" },
                { 'actions=slam,if="rage"=30', "rage = 30" },
                { 'actions=slam,if="30"=rage', "30 = rage" },
                { 'actions=slam,if=30!="rage"&time="-1.5"', "30 != rage & time = - 1.5" },
                { 'actions=slam,if=settings.mode="aoe"', 'settings.mode = "aoe"' },
                { 'actions=slam,if=settings.x2!="aoe"|"st"=settings.y', 'settings.x2 != "aoe" || "st" = settings.y' },
                { 'actions=slam,if=settings["30"]', 'settings["30"]' },
                { 'actions=slam,if=settings["x"]>1", "copied', "settings[x] > 1" }, -- three quotes: none can be trusted
                { '"actions=slam,if=rage>1"', "rage > 1" },
                { '"actions+=/slam,if=settings["x"]=1"', 'settings["x"] = 1' },
                { ' actions="slam,if=rage>1"', "rage > 1" },
                { '+actions="/slam,if=rage>1"', "rage > 1" },
                { 'actions.x-y="slam,if=rage>1"', "rage > 1", "x-y" },
                { 'actions="slam",if="rage>1"', "rage > 1" },
                { 'actions="slam",if=settings["x"]="a"', 'settings["x"] = "a"' },
                { 'actions=slam,if="rage>1,label="b"', "rage > 1" },
                { 'actions=slam,label="Now" go,if="rage>1"', "rage > 1" },
            }) do
                local got = button(c[1] .. "\n")[c[3] or "default"][1]
                assert.are.equal(c[1]:find('label="b"') and "b" or got.label, got.label, c[1])
                assert.are.same({ "slam", c[2], true }, { got.action, got.criteria, got.enabled }, c[1])
            end
            local got = button("\"# Go\"\nactions=slam,label=\"Now, go\" ,foo=x='a'|'b',if=rage>1\n").default[1]
            assert.are.same({
                action = "slam",
                description = "Go",
                label = "Now, go",
                foo = "x='a'||'b'",
                criteria = "rage > 1",
                enabled = true,
            }, got, "a quoted comment line; a blank after a quoted value; an option Hekili does not know")
            -- anything in quotes that no comparison and no index reads: the same as without the quotes, never a string
            local PARTS = { "rage>1", "rage<5", '"', '"', '"', " ", "&", "|", "!", "(", ")", "'", "'" }
            local convert = boot(WARRIOR, vm).Hekili.Scripts.ConvertScript
            local seed, n = 11, 0
            for _ = 1, 4000 do
                local t = {}
                for k = 1, 7 do
                    seed = (seed * 16807) % 2147483647
                    t[k] = PARTS[seed % #PARTS + 1]
                end
                local s = table.concat(t)
                local _, apostrophes = s:gsub("'", "")
                local bare = s:gsub("['\"]", "")
                -- (two `|` that only a quote parts are two ors, an error either way)
                if apostrophes % 2 == 0 and s ~= bare and bare:find("%S") and not bare:find("| *|") then
                    n = n + 1
                    local e = line("slam,if=" .. s)
                    assert.are.equal((line("slam,if=" .. bare)).criteria, e.criteria, s)
                    assert.is_nil((tostring(convert(e, true, "x:default:1").Lua):find("['\"]")), s)
                end
            end
            assert.is_true(n > 1000, n)
        end)

        it("quotes in a stored condition are written so that they read back" .. vm, function()
            for _, c in ipairs({
                '"aoe" = settings.mode || settings.mode = "st"',
                '"aoe" != settings.mode',
                'settings["a,b"] = 1',
                'settings["a: b (c"] = 1 & settings.mode != "x, y"',
                "settings['a,b'] = 1",
            }) do
                for _, key in ipairs({ "criteria", "value" }) do
                    -- the last two hold a lone quote, which must not pair with one of the condition's
                    for _, label in ipairs({ '"a" b', '"Now', 'x ="b' }) do
                        local e = { action = "slam", [key] = c, label = label }
                        local got, text = line(boot(WARRIOR, vm).ns.Apl.LineText(e))
                        assert.are.same({ c, label }, { got[key], got.label }, text)
                    end
                end
            end
        end)
    end)
end

-- once per VM: make test's LuaJIT pass runs the first, its PUC pass (`--tags=puc`) the second
body(" #puc")
body("")
