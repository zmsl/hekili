-- tests/Forever/setting_labels_spec.lua (lane KIT-FIX, owner 2026-11-30): a setting's label is a short noun phrase
-- naming it ("Frenzied Regeneration Threshold"), never a sentence: at most about 40 characters, no colon; its tooltip
-- says what it does. Checked on every class's registered settings (ns.HealthOption's included): the option's own name
-- (the old page, /hekili set: the form told apart, "Barkskin Threshold (Bear Form)") and the settings card's short one
-- (ns.shortNames: "Barkskin Threshold", the card's title says the form), each with a non-empty tooltip.
local enus = require("Forever.helpers.enus_text")
local addons = require("helpers.addons")

local MAX = 40

local function call(v)
    if type(v) == "function" then
        return v()
    end
    return v
end

describe("every setting's label", function()
    it("is a short name without a colon, with a tooltip, on every class", function()
        local bad, n = {}, 0
        for _, name in ipairs(addons.CONTENT) do
            local token = name:match("^Hekili_(%a+)$"):upper()
            if enus.CLASSES[token] then
                local H = enus.boot(token)
                for id, spec in pairs(H.Hekili.Engine.Registry.Specs()) do
                    for _, e in ipairs(type(spec) == "table" and spec.settings or {}) do
                        n = n + 1
                        local o = e.info
                        local short = H.ns.shortNames[o.name]
                        if e.common and not short then -- a health threshold (common: ns.HealthOption) lost its short name
                            bad[#bad + 1] = ("%s %s %s: no short name"):format(token, tostring(id), e.name)
                        end
                        for _, label in ipairs({ call(o.name), short and short() or nil }) do
                            if type(label) ~= "string" or #label > MAX or label:find(":", 1, true) then
                                bad[#bad + 1] = ("%s %s %s: %q"):format(token, tostring(id), e.name, tostring(label))
                            end
                        end
                        local desc = call(o.desc)
                        if type(desc) ~= "string" or desc == "" then
                            bad[#bad + 1] = ("%s %s %s: no tooltip"):format(token, tostring(id), e.name)
                        end
                    end
                end
            end
        end
        assert.is_true(n > 50, "settings checked: " .. n)
        assert.are.same({}, bad)
    end)
end)
