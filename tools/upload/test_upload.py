#!/usr/bin/env python3
"""Tests for upload.py, and runs those of ids.py. Nothing here talks to Roblox."""
import os
import tempfile
import unittest

import upload
from test_ids import Ids  # noqa: F401


class Upload(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        os.makedirs(os.path.join(self.dir.name, "art", "meshes"))
        for path, data in {"art/meshes/ice_1.fbx": b"one", "art/meshes/ice_2.fbx": b"two", "art/notes.txt": b"x", "secret.png": b"x"}.items():
            with open(os.path.join(self.dir.name, path), "wb") as f:
                f.write(data)

    def plan(self, text, done=()):
        return upload.plan(text, self.dir.name, list(done))

    def test_lists_files(self):
        files = self.plan("art/meshes/ice_1.fbx, art/meshes/ice_2.fbx\nart/meshes/ice_1.fbx")
        self.assertEqual([(f["name"], f["type"]) for f in files], [("ice 1", "Model"), ("ice 2", "Model")])

    def test_refuses(self):
        for text in ["", "secret.png", "art/../secret.png", "art/notes.txt", "art/meshes/none.fbx"]:
            with self.assertRaises(upload.Refused, msg=text):
                self.plan(text)

    def test_never_twice(self):
        sha = self.plan("art/meshes/ice_1.fbx")[0]["sha256"]
        with self.assertRaises(upload.Refused):
            self.plan("art/meshes/ice_1.fbx", [{"sha256": sha, "asset": 5}])

    def test_sends_once_and_keeps_what_was_made(self):
        calls, told = [], []

        def call(method, url, key, body=None, content_type=None):
            calls.append((method, url))
            if method == "POST":
                self.assertIn(b'"groupId": "132680805"', body)
                if b"two" in body:
                    raise upload.Refused("Roblox answered 403")
                return {"path": "operations/a", "done": False}
            return {"path": "operations/a", "done": True, "response": {"assetId": "77", "moderationResult": {"moderationState": "Approved"}}}

        with self.assertRaises(upload.Refused):
            upload.send(self.plan("art/meshes/ice_1.fbx,art/meshes/ice_2.fbx"), "key", call, lambda _: None, told.append)
        self.assertEqual([one["asset"] for one in told], [77])
        self.assertEqual([m for m, _ in calls], ["POST", "GET", "POST"])

    def test_check_makes_nothing(self):
        calls = []
        upload.check("key", lambda method, url, key: calls.append(method))
        self.assertEqual(calls, ["GET"])
        with self.assertRaises(upload.Refused):
            upload.check("")

    def test_states_reads_what_was_in_review(self):
        calls = []

        def call(method, url, key):
            calls.append((method, url.rsplit("/", 1)[1]))
            if url.endswith("/3"):
                raise upload.Refused("Roblox answered 404")
            return {"moderationResult": {"moderationState": "Rejected"}}

        done = [{"path": "a", "asset": 1, "moderation": "Approved"}, {"path": "b", "asset": 2, "moderation": "Reviewing"}, {"path": "c", "asset": 3}]
        self.assertEqual(upload.states("key", done, call), {"b": "Rejected", "c": "Roblox answered 404"})
        self.assertEqual(calls, [("GET", "2"), ("GET", "3")])

    def test_needs_the_key(self):
        with self.assertRaises(upload.Refused):
            upload.send(self.plan("art/meshes/ice_1.fbx"), "")


if __name__ == "__main__":
    unittest.main()
