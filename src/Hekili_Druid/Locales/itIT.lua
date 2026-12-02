-- Locales/itIT.lua
-- Italian (itIT) translation of Hekili Forever (Hekili_Druid). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Druid", "itIT")
if not L then
    return
end

-- Hekili_Druid/Druid.lua
L["Balance"] = "Equilibrio"
L["Feral"] = "Aggressore Ferino"
L["Guardian"] = "Guardiano Ferino"
L["Restoration"] = "Rigenerazione"
L["Always Behind"] = "Sempre alle spalle"
L["Hekili assumes you are always behind the target. Below 2 ranks of {spell:16966}, {spell:1082} is still preferred unless {spell:16870} makes {spell:5221} free."] = "Hekili presume che tu sia sempre alle spalle del bersaglio. Sotto i 2 gradi di {spell:16966}, {spell:1082} resta preferito, a meno che {spell:16870} renda gratuita {spell:5221}."
L["Target"] = "Bersaglio"
L["What the game does not tell Hekili about your target."] = "Ciò che il gioco non comunica a Hekili sul tuo bersaglio."
L["Bleed-Immune Target"] = "Bersaglio immune ai sanguinamenti"
L["Hekili treats your target as immune to bleeds: no {spell:1079}, {spell:1822} or {spell:1328617}, and {spell:1328618} or {spell:779} instead. The game does not tell Hekili; turn it on for such a target, or in a macro: /hek set spec bleed_immune on."] = "Hekili considera il tuo bersaglio immune ai sanguinamenti: niente {spell:1079}, {spell:1822} o {spell:1328617}, ma {spell:1328618} o {spell:779} al loro posto. Il gioco non lo comunica a Hekili; attivalo per un bersaglio simile, o in una macro: /hek set spec bleed_immune on."
L["Maintain {spell:99}"] = "Mantieni {spell:99}"
L["Keep {spell:99} on the target, as a raid tank does, and recast it only when it is missing (that includes the levels before {spell:1328617}). Off: the priority never shows it, and {spell:417141} no longer waits for it."] = "Tieni {spell:99} sul bersaglio, come fa un tank da incursione, e rilancialo solo quando manca (anche ai livelli prima di {spell:1328617}). Disattivato: la priorità non lo mostra mai, e {spell:417141} non lo aspetta più."
L["{spell:5487} (Guardian)"] = "{spell:5487} (Guardiano Ferino)"
L["These settings come from the Guardian priority. They apply only while you are in {spell:5487}."] = "Queste impostazioni vengono dalla priorità Guardiano Ferino. Valgono solo mentre sei in {spell:5487}."
L["{spell:1328618} Energy"] = "Energia di {spell:1328618}"
L["Energy pooled before a {spell:1328618}."] = "L'energia accumulata prima di {spell:1328618}."
L["{spell:1328618} Timing"] = "{spell:1328618} tempistica"
L["The combo points and {spell:1079} time a {spell:1328618} needs."] = "I punti combo e la durata di {spell:1079} che servono a {spell:1328618}."
L["Builders and pooling"] = "Generatori e accumulo"
L["When a builder that costs energy is used or energy is pooled."] = "Quando si usa un generatore che costa energia o si accumula energia."
L["{spell:768} (Feral)"] = "{spell:768} (Aggressore Ferino)"
L["These settings come from the Feral priority. They apply only while you are in {spell:768}."] = "Queste impostazioni vengono dalla priorità Aggressore Ferino. Valgono solo mentre sei in {spell:768}."
L["Energy cooldowns"] = "Recuperi di energia"
L["The energy below which {spell:1322605} is used."] = "L'energia sotto la quale si usa {spell:1322605}."
L["Rage"] = "Ira"
L["Rage kept before a rage spender."] = "L'ira tenuta prima di un'abilità che la consuma."
L["When {spell:1079} is applied and refreshed."] = "Quando {spell:1079} viene applicato e rinnovato."
L["Short fights"] = "Combattimenti brevi"
L["The {spell:1082} and {spell:1328618} window for fights that end soon."] = "La finestra di {spell:1082} e {spell:1328618} per i combattimenti che finiscono presto."
L["{spell:1079} Combo Points"] = "Punti combo di {spell:1079}"
L["The combo points {spell:1079} is applied with."] = "I punti combo con cui si applica {spell:1079}."
L["Preferred {spell:1079} Combo Points"] = "Punti combo preferiti di {spell:1079}"
L["The combo points {spell:1079} waits for while one more builder still leaves energy for it, unless you have 2 points in {spell:16958} without {spell:1322605}."] = "I punti combo che {spell:1079} attende finché un altro generatore gli lascia ancora energia, tranne con 2 punti in {spell:16958} senza {spell:1322605}."
L["{spell:1079} Minimum Time to Die"] = "{spell:1079} tempo minimo alla morte"
L["No new {spell:1079} once the target has less than this left to live; below it, the fight-end {spell:1328618} is used instead."] = "Nessun nuovo {spell:1079} quando al bersaglio resta meno di questo tempo da vivere; sotto, si usa il {spell:1328618} di fine combattimento."
L["{spell:1328618} Minimum Combo Points"] = "{spell:1328618} punti combo minimi"
L["The combo points {spell:1328618} needs without {spell:16958}."] = "I punti combo che servono a {spell:1328618} senza {spell:16958}."
L["{spell:1328618} Combo Points (Frenzy)"] = "{spell:1328618} punti combo (Frenzy)"
L["The combo points {spell:1328618} needs with {spell:16958}."] = "I punti combo che servono a {spell:1328618} con {spell:16958}."
L["{spell:1328618} Minimum {spell:1079} Time"] = "{spell:1328618} durata minima di {spell:1079}"
L["The time {spell:1079} must have left on the target before a {spell:1328618}, without {spell:16958}."] = "Il tempo che deve restare a {spell:1079} sul bersaglio prima di {spell:1328618}, senza {spell:16958}."
L["{spell:1328618} {spell:1079} Time (Frenzy)"] = "{spell:1328618} durata di {spell:1079} (Frenzy)"
L["The time {spell:1079} must have left on the target before a {spell:1328618}, with {spell:16958}."] = "Il tempo che deve restare a {spell:1079} sul bersaglio prima di {spell:1328618}, con {spell:16958}."
L["{spell:1328618} Fight-End Combo Points"] = "{spell:1328618} combo a fine scontro"
L["The combo points of the last {spell:1328618} before the target dies."] = "I punti combo dell'ultimo {spell:1328618} prima che il bersaglio muoia."
L["The energy pooled before a {spell:1328618}."] = "L'energia accumulata prima di {spell:1328618}."
L["{spell:1328618} Reduced Energy"] = "Energia ridotta di {spell:1328618}"
L["The lower energy pooled before a {spell:1328618} at 5 combo points."] = "L'energia più bassa accumulata prima di {spell:1328618} a 5 punti combo."
L["{spell:1328618} {spell:16870} Energy"] = "{spell:1328618} energia con {spell:16870}"
L["The energy pooled before a {spell:1328618} while {spell:16870} is up."] = "L'energia accumulata prima di {spell:1328618} mentre {spell:16870} è attiva."
L["Builder Energy"] = "Energia del generatore"
L["The energy at which a builder that costs energy is used once combo points are pooled."] = "L'energia a cui si usa un generatore che costa energia quando si accumulano punti combo."
L["Pooling Combo Points"] = "Punti combo di accumulo"
L["Below these combo points a builder is used whatever your energy; from them on it waits for the builder energy."] = "Sotto questi punti combo si usa un generatore qualunque sia la tua energia; da essi in poi attende l'energia del generatore."
L["Minimum {spell:1079} Time"] = "Durata minima di {spell:1079}"
L["In a short fight with {spell:1082}, the time {spell:1079} must have left on the target before a {spell:1328618}."] = "In un combattimento breve con {spell:1082}, il tempo che deve restare a {spell:1079} sul bersaglio prima di {spell:1328618}."
L["Length Limit"] = "Durata limite"
L["A fight this long or shorter counts as a short fight."] = "Un combattimento di questa durata o meno conta come breve."
L["{spell:1322605} Energy"] = "Energia di {spell:1322605}"
L["{spell:1322605} is used at or below this energy."] = "{spell:1322605} si usa a questa energia o sotto."
L["Short Fight {spell:1079} Time"] = "Tempo di {spell:1079} (scontro breve)"
L["Short Fight Length"] = "Durata scontro breve"
L["Feral (wowsims.com)"] = "Aggressore Ferino (wowsims.com)"
L["Balance (wowsims.com)"] = "Equilibrio (wowsims.com)"
L["Guardian (wowsims.com)"] = "Guardiano Ferino (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Builder energy"] = "Energia del generatore"
L["Pooling combo points"] = "Punti combo di accumulo"
L["Pooling combo points with 2 points in {spell:16958}"] = "Punti combo di accumulo con 2 punti in {spell:16958}"
L["Short fight length"] = "Durata di un combattimento breve"
L["When a paid builder is used or energy is pooled."] = "Quando si usa un generatore che costa energia o si accumula energia."
