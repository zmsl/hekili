-- tests/helpers/stay_loud.lua, busted's helper (.busted): a test fails when a condition or recheck raised in one of its
-- headless worlds. The engine skips such a line and goes on, so without this a fault in a shipped line, or in the engine
-- under one, would pass every loop, replay and accuracy run. A spec that wants faults sets H.faultsExpected.
return function(busted)
    busted.executors.after_each(function()
        local headless = package.loaded["Game.harness.headless"] -- this spec file's own copy
        local faults = headless and headless.faults
        if faults and #faults > 0 then
            headless.faults = {}
            error(#faults .. " condition faults in play, first " .. faults[1], 0)
        end
    end)
    return true
end
