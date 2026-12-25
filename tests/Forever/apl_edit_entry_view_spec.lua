-- tests/Forever/apl_edit_entry_view_spec.lua (L2409 lane E2V, step 1): the Edit Entry window's edits reach its entry, and the
-- caller hears of them once. The window's own rules (layout, combat, languages) come with step 2 of the lane.
local entries = require("Forever.helpers.entry_editor")
local L = require("Forever.helpers.layout_checks")

describe("the Edit Entry window", function()
    local P
    setup(function()
        P = entries.client({})
    end)

    local function control(rec, key)
        return P.v[rec].built[key].field.w
    end

    it("hands back what its fields were set to", function()
        P.entry({ action = "rend", criteria = "rage.current>=10" })
        control("display", "caption"):Fire("OnFocusLost", "Bleed")
        P.v.enabled:Fire("OnValueChanged", false)
        P.press("accept")
        assert.are.equal(1, #P.done)
        assert.are.same({ caption = true, enabled = true }, P.done[1].changed)
        assert.are.equal("Bleed", P.done[1].entry.caption)
    end)

    it("shows another type's fields when the type changes", function()
        P.entry({ action = "rend" })
        control("action", "type"):Fire("OnValueChanged", "variable")
        assert.is_table(P.v.action.built.var_name)
        assert.is_nil(P.v.action.built.action)
        assert.is_true(P.dlg.buttons[2].widget.disabled) -- it has no name yet
    end)

    it("lists a modifier that is added, its child under it, and takes both away", function()
        P.entry({ action = "rend" })
        P.press("add_modifier")
        P.dlg.children[1]:Close()
        P.v:Edit("Add", "cycle_targets")
        P.v:Edit("Set", "max_cycle_targets", "3")
        assert.are.equal(1, P.v.modifiers.built.max_cycle_targets.shown.indent)
        P.v.modifiers.built.cycle_targets.shown.cells.remove:Fire("OnClick")
        assert.is_nil(P.v.modifiers.built.cycle_targets)
        assert.are.same({}, P.v.m:Result().changed)
    end)

    it("takes the conditions from Edit Conditions, and the caller hears only the outer Accept", function()
        P.entry({ action = "rend", criteria = "rage.current>=10" })
        P.v:OpenConditions("criteria")
        local inner = P.dlg.children[1]
        inner.view.m:SetText("rage.current>=20")
        inner:Press("accept")
        assert.are.equal(0, #P.done)
        assert.are.equal("rage.current>=20", P.v.m.entry.criteria)
        P.press("cancel")
        assert.are.same({ "cancel" }, P.done)
    end)

    -- the list's frame of the field `key` in the card `rec`, as the player sees it
    local function row(rec, key)
        for _, f in ipairs(P.v[rec].list.frames) do
            if f:IsVisible() and f.row and f.row.key == key then
                return f
            end
        end
        error("no row " .. key)
    end
    -- what the pointer reads on `frame`
    local function hover(frame)
        P.H.env.GameTooltip:Hide()
        frame:GetScript("OnEnter")(frame)
        local said = table.concat(P.W.tooltip().lines or {}, "\n")
        frame:GetScript("OnLeave")(frame)
        return P.plain(said)
    end

    it(
        "offers Target Condition with its help and its messages; min: leaves Accept on and Edit Conditions shut (L2510)",
        function()
            P.entry({ action = "rend" })
            P.v:Edit("Add", "target_if")
            local f = row("modifiers", "target_if")
            assert.is_truthy(hover(f):find("Which enemy this entry is for.", 1, true))
            assert.is_truthy(hover(f):find("Click for more.", 1, true))
            P.press_(f)
            assert.is_truthy(L.find(P.dlg.children[1].body, function(w) -- the details stand there, not in the tooltip
                return w.fs and (w.fs:GetText() or ""):find("Target swaps need Allow Target Swaps", 1, true)
            end))
            P.dlg.children[1]:Close()
            local edit = P.v.modifiers.built.target_if.shown.cells.edit
            P.v:Edit("Set", "target_if", "min:target.time_to_die")
            P.W.settle()
            assert.is_true(edit.disabled)
            assert.is_falsy(P.dlg.buttons[2].widget.disabled)
            assert.is_truthy(P.issues()[1].text:find("Hekili cannot compare enemies", 1, true))
            assert.is_truthy(hover(edit.frame):find("Hekili cannot compare enemies", 1, true))
            P.v:Edit("Set", "target_if", "first:target.casting") -- names.swap: the real lookup's
            P.W.settle()
            assert.is_falsy(edit.disabled)
            assert.is_truthy(P.issues()[1].text:find("target.casting for another enemy", 1, true))
            P.press("accept")
            assert.are.equal("target.casting", P.done[1].entry.target_if)
        end
    )

    -- clicks into the box of the field `key`, writes `text` over what is there; how: a key that leaves it, or nil: it keeps the keys
    local function write(rec, key, text, how)
        local e = control(rec, key).edit
        e:SetFocus()
        e:HighlightText()
        e:SetText("")
        P.W.type(text)
        if how then
            P.W.key(how)
        end
        P.W.settle()
        P.fine()
    end
    local function fight(on)
        P.H.ctl.combat = on
        P.H.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
        P.wait(1)
    end

    it(
        "never writes into a box that has the keys; what was typed counts on Enter, on leaving it and when a fight starts",
        function()
            local n = 0
            P.entry(
                { action = "rend", criteria = "rage.current>=10", caption = "old", target_if = "debuff.rend.down" },
                {
                    evaluate = function()
                        n = n + 1
                        return { ["rage.current>=10"] = n % 2 == 0 }
                    end,
                }
            )
            P.ns.AplInput.Watch(P.dlg)
            for _, f in ipairs({ { "display", "caption", "new " }, { "modifiers", "target_if", "debuff.rend.up" } }) do
                write(f[1], f[2], f[3])
                P.wait(1)
                assert.are.equal(f[3], control(f[1], f[2]).edit:GetText())
                assert.are_not.equal(f[3], P.v.m:TextOf(f[2]))
                P.W.key("ENTER")
                P.W.settle()
                assert.are.equal(f[3]:trim(), P.v.m:TextOf(f[2]))
                assert.are.equal(f[3]:trim(), control(f[1], f[2]).edit:GetText())
                write(f[1], f[2], "moving", "ESCAPE") -- the old one is back
                assert.are.equal(f[3]:trim(), P.v.m:TextOf(f[2]))
                assert.are.equal(f[3]:trim(), control(f[1], f[2]).edit:GetText())
            end
            write("display", "caption", "typed")
            P.v.enabled:Fire("OnValueChanged", false) -- another edit meanwhile
            assert.are.equal("typed", control("display", "caption").edit:GetText())
            fight(true)
            fight(false)
            assert.are.equal("typed", P.v.m:TextOf("caption"))
        end
    )

    it("says in an empty box what goes in", function()
        P.entry({ action = "rend", label = "x" })
        local function hint(key)
            local w = control("display", key)
            return w.placeFs:IsShown() and w.placeFs:GetText() or nil
        end
        assert.are.equal("Shown when you pause and point at the icon.", hint("description"))
        assert.are.equal("Spell, spell:ID, item:ID or file ID", hint("icon"))
        assert.are.equal("Not set", hint("icon_if"))
        assert.are.equal("Not set", hint("caption"))
        assert.is_nil(hint("label"))
        write("display", "icon_if", "moving")
        assert.is_nil(hint("icon_if"))
        P.W.key("ENTER")
        assert.is_nil(hint("icon_if"))
    end)

    it("takes an icon by its spell, item or file, shows it, and finds one in the search beside it", function()
        P.entry({ action = "rend", icon = "136006" })
        local w, shown = control("display", "icon"), nil
        w.previewTex.SetTexture = function(_, t)
            shown = t
        end
        w:SetValue(w.value)
        assert.are.equal(136006, shown)
        local Spell = P.ns.Facade.C_Spell
        local real = Spell.GetSpellTexture
        Spell.GetSpellTexture = function(spell)
            return type(spell) == "number" and 1e6 + spell or nil -- a name it does not know has none
        end
        local names = P.ns.AplInput.Names(P.H.Hekili.State.spec.id, {})
        Spell.GetSpellTexture = real
        P.entry({ action = "rend", icon = "136006" }, { names = names })
        w, shown = control("display", "icon"), nil
        w.previewTex.SetTexture = function(_, t)
            shown = t
        end
        write("display", "icon", "spell:772", "ENTER") -- the engine reads a file: that is what the entry gets
        assert.are.equal("1000772", P.v.m:TextOf("icon"))
        assert.are.equal(1000772, shown)
        assert.is_true(P.v.m.accept)
        write("display", "icon", "no such thing", "ENTER")
        assert.are.equal("no_icon", P.v.m.issues[1].code)
        assert.is_true(P.v.m.accept)
        P.v.display.built.icon.shown.cells.edit:Fire("OnClick")
        P.W.settle()
        local square
        for _, f in ipairs(P.searchList(P.dlg.children[1]).frames) do
            square = square or f:IsVisible() and f.row and f.row.key and f
        end
        local key = square.row.key
        P.press_(square)
        P.press("accept")
        assert.are.equal(key, P.v.m:TextOf("icon"))
        assert.are.same({}, P.v.m.issues)
    end)

    it(
        "has no check box for a modifier that is on: its row says so; one that is off or holds a condition is told",
        function()
            P.entry({ action = "rend", use_off_gcd = 1, cycle_targets = 0, chain = "rage.current>10", strict = 1 })
            assert.is_nil(P.v.modifiers.built.use_off_gcd.field)
            assert.are.equal("HekiliKitToggle", control("modifiers", "cycle_targets").type)
            assert.are.equal("rage.current>10", control("modifiers", "chain").value)
            assert.is_true(control("modifiers", "chain").readOnly)
            control("modifiers", "cycle_targets"):Fire("OnValueChanged", true)
            assert.is_nil(P.v.modifiers.built.cycle_targets.field)
            P.v.modifiers.built.use_off_gcd.shown.cells.remove:Fire("OnClick")
            assert.is_nil(P.v.modifiers.built.use_off_gcd)
            assert.are.equal("rage.current>10", P.v.m:Result().entry.chain)
        end
    )

    it("Display starts open, also with nothing set in it; the player's own fold holds until an issue", function()
        P.entry({ action = "rend" })
        assert.are.same({ false, "Not set" }, { P.v.display.card.collapsed, P.v.display.card.summary })
        P.v.display.card:SetCollapsed(true)
        P.v:Edit("Set", "caption", "a")
        assert.are.same({ true, "Caption" }, { P.v.display.card.collapsed, P.v.display.card.summary })
        P.v:Edit("Set", "caption", "")
        assert.are.same({ true, "Not set" }, { P.v.display.card.collapsed, P.v.display.card.summary })
        P.v:Edit("Set", "caption", "|T132155:0|t1234567890123456789012")
        assert.is_false(P.v.display.card.collapsed)
        P.entry({ action = "rend", label = "a", caption = "b" })
        assert.are.same({ false, "Caption, Label" }, { P.v.display.card.collapsed, P.v.display.card.summary })
        P.entry({ action = "rend", icon_if = "nope.nope" })
        assert.are.same({ false, true }, { P.v.display.card.collapsed, P.v.display.card.issue })
    end)

    it("a field's issue stands under it as soon as it is there, and takes its line with it (owner 12-23)", function()
        P.entry({ action = "rend", caption = "a" })
        local list = P.v.display.list
        local function now(text)
            P.v:Edit("Set", "caption", text)
            P.W.settle()
            for _, f in ipairs(list.frames) do
                if f:IsShown() and f.row.key == "caption" then
                    return list.total, f.noteFs and f.noteFs:IsShown() and f.noteFs:GetText() or nil
                end
            end
        end
        local high, said = now("b")
        assert.is_nil(said)
        assert.are.same(
            { high + P.K.Theme.size.issue, "Caption text should be 20 characters or less." },
            { now("123456789012345678901") }
        )
        assert.are.same({ high }, { now("b") })
    end)

    -- whether the player sees all of `frame` in the form
    local function seen(frame)
        local view = P.v.form.view
        P.W.settle()
        return frame:IsVisible() and frame:GetTop() <= view:GetTop() + 1 and frame:GetBottom() >= view:GetBottom() - 1
    end
    local function issue(code)
        for i, x in ipairs(P.v.m.issues) do
            if x.code == code then
                P.press_(P.issues()[i].row)
                return
            end
        end
        error("no issue " .. code)
    end

    it("an issue leads to its field: its card opens, it scrolls into view and has the keys", function()
        P.entry({
            action = "rend",
            criteria = "rage.nope>1",
            icon_if = "rage.current>",
            cycle_targets = 1,
            max_cycle_targets = "0.5",
            line_cd = "5",
            use_off_gcd = 1,
            chain = 1,
            label = "x",
        })
        assert.is_true(P.v.m.errors > 0)
        P.v.display.card:SetCollapsed(true)
        P.v.action.card:SetCollapsed(true)
        local code
        for _, i in ipairs(P.v.m.issues) do
            code = i.key == "icon_if" and i.code or code
        end
        issue(code)
        local w = control("display", "icon_if")
        assert.is_false(P.v.display.card.collapsed)
        assert.is_true(seen(w.frame))
        assert.is_true(w.keys)
        assert.are.equal(1, #P.v.criteria.issues) -- "nope" is coloured where it stands
        P.v.conditions:SetCollapsed(true)
        issue("unknown_name") -- the conditions have no box here: their card is what there is
        assert.is_false(P.v.conditions.collapsed)
        assert.is_true(seen(P.v.criteria.frame))
        assert.is_false(w.keys)
    end)

    it(
        "an issue of a modifier whose parent is off leads to the parent's row, one of the ability to its picker",
        function()
            P.entry({ action = "rend", max_cycle_targets = "0.5", target_if = "target.casting" })
            for _, i in ipairs(P.v.m.issues) do
                P.v:GoTo(i)
            end
            P.v.modifiers.card:SetCollapsed(true)
            P.v:GoTo({ key = "max_cycle_targets" })
            assert.is_false(P.v.modifiers.card.collapsed)
            assert.is_true(seen(P.v.modifiers.built.cycle_targets.shown.cells.remove.frame))
            P.v:GoTo({ key = "action" })
            assert.is_true(seen(control("action", "action").frame))
            P.v:GoTo({ key = "nobody_has_it" }) -- options of another type: nothing to lead to
        end
    )

    it("a font that gives a line no height divides nothing by 0, which the client raises on", function()
        local measure = P.K.TextHeight
        finally(function()
            P.K.TextHeight = measure
        end)
        P.K.TextHeight = function(text, ...)
            return text == "0" and 0 or measure(text, ...)
        end
        P.entry({ action = "rend", criteria = "rage.current>=10" })
        for _, card in ipairs({ P.v.form, P.v.summary.card }) do
            assert(card.maxLines > 0 and card.maxLines < 1e5, card.maxLines) -- no Lua here raises: x/0 is inf
            assert.are.equal(1, card.lineH)
        end
        P.v.form:ScrollTo(P.v.display.card.frame, 0)
        assert(P.v.form.scroll == P.v.form.scroll and P.v.form.scroll < math.huge)
    end)

    it("tells when an edit has taken a comment, once it is gone", function()
        P.entry({ action = "rend", criteria = "rage.current>=10 -- mine", label = "x" })
        assert.are.same({}, P.issues())
        P.v:Edit("Set", "criteria", "rage.current>=20")
        P.W.settle()
        assert.are.equal("The comment in Conditions is gone.", P.issues()[1].text)
        assert.is_truthy(P.v.m.accept)
    end)

    local ENTRY = {
        action = "rend",
        criteria = "rage.current>=10",
        target_if = "min:target.time_to_die",
        line_cd = "5",
        cycle_targets = 0,
        caption = "x",
    }
    -- the controls of the form a player could use now
    local function live()
        local out = {}
        for _, rec in ipairs(P.v.lists) do
            for key, b in pairs(rec.built) do
                for column, w in pairs(b.shown.cells) do
                    if not w.disabled and not w.readOnly then
                        out[#out + 1] = key .. " " .. column
                    end
                end
            end
        end
        table.sort(out)
        return out
    end

    it(
        "in a fight everything is off, the blocks are grey and an open search closes; after it all is as it was",
        function()
            P.entry(ENTRY, {
                evaluate = function()
                    return { ["rage.current>=10"] = true }
                end,
            })
            P.ns.AplInput.Watch(P.dlg)
            local before = live()
            assert.is_true(#before > 8)
            assert.are.equal("yes", P.v.summary.result.state)
            P.press("add_modifier")
            fight(true)
            assert.are.same({}, live())
            assert.are.equal(0, #P.dlg.children)
            assert.are.same({ "unknown", true, true }, {
                P.v.summary.result.state,
                P.v.enabled.disabled,
                P.dlg.buttons[2].widget.disabled,
            })
            P.wait(1) -- the ticker draws again
            assert.are.same({}, live())
            P.v.modifiers.built.line_cd.shown.cells.remove:Fire("OnClick")
            P.v:GoTo({ key = "caption" })
            assert.is_falsy(control("display", "caption").keys)
            fight(false)
            assert.are.same(before, live()) -- the "{ }" of the min: text is still off
            assert.are.equal("yes", P.v.summary.result.state)
            assert.is_falsy(P.dlg.buttons[2].widget.disabled)
            assert.are.same({}, P.v.m:Result().changed)
            fight(true)
            P.press("cancel") -- leaving is no edit
            assert.are.same({ "cancel" }, P.done)
            fight(false)
        end
    )

    it("a window its caller opened read-only stays so after a fight, its conditions too", function()
        P.entry(ENTRY, { readOnly = true, notice = "Mine." })
        P.ns.AplInput.Watch(P.dlg)
        assert.are.same({}, live())
        fight(true)
        fight(false)
        assert.are.same({}, live())
        assert.is_true(P.dlg.readOnly)
    end)

    it(
        "Edit Conditions over it goes read-only with it and comes back with what was typed; only then is it accepted",
        function()
            P.entry(ENTRY, {
                evaluate = function()
                    return { ["rage.current>=10"] = true }
                end,
            })
            P.ns.AplInput.Watch(P.dlg)
            P.press_(P.v.conditions.action.frame)
            local inner = P.dlg.children[1]
            assert.are.equal("yes", inner.view.summary.result.state)
            local value = inner.view.built[inner.view.m:Rows()[2].id].controls.value
            value.edit:SetFocus()
            value.edit:SetText("")
            P.W.type("25")
            fight(true)
            assert.are.equal("open", inner.status)
            assert.are.same({ true, true, "unknown" }, {
                inner.readOnly,
                inner.buttons[2].widget.disabled,
                inner.view.summary.result.state,
            })
            fight(false)
            assert.is_falsy(inner.readOnly)
            inner:Press("accept")
            assert.are.equal("rage.current>=25", P.v.m:TextOf("criteria"))
            assert.are.equal(0, #P.done)
            P.press("accept")
            assert.are.same({ criteria = true }, P.done[1].changed)
        end
    )

    it(
        "says Not set where there are no conditions, and what the block of Label's and Icon's condition is about",
        function()
            P.entry({ action = "rend", enabled = true, label = "x", icon = "1" })
            assert.are.equal("Not set", P.plain(P.v.criteria.placeFs:GetText()))
            assert.is_true(P.v.criteria.placeFs:IsVisible())
            for key, says in pairs({ criteria = "Action Result", label_if = "Label Result", icon_if = "Icon Result" }) do
                P.v:OpenConditions(key)
                P.W.settle()
                local inner = P.dlg.children[1]
                assert.are.equal(says, P.plain(inner.view.summary.total.fs:GetText()))
                inner:Close()
            end
            P.v:Edit("Set", "criteria", "moving")
            assert.is_false(P.v.criteria.placeFs:IsShown())
        end
    )

    it("Action Result is what the engine tests: the Target Condition and the Conditions together", function()
        local health, rage = "target.health.pct<=20", "rage.current>=0"
        local now = { [health] = false, [rage] = true }
        local function evaluate(texts, key)
            local out = {}
            for _, text in ipairs(texts) do
                if text == (key == "target_if" and health or rage) then
                    out[text] = now[text]
                end
            end
            return out
        end
        local function states()
            local out = {}
            for i, l in ipairs(P.v.summary.lines) do
                out[i] = l.row.frame:IsShown() and l.block.state or nil
            end
            return table.concat(out, " ") .. " = " .. P.v.summary.result.state
        end
        local entry = { action = "rend", enabled = true, target_if = health, criteria = rage }
        P.entry(entry, { evaluate = evaluate })
        assert.are.equal("Target Condition\nTarget: Health Percent is at most 20%\nYou have at least 0 Rage", P.said())
        assert.are.equal("no no yes = no", states())
        local lines = P.v.summary.lines
        assert.are.equal(
            "The whole condition is false.\nThese are false:\nTarget: Health Percent is at most 20%\n"
                .. "The entry may still be shown for another enemy, as a target swap.",
            hover(lines[1].block.w.frame)
        )
        assert.are.equal(
            "The whole condition is false.\nThese are false:\nTarget Condition",
            hover(P.v.summary.result.w.frame)
        )
        now[health] = true
        P.wait(1)
        assert.are.equal("yes yes yes = yes", states())
        assert.are.equal(
            "The whole condition is true.\nThese are true:\nTarget Condition\nConditions",
            hover(P.v.summary.result.w.frame)
        )
        now[rage] = false
        P.wait(1)
        assert.are.equal("yes yes no = no", states())
        now[health] = nil -- one is surely false: a sure no, whatever the other is
        P.wait(1)
        assert.are.equal("unknown unknown no = no", states())
        assert.are.equal(
            "The whole condition is false.\nThese are false:\nConditions",
            hover(P.v.summary.result.w.frame)
        )
        now[health], now[rage] = false, nil
        P.wait(1)
        assert.are.equal("no no unknown = no", states())
        now[health] = true -- nothing false and one unknown: nobody knows
        P.wait(1)
        assert.are.equal("yes yes unknown = unknown", states())
        now[health], now[rage] = nil, false
        P.wait(1)
        P.dlg:SetReadOnly(true, "a fight")
        assert.are.equal("unknown unknown unknown = unknown", states())
        P.dlg:SetReadOnly(false)
        -- one the engine does not read, and none: the Conditions alone, as before
        for _, target in ipairs({ "min:target.time_to_die", "" }) do
            P.v:Edit("Set", "target_if", target)
            assert.are.equal("You have at least 0 Rage", P.said())
            assert.are.equal("no = no", states())
        end
        -- one that does not compile: beside Conditions it counts as none; alone the entry is skipped, never a yes
        local names = setmetatable({
            swap = function()
                return true
            end,
        }, { __index = P.names })
        P.entry(entry, { evaluate = evaluate, names = names })
        assert.are.equal("You have at least 0 Rage", P.said())
        now[health] = nil
        P.entry({ action = "rend", enabled = true, target_if = health }, { evaluate = evaluate, names = names })
        assert.are.equal("unknown", P.v.summary.result.state)
        -- the words true and false need no reader
        now[rage] = nil
        for text, is in pairs({
            ["true"] = "yes",
            ["!true"] = "no",
            ["false"] = "no",
            ["!false"] = "yes",
            ["moving|true"] = "yes",
            ["(true)&moving"] = "unknown",
        }) do
            P.entry({ action = "rend", enabled = true, criteria = text }, { evaluate = evaluate })
            assert.are.equal(is, P.v.summary.result.state, text)
            P.entry({ action = "rend", enabled = true, target_if = text, criteria = "true" }, { evaluate = evaluate })
            assert.are.equal(is, P.v.summary.result.state, "target_if " .. text)
        end
        -- an ability that never swaps: no word of another enemy
        P.entry({ action = "battle_shout", enabled = true, target_if = health }, { evaluate = evaluate })
        assert.is_nil(hover(P.v.summary.lines[1].block.w.frame):find("another enemy", 1, true))
    end)

    it("another ability picked: no value of the saved one, here and in Edit Conditions, until it is back", function()
        local asked = 0
        P.entry({ action = "rend", enabled = true, criteria = "cost>10", target_if = "cast_time<1" }, {
            evaluate = function(texts)
                asked = asked + 1
                local out = {}
                for _, text in ipairs(texts) do
                    out[text] = true
                end
                return out
            end,
        })
        assert.are.equal("yes", P.v.summary.result.state)
        P.v:Edit("Set", "action", "battle_shout")
        assert.are.equal("unknown", P.v.summary.result.state)
        assert.are.equal("unknown", P.v.summary.lines[1].block.state)
        asked = 0
        P.wait(1)
        assert.are.equal("unknown", P.v.summary.result.state)
        assert.are.equal(0, asked)
        for _, key in ipairs({ "criteria", "target_if" }) do
            assert.is_nil(P.v.m:Open(key).evaluate)
        end
        P.v:Edit("Set", "action", "rend")
        assert.are.equal("yes", P.v.summary.result.state)
        assert.is_function(P.v.m:Open("criteria").evaluate)
    end)

    it("an entry no editor changes has its Enabled and its conditions, and says why no more", function()
        P.entry({ action = "sequence", window_name = "w", steps = {} })
        assert.are.same({ false, true }, { P.v.modifiers.card.frame:IsShown(), P.v.conditions.frame:IsShown() })
        assert.truthy(
            hover(P.v.action.built.type.field.w.frame):find("Only its conditions can be changed here", 1, true)
        )
        assert.is_false(P.v.display.card.frame:IsShown())
        P.v.enabled:Fire("OnValueChanged", false)
        P.press("accept")
        assert.are.same({ enabled = true }, P.done[1].changed)
    end)

    -- the layout rules on the window as it stands, at every place its form scrolls to; how many cut names there are
    local function rules(what)
        local cut = 0
        P.W.settle()
        for _ = 1, 40 do
            local C, at = L.new(P.W, P.K), P.v.form.scroll
            C.dialog(P.dlg)
            C.all(P.dlg.body)
            C.spacing(P.dlg.body)
            local bad, n = P.broken(C)
            assert.are.same({}, bad, ("%s, scrolled %d"):format(what, at or 0))
            assert.is_true(C.n > 20)
            cut = cut + n
            P.wheel(1)
            if P.v.form.scroll == at then
                return cut
            end
        end
        error("it scrolls for ever")
    end

    local STATES = {
        ["an entry without options"] = function()
            P.entry({ action = "rend", enabled = true })
        end,
        ["every modifier and every option"] = function()
            P.entry({ action = "rend", enabled = true, criteria = "moving&(rage.current>30|buff.battle_shout.up)" })
            for _ = 1, 3 do -- a child can be added once its parent is there
                for _, group in ipairs(P.v.m:Addable()) do
                    for _, f in ipairs(group.items) do
                        P.v.m:Add(f.key)
                    end
                end
            end
            for _, f in ipairs(P.v.m:Fields("display")) do
                P.v.m:Set(f.key, f.control == "icon" and "132155" or "moving")
            end
            P.v:Draw()
        end,
        ["errors in three cards"] = function()
            P.entry({ action = "nobody", criteria = "moving&", target_if = "rage.current>", label_if = "moving moving" })
            assert.is_true(P.v.m.errors > 2)
        end,
        ["a variable with a notice"] = function()
            local words = P.ns.L
            P.entry(
                { action = "variable", var_name = "ab", op = "setif", value = "rage.current-5", value_else = "1" },
                {
                    notice = words["This entry gave an error in play: %s"]:format("1: a || b")
                        .. "\n"
                        .. words["Built-in priority. Updates replace your changes; copy it to keep them."],
                }
            )
        end,
        ["a fight"] = function()
            P.entry(ENTRY)
            P.dlg:SetReadOnly(true, P.words.read_only_combat)
        end,
        ["no type to edit"] = function()
            P.entry({ action = "restart_sequence", window_name = "a", enabled = true })
        end,
    }
    for tag, locales in pairs({ [""] = { "enUS", "deDE" }, [" #slow"] = { "esES", "frFR", "itIT", "zhCN" } }) do
        it("the layout rules hold in " .. table.concat(locales, ", ") .. tag, function()
            local was = P
            finally(function()
                P = was
            end)
            for _, locale in ipairs(locales) do
                P = entries.client({ locale = locale })
                for _, size in ipairs({ { 800, 608 }, { 960, 700 }, { 1160, 820 } }) do
                    P.host:SetSize(size[1], size[2])
                    for state, set in pairs(STATES) do
                        set()
                        rules(("%s %d, %s"):format(locale, size[1], state))
                    end
                end
            end
        end)
    end

    it(
        "dragged wider and back, nothing jumps: with the panes one under the other, and side by side (V88 to V90)",
        function()
            STATES["every modifier and every option"]()
            for _, range in ipairs({ { 800, 1120, 9, false }, { 1160, 1280, 4, true } }) do
                local bad, widths, reflows, returns = L.sweep(P.W, P.K, 40, function(width)
                    P.host:SetSize(width, 700)
                    P.W.settle()
                    P.wait(0.1) -- a dialog draws at most ten times a second while its window is dragged
                    assert.are.equal(range[4], P.v.wide)
                    return P.dlg.body
                end, function(C, root)
                    C.all(root)
                    C.spacing(root)
                    C.bad[#C.bad + 1] = P.broken(C)[1]
                end, range[1], range[2])
                assert.are.same({}, bad)
                assert.are.same({}, returns)
                assert.are.same({ range[3], 0 }, { widths, reflows })
            end
            P.host:SetSize(800, 608)
        end
    )

    it(
        "opening and one edit stay fast (50 and 20 ms on a PC at rest, twice that here; TIMING=1 prints them)",
        function()
            -- a plain client, as Edit Conditions' "20 checks": the player's harness walks every frame at each Show, 99 % of its time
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
            host.GetSize = function()
                return 800, 608
            end
            local I, dlg, names = ns.AplInput, nil, nil
            local function ms(what, most, n, fn)
                local t = os.clock()
                for i = 1, n do
                    fn(i)
                end
                t = (os.clock() - t) * 1000 / n
                if os.getenv("TIMING") then
                    print(("%s: %.1f ms"):format(what, t))
                end
                assert.is_true(t < 2 * most, what .. " took " .. t)
            end
            local values = {}
            local function open()
                names = I.Names(H.Hekili.State.spec.id, H.Hekili.DB.profile.packs[ww.PACK].lists)
                dlg = ns.AplEditor.EditEntry.Open({
                    title = "Edit Entry",
                    entry = {
                        action = "overpower",
                        enabled = true,
                        criteria = "rage.current>30&(buff.battle_shout.up|cooldown.mortal_strike.remains>2)",
                        caption = "Now",
                        description = "x",
                        cycle_targets = 1,
                        max_cycle_targets = "3",
                        target_if = "rage.current>5",
                        line_cd = "3",
                        focus = 2,
                    },
                    contract = ns.Apl,
                    names = names,
                    strings = I.Strings(),
                    pack = I.CodePack(ns.Apl, names),
                    info = I.Info(ns.Apl, names),
                    parent = host,
                    evaluate = function()
                        return values
                    end,
                    onAccept = function() end,
                    onCancel = function() end,
                })
            end
            ms("open", 50, 1, open)
            ms("close", 50, 1, function()
                dlg:Close()
            end)
            ms("open again", 50, 1, open)
            local v, passes = dlg.view, ns.UIKit.passes
            ms("edit", 20, 20, function(i)
                v:Edit("Set", "caption", "c" .. i)
            end)
            ms("values", 20, 20, function(i)
                values = { ["rage.current>30"] = i % 2 == 0 }
                v.m:Conditions():Evaluate()
                v:Draw()
            end)
            assert.is_true(ns.UIKit.passes > passes) -- it was laid out
            assert.are.equal("c20", v.m.entry.caption)
            assert.are.same({}, H.errors)
        end
    )

    it("the gallery's card: every button opens the window, and says what came back", function()
        local G = entries.client({ locale = "enUS", gallery = true })
        local Open, last = G.E.EditEntry.Open, nil
        G.E.EditEntry.Open = function(input)
            last = Open(input)
            return last
        end
        local card
        for _, c in ipairs(G.G.page.children) do
            card = c.title and c.title:GetText() == "Edit Entry" and c or card
        end
        local seen = {}
        for i, b in ipairs(card.children[1].children) do
            last = nil
            b:Fire("OnClick")
            G.W.settle()
            G.wait(1)
            assert.are.equal("open", last and last.status, b.raw)
            seen[i] = last.view.m.errors
            last:Press(i == 1 and "accept" or "cancel")
            G.W.settle()
            G.fine()
            local said = card.children[2].fs:GetText()
            assert.truthy(said:find(i == 1 and "Accepted: " or "Cancelled: cancel", 1, true), b.raw .. ": " .. said)
        end
        assert.are.same({ 0, 0, 3, 0, 1, 0, 0 }, seen) -- the new one has no ability yet
        G.E.EditEntry.Open = Open
    end)
end)
