-- Locales/itIT.lua
-- Italian (itIT) translation of Hekili Forever (Hekili_Rogue). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Rogue", "itIT")
if not L then
    return
end

-- Hekili_Rogue/Rogue.lua
L["Assassination"] = "Assassinio"
L["Combat"] = "Combattimento"
L["Subtlety"] = "Scaltrezza"
L["You Are Stealthed"] = "Sei furtivo"
L["Yes while you are stealthed."] = "Sì finché sei furtivo."
L["You are stealthed"] = "Sei furtivo"
L["You are not stealthed"] = "Non sei furtivo"
L["Stealth Time Left"] = "Tempo furtivo rimanente"
L["The time until you are no longer stealthed; 0 while you are not."] = "Il tempo prima che tu non sia più furtivo; 0 finché non lo sei."
L["Stealthed"] = "Furtivo"
L["Whether you are hidden by one of these: {spell:1784}, {spell:1856}."] = "Se uno di questi effetti ti nasconde: {spell:1784}, {spell:1856}."
L["Rotation"] = "Rotazione"
L["Which abilities the priority recommends."] = "Quali abilità raccomanda la priorità."
L["Use {spell:53}"] = "Usa {spell:53}"
L["Builds combo points with {spell:53}, keeps {spell:16511} on the target and spends 4 combo points on {spell:2098}, for a dagger in your main hand."] = "Accumula punti combo con {spell:53}, mantiene {spell:16511} sul bersaglio e spende 4 punti combo in {spell:2098}, per un pugnale nella mano primaria."
L["Use {spell:8647}"] = "Usa {spell:8647}"
L["Keeps {spell:8647} on the target and holds your other finishers while it needs refreshing, for when your raid assigns it to you."] = "Mantiene {spell:8647} sul bersaglio e trattiene le altre mosse finali finché va rinnovata, per quando la tua incursione te la assegna."
L["Start in {spell:1784}"] = "Inizia in {spell:1784}"
L["Recommends {spell:1784} before the pull."] = "Raccomanda {spell:1784} prima del pull."
L["Use {spell:8676} Opener"] = "Apri con {spell:8676}"
L["Opens the fight with {spell:8676} when you start in {spell:1784}. While on, {spell:703} is suggested only if Use {spell:1856} for Damage is on too."] = "Apre il combattimento con {spell:8676} quando inizi in {spell:1784}. Se attivo, {spell:703} viene raccomandato solo se è attivo anche «Usa {spell:1856} per i danni»."
L["Use {spell:1856} for Damage"] = "Usa {spell:1856} per i danni"
L["Recommends {spell:1856} during the fight, then {spell:703} from the {spell:1784} it gives, while {spell:703}'s effect is not on the target. Even when off, {spell:1856} follows a missed {spell:14278} if you have it."] = "Raccomanda {spell:1856} durante il combattimento, poi {spell:703} dalla {spell:1784} che concede, finché l'effetto di {spell:703} non è attivo sul bersaglio. Anche se disattivato, {spell:1856} segue un {spell:14278} mancato, se lo hai."
L["Prioritise {spell:5171}"] = "Dai priorità a {spell:5171}"
L["Refreshes {spell:5171} before your damage finishers."] = "Rinnova {spell:5171} prima delle mosse finali di danno."
L["{spell:5171} Minimum Energy"] = "Energia minima per {spell:5171}"
L["With {spell:1316709}, waits for this much energy before {spell:5171}. Helps on long fights, costs on short ones. The default matches the simulated rotation."] = "Con {spell:1316709}, attende questa energia prima di {spell:5171}. Aiuta nei combattimenti lunghi, costa in quelli brevi. Il valore predefinito corrisponde alla rotazione simulata."
L["{spell:5171} Combo Point Cap"] = "Limite punti combo per {spell:5171}"
L["With {spell:1316709}, casts {spell:5171} at up to this many combo points. The default matches the simulated rotation."] = "Con {spell:1316709}, usa {spell:5171} con al massimo questi punti combo. Il valore predefinito corrisponde alla rotazione simulata."
L["{spell:5171} Only With Bleeds"] = "{spell:5171} solo con sanguinamenti"
L["With {spell:1316709}, casts {spell:5171} only while {spell:703}, {spell:1316709} and {spell:1943} are all on the target. The default matches the simulated rotation."] = "Con {spell:1316709}, usa {spell:5171} solo mentre {spell:703}, {spell:1316709} e {spell:1943} sono tutti sul bersaglio. Il valore predefinito corrisponde alla rotazione simulata."
L["{item:7676} During {spell:1316709}"] = "{item:7676} durante {spell:1316709}"
L["With {spell:1316709}, uses {item:7676} at 25 energy or less while {spell:1316709} is on the target and you have fewer than 3 combo points, in place of its usual timing. The default matches the simulated rotation."] = "Con {spell:1316709}, usa {item:7676} con 25 di energia o meno mentre {spell:1316709} è sul bersaglio e hai meno di 3 punti combo, invece del suo momento abituale. Il valore predefinito corrisponde alla rotazione simulata."
L["{item:7676} Only During {spell:1259812}"] = "{item:7676} solo durante {spell:1259812}"
L["With {spell:1259812}, uses {item:7676} only while {spell:1259812} is active. The default matches the simulated rotation."] = "Con {spell:1259812}, usa {item:7676} solo mentre {spell:1259812} è attivo. Il valore predefinito corrisponde alla rotazione simulata."
L["{spell:1329283} Energy Cap"] = "Limite di energia di {spell:1329283}"
L["Uses {spell:1329283} only at or below this much energy. 110 removes the cap. The default matches the simulated rotation."] = "Usa {spell:1329283} solo con questa energia o meno. 110 toglie il limite. Il valore predefinito corrisponde alla rotazione simulata."
L["No Wait for {spell:5171} or {spell:1316709}"] = "Non attendere {spell:5171}/{spell:1316709}"
L["Uses your trinkets, racial abilities and the other cooldowns the priority saves for {spell:5171} or {spell:1316709} as soon as they are ready. The default matches the simulated rotation."] = "Usa i tuoi monili, le abilità razziali e gli altri recuperi che la priorità conserva per {spell:5171} o {spell:1316709} appena sono pronti. Il valore predefinito corrisponde alla rotazione simulata."
L["{spell:14185} Energy Cap"] = "Limite di energia di {spell:14185}"
L["Uses {spell:14185} only at or below this much energy. The default matches the simulated rotation."] = "Usa {spell:14185} solo con questa energia o meno. Il valore predefinito corrisponde alla rotazione simulata."
L["{spell:14185} After {spell:1856}"] = "{spell:14185} dopo {spell:1856}"
L["Also waits for {spell:1856} to be on cooldown before {spell:14185}. The default matches the simulated rotation."] = "Attende anche che {spell:1856} sia in recupero prima di {spell:14185}. Il valore predefinito corrisponde alla rotazione simulata."
L["{spell:5171} waits for full energy. For long boss fights; costs on short ones."] = "{spell:5171} attende l'energia al massimo. Per i combattimenti lunghi contro boss; peggio in quelli brevi."
L["Combat (wowsims.com)"] = "Combattimento (wowsims.com)"
L["Assassination (wowsims.com)"] = "Assassinio (wowsims.com)"
L["Subtlety (wowsims.com)"] = "Scaltrezza (wowsims.com)"
L["Long boss fights"] = "Combattimenti lunghi contro boss"
