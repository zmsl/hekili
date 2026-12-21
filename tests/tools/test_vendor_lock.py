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

    def test_test_entry(self):
        tool = os.path.join(ROOT, "tools", "vendor_libs.py")

        def git(*a, cwd):
            subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@t", *a], cwd=cwd, check=True, capture_output=True)

        with tempfile.TemporaryDirectory() as tmp:
            up, here = os.path.join(tmp, "up"), os.path.join(tmp, "here")
            os.makedirs(os.path.join(up, "lib"))
            os.makedirs(here)
            with open(os.path.join(up, "lib", "core.lua"), "w") as f:
                f.write("return {}\n")  # no LibStub MINOR anywhere
            git("init", "-q", cwd=up)
            git("add", ".", cwd=up)
            git("commit", "-qm", "c", cwd=up)
            git("tag", "v0.1.0", cwd=up)
            entry = {"name": "h", "repository": up, "path": "tests/vendor/h", "source": "lib", "tag": "untagged"}
            with open(os.path.join(here, "vendor.lock"), "w") as f:
                json.dump({"libraries": [dict(entry)]}, f)

            def run(*a):
                return subprocess.run([sys.executable, "-I", tool, *a, "--root", here], capture_output=True, text=True)

            self.assertNotEqual(run("--update").returncode, 0)  # a plain entry still needs h.lua's MINOR
            entry["test"] = True
            with open(os.path.join(here, "vendor.lock"), "w") as f:
                json.dump({"libraries": [entry]}, f)
            r = run("--update")
            self.assertEqual(r.returncode, 0, r.stderr)
            with open(os.path.join(here, "tests", "vendor", "h", "core.lua")) as f:
                self.assertEqual(f.read(), "return {}\n")
            self.assertEqual(run("--check").returncode, 0)
            with open(os.path.join(here, "tests", "vendor", "h", "core.lua"), "a") as f:
                f.write("-- a local edit\n")
            self.assertNotEqual(run("--check").returncode, 0)


if __name__ == "__main__":
    unittest.main()
