"""vendor.lock pins the two embedded libraries and the test-only UI harness by name, folder and repository, each at a
release tag (lib-repo-setup R4-6; H0); a test entry vendors from its repository's own folder without LibStub's MINOR."""

import json
import os
import subprocess
import sys
import tempfile
import unittest

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")


class VendorLock(unittest.TestCase):
    def test_entries(self):
        with open(os.path.join(ROOT, "vendor.lock"), encoding="utf-8") as f:
            libs = json.load(f)["libraries"]
        self.assertEqual(
            [(e["name"], e["path"], e["repository"]) for e in libs],
            [
                ("LibHiddenValues", "src/LibHiddenValues", "https://github.com/zmsl/LibHiddenValues"),
                ("LibTimeToDie", "src/LibTimeToDie", "https://github.com/zmsl/LibTimeToDie"),
                ("wowui-harness", "tests/vendor/wowui-harness", "https://github.com/zmsl/wowui-harness"),
            ],
        )
        for e in libs:
            self.assertRegex(e["tag"], r"\Av\d+\.\d+\.\d+\Z")
            self.assertRegex(e["sha"], r"\A[0-9a-f]{40}\Z")

    def fixture(self, tmp):
        """An upstream repo with lib/core.lua (no LibStub MINOR) at v0.1.0, and an empty host tree."""
        up, here = os.path.join(tmp, "up"), os.path.join(tmp, "here")
        os.makedirs(os.path.join(up, "lib"))
        os.makedirs(here)
        with open(os.path.join(up, "lib", "core.lua"), "w") as f:
            f.write("return {}\n")
        self.git("init", "-q", cwd=up)
        self.git("add", ".", cwd=up)
        self.git("commit", "-qm", "c", cwd=up)
        self.git("tag", "v0.1.0", cwd=up)
        return up, here

    def git(self, *a, cwd):
        subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@t", *a], cwd=cwd, check=True, capture_output=True)

    def lock(self, here, entry):
        with open(os.path.join(here, "vendor.lock"), "w") as f:
            json.dump({"libraries": [entry]}, f)

    def run_tool(self, here, *a):
        tool = os.path.join(ROOT, "tools", "vendor_libs.py")
        return subprocess.run([sys.executable, "-I", tool, *a, "--root", here], capture_output=True, text=True)

    def entry(self, up, **kw):
        e = {"name": "h", "repository": up, "path": "tests/vendor/h", "source": "lib", "tag": "untagged"}
        e.update(kw)
        return e

    def test_test_entry(self):
        with tempfile.TemporaryDirectory() as tmp:
            up, here = self.fixture(tmp)
            self.lock(here, self.entry(up))
            r = self.run_tool(here, "--update")
            self.assertNotEqual(r.returncode, 0)  # a plain entry still needs h.lua's MINOR
            self.assertIn("no MINOR in h.lua", r.stderr)
            self.lock(here, self.entry(up, test=True))
            r = self.run_tool(here, "--update")
            self.assertEqual(r.returncode, 0, r.stderr)
            with open(os.path.join(here, "tests", "vendor", "h", "core.lua")) as f:
                self.assertEqual(f.read(), "return {}\n")
            self.assertEqual(self.run_tool(here, "--check").returncode, 0)
            with open(os.path.join(here, "tests", "vendor", "h", "core.lua"), "a") as f:
                f.write("-- a local edit\n")
            r = self.run_tool(here, "--check")
            self.assertNotEqual(r.returncode, 0)
            self.assertIn("differs from the lock's digest", r.stderr)

    def test_test_entry_refusals(self):
        with tempfile.TemporaryDirectory() as tmp:
            up, here = self.fixture(tmp)
            for kw, why in (
                ({"source": "../lib"}, "escapes the repository"),
                ({"source": "/lib"}, "escapes the repository"),
                ({"path": "src/h"}, "a test entry must live under tests/"),
            ):
                self.lock(here, self.entry(up, test=True, **kw))
                r = self.run_tool(here, "--update")
                self.assertNotEqual(r.returncode, 0, kw)
                self.assertIn(why, r.stderr, kw)
            self.lock(here, self.entry(up, test=True, path="src/h", tag="v0.1.0", sha="0" * 40, digest="x"))
            r = self.run_tool(here, "--check")  # offline too: the flag cannot relax a shipped folder
            self.assertIn("a test entry must live under tests/", r.stderr)

    def test_test_entry_latest(self):
        with tempfile.TemporaryDirectory() as tmp:
            up, here = self.fixture(tmp)
            self.git("init", "-q", cwd=here)
            self.lock(here, self.entry(up, test=True))
            self.assertEqual(self.run_tool(here, "--update").returncode, 0)
            self.git("add", ".", cwd=here)
            self.git("commit", "-qm", "vendor", cwd=here)
            r = self.run_tool(here, "--latest")
            self.assertEqual(r.returncode, 0, r.stderr)
            self.assertIn("ok: h (test entry) matches its locked tag (v0.1.0)", r.stdout)
            with open(os.path.join(up, "lib", "core.lua"), "a") as f:  # upstream moves on: a notice, not a refusal
                f.write("-- next\n")
            self.git("commit", "-qam", "next", cwd=up)
            self.git("tag", "v0.2.0", cwd=up)
            r = self.run_tool(here, "--latest")
            self.assertEqual(r.returncode, 0, r.stderr)
            self.assertIn("notice: h (test entry) is at v0.1.0, the newest is v0.2.0", r.stdout)
            with open(os.path.join(here, "tests", "vendor", "h", "core.lua"), "a") as f:  # the tree must still match
                f.write("-- edited here\n")
            self.git("commit", "-qam", "edit", cwd=here)
            r = self.run_tool(here, "--latest")
            self.assertNotEqual(r.returncode, 0)
            self.assertIn("differs from the tree of v0.1.0", r.stderr)

if __name__ == "__main__":
    unittest.main()
