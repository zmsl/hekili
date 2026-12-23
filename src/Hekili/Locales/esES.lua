-- Locales/esES.lua
-- Spanish (esES, esMX) translation of Hekili Forever (Hekili). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local Locale = LibStub("AceLocale-3.0")
local L = Locale:NewLocale("Hekili", "esES") or Locale:NewLocale("Hekili", "esMX")
if not L then
    return
end

-- Hekili/UI/MultilineEditor.lua
L["Values"] = "Valores"
L["Usage: %s"] = "Uso: %s"

-- Hekili/Engine/Sim/State.lua
L["%s placed on hold until end of combat."] = "%s queda en espera hasta el final del combate."
L["%s placed on hold."] = "%s queda en espera."
L["%s hold removed."] = "%s ya no está en espera."

-- Hekili/Engine/Sim/Events.lua
L["%s does not have any Hekili Forever modules loaded (yet).\nWatch for updates."] =
    "%s no tiene ningún módulo de Hekili Forever cargado (todavía).\nBusca actualizaciones."
L["Hekili Forever is designed for level %s content.\nIt may not work as expected below level %s."] =
    "Hekili Forever está pensado para contenido de nivel %s.\nPor debajo del nivel %s puede no funcionar como esperas."

-- Hekili/Engine/Schema/Spec/Abilities.lua
-- L["R%d"] = ""
L["Interrupts"] = "Interrupciones"
L["Cooldowns"] = "Reutilizaciones"
L["Defensives"] = "Defensivas"

-- Hekili/Engine/Schema/Spec/Packs.lua
L["The %s priority was retired; a spec that used it now runs %s."] =
    "La prioridad %s se ha retirado; las especializaciones que la usaban ahora usan %s."
L["The |cFFFFD100%s|r priority was updated."] = "Se ha actualizado la prioridad |cFFFFD100%s|r."
L["The |cFFFFD100%s|r and |cFFFFD100%s|r priorities were updated."] =
    "Se han actualizado las prioridades |cFFFFD100%s|r y |cFFFFD100%s|r."
L["The %s, and |cFFFFD100%s|r priorities were updated."] = "Se han actualizado las prioridades %s y |cFFFFD100%s|r."
L["The |cFFFFD100%s|r priority was reverted."] = "Se ha revertido la prioridad |cFFFFD100%s|r."
L["The |cFFFFD100%s|r and |cFFFFD100%s|r priorities were reverted."] =
    "Se han revertido las prioridades |cFFFFD100%s|r y |cFFFFD100%s|r."
L["The %s, and |cFFFFD100%s|r priorities were reverted."] = "Se han revertido las prioridades %s y |cFFFFD100%s|r."
L["Default"] = "Predeterminado"
L["Enter a name."] = "Escribe un nombre."
L["That name is already taken."] = "Ese nombre ya está en uso."
L["No specialization."] = "No hay especialización."
L["No such preset."] = "Ese preajuste no existe."
L["This preset was made by a newer Hekili; update Hekili to import it."] =
    "Este preajuste se creó con una versión más reciente de Hekili; actualiza Hekili para importarlo."
L["This is not a preset."] = "Esto no es un preajuste."
L["This preset cannot be upgraded yet."] = "Este preajuste aún no se puede actualizar."
L["Imported"] = "Importado"
L["A built-in preset is now named %s; your preset of that name is now %s."] =
    "Un preajuste integrado se llama ahora %s; tu preajuste con ese nombre se llama ahora %s."

-- Hekili/Engine/Schema/Spec/Activation.lua
L["%s: the |cFFFFD100%s|r priority, picked for you."] = "%s: la prioridad |cFFFFD100%s|r, elegida para ti."
L["%s, picked for you."] = "%s, elegida para ti."

-- Hekili/Engine/Schema/Shared.lua
L["%s Threshold"] = "Umbral de %s"
L["%s Threshold (%s)"] = "Umbral de %s (%s)"
L["Recommend %s in the Defensives display when your health falls below this percent while in %s."] =
    "Recomienda %s en la pantalla Defensivas cuando tu salud baja de este porcentaje en %s."
L["Recommend %s in the Defensives display when your health falls below this percent."] =
    "Recomienda %s en la pantalla Defensivas cuando tu salud baja de este porcentaje."
L["Hekili reads your health in whole percents, and only while the game shows it in combat."] =
    "Hekili lee tu salud en porcentajes enteros, y solo mientras el juego la muestra en combate."

-- Hekili/Engine/Schema/Threat.lua
L["Threat"] = "Amenaza"
L["Who your enemies attack, and how close you are to being attacked."] =
    "A quién atacan tus enemigos y cuánto te falta para que te ataquen a ti."
L["Threat Level"] = "Nivel de amenaza"
L["How your threat stands on your target, from 0 to 3. At 3 it attacks you and will go on."] =
    "Tu amenaza sobre tu objetivo, de 0 a 3. Con 3 te ataca y seguirá haciéndolo."
L["Target Attacks You"] = "El objetivo te ataca"
L["Yes while your target attacks you."] = "Sí mientras tu objetivo te ataca."
L["Your target attacks you"] = "Tu objetivo te ataca"
L["Your target does not attack you"] = "Tu objetivo no te ataca"
L["Target Attacks Someone Else"] = "El objetivo ataca a otro"
L["Yes while your target attacks someone else."] = "Sí mientras tu objetivo ataca a otra persona."
L["Your target attacks someone else"] = "Tu objetivo ataca a otra persona"
L["Your target does not attack someone else"] = "Tu objetivo no ataca a otra persona"
L["Enemies on Others"] = "Enemigos sobre otros"
L["How many enemies attack someone else."] = "Cuántos enemigos atacan a otra persona."

-- Hekili/Engine/Schema/AplDocs.lua
L["%s is more than %s"] = "%s es mayor que %s"
L["%s is at least %s"] = "%s es al menos %s"
L["%s is less than %s"] = "%s es menor que %s"
L["%s is at most %s"] = "%s es como máximo %s"
L["%s is %s"] = "%s es %s"
L["%s is not %s"] = "%s no es %s"
L["%s is true"] = "%s se cumple"
L["%s is false"] = "%s no se cumple"
L["%s: %s is more than %s"] = "%s: %s es mayor que %s"
L["%s: %s is at least %s"] = "%s: %s es al menos %s"
L["%s: %s is less than %s"] = "%s: %s es menor que %s"
L["%s: %s is at most %s"] = "%s: %s es como máximo %s"
L["%s: %s is %s"] = "%s: %s es %s"
L["%s: %s is not %s"] = "%s: %s no es %s"
L["%s is on"] = "%s: activado"
L["%s is off"] = "%s: desactivado"
L["You have more than %2$s %1$s"] = "Tienes más de %2$s %1$s"
L["You have at least %2$s %1$s"] = "Tienes al menos %2$s %1$s"
L["You have less than %2$s %1$s"] = "Tienes menos de %2$s %1$s"
L["You have at most %2$s %1$s"] = "Tienes como máximo %2$s %1$s"
L["You have exactly %2$s %1$s"] = "Tienes exactamente %2$s %1$s"
L["You do not have exactly %2$s %1$s"] = "No tienes exactamente %2$s %1$s"
L["%s has more than %s |4stack:stacks;"] = "%s tiene más de %s |4acumulación:acumulaciones;"
L["%s has at least %s |4stack:stacks;"] = "%s tiene al menos %s |4acumulación:acumulaciones;"
L["%s has less than %s |4stack:stacks;"] = "%s tiene menos de %s |4acumulación:acumulaciones;"
L["%s has at most %s |4stack:stacks;"] = "%s tiene como máximo %s |4acumulación:acumulaciones;"
L["%s has exactly %s |4stack:stacks;"] = "%s tiene exactamente %s |4acumulación:acumulaciones;"
L["%s does not have exactly %s |4stack:stacks;"] = "%s no tiene exactamente %s |4acumulación:acumulaciones;"
L["%s has more than %s |4stack:stacks; on your target"] =
    "%s tiene más de %s |4acumulación:acumulaciones; en tu objetivo"
L["%s has at least %s |4stack:stacks; on your target"] =
    "%s tiene al menos %s |4acumulación:acumulaciones; en tu objetivo"
L["%s has less than %s |4stack:stacks; on your target"] =
    "%s tiene menos de %s |4acumulación:acumulaciones; en tu objetivo"
L["%s has at most %s |4stack:stacks; on your target"] =
    "%s tiene como máximo %s |4acumulación:acumulaciones; en tu objetivo"
L["%s has exactly %s |4stack:stacks; on your target"] =
    "%s tiene exactamente %s |4acumulación:acumulaciones; en tu objetivo"
L["%s does not have exactly %s |4stack:stacks; on your target"] =
    "%s no tiene exactamente %s |4acumulación:acumulaciones; en tu objetivo"
L["%s has more than %s left"] = "A %s le quedan más de %s"
L["%s has at least %s left"] = "A %s le quedan al menos %s"
L["%s has less than %s left"] = "A %s le quedan menos de %s"
L["%s has at most %s left"] = "A %s le quedan como máximo %s"
L["%s has exactly %s left"] = "A %s le quedan exactamente %s"
L["%s does not have exactly %s left"] = "A %s no le quedan exactamente %s"
L["%s has more than %s left on your target"] = "A %s le quedan más de %s en tu objetivo"
L["%s has at least %s left on your target"] = "A %s le quedan al menos %s en tu objetivo"
L["%s has less than %s left on your target"] = "A %s le quedan menos de %s en tu objetivo"
L["%s has at most %s left on your target"] = "A %s le quedan como máximo %s en tu objetivo"
L["%s has exactly %s left on your target"] = "A %s le quedan exactamente %s en tu objetivo"
L["%s does not have exactly %s left on your target"] = "A %s no le quedan exactamente %s en tu objetivo"
L["%s is ready in more than %s"] = "A %s le faltan más de %s para estar disponible"
L["%s is ready in %s or more"] = "A %s le faltan al menos %s para estar disponible"
L["%s is ready in less than %s"] = "A %s le faltan menos de %s para estar disponible"
L["%s is ready in %s or less"] = "A %s le faltan como máximo %s para estar disponible"
L["%s is ready in exactly %s"] = "A %s le faltan exactamente %s para estar disponible"
L["%s is not ready in exactly %s"] = "A %s no le faltan exactamente %s para estar disponible"
L["The cooldown of %s is longer than %s"] = "La reutilización de %s dura más de %s"
L["The cooldown of %s is %s or longer"] = "La reutilización de %s dura al menos %s"
L["The cooldown of %s is shorter than %s"] = "La reutilización de %s dura menos de %s"
L["The cooldown of %s is %s or shorter"] = "La reutilización de %s dura como máximo %s"
L["The cooldown of %s is exactly %s"] = "La reutilización de %s dura exactamente %s"
L["The cooldown of %s is not exactly %s"] = "La reutilización de %s no dura exactamente %s"
L["%s takes more than %s to cast"] = "%s tarda más de %s en lanzarse"
L["%s takes at least %s to cast"] = "%s tarda al menos %s en lanzarse"
L["%s takes less than %s to cast"] = "%s tarda menos de %s en lanzarse"
L["%s takes at most %s to cast"] = "%s tarda como máximo %s en lanzarse"
L["%s takes exactly %s to cast"] = "%s tarda exactamente %s en lanzarse"
L["%s does not take exactly %s to cast"] = "%s no tarda exactamente %s en lanzarse"
L["You last used %s more than %s ago"] = "Último uso de %s: hace más de %s"
L["You last used %s at least %s ago"] = "Último uso de %s: hace al menos %s"
L["You last used %s less than %s ago"] = "Último uso de %s: hace menos de %s"
L["You last used %s at most %s ago"] = "Último uso de %s: hace como máximo %s"
L["You last used %s exactly %s ago"] = "Último uso de %s: hace exactamente %s"
L["You did not last use %s exactly %s ago"] = "Último uso de %s: no hace exactamente %s"
L["The talent %s has more than %s |4rank:ranks;"] = "El talento %s tiene más de %s |4rango:rangos;"
L["The talent %s has at least %s |4rank:ranks;"] = "El talento %s tiene al menos %s |4rango:rangos;"
L["The talent %s has less than %s |4rank:ranks;"] = "El talento %s tiene menos de %s |4rango:rangos;"
L["The talent %s has at most %s |4rank:ranks;"] = "El talento %s tiene como máximo %s |4rango:rangos;"
L["The talent %s has exactly %s |4rank:ranks;"] = "El talento %s tiene exactamente %s |4rango:rangos;"
L["The talent %s does not have exactly %s |4rank:ranks;"] = "El talento %s no tiene exactamente %s |4rango:rangos;"
L["%s is on more than %s |4enemy:enemies;"] = "%s está en más de %s |4enemigo:enemigos;"
L["%s is on at least %s |4enemy:enemies;"] = "%s está en al menos %s |4enemigo:enemigos;"
L["%s is on less than %s |4enemy:enemies;"] = "%s está en menos de %s |4enemigo:enemigos;"
L["%s is on at most %s |4enemy:enemies;"] = "%s está en como máximo %s |4enemigo:enemigos;"
L["%s is on exactly %s |4enemy:enemies;"] = "%s está en exactamente %s |4enemigo:enemigos;"
L["%s is not on exactly %s |4enemy:enemies;"] = "%s no está en exactamente %s |4enemigo:enemigos;"
L["You face more than %s |4enemy:enemies;"] = "Hay más de %s |4enemigo:enemigos;"
L["You face at least %s |4enemy:enemies;"] = "Hay al menos %s |4enemigo:enemigos;"
L["You face less than %s |4enemy:enemies;"] = "Hay menos de %s |4enemigo:enemigos;"
L["You face at most %s |4enemy:enemies;"] = "Hay como máximo %s |4enemigo:enemigos;"
L["You face exactly %s |4enemy:enemies;"] = "Hay exactamente %s |4enemigo:enemigos;"
L["You do not face exactly %s |4enemy:enemies;"] = "No hay exactamente %s |4enemigo:enemigos;"
L["The fight ends in more than %s"] = "Al combate le quedan más de %s"
L["The fight ends in %s or more"] = "Al combate le quedan al menos %s"
L["The fight ends in less than %s"] = "Al combate le quedan menos de %s"
L["The fight ends in %s or less"] = "Al combate le quedan como máximo %s"
L["The fight ends in exactly %s"] = "Al combate le quedan exactamente %s"
L["The fight does not end in exactly %s"] = "Al combate no le quedan exactamente %s"
L["You have been in combat for more than %s"] = "Llevas más de %s en combate"
L["You have been in combat for %s or more"] = "Llevas al menos %s en combate"
L["You have been in combat for less than %s"] = "Llevas menos de %s en combate"
L["You have been in combat for %s or less"] = "Llevas como máximo %s en combate"
L["You have been in combat for exactly %s"] = "Llevas exactamente %s en combate"
L["You have not been in combat for exactly %s"] = "No llevas exactamente %s en combate"
L["The global cooldown ends in more than %s"] = "A la reutilización global le quedan más de %s"
L["The global cooldown ends in %s or more"] = "A la reutilización global le quedan al menos %s"
L["The global cooldown ends in less than %s"] = "A la reutilización global le quedan menos de %s"
L["The global cooldown ends in %s or less"] = "A la reutilización global le quedan como máximo %s"
L["The global cooldown ends in exactly %s"] = "A la reutilización global le quedan exactamente %s"
L["The global cooldown does not end in exactly %s"] = "A la reutilización global no le quedan exactamente %s"
L["Your target dies in more than %s"] = "A tu objetivo le quedan más de %s de vida"
L["Your target dies in %s or more"] = "A tu objetivo le quedan al menos %s de vida"
L["Your target dies in less than %s"] = "A tu objetivo le quedan menos de %s de vida"
L["Your target dies in %s or less"] = "A tu objetivo le quedan como máximo %s de vida"
L["Your target dies in exactly %s"] = "A tu objetivo le quedan exactamente %s de vida"
L["Your target does not die in exactly %s"] = "A tu objetivo no le quedan exactamente %s de vida"
L["%s is up"] = "Tienes %s"
L["%s is not up"] = "No tienes %s"
L["%s is on your target"] = "Tu objetivo tiene %s"
L["%s is not on your target"] = "Tu objetivo no tiene %s"
L["%s is off cooldown"] = "%s no está en reutilización"
L["%s is on cooldown"] = "%s está en reutilización"
L["You know %s"] = "Conoces %s"
L["You do not know %s"] = "No conoces %s"
L["You have %s"] = "Tienes %s"
L["You do not have %s"] = "No tienes %s"
L["The window %s is closed"] = "La ventana %s está cerrada"
L["The window %s is open"] = "La ventana %s está abierta"
L["Your pet is out"] = "Tu mascota está contigo"
L["Your pet is not out"] = "Tu mascota no está contigo"
L["%s is out"] = "%s está contigo"
L["%s is not out"] = "%s no está contigo"
L["Stacks"] = "Acumulaciones"
L["Its stacks now; 0 while it is not up."] = "Sus acumulaciones ahora; 0 mientras no esté activo."
L["Max Stacks"] = "Acumulaciones máximas"
L["The most stacks it can have."] = "Las acumulaciones que puede tener como máximo."
L["Ticks Done"] = "Tics hechos"
L["How many times it has ticked."] = "Cuántos tics ha hecho ya."
L["Ticks Left"] = "Tics restantes"
L["How many ticks are still to come."] = "Cuántos tics le quedan."
L["Tick Time"] = "Tiempo entre tics"
L["The time between two ticks."] = "El tiempo que pasa entre dos tics."
L["Is Up"] = "Activo"
L["Yes while it is up."] = "Sí mientras esté activo."
L["Is Not Up"] = "No activo"
L["Yes while it is not up."] = "Sí mientras no esté activo."
L["Ticking"] = "Haciendo tics"
L["Yes while it is up, the same as Is Up."] = "Sí mientras esté activo, igual que Activo."
L["Refreshable"] = "Renovable"
L["Yes when it is not up, or has less than 30 percent of its duration left."] =
    "Sí cuando no está activo o le queda menos del 30 por ciento de su duración."
L["%s can be refreshed"] = "Ya puedes renovar %s"
L["%s cannot be refreshed yet"] = "Aún no puedes renovar %s"
L["At Max Stacks"] = "Con acumulaciones máximas"
L["Yes while it has the most stacks it can have."] = "Sí mientras tenga todas las acumulaciones posibles."
L["%s has all its stacks"] = "%s tiene todas sus acumulaciones"
L["%s does not have all its stacks"] = "%s no tiene todas sus acumulaciones"
L["Stack Percent"] = "Porcentaje de acumulaciones"
L["Its stacks as a share of the most it can have."] = "Sus acumulaciones como parte del máximo posible."
L["Value"] = "Valor"
L["The number the effect carries; 0 while it is not up."] =
    "El número que lleva el efecto; 0 mientras no esté activo."
L["Value of All Stacks"] = "Valor de todas las acumulaciones"
L["Its value times its stacks."] = "Su valor multiplicado por sus acumulaciones."
L["Time Left"] = "Tiempo restante"
L["The time until it ends; 0 while it is not up."] = "El tiempo hasta que termina; 0 mientras no esté activo."
L["Duration"] = "Duración"
L["How long it lasts in full."] = "Cuánto dura en total."
L["Time to Refreshable"] = "Tiempo hasta renovable"
L["The time until less than 30 percent of its duration is left."] =
    "El tiempo hasta que le quede menos del 30 por ciento de su duración."
L["Time to Next Tick"] = "Tiempo hasta el siguiente tic"
L["The time until it ticks again; 3600 while it is not up."] =
    "El tiempo hasta que vuelva a hacer un tic; 3600 mientras no esté activo."
L["Yes while it is on your target."] = "Sí mientras esté en tu objetivo."
L["Yes while it is not on your target."] = "Sí mientras no esté en tu objetivo."
L["The time until it ticks again; 0 while it is not up."] =
    "El tiempo hasta que vuelva a hacer un tic; 0 mientras no esté activo."
L["Full Duration"] = "Duración completa"
L["How long a fresh one lasts."] = "Cuánto dura uno recién aplicado."
L["Damage Multiplier"] = "Multiplicador de daño"
L["How much your bonuses raised its damage when you applied it; 0 while it is not up."] =
    "Cuánto aumentaron tus bonificaciones su daño al aplicarlo; 0 mientras no esté activo."
L["Charges"] = "Cargas"
L["The charges you have now."] = "Las cargas que tienes ahora."
L["Max Charges"] = "Cargas máximas"
L["The most charges it can hold."] = "Las cargas que puede tener como máximo."
L["Recharge Time"] = "Tiempo de recarga"
L["How long one charge takes to come back."] = "Cuánto tarda en volver una carga."
L["Time to Max Charges"] = "Tiempo hasta cargas máximas"
L["The time until every charge is back."] = "El tiempo hasta que vuelvan todas las cargas."
L["Charges with Progress"] = "Cargas con progreso"
L["The charges you have, plus how much of the next one is back, such as 1.5."] =
    "Las cargas que tienes más lo que ya ha vuelto de la siguiente, por ejemplo 1.5."
L["Ready"] = "Disponible"
L["Yes when it is off cooldown, or when you do not know it; no while it is switched off."] =
    "Sí cuando no está en reutilización o cuando no la conoces; no mientras esté desactivada."
L["Expected Time Left"] = "Tiempo restante previsto"
L["The time until it is ready, at the speed its cooldown has run so far."] =
    "El tiempo hasta que esté disponible, al ritmo que ha llevado su reutilización."
L["Expected Length"] = "Duración prevista"
L["How long its cooldown lasts, at the speed it has run so far."] =
    "Cuánto dura su reutilización, al ritmo que ha llevado hasta ahora."
L["Cooldown Length"] = "Duración de la reutilización"
L["How long its cooldown lasts in full."] = "Cuánto dura su reutilización en total."
L["Known"] = "Aprendida"
L["Yes when you have learned it."] = "Sí cuando la has aprendido."
L["Owned"] = "En tu poder"
L["Yes when you have it and can use it."] = "Sí cuando lo tienes y puedes usarlo."
L["Cast Time"] = "Tiempo de lanzamiento"
L["How long it takes to cast; 0 when it is instant."] = "Cuánto tarda en lanzarse; 0 cuando es instantánea."
L["%s is instant"] = "%s es de lanzamiento instantáneo"
L["%s is not instant"] = "%s no es de lanzamiento instantáneo"
L["Time to Die"] = "Tiempo hasta morir"
L["The time until your target dies, as estimated; 3600 while nothing is known."] =
    "El tiempo estimado hasta que muera tu objetivo; 3600 mientras no se sepa nada."
L["Yes when this is true of your target."] = "Sí cuando esto se cumple en tu objetivo."
L["Health"] = "Salud"
L["Its health from 0 to 100, as estimated."] = "Su salud estimada, de 0 a 100."
L["Max Health"] = "Salud máxima"
L["Always 100: the game hides the real number."] = "Siempre 100: el juego oculta el número real."
L["Health Percent"] = "Porcentaje de salud"
L["Its health as a percentage of its full health."] = "Su salud como porcentaje de su salud máxima."
L["%s was your last cast"] = "%s fue tu último lanzamiento"
L["%s was not your last cast"] = "%s no fue tu último lanzamiento"
L["Out"] = "Presente"
L["Yes while your pet is out."] = "Sí mientras tu mascota esté contigo."
L["Length"] = "Duración total"
L["How long your global cooldown lasts now."] = "Cuánto dura ahora tu reutilización global."
L["One Pet Is Out"] = "Una mascota está presente"
L["Yes while the pet of that name is out."] = "Sí mientras la mascota de ese nombre esté contigo."
L["Buff"] = "Beneficio"
L["An effect on you."] = "Un efecto que tienes tú."
L["Cast by You"] = "Lanzado por ti"
L["Yes when you cast it."] = "Sí cuando lo lanzaste tú."
L["%s was cast by you"] = "%s es un efecto tuyo"
L["%s was not cast by you"] = "%s no es un efecto tuyo"
L["Can Trigger"] = "Puede activarse"
L["Yes when enough time has passed for it to trigger again."] =
    "Sí cuando ha pasado tiempo suficiente para que vuelva a activarse."
L["%s can trigger again"] = "%s puede volver a activarse"
L["%s cannot trigger again yet"] = "%s aún no puede volver a activarse"
L["Time to Next Trigger"] = "Tiempo hasta la siguiente activación"
L["The time until it can trigger again."] = "El tiempo hasta que pueda volver a activarse."
L["Cooldown Left"] = "Reutilización restante"
L["The time until the ability of the same name is ready."] =
    "El tiempo hasta que esté disponible la habilidad del mismo nombre."
L["Last Gained"] = "Último inicio"
L["When you last gained it, counted from the start of combat."] =
    "Cuándo lo obtuviste por última vez, contado desde el inicio del combate."
L["Last Ended"] = "Último final"
L["When it last ended, counted from the start of combat."] =
    "Cuándo terminó por última vez, contado desde el inicio del combate."
L["Debuff"] = "Perjuicio"
L["An effect on your target."] = "Un efecto en tu objetivo."
L["Damage over Time"] = "Daño en el tiempo"
L["An effect on your target, the same as Debuff."] = "Un efecto en tu objetivo, igual que Perjuicio."
L["Enemies with Debuff"] = "Enemigos con perjuicio"
L["How many enemies have your effect on them."] = "Cuántos enemigos tienen tu efecto."
L["Cooldown"] = "Reutilización"
L["When an ability is ready again."] = "Cuándo vuelve a estar disponible una habilidad."
L["The time until it is ready; 0 when it is."] = "El tiempo hasta que esté disponible; 0 cuando ya lo está."
L["Ability"] = "Habilidad"
L["One of your abilities: what it costs, how long it takes, and whether you can use it."] =
    "Una de tus habilidades: qué cuesta, cuánto tarda y si puedes usarla."
L["Switched Off"] = "Desactivada"
L["Yes when it is switched off in the options or by a toggle."] =
    "Sí cuando está desactivada en las opciones o por un interruptor."
L["%s is switched off"] = "La habilidad %s está desactivada"
L["%s is not switched off"] = "La habilidad %s no está desactivada"
L["Ready to Use"] = "Se puede usar"
L["Yes when you can use it now; one that costs energy or focus counts when it will be ready within the forecast."] =
    "Sí cuando puedes usarla ahora; si cuesta energía o enfoque, también cuenta cuando vaya a estar disponible dentro de la previsión."
L["%s is usable soon enough"] = "%s se puede usar a tiempo"
L["%s is not usable soon enough"] = "%s no se puede usar a tiempo"
L["In Range"] = "Al alcance"
L["Yes when your target is in its range, or it has none."] =
    "Sí cuando tu objetivo está a su alcance o la habilidad no tiene alcance."
L["Your target is in range of %s"] = "Tu objetivo está al alcance de %s"
L["Your target is out of range of %s"] = "Tu objetivo está fuera del alcance de %s"
L["In Flight"] = "En vuelo"
L["Yes while it is on its way to your target."] = "Sí mientras va de camino a tu objetivo."
L["%s is on its way to your target"] = "%s va de camino a tu objetivo"
L["%s is not on its way to your target"] = "%s no va de camino a tu objetivo"
L["Being Used"] = "En uso"
L["Yes while you cast it, and until the global cooldown it started ends."] =
    "Sí mientras la lanzas y hasta que termina la reutilización global que inició."
L["You are using %s"] = "Estás usando %s"
L["You are not using %s"] = "No estás usando %s"
L["Being Channeled"] = "Canalizándose"
L["Yes while you channel it."] = "Sí mientras la canalizas."
L["You are channeling %s"] = "Estás canalizando %s"
L["You are not channeling %s"] = "No estás canalizando %s"
L["Cost"] = "Coste"
L["What it costs you now."] = "Lo que te cuesta ahora."
L["Cost as a Negative"] = "Coste en negativo"
L["Its cost as a number below 0."] = "Su coste como un número por debajo de 0."
L["Damage"] = "Daño"
L["The damage the class module gives it; 1 when it gives none."] =
    "El daño que le da el módulo de clase; 1 si no le da ninguno."
L["Critical Strike Chance"] = "Probabilidad de golpe crítico"
L["The chance that it strikes critically."] = "La probabilidad de que dé un golpe crítico."
L["Time to Use"] = "Tiempo de uso"
L["Its cast time or its global cooldown, whichever is longer."] =
    "Su tiempo de lanzamiento o su reutilización global, lo que dure más."
L["Time Until Used"] = "Tiempo hasta terminar el uso"
L["The time until its cast and its global cooldown are over; 0 while you do not use it."] =
    "El tiempo hasta que acaben su lanzamiento y su reutilización global; 0 mientras no la uses."
L["Channel Time Left"] = "Canalización restante"
L["The time until your channel of it ends; 0 while you do not channel it."] =
    "El tiempo hasta que termine tu canalización; 0 mientras no la canalices."
L["Travel Time"] = "Tiempo de vuelo"
L["How long it flies to your target."] = "Cuánto tarda en volar hasta tu objetivo."
L["Time to Hit"] = "Tiempo hasta el impacto"
L["The time until it reaches your target; 0 while it is not in flight."] =
    "El tiempo hasta que llegue a tu objetivo; 0 mientras no esté en vuelo."
L["Effect Time Left"] = "Tiempo restante del efecto"
L["The time its effect has left on your target."] = "El tiempo que le queda a su efecto en tu objetivo."
L["Global Cooldown"] = "Reutilización global"
L["The global cooldown it starts."] = "La reutilización global que inicia."
L["Time to Ready"] = "Tiempo hasta poder usarla"
L["The time until you can use it, waiting for its cost too; 999 when you cannot."] =
    "El tiempo hasta que puedas usarla, contando también su coste; 999 si no puedes."
L["The time until its cooldown ends."] = "El tiempo hasta que termine su reutilización."
L["Time Since Use"] = "Tiempo desde el uso"
L["The time since you last used it."] = "El tiempo desde que la usaste por última vez."
L["Last Used"] = "Último uso"
L["When you last used it, counted from the start of combat."] =
    "Cuándo la usaste por última vez, contado desde el inicio del combate."
L["Talent"] = "Talento"
L["One of your talents."] = "Uno de tus talentos."
L["Taken"] = "Elegido"
L["Yes when you have at least one point in it."] = "Sí cuando tienes al menos un punto en él."
L["You have the talent %s"] = "Tienes el talento %s"
L["You do not have the talent %s"] = "No tienes el talento %s"
L["Rank"] = "Rango"
L["Your points in it; 0 when you have none."] = "Tus puntos en él; 0 cuando no tienes ninguno."
L["Setting"] = "Ajuste"
L["An option of your specialization, as you set it."] = "Una opción de tu especialización, tal como la has puesto."
L["Variable"] = "Variable"
L["A value this priority works out itself, in its Set Variable entries."] =
    "Un valor que calcula la propia prioridad, en sus entradas Definir variable."
L["Toggle"] = "Interruptor"
L["One of the Hekili switches, such as Cooldowns."] = "Uno de los interruptores de Hekili, como Reutilizaciones."
L["Rotation Window"] = "Ventana de rotación"
L["A stretch of time the priority opens and closes itself, with steps in order."] =
    "Un periodo que la propia prioridad abre y cierra, con pasos en orden."
L["Open"] = "Abierta"
L["Yes while it is open."] = "Sí mientras esté abierta."
L["Closed"] = "Cerrada"
L["Yes while it is closed."] = "Sí mientras esté cerrada."
L["Finished"] = "Terminada"
L["Yes when it is open and all its steps are done."] = "Sí cuando está abierta y todos sus pasos están hechos."
L["The window %s is finished"] = "La ventana %s está terminada"
L["The window %s is not finished"] = "La ventana %s no está terminada"
L["The time until it closes; 0 while it is closed."] = "El tiempo hasta que se cierre; 0 mientras esté cerrada."
L["Time Open"] = "Tiempo abierta"
L["How long it has been open."] = "Cuánto tiempo lleva abierta."
L["Step"] = "Paso"
L["The number of the step that comes next; 0 while it is closed."] =
    "El número del paso que viene ahora; 0 mientras esté cerrada."
L["Next Step"] = "Siguiente paso"
L["Yes when this ability is the step that comes next."] = "Sí cuando esta habilidad es el paso que viene ahora."
L["%2$s is next in the window %1$s"] = "%2$s es el siguiente paso de la ventana %1$s"
L["%2$s is not next in the window %1$s"] = "%2$s no es el siguiente paso de la ventana %1$s"
L["Last Ability"] = "Última habilidad"
L["Yes when this was the last ability you used. With a number, so many uses back: 1 is the last."] =
    "Sí cuando esta fue la última habilidad que usaste. Con un número, tantos usos atrás: 1 es la última."
L["Last on Global Cooldown"] = "Última con GCD"
L["The same as Last Ability, counting only abilities on the global cooldown."] =
    "Igual que Última habilidad, pero solo cuenta las habilidades con reutilización global."
L["%s was your last cast on the global cooldown"] = "%s fue tu último lanzamiento con reutilización global"
L["%s was not your last cast on the global cooldown"] = "%s no fue tu último lanzamiento con reutilización global"
L["Last off Global Cooldown"] = "Última sin GCD"
L["The same as Last Ability, counting only abilities off the global cooldown."] =
    "Igual que Última habilidad, pero solo cuenta las habilidades sin reutilización global."
L["%s was your last cast off the global cooldown"] = "%s fue tu último lanzamiento sin reutilización global"
L["%s was not your last cast off the global cooldown"] = "%s no fue tu último lanzamiento sin reutilización global"
L["Target"] = "Objetivo"
L["The enemy you have targeted."] = "El enemigo que tienes como objetivo."
L["Exists"] = "Existe"
L["Yes when you have a target."] = "Sí cuando tienes un objetivo."
L["You have a target"] = "Tienes un objetivo"
L["You have no target"] = "No tienes objetivo"
L["Close By"] = "Cerca"
L["Yes when your target is within about 8 yd, or when its distance is not known."] =
    "Sí cuando tu objetivo está a unos 8 m o menos, o cuando no se conoce su distancia."
L["Your target is close by"] = "Tu objetivo está cerca"
L["Your target is not close by"] = "Tu objetivo no está cerca"
L["Casting"] = "Lanzando"
L["Yes while your target casts a spell you can interrupt."] =
    "Sí mientras tu objetivo lanza un hechizo que puedes interrumpir."
L["Your target is casting a spell you can interrupt"] = "Tu objetivo lanza un hechizo que puedes interrumpir"
L["Your target is not casting a spell you can interrupt"] = "Tu objetivo no lanza un hechizo que puedas interrumpir"
L["Moving"] = "En movimiento"
L["Yes while your target moves; no in combat, where the game hides it."] =
    "Sí mientras tu objetivo se mueve; no en combate, porque el juego lo oculta."
L["Your target is moving"] = "Tu objetivo se mueve"
L["Your target is not moving"] = "Tu objetivo no se mueve"
L["Time to Die Known"] = "Tiempo hasta morir conocido"
L["Yes when there is an estimate of when your target dies."] =
    "Sí cuando hay una estimación de cuándo morirá tu objetivo."
L["It is known when your target dies"] = "Se sabe cuándo morirá tu objetivo"
L["It is not known when your target dies"] = "No se sabe cuándo morirá tu objetivo"
L["Targets You"] = "Te tiene como objetivo"
L["Yes while your target has you as its target."] = "Sí mientras tu objetivo te tenga como objetivo."
L["Your target is targeting you"] = "Tu objetivo te tiene como objetivo"
L["Your target is not targeting you"] = "Tu objetivo no te tiene como objetivo"
L["Is a Boss"] = "Es un jefe"
L["Your target is a boss"] = "Tu objetivo es un jefe"
L["Your target is not a boss"] = "Tu objetivo no es un jefe"
L["Is Not a Boss"] = "No es un jefe"
L["Yes when your target is not a boss."] = "Sí cuando tu objetivo no es un jefe."
L["Is Dead"] = "Está muerto"
L["Your target is dead"] = "Tu objetivo está muerto"
L["Your target is not dead"] = "Tu objetivo no está muerto"
L["Is a Training Dummy"] = "Es un muñeco de entrenamiento"
L["Your target is a training dummy"] = "Tu objetivo es un muñeco de entrenamiento"
L["Your target is not a training dummy"] = "Tu objetivo no es un muñeco de entrenamiento"
L["Is a Player"] = "Es un jugador"
L["Your target is a player"] = "Tu objetivo es un jugador"
L["Your target is not a player"] = "Tu objetivo no es un jugador"
L["Is Friendly"] = "Es amistoso"
L["Your target is friendly"] = "Tu objetivo es amistoso"
L["Your target is not friendly"] = "Tu objetivo no es amistoso"
L["Is in Your Party"] = "Está en tu grupo"
L["Your target is in your party"] = "Tu objetivo está en tu grupo"
L["Your target is not in your party"] = "Tu objetivo no está en tu grupo"
L["Is in Your Raid"] = "Está en tu banda"
L["Your target is in your raid"] = "Tu objetivo está en tu banda"
L["Your target is not in your raid"] = "Tu objetivo no está en tu banda"
L["Is a Demon"] = "Es un demonio"
L["Your target is a demon"] = "Tu objetivo es un demonio"
L["Your target is not a demon"] = "Tu objetivo no es un demonio"
L["Is Undead"] = "Es un no-muerto"
L["Your target is undead"] = "Tu objetivo es un no-muerto"
L["Your target is not undead"] = "Tu objetivo no es un no-muerto"
L["Creature Type"] = "Tipo de criatura"
L["What your target is, as a word such as 'beast'; 'unknown' while the game hides it."] =
    "Qué es tu objetivo, con una palabra como 'beast'; 'unknown' mientras el juego lo oculte."
L["Class"] = "Clase"
L["The class of your target, when it is a player."] = "La clase de tu objetivo, cuando es un jugador."
L["Level"] = "Nivel"
L["The level of your target."] = "El nivel de tu objetivo."
L["Other Enemies"] = "Otros enemigos"
L["How many enemies there are besides your target."] = "Cuántos enemigos hay además de tu objetivo."
L["NPC ID"] = "ID de PNJ"
L["The number the game knows this kind of enemy by."] = "El número con el que el juego conoce a este tipo de enemigo."
L["Distance"] = "Distancia"
L["About how many yards away your target is: the middle of the measured range."] =
    "A cuántos metros está más o menos tu objetivo: el centro del intervalo medido."
L["Nearest Distance"] = "Distancia mínima"
L["Your target is at least this many yards away."] = "Tu objetivo está al menos a estos metros."
L["Farthest Distance"] = "Distancia máxima"
L["Your target is at most this many yards away."] = "Tu objetivo está como máximo a estos metros."
L["Within %s"] = "A %s o menos"
L["Yes when your target is at most this many yards away, or when its distance is not known."] =
    "Sí cuando tu objetivo está como máximo a estos metros, o cuando no se conoce su distancia."
L["Your target is within %s yd"] = "Tu objetivo está a %s m o menos"
L["Your target may be farther than %s yd"] = "Puede que tu objetivo esté a más de %s m"
L["Outside %s"] = "A %s o más"
L["Yes when your target is at least this many yards away, or when its distance is not known."] =
    "Sí cuando tu objetivo está al menos a estos metros, o cuando no se conoce su distancia."
L["Your target is %s yd away or more"] = "Tu objetivo está a %s m o más"
L["Your target may be closer than %s yd"] = "Puede que tu objetivo esté a menos de %s m"
L["From %s to %s Away"] = "De %s a %s de distancia"
L["Yes when your target is this many yards away, or when its distance is not known."] =
    "Sí cuando tu objetivo está a estos metros, o cuando no se conoce su distancia."
L["Your target is %s to %s yd away"] = "Tu objetivo está a entre %s y %s m"
L["Your target may be closer than %s yd or farther than %s yd"] =
    "Puede que tu objetivo esté a menos de %s m o a más de %s m"
L["Time to %s%% Health"] = "Tiempo hasta %s%% de salud"
L["The time until the health of your target falls this low, as estimated."] =
    "El tiempo estimado hasta que la salud de tu objetivo baje a este valor."
L["Effect on It"] = "Efecto en él"
L["Pet"] = "Mascota"
L["Your pet, or one of your pets by its name."] = "Tu mascota, o una de tus mascotas por su nombre."
L["Alive"] = "Viva"
L["Yes while your pet is out and alive."] = "Sí mientras tu mascota esté contigo y viva."
L["Your pet is alive"] = "Tu mascota está viva"
L["Your pet is not alive"] = "Tu mascota no está viva"
L["Dead"] = "Muerta"
L["Yes while your pet is dead."] = "Sí mientras tu mascota esté muerta."
L["Your pet is dead"] = "Tu mascota está muerta"
L["Your pet is not dead"] = "Tu mascota no está muerta"
L["Mana"] = "Maná"
L["The mana your pet has."] = "El maná que tiene tu mascota."
L["Rage"] = "Ira"
L["The rage your pet has."] = "La ira que tiene tu mascota."
L["Pet Focus"] = "Enfoque de la mascota"
L["The focus your pet has."] = "El enfoque que tiene tu mascota."
L["Energy"] = "Energía"
L["The energy your pet has."] = "La energía que tiene tu mascota."
L["One Pet Is Not Out"] = "Una mascota no está presente"
L["Yes while the pet of that name is not out."] = "Sí mientras la mascota de ese nombre no esté contigo."
L["Time Left for One Pet"] = "Tiempo restante de una mascota"
L["The time until the pet of that name leaves."] = "El tiempo hasta que la mascota de ese nombre se vaya."
L["Count of One Pet"] = "Número de una mascota"
L["How many pets of that name are out."] = "Cuántas mascotas de ese nombre están contigo."
L["The short cooldown most abilities share."] = "La breve reutilización que comparten la mayoría de las habilidades."
L["The time until your global cooldown ends; 0 when it is over."] =
    "El tiempo hasta que termine tu reutilización global; 0 cuando ya ha terminado."
L["The global cooldown is over"] = "La reutilización global ha terminado"
L["The global cooldown is not over"] = "La reutilización global no ha terminado"
L["For This Entry"] = "Para esta entrada"
L["How long the global cooldown of this entry's ability lasts."] =
    "Cuánto dura la reutilización global de la habilidad de esta entrada."
L["Enemies"] = "Enemigos"
L["How many enemies you fight now. The modes for one target count 1; AoE counts at least 3, or your specialization's own number."] =
    "Contra cuántos enemigos luchas ahora. Los modos para un solo objetivo cuentan 1; AoE cuenta al menos 3, o el número propio de tu especialización."
L["Combat Time"] = "Tiempo en combate"
L["The time since combat started; 0 out of combat."] = "El tiempo desde que empezó el combate; 0 fuera de combate."
L["You are not in combat"] = "No estás en combate"
L["You are in combat"] = "Estás en combate"
L["Fight Time Left"] = "Tiempo restante del combate"
L["The time until the fight ends, as estimated; a very high number while nothing is known."] =
    "El tiempo estimado hasta que termine el combate; un número muy alto mientras no se sepa nada."
L["Fight Time Left Known"] = "Tiempo restante del combate conocido"
L["Yes when there is an estimate of when the fight ends."] =
    "Sí cuando hay una estimación de cuándo terminará el combate."
L["It is known when the fight ends"] = "Se sabe cuándo terminará el combate"
L["It is not known when the fight ends"] = "No se sabe cuándo terminará el combate"
L["You Are Moving"] = "Te estás moviendo"
L["Yes while your character moves."] = "Sí mientras tu personaje se mueve."
L["You are moving"] = "Te estás moviendo"
L["You are standing still"] = "Estás quieto"
L["Amount"] = "Cantidad"
L["The best guess of what you have now. The game hides most resources."] =
    "La mejor estimación de lo que tienes ahora. El juego oculta la mayoría de los recursos."
L["Percent"] = "Porcentaje"
L["The best guess of what you have, as a percentage of your maximum."] =
    "La mejor estimación de lo que tienes, como porcentaje de tu máximo."
L["One of your resources. The game hides most of them, so there is a lowest, a highest and a best guess."] =
    "Uno de tus recursos. El juego oculta la mayoría, así que hay un valor mínimo, uno máximo y una mejor estimación."
L["Lowest Amount"] = "Cantidad mínima"
L["The least you can have now. Test this one before you spend, so the ability never comes up short."] =
    "Lo mínimo que puedes tener ahora. Comprueba este valor antes de gastar, para que nunca te falte para la habilidad."
L["Highest Amount"] = "Cantidad máxima"
L["The most you can have now. Test this one before you gain, so nothing goes to waste."] =
    "Lo máximo que puedes tener ahora. Comprueba este valor antes de ganar, para no desperdiciar nada."
L["Maximum"] = "Máximo"
L["The most you can hold."] = "Lo máximo que puedes tener."
L["Missing"] = "Que falta"
L["How much is missing to your maximum, by the best guess."] =
    "Cuánto falta para tu máximo, según la mejor estimación."
L["Regeneration"] = "Regeneración"
L["How much you regenerate per second."] = "Cuánto regeneras por segundo."
L["Lowest Percent"] = "Porcentaje mínimo"
L["The least you can have now, as a percentage of your maximum."] =
    "Lo mínimo que puedes tener ahora, como porcentaje de tu máximo."
L["Highest Percent"] = "Porcentaje máximo"
L["The most you can have now, as a percentage of your maximum."] =
    "Lo máximo que puedes tener ahora, como porcentaje de tu máximo."
L["Percent Missing"] = "Porcentaje que falta"
L["How much is missing, as a percentage of your maximum."] = "Cuánto falta, como porcentaje de tu máximo."
L["Is Known"] = "Se conoce"
L["Yes while its value can be read. Health counts as full while it cannot."] =
    "Sí mientras se pueda leer su valor. Mientras no se pueda, la salud cuenta como llena."
L["The value of %s is known"] = "Se conoce el valor de %s"
L["The value of %s is not known"] = "No se conoce el valor de %s"
L["Time to Maximum"] = "Tiempo hasta el máximo"
L["The time until you are at your maximum."] = "El tiempo hasta que llegues a tu máximo."
L["Time to %s"] = "Tiempo hasta %s"
L["The time until you have this much."] = "El tiempo hasta que tengas esta cantidad."
L["Totems"] = "Tótems"
L["Fire Totem"] = "Tótem de Fuego"
L["Yes while your fire totem stands."] = "Sí mientras tu tótem de Fuego esté en pie."
L["Your fire totem is up"] = "Tu tótem de Fuego está en pie"
L["Your fire totem is not up"] = "Tu tótem de Fuego no está en pie"
L["Fire Totem Time Left"] = "Tiempo restante del tótem de Fuego"
L["The time until your fire totem is gone."] = "El tiempo hasta que desaparezca tu tótem de Fuego."
L["Earth Totem"] = "Tótem de Tierra"
L["Yes while your earth totem stands."] = "Sí mientras tu tótem de Tierra esté en pie."
L["Your earth totem is up"] = "Tu tótem de Tierra está en pie"
L["Your earth totem is not up"] = "Tu tótem de Tierra no está en pie"
L["Earth Totem Time Left"] = "Tiempo restante del tótem de Tierra"
L["The time until your earth totem is gone."] = "El tiempo hasta que desaparezca tu tótem de Tierra."
L["Water Totem"] = "Tótem de Agua"
L["Yes while your water totem stands."] = "Sí mientras tu tótem de Agua esté en pie."
L["Your water totem is up"] = "Tu tótem de Agua está en pie"
L["Your water totem is not up"] = "Tu tótem de Agua no está en pie"
L["Water Totem Time Left"] = "Tiempo restante del tótem de Agua"
L["The time until your water totem is gone."] = "El tiempo hasta que desaparezca tu tótem de Agua."
L["Air Totem"] = "Tótem de Aire"
L["Yes while your air totem stands."] = "Sí mientras tu tótem de Aire esté en pie."
L["Your air totem is up"] = "Tu tótem de Aire está en pie"
L["Your air totem is not up"] = "Tu tótem de Aire no está en pie"
L["Air Totem Time Left"] = "Tiempo restante del tótem de Aire"
L["The time until your air totem is gone."] = "El tiempo hasta que desaparezca tu tótem de Aire."
L["Your totems, one of each element."] = "Tus tótems, uno de cada elemento."
L["Main Hand Speed"] = "Velocidad de la mano principal"
L["The time between two swings of your main hand."] = "El tiempo entre dos golpes de tu mano principal."
L["Weapon Swings"] = "Golpes de arma"
L["Off Hand Speed"] = "Velocidad de la mano secundaria"
L["The time between two swings of your off hand; 0 with no weapon there."] =
    "El tiempo entre dos golpes de tu mano secundaria; 0 si no llevas un arma en ella."
L["The time until your channel ends; 0 while you do not channel."] =
    "El tiempo hasta que termine tu canalización; 0 mientras no canalices."
L["Own Effect Refreshable"] = "Efecto propio renovable"
L["Yes when the effect of this entry's ability is not up, or has less than 30 percent of its duration left."] =
    "Sí cuando el efecto de la habilidad de esta entrada no está activo o le queda menos del 30 por ciento de su duración."
L["Own Effect Time Left"] = "Tiempo restante del efecto propio"
L["The time until the effect of this entry's ability ends; 0 while it is not up."] =
    "El tiempo hasta que termina el efecto de la habilidad de esta entrada; 0 mientras no está activo."
L["Own Effect Is Up"] = "Efecto propio activo"
L["Yes while the effect of this entry's ability is up."] =
    "Sí mientras el efecto de la habilidad de esta entrada está activo."
L["Yes in a boss fight, and while your target is a boss."] =
    "Sí en un combate contra un jefe y mientras tu objetivo sea un jefe."
L["Combat"] = "Combate"
L["When combat started, on the game's clock; 0 out of combat."] =
    "Cuándo empezó el combate, según el reloj del juego; 0 fuera de combate."
L["Your level."] = "Tu nivel."
L["Any Of"] = "Cualquiera de"
L["One of the checks is enough. Checks joined with & count as one."] =
    "Basta con que se cumpla una de las comprobaciones. Las unidas con & cuentan como una."
L["All Of"] = "Todas"
L["Every check must be true."] = "Se deben cumplir todas las comprobaciones."
L["Not"] = "No"
L["Turns a check around: true when it is false. Put brackets after it when the check starts with one."] =
    "Invierte una comprobación: se cumple cuando la comprobación no se cumple. Pon después paréntesis si la comprobación empieza por uno."
L["Only One Of"] = "Solo una de"
L["True when exactly one of the two is true. Put brackets around both sides."] =
    "Se cumple cuando se cumple exactamente una de las dos. Pon paréntesis en ambos lados."
L["Equal To"] = "Igual a"
L["True when both sides are the same."] = "Se cumple cuando los dos lados son iguales."
L["Both True or Both False"] = "Ambas se cumplen o ninguna"
L["Compares yes with yes only, never two numbers. Use = to compare numbers."] =
    "Solo compara un sí con otro sí, nunca dos números. Usa = para comparar números."
L["Not Equal To"] = "Distinto de"
L["True when the two sides differ."] = "Se cumple cuando los dos lados son distintos."
L["Less Than"] = "Menor que"
L["True when the left side is smaller."] = "Se cumple cuando el lado izquierdo es menor."
L["At Most"] = "Como máximo"
L["True when the left side is smaller or the same."] = "Se cumple cuando el lado izquierdo es menor o igual."
L["More Than"] = "Mayor que"
L["True when the left side is larger."] = "Se cumple cuando el lado izquierdo es mayor."
L["At Least"] = "Al menos"
L["True when the left side is larger or the same."] = "Se cumple cuando el lado izquierdo es mayor o igual."
L["Plus"] = "Más"
L["Adds the two."] = "Suma los dos."
L["Minus"] = "Menos"
L["Takes the right side away from the left."] = "Resta el lado derecho del izquierdo."
L["Times"] = "Por"
L["Multiplies the two."] = "Multiplica los dos."
L["Divided By"] = "Dividido entre"
L["Divides the left side by the right."] = "Divide el lado izquierdo entre el derecho."
L["Remainder"] = "Resto"
L["What is left after dividing the left side by the right. It is not a percentage."] =
    "Lo que sobra al dividir el lado izquierdo entre el derecho. No es un porcentaje."
L["Larger Of"] = "El mayor de"
L["Gives the larger of the two. On its left the whole calculation counts, on its right only the next value."] =
    "Da el mayor de los dos. A la izquierda cuenta todo el cálculo; a la derecha, solo el valor siguiente."
L["Smaller Of"] = "El menor de"
L["Gives the smaller of the two. On its left the whole calculation counts, on its right only the next value."] =
    "Da el menor de los dos. A la izquierda cuenta todo el cálculo; a la derecha, solo el valor siguiente."
L["Without Sign"] = "Sin signo"
L["Makes a number below 0 count as one above it."] = "Hace que un número por debajo de 0 cuente como uno por encima."
L["Target Swaps"] = "Cambios de objetivo"
L["Movement"] = "Movimiento"
L["Timing"] = "Momento"
L["Channeled Spells"] = "Hechizos canalizados"
L["The operation decides what it can be."] = "La operación decide qué puede ser."
L["Enabled"] = "Activado"
L["When off, this entry is never recommended."] = "Si está desactivada, esta entrada nunca se recomienda."
L["What this entry recommends."] = "Lo que recomienda esta entrada."
L["Action List to Run"] = "Lista de acciones que se ejecuta"
L["The action list this entry runs."] = "La lista de acciones que ejecuta esta entrada."
L["Test Conditions Immediately"] = "Comprobar condiciones al momento"
L["The conditions must hold now, not only later in the forecast."] =
    "Las condiciones deben cumplirse ahora, no solo más adelante en la previsión."
L["Additional Immediate Criteria"] = "Criterios inmediatos adicionales"
L["Tested first, and it must hold now. Only then are the conditions tested."] =
    "Se comprueba primero y debe cumplirse ahora. Solo entonces se comprueban las condiciones."
L["Variable Name"] = "Nombre de la variable"
L["The name other entries read it by. Use lower case letters, digits and _."] =
    "El nombre con el que la leen otras entradas. Usa letras minúsculas, dígitos y _."
L["Operation"] = "Operación"
L["What happens to the variable. It decides what Value can be."] =
    "Qué pasa con la variable. Decide qué puede ser Valor."
L["Set Value"] = "Fijar valor"
L["Store the value."] = "Guarda el valor."
L["Set Value If..."] = "Fijar valor si..."
L["Store the value when the conditions hold, else the other value."] =
    "Guarda el valor si se cumplen las condiciones; si no, el otro valor."
L["Reset to Default"] = "Restablecer predeterminado"
L["Put the variable back to Value, or to Default when Value is empty."] =
    "Devuelve la variable a Valor, o a Predeterminado cuando Valor está vacío."
L["Add Value"] = "Sumar valor"
L["Add the value."] = "Suma el valor."
L["Subtract Value"] = "Restar valor"
L["Take the value away."] = "Resta el valor."
L["Multiply Value"] = "Multiplicar valor"
L["Multiply by the value."] = "Multiplica por el valor."
L["Divide Value"] = "Dividir valor"
L["Divide by the value."] = "Divide entre el valor."
L["Modulo of Value"] = "Módulo del valor"
L["Keep the remainder after dividing by the value."] = "Se queda con el resto de dividir entre el valor."
L["Raise Value to X Power"] = "Elevar valor a la potencia X"
L["Raise to the power of the value."] = "Eleva a la potencia del valor."
L["Minimum of Values"] = "Mínimo de valores"
L["Keep the smaller of the two."] = "Se queda con el menor de los dos."
L["Maximum of Values"] = "Máximo de valores"
L["Keep the larger of the two."] = "Se queda con el mayor de los dos."
L["Floor of Value"] = "Redondear hacia abajo"
L["Round down. Uses no value."] = "Redondea hacia abajo. No usa ningún valor."
L["Ceiling of Value"] = "Redondear hacia arriba"
L["Round up. Uses no value."] = "Redondea hacia arriba. No usa ningún valor."
L["The value to store or to calculate with."] = "El valor que se guarda o con el que se calcula."
L["Value when Conditions are Not Met"] = "Valor si no se cumplen las condiciones"
L["Used instead of Value when the conditions do not hold."] =
    "Se usa en lugar de Valor cuando no se cumplen las condiciones."
L["Used when Value is empty."] = "Se usa cuando Valor está vacío."
L["Pool for Next Entry"] = "Acumular para la siguiente entrada"
L["Wait until you can afford the next entry, instead of moving on to cheaper ones."] =
    "Espera hasta que puedas pagar la siguiente entrada, en vez de pasar a otras más baratas."
L["Extra Pooling"] = "Acumulación extra"
L["Save up this much more than the next entry costs."] =
    "Ahorra esta cantidad de más sobre lo que cuesta la siguiente entrada."
L["Wait Time"] = "Tiempo de espera"
L["How long to wait, in seconds."] = "Cuánto se espera, en segundos."
L["Potion"] = "Poción"
L["The potion to use."] = "La poción que se usa."
L["Buff Name"] = "Nombre del beneficio"
L["The buff to remove."] = "El beneficio que se quita."
L["Action Name"] = "Nombre de la acción"
L["The channel to stop."] = "La canalización que se detiene."
L["Window Name"] = "Nombre de la ventana"
L["The rotation window to open or close."] = "La ventana de rotación que se abre o se cierra."
L["Conditions"] = "Condiciones"
L["When this entry may be recommended. Empty means always."] =
    "Cuándo se puede recomendar esta entrada. Vacío significa siempre."
L["The entry you can use soonest is recommended. When two are ready together, the upper one is."] =
    "Se recomienda la entrada que puedas usar antes. Si dos están disponibles a la vez, la de arriba."
L["Cycle Targets"] = "Recorrer objetivos"
L["Recommend a swap when your target has the ability's effect and another enemy does not."] =
    "Recomienda un cambio cuando tu objetivo tiene el efecto de la habilidad y otro enemigo no."
L["Max Cycle Targets"] = "Máx. objetivos a recorrer"
L["Stop swapping once this many enemies have the effect."] =
    "Deja de cambiar cuando este número de enemigos tiene el efecto."
L["Target Condition"] = "Condición del objetivo"
L["Which enemy this entry is for. If your current target meets this, the entry is for it. If not, but another enemy does, Hekili suggests a target swap. Otherwise the entry is skipped.\n\nVery little can be detected on enemies you are not targeting: health in steps of 5%, an estimated time to die, level, whether it is a boss, and the debuffs you gave an enemy while it was your target. Hekili cannot show which enemy it means, and it does not leave out enemies under crowd control."] =
    "Para qué enemigo es esta entrada. Si tu objetivo actual cumple esto, la entrada es para él. Si no, pero otro enemigo lo cumple, Hekili sugiere un cambio de objetivo. En otro caso, la entrada se omite.\n\nMuy poco se puede detectar en enemigos que no son tu objetivo: la salud en pasos del 5%, un tiempo hasta morir estimado, el nivel, si es un jefe y los perjuicios que le pusiste a un enemigo mientras era tu objetivo. Hekili no puede mostrar a qué enemigo se refiere ni descarta a los enemigos bajo control de masas."
L["Target swaps need Allow Target Swaps and enemy nameplates. Health and time to die are known for up to four other enemies, time to die only after 10 to 25 seconds. If this entry asks for one that is not known, it suggests no swap.\n\nHekili remembers your debuffs, it cannot see them on other enemies. It misses one from an area spell on an enemy you never targeted, and in dungeons it forgets an enemy whose nameplate disappears. It may then suggest a swap to an enemy that still has your debuff."] =
    "Los cambios de objetivo necesitan Permitir cambio de objetivo y las placas de nombre de enemigos. La salud y el tiempo hasta morir se conocen para un máximo de otros cuatro enemigos; el tiempo hasta morir, solo tras 10 a 25 segundos. Si esta entrada pide un valor que no se conoce, no sugiere ningún cambio.\n\nHekili recuerda tus perjuicios, no puede verlos en otros enemigos. Se le escapa el que un hechizo de área puso a un enemigo que nunca fue tu objetivo y, en las mazmorras, olvida a un enemigo cuya placa de nombre desaparece. Entonces puede sugerir un cambio a un enemigo que aún tiene tu perjuicio."
L["Other Target Only"] = "Solo otro objetivo"
L["Recommend this only for another enemy, never for your current target."] =
    "Recomienda esto solo para otro enemigo, nunca para tu objetivo actual."
L["Cycle Aura"] = "Aura para cambiar de objetivo"
L["Swap to a target without this effect, instead of the ability's own."] =
    "Cambia a un objetivo sin este efecto, en vez de sin el de la propia habilidad."
L["Check Movement"] = "Comprobar movimiento"
L["Recommend this only while your movement matches the setting below it."] =
    "Recomienda esto solo mientras tu movimiento coincida con el ajuste de abajo."
L["Whether you must move or stand still for this entry."] = "Si debes moverte o estar quieto para esta entrada."
L["Only while you move."] = "Solo mientras te mueves."
L["Stationary"] = "Quieto"
L["Only while you stand still."] = "Solo mientras estás quieto."
L["Use Off GCD"] = "Usar fuera del GCD"
L["Can be recommended while the global cooldown runs."] = "Se puede recomendar durante la reutilización global."
L["Use While Casting"] = "Usar mientras lanzas"
L["Can be recommended while you cast."] = "Se puede recomendar mientras lanzas."
L["Only an instant ability can. One with a cast time still waits for your cast to end."] =
    "Solo con habilidades instantáneas. Una con tiempo de lanzamiento sigue esperando a que termine lo que lanzas."
L["During Channel"] = "Durante canalización"
L["Only while you channel, and only for an ability that can be used during a channel."] =
    "Solo mientras canalizas, y solo para una habilidad que se pueda usar durante una canalización."
L["Entry Cooldown"] = "Reutilización de la entrada"
L["After you use the ability in combat, wait this long before this entry recommends it again."] =
    "Después de usar la habilidad en combate, espera este tiempo antes de que la entrada vuelva a recomendarla."
L["Sync With"] = "Sincronizar con"
L["Wait until this ability is ready too."] = "Espera hasta que esta habilidad también esté disponible."
L["Max Energy"] = "Energía máxima"
L["Wait until you have enough energy for the ability's full bonus."] =
    "Espera hasta que tengas energía suficiente para toda la bonificación de la habilidad."
L["Focus Tier"] = "Nivel de foco"
L["Timeline"] = "Línea temporal"
L["Lets the entry take the Now circle of the Timeline style early. 1 goes first; 0 is off."] =
    "Permite que la entrada ocupe antes el círculo Ahora del estilo Línea temporal. 1 va primero; 0 lo desactiva."
L["Chain Channel"] = "Encadenar canalización"
L["Recommend it again once only its last tick is left, instead of after it ends."] =
    "La recomienda de nuevo cuando solo queda su último tic, en vez de después de que termine."
L["Early Chain Condition"] = "Condición para encadenar antes"
L["While this holds, the channel may start again at any tick, not only the last."] =
    "Mientras se cumpla, la canalización puede volver a empezar en cualquier tic, no solo en el último."
L["Interrupt Channel"] = "Interrumpir canalización"
L["Another entry may stop this channel at a tick."] = "Otra entrada puede detener esta canalización en un tic."
L["Interrupt Condition"] = "Condición de interrupción"
L["Another entry may stop this channel at a tick, or when the global cooldown ends, while this holds."] =
    "Otra entrada puede detener esta canalización en un tic, o al terminar la reutilización global, mientras esto se cumpla."
L["Interrupt at Once"] = "Interrumpir al momento"
L["Stop the channel as soon as the condition holds, without waiting for a tick."] =
    "Detiene la canalización en cuanto se cumple la condición, sin esperar a un tic."
L["Any Entry Interrupts"] = "Cualquier entrada interrumpe"
L["Any entry above it in the whole priority may stop this channel at once. No effect beside Interrupt Condition, or while Interrupt Channel holds."] =
    "Cualquier entrada por encima de esta en toda la prioridad puede detener la canalización al momento. No tiene efecto junto a Condición de interrupción ni mientras se cumpla Interrumpir canalización."
L["Label"] = "Etiqueta"
L["Text on the recommendation, while its condition holds."] =
    "Texto en la recomendación mientras se cumpla su condición."
L["Label Condition"] = "Condición de etiqueta"
L["The label shows only while this is true. Empty means always."] =
    "La etiqueta solo se muestra mientras esto se cumpla. Vacío significa siempre."
L["Icon"] = "Icono"
L["Shown instead of the ability's own icon, while its condition holds: a texture file ID or a path."] =
    "Se muestra en lugar del icono de la habilidad mientras se cumpla su condición: un ID de archivo de textura o una ruta."
L["Spell, spell:ID, item:ID or file ID"] = "Hechizo, spell:ID, item:ID o ID de archivo"
L["Icon Condition"] = "Condición de icono"
L["The icon shows only while this is true. Empty means always."] =
    "El icono solo se muestra mientras esto se cumpla. Vacío significa siempre."
L["Caption"] = "Rótulo"
L["A short text on the icon, up to 20 characters."] = "Un texto corto en el icono, de hasta 20 caracteres."
L["Description"] = "Descripción"
L["Shown when you pause and point at the icon."] = "Se muestra cuando pausas y apuntas al icono."
L["Use Ability"] = "Usar habilidad"
L["Recommends an ability or an item when its conditions hold."] =
    "Recomienda una habilidad o un objeto cuando se cumplen sus condiciones."
L["Call Action List"] = "Llamar lista de acciones"
L["Goes through another action list, then goes on here, unless something in it can be used at once."] =
    "Recorre otra lista de acciones y luego sigue aquí, salvo que algo de ella se pueda usar ya."
L["Run Action List"] = "Ejecutar lista de acciones"
L["Goes through another action list and does not come back. The entries below are skipped."] =
    "Recorre otra lista de acciones y no vuelve. Las entradas de abajo se omiten."
L["Set Variable"] = "Definir variable"
L["Works out a value that other entries can use in their conditions."] =
    "Calcula un valor que otras entradas pueden usar en sus condiciones."
L["Pool Resource"] = "Acumular recurso"
L["Holds back the entries below it to save up a resource, while its conditions hold."] =
    "Retiene las entradas de abajo para ahorrar un recurso mientras se cumplan sus condiciones."
L["Wait"] = "Esperar"
L["Recommends nothing for a moment, then goes on."] = "No recomienda nada durante un momento y luego continúa."
L["Use Potion"] = "Usar poción"
L["Recommends the potion you choose."] = "Recomienda la poción que elijas."
L["Cancel Buff"] = "Cancelar beneficio"
L["Recommends that you remove one of your buffs."] = "Recomienda que te quites uno de tus beneficios."
L["Cancel Action"] = "Cancelar acción"
L["Lets the entries below stop the channel you name."] =
    "Permite que las entradas de abajo detengan la canalización que indiques."
L["Open Window"] = "Abrir ventana"
L["Opens a rotation window, so that entries can test whether it is open."] =
    "Abre una ventana de rotación, para que las entradas puedan comprobar si está abierta."
L["Close Window"] = "Cerrar ventana"
L["Closes a rotation window before its time is up."] = "Cierra una ventana de rotación antes de que acabe su tiempo."
L["Other"] = "Otros"
L["A line such as a sequence. Only its conditions can be changed here. Change the rest in the text of the priority."] =
    "Una línea como una secuencia. Aquí solo se pueden cambiar sus condiciones. Cambia el resto en el texto de la prioridad."
L["Yes/No"] = "Sí/No"
L["Number"] = "Número"
L["Whole Number"] = "Número entero"
L["Seconds"] = "Segundos"
L["Text"] = "Texto"
L["In seconds."] = "En segundos."
L["Counts targets."] = "Cuenta objetivos."
L["In points of the resource."] = "En puntos del recurso."
L["All of these are true:"] = "Se cumple todo esto:"
L["Any of these is true:"] = "Se cumple algo de esto:"
L["None of these is true:"] = "No se cumple nada de esto:"
L["Not all of these are true:"] = "No se cumple todo esto:"
L["(automatic group)"] = "(grupo automático)"
L["Always"] = "Siempre"
L["Must be a number."] = "Debe ser un número."
L["Must be a whole number."] = "Debe ser un número entero."
L["Must be a number of %s or more."] = "Debe ser un número de %s o más."
L["Must be a number over %s."] = "Debe ser un número mayor que %s."
L["Must be a number of %s or less."] = "Debe ser un número de %s o menos."
L["Must be a number from %s to %s."] = "Debe ser un número de %s a %s."
L["Must be a whole number of %s or more."] = "Debe ser un número entero de %s o más."
L["Must be a whole number over %s."] = "Debe ser un número entero mayor que %s."
L["Must be a whole number of %s or less."] = "Debe ser un número entero de %s o menos."
L["Must be a whole number from %s to %s."] = "Debe ser un número entero de %s a %s."
L["Now %s: must be a whole number to have an effect."] = "Ahora %s: debe ser un número entero para tener efecto."
L["Now %s: must be %s or more to have an effect."] = "Ahora %s: debe ser %s o más para tener efecto."
L["Now %s: must be over %s to have an effect."] = "Ahora %s: debe ser mayor que %s para tener efecto."
L["Now %s: must be %s or less to have an effect."] = "Ahora %s: debe ser %s o menos para tener efecto."
L["Now %s: must be from %s to %s to have an effect."] = "Ahora %s: debe ser de %s a %s para tener efecto."
L["A check is missing before %s."] = "Falta una comprobación antes de %s."
L["A check is missing at the end."] = "Falta una comprobación al final."
L["A number is missing."] = "Falta un número."
L["A number is missing after %s."] = "Falta un número después de %s."
L["A number is missing before %s."] = "Falta un número antes de %s."
L["Something is missing before %s. Join two checks with & or |."] =
    "Falta algo antes de %s. Une dos comprobaciones con & o |."
L["This bracket is never closed. Add ) where it ends."] = "Este paréntesis no se cierra. Añade ) donde termina."
L["This bracket closes nothing. Remove it, or add ( before it."] =
    "Este paréntesis no cierra nada. Quítalo o añade ( antes."
L["Hekili cannot read %s here. Put the part it belongs to in brackets."] =
    "Hekili no puede leer %s aquí. Pon entre paréntesis la parte a la que pertenece."
L["Hekili cannot read this 'not'. Write ! and put the check in brackets."] =
    "Hekili no puede leer este 'not'. Escribe ! y pon la comprobación entre paréntesis."
L["Hekili cannot read %s. Remove it."] = "Hekili no puede leer %s. Quítalo."
L["Unknown name here: %s. Check its spelling."] = "Nombre desconocido: %s. Revisa cómo está escrito."
L["The Not belongs to the bracket alone here. Put the whole check in brackets."] =
    "Aquí el No solo afecta al paréntesis. Pon toda la comprobación entre paréntesis."
L["The Not belongs to the name alone here. Put the whole check in brackets."] =
    "Aquí el No solo afecta al nombre. Pon toda la comprobación entre paréntesis."
L["== never compares two numbers. Use = instead."] = "== nunca compara dos números. Usa = en su lugar."
L["A yes/no never equals a number. Use the name alone, or ! before it."] =
    "Un sí o no nunca es igual a un número. Usa solo el nombre, o ! delante."
L["This calculation is always true here, also when it is 0. Compare it with a number."] =
    "Este cálculo aquí siempre se cumple, incluso cuando es 0. Compáralo con un número."
L["^ beside other operators is not read as it looks. Put each side in brackets."] =
    "^ junto a otros operadores no se lee como parece. Pon cada lado entre paréntesis."
L["%s is not allowed here."] = "%s no se permite aquí."
L["A bracket is never closed in this entry. Add ) where it ends."] =
    "Un paréntesis no se cierra en esta entrada. Añade ) donde termina."
L["Focus Tier must be a whole number of 0 or more, not %s."] =
    "Nivel de foco debe ser un número entero de 0 o más, no %s."
L["There is no action list %s."] = "No existe la lista de acciones %s."
L["No entry runs the action list %s."] = "Ninguna entrada ejecuta la lista de acciones %s."
L["Import switches this entry off. Take these out of its text: %s."] =
    "La importación desactiva esta entrada. Quita esto de su texto: %s."
L["A rotation window takes no conditions. With them it stops working when you press Accept."] =
    "Una ventana de rotación no admite condiciones. Con ellas deja de funcionar cuando pulsas Aceptar."
L["Import switches this entry off: no entry sets up the rotation window %s."] =
    "La importación desactiva esta entrada: ninguna entrada define la ventana de rotación %s."
L["Caption text should be 20 characters or less."] = "El texto del rótulo debería tener 20 caracteres o menos."
L["Choose something for %s."] = "Elige algo para %s."
L["This is no entry. Begin it with actions+=/ or actions.list+=/ and an ability."] =
    "Esto no es una entrada. Empieza con actions+=/ o actions.list+=/ y una habilidad."
L["Hekili does not know this and skips it."] = "Hekili no conoce esto y lo omite."
L["An ability is missing after the =."] = "Falta una habilidad después del =."
L["Too short"] = "Demasiado corto"
L["Letters, digits and _ only"] = "Solo letras, cifras y _"
L["Name already used"] = "Nombre ya en uso"
L["Only one entry can set up the rotation window %s."] = "Solo una entrada puede definir la ventana de rotación %s."
L["No icon found. The ability's own icon is shown."] =
    "No se encontró ningún icono. Se muestra el de la propia facultad."
L["Hekili cannot read this Target Condition. The entry uses only its Conditions. If it has none, it is skipped."] =
    "Hekili no puede leer esta condición del objetivo. La entrada solo usa sus condiciones. Si no tiene ninguna, se omite."
L["This Target Condition has no effect: Hekili cannot compare enemies."] =
    "Esta condición del objetivo no tiene efecto: Hekili no puede comparar enemigos."
L["This entry never suggests a target swap: Hekili cannot check %s for another enemy."] =
    "Esta entrada nunca sugiere un cambio de objetivo: Hekili no puede comprobar %s en otro enemigo."
L["This entry never suggests a target swap: its ability is not aimed at one enemy, or Hekili cannot check whether it works on another enemy."] =
    "Esta entrada nunca sugiere un cambio de objetivo: su habilidad no apunta a un solo enemigo, o Hekili no puede comprobar si funciona en otro enemigo."
L["Hekili knows another enemy's health only in steps of 5%. Use a multiple of 5."] =
    "Hekili solo conoce la salud de otro enemigo en pasos del 5%. Usa un múltiplo de 5."
L["%s sec"] = "%s s"
L["The value of %s"] = "El valor de %s"
L["A yes/no condition."] = "Una condición de sí o no."
L["A number or a yes/no."] = "Un número o un sí o no."
L["Category"] = "Categoría"
L["Property"] = "Propiedad"
L["Keyword"] = "Palabra clave"
L["Operator"] = "Operador"
L["Option"] = "Opción"
L["Entry Type"] = "Tipo de entrada"

-- Hekili/Engine/Sim/Targets.lua
L["Enemy nameplates are off, so in this instance Hekili Forever counts only your target. Turn on Show Enemy Nameplates and Show All Nameplates."] =
    "Las placas de nombre de enemigos están desactivadas, así que en esta instancia Hekili Forever solo cuenta tu objetivo. Activa Mostrar placas de nombre de enemigos y Mostrar todas las placas de nombre."

-- Hekili/Options/ChatCommands.lua
L["Invalid command. Type '/hekili help' to see the available commands."] =
    "Comando no válido. Escribe '/hekili help' para ver los comandos disponibles."
L["Target Swap minimum time to die set to %d |4second:seconds;."] =
    "Tiempo hasta morir mínimo para cambiar de objetivo: %d |4segundo:segundos;."
L["|cFF00FF00ON|r"] = "|cFF00FF00ACTIVADO|r"
L["|cFFFF0000OFF|r"] = "|cFFFF0000DESACTIVADO|r"
L["Target Swap toggle set to %s."] = "Cambio de objetivo: %s."
L["Invalid input for 'cycle'. Use 'on', 'off', leave blank to toggle, or provide a whole number from 0 to 20 to set the minimum time to die."] =
    "Valor no válido para 'cycle'. Usa 'on', 'off', déjalo vacío para alternar o indica un número entero de 0 a 20 para fijar el tiempo hasta morir mínimo."
L["Invalid spec setting specified."] = "Ajuste de especialización no válido."
L["Invalid explicit state; use 'on' or 'off'."] = "Estado no válido; usa 'on' u 'off'."
L["PAUSED."] = "EN PAUSA."
L["UNPAUSED."] = "REANUDADO."
L["|cFFFFD100%s_%s|r is now %s."] = "|cFFFFD100%s_%s|r ahora está %s."
L["Invalid sub-toggle specified."] = "Subinterruptor no válido."
L["|cFFFFD100%s|r is now %s."] = "|cFFFFD100%s|r ahora está %s."
L["Invalid toggle or setting specified."] = "Interruptor o ajuste no válido."
L["Your pack has been reset to default"] = "Tu paquete se ha restablecido al predeterminado"
L["Your UI displays have been restored to default positions and visibility."] =
    "Tus paneles han vuelto a su posición y visibilidad predeterminadas."
L["All standard toggles have been fixed (enabled), except 'mode' (unchanged)."] =
    "Se han arreglado (activado) todos los interruptores estándar, salvo 'mode' (sin cambios)."
L["Interrupt display has been restored, set to separate mode, and interrupt tuning values reset."] =
    "Se ha restaurado el panel de interrupciones en modo separado y se han restablecido sus valores de ajuste."
L["%s matches several settings: %s."] = "%s coincide con varios ajustes: %s."
L["%s was not saved: your specialization has no priority selected."] =
    "%s no se ha guardado: tu especialización no tiene ninguna prioridad seleccionada."
L["%s set to %s."] = "%s: %s."
L["%s set to |cFF00FF00ON|r."] = "%s: |cFF00FF00ACTIVADO|r."
L["%s set to |cFFFF0000OFF|r."] = "%s: |cFFFF0000DESACTIVADO|r."
L["Invalid input. Use 'on', 'off', or leave blank to toggle for toggle settings."] =
    "Valor no válido. Usa 'on', 'off' o déjalo vacío para alternar los ajustes de tipo interruptor."
L["%s set to |cFF00B4FF%.2f|r."] = "%s: |cFF00B4FF%.2f|r."
L["Invalid value for %s. Must be between %.2f and %.2f."] = "Valor no válido para %s. Debe estar entre %.2f y %.2f."
L["%s set to |cFF00B4FF%s|r."] = "%s: |cFF00B4FF%s|r."
L["Invalid value for %s. Use one of: %s."] = "Valor no válido para %s. Usa uno de estos: %s."
L["Your specialization has no presets."] = "Tu especialización no tiene preajustes."
L["No preset named '%s'. Presets: %s."] = "No hay ningún preajuste llamado '%s'. Preajustes: %s."
L["Preset %s cannot be applied yet."] = "El preajuste %s aún no se puede aplicar."
L["Preset set to |cFFFFD100%s|r; unsaved changes discarded."] =
    "Preajuste cambiado a |cFFFFD100%s|r; cambios sin guardar descartados."
L["Preset set to |cFFFFD100%s|r."] = "Preajuste cambiado a |cFFFFD100%s|r."
L["Use |cFFFFD100/hekili set|r to adjust toggles, display modes, and specialization settings via chat commands or macros.\n\n"] =
    "Usa |cFFFFD100/hekili set|r para cambiar interruptores, modos de panel y ajustes de especialización desde el chat o con macros.\n\n"
L["Toggle Options:\n - |cFFFFD100cooldowns|r, |cFFFFD100potions|r, |cFFFFD100interrupts|r, |cFFFFD100movement|r, etc.\n - Example commands:\n   - Enable Cooldowns: |cFFFFD100/hek set cooldowns on|r\n   - Disable Interrupts: |cFFFFD100/hek set interrupts off|r\n   - Toggle Defensives: |cFFFFD100/hek set defensives|r\n\n"] =
    "Opciones de interruptores:\n - |cFFFFD100cooldowns|r, |cFFFFD100potions|r, |cFFFFD100interrupts|r, |cFFFFD100movement|r, etc.\n - Ejemplos de comandos:\n   - Activar reutilizaciones: |cFFFFD100/hek set cooldowns on|r\n   - Desactivar interrupciones: |cFFFFD100/hek set interrupts off|r\n   - Alternar defensivas: |cFFFFD100/hek set defensives|r\n\n"
L["Display Mode Control (currently |cFFFFD100%s|r):\n"] = "Control del modo de panel (ahora |cFFFFD100%s|r):\n"
L["unknown"] = "desconocido"
L[" - Toggle Mode: |cFFFFD100/hek set mode|r\n - Set specific mode:\n   - |cFFFFD100/hek set mode automatic|r\n   - |cFFFFD100/hek set mode single|r\n   - |cFFFFD100/hek set mode aoe|r\n   - |cFFFFD100/hek set mode dual|r\n   - |cFFFFD100/hek set mode reactive|r\n\n"] =
    " - Alternar modo: |cFFFFD100/hek set mode|r\n - Elegir un modo concreto:\n   - |cFFFFD100/hek set mode automatic|r\n   - |cFFFFD100/hek set mode single|r\n   - |cFFFFD100/hek set mode aoe|r\n   - |cFFFFD100/hek set mode dual|r\n   - |cFFFFD100/hek set mode reactive|r\n\n"
L["Target Swap Setting:\n - Toggle Target Swap: |cFFFFD100/hek set cycle|r\n - Set minimum time to die for target swaps: |cFFFFD100/hek set cycle #|r (0-20)\n - Enable: |cFFFFD100/hek set cycle on|r\n - Disable: |cFFFFD100/hek set cycle off|r\n\n"] =
    "Cambio de objetivo:\n - Alternar el cambio de objetivo: |cFFFFD100/hek set cycle|r\n - Fijar el tiempo hasta morir mínimo para cambiar de objetivo: |cFFFFD100/hek set cycle #|r (0-20)\n - Activar: |cFFFFD100/hek set cycle on|r\n - Desactivar: |cFFFFD100/hek set cycle off|r\n\n"
L["Specialization Settings for %s:\n"] = "Ajustes de especialización de %s:\n"
L["your specialization"] = "tu especialización"
L["|cFF00FF00ON"] = "|cFF00FF00ACTIVADO"
L["|cFFFF0000OFF"] = "|cFFFF0000DESACTIVADO"
L[" - |cFFFFD100%s|r = |cFF00FF00%.2f|r, min: %.2f, max: %.2f\n"] =
    " - |cFFFFD100%s|r = |cFF00FF00%.2f|r, mín.: %.2f, máx.: %.2f\n"
L["N/A"] = "N/D"
L[" - |cFFFFD100%s|r = |cFF00B4FF%s|r, one of: %s\n"] = " - |cFFFFD100%s|r = |cFF00B4FF%s|r, uno de: %s\n"
L["\nExample commands for toggling specialization settings:\n - Toggle On/Off: |cFFFFD100/hek set spec %s|r\n - Enable: |cFFFFD100/hek set spec %s on|r\n - Disable: |cFFFFD100/hek set spec %s off|r\n"] =
    "\nEjemplos de comandos para alternar ajustes de especialización:\n - Alternar: |cFFFFD100/hek set spec %s|r\n - Activar: |cFFFFD100/hek set spec %s on|r\n - Desactivar: |cFFFFD100/hek set spec %s off|r\n"
L["\nExample command for setting numeric values:\n - Set to a value within range: |cFFFFD100/hek set spec %s #|r ( %d-%d)\n"] =
    "\nEjemplo de comando para valores numéricos:\n - Fijar un valor dentro del rango: |cFFFFD100/hek set spec %s #|r ( %d-%d)\n"
L["\nExample command for setting numeric values:\n - Set to a value within range: |cFFFFD100/hek set spec %s #|r ( %.1f-%.1f)\n"] =
    "\nEjemplo de comando para valores numéricos:\n - Fijar un valor dentro del rango: |cFFFFD100/hek set spec %s #|r ( %.1f-%.1f)\n"
L["Other available commands:\n - |cFFFFD100/hekili priority|r - View or change priority settings\n - |cFFFFD100/hekili profile|r - View or change profiles\n - |cFFFFD100/hekili move|r - Unlock or lock the UI for positioning\n - |cFFFFD100/hekili enable|r or |cFFFFD100/hekili disable|r - Enable or disable the addon\n"] =
    "Otros comandos disponibles:\n - |cFFFFD100/hekili priority|r - Ver o cambiar los ajustes de prioridad\n - |cFFFFD100/hekili profile|r - Ver o cambiar perfiles\n - |cFFFFD100/hekili move|r - Desbloquear o bloquear la interfaz para moverla\n - |cFFFFD100/hekili enable|r o |cFFFFD100/hekili disable|r - Activar o desactivar el addon\n"
L["Presets: |cFFFFD100/hek set preset name|r applies one of your specialization's presets (unsaved changes are discarded)."] =
    "Preajustes: |cFFFFD100/hek set preset nombre|r aplica uno de los preajustes de tu especialización (los cambios sin guardar se descartan)."
L["Addon will now gather specialization information. Select all talents and use all abilities for best results."] =
    "El addon va a recopilar información de la especialización. Elige todos los talentos y usa todas las habilidades para obtener el mejor resultado."
L["Use |cFFFFD100/hekili profile name|r to swap profiles. Valid profile names are:"] =
    "Usa |cFFFFD100/hekili profile nombre|r para cambiar de perfil. Los nombres de perfil válidos son:"
L["|cFF00FF00(current)|r"] = "|cFF00FF00(actual)|r"
L["Invalid profile name. Please choose a valid profile."] = "Nombre de perfil no válido. Elige un perfil válido."
L["Set profile to |cFF00FF00%s|r."] = "Perfil cambiado a |cFF00FF00%s|r."
L["Addon enabled."] = "Addon activado."
L["Addon disabled."] = "Addon desactivado."
L["Cannot unlock UI elements in combat."] = "No puedes desbloquear la interfaz en combate."
L["UI locked."] = "Interfaz bloqueada."
L["UI unlocked for movement."] = "Interfaz desbloqueada para moverla."
L["Default displays and action lists restored."] =
    "Se han restaurado los paneles y las listas de acciones predeterminados."
L["Switched to the built-in default priority for your specialization: %s%s|r."] =
    "Ahora usas la prioridad predeterminada integrada de tu especialización: %s%s|r."
L["No built-in default priority available for this specialization."] =
    "Esta especialización no tiene prioridad predeterminada integrada."
L["Use |cFFFFD100/hekili priority name|r to change your current specialization's priority via command-line or macro."] =
    "Usa |cFFFFD100/hekili priority nombre|r para cambiar la prioridad de tu especialización actual desde el chat o con una macro."
L["\n\n|cFFFF0000You must have multiple priorities for your specialization to use this feature.|r"] =
    "\n\n|cFFFF0000Tu especialización necesita varias prioridades para usar esta función.|r"
L["\nValid priority |cFFFFD100name|rs are:"] = "\nLos |cFFFFD100nombres|r de prioridad válidos son:"
L["%s\n\nTo create a new priority, see |cFFFFD100/hekili|r > |cFFFFD100Priorities|r."] =
    "%s\n\nPara crear una prioridad nueva, ve a |cFFFFD100/hekili|r > |cFFFFD100Prioridades|r."
L["Priority set to %s%s|r."] = "Prioridad cambiada a %s%s|r."
L["No match found for priority '%s'.\nValid options are:"] =
    "No hay ninguna prioridad que coincida con '%s'.\nLas opciones válidas son:"
L["No specializations: your class has no Hekili Forever pack."] =
    "Sin especializaciones: tu clase no tiene paquete de Hekili Forever."
L["Specialization set to |cFFFFD100%s|r."] = "Especialización cambiada a |cFFFFD100%s|r."
L["No single specialization matches '%s'."] = "No hay una única especialización que coincida con '%s'."
L["Use |cFFFFD100/hekili spec name|r to choose your specialization. They are:"] =
    "Usa |cFFFFD100/hekili spec nombre|r para elegir tu especialización. Son:"
L[" |cFF00FF00(current)|r"] = " |cFF00FF00(actual)|r"
L[" (no priorities on Forever)"] = " (sin prioridades en Forever)"

-- Hekili/Options/StyleOptions.lua
L["Primary"] = "Principal"
L["Queued"] = "En cola"
L["Now"] = "Ahora"
L["Next"] = "Siguiente"
L["Lane"] = "Carril"
L["primary"] = "principal"
L["queued"] = "en cola"
L["now"] = "actual"
L["next"] = "siguiente"
L["lane"] = "de carril"
L["AOE"] = "AoE"
L["Class |A:WhiteCircle-RaidBlips:16:16:0:0:%d:%d:%d|a #%s"] = "Clase |A:WhiteCircle-RaidBlips:16:16:0:0:%d:%d:%d|a #%s"
L["%s Icon"] = "Icono %s"
L["Width"] = "Ancho"
L["Specify the width of the %s icon for each display."] = "Ancho del icono %s en cada panel."
L["Specify the width of the %s icon for your %s Display."] = "Ancho del icono %s en tu panel %s."
L["Height"] = "Alto"
L["Specify the height of the %s icon for each display."] = "Alto del icono %s en cada panel."
L["Specify the height of the %s icon for your %s Display."] = "Alto del icono %s en tu panel %s."
L["Icon Zoom"] = "Zoom del icono"
L["Select the zoom percentage for the icon textures in this display. (Roughly 30% will trim off the default Blizzard borders.)"] =
    "Porcentaje de zoom de las texturas de icono de este panel. (Con un 30% aproximadamente se recortan los bordes predeterminados de Blizzard.)"
L["Position"] = "Posición"
L["Anchor Point"] = "Punto de anclaje"
L["X Offset"] = "Desplazamiento X"
L["Y Offset"] = "Desplazamiento Y"
L["Font and Style"] = "Fuente y estilo"
L["Use Lowercase"] = "Usar minúsculas"
L["Enabled for Queued Icons"] = "Activado en iconos en cola"
L["Use Different Settings for Queue"] = "Ajustes distintos para la cola"
L["%s Font and Style"] = "Fuente y estilo: %s"
L["Use Lowercase in Queue"] = "Minúsculas en la cola"
L["Keybinds"] = "Atajos"
L["Options for keybinding text on displayed icons."] = "Opciones del texto de atajos de teclado en los iconos."
L["Size"] = "Tamaño"
L["The size of the controller button pictures, in pixels."] =
    "Tamaño de las imágenes de los botones del gamepad, en píxeles."
L["Use %s Buttons"] = "Botones de %s"
L["%s Button Zoom"] = "Zoom de botones de %s"
L["The %s button textures generally have a significant amount of blank padding around them. Zooming in removes some of this padding to help the buttons fit on the icon.  The default is |cFFFFD1000.6|r."] =
    "Las texturas de botones de %s suelen tener bastante margen vacío alrededor. Al acercar el zoom se recorta parte de ese margen para que los botones quepan en el icono.  El valor predeterminado es |cFFFFD1000.6|r."
L["Gamepad"] = "Gamepad"
L["Options for the controller button pictures shown for the game's gamepad action bars."] =
    "Opciones de las imágenes de los botones del gamepad que se muestran en las barras de acción para gamepad del juego."
L["Border"] = "Borde"
L["Enable/disable or set the color for icon borders.\n\nYou may want to disable this if you use Masque or other tools to skin your Hekili icons."] =
    "Activa, desactiva o elige el color de los bordes de los iconos.\n\nQuizá quieras desactivarlo si usas Masque u otra herramienta para cambiar el aspecto de los iconos de Hekili."
L["If enabled, each icon in this display will have a thin border."] =
    "Si está activado, cada icono de este panel tiene un borde fino."
L["Border Thickness"] = "Grosor del borde"
L["Determines the thickness (width) of the border.  Default is 1."] =
    "Grosor (ancho) del borde.  El valor predeterminado es 1."
L["Coloring Mode"] = "Modo de color"
L["Specify whether to use Class or Custom color borders.\n\nClass-colored borders will automatically change to match the class you are playing."] =
    "Elige bordes con el color de la clase o con un color personalizado.\n\nLos bordes con color de clase cambian solos para coincidir con la clase con la que juegas."
L["Specify a Custom Color"] = "Elegir un color personalizado"
L["Custom Color"] = "Color personalizado"
L["When borders are enabled and the Coloring Mode is set to |cFFFFD100Custom Color|r, the border will use this color."] =
    "Con los bordes activados y el modo de color en |cFFFFD100Color personalizado|r, el borde usa este color."
L["Range"] = "Alcance"
L["Preferences for range-check warnings, if desired."] = "Preferencias de los avisos de alcance, si los quieres."
L["If enabled, the addon will provide a red warning highlight when you are not in range of your enemy."] =
    "Si está activado, el addon marca en rojo cuando estás fuera del alcance de tu enemigo."
L["Range Checking"] = "Comprobación de alcance"
L["Select the kind of range checking and range coloring to be used by this display.\n\n|cFFFFD100Ability|r - Each ability is highlighted in red if that ability is out of range.\n\n|cFFFFD100Melee|r - All abilities are highlighted in red if you are out of melee range.\n\n|cFFFFD100Exclude|r - If an ability is not in-range, it will not be recommended."] =
    "Elige el tipo de comprobación de alcance y de coloreado que usa este panel.\n\n|cFFFFD100Por habilidad|r: cada habilidad se marca en rojo si está fuera de alcance.\n\n|cFFFFD100Cuerpo a cuerpo|r: todas las habilidades se marcan en rojo si estás fuera del alcance cuerpo a cuerpo.\n\n|cFFFFD100Excluir|r: si una habilidad está fuera de alcance, no se recomienda."
L["Per Ability"] = "Por habilidad"
L["Melee Range"] = "Alcance cuerpo a cuerpo"
L["Exclude Out-of-Range"] = "Excluir fuera de alcance"
L["Enable Overlay Glow"] = "Brillo superpuesto"
L["If enabled, when the ability for the first icon has an active glow (or overlay), it will also glow in this display."] =
    "Si está activado, cuando la habilidad del primer icono tiene un brillo (o superposición) activo, también brilla en este panel."
L["Glow Style"] = "Estilo de brillo"
L["Select the glow style for your display."] = "Elige el estilo de brillo de tu panel."
L["Default Button Glow"] = "Brillo predeterminado"
L["AutoCast Shine"] = "Destello de autolanzamiento"
L["Pixel Glow"] = "Brillo de píxeles"
L["Select the coloring mode for this glow effect.\n\nClass-colored borders will automatically change to match the class you are playing."] =
    "Elige el modo de color de este efecto de brillo.\n\nLos bordes con color de clase cambian solos para coincidir con la clase con la que juegas."
L["Use Default Color"] = "Color predeterminado"
L["Glow Color"] = "Color del brillo"
L["Select the custom glow color for your display."] = "Elige el color personalizado del brillo de tu panel."
L["Enable Action Highlight"] = "Resaltar acción"
L["If enabled, the addon will apply the default highlight when the first recommended item/ability is currently queued."] =
    "Si está activado, el addon aplica el resaltado predeterminado cuando el primer objeto o habilidad recomendado está en cola."
L["If enabled, abilities that have active glows (or overlays) will also glow in your queue.\n\nThis may not be ideal, the glow may no longer be correct by that point in the future."] =
    "Si está activado, las habilidades con brillo (o superposición) activo también brillan en tu cola.\n\nPuede que no sea lo ideal: en ese momento futuro el brillo quizá ya no sea correcto."
L["Glows"] = "Brillos"
L["Preferences for Blizzard action button glows."] =
    "Preferencias de los brillos de los botones de acción de Blizzard."
L["If enabled, when the first ability shown has a descriptive caption, the caption will be shown."] =
    "Si está activado, cuando la primera habilidad mostrada tiene un rótulo descriptivo, se muestra el rótulo."
L["If enabled, descriptive captions will be shown for queued abilities, if appropriate."] =
    "Si está activado, se muestran rótulos descriptivos en las habilidades en cola, cuando corresponda."
L["%s Position"] = "Posición: %s"
L["Top"] = "Arriba"
L["Bottom"] = "Abajo"
L["Alignment"] = "Alineación"
L["Left"] = "Izquierda"
L["Right"] = "Derecha"
L["Center"] = "Centro"
L["Captions"] = "Rótulos"
L["Captions are brief descriptions sometimes (rarely) used in action lists to describe why the action is shown."] =
    "Los rótulos son descripciones breves que a veces (pocas) usan las listas de acciones para explicar por qué se muestra la acción."
L["Targets"] = "Objetivos"
L["A target count indicator can be shown on the display's first recommendation."] =
    "Puede mostrarse un contador de objetivos en la primera recomendación del panel."
L["If enabled, the addon will show the number of active (or virtual) targets for this display."] =
    "Si está activado, el addon muestra el número de objetivos activos (o virtuales) de este panel."
L["Anchor To"] = "Anclar a"
L["Delays"] = "Retrasos"
L["When an ability is recommended some time in the future, a colored indicator or countdown timer can communicate that there is a delay."] =
    "Cuando se recomienda una habilidad para dentro de un rato, un indicador de color o una cuenta atrás puede avisar del retraso."
L["Fade as Unusable"] = "Atenuar como no utilizable"
L["Fade the primary icon when you should wait before using the ability, similar to when an ability is lacking required resources."] =
    "Atenúa el icono principal cuando debes esperar antes de usar la habilidad, igual que cuando a una habilidad le faltan recursos."
L["%s Desaturate"] = "%s Desaturar"
L["Desaturate the primary icon when you should wait before using the ability."] =
    "Desatura el icono principal cuando debes esperar antes de usar la habilidad."
L["If enabled, small indicators for target-swapping, aura-cancellation, etc. may appear on your primary icon."] =
    "Si está activado, pueden aparecer pequeños indicadores en tu icono principal para cambiar de objetivo, cancelar auras, etc."
L["If enabled, these indicators will appear on queued icons as well as the primary icon, when appropriate."] =
    "Si está activado, estos indicadores también aparecen en los iconos en cola, además del principal, cuando corresponda."
L["Appearance"] = "Apariencia"
L["%s Appearance"] = "Apariencia: %s"
L["Specify the width of indicator icons."] = "Ancho de los iconos indicadores."
L["Specify the height of indicator icons."] = "Alto de los iconos indicadores."
L["Select the zoom percentage for indicator icon textures. (Roughly 30% will trim off the default Blizzard borders.)"] =
    "Porcentaje de zoom de las texturas de los iconos indicadores. (Con un 30% aproximadamente se recortan los bordes predeterminados de Blizzard.)"
L["Keep Aspect Ratio"] = "Mantener proporción"
L["When enabled, indicator icons will maintain their original aspect ratio when resized."] =
    "Si está activado, los iconos indicadores mantienen su proporción original al cambiar de tamaño."
L["Indicators"] = "Indicadores"
L["Indicators are small icons that can indicate target-swapping or (rarely) cancelling auras."] =
    "Los indicadores son iconos pequeños que señalan un cambio de objetivo o (pocas veces) cancelar auras."

-- Hekili/Options/Options.lua
L["Healthstone"] = "Piedra de salud"
L["Null Cooldown"] = "Reutilización nula"
L["Trinket #1"] = "Abalorio n.º 1"
L["Trinket #2"] = "Abalorio n.º 2"
L["Use Items"] = "Usar objetos"
L["Minor CDs"] = "Reut. menores"
L["Potions"] = "Pociones"
L["Custom 1"] = "Personalizado 1"
L["Custom 2"] = "Personalizado 2"
L["Monochrome"] = "Monocromo"
L["Monochrome, Outline"] = "Monocromo, contorno"
L["Monochrome, Thick Outline"] = "Monocromo, contorno grueso"
L["None"] = "Ninguno"
L["Outline"] = "Contorno"
L["Thick Outline"] = "Contorno grueso"
L["Font"] = "Fuente"
L["Style"] = "Estilo"
L["Color"] = "Color"
L["Top Left"] = "Arriba izquierda"
L["Top Right"] = "Arriba derecha"
L["Bottom Left"] = "Abajo izquierda"
L["Bottom Right"] = "Abajo derecha"
L["Left Top"] = "Izquierda arriba"
L["Left Bottom"] = "Izquierda abajo"
L["Right Top"] = "Derecha arriba"
L["Right Bottom"] = "Derecha abajo"
L["|cFF00FF00Checked|r"] = "|cFF00FF00Marcado|r"
L["|cFFFF0000Unchecked|r"] = "|cFFFF0000Sin marcar|r"
L["Multiple"] = "Varios"
L["Allows editing of multiple displays at once.  Settings displayed are from the Primary display (other display settings are shown in the tooltip).\n\nCertain options are disabled when editing multiple displays."] =
    "Permite editar varios paneles a la vez.  Los ajustes mostrados son los del panel principal (los de los otros paneles salen en el tooltip).\n\nAlgunas opciones están desactivadas al editar varios paneles."
L["|cFF00FF00Primary|r"] = "|cFF00FF00Principal|r"
L["|cFFFF0000Primary|r"] = "|cFFFF0000Principal|r"
L["Changes |cFF00FF00will|r be applied to the Primary display."] =
    "Los cambios |cFF00FF00se aplicarán|r al panel principal."
L["Changes |cFFFF0000will not|r be applied to the Primary display."] =
    "Los cambios |cFFFF0000no se aplicarán|r al panel principal."
L["|cFF00FF00AOE|r"] = "|cFF00FF00AoE|r"
L["|cFFFF0000AOE|r"] = "|cFFFF0000AoE|r"
L["Changes |cFF00FF00will|r be applied to the AOE display."] = "Los cambios |cFF00FF00se aplicarán|r al panel de AoE."
L["Changes |cFFFF0000will not|r be applied to the AOE display."] =
    "Los cambios |cFFFF0000no se aplicarán|r al panel de AoE."
L[" |cFF00FF00Cooldowns|r"] = " |cFF00FF00Reutilizaciones|r"
L[" |cFFFF0000Cooldowns|r"] = " |cFFFF0000Reutilizaciones|r"
L["Changes |cFF00FF00will|r be applied to the Cooldowns display."] =
    "Los cambios |cFF00FF00se aplicarán|r al panel de reutilizaciones."
L["Changes |cFFFF0000will not|r be applied to the Cooldowns display."] =
    "Los cambios |cFFFF0000no se aplicarán|r al panel de reutilizaciones."
L[" |cFF00FF00Defensives|r"] = " |cFF00FF00Defensivas|r"
L[" |cFFFF0000Defensives|r"] = " |cFFFF0000Defensivas|r"
L["Changes |cFF00FF00will|r be applied to the Defensives display."] =
    "Los cambios |cFF00FF00se aplicarán|r al panel de defensivas."
L["Changes |cFFFF0000will not|r be applied to the Defensives display."] =
    "Los cambios |cFFFF0000no se aplicarán|r al panel de defensivas."
L[" |cFF00FF00Interrupts|r"] = " |cFF00FF00Interrupciones|r"
L[" |cFFFF0000Interrupts|r"] = " |cFFFF0000Interrupciones|r"
L["Changes |cFF00FF00will|r be applied to the Interrupts display."] =
    "Los cambios |cFF00FF00se aplicarán|r al panel de interrupciones."
L["Changes |cFFFF0000will not|r be applied to the Interrupts display."] =
    "Los cambios |cFFFF0000no se aplicarán|r al panel de interrupciones."
L["Icons"] = "Iconos"
L["Includes display position, icon size/shape, etc."] =
    "Incluye la posición del panel, el tamaño y la forma de los iconos, etc."
L["If disabled, this display will not appear under any circumstances."] =
    "Si está desactivado, este panel no aparece en ningún caso."
L["Select how this display draws its recommendations.  Each style has its own settings tabs."] =
    "Elige cómo muestra este panel sus recomendaciones.  Cada estilo tiene sus propias pestañas de ajustes."
L["Apply ElvUI Cooldown Style to Primary Icon"] = "Estilo de reutilización de ElvUI en el icono principal"
L["If ElvUI is installed, you can apply the ElvUI cooldown style to your queued icons.\n\nDisabling this setting requires you to reload your UI (|cFFFFD100/reload|r)."] =
    "Si tienes ElvUI instalado, puedes aplicar su estilo de reutilización a tus iconos en cola.\n\nPara desactivar este ajuste tienes que recargar la interfaz (|cFFFFD100/reload|r)."
L["Sequences"] = "Secuencias"
L["When on, this display runs the priority's sequence and strict_sequence lines. When off, it skips them as if they were not in the priority. Free-form windows work either way.\n\nOn by default for Primary and AOE."] =
    "Si está activado, este panel ejecuta las líneas sequence y strict_sequence de la prioridad. Si está desactivado, se las salta como si no estuvieran en la prioridad. Las ventanas libres funcionan en ambos casos.\n\nActivado por defecto en los paneles principal y de AoE."
L["Icons Shown"] = "Iconos mostrados"
L["Specify the number of recommendations to show.  Each icon shows an additional step forward in time."] =
    "Número de recomendaciones que se muestran.  Cada icono avanza un paso más en el tiempo."
L["Forecast Period"] = "Periodo de previsión"
L["Specify the amount of time that the addon can look forward to generate a recommendation.  For example, in a Cooldowns display, if this is set to |cFFFFD10015|r (default), then a cooldown ability could start to appear when it has 15 seconds remaining on its cooldown and its usage conditions are met.\n\nIf set to a very short period of time, recommendations may be prevented due to having no abilities off cooldown with resource requirements and usage conditions met."] =
    "Tiempo que el addon puede mirar hacia delante para generar una recomendación.  Por ejemplo, en un panel de reutilizaciones, si está en |cFFFFD10015|r (predeterminado), una habilidad de reutilización puede empezar a aparecer cuando le quedan 15 segundos de tiempo de reutilización y se cumplen sus condiciones de uso.\n\nCon un periodo muy corto puede que no haya recomendaciones, porque ninguna habilidad fuera de reutilización cumple los requisitos de recursos y las condiciones de uso."
L["X"] = "X"
L["Set the horizontal position for this display's primary icon relative to the center of the screen.  Negative values will move the display left; positive values will move it to the right."] =
    "Posición horizontal del icono principal de este panel respecto al centro de la pantalla.  Los valores negativos mueven el panel a la izquierda; los positivos, a la derecha."
L["Y"] = "Y"
L["Set the vertical position for this display's primary icon relative to the center of the screen.  Negative values will move the display down; positive values will move it up."] =
    "Posición vertical del icono principal de este panel respecto al centro de la pantalla.  Los valores negativos mueven el panel hacia abajo; los positivos, hacia arriba."
L["Display Frame Layer"] = "Capa del panel"
L["Strata"] = "Estrato"
L["Frame Strata determines which graphical layer that this display is drawn on.\n\nThe default layer is |cFFFFD100MEDIUM|r."] =
    "El estrato del marco determina en qué capa gráfica se dibuja este panel.\n\nLa capa predeterminada es |cFFFFD100MEDIUM|r."
L["Modern"] = "Moderno"
L["The game's own truth painted over this display's icons, whatever its style."] =
    "La información real del juego pintada sobre los iconos de este panel, sea cual sea su estilo."
L["Experimental. Keeps this display's style and settings, and adds the game's own cooldown swipes, an immediate grey when the game says an ability cannot be used yet, and a gold glow on the next ability when the game lights its proc. Hekili still decides what to show."] =
    "Experimental. Mantiene el estilo y los ajustes de este panel y añade los barridos de reutilización del propio juego, un gris inmediato cuando el juego dice que aún no puedes usar una habilidad y un brillo dorado en la siguiente habilidad cuando el juego ilumina su proc. Hekili sigue decidiendo qué mostrar."
L["Modern (game truth)"] = "Moderno (datos del juego)"
L["Turn the Modern overlays on for this display. Turn it off to go back to the plain style."] =
    "Activa las capas del modo Moderno en este panel. Desactívalo para volver al estilo simple."
L["Real Cooldown Swipes"] = "Barridos de reutilización reales"
L["Show the game's own cooldown on an icon while it runs, instead of Hekili's estimate."] =
    "Muestra en el icono la reutilización real del juego mientras corre, en vez de la estimación de Hekili."
L["Grey When Not Usable"] = "Gris si no es utilizable"
L["Grey an icon as soon as the game says the ability cannot be used yet (short of resource, or its proc or condition is not up)."] =
    "Pone un icono en gris en cuanto el juego dice que aún no puedes usar la habilidad (te falta recurso, o su proc o condición no está activo)."
L["Proc Glow"] = "Brillo de proc"
L["Glow the next ability (and the focus ability) when the game lights its proc. An alternative to the display style's own proc glow: never shown on a greyed icon, and only on the next and focus icons. Turn the style's own glow off when you use this."] =
    "Hace brillar la siguiente habilidad (y la habilidad de foco) cuando el juego ilumina su proc. Es una alternativa al brillo de proc del propio estilo: nunca aparece en un icono en gris, y solo en los iconos de siguiente y de foco. Desactiva el brillo del estilo si usas este."
L["Visibility"] = "Visibilidad"
L["Visibility and transparency settings in PvE / PvP."] = "Ajustes de visibilidad y transparencia en JcE / JcJ."
L["Advanced"] = "Avanzado"
L["If checked, options are provided to fine-tune display visibility and transparency."] =
    "Si está marcado, hay opciones para afinar la visibilidad y la transparencia del panel."
L["PvE Alpha"] = "Opacidad JcE"
L["Set the transparency of the display when in PvE environments.  If set to 0, the display will not appear in PvE."] =
    "Opacidad del panel en entornos JcE.  Con 0, el panel no aparece en JcE."
L["PvP Alpha"] = "Opacidad JcJ"
L["Set the transparency of the display when in PvP environments.  If set to 0, the display will not appear in PvP."] =
    "Opacidad del panel en entornos JcJ.  Con 0, el panel no aparece en JcJ."
L["PvE"] = "JcE"
L["If non-zero, this display is shown with the specified level of opacity by default."] =
    "Si no es cero, este panel se muestra por defecto con esa opacidad."
L["If non-zero, this display is shown with the specified level of opacity in PvE combat."] =
    "Si no es cero, este panel se muestra con esa opacidad en combate JcE."
L["If non-zero, this display is shown with the specified level of opacity when you have an attackable PvE target."] =
    "Si no es cero, este panel se muestra con esa opacidad cuando tienes un objetivo JcE atacable."
L["Combat w/ Target"] = "Combate con objetivo"
L["If non-zero, this display is shown with the specified level of opacity when you are in combat and have an attackable PvE target."] =
    "Si no es cero, este panel se muestra con esa opacidad cuando estás en combate y tienes un objetivo JcE atacable."
L["Hide When Mounted"] = "Ocultar al ir montado"
L["If checked, the display will not be visible when you are mounted when out of combat."] =
    "Si está marcado, el panel no se ve cuando vas montado fuera de combate."
L["PvP"] = "JcJ"
L["If non-zero, this display is shown with the specified level of opacity in PvP combat."] =
    "Si no es cero, este panel se muestra con esa opacidad en combate JcJ."
L["If non-zero, this display is shown with the specified level of opacity when you have an attackable PvP target."] =
    "Si no es cero, este panel se muestra con esa opacidad cuando tienes un objetivo JcJ atacable."
L["If non-zero, this display is shown with the specified level of opacity when you are in combat and have an attackable PvP target."] =
    "Si no es cero, este panel se muestra con esa opacidad cuando estás en combate y tienes un objetivo JcJ atacable."
L["If checked, the display will not be visible when you are mounted unless you are in combat."] =
    "Si está marcado, el panel no se ve cuando vas montado, salvo en combate."
L["Displays"] = "Paneles"
L["Hekili Forever has up to five built-in displays (identified in blue) that can display different kinds of recommendations.  The addon's recommendations are based upon the Priorities that are generally (but not exclusively) based on SimulationCraft profiles so that you can compare your performance to the results of your simulations."] =
    "Hekili Forever tiene hasta cinco paneles integrados (marcados en azul) que pueden mostrar distintos tipos de recomendaciones.  Las recomendaciones del addon se basan en las prioridades, que en general (no siempre) parten de perfiles de SimulationCraft, para que puedas comparar tu rendimiento con los resultados de tus simulaciones."
L["Notification Panel"] = "Panel de notificaciones"
L["The Notification Panel provides brief updates when settings are changed or toggled while in combat."] =
    "El panel de notificaciones muestra avisos breves cuando cambias o alternas ajustes en combate."
L["|cFF1EFF00Notification Panel|r"] = "|cFF1EFF00Panel de notificaciones|r"
L["Enter the horizontal position of the notification panel, relative to the center of the screen.  Negative values move the panel left; positive values move the panel right."] =
    "Posición horizontal del panel de notificaciones respecto al centro de la pantalla.  Los valores negativos mueven el panel a la izquierda; los positivos, a la derecha."
L["Enter the vertical position of the notification panel, relative to the center of the screen.  Negative values move the panel down; positive values move the panel up."] =
    "Posición vertical del panel de notificaciones respecto al centro de la pantalla.  Los valores negativos mueven el panel hacia abajo; los positivos, hacia arriba."
L["Fonts"] = "Fuentes"
L["Changing the font below will modify |cFFFF0000ALL|r text on all displays.\nTo modify one bit of text individually, select the Display (at left) and select the appropriate text."] =
    "Cambiar la fuente de abajo modifica |cFFFF0000TODO|r el texto de todos los paneles.\nPara cambiar un texto concreto, elige el panel (a la izquierda) y el texto que corresponda."
L["Action Bar Glow"] = "Brillo de barras de acción"
L["Preferences for the glow around your action bar buttons."] =
    "Preferencias del brillo alrededor de los botones de tus barras de acción."
L["|cFF1EFF00Action Bar Glow|r"] = "|cFF1EFF00Brillo de barras de acción|r"
L["Glows the real buttons on your action bars that cast the first recommendation of a display, and the second recommendation's in another color. It works with the display itself hidden."] =
    "Hace brillar los botones reales de tus barras de acción que lanzan la primera recomendación de un panel, y los de la segunda recomendación en otro color. Funciona aunque el panel esté oculto."
L["If enabled, the action buttons that cast the followed display's first recommendation glow."] =
    "Si está activado, brillan los botones de acción que lanzan la primera recomendación del panel seguido."
L["Follow Display"] = "Panel a seguir"
L["The display whose recommendations the glow follows."] = "El panel cuyas recomendaciones sigue el brillo."
L["In Combat Only"] = "Solo en combate"
L["If enabled, the buttons glow only while you are in combat."] =
    "Si está activado, los botones solo brillan mientras estás en combate."
L["Now Color"] = "Color de ahora"
L["The glow on the buttons of the first recommendation."] = "El brillo de los botones de la primera recomendación."
L["Glow the next recommendation"] = "Brillo en la siguiente recomendación"
L["If enabled, the buttons of the second recommendation glow too, in the next color."] =
    "Si está activado, los botones de la segunda recomendación también brillan, con el color de siguiente."
L["Next Color"] = "Color de siguiente"
L["The glow on the buttons of the second recommendation."] = "El brillo de los botones de la segunda recomendación."
L["Sharing"] = "Compartir"
L["Share Styles"] = "Compartir estilos"
L["Your display styles can be shared with other addon users with these export strings.\n\nYou can also import a shared export string here."] =
    "Puedes compartir los estilos de tus paneles con otros usuarios del addon mediante estas cadenas de exportación.\n\nAquí también puedes importar una cadena de exportación compartida."
L["|cFF1EFF00Share Styles|r"] = "|cFF1EFF00Compartir estilos|r"
L["Your display options can be shared with other addon users with these export strings.\n\nYou can also import a shared export string here."] =
    "Puedes compartir las opciones de tus paneles con otros usuarios del addon mediante estas cadenas de exportación.\n\nAquí también puedes importar una cadena de exportación compartida."
L["Import"] = "Importar"
L["Select a saved Style or paste an import string in the box provided."] =
    "Elige un estilo guardado o pega una cadena de importación en el cuadro."
L["Import String"] = "Cadena de importación"
L["Select a Saved Style"] = "Elegir un estilo guardado"
L["Import Style"] = "Importar estilo"
L["The Import String provided could not be decompressed.\n"] =
    "No se ha podido descomprimir la cadena de importación.\n"
L["The imported style will create the following display(s):  "] = "El estilo importado creará estos paneles:  "
L["The imported style will overwrite the following display(s):  "] =
    "El estilo importado sobrescribirá estos paneles:  "
L["Apply Changes"] = "Aplicar cambios"
L["Reset"] = "Restablecer"
L["Imported settings were successfully applied!\n\nClick Reset to start over, if needed."] =
    "¡Ajustes importados aplicados correctamente!\n\nPulsa Restablecer para empezar de nuevo si hace falta."
L["Export"] = "Exportar"
L["Select the display style settings to export, then click Export Styles to generate an export string."] =
    "Elige los ajustes de estilo de panel que quieres exportar y pulsa Exportar estilos para generar una cadena de exportación."
L["Export Style"] = "Exportar estilo"
L["Style String"] = "Cadena de estilo"
L["You can copy the above string to share your selected display style settings, or use the options below to store these settings (to be retrieved at a later date)."] =
    "Puedes copiar la cadena de arriba para compartir los ajustes de estilo de panel elegidos, o usar las opciones de abajo para guardarlos (y recuperarlos más adelante)."
L["Save Style"] = "Guardar estilo"
L["Style Name"] = "Nombre del estilo"
L["Store Export String"] = "Guardar cadena de exportación"
L["By storing your export string, you can save these display settings and retrieve them later if you make changes to your settings.\n\nThe stored style can be retrieved from any of your characters, even if you are using different profiles."] =
    "Si guardas tu cadena de exportación, conservas estos ajustes de panel y puedes recuperarlos más tarde si cambias tus ajustes.\n\nPuedes recuperar el estilo guardado desde cualquiera de tus personajes, aunque uses perfiles distintos."
L["There is already a style with the name '%s' -- overwrite it?"] =
    "Ya hay un estilo llamado '%s'. ¿Quieres sobrescribirlo?"
L["Restart"] = "Reiniciar"
L["Paste your SimulationCraft action priority list or profile here."] =
    "Pega aquí tu lista de prioridades de acciones o tu perfil de SimulationCraft."
L["The import for '%s' required some automated changes."] =
    "La importación de '%s' ha necesitado algunos cambios automáticos."
L["List '%s' line %d: %s: %s; entry disabled."] = "Lista '%s', línea %d: %s: %s; entrada desactivada."
L["This profile is missing support for generic trinkets.  It is recommended that every priority includes either:\n - [Use Items], which includes any trinkets not explicitly included in the priority; or\n - [Trinket 1] and [Trinket 2], which will recommend the trinket for the numbered slot."] =
    "A este perfil le falta compatibilidad con abalorios genéricos.  Se recomienda que cada prioridad incluya:\n - [Usar objetos], que incluye cualquier abalorio no incluido explícitamente en la prioridad; o\n - [Abalorio n.º 1] y [Abalorio n.º 2], que recomiendan el abalorio de esa ranura."
L["No action lists were imported from this profile."] = "No se ha importado ninguna lista de acciones de este perfil."
L["Imported %s action lists."] = "Listas de acciones importadas: %s."
L["Disable %s"] = "Desactivar %s"
L["If checked, this ability will |cffff0000NEVER|r be recommended by the addon.  This can cause issues for some specializations, if other abilities depend on you using |W%s|w."] =
    "Si está marcado, el addon |cffff0000NUNCA|r recomendará esta habilidad.  Esto puede dar problemas en algunas especializaciones si otras habilidades dependen de que uses |W%s|w."
L["Boss Encounter Only"] = "Solo en encuentros de jefe"
L["If checked, the addon will not recommend |W%s|w unless you are in a boss fight (or encounter).  If left unchecked, |W%s|w can be recommended in any type of fight."] =
    "Si está marcado, el addon no recomendará |W%s|w salvo en un combate contra un jefe (o encuentro).  Si no está marcado, |W%s|w puede recomendarse en cualquier tipo de combate."
L["Override Keybind Text"] = "Sustituir texto de atajo"
L["If specified, the addon will show this text in place of the auto-detected keybind text when recommending this ability.  This can be helpful if your keybinds are detected incorrectly or is found on multiple action bars."] =
    "Si lo rellenas, el addon muestra este texto en lugar del atajo detectado automáticamente al recomendar esta habilidad.  Es útil si tus atajos se detectan mal o la habilidad está en varias barras de acción."
L["%s\n|cFFFFD100%s|r detected on action page |cFFFFD100%d."] =
    "%s\n|cFFFFD100%s|r detectado en la página de acción |cFFFFD100%d."
L["\n|cFFFFD100No keybind detected for this ability.|r"] =
    "\n|cFFFFD100No se ha detectado ningún atajo para esta habilidad.|r"
L["Keybindings should be no longer than 20 characters in length."] =
    "Los atajos no deberían tener más de 20 caracteres."
L["Require Toggle"] = "Interruptor necesario"
L["Specify a required toggle for this action to be used in the addon action list.  When toggled off, abilities are treated as unusable and the addon will pretend they are on cooldown (unless specified otherwise)."] =
    "Interruptor que debe estar activado para usar esta acción en la lista de acciones del addon.  Si está desactivado, las habilidades se tratan como no utilizables y el addon hace como si estuvieran en reutilización (salvo que se indique otra cosa)."
L["Default |cffffd100(%s)|r"] = "Predeterminado |cffffd100(%s)|r"
L["Minimum Targets"] = "Objetivos mínimos"
L["If set above zero, the addon will only allow %s to be recommended, if there are at least this many detected enemies.  All other action list conditions must also be met.\nSet to zero to ignore."] =
    "Si es mayor que cero, el addon solo recomienda %s si hay al menos este número de enemigos detectados.  También deben cumplirse todas las demás condiciones de la lista de acciones.\nCon cero se ignora."
L["Maximum Targets"] = "Objetivos máximos"
L["If set above zero, the addon will only allow %s to be recommended if there are this many detected enemies (or fewer).  All other action list conditions must also be met.\nSet to zero to ignore."] =
    "Si es mayor que cero, el addon solo recomienda %s si hay este número de enemigos detectados (o menos).  También deben cumplirse todas las demás condiciones de la lista de acciones.\nCon cero se ignora."
L["Maximum Applications"] = "Aplicaciones máximas"
L["If set above zero, this ability will not be recommended when it has been applied to this number of targets (or more). If the aura is refreshable on your current target, this limit is ignored.\n\nSet to zero to ignore this limit."] =
    "Si es mayor que cero, esta habilidad no se recomienda cuando ya está aplicada en este número de objetivos (o más). Si el aura se puede renovar en tu objetivo actual, este límite se ignora.\n\nCon cero se ignora este límite."
L["Clash"] = "Adelanto"
L["If set above zero, the addon will pretend %s has come off cooldown this much sooner than it actually has.  This can be helpful when an ability is very high priority and you want the addon to prefer it over abilities that are available sooner."] =
    "Si es mayor que cero, el addon hace como si %s hubiera salido de reutilización este tiempo antes de lo real.  Es útil cuando una habilidad tiene prioridad muy alta y quieres que el addon la prefiera a otras que están disponibles antes."
L["If checked, this ability will |cffff0000NEVER|r be recommended by the addon.  This can cause issues for some specializations, if other abilities depend on you using %s."] =
    "Si está marcado, el addon |cffff0000NUNCA|r recomendará esta habilidad.  Esto puede dar problemas en algunas especializaciones si otras habilidades dependen de que uses %s."
L["If checked, the addon will not recommend %s unless you are in a boss fight (or encounter).  If left unchecked, %s can be recommended in any type of fight."] =
    "Si está marcado, el addon no recomendará %s salvo en un combate contra un jefe (o encuentro).  Si no está marcado, %s puede recomendarse en cualquier tipo de combate."
L["|cFFFFD100(GLOBAL)|r When Cooldowns Shown Separately, Use Actual Cooldown"] =
    "|cFFFFD100(GLOBAL)|r Con las reutilizaciones aparte, usar la reutilización real"
L["If checked |cFFFFD100and|r Cooldowns are Shown Separately |cFFFFD100and|r Cooldowns are enabled, the addon will |cFFFF0000NOT|r pretend your cooldown abilities are fully on cooldown.\n\nThis may help resolve scenarios where abilities become desynchronized due to behavior differences between the Cooldowns display and your other displays.\n\nSee |cFFFFD100Toggles|r > |cFFFFD100Cooldowns|r for the |cFFFFD100Cooldown: Show Separately|r feature."] =
    "Si está marcado |cFFFFD100y|r las reutilizaciones se muestran aparte |cFFFFD100y|r están activadas, el addon |cFFFF0000NO|r hará como si tus habilidades de reutilización estuvieran del todo en reutilización.\n\nPuede ayudar cuando las habilidades se desincronizan por diferencias de comportamiento entre el panel de reutilizaciones y tus otros paneles.\n\nMira |cFFFFD100Interruptores|r > |cFFFFD100Reutilizaciones de daño|r para la opción |cFFFFD100Mostrar en panel de reutilizaciones aparte|r."
L["%s\n|cFFFFD100No keybind detected for this ability.|r"] =
    "%s\n|cFFFFD100No se ha detectado ningún atajo para esta habilidad.|r"
L["Keybindings should be no longer than 6 characters in length."] =
    "Los atajos no deberían tener más de 6 caracteres."
L["Icon Replacement"] = "Sustituir icono"
L["If specified, the addon will attempt to load this texture instead of the default icon.  This can be a texture ID or a path to a texture file.\n\nLeave blank and press Enter to reset to the default icon."] =
    "Si lo rellenas, el addon intenta cargar esta textura en lugar del icono predeterminado.  Puede ser un ID de textura o la ruta de un archivo de textura.\n\nDéjalo vacío y pulsa Enter para volver al icono predeterminado."
L["If checked, the addon will not recommend %s via [Use Items] unless you are in a boss fight (or encounter).  If left unchecked, %s can be recommended in any type of fight."] =
    "Si está marcado, el addon no recomendará %s mediante [Usar objetos] salvo en un combate contra un jefe (o encuentro).  Si no está marcado, %s puede recomendarse en cualquier tipo de combate."
L["If specified, the addon will show this text in place of the auto-detected keybind text when recommending this ability.  This can be helpful if the addon incorrectly detects your keybindings."] =
    "Si lo rellenas, el addon muestra este texto en lugar del atajo detectado automáticamente al recomendar esta habilidad.  Es útil si el addon detecta mal tus atajos."
L["Default |cffffd100(none)|r"] = "Predeterminado |cffffd100(ninguno)|r"
L["If set above zero, the addon will only allow %s to be recommended via [Use Items] if there are at least this many detected enemies.\nSet to zero to ignore."] =
    "Si es mayor que cero, el addon solo recomienda %s mediante [Usar objetos] si hay al menos este número de enemigos detectados.\nCon cero se ignora."
L["If set above zero, the addon will only allow %s to be recommended via [Use Items] if there are this many detected enemies (or fewer).\nSet to zero to ignore."] =
    "Si es mayor que cero, el addon solo recomienda %s mediante [Usar objetos] si hay este número de enemigos detectados (o menos).\nCon cero se ignora."
L["The Cooldown Manager is not available: %s"] = "El gestor de tiempos de reutilización no está disponible: %s"
L["The Cooldown Manager is not available."] = "El gestor de tiempos de reutilización no está disponible."
L["On a bar: Hekili reads when it is up, and its stacks from Tracked Buffs and Tracked Bars."] =
    "En una barra: Hekili lee cuándo está activa, y sus acumulaciones, desde Beneficios rastreados y Barras rastreadas."
L["Not on a bar: Hekili estimates it. Show it in the game's Cooldown Settings, or let Hekili arrange the Cooldown Manager."] =
    "Sin barra: Hekili la estima. Muéstrala en los ajustes de los tiempos de reutilización del juego, o deja que Hekili organice el Gestor de tiempos de reutilización."
L["The Hekili layout is written and your own layout is saved. Reload to switch to it."] =
    "El diseño de Hekili está escrito y tu propio diseño está guardado. Recarga para cambiar a él."
L["Checking the Hekili layout after the reload."] = "Comprobando el diseño de Hekili tras la recarga."
L['Hekili arranges the Cooldown Manager: its layout "Hekili" is active and hidden. You can reorder it or add your own entries; keep the auras Hekili reads on Tracked Bars. Your own layout is saved.'] =
    'Hekili organiza el Gestor de tiempos de reutilización: su diseño "Hekili" está activo y oculto. Puedes reordenarlo o añadir tus propias entradas; mantén en Barras rastreadas las auras que lee Hekili. Tu propio diseño está guardado.'
L["An aura Hekili reads is not in the Hekili layout yet: update it (a reload)."] =
    "Un aura que lee Hekili aún no está en el diseño de Hekili: actualízalo (una recarga)."
L["You switched to another Cooldown Manager layout, so Hekili reads that one. To use the Hekili layout again, open /hekili > Cooldown Manager."] =
    "Cambiaste a otro diseño del Gestor de tiempos de reutilización, así que Hekili lee ese. Para volver a usar el diseño de Hekili, abre /hekili > Gestor de tiempos de reutilización."
L["Hekili stopped managing your Cooldown Manager because its layout was changed or removed in Cooldown Settings. To set it up again, open /hekili > Cooldown Manager."] =
    "Hekili dejó de gestionar tu Gestor de tiempos de reutilización porque su diseño se cambió o se eliminó en los ajustes de los tiempos de reutilización. Para configurarlo de nuevo, abre /hekili > Gestor de tiempos de reutilización."
L["Hekili stopped managing your Cooldown Manager because the Hekili layout no longer shows %s on a Tracked Bar. Put it back in Cooldown Settings, or open /hekili > Cooldown Manager and click Update or Restore."] =
    "Hekili dejó de gestionar tu Gestor de tiempos de reutilización porque el diseño de Hekili ya no muestra %s en Barras rastreadas. Vuelve a ponerla en los ajustes de los tiempos de reutilización, o abre /hekili > Gestor de tiempos de reutilización y haz clic en Actualizar o Restaurar."
L["The Cooldown Manager is turned off, so Hekili has to estimate your auras. Turn it on in the game options for better recommendations."] =
    "El Gestor de tiempos de reutilización está desactivado, así que Hekili tiene que estimar tus auras. Actívalo en las opciones del juego para obtener mejores recomendaciones."
L["The Hekili layout did not take after the reload, so your own layout is still in use. To try again, open /hekili > Cooldown Manager."] =
    "El diseño de Hekili no se aplicó tras la recarga, así que sigues usando tu propio diseño. Para intentarlo de nuevo, abre /hekili > Gestor de tiempos de reutilización."
L["The restore did not take: the Hekili layout is back after the reload. To try again, open /hekili > Cooldown Manager and click Restore."] =
    "La restauración no se aplicó: el diseño de Hekili volvió tras la recarga. Para intentarlo de nuevo, abre /hekili > Gestor de tiempos de reutilización y haz clic en Restaurar."
L["Not in combat: try again after combat."] = "No disponible en combate: vuelve a intentarlo después del combate."
L["No free layout slot (5 of 5 used): delete one in the game's Cooldown Settings, then try again."] =
    "No hay ningún hueco de diseño libre (5 de 5 en uso): borra uno en los ajustes de los tiempos de reutilización del juego y vuelve a intentarlo."
L["Turn on the Cooldown Manager in the game options first."] =
    "Activa primero el Gestor de tiempos de reutilización en las opciones del juego."
L["The Cooldown Manager offers none of the auras Hekili reads for this priority: nothing to arrange."] =
    "El Gestor de tiempos de reutilización no ofrece ninguna de las auras que lee Hekili para esta prioridad: no hay nada que organizar."
L["The layout write did not read back as written. Hekili tried to put back what was there."] =
    "El diseño escrito no se leyó tal como se escribió. Hekili intentó volver a poner lo que había."
L["Nothing to restore."] = "No hay nada que restaurar."
L["This game client has no Cooldown Manager layout support: nothing was changed."] =
    "Este cliente del juego no admite diseños del Gestor de tiempos de reutilización: no se cambió nada."
L["The Cooldown Manager's saved layouts cannot be read: nothing was changed."] =
    "No se pueden leer los diseños guardados del Gestor de tiempos de reutilización: no se cambió nada."
L["Reload now to finish the Cooldown Manager layout."] =
    "Recarga ahora para terminar el diseño del Gestor de tiempos de reutilización."
L["Reload now"] = "Recargar ahora"
L["Later"] = "Más tarde"
L["Your own layout is written back. Reload to finish."] =
    "Tu propio diseño se ha vuelto a escribir. Recarga para terminar."
L["Update the Hekili layout"] = "Actualizar el diseño de Hekili"
L["Use the Hekili layout"] = "Usar el diseño de Hekili"
L["Let Hekili arrange the Cooldown Manager"] = "Dejar que Hekili organice el Gestor de tiempos de reutilización"
L["Turn on the Cooldown Manager in the game options: it tells Hekili when your buffs and debuffs are up."] =
    "Activa el gestor de tiempos de reutilización (administrador de habilidades) en las opciones del juego: le dice a Hekili cuándo tienes activos tus beneficios y perjuicios."
L["Activate %s"] = "Activar %s"
L["Recommend for %s from now on. The choice is kept for your current talent tree: a talent swap to another tree activates the specialization chosen for that one (also |cFFFFD100/hekili spec name|r)."] =
    "Recomienda para %s a partir de ahora. La elección se guarda para tu árbol de talentos actual: si cambias a otro árbol, se activa la especialización que elegiste para ese (también |cFFFFD100/hekili spec nombre|r)."
L["|cFFFFD100Active|r"] = "|cFFFFD100Activa|r"
L["Specialization Settings"] = "Ajustes de especialización"
L["Core features and specialization options for %s."] = "Funciones básicas y opciones de especialización de %s."
L["No recommendations while this specialization is active."] =
    "Sin recomendaciones mientras esta especialización esté activa."
L["Priority"] = "Prioridad"
L["The addon will use the selected package when making its priority recommendations."] =
    "El addon usa el paquete elegido para sus recomendaciones de prioridad."
L["(none)"] = "(ninguno)"
L["Open and view this priority pack and its action lists."] =
    "Abre y consulta este paquete de prioridad y sus listas de acciones."
L["Unless otherwise specified in the priority, the selected potion will be recommended."] =
    "Salvo que la prioridad indique otra cosa, se recomienda la poción elegida."
L["Targeting"] = "Selección de objetivos"
L["Settings related to how enemies are identified and counted."] =
    "Ajustes sobre cómo se identifican y se cuentan los enemigos."
L["These settings control how targets are counted when generating ability recommendations.\n\nBy default, the number of targets is shown on the bottom-right of the primary icon in the Primary and AOE displays, unless only one target is detected.\n\nYour true in-game target is always counted. \n\n|cFFFF0000WARNING:|r 'Soft' targets from the Action Targeting system are not presently supported.\n\n"] =
    "Estos ajustes controlan cómo se cuentan los objetivos al generar las recomendaciones de habilidades.\n\nPor defecto, el número de objetivos aparece abajo a la derecha del icono principal en los paneles principal y de AoE, salvo que solo se detecte un objetivo.\n\nTu objetivo real del juego siempre cuenta. \n\n|cFFFF0000AVISO:|r los objetivos 'suaves' del sistema de selección de objetivos de acción aún no son compatibles.\n\n"
L["Your Target"] = "Tu objetivo"
L["Your actual target is always counted as an enemy, even if you do not have a target.\n\nThis setting cannot be disabled."] =
    "Tu objetivo real siempre cuenta como enemigo, aunque no tengas objetivo.\n\nEste ajuste no se puede desactivar."
L["Count Damaged Enemies"] = "Contar enemigos dañados"
L["If checked, targets you've damaged will be counted as a valid enemy for several seconds, distinguishing them from other enemies that you have not attacked.\n\n%s Auto-enabled when nameplates are disabled\n\n%s Recommended for |cffffd100ranged|r unable to use |cffffd100Pet-Based Target Detection|r"] =
    "Si está marcado, los objetivos que has dañado cuentan como enemigos válidos durante unos segundos, para distinguirlos de otros enemigos a los que no has atacado.\n\n%s Se activa automáticamente si las placas de nombre están desactivadas\n\n%s Recomendado para |cffffd100especializaciones a distancia|r si no puedes usar la |cffffd100detección de objetivos por mascota|r"
L["Damage Detection"] = "Detección por daño"
L["Include Enemies Damaged by Your Pets and Minions"] = "Incluir enemigos dañados por tus mascotas y esbirros"
L["If checked, the addon will count enemies that your pets or minions have hit (or hit you) within the past several seconds.  This may give misleading target counts if your pet/minions are spread out over the battlefield."] =
    "Si está marcado, el addon cuenta los enemigos a los que tus mascotas o esbirros han golpeado (o que te han golpeado a ti) en los últimos segundos.  Puede dar recuentos engañosos si tus mascotas o esbirros están repartidos por el campo de batalla."
L["Timeout"] = "Tiempo de espera"
L["Enemies will be counted until they have been ignored/undamaged for this period of time (or they die).\n\nIdeally, this period should reflect enough time that to continue to do AOE/cleave damage to enemies in this period, but not so long that enemies could have wandered out of range."] =
    "Los enemigos se cuentan hasta que pasan este tiempo sin que los ataques o dañes (o hasta que mueren).\n\nLo ideal es que el tiempo baste para seguir haciendo daño de AoE o cleave a los enemigos durante ese periodo, pero no tanto como para que se hayan alejado fuera de alcance."
L["Include Enemies With Your DOTs / Debuffs"] = "Incluir enemigos con tus DoT / perjuicios"
L["When checked, enemies that have your debuffs or damage-over-time effects will be counted as targets, regardless of their location on the battlefield.\n\nThis may not be ideal for melee specializations, as enemies may wander away after you've applied your dots/bleeds.  If |cFFFFD100Count Nameplates|r is enabled, enemies that are no longer in range will be filtered.\n\nRecommended for ranged specializations that will DoT multiple enemies and do not rely on the enemy being stacked for AOE damage."] =
    "Si está marcado, los enemigos con tus perjuicios o efectos de daño en el tiempo cuentan como objetivos, estén donde estén en el campo de batalla.\n\nPuede no ser lo ideal para especializaciones cuerpo a cuerpo, porque los enemigos pueden alejarse después de aplicarles tus DoT o sangrados.  Si |cFFFFD100Contar placas de nombre|r está activado, se filtran los enemigos que ya no están al alcance.\n\nRecomendado para especializaciones a distancia que aplican DoT a varios enemigos y no dependen de que estén agrupados para el daño de AoE."
L["Filter Off-Screen (Nameplate-less) Enemies"] = "Filtrar enemigos fuera de pantalla (sin placa)"
L["If checked, the damage-based target system will only count enemies that are on screen.  If unchecked, offscreen targets can be included in target counts.\n\n"] =
    "Si está marcado, el sistema de objetivos por daño solo cuenta enemigos que están en pantalla.  Si no, los objetivos fuera de pantalla pueden entrar en el recuento.\n\n"
L["|cFFFF0000Requires Enemy Nameplates|r"] = "|cFFFF0000Requiere placas de nombre de enemigos|r"
L["|cFF00FF00Requires Enemy Nameplates|r"] = "|cFF00FF00Requiere placas de nombre de enemigos|r"
L["Count Nameplates Near You"] = "Contar placas de nombre cercanas"
L["If checked, enemy nameplates within the specified radius of your character will be counted as enemy targets.\n\n%s Recommended for melee specializations using a range of 10 yds or fewer\n\n%s Ranged specializations count enemies in combat out to the radius; target swaps need it."] =
    "Si está marcado, las placas de nombre de enemigos dentro del radio indicado alrededor de tu personaje cuentan como objetivos enemigos.\n\n%s Recomendado para especializaciones cuerpo a cuerpo con un alcance de 10 m o menos\n\n%s Las especializaciones a distancia cuentan enemigos en combate hasta ese radio; el cambio de objetivo lo necesita."
L["Count Targets Near Your Pet"] = "Contar objetivos cerca de tu mascota"
L["If checked and properly configured, the addon will count targets near your pet as valid targets, when your target is also within range of your pet."] =
    "Si está marcado y bien configurado, el addon cuenta los objetivos cerca de tu mascota como objetivos válidos, cuando tu objetivo también está al alcance de tu mascota."
L["%s|w|r is on your action bar and will be used for all your %s pets."] =
    "%s|w|r está en tu barra de acción y se usará para todas tus mascotas de %s."
L["\n\n|cFFFF0000Requires pet ability on one of your action bars.|r"] =
    "\n\n|cFFFF0000Requiere una habilidad de mascota en una de tus barras de acción.|r"
L["\n\nEnemy nameplates are |cFF00FF00enabled|r and will be used to detect targets near your pet."] =
    "\n\nLas placas de nombre de enemigos están |cFF00FF00activadas|r y se usarán para detectar objetivos cerca de tu mascota."
L["\n\n|cFFFF0000Requires enemy nameplates.|r"] = "\n\n|cFFFF0000Requiere placas de nombre de enemigos.|r"
L["For pet-based detection to work, you must take an ability from your |cFF00FF00pet's spellbook|r and place it on one of |cFF00FF00your|r action bars.\n\n"] =
    "Para que funcione la detección por mascota, tienes que poner una habilidad del |cFF00FF00libro de hechizos de tu mascota|r en una de |cFF00FF00tus|r barras de acción.\n\n"
L["For %s, %s is recommended due to its range.  It will work for all your pets."] =
    "Para %s se recomienda %s por su alcance.  Funciona con todas tus mascotas."
L["\nAlternative(s): "] = "\nAlternativas: "
L["and %s."] = "y %s."
L["|cFFFF0000WARNING!|r  Pet-based target detection requires |cFFFFD100enemy nameplates|r to be enabled."] =
    "|cFFFF0000¡AVISO!|r  La detección de objetivos por mascota requiere tener activadas las |cFFFFD100placas de nombre de enemigos|r."
L["\n\n|cFFFF0000WARNING!|r  Pet-based target detection requires |cFFFFD100enemy nameplates|r to be enabled."] =
    "\n\n|cFFFF0000¡AVISO!|r  La detección de objetivos por mascota requiere tener activadas las |cFFFFD100placas de nombre de enemigos|r."
L["Nameplate Detection"] = "Detección por placas de nombre"
L["This feature requires that |cFFFFD100Show Enemy Nameplates|r and |cFFFFD100Show All Nameplates|r are both enabled."] =
    "Esta función requiere tener activadas |cFFFFD100Mostrar placas de nombre de enemigos|r y |cFFFFD100Mostrar todas las placas de nombre|r."
L["Show Enemy Nameplates"] = "Mostrar placas de nombre de enemigos"
L["If checked, enemy nameplates will be displayed and can be used to count enemy targets."] =
    "Si está marcado, se muestran las placas de nombre de enemigos y se pueden usar para contar objetivos enemigos."
L["Show All Nameplates"] = "Mostrar todas las placas de nombre"
L["If checked, all enemy nameplates (rather than just your target) will be displayed and can be used to count enemy targets."] =
    "Si está marcado, se muestran todas las placas de nombre de enemigos (no solo la de tu objetivo) y se pueden usar para contar objetivos enemigos."
L["Enemy Range Radius"] = "Radio de alcance de enemigos"
L["If |cFFFFD100Count Nameplates|r is enabled, enemies within this range will be included in target counts. Beyond 10 yards, only enemies in combat are counted.\n\nThis setting is only available if |cFFFFD100Show Enemy Nameplates|r and |cFFFFD100Show All Nameplates|r are both enabled."] =
    "Si |cFFFFD100Contar placas de nombre|r está activado, los enemigos dentro de este alcance entran en el recuento de objetivos. Más allá de 10 metros solo cuentan los enemigos en combate.\n\nEste ajuste solo está disponible si |cFFFFD100Mostrar placas de nombre de enemigos|r y |cFFFFD100Mostrar todas las placas de nombre|r están activadas."
L["Allow Target Swaps |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t"] =
    "Permitir cambio de objetivo |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t"
L["When target swapping is enabled, an icon (|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t) may be shown when you should use an ability on a different target.\n\nThis works well for some specs that simply want to apply a debuff to another target, but can be less-effective for specializations that are concerned with maintaining dots/debuffs based on their durations.\n\nThis feature is targeted for improvement in a future update."] =
    "Con el cambio de objetivo activado, puede aparecer un icono (|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t) cuando debes usar una habilidad en otro objetivo.\n\nFunciona bien para especializaciones que solo quieren aplicar un perjuicio a otro objetivo, pero puede ser menos eficaz para las que necesitan mantener DoT o perjuicios según su duración.\n\nEsta función se mejorará en una actualización futura."
L["Secondary Targets"] = "Objetivos secundarios"
L["Filter by Time-to-Die"] = "Filtrar por tiempo hasta morir"
L["When |cffffd100Recommend Target Swaps|r is checked, this value determines which targets are counted for target swapping purposes.  If set to 5, target swapping will not be recommended if no other target will live 5 seconds or longer.  This can be beneficial to avoid applying damage-over-time effects to a target that will die too quickly to be damaged by them.\n\nSet to 0 to count all detected targets."] =
    "Con |cffffd100Recomendar cambio de objetivo|r marcado, este valor decide qué objetivos cuentan para cambiar de objetivo.  Con 5, no se recomienda cambiar de objetivo si ningún otro va a vivir 5 segundos o más.  Así evitas aplicar efectos de daño en el tiempo a un objetivo que morirá antes de que hagan efecto.\n\nCon 0 cuentan todos los objetivos detectados."
L["Minimum Targets for Dedicated AOE Recommendations"] = "Objetivos mínimos para recomendaciones de AoE"
L['When the AOE display is shown (or AOE mode is active), its recommendations will assume that there are at least this many targets available. \n\nThis can be useful with the Dual display mode to guarantee your AOE priority is shown if it doesn\'t normally change until, for example, 5 targets. \n\nUsing a setting of 5 would make sure the right priority is followed for "AOE" mode. Different values may be optimal different specializations and builds.'] =
    'Cuando se muestra el panel de AoE (o el modo AoE está activo), sus recomendaciones suponen que hay al menos este número de objetivos disponibles. \n\nPuede ser útil con el modo de panel doble para asegurarte de que se muestra tu prioridad de AoE si normalmente no cambia hasta, por ejemplo, 5 objetivos. \n\nCon un valor de 5 te aseguras de seguir la prioridad correcta en el modo "AoE". El valor óptimo puede variar según la especialización y la build.'
L["Performance"] = "Rendimiento"
L["Frame Budget"] = "Presupuesto por fotograma"
L["This setting determines how much time can be used to calculate recommendations."] =
    "Este ajuste decide cuánto tiempo se puede dedicar a calcular recomendaciones."
L["\nThis setting determines how much time can be used to generate recommendations.\n\n|cFFFFD100• Higher values|r allow recommendations to |cFF00FF00update more quickly|r but may risk lowering your frame rate, especially when other addons are working at the same time.\n|cFFFFD100• Lower values|r mean recommendations may update more slowly but may |cFF00FF00preserve your frame rate|r.\n\nAdjust this budget to balance |cFF00FF00smooth gameplay|r and |cFF00FF00responsive recommendations|r. Use the highest value that feels smooth on your system without your screen freezing or stuttering.\n\n|cFF00B4FFDefault (recommended)|r: |cFFFFD10070%|r\n\n"] =
    "\nEste ajuste decide cuánto tiempo se puede dedicar a generar recomendaciones.\n\n|cFFFFD100• Valores más altos|r hacen que las recomendaciones se |cFF00FF00actualicen más rápido|r, pero pueden bajar tu tasa de fotogramas, sobre todo si otros addons trabajan a la vez.\n|cFFFFD100• Valores más bajos|r hacen que las recomendaciones se actualicen más despacio, pero |cFF00FF00conservan tu tasa de fotogramas|r.\n\nAjusta este presupuesto para equilibrar una |cFF00FF00partida fluida|r y unas |cFF00FF00recomendaciones ágiles|r. Usa el valor más alto con el que el juego siga fluido, sin que la imagen se congele ni se trabe.\n\n|cFF00B4FFPredeterminado (recomendado)|r: |cFFFFD10070%|r\n\n"
L["At |cFFFFD700%.1f FPS|r, a budget of |cFFFFD700%s%%|r allows up to |cFFFFD700%.2f ms|r of frame time per update. Recommendations that take longer to calculate will be delayed by at least 1 frame."] =
    "A |cFFFFD700%.1f FPS|r, un presupuesto del |cFFFFD700%s%%|r permite hasta |cFFFFD700%.2f ms|r de tiempo de fotograma por actualización. Las recomendaciones que tarden más en calcularse se retrasan al menos 1 fotograma."
L["Forecast"] = "Previsión"
L["Forecast window (s)"] = "Ventana de previsión (s)"
L["How far ahead the recommendations look for the next affordable action. A resource paid by swings can take longer to arrive than one that regenerates steadily; raise it if the queue sits empty while that resource builds."] =
    "Hasta dónde miran las recomendaciones para encontrar la siguiente acción para la que tendrás recursos. Un recurso que se genera con los golpes puede tardar más que uno que se regenera de forma constante; súbelo si la cola se queda vacía mientras se acumula ese recurso."
L["\nThis setting determines how far ahead the Primary and AOE recommendations look for the next affordable action, and how far the resource forecast runs.\n\n|cFFFFD100• Higher values|r show the next action while a resource paid by swings is still building, so the queue |cFF00FF00stays filled at the pull|r, at a small cost per recommendation that grows with the window.\n|cFFFFD100• Lower values|r |cFF00FF00cost less|r and suit a resource that regenerates steadily.\n\nThe other displays (Cooldowns, Defensives, Interrupts) keep their own |cFFFFD100Forecast Period|r in their display settings.\n\n|cFF00B4FFDefault|r: |cFFFFD10015 s|r\n\n"] =
    "\nEste ajuste decide hasta dónde miran las recomendaciones principal y de AoE para encontrar la siguiente acción para la que tendrás recursos, y hasta dónde llega la previsión de recursos.\n\n|cFFFFD100• Valores más altos|r muestran la siguiente acción mientras aún se acumula un recurso que se genera con los golpes, así que la cola |cFF00FF00sigue llena al empezar el combate|r, con un pequeño coste por recomendación que crece con la ventana.\n|cFFFFD100• Valores más bajos|r |cFF00FF00cuestan menos|r y van bien con un recurso que se regenera de forma constante.\n\nLos otros paneles (reutilizaciones, defensivas, interrupciones) tienen su propio |cFFFFD100periodo de previsión|r en sus ajustes de panel.\n\n|cFF00B4FFPredeterminado|r: |cFFFFD10015 s|r\n\n"
L["A separate Cooldowns, Defensives or Interrupts display with a longer Forecast Period makes the resource forecast run that far."] =
    "Un panel aparte de reutilizaciones, defensivas o interrupciones con un periodo de previsión más largo hace que la previsión de recursos llegue hasta ahí."
L["Current window: |cFF00FF00%s s|r"] = "Ventana actual: |cFF00FF00%s s|r"
L["%s Preferences"] = "Preferencias de %s"
L["No priorities on Forever for %s: Hekili Forever recommends nothing while this specialization is active."] =
    "No hay prioridades en Forever para %s: Hekili Forever no recomienda nada mientras esta especialización esté activa."
L["Priorities"] = "Prioridades"
L["Priorities (or action packs) are bundles of action lists used to make recommendations for each specialization."] =
    "Las prioridades (o paquetes de acciones) son conjuntos de listas de acciones que se usan para hacer recomendaciones para cada especialización."
L["Priorities (or action packs) are bundles of action lists used to make recommendations for each specialization.  They can be customized and shared.  |cFFFF0000Imported SimulationCraft priorities often require some translation before they will work with this addon.  No support is offered for customized or imported priorities.|r"] =
    "Las prioridades (o paquetes de acciones) son conjuntos de listas de acciones que se usan para hacer recomendaciones para cada especialización.  Se pueden personalizar y compartir.  |cFFFF0000Las prioridades importadas de SimulationCraft suelen necesitar alguna adaptación antes de funcionar con este addon.  No se ofrece soporte para prioridades personalizadas o importadas.|r"
L["Create a New Priority"] = "Crear una prioridad nueva"
L["Priority Name"] = "Nombre de la prioridad"
L["Enter a new, unique name for this package.  Only alphanumeric characters, spaces, underscores, and apostrophes are allowed."] =
    "Escribe un nombre nuevo y único para este paquete.  Solo se permiten caracteres alfanuméricos, espacios, guiones bajos y apóstrofos."
L["Please specify a unique pack name."] = "Indica un nombre de paquete único."
L["UseItems is a reserved name."] = "UseItems es un nombre reservado."
L["Don't get smart, missy."] = "No te pases de listo."
L["Only alphanumeric characters, spaces, underscores, and apostrophes are allowed in pack names."] =
    "En los nombres de paquete solo se permiten caracteres alfanuméricos, espacios, guiones bajos y apóstrofos."
L["Specialization"] = "Especialización"
L["Create New Pack"] = "Crear paquete nuevo"
L["Import / Export"] = "Importar / Exportar"
L["Priorities can be Imported or Exported using encoded strings."] =
    "Las prioridades se pueden importar o exportar con cadenas codificadas."
L["|cFF1EFF00Import / Export|r"] = "|cFF1EFF00Importar / Exportar|r"
L["|cFFFF0000No support is offered for custom or imported priorities from elsewhere.|r\n\n|cFF00CCFFThe default priorities included within the addon are kept up to date, are compatible with your character, and do not require additional changes.|r\n\nPaste a Priority import string in the box below to begin."] =
    "|cFFFF0000No se ofrece soporte para prioridades personalizadas o importadas de otros sitios.|r\n\n|cFF00CCFFLas prioridades predeterminadas incluidas en el addon están al día, son compatibles con tu personaje y no necesitan cambios.|r\n\nPega abajo una cadena de importación de prioridad para empezar."
L["Import Priority"] = "Importar prioridad"
L["Pack Name"] = "Nombre del paquete"
L["Pack Date"] = "Fecha del paquete"
L["Pack Specialization"] = "Especialización del paquete"
L["No Specialization Set"] = "Sin especialización"
L["The imported Priority has no lists included."] = "La prioridad importada no incluye listas."
L["The imported Priority has one action list:  %s."] = "La prioridad importada tiene una lista de acciones:  %s."
L["The imported Priority has two action lists:  %s and %s."] =
    "La prioridad importada tiene dos listas de acciones:  %s y %s."
L["The imported Priority has the following lists included:  "] = "La prioridad importada incluye estas listas:  "
L["%s, and %s."] = "%s y %s."
L['You already have a "%s" Priority.\nOverwrite it?'] = 'Ya tienes una prioridad "%s".\n¿Quieres sobrescribirla?'
L['Create a new Priority named "%s" from the imported data?'] =
    '¿Crear una prioridad nueva llamada "%s" con los datos importados?'
L["Select a Priority pack to export."] = "Elige un paquete de prioridad para exportar."
L["Priority Export String"] = "Cadena de exportación"
L["Press CTRL+A to select, then CTRL+C to copy."] = "Pulsa CTRL+A para seleccionar y luego CTRL+C para copiar."
L["Summary"] = "Resumen"
L["This is a default priority package.  It will be automatically updated when the addon is updated.  If you want to customize this priority, make a copy by clicking |TInterface\\Addons\\Hekili\\Textures\\WhiteCopy:0|t.|r"] =
    "Este es un paquete de prioridad predeterminado.  Se actualiza automáticamente cuando se actualiza el addon.  Si quieres personalizar esta prioridad, haz una copia pulsando |TInterface\\Addons\\Hekili\\Textures\\WhiteCopy:0|t.|r"
L["Active"] = "Activo"
L["If checked, the addon's recommendations for this specialization are based on this priority package."] =
    "Si está marcado, las recomendaciones del addon para esta especialización se basan en este paquete de prioridad."
L["Only alphanumeric characters, spaces, parentheses, underscores, and apostrophes are allowed in pack names."] =
    "En los nombres de paquete solo se permiten caracteres alfanuméricos, espacios, paréntesis, guiones bajos y apóstrofos."
L["Copy Priority"] = "Copiar prioridad"
L["Create a copy of this priority pack?"] = "¿Crear una copia de este paquete de prioridad?"
L["Reload Priority"] = "Recargar prioridad"
L["Reload this priority pack from defaults?"] = "¿Recargar este paquete de prioridad con los valores predeterminados?"
L["Delete Priority"] = "Eliminar prioridad"
L["Delete this priority package?"] = "¿Eliminar este paquete de prioridad?"
L["Source"] = "Origen"
L["If this Priority was generated with a SimulationCraft profile, the profile can be stored or retrieved here.  The profile can also be re-imported or overwritten with a newer profile."] =
    "Si esta prioridad se generó con un perfil de SimulationCraft, aquí puedes guardar o recuperar el perfil.  También puedes volver a importarlo o sustituirlo por un perfil más reciente."
L["If the Priority is based on a SimulationCraft profile or a popular guide, it is a good idea to provide a link to the source (especially before sharing)."] =
    "Si la prioridad se basa en un perfil de SimulationCraft o en una guía conocida, conviene poner un enlace al origen (sobre todo antes de compartirla)."
L["Author"] = "Autor"
L["The author field is automatically filled out when creating a new Priority.  You can update it here."] =
    "El campo de autor se rellena automáticamente al crear una prioridad nueva.  Puedes cambiarlo aquí."
L["Last Updated"] = "Última actualización"
L["This date is automatically updated when any changes are made to the action lists for this Priority."] =
    "Esta fecha se actualiza sola cuando cambias las listas de acciones de esta prioridad."
L["Priority (SimulationCraft Action Priority List)"] = "Prioridad (lista de prioridades de acciones de SimulationCraft)"
L["If this pack's action lists were imported from a SimulationCraft profile, the profile is included here."] =
    "Si las listas de acciones de este paquete se importaron de un perfil de SimulationCraft, el perfil se incluye aquí."
L["Changes will not be applied until Import is clicked."] = "Los cambios no se aplican hasta que pulses Importar."
L["|cFFFF0000You do not need to import a SimulationCraft profile to use this addon. No support is offered for custom or imported priorities from elsewhere.|r\n\n|cFF00CCFFThe default priorities included within the addon are kept up to date, are compatible with your character, and do not require additional changes.|r\n\n"] =
    "|cFFFF0000No necesitas importar un perfil de SimulationCraft para usar este addon. No se ofrece soporte para prioridades personalizadas o importadas de otros sitios.|r\n\n|cFF00CCFFLas prioridades predeterminadas incluidas en el addon están al día, son compatibles con tu personaje y no necesitan cambios.|r\n\n"
L["%sImport"] = "%sImportar"
L["Clear existing action list(s) and load the priority above."] =
    "Borra las listas de acciones actuales y carga la prioridad de arriba."
L["You must be in the |T%d:0|t |cFFFFD100%s|r specialization to import this priority."] =
    "Tienes que estar en la especialización |T%d:0|t |cFFFFD100%s|r para importar esta prioridad."
L["\n|cFF00CCFFBefore trying to import a profile, please consider the following:|r\n\n |cFFFFD100•|r SimulationCraft action lists tend not to change significantly for individual characters.  The profiles are written to include conditions that work for all gear, talent, and other factors combined.\n\n |cFFFFD100•|r Most SimulationCraft action lists require some additional customization to work with the addon.  For example, |cFFFFD100target_if|r works, but very little can be detected on enemies you are not targeting; with |cFFFFD100min:|r or |cFFFFD100max:|r it has no effect, because Hekili cannot compare enemies.\n\n |cFFFFD100•|r Some SimulationCraft action profiles are revised for the addon to be more efficient and use less processing time.\n\n |cFFFFD100•|r This feature has been left in for tinkerers and advanced users.\n\n"] =
    "\n|cFF00CCFFAntes de importar un perfil, ten en cuenta lo siguiente:|r\n\n |cFFFFD100•|r Las listas de acciones de SimulationCraft no suelen cambiar mucho de un personaje a otro.  Los perfiles se escriben con condiciones que sirven para todo el equipo, los talentos y demás factores a la vez.\n\n |cFFFFD100•|r La mayoría de las listas de acciones de SimulationCraft necesitan algún ajuste para funcionar con el addon.  Por ejemplo, |cFFFFD100target_if|r funciona, pero muy poco se puede detectar en enemigos que no son tu objetivo; con |cFFFFD100min:|r o |cFFFFD100max:|r no tiene efecto, porque Hekili no puede comparar enemigos.\n\n |cFFFFD100•|r Algunos perfiles de acciones de SimulationCraft se revisan para que el addon sea más eficiente y gaste menos tiempo de proceso.\n\n |cFFFFD100•|r Esta función se ha dejado para quienes quieren experimentar y para usuarios avanzados.\n\n"
L["Import Log"] = "Registro de importación"
L["Action Lists"] = "Listas de acciones"
L["Action Lists are used to determine which abilities should be used at what time."] =
    "Las listas de acciones deciden qué habilidades usar y cuándo."
L["Action List"] = "Lista de acciones"
L["Select the action list to view or modify."] = "Elige la lista de acciones que quieres ver o modificar."
L["Create a New Action List"] = "Crear una lista de acciones nueva"
L["Delete this Action List"] = "Eliminar esta lista de acciones"
L["Delete this action list?"] = "¿Eliminar esta lista de acciones?"
L["Entry"] = "Entrada"
L["Select the entry to modify in this action list.\n\nEntries in red are disabled, have no action set, have a conditional error, or use actions that are disabled/toggled off."] =
    "Elige la entrada de esta lista de acciones que quieres modificar.\n\nLas entradas en rojo están desactivadas, no tienen acción, tienen un error en la condición o usan acciones desactivadas o con el interruptor apagado."
L["Unassigned"] = "Sin asignar"
L["reset |cff00ccff%s|r"] = "restablecer |cff00ccff%s|r"
L["unassigned"] = "sin asignar"
L["|cff00ccff%s|r default = |cffffd100%s|r"] = "|cff00ccff%s|r predeterminado = |cffffd100%s|r"
L["set |cff00ccff%s|r = |cffffd100%s|r"] = "fijar |cff00ccff%s|r = |cffffd100%s|r"
L["nothing"] = "nada"
L["%s, if |cffffd100%s|r"] = "%s, si |cffffd100%s|r"
L["|cff00ccff(not set)|r"] = "|cff00ccff(sin fijar)|r"
L["|cff00ccff(not found)|r"] = "|cff00ccff(no encontrado)|r"
L["Delete this entry?"] = "¿Eliminar esta entrada?"
L["If disabled, this entry will not be shown even if its criteria are met."] =
    "Si está desactivada, esta entrada no se muestra aunque se cumplan sus criterios."
L["Action"] = "Acción"
L["Select the action that will be recommended when this entry's criteria are met."] =
    "Elige la acción que se recomendará cuando se cumplan los criterios de esta entrada."
L["Specify the buff to remove."] = "Indica el beneficio que quieres quitar."
L["Specify the rotation window to open or close."] = "Indica la ventana de rotación que quieres abrir o cerrar."
L["Specify the action to cancel; the result is that the addon will allow the channel to be removed immediately."] =
    "Indica la acción que quieres cancelar; así el addon permite cortar la canalización de inmediato."
L["When checked, this entry waits until the player has enough energy for the ability's full bonus from extra energy."] =
    "Si está marcado, esta entrada espera hasta que tengas energía suficiente para la bonificación completa de la habilidad por energía extra."
L["Captions are |cFFFF0000very|r short descriptions that can appear on the icon of a recommended ability.\n\nThis can be useful for understanding why an ability was recommended at a particular time.\n\nRequires Captions to be enabled on each display."] =
    "Los rótulos son descripciones |cFFFF0000muy|r breves que pueden aparecer en el icono de una habilidad recomendada.\n\nPueden ayudarte a entender por qué se recomendó una habilidad en un momento concreto.\n\nRequiere tener activados los rótulos en cada panel."
L["Text shown on the recommendation while the Label Condition (if any) holds, e.g. a downranking note."] =
    "Texto que se muestra en la recomendación mientras se cumpla la condición de etiqueta (si la hay), por ejemplo, una nota para usar un rango inferior."
L["If entered, the Label shows only while this is true."] =
    "Si la rellenas, la etiqueta solo se muestra mientras esto sea cierto."
L["A texture file ID or path to show on the recommendation in place of the ability's icon while the Icon Condition (if any) holds. A path is resolved when the list loads; a bare file ID is not checked."] =
    "ID o ruta de un archivo de textura que se muestra en la recomendación en lugar del icono de la habilidad mientras se cumpla la condición de icono (si la hay). La ruta se resuelve al cargar la lista; un ID de archivo sin ruta no se comprueba."
L["Not a texture file; this line's icon is not overridden."] =
    "No es un archivo de textura; el icono de esta línea no se sustituye."
L["If entered, the Icon shows only while this is true."] =
    "Si la rellenas, el icono solo se muestra mientras esto sea cierto."
L["Condition"] = "Condición"
L["This allows you to provide text that explains this entry, which will show when you Pause and mouseover the ability to see why this entry was recommended."] =
    "Aquí puedes escribir un texto que explique esta entrada; se mostrará cuando pauses y pases el cursor por encima de la habilidad para ver por qué se recomendó."
L["Specify a name for this variable.  Variables must be lowercase with no spaces or symbols aside from the underscore."] =
    "Indica un nombre para esta variable.  Las variables van en minúsculas, sin espacios ni símbolos salvo el guion bajo."
L["Variables must be at least 3 characters in length."] = "Las variables deben tener al menos 3 caracteres."
L["Invalid characters entered.  Try again."] = "Hay caracteres no válidos.  Inténtalo de nuevo."
L["Set Default Value"] = "Fijar valor predeterminado"
L["Not Set"] = "Sin fijar"
L["Pool for Next Entry (%s)"] = "Acumular para la siguiente (%s)"
L["If checked, the addon will pool resources until the next entry has enough resources to use."] =
    "Si está marcado, el addon acumula recursos hasta que la siguiente entrada tenga recursos suficientes para usarse."
L["Pooling Time"] = "Tiempo de acumulación"
L["Kept with the line and in exports, but it has no effect here: the entries below this one wait while its conditions are true, and are shown from the time they stop being true."] =
    "Se conserva con la línea y en las exportaciones, pero aquí no tiene efecto: las entradas debajo de esta esperan mientras sus condiciones se cumplen, y se muestran desde el momento en que dejan de cumplirse."
L["Specify the amount of extra resources to pool in addition to what is needed for the next entry."] =
    "Cantidad de recursos extra que acumular además de lo que necesita la siguiente entrada."
L["Specify Conditions that must be met for this action to be recommended or used in generating recommendations."] =
    "Indica las condiciones que deben cumplirse para recomendar esta acción o usarla al generar recomendaciones."
L["Provide the value to store (or calculate) when this variable is invoked.\n\nIf Conditions are provided, this value is set when Conditions are met."] =
    "Indica el valor que se guarda (o calcula) cuando se invoca esta variable.\n\nSi hay condiciones, este valor se fija cuando se cumplen."
L["Provide the value to store (or calculate) if Conditions are not met."] =
    "Indica el valor que se guarda (o calcula) si no se cumplen las condiciones."
L["Display"] = "Mostrar"
L["Show Unused Modifiers (if applicable)"] = "Mostrar modificadores sin usar (si procede)"
L["If checked, additional modifiers that are not currently used by this entry."] =
    "Si está marcado, se muestran modificadores adicionales que esta entrada no usa ahora."
L["If checked, the addon will check each available target and show whether to switch targets."] =
    "Si está marcado, el addon revisa cada objetivo disponible y muestra si debes cambiar de objetivo."
L["If cycle targets is checked, the addon will check up to the specified number of targets."] =
    "Si recorrer objetivos está marcado, el addon revisa hasta este número de objetivos."
L["If checked, this entry can only be recommended when your character movement matches the setting."] =
    "Si está marcado, esta entrada solo se recomienda cuando el movimiento de tu personaje coincide con el ajuste."
L["If set, this entry can only be recommended when your movement matches the setting."] =
    "Si está fijado, esta entrada solo se recomienda cuando tu movimiento coincide con el ajuste."
L["If checked, this entry can be checked even if the global cooldown (GCD) is active."] =
    "Si está marcado, esta entrada se puede comprobar aunque el tiempo de reutilización global (GCD) esté activo."
L["If checked, this entry can be checked even if you are already casting or channeling."] =
    "Si está marcado, esta entrada se puede comprobar aunque ya estés lanzando o canalizando."
L["If checked, this entry can only be used if you are channeling another spell."] =
    "Si está marcado, esta entrada solo se puede usar si estás canalizando otro hechizo."
L["Timeline style: 0 is off; a tier (1 highest) makes this entry a focus candidate. When it is predicted within the focus horizon it takes the Now circle; the lowest tier wins, then the soonest."] =
    "Estilo Línea temporal: 0 lo desactiva; un nivel (1 es el más alto) convierte esta entrada en candidata de foco. Cuando se prevé dentro del horizonte de foco, ocupa el círculo de ahora; gana el nivel más bajo y, después, la más próxima."
L["If set, this entry cannot be recommended unless this time has passed since the last time the ability was used."] =
    "Si está fijado, esta entrada no se puede recomendar hasta que pase este tiempo desde el último uso de la habilidad."
L["If checked, the Conditions (above) must be met immediately for this action to be recommended or used."] =
    "Si está marcado, las condiciones (de arriba) deben cumplirse en ese mismo momento para recomendar o usar esta acción."
L["If entered, these Immediate Criteria must be met before the Conditions above will be tested."] =
    "Si los rellenas, estos criterios inmediatos deben cumplirse antes de comprobar las condiciones de arriba."
L["List Name"] = "Nombre de la lista"
L["Action list names should be at least 2 characters in length."] =
    "Los nombres de lista de acciones deben tener al menos 2 caracteres."
L["There is already an action list by that name."] = "Ya hay una lista de acciones con ese nombre."
L["Only alphanumeric characters and underscores can be used in list names."] =
    "En los nombres de lista solo se pueden usar caracteres alfanuméricos y guiones bajos."
L["Add List"] = "Añadir lista"
L["Cancel"] = "Cancelar"
L["Create New Entry"] = "Crear entrada nueva"
L["|cff777777<No message provided>|r"] = "|cff777777<Sin mensaje>|r"
L["|cffa0a0ffAutomatic Stress Test:|r "] = "|cffa0a0ffPrueba de estrés automática:|r "
L["|cffff0000WARNING:|r There are unresolved Warnings related to this priority. Please review before exporting."] =
    "|cffff0000AVISO:|r hay avisos sin resolver relacionados con esta prioridad. Revísalos antes de exportar."
L["|cffffff00NOTICE:|r There are unresolved Warnings since reloading the UI. These may not be related to this priority."] =
    "|cffffff00NOTA:|r hay avisos sin resolver desde que recargaste la interfaz. Puede que no tengan que ver con esta prioridad."
L["|cff00ff00No warnings or errors detected!|r\n"] = "|cff00ff00¡No se han detectado avisos ni errores!|r\n"
L["Stress Test Results"] = "Resultados de la prueba de estrés"
L["Toggles"] = "Interruptores"
L["Toggles are keybindings that can be used to control which abilities may be recommended and where they are displayed."] =
    "Los interruptores son atajos de teclado que controlan qué habilidades se pueden recomendar y dónde se muestran."
L["Damage Cooldowns"] = "Reutilizaciones de daño"
L["Toggle Major and Minor Cooldowns to ensure they are recommended at ideal times."] =
    "Alterna las reutilizaciones mayores y menores para que se recomienden en el mejor momento."
L["Major Cooldowns"] = "Reutilizaciones mayores"
L["Set a key to toggle recommendations of Major Cooldowns on or off."] =
    "Asigna una tecla para activar o desactivar las recomendaciones de reutilizaciones mayores."
L["Enable Major Cooldowns"] = "Activar reutilizaciones mayores"
L["If checked, abilities and items that require the |cFFFFD100Major Cooldowns|r toggle can be recommended.\n\nThis toggle generally applies to major damage abilities with cooldowns of 60 seconds or greater.\n\nAbilities may be added/removed from this toggle in |cFFFFD100Abilities|r and/or |cFFFFD100Gear and Items|r sections."] =
    "Si está marcado, se pueden recomendar las habilidades y objetos que requieren el interruptor |cFFFFD100Reutilizaciones mayores|r.\n\nEste interruptor suele aplicarse a habilidades de daño importantes con un tiempo de reutilización de 60 segundos o más.\n\nPuedes añadir o quitar habilidades de este interruptor en las secciones |cFFFFD100Habilidades|r y/o |cFFFFD100Equipo y objetos|r."
L["Show in Separate %s Cooldowns Display"] = "Mostrar en panel %s de reutilizaciones aparte"
L["If checked, abilities controlled by this toggle will be shown separately in your |W%s |cFFFFD100Major Cooldowns|r|w display when the toggle is enabled.\n\nThis is an experimental feature and may not work well for some specializations."] =
    "Si está marcado, las habilidades que controla este interruptor se muestran aparte en tu panel |W%s |cFFFFD100Reutilizaciones mayores|r|w cuando el interruptor está activado.\n\nEs una función experimental y puede no funcionar bien en algunas especializaciones."
L["Active During %s"] = "Activo durante %s"
L["If checked, when any %s effect is active, the |cFFFFD100Major Cooldowns|r toggle will be treated as enabled, even if unchecked."] =
    "Si está marcado, mientras cualquier efecto de %s esté activo, el interruptor |cFFFFD100Reutilizaciones mayores|r cuenta como activado aunque no esté marcado."
L["If checked, when %s is active, the |cFFFFD100Major Cooldowns|r toggle will be treated as enabled, even if unchecked."] =
    "Si está marcado, mientras %s esté activo, el interruptor |cFFFFD100Reutilizaciones mayores|r cuenta como activado aunque no esté marcado."
L["Minor Cooldowns"] = "Reutilizaciones menores"
L["Set a key to toggle recommendations of Minor Cooldowns on or off."] =
    "Asigna una tecla para activar o desactivar las recomendaciones de reutilizaciones menores."
L["Enable Minor Cooldowns"] = "Activar reutilizaciones menores"
L["If checked, abilities that require the |cFFFFD100Minor Cooldowns|r toggle can be recommended.\n\nThis toggle generally applies to damage-boosting abilities with a cooldown of 30 to 60 seconds, or abilities that you may want to control separately from your major cooldowns.\n\nAbilities may be added/removed from this toggle in |cFFFFD100Abilities|r and/or |cFFFFD100Gear and Items|r sections."] =
    "Si está marcado, se pueden recomendar las habilidades que requieren el interruptor |cFFFFD100Reutilizaciones menores|r.\n\nEste interruptor suele aplicarse a habilidades que aumentan el daño con un tiempo de reutilización de 30 a 60 segundos, o a habilidades que quieres controlar aparte de tus reutilizaciones mayores.\n\nPuedes añadir o quitar habilidades de este interruptor en las secciones |cFFFFD100Habilidades|r y/o |cFFFFD100Equipo y objetos|r."
L["Auto-Enable when |cFFFFD100Major Cooldowns|r Active"] = "Activar con |cFFFFD100Reutilizaciones mayores|r activas"
L["If checked, when |cFFFFD100Major Cooldowns|r are enabled (or auto-enabled), your |cFFFFD100Minor Cooldowns|r may be recommended even if the toggle itself is not checked."] =
    "Si está marcado, cuando |cFFFFD100Reutilizaciones mayores|r está activado (a mano o automáticamente), se pueden recomendar tus |cFFFFD100Reutilizaciones menores|r aunque su interruptor no esté marcado."
L["Set a key to toggle recommendations of Potions on or off."] =
    "Asigna una tecla para activar o desactivar las recomendaciones de pociones."
L["Enable Potions"] = "Activar pociones"
L["If checked, abilities that require the |cFFFFD100Potions|r toggle can be recommended."] =
    "Si está marcado, se pueden recomendar las habilidades que requieren el interruptor |cFFFFD100Pociones|r."
L["If checked, when |cFFFFD100Major Cooldowns|r are enabled (or auto-enabled), your |cFFFFD100Potions|r may be recommended even if the toggle itself is not checked."] =
    "Si está marcado, cuando |cFFFFD100Reutilizaciones mayores|r está activado (a mano o automáticamente), se pueden recomendar tus |cFFFFD100Pociones|r aunque su interruptor no esté marcado."
L["Toggle whether priorities that move to reach the next ability show it out of range."] =
    "Alterna si las prioridades que se mueven para llegar a la siguiente habilidad la muestran fuera de alcance."
L["Set a key to toggle Movement on or off."] = "Asigna una tecla para activar o desactivar el movimiento."
L["Enable Movement"] = "Activar movimiento"
L["If checked, a priority that moves to reach its next ability shows that ability while you are out of range, tinted as out of range. If unchecked, the ability is hidden until you are in range."] =
    "Si está marcado, una prioridad que se mueve para llegar a su siguiente habilidad muestra esa habilidad mientras estás fuera de alcance, teñida como fuera de alcance. Si no, la habilidad se oculta hasta que estés al alcance."
L["Interrupts and Defensives"] = "Interrupciones y defensivas"
L["Toggle Interrupts (and other utility) and Defensives as needed."] =
    "Alterna las interrupciones (y otras utilidades) y las defensivas según lo necesites."
L["Set a key to toggle recommendations of Interrupts (or utility abilities) on or off."] =
    "Asigna una tecla para activar o desactivar las recomendaciones de interrupciones (o habilidades de utilidad)."
L["Enable Interrupts"] = "Activar interrupciones"
L["If checked, abilities that require the |cFFFFD100Interrupts|r toggle can be recommended"] =
    "Si está marcado, se pueden recomendar las habilidades que requieren el interruptor |cFFFFD100Interrupciones|r"
L["Show in Separate %s Interrupts Display"] = "Mostrar en panel %s de interrupciones aparte"
L["If checked, abilities that require the |cFFFFD100Interrupts|r toggle will be shown separately in your %s Interrupts display."] =
    "Si está marcado, las habilidades que requieren el interruptor |cFFFFD100Interrupciones|r se muestran aparte en tu panel %s de interrupciones."
L["Interrupt Timing"] = "Momento de interrupción"
L["By default, interrupts are recommended when an enemy's cast has 0.25 seconds (or less) remaining.\n\nIf set to 2, an interrupt could be recommended when the cast has less than 2 seconds remaining.\n\nAn interrupt that triggers the global cooldown is recommended earlier, once your usual global cooldown plus this time remain."] =
    "Por defecto, las interrupciones se recomiendan cuando al lanzamiento del enemigo le quedan 0.25 segundos (o menos).\n\nCon 2, se podría recomendar una interrupción cuando al lanzamiento le quedan menos de 2 segundos.\n\nUna interrupción que activa el tiempo de reutilización global se recomienda antes, cuando solo quedan tu tiempo de reutilización global habitual más este tiempo."
L["Set a key to toggle recommendations of Defensives on or off.\n\nThis toggle applies primarily to Tank specializations."] =
    "Asigna una tecla para activar o desactivar las recomendaciones de defensivas.\n\nEste interruptor se aplica sobre todo a especializaciones de tanque."
L["Enable Defensives"] = "Activar defensivas"
L["If checked, abilities that require the |cFFFFD100Defensives|r toggle can be recommended.\n\nThis toggle applies primarily to Tank specializations."] =
    "Si está marcado, se pueden recomendar las habilidades que requieren el interruptor |cFFFFD100Defensivas|r.\n\nEste interruptor se aplica sobre todo a especializaciones de tanque."
L["Show in Separate %s Defensives Display"] = "Mostrar en panel %s de defensivas aparte"
L["If checked, defensive/mitigation abilities will be shown separately in your |W%s |cFFFFD100Defensives|r|w display.\n\nThis toggle applies primarily to Tank specializations."] =
    "Si está marcado, las habilidades defensivas o de mitigación se muestran aparte en tu panel |W%s |cFFFFD100Defensivas|r|w.\n\nEste interruptor se aplica sobre todo a especializaciones de tanque."
L["Display Control"] = "Control de paneles"
L["Cycle through your preferred Display Modes using the keybinding you select."] =
    "Recorre tus modos de panel preferidos con el atajo que elijas."
L["Display Mode"] = "Modo de panel"
L["Pressing this binding will cycle your Display Mode through the options checked below."] =
    "Al pulsar este atajo, el modo de panel pasa por las opciones marcadas abajo."
L["Select Display Mode"] = "Elegir modo de panel"
L["Select your Display Mode."] = "Elige tu modo de panel."
L["Automatic"] = "Automático"
L["Single-Target"] = "Objetivo único"
L["AOE (Multi-Target)"] = "AoE (varios objetivos)"
L["Fixed Dual Display"] = "Doble fijo"
L["Reactive Dual Display"] = "Doble reactivo"
L["Select the |cFFFFD100Display Modes|r that you wish to use.  Each time you press your |cFFFFD100Display Mode|r keybinding, the addon will switch to the next checked mode."] =
    "Elige los |cFFFFD100modos de panel|r que quieres usar.  Cada vez que pulses tu atajo de |cFFFFD100Modo de panel|r, el addon pasa al siguiente modo marcado."
L["(Default)"] = "(Predeterminado)"
L["If checked, the Display Mode toggle can select Automatic mode.\n\nThe Primary display shows recommendations based upon the detected number of enemies (based on your specialization's options)."] =
    "Si está marcado, el interruptor de modo de panel puede elegir el modo automático.\n\nEl panel principal muestra recomendaciones según el número de enemigos detectados (según las opciones de tu especialización)."
L["%s Uses Primary Display\n%s Recommendations based on Targets Detected"] =
    "%s Usa el panel principal\n%s Recomendaciones según los objetivos detectados"
L["If checked, the Display Mode toggle can select Single-Target mode.\n\nThe Primary display shows recommendations as though you have one target (even if more targets are detected)."] =
    "Si está marcado, el interruptor de modo de panel puede elegir el modo de objetivo único.\n\nEl panel principal muestra recomendaciones como si tuvieras un solo objetivo (aunque se detecten más)."
L["%s Uses Primary Display\n%s Recommendations based on 1 Target\n%s Useful when Focusing Damage on a High-Priority Enemy"] =
    "%s Usa el panel principal\n%s Recomendaciones para 1 objetivo\n%s Útil para centrar el daño en un enemigo prioritario"
L["If checked, the Display Mode toggle can select AOE mode.\n\nThe Primary display shows recommendations as though you have at least |cFFFFD100%d|r targets (even if fewer are detected).\n\nThe number of targets is set in your specialization's options."] =
    "Si está marcado, el interruptor de modo de panel puede elegir el modo AoE.\n\nEl panel principal muestra recomendaciones como si tuvieras al menos |cFFFFD100%d|r objetivos (aunque se detecten menos).\n\nEl número de objetivos se fija en las opciones de tu especialización."
L["%s Uses Primary Display\n%s Recommendations based on at least |cFFFFD100%d|r Targets\n"] =
    "%s Usa el panel principal\n%s Recomendaciones para al menos |cFFFFD100%d|r objetivos\n"
L["Dual"] = "Doble"
L["If checked, the Display Mode toggle can select Dual mode.\n\nThe Primary display shows single-target recommendations and the AOE display shows recommendations for |cFFFFD100%d|r or more targets (even if fewer are detected).\n\nThe number of AOE targets is set in your specialization's options."] =
    "Si está marcado, el interruptor de modo de panel puede elegir el modo doble.\n\nEl panel principal muestra recomendaciones de objetivo único y el panel de AoE muestra recomendaciones para |cFFFFD100%d|r objetivos o más (aunque se detecten menos).\n\nEl número de objetivos de AoE se fija en las opciones de tu especialización."
L["%s Uses Two Displays: Primary and AOE\n%s Primary Display's Recommendations based on 1 Target\n%s AOE Display's Recommendations based on at least |cFFFFD100%d|r Targets\n%s Useful for Ranged Specializations using Damage-Based Target Detection\n"] =
    "%s Usa dos paneles: principal y AoE\n%s Recomendaciones del panel principal para 1 objetivo\n%s Recomendaciones del panel de AoE para al menos |cFFFFD100%d|r objetivos\n%s Útil para especializaciones a distancia con detección de objetivos por daño\n"
L["If checked, the Display Mode toggle can select Reactive mode.\n\nThe Primary display shows single-target recommendations, while the AOE display remains hidden until/unless |cFFFFD100%d|r or more targets are detected."] =
    "Si está marcado, el interruptor de modo de panel puede elegir el modo reactivo.\n\nEl panel principal muestra recomendaciones de objetivo único, y el panel de AoE sigue oculto hasta que se detecten |cFFFFD100%d|r objetivos o más."
L["%s Uses Two Displays: Primary and AOE\n%s Primary Display's Recommendations based on 1 Target\n%s AOE Display Shown when |cFFFFD100%d|r+ Targets Detected"] =
    "%s Usa dos paneles: principal y AoE\n%s Recomendaciones del panel principal para 1 objetivo\n%s Panel de AoE visible con |cFFFFD100%d|r+ objetivos detectados"
L["Troubleshooting"] = "Solución de problemas"
L["These keybindings help provide critical information when troubleshooting or reporting issues."] =
    "Estos atajos aportan información clave para resolver o informar de problemas."
L["Unpause"] = "Reanudar"
L["Pause"] = "Pausa"
L["Set a key to pause processing of your action lists. Your current display(s) will freeze, and you can mouseover each icon to see information about the displayed action.\n\nThis will also create a Snapshot that can be used for troubleshooting and error reporting."] =
    "Asigna una tecla para pausar el procesado de tus listas de acciones. Tus paneles se congelan y puedes pasar el cursor por cada icono para ver información sobre la acción mostrada.\n\nTambién crea una instantánea que sirve para resolver problemas e informar de errores."
L["Snapshot"] = "Instantánea"
L["Set a key to make a snapshot (without pausing) that can be viewed on the Snapshots tab.  This can be useful information for testing and debugging."] =
    "Asigna una tecla para hacer una instantánea (sin pausar) que puedes ver en la pestaña Instantáneas.  Es información útil para pruebas y depuración."
L["Custom Toggles"] = "Interruptores personalizados"
L["These toggles allow for the creation of custom keybindings to control specific abilities."] =
    "Estos interruptores te permiten crear atajos personalizados para controlar habilidades concretas."
L["Custom #1"] = "Personalizado 1"
L["Set a key to toggle your first custom set."] = "Asigna una tecla para alternar tu primer conjunto personalizado."
L["Enable Custom #1"] = "Activar personalizado 1"
L["If checked, abilities linked to Custom #1 can be recommended."] =
    "Si está marcado, se pueden recomendar las habilidades vinculadas a Personalizado 1."
L["Custom #1 Name"] = "Nombre del personalizado 1"
L["Specify a descriptive name for this custom toggle."] =
    "Escribe un nombre descriptivo para este interruptor personalizado."
L["Custom #2"] = "Personalizado 2"
L["Set a key to toggle your second custom set."] = "Asigna una tecla para alternar tu segundo conjunto personalizado."
L["Enable Custom #2"] = "Activar personalizado 2"
L["If checked, abilities linked to Custom #2 can be recommended."] =
    "Si está marcado, se pueden recomendar las habilidades vinculadas a Personalizado 2."
L["Custom #2 Name"] = "Nombre del personalizado 2"
L["Skeleton"] = "Esqueleto"
L["A rough skeleton of your current spec, for development purposes only."] =
    "Un esqueleto aproximado de tu especialización actual, solo para desarrollo."
L["Generate Skeleton"] = "Generar esqueleto"
L["Warnings"] = "Avisos"
L["Warning Identifier"] = "Identificador del aviso"
L["Warning Information"] = "Información del aviso"
L["General"] = "General"
L["Welcome to Hekili Forever; includes general information and essential links."] =
    "Información general y enlaces importantes de Hekili Forever."
L["Enables or disables the addon."] = "Activa o desactiva el addon."
L["Hide Minimap Icon"] = "Ocultar icono del minimapa"
L["If checked, the minimap icon will be hidden."] = "Si está marcado, se oculta el icono del minimapa."
L["Monitor Performance"] = "Medir rendimiento"
L["If checked, the addon will track processing time and volume of events."] =
    "Si está marcado, el addon registra el tiempo de proceso y el volumen de eventos."
L["|cFF00CCFFHekili Forever|r is a fork of the original |cFFFFD100Hekili|r project, made with the explicit permission of its original author. It is based on the original work by Hekili and its maintainers, modified for WoW Forever by defzach from October 2026, and it is |cffff0000not|r the original project: please report problems on the Hekili Forever GitHub page below, never to the original Hekili authors.\n\nHekili Forever is free software under the GNU General Public License version 3 or (at your option) any later version; the full text is in the LICENSE file in the addon folder.\n\nSee the |cFFFFD100Snapshots (Troubleshooting)|r section for how to report a bug.\n\n"] =
    "|cFF00CCFFHekili Forever|r es una bifurcación del proyecto original |cFFFFD100Hekili|r, hecha con el permiso explícito de su autor original. Se basa en el trabajo original de Hekili y sus mantenedores, modificado para WoW Forever por defzach desde octubre de 2026, y |cffff0000no|r es el proyecto original: informa de los problemas en la página de GitHub de Hekili Forever de abajo, nunca a los autores originales de Hekili.\n\nHekili Forever es software libre bajo la Licencia Pública General de GNU versión 3 o (a tu elección) cualquier versión posterior; el texto completo está en el archivo LICENSE de la carpeta del addon.\n\nMira la sección |cFFFFD100Instantáneas (solución de problemas)|r para saber cómo informar de un error.\n\n"
L["Find Hekili Forever updates on GitHub."] = "Novedades de Hekili Forever en GitHub."
L["Find Hekili Forever updates on CurseForge."] = "Novedades de Hekili Forever en CurseForge."
L["Report Issue"] = "Informar de un problema"
L["APL Reference"] = "Referencia de APL"
L["Getting Started"] = "Primeros pasos"
L["This section serves as a quick tutorial and explanation of the addon."] =
    "Esta sección es un tutorial rápido y una explicación del addon."
L["Welcome to Hekili Forever\n"] = "Te damos la bienvenida a Hekili Forever\n"
L["This section is a quick overview of the addon basics. At the end, you will also find answers to a few of the most common questions we get on GitHub. \n\n|cFF00CCFFTaking a couple minutes to read it is highly encouraged to improve your experience!|r\n\n"] =
    "Esta sección es un resumen rápido de lo básico del addon. Al final también encontrarás respuestas a algunas de las preguntas más frecuentes que recibimos en GitHub. \n\n|cFF00CCFF¡Te recomendamos mucho dedicarle un par de minutos para mejorar tu experiencia!|r\n\n"
L["How To Use Toggles"] = "Cómo usar los interruptores"
L["The addon has several |cFFFFD100Toggles|r available that help you control the type of recommendations you receive while in combat, which can be toggled via hotkeys.  See the |cFFFFD100Toggles|r section for specifics.\n\n|cFFFFD100Damage Cooldowns|r:  Your major DPS cooldowns are assigned to the |cFF00CCFFCooldowns|r toggle.  This allows you to enable/disable these abilities in combat by using a keybind, which can prevent the addon from recommending your important cooldowns in some undesireable scenarios such as: \n• At the end of a dungeon pack\n• During a raid boss invulnerability phase, or right before a bonus damage phase\n\nYou can add/remove abilities from these toggles in the |cFFFFD100Abilities|r or |cFFFFD100Gear and Items|r sections. \n\n|cFF00CCFFLearning to use the Cooldowns toggle while playing can greatly increase your dps!|r\n\n"] =
    "El addon tiene varios |cFFFFD100interruptores|r que te ayudan a controlar el tipo de recomendaciones que recibes en combate, y que puedes alternar con teclas rápidas.  Mira la sección |cFFFFD100Interruptores|r para los detalles.\n\n|cFFFFD100Reutilizaciones de daño|r:  tus reutilizaciones de DPS principales están asignadas al interruptor |cFF00CCFFReutilizaciones|r.  Así puedes activar o desactivar estas habilidades en combate con un atajo, lo que evita que el addon te recomiende tus reutilizaciones importantes en situaciones poco deseables, como: \n• Al final de un grupo de enemigos en una mazmorra\n• Durante una fase de invulnerabilidad de un jefe de banda, o justo antes de una fase de daño extra\n\nPuedes añadir o quitar habilidades de estos interruptores en las secciones |cFFFFD100Habilidades|r o |cFFFFD100Equipo y objetos|r. \n\n|cFF00CCFF¡Aprender a usar el interruptor de reutilizaciones mientras juegas puede subir mucho tu DPS!|r\n\n"
L["Setting up your displays"] = "Configurar tus paneles"
L["|cFFFFD100Displays|r are where Hekili Forever shows you the recommended spells and items to cast, with the |cFF00CCFFPrimary|r display being your DPS priority. When this options window is open, all displays are visible.\n\n|cFFFFD100Displays|r can be moved by:\n• Clicking and Dragging them\n  - You can move this window out of the way by clicking the |cFFFFD100Hekili Forever %s |rtitle at the very top and dragging it out of the way.\n  - Or, you can type |cFFFFD100/hek move|r to allow displays to be moved, but without opening the options. Type it again to lock the displays.\n• Setting precise X/Y positioning in the |cFFFFD100Displays|r section, on each display's |cFFFFD100Icon|r tab.\n\nBy default, the addon uses |cFFFFD100Automatic|r Mode, which decides whether to do a |cFF00CCFFSingle-Target|r or |cFF00CCFFAoE (Multi-Target)|r rotation based on the number of targets detected. You can enable other types of displays in the |cFFFFD100Toggles|r > |cFFFFD100Display Control|r section. There are also other types of displays you can use, with options to display them separately from your |cFF00CCFFPrimary|r display.\n\nAdditional Displays:\n• |cFF00CCFFCooldowns|r\n• |cFF00CCFFInterrupts|r\n• |cFF00CCFFDefensives|r\n\n"] =
    "Los |cFFFFD100paneles|r son donde Hekili Forever te muestra los hechizos y objetos recomendados, y el panel |cFF00CCFFPrincipal|r es tu prioridad de DPS. Con esta ventana de opciones abierta, todos los paneles están visibles.\n\nPuedes mover los |cFFFFD100paneles|r:\n• Haciendo clic y arrastrándolos\n  - Puedes apartar esta ventana haciendo clic en el título |cFFFFD100Hekili Forever %s |rde arriba del todo y arrastrándola.\n  - O puedes escribir |cFFFFD100/hek move|r para mover los paneles sin abrir las opciones. Escríbelo otra vez para bloquearlos.\n• Fijando la posición X/Y exacta en la sección |cFFFFD100Paneles|r, en la pestaña |cFFFFD100Icono|r de cada panel.\n\nPor defecto, el addon usa el modo |cFFFFD100Automático|r, que decide si hacer una rotación de |cFF00CCFFobjetivo único|r o de |cFF00CCFFAoE (varios objetivos)|r según el número de objetivos detectados. Puedes activar otros tipos de panel en la sección |cFFFFD100Interruptores|r > |cFFFFD100Control de paneles|r. También hay otros tipos de paneles que puedes usar, con opciones para mostrarlos aparte de tu panel |cFF00CCFFPrincipal|r.\n\nPaneles adicionales:\n• |cFF00CCFFReutilizaciones|r\n• |cFF00CCFFInterrupciones|r\n• |cFF00CCFFDefensivas|r\n\n"
L["Common questions and problems"] = "Preguntas y problemas frecuentes"
L["Top 3 questions/problems\n\n1. My keybinds aren't showing up right\n- |cFF00CCFFThis can happen with macros or stealth bars sometimes. You can manually tell the addon what keybind to use in the|r |cFFFFD100Abilities|r |cFF00CCFFsection. Find the spell from the dropdown and use the|r |cFFFFD100Override Keybind|r |cFF00CCFFbox. Same can be done with trinkets under|r |cFFFFD100Gear and Items|r.\n\n2. I don't recognize this spell! What is it?\n- |cFF00CCFFIt's probably a trinket. You can press |cFFFFD100alt-shift-p|r to pause the addon and hover over the icon to see what it is!|r\n\n3. How do I disable a certain ability or trinket?\n- |cFF00CCFFHead over to |cFFFFD100Abilities|r or |cFFFFD100Gear and Items|r, find it in the dropdown list, and disable it.\n\n|r\nI made it to the bottom but I still have an issue!\n- |cFF00CCFFHead on over to|r |cFFFFD100Snapshots (Troubleshooting)|r |cFF00CCFFfor more detailed instructions."] =
    "Las 3 preguntas/problemas más frecuentes\n\n1. Mis atajos no se muestran bien\n- |cFF00CCFFA veces pasa con macros o barras de sigilo. Puedes indicarle a mano al addon qué atajo usar en la sección|r |cFFFFD100Habilidades|r|cFF00CCFF. Busca el hechizo en la lista desplegable y usa el cuadro|r |cFFFFD100Sustituir texto de atajo|r|cFF00CCFF. Con los abalorios puedes hacer lo mismo en|r |cFFFFD100Equipo y objetos|r.\n\n2. ¡No reconozco este hechizo! ¿Qué es?\n- |cFF00CCFFSeguramente es un abalorio. ¡Pulsa |cFFFFD100alt-shift-p|r para pausar el addon y pasa el cursor por encima del icono para ver qué es!|r\n\n3. ¿Cómo desactivo una habilidad o un abalorio concreto?\n- |cFF00CCFFVe a |cFFFFD100Habilidades|r o |cFFFFD100Equipo y objetos|r, búscalo en la lista desplegable y desactívalo.\n\n|r\n¡He llegado al final y sigo teniendo un problema!\n- |cFF00CCFFVe a|r |cFFFFD100Instantáneas (solución de problemas)|r |cFF00CCFFpara ver instrucciones más detalladas."
L["Abilities"] = "Habilidades"
L["Edit specific abilities, such as disabling, assigning to a toggle, overriding the keybind text or icon and more."] =
    "Edita habilidades concretas: desactivarlas, asignarlas a un interruptor, sustituir el texto del atajo o el icono, y más."
L["These options apply to your selected specialization."] = "Estas opciones se aplican a la especialización elegida."
L["Gear and Items"] = "Equipo y objetos"
L["Edit specific items, such as disabling, assigning to a toggle, overriding the keybind text and more."] =
    "Edita objetos concretos: desactivarlos, asignarlos a un interruptor, sustituir el texto del atajo, y más."
L["Disable Gear and Items"] = "Desactivar equipo y objetos"
L["If checked, no equipped trinkets, weapons, or armor with |cFF00FF00Use:|r effects will be recommended for |cFFFFD100%s|r, regardless of any other options selected below."] =
    "Si está marcado, no se recomendará para |cFFFFD100%s|r ningún abalorio, arma o armadura equipados con efectos |cFF00FF00Uso:|r, sin importar las demás opciones de abajo."
L["this specialization"] = "esta especialización"
L["Cooldown Manager"] = "Gestor de tiempos de reutilización"
L["Hekili reads the Cooldown Manager to see when your buffs and debuffs are up. Turn a switch off and Hekili ignores that aura's items there. |cffffd100Gold|r: on a bar. |cff808080Grey|r: not on a bar; its switch applies when you add it."] =
    "Hekili lee el gestor de tiempos de reutilización para saber cuándo tienes activos tus beneficios y perjuicios. Desactiva un interruptor y Hekili ignora ahí los elementos de esa aura. |cffffd100Dorado|r: en una barra. |cff808080Gris|r: no está en una barra; su interruptor se aplica cuando la añades."
L["Hekili tracks your buffs, debuffs and their stacks through the Cooldown Manager. Let Hekili set it up for you for more accurate recommendations; allowing Hekili to manage your cooldown manager will hide its icons, and you can switch back any time."] =
    "Hekili sigue tus beneficios, perjuicios y sus acumulaciones a través del Gestor de tiempos de reutilización. Deja que Hekili lo configure por ti para obtener recomendaciones más precisas; si Hekili gestiona tu Gestor de tiempos de reutilización, sus iconos se ocultan, y puedes volver atrás cuando quieras."
L['Adds a layout "Hekili" that shows every aura Hekili reads, and hides the Cooldown Manager\'s icons and bars. Your own layout is saved first.'] =
    'Añade un diseño "Hekili" que muestra cada aura que lee Hekili, y oculta los iconos y barras del Gestor de tiempos de reutilización. Antes se guarda tu propio diseño.'
L['Let Hekili arrange the Cooldown Manager?\n\nA new layout "Hekili" (1 of your 5 layout slots) shows every aura Hekili reads. The Cooldown Manager\'s icons and bars become invisible. Your current layout is saved first: Restore puts it back exactly. A reload is needed to finish. Not available in combat.'] =
    '¿Dejar que Hekili organice el Gestor de tiempos de reutilización?\n\nUn nuevo diseño "Hekili" (1 de tus 5 huecos de diseño) muestra cada aura que lee Hekili. Los iconos y barras del Gestor de tiempos de reutilización se vuelven invisibles. Antes se guarda tu diseño actual: Restaurar lo devuelve exactamente. Hace falta una recarga para terminar. No disponible en combate.'
L["Undo"] = "Deshacer"
L["Restore my Cooldown Manager"] = "Restaurar mi Gestor de tiempos de reutilización"
L["Puts your own Cooldown Manager layout back: exactly as it was when nothing else changed, else only the Hekili layout is removed."] =
    "Devuelve tu propio diseño del Gestor de tiempos de reutilización: exactamente como estaba si nada más cambió; si no, solo se quita el diseño de Hekili."
L["Changes apply after combat."] = "Los cambios se aplican después del combate."
L["Snapshots (Troubleshooting)"] = "Instantáneas (solución de problemas)"
L["Learn how to report an issue with the addon, such as incorrect recommendations or bugs."] =
    "Aprende a informar de un problema del addon, como recomendaciones incorrectas o errores."
L["Snapshots"] = "Instantáneas"
L["Select a Snapshot"] = "Elegir una instantánea"
L["Select a Snapshot to export."] = "Elige una instantánea para exportar."
L["No snapshots have been generated."] = "No se ha generado ninguna instantánea."
L["Take Screenshot"] = "Captura de pantalla"
L["If checked, the addon will take a screenshot when you manually create a snapshot.\n\nSubmitting both with your issue tickets will provide useful information for investigation purposes."] =
    "Si está marcado, el addon hace una captura de pantalla cuando creas una instantánea a mano.\n\nEnviar ambas con tus informes de problemas aporta información útil para investigarlos."
L["What is a snapshot?"] = "¿Qué es una instantánea?"
L["Snapshots are logs of the addon's decision-making process for a set of recommendations.  If you have questions about -- or disagree with -- the addon's recommendations, reviewing a snapshot can help identify what factors led to the specific recommendations that you saw.\n\nSnapshots only capture a specific point in time, and explain the current recommendation as well as all future recommendations based on icons shown. So if you show 3 icons in the addon, the snapshot will explain the current recommendation and the next 2.\n\nYou can also freeze the addon's recommendations using the |cffffd100Pause|r binding ( |cffffd100%s|r ).  Doing so will freeze the addon's recommendations, allowing you to mouseover the display and see which conditions were met to display those recommendations.  Press Pause again to unfreeze the addon.\n\n"] =
    "Las instantáneas son registros del proceso de decisión del addon para un conjunto de recomendaciones.  Si tienes dudas sobre las recomendaciones del addon (o no estás de acuerdo), revisar una instantánea puede ayudarte a ver qué factores llevaron a las recomendaciones concretas que viste.\n\nLas instantáneas solo recogen un momento concreto y explican la recomendación actual y todas las futuras según los iconos mostrados. Así que si muestras 3 iconos en el addon, la instantánea explica la recomendación actual y las 2 siguientes.\n\nTambién puedes congelar las recomendaciones del addon con el atajo de |cffffd100Pausa|r ( |cffffd100%s|r ).  Al hacerlo, las recomendaciones se congelan y puedes pasar el cursor por el panel para ver qué condiciones se cumplieron para mostrarlas.  Pulsa Pausa otra vez para descongelar el addon.\n\n"
L["NOT BOUND"] = "SIN ASIGNAR"
L["How do I get one?"] = "¿Cómo consigo una?"
L["|cFFFFD100When should I do it|r\nYou should generate the snapshot when the issue is actively happening. If you look at the recommendations and think \"this seems wrong\", that's when you should do it. Most of the time, issues can be recreated on an enemy in the open world.\n\nFor example, if the issue usually happens 20 seconds into your rotation, then an out-of-combat prepull snapshot isn't going to help the Dev or other community members diagnose and fix the issue.\n\n|cFFFFD100How do I do it|r\nYou can generate a snapshot one of 2 ways:\n• Pressing the snapshot keybind: |cffffd100%s|r\n• Pressing the pause keybind: |cffffd100%s|r\n\n|cFFFFD100Okay I made one, where is it?|r\nThe snapshot can be retrieved by picking it from dropdown list near the top of this window, then copying it from the textbox that appears. Be sure to press |cFFFFD100Ctrl + A|r before copying it so that you get the entire thing. It should be very, very long."] =
    '|cFFFFD100Cuándo hacerla|r\nDebes generar la instantánea mientras el problema está ocurriendo. Si miras las recomendaciones y piensas "esto parece incorrecto", ese es el momento. Casi siempre los problemas se pueden reproducir contra un enemigo en el mundo abierto.\n\nPor ejemplo, si el problema suele ocurrir a los 20 segundos de tu rotación, una instantánea fuera de combate antes del pull no va a ayudar al desarrollador ni a otros miembros de la comunidad a diagnosticar y arreglar el problema.\n\n|cFFFFD100Cómo hacerla|r\nPuedes generar una instantánea de 2 formas:\n• Pulsando el atajo de instantánea: |cffffd100%s|r\n• Pulsando el atajo de pausa: |cffffd100%s|r\n\n|cFFFFD100Ya tengo una, ¿dónde está?|r\nPuedes recuperar la instantánea eligiéndola en la lista desplegable de arriba de esta ventana y copiándola del cuadro de texto que aparece. Pulsa |cFFFFD100Ctrl + A|r antes de copiarla para llevarte todo. Debería ser muy, muy larga.'
L["How to Submit"] = "Cómo enviarla"
L["With the Snapshot Data copied to your clipboard, navigate to Pastebin."] =
    "Con los datos de la instantánea copiados al portapapeles, ve a Pastebin."
L["Paste the Snapshot Data in the large textbox ( |cFFFFD100CTRL+V|r ), then click |cFFFFD100Create New Paste|r.\n\nCopy the link address from your browser and provide it in a GitHub issue report on the Hekili Forever page."] =
    "Pega los datos de la instantánea en el cuadro de texto grande ( |cFFFFD100CTRL+V|r ) y pulsa |cFFFFD100Create New Paste|r.\n\nCopia la dirección del enlace desde tu navegador y ponla en un informe de problema (issue) de GitHub en la página de Hekili Forever."
L["GitHub Issues"] = "Issues de GitHub"
L["Snapshot Data"] = "Datos de la instantánea"
L["Click here and press CTRL+A, CTRL+C to copy the snapshot.\n\nPaste in a text editor to review or upload to Pastebin to support an issue ticket."] =
    "Haz clic aquí y pulsa CTRL+A, CTRL+C para copiar la instantánea.\n\nPégala en un editor de texto para revisarla o súbela a Pastebin para acompañar un informe de problema."
L["|cFF00CCFFClick the textbox above and press |cFFFFD100CTRL+A|r to select ALL text and |cFFFFD100CTRL+C|r to copy it to the clipboard.\n\nWhen pasted to a text file or Pastebin.org, the snapshot should be hundreds or thousands of lines long."] =
    "|cFF00CCFFHaz clic en el cuadro de texto de arriba y pulsa |cFFFFD100CTRL+A|r para seleccionar TODO el texto y |cFFFFD100CTRL+C|r para copiarlo al portapapeles.\n\nAl pegarla en un archivo de texto o en Pastebin.org, la instantánea debería ocupar cientos o miles de líneas."
L["Unable to decode."] = "No se puede decodificar."
L["Unable to decompress decoded string."] = "No se puede descomprimir la cadena decodificada."
L["Unable to deserialized decompressed string: %s"] = "No se puede deserializar la cadena descomprimida: %s"
L["Unable to restore Priority from the provided string."] =
    "No se puede restaurar la prioridad a partir de esta cadena."
L["This preset is for another specialization."] = "Este preajuste es de otra especialización."
L["Attempted to serialize an invalid display (%s)"] = "Se intentó serializar un panel no válido (%s)"
L["No displays selected to export."] = "No hay paneles elegidos para exportar."
L["Unable to restore Style from the provided string."] = "No se puede restaurar el estilo a partir de esta cadena."
L["Line %s: Converted '%s' to '%s' (%sx)."] = "Línea %s: '%s' convertido en '%s' (%sx)."
L["Line %s: Converted '%s' to '%s'."] = "Línea %s: '%s' convertido en '%s'."
L["Line %s: Converted operations in '%s' to '%s'."] = "Línea %s: operaciones de '%s' convertidas en '%s'."
L["Line %s: Unclosed '(' in '%s'; split at every comma."] = "Línea %s: '(' sin cerrar en '%s'; se divide en cada coma."
L["Line %s: Unsupported action '%s'."] = "Línea %s: acción no compatible '%s'."
L["Line %s: Unknown window '%s'; entry disabled."] = "Línea %s: ventana desconocida '%s'; entrada desactivada."
L["Line %s: focus=%s is not a tier (a whole number, 1 highest); ignored."] =
    "Línea %s: focus=%s no es un nivel (un número entero, 1 el más alto); se ignora."
L["Line %s: Hekili cannot compare enemies, so an entry with this target_if is for your current target: %s"] =
    "Línea %s: Hekili no puede comparar enemigos, así que una entrada con este target_if es para tu objetivo actual: %s"
L["Line %s: Unsupported use_item action [ %s]; entry disabled."] =
    "Línea %s: acción use_item no compatible [ %s]; entrada desactivada."
L["Line %s: Unable to convert wait_for_cooldown,name=X to wait,sec=cooldown.X.remains; entry disabled."] =
    "Línea %s: no se puede convertir wait_for_cooldown,name=X en wait,sec=cooldown.X.remains; entrada desactivada."
L["Line %s: Removed unnecessary expel_harm cooldown check from action entry for jab (%sx)."] =
    "Línea %s: se ha quitado una comprobación innecesaria de reutilización de expel_harm de la entrada de jab (%sx)."
L["Line %s: Removed unnecessary energy cap check from action entry for fists_of_fury (%sx)."] =
    "Línea %s: se ha quitado una comprobación innecesaria de tope de energía de la entrada de fists_of_fury (%sx)."
L["Line %s: sequence member '%s' is not an ability; entry disabled."] =
    "Línea %s: el miembro de secuencia '%s' no es una habilidad; entrada desactivada."
L["Line %s: a sequence needs at least one member; entry disabled."] =
    "Línea %s: una secuencia necesita al menos un miembro; entrada desactivada."
L["The following auras were used in the action list but were not found in the addon database:"] =
    "Estas auras se usan en la lista de acciones, pero no están en la base de datos del addon:"
L["UNPAUSED"] = "REANUDADO"
L["PAUSED"] = "EN PAUSA"
L["Fixed Dual"] = "Doble fijo"
L["Reactive Dual"] = "Doble reactivo"
L["SetMode failed:  '%s' is not a valid mode.\nTry |cFFFFD100automatic|r, |cFFFFD100single|r, |cFFFFD100aoe|r, |cFFFFD100dual|r, or |cFFFFD100reactive|r."] =
    "SetMode ha fallado:  '%s' no es un modo válido.\nPrueba |cFFFFD100automatic|r, |cFFFFD100single|r, |cFFFFD100aoe|r, |cFFFFD100dual|r o |cFFFFD100reactive|r."
L["Mode: %s"] = "Modo: %s"
L["%s mode activated."] = "Modo %s activado."
L["Invalid state specified. Use 'on' or 'off'."] = "Estado no válido. Usa 'on' u 'off'."
L["ON"] = "ACTIVADO"
L["OFF"] = "DESACTIVADO"
L["%s |cFF00FF00ENABLED|r."] = "%s |cFF00FF00ACTIVADO|r."
L["%s |cFFFF0000DISABLED|r."] = "%s |cFFFF0000DESACTIVADO|r."

-- Hekili/Engine/Content.lua
L["could not load %s (%s)"] = "no se pudo cargar %s (%s)"
L["could not read your class at load; /reload"] = "no se pudo leer tu clase al cargar; /reload"
L["no Forever pack for %s; install %s"] = "no hay paquete de Forever para %s; instala %s"
L["%s is for content API %s, this Hekili Forever for %s; update the older one"] =
    "%s es para la API de contenido %s, y este Hekili Forever es para %s; actualiza el más antiguo"
L["a content load check failed, so that content may be incomplete: %s"] =
    "falló una comprobación de carga del contenido, así que ese contenido puede estar incompleto: %s"
L["the condition editor's help for a name was left out: %s"] =
    "se omitió la ayuda del editor de condiciones para un nombre: %s"

-- Hekili/UI/UI.lua
L["Notifications"] = "Notificaciones"
L["Hekili: Notifications"] = "Hekili: notificaciones"
L["Left-click and hold to move."] = "Mantén el clic izquierdo para mover."
L["Right-click to open Notification panel settings."] =
    "Clic derecho para abrir los ajustes del panel de notificaciones."
L["Hekili: %s"] = "Hekili: %s"
L["Right-click to open %s display settings."] = "Clic derecho para abrir los ajustes del panel %s."
L["This display is not currently active."] = "Este panel no está activo ahora."
L["Enable"] = "Activar"
L["Auto"] = "Auto"
L["Single"] = "Objetivo único"
L["Reactive"] = "Reactivo"
L["|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t Recommend Target Swaps"] =
    "|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t Recomendar cambio de objetivo"
L["If checked, the |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t indicator may be displayed which means you should use the ability on a different target."] =
    "Si está marcado, puede aparecer el indicador |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t, que significa que debes usar la habilidad en otro objetivo."
L["Recommend Target Swaps: %s"] = "Recomendar cambio de objetivo: %s"
L[" |cFF00FF00ENABLED|r."] = " |cFF00FF00ACTIVADO|r."
L[" |cFFFF0000DISABLED|r."] = " |cFFFF0000DESACTIVADO|r."
L["|T967533:0|t Preferred Potion"] = "|T967533:0|t Poción preferida"
L["Select the potion you would like to use when the |cFFFFD100Potions|r toggle is enabled."] =
    "Elige la poción que quieres usar cuando el interruptor |cFFFFD100Pociones|r está activado."
L["|c%s%s|r %sCD|r %sInt|r %sDef|r"] = "|c%s%s|r %sCD|r %sInt|r %sDef|r"
L["ST"] = "ST"
L["React"] = "Reac"
L["|c%s%s|r %sCD|r %smCD|r %sInt|r"] = "|c%s%s|r %sCD|r %smCD|r %sInt|r"
L["|cFFFFFFFFLeft-click to make quick adjustments.|r"] = "|cFFFFFFFFClic izquierdo para ajustes rápidos.|r"
L["|cFFFFFFFFRight-click to open the options interface.|r"] =
    "|cFFFFFFFFClic derecho para abrir la interfaz de opciones.|r"
L["Display %s: unknown style '%s', drawn as classic."] = "Panel %s: estilo desconocido '%s', se dibuja como clásico."
L["Hook Criteria"] = "Criterios de enganche"
L["Time Script"] = "Script de tiempo"
L["Action Criteria"] = "Criterios de acción"

-- Hekili/UI/Styles.lua
L["Display style '%s' targets style API %s, this Hekili Forever has %d; not registered."] =
    "El estilo de panel '%s' apunta a la API de estilos %s, y este Hekili Forever tiene la %d; no se registra."
L["Display style '%s' not registered: the name is a core display setting."] =
    "El estilo de panel '%s' no se registra: el nombre es un ajuste básico de panel."

-- Hekili/Integrations/Buttons.lua
L["Button provider '%s' targets button API %s, this Hekili Forever has %d; not registered."] =
    "El proveedor de botones '%s' apunta a la API de botones %s, este Hekili Forever tiene la %d; no registrado."
L["Button provider '%s' not registered: another provider has that name."] =
    "Proveedor de botones '%s' no registrado: otro proveedor tiene ese nombre."

-- Hekili/UI/Styles/Classic.lua
L["Classic"] = "Clásico"
L["If your primary or queued icons are not square, checking this option will prevent the icon textures from being stretched and distorted, trimming some of the texture instead."] =
    "Si tus iconos principal o en cola no son cuadrados, esta opción evita que las texturas de los iconos se estiren y deformen, recortando parte de la textura en su lugar."
L["Border Inside"] = "Borde interior"
L["If enabled, when borders are enabled, the button's border will fit inside the button (instead of around it)."] =
    "Si está activado, con los bordes activados, el borde del botón queda dentro del botón (en lugar de alrededor)."
L["Extend Spiral"] = "Ampliar espiral"
L["If checked, the primary icon's cooldown spiral will continue until the ability should be used."] =
    "Si está marcado, la espiral de reutilización del icono principal sigue hasta que debas usar la habilidad."
L["Indicator"] = "Indicador"
L["Specify the type of indicator to use when you should wait before casting the ability."] =
    "Tipo de indicador que se usa cuando debes esperar antes de lanzar la habilidad."
L["No Indicator"] = "Sin indicador"
L["Show Icon (Color)"] = "Mostrar icono (color)"
L["Show Text (Countdown)"] = "Mostrar texto (cuenta atrás)"
L["Icon size, shape and the queue's layout."] = "Tamaño y forma de los iconos y disposición de la cola."
L["Apply ElvUI Cooldown Style to Queued Icons"] = "Estilo de reutilización de ElvUI en los iconos en cola"
L["Queued Icon Size"] = "Tamaño de iconos en cola"
L["Select the width of the queued icons."] = "Ancho de los iconos en cola."
L["Select the height of the queued icons."] = "Alto de los iconos en cola."
L["Queued Icon Positioning"] = "Posición de los iconos en cola"
L["Select the point on the primary icon to which the queued icons will attach."] =
    "Punto del icono principal al que se anclan los iconos en cola."
L["Grow Direction"] = "Dirección de crecimiento"
L["Select the direction for the icon queue.\n\nThis option generally matches Anchor To selection, but you can specify another direction to make a creative layout."] =
    "Dirección de la cola de iconos.\n\nEsta opción suele coincidir con Anclar a, pero puedes elegir otra dirección para una disposición creativa."
L["Up"] = "Arriba"
L["Down"] = "Abajo"
L["Specify the horizontal offset (in pixels) for the queue, in relation to the anchor point on the primary icon for this display.\n\nPositive numbers move the queue to the right, negative numbers move it to the left."] =
    "Desplazamiento horizontal (en píxeles) de la cola respecto al punto de anclaje del icono principal de este panel.\n\nLos números positivos mueven la cola a la derecha; los negativos, a la izquierda."
L["Specify the vertical offset (in pixels) for the queue, in relation to the anchor point on the primary icon for this display.\n\nPositive numbers move the queue up, negative numbers move it down."] =
    "Desplazamiento vertical (en píxeles) de la cola respecto al punto de anclaje del icono principal de este panel.\n\nLos números positivos mueven la cola hacia arriba; los negativos, hacia abajo."
L["Icon Spacing"] = "Espacio entre iconos"
L["Select the number of pixels between icons in the queue."] = "Número de píxeles entre los iconos de la cola."

-- Hekili/UI/Styles/Timeline.lua
L["Show ETA"] = "Mostrar tiempo"
L["Show the seconds until the now and next picks should be used."] =
    "Muestra los segundos que faltan para usar las elecciones de ahora y de siguiente."
L["Format"] = "Formato"
L["Tenths of a second, or whole seconds."] = "Décimas de segundo o segundos enteros."
L["0.1 s"] = "0.1 s"
L["Whole seconds"] = "Segundos enteros"
L["The diameter of the now circle (a focus ability coming up)."] =
    "El diámetro del círculo de ahora (una habilidad de foco que se acerca)."
L["Without Focus"] = "Sin foco"
L["Empty: the now circle holds only focus abilities (gold once ready to press) and the next box what to press. First Recommendation: the earlier layout, what to press in the now circle unless a focus ability is coming up."] =
    "Vacío: el círculo de ahora solo contiene habilidades de foco (doradas cuando ya puedes pulsarlas) y la casilla de siguiente, lo que debes pulsar. Primera recomendación: la disposición anterior, lo que debes pulsar en el círculo de ahora, salvo que se acerque una habilidad de foco."
L["Empty"] = "Vacío"
L["First Recommendation"] = "Primera recomendación"
L["Pending Ring Color"] = "Color del anillo pendiente"
L["The now circle's ring while a focus ability counts down (the Timeline tab's Ring Color once it is ready)."] =
    "El anillo del círculo de ahora mientras una habilidad de foco hace la cuenta atrás (cuando está lista, el color del anillo de la pestaña Línea temporal)."
L["Ready Look"] = "Aspecto al estar lista"
L["How the now circle shows a focus ability that is ready to press: the ring in the Timeline tab's Ring Color, or a glow in it, or the Gold Ring art (full colour when ready, grey and half faded while pending; fixed-colour art, so the ring colours do not apply to it)."] =
    "Cómo muestra el círculo de ahora una habilidad de foco lista para pulsar: el anillo con el color del anillo de la pestaña Línea temporal, un brillo de ese color o el arte del anillo dorado (a todo color cuando está lista, gris y medio desvanecido mientras está pendiente; es arte de color fijo, así que los colores del anillo no se le aplican)."
L["Ring"] = "Anillo"
L["Glow"] = "Brillo"
L["Gold Ring"] = "Anillo dorado"
L["ETA"] = "Tiempo"
L["Sweep"] = "Barrido"
L["Cooldown Sweep"] = "Barrido de reutilización"
L["Extend: the sweep runs until the pick should be used. Cooldown: the ability's own cooldown. Off: none."] =
    "Ampliar: el barrido dura hasta que debas usar la elección. Reutilización: la reutilización propia de la habilidad. Desactivado: ninguno."
L["Extend"] = "Ampliar"
L["Off"] = "Desactivado"
L["The size of the next box (what to press now)."] =
    "El tamaño de la casilla de siguiente (lo que debes pulsar ahora)."
L["Frame"] = "Marco"
L["None: the colour border (the Border options). Gold Frame: the gold frame art over the icon, in place of the border."] =
    "Ninguno: el borde de color (las opciones de Borde). Marco dorado: el arte del marco dorado sobre el icono, en lugar del borde."
L["Gold Frame"] = "Marco dorado"
L["Gap"] = "Separación"
L["The space between the now circle and the next box, and between the next box and the lane."] =
    "El espacio entre el círculo de ahora y la casilla de siguiente, y entre la casilla de siguiente y el carril."
L["Alternatives"] = "Alternativas"
L["Show Alternatives"] = "Mostrar alternativas"
L["Show what the rotation would pick instead if the gating resource came in lower or higher than expected."] =
    "Muestra qué elegiría la rotación si el recurso que la limita llegara más bajo o más alto de lo previsto."
L["Show On"] = "Mostrar en"
L["Which cells show their alternatives: the now circle (a focus ability, or the first recommendation when Without Focus is that), the next box, or both."] =
    "Qué casillas muestran sus alternativas: el círculo de ahora (una habilidad de foco, o la primera recomendación si Sin foco está en esa opción), la casilla de siguiente o ambas."
L["Both"] = "Ambas"
L["Count"] = "Cantidad"
L["How many alternatives each cell shows."] = "Cuántas alternativas muestra cada casilla."
L["The alternatives' icon size."] = "Tamaño de icono de las alternativas."
L["Spacing"] = "Espaciado"
L["The gap between the cell and its alternatives, and between them."] =
    "El espacio entre la casilla y sus alternativas, y entre ellas."
L["Icon Size"] = "Tamaño de icono"
L["The size of the picks on the lane."] = "El tamaño de las elecciones del carril."
L["Show the seconds under each pick on the lane."] = "Muestra los segundos debajo de cada elección del carril."
L["The lane ETA's font size."] = "El tamaño de fuente del tiempo del carril."
L["Resource Gate"] = "Límite de recurso"
L["Mark"] = "Marca"
L["How a pick short of its resource is marked."] = "Cómo se marca una elección a la que le falta su recurso."
L["Veil"] = "Velo"
L["Fade"] = "Atenuar"
L["Corner Mark"] = "Marca de esquina"
L["Horizon"] = "Horizonte"
L["Seconds the lane shows; later picks are hidden."] =
    "Segundos que muestra el carril; las elecciones posteriores se ocultan."
L["Pixels per Second"] = "Píxeles por segundo"
L["How far apart picks one second apart sit."] = "Qué separación tienen dos elecciones a un segundo de distancia."
L["Direction"] = "Dirección"
L["Which way time runs."] = "Hacia dónde corre el tiempo."
L["Left to Right"] = "De izquierda a derecha"
L["Right to Left"] = "De derecha a izquierda"
L["Rows"] = "Filas"
L["With two rows, a pick close to the one before it hangs on the second row."] =
    "Con dos filas, una elección muy cerca de la anterior pasa a la segunda fila."
L["Row Gap"] = "Separación de filas"
L["Picks closer than this many pixels to the one before them take the second row."] =
    "Las elecciones a menos de estos píxeles de la anterior pasan a la segunda fila."
L["The lane's height."] = "La altura del carril."
L["Opacity"] = "Opacidad"
L["The opacity of the picks on the lane."] = "La opacidad de las elecciones del carril."
L["Dimmed Opacity"] = "Opacidad atenuada"
L["The opacity of the picks after one short of its resource (they may slip)."] =
    "La opacidad de las elecciones que van después de una a la que le falta su recurso (pueden retrasarse)."
L["Glide"] = "Deslizamiento"
L["Seconds a lane pick takes to settle on a new predicted time (0: jump)."] =
    "Segundos que tarda una elección del carril en asentarse en un nuevo tiempo previsto (0: salta)."
L["Pin out of Combat"] = "Fijar fuera de combate"
L["Out of combat the lane and the countdowns hold still between updates, timed from the first recommendation; in combat they follow the clock."] =
    "Fuera de combate, el carril y las cuentas atrás se quedan quietos entre actualizaciones, contados desde la primera recomendación; en combate siguen al reloj."
L["Timers Out of Combat"] = "Temporizadores fuera de combate"
L["Show the cooldown sweeps and the countdown numbers out of combat. Off: the now circle, the next box and the lane show no sweep and no numbers until combat starts."] =
    "Muestra los barridos de reutilización y los números de la cuenta atrás fuera de combate. Desactivado: el círculo de ahora, la casilla de siguiente y el carril no muestran barrido ni números hasta que empieza el combate."
L["Ruler"] = "Regla"
L["Ruler: a baseline and a tick each second. Dots or Lines: a dot or a short line each second. Center: one line through the lane."] =
    "Regla: una línea base y una marca por segundo. Puntos o Líneas: un punto o una línea corta por segundo. Centro: una línea que cruza el carril."
L["Dots"] = "Puntos"
L["Lines"] = "Líneas"
L["The ruler's color."] = "El color de la regla."
L["Opacity in Combat"] = "Opacidad en combate"
L["The ruler's opacity in combat."] = "La opacidad de la regla en combate."
L["Opacity out of Combat"] = "Opacidad fuera de combate"
L["The ruler's opacity out of combat."] = "La opacidad de la regla fuera de combate."
L["Ticks"] = "Marcas"
L["A mark each second along the lane (not with the Center style)."] =
    "Una marca por segundo a lo largo del carril (no con el estilo Centro)."
L["Major Tick Every"] = "Marca mayor cada"
L["Seconds between the taller ticks (the Ruler style)."] = "Segundos entre las marcas más altas (estilo Regla)."
L["Focus"] = "Foco"
L["Focus Abilities"] = "Habilidades de foco"
L["An ability marked focus=N in the priority (a tier, 1 highest) takes the now circle with a countdown when it comes up within the focus horizon; the lowest tier wins, then the soonest."] =
    "Una habilidad marcada con focus=N en la prioridad (un nivel, 1 el más alto) ocupa el círculo de ahora con una cuenta atrás cuando se acerca dentro del horizonte de foco; gana el nivel más bajo y, después, la más próxima."
L["Focus Horizon"] = "Horizonte de foco"
L["Seconds ahead a focus ability takes the now circle (never past the lane's horizon)."] =
    "Segundos de antelación con que una habilidad de foco ocupa el círculo de ahora (nunca más allá del horizonte del carril)."
L["Ring Color"] = "Color del anillo"
L["The now circle's ring when the focus ability is ready to press."] =
    "El anillo del círculo de ahora cuando la habilidad de foco está lista para pulsar."
L["The now circle: a focus ability coming up."] = "El círculo de ahora: una habilidad de foco que se acerca."
L["The next box and the alternatives."] = "La casilla de siguiente y las alternativas."
L["The picks on the lane."] = "Las elecciones del carril."
L["The lane's time axis, the ruler and the focus zone."] = "El eje de tiempo del carril, la regla y la zona de foco."

-- Hekili/Options/SettingsPage.lua
L["Entered in seconds."] = "Se indica en segundos."
L["%s |4second:seconds;"] = "%s |4segundo:segundos;"
L["Entered in percent."] = "Se indica en porcentaje."
L["%s%%"] = "%s %%"
L["Entered in combo points."] = "Se indica en puntos de combo."
L["%s |4combo point:combo points;"] = "%s |4punto:puntos; de combo"
L["Entered in %s."] = "Se indica en %s."
L["%s %s"] = "%s %s"
L["Hekili uses this priority now."] = "Hekili usa esta prioridad ahora."
L["Show and change this priority's settings. The Priority drop-down above picks the one Hekili uses."] =
    "Muestra y cambia los ajustes de esta prioridad. El menú Prioridad de arriba elige la que usa Hekili."
L["Consumables"] = "Consumibles"
L["on"] = "activado"
L["off"] = "desactivado"
L["In APL: %s"] = "En el APL: %s"
L["|cffffd100Default:|r %s"] = "|cffffd100Predeterminado:|r %s"
L["Select a priority to change this setting."] = "Selecciona una prioridad para cambiar este ajuste."
L["%s (changed)"] = "%s (modificado)"
L["Preset"] = "Preajuste"
L["A saved set of this specialization's settings. Pick one to use its values; Save keeps your changes in it."] =
    "Un conjunto guardado de los ajustes de esta especialización. Elige uno para usar sus valores; Guardar conserva tus cambios en él."
L["Save"] = "Guardar"
L["Save your changes as a new preset."] = "Guarda tus cambios como un preajuste nuevo."
L["Save your changes in this preset."] = "Guarda tus cambios en este preajuste."
L["Revert"] = "Revertir"
L["Undo your changes: back to this preset's values."] = "Deshace tus cambios: vuelve a los valores de este preajuste."
L["More preset actions"] = "Más acciones de preajustes"
L["Save as New Preset..."] = "Guardar como preajuste nuevo..."
L["Rename..."] = "Renombrar..."
L["Delete"] = "Eliminar"
L["Import..."] = "Importar..."
L["The priority Hekili uses for this specialization's recommendations."] =
    "La prioridad que Hekili usa para las recomendaciones de esta especialización."
L["Show advanced settings"] = "Mostrar ajustes avanzados"
L["Show each card's advanced settings in orange, below its other settings."] =
    "Muestra los ajustes avanzados de cada tarjeta en naranja, debajo de sus otros ajustes."
L["This specialization has no advanced settings yet."] = "Esta especialización aún no tiene ajustes avanzados."
L["To switch, tick Active on another specialization's page."] =
    "Para cambiar, marca Activo en la página de otra especialización."
L["Disable"] = "Desactivar"
L["Open this priority and its action lists."] = "Abre esta prioridad y sus listas de acciones."
L["Settings"] = "Ajustes"
L["Reset %s to defaults"] = "Restablecer %s a los valores predeterminados"
L["This priority has no settings of its own."] = "Esta prioridad no tiene ajustes propios."
L["Priority Preferences"] = "Preferencias de la prioridad"

-- Hekili/Options/SettingsPageView.lua
L["Discard your unsaved changes and use %s?"] = "¿Descartar tus cambios sin guardar y usar %s?"
L["Name the new preset:"] = "Nombre del preajuste nuevo:"
L["Rename %s to:"] = "Cambiar el nombre de %s a:"
L["Delete the preset %s? Your current settings stay."] =
    "¿Eliminar el preajuste %s? Tus ajustes actuales se mantienen."
L["Copy this text to share the preset (Ctrl+C):"] = "Copia este texto para compartir el preajuste (Ctrl+C):"
L["Paste a preset's text (Ctrl+V):"] = "Pega el texto de un preajuste (Ctrl+V):"
L["Imported the preset %s; dropped values of unknown settings or of the wrong type: %d."] =
    "Preajuste %s importado; valores descartados de ajustes desconocidos o de tipo incorrecto: %d."
L["Imported the preset %s."] = "Preajuste %s importado."

-- Hekili/Options/AplInput.lua
L["Use Defensive Items"] = "Usar objetos defensivos"
L["Items"] = "Objetos"
L["Auras"] = "Auras"
L["Set in the action list %s, entry %d."] = "Definida en la lista de acciones %s, entrada %d."
L["Racial"] = "Raza"
L["Edit Priority"] = "Editar prioridad"
L["Edit Entry"] = "Editar entrada"
L["Edit Conditions"] = "Editar condiciones"
L["Edit Conditions…"] = "Editar condiciones…"
L["Accept"] = "Aceptar"
L["Read-only in combat."] = "Solo lectura en combate."
L["Fix %d |4error:errors; to accept."] = "Corrige %d |4error:errores; para aceptar."
L["%d |4Error:Errors;"] = "%d |4error:errores;"
L["%d |4Warning:Warnings;"] = "%d |4aviso:avisos;"
L["Valid"] = "Válido"
L["Changed"] = "Modificado"
L["Checks"] = "Comprobaciones"
L["Issues"] = "Problemas"
L["No issues"] = "Sin problemas"
L["Modifiers"] = "Modificadores"
L["Name"] = "Nombre"
L["Add Check"] = "Añadir comprobación"
L["Add Group"] = "Añadir grupo"
L["Move Up"] = "Subir"
L["Move Down"] = "Bajar"
L["Move out of Group"] = "Sacar del grupo"
L["Move into Group"] = "Mover a un grupo"
L["Reverse This Group"] = "Invertir este grupo"
L["automatic group"] = "grupo automático"
L["Duplicate"] = "Duplicar"
L["Fix"] = "Corregir"
L["Value Only"] = "Solo el valor"
L["Result"] = "Resultado"
L["Resource"] = "Recurso"
L["The whole condition"] = "La condición completa"
L["This check is true."] = "Esta comprobación se cumple."
L["This check is false."] = "Esta comprobación no se cumple."
L["This group is true."] = "Este grupo se cumple."
L["This group is false."] = "Este grupo no se cumple."
L["The whole condition is true."] = "La condición completa se cumple."
L["The whole condition is false."] = "La condición completa no se cumple."
L["%s: %s."] = "Valor actual de «%s»: %s."
L["Your %s: %s."] = "Tu valor de %s: %s."
L["It must be more than %s."] = "Debe ser más de %s."
L["It must be at least %s."] = "Debe ser al menos %s."
L["It must be less than %s."] = "Debe ser menos de %s."
L["It must be at most %s."] = "Debe ser como máximo %s."
L["It must be %s."] = "Debe ser %s."
L["It must not be %s."] = "No debe ser %s."
L["Not is on: it turns the answer around."] = "«No» está activado: invierte el resultado."
L["All of its checks are true."] = "Se cumplen todas sus comprobaciones."
L["None of its checks is true."] = "No se cumple ninguna de sus comprobaciones."
L["These are true:"] = "Se cumplen:"
L["These are false:"] = "No se cumplen:"
L["These are not known:"] = "No se conocen:"
L["Group %d"] = "Grupo %d"
L["Unknown: %s"] = "Desconocido: %s"
L["the text has an error"] = "el texto tiene un error"
L["a check has an error"] = "una comprobación tiene un error"
L["no value right now"] = "sin valor ahora mismo"
L["sec"] = "s"
L["It is the first in its group."] = "Es el primero de su grupo."
L["It is the last in its group."] = "Es el último de su grupo."
L["It is in the outermost group."] = "Está en el grupo exterior."
L["There is no other group."] = "No hay ningún otro grupo."
L["There is no check yet."] = "Aún no hay ninguna comprobación."
L["Yes"] = "Sí"
L["No"] = "No"
L["Search"] = "Buscar"
L["No matches"] = "Sin resultados"
L["Nothing to search."] = "No hay nada que buscar."
L["Not in the list: %s. Kept as written."] = "No está en la lista: %s. Se deja como está escrito."
L["Pick one first."] = "Elige uno primero."
L["Back"] = "Atrás"
L["See also"] = "Ver también"
L["Select"] = "Seleccionar"
L["Click to select. Drag to move."] = "Haz clic para seleccionar. Arrastra para mover."
L["Not kept: %s"] = "No se ha conservado: %s"
L["Move to Action List"] = "Mover a una lista de acciones"
L["New Action List…"] = "Nueva lista de acciones…"
L["never runs"] = "nunca se ejecuta"
L["The entry may still be shown for another enemy, as a target swap."] =
    "La entrada aún puede mostrarse para otro enemigo, como cambio de objetivo."
L["Action Result"] = "Resultado de la acción"
L["Label Result"] = "Resultado de la etiqueta"
L["Icon Result"] = "Resultado del icono"
L["Add Modifier"] = "Añadir modificador"
L["All"] = "Todo"
L["Remove"] = "Quitar"
L["Not set"] = "Sin definir"
L["Click for more."] = "Haz clic para saber más."
L["Remove. Also clears %s."] = "Quitar. También borra: %s."
L["Entries"] = "Entradas"
L["Entry Summary"] = "Resumen de la entrada"
L["Add Entry Below"] = "Añadir entrada debajo"
L["Duplicate Entry"] = "Duplicar entrada"
L["Delete Entry"] = "Eliminar entrada"
L["Enable or Disable"] = "Activar o desactivar"
L["(empty list)"] = "(lista vacía)"
L["New Action List"] = "Nueva lista de acciones"
L["Line %d"] = "Línea %d"
L["Create and Move"] = "Crear y mover"
L["Restart Sequence"] = "Reiniciar secuencia"
L["Sequence"] = "Secuencia"
L["Add Call in %s"] = "Añadir llamada en %s"
L["Remove Action List %s?"] = "¿Quitar la lista de acciones %s?"
L["Remove Action List"] = "Quitar la lista de acciones"
L["The action lists default and precombat cannot be removed."] =
    "Las listas de acciones default y precombat no se pueden quitar."
L["Removing this action list deletes its entries (%d)."] =
    "Al quitar esta lista de acciones se eliminan sus entradas (%d)."
L["Called from %s."] = "Llamada desde: %s."
L["Deleting its last entry removes this action list. Called from %s."] =
    "Al eliminar su última entrada se quita esta lista de acciones. Llamada desde: %s."
L["Moving its last entry removes this action list. Called from %s."] =
    "Al mover su última entrada se quita esta lista de acciones. Llamada desde: %s."
L["Call Instead"] = "Llamar en su lugar"
L["Change Calls"] = "Cambiar llamadas"
L["Delete Calls"] = "Eliminar llamadas"
L["Delete Calls also removes: %s."] = "«Eliminar llamadas» también quita: %s."
L["Accept removes the comment in %s."] = "Al aceptar se quita el comentario de: %s."
L["The comment in %s is gone."] = "El comentario de %s ya no está."
L["The comment in line %d is gone."] = "El comentario de la línea %d ya no está."
L["No ability"] = "Sin habilidad"
L["and %d more"] = "y %d más"
L["The action list %s has no entries, so the text leaves it out."] =
    "La lista de acciones %s no tiene entradas, así que el texto la omite."
L["Built-in priority. Updates replace your changes; copy it to keep them."] =
    "Prioridad integrada. Las actualizaciones reemplazan tus cambios; cópiala para conservarlos."
L["No description for this name yet."] = "Este nombre aún no tiene descripción."
L["For %s, write target.health.pct<=%d, not <%d: when it becomes usable, Hekili can read exactly %d."] =
    "Para %s, escribe target.health.pct<=%d, no <%d: cuando se puede usar, Hekili puede leer exactamente %d."
L["Used in %d |4entry:entries;."] = "Se usa en %d |4entrada:entradas;."
L["Not used yet."] = "Aún no se usa."

-- Hekili/Options/EntryTab.lua
L["This entry gave an error in play: %s"] = "Esta entrada ha dado un error en el juego: %s"
L["This entry is no longer in the priority. Nothing was changed."] =
    "Esta entrada ya no está en la prioridad. No se ha cambiado nada."

-- Hekili/Options/PriorityTab.lua
L["Changes not imported yet. Press Import to use them."] = "Cambios aún sin importar. Pulsa Importar para usarlos."
L["This text differs from your action lists. Import replaces them."] =
    "Este texto difiere de tus listas de acciones. Importar las reemplaza."
L["Editing your action lists, not the Source text."] = "Editas tus listas de acciones, no el texto de origen."
L["Edit Source Text Instead"] = "Editar el texto de origen"
L["Your changes in this window will be lost."] = "Se perderán tus cambios en esta ventana."
L["Discard Changes"] = "Descartar cambios"
L["Replace the Source text?"] = "¿Reemplazar el texto de origen?"
L["The Source text has changes that are not in your action lists. They will be lost."] =
    "El texto de origen tiene cambios que no están en tus listas de acciones. Se perderán."
L["Replace"] = "Reemplazar"
L["This priority is not the one you opened any more. Nothing was changed."] =
    "Esta prioridad ya no es la que abriste. No se ha cambiado nada."
L["Edit this priority's action lists. Accept puts them into the Source text; Import puts that to use."] =
    "Edita las listas de acciones de esta prioridad. Aceptar las pone en el texto de origen; Importar lo aplica."

-- Hekili/Options/CdmPanelView.lua
L["In combat"] = "En combate"
L["Checking layout"] = "Comprobando el diseño"
L["Reload pending"] = "Recarga pendiente"
L["Managed by Hekili"] = "Gestionado por Hekili"
L["Your layout"] = "Tu diseño"
L["On a bar"] = "En una barra"
L["Not on a bar"] = "Sin barra"
L["Layout"] = "Diseño"
L["Auras Hekili reads"] = "Auras que lee Hekili"
L["Turn one off and Hekili ignores it."] = "Desactiva una y Hekili la ignora."
L["Search auras"] = "Buscar auras"
L["%d of %d read by Hekili"] = "Hekili lee %d de %d"
L["|cffffd100Gold|r: on a bar   |cffa19d92Grey|r: not on a bar"] =
    "|cffffd100Dorado|r: en una barra   |cffa19d92Gris|r: sin barra"
L["No aura matches."] = "Ninguna aura coincide."

-- Hekili/Integrations/Recommendations.lua
L["A recommendation listener for the %s display was not registered: %d listeners with a display are registered already."] =
    "Un oyente de recomendaciones para la pantalla %s no se registró: ya hay %d oyentes con una pantalla registrados."

-- Hekili/Engine/Sim/Scripts.lua
L["an entry in the priority %s (%s, entry %d) has a condition that gives an error. It is skipped while it does. Open the entry to see the error."] =
    "una entrada de la prioridad %s (%s, entrada %d) tiene una condición que da error. Mientras lo dé, se omite. Abre la entrada para ver el error."
L["This priority compares %s with %d exact values; Hekili can watch %d. Those conditions use the nearest 1%% instead."] =
    "Esta prioridad compara %s con %d valores exactos; Hekili puede vigilar %d. Esas condiciones usan en su lugar el paso del 1 %% más cercano."
L["Priority '%s' list '%s' line %d reads the window '%s', which this priority does not declare, so that window reads as closed and the line may never fire, or fire differently. If this is a copy of a built-in priority, copy it again."] =
    "La prioridad '%s', lista '%s', línea %d lee la ventana '%s', que esta prioridad no declara, así que esa ventana cuenta como cerrada y la línea puede no activarse nunca, o activarse de otra forma. Si es una copia de una prioridad integrada, vuelve a copiarla."
L["Priority %s, list %s, line %d reads your health without health.known first. While Hekili cannot read your health it counts as full, so this line can show when it should not: start its condition with health.known&."] =
    "La prioridad %s, lista %s, línea %d lee tu salud sin health.known delante. Mientras Hekili no puede leer tu salud, cuenta como llena, así que esta línea puede mostrarse cuando no debería: empieza su condición con health.known&."

-- Hekili/Engine/Sim/Core.lua
L["|cFFFF0000WARNING|r: This version of Hekili Forever is for a newer WoW Forever client; you should reinstall for %s."] =
    "|cFFFF0000AVISO|r: esta versión de Hekili Forever es para un cliente de WoW Forever más nuevo; reinstala la versión para %s."

-- No longer used (the English changed or went away): reuse or delete
L["Now: %s"] = "Ahora: %s"
L["%s: once health is under (%%)"] = "%s: cuando la salud baje de (%%)"
L["The priority shows %s in the Defensives display once your health is under this percentage (Hekili reads it in 1%% steps), and only while Hekili can read your health in combat."] =
    "La prioridad muestra %s en el panel de defensivas cuando tu salud baja de este porcentaje (Hekili la lee en pasos del 1 %%), y solo mientras Hekili pueda leer tu salud en combate."
L["Specify the time, in seconds, as a number or as an expression that evaluates to a number.\nDefault is |cFFFFD1000.5|r.  An example expression would be |cFFFFD100energy.time_to_max|r."] =
    "Indica el tiempo en segundos, como número o como expresión que dé un número.\nEl valor predeterminado es |cFFFFD1000.5|r.  Un ejemplo de expresión sería |cFFFFD100energy.time_to_max|r."
