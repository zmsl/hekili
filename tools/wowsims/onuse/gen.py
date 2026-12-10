#!/usr/bin/env python3
"""Writes the generated ON_USE block of src/Hekili_Shared/Shared/Items.lua from tools/wowsims/onuse/onuse.tsv.

The TSV is the on-use item export (main.go, `make wowsims-onuse`): every on-use item the wowsims pin registers as a major
cooldown, with the kind wowsims gave it at run time. Each row becomes { item, key, use spell, cooldown, category, category
cooldown, buff duration, defensive }:
- key: the item's name as Hekili's formatKey makes it (lower case, [a-z0-9_] only, spaces to _); a name a lower item ID
  already took gets _<item ID> (the faction twins).
- use spell: the export's; an item whose use spell a lower item ID already has gets none (nil), so the cast row
  resolves to one ability only (the twins are one per faction, never worn together).
- buff duration: only for BUFFED items (a line or the item's own usable reads the buff); every registered aura is
  tracked by the belief, so the rest register none.
- defensive: true for the export's defensive kind (wowsims's Survival type without DPS or Mana).
An ELSEWHERE item (registered by another Hekili_Shared file) gets no row.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
TSV = ROOT / "tools/wowsims/onuse/onuse.tsv"
OUT = ROOT / "src/Hekili_Shared/Shared/Items.lua"
BEGIN = "-- GENERATED BEGIN on-use"
END = "-- GENERATED END on-use"

# Headmaster's Charge: its buff (900 s) outlasts its cooldown, and its usable reads it (L2159).
BUFFED = {13937}
# Items another Hekili_Shared file registers with a fuller model: no row here, so that one stands.
ELSEWHERE = {14152}  # Robe of the Archmage: Consumables.lua (its mana gain and no-waste gate)


def parse(text):
    """[dict] for the TSV's rows (the # header skipped)."""
    out = []
    for line in text.splitlines():
        if not line or line.startswith("#"):
            continue
        f = line.split("\t")
        out.append({"item": int(f[0]), "slot": f[1], "spell": int(f[2]), "cd": f[3], "category": f[4], "lock": f[5],
                    "buff": f[6], "kind": f[7], "name": f[10]})
    return out


def key_of(name):
    s = re.sub(r"\|c........|\|r", "", name).lower()
    s = re.sub(r"[^a-z0-9_ ]", "", s)
    return re.sub(r"\s+", "_", s)


def rows(parsed):
    """(item, key, spell or None, cd, category or None, lock or None, buff or None, defensive, slot, name) by item ID."""
    keys, spells, out = set(), set(), []
    for r in sorted(parsed, key=lambda r: r["item"]):
        if r["item"] in ELSEWHERE:
            continue
        key = key_of(r["name"])
        if key in keys:
            key = "%s_%d" % (key, r["item"])
        keys.add(key)
        spell = None if r["spell"] in spells else r["spell"]
        spells.add(r["spell"])
        num = lambda v: None if v == "-" else v
        out.append((r["item"], key, spell, r["cd"], num(r["category"]), num(r["lock"]),
                    num(r["buff"]) if r["item"] in BUFFED else None, r["kind"] == "defensive", r["slot"], r["name"]))
    return out


def render(rs):
    lines = [BEGIN + ": tools/wowsims/onuse/gen.py (`make wowsims-onuse`) from onuse.tsv; do not edit.",
             "local ON_USE = {"]
    for r in rs:
        fields = [str(r[0]), '"%s"' % r[1]] + ["nil" if v is None else str(v) for v in r[2:7]]
        fields.append("true" if r[7] else "nil")
        while fields[-1] == "nil":
            fields.pop()
        lines.append("    { %s }, -- %s (%s)" % (", ".join(fields), r[9], r[8]))
    lines += ["}", END]
    return "\n".join(lines) + "\n"


def splice(source, block):
    i, j = source.index(BEGIN), source.index(END)
    j = source.index("\n", j) + 1
    return source[:i] + block + source[j:]


def main():
    block = render(rows(parse(TSV.read_text())))
    OUT.write_text(splice(OUT.read_text(), block))


if __name__ == "__main__":
    sys.exit(main())
