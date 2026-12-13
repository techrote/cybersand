import json
import unittest

import run_biology_capacity as subject


class OriginalOutcomeControls(unittest.TestCase):
    def record(self, **changes):
        value = dict(ok=False, checks=24901, failures=["crown retirement"], observations=[{"tick":8192,"rest":False}])
        value.update(changes)
        return subject.MARKER + " " + json.dumps(value)

    def test_original_failed_terminal_is_preserved(self):
        value = subject.terminal_record(self.record())
        self.assertFalse(value["ok"])
        self.assertEqual(value["failures"], ["crown retirement"])
        self.assertEqual(value["observations"], [{"tick":8192,"rest":False}])

    def test_pass_requires_no_original_failures(self):
        self.assertTrue(subject.terminal_record(self.record(ok=True, failures=[]))["ok"])
        for text in (self.record(ok=True), self.record(failures=[]), self.record(checks=0),
                     self.record(checks=True), self.record(ok=1), self.record(observations=None),
                     self.record() + "\n" + self.record(), "", subject.MARKER+" {broken"):
            with self.subTest(text=text), self.assertRaises(ValueError):
                subject.terminal_record(text)

    def test_natural_failure_and_abnormal_termination_stay_distinct(self):
        for code in (0, 1, 17):
            self.assertTrue(subject.natural_completion(dict(returncode=code, joined=True)))
        for code in (-9, -11, 0xC0000005, True, None):
            self.assertFalse(subject.natural_completion(dict(returncode=code, joined=True)))
        self.assertFalse(subject.natural_completion(dict(returncode=0, joined=True, timed_out=True)))
        self.assertFalse(subject.natural_completion(dict(returncode=0, joined=False)))


if __name__ == "__main__":
    unittest.main()
