#!/usr/bin/env python3
"""Checks run.py without Roblox: python3 tools/engine/test_run.py"""
import io
import os
import tempfile
import unittest
import urllib.error

import run

LIVE_UNIVERSE, LIVE_PLACE = run.live_ids()


def env(universe="1", place="2", key="k"):
    return {"ROBLOX_TEST_KEY": key, "ROBLOX_TEST_UNIVERSE_ID": universe, "ROBLOX_TEST_PLACE_ID": place}


def done(ok=True, names=None):
    results = [{"name": name, "ok": ok, "seconds": 1, "failures": [] if ok else ["boom"], "notes": []}
               for name, _ in run.TESTS][:names]
    return {"state": "COMPLETE", "output": {"results": [results]}}


class Settings(unittest.TestCase):
    def test_nothing_set_up(self):
        self.assertIsNone(run.settings({}))

    def test_half_set_up(self):
        with self.assertRaisesRegex(run.Stopped, "ROBLOX_TEST_PLACE_ID"):
            run.settings(env(place=""))

    def test_never_the_live_game(self):
        for ids in ({"universe": str(LIVE_UNIVERSE)}, {"place": str(LIVE_PLACE)}):
            with self.assertRaisesRegex(run.Stopped, "live game"):
                run.settings(env(**ids))


class Build(unittest.TestCase):
    def test_server_becomes_a_module_only_in_the_copy(self):
        with tempfile.TemporaryDirectory() as folder:
            run.stage(folder)
            with open(os.path.join(folder, "src", "server", "init.luau")) as f:
                self.assertTrue(f.read().endswith("return {}\n"))
            self.assertFalse(os.path.exists(os.path.join(folder, "src", "server", "init.server.luau")))
        self.assertTrue(os.path.exists(os.path.join(run.ROOT, "src", "server", "init.server.luau")))

    def test_bundle_holds_every_test(self):
        script = run.bundle()
        for name, _ in run.TESTS:
            self.assertIn(f'{{ "{name}"', script)
        self.assertIn(f"live = {LIVE_UNIVERSE}", script)
        self.assertLess(len(script.encode()), 4_000_000)


class Calls(unittest.TestCase):
    def fail(self, code, headers=None):
        def opener(request, timeout):
            self.calls += 1
            raise urllib.error.HTTPError(request.full_url, code, "no", headers or {}, io.BytesIO(b"why"))
        return opener

    def setUp(self):
        self.calls = 0

    def test_long_rate_limit_is_not_waited_out(self):
        with self.assertRaisesRegex(run.Stopped, "rate limit"):
            run.send("GET", "https://x/y", "k", opener=self.fail(429, {"retry-after": "3600"}), sleep=lambda s: None)
        self.assertEqual(self.calls, 1)

    def test_task_is_not_created_twice_after_a_server_fault(self):
        with self.assertRaisesRegex(run.Stopped, "answered 500"):
            run.send("POST", "https://x/y", "k", b"{}", retry=False, opener=self.fail(500), sleep=lambda s: None)
        self.assertEqual(self.calls, 1)

    def test_execute(self):
        sent = []
        def send(method, url, key, body=None, content_type="", retry=True):
            sent.append((method, url))
            if "versionType=Saved" in url:
                return {"versionNumber": 7}
            if url.endswith("luau-execution-session-tasks"):
                return {"path": "universes/1/tasks/t", "state": "PROCESSING"}
            if "/logs" in url:
                return {"luauExecutionSessionTaskLogs": [{"messages": ["hello"]}]}
            return done()
        task, lines = run.execute("k", 1, 2, b"file", "script", send=send, sleep=lambda s: None)
        self.assertEqual(lines, ["hello"])
        self.assertIn("/places/2/versions/7/luau-execution-session-tasks", sent[1][1])
        self.assertTrue(run.report(task, lines)[0])


class Report(unittest.TestCase):
    def test_a_failure_shows_and_fails(self):
        passed, text = run.report(done(ok=False), ["line"])
        self.assertFalse(passed)
        self.assertIn("boom", text)

    def test_a_missing_test_or_a_dead_task_fails(self):
        self.assertFalse(run.report(done(names=2), [])[0])
        self.assertFalse(run.report({"state": "FAILED", "error": {"message": "timed out"}}, [])[0])


if __name__ == "__main__":
    unittest.main()
