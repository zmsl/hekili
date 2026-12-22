-- tests/Forever/apl_edit_conditions_view_spec.lua (L2409 lane E1V; code design 8.9 T1-T7, matrix V1-V4, V7, V13, V15, V16, V22,
-- V29, V37-V41, V75): the Edit Conditions window (src/Hekili/UI/Kit/AplEditor/ConditionView.lua), worked as a player works it.
local editor = require("Forever.helpers.condition_editor")
local L = require("Forever.helpers.layout_checks")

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
            P.pick("moving", 2)
            P.press("add_check")
            P.choose("category", "cooldown")
            P.press_(P.v.controls.name.actionIcons[1].frame)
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
            P.pick("active_enemies") -- the condition itself; its one check has the same text
            P.pick("active_enemies", 2)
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

-- the layout rules' violations in the window. A game name does not break, so a deep row's narrow name column may cut it: the
-- pointer has it whole
local function broken(P, C)
    local left, cut = {}, 0
    for _, line in ipairs(C.bad) do
        -- a text in a row half in view
        local scrolled = P.v.list.scrollMax > 0 and line:find("^HekiliKitText past the bottom edge")
        left[#left + 1] = not scrolled and line ~= "HekiliKitText: fs is cut" and line or nil
    end
    for _, w in ipairs(P.v.list.children) do
        if w.type == "HekiliKitText" and w.fs:IsTruncated() then
            cut = cut + 1
            local tip = w.tip and w.spans[1].key and w.tip(w.spans[1].key)
            left[#left + 1] = not (tip and (tip.spell or tip.item or tip.title)) and "no hover for a cut name" or nil
        end
    end
    local function whole(w) -- every other text
        for _, c in ipairs(w ~= P.v.list and w.children or {}) do
            left[#left + 1] = c.type == "HekiliKitText" and c.fs:IsTruncated() and "cut: " .. c.fs:GetText() or nil
            whole(c)
        end
    end
    whole(P.dlg.body)
    -- a drop-down may cut what it shows, in every language: its tooltip has it whole
    for key, c in pairs(P.v.controls or {}) do
        if c.type == "HekiliKitChoice" then
            local shown = c.dd.text:GetText()
            P.H.env.GameTooltip:Hide()
            c:HoverIn()
            local said = table.concat(P.W.tooltip().lines or {}, "\n")
            left[#left + 1] = (shown or "") == "" and key .. " shows nothing" or nil
            left[#left + 1] = shown and not said:find(shown, 1, true) and key .. " has no hover: " .. shown or nil
            c:HoverOut()
        end
    end
    return left, cut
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
            P.pick("rage.current>30")
            P.type("value", "45")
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
            P.pick("rage.current>30")
            P.type("value", "45", "escape")
            assert.are.same({ "30", MIXED }, { P.v.controls.value.value, P.v.m.text })
            P.type("value", "45", "stay")
            P.press("move_down") -- one click: it leaves the box and does what it says
            local moved = "buff.battle_shout.up&(!cooldown.mortal_strike.ready|rage.current>45)"
            assert.are.equal(moved, P.v.m.text)
            local up, op = P.button("move_up"), P.v.controls.op
            P.type("value", "4+")
            -- only a value: the same controls, for the click that left the box may be on them
            assert.is_true(P.button("move_up") == up and P.v.controls.op == op)
            assert.are.same({ "4+", moved }, { P.v.controls.value.value, P.v.m.text })
            assert.are.equal(P.v.m.reason, P.button("accept").reason)
            assert.is_true(P.button("accept").disabled)
            P.press("cancel")
            P.open("rage.current>30")
            P.pick("rage.current>30", 2)
            P.type("value", "moving&")
            P.choose("op", "")
            assert.are.equal(P.words.not_kept:format("moving&"), P.v.issues.list:GetRow("kept").text)
        end
    )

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
        local line = P.v.summary.lines[1]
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
            assert.is_true(P.W.rect(P.v.summary.card.frame).bottom <= P.W.rect(P.dlg.foot.frame).top)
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
            assert.is_true(P.button("fix").disabled)
            P.wait(2)
            assert.is_true(P.button("fix").disabled)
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
                    bar = P.v.bar,
                }) do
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
            P.open("nobody.knows&these.words&here.at&all.of")
            assert.is_true(#P.v.m.issues > 2)
            assert.are.same(still, places())
            P.open("moving&(rage.current>30|(buff.battle_shout.up&rage.current<90))")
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
        end
    )

    it("Escape closes an open drop-down first, then the window", function()
        local P = client("enUS")
        P.open(MIXED)
        P.pick("rage.current>30")
        P.press_(P.v.controls.op.dd.button_cover)
        P.W.key("ESCAPE")
        P.W.settle()
        assert.are.same({ "open", false }, { P.dlg.status, P.v.controls.op.dd.open or false })
        P.W.key("ESCAPE")
        assert.are.same({ "escape" }, P.done)
    end)

    it("the text view: long as it is, a line break is a space; an error keeps it there and says so", function()
        local P = client("enUS")
        P.open("moving")
        P.view("text")
        P.type("code", "rage.current>30&\n(moving", "stay")
        P.view("checks")
        assert.are.same({ "text", true }, { P.v.m.view, P.button("accept").disabled })
        assert.are.equal("error", P.v.issues.list:GetRow(1).marker)
        P.type("code", "rage.current>30&\nmoving", "stay")
        P.view("checks")
        P.press("accept")
        assert.are.equal("rage.current>30& moving", text(P))
    end)

    it(
        "closed, it leaves nothing: its controls are back in the pool, no timer waits, the caller's data is as it was",
        function()
            local P = client("enUS")
            local restrict = { resultType = "integer", min = 1 }
            local function waiting()
                local n = 0
                for _, t in ipairs(P.H.timers) do
                    n = n + (not t.cancelled and t.iter == math.huge and 1 or 0)
                end
                return n
            end
            local before = waiting()
            P.open("active_enemies", {
                restrict = restrict,
                evaluate = function()
                    return {}
                end,
            })
            local v, dlg = P.v, P.dlg
            P.pick("active_enemies", 2)
            P.choose("op", ">")
            P.type("value", "7", "stay")
            P.press("cancel")
            P.wait(1)
            assert.is_nil(dlg.status)
            assert.is_nil(P.W.focus())
            for _, w in ipairs({ v.list, v.code, v.views, v.issues.list, v.summary.card }) do
                assert.is_true(P.G.AceGUI.objPools[w.type][w] ~= nil, w.type)
            end
            assert.are.equal(before, waiting())
            assert.are.same({ resultType = "integer", min = 1 }, restrict)
        end
    )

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
                    local bad, cut = broken(P, C)
                    assert.are.same({}, bad, locale .. " " .. picked)
                    names = names + cut
                    assert.is_true(C.n > 50)
                end
                P.pick("rage.current>30")
                for _, o in ipairs(P.v.m:Operators()) do
                    if o.key ~= "" then
                        P.choose("op", o.key)
                        assert.are.equal(P.Apl.Docs.OP[o.key].label, P.v.controls.op.dd.text:GetText())
                        assert.are.same({}, (broken(P, L.new(P.W, P.K))), locale .. " " .. o.key)
                    end
                end
                P.choose("op", ">")
                -- the window has one width; its body holds the rules when it is given more
                for _, more in ipairs({ 1, 80, 160 }) do
                    P.dlg.body:SetWidth(P.E.EditConditions.WIDTH - 2 * P.K.Space("l") + more)
                    P.W.settle()
                    P.fine()
                    local C = L.new(P.W, P.K)
                    C.all(P.dlg.body)
                    assert.are.same({}, (broken(P, C)), locale .. " + " .. more)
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
        assert.are.equal(5 * card.lineH, card.bodyShown)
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

    it("20 checks: opening, one edit and one pick stay under 50 ms each (R4; TIMING=1 prints them)", function()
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
            assert.is_true(t < 50, what .. " took " .. t)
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
            v:Edit(v.m.SetValue, tostring(100 + i))
        end)
        ms("add and delete", 10, function()
            v:Add(v.m.AddCheck)
            v:Delete()
        end)
        assert.are.same({}, H.errors)
        assert.is_truthy(v.list.viewH) -- it was laid out
    end)

    it("the gallery's card: every button opens the window, and says what came back", function()
        local P = editor.client({ locale = "enUS", gallery = true })
        local Open, last = P.E.EditConditions.Open, nil
        P.E.EditConditions.Open = function(input)
            last = Open(input)
            return last
        end
        local card = P.G.page.children[#P.G.page.children]
        local buttons = card.children[1].children
        assert.are.equal(8, #buttons)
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
