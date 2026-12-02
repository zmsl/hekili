-- Locales/frFR.lua
-- French (frFR) translation of Hekili Forever (Hekili_Druid). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Druid", "frFR")
if not L then
    return
end

-- Hekili_Druid/Druid.lua
L["Balance"] = "Équilibre"
L["Feral"] = "Farouche"
L["Guardian"] = "Gardien"
L["Restoration"] = "Restauration"
L["Always Behind"] = "Toujours dans le dos"
L["Hekili assumes you are always behind the target. Below 2 ranks of {spell:16966}, {spell:1082} is still preferred unless {spell:16870} makes {spell:5221} free."] = "Hekili suppose que tu es toujours dans le dos de la cible. Sous 2 rangs du talent {spell:16966}, {spell:1082} reste préférée, sauf si {spell:16870} rend {spell:5221} gratuit."
L["Target"] = "Cible"
L["What the game does not tell Hekili about your target."] = "Ce que le jeu n'indique pas à Hekili sur ta cible."
L["Bleed-Immune Target"] = "Cible insensible aux saignements"
L["Hekili treats your target as immune to bleeds: no {spell:1079}, {spell:1822} or {spell:1328617}, and {spell:1328618} or {spell:779} instead. The game does not tell Hekili; turn it on for such a target, or in a macro: /hek set spec bleed_immune on."] = "Hekili considère ta cible comme insensible aux saignements : ni {spell:1079}, ni {spell:1822}, ni {spell:1328617}, mais {spell:1328618} ou {spell:779} à la place. Le jeu ne l'indique pas à Hekili ; active-le pour une telle cible, ou dans une macro : /hek set spec bleed_immune on."
L["Maintain {spell:99}"] = "Maintenir {spell:99}"
L["Keep {spell:99} on the target, as a raid tank does, and recast it only when it is missing (that includes the levels before {spell:1328617}). Off: the priority never shows it, and {spell:417141} no longer waits for it."] = "Garde {spell:99} sur la cible, comme un tank de raid, et relance-le seulement quand il manque (y compris aux niveaux avant {spell:1328617}). Désactivé : la priorité ne le montre jamais, et {spell:417141} ne l’attend plus."
L["{spell:5487} (Guardian)"] = "{spell:5487} (Gardien)"
L["These settings come from the Guardian priority. They apply only while you are in {spell:5487}."] = "Ces réglages viennent de la priorité Gardien. Ils s’appliquent seulement en {spell:5487}."
L["{spell:1328618} Energy"] = "Énergie de {spell:1328618}"
L["Energy pooled before a {spell:1328618}."] = "L'énergie accumulée avant {spell:1328618}."
L["{spell:1328618} Timing"] = "Moment de {spell:1328618}"
L["The combo points and {spell:1079} time a {spell:1328618} needs."] = "Les points de combo et la durée de {spell:1079} qu'il faut à {spell:1328618}."
L["Builders and pooling"] = "Générateurs et accumulation"
L["When a builder that costs energy is used or energy is pooled."] = "Quand un générateur qui coûte de l'énergie est utilisé ou l'énergie est accumulée."
L["{spell:768} (Feral)"] = "{spell:768} (Farouche)"
L["These settings come from the Feral priority. They apply only while you are in {spell:768}."] = "Ces réglages viennent de la priorité Farouche. Ils s’appliquent seulement en {spell:768}."
L["Energy cooldowns"] = "Temps de recharge d'énergie"
L["The energy below which {spell:1322605} is used."] = "L'énergie sous laquelle {spell:1322605} est utilisé."
L["Rage"] = "Rage"
L["Rage kept before a rage spender."] = "La rage gardée avant une technique qui en consomme."
L["When {spell:1079} is applied and refreshed."] = "Quand {spell:1079} est appliquée et renouvelée."
L["Short fights"] = "Combats courts"
L["The {spell:1082} and {spell:1328618} window for fights that end soon."] = "La fenêtre de {spell:1082} et {spell:1328618} pour les combats qui finissent bientôt."
L["{spell:1079} Combo Points"] = "Points de combo de {spell:1079}"
L["The combo points {spell:1079} is applied with."] = "Les points de combo avec lesquels {spell:1079} est appliquée."
L["Preferred {spell:1079} Combo Points"] = "Combo préféré de {spell:1079}"
L["The combo points {spell:1079} waits for while one more builder still leaves energy for it, unless you have 2 points in {spell:16958} without {spell:1322605}."] = "Les points de combo qu'attend {spell:1079} tant qu'un générateur de plus lui laisse encore l'énergie, sauf avec 2 points en {spell:16958} sans {spell:1322605}."
L["{spell:1079} Minimum Time to Die"] = "{spell:1079} durée de vie minimale"
L["No new {spell:1079} once the target has less than this left to live; below it, the fight-end {spell:1328618} is used instead."] = "Pas de nouvelle {spell:1079} quand il reste moins que ce temps à vivre à la cible ; en dessous, la {spell:1328618} de fin de combat est utilisée à la place."
L["{spell:1328618} Minimum Combo Points"] = "{spell:1328618} points de combo minimum"
L["The combo points {spell:1328618} needs without {spell:16958}."] = "Les points de combo qu'il faut à {spell:1328618} sans {spell:16958}."
L["{spell:1328618} Combo Points (Frenzy)"] = "{spell:1328618} combo (Frénésie)"
L["The combo points {spell:1328618} needs with {spell:16958}."] = "Les points de combo qu'il faut à {spell:1328618} avec {spell:16958}."
L["{spell:1328618} Minimum {spell:1079} Time"] = "{spell:1328618} durée min. de {spell:1079}"
L["The time {spell:1079} must have left on the target before a {spell:1328618}, without {spell:16958}."] = "Le temps qui doit rester à {spell:1079} sur la cible avant {spell:1328618}, sans {spell:16958}."
L["{spell:1328618} {spell:1079} Time (Frenzy)"] = "{spell:1079} pour {spell:1328618} (Frénésie)"
L["The time {spell:1079} must have left on the target before a {spell:1328618}, with {spell:16958}."] = "Le temps qui doit rester à {spell:1079} sur la cible avant {spell:1328618}, avec {spell:16958}."
L["{spell:1328618} Fight-End Combo Points"] = "{spell:1328618} points de combo en fin"
L["The combo points of the last {spell:1328618} before the target dies."] = "Les points de combo de la dernière {spell:1328618} avant la mort de la cible."
L["The energy pooled before a {spell:1328618}."] = "L'énergie accumulée avant {spell:1328618}."
L["{spell:1328618} Reduced Energy"] = "Énergie réduite de {spell:1328618}"
L["The lower energy pooled before a {spell:1328618} at 5 combo points."] = "L'énergie plus basse accumulée avant {spell:1328618} à 5 points de combo."
L["{spell:1328618} {spell:16870} Energy"] = "{spell:1328618} énergie ({spell:16870})"
L["The energy pooled before a {spell:1328618} while {spell:16870} is up."] = "L'énergie accumulée avant {spell:1328618} pendant {spell:16870}."
L["Builder Energy"] = "Énergie du générateur"
L["The energy at which a builder that costs energy is used once combo points are pooled."] = "L'énergie à laquelle un générateur qui coûte de l'énergie est utilisé une fois les points de combo accumulés."
L["Pooling Combo Points"] = "Points de combo d'accumulation"
L["Below these combo points a builder is used whatever your energy; from them on it waits for the builder energy."] = "Sous ces points de combo, un générateur est utilisé quelle que soit ton énergie ; à partir d'eux, il attend l'énergie du générateur."
L["Minimum {spell:1079} Time"] = "Durée minimale de {spell:1079}"
L["In a short fight with {spell:1082}, the time {spell:1079} must have left on the target before a {spell:1328618}."] = "Dans un combat court avec {spell:1082}, le temps qui doit rester à {spell:1079} sur la cible avant {spell:1328618}."
L["Length Limit"] = "Durée limite"
L["A fight this long or shorter counts as a short fight."] = "Un combat de cette durée ou moins compte comme un combat court."
L["{spell:1322605} Energy"] = "Énergie de {spell:1322605}"
L["{spell:1322605} is used at or below this energy."] = "{spell:1322605} est utilisé à cette énergie ou en dessous."
L["Short Fight {spell:1079} Time"] = "Durée de {spell:1079} (combat court)"
L["Short Fight Length"] = "Durée d'un combat court"
L["Feral (wowsims.com)"] = "Farouche (wowsims.com)"
L["Balance (wowsims.com)"] = "Équilibre (wowsims.com)"
L["Guardian (wowsims.com)"] = "Gardien (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Builder energy"] = "Énergie du générateur"
L["Pooling combo points"] = "Points de combo d'accumulation"
L["Pooling combo points with 2 points in {spell:16958}"] = "Points de combo d'accumulation avec 2 points en {spell:16958}"
L["Short fight length"] = "Durée d'un combat court"
L["When a paid builder is used or energy is pooled."] = "Quand un générateur qui coûte de l'énergie est utilisé ou l'énergie accumulée."
