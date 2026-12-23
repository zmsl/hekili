-- tests/Forever/ui_layout_png_spec.lua (lane H2; design §8.3, V43): the gallery page and the kit's dialogs rendered to
-- HTML for a person to look at (structure only: flat boxes, no control art, the browser's font). The normal run renders
-- and counts; with KIT_PAGES=<dir> it writes each page there (tools/kit_png.sh turns them into PNGs).
local gallery = require("Forever.helpers.layout_gallery")
local L = require("Forever.helpers.layout_checks")
local editor = require("Forever.helpers.condition_editor")
local entries = require("Forever.helpers.entry_editor")
local priorities = require("Forever.helpers.priority_editor")
local newMouse = require("Forever.helpers.mouse").new
local picture = require("Forever.helpers.picture")
local R = require("vendor.wowui-harness.render")

local OUT = os.getenv("KIT_PAGES")

-- `f` and everything under it: what is behind a dialog, and the window round the page, stay out
local function under(frames, f)
    local out = {}
    for _, o in ipairs(frames) do
        local p = o
        while p and p ~= f do
            p = rawget(p, "__parent")
        end
        out[#out + 1] = p and o or nil
    end
    return out
end

local BOX = '<div style="position:absolute;z-index:%d;box-sizing:border-box;left:%.2fpx;top:%.2fpx;width:%.2fpx;'
    .. "height:%.2fpx;border:1px solid %s;font:10px/%.2fpx Georgia,serif;color:#e6e2d6;text-align:center;"
    .. 'overflow:hidden">%s</div>'

-- the harness draws no client art (backdrops, buttons, drop-downs, boxes, sliders): an outline where each sits
local function outlines(G, root, origin, out)
    local function add(frame, color, text, width)
        local r = frame and frame:IsVisible() and G.W.visibleRect(frame)
        if r then
            out[#out + 1] = BOX:format(
                100000 + #out,
                r.left - origin.left,
                r.top - origin.top,
                width or r.width,
                r.height,
                color,
                r.height - 2,
                text and R.Escape(R.Plain(text)) or ""
            )
        end
    end
    L.walk(root, function(w)
        if not (w.frame and w.frame:IsVisible()) then
            return
        end
        if w.type == "HekiliKitCard" then
            add(w.frame, "#55565f")
        elseif w.type == "HekiliKitButton" then
            add(w.button.frame, "#c8a84a", w.button.text:GetText())
        elseif w.type == "HekiliKitChoice" then
            add(w.dd.frame, "#8a8fb0")
        elseif w.type == "HekiliKitSlider" then
            add(w.slider, "#8a8fb0")
            add(w.box.frame, "#8a8fb0")
        elseif w.type == "HekiliKitToggle" then
            add(w.cb.frame, "#8a8fb0", nil, G.K.Metrics.BOX)
        end
    end)
    return out
end

--- Writes the page (a kit widget) or the dialog `target` as one HTML file.
local function write(G, name, target)
    local f, trees = target.frame, { target }
    if target.isKitDialog then
        trees = { target.head, target.body, target.foot }
    end
    local scene = R.Solve({
        Frames = function()
            return under(G.H.frames, f)
        end,
    }, G.W.PF, { root = G.H.env.UIParent, lookup = G.H.env })
    local r = G.W.rect(f)
    local html, report = R.Render(scene, { root = f, width = r.width, height = r.height, strict = true })
    assert.is_true(report.fontStrings > 3, name .. " rendered no text")
    local boxes = {}
    for _, tree in ipairs(trees) do
        outlines(G, tree, r, boxes)
    end
    assert.is_true(#boxes > 0, name .. " has no outline")
    html = html:sub(1, -#"</div>" - 1) .. table.concat(boxes, "\n") .. "</div>" -- inside the canvas
    if OUT then
        local file =
            assert(io.open(("%s/%s_%dx%d.html"):format(OUT, name, math.ceil(r.width), math.ceil(r.height)), "w"))
        file:write(html)
        file:close()
    end
end

local PAGES = {
    gallery_enUS_658 = { width = 658 },
    gallery_enUS_920 = { width = 920 },
    gallery_enUS_658_px064 = { width = 658, px = 0.64 },
    gallery_enUS_658_no_advanced = { width = 658, advanced = false },
    gallery_enUS_658_long_text = { width = 658, long = true },
    gallery_deDE_658 = { width = 658, locale = "deDE" },
    gallery_zhCN_658 = { width = 658, locale = "zhCN" },
}

describe("V43 the kit's pages as pictures", function()
    for name, o in pairs(PAGES) do
        it(name, function()
            local G = gallery.open(o)
            for _, card in ipairs(G.page.children) do
                if card.fade then
                    card.fade:Hide() -- the renderer has no gradient: it would be a white bar
                end
            end
            write(G, name, G.page)
        end)
    end

    for _, locale in ipairs(gallery.LOCALES) do
        it("a form with this language's longest setting names: " .. locale, function()
            local G = gallery.open({ locale = locale })
            local page = gallery.translated(G)
            write(G, "form_" .. locale, page)
        end)
    end

    it("the dialogs", function()
        local G = gallery.open({})
        local open, last = G.K.Dialog.Open, nil
        G.K.Dialog.Open = function(o)
            last = open(o)
            return last
        end
        local function press(root, label)
            for _, w in ipairs(root.children) do
                if w.type == "HekiliKitButton" and w.raw == label then
                    w:Fire("OnClick")
                    G.settle()
                    return true
                end
                if w.children and press(w, label) then
                    return true
                end
            end
        end
        assert(press(G.page, "Open a dialog"))
        local dlg = last
        write(G, "dialog", dlg)
        dlg:Close()
        assert(press(G.page, "Open a prompt"))
        write(G, "prompt", last)
    end)

    -- the editors' windows: a page drawn as the player sees it (helpers/picture.lua), at the two sizes that matter
    local TEXT = "buff.battle_shout.up&(rage.current>30|!cooldown.mortal_strike.ready|(moving&target.time_to_die<10))"
    local function values()
        return {
            ["buff.battle_shout.up"] = true,
            ["rage.current"] = 42,
            ["rage.current>30"] = true,
            ["cooldown.mortal_strike.ready"] = false,
            ["!cooldown.mortal_strike.ready"] = true,
            moving = false,
            ["target.time_to_die"] = 34,
            ["target.time_to_die<10"] = false,
        }
    end
    for _, size in ipairs({ { 800, 608 }, { 1160, 820 } }) do
        for _, locale in ipairs({ "enUS", "deDE", "zhCN" }) do
            it("Edit Conditions: " .. locale .. " " .. size[1] .. (locale == "enUS" and "" or " #slow"), function()
                local P = editor.client({ locale = locale, size = size, picture = OUT or true })
                local function page(name)
                    local html, w, h = picture.html(P.G, P.host)
                    assert.is_true(#html > 5000)
                    if OUT then
                        local file = assert(io.open(("%s/%s_%s_%dx%d.html"):format(OUT, name, locale, w, h), "w"))
                        file:write(html)
                        file:close()
                    end
                end
                P.open(TEXT, {
                    evaluate = values,
                    subtitle = "|T12294:16|t Mortal Strike",
                })
                page("open")
                P.pick("rage.current>30")
                page("picked")
                local _, row = P.row("rage.current>30")
                local block = P.v.built[row.id].block.w
                block:Fire("OnEnter")
                page("picked_tooltip")
                block:Fire("OnLeave")
                P.type("rage.current>30", "value", "3+")
                page("error")
                if locale ~= "enUS" then
                    return
                end
                P.press("cancel")
                P.open(TEXT, { evaluate = values })
                page("open_again") -- its controls come from the pool now
                P.pick("buff.battle_shout.up")
                P.choose("picked", "property", "remains")
                P.choose("picked", "property", "up")
                page("picked_back")
                P.pick("(moving&target.time_to_die<10)")
                page("group_picked")
                P.view("text")
                page("text")
                P.view("checks")
                P.dlg:SetReadOnly(true, P.words.read_only_combat)
                P.W.settle()
                page("combat")
                P.open(("active_enemies>1&"):rep(19) .. "buff.battle_shout.up", { evaluate = values })
                page("checks_20")
                P.open("active_enemies-2", {
                    restrict = { resultType = "integer", min = 1 },
                    evaluate = function()
                        return { active_enemies = 2, ["active_enemies-2"] = 0 }
                    end,
                })
                page("number")
            end)
        end

        -- a row dragged by its handle (lane LIST-DRAG): the pointer is at the upper left corner of the copy that follows it
        it("Edit Conditions drag: enUS " .. size[1], function()
            local P = editor.client({ size = size, picture = OUT or true })
            local mouse, D = newMouse(P.H.env, P.W), P.K.ListDrag
            mouse.root = P.host
            local function page(name, root)
                assert.is_true(D.line:IsShown(), name .. " shows no line")
                D.ghost:SetParent(root) -- in the game it is over everything
                local html, w, h = picture.html(P.G, root)
                D.ghost:SetParent(P.H.env.UIParent)
                if OUT then
                    local file = assert(io.open(("%s/%s_enUS_%dx%d.html"):format(OUT, name, w, h), "w"))
                    file:write(html)
                    file:close()
                end
                mouse.up()
                P.W.settle()
                P.fine()
            end
            -- the row `from` over the upper or the lower half of the row `on`, over the handle of a row `depth` deep
            local function drag(list, from, on, half, depth)
                local r, v = P.W.rect(on), P.W.rect(list.view)
                mouse.press(from.grip, 8)
                while r.top + r.height > v.top + v.height - 24 and list.scroll < list.scrollMax do -- as a player does it: down to the edge
                    mouse.at(v.left + 60, v.top + v.height - 6)
                    r = P.W.rect(on)
                end
                mouse.at(
                    v.left + depth * P.K.Theme.size.indent + 8,
                    r.top + (half == "above" and 0.2 or 0.8) * r.height
                )
            end
            local function frameOf(list, key)
                for _, f in ipairs(list.frames) do
                    if f:IsShown() and f.row and f.row.key == key then
                        return f
                    end
                end
            end
            local function foot(expr) -- the row with the group's Add buttons
                return frameOf(P.v.list, "+" .. select(2, P.row(expr)).id)
            end
            local first, inner = "buff.battle_shout.up", "(moving&target.time_to_die<10)"
            P.open(TEXT, { evaluate = values })
            drag(P.v.list, P.row(first), P.row("rage.current>30"), "below", 2)
            page("drag_between_two_checks", P.host)
            for depth, name in pairs({ "behind_both_groups", "behind_the_inner_group", "in_the_inner_group" }) do
                P.open(TEXT, { evaluate = values })
                drag(P.v.list, P.row(first), foot(inner), "below", depth)
                page("drag_border_" .. name, P.host)
            end
            P.open(TEXT, { evaluate = values })
            drag(P.v.list, P.row(inner), P.row(first), "above", 1)
            page("drag_a_whole_group", P.host)
            P.dlg:Close()

            -- Edit Conditions has no empty group (the condition's text cannot say one), so this is a list alone
            local card = P.H.env.LibStub("AceGUI-3.0"):Create("HekiliKitCard")
            card:SetTitle("A list with an empty group")
            card:SetStyle({ columns = 1 })
            card.frame:SetParent(P.host)
            card.frame:SetPoint("TOPLEFT", P.host, "TOPLEFT", 0, 0)
            card.frame:Show()
            local list = P.H.env.LibStub("AceGUI-3.0"):Create("HekiliKitList")
            card:AddChild(list)
            local rows = {
                { key = 1, text = "Opener", holds = true },
                { key = 2, text = "First", indent = 1 },
                { key = 3, text = "Second", indent = 1 },
                { key = 4, text = "Empty Group", holds = true },
                { key = 5, text = "Last" },
            }
            local told
            list:SetOptions({
                rows = rows,
                handle = true,
                drag = {
                    canDrop = function()
                        return true
                    end,
                    onDrop = function(row, place)
                        told = row.key .. " " .. place.where .. " " .. place.key
                    end,
                },
            })
            card:SetWidth(size[1] / 2)
            P.W.settle()
            drag(list, frameOf(list, 2), frameOf(list, 4), "below", 1)
            page("drag_into_an_empty_group", card.frame)
            assert.are.equal("2 first 4", told)
        end)
    end

    -- values as one moment of a fight gives them; of a text that is not here nobody knows
    local NOW = {
        ["!action.battle_stance.known"] = false,
        ["action.battle_stance.known"] = true,
        ["buff.battle_stance.up"] = true,
        ["rage.current"] = 42,
        ["rage.current>=10"] = true,
        ["target.time_to_die"] = 34,
        ["target.time_to_die>12"] = true,
        ["active_enemies"] = 3,
        ["active_enemies<4"] = true,
    }
    -- Overpower as the shipped Arms priority has it; the shipped Warrior priorities set no variable and swap by no condition
    local OVERPOWER =
        { action = "overpower", focus = 1, criteria = "(!action.battle_stance.known|buff.battle_stance.up)" }
    local REND = {
        action = "rend",
        cycle_targets = 1,
        max_cycle_targets = "3",
        target_if = "!debuff.rend.up&target.time_to_die>12",
        use_off_gcd = 1,
        line_cd = "2",
        criteria = "rage.current>=10&active_enemies<4",
    }
    local function variable(op, value)
        return {
            action = "variable",
            var_name = "rage_to_spare",
            op = op,
            value = value,
            value_else = "0",
            criteria = "buff.battle_stance.up&active_enemies<4",
        }
    end
    for _, size in ipairs({ { 800, 608 }, { 1160, 820 } }) do
        for _, locale in ipairs({ "enUS", "deDE", "zhCN" }) do
            it("Edit Entry: " .. locale .. " " .. size[1] .. (locale == "enUS" and "" or " #slow"), function()
                local P = entries.client({ size = size, picture = OUT or true, locale = locale })
                local function page(name)
                    local over = P.dlg.children[1]
                    local html, w, h = picture.html(P.G, P.host, over and over.overlay)
                    assert.is_true(#html > 5000)
                    if OUT then
                        local file = assert(io.open(("%s/entry_%s_%s_%dx%d.html"):format(OUT, name, locale, w, h), "w"))
                        file:write(html)
                        file:close()
                    end
                end
                local more = {
                    evaluate = function()
                        return NOW
                    end,
                }
                P.entry(OVERPOWER, more)
                page("ability")
                P.press("add_modifier")
                page("add_modifier")
                P.entry(variable("set", "rage.current-30"), more)
                page("set_variable")
                P.entry(variable("add", "buff.battle_stance.up"), more)
                page("error")
                P.entry(REND, more)
                page("target_condition")
                P.wheel(3)
                page("target_condition_scrolled")
                P.entry({ -- a modifier that is off, one that holds a condition, and Display with something in it
                    action = "rend",
                    cycle_targets = 0,
                    chain = "rage.current>10",
                    icon = "132155",
                    caption = "Bleed",
                    criteria = "rage.current>=10",
                }, more)
                page("modifiers_display")
                P.wheel(20)
                page("bottom")
                P.entry({ action = "rend", enabled = true }, more)
                P.v:Edit("Add", "sync")
                page("not_set")
                P.entry({ -- a line only read here, but for its conditions
                    action = "sequence",
                    window_name = "opener",
                    enabled = true,
                    criteria = OVERPOWER.criteria,
                    steps = { { action = "rend" }, { action = "overpower" }, { action = "slam" } },
                }, more)
                page("sequence")
                P.entry(
                    { action = "rend", enabled = true, label = "Bleed", caption = "|T132155:0|t123456789012345678901" },
                    more
                )
                P.v:Edit("Set", "caption", "|T132155:0|t1234567890123456789012")
                P.v:GoTo(P.v.m.issues[1])
                P.W.settle()
                page("caption_too_long")
            end)
        end
        -- a priority as it ships (lane E3V): Arms, and the longest one
        for _, locale in ipairs({ "enUS", "deDE", "zhCN" }) do
            it("Edit Priority: " .. locale .. " " .. size[1] .. (locale == "enUS" and "" or " #slow"), function()
                local P
                local function page(name, over)
                    P.fine()
                    over = over or P.dlg.children[1]
                    local html, w, h = picture.html(P.G, P.host, over and over.overlay)
                    assert.is_true(#html > 5000)
                    if OUT then
                        local file =
                            assert(io.open(("%s/priority_%s_%s_%dx%d.html"):format(OUT, name, locale, w, h), "w"))
                        file:write(html)
                        file:close()
                    end
                end
                local more = {
                    evaluate = function(texts) -- made up: every second check holds
                        local now = {}
                        for i, text in ipairs(texts) do
                            now[text] = i % 2 == 1
                        end
                        return now
                    end,
                }
                P = priorities.client({ size = size, picture = OUT or true, locale = locale })
                local mouse = newMouse(P.H.env, P.W)
                mouse.root = P.host
                P.priority("Arms (wowsims.com)", more)
                page("open")
                P.choose(17)
                page("picked")
                P.v:Edit("Replace", P.v.m.selected, {
                    entry = {
                        action = "overpower",
                        enabled = true,
                        focus = 1,
                        criteria = "buff.battle_stance.up&(active_enemies<3",
                    },
                    changed = { criteria = true },
                    notes = {},
                })
                P.W.settle()
                page("error")
                P.priority("Arms (wowsims.com)", more)
                P.tab("cd_racials")
                page("other_list")
                mouse.press(P.entryRow(4).grip, 8)
                local r = P.W.rect(P.entryRow(2))
                mouse.at(r.left + 60, r.top + 4)
                assert.is_true(P.K.ListDrag.line:IsShown())
                local ghost = P.K.ListDrag.ghost
                ghost:SetParent(P.host)
                page("drag", { overlay = ghost }) -- in the game it is over everything
                ghost:SetParent(P.H.env.UIParent)
                mouse.up()
                P.W.settle()
                P.v:PickList(P.v.m.selected)
                P.W.settle()
                page("move_to_list")
                P.dlg.children[1]:Close()
                P.v:NameList(P.v.m.selected)
                P.W.settle()
                page("add_list")
                P.dlg.children[1]:Close()
                P.v:Leave("MoveToNew", P.words.moving_last, P.v.m.selected, "opener")
                P.W.settle()
                page("unused_list")
                P.tab("sunder_armor")
                P.v:Leave("Delete", P.words.deleting_last, P.v.m.selected)
                P.W.settle()
                page("remove_called_list")
                P.dlg.children[1]:Close()
                P.tab("cd_trinkets")
                P.press("remove_action_list", P.dlg)
                page("remove_whole_list")
                P.dlg.children[1]:Close()
                P.v.views:Fire("OnValueChanged", "text")
                P.W.settle()
                page("text")
                REND.enabled = true
                P.priority(
                    "Arms (wowsims.com)",
                    { evaluate = more.evaluate, lists = { default = { REND, OVERPOWER } } }
                )
                page("target_condition")
                P = priorities.client({ class = "HUNTER", size = size, picture = OUT or true, locale = locale })
                P.priority("Survival (wowsims.com)", more)
                P.choose(40)
                page("longest")
            end)
        end
    end
end)
