"""Broad Water routing/receipt controls; synthetic data is not application evidence."""
from copy import deepcopy
from dataclasses import replace
import json
from pathlib import Path
import struct
import sys
import tempfile
import unittest
from unittest import mock

import water_dynamics_context as subject
import run_godot_regressions as runner


def synthetic_capture(path, pixels=(1280, 720)):
    # Deliberately a header-only negative-control fixture, never a GUI receipt.
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 13) + b"IHDR" + struct.pack(">II", *pixels))


def synthetic_rows(scene):
    return [{"scene": scene, "profile": index, "frame": f"{index:02d}.png", "display": "X11",
             "native_ticks": 60, "initial": {"healthy": True, "water_quantity": "62875350"},
             "final": {"healthy": True, "water_quantity": "62722860"}}
            for index in range(subject.contract.PROFILE_COUNT)]


def synthetic_log(scene, rows=None, footer=None):
    rows = synthetic_rows(scene) if rows is None else rows
    footer = {"scene": scene, "completed": 14, "required": 14, "failures": []} if footer is None else footer
    return "\n".join(subject.contract.ROW_MARKER + json.dumps(row) for row in rows) + "\n" + (
        subject.contract.RESULT_MARKER + json.dumps(footer) + "\n")


def synthetic_source():
    native = "godot/addons/cybersand_native/bin/" + ("cybersand_native.windows.x86_64.dll"
              if subject.sys.platform == "win32" else "libcybersand_native.linux.x86_64.so")
    rapier = "godot/addons/rapier/pinned.dll"
    source = {"source_commit": "a" * 40, "source_tree": "b" * 40,
              "files_sha256": {native: "c" * 64, rapier: "e" * 64}, "generated_metadata_sha256": {}}
    identity = {"source_commit": source["source_commit"], "source_tree": source["source_tree"],
                "cybersand_runtime": {"path": native, "sha256": source["files_sha256"][native]},
                "rapier_runtime": {"path": rapier, "sha256": source["files_sha256"][rapier]}}
    return source, identity


class RegistrationTests(unittest.TestCase):
    def setUp(self):
        self.cases = [case for case in runner.discover_cases() if subject.registered(case.name)]

    def test_original_complete_scene_profile_population(self):
        self.assertEqual(tuple(subject.ROUTES.values()), (
            "lip-006", "gorge-006", "reservoir-006", "spillway-006", "floodplain-006",
            "coast-006", "river-006", "cavern-006", "oil-006", "mountain-006", "canal-006"))
        self.assertEqual(len(self.cases) * subject.contract.PROFILE_COUNT, 154)
        self.assertEqual({case.name for case in self.cases}, subject.GRAPHICAL_CASES)
        self.assertNotIn(subject.SCRIPT, {case.name for case in runner.discover_cases()})
        retained = runner.Case("retained_fixture", ("--script", "res://retained.gd"), 17, 3.0)
        original = runner.Case(subject.SCRIPT, ("--script", "res://tests/" + subject.SCRIPT + ".gd"), 1200, 120.0)
        expanded = subject.expand_cases([retained, original])
        self.assertIs(expanded[0], retained)
        self.assertEqual({case.flags for case in expanded[1:]}, {original.flags})

    def test_real_display_full_original_deadline_and_windows_angle(self):
        self.assertTrue(runner._case_requires_display(subject.SCRIPT))
        for case in self.cases:
            self.assertTrue(case.requires_display and runner.architecture_context.windows_applicable(case))
            self.assertEqual(case.timeout, 2400)
            self.assertNotIn("--workbench", case.flags)
            for platform in ("linux", "win32"):
                command = runner.case_command("godot", case, platform)
                self.assertNotIn("--headless", command)
                self.assertIn("gl_compatibility", command)
                self.assertIn("opengl3_angle" if platform == "win32" else "x11", command)

    def test_each_scene_scheduled_once_and_creative_pairs_indivisible(self):
        all_cases = [case for case in runner.discover_cases() if subject.registered(case.name)
                     or runner.creative_gallery_context.registered(case.name)
                     or runner.mainline_feature_context.registered(case.name)]
        shards, _ = runner.build_shard_plan(all_cases, 7)
        names = [[case.name for case in shard] for shard in shards]
        flattened = [name for shard in names for name in shard]
        self.assertEqual(sorted(flattened), sorted(case.name for case in all_cases))
        self.assertEqual(len(flattened), len(set(flattened)))
        for author, reopen in (*runner.mainline_feature_context.PAIRS, *runner.creative_gallery_context.PAIRS):
            groups = [shard for shard in names if author in shard or reopen in shard]
            self.assertEqual(len(groups), 1)
            self.assertLess(groups[0].index(author), groups[0].index(reopen))

    def test_actual_creative_registry_preserves_renderer_writer_and_watchdog(self):
        gallery = runner.creative_gallery_context
        cases = [case for case in runner.discover_cases(platform="linux") if gallery.registered(case.name)]
        self.assertEqual({case.name for case in cases}, gallery.GRAPHICAL_CASES)
        self.assertTrue(runner._case_requires_display(gallery.SCRIPT))
        for case in cases:
            self.assertTrue(runner.architecture_context.windows_applicable(case))
            self.assertEqual(case.timeout, 780)
            for platform in ("linux", "win32"):
                command = runner.case_command("godot", case, platform)
                self.assertNotIn("--headless", command)
                self.assertIn("opengl3_angle" if platform == "win32" else "x11", command)
        with tempfile.TemporaryDirectory() as folder:
            contexts = runner.architecture_context.prepare_contexts(cases, Path(folder))
            writer = {"name": gallery.AUTHOR, "role": "case", "status": "passed"}
            reader = next(case for case in cases if case.name == gallery.REOPEN)
            kwargs = runner.context_case_kwargs(reader, contexts, [writer])
            self.assertIs(kwargs["creative_gallery_writer"], writer)
            self.assertEqual(kwargs["failed_context_producers"], ())
            writer["status"] = "failed"
            kwargs = runner.context_case_kwargs(reader, contexts, [writer])
            self.assertEqual(kwargs["failed_context_producers"], (gallery.AUTHOR,))

    def test_gallery_platform_watchdogs_match_discovery_windows_execution_and_linux_hosted_planning(self):
        import godot_job_plan
        import run_windows_godot_regressions as windows
        linux = runner.discover_cases(platform="linux")
        win = runner.discover_cases(platform="windows")
        linux_by_name = {case.name: case for case in linux}
        self.assertEqual(set(linux_by_name), {case.name for case in win})
        for case in win:
            original = linux_by_name[case.name]
            if runner.creative_gallery_context.registered(case.name):
                self.assertEqual((original.timeout, case.timeout), (780, 600))
            else:
                # Estimates are measured per platform; every execution term must agree.
                self.assertEqual(replace(original, weight=case.weight), case)
        pair = [case for case in linux if runner.creative_gallery_context.registered(case.name)]
        # Explicit intended-platform admission must also work on a Linux planner
        # given already discovered Linux cases, as in the hosted matrix builder.
        planned = godot_job_plan.plan(pair, platform="windows")
        self.assertEqual({row["timeout_seconds"] for shard in planned["shards"] for row in shard["cases"]}, {600})
        report = {}
        assigned = windows.plan_cases(report, pair, shard_count=1, shard_index=0)
        self.assertEqual({case.timeout for case in assigned}, {600})

    def test_shared_runner_invokes_both_context_hooks_and_preserves_failed_readback(self):
        # Real short Python child processes test orchestration only. They do not
        # invoke Godot and cannot be counted as graphical application evidence.
        gallery = runner.creative_gallery_context
        all_cases = runner.discover_cases()
        for adapter, name, key in ((subject, self.cases[0].name, "water_dynamics"),
                                   (gallery, gallery.REOPEN, "creative_gallery")):
            case = next(case for case in all_cases if case.name == name)
            writer = {"name": gallery.AUTHOR, "role": "case", "status": "passed"} if adapter is gallery else None
            before = {"scope": "synthetic orchestration control"}
            for failed_readback in (False, True):
                with tempfile.TemporaryDirectory() as folder, mock.patch.object(
                        runner, "case_command", return_value=[sys.executable, "-c", "print('synthetic routing control')"]), mock.patch.object(
                        adapter, "begin", return_value=before) as begin, mock.patch.object(
                        adapter, "capture", side_effect=RuntimeError("negative readback control") if failed_readback else None,
                        return_value={"scope": "synthetic orchestration control"}) as capture:
                    output = Path(folder)
                    process, failed = runner.run_case("unused", case, output, "case", creative_gallery_writer=writer)
                    self.assertEqual(failed, failed_readback)
                    self.assertEqual(process["returncode"], 0)
                    self.assertTrue(process["natural_completion"])
                    self.assertEqual(begin.call_count, 1)
                    self.assertEqual(capture.call_count, 1)
                    self.assertIs(capture.call_args.kwargs["writer"], writer)
                    if adapter is gallery:
                        self.assertIs(begin.call_args.kwargs["writer"], writer)
                    self.assertIn(key + "_error" if failed_readback else key, process)

    def test_scene_profiles_are_fresh_isolated_and_cannot_be_reused(self):
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder)
            contexts = runner.architecture_context.prepare_contexts(self.cases, output)
            self.assertEqual(len(contexts), 11)
            for key in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
                self.assertEqual(len({env[key] for env in contexts.values()}), 11)
                self.assertTrue(all(Path(env[key]).is_dir() and not list(Path(env[key]).iterdir())
                                    for env in contexts.values()))
            for case in self.cases:
                kwargs = runner.context_case_kwargs(case, contexts, [])
                self.assertEqual(kwargs["failed_context_producers"], ())
                self.assertTrue(kwargs["observe_process_tree"])
            with self.assertRaises(FileExistsError):
                runner.architecture_context.prepare_contexts(self.cases, output)

    def test_suite_binding_requires_independently_authenticated_source_and_both_runtimes(self):
        source, identity = synthetic_source()
        contexts = {self.cases[0].name: {}}
        for field in ("source_commit", "source_tree", "cybersand_runtime", "rapier_runtime"):
            wrong = deepcopy(identity)
            wrong.pop(field)
            with self.assertRaisesRegex(RuntimeError, "authenticated source/runtime"):
                subject.bind_suite_identity(contexts, wrong)
        subject.bind_suite_identity(contexts, identity)
        self.assertEqual(contexts[self.cases[0].name]["WATER_DYNAMICS_EXPECTED_SOURCE"], source["source_commit"])

    def test_begin_refuses_wrong_source_runtime_or_nonfresh_profile(self):
        source, identity = synthetic_source()
        with tempfile.TemporaryDirectory() as folder, mock.patch.object(subject, "source_identity", return_value=source):
            output = Path(folder)
            contexts = subject.prepare_contexts(self.cases, output)
            subject.bind_suite_identity(contexts, identity)
            name = self.cases[0].name
            for key in ("SOURCE", "TREE", "NATIVE_SHA256", "RAPIER_SHA256", "NATIVE_PATH", "RAPIER_PATH"):
                wrong = dict(contexts[name])
                wrong["WATER_DYNAMICS_EXPECTED_" + key] = "incorrect"
                with self.assertRaisesRegex(RuntimeError, "authenticated source/runtime pins"):
                    subject.begin(name, wrong, output, runner.ROOT)
            wrong = dict(contexts[name], CYBERSAND_SOURCE_REVISION="d" * 40)
            with self.assertRaisesRegex(RuntimeError, "source differs"):
                subject.begin(name, wrong, output, runner.ROOT)
            stale = Path(contexts[name]["APPDATA"]) / "old.cfg"
            stale.write_text("old profile")
            with self.assertRaisesRegex(RuntimeError, "fresh registered scene profile"):
                subject.begin(name, contexts[name], output, runner.ROOT)
            stale.unlink()
            before = subject.begin(name, contexts[name], output, runner.ROOT)
            self.assertEqual(contexts[name]["WATER_DYNAMICS_SCENE"], subject.ROUTES[name])
            self.assertEqual(contexts[name]["WATER_DYNAMICS_OUTPUT"], before["frames"])
            self.assertEqual(json.loads(Path(before["source_ledger"]).read_text()), source)
            self.assertEqual(list(Path(before["frames"]).iterdir()), [])
            with self.assertRaisesRegex(RuntimeError, "reused"):
                subject.begin(name, contexts[name], output, runner.ROOT)

    def test_capture_retains_original_rows_and_rejects_drift_skip_or_failed_exit(self):
        source, identity = synthetic_source()
        with tempfile.TemporaryDirectory() as folder, mock.patch.object(subject, "source_identity", return_value=source):
            output = Path(folder)
            contexts = subject.prepare_contexts(self.cases, output)
            subject.bind_suite_identity(contexts, identity)
            name = next(name for name, scene in subject.ROUTES.items() if scene == "river-006")
            before = subject.begin(name, contexts[name], output, runner.ROOT)
            process = {"status": "passed", "returncode": 0, "natural_completion": True,
                       "skip_messages": [], "log": "case.log"}
            (output / "case.log").write_text("zero exit without a receipt\n")
            with self.assertRaisesRegex(ValueError, "footer"):
                subject.capture(name, process, output, runner.ROOT, before)
            (output / "case.log").write_text(synthetic_log("river-006"))
            for index in range(subject.contract.PROFILE_COUNT):
                synthetic_capture(Path(before["frames"]) / f"{index:02d}.png")
            result = subject.capture(name, process, output, runner.ROOT, before)
            receipt = json.loads(Path(result["receipt"]).read_text())
            self.assertEqual(receipt["rows"], synthetic_rows("river-006"))
            self.assertEqual(len(result["captures"]), 14)
            self.assertEqual(result["source_commit"], source["source_commit"])
            changed = deepcopy(source)
            changed["files_sha256"][before["native_path"]] = "d" * 64
            with mock.patch.object(subject, "source_identity", return_value=changed):
                with self.assertRaisesRegex(RuntimeError, "changed during execution"):
                    subject.capture(name, process, output, runner.ROOT, before)
            for key, value in (("status", "failed"), ("returncode", 1), ("natural_completion", False), ("skip_messages", ["SKIP"])):
                with self.assertRaisesRegex(RuntimeError, "complete naturally"):
                    subject.capture(name, dict(process, **{key: value}), output, runner.ROOT, before)


class ReceiptTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.frames = Path(self.temporary.name)
        for index in range(subject.contract.PROFILE_COUNT):
            synthetic_capture(self.frames / f"{index:02d}.png")
        self.scene = "river-006"

    def read(self, log):
        return subject.contract.graphical_receipt(log, self.frames, self.scene)

    def test_all_rows_preserved_including_adverse_quantity_observations(self):
        receipt = self.read(synthetic_log(self.scene))
        self.assertEqual(receipt["rows"], synthetic_rows(self.scene))
        self.assertEqual(len(receipt["frames_sha256"]), 14)
        self.assertEqual(receipt["rows"][0]["final"]["water_quantity"], "62722860")

    def test_earlier_populations_cannot_qualify_the_current_profile_set(self):
        for count in (12, 13, 15):
            footer = {"scene": self.scene, "completed": count, "required": count, "failures": []}
            with self.subTest(count=count), self.assertRaisesRegex(ValueError, "footer"):
                self.read(synthetic_log(self.scene, synthetic_rows(self.scene)[:count], footer))

    def test_wrong_scene_incomplete_repeated_or_failed_footer_rejected(self):
        footer = {"scene": self.scene, "completed": 14, "required": 14, "failures": []}
        for key, value in (("scene", "lip-006"), ("completed", 10), ("completed", 11), ("required", 10), ("required", 11), ("failures", ["negative control"])):
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.read(synthetic_log(self.scene, footer=dict(footer, **{key: value})))
        with self.assertRaises(ValueError):
            self.read(synthetic_log(self.scene) + subject.contract.RESULT_MARKER + json.dumps(footer))

    def test_missing_duplicate_reordered_headless_or_wrong_scene_rows_rejected(self):
        original = synthetic_rows(self.scene)
        for rows in (original[:-1], original + original[:1], original[::-1]):
            with self.subTest(rows=len(rows)), self.assertRaises(ValueError):
                self.read(synthetic_log(self.scene, rows))
        for key, value in (("profile", 0), ("scene", "lip-006"), ("display", "headless"), ("frame", "../01.png")):
            rows = deepcopy(original)
            rows[1][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.read(synthetic_log(self.scene, rows))

    def test_missing_extra_or_wrong_size_capture_rejected(self):
        (self.frames / "10.png").unlink()
        with self.assertRaisesRegex(ValueError, "frames omit"):
            self.read(synthetic_log(self.scene))
        synthetic_capture(self.frames / "10.png")
        synthetic_capture(self.frames / "14.png")
        with self.assertRaisesRegex(ValueError, "frames omit"):
            self.read(synthetic_log(self.scene))
        (self.frames / "14.png").unlink()
        synthetic_capture(self.frames / "10.png", (1, 1))
        with self.assertRaisesRegex(ValueError, "1280×720"):
            self.read(synthetic_log(self.scene))


if __name__ == "__main__":
    unittest.main()
