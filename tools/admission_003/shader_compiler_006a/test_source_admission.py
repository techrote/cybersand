"""Adversarial controls for the bounded 006A source-custody preparation tool."""
from __future__ import annotations

from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import prepare_source_admission as admission

ROOT = Path(__file__).resolve().parents[3]


class ExactSourcePreparation(unittest.TestCase):
    def setUp(self) -> None:
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.run_git("init", "--quiet")
        self.run_git("config", "user.email", "006a-fixture@example.invalid")
        self.run_git("config", "user.name", "006A custody fixture")
        for path in (admission.SHADER, admission.ADMISSION, admission.MAIN, *admission.REGISTRIES):
            destination = self.root / path
            destination.parent.mkdir(parents=True, exist_ok=True)
            destination.write_bytes(admission.git(ROOT, "show", admission.BASE + ":" + path))
        self.run_git("add", ".")
        self.run_git("commit", "--quiet", "-m", "Exact B registry fixture")
        base = self.run_git("rev-parse", "HEAD").strip()
        tree = self.run_git("rev-parse", "HEAD^{tree}").strip()
        self.addCleanup(patch.stopall)
        patch.object(admission, "BASE", base).start()
        patch.object(admission, "BASE_TREE", tree).start()
        self.baseline = (self.root / admission.SHADER).read_bytes()
        self.candidate = self.baseline + b"\n// Custody fixture only; no runtime or performance claim.\n"
        (self.root / admission.SHADER).write_bytes(self.candidate)
        self.run_git("add", admission.SHADER)
        self.run_git("commit", "--quiet", "-m", "Shader-only fixture implementation")
        self.implementation = self.run_git("rev-parse", "HEAD").strip()
        self.record = "docs/audits/006a-fixture-source-admission.md"

    def run_git(self, *args: str) -> str:
        return subprocess.check_output(["git", "-C", str(self.root), *args], stderr=subprocess.PIPE).decode()

    def prepare(self, implementation=None, digest=None, record=None):
        return admission.prepare(self.root, implementation or self.implementation,
                                 digest or admission.sha(self.candidate), record or self.record)

    def test_exact_transition_keeps_original_main_entries_and_reader_predicates(self) -> None:
        originals = {path: (self.root / path).read_bytes() for path in admission.REGISTRIES}
        original_main = (self.root / admission.MAIN).read_bytes()
        writes, report = self.prepare()
        self.assertEqual(len(writes), 8)
        self.assertEqual(report["transition"]["source_commit"], self.implementation)
        self.assertEqual(report["transition"]["from_lf_sha256"], admission.BASE_HASHES["canonical"])
        self.assertEqual(report["transition"]["to_lf_sha256"], admission.sha(self.candidate))
        self.assertEqual(report["disposition"], "Draft/HOLD")
        self.assertEqual(report["compiler_rendering_numerical_and_application_qualification"],
                         "NOT_ESTABLISHED_BY_SOURCE_ADMISSION")
        for path, keys in admission.REGISTRIES.items():
            normalized = writes[path]
            for key in keys:
                normalized = normalized.replace(report["hashes"][key].encode(), admission.BASE_HASHES[key].encode())
            self.assertEqual(normalized, originals[path], path)
        # Both historical entries and the original producer seals must survive.
        main = writes[admission.MAIN]
        head, tail = original_main.split(b"}\n# Runtime preparation is separate", 1)
        self.assertTrue(main.startswith(head))
        self.assertTrue(main.endswith(b"}\n# Runtime preparation is separate" + tail))
        self.assertIn(admission.BASE_HASHES["canonical"].encode(), main)
        self.assertIn(b"02351ec1b2cee3f21272c74f6f1952c0152cac1141ec780a00251c7c68fceecf", main)
        old_validator = (self.root / admission.ADMISSION).read_bytes().split(b"\ndef admitted(", 1)[1]
        self.assertEqual(writes[admission.ADMISSION].split(b"\ndef admitted(", 1)[1], old_validator)
        admission.apply(self.root, writes, report)
        for path, expected in writes.items():
            self.assertEqual((self.root / path).read_bytes(), expected)
        self.assertEqual((self.root / admission.SHADER).read_bytes(), self.candidate)

    def test_wrong_missing_uncommitted_and_stale_implementation_refused(self) -> None:
        with self.assertRaisesRegex(ValueError, "full implementation"):
            self.prepare(implementation=self.implementation[:12])
        with self.assertRaisesRegex(ValueError, "does not descend from B"):
            self.prepare(implementation="0" * 40)
        with self.assertRaisesRegex(ValueError, "wrong selected"):
            self.prepare(digest="0" * 64)
        (self.root / admission.SHADER).write_bytes(self.candidate + b"// uncommitted drift\n")
        with self.assertRaisesRegex(ValueError, "Working shader differs"):
            self.prepare()
        (self.root / admission.SHADER).write_bytes(self.candidate)
        with self.assertRaisesRegex(ValueError, "only the selected shader"):
            self.prepare(implementation=admission.BASE)

    def test_scope_expansion_and_non_b_shader_predecessor_refused(self) -> None:
        (self.root / admission.HELPER).write_bytes((self.root / admission.HELPER).read_bytes() + b"# changed\n")
        self.run_git("add", admission.HELPER)
        self.run_git("commit", "--quiet", "--amend", "--no-edit")
        mixed = self.run_git("rev-parse", "HEAD").strip()
        with self.assertRaisesRegex(ValueError, "only the selected shader"):
            self.prepare(implementation=mixed)
        (self.root / admission.SHADER).write_bytes(self.candidate + b"// second change\n")
        self.run_git("add", admission.SHADER)
        self.run_git("commit", "--quiet", "-m", "Unregistered second source predecessor")
        second = self.run_git("rev-parse", "HEAD").strip()
        with self.assertRaisesRegex(ValueError, "directly from B"):
            self.prepare(implementation=second, digest=admission.sha((self.root / admission.SHADER).read_bytes()))

    def test_registry_drift_duplicate_audit_and_stale_write_plan_refused(self) -> None:
        path = self.root / admission.HELPER
        original = path.read_bytes()
        path.write_bytes(original + b"# unreviewed selector drift\n")
        with self.assertRaisesRegex(ValueError, "registry drift"):
            self.prepare()
        path.write_bytes(original)
        audit = self.root / self.record
        audit.parent.mkdir(parents=True)
        audit.write_text("Existing reviewed audit\n")
        with self.assertRaisesRegex(ValueError, "Audit already exists"):
            self.prepare()
        audit.unlink()
        writes, report = self.prepare()
        path.write_bytes(original + b"# changed after preparation\n")
        with self.assertRaisesRegex(ValueError, "Prepared source changed"):
            admission.apply(self.root, writes, report)
        self.assertFalse(audit.exists())
        self.assertEqual((self.root / admission.MAIN).read_bytes(), admission.git(self.root, "show", admission.BASE + ":" + admission.MAIN))

    def test_only_exact_staged_epoch_is_accepted_before_transition(self) -> None:
        path = self.root / admission.ADMISSION
        original = path.read_bytes()
        path.write_bytes(admission.staged_epoch(original.decode()).encode())
        self.prepare()
        path.write_bytes(path.read_bytes().replace(b"ASTRA_SHADER_COMPILER_MISSION: 13", b"ASTRA_SHADER_COMPILER_MISSION: 12"))
        with self.assertRaisesRegex(ValueError, "admission registry drift"):
            self.prepare()
        path.write_bytes(original)
        with self.assertRaisesRegex(ValueError, "Safe committed audit"):
            self.prepare(record="docs/audits/../outside.md")

    def test_same_bytes_on_unrelated_commit_do_not_gain_ancestry(self) -> None:
        self.run_git("checkout", "--quiet", "--orphan", "unrelated")
        self.run_git("add", ".")
        self.run_git("commit", "--quiet", "-m", "Unrelated source copy")
        unrelated = self.run_git("rev-parse", "HEAD").strip()
        with self.assertRaisesRegex(ValueError, "does not descend from B"):
            self.prepare(implementation=unrelated)


if __name__ == "__main__":
    unittest.main()
