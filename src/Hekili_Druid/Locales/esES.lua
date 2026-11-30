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
L["Hekili assumes you are always behind the target. Below 2 ranks of Shredding Attacks, Claw is still preferred unless Clearcasting makes Shred free."] = "Hekili da por hecho que siempre estás detrás del objetivo. Con menos de 2 rangos de Ataques trituradores se sigue prefiriendo Zarpa, salvo que Conjuro libre deje Triturar sin coste."
L["Maintain {spell:99}"] = "Mantener {spell:99}"
L["Keep Demoralizing Roar on the target, as a raid tank does, and recast it only when it is missing (that includes the levels before Lacerate). Off: the priority never shows it, and Berserk no longer waits for it."] = "Mantén Clamor desmoralizador en el objetivo, como hace un tanque de banda, y vuelve a lanzarlo solo cuando falte (también en los niveles anteriores a Lacerar). Desactivado: la prioridad nunca lo muestra y Rabia ya no lo espera."
L["Bear Form (Guardian)"] = "Forma de oso (Guardián)"
L["These settings come from the Guardian priority. They apply only while you are in Bear Form."] = "Estos ajustes vienen de la prioridad Guardián. Solo se aplican mientras estás en Forma de oso."
L["Ferocious Bite Energy"] = "Energía de Mordedura feroz"
L["Energy pooled before a Ferocious Bite."] = "Energía acumulada antes de Mordedura feroz."
L["Ferocious Bite Timing"] = "Momento de Mordedura feroz"
L["The combo points and Rip time a Ferocious Bite needs."] = "Los puntos de combo y el tiempo de Destripar que necesita Mordedura feroz."
L["Builders and pooling"] = "Generadores y acumulación"
L["When a builder that costs energy is used or energy is pooled."] = "Cuándo se usa un generador que cuesta energía o se acumula energía."
L["Cat Form (Feral)"] = "Forma felina (Feral)"
L["These settings come from the Feral priority. They apply only while you are in Cat Form."] = "Estos ajustes vienen de la prioridad Feral. Solo se aplican mientras estás en Forma felina."
L["Energy cooldowns"] = "Reutilizaciones de energía"
L["The energy below which Shifting Power is used."] = "La energía por debajo de la cual se usa Poder cambiante."
L["Rage"] = "Ira"
L["Rage kept before a rage spender."] = "Ira que se guarda antes de una habilidad que gasta ira."
L["Rip"] = "Destripar"
L["When Rip is applied and refreshed."] = "Cuándo se aplica y se renueva Destripar."
L["Short fights"] = "Combates cortos"
L["The Claw and Ferocious Bite window for fights that end soon."] = "La ventana de Garra y Mordedura feroz para combates que terminan pronto."
L["Rip Combo Points"] = "Puntos de combo de Destripar"
L["The combo points Rip is applied with."] = "Los puntos de combo con los que se aplica Destripar."
L["Rip Combo Points (Blood Frenzy 0 or 2)"] = "Combo de Destripar (Frenesí 0 o 2)"
L["The combo points Rip waits for when Blood Frenzy has 0 or 2 points."] = "Los puntos de combo que espera Destripar cuando Frenesí sangriento tiene 0 o 2 puntos."
L["Rip Minimum Time to Die"] = "Destripar tiempo mínimo de vida"
L["No new Rip once the target has less than this left to live; below it, the fight-end Ferocious Bite is used instead."] = "No aplica un nuevo Destripar si al objetivo le queda menos de este tiempo de vida; por debajo, se usa la Mordedura feroz de final de combate."
L["Ferocious Bite Minimum Combo Points"] = "Mordedura feroz puntos de combo mínimos"
L["The combo points Ferocious Bite needs without Blood Frenzy."] = "Los puntos de combo que necesita Mordedura feroz sin Frenesí sangriento."
L["Ferocious Bite Combo Points (Frenzy)"] = "Puntos de Mordedura feroz (Frenesí)"
L["The combo points Ferocious Bite needs with Blood Frenzy."] = "Los puntos de combo que necesita Mordedura feroz con Frenesí sangriento."
L["Ferocious Bite Minimum Rip Time"] = "Destripar mínimo para Mordedura feroz"
L["The time Rip must have left on the target before a Ferocious Bite, without Blood Frenzy."] = "El tiempo que debe quedarle a Destripar en el objetivo antes de Mordedura feroz, sin Frenesí sangriento."
L["Ferocious Bite Rip Time (Frenzy)"] = "Destripar para Mordedura feroz (Frenesí)"
L["The time Rip must have left on the target before a Ferocious Bite, with Blood Frenzy."] = "El tiempo que debe quedarle a Destripar en el objetivo antes de Mordedura feroz, con Frenesí sangriento."
L["Ferocious Bite Fight-End Combo Points"] = "Mordedura feroz puntos de combo al final"
L["The combo points of the last Ferocious Bite before the target dies."] = "Los puntos de combo de la última Mordedura feroz antes de que muera el objetivo."
L["The energy pooled before a Ferocious Bite."] = "La energía acumulada antes de Mordedura feroz."
L["Ferocious Bite Reduced Energy"] = "Energía reducida de Mordedura feroz"
L["The lower energy pooled before a Ferocious Bite at 5 combo points."] = "La energía menor acumulada antes de Mordedura feroz con 5 puntos de combo."
L["Ferocious Bite Clearcasting Energy"] = "Mordedura feroz energía con Claridad"
L["The energy pooled before a Ferocious Bite while Clearcasting is up."] = "La energía acumulada antes de Mordedura feroz mientras Libre lanzamiento está activo."
L["Builder Energy"] = "Energía del generador"
L["The energy at which a builder that costs energy is used once combo points are pooled."] = "La energía con la que se usa un generador que cuesta energía cuando se acumulan puntos de combo."
L["Pooling Combo Points"] = "Puntos de combo de acumulación"
L["Below these combo points a builder is used whatever your energy; from them on it waits for the builder energy."] = "Por debajo de estos puntos de combo se usa un generador sea cual sea tu energía; a partir de ellos espera la energía del generador."
L["Pooling Combo Points (Blood Frenzy)"] = "Puntos de combo de acumulación (Frenesí)"
L["The same with 2 points in Blood Frenzy."] = "Lo mismo con 2 puntos en Frenesí sangriento."
L["Minimum Rip Time"] = "Tiempo mínimo de Destripar"
L["In a short fight with Claw, the time Rip must have left on the target before a Ferocious Bite."] = "En un combate corto con Garra, el tiempo que debe quedarle a Destripar en el objetivo antes de Mordedura feroz."
L["Length Limit"] = "Duración límite"
L["A fight this long or shorter counts as a short fight."] = "Un combate de esta duración o menos cuenta como combate corto."
L["Shifting Power Energy"] = "Energía de Poder cambiante"
L["Shifting Power is used at or below this energy."] = "Poder cambiante se usa con esta energía o menos."
L["Maul Minimum Rage"] = "Ira mínima de Machaque"
L["Maul is used only with at least this much rage."] = "Machaque solo se usa con al menos esta ira."
L["Short Fight Rip Time"] = "Tiempo de Destripar (combate corto)"
L["Short Fight Length"] = "Duración de combate corto"
L["Feral (wowsims.com)"] = "Feral (wowsims.com)"
L["Balance (wowsims.com)"] = "Equilibrio (wowsims.com)"
L["Guardian (wowsims.com)"] = "Guardián (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Builder energy"] = "Energía del generador"
L["Pooling combo points"] = "Puntos de combo de acumulación"
L["Pooling combo points with 2 points in Blood Frenzy"] = "Puntos de combo de acumulación con 2 puntos en Frenesí sangriento"
L["Short fight length"] = "Duración de un combate corto"
L["When a paid builder is used or energy is pooled."] = "Cuándo se usa un generador que cuesta energía o se acumula energía."
