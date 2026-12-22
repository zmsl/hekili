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
local ipairs, type, floor, abs, tostring, max = ipairs, type, math.floor, math.abs, tostring, math.max

local STEP = 12 -- a depth of the Summary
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
local TONES = { pass = "good", fail = "bad", none = "dim", code = "gold", name = "link", implied = "dim" } -- l10n: verbatim

local MARKS = { pass = " |A:common-icon-checkmark:12:12|a", fail = " |A:common-icon-redx:12:12|a", none = "" }

function E.NowText(strings, value, pass)
    if type(value) == "boolean" and pass ~= nil then
        value = pass -- with its Not: what the line says, not the part the Not reverses
    end
    local s, t = now(strings, value), tone(pass)
    return s and K.ColorCode(TONES[t]) .. s .. "|r" .. MARKS[t] or ""
end

--- `format` ("%d |4Error:Errors;") with its number.
function E.Count(format, n)
    return format:format(n)
end

--- Draw( rows, label, value ): rows as the model's Summary gives them, the total's label and what it makes now.
function E.SummaryView(body, ctx)
    local input = ctx.input
    local strings = input.strings
    local card = AceGUI:Create("HekiliKitCard")
    card:SetStyle({ columns = 1, gap = "s" })
    card:SetTitle(strings.summary)
    local most = LINES + 1 -- the room between them is a line's
    card:SetMaxLines(most, true) -- always all of it: nothing beside it moves
    body:AddChild(card)
    local sheet = AceGUI:Create("HekiliKitPage")
    sheet:SetStyle({ gap = 3 })
    card:AddChild(sheet)
    local total = AceGUI:Create("HekiliKitText")
    card:SetFooter(total)
    local tip = input.info
    local function open(topic)
        E.Explain(input, ctx.dlg, topic)
    end
    local lines = {} -- { row, text, now } each, kept for the next draw

    local function newLine()
        local row = AceGUI:Create("HekiliKitRow")
        local said, value = AceGUI:Create("HekiliKitText"), AceGUI:Create("HekiliKitText")
        said:SetStyle({ grow = 1 })
        row:AddChild(said)
        row:AddChild(value)
        sheet:AddChild(row)
        return { row = row, said = said, now = value }
    end
    return {
        card = card,
        lines = lines,
        total = total,
        --- The card's height in a column of `width`; nil: its five lines'. Never less than those.
        SetHeight = function(_, height, width)
            local n, h = LINES + 1, card:CachedMeasure(width)
            if height and card.lineH then
                n = max(n, (height - h + card.bodyShown) / card.lineH)
            end
            if abs(n - most) * (card.lineH or 1) > 0.5 then
                most = n
                card:SetMaxLines(n, true)
            end
        end,
        --- `why`: why nobody knows the value, when it is nil.
        Draw = function(_, rows, label, value, why)
            for i = 1, max(#rows, #lines) do
                local l = lines[i] or newLine()
                lines[i] = l
                K.SetHidden(l.row, i > #rows)
                local row = rows[i]
                if row then
                    local s, spans = row.text, row.spans
                    if row.implied then
                        spans = {}
                        for k, span in ipairs(row.spans or {}) do
                            spans[k] = span
                        end
                        spans[#spans + 1] = { from = #s + 1, to = #s + #strings.implied_group + 3, kind = "implied" }
                        s = s .. " (" .. strings.implied_group .. ")"
                    end
                    if l.depth ~= row.depth then
                        l.depth = row.depth
                        l.row:SetStyle({ wrap = false, align = "start", gap = "m", padding = { 0, 0, 0, row.depth * STEP } })
                    end
                    l.said:SetOptions({ text = s, spans = spans, colors = TONES, tip = tip, onOpen = tip and open })
                    local shown = row.now
                    if shown == nil then
                        shown = row.pass
                    end
                    l.now:SetText(E.NowText(strings, shown, row.pass))
                end
            end
            local shown
            if value == nil then
                shown = K.ColorCode("dim") .. strings.unknown_result:format(why or strings.no_value) .. "|r"
            elseif type(value) == "boolean" then
                shown = K.ColorCode(value and "good" or "bad") .. (value and strings.yes or strings.no) .. "|r" .. MARKS[tone(value)]
            else
                shown = tostring(floor(value * 10 + 0.5) / 10)
            end
            local line = K.ColorCode("dim") .. label .. "|r  " .. shown
            total:SetText(line)
        end,
    }
end

--- Draw( issues, kept ): the contract's issues, each on a line of its own with its button when it can be fixed; `kept`, a
--- line before them, or nil. ctx.pick( issue ) picks what an issue is about, ctx.fix( issue ) fixes it.
function E.IssuesView(body, ctx)
    local input = ctx.input
    local strings, say = input.strings, input.contract.Docs.IssueText
    local card = AceGUI:Create("HekiliKitCard")
    card:SetStyle({ columns = 1, gap = "s" })
    card:SetTitle(strings.issues)
    body:AddChild(card)
    local list = AceGUI:Create("HekiliKitList")
    card:AddChild(list)
    local fix = strings.fix
    local width = K.TextWidth(fix, "GameFontNormal") + 40 -- the stock button's own ends
    local found = {}
    list:SetOptions({
        height = ISSUES * K.Theme.size.control,
        empty = K.ColorCode("good") .. strings.no_issues .. "|r",
        columns = { { key = "marker", width = 14 }, { key = "text", width = "fill" }, { key = "fix", width = width, align = "end" } },
        onSelect = function(key)
            if found[key] then
                ctx.pick(found[key])
            end
        end,
    })
    return {
        card = card,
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
