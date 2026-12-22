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
local LINES, GAP = 5, 4 -- the Summary's (owner, Revision 7), and the room between them
local ISSUES = 2 -- the issues in view; the others scroll

--- The explanation of `topic` (Info.lua's window) over `dlg`; nothing without the caller's `info`.
function E.Explain(input, dlg, topic)
    if input.info then
        local words = { back = input.strings.back, see = input.strings.see_also }
        K.Info.Open({ key = topic, info = input.info, parent = dlg, words = words })
    end
end

local TONES = { code = "gold", name = "link", implied = "dim" } -- l10n: verbatim

-- What something makes now, the one place that shows it: a small block, green (true), red (false) or grey (nobody knows), with
-- a mark in it, so that it does not rest on its colour alone.
local STATES = {
    yes = { icon = "common-icon-checkmark", fill = "good" },
    no = { icon = "common-icon-redx", fill = "bad" },
    unknown = { text = "?", fill = "unknown" },
}
for _, o in pairs(STATES) do
    o.boxed, o.size, o.hit = true, 10, 16
end

--- A block: { w = its widget, Set( block, pass ) } with pass true, false or nil. `tell`: fn() -> its tooltip's entry, asked
--- when the pointer comes and while it stays; `pick`: fn(), a click on it, or nil.
function E.Block(tell, pick)
    local w = AceGUI:Create("HekiliKitIcon")
    w:SetCallback("OnClick", pick)
    return {
        w = w,
        Set = function(self, pass)
            local state = pass == true and "yes" or pass == false and "no" or "unknown"
            if self.state ~= state then
                self.state = state
                w:SetOptions(STATES[state])
                K.Tip(w, tell)
            end
            K.RefreshTip(w.frame)
        end,
    }
end

--- A value in a tooltip's sentence or as the Result: 4.2, Yes, or a word as it is.
function E.ValueText(strings, value)
    if type(value) == "boolean" then
        return value and strings.yes or strings.no
    elseif type(value) == "number" then
        return tostring(floor(value * 10 + 0.5) / 10)
    end
    return value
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
    local least = LINES * (STATES.yes.hit + GAP) / K.TextHeight("0", "GameFontHighlight", 100) -- each as high as its block
    local most = least
    card:SetMaxLines(most, true) -- always all of it: nothing beside it moves
    body:AddChild(card)
    local sheet = AceGUI:Create("HekiliKitPage")
    sheet:SetStyle({ gap = GAP })
    card:AddChild(sheet)
    local foot = AceGUI:Create("HekiliKitRow")
    foot:SetStyle({ wrap = false, align = "center", gap = "m" })
    local total = AceGUI:Create("HekiliKitText")
    total:SetStyle({ grow = 1 })
    total:SetColor("dim")
    foot:AddChild(total)
    local result = E.Block(ctx.tell)
    foot:AddChild(result.w)
    card:SetFooter(foot)
    local tip = input.info
    local function open(topic)
        E.Explain(input, ctx.dlg, topic)
    end
    local lines = {} -- { row, text, now } each, kept for the next draw

    local function newLine()
        local row = AceGUI:Create("HekiliKitPage")
        local l = { row = row, said = AceGUI:Create("HekiliKitText") }
        row:AddChild(l.said)
        l.block = E.Block(function()
            return ctx.tell(l.id)
        end)
        row:AddChild(l.block.w)
        sheet:AddChild(row)
        return l
    end
    return {
        card = card,
        lines = lines,
        result = result,
        total = total,
        --- The card's height in a column of `width`; nil: its five lines'. Never less than those.
        SetHeight = function(_, height, width)
            local n, h = least, card:CachedMeasure(width)
            if height and card.lineH then
                n = max(n, (height - h + card.bodyShown) / card.lineH)
            end
            if abs(n - most) * (card.lineH or 1) > 0.5 then
                most = n
                card:SetMaxLines(n, true)
            end
        end,
        Draw = function(_, rows, label, value)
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
                        l.row:SetStyle({
                            layout = "grid",
                            columns = { "fill", STATES.yes.hit },
                            align = "start",
                            gap = "m",
                            padding = { 0, 0, 0, row.depth * STEP },
                        })
                    end
                    l.said:SetOptions({ text = s, spans = spans, colors = TONES, tip = tip, onOpen = tip and open })
                    l.id = row.id
                    l.block:Set(ctx.pass(row.pass))
                end
            end
            local number = type(value) == "number" and ctx.pass(true) -- the field wants one: it is shown itself
            local line = number and label .. "  " .. K.ColorCode("text") .. E.ValueText(strings, value) .. "|r" or label
            total:SetText(line)
            K.SetHidden(result.w, number and true or false)
            if not number then
                result:Set(ctx.pass(value))
            end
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
