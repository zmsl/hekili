-- tests/Forever/trinkets_spec.lua (lane gear-1, G6): the on-use trinkets (Hekili_Shared Items.lua) are recommended. A
-- worn one binds to trinket1/trinket2 and joins `use_items`; a cast of its use spell is its cast (the `copy` alias);
-- with the item cooldown read secret the belief answers it (the cast + the item's cooldown), and the shared category
-- 1141 holds the other trinket for its window without ever shortening a longer cooldown; an equipment change rebinds.
local headless = require("Game.harness.headless")
local fake = require("Game.State.helpers.fake_api")
local C = require("Forever.helpers.mage_world").Frost

local SECRET = fake.SECRET
local ANALYZER, ANALYZER_SPELL = 272438, 1291101 -- Weakness Analyzer: 360 s, category 1141 (20 s)
local EYE, EYE_SPELL = 13968, 1287840 -- Eye of the Beast: 300 s, category 1141 (20 s)
local STAFF, STAFF_SPELL = 13937, 18264 -- Headmaster's Charge: a worn staff (main hand), 600 s, no category (lane gear-2)

-- A Frost Mage wearing `t13` and `t14`, its gear read, in combat, on a pack of `line` (simc lines, "\n" apart) then
-- Frostbolt; a strict sequence's windows are applied and built as an options edit would.
local function boot(t13, t14, line, mh, pre)
    local char = C.character()
    char.items = char.items or {}
    char.items[13] = t13 and { t13 } or nil
    char.items[14] = t14 and { t14 } or nil
    if mh then
        char.items[16] = { mh }
    end
    local H = headless.new({ character = char, pack = C.PACK })
    assert.are.same({}, H.loadErrors)
    for _, id in ipairs({ ANALYZER, EYE, STAFF }) do
        H.ctl.itemUsable[id] = true
    end
    H.ctl.inRange.target, H.ctl.level.target = true, 60
    H.Fire("PLAYER_TARGET_CHANGED")
    H.Fire("PLAYER_EQUIPMENT_CHANGED")
    local t = H.ctl.now + 1.5 -- the gear re-read runs 1 s after the event
    assert(headless.cycle(H, t))
    local lines = H.Hekili:ParseActionList("actions+=/" .. (line or "use_items"):gsub("\n", "\nactions+=/"))
    for _, l in ipairs(lines) do
        l.enabled = true
    end
    local fill = { enabled = true, action = "frostbolt" }
    lines[#lines + 1] = not pre and fill or nil
    H.Hekili.DB.profile.packs[C.PACK].lists = pre and { precombat = lines, default = { fill } }
        or { precombat = {}, default = lines }
    H.Hekili:LoadScripts()
    if line and line:find("strict_sequence", 1, true) then
        H.Hekili:ReviewPacks()
        H.Hekili.Scripts:ApplyWindows(C.PACK)
        H.Hekili.State:BuildWindows()
        H.ns.VirtualState.Drain(H.ctl.now)
    end
    H.Hekili:FireToggle("cooldowns", "on")
    if not pre then
        H.Fire("PLAYER_REGEN_DISABLED")
    end
    assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
    return H, t
end

local function first(H)
    local recs = H.Hekili.Engine.Output.Primary.recs
    return recs[1] and recs[1].actionName
end

local function cooldowns(H)
    local st = H.Hekili.State
    st.reset("Primary", true)
    return st.cooldown.trinket1.remains, st.cooldown.trinket2.remains
end

describe("an on-use trinket", function()
    it("is one ability, its use spell's cast row resolving to it", function()
        local H = boot(ANALYZER)
        local class = H.Hekili.Class
        assert.are.equal(class.abilities.weakness_analyzer, class.abilities[ANALYZER_SPELL])
        assert.are.equal("weakness_analyzer", class.itemMap[ANALYZER])
        assert.are.equal("off", class.abilities.weakness_analyzer.gcd)
        assert.are.equal(360, class.abilities.weakness_analyzer.cooldown)
    end)

    -- lane gear-2 (RP-SHA review I1): the two worn on-use items the re-pin maps were not registered, so `use_items`
    -- skipped them; the Adaptive Combat Assistant shares category 1141, Headmaster's Charge has none.
    it("registers the Adaptive Combat Assistant and Headmaster's Charge", function()
        local class = boot().Hekili.Class
        local aca = class.abilities.adaptive_combat_assistant
        assert.are.equal("adaptive_combat_assistant", class.itemMap[272437])
        assert.are.equal(aca, class.abilities[1291097])
        assert.are.same({ 300, 1141, 15, "off" }, { aca.cooldown, aca.category, aca.categoryCooldown, aca.gcd })
        local hc = class.abilities.headmasters_charge
        assert.are.equal("headmasters_charge", class.itemMap[STAFF])
        assert.are.equal(hc, class.abilities[STAFF_SPELL])
        assert.are.same({ 600, "off" }, { hc.cooldown, hc.gcd })
        assert.is_nil(hc.category)
    end)

    -- an absorb: the Defensives display, under the spec's Defensive Item Threshold (defensive_items_spec, L2193)
    it("puts the Adaptive Combat Assistant in the Defensives display", function()
        local class = boot().Hekili.Class
        assert.are.equal("defensives", class.abilities.adaptive_combat_assistant.toggle)
        assert.are.equal("cooldowns", class.abilities.weakness_analyzer.toggle)
    end)

    it("offers a worn Headmaster's Charge (main hand) and holds it 600 s, no trinket locked by it", function()
        local H, t = boot(nil, EYE, nil, STAFF)
        local st = H.Hekili.State
        assert.are.equal("headmasters_charge", H.Hekili.Class.abilities.main_hand.key)
        assert.is_truthy(st.items[1] == "headmasters_charge" or st.items[2] == "headmasters_charge")
        t = t + 0.2
        assert(headless.cycle(H, t))
        assert.are.equal("headmasters_charge", first(H)) -- the longer cooldown first (itemSorter)
        H.ctl.itemCooldown[STAFF], H.ctl.itemCooldown[EYE] = { SECRET, SECRET }, { SECRET, SECRET }
        H.ctl.now = t + 0.1
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", STAFF_SPELL)
        t = t + 1
        assert(headless.cycle(H, t))
        st.reset("Primary", true)
        assert.is_true(math.abs(st.cooldown.headmasters_charge.remains - 599.1) < 0.5)
        assert.are.equal(0, st.cooldown.trinket2.remains) -- no category: the Eye is not held
        assert.are.equal("eye_of_the_beast", first(H))
        assert.are.same({}, H.errors)
    end)

    -- ITEMS-1 (L2159): the staff's buff (900 s) outlasts its cooldown (600 s): once cast, the staff is not offered again
    -- in the 300 s the cooldown is back but the buff still runs; after the buff it is offered again.
    it("is not offered while its own buff runs, though its cooldown is back", function()
        local H, t = boot(nil, nil, nil, STAFF)
        assert(headless.cycle(H, t + 0.2))
        assert.are.equal("headmasters_charge", first(H))
        H.ctl.itemCooldown[STAFF] = { SECRET, SECRET }
        H.ctl.now = t + 0.3
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", STAFF_SPELL)
        for _, c in ipairs({ { 650, "frostbolt" }, { 880, "frostbolt" }, { 905, "headmasters_charge" } }) do
            assert(headless.cycle(H, t + c[1]))
            assert.are.equal(c[2], first(H), "at +" .. c[1])
        end
        assert.are.same({}, H.errors)
    end)

    -- ITEMS-1 (N6, stage 26 review): an item named only by a precombat line is not "scripted" (Scripts.lua counts
    -- non-precombat lines), so the in-combat Use Items still offers it.
    it("stays in the in-combat Use Items when only a precombat line names it", function()
        local H, t = boot(nil, nil, "use_items", STAFF)
        local pack = H.Hekili.DB.profile.packs[C.PACK]
        local pre = H.Hekili:ParseActionList("actions+=/headmasters_charge,use_off_gcd=1")
        pre[1].enabled = true
        pack.lists.precombat = pre
        H.Hekili:LoadScripts()
        assert.is_nil(H.Hekili.Scripts.PackInfo[C.PACK].items.headmasters_charge)
        assert(headless.cycle(H, t + 0.2))
        assert.are.equal("headmasters_charge", first(H))
        assert.are.same({}, H.errors)
    end)

    it("is not offered by its own line while not worn", function()
        local H, t = boot(ANALYZER, nil, "headmasters_charge,use_off_gcd=1")
        assert(headless.cycle(H, t + 0.2))
        assert.are.equal("frostbolt", first(H))
        assert.are.same({}, H.errors)
    end)

    -- I1 (RP-SHA review): the six packs whose wowsims log casts the staff before the pull open with its own line, so
    -- the pre-pull offers the staff only; the old `use_items` line offered the longest-cooldown worn trinket there.
    for _, c in ipairs({
        { "use_items,use_off_gcd=1", ANALYZER, nil, "weakness_analyzer" }, -- the old line: a trinket before the pull
        { "headmasters_charge,use_off_gcd=1", ANALYZER, STAFF, "headmasters_charge" },
        { "headmasters_charge,use_off_gcd=1", ANALYZER, nil, "frostbolt" },
    }) do
        it(("before the pull, %s with %s worn: %s"):format(c[1], c[3] and "the staff" or "no staff", c[4]), function()
            local H, t = boot(c[2], nil, c[1], c[3], true)
            assert.is_false(H.Hekili.State.combat > 0)
            assert(headless.cycle(H, t + 0.2))
            assert.are.equal(c[4], first(H))
            assert.are.same({}, H.errors)
        end)
    end

    it("gives each pack that casts the staff before the pull the staff's line, no pre-pull use_items", function()
        for _, p in ipairs({
            "Hekili_Druid/APLs/Balance",
            "Hekili_Shaman/APLs/Elemental",
            "Hekili_Warlock/APLs/Affliction",
            "Hekili_Warlock/APLs/Demonology",
            "Hekili_Warlock/APLs/Destruction",
            "Hekili_Priest/APLs/Shadow",
        }) do
            local f = assert(io.open("src/" .. p .. " (wowsims.com).simc"))
            local text = f:read("*a")
            f:close()
            assert.is_truthy(text:find("\nactions%.precombat%+?=/?headmasters_charge,use_off_gcd=1\n"), p)
            assert.is_nil(text:find("actions.precombat[+]?=/?use_items"), p)
        end
    end)

    it("joins use_items and binds trinket1 while worn; an unequip rebinds to none", function()
        local H, t = boot(ANALYZER)
        local st = H.Hekili.State
        assert.are.same({ "weakness_analyzer" }, st.items)
        assert.are.equal("weakness_analyzer", st.trinket.t1.__ability)
        t = t + 0.2
        assert(headless.cycle(H, t))
        assert.are.equal("weakness_analyzer", first(H))
        H.ctl.inventory[13] = nil
        H.Fire("PLAYER_EQUIPMENT_CHANGED")
        t = t + 1.5
        assert(headless.cycle(H, t))
        assert.are.same({}, st.items)
        assert.are.equal("null_cooldown", st.trinket.t1.__ability)
        assert.are.equal("frostbolt", first(H))
        H.ctl.inventory[13] = EYE
        H.Fire("PLAYER_EQUIPMENT_CHANGED")
        t = t + 1.5
        assert(headless.cycle(H, t))
        assert.are.equal("eye_of_the_beast", st.trinket.t1.__ability)
        assert.are.same({}, H.errors)
    end)

    it("is held by the belief after its cast while the item cooldown reads secret", function()
        local H, t = boot(ANALYZER, EYE)
        H.ctl.itemCooldown[ANALYZER], H.ctl.itemCooldown[EYE] = { SECRET, SECRET }, { SECRET, SECRET }
        H.ctl.now = t + 0.1
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", ANALYZER_SPELL)
        t = t + 5
        assert(headless.cycle(H, t))
        local r1, r2 = cooldowns(H)
        assert.is_true(math.abs(r1 - 355.1) < 0.5, "trinket1 " .. r1) -- 360 s from the cast
        assert.is_true(math.abs(r2 - 15.1) < 0.5, "trinket2 " .. r2) -- the category's 20 s window
        assert.are.equal("frostbolt", first(H))
        t = t + 16 -- the window over: the Eye is offered, the Analyzer still held
        assert(headless.cycle(H, t))
        assert.are.equal("eye_of_the_beast", first(H))
        assert.are.same({}, H.errors)
    end)

    it("holds the other trinket in the simulation's prediction after a predicted use (plain reads)", function()
        local H, t = boot(ANALYZER, EYE)
        t = t + 0.2
        assert(headless.cycle(H, t))
        local recs = H.Hekili.Engine.Output.Primary.recs
        assert.are.equal("weakness_analyzer", recs[1] and recs[1].actionName) -- the longer cooldown first (itemSorter)
        assert.is_truthy(recs[2] and recs[2].actionName)
        for i = 2, 3 do
            assert.are_not.equal("eye_of_the_beast", recs[i] and recs[i].actionName) -- its 20 s window
        end
        assert.are.same({}, H.errors)
    end)

    it("never shortens a longer cooldown with the category's window", function()
        local H, t = boot(ANALYZER, EYE)
        H.ctl.itemCooldown[ANALYZER], H.ctl.itemCooldown[EYE] = { SECRET, SECRET }, { SECRET, SECRET }
        H.ctl.now = t + 0.1
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", EYE_SPELL) -- the Eye: 300 s, the Analyzer 20 s
        H.ctl.now = t + 30
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", ANALYZER_SPELL) -- the Analyzer: the Eye's 20 s window
        t = t + 31
        assert(headless.cycle(H, t))
        local r1, r2 = cooldowns(H)
        assert.is_true(math.abs(r1 - 359) < 0.5, "trinket1 " .. r1)
        assert.is_true(math.abs(r2 - 269.1) < 0.5, "trinket2 " .. r2) -- still the Eye's own 300 s
        assert.are.same({}, H.errors)
    end)

    -- L1960 (trace lane trinket-flash): the line's use_off_gcd=1 reaches the items it walks, so a trinket never waits
    -- out a running GCD a later use_off_gcd=1 line ignores (Fire: Combustion shown first until the GCD fell to 0.2 s,
    -- then the trinket by list order, a now<->next swap with no fact); a plain use_items still waits for the GCD.
    for _, c in ipairs({ { "use_items,use_off_gcd=1", false }, { "use_items", true } }) do
        it("waits for a running GCD only without use_off_gcd=1 (" .. c[1] .. ")", function()
            local H, t = boot(EYE, nil, c[1])
            H.ctl.cooldown[H.ns.GCD_SPELL] = { isActive = true, isOnGCD = false, startTime = t, duration = 1.5 }
            for _, left in ipairs({ 0.4, 0.2 }) do
                assert(headless.cycle(H, t + 1.5 - left))
                local r = H.Hekili.Engine.Output.Primary.recs[1]
                assert.are.equal("eye_of_the_beast", r and r.actionName)
                local want = c[2] and left or 0
                assert.is_true(math.abs(r.time - want) < 0.05, ("GCD %.1f left: wait %.3f"):format(left, r.time))
            end
            assert.are.same({}, H.errors)
        end)
    end

    -- L1960 condition 1: the swap itself. A use_items,use_off_gcd=1 line above a direct use_off_gcd=1 off-GCD line, both
    -- ready under a running GCD: the same now and next at 0.4 and 0.2 s left (before the fix Cold Snap took slot 1
    -- while the trinket waited out the GCD, then the trinket at the 0.2 s early exit: a swap with no fact).
    it("keeps its slot above a later use_off_gcd=1 line through a running GCD (no now<->next swap)", function()
        local H, t = boot(EYE, nil, "use_items,use_off_gcd=1\ncold_snap,use_off_gcd=1")
        H.ctl.cooldown[H.ns.GCD_SPELL] = { isActive = true, isOnGCD = false, startTime = t, duration = 1.5 }
        for _, left in ipairs({ 0.4, 0.2 }) do
            assert(headless.cycle(H, t + 1.5 - left))
            local recs = H.Hekili.Engine.Output.Primary.recs
            local got = { recs[1] and recs[1].actionName, recs[2] and recs[2].actionName }
            assert.are.same({ "eye_of_the_beast", "cold_snap" }, got, ("GCD %.1f left"):format(left))
            -- the flag holds for the items walk only: Core clears it after the walk (a leak skips later lines' GCD wait)
            assert.is_false(H.Hekili.State.itemsOffGCD)
        end
        assert.are.same({}, H.errors)
    end)

    -- L1960 condition 2: a strict hold (holdOffOnly 1, ruling 29) lets a trinket walked from use_items,use_off_gcd=1
    -- through, as it does a direct use_off_gcd=1 off-GCD line; a plain use_items line is itself held by the strict hold
    -- (Core.lua's holdOffOnly test: no use_off_gcd=1 on the line), so its items are never walked (this pins existing
    -- behaviour); hold_off_gcd=1 holds every outside line (the variable line makes that hold walk the lists).
    for _, c in ipairs({
        { "", "use_items,use_off_gcd=1", "eye_of_the_beast" },
        { "", "use_items", "frostbolt" },
        { ",hold_off_gcd=1", "use_items,use_off_gcd=1", "frostbolt" },
    }) do
        it("under a strict hold" .. c[1] .. ", from " .. c[2] .. ": " .. c[3] .. " first", function()
            local seq = "variable,name=v,value=1\nstrict_sequence,name=s" .. c[1] .. ":frostbolt:ice_lance\n"
            local H, t = boot(EYE, nil, seq .. c[2])
            assert(headless.cycle(H, t + 0.2)) -- opens the sequence at step 1 (Frostbolt)
            assert(headless.cycle(H, t + 0.4)) -- the hold walks the outside lines
            local recs = H.Hekili.Engine.Output.Primary.recs
            assert.are.equal(c[3], recs[1] and recs[1].actionName)
            assert.are.same({}, H.errors)
        end)
    end

    it("is not offered while the client calls it unusable, with no error on a secret answer", function()
        local H, t = boot(ANALYZER)
        H.ctl.itemUsable[ANALYZER] = false
        t = t + 0.2
        assert(headless.cycle(H, t))
        assert.are.equal("frostbolt", first(H))
        assert.are.same({}, H.errors)
    end)
end)

-- TRK-0: the belief reads C_Item.GetItemCooldown only for an item that is worn (slots 1-19) or a bag item (a potion), rebuilt on PLAYER_EQUIPMENT_CHANGED.
describe("the belief's item cooldown reads", function()
    it("skip an unworn item and follow equip and unequip", function()
        local H = boot(ANALYZER)
        local reads = {}
        local real = H.api.C_Item.GetItemCooldown
        H.api.C_Item.GetItemCooldown = function(id)
            reads[id] = (reads[id] or 0) + 1
            return real(id)
        end
        local function count()
            reads = {}
            H.ctl.now = H.ctl.now + 0.1
            H.Fire("SPELL_UPDATE_COOLDOWN")
            return reads[ANALYZER] or 0, reads[EYE] or 0
        end
        H.Fire("PLAYER_EQUIPMENT_CHANGED")
        local a, e = count()
        assert.is_true(a > 0)
        assert.are.equal(0, e)
        H.ctl.inventory[14] = EYE
        H.Fire("PLAYER_EQUIPMENT_CHANGED")
        a, e = count()
        assert.is_true(a > 0 and e > 0)
        H.ctl.inventory[13], H.ctl.inventory[14] = nil, nil
        H.Fire("PLAYER_EQUIPMENT_CHANGED")
        a, e = count()
        assert.are.same({ 0, 0 }, { a, e })
        -- the belief's worn rule is the core's: slots 1-19 hold it. A bag item (a potion) is read unworn, even with a numeric item
        local A = H.ns.VirtualStateInternal.ab -- the belief's own record (a plain copy taken at build)
        for a = 1, A.n do
            if A.key[a] == "eye_of_the_beast" then
                A.obj[a].bagItem = true
            end
        end
        H.Fire("PLAYER_EQUIPMENT_CHANGED")
        a, e = count()
        assert.is_true(e > 0)
    end)
end)

-- TRK-1: the generated table (Items.lua's GENERATED block from tools/wowsims/onuse/onuse.tsv, the pin's own major
-- cooldowns of a character wearing each item): every on-use item wowsims models, in any slot.
local KISS, KISS_SPELL = 22954, 28866 -- Kiss of the Spider: 120 s, category 1141 (15 s); no pack names it
local HELM = 8348 -- Helm of Fire: a head (slot 1) on-use item, 300 s, category 1141 (10 s)

local function export()
    local out = {}
    for line in io.lines("tools/wowsims/onuse/onuse.tsv") do
        if line:sub(1, 1) ~= "#" then
            local f = {}
            for v in (line .. "\t"):gmatch("([^\t]*)\t") do
                f[#f + 1] = v
            end
            out[#out + 1] = f
        end
    end
    return out
end

describe("the generated on-use table", function()
    it("registers every exported item as the export states it, its use spell's cast row resolving to it", function()
        local class = boot().Hekili.Class
        local rows, spells = export(), {}
        assert.is_true(#rows >= 100)
        local num = function(v)
            return v ~= "-" and tonumber(v) or nil
        end
        for _, f in ipairs(rows) do
            local item, spell = tonumber(f[1]), tonumber(f[3])
            local key = class.itemMap[item]
            local a = key and class.abilities[key]
            assert.is_truthy(a, "item " .. item)
            if item == 14152 then -- Robe of the Archmage: Consumables.lua's fuller model stands (gen.py ELSEWHERE)
                assert.are.equal("robe_of_the_archmage", key)
            else
                assert.are.same({
                    item,
                    num(f[4]),
                    num(f[5]),
                    num(f[6]),
                    f[8] == "defensive" and "defensives" or "cooldowns",
                    "off",
                }, { a.item, a.cooldown, a.category, a.categoryCooldown, a.toggle, a.gcd }, "item " .. item)
            end
            if not spells[spell] then -- a faction twin's shared use spell resolves to the lower item (Items.lua)
                assert.are.equal(a, class.abilities[spell], "item " .. item .. "'s use spell " .. spell)
            end
            spells[spell] = true
        end
    end)

    it("binds a worn generated trinket to trinket1 and offers it from use_items and from a trinket1 line", function()
        for _, line in ipairs({ "use_items,use_off_gcd=1", "trinket1,use_off_gcd=1" }) do
            local H, t = boot(KISS, nil, line)
            H.ctl.itemUsable[KISS] = true
            local st = H.Hekili.State
            assert.are.same({ "kiss_of_the_spider" }, st.items)
            assert.are.equal("kiss_of_the_spider", st.trinket.t1.__ability)
            assert.are.equal(H.Hekili.Class.abilities.kiss_of_the_spider, H.Hekili.Class.abilities[KISS_SPELL])
            assert(headless.cycle(H, t + 0.2))
            assert.are.equal("kiss_of_the_spider", first(H), line)
            assert.are.same({}, H.errors)
        end
    end)

    it("offers a worn on-use item from any slot through use_items (a head)", function()
        local H, t = boot()
        H.ctl.itemUsable[HELM] = true
        H.ctl.inventory[1] = HELM
        H.Fire("PLAYER_EQUIPMENT_CHANGED")
        t = t + 1.5
        assert(headless.cycle(H, t))
        assert.are.same({ "helm_of_fire" }, H.Hekili.State.items)
        assert(headless.cycle(H, t + 0.2))
        assert.are.equal("helm_of_fire", first(H))
        assert.are.same({}, H.errors)
    end)

    -- TRK-0's worn filter, kept through the category lock: a worn member's predicted use (the simulation's handler)
    -- and its cast (the belief's `now`) never read an unworn member's item cooldown.
    it("reads no unworn category member's cooldown through a worn member's predicted use or its cast", function()
        local H, t = boot(EYE)
        H.ctl.itemUsable[KISS] = true
        H.Fire("PLAYER_EQUIPMENT_CHANGED")
        local reads = 0
        setmetatable(H.ctl.itemCooldown, {
            __index = function(_, id)
                if id == KISS then
                    reads = reads + 1
                end
            end,
        })
        for i = 1, 3 do
            assert(headless.cycle(H, t + 0.2 * i))
            assert.are.equal("eye_of_the_beast", first(H))
        end
        H.ctl.now = t + 0.7
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", EYE_SPELL)
        assert(headless.cycle(H, t + 1))
        assert.are.equal(0, reads)
        assert.are.same({}, H.errors)
    end)
end)

-- TRK-1 fix round 1: no C_Item.IsEquippableItem. Worn = one of slots 1-19 holds the item (the core's equipped rule).
describe("the belief's worn filter without IsEquippableItem", function()
    it("reads only the worn item with 107 registered, every IsEquippableItem answer nil, and drops nothing", function()
        local H, t = boot(KISS)
        H.api.C_Item.IsEquippableItem = function() end
        H.Fire("PLAYER_EQUIPMENT_CHANGED")
        local S = H.ns.VirtualStateInternal.Sources
        local reads = 0
        local real = H.api.C_Item.GetItemCooldown
        H.api.C_Item.GetItemCooldown = function(id)
            reads = reads + 1
            return real(id)
        end
        H.ctl.now = t + 1
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert.are.equal(1, reads)
        assert.are.equal(0, S.dropped) -- absolute: the first-read flood would have happened during boot
    end)

    it("keeps an item reading unstaged on a full stage, counts the drop, and stages it at the next poll", function()
        local H, t = boot(KISS)
        local I = H.ns.VirtualStateInternal
        local S = I.Sources
        H.ctl.now = t + 1
        S.stN = S.STAGE -- a frame already full
        local d0 = S.dropped
        H.ctl.itemCooldown[KISS] = { H.ctl.now, 120 }
        H.ctl.cooldown[H.ns.GCD_SPELL] = { isActive = true, isOnGCD = false, startTime = H.ctl.now, duration = 1.5 }
        H.Fire("SPELL_UPDATE_COOLDOWN")
        local lost = S.dropped - d0
        assert.is_true(lost >= 2) -- the item reading and the GCD's, both counted
        S.stN = 0
        H.Fire("SPELL_UPDATE_COOLDOWN")
        assert.are.equal(lost, S.stN) -- every dropped reading is staged again, none forgotten
    end)
end)
