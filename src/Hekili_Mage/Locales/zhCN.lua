-- Locales/zhCN.lua
-- Simplified Chinese (zhCN) translation of Hekili Forever (Hekili_Mage). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Mage", "zhCN")
if not L then
    return
end

-- Hekili_Mage/Mage.lua
L["Arcane"] = "奥术"
L["Fire"] = "火焰"
L["Frost"] = "冰霜"
L["Only while you have 40% mana or more. {spell:1463} absorbs physical damage only."] = "仅在你的法力值不低于40%时。{spell:1463}只吸收物理伤害。"
L["Arcane (wowsims.com)"] = "奥术（wowsims）"
L["Arcane Fire (wowsims.com)"] = "奥术火焰（wowsims）"
L["Fire (wowsims.com)"] = "火焰（wowsims）"
L["Frostfire (wowsims.com)"] = "霜火（wowsims）"
L["Frost (wowsims.com)"] = "冰霜（wowsims）"
