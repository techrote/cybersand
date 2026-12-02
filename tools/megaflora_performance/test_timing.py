"""Negative controls for matched-window claims; no synthetic timing is evidence."""
from copy import deepcopy
import hashlib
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


class DamagePhaseEvidence(unittest.TestCase):
    def rows(self):
        return [dict(tick=str(tick), native_ns="1000", visited_cells="1" if tick in (1, 5, 7) else "0",
                     active_blocks_after="1" if tick in (1, 5, 7) else "0", active_chunks_after="1",
                     scheduled_cores="1", observed_workers="1") for tick in range(1, 10)]

    def event(self):
        return dict(kind="cut", before_tick=5, changed_flora_cells=3,
                    rect=[2, 2, 3, 1], direct_edit_block_wakes=None)

    def test_damage_phase_keeps_quiet_gap_until_final_return_to_rest(self):
        value = timing.damage_analysis(self.rows(), [self.event()])
        self.assertEqual(value["consecutive_pre_cut_rest_ticks"], 3)
        self.assertEqual(value["return_to_final_rest_tick"], 8)
        self.assertEqual(value["phases"]["response_until_final_rest"]["ticks"], 3)
        self.assertEqual(value["phases"]["active_response"]["ticks"], 2)
        self.assertEqual(value["phases"]["final_post_cut_rest"]["ticks"], 2)
        self.assertIsNone(value["direct_edit_block_wakes"])

    def test_no_cut_has_no_invented_damage_result(self):
        self.assertIsNone(timing.damage_analysis(self.rows(), []))

    def test_unsettled_final_tick_cannot_claim_return_to_rest(self):
        rows = self.rows(); rows[-1]["visited_cells"] = "1"
        value = timing.damage_analysis(rows, [self.event()])
        self.assertIsNone(value["return_to_final_rest_tick"])
        self.assertEqual(value["phases"]["final_post_cut_rest"]["ticks"], 0)


class PortableRuntimeCustody(unittest.TestCase):
    def bundle(self, root):
        sources = dict(apparatus_path=timing.APPARATUS.as_posix(), apparatus_sha256="same apparatus")
        manifest = dict(schema="cybersand.megaflora-performance.portable-native.v1",
                        builds={}, binaries={}, source_inputs=sources)
        for role in ("control", "candidate"):
            path = root / (role + ".exe"); path.write_bytes(b"synthetic identity, never executed")
            inputs = {"native/src/world.cpp": "0" * 64}
            sources[role] = dict(commit="a" * 40, tree="b" * 40, dirty=False, inputs=inputs,
                native_inputs_sha256=hashlib.sha256(json.dumps(inputs, sort_keys=True).encode()).hexdigest())
            manifest["binaries"][role] = dict(file=path.name, sha256=timing.compare.digest(path))
            manifest["builds"][role] = dict(binary_sha256=timing.compare.digest(path),
                compiler="same MSVC", flags=["/O2", "/MT"], sanitizers=False, source=deepcopy(sources[role]),
                static_msvc_runtime=True, apparatus_sha256="same apparatus")
        timing.compare.write(root / "manifest.json", manifest)
        timing.load_bundle(root)
        return manifest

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
            manifest = self.bundle(root)
            manifest["builds"]["candidate"]["flags"] = ["/O2", "/MD"]
            timing.compare.write(root / "manifest.json", manifest)
            with self.assertRaisesRegex(ValueError, "runtime/apparatus custody"):
                timing.load_bundle(root)

    def test_source_label_cannot_be_changed_without_matching_build_receipt(self):
        with tempfile.TemporaryDirectory(prefix="native-source-custody-") as temporary:
            root = Path(temporary); manifest = self.bundle(root)
            manifest["source_inputs"]["candidate"]["commit"] = "f" * 40
            timing.compare.write(root / "manifest.json", manifest)
            with self.assertRaisesRegex(ValueError, "build/source custody"):
                timing.load_bundle(root)

    def test_input_inventory_cannot_be_replaced_in_both_receipts(self):
        with tempfile.TemporaryDirectory(prefix="native-input-custody-") as temporary:
            root = Path(temporary); manifest = self.bundle(root)
            for source in (manifest["source_inputs"]["candidate"], manifest["builds"]["candidate"]["source"]):
                source["inputs"]["native/src/world.cpp"] = "f" * 64
            timing.compare.write(root / "manifest.json", manifest)
            with self.assertRaisesRegex(ValueError, "input inventory"):
                timing.load_bundle(root)

    def test_apparatus_identity_must_match_source_receipt(self):
        with tempfile.TemporaryDirectory(prefix="native-apparatus-custody-") as temporary:
            root = Path(temporary); manifest = self.bundle(root)
            manifest["source_inputs"]["apparatus_sha256"] = "different apparatus"
            timing.compare.write(root / "manifest.json", manifest)
            with self.assertRaisesRegex(ValueError, "apparatus differs"):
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
