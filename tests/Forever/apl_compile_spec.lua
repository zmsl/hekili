-- tests/Forever/apl_compile_spec.lua (L2409 lane CORE-COND; C2 review I3, I4, CF4, CF11, N2, N4): condition texts that
-- did not load, or loaded and raised in play, through the real ConvertScript and CheckScript. That the shipped lines did
-- not change is apl_golden_spec's and apl_variants_spec's.
local G = require("Forever.helpers.apl_golden")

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
        -- the ways that worked, word for word
        for text, lua in pairs({
            ["rage>(-1)"] = "rage.current>(-1)",
            ["rage>=-1"] = "rage.current>=-1",
            ["rage!=-1"] = "rage.current~=-1",
            ["-1<rage"] = "-1<rage.current",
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
end

-- once per VM: make test's LuaJIT pass runs the first, its PUC pass (`--tags=puc`) the second
describe("condition texts the compiler broke", function()
    body("")
end)
describe("condition texts the compiler broke", function()
    body(" #puc")
end)
