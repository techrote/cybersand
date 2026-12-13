#!/usr/bin/env python3
"""Sealed cumulative evaluator and execution-protocol unit checks.

Synthetic protocol fixtures verify refusal and command plumbing only. Actual
Godot, launcher and drawn-frame execution belongs to the independent Windows job.
"""
import argparse
import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import package_mainline_convergence as mainline
import package_production_convergence as predecessor
import test_production_evaluator as retained_tests
from test_mainline_runtime_publication import SUCCESS_LOGS

package = mainline.package
engine = package.publication.engine


def seal_native_view_fixture(root, manifest, source):
    """Synthetic custody values only; this function never executes a runtime."""
    runtime = root / engine.RUNTIMES["windows"]
    full = {"schema_version": 1, "platform": "windows", "status": "validated-development-runtime",
        "source_commit": source, "build_commit": source, "source_tree": "b" * 40,
        "artifact": engine.RUNTIMES["windows"], "sha256": package.sha(runtime),
        "size": runtime.stat().st_size, "toolchain": "synthetic protocol fixture only",
        "source_inputs": {"native/src/world.cpp": "c" * 64},
        "build_inputs": {"godot/scripts/example.gd": "d" * 64}, "validation_sha256": "e" * 64}
    raw = mainline.publication.canonical_bytes(full)
    (root / mainline.PUBLICATION_ORIGINAL).write_bytes(raw)
    target = root / engine.MANIFESTS["windows"]
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(mainline.publication.canonical_bytes(
        mainline.publication.make_native_publication_view(raw)))
    manifest.update(source_commit=source, runtime_publication_view=mainline.publication_record(root),
                    files_sha256=package.files(root))


class CumulativeFixtureMixin:
    def setUp(self):
        # Re-execute the retained tampering/source/receipt tests with the complete
        # cumulative profile, leaving their assertions and original tests intact.
        for name, value in (("package", package), ("engine", engine), ("SUCCESS_LOGS", SUCCESS_LOGS)):
            patcher = mock.patch.object(retained_tests, name, value)
            patcher.start()
            self.addCleanup(patcher.stop)
        super().setUp()


class PayloadTests(CumulativeFixtureMixin, retained_tests.PayloadTests):
    def setUp(self):
        super().setUp()
        self.manifest["mission"] = package.MISSION
        seal_native_view_fixture(self.root, self.manifest, "a" * 40)
        retained_tests.dump(self.path, self.manifest)
        self.seal = package.sha(self.path)


    def test_resealed_native_view_cannot_change_original_full_custody(self):
        path = self.root / engine.MANIFESTS["windows"]
        view = json.loads(path.read_bytes())
        view["full_build_custody"]["manifest"]["build_inputs"]["godot/scripts/example.gd"] = "f" * 64
        path.write_bytes(mainline.publication.canonical_bytes(view))
        changed = dict(self.manifest, files_sha256=package.files(self.root),
                       runtime_publication_view=mainline.publication_record(self.root))
        retained_tests.dump(self.path, changed)
        with self.assertRaises(ValueError):
            package.verify(self.root)


class RuntimeEvidenceTests(CumulativeFixtureMixin, retained_tests.RuntimeEvidenceTests):
    def setUp(self):
        super().setUp()
        self.manifest["validation_output"] = "mainline-convergence-runtime-windows-1234-1/validation.json"
        self.manifest_path.write_bytes(mainline.publication.canonical_bytes(self.manifest))


class IndependentExecutionProtocol(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.payload = self.root / "fresh extracted package with spaces"
        self.payload.mkdir()
        runtime = self.payload / engine.RUNTIMES["windows"]
        runtime.parent.mkdir(parents=True)
        runtime.write_bytes(b"unit-fixture-not-a-native-runtime")
        (self.payload / "Open Workbench.cmd").write_text("unit-fixture-not-executed\n")
        self.source = "a" * 40
        self.manifest = {"mission": package.MISSION, "owner_acceptance": "HOLD", "launcher": "Open Workbench.cmd",
            "source_commit": self.source, "native_sha256": package.sha(runtime), "files_sha256": package.files(self.payload)}
        seal_native_view_fixture(self.payload, self.manifest, self.source)
        retained_tests.dump(self.payload / "candidate-manifest.json", self.manifest)
        self.output = self.root / "execution evidence"
        self.observed = []

    def simulate_child(self, godot, case, output, role, **kwargs):
        underlying = package.publication._runner
        self.observed.append({"case": case, "cwd": underlying.ROOT,
                              "command": underlying.case_command(godot, case), "kwargs": kwargs})
        if case.name.startswith("launcher"):
            text = "SHARED_WORKBENCH_LAUNCH_READY\n"
        elif case.name.startswith("test_workbench_canvas"):
            text = "WORKBENCH_CANVAS 10 checks, 0 failures\n"
        else:
            text = SUCCESS_LOGS.get(case.name, "unit fixture import\n")
        (output / (case.name + ".log")).write_text(text)
        if case.name == "test_workbench_canvas_graphical" and self.capture:
            Path(kwargs["env"]["CYBERSAND_WORKBENCH_CAPTURE"]).write_bytes(b"\x89PNG\r\n\x1a\n" + b"fixture" * 200)
        return {"name": case.name, "status": "passed", "returncode": 0, "skip_messages": [],
                "user_data_isolation": {"directory": "synthetic-only"}}, False

    def run_protocol(self, *, capture=True, phase="all"):
        self.capture = capture
        with mock.patch.object(package.sys, "platform", "win32"), \
             mock.patch.object(package.subprocess, "check_output", return_value=self.source + "\n"), \
             mock.patch.object(engine.runner, "run_case", side_effect=self.simulate_child):
            package.qualify(argparse.Namespace(package=self.payload, output=self.output, phase=phase))

    def test_profiles_and_owner_defaults_remain_separate(self):
        self.assertEqual(predecessor.MISSION, "PRODUCTION-CONVERGENCE-CLOSEOUT-001")
        self.assertFalse(predecessor.QUALIFY_GRAPHICAL)
        self.assertTrue(package.QUALIFY_GRAPHICAL)
        self.assertTrue(package.REQUIRE_SPACE_PATH)
        self.assertFalse(predecessor.COMPLETE_COMPLEX_PROCESS_BUDGET)
        self.assertTrue(package.COMPLETE_COMPLEX_PROCESS_BUDGET)
        policy = engine.runner.execution_policy
        self.assertEqual(predecessor.complex_case_seconds(policy), policy.watchdog_seconds("complex_fixture_seconds"))
        self.assertEqual(package.complex_case_seconds(policy), policy.complex_process_seconds())
        self.assertIsNot(package, predecessor)

    def test_complete_protocol_uses_shipped_launchers_from_unrelated_cwd(self):
        ordinary_root = package.publication._runner.ROOT
        self.run_protocol()
        report = json.loads((self.output / "qualification.json").read_text())
        self.assertEqual(report["status"], "passed")
        self.assertEqual(report["owner_acceptance"], "HOLD")
        self.assertTrue(report["payload_unchanged"])
        self.assertIn("drawn_frame_sha256", report)
        self.assertEqual(len(self.observed), 7)
        for row in self.observed:
            if row["case"].name in {"test_wave_flow", "test_workbench_canvas", "test_workbench_wave", "test_workbench_canvas_graphical"}:
                self.assertEqual(row["case"].timeout, engine.runner.execution_policy.complex_process_seconds())
        graphical = next(row for row in self.observed if row["case"].name == "test_workbench_canvas_graphical")
        self.assertTrue(graphical["case"].requires_display)
        self.assertIn("--rendering-method", graphical["command"])
        self.assertIn("gl_compatibility", graphical["command"])
        self.assertIn("opengl3_angle", graphical["command"])
        self.assertNotIn("--headless", graphical["command"])
        launchers = [row for row in self.observed if row["case"].name.startswith("launcher")]
        self.assertEqual(len(launchers), 2)
        for row in launchers:
            self.assertFalse(row["cwd"].is_relative_to(self.payload))
            self.assertNotEqual(row["cwd"], self.output / "test-source")
            self.assertEqual(row["command"][:4], ["cmd.exe", "/d", "/c", "call"])
            self.assertEqual(row["command"][4], str(self.payload / "Open Workbench.cmd"))
        self.assertEqual([row["command"][-1] for row in launchers], ["--headless", "--graphical-smoke"])
        self.assertEqual(package.publication._runner.ROOT, ordinary_root)
        self.assertEqual(package.verify(self.payload), self.manifest)

    def test_missing_drawn_frame_fails_and_restores_runner(self):
        ordinary_root = package.publication._runner.ROOT
        ordinary_command = package.publication._runner.case_command
        with self.assertRaisesRegex(RuntimeError, "drawn-frame capture"):
            self.run_protocol(capture=False)
        report = json.loads((self.output / "qualification.json").read_text())
        self.assertEqual(report["status"], "failed")
        self.assertNotIn("payload_unchanged", report)
        self.assertEqual(package.publication._runner.ROOT, ordinary_root)
        self.assertIs(package.publication._runner.case_command, ordinary_command)

    def test_graphical_phase_requires_both_rendered_case_and_shipped_launcher(self):
        self.run_protocol(phase="graphical")
        report = json.loads((self.output / "qualification.json").read_text())
        self.assertEqual(report["execution_phase"], "graphical")
        self.assertEqual(report["required_case_names"], ["import", "test_workbench_canvas_graphical", "launcher_graphical"])
        self.assertEqual([row["name"] for row in report["cases"]], report["required_case_names"])
        self.assertIn("drawn_frame_sha256", report)
        self.assertLessEqual(report["complete_budget_seconds"], 360 * 60)

    def test_headless_phase_does_not_claim_completed_graphical_execution(self):
        self.run_protocol(phase="headless")
        report = json.loads((self.output / "qualification.json").read_text())
        self.assertEqual(report["execution_phase"], "headless")
        self.assertEqual(len(report["cases"]), 5)
        self.assertTrue(report["graphical_required"])
        self.assertNotIn("drawn_frame_sha256", report)
        self.assertLessEqual(report["complete_budget_seconds"], 360 * 60)

    def test_a_convenient_path_without_spaces_cannot_substitute_for_extraction_test(self):
        target = self.root / "without-spaces"
        self.payload.rename(target)
        self.payload = target
        with self.assertRaisesRegex(RuntimeError, "path containing spaces"):
            self.run_protocol()
        self.assertEqual(self.observed, [])

    def test_delivered_launcher_binds_source_mission_and_absolute_script(self):
        import package_explore001_candidate as desktop
        environment = dict(os.environ)
        with mock.patch.object(desktop, "committed_archive", return_value=b"fixture"), \
             mock.patch.object(desktop, "stage_project_archive"):
            package.stage_workbench_launcher(self.root, "unused.exe", self.source, None)
        launcher = (self.root / "Open Workbench.cmd").read_text()
        self.assertIn('-File "%~dp0tools\\acceptance\\production_convergence_owner.ps1"', launcher)
        self.assertIn('-PackageRoot "%~dp0."', launcher)
        self.assertIn("-ExpectedSource " + self.source + " -ExpectedMission MAINLINE-CONVERGENCE-002", launcher)
        self.assertIn("-GraphicalSmoke", launcher)
        self.assertEqual((self.root / "Open Workbench.cmd").read_bytes(), (self.root / "Verify and Open Workbench.cmd").read_bytes())
        self.assertEqual(dict(os.environ), environment)


if __name__ == "__main__":
    unittest.main()
