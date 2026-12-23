-- tests/Forever/stale_lists_spec.lua (L2419, lane STALE-LISTS): on the Action Lists tab an edit of an entry counts at once,
-- while the options stay open: what Hekili suggests right after it is what it suggests after a full load. The walk
-- follows only the lists and entries UI.lua's ReviewPacks / UpdateDisplayVisibility mark, by their place.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

-- the first value under the key `key` in the options tree `t`
local function find(t, key, seen)
    seen = seen or {}
    if type(t) ~= "table" or seen[t] then
        return nil
    end
    seen[t] = true
    if rawget(t, key) ~= nil then
        return t[key]
    end
    for _, v in pairs(t) do
        local got = find(v, key, seen)
        if got ~= nil then
            return got
        end
    end
end

for _, vm in ipairs({ "", " #puc" }) do -- make test's LuaJIT pass runs the first, its PUC pass the second
    describe("an edit on the Action Lists tab, the options still open:" .. vm, function()
        local H, Hk, args

        lazy_setup(function()
            H = headless.new({ character = ww.character(), pack = ww.PACK })
            assert.are.same({}, H.loadErrors)
            Hk = H.Hekili
            H.ctl.inRange.target, H.ctl.level.target = true, 60
            H.Fire("PLAYER_TARGET_CHANGED")
            H.Fire("PLAYER_REGEN_DISABLED")
            Hk:EmbedPackOptions()
            args = assert(find(find(Hk.Options.args.packs, ww.PACK), "lists")).args
            assert.is_true(Hk.Engine.Subscribe("Primary", function() end))
        end)

        local function lists()
            return rawget(Hk.DB.profile.packs, ww.PACK).lists
        end

        -- what Hekili suggests first, and from which list
        local function pick()
            for _ = 1, 4 do -- past the 0.1 s after which a fight's start marks the lists anew
                H.ctl.power[1] = 60
                assert(headless.cycle(H, H.ctl.now + 0.2))
            end
            assert.are.same({}, H.errors)
            local rec = Hk.Engine.Output.Primary.recs[1]
            return rec and rec.actionName and (rec.listName .. " " .. rec.actionName) or "none"
        end

        local function load()
            Hk:LoadScripts()
            Hk:ReviewPacks()
        end

        -- `text`: the default list; an entry that says enabled=0 is off
        local function install(text)
            local entries, warnings = Hk:ParseActionList(text, true)
            assert.are.same({}, warnings or {})
            for _, e in ipairs(entries) do
                e.enabled = e.enabled == nil or e.enabled == true
            end
            rawget(Hk.DB.profile.packs, ww.PACK).lists = { precombat = {}, default = entries }
            load()
        end

        local function set(option, value)
            Hk:SetPackOption({ "packs", ww.PACK, "lists", option }, value)
        end

        local function select(list, index)
            Hk:SetPackOption({ "packs", ww.PACK, "listName" }, list)
            Hk:SetPackOption({ "packs", ww.PACK, "actionID" }, ("%04d"):format(index))
        end

        -- the suggestion is `want` now, and the same after a full load
        local function suggests(want)
            local now = pick()
            load()
            assert.are.same({ now = want, loaded = want }, { now = now, loaded = pick() })
        end

        -- Edit Entry behind the tab's button `name`: `changes` put in, then Accept
        local function accept(name, changes)
            local E, input = H.ns.AplEditor, nil
            local open = E.EditEntry.Open
            E.EditEntry.Open = function(i)
                input = i
            end
            args[name].func()
            E.EditEntry.Open = open
            local m = E.EntryModel.New(input)
            for option, value in pairs(changes) do
                m:Set(option, value)
            end
            assert.is_true(m.accept, m.reason)
            input.onAccept(m:Result())
        end

        it("an entry moved up or down stays on or off", function()
            install("actions+=/rend,enabled=0\nactions+=/sunder_armor")
            assert.are.equal("default sunder_armor", pick())
            select("default", 2)
            args.moveUpBtn.func()
            suggests("default sunder_armor")
            args.moveDownBtn.func()
            suggests("default sunder_armor")
        end)

        it("of two entries that are on, the one moved up is suggested, its conditions with it", function()
            install("actions+=/hamstring,if=rage>200\nactions+=/rend,if=rage>10\nactions+=/sunder_armor,if=rage>20")
            assert.are.equal("default rend", pick())
            select("default", 3)
            args.moveUpBtn.func()
            suggests("default sunder_armor")
            args.moveUpBtn.func()
            suggests("default sunder_armor")
            args.moveDownBtn.func()
            args.moveDownBtn.func()
            suggests("default rend")
        end)

        it("a sequence moved up or down goes on running, with its members' conditions", function()
            install(
                "actions+=/rend,enabled=0\nactions+=/sequence,name=s:hamstring,if=rage>200:sunder_armor\nactions+=/rend"
            )
            local before = pick()
            select("default", 2)
            args.moveUpBtn.func()
            suggests(before)
            args.moveDownBtn.func()
            args.moveDownBtn.func()
            suggests("default rend")
        end)

        it("the old fields: an entry that is on gets its first ability, then another", function()
            install("actions+=/rend")
            table.insert(lists().default, 1, { enabled = true })
            load()
            assert.are.equal("default rend", pick())
            select("default", 1)
            set("action", "sunder_armor")
            suggests("default sunder_armor")
            set("action", "hamstring")
            suggests("default hamstring")
        end)

        it("Edit Entry: an entry that is on gets its first ability", function()
            install("actions+=/rend")
            table.insert(lists().default, 1, { enabled = true })
            load()
            assert.are.equal("default rend", pick())
            select("default", 1)
            accept("editEntryBtn", { action = "sunder_armor" })
            assert.are.same({ enabled = true, action = "sunder_armor" }, lists().default[1])
            suggests("default sunder_armor")
        end)

        it("Edit Entry: a new entry that is off, and those behind it stay on or off", function()
            install("actions+=/rend,if=rage>200\nactions+=/hamstring,enabled=0\nactions+=/sunder_armor")
            assert.are.equal("default sunder_armor", pick())
            select("default", 1)
            accept("newActionBtn", { action = "rend", enabled = false })
            assert.are.equal(4, #lists().default)
            suggests("default sunder_armor")
        end)

        it("Add List: the new list's first entry, switched on, gets its ability", function()
            install("actions+=/call_action_list,name=more\nactions+=/rend")
            assert.are.equal("default rend", pick())
            set("newListName", "more")
            find(args, "createList").func()
            set("enabled", true)
            assert.are.equal("default rend", pick())
            set("action", "sunder_armor")
            suggests("more sunder_armor")
        end)
    end)
end
