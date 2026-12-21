-- tests/Forever/wowui_poc_spec.lua (POC, poc-wowui-harness; never merges): tbc-new's anchor solver and input drivers,
-- copied into tests/wowui, driving and measuring Feral's real settings page (the page settings_page_feral_spec builds).
local headless = require("Game.harness.headless")
local dlw = require("Forever.helpers.druid_loop_world")
local input = require("wowui.input")
local layout = require("wowui.layout")
local R = require("wowui.render")

local FERAL = 100112
local OUT = os.getenv("WOWUI_OUT") -- a folder: the snapshot HTML goes there

local function feral()
    local H = headless.new({ character = dlw.Feral.character(), pack = "Feral (wowsims.com)" })
    assert.are.same({}, H.loadErrors)
    H.Hekili:EmbedSpecOptions()
    H.Hekili:EmbedPackOptions()
    return H
end

local function widgets(w, out)
    out = out or {}
    out[#out + 1] = w
    for _, c in ipairs(w.children or {}) do
        widgets(c, out)
    end
    return out
end

local function field(page, key)
    for _, f in ipairs(page.fields) do
        if f.node.key == key then
            return f.widget
        end
    end
end

-- every kit widget's own computed size, in tree order
local function kitSizes(page)
    local t = {}
    for i, w in ipairs(widgets(page)) do
        t[i] = ("%s %s x %s"):format(w.type, tostring(w.frame.width), tostring(w.frame.height))
    end
    return t
end

local function build(H, geometry)
    H.FontMetrics(7, 14)
    local reads = {}
    local G = geometry
        and H.WowUI({
            onRead = function(name, obj, ...)
                reads[#reads + 1] = { name, obj, ... }
            end,
        })
    local page = H.env.LibStub("AceGUI-3.0"):Create("HekiliSettingsPage")
    page.frame:SetPoint("TOPLEFT", H.env.UIParent, "TOPLEFT", 0, 0) -- the options window's job in game
    page.frame:Show() -- AceGUI's AddChild shows it in the host
    page:SetCustomData(FERAL)
    page:SetWidth(700)
    return page, G, reads
end

describe("wowui POC on Feral's settings page", function()
    it("step 3: live geometry answers reads during layout; the kit's own sizes are unchanged", function()
        local H0 = feral()
        local base = kitSizes((build(H0, false)))
        local H = feral()
        local page, G, reads = build(H, true)
        assert.are.same(base, kitSizes(page)) -- the kit lays out the same with live geometry
        assert.are.same({}, H.errors)
        local byName = {}
        for _, r in ipairs(reads) do
            byName[r[1]] = (byName[r[1]] or 0) + 1
        end
        print("\n[wowui] geometry reads during SetCustomData+SetWidth(700): " .. #reads)
        for k, n in pairs(byName) do
            print("  " .. k .. " x" .. n)
        end
        for _, r in ipairs(reads) do
            local o = r[2]
            local ty = rawget(o, "obj") and rawget(o, "obj").type or rawget(o, "__stub")
            print(("  %s on %s -> %s"):format(r[1], tostring(ty), tostring(r[3])))
        end
        -- the solver's rect for every kit widget against the kit's own size (frame.width/height)
        local n, bad = 0, {}
        for _, w in ipairs(widgets(page)) do
            local f = w.frame
            if f.width and f.height and f:IsVisible() then
                local r = G.rect(f)
                n = n + 1
                if r.failed or math.abs(r.width - f.width) > 0.01 or math.abs(r.height - f.height) > 0.01 then
                    bad[#bad + 1] = ("%s kit %sx%s solver %sx%s %s"):format(
                        w.type,
                        f.width,
                        f.height,
                        r.width,
                        r.height,
                        r.failed or ""
                    )
                end
            end
        end
        print(("[wowui] kit widgets compared: %d, differing: %d"):format(n, #bad))
        for _, b in ipairs(bad) do
            print("  " .. b)
        end
        assert.are.same({}, bad)
        assert.are.equal(700, page.frame:GetWidth())
        assert.is_true(page.frame:GetHeight() > 0)
        assert.are.equal(page.frame.height, page.frame:GetHeight())
    end)

    it("step 3b: in the options window (AceConfigDialog + AceGUI layouts), with and without live geometry", function()
        local function open(geometry)
            local H = feral()
            H.FontMetrics(7, 14)
            local reads, G = {}, nil
            if geometry then
                G = H.WowUI({
                    onRead = function(name, obj, v)
                        reads[name] = (reads[name] or 0) + 1
                        local o = rawget(obj, "obj")
                        if name == "GetWidth" and os.getenv("WOWUI_TRACE") then
                            print(("  trace %s %s -> %s"):format(name, o and o.type or rawget(obj, "__stub"), v))
                        end
                    end,
                })
            end
            local ACD = H.env.LibStub("AceConfigDialog-3.0")
            H.Hekili:WrapOptionsDialog()
            ACD:SelectGroup("Hekili", "packs", "feral", "core")
            ACD:Open("Hekili")
            local page
            for _, w in ipairs(widgets(ACD.OpenFrames.Hekili)) do
                if w.type == "HekiliSettingsPage" then
                    page = w
                end
            end
            assert.are.same({}, H.errors)
            if G then
                local fr = ACD.OpenFrames.Hekili
                local a, c = G.rect(fr.frame), G.rect(fr.content)
                print(("[wowui] host window %sx%s (%s), its content %sx%s; page before settle %s"):format(
                    a.width, a.height, tostring(a.failed), c.width, c.height, tostring(page.frame.width)))
                local passes = G.settle()
                print(("[wowui] after OnSizeChanged settle (%s passes): page %s x %s, solver %s"):format(
                    tostring(passes), tostring(page.frame.width), tostring(page.frame.height), G.rect(page.frame).width))
                for _, e in ipairs(G.settleErrors or {}) do
                    print("  settle error: " .. e:sub(1, 140))
                end
            end
            return page, reads
        end
        local off = open(false)
        local on, reads = open(true)
        print(("[wowui] host: page width off %s x %s, on %s x %s"):format(
            tostring(off.frame.width),
            tostring(off.frame.height),
            tostring(on.frame.width),
            tostring(on.frame.height)
        ))
        for k, n in pairs(reads) do
            print("  host read " .. k .. " x" .. n)
        end
        assert.are.equal(100, off.frame.width) -- today: the stub's fixed GetWidth, whatever the window
        assert.is_true(on.frame.width > 300 and on.frame.width < 666) -- solved: inside the 700 window's content
    end)

    it("step 4: renders the solved page to HTML", function()
        local H = feral()
        local page, G = build(H, true)
        local scene = R.Solve({
            Frames = function()
                return H.frames
            end,
        }, G.PF, { root = H.env.UIParent, lookup = H.env, rootWidth = 1024, rootHeight = 768 })
        local html, report = R.Render(scene, { root = page.frame, width = 700, height = page.frame.height, strict = true })
        print(("[wowui] rendered: %d elements, %d font strings, %d textures, %d unplaced"):format(
            report.elements,
            report.fontStrings,
            report.textures,
            #scene.unplaced
        ))
        assert.is_true(report.fontStrings > 20)
        if OUT then
            local f = assert(io.open(OUT .. "/feral_settings_700.html", "w"))
            f:write(html)
            f:close()
        end
    end)

    it("step 5: a click at the Always Behind toggle's screen point toggles it (hit test, not its handler)", function()
        local H = feral()
        local page, G = build(H, true)
        local behind = field(page, "behind")
        local r = G.rect(behind.frame)
        local x, y = r.left + 20, r.top + r.height / 2 -- the box end of the row
        local winner = input.ClickAt(H.frames, G.rect, x, y)
        assert.are.equal(behind.cb.frame, winner) -- the row's AceGUI checkbox, topmost under the point
        local sp = H.Hekili.DB.profile.specs[FERAL]
        local id = H.ns.PackID(sp.package)
        assert.is_true(sp.packSettings[id].behind) -- as settings_page_feral_spec's OnValueChanged(true) writes it
        assert.is_true(behind:GetValue())
        -- off the page: nothing under the point gets it
        assert.is_nil(input.ClickAt(H.frames, G.rect, 1000, 760))
        assert.are.same({}, H.errors)
    end)

    it("step 6: Preferences card rows: aligned edges and one gap; red on a 6 px shifted row, green on the page", function()
        local H = feral()
        local page, G = build(H, true)
        local keys = { "use_defensive_items_health", "behind", "bleed_immune", "barkskin_cat_health" }
        local function rects()
            local t = {}
            for i, k in ipairs(keys) do
                t[i] = G.rect(field(page, k).frame)
            end
            return t
        end
        local ok, why = layout.GridAligned(rects())
        print("[wowui] real page: " .. tostring(ok) .. " " .. tostring(why))
        for i, r in ipairs(rects()) do
            print(("  %s l=%.1f t=%.1f w=%.1f h=%.1f"):format(keys[i], r.left, r.top, r.width, r.height))
        end
        assert.is_true(ok, why)
        -- broken copy: move one row 6 px down through its real anchor (also proves the cache drops on SetPoint)
        local f = field(page, "bleed_immune").frame
        local p, rel, rp, px, py = f:GetPoint(1)
        f:SetPoint(p, rel, rp, px, py - 6)
        local bad, why2 = layout.GridAligned(rects())
        print("[wowui] shifted row: " .. tostring(bad) .. " " .. tostring(why2))
        assert.is_false(bad)
        f:SetPoint(p, rel, rp, px, py)
        assert.is_true((layout.GridAligned(rects())))
    end)

    it("step 6b: the page's shown cards, one column: one gap and one right edge; red on a 6 px shifted card", function()
        local H = feral()
        local page, G = build(H, true)
        local cards = {}
        for _, c in ipairs(page.children) do
            if c.type == "HekiliKitCard" and not c.kitHidden then
                cards[#cards + 1] = c
            end
        end
        local function rects()
            local t = {}
            for i, c in ipairs(cards) do
                t[i] = G.rect(c.frame)
            end
            return t
        end
        for i, r in ipairs(rects()) do
            print(("[wowui] card %d l=%.1f t=%.1f w=%.1f h=%.1f"):format(i, r.left, r.top, r.width, r.height))
        end
        assert.are.equal(3, #cards)
        local ok, why = layout.RowsAligned(rects())
        assert.is_true(ok, why)
        local f = cards[2].frame
        local p, rel, rp, px, py = f:GetPoint(1)
        f:SetPoint(p, rel, rp, px, py - 6) -- the middle card 6 px down
        local bad, why2 = layout.RowsAligned(rects())
        print("[wowui] shifted card: " .. tostring(bad) .. " " .. tostring(why2))
        assert.is_false(bad)
        assert.is_truthy(why2:find("gap", 1, true))
        f:SetPoint(p, rel, rp, px, py)
        local w0 = f:GetWidth()
        f:SetWidth(w0 - 6) -- 6 px narrower: the right edge check
        local bad2, why3 = layout.RowsAligned(rects())
        print("[wowui] card 6 px narrower: " .. tostring(bad2) .. " " .. tostring(why3))
        assert.is_false(bad2)
        assert.is_truthy(why3:find("right edge", 1, true))
        f:SetWidth(w0)
        assert.is_true((layout.RowsAligned(rects())))
    end)

    it("step 3c: positions: the solver's sibling offsets equal the kit's own rects in every container", function()
        local H = feral()
        local page, G = build(H, true)
        local n, bad = 0, {}
        for _, w in ipairs(widgets(page)) do
            local kids, rs = w.kidWidgets, w.rects
            if kids and rs and #kids > 1 then
                local a0 = G.rect(kids[1].frame)
                for i = 2, #kids do
                    if kids[i].frame:IsVisible() and rs[i] then
                        local a = G.rect(kids[i].frame)
                        n = n + 1
                        local dx, dy = a.left - a0.left, a.top - a0.top
                        local kx, ky = rs[i].x - rs[1].x, rs[i].y - rs[1].y
                        if math.abs(dx - kx) > 0.01 or math.abs(dy - ky) > 0.01 then
                            bad[#bad + 1] = ("%s kid %d solver %+.1f,%+.1f kit %+.1f,%+.1f"):format(w.type, i, dx, dy, kx, ky)
                        end
                    end
                end
            end
        end
        print(("[wowui] sibling offsets compared: %d, differing: %d"):format(n, #bad))
        for _, b in ipairs(bad) do
            print("  " .. b)
        end
        assert.is_true(n > 10)
        assert.are.same({}, bad)
    end)
end)
