-- tests/Forever/ui_kit_select_spec.lua (APL editor plan, lane K3; design 2.5, 8.1 V2, V3, V5, V6, V8): the field that names
-- one thing of many (HekiliKitSelect): a drop-down filled when it opens, and a "…" that opens the search pop-up. Then V6's
-- contract for every form row: help is in the tooltip, never on the row, and neither help nor an issue moves anything.
local contract = require("Forever.helpers.kit_contract")
local input = require("vendor.wowui-harness.input")

local C, W, K, host, log
before_each(function()
    C = contract.new()
    W, K = C.W, C.K
    host = C.host(900, 700, 40, 30)
    log = {}
end)
after_each(function()
    assert.are.same({}, C.H.errors)
end)

local function put(typeName, width, use)
    local w = C.AceGUI:Create(typeName)
    w.frame:SetParent(host)
    w.frame:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
    w.frame:Show()
    use(w)
    w:SetWidth(width)
    W.settle()
    return w
end

-- the tooltip's lines
local function said()
    local out = {}
    for i, l in ipairs(W.tooltip().shown and W.tooltip().lines or {}) do
        out[i] = type(l) == "table" and (l.text or l[1]) or l
    end
    return table.concat(out, " / ")
end

describe("the UI kit select field", function()
    local groups, asked
    local function select(more, width, cell)
        local o = {
            label = "Name",
            tip = "What the check looks at.",
            value = "claw",
            getGroups = function()
                asked = asked + 1
                return groups
            end,
            search = {
                title = "Abilities",
                words = { accept = "Accept", cancel = "Cancel", none = "No matches" },
                parent = host,
            },
            noSearch = "Nothing to search",
            unknown = "Not in the list: %s. Kept as written.",
            onChange = function(key)
                log[#log + 1] = key
            end,
        }
        for k, v in pairs(more or {}) do
            o[k] = v or nil
        end
        return put("HekiliKitSelect", width or 600, function(w)
            w:SetForm(not cell)
            w:SetOptions(o)
        end)
    end
    before_each(function()
        asked = 0
        groups = {
            { label = "Class", items = { { key = "claw", text = "Claw" }, { key = "bite", text = "{spell:6603}" } } },
            { label = "Racial", items = { { key = "fury", text = "Blood Fury", disabled = true } } },
        }
    end)

    local function toggle(w)
        input.Click(w.dd.button_cover)
        W.settle()
    end
    -- the open drop-down's entries
    local function entries(w)
        local out = {}
        for i, it in w.dd.pullout:IterateItems() do
            out[i] = (it.type:match("Header") and "[%s]" or it.disabled and "(%s)" or "%s"):format(it.text:GetText())
        end
        return table.concat(out, " ")
    end
    local function dots(w)
        return w.actionIcons[1]
    end

    it("shows the name and hands out the key, from the drop-down; it asks for the data only then", function()
        local own, n0 = { host }, #W.host.frames
        local w = select()
        toggle(w) -- AceGUI names its entries in the global table: made here, used again inside
        C.AceGUI:Release(w)
        for i = n0 + 1, #W.host.frames do
            own[#own + 1] = W.host.frames[i]
        end
        asked = 0
        C.sealed(function()
            w = select({
                get = function(key)
                    return key == "claw" and groups[1].items[1] or key == "bite" and groups[1].items[2] or nil
                end,
            })
            assert.are.same({ "claw", "Claw", 0 }, { w.value, w.dd.text:GetText(), asked })
            toggle(w)
            assert.are.same({ "[Class] Claw <spell 6603> [Racial] (Blood Fury)", 1 }, { entries(w), asked })
            for _, it in w.dd.pullout:IterateItems() do
                if it.userdata.value == "bite" then
                    input.Click(it.frame)
                end
            end
            assert.are.same({ "bite", "<spell 6603>", { "bite" } }, { w.value, w.dd.text:GetText(), log })
            assert.is_falsy(w.dd.open)
            toggle(w) -- filled anew
            assert.are.same({ "[Class] Claw <spell 6603> [Racial] (Blood Fury)", 2 }, { entries(w), asked })
            assert.are.equal("<spell 6603>", w.dd.text:GetText())
            toggle(w)
            C.AceGUI:Release(w)
        end, own, { groups = groups })
        assert.is_nil(w.value)
    end)

    it("shows what the caller has now each time it opens", function()
        local w = select()
        toggle(w)
        toggle(w)
        groups[2] = nil
        groups[1].items[1] = { key = "maul", text = "Maul" }
        toggle(w)
        assert.are.equal("[Class] Maul <spell 6603>", entries(w))
    end)

    it("marks the value in the opened list; a group's second name is on its header", function()
        groups[1].sub = "Abilities"
        groups[3] = { sub = "Lone", items = { { key = "x", text = "X" } } }
        local w = select({ value = "bite" })
        toggle(w)
        local s = entries(w):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        assert.are.equal("[Class  Abilities] Claw <spell 6603> [Racial] (Blood Fury) [Lone] X", s)
        local ticked = {}
        for _, it in w.dd.pullout:IterateItems() do
            if it.type == "Dropdown-Item-Toggle" and it:GetValue() then
                ticked[#ticked + 1] = it.userdata.value
            end
        end
        assert.are.same({ "bite" }, ticked)
    end)

    it("another word for a thing: its entry is marked and picked in the search, the word stays the value", function()
        local w = select({
            value = "talon",
            get = function(key)
                return key == "talon" and groups[1].items[1] or nil
            end,
        })
        assert.are.same({ "talon", "claw", "Claw" }, { w.value, w.item.key, w.dd.text:GetText() })
        toggle(w)
        assert.is_true(w.dd.pullout.items[2]:GetValue())
        assert.are.same({ "talon", "Claw" }, { w.value, w.dd.text:GetText() })
        toggle(w)
        input.Click(dots(w).frame)
        assert.are.equal("claw", w.picker.selected)
        w.picker:Close()
        assert.are.same({ "talon", {} }, { w.value, log })
    end)

    it("closed, it keeps no entry; the name stays", function()
        local w = select()
        assert.are.equal(0, #w.dd.pullout.items)
        toggle(w)
        assert.are.equal(5, #w.dd.pullout.items)
        toggle(w)
        assert.are.same({ 0, "Claw" }, { #w.dd.pullout.items, w.dd.text:GetText() })
        toggle(w)
        input.Click(w.dd.pullout.items[3].frame)
        assert.are.same({ 0, "<spell 6603>", "bite" }, { #w.dd.pullout.items, w.dd.text:GetText(), w.value })
    end)

    it("the pull-out goes back to AceGUI's pool as it came, whatever a fill meets; OnClosed is passed on", function()
        local closed = 0
        groups[1].items[2] = { text = "No key" }
        local w = select()
        w:SetCallback("OnClosed", function()
            closed = closed + 1
        end)
        local frame = w.dd.pullout.itemFrame
        toggle(w)
        assert.is_nil(rawget(frame, "GetChildren"))
        assert.are.equal("[Class] Claw [No key] [Racial] (Blood Fury)", entries(w))
        assert.are.equal(0, closed)
        toggle(w)
        assert.are.equal(1, closed)
        w.dd.AddItem = function() -- what else can go wrong
            error("no entry", 0)
        end
        pcall(toggle, w)
        assert.is_nil(rawget(frame, "GetChildren"))
        assert.is_truthy(table.concat(C.H.errors, " "):find("no entry", 1, true))
        w.dd.AddItem = nil
        C.H.errors[1] = nil
    end)

    it("names that come late fill the open list once a frame; none of it after it closed or was released", function()
        local names, spell = {}, C.H.ns.Facade.C_Spell
        spell.GetSpellInfo = function(id)
            return names[id] and { name = "Name " .. id, iconID = 1 } or nil
        end
        for i = 1, 20 do
            groups[1].items[i] = { key = i, text = "{spell:" .. i .. "}" }
        end
        local w = select({ value = 1 })
        toggle(w)
        local asked0 = asked
        local function late(from, to)
            for i = from, to do
                names[i] = true
                C.H.Fire("SPELL_DATA_LOAD_RESULT", i, true)
            end
        end
        late(1, 10)
        assert.are.equal(asked0, asked)
        assert.are.equal(23, #w.dd.pullout.items) -- not blank meanwhile
        C.H.RunTimers(C.env.GetTime() + 1)
        assert.are.equal(asked0 + 1, asked)
        assert.are.same({ "<spell 1>", "<spell 10>", "11" }, {
            w.dd.text:GetText(),
            w.dd.pullout.items[11].text:GetText(),
            w.dd.pullout.items[12].text:GetText(),
        })
        late(11, 12)
        toggle(w)
        C.H.RunTimers(C.env.GetTime() + 1)
        assert.are.same({ asked0 + 1, 0 }, { asked, #w.dd.pullout.items })
        toggle(w)
        asked0 = asked
        late(13, 14)
        C.AceGUI:Release(w)
        local other = select({ label = "Other" })
        assert.are.equal(w, other)
        toggle(other)
        asked0 = asked
        C.H.RunTimers(C.env.GetTime() + 1)
        assert.are.equal(asked0, asked)
    end)

    it("one search at a time: a second click, with no window over it, leaves the first one be", function()
        local w = select({ search = { title = "Free", words = { accept = "Accept", cancel = "Cancel" } } })
        input.Click(dots(w).frame)
        local dlg = w.picker
        dots(w):Fire("OnClick")
        assert.are.equal(dlg, w.picker)
        C.AceGUI:Release(w)
        assert.is_nil(dlg.status)
        assert.are.same({}, log)
    end)

    it("turned off, or given other data, it closes its search and its list", function()
        for _, change in ipairs({
            function(w)
                w:SetDisabled(true, "Off.")
            end,
            function(w)
                w:SetOptions({ items = { { key = "z", text = "Z" } }, value = "z" })
            end,
        }) do
            local w = select()
            input.Click(dots(w).frame)
            local dlg = w.picker
            change(w)
            assert.is_nil(w.picker)
            assert.is_nil(dlg.status)
            C.AceGUI:Release(w)
            w = select()
            toggle(w)
            change(w)
            assert.is_falsy(w.dd.open)
            C.AceGUI:Release(w)
        end
        assert.are.same({}, log)
    end)

    it("an entry has its help in the opened list too, and says why it is off", function()
        groups[2].items[1].reason = "Not learned."
        groups[1].items[2].tip = "Its own"
        local w = select({
            itemTip = function(i)
                return { title = "About " .. i.key }
            end,
        })
        toggle(w)
        local items = w.dd.pullout.items
        for i, want in pairs({ [2] = "About claw", [3] = "Its own", [5] = "About fury / Not learned." }) do
            input.Fire(items[i].frame, "OnEnter")
            assert.are.equal(want, said())
            input.Fire(items[i].frame, "OnLeave")
            assert.are.equal("", said())
        end
        input.Fire(items[2].frame, "OnEnter")
        input.Click(items[2].frame) -- it goes, and its tooltip with it
        assert.are.equal("", said())
    end)

    it("the caller's own search: asked with the query, its chips and the field's data beside it", function()
        local queries = {}
        local function odd(i)
            return i.key == "bite"
        end
        local w = select({
            search = {
                parent = host,
                words = {},
                chips = { { key = "all", text = "All" }, { key = "odd", text = "Odd", match = odd } },
                search = function(query)
                    queries[#queries + 1] = query
                    return { { label = "Found", items = groups[1].items } }
                end,
            },
        })
        for _, own in ipairs({ true, false }) do
            if not own then -- none: the names are searched, not the options table called
                w = select()
            end
            input.Click(dots(w).frame)
            local box, chips = unpack(w.picker.body.children[1].children)
            box.edit:SetText("cl")
            box.edit:GetScript("OnTextChanged")(box.edit, true)
            local list = w.picker.body.children[2]
            assert.are.equal(own and 3 or 2, #list.rows)
            if own then
                input.Click(chips.buttons[2])
                assert.are.same({ 2, "bite" }, { #list.rows, list.rows[2].key })
            end
            w.picker:Close()
        end
        assert.are.same({ "cl", "cl" }, queries)
    end)

    it("the opened list is as wide as its longest entry, however narrow the field", function()
        groups[1].items[1].text = "A name far wider than the narrow field it stands in"
        local w = select({}, 110, true)
        toggle(w)
        local need = K.TextWidth(groups[1].items[1].text, "GameFontHighlightSmall")
        assert.is_true(w.dd.pullout.frame:GetWidth() > need)
        assert.is_true(w.dd.frame:GetWidth() < need)
    end)

    it("… opens the search on the field's own data and takes its pick; a cancel changes nothing", function()
        local w = select()
        input.Click(dots(w).frame)
        local dlg = w.picker
        assert.are.equal("claw", dlg.selected)
        dlg:Close()
        assert.are.same({ "claw", {} }, { w.value, log })
        input.Click(dots(w).frame)
        w.picker.body.children[2]:Step(1)
        w.picker:Press("accept")
        assert.are.same({ "bite", { "bite" }, "<spell 6603>" }, { w.value, log, w.dd.text:GetText() })
        assert.is_nil(w.picker)
        -- the field goes while its search is open: the search goes with it, and a later user hears nothing
        input.Click(dots(w).frame)
        dlg = w.picker
        C.AceGUI:Release(w)
        assert.is_nil(dlg.status)
        assert.are.same({ "bite" }, log)
    end)

    it("with nothing to search … is there, off, and says why", function()
        local w = select({ search = false })
        assert.is_true(dots(w).frame:IsVisible())
        assert.is_true(dots(w).disabled)
        input.Click(dots(w).frame)
        assert.is_nil(w.picker)
        input.Fire(dots(w).frame, "OnEnter")
        assert.are.equal("Nothing to search", said())
        toggle(w)
        assert.is_true(w.dd.open)
    end)

    it("a key that is not in the list stays as written, with a sign and a warning, until another is picked", function()
        local w = select({ value = "clw|x" })
        assert.are.equal("clw|x", w.value)
        assert.is_truthy(w.dd.text:GetText():find("Indicator%-Yellow.* clw||x$"))
        assert.are.same({ "Not in the list: clw||x. Kept as written.", "warning" }, { w.issue, w.issueTone })
        toggle(w)
        assert.is_truthy(w.dd.text:GetText():find("clw||x", 1, true))
        toggle(w)
        input.Click(dots(w).frame)
        assert.is_nil(w.picker.selected)
        w.picker:Close()
        assert.are.same({}, log)
        w:SetValue("claw")
        assert.is_nil(w.issue)
        w:SetIssue("The caller's own") -- stays
        w:SetValue("bite")
        assert.are.equal("The caller's own", w.issue)
        w:SetValue(nil) -- nothing chosen yet is no mistake
        assert.are.equal("", w.dd.text:GetText())
    end)

    it("such a key may be of any type", function()
        local w = select({ value = true })
        assert.are.equal("Not in the list: true. Kept as written.", w.issueFs:GetText())
    end)

    it("a name that comes late is drawn, in the closed field and in the open list", function()
        local name
        C.H.ns.Facade.C_Spell.GetSpellInfo = function()
            return name and { name = name, iconID = 1 } or nil
        end
        local w = select({ value = "bite" })
        assert.are.equal("6603", w.dd.text:GetText())
        toggle(w)
        name = "Bite"
        C.H.Fire("SPELL_DATA_LOAD_RESULT", 6603, true)
        C.H.RunTimers(C.env.GetTime() + 1)
        assert.are.equal("<spell 6603>", w.dd.text:GetText())
        assert.are.equal("[Class] Claw <spell 6603> [Racial] (Blood Fury)", entries(w))
        assert.is_true(w.dd.open)
    end)

    it("in a cell: the drop-down, then the … at the end, nothing else; a name it cuts is in the tooltip", function()
        local w = select({}, 100, true)
        local f, dd, more = W.rect(w.frame), W.rect(w.dd.frame), W.rect(dots(w).frame)
        assert.are.same({ f.left, f.right }, { dd.left, more.right })
        assert.are.equal(K.Space("xs"), more.left - dd.right)
        assert.are.same({ f.top, f.bottom }, { more.top, more.bottom })
        assert.is_false(w.label:IsVisible())
        input.Fire(w.frame, "OnEnter")
        assert.are.equal("Name / What the check looks at.", said())
        input.Fire(w.frame, "OnLeave")
        W.set(
            "IsTruncated",
            function(fs) -- the stock text's anchors say how wide it is; the harness has no template for them
                return fs == w.dd.text
            end
        )
        groups[1].items[1].text = "Anameofonewordfartoolongforit"
        w = select({
            itemTip = function(i)
                return { title = "not shown", kind = "Help for " .. i.key }
            end,
        }, 100, true)
        input.Fire(w.frame, "OnEnter")
        local s = said()
        assert.is_truthy(s:find("Anameofonewordfartoolongforit\n.*Help for claw"), s)
        assert.is_nil(s:find("not shown"))
    end)

    it("off: the drop-down and the … are, with the field's reason", function()
        local w = select({ disabled = true, reason = "Read-only in combat." })
        assert.is_true(w.dd.disabled)
        input.Click(dots(w).frame)
        assert.is_nil(w.picker)
        input.Fire(dots(w).frame, "OnEnter")
        assert.is_truthy(said():find("Read-only in combat.", 1, true))
    end)

    it("comes back clean from the pool", function()
        local host2 = host
        local clean, again = C.recycles("HekiliKitSelect", function(w)
            w.frame:SetParent(host2)
            w:SetForm(true)
            w:SetOptions({
                label = "L",
                tip = "T",
                value = "x",
                items = { { key = "a", text = "A" } },
                unknown = "%s?",
                disabled = true,
                reason = "Off",
                onChange = print,
            })
            w:SetWidth(300)
        end)
        assert.are.same(clean, again)
        clean, again = C.recycles("HekiliKitSelect", function(w) -- as a cell: its name hidden, its … another size
            w.frame:SetParent(host2)
            w:SetForm(false)
            w:SetOptions({ label = "L", value = "a", items = { { key = "a", text = "A" } }, search = {} })
            w:SetWidth(120)
            K.RelayoutAll()
        end)
        assert.are.same(clean, again)
    end)
end)

describe("help and issues on a form row (V6)", function()
    local function options(o)
        return function(w, help)
            o.tip, o.help = help, help
            w:SetOptions(o)
        end
    end
    local TYPES = {
        HekiliKitInput = options({ label = "Name", value = "x" }),
        HekiliKitCode = options({ label = "Name", text = "x" }),
        HekiliKitSelect = options({ label = "Name", value = "a", items = { { key = "a", text = "A" } } }),
        HekiliKitChoice = function(w, help)
            w:SetLabel("Name")
            w:SetList({ a = "A" }, { "a" })
            w:SetValue("a")
            w:SetTooltip(help)
        end,
        HekiliKitToggle = function(w, help)
            w:SetLabel("Name")
            w:SetTooltip(help)
        end,
        HekiliKitSlider = function(w, help)
            w:SetLabel("Name")
            w:SetSliderValues(0, 10, 1)
            w:SetValue(3)
            w:SetTooltip(help)
        end,
    }
    local HELP = "What this is for"

    for typeName, use in pairs(TYPES) do
        it(typeName .. ": help is in the tooltip alone; the row and its control stay where they are", function()
            -- every shown region and frame of the row, and the texts among them
            local function look(help, issue)
                local w = put(typeName, 600, function(w)
                    w:SetForm(true)
                    use(w, help)
                    w:SetIssue(issue)
                end)
                local places, texts = {}, {}
                for _, r in ipairs(W.host.frames) do
                    local up = r
                    while up and up ~= w.frame do
                        up = up:GetParent()
                    end
                    if up and r:IsVisible() and r ~= w.issueFs then
                        local t = r.GetText and r:GetText() or ""
                        if r:GetObjectType() == "FontString" and t ~= "" then
                            texts[#texts + 1] = t
                        end
                        local ok, b = pcall(W.rect, r)
                        if ok and (r:GetObjectType() ~= "FontString" or t ~= "") then
                            places[#places + 1] = ("%s %g %g %g %g"):format(
                                r:GetObjectType(),
                                b.left,
                                b.top,
                                b.width,
                                b.height
                            )
                        end
                    end
                end
                input.Fire(w.frame, "OnEnter")
                local tip = said()
                input.Fire(w.frame, "OnLeave")
                C.AceGUI:Release(w)
                table.sort(texts)
                table.sort(places)
                return places, texts, tip
            end
            local places, texts = look()
            assert.is_true(#places > 2)
            local withHelp, sameTexts, tip = look(HELP)
            assert.are.same({ places, texts }, { withHelp, sameTexts })
            assert.is_truthy(tip:find(HELP, 1, true))
            for _, t in ipairs(sameTexts) do
                assert.is_nil(t:find(HELP, 1, true))
            end
            local withIssue
            withIssue, sameTexts, tip = look(HELP, "Must be a number.")
            assert.are.same({ places, texts }, { withIssue, sameTexts })
            assert.is_truthy(tip:find("Must be a number.", 1, true))
        end)
    end
end)
