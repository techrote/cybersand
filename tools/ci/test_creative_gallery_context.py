"""Synthetic registration/custody controls, never gallery application evidence."""
from copy import deepcopy
import json
from pathlib import Path
import struct
import tempfile
import unittest
from unittest import mock
import zlib

import creative_gallery_context as subject
import run_godot_regressions as runner

ROOT = Path(__file__).resolve().parents[2]


def image_bytes(value):
    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    header = struct.pack(">IIBBBBB", 16, 16, 8, 2, 0, 0, 0)
    pixels = b"".join(b"\0" + bytes([value, 20, 30]) * 16 for _ in range(16))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(pixels)) + chunk(b"IEND", b"")


def receipt(phase):
    names = subject.SPECIMENS if phase == "author" else ("continued-after-reopen",)
    return {"checks": 238 if phase == "author" else 46, "failures": [], "reopen": phase == "reopen",
            "renderer": "opengl3", "adapter": "synthetic contract control; not an actual GPU",
            "specimens": [{"name": name, "cells": 100, "visible_samples": 8,
                           "authoritative_changed_cells": 20, "uploaded_revision": 2, "uploaded_generation": 2,
                           "framebuffer_size": "(16, 16)", "window_size": "(1440, 1000)"} for name in names]}


class GalleryControls(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        self.output = Path(self.folder.name)
        original = runner.Case(subject.SCRIPT, ("--script", "res://tests/" + subject.SCRIPT + ".gd"),
                               subject.LINUX_TIMEOUT_SECONDS, 7.0)
        self.cases = subject.expand_cases([original])
        self.contexts = subject.prepare_contexts(self.cases, self.output)
        self.module = subject.contracts(ROOT)
        self.native = "godot/addons/cybersand_native/bin/" + (
            "cybersand_native.windows.x86_64.dll" if subject.sys.platform == "win32" else
            "libcybersand_native.linux.x86_64.so")
        self.source = {"source_commit": "a" * 40, "source_tree": "b" * 40,
                       "files_sha256": {self.native: "c" * 64, "rapier.dll": "d" * 64},
                       "generated_metadata_sha256": {}}
        self.identity = {"source_sha": "a" * 40, "source_tree": "b" * 40,
                         "cybersand_runtime": {"path": self.native, "sha256": "c" * 64},
                         "rapier_runtime": {"path": "rapier.dll", "sha256": "d" * 64}}
        subject.bind_suite_identity(self.contexts, self.identity)
        self.source_patch = mock.patch.object(subject, "source_identity", return_value=self.source)
        self.source_patch.start()
        self.addCleanup(self.source_patch.stop)

    def environment(self, name):
        return dict(self.contexts[name])

    def materialize(self, name, before, footer=None, *, pid=101):
        phase = subject.ROUTES[name]
        evidence = self.output / (name + "-artifacts")
        footer = footer or receipt(phase)
        for row in footer["specimens"]:
            for suffix, value in (("before", 0), ("preview", 40), ("applied", 80)):
                (evidence / (row["name"] + "-" + suffix + ".png")).write_bytes(image_bytes(value))
        if phase == "author":
            (evidence / "complete-gallery.png").write_bytes(image_bytes(100))
        directory = Path(before["user_directory"])
        (directory / "workbench").mkdir(parents=True, exist_ok=True)
        if phase == "author":
            (directory / subject.SAVE).write_text('{"synthetic_contract_control": true}\n')
            (directory / subject.WITNESS).write_bytes(struct.pack("<I", 40) * (512 * 512))
        log = self.output / (name + ".log")
        log.write_text("CREATIVE_GALLERY " + json.dumps(footer) + "\n")
        return {"name": name, "role": "case", "status": "passed", "returncode": 0,
                "natural_completion": True, "requires_display": True, "skip_messages": [], "pid": pid,
                "command": ["godot", "--rendering-method", "gl_compatibility", "--script",
                            "res://tests/" + subject.SCRIPT + ".gd"],
                "process_tree_resources": {"process_identities": [[pid, pid * 100]]},
                "log": log.name, "log_sha256": self.module.sha(log)}

    def author(self):
        before = subject.begin(subject.AUTHOR, self.environment(subject.AUTHOR), self.output, ROOT)
        record = self.materialize(subject.AUTHOR, before)
        record["creative_gallery"] = subject.capture(subject.AUTHOR, record, self.output, ROOT, before)
        return before, record

    def test_exact_pair_graphical_command_and_original_watchdog(self):
        self.assertEqual(tuple(case.name for case in self.cases), (subject.AUTHOR, subject.REOPEN))
        for case in self.cases:
            self.assertTrue(case.requires_display)
            self.assertEqual((case.timeout, case.weight), (780, 7.0))
            self.assertNotIn("--workbench", case.flags)
            for platform in ("linux", "win32"):
                # C's integration controls own actual registry membership.
                # This focused control checks command construction once the
                # declared graphical case is admitted by that shared registry.
                with mock.patch.object(runner.architecture_context, "GRAPHICAL_CASES",
                                       runner.architecture_context.GRAPHICAL_CASES | subject.GRAPHICAL_CASES):
                    command = runner.case_command("godot", case, platform)
                self.assertNotIn("--headless", command)
                self.assertIn("gl_compatibility", command)
                self.assertIn("opengl3_angle" if platform == "win32" else "x11", command)
        windows_case = runner.Case(subject.SCRIPT, self.cases[0].flags,
                                   subject.WINDOWS_TIMEOUT_SECONDS, 7.0)
        self.assertEqual([case.timeout for case in subject.expand_cases([windows_case])], [600, 600])
        other = runner.Case("unchanged", ("--script", "res://tests/unchanged.gd"), 50, 3)
        self.assertIs(subject.expand_cases([other])[0], other)

    def test_pair_dependency_shared_profile_isolation_and_reuse_refusal(self):
        self.assertEqual(subject.group_members(self.cases), {name: subject.PAIRS[0] for name in subject.ROUTES})
        self.assertEqual(self.contexts[subject.AUTHOR], self.contexts[subject.REOPEN])
        self.assertEqual(subject.failed_dependencies(subject.REOPEN, []), [subject.AUTHOR])
        self.assertEqual(subject.failed_dependencies(subject.REOPEN, [
            {"role": "case", "name": subject.AUTHOR, "status": "failed"}]), [subject.AUTHOR])
        with self.assertRaises(FileExistsError):
            subject.prepare_contexts(self.cases, self.output)
        with self.assertRaisesRegex(RuntimeError, "Incomplete"):
            subject.prepare_contexts(self.cases[1:], self.output / "unused")

    def test_identity_and_profile_must_match_authenticated_suite(self):
        for key in ("CREATIVE_GALLERY_EXPECTED_SOURCE", "CREATIVE_GALLERY_EXPECTED_TREE",
                    "CREATIVE_GALLERY_EXPECTED_NATIVE_SHA256", "CREATIVE_GALLERY_EXPECTED_RAPIER_SHA256"):
            with self.subTest(key=key), self.assertRaisesRegex(RuntimeError, "authenticated suite"):
                subject.begin(subject.AUTHOR, dict(self.contexts[subject.AUTHOR], **{key: "wrong"}), self.output, ROOT)
        with self.assertRaisesRegex(RuntimeError, "isolated registered profile"):
            subject.begin(subject.AUTHOR, dict(self.contexts[subject.AUTHOR], APPDATA=str(self.output)), self.output, ROOT)
        with self.assertRaisesRegex(RuntimeError, "authenticated suite"):
            subject.bind_suite_identity(self.contexts, {})

    def test_original_burst_environment_and_contamination_refusal(self):
        env = dict(self.contexts[subject.AUTHOR], CYBERSAND_PAINT_HOTPATH_004="1",
                   CREATIVE_GALLERY_REOPEN="1", FEATURE_AUTHORING_PHASE="reopen")
        before = subject.begin(subject.AUTHOR, env, self.output, ROOT)
        self.assertEqual(env["CREATIVE_GALLERY_REOPEN"], "0")
        self.assertEqual((env["CYBERSAND_PAINT_NATIVE_SLICES"], env["CYBERSAND_PAINT_NATIVE_BURST"]), ("1", "1"))
        self.assertEqual(env["CYBERSAND_PAINT_HOTPATH_004"], "0")
        self.assertEqual(env["CYBERSAND_PAINT_CONTRACT_GATES"], "0")
        self.assertNotIn("FEATURE_AUTHORING_PHASE", env)
        self.assertEqual(json.loads(Path(before["source_ledger"]).read_text()), self.source)
        with self.assertRaisesRegex(RuntimeError, "reused"):
            subject.begin(subject.AUTHOR, self.environment(subject.AUTHOR), self.output, ROOT)

    def test_pristine_author_and_successful_writer_required(self):
        profile = Path(self.contexts[subject.AUTHOR]["CREATIVE_GALLERY_PROFILE_ROOT"])
        (profile / "old-save").write_text("prior execution")
        with self.assertRaisesRegex(RuntimeError, "pristine userdata"):
            subject.begin(subject.AUTHOR, self.environment(subject.AUTHOR), self.output, ROOT)
        with self.assertRaisesRegex(RuntimeError, "successful original author"):
            subject.begin(subject.REOPEN, self.environment(subject.REOPEN), self.output, ROOT)

    def test_complete_pair_retains_full_saved_native_input_and_58_pngs(self):
        _, writer = self.author()
        before = subject.begin(subject.REOPEN, self.environment(subject.REOPEN), self.output, ROOT, writer)
        record = self.materialize(subject.REOPEN, before, pid=102)
        proof = subject.capture(subject.REOPEN, record, self.output, ROOT, before, writer)
        self.assertEqual(proof["saved_inputs"], writer["creative_gallery"]["saved_inputs"])
        self.assertEqual(proof["saved_inputs"][subject.WITNESS]["bytes"], 1048576)
        self.assertEqual(len(proof["captures"]) + len(writer["creative_gallery"]["captures"]), 58)
        self.assertEqual(proof["engine_identity"], [102, 10200])

    def test_mutated_or_truncated_native_input_refuses_before_reopen(self):
        before, writer = self.author()
        witness = Path(before["user_directory"]) / subject.WITNESS
        data = witness.read_bytes()
        witness.write_bytes(b"x" + data[1:])
        with self.assertRaisesRegex(RuntimeError, "saved inputs changed"):
            subject.begin(subject.REOPEN, self.environment(subject.REOPEN), self.output, ROOT, writer)
        witness.write_bytes(data[:-4])
        with self.assertRaisesRegex(RuntimeError, "incomplete"):
            subject.begin(subject.REOPEN, self.environment(subject.REOPEN), self.output, ROOT, writer)

    def test_mutated_author_receipt_or_retained_input_refuses_reopen(self):
        _, writer = self.author()
        proof = writer["creative_gallery"]
        path = Path(proof["receipt"])
        original = path.read_bytes()
        path.write_bytes(original + b" ")
        with self.assertRaisesRegex(RuntimeError, "receipt or source/runtime"):
            subject.begin(subject.REOPEN, self.environment(subject.REOPEN), self.output, ROOT, writer)
        path.write_bytes(original)
        (path.parent / "saved-start.json").write_text("changed copy")
        with self.assertRaisesRegex(RuntimeError, "saved-input evidence changed"):
            subject.begin(subject.REOPEN, self.environment(subject.REOPEN), self.output, ROOT, writer)

    def test_missing_checks_specimen_native_work_or_visible_progress_refuses(self):
        before = subject.begin(subject.AUTHOR, self.environment(subject.AUTHOR), self.output, ROOT)
        self.materialize(subject.AUTHOR, before)
        evidence = self.output / (subject.AUTHOR + "-artifacts")
        for mutate in (
            lambda r: r.update(checks=237), lambda r: r.update(failures=["failed"]),
            lambda r: r.update(reopen=True), lambda r: r.update(renderer="dummy"),
            lambda r: r["specimens"].pop(), lambda r: r["specimens"].reverse(),
            lambda r: r["specimens"][0].update(visible_samples=7),
            lambda r: r["specimens"][0].update(authoritative_changed_cells=7),
            lambda r: r["specimens"][0].update(uploaded_generation=0),
        ):
            bad = receipt("author")
            mutate(bad)
            with self.assertRaises(RuntimeError):
                subject.verify_receipt(self.module, bad, "author", evidence)

    def test_missing_or_identical_framebuffer_refuses(self):
        before = subject.begin(subject.AUTHOR, self.environment(subject.AUTHOR), self.output, ROOT)
        self.materialize(subject.AUTHOR, before)
        evidence = self.output / (subject.AUTHOR + "-artifacts")
        path = evidence / "specimen-0-applied.png"
        path.write_bytes((evidence / "specimen-0-before.png").read_bytes())
        with self.assertRaisesRegex(RuntimeError, "images are identical"):
            subject.verify_receipt(self.module, receipt("author"), "author", evidence)
        path.unlink()
        with self.assertRaisesRegex(RuntimeError, "Missing or linked"):
            subject.verify_receipt(self.module, receipt("author"), "author", evidence)

    def test_timeout_skip_headless_missing_observer_and_source_drift_refuse(self):
        before = subject.begin(subject.AUTHOR, self.environment(subject.AUTHOR), self.output, ROOT)
        record = self.materialize(subject.AUTHOR, before)
        for key, value in (("natural_completion", False), ("returncode", 1), ("skip_messages", ["skip"]),
                           ("requires_display", False), ("process_tree_resources", {})):
            bad = dict(record, **{key: value})
            with self.assertRaises(RuntimeError):
                subject.capture(subject.AUTHOR, bad, self.output, ROOT, before)
        with self.assertRaisesRegex(RuntimeError, "headless"):
            subject.capture(subject.AUTHOR, dict(record, command=record["command"] + ["--headless"]), self.output, ROOT, before)
        changed = deepcopy(self.source)
        changed["files_sha256"][self.native] = "e" * 64
        with mock.patch.object(subject, "source_identity", return_value=changed):
            with self.assertRaisesRegex(RuntimeError, "changed during execution"):
                subject.capture(subject.AUTHOR, record, self.output, ROOT, before)

    def test_reused_process_refuses_fresh_reopen(self):
        _, writer = self.author()
        before = subject.begin(subject.REOPEN, self.environment(subject.REOPEN), self.output, ROOT, writer)
        record = self.materialize(subject.REOPEN, before, pid=101)
        with self.assertRaisesRegex(RuntimeError, "reused the author process"):
            subject.capture(subject.REOPEN, record, self.output, ROOT, before, writer)

    def test_log_mutation_missing_duplicate_or_error_receipts_refuse(self):
        before = subject.begin(subject.AUTHOR, self.environment(subject.AUTHOR), self.output, ROOT)
        record = self.materialize(subject.AUTHOR, before)
        log = self.output / record["log"]
        original = log.read_text()
        log.write_text(original + "changed\n")
        with self.assertRaisesRegex(RuntimeError, "log custody"):
            subject.capture(subject.AUTHOR, record, self.output, ROOT, before)
        for value in ("no receipt\n", original + original, "ERROR: engine failed\n" + original):
            log.write_text(value)
            record["log_sha256"] = self.module.sha(log)
            with self.assertRaises(RuntimeError):
                subject.capture(subject.AUTHOR, record, self.output, ROOT, before)


if __name__ == "__main__":
    unittest.main()
