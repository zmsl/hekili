-- tests/Forever/form_proof_spec.lua: the form proof's premise on the REAL packs (L2037). Sources/Forms.lua reads an
-- ability's string `form` as "usable only in that form" and, against a no-form answer, proves that form from a usable
-- answer. An ability usable in more than one form must not declare a string: it declares a choice function (Berserk's,
-- Charge's). A cost that is a function can read the form (Feral Charge pays rage in Bear Form only and spends none in
-- Cat Form, where it is also usable), so such an ability declared with a string form is ambiguous by construction.
local packs = {
    Druid = function()
        return require("Forever.helpers.load_druid").load()
    end,
    Warrior = function()
        return require("Forever.helpers.load_warrior").load()
    end,
}

-- Whether a cost function's source reads a form or stance aura (buff.<x>_form / buff.<x>_stance).
local function readsForm(f)
    if type(f) ~= "function" then
        return false
    end
    local info = debug.getinfo(f, "S")
    local n, text = 0, {}
    for line in io.lines(info.short_src) do
        n = n + 1
        if n >= info.linedefined and n <= info.lastlinedefined then
            text[#text + 1] = line
        end
    end
    local body = table.concat(text, "\n")
    return body:find("buff%.%w+_form") ~= nil or body:find("buff%.%w+_stance") ~= nil
end

describe("form proof set", function()
    for name, load in pairs(packs) do
        it(name .. ": no string `form` on an ability usable in more than one form", function()
            local ambiguous = {}
            for key, a in pairs(load().abilities) do
                if type(a.form) == "string" and readsForm(a.spend) then
                    ambiguous[#ambiguous + 1] = key .. " (form " .. a.form .. ")"
                end
            end
            table.sort(ambiguous)
            assert.are.same({}, ambiguous, name .. ": a proof that can name the wrong form")
        end)
    end

    -- A choice function names a form for the sim's gate (the form it needs now), and Sources/Forms.lua never reads a
    -- function as a proof (it skips every non-string `form`), so Berserk's "cat_form unless Bear is up" cannot prove Cat
    -- in Moonkin, Travel or no form. Its gate must keep naming a form (a nil would open Berserk in every form).
    it("every ability usable in more than one form declares a function, never a proof string", function()
        local druid, warrior = packs.Druid().abilities, packs.Warrior().abilities
        for _, a in ipairs({
            druid.feral_charge,
            druid.berserk,
            warrior.charge,
            warrior.shield_bash,
        }) do
            assert.are.equal("function", type(a.form))
        end
    end)

    it("Feral Charge is not a Bear proof (usable in Cat Form too: owner 2026-11-12)", function()
        assert.are.equal("function", type(packs.Druid().abilities.feral_charge.form))
    end)
end)
