local _, ns = ...
-- UI/Kit/SearchDialog.lua (APL editor plan, lane K3): picks one thing from a long list. The kit's Dialog with a search box,
-- chips beside it, and the kit's List: rows under their groups, flat rows, or a grid of icons. The caller's data goes in as
-- items in the one shape a list row has (List.lua: their names in `text`, tokens in them) and one answer comes out; it is
-- read, never written to. For the mouse: Up, Down and Enter work only while the box has the player's keys, and the
-- box never takes them by itself (owner 2026-12-21: the player can always move). No word of its own (`words`).

local K = ns.UIKit
local AceGUI = LibStub("AceGUI-3.0")
local C_Timer = C_Timer
local ipairs, max = ipairs, math.max

local WIDTH, HEIGHT = 560, 520 -- one size everywhere (design 8.1)
local LIST_MIN = 96 -- the list never gets lower than this

K.SearchDialog = {}

--- The caller's data as groups: getGroups(), or one group of getItems() or items. `found`: what a search of the
--- caller's gave, in their place.
function K.SearchDialog.Groups(o, found)
    if o.getGroups then
        return found or o.getGroups()
    end
    return { { items = found or o.getItems and o.getItems() or o.items or {} } }
end

--- The caller's data as the kit's groups, sorted, and { [item] = its plain name, folded } for a search. `o`: items or
--- getItems() (flat, `sort`), or getGroups() (`groupSort`, then `itemSort`), a sort as K.SortGroups takes it; filter =
--- function(item). `found` as Groups takes it. `waiter`: its OnTokenData runs when a name the client lacked is there.
function K.SearchDialog.Data(o, waiter, found)
    local groups, names = {}, {}
    for i, g in ipairs(K.SearchDialog.Groups(o, found)) do
        local items = {}
        for _, item in ipairs(g.items) do
            if not o.filter or o.filter(item) then
                items[#items + 1] = item
                names[item] = K.Fold((K.ResolvePlain(item.text, waiter)))
            end
        end
        groups[i] = { label = g.label, sub = g.sub, items = items }
    end
    return K.SortGroups(groups, { groupSort = o.groupSort, itemSort = o.itemSort or o.sort, names = names }), names
end

local function add(box, typeName)
    local w = AceGUI:Create(typeName)
    box:AddChild(w)
    return w
end

--- Opens the search over `o.parent` (K.Dialog's rules) and returns its dialog. `o`: title, placeholder; the data (Data's
--- keys); selected, the key picked at first; search = function(query), the caller's own search (items or groups, as its
--- data; else the names are searched); chips = { { key, text, match = function(item) (nil: every item) } }, the first
--- one on; itemTip = function(item) -> a tooltip or info entry, for an item without a `tip`; layout "list", or "grid" with a
--- `cellSize`; words = { accept, cancel, none (no row left), pick (why Accept is off) };
--- onAccept({ key, item }), item a copy, or onCancel(how), once. Two items of one key raise ("error").
--- On the dialog: `query`, `selected` (the picked row's key; a search that hides the row drops it), GetResult(), and
--- GetItem(key), a copy of an item on show.
function K.SearchDialog.Open(o)
    local words, waiter = o.words or {}, {}
    local dialog, list, line, groups, names, room
    local chip, high = o.chips and o.chips[1], LIST_MIN

    local function fit() -- the list has what the dialog's fixed height leaves it
        local free = room and max(LIST_MIN, room - (dialog.high[dialog.body] - high)) or high
        if free ~= high then
            high = free
            list:SetFixedHeight(high)
        end
    end

    local function told() -- the pick or the rows changed
        local key = list.selected
        dialog.selected = key
        dialog:SetButton("accept", { disabled = key == nil, reason = words.pick })
        if line then
            local item = key ~= nil and list:GetRow(key)
            line:SetText(item and item.text or " ") -- a space: it keeps its height
            fit() -- a long name may need two lines
        end
    end

    local function rows()
        local query = dialog.query
        if query ~= "" and o.search then
            local found, theirs = K.SearchDialog.Data(o, waiter, o.search(query))
            return K.GroupRows(found, { names = theirs, chip = chip })
        end
        return K.GroupRows(groups, { query = query, names = names, chip = chip })
    end

    local function refresh(top) -- top: another search, its first match shows
        list:SetRows(rows(), top)
        told()
    end

    function waiter.OnTokenData()
        if not waiter.waits then -- names come one by one: once a frame is enough
            waiter.waits = true
            C_Timer.After(0, function()
                waiter.waits = nil
                if dialog.status == "open" then
                    groups, names = K.SearchDialog.Data(o, waiter)
                    refresh()
                end
            end)
        end
    end

    local function build(body, dlg)
        dialog, dlg.query = dlg, ""
        groups, names = K.SearchDialog.Data(o, waiter)
        body:SetStyle({ gap = "m" })
        local bar = add(body, "HekiliKitRow")
        local box = add(bar, "HekiliKitInput")
        box:SetStyle({ grow = 1 })
        box:SetOptions({
            search = true,
            placeholder = o.placeholder,
            onChange = function(text)
                dlg.query = text
                refresh(true)
            end,
        })
        box:SetCallback("OnArrowPressed", function(_, _, key)
            if key == "UP" or key == "DOWN" then
                list:Step(key == "DOWN" and 1 or -1)
            end
        end)
        box:SetCallback("OnEnterPressed", function()
            dlg:Press("accept")
        end)
        if chip then
            local chips = add(bar, "HekiliSegmented")
            chips:SetList(o.chips)
            chips:SetValue(chip.key)
            chips:SetCallback("OnValueChanged", function(_, _, key)
                for _, c in ipairs(o.chips) do
                    chip = c.key == key and c or chip
                end
                refresh(true)
            end)
        end
        list = add(body, "HekiliKitList")
        list:SetOptions({
            rows = rows(),
            selected = o.selected,
            empty = words.none,
            height = high, -- until the dialog knows what is left
            layout = o.layout,
            cellSize = o.cellSize,
            tip = o.itemTip,
            onSelect = told,
            onActivate = function()
                dlg:Press("accept")
            end,
        })
        if o.layout == "grid" then -- the squares show no names
            line = add(body, "HekiliKitText")
        end
        told()
    end

    return K.Dialog.Open({
        title = o.title,
        parent = o.parent,
        width = WIDTH,
        height = HEIGHT,
        build = build,
        onRoom = function(height)
            room = height
            fit()
        end,
        buttons = {
            { key = "accept", text = words.accept, accept = true },
            { key = "cancel", text = words.cancel },
        },
        result = function()
            local key = list.selected
            return key ~= nil and { key = key, item = list:GetRow(key) } or nil
        end,
        getItem = function(key)
            return list:GetRow(key)
        end,
        onAccept = function(pick)
            K.Unwait(waiter)
            if o.onAccept then
                o.onAccept(pick)
            end
        end,
        onCancel = function(how)
            K.Unwait(waiter)
            if o.onCancel then
                o.onCancel(how)
            end
        end,
    })
end
