-- tests/Forever/apl_edit_entry_view_spec.lua (L2409 lane E2V, step 1): the Edit Entry window's edits reach its entry, and the
-- caller hears of them once. The window's own rules (layout, combat, languages) come with step 2 of the lane.
local entries = require("Forever.helpers.entry_editor")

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
        P.v:OpenConditions("criteria", "Conditions")
        local inner = P.dlg.children[1]
        inner.view.m:SetText("rage.current>=20")
        inner:Press("accept")
        assert.are.equal(0, #P.done)
        assert.are.equal("rage.current>=20", P.v.m.entry.criteria)
        P.press("cancel")
        assert.are.same({ "cancel" }, P.done)
    end)
end)
