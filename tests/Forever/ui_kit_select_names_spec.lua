-- tests/Forever/ui_kit_select_names_spec.lua (APL editor plan, lane K3): the search and the select field on what they are
-- for: every name the adapter (Options/AplInput.lua) gives, kind by kind (the first class that has the kind), and all in one list; then what
-- 300 and 2,000 names cost: the kit's own calls to open and per key press, frames made, and nothing allocated while scrolling.
-- The bounds are about twice what was measured on 2026-12-22 (the numbers: TIMING=1 prints them).
local G = require("Forever.helpers.apl_golden")
local contract = require("Forever.helpers.kit_contract")
local alloc = require("Game.State.helpers.alloc")
local input = require("vendor.wowui-harness.input")

local KINDS = {
    "ability",
    "aura",
    "talent",
    "setting",
    "variable",
    "list",
    "window",
    "potion",
    "resource",
    "toggle",
    "scalar",
    "table",
}
local WORDS = { accept = "Accept", cancel = "Cancel", none = "No matches" }

local STUBS = {
    "SetPoint",
    "ClearAllPoints",
    "SetSize",
    "SetWidth",
    "SetHeight",
    "SetText",
    "SetTexture",
    "Show",
    "Hide",
    "SetShown",
    "SetTextColor",
    "SetColorTexture",
    "SetJustifyH",
    "SetAlpha",
    "SetDesaturated",
    "SetValue",
    "SetFrameLevel",
    "SetParent",
    "EnableMouse",
}

local function noted(H) -- no error went by unseen
    assert.are.same({}, H.errors)
end

describe("the picker on the game's own names", function()
    local H, K, names, host
    setup(function()
        local from = {} -- kind -> the first class's names that have some; its client shows them
        for _, class in ipairs(G.classes()) do
            local h = G.boot(class.class)
            H = H or h
            local pack, all = h.Hekili.DB.profile.packs[class.packs[1]], true
            local theirs = h.ns.AplInput.Names(pack.spec, pack.lists)
            for _, kind in ipairs(KINDS) do
                from[kind] = from[kind] or #theirs.groups(kind) > 0 and theirs or nil
                all = all and from[kind] ~= nil
            end
            if all then
                break
            end
        end
        names = {
            groups = function(kind)
                return from[kind].groups(kind) -- no class has one: an error here
            end,
            get = function(kind, key)
                return from[kind].get(kind, key)
            end,
        }
        H.FontMetrics(7, 14)
        H.WowUI().use("scripts").use("keys").use("tooltip").use("templates")
        K = H.ns.UIKit
        host = H.env.CreateFrame("Frame", nil, H.env.UIParent)
        host:SetPoint("TOPLEFT", H.env.UIParent, "TOPLEFT", 0, 0)
        host:SetSize(900, 700)
        host:Show()
    end)

    local function count(groups)
        local n = 0
        for _, g in ipairs(groups) do
            n = n + #g.items
        end
        return n
    end

    it("the search shows every one of them, finds each by its shown name, and picks it", function()
        local total = 0
        for _, kind in ipairs(KINDS) do
            local groups = names.groups(kind)
            local n = count(groups)
            total = total + n
            assert.is_true(n > 0, kind)
            local got
            local dlg = K.SearchDialog.Open({
                title = kind,
                words = WORDS,
                parent = host,
                getGroups = function()
                    return groups
                end,
                onAccept = function(pick)
                    got = pick.key
                end,
            })
            assert.are.equal("open", dlg.status, kind)
            local bar, list = unpack(dlg.body.children)
            local shown = 0
            for _, r in ipairs(list.rows) do
                shown = shown + (r.header and 0 or 1)
            end
            assert.are.equal(n, shown, kind)
            for _, g in ipairs(groups) do
                local item = g.items[#g.items]
                local plain = K.ResolvePlain(item.text)
                assert.is_nil(plain:find("[{}]"), item.text)
                bar.children[1].edit:SetText(plain:upper())
                bar.children[1].edit:GetScript("OnTextChanged")(bar.children[1].edit, true)
                assert.is_truthy(dlg:GetItem(item.key), kind .. " " .. tostring(item.key))
            end
            local last = groups[#groups].items
            local key = last[#last].key
            repeat -- the pick a player makes; the search left this one and those named alike
                local was = list.selected
                list:Step(1)
            until list.selected == key or list.selected == was
            dlg:Press("accept")
            assert.are.equal(key, got, kind)
        end
        assert.is_true(total > 100, total)
        noted(H)
    end)

    it("the field shows each by name, and opens on all of them", function()
        for _, kind in ipairs(KINDS) do
            local groups = names.groups(kind)
            local f = H.env.LibStub("AceGUI-3.0"):Create("HekiliKitSelect")
            f.frame:SetParent(host)
            f:SetForm(true)
            f:SetOptions({
                label = kind,
                unknown = "%s?",
                getGroups = function()
                    return groups
                end,
                get = function(key)
                    return names.get(kind, key)
                end,
            })
            f:SetWidth(600)
            for _, g in ipairs(groups) do
                for _, item in ipairs(g.items) do
                    f:SetValue(item.key)
                    assert.is_nil(f.issue, kind .. " " .. tostring(item.key))
                    assert.are_not.equal("", f.dd.text:GetText())
                end
            end
            f.dd.button_cover:GetScript("OnClick")(f.dd.button_cover)
            local headed, seen = 0, {}
            for _, g in ipairs(groups) do
                headed = headed + ((g.label or g.sub) and 1 or 0)
            end
            for _, it in f.dd.pullout:IterateItems() do
                if it.type == "Dropdown-Item-Header" then
                    local s = it.text:GetText()
                    assert.is_nil(seen[s], kind .. ": two groups named " .. s)
                    seen[s] = true
                end
            end
            assert.are.equal(count(groups) + headed, #f.dd.pullout.items, kind)
            H.env.LibStub("AceGUI-3.0"):Release(f)
        end
        noted(H)
    end)

    -- one list of more than one kind: names of two kinds may be the same, so the key says the kind too
    it(
        "all kinds in one list: keys joined with the kind; one key twice is an error that leaves nothing open",
        function()
            local groups, how = {}, nil
            for _, kind in ipairs(KINDS) do
                for _, g in ipairs(names.groups(kind)) do
                    local items = {}
                    for i, item in ipairs(g.items) do
                        items[i] = { key = kind .. ":" .. tostring(item.key), text = item.text }
                    end
                    groups[#groups + 1] = { label = g.label, items = items }
                end
            end
            local o = {
                title = "All",
                words = WORDS,
                parent = host,
                getGroups = function()
                    return groups
                end,
                onCancel = function(why)
                    how = why
                end,
            }
            local dlg = K.SearchDialog.Open(o)
            assert.are.equal("open", dlg.status)
            dlg:Close()
            noted(H)
            groups[#groups + 1] = groups[1]
            assert.is_nil(K.SearchDialog.Open(o))
            assert.are.equal("error", how)
            assert.are.equal(1, #H.errors)
            assert.is_truthy(table.remove(H.errors):find("key", 1, true))
        end
    )
end)

describe("the cost of a long list", function()
    local show = os.getenv("TIMING")
    -- opening and one key press: calls, and frames made
    for n, most in pairs({
        [300] = { open = 10000, key = 1400, frames = 350 },
        [2000] = { open = 47000, key = 1400, frames = 350 },
    }) do
        it(n .. " names: opening, a key press, scrolling", function()
            local C = contract.new()
            local host = C.host(900, 700, 40, 30)
            local groups = {}
            for i = 1, n do
                local g = math.ceil(i / 100)
                groups[g] = groups[g] or { label = "Group " .. g, items = {} }
                groups[g].items[(i - 1) % 100 + 1] =
                    { key = i, text = i % 3 == 0 and "{spell:6603} " .. i or "Name " .. i, icon = i }
            end
            local function counted(fn)
                local calls, kit, t0 = 0, 0, nil
                fn() -- once before: the pools are filled
                debug.sethook(function()
                    calls = calls + 1
                    if debug.getinfo(2, "S").source:find("UI/Kit/", 1, true) then
                        kit = kit + 1
                    end
                end, "c")
                local ok, err = pcall(fn)
                debug.sethook()
                assert(ok, err)
                collectgarbage()
                t0 = os.clock()
                fn()
                return kit, (os.clock() - t0) * 1000, calls
            end
            local dlg
            local function open()
                if dlg then
                    dlg:Close()
                end
                dlg = C.K.SearchDialog.Open({
                    title = "Names",
                    words = WORDS,
                    parent = host,
                    itemSort = "label",
                    getGroups = function()
                        return groups
                    end,
                })
            end
            local before = #C.H.frames
            local calls, ms, openAll = counted(open)
            local got = { open = calls, frames = #C.H.frames - before }
            local edit, q = dlg.body.children[1].children[1].edit, 0
            local keyMs, keyAll
            got.key, keyMs, keyAll = counted(function()
                q = q + 1
                edit:SetText(q % 2 == 0 and "n" or "na")
                edit:GetScript("OnTextChanged")(edit, true)
            end)
            if show then
                local line =
                    "%d names: open %d kit calls (%d with the client's) %.1f ms, key press %d (%d) %.1f ms, %d frames"
                print(line:format(n, got.open, openAll, ms, got.key, keyAll, keyMs, got.frames))
            end
            for what, limit in pairs(most) do
                assert.is_true(got[what] <= limit, ("%s: %d, at most %d"):format(what, got[what], limit))
            end
            -- scrolling: the harness records each call in a table of its own, so its frames take none here
            local list = dlg.body.children[2]
            for y = 0, list.scrollMax, 20 do
                input.Fire(list.bar, "OnValueChanged", y)
            end
            local function nothing() end
            for _, f in ipairs(C.H.frames) do
                for _, k in ipairs(STUBS) do
                    rawset(f, k, nothing)
                end
                rawset(f, "GetUnboundedStringWidth", function()
                    return 30
                end)
            end
            local change, first = list.bar:GetScript("OnValueChanged"), list.frames[1].row
            local bytes = alloc.bytes(function(i)
                change(list.bar, (i * 37) % list.scrollMax)
            end, 500)
            assert.are_not.equal(first, list.frames[1].row)
            assert.are.equal(0, bytes)
            assert.are.same({}, C.H.errors)
        end)
    end

    -- the harness goes through every frame there is at each call here, so few names (300, once, 2026-12-22: 2,536 kit
    -- calls, 1,534 frames)
    it("the drop-down: about five frames a name the first time it opens, none after", function()
        local C = contract.new()
        local items = {}
        for i = 1, 60 do
            items[i] = { key = i, text = "Name " .. i }
        end
        local f = C.AceGUI:Create("HekiliKitSelect")
        f.frame:SetParent(C.host(900, 700, 40, 30))
        f:SetOptions({ items = items })
        f:SetWidth(200)
        local cover, before = f.dd.button_cover, #C.H.frames
        local function click()
            cover:GetScript("OnClick")(cover)
        end
        click()
        local made = #C.H.frames - before
        assert.is_true(made > 0 and made <= 6 * #items, made)
        click()
        click()
        assert.are.equal(#items, #f.dd.pullout.items)
        assert.are.equal(made, #C.H.frames - before)
        -- the stock pull-out levels every entry anew for each one it is given: 30 times this
        click()
        local levels, top = 0, C.H.frames
        for i = 1, #top do
            local was = top[i].SetFrameLevel
            rawset(top[i], "SetFrameLevel", function(...)
                levels = levels + 1
                return was(...)
            end)
        end
        click()
        assert.is_true(levels >= #items and levels <= 3 * #items, levels)
        local pull = f.dd.pullout
        for _, it in pull:IterateItems() do
            assert.are.equal(pull.itemFrame:GetFrameLevel() + 1, it.frame:GetFrameLevel())
        end
        assert.are.same({}, C.H.errors)
    end)
end)
