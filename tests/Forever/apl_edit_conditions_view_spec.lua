-- tests/Forever/apl_edit_conditions_view_spec.lua (L2409 lane E1V; code design 8.9 T1-T7, matrix V1-V4, V7, V13, V15, V16, V22,
-- V29, V37-V41, V75): the Edit Conditions window (src/Hekili/UI/Kit/AplEditor/ConditionView.lua), worked as a player works it.
local editor = require("Forever.helpers.condition_editor")
local L = require("Forever.helpers.layout_checks")
local newMouse = require("Forever.helpers.mouse").new

local clients = {}
local function client(locale)
    clients[locale] = clients[locale] or editor.client({ locale = locale })
    return clients[locale]
end

-- the repeating timers that run
local function waiting(P)
    local n = 0
    for _, t in ipairs(P.H.timers) do
        n = n + (not t.cancelled and t.iter == math.huge and 1 or 0)
    end
    return n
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
            P.type("rage.current>30", "value", "45")
            P.press("accept")
        end,
        "buff.battle_shout.up&(rage.current>45|!cooldown.mortal_strike.ready)",
    },
    {
        "T2: adds a check, its name found by the search",
        "moving",
        function(P)
            P.add("top", "add_check")
            P.choose("picked", "category", "cooldown")
            P.press_(P.controls("picked").name.actionIcons[1].frame)
            local search = P.dlg.children[1]
            local box = P.searchBox(search).edit
            box:SetFocus()
            P.W.type(P.names.get("ability", "bloodthirst").name)
            P.W.settle()
            for _, f in ipairs(P.searchList(search).frames) do
                if f:IsVisible() and f.row and f.row.key == "bloodthirst" then
                    P.press_(f)
                end
            end
            P.press("accept", search)
            P.choose("picked", "property", "remains")
            P.choose("picked", "op", "<")
            P.type("picked", "value", "1.5")
            P.press("accept")
        end,
        "moving&cooldown.bloodthirst.remains<1.5",
    },
    {
        "T3: builds a group and moves two checks into it",
        "moving&buff.battle_shout.up&rage.current>30",
        function(P)
            P.add("top", "add_group")
            for _, check in ipairs({ "buff.battle_shout.up", "rage.current>30" }) do
                P.pick(check)
                P.press("move_into_group")
                local search = P.dlg.children[1]
                for _, f in ipairs(P.searchList(search).frames) do
                    if f:IsVisible() then
                        P.press_(f)
                        break
                    end
                end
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
            P.reverse("(buff.battle_shout.up|rage.current>30)")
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
            P.pick("active_enemies", 2) -- the first is the condition itself: its one check has the same text
            P.choose("picked", "op", "-")
            P.type("picked", "value", "2")
            P.wait(1)
            assert.are.same({ "warning", nil }, { P.issues()[1].marker, P.button("accept").disabled or nil })
            for _, b in ipairs({
                P.adder("top", "add_check"),
                P.adder("top", "add_group"),
                P.button("duplicate"),
                P.button("delete"),
            }) do
                assert.is_falsy(b.disabled)
            end
            P.view("text")
            P.type(nil, "code", "0", "stay")
            P.press_(P.v.views.buttons[2]) -- a click elsewhere leaves the box
            local accept = P.button("accept")
            assert.is_true(accept.disabled)
            assert.are.equal(P.Apl.Docs.IssueText(P.v.m.issues[1]), accept.reason)
            P.type(nil, "code", "active_enemies-2", "stay")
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

local function broken(P, C)
    return P.broken(C)
end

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
            P.type("rage.current>30", "value", "45")
            leave()
            P.wait(2)
            assert.are.same({ how }, P.done)
        end
    end)

    it(
        "Escape puts the old value back; Enter and a click elsewhere take the new one; an error waits in the box",
        function()
            local P = client("enUS")
            P.open(MIXED)
            local function value()
                return P.controls("picked").value.value
            end
            P.pick("rage.current>30")
            P.type("picked", "value", "45", "escape")
            assert.are.same({ "30", MIXED }, { value(), P.v.m.text })
            P.type("picked", "value", "45", "stay")
            P.press("move_down") -- one click: it leaves the box and does what it says
            local moved = "buff.battle_shout.up&(!cooldown.mortal_strike.ready|rage.current>45)"
            assert.are.equal(moved, P.v.m.text)
            local up, op = P.button("move_up"), P.controls("picked").op
            P.type("picked", "value", "4+")
            -- only a value: the same controls, for the click that left the box may be on them
            assert.is_true(P.button("move_up") == up and P.controls("picked").op == op)
            assert.are.same({ "4+", moved }, { value(), P.v.m.text })
            assert.are.equal(P.v.m.reason, P.button("accept").reason)
            assert.is_true(P.button("accept").disabled)
            P.press("cancel")
            P.open("rage.current>30")
            P.pick("rage.current>30", 2)
            P.type("picked", "value", "moving&")
            P.choose("picked", "op", "")
            assert.are.equal(P.words.not_kept:format("moving&"), P.issues()[1].text)
        end
    )

    it("T8: a number refuses yes or no and says why; a value takes both", function()
        for _, locale in ipairs({ "enUS", "deDE" }) do
            local P = client(locale)
            P.open("moving", { restrict = { resultType = "number" } })
            local accept = P.button("accept")
            assert.is_true(accept.disabled)
            assert.are.equal(P.Apl.Docs.IssueText(P.v.m.issues[1]), accept.reason)
            if locale == "enUS" then
                assert.are.equal("Must be a number.", accept.reason)
            end
            P.open("moving", { restrict = { resultType = "value" } })
            P.press("accept")
            assert.are.equal("moving", text(P))
        end
    end)

    it("the Summary's words explain themselves; a link in the explanation has a way back (T15)", function()
        local P = client("enUS")
        P.open("buff.battle_shout.remains<3")
        local line = P.v.summary.lines[1].said
        local keys = {}
        for _, span in ipairs(line.spans) do
            keys[#keys + 1] = span.key
        end
        assert.is_true(#keys > 0)
        for _, key in ipairs(keys) do
            assert.is_truthy(line.tip(key), key)
        end
        line.onOpen(keys[1])
        P.W.settle()
        local info = P.dlg.children[1]
        local function icons(w, out)
            for _, c in ipairs(w.children or {}) do
                out[#out + 1] = c.type == "HekiliKitIcon" and c.frame:IsVisible() and c or nil
                icons(c, out)
            end
            return out
        end
        local before = #icons(info.body, {})
        local link = L.find(info.body, function(w)
            return w.type == "HekiliKitText" and w.onOpen and w.spans and w.spans[1] and w.spans[1].key
        end)
        link.onOpen(link.spans[1].key)
        P.W.settle()
        P.fine()
        local after = icons(P.dlg.children[1].body, {})
        assert.are.equal(before + 1, #after)
        after[1]:Fire("OnClick")
        P.W.settle()
        assert.are.equal(before, #icons(P.dlg.children[1].body, {}))
        assert.are.equal("open", P.dlg.status)
        P.press("cancel", P.dlg) -- closes the explanation with it
        assert.are.equal(1, #P.done)
    end)

    it(
        "in combat it is read only and keeps every edit, the one being typed too; afterwards all is as it was",
        function()
            local P = client("enUS")
            P.open(MIXED)
            P.pick("rage.current>30")
            P.type("picked", "value", "45", "stay")
            local function states()
                local out = {}
                for _, key in ipairs({ "move_up", "move_down", "move_out", "duplicate", "accept" }) do
                    out[#out + 1] = key .. " " .. tostring(P.button(key).disabled or false)
                end
                out[#out + 1] = "add_check " .. tostring(P.adder("top", "add_check").disabled or false)
                for _, key in ipairs({ "no", "category", "name", "property", "op", "value" }) do
                    out[#out + 1] = key .. " " .. tostring(P.controls("picked")[key].disabled or false)
                end
                return out
            end
            local before = states()
            P.dlg:SetReadOnly(true, P.words.read_only_combat)
            P.W.settle()
            assert.is_true(P.W.rect(P.v.summary.card.frame).bottom <= P.W.rect(P.dlg.foot.frame).top)
            assert.is_nil(P.W.focus())
            for _, s in ipairs(states()) do
                assert.is_truthy(s:find("true", 1, true), s)
            end
            assert.are.equal(P.words.read_only_combat, P.adder("top", "add_check").reason)
            assert.are.equal("45", P.controls("picked").value.value)
            P.wait(1)
            P.dlg:SetReadOnly(false)
            P.W.settle()
            assert.are.same(before, states())
            P.press("accept")
            assert.are.equal("buff.battle_shout.up&(rage.current>45|!cooldown.mortal_strike.ready)", text(P))

            -- the caller's own read-only: a button made meanwhile is off too
            local now = 1
            P.open("!(rage.current+10)>50", {
                readOnly = true,
                notice = P.words.read_only_combat,
                evaluate = function()
                    now = now + 1
                    return { ["rage.current>50"] = now > 3, ["!(rage.current+10)>50"] = now }
                end,
            })
            assert.is_true(P.issues()[1].fix.disabled)
            P.wait(2)
            assert.is_true(P.issues()[1].fix.disabled)
        end
    )

    it("values now: twice a second, only while it is open, and nothing where there is none", function()
        local P, asked, now = client("enUS"), 0, 40
        P.open("rage.current>30&moving", {
            evaluate = function()
                asked = asked + 1
                return { ["rage.current"] = now, ["rage.current>30"] = now > 30 }
            end,
        })
        assert.are.same({ "yes", "unknown" }, { (P.block("rage.current>30")), (P.block("moving")) })
        local before = asked
        now = 12.34
        P.wait(5)
        assert.are.equal(10, asked - before)
        local state, said = P.block("rage.current>30")
        assert.are.equal("no", state)
        assert.is_truthy(said:find("12.3", 1, true), said)
        P.press("cancel")
        before = asked
        P.wait(5)
        assert.are.equal(before, asked)
    end)

    it(
        "nothing moves when an issue comes or goes, nor when another row is picked; the columns stand in line (V37, V39)",
        function()
            local P = client("enUS")
            P.open("moving&(rage.current>30|(buff.battle_shout.up&rage.current<90))")
            local W = P.W
            local function places()
                local out = {}
                for name, w in pairs({
                    issues = P.v.issues.list,
                    summary = P.v.summary.card,
                    list = P.v.list,
                }) do
                    local r = W.rect(w.frame)
                    out[#out + 1] = ("%s %.2f %.2f %.2f %.2f"):format(name, r.left, r.top, r.right, r.bottom)
                end
                table.sort(out)
                return out
            end
            local function column(expr, key)
                return math.floor(W.rect(P.controls(expr)[key].frame).left * 100 + 0.5) / 100
            end
            local still = places()
            P.open("nobody.knows&these.words&here.at&all.of")
            assert.is_true(#P.v.m.issues > 2)
            assert.are.same(still, places())
            -- the lower cards stand still between the two views (review 2); the list is hidden there
            local function lower()
                local s, i = W.rect(P.v.summary.card.frame), W.rect(P.v.issues.card.frame)
                return { s.top, s.bottom, i.top, i.bottom }
            end
            for _, size in ipairs({ { 800, 608 }, { 801, 733 }, { 1160, 820 } }) do
                P.host:SetSize(size[1], size[2])
                W.settle()
                P.view("checks")
                local before = lower()
                P.view("text")
                assert.are.same(before, lower(), size[2])
                if P.v.wide then -- the two panes end together
                    assert.are.equal(W.rect(P.v.pane.frame).bottom, before[4])
                end
            end
            P.host:SetSize(800, 608)
            P.open("moving&(rage.current>30|(buff.battle_shout.up&rage.current<90))")
            local at = {}
            for _, key in ipairs({ "op", "value" }) do
                at[key] = column("rage.current>30", key)
                assert.are.equal(at[key], column("rage.current<90", key), key)
            end
            P.pick("rage.current>30")
            assert.are.same(still, places())
            for key, x in pairs(at) do
                assert.are.equal(x, column("rage.current>30", key), "picked " .. key)
                assert.are.equal(x, column("rage.current<90", key), key)
            end
            P.type("rage.current>30", "value", "3+")
            assert.are.equal(1, P.v.m.errors)
            assert.are.same(still, places())
            P.type("rage.current>30", "value", "30")
            assert.are.same(still, places())
        end
    )

    it(
        "the All Of / Any Of switches stand in one column beside the blocks, whatever changes (owner, item 13)",
        function()
            for _, locale in ipairs({ "enUS", "deDE" }) do
                local P, now = client(locale), true
                local W = P.W
                P.host:SetSize(800, 860) -- room for all its rows
                P.open("moving&(rage.current>30|(buff.battle_shout.up&rage.current<90))|combat", {
                    evaluate = function()
                        return { ["rage.current>30"] = now, ["buff.battle_shout.up"] = now, moving = now }
                    end,
                })
                local function places()
                    local out, n = nil, 0
                    for _, row in ipairs(P.v.m:Rows()) do
                        if row.kind == "group" then
                            local built = P.v.built[row.id]
                            local any, block = W.rect(built.controls.any.frame), W.rect(built.block.w.frame)
                            assert.are.equal(P.K.Space("m"), block.left - any.right)
                            local at = ("%.2f %.2f"):format(any.left, any.right)
                            assert.are.equal(out or at, at, locale)
                            out, n = at, n + 1
                        end
                    end
                    assert.is_true(n >= 4)
                    return out
                end
                local at = places()
                now = false
                P.wait(1)
                assert.are.equal(at, places())
                assert.are.equal(0, P.v.list.scrollMax)
                while P.v.list.scrollMax == 0 do
                    P.add("top", "add_check")
                end
                assert.is_true(P.v.list.scrollMax > 0)
                assert.are.equal(at, places())
                P.host:SetSize(800, 608)
            end
        end
    )

    it("Escape closes an open drop-down first, then the window", function()
        local P = client("enUS")
        P.open(MIXED)
        P.pick("rage.current>30")
        local dd = P.controls("picked").op.dd
        P.press_(dd.button_cover)
        assert.is_true(dd.open)
        P.W.key("ESCAPE")
        P.W.settle()
        assert.are.same({ "open", false }, { P.dlg.status, dd.open or false })
        P.W.key("ESCAPE")
        assert.are.same({ "escape" }, P.done)
    end)

    it("the text view: long as it is, a line break is a space; an error keeps it there and says so", function()
        local P = client("enUS")
        P.open("moving")
        P.view("text")
        P.type(nil, "code", "rage.current>30&\n(moving", "stay")
        P.view("checks")
        assert.are.same({ "text", true }, { P.v.m.view, P.button("accept").disabled })
        assert.are.equal("error", P.issues()[1].marker)
        P.type(nil, "code", "rage.current>30&\nmoving", "stay")
        P.view("checks")
        P.press("accept")
        assert.are.equal("rage.current>30& moving", text(P))
    end)

    it(
        "closed, it leaves nothing: its controls are back in the pool, no timer waits, the caller's data is as it was",
        function()
            local P = client("enUS")
            local restrict = { resultType = "integer", min = 1 }
            P.open("") -- another case may have left one
            P.press("cancel")
            local before = waiting(P)
            P.open("active_enemies", {
                restrict = restrict,
                evaluate = function()
                    return {}
                end,
            })
            local v, dlg = P.v, P.dlg
            P.pick("active_enemies", 2)
            P.choose("picked", "op", ">")
            P.type("picked", "value", "7", "stay")
            P.press("cancel")
            P.wait(1)
            assert.is_nil(dlg.status)
            assert.is_nil(P.W.focus())
            for _, w in ipairs({ v.list, v.code, v.views, v.issues.list, v.summary.card }) do
                assert.is_true(P.G.AceGUI.objPools[w.type][w] ~= nil, w.type)
            end
            assert.are.equal(before, waiting(P))
            assert.are.same({ resultType = "integer", min = 1 }, restrict)
        end
    )

    -- the logic round (e1v-review.md I1-I4, m1-m7) ---------------------------------------------------------------------------------

    -- values that move with every look, and how often they were asked
    local function moving(more)
        local seen = { n = 0 }
        return function()
            seen.n = seen.n + 1
            local out = { ["rage.current"] = seen.n, ["rage.current>30"] = seen.n % 2 == 0 }
            for k, v in pairs(more or {}) do
                out[k] = v
            end
            return out
        end,
            seen
    end

    -- into `box`, a kit box: a first part, a while in which the values move, the rest
    local function typeSlowly(P, box, one, two)
        box.edit:SetFocus()
        box.edit:HighlightText()
        box.edit:SetText("")
        P.W.type(one)
        P.wait(1.2)
        P.W.type(two)
        P.wait(1.2)
        assert.are.equal(one .. two, box.value)
    end

    it("a box that has the keys is never written to: value, whole check, Text, both searches (I1)", function()
        local P = client("enUS")
        P.open("rage.current>30&rage.current+10>50", { evaluate = moving() })
        typeSlowly(P, P.controls("rage.current>30").value, "4", "5")
        P.W.key("ENTER")
        assert.are.equal("rage.current>45&rage.current+10>50", P.v.m.text)
        typeSlowly(P, P.controls("rage.current>45").value, "7", "7")
        P.W.key("ESCAPE")
        assert.are.same({ "45", "open" }, { P.controls("rage.current>45").value.value, P.dlg.status })
        typeSlowly(P, P.controls("rage.current+10>50").raw, "rage.current+10", ">60")
        P.W.key("ENTER")
        assert.are.equal("rage.current>45&rage.current+10>60", P.v.m.text)
        P.view("text")
        typeSlowly(P, P.v.code, "moving&rage.current", ">30")
        P.view("checks")
        assert.are.equal("moving&rage.current>30", P.v.m.text)
        P.press_(P.controls("rage.current>30").name.actionIcons[1].frame)
        typeSlowly(P, P.searchBox(P.dlg.children[1]), "r", "age")
        P.press("cancel", P.dlg.children[1])
        P.add("top", "add_group")
        P.pick("rage.current>30")
        P.press("move_into_group")
        typeSlowly(P, P.searchBox(P.dlg.children[1]), "ene", "mies")
        P.press("cancel", P.dlg.children[1])
        assert.are.equal("moving&rage.current>30&active_enemies>=1", P.v.m.text)
    end)

    it("read-only holds everywhere: searches close, nothing is edited, new controls are off (I2)", function()
        local P = client("enUS")
        local text_ = "rage.current>30&moving&(buff.battle_shout.up|!(rage.current+10)>50)"
        local function on()
            P.dlg:SetReadOnly(true, P.words.read_only_combat)
            P.W.settle()
        end
        local function off()
            P.dlg:SetReadOnly(false)
            P.W.settle()
            assert.are.equal(text_, P.v.m.text)
        end
        local function allOff()
            local n = 0
            L.walk(P.dlg.body, function(w)
                if w.SetDisabled and w.type ~= "HekiliKitList" and w.frame:IsVisible() then
                    n = n + 1
                    assert.is_true(w.disabled, w.type .. " is on")
                end
            end)
            assert.is_true(n > 20)
        end
        for name, evaluate in pairs({ with = moving(), without = false }) do
            P.open(text_, { evaluate = evaluate or nil })
            for _, open in ipairs({
                function() -- the group a check moves into
                    P.pick("rage.current>30")
                    P.press("move_into_group")
                end,
                function() -- a name
                    P.press_(P.controls("rage.current>30").name.actionIcons[1].frame)
                end,
                function() -- an explanation
                    P.v.open("ns:buff")
                    P.W.settle()
                end,
            }) do
                open()
                assert.are.equal(1, #P.dlg.children, name)
                on()
                assert.are.equal(0, #P.dlg.children, name)
                allOff()
                off()
            end
            local dd = P.controls("rage.current>30").op.dd
            P.press_(dd.button_cover)
            on()
            assert.is_falsy(dd.open)
            for _, expr in ipairs({ "moving", "buff.battle_shout.up", "rage.current>30" }) do -- each pick makes new tools
                P.pick(expr)
                allOff()
                P.wait(1)
                allOff()
            end
            -- a call that comes all the same (a click the client had under way)
            local m, id = P.v.m, P.v.m.selected
            P.v:Delete()
            P.v:Edit(id, m.AddCheck)
            P.v:Edit(id, m.Move, "down")
            P.v:Edit(id, m.SetNot, true)
            P.issues()[1].fix:Fire("OnClick")
            assert.are.equal(text_, m.text)
            m:SetView("text") -- whatever a draw builds is off too
            P.v:Draw()
            m:SetText("moving&" .. text_)
            m:SetView("checks")
            P.v:Draw()
            P.W.settle()
            allOff()
            m:SetText(text_)
            P.v:Draw()
            off()
            P.pick("rage.current>30")
            assert.is_falsy(P.button("delete").disabled)
            P.press("move_down")
            assert.are_not.equal(text_, m.text)
        end
    end)

    it("in combat every block is grey, in a window its caller opened read-only too, which stays so", function()
        local P = client("enUS")
        local Watch = P.ns.AplInput.Watch
        local function fight(on)
            P.H.ctl.combat = on
            P.H.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
            P.wait(1)
        end
        for _, readOnly in ipairs({ false, true }) do
            P.open("rage.current>30", {
                readOnly = readOnly,
                notice = readOnly and "Mine." or nil,
                evaluate = function()
                    return { ["rage.current>30"] = true }
                end,
            })
            Watch(P.dlg)
            assert.are.same({ "yes", "yes" }, { (P.block("top")), (P.block("result")) })
            fight(true)
            assert.are.same({ "unknown", "unknown", true }, { (P.block("top")), (P.block("result")), P.dlg.readOnly })
            fight(false)
            assert.are.same({ "yes", "yes", readOnly }, { (P.block("top")), (P.block("result")), P.dlg.readOnly })
        end
    end)

    it("a draft the Text view does not show is told there, and when the text is edited (I3)", function()
        local P = client("enUS")
        local told = P.words.not_kept:format("3+")
        P.open("moving&rage.current>30")
        P.type("rage.current>30", "value", "3+")
        P.view("text")
        assert.are.equal(told, (P.issues()[1] or {}).text)
        assert.is_falsy(P.button("accept").disabled)
        P.view("checks") -- it was only out of sight
        assert.are.equal("3+", P.controls("rage.current>30").value.value)
        assert.is_true(P.button("accept").disabled)
        P.view("text")
        P.type(nil, "code", "moving&rage.current>31", "stay")
        P.press_(P.v.views.buttons[1])
        assert.are.equal(told, (P.issues()[1] or {}).text)
        P.type("rage.current>31", "value", "32")
        assert.is_nil(P.issues()[1])
    end)

    it(
        "the issues stay while they are the same: type then Fix in one click, no jump, one click each time (I4, m5)",
        function()
            local P = client("enUS")
            local broken_ = "!(rage.current+10)>50"
            P.open("rage.current>30&" .. broken_ .. "&moving&" .. broken_ .. "&" .. broken_, { evaluate = moving() })
            local list = P.v.issues.list
            local fix = P.issues()[1].fix
            P.type("rage.current>30", "value", "45", "stay")
            P.press_(fix.button.frame)
            local want = "rage.current>45&!((rage.current+10)>50)&moving&" .. broken_ .. "&" .. broken_
            assert.are.equal(want, P.v.m.text)
            P.add("top", "add_check")
            P.reverse("active_enemies>=1")
            fix = P.issues()[2].fix
            list.view:GetScript("OnMouseWheel")(list.view, -1)
            local at = list.scroll
            P.wait(3) -- the values moved six times
            assert.are.same({ true, at }, { P.issues()[2].fix == fix, list.scroll })
            for _ = 1, 2 do
                P.pick("moving")
                P.press_(P.issues()[1].row)
                assert.are.equal(broken_, (select(2, P.row("picked"))).expr)
            end
        end
    )

    it(
        "the result nobody knows says which check it waits for; what a field takes is told before it is broken (m1, m6)",
        function()
            local P = client("enUS")
            P.open("moving&(rage.current>30|(buff.battle_shout.up&!rage.current<90))", {
                evaluate = function()
                    return { moving = true, ["rage.current>30"] = false, ["buff.battle_shout.up"] = true }
                end,
            })
            local state, said = P.block("result")
            assert.are.equal("unknown", state)
            assert.are.equal(
                "Unknown: no value right now\nThese are not known:\n" .. P.plain(P.v.summary.lines[7].said.fs:GetText()),
                said
            )
            for _, o in ipairs({
                { nil, "A yes/no condition." },
                { { resultType = "integer", min = 1 }, P.Apl.Docs.RestrictText({ resultType = "integer", min = 1 }) },
            }) do
                P.open("active_enemies>1", { restrict = o[1] })
                P.v.pill:Fire("OnEnter")
                assert.are.equal(o[2], (P.W.tooltip().lines or {})[1])
                P.v.pill:Fire("OnLeave")
            end
        end
    )

    for tag, locales in pairs({ [""] = { "enUS", "deDE" }, [" #slow"] = { "esES", "frFR", "itIT", "zhCN" } }) do
        it("a tool that is off says why, in " .. table.concat(locales, ", ") .. " (m3)" .. tag, function()
            for _, locale in ipairs(locales) do
                local P, words = client(locale), nil
                words = P.words
                P.open("moving&rage.current>30")
                for expr, off in pairs({
                    ["moving"] = { move_up = "is_first", move_out = "is_outermost", move_into_group = "no_group" },
                    ["rage.current>30"] = { move_down = "is_last" },
                }) do
                    P.pick(expr)
                    for key, why in pairs(off) do
                        local b = P.button(key)
                        assert.are.same({ true, words[why] }, { b.disabled, b.reason }, locale .. " " .. key)
                        assert.are_not.equal(locale ~= "enUS" and client("enUS").words[why], words[why])
                    end
                    for _, key in ipairs({ "duplicate", "delete" }) do
                        assert.is_falsy(P.button(key).disabled)
                    end
                end
            end
        end)
    end

    it("an evaluate that raises is asked once, told once, and again when the text changes (m7)", function()
        local P, n = client("enUS"), 0
        local bad = true
        P.open("moving&rage.current>30", {
            evaluate = function()
                n = n + 1
                return bad and n > 1 and error("its fault", 0) or { moving = true, ["rage.current>30"] = true }
            end,
        })
        assert.are.equal("yes", (P.block("result")))
        P.H.ctl.now = P.H.ctl.now + 5
        P.H.RunTimers(P.H.ctl.now)
        assert.are.same({ 2, { "its fault" } }, { n, P.H.errors })
        P.H.errors[1] = nil
        P.W.settle()
        assert.are.equal("unknown", (P.block("result")))
        bad = false
        P.type("rage.current>30", "value", "31")
        P.type("rage.current>31", "value", "30")
        assert.are.same({ 4, "yes" }, { n, (P.block("result")) })
    end)

    it("a double click on Delete deletes one (m4)", function()
        local P = client("enUS")
        P.open("moving&rage.current>30") -- and closed: its icons are in the pool
        P.pick("rage.current>30")
        P.dlg:Close()
        for _, f in ipairs(P.H.frames) do
            local w = rawget(f, "obj")
            if w and w.type == "HekiliKitIcon" and w.frame == f and not f:IsVisible() then
                f:SetFrameLevel(2) -- as if each had been the x of a search box, low in some window
            end
        end
        P.open("moving&rage.current>30&buff.battle_shout.up&rage.current<90")
        for _, expr in ipairs({ "rage.current>30", "rage.current<90" }) do -- one in the middle, and the last
            P.pick(expr)
            P.W.tick(1)
            local n, frame = #P.v.m:Rows(), P.button("delete").frame
            local r = P.W.rect(frame)
            local x, y = (r.left + r.right) / 2, (r.top + r.bottom) / 2
            for i = 1, 2 do
                P.at(x, y)
                assert.are.equal(n - 1, #P.v.m:Rows(), expr .. i)
            end
        end
        P.W.tick(1)
        P.press("delete") -- and the next click is a click again
        assert.are.equal(2, #P.v.m:Rows())
    end)

    -- items 10 to 12 of the order ----------------------------------------------------------------------------------------------------

    it("the outer group's Not writes the brackets and takes them away; it has no tools (item 10)", function()
        local P = client("enUS")
        local G = P.Apl.Docs.GROUP
        local function strip()
            return P.v.strip.value
        end
        for any, o in pairs({ ["&"] = { G.all, G.notall }, ["|"] = { G.any, G.none } }) do
            local bare = "moving" .. any .. "rage.current>30"
            P.open(bare)
            assert.is_false(P.controls("top").no.on)
            assert.are.equal(o[1], P.said():match("^[^\n]+"))
            P.reverse("top")
            assert.are.same({ "!(" .. bare .. ")", true }, { strip(), P.controls("top").no.on })
            assert.are.equal(o[2], P.said():match("^[^\n]+"))
            P.reverse("top")
            assert.are.same({ bare, false }, { strip(), P.controls("top").no.on })
            P.reverse("top")
            P.press("accept")
            assert.are.equal("!(" .. bare .. ")", text(P))
            P.open("!(" .. bare .. ")")
            assert.is_true(P.controls("top").no.on)
            P.pick("top")
            for _, key in ipairs({ "move_up", "move_down", "move_out", "move_into_group", "duplicate", "delete" }) do
                assert.is_true(P.button(key) == nil, key)
            end
            assert.is_true(next(P.v.list.details) == nil)
            assert.is_truthy(P.controls("top").any and P.adder("top", "add_check") and P.adder("top", "add_group"))
        end
        P.open("moving")
        P.reverse("top")
        assert.are.equal("!moving", strip())
        -- without a check it is grey and says why, until there is one
        P.open("moving")
        P.pick("moving", 2)
        P.press("delete")
        local no = P.controls("top").no
        assert.are.same({ "", true, P.words.no_checks }, { strip(), no.disabled, no.reason })
        P.add("top", "add_check")
        assert.are.same({ false }, { no.disabled, no.reason })
    end)

    it("blocks: green, red or grey, a mark of their own, and a sentence that says why (item 11)", function()
        local P, now = client("enUS"), nil
        P.open("rage.current>30&!(moving|buff.battle_shout.up)", {
            evaluate = function()
                return now
            end,
        })
        local function at(values)
            now = values
            P.wait(1)
        end
        local group = "!(moving|buff.battle_shout.up)"
        at({ ["rage.current"] = 42, ["rage.current>30"] = true, moving = false, ["buff.battle_shout.up"] = false })
        assert.are.same(
            { "yes", "This check is true.\nYour Rage: 42. It must be more than 30." },
            { P.block("rage.current>30") }
        )
        assert.are.same({ "no", "This check is false." }, { P.block("moving") })
        assert.are.same(
            { "yes", "This group is true.\nNone of its checks is true.\nNot is on: it turns the answer around." },
            { P.block(group) }
        )
        assert.are.same({ "yes", "The whole condition is true.\nAll of its checks are true." }, { P.block("result") })
        local marks = { P.v.summary.result.w.atlas, P.v.built[(select(2, P.row("moving"))).id].block.w.atlas }
        assert.are.same({ "common-icon-checkmark", "common-icon-redx" }, marks)
        at({ ["rage.current"] = 12, ["rage.current>30"] = false, moving = true })
        assert.are.same(
            { "no", "This check is false.\nYour Rage: 12. It must be more than 30." },
            { P.block("rage.current>30") }
        )
        assert.are.same(
            { "no", "This group is false.\nThese are true:\nYou are moving\nNot is on: it turns the answer around." },
            { P.block(group) }
        )
        assert.are.same({ "unknown", "Unknown: no value right now" }, { P.block("buff.battle_shout.up") })
        assert.are.equal("?", P.v.built[(select(2, P.row("buff.battle_shout.up"))).id].block.w.fs:GetText())
        P.type("rage.current>30", "value", "3+")
        assert.are.same({ "unknown", "Unknown: a check has an error" }, { P.block("rage.current>30") })
        assert.are.equal("no", (P.block("result"))) -- the group decides it alone
        -- the tooltip follows while the pointer stays
        local block = P.v.built[(select(2, P.row("moving"))).id].block
        block.w:Fire("OnEnter")
        at({ moving = false })
        assert.is_truthy(P.plain(P.W.tooltip().lines[1]):find("This check is false.", 1, true))
        block.w:Fire("OnLeave")
    end)

    it(
        "the pointer rests on a block: the tooltip stays through the ticks and its number follows (owner 12-23)",
        function()
            local P, rage = client("enUS"), 42
            P.open("rage.current>30&moving", {
                evaluate = function()
                    return { ["rage.current"] = rage, ["rage.current>30"] = rage > 30, moving = true }
                end,
            })
            local row = P.v.built[(select(2, P.row("rage.current>30"))).id].block.w
            for _, block in ipairs({ row, P.v.summary.lines[2].block.w }) do
                rage = 42
                P.wait(1)
                block:Fire("OnEnter") -- once: the pointer does not move again
                for _, now in ipairs({ 42, 55, 55, 12, 7, 31 }) do -- the same colour, nothing new, another colour
                    rage = now
                    P.wait(0.6)
                    local tip = P.W.tooltip()
                    assert.is_true(tip.shown)
                    assert.are.equal(block.frame, tip.owner)
                    assert.are.same({
                        now > 30 and "This check is true." or "This check is false.",
                        ("Your Rage: %d. It must be more than 30."):format(now),
                    }, { P.plain(tip.lines[1]), tip.lines[2] })
                end
                block:Fire("OnLeave")
                assert.is_false(P.W.tooltip().shown)
            end
        end
    )

    it(
        "a field that wants a number shows numbers where a row makes one, blocks where it is yes or no (item 11)",
        function()
            local P = client("enUS")
            local values = { ["active_enemies-2"] = 0, active_enemies = 2, ["active_enemies>1"] = true, moving = true }
            local function evaluate()
                return values
            end
            P.open("active_enemies-2", { restrict = { resultType = "integer", min = 1 }, evaluate = evaluate })
            for _, n in ipairs({ 1, 2 }) do
                assert.are.equal("0", P.number("active_enemies-2", n))
            end
            assert.are.equal("0", P.number("result"))
            assert.are.equal("0", P.plain(P.v.summary.lines[1].block.number.fs:GetText()))
            P.open("active_enemies>1&moving", { restrict = { resultType = "value" }, evaluate = evaluate })
            assert.are.same({ "yes", "yes" }, { (P.block("active_enemies>1")), (P.block("result")) })
            P.open("active_enemies", { evaluate = evaluate }) -- a yes/no field: a number that is not 0 is a yes
            assert.are.equal("yes", (P.block("result")))
        end
    )

    it(
        "each group's line runs from its header to the end of its own Add buttons, and none is left behind (item 12)",
        function()
            local P = client("enUS")
            local W = P.W
            local function lines(want)
                local groups, guides, xs = 0, 0, {}
                for _, row in ipairs(P.v.m:Rows()) do
                    if row.kind == "group" then
                        groups = groups + 1
                    end
                end
                for _, f in ipairs(P.v.list.frames) do
                    if f.guide and f.guide:IsShown() and f:IsShown() then
                        guides = guides + 1
                        local g, row = W.rect(f.guide), W.rect(f)
                        local last
                        for _, o in ipairs(P.v.list.frames) do
                            last = o:IsShown() and o.row and o.row.key == "+" .. f.row.key and o or last
                        end
                        assert.are.equal(1, g.width)
                        assert.are.equal(row.left + 1, g.left)
                        local buttons = W.rect(last.row.cells["not"].frame)
                        assert.is_true(g.bottom >= buttons.bottom and g.bottom <= W.rect(last).bottom)
                        assert.is_true(g.top > row.top and g.top < W.rect(last).top)
                        assert.is_nil(xs[g.left .. " " .. g.top])
                        xs[g.left .. " " .. g.top] = true
                    end
                end
                assert.are.same({ want, want }, { groups, guides })
            end
            P.open("moving&(rage.current>30|(combat&(rage.current<90|buff.battle_shout.up)))")
            lines(4)
            P.v.list.view:GetScript("OnMouseWheel")(P.v.list.view, -1)
            P.W.settle()
            assert.is_true(P.v.list.scroll > 0)
            lines(4)
            P.pick("(rage.current<90|buff.battle_shout.up)")
            P.press("move_out")
            lines(4)
            P.press("delete")
            P.W.tick(1)
            lines(3)
            P.open("") -- the outer group alone, without a check
            lines(1)
        end
    )

    -- the review's planted faults that stayed green --------------------------------------------------------------------------------

    it(
        "no timer waits after Accept; Add goes into its own group; Delete picks the next; Duplicate makes a second",
        function()
            local P = client("enUS")
            local evaluate, seen = moving()
            P.open("moving&(rage.current>30|combat)&buff.battle_shout.up", { evaluate = evaluate })
            P.pick("moving")
            P.add("(rage.current>30|combat)", "add_check")
            assert.are.equal("moving&(rage.current>30|combat|active_enemies>=1)&buff.battle_shout.up", P.v.m.text)
            P.pick("rage.current>30")
            P.press("delete")
            P.W.tick(1)
            assert.are.equal("combat", (select(2, P.row("picked"))).expr)
            P.press("duplicate")
            assert.are.equal("moving&(combat|combat|active_enemies>=1)&buff.battle_shout.up", P.v.m.text)
            local n, timers = seen.n, waiting(P)
            P.press("accept")
            P.wait(5)
            assert.are.same({ n, timers - 1 }, { seen.n, waiting(P) })
        end
    )

    it(
        "an issue's line is there with the issue alone, a group's too; the rows under it make room (owner 12-23)",
        function()
            local P = client("enUS")
            local function rows()
                local out = {}
                for i, row in ipairs(P.v.m:Rows()) do
                    local f = P.row(i == 1 and "top" or row.expr)
                    out[i] = P.W.rect(f).top - P.W.rect(P.v.list.frame).top
                end
                return out, P.v.m:Rows()[1].issues[1]
            end
            P.open("moving&combat")
            local at, issue = rows()
            assert.is_nil(issue)
            P.open("moving&combat", { restrict = { resultType = "number" } })
            local now, there = rows()
            assert.is_table(there)
            local line = P.K.Theme.size.issue
            assert.are.same({ at[1], at[2] + line, at[3] + line }, now)
        end
    )

    it("the press that leaves a box with an error moves no row before the click is done (owner 12-23)", function()
        local P = client("enUS")
        P.open("rage.current>30&moving&combat")
        local mouse = newMouse(P.H.env, P.W)
        mouse.root = P.host
        local function top()
            return P.W.rect(P.controls(P.v.m:Rows()[3].expr).no.frame).top -- the click makes moving !moving
        end
        local function leave(text, on) -- as the client does it: the press takes the keys from the box, then comes the release
            P.type("rage.current>30", "value", text, "stay")
            local at = top()
            mouse.press(P.controls(on).no.frame)
            P.controls("rage.current>30").value.edit:ClearFocus()
            for _ = 1, 3 do
                P.W.settle()
                mouse.frame()
                assert.are.equal(at, top())
            end
            mouse.up()
            P.W.settle()
            P.fine()
            return top() - at
        end
        local line = P.K.Theme.size.issue
        assert.are.equal(line, leave("3+", "moving"))
        assert.are.equal(1, P.v.m.errors)
        assert.is_true((select(2, P.row("!moving"))).negated)
        assert.is_true(P.row("rage.current>30").noteFs:IsShown())
        P.reverse("!moving")
        assert.are.equal(-line, leave("31", "moving"))
        assert.are.equal("rage.current>31&!moving&combat", P.v.m.text)
    end)

    it("a unit's own stop and the sentence's are one (addendum: the languages)", function()
        local P = client("deDE")
        P.open("moving&target.time_to_die<10", {
            evaluate = function()
                return { ["target.time_to_die"] = 34, ["target.time_to_die<10"] = false }
            end,
        })
        local _, said = P.block("target.time_to_die<10")
        assert.is_truthy(said:find("34 Sek. Nötig ist weniger als 10 Sek.", 1, true), said)
        assert.is_nil(said:find("..", 1, true))
    end)

    it(
        "the issues of another window: its own button, a place before the line, notes (review, what E2V and E3V need)",
        function()
            local P = client("enUS")
            P.open("moving")
            local page = P.G.AceGUI:Create("HekiliKitPage")
            page.frame:SetParent(P.host)
            page.frame:SetPoint("TOPLEFT", P.host, "TOPLEFT", 0, 0)
            page:SetWidth(500)
            local issue, called = { severity = "warning", code = "unused_list", args = { name = "b" }, list = "b" }, {}
            local view = P.E.IssuesView(page, {
                input = P.v.m.input,
                words = { "Fix", "Add Call in a" },
                button = function(i)
                    return i.code == "unused_list" and "Add Call in a" or nil
                end,
                where = function(i)
                    return i.list .. ": "
                end,
                fix = function(i)
                    called[#called + 1] = i
                end,
                pick = function() end,
            })
            view:Draw({ issue }, { "A comment is not in the text." })
            P.W.settle()
            local rows = {}
            for _, f in ipairs(view.list.frames) do
                if f.row then
                    rows[f.index] = f.row
                end
            end
            assert.are.equal("A comment is not in the text.", rows[1].text)
            assert.are.equal("b: No entry runs the action list b.", rows[2].text)
            local b = rows[2].cells.fix
            assert.are.equal("Add Call in a", b.button.text:GetText())
            local again = { severity = "warning", code = "unused_list", args = { name = "b" }, list = "b" }
            view:Draw({ again }, { "A comment is not in the text." }) -- the model gives new ones with each edit
            b:Fire("OnClick")
            assert.is_true(called[1] == again)
            P.G.AceGUI:Release(page)
        end
    )

    it(
        "a row's boxes stand on one line, in a window opened again and after a property picked back (review 2)",
        function()
            local P = client("enUS")
            local function one(what)
                local C = L.new(P.W, P.K)
                C.oneLine(P.v.list)
                assert.is_true(C.n > 0)
                assert.are.same({}, C.bad, what)
            end
            for _, text_ in ipairs({ MIXED, "buff.battle_shout.up&rage.current>30", MIXED }) do
                for i = 1, 3 do
                    P.open(text_)
                    one(text_ .. ", opened " .. i)
                    P.press("cancel")
                end
            end
            P.open(MIXED)
            P.pick("buff.battle_shout.up")
            P.choose("picked", "property", "remains")
            one("another property")
            P.choose("picked", "property", "up")
            one("picked back")
        end
    )

    it("the Summary's blocks say the same in the Text view, by the text as it is now (review 2)", function()
        local P = client("enUS")
        P.open("moving&rage.current>30", {
            evaluate = function()
                return {
                    ["rage.current"] = 42,
                    ["rage.current>30"] = true,
                    ["rage.current<90"] = true,
                    combat = true,
                    ["buff.battle_shout.remains"] = 5,
                    ["buff.battle_shout.remains>10"] = false,
                }
            end,
        })
        local function type_(text_)
            P.type(nil, "code", text_, "stay")
            P.press_(P.v.views.buttons[2])
        end
        P.view("text")
        assert.are.same({ "yes", "This check is true.\nYour Rage: 42. It must be more than 30." }, { P.block(3) })
        type_("rage.current<90&combat&buff.battle_shout.remains>10")
        assert.are.same({ "yes", "This check is true.\nYour Rage: 42. It must be less than 90." }, { P.block(2) })
        assert.are.same({ "yes", "This check is true." }, { P.block(3) })
        local state, said = P.block(4)
        assert.are.equal("no", state)
        assert.is_truthy(
            said:find("^This check is false%.\n.+: Time Left: 5 sec%. It must be more than 10 sec%.$"),
            said
        )
        P.view("checks")
        assert.are.same({ "no", said }, { P.block("buff.battle_shout.remains>10") })
        P.open("moving&(")
        type_("moving&combat")
        assert.are.same({ "unknown", "Unknown: no value right now" }, { P.block(2) })
        -- a draft in the Checks view is not in the text
        P.open("moving&rage.current>30")
        P.type("rage.current>30", "value", "3+")
        P.view("text")
        assert.are.same({ "unknown", "Unknown: no value right now" }, { P.block(3) })
    end)

    it("every value that is not kept is told, not only the first (review 2)", function()
        local P = client("enUS")
        local function told()
            local out = {}
            for i, issue in ipairs(P.issues()) do
                out[i] = issue.text
            end
            return out
        end
        local both = { P.words.not_kept:format("3+"), P.words.not_kept:format("8+") }
        P.open("moving&rage.current>30&rage.current<90")
        P.type("rage.current>30", "value", "3+")
        P.type("rage.current<90", "value", "8+")
        P.view("text")
        assert.are.same(both, told())
        P.type(nil, "code", "moving&rage.current>31", "stay")
        P.press_(P.v.views.buttons[1])
        assert.are.same(both, told())
    end)

    it("an issue whose words change while the values move says the new ones, in both places (review 2)", function()
        local P, n = client("enUS"), 0
        P.open("active_enemies-2", {
            restrict = { resultType = "integer", min = 1 },
            evaluate = function()
                return { ["active_enemies-2"] = n }
            end,
        })
        for _, now in ipairs({ -1, -2 }) do
            n = now
            P.wait(1)
            local want = P.Apl.Docs.IssueText(P.v.m.issues[1])
            assert.is_truthy(want:find(tostring(now), 1, true), want)
            assert.are.equal(want, P.issues()[1].text)
            assert.are.equal(want, P.row("active_enemies-2", 2).noteFs:GetText())
        end
    end)

    it("a window dragged larger gives its rows the room, and takes it back (review 2)", function()
        local P = client("enUS")
        P.open(MIXED)
        local high = P.v.list.frame:GetHeight()
        P.host:SetSize(800, 860)
        P.W.settle()
        P.wait(0.1) -- a drag's last size is laid out a moment later at most (ui_kit_dialog_spec)
        local more = P.v.list.frame:GetHeight()
        P.host:SetSize(800, 608)
        P.W.settle()
        P.wait(0.1)
        assert.are.same({ high + 252, high }, { more, P.v.list.frame:GetHeight() })
    end)

    it("a condition longer than its strip ends in a fade, a short one does not (review 2)", function()
        local P = client("enUS")
        P.host:SetSize(1160, 820)
        P.open(("active_enemies>1&"):rep(30) .. "moving")
        local fade = P.v.strip.fade
        assert.is_true(fade ~= nil and fade:IsVisible())
        P.open("moving")
        fade = P.v.strip.fade
        assert.is_false(fade ~= nil and fade:IsVisible())
        P.host:SetSize(800, 608)
    end)

    it("a setting with choices can only be the same or not", function()
        local P = client("enUS")
        local key, choice
        for _, g in ipairs(P.names.groups("setting")) do
            for _, item in ipairs(g.items) do
                if item.choices then
                    key, choice = item.key, item.choices[1].write
                end
            end
        end
        P.open("settings." .. key .. "=" .. choice)
        P.pick("settings." .. key .. "=" .. choice, 2)
        local c = P.controls("picked")
        P.press_(c.op.dd.button_cover)
        local offered = {}
        for _, it in c.op.dd.pullout:IterateItems() do
            offered[it.userdata.value] = true
        end
        assert.are.same({ ["="] = true, ["!="] = true }, offered)
        P.W.key("ESCAPE")
    end)

    for tag, locales in pairs({ [""] = { "enUS", "deDE" }, [" #slow"] = { "esES", "frFR", "itIT", "zhCN" } }) do
        it("the layout rules hold in " .. table.concat(locales, ", ") .. tag, function()
            local names = 0
            for _, locale in ipairs(locales) do
                local P = client(locale)
                P.open(
                    "!(moving&(rage.current>30|(buff.battle_shout.up&rage.current<90)|!cooldown.mortal_strike.ready))"
                )
                for _, picked in ipairs({
                    "rage.current>30",
                    "buff.battle_shout.up",
                    "buff.battle_shout.up&rage.current<90",
                }) do
                    for _, row in ipairs(P.v.m:Rows()) do
                        if row.expr == picked or row.expr == "(" .. picked .. ")" then
                            P.pick(row.expr)
                        end
                    end
                    local C = L.new(P.W, P.K)
                    C.dialog(P.dlg)
                    C.all(P.dlg.body)
                    C.spacing(P.dlg.body)
                    local bad, cut = broken(P, C)
                    assert.are.same({}, bad, locale .. " " .. picked)
                    names = names + cut
                    assert.is_true(C.n > 50)
                end
                P.pick("rage.current>30")
                for _, o in ipairs(P.v.m:Operators()) do
                    if o.key ~= "" then
                        P.choose("picked", "op", o.key)
                        assert.are.equal(P.Apl.Docs.OP[o.key].label, P.controls("picked").op.dd.text:GetText())
                        assert.are.same({}, (broken(P, L.new(P.W, P.K))), locale .. " " .. o.key)
                    end
                end
                P.choose("picked", "op", ">")
                for _, size in ipairs({ { 801, 608 }, { 960, 700 }, { 1160, 820 } }) do -- the window it fills, dragged larger
                    P.host:SetSize(size[1], size[2])
                    P.W.settle()
                    P.wait(0.1)
                    assert.are.equal(size[1] - 16, P.dlg.width)
                    local C = L.new(P.W, P.K)
                    C.dialog(P.dlg)
                    C.all(P.dlg.body)
                    C.spacing(P.dlg.body)
                    local bad, cut = broken(P, C)
                    assert.are.same({}, bad, locale .. " " .. size[1])
                    names = names + cut
                end
                P.host:SetSize(800, 608)
                local deep = "moving&(rage.current>30|(buff.battle_shout.up&!(rage.current+10)>50))"
                for state, set in pairs({
                    ["a wrong value"] = function()
                        P.open(deep)
                        P.type("rage.current>30", "value", "3+")
                    end,
                    ["the text"] = function()
                        P.open(deep)
                        P.view("text")
                    end,
                    ["a text with an error"] = function()
                        P.open("moving&(")
                    end,
                    ["combat"] = function()
                        P.open(deep)
                        P.dlg:SetReadOnly(true, P.words.read_only_combat)
                    end,
                    ["a number"] = function()
                        P.open("active_enemies-2", {
                            restrict = { resultType = "integer", min = 1 },
                            evaluate = function()
                                return { ["active_enemies-2"] = 12345.6 }
                            end,
                        })
                        assert.are.equal("12345.6", P.number("result"))
                    end,
                    ["deep groups, whose names are cut"] = function()
                        P.open("moving&(combat|(moving&(combat|(moving&(combat|debuff.sunder_armor.remains<90)))))")
                    end,
                    ["nothing"] = function()
                        P.open("")
                    end,
                }) do
                    set()
                    P.W.settle()
                    local C = L.new(P.W, P.K)
                    C.dialog(P.dlg)
                    C.all(P.dlg.body)
                    C.spacing(P.dlg.body)
                    local bad, cut = broken(P, C)
                    assert.are.same({}, bad, locale .. ", " .. state)
                    names = names + cut
                end
            end
            assert.is_true(names > 0) -- else no cut name was looked at
        end)
    end

    it("a long Summary shows five lines and scrolls; the total under it stays (V12, V13)", function()
        local P = client("enUS")
        P.open("moving&(rage.current>30|(buff.battle_shout.up&rage.current<90)|!cooldown.mortal_strike.ready)", {
            resultLabel = "Label Result",
        })
        local card, total = P.v.summary.card, P.v.summary.total
        local at, high = P.W.rect(total.frame).top, card.frame:GetHeight()
        assert.is_true(card.scrollMax > 0)
        local shown = 0
        for _, l in ipairs(P.v.summary.lines) do
            local r = P.W.visibleRect(l.row.frame)
            shown = shown + (r and math.abs(r.height - l.row.frame:GetHeight()) < 0.01 and 1 or 0)
        end
        assert.are.equal(5, shown)
        card.view:GetScript("OnMouseWheel")(card.view, -1)
        assert.is_true(card.scroll > 0)
        assert.are.same({ at, "Label Result" }, { P.W.rect(total.frame).top, total.fs:GetText() })
        P.open("moving")
        assert.are.equal(high, P.v.summary.card.frame:GetHeight()) -- as high with one line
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

    it(
        "20 checks: opening, one edit and one pick stay fast (R4: 50 ms on a PC at rest, 100 here; TIMING=1 prints them)",
        function()
            -- a plain client: the player's harness walks every frame there is at each Show, hundreds of times what the kit costs
            local ww = require("Forever.helpers.warrior_world")
            local H = require("Game.harness.headless").new({ character = ww.character(), pack = ww.PACK })
            H.FontMetrics(7, 14)
            H.env.PixelUtil.GetPixelToUIUnitFactor = function()
                return 1
            end
            local ns, host = H.ns, H.env.CreateFrame("Frame", nil, H.env.UIParent)
            host.IsVisible = function()
                return true
            end
            local names, parts, dlg = ns.AplInput.Names(H.Hekili.State.spec.id, {}), {}, nil
            for i = 1, 20 do
                parts[i] = "rage.current>" .. i
            end
            local function none() end
            local function ms(what, n, fn)
                local t = os.clock()
                for i = 1, n do
                    fn(i)
                end
                t = (os.clock() - t) * 1000 / n
                if os.getenv("TIMING") then
                    print(("%s: %.1f ms"):format(what, t))
                end
                assert.is_true(t < 100, what .. " took " .. t) -- the rule is 50 at rest; other builds share this PC
            end
            ms("open", 1, function()
                dlg = ns.AplEditor.EditConditions.Open({
                    title = "Edit Conditions",
                    text = table.concat(parts, "&"),
                    contract = ns.Apl,
                    names = names,
                    strings = ns.AplInput.Strings(),
                    pack = ns.AplInput.CodePack(ns.Apl, names),
                    parent = host,
                    onAccept = none,
                    onCancel = none,
                })
            end)
            local v = dlg.view
            local rows = v.m:Rows()
            assert.are.equal(21, #rows)
            ms("pick", 20, function(i)
                v.m:Select(rows[2 + i % 10].id)
                v:Draw()
            end)
            ms("value", 20, function(i)
                v:Edit(v.m.selected, v.m.SetValue, tostring(100 + i))
            end)
            ms("add and delete", 10, function()
                v:Edit(rows[1].id, v.m.AddCheck)
                v:Delete()
            end)
            -- the values moved, at most twice a second: only blocks and numbers are drawn again
            v:Draw()
            local values = {}
            dlg.view.m.input.evaluate = function()
                return values
            end
            v.m:Evaluate()
            collectgarbage("stop")
            local kb = collectgarbage("count")
            ms("values", 10, function(i)
                for n = 1, 20 do
                    values["rage.current>" .. n] = i % 2 == 0
                end
                v.m:Evaluate()
                v:Draw(true)
            end)
            kb = (collectgarbage("count") - kb) / 10
            collectgarbage("restart")
            if os.getenv("TIMING") then
                print(("values: %.1f KB"):format(kb))
            end
            assert.is_true(kb < 40, "a look at the values takes " .. kb .. " KB")
            assert.are.same({}, H.errors)
            assert.is_truthy(v.list.viewH) -- it was laid out
        end
    )

    it("the gallery's card: every button opens the window, and says what came back", function()
        local P = editor.client({ locale = "enUS", gallery = true })
        local Open, last = P.E.EditConditions.Open, nil
        P.E.EditConditions.Open = function(input)
            last = Open(input)
            return last
        end
        local card = P.G.page.children[#P.G.page.children]
        local buttons = card.children[1].children
        assert.are.equal(9, #buttons)
        for i, b in ipairs(buttons) do
            last = nil
            b:Fire("OnClick")
            P.W.settle()
            P.wait(1)
            assert.are.equal("open", last and last.status, b.raw)
            last:Press(i == 1 and "accept" or "cancel")
            P.W.settle()
            P.fine()
            local said = card.children[2].fs:GetText()
            assert.is_truthy(said:find(i == 1 and "Accepted: " or "Cancelled: cancel", 1, true), b.raw .. ": " .. said)
        end
        P.E.EditConditions.Open = Open
    end)
end)
