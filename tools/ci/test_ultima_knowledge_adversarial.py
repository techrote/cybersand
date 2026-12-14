"""Independent post-976 adversarial checks of public knowledge/custody interfaces.

The fixtures are disposable, deliberately conflicting records. They are not the
separate sealed representative holdout or recovered historical acceptance evidence.
"""
from __future__ import annotations

import copy
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "docs"))
import evidence_custody as custody
import evaluate_holdout as holdout
import knowledge_retrieval as knowledge


def document(body, *, historical=False):
    fields = {
        "title": "Independent storage contract",
        "status": "Historical" if historical else "Current",
        "document-kind": "evidence" if historical else "contract",
        "scope": "Disposable independently authored qualification fixture",
        "canonical-for": "[independent-storage]",
        "last-reviewed": "2026-12-13",
        "related-documents": "[]",
    }
    if historical:
        fields["authority"] = "historical-non-authoritative"
    return "---\n" + "\n".join(f"{k}: {v}" for k, v in fields.items()) + "\n---\n" + body


class IndependentKnowledgeAdversity(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="ultima-independent-")
        self.addCleanup(self.temporary.cleanup)
        self.directory = Path(self.temporary.name)
        self.root = self.directory / "source"
        self.root.mkdir()
        self.current = self.write(
            "docs/systems/transaction.md",
            document("# Storage\nThe old manual claims three retries. "
                     "[Implementation](../../native/transaction.inc) "
                     "[Unavailable](../../native/missing.inc) "
                     "[Old decision](../history/engineering/old.md)\n"),
        )
        self.source = self.write("native/transaction.inc", "// Current executable contract\nconst int RETRIES = 5;\n")
        self.write("docs/reference/retrieval-corpus.json",
                   json.dumps({"documents": ["systems/transaction.md"]}))
        self.write("docs/history/engineering/old.md",
                   document("# Old storage decision\nApproved unbounded retries in the old experiment.\n", historical=True))
        self.write("docs/history/engineering/retrieval-corpus.json",
                   json.dumps({"documents": ["history/engineering/old.md"]}))
        self.git("init", "-q")
        self.git("add", ".")
        self.git("-c", "user.name=Independent Qualification", "-c",
                 "user.email=qualification@example.invalid", "commit", "-qm", "Source fixture")
        self.commit = self.git("rev-parse", "HEAD").strip()
        self.fixture = self.directory / "holdout.json"
        self.fixture.write_text(json.dumps({"questions": [{
            "id": "independent-one", "query": "storage retries", "historical": False,
            "canonical": ["systems/transaction.md"],
            "facts": ["Executable source requires five bounded attempts."],
        }]}), encoding="utf-8")
        self.seal = hashlib.sha256(self.fixture.read_bytes()).hexdigest()

    def write(self, relative, content):
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding="utf-8")
        return path

    def git(self, *arguments):
        return subprocess.check_output(
            ["git", "-C", str(self.root), *arguments], text=True, stderr=subprocess.PIPE
        )

    def test_conflicting_manual_and_history_do_not_impersonate_current_source(self):
        reader = knowledge.Retriever(self.root)
        result = reader.query("storage retries")
        self.assertTrue(result["hits"])
        self.assertTrue(all(h["authority"] != "historical-non-authoritative" for h in result["hits"]))
        self.assertIn("not probabilities", result["score_scope"])
        self.assertIn("executable", result["source_precedence"])
        source = reader.read_source(result, "native/transaction.inc")
        self.assertIn("RETRIES = 5", source["text"])
        self.assertEqual(source["authority"], "source-inspection-not-acceptance")
        self.assertTrue(source["source_reference"]["matches_commit"])
        self.assertEqual(source["source_reference"]["immutable_ref"], self.commit + ":native/transaction.inc")
        self.assertIn("native/missing.inc", {r["target"] for r in result["unavailable_sources"]})
        with self.assertRaisesRegex(ValueError, "unavailable"):
            reader.read_source(result, "native/missing.inc")
        with self.assertRaisesRegex(ValueError, "Historical"):
            reader.read_source(result, "docs/history/engineering/old.md")
        historical = knowledge.Retriever(self.root, historical=True).query("storage retries")
        self.assertTrue(historical["hits"])
        self.assertTrue(all(h["authority"] == "historical-non-authoritative" for h in historical["hits"]))

    def test_changed_native_include_invalidates_old_context_and_identifies_working_bytes(self):
        reader = knowledge.Retriever(self.root)
        result = reader.query("storage retries")
        self.source.write_text("// Current executable contract\nconst int RETRIES = 7;\n")
        with self.assertRaisesRegex(ValueError, "Stale"):
            reader.query("storage retries")
        with self.assertRaisesRegex(ValueError, "Stale"):
            reader.read_source(result, "native/transaction.inc")
        fresh = knowledge.Retriever(self.root)
        observed = fresh.read_source(fresh.query("storage retries"), "native/transaction.inc")
        self.assertIn("RETRIES = 7", observed["text"])
        self.assertFalse(observed["source_reference"]["matches_commit"])
        self.assertIsNone(observed["source_reference"]["immutable_ref"])
        self.assertEqual(observed["source_reference"]["source_state"], "working-tree-only")

    def test_nonstandard_linked_source_suffixes_cannot_evade_freshness(self):
        for name in ("shader.gdshader", "project.cfg", "engine.unknown", "build-input"):
            with self.subTest(name=name):
                relative = "native/" + name
                source = self.write(relative, "original bytes\n")
                self.current.write_text(document("# Storage\nRetries. [Source](../../" + relative + ")\n"))
                reader = knowledge.Retriever(self.root)
                result = reader.query("retries")
                source.write_text("modified bytes\n")
                with self.assertRaisesRegex(ValueError, "Stale"):
                    reader.read_source(result, relative)

    def test_holdout_report_cannot_overwrite_sealed_input_or_alias(self):
        original = self.fixture.read_bytes()
        outputs = [self.fixture]
        alias = self.directory / "alias.json"
        try:
            alias.symlink_to(self.fixture)
            outputs.append(alias)
        except OSError:
            pass
        for output in outputs:
            with self.subTest(output=output), self.assertRaises(ValueError):
                holdout.run(self.root, self.fixture, self.seal, "reference", output)
            self.assertEqual(self.fixture.read_bytes(), original)

    def test_context_sidecar_cannot_overwrite_sealed_input(self):
        sealed = self.directory / "report.contexts.json"
        sealed.write_bytes(self.fixture.read_bytes())
        original = sealed.read_bytes()
        with self.assertRaises(ValueError):
            holdout.run(self.root, sealed, self.seal, "reference", self.directory / "report.json", contexts=True)
        self.assertEqual(sealed.read_bytes(), original)
        self.assertFalse((self.directory / "report.json").exists())

    def test_report_cannot_replace_source_when_output_was_mistyped(self):
        for output in (self.source, self.current):
            original = output.read_bytes()
            with self.subTest(output=output), self.assertRaises(ValueError):
                holdout.run(self.root, self.fixture, self.seal, "reference", output)
            self.assertEqual(output.read_bytes(), original)

    def test_custody_ignores_conflicting_working_bytes_and_refuses_substituted_provenance(self):
        original = self.source.read_bytes()
        manifest = custody.create(self.root, self.commit, ["native/transaction.inc"])
        self.source.write_text("uncommitted conflicting implementation\n")
        output = self.directory / "recovered.inc"
        receipt = custody.extract(self.root, manifest, "native/transaction.inc", output, expected_commit=self.commit)
        self.assertEqual(receipt["status"], "passed")
        self.assertEqual(receipt["acceptance"], "not-inferred")
        self.assertEqual(output.read_bytes(), original)
        self.assertEqual(self.source.read_text(), "uncommitted conflicting implementation\n")
        altered = copy.deepcopy(manifest)
        altered["items"][0]["sha256"] = "f" * 64
        with self.assertRaises(ValueError):
            custody.verify(self.root, altered, expected_commit=self.commit)
        with self.assertRaises(ValueError):
            custody.verify(self.root, manifest, expected_commit="f" * 40)
        with self.assertRaises(custody.EvidenceUnavailable):
            custody.create(self.root, "f" * 40, ["native/transaction.inc"])

    def test_custody_cleanup_failure_reports_committed_bytes_truthfully(self):
        original = self.source.read_bytes()
        manifest = custody.create(self.root, self.commit, ["native/transaction.inc"])
        output = self.directory / "recovered.inc"
        with patch.object(Path, "unlink", side_effect=PermissionError("controlled cleanup refusal")):
            receipt = custody.extract(self.root, manifest, "native/transaction.inc", output, expected_commit=self.commit)
        self.assertEqual(receipt["status"], "passed")
        self.assertTrue(receipt["output"]["committed"])
        self.assertEqual(receipt["output"]["cleanup"], "retained-stage")
        retained = Path(receipt["output"]["retained_stage"])
        self.assertEqual(retained.read_bytes(), original)
        self.assertEqual(output.read_bytes(), original)
        self.assertIn("cleanup refusal", receipt["output"]["warning"])
        retained.unlink()

    def test_custody_dual_failure_preserves_target_and_primary_error(self):
        manifest = custody.create(self.root, self.commit, ["native/transaction.inc"])
        output = self.directory / "recovered.inc"
        with patch.object(custody.os, "link", side_effect=PermissionError("primary publication refusal")), \
             patch.object(Path, "unlink", side_effect=PermissionError("secondary cleanup refusal")):
            with self.assertRaises(custody.CustodyOutputError) as caught:
                custody.extract(self.root, manifest, "native/transaction.inc", output, expected_commit=self.commit)
        self.assertFalse(output.exists())
        self.assertIn("primary publication refusal", str(caught.exception.primary_error))
        retained = Path(caught.exception.retained_stage)
        self.assertEqual(retained.read_bytes(), self.source.read_bytes())
        retained.unlink()
        retry = custody.extract(self.root, manifest, "native/transaction.inc", output, expected_commit=self.commit)
        self.assertTrue(retry["output"]["committed"])
        self.assertEqual(retry["output"]["cleanup"], "retired")


if __name__ == "__main__":
    unittest.main()
