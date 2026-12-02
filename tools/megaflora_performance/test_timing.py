"""Negative controls for matched-window claims; no synthetic timing is evidence."""
from copy import deepcopy
import json
from pathlib import Path
import tempfile
import unittest

import timing


def runs():
    summary = dict(case="example", width=512, height=512, planned_ticks=4,
                   completed_ticks=4, native_budget_seconds=600, configured_workers=1,
                   content_hash="all-state", final_flora=9000, cut_cells=0,
                   exact_water_conserved=True, visited_cells=12345)
    phase = dict(ticks=4, ticks_per_second=100, p95_ms=10, p99_ms=12, maximum_ms=15)
    result = dict(complete=True, summary=summary, recipe_sha256="finite-original",
                  semantic_census=[dict(tick=4, flora_cells=9000, stored_resource=400)],
                  events=[], **{name: deepcopy(phase) for name in
                                 ("all", "active", "rest", "rest_epoch_wraps", "rest_nonwrap")})
    return [dict(role=role, sequence=index, process=dict(returncode=0), result=deepcopy(result))
            for index, role in enumerate(("control", "candidate", "candidate", "control"))]


class TimingAdmission(unittest.TestCase):
    def test_matching_full_abba_is_admitted(self):
        result = timing.compare_group(runs())
        self.assertTrue(result["qualified_comparison"])
        self.assertEqual(result["speedups"]["active"]["candidate_over_control"], 1)

    def test_budget_stop_cannot_create_a_speed_claim(self):
        value = runs(); value[1]["result"]["complete"] = False
        value[1]["result"]["all"]["ticks_per_second"] = 9000
        result = timing.compare_group(value)
        self.assertFalse(result["qualified_comparison"])
        self.assertEqual(result["speedups"], {})

    def test_changed_nutrients_fail_even_when_population_and_hash_claim_match(self):
        value = runs(); value[1]["result"]["semantic_census"][0]["stored_resource"] = 1
        self.assertFalse(timing.compare_group(value)["qualified_comparison"])

    def test_changed_worker_configuration_cannot_be_a_speed_claim(self):
        value = runs(); value[1]["result"]["summary"]["configured_workers"] = 4
        self.assertFalse(timing.compare_group(value)["qualified_comparison"])

    def test_same_start_different_final_content_is_not_equal_work(self):
        value = runs(); value[2]["result"]["summary"]["content_hash"] = "different"
        self.assertFalse(timing.compare_group(value)["qualified_comparison"])

    def test_changed_phase_classification_is_separately_refused(self):
        value = runs(); value[1]["result"]["rest"]["ticks"] = 2
        result = timing.compare_group(value)
        self.assertTrue(result["qualified_comparison"])
        self.assertFalse(result["speedups"]["rest"]["comparable"])

    def test_failed_process_cannot_borrow_completed_summary(self):
        value = runs(); value[3]["process"]["returncode"] = 1
        self.assertFalse(timing.compare_group(value)["qualified_comparison"])

    def test_unpaired_single_observation_is_not_abba(self):
        self.assertFalse(timing.compare_group(runs()[:2])["qualified_comparison"])

    def test_native_quantiles_keep_the_actual_worst_tick(self):
        rows = [dict(native_ns=n, visited_cells="0", scheduled_cores="0", observed_workers="0")
                for n in (1000, 2000, 3000, 9000000)]
        result = timing.window(rows)
        self.assertEqual(result["maximum_ms"], 9)
        self.assertEqual(result["p99_ms"], 9)
        self.assertEqual(result["p50_ms"], .002)


class PortableRuntimeCustody(unittest.TestCase):
    def test_static_runtime_is_explicit_and_default_msvc_remains_dynamic(self):
        dynamic = timing.compare.compiler_flags(True, False, [])
        static = timing.compare.compiler_flags(True, False, [], True)
        self.assertIn("/MD", dynamic); self.assertNotIn("/MT", dynamic)
        self.assertIn("/MT", static); self.assertNotIn("/MD", static)
        with self.assertRaisesRegex(ValueError, "MSVC"):
            timing.compare.compiler_flags(False, False, [], True)

    def test_matching_binary_hashes_cannot_hide_different_runtime_flags(self):
        with tempfile.TemporaryDirectory(prefix="native-runtime-custody-") as temporary:
            root = Path(temporary)
            manifest = dict(schema="cybersand.megaflora-performance.portable-native.v1", builds={}, binaries={})
            for role in ("control", "candidate"):
                path = root / (role + ".exe"); path.write_bytes(b"synthetic identity, never executed")
                manifest["binaries"][role] = dict(file=path.name, sha256=timing.compare.digest(path))
                manifest["builds"][role] = dict(binary_sha256=timing.compare.digest(path),
                    compiler="same MSVC", flags=["/O2", "/MT"], sanitizers=False,
                    static_msvc_runtime=True, apparatus_sha256="same apparatus")
            timing.compare.write(root / "manifest.json", manifest)
            timing.load_bundle(root)
            manifest["builds"]["candidate"]["flags"] = ["/O2", "/MD"]
            timing.compare.write(root / "manifest.json", manifest)
            with self.assertRaisesRegex(ValueError, "runtime/apparatus custody"):
                timing.load_bundle(root)

    def test_missing_runtime_receipt_cannot_be_treated_as_equal(self):
        with tempfile.TemporaryDirectory(prefix="native-runtime-missing-") as temporary:
            root = Path(temporary)
            manifest = dict(schema="cybersand.megaflora-performance.portable-native.v1",
                            builds=dict(control={}, candidate={}))
            timing.compare.write(root / "manifest.json", manifest)
            with self.assertRaisesRegex(ValueError, "custody"):
                timing.load_bundle(root)


if __name__ == "__main__":
    unittest.main()
