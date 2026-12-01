-- tests/Forever/launcher_menu_tokens_spec.lua (SET-G final review I1): the launcher menu (UI.lua: the minimap /
-- addon-compartment right-click menu) lists a pack's toggle, choice and slider settings, whose name, desc and choice
-- entries carry the kit's {spell:id} tokens; the menu shows the client's plain names, never a token.
local headless = require("Game.harness.headless")

local CLASSES = { HUNTER = { 3, 1484 }, PALADIN = { 2, 1486 }, DRUID = { 11, 1483 }, WARLOCK = { 9, 1490 } }

local function boot(token)
    local H = headless.new({
        character = { class = token, classID = CLASSES[token][1], specID = CLASSES[token][2], level = 60 },
    })
    assert(#H.loadErrors == 0, table.concat(H.loadErrors, "\n"))
    headless.cycle(H, H.ctl.now + 0.2)
    return H
end

-- every text of every button the menu offers (and its sub-menus), and what pressing each button prints
local function texts(H)
    local menu = H.env.HekiliMenu
    local out, seen = {}, {}
    local hk = H.Hekili
    local print, notify = rawget(hk, "Print"), rawget(hk, "Notify")
    local function rec(_, s)
        out[#out + 1] = tostring(s)
    end
    local function add(b)
        for _, f in ipairs({ "text", "tooltipTitle", "tooltipText" }) do
            out[#out + 1] = type(b[f]) == "string" and b[f] or nil
        end
    end
    local function walk(list, level)
        local buttons = {}
        menu.AddButton = function(b)
            buttons[#buttons + 1] = b
        end
        menu:initialize(level, list)
        for _, b in ipairs(buttons) do
            if not seen[b] then
                seen[b] = true
                add(b)
                if b.func then
                    hk.Print, hk.Notify = rec, rec
                    pcall(b.func)
                    hk.Print, hk.Notify = print, notify
                    add(b) -- a press re-sets the text
                end
                if b.menuList then
                    walk(b.menuList, level + 1)
                end
            end
        end
    end
    for id in pairs(hk.Engine.Registry.Specs()) do
        if id > 0 then
            hk.Engine.Output.status.specID = id
            walk(nil, 1)
        end
    end
    return out
end

describe("the launcher menu", function()
    for _, class in ipairs({ "HUNTER", "PALADIN", "DRUID", "WARLOCK" }) do
        it("shows no token in its text (" .. class .. ")", function()
            local list = texts(boot(class))
            assert.is_true(#list > 20, "the menu listed too little to mean anything: " .. #list)
            local hits = {}
            for _, s in ipairs(list) do
                if s:find("{%a+:") then
                    hits[#hits + 1] = s
                end
            end
            table.sort(hits)
            assert.are.same({}, hits)
        end)
    end
end)
