local _, ns = ...
-- UI/Kit/AplEditor/CommonView.lua (L2409 lane E1V, APL editor code design 2.6): the parts the editors' windows share, built
-- from the kit. Each takes what its model says and draws it; it holds no condition and reads none. The words are the caller's.
--   E.Explain( input, dlg, topic )    opens the explanation of a keyword over the window
--   E.SummaryView( body, ctx )        the one Summary: a condition's sentences, five lines of them, and its total under them
--   E.IssuesView( body, ctx )         the issues, always the same height, so that one more or less moves nothing (V39)
--   E.NowText( strings, value, pass ) what a value is now, in the colour of its mark; "" for none
-- ctx: { input, dlg } and what each names below.

local K, E = ns.UIKit, ns.AplEditor
local AceGUI = LibStub("AceGUI-3.0")
local ipairs, type, floor, tostring, max = ipairs, type, math.floor, tostring, math.max
local rep = string.rep

local LINES = 5 -- the Summary's (owner, Revision 7)
local ISSUES = 2 -- the issues in view; the others scroll

--- The explanation of `topic` (Info.lua's window) over `dlg`; nothing without the caller's `info`.
function E.Explain(input, dlg, topic)
    if input.info then
        local words = { back = input.strings.back, see = input.strings.see_also }
        K.Info.Open({ key = topic, info = input.info, parent = dlg, words = words })
    end
end

-- "Now: 4.2", "Now: Yes"; nil without a value
local function now(strings, value)
    if type(value) == "boolean" then
        value = value and strings.yes or strings.no
    elseif type(value) == "number" then
        value = tostring(floor(value * 10 + 0.5) / 10)
    end
    return value ~= nil and strings.now:format(value) or nil
end

local function tone(pass)
    return pass == true and "pass" or pass == false and "fail" or "none"
end
local TONES = { pass = "good", fail = "bad", none = "dim", code = "gold", name = "link", implied = "dim" }

function E.NowText(strings, value, pass)
    local s = now(strings, value)
    return s and K.ColorCode(TONES[tone(pass)]) .. s .. "|r" or ""
end

--- Draw( rows, label, value ): rows as the model's Summary gives them, the total's label and what it makes now.
function E.SummaryView(body, ctx)
    local input = ctx.input
    local strings = input.strings
    local card = AceGUI:Create("HekiliKitCard")
    card:SetStyle({ columns = 1, gap = "s" })
    card:SetTitle(strings.summary)
    card:SetMaxLines(LINES)
    body:AddChild(card)
    local text = AceGUI:Create("HekiliKitText")
    card:AddChild(text)
    local total = AceGUI:Create("HekiliKitText")
    card:SetFooter(total)
    local tip = input.info
    local function open(topic)
        E.Explain(input, ctx.dlg, topic)
    end
    return {
        card = card,
        text = text,
        total = total,
        Draw = function(_, rows, label, value)
            local s, spans = "", {}
            local function add(part, kind)
                spans[#spans + 1] = { from = #s + 1, to = #s + #part, kind = kind }
                s = s .. part
            end
            for i, row in ipairs(rows) do
                s = s .. (i > 1 and "\n" or "") .. rep("    ", row.depth)
                for _, span in ipairs(row.spans or {}) do
                    local at = { from = span.from + #s, to = span.to + #s, kind = span.kind, key = span.key }
                    spans[#spans + 1] = at
                end
                s = s .. row.text
                if row.implied then
                    s = s .. "  "
                    add("(" .. strings.implied_group .. ")", "implied")
                end
                local value_ = row.now
                if value_ == nil then
                    value_ = row.pass
                end
                value_ = now(strings, value_)
                if value_ then
                    s = s .. "  "
                    add(value_, tone(row.pass))
                end
            end
            -- as high with one line as with five: an edit moves nothing beside it
            s = s .. rep("\n ", max(0, LINES - #rows))
            text:SetOptions({ text = s, spans = spans, colors = TONES, tip = tip, onOpen = tip and open })
            local shown = now(strings, value)
            local whole = shown and label .. "  " .. shown or label
            local pass = type(value) == "boolean" and tone(value) or "none"
            total:SetOptions({
                text = whole,
                spans = shown and { { from = #whole - #shown + 1, to = #whole, kind = pass } } or nil,
                colors = TONES,
            })
        end,
    }
end

--- Draw( issues, kept ): the contract's issues, each on a line of its own with its button when it can be fixed; `kept`, a
--- line before them, or nil. ctx.pick( issue ) picks what an issue is about, ctx.fix( issue ) fixes it.
function E.IssuesView(body, ctx)
    local input = ctx.input
    local strings, say = input.strings, input.contract.Docs.IssueText
    local list = AceGUI:Create("HekiliKitList")
    body:AddChild(list)
    local fix = strings.fix
    local width = K.TextWidth(fix, "GameFontNormal") + 40 -- the stock button's own ends
    local found = {}
    list:SetOptions({
        height = ISSUES * K.Theme.size.control,
        empty = strings.valid,
        columns = { { key = "text", width = "fill" }, { key = "fix", width = width, align = "end" } },
        onSelect = function(key)
            if found[key] then
                ctx.pick(found[key])
            end
        end,
    })
    return {
        list = list,
        Draw = function(_, issues, kept)
            local rows = {}
            found = {}
            if kept then
                rows[1] = { key = "kept", text = K.ColorSpans(kept, {}, nil, { escape = true }), marker = "warning" }
            end
            for i, issue in ipairs(issues) do
                local cells
                if issue.fix then
                    local b = AceGUI:Create("HekiliKitButton")
                    b:SetText(fix)
                    b:SetCallback("OnClick", function()
                        ctx.fix(issue)
                    end)
                    cells = { fix = b }
                end
                found[i] = issue
                local line = K.ColorSpans(say(issue), {}, nil, { escape = true })
                rows[#rows + 1] = { key = i, text = line, marker = issue.severity, cells = cells }
            end
            list:SetRows(rows, true)
        end,
    }
end
