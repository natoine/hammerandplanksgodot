"""python3 -m unittest discover -s assets-src/tests

Les tests de rendu demandent Blender et le dépôt de l'ancien jeu ; sinon ils sont sautés.
"""
import json
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import cv2
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import build_sprites as bs

CATALOG = json.loads(bs.CATALOG.read_text(encoding="utf-8"))
ITEMS = {item["name"]: item for item in CATALOG["items"]}
FORBIDDEN = ("portrait_00", "lightning_00", "Main_Theme1")


class SheetTest(unittest.TestCase):
    def frame(self, value, size=8):
        return np.full((size, size, 4), value, np.uint8)

    def test_frames_are_placed_row_by_row(self):
        sheet = bs.make_sheet([self.frame(i + 1) for i in range(10)])
        self.assertEqual(sheet.shape, (16, 64, 4))
        self.assertEqual(sheet[0, 63, 0], 8)
        self.assertEqual(sheet[8, 8, 0], 10)
        self.assertEqual(sheet[8, 16, 3], 0)

    def test_single_frame(self):
        self.assertEqual(bs.make_sheet([self.frame(1)]).shape, (8, 8, 4))

    def test_invalid_frames(self):
        for frames in ([], [self.frame(1), self.frame(1, 16)], [np.zeros((8, 8, 3), np.uint8)]):
            with self.assertRaises(ValueError):
                bs.make_sheet(frames)

    def test_select(self):
        items = [{"name": "a"}, {"name": "b"}]
        self.assertEqual(bs.select(items, ["b"]), [{"name": "b"}])
        self.assertEqual(bs.select(items, None), items)
        with self.assertRaises(ValueError):
            bs.select(items, ["c"])
        with self.assertRaises(ValueError):
            bs.select(items + [{"name": "a"}], None)


class InventoryTest(unittest.TestCase):
    def test_sprites_match_catalog(self):
        sprites = json.loads((bs.OUT / "sprites.json").read_text(encoding="utf-8"))
        self.assertEqual(set(sprites), set(ITEMS) | {"player"})
        self.assertEqual({p.stem for p in bs.OUT.glob("*.png")}, set(sprites))
        for name, item in ITEMS.items():
            self.assertEqual((sprites[name]["frames"], sprites[name]["group"]), (item["angles"], item["group"]), name)

    def test_every_asset_is_listed_in_assets_md(self):
        text = (bs.ROOT / "ASSETS.md").read_text(encoding="utf-8")
        listed = set()
        for pattern in re.findall(r"`(game/assets/[^`]+)`", text):
            found = set(bs.ROOT.glob(pattern))
            self.assertTrue(found, f"fichier absent : {pattern}")
            listed |= found
        files = {p for p in (bs.ROOT / "game/assets").rglob("*") if p.is_file() and p.suffix != ".import"}
        self.assertEqual(files - listed, set())

    def test_unpublishable_files_are_absent(self):
        for path in (bs.ROOT / "game").rglob("*"):
            self.assertFalse(path.name.startswith(FORBIDDEN), path)


@unittest.skipUnless(shutil.which("blender") and bs.UNITY.is_dir(), "Blender ou l'ancien jeu est absent")
class RenderTest(unittest.TestCase):
    def render(self, *items):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        request = {**CATALOG["render"], "samples": 8, "px_per_unit": 48, "items": items,
                   "source": str(bs.UNITY), "out": tmp.name}
        path = Path(tmp.name) / "demande.json"
        path.write_text(json.dumps(request), encoding="utf-8")
        result = subprocess.run(["blender", "-b", "--python-exit-code", "1", "--python", bs.RENDERER, "--", path],
                                capture_output=True, text=True, timeout=300)
        return result, lambda name, i=0: cv2.imread(f"{tmp.name}/{name}_{i:02d}.png", cv2.IMREAD_UNCHANGED)

    def test_tiny_reef_is_visible(self):
        # Obstacle_003_02.fbx mesure 12 mm : il sortait vide quand la caméra était trop proche.
        result, image = self.render(ITEMS["reef_02"])
        self.assertEqual(result.returncode, 0, result.stderr)
        alpha = image("reef_02")[..., 3]
        self.assertGreater((alpha > 200).mean(), 0.08)
        self.assertEqual(alpha[0, 0], 0)

    def test_frames_turn_counterclockwise(self):
        result, image = self.render({**ITEMS["fireship"], "angles": 4})
        self.assertEqual(result.returncode, 0, result.stderr)
        sizes = []
        for i in range(4):
            ys, xs = np.nonzero(image("fireship", i)[..., 3] > 100)
            sizes.append((np.ptp(xs), np.ptp(ys)))
        self.assertGreater(sizes[0][1], 2 * sizes[0][0])  # proue vers le haut
        self.assertGreater(sizes[1][0], 1.5 * sizes[1][1])  # de profil

    def test_hull_is_seen_through_water(self):
        def translucent(item):
            result, image = self.render(item)
            self.assertEqual(result.returncode, 0, result.stderr)
            alpha = image(item["name"])[..., 3]
            return ((alpha > 30) & (alpha < 110)).sum() / (alpha > 8).sum()
        boat = {**ITEMS["submarine"], "angles": 1}
        self.assertGreater(translucent(boat), translucent({**boat, "floating": False}) + 0.2)

    def test_unknown_mesh_is_an_error(self):
        item = {**ITEMS["mine"], "parts": [{**ITEMS["mine"]["parts"][0], "mesh": "absent"}]}
        result, _ = self.render(item)
        self.assertNotEqual(result.returncode, 0)


if __name__ == "__main__":
    unittest.main()
