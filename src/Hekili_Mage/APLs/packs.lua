-- src/Hekili_Mage/APLs/packs.lua: the Forever Mage's pack manifest for tools/make_pack.lua (lua5.1
-- tools/make_pack.lua mage): the class token, the packs in RegisterPack order (each one's text in <Pack>.simc beside
-- this file) and each pack's spec key. Dev-only (no TOC lists it); the pack date lives in Mage.lua's generated
-- blocks, and `make packs` sets it to today only when a pack changed.
-- Each pack is generated from wowsims/forever's APL (ui/specs/mage/dps/apls/*.apl.json; MIT) by `make wowsims-packs`
-- from its recipe in tools/wowsims/specs/.

return {
    class = "MAGE",
    packs = {
        "Arcane (wowsims.com)",
        "Arcane Fire (wowsims.com)",
        "Fire (wowsims.com)",
        "Frostfire (wowsims.com)",
        "Frost (wowsims.com)",
    },
    specs = {
        ["Arcane (wowsims.com)"] = "arcane",
        -- the Arcane Fire build (050205203100311531-525000012001-003) is 32 Arcane points to 16 Fire: Arcane's second pack;
        -- Arcane keeps "Arcane (wowsims.com)" as its default
        ["Arcane Fire (wowsims.com)"] = "arcane",
        ["Fire (wowsims.com)"] = "fire",
        -- the FFB build (-2355000013011503-00550003310003002) is 29 Fire points to 22 Frost: our active spec is the
        -- tree with the most points, so Fire; Fire keeps "Fire (wowsims.com)" as its default (wowsims's own default
        -- build is Arcane's and says nothing on Fire)
        ["Frostfire (wowsims.com)"] = "fire",
        ["Frost (wowsims.com)"] = "frost",
    },
}
