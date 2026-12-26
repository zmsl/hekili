"""Offline test for tools/wiki/accuracy_image.py: the tier counts of the committed v1.3.0 data, the label cases, the PNG width."""

import importlib.util
import json
import os
import tempfile
import unittest
from collections import Counter

from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
spec = importlib.util.spec_from_file_location("accuracy_image", os.path.join(ROOT, "tools", "wiki", "accuracy_image.py"))
ai = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ai)

with open(os.path.join(ROOT, "docs", "wiki", "data", "accuracy.json"), encoding="utf-8") as f:
    DATA = json.load(f)


class AccuracyImage(unittest.TestCase):
    def test_tiers(self):
        rows = ai.build_rows(DATA)
        self.assertEqual(Counter(r["tier"][0] for r in rows), {"S": 10, "A": 8, "B": 6, "C": 5, "D": 3, "E": 2})
        self.assertEqual({(r["cls"], r["name"]) for r in rows if r["tier"][0] == "D"}, {("Mage", "Arcane"), ("Mage", "Fire"), ("Warrior", "Protection")})
        self.assertEqual({r["name"] for r in rows if r["tier"][0] == "E"}, {"Balance", "Enhancement"})

    def test_labels(self):
        rows = {(r["cls"], r["name"]): r for r in ai.build_rows(DATA)}
        self.assertEqual(ai.label(rows[("Mage", "Arcane")]["cells"][0]), ("100%", "↓ 78%"))
        self.assertIsNone(ai.label(rows[("Warrior", "Fury (level 24)")]["cells"][0]))
        self.assertEqual(ai.label(rows[("Priest", "Shadow")]["cells"][0])[1], "")

    def test_row_without_numbers_has_no_letter(self):
        self.assertIsNone(ai.rating([None, None, None]))

    def test_tiny_value_draws(self):
        data = json.loads(json.dumps(DATA))
        first = sorted(data["specs"], key=int)[0]
        data["specs"][first]["liveLike"]["solo"] = 0.001  # under half a pixel of bar
        data["specs"][first]["liveLike"]["replay"] = 0.001
        with tempfile.TemporaryDirectory() as d:
            ai.render(data, os.path.join(d, "a.png"))

    def test_png_width(self):
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, "x", "a.png")
            ai.render(DATA, path)
            with Image.open(path) as im:
                self.assertEqual(im.size[0], 2400)


if __name__ == "__main__":
    unittest.main()
