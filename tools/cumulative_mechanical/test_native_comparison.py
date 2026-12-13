"""Adverse evidence controls; actual native execution is a separate campaign."""
import copy
import unittest
import native_comparison as subject


class EvidenceControls(unittest.TestCase):
    def setUp(self):
        self.row = {key: 1.0 for key in subject.METRICS}
        self.row.update({key: 0 for key in subject.SEMANTICS[1:]})
        self.row.update(workload="wave_dam", side=512, workers=4, warmup=128,
                        ticks=128, completed_ticks=256, diag=1, serial=0,
                        fine=0, gap_us=0, blasts_per_tick=0, workers_observed=4,
                        physical_hash="0123456789abcdef")

    def test_actual_dimensions_and_intervals_required(self):
        subject.validate(self.row, "wave_dam", 4, 128, 128)
        for key, changed in (("completed_ticks", 255), ("ticks", 127), ("workers", 1),
                             ("side", 1024), ("diag", 0), ("workload", "settled"),
                             ("physical_hash", "0000000000000000"), ("workers_observed", 5),
                             ("tick_p95_ms", 0.5), ("tick_p99_ms", float("nan")),
                             ("peak_mb", -1), ("ticks_per_s", 0)):
            with self.subTest(key=key):
                bad = {**self.row, key: changed}
                with self.assertRaises(ValueError):
                    subject.validate(bad, "wave_dam", 4, 128, 128)

    def test_complete_population_and_semantics_required(self):
        rows = [{"role": role, "status": "passed", "result": copy.deepcopy(self.row)}
                for role in ("control", "candidate", "candidate", "control")]
        self.assertTrue(subject.reduce_group(rows)["state_and_work_equal"])
        self.assertFalse(subject.reduce_group(rows[:-1])["complete"])
        bad = copy.deepcopy(rows)
        bad[-1]["role"] = "candidate"
        self.assertFalse(subject.reduce_group(bad)["complete"])
        bad = copy.deepcopy(rows)
        bad[1]["status"] = "failed"
        self.assertFalse(subject.reduce_group(bad)["complete"])
        for key in subject.SEMANTICS:
            with self.subTest(key=key):
                bad = copy.deepcopy(rows)
                bad[1]["result"][key] = "fedcba9876543210" if key == "physical_hash" else 999
                self.assertFalse(subject.reduce_group(bad)["state_and_work_equal"])


if __name__ == "__main__":
    unittest.main()
