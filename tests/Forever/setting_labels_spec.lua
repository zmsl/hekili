-- tests/Forever/setting_labels_spec.lua (lane KIT-FIX, owner 2026-11-30): a setting's label is a short noun phrase
-- naming it ("Frenzied Regeneration Threshold"), never a sentence: at most about 40 characters, no colon; its tooltip
-- says what it does. Checked on every class's registered settings (ns.HealthOption's included): the option's own name
-- (the old page, /hekili set: the form told apart, "Barkskin Threshold (Bear Form)") and the settings card's short one
-- (ns.shortNames: "Barkskin Threshold", the card's title says the form), each with a non-empty tooltip.
local enus = require("Forever.helpers.enus_text")
local addons = require("helpers.addons")

local MAX = 40
local NAMES = dofile("tests/Forever/fixtures/spell_client_names.lua")
-- a label as the player reads it: each {spell:id} token as the client's English name of that spell
local function shown(label)
    return (label:gsub("{spell:(%d+)}", function(id)
        return NAMES[tonumber(id)] and NAMES[tonumber(id)].enUS or ("Spell " .. id)
    end))
end

-- `label` has a colon of our own: an ability's name is the game's ("Power Word: Shield Threshold" passes)
local function ownColon(label, abilities)
    for _, a in pairs(abilities) do
        local name = type(a) == "table" and a.name
        if type(name) == "string" and name:find(":", 1, true) then -- only a colon name (no order dependence)
            label = label:gsub(name:gsub("%p", "%%%0"), "")
        end
    end
    return label:find(":", 1, true) ~= nil
end

local function call(v)
    if type(v) == "function" then
        return v()
    end
    return v
end

describe("every setting's label", function()
    it("exempts an ability's own colon, not ours", function()
        local abilities = { power_word_shield = { name = "Power Word: Shield" } }
        assert.is_false(ownColon("Power Word: Shield Threshold", abilities))
        assert.is_true(ownColon("Power Word: Shield: once health is under", abilities))
        assert.is_true(ownColon("Barkskin: once health is under", abilities))
    end)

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
                            if type(label) ~= "string" or #shown(label) > MAX or ownColon(shown(label), H.Hekili.Class.abilities) then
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
