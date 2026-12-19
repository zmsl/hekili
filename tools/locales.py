"""Keep Hekili's string tables and translation files in step with the code (docs/dev/architecture.md, "Localization").

Every piece of text a player sees is written L["English text"] in the addons' .lua files. Each addon is its own
AceLocale-3.0 app named after its folder: the core's `L` is ns.L (src/Hekili/Locales/Locales.lua), a pack's is
`local L = Hekili:GetLocale("Hekili_<Class>")`. The key is a string literal, or literals joined with `..`
(L["first part " .. "second part"]); never a variable, so this script can read every key. A pack's RegisterPack
(and RegisterPreset) names are its keys too: the options show a built-in priority through its label (Registry.PackLabel). For each addon
with text it writes src/<addon>/Locales/enUS.lua (the string table: every key, `L[key] = true`) and rewrites each
src/<addon>/Locales/<locale>.lua:

  - translated keys stay as they are:          L["Reset"] = "重置"
  - keys still to translate become comments:   -- L["Reset"] = ""
  - translations whose English no longer appears in the code (reworded or removed) move to a section at the end,
    so they can be reused or deleted.

Keys are grouped by the file that first uses them, so a translator can see where each one shows. Run from the
repository root after changing any text:

    python3 tools/locales.py            write every addon's Locales/enUS.lua and update its Locales/<locale>.lua
    python3 tools/locales.py --report   change nothing; per language, how many keys are untranslated (-v: per addon, --keys:
                                        each key); always exits 0, check-full prints it as information
    python3 tools/locales.py --check    change nothing; exit 1 if a file is out of date, a key is not a literal, a
                                        translation drops a format code (%s, %d...), a colour (|c...|r) or a line
                                        break, a pack's key is translated in a core language file, or a priority's translated
                                        label reads as another priority, or a player-visible literal is not
                                        wrapped (lint())

A pack language file with no translations yet starts from the core file of that language: every translation it holds
for one of the pack's keys (how the packs' strings moved out of the core's zhCN.lua); an existing one takes a line of
its own keys a translator left in the core's file.

tests/tools/test_locales.py runs the check in `make tools-test`.
"""

import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SRC = os.path.join(ROOT, "src")
CORE = "Hekili"
SKIP = ("Locales.lua", "enUS.lua")  # files in Locales/ that are not a translation
UNUSED_MARK = "-- No longer used"

NAMES = {
    "zhCN": "Simplified Chinese",
    "zhTW": "Traditional Chinese",
    "koKR": "Korean",
    "deDE": "German",
    "frFR": "French",
    "esES": "Spanish",
    "esMX": "Spanish (Mexico)",
    "ptBR": "Portuguese (Brazil)",
    "ruRU": "Russian",
    "itIT": "Italian",
}

HEADER = """\
-- Locales/{locale}.lua
-- {name} ({locales}) translation of Hekili Forever ({app}). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\\n) of the English text.

{open}
if not L then
    return
end
"""

# One file serves several clients: Spanish is written once, in neutral Latin-America-friendly wording, for Spain and Mexico.
ALIASES = {"esES": ("esMX",)}

# A label of at most this many characters whose translation is longer than LENGTH_RATIO times it is flagged (German and
# French run long; the headless tests cannot measure pixels, so an in-game pass checks the widest panels).
SHORT_LABEL = 24
LENGTH_RATIO = 1.5
BEHIND = 0.05  # the report marks a language with more than this share of keys untranslated

ENUS_HEADER = """\
-- Locales/enUS.lua
-- The English string table of {app} (AceLocale-3.0, silent): every L[...] key its code uses, each its own text.
-- Written by tools/locales.py: do not edit. It loads first, so its NewLocale is the app's first (the one whose
-- `silent` counts): a key no table holds answers itself.

local L = LibStub("AceLocale-3.0"):NewLocale("{app}", "enUS", true, true)
"""

# ---------------------------------------------------------------------------------------------------------------------
# Lua strings


def lua_unescape(body):
    """The value of a quoted Lua 5.1 string literal's body (between the quotes)."""
    out, i = [], 0
    simple = {"n": "\n", "t": "\t", "r": "\r", "a": "\a", "b": "\b", "f": "\f", "v": "\v", "\\": "\\", '"': '"', "'": "'"}
    while i < len(body):
        c = body[i]
        if c != "\\":
            out.append(c)
            i += 1
            continue
        nxt = body[i + 1]
        if nxt in simple:
            out.append(simple[nxt])
            i += 2
        elif nxt == "\n":
            out.append("\n")
            i += 2
        elif nxt.isdigit():
            m = re.match(r"\d{1,3}", body[i + 1 :])
            out.append(chr(int(m.group(0))))
            i += 1 + len(m.group(0))
        else:
            raise ValueError("unknown escape \\" + nxt)
    return "".join(out)


def lua_quote(s):
    """A Lua literal for `s`, quoted as StyLua writes it (quote_style = AutoPreferDouble)."""
    body = s.replace("\\", "\\\\").replace("\n", "\\n").replace("\t", "\\t").replace("\r", "\\r")
    if s.count('"') > s.count("'"):
        return "'" + body.replace("'", "\\'") + "'"
    return '"' + body.replace('"', '\\"') + '"'


def scan_literal(src, i):
    """(value, end) of the string literal starting at src[i], or None if none starts there."""
    c = src[i] if i < len(src) else ""
    if c in "\"'":
        j = i + 1
        while src[j] != c:
            if src[j] == "\n":
                raise ValueError("unfinished string")
            j += 2 if src[j] == "\\" else 1
        return lua_unescape(src[i + 1 : j]), j + 1
    m = re.match(r"\[(=*)\[", src[i:])
    if m:
        close = "]" + m.group(1) + "]"
        start = i + len(m.group(0))
        end = src.index(close, start)
        body = src[start:end]
        if body.startswith("\r\n"):
            body = body[2:]
        elif body.startswith("\n"):
            body = body[1:]
        return body, end + len(close)
    return None


def skip_space(src, i):
    """Past whitespace and comments."""
    while i < len(src):
        if src[i].isspace():
            i += 1
        elif src.startswith("--", i):
            m = re.match(r"--\[(=*)\[", src[i:])
            if m:
                i = src.index("]" + m.group(1) + "]", i) + len(m.group(1)) + 2
            else:
                j = src.find("\n", i)
                i = len(src) if j < 0 else j
        else:
            break
    return i


def keys_in(src, path):
    """[(key, line)] of every L[...] in a Lua source, and [(line, problem)] for each L[...] that is not literal."""
    keys, problems = [], []
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        if src.startswith("--", i):
            i = skip_space(src, i)
            continue
        if c in "\"'" or (c == "[" and re.match(r"\[=*\[", src[i:])):
            i = scan_literal(src, i)[1]
            continue
        if c == "L" and (i == 0 or not re.match(r"[\w.:]", src[i - 1])) and not re.match(r"\w", src[i + 1 : i + 2]):
            j = skip_space(src, i + 1)
            if j < n and src[j] == "[" and not re.match(r"\[=*\[", src[j:]):
                line = src.count("\n", 0, i) + 1
                k = skip_space(src, j + 1)
                parts = []
                lit = scan_literal(src, k)
                while lit:
                    parts.append(lit[0])
                    k = skip_space(src, lit[1])
                    if src.startswith("..", k):
                        k = skip_space(src, k + 2)
                        lit = scan_literal(src, k)
                        if not lit:
                            break
                    else:
                        lit = None
                if parts and src[k] == "]":
                    keys.append(("".join(parts), line))
                    i = k + 1
                    continue
                problems.append((line, "L[...] key is not a string literal"))
                i = j + 1
                continue
        i += 1
    return keys, problems


def pack_names_in(src):
    """[(name, line)] of every RegisterPack( "<name>", ... ) and RegisterPreset( "<name>", ... ) first argument: a
    built-in priority's or preset's label key."""
    out = []
    for m in re.finditer(r"[:.]Register(?:Pack|Preset)\s*\(", src):
        k = skip_space(src, m.end())
        lit = scan_literal(src, k)
        if lit:
            out.append((lit[0], src.count("\n", 0, k) + 1))
    return out


# ---------------------------------------------------------------------------------------------------------------------
# The addons


def toc_files(toc):
    """The .lua files a TOC loads, in order, repository-relative (XML includes and Libs skipped)."""
    base = os.path.dirname(toc)
    out = []
    with open(toc, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            path = os.path.normpath(os.path.join(base, line.replace("\\", os.sep)))
            rel = os.path.relpath(path, ROOT).replace(os.sep, "/")
            if rel.endswith(".lua") and "/Libs/" not in rel and "/Locales/" not in rel:
                out.append(rel)
    return out


def addon_tocs():
    """Hekili first, then Hekili_Shared, then the class packs alphabetically."""
    tocs = []
    for name in sorted(os.listdir(SRC)):
        toc = os.path.join(SRC, name, name + ".toc")
        if os.path.isfile(toc):
            tocs.append(toc)
    order = {"Hekili": 0, "Hekili_Shared": 1}
    return sorted(tocs, key=lambda t: (order.get(os.path.basename(os.path.dirname(t)), 2), t))


def addons():
    """[(addon name, its TOC)]: Hekili first, then Hekili_Shared, then the class packs alphabetically."""
    return [(os.path.basename(os.path.dirname(t)), t) for t in addon_tocs()]


# A file takes part once it names its addon's table: `local L = ns.L` (core) or
# `local L = Hekili:GetLocale("Hekili_<Class>")` (a pack).
USES_L = re.compile(r"""^local L = (?:ns\.L\b|Hekili:GetLocale\(\s*"\w+"\s*\))""", re.M)


def collect(toc):
    """({file: [keys first used there]} in load order, [problems], [pack names]) of one addon."""
    seen, grouped, problems, packs = set(), {}, [], []
    core = os.path.basename(os.path.dirname(toc)) == CORE
    for rel in toc_files(toc):
        with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
            src = f.read()
        found = []
        if USES_L.search(src):
            keys, bad = keys_in(src, rel)
            problems += ["%s:%d: %s" % (rel, line, why) for line, why in bad]
            found = [k for k, _ in keys]
        if not core:
            names = [k for k, _ in pack_names_in(src)]
            packs += names
            found += names
        for key in found:
            if key not in seen:
                seen.add(key)
                grouped.setdefault(rel, []).append(key)
    return grouped, problems, packs


# ---------------------------------------------------------------------------------------------------------------------
# Language files

TRANSLATED = re.compile(r"""^L\[(".*"|'.*')\]\s*=\s*(".*"|'.*')\s*(-- tokens: label only)?\s*$""")
WAIVER = "-- tokens: label only"


class Waived(str):
    """A translation whose line ends with WAIVER: it may drop the English's {kind:arg} tokens (the tooltip names them);
    every other check still runs."""


def read_translations(path):
    """{key: translation} of a language file's uncommented L[...] lines."""
    out = {}
    if not os.path.exists(path):
        return out
    with open(path, encoding="utf-8") as f:
        for line in f:
            m = TRANSLATED.match(line.rstrip("\n"))
            if m:
                key = scan_literal(m.group(1), 0)[0]
                value = scan_literal(m.group(2), 0)[0]
                out[key] = Waived(value) if m.group(3) else value
    return out


def waiver(value):
    return " " + WAIVER if isinstance(value, Waived) else ""


def render_enus(app, grouped):
    lines = [ENUS_HEADER.format(app=app).rstrip("\n")]
    for rel, keys in grouped.items():
        lines.append("")
        lines.append("-- " + rel[len("src/") :])
        for key in keys:
            lines.append("L[%s] = true" % lua_quote(key))
    return "\n".join(lines) + "\n"


def client_locales(locale):
    """The client locales one language file serves: itself, then its aliases."""
    return [locale, *ALIASES.get(locale, ())]


def render(app, locale, grouped, translations):
    own = client_locales(locale)
    if len(own) == 1:
        opening = 'local L = LibStub("AceLocale-3.0"):NewLocale("%s", "%s")' % (app, locale)
    else:  # the client's own NewLocale answers a table, the others nil
        opening = 'local Locale = LibStub("AceLocale-3.0")\nlocal L = ' + " or ".join(
            'Locale:NewLocale("%s", "%s")' % (app, loc) for loc in own
        )
    header = HEADER.format(app=app, locale=locale, locales=", ".join(own), name=NAMES.get(locale, locale), open=opening)
    lines = [header.rstrip("\n")]
    used = set()
    for rel, keys in grouped.items():
        lines.append("")
        lines.append("-- " + rel[len("src/") :])
        for key in keys:
            used.add(key)
            if key in translations:
                lines.append("L[%s] = %s%s" % (lua_quote(key), lua_quote(translations[key]), waiver(translations[key])))
            else:
                lines.append('-- L[%s] = ""' % lua_quote(key))
    unused = [k for k in translations if k not in used]
    if unused:
        lines.append("")
        lines.append(UNUSED_MARK + " (the English changed or went away): reuse or delete")
        for key in unused:
            lines.append("L[%s] = %s%s" % (lua_quote(key), lua_quote(translations[key]), waiver(translations[key])))
    return "\n".join(lines) + "\n"


# Codes a translation keeps from its English: format specifiers, colours, textures, atlases, line breaks, the kit's
# {kind:argument} tokens, every registered kind ({spell:id}, {item:id}, ...: the client's own name and icon; a translation
# never types the name instead).
CODES = [
    ("format code", re.compile(r"%(?:\d+\$)?[-+ #0]*\d*(?:\.\d+)?[sdifgxXcq%]")),
    ("colour", re.compile(r"\|c[0-9A-Fa-f]{8}|\|r")),
    ("texture", re.compile(r"\|T[^|]*\|t|\|A[^|]*\|a")),
    ("line break", re.compile(r"\n")),
    ("string token", re.compile(r"\{[A-Za-z]+:[^}]*\}")),
    # the client's plural code |4singular:plural; (GlobalStrings SECONDS): kept, in the language's own words
    ("plural code", re.compile(r"\|4[^:;|]+:[^;|]+;")),
]


def length_warning(key, value):
    """A warning when a short label's translation is much longer than its English (not a failure: German runs long)."""
    if len(key) <= SHORT_LABEL and len(value) > LENGTH_RATIO * len(key):
        return "%r is %d characters, %r is %d: check it fits" % (key, len(key), value, len(value))
    return None


def code_problems(key, value, pack=False):
    """What a translation drops or changes of its English's codes. A built-in priority's label (`pack`) may hold
    {spell:id} tokens its key does not (the client's name of the spell the label names): those are checked for parity
    across the languages instead (label_token_problems)."""
    out = []
    for what, rx in CODES:
        if (pack or isinstance(value, Waived)) and what == "string token":
            continue
        want = [re.sub(r"%\d+\$", "%", m) for m in rx.findall(key)]
        got = [re.sub(r"%\d+\$", "%", m) for m in rx.findall(value)]
        if what == "format code":
            # Without positional %n$ codes the arguments bind in order, so a reorder is a bug; with them it is legal.
            pos = [int(n) for n in re.findall(r"%(\d+)\$", value)]
            if pos:
                want, got = sorted(want), sorted(got)
                if sorted(pos) != list(range(1, len(pos) + 1)):
                    got = got + ["(positions %s are not 1..%d once each)" % (pos, len(pos))]
        elif what == "plural code":
            # the count only: each language writes its own forms; a |4 not followed by singular:plural; is malformed
            want, got = len(want), len(got) if len(got) == value.count("|4") else "a malformed one"
        else:
            want, got = sorted(want), sorted(got)
        if want != got:
            out.append("%s %s: %r has %s, translation has %s" % (what, "differs", key[:60], want, got))
    # Edge spaces glue the string to its neighbours in concatenations, so they must survive translation.
    for what, rx in (("leading space", r"^ *"), ("trailing space", r" *$")):
        want, got = re.search(rx, key).group(), re.search(rx, value).group()
        if want != got:
            out.append("%s differs: %r has %d, translation has %d" % (what, key[:60], len(want), len(got)))
    return out


# German (owner 11-30, memory follow-client-language-patterns): a token gives the client's base-form name, so a token
# after an article or a declined adjective reads "der Wilder Biss". The client puts an inserted name after a noun
# ("Wenn Ihr den Gegenstand %s plündert", LOOT_NO_DROP), after a colon ("Ihr habt einen neuen Zauber erlernt: %s.",
# ERR_LEARN_SPELL_S), as a clause's subject ("solange '%s' abklingt") or in a compound ("wenn von %s-Zauber getroffen").
# Textual, not a parser: an article after a comma (and a preposition) is a relative pronoun ("Die Zeit, die {spell:N}
# braucht": the name is the subject) and passes. shortcut: an adjective-led name ("Wilder Biss") after a verb also
# needs a declined ending and is not seen (after a preposition: GERMAN_PREPOSITION, below); add a rule if review finds such lines.
GERMAN_TOKEN = re.compile(r"\{[A-Za-z]+:[^}]*\}(?!-)")
GERMAN_ARTICLE = re.compile(
    r"(?:^|(?<=[\s(„\"']))((?:[Dd](?:er|ie|as|en|em|es)|[KkMmDdSs]?[Ee]in(?:e|en|em|er|es)?|"
    r"[Ii]hr(?:e|en|em|er|es)?|[Uu]nser(?:e|en|em|er|es)?|[Ee]u(?:er|re|ren|rem|rer|res)|"
    r"[Jj]ed(?:e|en|em|er|es)|[Dd]ies(?:e|en|em|er|es)|[Jj]en(?:e|en|em|er|es)|"
    r"[Zz]um|[Zz]ur|[Ii]m|[Vv]om|[Bb]eim|[Aa]m|[Ii]ns|[Aa]ns)(?:\s+[a-zäöüß]+){0,2})\s+$"
)
# A declined adjective with no article: lowercase mid-sentence, or capitalised at the start ("Zugewiesenes {spell:N}").
# Its own list, not GERMAN_PREPOSITION's: "unter"/"in"/"an"/"auf" would catch "Die Energie, unter der {spell:N}"
# (a relative pronoun).
GERMAN_ADJECTIVE_PREPOSITIONS = "mit|ohne|für|aus|von|vor|nach|bei|zu|gegen|durch|um|statt|wegen|seit|bis"
GERMAN_ADJECTIVE = re.compile(
    r"(?:^|[.:;!?]\s+|\b(?:" + GERMAN_ADJECTIVE_PREPOSITIONS + r")\s+)([A-ZÄÖÜ]?[a-zäöüß]+(?:e|en|em|er|es))\s+$"
)
GERMAN_NOT_ADJECTIVE = {
    "aber", "oder", "außer", "weiter", "wieder", "über", "unter", "hinter", "immer", "ohne", "gegen", "wegen", "neben",
    "zwischen", "stattdessen", "außerdem", "trotzdem", "nachdem", "indem", "später", "solange", "lange", "gerade",
    "denen", "deren", "dessen", "Zauber",
}  # fmt: skip


# The client's German spell names (the Forever client's, tests/Forever/fixtures/spell_client_names.lua): an
# adjective-led name ("Entfesselter Zorn") straight after a preposition needs a noun first ("mit dem Talent {spell:N}").
GERMAN_PREPOSITION = re.compile(
    r"\b(?:mit|ohne|für|aus|von|vor|nach|bei|zu|gegen|durch|um|in|an|auf|unter|über|während)\s+$", re.IGNORECASE
)
GERMAN_NAME_FIXTURE = os.path.join(ROOT, "tests", "Forever", "fixtures", "spell_client_names.lua")
GERMAN_NOT_LEAD = {"der", "die", "das", "des", "dem", "den", "von", "vom", "zu", "zur", "im", "am", "und"}
_german_names = None


def german_names():
    """{spell id: the client's deDE name} from the fixture (empty without it)."""
    global _german_names
    if _german_names is None:
        _german_names = {}
        if os.path.exists(GERMAN_NAME_FIXTURE):
            with open(GERMAN_NAME_FIXTURE, encoding="utf-8") as f:
                for m in re.finditer(r"\[(\d+)\] = \{[^}]*?deDE = \"([^\"]*)\"", f.read()):
                    _german_names[int(m.group(1))] = m.group(2)
    return _german_names


def adjective_led(name):
    """A name of two or more words whose first word ends like a declined adjective and whose second is no article or
    preposition ("Entfesselter Zorn", not "Zeichen der Wildnis"). shortcut: a noun that ends in e/er/en and is followed
    by another noun is read as an adjective; the fixture's names show none."""
    words = name.split()
    return len(words) > 1 and re.search(r"(?:e|en|em|er|es)$", words[0]) is not None and words[1].lower() not in GERMAN_NOT_LEAD


def german_problems(value, names=None):
    """A token right after a German article or declined adjective (the name would need a declined ending), or right
    after a preposition when the client's name (`names`, by spell id) starts with a declined adjective."""
    names = german_names() if names is None else names
    out = []
    for t in GERMAN_TOKEN.finditer(value):
        before = value[: t.start()]
        m = GERMAN_ARTICLE.search(before)
        if m and not re.search(r",\s+(?:[a-zäöüß]+\s+)?$", before[: m.start(1)]):
            out.append("%r before %s" % (m.group(1), t.group()))
            continue
        m = GERMAN_ADJECTIVE.search(before)
        if m and m.group(1) not in GERMAN_NOT_ADJECTIVE:
            out.append("%r before %s" % (m.group(1), t.group()))
            continue
        spell = re.match(r"\{spell:(\d+)\}", t.group())
        name = names.get(int(spell.group(1))) if spell else None
        m = GERMAN_PREPOSITION.search(before)
        if m and name and adjective_led(name):
            out.append("%r before %s (%s)" % (m.group().strip(), t.group(), name))
    return out


# French (SET-S F2): a token's name starts with a vowel or a consonant, so an elided word straight before it ("d'{spell:N}")
# is wrong for some names; use the full word ("du talent {spell:N}").
FRENCH_ELISION = re.compile(r"\b(?:[dljnsmtc]|qu|jusqu|lorsqu|puisqu)['\u2019]$", re.IGNORECASE)


def french_problems(value):
    """An elided word (d', l', qu'...) straight before a token."""
    return [
        "%r before %s" % (value[max(0, t.start() - 8) : t.start()].split()[-1], t.group())
        for t in re.finditer(r"\{[A-Za-z]+:[^}]*\}", value)
        if FRENCH_ELISION.search(value[: t.start()])
    ]


# ---------------------------------------------------------------------------------------------------------------------
# The lint: a player-visible literal not inside L[...] (docs/dev/architecture.md, "Localization"; spec §7). Token-level,
# not a parser. Shortcut: a literal returned from a function in a sink (`name = function() return "x" end`) is not
# seen; add a rule only if such lines recur (review catches them).

SINK_FIELDS = {"name", "desc", "text", "label", "tooltipTitle", "tooltipText", "confirmText"}
SINK_CALLS = {"SetText": 1, "SetFormattedText": 1, "AddLine": 1, "Notify": 1, "Print": 1, "AddDoubleLine": 2}
LINT_SKIP = re.compile(
    r"/Libs/|/Locales/|^src/Hekili/Options/DevTools\.lua$|^src/Hekili/UI/Kit/Gallery\.lua$|"
    r"^src/Hekili/Engine/Snapshot\.lua$|^src/Hekili/Game/State/Snapshot\.lua$"
)
VERBATIM = "-- l10n: verbatim"
NOT_TEXT = re.compile(
    r"\|c[0-9A-Fa-f]{8}|\|r|\|T[^|]*\|t|\|A[^|]*\|a|%(?:\d+\$)?[-+ #0]*\d*(?:\.\d+)?[sdifgxXcq%]|\{[A-Za-z]+:[^}]*\}"
)


def lua_files():
    """Every .lua file under src/, as repo-relative paths with forward slashes."""
    out = []
    for dirpath, _, files in os.walk(SRC):
        out += [os.path.relpath(os.path.join(dirpath, f), ROOT).replace(os.sep, "/") for f in files if f.endswith(".lua")]
    return sorted(out)


def tokens(src):
    """[(kind, value, line)] of a Lua source: 'str' (decoded), 'name', 'op'; comments and numbers dropped."""
    out, i, n, line, at = [], 0, len(src), 1, 0
    while i < n:
        j = skip_space(src, i)
        if j != i:
            i = j
            continue
        c = src[i]
        line, at = line + src.count("\n", at, i), i
        lit = scan_literal(src, i) if (c in "\"'" or re.match(r"\[=*\[", src[i : i + 64])) else None
        if lit:
            out.append(("str", lit[0], line))
            i = lit[1]
            continue
        m = re.match(r"[A-Za-z_]\w*|\d[\w.]*|\.\.\.?|[=~<>]=|::|.", src[i:])
        tok = m.group(0)
        if tok[0].isdigit():
            pass
        elif tok[0].isalpha() or tok[0] == "_":
            out.append(("name", tok, line))
        else:
            out.append(("op", tok, line))
        i += len(tok)
    return out


def is_text(s):
    return re.search(r"[A-Za-z]", NOT_TEXT.sub("", s)) is not None


def literal_at(toks, k):
    """(text, line, next index) of the literal or `..` chain of literals at toks[k], else None. Also takes a
    format string: format("...", ...), string.format("...", ...), ("..."):format(...)."""
    t = toks[k] if k < len(toks) else None
    if not t:
        return None
    if t[0] == "str":
        parts, line, k = [t[1]], t[2], k + 1
        while k + 1 < len(toks) and toks[k][1] == ".." and toks[k + 1][0] == "str":
            parts.append(toks[k + 1][1])
            k += 2
        return "".join(parts), line, k
    if t == ("name", "string", t[2]) and k + 2 < len(toks) and toks[k + 1][1] == "." and toks[k + 2][1] == "format":
        k += 2
        t = toks[k]
    if t[1] == "format" and k + 2 < len(toks) and toks[k + 1][1] == "(" and toks[k + 2][0] == "str":
        return toks[k + 2][1], toks[k + 2][2], k + 3
    if (
        t[1] == "("
        and k + 4 < len(toks)
        and toks[k + 1][0] == "str"
        and toks[k + 2][1] == ")"
        and toks[k + 3][1] == ":"
        and toks[k + 4][1] == "format"
    ):
        return toks[k + 1][1], toks[k + 1][2], k + 5
    return None


def args_start(toks, k):
    """Indexes of the first tokens of the arguments of the call whose '(' is toks[k]."""
    starts, depth, j = [k + 1], 0, k + 1
    while j < len(toks):
        v = toks[j][1] if toks[j][0] == "op" else None
        if v in ("(", "{", "["):
            depth += 1
        elif v in (")", "}", "]"):
            if depth == 0:
                break
            depth -= 1
        elif v == "," and depth == 0:
            starts.append(j + 1)
        j += 1
    return starts


def violations(src, rel):
    """[(line, why)] of unwrapped player-visible literals in sinks (spec §7)."""
    toks, out = tokens(src), []
    lines = src.split("\n")

    def flag(hit, why):
        if hit and is_text(hit[0]) and not lines[hit[1] - 1].rstrip().endswith(VERBATIM):
            out.append((hit[1], "%s: %r is not wrapped in L[...]" % (why, hit[0][:60])))

    for k, t in enumerate(toks):
        prev = toks[k - 1][1] if k else ""
        if t[0] == "name" and t[1] in SINK_FIELDS and prev in ("{", ",", ";") and k + 1 < len(toks) and toks[k + 1][1] == "=":
            flag(literal_at(toks, k + 2), "field " + t[1])
        elif (
            t[0] == "name"
            and t[1] == "values"
            and prev in ("{", ",", ";")
            and k + 2 < len(toks)
            and toks[k + 1][1] == "="
            and toks[k + 2][1] == "{"
        ):
            for s in args_start(toks, k + 2):
                j = s + 2 if s + 1 < len(toks) and toks[s][0] == "name" and toks[s + 1][1] == "=" else s
                if j < len(toks) and toks[j][1] == "[":  # ["key"] = value
                    while j < len(toks) and toks[j][1] != "=":
                        j += 1
                    j += 1
                flag(literal_at(toks, j), "values")
        elif t[0] == "name" and t[1] in SINK_CALLS and prev == ":" and k + 1 < len(toks) and toks[k + 1][1] == "(":
            for s in args_start(toks, k + 1)[: SINK_CALLS[t[1]]]:
                flag(literal_at(toks, s), ":" + t[1])
    return out


def lint():
    """Every unwrapped player-visible literal of every addon file (spec §7), as "file:line: why"."""
    problems = []
    for rel in lua_files():
        if LINT_SKIP.search(rel):
            continue
        with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
            src = f.read()
        problems += ["%s:%d: %s" % (rel, line, why) for line, why in violations(src, rel)]
    if problems:
        problems.append("wrap each in L[...], or end its line with %s when it is on the never-localized list" % VERBATIM)
    return problems


def locales_dir(name):
    return os.path.join(SRC, name, "Locales")


def languages(name):
    """The addon's translation languages: its Locales/<locale>.lua files, enUS and Locales.lua aside."""
    d = locales_dir(name)
    if not os.path.isdir(d):
        return []
    return sorted(f[:-4] for f in os.listdir(d) if re.match(r"^[a-z]{2}[A-Z]{2}\.lua$", f) and f not in SKIP)


def sync(path, text, check, stale):
    """Writes `text` to `path` unless --check; a difference is stale."""
    current = None
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            current = f.read()
    if current != text:
        if check:
            stale.append(os.path.relpath(path, ROOT).replace(os.sep, "/"))
        else:
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, "w", encoding="utf-8", newline="\n") as f:
                f.write(text)


def adopt(keys, own, core, pack_only):
    """A pack language file's translations: its own, plus the core file's for its keys when the file is new (every
    one the core translates) or the key is the pack's alone (a line a translator put in the core's file)."""
    new = not own
    out = dict(own)
    for k in keys:
        if k not in out and k in core and (new or k in pack_only):
            out[k] = core[k]
    return out


def label_token_problems(name, packs, by_locale):
    """A priority label's tokens must be the same in every language that translates it (by_locale: locale -> {key: value})."""
    out = []
    for pack in packs:
        seen = {}
        for locale, tr in sorted(by_locale.items()):
            if pack in tr:
                seen.setdefault(tuple(sorted(re.findall(r"\{[A-Za-z]+:[^}]*\}", tr[pack]))), []).append(locale)
        if len(seen) > 1:
            out.append("%s/Locales: the label %r holds different tokens by language: %s" % (name, pack, sorted(seen.items())))
    return out


def label_problems(name, packs, translations, locale):
    """A translated priority label that reads as another priority of the addon (its key or its label)."""
    out = []
    for pack in packs:
        label = translations.get(pack, pack)
        for other in packs:
            if other != pack and label in (other, translations.get(other, other)):
                out.append(
                    "%s/Locales/%s.lua: %r is labelled %r, which reads as %r: reword it" % (name, locale, pack, label, other)
                )
    return out


def coverage():
    """{locale: {addon: (translated, total, [missing keys])}} of every language file on disk."""
    out = {}
    for name, toc in addons():
        grouped = collect(toc)[0]
        keys = [k for ks in grouped.values() for k in ks]
        for locale in languages(name) if grouped else []:
            tr = read_translations(os.path.join(locales_dir(name), locale + ".lua"))
            missing = [k for k in keys if k not in tr]
            out.setdefault(locale, {})[name] = (len(keys) - len(missing), len(keys), missing)
    return out


def report(detail, listing):
    """Prints each language's untranslated keys per addon (information: the exit code stays 0)."""
    for locale, per in sorted(coverage().items()):
        done = sum(d for d, _, _ in per.values())
        total = sum(t for _, t, _ in per.values())
        share = (total - done) / total if total else 0
        flag = "  BEHIND: more than %d%% untranslated" % round(BEHIND * 100) if share > BEHIND else ""
        print("%s: %d of %d translated, %d missing%s" % ("/".join(client_locales(locale)), done, total, total - done, flag))
        for name, (d, t, missing) in per.items():
            if (detail or listing) and missing:
                print("    %s: %d of %d translated" % (name, d, t))
            if listing:
                for k in missing:
                    print("        " + lua_quote(k))
    return 0


def main(argv):
    if "--report" in argv:
        return report("-v" in argv, "--keys" in argv)
    check = "--check" in argv
    problems, stale, found = [], [], {}
    for name, toc in addons():
        found[name] = collect(toc)
        problems += found[name][1]
    core_keys = {k for keys in found[CORE][0].values() for k in keys}
    pack_only = {k for n, f in found.items() if n != CORE for keys in f[0].values() for k in keys} - core_keys
    # read before any file is rewritten: the packs adopt from them, and the core drops what a pack now holds
    core_tr = {loc: read_translations(os.path.join(locales_dir(CORE), loc + ".lua")) for loc in languages(CORE)}
    core_langs = languages(CORE)
    warnings = []
    held = {}  # [locale] = the keys some pack's file of that language holds
    for name, (grouped, _, packs) in sorted(found.items(), key=lambda f: f[0] == CORE):  # the packs first, then the core
        if not grouped:
            continue  # an addon with no text has no Locales/
        keys = [k for ks in grouped.values() for k in ks]
        sync(os.path.join(locales_dir(name), "enUS.lua"), render_enus(name, grouped), check, stale)
        by_locale = {}
        for locale in sorted(set(languages(name)) | set(core_langs)):
            path = os.path.join(locales_dir(name), locale + ".lua")
            translations = read_translations(path)
            # a pack without the core's language gets its file here (and shows as stale under --check)
            if name == CORE:
                for k in sorted(k for k in translations if k in pack_only):
                    if check:
                        problems.append(
                            "Hekili/Locales/%s.lua: %r is a pack's key: run python3 tools/locales.py to move it" % (locale, k)
                        )
                    if k in held.get(locale, ()):
                        del translations[k]  # the pack's file holds it now
            else:
                translations = adopt(keys, translations, core_tr.get(locale, {}), pack_only)
                held.setdefault(locale, set()).update(translations)
            for key, value in translations.items():
                problems += ["%s/Locales/%s.lua: %s" % (name, locale, p) for p in code_problems(key, value, key in packs)]
                if locale == "deDE":
                    problems += [
                        "%s/Locales/deDE.lua: %s in %r: the name would need a declined ending; put it after a noun "
                        '("die Fähigkeit {spell:N}"), a colon or in a list' % (name, p, value[:60])
                        for p in german_problems(value)
                    ]
                if locale == "frFR":
                    problems += [
                        "%s/Locales/frFR.lua: %s in %r: the name may start with a vowel or a consonant; use the full word "
                        '("du talent {spell:N}")' % (name, p, value[:60])
                        for p in french_problems(value)
                    ]
                w = length_warning(key, value)
                if w:
                    warnings.append("warning: %s/Locales/%s.lua: %s" % (name, locale, w))
            problems += label_problems(name, packs, translations, locale)
            by_locale[locale] = translations
            sync(path, render(name, locale, grouped, translations), check, stale)
            done = sum(1 for k in keys if k in translations)
            print("%s %s: %d of %d translated" % (name, locale, done, len(keys)))
        problems += label_token_problems(name, packs, by_locale)
    problems += lint()
    for w in warnings:
        print(w)
    for p in problems:
        print(p)
    for rel in stale:
        print("%s is out of date: run python3 tools/locales.py and commit the result" % rel)
    return 1 if problems or stale else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
