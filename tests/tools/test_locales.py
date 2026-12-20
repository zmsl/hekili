"""Offline tests for tools/locales.py: the translation files match the code, and the key reader is exact."""

import contextlib
import io
import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "..", "tools"))
import locales  # noqa: E402


class Repository(unittest.TestCase):
    def test_translation_files_are_up_to_date(self):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            rc = locales.main(["--check"])
        self.assertEqual(rc, 0, out.getvalue())

    def test_every_string_table_loads_first_and_before_the_code(self):
        for name, toc in locales.addons():
            if not os.path.isdir(locales.locales_dir(name)):
                continue
            with open(toc, encoding="utf-8") as f:
                lines = [l.strip() for l in f if l.strip() and not l.startswith("#")]
            block = ["Locales\\enUS.lua"] + ["Locales\\%s.lua" % loc for loc in locales.languages(name)]
            if name == locales.CORE:
                block.append("Locales\\Locales.lua")
            start = lines.index(block[0])
            self.assertEqual(lines[start : start + len(block)], block, name)
            first_code = next(i for i, l in enumerate(lines) if l.endswith(".lua") and not l.startswith("Locales\\"))
            if name == locales.CORE:  # after the facade, before Hekili.lua
                first_code = lines.index("Hekili.lua")
            self.assertLess(start + len(block) - 1, first_code, name)

    def test_every_language_of_the_core_has_a_file_in_each_pack(self):
        core = set(locales.languages(locales.CORE))
        self.assertTrue({"deDE", "esES", "frFR", "itIT", "zhCN"} <= core)
        for name, (grouped, _, _) in ((n, locales.collect(t)) for n, t in locales.addons()):
            if grouped:
                self.assertEqual(set(locales.languages(name)), core, name)

    def test_the_shared_content_loads_its_text_first(self):
        # L1808: the Healthstone's and healing potion's names (Shared/Consumables.lua) are the shared content's text
        with open(os.path.join(locales.SRC, "Hekili_Shared", "Hekili_Shared.toc"), encoding="utf-8") as f:
            files = [line.strip() for line in f if line.strip().endswith(".lua")]
        self.assertEqual("Locales\\enUS.lua", files[0])
        self.assertLess(files.index("Locales\\zhCN.lua"), files.index("Shared\\Consumables.lua"))


class Keys(unittest.TestCase):
    def keys(self, src):
        keys, problems = locales.keys_in(src, "t.lua")
        return [k for k, _ in keys], [p for _, p in problems]

    def test_literals_and_literal_chains(self):
        keys, problems = self.keys('a = L["One"] b = L[ "Two " .. -- note\n "parts" ] c = L[\'it\\\'s\']')
        self.assertEqual(keys, ["One", "Two parts", "it's"])
        self.assertEqual(problems, [])

    def test_escapes_are_decoded(self):
        keys, _ = self.keys('x = L["a\\nb \\"q\\" \\124cFFFFFFFF"]')
        self.assertEqual(keys, ['a\nb "q" |cFFFFFFFF'])

    def test_a_variable_key_is_a_problem(self):
        keys, problems = self.keys("x = L[ name ] y = L[ \"a\" .. name ]")
        self.assertEqual(keys, [])
        self.assertEqual(len(problems), 2)

    def test_strings_comments_and_other_names_are_ignored(self):
        keys, problems = self.keys('-- L["no"]\ns = "L[\\"no\\"]" t.L["no"] XL["no"] L2["no"]')
        self.assertEqual(keys, [])
        self.assertEqual(problems, [])


class Render(unittest.TestCase):
    def test_enus_is_every_key_as_true_under_a_silent_default_locale(self):
        text = locales.render_enus("Hekili_Warrior", {"src/Hekili_Warrior/Warrior.lua": ["Arms", 'say "hi"']})
        self.assertIn('local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Warrior", "enUS", true, true)\n', text)
        self.assertIn('-- Hekili_Warrior/Warrior.lua\nL["Arms"] = true\nL[\'say "hi"\'] = true\n', text)

    def test_a_language_file_registers_its_own_locale_and_returns_elsewhere(self):
        text = locales.render("Hekili_Warrior", "zhCN", {"src/Hekili_Warrior/Warrior.lua": ["Arms", "Fury"]}, {"Arms": "武器"})
        self.assertIn('local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Warrior", "zhCN")\nif not L then\n    return\nend\n', text)
        self.assertIn('L["Arms"] = "武器"\n-- L["Fury"] = ""\n', text)


class Alias(unittest.TestCase):
    def test_one_spanish_file_registers_for_both_clients(self):
        text = locales.render("Hekili", "esES", {"src/Hekili/A.lua": ["Reset"]}, {})
        self.assertIn('local Locale = LibStub("AceLocale-3.0")\n', text)
        self.assertIn('local L = Locale:NewLocale("Hekili", "esES") or Locale:NewLocale("Hekili", "esMX")\n', text)
        self.assertIn("(esES, esMX)", text)

    def test_the_alias_is_not_a_missing_file(self):
        self.assertEqual(locales.client_locales("esES"), ["esES", "esMX"])
        self.assertEqual(locales.client_locales("deDE"), ["deDE"])


class Length(unittest.TestCase):
    def test_a_short_label_over_one_and_a_half_times_its_english_warns(self):
        self.assertTrue(locales.length_warning("Reset", "Zurücksetzen"))
        self.assertIsNone(locales.length_warning("Reset", "Zurück"))
        self.assertIsNone(locales.length_warning("A key of more than twenty-four characters", "x" * 90))

    def test_the_repository_reports_without_failing(self):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            rc = locales.main(["--report"])
        self.assertEqual(rc, 0)
        self.assertIn("itIT", out.getvalue())

    def test_missing_counts(self):
        cov = locales.coverage()
        done, total, missing = cov["deDE"]["Hekili"]
        self.assertEqual(done + len(missing), total)  # holds for any translation state (deDE is now translated)


class Adopt(unittest.TestCase):
    def test_a_new_pack_file_takes_every_key_the_core_translates(self):
        core = {"Arms": "武器", "Combat": "战斗", "Other": "x"}
        self.assertEqual(locales.adopt(["Arms", "Combat"], {}, core, {"Arms"}), {"Arms": "武器", "Combat": "战斗"})

    def test_an_existing_file_takes_only_the_pack_s_own_keys_from_the_core(self):
        core = {"Arms": "武器", "Combat": "战斗"}
        self.assertEqual(locales.adopt(["Arms", "Combat"], {"Fury": "狂怒"}, core, {"Arms"}), {"Fury": "狂怒", "Arms": "武器"})
        self.assertEqual(locales.adopt(["Arms"], {"Arms": "臂"}, core, {"Arms"}), {"Arms": "臂"})  # its own wins


class PackNames(unittest.TestCase):
    def test_register_pack_first_arguments(self):
        src = 'spec:RegisterPack(\n    "Arms (wowsims.com)",\n    1,\n    [[x]]\n)\nspec:RegisterPack( name, 1, "" )'
        self.assertEqual(locales.pack_names_in(src), [("Arms (wowsims.com)", 2)])

    def test_a_label_that_reads_as_another_priority_is_a_problem(self):
        packs = ["Arms (wowsims.com)", "Fury (wowsims.com)"]
        self.assertEqual(locales.label_problems("Hekili_Warrior", packs, {"Arms (wowsims.com)": "武器"}, "zhCN"), [])
        self.assertTrue(locales.label_problems("Hekili_Warrior", packs, {"Arms (wowsims.com)": "Fury (wowsims.com)"}, "zhCN"))
        self.assertTrue(locales.label_problems("Hekili_Warrior", packs, {"Arms (wowsims.com)": "X", "Fury (wowsims.com)": "X"}, "zhCN"))

    def test_a_label_may_hold_a_spell_token_its_key_lacks_the_same_in_every_language(self):
        key = "Holy Shock (wowsims.com)"
        self.assertEqual(locales.code_problems(key, "{spell:1} (wowsims.com)", True), [])
        self.assertTrue(locales.code_problems(key, "{spell:1} (wowsims.com)"))
        same = {"deDE": {key: "{spell:1} (a)"}, "zhCN": {key: "{spell:1}（b）"}, "frFR": {}}
        self.assertEqual(locales.label_token_problems("A", [key], same), [])
        same["frFR"] = {key: "{spell:2} (c)"}
        self.assertTrue(locales.label_token_problems("A", [key], same))



class Codes(unittest.TestCase):
    def test_format_codes_colours_and_breaks_must_survive(self):
        self.assertEqual(locales.code_problems("%s is %d\n|cFFFFD100x|r", "%s 为 %d\n|cFFFFD100x|r"), [])
        self.assertTrue(locales.code_problems("%s is %d", "%s 为"))
        self.assertTrue(locales.code_problems("|cFFFFD100x|r", "x"))
        self.assertTrue(locales.code_problems("a\nb", "ab"))

    def test_spell_and_item_tokens_must_survive(self):
        self.assertEqual(locales.code_problems("Use {spell:53} and {item:5}", "{item:5} 和 {spell:53}"), [])
        self.assertTrue(locales.code_problems("Use {spell:53}", "Meucheln verwenden"))
        self.assertTrue(locales.code_problems("Use {spell:53}", "Use {spell:54}"))
        self.assertTrue(locales.code_problems("Use {spell:53} {spell:53}", "Use {spell:53}"))
        self.assertTrue(locales.code_problems("Use {item:53}", "Use {spell:53}"))
        self.assertEqual(locales.code_problems("Use {zone:Orgrimmar}", "{zone:Orgrimmar} nutzen"), [])  # any kind
        self.assertTrue(locales.code_problems("Use {zone:Orgrimmar}", "Use {zone:Ogrimmar}"))

    def test_a_marked_line_may_drop_its_tokens_only(self):
        import tempfile

        line = 'L["Use {spell:53}"] = "Usar ahora"'
        for suffix, waived in (("", False), (" -- tokens: label only", True)):
            with tempfile.TemporaryDirectory() as d:
                path = os.path.join(d, "esES.lua")
                with open(path, "w", encoding="utf-8") as f:
                    f.write(line + suffix + "\n")
                value = locales.read_translations(path)["Use {spell:53}"]
                self.assertEqual(isinstance(value, locales.Waived), waived)
                self.assertEqual(locales.code_problems("Use {spell:53}", value) == [], waived)
        # only the token check is waived: a dropped colour still fails
        self.assertTrue(locales.code_problems("|cFFFFD100x|r {spell:53}", locales.Waived("x")))

    def test_plural_codes_must_survive_in_each_language_s_own_words(self):
        # the client's |4singular:plural; (GlobalStrings SECONDS "|4Second:Seconds;", deDE "|4Sekunde:Sekunden;")
        self.assertEqual(locales.code_problems("%s |4second:seconds;", "%s |4Sekunde:Sekunden;"), [])
        self.assertEqual(locales.code_problems("%s |4second:seconds;", "%s|4秒:秒;"), [])
        self.assertTrue(locales.code_problems("%s |4second:seconds;", "%s Sekunden"))
        self.assertTrue(locales.code_problems("%s seconds", "%s |4Sekunde:Sekunden;"))
        self.assertTrue(locales.code_problems("%s |4second:seconds;", "%s |4Sekunden;"))  # no singular: malformed

    def test_reordered_arguments_count_as_the_same_codes(self):
        self.assertEqual(locales.code_problems("%s at %d", "%2$d 处的 %1$s"), [])

    def test_format_codes_keep_their_order(self):
        self.assertTrue(locales.code_problems("%s has %d", "%d 有 %s"))
        self.assertEqual(locales.code_problems("%s has %d", "%2$d 有 %1$s"), [])
        self.assertEqual(locales.code_problems("%s has %d", "%s 有 %d"), [])
        self.assertTrue(locales.code_problems("%s has %d", "%1$s 有 %1$d"))

    def test_edge_whitespace_must_match_the_key(self):
        self.assertEqual(locales.code_problems(" x ", " 好 "), [])
        self.assertTrue(locales.code_problems("x ", "好"))
        self.assertTrue(locales.code_problems("x", " 好"))
        self.assertTrue(locales.code_problems(" x", "好 "))


class German(unittest.TestCase):
    # A token gives the client's base-form name, so "der {spell:N}" reads "der Wilder Biss"; the client puts an inserted
    # name after a noun ("den Gegenstand %s"), a colon ("einen neuen Zauber erlernt: %s") or in a compound ("%s-Zauber").
    def test_a_token_after_an_article_or_a_declined_adjective_is_a_problem(self):
        for text in (
            "darunter wird der {spell:1} genutzt",
            "zum {spell:1}",
            "Die Combopunkte des letzten {spell:1}.",
            "und nutzt {spell:2} für einen weiteren {spell:1}.",
            "Zugewiesenes {spell:1}",
            "mit neuem {spell:1}",
            "danach {spell:2} aus der so gewonnenen {spell:1}.",
            "Kein neues {spell:1}, sobald",
            "Wechselt in die {spell:1}.",
            "statt neuem {spell:1}",
            "wegen neuem {spell:1}",
            "seit neuem {spell:1}",
            "bis neuem {spell:1}",
        ):
            self.assertTrue(locales.german_problems(text), text)

    def test_a_token_after_a_noun_a_verb_a_conjunction_or_a_relative_pronoun_is_fine(self):
        for text in (
            "Wenn du den Zauber {spell:1} wirkst",
            "Hält die Fähigkeit {spell:1} auf dem Ziel",
            "außer {spell:1} macht {spell:2} kostenlos",
            "wird weiter {spell:1} bevorzugt",
            "Hält {spell:1} auf dem Ziel",
            "Die Zeit, die {spell:1} braucht.",
            "Die Energie, unter der {spell:1} genutzt wird.",
            "Die Combopunkte und die {spell:1}-Dauer",
            "Zauber {spell:1}",
            "stattdessen {spell:1}",
            "{spell:1} halten",
            "Gelernt: {spell:1}",
        ):
            self.assertEqual(locales.german_problems(text), [], text)


class GermanAdjectiveNames(unittest.TestCase):
    # (SET-S F1) the client's name decides: "mit {spell:N}" reads "mit Entfesselter Zorn" when the name starts with a
    # declined adjective, so it needs a noun first ("mit dem Talent {spell:N}"); a name led by a noun reads fine.
    NAMES = {1: "Entfesselter Zorn", 2: "Schreddernde Angriffe", 3: "Zeichen der Wildnis", 4: "Meucheln"}

    def test_an_adjective_led_name_straight_after_a_preposition_is_a_problem(self):
        for text in (
            "mit {spell:1} gewechselt",
            "Mit {spell:1} wechselt Vergeltung beide",
            "Unter 2 Rängen von {spell:2} wird weiter",
            "nach {spell:1}",
            "in {spell:1}",
            "Auf {spell:2}",
            "an {spell:1}",
            "unter {spell:2}",
            "über {spell:1}",
            "während {spell:2}",
        ):
            self.assertTrue(locales.german_problems(text, self.NAMES), text)

    def test_a_noun_led_name_or_a_noun_before_it_is_fine(self):
        for text in (
            "mit dem Talent {spell:1} gewechselt",
            "Unter 2 Rängen des Talents {spell:2} wird weiter",
            "von {spell:3}",
            "mit {spell:4}",
            "mit {spell:99}",
        ):
            self.assertEqual(locales.german_problems(text, self.NAMES), [], text)

    def test_the_repository_names_come_from_the_fixture(self):
        names = locales.german_names()
        self.assertEqual(names[1310735], "Entfesselter Zorn")
        self.assertEqual(names[16966], "Schreddernde Angriffe")


class FrenchElision(unittest.TestCase):
    # (SET-S F2) a token's name may start with a vowel or a consonant: an elided article before it is wrong either way
    def test_an_elided_word_straight_before_a_token_is_a_problem(self):
        for text in ("Sous 2 rangs d’{spell:1}, x", "Sous 2 rangs d'{spell:1}", "l'{spell:1}", "qu'{spell:1} soit"):
            self.assertTrue(locales.french_problems(text), text)

    def test_a_full_word_before_a_token_is_fine(self):
        for text in ("Sous 2 rangs du talent {spell:1}", "de {spell:1}", "d'un {spell:1}", "{spell:1} d'abord"):
            self.assertEqual(locales.french_problems(text), [], text)


class Sinks(unittest.TestCase):
    def hits(self, src):
        return [why.split(": ")[0] for _, why in locales.violations(src, "t.lua")]

    def test_option_fields_with_a_literal(self):
        self.assertEqual(self.hits('x = { name = "Reset", desc = "A " .. "b", width = "full" }'), ["field name", "field desc"])
        self.assertEqual(
            self.hits('t = { text = "Pause", label = "Classic", tooltipTitle = "T", tooltipText = "U", confirmText = "Sure?" }'),
            ["field text", "field label", "field tooltipTitle", "field tooltipText", "field confirmText"],
        )

    def test_wrapped_built_or_assigned_values_are_fine(self):
        self.assertEqual(self.hits('x = { name = L["Reset"], desc = function() return "x" end, order = 1 }'), [])
        self.assertEqual(self.hits('local name = "Reset"\nself.name = "Reset"\nx = { key = "Reset" }'), [])

    def test_values_constructors(self):
        self.assertEqual(self.hits('v = { values = { a = "Alpha", ["b c"] = "Beta", "Gamma", d = L["Delta"] } }'),
                         ["values", "values", "values"])

    def test_call_sinks_and_format_strings(self):
        src = ('f:SetText( "Hi" ) t:AddLine( format( "%s left", x ) ) self:Print( ("Set %s."):format( v ) )\n'
               't:AddDoubleLine( L["a"], "Right" ) self:Notify( string.format( "No %d", n ) ) f:SetFormattedText( "%d s", n )')
        self.assertEqual(self.hits(src), [":SetText", ":AddLine", ":Print", ":AddDoubleLine", ":Notify", ":SetFormattedText"])
        self.assertEqual(self.hits('Hekili:Error( "Boom" ) Hekili:Debug( "x %s", y ) t:AddLine( L["Ok"] ) f:SetText( name )'), [])

    def test_no_letters_codes_only_and_verbatim(self):
        self.assertEqual(self.hits('t:AddLine( " " ) x = { name = "|cFFFFD100%s|r: %d" } y = { name = "|T136243:0|t" }'), [])
        self.assertEqual(self.hits('x = { name = "Hekili Forever" } -- l10n: verbatim'), [])
        # a token alone is the client's own name and icon, no text of ours; a token with words is text
        self.assertEqual(self.hits('x = { name = "{spell:99}", desc = "{item:5}" }'), [])
        self.assertEqual(self.hits('x = { name = "{zone:Orgrimmar}" }'), [])
        self.assertEqual(self.hits('x = { name = "Maintain {spell:99}" }'), ["field name"])
        self.assertEqual(self.hits('-- x = { name = "Commented" }\ns = [[ t:AddLine( "in a string" ) ]]'), [])

    def test_skipped_files(self):
        for rel in ["src/Hekili/Libs/AceGUI-3.0/x.lua", "src/Hekili/Locales/zhCN.lua", "src/Hekili_Druid/Locales/enUS.lua",
                    "src/Hekili/Options/DevTools.lua", "src/Hekili/Engine/Snapshot.lua",
                    "src/Hekili/Game/State/Snapshot.lua"]:
            self.assertTrue(locales.LINT_SKIP.search(rel), rel)
        self.assertFalse(locales.LINT_SKIP.search("src/Hekili/Options/Options.lua"))


class Quoting(unittest.TestCase):
    def test_quotes_as_stylua_does(self):
        self.assertEqual(locales.lua_quote("plain"), '"plain"')
        self.assertEqual(locales.lua_quote('say "hi"'), "'say \"hi\"'")
        self.assertEqual(locales.lua_quote("it's \"x\""), "'it\\'s \"x\"'")
        self.assertEqual(locales.lua_quote("a'b'c \"x\""), '"a\'b\'c \\"x\\""')
        self.assertEqual(locales.lua_quote("a\nb\\c"), '"a\\nb\\\\c"')

    def test_round_trip(self):
        for s in ["plain", 'say "hi"', "it's \"x\"", "a\nb\\c", "|cFFFFD100中文|r"]:
            self.assertEqual(locales.scan_literal(locales.lua_quote(s), 0)[0], s)


if __name__ == "__main__":
    unittest.main()
