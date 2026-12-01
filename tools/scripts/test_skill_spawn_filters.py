"""Check BoA's MAPINFO spawn filters without launching UZDoom.

Run with Python 3. The four death choices use three sets of skill definitions:
reload and do-nothing share the ordinary campaign slots.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
KEYWORDS = {"baby": 1, "easy": 2, "normal": 3, "hard": 4, "nightmare": 5}


class SkillSpawnFilters(unittest.TestCase):
    def test_map_thing_flags_match_the_selected_difficulty(self):
        for file, family in (("mapinfo.txt", "Nazis"),
                             ("mapinfo/boacpskills.txt", "BoACheckpoint"),
                             ("mapinfo/boarestartskills.txt", "BoARestart")):
            text = (ROOT / file).read_text(encoding="utf-8-sig")
            text = re.sub(r"/\*.*?\*/|//[^\n]*", "", text, flags=re.S)
            for difficulty in range(1, 6):
                with self.subTest(family=family, difficulty=difficulty):
                    blocks = re.findall(rf"\bskill\s+{family}{difficulty}\s*\{{([^}}]*)\}}", text, re.I)
                    self.assertEqual(len(blocks), 1)
                    filters = re.findall(r"\bSpawnFilter\s*=\s*(\w+)", blocks[0], re.I)
                    actual = {int(f) if f.isdigit() else KEYWORDS[f.lower()] for f in filters}
                    self.assertEqual(actual, {difficulty})


if __name__ == "__main__":
    unittest.main()
