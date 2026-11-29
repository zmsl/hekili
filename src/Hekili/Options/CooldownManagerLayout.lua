-- Options/CooldownManagerLayout.lua (lane CDM-2 / C5, owner L1631-L1634): the managed Cooldown Manager layout. With the
-- player's consent (the Cooldown Manager panel's button, Options.lua), Hekili adds ONE layout of its own, named
-- "Hekili", to the Cooldown Manager's store: a copy of the active layout with each wanted aura's entry on a Tracked
-- Bar. It is written raw with C_CooldownViewer.SetLayoutData and takes effect after the player
-- reloads (the panel calls ReloadUI from its own click). After the reload the layout is checked; while it holds, the
-- four viewers sit at alpha 0 (their data keeps flowing; proven in game, L1608). Restore puts the player's layouts
-- back: byte-exact when nothing else changed, else only our layout is removed.
-- Ported from the library's reviewed Managed.lua (forever 9d03be787, removed in a1c5a45b9): every data-safety rule
-- of its two review rounds is kept; the library's sources, catalogue and item pool come from the caller's ctx.
--
-- Never called: the client's settings provider, layout manager or serializer (they taint, L1590). The store format,
-- proven in game (L1596): "1|" .. base64(deflate(cbor(t))); t[1] the save version, t[2] the active layout id per tag
-- (class ID * 10 + spec), t[3][tag][id] a layout ({ [1] order, [2] { [category] = { cooldownID, ... } }, ... }),
-- t[4][id] its name; at most 5 layouts; a new id is the largest + 1.
--
-- Frame-free: no frame, no text, no event. The caller hands its per-character saved table (`st`, HekiliCDMLayout; its
-- fields are this file's: orig, tag, id, name, lay, bars, pending, state, bad, keep, gone; prev only cleared: older saves) and a ctx: want (one list
-- of cooldownIDs per wanted aura), catOf (cooldownID -> default category), items (cooldownID -> true: an item in a
-- viewer), hide (false: never hide the viewers), elapsed (seconds out of combat since the caller's last check tick).
--
-- Our layout is recognised by its id and our name, never by the id alone: the client gives a new layout the largest
-- id + 1, so a layout the player makes after deleting ours takes our id. The player may edit ours (owner 2026-11-28,
-- L2039: reorder, add entries, move bars): it stays ours and managed while every wanted aura it had on a Tracked Bar
-- (lay: the last content read with none missing) still is; one taken off or hidden is drift "missing". Once a read
-- finds ours gone or renamed (gone), a layout under our id and name is never taken for ours until the next Manage.

local _, ns = ...
local F = ns.Facade

local M = {}
ns.CdmLayout = M

local NAME = "Hekili" -- the layout's name in the Cooldown Settings (the canvas's)
local VIEWERS =
    { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer" }
local MAXL = 5 -- layouts in the store, every tag together
local CHECK = 20 -- seconds out of combat after the reload for the check to pass

-- This load's state (a reload starts it over): mode, why, pending (a write of this load needs a reload: "manage" or
-- "restore"), atLoad (the store as the client loaded it), alpha (each viewer's alpha to give back), lastS/lastT (the
-- last store string read and its decode), spent (the check's seconds), read (managed answered this load), checking,
-- seen (a read found ours this load), missing (drift "missing": the cooldownIDs).
local S = { mode = "player" }
M.S = S -- the tests' view

-- Tables -----------------------------------------------------------------------------------------------------------

local function copy(t)
    if type(t) ~= "table" then
        return t
    end
    local c = {}
    for k, v in pairs(t) do
        c[k] = copy(v)
    end
    return c
end

local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then
        return a == b
    end
    for k, v in pairs(a) do
        if not same(v, b[k]) then
            return false
        end
    end
    for k in pairs(b) do
        if a[k] == nil then
            return false
        end
    end
    return true
end

local function secret(v)
    return F.issecretvalue(v)
end

-- The store -------------------------------------------------------------------------------------------------------

local function api()
    local CV, EU, C = F.C_CooldownViewer, C_EncodingUtil, Enum
    return CV
        and CV.GetLayoutData
        and CV.SetLayoutData
        and EU
        and EU.SerializeCBOR
        and EU.DeserializeCBOR
        and EU.CompressString
        and EU.DecompressString
        and EU.EncodeBase64
        and EU.DecodeBase64
        and C
        and C.CompressionMethod
        and C.CooldownViewerCategory
        and C.CooldownViewerCategory.TrackedBar
        and true
end

-- The store string as the client has it, or nil (missing, secret or failed).
local function fetch()
    local ok, s = pcall(F.C_CooldownViewer.GetLayoutData)
    if ok and not secret(s) and type(s) == "string" then
        return s
    end
end

local function inflate(s)
    local EU = C_EncodingUtil
    local raw = EU.DecodeBase64(s)
    return raw and EU.DeserializeCBOR(EU.DecompressString(raw, Enum.CompressionMethod.Deflate))
end

-- The layouts table of a store string ("" is no layout saved yet), or nil when it is not one.
local function decode(s)
    if s == "" then
        return { 5, {}, {}, {} }
    end
    local d = type(s) == "string" and s:find("|", 1, true)
    if not d or tonumber(s:sub(1, d - 1)) ~= 1 then
        return nil
    end
    local ok, t = pcall(inflate, s:sub(d + 1))
    if ok and type(t) == "table" and t[1] == 5 then -- another save version may mean other things: never rewritten
        return t
    end
end

local function encode(t)
    local EU = C_EncodingUtil
    return "1|" .. EU.EncodeBase64(EU.CompressString(EU.SerializeCBOR(t), Enum.CompressionMethod.Deflate))
end

-- The player's tag: class ID * 10 + spec (Forever: spec 1, one tag per character), or nil.
local function tagOf()
    local ok, _, _, classID = pcall(F.UnitClass, "player")
    local si = F.C_SpecializationInfo
    local okS, spec = pcall(si and si.GetSpecialization)
    if ok and okS and not secret(classID) and not secret(spec) then
        if type(classID) == "number" and type(spec) == "number" then
            return classID * 10 + spec
        end
    end
end

-- The Cooldown Manager switched off: the game option (cooldownViewerEnabled, L1584) or not offered to this player.
local function off()
    local ok, v = pcall(F.GetCVar, "cooldownViewerEnabled")
    if ok and not secret(v) and v == "0" then
        return true
    end
    local CV = F.C_CooldownViewer
    local okA, avail = pcall(CV and CV.IsCooldownViewerAvailable)
    return okA and not secret(avail) and avail == false
end

-- Layouts in the store (every tag) and the largest id.
local function count(t)
    local n, top = 0, 0
    for _, ls in pairs(t[3] or {}) do
        for id in pairs(ls) do
            n = n + 1
            if type(id) == "number" and id > top then
                top = id
            end
        end
    end
    return n, top
end

-- shortcut: an entry that defaults to Tracked Bar and is hidden by default would read as placed; none exists in the nine-class export of 2026-11-12, upgrade (carry info.flags in ctx) if one appears.
-- The category a layout gives a cooldownID: its override in the layout, else the default (from the catalogue).
local function placed(lay, cd, catOf)
    for cat, list in pairs(lay and lay[2] or {}) do
        for i = 1, #list do
            if list[i] == cd then
                return cat
            end
        end
    end
    return catOf[cd]
end

-- An aura entry by its default category (a Tracked Buff or a Tracked Bar). Every wanted one is placed on a Tracked Bar:
-- a hidden-by-default buff has no item until a layout places it, and bar stacks are the proven read.
local function isAuraEntry(cat)
    local C = Enum.CooldownViewerCategory
    return cat == C.TrackedBar or cat == C.TrackedBuff
end

-- For every wanted aura, its entry that is (bars) or must become (moves) placed on a Tracked Bar in layout lay: aura
-- entries only, by their default category a Tracked Buff or Bar (never an Essential, Utility or other category's entry: the spell's
-- cooldown, or a group or equipment entry the library never moved). Returns how many must move.
local function want(lay, ctx, moves, bars)
    local catOf, seen, n = ctx.catOf or {}, {}, 0
    for k = 1, #(ctx.want or {}) do
        local l = ctx.want[k]
        local pick, has
        for j = 1, #l do
            local cd = l[j]
            if isAuraEntry(catOf[cd]) then
                if placed(lay, cd, catOf) == Enum.CooldownViewerCategory.TrackedBar then
                    has = cd
                    break
                end
                pick = pick or cd
            end
        end
        local cd = has or pick
        if cd and not seen[cd] then
            seen[cd] = true
            if bars then
                bars[#bars + 1] = cd
            end
            if not has then
                n = n + 1
                if moves then
                    moves[#moves + 1] = cd
                end
            end
        end
    end
    return n
end

-- Writes new raw; true when it reads back equal. The store as the client loaded it is noted before the first write of
-- the session: a write that brings it back needs no reload (an undo before the reload). The leftover of our own failed
-- write (st.bad) is never taken for what the client loaded.
local function write(st, new, what)
    if not S.pending and not st.bad then
        S.atLoad = fetch()
    end
    local ok = pcall(F.C_CooldownViewer.SetLayoutData, new)
    if not ok or fetch() ~= new then
        return false
    end
    st.bad, st.keep = nil, nil
    if new == S.atLoad then
        S.pending, st.pending = nil, nil
    else
        S.pending = what
        st.pending = what == "manage" and "manage" or nil
    end
    return true
end

local function forget(st)
    st.orig, st.tag, st.id, st.name, st.lay, st.bars = nil, nil, nil, nil, nil, nil
    st.prev, st.pending, st.state, st.bad, st.keep, st.gone = nil, nil, nil, nil, nil, nil
end

-- Our layout in t, or nil: the id we wrote, under our name, whatever the player edited in it, unless a read saw it gone
-- (st.gone). A layout the player made that took our id after that is theirs: never hidden, rewritten or removed.
local function mine(t, st)
    local lay = st.id and not st.gone and t[3] and t[3][st.tag] and t[3][st.tag][st.id]
    if lay and t[4] and t[4][st.id] == st.name then
        return lay
    end
end

-- The entry of one wanted aura (its list of cooldownIDs) that layout lay places on a Tracked Bar, or nil.
local function onBar(lay, l, catOf)
    for j = 1, #l do
        local cd = l[j]
        if isAuraEntry(catOf[cd]) and placed(lay, cd, catOf) == Enum.CooldownViewerCategory.TrackedBar then
            return cd
        end
    end
end

-- A manage that needs no reload (the store is what this load read) and is not managed yet: check it in this load.
local function rearm(st)
    if not S.pending and st.state ~= "managed" then
        st.pending, st.state, S.spent = "manage", nil, nil
    end
end

-- The viewers ---------------------------------------------------------------------------------------------------------

-- Alpha 0 on the four viewers (each one's alpha read first and given back after); never Hide (that stops the data).
-- Read again at every pass: a viewer not at 0 (Edit Mode applied the player's opacity again) has its new alpha noted
-- and goes back to 0.
local function hide(on)
    if on then
        local saved = S.alpha or {}
        S.alpha = saved
        for i = 1, #VIEWERS do
            local name = VIEWERS[i]
            local v = _G[name]
            if type(v) == "table" and v.GetAlpha and v.SetAlpha then
                local ok, a = pcall(v.GetAlpha, v)
                if not ok or secret(a) or type(a) ~= "number" then
                    a = nil
                end
                if (a ~= nil and a ~= 0) or saved[name] == nil then
                    saved[name] = a or saved[name] or 1
                    pcall(v.SetAlpha, v, 0)
                end
            end
        end
    elseif S.alpha then
        for name, a in pairs(S.alpha) do
            local v = _G[name]
            if v then
                pcall(v.SetAlpha, v, a)
            end
        end
        S.alpha = nil
    end
end

-- Hidden only while managed (the check passed this load) and the caller allows it; an update written over a managed
-- layout keeps it hidden until the reload (the loaded layout is still ours).
local function set(mode, why, ctx)
    S.mode, S.why = mode, why
    local on = not (ctx and ctx.hide == false)
    if mode == "pending" then
        on = on and S.pending == "manage" and S.alpha ~= nil
    else
        on = on and mode == "managed"
    end
    hide(on)
    return mode, why
end

-- The learned cooldownIDs (a check counts only those: the client builds no item for an entry not learned).
local function learned()
    local out = {}
    local CV = F.C_CooldownViewer
    for cat = 0, 8 do
        local ok, list = pcall(CV.GetCooldownViewerCategorySet, cat, false)
        if ok and not secret(list) and type(list) == "table" then
            for n = 1, #list do
                if not secret(list[n]) and list[n] ~= nil then
                    out[list[n]] = true
                end
            end
        end
    end
    return out
end

-- After the reload: our layout is the active one and every learned entry of ours has an item. Returns the layout it
-- passed on (the update's content, or the one before it when the client wrote that back), else false.
local function check(st, ctx)
    local t = decode(fetch())
    local found = t and mine(t, st)
    if not (found and t[2] and t[2][st.tag] == st.id) then
        return false
    end
    local known, items = learned(), ctx.items or {}
    for i = 1, #(st.bars or {}) do
        local cd = st.bars[i]
        if known[cd] and not items[cd] then
            return false
        end
    end
    return found
end

-- Managed or drift, from the store (decoded only when its string changed) and whether the Cooldown Manager is on.
local function drift(st, ctx)
    if off() then
        return "drift", "cdm-off"
    end
    local s = fetch()
    if s ~= S.lastS then
        S.lastS, S.lastT = s, s and decode(s)
    end
    local t = S.lastT
    if not t then
        return S.mode, S.why -- unreadable now: the last answer stands
    end
    local ours = mine(t, st)
    if not ours then
        -- Seen in this load, then gone: a layout the player makes under our id and name from now on is theirs. Not at a
        -- load's first read (an empty store for a moment would latch for good).
        st.gone = st.gone or S.seen or nil
        return "drift", "deleted"
    end
    S.seen = true
    if not (t[2] and t[2][st.tag] == st.id) then
        return "drift", "switched"
    end
    -- A wanted aura ours had on a Tracked Bar (st.lay) and no longer has: the player took it off or hid it. Hekili
    -- steps back and names it; a wanted aura never placed yet is an update.
    local catOf, miss = ctx.catOf or {}, {}
    for k = 1, #(ctx.want or {}) do
        local l = ctx.want[k]
        local was = not onBar(ours, l, catOf) and onBar(st.lay, l, catOf)
        if was then
            miss[#miss + 1] = was
        end
    end
    S.missing = miss
    if #miss > 0 then
        return "drift", "missing"
    end
    -- The player's edits are the baseline from now on, once every Tracked Bar entry of the old one still is (a read
    -- with fewer wanted auras must not forget one taken off).
    local BAR, kept = Enum.CooldownViewerCategory.TrackedBar, true
    for _, cd in ipairs(st.lay and st.lay[2] and st.lay[2][BAR] or {}) do
        kept = kept and placed(ours, cd, catOf) == BAR
    end
    if kept and not same(ours, st.lay) then
        st.lay = copy(ours)
    end
    if want(ours, ctx) > 0 then
        return "managed", "update"
    end
    return "managed"
end

--- The mode from the store and this load's writes: "player" | "managed" | "drift" | "pending", and its reason
--- (managed: nil or "update"; drift: "switched", "deleted", "missing" (M.Missing), "cdm-off"; pending: "reload" or "checking"; player: nil,
--- "check-failed" or "restore-failed"). Out of combat only for anything that reads the store; in combat the last answer
--- of this load stands, and what has none yet reads pending, checking until the end of combat. An empty store returns
--- at once: nothing read, nothing written, no alpha.
function M.Update(st, ctx)
    ctx = ctx or {}
    if type(st) ~= "table" or next(st) == nil then
        S.checking = nil
        if S.mode == "player" and not S.why then
            return "player"
        end
        return set("player", nil, ctx)
    end
    if S.pending then
        return set("pending", "reload", ctx)
    end
    local fight = F.InCombatLockdown()
    if S.checking and not fight and type(ctx.elapsed) == "number" and ctx.elapsed > 0 then
        S.spent = (S.spent or 0) + ctx.elapsed -- the check's window pauses in combat
    end
    S.checking = nil
    if fight then
        if st.pending == "manage" or st.state == "restoring" or (st.state == "managed" and not S.read) then
            S.checking = true
            return set("pending", "checking", ctx)
        elseif st.state == "managed" then
            return S.mode, S.why
        end
    elseif st.state == "restoring" then -- a restore before this load: forgotten once our layout is gone
        local t = decode(fetch())
        if t then
            local ls = t[3] and t[3][st.tag]
            if st.id and ls and ls[st.id] and t[4] and t[4][st.id] == st.name then
                st.state = "unrestored" -- ours came back (the client wrote its layouts over the restore): retry
            else
                forget(st)
            end
        end
    elseif st.pending == "manage" then -- written by an earlier load, or by this one when no reload was needed: the check
        local found = check(st, ctx)
        if found then -- what the client kept is ours from now on (an update it undid is still owed: update)
            st.lay, st.pending, st.state = copy(found), nil, "managed"
        elseif (S.spent or 0) < CHECK then
            S.checking = true
            return set("pending", "checking", ctx)
        else
            st.pending, st.state = nil, "failed"
        end
    end
    if st.state == "managed" then
        S.read = true
        local mode, why = drift(st, ctx)
        return set(mode, why, ctx)
    end
    local why = st.state == "failed" and "check-failed" or st.state == "unrestored" and "restore-failed" or nil
    return set("player", why, ctx)
end

-- The calls --------------------------------------------------------------------------------------------------------

--- Builds and writes Hekili's layout (a new one, or ours again: an update or a re-activation after drift) with every
--- wanted aura's entry on a Tracked Bar. true (a reload is pending unless nothing changed) | nil, code: store-invalid, cdm-combat,
--- cdm-api, cdm-off, cdm-unreadable, cdm-nothing (no wanted aura the game offers), cdm-slots-full, cdm-write-failed.
function M.Manage(store, ctx)
    if type(store) ~= "table" then
        return nil, "store-invalid"
    end
    ctx = ctx or {}
    if F.InCombatLockdown() then
        return nil, "cdm-combat"
    end
    if not api() then
        return nil, "cdm-api"
    end
    if off() then
        return nil, "cdm-off"
    end
    local s = fetch()
    local t = s and decode(s)
    local tag = tagOf()
    if not (t and tag) then
        return nil, "cdm-unreadable"
    end
    local ls = t[3] and t[3][tag]
    local ours = store.tag == tag and mine(t, store) or nil
    local id, base = store.id, ours
    if not ours then
        local act = t[2] and t[2][tag]
        base = act and act ~= 0 and ls and ls[act] or nil
    end
    local lay = copy(base) or {}
    local moves, bars = {}, {}
    want(lay, ctx, moves, bars)
    if #bars == 0 then
        return nil, "cdm-nothing"
    end
    if not ours then
        local n, top = count(t)
        if n >= MAXL then
            return nil, "cdm-slots-full"
        end
        id = top + 1
    end
    local out = copy(t)
    out[2], out[3], out[4] = out[2] or {}, out[3] or {}, out[4] or {}
    local cats = lay[2] or {}
    local BAR = Enum.CooldownViewerCategory.TrackedBar
    for m = 1, #moves do
        for cat, list in pairs(cats) do
            for i = #list, 1, -1 do
                if list[i] == moves[m] then
                    table.remove(list, i)
                end
            end
            if #list == 0 then
                cats[cat] = nil
            end
        end
        cats[BAR] = cats[BAR] or {}
        local l = cats[BAR]
        l[#l + 1] = moves[m]
    end
    lay[2] = cats
    out[3][tag] = out[3][tag] or {}
    out[3][tag][id], out[4][id], out[2][tag] = lay, NAME, id
    if same(out, t) then -- ours, active, every aura on a Tracked Bar already
        store.bars = bars
        rearm(store)
        M.Update(store, ctx)
        return true
    end
    local ok, new = pcall(encode, out)
    if not (ok and type(new) == "string" and same(decode(new), out)) then
        return nil, "cdm-api"
    end
    if not ours then -- none of ours in the store: a new start, the store as it is now is the original
        store.orig, store.tag = s, tag -- saved before the write
    end
    if not write(store, new, "manage") then
        pcall(F.C_CooldownViewer.SetLayoutData, s)
        local now = fetch()
        if now ~= s then
            store.bad, store.keep = now, s -- what our failed write left, and the readable store before it
        elseif not ours then
            forget(store) -- put back: nothing to restore
        end
        return nil, "cdm-write-failed"
    end
    store.id, store.name, store.lay, store.bars, store.state, store.gone = id, NAME, lay, bars, nil, nil
    rearm(store)
    M.Update(store, ctx)
    return true
end

--- Removes Hekili's layout. Nothing else changed since: the saved original is written back byte for byte. The player
--- changed something (another layout edited, added or deleted): only our layout goes and the layout active before it
--- comes back (when the player switched away from ours, their choice stays). Before the reload of a manage this is an
--- undo (no reload). Layouts it cannot read or decode are never written over (cdm-unreadable), except the leftover of
--- our own failed write. The saved original stays until the next load shows the restore took.
--- true | nil, code: store-invalid, cdm-not-managed, cdm-combat, cdm-api, cdm-unreadable, cdm-write-failed.
function M.Restore(store, ctx)
    if type(store) ~= "table" then
        return nil, "store-invalid"
    end
    if store.orig == nil then
        return nil, "cdm-not-managed"
    end
    if F.InCombatLockdown() then
        return nil, "cdm-combat"
    end
    if not api() then
        return nil, "cdm-api"
    end
    local s = fetch()
    local o = decode(store.orig)
    if s == nil or not o then
        return nil, "cdm-unreadable"
    end
    local t = decode(s)
    if not t and s ~= store.bad then
        return nil, "cdm-unreadable"
    end
    local kept = not t and store.keep and decode(store.keep) -- over our failed write's leftover: what was there before
    local out = copy(t or kept or o) -- else the saved original goes back raw
    local tag, id = store.tag, store.id
    if mine(out, store) then
        local ls = out[3][tag]
        ls[id] = nil
        if next(ls) == nil then
            out[3][tag] = nil
        end
        out[4][id] = nil
        if out[2] and out[2][tag] == id then
            local a = o[2] and o[2][tag]
            if a and a ~= 0 and not (out[3][tag] and out[3][tag][a]) then
                a = nil -- the layout active before is gone: the default
            end
            out[2][tag] = a
        end
    end
    local new
    if (not t and not kept) or same(out, o) then
        new = store.orig
    elseif kept or not same(out, t) then
        local ok, enc = pcall(encode, out)
        if not (ok and type(enc) == "string" and same(decode(enc), out)) then
            return nil, "cdm-api"
        end
        new = enc
    end
    if new == s then
        new = nil -- equal bytes: no write
    end
    if new then
        if not write(store, new, "restore") then
            pcall(F.C_CooldownViewer.SetLayoutData, s)
            local now = fetch()
            if now ~= s then
                store.bad = now
                if t then
                    store.keep = s -- the player's edits: the next Restore starts from them, not the original
                end
            end
            return nil, "cdm-write-failed"
        end
    elseif S.pending == "manage" then
        S.pending = nil -- the manage this load wrote is gone already: nothing waits for a reload
    end
    if S.pending == "restore" then
        store.state, store.pending, store.bars = "restoring", nil, nil -- checked at the next load
    else
        forget(store)
    end
    M.Update(store, ctx)
    return true
end

--- pending, what: a write of this load needs a reload ("manage" or "restore").
function M.Pending()
    return S.pending ~= nil, S.pending
end

--- The cooldownIDs of drift "missing": each wanted aura's entry that ours had on a Tracked Bar and no longer has.
function M.Missing()
    return S.missing or {}
end

--- The last mode and reason Update answered.
function M.Mode()
    return S.mode, S.why
end

--- True while the post-reload check waits: the caller calls Update again (once a second, elapsed = 1 out of combat).
function M.Checking()
    return S.checking == true
end

--- Whether the store holds anything of ours (a managed layout, a pending write, a restore to verify).
function M.Holds(st)
    return type(st) == "table" and next(st) ~= nil
end
