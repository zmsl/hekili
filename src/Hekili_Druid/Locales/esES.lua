-- Locales/esES.lua
-- Spanish (esES, esMX) translation of Hekili Forever (Hekili_Druid). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local Locale = LibStub("AceLocale-3.0")
local L = Locale:NewLocale("Hekili_Druid", "esES") or Locale:NewLocale("Hekili_Druid", "esMX")
if not L then
    return
end

-- Hekili_Druid/Druid.lua
L["Balance"] = "Equilibrio"
L["Feral"] = "Feral"
L["Guardian"] = "Guardián"
L["Restoration"] = "Recuperación"
L["Always Behind"] = "Siempre por detrás"
L["Hekili assumes you are always behind the target. Below 2 ranks of {spell:16966}, {spell:1082} is still preferred unless {spell:16870} makes {spell:5221} free."] = "Hekili da por hecho que siempre estás detrás del objetivo. Con menos de 2 rangos de {spell:16966} se sigue prefiriendo {spell:1082}, salvo que {spell:16870} deje {spell:5221} sin coste."
L["Target"] = "Objetivo"
L["What the game does not tell Hekili about your target."] = "Lo que el juego no le indica a Hekili sobre tu objetivo."
L["Bleed-Immune Target"] = "Objetivo inmune a sangrados"
L["Hekili treats your target as immune to bleeds: no {spell:1079}, {spell:1822} or {spell:1328617}, and {spell:1328618} or {spell:779} instead. The game does not tell Hekili; turn it on for such a target, or in a macro: /hek set spec bleed_immune on."] = "Hekili trata a tu objetivo como inmune a los sangrados: sin {spell:1079}, {spell:1822} ni {spell:1328617}, y con {spell:1328618} o {spell:779} en su lugar. El juego no se lo indica a Hekili; actívalo para un objetivo así, o en una macro: /hek set spec bleed_immune on."
L["Maintain {spell:99}"] = "Mantener {spell:99}"
L["Keep {spell:99} on the target, as a raid tank does, and recast it only when it is missing (that includes the levels before {spell:1328617}). Off: the priority never shows it, and {spell:417141} no longer waits for it."] = "Mantén {spell:99} en el objetivo, como hace un tanque de banda, y vuelve a lanzarlo solo cuando falte (también en los niveles anteriores a {spell:1328617}). Desactivado: la prioridad nunca lo muestra y {spell:417141} ya no lo espera."
L["{spell:5487} (Guardian)"] = "{spell:5487} (Guardián)"
L["These settings come from the Guardian priority. They apply only while you are in {spell:5487}."] = "Estos ajustes vienen de la prioridad Guardián. Solo se aplican mientras estás en {spell:5487}."
L["{spell:1328618} Energy"] = "Energía de {spell:1328618}"
L["Energy pooled before a {spell:1328618}."] = "Energía acumulada antes de {spell:1328618}."
L["{spell:1328618} Timing"] = "Momento de {spell:1328618}"
L["The combo points and {spell:1079} time a {spell:1328618} needs."] = "Los puntos de combo y el tiempo de {spell:1079} que necesita {spell:1328618}."
L["Builders and pooling"] = "Generadores y acumulación"
L["When a builder that costs energy is used or energy is pooled."] = "Cuándo se usa un generador que cuesta energía o se acumula energía."
L["{spell:768} (Feral)"] = "{spell:768} (Feral)"
L["These settings come from the Feral priority. They apply only while you are in {spell:768}."] = "Estos ajustes vienen de la prioridad Feral. Solo se aplican mientras estás en {spell:768}."
L["Energy cooldowns"] = "Reutilizaciones de energía"
L["The energy below which {spell:1322605} is used."] = "La energía por debajo de la cual se usa {spell:1322605}."
L["Rage"] = "Ira"
L["Rage kept before a rage spender."] = "Ira que se guarda antes de una habilidad que gasta ira."
L["When {spell:1079} is applied and refreshed."] = "Cuándo se aplica y se renueva {spell:1079}."
L["Short fights"] = "Combates cortos"
L["The {spell:1082} and {spell:1328618} window for fights that end soon."] = "La ventana de {spell:1082} y {spell:1328618} para combates que terminan pronto."
L["{spell:1079} Combo Points"] = "Puntos de combo de {spell:1079}"
L["The combo points {spell:1079} is applied with."] = "Los puntos de combo con los que se aplica {spell:1079}."
L["Preferred {spell:1079} Combo Points"] = "Combo preferido de {spell:1079}"
L["The combo points {spell:1079} waits for while one more builder still leaves energy for it, unless you have 2 points in {spell:16958} without {spell:1322605}."] = "Los puntos de combo que espera {spell:1079} mientras un generador más aún le deja energía, salvo con 2 puntos en {spell:16958} sin {spell:1322605}."
L["{spell:1079} Minimum Time to Die"] = "{spell:1079} tiempo mínimo de vida"
L["No new {spell:1079} once the target has less than this left to live; below it, the fight-end {spell:1328618} is used instead."] = "No aplica un nuevo {spell:1079} si al objetivo le queda menos de este tiempo de vida; por debajo, se usa la {spell:1328618} de final de combate."
L["{spell:1328618} Minimum Combo Points"] = "{spell:1328618} puntos de combo mínimos"
L["The combo points {spell:1328618} needs without {spell:16958}."] = "Los puntos de combo que necesita {spell:1328618} sin {spell:16958}."
L["{spell:1328618} Combo Points (Frenzy)"] = "Puntos de {spell:1328618} (Frenesí)"
L["The combo points {spell:1328618} needs with {spell:16958}."] = "Los puntos de combo que necesita {spell:1328618} con {spell:16958}."
L["{spell:1328618} Minimum {spell:1079} Time"] = "{spell:1079} mínimo para {spell:1328618}"
L["The time {spell:1079} must have left on the target before a {spell:1328618}, without {spell:16958}."] = "El tiempo que debe quedarle a {spell:1079} en el objetivo antes de {spell:1328618}, sin {spell:16958}."
L["{spell:1328618} {spell:1079} Time (Frenzy)"] = "{spell:1079} para {spell:1328618} (Frenesí)"
L["The time {spell:1079} must have left on the target before a {spell:1328618}, with {spell:16958}."] = "El tiempo que debe quedarle a {spell:1079} en el objetivo antes de {spell:1328618}, con {spell:16958}."
L["{spell:1328618} Fight-End Combo Points"] = "{spell:1328618} puntos de combo al final"
L["The combo points of the last {spell:1328618} before the target dies."] = "Los puntos de combo de la última {spell:1328618} antes de que muera el objetivo."
L["The energy pooled before a {spell:1328618}."] = "La energía acumulada antes de {spell:1328618}."
L["{spell:1328618} Reduced Energy"] = "Energía reducida de {spell:1328618}"
L["The lower energy pooled before a {spell:1328618} at 5 combo points."] = "La energía menor acumulada antes de {spell:1328618} con 5 puntos de combo."
L["{spell:1328618} {spell:16870} Energy"] = "{spell:1328618} {spell:16870} energía"
L["The energy pooled before a {spell:1328618} while {spell:16870} is up."] = "La energía acumulada antes de {spell:1328618} mientras {spell:16870} está activo."
L["Builder Energy"] = "Energía del generador"
L["The energy at which a builder that costs energy is used once combo points are pooled."] = "La energía con la que se usa un generador que cuesta energía cuando se acumulan puntos de combo."
L["Pooling Combo Points"] = "Puntos de combo de acumulación"
L["Below these combo points a builder is used whatever your energy; from them on it waits for the builder energy."] = "Por debajo de estos puntos de combo se usa un generador sea cual sea tu energía; a partir de ellos espera la energía del generador."
L["Minimum {spell:1079} Time"] = "Tiempo mínimo de {spell:1079}"
L["In a short fight with {spell:1082}, the time {spell:1079} must have left on the target before a {spell:1328618}."] = "En un combate corto con {spell:1082}, el tiempo que debe quedarle a {spell:1079} en el objetivo antes de {spell:1328618}."
L["Length Limit"] = "Duración límite"
L["A fight this long or shorter counts as a short fight."] = "Un combate de esta duración o menos cuenta como combate corto."
L["{spell:1322605} Energy"] = "Energía de {spell:1322605}"
L["{spell:1322605} is used at or below this energy."] = "{spell:1322605} se usa con esta energía o menos."
L["Short Fight {spell:1079} Time"] = "Tiempo de {spell:1079} (combate corto)"
L["Short Fight Length"] = "Duración de combate corto"
L["Feral (wowsims.com)"] = "Feral (wowsims.com)"
L["Balance (wowsims.com)"] = "Equilibrio (wowsims.com)"
L["Guardian (wowsims.com)"] = "Guardián (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Builder energy"] = "Energía del generador"
L["Pooling combo points"] = "Puntos de combo de acumulación"
L["Pooling combo points with 2 points in {spell:16958}"] = "Puntos de combo de acumulación con 2 puntos en {spell:16958}"
L["Short fight length"] = "Duración de un combate corto"
L["When a paid builder is used or energy is pooled."] = "Cuándo se usa un generador que cuesta energía o se acumula energía."
