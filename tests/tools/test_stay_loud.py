"""tests/helpers/stay_loud.lua is on in every busted run: .busted's own helper, and the tools that pass another one
(core-guard review M6, M7). A stand-in headless module reports a condition fault in a test and in the last teardown."""

import os
import subprocess
import tempfile
import unittest

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BUSTED = os.path.join(ROOT, ".lua", "bin", "busted")
SPEC = """describe("a planted fault", function()
    local headless = { faults = {} }
    package.loaded["Game.harness.headless"] = headless
    teardown(function() headless.faults = { "a:default:2: late" } end)
    it("first test", function() end)
    it("second test", function() headless.faults = { "a:default:1: early" } end)
end)
"""


@unittest.skipUnless(os.path.exists(BUSTED), "make bootstrap first")
class StayLoud(unittest.TestCase):
    def test_every_helper_fails_the_run(self):
        with tempfile.TemporaryDirectory() as tmp:
            spec = os.path.join(tmp, "planted_spec.lua")
            with open(spec, "w") as f:
                f.write(SPEC)
            env = dict(os.environ, FLOORS_LABEL="x", FLOORS_OUT=os.path.join(tmp, "out.tsv"))
            for helper in ([], ["--helper=tools/accuracy/wrap.lua"], ["--helper=tools/floors_trace.lua"]):
                with self.subTest(helper=helper):
                    r = subprocess.run([BUSTED, "-o", "plainTerminal", *helper, spec], cwd=ROOT, env=env, capture_output=True, text=True)
                    self.assertNotEqual(0, r.returncode)
                    self.assertIn('1 condition faults in play in "second test", first a:default:1: early', r.stdout)
                    self.assertIn("1 condition faults in play after the last test of ", r.stdout)
                    self.assertIn("first a:default:2: late", r.stdout)


if __name__ == "__main__":
    unittest.main()
