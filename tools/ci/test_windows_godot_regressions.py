#!/usr/bin/env python3
"""Regression checks for the retained-runtime Windows execution gate."""

from contextlib import redirect_stdout
from collections import Counter
import hashlib
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import zipfile
from unittest import mock

import run_windows_godot_regressions as subject


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def pointer(data: bytes) -> bytes:
    return ("version https://git-lfs.github.com/spec/v1\n"
            f"oid sha256:{digest(data)}\nsize {len(data)}\n").encode()


class SourceDriftTests(unittest.TestCase):
    IMPORT_DESCRIPTORS = (
        "godot/addons/godot-rapier2d/Radial2D.svg.import",
        "godot/addons/godot-rapier2d/icons/Fluid2D.svg.import",
        "godot/addons/godot-rapier2d/icons/StateManager2D.svg.import",
        "godot/addons/godot-rapier2d/logo_square_2d.png.import",
    )

    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        subprocess.run(["git", "init", "--quiet", str(self.root)], check=True, capture_output=True)

    def track_inputs(self, files: dict[str, bytes]) -> None:
        for relative, data in files.items():
            path = self.root / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
        subprocess.run(["git", "-C", str(self.root), "add", "--", *files],
                       check=True, capture_output=True)

    def test_declared_import_line_endings_are_normalized(self):
        original = b'[remap]\r\n\r\nimporter="texture"\r\n'
        normalized = original.replace(b"\r\n", b"\n")
        self.track_inputs({relative: original for relative in self.IMPORT_DESCRIPTORS})
        before = subject.tested_inputs(self.root)
        self.assertEqual(before, {relative: digest(normalized) for relative in self.IMPORT_DESCRIPTORS})
        for relative in self.IMPORT_DESCRIPTORS:
            (self.root / relative).write_bytes(normalized)
        self.assertEqual(before, subject.tested_inputs(self.root))

    def test_declared_import_content_changes_are_drift(self):
        original = b'[remap]\r\n\r\nimporter="texture"\r\n'
        self.track_inputs({relative: original for relative in self.IMPORT_DESCRIPTORS})
        before = subject.tested_inputs(self.root)
        for relative in self.IMPORT_DESCRIPTORS:
            with self.subTest(path=relative):
                path = self.root / relative
                path.write_bytes(b'[remap]\n\nimporter="font"\n')
                after = subject.tested_inputs(self.root)
                self.assertEqual({name for name in before if before[name] != after[name]}, {relative})
                path.write_bytes(original)

    def test_binary_inputs_have_raw_hashes_and_detect_byte_changes(self):
        files = {
            subject.NATIVE: b"MZ\x00native\r\npayload",
            subject.RAPIER: b"MZ\x00rapier\r\npayload",
            "godot/addons/godot-rapier2d/logo_square_2d.png": b"\x89PNG\r\n\x1a\npayload",
        }
        self.track_inputs(files)
        before = subject.tested_inputs(self.root)
        for relative, original in files.items():
            with self.subTest(path=relative):
                self.assertEqual(before[relative], digest(original))
                changed = original.replace(b"\r\n", b"\n")
                path = self.root / relative
                path.write_bytes(changed)
                after = subject.tested_inputs(self.root)
                self.assertEqual(after[relative], digest(changed))
                self.assertEqual({name for name in before if before[name] != after[name]}, {relative})
                path.write_bytes(original)

    def test_other_tracked_text_is_byte_exact(self):
        original = b"first line\r\nsecond line\r\n"
        paths = (
            "native/src/world.cpp",
            "godot/scripts/world.gd",
            "godot/addons/godot-rapier2d/unknown.svg.import",
            "godot/addons/other/Radial2D.svg.import",
        )
        self.track_inputs({relative: original for relative in paths})
        before = subject.tested_inputs(self.root)
        for relative in paths:
            with self.subTest(path=relative):
                self.assertEqual(before[relative], digest(original))
                path = self.root / relative
                changed = original.replace(b"\r\n", b"\n")
                path.write_bytes(changed)
                after = subject.tested_inputs(self.root)
                self.assertEqual(after[relative], digest(changed))
                self.assertEqual({name for name in before if before[name] != after[name]}, {relative})
                path.write_bytes(original)

    def test_both_platforms_retain_authoring_inputs_and_detect_mutation(self):
        files = {
            "tools/material_catalogue/lab.py": b"candidate_compiler = 1\n",
            "tools/material_catalogue/lab_native_probe.cpp": b"int main() { return 0; }\n",
            "tools/ci/run_art_local_close.py": b"fixture_response = 1\n",
            "tools/ci/_architecture_campaign_context.py": b"registered_context = 1\n",
            "materials/catalogue/catalogue.json": b'{"registry_size": 132}\n',
            "materials/catalogue/fixtures/powder.json": b'{"target_id": 132}\n',
        }
        self.track_inputs({**files, "unrelated.txt": b"outside source scope\n"})
        (self.root / "tools/material_catalogue/untracked.log").write_bytes(b"not source")
        for runner in (subject, subject.runner):
            with self.subTest(platform=runner.__name__):
                before = runner.tested_inputs(self.root)
                self.assertEqual(before, {path: digest(data) for path, data in files.items()})
                for relative, original in files.items():
                    with self.subTest(path=relative):
                        path = self.root / relative
                        path.write_bytes(original + b"changed\n")
                        after = runner.tested_inputs(self.root)
                        self.assertEqual({name for name in before if before[name] != after[name]}, {relative})
                        path.write_bytes(original)

    def test_missing_tracked_authoring_input_cannot_disappear_from_inventory(self):
        relative = "tools/material_catalogue/lab.py"
        self.track_inputs({relative: b"source\n"})
        (self.root / relative).unlink()
        for runner in (subject, subject.runner):
            with self.subTest(platform=runner.__name__), self.assertRaises(FileNotFoundError):
                runner.tested_inputs(self.root)


class RetainedRuntimeTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        files = {
            "native/include/cybersand/world.hpp": b"header\n",
            "native/src/world.cpp": b"implementation\n",
            "godot/native_extension/bridge.cpp": b"bridge\n",
            "native/experiments/terramechanics/soil.cpp": b"soil\n",
            "tools/objectshard_m5/native_debris/debris.hpp": b"debris\n",
            subject.NATIVE: b"MZ-native-fixture",
            subject.RAPIER: b"MZ-rapier-fixture",
            "godot/third_party/rapier2d.lock.json": b"{}\n",
        }
        for relative, data in files.items():
            path = self.root / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
        self.manifest = {
            "schema_version": 1, "artifact": subject.NATIVE,
            "source_commit": "a" * 40, "build_commit": "b" * 40,
            "sha256": digest(files[subject.NATIVE]), "size": len(files[subject.NATIVE]),
            "source_inputs": {relative: digest(data) for relative, data in files.items()
                              if relative.endswith((".hpp", ".cpp"))},
        }
        self.committed = {subject.NATIVE: pointer(files[subject.NATIVE]),
                          subject.RAPIER: pointer(files[subject.RAPIER])}
        self.save_manifest()
        patcher = mock.patch.object(subject, "RAPIER_SHA256", digest(files[subject.RAPIER]))
        patcher.start()
        self.addCleanup(patcher.stop)
        patcher = mock.patch.object(subject, "git", side_effect=lambda _root, _show, spec: self.committed[spec.removeprefix("HEAD:")])
        patcher.start()
        self.addCleanup(patcher.stop)

    def save_manifest(self):
        data = (json.dumps(self.manifest) + "\n").encode()
        (self.root / subject.PROVENANCE).write_bytes(data)
        self.committed[subject.PROVENANCE] = data

    def test_exact_retained_bytes_and_all_native_inputs_are_accepted(self):
        identity = subject.verify_retained_runtime(self.root)
        self.assertEqual(identity["runtime_source_commit"], "a" * 40)
        self.assertEqual(identity["cybersand_runtime"]["sha256"], self.manifest["sha256"])
        self.assertEqual(len(identity["native_source_inputs"]), 5)
        self.assertEqual(set(identity["native_source_inputs"]), subject.native_input_paths(self.root))

    def test_verified_candidate_requires_the_installed_candidate_bytes(self):
        # The right artifact cannot bless an unchanged retained installed DLL.
        directory = self.root / "candidate"
        directory.mkdir()
        data = b"MZ-source-built-candidate"
        manifest = {**self.manifest, "sha256": digest(data), "size": len(data)}
        (directory / "candidate-provenance.json").write_text(json.dumps(manifest), encoding="utf-8")
        with mock.patch("native_candidate_identity.verify", return_value=manifest) as verify:
            with self.assertRaisesRegex(RuntimeError, "Materialized Windows runtime"):
                subject.verify_retained_runtime(self.root, native_candidate=directory)
            (self.root / subject.NATIVE).write_bytes(data)
            result = subject.verify_retained_runtime(self.root, native_candidate=directory)
            self.assertEqual(result["cybersand_runtime"]["sha256"], digest(data))
            self.assertEqual(result["runtime_provenance"]["path"], "source-built-candidate-provenance.json")
            verify.assert_called_with(self.root, directory)

    def test_pointer_and_modified_runtime_cannot_pass(self):
        for data in (self.committed[subject.NATIVE], b"MZ-replaced-fixture"):
            with self.subTest(data=data):
                (self.root / subject.NATIVE).write_bytes(data)
                with self.assertRaisesRegex(RuntimeError, "Materialized Windows runtime"):
                    subject.verify_retained_runtime(self.root)

    def test_lfs_matching_dll_still_must_match_provenance(self):
        replacement = b"MZ-new-runtime"
        self.committed[subject.NATIVE] = pointer(replacement)
        (self.root / subject.NATIVE).write_bytes(replacement)
        with self.assertRaisesRegex(RuntimeError, "differs from its runtime provenance"):
            subject.verify_retained_runtime(self.root)

    def test_changed_native_input_requires_rebuild(self):
        (self.root / "native/src/world.cpp").write_bytes(b"changed implementation\n")
        with self.assertRaisesRegex(RuntimeError, "requires rebuild for source input"):
            subject.verify_retained_runtime(self.root)

    def test_new_native_header_cannot_escape_manifest_coverage(self):
        (self.root / "native/src/new.hpp").write_bytes(b"new build input\n")
        with self.assertRaisesRegex(RuntimeError, "every current native source/header"):
            subject.verify_retained_runtime(self.root)

    def test_removing_manifest_input_cannot_bypass_stale_source_check(self):
        self.manifest["source_inputs"].pop("native/src/world.cpp")
        self.save_manifest()
        with self.assertRaisesRegex(RuntimeError, "every current native source/header"):
            subject.verify_retained_runtime(self.root)

    def test_experimental_source_domains_require_exact_coverage_and_hashes(self):
        for relative in ("native/experiments/terramechanics/soil.cpp",
                         "tools/objectshard_m5/native_debris/debris.hpp"):
            with self.subTest(relative=relative):
                expected = self.manifest["source_inputs"].pop(relative)
                self.save_manifest()
                with self.assertRaisesRegex(RuntimeError, "every current native source/header"):
                    subject.verify_retained_runtime(self.root)
                self.manifest["source_inputs"][relative] = expected
                self.save_manifest()
                path = self.root / relative
                original = path.read_bytes()
                path.write_bytes(original + b"changed")
                with self.assertRaisesRegex(RuntimeError, "requires rebuild for source input"):
                    subject.verify_retained_runtime(self.root)
                path.write_bytes(original)

    def test_arbitrary_additional_manifest_source_is_refused(self):
        relative = "outside/irrelevant.cpp"
        path = self.root / relative
        path.parent.mkdir()
        path.write_bytes(b"not a registered build input")
        self.manifest["source_inputs"][relative] = digest(path.read_bytes())
        self.save_manifest()
        with self.assertRaisesRegex(RuntimeError, "every current native source/header"):
            subject.verify_retained_runtime(self.root)

    def test_working_provenance_edit_is_rejected(self):
        (self.root / subject.PROVENANCE).write_bytes(b"{}\n")
        with self.assertRaisesRegex(RuntimeError, "provenance differs from the tested Git commit"):
            subject.verify_retained_runtime(self.root)

    def test_rapier_lfs_identity_does_not_replace_the_selected_pin(self):
        replacement = b"MZ-different-rapier"
        self.committed[subject.RAPIER] = pointer(replacement)
        (self.root / subject.RAPIER).write_bytes(replacement)
        with self.assertRaisesRegex(RuntimeError, "pinned selected runtime"):
            subject.verify_retained_runtime(self.root)

    def test_selected_rapier_build_input_drift_fails_preflight(self):
        with mock.patch("check_repository.verify_rapier_overrides", return_value=["changed patch input"]):
            with self.assertRaisesRegex(RuntimeError, "Selected Rapier runtime provenance failed"):
                subject.verify_retained_runtime(self.root)


class ExecutionTests(unittest.TestCase):
    def execute_fixture(self, import_message: str = "imported",
                        *, shard_count: int = 1, shard_index: int = 0) -> dict:
        cases = [
            subject.runner.Case("zero_exit_error", (), 5, 1),
            subject.runner.Case("new_visual_render", (), 5, 1, True),
            subject.runner.Case("zero_exit_skip", (), 5, 1),
            subject.runner.Case("later_case", (), 5, 1),
        ]
        messages = {"import": import_message, "zero_exit_error": "SCRIPT ERROR: failure",
                    "zero_exit_skip": "SKIP: unavailable oracle", "later_case": "12 assertions passed"}
        report = {"results": [], "log_sha256": {}, "completed": False, "status": "running"}
        with tempfile.TemporaryDirectory() as directory, redirect_stdout(io.StringIO()):
            output = Path(directory)
            with mock.patch.object(subject.runner, "case_command", side_effect=lambda _godot, case: [sys.executable, "-c", f"print({messages[case.name]!r})"]):
                subject.execute_cases("fixture", output, report, cases,
                                      shard_count=shard_count, shard_index=shard_index)
            for record in report["results"]:
                self.assertEqual(report["log_sha256"][record["log"]], digest((output / record["log"]).read_bytes()))
                self.assertEqual(record["command"][0], sys.executable)
        return report

    def test_real_children_keep_going_without_passing_errors_or_skips(self):
        report = self.execute_fixture()
        self.assertTrue(report["completed"])
        self.assertEqual(report["status"], "failed")
        self.assertEqual(report["out_of_scope_graphical_cases"], ["new_visual_render"])
        self.assertEqual(report["assigned_cases"], ["zero_exit_error", "zero_exit_skip", "later_case"])
        self.assertEqual([item["name"] for item in report["results"]], ["import", "zero_exit_error", "zero_exit_skip", "later_case"])
        self.assertEqual([item["status"] for item in report["results"]], ["passed", "failed", "skipped", "passed"])
        self.assertEqual(report["executed_case_count"], 3)
        self.assertEqual([item["timeout_seconds"] for item in report["results"]], [subject.execution_policy.watchdog_seconds("godot_import_seconds"), 5, 5, 5])

    def test_failed_import_records_incomplete_suite(self):
        report = self.execute_fixture("ERROR: import failure")
        self.assertFalse(report["completed"])
        self.assertEqual(report["status"], "failed")
        self.assertEqual([item["name"] for item in report["results"]], ["import"])
        self.assertEqual(report["executed_case_count"], 0)

    def test_aggregate_deadline_preserves_original_allowance_and_remaining_inventory(self):
        cases = [subject.runner.Case("slow", (), 3940, 100), subject.runner.Case("unstarted", (), 1200, 15)]
        report = {"results": [], "log_sha256": {}, "completed": False, "status": "running"}
        budget = mock.Mock()
        budget.metadata.return_value = {"execution_seconds": 6000}
        budget.admission.side_effect = [{"admitted": True}, {"admitted": True},
            {"admitted": False, "remaining_seconds": 100, "required_seconds": 2640}]
        with tempfile.TemporaryDirectory() as directory, redirect_stdout(io.StringIO()):
            output = Path(directory)
            commands = []
            def command(_godot, case):
                commands.append((case.name, case.timeout))
                initial = json.loads((output / "windows-execution.json").read_text())
                self.assertEqual(initial["assigned_cases"], ["slow", "unstarted"])
                self.assertFalse(initial["completed"])
                return [sys.executable, "-c", "print('real control passed')"]
            with mock.patch.object(subject.runner, "case_command", side_effect=command):
                subject.execute_cases("unused", output, report, cases, budget=budget)
            retained = json.loads((output / "windows-execution.json").read_text())
        self.assertEqual(commands, [("import", 1200), ("slow", 3940)])
        self.assertEqual(retained["incomplete_cases"], ["unstarted"])
        self.assertFalse(retained["completed"])
        self.assertEqual(retained["status"], "failed")
        self.assertEqual(retained["executed_case_count"], 1)

    def test_two_windows_shards_partition_all_applicable_cases_once(self):
        a = self.execute_fixture(shard_count=2, shard_index=0)
        b = self.execute_fixture(shard_count=2, shard_index=1)
        for i, report in enumerate((a, b)):
            self.assertEqual((report["shard_count"], report["shard_index"]), (2, i))
            self.assertEqual(report["applicable_case_count"], 3)
            self.assertEqual(report["applicable_cases"],
                             ["zero_exit_error", "zero_exit_skip", "later_case"])
            self.assertEqual(report["out_of_scope_graphical_cases"], ["new_visual_render"])
            self.assertEqual(report["executed_case_count"], len(report["assigned_cases"]))
            self.assertTrue(report["completed"])
        combined = a["assigned_cases"] + b["assigned_cases"]
        self.assertEqual(Counter(combined), Counter(a["applicable_cases"]))
        self.assertEqual(len(set(combined)), len(combined))

    def test_invalid_windows_shards_refuse_before_import_or_test(self):
        cases = [subject.runner.Case("ordinary", (), 5, 1)]
        for count, index in ((0, 0), (1, -1), (1, 1), (2, 2)):
            with self.subTest(shard_count=count, shard_index=index):
                with tempfile.TemporaryDirectory() as directory:
                    with self.assertRaisesRegex(ValueError, "shard index/count"):
                        subject.execute_cases("unused", Path(directory),
                                              {"results": [], "log_sha256": {}},
                                              cases, shard_count=count, shard_index=index)

    def test_bad_archive_is_rejected_before_execution(self):
        with tempfile.TemporaryDirectory() as directory:
            archive = Path(directory) / "godot.zip"
            archive.write_bytes(b"not the official archive")
            with self.assertRaisesRegex(RuntimeError, "archive SHA-512 mismatch"):
                subject.prepare_godot(archive)

    def test_authenticated_archive_version_probe_isolates_all_owner_profiles(self):
        # Synthetic archive admission plus an actual Python child validates the
        # probe environment; this does not execute or qualify Windows Godot.
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            archive = root / "godot.zip"
            with zipfile.ZipFile(archive, "w") as bundle:
                bundle.writestr("Godot_v4.7-stable_win64_console.exe", b"synthetic console")
                bundle.writestr("Godot_v4.7-stable_win64.exe", b"synthetic engine")
            inherited = {key: str(root / "owner" / key) for key in subject.runner.PROFILE_DIRECTORIES}
            seen = []
            def probe(command, *, text, timeout, env):
                self.assertEqual(command[-1], "--version")
                self.assertGreater(timeout, 0)
                child = subprocess.run([sys.executable, "-c", "import os,pathlib,json; "
                    "keys=('APPDATA','LOCALAPPDATA','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME'); "
                    "[(pathlib.Path(os.environ[k])/'probe').write_text('isolated') for k in keys]; "
                    "print(json.dumps({k:os.environ[k] for k in keys}))"],
                    env=env, capture_output=True, text=True, check=True)
                seen.append(json.loads(child.stdout))
                return subject.GODOT_VERSION + "\n"
            with mock.patch.dict(os.environ, inherited), \
                 mock.patch.object(subject, "GODOT_SHA512", hashlib.sha512(archive.read_bytes()).hexdigest()), \
                 mock.patch.object(subject.subprocess, "check_output", side_effect=probe):
                for _ in range(2):
                    _, record = subject.prepare_godot(archive)
                    self.assertEqual(record["version"], subject.GODOT_VERSION)
            self.assertEqual(len(seen), 2)
            for key in subject.runner.PROFILE_DIRECTORIES:
                self.assertNotEqual(seen[0][key], seen[1][key])
                self.assertTrue(all(row[key] != inherited[key] and not Path(row[key]).exists() for row in seen))
            self.assertFalse((root / "owner").exists())


class MaterialDomainScopeTests(unittest.TestCase):
    MASK_NAMES = {f"test_palette_material_domain_masks_batch{batch}_render": batch
                  for batch in range(1, 6)}
    NAMES = {"test_presentation_material_domain", "test_palette_material_domain",
             "test_palette_material_domain_render", *MASK_NAMES}

    def test_all_added_populations_are_registered_on_both_platforms(self):
        cases = subject.runner.discover_cases()
        selected = [case for case in cases if case.name in self.NAMES]
        self.assertEqual(Counter(case.name for case in selected), Counter(self.NAMES))
        self.assertTrue(all(subject.runner.architecture_context.windows_applicable(case) for case in selected))
        for case in selected:
            self.assertEqual(case.requires_display, case.name.endswith("_render"))
            self.assertEqual(case.timeout, 1200.0)
            expected = (("--script", "res://tests/test_palette_material_domain_render.gd", "--",
                         "--material-domain-mask-coverage", "--material-domain-mask-batch=" + str(self.MASK_NAMES[case.name]))
                        if case.name in self.MASK_NAMES
                        else ("--script", "res://tests/" + case.name + ".gd"))
            self.assertEqual(case.flags, expected)
        self.assertNotIn("test_palette_material_domain_masks_render", {case.name for case in cases})

    def test_complete_windows_shards_include_new_controls_once_without_opening_other_pixel_scope(self):
        cases = subject.runner.discover_cases()
        unrelated = subject.runner.Case("unregistered_pixel_render", (), 1200, 15, True)
        cases.append(unrelated)
        expected = [case.name for case in cases if subject.runner.architecture_context.windows_applicable(case)]
        combined = []
        for index in range(4):
            report = {}
            assigned = subject.plan_cases(report, cases, shard_count=4, shard_index=index)
            combined.extend(case.name for case in assigned)
            self.assertIn(unrelated.name, report["out_of_scope_graphical_cases"])
            self.assertTrue(self.NAMES.issubset(report["applicable_cases"]))
        self.assertEqual(Counter(combined), Counter(expected))
        self.assertTrue(all(combined.count(name) == 1 for name in self.NAMES))

    def test_registered_pixel_case_selects_actual_windows_angle_and_retains_linux_graphics(self):
        cases = [case for case in subject.runner.discover_cases()
                 if case.name in self.NAMES and case.requires_display]
        self.assertEqual(len(cases), 6)
        for case in cases:
            windows_command = subject.runner.case_command("pinned-godot", case, platform="win32")
            self.assertNotIn("--headless", windows_command)
            self.assertEqual(windows_command[windows_command.index("--rendering-driver") + 1], "opengl3_angle")
            self.assertEqual(windows_command[windows_command.index("--rendering-method") + 1], "gl_compatibility")
            linux_command = subject.runner.case_command("pinned-godot", case, platform="linux")
            self.assertNotIn("--headless", linux_command)
            self.assertIn("x11", linux_command)


class StaticRegionScopeTests(unittest.TestCase):
    SCRIPTS = {
        "test_palette_static_region_cache": "test_palette_static_region_cache.gd",
        "test_palette_static_region_cache_render": "probe_palette_static_region.gd",
        "test_palette_static_region_cache_domain_render": "probe_palette_static_region_domain.gd",
        "test_palette_static_region_prefix": "test_palette_static_region_prefix.gd",
        "test_palette_static_region_prefix_render": "probe_palette_static_region_prefix.gd",
    }
    NAMES = set(SCRIPTS)

    def test_complete_source_and_pixel_populations_are_registered_on_both_platforms(self):
        selected = [case for case in subject.runner.discover_cases() if case.name in self.NAMES]
        self.assertEqual(Counter(case.name for case in selected), Counter(self.NAMES))
        for case in selected:
            self.assertTrue(subject.runner.architecture_context.windows_applicable(case))
            self.assertEqual(case.timeout, 1200.0)
            self.assertEqual(case.requires_display, case.name.endswith("_render"))
            expected = self.SCRIPTS[case.name]
            self.assertEqual(case.flags, ("--script", "res://tests/" + expected))
            self.assertNotIn("--static-region-alpha-smoke", case.flags)

    def test_full_windows_plan_preserves_every_applicable_case_and_each_added_case_once(self):
        cases = subject.runner.discover_cases()
        unrelated = subject.runner.Case("unregistered_region_render", (), 1200, 15, True)
        cases.append(unrelated)
        expected = [case.name for case in cases if subject.runner.architecture_context.windows_applicable(case)]
        combined = []
        for index in range(4):
            report = {}
            combined.extend(case.name for case in subject.plan_cases(report, cases, shard_count=4, shard_index=index))
            self.assertTrue(self.NAMES.issubset(report["applicable_cases"]))
            self.assertIn(unrelated.name, report["out_of_scope_graphical_cases"])
        self.assertEqual(Counter(combined), Counter(expected))
        self.assertTrue(all(combined.count(name) == 1 for name in self.NAMES))

    def test_all_full_pixel_populations_select_windows_angle_and_linux_graphics(self):
        cases = [case for case in subject.runner.discover_cases()
                 if case.name in self.NAMES and case.requires_display]
        self.assertEqual(len(cases), 3)
        for case in cases:
            windows_command = subject.runner.case_command("pinned-godot", case, platform="win32")
            self.assertNotIn("--headless", windows_command)
            self.assertEqual(windows_command[windows_command.index("--rendering-driver") + 1], "opengl3_angle")
            self.assertEqual(windows_command[windows_command.index("--rendering-method") + 1], "gl_compatibility")
            linux_command = subject.runner.case_command("pinned-godot", case, platform="linux")
            self.assertNotIn("--headless", linux_command)
            self.assertIn("x11", linux_command)


class StepMaterialCompletionScopeTests(unittest.TestCase):
    def test_original_wave_and_additional_real_owner_case_keep_both_platform_watchdogs(self):
        names = {"test_workbench_wave", "test_workbench_step_material_completion"}
        selected = [case for case in subject.runner.discover_cases() if case.name in names]
        self.assertEqual(Counter(case.name for case in selected), Counter(names))
        for case in selected:
            self.assertEqual(case.flags, ("--script", "res://tests/" + case.name + ".gd"))
            self.assertEqual(case.timeout, 3940.0 if case.name == "test_workbench_wave" else 1200.0)
            self.assertFalse(case.requires_display)
            self.assertTrue(subject.runner.architecture_context.windows_applicable(case))


class ArchitectureFocusTests(unittest.TestCase):
    def setUp(self):
        self.cases = [
            subject.runner.Case(name, ("--script", "res://tests/" + name + ".gd"),
                                3940 if name == "test_architecture_gameplay" else 1200,
                                15, requires_display=subject.runner._case_requires_display(name))
            for name in subject.ARCHITECTURE_CASES
        ]
        self.other = subject.runner.Case("unrelated", (), 1200, 15)

    def test_current_discovery_preserves_original_component_and_scope(self):
        cases = subject.runner.discover_cases()
        selected = subject.select_architecture_cases(cases, "original")
        self.assertEqual(set(case.name for case in selected), set(subject.ARCHITECTURE_CASES))
        self.assertFalse(next(case for case in selected if case.name == "test_architecture_flagships_native").requires_display)
        self.assertTrue(all(subject.runner.architecture_context.windows_applicable(case) for case in selected))
        report = {"architecture_arm": "original"}
        assigned = subject.plan_cases(report, selected, shard_count=1, shard_index=0)
        self.assertEqual(tuple(case.name for case in assigned), subject.ARCHITECTURE_CASES)

    def test_original_selection_preserves_registered_case_objects(self):
        self.assertEqual(subject.select_architecture_cases(self.cases + [self.other], "original"),
                         self.cases)

    def test_observation_changes_only_gameplay_script_not_deadlines(self):
        observed = subject.select_architecture_cases(self.cases, "observed")
        for old, new in zip(self.cases, observed):
            self.assertEqual((old.name, old.timeout, old.requires_display),
                             (new.name, new.timeout, new.requires_display))
            if old.name == "test_architecture_gameplay":
                self.assertEqual(new.flags, ("--script", "res://tests/probe_cumulative_architecture_recovery.gd"))
            else:
                self.assertEqual(old, new)

    def test_refuses_missing_duplicate_or_unknown_population(self):
        for cases, arm in ((self.cases[:-1], "original"),
                           (self.cases + self.cases[:1], "original"),
                           (self.cases, "wrong")):
            with self.subTest(arm=arm, size=len(cases)):
                with self.assertRaises(ValueError):
                    subject.select_architecture_cases(cases, arm)


class DesktopPointerTests(unittest.TestCase):
    class Api:
        def __init__(self): self.at, self.calls = (10, 20), []
        def GetCursorPos(self, reference):
            reference._obj.x, reference._obj.y = self.at
            return 1
        def SetCursorPos(self, x, y):
            self.calls.append((x, y)); self.at = (x, y)
            return 1

    def test_only_a_moved_pointer_returns_to_the_shard_start(self):
        api = self.Api()
        pointer = subject.DesktopPointer(api)
        pointer.restore("still")
        self.assertEqual(api.calls, [])
        api.at = (300, 400)
        pointer.restore("warps")
        self.assertEqual((api.calls, api.at), ([(10, 20)], (10, 20)))

    def test_local_runs_never_touch_the_pointer(self):
        with mock.patch.dict(subject.os.environ, {"GITHUB_ACTIONS": ""}):
            pointer = subject.DesktopPointer()
        self.assertIsNone(pointer.api)
        pointer.restore("local")


if __name__ == "__main__":
    unittest.main()
