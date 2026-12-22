-- tests/Forever/custom_editor_colour_spec.lua (APL editor design V86, lane K2): the old multi-line editor's coloured text,
-- byte for byte, with the caret in it, as the box held it before the colouring library learnt to take another formatter.
-- Rows: tests/Forever/fixtures/custom_editor_colour.txt, made from that code (HEKILI_WRITE_FIXTURE=1 writes them again).
local contract = require("Forever.helpers.kit_contract")

local PATH = "tests/Forever/fixtures/custom_editor_colour.txt"
local TEXTS = {
    "",
    "buff.frenzy.up&!cooldown.kill_command.remains<2",
    "active_enemies>=3|fight_remains<20",
    "a||b",
    "(rage.current+10.5)*2^3%4 ~= .5e-3 -- note\nif x == nil then\nreturn 'a\\'b' .. \"c\"\nend",
    "--[==[ long\ncomment ]==] local t = { [1] = math.max(1, 0xFF), ... } # / ; :",
    "[[string]] combo_points==5 and min(1,2) or select(2,...)",
    "function f()\nfor i=1,2 do\nprint(i)\nend\nend\n",
    "|cff123456old|r colours @ $",
}

describe("HekiliCustomEditor's coloured text", function()
    local C, box, F
    before_each(function()
        C = contract.new()
        C.env.CreateFrame("Slider", "HekiliCustomEditor1ScrollFrameScrollBar", C.env.UIParent)
        C.W.set("GetCursorPosition", function(f)
            return rawget(f, "__caret") or 0
        end)
        C.W.set("SetCursorPosition", function(f, at)
            rawset(f, "__caret", at)
        end)
        F = C.H.ns.lib.Format
        box = C.AceGUI:Create("HekiliCustomEditor").editBox
    end)

    local function run()
        local out = {}
        for _, text in ipairs(TEXTS) do
            for _, indent in ipairs({ false, true }) do
                for caret = 0, #text, 5 do
                    box:SetText(text)
                    rawset(box, "__caret", caret)
                    F.Update(box, indent)
                    out[#out + 1] = ("%d %s %q"):format(rawget(box, "__caret"), tostring(indent), box:GetText(true))
                    box:SetCursorPosition(caret) -- the library's own, from a place in the plain text
                    out[#out + 1] = ("  %d %d"):format(rawget(box, "__caret"), box:GetCursorPosition())
                end
            end
        end
        return table.concat(out, "\n") .. "\n"
    end

    it("is the fixture's, caret and indent included", function()
        local got = run()
        if os.getenv("HEKILI_WRITE_FIXTURE") then
            local f = assert(io.open(PATH, "wb"))
            f:write(got)
            f:close()
        end
        local f = assert(io.open(PATH, "rb"))
        local want = f:read("*a")
        f:close()
        assert.are.equal(want, got)
    end)
end)
