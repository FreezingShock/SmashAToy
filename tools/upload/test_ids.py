#!/usr/bin/env python3
"""Tests for ids.py, on copies of the game's real id files. Nothing here talks to GitHub or Roblox."""
import json
import os
import shutil
import tempfile
import unittest

import ids
import upload

SHARED = os.path.join(upload.ROOT, "src", "shared")


class Ids(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        self.root = self.dir.name
        os.makedirs(os.path.join(self.root, "src", "shared"))
        os.makedirs(os.path.join(self.root, "art", "ui", "out"))
        for module in {module for _, module, _ in ids.PLACES}:
            shutil.copy(os.path.join(SHARED, f"{module}.luau"), os.path.join(self.root, "src", "shared"))

    def text(self, module, root=None):
        with open(os.path.join(root or self.root, "src", "shared", f"{module}.luau")) as f:
            return f.read()

    def apply(self, *paths, asset=777):
        said = []
        ids.apply([{"path": p, "sha256": p, "asset": asset + i, "type": "Image", "moderation": "Approved"} for i, p in enumerate(paths)],
                  self.root, said.append)
        return said

    def changed(self, module):
        before, after = self.text(module, upload.ROOT).splitlines(), self.text(module).splitlines()
        return [line for line in after if line not in before], [line for line in before if line not in after]

    def test_fills_each_kind_and_nothing_else(self):
        self.apply("art/icons/sheets/icons_2.png", "art/traits/sheets/cards_1.png", "art/ui/out/badge.png",
                   "art/particles/png/snowflake.png", "art/sounds/hit_drill_B.ogg", "art/music/token_lounge.ogg",
                   "art/meshes/winter/winter_flake.fbx")
        for module, asset in {"IconIds": 777, "CardIds": 778, "ArtIds": 779, "ParticleIds": 780, "SoundIds": 781, "SongIds": 782, "ModelIds": 783}.items():
            new, old = self.changed(module)
            self.assertEqual((len(new), len(old)), (1, 1), module)
            self.assertIn(str(asset), new[0])
        self.assertIn('snowflake = { id = "rbxassetid://780", fallback', self.text("ParticleIds"))

    def test_store_keeps_everything_sold(self):
        before = self.text("StoreIds")
        self.apply("art/shop/sheets/shop_1.png")
        after = self.text("StoreIds")
        self.assertEqual(before.split("passes = {")[1], after.split("passes = {")[1])
        self.assertEqual(ids.read(after, "sheets", "1"), 777)

    def test_adds_a_new_slot(self):
        count = len(ids.spans(self.text("IconIds"), "list")[0])
        self.apply(f"art/icons/sheets/icons_{count + 1}.png", "art/ui/out/brand_new.png")
        self.assertEqual(ids.read(self.text("IconIds"), "list", str(count + 1)), 777)
        self.assertEqual(ids.read(self.text("ArtIds"), "names", "brand_new"), 778)
        self.apply("art/sounds/brand_P1.ogg")
        self.assertIn("\tbrand_P1 = 777,\n} :: {", self.text("SoundIds"))
        self.assertIn("ParticleIds.luau yourself", self.apply("art/particles/png/brand_new.png")[0])

    def test_records_once(self):
        self.apply("art/ui/out/badge.png")
        self.apply("art/ui/out/badge.png")
        with open(os.path.join(self.root, "art", "uploads.json")) as f:
            self.assertEqual(len(json.load(f)), 1)

    def test_pending(self):
        for name in ("badge", "brand_new"):
            with open(os.path.join(self.root, "art", "ui", "out", f"{name}.png"), "w") as f:
                f.write(name)
        self.assertEqual([p for p, _ in ids.pending(self.root)], ["art/ui/out/brand_new.png"])
        self.apply("art/ui/out/badge.png")  # recorded with another hash than the file has
        self.assertIn(("art/ui/out/badge.png", "changed since its upload"), ids.pending(self.root))

    def test_follows_a_renamed_file(self):
        new = os.path.join(self.root, "art", "ui", "out", "new_name.png")
        with open(new, "w") as f:
            f.write("x")
        ids.apply([{"path": "art/ui/out/old_name.png", "sha256": ids.sha(new), "asset": 9, "moderation": "Approved"}], self.root, lambda _: None)
        self.assertEqual(ids.read(self.text("ArtIds"), "names", "new_name"), 9)
        self.assertNotIn("old_name", self.text("ArtIds"))

    def test_reads_a_log(self):
        line = '2026-12-25T04:40:00.1Z     {"path": "art/a.png", "sha256": "x", "asset": 5, "type": "Image", "moderation": "Approved"}'
        self.assertEqual([one["asset"] for one in ids.made_in(f"noise\n{line}\n{line}\n")], [5])


if __name__ == "__main__":
    unittest.main()
