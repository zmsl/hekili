-- Locales/itIT.lua
-- Italian (itIT) translation of Hekili Forever (Hekili_Warrior). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Warrior", "itIT")
if not L then
    return
end

-- Hekili_Warrior/Warrior.lua
L["Arms"] = "Armi"
L["Fury"] = "Furia"
L["Protection"] = "Protezione"
L["Change Stance"] = "Cambia postura"
L["Changes your stance in the forecast. Class modules use it, not priorities."] = "Cambia la tua postura nella previsione. Lo usano i moduli di classe, non le priorità."
L["Stances"] = "Posture"
L["Rage Kept on Stance Change"] = "Ira dopo il cambio di postura"
L["The rage you would still have if you changed stance now."] = "L'ira che ti resterebbe se cambiassi postura adesso."
L["{spell:5308} Phase"] = "Fase di {spell:5308}"
L["Yes while the health of your target is low enough for this ability: {spell:5308}."] = "Sì finché la salute del tuo bersaglio è abbastanza bassa per questa abilità: {spell:5308}."
L["Target"] = "Bersaglio"
L["Your target is low enough for this ability: {spell:5308}"] = "La salute del tuo bersaglio è abbastanza bassa per questa abilità: {spell:5308}"
L["Your target is not low enough for this ability: {spell:5308}"] = "La salute del tuo bersaglio non è abbastanza bassa per questa abilità: {spell:5308}"
L["Time to Main Hand Swing"] = "Tempo al colpo della mano primaria"
L["The time until your main hand swings again."] = "Il tempo che manca al prossimo colpo della tua mano primaria."
L["Weapon Swings"] = "Colpi dell'arma"
L["Time to Off Hand Swing"] = "Tempo al colpo della mano secondaria"
L["The time until your off hand swings again; 3600 with no weapon there."] = "Il tempo che manca al prossimo colpo della tua mano secondaria; 3600 senza un'arma in quella mano."
L["Rage"] = "Ira"
L["The rage at which {spell:78} and {spell:845} are queued."] = "L'ira a cui le abilità {spell:78} e {spell:845} vengono messe in coda."
L["Rotation"] = "Rotazione"
L["Which abilities the priority recommends."] = "Quali abilità raccomanda la priorità."
L["None: never uses {spell:7386}. Help: stacks {spell:7386} to 5 on a single target. Maintain: also refreshes it before it runs out."] = "Nessuno: non usa mai {spell:7386}. Aiuta: accumula {spell:7386} fino a 5 su un solo bersaglio. Mantieni: lo rinnova anche prima che scada."
L["None"] = "Nessuno"
L["Help"] = "Aiuta"
L["Maintain"] = "Mantieni"
L["{spell:7384} Weaving"] = "Intercala {spell:7384}"
L["Swaps to {spell:2457} for {spell:7384} when it becomes usable, then back to {spell:2458}."] = "Passa alla {spell:2457} per {spell:7384} quando diventa utilizzabile, poi torna alla {spell:2458}."
L["{spell:78} Threshold"] = "Soglia di {spell:78}"
L["{spell:78} is queued once your rage is at or above this."] = "L'abilità {spell:78} viene messa in coda quando la tua ira raggiunge o supera questo valore."
L["{spell:78} Threshold (Cooldowns Away)"] = "Soglia di {spell:78} (in ricarica)"
L["While neither {spell:23881} nor {spell:1680} is ready within one GCD, {spell:78} is queued once your rage is above this."] = "Finché le abilità {spell:23881} e {spell:1680} non sono pronte entro un cooldown globale, l'abilità {spell:78} viene messa in coda quando la tua ira supera questo valore."
L["{spell:845} Threshold"] = "Soglia di {spell:845}"
L["With more than one enemy, {spell:845} is queued once your rage is at or above this."] = "Con più di un nemico, l'abilità {spell:845} viene messa in coda quando la tua ira raggiunge o supera questo valore."
L["Use {spell:1719}"] = "Usa {spell:1719}"
L["Recommends {spell:1719} when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Only with Stance Dance on."] = "Raccomanda {spell:1719} quando un altro uso entra ancora nel combattimento o il combattimento sta per finire, e vi allinea i tuoi tempi di recupero razziali e dei monili. Solo con il cambio di postura attivo."
L["Stance Dance"] = "Cambio di postura"
L["Fights from {spell:2457}. On: leaves {spell:2458} at once for {spell:7384} or {spell:772}, and lets {spell:1719} swap to {spell:2458}. Off: goes back to {spell:2457} only when nothing else is ready."] = "Combatte in {spell:2457}. Attivato: lascia subito la {spell:2458} per {spell:7384} o {spell:772} e permette a {spell:1719} di passare alla {spell:2458}. Disattivato: torna alla {spell:2457} solo quando nient'altro è pronto."
L["Recommends {spell:1719} when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it."] = "Raccomanda {spell:1719} quando un altro uso entra ancora nel combattimento o il combattimento sta per finire, e vi allinea i tuoi tempi di recupero razziali e dei monili."
L["{spell:5308} Swap"] = "Cambio per {spell:5308}"
L["Below 20% target health, swaps to {spell:2458} for {spell:5308}. Off: stays in {spell:71}."] = "Con il bersaglio sotto il 20%, passa alla {spell:2458} per {spell:5308}. Disattivato: resta in {spell:71}."
L["Recommends {spell:1719} below 20% target health, in {spell:2458} (turn on {spell:5308} Swap)."] = "Raccomanda {spell:1719} con il bersaglio sotto il 20%, in {spell:2458} (attiva Cambio per {spell:5308})."
L["{spell:772} Weave"] = "Intercala {spell:772}"
L["Swaps to {spell:2457} to keep {spell:772} on a single target outside {spell:5308} range, then back to {spell:2458}."] = "Passa alla {spell:2457} per mantenere {spell:772} su un solo bersaglio fuori dalla fase di {spell:5308}, poi torna alla {spell:2458}."
L["Maintain {spell:1160}"] = "Mantieni {spell:1160}"
L["Keep {spell:1160} on the target, as a raid tank does. Off: the priority never shows it."] = "Tieni {spell:1160} sul bersaglio, come fa un tank da incursione. Disattivato: la priorità non lo mostra mai."
L["Maintain {spell:6343}"] = "Mantieni {spell:6343}"
L["Keep {spell:6343}'s slow on the target, recasting it only when it is missing (that includes the levels before {spell:12294}). Off: the priority never shows {spell:6343}."] = "Tieni il rallentamento di {spell:6343} sul bersaglio, rilanciandolo solo quando manca (anche ai livelli prima di {spell:12294}). Disattivato: la priorità non mostra mai {spell:6343}."
L["Protection (wowsims.com)"] = "Protezione (wowsims.com)"
L["Fury (wowsims.com)"] = "Furia (wowsims.com)"
L["Arms (wowsims.com)"] = "Armi (wowsims.com)"
L["Fury 2H (wowsims.com)"] = "Furia a due mani (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Recklessness (wowsims.com)"] = "Avventatezza (wowsims.com)"
L["The wowsims.com priority's Recklessness ON/OFF switch (its default in wowsims's own APL)."] = "L'interruttore Avventatezza ON/OFF della priorità wowsims.com (il suo valore predefinito nell'APL di wowsims)."
L["Stance Dance (wowsims.com)"] = "Danza delle posizioni (wowsims.com)"
L["The wowsims.com priority's Stance Dance ON/OFF switch (its default in wowsims's own APL)."] = "L'interruttore Danza delle posizioni ON/OFF della priorità wowsims.com (il suo valore predefinito nell'APL di wowsims)."
L["Rend Weave (wowsims.com)"] = "Alternanza Squartamento (wowsims.com)"
L["The wowsims.com priority's Rend Weave ON/OFF switch (its default in wowsims's own APL)."] = "L'interruttore Alternanza Squartamento ON/OFF della priorità wowsims.com (il suo valore predefinito nell'APL di wowsims)."
