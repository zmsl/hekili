-- tests/Forever/helpers/harness_settings.lua (1.0.0 settings, lane A): the class setups' setting values for the
-- harness's scenario (wowsims's raid boss: the raid's maintenance debuffs are kept up), by class token and spec key.
-- The loop (tests/Game/harness/loop.lua, which names no class) writes them on each instance's profile after its boot,
-- under every priority of the spec, as a player would set them; in game they keep their registered defaults (off).
-- Each must equal a priority's `# Setting ... on in the harness` header line (tests/Forever/settings_check_spec.lua).
-- Feral's: its priority imports Guardian's bear lines, which read Guardian's maintenance setting.
return {
    WARRIOR = { arms = { maintain_thunder_clap = true }, protection = { maintain_demoralizing_shout = true } },
    DRUID = { guardian = { maintain_demoralizing_roar = true }, feral = { maintain_demoralizing_roar = true } },
    -- SET-D2: wowsims's request assigns Seal of the Crusader (retribution/defaults.siml); the game defaults to none
    PALADIN = { retribution = { assigned_judgement = "crusader" } },
}
