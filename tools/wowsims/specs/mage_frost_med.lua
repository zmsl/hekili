-- tools/wowsims/specs/mage_frost_med.lua (lane MAGE-AF, ledger L2360): wowsims/forever's Frost Med build replayed
-- through Frost (wowsims.com), no pack of its own (`replayOf`: `make wowsims-packs` writes the Frost pack from
-- mage_frost.lua only; wowsims_pin_spec and wowsims_drift_spec check this recipe's translation equals that pack).
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever) ui/specs/mage/dps/presets.ts:182-189
-- (FrostMedBuild: :45 FrostMedTalents 2032250100003--053500001121331251, the Frost list frost.apl.json) at the pin. The
-- request is mage_frost.lua's with only the talents and the name swapped (the preraid gear, 28 yd, no consumables).
-- The build is 18 Arcane points (Arcane Meditation 3/3, Magic Absorption 2, Arcane Geometry 1) to 0 Fire and 33 Frost
-- (Frost Incin's Frost tree without Frost Channeling): the Frost spec by the dominant tree, the Frost pack its default.
local r = dofile("tools/wowsims/specs/mage_frost.lua")
r.name = "Frost Med"
r.replayOf = "mage_frost"
r.player.talentsString = "2032250100003--053500001121331251"
return r
