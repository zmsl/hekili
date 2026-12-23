local _, ns = ...
-- Options/AplInput.lua (L2409, APL editor code design 2.4; lane A1): what the condition, entry and priority editors get
-- from the game, as plain data and functions: Context (the registries as AplVocab's rows), Strings (their own words),
-- CodePack and Info (the contract's grammar and words over a names lookup), Evaluate (a saved entry's values now) and
-- Watch (read-only in combat). The editors name none of this: a caller hands it to them. Nothing here runs in an update.

local I = {}
ns.AplInput = I

local L = ns.L
local Facade = ns.Facade
local V = ns.AplVocab
local format = string.format
local pairs, ipairs, type, tonumber, rawget = pairs, ipairs, type, tonumber, rawget

-- Context ----------------------------------------------------------------------------------------------------------------

-- the words of the built-in actions that are no spell and no fixed item (their registered names are English)
local ACTIONS = {
    healthstone = L["Healthstone"],
    potion = L["Potion"],
    trinket1 = L["Trinket #1"],
    trinket2 = L["Trinket #2"],
    use_items = L["Use Items"],
    use_defensive_items = L["Use Defensive Items"],
}

local TOGGLES = {
    cooldowns = L["Cooldowns"],
    minor_cooldowns = L["Minor CDs"],
    defensives = L["Defensives"],
    interrupts = L["Interrupts"],
    potions = L["Potions"],
    custom1 = L["Custom 1"],
    custom2 = L["Custom 2"],
}

-- a client constant's text ("RAGE": "Rage"); nil without one
local function client(name)
    local s = _G[name:upper()]
    return type(s) == "string" and s or nil
end

-- a registry's own entries (its other keys, ids, copies and the client's names, lead to them), and those other words.
-- rawget: reading a field loads the entry, which writes into the registry being walked.
local function own(registry)
    local keys, alias = {}, {}
    for k, v in pairs(registry) do
        local key = rawget(v, "key")
        if k == key then
            keys[#keys + 1] = k
        elseif type(k) == "string" and k:find("^[%l%d_]+$") then
            alias[k] = key
        end
    end
    return keys, alias
end

local function abilities(ctx, R, contract)
    local all, list = R.Abilities(), {}
    local keys, alias = own(all)
    for _, key in ipairs(keys) do
        local a = all[key]
        local item, id = a.item, a.id -- a function's item is the one the player has now
        local spell = type(id) == "number" and id > 0
        local token = type(item) == "number" and format("{item:%d}", item) or spell and format("{spell:%d}", id)
        local label = token or ACTIONS[key]
        if not label and type(a.listName) == "string" then
            label = a.listName:match("%[(.-)%]") -- the client's word for a slot
        end
        local general = rawget(a, "from") == 0
        local capped = (rawget(a, "excess_cap") ~= nil or a.funcs and a.funcs.excess_cap) and true or nil
        local gate = rawget(a, "healthGate")
        list[#list + 1] = {
            key = key,
            label = label,
            id = spell and id or nil,
            item = type(item) == "number" and item or nil,
            -- shortcut: the shared spells are the race's (Schema/Races.lua marks none); mark them there when one is not
            origin = not general and "class" or spell and not item and id ~= R.GCD_SPELL and "racial" or "general",
            category = item and L["Items"] or L["Abilities"],
            -- health_gate: the percent of the target's health it is usable at, and below
            flags = (capped or gate) and { excess_cap = capped, health_gate = gate and 100 * gate } or nil,
            -- an entry type's word (Wait, Call Action List) is no ability to pick
            hidden = not label or rawget(a, "unlisted") or contract.TypeOf({ action = key }) ~= "use" or nil,
        }
    end
    ctx.ability, ctx.alias.ability = list, alias
end

local function auras(ctx, R)
    local all, shared, list, by = R.Auras(), R.Specs()[0].auras, {}, {}
    for _, a in ipairs(ctx.ability) do
        by[a.key] = a
    end
    local keys, alias = own(all)
    for _, key in ipairs(keys) do
        local a, ability = all[key], by[key]
        local id = a.id
        local spell = type(id) == "number" and id > 0
        -- an aura without a spell of its own is the ability's of its name; else nobody names it: known, not offered
        local label = spell and format("{spell:%d}", id) or ability and ability.label
        local general, race = shared[key] == a, ability and ability.origin == "racial"
        list[#list + 1] = {
            key = key,
            label = label,
            id = spell and id or nil,
            origin = not general and "class" or race and "racial" or "general",
            category = L["Auras"],
            hidden = not label or general and race and ability.hidden or nil, -- another race's
        }
    end
    ctx.aura, ctx.alias.aura = list, alias
end

local TYPES = { toggle = "bool", slider = "number", choice = "text" }

-- the spec's settings as its settings page words them (Options/SettingsPage.lua), each choice's values by their own label
local function settings(ctx, R, specID)
    local P, spec = ns.SettingsPage, R.Specs()[specID]
    local units, hidden, full, list = {}, {}, {}, {}
    for _, e in ipairs(spec.settings) do
        units[e.name] = e.unit
        local name = e.info.name
        if ns.shortNames[name] then -- the page's short name leans on its card's title; here the whole one
            full[e.name] = P.Mark(name(), e.spell and R.Abilities()[e.spell], e.item)
        end
        hidden[e.name] = P.OwnHidden(e.info, { "packs", spec.key, "core", e.name })
    end
    for _, f in ipairs(P.Collect(spec.settings, P.Context(specID))) do
        local unit, choices = units[f.key], nil
        if f.list then
            choices = {}
            for value, text in pairs(f.list) do
                -- in a text a word needs its quotes: without them it reads as the name of something
                local write = type(value) == "string" and "'" .. value .. "'" or tostring(value)
                -- plain, for a sentence too: a potion's text brings a picture and colours
                text = text:gsub("|T.-|t%s*", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                choices[#choices + 1] = { key = value, text = text, write = write }
            end
            table.sort(choices, function(a, b)
                return tostring(a.key) < tostring(b.key)
            end)
        end
        list[#list + 1] = {
            key = f.key,
            label = full[f.key] or f.label,
            doc = f.tooltip,
            category = f.section and f.section.name or nil,
            type = (unit == "seconds" or unit == "percent") and unit or TYPES[f.type],
            unit = unit,
            choices = choices,
            hidden = hidden[f.key] or nil,
        }
    end
    ctx.setting = list
end

-- the state names the class registered, with the words they came with; the core's own beside them (Docs.STATE)
local function states(ctx, R, contract, spec)
    local shared, meta, seen = R.Specs()[0], R.StateWords(), {}
    ctx.scalar, ctx.table = {}, {}
    local function add(key, words, origin)
        if seen[key] then
            return
        end
        seen[key] = true
        words = words or {}
        local kind = words.fields and "table" or "scalar"
        ctx[kind][#ctx[kind] + 1] = {
            key = key,
            label = words.label,
            doc = words.doc,
            say = words.say,
            type = words.type or "unknown",
            fields = words.fields,
            category = words.category,
            origin = origin,
            hidden = not words.label or words.hidden, -- known, never offered
        }
    end
    for _, kind in ipairs({ "stateExprs", "stateFuncs", "stateTables" }) do
        for _, from in ipairs({ shared, R.Kit() or spec, spec }) do
            for key in pairs(from[kind]) do
                add(key, meta[key], shared[kind][key] and "general" or "class")
            end
        end
    end
    for key, words in pairs(contract.Docs.STATE) do
        add(key, words, "general")
    end
end

-- how many entries of `lists` name each thing, onto its row
local function count(ctx, lists, contract)
    local Condition, rows = contract.Condition, {}
    for kind, list in pairs(ctx) do
        if kind ~= "alias" and kind ~= "origins" then
            rows[kind] = {}
            for _, row in ipairs(list) do
                rows[kind][row.key] = row
            end
        end
    end
    local seen
    local function use(kind, key)
        key = ctx.alias[kind] and ctx.alias[kind][key] or key
        local row = key and rows[kind] and rows[kind][key]
        if row and not seen[row] then
            seen[row] = true
            row.used = (row.used or 0) + 1
        end
    end
    V.Each(lists, function(entry)
        seen = {}
        if entry.action then
            use("ability", entry.action)
        end
        for key, value in pairs(entry) do
            local k = contract.KEYS[key]
            if k and k.pick and key ~= "action" then
                use(k.pick, value)
            elseif k and (k.control == "cond" or k.control == "expr") and type(value) == "string" then
                local text = contract.ToText(key, value)
                for _, t in ipairs(Condition.Tokenize(text)) do
                    if t.kind == "name" then
                        local word = text:sub(t.from, t.to)
                        local space = word:match("^[%w_]+")
                        local row = Condition.NAMES[space]
                        for _, part in ipairs(row and row.object and t.parts or {}) do
                            if part.role == "object" then
                                use(row.object, text:sub(part.from, part.to))
                            end
                        end
                        if not row then
                            use("resource", space)
                            use("scalar", word)
                            use("table", space)
                        end
                    end
                end
            end
        end
    end)
end

--- What the editors can offer for spec `specID` and a priority's `lists` (as saved), for AplVocab.Build: read once, as an
--- editor opens. Another class's names are not here: only the player's class is loaded (its words then read as unknown);
--- a spec that is not loaded gets the general ones, and no settings.
function I.Context(specID, lists)
    local R, contract, prof = Hekili.Engine.Registry, ns.Apl, Hekili.DB.profile
    local loaded = R.Specs()[specID]
    local spec, sp = loaded or R.Specs()[0], rawget(prof.specs, specID)
    local ctx = V.Own(lists, function(list, place)
        return format(L["Set in the action list %s, entry %d."], list, place)
    end)
    ctx.alias = { toggle = { essences = "minor_cooldowns" } } -- upstream's name for it (Engine/Sim/State.lua)
    ctx.origins = { class = L["Class"], racial = L["Racial"], general = L["General"] }

    abilities(ctx, R, contract)
    auras(ctx, R)
    if loaded then
        settings(ctx, R, specID)
    end
    states(ctx, R, contract, spec)

    ctx.talent = {}
    for key, t in pairs(spec.talents) do
        ctx.talent[#ctx.talent + 1] = { key = key, label = t[2] and format("{spell:%d}", t[2]), id = t[2] }
    end
    ctx.resource = { { key = "health", label = client("HEALTH") } } -- every player's; no pack registers it
    for key in pairs(spec.resources) do
        ctx.resource[#ctx.resource + 1] = { key = key, label = client(key) }
    end
    local labels = {} -- a pack's window has no name: its ability's when it is called so, else its own word
    for _, a in ipairs(ctx.ability) do
        labels[a.key] = a.label
    end
    for key, w in pairs(R.Windows()) do
        ctx.window[#ctx.window + 1] = { key = key, label = labels[key], hidden = w.unlisted or nil }
    end
    ctx.potion = {}
    for key in pairs(R.PotionList()) do
        local p = R.Potions()[key]
        local item = p and p.item
        ctx.potion[#ctx.potion + 1] = {
            key = key,
            label = type(item) == "number" and format("{item:%d}", item) or key == "default" and L["Default"] or nil,
            item = item,
        }
    end
    ctx.toggle = {}
    for key in pairs(prof.toggles) do
        local label = TOGGLES[key]
        local given = sp and sp[key .. "Name"] -- the player's name for a custom one
        if label and given and given ~= "" and given ~= ns.specTemplate[key .. "Name"] then
            label = given
        end
        if key == "movement" and R.MovementSpec(specID) then
            label = L["Movement"]
        end
        ctx.toggle[#ctx.toggle + 1] = { key = key, label = label, type = "bool", hidden = not label or nil }
    end

    for kind, rows in pairs(ctx) do
        if kind ~= "alias" and kind ~= "origins" then
            for _, row in ipairs(rows) do
                if row.label then
                    local name, loading = Hekili:ResolveTokens(row.label, "plain")
                    row.name = not loading and name or row.key -- an item the client has not loaded yet
                end
            end
        end
    end
    count(ctx, lists, contract)
    return ctx
end

--- The names lookup for spec `specID` and `lists`: Context through AplVocab; and `swap( entry, now )`, what bars an entry
--- from a target swap (`now`: the lists as they are being edited, nil: as saved); true: its Target Condition does not compile by
--- itself, so the engine counts it as none.
function I.Names(specID, lists)
    local GetSpellTexture = Facade.C_Spell.GetSpellTexture
    local GetItemInfoInstant = Facade.C_Item.GetItemInfoInstant
    -- shortcut: an accented capital sorts after z; use the kit's own sort key once Search.lua exports it
    local names = V.Names(V.Build(I.Context(specID, lists), ns.UIKit.Fold))
    -- a file ID and a path stay as they are typed; a spell or an item becomes its icon's file ID, all the engine reads
    function names.icon(text)
        local id, own = tonumber(text), text
        if not id and text:find("[\\/]") then
            id = Facade.GetFileIDFromPath(text)
        elseif not id then
            local item, spell = text:match("^item:(%d+)$"), text:match("^spell:(%d+)$")
            if item then
                id = select(5, GetItemInfoInstant(tonumber(item)))
            else
                id = GetSpellTexture(tonumber(spell) or text)
            end
            own = nil
        end
        if Facade.issecretvalue(id) or not id then
            return nil
        end
        return id, own or tostring(id)
    end
    -- shortcut: the class's abilities and items; the spellbook, the bags and all the game's icons when somebody asks for them
    function names.icons()
        local out, seen = {}, {}
        for _, group in ipairs(names.groups("ability")) do
            local items = {}
            for _, item in ipairs(group.items) do
                local kind, id = item.text:match("^{(%l+):(%d+)}")
                local icon = kind and names.icon(kind .. ":" .. id)
                if icon and not seen[icon] then
                    seen[icon] = true
                    items[#items + 1] =
                        { key = tostring(icon), text = item.text, icon = icon, tip = { [kind] = tonumber(id) } }
                end
            end
            out[#out + 1] = items[1] and { label = group.label, sub = group.sub, items = items } or nil
        end
        return out
    end
    names.swap = function(entry, now)
        local S = Hekili.Scripts
        if S.TargetError and S:TargetError(entry) then
            return true
        end
        return (ns.TargetIf.Barred(entry, now or lists))
    end
    return names
end

-- The editors' own words ----------------------------------------------------------------------------------------------------

--- The words of the editors that belong to no part of the contract, by the editors' keys, already translated. `%d`, `%s` and
--- `|4one:many;` are the editors' to fill.
function I.Strings()
    return {
        edit_priority = L["Edit Priority"],
        edit_entry = L["Edit Entry"],
        edit_conditions = L["Edit Conditions"],
        edit_conditions_more = L["Edit Conditions…"],
        accept = L["Accept"],
        cancel = L["Cancel"],
        read_only_combat = L["Read-only in combat."],
        fix_errors = L["Fix %d |4error:errors; to accept."],
        errors = L["%d |4Error:Errors;"],
        warnings = L["%d |4Warning:Warnings;"],
        valid = L["Valid"],
        changed = L["Changed"],
        checks = L["Checks"],
        text = L["Text"],
        summary = L["Summary"],
        issues = L["Issues"],
        no_issues = L["No issues"],
        conditions = L["Conditions"],
        modifiers = L["Modifiers"],
        display = L["Display"],
        action = L["Action"],
        category = L["Category"],
        name = L["Name"],
        property = L["Property"],
        operator = L["Operator"],
        value = L["Value"],
        add_check = L["Add Check"],
        add_group = L["Add Group"],
        move_up = L["Move Up"],
        move_down = L["Move Down"],
        move_out = L["Move out of Group"],
        move_into_group = L["Move into Group"],
        reverse_group = L["Reverse This Group"],
        implied_group = L["automatic group"],
        duplicate = L["Duplicate"],
        delete = L["Delete"],
        fix = L["Fix"],
        value_only = L["Value Only"],
        result = L["Result"],
        resource = L["Resource"],
        other = L["Other"],
        whole = L["The whole condition"],
        check_yes = L["This check is true."],
        check_no = L["This check is false."],
        group_yes = L["This group is true."],
        group_no = L["This group is false."],
        whole_yes = L["The whole condition is true."],
        whole_no = L["The whole condition is false."],
        value_is = L["%s: %s."],
        yours_is = L["Your %s: %s."],
        must_more = L["It must be more than %s."],
        must_least = L["It must be at least %s."],
        must_less = L["It must be less than %s."],
        must_most = L["It must be at most %s."],
        must_be = L["It must be %s."],
        must_not = L["It must not be %s."],
        not_on = L["Not is on: it turns the answer around."],
        all_yes = L["All of its checks are true."],
        none_yes = L["None of its checks is true."],
        these_yes = L["These are true:"],
        these_no = L["These are false:"],
        these_unknown = L["These are not known:"],
        group = L["Group %d"],
        unknown_result = L["Unknown: %s"],
        text_error = L["the text has an error"],
        check_error = L["a check has an error"],
        no_value = L["no value right now"],
        seconds = L["sec"],
        is_first = L["It is the first in its group."],
        is_last = L["It is the last in its group."],
        is_outermost = L["It is in the outermost group."],
        no_group = L["There is no other group."],
        no_checks = L["There is no check yet."],
        yes = L["Yes"],
        no = L["No"],
        search = L["Search"],
        no_matches = L["No matches"],
        no_search = L["Nothing to search."],
        unknown = L["Not in the list: %s. Kept as written."],
        pick_first = L["Pick one first."],
        back = L["Back"],
        see_also = L["See also"],
        select = L["Select"],
        select_drag = L["Click to select. Drag to move."],
        not_kept = L["Not kept: %s"],
        move_to_list = L["Move to Action List"],
        new_list = L["New Action List…"],
        never_runs = L["never runs"],
        -- Edit Entry
        entry_type = L["Entry Type"],
        other_enemy = L["The entry may still be shown for another enemy, as a target swap."], -- its Target Condition's block
        action_result = L["Action Result"], -- the total line under the conditions, and under an entry's other two
        label_result = L["Label Result"],
        icon_result = L["Icon Result"],
        add_modifier = L["Add Modifier"],
        all = L["All"], -- every kind of modifier
        remove = L["Remove"],
        not_set = L["Not set"], -- in an empty box, and on the bar of a folded card with nothing in it
        icons = L["Icons"], -- the title of the search for one
        more = L["Click for more."], -- under a tooltip: a click opens the explanation
        remove_children = L["Remove. Also clears %s."], -- a modifier's own modifiers go with it
        -- Edit Priority
        entries = L["Entries"],
        entry_summary = L["Entry Summary"],
        add_entry = L["Add Entry Below"],
        duplicate_entry = L["Duplicate Entry"],
        delete_entry = L["Delete Entry"],
        enable_or_disable = L["Enable or Disable"],
        empty_list = L["(empty list)"],
        name_new_list = L["New Action List"],
        list_name = L["List Name"],
        text_line = L["Line %d"],
        create_and_move = L["Create and Move"],
        restart_sequence = L["Restart Sequence"],
        sequence = L["Sequence"],
        add_call = L["Add Call in %s"],
        remove_list = L["Remove Action List %s?"], -- its last entry goes, and others run it
        remove_action_list = L["Remove Action List"],
        root_list = L["The action lists default and precombat cannot be removed."],
        deleting_list = L["Removing this action list deletes its entries (%d)."],
        called_from = L["Called from %s."],
        deleting_last = L["Deleting its last entry removes this action list. Called from %s."],
        moving_last = L["Moving its last entry removes this action list. Called from %s."],
        call_instead = L["Call Instead"],
        change_calls = L["Change Calls"],
        delete_calls = L["Delete Calls"],
        deletes_lists = L["Delete Calls also removes: %s."], -- lists that held nothing else
        -- what the models' `notes` say; %s is the option's label, or the list
        note_comment = L["Accept removes the comment in %s."],
        note_comment_gone = L["The comment in %s is gone."],
        note_line_gone = L["The comment in line %d is gone."],
        no_ability = L["No ability"], -- an entry without one
        more_issues = L["and %d more"], -- after the first 50 issues
        note_empty_list = L["The action list %s has no entries, so the text leaves it out."],
        built_in = L["Built-in priority. Updates replace your changes; copy it to keep them."],
    }
end

-- The language pack and the info entries -------------------------------------------------------------------------------------

-- theme tokens (UI/Kit/Style.lua)
local COLORS = {
    namespace = "dim",
    object = "link",
    field = "gold",
    keyword = "gold",
    number = "good",
    string = "good",
    operator = "text",
    bracket = "dim",
    unknown = "advanced", -- a warning's colour, as Condition.Check calls it
}
local KEY = { namespace = "ns:", object = "obj:", field = "field:" }
local SPAN =
    { number = "number", string = "string", op = "operator", open = "bracket", close = "bracket", comma = "bracket" }

--- The kit's language pack for a condition: { tokenize( text ) -> spans { from, to, kind, key }, colors }. Each part of a
--- dotted name is its own span, its key the info topic (I.Info); one `names` does not know has the kind "unknown". A quoted
--- word has the topic of the name before it (a setting's choice: that setting).
function I.CodePack(contract, names)
    local Condition = contract.Condition
    local wrong = {} -- [a name] = its unknown stretches, read once: a box is coloured with each key typed
    local function unknown(word)
        local out = wrong[word]
        if not out then
            out = {}
            for _, issue in ipairs(Condition.Check(word, nil, names)) do
                if issue.code == "unknown_name" then
                    out[#out + 1] = issue
                end
            end
            wrong[word] = out
        end
        return out
    end
    local function tokenize(text)
        local spans, tokens = {}, Condition.Tokenize(text)
        local topic -- the last name's
        for i, t in ipairs(tokens) do
            local after = tokens[i + 1]
            if t.kind == "name" and after and after.kind == "open" then -- min( a, b )
                spans[#spans + 1] = { from = t.from, to = t.to, kind = "operator" }
            elseif t.kind == "name" then
                local word = text:sub(t.from, t.to)
                local bad = unknown(word)
                for _, part in ipairs(t.parts or { t }) do
                    local kind = part.role or "keyword"
                    for _, issue in ipairs(bad) do
                        if part.from - t.from + 1 >= issue.from and part.to - t.from + 1 <= issue.to then
                            kind = "unknown"
                        end
                    end
                    topic = (KEY[part.role] or "kw:") .. word
                    spans[#spans + 1] = { from = part.from, to = part.to, kind = kind, key = topic }
                end
            elseif SPAN[t.kind] then
                local key = t.op and "op:" .. t.op or t.kind == "string" and topic or nil
                spans[#spans + 1] = { from = t.from, to = t.to, kind = SPAN[t.kind], key = key }
            end
        end
        return spans
    end
    -- a whole entry as its line: the words before a "=" are its options, the first one is what it does
    local function line(text)
        local spans, first, option = tokenize(text), true, nil
        for _, s in ipairs(spans) do
            local before, after = text:sub(s.from - 1, s.from - 1), text:sub(s.to + 1, s.to + 1)
            if first or before == ":" and option ~= "target_if" then -- a sequence's next one, too
                s.kind, s.key = "object", nil
            elseif before == "," and after == "=" and s.kind ~= "operator" then
                option = text:sub(s.from, s.to)
                s.kind, s.key = "namespace", nil
            elseif
                s.kind == "unknown"
                and before == "="
                and option ~= "if"
                and (after == "," or after == ":" or after == "")
            then
                s.kind = "operator" -- a name or a word the option holds: its own field says when it is wrong
            end
            first = false
        end
        return spans
    end
    return { tokenize = tokenize, colors = COLORS, line = { tokenize = line, colors = COLORS } }
end

--- The info lookup: topic -> the kit's info entry, never nil: the contract's (Docs.Info: "ns:", "obj:", "field:", "kw:",
--- "op:", "key:", "type:"), an object's with how many entries use it, the target's health with how to write the limit of the
--- class's own ability, else that nobody describes it.
function I.Info(contract, names)
    local Condition = contract.Condition
    local gated
    for _, group in ipairs(names.groups("ability")) do
        for _, item in ipairs(group.items) do
            gated = gated or item.flags and item.flags.health_gate and item
        end
    end
    return function(topic)
        local entry = contract.Docs.Info(topic, names)
        if not entry then
            return { title = topic:gsub("^%l+:", "", 1), summary = L["No description for this name yet."] }
        end
        local field = gated and (topic:match("^field:target%.(.+)$") or topic:match("^kw:target%.(.+)$"))
        if field and Condition.NAMES.target.others[field] == "health" then
            -- pinned by target_if_spec.lua: the client's own answer makes it exactly that
            entry.details = format(
                L["For %s, write target.health.pct<=%d, not <%d: when it becomes usable, Hekili can read exactly %d."],
                gated.label,
                gated.flags.health_gate,
                gated.flags.health_gate,
                gated.flags.health_gate
            )
        end
        local word = topic:match("^obj:(.+)$")
        local tree = word and Condition.Parse(word)
        local name = tree and tree.root.items[1].name
        local item = name and names.get(Condition.NAMES[name.namespace].object, name.object)
        if item then
            entry.footer = item.used and format(L["Used in %d |4entry:entries;."], item.used) or L["Not used yet."]
        end
        return entry
    end
end

-- Values now -----------------------------------------------------------------------------------------------------------------

-- what a check makes of its name's value and a number; nil: nothing (the client's Lua raises on a division by zero)
local MAKES = {
    [">"] = function(a, b)
        return a > b
    end,
    [">="] = function(a, b)
        return a >= b
    end,
    ["<"] = function(a, b)
        return a < b
    end,
    ["<="] = function(a, b)
        return a <= b
    end,
    ["="] = function(a, b)
        return a == b
    end,
    ["!="] = function(a, b)
        return a ~= b
    end,
    ["+"] = function(a, b)
        return a + b
    end,
    ["-"] = function(a, b)
        return a - b
    end,
    ["*"] = function(a, b)
        return a * b
    end,
    ["/"] = function(a, b)
        return b ~= 0 and a / b or nil
    end,
    ["%"] = function(a, b)
        return b ~= 0 and a % b or nil
    end,
    ["<?"] = math.max,
    [">?"] = math.min,
}

-- How long the target lives and the fight goes on: while nobody knows, the engine says 3600 s, less a cast under way.
-- shortcut: more than 3500 s counts as nobody knows, a real estimate of that length too; read target.ttd_known and
-- fight_remains_known when Engine.Registry gives them (Options may not read the state, tools/check_engine_reads.sh).
local UNKNOWN = 3500
local TARGET_LIVES = { time_to_die = true, real_ttd = true, true_ttd = true }
local FIGHT_LASTS = { fight_remains = true, interpolated_fight_remains = true, time_to_die = true }

-- how to read `text` off an entry's evaluated names; false: not one name, alone or with a number behind it
local function reading(Condition, text)
    local tree = Condition.Parse(text)
    local check = tree and #tree.root.items == 1 and tree.root.items[1]
    if not check or check.kind ~= "check" or not check.key then
        return false
    end
    local space, field = check.name.namespace, check.name.field
    local number = check.op and tonumber(check.value)
    if check.op and not (number and MAKES[check.op]) then
        return false
    end
    return {
        key = (check.key:gsub("([%w_])%.(%d+)", "%1[%2]")), -- prev.1.x, as the compiler lists it
        current = check.key .. ".current", -- a resource alone, as the compiler writes it
        negated = tree.root.negated ~= check.negated,
        makes = check.op and MAKES[check.op],
        number = number,
        target = space == "target" and field ~= "exists",
        lasts = FIGHT_LASTS[check.key]
            or space == "target" and field and (TARGET_LIVES[field] or field:find("^time_to_pct_") ~= nil),
    }
end

--- The values of a saved entry's checks now: `pack`, `list`, `index` as Hekili.Engine.Evaluate takes them, `mod` the key
--- whose text is meant (nil: the conditions). Returns fn( texts ) -> { [text] = true, false or a number }: one table, used
--- again by the next call. A text has no value when the saved entry does not hold its name (an edit not accepted yet), when
--- it is no name alone, compared or calculated with a number, when the game hides the value, and in combat (reading resets the
--- engine's state); nor where the engine has only a stand-in: nothing of the target but `exists` without one, no time to die and
--- no rest of the fight while nobody knows it. A priority that is not the running one has none (its settings are not the ones
--- in use). While an update is paused the values stay the last ones. Each new text is read once; after that a call makes
--- nothing new here.
function I.Evaluate(pack, list, index, mod)
    local Condition = ns.Apl.Condition
    local plans, results, values = {}, {}, {}
    local aimed = false -- a target, when `results` were read
    return function(texts)
        for k in pairs(values) do
            values[k] = nil
        end
        local p = rawget(Hekili.DB.profile.packs, pack)
        local entry = p and p.lists[list] and p.lists[list][index]
        if not entry or pack ~= Hekili.Engine.Output.status.packName or Facade.InCombatLockdown() then
            return values
        end
        if Hekili.Engine.Evaluate(pack, list, index, mod, results) then
            local there = Facade.UnitExists("target")
            aimed = not Facade.issecretvalue(there) and there == true
        end
        -- A condition that failed in play (L2465: ConditionFault of Hekili.Scripts:GetScript( pack:list:index ), beside its
        -- Error) becomes an issue of this entry here, next to the values it explains.
        for _, text in ipairs(texts) do
            local plan = plans[text]
            if plan == nil then
                plan = reading(Condition, text)
                plans[text] = plan
            end
            if plan then
                local v = results[plan.key]
                if not Facade.issecretvalue(v) and v == nil then
                    v = results[plan.current]
                end
                if not Facade.issecretvalue(v) then -- secrecy first: no comparison with a hidden value
                    if plan.target and not aimed or plan.lasts and type(v) == "number" and v > UNKNOWN then
                        v = nil
                    end
                    if plan.makes then
                        if type(v) == "number" then
                            v = plan.makes(v, plan.number)
                        else
                            v = nil
                        end
                    end
                    if type(v) == "number" or type(v) == "boolean" then
                        if plan.negated then
                            v = v == false or v == 0
                        end
                        values[text] = v
                    end
                end
            end
        end
        return values
    end
end

-- Combat ---------------------------------------------------------------------------------------------------------------------

local open -- the dialogs watched: { [dialog] = true }; nil until the first

local function lock(fighting)
    for dlg in pairs(open) do
        if dlg.status ~= "open" then
            open[dlg] = nil
        else
            dlg:SetReadOnly(fighting, fighting and L["Read-only in combat."] or nil)
        end
    end
end

--- Keeps the open dialog `dlg` read-only while the player fights, from now until it closes. (The window under it closing is
--- the kit's own: it closes the dialog with "host_closed".)
function I.Watch(dlg)
    if dlg.readOnly then
        return -- its caller opened it so: the end of a fight must not turn it on
    end
    if not open then
        open = {}
        ns.RegisterEvent("PLAYER_REGEN_DISABLED", function()
            lock(true)
        end)
        ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
            lock(false)
        end)
    end
    open[dlg] = true
    if Facade.InCombatLockdown() then
        dlg:SetReadOnly(true, L["Read-only in combat."])
    end
end
