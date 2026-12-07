"""tools/wowsims/onuse: the checked-in export's known rows, and Items.lua's generated block is the generator's output."""
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/wowsims/onuse"))
import gen  # noqa: E402

PARSED = gen.parse(gen.TSV.read_text())
BY_ITEM = {r["item"]: r for r in PARSED}


class Export(unittest.TestCase):
    def test_known_rows(self):
        # item: (slot, use spell, cooldown, category, category cooldown, kind), the pin's major cooldowns (a4bb3482df)
        for item, want in {
            272438: ("trinket", 1291101, "360", "1141", "20", "offensive"),  # Weakness Analyzer
            13965: ("trinket", 1318944, "300", "1141", "20", "offensive"),  # Blackhand's Breadth (live 12-05: 300 s)
            18370: ("trinket", 1302264, "360", "2554", "20", "defensive"),  # Vigilance Charm (InferCDType)
            21891: ("trinket", 26789, "180", "-", "-", "offensive"),  # Shard of the Fallen Star: no category
            272437: ("trinket", 1291097, "300", "1141", "15", "defensive"),  # Adaptive Combat Assistant (absorb)
            23570: ("trinket", 29602, "120", "1141", "20", "offensive"),  # Jom Gabbar: registered under its spell
            274609: ("head", 1295039, "300", "1141", "10", "offensive"),  # Serpentbane Crown: not a trinket
        }.items():
            r = BY_ITEM[item]
            got = (r["slot"], r["spell"], r["cd"], r["category"], r["lock"], r["kind"])
            self.assertEqual(got, want, item)

    def test_every_row_is_typed(self):
        self.assertTrue(len(PARSED) >= 100)
        self.assertEqual({r["kind"] for r in PARSED}, {"offensive", "defensive"})


class Generator(unittest.TestCase):
    def test_items_lua_holds_the_generated_block(self):
        source = gen.OUT.read_text()
        self.assertEqual(gen.splice(source, gen.render(gen.rows(PARSED))), source, "regenerate: make wowsims-onuse")

    def test_keys_twins_and_buffs(self):
        rs = {r[0]: r for r in gen.rows(PARSED)}
        # the keys packs already name stay as they were
        for item, key in {272438: "weakness_analyzer", 18820: "talisman_of_ephemeral_power", 19339: "mind_quickening_gem",
                          274759: "everlook_pathcarver", 13968: "eye_of_the_beast", 13965: "blackhands_breadth",
                          272437: "adaptive_combat_assistant", 13937: "headmasters_charge"}.items():
            self.assertEqual(rs[item][1], key)
        self.assertEqual(len({r[1] for r in rs.values()}), len(rs))  # one key each
        self.assertEqual(rs[21115][1], "defilers_talisman_21115")  # a name a lower item took
        self.assertEqual((rs[20071][2], rs[20072][2]), (23991, None))  # the faction twins' one use spell: the lower
        self.assertEqual([i for i, r in rs.items() if r[6] is not None], [13937])  # one buff: the staff's
        self.assertEqual((rs[18370][7], rs[13965][7]), (True, False))
        self.assertNotIn(14152, rs)  # Robe of the Archmage: Consumables.lua's

    def test_render(self):
        out = gen.render([(1, "a", 2, "300", "1141", "20", None, False, "trinket", "A"),
                          (3, "b", None, "60", None, None, "900", True, "head", "B")])
        self.assertIn('    { 1, "a", 2, 300, 1141, 20 }, -- A (trinket)\n'
                      '    { 3, "b", nil, 60, nil, nil, 900, true }, -- B (head)\n}', out)


if __name__ == "__main__":
    unittest.main()
