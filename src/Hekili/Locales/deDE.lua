-- Locales/deDE.lua
-- German (deDE) translation of Hekili Forever (Hekili). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili", "deDE")
if not L then
    return
end

-- Hekili/UI/MultilineEditor.lua
L["Values"] = "Werte"
L["Usage: %s"] = "Verwendung: %s"

-- Hekili/Engine/Sim/State.lua
L["%s placed on hold until end of combat."] = "%s bis zum Kampfende zurückgestellt."
L["%s placed on hold."] = "%s zurückgestellt."
L["%s hold removed."] = "%s nicht mehr zurückgestellt."

-- Hekili/Engine/Sim/Events.lua
L["%s does not have any Hekili Forever modules loaded (yet).\nWatch for updates."] =
    "%s hat (noch) keine Module von Hekili Forever geladen.\nAchte auf Updates."
L["Hekili Forever is designed for level %s content.\nIt may not work as expected below level %s."] =
    "Hekili Forever ist für Inhalte der Stufe %s ausgelegt.\nUnterhalb von Stufe %s funktioniert es eventuell nicht wie erwartet."

-- Hekili/Engine/Schema/Spec/Abilities.lua
-- L["R%d"] = ""
L["Interrupts"] = "Unterbrechungen"
L["Cooldowns"] = "Abklingzeiten"
L["Defensives"] = "Defensive"

-- Hekili/Engine/Schema/Spec/Packs.lua
L["The %s priority was retired; a spec that used it now runs %s."] =
    "Die Priorität %s wurde eingestellt; eine Spezialisierung, die sie nutzte, verwendet jetzt %s."
L["The |cFFFFD100%s|r priority was updated."] = "Die Priorität |cFFFFD100%s|r wurde aktualisiert."
L["The |cFFFFD100%s|r and |cFFFFD100%s|r priorities were updated."] =
    "Die Prioritäten |cFFFFD100%s|r und |cFFFFD100%s|r wurden aktualisiert."
L["The %s, and |cFFFFD100%s|r priorities were updated."] = "Die Prioritäten %s und |cFFFFD100%s|r wurden aktualisiert."
L["The |cFFFFD100%s|r priority was reverted."] = "Die Priorität |cFFFFD100%s|r wurde zurückgesetzt."
L["The |cFFFFD100%s|r and |cFFFFD100%s|r priorities were reverted."] =
    "Die Prioritäten |cFFFFD100%s|r und |cFFFFD100%s|r wurden zurückgesetzt."
L["The %s, and |cFFFFD100%s|r priorities were reverted."] =
    "Die Prioritäten %s und |cFFFFD100%s|r wurden zurückgesetzt."
L["Default"] = "Standard"
L["Enter a name."] = "Gib einen Namen ein."
L["That name is already taken."] = "Dieser Name ist bereits vergeben."
L["No specialization."] = "Keine Spezialisierung."
L["No such preset."] = "Diese Voreinstellung gibt es nicht."
L["This preset was made by a newer Hekili; update Hekili to import it."] =
    "Diese Voreinstellung stammt aus einer neueren Hekili-Version; aktualisiere Hekili, um sie zu importieren."
L["This is not a preset."] = "Das ist keine Voreinstellung."
L["This preset cannot be upgraded yet."] = "Diese Voreinstellung kann noch nicht aktualisiert werden."
L["Imported"] = "Importiert"
L["A built-in preset is now named %s; your preset of that name is now %s."] =
    "Eine eingebaute Voreinstellung heißt jetzt %s; deine Voreinstellung mit diesem Namen heißt jetzt %s."

-- Hekili/Engine/Schema/Spec/Activation.lua
L["%s: the |cFFFFD100%s|r priority, picked for you."] = "%s: die Priorität |cFFFFD100%s|r, für dich gewählt."
L["%s, picked for you."] = "%s, für dich gewählt."

-- Hekili/Engine/Schema/Shared.lua
L["%s Threshold"] = "%s-Schwelle"
L["%s Threshold (%s)"] = "%s-Schwelle (%s)"
L["Recommend %s in the Defensives display when your health falls below this percent while in %s."] =
    "Empfiehlt %s in der Defensive-Anzeige, wenn deine Gesundheit in %s unter diesen Prozentwert fällt."
L["Recommend %s in the Defensives display when your health falls below this percent."] =
    "Empfiehlt %s in der Defensive-Anzeige, wenn deine Gesundheit unter diesen Prozentwert fällt."
L["Hekili reads your health in whole percents, and only while the game shows it in combat."] =
    "Hekili liest deine Gesundheit in ganzen Prozent, und nur, solange das Spiel sie im Kampf zeigt."

-- Hekili/Engine/Schema/Threat.lua
L["Threat"] = "Bedrohung"
L["Who your enemies attack, and how close you are to being attacked."] =
    "Wen deine Gegner angreifen und wie nah du daran bist, angegriffen zu werden."
L["Threat Level"] = "Bedrohungsstufe"
L["How your threat stands on your target, from 0 to 3. At 3 it attacks you and will go on."] =
    "Deine Bedrohung beim Ziel, von 0 bis 3. Bei 3 greift es dich an und bleibt dabei."
L["Target Attacks You"] = "Ziel greift dich an"
L["Yes while your target attacks you."] = "Ja, solange dein Ziel dich angreift."
L["Your target attacks you"] = "Dein Ziel greift dich an"
L["Your target does not attack you"] = "Dein Ziel greift dich nicht an"
L["Target Attacks Someone Else"] = "Ziel greift andere an"
L["Yes while your target attacks someone else."] = "Ja, solange dein Ziel jemand anderen angreift."
L["Your target attacks someone else"] = "Dein Ziel greift jemand anderen an"
L["Your target does not attack someone else"] = "Dein Ziel greift niemand anderen an"
L["Enemies on Others"] = "Gegner bei anderen"
L["How many enemies attack someone else."] = "Wie viele Gegner jemand anderen angreifen."

-- Hekili/Engine/Schema/AplDocs.lua
L["%s is more than %s"] = "%s ist mehr als %s"
L["%s is at least %s"] = "%s ist mindestens %s"
L["%s is less than %s"] = "%s ist weniger als %s"
L["%s is at most %s"] = "%s ist höchstens %s"
L["%s is %s"] = "%s ist %s"
L["%s is not %s"] = "%s ist nicht %s"
L["%s is true"] = "%s ist wahr"
L["%s is false"] = "%s ist falsch"
L["%s: %s is more than %s"] = "%s: %s ist mehr als %s"
L["%s: %s is at least %s"] = "%s: %s ist mindestens %s"
L["%s: %s is less than %s"] = "%s: %s ist weniger als %s"
L["%s: %s is at most %s"] = "%s: %s ist höchstens %s"
L["%s: %s is %s"] = "%s: %s ist %s"
L["%s: %s is not %s"] = "%s: %s ist nicht %s"
L["%s is on"] = "%s ist an"
L["%s is off"] = "%s ist aus"
L["You have more than %2$s %1$s"] = "Du hast mehr als %2$s %1$s"
L["You have at least %2$s %1$s"] = "Du hast mindestens %2$s %1$s"
L["You have less than %2$s %1$s"] = "Du hast weniger als %2$s %1$s"
L["You have at most %2$s %1$s"] = "Du hast höchstens %2$s %1$s"
L["You have exactly %2$s %1$s"] = "Du hast genau %2$s %1$s"
L["You do not have exactly %2$s %1$s"] = "Du hast nicht genau %2$s %1$s"
L["%s has more than %s |4stack:stacks;"] = "%s hat mehr als %s |4Stapel:Stapel;"
L["%s has at least %s |4stack:stacks;"] = "%s hat mindestens %s |4Stapel:Stapel;"
L["%s has less than %s |4stack:stacks;"] = "%s hat weniger als %s |4Stapel:Stapel;"
L["%s has at most %s |4stack:stacks;"] = "%s hat höchstens %s |4Stapel:Stapel;"
L["%s has exactly %s |4stack:stacks;"] = "%s hat genau %s |4Stapel:Stapel;"
L["%s does not have exactly %s |4stack:stacks;"] = "%s hat nicht genau %s |4Stapel:Stapel;"
L["%s has more than %s |4stack:stacks; on your target"] = "%s hat mehr als %s |4Stapel:Stapel; auf deinem Ziel"
L["%s has at least %s |4stack:stacks; on your target"] = "%s hat mindestens %s |4Stapel:Stapel; auf deinem Ziel"
L["%s has less than %s |4stack:stacks; on your target"] = "%s hat weniger als %s |4Stapel:Stapel; auf deinem Ziel"
L["%s has at most %s |4stack:stacks; on your target"] = "%s hat höchstens %s |4Stapel:Stapel; auf deinem Ziel"
L["%s has exactly %s |4stack:stacks; on your target"] = "%s hat genau %s |4Stapel:Stapel; auf deinem Ziel"
L["%s does not have exactly %s |4stack:stacks; on your target"] =
    "%s hat nicht genau %s |4Stapel:Stapel; auf deinem Ziel"
L["%s has more than %s left"] = "%s hält noch mehr als %s an"
L["%s has at least %s left"] = "%s hält noch mindestens %s an"
L["%s has less than %s left"] = "%s hält noch weniger als %s an"
L["%s has at most %s left"] = "%s hält noch höchstens %s an"
L["%s has exactly %s left"] = "%s hält noch genau %s an"
L["%s does not have exactly %s left"] = "%s hält nicht genau noch %s an"
L["%s has more than %s left on your target"] = "%s hält noch mehr als %s auf deinem Ziel an"
L["%s has at least %s left on your target"] = "%s hält noch mindestens %s auf deinem Ziel an"
L["%s has less than %s left on your target"] = "%s hält noch weniger als %s auf deinem Ziel an"
L["%s has at most %s left on your target"] = "%s hält noch höchstens %s auf deinem Ziel an"
L["%s has exactly %s left on your target"] = "%s hält noch genau %s auf deinem Ziel an"
L["%s does not have exactly %s left on your target"] = "%s hält nicht genau noch %s auf deinem Ziel an"
L["%s is ready in more than %s"] = "%s ist in mehr als %s bereit"
L["%s is ready in %s or more"] = "%s ist in mindestens %s bereit"
L["%s is ready in less than %s"] = "%s ist in weniger als %s bereit"
L["%s is ready in %s or less"] = "%s ist in höchstens %s bereit"
L["%s is ready in exactly %s"] = "%s ist in genau %s bereit"
L["%s is not ready in exactly %s"] = "%s ist nicht in genau %s bereit"
L["The cooldown of %s is longer than %s"] = "Die Abklingzeit beträgt bei %s mehr als %s"
L["The cooldown of %s is %s or longer"] = "Die Abklingzeit beträgt bei %s mindestens %s"
L["The cooldown of %s is shorter than %s"] = "Die Abklingzeit beträgt bei %s weniger als %s"
L["The cooldown of %s is %s or shorter"] = "Die Abklingzeit beträgt bei %s höchstens %s"
L["The cooldown of %s is exactly %s"] = "Die Abklingzeit beträgt bei %s genau %s"
L["The cooldown of %s is not exactly %s"] = "Die Abklingzeit beträgt bei %s nicht genau %s"
L["%s takes more than %s to cast"] = "%s braucht mehr als %s zum Wirken"
L["%s takes at least %s to cast"] = "%s braucht mindestens %s zum Wirken"
L["%s takes less than %s to cast"] = "%s braucht weniger als %s zum Wirken"
L["%s takes at most %s to cast"] = "%s braucht höchstens %s zum Wirken"
L["%s takes exactly %s to cast"] = "%s braucht genau %s zum Wirken"
L["%s does not take exactly %s to cast"] = "%s braucht nicht genau %s zum Wirken"
L["You last used %s more than %s ago"] = "Zuletzt genutzt: %s, vor mehr als %s"
L["You last used %s at least %s ago"] = "Zuletzt genutzt: %s, vor mindestens %s"
L["You last used %s less than %s ago"] = "Zuletzt genutzt: %s, vor weniger als %s"
L["You last used %s at most %s ago"] = "Zuletzt genutzt: %s, vor höchstens %s"
L["You last used %s exactly %s ago"] = "Zuletzt genutzt: %s, vor genau %s"
L["You did not last use %s exactly %s ago"] = "Zuletzt genutzt: %s, nicht vor genau %s"
L["The talent %s has more than %s |4rank:ranks;"] = "Das Talent %s hat mehr als %s |4Rang:Ränge;"
L["The talent %s has at least %s |4rank:ranks;"] = "Das Talent %s hat mindestens %s |4Rang:Ränge;"
L["The talent %s has less than %s |4rank:ranks;"] = "Das Talent %s hat weniger als %s |4Rang:Ränge;"
L["The talent %s has at most %s |4rank:ranks;"] = "Das Talent %s hat höchstens %s |4Rang:Ränge;"
L["The talent %s has exactly %s |4rank:ranks;"] = "Das Talent %s hat genau %s |4Rang:Ränge;"
L["The talent %s does not have exactly %s |4rank:ranks;"] = "Das Talent %s hat nicht genau %s |4Rang:Ränge;"
L["%s is on more than %s |4enemy:enemies;"] = "%s ist auf mehr als %s |4Gegner:Gegnern;"
L["%s is on at least %s |4enemy:enemies;"] = "%s ist auf mindestens %s |4Gegner:Gegnern;"
L["%s is on less than %s |4enemy:enemies;"] = "%s ist auf weniger als %s |4Gegner:Gegnern;"
L["%s is on at most %s |4enemy:enemies;"] = "%s ist auf höchstens %s |4Gegner:Gegnern;"
L["%s is on exactly %s |4enemy:enemies;"] = "%s ist auf genau %s |4Gegner:Gegnern;"
L["%s is not on exactly %s |4enemy:enemies;"] = "%s ist nicht auf genau %s |4Gegner:Gegnern;"
L["You face more than %s |4enemy:enemies;"] = "Du kämpfst gegen mehr als %s |4Gegner:Gegner;"
L["You face at least %s |4enemy:enemies;"] = "Du kämpfst gegen mindestens %s |4Gegner:Gegner;"
L["You face less than %s |4enemy:enemies;"] = "Du kämpfst gegen weniger als %s |4Gegner:Gegner;"
L["You face at most %s |4enemy:enemies;"] = "Du kämpfst gegen höchstens %s |4Gegner:Gegner;"
L["You face exactly %s |4enemy:enemies;"] = "Du kämpfst gegen genau %s |4Gegner:Gegner;"
L["You do not face exactly %s |4enemy:enemies;"] = "Du kämpfst nicht gegen genau %s |4Gegner:Gegner;"
L["The fight ends in more than %s"] = "Der Kampf endet in mehr als %s"
L["The fight ends in %s or more"] = "Der Kampf endet in mindestens %s"
L["The fight ends in less than %s"] = "Der Kampf endet in weniger als %s"
L["The fight ends in %s or less"] = "Der Kampf endet in höchstens %s"
L["The fight ends in exactly %s"] = "Der Kampf endet in genau %s"
L["The fight does not end in exactly %s"] = "Der Kampf endet nicht in genau %s"
L["You have been in combat for more than %s"] = "Du bist seit mehr als %s im Kampf"
L["You have been in combat for %s or more"] = "Du bist seit mindestens %s im Kampf"
L["You have been in combat for less than %s"] = "Du bist seit weniger als %s im Kampf"
L["You have been in combat for %s or less"] = "Du bist seit höchstens %s im Kampf"
L["You have been in combat for exactly %s"] = "Du bist seit genau %s im Kampf"
L["You have not been in combat for exactly %s"] = "Du bist nicht seit genau %s im Kampf"
L["The global cooldown ends in more than %s"] = "Die globale Abklingzeit endet in mehr als %s"
L["The global cooldown ends in %s or more"] = "Die globale Abklingzeit endet in mindestens %s"
L["The global cooldown ends in less than %s"] = "Die globale Abklingzeit endet in weniger als %s"
L["The global cooldown ends in %s or less"] = "Die globale Abklingzeit endet in höchstens %s"
L["The global cooldown ends in exactly %s"] = "Die globale Abklingzeit endet in genau %s"
L["The global cooldown does not end in exactly %s"] = "Die globale Abklingzeit endet nicht in genau %s"
L["Your target dies in more than %s"] = "Dein Ziel stirbt in mehr als %s"
L["Your target dies in %s or more"] = "Dein Ziel stirbt in mindestens %s"
L["Your target dies in less than %s"] = "Dein Ziel stirbt in weniger als %s"
L["Your target dies in %s or less"] = "Dein Ziel stirbt in höchstens %s"
L["Your target dies in exactly %s"] = "Dein Ziel stirbt in genau %s"
L["Your target does not die in exactly %s"] = "Dein Ziel stirbt nicht in genau %s"
L["%s is up"] = "%s ist aktiv"
L["%s is not up"] = "%s ist nicht aktiv"
L["%s is on your target"] = "%s ist auf deinem Ziel"
L["%s is not on your target"] = "%s ist nicht auf deinem Ziel"
L["%s is off cooldown"] = "%s ist nicht auf Abklingzeit"
L["%s is on cooldown"] = "%s ist auf Abklingzeit"
L["You know %s"] = "Du beherrschst %s"
L["You do not know %s"] = "Du beherrschst %s nicht"
L["You have %s"] = "Du hast %s"
L["You do not have %s"] = "Du hast %s nicht"
L["The window %s is closed"] = "Das Fenster %s ist geschlossen"
L["The window %s is open"] = "Das Fenster %s ist offen"
L["Your pet is out"] = "Dein Begleiter ist da"
L["Your pet is not out"] = "Dein Begleiter ist nicht da"
L["%s is out"] = "%s ist da"
L["%s is not out"] = "%s ist nicht da"
L["Stacks"] = "Stapel"
L["Its stacks now; 0 while it is not up."] = "Die Stapel jetzt; 0, solange der Effekt nicht aktiv ist."
L["Max Stacks"] = "Max. Stapel"
L["The most stacks it can have."] = "Die höchste Zahl an Stapeln."
L["Ticks Done"] = "Erfolgte Ticks"
L["How many times it has ticked."] = "Wie oft der Effekt schon getickt hat."
L["Ticks Left"] = "Übrige Ticks"
L["How many ticks are still to come."] = "Wie viele Ticks noch kommen."
L["Tick Time"] = "Tickabstand"
L["The time between two ticks."] = "Die Zeit zwischen zwei Ticks."
L["Is Up"] = "Aktiv"
L["Yes while it is up."] = "Ja, solange der Effekt aktiv ist."
L["Is Not Up"] = "Nicht aktiv"
L["Yes while it is not up."] = "Ja, solange der Effekt nicht aktiv ist."
L["Ticking"] = "Tickt"
L["Yes while it is up, the same as Is Up."] = "Ja, solange der Effekt aktiv ist, wie bei Aktiv."
L["Refreshable"] = "Erneuerbar"
L["Yes when it is not up, or has less than 30 percent of its duration left."] =
    "Ja, wenn der Effekt nicht aktiv ist oder weniger als 30 Prozent seiner Dauer übrig sind."
L["%s can be refreshed"] = "%s kann erneuert werden"
L["%s cannot be refreshed yet"] = "%s kann noch nicht erneuert werden"
L["At Max Stacks"] = "Max. Stapel erreicht"
L["Yes while it has the most stacks it can have."] = "Ja, solange der Effekt die höchste Zahl an Stapeln hat."
L["%s has all its stacks"] = "%s hat alle Stapel"
L["%s does not have all its stacks"] = "%s hat nicht alle Stapel"
L["Stack Percent"] = "Stapel in Prozent"
L["Its stacks as a share of the most it can have."] = "Die Stapel als Anteil der höchsten Zahl."
L["Value"] = "Wert"
L["The number the effect carries; 0 while it is not up."] =
    "Die Zahl, die der Effekt trägt; 0, solange er nicht aktiv ist."
L["Value of All Stacks"] = "Wert aller Stapel"
L["Its value times its stacks."] = "Der Wert mal die Stapel."
L["Time Left"] = "Restzeit"
L["The time until it ends; 0 while it is not up."] = "Die Zeit bis zum Ende; 0, solange der Effekt nicht aktiv ist."
L["Duration"] = "Dauer"
L["How long it lasts in full."] = "Wie lange der Effekt insgesamt anhält."
L["Time to Refreshable"] = "Zeit bis erneuerbar"
L["The time until less than 30 percent of its duration is left."] =
    "Die Zeit, bis weniger als 30 Prozent der Dauer übrig sind."
L["Time to Next Tick"] = "Zeit bis zum nächsten Tick"
L["The time until it ticks again; 3600 while it is not up."] =
    "Die Zeit bis zum nächsten Tick; 3600, solange der Effekt nicht aktiv ist."
L["Yes while it is on your target."] = "Ja, solange der Effekt auf deinem Ziel ist."
L["Yes while it is not on your target."] = "Ja, solange der Effekt nicht auf deinem Ziel ist."
L["The time until it ticks again; 0 while it is not up."] =
    "Die Zeit bis zum nächsten Tick; 0, solange der Effekt nicht aktiv ist."
L["Full Duration"] = "Volle Dauer"
L["How long a fresh one lasts."] = "Wie lange ein frischer Effekt anhält."
L["Damage Multiplier"] = "Schadensmultiplikator"
L["How much your bonuses raised its damage when you applied it; 0 while it is not up."] =
    "Wie stark deine Boni den Schaden beim Auftragen erhöht haben; 0, solange der Effekt nicht aktiv ist."
L["Charges"] = "Aufladungen"
L["The charges you have now."] = "Die Aufladungen, die du jetzt hast."
L["Max Charges"] = "Max. Aufladungen"
L["The most charges it can hold."] = "Die höchste Zahl an Aufladungen."
L["Recharge Time"] = "Aufladezeit"
L["How long one charge takes to come back."] = "Wie lange eine Aufladung zum Zurückkehren braucht."
L["Time to Max Charges"] = "Zeit bis max. Aufladungen"
L["The time until every charge is back."] = "Die Zeit, bis alle Aufladungen zurück sind."
L["Charges with Progress"] = "Aufladungen mit Fortschritt"
L["The charges you have, plus how much of the next one is back, such as 1.5."] =
    "Deine Aufladungen plus der Fortschritt der nächsten, zum Beispiel 1.5."
L["Ready"] = "Bereit"
L["Yes when it is off cooldown, or when you do not know it; no while it is switched off."] =
    "Ja, wenn die Abklingzeit vorbei ist oder du die Fähigkeit nicht erlernt hast; nein, solange sie ausgeschaltet ist."
L["Expected Time Left"] = "Erwartete Restzeit"
L["The time until it is ready, at the speed its cooldown has run so far."] =
    "Die Zeit bis bereit, im bisherigen Tempo der Abklingzeit."
L["Expected Length"] = "Erwartete Länge"
L["How long its cooldown lasts, at the speed it has run so far."] =
    "Wie lange die Abklingzeit im bisherigen Tempo dauert."
L["Cooldown Length"] = "Länge der Abklingzeit"
L["How long its cooldown lasts in full."] = "Wie lange die Abklingzeit insgesamt dauert."
L["Known"] = "Erlernt"
L["Yes when you have learned it."] = "Ja, wenn du die Fähigkeit erlernt hast."
L["Owned"] = "Im Besitz"
L["Yes when you have it and can use it."] = "Ja, wenn du den Gegenstand hast und nutzen kannst."
L["Cast Time"] = "Zauberzeit"
L["How long it takes to cast; 0 when it is instant."] = "Wie lange das Wirken dauert; 0 bei Spontanzaubern."
L["%s is instant"] = "%s ist ein Spontanzauber"
L["%s is not instant"] = "%s ist kein Spontanzauber"
L["Time to Die"] = "Zeit bis zum Tod"
L["The time until your target dies, as estimated; 3600 while nothing is known."] =
    "Die geschätzte Zeit, bis dein Ziel stirbt; 3600, solange nichts bekannt ist."
L["Yes when this is true of your target."] = "Ja, wenn das auf dein Ziel zutrifft."
L["Health"] = "Gesundheit"
L["Its health from 0 to 100, as estimated."] = "Die geschätzte Gesundheit, von 0 bis 100."
L["Max Health"] = "Max. Gesundheit"
L["Always 100: the game hides the real number."] = "Immer 100: Das Spiel verbirgt die echte Zahl."
L["Health Percent"] = "Gesundheit in Prozent"
L["Its health as a percentage of its full health."] = "Die Gesundheit in Prozent der vollen Gesundheit."
L["%s was your last cast"] = "%s war dein letzter Zauber"
L["%s was not your last cast"] = "%s war nicht dein letzter Zauber"
L["Out"] = "Da"
L["Yes while your pet is out."] = "Ja, solange dein Begleiter da ist."
L["Length"] = "Länge"
L["How long your global cooldown lasts now."] = "Wie lange deine globale Abklingzeit jetzt dauert."
L["One Pet Is Out"] = "Ein Begleiter ist da"
L["Yes while the pet of that name is out."] = "Ja, solange der Begleiter mit diesem Namen da ist."
L["Buff"] = "Buff"
L["An effect on you."] = "Ein Effekt auf dir."
L["Cast by You"] = "Von dir gewirkt"
L["Yes when you cast it."] = "Ja, wenn du ihn gewirkt hast."
L["%s was cast by you"] = "%s stammt von dir"
L["%s was not cast by you"] = "%s stammt nicht von dir"
L["Can Trigger"] = "Kann auslösen"
L["Yes when enough time has passed for it to trigger again."] =
    "Ja, wenn genug Zeit vergangen ist, um erneut auszulösen."
L["%s can trigger again"] = "%s kann wieder auslösen"
L["%s cannot trigger again yet"] = "%s kann noch nicht wieder auslösen"
L["Time to Next Trigger"] = "Zeit bis zum Auslösen"
L["The time until it can trigger again."] = "Die Zeit, bis der Effekt erneut auslösen kann."
L["Cooldown Left"] = "Rest der Abklingzeit"
L["The time until the ability of the same name is ready."] = "Die Zeit, bis die gleichnamige Fähigkeit bereit ist."
L["Last Gained"] = "Zuletzt erhalten"
L["When you last gained it, counted from the start of combat."] =
    "Wann du den Effekt zuletzt erhalten hast, ab Kampfbeginn gezählt."
L["Last Ended"] = "Zuletzt beendet"
L["When it last ended, counted from the start of combat."] = "Wann der Effekt zuletzt endete, ab Kampfbeginn gezählt."
L["Debuff"] = "Debuff"
L["An effect on your target."] = "Ein Effekt auf deinem Ziel."
L["Damage over Time"] = "Schaden über Zeit"
L["An effect on your target, the same as Debuff."] = "Ein Effekt auf deinem Ziel, wie bei Debuff."
L["Enemies with Debuff"] = "Gegner mit Debuff"
L["How many enemies have your effect on them."] = "Auf wie vielen Gegnern dein Effekt ist."
L["Cooldown"] = "Abklingzeit"
L["When an ability is ready again."] = "Wann eine Fähigkeit wieder bereit ist."
L["The time until it is ready; 0 when it is."] = "Die Zeit bis bereit; 0, wenn es so weit ist."
L["Ability"] = "Fähigkeit"
L["One of your abilities: what it costs, how long it takes, and whether you can use it."] =
    "Eine deiner Fähigkeiten: was sie kostet, wie lange sie dauert und ob du sie nutzen kannst."
L["Switched Off"] = "Ausgeschaltet"
L["Yes when it is switched off in the options or by a toggle."] =
    "Ja, wenn sie in den Optionen oder durch einen Schalter aus ist."
L["%s is switched off"] = "%s ist ausgeschaltet"
L["%s is not switched off"] = "%s ist nicht ausgeschaltet"
L["Ready to Use"] = "Nutzbar"
L["Yes when you can use it now; one that costs energy or focus counts when it will be ready within the forecast."] =
    "Ja, wenn du sie jetzt nutzen kannst; kostet sie Energie oder Fokus, zählt auch, wenn sie innerhalb der Vorschau bereit wird."
L["%s is usable soon enough"] = "%s ist früh genug nutzbar"
L["%s is not usable soon enough"] = "%s ist nicht früh genug nutzbar"
L["In Range"] = "In Reichweite"
L["Yes when your target is in its range, or it has none."] =
    "Ja, wenn dein Ziel in Reichweite ist oder die Fähigkeit keine hat."
L["Your target is in range of %s"] = "Dein Ziel ist in Reichweite: %s"
L["Your target is out of range of %s"] = "Dein Ziel ist außer Reichweite: %s"
L["In Flight"] = "Im Flug"
L["Yes while it is on its way to your target."] = "Ja, solange der Zauber zu deinem Ziel fliegt."
L["%s is on its way to your target"] = "%s fliegt zu deinem Ziel"
L["%s is not on its way to your target"] = "%s fliegt nicht zu deinem Ziel"
L["Being Used"] = "In Benutzung"
L["Yes while you cast it, and until the global cooldown it started ends."] =
    "Ja, solange du sie wirkst und bis die ausgelöste globale Abklingzeit endet."
L["You are using %s"] = "Du nutzt gerade %s"
L["You are not using %s"] = "Du nutzt gerade nicht %s"
L["Being Channeled"] = "Wird kanalisiert"
L["Yes while you channel it."] = "Ja, solange du sie kanalisierst."
L["You are channeling %s"] = "Du kanalisierst %s"
L["You are not channeling %s"] = "Du kanalisierst nicht %s"
L["Cost"] = "Kosten"
L["What it costs you now."] = "Was sie dich jetzt kostet."
L["Cost as a Negative"] = "Kosten als negative Zahl"
L["Its cost as a number below 0."] = "Die Kosten als Zahl unter 0."
L["Damage"] = "Schaden"
L["The damage the class module gives it; 1 when it gives none."] =
    "Der Schaden, den das Klassenmodul angibt; 1, wenn es keinen angibt."
L["Critical Strike Chance"] = "Kritische Trefferchance"
L["The chance that it strikes critically."] = "Die Chance auf einen kritischen Treffer."
L["Time to Use"] = "Nutzungsdauer"
L["Its cast time or its global cooldown, whichever is longer."] =
    "Die Zauberzeit oder die globale Abklingzeit, je nachdem, was länger ist."
L["Time Until Used"] = "Restliche Nutzungsdauer"
L["The time until its cast and its global cooldown are over; 0 while you do not use it."] =
    "Die Zeit, bis das Wirken und die globale Abklingzeit vorbei sind; 0, solange du sie nicht nutzt."
L["Channel Time Left"] = "Rest der Kanalisierung"
L["The time until your channel of it ends; 0 while you do not channel it."] =
    "Die Zeit bis zum Ende der Kanalisierung; 0, solange du sie nicht kanalisierst."
L["Travel Time"] = "Flugzeit"
L["How long it flies to your target."] = "Wie lange der Flug zu deinem Ziel dauert."
L["Time to Hit"] = "Zeit bis zum Treffer"
L["The time until it reaches your target; 0 while it is not in flight."] =
    "Die Zeit bis zum Treffer; 0, solange nichts fliegt."
L["Effect Time Left"] = "Restzeit des Effekts"
L["The time its effect has left on your target."] = "Die Restzeit des Effekts auf deinem Ziel."
L["Global Cooldown"] = "Globale Abklingzeit"
L["The global cooldown it starts."] = "Die globale Abklingzeit, die sie auslöst."
L["Time to Ready"] = "Zeit bis bereit"
L["The time until you can use it, waiting for its cost too; 999 when you cannot."] =
    "Die Zeit, bis du sie nutzen kannst, auch wegen der Kosten; 999, wenn es nicht geht."
L["The time until its cooldown ends."] = "Die Zeit, bis die Abklingzeit endet."
L["Time Since Use"] = "Zeit seit Nutzung"
L["The time since you last used it."] = "Die Zeit seit der letzten Nutzung."
L["Last Used"] = "Zuletzt genutzt"
L["When you last used it, counted from the start of combat."] =
    "Wann du sie zuletzt genutzt hast, ab Kampfbeginn gezählt."
L["Talent"] = "Talent"
L["One of your talents."] = "Eines deiner Talente."
L["Taken"] = "Gewählt"
L["Yes when you have at least one point in it."] = "Ja, wenn du mindestens einen Punkt darin hast."
L["You have the talent %s"] = "Du hast das Talent %s"
L["You do not have the talent %s"] = "Du hast das Talent %s nicht"
L["Rank"] = "Rang"
L["Your points in it; 0 when you have none."] = "Deine Punkte darin; 0, wenn du keine hast."
L["Setting"] = "Einstellung"
L["An option of your specialization, as you set it."] =
    "Eine Option deiner Spezialisierung, wie du sie eingestellt hast."
L["Variable"] = "Variable"
L["A value this priority works out itself, in its Set Variable entries."] =
    "Ein Wert, den diese Priorität selbst berechnet, in ihren Einträgen „Variable setzen“."
L["Toggle"] = "Schalter"
L["One of the Hekili switches, such as Cooldowns."] = "Einer der Schalter von Hekili, zum Beispiel Abklingzeiten."
L["Rotation Window"] = "Rotationsfenster"
L["A stretch of time the priority opens and closes itself, with steps in order."] =
    "Ein Zeitraum, den die Priorität selbst öffnet und schließt, mit Schritten in fester Folge."
L["Open"] = "Offen"
L["Yes while it is open."] = "Ja, solange das Fenster offen ist."
L["Closed"] = "Geschlossen"
L["Yes while it is closed."] = "Ja, solange das Fenster geschlossen ist."
L["Finished"] = "Fertig"
L["Yes when it is open and all its steps are done."] = "Ja, wenn das Fenster offen ist und alle Schritte erledigt sind."
L["The window %s is finished"] = "Das Fenster %s ist fertig"
L["The window %s is not finished"] = "Das Fenster %s ist nicht fertig"
L["The time until it closes; 0 while it is closed."] =
    "Die Zeit bis zum Schließen; 0, solange das Fenster geschlossen ist."
L["Time Open"] = "Offen seit"
L["How long it has been open."] = "Wie lange das Fenster schon offen ist."
L["Step"] = "Schritt"
L["The number of the step that comes next; 0 while it is closed."] =
    "Die Nummer des nächsten Schritts; 0, solange das Fenster geschlossen ist."
L["Next Step"] = "Nächster Schritt"
L["Yes when this ability is the step that comes next."] = "Ja, wenn diese Fähigkeit der nächste Schritt ist."
L["%2$s is next in the window %1$s"] = "%2$s ist im Fenster %1$s als Nächstes dran"
L["%2$s is not next in the window %1$s"] = "%2$s ist im Fenster %1$s nicht als Nächstes dran"
L["Last Ability"] = "Letzte Fähigkeit"
L["Yes when this was the last ability you used. With a number, so many uses back: 1 is the last."] =
    "Ja, wenn dies deine letzte Fähigkeit war. Mit einer Zahl so viele zurück: 1 ist die letzte."
L["Last on Global Cooldown"] = "Letzte mit GCD"
L["The same as Last Ability, counting only abilities on the global cooldown."] =
    "Wie bei Letzte Fähigkeit, nur für Fähigkeiten mit globaler Abklingzeit."
L["%s was your last cast on the global cooldown"] = "%s war dein letzter Zauber mit globaler Abklingzeit"
L["%s was not your last cast on the global cooldown"] = "%s war nicht dein letzter Zauber mit globaler Abklingzeit"
L["Last off Global Cooldown"] = "Letzte ohne GCD"
L["The same as Last Ability, counting only abilities off the global cooldown."] =
    "Wie bei Letzte Fähigkeit, nur für Fähigkeiten ohne globale Abklingzeit."
L["%s was your last cast off the global cooldown"] = "%s war dein letzter Zauber ohne globale Abklingzeit"
L["%s was not your last cast off the global cooldown"] = "%s war nicht dein letzter Zauber ohne globale Abklingzeit"
L["Target"] = "Ziel"
L["The enemy you have targeted."] = "Der Gegner, den du im Ziel hast."
L["Exists"] = "Vorhanden"
L["Yes when you have a target."] = "Ja, wenn du ein Ziel hast."
L["You have a target"] = "Du hast ein Ziel"
L["You have no target"] = "Du hast kein Ziel"
L["Close By"] = "Nahe"
L["Yes when your target is within about 8 yd, or when its distance is not known."] =
    "Ja, wenn dein Ziel höchstens etwa 8 m entfernt ist oder die Entfernung nicht bekannt ist."
L["Your target is close by"] = "Dein Ziel ist nahe"
L["Your target is not close by"] = "Dein Ziel ist nicht nahe"
L["Casting"] = "Wirkt"
L["Yes while your target casts a spell you can interrupt."] =
    "Ja, solange dein Ziel einen Zauber wirkt, den du unterbrechen kannst."
L["Your target is casting a spell you can interrupt"] = "Dein Ziel wirkt einen Zauber, den du unterbrechen kannst"
L["Your target is not casting a spell you can interrupt"] = "Dein Ziel wirkt keinen Zauber, den du unterbrechen kannst"
L["Moving"] = "In Bewegung"
L["Yes while your target moves; no in combat, where the game hides it."] =
    "Ja, solange sich dein Ziel bewegt; im Kampf nein, da das Spiel es verbirgt."
L["Your target is moving"] = "Dein Ziel bewegt sich"
L["Your target is not moving"] = "Dein Ziel bewegt sich nicht"
L["Time to Die Known"] = "Zeit bis zum Tod bekannt"
L["Yes when there is an estimate of when your target dies."] =
    "Ja, wenn es eine Schätzung gibt, wann dein Ziel stirbt."
L["It is known when your target dies"] = "Es ist bekannt, wann dein Ziel stirbt"
L["It is not known when your target dies"] = "Es ist nicht bekannt, wann dein Ziel stirbt"
L["Targets You"] = "Hat dich im Ziel"
L["Yes while your target has you as its target."] = "Ja, solange dein Ziel dich im Ziel hat."
L["Your target is targeting you"] = "Dein Ziel hat dich im Ziel"
L["Your target is not targeting you"] = "Dein Ziel hat dich nicht im Ziel"
L["Is a Boss"] = "Ist ein Boss"
L["Your target is a boss"] = "Dein Ziel ist ein Boss"
L["Your target is not a boss"] = "Dein Ziel ist kein Boss"
L["Is Not a Boss"] = "Ist kein Boss"
L["Yes when your target is not a boss."] = "Ja, wenn dein Ziel kein Boss ist."
L["Is Dead"] = "Ist tot"
L["Your target is dead"] = "Dein Ziel ist tot"
L["Your target is not dead"] = "Dein Ziel ist nicht tot"
L["Is a Training Dummy"] = "Ist eine Trainingsattrappe"
L["Your target is a training dummy"] = "Dein Ziel ist eine Trainingsattrappe"
L["Your target is not a training dummy"] = "Dein Ziel ist keine Trainingsattrappe"
L["Is a Player"] = "Ist ein Spieler"
L["Your target is a player"] = "Dein Ziel ist ein Spieler"
L["Your target is not a player"] = "Dein Ziel ist kein Spieler"
L["Is Friendly"] = "Ist freundlich"
L["Your target is friendly"] = "Dein Ziel ist freundlich"
L["Your target is not friendly"] = "Dein Ziel ist nicht freundlich"
L["Is in Your Party"] = "Ist in deiner Gruppe"
L["Your target is in your party"] = "Dein Ziel ist in deiner Gruppe"
L["Your target is not in your party"] = "Dein Ziel ist nicht in deiner Gruppe"
L["Is in Your Raid"] = "Ist in deinem Schlachtzug"
L["Your target is in your raid"] = "Dein Ziel ist in deinem Schlachtzug"
L["Your target is not in your raid"] = "Dein Ziel ist nicht in deinem Schlachtzug"
L["Is a Demon"] = "Ist ein Dämon"
L["Your target is a demon"] = "Dein Ziel ist ein Dämon"
L["Your target is not a demon"] = "Dein Ziel ist kein Dämon"
L["Is Undead"] = "Ist untot"
L["Your target is undead"] = "Dein Ziel ist untot"
L["Your target is not undead"] = "Dein Ziel ist nicht untot"
L["Creature Type"] = "Kreaturentyp"
L["What your target is, as a word such as 'beast'; 'unknown' while the game hides it."] =
    "Was dein Ziel ist, als Wort wie 'beast'; 'unknown', solange das Spiel es verbirgt."
L["Class"] = "Klasse"
L["The class of your target, when it is a player."] = "Die Klasse deines Ziels, wenn es ein Spieler ist."
L["Level"] = "Stufe"
L["The level of your target."] = "Die Stufe deines Ziels."
L["Other Enemies"] = "Weitere Gegner"
L["How many enemies there are besides your target."] = "Wie viele Gegner es außer deinem Ziel gibt."
L["NPC ID"] = "NPC-ID"
L["The number the game knows this kind of enemy by."] = "Die Nummer, unter der das Spiel diese Art Gegner führt."
L["Distance"] = "Entfernung"
L["About how many yards away your target is: the middle of the measured range."] =
    "Etwa wie viele Meter dein Ziel entfernt ist: die Mitte des gemessenen Bereichs."
L["Nearest Distance"] = "Geringste Entfernung"
L["Your target is at least this many yards away."] = "Dein Ziel ist mindestens so viele Meter entfernt."
L["Farthest Distance"] = "Größte Entfernung"
L["Your target is at most this many yards away."] = "Dein Ziel ist höchstens so viele Meter entfernt."
L["Within %s"] = "Innerhalb von %s"
L["Yes when your target is at most this many yards away, or when its distance is not known."] =
    "Ja, wenn dein Ziel höchstens so viele Meter entfernt ist oder die Entfernung nicht bekannt ist."
L["Your target is within %s yd"] = "Dein Ziel ist höchstens %s m entfernt"
L["Your target may be farther than %s yd"] = "Dein Ziel ist vielleicht weiter als %s m entfernt"
L["Outside %s"] = "Außerhalb von %s"
L["Yes when your target is at least this many yards away, or when its distance is not known."] =
    "Ja, wenn dein Ziel mindestens so viele Meter entfernt ist oder die Entfernung nicht bekannt ist."
L["Your target is %s yd away or more"] = "Dein Ziel ist mindestens %s m entfernt"
L["Your target may be closer than %s yd"] = "Dein Ziel ist vielleicht näher als %s m"
L["From %s to %s Away"] = "%s bis %s entfernt"
L["Yes when your target is this many yards away, or when its distance is not known."] =
    "Ja, wenn dein Ziel so viele Meter entfernt ist oder die Entfernung nicht bekannt ist."
L["Your target is %s to %s yd away"] = "Dein Ziel ist %s bis %s m entfernt"
L["Your target may be closer than %s yd or farther than %s yd"] =
    "Dein Ziel ist vielleicht näher als %s m oder weiter als %s m entfernt"
L["Time to %s%% Health"] = "Zeit bis %s%% Gesundheit"
L["The time until the health of your target falls this low, as estimated."] =
    "Die geschätzte Zeit, bis die Gesundheit deines Ziels so tief fällt."
L["Effect on It"] = "Effekt darauf"
L["Pet"] = "Begleiter"
L["Your pet, or one of your pets by its name."] = "Dein Begleiter, oder einer deiner Begleiter über seinen Namen."
L["Alive"] = "Am Leben"
L["Yes while your pet is out and alive."] = "Ja, solange dein Begleiter da und am Leben ist."
L["Your pet is alive"] = "Dein Begleiter lebt"
L["Your pet is not alive"] = "Dein Begleiter lebt nicht"
L["Dead"] = "Tot"
L["Yes while your pet is dead."] = "Ja, solange dein Begleiter tot ist."
L["Your pet is dead"] = "Dein Begleiter ist tot"
L["Your pet is not dead"] = "Dein Begleiter ist nicht tot"
L["Mana"] = "Mana"
L["The mana your pet has."] = "Das Mana deines Begleiters."
L["Rage"] = "Wut"
L["The rage your pet has."] = "Die Wut deines Begleiters."
L["Pet Focus"] = "Fokus des Begleiters"
L["The focus your pet has."] = "Der Fokus deines Begleiters."
L["Energy"] = "Energie"
L["The energy your pet has."] = "Die Energie deines Begleiters."
L["One Pet Is Not Out"] = "Ein Begleiter ist nicht da"
L["Yes while the pet of that name is not out."] = "Ja, solange der Begleiter mit diesem Namen nicht da ist."
L["Time Left for One Pet"] = "Restzeit eines Begleiters"
L["The time until the pet of that name leaves."] = "Die Zeit, bis der Begleiter mit diesem Namen verschwindet."
L["Count of One Pet"] = "Anzahl eines Begleiters"
L["How many pets of that name are out."] = "Wie viele Begleiter mit diesem Namen da sind."
L["The short cooldown most abilities share."] = "Die kurze Abklingzeit, die sich die meisten Fähigkeiten teilen."
L["The time until your global cooldown ends; 0 when it is over."] =
    "Die Zeit, bis deine globale Abklingzeit endet; 0, wenn sie vorbei ist."
L["The global cooldown is over"] = "Die globale Abklingzeit ist vorbei"
L["The global cooldown is not over"] = "Die globale Abklingzeit ist nicht vorbei"
L["For This Entry"] = "Für diesen Eintrag"
L["How long the global cooldown of this entry's ability lasts."] =
    "Wie lange die globale Abklingzeit der Fähigkeit dieses Eintrags dauert."
L["Enemies"] = "Gegner"
L["How many enemies you fight now. The modes for one target count 1; AoE counts at least 3, or your specialization's own number."] =
    "Gegen wie viele Gegner du jetzt kämpfst. Die Modi für ein Ziel zählen 1; AoE zählt mindestens 3 oder die eigene Zahl deiner Spezialisierung."
L["Combat Time"] = "Kampfzeit"
L["The time since combat started; 0 out of combat."] = "Die Zeit seit Kampfbeginn; 0 außerhalb des Kampfes."
L["You are not in combat"] = "Du bist nicht im Kampf"
L["You are in combat"] = "Du bist im Kampf"
L["Fight Time Left"] = "Restzeit des Kampfes"
L["The time until the fight ends, as estimated; a very high number while nothing is known."] =
    "Die geschätzte Zeit bis zum Kampfende; eine sehr hohe Zahl, solange nichts bekannt ist."
L["Fight Time Left Known"] = "Restzeit des Kampfes bekannt"
L["Yes when there is an estimate of when the fight ends."] = "Ja, wenn es eine Schätzung gibt, wann der Kampf endet."
L["It is known when the fight ends"] = "Es ist bekannt, wann der Kampf endet"
L["It is not known when the fight ends"] = "Es ist nicht bekannt, wann der Kampf endet"
L["You Are Moving"] = "Du bewegst dich"
L["Yes while your character moves."] = "Ja, solange sich dein Charakter bewegt."
L["You are moving"] = "Du bewegst dich"
L["You are standing still"] = "Du stehst still"
L["Amount"] = "Menge"
L["The best guess of what you have now. The game hides most resources."] =
    "Der beste Schätzwert deines jetzigen Vorrats. Das Spiel verbirgt die meisten Ressourcen."
L["Percent"] = "Prozent"
L["The best guess of what you have, as a percentage of your maximum."] =
    "Der beste Schätzwert deines Vorrats, in Prozent deines Maximums."
L["One of your resources. The game hides most of them, so there is a lowest, a highest and a best guess."] =
    "Eine deiner Ressourcen. Das Spiel verbirgt die meisten, daher gibt es einen niedrigsten, einen höchsten und einen besten Schätzwert."
L["Lowest Amount"] = "Niedrigste Menge"
L["The least you can have now. Test this one before you spend, so the ability never comes up short."] =
    "Das Wenigste, was du jetzt haben kannst. Prüfe diesen Wert vor dem Ausgeben, damit die Ressource immer reicht."
L["Highest Amount"] = "Höchste Menge"
L["The most you can have now. Test this one before you gain, so nothing goes to waste."] =
    "Das Meiste, was du jetzt haben kannst. Prüfe diesen Wert vor dem Gewinnen, damit nichts verfällt."
L["Maximum"] = "Maximum"
L["The most you can hold."] = "Das Meiste, was du halten kannst."
L["Missing"] = "Fehlend"
L["How much is missing to your maximum, by the best guess."] =
    "Wie viel bis zu deinem Maximum fehlt, nach dem besten Schätzwert."
L["Regeneration"] = "Regeneration"
L["How much you regenerate per second."] = "Wie viel du pro Sekunde regenerierst."
L["Lowest Percent"] = "Niedrigster Prozentwert"
L["The least you can have now, as a percentage of your maximum."] =
    "Das Wenigste, was du jetzt haben kannst, in Prozent deines Maximums."
L["Highest Percent"] = "Höchster Prozentwert"
L["The most you can have now, as a percentage of your maximum."] =
    "Das Meiste, was du jetzt haben kannst, in Prozent deines Maximums."
L["Percent Missing"] = "Fehlend in Prozent"
L["How much is missing, as a percentage of your maximum."] = "Wie viel fehlt, in Prozent deines Maximums."
L["Is Known"] = "Ist bekannt"
L["Yes while its value can be read. Health counts as full while it cannot."] =
    "Ja, solange der Wert gelesen werden kann. Gesundheit zählt als voll, solange das nicht geht."
L["The value of %s is known"] = "Der Wert ist bekannt: %s"
L["The value of %s is not known"] = "Der Wert ist nicht bekannt: %s"
L["Time to Maximum"] = "Zeit bis zum Maximum"
L["The time until you are at your maximum."] = "Die Zeit, bis du dein Maximum erreichst."
L["Time to %s"] = "Zeit bis %s"
L["The time until you have this much."] = "Die Zeit, bis du so viel hast."
L["Totems"] = "Totems"
L["Fire Totem"] = "Feuertotem"
L["Yes while your fire totem stands."] = "Ja, solange dein Feuertotem steht."
L["Your fire totem is up"] = "Dein Feuertotem steht"
L["Your fire totem is not up"] = "Dein Feuertotem steht nicht"
L["Fire Totem Time Left"] = "Restzeit des Feuertotems"
L["The time until your fire totem is gone."] = "Die Zeit, bis dein Feuertotem verschwindet."
L["Earth Totem"] = "Erdtotem"
L["Yes while your earth totem stands."] = "Ja, solange dein Erdtotem steht."
L["Your earth totem is up"] = "Dein Erdtotem steht"
L["Your earth totem is not up"] = "Dein Erdtotem steht nicht"
L["Earth Totem Time Left"] = "Restzeit des Erdtotems"
L["The time until your earth totem is gone."] = "Die Zeit, bis dein Erdtotem verschwindet."
L["Water Totem"] = "Wassertotem"
L["Yes while your water totem stands."] = "Ja, solange dein Wassertotem steht."
L["Your water totem is up"] = "Dein Wassertotem steht"
L["Your water totem is not up"] = "Dein Wassertotem steht nicht"
L["Water Totem Time Left"] = "Restzeit des Wassertotems"
L["The time until your water totem is gone."] = "Die Zeit, bis dein Wassertotem verschwindet."
L["Air Totem"] = "Lufttotem"
L["Yes while your air totem stands."] = "Ja, solange dein Lufttotem steht."
L["Your air totem is up"] = "Dein Lufttotem steht"
L["Your air totem is not up"] = "Dein Lufttotem steht nicht"
L["Air Totem Time Left"] = "Restzeit des Lufttotems"
L["The time until your air totem is gone."] = "Die Zeit, bis dein Lufttotem verschwindet."
L["Your totems, one of each element."] = "Deine Totems, eines je Element."
L["Main Hand Speed"] = "Tempo der Waffenhand"
L["The time between two swings of your main hand."] = "Die Zeit zwischen zwei Schlägen deiner Waffenhand."
L["Weapon Swings"] = "Waffenschläge"
L["Off Hand Speed"] = "Tempo der Schildhand"
L["The time between two swings of your off hand; 0 with no weapon there."] =
    "Die Zeit zwischen zwei Schlägen deiner Schildhand; 0 ohne Waffe darin."
L["The time until your channel ends; 0 while you do not channel."] =
    "Die Zeit, bis deine Kanalisierung endet; 0, solange du nicht kanalisierst."
L["Own Effect Refreshable"] = "Eigener Effekt erneuerbar"
L["Yes when the effect of this entry's ability is not up, or has less than 30 percent of its duration left."] =
    "Ja, wenn der Effekt der Fähigkeit dieses Eintrags nicht aktiv ist oder weniger als 30 Prozent seiner Dauer übrig hat."
L["Own Effect Time Left"] = "Restzeit des eigenen Effekts"
L["The time until the effect of this entry's ability ends; 0 while it is not up."] =
    "Die Zeit, bis der Effekt der Fähigkeit dieses Eintrags endet; 0, solange er nicht aktiv ist."
L["Own Effect Is Up"] = "Eigener Effekt aktiv"
L["Yes while the effect of this entry's ability is up."] =
    "Ja, solange der Effekt der Fähigkeit dieses Eintrags aktiv ist."
L["Yes in a boss fight, and while your target is a boss."] = "Ja in einem Bosskampf und solange dein Ziel ein Boss ist."
L["Combat"] = "Kampf"
L["When combat started, on the game's clock; 0 out of combat."] =
    "Wann der Kampf begann, nach der Uhr des Spiels; 0 außerhalb des Kampfes."
L["Your level."] = "Deine Stufe."
L["Any Of"] = "Eines von"
L["One of the checks is enough. Checks joined with & count as one."] =
    "Eine der Prüfungen genügt. Mit & verbundene Prüfungen zählen als eine."
L["All Of"] = "Alle von"
L["Every check must be true."] = "Jede Prüfung muss wahr sein."
L["Not"] = "Nicht"
L["Turns a check around: true when it is false. Put brackets after it when the check starts with one."] =
    "Kehrt eine Prüfung um: wahr, wenn sie falsch ist. Setze danach Klammern, wenn die Prüfung mit einer beginnt."
L["Only One Of"] = "Nur eines von"
L["True when exactly one of the two is true. Put brackets around both sides."] =
    "Wahr, wenn genau eines von beiden wahr ist. Setze beide Seiten in Klammern."
L["Equal To"] = "Gleich"
L["True when both sides are the same."] = "Wahr, wenn beide Seiten gleich sind."
L["Both True or Both False"] = "Beide wahr oder beide falsch"
L["Compares yes with yes only, never two numbers. Use = to compare numbers."] =
    "Vergleicht nur Ja mit Ja, nie zwei Zahlen. Nimm = für Zahlen."
L["Not Equal To"] = "Ungleich"
L["True when the two sides differ."] = "Wahr, wenn sich die Seiten unterscheiden."
L["Less Than"] = "Weniger als"
L["True when the left side is smaller."] = "Wahr, wenn die linke Seite kleiner ist."
L["At Most"] = "Höchstens"
L["True when the left side is smaller or the same."] = "Wahr, wenn die linke Seite kleiner oder gleich ist."
L["More Than"] = "Mehr als"
L["True when the left side is larger."] = "Wahr, wenn die linke Seite größer ist."
L["At Least"] = "Mindestens"
L["True when the left side is larger or the same."] = "Wahr, wenn die linke Seite größer oder gleich ist."
L["Plus"] = "Plus"
L["Adds the two."] = "Addiert beide."
L["Minus"] = "Minus"
L["Takes the right side away from the left."] = "Zieht die rechte Seite von der linken ab."
L["Times"] = "Mal"
L["Multiplies the two."] = "Multipliziert beide."
L["Divided By"] = "Geteilt durch"
L["Divides the left side by the right."] = "Teilt die linke Seite durch die rechte."
L["Remainder"] = "Rest"
L["What is left after dividing the left side by the right. It is not a percentage."] =
    "Was beim Teilen der linken Seite durch die rechte übrig bleibt. Es ist kein Prozentwert."
L["Larger Of"] = "Größeres von"
L["Gives the larger of the two. On its left the whole calculation counts, on its right only the next value."] =
    "Gibt das Größere von beiden. Links zählt die ganze Rechnung, rechts nur der nächste Wert."
L["Smaller Of"] = "Kleineres von"
L["Gives the smaller of the two. On its left the whole calculation counts, on its right only the next value."] =
    "Gibt das Kleinere von beiden. Links zählt die ganze Rechnung, rechts nur der nächste Wert."
L["Without Sign"] = "Ohne Vorzeichen"
L["Makes a number below 0 count as one above it."] = "Lässt eine Zahl unter 0 wie eine darüber zählen."
L["Target Swaps"] = "Zielwechsel"
L["Movement"] = "Bewegung"
L["Timing"] = "Zeitpunkt"
L["Channeled Spells"] = "Kanalisierte Zauber"
L["The operation decides what it can be."] = "Die Operation bestimmt, was hier stehen kann."
L["Enabled"] = "Aktiviert"
L["When off, this entry is never recommended."] = "Wenn aus, wird dieser Eintrag nie empfohlen."
L["What this entry recommends."] = "Was dieser Eintrag empfiehlt."
L["Action List to Run"] = "Auszuführende Aktionsliste"
L["The action list this entry runs."] = "Die Aktionsliste, die dieser Eintrag ausführt."
L["Test Conditions Immediately"] = "Bedingungen sofort prüfen"
L["The conditions must hold now, not only later in the forecast."] =
    "Die Bedingungen müssen jetzt gelten, nicht erst später in der Vorschau."
L["Additional Immediate Criteria"] = "Zusätzliche Sofortkriterien"
L["Tested first, and it must hold now. Only then are the conditions tested."] =
    "Wird zuerst geprüft und muss jetzt gelten. Erst dann werden die Bedingungen geprüft."
L["Variable Name"] = "Variablenname"
L["The name other entries read it by. Use lower case letters, digits and _."] =
    "Unter diesem Namen lesen andere Einträge sie. Nutze Kleinbuchstaben, Ziffern und _."
L["Operation"] = "Operation"
L["What happens to the variable. It decides what Value can be."] =
    "Was mit der Variable geschieht. Es bestimmt, was Wert sein kann."
L["Set Value"] = "Wert setzen"
L["Store the value."] = "Den Wert speichern."
L["Set Value If..."] = "Wert setzen, wenn ..."
L["Store the value when the conditions hold, else the other value."] =
    "Den Wert speichern, wenn die Bedingungen gelten, sonst den anderen Wert."
L["Reset to Default"] = "Auf Standard zurücksetzen"
L["Put the variable back to Value, or to Default when Value is empty."] =
    "Die Variable auf Wert zurücksetzen, oder auf Standard, wenn Wert leer ist."
L["Add Value"] = "Wert addieren"
L["Add the value."] = "Den Wert addieren."
L["Subtract Value"] = "Wert subtrahieren"
L["Take the value away."] = "Den Wert abziehen."
L["Multiply Value"] = "Wert multiplizieren"
L["Multiply by the value."] = "Mit dem Wert malnehmen."
L["Divide Value"] = "Wert dividieren"
L["Divide by the value."] = "Durch den Wert teilen."
L["Modulo of Value"] = "Wert modulo"
L["Keep the remainder after dividing by the value."] = "Den Rest beim Teilen durch den Wert behalten."
L["Raise Value to X Power"] = "Wert hoch X"
L["Raise to the power of the value."] = "Mit dem Wert potenzieren."
L["Minimum of Values"] = "Minimum der Werte"
L["Keep the smaller of the two."] = "Das Kleinere von beiden behalten."
L["Maximum of Values"] = "Maximum der Werte"
L["Keep the larger of the two."] = "Das Größere von beiden behalten."
L["Floor of Value"] = "Wert abrunden"
L["Round down. Uses no value."] = "Abrunden. Braucht keinen Wert."
L["Ceiling of Value"] = "Wert aufrunden"
L["Round up. Uses no value."] = "Aufrunden. Braucht keinen Wert."
L["The value to store or to calculate with."] = "Der Wert zum Speichern oder Rechnen."
L["Value when Conditions are Not Met"] = "Wert, wenn nicht erfüllt"
L["Used instead of Value when the conditions do not hold."] =
    "Gilt anstelle von Wert, wenn die Bedingungen nicht erfüllt sind."
L["Used when Value is empty."] = "Gilt, wenn Wert leer ist."
L["Pool for Next Entry"] = "Für nächsten Eintrag poolen"
L["Wait until you can afford the next entry, instead of moving on to cheaper ones."] =
    "Warten, bis du dir den nächsten Eintrag leisten kannst, statt zu günstigeren weiterzugehen."
L["Extra Pooling"] = "Zusätzliches Pooling"
L["Save up this much more than the next entry costs."] = "So viel mehr ansparen, als der nächste Eintrag kostet."
L["Wait Time"] = "Wartezeit"
L["How long to wait, in seconds."] = "Wie lange gewartet wird, in Sekunden."
L["Potion"] = "Trank"
L["The potion to use."] = "Der Trank, der genutzt wird."
L["Buff Name"] = "Buffname"
L["The buff to remove."] = "Der Buff, der entfernt wird."
L["Action Name"] = "Aktionsname"
L["The channel to stop."] = "Die Kanalisierung, die abgebrochen wird."
L["Window Name"] = "Fenstername"
L["The rotation window to open or close."] = "Das Rotationsfenster, das geöffnet oder geschlossen wird."
L["Conditions"] = "Bedingungen"
L["When this entry may be recommended. Empty means always."] =
    "Wann dieser Eintrag empfohlen werden darf. Leer heißt immer."
L["The entry you can use soonest is recommended. When two are ready together, the upper one is."] =
    "Empfohlen wird der Eintrag, den du am frühesten nutzen kannst. Sind zwei gleichzeitig bereit, gilt der obere."
L["Cycle Targets"] = "Ziele durchgehen"
L["Recommend a swap when your target has the ability's effect and another enemy does not."] =
    "Einen Zielwechsel empfehlen, wenn dein Ziel den Effekt der Fähigkeit hat und ein anderer Gegner nicht."
L["Max Cycle Targets"] = "Max. Ziele zum Durchgehen"
L["Stop swapping once this many enemies have the effect."] =
    "Nicht mehr wechseln, sobald so viele Gegner den Effekt haben."
L["Target Condition"] = "Zielbedingung"
L["Which enemy this entry is for. If your current target meets this, the entry is for it. If not, but another enemy does, Hekili suggests a target swap. Otherwise the entry is skipped.\n\nVery little can be detected on enemies you are not targeting: health in steps of 5%, an estimated time to die, level, whether it is a boss, and the debuffs you gave an enemy while it was your target. Hekili cannot show which enemy it means, and it does not leave out enemies under crowd control."] =
    "Für welchen Gegner dieser Eintrag gilt. Erfüllt dein aktuelles Ziel diese Bedingung, gilt der Eintrag für dieses Ziel. Wenn nicht, aber ein anderer Gegner sie erfüllt, schlägt Hekili einen Zielwechsel vor. Sonst wird der Eintrag übersprungen.\n\nBei Gegnern, die nicht dein Ziel sind, lässt sich nur sehr wenig erkennen: Gesundheit in Schritten von 5%, eine geschätzte Zeit bis zum Tod, die Stufe, ob es ein Boss ist, und die Debuffs, die du einem Gegner gegeben hast, während er dein Ziel war. Hekili kann nicht anzeigen, welchen Gegner es meint, und lässt Gegner unter Kontrolleffekten nicht aus."
L["Target swaps need Allow Target Swaps and enemy nameplates. Health and time to die are known for up to four other enemies, time to die only after 10 to 25 seconds. If this entry asks for one that is not known, it suggests no swap.\n\nHekili remembers your debuffs, it cannot see them on other enemies. It misses one from an area spell on an enemy you never targeted, and in dungeons it forgets an enemy whose nameplate disappears. It may then suggest a swap to an enemy that still has your debuff."] =
    "Zielwechsel brauchen „Zielwechsel erlauben“ und gegnerische Namensplaketten. Gesundheit und Zeit bis zum Tod sind für bis zu vier andere Gegner bekannt, die Zeit bis zum Tod erst nach 10 bis 25 Sekunden. Fragt dieser Eintrag nach einem Wert, der nicht bekannt ist, schlägt er keinen Wechsel vor.\n\nHekili merkt sich deine Debuffs, sehen kann es sie bei anderen Gegnern nicht. Es verpasst einen, der durch einen Flächenzauber auf einen Gegner kam, der nie dein Ziel war, und in Dungeons vergisst es einen Gegner, dessen Namensplakette verschwindet. Dann schlägt es vielleicht einen Wechsel zu einem Gegner vor, der deinen Debuff noch hat."
L["Other Target Only"] = "Nur anderes Ziel"
L["Recommend this only for another enemy, never for your current target."] =
    "Nur für einen anderen Gegner empfehlen, nie für dein aktuelles Ziel."
L["Cycle Aura"] = "Aura für Zielwechsel"
L["Swap to a target without this effect, instead of the ability's own."] =
    "Zu einem Ziel ohne diesen Effekt wechseln, statt ohne den der Fähigkeit selbst."
L["Check Movement"] = "Bewegung prüfen"
L["Recommend this only while your movement matches the setting below it."] =
    "Nur empfehlen, solange deine Bewegung zur Einstellung darunter passt."
L["Whether you must move or stand still for this entry."] =
    "Ob du dich für diesen Eintrag bewegen oder stillstehen musst."
L["Only while you move."] = "Nur solange du dich bewegst."
L["Stationary"] = "Stehend"
L["Only while you stand still."] = "Nur solange du stillstehst."
L["Use Off GCD"] = "Während des GCD nutzen"
L["Can be recommended while the global cooldown runs."] = "Kann während der globalen Abklingzeit empfohlen werden."
L["Use While Casting"] = "Beim Wirken nutzen"
L["Can be recommended while you cast."] = "Kann empfohlen werden, während du wirkst."
L["Only an instant ability can. One with a cast time still waits for your cast to end."] =
    "Das geht nur bei Spontanzaubern. Eine Fähigkeit mit Zauberzeit wartet weiter, bis du fertig gewirkt hast."
L["During Channel"] = "Während Kanalisierung"
L["Only while you channel, and only for an ability that can be used during a channel."] =
    "Nur solange du kanalisierst, und nur für eine Fähigkeit, die während einer Kanalisierung nutzbar ist."
L["Entry Cooldown"] = "Eintrags-Abklingzeit"
L["After you use the ability in combat, wait this long before this entry recommends it again."] =
    "Nach der Nutzung im Kampf so lange warten, bis dieser Eintrag die Fähigkeit wieder empfiehlt."
L["Sync With"] = "Abstimmen mit"
L["Wait until this ability is ready too."] = "Warten, bis auch diese Fähigkeit bereit ist."
L["Max Energy"] = "Max. Energie"
L["Wait until you have enough energy for the ability's full bonus."] =
    "Warten, bis du genug Energie für den vollen Bonus der Fähigkeit hast."
L["Focus Tier"] = "Fokusstufe"
L["Timeline"] = "Zeitleiste"
L["Lets the entry take the Now circle of the Timeline style early. 1 goes first; 0 is off."] =
    "Lässt den Eintrag früh in den Jetzt-Kreis des Zeitleistenstils. 1 kommt zuerst; 0 ist aus."
L["Chain Channel"] = "Kanal verketten"
L["Recommend it again once only its last tick is left, instead of after it ends."] =
    "Erneut empfehlen, sobald nur noch der letzte Tick übrig ist, statt erst nach dem Ende."
L["Early Chain Condition"] = "Bedingung für frühes Verketten"
L["While this holds, the channel may start again at any tick, not only the last."] =
    "Solange sie gilt, darf die Kanalisierung bei jedem Tick neu beginnen, nicht nur beim letzten."
L["Interrupt Channel"] = "Kanal unterbrechen"
L["Another entry may stop this channel at a tick."] =
    "Ein anderer Eintrag darf diese Kanalisierung bei einem Tick abbrechen."
L["Interrupt Condition"] = "Unterbrechungsbedingung"
L["Another entry may stop this channel at a tick, or when the global cooldown ends, while this holds."] =
    "Ein anderer Eintrag darf diese Kanalisierung bei einem Tick oder am Ende der globalen Abklingzeit abbrechen, solange dies gilt."
L["Interrupt at Once"] = "Sofort unterbrechen"
L["Stop the channel as soon as the condition holds, without waiting for a tick."] =
    "Die Kanalisierung abbrechen, sobald die Bedingung gilt, ohne auf einen Tick zu warten."
L["Any Entry Interrupts"] = "Jeder Eintrag unterbricht"
L["Any entry above it in the whole priority may stop this channel at once. No effect beside Interrupt Condition, or while Interrupt Channel holds."] =
    "Jeder Eintrag darüber in der ganzen Priorität darf diese Kanalisierung sofort abbrechen. Ohne Wirkung neben Unterbrechungsbedingung oder solange Kanal unterbrechen gilt."
L["Label"] = "Etikett"
L["Text on the recommendation, while its condition holds."] =
    "Text auf der Empfehlung, solange die Bedingung dazu gilt."
L["Label Condition"] = "Etikettbedingung"
L["The label shows only while this is true. Empty means always."] =
    "Der Text erscheint nur, solange dies wahr ist. Leer heißt immer."
L["Icon"] = "Symbol"
L["Shown instead of the ability's own icon, while its condition holds: a texture file ID or a path."] =
    "Erscheint anstelle des eigenen Symbols der Fähigkeit, solange die Bedingung dazu gilt: eine Texturdatei-ID oder ein Pfad."
L["Spell, spell:ID, item:ID or file ID"] = "Zauber, spell:ID, item:ID oder Datei-ID"
L["Icon Condition"] = "Symbolbedingung"
L["The icon shows only while this is true. Empty means always."] =
    "Das Symbol erscheint nur, solange dies wahr ist. Leer heißt immer."
L["Caption"] = "Beschriftung"
L["A short text on the icon, up to 20 characters."] = "Ein kurzer Text auf dem Symbol, bis zu 20 Zeichen."
L["Description"] = "Beschreibung"
L["Shown when you pause and point at the icon."] = "Erscheint, wenn du pausierst und auf das Symbol zeigst."
L["Use Ability"] = "Fähigkeit nutzen"
L["Recommends an ability or an item when its conditions hold."] =
    "Empfiehlt eine Fähigkeit oder einen Gegenstand, wenn die Bedingungen gelten."
L["Call Action List"] = "Aktionsliste aufrufen"
L["Goes through another action list, then goes on here, unless something in it can be used at once."] =
    "Geht eine andere Aktionsliste durch und macht dann hier weiter, außer etwas darin ist sofort nutzbar."
L["Run Action List"] = "Aktionsliste ausführen"
L["Goes through another action list and does not come back. The entries below are skipped."] =
    "Geht eine andere Aktionsliste durch und kommt nicht zurück. Die Einträge darunter werden übersprungen."
L["Set Variable"] = "Variable setzen"
L["Works out a value that other entries can use in their conditions."] =
    "Berechnet einen Wert, den andere Einträge in ihren Bedingungen nutzen können."
L["Pool Resource"] = "Ressource poolen"
L["Holds back the entries below it to save up a resource, while its conditions hold."] =
    "Hält die Einträge darunter zurück, um eine Ressource anzusparen, solange die Bedingungen gelten."
L["Wait"] = "Warten"
L["Recommends nothing for a moment, then goes on."] = "Empfiehlt einen Moment lang nichts und macht dann weiter."
L["Use Potion"] = "Trank nutzen"
L["Recommends the potion you choose."] = "Empfiehlt den Trank, den du wählst."
L["Cancel Buff"] = "Buff abbrechen"
L["Recommends that you remove one of your buffs."] = "Empfiehlt, einen deiner Buffs zu entfernen."
L["Cancel Action"] = "Aktion abbrechen"
L["Lets the entries below stop the channel you name."] =
    "Die Einträge darunter dürfen die genannte Kanalisierung abbrechen."
L["Open Window"] = "Fenster öffnen"
L["Opens a rotation window, so that entries can test whether it is open."] =
    "Öffnet ein Rotationsfenster, damit Einträge prüfen können, ob es offen ist."
L["Close Window"] = "Fenster schließen"
L["Closes a rotation window before its time is up."] = "Schließt ein Rotationsfenster, bevor seine Zeit um ist."
L["Other"] = "Anderes"
L["A line such as a sequence. Only its conditions can be changed here. Change the rest in the text of the priority."] =
    "Eine Zeile wie zum Beispiel eine Sequenz. Hier lassen sich nur ihre Bedingungen ändern. Den Rest änderst du im Text der Priorität."
L["Yes/No"] = "Ja/Nein"
L["Number"] = "Zahl"
L["Whole Number"] = "Ganze Zahl"
L["Seconds"] = "Sekunden"
L["Text"] = "Text"
L["In seconds."] = "In Sekunden."
L["Counts targets."] = "Zählt Ziele."
L["In points of the resource."] = "In Punkten der Ressource."
L["All of these are true:"] = "Alle davon sind wahr:"
L["Any of these is true:"] = "Mindestens eines davon ist wahr:"
L["None of these is true:"] = "Keines davon ist wahr:"
L["Not all of these are true:"] = "Nicht alle davon sind wahr:"
L["(automatic group)"] = "(automatische Gruppe)"
L["Always"] = "Immer"
L["Must be a number."] = "Muss eine Zahl sein."
L["Must be a whole number."] = "Muss eine ganze Zahl sein."
L["Must be a number of %s or more."] = "Muss eine Zahl ab %s sein."
L["Must be a number over %s."] = "Muss eine Zahl über %s sein."
L["Must be a number of %s or less."] = "Muss eine Zahl bis %s sein."
L["Must be a number from %s to %s."] = "Muss eine Zahl von %s bis %s sein."
L["Must be a whole number of %s or more."] = "Muss eine ganze Zahl ab %s sein."
L["Must be a whole number over %s."] = "Muss eine ganze Zahl über %s sein."
L["Must be a whole number of %s or less."] = "Muss eine ganze Zahl bis %s sein."
L["Must be a whole number from %s to %s."] = "Muss eine ganze Zahl von %s bis %s sein."
L["Now %s: must be a whole number to have an effect."] = "Jetzt %s: wirkt nur mit einer ganzen Zahl."
L["Now %s: must be %s or more to have an effect."] = "Jetzt %s: wirkt nur ab %s."
L["Now %s: must be over %s to have an effect."] = "Jetzt %s: wirkt nur über %s."
L["Now %s: must be %s or less to have an effect."] = "Jetzt %s: wirkt nur bis %s."
L["Now %s: must be from %s to %s to have an effect."] = "Jetzt %s: wirkt nur von %s bis %s."
L["A check is missing before %s."] = "Vor %s fehlt eine Prüfung."
L["A check is missing at the end."] = "Am Ende fehlt eine Prüfung."
L["A number is missing."] = "Es fehlt eine Zahl."
L["A number is missing after %s."] = "Nach %s fehlt eine Zahl."
L["A number is missing before %s."] = "Vor %s fehlt eine Zahl."
L["Something is missing before %s. Join two checks with & or |."] =
    "Vor %s fehlt etwas. Verbinde zwei Prüfungen mit & oder |."
L["This bracket is never closed. Add ) where it ends."] = "Diese Klammer wird nie geschlossen. Setze ) an ihr Ende."
L["This bracket closes nothing. Remove it, or add ( before it."] =
    "Diese Klammer schließt nichts. Entferne sie oder setze ( davor."
L["Hekili cannot read %s here. Put the part it belongs to in brackets."] =
    "Hekili kann %s hier nicht lesen. Setze den zugehörigen Teil in Klammern."
L["Hekili cannot read this 'not'. Write ! and put the check in brackets."] =
    "Hekili kann dieses 'not' nicht lesen. Schreibe ! und setze die Prüfung in Klammern."
L["Hekili cannot read %s. Remove it."] = "Hekili kann %s nicht lesen. Entferne es."
L["Unknown name here: %s. Check its spelling."] = "Unbekannter Name: %s. Prüfe die Schreibweise."
L["The Not belongs to the bracket alone here. Put the whole check in brackets."] =
    "Das Nicht gilt hier nur für die Klammer. Setze die ganze Prüfung in Klammern."
L["The Not belongs to the name alone here. Put the whole check in brackets."] =
    "Das Nicht gilt hier nur für den Namen. Setze die ganze Prüfung in Klammern."
L["== never compares two numbers. Use = instead."] = "== vergleicht nie zwei Zahlen. Nimm stattdessen =."
L["A yes/no never equals a number. Use the name alone, or ! before it."] =
    "Ein Ja/Nein ist nie gleich einer Zahl. Nimm nur den Namen, oder ! davor."
L["This calculation is always true here, also when it is 0. Compare it with a number."] =
    "Diese Rechnung ist hier immer wahr, auch wenn sie 0 ist. Vergleiche sie mit einer Zahl."
L["^ beside other operators is not read as it looks. Put each side in brackets."] =
    "^ neben anderen Operatoren wird anders gelesen, als es aussieht. Setze jede Seite in Klammern."
L["%s is not allowed here."] = "%s ist hier nicht erlaubt."
L["A bracket is never closed in this entry. Add ) where it ends."] =
    "In diesem Eintrag wird eine Klammer nie geschlossen. Setze ) an ihr Ende."
L["Focus Tier must be a whole number of 0 or more, not %s."] = "Fokusstufe muss eine ganze Zahl ab 0 sein, nicht %s."
L["There is no action list %s."] = "Es gibt keine Aktionsliste %s."
L["No entry runs the action list %s."] = "Kein Eintrag führt die Aktionsliste %s aus."
L["Import switches this entry off. Take these out of its text: %s."] =
    "Der Import schaltet diesen Eintrag ab. Nimm das aus seinem Text heraus: %s."
L["A rotation window takes no conditions. With them it stops working when you press Accept."] =
    "Ein Rotationsfenster kann keine Bedingungen haben. Mit ihnen funktioniert es nicht mehr, sobald du auf Annehmen klickst."
L["Import switches this entry off: no entry sets up the rotation window %s."] =
    "Der Import schaltet diesen Eintrag ab: Kein Eintrag richtet das Rotationsfenster %s ein."
L["Caption text should be 20 characters or less."] = "Beschriftungen sollten höchstens 20 Zeichen lang sein."
L["Choose something for %s."] = "Wähle etwas aus für: %s."
L["This is no entry. Begin it with actions+=/ or actions.list+=/ and an ability."] =
    "Das ist kein Eintrag. Beginne mit actions+=/ oder actions.list+=/ und einer Fähigkeit."
L["Hekili does not know this and skips it."] = "Hekili kennt das nicht und überspringt es."
L["An ability is missing after the =."] = "Nach dem = fehlt eine Fähigkeit."
L["Too short"] = "Zu kurz"
L["Letters, digits and _ only"] = "Nur Buchstaben, Ziffern und _"
L["Name already used"] = "Name bereits vergeben"
L["Only one entry can set up the rotation window %s."] = "Nur ein Eintrag kann das Rotationsfenster %s einrichten."
L["No icon found. The ability's own icon is shown."] =
    "Kein Symbol gefunden. Das eigene Symbol der Fähigkeit wird angezeigt."
L["Hekili cannot read this Target Condition. The entry uses only its Conditions. If it has none, it is skipped."] =
    "Hekili kann diese Zielbedingung nicht lesen. Der Eintrag nutzt nur seine Bedingungen. Hat er keine, wird er übersprungen."
L["This Target Condition has no effect: Hekili cannot compare enemies."] =
    "Diese Zielbedingung hat keine Wirkung: Hekili kann Gegner nicht vergleichen."
L["This entry never suggests a target swap: Hekili cannot check %s for another enemy."] =
    "Dieser Eintrag schlägt nie einen Zielwechsel vor: Hekili kann %s bei einem anderen Gegner nicht prüfen."
L["This entry never suggests a target swap: its ability is not aimed at one enemy, or Hekili cannot check whether it works on another enemy."] =
    "Dieser Eintrag schlägt nie einen Zielwechsel vor: Seine Fähigkeit zielt nicht auf einen einzelnen Gegner, oder Hekili kann nicht prüfen, ob sie bei einem anderen Gegner wirkt."
L["Hekili knows another enemy's health only in steps of 5%. Use a multiple of 5."] =
    "Hekili kennt die Gesundheit eines anderen Gegners nur in Schritten von 5%. Nimm ein Vielfaches von 5."
L["%s sec"] = "%s Sek."
L["The value of %s"] = "Der Wert von %s"
L["A yes/no condition."] = "Eine Ja/Nein-Bedingung."
L["A number or a yes/no."] = "Eine Zahl oder ein Ja/Nein."
L["Category"] = "Kategorie"
L["Property"] = "Eigenschaft"
L["Keyword"] = "Schlüsselwort"
L["Operator"] = "Operator"
L["Option"] = "Option"
L["Entry Type"] = "Eintragsart"

-- Hekili/Engine/Sim/Targets.lua
L["Enemy nameplates are off, so in this instance Hekili Forever counts only your target. Turn on Show Enemy Nameplates and Show All Nameplates."] =
    "Gegnerische Namensplaketten sind aus, daher zählt Hekili Forever in dieser Instanz nur dein Ziel. Aktiviere „Gegnerische Namensplaketten anzeigen“ und „Alle Namensplaketten anzeigen“."

-- Hekili/Options/ChatCommands.lua
L["Invalid command. Type '/hekili help' to see the available commands."] =
    "Ungültiger Befehl. Gib '/hekili help' ein, um die verfügbaren Befehle zu sehen."
L["Target Swap minimum time to die set to %d |4second:seconds;."] =
    "Mindestzeit bis zum Tod für den Zielwechsel auf %d |4Sekunde:Sekunden; gesetzt."
L["|cFF00FF00ON|r"] = "|cFF00FF00AN|r"
L["|cFFFF0000OFF|r"] = "|cFFFF0000AUS|r"
L["Target Swap toggle set to %s."] = "Zielwechsel auf %s gesetzt."
L["Invalid input for 'cycle'. Use 'on', 'off', leave blank to toggle, or provide a whole number from 0 to 20 to set the minimum time to die."] =
    "Ungültige Eingabe für 'cycle'. Nutze 'on' oder 'off', lass es leer zum Umschalten, oder gib eine ganze Zahl von 0 bis 20 als Mindestzeit bis zum Tod an."
L["Invalid spec setting specified."] = "Ungültige Spezialisierungseinstellung angegeben."
L["Invalid explicit state; use 'on' or 'off'."] = "Ungültiger Zustand; nutze 'on' oder 'off'."
L["PAUSED."] = "PAUSIERT."
L["UNPAUSED."] = "FORTGESETZT."
L["|cFFFFD100%s_%s|r is now %s."] = "|cFFFFD100%s_%s|r ist jetzt %s."
L["Invalid sub-toggle specified."] = "Ungültiger Unterschalter angegeben."
L["|cFFFFD100%s|r is now %s."] = "|cFFFFD100%s|r ist jetzt %s."
L["Invalid toggle or setting specified."] = "Ungültiger Schalter oder ungültige Einstellung angegeben."
L["Your pack has been reset to default"] = "Dein Paket wurde auf den Standard zurückgesetzt"
L["Your UI displays have been restored to default positions and visibility."] =
    "Deine Anzeigen wurden auf Standardposition und -sichtbarkeit zurückgesetzt."
L["All standard toggles have been fixed (enabled), except 'mode' (unchanged)."] =
    "Alle Standardschalter wurden repariert (aktiviert), außer 'mode' (unverändert)."
L["Interrupt display has been restored, set to separate mode, and interrupt tuning values reset."] =
    "Die Unterbrechungsanzeige wurde wiederhergestellt, auf getrennten Modus gesetzt und ihre Feineinstellungen zurückgesetzt."
L["%s matches several settings: %s."] = "%s passt auf mehrere Einstellungen: %s."
L["%s was not saved: your specialization has no priority selected."] =
    "%s wurde nicht gespeichert: Für deine Spezialisierung ist keine Priorität ausgewählt."
L["%s set to %s."] = "%s auf %s gesetzt."
L["%s set to |cFF00FF00ON|r."] = "%s auf |cFF00FF00AN|r gesetzt."
L["%s set to |cFFFF0000OFF|r."] = "%s auf |cFFFF0000AUS|r gesetzt."
L["Invalid input. Use 'on', 'off', or leave blank to toggle for toggle settings."] =
    "Ungültige Eingabe. Nutze 'on', 'off' oder lass es leer, um Schalter umzuschalten."
L["%s set to |cFF00B4FF%.2f|r."] = "%s auf |cFF00B4FF%.2f|r gesetzt."
L["Invalid value for %s. Must be between %.2f and %.2f."] =
    "Ungültiger Wert für %s. Er muss zwischen %.2f und %.2f liegen."
L["%s set to |cFF00B4FF%s|r."] = "%s auf |cFF00B4FF%s|r gesetzt."
L["Invalid value for %s. Use one of: %s."] = "Ungültiger Wert für %s. Nutze einen von: %s."
L["Your specialization has no presets."] = "Deine Spezialisierung hat keine Voreinstellungen."
L["No preset named '%s'. Presets: %s."] = "Keine Voreinstellung namens '%s'. Voreinstellungen: %s."
L["Preset %s cannot be applied yet."] = "Die Voreinstellung %s kann noch nicht angewendet werden."
L["Preset set to |cFFFFD100%s|r; unsaved changes discarded."] =
    "Voreinstellung auf |cFFFFD100%s|r gesetzt; ungespeicherte Änderungen verworfen."
L["Preset set to |cFFFFD100%s|r."] = "Voreinstellung auf |cFFFFD100%s|r gesetzt."
L["Use |cFFFFD100/hekili set|r to adjust toggles, display modes, and specialization settings via chat commands or macros.\n\n"] =
    "Mit |cFFFFD100/hekili set|r stellst du Schalter, Anzeigemodi und Spezialisierungseinstellungen per Chatbefehl oder Makro ein.\n\n"
L["Toggle Options:\n - |cFFFFD100cooldowns|r, |cFFFFD100potions|r, |cFFFFD100interrupts|r, |cFFFFD100movement|r, etc.\n - Example commands:\n   - Enable Cooldowns: |cFFFFD100/hek set cooldowns on|r\n   - Disable Interrupts: |cFFFFD100/hek set interrupts off|r\n   - Toggle Defensives: |cFFFFD100/hek set defensives|r\n\n"] =
    "Schalter:\n - |cFFFFD100cooldowns|r, |cFFFFD100potions|r, |cFFFFD100interrupts|r, |cFFFFD100movement|r usw.\n - Beispielbefehle:\n   - Abklingzeiten aktivieren: |cFFFFD100/hek set cooldowns on|r\n   - Unterbrechungen deaktivieren: |cFFFFD100/hek set interrupts off|r\n   - Defensive umschalten: |cFFFFD100/hek set defensives|r\n\n"
L["Display Mode Control (currently |cFFFFD100%s|r):\n"] = "Anzeigemodus (aktuell |cFFFFD100%s|r):\n"
L["unknown"] = "unbekannt"
L[" - Toggle Mode: |cFFFFD100/hek set mode|r\n - Set specific mode:\n   - |cFFFFD100/hek set mode automatic|r\n   - |cFFFFD100/hek set mode single|r\n   - |cFFFFD100/hek set mode aoe|r\n   - |cFFFFD100/hek set mode dual|r\n   - |cFFFFD100/hek set mode reactive|r\n\n"] =
    " - Modus umschalten: |cFFFFD100/hek set mode|r\n - Bestimmten Modus setzen:\n   - |cFFFFD100/hek set mode automatic|r\n   - |cFFFFD100/hek set mode single|r\n   - |cFFFFD100/hek set mode aoe|r\n   - |cFFFFD100/hek set mode dual|r\n   - |cFFFFD100/hek set mode reactive|r\n\n"
L["Target Swap Setting:\n - Toggle Target Swap: |cFFFFD100/hek set cycle|r\n - Set minimum time to die for target swaps: |cFFFFD100/hek set cycle #|r (0-20)\n - Enable: |cFFFFD100/hek set cycle on|r\n - Disable: |cFFFFD100/hek set cycle off|r\n\n"] =
    "Zielwechsel:\n - Zielwechsel umschalten: |cFFFFD100/hek set cycle|r\n - Mindestzeit bis zum Tod für Zielwechsel: |cFFFFD100/hek set cycle #|r (0-20)\n - Aktivieren: |cFFFFD100/hek set cycle on|r\n - Deaktivieren: |cFFFFD100/hek set cycle off|r\n\n"
L["Specialization Settings for %s:\n"] = "Spezialisierungseinstellungen für %s:\n"
L["your specialization"] = "deine Spezialisierung"
L["|cFF00FF00ON"] = "|cFF00FF00AN"
L["|cFFFF0000OFF"] = "|cFFFF0000AUS"
L[" - |cFFFFD100%s|r = |cFF00FF00%.2f|r, min: %.2f, max: %.2f\n"] =
    " - |cFFFFD100%s|r = |cFF00FF00%.2f|r, min.: %.2f, max.: %.2f\n"
L["N/A"] = "k. A."
L[" - |cFFFFD100%s|r = |cFF00B4FF%s|r, one of: %s\n"] = " - |cFFFFD100%s|r = |cFF00B4FF%s|r, einer von: %s\n"
L["\nExample commands for toggling specialization settings:\n - Toggle On/Off: |cFFFFD100/hek set spec %s|r\n - Enable: |cFFFFD100/hek set spec %s on|r\n - Disable: |cFFFFD100/hek set spec %s off|r\n"] =
    "\nBeispielbefehle für Spezialisierungseinstellungen:\n - An/Aus umschalten: |cFFFFD100/hek set spec %s|r\n - Aktivieren: |cFFFFD100/hek set spec %s on|r\n - Deaktivieren: |cFFFFD100/hek set spec %s off|r\n"
L["\nExample command for setting numeric values:\n - Set to a value within range: |cFFFFD100/hek set spec %s #|r ( %d-%d)\n"] =
    "\nBeispielbefehl für Zahlenwerte:\n - Wert im Bereich setzen: |cFFFFD100/hek set spec %s #|r ( %d-%d)\n"
L["\nExample command for setting numeric values:\n - Set to a value within range: |cFFFFD100/hek set spec %s #|r ( %.1f-%.1f)\n"] =
    "\nBeispielbefehl für Zahlenwerte:\n - Wert im Bereich setzen: |cFFFFD100/hek set spec %s #|r ( %.1f-%.1f)\n"
L["Other available commands:\n - |cFFFFD100/hekili priority|r - View or change priority settings\n - |cFFFFD100/hekili profile|r - View or change profiles\n - |cFFFFD100/hekili move|r - Unlock or lock the UI for positioning\n - |cFFFFD100/hekili enable|r or |cFFFFD100/hekili disable|r - Enable or disable the addon\n"] =
    "Weitere Befehle:\n - |cFFFFD100/hekili priority|r - Prioritätseinstellungen ansehen oder ändern\n - |cFFFFD100/hekili profile|r - Profile ansehen oder wechseln\n - |cFFFFD100/hekili move|r - UI zum Verschieben entsperren oder sperren\n - |cFFFFD100/hekili enable|r oder |cFFFFD100/hekili disable|r - Addon aktivieren oder deaktivieren\n"
L["Presets: |cFFFFD100/hek set preset name|r applies one of your specialization's presets (unsaved changes are discarded)."] =
    "Voreinstellungen: |cFFFFD100/hek set preset Name|r wendet eine Voreinstellung deiner Spezialisierung an (ungespeicherte Änderungen werden verworfen)."
L["Addon will now gather specialization information. Select all talents and use all abilities for best results."] =
    "Das Addon sammelt jetzt Informationen zur Spezialisierung. Wähle alle Talente und nutze alle Fähigkeiten für das beste Ergebnis."
L["Use |cFFFFD100/hekili profile name|r to swap profiles. Valid profile names are:"] =
    "Mit |cFFFFD100/hekili profile Name|r wechselst du das Profil. Gültige Profilnamen:"
L["|cFF00FF00(current)|r"] = "|cFF00FF00(aktuell)|r"
L["Invalid profile name. Please choose a valid profile."] = "Ungültiger Profilname. Wähle ein gültiges Profil."
L["Set profile to |cFF00FF00%s|r."] = "Profil auf |cFF00FF00%s|r gesetzt."
L["Addon enabled."] = "Addon aktiviert."
L["Addon disabled."] = "Addon deaktiviert."
L["Cannot unlock UI elements in combat."] = "Im Kampf lassen sich die UI-Elemente nicht entsperren."
L["UI locked."] = "UI gesperrt."
L["UI unlocked for movement."] = "UI zum Verschieben entsperrt."
L["Default displays and action lists restored."] = "Standardanzeigen und Aktionslisten wiederhergestellt."
L["Switched to the built-in default priority for your specialization: %s%s|r."] =
    "Zur eingebauten Standardpriorität deiner Spezialisierung gewechselt: %s%s|r."
L["No built-in default priority available for this specialization."] =
    "Für diese Spezialisierung gibt es keine eingebaute Standardpriorität."
L["Use |cFFFFD100/hekili priority name|r to change your current specialization's priority via command-line or macro."] =
    "Mit |cFFFFD100/hekili priority Name|r änderst du die Priorität deiner aktuellen Spezialisierung per Befehl oder Makro."
L["\n\n|cFFFF0000You must have multiple priorities for your specialization to use this feature.|r"] =
    "\n\n|cFFFF0000Für diese Funktion braucht deine Spezialisierung mehrere Prioritäten.|r"
L["\nValid priority |cFFFFD100name|rs are:"] = "\nGültige Prioritäts|cFFFFD100namen|r sind:"
L["%s\n\nTo create a new priority, see |cFFFFD100/hekili|r > |cFFFFD100Priorities|r."] =
    "%s\n\nEine neue Priorität legst du unter |cFFFFD100/hekili|r > |cFFFFD100Prioritäten|r an."
L["Priority set to %s%s|r."] = "Priorität auf %s%s|r gesetzt."
L["No match found for priority '%s'.\nValid options are:"] = "Keine Priorität passt zu „%s“.\nGültige Optionen:"
L["No specializations: your class has no Hekili Forever pack."] =
    "Keine Spezialisierungen: Deine Klasse hat kein Paket für Hekili Forever."
L["Specialization set to |cFFFFD100%s|r."] = "Spezialisierung auf |cFFFFD100%s|r gesetzt."
L["No single specialization matches '%s'."] = "Keine einzelne Spezialisierung passt zu „%s“."
L["Use |cFFFFD100/hekili spec name|r to choose your specialization. They are:"] =
    "Mit |cFFFFD100/hekili spec Name|r wählst du deine Spezialisierung. Zur Auswahl:"
L[" |cFF00FF00(current)|r"] = " |cFF00FF00(aktuell)|r"
L[" (no priorities on Forever)"] = " (keine Prioritäten auf Forever)"

-- Hekili/Options/StyleOptions.lua
L["Primary"] = "Primär"
L["Queued"] = "Warteschlange"
L["Now"] = "Jetzt"
L["Next"] = "Nächstes"
L["Lane"] = "Spur"
L["primary"] = "Primär"
L["queued"] = "Warteschlange"
L["now"] = "Jetzt"
L["next"] = "Nächstes"
L["lane"] = "Spur"
L["AOE"] = "AoE"
L["Class |A:WhiteCircle-RaidBlips:16:16:0:0:%d:%d:%d|a #%s"] =
    "Klasse |A:WhiteCircle-RaidBlips:16:16:0:0:%d:%d:%d|a #%s"
L["%s Icon"] = "Symbol (%s)"
L["Width"] = "Breite"
L["Specify the width of the %s icon for each display."] = "Lege die Breite des Symbols „%s“ für jede Anzeige fest."
L["Specify the width of the %s icon for your %s Display."] =
    "Lege die Breite des Symbols „%s“ für deine Anzeige „%s“ fest."
L["Height"] = "Höhe"
L["Specify the height of the %s icon for each display."] = "Lege die Höhe des Symbols „%s“ für jede Anzeige fest."
L["Specify the height of the %s icon for your %s Display."] =
    "Lege die Höhe des Symbols „%s“ für deine Anzeige „%s“ fest."
L["Icon Zoom"] = "Symbolzoom"
L["Select the zoom percentage for the icon textures in this display. (Roughly 30% will trim off the default Blizzard borders.)"] =
    "Wähle den Zoom in Prozent für die Symboltexturen dieser Anzeige. (Mit etwa 30% verschwinden die Standardränder von Blizzard.)"
L["Position"] = "Position"
L["Anchor Point"] = "Ankerpunkt"
L["X Offset"] = "X-Versatz"
L["Y Offset"] = "Y-Versatz"
L["Font and Style"] = "Schrift und Stil"
L["Use Lowercase"] = "Kleinbuchstaben"
L["Enabled for Queued Icons"] = "Für Warteschlange aktiviert"
L["Use Different Settings for Queue"] = "Eigene Einstellungen für Warteschlange"
L["%s Font and Style"] = "Schrift und Stil (%s)"
L["Use Lowercase in Queue"] = "Kleinbuchstaben in Warteschlange"
L["Keybinds"] = "Tastenbelegung"
L["Options for keybinding text on displayed icons."] =
    "Optionen für den Text der Tastenbelegung auf den angezeigten Symbolen."
L["Size"] = "Größe"
L["The size of the controller button pictures, in pixels."] = "Die Größe der Controllertasten-Bilder in Pixeln."
L["Use %s Buttons"] = "%s-Tasten nutzen"
L["%s Button Zoom"] = "%s-Tastenzoom"
L["The %s button textures generally have a significant amount of blank padding around them. Zooming in removes some of this padding to help the buttons fit on the icon.  The default is |cFFFFD1000.6|r."] =
    "Die %s-Tastentexturen haben meist viel leeren Rand. Durch Zoomen fällt ein Teil davon weg, damit die Tasten auf das Symbol passen. Standard ist |cFFFFD1000,6|r."
L["Gamepad"] = "Gamepad"
L["Options for the controller button pictures shown for the game's gamepad action bars."] =
    "Optionen für die Controllertasten-Bilder auf den Gamepad-Aktionsleisten des Spiels."
L["Border"] = "Rand"
L["Enable/disable or set the color for icon borders.\n\nYou may want to disable this if you use Masque or other tools to skin your Hekili icons."] =
    "Aktiviere oder deaktiviere die Symbolränder oder lege ihre Farbe fest.\n\nWenn du Masque oder andere Werkzeuge nutzt, um deine Hekili-Symbole zu gestalten, deaktivierst du das am besten."
L["If enabled, each icon in this display will have a thin border."] =
    "Wenn aktiviert, bekommt jedes Symbol dieser Anzeige einen dünnen Rand."
L["Border Thickness"] = "Randstärke"
L["Determines the thickness (width) of the border.  Default is 1."] =
    "Legt die Stärke (Breite) des Rands fest. Standard ist 1."
L["Coloring Mode"] = "Färbung"
L["Specify whether to use Class or Custom color borders.\n\nClass-colored borders will automatically change to match the class you are playing."] =
    "Wähle Klassenfarbe oder eigene Farbe für die Ränder.\n\nRänder in Klassenfarbe passen sich automatisch an die Klasse an, die du spielst."
L["Specify a Custom Color"] = "Eigene Farbe festlegen"
L["Custom Color"] = "Eigene Farbe"
L["When borders are enabled and the Coloring Mode is set to |cFFFFD100Custom Color|r, the border will use this color."] =
    "Wenn Ränder aktiviert sind und die Färbung auf |cFFFFD100Eigene Farbe|r steht, nutzt der Rand diese Farbe."
L["Range"] = "Reichweite"
L["Preferences for range-check warnings, if desired."] = "Einstellungen für Reichweitenwarnungen, falls gewünscht."
L["If enabled, the addon will provide a red warning highlight when you are not in range of your enemy."] =
    "Wenn aktiviert, zeigt das Addon eine rote Warnmarkierung, wenn dein Gegner außer Reichweite ist."
L["Range Checking"] = "Reichweitenprüfung"
L["Select the kind of range checking and range coloring to be used by this display.\n\n|cFFFFD100Ability|r - Each ability is highlighted in red if that ability is out of range.\n\n|cFFFFD100Melee|r - All abilities are highlighted in red if you are out of melee range.\n\n|cFFFFD100Exclude|r - If an ability is not in-range, it will not be recommended."] =
    "Wähle, wie diese Anzeige die Reichweite prüft und einfärbt.\n\n|cFFFFD100Pro Fähigkeit|r - Jede Fähigkeit wird rot markiert, wenn sie außer Reichweite ist.\n\n|cFFFFD100Nahkampf|r - Alle Fähigkeiten werden rot markiert, wenn du außer Nahkampfreichweite bist.\n\n|cFFFFD100Ausschließen|r - Eine Fähigkeit außer Reichweite wird nicht empfohlen."
L["Per Ability"] = "Pro Fähigkeit"
L["Melee Range"] = "Nahkampfreichweite"
L["Exclude Out-of-Range"] = "Außer Reichweite ausschließen"
L["Enable Overlay Glow"] = "Overlay-Leuchten aktivieren"
L["If enabled, when the ability for the first icon has an active glow (or overlay), it will also glow in this display."] =
    "Wenn aktiviert und die Fähigkeit des ersten Symbols leuchtet (oder ein Overlay hat), leuchtet sie auch in dieser Anzeige."
L["Glow Style"] = "Leuchtstil"
L["Select the glow style for your display."] = "Wähle den Leuchtstil für deine Anzeige."
L["Default Button Glow"] = "Standard-Tastenleuchten"
L["AutoCast Shine"] = "AutoCast-Glanz"
L["Pixel Glow"] = "Pixel-Leuchten"
L["Select the coloring mode for this glow effect.\n\nClass-colored borders will automatically change to match the class you are playing."] =
    "Wähle die Färbung für diesen Leuchteffekt.\n\nRänder in Klassenfarbe passen sich automatisch an die Klasse an, die du spielst."
L["Use Default Color"] = "Standardfarbe nutzen"
L["Glow Color"] = "Leuchtfarbe"
L["Select the custom glow color for your display."] = "Wähle die eigene Leuchtfarbe für deine Anzeige."
L["Enable Action Highlight"] = "Aktionsmarkierung aktivieren"
L["If enabled, the addon will apply the default highlight when the first recommended item/ability is currently queued."] =
    "Wenn aktiviert, setzt das Addon die Standardmarkierung, sobald der erste empfohlene Gegenstand bzw. die erste empfohlene Fähigkeit eingereiht ist."
L["If enabled, abilities that have active glows (or overlays) will also glow in your queue.\n\nThis may not be ideal, the glow may no longer be correct by that point in the future."] =
    "Wenn aktiviert, leuchten Fähigkeiten mit aktivem Leuchten (oder Overlay) auch in deiner Warteschlange.\n\nDas ist nicht immer ideal: Zu diesem späteren Zeitpunkt stimmt das Leuchten eventuell nicht mehr."
L["Glows"] = "Leuchten"
L["Preferences for Blizzard action button glows."] = "Einstellungen für das Leuchten der Blizzard-Aktionstasten."
L["If enabled, when the first ability shown has a descriptive caption, the caption will be shown."] =
    "Wenn aktiviert und die erste angezeigte Fähigkeit eine Beschriftung hat, wird die Beschriftung angezeigt."
L["If enabled, descriptive captions will be shown for queued abilities, if appropriate."] =
    "Wenn aktiviert, werden Beschriftungen auch für eingereihte Fähigkeiten angezeigt, falls passend."
L["%s Position"] = "Position (%s)"
L["Top"] = "Oben"
L["Bottom"] = "Unten"
L["Alignment"] = "Ausrichtung"
L["Left"] = "Links"
L["Right"] = "Rechts"
L["Center"] = "Mitte"
L["Captions"] = "Beschriftungen"
L["Captions are brief descriptions sometimes (rarely) used in action lists to describe why the action is shown."] =
    "Beschriftungen sind kurze Erklärungen, die Aktionslisten manchmal (selten) nutzen, um zu zeigen, warum die Aktion angezeigt wird."
L["Targets"] = "Ziele"
L["A target count indicator can be shown on the display's first recommendation."] =
    "Auf der ersten Empfehlung der Anzeige kann ein Zielzähler erscheinen."
L["If enabled, the addon will show the number of active (or virtual) targets for this display."] =
    "Wenn aktiviert, zeigt das Addon die Anzahl aktiver (oder virtueller) Ziele für diese Anzeige."
L["Anchor To"] = "Verankern an"
L["Delays"] = "Verzögerungen"
L["When an ability is recommended some time in the future, a colored indicator or countdown timer can communicate that there is a delay."] =
    "Wird eine Fähigkeit für einen späteren Zeitpunkt empfohlen, kann eine farbige Markierung oder ein Countdown die Verzögerung anzeigen."
L["Fade as Unusable"] = "Als unbenutzbar abblenden"
L["Fade the primary icon when you should wait before using the ability, similar to when an ability is lacking required resources."] =
    "Blendet das primäre Symbol ab, wenn du mit der Fähigkeit warten sollst, ähnlich wie bei fehlenden Ressourcen."
L["%s Desaturate"] = "%s Entsättigen"
L["Desaturate the primary icon when you should wait before using the ability."] =
    "Entsättigt das primäre Symbol, wenn du mit der Fähigkeit warten sollst."
L["If enabled, small indicators for target-swapping, aura-cancellation, etc. may appear on your primary icon."] =
    "Wenn aktiviert, können kleine Indikatoren für Zielwechsel, Aurenabbruch usw. auf deinem primären Symbol erscheinen."
L["If enabled, these indicators will appear on queued icons as well as the primary icon, when appropriate."] =
    "Wenn aktiviert, erscheinen diese Indikatoren, wo passend, auch auf eingereihten Symbolen, nicht nur auf dem primären."
L["Appearance"] = "Darstellung"
L["%s Appearance"] = "Darstellung (%s)"
L["Specify the width of indicator icons."] = "Lege die Breite der Indikatorsymbole fest."
L["Specify the height of indicator icons."] = "Lege die Höhe der Indikatorsymbole fest."
L["Select the zoom percentage for indicator icon textures. (Roughly 30% will trim off the default Blizzard borders.)"] =
    "Wähle den Zoom in Prozent für die Texturen der Indikatorsymbole. (Mit etwa 30% verschwinden die Standardränder von Blizzard.)"
L["Keep Aspect Ratio"] = "Seitenverhältnis halten"
L["When enabled, indicator icons will maintain their original aspect ratio when resized."] =
    "Wenn aktiviert, behalten Indikatorsymbole beim Skalieren ihr ursprüngliches Seitenverhältnis."
L["Indicators"] = "Indikatoren"
L["Indicators are small icons that can indicate target-swapping or (rarely) cancelling auras."] =
    "Indikatoren sind kleine Symbole, die einen Zielwechsel oder (selten) das Abbrechen von Auren anzeigen können."

-- Hekili/Options/Options.lua
L["Healthstone"] = "Gesundheitsstein"
L["Null Cooldown"] = "Null-Abklingzeit"
L["Trinket #1"] = "Schmuck #1"
L["Trinket #2"] = "Schmuck #2"
L["Use Items"] = "Gegenstände benutzen"
L["Minor CDs"] = "Kleine Abklingzeiten"
L["Potions"] = "Tränke"
L["Custom 1"] = "Eigener 1"
L["Custom 2"] = "Eigener 2"
L["Monochrome"] = "Monochrom"
L["Monochrome, Outline"] = "Monochrom, Umriss"
L["Monochrome, Thick Outline"] = "Monochrom, dicker Umriss"
L["None"] = "Keine"
L["Outline"] = "Umriss"
L["Thick Outline"] = "Dicker Umriss"
L["Font"] = "Schriftart"
L["Style"] = "Stil"
L["Color"] = "Farbe"
L["Top Left"] = "Oben links"
L["Top Right"] = "Oben rechts"
L["Bottom Left"] = "Unten links"
L["Bottom Right"] = "Unten rechts"
L["Left Top"] = "Links oben"
L["Left Bottom"] = "Links unten"
L["Right Top"] = "Rechts oben"
L["Right Bottom"] = "Rechts unten"
L["|cFF00FF00Checked|r"] = "|cFF00FF00Markiert|r"
L["|cFFFF0000Unchecked|r"] = "|cFFFF0000Nicht markiert|r"
L["Multiple"] = "Mehrere"
L["Allows editing of multiple displays at once.  Settings displayed are from the Primary display (other display settings are shown in the tooltip).\n\nCertain options are disabled when editing multiple displays."] =
    "Bearbeite mehrere Anzeigen auf einmal. Die gezeigten Einstellungen stammen von der Anzeige „Primär“ (die der anderen Anzeigen stehen im Tooltip).\n\nEinige Optionen sind beim Bearbeiten mehrerer Anzeigen gesperrt."
L["|cFF00FF00Primary|r"] = "|cFF00FF00Primär|r"
L["|cFFFF0000Primary|r"] = "|cFFFF0000Primär|r"
L["Changes |cFF00FF00will|r be applied to the Primary display."] =
    "Änderungen |cFF00FF00werden|r auf die Anzeige „Primär“ angewendet."
L["Changes |cFFFF0000will not|r be applied to the Primary display."] =
    "Änderungen |cFFFF0000werden nicht|r auf die Anzeige „Primär“ angewendet."
L["|cFF00FF00AOE|r"] = "|cFF00FF00AoE|r"
L["|cFFFF0000AOE|r"] = "|cFFFF0000AoE|r"
L["Changes |cFF00FF00will|r be applied to the AOE display."] =
    "Änderungen |cFF00FF00werden|r auf die Anzeige „AoE“ angewendet."
L["Changes |cFFFF0000will not|r be applied to the AOE display."] =
    "Änderungen |cFFFF0000werden nicht|r auf die Anzeige „AoE“ angewendet."
L[" |cFF00FF00Cooldowns|r"] = " |cFF00FF00Abklingzeiten|r"
L[" |cFFFF0000Cooldowns|r"] = " |cFFFF0000Abklingzeiten|r"
L["Changes |cFF00FF00will|r be applied to the Cooldowns display."] =
    "Änderungen |cFF00FF00werden|r auf die Anzeige „Abklingzeiten“ angewendet."
L["Changes |cFFFF0000will not|r be applied to the Cooldowns display."] =
    "Änderungen |cFFFF0000werden nicht|r auf die Anzeige „Abklingzeiten“ angewendet."
L[" |cFF00FF00Defensives|r"] = " |cFF00FF00Defensive|r"
L[" |cFFFF0000Defensives|r"] = " |cFFFF0000Defensive|r"
L["Changes |cFF00FF00will|r be applied to the Defensives display."] =
    "Änderungen |cFF00FF00werden|r auf die Anzeige „Defensive“ angewendet."
L["Changes |cFFFF0000will not|r be applied to the Defensives display."] =
    "Änderungen |cFFFF0000werden nicht|r auf die Anzeige „Defensive“ angewendet."
L[" |cFF00FF00Interrupts|r"] = " |cFF00FF00Unterbrechungen|r"
L[" |cFFFF0000Interrupts|r"] = " |cFFFF0000Unterbrechungen|r"
L["Changes |cFF00FF00will|r be applied to the Interrupts display."] =
    "Änderungen |cFF00FF00werden|r auf die Anzeige „Unterbrechungen“ angewendet."
L["Changes |cFFFF0000will not|r be applied to the Interrupts display."] =
    "Änderungen |cFFFF0000werden nicht|r auf die Anzeige „Unterbrechungen“ angewendet."
L["Icons"] = "Symbole"
L["Includes display position, icon size/shape, etc."] = "Umfasst Position der Anzeige, Größe/Form der Symbole usw."
L["If disabled, this display will not appear under any circumstances."] =
    "Wenn deaktiviert, erscheint diese Anzeige unter keinen Umständen."
L["Select how this display draws its recommendations.  Each style has its own settings tabs."] =
    "Wähle, wie diese Anzeige ihre Empfehlungen darstellt. Jeder Stil hat eigene Einstellungsreiter."
L["Apply ElvUI Cooldown Style to Primary Icon"] = "ElvUI-Abklingzeitstil für das primäre Symbol"
L["If ElvUI is installed, you can apply the ElvUI cooldown style to your queued icons.\n\nDisabling this setting requires you to reload your UI (|cFFFFD100/reload|r)."] =
    "Wenn ElvUI installiert ist, kannst du den Abklingzeitstil von ElvUI auf deine eingereihten Symbole anwenden.\n\nZum Deaktivieren musst du dein UI neu laden (|cFFFFD100/reload|r)."
L["Sequences"] = "Sequenzen"
L["When on, this display runs the priority's sequence and strict_sequence lines. When off, it skips them as if they were not in the priority. Free-form windows work either way.\n\nOn by default for Primary and AOE."] =
    "Wenn an, führt diese Anzeige die sequence- und strict_sequence-Zeilen der Priorität aus. Wenn aus, überspringt sie diese, als stünden sie nicht in der Priorität. Freie Fenster funktionieren in beiden Fällen.\n\nStandardmäßig an für „Primär“ und „AoE“."
L["Icons Shown"] = "Angezeigte Symbole"
L["Specify the number of recommendations to show.  Each icon shows an additional step forward in time."] =
    "Lege fest, wie viele Empfehlungen angezeigt werden. Jedes Symbol zeigt einen weiteren Schritt in die Zukunft."
L["Forecast Period"] = "Vorschauzeitraum"
L["Specify the amount of time that the addon can look forward to generate a recommendation.  For example, in a Cooldowns display, if this is set to |cFFFFD10015|r (default), then a cooldown ability could start to appear when it has 15 seconds remaining on its cooldown and its usage conditions are met.\n\nIf set to a very short period of time, recommendations may be prevented due to having no abilities off cooldown with resource requirements and usage conditions met."] =
    "Lege fest, wie weit das Addon für eine Empfehlung vorausschauen darf. Steht das in einer Abklingzeit-Anzeige z. B. auf |cFFFFD10015|r (Standard), kann eine Fähigkeit mit Abklingzeit schon erscheinen, wenn ihre Abklingzeit noch 15 Sekunden läuft und ihre Bedingungen erfüllt sind.\n\nBei einem sehr kurzen Zeitraum bleiben Empfehlungen eventuell aus, weil keine Fähigkeit bereit ist, deren Ressourcen und Bedingungen erfüllt sind."
L["X"] = "X"
L["Set the horizontal position for this display's primary icon relative to the center of the screen.  Negative values will move the display left; positive values will move it to the right."] =
    "Lege die horizontale Position des primären Symbols dieser Anzeige relativ zur Bildschirmmitte fest. Negative Werte verschieben die Anzeige nach links, positive nach rechts."
L["Y"] = "Y"
L["Set the vertical position for this display's primary icon relative to the center of the screen.  Negative values will move the display down; positive values will move it up."] =
    "Lege die vertikale Position des primären Symbols dieser Anzeige relativ zur Bildschirmmitte fest. Negative Werte verschieben die Anzeige nach unten, positive nach oben."
L["Display Frame Layer"] = "Ebene der Anzeige"
L["Strata"] = "Ebene"
L["Frame Strata determines which graphical layer that this display is drawn on.\n\nThe default layer is |cFFFFD100MEDIUM|r."] =
    "Die Ebene (Frame Strata) bestimmt, auf welcher Grafikebene diese Anzeige gezeichnet wird.\n\nStandard ist |cFFFFD100MEDIUM|r."
L["Modern"] = "Modern"
L["The game's own truth painted over this display's icons, whatever its style."] =
    "Was das Spiel selbst meldet, direkt auf den Symbolen dieser Anzeige, in jedem Stil."
L["Experimental. Keeps this display's style and settings, and adds the game's own cooldown swipes, an immediate grey when the game says an ability cannot be used yet, and a gold glow on the next ability when the game lights its proc. Hekili still decides what to show."] =
    "Experimentell. Behält Stil und Einstellungen dieser Anzeige und ergänzt die Abklingzeit-Spirale des Spiels, sofortiges Ausgrauen, wenn das Spiel eine Fähigkeit noch nicht erlaubt, und ein goldenes Leuchten auf der nächsten Fähigkeit, wenn das Spiel ihren Proc anzeigt. Was angezeigt wird, entscheidet weiterhin Hekili."
L["Modern (game truth)"] = "Modern (Spieldaten)"
L["Turn the Modern overlays on for this display. Turn it off to go back to the plain style."] =
    "Schalte die Modern-Überlagerungen für diese Anzeige ein; schalte sie aus, um zum einfachen Stil zurückzukehren."
L["Real Cooldown Swipes"] = "Echte Abklingzeit-Spirale"
L["Show the game's own cooldown on an icon while it runs, instead of Hekili's estimate."] =
    "Zeigt die Abklingzeit des Spiels selbst auf einem Symbol, solange sie läuft, statt Hekilis Schätzung."
L["Grey When Not Usable"] = "Grau, wenn unbenutzbar"
L["Grey an icon as soon as the game says the ability cannot be used yet (short of resource, or its proc or condition is not up)."] =
    "Graut ein Symbol aus, sobald das Spiel sagt, dass die Fähigkeit noch nicht nutzbar ist (Ressource fehlt oder Proc bzw. Bedingung ist nicht aktiv)."
L["Proc Glow"] = "Proc-Leuchten"
L["Glow the next ability (and the focus ability) when the game lights its proc. An alternative to the display style's own proc glow: never shown on a greyed icon, and only on the next and focus icons. Turn the style's own glow off when you use this."] =
    "Lässt die nächste Fähigkeit (und die Fokus-Fähigkeit) leuchten, wenn das Spiel ihren Proc anzeigt. Eine Alternative zum eigenen Proc-Leuchten des Anzeigestils: nie auf einem ausgegrauten Symbol und nur auf den Symbolen „Nächstes“ und „Fokus“. Schalte das Leuchten des Stils aus, wenn du das hier nutzt."
L["Visibility"] = "Sichtbarkeit"
L["Visibility and transparency settings in PvE / PvP."] = "Sichtbarkeit und Transparenz in PvE / PvP."
L["Advanced"] = "Erweitert"
L["If checked, options are provided to fine-tune display visibility and transparency."] =
    "Wenn markiert, gibt es Optionen zur Feinabstimmung von Sichtbarkeit und Transparenz der Anzeige."
L["PvE Alpha"] = "PvE-Transparenz"
L["Set the transparency of the display when in PvE environments.  If set to 0, the display will not appear in PvE."] =
    "Lege die Transparenz der Anzeige im PvE fest. Bei 0 erscheint die Anzeige im PvE nicht."
L["PvP Alpha"] = "PvP-Transparenz"
L["Set the transparency of the display when in PvP environments.  If set to 0, the display will not appear in PvP."] =
    "Lege die Transparenz der Anzeige im PvP fest. Bei 0 erscheint die Anzeige im PvP nicht."
L["PvE"] = "PvE"
L["If non-zero, this display is shown with the specified level of opacity by default."] =
    "Wenn nicht null, wird diese Anzeige standardmäßig mit dieser Transparenz angezeigt."
L["If non-zero, this display is shown with the specified level of opacity in PvE combat."] =
    "Wenn nicht null, wird diese Anzeige im PvE-Kampf mit dieser Transparenz angezeigt."
L["If non-zero, this display is shown with the specified level of opacity when you have an attackable PvE target."] =
    "Wenn nicht null, wird diese Anzeige mit dieser Transparenz angezeigt, wenn du ein angreifbares PvE-Ziel hast."
L["Combat w/ Target"] = "Kampf mit Ziel"
L["If non-zero, this display is shown with the specified level of opacity when you are in combat and have an attackable PvE target."] =
    "Wenn nicht null, wird diese Anzeige mit dieser Transparenz angezeigt, wenn du im Kampf bist und ein angreifbares PvE-Ziel hast."
L["Hide When Mounted"] = "Beritten ausblenden"
L["If checked, the display will not be visible when you are mounted when out of combat."] =
    "Wenn markiert, ist die Anzeige nicht sichtbar, solange du außerhalb des Kampfes auf einem Reittier sitzt."
L["PvP"] = "PvP"
L["If non-zero, this display is shown with the specified level of opacity in PvP combat."] =
    "Wenn nicht null, wird diese Anzeige im PvP-Kampf mit dieser Transparenz angezeigt."
L["If non-zero, this display is shown with the specified level of opacity when you have an attackable PvP target."] =
    "Wenn nicht null, wird diese Anzeige mit dieser Transparenz angezeigt, wenn du ein angreifbares PvP-Ziel hast."
L["If non-zero, this display is shown with the specified level of opacity when you are in combat and have an attackable PvP target."] =
    "Wenn nicht null, wird diese Anzeige mit dieser Transparenz angezeigt, wenn du im Kampf bist und ein angreifbares PvP-Ziel hast."
L["If checked, the display will not be visible when you are mounted unless you are in combat."] =
    "Wenn markiert, ist die Anzeige nicht sichtbar, solange du auf einem Reittier sitzt, außer im Kampf."
L["Displays"] = "Anzeigen"
L["Hekili Forever has up to five built-in displays (identified in blue) that can display different kinds of recommendations.  The addon's recommendations are based upon the Priorities that are generally (but not exclusively) based on SimulationCraft profiles so that you can compare your performance to the results of your simulations."] =
    "Hekili Forever hat bis zu fünf eingebaute Anzeigen (blau markiert), die verschiedene Arten von Empfehlungen zeigen können. Die Empfehlungen des Addons beruhen auf den Prioritäten, die meist (aber nicht nur) auf SimulationCraft-Profilen basieren, damit du deine Leistung mit den Ergebnissen deiner Simulationen vergleichen kannst."
L["Notification Panel"] = "Benachrichtigungsfeld"
L["The Notification Panel provides brief updates when settings are changed or toggled while in combat."] =
    "Das Benachrichtigungsfeld zeigt kurze Hinweise, wenn im Kampf Einstellungen geändert oder umgeschaltet werden."
L["|cFF1EFF00Notification Panel|r"] = "|cFF1EFF00Benachrichtigungsfeld|r"
L["Enter the horizontal position of the notification panel, relative to the center of the screen.  Negative values move the panel left; positive values move the panel right."] =
    "Gib die horizontale Position des Benachrichtigungsfelds relativ zur Bildschirmmitte ein. Negative Werte verschieben das Feld nach links, positive nach rechts."
L["Enter the vertical position of the notification panel, relative to the center of the screen.  Negative values move the panel down; positive values move the panel up."] =
    "Gib die vertikale Position des Benachrichtigungsfelds relativ zur Bildschirmmitte ein. Negative Werte verschieben das Feld nach unten, positive nach oben."
L["Fonts"] = "Schriftarten"
L["Changing the font below will modify |cFFFF0000ALL|r text on all displays.\nTo modify one bit of text individually, select the Display (at left) and select the appropriate text."] =
    "Eine Änderung der Schriftart unten ändert |cFFFF0000ALLE|r Texte in allen Anzeigen.\nUm einen einzelnen Text zu ändern, wähle links die Anzeige und dort den passenden Text."
L["Action Bar Glow"] = "Aktionsleisten-Leuchten"
L["Preferences for the glow around your action bar buttons."] =
    "Einstellungen für das Leuchten um deine Aktionsleistentasten."
L["|cFF1EFF00Action Bar Glow|r"] = "|cFF1EFF00Aktionsleisten-Leuchten|r"
L["Glows the real buttons on your action bars that cast the first recommendation of a display, and the second recommendation's in another color. It works with the display itself hidden."] =
    "Lässt die echten Tasten deiner Aktionsleisten leuchten, die die erste Empfehlung einer Anzeige wirken, und die der zweiten Empfehlung in einer anderen Farbe. Funktioniert auch, wenn die Anzeige selbst ausgeblendet ist."
L["If enabled, the action buttons that cast the followed display's first recommendation glow."] =
    "Wenn aktiviert, leuchten die Aktionstasten, die die erste Empfehlung der gewählten Anzeige wirken."
L["Follow Display"] = "Anzeige folgen"
L["The display whose recommendations the glow follows."] = "Die Anzeige, deren Empfehlungen das Leuchten folgt."
L["In Combat Only"] = "Nur im Kampf"
L["If enabled, the buttons glow only while you are in combat."] =
    "Wenn aktiviert, leuchten die Tasten nur, solange du im Kampf bist."
L["Now Color"] = "Farbe „Jetzt“"
L["The glow on the buttons of the first recommendation."] = "Das Leuchten auf den Tasten der ersten Empfehlung."
L["Glow the next recommendation"] = "Nächste Empfehlung leuchten lassen"
L["If enabled, the buttons of the second recommendation glow too, in the next color."] =
    "Wenn aktiviert, leuchten auch die Tasten der zweiten Empfehlung, in der Farbe „Nächstes“."
L["Next Color"] = "Farbe „Nächstes“"
L["The glow on the buttons of the second recommendation."] = "Das Leuchten auf den Tasten der zweiten Empfehlung."
L["Sharing"] = "Teilen"
L["Share Styles"] = "Stile teilen"
L["Your display styles can be shared with other addon users with these export strings.\n\nYou can also import a shared export string here."] =
    "Deine Anzeigestile kannst du mit diesen Exportstrings mit anderen Nutzern des Addons teilen.\n\nHier kannst du auch einen geteilten Exportstring importieren."
L["|cFF1EFF00Share Styles|r"] = "|cFF1EFF00Stile teilen|r"
L["Your display options can be shared with other addon users with these export strings.\n\nYou can also import a shared export string here."] =
    "Deine Anzeigeoptionen kannst du mit diesen Exportstrings mit anderen Nutzern des Addons teilen.\n\nHier kannst du auch einen geteilten Exportstring importieren."
L["Import"] = "Importieren"
L["Select a saved Style or paste an import string in the box provided."] =
    "Wähle einen gespeicherten Stil oder füge einen Importstring in das Feld ein."
L["Import String"] = "Importstring"
L["Select a Saved Style"] = "Gespeicherten Stil wählen"
L["Import Style"] = "Stil importieren"
L["The Import String provided could not be decompressed.\n"] =
    "Der angegebene Importstring konnte nicht entpackt werden.\n"
L["The imported style will create the following display(s):  "] = "Der importierte Stil erstellt folgende Anzeige(n):  "
L["The imported style will overwrite the following display(s):  "] =
    "Der importierte Stil überschreibt folgende Anzeige(n):  "
L["Apply Changes"] = "Änderungen übernehmen"
L["Reset"] = "Zurücksetzen"
L["Imported settings were successfully applied!\n\nClick Reset to start over, if needed."] =
    "Die importierten Einstellungen wurden übernommen!\n\nKlicke bei Bedarf auf „Zurücksetzen“, um neu anzufangen."
L["Export"] = "Exportieren"
L["Select the display style settings to export, then click Export Styles to generate an export string."] =
    "Wähle die zu exportierenden Anzeigestil-Einstellungen und klicke dann auf „Stil exportieren“, um einen Exportstring zu erzeugen."
L["Export Style"] = "Stil exportieren"
L["Style String"] = "Stilstring"
L["You can copy the above string to share your selected display style settings, or use the options below to store these settings (to be retrieved at a later date)."] =
    "Kopiere den String oben, um die gewählten Anzeigestil-Einstellungen zu teilen, oder speichere sie mit den Optionen unten (zum späteren Abrufen)."
L["Save Style"] = "Stil speichern"
L["Style Name"] = "Stilname"
L["Store Export String"] = "Exportstring speichern"
L["By storing your export string, you can save these display settings and retrieve them later if you make changes to your settings.\n\nThe stored style can be retrieved from any of your characters, even if you are using different profiles."] =
    "Wenn du deinen Exportstring speicherst, kannst du diese Anzeigeeinstellungen später wiederherstellen, falls du sie änderst.\n\nDer gespeicherte Stil ist auf all deinen Charakteren abrufbar, auch mit anderen Profilen."
L["There is already a style with the name '%s' -- overwrite it?"] =
    "Es gibt bereits einen Stil namens „%s“ -- überschreiben?"
L["Restart"] = "Neu starten"
L["Paste your SimulationCraft action priority list or profile here."] =
    "Füge hier deine SimulationCraft-Aktionsprioritätsliste oder dein Profil ein."
L["The import for '%s' required some automated changes."] =
    "Der Import für „%s“ erforderte einige automatische Anpassungen."
L["List '%s' line %d: %s: %s; entry disabled."] = "Liste „%s“ Zeile %d: %s: %s; Eintrag deaktiviert."
L["This profile is missing support for generic trinkets.  It is recommended that every priority includes either:\n - [Use Items], which includes any trinkets not explicitly included in the priority; or\n - [Trinket 1] and [Trinket 2], which will recommend the trinket for the numbered slot."] =
    "Diesem Profil fehlt die Unterstützung für allgemeine Schmuckstücke. Jede Priorität sollte eines davon enthalten:\n - [Gegenstände benutzen], das alle Schmuckstücke umfasst, die die Priorität nicht ausdrücklich nennt; oder\n - [Schmuck #1] und [Schmuck #2], die das Schmuckstück im jeweiligen Platz empfehlen."
L["No action lists were imported from this profile."] = "Aus diesem Profil wurden keine Aktionslisten importiert."
L["Imported %s action lists."] = "%s Aktionslisten importiert."
L["Disable %s"] = "%s deaktivieren"
L["If checked, this ability will |cffff0000NEVER|r be recommended by the addon.  This can cause issues for some specializations, if other abilities depend on you using |W%s|w."] =
    "Wenn markiert, empfiehlt das Addon diese Fähigkeit |cffff0000NIE|r. Das kann bei manchen Spezialisierungen Probleme machen, wenn andere Fähigkeiten davon abhängen, dass du |W%s|w nutzt."
L["Boss Encounter Only"] = "Nur bei Bossbegegnungen"
L["If checked, the addon will not recommend |W%s|w unless you are in a boss fight (or encounter).  If left unchecked, |W%s|w can be recommended in any type of fight."] =
    "Wenn markiert, empfiehlt das Addon |W%s|w nur in einem Bosskampf (oder einer Begegnung). Wenn nicht markiert, kann |W%s|w in jeder Art von Kampf empfohlen werden."
L["Override Keybind Text"] = "Tastenbelegungstext ersetzen"
L["If specified, the addon will show this text in place of the auto-detected keybind text when recommending this ability.  This can be helpful if your keybinds are detected incorrectly or is found on multiple action bars."] =
    "Wenn gesetzt, zeigt das Addon diesen Text statt der automatisch erkannten Tastenbelegung, wenn es diese Fähigkeit empfiehlt. Das hilft, wenn deine Tastenbelegung falsch erkannt wird oder auf mehreren Aktionsleisten liegt."
L["%s\n|cFFFFD100%s|r detected on action page |cFFFFD100%d."] =
    "%s\n|cFFFFD100%s|r erkannt auf Aktionsseite |cFFFFD100%d."
L["\n|cFFFFD100No keybind detected for this ability.|r"] =
    "\n|cFFFFD100Für diese Fähigkeit wurde keine Tastenbelegung erkannt.|r"
L["Keybindings should be no longer than 20 characters in length."] =
    "Tastenbelegungen sollten höchstens 20 Zeichen lang sein."
L["Require Toggle"] = "Schalter erforderlich"
L["Specify a required toggle for this action to be used in the addon action list.  When toggled off, abilities are treated as unusable and the addon will pretend they are on cooldown (unless specified otherwise)."] =
    "Lege einen Schalter fest, den diese Aktion in der Aktionsliste des Addons braucht. Ist er aus, gelten die Fähigkeiten als unbenutzbar und das Addon tut so, als hätten sie Abklingzeit (sofern nicht anders angegeben)."
L["Default |cffffd100(%s)|r"] = "Standard |cffffd100(%s)|r"
L["Minimum Targets"] = "Mindestanzahl Ziele"
L["If set above zero, the addon will only allow %s to be recommended, if there are at least this many detected enemies.  All other action list conditions must also be met.\nSet to zero to ignore."] =
    "Wenn über null, empfiehlt das Addon %s nur, wenn mindestens so viele Gegner erkannt sind. Alle anderen Bedingungen der Aktionsliste müssen ebenfalls erfüllt sein.\nAuf null setzen, um es zu ignorieren."
L["Maximum Targets"] = "Höchstanzahl Ziele"
L["If set above zero, the addon will only allow %s to be recommended if there are this many detected enemies (or fewer).  All other action list conditions must also be met.\nSet to zero to ignore."] =
    "Wenn über null, empfiehlt das Addon %s nur, wenn so viele Gegner (oder weniger) erkannt sind. Alle anderen Bedingungen der Aktionsliste müssen ebenfalls erfüllt sein.\nAuf null setzen, um es zu ignorieren."
L["Maximum Applications"] = "Max. Ziele mit Effekt"
L["If set above zero, this ability will not be recommended when it has been applied to this number of targets (or more). If the aura is refreshable on your current target, this limit is ignored.\n\nSet to zero to ignore this limit."] =
    "Wenn über null, wird diese Fähigkeit nicht empfohlen, sobald sie auf so vielen Zielen (oder mehr) liegt. Lässt sich die Aura auf deinem aktuellen Ziel auffrischen, gilt diese Grenze nicht.\n\nAuf null setzen, um die Grenze zu ignorieren."
L["Clash"] = "Vorlauf"
L["If set above zero, the addon will pretend %s has come off cooldown this much sooner than it actually has.  This can be helpful when an ability is very high priority and you want the addon to prefer it over abilities that are available sooner."] =
    "Wenn über null, tut das Addon so, als wäre die Abklingzeit von %s um diesen Wert früher abgelaufen. Das hilft, wenn eine Fähigkeit sehr hohe Priorität hat und das Addon sie Fähigkeiten vorziehen soll, die früher bereit sind."
L["If checked, this ability will |cffff0000NEVER|r be recommended by the addon.  This can cause issues for some specializations, if other abilities depend on you using %s."] =
    "Wenn markiert, empfiehlt das Addon diese Fähigkeit |cffff0000NIE|r. Das kann bei manchen Spezialisierungen Probleme machen, wenn andere Fähigkeiten davon abhängen, dass du %s nutzt."
L["If checked, the addon will not recommend %s unless you are in a boss fight (or encounter).  If left unchecked, %s can be recommended in any type of fight."] =
    "Wenn markiert, empfiehlt das Addon %s nur in einem Bosskampf (oder einer Begegnung). Wenn nicht markiert, kann %s in jeder Art von Kampf empfohlen werden."
L["|cFFFFD100(GLOBAL)|r When Cooldowns Shown Separately, Use Actual Cooldown"] =
    "|cFFFFD100(GLOBAL)|r Bei getrennt angezeigten Abklingzeiten die echte Abklingzeit nutzen"
L["If checked |cFFFFD100and|r Cooldowns are Shown Separately |cFFFFD100and|r Cooldowns are enabled, the addon will |cFFFF0000NOT|r pretend your cooldown abilities are fully on cooldown.\n\nThis may help resolve scenarios where abilities become desynchronized due to behavior differences between the Cooldowns display and your other displays.\n\nSee |cFFFFD100Toggles|r > |cFFFFD100Cooldowns|r for the |cFFFFD100Cooldown: Show Separately|r feature."] =
    "Wenn markiert |cFFFFD100und|r Abklingzeiten getrennt angezeigt werden |cFFFFD100und|r Abklingzeiten aktiviert sind, tut das Addon |cFFFF0000NICHT|r so, als hätten deine Abklingzeit-Fähigkeiten volle Abklingzeit.\n\nDas kann helfen, wenn Fähigkeiten aus dem Takt geraten, weil sich die Abklingzeit-Anzeige und deine anderen Anzeigen unterschiedlich verhalten.\n\nSiehe |cFFFFD100Schalter|r > |cFFFFD100Abklingzeiten|r für die Funktion |cFFFFD100Abklingzeiten: getrennt anzeigen|r."
L["%s\n|cFFFFD100No keybind detected for this ability.|r"] =
    "%s\n|cFFFFD100Für diese Fähigkeit wurde keine Tastenbelegung erkannt.|r"
L["Keybindings should be no longer than 6 characters in length."] =
    "Tastenbelegungen sollten höchstens 6 Zeichen lang sein."
L["Icon Replacement"] = "Symbol ersetzen"
L["If specified, the addon will attempt to load this texture instead of the default icon.  This can be a texture ID or a path to a texture file.\n\nLeave blank and press Enter to reset to the default icon."] =
    "Wenn gesetzt, versucht das Addon, diese Textur statt des Standardsymbols zu laden. Das kann eine Textur-ID oder ein Pfad zu einer Texturdatei sein.\n\nLeer lassen und Enter drücken, um zum Standardsymbol zurückzukehren."
L["If checked, the addon will not recommend %s via [Use Items] unless you are in a boss fight (or encounter).  If left unchecked, %s can be recommended in any type of fight."] =
    "Wenn markiert, empfiehlt das Addon %s über [Gegenstände benutzen] nur in einem Bosskampf (oder einer Begegnung). Wenn nicht markiert, kann %s in jeder Art von Kampf empfohlen werden."
L["If specified, the addon will show this text in place of the auto-detected keybind text when recommending this ability.  This can be helpful if the addon incorrectly detects your keybindings."] =
    "Wenn gesetzt, zeigt das Addon diesen Text statt der automatisch erkannten Tastenbelegung, wenn es diese Fähigkeit empfiehlt. Das hilft, wenn das Addon deine Tastenbelegung falsch erkennt."
L["Default |cffffd100(none)|r"] = "Standard |cffffd100(keine)|r"
L["If set above zero, the addon will only allow %s to be recommended via [Use Items] if there are at least this many detected enemies.\nSet to zero to ignore."] =
    "Wenn über null, empfiehlt das Addon %s über [Gegenstände benutzen] nur, wenn mindestens so viele Gegner erkannt sind.\nAuf null setzen, um es zu ignorieren."
L["If set above zero, the addon will only allow %s to be recommended via [Use Items] if there are this many detected enemies (or fewer).\nSet to zero to ignore."] =
    "Wenn über null, empfiehlt das Addon %s über [Gegenstände benutzen] nur, wenn so viele Gegner (oder weniger) erkannt sind.\nAuf null setzen, um es zu ignorieren."
L["The Cooldown Manager is not available: %s"] = "Der Abklingzeitmanager ist nicht verfügbar: %s"
L["The Cooldown Manager is not available."] = "Der Abklingzeitmanager ist nicht verfügbar."
L["On a bar: Hekili reads when it is up, and its stacks from Tracked Buffs and Tracked Bars."] =
    "Auf einer Leiste: Hekili liest, wann sie aktiv ist, und ihre Stapel aus „Verfolgte Stärkungseffekte“ und „Verfolgte Leisten“."
L["Not on a bar: Hekili estimates it. Show it in the game's Cooldown Settings, or let Hekili arrange the Cooldown Manager."] =
    "Auf keiner Leiste: Hekili schätzt sie. Zeige sie in den Abklingzeit-Einstellungen des Spiels an, oder lass Hekili den Abklingzeitmanager einrichten."
L["The Hekili layout is written and your own layout is saved. Reload to switch to it."] =
    "Das Hekili-Layout ist geschrieben und dein eigenes Layout gesichert. Lade neu, um zu ihm zu wechseln."
L["Checking the Hekili layout after the reload."] = "Das Hekili-Layout wird nach dem Neuladen geprüft."
L['Hekili arranges the Cooldown Manager: its layout "Hekili" is active and hidden. You can reorder it or add your own entries; keep the auras Hekili reads on Tracked Bars. Your own layout is saved.'] =
    "Hekili richtet den Abklingzeitmanager ein: Sein Layout „Hekili“ ist aktiv und ausgeblendet. Du kannst es umsortieren oder eigene Einträge hinzufügen; lass die Auren, die Hekili liest, unter „Verfolgte Leisten“. Dein eigenes Layout ist gesichert."
L["An aura Hekili reads is not in the Hekili layout yet: update it (a reload)."] =
    "Eine Aura, die Hekili liest, fehlt noch im Hekili-Layout: Aktualisiere es (ein Neuladen)."
L["You switched to another Cooldown Manager layout, so Hekili reads that one. To use the Hekili layout again, open /hekili > Cooldown Manager."] =
    "Du hast zu einem anderen Layout des Abklingzeitmanagers gewechselt, also liest Hekili dieses. Um wieder das Hekili-Layout zu nutzen, öffne /hekili > Abklingzeitmanager."
L["Hekili stopped managing your Cooldown Manager because its layout was changed or removed in Cooldown Settings. To set it up again, open /hekili > Cooldown Manager."] =
    "Hekili verwaltet deinen Abklingzeitmanager nicht mehr, weil sein Layout in den Abklingzeit-Einstellungen geändert oder entfernt wurde. Um ihn wieder einzurichten, öffne /hekili > Abklingzeitmanager."
L["Hekili stopped managing your Cooldown Manager because the Hekili layout no longer shows %s on a Tracked Bar. Put it back in Cooldown Settings, or open /hekili > Cooldown Manager and click Update or Restore."] =
    "Hekili verwaltet deinen Abklingzeitmanager nicht mehr, weil das Hekili-Layout %s nicht mehr unter „Verfolgte Leisten“ zeigt. Füge sie in den Abklingzeit-Einstellungen wieder hinzu, oder öffne /hekili > Abklingzeitmanager und klicke auf Aktualisieren oder Wiederherstellen."
L["The Cooldown Manager is turned off, so Hekili has to estimate your auras. Turn it on in the game options for better recommendations."] =
    "Der Abklingzeitmanager ist ausgeschaltet, daher muss Hekili deine Auren schätzen. Schalte ihn in den Spieloptionen ein, um bessere Empfehlungen zu erhalten."
L["The Hekili layout did not take after the reload, so your own layout is still in use. To try again, open /hekili > Cooldown Manager."] =
    "Das Hekili-Layout wurde nach dem Neuladen nicht übernommen, daher ist noch dein eigenes Layout aktiv. Um es erneut zu versuchen, öffne /hekili > Abklingzeitmanager."
L["The restore did not take: the Hekili layout is back after the reload. To try again, open /hekili > Cooldown Manager and click Restore."] =
    "Die Wiederherstellung wurde nicht übernommen: Nach dem Neuladen ist das Hekili-Layout wieder da. Um es erneut zu versuchen, öffne /hekili > Abklingzeitmanager und klicke auf Wiederherstellen."
L["Not in combat: try again after combat."] = "Im Kampf nicht möglich: Versuche es nach dem Kampf erneut."
L["No free layout slot (5 of 5 used): delete one in the game's Cooldown Settings, then try again."] =
    "Kein freier Layout-Platz (5 von 5 belegt): Lösche ein Layout in den Abklingzeit-Einstellungen des Spiels und versuche es dann erneut."
L["Turn on the Cooldown Manager in the game options first."] =
    "Schalte zuerst den Abklingzeitmanager in den Spieloptionen ein."
L["The Cooldown Manager offers none of the auras Hekili reads for this priority: nothing to arrange."] =
    "Der Abklingzeitmanager bietet keine der Auren, die Hekili für diese Priorität liest: Es gibt nichts einzurichten."
L["The layout write did not read back as written. Hekili tried to put back what was there."] =
    "Das geschriebene Layout ließ sich nicht so zurücklesen, wie es geschrieben wurde. Hekili hat versucht, den vorherigen Stand wiederherzustellen."
L["Nothing to restore."] = "Nichts wiederherzustellen."
L["This game client has no Cooldown Manager layout support: nothing was changed."] =
    "Dieser Spielclient unterstützt keine Layouts des Abklingzeitmanagers: Nichts wurde geändert."
L["The Cooldown Manager's saved layouts cannot be read: nothing was changed."] =
    "Die gespeicherten Layouts des Abklingzeitmanagers lassen sich nicht lesen: Nichts wurde geändert."
L["Reload now to finish the Cooldown Manager layout."] =
    "Lade jetzt neu, um das Layout des Abklingzeitmanagers fertigzustellen."
L["Reload now"] = "Jetzt neu laden"
L["Later"] = "Später"
L["Your own layout is written back. Reload to finish."] =
    "Dein eigenes Layout ist zurückgeschrieben. Lade neu, um abzuschließen."
L["Update the Hekili layout"] = "Hekili-Layout aktualisieren"
L["Use the Hekili layout"] = "Hekili-Layout nutzen"
L["Let Hekili arrange the Cooldown Manager"] = "Abklingzeitmanager von Hekili einrichten lassen"
L["Turn on the Cooldown Manager in the game options: it tells Hekili when your buffs and debuffs are up."] =
    "Aktiviere den Abklingzeitmanager in den Spieloptionen: Er sagt Hekili, wann deine Buffs und Debuffs aktiv sind."
L["Activate %s"] = "%s aktivieren"
L["Recommend for %s from now on. The choice is kept for your current talent tree: a talent swap to another tree activates the specialization chosen for that one (also |cFFFFD100/hekili spec name|r)."] =
    "Ab jetzt Empfehlungen für %s. Die Wahl gilt für deinen aktuellen Talentbaum: Wechselst du per Talenttausch in einen anderen Baum, wird die dafür gewählte Spezialisierung aktiv (auch |cFFFFD100/hekili spec Name|r)."
L["|cFFFFD100Active|r"] = "|cFFFFD100Aktiv|r"
L["Specialization Settings"] = "Spezialisierungseinstellungen"
L["Core features and specialization options for %s."] = "Kernfunktionen und Spezialisierungsoptionen für %s."
L["No recommendations while this specialization is active."] =
    "Keine Empfehlungen, solange diese Spezialisierung aktiv ist."
L["Priority"] = "Priorität"
L["The addon will use the selected package when making its priority recommendations."] =
    "Das Addon nutzt das gewählte Paket für seine Prioritätsempfehlungen."
L["(none)"] = "(keine)"
L["Open and view this priority pack and its action lists."] =
    "Öffne dieses Prioritätspaket und sieh dir seine Aktionslisten an."
L["Unless otherwise specified in the priority, the selected potion will be recommended."] =
    "Sofern die Priorität nichts anderes vorgibt, wird der gewählte Trank empfohlen."
L["Targeting"] = "Zielerfassung"
L["Settings related to how enemies are identified and counted."] =
    "Einstellungen dazu, wie Gegner erkannt und gezählt werden."
L["These settings control how targets are counted when generating ability recommendations.\n\nBy default, the number of targets is shown on the bottom-right of the primary icon in the Primary and AOE displays, unless only one target is detected.\n\nYour true in-game target is always counted. \n\n|cFFFF0000WARNING:|r 'Soft' targets from the Action Targeting system are not presently supported.\n\n"] =
    "Diese Einstellungen steuern, wie Ziele für die Empfehlungen gezählt werden.\n\nStandardmäßig steht die Zielanzahl unten rechts auf dem primären Symbol der Anzeigen „Primär“ und „AoE“, außer es wird nur ein Ziel erkannt.\n\nDein echtes Ziel im Spiel wird immer gezählt. \n\n|cFFFF0000WARNUNG:|r „Weiche“ Ziele der Zielerfassung für Aktionen werden derzeit nicht unterstützt.\n\n"
L["Your Target"] = "Dein Ziel"
L["Your actual target is always counted as an enemy, even if you do not have a target.\n\nThis setting cannot be disabled."] =
    "Dein echtes Ziel zählt immer als Gegner, auch wenn du kein Ziel hast.\n\nDiese Einstellung lässt sich nicht deaktivieren."
L["Count Damaged Enemies"] = "Getroffene Gegner zählen"
L["If checked, targets you've damaged will be counted as a valid enemy for several seconds, distinguishing them from other enemies that you have not attacked.\n\n%s Auto-enabled when nameplates are disabled\n\n%s Recommended for |cffffd100ranged|r unable to use |cffffd100Pet-Based Target Detection|r"] =
    "Wenn markiert, zählen Ziele, denen du Schaden zugefügt hast, einige Sekunden lang als gültige Gegner, getrennt von Gegnern, die du nicht angegriffen hast.\n\n%s Automatisch aktiv, wenn Namensplaketten aus sind\n\n%s Empfohlen für |cffffd100Fernkämpfer|r, die keine |cffffd100Zielerkennung über Begleiter|r nutzen können"
L["Damage Detection"] = "Schadenserkennung"
L["Include Enemies Damaged by Your Pets and Minions"] = "Von Begleitern und Dienern getroffene Gegner zählen"
L["If checked, the addon will count enemies that your pets or minions have hit (or hit you) within the past several seconds.  This may give misleading target counts if your pet/minions are spread out over the battlefield."] =
    "Wenn markiert, zählt das Addon Gegner, denen deine Begleiter oder Diener in den letzten Sekunden Schaden zugefügt haben (oder die dich getroffen haben). Sind deine Begleiter/Diener über das Kampfgebiet verteilt, kann die Zielanzahl irreführend sein."
L["Timeout"] = "Zeitlimit"
L["Enemies will be counted until they have been ignored/undamaged for this period of time (or they die).\n\nIdeally, this period should reflect enough time that to continue to do AOE/cleave damage to enemies in this period, but not so long that enemies could have wandered out of range."] =
    "Gegner werden gezählt, bis sie so lange ignoriert bzw. nicht getroffen wurden (oder sterben).\n\nIdealerweise reicht dieser Zeitraum, um weiter AoE- bzw. Cleave-Schaden an ihnen zu machen, ist aber nicht so lang, dass Gegner schon außer Reichweite gelaufen sein könnten."
L["Include Enemies With Your DOTs / Debuffs"] = "Gegner mit deinen DoTs / Debuffs zählen"
L["When checked, enemies that have your debuffs or damage-over-time effects will be counted as targets, regardless of their location on the battlefield.\n\nThis may not be ideal for melee specializations, as enemies may wander away after you've applied your dots/bleeds.  If |cFFFFD100Count Nameplates|r is enabled, enemies that are no longer in range will be filtered.\n\nRecommended for ranged specializations that will DoT multiple enemies and do not rely on the enemy being stacked for AOE damage."] =
    "Wenn markiert, zählen Gegner mit deinen Debuffs oder Schaden-über-Zeit-Effekten als Ziele, egal wo sie im Kampfgebiet sind.\n\nFür Nahkampf-Spezialisierungen ist das eventuell nicht ideal, da Gegner weglaufen können, nachdem du DoTs/Blutungen gesetzt hast. Ist |cFFFFD100Namensplaketten zählen|r aktiv, werden Gegner außer Reichweite herausgefiltert.\n\nEmpfohlen für Fernkampf-Spezialisierungen, die mehrere Gegner mit DoTs belegen und nicht auf gestapelte Gegner für AoE-Schaden angewiesen sind."
L["Filter Off-Screen (Nameplate-less) Enemies"] = "Gegner außerhalb des Bildschirms (ohne Namensplakette) filtern"
L["If checked, the damage-based target system will only count enemies that are on screen.  If unchecked, offscreen targets can be included in target counts.\n\n"] =
    "Wenn markiert, zählt die schadensbasierte Zielerkennung nur Gegner auf dem Bildschirm. Wenn nicht markiert, können Ziele außerhalb des Bildschirms mitgezählt werden.\n\n"
L["|cFFFF0000Requires Enemy Nameplates|r"] = "|cFFFF0000Erfordert gegnerische Namensplaketten|r"
L["|cFF00FF00Requires Enemy Nameplates|r"] = "|cFF00FF00Erfordert gegnerische Namensplaketten|r"
L["Count Nameplates Near You"] = "Namensplaketten in deiner Nähe zählen"
L["If checked, enemy nameplates within the specified radius of your character will be counted as enemy targets.\n\n%s Recommended for melee specializations using a range of 10 yds or fewer\n\n%s Ranged specializations count enemies in combat out to the radius; target swaps need it."] =
    "Wenn markiert, zählen gegnerische Namensplaketten im angegebenen Radius um deinen Charakter als gegnerische Ziele.\n\n%s Empfohlen für Nahkampf-Spezialisierungen mit einer Reichweite von 10 Metern oder weniger\n\n%s Fernkampf-Spezialisierungen zählen Gegner im Kampf bis zum Radius; Zielwechsel brauchen das."
L["Count Targets Near Your Pet"] = "Ziele nahe deinem Begleiter zählen"
L["If checked and properly configured, the addon will count targets near your pet as valid targets, when your target is also within range of your pet."] =
    "Wenn markiert und richtig eingerichtet, zählt das Addon Ziele nahe deinem Begleiter als gültige Ziele, sofern auch dein Ziel in Reichweite deines Begleiters ist."
L["%s|w|r is on your action bar and will be used for all your %s pets."] =
    "%s|w|r ist auf deiner Aktionsleiste und wird für all deine %s-Begleiter genutzt."
L["\n\n|cFFFF0000Requires pet ability on one of your action bars.|r"] =
    "\n\n|cFFFF0000Erfordert eine Begleiterfähigkeit auf einer deiner Aktionsleisten.|r"
L["\n\nEnemy nameplates are |cFF00FF00enabled|r and will be used to detect targets near your pet."] =
    "\n\nGegnerische Namensplaketten sind |cFF00FF00aktiviert|r und werden genutzt, um Ziele nahe deinem Begleiter zu erkennen."
L["\n\n|cFFFF0000Requires enemy nameplates.|r"] = "\n\n|cFFFF0000Erfordert gegnerische Namensplaketten.|r"
L["For pet-based detection to work, you must take an ability from your |cFF00FF00pet's spellbook|r and place it on one of |cFF00FF00your|r action bars.\n\n"] =
    "Damit die Erkennung über Begleiter funktioniert, musst du eine Fähigkeit aus dem |cFF00FF00Zauberbuch deines Begleiters|r auf eine |cFF00FF00deiner|r Aktionsleisten legen.\n\n"
L["For %s, %s is recommended due to its range.  It will work for all your pets."] =
    "Für %s wird wegen der Reichweite %s empfohlen. Es funktioniert für all deine Begleiter."
L["\nAlternative(s): "] = "\nAlternative(n): "
L["and %s."] = "und %s."
L["|cFFFF0000WARNING!|r  Pet-based target detection requires |cFFFFD100enemy nameplates|r to be enabled."] =
    "|cFFFF0000WARNUNG!|r Die Zielerkennung über Begleiter erfordert aktivierte |cFFFFD100gegnerische Namensplaketten|r."
L["\n\n|cFFFF0000WARNING!|r  Pet-based target detection requires |cFFFFD100enemy nameplates|r to be enabled."] =
    "\n\n|cFFFF0000WARNUNG!|r Die Zielerkennung über Begleiter erfordert aktivierte |cFFFFD100gegnerische Namensplaketten|r."
L["Nameplate Detection"] = "Namensplaketten-Erkennung"
L["This feature requires that |cFFFFD100Show Enemy Nameplates|r and |cFFFFD100Show All Nameplates|r are both enabled."] =
    "Diese Funktion erfordert, dass |cFFFFD100Gegnerische Namensplaketten anzeigen|r und |cFFFFD100Alle Namensplaketten anzeigen|r beide aktiv sind."
L["Show Enemy Nameplates"] = "Gegnerische Namensplaketten anzeigen"
L["If checked, enemy nameplates will be displayed and can be used to count enemy targets."] =
    "Wenn markiert, werden gegnerische Namensplaketten angezeigt und können zum Zählen gegnerischer Ziele dienen."
L["Show All Nameplates"] = "Alle Namensplaketten anzeigen"
L["If checked, all enemy nameplates (rather than just your target) will be displayed and can be used to count enemy targets."] =
    "Wenn markiert, werden alle gegnerischen Namensplaketten (nicht nur die deines Ziels) angezeigt und können zum Zählen gegnerischer Ziele dienen."
L["Enemy Range Radius"] = "Gegnerradius"
L["If |cFFFFD100Count Nameplates|r is enabled, enemies within this range will be included in target counts. Beyond 10 yards, only enemies in combat are counted.\n\nThis setting is only available if |cFFFFD100Show Enemy Nameplates|r and |cFFFFD100Show All Nameplates|r are both enabled."] =
    "Ist |cFFFFD100Namensplaketten zählen|r aktiv, werden Gegner in diesem Radius mitgezählt. Jenseits von 10 Metern zählen nur Gegner im Kampf.\n\nDiese Einstellung gibt es nur, wenn |cFFFFD100Gegnerische Namensplaketten anzeigen|r und |cFFFFD100Alle Namensplaketten anzeigen|r beide aktiv sind."
L["Allow Target Swaps |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t"] =
    "Zielwechsel erlauben |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t"
L["When target swapping is enabled, an icon (|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t) may be shown when you should use an ability on a different target.\n\nThis works well for some specs that simply want to apply a debuff to another target, but can be less-effective for specializations that are concerned with maintaining dots/debuffs based on their durations.\n\nThis feature is targeted for improvement in a future update."] =
    "Ist der Zielwechsel aktiv, kann ein Symbol (|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t) erscheinen, wenn du eine Fähigkeit auf ein anderes Ziel wirken sollst.\n\nDas funktioniert gut für Spezialisierungen, die nur einen Debuff auf ein weiteres Ziel bringen wollen, aber weniger gut für solche, die DoTs/Debuffs nach ihrer Dauer pflegen.\n\nDiese Funktion soll in einem späteren Update verbessert werden."
L["Secondary Targets"] = "Weitere Ziele"
L["Filter by Time-to-Die"] = "Nach Zeit bis zum Tod filtern"
L["When |cffffd100Recommend Target Swaps|r is checked, this value determines which targets are counted for target swapping purposes.  If set to 5, target swapping will not be recommended if no other target will live 5 seconds or longer.  This can be beneficial to avoid applying damage-over-time effects to a target that will die too quickly to be damaged by them.\n\nSet to 0 to count all detected targets."] =
    "Ist |cffffd100Zielwechsel empfehlen|r markiert, legt dieser Wert fest, welche Ziele für den Zielwechsel zählen. Bei 5 wird kein Zielwechsel empfohlen, wenn kein anderes Ziel noch mindestens 5 Sekunden lebt. So vermeidest du Schaden-über-Zeit-Effekte auf Zielen, die zu schnell sterben, um davon getroffen zu werden.\n\nAuf 0 setzen, um alle erkannten Ziele zu zählen."
L["Minimum Targets for Dedicated AOE Recommendations"] = "Mindestziele für eigene AoE-Empfehlungen"
L['When the AOE display is shown (or AOE mode is active), its recommendations will assume that there are at least this many targets available. \n\nThis can be useful with the Dual display mode to guarantee your AOE priority is shown if it doesn\'t normally change until, for example, 5 targets. \n\nUsing a setting of 5 would make sure the right priority is followed for "AOE" mode. Different values may be optimal different specializations and builds.'] =
    "Wird die Anzeige „AoE“ gezeigt (oder ist der Modus „AoE“ aktiv), gehen ihre Empfehlungen von mindestens so vielen verfügbaren Zielen aus. \n\nDas hilft im Anzeigemodus „Doppelt“, damit deine AoE-Priorität sicher angezeigt wird, auch wenn sie sich normalerweise erst ab z. B. 5 Zielen ändert. \n\nMit 5 stellst du sicher, dass im Modus „AoE“ die richtige Priorität befolgt wird. Für verschiedene Spezialisierungen und Builds können andere Werte optimal sein."
L["Performance"] = "Leistung"
L["Frame Budget"] = "Frame-Budget"
L["This setting determines how much time can be used to calculate recommendations."] =
    "Diese Einstellung legt fest, wie viel Zeit für die Berechnung der Empfehlungen genutzt werden darf."
L["\nThis setting determines how much time can be used to generate recommendations.\n\n|cFFFFD100• Higher values|r allow recommendations to |cFF00FF00update more quickly|r but may risk lowering your frame rate, especially when other addons are working at the same time.\n|cFFFFD100• Lower values|r mean recommendations may update more slowly but may |cFF00FF00preserve your frame rate|r.\n\nAdjust this budget to balance |cFF00FF00smooth gameplay|r and |cFF00FF00responsive recommendations|r. Use the highest value that feels smooth on your system without your screen freezing or stuttering.\n\n|cFF00B4FFDefault (recommended)|r: |cFFFFD10070%|r\n\n"] =
    "\nDiese Einstellung legt fest, wie viel Zeit für das Erstellen der Empfehlungen genutzt werden darf.\n\n|cFFFFD100• Höhere Werte|r lassen Empfehlungen |cFF00FF00schneller aktualisieren|r, können aber deine Bildrate senken, besonders wenn gleichzeitig andere Addons arbeiten.\n|cFFFFD100• Niedrigere Werte|r aktualisieren Empfehlungen eventuell langsamer, |cFF00FF00schonen aber deine Bildrate|r.\n\nStelle das Budget so ein, dass |cFF00FF00flüssiges Spielen|r und |cFF00FF00schnelle Empfehlungen|r im Gleichgewicht sind. Nutze den höchsten Wert, der auf deinem System flüssig läuft, ohne dass dein Bild einfriert oder ruckelt.\n\n|cFF00B4FFStandard (empfohlen)|r: |cFFFFD10070%|r\n\n"
L["At |cFFFFD700%.1f FPS|r, a budget of |cFFFFD700%s%%|r allows up to |cFFFFD700%.2f ms|r of frame time per update. Recommendations that take longer to calculate will be delayed by at least 1 frame."] =
    "Bei |cFFFFD700%.1f FPS|r erlaubt ein Budget von |cFFFFD700%s%%|r bis zu |cFFFFD700%.2f ms|r Framezeit pro Aktualisierung. Empfehlungen, deren Berechnung länger dauert, verzögern sich um mindestens 1 Frame."
L["Forecast"] = "Vorschau"
L["Forecast window (s)"] = "Vorschaufenster (Sek.)"
L["How far ahead the recommendations look for the next affordable action. A resource paid by swings can take longer to arrive than one that regenerates steadily; raise it if the queue sits empty while that resource builds."] =
    "Wie weit die Empfehlungen nach der nächsten bezahlbaren Aktion vorausschauen. Eine Ressource, die durch Schläge kommt, kann länger brauchen als eine, die gleichmäßig regeneriert; erhöhe den Wert, wenn die Warteschlange leer bleibt, während sich diese Ressource aufbaut."
L["\nThis setting determines how far ahead the Primary and AOE recommendations look for the next affordable action, and how far the resource forecast runs.\n\n|cFFFFD100• Higher values|r show the next action while a resource paid by swings is still building, so the queue |cFF00FF00stays filled at the pull|r, at a small cost per recommendation that grows with the window.\n|cFFFFD100• Lower values|r |cFF00FF00cost less|r and suit a resource that regenerates steadily.\n\nThe other displays (Cooldowns, Defensives, Interrupts) keep their own |cFFFFD100Forecast Period|r in their display settings.\n\n|cFF00B4FFDefault|r: |cFFFFD10015 s|r\n\n"] =
    "\nDiese Einstellung legt fest, wie weit die Empfehlungen von „Primär“ und „AoE“ nach der nächsten bezahlbaren Aktion vorausschauen und wie weit die Ressourcenvorschau reicht.\n\n|cFFFFD100• Höhere Werte|r zeigen die nächste Aktion schon, während sich eine durch Schläge bezahlte Ressource noch aufbaut, sodass die Warteschlange |cFF00FF00beim Pull gefüllt bleibt|r, zu kleinen Kosten pro Empfehlung, die mit dem Fenster wachsen.\n|cFFFFD100• Niedrigere Werte|r |cFF00FF00kosten weniger|r und passen zu einer Ressource, die gleichmäßig regeneriert.\n\nDie anderen Anzeigen (Abklingzeiten, Defensive, Unterbrechungen) haben ihren eigenen |cFFFFD100Vorschauzeitraum|r in ihren Anzeigeeinstellungen.\n\n|cFF00B4FFStandard|r: |cFFFFD10015 Sek.|r\n\n"
L["A separate Cooldowns, Defensives or Interrupts display with a longer Forecast Period makes the resource forecast run that far."] =
    "Eine getrennte Anzeige für Abklingzeiten, Defensive oder Unterbrechungen mit längerem Vorschauzeitraum lässt die Ressourcenvorschau so weit laufen."
L["Current window: |cFF00FF00%s s|r"] = "Aktuelles Fenster: |cFF00FF00%s Sek.|r"
L["%s Preferences"] = "Einstellungen für %s"
L["No priorities on Forever for %s: Hekili Forever recommends nothing while this specialization is active."] =
    "Keine Prioritäten auf Forever für %s: Hekili Forever empfiehlt nichts, solange diese Spezialisierung aktiv ist."
L["Priorities"] = "Prioritäten"
L["Priorities (or action packs) are bundles of action lists used to make recommendations for each specialization."] =
    "Prioritäten (oder Aktionspakete) sind Bündel von Aktionslisten, aus denen die Empfehlungen jeder Spezialisierung entstehen."
L["Priorities (or action packs) are bundles of action lists used to make recommendations for each specialization.  They can be customized and shared.  |cFFFF0000Imported SimulationCraft priorities often require some translation before they will work with this addon.  No support is offered for customized or imported priorities.|r"] =
    "Prioritäten (oder Aktionspakete) sind Bündel von Aktionslisten, aus denen die Empfehlungen jeder Spezialisierung entstehen. Du kannst sie anpassen und teilen. |cFFFF0000Importierte SimulationCraft-Prioritäten müssen oft erst übersetzt werden, bevor sie mit diesem Addon funktionieren. Für angepasste oder importierte Prioritäten gibt es keinen Support.|r"
L["Create a New Priority"] = "Neue Priorität erstellen"
L["Priority Name"] = "Prioritätsname"
L["Enter a new, unique name for this package.  Only alphanumeric characters, spaces, underscores, and apostrophes are allowed."] =
    "Gib einen neuen, eindeutigen Namen für dieses Paket ein. Erlaubt sind nur Buchstaben, Ziffern, Leerzeichen, Unterstriche und Apostrophe."
L["Please specify a unique pack name."] = "Gib einen eindeutigen Paketnamen an."
L["UseItems is a reserved name."] = "UseItems ist ein reservierter Name."
L["Don't get smart, missy."] = "Werd nicht frech."
L["Only alphanumeric characters, spaces, underscores, and apostrophes are allowed in pack names."] =
    "In Paketnamen sind nur Buchstaben, Ziffern, Leerzeichen, Unterstriche und Apostrophe erlaubt."
L["Specialization"] = "Spezialisierung"
L["Create New Pack"] = "Neues Paket erstellen"
L["Import / Export"] = "Import / Export"
L["Priorities can be Imported or Exported using encoded strings."] =
    "Prioritäten lassen sich mit kodierten Strings importieren oder exportieren."
L["|cFF1EFF00Import / Export|r"] = "|cFF1EFF00Import / Export|r"
L["|cFFFF0000No support is offered for custom or imported priorities from elsewhere.|r\n\n|cFF00CCFFThe default priorities included within the addon are kept up to date, are compatible with your character, and do not require additional changes.|r\n\nPaste a Priority import string in the box below to begin."] =
    "|cFFFF0000Für angepasste oder anderswo importierte Prioritäten gibt es keinen Support.|r\n\n|cFF00CCFFDie im Addon enthaltenen Standardprioritäten sind aktuell, passen zu deinem Charakter und brauchen keine weiteren Änderungen.|r\n\nFüge zum Start einen Prioritäts-Importstring in das Feld unten ein."
L["Import Priority"] = "Priorität importieren"
L["Pack Name"] = "Paketname"
L["Pack Date"] = "Paketdatum"
L["Pack Specialization"] = "Paketspezialisierung"
L["No Specialization Set"] = "Keine Spezialisierung gesetzt"
L["The imported Priority has no lists included."] = "Die importierte Priorität enthält keine Listen."
L["The imported Priority has one action list:  %s."] = "Die importierte Priorität enthält eine Aktionsliste:  %s."
L["The imported Priority has two action lists:  %s and %s."] =
    "Die importierte Priorität enthält zwei Aktionslisten:  %s und %s."
L["The imported Priority has the following lists included:  "] =
    "Die importierte Priorität enthält folgende Listen:  "
L["%s, and %s."] = "%s und %s."
L['You already have a "%s" Priority.\nOverwrite it?'] = "Du hast bereits eine Priorität „%s“.\nÜberschreiben?"
L['Create a new Priority named "%s" from the imported data?'] =
    "Eine neue Priorität „%s“ aus den importierten Daten erstellen?"
L["Select a Priority pack to export."] = "Wähle ein Prioritätspaket zum Exportieren."
L["Priority Export String"] = "Prioritäts-Exportstring"
L["Press CTRL+A to select, then CTRL+C to copy."] = "Drücke STRG+A zum Markieren, dann STRG+C zum Kopieren."
L["Summary"] = "Übersicht"
L["This is a default priority package.  It will be automatically updated when the addon is updated.  If you want to customize this priority, make a copy by clicking |TInterface\\Addons\\Hekili\\Textures\\WhiteCopy:0|t.|r"] =
    "Das ist ein Standard-Prioritätspaket. Es wird automatisch aktualisiert, wenn das Addon aktualisiert wird. Willst du die Priorität anpassen, erstelle mit |TInterface\\Addons\\Hekili\\Textures\\WhiteCopy:0|t eine Kopie.|r"
L["Active"] = "Aktiv"
L["If checked, the addon's recommendations for this specialization are based on this priority package."] =
    "Wenn markiert, beruhen die Empfehlungen des Addons für diese Spezialisierung auf diesem Prioritätspaket."
L["Only alphanumeric characters, spaces, parentheses, underscores, and apostrophes are allowed in pack names."] =
    "In Paketnamen sind nur Buchstaben, Ziffern, Leerzeichen, Klammern, Unterstriche und Apostrophe erlaubt."
L["Copy Priority"] = "Priorität kopieren"
L["Create a copy of this priority pack?"] = "Eine Kopie dieses Prioritätspakets erstellen?"
L["Reload Priority"] = "Priorität neu laden"
L["Reload this priority pack from defaults?"] = "Dieses Prioritätspaket aus den Standards neu laden?"
L["Delete Priority"] = "Priorität löschen"
L["Delete this priority package?"] = "Dieses Prioritätspaket löschen?"
L["Source"] = "Quelle"
L["If this Priority was generated with a SimulationCraft profile, the profile can be stored or retrieved here.  The profile can also be re-imported or overwritten with a newer profile."] =
    "Wurde diese Priorität mit einem SimulationCraft-Profil erstellt, kannst du das Profil hier speichern oder abrufen. Du kannst das Profil auch neu importieren oder durch ein neueres ersetzen."
L["If the Priority is based on a SimulationCraft profile or a popular guide, it is a good idea to provide a link to the source (especially before sharing)."] =
    "Beruht die Priorität auf einem SimulationCraft-Profil oder einem bekannten Guide, verlinke am besten die Quelle (vor allem vor dem Teilen)."
L["Author"] = "Autor"
L["The author field is automatically filled out when creating a new Priority.  You can update it here."] =
    "Das Feld „Autor“ wird beim Erstellen einer neuen Priorität automatisch ausgefüllt. Hier kannst du es ändern."
L["Last Updated"] = "Zuletzt aktualisiert"
L["This date is automatically updated when any changes are made to the action lists for this Priority."] =
    "Dieses Datum wird automatisch aktualisiert, sobald sich die Aktionslisten dieser Priorität ändern."
L["Priority (SimulationCraft Action Priority List)"] = "Priorität (SimulationCraft-Aktionsprioritätsliste)"
L["If this pack's action lists were imported from a SimulationCraft profile, the profile is included here."] =
    "Wurden die Aktionslisten dieses Pakets aus einem SimulationCraft-Profil importiert, steht das Profil hier."
L["Changes will not be applied until Import is clicked."] =
    "Änderungen werden erst übernommen, wenn du auf „Importieren“ klickst."
L["|cFFFF0000You do not need to import a SimulationCraft profile to use this addon. No support is offered for custom or imported priorities from elsewhere.|r\n\n|cFF00CCFFThe default priorities included within the addon are kept up to date, are compatible with your character, and do not require additional changes.|r\n\n"] =
    "|cFFFF0000Du musst kein SimulationCraft-Profil importieren, um dieses Addon zu nutzen. Für angepasste oder anderswo importierte Prioritäten gibt es keinen Support.|r\n\n|cFF00CCFFDie im Addon enthaltenen Standardprioritäten sind aktuell, passen zu deinem Charakter und brauchen keine weiteren Änderungen.|r\n\n"
L["%sImport"] = "%sImportieren"
L["Clear existing action list(s) and load the priority above."] =
    "Bestehende Aktionsliste(n) leeren und die Priorität oben laden."
L["You must be in the |T%d:0|t |cFFFFD100%s|r specialization to import this priority."] =
    "Du musst in der Spezialisierung |T%d:0|t |cFFFFD100%s|r sein, um diese Priorität zu importieren."
L["\n|cFF00CCFFBefore trying to import a profile, please consider the following:|r\n\n |cFFFFD100•|r SimulationCraft action lists tend not to change significantly for individual characters.  The profiles are written to include conditions that work for all gear, talent, and other factors combined.\n\n |cFFFFD100•|r Most SimulationCraft action lists require some additional customization to work with the addon.  For example, |cFFFFD100target_if|r works, but very little can be detected on enemies you are not targeting; with |cFFFFD100min:|r or |cFFFFD100max:|r it has no effect, because Hekili cannot compare enemies.\n\n |cFFFFD100•|r Some SimulationCraft action profiles are revised for the addon to be more efficient and use less processing time.\n\n |cFFFFD100•|r This feature has been left in for tinkerers and advanced users.\n\n"] =
    "\n|cFF00CCFFBevor du ein Profil importierst, bedenke Folgendes:|r\n\n |cFFFFD100•|r SimulationCraft-Aktionslisten ändern sich für einzelne Charaktere meist kaum. Die Profile sind so geschrieben, dass ihre Bedingungen für alle Ausrüstung, Talente und sonstigen Faktoren zusammen funktionieren.\n\n |cFFFFD100•|r Die meisten SimulationCraft-Aktionslisten müssen für das Addon noch angepasst werden. So funktioniert z. B. |cFFFFD100target_if|r, aber bei Gegnern, die nicht dein Ziel sind, lässt sich nur sehr wenig erkennen; mit |cFFFFD100min:|r oder |cFFFFD100max:|r hat es keine Wirkung, weil Hekili Gegner nicht vergleichen kann.\n\n |cFFFFD100•|r Manche SimulationCraft-Aktionsprofile wurden für das Addon überarbeitet, damit sie effizienter sind und weniger Rechenzeit brauchen.\n\n |cFFFFD100•|r Diese Funktion ist für Bastler und erfahrene Nutzer geblieben.\n\n"
L["Import Log"] = "Importprotokoll"
L["Action Lists"] = "Aktionslisten"
L["Action Lists are used to determine which abilities should be used at what time."] =
    "Aktionslisten legen fest, welche Fähigkeiten wann genutzt werden sollen."
L["Action List"] = "Aktionsliste"
L["Select the action list to view or modify."] = "Wähle die Aktionsliste zum Ansehen oder Bearbeiten."
L["Create a New Action List"] = "Neue Aktionsliste erstellen"
L["Delete this Action List"] = "Diese Aktionsliste löschen"
L["Delete this action list?"] = "Diese Aktionsliste löschen?"
L["Entry"] = "Eintrag"
L["Select the entry to modify in this action list.\n\nEntries in red are disabled, have no action set, have a conditional error, or use actions that are disabled/toggled off."] =
    "Wähle den Eintrag dieser Aktionsliste, den du bearbeiten willst.\n\nRote Einträge sind deaktiviert, haben keine Aktion, einen Fehler in der Bedingung oder nutzen deaktivierte bzw. ausgeschaltete Aktionen."
L["Unassigned"] = "Nicht zugewiesen"
L["reset |cff00ccff%s|r"] = "|cff00ccff%s|r zurücksetzen"
L["unassigned"] = "nicht zugewiesen"
L["|cff00ccff%s|r default = |cffffd100%s|r"] = "|cff00ccff%s|r Standard = |cffffd100%s|r"
L["set |cff00ccff%s|r = |cffffd100%s|r"] = "|cff00ccff%s|r = |cffffd100%s|r setzen"
L["nothing"] = "nichts"
L["%s, if |cffffd100%s|r"] = "%s, wenn |cffffd100%s|r"
L["|cff00ccff(not set)|r"] = "|cff00ccff(nicht gesetzt)|r"
L["|cff00ccff(not found)|r"] = "|cff00ccff(nicht gefunden)|r"
L["Delete this entry?"] = "Diesen Eintrag löschen?"
L["If disabled, this entry will not be shown even if its criteria are met."] =
    "Wenn deaktiviert, wird dieser Eintrag nicht angezeigt, auch wenn seine Bedingungen erfüllt sind."
L["Action"] = "Aktion"
L["Select the action that will be recommended when this entry's criteria are met."] =
    "Wähle die Aktion, die empfohlen wird, wenn die Bedingungen dieses Eintrags erfüllt sind."
L["Specify the buff to remove."] = "Lege den Buff fest, der entfernt werden soll."
L["Specify the rotation window to open or close."] =
    "Lege das Rotationsfenster fest, das geöffnet oder geschlossen werden soll."
L["Specify the action to cancel; the result is that the addon will allow the channel to be removed immediately."] =
    "Lege die Aktion fest, die abgebrochen werden soll; das Addon erlaubt dann, die Kanalisierung sofort zu beenden."
L["When checked, this entry waits until the player has enough energy for the ability's full bonus from extra energy."] =
    "Wenn markiert, wartet dieser Eintrag, bis du genug Energie für den vollen Bonus der Fähigkeit durch zusätzliche Energie hast."
L["Captions are |cFFFF0000very|r short descriptions that can appear on the icon of a recommended ability.\n\nThis can be useful for understanding why an ability was recommended at a particular time.\n\nRequires Captions to be enabled on each display."] =
    "Beschriftungen sind |cFFFF0000sehr|r kurze Erklärungen, die auf dem Symbol einer empfohlenen Fähigkeit erscheinen können.\n\nDamit verstehst du, warum eine Fähigkeit zu einem bestimmten Zeitpunkt empfohlen wurde.\n\nDafür müssen Beschriftungen in der jeweiligen Anzeige aktiviert sein."
L["Text shown on the recommendation while the Label Condition (if any) holds, e.g. a downranking note."] =
    "Text auf der Empfehlung, solange die Etikettbedingung (falls vorhanden) zutrifft, z. B. ein Hinweis auf einen niedrigeren Rang."
L["If entered, the Label shows only while this is true."] =
    "Wenn gesetzt, erscheint das Etikett nur, solange dies zutrifft."
L["A texture file ID or path to show on the recommendation in place of the ability's icon while the Icon Condition (if any) holds. A path is resolved when the list loads; a bare file ID is not checked."] =
    "Eine Texturdatei-ID oder ein Pfad, der auf der Empfehlung statt des Symbols der Fähigkeit erscheint, solange die Symbolbedingung (falls vorhanden) zutrifft. Ein Pfad wird beim Laden der Liste geprüft; eine reine Datei-ID nicht."
L["Not a texture file; this line's icon is not overridden."] =
    "Keine Texturdatei; das Symbol dieser Zeile wird nicht ersetzt."
L["If entered, the Icon shows only while this is true."] =
    "Wenn gesetzt, erscheint das Symbol nur, solange dies zutrifft."
L["Condition"] = "Bedingung"
L["This allows you to provide text that explains this entry, which will show when you Pause and mouseover the ability to see why this entry was recommended."] =
    "Hier kannst du einen Text hinterlegen, der diesen Eintrag erklärt. Er erscheint, wenn du pausierst und mit der Maus über die Fähigkeit fährst, um zu sehen, warum dieser Eintrag empfohlen wurde."
L["Specify a name for this variable.  Variables must be lowercase with no spaces or symbols aside from the underscore."] =
    "Gib einen Namen für diese Variable an. Variablen müssen kleingeschrieben sein, ohne Leerzeichen oder Symbole außer dem Unterstrich."
L["Variables must be at least 3 characters in length."] = "Variablen müssen mindestens 3 Zeichen lang sein."
L["Invalid characters entered.  Try again."] = "Ungültige Zeichen eingegeben. Versuch es noch einmal."
L["Set Default Value"] = "Standardwert setzen"
L["Not Set"] = "Nicht gesetzt"
L["Pool for Next Entry (%s)"] = "Für nächsten Eintrag poolen (%s)"
L["If checked, the addon will pool resources until the next entry has enough resources to use."] =
    "Wenn markiert, poolt das Addon Ressourcen, bis der nächste Eintrag genug Ressourcen hat."
L["Pooling Time"] = "Pooling-Zeit"
L["Kept with the line and in exports, but it has no effect here: the entries below this one wait while its conditions are true, and are shown from the time they stop being true."] =
    "Bleibt mit der Zeile und in Exporten erhalten, wirkt hier aber nicht: Die Einträge unter diesem warten, solange seine Bedingungen wahr sind, und werden ab dem Zeitpunkt gezeigt, an dem sie nicht mehr wahr sind."
L["Specify the amount of extra resources to pool in addition to what is needed for the next entry."] =
    "Lege fest, wie viele Ressourcen zusätzlich zu dem, was der nächste Eintrag braucht, gepoolt werden."
L["Specify Conditions that must be met for this action to be recommended or used in generating recommendations."] =
    "Lege die Bedingungen fest, die erfüllt sein müssen, damit diese Aktion empfohlen oder für Empfehlungen genutzt wird."
L["Provide the value to store (or calculate) when this variable is invoked.\n\nIf Conditions are provided, this value is set when Conditions are met."] =
    "Gib den Wert an, der beim Aufruf dieser Variable gespeichert (oder berechnet) wird.\n\nSind Bedingungen angegeben, wird dieser Wert gesetzt, wenn sie erfüllt sind."
L["Provide the value to store (or calculate) if Conditions are not met."] =
    "Gib den Wert an, der gespeichert (oder berechnet) wird, wenn die Bedingungen nicht erfüllt sind."
L["Display"] = "Anzeige"
L["Show Unused Modifiers (if applicable)"] = "Ungenutzte Modifikatoren anzeigen (falls zutreffend)"
L["If checked, additional modifiers that are not currently used by this entry."] =
    "Wenn markiert, werden zusätzliche Modifikatoren angezeigt, die dieser Eintrag derzeit nicht nutzt."
L["If checked, the addon will check each available target and show whether to switch targets."] =
    "Wenn markiert, prüft das Addon jedes verfügbare Ziel und zeigt, ob du das Ziel wechseln sollst."
L["If cycle targets is checked, the addon will check up to the specified number of targets."] =
    "Ist „Ziele durchgehen“ markiert, prüft das Addon bis zu so viele Ziele."
L["If checked, this entry can only be recommended when your character movement matches the setting."] =
    "Wenn markiert, kann dieser Eintrag nur empfohlen werden, wenn die Bewegung deines Charakters zur Einstellung passt."
L["If set, this entry can only be recommended when your movement matches the setting."] =
    "Wenn gesetzt, kann dieser Eintrag nur empfohlen werden, wenn deine Bewegung zur Einstellung passt."
L["If checked, this entry can be checked even if the global cooldown (GCD) is active."] =
    "Wenn markiert, kann dieser Eintrag auch geprüft werden, während die globale Abklingzeit (GCD) läuft."
L["If checked, this entry can be checked even if you are already casting or channeling."] =
    "Wenn markiert, kann dieser Eintrag auch geprüft werden, während du schon einen Zauber wirkst oder kanalisierst."
L["If checked, this entry can only be used if you are channeling another spell."] =
    "Wenn markiert, kann dieser Eintrag nur genutzt werden, während du einen anderen Zauber kanalisierst."
L["Timeline style: 0 is off; a tier (1 highest) makes this entry a focus candidate. When it is predicted within the focus horizon it takes the Now circle; the lowest tier wins, then the soonest."] =
    "Stil „Zeitleiste“: 0 ist aus; eine Stufe (1 am höchsten) macht diesen Eintrag zum Fokus-Kandidaten. Wird er innerhalb des Fokushorizonts vorhergesagt, bekommt er den Kreis „Jetzt“; die niedrigste Stufe gewinnt, dann die früheste."
L["If set, this entry cannot be recommended unless this time has passed since the last time the ability was used."] =
    "Wenn gesetzt, kann dieser Eintrag erst empfohlen werden, wenn seit der letzten Nutzung der Fähigkeit so viel Zeit vergangen ist."
L["If checked, the Conditions (above) must be met immediately for this action to be recommended or used."] =
    "Wenn markiert, müssen die Bedingungen (oben) sofort erfüllt sein, damit diese Aktion empfohlen oder genutzt wird."
L["If entered, these Immediate Criteria must be met before the Conditions above will be tested."] =
    "Wenn gesetzt, müssen diese Sofortkriterien erfüllt sein, bevor die Bedingungen oben geprüft werden."
L["List Name"] = "Listenname"
L["Action list names should be at least 2 characters in length."] =
    "Namen von Aktionslisten sollten mindestens 2 Zeichen lang sein."
L["There is already an action list by that name."] = "Es gibt bereits eine Aktionsliste mit diesem Namen."
L["Only alphanumeric characters and underscores can be used in list names."] =
    "In Listennamen sind nur Buchstaben, Ziffern und Unterstriche erlaubt."
L["Add List"] = "Liste hinzufügen"
L["Cancel"] = "Abbrechen"
L["Create New Entry"] = "Neuen Eintrag erstellen"
L["|cff777777<No message provided>|r"] = "|cff777777<Keine Nachricht angegeben>|r"
L["|cffa0a0ffAutomatic Stress Test:|r "] = "|cffa0a0ffAutomatischer Stresstest:|r "
L["|cffff0000WARNING:|r There are unresolved Warnings related to this priority. Please review before exporting."] =
    "|cffff0000WARNUNG:|r Es gibt ungelöste Warnungen zu dieser Priorität. Prüfe sie vor dem Exportieren."
L["|cffffff00NOTICE:|r There are unresolved Warnings since reloading the UI. These may not be related to this priority."] =
    "|cffffff00HINWEIS:|r Seit dem Neuladen des UI gibt es ungelöste Warnungen. Sie hängen eventuell nicht mit dieser Priorität zusammen."
L["|cff00ff00No warnings or errors detected!|r\n"] = "|cff00ff00Keine Warnungen oder Fehler gefunden!|r\n"
L["Stress Test Results"] = "Stresstest-Ergebnisse"
L["Toggles"] = "Schalter"
L["Toggles are keybindings that can be used to control which abilities may be recommended and where they are displayed."] =
    "Schalter sind Tastenbelegungen, mit denen du steuerst, welche Fähigkeiten empfohlen werden dürfen und wo sie erscheinen."
L["Damage Cooldowns"] = "Schadens-Abklingzeiten"
L["Toggle Major and Minor Cooldowns to ensure they are recommended at ideal times."] =
    "Schalte große und kleine Abklingzeiten um, damit sie zum idealen Zeitpunkt empfohlen werden."
L["Major Cooldowns"] = "Große Abklingzeiten"
L["Set a key to toggle recommendations of Major Cooldowns on or off."] =
    "Lege eine Taste fest, um Empfehlungen großer Abklingzeiten ein- oder auszuschalten."
L["Enable Major Cooldowns"] = "Große Abklingzeiten aktivieren"
L["If checked, abilities and items that require the |cFFFFD100Major Cooldowns|r toggle can be recommended.\n\nThis toggle generally applies to major damage abilities with cooldowns of 60 seconds or greater.\n\nAbilities may be added/removed from this toggle in |cFFFFD100Abilities|r and/or |cFFFFD100Gear and Items|r sections."] =
    "Wenn markiert, können Fähigkeiten und Gegenstände empfohlen werden, die den Schalter |cFFFFD100Große Abklingzeiten|r brauchen.\n\nDieser Schalter gilt meist für große Schadensfähigkeiten mit einer Abklingzeit von 60 Sekunden oder mehr.\n\nFähigkeiten kannst du diesem Schalter in den Bereichen |cFFFFD100Fähigkeiten|r und/oder |cFFFFD100Ausrüstung und Gegenstände|r hinzufügen oder entfernen."
L["Show in Separate %s Cooldowns Display"] = "In getrennter Anzeige %s Abklingzeiten zeigen"
L["If checked, abilities controlled by this toggle will be shown separately in your |W%s |cFFFFD100Major Cooldowns|r|w display when the toggle is enabled.\n\nThis is an experimental feature and may not work well for some specializations."] =
    "Wenn markiert, erscheinen von diesem Schalter gesteuerte Fähigkeiten getrennt in deiner Anzeige |W%s |cFFFFD100Große Abklingzeiten|r|w, solange der Schalter aktiv ist.\n\nDas ist eine experimentelle Funktion und funktioniert bei manchen Spezialisierungen eventuell nicht gut."
L["Active During %s"] = "Aktiv während %s"
L["If checked, when any %s effect is active, the |cFFFFD100Major Cooldowns|r toggle will be treated as enabled, even if unchecked."] =
    "Wenn markiert, gilt der Schalter |cFFFFD100Große Abklingzeiten|r als aktiv, solange ein %s-Effekt aktiv ist, auch wenn er nicht markiert ist."
L["If checked, when %s is active, the |cFFFFD100Major Cooldowns|r toggle will be treated as enabled, even if unchecked."] =
    "Wenn markiert, gilt der Schalter |cFFFFD100Große Abklingzeiten|r als aktiv, solange %s aktiv ist, auch wenn er nicht markiert ist."
L["Minor Cooldowns"] = "Kleine Abklingzeiten"
L["Set a key to toggle recommendations of Minor Cooldowns on or off."] =
    "Lege eine Taste fest, um Empfehlungen kleiner Abklingzeiten ein- oder auszuschalten."
L["Enable Minor Cooldowns"] = "Kleine Abklingzeiten aktivieren"
L["If checked, abilities that require the |cFFFFD100Minor Cooldowns|r toggle can be recommended.\n\nThis toggle generally applies to damage-boosting abilities with a cooldown of 30 to 60 seconds, or abilities that you may want to control separately from your major cooldowns.\n\nAbilities may be added/removed from this toggle in |cFFFFD100Abilities|r and/or |cFFFFD100Gear and Items|r sections."] =
    "Wenn markiert, können Fähigkeiten empfohlen werden, die den Schalter |cFFFFD100Kleine Abklingzeiten|r brauchen.\n\nDieser Schalter gilt meist für schadenssteigernde Fähigkeiten mit einer Abklingzeit von 30 bis 60 Sekunden oder für Fähigkeiten, die du getrennt von deinen großen Abklingzeiten steuern willst.\n\nFähigkeiten kannst du diesem Schalter in den Bereichen |cFFFFD100Fähigkeiten|r und/oder |cFFFFD100Ausrüstung und Gegenstände|r hinzufügen oder entfernen."
L["Auto-Enable when |cFFFFD100Major Cooldowns|r Active"] = "Automatisch an, wenn |cFFFFD100Große Abklingzeiten|r aktiv"
L["If checked, when |cFFFFD100Major Cooldowns|r are enabled (or auto-enabled), your |cFFFFD100Minor Cooldowns|r may be recommended even if the toggle itself is not checked."] =
    "Wenn markiert und |cFFFFD100Große Abklingzeiten|r aktiv (oder automatisch aktiv) sind, können deine |cFFFFD100Kleinen Abklingzeiten|r empfohlen werden, auch wenn ihr Schalter nicht markiert ist."
L["Set a key to toggle recommendations of Potions on or off."] =
    "Lege eine Taste fest, um Empfehlungen von Tränken ein- oder auszuschalten."
L["Enable Potions"] = "Tränke aktivieren"
L["If checked, abilities that require the |cFFFFD100Potions|r toggle can be recommended."] =
    "Wenn markiert, können Fähigkeiten empfohlen werden, die den Schalter |cFFFFD100Tränke|r brauchen."
L["If checked, when |cFFFFD100Major Cooldowns|r are enabled (or auto-enabled), your |cFFFFD100Potions|r may be recommended even if the toggle itself is not checked."] =
    "Wenn markiert und |cFFFFD100Große Abklingzeiten|r aktiv (oder automatisch aktiv) sind, können deine |cFFFFD100Tränke|r empfohlen werden, auch wenn ihr Schalter nicht markiert ist."
L["Toggle whether priorities that move to reach the next ability show it out of range."] =
    "Schaltet um, ob Prioritäten, die sich zur nächsten Fähigkeit bewegen, diese außer Reichweite zeigen."
L["Set a key to toggle Movement on or off."] = "Lege eine Taste fest, um „Bewegung“ ein- oder auszuschalten."
L["Enable Movement"] = "Bewegung aktivieren"
L["If checked, a priority that moves to reach its next ability shows that ability while you are out of range, tinted as out of range. If unchecked, the ability is hidden until you are in range."] =
    "Wenn markiert, zeigt eine Priorität, die sich zu ihrer nächsten Fähigkeit bewegt, diese Fähigkeit schon außer Reichweite an, als außer Reichweite eingefärbt. Wenn nicht markiert, bleibt die Fähigkeit verborgen, bis du in Reichweite bist."
L["Interrupts and Defensives"] = "Unterbrechungen und Defensive"
L["Toggle Interrupts (and other utility) and Defensives as needed."] =
    "Schalte Unterbrechungen (und andere Hilfsfähigkeiten) und defensive Fähigkeiten nach Bedarf um."
L["Set a key to toggle recommendations of Interrupts (or utility abilities) on or off."] =
    "Lege eine Taste fest, um Empfehlungen von Unterbrechungen (oder Hilfsfähigkeiten) ein- oder auszuschalten."
L["Enable Interrupts"] = "Unterbrechungen aktivieren"
L["If checked, abilities that require the |cFFFFD100Interrupts|r toggle can be recommended"] =
    "Wenn markiert, können Fähigkeiten empfohlen werden, die den Schalter |cFFFFD100Unterbrechungen|r brauchen"
L["Show in Separate %s Interrupts Display"] = "In getrennter Anzeige %s Unterbrechungen zeigen"
L["If checked, abilities that require the |cFFFFD100Interrupts|r toggle will be shown separately in your %s Interrupts display."] =
    "Wenn markiert, erscheinen Fähigkeiten, die den Schalter |cFFFFD100Unterbrechungen|r brauchen, getrennt in deiner Anzeige %s Unterbrechungen."
L["Interrupt Timing"] = "Unterbrechungszeitpunkt"
L["By default, interrupts are recommended when an enemy's cast has 0.25 seconds (or less) remaining.\n\nIf set to 2, an interrupt could be recommended when the cast has less than 2 seconds remaining.\n\nAn interrupt that triggers the global cooldown is recommended earlier, once your usual global cooldown plus this time remain."] =
    "Standardmäßig werden Unterbrechungen empfohlen, wenn der Zauber eines Gegners noch 0,25 Sekunden (oder weniger) läuft.\n\nBei 2 kann eine Unterbrechung empfohlen werden, wenn der Zauber noch weniger als 2 Sekunden läuft.\n\nEine Unterbrechung, die die globale Abklingzeit auslöst, wird früher empfohlen: sobald nur noch deine übliche globale Abklingzeit plus diese Zeit bleibt."
L["Set a key to toggle recommendations of Defensives on or off.\n\nThis toggle applies primarily to Tank specializations."] =
    "Lege eine Taste fest, um Empfehlungen defensiver Fähigkeiten ein- oder auszuschalten.\n\nDieser Schalter gilt vor allem für Tank-Spezialisierungen."
L["Enable Defensives"] = "Defensive aktivieren"
L["If checked, abilities that require the |cFFFFD100Defensives|r toggle can be recommended.\n\nThis toggle applies primarily to Tank specializations."] =
    "Wenn markiert, können Fähigkeiten empfohlen werden, die den Schalter |cFFFFD100Defensive|r brauchen.\n\nDieser Schalter gilt vor allem für Tank-Spezialisierungen."
L["Show in Separate %s Defensives Display"] = "In getrennter Anzeige %s Defensive zeigen"
L["If checked, defensive/mitigation abilities will be shown separately in your |W%s |cFFFFD100Defensives|r|w display.\n\nThis toggle applies primarily to Tank specializations."] =
    "Wenn markiert, erscheinen Defensiv- und Schadensminderungsfähigkeiten getrennt in deiner Anzeige |W%s |cFFFFD100Defensive|r|w.\n\nDieser Schalter gilt vor allem für Tank-Spezialisierungen."
L["Display Control"] = "Anzeigesteuerung"
L["Cycle through your preferred Display Modes using the keybinding you select."] =
    "Wechsle mit der gewählten Tastenbelegung durch deine bevorzugten Anzeigemodi."
L["Display Mode"] = "Anzeigemodus"
L["Pressing this binding will cycle your Display Mode through the options checked below."] =
    "Diese Taste wechselt deinen Anzeigemodus durch die unten markierten Optionen."
L["Select Display Mode"] = "Anzeigemodus wählen"
L["Select your Display Mode."] = "Wähle deinen Anzeigemodus."
L["Automatic"] = "Automatisch"
L["Single-Target"] = "Einzelziel"
L["AOE (Multi-Target)"] = "AoE (mehrere Ziele)"
L["Fixed Dual Display"] = "Doppelt (fest)"
L["Reactive Dual Display"] = "Doppelt (reaktiv)"
L["Select the |cFFFFD100Display Modes|r that you wish to use.  Each time you press your |cFFFFD100Display Mode|r keybinding, the addon will switch to the next checked mode."] =
    "Wähle die |cFFFFD100Anzeigemodi|r, die du nutzen willst. Bei jedem Druck auf deine Taste für |cFFFFD100Anzeigemodus|r wechselt das Addon zum nächsten markierten Modus."
L["(Default)"] = "(Standard)"
L["If checked, the Display Mode toggle can select Automatic mode.\n\nThe Primary display shows recommendations based upon the detected number of enemies (based on your specialization's options)."] =
    "Wenn markiert, kann der Schalter „Anzeigemodus“ den Modus „Automatisch“ wählen.\n\nDie Anzeige „Primär“ zeigt Empfehlungen anhand der erkannten Gegnerzahl (nach den Optionen deiner Spezialisierung)."
L["%s Uses Primary Display\n%s Recommendations based on Targets Detected"] =
    "%s Nutzt die Anzeige „Primär“\n%s Empfehlungen nach erkannten Zielen"
L["If checked, the Display Mode toggle can select Single-Target mode.\n\nThe Primary display shows recommendations as though you have one target (even if more targets are detected)."] =
    "Wenn markiert, kann der Schalter „Anzeigemodus“ den Modus „Einzelziel“ wählen.\n\nDie Anzeige „Primär“ zeigt Empfehlungen, als hättest du ein Ziel (auch wenn mehr Ziele erkannt sind)."
L["%s Uses Primary Display\n%s Recommendations based on 1 Target\n%s Useful when Focusing Damage on a High-Priority Enemy"] =
    "%s Nutzt die Anzeige „Primär“\n%s Empfehlungen für 1 Ziel\n%s Nützlich, wenn du Schaden auf einen wichtigen Gegner konzentrierst"
L["If checked, the Display Mode toggle can select AOE mode.\n\nThe Primary display shows recommendations as though you have at least |cFFFFD100%d|r targets (even if fewer are detected).\n\nThe number of targets is set in your specialization's options."] =
    "Wenn markiert, kann der Schalter „Anzeigemodus“ den Modus „AoE“ wählen.\n\nDie Anzeige „Primär“ zeigt Empfehlungen, als hättest du mindestens |cFFFFD100%d|r Ziele (auch wenn weniger erkannt sind).\n\nDie Zielanzahl legst du in den Optionen deiner Spezialisierung fest."
L["%s Uses Primary Display\n%s Recommendations based on at least |cFFFFD100%d|r Targets\n"] =
    "%s Nutzt die Anzeige „Primär“\n%s Empfehlungen für mindestens |cFFFFD100%d|r Ziele\n"
L["Dual"] = "Doppelt"
L["If checked, the Display Mode toggle can select Dual mode.\n\nThe Primary display shows single-target recommendations and the AOE display shows recommendations for |cFFFFD100%d|r or more targets (even if fewer are detected).\n\nThe number of AOE targets is set in your specialization's options."] =
    "Wenn markiert, kann der Schalter „Anzeigemodus“ den Modus „Doppelt“ wählen.\n\nDie Anzeige „Primär“ zeigt Einzelziel-Empfehlungen, die Anzeige „AoE“ Empfehlungen für |cFFFFD100%d|r oder mehr Ziele (auch wenn weniger erkannt sind).\n\nDie Zahl der AoE-Ziele legst du in den Optionen deiner Spezialisierung fest."
L["%s Uses Two Displays: Primary and AOE\n%s Primary Display's Recommendations based on 1 Target\n%s AOE Display's Recommendations based on at least |cFFFFD100%d|r Targets\n%s Useful for Ranged Specializations using Damage-Based Target Detection\n"] =
    "%s Nutzt zwei Anzeigen: „Primär“ und „AoE“\n%s Empfehlungen von „Primär“ für 1 Ziel\n%s Empfehlungen von „AoE“ für mindestens |cFFFFD100%d|r Ziele\n%s Nützlich für Fernkampf-Spezialisierungen mit schadensbasierter Zielerkennung\n"
L["If checked, the Display Mode toggle can select Reactive mode.\n\nThe Primary display shows single-target recommendations, while the AOE display remains hidden until/unless |cFFFFD100%d|r or more targets are detected."] =
    "Wenn markiert, kann der Schalter „Anzeigemodus“ den Modus „Reaktiv“ wählen.\n\nDie Anzeige „Primär“ zeigt Einzelziel-Empfehlungen, die Anzeige „AoE“ bleibt verborgen, bis |cFFFFD100%d|r oder mehr Ziele erkannt sind."
L["%s Uses Two Displays: Primary and AOE\n%s Primary Display's Recommendations based on 1 Target\n%s AOE Display Shown when |cFFFFD100%d|r+ Targets Detected"] =
    "%s Nutzt zwei Anzeigen: „Primär“ und „AoE“\n%s Empfehlungen von „Primär“ für 1 Ziel\n%s „AoE“ erscheint ab |cFFFFD100%d|r erkannten Zielen"
L["Troubleshooting"] = "Fehlerbehebung"
L["These keybindings help provide critical information when troubleshooting or reporting issues."] =
    "Diese Tastenbelegungen liefern wichtige Infos, wenn du Fehler suchst oder Probleme meldest."
L["Unpause"] = "Fortsetzen"
L["Pause"] = "Pause"
L["Set a key to pause processing of your action lists. Your current display(s) will freeze, and you can mouseover each icon to see information about the displayed action.\n\nThis will also create a Snapshot that can be used for troubleshooting and error reporting."] =
    "Lege eine Taste fest, um die Verarbeitung deiner Aktionslisten anzuhalten. Deine Anzeige(n) frieren ein, und du kannst mit der Maus über jedes Symbol fahren, um Infos zur angezeigten Aktion zu sehen.\n\nDabei entsteht auch ein Snapshot für Fehlersuche und Fehlerberichte."
L["Snapshot"] = "Snapshot"
L["Set a key to make a snapshot (without pausing) that can be viewed on the Snapshots tab.  This can be useful information for testing and debugging."] =
    "Lege eine Taste fest, um einen Snapshot (ohne Pause) zu erstellen, den du im Reiter „Snapshots“ ansehen kannst. Das ist nützlich zum Testen und Debuggen."
L["Custom Toggles"] = "Eigene Schalter"
L["These toggles allow for the creation of custom keybindings to control specific abilities."] =
    "Mit diesen Schaltern kannst du eigene Tastenbelegungen erstellen, die bestimmte Fähigkeiten steuern."
L["Custom #1"] = "Eigener #1"
L["Set a key to toggle your first custom set."] = "Lege eine Taste fest, um dein erstes eigenes Set umzuschalten."
L["Enable Custom #1"] = "„Eigener #1“ aktivieren"
L["If checked, abilities linked to Custom #1 can be recommended."] =
    "Wenn markiert, können Fähigkeiten empfohlen werden, die mit „Eigener #1“ verknüpft sind."
L["Custom #1 Name"] = "Name für „Eigener #1“"
L["Specify a descriptive name for this custom toggle."] =
    "Gib einen beschreibenden Namen für diesen eigenen Schalter an."
L["Custom #2"] = "Eigener #2"
L["Set a key to toggle your second custom set."] = "Lege eine Taste fest, um dein zweites eigenes Set umzuschalten."
L["Enable Custom #2"] = "„Eigener #2“ aktivieren"
L["If checked, abilities linked to Custom #2 can be recommended."] =
    "Wenn markiert, können Fähigkeiten empfohlen werden, die mit „Eigener #2“ verknüpft sind."
L["Custom #2 Name"] = "Name für „Eigener #2“"
L["Skeleton"] = "Skelett"
L["A rough skeleton of your current spec, for development purposes only."] =
    "Ein grobes Skelett deiner aktuellen Spezialisierung, nur für die Entwicklung."
L["Generate Skeleton"] = "Skelett erzeugen"
L["Warnings"] = "Warnungen"
L["Warning Identifier"] = "Warnungskennung"
L["Warning Information"] = "Warnungsinfo"
L["General"] = "Allgemein"
L["Welcome to Hekili Forever; includes general information and essential links."] =
    "Willkommen bei Hekili Forever; mit allgemeinen Infos und wichtigen Links."
L["Enables or disables the addon."] = "Aktiviert oder deaktiviert das Addon."
L["Hide Minimap Icon"] = "Minikartensymbol ausblenden"
L["If checked, the minimap icon will be hidden."] = "Wenn markiert, wird das Minikartensymbol ausgeblendet."
L["Monitor Performance"] = "Leistung überwachen"
L["If checked, the addon will track processing time and volume of events."] =
    "Wenn markiert, erfasst das Addon Rechenzeit und Menge der Ereignisse."
L["|cFF00CCFFHekili Forever|r is a fork of the original |cFFFFD100Hekili|r project, made with the explicit permission of its original author. It is based on the original work by Hekili and its maintainers, modified for WoW Forever by defzach from October 2026, and it is |cffff0000not|r the original project: please report problems on the Hekili Forever GitHub page below, never to the original Hekili authors.\n\nHekili Forever is free software under the GNU General Public License version 3 or (at your option) any later version; the full text is in the LICENSE file in the addon folder.\n\nSee the |cFFFFD100Snapshots (Troubleshooting)|r section for how to report a bug.\n\n"] =
    "|cFF00CCFFHekili Forever|r ist ein Fork des ursprünglichen Projekts |cFFFFD100Hekili|r, mit ausdrücklicher Erlaubnis seines ursprünglichen Autors. Es beruht auf der ursprünglichen Arbeit von Hekili und seinen Betreuern, wurde ab Oktober 2026 von defzach für WoW Forever angepasst und ist |cffff0000nicht|r das ursprüngliche Projekt: Melde Probleme bitte auf der GitHub-Seite von Hekili Forever unten, niemals den ursprünglichen Autoren von Hekili.\n\nHekili Forever ist freie Software unter der GNU General Public License Version 3 oder (nach deiner Wahl) jeder späteren Version; der vollständige Text steht in der Datei LICENSE im Addon-Ordner.\n\nWie du einen Fehler meldest, steht im Abschnitt |cFFFFD100Snapshots (Fehlerbehebung)|r.\n\n"
L["Find Hekili Forever updates on GitHub."] = "Updates zu Hekili Forever auf GitHub."
L["Find Hekili Forever updates on CurseForge."] = "Updates zu Hekili Forever auf CurseForge."
L["Report Issue"] = "Problem melden"
L["APL Reference"] = "APL-Referenz"
L["Getting Started"] = "Erste Schritte"
L["This section serves as a quick tutorial and explanation of the addon."] =
    "Dieser Abschnitt ist eine kurze Anleitung und Erklärung des Addons."
L["Welcome to Hekili Forever\n"] = "Willkommen bei Hekili Forever\n"
L["This section is a quick overview of the addon basics. At the end, you will also find answers to a few of the most common questions we get on GitHub. \n\n|cFF00CCFFTaking a couple minutes to read it is highly encouraged to improve your experience!|r\n\n"] =
    "Dieser Abschnitt gibt einen kurzen Überblick über die Grundlagen des Addons. Am Ende findest du auch Antworten auf einige der häufigsten Fragen, die wir auf GitHub bekommen. \n\n|cFF00CCFFNimm dir ein paar Minuten zum Lesen, das lohnt sich!|r\n\n"
L["How To Use Toggles"] = "Schalter nutzen"
L["The addon has several |cFFFFD100Toggles|r available that help you control the type of recommendations you receive while in combat, which can be toggled via hotkeys.  See the |cFFFFD100Toggles|r section for specifics.\n\n|cFFFFD100Damage Cooldowns|r:  Your major DPS cooldowns are assigned to the |cFF00CCFFCooldowns|r toggle.  This allows you to enable/disable these abilities in combat by using a keybind, which can prevent the addon from recommending your important cooldowns in some undesireable scenarios such as: \n• At the end of a dungeon pack\n• During a raid boss invulnerability phase, or right before a bonus damage phase\n\nYou can add/remove abilities from these toggles in the |cFFFFD100Abilities|r or |cFFFFD100Gear and Items|r sections. \n\n|cFF00CCFFLearning to use the Cooldowns toggle while playing can greatly increase your dps!|r\n\n"] =
    "Das Addon bietet mehrere |cFFFFD100Schalter|r, mit denen du per Tastenbelegung steuerst, welche Art von Empfehlungen du im Kampf bekommst. Details findest du im Abschnitt |cFFFFD100Schalter|r.\n\n|cFFFFD100Schadens-Abklingzeiten|r: Deine großen DPS-Abklingzeiten liegen auf dem Schalter |cFF00CCFFAbklingzeiten|r. So kannst du diese Fähigkeiten im Kampf per Tastenbelegung ein- oder ausschalten und verhindern, dass das Addon deine wichtigen Abklingzeiten in ungünstigen Situationen empfiehlt, etwa: \n• am Ende eines Packs im Dungeon\n• während einer Unverwundbarkeitsphase eines Raidbosses oder direkt vor einer Phase mit Bonusschaden\n\nFähigkeiten kannst du diesen Schaltern in den Bereichen |cFFFFD100Fähigkeiten|r oder |cFFFFD100Ausrüstung und Gegenstände|r hinzufügen oder entfernen. \n\n|cFF00CCFFWenn du lernst, den Schalter „Abklingzeiten“ beim Spielen zu nutzen, kann dein DPS deutlich steigen!|r\n\n"
L["Setting up your displays"] = "Anzeigen einrichten"
L["|cFFFFD100Displays|r are where Hekili Forever shows you the recommended spells and items to cast, with the |cFF00CCFFPrimary|r display being your DPS priority. When this options window is open, all displays are visible.\n\n|cFFFFD100Displays|r can be moved by:\n• Clicking and Dragging them\n  - You can move this window out of the way by clicking the |cFFFFD100Hekili Forever %s |rtitle at the very top and dragging it out of the way.\n  - Or, you can type |cFFFFD100/hek move|r to allow displays to be moved, but without opening the options. Type it again to lock the displays.\n• Setting precise X/Y positioning in the |cFFFFD100Displays|r section, on each display's |cFFFFD100Icon|r tab.\n\nBy default, the addon uses |cFFFFD100Automatic|r Mode, which decides whether to do a |cFF00CCFFSingle-Target|r or |cFF00CCFFAoE (Multi-Target)|r rotation based on the number of targets detected. You can enable other types of displays in the |cFFFFD100Toggles|r > |cFFFFD100Display Control|r section. There are also other types of displays you can use, with options to display them separately from your |cFF00CCFFPrimary|r display.\n\nAdditional Displays:\n• |cFF00CCFFCooldowns|r\n• |cFF00CCFFInterrupts|r\n• |cFF00CCFFDefensives|r\n\n"] =
    "In den |cFFFFD100Anzeigen|r zeigt dir Hekili Forever die empfohlenen Zauber und Gegenstände; die Anzeige |cFF00CCFFPrimär|r ist deine DPS-Priorität. Solange dieses Optionsfenster offen ist, sind alle Anzeigen sichtbar.\n\n|cFFFFD100Anzeigen|r verschiebst du so:\n• Anklicken und Ziehen\n  - Dieses Fenster schiebst du beiseite, indem du den Titel |cFFFFD100Hekili Forever %s |rganz oben anklickst und wegziehst.\n  - Oder gib |cFFFFD100/hek move|r ein, um Anzeigen ohne Optionsfenster verschieben zu können. Gib es erneut ein, um die Anzeigen zu sperren.\n• Genaue X/Y-Position im Bereich |cFFFFD100Anzeigen|r, im Reiter |cFFFFD100Symbol|r der jeweiligen Anzeige.\n\nStandardmäßig nutzt das Addon den Modus |cFFFFD100Automatisch|r, der anhand der erkannten Ziele zwischen einer Rotation für |cFF00CCFFEinzelziel|r oder |cFF00CCFFAoE (mehrere Ziele)|r entscheidet. Weitere Anzeigearten aktivierst du unter |cFFFFD100Schalter|r > |cFFFFD100Anzeigesteuerung|r. Es gibt auch weitere Anzeigen, die du getrennt von deiner Anzeige |cFF00CCFFPrimär|r zeigen kannst.\n\nWeitere Anzeigen:\n• |cFF00CCFFAbklingzeiten|r\n• |cFF00CCFFUnterbrechungen|r\n• |cFF00CCFFDefensive|r\n\n"
L["Common questions and problems"] = "Häufige Fragen und Probleme"
L["Top 3 questions/problems\n\n1. My keybinds aren't showing up right\n- |cFF00CCFFThis can happen with macros or stealth bars sometimes. You can manually tell the addon what keybind to use in the|r |cFFFFD100Abilities|r |cFF00CCFFsection. Find the spell from the dropdown and use the|r |cFFFFD100Override Keybind|r |cFF00CCFFbox. Same can be done with trinkets under|r |cFFFFD100Gear and Items|r.\n\n2. I don't recognize this spell! What is it?\n- |cFF00CCFFIt's probably a trinket. You can press |cFFFFD100alt-shift-p|r to pause the addon and hover over the icon to see what it is!|r\n\n3. How do I disable a certain ability or trinket?\n- |cFF00CCFFHead over to |cFFFFD100Abilities|r or |cFFFFD100Gear and Items|r, find it in the dropdown list, and disable it.\n\n|r\nI made it to the bottom but I still have an issue!\n- |cFF00CCFFHead on over to|r |cFFFFD100Snapshots (Troubleshooting)|r |cFF00CCFFfor more detailed instructions."] =
    "Die 3 häufigsten Fragen/Probleme\n\n1. Meine Tastenbelegungen werden falsch angezeigt\n- |cFF00CCFFDas passiert manchmal mit Makros oder Verstohlenheitsleisten. Du kannst dem Addon im Bereich|r |cFFFFD100Fähigkeiten|r |cFF00CCFFvon Hand sagen, welche Taste es zeigen soll. Wähle den Zauber in der Liste und nutze das Feld|r |cFFFFD100Tastenbelegungstext ersetzen|r|cFF00CCFF. Für Schmuckstücke geht das unter|r |cFFFFD100Ausrüstung und Gegenstände|r.\n\n2. Ich kenne diesen Zauber nicht! Was ist das?\n- |cFF00CCFFWahrscheinlich ein Schmuckstück. Drücke |cFFFFD100Alt-Shift-P|r, um das Addon anzuhalten, und fahre mit der Maus über das Symbol, um zu sehen, was es ist!|r\n\n3. Wie deaktiviere ich eine bestimmte Fähigkeit oder ein Schmuckstück?\n- |cFF00CCFFGeh zu |cFFFFD100Fähigkeiten|r oder |cFFFFD100Ausrüstung und Gegenstände|r, wähle es in der Liste und deaktiviere es.\n\n|r\nIch bin unten angekommen und habe immer noch ein Problem!\n- |cFF00CCFFGeh zu|r |cFFFFD100Snapshots (Fehlerbehebung)|r |cFF00CCFFfür ausführlichere Anleitungen."
L["Abilities"] = "Fähigkeiten"
L["Edit specific abilities, such as disabling, assigning to a toggle, overriding the keybind text or icon and more."] =
    "Bearbeite einzelne Fähigkeiten: deaktivieren, einem Schalter zuweisen, Tastenbelegungstext oder Symbol ersetzen und mehr."
L["These options apply to your selected specialization."] =
    "Diese Optionen gelten für deine gewählte Spezialisierung."
L["Gear and Items"] = "Ausrüstung und Gegenstände"
L["Edit specific items, such as disabling, assigning to a toggle, overriding the keybind text and more."] =
    "Bearbeite einzelne Gegenstände: deaktivieren, einem Schalter zuweisen, Tastenbelegungstext ersetzen und mehr."
L["Disable Gear and Items"] = "Ausrüstung und Gegenstände deaktivieren"
L["If checked, no equipped trinkets, weapons, or armor with |cFF00FF00Use:|r effects will be recommended for |cFFFFD100%s|r, regardless of any other options selected below."] =
    "Wenn markiert, werden für |cFFFFD100%s|r keine angelegten Schmuckstücke, Waffen oder Rüstungen mit |cFF00FF00Benutzen:|r-Effekten empfohlen, egal welche Optionen unten gewählt sind."
L["this specialization"] = "diese Spezialisierung"
L["Cooldown Manager"] = "Abklingzeitmanager"
L["Hekili reads the Cooldown Manager to see when your buffs and debuffs are up. Turn a switch off and Hekili ignores that aura's items there. |cffffd100Gold|r: on a bar. |cff808080Grey|r: not on a bar; its switch applies when you add it."] =
    "Hekili liest den Abklingzeitmanager, um zu sehen, wann deine Buffs und Debuffs aktiv sind. Schaltest du einen Schalter aus, ignoriert Hekili dort die Einträge dieser Aura. |cffffd100Gold|r: auf einer Leiste. |cff808080Grau|r: nicht auf einer Leiste; der Schalter gilt, sobald du sie hinzufügst."
L["Hekili tracks your buffs, debuffs and their stacks through the Cooldown Manager. Let Hekili set it up for you for more accurate recommendations; allowing Hekili to manage your cooldown manager will hide its icons, and you can switch back any time."] =
    "Hekili verfolgt deine Buffs, Debuffs und ihre Stapel über den Abklingzeitmanager. Lass Hekili ihn für dich einrichten, um genauere Empfehlungen zu erhalten; verwaltet Hekili deinen Abklingzeitmanager, werden seine Symbole ausgeblendet, und du kannst jederzeit zurückwechseln."
L['Adds a layout "Hekili" that shows every aura Hekili reads, and hides the Cooldown Manager\'s icons and bars. Your own layout is saved first.'] =
    "Fügt ein Layout „Hekili“ hinzu, das jede Aura zeigt, die Hekili liest, und blendet die Symbole und Leisten des Abklingzeitmanagers aus. Dein eigenes Layout wird vorher gesichert."
L['Let Hekili arrange the Cooldown Manager?\n\nA new layout "Hekili" (1 of your 5 layout slots) shows every aura Hekili reads. The Cooldown Manager\'s icons and bars become invisible. Your current layout is saved first: Restore puts it back exactly. A reload is needed to finish. Not available in combat.'] =
    "Abklingzeitmanager von Hekili einrichten lassen?\n\nEin neues Layout „Hekili“ (1 deiner 5 Layout-Plätze) zeigt jede Aura, die Hekili liest. Die Symbole und Leisten des Abklingzeitmanagers werden unsichtbar. Dein aktuelles Layout wird vorher gesichert: Wiederherstellen stellt es genau wieder her. Zum Abschluss ist ein Neuladen nötig. Im Kampf nicht verfügbar."
L["Undo"] = "Rückgängig"
L["Restore my Cooldown Manager"] = "Meinen Abklingzeitmanager wiederherstellen"
L["Puts your own Cooldown Manager layout back: exactly as it was when nothing else changed, else only the Hekili layout is removed."] =
    "Stellt dein eigenes Layout des Abklingzeitmanagers wieder her: genau wie zuvor, wenn sich sonst nichts geändert hat; sonst wird nur das Hekili-Layout entfernt."
L["Changes apply after combat."] = "Änderungen gelten nach dem Kampf."
L["Snapshots (Troubleshooting)"] = "Snapshots (Fehlerbehebung)"
L["Learn how to report an issue with the addon, such as incorrect recommendations or bugs."] =
    "So meldest du ein Problem mit dem Addon, etwa falsche Empfehlungen oder Fehler."
L["Snapshots"] = "Snapshots"
L["Select a Snapshot"] = "Snapshot wählen"
L["Select a Snapshot to export."] = "Wähle einen Snapshot zum Exportieren."
L["No snapshots have been generated."] = "Es wurden noch keine Snapshots erstellt."
L["Take Screenshot"] = "Screenshot machen"
L["If checked, the addon will take a screenshot when you manually create a snapshot.\n\nSubmitting both with your issue tickets will provide useful information for investigation purposes."] =
    "Wenn markiert, macht das Addon einen Screenshot, wenn du von Hand einen Snapshot erstellst.\n\nWenn du beides mit deinem Fehlerbericht einreichst, hilft das bei der Untersuchung."
L["What is a snapshot?"] = "Was ist ein Snapshot?"
L["Snapshots are logs of the addon's decision-making process for a set of recommendations.  If you have questions about -- or disagree with -- the addon's recommendations, reviewing a snapshot can help identify what factors led to the specific recommendations that you saw.\n\nSnapshots only capture a specific point in time, and explain the current recommendation as well as all future recommendations based on icons shown. So if you show 3 icons in the addon, the snapshot will explain the current recommendation and the next 2.\n\nYou can also freeze the addon's recommendations using the |cffffd100Pause|r binding ( |cffffd100%s|r ).  Doing so will freeze the addon's recommendations, allowing you to mouseover the display and see which conditions were met to display those recommendations.  Press Pause again to unfreeze the addon.\n\n"] =
    "Snapshots sind Protokolle, wie das Addon zu einer Reihe von Empfehlungen gekommen ist. Hast du Fragen zu den Empfehlungen des Addons -- oder bist anderer Meinung --, zeigt dir ein Snapshot, welche Faktoren zu genau diesen Empfehlungen geführt haben.\n\nSnapshots halten nur einen bestimmten Zeitpunkt fest und erklären die aktuelle Empfehlung sowie alle folgenden, je nach Zahl der angezeigten Symbole. Zeigst du also 3 Symbole, erklärt der Snapshot die aktuelle Empfehlung und die nächsten 2.\n\nMit der Taste |cffffd100Pause|r ( |cffffd100%s|r ) kannst du die Empfehlungen auch einfrieren. Dann kannst du mit der Maus über die Anzeige fahren und sehen, welche Bedingungen zu diesen Empfehlungen geführt haben. Drücke erneut Pause, um das Addon wieder freizugeben.\n\n"
L["NOT BOUND"] = "NICHT BELEGT"
L["How do I get one?"] = "Wie bekomme ich einen?"
L["|cFFFFD100When should I do it|r\nYou should generate the snapshot when the issue is actively happening. If you look at the recommendations and think \"this seems wrong\", that's when you should do it. Most of the time, issues can be recreated on an enemy in the open world.\n\nFor example, if the issue usually happens 20 seconds into your rotation, then an out-of-combat prepull snapshot isn't going to help the Dev or other community members diagnose and fix the issue.\n\n|cFFFFD100How do I do it|r\nYou can generate a snapshot one of 2 ways:\n• Pressing the snapshot keybind: |cffffd100%s|r\n• Pressing the pause keybind: |cffffd100%s|r\n\n|cFFFFD100Okay I made one, where is it?|r\nThe snapshot can be retrieved by picking it from dropdown list near the top of this window, then copying it from the textbox that appears. Be sure to press |cFFFFD100Ctrl + A|r before copying it so that you get the entire thing. It should be very, very long."] =
    "|cFFFFD100Wann erstelle ich ihn?|r\nErstelle den Snapshot, während das Problem gerade auftritt. Wenn du auf die Empfehlungen schaust und denkst „das sieht falsch aus“, ist der richtige Moment. Meist lassen sich Probleme an einem Gegner in der offenen Welt nachstellen.\n\nTritt das Problem z. B. meist 20 Sekunden nach Rotationsbeginn auf, hilft ein Snapshot vor dem Pull außerhalb des Kampfes weder dem Entwickler noch anderen aus der Community, das Problem zu finden und zu beheben.\n\n|cFFFFD100Wie mache ich das?|r\nEinen Snapshot erstellst du auf eine von 2 Arten:\n• Taste für Snapshot drücken: |cffffd100%s|r\n• Taste für Pause drücken: |cffffd100%s|r\n\n|cFFFFD100Okay, ich habe einen. Wo ist er?|r\nWähle den Snapshot in der Liste oben in diesem Fenster und kopiere ihn aus dem Textfeld, das dann erscheint. Drücke vor dem Kopieren |cFFFFD100STRG+A|r, damit du alles erwischst. Er sollte sehr, sehr lang sein."
L["How to Submit"] = "So reichst du ihn ein"
L["With the Snapshot Data copied to your clipboard, navigate to Pastebin."] =
    "Kopiere die Snapshot-Daten in deine Zwischenablage und öffne Pastebin."
L["Paste the Snapshot Data in the large textbox ( |cFFFFD100CTRL+V|r ), then click |cFFFFD100Create New Paste|r.\n\nCopy the link address from your browser and provide it in a GitHub issue report on the Hekili Forever page."] =
    "Füge die Snapshot-Daten in das große Textfeld ein ( |cFFFFD100STRG+V|r ) und klicke auf |cFFFFD100Create New Paste|r.\n\nKopiere die Link-Adresse aus deinem Browser und gib sie in einem GitHub-Issue auf der Seite von Hekili Forever an."
L["GitHub Issues"] = "GitHub-Issues"
L["Snapshot Data"] = "Snapshot-Daten"
L["Click here and press CTRL+A, CTRL+C to copy the snapshot.\n\nPaste in a text editor to review or upload to Pastebin to support an issue ticket."] =
    "Klicke hier und drücke STRG+A, STRG+C, um den Snapshot zu kopieren.\n\nFüge ihn in einen Texteditor ein, um ihn anzusehen, oder lade ihn auf Pastebin hoch, um einen Fehlerbericht zu ergänzen."
L["|cFF00CCFFClick the textbox above and press |cFFFFD100CTRL+A|r to select ALL text and |cFFFFD100CTRL+C|r to copy it to the clipboard.\n\nWhen pasted to a text file or Pastebin.org, the snapshot should be hundreds or thousands of lines long."] =
    "|cFF00CCFFKlicke in das Textfeld oben und drücke |cFFFFD100STRG+A|r, um ALLEN Text zu markieren, und |cFFFFD100STRG+C|r, um ihn in die Zwischenablage zu kopieren.\n\nIn eine Textdatei oder auf Pastebin.org eingefügt, sollte der Snapshot Hunderte oder Tausende Zeilen lang sein."
L["Unable to decode."] = "Dekodieren nicht möglich."
L["Unable to decompress decoded string."] = "Der dekodierte String lässt sich nicht entpacken."
L["Unable to deserialized decompressed string: %s"] = "Der entpackte String lässt sich nicht deserialisieren: %s"
L["Unable to restore Priority from the provided string."] =
    "Aus dem angegebenen String lässt sich keine Priorität wiederherstellen."
L["This preset is for another specialization."] = "Diese Voreinstellung gehört zu einer anderen Spezialisierung."
L["Attempted to serialize an invalid display (%s)"] = "Versuch, eine ungültige Anzeige zu serialisieren (%s)"
L["No displays selected to export."] = "Keine Anzeigen zum Exportieren gewählt."
L["Unable to restore Style from the provided string."] =
    "Aus dem angegebenen String lässt sich kein Stil wiederherstellen."
L["Line %s: Converted '%s' to '%s' (%sx)."] = "Zeile %s: „%s“ in „%s“ umgewandelt (%sx)."
L["Line %s: Converted '%s' to '%s'."] = "Zeile %s: „%s“ in „%s“ umgewandelt."
L["Line %s: Converted operations in '%s' to '%s'."] = "Zeile %s: Operationen in „%s“ in „%s“ umgewandelt."
L["Line %s: Unclosed '(' in '%s'; split at every comma."] =
    "Zeile %s: Nicht geschlossene „(“ in „%s“; an jedem Komma getrennt."
L["Line %s: Unsupported action '%s'."] = "Zeile %s: Nicht unterstützte Aktion „%s“."
L["Line %s: Unknown window '%s'; entry disabled."] = "Zeile %s: Unbekanntes Fenster „%s“; Eintrag deaktiviert."
L["Line %s: focus=%s is not a tier (a whole number, 1 highest); ignored."] =
    "Zeile %s: focus=%s ist keine Stufe (eine ganze Zahl, 1 am höchsten); ignoriert."
L["Line %s: Hekili cannot compare enemies, so an entry with this target_if is for your current target: %s"] =
    "Zeile %s: Hekili kann Gegner nicht vergleichen, daher gilt ein Eintrag mit diesem target_if für dein aktuelles Ziel: %s"
L["Line %s: Unsupported use_item action [ %s]; entry disabled."] =
    "Zeile %s: Nicht unterstützte use_item-Aktion [ %s]; Eintrag deaktiviert."
L["Line %s: Unable to convert wait_for_cooldown,name=X to wait,sec=cooldown.X.remains; entry disabled."] =
    "Zeile %s: wait_for_cooldown,name=X lässt sich nicht in wait,sec=cooldown.X.remains umwandeln; Eintrag deaktiviert."
L["Line %s: Removed unnecessary expel_harm cooldown check from action entry for jab (%sx)."] =
    "Zeile %s: Unnötige expel_harm-Abklingzeitprüfung aus dem Aktionseintrag für jab entfernt (%sx)."
L["Line %s: Removed unnecessary energy cap check from action entry for fists_of_fury (%sx)."] =
    "Zeile %s: Unnötige Energieobergrenzen-Prüfung aus dem Aktionseintrag für fists_of_fury entfernt (%sx)."
L["Line %s: sequence member '%s' is not an ability; entry disabled."] =
    "Zeile %s: Sequenzmitglied „%s“ ist keine Fähigkeit; Eintrag deaktiviert."
L["Line %s: a sequence needs at least one member; entry disabled."] =
    "Zeile %s: Eine Sequenz braucht mindestens ein Mitglied; Eintrag deaktiviert."
L["The following auras were used in the action list but were not found in the addon database:"] =
    "Folgende Auren werden in der Aktionsliste genutzt, fehlen aber in der Datenbank des Addons:"
L["UNPAUSED"] = "FORTGESETZT"
L["PAUSED"] = "PAUSIERT"
L["Fixed Dual"] = "Doppelt (fest)"
L["Reactive Dual"] = "Doppelt (reaktiv)"
L["SetMode failed:  '%s' is not a valid mode.\nTry |cFFFFD100automatic|r, |cFFFFD100single|r, |cFFFFD100aoe|r, |cFFFFD100dual|r, or |cFFFFD100reactive|r."] =
    "SetMode fehlgeschlagen: '%s' ist kein gültiger Modus.\nVersuch |cFFFFD100automatic|r, |cFFFFD100single|r, |cFFFFD100aoe|r, |cFFFFD100dual|r oder |cFFFFD100reactive|r."
L["Mode: %s"] = "Modus: %s"
L["%s mode activated."] = "Modus %s aktiviert."
L["Invalid state specified. Use 'on' or 'off'."] = "Ungültiger Zustand angegeben. Nutze 'on' oder 'off'."
L["ON"] = "AN"
L["OFF"] = "AUS"
L["%s |cFF00FF00ENABLED|r."] = "%s |cFF00FF00AKTIVIERT|r."
L["%s |cFFFF0000DISABLED|r."] = "%s |cFFFF0000DEAKTIVIERT|r."

-- Hekili/Engine/Content.lua
L["could not load %s (%s)"] = "%s konnte nicht geladen werden (%s)"
L["could not read your class at load; /reload"] = "deine Klasse ließ sich beim Laden nicht lesen; /reload"
L["no Forever pack for %s; install %s"] = "kein Forever-Paket für %s; installiere %s"
L["%s is for content API %s, this Hekili Forever for %s; update the older one"] =
    "%s ist für die Inhalts-API %s, dieses Hekili Forever für %s; aktualisiere das ältere"
L["a content load check failed, so that content may be incomplete: %s"] =
    "eine Ladeprüfung des Inhalts ist fehlgeschlagen, daher ist dieser Inhalt eventuell unvollständig: %s"
L["the condition editor's help for a name was left out: %s"] =
    "die Hilfe des Bedingungseditors zu einem Namen wurde ausgelassen: %s"

-- Hekili/UI/UI.lua
L["Notifications"] = "Benachrichtigungen"
L["Hekili: Notifications"] = "Hekili: Benachrichtigungen"
L["Left-click and hold to move."] = "Linksklick und halten zum Verschieben."
L["Right-click to open Notification panel settings."] =
    "Rechtsklick öffnet die Einstellungen des Benachrichtigungsfelds."
L["Hekili: %s"] = "Hekili: %s"
L["Right-click to open %s display settings."] = "Rechtsklick öffnet die Einstellungen der Anzeige %s."
L["This display is not currently active."] = "Diese Anzeige ist gerade nicht aktiv."
L["Enable"] = "Aktivieren"
L["Auto"] = "Auto"
L["Single"] = "Einzel"
L["Reactive"] = "Reaktiv"
L["|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t Recommend Target Swaps"] =
    "|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t Zielwechsel empfehlen"
L["If checked, the |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t indicator may be displayed which means you should use the ability on a different target."] =
    "Wenn markiert, kann der Indikator |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t erscheinen; dann solltest du die Fähigkeit auf ein anderes Ziel wirken."
L["Recommend Target Swaps: %s"] = "Zielwechsel empfehlen: %s"
L[" |cFF00FF00ENABLED|r."] = " |cFF00FF00AKTIVIERT|r."
L[" |cFFFF0000DISABLED|r."] = " |cFFFF0000DEAKTIVIERT|r."
L["|T967533:0|t Preferred Potion"] = "|T967533:0|t Bevorzugter Trank"
L["Select the potion you would like to use when the |cFFFFD100Potions|r toggle is enabled."] =
    "Wähle den Trank, den du nutzen willst, wenn der Schalter |cFFFFD100Tränke|r aktiv ist."
L["|c%s%s|r %sCD|r %sInt|r %sDef|r"] = "|c%s%s|r %sCD|r %sUnt|r %sDef|r"
L["ST"] = "ST"
L["React"] = "Reakt."
L["|c%s%s|r %sCD|r %smCD|r %sInt|r"] = "|c%s%s|r %sCD|r %skCD|r %sUnt|r"
L["|cFFFFFFFFLeft-click to make quick adjustments.|r"] = "|cFFFFFFFFLinksklick für schnelle Anpassungen.|r"
L["|cFFFFFFFFRight-click to open the options interface.|r"] = "|cFFFFFFFFRechtsklick öffnet die Optionen.|r"
L["Display %s: unknown style '%s', drawn as classic."] =
    "Anzeige %s: unbekannter Stil „%s“, als Klassisch gezeichnet."
L["Hook Criteria"] = "Hook-Kriterien"
L["Time Script"] = "Zeitskript"
L["Action Criteria"] = "Aktionskriterien"

-- Hekili/UI/Styles.lua
L["Display style '%s' targets style API %s, this Hekili Forever has %d; not registered."] =
    "Anzeigestil „%s“ nutzt Stil-API %s, dieses Hekili Forever hat %d; nicht registriert."
L["Display style '%s' not registered: the name is a core display setting."] =
    "Anzeigestil „%s“ nicht registriert: Der Name ist eine Kerneinstellung der Anzeige."

-- Hekili/Integrations/Buttons.lua
L["Button provider '%s' targets button API %s, this Hekili Forever has %d; not registered."] =
    "Schaltflächenanbieter „%s“ nutzt Schaltflächen-API %s, dieses Hekili Forever hat %d; nicht registriert."
L["Button provider '%s' not registered: another provider has that name."] =
    "Schaltflächenanbieter „%s“ nicht registriert: Ein anderer Anbieter hat diesen Namen."

-- Hekili/UI/Styles/Classic.lua
L["Classic"] = "Klassisch"
L["If your primary or queued icons are not square, checking this option will prevent the icon textures from being stretched and distorted, trimming some of the texture instead."] =
    "Sind deine primären oder eingereihten Symbole nicht quadratisch, verhindert diese Option, dass die Symboltexturen gestreckt und verzerrt werden; stattdessen wird ein Teil der Textur abgeschnitten."
L["Border Inside"] = "Rand innen"
L["If enabled, when borders are enabled, the button's border will fit inside the button (instead of around it)."] =
    "Wenn aktiviert und Ränder aktiv sind, liegt der Rand der Taste innen (statt außen herum)."
L["Extend Spiral"] = "Spirale verlängern"
L["If checked, the primary icon's cooldown spiral will continue until the ability should be used."] =
    "Wenn markiert, läuft die Abklingzeit-Spirale des primären Symbols weiter, bis die Fähigkeit genutzt werden soll."
L["Indicator"] = "Indikator"
L["Specify the type of indicator to use when you should wait before casting the ability."] =
    "Lege fest, welcher Indikator erscheint, wenn du mit dem Wirken der Fähigkeit warten sollst."
L["No Indicator"] = "Kein Indikator"
L["Show Icon (Color)"] = "Symbol zeigen (Farbe)"
L["Show Text (Countdown)"] = "Text zeigen (Countdown)"
L["Icon size, shape and the queue's layout."] = "Symbolgröße, -form und Anordnung der Warteschlange."
L["Apply ElvUI Cooldown Style to Queued Icons"] = "ElvUI-Abklingzeitstil für eingereihte Symbole"
L["Queued Icon Size"] = "Größe (Warteschlange)"
L["Select the width of the queued icons."] = "Wähle die Breite der eingereihten Symbole."
L["Select the height of the queued icons."] = "Wähle die Höhe der eingereihten Symbole."
L["Queued Icon Positioning"] = "Position (Warteschlange)"
L["Select the point on the primary icon to which the queued icons will attach."] =
    "Wähle den Punkt am primären Symbol, an dem die eingereihten Symbole ansetzen."
L["Grow Direction"] = "Wuchsrichtung"
L["Select the direction for the icon queue.\n\nThis option generally matches Anchor To selection, but you can specify another direction to make a creative layout."] =
    "Wähle die Richtung der Symbolwarteschlange.\n\nMeist passt sie zu „Verankern an“, du kannst aber eine andere Richtung für ein kreatives Layout wählen."
L["Up"] = "Oben"
L["Down"] = "Unten"
L["Specify the horizontal offset (in pixels) for the queue, in relation to the anchor point on the primary icon for this display.\n\nPositive numbers move the queue to the right, negative numbers move it to the left."] =
    "Lege den horizontalen Versatz (in Pixeln) der Warteschlange relativ zum Ankerpunkt am primären Symbol dieser Anzeige fest.\n\nPositive Werte verschieben die Warteschlange nach rechts, negative nach links."
L["Specify the vertical offset (in pixels) for the queue, in relation to the anchor point on the primary icon for this display.\n\nPositive numbers move the queue up, negative numbers move it down."] =
    "Lege den vertikalen Versatz (in Pixeln) der Warteschlange relativ zum Ankerpunkt am primären Symbol dieser Anzeige fest.\n\nPositive Werte verschieben die Warteschlange nach oben, negative nach unten."
L["Icon Spacing"] = "Symbolabstand"
L["Select the number of pixels between icons in the queue."] =
    "Wähle den Abstand in Pixeln zwischen den Symbolen der Warteschlange."

-- Hekili/UI/Styles/Timeline.lua
L["Show ETA"] = "Restzeit zeigen"
L["Show the seconds until the now and next picks should be used."] =
    "Zeigt die Sekunden, bis die Wahl für „Jetzt“ und „Nächstes“ genutzt werden soll."
L["Format"] = "Format"
L["Tenths of a second, or whole seconds."] = "Zehntelsekunden oder ganze Sekunden."
L["0.1 s"] = "0,1 Sek."
L["Whole seconds"] = "Ganze Sekunden"
L["The diameter of the now circle (a focus ability coming up)."] =
    "Der Durchmesser des Jetzt-Kreises (eine anstehende Fokus-Fähigkeit)."
L["Without Focus"] = "Ohne Fokus"
L["Empty: the now circle holds only focus abilities (gold once ready to press) and the next box what to press. First Recommendation: the earlier layout, what to press in the now circle unless a focus ability is coming up."] =
    "Leer: Der Jetzt-Kreis zeigt nur Fokus-Fähigkeiten (golden, sobald drückbar) und das Nächstes-Feld, was zu drücken ist. Erste Empfehlung: das frühere Layout, im Jetzt-Kreis steht, was zu drücken ist, außer eine Fokus-Fähigkeit steht an."
L["Empty"] = "Leer"
L["First Recommendation"] = "Erste Empfehlung"
L["Pending Ring Color"] = "Ringfarbe (ausstehend)"
L["The now circle's ring while a focus ability counts down (the Timeline tab's Ring Color once it is ready)."] =
    "Der Ring des Jetzt-Kreises, solange eine Fokus-Fähigkeit herunterzählt (sobald sie bereit ist, die Ringfarbe aus dem Reiter „Zeitleiste“)."
L["Ready Look"] = "Bereit-Darstellung"
L["How the now circle shows a focus ability that is ready to press: the ring in the Timeline tab's Ring Color, or a glow in it, or the Gold Ring art (full colour when ready, grey and half faded while pending; fixed-colour art, so the ring colours do not apply to it)."] =
    "Wie der Jetzt-Kreis eine drückbare Fokus-Fähigkeit zeigt: der Ring in der Ringfarbe aus dem Reiter „Zeitleiste“, ein Leuchten darin oder die Grafik „Goldring“ (volle Farbe, wenn bereit, grau und halb ausgeblendet, solange ausstehend; feste Farben, die Ringfarben gelten dafür nicht)."
L["Ring"] = "Ring"
L["Glow"] = "Leuchten"
L["Gold Ring"] = "Goldring"
L["ETA"] = "Restzeit"
L["Sweep"] = "Spirale"
L["Cooldown Sweep"] = "Abklingzeit-Spirale"
L["Extend: the sweep runs until the pick should be used. Cooldown: the ability's own cooldown. Off: none."] =
    "Verlängern: Die Spirale läuft, bis die Wahl genutzt werden soll. Abklingzeit: die Abklingzeit der Fähigkeit selbst. Aus: keine."
L["Extend"] = "Verlängern"
L["Off"] = "Aus"
L["The size of the next box (what to press now)."] = "Die Größe des Nächstes-Felds (was jetzt zu drücken ist)."
L["Frame"] = "Rahmen"
L["None: the colour border (the Border options). Gold Frame: the gold frame art over the icon, in place of the border."] =
    "Keine: der farbige Rand (die Randoptionen). Goldrahmen: die goldene Rahmengrafik über dem Symbol, statt des Rands."
L["Gold Frame"] = "Goldrahmen"
L["Gap"] = "Abstand"
L["The space between the now circle and the next box, and between the next box and the lane."] =
    "Der Abstand zwischen Jetzt-Kreis und Nächstes-Feld sowie zwischen Nächstes-Feld und Spur."
L["Alternatives"] = "Alternativen"
L["Show Alternatives"] = "Alternativen anzeigen"
L["Show what the rotation would pick instead if the gating resource came in lower or higher than expected."] =
    "Zeigt, was die Rotation stattdessen wählen würde, wenn die entscheidende Ressource niedriger oder höher als erwartet ausfällt."
L["Show On"] = "Anzeigen auf"
L["Which cells show their alternatives: the now circle (a focus ability, or the first recommendation when Without Focus is that), the next box, or both."] =
    "Welche Felder ihre Alternativen zeigen: der Jetzt-Kreis (eine Fokus-Fähigkeit oder die erste Empfehlung, wenn „Ohne Fokus“ darauf steht), das Nächstes-Feld oder beide."
L["Both"] = "Beide"
L["Count"] = "Anzahl"
L["How many alternatives each cell shows."] = "Wie viele Alternativen jedes Feld zeigt."
L["The alternatives' icon size."] = "Die Symbolgröße der Alternativen."
L["Spacing"] = "Abstand"
L["The gap between the cell and its alternatives, and between them."] =
    "Der Abstand zwischen dem Feld und seinen Alternativen sowie zwischen den Alternativen."
L["Icon Size"] = "Symbolgröße"
L["The size of the picks on the lane."] = "Die Größe der Symbole auf der Spur."
L["Show the seconds under each pick on the lane."] = "Zeigt die Sekunden unter jedem Symbol auf der Spur."
L["The lane ETA's font size."] = "Schriftgröße der Restzeit auf der Spur."
L["Resource Gate"] = "Ressourcen-Sperre"
L["Mark"] = "Markierung"
L["How a pick short of its resource is marked."] = "Wie ein Symbol markiert wird, dem seine Ressource fehlt."
L["Veil"] = "Schleier"
L["Fade"] = "Verblassen"
L["Corner Mark"] = "Eckmarkierung"
L["Horizon"] = "Horizont"
L["Seconds the lane shows; later picks are hidden."] = "Sekunden, die die Spur zeigt; spätere Symbole sind verborgen."
L["Pixels per Second"] = "Pixel pro Sekunde"
L["How far apart picks one second apart sit."] = "Wie weit Symbole mit einer Sekunde Abstand auseinanderliegen."
L["Direction"] = "Richtung"
L["Which way time runs."] = "Laufrichtung der Zeit."
L["Left to Right"] = "Links nach rechts"
L["Right to Left"] = "Rechts nach links"
L["Rows"] = "Reihen"
L["With two rows, a pick close to the one before it hangs on the second row."] =
    "Mit zwei Reihen hängt ein Symbol, das dicht am vorherigen liegt, in der zweiten Reihe."
L["Row Gap"] = "Reihenabstand"
L["Picks closer than this many pixels to the one before them take the second row."] =
    "Symbole, die näher als so viele Pixel am vorherigen liegen, kommen in die zweite Reihe."
L["The lane's height."] = "Die Höhe der Spur."
L["Opacity"] = "Transparenz"
L["The opacity of the picks on the lane."] = "Die Transparenz der Symbole auf der Spur."
L["Dimmed Opacity"] = "Gedimmte Transparenz"
L["The opacity of the picks after one short of its resource (they may slip)."] =
    "Die Transparenz der Symbole hinter einem Symbol, dem seine Ressource fehlt (sie können sich noch verschieben)."
L["Glide"] = "Gleiten"
L["Seconds a lane pick takes to settle on a new predicted time (0: jump)."] =
    "Sekunden, die ein Symbol auf der Spur braucht, um sich auf einen neuen vorhergesagten Zeitpunkt einzupendeln (0: springen)."
L["Pin out of Combat"] = "Außerhalb des Kampfes fixieren"
L["Out of combat the lane and the countdowns hold still between updates, timed from the first recommendation; in combat they follow the clock."] =
    "Außerhalb des Kampfes bleiben Spur und Countdowns zwischen Aktualisierungen stehen, gemessen ab der ersten Empfehlung; im Kampf folgen sie der Uhr."
L["Timers Out of Combat"] = "Timer außerhalb des Kampfes"
L["Show the cooldown sweeps and the countdown numbers out of combat. Off: the now circle, the next box and the lane show no sweep and no numbers until combat starts."] =
    "Zeigt Abklingzeit-Spiralen und Countdown-Zahlen auch außerhalb des Kampfes. Aus: Jetzt-Kreis, Nächstes-Feld und Spur zeigen bis Kampfbeginn keine Spirale und keine Zahlen."
L["Ruler"] = "Lineal"
L["Ruler: a baseline and a tick each second. Dots or Lines: a dot or a short line each second. Center: one line through the lane."] =
    "Lineal: eine Grundlinie und ein Strich pro Sekunde. Punkte oder Linien: ein Punkt oder eine kurze Linie pro Sekunde. Mitte: eine Linie durch die Spur."
L["Dots"] = "Punkte"
L["Lines"] = "Linien"
L["The ruler's color."] = "Die Farbe des Lineals."
L["Opacity in Combat"] = "Transparenz im Kampf"
L["The ruler's opacity in combat."] = "Die Transparenz des Lineals im Kampf."
L["Opacity out of Combat"] = "Transparenz außerhalb des Kampfes"
L["The ruler's opacity out of combat."] = "Die Transparenz des Lineals außerhalb des Kampfes."
L["Ticks"] = "Striche"
L["A mark each second along the lane (not with the Center style)."] =
    "Eine Markierung pro Sekunde entlang der Spur (nicht beim Stil „Mitte“)."
L["Major Tick Every"] = "Langer Strich alle"
L["Seconds between the taller ticks (the Ruler style)."] =
    "Sekunden zwischen den längeren Strichen (Stil „Lineal“)."
L["Focus"] = "Fokus"
L["Focus Abilities"] = "Fokus-Fähigkeiten"
L["An ability marked focus=N in the priority (a tier, 1 highest) takes the now circle with a countdown when it comes up within the focus horizon; the lowest tier wins, then the soonest."] =
    "Eine Fähigkeit, die in der Priorität mit focus=N markiert ist (eine Stufe, 1 am höchsten), übernimmt mit Countdown den Jetzt-Kreis, wenn sie innerhalb des Fokushorizonts ansteht; die niedrigste Stufe gewinnt, dann die früheste."
L["Focus Horizon"] = "Fokushorizont"
L["Seconds ahead a focus ability takes the now circle (never past the lane's horizon)."] =
    "Wie viele Sekunden im Voraus eine Fokus-Fähigkeit den Jetzt-Kreis übernimmt (nie über den Horizont der Spur hinaus)."
L["Ring Color"] = "Ringfarbe"
L["The now circle's ring when the focus ability is ready to press."] =
    "Der Ring des Jetzt-Kreises, wenn die Fokus-Fähigkeit drückbar ist."
L["The now circle: a focus ability coming up."] = "Der Jetzt-Kreis: eine anstehende Fokus-Fähigkeit."
L["The next box and the alternatives."] = "Das Nächstes-Feld und die Alternativen."
L["The picks on the lane."] = "Die Symbole auf der Spur."
L["The lane's time axis, the ruler and the focus zone."] = "Die Zeitachse der Spur, das Lineal und die Fokuszone."

-- Hekili/Options/SettingsPage.lua
L["Entered in seconds."] = "Angabe in Sekunden."
L["%s |4second:seconds;"] = "%s |4Sekunde:Sekunden;"
L["Entered in percent."] = "Angabe in Prozent."
L["%s%%"] = "%s %%"
L["Entered in combo points."] = "Angabe in Combopunkten."
L["%s |4combo point:combo points;"] = "%s Combo|4punkt:punkte;"
L["Entered in %s."] = "Angabe in %s."
L["%s %s"] = "%s %s"
L["Hekili uses this priority now."] = "Hekili nutzt diese Priorität gerade."
L["Show and change this priority's settings. The Priority drop-down above picks the one Hekili uses."] =
    "Zeigt und ändert die Einstellungen dieser Priorität. Das Auswahlmenü Priorität oben bestimmt, welche Hekili nutzt."
L["Consumables"] = "Verbrauchsgüter"
L["on"] = "an"
L["off"] = "aus"
L["In APL: %s"] = "In der APL: %s"
L["|cffffd100Default:|r %s"] = "|cffffd100Standard:|r %s"
L["Select a priority to change this setting."] = "Wähle eine Priorität, um diese Einstellung zu ändern."
L["%s (changed)"] = "%s (geändert)"
L["Preset"] = "Voreinstellung"
L["A saved set of this specialization's settings. Pick one to use its values; Save keeps your changes in it."] =
    "Ein gespeicherter Satz der Einstellungen dieser Spezialisierung. Wähle einen, um seine Werte zu verwenden; mit Speichern werden deine Änderungen darin gesichert."
L["Save"] = "Speichern"
L["Save your changes as a new preset."] = "Deine Änderungen als neue Voreinstellung speichern."
L["Save your changes in this preset."] = "Deine Änderungen in dieser Voreinstellung speichern."
L["Revert"] = "Verwerfen"
L["Undo your changes: back to this preset's values."] =
    "Deine Änderungen rückgängig machen: zurück zu den Werten dieser Voreinstellung."
L["More preset actions"] = "Weitere Aktionen für Voreinstellungen"
L["Save as New Preset..."] = "Als neue Voreinstellung speichern..."
L["Rename..."] = "Umbenennen..."
L["Delete"] = "Löschen"
L["Import..."] = "Importieren..."
L["The priority Hekili uses for this specialization's recommendations."] =
    "Die Priorität, nach der Hekili für diese Spezialisierung empfiehlt."
L["Show advanced settings"] = "Erweiterte Optionen zeigen"
L["Show each card's advanced settings in orange, below its other settings."] =
    "Zeigt die erweiterten Einstellungen jeder Karte in Orange, unter ihren anderen Einstellungen."
L["This specialization has no advanced settings yet."] =
    "Diese Spezialisierung hat noch keine erweiterten Einstellungen."
L["To switch, tick Active on another specialization's page."] =
    "Zum Wechseln setze auf der Seite einer anderen Spezialisierung das Häkchen bei Aktiv."
L["Disable"] = "Deaktivieren"
L["Open this priority and its action lists."] = "Öffne diese Priorität und ihre Aktionslisten."
L["Settings"] = "Einstellungen"
L["Reset %s to defaults"] = "%s auf Standardwerte zurücksetzen"
L["This priority has no settings of its own."] = "Diese Priorität hat keine eigenen Einstellungen."
L["Priority Preferences"] = "Einstellungen der Priorität"

-- Hekili/Options/SettingsPageView.lua
L["Discard your unsaved changes and use %s?"] = "Ungespeicherte Änderungen verwerfen und %s verwenden?"
L["Name the new preset:"] = "Name der neuen Voreinstellung:"
L["Rename %s to:"] = "%s umbenennen in:"
L["Delete the preset %s? Your current settings stay."] =
    "Die Voreinstellung %s löschen? Deine aktuellen Einstellungen bleiben erhalten."
L["Copy this text to share the preset (Ctrl+C):"] = "Kopiere diesen Text, um die Voreinstellung zu teilen (Strg+C):"
L["Paste a preset's text (Ctrl+V):"] = "Füge den Text einer Voreinstellung ein (Strg+V):"
L["Imported the preset %s; dropped values of unknown settings or of the wrong type: %d."] =
    "Voreinstellung %s importiert; verworfene Werte unbekannter Einstellungen oder des falschen Typs: %d."
L["Imported the preset %s."] = "Voreinstellung %s importiert."

-- Hekili/Options/AplInput.lua
L["Use Defensive Items"] = "Defensive Gegenstände benutzen"
L["Items"] = "Gegenstände"
L["Auras"] = "Auren"
L["Set in the action list %s, entry %d."] = "Gesetzt in der Aktionsliste %s, Eintrag %d."
L["Racial"] = "Volk"
L["Edit Priority"] = "Priorität bearbeiten"
L["Edit Entry"] = "Eintrag bearbeiten"
L["Edit Conditions"] = "Bedingungen bearbeiten"
L["Edit Conditions…"] = "Bedingungen bearbeiten…"
L["Accept"] = "Annehmen"
L["Read-only in combat."] = "Im Kampf schreibgeschützt."
L["Fix %d |4error:errors; to accept."] = "Behebe %d |4Fehler:Fehler;, um anzunehmen."
L["%d |4Error:Errors;"] = "%d |4Fehler:Fehler;"
L["%d |4Warning:Warnings;"] = "%d |4Warnung:Warnungen;"
L["Valid"] = "Gültig"
L["Changed"] = "Geändert"
L["Checks"] = "Prüfungen"
L["Issues"] = "Probleme"
L["No issues"] = "Keine Probleme"
L["Modifiers"] = "Modifikatoren"
L["Name"] = "Name"
L["Add Check"] = "Prüfung hinzufügen"
L["Add Group"] = "Gruppe hinzufügen"
L["Move Up"] = "Nach oben"
L["Move Down"] = "Nach unten"
L["Move out of Group"] = "Aus der Gruppe verschieben"
L["Move into Group"] = "In Gruppe verschieben"
L["Reverse This Group"] = "Diese Gruppe umkehren"
L["automatic group"] = "automatische Gruppe"
L["Duplicate"] = "Duplizieren"
L["Fix"] = "Beheben"
L["Value Only"] = "Nur der Wert"
L["Result"] = "Ergebnis"
L["Resource"] = "Ressource"
L["The whole condition"] = "Die gesamte Bedingung"
L["This check is true."] = "Diese Prüfung ist wahr."
L["This check is false."] = "Diese Prüfung ist falsch."
L["This group is true."] = "Diese Gruppe ist wahr."
L["This group is false."] = "Diese Gruppe ist falsch."
L["The whole condition is true."] = "Die gesamte Bedingung ist wahr."
L["The whole condition is false."] = "Die gesamte Bedingung ist falsch."
L["%s: %s."] = "Aktueller Wert von „%s“: %s."
L["Your %s: %s."] = "Dein Wert für %s: %s."
L["It must be more than %s."] = "Nötig ist mehr als %s."
L["It must be at least %s."] = "Nötig ist mindestens %s."
L["It must be less than %s."] = "Nötig ist weniger als %s."
L["It must be at most %s."] = "Nötig ist höchstens %s."
L["It must be %s."] = "Nötig ist %s."
L["It must not be %s."] = "Nötig ist ein anderer Wert als %s."
L["Not is on: it turns the answer around."] = "„Nicht“ ist aktiv und kehrt das Ergebnis um."
L["All of its checks are true."] = "Alle ihre Prüfungen sind wahr."
L["None of its checks is true."] = "Keine ihrer Prüfungen ist wahr."
L["These are true:"] = "Diese sind wahr:"
L["These are false:"] = "Diese sind falsch:"
L["These are not known:"] = "Diese sind nicht bekannt:"
L["Group %d"] = "Gruppe %d"
L["Unknown: %s"] = "Unbekannt: %s"
L["the text has an error"] = "der Text enthält einen Fehler"
L["a check has an error"] = "eine Prüfung enthält einen Fehler"
L["no value right now"] = "derzeit kein Wert"
L["sec"] = "Sek."
L["It is the first in its group."] = "Das ist der erste Eintrag der Gruppe."
L["It is the last in its group."] = "Das ist der letzte Eintrag der Gruppe."
L["It is in the outermost group."] = "Der Eintrag liegt in der äußersten Gruppe."
L["There is no other group."] = "Es gibt keine andere Gruppe."
L["There is no check yet."] = "Es gibt noch keine Prüfung."
L["Yes"] = "Ja"
L["No"] = "Nein"
L["Search"] = "Suche"
L["No matches"] = "Keine Treffer"
L["Nothing to search."] = "Nichts zu durchsuchen."
L["Not in the list: %s. Kept as written."] = "Nicht in der Liste: %s. Bleibt wie geschrieben."
L["Pick one first."] = "Wähle zuerst etwas aus."
L["Back"] = "Zurück"
L["See also"] = "Siehe auch"
L["Select"] = "Auswählen"
L["Click to select. Drag to move."] = "Klicken zum Auswählen. Ziehen zum Verschieben."
L["Not kept: %s"] = "Nicht übernommen: %s"
L["Move to Action List"] = "In Aktionsliste verschieben"
L["New Action List…"] = "Neue Aktionsliste…"
L["never runs"] = "läuft nie"
L["The entry may still be shown for another enemy, as a target swap."] =
    "Der Eintrag kann trotzdem für einen anderen Gegner angezeigt werden, als Zielwechsel."
L["Action Result"] = "Ergebnis der Aktion"
L["Label Result"] = "Ergebnis des Etiketts"
L["Icon Result"] = "Ergebnis des Symbols"
L["Add Modifier"] = "Modifikator hinzufügen"
L["All"] = "Alle"
L["Remove"] = "Entfernen"
L["Not set"] = "Nicht festgelegt"
L["Click for more."] = "Klicken für mehr."
L["Remove. Also clears %s."] = "Entfernen. Löscht auch: %s."
L["Entries"] = "Einträge"
L["Entry Summary"] = "Eintragsübersicht"
L["Add Entry Below"] = "Eintrag darunter hinzufügen"
L["Duplicate Entry"] = "Eintrag duplizieren"
L["Delete Entry"] = "Eintrag löschen"
L["Enable or Disable"] = "Aktivieren oder deaktivieren"
L["(empty list)"] = "(leere Liste)"
L["New Action List"] = "Neue Aktionsliste"
L["Line %d"] = "Zeile %d"
L["Create and Move"] = "Erstellen und verschieben"
L["Restart Sequence"] = "Sequenz neu starten"
L["Sequence"] = "Sequenz"
L["Add Call in %s"] = "Aufruf in %s hinzufügen"
L["Remove Action List %s?"] = "Aktionsliste %s entfernen?"
L["Remove Action List"] = "Aktionsliste entfernen"
L["The action lists default and precombat cannot be removed."] =
    "Die Aktionslisten default und precombat lassen sich nicht entfernen."
L["Removing this action list deletes its entries (%d)."] = "Mit der Aktionsliste werden ihre Einträge gelöscht (%d)."
L["Called from %s."] = "Aufgerufen von: %s."
L["Deleting its last entry removes this action list. Called from %s."] =
    "Mit dem Löschen des letzten Eintrags verschwindet diese Aktionsliste. Aufgerufen von: %s."
L["Moving its last entry removes this action list. Called from %s."] =
    "Mit dem Verschieben des letzten Eintrags verschwindet diese Aktionsliste. Aufgerufen von: %s."
L["Call Instead"] = "Stattdessen aufrufen"
L["Change Calls"] = "Aufrufe ändern"
L["Delete Calls"] = "Aufrufe löschen"
L["Delete Calls also removes: %s."] = "„Aufrufe löschen“ entfernt auch: %s."
L["Accept removes the comment in %s."] = "Annehmen entfernt den Kommentar in: %s."
L["The comment in %s is gone."] = "Der Kommentar in %s ist weg."
L["The comment in line %d is gone."] = "Der Kommentar in Zeile %d ist weg."
L["No ability"] = "Keine Fähigkeit"
L["and %d more"] = "und %d weitere"
L["The action list %s has no entries, so the text leaves it out."] =
    "Die Aktionsliste %s hat keine Einträge und fehlt deshalb im Text."
L["Built-in priority. Updates replace your changes; copy it to keep them."] =
    "Integrierte Priorität. Updates ersetzen deine Änderungen; kopiere sie, um sie zu behalten."
L["No description for this name yet."] = "Für diesen Namen gibt es noch keine Beschreibung."
L["For %s, write target.health.pct<=%d, not <%d: when it becomes usable, Hekili can read exactly %d."] =
    "Schreibe für %s target.health.pct<=%d, nicht <%d: Wird die Fähigkeit verwendbar, kann Hekili genau %d lesen."
L["Used in %d |4entry:entries;."] = "In %d |4Eintrag:Einträgen; verwendet."
L["Not used yet."] = "Noch nicht verwendet."

-- Hekili/Options/EntryTab.lua
L["This entry gave an error in play: %s"] = "Dieser Eintrag hat im Spiel einen Fehler ausgelöst: %s"
L["This entry is no longer in the priority. Nothing was changed."] =
    "Dieser Eintrag ist nicht mehr in der Priorität. Es wurde nichts geändert."

-- Hekili/Options/PriorityTab.lua
L["Changes not imported yet. Press Import to use them."] =
    "Änderungen noch nicht importiert. Klicke auf Importieren, um sie anzuwenden."
L["This text differs from your action lists. Import replaces them."] =
    "Dieser Text weicht von deinen Aktionslisten ab. Importieren ersetzt sie."
L["Editing your action lists, not the Source text."] = "Du bearbeitest deine Aktionslisten, nicht den Quelltext."
L["Edit Source Text Instead"] = "Stattdessen Quelltext bearbeiten"
L["Your changes in this window will be lost."] = "Deine Änderungen in diesem Fenster gehen verloren."
L["Discard Changes"] = "Änderungen verwerfen"
L["Replace the Source text?"] = "Quelltext ersetzen?"
L["The Source text has changes that are not in your action lists. They will be lost."] =
    "Der Quelltext enthält Änderungen, die nicht in deinen Aktionslisten stehen. Sie gehen verloren."
L["Replace"] = "Ersetzen"
L["This priority is not the one you opened any more. Nothing was changed."] =
    "Diese Priorität ist nicht mehr die, die du geöffnet hast. Es wurde nichts geändert."
L["Edit this priority's action lists. Accept puts them into the Source text; Import puts that to use."] =
    "Bearbeite die Aktionslisten dieser Priorität. Annehmen schreibt sie in den Quelltext, Importieren wendet ihn an."

-- Hekili/Options/CdmPanelView.lua
L["In combat"] = "Im Kampf"
L["Checking layout"] = "Layout wird geprüft"
L["Reload pending"] = "Neuladen ausstehend"
L["Managed by Hekili"] = "Von Hekili verwaltet"
L["Your layout"] = "Dein Layout"
L["On a bar"] = "Auf einer Leiste"
L["Not on a bar"] = "Auf keiner Leiste"
L["Layout"] = "Layout"
L["Auras Hekili reads"] = "Auren, die Hekili liest"
L["Turn one off and Hekili ignores it."] = "Schalte eine aus, und Hekili ignoriert sie."
L["Search auras"] = "Auren suchen"
L["%d of %d read by Hekili"] = "Hekili liest %d von %d"
L["|cffffd100Gold|r: on a bar   |cffa19d92Grey|r: not on a bar"] =
    "|cffffd100Gold|r: auf einer Leiste   |cffa19d92Grau|r: auf keiner Leiste"
L["No aura matches."] = "Keine Aura passt."

-- Hekili/Integrations/Recommendations.lua
L["A recommendation listener for the %s display was not registered: %d listeners with a display are registered already."] =
    "Ein Empfehlungs-Listener für die Anzeige %s wurde nicht registriert: %d Listener mit einer Anzeige sind bereits registriert."

-- Hekili/Engine/Sim/Scripts.lua
L["an entry in the priority %s (%s, entry %d) has a condition that gives an error. It is skipped while it does. Open the entry to see the error."] =
    "ein Eintrag der Priorität %s (%s, Eintrag %d) hat eine Bedingung, die einen Fehler ergibt. Solange das so ist, wird er übersprungen. Öffne den Eintrag, um den Fehler zu sehen."
L["This priority compares %s with %d exact values; Hekili can watch %d. Those conditions use the nearest 1%% instead."] =
    "Diese Priorität vergleicht %s mit %d exakten Werten; Hekili kann %d beobachten. Diese Bedingungen nutzen stattdessen den nächstgelegenen 1-%%-Schritt."
L["Priority '%s' list '%s' line %d reads the window '%s', which this priority does not declare, so that window reads as closed and the line may never fire, or fire differently. If this is a copy of a built-in priority, copy it again."] =
    "Priorität '%s', Liste '%s', Zeile %d liest das Fenster '%s', das diese Priorität nicht deklariert. Daher gilt dieses Fenster als geschlossen, und die Zeile greift vielleicht nie oder anders. Ist dies eine Kopie einer eingebauten Priorität, kopiere sie erneut."
L["Priority %s, list %s, line %d reads your health without health.known first. While Hekili cannot read your health it counts as full, so this line can show when it should not: start its condition with health.known&."] =
    "Priorität %s, Liste %s, Zeile %d liest deine Gesundheit ohne vorangestelltes health.known. Solange Hekili deine Gesundheit nicht lesen kann, gilt sie als voll, daher kann diese Zeile erscheinen, wenn sie es nicht sollte: Beginne ihre Bedingung mit health.known&."

-- Hekili/Engine/Sim/Core.lua
L["|cFFFF0000WARNING|r: This version of Hekili Forever is for a newer WoW Forever client; you should reinstall for %s."] =
    "|cFFFF0000WARNUNG|r: Diese Version von Hekili Forever ist für einen neueren Client von WoW Forever; installiere neu für %s."

-- No longer used (the English changed or went away): reuse or delete
L["Now: %s"] = "Jetzt: %s"
L["%s: once health is under (%%)"] = "%s: sobald die Gesundheit darunter fällt (%%)"
L["The priority shows %s in the Defensives display once your health is under this percentage (Hekili reads it in 1%% steps), and only while Hekili can read your health in combat."] =
    "Die Priorität zeigt %s in der Anzeige „Defensive“, sobald deine Gesundheit unter diesen Prozentsatz fällt (Hekili liest sie in 1-%%-Schritten), und nur, solange Hekili deine Gesundheit im Kampf lesen kann."
L["Specify the time, in seconds, as a number or as an expression that evaluates to a number.\nDefault is |cFFFFD1000.5|r.  An example expression would be |cFFFFD100energy.time_to_max|r."] =
    "Gib die Zeit in Sekunden an, als Zahl oder als Ausdruck, der eine Zahl ergibt.\nStandard ist |cFFFFD1000.5|r. Ein Beispielausdruck wäre |cFFFFD100energy.time_to_max|r."
