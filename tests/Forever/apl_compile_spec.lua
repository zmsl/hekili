-- tests/Forever/apl_compile_spec.lua (L2409 lane CORE-COND; C2 review I3, I4, CF4, CF11, N2, N4): condition texts that
-- did not load, or loaded and raised in play, through the real ConvertScript and CheckScript. That the shipped lines did
-- not change is apl_golden_spec's and apl_variants_spec's.
local G = require("Forever.helpers.apl_golden")

-- runs `f( ... )`: did it end within LIMIT VM instructions (the longest shipped line takes far fewer), so that an endless
-- loop is a failure here and not a stuck run? Then pcall's own results. The flag, not the error, says it: the compiler
-- runs its terms under pcall, which would swallow the error. A compiled LuaJIT trace calls no hook: compiler off.
local LIMIT, STEP = 5e7, 1e5
local function ends(f, ...)
    local jit, steps, over = rawget(_G, "jit"), 0, false
    local compiling = jit and jit.status()
    if compiling then
        jit.off()
        jit.flush()
    end
    debug.sethook(function()
        steps = steps + 1
        if steps * STEP > LIMIT then
            over = true
            error("no end in sight")
        end
    end, "", STEP)
    local ok, got = pcall(f, ...)
    debug.sethook()
    if compiling then
        jit.on()
    end
    return not over, ok, got
end

local function body(vm)
    local H, st, S
    lazy_setup(function()
        H = G.boot("WARRIOR")
        st, S = H.Hekili.State, H.Hekili.Scripts
    end)

    -- `text` as an entry's condition; its script, and what it logged
    local ID = "compile:default:1"
    local function convert(text)
        local keys = H.Hekili.ErrorKeys
        local n = 0
        for _, k in ipairs(keys) do
            n = n + H.Hekili.ErrorDB[k].n
        end
        S.DB[ID] = nil
        S.DB[ID] = S.ConvertScript({ action = "wait", criteria = text }, true, ID)
        for _, k in ipairs(keys) do
            n = n - H.Hekili.ErrorDB[k].n
        end
        return S.DB[ID], -n
    end
    -- the condition's answer with the pool at `rage`
    local function at(rage)
        st.rage.actual, st.rage.actual_lo, st.rage.actual_hi = rage, rage, rage
        st.rage.fcount = 0
        assert.are.equal(rage, st.rage.current)
        return S:CheckScript(ID)
    end
    -- { [text] = { [rage] = answer } }: each loads, logs nothing and answers so
    local function answers(cases)
        for text, want in pairs(cases) do
            local s, logged = convert(text)
            assert.is_nil(s.Error, text .. " -> " .. tostring(s.Emulated) .. ": " .. tostring(s.Error))
            assert.are.equal(0, logged, text .. " logged " .. tostring(H.Hekili.ErrorKeys[#H.Hekili.ErrorKeys]))
            for rage, yes in pairs(want) do
                local ok, got = pcall(at, rage)
                assert.is_true(ok, text .. " -> " .. s.Emulated .. " at " .. rage .. " rage: " .. tostring(got))
                assert.are.equal(yes, got, text .. " -> " .. s.Emulated .. " at " .. rage .. " rage")
            end
        end
    end

    it("a resource on both sides of one operator is its value on both (CF9)" .. vm, function()
        answers({
            ["30<=rage&rage<=60"] = { [20] = false, [40] = true, [70] = false },
            ["30<=rage|rage<=10"] = { [5] = true, [20] = false, [40] = true },
            ["rage*0<rage&rage<50"] = { [40] = true, [60] = false },
            ["30<=rage&rage=40"] = { [30] = false, [40] = true }, -- never raised: `rage` the table was never 40
            ["10<rage&rage<50|60<rage&rage<90"] = { [5] = false, [40] = true, [55] = false, [70] = true },
        })
        assert.are.equal("30<=rage.current and rage.current<=60", convert("30<=rage&rage<=60").Emulated)
        -- a name that holds the word, a field of it and a quoted one stay as they are
        assert.are.equal(
            "x.rage>rage_x and rage.max>rage.current and settings.x=='rage'",
            S.SimToLua("x.rage>rage_x&rage.max>rage&settings.x='rage'")
        )
        assert.are.equal(
            "'rage x'~='x rage' and x['rage']>x[rage] and rage['max']>rage.current",
            S.SimToLua("'rage x'!='x rage'&x['rage']>x[rage]&rage['max']>rage")
        )
    end)

    it("a minus right after an operator is the number's sign (CF4)" .. vm, function()
        answers({
            ["rage>-1"] = { [0] = true, [40] = true },
            ["rage<-1"] = { [0] = false },
            ["rage=-1"] = { [0] = false },
            ["-rage<-30&rage>-1"] = { [30] = false, [31] = true },
            ["rage*-1<-30"] = { [30] = false, [31] = true },
            ["100+-rage>50"] = { [40] = true, [60] = false },
            ["-100/-rage>4"] = { [20] = true, [30] = false },
            ["rage>-settings.none"] = { [0] = false, [1] = true }, -- a setting with no value is 0
            ["rage>5&-rage<-30"] = { [20] = false, [40] = true }, -- `&-`: loaded, and raised above 5 rage
            ["!moving&rage>-1"] = { [0] = true },
        })
        -- its recheck time is a time too: `x--1` was a Lua comment, and took the line's later times with it
        local s = convert("active_enemies>-2&rage>=30")
        assert.are.equal("0.01+active_enemies+2, rage.timeTo(30)", s.RecheckScript)
        assert.are.equal(2, select("#", s.Recheck()))
        s = convert("!10<=-rage&rage>=30")
        assert.are.equal("0.01+safenum( not (10+rage.current)), rage.timeTo(30)", s.RecheckScript)
        assert.are.equal(2, select("#", s.Recheck()))
        -- a `^` after the signed number still takes the whole comparison, not the number alone
        answers({
            ["rage=-0^buff.battle_shout.up"] = { [0] = true, [40] = false },
        })
        assert.are.equal("rage.current==-5~=moving", convert("rage=-5^moving").Emulated)
        -- a yes/no beside a resource: its recheck times raised, and stopped the suggestions as a condition that raises does
        for _, text in ipairs({
            "moving&!(rage=-5^!moving)",
            "rage>-5=1",
            "!30<rage",
            "!(active_enemies)=rage",
            "rage.lo>=5^time",
            "rage.pct>=!moving",
        }) do
            s = convert(text)
            assert.is_nil(s.Error)
            assert.is_true(pcall(at, 20))
            assert.is_true(pcall(s.Recheck), text .. " -> " .. s.RecheckScript)
        end
        -- the ways that worked, word for word
        for text, lua in pairs({
            ["rage>(-1)"] = "rage.current>(-1)",
            ["rage>=-1"] = "rage.current>=-1",
            ["rage!=-1"] = "rage.current~=-1",
            ["-1<rage"] = "-1<rage.current",
            ["rage>5-3"] = "rage.current>5-3",
            ["rage>-5^moving"] = "rage.current>-safenum(5~=moving)",
            ["rage=-(5^moving)"] = "rage.current==-safenum(5~=moving)",
        }) do
            assert.are.equal(lua, convert(text).Emulated)
        end
    end)

    it("floor( ), ceil( ) and abs( ) as a yes/no, and round something that is no number yet (CF11)" .. vm, function()
        answers({
            ["floor(rage)"] = { [0] = false, [40] = true },
            ["floor(rage/30)&rage<70"] = { [20] = false, [40] = true, [80] = false },
            ["!ceil(rage/30)"] = { [0] = true, [10] = false },
            ["rage>5&abs(rage-40)"] = { [20] = true, [40] = false }, -- loaded, and raised above 5 rage
            ["floor(settings.none)"] = { [0] = false },
            ["floor(settings.none)>=0"] = { [0] = true },
            ["ceil(settings.none)=0"] = { [0] = true },
            ["rage>abs(settings.none)+5"] = { [5] = false, [6] = true },
            ["floor(moving)|rage>5"] = { [0] = false, [40] = true },
        })
        -- the ways that worked, word for word
        for text, lua in pairs({
            ["floor(rage)>2"] = "floor(rage.current)>2",
            ["2=ceil(rage%7)"] = "2==ceil(rage.current%7)",
            ["min(rage,5)"] = "safebool(min(rage.current,5))",
        }) do
            assert.are.equal(lua, convert(text).Emulated)
        end
    end)

    it(
        "`<?` and `>?` with a `!=` after them, and the condition check says nothing of it (C2 re-review N2, N4)" .. vm,
        function()
            local cases = {
                ["5<?rage!=5"] = { [0] = false, [5] = false, [40] = true },
                ["rage<?30!=30"] = { [20] = false, [30] = false, [40] = true },
                ["100>?rage!=100"] = { [40] = true, [100] = false },
                ["100>?rage ~= 40"] = { [40] = false, [50] = true },
                ["30!=rage<?10"] = { [30] = false, [40] = true },
                ["rage>5&10<?rage!=40|rage=3"] = { [3] = true, [5] = false, [20] = true, [40] = false },
                ["!(5<?rage!=5)"] = { [0] = true, [40] = false },
                ["5<?settings.none!=5"] = { [0] = false }, -- loaded before
            }
            answers(cases)
            for text in pairs(cases) do
                assert.are.same({}, (H.ns.Apl.Condition.Check(text)), text)
            end
            -- `^` binds looser: (5<?2)^moving
            assert.are.equal("max(5,2)~=moving", convert("5<?2^moving").Emulated)
        end
    )

    it("a line break or a tab reads as a space anywhere between two words or signs (I3)" .. vm, function()
        local NO, YES = { [40] = false }, { [40] = true }
        answers({
            ["rage>5&\n!moving"] = YES,
            ["\n!moving"] = YES,
            ["(rage)\n>5"] = YES,
            ["(rage)\n+5>50"] = NO,
            ["(rage>5)\t&\r\n!(rage>30)"] = NO,
            ["rage>5\n|moving"] = YES, -- loaded before, but its debug text did not: a warning
            -- these loaded, with another answer than on one line: no rage was yes, and `rage*0-2`
            ["(rage)\n&time>=0"] = { [0] = false, [40] = true },
            ["rage*\n-2<0"] = { [0] = false, [40] = true },
            ["-- when to press\n!moving"] = YES,
            ["-- when to press\n(rage>5)"] = YES,
        })
        -- the same line with a space for each break: the same Lua, the same recheck times
        local WORDS = {
            "rage",
            "time",
            "5",
            "- 5",
            "floor( rage )",
            "buff.battle_shout.remains",
            "settings.none",
            "active_enemies",
        }
        local SIGNS =
            { "&", "|", "||", ">", ">=", "<", "=", "!=", "+", "-", "*", "/", "%", "<?", "& !", "| !", "& (", ") |" }
        local BREAKS = { "\n", " \n", "\n  ", "\t", "\r\n", "\n\n", " -- don't & (hold)! > 3\n" }
        local x, n = 20261221, 0
        local function r(k) -- helpers/apl_golden.lua's generator: the same numbers on both VMs
            x = x * 16807 % 2147483647
            return x % k + 1
        end
        local function compiled(text)
            local script, logged = convert(text)
            return {
                lua = script.Emulated:gsub("%s", ""),
                recheck = (script.RecheckScript or ""):gsub("%s", ""),
                loads = not script.Error,
                warned = logged ~= 0,
            }
        end
        for _ = 1, 400 do
            local spaced, broken, depth = "", "", 0
            local function put(sign)
                for c in sign:gmatch("%S+") do
                    spaced = spaced .. c .. " "
                    broken = broken .. c .. (r(2) == 1 and BREAKS[r(#BREAKS)] or " ")
                end
            end
            for i = 1, 2 + r(4) do
                if i > 1 then
                    local sign = SIGNS[r(#SIGNS)]
                    if sign == "& (" then
                        depth = depth + 1
                    elseif sign == ") |" then
                        sign = depth > 0 and sign or "|"
                        depth = math.max(depth - 1, 0)
                    end
                    put(sign)
                end
                put(WORDS[r(#WORDS)])
            end
            for _ = 1, depth do
                put(")")
            end
            convert(spaced) -- some warnings come once
            local want, got = compiled(spaced), compiled(broken)
            assert.are.same(want, got, broken)
            n = n + (want.loads and 1 or 0)
        end
        assert.is_true(n > 200, n)
    end)

    it("a comment on any line is no part of the condition, nor of its recheck times (review I1)" .. vm, function()
        local plain = "rage>=20&buff.battle_shout.remains<3"
        local cases = {
            { "-- keep it up\n-- in the fight\n" .. plain, plain },
            { "rage>=20\n-- hold!\n&buff.battle_shout.remains<3", plain },
            { "rage>=20& -- only at 3+\nbuff.battle_shout.remains<3", plain },
            { "rage>=20&-- don't -- can't\r\n-- won't\r\nbuff.battle_shout.remains<3 -- note\r\n", plain },
            { plain .. "\n  -- the last line", plain },
            { plain .. " -- at the end", plain },
        }
        for _, case in ipairs(cases) do
            local want = convert(case[2]).RecheckScript
            local s, logged = convert(case[1])
            assert.is_nil(s.Error, case[1])
            assert.are.equal(want, s.RecheckScript, case[1])
            assert.are.equal(0, logged, case[1])
            for _, rage in ipairs({ 0, 20, 40 }) do
                assert.are.equal(rage >= 20, at(rage), case[1])
                assert.is_true(pcall(s.Recheck), case[1] .. " -> " .. s.RecheckScript)
            end
        end
        -- in quotes it is none
        local q = convert("settings.x='a --b'|(rage\n>=5&time>=0) -- note")
        assert.are.equal("settings.x=='a--b' or (rage.current>=5 and time>=0)", q.Emulated) -- its space goes, as ever
        assert.are.equal("rage.timeTo(5), 0-time", q.RecheckScript)
        assert.is_truthy(q.Elements["rage.current"])
        assert.are.equal('settings.x=="a--b"', convert('settings.x="a --b"').Emulated)
        -- a variable's three texts are one for its recheck: a comment ends with its own
        local v = {
            action = "variable",
            var_name = "v",
            criteria = "rage>=20 -- a",
            value = "time>5--b",
            value_else = "rage>7 -- c",
        }
        local s = S.ConvertScript(v, true, ID)
        assert.are.equal("rage.timeTo(20), (5+0.01)-(time), 0.01+rage.timeTo(7), rage.timeTo(1+(7))", s.RecheckScript)
        assert.is_true(pcall(s.Recheck))
        -- right after a number or a name it is none (Lua's own reading of it stands), and a comment alone is no condition
        for _, text in ipairs({ "rage--1>5", "rage--1\n>5", "-- rage>5", "-- a\n-- b", "-- a\n" }) do
            assert.is_truthy(convert(text).Error, text)
        end
    end)

    it("an unfinished `<?` or `>?` ends in an error, not in an endless loop (review N1)" .. vm, function()
        assert.is_false((ends(pcall, function()
            while true do
            end
        end)))
        for _, op in ipairs({ "<?", ">?" }) do
            for _, text in ipairs({ "rage" .. op, "rage" .. op .. "- -5", "5" .. op .. " -- to do", op .. "5", op }) do
                local ended, ok, s = ends(convert, text)
                assert.is_true(ended, text)
                assert.is_true(ok, text .. ": " .. tostring(s))
                assert.is_truthy(s.Error, text)
            end
            local node = { action = "variable", var_name = "v", value = "rage" .. op .. "- -5" }
            local ended, ok, s = ends(S.ConvertScript, node, true, ID)
            assert.is_true(ended, node.value)
            assert.is_true(ok, tostring(s))
            assert.is_nil(s.Modifiers.value)
            assert.is_string(s.Modifiers["error:value"])
        end
    end)

    it("`<?` and `>?` beside a bracket with a sum or a `!=` in or after it" .. vm, function()
        answers({
            ["(rage)+5<?30>30"] = { [20] = false, [26] = true },
            ["2*(rage)-10>?50<50"] = { [20] = true, [40] = false },
            ["0<?(rage!=5)=1"] = { [5] = false, [40] = true },
            ["0<?(rage!=5&rage<50)>0"] = { [5] = false, [40] = true, [60] = false },
            ["!(moving)<?0=1"] = { [0] = true },
            ["(0<?rage)^moving"] = { [0] = false, [40] = true }, -- `^` has a yes/no on both sides: a number is never equal to one
        })
        for text, lua in pairs({
            ["rage<?5<?30>9"] = "max(safenum(max(safenum(rage.current),5)),30)>9", -- a chain, to its end
            ["(5<?rage)^moving"] = "(safebool(max(5,safenum(rage.current))))~=moving",
            ["rage^5<?3"] = "rage.current~=max(5,3)",
        }) do
            assert.are.equal(lua, convert(text).Emulated)
        end
    end)

    -- each loaded with another meaning, or was an error or a raise in play (L2490; core-cond-report.md doubt 1, review 4 M1)
    it("`<?` and `>?` take the sides the condition tree has" .. vm, function()
        answers({
            ["settings.none+5<?2>4"] = { [0] = true }, -- the 2 was lost
            ["rage-(active_enemies)<?5>4"] = { [0] = true, [40] = true }, -- rage-max(1,5)
            ["5<?floor(rage/30)>1"] = { [0] = true, [100] = true }, -- max(5,floor(rage)/30)
            ["2>?min(rage,30)>1"] = { [0] = false, [40] = true }, -- min(2,rage,30), by chance the same
            ["5>?min(1,2)+rage>5"] = { [0] = false, [5] = true }, -- min(5,1,2)+rage
            ["@(0-rage)<?5>4"] = { [0] = true, [40] = true }, -- the 5 was lost
            ["5<?(rage>3)>4"] = { [0] = true, [40] = true }, -- raised in play
            ["rage<?-5>-1"] = { [0] = true }, -- max(rage,0)-5
            ["min(rage,5)<?3>4"] = { [0] = false, [40] = true }, -- "minmax(": no such function
            ["5<?rage>?30>=10"] = { [0] = false, [20] = true }, -- "maxmin("
            ["5>?rage<?30>=30"] = { [0] = true, [40] = true }, -- min(5,rage,30)
            ["2>?floor((2>=active_enemies)-1>?rage)<=0"] = { [0] = true, [40] = true }, -- M1
            ["0<?(moving&rage)"] = { [0] = false, [40] = false },
            ["(rage<?@settings.none)>5"] = { [0] = false, [40] = true },
            ["(rage<?@(settings.none)>5)|moving"] = { [0] = false, [40] = true },
            ["moving|rage<?0"] = { [0] = false, [40] = true }, -- as a yes/no: 0 was yes
        })
        assert.is_nil(convert("5>?!!(rage)<?rage+rage<1").Error) -- M1: raised at 0 rage (its recheck still logs a warning)
        assert.are.same({ true, false }, { at(0), at(40) })
        -- the recheck: the time to the whole right side (it was max(remains-3,gcd)) and `<=`'s pad (L2374), and none of these raises
        assert.are.equal(
            "buff.battle_shout.remains+0.0000001-max(3,safenum(gcd.max))",
            convert("buff.battle_shout.remains<=3<?gcd").RecheckScript
        )
        for _, text in ipairs({
            "((active_enemies))+0<?(action.execute.known)>?2.5>?15%7>2.5+time|!moving",
            "30>?!(!(rage>20)<?5)+rage.deficit<0",
        }) do
            local s = convert(text)
            assert.is_nil(s.Error, text)
            assert.is_true(pcall(s.Conditions), text)
            assert.is_true(pcall(s.Recheck), text .. " -> " .. tostring(s.RecheckScript))
        end
        -- in quotes it is no operator; and what the tree cannot read is an error here too, and logs only that
        assert.are.equal("settings.x=='a<?b'", convert("settings.x='a<?b'").Emulated)
        for _, text in ipairs({ "@rage<?5>3", "min(!moving,5<?rage)", "5<?(rage)(2)", "5<?rage- -5" }) do
            assert.is_truthy(convert(text).Error, text)
            assert.are.equal("error", H.ns.Apl.Condition.Check(text)[1].severity, text)
        end
    end)

    it("an argument of min( ) and max( ) is the number it has to be, and `a=5=b` is read" .. vm, function()
        answers({
            ["max(moving-1,2)>1"] = { [0] = true }, -- an error: arithmetic on a yes/no
            ["max((rage>3)+1,1)>1"] = { [0] = false, [40] = true },
            ["min(rage>3,5)<2"] = { [0] = false, [40] = true }, -- a yes is 1 (it raised beside the 5), a no is left out as ever
            ["max(moving,rage-50)<0"] = { [0] = true, [40] = true }, -- max( ) leaves a yes/no out: rage-50
            ["max(rage,!moving)=1"] = { [0] = false, [40] = false },
            ["max(1,min(rage,(moving|rage)*2))>1"] = { [0] = false, [40] = true },
            ["max(@((moving|rage)-3),!(rage),1)>1"] = { [0] = true, [40] = true }, -- a sign before a bracket stops at it
            ["time>=0&(min(moving,5))"] = { [0] = true },
            ["rage&(floor(((moving))))"] = { [40] = false }, -- raised, as did ceil( ) and abs( )
            ["!rage|(abs(floor((moving))))"] = { [0] = true, [40] = false },
            ["max(@(moving),rage)>1"] = { [0] = false, [40] = true },
            ["max(time&rage,0)>1"] = { [0] = false, [40] = true }, -- the rage, not a yes
            ["rage=0=(rage<5)"] = { [0] = true, [40] = true }, -- the second `=` stayed one: a syntax error
            ["moving=5=moving"] = { [0] = true },
        })
    end)

    -- each as it was before `<?` and `>?` were mended (review 1 of MINMAX: C1, C2, I2, I3), but the last group
    it("in a calculation and in min( ) and max( ) `&` and `|` give the number" .. vm, function()
        answers({
            ["rage>=(moving&40|5)"] = { [0] = false, [5] = true, [40] = true },
            ["rage<=(active_enemies>0&40|5)"] = { [5] = true, [40] = true, [60] = false },
            ["rage<30-(!moving&15|0)"] = { [10] = true, [20] = false },
            ["rage>=((moving&40|5))"] = { [0] = false, [5] = true }, -- also in doubled brackets, and beside `=`
            ["rage>=(((!moving&40)|5))"] = { [5] = false, [40] = true },
            ["rage=((moving&40|5))"] = { [5] = true, [40] = false },
            ["min((!moving&rage),(moving&5))>=4"] = { [0] = false, [5] = true }, -- the Wrack line's shape
            ["moving=(active_enemies&rage)"] = { [0] = true, [40] = false }, -- beside a yes/no it is one
            ["min(settings.none,5)>4"] = { [0] = true }, -- what has no value is left out
            ["max(settings.none,0-5)<0"] = { [0] = true },
            ["rage>=min(settings.none,50)"] = { [40] = false, [60] = true },
            ["min(variable.none,5)<1"] = { [0] = true }, -- a variable nobody set is 0
            ["9<@(max(rage,5))"] = { [0] = false, [40] = true },
            ["5<@(floor(rage))"] = { [0] = false, [40] = true },
            ["(@(rage<?5))>9"] = { [0] = false, [40] = true },
            ["1<(@(abs(rage)))"] = { [0] = false, [40] = true },
            ["(rage>5^!moving)&active_enemies>0"] = { [0] = true, [40] = false }, -- (rage>5)^!moving
            ["active_enemies>0&((rage>5^!moving))"] = { [0] = true, [40] = false },
            -- these were wrong or raised
            ["5<?rage*2>9"] = { [0] = true, [5] = true }, -- max(5,rage)*2
            ["min(action.execute.known,5)=1"] = { [0] = true },
        })
        for text, want in pairs({
            ["(rage>5^!moving)&active_enemies>0"] = { true, false },
            ["!!action.execute.known/2"] = { 0.5, 0.5 } --[[ (not not x)/2 ]],
        }) do
            local value = S.ConvertScript({ action = "wait", value = text }, true, ID).Modifiers.value
            for i, rage in ipairs({ 0, 40 }) do
                at(rage)
                assert.are.equal(want[i], value(), text .. " at " .. rage)
            end
        end
        -- the engine's own, as a yes/no variable meets them
        assert.are.same(
            { 1, 5, 5, 1, 0 },
            { st.min(true, 5), st.min(false, 5), st.max(true, 5), st.min(true), st.min() }
        )
    end)

    -- MINMAX review 2, Important 1: the 40 was read as a yes, so as 1
    it("in a calculation a number behind `&` in its own bracket keeps its number too" .. vm, function()
        answers({
            ["rage>=((moving&40)|5)"] = { [0] = false, [5] = true },
            ["rage>=((!moving&40)|5)"] = { [5] = false, [40] = true },
            ["rage<30-((!moving&15)|0)"] = { [10] = true, [20] = false },
            ["rage>=((moving&40)|(!moving&20)|5)"] = { [5] = false, [20] = true },
            ["rage>=((!moving&(moving&40|20))|5)"] = { [5] = false, [20] = true },
            ["rage>=(!moving&(moving&40|20)|5)"] = { [5] = false, [20] = true },
            -- left of an `&` it is a yes/no, so a 0 is a no
            ["rage<(((active_enemies&rage)|moving)&15|0)"] = { [0] = false, [5] = true, [20] = false },
            ["rage<((active_enemies&rage)&15|0)"] = { [0] = false, [5] = true, [20] = false },
            ["rage<30-((debuff.sunder_armor.stack&15)|0)"] = { [20] = true },
            -- beside a `^` too
            ["1<=((active_enemies&rage)^moving)"] = { [0] = false, [5] = true },
            ["1<=(moving^(active_enemies&rage))"] = { [0] = false, [5] = true },
        })
    end)

    it("in a calculation a number behind `!` is a yes/no" .. vm, function()
        answers({ ["rage>=(!debuff.sunder_armor.stack&15|5)"] = { [5] = false, [15] = true } }) -- no stacks: 15
    end)

    -- old texts players may still have: the Wrack line of our Affliction priority, v0.3.0 to v0.6.2, and two of Hekili's own Druid lines
    it("old shipped lines with a number behind `&` read as they did, on their class" .. vm, function()
        local function known(v)
            return { known = v }
        end
        local function left(v)
            return { remains = v, up = v > 0 }
        end
        local wrack = "min((action.corruption.known&debuff.corruption.remains),"
            .. "(action.bane_of_agony.known&debuff.bane_of_agony.remains))>=4"
        for _, c in ipairs({
            { "WARLOCK", wrack, { known(true), left(5), known(true), left(10) }, true },
            { "WARLOCK", wrack, { known(true), left(3), known(true), left(10) }, false },
            { "WARLOCK", wrack, { known(false), left(0), known(true), left(10) }, true }, -- the one not known is left out
            { "DRUID", "energy.current<30-(buff.clearcasting.up&15|0)", { energy = 20, clear = left(9) }, false },
            { "DRUID", "energy.current<30-(buff.clearcasting.up&15|0)", { energy = 20, clear = left(0) }, true },
            {
                "DRUID",
                "rage.current>=action.maul.spend+(cooldown.mangle_bear.up&action.mangle_bear.spend|0)",
                { rage = 30 },
                false,
            }, -- 15 + 20
            {
                "DRUID",
                "rage.current>=action.maul.spend+(cooldown.mangle_bear.up&action.mangle_bear.spend|0)",
                { rage = 36 },
                true,
            },
        }) do
            local script = G.boot(c[1]).Hekili.Scripts
                .ConvertScript({ action = "wait", criteria = c[2] }, true, "x:default:1")
            local v = c[3]
            local env = setmetatable({
                action = {
                    corruption = v[1],
                    bane_of_agony = v[3],
                    mangle_bear = { spend = 20 },
                    maul = { spend = 15 },
                },
                debuff = { corruption = v[2], bane_of_agony = v[4] },
                buff = { clearcasting = v.clear },
                cooldown = { mangle_bear = { up = true } },
                energy = { current = v.energy },
                rage = { current = v.rage },
            }, { __index = st })
            assert.are.equal(c[4], setfenv(loadstring("return " .. script.Emulated), env)(), script.Emulated)
        end
    end)

    it("the times of `=` beside a bracketed min( ) or max( ) (I4), and of `@( )` round a call" .. vm, function()
        for text, times in pairs({
            ["rage=(min(5,active_enemies*7))&buff.battle_shout.remains<3"] = 2,
            ["buff.battle_shout.remains=(min(5,active_enemies*7))"] = 1,
            ["(@(max(rage-50,5)))>9"] = 1,
        }) do
            local s = convert(text)
            local got = { pcall(s.Recheck) }
            assert.is_true(got[1], text .. " -> " .. tostring(s.RecheckScript))
            assert.are.equal(times, select(2, s.RecheckScript:gsub(", ", "")) + 1, s.RecheckScript)
            assert.is_nil(s.RecheckScript:find("safebool", 1, true), s.RecheckScript)
        end
        -- the arguments of a call that runs are not read for the times (their `&` groups would lose some), those of one that raises are
        assert.is_nil(convert("rage>max(variable.none-1,5)").RecheckScript:find("safenum", 1, true))
        assert.is_truthy(convert("rage>max(moving-1,5)").RecheckScript:find("safenum(moving)", 1, true))
    end)

    it(
        "a number field keeps its old reading: a number beside `&`, `|` or `!` is no yes/no there (L2496)" .. vm,
        function()
            -- each value at 0 and at 7 rage; all but the last group are what they were before `<?` and `>?` were mended
            for text, want in pairs({
                ["rage|time"] = { 0, 7 },
                ["rage&active_enemies"] = { 1, 1 },
                ["!rage"] = { false, false },
                ["!(33.5)|rage"] = { 0, 7 },
                ["((active_enemies&rage))"] = { 0, 7 },
                ["((active_enemies&rage))+1"] = { 1, 8 },
                ["(active_enemies&rage)|moving"] = { false, true }, -- in single brackets beside `|` always a yes/no
                ["((active_enemies&rage))|moving"] = { 0, 7 },
                ["(ceil(rage/2))=4"] = { false, false }, -- a condition reads it right
                ["!(!variable.v<rage)"] = { false, true },
                ["@(moving)-2.5"] = { 2.5, 2.5 },
                ["(min(rage-1,5))=5"] = { false, true },
                ["max(@(moving),rage-1)"] = { 0, 6 },
                ["min(5,(!rage))"] = { 5, 5 }, -- a yes/no is left out
                -- raised or wrong before
                ["(rage>moving)+1"] = { 1, 2 },
                ["max(moving-1,rage)"] = { 0, 7 },
                ["(active_enemies&rage)<?3"] = { 3, 7 },
                ["floor(ceil(rage/2))<?1"] = { 1, 4 },
                ["rage-(active_enemies)<?5"] = { 5, 6 },
            }) do
                local s = S.ConvertScript({ action = "wait", value = text, strict_if = "((moving|rage))" }, true, ID)
                for i, rage in ipairs({ 0, 7 }) do
                    st.rage.actual, st.rage.actual_lo, st.rage.actual_hi, st.rage.fcount = rage, rage, rage, 0
                    assert.are.equal(want[i], s.Modifiers.value(), text .. " at " .. rage)
                    assert.are.equal(rage > 0, s.Modifiers.strict_if()) -- a condition, for all it is compiled as a number is
                end
            end
        end
    )

    it('a line made with "+" and typed in the options means the same (C1)' .. vm, function()
        local Hk, pack = H.Hekili, "Arms (wowsims.com)"
        assert.is_table(rawget(Hk.DB.profile.packs, pack))
        local entry, n = G.pressPlus(H, pack, "default")
        local function set(option, val)
            Hk:SetActionOption({ "packs", pack, "lists", "entry", option }, val)
        end
        local id = pack .. ":default:" .. n
        set("action", "wait")
        for text, want in pairs({
            ["min(rage,5)<?3>4"] = { [0] = false, [40] = true },
            ["((moving&rage))"] = { [0] = false, [40] = false },
            ["((moving|rage))"] = { [0] = false, [40] = true },
        }) do
            set("criteria", text)
            assert.are.equal(text, entry.criteria)
            local script = S.DB[id]
            assert.is_nil(script.Error, text)
            for rage, yes in pairs(want) do
                st.rage.actual, st.rage.actual_lo, st.rage.actual_hi, st.rage.fcount = rage, rage, rage, 0
                assert.are.equal(yes, S:CheckScript(id), text .. " at " .. rage)
            end
        end
        set("sec", "2<?min(rage,5)") -- a number field
        st.rage.actual, st.rage.actual_lo, st.rage.actual_hi, st.rage.fcount = 40, 40, 40, 0
        assert.are.equal(5, S.DB[id].Modifiers.sec())
        table.remove(Hk.DB.profile.packs[pack].lists.default, n)
        Hk:LoadScripts()
    end)

    it("a bracket beside `<?` or `>?` that has no pair yet is an error on its line, not a raise" .. vm, function()
        for _, op in ipairs({ "<?", ">?" }) do
            for _, text in ipairs({
                "rage" .. op .. "(",
                "rage" .. op .. "(5",
                "rage)" .. op .. "5",
                "5" .. op .. "floor(rage",
                "x)-rage" .. op .. "5",
            }) do
                local ended, ok, s = ends(convert, text)
                assert.is_true(ended, text)
                assert.is_true(ok, text .. ": " .. tostring(s))
                assert.is_nil(s.Fault, text) -- the load net caught nothing
                assert.is_truthy(s.Error, text)
            end
        end
    end)

    -- Hekili may compile any text a player is half way through. Every text, all nine classes: hang_sweep.lua of the lane's
    -- report (L2409); here each 25th beginning of what the Warrior ships, and shipped texts with pieces out, doubled,
    -- swapped or put in.
    it("ends for every half-finished text" .. vm, function()
        local shipped, texts, seen = {}, {}, {}
        for _, pack in pairs(H.Hekili.DB.profile.packs) do
            for _, list in pairs(pack.lists) do
                for _, entry in ipairs(list) do
                    local text = entry.criteria
                    if text and #text > 1 and not seen[text] then
                        seen[text] = true
                        shipped[#shipped + 1] = text
                    end
                end
            end
        end
        table.sort(shipped)
        assert.is_true(#shipped > 50, #shipped)
        local n = 0
        for _, text in ipairs(shipped) do
            for i = 1, #text do
                n = n + 1
                if n % 25 == 0 then
                    texts[#texts + 1] = text:sub(1, i)
                end
            end
        end
        local PUT =
            { "<?", ">?", "!", "@", "(", ")", "-", "--", "\n", "'", '"', "[", "^", "&", "|", "=", "%", ",", "floor(" }
        local x = 20261222
        local function r(k)
            x = x * 16807 % 2147483647
            return x % k + 1
        end
        for _ = 1, 400 do
            local bits = {}
            for bit in shipped[r(#shipped)]:sub(1, 200):gmatch("[%w_%.]*[^%w_%.]?") do
                bits[#bits + 1] = bit ~= "" and bit or nil
            end
            for _ = 1, r(4) do
                local i, j, how = r(#bits), r(#bits), r(4)
                if how == 1 and #bits > 1 then
                    table.remove(bits, i)
                elseif how == 2 then
                    table.insert(bits, i, bits[j])
                elseif how == 3 then
                    bits[i], bits[j] = bits[j], bits[i]
                else
                    table.insert(bits, i, PUT[r(#PUT)])
                end
            end
            texts[#texts + 1] = table.concat(bits)
        end
        for i, text in ipairs(texts) do
            local node = i % 2 == 0 and { action = "pool_resource", criteria = text }
                or { action = "variable", var_name = "v", criteria = text, value = text, value_else = text }
            local ended, ok, got = ends(S.ConvertScript, node, true, ID)
            assert.is_true(ended, text)
            assert.is_true(ok, text .. ": " .. tostring(got))
            assert.is_nil(got.Fault, text)
        end
    end)

    it("number options with a minus after a sign are what they were" .. vm, function()
        for text, lua in pairs({
            ["rage--1"] = "rage.current--1", -- Lua's comment: the rage
            ["rage---1"] = "rage.current---1", -- the same, of three
            ["moving--1"] = "moving--1",
            ["rage>-5^moving"] = "rage.current>-5~=moving",
        }) do
            local s = S.ConvertScript({ action = "wait", sec = text }, true, ID)
            assert.are.equal(lua, s.ModEmulates.sec)
            assert.is_function(s.Modifiers.sec)
        end
    end)
end

-- once per VM: make test's LuaJIT pass runs the first, its PUC pass (`--tags=puc`) the second
describe("condition texts the compiler broke", function()
    body("")
end)
describe("condition texts the compiler broke", function()
    body(" #puc")
end)
