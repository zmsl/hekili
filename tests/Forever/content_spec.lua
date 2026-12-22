-- tests/Forever/content_spec.lua (restructure plan, Task 8): Engine/Content.lua, the content loader OnInitialize runs:
-- it loads Hekili_Shared first, then picks Hekili_<Class> by the player's class and loads it when its
-- X-Hekili-ContentAPI matches, and keeps a notice (shown at OnEnable by ns.ContentNotice) when the shared load fails,
-- the class cannot be read, or the pack is missing, of another content API (not loaded), or fails to load; once per
-- session. A fake C_AddOns records the calls.
local addons = require("helpers.addons")

describe("Engine/Content.lua", function()
    local WARRIOR = { "load Hekili_Shared", "meta Hekili_Warrior X-Hekili-ContentAPI", "load Hekili_Warrior" }
    local calls, notes, meta, loadResult, classToken, saved, ns
    local finished -- each Fields.Finish call: how many client calls had run by then
    local badWords -- Fields.badWords: a state name's refused help text
    local finishErr, inFile, logged -- Finish's raise, Fields.failed before it (a pack file's raise), ns.Error's log

    -- a fresh load of Content.lua (its once-per-session flag reset), LoadContent, then ContentNotice; `again` repeats
    -- both calls on the same load, as OnInitialize and a disable/enable's OnEnable would
    local function run(again)
        calls, notes, finished, logged = {}, {}, {}, {}
        ns = {
            L = require("helpers.english"),
            Error = function(msg)
                logged[#logged + 1] = msg
            end,
            Fields = { -- Engine/Schema/Fields.lua's end-of-load checks
                failed = inFile,
                badWords = badWords,
                Finish = function()
                    finished[#finished + 1] = #calls
                    if finishErr then
                        error(finishErr, 0)
                    end
                end,
            },
            Facade = {
                UnitClass = function(unit)
                    assert.are.equal("player", unit)
                    return "Name", classToken, 1
                end,
                C_AddOns = {
                    GetAddOnMetadata = function(name, key)
                        calls[#calls + 1] = "meta " .. name .. " " .. key
                        return meta[name] and meta[name][key]
                    end,
                    LoadAddOn = function(name)
                        calls[#calls + 1] = "load " .. name
                        return loadResult(name)
                    end,
                },
            },
        }
        _G.Hekili = {
            Notify = function(_, text)
                notes[#notes + 1] = text
            end,
        }
        assert(loadfile("src/Hekili/Engine/Content.lua"))("Hekili", ns)
        for i = 1, again and 2 or 1 do
            ns.LoadContent()
            ns.ContentNotice()
            if i == 1 and type(again) == "function" then
                again()
            end
        end
    end

    after_each(function()
        _G.Hekili = saved or nil
    end)

    before_each(function()
        saved = rawget(_G, "Hekili") or false
        finishErr, inFile, badWords = nil, nil, nil
        meta = {}
        for _, name in ipairs(addons.CONTENT) do
            meta[name] = addons.meta(name)
        end
        loadResult = function()
            return true
        end
        classToken = "WARRIOR"
    end)

    it("loads Hekili_Warrior for a Warrior, whose TOC declares the core's content API", function()
        run()
        assert.are.same(WARRIOR, calls)
        assert.are.same({}, notes)
        classToken = "DRUID"
        run()
        assert.are.same({ "load Hekili_Shared", "meta Hekili_Druid X-Hekili-ContentAPI", "load Hekili_Druid" }, calls)
    end)

    it("Notifies once for a class with no pack installed, and loads only the shared content", function()
        classToken = "NOPACK" -- a synthetic class with no content addon
        run()
        assert.are.same({ "load Hekili_Shared", "meta Hekili_Nopack X-Hekili-ContentAPI" }, calls)
        assert.are.same({ "no Forever pack for Nopack; install Hekili_Nopack" }, notes)
    end)

    it("Notifies a content API mismatch and does not load the pack", function()
        meta.Hekili_Warrior["X-Hekili-ContentAPI"] = "6"
        run()
        assert.are.same({ "load Hekili_Shared", "meta Hekili_Warrior X-Hekili-ContentAPI" }, calls)
        assert.are.same(1, #notes)
        assert.is_truthy(notes[1]:find("Hekili_Warrior", 1, true))
        assert.is_truthy(notes[1]:find("content API 6", 1, true))
    end)

    it("Notifies a failed pack load, whether LoadAddOn refuses or raises", function()
        loadResult = function(name)
            return name == "Hekili_Shared", "DISABLED"
        end
        run()
        assert.are.same(WARRIOR, calls)
        assert.are.same({ "could not load Hekili_Warrior (DISABLED)" }, notes)
        loadResult = function(name)
            if name ~= "Hekili_Shared" then
                error("boom", 0)
            end
            return true
        end
        run()
        assert.are.same({ "could not load Hekili_Warrior (boom)" }, notes)
    end)

    it("Notifies a failed shared load and tries no pack (it depends on the shared content)", function()
        loadResult = function()
            return false, "DISABLED"
        end
        run()
        assert.are.same({ "load Hekili_Shared" }, calls)
        assert.are.same({ "could not load Hekili_Shared (DISABLED)" }, notes)
        loadResult = function()
            error("boom", 0)
        end
        run()
        assert.are.same({ "could not load Hekili_Shared (boom)" }, notes)
    end)

    it("records the loaded pack's addon (its string table labels the built-in priorities)", function()
        run()
        assert.are.equal("Hekili_Warrior", ns.PackAddon)
        classToken = "NOPACK"
        run()
        assert.is_nil(ns.PackAddon)
    end)

    it("runs once per session: a second call loads nothing and repeats no notice", function()
        run(true)
        assert.are.same(WARRIOR, calls)
        classToken = "NOPACK" -- a synthetic class with no content addon
        run(true)
        assert.are.same({ "load Hekili_Shared", "meta Hekili_Nopack X-Hekili-ContentAPI" }, calls)
        assert.are.same({ "no Forever pack for Nopack; install Hekili_Nopack" }, notes)
    end)

    -- refactor plan lane 3: V3 and V4 need every registration of the load, so they run once, after the last load, also
    -- when no pack loads
    it("runs the field registry's end-of-load checks once, after the last load, whatever the outcome", function()
        run(true)
        assert.are.same({ #WARRIOR }, finished)
        classToken = "NOPACK"
        run()
        assert.are.same({ 2 }, finished)
        loadResult = function()
            return false, "DISABLED"
        end
        run()
        assert.are.same({ 1 }, finished)
    end)

    -- fable-r3-decision.md 1: a failed end-of-load pass is reported and the load goes on; the registry closes either way
    it(
        "adds a failed end-of-load check to the notice, keeps a load's notice, logs it, and closes the registry",
        function()
            run()
            assert.is_true(ns.Fields.closed)
            assert.are.same({}, logged)
            finishErr = "Hekili field check V3: x"
            classToken = "NOPACK"
            run()
            assert.is_true(ns.Fields.closed)
            assert.are.same({
                "no Forever pack for Nopack; install Hekili_Nopack\n"
                    .. "a content load check failed, so that content may be incomplete: Hekili field check V3: x",
            }, notes)
            assert.are.same({ finishErr }, logged)
            inFile, finishErr = "Hekili field check V2: y", nil -- a pack file raised; Finish passed: noted, not logged
            classToken = "WARRIOR"
            run()
            assert.are.same(
                { "a content load check failed, so that content may be incomplete: Hekili field check V2: y" },
                notes
            )
            assert.are.same({}, logged)
            -- refused help text has a line of its own (describe logged it): the content is whole
            badWords = "Hekili field check V2: z"
            run()
            local own = "the condition editor's help for a name was left out: Hekili field check V2: z"
            assert.are.same({
                "a content load check failed, so that content may be incomplete: Hekili field check V2: y\n" .. own,
            }, notes)
            inFile = nil
            run()
            assert.are.same({ own }, notes)
            assert.are.same({}, logged)
        end
    )

    it("declares one content API in every content TOC", function()
        for _, name in ipairs(addons.CONTENT) do
            assert.are.equal("18", addons.meta(name)["X-Hekili-ContentAPI"], name)
        end
        local src = assert(io.open("src/Hekili/Engine/Content.lua")):read("*a")
        assert.is_truthy(src:find("\nlocal CONTENT_API = 18\n", 1, true))
    end)

    it("without a class token, loads the shared content only and Notifies once to /reload (nothing retries)", function()
        classToken = nil
        run(function()
            classToken = "WARRIOR"
        end)
        assert.are.same({ "load Hekili_Shared" }, calls)
        assert.are.same({ "could not read your class at load; /reload" }, notes)
    end)
end)
