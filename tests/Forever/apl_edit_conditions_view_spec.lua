-- tests/Forever/apl_edit_conditions_view_spec.lua (L2409 lane E1V; code design 8.9 T1-T7, matrix V1-V4, V7, V13, V15, V16, V22,
-- V29, V37-V41, V75): the Edit Conditions window (src/Hekili/UI/Kit/AplEditor/ConditionView.lua), worked as a player works it.
local editor = require("Forever.helpers.condition_editor")

local clients = {}
local function client(locale)
    clients[locale] = clients[locale] or editor.client({ locale = locale })
    return clients[locale]
end

local function text(P)
    assert.are.equal(1, #P.done)
    assert.are.equal("table", type(P.done[1]), "it was cancelled: " .. tostring(P.done[1]))
    return P.done[1].text
end

local MIXED = "buff.battle_shout.up&(rage.current>30|!cooldown.mortal_strike.ready)"

-- each task: the condition it opens on, what the player does, the text at the end
local TASKS = {
    {
        "T1: changes one value",
        MIXED,
        function(P)
            P.pick("rage.current>30")
            P.type("value", "45")
            P.press("accept")
        end,
        "buff.battle_shout.up&(rage.current>45|!cooldown.mortal_strike.ready)",
    },
    {
        "T2: adds a check, its name found by the search",
        "moving",
        function(P)
            P.pick("moving")
            P.press("add_check")
            P.choose("category", "cooldown")
            P.press_(P.v.controls.name.actionIcons[1].frame)
            local search = P.dlg.children[1]
            for _, f in ipairs(P.searchList(search).frames) do
                if f:IsVisible() and f.row and f.row.key == "bloodthirst" then
                    P.press_(f)
                end
            end
            P.press("accept", search)
            P.choose("property", "remains")
            P.choose("op", "<")
            P.type("value", "1.5")
            P.press("accept")
        end,
        "moving&cooldown.bloodthirst.remains<1.5",
    },
    {
        "T3: builds a group and moves two checks into it",
        "moving&buff.battle_shout.up&rage.current>30",
        function(P)
            P.press("add_group")
            for _, check in ipairs({ "buff.battle_shout.up", "rage.current>30" }) do
                P.pick(check)
                P.press("move_into_group")
                local search = P.dlg.children[1]
                P.press_(P.searchList(search).frames[1])
                P.press("accept", search)
            end
            P.pick("active_enemies>=1")
            P.press("delete")
            P.press("accept")
        end,
        "moving&(buff.battle_shout.up|rage.current>30)",
    },
    {
        "T4: puts Not on a group",
        "moving&(buff.battle_shout.up|rage.current>30)",
        function(P)
            P.pick("(buff.battle_shout.up|rage.current>30)")
            P.reverse()
            assert.is_truthy(P.said():find(P.Apl.Docs.GROUP.none, 1, true), P.said())
            P.press("accept")
        end,
        "moving&!(buff.battle_shout.up|rage.current>30)",
    },
    {
        "T5: reorders and deletes",
        "moving&buff.battle_shout.up&rage.current>30",
        function(P)
            P.press_(P.row("rage.current>30").grip)
            P.press("move_up")
            P.press("move_up")
            P.pick("buff.battle_shout.up")
            P.press("delete")
            P.press("accept")
        end,
        "rage.current>30&moving",
    },
    {
        "T6: fixes a misread Not, on the click only",
        "!(rage.current+10)>50",
        function(P)
            P.press("fix")
            P.press("accept")
        end,
        "!((rage.current+10)>50)",
    },
    {
        "T7: a whole number of 1 or more: a warning by its value now, an error for a 0, every tool on",
        "active_enemies",
        function(P)
            assert.are.equal(P.words.edit_conditions, P.dlg.o.title)
            P.pick("active_enemies")
            P.choose("op", "-")
            P.type("value", "2")
            P.wait(1)
            local warned = P.v.issues.list:GetRow(1)
            assert.are.same({ "warning", nil }, { warned.marker, P.button("accept").disabled or nil })
            for _, key in ipairs({ "add_check", "add_group", "duplicate", "delete" }) do
                assert.is_falsy(P.button(key).disabled, key)
            end
            P.view("text")
            P.type("code", "0", "stay")
            P.press_(P.v.views.buttons[2]) -- a click elsewhere leaves the box
            local accept = P.button("accept")
            assert.is_true(accept.disabled)
            assert.are.equal(P.Apl.Docs.IssueText(P.v.m.issues[1]), accept.reason)
            P.type("code", "active_enemies-2", "stay")
            P.press_(P.v.views.buttons[1])
            P.press("accept")
        end,
        "active_enemies-2",
        {
            restrict = { resultType = "integer", min = 1 },
            evaluate = function()
                return { ["active_enemies-2"] = 0, active_enemies = 2 }
            end,
        },
    },
}

describe("Edit Conditions, as a player works it", function()
    for _, task in ipairs(TASKS) do
        for tag, locales in pairs({ [""] = { "enUS", "deDE" }, [" #slow"] = { "esES", "frFR", "itIT", "zhCN" } }) do
            it(task[1] .. "; the same text in " .. table.concat(locales, ", ") .. tag, function()
                for _, locale in ipairs(locales) do
                    local P = client(locale)
                    P.open(task[2], task[5])
                    task[3](P)
                    assert.are.equal(task[4], text(P), locale)
                end
            end)
        end
    end

    it("opened and accepted it is the same text; every other way out is one cancel", function()
        local P = client("enUS")
        P.open("!(rage.current+10)>50")
        P.press("accept")
        assert.are.same({ "!(rage.current+10)>50", false }, { P.done[1].text, P.done[1].changed })
        for how, leave in pairs({
            cancel = function()
                P.press("cancel")
            end,
            escape = function()
                P.W.key("ESCAPE")
            end,
            close = function()
                P.press_(P.dlg.shell.x)
            end,
            host_closed = function()
                P.host:Hide()
                P.host:Show()
            end,
        }) do
            P.open(MIXED)
            P.pick("rage.current>30")
            P.type("value", "45")
            leave()
            P.wait(2)
            assert.are.same({ how }, P.done)
        end
    end)

    it("Escape puts the old value back; Enter and a click elsewhere take the new one; an error waits in the box", function()
        local P = client("enUS")
        P.open(MIXED)
        P.pick("rage.current>30")
        local delete = P.button("duplicate")
        P.type("value", "45", "escape")
        assert.are.same({ "30", MIXED }, { P.v.controls.value.value, P.v.m.text })
        P.type("value", "45", "stay")
        P.press("move_down") -- one click: it leaves the box and does what it says
        local moved = "buff.battle_shout.up&(!cooldown.mortal_strike.ready|rage.current>45)"
        assert.are.equal(moved, P.v.m.text)
        assert.is_not_nil(delete)
        P.type("value", "4+")
        assert.are.same({ "4+", moved }, { P.v.controls.value.value, P.v.m.text })
        assert.are.equal(P.v.m.reason, P.button("accept").reason)
        assert.is_true(P.button("accept").disabled)
        P.choose("category", "buff") -- the new name has no box for it: said
        P.choose("op", "")
        local kept = P.v.m.dropped
        if kept then
            assert.are.equal(P.words.not_kept:format("4+"), P.v.issues.list:GetRow("kept").text)
        end
        P.type("value", "1") -- never reached without an operator
    end)

    it("a click on a name picks its row and explains it, in the window it is in", function()
        local P = client("enUS")
        P.open(MIXED)
        local f, row = P.row("buff.battle_shout.up")
        local zone = f.row.cells.name
        assert.are.equal("obj:buff.battle_shout.up", zone.spans[1].key)
        P.v.open(zone.spans[1].key)
        P.W.settle()
        assert.are.equal(1, #P.dlg.children)
        P.W.key("ESCAPE")
        P.W.settle()
        assert.are.same({ 0, "open" }, { #P.dlg.children, P.dlg.status })
        assert.is_nil(row.issue)
    end)

    it("in combat it is read only and keeps every edit, the one being typed too; afterwards all is as it was", function()
        local P = client("enUS")
        P.open(MIXED)
        P.pick("rage.current>30")
        P.type("value", "45", "stay")
        local function states()
            local out = {}
            for _, key in ipairs({ "add_check", "move_up", "move_down", "move_out", "duplicate", "accept" }) do
                out[#out + 1] = key .. " " .. tostring(P.button(key).disabled or false)
            end
            for _, key in ipairs({ "category", "name", "property", "op", "value" }) do
                out[#out + 1] = key .. " " .. tostring(P.v.controls[key].disabled or false)
            end
            return out
        end
        local before = states()
        P.dlg:SetReadOnly(true, P.words.read_only_combat)
        P.W.settle()
        assert.is_nil(P.W.focus())
        for _, s in ipairs(states()) do
            assert.is_truthy(s:find("true", 1, true), s)
        end
        assert.are.equal(P.words.read_only_combat, P.button("add_check").reason)
        assert.are.equal("45", P.v.controls.value.value)
        P.wait(1)
        P.dlg:SetReadOnly(false)
        P.W.settle()
        assert.are.same(before, states())
        P.press("accept")
        assert.are.equal("buff.battle_shout.up&(rage.current>45|!cooldown.mortal_strike.ready)", text(P))
    end)

    it("values now: twice a second, only while it is open, and nothing where there is none", function()
        local P, asked, now = client("enUS"), 0, 40
        P.open("rage.current>30&moving", {
            evaluate = function()
                asked = asked + 1
                return { ["rage.current"] = now, ["rage.current>30"] = now > 30 }
            end,
        })
        local function cell(expr)
            return (P.row(expr).row.cells.now:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
        end
        assert.are.same({ "Now: 40", "" }, { cell("rage.current>30"), cell("moving") })
        local before = asked
        now = 12.34
        P.wait(5)
        assert.are.equal(10, asked - before)
        assert.are.equal("Now: 12.3", cell("rage.current>30"))
        assert.is_truthy(P.said():find("Now: 12.3", 1, true))
        P.press("cancel")
        before = asked
        P.wait(5)
        assert.are.equal(before, asked)
    end)

    it("nothing moves when an issue comes or goes, nor when another row is picked; the columns stand in line (V37, V39)", function()
        local P = client("enUS")
        P.open("moving&(rage.current>30|(buff.battle_shout.up&rage.current<90))")
        local W = P.W
        local function places()
            local out = {}
            for name, w in pairs({ issues = P.v.issues.list, summary = P.v.summary.card, list = P.v.list, bar = P.v.bar }) do
                local r = W.rect(w.frame)
                out[#out + 1] = ("%s %.2f %.2f %.2f %.2f"):format(name, r.left, r.top, r.right, r.bottom)
            end
            table.sort(out)
            return out
        end
        local function column(expr, key)
            local f = P.row(expr)
            for i, c in ipairs(P.v.list.columns) do
                if c.key == key then
                    local cell = f.row.cells[key]
                    local r = W.rect(type(cell) == "table" and cell.frame or f.cells[i])
                    return math.floor(r.left * 100 + 0.5) / 100
                end
            end
        end
        local still = places()
        local at = {}
        for _, key in ipairs({ "property", "op", "value" }) do
            at[key] = column("rage.current>30", key)
            assert.are.equal(at[key], column("rage.current<90", key), key)
        end
        P.pick("rage.current>30")
        assert.are.same(still, places())
        for key, x in pairs(at) do
            assert.are.equal(x, column("rage.current>30", key), "picked " .. key)
            assert.are.equal(x, column("rage.current<90", key), key)
        end
        P.type("value", "3+")
        assert.are.equal(1, P.v.m.errors)
        assert.are.same(still, places())
        P.type("value", "30")
        assert.are.same(still, places())
    end)

    it("a hundred opens make no new frame after the first ones (V75)", function()
        local P = client("enUS")
        local function once()
            P.open(MIXED)
            P.pick("rage.current>30")
            P.press("cancel")
        end
        once()
        once()
        local n = #P.W.host.frames
        for _ = 1, 100 do
            once()
        end
        assert.are.equal(n, #P.W.host.frames)
    end)

    it("20 checks: what opening and one edit cost (TIMING=1 prints it)", function()
        local P, parts = client("enUS"), {}
        for i = 1, 20 do
            parts[i] = "rage.current>" .. i
        end
        local function ms(n, fn)
            local t = os.clock()
            for i = 1, n do
                fn(i)
            end
            return (os.clock() - t) * 1000 / n
        end
        local open = ms(1, function()
            P.open(table.concat(parts, "&"))
        end)
        P.pick("rage.current>7")
        local edit = ms(20, function(i)
            P.type("value", tostring(100 + i))
        end)
        local pick = ms(10, function(i)
            P.pick("rage.current>" .. (i % 2 == 0 and 9 or 11))
        end)
        if os.getenv("TIMING") then
            print(("open %.1f ms, a value %.1f ms, a pick %.1f ms"):format(open, edit, pick))
        end
        assert.are.equal(20 + 1, #P.v.m:Rows())
    end)
end)
