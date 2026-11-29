-- Engine/Schema/Trees.lua
-- Talent-tree arithmetic and spec identity on Forever (per-spec plan, docs/superpowers/plans/2026-10-19-forever-specs.md).
-- The client reports one pseudo-spec per class, so a class pack registers one kit and a spec per tree (Hekili:NewClass,
-- Spec.lua) with ids of our own. Here: those ids, points per tree, the dominant tree, a kit's first supported spec,
-- share keys and the one-time legacy migration. Which spec is active is Selectors.lua's. Pure functions over a kit and
-- the settings tables; Spec.lua, Selectors.lua, Registry and Options call them.

local _, ns = ...

local ID_BASE = 100000 -- above every retail spec id and Forever's pseudo-specs (1483-1491)

--- The id of slot `slot` (0: the kit; 1..n: its specs in NewClass order) of the class with client class id `classID`.
function ns.TreeSpecID(classID, slot)
    return ID_BASE + classID * 10 + slot
end

local points = { 0, 0, 0 }

--- Points spent per talent tree: `talents` is a kit's RegisterTalents table ({ tree, spell, max rank } per key),
--- `rankOf(entry)` an entry's rank. Fills and returns one reused table { [1..3] }; tree 0 (unknown) counts nowhere.
function ns.TreePoints(talents, rankOf)
    points[1], points[2], points[3] = 0, 0, 0
    for _, t in pairs(talents) do
        local tree = t[1]
        if tree == 1 or tree == 2 or tree == 3 then
            points[tree] = points[tree] + (rankOf(t) or 0)
        end
    end
    return points
end

--- The tree holding the most points: nil when no tree has any or the most is shared (a tie).
function ns.DominantTree(p)
    local best, at, ties = 0, nil, 0
    for tree = 1, 3 do
        local v = p[tree]
        if v > best then
            best, at, ties = v, tree, 1
        elseif v == best and v > 0 then
            ties = ties + 1
        end
    end
    if ties == 1 then
        return at
    end
    return nil
end

--- A kit's first spec with priorities (its first spec when every one is unsupported).
function ns.FirstSupportedSpec(kit)
    for _, s in ipairs(kit.trees) do
        if not s.unsupported then
            return s
        end
    end
    return kit.trees[1]
end
local firstSupported = ns.FirstSupportedSpec

--- A spec's key in export strings, "<CLASS TOKEN>:<spec key>" ("WARRIOR:arms"); nil for a kit or a spec outside one.
function ns.SpecShareKey(spec)
    local kit = spec and rawget(spec, "kit")
    if kit then
        return kit.token .. ":" .. spec.key
    end
    return nil
end

--- A pack payload's `spec` as this session's spec id: a share key through `byShare` (another class's: kept as the
--- string, resolved when that class logs in); the class's legacy pseudo-spec id (`legacyID`) as the active spec
--- (`active`, a spec of `kit`), or the kit's first supported spec when the active one is unsupported (MigrateTrees's
--- rule); anything else as is.
function ns.SpecFromShare(v, byShare, legacyID, kit, active)
    if type(v) == "string" then
        return byShare[v] or v
    end
    if v ~= nil and v == legacyID and kit then
        local s = active and not active.unsupported and active or firstSupported(kit)
        return s.id
    end
    return v
end

--- Rebinds every pack whose `spec` is a share key this class registered (an import made on another character).
function ns.ResolvePackSpecs(packs, byShare)
    for _, p in pairs(packs) do
        if type(p) == "table" and type(p.spec) == "string" and byShare[p.spec] then
            p.spec = byShare[p.spec]
        end
    end
end

-- Merges `src` into `dst` key by key (not table by table), so the profile's defaults in `dst` survive; skips `skip`.
local function merge(dst, src, skip)
    for k, v in pairs(src) do
        if k ~= skip then
            if type(v) == "table" then
                local d = dst[k]
                if type(d) ~= "table" then
                    d = {}
                    dst[k] = d
                end
                merge(d, v)
            else
                dst[k] = v
            end
        end
    end
end

--- Once per class (`done[kit.token]`), the legacy pseudo-spec profile `specs[legacyID]` (the client's id; kept for one
--- release) is merged into every supported spec of `kit`: each field (settings, thresholds, toggles, ability and item
--- options) but `package`, value by value over the spec's defaults; each spec's package becomes its default priority
--- (`options.package`); the legacy choice, when it was a custom priority (not built in), stays the choice of `active`
--- (the spec this login picked; the first supported spec when that one is unsupported), and every custom priority
--- bound to the legacy id is rebound to the same spec. Returns true when it ran.
function ns.MigrateTrees(specs, packs, done, kit, legacyID, active)
    if done[kit.token] then
        return false
    end
    done[kit.token] = true
    local old = legacyID and rawget(specs, legacyID)
    if type(old) ~= "table" then
        return true
    end
    for _, s in ipairs(kit.trees) do
        if not s.unsupported then
            local dst = specs[s.id]
            if not dst then
                dst = {}
                specs[s.id] = dst
            end
            merge(dst, old, "package")
            dst.package = s.options.package
            dst.settingsStore = nil -- the merged values go through the settings store's migration (Spec/Packs.lua)
        end
    end
    -- An unsupported (healing) spec has no priorities: the custom choice goes to the first supported spec instead.
    local target = active and not active.unsupported and active or firstSupported(kit)
    local chosen = old.package and rawget(packs, old.package)
    if chosen and not chosen.builtIn then
        specs[target.id].package = old.package
    end
    for _, p in pairs(packs) do
        if type(p) == "table" and p.spec == legacyID and not p.builtIn then
            p.spec = target.id
        end
    end
    return true
end
