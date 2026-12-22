local _, ns = ...
-- Engine/Registry.lua: what content registered, for the UI and Options (restructure plan, Task 5). Each view returns
-- the engine's live table (no copy, no allocation): READ-ONLY to callers; content registers through the spec API.
-- Combat, target count, spec and pack are not views: read Hekili.Engine.Output.status. The commands are
-- Engine.Evaluate (below) and Engine.Snapshot (Engine/Snapshot.lua).

local class, state = Hekili.Class, Hekili.State

local Registry = {
    GCD_SPELL = ns.GCD_SPELL,
}
Hekili.Engine.Registry = Registry

-- stylua: ignore start
function Registry.Specs() return class.specs end
function Registry.Abilities() return class.abilities end
function Registry.AbilityList() return class.abilityList end
function Registry.ItemList() return class.itemList end
function Registry.Auras() return class.auras end
function Registry.Windows() return class.windows end
function Registry.AuraList() return class.auraList end
function Registry.Potions() return class.potions end
function Registry.PotionList() return class.potionList end
function Registry.Gear() return class.gear end
function Registry.Talents() return class.talents end
function Registry.ClassFile() return class.file end
function Registry.Kit() return class.kit or nil end
function Registry.StateWords() return class.stateMeta end
-- stylua: ignore end

--- The name priority `name` shows as (localization spec §5b): a built-in one's (`class.packs`) label from its pack's
--- string table (ns.PackAddon, the class pack Engine/Content.lua loaded; silent, so an untranslated label is the name),
--- any other (the player's own, imported or retired) the name itself. The name stays the key wherever it is stored or
--- typed (the profile, `/hekili priority`, import strings).
function Registry.PackLabel(name)
    local L = class.packs[name] and ns.PackAddon and LibStub("AceLocale-3.0"):GetLocale(ns.PackAddon, true)
    return Registry.ResolveLabel(L and L[name], name)
end

--- Label `label` (a pack string table's text; nil: none) of key `name` as shown: its client tokens resolved, or `name`.
function Registry.ResolveLabel(label, name)
    if type(label) ~= "string" then
        return name
    end
    -- a label may name a client spell ("{spell:N} (wowsims.com)", the client's own name in every language); until the
    -- client has the name, the key stands (the rich resolve asks the client to load it)
    local text, loading = Hekili:ResolveTokens(label, "plain")
    if loading then
        Hekili:ResolveTokens(label)
        return name
    end
    return text
end

--- A pack payload's `spec` (a share key "WARRIOR:arms", a legacy pseudo-spec id or an id) as this session's spec id.
function Registry.SpecFromShare(v)
    local kit = class.kit or nil
    return ns.SpecFromShare(v, class.specByShare, state.spec.clientID, kit, kit and kit.specs[state.spec.key])
end

--- The share key ("WARRIOR:arms") export strings carry for spec `id`, or nil (a spec outside a class kit).
function Registry.SpecShareKey(id)
    return ns.SpecShareKey(class.specs[id])
end

--- The AceOption settings list `specID` registered with RegisterSetting ({ name, default, info } entries), or nil.
function Registry.Settings(specID)
    local spec = class.specs[specID]
    return spec and spec.settings
end

--- True when spec `specID` opted into the Movement toggle (its NewClass entry's `movement = true`), else false.
function Registry.MovementSpec(specID)
    local spec = class.specs[specID]
    return spec ~= nil and spec.options ~= nil and spec.options.movement == true
end

--- True (and a reason) when ability `key` is disabled by the profile (strict: by the user's own choice only).
function Registry.IsDisabled(key, strict)
    Hekili:ResetSpellCaches() -- the options panel reads between predictions: never a cached answer
    return state:IsDisabled(key, strict)
end

--- The pack editor's preview of `pack`:`list`:`action` (pack and list names, action index): resets the state, loads
--- the pack's other variables, then fills `results` with the values of the entry's conditions (`mod` nil) or of its
--- modifier `mod` (a ModElements key: "value", "value_else", "strict_if"). Returns results, list, action. While an update
--- is paused (it goes on in the next frame, on the same state) nothing is read: returns nil, list, action, `results` stays
--- as it was, and a caller asks the scripts for nothing else either (they would read the half-finished update).
function Hekili.Engine.Evaluate(pack, list, action, mod, results)
    if ns.EngineFrame:IsThreadActive() then
        return nil, list, action
    end
    state.reset("Primary")

    local apack = rawget(Hekili.Engine.settings.packs, pack)

    -- Let's load variables, just in case.
    for name, alist in pairs(apack.lists) do
        state.this_list = name

        for i, entry in ipairs(alist) do
            if name ~= list or i ~= action then
                if entry.action == "variable" and entry.var_name then
                    state:RegisterVariable(entry.var_name, pack .. ":" .. name .. ":" .. i, name)
                end
            end
        end
    end

    local entry = apack and apack.lists[list]
    entry = entry and entry[action]

    state.this_action = entry.action
    state.this_list = list

    local scriptID = pack .. ":" .. list .. ":" .. action
    state.scriptID = scriptID
    Hekili.Scripts:StoreValues(results, scriptID, mod)

    return results, list, action
end
