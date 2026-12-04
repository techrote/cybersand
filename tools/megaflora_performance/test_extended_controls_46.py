#!/usr/bin/env python3
"""Focused refusal tests for the separate frozen-S high-worker observation."""
import copy
from pathlib import Path
import unittest
from unittest.mock import patch
import compare
import extended_controls_46 as protocol
import extended_controls_46_review as review


class RegisteredSupplement(unittest.TestCase):
    def test_only_registered_workers_and_one_block(self):
        for workers in ([4], [6], [4, 6]):
            row = protocol.registration(workers, 1)
            self.assertEqual(row["workers"], workers)
            self.assertEqual(row["candidate_source"], protocol.SOURCE)
            self.assertEqual((row["original_native_budget_seconds"], row["candidate_feasibility_native_seconds"],
                row["supplementary_native_budget_seconds"], row["wall_watchdog_seconds"]), (600, 600, 3600, 4200))
            self.assertFalse(row["original_requirement_changed"])
            self.assertFalse(row["frozen_original_controller_changed"])
        for workers in ([1], [2], [8], [6, 4], [4, 4], [True], []):
            with self.assertRaises(ValueError): protocol.registration(workers, 1)
        for blocks in (True, 0, 2):
            with self.assertRaises(ValueError): protocol.registration([4], blocks)

    def test_completed_candidate_over600_is_failure(self):
        self.assertEqual(protocol.disposition(True, False), "FAIL-CANDIDATE-600-SECOND-FEASIBILITY")
        self.assertTrue(protocol.disposition(False, False).startswith("INCOMPLETE"))
        self.assertTrue(protocol.disposition(True, True).startswith("PASS-SUPPLEMENT"))

    def test_incomplete_control_cannot_hide_observed_candidate_over600(self):
        self.assertEqual(protocol.disposition(False, False, True), "FAIL-CANDIDATE-600-SECOND-FEASIBILITY")
        self.assertEqual(protocol.disposition(False, False, False), "INCOMPLETE-SUPPLEMENT-ORIGINAL-CENSORING-RETAINED")

    def test_native_output_is_bound_to_exact_abba_row(self):
        command=["/producer/evidence/build/candidate/extended-controls", "/producer/evidence/runs/w4/1-candidate", protocol.SOURCE, "4"]
        review.verify_output_directory(command, 4, 1, "candidate")
        for destination in ("/other/evidence/runs/w4/1-candidate", "/producer/evidence/runs/w6/1-candidate", "/producer/evidence/runs/w4/2-candidate", "/producer/evidence/runs/w4/1-control"):
            altered=[command[0], destination, *command[2:]]
            with self.assertRaises(ValueError): review.verify_output_directory(altered, 4, 1, "candidate")

    def test_exact_adapter_changes_only_registered_boundary(self):
        old = (compare.ROOT / protocol.ORIGINAL_ADAPTER).read_bytes()
        self.assertEqual(protocol.adapter_from_original(old), (compare.ROOT / protocol.APPARATUS).read_bytes())
        self.assertIn(b"o.seconds=3600;o.captures=false;", old)
        self.assertIn(b"return run(o,*found)?0:2;", protocol.adapter_from_original(old))
        with self.assertRaises(ValueError): protocol.adapter_from_original(old.replace(b"o.workers==1||o.workers==2", b"true"))

    def test_real_q_r_s_native_and_measurement_bridge(self):
        proof = protocol.frozen_equivalence(compare.ROOT)
        self.assertEqual(proof["status"], "passed")
        self.assertEqual(len(proof["measurement_inputs_sha256"]), 12)
        self.assertEqual(len(set(proof["native_trees"].values())), 1)
        self.assertEqual(set(proof["execution_jobs_sha256"]), {"matched-timing", "extended-controls"})

    def test_changed_new_adapter_refuses_bridge(self):
        original = Path.read_bytes
        def altered(path):
            raw = original(path)
            return raw.replace(b"o.seconds=3600", b"o.seconds=7200") if path == compare.ROOT / protocol.APPARATUS else raw
        with patch.object(Path, "read_bytes", altered), self.assertRaises(ValueError):
            protocol.frozen_equivalence(compare.ROOT)

    def test_changed_loaded_measurement_helper_refuses_bridge(self):
        original = Path.read_bytes
        def altered(path):
            raw = original(path)
            return raw + b"\n# drift\n" if path == compare.ROOT / "tools/megaflora_performance/science_review.py" else raw
        with patch.object(Path, "read_bytes", altered), self.assertRaises(ValueError):
            protocol.frozen_equivalence(compare.ROOT)

    def test_complete_loaded_input_population(self):
        paths = protocol.execution_paths()
        self.assertEqual(len(paths), 17)
        self.assertEqual(len(set(paths)), 17)
        self.assertTrue(set(protocol.MEASUREMENT_INPUTS).issubset(paths))

    def build(self):
        flags=compare.compiler_flags(False, False, [])
        objects=["/retained/"+core+".o" for core in compare.CORE]
        commands=[["/usr/bin/g++-13", *flags, "-c", "native/src/"+core+".cpp", "-o", obj]
                  for core,obj in zip(compare.CORE,objects)]
        commands.append(["/usr/bin/g++-13", *flags, protocol.APPARATUS.as_posix(), *objects, "-o", "/retained/extended-controls"])
        return dict(flags=flags,processes=[dict(command=command) for command in commands])

    def test_actual_build_commands_are_exact(self):
        review.verify_build_commands(self.build())

    def test_substituted_compile_input_refused(self):
        build=self.build();command=build["processes"][0]["command"]
        command[command.index("native/src/world.cpp")]="other-world.cpp"
        with self.assertRaises(ValueError): review.verify_build_commands(build)

    def test_omitted_object_and_changed_adapter_refused(self):
        for mutation in ("object", "adapter"):
            build=self.build();command=build["processes"][-1]["command"]
            if mutation=="object": command.remove("/retained/world.o")
            else: command[command.index(protocol.APPARATUS.as_posix())]="other.cpp"
            with self.assertRaises(ValueError): review.verify_build_commands(build)


if __name__ == "__main__": unittest.main()
