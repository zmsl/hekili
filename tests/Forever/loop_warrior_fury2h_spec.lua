-- tests/Forever/loop_warrior_fury2h_spec.lua: the Fury 2H (wowsims.com) 20-fight gate at level 60 (#loop; RP-WAR, the
-- new pack at a4bb3482df), its own file so it runs in its own process; the content is fury_gate's two-hander.
local fury_gate = require("Forever.helpers.fury_gate")
local pack_gate = require("Forever.helpers.pack_gate")

describe("the headless Fury 2H gate, 20 fights #loop #live", function()
    it("Fury 2H solo, level 60, one mob, 20 fights of up to 3 minutes", function()
        local r, line = pack_gate.solo("Fury 2H L60", fury_gate.content(60, true), 20)
        assert.is_true(r.focus > 0, "no flagged line ran: " .. line)
    end)
end)
