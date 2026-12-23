-- Locales/itIT.lua
-- Italian (itIT) translation of Hekili Forever (Hekili). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili", "itIT")
if not L then
    return
end

-- Hekili/UI/MultilineEditor.lua
L["Values"] = "Valori"
L["Usage: %s"] = "Uso: %s"

-- Hekili/Engine/Sim/State.lua
L["%s placed on hold until end of combat."] = "%s messo in pausa fino alla fine del combattimento."
L["%s placed on hold."] = "%s messo in pausa."
L["%s hold removed."] = "Pausa di %s rimossa."

-- Hekili/Engine/Sim/Events.lua
L["%s does not have any Hekili Forever modules loaded (yet).\nWatch for updates."] =
    "%s non ha ancora nessun modulo di Hekili Forever caricato.\nControlla gli aggiornamenti."
L["Hekili Forever is designed for level %s content.\nIt may not work as expected below level %s."] =
    "Hekili Forever è pensato per contenuti di livello %s.\nSotto il livello %s potrebbe non funzionare come previsto."

-- Hekili/Engine/Schema/Spec/Abilities.lua
-- L["R%d"] = ""
L["Interrupts"] = "Interruzioni"
L["Cooldowns"] = "Cooldown"
L["Defensives"] = "Difese"

-- Hekili/Engine/Schema/Spec/Packs.lua
L["The %s priority was retired; a spec that used it now runs %s."] =
    "La priorità %s è stata ritirata; una specializzazione che la usava ora usa %s."
L["The |cFFFFD100%s|r priority was updated."] = "La priorità |cFFFFD100%s|r è stata aggiornata."
L["The |cFFFFD100%s|r and |cFFFFD100%s|r priorities were updated."] =
    "Le priorità |cFFFFD100%s|r e |cFFFFD100%s|r sono state aggiornate."
L["The %s, and |cFFFFD100%s|r priorities were updated."] = "Le priorità %s e |cFFFFD100%s|r sono state aggiornate."
L["The |cFFFFD100%s|r priority was reverted."] = "La priorità |cFFFFD100%s|r è stata ripristinata."
L["The |cFFFFD100%s|r and |cFFFFD100%s|r priorities were reverted."] =
    "Le priorità |cFFFFD100%s|r e |cFFFFD100%s|r sono state ripristinate."
L["The %s, and |cFFFFD100%s|r priorities were reverted."] = "Le priorità %s e |cFFFFD100%s|r sono state ripristinate."
L["Default"] = "Predefinita"
L["Enter a name."] = "Inserisci un nome."
L["That name is already taken."] = "Questo nome è già in uso."
L["No specialization."] = "Nessuna specializzazione."
L["No such preset."] = "Questa preimpostazione non esiste."
L["This preset was made by a newer Hekili; update Hekili to import it."] =
    "Questa preimpostazione è stata creata da una versione più recente di Hekili; aggiorna Hekili per importarla."
L["This is not a preset."] = "Questa non è una preimpostazione."
L["This preset cannot be upgraded yet."] = "Questa preimpostazione non può ancora essere aggiornata."
L["Imported"] = "Importata"
L["A built-in preset is now named %s; your preset of that name is now %s."] =
    "Una preimpostazione integrata ora si chiama %s; la tua preimpostazione con quel nome ora si chiama %s."

-- Hekili/Engine/Schema/Spec/Activation.lua
L["%s: the |cFFFFD100%s|r priority, picked for you."] = "%s: la priorità |cFFFFD100%s|r, scelta per te."
L["%s, picked for you."] = "%s, scelta per te."

-- Hekili/Engine/Schema/Shared.lua
L["%s Threshold"] = "Soglia di %s"
L["%s Threshold (%s)"] = "Soglia di %s (%s)"
L["Recommend %s in the Defensives display when your health falls below this percent while in %s."] =
    "Consiglia %s nella visualizzazione Difese quando la tua salute scende sotto questa percentuale in %s."
L["Recommend %s in the Defensives display when your health falls below this percent."] =
    "Consiglia %s nella visualizzazione Difese quando la tua salute scende sotto questa percentuale."
L["Hekili reads your health in whole percents, and only while the game shows it in combat."] =
    "Hekili legge la tua salute in percentuali intere, e solo finché il gioco la mostra in combattimento."

-- Hekili/Engine/Schema/Threat.lua
L["Threat"] = "Minaccia"
L["Who your enemies attack, and how close you are to being attacked."] =
    "Chi attaccano i tuoi nemici, e quanto sei vicino a essere attaccato."
L["Threat Level"] = "Livello di minaccia"
L["How your threat stands on your target, from 0 to 3. At 3 it attacks you and will go on."] =
    "La tua minaccia sul bersaglio, da 0 a 3. A 3 ti attacca e continuerà a farlo."
L["Target Attacks You"] = "Il bersaglio ti attacca"
L["Yes while your target attacks you."] = "Sì finché il tuo bersaglio ti attacca."
L["Your target attacks you"] = "Il tuo bersaglio ti attacca"
L["Your target does not attack you"] = "Il tuo bersaglio non ti attacca"
L["Target Attacks Someone Else"] = "Il bersaglio attacca altri"
L["Yes while your target attacks someone else."] = "Sì finché il tuo bersaglio attacca qualcun altro."
L["Your target attacks someone else"] = "Il tuo bersaglio attacca qualcun altro"
L["Your target does not attack someone else"] = "Il tuo bersaglio non attacca qualcun altro"
L["Enemies on Others"] = "Nemici su altri"
L["How many enemies attack someone else."] = "Quanti nemici attaccano qualcun altro."

-- Hekili/Engine/Schema/AplDocs.lua
L["%s is more than %s"] = "%s è maggiore di %s"
L["%s is at least %s"] = "%s è almeno %s"
L["%s is less than %s"] = "%s è minore di %s"
L["%s is at most %s"] = "%s è al massimo %s"
L["%s is %s"] = "%s è %s"
L["%s is not %s"] = "%s non è %s"
L["%s is true"] = "%s è vero"
L["%s is false"] = "%s è falso"
L["%s: %s is more than %s"] = "%s: %s è maggiore di %s"
L["%s: %s is at least %s"] = "%s: %s è almeno %s"
L["%s: %s is less than %s"] = "%s: %s è minore di %s"
L["%s: %s is at most %s"] = "%s: %s è al massimo %s"
L["%s: %s is %s"] = "%s: %s è %s"
L["%s: %s is not %s"] = "%s: %s non è %s"
L["%s is on"] = "%s: attivato"
L["%s is off"] = "%s: disattivato"
L["You have more than %2$s %1$s"] = "Hai più di %2$s %1$s"
L["You have at least %2$s %1$s"] = "Hai almeno %2$s %1$s"
L["You have less than %2$s %1$s"] = "Hai meno di %2$s %1$s"
L["You have at most %2$s %1$s"] = "Hai al massimo %2$s %1$s"
L["You have exactly %2$s %1$s"] = "Hai esattamente %2$s %1$s"
L["You do not have exactly %2$s %1$s"] = "Non hai esattamente %2$s %1$s"
L["%s has more than %s |4stack:stacks;"] = "%s ha più di %s |4accumulo:accumuli;"
L["%s has at least %s |4stack:stacks;"] = "%s ha almeno %s |4accumulo:accumuli;"
L["%s has less than %s |4stack:stacks;"] = "%s ha meno di %s |4accumulo:accumuli;"
L["%s has at most %s |4stack:stacks;"] = "%s ha al massimo %s |4accumulo:accumuli;"
L["%s has exactly %s |4stack:stacks;"] = "%s ha esattamente %s |4accumulo:accumuli;"
L["%s does not have exactly %s |4stack:stacks;"] = "%s non ha esattamente %s |4accumulo:accumuli;"
L["%s has more than %s |4stack:stacks; on your target"] = "%s ha più di %s |4accumulo:accumuli; sul tuo bersaglio"
L["%s has at least %s |4stack:stacks; on your target"] = "%s ha almeno %s |4accumulo:accumuli; sul tuo bersaglio"
L["%s has less than %s |4stack:stacks; on your target"] = "%s ha meno di %s |4accumulo:accumuli; sul tuo bersaglio"
L["%s has at most %s |4stack:stacks; on your target"] = "%s ha al massimo %s |4accumulo:accumuli; sul tuo bersaglio"
L["%s has exactly %s |4stack:stacks; on your target"] = "%s ha esattamente %s |4accumulo:accumuli; sul tuo bersaglio"
L["%s does not have exactly %s |4stack:stacks; on your target"] =
    "%s non ha esattamente %s |4accumulo:accumuli; sul tuo bersaglio"
L["%s has more than %s left"] = "A %s restano più di %s"
L["%s has at least %s left"] = "A %s restano almeno %s"
L["%s has less than %s left"] = "A %s restano meno di %s"
L["%s has at most %s left"] = "A %s restano al massimo %s"
L["%s has exactly %s left"] = "A %s restano esattamente %s"
L["%s does not have exactly %s left"] = "A %s non restano esattamente %s"
L["%s has more than %s left on your target"] = "A %s restano più di %s sul tuo bersaglio"
L["%s has at least %s left on your target"] = "A %s restano almeno %s sul tuo bersaglio"
L["%s has less than %s left on your target"] = "A %s restano meno di %s sul tuo bersaglio"
L["%s has at most %s left on your target"] = "A %s restano al massimo %s sul tuo bersaglio"
L["%s has exactly %s left on your target"] = "A %s restano esattamente %s sul tuo bersaglio"
L["%s does not have exactly %s left on your target"] = "A %s non restano esattamente %s sul tuo bersaglio"
L["%s is ready in more than %s"] = "%s è disponibile tra più di %s"
L["%s is ready in %s or more"] = "%s è disponibile tra almeno %s"
L["%s is ready in less than %s"] = "%s è disponibile tra meno di %s"
L["%s is ready in %s or less"] = "%s è disponibile tra al massimo %s"
L["%s is ready in exactly %s"] = "%s è disponibile tra esattamente %s"
L["%s is not ready in exactly %s"] = "%s non è disponibile tra esattamente %s"
L["The cooldown of %s is longer than %s"] = "Il cooldown di %s dura più di %s"
L["The cooldown of %s is %s or longer"] = "Il cooldown di %s dura almeno %s"
L["The cooldown of %s is shorter than %s"] = "Il cooldown di %s dura meno di %s"
L["The cooldown of %s is %s or shorter"] = "Il cooldown di %s dura al massimo %s"
L["The cooldown of %s is exactly %s"] = "Il cooldown di %s dura esattamente %s"
L["The cooldown of %s is not exactly %s"] = "Il cooldown di %s non dura esattamente %s"
L["%s takes more than %s to cast"] = "%s richiede più di %s di lancio"
L["%s takes at least %s to cast"] = "%s richiede almeno %s di lancio"
L["%s takes less than %s to cast"] = "%s richiede meno di %s di lancio"
L["%s takes at most %s to cast"] = "%s richiede al massimo %s di lancio"
L["%s takes exactly %s to cast"] = "%s richiede esattamente %s di lancio"
L["%s does not take exactly %s to cast"] = "%s non richiede esattamente %s di lancio"
L["You last used %s more than %s ago"] = "Ultimo uso di %s: più di %s fa"
L["You last used %s at least %s ago"] = "Ultimo uso di %s: almeno %s fa"
L["You last used %s less than %s ago"] = "Ultimo uso di %s: meno di %s fa"
L["You last used %s at most %s ago"] = "Ultimo uso di %s: al massimo %s fa"
L["You last used %s exactly %s ago"] = "Ultimo uso di %s: esattamente %s fa"
L["You did not last use %s exactly %s ago"] = "Ultimo uso di %s: non esattamente %s fa"
L["The talent %s has more than %s |4rank:ranks;"] = "Il talento %s ha più di %s |4grado:gradi;"
L["The talent %s has at least %s |4rank:ranks;"] = "Il talento %s ha almeno %s |4grado:gradi;"
L["The talent %s has less than %s |4rank:ranks;"] = "Il talento %s ha meno di %s |4grado:gradi;"
L["The talent %s has at most %s |4rank:ranks;"] = "Il talento %s ha al massimo %s |4grado:gradi;"
L["The talent %s has exactly %s |4rank:ranks;"] = "Il talento %s ha esattamente %s |4grado:gradi;"
L["The talent %s does not have exactly %s |4rank:ranks;"] = "Il talento %s non ha esattamente %s |4grado:gradi;"
L["%s is on more than %s |4enemy:enemies;"] = "%s è su più di %s |4nemico:nemici;"
L["%s is on at least %s |4enemy:enemies;"] = "%s è su almeno %s |4nemico:nemici;"
L["%s is on less than %s |4enemy:enemies;"] = "%s è su meno di %s |4nemico:nemici;"
L["%s is on at most %s |4enemy:enemies;"] = "%s è su al massimo %s |4nemico:nemici;"
L["%s is on exactly %s |4enemy:enemies;"] = "%s è su esattamente %s |4nemico:nemici;"
L["%s is not on exactly %s |4enemy:enemies;"] = "%s non è su esattamente %s |4nemico:nemici;"
L["You face more than %s |4enemy:enemies;"] = "Affronti più di %s |4nemico:nemici;"
L["You face at least %s |4enemy:enemies;"] = "Affronti almeno %s |4nemico:nemici;"
L["You face less than %s |4enemy:enemies;"] = "Affronti meno di %s |4nemico:nemici;"
L["You face at most %s |4enemy:enemies;"] = "Affronti al massimo %s |4nemico:nemici;"
L["You face exactly %s |4enemy:enemies;"] = "Affronti esattamente %s |4nemico:nemici;"
L["You do not face exactly %s |4enemy:enemies;"] = "Non affronti esattamente %s |4nemico:nemici;"
L["The fight ends in more than %s"] = "Il combattimento finisce tra più di %s"
L["The fight ends in %s or more"] = "Il combattimento finisce tra almeno %s"
L["The fight ends in less than %s"] = "Il combattimento finisce tra meno di %s"
L["The fight ends in %s or less"] = "Il combattimento finisce tra al massimo %s"
L["The fight ends in exactly %s"] = "Il combattimento finisce tra esattamente %s"
L["The fight does not end in exactly %s"] = "Il combattimento non finisce tra esattamente %s"
L["You have been in combat for more than %s"] = "Sei in combattimento da più di %s"
L["You have been in combat for %s or more"] = "Sei in combattimento da almeno %s"
L["You have been in combat for less than %s"] = "Sei in combattimento da meno di %s"
L["You have been in combat for %s or less"] = "Sei in combattimento da al massimo %s"
L["You have been in combat for exactly %s"] = "Sei in combattimento da esattamente %s"
L["You have not been in combat for exactly %s"] = "Non sei in combattimento da esattamente %s"
L["The global cooldown ends in more than %s"] = "Il cooldown globale finisce tra più di %s"
L["The global cooldown ends in %s or more"] = "Il cooldown globale finisce tra almeno %s"
L["The global cooldown ends in less than %s"] = "Il cooldown globale finisce tra meno di %s"
L["The global cooldown ends in %s or less"] = "Il cooldown globale finisce tra al massimo %s"
L["The global cooldown ends in exactly %s"] = "Il cooldown globale finisce tra esattamente %s"
L["The global cooldown does not end in exactly %s"] = "Il cooldown globale non finisce tra esattamente %s"
L["Your target dies in more than %s"] = "Il tuo bersaglio muore tra più di %s"
L["Your target dies in %s or more"] = "Il tuo bersaglio muore tra almeno %s"
L["Your target dies in less than %s"] = "Il tuo bersaglio muore tra meno di %s"
L["Your target dies in %s or less"] = "Il tuo bersaglio muore tra al massimo %s"
L["Your target dies in exactly %s"] = "Il tuo bersaglio muore tra esattamente %s"
L["Your target does not die in exactly %s"] = "Il tuo bersaglio non muore tra esattamente %s"
L["%s is up"] = "Hai %s"
L["%s is not up"] = "Non hai %s"
L["%s is on your target"] = "Il tuo bersaglio ha %s"
L["%s is not on your target"] = "Il tuo bersaglio non ha %s"
L["%s is off cooldown"] = "%s non è in cooldown"
L["%s is on cooldown"] = "%s è in cooldown"
L["You know %s"] = "Conosci %s"
L["You do not know %s"] = "Non conosci %s"
L["You have %s"] = "Hai %s"
L["You do not have %s"] = "Non hai %s"
L["The window %s is closed"] = "La finestra %s è chiusa"
L["The window %s is open"] = "La finestra %s è aperta"
L["Your pet is out"] = "Il tuo pet è con te"
L["Your pet is not out"] = "Il tuo pet non è con te"
L["%s is out"] = "%s è con te"
L["%s is not out"] = "%s non è con te"
L["Stacks"] = "Accumuli"
L["Its stacks now; 0 while it is not up."] = "I suoi accumuli ora; 0 finché non è attivo."
L["Max Stacks"] = "Accumuli massimi"
L["The most stacks it can have."] = "Il numero massimo di accumuli che può avere."
L["Ticks Done"] = "Tick fatti"
L["How many times it has ticked."] = "Quanti tick ha già fatto."
L["Ticks Left"] = "Tick rimanenti"
L["How many ticks are still to come."] = "Quanti tick devono ancora arrivare."
L["Tick Time"] = "Tempo tra i tick"
L["The time between two ticks."] = "Il tempo tra due tick."
L["Is Up"] = "Attivo"
L["Yes while it is up."] = "Sì finché è attivo."
L["Is Not Up"] = "Non attivo"
L["Yes while it is not up."] = "Sì finché non è attivo."
L["Ticking"] = "Fa tick"
L["Yes while it is up, the same as Is Up."] = "Sì finché è attivo, come Attivo."
L["Refreshable"] = "Rinnovabile"
L["Yes when it is not up, or has less than 30 percent of its duration left."] =
    "Sì quando non è attivo, o gli resta meno del 30 per cento della durata."
L["%s can be refreshed"] = "Puoi rinnovare %s"
L["%s cannot be refreshed yet"] = "Non puoi ancora rinnovare %s"
L["At Max Stacks"] = "Accumuli al massimo"
L["Yes while it has the most stacks it can have."] = "Sì finché ha tutti gli accumuli possibili."
L["%s has all its stacks"] = "%s ha tutti i suoi accumuli"
L["%s does not have all its stacks"] = "%s non ha tutti i suoi accumuli"
L["Stack Percent"] = "Percentuale di accumuli"
L["Its stacks as a share of the most it can have."] = "I suoi accumuli in rapporto al massimo possibile."
L["Value"] = "Valore"
L["The number the effect carries; 0 while it is not up."] =
    "Il numero che l'effetto porta con sé; 0 finché non è attivo."
L["Value of All Stacks"] = "Valore di tutti gli accumuli"
L["Its value times its stacks."] = "Il suo valore moltiplicato per i suoi accumuli."
L["Time Left"] = "Tempo rimanente"
L["The time until it ends; 0 while it is not up."] = "Il tempo che manca alla fine; 0 finché non è attivo."
L["Duration"] = "Durata"
L["How long it lasts in full."] = "Quanto dura in tutto."
L["Time to Refreshable"] = "Tempo fino a rinnovabile"
L["The time until less than 30 percent of its duration is left."] =
    "Il tempo prima che resti meno del 30 per cento della durata."
L["Time to Next Tick"] = "Tempo al prossimo tick"
L["The time until it ticks again; 3600 while it is not up."] =
    "Il tempo che manca al prossimo tick; 3600 finché non è attivo."
L["Yes while it is on your target."] = "Sì finché è sul tuo bersaglio."
L["Yes while it is not on your target."] = "Sì finché non è sul tuo bersaglio."
L["The time until it ticks again; 0 while it is not up."] =
    "Il tempo che manca al prossimo tick; 0 finché non è attivo."
L["Full Duration"] = "Durata completa"
L["How long a fresh one lasts."] = "Quanto dura un effetto appena applicato."
L["Damage Multiplier"] = "Moltiplicatore di danno"
L["How much your bonuses raised its damage when you applied it; 0 while it is not up."] =
    "Quanto i tuoi bonus hanno aumentato il suo danno quando l'hai applicato; 0 finché non è attivo."
L["Charges"] = "Cariche"
L["The charges you have now."] = "Le cariche che hai ora."
L["Max Charges"] = "Cariche massime"
L["The most charges it can hold."] = "Il numero massimo di cariche che può avere."
L["Recharge Time"] = "Tempo di ricarica"
L["How long one charge takes to come back."] = "Quanto impiega una carica a tornare."
L["Time to Max Charges"] = "Tempo a cariche massime"
L["The time until every charge is back."] = "Il tempo prima che tornino tutte le cariche."
L["Charges with Progress"] = "Cariche con progresso"
L["The charges you have, plus how much of the next one is back, such as 1.5."] =
    "Le cariche che hai, più quanto è già tornato della prossima, per esempio 1.5."
L["Ready"] = "Disponibile"
L["Yes when it is off cooldown, or when you do not know it; no while it is switched off."] =
    "Sì quando non è in cooldown o quando non la conosci; no finché è disattivata."
L["Expected Time Left"] = "Tempo rimanente previsto"
L["The time until it is ready, at the speed its cooldown has run so far."] =
    "Il tempo prima che sia disponibile, al ritmo tenuto finora dal suo cooldown."
L["Expected Length"] = "Durata prevista"
L["How long its cooldown lasts, at the speed it has run so far."] =
    "Quanto dura il suo cooldown, al ritmo tenuto finora."
L["Cooldown Length"] = "Durata del cooldown"
L["How long its cooldown lasts in full."] = "Quanto dura il suo cooldown in tutto."
L["Known"] = "Appresa"
L["Yes when you have learned it."] = "Sì quando l'hai appresa."
L["Owned"] = "Posseduto"
L["Yes when you have it and can use it."] = "Sì quando ce l'hai e puoi usarlo."
L["Cast Time"] = "Tempo di lancio"
L["How long it takes to cast; 0 when it is instant."] = "Quanto dura il lancio; 0 quando è istantanea."
L["%s is instant"] = "%s ha un lancio istantaneo"
L["%s is not instant"] = "%s non ha un lancio istantaneo"
L["Time to Die"] = "Tempo alla morte"
L["The time until your target dies, as estimated; 3600 while nothing is known."] =
    "Il tempo stimato prima che il tuo bersaglio muoia; 3600 finché non si sa nulla."
L["Yes when this is true of your target."] = "Sì quando questo è vero per il tuo bersaglio."
L["Health"] = "Salute"
L["Its health from 0 to 100, as estimated."] = "La sua salute stimata, da 0 a 100."
L["Max Health"] = "Salute massima"
L["Always 100: the game hides the real number."] = "Sempre 100: il gioco nasconde il numero reale."
L["Health Percent"] = "Percentuale di salute"
L["Its health as a percentage of its full health."] = "La sua salute in percentuale della salute massima."
L["%s was your last cast"] = "Il tuo ultimo lancio è %s"
L["%s was not your last cast"] = "Il tuo ultimo lancio non è %s"
L["Out"] = "Presente"
L["Yes while your pet is out."] = "Sì finché il tuo pet è con te."
L["Length"] = "Durata totale"
L["How long your global cooldown lasts now."] = "Quanto dura ora il tuo cooldown globale."
L["One Pet Is Out"] = "Un pet è presente"
L["Yes while the pet of that name is out."] = "Sì finché il pet con quel nome è con te."
L["Buff"] = "Potenziamento"
L["An effect on you."] = "Un effetto su di te."
L["Cast by You"] = "Lanciato da te"
L["Yes when you cast it."] = "Sì quando l'hai lanciato tu."
L["%s was cast by you"] = "%s viene da te"
L["%s was not cast by you"] = "%s non viene da te"
L["Can Trigger"] = "Può attivarsi"
L["Yes when enough time has passed for it to trigger again."] =
    "Sì quando è passato abbastanza tempo perché si attivi di nuovo."
L["%s can trigger again"] = "%s può attivarsi di nuovo"
L["%s cannot trigger again yet"] = "%s non può ancora attivarsi di nuovo"
L["Time to Next Trigger"] = "Tempo alla prossima attivazione"
L["The time until it can trigger again."] = "Il tempo prima che possa attivarsi di nuovo."
L["Cooldown Left"] = "Cooldown rimanente"
L["The time until the ability of the same name is ready."] =
    "Il tempo prima che l'abilità con lo stesso nome sia disponibile."
L["Last Gained"] = "Ultimo inizio"
L["When you last gained it, counted from the start of combat."] =
    "Quando l'hai ottenuto l'ultima volta, contato dall'inizio del combattimento."
L["Last Ended"] = "Ultima fine"
L["When it last ended, counted from the start of combat."] =
    "Quando è finito l'ultima volta, contato dall'inizio del combattimento."
L["Debuff"] = "Penalità"
L["An effect on your target."] = "Un effetto sul tuo bersaglio."
L["Damage over Time"] = "Danno nel tempo"
L["An effect on your target, the same as Debuff."] = "Un effetto sul tuo bersaglio, come Penalità."
L["Enemies with Debuff"] = "Nemici con penalità"
L["How many enemies have your effect on them."] = "Quanti nemici hanno il tuo effetto addosso."
L["Cooldown"] = "Cooldown"
L["When an ability is ready again."] = "Quando un'abilità è di nuovo disponibile."
L["The time until it is ready; 0 when it is."] = "Il tempo prima che sia disponibile; 0 quando lo è."
L["Ability"] = "Abilità"
L["One of your abilities: what it costs, how long it takes, and whether you can use it."] =
    "Una delle tue abilità: quanto costa, quanto tempo richiede e se puoi usarla."
L["Switched Off"] = "Disattivata"
L["Yes when it is switched off in the options or by a toggle."] =
    "Sì quando è disattivata nelle opzioni o da un interruttore."
L["%s is switched off"] = "L'abilità %s è disattivata"
L["%s is not switched off"] = "L'abilità %s non è disattivata"
L["Ready to Use"] = "Utilizzabile"
L["Yes when you can use it now; one that costs energy or focus counts when it will be ready within the forecast."] =
    "Sì quando puoi usarla ora; se costa energia o focus, conta anche quando sarà disponibile entro la previsione."
L["%s is usable soon enough"] = "%s è utilizzabile in tempo"
L["%s is not usable soon enough"] = "%s non è utilizzabile in tempo"
L["In Range"] = "A portata"
L["Yes when your target is in its range, or it has none."] =
    "Sì quando il tuo bersaglio è a portata, o l'abilità non ha una portata."
L["Your target is in range of %s"] = "Il tuo bersaglio è a portata di %s"
L["Your target is out of range of %s"] = "Il tuo bersaglio è fuori dalla portata di %s"
L["In Flight"] = "In volo"
L["Yes while it is on its way to your target."] = "Sì finché è in viaggio verso il tuo bersaglio."
L["%s is on its way to your target"] = "%s è in viaggio verso il tuo bersaglio"
L["%s is not on its way to your target"] = "%s non è in viaggio verso il tuo bersaglio"
L["Being Used"] = "In uso"
L["Yes while you cast it, and until the global cooldown it started ends."] =
    "Sì mentre la lanci, e fino alla fine del cooldown globale che ha avviato."
L["You are using %s"] = "Stai usando %s"
L["You are not using %s"] = "Non stai usando %s"
L["Being Channeled"] = "In canalizzazione"
L["Yes while you channel it."] = "Sì mentre la canalizzi."
L["You are channeling %s"] = "Stai canalizzando %s"
L["You are not channeling %s"] = "Non stai canalizzando %s"
L["Cost"] = "Costo"
L["What it costs you now."] = "Quanto ti costa ora."
L["Cost as a Negative"] = "Costo in negativo"
L["Its cost as a number below 0."] = "Il suo costo come numero sotto 0."
L["Damage"] = "Danno"
L["The damage the class module gives it; 1 when it gives none."] =
    "Il danno che le assegna il modulo di classe; 1 se non ne assegna."
L["Critical Strike Chance"] = "Probabilità di critico"
L["The chance that it strikes critically."] = "La probabilità che infligga un colpo critico."
L["Time to Use"] = "Tempo d'uso"
L["Its cast time or its global cooldown, whichever is longer."] =
    "Il suo tempo di lancio o il suo cooldown globale, il più lungo dei due."
L["Time Until Used"] = "Tempo alla fine dell'uso"
L["The time until its cast and its global cooldown are over; 0 while you do not use it."] =
    "Il tempo prima che finiscano il lancio e il cooldown globale; 0 finché non la usi."
L["Channel Time Left"] = "Canalizzazione rimanente"
L["The time until your channel of it ends; 0 while you do not channel it."] =
    "Il tempo prima che finisca la tua canalizzazione; 0 finché non la canalizzi."
L["Travel Time"] = "Tempo di viaggio"
L["How long it flies to your target."] = "Quanto impiega a volare fino al tuo bersaglio."
L["Time to Hit"] = "Tempo all'impatto"
L["The time until it reaches your target; 0 while it is not in flight."] =
    "Il tempo prima che raggiunga il tuo bersaglio; 0 finché non è in volo."
L["Effect Time Left"] = "Tempo rimanente dell'effetto"
L["The time its effect has left on your target."] = "Il tempo che resta al suo effetto sul tuo bersaglio."
L["Global Cooldown"] = "Cooldown globale"
L["The global cooldown it starts."] = "Il cooldown globale che avvia."
L["Time to Ready"] = "Tempo prima di poterla usare"
L["The time until you can use it, waiting for its cost too; 999 when you cannot."] =
    "Il tempo prima di poterla usare, contando anche il costo; 999 quando non puoi."
L["The time until its cooldown ends."] = "Il tempo prima che finisca il suo cooldown."
L["Time Since Use"] = "Tempo dall'uso"
L["The time since you last used it."] = "Il tempo passato da quando l'hai usata l'ultima volta."
L["Last Used"] = "Ultimo uso"
L["When you last used it, counted from the start of combat."] =
    "Quando l'hai usata l'ultima volta, contato dall'inizio del combattimento."
L["Talent"] = "Talento"
L["One of your talents."] = "Uno dei tuoi talenti."
L["Taken"] = "Scelto"
L["Yes when you have at least one point in it."] = "Sì quando ci hai messo almeno un punto."
L["You have the talent %s"] = "Hai il talento %s"
L["You do not have the talent %s"] = "Non hai il talento %s"
L["Rank"] = "Grado"
L["Your points in it; 0 when you have none."] = "I tuoi punti in quel talento; 0 quando non ne hai."
L["Setting"] = "Impostazione"
L["An option of your specialization, as you set it."] = "Un'opzione della tua specializzazione, come l'hai impostata."
L["Variable"] = "Variabile"
L["A value this priority works out itself, in its Set Variable entries."] =
    "Un valore che questa priorità calcola da sola, nelle sue voci Imposta variabile."
L["Toggle"] = "Interruttore"
L["One of the Hekili switches, such as Cooldowns."] = "Uno degli interruttori di Hekili, per esempio Cooldown."
L["Rotation Window"] = "Finestra di rotazione"
L["A stretch of time the priority opens and closes itself, with steps in order."] =
    "Un periodo che la priorità apre e chiude da sola, con passi in ordine."
L["Open"] = "Aperta"
L["Yes while it is open."] = "Sì finché è aperta."
L["Closed"] = "Chiusa"
L["Yes while it is closed."] = "Sì finché è chiusa."
L["Finished"] = "Completata"
L["Yes when it is open and all its steps are done."] = "Sì quando è aperta e tutti i suoi passi sono stati fatti."
L["The window %s is finished"] = "La finestra %s è completata"
L["The window %s is not finished"] = "La finestra %s non è completata"
L["The time until it closes; 0 while it is closed."] = "Il tempo prima che si chiuda; 0 finché è chiusa."
L["Time Open"] = "Aperta da"
L["How long it has been open."] = "Da quanto tempo è aperta."
L["Step"] = "Passo"
L["The number of the step that comes next; 0 while it is closed."] =
    "Il numero del prossimo passo; 0 finché è chiusa."
L["Next Step"] = "Prossimo passo"
L["Yes when this ability is the step that comes next."] = "Sì quando questa abilità è il prossimo passo."
L["%2$s is next in the window %1$s"] = "%2$s è il prossimo passo nella finestra %1$s"
L["%2$s is not next in the window %1$s"] = "%2$s non è il prossimo passo nella finestra %1$s"
L["Last Ability"] = "Ultima abilità"
L["Yes when this was the last ability you used. With a number, so many uses back: 1 is the last."] =
    "Sì quando questa è l'ultima abilità che hai usato. Con un numero, altrettanti usi indietro: 1 è l'ultima."
L["Last on Global Cooldown"] = "Ultima con GCD"
L["The same as Last Ability, counting only abilities on the global cooldown."] =
    "Come Ultima abilità, ma conta solo le abilità con cooldown globale."
L["%s was your last cast on the global cooldown"] = "Il tuo ultimo lancio con cooldown globale è %s"
L["%s was not your last cast on the global cooldown"] = "Il tuo ultimo lancio con cooldown globale non è %s"
L["Last off Global Cooldown"] = "Ultima fuori dal GCD"
L["The same as Last Ability, counting only abilities off the global cooldown."] =
    "Come Ultima abilità, ma conta solo le abilità senza cooldown globale."
L["%s was your last cast off the global cooldown"] = "Il tuo ultimo lancio senza cooldown globale è %s"
L["%s was not your last cast off the global cooldown"] = "Il tuo ultimo lancio senza cooldown globale non è %s"
L["Target"] = "Bersaglio"
L["The enemy you have targeted."] = "Il nemico che hai come bersaglio."
L["Exists"] = "Esiste"
L["Yes when you have a target."] = "Sì quando hai un bersaglio."
L["You have a target"] = "Hai un bersaglio"
L["You have no target"] = "Non hai un bersaglio"
L["Close By"] = "Vicino"
L["Yes when your target is within about 8 yd, or when its distance is not known."] =
    "Sì quando il tuo bersaglio è a circa 8 m o meno, o quando la sua distanza non è nota."
L["Your target is close by"] = "Il tuo bersaglio è vicino"
L["Your target is not close by"] = "Il tuo bersaglio non è vicino"
L["Casting"] = "In lancio"
L["Yes while your target casts a spell you can interrupt."] =
    "Sì finché il tuo bersaglio lancia un incantesimo che puoi interrompere."
L["Your target is casting a spell you can interrupt"] = "Il tuo bersaglio lancia un incantesimo che puoi interrompere"
L["Your target is not casting a spell you can interrupt"] =
    "Il tuo bersaglio non lancia un incantesimo che puoi interrompere"
L["Moving"] = "In movimento"
L["Yes while your target moves; no in combat, where the game hides it."] =
    "Sì finché il tuo bersaglio si muove; no in combattimento, dove il gioco lo nasconde."
L["Your target is moving"] = "Il tuo bersaglio si muove"
L["Your target is not moving"] = "Il tuo bersaglio non si muove"
L["Time to Die Known"] = "Tempo alla morte noto"
L["Yes when there is an estimate of when your target dies."] =
    "Sì quando c'è una stima di quando il tuo bersaglio muore."
L["It is known when your target dies"] = "Si sa quando il tuo bersaglio muore"
L["It is not known when your target dies"] = "Non si sa quando il tuo bersaglio muore"
L["Targets You"] = "Ha te come bersaglio"
L["Yes while your target has you as its target."] = "Sì finché il tuo bersaglio ha te come bersaglio."
L["Your target is targeting you"] = "Il tuo bersaglio ha te come bersaglio"
L["Your target is not targeting you"] = "Il tuo bersaglio non ha te come bersaglio"
L["Is a Boss"] = "È un boss"
L["Your target is a boss"] = "Il tuo bersaglio è un boss"
L["Your target is not a boss"] = "Il tuo bersaglio non è un boss"
L["Is Not a Boss"] = "Non è un boss"
L["Yes when your target is not a boss."] = "Sì quando il tuo bersaglio non è un boss."
L["Is Dead"] = "È morto"
L["Your target is dead"] = "Il tuo bersaglio è morto"
L["Your target is not dead"] = "Il tuo bersaglio non è morto"
L["Is a Training Dummy"] = "È un manichino da allenamento"
L["Your target is a training dummy"] = "Il tuo bersaglio è un manichino da allenamento"
L["Your target is not a training dummy"] = "Il tuo bersaglio non è un manichino da allenamento"
L["Is a Player"] = "È un giocatore"
L["Your target is a player"] = "Il tuo bersaglio è un giocatore"
L["Your target is not a player"] = "Il tuo bersaglio non è un giocatore"
L["Is Friendly"] = "È amico"
L["Your target is friendly"] = "Il tuo bersaglio è amico"
L["Your target is not friendly"] = "Il tuo bersaglio non è amico"
L["Is in Your Party"] = "È nel tuo gruppo"
L["Your target is in your party"] = "Il tuo bersaglio è nel tuo gruppo"
L["Your target is not in your party"] = "Il tuo bersaglio non è nel tuo gruppo"
L["Is in Your Raid"] = "È nella tua incursione"
L["Your target is in your raid"] = "Il tuo bersaglio è nella tua incursione"
L["Your target is not in your raid"] = "Il tuo bersaglio non è nella tua incursione"
L["Is a Demon"] = "È un demone"
L["Your target is a demon"] = "Il tuo bersaglio è un demone"
L["Your target is not a demon"] = "Il tuo bersaglio non è un demone"
L["Is Undead"] = "È un non morto"
L["Your target is undead"] = "Il tuo bersaglio è un non morto"
L["Your target is not undead"] = "Il tuo bersaglio non è un non morto"
L["Creature Type"] = "Tipo di creatura"
L["What your target is, as a word such as 'beast'; 'unknown' while the game hides it."] =
    "Che cos'è il tuo bersaglio, con una parola come 'beast'; 'unknown' finché il gioco lo nasconde."
L["Class"] = "Classe"
L["The class of your target, when it is a player."] = "La classe del tuo bersaglio, quando è un giocatore."
L["Level"] = "Livello"
L["The level of your target."] = "Il livello del tuo bersaglio."
L["Other Enemies"] = "Altri nemici"
L["How many enemies there are besides your target."] = "Quanti nemici ci sono oltre al tuo bersaglio."
L["NPC ID"] = "ID PNG"
L["The number the game knows this kind of enemy by."] = "Il numero con cui il gioco riconosce questo tipo di nemico."
L["Distance"] = "Distanza"
L["About how many yards away your target is: the middle of the measured range."] =
    "A quanti metri circa si trova il tuo bersaglio: il centro dell'intervallo misurato."
L["Nearest Distance"] = "Distanza minima"
L["Your target is at least this many yards away."] = "Il tuo bersaglio è almeno a questi metri."
L["Farthest Distance"] = "Distanza massima"
L["Your target is at most this many yards away."] = "Il tuo bersaglio è al massimo a questi metri."
L["Within %s"] = "Entro %s"
L["Yes when your target is at most this many yards away, or when its distance is not known."] =
    "Sì quando il tuo bersaglio è al massimo a questi metri, o quando la sua distanza non è nota."
L["Your target is within %s yd"] = "Il tuo bersaglio è a %s m o meno"
L["Your target may be farther than %s yd"] = "Il tuo bersaglio potrebbe essere a più di %s m"
L["Outside %s"] = "Oltre %s"
L["Yes when your target is at least this many yards away, or when its distance is not known."] =
    "Sì quando il tuo bersaglio è almeno a questi metri, o quando la sua distanza non è nota."
L["Your target is %s yd away or more"] = "Il tuo bersaglio è a %s m o più"
L["Your target may be closer than %s yd"] = "Il tuo bersaglio potrebbe essere a meno di %s m"
L["From %s to %s Away"] = "Distante da %s a %s"
L["Yes when your target is this many yards away, or when its distance is not known."] =
    "Sì quando il tuo bersaglio è a questi metri, o quando la sua distanza non è nota."
L["Your target is %s to %s yd away"] = "Il tuo bersaglio è distante da %s a %s m"
L["Your target may be closer than %s yd or farther than %s yd"] =
    "Il tuo bersaglio potrebbe essere a meno di %s m o a più di %s m"
L["Time to %s%% Health"] = "Tempo fino al %s%% di salute"
L["The time until the health of your target falls this low, as estimated."] =
    "Il tempo stimato prima che la salute del tuo bersaglio scenda a questo valore."
L["Effect on It"] = "Effetto sul bersaglio"
L["Pet"] = "Pet"
L["Your pet, or one of your pets by its name."] = "Il tuo pet, o uno dei tuoi pet per nome."
L["Alive"] = "Vivo"
L["Yes while your pet is out and alive."] = "Sì finché il tuo pet è con te e vivo."
L["Your pet is alive"] = "Il tuo pet è vivo"
L["Your pet is not alive"] = "Il tuo pet non è vivo"
L["Dead"] = "Morto"
L["Yes while your pet is dead."] = "Sì finché il tuo pet è morto."
L["Your pet is dead"] = "Il tuo pet è morto"
L["Your pet is not dead"] = "Il tuo pet non è morto"
L["Mana"] = "Mana"
L["The mana your pet has."] = "Il mana del tuo pet."
L["Rage"] = "Ira"
L["The rage your pet has."] = "L'ira del tuo pet."
L["Pet Focus"] = "Focus del pet"
L["The focus your pet has."] = "Il focus del tuo pet."
L["Energy"] = "Energia"
L["The energy your pet has."] = "L'energia del tuo pet."
L["One Pet Is Not Out"] = "Un pet non è presente"
L["Yes while the pet of that name is not out."] = "Sì finché il pet con quel nome non è con te."
L["Time Left for One Pet"] = "Tempo rimanente di un pet"
L["The time until the pet of that name leaves."] = "Il tempo prima che il pet con quel nome se ne vada."
L["Count of One Pet"] = "Numero di un pet"
L["How many pets of that name are out."] = "Quanti pet con quel nome sono con te."
L["The short cooldown most abilities share."] = "Il breve cooldown che la maggior parte delle abilità condivide."
L["The time until your global cooldown ends; 0 when it is over."] =
    "Il tempo prima che finisca il tuo cooldown globale; 0 quando è finito."
L["The global cooldown is over"] = "Il cooldown globale è finito"
L["The global cooldown is not over"] = "Il cooldown globale non è finito"
L["For This Entry"] = "Per questa voce"
L["How long the global cooldown of this entry's ability lasts."] =
    "Quanto dura il cooldown globale dell'abilità di questa voce."
L["Enemies"] = "Nemici"
L["How many enemies you fight now. The modes for one target count 1; AoE counts at least 3, or your specialization's own number."] =
    "Contro quanti nemici combatti ora. Le modalità per un solo bersaglio contano 1; AOE conta almeno 3, o il numero proprio della tua specializzazione."
L["Combat Time"] = "Tempo in combattimento"
L["The time since combat started; 0 out of combat."] =
    "Il tempo passato dall'inizio del combattimento; 0 fuori dal combattimento."
L["You are not in combat"] = "Non sei in combattimento"
L["You are in combat"] = "Sei in combattimento"
L["Fight Time Left"] = "Tempo rimanente del combattimento"
L["The time until the fight ends, as estimated; a very high number while nothing is known."] =
    "Il tempo stimato prima che finisca il combattimento; un numero molto alto finché non si sa nulla."
L["Fight Time Left Known"] = "Fine del combattimento nota"
L["Yes when there is an estimate of when the fight ends."] =
    "Sì quando c'è una stima di quando finisce il combattimento."
L["It is known when the fight ends"] = "Si sa quando finisce il combattimento"
L["It is not known when the fight ends"] = "Non si sa quando finisce il combattimento"
L["You Are Moving"] = "Ti stai muovendo"
L["Yes while your character moves."] = "Sì finché il tuo personaggio si muove."
L["You are moving"] = "Ti stai muovendo"
L["You are standing still"] = "Sei fermo"
L["Amount"] = "Quantità"
L["The best guess of what you have now. The game hides most resources."] =
    "La stima migliore di quanto hai ora. Il gioco nasconde la maggior parte delle risorse."
L["Percent"] = "Percentuale"
L["The best guess of what you have, as a percentage of your maximum."] =
    "La stima migliore di quanto hai, in percentuale del tuo massimo."
L["One of your resources. The game hides most of them, so there is a lowest, a highest and a best guess."] =
    "Una delle tue risorse. Il gioco ne nasconde la maggior parte, quindi ci sono un valore minimo, uno massimo e una stima migliore."
L["Lowest Amount"] = "Quantità minima"
L["The least you can have now. Test this one before you spend, so the ability never comes up short."] =
    "Il minimo che puoi avere ora. Controlla questo valore prima di spendere, così la risorsa basta sempre per l'abilità."
L["Highest Amount"] = "Quantità massima"
L["The most you can have now. Test this one before you gain, so nothing goes to waste."] =
    "Il massimo che puoi avere ora. Controlla questo valore prima di guadagnare, così nulla va sprecato."
L["Maximum"] = "Massimo"
L["The most you can hold."] = "Il massimo che puoi avere."
L["Missing"] = "Mancante"
L["How much is missing to your maximum, by the best guess."] = "Quanto manca al tuo massimo, secondo la stima migliore."
L["Regeneration"] = "Rigenerazione"
L["How much you regenerate per second."] = "Quanto rigeneri al secondo."
L["Lowest Percent"] = "Percentuale minima"
L["The least you can have now, as a percentage of your maximum."] =
    "Il minimo che puoi avere ora, in percentuale del tuo massimo."
L["Highest Percent"] = "Percentuale massima"
L["The most you can have now, as a percentage of your maximum."] =
    "Il massimo che puoi avere ora, in percentuale del tuo massimo."
L["Percent Missing"] = "Percentuale mancante"
L["How much is missing, as a percentage of your maximum."] = "Quanto manca, in percentuale del tuo massimo."
L["Is Known"] = "È noto"
L["Yes while its value can be read. Health counts as full while it cannot."] =
    "Sì finché il suo valore si può leggere. Quando non si può, la salute conta come piena."
L["The value of %s is known"] = "Il valore è noto: %s"
L["The value of %s is not known"] = "Il valore non è noto: %s"
L["Time to Maximum"] = "Tempo al massimo"
L["The time until you are at your maximum."] = "Il tempo prima di arrivare al tuo massimo."
L["Time to %s"] = "Tempo a %s"
L["The time until you have this much."] = "Il tempo prima di averne questa quantità."
L["Totems"] = "Totem"
L["Fire Totem"] = "Totem del Fuoco"
L["Yes while your fire totem stands."] = "Sì finché il tuo totem del Fuoco è in piedi."
L["Your fire totem is up"] = "Il tuo totem del Fuoco è in piedi"
L["Your fire totem is not up"] = "Il tuo totem del Fuoco non è in piedi"
L["Fire Totem Time Left"] = "Tempo rimanente del totem del Fuoco"
L["The time until your fire totem is gone."] = "Il tempo prima che il tuo totem del Fuoco svanisca."
L["Earth Totem"] = "Totem della Terra"
L["Yes while your earth totem stands."] = "Sì finché il tuo totem della Terra è in piedi."
L["Your earth totem is up"] = "Il tuo totem della Terra è in piedi"
L["Your earth totem is not up"] = "Il tuo totem della Terra non è in piedi"
L["Earth Totem Time Left"] = "Tempo rimanente del totem della Terra"
L["The time until your earth totem is gone."] = "Il tempo prima che il tuo totem della Terra svanisca."
L["Water Totem"] = "Totem dell'Acqua"
L["Yes while your water totem stands."] = "Sì finché il tuo totem dell'Acqua è in piedi."
L["Your water totem is up"] = "Il tuo totem dell'Acqua è in piedi"
L["Your water totem is not up"] = "Il tuo totem dell'Acqua non è in piedi"
L["Water Totem Time Left"] = "Tempo rimanente del totem dell'Acqua"
L["The time until your water totem is gone."] = "Il tempo prima che il tuo totem dell'Acqua svanisca."
L["Air Totem"] = "Totem dell'Aria"
L["Yes while your air totem stands."] = "Sì finché il tuo totem dell'Aria è in piedi."
L["Your air totem is up"] = "Il tuo totem dell'Aria è in piedi"
L["Your air totem is not up"] = "Il tuo totem dell'Aria non è in piedi"
L["Air Totem Time Left"] = "Tempo rimanente del totem dell'Aria"
L["The time until your air totem is gone."] = "Il tempo prima che il tuo totem dell'Aria svanisca."
L["Your totems, one of each element."] = "I tuoi totem, uno per elemento."
L["Main Hand Speed"] = "Velocità della mano primaria"
L["The time between two swings of your main hand."] = "Il tempo tra due colpi della tua mano primaria."
L["Weapon Swings"] = "Colpi dell'arma"
L["Off Hand Speed"] = "Velocità della mano secondaria"
L["The time between two swings of your off hand; 0 with no weapon there."] =
    "Il tempo tra due colpi della tua mano secondaria; 0 senza un'arma in quella mano."
L["The time until your channel ends; 0 while you do not channel."] =
    "Il tempo prima che finisca la tua canalizzazione; 0 finché non canalizzi."
L["Own Effect Refreshable"] = "Effetto proprio rinnovabile"
L["Yes when the effect of this entry's ability is not up, or has less than 30 percent of its duration left."] =
    "Sì quando l'effetto dell'abilità di questa voce non è attivo, o gli resta meno del 30 percento della durata."
L["Own Effect Time Left"] = "Tempo rimanente dell'effetto proprio"
L["The time until the effect of this entry's ability ends; 0 while it is not up."] =
    "Il tempo prima che finisca l'effetto dell'abilità di questa voce; 0 mentre non è attivo."
L["Own Effect Is Up"] = "Effetto proprio attivo"
L["Yes while the effect of this entry's ability is up."] =
    "Sì mentre l'effetto dell'abilità di questa voce è attivo."
L["Yes in a boss fight, and while your target is a boss."] =
    "Sì in un combattimento contro un boss e finché il tuo bersaglio è un boss."
L["Combat"] = "Combattimento"
L["When combat started, on the game's clock; 0 out of combat."] =
    "Quando è iniziato il combattimento, secondo l'orologio del gioco; 0 fuori dal combattimento."
L["Your level."] = "Il tuo livello."
L["Any Of"] = "Almeno uno di"
L["One of the checks is enough. Checks joined with & count as one."] =
    "Basta che uno dei controlli sia vero. Quelli uniti con & contano come uno."
L["All Of"] = "Tutti"
L["Every check must be true."] = "Ogni controllo deve essere vero."
L["Not"] = "Non"
L["Turns a check around: true when it is false. Put brackets after it when the check starts with one."] =
    "Inverte un controllo: vero quando il controllo è falso. Metti le parentesi dopo se il controllo inizia con una parentesi."
L["Only One Of"] = "Solo uno di"
L["True when exactly one of the two is true. Put brackets around both sides."] =
    "Vero quando esattamente uno dei due è vero. Metti le parentesi attorno a entrambi i lati."
L["Equal To"] = "Uguale a"
L["True when both sides are the same."] = "Vero quando i due lati sono uguali."
L["Both True or Both False"] = "Entrambi veri o entrambi falsi"
L["Compares yes with yes only, never two numbers. Use = to compare numbers."] =
    "Confronta solo un sì con un sì, mai due numeri. Usa = per confrontare i numeri."
L["Not Equal To"] = "Diverso da"
L["True when the two sides differ."] = "Vero quando i due lati sono diversi."
L["Less Than"] = "Minore di"
L["True when the left side is smaller."] = "Vero quando il lato sinistro è più piccolo."
L["At Most"] = "Al massimo"
L["True when the left side is smaller or the same."] = "Vero quando il lato sinistro è più piccolo o uguale."
L["More Than"] = "Maggiore di"
L["True when the left side is larger."] = "Vero quando il lato sinistro è più grande."
L["At Least"] = "Almeno"
L["True when the left side is larger or the same."] = "Vero quando il lato sinistro è più grande o uguale."
L["Plus"] = "Più"
L["Adds the two."] = "Somma i due."
L["Minus"] = "Meno"
L["Takes the right side away from the left."] = "Toglie il lato destro dal sinistro."
L["Times"] = "Per"
L["Multiplies the two."] = "Moltiplica i due."
L["Divided By"] = "Diviso per"
L["Divides the left side by the right."] = "Divide il lato sinistro per il destro."
L["Remainder"] = "Resto"
L["What is left after dividing the left side by the right. It is not a percentage."] =
    "Quello che avanza dopo aver diviso il lato sinistro per il destro. Non è una percentuale."
L["Larger Of"] = "Il maggiore di"
L["Gives the larger of the two. On its left the whole calculation counts, on its right only the next value."] =
    "Dà il maggiore dei due. A sinistra conta tutto il calcolo, a destra solo il valore successivo."
L["Smaller Of"] = "Il minore di"
L["Gives the smaller of the two. On its left the whole calculation counts, on its right only the next value."] =
    "Dà il minore dei due. A sinistra conta tutto il calcolo, a destra solo il valore successivo."
L["Without Sign"] = "Senza segno"
L["Makes a number below 0 count as one above it."] = "Fa contare un numero sotto 0 come uno sopra."
L["Target Swaps"] = "Cambi bersaglio"
L["Movement"] = "Movimento"
L["Timing"] = "Tempistica"
L["Channeled Spells"] = "Incantesimi canalizzati"
L["The operation decides what it can be."] = "L'operazione decide che cosa può essere."
L["Enabled"] = "Attivo"
L["When off, this entry is never recommended."] = "Se disattivata, questa voce non viene mai raccomandata."
L["What this entry recommends."] = "Che cosa raccomanda questa voce."
L["Action List to Run"] = "Lista di azioni da eseguire"
L["The action list this entry runs."] = "La lista di azioni che questa voce esegue."
L["Test Conditions Immediately"] = "Verifica subito le condizioni"
L["The conditions must hold now, not only later in the forecast."] =
    "Le condizioni devono essere soddisfatte ora, non solo più avanti nella previsione."
L["Additional Immediate Criteria"] = "Criteri immediati aggiuntivi"
L["Tested first, and it must hold now. Only then are the conditions tested."] =
    "Verificato per primo, e deve essere soddisfatto ora. Solo allora vengono verificate le condizioni."
L["Variable Name"] = "Nome della variabile"
L["The name other entries read it by. Use lower case letters, digits and _."] =
    "Il nome con cui le altre voci la leggono. Usa lettere minuscole, cifre e _."
L["Operation"] = "Operazione"
L["What happens to the variable. It decides what Value can be."] =
    "Che cosa succede alla variabile. Decide che cosa può essere Valore."
L["Set Value"] = "Imposta valore"
L["Store the value."] = "Salva il valore."
L["Set Value If..."] = "Imposta valore se..."
L["Store the value when the conditions hold, else the other value."] =
    "Salva il valore quando le condizioni sono soddisfatte, altrimenti l'altro valore."
L["Reset to Default"] = "Reimposta al predefinito"
L["Put the variable back to Value, or to Default when Value is empty."] =
    "Riporta la variabile a Valore, o a Predefinita quando Valore è vuoto."
L["Add Value"] = "Aggiungi valore"
L["Add the value."] = "Aggiunge il valore."
L["Subtract Value"] = "Sottrai valore"
L["Take the value away."] = "Toglie il valore."
L["Multiply Value"] = "Moltiplica valore"
L["Multiply by the value."] = "Moltiplica per il valore."
L["Divide Value"] = "Dividi valore"
L["Divide by the value."] = "Divide per il valore."
L["Modulo of Value"] = "Modulo del valore"
L["Keep the remainder after dividing by the value."] = "Tiene il resto della divisione per il valore."
L["Raise Value to X Power"] = "Eleva il valore alla potenza X"
L["Raise to the power of the value."] = "Eleva alla potenza del valore."
L["Minimum of Values"] = "Minimo dei valori"
L["Keep the smaller of the two."] = "Tiene il minore dei due."
L["Maximum of Values"] = "Massimo dei valori"
L["Keep the larger of the two."] = "Tiene il maggiore dei due."
L["Floor of Value"] = "Arrotonda il valore per difetto"
L["Round down. Uses no value."] = "Arrotonda per difetto. Non usa alcun valore."
L["Ceiling of Value"] = "Arrotonda il valore per eccesso"
L["Round up. Uses no value."] = "Arrotonda per eccesso. Non usa alcun valore."
L["The value to store or to calculate with."] = "Il valore da salvare o con cui calcolare."
L["Value when Conditions are Not Met"] = "Valore quando le Condizioni non sono soddisfatte"
L["Used instead of Value when the conditions do not hold."] =
    "Usato al posto di Valore quando le condizioni non sono soddisfatte."
L["Used when Value is empty."] = "Usato quando Valore è vuoto."
L["Pool for Next Entry"] = "Accumula per la voce successiva"
L["Wait until you can afford the next entry, instead of moving on to cheaper ones."] =
    "Attende finché puoi permetterti la voce successiva, invece di passare a voci più economiche."
L["Extra Pooling"] = "Accumulo extra"
L["Save up this much more than the next entry costs."] =
    "Mette da parte questa quantità in più rispetto al costo della voce successiva."
L["Wait Time"] = "Tempo di attesa"
L["How long to wait, in seconds."] = "Quanto attendere, in secondi."
L["Potion"] = "Pozione"
L["The potion to use."] = "La pozione da usare."
L["Buff Name"] = "Nome del potenziamento"
L["The buff to remove."] = "Il potenziamento da rimuovere."
L["Action Name"] = "Nome dell'azione"
L["The channel to stop."] = "La canalizzazione da fermare."
L["Window Name"] = "Nome della finestra"
L["The rotation window to open or close."] = "La finestra di rotazione da aprire o chiudere."
L["Conditions"] = "Condizioni"
L["When this entry may be recommended. Empty means always."] =
    "Quando questa voce può essere raccomandata. Vuoto significa sempre."
L["The entry you can use soonest is recommended. When two are ready together, the upper one is."] =
    "Viene raccomandata la voce che puoi usare prima. Se due sono disponibili insieme, quella più in alto."
L["Cycle Targets"] = "Cicla i bersagli"
L["Recommend a swap when your target has the ability's effect and another enemy does not."] =
    "Raccomanda un cambio quando il tuo bersaglio ha l'effetto dell'abilità e un altro nemico no."
L["Max Cycle Targets"] = "Massimo di bersagli da ciclare"
L["Stop swapping once this many enemies have the effect."] =
    "Smette di cambiare quando questo numero di nemici ha l'effetto."
L["Target Condition"] = "Condizione del bersaglio"
L["Which enemy this entry is for. If your current target meets this, the entry is for it. If not, but another enemy does, Hekili suggests a target swap. Otherwise the entry is skipped.\n\nVery little can be detected on enemies you are not targeting: health in steps of 5%, an estimated time to die, level, whether it is a boss, and the debuffs you gave an enemy while it was your target. Hekili cannot show which enemy it means, and it does not leave out enemies under crowd control."] =
    "Per quale nemico è questa voce. Se il tuo bersaglio attuale soddisfa questa condizione, la voce è per lui. Se no, ma un altro nemico la soddisfa, Hekili suggerisce un cambio bersaglio. Altrimenti la voce viene saltata.\n\nSui nemici che non sono il tuo bersaglio si può rilevare molto poco: la salute a scatti del 5%, un tempo alla morte stimato, il livello, se è un boss e le penalità che hai applicato a un nemico mentre era il tuo bersaglio. Hekili non può mostrare quale nemico intende e non esclude i nemici sotto controllo."
L["Target swaps need Allow Target Swaps and enemy nameplates. Health and time to die are known for up to four other enemies, time to die only after 10 to 25 seconds. If this entry asks for one that is not known, it suggests no swap.\n\nHekili remembers your debuffs, it cannot see them on other enemies. It misses one from an area spell on an enemy you never targeted, and in dungeons it forgets an enemy whose nameplate disappears. It may then suggest a swap to an enemy that still has your debuff."] =
    "I cambi bersaglio richiedono Consenti cambi bersaglio e le barre dei nemici. La salute e il tempo alla morte sono noti per un massimo di altri quattro nemici, il tempo alla morte solo dopo 10-25 secondi. Se questa voce chiede un valore che non è noto, non suggerisce alcun cambio.\n\nHekili ricorda le tue penalità, non può vederle sugli altri nemici. Gli sfugge quella che un incantesimo ad area ha applicato a un nemico che non è mai stato il tuo bersaglio e, nelle istanze, dimentica un nemico la cui barra scompare. Può allora suggerire un cambio verso un nemico che ha ancora la tua penalità."
L["Other Target Only"] = "Solo altro bersaglio"
L["Recommend this only for another enemy, never for your current target."] =
    "Raccomanda questo solo per un altro nemico, mai per il tuo bersaglio attuale."
L["Cycle Aura"] = "Aura per il cambio bersaglio"
L["Swap to a target without this effect, instead of the ability's own."] =
    "Cambia verso un bersaglio senza questo effetto, invece di quello dell'abilità stessa."
L["Check Movement"] = "Controlla il movimento"
L["Recommend this only while your movement matches the setting below it."] =
    "Raccomanda questo solo finché il tuo movimento corrisponde all'impostazione qui sotto."
L["Whether you must move or stand still for this entry."] = "Se devi muoverti o stare fermo per questa voce."
L["Only while you move."] = "Solo mentre ti muovi."
L["Stationary"] = "Fermo"
L["Only while you stand still."] = "Solo mentre stai fermo."
L["Use Off GCD"] = "Usa fuori dal GCD"
L["Can be recommended while the global cooldown runs."] = "Può essere raccomandata durante il cooldown globale."
L["Use While Casting"] = "Usa mentre lanci"
L["Can be recommended while you cast."] = "Può essere raccomandata mentre lanci."
L["Only an instant ability can. One with a cast time still waits for your cast to end."] =
    "Solo un'abilità istantanea può. Una con tempo di lancio attende comunque la fine del tuo lancio."
L["During Channel"] = "Durante un canale"
L["Only while you channel, and only for an ability that can be used during a channel."] =
    "Solo mentre canalizzi, e solo per un'abilità che si può usare durante una canalizzazione."
L["Entry Cooldown"] = "Cooldown della voce"
L["After you use the ability in combat, wait this long before this entry recommends it again."] =
    "Dopo aver usato l'abilità in combattimento, attende questo tempo prima che questa voce la raccomandi di nuovo."
L["Sync With"] = "Sincronizza con"
L["Wait until this ability is ready too."] = "Attende che anche questa abilità sia disponibile."
L["Max Energy"] = "Energia massima"
L["Wait until you have enough energy for the ability's full bonus."] =
    "Attende che tu abbia abbastanza energia per tutto il bonus dell'abilità."
L["Focus Tier"] = "Livello di focus"
L["Timeline"] = "Cronologia"
L["Lets the entry take the Now circle of the Timeline style early. 1 goes first; 0 is off."] =
    "Permette alla voce di prendere in anticipo il cerchio Ora dello stile Cronologia. 1 va per primo; 0 lo disattiva."
L["Chain Channel"] = "Concatena canalizzazione"
L["Recommend it again once only its last tick is left, instead of after it ends."] =
    "La raccomanda di nuovo quando resta solo il suo ultimo tick, invece che dopo la fine."
L["Early Chain Condition"] = "Condizione per concatenare prima"
L["While this holds, the channel may start again at any tick, not only the last."] =
    "Finché è soddisfatta, la canalizzazione può ricominciare a qualsiasi tick, non solo all'ultimo."
L["Interrupt Channel"] = "Interrompi canalizzazione"
L["Another entry may stop this channel at a tick."] = "Un'altra voce può fermare questa canalizzazione a un tick."
L["Interrupt Condition"] = "Condizione di interruzione"
L["Another entry may stop this channel at a tick, or when the global cooldown ends, while this holds."] =
    "Un'altra voce può fermare questa canalizzazione a un tick, o alla fine del cooldown globale, finché questo è vero."
L["Interrupt at Once"] = "Interrompi subito"
L["Stop the channel as soon as the condition holds, without waiting for a tick."] =
    "Ferma la canalizzazione appena la condizione è soddisfatta, senza attendere un tick."
L["Any Entry Interrupts"] = "Ogni voce interrompe"
L["Any entry above it in the whole priority may stop this channel at once. No effect beside Interrupt Condition, or while Interrupt Channel holds."] =
    "Ogni voce che sta sopra nell'intera priorità può fermare subito questa canalizzazione. Nessun effetto accanto a Condizione di interruzione, o finché Interrompi canalizzazione è vero."
L["Label"] = "Etichetta"
L["Text on the recommendation, while its condition holds."] =
    "Testo sulla raccomandazione, finché la sua condizione è soddisfatta."
L["Label Condition"] = "Condizione dell'etichetta"
L["The label shows only while this is true. Empty means always."] =
    "L'etichetta viene mostrata solo finché questo è vero. Vuoto significa sempre."
L["Icon"] = "Icona"
L["Shown instead of the ability's own icon, while its condition holds: a texture file ID or a path."] =
    "Mostrato al posto dell'icona dell'abilità, finché la sua condizione è soddisfatta: un ID di file di texture o un percorso."
L["Spell, spell:ID, item:ID or file ID"] = "Incantesimo, spell:ID, item:ID o ID del file"
L["Icon Condition"] = "Condizione dell'icona"
L["The icon shows only while this is true. Empty means always."] =
    "L'icona viene mostrata solo finché questo è vero. Vuoto significa sempre."
L["Caption"] = "Didascalia"
L["A short text on the icon, up to 20 characters."] = "Un testo breve sull'icona, fino a 20 caratteri."
L["Description"] = "Descrizione"
L["Shown when you pause and point at the icon."] = "Mostrato quando metti in pausa e punti l'icona."
L["Use Ability"] = "Usa abilità"
L["Recommends an ability or an item when its conditions hold."] =
    "Raccomanda un'abilità o un oggetto quando le sue condizioni sono soddisfatte."
L["Call Action List"] = "Chiama lista di azioni"
L["Goes through another action list, then goes on here, unless something in it can be used at once."] =
    "Scorre un'altra lista di azioni, poi continua qui, a meno che qualcosa in essa si possa usare subito."
L["Run Action List"] = "Esegui lista di azioni"
L["Goes through another action list and does not come back. The entries below are skipped."] =
    "Scorre un'altra lista di azioni e non torna. Le voci sotto vengono saltate."
L["Set Variable"] = "Imposta variabile"
L["Works out a value that other entries can use in their conditions."] =
    "Calcola un valore che altre voci possono usare nelle loro condizioni."
L["Pool Resource"] = "Accumula risorsa"
L["Holds back the entries below it to save up a resource, while its conditions hold."] =
    "Trattiene le voci sotto per accumulare una risorsa, finché le sue condizioni sono soddisfatte."
L["Wait"] = "Attendi"
L["Recommends nothing for a moment, then goes on."] = "Non raccomanda nulla per un momento, poi continua."
L["Use Potion"] = "Usa pozione"
L["Recommends the potion you choose."] = "Raccomanda la pozione che scegli."
L["Cancel Buff"] = "Annulla potenziamento"
L["Recommends that you remove one of your buffs."] = "Raccomanda di rimuovere uno dei tuoi potenziamenti."
L["Cancel Action"] = "Annulla azione"
L["Lets the entries below stop the channel you name."] =
    "Permette alle voci sotto di fermare la canalizzazione che indichi."
L["Open Window"] = "Apri finestra"
L["Opens a rotation window, so that entries can test whether it is open."] =
    "Apre una finestra di rotazione, così le voci possono controllare se è aperta."
L["Close Window"] = "Chiudi finestra"
L["Closes a rotation window before its time is up."] =
    "Chiude una finestra di rotazione prima che il suo tempo sia finito."
L["Other"] = "Altro"
L["A line such as a sequence. Only its conditions can be changed here. Change the rest in the text of the priority."] =
    "Una riga come una sequenza. Qui si possono cambiare solo le sue condizioni. Cambia il resto nel testo della priorità."
L["Yes/No"] = "Sì/No"
L["Number"] = "Numero"
L["Whole Number"] = "Numero intero"
L["Seconds"] = "Secondi"
L["Text"] = "Testo"
L["In seconds."] = "In secondi."
L["Counts targets."] = "Conta i bersagli."
L["In points of the resource."] = "In punti della risorsa."
L["All of these are true:"] = "Tutti questi sono veri:"
L["Any of these is true:"] = "Almeno uno di questi è vero:"
L["None of these is true:"] = "Nessuno di questi è vero:"
L["Not all of these are true:"] = "Non tutti questi sono veri:"
L["(automatic group)"] = "(gruppo automatico)"
L["Always"] = "Sempre"
L["Must be a number."] = "Deve essere un numero."
L["Must be a whole number."] = "Deve essere un numero intero."
L["Must be a number of %s or more."] = "Deve essere un numero da %s in su."
L["Must be a number over %s."] = "Deve essere un numero maggiore di %s."
L["Must be a number of %s or less."] = "Deve essere un numero fino a %s."
L["Must be a number from %s to %s."] = "Deve essere un numero da %s a %s."
L["Must be a whole number of %s or more."] = "Deve essere un numero intero da %s in su."
L["Must be a whole number over %s."] = "Deve essere un numero intero maggiore di %s."
L["Must be a whole number of %s or less."] = "Deve essere un numero intero fino a %s."
L["Must be a whole number from %s to %s."] = "Deve essere un numero intero da %s a %s."
L["Now %s: must be a whole number to have an effect."] = "Ora %s: deve essere un numero intero per avere effetto."
L["Now %s: must be %s or more to have an effect."] = "Ora %s: deve essere da %s in su per avere effetto."
L["Now %s: must be over %s to have an effect."] = "Ora %s: deve essere maggiore di %s per avere effetto."
L["Now %s: must be %s or less to have an effect."] = "Ora %s: deve essere fino a %s per avere effetto."
L["Now %s: must be from %s to %s to have an effect."] = "Ora %s: deve essere da %s a %s per avere effetto."
L["A check is missing before %s."] = "Manca un controllo prima di %s."
L["A check is missing at the end."] = "Manca un controllo alla fine."
L["A number is missing."] = "Manca un numero."
L["A number is missing after %s."] = "Manca un numero dopo %s."
L["A number is missing before %s."] = "Manca un numero prima di %s."
L["Something is missing before %s. Join two checks with & or |."] =
    "Manca qualcosa prima di %s. Unisci due controlli con & o |."
L["This bracket is never closed. Add ) where it ends."] =
    "Questa parentesi non viene mai chiusa. Aggiungi ) dove finisce."
L["This bracket closes nothing. Remove it, or add ( before it."] =
    "Questa parentesi non chiude nulla. Rimuovila, o aggiungi ( prima."
L["Hekili cannot read %s here. Put the part it belongs to in brackets."] =
    "Hekili non può leggere %s qui. Metti tra parentesi la parte a cui appartiene."
L["Hekili cannot read this 'not'. Write ! and put the check in brackets."] =
    "Hekili non può leggere questo 'not'. Scrivi ! e metti il controllo tra parentesi."
L["Hekili cannot read %s. Remove it."] = "Hekili non può leggere %s. Rimuovilo."
L["Unknown name here: %s. Check its spelling."] = "Nome sconosciuto qui: %s. Controlla come è scritto."
L["The Not belongs to the bracket alone here. Put the whole check in brackets."] =
    "Qui il Non vale solo per la parentesi. Metti tutto il controllo tra parentesi."
L["The Not belongs to the name alone here. Put the whole check in brackets."] =
    "Qui il Non vale solo per il nome. Metti tutto il controllo tra parentesi."
L["== never compares two numbers. Use = instead."] = "== non confronta mai due numeri. Usa invece =."
L["A yes/no never equals a number. Use the name alone, or ! before it."] =
    "Un sì/no non è mai uguale a un numero. Usa solo il nome, o ! davanti."
L["This calculation is always true here, also when it is 0. Compare it with a number."] =
    "Questo calcolo qui è sempre vero, anche quando è 0. Confrontalo con un numero."
L["^ beside other operators is not read as it looks. Put each side in brackets."] =
    "^ accanto ad altri operatori non viene letto come sembra. Metti ogni lato tra parentesi."
L["%s is not allowed here."] = "%s non è permesso qui."
L["A bracket is never closed in this entry. Add ) where it ends."] =
    "In questa voce una parentesi non viene mai chiusa. Aggiungi ) dove finisce."
L["Focus Tier must be a whole number of 0 or more, not %s."] =
    "Livello di focus deve essere un numero intero da 0 in su, non %s."
L["There is no action list %s."] = "Non esiste la lista di azioni %s."
L["No entry runs the action list %s."] = "Nessuna voce esegue la lista di azioni %s."
L["Import switches this entry off. Take these out of its text: %s."] =
    "L'importazione disattiva questa voce. Togli dal suo testo: %s."
L["A rotation window takes no conditions. With them it stops working when you press Accept."] =
    "Una finestra di rotazione non ammette condizioni. Con esse smette di funzionare quando premi Accetta."
L["Import switches this entry off: no entry sets up the rotation window %s."] =
    "L'importazione disattiva questa voce: nessuna voce definisce la finestra di rotazione %s."
L["Caption text should be 20 characters or less."] = "Il testo della didascalia deve essere di 20 caratteri o meno."
L["Choose something for %s."] = "Scegli qualcosa per %s."
L["This is no entry. Begin it with actions+=/ or actions.list+=/ and an ability."] =
    "Questa non è una voce. Inizia con actions+=/ o actions.list+=/ e un'abilità."
L["Hekili does not know this and skips it."] = "Hekili non lo riconosce e lo salta."
L["An ability is missing after the =."] = "Manca un'abilità dopo =."
L["Too short"] = "Troppo corto"
L["Letters, digits and _ only"] = "Solo lettere, cifre e _"
L["Name already used"] = "Nome già in uso"
L["Only one entry can set up the rotation window %s."] = "Solo una voce può definire la finestra di rotazione %s."
L["No icon found. The ability's own icon is shown."] =
    "Nessuna icona trovata. Viene mostrata quella dell'abilità stessa."
L["Hekili cannot read this Target Condition. The entry uses only its Conditions. If it has none, it is skipped."] =
    "Hekili non può leggere questa condizione del bersaglio. La voce usa solo le sue condizioni. Se non ne ha, viene saltata."
L["This Target Condition has no effect: Hekili cannot compare enemies."] =
    "Questa condizione del bersaglio non ha effetto: Hekili non può confrontare i nemici."
L["This entry never suggests a target swap: Hekili cannot check %s for another enemy."] =
    "Questa voce non suggerisce mai un cambio bersaglio: Hekili non può verificare %s per un altro nemico."
L["This entry never suggests a target swap: its ability is not aimed at one enemy, or Hekili cannot check whether it works on another enemy."] =
    "Questa voce non suggerisce mai un cambio bersaglio: la sua abilità non è diretta a un solo nemico, oppure Hekili non può verificare se funziona su un altro nemico."
L["Hekili knows another enemy's health only in steps of 5%. Use a multiple of 5."] =
    "Hekili conosce la salute di un altro nemico solo a scatti del 5%. Usa un multiplo di 5."
L["%s sec"] = "%s s"
L["The value of %s"] = "Il valore di %s"
L["A yes/no condition."] = "Una condizione sì/no."
L["A number or a yes/no."] = "Un numero o un sì/no."
L["Category"] = "Categoria"
L["Property"] = "Proprietà"
L["Keyword"] = "Parola chiave"
L["Operator"] = "Operatore"
L["Option"] = "Opzione"
L["Entry Type"] = "Tipo di voce"

-- Hekili/Engine/Sim/Targets.lua
L["Enemy nameplates are off, so in this instance Hekili Forever counts only your target. Turn on Show Enemy Nameplates and Show All Nameplates."] =
    "Le barre dei nemici sono disattivate, quindi in questa istanza Hekili Forever conta solo il tuo bersaglio. Attiva Mostra barre dei nemici e Mostra tutte le barre."

-- Hekili/Options/ChatCommands.lua
L["Invalid command. Type '/hekili help' to see the available commands."] =
    "Comando non valido. Scrivi '/hekili help' per vedere i comandi disponibili."
L["Target Swap minimum time to die set to %d |4second:seconds;."] =
    "Tempo minimo di morte per il cambio bersaglio impostato a %d |4secondo:secondi;."
L["|cFF00FF00ON|r"] = "|cFF00FF00ATTIVO|r"
L["|cFFFF0000OFF|r"] = "|cFFFF0000DISATTIVO|r"
L["Target Swap toggle set to %s."] = "Cambio bersaglio impostato su %s."
L["Invalid input for 'cycle'. Use 'on', 'off', leave blank to toggle, or provide a whole number from 0 to 20 to set the minimum time to die."] =
    "Valore non valido per 'cycle'. Usa 'on', 'off', lascia vuoto per alternare, oppure scrivi un numero intero da 0 a 20 per impostare il tempo minimo di morte."
L["Invalid spec setting specified."] = "Impostazione di specializzazione non valida."
L["Invalid explicit state; use 'on' or 'off'."] = "Stato esplicito non valido; usa 'on' oppure 'off'."
L["PAUSED."] = "IN PAUSA."
L["UNPAUSED."] = "RIPRESO."
L["|cFFFFD100%s_%s|r is now %s."] = "|cFFFFD100%s_%s|r ora è %s."
L["Invalid sub-toggle specified."] = "Interruttore secondario non valido."
L["|cFFFFD100%s|r is now %s."] = "|cFFFFD100%s|r ora è %s."
L["Invalid toggle or setting specified."] = "Interruttore o impostazione non validi."
L["Your pack has been reset to default"] = "Il tuo pacchetto è stato riportato ai valori predefiniti"
L["Your UI displays have been restored to default positions and visibility."] =
    "I riquadri dell'interfaccia sono stati riportati alle posizioni e alla visibilità predefinite."
L["All standard toggles have been fixed (enabled), except 'mode' (unchanged)."] =
    "Tutti gli interruttori standard sono stati sistemati (attivati), tranne 'mode' (invariato)."
L["Interrupt display has been restored, set to separate mode, and interrupt tuning values reset."] =
    "Il riquadro delle interruzioni è stato ripristinato, impostato in modalità separata, e i valori di regolazione delle interruzioni sono stati azzerati."
L["%s matches several settings: %s."] = "%s corrisponde a più impostazioni: %s."
L["%s was not saved: your specialization has no priority selected."] =
    "%s non è stato salvato: nessuna priorità selezionata per la tua specializzazione."
L["%s set to %s."] = "%s impostato su %s."
L["%s set to |cFF00FF00ON|r."] = "%s impostato su |cFF00FF00ATTIVO|r."
L["%s set to |cFFFF0000OFF|r."] = "%s impostato su |cFFFF0000DISATTIVO|r."
L["Invalid input. Use 'on', 'off', or leave blank to toggle for toggle settings."] =
    "Valore non valido. Usa 'on', 'off', oppure lascia vuoto per alternare le impostazioni a interruttore."
L["%s set to |cFF00B4FF%.2f|r."] = "%s impostato su |cFF00B4FF%.2f|r."
L["Invalid value for %s. Must be between %.2f and %.2f."] =
    "Valore non valido per %s. Deve essere compreso tra %.2f e %.2f."
L["%s set to |cFF00B4FF%s|r."] = "%s impostato su |cFF00B4FF%s|r."
L["Invalid value for %s. Use one of: %s."] = "Valore non valido per %s. Usa uno tra: %s."
L["Your specialization has no presets."] = "La tua specializzazione non ha preimpostazioni."
L["No preset named '%s'. Presets: %s."] = "Nessuna preimpostazione chiamata '%s'. Preimpostazioni: %s."
L["Preset %s cannot be applied yet."] = "La preimpostazione %s non può ancora essere applicata."
L["Preset set to |cFFFFD100%s|r; unsaved changes discarded."] =
    "Preimpostazione applicata: |cFFFFD100%s|r; modifiche non salvate scartate."
L["Preset set to |cFFFFD100%s|r."] = "Preimpostazione applicata: |cFFFFD100%s|r."
L["Use |cFFFFD100/hekili set|r to adjust toggles, display modes, and specialization settings via chat commands or macros.\n\n"] =
    "Usa |cFFFFD100/hekili set|r per regolare interruttori, modalità dei riquadri e impostazioni di specializzazione tramite comandi in chat o macro.\n\n"
L["Toggle Options:\n - |cFFFFD100cooldowns|r, |cFFFFD100potions|r, |cFFFFD100interrupts|r, |cFFFFD100movement|r, etc.\n - Example commands:\n   - Enable Cooldowns: |cFFFFD100/hek set cooldowns on|r\n   - Disable Interrupts: |cFFFFD100/hek set interrupts off|r\n   - Toggle Defensives: |cFFFFD100/hek set defensives|r\n\n"] =
    "Opzioni degli interruttori:\n - |cFFFFD100cooldowns|r, |cFFFFD100potions|r, |cFFFFD100interrupts|r, |cFFFFD100movement|r, ecc.\n - Esempi di comandi:\n   - Attiva i Cooldown: |cFFFFD100/hek set cooldowns on|r\n   - Disattiva le Interruzioni: |cFFFFD100/hek set interrupts off|r\n   - Alterna le Difese: |cFFFFD100/hek set defensives|r\n\n"
L["Display Mode Control (currently |cFFFFD100%s|r):\n"] =
    "Controllo della modalità del riquadro (attualmente |cFFFFD100%s|r):\n"
L["unknown"] = "sconosciuta"
L[" - Toggle Mode: |cFFFFD100/hek set mode|r\n - Set specific mode:\n   - |cFFFFD100/hek set mode automatic|r\n   - |cFFFFD100/hek set mode single|r\n   - |cFFFFD100/hek set mode aoe|r\n   - |cFFFFD100/hek set mode dual|r\n   - |cFFFFD100/hek set mode reactive|r\n\n"] =
    " - Cambia modalità: |cFFFFD100/hek set mode|r\n - Imposta una modalità precisa:\n   - |cFFFFD100/hek set mode automatic|r\n   - |cFFFFD100/hek set mode single|r\n   - |cFFFFD100/hek set mode aoe|r\n   - |cFFFFD100/hek set mode dual|r\n   - |cFFFFD100/hek set mode reactive|r\n\n"
L["Target Swap Setting:\n - Toggle Target Swap: |cFFFFD100/hek set cycle|r\n - Set minimum time to die for target swaps: |cFFFFD100/hek set cycle #|r (0-20)\n - Enable: |cFFFFD100/hek set cycle on|r\n - Disable: |cFFFFD100/hek set cycle off|r\n\n"] =
    "Impostazione del cambio bersaglio:\n - Alterna il cambio bersaglio: |cFFFFD100/hek set cycle|r\n - Imposta il tempo minimo di morte per i cambi bersaglio: |cFFFFD100/hek set cycle #|r (0-20)\n - Attiva: |cFFFFD100/hek set cycle on|r\n - Disattiva: |cFFFFD100/hek set cycle off|r\n\n"
L["Specialization Settings for %s:\n"] = "Impostazioni di specializzazione per %s:\n"
L["your specialization"] = "la tua specializzazione"
L["|cFF00FF00ON"] = "|cFF00FF00ATTIVO"
L["|cFFFF0000OFF"] = "|cFFFF0000DISATTIVO"
L[" - |cFFFFD100%s|r = |cFF00FF00%.2f|r, min: %.2f, max: %.2f\n"] =
    " - |cFFFFD100%s|r = |cFF00FF00%.2f|r, min: %.2f, max: %.2f\n"
L["N/A"] = "N/D"
L[" - |cFFFFD100%s|r = |cFF00B4FF%s|r, one of: %s\n"] = " - |cFFFFD100%s|r = |cFF00B4FF%s|r, uno tra: %s\n"
L["\nExample commands for toggling specialization settings:\n - Toggle On/Off: |cFFFFD100/hek set spec %s|r\n - Enable: |cFFFFD100/hek set spec %s on|r\n - Disable: |cFFFFD100/hek set spec %s off|r\n"] =
    "\nEsempi di comandi per alternare le impostazioni di specializzazione:\n - Attiva/Disattiva: |cFFFFD100/hek set spec %s|r\n - Attiva: |cFFFFD100/hek set spec %s on|r\n - Disattiva: |cFFFFD100/hek set spec %s off|r\n"
L["\nExample command for setting numeric values:\n - Set to a value within range: |cFFFFD100/hek set spec %s #|r ( %d-%d)\n"] =
    "\nEsempio di comando per impostare valori numerici:\n - Imposta un valore nell'intervallo: |cFFFFD100/hek set spec %s #|r ( %d-%d)\n"
L["\nExample command for setting numeric values:\n - Set to a value within range: |cFFFFD100/hek set spec %s #|r ( %.1f-%.1f)\n"] =
    "\nEsempio di comando per impostare valori numerici:\n - Imposta un valore nell'intervallo: |cFFFFD100/hek set spec %s #|r ( %.1f-%.1f)\n"
L["Other available commands:\n - |cFFFFD100/hekili priority|r - View or change priority settings\n - |cFFFFD100/hekili profile|r - View or change profiles\n - |cFFFFD100/hekili move|r - Unlock or lock the UI for positioning\n - |cFFFFD100/hekili enable|r or |cFFFFD100/hekili disable|r - Enable or disable the addon\n"] =
    "Altri comandi disponibili:\n - |cFFFFD100/hekili priority|r - Vedi o cambia le impostazioni di priorità\n - |cFFFFD100/hekili profile|r - Vedi o cambia i profili\n - |cFFFFD100/hekili move|r - Sblocca o blocca l'interfaccia per spostarla\n - |cFFFFD100/hekili enable|r o |cFFFFD100/hekili disable|r - Attiva o disattiva l'addon\n"
L["Presets: |cFFFFD100/hek set preset name|r applies one of your specialization's presets (unsaved changes are discarded)."] =
    "Preimpostazioni: |cFFFFD100/hek set preset nome|r applica una delle preimpostazioni della tua specializzazione (le modifiche non salvate vengono scartate)."
L["Addon will now gather specialization information. Select all talents and use all abilities for best results."] =
    "L'addon ora raccoglierà le informazioni sulla specializzazione. Seleziona tutti i talenti e usa tutte le abilità per ottenere i risultati migliori."
L["Use |cFFFFD100/hekili profile name|r to swap profiles. Valid profile names are:"] =
    "Usa |cFFFFD100/hekili profile nome|r per cambiare profilo. I nomi di profilo validi sono:"
L["|cFF00FF00(current)|r"] = "|cFF00FF00(attuale)|r"
L["Invalid profile name. Please choose a valid profile."] = "Nome del profilo non valido. Scegli un profilo valido."
L["Set profile to |cFF00FF00%s|r."] = "Profilo impostato su |cFF00FF00%s|r."
L["Addon enabled."] = "Addon attivato."
L["Addon disabled."] = "Addon disattivato."
L["Cannot unlock UI elements in combat."] = "Non puoi sbloccare gli elementi dell'interfaccia in combattimento."
L["UI locked."] = "Interfaccia bloccata."
L["UI unlocked for movement."] = "Interfaccia sbloccata per lo spostamento."
L["Default displays and action lists restored."] = "Riquadri e liste di azioni predefiniti ripristinati."
L["Switched to the built-in default priority for your specialization: %s%s|r."] =
    "Passato alla priorità predefinita integrata per la tua specializzazione: %s%s|r."
L["No built-in default priority available for this specialization."] =
    "Nessuna priorità predefinita integrata disponibile per questa specializzazione."
L["Use |cFFFFD100/hekili priority name|r to change your current specialization's priority via command-line or macro."] =
    "Usa |cFFFFD100/hekili priority nome|r per cambiare la priorità della tua specializzazione attuale da riga di comando o con una macro."
L["\n\n|cFFFF0000You must have multiple priorities for your specialization to use this feature.|r"] =
    "\n\n|cFFFF0000Per usare questa funzione la tua specializzazione deve avere più priorità.|r"
L["\nValid priority |cFFFFD100name|rs are:"] = "\nI |cFFFFD100nomi|r di priorità validi sono:"
L["%s\n\nTo create a new priority, see |cFFFFD100/hekili|r > |cFFFFD100Priorities|r."] =
    "%s\n\nPer creare una nuova priorità, vai su |cFFFFD100/hekili|r > |cFFFFD100Priorità|r."
L["Priority set to %s%s|r."] = "Priorità impostata su %s%s|r."
L["No match found for priority '%s'.\nValid options are:"] =
    "Nessuna corrispondenza trovata per la priorità '%s'.\nLe opzioni valide sono:"
L["No specializations: your class has no Hekili Forever pack."] =
    "Nessuna specializzazione: la tua classe non ha un pacchetto di Hekili Forever."
L["Specialization set to |cFFFFD100%s|r."] = "Specializzazione impostata su |cFFFFD100%s|r."
L["No single specialization matches '%s'."] = "Nessuna specializzazione singola corrisponde a '%s'."
L["Use |cFFFFD100/hekili spec name|r to choose your specialization. They are:"] =
    "Usa |cFFFFD100/hekili spec nome|r per scegliere la tua specializzazione. Sono:"
L[" |cFF00FF00(current)|r"] = " |cFF00FF00(attuale)|r"
L[" (no priorities on Forever)"] = " (nessuna priorità su Forever)"

-- Hekili/Options/StyleOptions.lua
L["Primary"] = "Principale"
L["Queued"] = "In coda"
L["Now"] = "Ora"
L["Next"] = "Prossima"
L["Lane"] = "Corsia"
L["primary"] = "principale"
L["queued"] = "in coda"
L["now"] = "ora"
L["next"] = "prossima"
L["lane"] = "corsia"
L["AOE"] = "AOE"
L["Class |A:WhiteCircle-RaidBlips:16:16:0:0:%d:%d:%d|a #%s"] =
    "Classe |A:WhiteCircle-RaidBlips:16:16:0:0:%d:%d:%d|a #%s"
L["%s Icon"] = "Icona %s"
L["Width"] = "Larghezza"
L["Specify the width of the %s icon for each display."] = "Imposta la larghezza dell'icona %s per ogni riquadro."
L["Specify the width of the %s icon for your %s Display."] =
    "Imposta la larghezza dell'icona %s per il tuo riquadro %s."
L["Height"] = "Altezza"
L["Specify the height of the %s icon for each display."] = "Imposta l'altezza dell'icona %s per ogni riquadro."
L["Specify the height of the %s icon for your %s Display."] = "Imposta l'altezza dell'icona %s per il tuo riquadro %s."
L["Icon Zoom"] = "Zoom delle icone"
L["Select the zoom percentage for the icon textures in this display. (Roughly 30% will trim off the default Blizzard borders.)"] =
    "Scegli la percentuale di zoom per le texture delle icone di questo riquadro. (Circa il 30% toglie i bordi predefiniti di Blizzard.)"
L["Position"] = "Posizione"
L["Anchor Point"] = "Punto di ancoraggio"
L["X Offset"] = "Scostamento X"
L["Y Offset"] = "Scostamento Y"
L["Font and Style"] = "Carattere e stile"
L["Use Lowercase"] = "Usa minuscolo"
L["Enabled for Queued Icons"] = "Attivo per le icone in coda"
L["Use Different Settings for Queue"] = "Usa impostazioni diverse per la coda"
L["%s Font and Style"] = "Carattere e stile di %s"
L["Use Lowercase in Queue"] = "Usa minuscolo nella coda"
L["Keybinds"] = "Scorciatoie"
L["Options for keybinding text on displayed icons."] = "Opzioni per il testo delle scorciatoie sulle icone mostrate."
L["Size"] = "Dimensione"
L["The size of the controller button pictures, in pixels."] =
    "La dimensione delle immagini dei pulsanti del controller, in pixel."
L["Use %s Buttons"] = "Usa i pulsanti di %s"
L["%s Button Zoom"] = "Zoom dei pulsanti di %s"
L["The %s button textures generally have a significant amount of blank padding around them. Zooming in removes some of this padding to help the buttons fit on the icon.  The default is |cFFFFD1000.6|r."] =
    "Le texture dei pulsanti di %s hanno di solito parecchio margine vuoto intorno. Con lo zoom si toglie una parte di questo margine, così i pulsanti entrano meglio nell'icona.  Il valore predefinito è |cFFFFD1000.6|r."
L["Gamepad"] = "Gamepad"
L["Options for the controller button pictures shown for the game's gamepad action bars."] =
    "Opzioni per le immagini dei pulsanti del controller mostrate per le barre azioni del gamepad del gioco."
L["Border"] = "Bordo"
L["Enable/disable or set the color for icon borders.\n\nYou may want to disable this if you use Masque or other tools to skin your Hekili icons."] =
    "Attiva/disattiva o scegli il colore dei bordi delle icone.\n\nPuoi disattivarlo se usi Masque o altri strumenti per cambiare l'aspetto delle icone di Hekili."
L["If enabled, each icon in this display will have a thin border."] =
    "Se attivo, ogni icona di questo riquadro avrà un bordo sottile."
L["Border Thickness"] = "Spessore del bordo"
L["Determines the thickness (width) of the border.  Default is 1."] =
    "Determina lo spessore (larghezza) del bordo.  Il valore predefinito è 1."
L["Coloring Mode"] = "Modalità colore"
L["Specify whether to use Class or Custom color borders.\n\nClass-colored borders will automatically change to match the class you are playing."] =
    "Scegli se usare bordi del colore della Classe o Personalizzati.\n\nI bordi del colore della classe cambiano da soli in base alla classe che stai giocando."
L["Specify a Custom Color"] = "Scegli un colore personalizzato"
L["Custom Color"] = "Colore personalizzato"
L["When borders are enabled and the Coloring Mode is set to |cFFFFD100Custom Color|r, the border will use this color."] =
    "Quando i bordi sono attivi e la Modalità colore è su |cFFFFD100Colore personalizzato|r, il bordo userà questo colore."
L["Range"] = "Distanza"
L["Preferences for range-check warnings, if desired."] =
    "Preferenze per gli avvisi di controllo della distanza, se vuoi."
L["If enabled, the addon will provide a red warning highlight when you are not in range of your enemy."] =
    "Se attivo, l'addon mostrerà un'evidenziazione rossa di avviso quando non sei a portata del nemico."
L["Range Checking"] = "Controllo della distanza"
L["Select the kind of range checking and range coloring to be used by this display.\n\n|cFFFFD100Ability|r - Each ability is highlighted in red if that ability is out of range.\n\n|cFFFFD100Melee|r - All abilities are highlighted in red if you are out of melee range.\n\n|cFFFFD100Exclude|r - If an ability is not in-range, it will not be recommended."] =
    "Scegli il tipo di controllo della distanza e di colorazione usato da questo riquadro.\n\n|cFFFFD100Abilità|r - Ogni abilità è evidenziata in rosso se è fuori portata.\n\n|cFFFFD100Mischia|r - Tutte le abilità sono evidenziate in rosso se sei fuori dalla portata di mischia.\n\n|cFFFFD100Escludi|r - Se un'abilità non è a portata, non verrà consigliata."
L["Per Ability"] = "Per abilità"
L["Melee Range"] = "Portata di mischia"
L["Exclude Out-of-Range"] = "Escludi fuori portata"
L["Enable Overlay Glow"] = "Attiva il bagliore di sovrapposizione"
L["If enabled, when the ability for the first icon has an active glow (or overlay), it will also glow in this display."] =
    "Se attivo, quando l'abilità della prima icona ha un bagliore (o sovrapposizione) attivo, brillerà anche in questo riquadro."
L["Glow Style"] = "Stile del bagliore"
L["Select the glow style for your display."] = "Scegli lo stile del bagliore per il tuo riquadro."
L["Default Button Glow"] = "Bagliore predefinito del pulsante"
L["AutoCast Shine"] = "Scintillio AutoCast"
L["Pixel Glow"] = "Bagliore a pixel"
L["Select the coloring mode for this glow effect.\n\nClass-colored borders will automatically change to match the class you are playing."] =
    "Scegli la modalità colore per questo effetto di bagliore.\n\nI bordi del colore della classe cambiano da soli in base alla classe che stai giocando."
L["Use Default Color"] = "Usa il colore predefinito"
L["Glow Color"] = "Colore del bagliore"
L["Select the custom glow color for your display."] =
    "Scegli il colore personalizzato del bagliore per il tuo riquadro."
L["Enable Action Highlight"] = "Attiva l'evidenziazione dell'azione"
L["If enabled, the addon will apply the default highlight when the first recommended item/ability is currently queued."] =
    "Se attivo, l'addon applicherà l'evidenziazione predefinita quando il primo oggetto/abilità consigliato è già in coda."
L["If enabled, abilities that have active glows (or overlays) will also glow in your queue.\n\nThis may not be ideal, the glow may no longer be correct by that point in the future."] =
    "Se attivo, anche le abilità con bagliore (o sovrapposizione) attivo brilleranno nella tua coda.\n\nPotrebbe non essere l'ideale: il bagliore potrebbe non essere più corretto a quel punto nel futuro."
L["Glows"] = "Bagliori"
L["Preferences for Blizzard action button glows."] = "Preferenze per i bagliori dei pulsanti azione di Blizzard."
L["If enabled, when the first ability shown has a descriptive caption, the caption will be shown."] =
    "Se attivo, quando la prima abilità mostrata ha una didascalia descrittiva, la didascalia verrà mostrata."
L["If enabled, descriptive captions will be shown for queued abilities, if appropriate."] =
    "Se attivo, le didascalie descrittive verranno mostrate per le abilità in coda, se opportuno."
L["%s Position"] = "Posizione di %s"
L["Top"] = "In alto"
L["Bottom"] = "In basso"
L["Alignment"] = "Allineamento"
L["Left"] = "Sinistra"
L["Right"] = "Destra"
L["Center"] = "Centro"
L["Captions"] = "Didascalie"
L["Captions are brief descriptions sometimes (rarely) used in action lists to describe why the action is shown."] =
    "Le didascalie sono brevi descrizioni usate a volte (raramente) nelle liste di azioni per spiegare perché l'azione viene mostrata."
L["Targets"] = "Bersagli"
L["A target count indicator can be shown on the display's first recommendation."] =
    "Un indicatore del numero di bersagli può essere mostrato sulla prima raccomandazione del riquadro."
L["If enabled, the addon will show the number of active (or virtual) targets for this display."] =
    "Se attivo, l'addon mostrerà il numero di bersagli attivi (o virtuali) per questo riquadro."
L["Anchor To"] = "Ancora a"
L["Delays"] = "Ritardi"
L["When an ability is recommended some time in the future, a colored indicator or countdown timer can communicate that there is a delay."] =
    "Quando un'abilità è consigliata tra un po' di tempo, un indicatore colorato o un conto alla rovescia può mostrare che c'è un ritardo."
L["Fade as Unusable"] = "Sbiadisci se non utilizzabile"
L["Fade the primary icon when you should wait before using the ability, similar to when an ability is lacking required resources."] =
    "Sbiadisce l'icona principale quando dovresti aspettare prima di usare l'abilità, come quando mancano le risorse necessarie."
L["%s Desaturate"] = "%s Desatura"
L["Desaturate the primary icon when you should wait before using the ability."] =
    "Desatura l'icona principale quando dovresti aspettare prima di usare l'abilità."
L["If enabled, small indicators for target-swapping, aura-cancellation, etc. may appear on your primary icon."] =
    "Se attivo, sull'icona principale possono comparire piccoli indicatori per il cambio bersaglio, l'annullamento di un'aura, ecc."
L["If enabled, these indicators will appear on queued icons as well as the primary icon, when appropriate."] =
    "Se attivo, questi indicatori compariranno, quando opportuno, anche sulle icone in coda oltre che sull'icona principale."
L["Appearance"] = "Aspetto"
L["%s Appearance"] = "Aspetto di %s"
L["Specify the width of indicator icons."] = "Imposta la larghezza delle icone degli indicatori."
L["Specify the height of indicator icons."] = "Imposta l'altezza delle icone degli indicatori."
L["Select the zoom percentage for indicator icon textures. (Roughly 30% will trim off the default Blizzard borders.)"] =
    "Scegli la percentuale di zoom per le texture delle icone degli indicatori. (Circa il 30% toglie i bordi predefiniti di Blizzard.)"
L["Keep Aspect Ratio"] = "Mantieni le proporzioni"
L["When enabled, indicator icons will maintain their original aspect ratio when resized."] =
    "Se attivo, le icone degli indicatori mantengono le loro proporzioni originali quando vengono ridimensionate."
L["Indicators"] = "Indicatori"
L["Indicators are small icons that can indicate target-swapping or (rarely) cancelling auras."] =
    "Gli indicatori sono piccole icone che possono segnalare un cambio bersaglio o (raramente) l'annullamento di aure."

-- Hekili/Options/Options.lua
L["Healthstone"] = "Pietra della salute"
L["Null Cooldown"] = "Cooldown nullo"
L["Trinket #1"] = "Ninnolo #1"
L["Trinket #2"] = "Ninnolo #2"
L["Use Items"] = "Usa oggetti"
L["Minor CDs"] = "Cooldown minori"
L["Potions"] = "Pozioni"
L["Custom 1"] = "Personalizzato 1"
L["Custom 2"] = "Personalizzato 2"
L["Monochrome"] = "Monocromatico"
L["Monochrome, Outline"] = "Monocromatico, contorno"
L["Monochrome, Thick Outline"] = "Monocromatico, contorno spesso"
L["None"] = "Nessuno"
L["Outline"] = "Contorno"
L["Thick Outline"] = "Contorno spesso"
L["Font"] = "Carattere"
L["Style"] = "Stile"
L["Color"] = "Colore"
L["Top Left"] = "In alto a sinistra"
L["Top Right"] = "In alto a destra"
L["Bottom Left"] = "In basso a sinistra"
L["Bottom Right"] = "In basso a destra"
L["Left Top"] = "Sinistra in alto"
L["Left Bottom"] = "Sinistra in basso"
L["Right Top"] = "Destra in alto"
L["Right Bottom"] = "Destra in basso"
L["|cFF00FF00Checked|r"] = "|cFF00FF00Selezionato|r"
L["|cFFFF0000Unchecked|r"] = "|cFFFF0000Non selezionato|r"
L["Multiple"] = "Multiplo"
L["Allows editing of multiple displays at once.  Settings displayed are from the Primary display (other display settings are shown in the tooltip).\n\nCertain options are disabled when editing multiple displays."] =
    "Permette di modificare più riquadri insieme.  Le impostazioni mostrate sono quelle del riquadro Principale (le impostazioni degli altri riquadri sono nel suggerimento).\n\nAlcune opzioni sono disattivate quando modifichi più riquadri."
L["|cFF00FF00Primary|r"] = "|cFF00FF00Principale|r"
L["|cFFFF0000Primary|r"] = "|cFFFF0000Principale|r"
L["Changes |cFF00FF00will|r be applied to the Primary display."] =
    "Le modifiche |cFF00FF00verranno|r applicate al riquadro Principale."
L["Changes |cFFFF0000will not|r be applied to the Primary display."] =
    "Le modifiche |cFFFF0000non verranno|r applicate al riquadro Principale."
L["|cFF00FF00AOE|r"] = "|cFF00FF00AOE|r"
L["|cFFFF0000AOE|r"] = "|cFFFF0000AOE|r"
L["Changes |cFF00FF00will|r be applied to the AOE display."] =
    "Le modifiche |cFF00FF00verranno|r applicate al riquadro AOE."
L["Changes |cFFFF0000will not|r be applied to the AOE display."] =
    "Le modifiche |cFFFF0000non verranno|r applicate al riquadro AOE."
L[" |cFF00FF00Cooldowns|r"] = " |cFF00FF00Cooldown|r"
L[" |cFFFF0000Cooldowns|r"] = " |cFFFF0000Cooldown|r"
L["Changes |cFF00FF00will|r be applied to the Cooldowns display."] =
    "Le modifiche |cFF00FF00verranno|r applicate al riquadro Cooldown."
L["Changes |cFFFF0000will not|r be applied to the Cooldowns display."] =
    "Le modifiche |cFFFF0000non verranno|r applicate al riquadro Cooldown."
L[" |cFF00FF00Defensives|r"] = " |cFF00FF00Difese|r"
L[" |cFFFF0000Defensives|r"] = " |cFFFF0000Difese|r"
L["Changes |cFF00FF00will|r be applied to the Defensives display."] =
    "Le modifiche |cFF00FF00verranno|r applicate al riquadro Difese."
L["Changes |cFFFF0000will not|r be applied to the Defensives display."] =
    "Le modifiche |cFFFF0000non verranno|r applicate al riquadro Difese."
L[" |cFF00FF00Interrupts|r"] = " |cFF00FF00Interruzioni|r"
L[" |cFFFF0000Interrupts|r"] = " |cFFFF0000Interruzioni|r"
L["Changes |cFF00FF00will|r be applied to the Interrupts display."] =
    "Le modifiche |cFF00FF00verranno|r applicate al riquadro Interruzioni."
L["Changes |cFFFF0000will not|r be applied to the Interrupts display."] =
    "Le modifiche |cFFFF0000non verranno|r applicate al riquadro Interruzioni."
L["Icons"] = "Icone"
L["Includes display position, icon size/shape, etc."] =
    "Comprende posizione del riquadro, dimensione e forma delle icone, ecc."
L["If disabled, this display will not appear under any circumstances."] =
    "Se disattivato, questo riquadro non comparirà in nessun caso."
L["Select how this display draws its recommendations.  Each style has its own settings tabs."] =
    "Scegli come questo riquadro disegna le sue raccomandazioni.  Ogni stile ha le sue schede di impostazioni."
L["Apply ElvUI Cooldown Style to Primary Icon"] = "Applica lo stile cooldown di ElvUI all'icona principale"
L["If ElvUI is installed, you can apply the ElvUI cooldown style to your queued icons.\n\nDisabling this setting requires you to reload your UI (|cFFFFD100/reload|r)."] =
    "Se ElvUI è installato, puoi applicare lo stile cooldown di ElvUI alle tue icone in coda.\n\nPer disattivare questa impostazione devi ricaricare l'interfaccia (|cFFFFD100/reload|r)."
L["Sequences"] = "Sequenze"
L["When on, this display runs the priority's sequence and strict_sequence lines. When off, it skips them as if they were not in the priority. Free-form windows work either way.\n\nOn by default for Primary and AOE."] =
    "Se attivo, questo riquadro esegue le righe sequence e strict_sequence della priorità. Se disattivo, le salta come se non fossero nella priorità. Le finestre libere funzionano in entrambi i casi.\n\nAttivo di default per Principale e AOE."
L["Icons Shown"] = "Icone mostrate"
L["Specify the number of recommendations to show.  Each icon shows an additional step forward in time."] =
    "Imposta quante raccomandazioni mostrare.  Ogni icona mostra un passo in più avanti nel tempo."
L["Forecast Period"] = "Periodo di previsione"
L["Specify the amount of time that the addon can look forward to generate a recommendation.  For example, in a Cooldowns display, if this is set to |cFFFFD10015|r (default), then a cooldown ability could start to appear when it has 15 seconds remaining on its cooldown and its usage conditions are met.\n\nIf set to a very short period of time, recommendations may be prevented due to having no abilities off cooldown with resource requirements and usage conditions met."] =
    "Imposta quanto tempo in avanti l'addon può guardare per generare una raccomandazione.  Per esempio, in un riquadro Cooldown, se è impostato su |cFFFFD10015|r (predefinito), un'abilità con cooldown può cominciare a comparire quando le restano 15 secondi di cooldown e le sue condizioni di utilizzo sono soddisfatte.\n\nSe lo imposti su un tempo molto breve, le raccomandazioni potrebbero essere bloccate perché nessuna abilità è fuori cooldown con i requisiti di risorse e le condizioni di utilizzo soddisfatti."
L["X"] = "X"
L["Set the horizontal position for this display's primary icon relative to the center of the screen.  Negative values will move the display left; positive values will move it to the right."] =
    "Imposta la posizione orizzontale dell'icona principale di questo riquadro rispetto al centro dello schermo.  I valori negativi spostano il riquadro a sinistra; quelli positivi a destra."
L["Y"] = "Y"
L["Set the vertical position for this display's primary icon relative to the center of the screen.  Negative values will move the display down; positive values will move it up."] =
    "Imposta la posizione verticale dell'icona principale di questo riquadro rispetto al centro dello schermo.  I valori negativi spostano il riquadro in basso; quelli positivi in alto."
L["Display Frame Layer"] = "Livello del riquadro"
L["Strata"] = "Strato"
L["Frame Strata determines which graphical layer that this display is drawn on.\n\nThe default layer is |cFFFFD100MEDIUM|r."] =
    "Lo strato del riquadro determina su quale livello grafico viene disegnato questo riquadro.\n\nIl livello predefinito è |cFFFFD100MEDIUM|r."
L["Modern"] = "Moderno"
L["The game's own truth painted over this display's icons, whatever its style."] =
    "La verità del gioco stesso dipinta sopra le icone di questo riquadro, qualunque sia il suo stile."
L["Experimental. Keeps this display's style and settings, and adds the game's own cooldown swipes, an immediate grey when the game says an ability cannot be used yet, and a gold glow on the next ability when the game lights its proc. Hekili still decides what to show."] =
    "Sperimentale. Mantiene lo stile e le impostazioni di questo riquadro e aggiunge i cooldown veri del gioco, un grigio immediato quando il gioco dice che un'abilità non può ancora essere usata e un bagliore dorato sull'abilità successiva quando il gioco accende il suo proc. Hekili decide comunque cosa mostrare."
L["Modern (game truth)"] = "Moderno (verità del gioco)"
L["Turn the Modern overlays on for this display. Turn it off to go back to the plain style."] =
    "Attiva le sovrapposizioni Moderno per questo riquadro. Disattivalo per tornare allo stile semplice."
L["Real Cooldown Swipes"] = "Cooldown reali"
L["Show the game's own cooldown on an icon while it runs, instead of Hekili's estimate."] =
    "Mostra su un'icona il cooldown vero del gioco mentre è in corso, invece della stima di Hekili."
L["Grey When Not Usable"] = "Grigio se non utilizzabile"
L["Grey an icon as soon as the game says the ability cannot be used yet (short of resource, or its proc or condition is not up)."] =
    "Rende grigia un'icona appena il gioco dice che l'abilità non può ancora essere usata (risorse insufficienti, oppure il suo proc o la sua condizione non sono attivi)."
L["Proc Glow"] = "Bagliore del proc"
L["Glow the next ability (and the focus ability) when the game lights its proc. An alternative to the display style's own proc glow: never shown on a greyed icon, and only on the next and focus icons. Turn the style's own glow off when you use this."] =
    "Fa brillare l'abilità successiva (e quella del focus) quando il gioco accende il suo proc. È un'alternativa al bagliore del proc dello stile del riquadro: non compare mai su un'icona grigia e solo sulle icone successiva e focus. Disattiva il bagliore dello stile quando usi questa opzione."
L["Visibility"] = "Visibilità"
L["Visibility and transparency settings in PvE / PvP."] = "Impostazioni di visibilità e trasparenza in PvE / PvP."
L["Advanced"] = "Avanzate"
L["If checked, options are provided to fine-tune display visibility and transparency."] =
    "Se selezionato, compaiono opzioni per regolare con precisione visibilità e trasparenza del riquadro."
L["PvE Alpha"] = "Opacità PvE"
L["Set the transparency of the display when in PvE environments.  If set to 0, the display will not appear in PvE."] =
    "Imposta la trasparenza del riquadro negli ambienti PvE.  Se è 0, il riquadro non compare in PvE."
L["PvP Alpha"] = "Opacità PvP"
L["Set the transparency of the display when in PvP environments.  If set to 0, the display will not appear in PvP."] =
    "Imposta la trasparenza del riquadro negli ambienti PvP.  Se è 0, il riquadro non compare in PvP."
L["PvE"] = "PvE"
L["If non-zero, this display is shown with the specified level of opacity by default."] =
    "Se diverso da zero, questo riquadro è mostrato per impostazione predefinita con il livello di opacità indicato."
L["If non-zero, this display is shown with the specified level of opacity in PvE combat."] =
    "Se diverso da zero, questo riquadro è mostrato con il livello di opacità indicato nel combattimento PvE."
L["If non-zero, this display is shown with the specified level of opacity when you have an attackable PvE target."] =
    "Se diverso da zero, questo riquadro è mostrato con il livello di opacità indicato quando hai un bersaglio PvE attaccabile."
L["Combat w/ Target"] = "Combattimento con bersaglio"
L["If non-zero, this display is shown with the specified level of opacity when you are in combat and have an attackable PvE target."] =
    "Se diverso da zero, questo riquadro è mostrato con il livello di opacità indicato quando sei in combattimento e hai un bersaglio PvE attaccabile."
L["Hide When Mounted"] = "Nascondi in sella"
L["If checked, the display will not be visible when you are mounted when out of combat."] =
    "Se selezionato, il riquadro non sarà visibile quando sei in sella fuori dal combattimento."
L["PvP"] = "PvP"
L["If non-zero, this display is shown with the specified level of opacity in PvP combat."] =
    "Se diverso da zero, questo riquadro è mostrato con il livello di opacità indicato nel combattimento PvP."
L["If non-zero, this display is shown with the specified level of opacity when you have an attackable PvP target."] =
    "Se diverso da zero, questo riquadro è mostrato con il livello di opacità indicato quando hai un bersaglio PvP attaccabile."
L["If non-zero, this display is shown with the specified level of opacity when you are in combat and have an attackable PvP target."] =
    "Se diverso da zero, questo riquadro è mostrato con il livello di opacità indicato quando sei in combattimento e hai un bersaglio PvP attaccabile."
L["If checked, the display will not be visible when you are mounted unless you are in combat."] =
    "Se selezionato, il riquadro non sarà visibile quando sei in sella, a meno che tu non sia in combattimento."
L["Displays"] = "Riquadri"
L["Hekili Forever has up to five built-in displays (identified in blue) that can display different kinds of recommendations.  The addon's recommendations are based upon the Priorities that are generally (but not exclusively) based on SimulationCraft profiles so that you can compare your performance to the results of your simulations."] =
    "Hekili Forever ha fino a cinque riquadri integrati (indicati in blu) che possono mostrare diversi tipi di raccomandazioni.  Le raccomandazioni dell'addon si basano sulle Priorità, che in genere (ma non solo) derivano dai profili di SimulationCraft, così puoi confrontare le tue prestazioni con i risultati delle tue simulazioni."
L["Notification Panel"] = "Pannello notifiche"
L["The Notification Panel provides brief updates when settings are changed or toggled while in combat."] =
    "Il Pannello notifiche dà brevi aggiornamenti quando le impostazioni vengono cambiate o alternate durante il combattimento."
L["|cFF1EFF00Notification Panel|r"] = "|cFF1EFF00Pannello notifiche|r"
L["Enter the horizontal position of the notification panel, relative to the center of the screen.  Negative values move the panel left; positive values move the panel right."] =
    "Inserisci la posizione orizzontale del pannello notifiche rispetto al centro dello schermo.  I valori negativi spostano il pannello a sinistra; quelli positivi a destra."
L["Enter the vertical position of the notification panel, relative to the center of the screen.  Negative values move the panel down; positive values move the panel up."] =
    "Inserisci la posizione verticale del pannello notifiche rispetto al centro dello schermo.  I valori negativi spostano il pannello in basso; quelli positivi in alto."
L["Fonts"] = "Caratteri"
L["Changing the font below will modify |cFFFF0000ALL|r text on all displays.\nTo modify one bit of text individually, select the Display (at left) and select the appropriate text."] =
    "Cambiando il carattere qui sotto modificherai |cFFFF0000TUTTI|r i testi di tutti i riquadri.\nPer modificare un singolo testo, scegli il Riquadro (a sinistra) e poi il testo che ti interessa."
L["Action Bar Glow"] = "Bagliore sulla barra azioni"
L["Preferences for the glow around your action bar buttons."] =
    "Preferenze per il bagliore intorno ai pulsanti della tua barra azioni."
L["|cFF1EFF00Action Bar Glow|r"] = "|cFF1EFF00Bagliore sulla barra azioni|r"
L["Glows the real buttons on your action bars that cast the first recommendation of a display, and the second recommendation's in another color. It works with the display itself hidden."] =
    "Fa brillare i pulsanti veri delle tue barre azioni che lanciano la prima raccomandazione di un riquadro, e quelli della seconda raccomandazione con un altro colore. Funziona anche con il riquadro nascosto."
L["If enabled, the action buttons that cast the followed display's first recommendation glow."] =
    "Se attivo, brillano i pulsanti azione che lanciano la prima raccomandazione del riquadro seguito."
L["Follow Display"] = "Segui riquadro"
L["The display whose recommendations the glow follows."] = "Il riquadro di cui il bagliore segue le raccomandazioni."
L["In Combat Only"] = "Solo in combattimento"
L["If enabled, the buttons glow only while you are in combat."] =
    "Se attivo, i pulsanti brillano solo mentre sei in combattimento."
L["Now Color"] = 'Colore "ora"'
L["The glow on the buttons of the first recommendation."] = "Il bagliore sui pulsanti della prima raccomandazione."
L["Glow the next recommendation"] = "Fai brillare la raccomandazione successiva"
L["If enabled, the buttons of the second recommendation glow too, in the next color."] =
    'Se attivo, brillano anche i pulsanti della seconda raccomandazione, con il colore "prossima".'
L["Next Color"] = 'Colore "prossima"'
L["The glow on the buttons of the second recommendation."] = "Il bagliore sui pulsanti della seconda raccomandazione."
L["Sharing"] = "Condivisione"
L["Share Styles"] = "Condividi gli stili"
L["Your display styles can be shared with other addon users with these export strings.\n\nYou can also import a shared export string here."] =
    "Puoi condividere gli stili dei tuoi riquadri con altri utenti dell'addon con queste stringhe di esportazione.\n\nQui puoi anche importare una stringa di esportazione condivisa."
L["|cFF1EFF00Share Styles|r"] = "|cFF1EFF00Condividi gli stili|r"
L["Your display options can be shared with other addon users with these export strings.\n\nYou can also import a shared export string here."] =
    "Puoi condividere le opzioni dei tuoi riquadri con altri utenti dell'addon con queste stringhe di esportazione.\n\nQui puoi anche importare una stringa di esportazione condivisa."
L["Import"] = "Importa"
L["Select a saved Style or paste an import string in the box provided."] =
    "Scegli uno Stile salvato oppure incolla una stringa di importazione nella casella."
L["Import String"] = "Stringa di importazione"
L["Select a Saved Style"] = "Scegli uno Stile salvato"
L["Import Style"] = "Importa stile"
L["The Import String provided could not be decompressed.\n"] =
    "Non è stato possibile decomprimere la stringa di importazione fornita.\n"
L["The imported style will create the following display(s):  "] = "Lo stile importato creerà questi riquadri:  "
L["The imported style will overwrite the following display(s):  "] =
    "Lo stile importato sovrascriverà questi riquadri:  "
L["Apply Changes"] = "Applica le modifiche"
L["Reset"] = "Reimposta"
L["Imported settings were successfully applied!\n\nClick Reset to start over, if needed."] =
    "Le impostazioni importate sono state applicate!\n\nSe serve, clicca Reimposta per ricominciare."
L["Export"] = "Esporta"
L["Select the display style settings to export, then click Export Styles to generate an export string."] =
    "Scegli le impostazioni di stile dei riquadri da esportare, poi clicca Esporta stili per generare una stringa di esportazione."
L["Export Style"] = "Esporta stile"
L["Style String"] = "Stringa dello stile"
L["You can copy the above string to share your selected display style settings, or use the options below to store these settings (to be retrieved at a later date)."] =
    "Puoi copiare la stringa qui sopra per condividere le impostazioni di stile scelte, oppure usare le opzioni qui sotto per conservarle (e recuperarle più avanti)."
L["Save Style"] = "Salva stile"
L["Style Name"] = "Nome dello stile"
L["Store Export String"] = "Conserva la stringa di esportazione"
L["By storing your export string, you can save these display settings and retrieve them later if you make changes to your settings.\n\nThe stored style can be retrieved from any of your characters, even if you are using different profiles."] =
    "Conservando la tua stringa di esportazione puoi salvare queste impostazioni dei riquadri e recuperarle più tardi se cambi le tue impostazioni.\n\nLo stile conservato può essere recuperato da qualsiasi tuo personaggio, anche se usi profili diversi."
L["There is already a style with the name '%s' -- overwrite it?"] =
    "Esiste già uno stile con il nome '%s' -- sovrascriverlo?"
L["Restart"] = "Ricomincia"
L["Paste your SimulationCraft action priority list or profile here."] =
    "Incolla qui la tua lista di priorità di azioni o il tuo profilo SimulationCraft."
L["The import for '%s' required some automated changes."] =
    "L'importazione di '%s' ha richiesto alcune modifiche automatiche."
L["List '%s' line %d: %s: %s; entry disabled."] = "Lista '%s' riga %d: %s: %s; voce disattivata."
L["This profile is missing support for generic trinkets.  It is recommended that every priority includes either:\n - [Use Items], which includes any trinkets not explicitly included in the priority; or\n - [Trinket 1] and [Trinket 2], which will recommend the trinket for the numbered slot."] =
    "In questo profilo manca il supporto per i ninnoli generici.  Si consiglia che ogni priorità includa:\n - [Usa oggetti], che comprende tutti i ninnoli non inclusi esplicitamente nella priorità; oppure\n - [Ninnolo 1] e [Ninnolo 2], che consiglieranno il ninnolo dello slot numerato."
L["No action lists were imported from this profile."] =
    "Da questo profilo non è stata importata nessuna lista di azioni."
L["Imported %s action lists."] = "Importate %s liste di azioni."
L["Disable %s"] = "Disattiva %s"
L["If checked, this ability will |cffff0000NEVER|r be recommended by the addon.  This can cause issues for some specializations, if other abilities depend on you using |W%s|w."] =
    "Se selezionato, questa abilità non verrà |cffff0000MAI|r consigliata dall'addon.  Questo può causare problemi ad alcune specializzazioni, se altre abilità dipendono dal fatto che tu usi |W%s|w."
L["Boss Encounter Only"] = "Solo negli scontri con i boss"
L["If checked, the addon will not recommend |W%s|w unless you are in a boss fight (or encounter).  If left unchecked, |W%s|w can be recommended in any type of fight."] =
    "Se selezionato, l'addon non consiglierà |W%s|w a meno che tu non sia in uno scontro con un boss (o incontro).  Se non è selezionato, |W%s|w può essere consigliato in qualsiasi tipo di scontro."
L["Override Keybind Text"] = "Sostituisci il testo della scorciatoia"
L["If specified, the addon will show this text in place of the auto-detected keybind text when recommending this ability.  This can be helpful if your keybinds are detected incorrectly or is found on multiple action bars."] =
    "Se compilato, l'addon mostrerà questo testo al posto della scorciatoia rilevata automaticamente quando consiglia questa abilità.  Può servire se le tue scorciatoie vengono rilevate male o si trovano su più barre azioni."
L["%s\n|cFFFFD100%s|r detected on action page |cFFFFD100%d."] =
    "%s\n|cFFFFD100%s|r rilevato nella pagina azioni |cFFFFD100%d."
L["\n|cFFFFD100No keybind detected for this ability.|r"] =
    "\n|cFFFFD100Nessuna scorciatoia rilevata per questa abilità.|r"
L["Keybindings should be no longer than 20 characters in length."] =
    "Le scorciatoie non devono superare i 20 caratteri."
L["Require Toggle"] = "Richiede interruttore"
L["Specify a required toggle for this action to be used in the addon action list.  When toggled off, abilities are treated as unusable and the addon will pretend they are on cooldown (unless specified otherwise)."] =
    "Indica un interruttore richiesto perché questa azione venga usata nella lista di azioni dell'addon.  Quando l'interruttore è spento, le abilità sono considerate inutilizzabili e l'addon farà finta che siano in cooldown (salvo diversa indicazione)."
L["Default |cffffd100(%s)|r"] = "Predefinito |cffffd100(%s)|r"
L["Minimum Targets"] = "Bersagli minimi"
L["If set above zero, the addon will only allow %s to be recommended, if there are at least this many detected enemies.  All other action list conditions must also be met.\nSet to zero to ignore."] =
    "Se è maggiore di zero, l'addon consiglierà %s solo se sono stati rilevati almeno questi nemici.  Devono essere soddisfatte anche tutte le altre condizioni della lista di azioni.\nImposta a zero per ignorare."
L["Maximum Targets"] = "Bersagli massimi"
L["If set above zero, the addon will only allow %s to be recommended if there are this many detected enemies (or fewer).  All other action list conditions must also be met.\nSet to zero to ignore."] =
    "Se è maggiore di zero, l'addon consiglierà %s solo se sono stati rilevati questi nemici (o meno).  Devono essere soddisfatte anche tutte le altre condizioni della lista di azioni.\nImposta a zero per ignorare."
L["Maximum Applications"] = "Applicazioni massime"
L["If set above zero, this ability will not be recommended when it has been applied to this number of targets (or more). If the aura is refreshable on your current target, this limit is ignored.\n\nSet to zero to ignore this limit."] =
    "Se è maggiore di zero, questa abilità non verrà consigliata quando è stata applicata a questo numero di bersagli (o più). Se l'aura può essere rinnovata sul tuo bersaglio attuale, questo limite viene ignorato.\n\nImposta a zero per ignorare questo limite."
L["Clash"] = "Anticipo"
L["If set above zero, the addon will pretend %s has come off cooldown this much sooner than it actually has.  This can be helpful when an ability is very high priority and you want the addon to prefer it over abilities that are available sooner."] =
    "Se è maggiore di zero, l'addon farà finta che %s sia uscito dal cooldown con questo anticipo rispetto a quando succede davvero.  Può servire quando un'abilità ha una priorità molto alta e vuoi che l'addon la preferisca alle abilità disponibili prima."
L["If checked, this ability will |cffff0000NEVER|r be recommended by the addon.  This can cause issues for some specializations, if other abilities depend on you using %s."] =
    "Se selezionato, questa abilità non verrà |cffff0000MAI|r consigliata dall'addon.  Questo può causare problemi ad alcune specializzazioni, se altre abilità dipendono dal fatto che tu usi %s."
L["If checked, the addon will not recommend %s unless you are in a boss fight (or encounter).  If left unchecked, %s can be recommended in any type of fight."] =
    "Se selezionato, l'addon non consiglierà %s a meno che tu non sia in uno scontro con un boss (o incontro).  Se non è selezionato, %s può essere consigliato in qualsiasi tipo di scontro."
L["|cFFFFD100(GLOBAL)|r When Cooldowns Shown Separately, Use Actual Cooldown"] =
    "|cFFFFD100(GLOBALE)|r Quando i Cooldown sono mostrati separatamente, usa il cooldown reale"
L["If checked |cFFFFD100and|r Cooldowns are Shown Separately |cFFFFD100and|r Cooldowns are enabled, the addon will |cFFFF0000NOT|r pretend your cooldown abilities are fully on cooldown.\n\nThis may help resolve scenarios where abilities become desynchronized due to behavior differences between the Cooldowns display and your other displays.\n\nSee |cFFFFD100Toggles|r > |cFFFFD100Cooldowns|r for the |cFFFFD100Cooldown: Show Separately|r feature."] =
    "Se selezionato |cFFFFD100e|r i Cooldown sono mostrati separatamente |cFFFFD100e|r i Cooldown sono attivi, l'addon |cFFFF0000NON|r farà finta che le tue abilità con cooldown siano completamente in cooldown.\n\nPuò aiutare a risolvere i casi in cui le abilità si desincronizzano a causa di differenze di comportamento tra il riquadro Cooldown e gli altri riquadri.\n\nVedi |cFFFFD100Interruttori|r > |cFFFFD100Cooldown|r per la funzione |cFFFFD100Cooldown: mostra separatamente|r."
L["%s\n|cFFFFD100No keybind detected for this ability.|r"] =
    "%s\n|cFFFFD100Nessuna scorciatoia rilevata per questa abilità.|r"
L["Keybindings should be no longer than 6 characters in length."] = "Le scorciatoie non devono superare i 6 caratteri."
L["Icon Replacement"] = "Sostituzione dell'icona"
L["If specified, the addon will attempt to load this texture instead of the default icon.  This can be a texture ID or a path to a texture file.\n\nLeave blank and press Enter to reset to the default icon."] =
    "Se compilato, l'addon cercherà di caricare questa texture al posto dell'icona predefinita.  Può essere l'ID di una texture o il percorso di un file di texture.\n\nLascia vuoto e premi Invio per tornare all'icona predefinita."
L["If checked, the addon will not recommend %s via [Use Items] unless you are in a boss fight (or encounter).  If left unchecked, %s can be recommended in any type of fight."] =
    "Se selezionato, l'addon non consiglierà %s tramite [Usa oggetti] a meno che tu non sia in uno scontro con un boss (o incontro).  Se non è selezionato, %s può essere consigliato in qualsiasi tipo di scontro."
L["If specified, the addon will show this text in place of the auto-detected keybind text when recommending this ability.  This can be helpful if the addon incorrectly detects your keybindings."] =
    "Se compilato, l'addon mostrerà questo testo al posto della scorciatoia rilevata automaticamente quando consiglia questa abilità.  Può servire se l'addon rileva male le tue scorciatoie."
L["Default |cffffd100(none)|r"] = "Predefinito |cffffd100(nessuno)|r"
L["If set above zero, the addon will only allow %s to be recommended via [Use Items] if there are at least this many detected enemies.\nSet to zero to ignore."] =
    "Se è maggiore di zero, l'addon consiglierà %s tramite [Usa oggetti] solo se sono stati rilevati almeno questi nemici.\nImposta a zero per ignorare."
L["If set above zero, the addon will only allow %s to be recommended via [Use Items] if there are this many detected enemies (or fewer).\nSet to zero to ignore."] =
    "Se è maggiore di zero, l'addon consiglierà %s tramite [Usa oggetti] solo se sono stati rilevati questi nemici (o meno).\nImposta a zero per ignorare."
L["The Cooldown Manager is not available: %s"] = "Il Gestore dei cooldown non è disponibile: %s"
L["The Cooldown Manager is not available."] = "Il Gestore dei cooldown non è disponibile."
L["On a bar: Hekili reads when it is up, and its stacks from Tracked Buffs and Tracked Bars."] =
    "Su una barra: Hekili legge quando è attiva, e i suoi accumuli, da Benefici tracciati e Barre tracciate."
L["Not on a bar: Hekili estimates it. Show it in the game's Cooldown Settings, or let Hekili arrange the Cooldown Manager."] =
    "Non su una barra: Hekili la stima. Mostrala nelle Impostazioni del tempo di recupero del gioco, oppure lascia che Hekili organizzi il Gestore dei cooldown."
L["The Hekili layout is written and your own layout is saved. Reload to switch to it."] =
    "Il layout Hekili è scritto e il tuo layout è salvato. Ricarica per passare al layout Hekili."
L["Checking the Hekili layout after the reload."] = "Verifica del layout Hekili dopo il ricaricamento."
L['Hekili arranges the Cooldown Manager: its layout "Hekili" is active and hidden. You can reorder it or add your own entries; keep the auras Hekili reads on Tracked Bars. Your own layout is saved.'] =
    'Hekili organizza il Gestore dei cooldown: il suo layout "Hekili" è attivo e nascosto. Puoi riordinarlo o aggiungere voci tue; tieni in Barre tracciate le aure che Hekili legge. Il tuo layout è salvato.'
L["An aura Hekili reads is not in the Hekili layout yet: update it (a reload)."] =
    "Un'aura che Hekili legge non è ancora nel layout Hekili: aggiornalo (serve un ricaricamento)."
L["You switched to another Cooldown Manager layout, so Hekili reads that one. To use the Hekili layout again, open /hekili > Cooldown Manager."] =
    "Hai scelto un altro layout del Gestore dei cooldown, quindi Hekili legge quello. Per usare di nuovo il layout Hekili, apri /hekili > Gestore dei cooldown."
L["Hekili stopped managing your Cooldown Manager because its layout was changed or removed in Cooldown Settings. To set it up again, open /hekili > Cooldown Manager."] =
    "Hekili ha smesso di gestire il tuo Gestore dei cooldown perché il suo layout è stato modificato o rimosso nelle Impostazioni del tempo di recupero. Per configurarlo di nuovo, apri /hekili > Gestore dei cooldown."
L["Hekili stopped managing your Cooldown Manager because the Hekili layout no longer shows %s on a Tracked Bar. Put it back in Cooldown Settings, or open /hekili > Cooldown Manager and click Update or Restore."] =
    "Hekili ha smesso di gestire il tuo Gestore dei cooldown perché il layout Hekili non mostra più %s in Barre tracciate. Rimettila nelle Impostazioni del tempo di recupero, oppure apri /hekili > Gestore dei cooldown e fai clic su Aggiorna o Ripristina."
L["The Cooldown Manager is turned off, so Hekili has to estimate your auras. Turn it on in the game options for better recommendations."] =
    "Il Gestore dei cooldown è disattivato, quindi Hekili deve stimare le tue aure. Attivalo nelle opzioni di gioco per raccomandazioni migliori."
L["The Hekili layout did not take after the reload, so your own layout is still in use. To try again, open /hekili > Cooldown Manager."] =
    "Il layout Hekili non si è applicato dopo il ricaricamento, quindi è ancora in uso il tuo layout. Per riprovare, apri /hekili > Gestore dei cooldown."
L["The restore did not take: the Hekili layout is back after the reload. To try again, open /hekili > Cooldown Manager and click Restore."] =
    "Il ripristino non si è applicato: dopo il ricaricamento il layout Hekili è tornato. Per riprovare, apri /hekili > Gestore dei cooldown e fai clic su Ripristina."
L["Not in combat: try again after combat."] = "Non disponibile in combattimento: riprova dopo il combattimento."
L["No free layout slot (5 of 5 used): delete one in the game's Cooldown Settings, then try again."] =
    "Nessuno spazio libero per i layout (5 su 5 usati): eliminane uno nelle Impostazioni del tempo di recupero del gioco, poi riprova."
L["Turn on the Cooldown Manager in the game options first."] =
    "Prima attiva il Gestore dei cooldown nelle opzioni di gioco."
L["The Cooldown Manager offers none of the auras Hekili reads for this priority: nothing to arrange."] =
    "Il Gestore dei cooldown non offre nessuna delle aure che Hekili legge per questa priorità: niente da organizzare."
L["The layout write did not read back as written. Hekili tried to put back what was there."] =
    "Il layout scritto non si rilegge come è stato scritto. Hekili ha provato a rimettere ciò che c'era."
L["Nothing to restore."] = "Niente da ripristinare."
L["This game client has no Cooldown Manager layout support: nothing was changed."] =
    "Questo client di gioco non supporta i layout del Gestore dei cooldown: non è stato cambiato nulla."
L["The Cooldown Manager's saved layouts cannot be read: nothing was changed."] =
    "I layout salvati del Gestore dei cooldown non si possono leggere: non è stato cambiato nulla."
L["Reload now to finish the Cooldown Manager layout."] =
    "Ricarica ora per completare il layout del Gestore dei cooldown."
L["Reload now"] = "Ricarica ora"
L["Later"] = "Più tardi"
L["Your own layout is written back. Reload to finish."] = "Il tuo layout è stato riscritto. Ricarica per completare."
L["Update the Hekili layout"] = "Aggiorna il layout Hekili"
L["Use the Hekili layout"] = "Usa il layout Hekili"
L["Let Hekili arrange the Cooldown Manager"] = "Lascia che Hekili organizzi il Gestore dei cooldown"
L["Turn on the Cooldown Manager in the game options: it tells Hekili when your buffs and debuffs are up."] =
    "Attiva il Gestore dei cooldown nelle opzioni del gioco: dice a Hekili quando i tuoi potenziamenti e penalità sono attivi."
L["Activate %s"] = "Attiva %s"
L["Recommend for %s from now on. The choice is kept for your current talent tree: a talent swap to another tree activates the specialization chosen for that one (also |cFFFFD100/hekili spec name|r)."] =
    "Da ora in poi consiglia per %s. La scelta viene mantenuta per il tuo albero di talenti attuale: se cambi talenti passando a un altro albero, si attiva la specializzazione scelta per quello (anche con |cFFFFD100/hekili spec nome|r)."
L["|cFFFFD100Active|r"] = "|cFFFFD100Attiva|r"
L["Specialization Settings"] = "Impostazioni di specializzazione"
L["Core features and specialization options for %s."] = "Funzioni principali e opzioni di specializzazione per %s."
L["No recommendations while this specialization is active."] =
    "Nessuna raccomandazione finché questa specializzazione è attiva."
L["Priority"] = "Priorità"
L["The addon will use the selected package when making its priority recommendations."] =
    "L'addon userà il pacchetto selezionato per fare le sue raccomandazioni di priorità."
L["(none)"] = "(nessuna)"
L["Open and view this priority pack and its action lists."] =
    "Apri e guarda questo pacchetto di priorità e le sue liste di azioni."
L["Unless otherwise specified in the priority, the selected potion will be recommended."] =
    "Se la priorità non dice altrimenti, verrà consigliata la pozione selezionata."
L["Targeting"] = "Bersagli"
L["Settings related to how enemies are identified and counted."] =
    "Impostazioni su come vengono identificati e contati i nemici."
L["These settings control how targets are counted when generating ability recommendations.\n\nBy default, the number of targets is shown on the bottom-right of the primary icon in the Primary and AOE displays, unless only one target is detected.\n\nYour true in-game target is always counted. \n\n|cFFFF0000WARNING:|r 'Soft' targets from the Action Targeting system are not presently supported.\n\n"] =
    "Queste impostazioni controllano come vengono contati i bersagli quando si generano le raccomandazioni delle abilità.\n\nPer impostazione predefinita, il numero di bersagli è mostrato in basso a destra dell'icona principale nei riquadri Principale e AOE, a meno che non venga rilevato un solo bersaglio.\n\nIl tuo vero bersaglio nel gioco viene sempre contato. \n\n|cFFFF0000ATTENZIONE:|r i bersagli 'morbidi' del sistema di Selezione bersaglio delle azioni al momento non sono supportati.\n\n"
L["Your Target"] = "Il tuo bersaglio"
L["Your actual target is always counted as an enemy, even if you do not have a target.\n\nThis setting cannot be disabled."] =
    "Il tuo bersaglio reale è sempre contato come nemico, anche se non hai un bersaglio.\n\nQuesta impostazione non si può disattivare."
L["Count Damaged Enemies"] = "Conta i nemici danneggiati"
L["If checked, targets you've damaged will be counted as a valid enemy for several seconds, distinguishing them from other enemies that you have not attacked.\n\n%s Auto-enabled when nameplates are disabled\n\n%s Recommended for |cffffd100ranged|r unable to use |cffffd100Pet-Based Target Detection|r"] =
    "Se selezionato, i bersagli che hai danneggiato vengono contati come nemici validi per alcuni secondi, distinguendoli dagli altri nemici che non hai attaccato.\n\n%s Attivato automaticamente quando le barre dei nemici sono disattivate\n\n%s Consigliato per le specializzazioni |cffffd100a distanza|r che non possono usare il |cffffd100Rilevamento bersagli tramite il pet|r"
L["Damage Detection"] = "Rilevamento dei danni"
L["Include Enemies Damaged by Your Pets and Minions"] = "Includi i nemici danneggiati dai tuoi pet e servitori"
L["If checked, the addon will count enemies that your pets or minions have hit (or hit you) within the past several seconds.  This may give misleading target counts if your pet/minions are spread out over the battlefield."] =
    "Se selezionato, l'addon conterà i nemici colpiti dai tuoi pet o servitori (o che hanno colpito te) negli ultimi secondi.  Può dare conteggi dei bersagli fuorvianti se i tuoi pet/servitori sono sparsi per il campo di battaglia."
L["Timeout"] = "Scadenza"
L["Enemies will be counted until they have been ignored/undamaged for this period of time (or they die).\n\nIdeally, this period should reflect enough time that to continue to do AOE/cleave damage to enemies in this period, but not so long that enemies could have wandered out of range."] =
    "I nemici verranno contati finché non sono stati ignorati/non danneggiati per questo periodo di tempo (o finché non muoiono).\n\nIdealmente questo periodo dovrebbe essere abbastanza lungo da continuare a fare danni ad area/a più bersagli ai nemici in quel periodo, ma non così lungo che i nemici possano essersi allontanati fuori portata."
L["Include Enemies With Your DOTs / Debuffs"] = "Includi i nemici con i tuoi DOT / penalità"
L["When checked, enemies that have your debuffs or damage-over-time effects will be counted as targets, regardless of their location on the battlefield.\n\nThis may not be ideal for melee specializations, as enemies may wander away after you've applied your dots/bleeds.  If |cFFFFD100Count Nameplates|r is enabled, enemies that are no longer in range will be filtered.\n\nRecommended for ranged specializations that will DoT multiple enemies and do not rely on the enemy being stacked for AOE damage."] =
    "Se selezionato, i nemici che hanno le tue penalità o effetti di danno nel tempo verranno contati come bersagli, indipendentemente dalla loro posizione sul campo di battaglia.\n\nPotrebbe non essere l'ideale per le specializzazioni di mischia, perché i nemici possono allontanarsi dopo che hai applicato i tuoi DOT/sanguinamenti.  Se |cFFFFD100Conta le barre dei nemici|r è attivo, i nemici che non sono più a portata verranno filtrati.\n\nConsigliato per le specializzazioni a distanza che applicano DOT a più nemici e non dipendono dal fatto che i nemici siano ammassati per il danno ad area."
L["Filter Off-Screen (Nameplate-less) Enemies"] = "Filtra i nemici fuori schermo (senza barra)"
L["If checked, the damage-based target system will only count enemies that are on screen.  If unchecked, offscreen targets can be included in target counts.\n\n"] =
    "Se selezionato, il sistema di bersagli basato sul danno conterà solo i nemici sullo schermo.  Se non selezionato, i bersagli fuori schermo possono essere inclusi nel conteggio.\n\n"
L["|cFFFF0000Requires Enemy Nameplates|r"] = "|cFFFF0000Richiede le barre dei nemici|r"
L["|cFF00FF00Requires Enemy Nameplates|r"] = "|cFF00FF00Richiede le barre dei nemici|r"
L["Count Nameplates Near You"] = "Conta le barre dei nemici vicine a te"
L["If checked, enemy nameplates within the specified radius of your character will be counted as enemy targets.\n\n%s Recommended for melee specializations using a range of 10 yds or fewer\n\n%s Ranged specializations count enemies in combat out to the radius; target swaps need it."] =
    "Se selezionato, le barre dei nemici entro il raggio indicato dal tuo personaggio verranno contate come bersagli nemici.\n\n%s Consigliato per le specializzazioni di mischia con un raggio di 10 metri o meno\n\n%s Le specializzazioni a distanza contano i nemici in combattimento fino al raggio; i cambi bersaglio ne hanno bisogno."
L["Count Targets Near Your Pet"] = "Conta i bersagli vicini al tuo pet"
L["If checked and properly configured, the addon will count targets near your pet as valid targets, when your target is also within range of your pet."] =
    "Se selezionato e configurato bene, l'addon conterà come bersagli validi quelli vicini al tuo pet, quando anche il tuo bersaglio è a portata del pet."
L["%s|w|r is on your action bar and will be used for all your %s pets."] =
    "%s|w|r è sulla tua barra azioni e verrà usato per tutti i tuoi pet %s."
L["\n\n|cFFFF0000Requires pet ability on one of your action bars.|r"] =
    "\n\n|cFFFF0000Richiede un'abilità del pet su una delle tue barre azioni.|r"
L["\n\nEnemy nameplates are |cFF00FF00enabled|r and will be used to detect targets near your pet."] =
    "\n\nLe barre dei nemici sono |cFF00FF00attivate|r e verranno usate per rilevare i bersagli vicini al tuo pet."
L["\n\n|cFFFF0000Requires enemy nameplates.|r"] = "\n\n|cFFFF0000Richiede le barre dei nemici.|r"
L["For pet-based detection to work, you must take an ability from your |cFF00FF00pet's spellbook|r and place it on one of |cFF00FF00your|r action bars.\n\n"] =
    "Perché il rilevamento tramite il pet funzioni, devi prendere un'abilità dal |cFF00FF00libro degli incantesimi del pet|r e metterla su una delle |cFF00FF00tue|r barre azioni.\n\n"
L["For %s, %s is recommended due to its range.  It will work for all your pets."] =
    "Per %s si consiglia %s per via della sua portata.  Funzionerà con tutti i tuoi pet."
L["\nAlternative(s): "] = "\nAlternativa/e: "
L["and %s."] = "e %s."
L["|cFFFF0000WARNING!|r  Pet-based target detection requires |cFFFFD100enemy nameplates|r to be enabled."] =
    "|cFFFF0000ATTENZIONE!|r  Il rilevamento dei bersagli tramite il pet richiede che le |cFFFFD100barre dei nemici|r siano attivate."
L["\n\n|cFFFF0000WARNING!|r  Pet-based target detection requires |cFFFFD100enemy nameplates|r to be enabled."] =
    "\n\n|cFFFF0000ATTENZIONE!|r  Il rilevamento dei bersagli tramite il pet richiede che le |cFFFFD100barre dei nemici|r siano attivate."
L["Nameplate Detection"] = "Rilevamento tramite barre"
L["This feature requires that |cFFFFD100Show Enemy Nameplates|r and |cFFFFD100Show All Nameplates|r are both enabled."] =
    "Questa funzione richiede che |cFFFFD100Mostra barre dei nemici|r e |cFFFFD100Mostra tutte le barre|r siano entrambe attivate."
L["Show Enemy Nameplates"] = "Mostra barre dei nemici"
L["If checked, enemy nameplates will be displayed and can be used to count enemy targets."] =
    "Se selezionato, le barre dei nemici verranno mostrate e potranno essere usate per contare i bersagli nemici."
L["Show All Nameplates"] = "Mostra tutte le barre"
L["If checked, all enemy nameplates (rather than just your target) will be displayed and can be used to count enemy targets."] =
    "Se selezionato, tutte le barre dei nemici (non solo quella del tuo bersaglio) verranno mostrate e potranno essere usate per contare i bersagli nemici."
L["Enemy Range Radius"] = "Raggio di distanza dei nemici"
L["If |cFFFFD100Count Nameplates|r is enabled, enemies within this range will be included in target counts. Beyond 10 yards, only enemies in combat are counted.\n\nThis setting is only available if |cFFFFD100Show Enemy Nameplates|r and |cFFFFD100Show All Nameplates|r are both enabled."] =
    "Se |cFFFFD100Conta le barre dei nemici|r è attivo, i nemici entro questa distanza verranno inclusi nel conteggio dei bersagli. Oltre i 10 metri vengono contati solo i nemici in combattimento.\n\nQuesta impostazione è disponibile solo se |cFFFFD100Mostra barre dei nemici|r e |cFFFFD100Mostra tutte le barre|r sono entrambe attivate."
L["Allow Target Swaps |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t"] =
    "Consenti cambi bersaglio |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t"
L["When target swapping is enabled, an icon (|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t) may be shown when you should use an ability on a different target.\n\nThis works well for some specs that simply want to apply a debuff to another target, but can be less-effective for specializations that are concerned with maintaining dots/debuffs based on their durations.\n\nThis feature is targeted for improvement in a future update."] =
    "Quando il cambio bersaglio è attivo, può comparire un'icona (|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t) quando dovresti usare un'abilità su un altro bersaglio.\n\nFunziona bene per alcune specializzazioni che vogliono semplicemente applicare una penalità a un altro bersaglio, ma può essere meno efficace per quelle che devono mantenere DOT/penalità in base alla loro durata.\n\nQuesta funzione sarà migliorata in un aggiornamento futuro."
L["Secondary Targets"] = "Bersagli secondari"
L["Filter by Time-to-Die"] = "Filtra per tempo di morte"
L["When |cffffd100Recommend Target Swaps|r is checked, this value determines which targets are counted for target swapping purposes.  If set to 5, target swapping will not be recommended if no other target will live 5 seconds or longer.  This can be beneficial to avoid applying damage-over-time effects to a target that will die too quickly to be damaged by them.\n\nSet to 0 to count all detected targets."] =
    "Quando |cffffd100Consiglia cambi bersaglio|r è selezionato, questo valore determina quali bersagli vengono contati per i cambi bersaglio.  Se è 5, il cambio bersaglio non verrà consigliato se nessun altro bersaglio vivrà 5 secondi o più.  Può servire a evitare di applicare effetti di danno nel tempo a un bersaglio che morirà troppo in fretta per subirli.\n\nImposta a 0 per contare tutti i bersagli rilevati."
L["Minimum Targets for Dedicated AOE Recommendations"] = "Bersagli minimi per le raccomandazioni AOE dedicate"
L['When the AOE display is shown (or AOE mode is active), its recommendations will assume that there are at least this many targets available. \n\nThis can be useful with the Dual display mode to guarantee your AOE priority is shown if it doesn\'t normally change until, for example, 5 targets. \n\nUsing a setting of 5 would make sure the right priority is followed for "AOE" mode. Different values may be optimal different specializations and builds.'] =
    'Quando il riquadro AOE è visibile (o la modalità AOE è attiva), le sue raccomandazioni presumono che ci siano almeno questi bersagli. \n\nPuò essere utile con la modalità Doppio per assicurarti che venga mostrata la tua priorità AOE, se normalmente non cambia fino a, per esempio, 5 bersagli. \n\nUn valore di 5 assicura che venga seguita la priorità giusta per la modalità "AOE". Valori diversi possono essere ottimali per specializzazioni e build diverse.'
L["Performance"] = "Prestazioni"
L["Frame Budget"] = "Budget per fotogramma"
L["This setting determines how much time can be used to calculate recommendations."] =
    "Questa impostazione determina quanto tempo si può usare per calcolare le raccomandazioni."
L["\nThis setting determines how much time can be used to generate recommendations.\n\n|cFFFFD100• Higher values|r allow recommendations to |cFF00FF00update more quickly|r but may risk lowering your frame rate, especially when other addons are working at the same time.\n|cFFFFD100• Lower values|r mean recommendations may update more slowly but may |cFF00FF00preserve your frame rate|r.\n\nAdjust this budget to balance |cFF00FF00smooth gameplay|r and |cFF00FF00responsive recommendations|r. Use the highest value that feels smooth on your system without your screen freezing or stuttering.\n\n|cFF00B4FFDefault (recommended)|r: |cFFFFD10070%|r\n\n"] =
    "\nQuesta impostazione determina quanto tempo si può usare per generare le raccomandazioni.\n\n|cFFFFD100• Valori più alti|r permettono alle raccomandazioni di |cFF00FF00aggiornarsi più in fretta|r ma rischiano di abbassare i tuoi fotogrammi al secondo, soprattutto quando altri addon lavorano nello stesso momento.\n|cFFFFD100• Valori più bassi|r fanno aggiornare le raccomandazioni più lentamente ma possono |cFF00FF00preservare i tuoi fotogrammi al secondo|r.\n\nRegola questo budget per bilanciare |cFF00FF00gioco fluido|r e |cFF00FF00raccomandazioni reattive|r. Usa il valore più alto che sul tuo sistema resta fluido senza blocchi o scatti dello schermo.\n\n|cFF00B4FFPredefinito (consigliato)|r: |cFFFFD10070%|r\n\n"
L["At |cFFFFD700%.1f FPS|r, a budget of |cFFFFD700%s%%|r allows up to |cFFFFD700%.2f ms|r of frame time per update. Recommendations that take longer to calculate will be delayed by at least 1 frame."] =
    "A |cFFFFD700%.1f FPS|r, un budget del |cFFFFD700%s%%|r consente fino a |cFFFFD700%.2f ms|r di tempo di fotogramma per aggiornamento. Le raccomandazioni che richiedono più tempo per essere calcolate saranno ritardate di almeno 1 fotogramma."
L["Forecast"] = "Previsione"
L["Forecast window (s)"] = "Finestra di previsione (s)"
L["How far ahead the recommendations look for the next affordable action. A resource paid by swings can take longer to arrive than one that regenerates steadily; raise it if the queue sits empty while that resource builds."] =
    "Quanto in avanti le raccomandazioni guardano per trovare la prossima azione sostenibile. Una risorsa pagata dai colpi può arrivare più tardi di una che si rigenera in modo costante; alzala se la coda resta vuota mentre quella risorsa si accumula."
L["\nThis setting determines how far ahead the Primary and AOE recommendations look for the next affordable action, and how far the resource forecast runs.\n\n|cFFFFD100• Higher values|r show the next action while a resource paid by swings is still building, so the queue |cFF00FF00stays filled at the pull|r, at a small cost per recommendation that grows with the window.\n|cFFFFD100• Lower values|r |cFF00FF00cost less|r and suit a resource that regenerates steadily.\n\nThe other displays (Cooldowns, Defensives, Interrupts) keep their own |cFFFFD100Forecast Period|r in their display settings.\n\n|cFF00B4FFDefault|r: |cFFFFD10015 s|r\n\n"] =
    "\nQuesta impostazione determina quanto in avanti le raccomandazioni Principale e AOE guardano per trovare la prossima azione sostenibile, e fin dove arriva la previsione delle risorse.\n\n|cFFFFD100• Valori più alti|r mostrano l'azione successiva mentre una risorsa pagata dai colpi si sta ancora accumulando, così la coda |cFF00FF00resta piena all'inizio dello scontro|r, con un piccolo costo per raccomandazione che cresce con la finestra.\n|cFFFFD100• Valori più bassi|r |cFF00FF00costano meno|r e vanno bene per una risorsa che si rigenera in modo costante.\n\nGli altri riquadri (Cooldown, Difese, Interruzioni) mantengono il proprio |cFFFFD100Periodo di previsione|r nelle impostazioni del riquadro.\n\n|cFF00B4FFPredefinito|r: |cFFFFD10015 s|r\n\n"
L["A separate Cooldowns, Defensives or Interrupts display with a longer Forecast Period makes the resource forecast run that far."] =
    "Un riquadro separato Cooldown, Difese o Interruzioni con un Periodo di previsione più lungo porta la previsione delle risorse fin lì."
L["Current window: |cFF00FF00%s s|r"] = "Finestra attuale: |cFF00FF00%s s|r"
L["%s Preferences"] = "Preferenze di %s"
L["No priorities on Forever for %s: Hekili Forever recommends nothing while this specialization is active."] =
    "Nessuna priorità su Forever per %s: Hekili Forever non consiglia nulla finché questa specializzazione è attiva."
L["Priorities"] = "Priorità"
L["Priorities (or action packs) are bundles of action lists used to make recommendations for each specialization."] =
    "Le priorità (o pacchetti di azioni) sono gruppi di liste di azioni usati per fare le raccomandazioni per ogni specializzazione."
L["Priorities (or action packs) are bundles of action lists used to make recommendations for each specialization.  They can be customized and shared.  |cFFFF0000Imported SimulationCraft priorities often require some translation before they will work with this addon.  No support is offered for customized or imported priorities.|r"] =
    "Le priorità (o pacchetti di azioni) sono gruppi di liste di azioni usati per fare le raccomandazioni per ogni specializzazione.  Possono essere personalizzate e condivise.  |cFFFF0000Le priorità importate da SimulationCraft spesso richiedono un po' di traduzione prima di funzionare con questo addon.  Non viene offerto alcun supporto per le priorità personalizzate o importate.|r"
L["Create a New Priority"] = "Crea una nuova priorità"
L["Priority Name"] = "Nome della priorità"
L["Enter a new, unique name for this package.  Only alphanumeric characters, spaces, underscores, and apostrophes are allowed."] =
    "Inserisci un nome nuovo e unico per questo pacchetto.  Sono ammessi solo caratteri alfanumerici, spazi, trattini bassi e apostrofi."
L["Please specify a unique pack name."] = "Specifica un nome di pacchetto unico."
L["UseItems is a reserved name."] = "UseItems è un nome riservato."
L["Don't get smart, missy."] = "Non fare il furbo, signorina."
L["Only alphanumeric characters, spaces, underscores, and apostrophes are allowed in pack names."] =
    "Nei nomi dei pacchetti sono ammessi solo caratteri alfanumerici, spazi, trattini bassi e apostrofi."
L["Specialization"] = "Specializzazione"
L["Create New Pack"] = "Crea nuovo pacchetto"
L["Import / Export"] = "Importa / Esporta"
L["Priorities can be Imported or Exported using encoded strings."] =
    "Le priorità si possono importare o esportare con stringhe codificate."
L["|cFF1EFF00Import / Export|r"] = "|cFF1EFF00Importa / Esporta|r"
L["|cFFFF0000No support is offered for custom or imported priorities from elsewhere.|r\n\n|cFF00CCFFThe default priorities included within the addon are kept up to date, are compatible with your character, and do not require additional changes.|r\n\nPaste a Priority import string in the box below to begin."] =
    "|cFFFF0000Non viene offerto alcun supporto per priorità personalizzate o importate da altre fonti.|r\n\n|cFF00CCFFLe priorità predefinite incluse nell'addon sono tenute aggiornate, sono compatibili con il tuo personaggio e non richiedono altre modifiche.|r\n\nIncolla una stringa di importazione di una Priorità nella casella qui sotto per cominciare."
L["Import Priority"] = "Importa priorità"
L["Pack Name"] = "Nome del pacchetto"
L["Pack Date"] = "Data del pacchetto"
L["Pack Specialization"] = "Specializzazione del pacchetto"
L["No Specialization Set"] = "Nessuna specializzazione impostata"
L["The imported Priority has no lists included."] = "La Priorità importata non contiene liste."
L["The imported Priority has one action list:  %s."] = "La Priorità importata ha una lista di azioni:  %s."
L["The imported Priority has two action lists:  %s and %s."] =
    "La Priorità importata ha due liste di azioni:  %s e %s."
L["The imported Priority has the following lists included:  "] = "La Priorità importata include queste liste:  "
L["%s, and %s."] = "%s e %s."
L['You already have a "%s" Priority.\nOverwrite it?'] = 'Hai già una priorità "%s".\nSovrascriverla?'
L['Create a new Priority named "%s" from the imported data?'] =
    'Creare una nuova priorità chiamata "%s" dai dati importati?'
L["Select a Priority pack to export."] = "Scegli un pacchetto di Priorità da esportare."
L["Priority Export String"] = "Stringa di esportazione della priorità"
L["Press CTRL+A to select, then CTRL+C to copy."] = "Premi CTRL+A per selezionare, poi CTRL+C per copiare."
L["Summary"] = "Riepilogo"
L["This is a default priority package.  It will be automatically updated when the addon is updated.  If you want to customize this priority, make a copy by clicking |TInterface\\Addons\\Hekili\\Textures\\WhiteCopy:0|t.|r"] =
    "Questo è un pacchetto di priorità predefinito.  Verrà aggiornato automaticamente quando l'addon viene aggiornato.  Se vuoi personalizzare questa priorità, fanne una copia cliccando su |TInterface\\Addons\\Hekili\\Textures\\WhiteCopy:0|t.|r"
L["Active"] = "Attiva"
L["If checked, the addon's recommendations for this specialization are based on this priority package."] =
    "Se selezionato, le raccomandazioni dell'addon per questa specializzazione si basano su questo pacchetto di priorità."
L["Only alphanumeric characters, spaces, parentheses, underscores, and apostrophes are allowed in pack names."] =
    "Nei nomi dei pacchetti sono ammessi solo caratteri alfanumerici, spazi, parentesi, trattini bassi e apostrofi."
L["Copy Priority"] = "Copia priorità"
L["Create a copy of this priority pack?"] = "Creare una copia di questo pacchetto di priorità?"
L["Reload Priority"] = "Ricarica priorità"
L["Reload this priority pack from defaults?"] = "Ricaricare questo pacchetto di priorità dai valori predefiniti?"
L["Delete Priority"] = "Elimina priorità"
L["Delete this priority package?"] = "Eliminare questo pacchetto di priorità?"
L["Source"] = "Fonte"
L["If this Priority was generated with a SimulationCraft profile, the profile can be stored or retrieved here.  The profile can also be re-imported or overwritten with a newer profile."] =
    "Se questa Priorità è stata generata da un profilo SimulationCraft, il profilo si può conservare o recuperare qui.  Il profilo si può anche reimportare o sovrascrivere con uno più recente."
L["If the Priority is based on a SimulationCraft profile or a popular guide, it is a good idea to provide a link to the source (especially before sharing)."] =
    "Se la Priorità si basa su un profilo SimulationCraft o su una guida popolare, è bene indicare un link alla fonte (soprattutto prima di condividerla)."
L["Author"] = "Autore"
L["The author field is automatically filled out when creating a new Priority.  You can update it here."] =
    "Il campo autore viene compilato in automatico quando crei una nuova Priorità.  Qui puoi aggiornarlo."
L["Last Updated"] = "Ultimo aggiornamento"
L["This date is automatically updated when any changes are made to the action lists for this Priority."] =
    "Questa data si aggiorna automaticamente quando vengono fatte modifiche alle liste di azioni di questa Priorità."
L["Priority (SimulationCraft Action Priority List)"] = "Priorità (lista di priorità delle azioni SimulationCraft)"
L["If this pack's action lists were imported from a SimulationCraft profile, the profile is included here."] =
    "Se le liste di azioni di questo pacchetto sono state importate da un profilo SimulationCraft, il profilo è incluso qui."
L["Changes will not be applied until Import is clicked."] =
    "Le modifiche non verranno applicate finché non clicchi Importa."
L["|cFFFF0000You do not need to import a SimulationCraft profile to use this addon. No support is offered for custom or imported priorities from elsewhere.|r\n\n|cFF00CCFFThe default priorities included within the addon are kept up to date, are compatible with your character, and do not require additional changes.|r\n\n"] =
    "|cFFFF0000Non serve importare un profilo SimulationCraft per usare questo addon. Non viene offerto alcun supporto per priorità personalizzate o importate da altre fonti.|r\n\n|cFF00CCFFLe priorità predefinite incluse nell'addon sono tenute aggiornate, sono compatibili con il tuo personaggio e non richiedono altre modifiche.|r\n\n"
L["%sImport"] = "%sImporta"
L["Clear existing action list(s) and load the priority above."] =
    "Cancella le liste di azioni esistenti e carica la priorità qui sopra."
L["You must be in the |T%d:0|t |cFFFFD100%s|r specialization to import this priority."] =
    "Devi essere nella specializzazione |T%d:0|t |cFFFFD100%s|r per importare questa priorità."
L["\n|cFF00CCFFBefore trying to import a profile, please consider the following:|r\n\n |cFFFFD100•|r SimulationCraft action lists tend not to change significantly for individual characters.  The profiles are written to include conditions that work for all gear, talent, and other factors combined.\n\n |cFFFFD100•|r Most SimulationCraft action lists require some additional customization to work with the addon.  For example, |cFFFFD100target_if|r works, but very little can be detected on enemies you are not targeting; with |cFFFFD100min:|r or |cFFFFD100max:|r it has no effect, because Hekili cannot compare enemies.\n\n |cFFFFD100•|r Some SimulationCraft action profiles are revised for the addon to be more efficient and use less processing time.\n\n |cFFFFD100•|r This feature has been left in for tinkerers and advanced users.\n\n"] =
    "\n|cFF00CCFFPrima di provare a importare un profilo, tieni presente quanto segue:|r\n\n |cFFFFD100•|r Le liste di azioni di SimulationCraft di solito non cambiano molto per i singoli personaggi.  I profili sono scritti con condizioni che valgono per tutti gli equipaggiamenti, talenti e altri fattori insieme.\n\n |cFFFFD100•|r La maggior parte delle liste di azioni SimulationCraft richiede qualche personalizzazione in più per funzionare con l'addon.  Per esempio, |cFFFFD100target_if|r funziona, ma sui nemici che non sono il tuo bersaglio si può rilevare molto poco; con |cFFFFD100min:|r o |cFFFFD100max:|r non ha effetto, perché Hekili non può confrontare i nemici.\n\n |cFFFFD100•|r Alcuni profili di azioni SimulationCraft sono rivisti perché l'addon sia più efficiente e usi meno tempo di elaborazione.\n\n |cFFFFD100•|r Questa funzione è stata lasciata per chi ama sperimentare e per gli utenti esperti.\n\n"
L["Import Log"] = "Registro di importazione"
L["Action Lists"] = "Liste di azioni"
L["Action Lists are used to determine which abilities should be used at what time."] =
    "Le liste di azioni servono a stabilire quali abilità usare e quando."
L["Action List"] = "Lista di azioni"
L["Select the action list to view or modify."] = "Scegli la lista di azioni da vedere o modificare."
L["Create a New Action List"] = "Crea una nuova lista di azioni"
L["Delete this Action List"] = "Elimina questa lista di azioni"
L["Delete this action list?"] = "Eliminare questa lista di azioni?"
L["Entry"] = "Voce"
L["Select the entry to modify in this action list.\n\nEntries in red are disabled, have no action set, have a conditional error, or use actions that are disabled/toggled off."] =
    "Scegli la voce da modificare in questa lista di azioni.\n\nLe voci in rosso sono disattivate, non hanno un'azione impostata, hanno un errore nella condizione o usano azioni disattivate/spente."
L["Unassigned"] = "Non assegnato"
L["reset |cff00ccff%s|r"] = "reimposta |cff00ccff%s|r"
L["unassigned"] = "non assegnato"
L["|cff00ccff%s|r default = |cffffd100%s|r"] = "|cff00ccff%s|r predefinito = |cffffd100%s|r"
L["set |cff00ccff%s|r = |cffffd100%s|r"] = "imposta |cff00ccff%s|r = |cffffd100%s|r"
L["nothing"] = "niente"
L["%s, if |cffffd100%s|r"] = "%s, se |cffffd100%s|r"
L["|cff00ccff(not set)|r"] = "|cff00ccff(non impostato)|r"
L["|cff00ccff(not found)|r"] = "|cff00ccff(non trovato)|r"
L["Delete this entry?"] = "Eliminare questa voce?"
L["If disabled, this entry will not be shown even if its criteria are met."] =
    "Se disattivata, questa voce non verrà mostrata anche se i suoi criteri sono soddisfatti."
L["Action"] = "Azione"
L["Select the action that will be recommended when this entry's criteria are met."] =
    "Scegli l'azione che verrà consigliata quando i criteri di questa voce sono soddisfatti."
L["Specify the buff to remove."] = "Indica il potenziamento da rimuovere."
L["Specify the rotation window to open or close."] = "Indica la finestra di rotazione da aprire o chiudere."
L["Specify the action to cancel; the result is that the addon will allow the channel to be removed immediately."] =
    "Indica l'azione da annullare; il risultato è che l'addon permetterà di interrompere subito il canale."
L["When checked, this entry waits until the player has enough energy for the ability's full bonus from extra energy."] =
    "Se selezionato, questa voce attende finché il giocatore ha abbastanza energia per il bonus completo dell'abilità dall'energia extra."
L["Captions are |cFFFF0000very|r short descriptions that can appear on the icon of a recommended ability.\n\nThis can be useful for understanding why an ability was recommended at a particular time.\n\nRequires Captions to be enabled on each display."] =
    "Le didascalie sono descrizioni |cFFFF0000molto|r brevi che possono comparire sull'icona di un'abilità consigliata.\n\nPossono servire a capire perché un'abilità è stata consigliata in un dato momento.\n\nRichiede che le Didascalie siano attivate su ogni riquadro."
L["Text shown on the recommendation while the Label Condition (if any) holds, e.g. a downranking note."] =
    "Testo mostrato sulla raccomandazione finché la Condizione dell'etichetta (se c'è) è vera, per esempio una nota sul rango ridotto."
L["If entered, the Label shows only while this is true."] =
    "Se compilata, l'Etichetta viene mostrata solo finché questa è vera."
L["A texture file ID or path to show on the recommendation in place of the ability's icon while the Icon Condition (if any) holds. A path is resolved when the list loads; a bare file ID is not checked."] =
    "L'ID di un file di texture o un percorso da mostrare sulla raccomandazione al posto dell'icona dell'abilità finché la Condizione dell'icona (se c'è) è vera. Un percorso viene risolto quando la lista si carica; un ID di file semplice non viene controllato."
L["Not a texture file; this line's icon is not overridden."] =
    "Non è un file di texture; l'icona di questa riga non viene sostituita."
L["If entered, the Icon shows only while this is true."] =
    "Se compilata, l'Icona viene mostrata solo finché questa è vera."
L["Condition"] = "Condizione"
L["This allows you to provide text that explains this entry, which will show when you Pause and mouseover the ability to see why this entry was recommended."] =
    "Qui puoi scrivere un testo che spiega questa voce, che verrà mostrato quando metti in Pausa e passi il mouse sull'abilità per vedere perché questa voce è stata consigliata."
L["Specify a name for this variable.  Variables must be lowercase with no spaces or symbols aside from the underscore."] =
    "Indica un nome per questa variabile.  Le variabili devono essere in minuscolo, senza spazi né simboli a parte il trattino basso."
L["Variables must be at least 3 characters in length."] = "Le variabili devono essere lunghe almeno 3 caratteri."
L["Invalid characters entered.  Try again."] = "Caratteri non validi.  Riprova."
L["Set Default Value"] = "Imposta valore predefinito"
L["Not Set"] = "Non impostato"
L["Pool for Next Entry (%s)"] = "Accumula per la voce successiva (%s)"
L["If checked, the addon will pool resources until the next entry has enough resources to use."] =
    "Se selezionato, l'addon accumulerà risorse finché la voce successiva avrà abbastanza risorse da usare."
L["Pooling Time"] = "Tempo di accumulo"
L["Kept with the line and in exports, but it has no effect here: the entries below this one wait while its conditions are true, and are shown from the time they stop being true."] =
    "Resta con la riga e nelle esportazioni, ma qui non ha effetto: le voci sotto questa attendono finché le sue condizioni sono vere, e vengono mostrate dal momento in cui smettono di esserlo."
L["Specify the amount of extra resources to pool in addition to what is needed for the next entry."] =
    "Indica la quantità di risorse extra da accumulare oltre a quelle necessarie per la voce successiva."
L["Specify Conditions that must be met for this action to be recommended or used in generating recommendations."] =
    "Indica le Condizioni che devono essere soddisfatte perché questa azione venga consigliata o usata nel generare le raccomandazioni."
L["Provide the value to store (or calculate) when this variable is invoked.\n\nIf Conditions are provided, this value is set when Conditions are met."] =
    "Indica il valore da memorizzare (o calcolare) quando questa variabile viene richiamata.\n\nSe sono indicate delle Condizioni, questo valore viene impostato quando le Condizioni sono soddisfatte."
L["Provide the value to store (or calculate) if Conditions are not met."] =
    "Indica il valore da memorizzare (o calcolare) se le Condizioni non sono soddisfatte."
L["Display"] = "Visualizzazione"
L["Show Unused Modifiers (if applicable)"] = "Mostra i modificatori inutilizzati (se applicabile)"
L["If checked, additional modifiers that are not currently used by this entry."] =
    "Se selezionato, mostra i modificatori aggiuntivi che questa voce non usa al momento."
L["If checked, the addon will check each available target and show whether to switch targets."] =
    "Se selezionato, l'addon controllerà ogni bersaglio disponibile e mostrerà se conviene cambiare bersaglio."
L["If cycle targets is checked, the addon will check up to the specified number of targets."] =
    "Se cicla i bersagli è selezionato, l'addon controllerà fino al numero di bersagli indicato."
L["If checked, this entry can only be recommended when your character movement matches the setting."] =
    "Se selezionato, questa voce può essere consigliata solo quando il movimento del tuo personaggio corrisponde all'impostazione."
L["If set, this entry can only be recommended when your movement matches the setting."] =
    "Se impostato, questa voce può essere consigliata solo quando il tuo movimento corrisponde all'impostazione."
L["If checked, this entry can be checked even if the global cooldown (GCD) is active."] =
    "Se selezionato, questa voce può essere controllata anche quando il cooldown globale (GCD) è attivo."
L["If checked, this entry can be checked even if you are already casting or channeling."] =
    "Se selezionato, questa voce può essere controllata anche se stai già lanciando o canalizzando."
L["If checked, this entry can only be used if you are channeling another spell."] =
    "Se selezionato, questa voce può essere usata solo se stai canalizzando un altro incantesimo."
L["Timeline style: 0 is off; a tier (1 highest) makes this entry a focus candidate. When it is predicted within the focus horizon it takes the Now circle; the lowest tier wins, then the soonest."] =
    'Stile cronologia: 0 è disattivato; un livello (1 il più alto) rende questa voce una candidata al focus. Quando è prevista entro l\'orizzonte del focus prende il cerchio "ora"; vince il livello più basso, poi la più vicina nel tempo.'
L["If set, this entry cannot be recommended unless this time has passed since the last time the ability was used."] =
    "Se impostato, questa voce non può essere consigliata finché non è passato questo tempo dall'ultima volta che l'abilità è stata usata."
L["If checked, the Conditions (above) must be met immediately for this action to be recommended or used."] =
    "Se selezionato, le Condizioni (sopra) devono essere soddisfatte subito perché questa azione venga consigliata o usata."
L["If entered, these Immediate Criteria must be met before the Conditions above will be tested."] =
    "Se compilati, questi Criteri immediati devono essere soddisfatti prima che vengano verificate le Condizioni qui sopra."
L["List Name"] = "Nome della lista"
L["Action list names should be at least 2 characters in length."] =
    "I nomi delle liste di azioni devono essere lunghi almeno 2 caratteri."
L["There is already an action list by that name."] = "Esiste già una lista di azioni con questo nome."
L["Only alphanumeric characters and underscores can be used in list names."] =
    "Nei nomi delle liste si possono usare solo caratteri alfanumerici e trattini bassi."
L["Add List"] = "Aggiungi lista"
L["Cancel"] = "Annulla"
L["Create New Entry"] = "Crea nuova voce"
L["|cff777777<No message provided>|r"] = "|cff777777<Nessun messaggio fornito>|r"
L["|cffa0a0ffAutomatic Stress Test:|r "] = "|cffa0a0ffTest di stress automatico:|r "
L["|cffff0000WARNING:|r There are unresolved Warnings related to this priority. Please review before exporting."] =
    "|cffff0000ATTENZIONE:|r Ci sono Avvisi non risolti relativi a questa priorità. Controllali prima di esportare."
L["|cffffff00NOTICE:|r There are unresolved Warnings since reloading the UI. These may not be related to this priority."] =
    "|cffffff00NOTA:|r Ci sono Avvisi non risolti dal ricaricamento dell'interfaccia. Potrebbero non essere collegati a questa priorità."
L["|cff00ff00No warnings or errors detected!|r\n"] = "|cff00ff00Nessun avviso o errore rilevato!|r\n"
L["Stress Test Results"] = "Risultati del test di stress"
L["Toggles"] = "Interruttori"
L["Toggles are keybindings that can be used to control which abilities may be recommended and where they are displayed."] =
    "Gli interruttori sono scorciatoie da tastiera che servono a controllare quali abilità possono essere consigliate e dove vengono mostrate."
L["Damage Cooldowns"] = "Cooldown di danno"
L["Toggle Major and Minor Cooldowns to ensure they are recommended at ideal times."] =
    "Attiva o disattiva i Cooldown maggiori e minori per assicurarti che vengano consigliati nei momenti ideali."
L["Major Cooldowns"] = "Cooldown maggiori"
L["Set a key to toggle recommendations of Major Cooldowns on or off."] =
    "Imposta un tasto per attivare o disattivare le raccomandazioni dei Cooldown maggiori."
L["Enable Major Cooldowns"] = "Attiva i Cooldown maggiori"
L["If checked, abilities and items that require the |cFFFFD100Major Cooldowns|r toggle can be recommended.\n\nThis toggle generally applies to major damage abilities with cooldowns of 60 seconds or greater.\n\nAbilities may be added/removed from this toggle in |cFFFFD100Abilities|r and/or |cFFFFD100Gear and Items|r sections."] =
    "Se selezionato, possono essere consigliate le abilità e gli oggetti che richiedono l'interruttore |cFFFFD100Cooldown maggiori|r.\n\nQuesto interruttore vale in genere per le abilità di danno maggiori con cooldown di 60 secondi o più.\n\nPuoi aggiungere/togliere abilità da questo interruttore nelle sezioni |cFFFFD100Abilità|r e/o |cFFFFD100Equipaggiamento e oggetti|r."
L["Show in Separate %s Cooldowns Display"] = "Mostra nel riquadro Cooldown %s separato"
L["If checked, abilities controlled by this toggle will be shown separately in your |W%s |cFFFFD100Major Cooldowns|r|w display when the toggle is enabled.\n\nThis is an experimental feature and may not work well for some specializations."] =
    "Se selezionato, le abilità controllate da questo interruttore verranno mostrate separatamente nel tuo riquadro |W%s |cFFFFD100Cooldown maggiori|r|w quando l'interruttore è attivo.\n\nÈ una funzione sperimentale e potrebbe non funzionare bene per alcune specializzazioni."
L["Active During %s"] = "Attivo durante %s"
L["If checked, when any %s effect is active, the |cFFFFD100Major Cooldowns|r toggle will be treated as enabled, even if unchecked."] =
    "Se selezionato, quando un qualsiasi effetto %s è attivo, l'interruttore |cFFFFD100Cooldown maggiori|r verrà considerato attivo, anche se non selezionato."
L["If checked, when %s is active, the |cFFFFD100Major Cooldowns|r toggle will be treated as enabled, even if unchecked."] =
    "Se selezionato, quando %s è attivo, l'interruttore |cFFFFD100Cooldown maggiori|r verrà considerato attivo, anche se non selezionato."
L["Minor Cooldowns"] = "Cooldown minori"
L["Set a key to toggle recommendations of Minor Cooldowns on or off."] =
    "Imposta un tasto per attivare o disattivare le raccomandazioni dei Cooldown minori."
L["Enable Minor Cooldowns"] = "Attiva i Cooldown minori"
L["If checked, abilities that require the |cFFFFD100Minor Cooldowns|r toggle can be recommended.\n\nThis toggle generally applies to damage-boosting abilities with a cooldown of 30 to 60 seconds, or abilities that you may want to control separately from your major cooldowns.\n\nAbilities may be added/removed from this toggle in |cFFFFD100Abilities|r and/or |cFFFFD100Gear and Items|r sections."] =
    "Se selezionato, possono essere consigliate le abilità che richiedono l'interruttore |cFFFFD100Cooldown minori|r.\n\nQuesto interruttore vale in genere per le abilità che aumentano il danno con un cooldown da 30 a 60 secondi, o per le abilità che vuoi controllare separatamente dai cooldown maggiori.\n\nPuoi aggiungere/togliere abilità da questo interruttore nelle sezioni |cFFFFD100Abilità|r e/o |cFFFFD100Equipaggiamento e oggetti|r."
L["Auto-Enable when |cFFFFD100Major Cooldowns|r Active"] =
    "Attiva in automatico quando i |cFFFFD100Cooldown maggiori|r sono attivi"
L["If checked, when |cFFFFD100Major Cooldowns|r are enabled (or auto-enabled), your |cFFFFD100Minor Cooldowns|r may be recommended even if the toggle itself is not checked."] =
    "Se selezionato, quando i |cFFFFD100Cooldown maggiori|r sono attivi (o attivati in automatico), i tuoi |cFFFFD100Cooldown minori|r possono essere consigliati anche se l'interruttore stesso non è selezionato."
L["Set a key to toggle recommendations of Potions on or off."] =
    "Imposta un tasto per attivare o disattivare le raccomandazioni delle Pozioni."
L["Enable Potions"] = "Attiva le pozioni"
L["If checked, abilities that require the |cFFFFD100Potions|r toggle can be recommended."] =
    "Se selezionato, possono essere consigliate le abilità che richiedono l'interruttore |cFFFFD100Pozioni|r."
L["If checked, when |cFFFFD100Major Cooldowns|r are enabled (or auto-enabled), your |cFFFFD100Potions|r may be recommended even if the toggle itself is not checked."] =
    "Se selezionato, quando i |cFFFFD100Cooldown maggiori|r sono attivi (o attivati in automatico), le tue |cFFFFD100Pozioni|r possono essere consigliate anche se l'interruttore stesso non è selezionato."
L["Toggle whether priorities that move to reach the next ability show it out of range."] =
    "Imposta se le priorità che si muovono per raggiungere l'abilità successiva la mostrano fuori portata."
L["Set a key to toggle Movement on or off."] = "Imposta un tasto per attivare o disattivare il Movimento."
L["Enable Movement"] = "Attiva il movimento"
L["If checked, a priority that moves to reach its next ability shows that ability while you are out of range, tinted as out of range. If unchecked, the ability is hidden until you are in range."] =
    "Se selezionato, una priorità che si muove per raggiungere la sua abilità successiva mostra quell'abilità mentre sei fuori portata, colorata come fuori portata. Se non selezionato, l'abilità resta nascosta finché non sei a portata."
L["Interrupts and Defensives"] = "Interruzioni e difese"
L["Toggle Interrupts (and other utility) and Defensives as needed."] =
    "Attiva o disattiva Interruzioni (e altre utilità) e Difese secondo necessità."
L["Set a key to toggle recommendations of Interrupts (or utility abilities) on or off."] =
    "Imposta un tasto per attivare o disattivare le raccomandazioni delle Interruzioni (o delle abilità di utilità)."
L["Enable Interrupts"] = "Attiva le interruzioni"
L["If checked, abilities that require the |cFFFFD100Interrupts|r toggle can be recommended"] =
    "Se selezionato, possono essere consigliate le abilità che richiedono l'interruttore |cFFFFD100Interruzioni|r"
L["Show in Separate %s Interrupts Display"] = "Mostra nel riquadro Interruzioni %s separato"
L["If checked, abilities that require the |cFFFFD100Interrupts|r toggle will be shown separately in your %s Interrupts display."] =
    "Se selezionato, le abilità che richiedono l'interruttore |cFFFFD100Interruzioni|r verranno mostrate separatamente nel tuo riquadro Interruzioni %s."
L["Interrupt Timing"] = "Tempistica delle interruzioni"
L["By default, interrupts are recommended when an enemy's cast has 0.25 seconds (or less) remaining.\n\nIf set to 2, an interrupt could be recommended when the cast has less than 2 seconds remaining.\n\nAn interrupt that triggers the global cooldown is recommended earlier, once your usual global cooldown plus this time remain."] =
    "Per impostazione predefinita, le interruzioni vengono consigliate quando al lancio di un nemico restano 0,25 secondi (o meno).\n\nSe è impostato a 2, un'interruzione può essere consigliata quando al lancio restano meno di 2 secondi.\n\nUn'interruzione che attiva il cooldown globale viene consigliata prima, quando restano solo il tuo cooldown globale abituale più questo tempo."
L["Set a key to toggle recommendations of Defensives on or off.\n\nThis toggle applies primarily to Tank specializations."] =
    "Imposta un tasto per attivare o disattivare le raccomandazioni delle Difese.\n\nQuesto interruttore vale soprattutto per le specializzazioni Tank."
L["Enable Defensives"] = "Attiva le difese"
L["If checked, abilities that require the |cFFFFD100Defensives|r toggle can be recommended.\n\nThis toggle applies primarily to Tank specializations."] =
    "Se selezionato, possono essere consigliate le abilità che richiedono l'interruttore |cFFFFD100Difese|r.\n\nQuesto interruttore vale soprattutto per le specializzazioni Tank."
L["Show in Separate %s Defensives Display"] = "Mostra nel riquadro Difese %s separato"
L["If checked, defensive/mitigation abilities will be shown separately in your |W%s |cFFFFD100Defensives|r|w display.\n\nThis toggle applies primarily to Tank specializations."] =
    "Se selezionato, le abilità difensive/di mitigazione verranno mostrate separatamente nel tuo riquadro |W%s |cFFFFD100Difese|r|w.\n\nQuesto interruttore vale soprattutto per le specializzazioni Tank."
L["Display Control"] = "Controllo dei riquadri"
L["Cycle through your preferred Display Modes using the keybinding you select."] =
    "Scorri le tue Modalità di visualizzazione preferite con la scorciatoia che scegli."
L["Display Mode"] = "Modalità di visualizzazione"
L["Pressing this binding will cycle your Display Mode through the options checked below."] =
    "Premendo questa scorciatoia scorrerai la Modalità di visualizzazione tra le opzioni selezionate qui sotto."
L["Select Display Mode"] = "Scegli la modalità di visualizzazione"
L["Select your Display Mode."] = "Scegli la tua Modalità di visualizzazione."
L["Automatic"] = "Automatica"
L["Single-Target"] = "Bersaglio singolo"
L["AOE (Multi-Target)"] = "AOE (più bersagli)"
L["Fixed Dual Display"] = "Doppio riquadro fisso"
L["Reactive Dual Display"] = "Doppio riquadro reattivo"
L["Select the |cFFFFD100Display Modes|r that you wish to use.  Each time you press your |cFFFFD100Display Mode|r keybinding, the addon will switch to the next checked mode."] =
    "Scegli le |cFFFFD100Modalità di visualizzazione|r che vuoi usare.  Ogni volta che premi la scorciatoia della |cFFFFD100Modalità di visualizzazione|r, l'addon passerà alla modalità selezionata successiva."
L["(Default)"] = "(Predefinita)"
L["If checked, the Display Mode toggle can select Automatic mode.\n\nThe Primary display shows recommendations based upon the detected number of enemies (based on your specialization's options)."] =
    "Se selezionato, l'interruttore Modalità di visualizzazione può scegliere la modalità Automatica.\n\nIl riquadro Principale mostra le raccomandazioni in base al numero di nemici rilevati (secondo le opzioni della tua specializzazione)."
L["%s Uses Primary Display\n%s Recommendations based on Targets Detected"] =
    "%s Usa il riquadro Principale\n%s Raccomandazioni in base ai bersagli rilevati"
L["If checked, the Display Mode toggle can select Single-Target mode.\n\nThe Primary display shows recommendations as though you have one target (even if more targets are detected)."] =
    "Se selezionato, l'interruttore Modalità di visualizzazione può scegliere la modalità Bersaglio singolo.\n\nIl riquadro Principale mostra le raccomandazioni come se avessi un solo bersaglio (anche se ne vengono rilevati di più)."
L["%s Uses Primary Display\n%s Recommendations based on 1 Target\n%s Useful when Focusing Damage on a High-Priority Enemy"] =
    "%s Usa il riquadro Principale\n%s Raccomandazioni in base a 1 bersaglio\n%s Utile quando concentri il danno su un nemico ad alta priorità"
L["If checked, the Display Mode toggle can select AOE mode.\n\nThe Primary display shows recommendations as though you have at least |cFFFFD100%d|r targets (even if fewer are detected).\n\nThe number of targets is set in your specialization's options."] =
    "Se selezionato, l'interruttore Modalità di visualizzazione può scegliere la modalità AOE.\n\nIl riquadro Principale mostra le raccomandazioni come se avessi almeno |cFFFFD100%d|r bersagli (anche se ne vengono rilevati meno).\n\nIl numero di bersagli si imposta nelle opzioni della tua specializzazione."
L["%s Uses Primary Display\n%s Recommendations based on at least |cFFFFD100%d|r Targets\n"] =
    "%s Usa il riquadro Principale\n%s Raccomandazioni in base ad almeno |cFFFFD100%d|r bersagli\n"
L["Dual"] = "Doppio"
L["If checked, the Display Mode toggle can select Dual mode.\n\nThe Primary display shows single-target recommendations and the AOE display shows recommendations for |cFFFFD100%d|r or more targets (even if fewer are detected).\n\nThe number of AOE targets is set in your specialization's options."] =
    "Se selezionato, l'interruttore Modalità di visualizzazione può scegliere la modalità Doppio.\n\nIl riquadro Principale mostra le raccomandazioni a bersaglio singolo e il riquadro AOE mostra le raccomandazioni per |cFFFFD100%d|r o più bersagli (anche se ne vengono rilevati meno).\n\nIl numero di bersagli AOE si imposta nelle opzioni della tua specializzazione."
L["%s Uses Two Displays: Primary and AOE\n%s Primary Display's Recommendations based on 1 Target\n%s AOE Display's Recommendations based on at least |cFFFFD100%d|r Targets\n%s Useful for Ranged Specializations using Damage-Based Target Detection\n"] =
    "%s Usa due riquadri: Principale e AOE\n%s Raccomandazioni del riquadro Principale in base a 1 bersaglio\n%s Raccomandazioni del riquadro AOE in base ad almeno |cFFFFD100%d|r bersagli\n%s Utile per le specializzazioni a distanza che usano il rilevamento dei bersagli basato sul danno\n"
L["If checked, the Display Mode toggle can select Reactive mode.\n\nThe Primary display shows single-target recommendations, while the AOE display remains hidden until/unless |cFFFFD100%d|r or more targets are detected."] =
    "Se selezionato, l'interruttore Modalità di visualizzazione può scegliere la modalità Reattiva.\n\nIl riquadro Principale mostra le raccomandazioni a bersaglio singolo, mentre il riquadro AOE resta nascosto finché non vengono rilevati |cFFFFD100%d|r o più bersagli."
L["%s Uses Two Displays: Primary and AOE\n%s Primary Display's Recommendations based on 1 Target\n%s AOE Display Shown when |cFFFFD100%d|r+ Targets Detected"] =
    "%s Usa due riquadri: Principale e AOE\n%s Raccomandazioni del riquadro Principale in base a 1 bersaglio\n%s Riquadro AOE mostrato quando vengono rilevati |cFFFFD100%d|r+ bersagli"
L["Troubleshooting"] = "Risoluzione dei problemi"
L["These keybindings help provide critical information when troubleshooting or reporting issues."] =
    "Queste scorciatoie servono a fornire informazioni importanti quando si risolvono problemi o si segnalano errori."
L["Unpause"] = "Riprendi"
L["Pause"] = "Pausa"
L["Set a key to pause processing of your action lists. Your current display(s) will freeze, and you can mouseover each icon to see information about the displayed action.\n\nThis will also create a Snapshot that can be used for troubleshooting and error reporting."] =
    "Imposta un tasto per mettere in pausa l'elaborazione delle tue liste di azioni. I riquadri attuali si bloccano e puoi passare il mouse su ogni icona per vedere le informazioni sull'azione mostrata.\n\nCrea anche un'Istantanea che può servire per risolvere problemi e segnalare errori."
L["Snapshot"] = "Istantanea"
L["Set a key to make a snapshot (without pausing) that can be viewed on the Snapshots tab.  This can be useful information for testing and debugging."] =
    "Imposta un tasto per creare un'istantanea (senza pausa) che si può consultare nella scheda Istantanee.  Può essere un'informazione utile per test e debug."
L["Custom Toggles"] = "Interruttori personalizzati"
L["These toggles allow for the creation of custom keybindings to control specific abilities."] =
    "Questi interruttori permettono di creare scorciatoie personalizzate per controllare abilità specifiche."
L["Custom #1"] = "Personalizzato #1"
L["Set a key to toggle your first custom set."] =
    "Imposta un tasto per attivare o disattivare il tuo primo gruppo personalizzato."
L["Enable Custom #1"] = "Attiva Personalizzato #1"
L["If checked, abilities linked to Custom #1 can be recommended."] =
    "Se selezionato, possono essere consigliate le abilità collegate a Personalizzato #1."
L["Custom #1 Name"] = "Nome di Personalizzato #1"
L["Specify a descriptive name for this custom toggle."] =
    "Indica un nome descrittivo per questo interruttore personalizzato."
L["Custom #2"] = "Personalizzato #2"
L["Set a key to toggle your second custom set."] =
    "Imposta un tasto per attivare o disattivare il tuo secondo gruppo personalizzato."
L["Enable Custom #2"] = "Attiva Personalizzato #2"
L["If checked, abilities linked to Custom #2 can be recommended."] =
    "Se selezionato, possono essere consigliate le abilità collegate a Personalizzato #2."
L["Custom #2 Name"] = "Nome di Personalizzato #2"
L["Skeleton"] = "Scheletro"
L["A rough skeleton of your current spec, for development purposes only."] =
    "Uno scheletro approssimativo della tua spec attuale, solo per scopi di sviluppo."
L["Generate Skeleton"] = "Genera scheletro"
L["Warnings"] = "Avvisi"
L["Warning Identifier"] = "Identificatore dell'avviso"
L["Warning Information"] = "Informazioni sull'avviso"
L["General"] = "Generale"
L["Welcome to Hekili Forever; includes general information and essential links."] =
    "Benvenuto in Hekili Forever; comprende informazioni generali e link essenziali."
L["Enables or disables the addon."] = "Attiva o disattiva l'addon."
L["Hide Minimap Icon"] = "Nascondi l'icona della minimappa"
L["If checked, the minimap icon will be hidden."] = "Se selezionato, l'icona della minimappa verrà nascosta."
L["Monitor Performance"] = "Monitora le prestazioni"
L["If checked, the addon will track processing time and volume of events."] =
    "Se selezionato, l'addon terrà traccia del tempo di elaborazione e del volume degli eventi."
L["|cFF00CCFFHekili Forever|r is a fork of the original |cFFFFD100Hekili|r project, made with the explicit permission of its original author. It is based on the original work by Hekili and its maintainers, modified for WoW Forever by defzach from October 2026, and it is |cffff0000not|r the original project: please report problems on the Hekili Forever GitHub page below, never to the original Hekili authors.\n\nHekili Forever is free software under the GNU General Public License version 3 or (at your option) any later version; the full text is in the LICENSE file in the addon folder.\n\nSee the |cFFFFD100Snapshots (Troubleshooting)|r section for how to report a bug.\n\n"] =
    "|cFF00CCFFHekili Forever|r è un fork del progetto originale |cFFFFD100Hekili|r, realizzato con il permesso esplicito del suo autore originale. Si basa sul lavoro originale di Hekili e dei suoi manutentori, modificato per WoW Forever da defzach a partire da ottobre 2026, e |cffff0000non|r è il progetto originale: segnala i problemi nella pagina GitHub di Hekili Forever qui sotto, mai agli autori dell'Hekili originale.\n\nHekili Forever è software libero sotto la GNU General Public License versione 3 o (a tua scelta) qualsiasi versione successiva; il testo completo è nel file LICENSE nella cartella dell'addon.\n\nVedi la sezione |cFFFFD100Istantanee (Risoluzione dei problemi)|r per come segnalare un errore.\n\n"
L["Find Hekili Forever updates on GitHub."] = "Trova gli aggiornamenti di Hekili Forever su GitHub."
L["Find Hekili Forever updates on CurseForge."] = "Trova gli aggiornamenti di Hekili Forever su CurseForge."
L["Report Issue"] = "Segnala un problema"
L["APL Reference"] = "Riferimento APL"
L["Getting Started"] = "Per iniziare"
L["This section serves as a quick tutorial and explanation of the addon."] =
    "Questa sezione è un breve tutorial con la spiegazione dell'addon."
L["Welcome to Hekili Forever\n"] = "Benvenuto in Hekili Forever\n"
L["This section is a quick overview of the addon basics. At the end, you will also find answers to a few of the most common questions we get on GitHub. \n\n|cFF00CCFFTaking a couple minutes to read it is highly encouraged to improve your experience!|r\n\n"] =
    "Questa sezione è una rapida panoramica dei concetti base dell'addon. Alla fine troverai anche le risposte ad alcune delle domande più frequenti che riceviamo su GitHub. \n\n|cFF00CCFFDedicare un paio di minuti a leggerla è caldamente consigliato per migliorare la tua esperienza!|r\n\n"
L["How To Use Toggles"] = "Come usare gli interruttori"
L["The addon has several |cFFFFD100Toggles|r available that help you control the type of recommendations you receive while in combat, which can be toggled via hotkeys.  See the |cFFFFD100Toggles|r section for specifics.\n\n|cFFFFD100Damage Cooldowns|r:  Your major DPS cooldowns are assigned to the |cFF00CCFFCooldowns|r toggle.  This allows you to enable/disable these abilities in combat by using a keybind, which can prevent the addon from recommending your important cooldowns in some undesireable scenarios such as: \n• At the end of a dungeon pack\n• During a raid boss invulnerability phase, or right before a bonus damage phase\n\nYou can add/remove abilities from these toggles in the |cFFFFD100Abilities|r or |cFFFFD100Gear and Items|r sections. \n\n|cFF00CCFFLearning to use the Cooldowns toggle while playing can greatly increase your dps!|r\n\n"] =
    "L'addon ha vari |cFFFFD100Interruttori|r che ti aiutano a controllare il tipo di raccomandazioni che ricevi in combattimento, e che si possono attivare con scorciatoie da tastiera.  Vedi la sezione |cFFFFD100Interruttori|r per i dettagli.\n\n|cFFFFD100Cooldown di danno|r:  I tuoi cooldown di DPS maggiori sono assegnati all'interruttore |cFF00CCFFCooldown|r.  Così puoi attivare/disattivare queste abilità in combattimento con una scorciatoia, evitando che l'addon consigli i tuoi cooldown importanti in situazioni poco adatte come: \n• Alla fine di un gruppo di mob in un dungeon\n• Durante una fase di invulnerabilità di un boss di raid, o subito prima di una fase di danno bonus\n\nPuoi aggiungere/togliere abilità da questi interruttori nelle sezioni |cFFFFD100Abilità|r o |cFFFFD100Equipaggiamento e oggetti|r. \n\n|cFF00CCFFImparare a usare l'interruttore Cooldown mentre giochi può aumentare di molto il tuo DPS!|r\n\n"
L["Setting up your displays"] = "Configurare i riquadri"
L["|cFFFFD100Displays|r are where Hekili Forever shows you the recommended spells and items to cast, with the |cFF00CCFFPrimary|r display being your DPS priority. When this options window is open, all displays are visible.\n\n|cFFFFD100Displays|r can be moved by:\n• Clicking and Dragging them\n  - You can move this window out of the way by clicking the |cFFFFD100Hekili Forever %s |rtitle at the very top and dragging it out of the way.\n  - Or, you can type |cFFFFD100/hek move|r to allow displays to be moved, but without opening the options. Type it again to lock the displays.\n• Setting precise X/Y positioning in the |cFFFFD100Displays|r section, on each display's |cFFFFD100Icon|r tab.\n\nBy default, the addon uses |cFFFFD100Automatic|r Mode, which decides whether to do a |cFF00CCFFSingle-Target|r or |cFF00CCFFAoE (Multi-Target)|r rotation based on the number of targets detected. You can enable other types of displays in the |cFFFFD100Toggles|r > |cFFFFD100Display Control|r section. There are also other types of displays you can use, with options to display them separately from your |cFF00CCFFPrimary|r display.\n\nAdditional Displays:\n• |cFF00CCFFCooldowns|r\n• |cFF00CCFFInterrupts|r\n• |cFF00CCFFDefensives|r\n\n"] =
    "I |cFFFFD100Riquadri|r sono i punti in cui Hekili Forever ti mostra gli incantesimi e gli oggetti consigliati da usare, con il riquadro |cFF00CCFFPrincipale|r che è la tua priorità di DPS. Quando questa finestra di opzioni è aperta, tutti i riquadri sono visibili.\n\nI |cFFFFD100Riquadri|r si possono spostare:\n• Cliccandoli e trascinandoli\n  - Puoi spostare questa finestra cliccando sul titolo |cFFFFD100Hekili Forever %s |rin alto e trascinandola via.\n  - Oppure puoi scrivere |cFFFFD100/hek move|r per poter spostare i riquadri senza aprire le opzioni. Scrivilo di nuovo per bloccare i riquadri.\n• Impostando la posizione precisa X/Y nella sezione |cFFFFD100Riquadri|r, nella scheda |cFFFFD100Icona|r di ogni riquadro.\n\nPer impostazione predefinita l'addon usa la modalità |cFFFFD100Automatica|r, che decide se fare una rotazione a |cFF00CCFFBersaglio singolo|r o |cFF00CCFFAOE (più bersagli)|r in base al numero di bersagli rilevati. Puoi attivare altri tipi di riquadri nella sezione |cFFFFD100Interruttori|r > |cFFFFD100Controllo dei riquadri|r. Ci sono anche altri tipi di riquadri che puoi usare, con opzioni per mostrarli separatamente dal riquadro |cFF00CCFFPrincipale|r.\n\nRiquadri aggiuntivi:\n• |cFF00CCFFCooldown|r\n• |cFF00CCFFInterruzioni|r\n• |cFF00CCFFDifese|r\n\n"
L["Common questions and problems"] = "Domande e problemi comuni"
L["Top 3 questions/problems\n\n1. My keybinds aren't showing up right\n- |cFF00CCFFThis can happen with macros or stealth bars sometimes. You can manually tell the addon what keybind to use in the|r |cFFFFD100Abilities|r |cFF00CCFFsection. Find the spell from the dropdown and use the|r |cFFFFD100Override Keybind|r |cFF00CCFFbox. Same can be done with trinkets under|r |cFFFFD100Gear and Items|r.\n\n2. I don't recognize this spell! What is it?\n- |cFF00CCFFIt's probably a trinket. You can press |cFFFFD100alt-shift-p|r to pause the addon and hover over the icon to see what it is!|r\n\n3. How do I disable a certain ability or trinket?\n- |cFF00CCFFHead over to |cFFFFD100Abilities|r or |cFFFFD100Gear and Items|r, find it in the dropdown list, and disable it.\n\n|r\nI made it to the bottom but I still have an issue!\n- |cFF00CCFFHead on over to|r |cFFFFD100Snapshots (Troubleshooting)|r |cFF00CCFFfor more detailed instructions."] =
    "Le 3 domande/problemi più comuni\n\n1. Le mie scorciatoie non vengono mostrate bene\n- |cFF00CCFFPuò succedere a volte con le macro o con le barre furtive. Puoi indicare a mano all'addon quale scorciatoia usare nella sezione|r |cFFFFD100Abilità|r|cFF00CCFF. Trova l'incantesimo nel menu a tendina e usa la casella|r |cFFFFD100Sostituisci scorciatoia|r|cFF00CCFF. Lo stesso si può fare per i ninnoli in|r |cFFFFD100Equipaggiamento e oggetti|r.\n\n2. Non riconosco questo incantesimo! Cos'è?\n- |cFF00CCFFProbabilmente è un ninnolo. Puoi premere |cFFFFD100alt-maiusc-p|r per mettere in pausa l'addon e passare il mouse sull'icona per vedere cos'è!|r\n\n3. Come disattivo una certa abilità o un certo ninnolo?\n- |cFF00CCFFVai in |cFFFFD100Abilità|r o |cFFFFD100Equipaggiamento e oggetti|r, trovalo nel menu a tendina e disattivalo.\n\n|r\nSono arrivato in fondo ma ho ancora un problema!\n- |cFF00CCFFVai su|r |cFFFFD100Istantanee (Risoluzione dei problemi)|r |cFF00CCFFper istruzioni più dettagliate."
L["Abilities"] = "Abilità"
L["Edit specific abilities, such as disabling, assigning to a toggle, overriding the keybind text or icon and more."] =
    "Modifica abilità specifiche, per esempio disattivarle, assegnarle a un interruttore, sostituire il testo o l'icona della scorciatoia e altro."
L["These options apply to your selected specialization."] =
    "Queste opzioni valgono per la specializzazione selezionata."
L["Gear and Items"] = "Equipaggiamento e oggetti"
L["Edit specific items, such as disabling, assigning to a toggle, overriding the keybind text and more."] =
    "Modifica oggetti specifici, per esempio disattivarli, assegnarli a un interruttore, sostituire il testo della scorciatoia e altro."
L["Disable Gear and Items"] = "Disattiva equipaggiamento e oggetti"
L["If checked, no equipped trinkets, weapons, or armor with |cFF00FF00Use:|r effects will be recommended for |cFFFFD100%s|r, regardless of any other options selected below."] =
    "Se selezionato, non verranno consigliati ninnoli, armi o armature equipaggiati con effetti |cFF00FF00Utilizzo:|r per |cFFFFD100%s|r, indipendentemente dalle altre opzioni selezionate qui sotto."
L["this specialization"] = "questa specializzazione"
L["Cooldown Manager"] = "Gestore dei cooldown"
L["Hekili reads the Cooldown Manager to see when your buffs and debuffs are up. Turn a switch off and Hekili ignores that aura's items there. |cffffd100Gold|r: on a bar. |cff808080Grey|r: not on a bar; its switch applies when you add it."] =
    "Hekili legge il Gestore dei cooldown per sapere quando i tuoi potenziamenti e penalità sono attivi. Se spegni un interruttore, Hekili ignora gli elementi di quell'aura lì. |cffffd100Oro|r: su una barra. |cff808080Grigio|r: non su una barra; il suo interruttore vale quando la aggiungi."
L["Hekili tracks your buffs, debuffs and their stacks through the Cooldown Manager. Let Hekili set it up for you for more accurate recommendations; allowing Hekili to manage your cooldown manager will hide its icons, and you can switch back any time."] =
    "Hekili segue i tuoi potenziamenti, le penalità e i loro accumuli tramite il Gestore dei cooldown. Lascia che Hekili lo configuri per te per raccomandazioni più precise; se Hekili gestisce il tuo Gestore dei cooldown, le sue icone vengono nascoste, e puoi tornare indietro in qualsiasi momento."
L['Adds a layout "Hekili" that shows every aura Hekili reads, and hides the Cooldown Manager\'s icons and bars. Your own layout is saved first.'] =
    'Aggiunge un layout "Hekili" che mostra ogni aura che Hekili legge, e nasconde icone e barre del Gestore dei cooldown. Prima viene salvato il tuo layout.'
L['Let Hekili arrange the Cooldown Manager?\n\nA new layout "Hekili" (1 of your 5 layout slots) shows every aura Hekili reads. The Cooldown Manager\'s icons and bars become invisible. Your current layout is saved first: Restore puts it back exactly. A reload is needed to finish. Not available in combat.'] =
    'Lasciare che Hekili organizzi il Gestore dei cooldown?\n\nUn nuovo layout "Hekili" (1 dei tuoi 5 spazi per i layout) mostra ogni aura che Hekili legge. Icone e barre del Gestore dei cooldown diventano invisibili. Prima viene salvato il tuo layout attuale: Ripristina lo rimette esattamente com\'era. Serve un ricaricamento per completare. Non disponibile in combattimento.'
L["Undo"] = "Annulla"
L["Restore my Cooldown Manager"] = "Ripristina il mio Gestore dei cooldown"
L["Puts your own Cooldown Manager layout back: exactly as it was when nothing else changed, else only the Hekili layout is removed."] =
    "Rimette il tuo layout del Gestore dei cooldown: esattamente com'era se nient'altro è cambiato, altrimenti viene rimosso solo il layout Hekili."
L["Changes apply after combat."] = "Le modifiche si applicano dopo il combattimento."
L["Snapshots (Troubleshooting)"] = "Istantanee (Risoluzione dei problemi)"
L["Learn how to report an issue with the addon, such as incorrect recommendations or bugs."] =
    "Scopri come segnalare un problema con l'addon, come raccomandazioni sbagliate o errori."
L["Snapshots"] = "Istantanee"
L["Select a Snapshot"] = "Scegli un'Istantanea"
L["Select a Snapshot to export."] = "Scegli un'Istantanea da esportare."
L["No snapshots have been generated."] = "Non è stata generata nessuna istantanea."
L["Take Screenshot"] = "Fai uno screenshot"
L["If checked, the addon will take a screenshot when you manually create a snapshot.\n\nSubmitting both with your issue tickets will provide useful information for investigation purposes."] =
    "Se selezionato, l'addon farà uno screenshot quando crei manualmente un'istantanea.\n\nInviare entrambi con la tua segnalazione fornisce informazioni utili per le indagini."
L["What is a snapshot?"] = "Che cos'è un'istantanea?"
L["Snapshots are logs of the addon's decision-making process for a set of recommendations.  If you have questions about -- or disagree with -- the addon's recommendations, reviewing a snapshot can help identify what factors led to the specific recommendations that you saw.\n\nSnapshots only capture a specific point in time, and explain the current recommendation as well as all future recommendations based on icons shown. So if you show 3 icons in the addon, the snapshot will explain the current recommendation and the next 2.\n\nYou can also freeze the addon's recommendations using the |cffffd100Pause|r binding ( |cffffd100%s|r ).  Doing so will freeze the addon's recommendations, allowing you to mouseover the display and see which conditions were met to display those recommendations.  Press Pause again to unfreeze the addon.\n\n"] =
    "Le istantanee sono registri del processo decisionale dell'addon per un insieme di raccomandazioni.  Se hai dubbi sulle raccomandazioni dell'addon, o non sei d'accordo, rivedere un'istantanea può aiutare a capire quali fattori hanno portato alle raccomandazioni che hai visto.\n\nLe istantanee catturano solo un momento preciso e spiegano la raccomandazione attuale e tutte quelle future in base alle icone mostrate. Quindi se nell'addon mostri 3 icone, l'istantanea spiegherà la raccomandazione attuale e le 2 successive.\n\nPuoi anche bloccare le raccomandazioni dell'addon con la scorciatoia |cffffd100Pausa|r ( |cffffd100%s|r ).  Così le raccomandazioni dell'addon si bloccano e puoi passare il mouse sul riquadro per vedere quali condizioni erano soddisfatte per mostrarle.  Premi di nuovo Pausa per sbloccare l'addon.\n\n"
L["NOT BOUND"] = "NON ASSEGNATO"
L["How do I get one?"] = "Come ne ottengo una?"
L["|cFFFFD100When should I do it|r\nYou should generate the snapshot when the issue is actively happening. If you look at the recommendations and think \"this seems wrong\", that's when you should do it. Most of the time, issues can be recreated on an enemy in the open world.\n\nFor example, if the issue usually happens 20 seconds into your rotation, then an out-of-combat prepull snapshot isn't going to help the Dev or other community members diagnose and fix the issue.\n\n|cFFFFD100How do I do it|r\nYou can generate a snapshot one of 2 ways:\n• Pressing the snapshot keybind: |cffffd100%s|r\n• Pressing the pause keybind: |cffffd100%s|r\n\n|cFFFFD100Okay I made one, where is it?|r\nThe snapshot can be retrieved by picking it from dropdown list near the top of this window, then copying it from the textbox that appears. Be sure to press |cFFFFD100Ctrl + A|r before copying it so that you get the entire thing. It should be very, very long."] =
    "|cFFFFD100Quando farla|r\nDevi generare l'istantanea mentre il problema si sta verificando. Se guardi le raccomandazioni e pensi \"questo sembra sbagliato\", è quello il momento. Quasi sempre i problemi si possono riprodurre su un nemico nel mondo aperto.\n\nPer esempio, se il problema di solito si presenta 20 secondi dopo l'inizio della rotazione, un'istantanea fatta prima dell'attacco fuori dal combattimento non aiuterà lo sviluppatore o gli altri membri della comunità a capire e risolvere il problema.\n\n|cFFFFD100Come si fa|r\nPuoi generare un'istantanea in 2 modi:\n• Premendo la scorciatoia dell'istantanea: |cffffd100%s|r\n• Premendo la scorciatoia della pausa: |cffffd100%s|r\n\n|cFFFFD100Ok, l'ho fatta, dov'è?|r\nL'istantanea si recupera scegliendola dal menu a tendina in alto in questa finestra e copiandola dalla casella di testo che compare. Premi |cFFFFD100Ctrl + A|r prima di copiarla per prenderla tutta. Dovrebbe essere molto, molto lunga."
L["How to Submit"] = "Come inviarla"
L["With the Snapshot Data copied to your clipboard, navigate to Pastebin."] =
    "Con i dati dell'istantanea copiati negli appunti, vai su Pastebin."
L["Paste the Snapshot Data in the large textbox ( |cFFFFD100CTRL+V|r ), then click |cFFFFD100Create New Paste|r.\n\nCopy the link address from your browser and provide it in a GitHub issue report on the Hekili Forever page."] =
    "Incolla i dati dell'istantanea nella casella di testo grande ( |cFFFFD100CTRL+V|r ), poi clicca |cFFFFD100Create New Paste|r.\n\nCopia l'indirizzo del link dal browser e indicalo in una segnalazione GitHub sulla pagina di Hekili Forever."
L["GitHub Issues"] = "Problemi su GitHub"
L["Snapshot Data"] = "Dati dell'istantanea"
L["Click here and press CTRL+A, CTRL+C to copy the snapshot.\n\nPaste in a text editor to review or upload to Pastebin to support an issue ticket."] =
    "Clicca qui e premi CTRL+A, CTRL+C per copiare l'istantanea.\n\nIncollala in un editor di testo per controllarla o caricala su Pastebin per supportare una segnalazione."
L["|cFF00CCFFClick the textbox above and press |cFFFFD100CTRL+A|r to select ALL text and |cFFFFD100CTRL+C|r to copy it to the clipboard.\n\nWhen pasted to a text file or Pastebin.org, the snapshot should be hundreds or thousands of lines long."] =
    "|cFF00CCFFClicca la casella di testo qui sopra e premi |cFFFFD100CTRL+A|r per selezionare TUTTO il testo e |cFFFFD100CTRL+C|r per copiarlo negli appunti.\n\nQuando viene incollata in un file di testo o su Pastebin.org, l'istantanea dovrebbe essere lunga centinaia o migliaia di righe."
L["Unable to decode."] = "Impossibile decodificare."
L["Unable to decompress decoded string."] = "Impossibile decomprimere la stringa decodificata."
L["Unable to deserialized decompressed string: %s"] = "Impossibile deserializzare la stringa decompressa: %s"
L["Unable to restore Priority from the provided string."] =
    "Impossibile ripristinare la Priorità dalla stringa fornita."
L["This preset is for another specialization."] = "Questa preimpostazione è per un'altra specializzazione."
L["Attempted to serialize an invalid display (%s)"] = "Tentativo di serializzare un riquadro non valido (%s)"
L["No displays selected to export."] = "Nessun riquadro selezionato da esportare."
L["Unable to restore Style from the provided string."] = "Impossibile ripristinare lo Stile dalla stringa fornita."
L["Line %s: Converted '%s' to '%s' (%sx)."] = "Riga %s: convertito '%s' in '%s' (%sx)."
L["Line %s: Converted '%s' to '%s'."] = "Riga %s: convertito '%s' in '%s'."
L["Line %s: Converted operations in '%s' to '%s'."] = "Riga %s: convertite le operazioni in '%s' in '%s'."
L["Line %s: Unclosed '(' in '%s'; split at every comma."] = "Riga %s: '(' non chiusa in '%s'; diviso a ogni virgola."
L["Line %s: Unsupported action '%s'."] = "Riga %s: azione non supportata '%s'."
L["Line %s: Unknown window '%s'; entry disabled."] = "Riga %s: finestra sconosciuta '%s'; voce disattivata."
L["Line %s: focus=%s is not a tier (a whole number, 1 highest); ignored."] =
    "Riga %s: focus=%s non è un livello (un numero intero, 1 il più alto); ignorato."
L["Line %s: Hekili cannot compare enemies, so an entry with this target_if is for your current target: %s"] =
    "Riga %s: Hekili non può confrontare i nemici, quindi una voce con questo target_if è per il tuo bersaglio attuale: %s"
L["Line %s: Unsupported use_item action [ %s]; entry disabled."] =
    "Riga %s: azione use_item non supportata [ %s]; voce disattivata."
L["Line %s: Unable to convert wait_for_cooldown,name=X to wait,sec=cooldown.X.remains; entry disabled."] =
    "Riga %s: impossibile convertire wait_for_cooldown,name=X in wait,sec=cooldown.X.remains; voce disattivata."
L["Line %s: Removed unnecessary expel_harm cooldown check from action entry for jab (%sx)."] =
    "Riga %s: rimosso il controllo non necessario del cooldown di expel_harm dalla voce di azione per jab (%sx)."
L["Line %s: Removed unnecessary energy cap check from action entry for fists_of_fury (%sx)."] =
    "Riga %s: rimosso il controllo non necessario del limite di energia dalla voce di azione per fists_of_fury (%sx)."
L["Line %s: sequence member '%s' is not an ability; entry disabled."] =
    "Riga %s: il membro della sequenza '%s' non è un'abilità; voce disattivata."
L["Line %s: a sequence needs at least one member; entry disabled."] =
    "Riga %s: una sequenza richiede almeno un membro; voce disattivata."
L["The following auras were used in the action list but were not found in the addon database:"] =
    "Le seguenti aure sono state usate nella lista di azioni ma non sono state trovate nel database dell'addon:"
L["UNPAUSED"] = "RIPRESO"
L["PAUSED"] = "IN PAUSA"
L["Fixed Dual"] = "Doppio fisso"
L["Reactive Dual"] = "Doppio reattivo"
L["SetMode failed:  '%s' is not a valid mode.\nTry |cFFFFD100automatic|r, |cFFFFD100single|r, |cFFFFD100aoe|r, |cFFFFD100dual|r, or |cFFFFD100reactive|r."] =
    "SetMode non riuscito:  '%s' non è una modalità valida.\nProva |cFFFFD100automatic|r, |cFFFFD100single|r, |cFFFFD100aoe|r, |cFFFFD100dual|r oppure |cFFFFD100reactive|r."
L["Mode: %s"] = "Modalità: %s"
L["%s mode activated."] = "Modalità %s attivata."
L["Invalid state specified. Use 'on' or 'off'."] = "Stato non valido. Usa 'on' oppure 'off'."
L["ON"] = "ON"
L["OFF"] = "OFF"
L["%s |cFF00FF00ENABLED|r."] = "%s |cFF00FF00ATTIVATO|r."
L["%s |cFFFF0000DISABLED|r."] = "%s |cFFFF0000DISATTIVATO|r."

-- Hekili/Engine/Content.lua
L["could not load %s (%s)"] = "impossibile caricare %s (%s)"
L["could not read your class at load; /reload"] = "impossibile leggere la tua classe al caricamento; /reload"
L["no Forever pack for %s; install %s"] = "nessun pacchetto Forever per %s; installa %s"
L["%s is for content API %s, this Hekili Forever for %s; update the older one"] =
    "%s è per l'API dei contenuti %s, questo Hekili Forever per %s; aggiorna quello più vecchio"
L["a content load check failed, so that content may be incomplete: %s"] =
    "un controllo di caricamento dei contenuti non è riuscito, quindi quei contenuti potrebbero essere incompleti: %s"
L["the condition editor's help for a name was left out: %s"] =
    "l'aiuto dell'editor delle condizioni per un nome è stato omesso: %s"

-- Hekili/UI/UI.lua
L["Notifications"] = "Notifiche"
L["Hekili: Notifications"] = "Hekili: Notifiche"
L["Left-click and hold to move."] = "Clic sinistro e tieni premuto per spostare."
L["Right-click to open Notification panel settings."] = "Clic destro per aprire le impostazioni del Pannello notifiche."
L["Hekili: %s"] = "Hekili: %s"
L["Right-click to open %s display settings."] = "Clic destro per aprire le impostazioni del riquadro %s."
L["This display is not currently active."] = "Questo riquadro al momento non è attivo."
L["Enable"] = "Attiva"
L["Auto"] = "Auto"
L["Single"] = "Singolo"
L["Reactive"] = "Reattivo"
L["|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t Recommend Target Swaps"] =
    "|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t Consiglia cambi bersaglio"
L["If checked, the |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t indicator may be displayed which means you should use the ability on a different target."] =
    "Se selezionato, può comparire l'indicatore |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t, che significa che dovresti usare l'abilità su un altro bersaglio."
L["Recommend Target Swaps: %s"] = "Consiglia cambi bersaglio: %s"
L[" |cFF00FF00ENABLED|r."] = " |cFF00FF00ATTIVATO|r."
L[" |cFFFF0000DISABLED|r."] = " |cFFFF0000DISATTIVATO|r."
L["|T967533:0|t Preferred Potion"] = "|T967533:0|t Pozione preferita"
L["Select the potion you would like to use when the |cFFFFD100Potions|r toggle is enabled."] =
    "Scegli la pozione che vuoi usare quando l'interruttore |cFFFFD100Pozioni|r è attivo."
L["|c%s%s|r %sCD|r %sInt|r %sDef|r"] = "|c%s%s|r %sCD|r %sInt|r %sDif|r"
L["ST"] = "ST"
L["React"] = "Reatt"
L["|c%s%s|r %sCD|r %smCD|r %sInt|r"] = "|c%s%s|r %sCD|r %smCD|r %sInt|r"
L["|cFFFFFFFFLeft-click to make quick adjustments.|r"] = "|cFFFFFFFFClic sinistro per fare regolazioni rapide.|r"
L["|cFFFFFFFFRight-click to open the options interface.|r"] =
    "|cFFFFFFFFClic destro per aprire l'interfaccia delle opzioni.|r"
L["Display %s: unknown style '%s', drawn as classic."] = "Riquadro %s: stile sconosciuto '%s', disegnato come classico."
L["Hook Criteria"] = "Criteri dell'aggancio"
L["Time Script"] = "Script temporale"
L["Action Criteria"] = "Criteri dell'azione"

-- Hekili/UI/Styles.lua
L["Display style '%s' targets style API %s, this Hekili Forever has %d; not registered."] =
    "Lo stile di riquadro '%s' punta all'API di stile %s, questo Hekili Forever ha %d; non registrato."
L["Display style '%s' not registered: the name is a core display setting."] =
    "Lo stile di riquadro '%s' non è stato registrato: il nome è un'impostazione di base del riquadro."

-- Hekili/Integrations/Buttons.lua
L["Button provider '%s' targets button API %s, this Hekili Forever has %d; not registered."] =
    "Il fornitore di pulsanti '%s' punta all’API dei pulsanti %s, questo Hekili Forever ha la %d; non registrato."
L["Button provider '%s' not registered: another provider has that name."] =
    "Fornitore di pulsanti '%s' non registrato: un altro fornitore ha quel nome."

-- Hekili/UI/Styles/Classic.lua
L["Classic"] = "Classico"
L["If your primary or queued icons are not square, checking this option will prevent the icon textures from being stretched and distorted, trimming some of the texture instead."] =
    "Se le tue icone principali o in coda non sono quadrate, selezionando questa opzione le texture delle icone non verranno stirate e deformate: verrà tagliata una parte della texture."
L["Border Inside"] = "Bordo interno"
L["If enabled, when borders are enabled, the button's border will fit inside the button (instead of around it)."] =
    "Se attivo, quando i bordi sono attivi il bordo del pulsante starà dentro il pulsante (invece che intorno)."
L["Extend Spiral"] = "Estendi la spirale"
L["If checked, the primary icon's cooldown spiral will continue until the ability should be used."] =
    "Se selezionato, la spirale del cooldown dell'icona principale continuerà finché l'abilità non dovrebbe essere usata."
L["Indicator"] = "Indicatore"
L["Specify the type of indicator to use when you should wait before casting the ability."] =
    "Indica il tipo di indicatore da usare quando dovresti aspettare prima di lanciare l'abilità."
L["No Indicator"] = "Nessun indicatore"
L["Show Icon (Color)"] = "Mostra icona (colore)"
L["Show Text (Countdown)"] = "Mostra testo (conto alla rovescia)"
L["Icon size, shape and the queue's layout."] = "Dimensione e forma delle icone e disposizione della coda."
L["Apply ElvUI Cooldown Style to Queued Icons"] = "Applica lo stile cooldown di ElvUI alle icone in coda"
L["Queued Icon Size"] = "Dimensione delle icone in coda"
L["Select the width of the queued icons."] = "Scegli la larghezza delle icone in coda."
L["Select the height of the queued icons."] = "Scegli l'altezza delle icone in coda."
L["Queued Icon Positioning"] = "Posizione delle icone in coda"
L["Select the point on the primary icon to which the queued icons will attach."] =
    "Scegli il punto dell'icona principale a cui si attaccheranno le icone in coda."
L["Grow Direction"] = "Direzione di crescita"
L["Select the direction for the icon queue.\n\nThis option generally matches Anchor To selection, but you can specify another direction to make a creative layout."] =
    "Scegli la direzione della coda delle icone.\n\nQuesta opzione di solito corrisponde alla scelta di Ancora a, ma puoi indicare un'altra direzione per ottenere una disposizione creativa."
L["Up"] = "Su"
L["Down"] = "Giù"
L["Specify the horizontal offset (in pixels) for the queue, in relation to the anchor point on the primary icon for this display.\n\nPositive numbers move the queue to the right, negative numbers move it to the left."] =
    "Indica lo scostamento orizzontale (in pixel) della coda rispetto al punto di ancoraggio sull'icona principale di questo riquadro.\n\nI numeri positivi spostano la coda a destra, quelli negativi a sinistra."
L["Specify the vertical offset (in pixels) for the queue, in relation to the anchor point on the primary icon for this display.\n\nPositive numbers move the queue up, negative numbers move it down."] =
    "Indica lo scostamento verticale (in pixel) della coda rispetto al punto di ancoraggio sull'icona principale di questo riquadro.\n\nI numeri positivi spostano la coda in alto, quelli negativi in basso."
L["Icon Spacing"] = "Spaziatura delle icone"
L["Select the number of pixels between icons in the queue."] = "Scegli il numero di pixel tra le icone nella coda."

-- Hekili/UI/Styles/Timeline.lua
L["Show ETA"] = "Mostra ETA"
L["Show the seconds until the now and next picks should be used."] =
    'Mostra i secondi che mancano a quando vanno usate le scelte "ora" e "prossima".'
L["Format"] = "Formato"
L["Tenths of a second, or whole seconds."] = "Decimi di secondo, oppure secondi interi."
L["0.1 s"] = "0,1 s"
L["Whole seconds"] = "Secondi interi"
L["The diameter of the now circle (a focus ability coming up)."] =
    'Il diametro del cerchio "ora" (un\'abilità di focus in arrivo).'
L["Without Focus"] = "Senza focus"
L["Empty: the now circle holds only focus abilities (gold once ready to press) and the next box what to press. First Recommendation: the earlier layout, what to press in the now circle unless a focus ability is coming up."] =
    'Vuoto: il cerchio "ora" contiene solo abilità di focus (dorate quando sono pronte da premere) e il riquadro "prossima" cosa premere. Prima raccomandazione: la disposizione precedente, con cosa premere nel cerchio "ora" a meno che non stia arrivando un\'abilità di focus.'
L["Empty"] = "Vuoto"
L["First Recommendation"] = "Prima raccomandazione"
L["Pending Ring Color"] = "Colore dell'anello in attesa"
L["The now circle's ring while a focus ability counts down (the Timeline tab's Ring Color once it is ready)."] =
    "L'anello del cerchio \"ora\" mentre il conto alla rovescia di un'abilità di focus è in corso (il Colore dell'anello della scheda Cronologia quando è pronta)."
L["Ready Look"] = 'Aspetto "pronta"'
L["How the now circle shows a focus ability that is ready to press: the ring in the Timeline tab's Ring Color, or a glow in it, or the Gold Ring art (full colour when ready, grey and half faded while pending; fixed-colour art, so the ring colours do not apply to it)."] =
    "Come il cerchio \"ora\" mostra un'abilità di focus pronta da premere: l'anello nel Colore dell'anello della scheda Cronologia, o un bagliore di quel colore, oppure la grafica Anello dorato (a colori pieni quando è pronta, grigia e semi-sbiadita in attesa; è una grafica a colore fisso, quindi i colori dell'anello non si applicano)."
L["Ring"] = "Anello"
L["Glow"] = "Bagliore"
L["Gold Ring"] = "Anello dorato"
L["ETA"] = "ETA"
L["Sweep"] = "Scorrimento"
L["Cooldown Sweep"] = "Scorrimento del cooldown"
L["Extend: the sweep runs until the pick should be used. Cooldown: the ability's own cooldown. Off: none."] =
    "Estendi: lo scorrimento continua finché la scelta non dovrebbe essere usata. Cooldown: il cooldown dell'abilità stessa. Disattivato: nessuno."
L["Extend"] = "Estendi"
L["Off"] = "Disattivato"
L["The size of the next box (what to press now)."] = 'La dimensione del riquadro "prossima" (cosa premere subito).'
L["Frame"] = "Cornice"
L["None: the colour border (the Border options). Gold Frame: the gold frame art over the icon, in place of the border."] =
    "Nessuna: il bordo colorato (le opzioni del Bordo). Cornice dorata: la grafica della cornice dorata sopra l'icona, al posto del bordo."
L["Gold Frame"] = "Cornice dorata"
L["Gap"] = "Spazio"
L["The space between the now circle and the next box, and between the next box and the lane."] =
    'Lo spazio tra il cerchio "ora" e il riquadro "prossima", e tra il riquadro "prossima" e la corsia.'
L["Alternatives"] = "Alternative"
L["Show Alternatives"] = "Mostra alternative"
L["Show what the rotation would pick instead if the gating resource came in lower or higher than expected."] =
    "Mostra cosa sceglierebbe invece la rotazione se la risorsa che fa da soglia arrivasse più bassa o più alta del previsto."
L["Show On"] = "Mostra su"
L["Which cells show their alternatives: the now circle (a focus ability, or the first recommendation when Without Focus is that), the next box, or both."] =
    'Quali celle mostrano le loro alternative: il cerchio "ora" (un\'abilità di focus, oppure la prima raccomandazione quando è quella la scelta di Senza focus), il riquadro "prossima", oppure entrambi.'
L["Both"] = "Entrambi"
L["Count"] = "Numero"
L["How many alternatives each cell shows."] = "Quante alternative mostra ogni cella."
L["The alternatives' icon size."] = "La dimensione delle icone delle alternative."
L["Spacing"] = "Spaziatura"
L["The gap between the cell and its alternatives, and between them."] =
    "Lo spazio tra la cella e le sue alternative, e tra le alternative stesse."
L["Icon Size"] = "Dimensione delle icone"
L["The size of the picks on the lane."] = "La dimensione delle scelte sulla corsia."
L["Show the seconds under each pick on the lane."] = "Mostra i secondi sotto ogni scelta sulla corsia."
L["The lane ETA's font size."] = "La dimensione del carattere dell'ETA sulla corsia."
L["Resource Gate"] = "Soglia di risorsa"
L["Mark"] = "Segno"
L["How a pick short of its resource is marked."] = "Come viene segnata una scelta a cui manca la risorsa."
L["Veil"] = "Velo"
L["Fade"] = "Sbiadisci"
L["Corner Mark"] = "Segno d'angolo"
L["Horizon"] = "Orizzonte"
L["Seconds the lane shows; later picks are hidden."] =
    "Secondi mostrati dalla corsia; le scelte successive sono nascoste."
L["Pixels per Second"] = "Pixel per secondo"
L["How far apart picks one second apart sit."] = "Quanto distano tra loro le scelte che distano un secondo."
L["Direction"] = "Direzione"
L["Which way time runs."] = "In che verso scorre il tempo."
L["Left to Right"] = "Da sinistra a destra"
L["Right to Left"] = "Da destra a sinistra"
L["Rows"] = "Righe"
L["With two rows, a pick close to the one before it hangs on the second row."] =
    "Con due righe, una scelta vicina a quella precedente va sulla seconda riga."
L["Row Gap"] = "Distanza tra le righe"
L["Picks closer than this many pixels to the one before them take the second row."] =
    "Le scelte più vicine di questo numero di pixel a quella precedente vanno sulla seconda riga."
L["The lane's height."] = "L'altezza della corsia."
L["Opacity"] = "Opacità"
L["The opacity of the picks on the lane."] = "L'opacità delle scelte sulla corsia."
L["Dimmed Opacity"] = "Opacità attenuata"
L["The opacity of the picks after one short of its resource (they may slip)."] =
    "L'opacità delle scelte dopo una a cui manca la risorsa (potrebbero slittare)."
L["Glide"] = "Scorrimento morbido"
L["Seconds a lane pick takes to settle on a new predicted time (0: jump)."] =
    "Secondi che una scelta della corsia impiega ad assestarsi su un nuovo orario previsto (0: salta)."
L["Pin out of Combat"] = "Fissa fuori dal combattimento"
L["Out of combat the lane and the countdowns hold still between updates, timed from the first recommendation; in combat they follow the clock."] =
    "Fuori dal combattimento la corsia e i conti alla rovescia restano fermi tra un aggiornamento e l'altro, calcolati dalla prima raccomandazione; in combattimento seguono l'orologio."
L["Timers Out of Combat"] = "Timer fuori dal combattimento"
L["Show the cooldown sweeps and the countdown numbers out of combat. Off: the now circle, the next box and the lane show no sweep and no numbers until combat starts."] =
    'Mostra gli scorrimenti dei cooldown e i numeri dei conti alla rovescia fuori dal combattimento. Disattivato: il cerchio "ora", il riquadro "prossima" e la corsia non mostrano scorrimenti né numeri finché non inizia il combattimento.'
L["Ruler"] = "Righello"
L["Ruler: a baseline and a tick each second. Dots or Lines: a dot or a short line each second. Center: one line through the lane."] =
    "Righello: una linea di base e una tacca ogni secondo. Punti o Linee: un punto o una breve linea ogni secondo. Centro: una linea che attraversa la corsia."
L["Dots"] = "Punti"
L["Lines"] = "Linee"
L["The ruler's color."] = "Il colore del righello."
L["Opacity in Combat"] = "Opacità in combattimento"
L["The ruler's opacity in combat."] = "L'opacità del righello in combattimento."
L["Opacity out of Combat"] = "Opacità fuori dal combattimento"
L["The ruler's opacity out of combat."] = "L'opacità del righello fuori dal combattimento."
L["Ticks"] = "Tacche"
L["A mark each second along the lane (not with the Center style)."] =
    "Un segno ogni secondo lungo la corsia (non con lo stile Centro)."
L["Major Tick Every"] = "Tacca maggiore ogni"
L["Seconds between the taller ticks (the Ruler style)."] = "Secondi tra le tacche più alte (lo stile Righello)."
L["Focus"] = "Focus"
L["Focus Abilities"] = "Abilità di focus"
L["An ability marked focus=N in the priority (a tier, 1 highest) takes the now circle with a countdown when it comes up within the focus horizon; the lowest tier wins, then the soonest."] =
    "Un'abilità segnata focus=N nella priorità (un livello, 1 il più alto) prende il cerchio \"ora\" con un conto alla rovescia quando arriva entro l'orizzonte del focus; vince il livello più basso, poi la più vicina nel tempo."
L["Focus Horizon"] = "Orizzonte del focus"
L["Seconds ahead a focus ability takes the now circle (never past the lane's horizon)."] =
    "Secondi in anticipo con cui un'abilità di focus prende il cerchio \"ora\" (mai oltre l'orizzonte della corsia)."
L["Ring Color"] = "Colore dell'anello"
L["The now circle's ring when the focus ability is ready to press."] =
    "L'anello del cerchio \"ora\" quando l'abilità di focus è pronta da premere."
L["The now circle: a focus ability coming up."] = 'Il cerchio "ora": un\'abilità di focus in arrivo.'
L["The next box and the alternatives."] = 'Il riquadro "prossima" e le alternative.'
L["The picks on the lane."] = "Le scelte sulla corsia."
L["The lane's time axis, the ruler and the focus zone."] =
    "L'asse del tempo della corsia, il righello e la zona di focus."

-- Hekili/Options/SettingsPage.lua
L["Entered in seconds."] = "Espresso in secondi."
L["%s |4second:seconds;"] = "%s |4secondo:secondi;"
L["Entered in percent."] = "Espresso in percentuale."
L["%s%%"] = "%s%%"
L["Entered in combo points."] = "Espresso in punti combo."
L["%s |4combo point:combo points;"] = "%s |4punto combo:punti combo;"
L["Entered in %s."] = "Espresso in %s."
L["%s %s"] = "%s %s"
L["Hekili uses this priority now."] = "Hekili usa questa priorità ora."
L["Show and change this priority's settings. The Priority drop-down above picks the one Hekili uses."] =
    "Mostra e modifica le impostazioni di questa priorità. Il menu Priorità qui sopra sceglie quella che Hekili usa."
L["Consumables"] = "Consumabili"
L["on"] = "attivo"
L["off"] = "disattivo"
L["In APL: %s"] = "Nell'APL: %s"
L["|cffffd100Default:|r %s"] = "|cffffd100Predefinito:|r %s"
L["Select a priority to change this setting."] = "Seleziona una priorità per cambiare questa impostazione."
L["%s (changed)"] = "%s (modificata)"
L["Preset"] = "Preimpostazione"
L["A saved set of this specialization's settings. Pick one to use its values; Save keeps your changes in it."] =
    "Un insieme salvato delle impostazioni di questa specializzazione. Scegline uno per usarne i valori; con Salva le tue modifiche vengono salvate al suo interno."
L["Save"] = "Salva"
L["Save your changes as a new preset."] = "Salva le tue modifiche come nuova preimpostazione."
L["Save your changes in this preset."] = "Salva le tue modifiche in questa preimpostazione."
L["Revert"] = "Annulla modifiche"
L["Undo your changes: back to this preset's values."] =
    "Annulla le tue modifiche: torna ai valori di questa preimpostazione."
L["More preset actions"] = "Altre azioni delle preimpostazioni"
L["Save as New Preset..."] = "Salva come nuova preimpostazione..."
L["Rename..."] = "Rinomina..."
L["Delete"] = "Elimina"
L["Import..."] = "Importa..."
L["The priority Hekili uses for this specialization's recommendations."] =
    "La priorità che Hekili usa per le raccomandazioni di questa specializzazione."
L["Show advanced settings"] = "Mostra impostazioni avanzate"
L["Show each card's advanced settings in orange, below its other settings."] =
    "Mostra le impostazioni avanzate di ogni scheda in arancione, sotto le altre impostazioni."
L["This specialization has no advanced settings yet."] = "Questa specializzazione non ha ancora impostazioni avanzate."
L["To switch, tick Active on another specialization's page."] =
    "Per cambiare, spunta Attiva nella pagina di un'altra specializzazione."
L["Disable"] = "Disattiva"
L["Open this priority and its action lists."] = "Apri questa priorità e le sue liste di azioni."
L["Settings"] = "Impostazioni"
L["Reset %s to defaults"] = "Ripristina %s ai valori predefiniti"
L["This priority has no settings of its own."] = "Questa priorità non ha impostazioni proprie."
L["Priority Preferences"] = "Preferenze della priorità"

-- Hekili/Options/SettingsPageView.lua
L["Discard your unsaved changes and use %s?"] = "Scartare le modifiche non salvate e usare %s?"
L["Name the new preset:"] = "Nome della nuova preimpostazione:"
L["Rename %s to:"] = "Rinomina %s in:"
L["Delete the preset %s? Your current settings stay."] =
    "Eliminare la preimpostazione %s? Le impostazioni attuali restano."
L["Copy this text to share the preset (Ctrl+C):"] = "Copia questo testo per condividere la preimpostazione (Ctrl+C):"
L["Paste a preset's text (Ctrl+V):"] = "Incolla il testo di una preimpostazione (Ctrl+V):"
L["Imported the preset %s; dropped values of unknown settings or of the wrong type: %d."] =
    "Preimpostazione %s importata; valori scartati di impostazioni sconosciute o di tipo errato: %d."
L["Imported the preset %s."] = "Preimpostazione %s importata."

-- Hekili/Options/AplInput.lua
L["Use Defensive Items"] = "Usa oggetti difensivi"
L["Items"] = "Oggetti"
L["Auras"] = "Aure"
L["Set in the action list %s, entry %d."] = "Impostata nella lista di azioni %s, voce %d."
L["Racial"] = "Razza"
L["Edit Priority"] = "Modifica priorità"
L["Edit Entry"] = "Modifica voce"
L["Edit Conditions"] = "Modifica condizioni"
L["Edit Conditions…"] = "Modifica condizioni…"
L["Accept"] = "Accetta"
L["Read-only in combat."] = "Sola lettura in combattimento."
L["Fix %d |4error:errors; to accept."] = "Correggi %d |4errore:errori; per accettare."
L["%d |4Error:Errors;"] = "%d |4errore:errori;"
L["%d |4Warning:Warnings;"] = "%d |4avviso:avvisi;"
L["Valid"] = "Valido"
L["Changed"] = "Modificato"
L["Checks"] = "Controlli"
L["Issues"] = "Problemi"
L["No issues"] = "Nessun problema"
L["Modifiers"] = "Modificatori"
L["Name"] = "Nome"
L["Add Check"] = "Aggiungi controllo"
L["Add Group"] = "Aggiungi gruppo"
L["Move Up"] = "Sposta su"
L["Move Down"] = "Sposta giù"
L["Move out of Group"] = "Sposta fuori dal gruppo"
L["Move into Group"] = "Sposta in un gruppo"
L["Reverse This Group"] = "Inverti questo gruppo"
L["automatic group"] = "gruppo automatico"
L["Duplicate"] = "Duplica"
L["Fix"] = "Correggi"
L["Value Only"] = "Solo il valore"
L["Result"] = "Risultato"
L["Resource"] = "Risorsa"
L["The whole condition"] = "L’intera condizione"
L["This check is true."] = "Questo controllo è vero."
L["This check is false."] = "Questo controllo è falso."
L["This group is true."] = "Questo gruppo è vero."
L["This group is false."] = "Questo gruppo è falso."
L["The whole condition is true."] = "L’intera condizione è vera."
L["The whole condition is false."] = "L’intera condizione è falsa."
L["%s: %s."] = "Valore attuale di «%s»: %s."
L["Your %s: %s."] = "Il tuo valore di %s: %s."
L["It must be more than %s."] = "Deve essere più di %s."
L["It must be at least %s."] = "Deve essere almeno %s."
L["It must be less than %s."] = "Deve essere meno di %s."
L["It must be at most %s."] = "Deve essere al massimo %s."
L["It must be %s."] = "Deve essere %s."
L["It must not be %s."] = "Non deve essere %s."
L["Not is on: it turns the answer around."] = "La negazione «Non» è attiva: inverte il risultato."
L["All of its checks are true."] = "Tutti i suoi controlli sono veri."
L["None of its checks is true."] = "Nessuno dei suoi controlli è vero."
L["These are true:"] = "Questi sono veri:"
L["These are false:"] = "Questi sono falsi:"
L["These are not known:"] = "Questi non sono noti:"
L["Group %d"] = "Gruppo %d"
L["Unknown: %s"] = "Sconosciuto: %s"
L["the text has an error"] = "il testo contiene un errore"
L["a check has an error"] = "un controllo contiene un errore"
L["no value right now"] = "nessun valore al momento"
L["sec"] = "s"
L["It is the first in its group."] = "È il primo del suo gruppo."
L["It is the last in its group."] = "È l’ultimo del suo gruppo."
L["It is in the outermost group."] = "È nel gruppo più esterno."
L["There is no other group."] = "Non ci sono altri gruppi."
L["There is no check yet."] = "Non c’è ancora nessun controllo."
L["Yes"] = "Sì"
L["No"] = "No"
L["Search"] = "Cerca"
L["No matches"] = "Nessun risultato"
L["Nothing to search."] = "Niente da cercare."
L["Not in the list: %s. Kept as written."] = "Non è nell’elenco: %s. Resta come scritto."
L["Pick one first."] = "Scegli prima un elemento."
L["Back"] = "Indietro"
L["See also"] = "Vedi anche"
L["Select"] = "Seleziona"
L["Click to select. Drag to move."] = "Clicca per selezionare. Trascina per spostare."
L["Not kept: %s"] = "Non mantenuto: %s"
L["Move to Action List"] = "Sposta in una lista di azioni"
L["New Action List…"] = "Nuova lista di azioni…"
L["never runs"] = "non viene mai eseguita"
L["The entry may still be shown for another enemy, as a target swap."] =
    "La voce può comunque essere mostrata per un altro nemico, come cambio di bersaglio."
L["Action Result"] = "Risultato dell'azione"
L["Label Result"] = "Risultato dell'etichetta"
L["Icon Result"] = "Risultato dell'icona"
L["Add Modifier"] = "Aggiungi modificatore"
L["All"] = "Tutto"
L["Remove"] = "Rimuovi"
L["Not set"] = "Non impostato"
L["Click for more."] = "Clicca per saperne di più."
L["Remove. Also clears %s."] = "Rimuovi. Cancella anche: %s."
L["Entries"] = "Voci"
L["Entry Summary"] = "Riepilogo della voce"
L["Add Entry Below"] = "Aggiungi voce sotto"
L["Duplicate Entry"] = "Duplica voce"
L["Delete Entry"] = "Elimina voce"
L["Enable or Disable"] = "Attiva o disattiva"
L["(empty list)"] = "(lista vuota)"
L["New Action List"] = "Nuova lista di azioni"
L["Line %d"] = "Riga %d"
L["Create and Move"] = "Crea e sposta"
L["Restart Sequence"] = "Riavvia sequenza"
L["Sequence"] = "Sequenza"
L["Add Call in %s"] = "Aggiungi chiamata in %s"
L["Remove Action List %s?"] = "Rimuovere la lista di azioni %s?"
L["Remove Action List"] = "Rimuovi la lista di azioni"
L["The action lists default and precombat cannot be removed."] =
    "Le liste di azioni default e precombat non si possono rimuovere."
L["Removing this action list deletes its entries (%d)."] =
    "Rimuovendo questa lista di azioni si eliminano le sue voci (%d)."
L["Called from %s."] = "Chiamata da: %s."
L["Deleting its last entry removes this action list. Called from %s."] =
    "Eliminando la sua ultima voce si rimuove questa lista di azioni. Chiamata da: %s."
L["Moving its last entry removes this action list. Called from %s."] =
    "Spostando la sua ultima voce si rimuove questa lista di azioni. Chiamata da: %s."
L["Call Instead"] = "Chiama invece"
L["Change Calls"] = "Cambia chiamate"
L["Delete Calls"] = "Elimina chiamate"
L["Delete Calls also removes: %s."] = "«Elimina chiamate» rimuove anche: %s."
L["Accept removes the comment in %s."] = "Accettando si rimuove il commento in: %s."
L["The comment in %s is gone."] = "Il commento in %s non c'è più."
L["The comment in line %d is gone."] = "Il commento alla riga %d non c'è più."
L["No ability"] = "Nessuna abilità"
L["and %d more"] = "e altri %d"
L["The action list %s has no entries, so the text leaves it out."] =
    "La lista di azioni %s non ha voci, quindi il testo la omette."
L["Built-in priority. Updates replace your changes; copy it to keep them."] =
    "Priorità integrata. Gli aggiornamenti sostituiscono le tue modifiche; copiala per conservarle."
L["No description for this name yet."] = "Questo nome non ha ancora una descrizione."
L["For %s, write target.health.pct<=%d, not <%d: when it becomes usable, Hekili can read exactly %d."] =
    "Per %s, scrivi target.health.pct<=%d, non <%d: quando diventa utilizzabile, Hekili può leggere esattamente %d."
L["Used in %d |4entry:entries;."] = "Usato in %d |4voce:voci;."
L["Not used yet."] = "Non ancora usato."

-- Hekili/Options/EntryTab.lua
L["This entry gave an error in play: %s"] = "Questa voce ha dato un errore in gioco: %s"
L["This entry is no longer in the priority. Nothing was changed."] =
    "Questa voce non è più nella priorità. Non è stato modificato nulla."

-- Hekili/Options/PriorityTab.lua
L["Changes not imported yet. Press Import to use them."] = "Modifiche non ancora importate. Premi Importa per usarle."
L["This text differs from your action lists. Import replaces them."] =
    "Questo testo è diverso dalle tue liste di azioni. Importa le sostituisce."
L["Editing your action lists, not the Source text."] =
    "Stai modificando le tue liste di azioni, non il testo della fonte."
L["Edit Source Text Instead"] = "Modifica invece il testo della fonte"
L["Your changes in this window will be lost."] = "Le tue modifiche in questa finestra andranno perse."
L["Discard Changes"] = "Scarta le modifiche"
L["Replace the Source text?"] = "Sostituire il testo della fonte?"
L["The Source text has changes that are not in your action lists. They will be lost."] =
    "Il testo della fonte contiene modifiche che non sono nelle tue liste di azioni. Andranno perse."
L["Replace"] = "Sostituisci"
L["This priority is not the one you opened any more. Nothing was changed."] =
    "Questa priorità non è più quella che hai aperto. Non è stato cambiato nulla."
L["Edit this priority's action lists. Accept puts them into the Source text; Import puts that to use."] =
    "Modifica le liste di azioni di questa priorità. Accetta le mette nel testo della fonte; Importa lo applica."

-- Hekili/Options/CdmPanelView.lua
L["In combat"] = "In combattimento"
L["Checking layout"] = "Verifica del layout"
L["Reload pending"] = "Ricaricamento in sospeso"
L["Managed by Hekili"] = "Gestito da Hekili"
L["Your layout"] = "Il tuo layout"
L["On a bar"] = "Su una barra"
L["Not on a bar"] = "Non su una barra"
L["Layout"] = "Layout"
L["Auras Hekili reads"] = "Aure lette da Hekili"
L["Turn one off and Hekili ignores it."] = "Disattivane una e Hekili la ignora."
L["Search auras"] = "Cerca aure"
L["%d of %d read by Hekili"] = "%d di %d lette da Hekili"
L["|cffffd100Gold|r: on a bar   |cffa19d92Grey|r: not on a bar"] =
    "|cffffd100Oro|r: su una barra   |cffa19d92Grigio|r: non su una barra"
L["No aura matches."] = "Nessuna aura corrisponde."

-- Hekili/Integrations/Recommendations.lua
L["A recommendation listener for the %s display was not registered: %d listeners with a display are registered already."] =
    "Un ascoltatore di suggerimenti per la visualizzazione %s non è stato registrato: %d ascoltatori con una visualizzazione sono già registrati."

-- Hekili/Engine/Sim/Scripts.lua
L["an entry in the priority %s (%s, entry %d) has a condition that gives an error. It is skipped while it does. Open the entry to see the error."] =
    "una voce della priorità %s (%s, voce %d) ha una condizione che dà errore. Finché lo dà, viene saltata. Apri la voce per vedere l'errore."
L["This priority compares %s with %d exact values; Hekili can watch %d. Those conditions use the nearest 1%% instead."] =
    "Questa priorità confronta %s con %d valori esatti; Hekili può osservarne %d. Quelle condizioni usano invece il passo dell'1%% più vicino."
L["Priority '%s' list '%s' line %d reads the window '%s', which this priority does not declare, so that window reads as closed and the line may never fire, or fire differently. If this is a copy of a built-in priority, copy it again."] =
    "La priorità '%s', lista '%s', riga %d legge la finestra '%s', che questa priorità non dichiara, quindi quella finestra risulta chiusa e la riga potrebbe non attivarsi mai, o attivarsi diversamente. Se è una copia di una priorità integrata, copiala di nuovo."
L["Priority %s, list %s, line %d reads your health without health.known first. While Hekili cannot read your health it counts as full, so this line can show when it should not: start its condition with health.known&."] =
    "Priorità %s, lista %s, riga %d legge la tua salute senza health.known davanti. Finché Hekili non può leggere la tua salute, la considera piena, quindi questa riga può comparire quando non dovrebbe: inizia la sua condizione con health.known&."

-- Hekili/Engine/Sim/Core.lua
L["|cFFFF0000WARNING|r: This version of Hekili Forever is for a newer WoW Forever client; you should reinstall for %s."] =
    "|cFFFF0000ATTENZIONE|r: questa versione di Hekili Forever è per un client WoW Forever più recente; dovresti reinstallare per %s."

-- No longer used (the English changed or went away): reuse or delete
L["Now: %s"] = "Ora: %s"
L["%s: once health is under (%%)"] = "%s: quando la salute scende sotto (%%)"
L["The priority shows %s in the Defensives display once your health is under this percentage (Hekili reads it in 1%% steps), and only while Hekili can read your health in combat."] =
    "La priorità mostra %s nel riquadro Difese quando la tua salute scende sotto questa percentuale (Hekili la legge a passi dell'1%%), e solo finché Hekili può leggere la tua salute in combattimento."
L["Specify the time, in seconds, as a number or as an expression that evaluates to a number.\nDefault is |cFFFFD1000.5|r.  An example expression would be |cFFFFD100energy.time_to_max|r."] =
    "Indica il tempo, in secondi, come numero o come espressione che dà un numero.\nIl valore predefinito è |cFFFFD1000.5|r.  Un esempio di espressione è |cFFFFD100energy.time_to_max|r."
L["|cFFFFD100When should I do it|r\nYou should generate the snapshot when the issue is actively happening. If you look at the recommendations and think \"this seems wrong\", that's when you should do it. Most of the time, issues can be recreated at training dummies.\n\nFor example, if the issue usually happens 20 seconds into your rotation, then an out-of-combat prepull snapshot isn't going to help the Dev or other community members diagnose and fix the issue.\n\n|cFFFFD100How do I do it|r\nYou can generate a snapshot one of 2 ways:\n• Pressing the snapshot keybind: |cffffd100%s|r\n• Pressing the pause keybind: |cffffd100%s|r\n\n|cFFFFD100Okay I made one, where is it?|r\nThe snapshot can be retrieved by picking it from dropdown list near the top of this window, then copying it from the textbox that appears. Be sure to press |cFFFFD100Ctrl + A|r before copying it so that you get the entire thing. It should be very, very long."] =
    "|cFFFFD100Quando farla|r\nDevi generare l'istantanea mentre il problema si sta verificando. Se guardi le raccomandazioni e pensi \"questo sembra sbagliato\", è quello il momento. Quasi sempre i problemi si possono riprodurre sui manichini d'addestramento.\n\nPer esempio, se il problema di solito si presenta 20 secondi dopo l'inizio della rotazione, un'istantanea fatta prima dell'attacco fuori dal combattimento non aiuterà lo sviluppatore o gli altri membri della comunità a capire e risolvere il problema.\n\n|cFFFFD100Come si fa|r\nPuoi generare un'istantanea in 2 modi:\n• Premendo la scorciatoia dell'istantanea: |cffffd100%s|r\n• Premendo la scorciatoia della pausa: |cffffd100%s|r\n\n|cFFFFD100Ok, l'ho fatta, dov'è?|r\nL'istantanea si recupera scegliendola dal menu a tendina in alto in questa finestra e copiandola dalla casella di testo che compare. Premi |cFFFFD100Ctrl + A|r prima di copiarla per prenderla tutta. Dovrebbe essere molto, molto lunga."
L[" and "] = " e "
L["The %s priority was retired; a spec that used it now runs its default priority."] =
    "La priorità %s è stata ritirata; una specializzazione che la usava ora usa la sua priorità predefinita."
L["The %s priorities were retired; a spec that used one now runs its default priority."] =
    "Le priorità %s sono state ritirate; una specializzazione che ne usava una ora usa la sua priorità predefinita."
L["When checked, this entry will require that the player have enough energy to trigger Ferocious Bite's full damage bonus."] =
    "Se selezionato, questa voce richiederà che il giocatore abbia abbastanza energia per ottenere il bonus di danno completo di Morso feroce."
