"""Controls for the side-by-side native case runner, with a small synthetic binary."""

from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest

import run_native_cases as subject

TOTAL = "physical hash oracle: {} production hashes compared with the per-byte oracle in this run, 0 differences"
BINARY = '''#!{python}
import sys, time
names = {names!r}
total = {total!r}
if sys.argv[1] == "--list":
    print("\\n".join(names)); print(total.format(0)); raise SystemExit(0)
assert sys.argv[1] == "--exact"
name = sys.argv[2]
{body}
print("detail of " + name)
print("[pass] " + name); print("1 tests passed"); print(total.format(10))
'''


@unittest.skipUnless(sys.platform.startswith("linux"), "Native families run on Linux")
class NativeCaseTests(unittest.TestCase):
    def run_binary(self, names, body="pass", jobs=4):
        with tempfile.TemporaryDirectory() as temporary:
            binary = Path(temporary) / "tests"
            binary.write_text(BINARY.format(python=sys.executable, names=names, total=TOTAL, body=body))
            binary.chmod(0o755)
            started = time.monotonic()
            process = subprocess.run([sys.executable, subject.__file__, str(binary), "--jobs", str(jobs)],
                                     capture_output=True, text=True)
            return process.returncode, process.stdout, time.monotonic() - started

    def test_report_equals_one_serial_run_in_source_order(self):
        code, text, seconds = self.run_binary(["slow", "b", "c", "d"], "time.sleep(1.0)")
        self.assertEqual(code, 0)
        self.assertLess(seconds, 3.0, "Cases must overlap")
        self.assertEqual(text.splitlines(), [line for name in ("slow", "b", "c", "d") for line in
                         ("detail of " + name, "[pass] " + name)] + ["4 tests passed", TOTAL.format(40)])

    def test_failure_crash_wrong_case_and_silent_exit_are_refused(self):
        for body in ("if name == 'b': print('[fail] b: broken'); raise SystemExit(1)",
                     "if name == 'b': __import__('os').abort()",
                     "if name == 'b': raise SystemExit(0)",
                     "if name == 'b': name = 'a'",
                     "if name == 'b': print('[pass] a')"):
            with self.subTest(body=body):
                code, text, _seconds = self.run_binary(["a", "b", "c"], body, jobs=1)
                self.assertEqual(code, 1)
                self.assertIn("[fail] b: process exit", text)
                self.assertIn("2 of 3 native cases failed or did not run", text)
                self.assertNotIn("[pass] c", text, "Nothing new may start after a failure")
                self.assertNotRegex(text, r"(?m)^\d+ tests passed$")

    def test_named_cases_have_the_machine_to_themselves_and_exist(self):
        name = next(iter(subject.ALONE))
        with tempfile.TemporaryDirectory() as shared:
            body = (f"import pathlib; p = pathlib.Path({shared!r}); m = p / name.replace(' ', '_'); m.touch(); time.sleep(.2); "
                    f"assert name != {name!r} or len(list(p.iterdir())) == 1; m.unlink()")
            code, text, _seconds = self.run_binary(["a", "b", name, "c"], body)
        self.assertEqual(code, 0, text)
        self.assertEqual([line[7:] for line in text.splitlines() if line.startswith("[pass]")], ["a", "b", name, "c"])
        registry = (Path(subject.__file__).resolve().parents[2] / "native/tests/test_world.cpp").read_text(encoding="utf-8")
        for case in subject.ALONE:
            self.assertEqual(registry.count('{"' + case + '",'), 1)

    def test_empty_or_ambiguous_registry_is_refused(self):
        self.assertEqual(self.run_binary(["a", "a"])[0], 1)


if __name__ == "__main__":
    unittest.main()
