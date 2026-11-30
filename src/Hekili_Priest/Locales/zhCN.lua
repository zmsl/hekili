-- Locales/zhCN.lua
-- Simplified Chinese (zhCN) translation of Hekili Forever (Hekili_Priest). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Priest", "zhCN")
if not L then
    return
end

-- Hekili_Priest/Priest.lua
L["Discipline"] = "戒律"
L["Holy"] = "神圣"
L["Shadow"] = "暗影"
L["Prefer {spell:10797}"] = "优先{spell:10797}"
L["Shadow only, and only when you know {spell:10797} (the Night Elf racial). When enabled, the priority shows {spell:10797} before {spell:15407} whenever {spell:8092} is 4 seconds or more from ready. Off: the priority never shows {spell:10797}."] = "仅限暗影，且仅在你学会{spell:10797}（暗夜精灵种族技能）时生效。启用后，只要{spell:8092}还需 4 秒或更久才冷却完毕，优先级就会把{spell:10797}排在{spell:15407}之前。关闭时：优先级永不显示{spell:10797}。"
L["Shadow (wowsims.com)"] = "暗影（wowsims）"
L["Smite (wowsims.com)"] = "惩击（wowsims）"
