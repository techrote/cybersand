"""Routing/custody controls; synthetic controls are not application evidence."""
from copy import deepcopy
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock

import mainline_feature_context as subject
import run_godot_regressions as runner


class RegistrationTests(unittest.TestCase):
    def setUp(self):
        self.cases = [case for case in runner.discover_cases() if subject.registered(case.name)]

    def test_full_protocol_and_all_other_discovered_fixtures_remain(self):
        self.assertEqual(len(self.cases), 11)
        self.assertEqual(set(subject.ROUTES.values()), set(subject.contracts(runner.ROOT).PLAN) | {("selection", "native-burst", "interaction")})
        expected = {path.stem for path in (runner.ROOT / "godot/tests").glob("test_*.gd")}
        for originals, expanded in (
                (set(subject.SCRIPTS.values()), subject.GRAPHICAL_CASES),
                ({runner.water_dynamics_context.SCRIPT}, runner.water_dynamics_context.GRAPHICAL_CASES),
                ({runner.creative_gallery_context.SCRIPT}, runner.creative_gallery_context.GRAPHICAL_CASES)):
            expected.difference_update(originals)
            expected.update(expanded)
        # 008 adds source-bound probe aliases outside the test_*.gd filenames.
        # Preserve that complete registered palette population in the joined suite.
        expected.update(runner.architecture_context.PALETTE_GRAPHICAL_CASES)
        expected.difference_update(runner.m5_original_context.STEMS.values())
        expected.update(stem + f"_case{ordinal:04d}"
                        for stem in runner.m5_original_context.STEMS.values()
                        for ordinal in range(1, runner.m5_original_context.POPULATION + 1))
        actual = {runner.whole_name(case.name) for case in runner.discover_cases()} - {"scene", "profile_native_world", "profile_scheduler"}
        self.assertEqual(expected, actual)

    def test_real_display_windows_angle_primary_entry_and_full_deadlines(self):
        for case in self.cases:
            self.assertTrue(case.requires_display and runner.architecture_context.windows_applicable(case))
            self.assertEqual(case.timeout, runner.execution_policy.watchdog_seconds("graphical_case_seconds"))
            for platform in ("linux", "win32"):
                command = runner.case_command("godot", case, platform)
                self.assertNotIn("--headless", command)
                self.assertIn("gl_compatibility", command)
                self.assertIn("opengl3_angle" if platform == "win32" else "x11", command)
            self.assertEqual("--workbench" in case.flags, subject.ROUTES[case.name][0] in ("authoring", "selection"))

    def test_author_reopen_pairs_cannot_split_or_reverse(self):
        shards, _ = runner.build_shard_plan(self.cases, 7)
        names = [[case.name for case in shard] for shard in shards]
        self.assertEqual(sum(map(len, names)), 11)
        for author, reopen in subject.PAIRS:
            groups = [row for row in names if author in row or reopen in row]
            self.assertEqual(len(groups), 1)
            self.assertLess(groups[0].index(author), groups[0].index(reopen))

    def test_missing_producer_refuses_before_context_creation(self):
        cases = [case for case in self.cases if case.name != subject.PAIRS[0][0]]
        with tempfile.TemporaryDirectory() as folder:
            with self.assertRaisesRegex(RuntimeError, "Incomplete mainline-feature"):
                runner.architecture_context.prepare_contexts(cases, Path(folder))
            self.assertEqual(list(Path(folder).iterdir()), [])

    def test_profile_isolation_reuse_refusal_and_failed_producer_propagation(self):
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder)
            contexts = runner.architecture_context.prepare_contexts(self.cases, output)
            self.assertEqual(len({row["APPDATA"] for row in contexts.values()}), 8)
            for author, reopen in subject.PAIRS:
                self.assertEqual(contexts[author], contexts[reopen])
                writer = {"name": author, "role": "case", "status": "failed"}
                case = next(case for case in self.cases if case.name == reopen)
                kwargs = runner.context_case_kwargs(case, contexts, [writer])
                self.assertEqual(kwargs["failed_context_producers"], (author,))
                self.assertIs(kwargs["mainline_writer"], writer)
                self.assertTrue(kwargs["observe_process_tree"])
            self.assertFalse(any(path.is_file() for path in output.rglob("*")))
            with self.assertRaises(FileExistsError):
                runner.architecture_context.prepare_contexts(self.cases, output)

    def test_case_custody_refuses_wrong_source_drift_and_missing_receipt(self):
        native = "godot/addons/cybersand_native/bin/" + ("cybersand_native.windows.x86_64.dll"
                  if subject.sys.platform == "win32" else "libcybersand_native.linux.x86_64.so")
        source = {"source_commit": "a" * 40, "source_tree": "b" * 40,
                  "files_sha256": {native: "c" * 64, "godot/addons/rapier/pinned.dll": "e" * 64},
                  "generated_metadata_sha256": {}}
        with tempfile.TemporaryDirectory() as folder, mock.patch.object(subject, "source_identity", return_value=source):
            output = Path(folder)
            contexts = subject.prepare_contexts(self.cases, output)
            identity = {"source_commit": source["source_commit"], "source_tree": source["source_tree"],
                        "cybersand_runtime": {"path": native, "sha256": "c" * 64},
                        "rapier_runtime": {"path": "godot/addons/rapier/pinned.dll", "sha256": "e" * 64}}
            subject.bind_suite_identity(contexts, identity)
            name = subject.PAIRS[1][0]
            wrong_native = dict(contexts[name], MAINLINE_FEATURE_EXPECTED_NATIVE_SHA256="d" * 64)
            with self.assertRaisesRegex(RuntimeError, "authenticated source/runtime pins"):
                subject.begin(name, wrong_native, output, runner.ROOT)
            wrong = dict(contexts[name], CYBERSAND_SOURCE_REVISION="d" * 40)
            with self.assertRaisesRegex(RuntimeError, "source differs"):
                subject.begin(name, wrong, output, runner.ROOT)
            env = dict(contexts[name], CYBERSAND_UNRELATED_POLICY="1", CYBERSAND_PAINT_CONTRACT_GATES="1")
            before = subject.begin(name, env, output, runner.ROOT)
            self.assertNotIn("CYBERSAND_UNRELATED_POLICY", env)
            self.assertEqual(env["CYBERSAND_PAINT_CONTRACT_GATES"], "0")
            self.assertEqual((env["CYBERSAND_PAINT_NATIVE_SLICES"], env["CYBERSAND_PAINT_NATIVE_BURST"]), ("1", "0"))
            self.assertEqual(json.loads(Path(before["source_ledger"]).read_text()), source)
            with self.assertRaisesRegex(RuntimeError, "reused"):
                subject.begin(name, env, output, runner.ROOT)
            process = {"status": "passed", "returncode": 0, "natural_completion": True, "skip_messages": [], "log": "case.log"}
            changed = deepcopy(source)
            changed["files_sha256"][native] = "d" * 64
            with mock.patch.object(subject, "source_identity", return_value=changed):
                with self.assertRaisesRegex(RuntimeError, "changed during execution"):
                    subject.capture(name, process, output, runner.ROOT, before)
            (output / "case.log").write_text("exited zero without a receipt\n")
            with self.assertRaisesRegex(RuntimeError, "terminal marker"):
                subject.capture(name, process, output, runner.ROOT, before)
            process["skip_messages"] = ["SKIP"]
            with self.assertRaisesRegex(RuntimeError, "complete naturally"):
                subject.capture(name, process, output, runner.ROOT, before)

    def test_selection_refuses_lost_choice_false_restore_or_changed_refusal(self):
        module = subject.contracts(runner.ROOT)
        source = {"source_commit": "a" * 40, "source_tree": "b" * 40}
        states = {name: {"authored": 2, "editor": 2 if name in ("restored", "loaded") else 31,
                         "picker": 2 if name in ("restored", "loaded") else 31,
                         "generation": generation, "policy": [1] if name in ("before", "loaded") else [2]}
                  for name, generation in (("before", 1), ("retained", 2), ("refused", 2), ("restored", 3), ("loaded", 4))}
        receipt = {"schema": "mainline-feature-water-selection-v1", "source": source["source_commit"],
                   "tree": source["source_tree"], "native_sha256": "c" * 64, "assertions": 69,
                   "failures": 0, "display": "Windows", "selections": states,
                   "captures": [{"name": "retained-selection-fresh-load", "screenshot": "selection.png"}]}
        footer = {"assertions": 69, "failures": 0, "selections": list(states)}
        # Separate image-byte controls remain. These synthetic records exercise
        # semantic rejection only and never stand in for application execution.
        with mock.patch.object(module, "png", return_value={"scope": "synthetic control"}):
            subject.selection_receipt(module, receipt, footer, source, {"native_sha256": "c" * 64}, Path("unused"))
            for name, field, value in (("retained", "editor", 2), ("loaded", "picker", 31),
                                       ("refused", "generation", 3), ("loaded", "policy", [2])):
                changed = deepcopy(receipt)
                changed["selections"][name][field] = value
                with self.assertRaises(RuntimeError):
                    subject.selection_receipt(module, changed, footer, source, {"native_sha256": "c" * 64}, Path("unused"))


if __name__ == "__main__":
    unittest.main()
