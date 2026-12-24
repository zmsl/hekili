-- tests/Forever/ui_kit_boundary_spec.lua (APL editor plan, lane K0; design V65, V67, V68, V9): what the kit may name.
-- LEDGER is the whole list of edges out of the kit; a new one needs the owner's yes and a row here. The token resolver
-- is no name at all: the caller hands it in (K.UseResolver). Gallery.lua is a caller of the kit, not a part of it.
local LEDGER = { -- the addon's namespace: what a kit file may read from it
    ["UIKit"] = "the kit itself",
    ["Facade"] = "frames and client reads",
    ["lib.Format"] = "the text colouring library (Code)",
}
local LIBS = { ["AceGUI-3.0"] = "the widget pool and registry" }

-- one owner per shape (V65): a kit function is defined in this file and nowhere else in src/. Each lane adds its rows.
local OWNERS = {
    ["K.Resolve"] = "Tokens.lua",
    ["K.Fold"] = "Search.lua",
    ["K.Match"] = "Search.lua",
    ["K.GroupRows"] = "Search.lua",
    ["K.SortGroups"] = "Search.lua",
    ["K.ResolvePlain"] = "Tokens.lua",
    ["K.SearchDialog.Open"] = "SearchDialog.lua",
    ["K.SearchDialog.Groups"] = "SearchDialog.lua",
    ["K.SearchDialog.Data"] = "SearchDialog.lua",
    ["K.ColorSpans"] = "Spans.lua",
    ["K.ColorCode"] = "Style.lua",
    ["K.NewField"] = "Controls.lua",
    ["K.Pencil"] = "Controls.lua",
    ["K.Sign"] = "Controls.lua",
    ["K.Columns"] = "Solver.lua",
    ["K.ShowTip"] = "Tooltip.lua",
    ["K.HideTip"] = "Tooltip.lua",
    ["K.Tip"] = "Tooltip.lua",
    ["K.SetReason"] = "Tooltip.lua",
    ["K.Dialog.Open"] = "Dialog.lua",
    ["K.Prompt.Open"] = "Dialog.lua",
    ["K.InfoLines"] = "Info.lua",
    ["K.InfoTip"] = "Info.lua",
    ["K.InfoHint"] = "Info.lua",
    ["K.Zones"] = "Info.lua",
    ["K.LeaveZone"] = "Info.lua",
    ["K.PressedZone"] = "Info.lua",
    ["K.OpenZone"] = "Info.lua",
    ["K.LinkText"] = "Info.lua",
    ["K.Info.Open"] = "Info.lua",
    ["K.Info.Tooltip"] = "Info.lua",
}

-- The editors (UI/Kit/AplEditor, lane E1M; V65, V66): a model works on what its caller hands it, so it names the editors'
-- own table and nothing else, no kit and no library; it reads no text itself: a pattern or a compiled chunk in it would be
-- a second parser beside the contract's. A view (lane E1V) names the kit and its pool too.
local EDITOR_LEDGER = { ["AplEditor"] = "the editors themselves" }
local VIEW_LEDGER = { ["AplEditor"] = "the editors themselves", ["UIKit"] = "the kit it is built from" }
local EDITOR_OWNERS = {
    ["E.STRINGS"] = "Common.lua",
    ["E.CheckInput"] = "Common.lua",
    ["E.Overlay"] = "Common.lua",
    ["E.Inner"] = "Common.lua",
    ["E.Conditions"] = "Common.lua",
    ["E.Copy"] = "Common.lua",
    ["E.Stored"] = "Common.lua",
    ["E.Judge"] = "Common.lua",
    ["E.ConditionModel"] = "ConditionModel.lua",
    ["E.EditConditions"] = "ConditionView.lua",
    ["E.EditEntry"] = "EntryView.lua",
    ["E.EditPriority"] = "PriorityView.lua",
    ["E.Explain"] = "CommonView.lua",
    ["E.Live"] = "CommonView.lua",
    ["E.Ask"] = "CommonView.lua",
    ["E.Box"] = "CommonView.lua",
    ["E.Write"] = "CommonView.lua",
    ["E.Button"] = "CommonView.lua",
    ["E.Field"] = "CommonView.lua",
    ["E.Block"] = "CommonView.lua",
    ["E.Tell"] = "CommonView.lua",
    ["E.GroupName"] = "CommonView.lua",
    ["E.SummaryView"] = "CommonView.lua",
    ["E.IssuesView"] = "CommonView.lua",
    ["E.EntryModel"] = "EntryModel.lua",
    ["E.PriorityModel"] = "PriorityModel.lua",
}

local ROOT = "src/Hekili/"

local function read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

-- the TOC's kit files; the editors' folder has a boundary of its own
local function kitFiles()
    local out = {}
    for path in read(ROOT .. "Hekili.toc"):gmatch("(UI\\Kit\\[%w_]+%.lua)") do
        path = path:gsub("\\", "/")
        if path ~= "UI/Kit/Gallery.lua" then
            out[#out + 1] = path
        end
    end
    return out
end

local function editorFiles()
    local out = {}
    for path in read(ROOT .. "Hekili.toc"):gmatch("(UI\\Kit\\AplEditor\\[%w_]+%.lua)") do
        out[#out + 1] = (path:gsub("\\", "/"))
    end
    return out
end

-- the code with its comments blanked, and its strings too unless `strings`
local function code(src, strings)
    src = src:gsub("%-%-%[%[.-%]%]", ""):gsub('\\"', "")
    local out = {}
    for line in (src .. "\n"):gmatch("([^\n]*)\n") do
        local text = line:gsub('"[^"]*"', function(s)
            return strings and s:gsub("%-%-", "") or '""'
        end)
        out[#out + 1] = (text:gsub("%-%-.*$", ""))
    end
    return table.concat(out, "\n")
end

local function edges(src, ledger)
    local bad = {}
    ledger = ledger or LEDGER
    local plain = code(src)
    for name, more in plain:gmatch("%f[%w_]ns%.([%w_]+)(%.?[%w_]*)") do
        if not (ledger[name] or ledger[name .. more]) then
            bad[#bad + 1] = "ns." .. name .. (name == "lib" and more or "")
        end
    end
    -- the namespace under another name or handed on (`= ns`, rawget(ns, ...), ns[...]): its fields are read out of sight
    if plain:gsub("local _, ns = %.%.%.", "", 1):find("%f[%w_]ns%f[^%w_]%s*[^%s%.]") then
        bad[#bad + 1] = "ns alone"
    end
    for _, pattern in ipairs({
        "%f[%w_]Hekili[%w_]*", -- the addon, its saved variables and named frames; the widget types are strings
        "%f[%w_]_G%s*%[%s*addon",
        "%f[%w_]addon%f[^%w_]",
    }) do
        for hit in plain:gmatch(pattern) do
            bad[#bad + 1] = hit
        end
    end
    for name in code(src, true):gmatch('%f[%w_]_G%s*%[%s*"([^"]*)"') do
        bad[#bad + 1] = '_G "' .. name .. '"'
    end
    for lib in code(src, true):gmatch('LibStub%(%s*"([^"]+)"') do
        if not LIBS[lib] then
            bad[#bad + 1] = "LibStub " .. lib
        end
    end
    return bad
end

-- what a view may do of these: take its widgets from the pool, and a line break out of what the player typed; `match` is what a
-- search's chip calls its test (a pattern is found by its text all the same)
local VIEW_MAY = { LibStub = true, match = true, gsub = true, ['"[\\r\\n]+"'] = true }

-- what a model does itself that is the contract's (V66), or the client's; `may`: not counted
local function own(src, may)
    local bad = {}
    local plain = code(src)
    for _, word in ipairs({
        "loadstring",
        "setfenv",
        "getfenv",
        "_G",
        "LibStub",
        "CreateFrame",
        "match",
        "gmatch",
        "gsub",
    }) do
        if plain:find("%f[%w_]" .. word .. "%f[^%w_]") then
            bad[#bad + 1] = word
        end
    end
    for s in code(src, true):gmatch('"([^"]*)"') do
        if s:find("[%%%[%^%$]") then -- a pattern; a plain find is none
            bad[#bad + 1] = '"' .. s .. '"'
        end
    end
    for i = #bad, 1, -1 do
        if may and may[bad[i]] then
            table.remove(bad, i)
        end
    end
    return bad
end

-- words a player would read, typed into the kit: a literal with letters (markup aside) anywhere in what a text setter gets
local function words(src)
    local bad = {}
    src = code(src, true):gsub('"[^"]*"', function(s) -- a string's own brackets would break the balance below
        return (s:gsub("%(", "\1"):gsub("%)", "\2"))
    end)
    for call, from in src:gmatch("[:.](%u%a*)()%(") do
        if call:find("Text$") or call:find("Label$") or call:find("Title$") or call == "AddLine" then
            for s in (src:match("^%b()", from) or ""):gmatch('"([^"]*)"') do
                if s:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):find("%a") then
                    bad[#bad + 1] = call .. ' "' .. s:gsub("\1", "("):gsub("\2", ")") .. '"'
                end
            end
        end
    end
    return bad
end

describe("the UI kit boundary", function()
    it("finds the kit's files in the TOC", function()
        local n = {}
        for _, path in ipairs(kitFiles()) do
            n[path:match("[%w_]+%.lua$")] = true
        end
        for _, f in ipairs({ "Style.lua", "Kit.lua", "Controls.lua", "Tokens.lua", "Dialog.lua", "Fields.lua" }) do
            assert.is_true(n[f], f)
        end
    end)

    it("sees each kind of planted edge and word (its own red case)", function()
        for src, want in pairs({
            ["local x = ns.Apl"] = "ns.Apl",
            ["local x = ns.L"] = "ns.L",
            ["ns.AplEditor.EditEntry()"] = "ns.AplEditor",
            ["local x = ns.lib.Other"] = "ns.lib.Other",
            ["local d = Hekili.DB"] = "Hekili",
            ["local d = _G[addon].State"] = "_G[addon",
            ['LibStub("AceConfig-3.0")'] = "LibStub AceConfig-3.0",
            ['local d = _G["Hekili"].DB'] = '_G "Hekili"',
            ["local d = HekiliDB.profiles"] = "HekiliDB",
            ['local x = rawget(ns, "Apl")'] = "ns alone",
            ["local N = ns\nlocal x = N.Apl"] = "ns alone",
        }) do
            assert.are.equal(want, edges(src)[1], src)
        end
        assert.are.same({}, edges('local F = ns.Facade -- not ns.L\nregister("HekiliKitX", ns.lib.Format)'))
        assert.are.same(
            { 'SetText "Cancel"' },
            words('b:SetText("Cancel") c:SetText("") d:SetText("|TInterface:0|t ")')
        )
        assert.are.same(
            { 'SetText "Cancel"', 'SetLabel "Name (new)"', 'AddLine "Default: "' },
            words(
                'b:SetText(ok and "Cancel" or "") c:SetLabel(f(x) .. "Name (new)") d:SetText("|cffffffff" .. s .. "|r")\n'
                    .. 'GameTooltip:AddLine(\n    "Default: " .. s, 1, 1, 1)'
            )
        )
    end)

    it("names nothing outside the ledger, and holds no words of its own", function()
        for _, path in ipairs(kitFiles()) do
            local src = read(ROOT .. path)
            assert.are.same({}, edges(src), path)
            assert.are.same({}, words(src), path)
        end
    end)

    it("keeps the editors to their input: a model names no kit, core or text reading of its own (V1, V66)", function()
        for src, want in pairs({
            ["local x = ns.Apl"] = "ns.Apl",
            ["local x = ns.UIKit"] = "ns.UIKit",
            ["local x = ns.L"] = "ns.L",
            ["local x = Hekili.DB"] = "Hekili",
        }) do
            assert.are.equal(want, edges(src, EDITOR_LEDGER)[1], src)
        end
        assert.are.same({ "loadstring" }, own("local f = loadstring(s)"))
        assert.are.same({ "gmatch", '"%w+"' }, own('for w in s:gmatch("%w+") do end -- not a loadstring'))
        assert.are.same({ '"^!"', '".$"' }, own('return s:find("^!") or s:find(".$") or s:find("!", 1, true)'))
        local files = editorFiles()
        assert.is_true(#files >= 4)
        for _, path in ipairs(files) do
            local src = read(ROOT .. path)
            local view = path:find("View.lua", 1, true)
            assert.are.same({}, edges(src, view and VIEW_LEDGER or EDITOR_LEDGER), path)
            assert.are.same({}, own(src, view and VIEW_MAY), path)
            assert.are.same({}, words(src), path)
            for name, file in pairs(EDITOR_OWNERS) do
                local p = name:gsub("%.", "%%.")
                local here = code(src):find("function%s+" .. p .. "%s*%(") or code(src):find("\n%s*" .. p .. "%s*=[^=]")
                assert.are.equal(path:find(file, 1, true) ~= nil, here ~= nil, path .. " " .. name)
            end
        end
    end)

    it("defines each shared function in its owner file only", function()
        local files = io.popen("find src -name '*.lua' -not -path '*/Libs/*'")
        local seen = {}
        for path in files:lines() do
            local src = code(read(path))
            for name in pairs(OWNERS) do
                local p = name:gsub("%.", "%%.")
                if
                    (path:find("/UI/Kit/", 1, true) or src:find("ns.UIKit", 1, true))
                    and (src:find("function%s+" .. p .. "%s*%(") or src:find("\n%s*" .. p .. "%s*=[^=]"))
                then
                    seen[name] = (seen[name] and seen[name] .. " " or "") .. path:match("[%w_]+%.lua$")
                end
            end
        end
        files:close()
        assert.are.same(OWNERS, seen)
    end)
end)
