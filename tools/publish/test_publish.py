#!/usr/bin/env python3
"""Tests for publish.py. Nothing here talks to Roblox or GitHub."""
import os
import tempfile
import unittest

import publish
import status

GOOD = {
    "target": {"placeChecked": True, "placeId": 1, "universeId": 2},
    "on_integration": True, "checks": "success", "studio": "success",
    "older": False, "rollback": False, "save_version": 2, "last_save_version": 2,
    "store_changed": False, "robux_ok": False, "has_settings": True,
}


class Gate(unittest.TestCase):
    def refused(self, **change):
        return publish.refusals({**GOOD, **change})

    def test_good_commit_passes(self):
        self.assertEqual(self.refused(), [])

    def test_each_problem_refuses(self):
        for change in [
            {"on_integration": False}, {"checks": "failure"}, {"checks": "not run"},
            {"studio": "none"}, {"studio": "failure"}, {"studio": "pending"},
            {"target": {"placeChecked": False, "placeId": 1, "universeId": 2}},
            {"target": {"placeChecked": True, "placeId": 0, "universeId": 2}},
            {"older": True}, {"has_settings": False}, {"save_version": 1}, {"store_changed": True},
        ]:
            self.assertEqual(len(self.refused(**change)), 1, change)

    def test_ticks(self):
        self.assertEqual(self.refused(older=True, rollback=True), [])
        self.assertEqual(self.refused(store_changed=True, robux_ok=True), [])
        # no tick lets an older save format through
        self.assertEqual(len(self.refused(older=True, rollback=True, save_version=1)), 1)

    def test_save_version(self):
        self.assertEqual(publish.save_version("x\nRules.VERSION = 12\n"), 12)

    def test_last_published(self):
        fallback = {"commit": "a", "version": 15}
        self.assertEqual(publish.last_published([], fallback), ("a", 15))
        tags = [("published/v17", "b"), ("published/v9", "c"), ("published/v100x", "d")]
        self.assertEqual(publish.last_published(tags, fallback), ("b", 17))


class Status(unittest.TestCase):
    def test_takes_the_newest_seen_in_studio(self):
        studio = {"c": "none", "b": "success", "a": "success"}
        self.assertEqual(status.candidate(["c", "b", "a"], studio.get), "b")
        self.assertEqual(status.candidate(["c"], studio.get), "c")


class Upload(unittest.TestCase):
    def run_upload(self, replies, checked=True, key="test-key"):
        sent = []

        def send(method, url, used_key, body=None, content_type=None):
            sent.append((method, url, body))
            return replies.pop(0)

        with tempfile.NamedTemporaryFile(delete=False) as f:
            f.write(b"<roblox!")
        os.environ.update(PLACE_FILE=f.name, ROBLOX_PUBLISH_KEY=key)
        os.environ.pop("GITHUB_OUTPUT", None)
        real = publish.target
        publish.target = lambda: {"placeChecked": checked, "placeId": 42, "universeId": 7}
        try:
            publish.upload(send=send, wait=lambda _: None)
        finally:
            publish.target = real
            os.unlink(f.name)
        return sent

    def done(self, **response):
        return {"path": "operations/x", "done": True, "response": response}

    def test_sends_once_then_polls(self):
        sent = self.run_upload([{"path": "operations/x"}, {"path": "operations/x", "done": False},
                                self.done(revisionId="18", isPublished=True)])
        self.assertEqual([s[0] for s in sent], ["PATCH", "GET", "GET"])
        self.assertTrue(sent[0][1].endswith("/assets/42"))
        self.assertIn(b'"published": true', sent[0][2])
        self.assertIn(b"<roblox!", sent[0][2])

    def test_refusals(self):
        for replies in [
            [{"path": "operations/x"}, {"done": True, "error": {"code": 3}}],
            [{"path": "operations/x"}, self.done(revisionId="18", isPublished=False)],
        ]:
            with self.assertRaises(publish.Refused):
                self.run_upload(replies)
        with self.assertRaises(publish.Refused):
            self.run_upload([], checked=False)
        with self.assertRaises(publish.Refused):
            self.run_upload([], key="")


if __name__ == "__main__":
    unittest.main()
