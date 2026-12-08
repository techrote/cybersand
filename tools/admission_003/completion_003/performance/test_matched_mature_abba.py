#!/usr/bin/env python3
"""Adverse custody and original-loop controls for the matched Mature consumer."""
import ast
import copy
import hashlib
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest import mock
import warnings
import zipfile

import matched_mature_abba as subject


def producers():
    rows, custody = {}, {}
    for index, arm in enumerate(("G", "N")):
        inputs = {p: values[index] for p, values in subject.original.NATIVE_CHANGES.items()}
        inputs["native/include/unchanged.hpp"] = "a" * 64
        digest = ("1" if arm == "G" else "2") * 64
        rows[arm] = {"source": subject.original.SOURCES[arm], "tree": subject.original.TREES[arm],
                     "compiled_inputs": inputs, "native_sha256": digest,
                     "toolchain_sha256": "3" * 64, "rapier_sha256": "4" * 64}
        custody[arm] = {"native": {"manifest": {"source_inputs": inputs, "sha256": digest}}}
    return rows, {"runtime_custody": custody}


class MatchedProducers(unittest.TestCase):
    def test_genuine_new_g_hash_is_not_relabelled_as_old_dab1(self):
        rows, proof = producers()
        self.assertNotEqual(rows["G"]["native_sha256"], subject.original.BASE_NATIVE["windows"])
        self.assertEqual(subject.compare_producers(rows, "windows", verified=proof), sorted(subject.original.NATIVE_CHANGES))
        with self.assertRaises(ValueError):
            subject.original.compare_producers(rows, "windows")

    def test_forged_actual_native_refused(self):
        rows, proof = producers()
        rows["G"]["native_sha256"] = "9" * 64
        with self.assertRaises(ValueError): subject.compare_producers(rows, "windows", verified=proof)

    def test_source_or_tree_cannot_be_relabelled(self):
        for field in ("source", "tree"):
            rows, proof = producers()
            rows["N"][field] = rows["G"][field]
            with self.subTest(field=field), self.assertRaises(ValueError):
                subject.compare_producers(rows, "windows", verified=proof)

    def test_unknown_native_input_change_refused(self):
        rows, proof = producers()
        rows["N"]["compiled_inputs"]["native/include/unchanged.hpp"] = "b" * 64
        with self.assertRaises(ValueError): subject.compare_producers(rows, "windows", verified=proof)

    def test_wrong_reviewed_native_hash_refused(self):
        rows, proof = producers()
        rows["N"]["compiled_inputs"]["native/src/world.cpp"] = "b" * 64
        with self.assertRaises(ValueError): subject.compare_producers(rows, "windows", verified=proof)

    def test_toolchain_and_rapier_drift_refused(self):
        for key in ("toolchain_sha256", "rapier_sha256"):
            rows, proof = producers()
            rows["N"][key] = "9" * 64
            with self.subTest(key=key), self.assertRaises(ValueError):
                subject.compare_producers(rows, "windows", verified=proof)

    def test_wrong_platform_and_identical_binary_refused(self):
        rows, proof = producers()
        with self.assertRaises(ValueError): subject.compare_producers(rows, "linux", verified=proof)
        rows["N"]["native_sha256"] = rows["G"]["native_sha256"]
        proof["runtime_custody"]["N"]["native"]["manifest"]["sha256"] = rows["G"]["native_sha256"]
        with self.assertRaises(ValueError): subject.compare_producers(rows, "windows", verified=proof)

    def test_original_complete_case_loop_is_literal_except_explicit_checks(self):
        source = (subject.ROOT / subject.original.SELF).read_text()
        function = next(n for n in ast.parse(source).body if isinstance(n, ast.FunctionDef) and n.name == "run")
        self.assertEqual([a.arg for a in function.args.kwonlyargs], ["producer_validator", "observer_validator"])
        self.assertEqual([n.targets[0].id for n in function.body[:2]], ["check_producers", "check_observer"])
        function.args.kwonlyargs, function.args.kw_defaults = [], []
        function.body = function.body[2:]
        class RestoreNames(ast.NodeTransformer):
            def visit_Name(self, node):
                node.id = {"check_producers": "compare_producers", "check_observer": "observer_identity"}.get(node.id, node.id)
                return node
        function = RestoreNames().visit(function)
        digest = hashlib.sha256(ast.dump(function, include_attributes=False).encode()).hexdigest()
        # Independently derived from the published d43 original wrapper bytes.
        self.assertEqual(digest, "3c4807efd6897b5d71aa223dedd9b77655802d3fd4eba7bba104a1677e9e5d47")


class ForwardedArchive(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.observer = {"source": "f" * 40, "tree": "e" * 40}
        self.args = SimpleNamespace(acquired=self.root, producer_run=subject.PRODUCER_RUN, producer_attempt=1, pair_artifact_id=456)
        self.pair_root = self.root / "matched"
        self.payload = self.pair_root / "pair"
        for arm in ("G", "N"):
            for directory in (self.payload / arm, self.root / arm / "native-candidate-windows"):
                directory.mkdir(parents=True)
                (directory / "native.dll").write_bytes(arm.encode())
        (self.payload / "pair.json").write_text("{}")
        self.archive = self.pair_root / "456-original.zip"
        self.write_archive()
        provider = {"observer_source": subject.PRODUCER_SOURCE, "job_conclusion": "success", "run_id": subject.PRODUCER_RUN,
                    "attempt": 1, "job_id": subject.PRODUCER_JOB, "event": "push", "branch": subject.matched.BRANCH,
                    "workflow": subject.matched.WORKFLOW}
        self.acquisition = {"status": "passed", "source": subject.PRODUCER_SOURCE, "provider": provider,
                            "artifact": {"artifact_id": 456, "sha256": subject.sha(self.archive), "bytes": self.archive.stat().st_size}}
        mock.patch.object(subject, "PAIR_ARTIFACT", (456, self.archive.stat().st_size, subject.sha(self.archive))).start()
        self.own = {"status": "passed", "observer": self.observer, "platform": "windows", "producer_source": subject.PRODUCER_SOURCE}
        self.persist()
        self.verified = {"provider": {**provider, "observer_tree": subject.PRODUCER_TREE}}
        self.verify = mock.patch.object(subject.matched, "verify_payload", return_value=self.verified).start()
        self.addCleanup(mock.patch.stopall)

    def write_archive(self, *, duplicate=False):
        with warnings.catch_warnings(), zipfile.ZipFile(self.archive, "w") as archive:
            warnings.simplefilter("ignore")
            for file in self.payload.rglob("*"):
                if file.is_file(): archive.write(file, file.relative_to(self.payload).as_posix())
            if duplicate: archive.writestr("pair.json", "{}")

    def persist(self):
        subject.save(self.pair_root / "acquisition.json", self.acquisition)
        self.own["matched_acquisition_sha256"] = subject.sha(self.pair_root / "acquisition.json")
        subject.save(self.root / "acquisition.json", self.own)

    def check(self):
        return subject.verify_pair(self.args, {"G": self.root / "g-app", "N": self.root / "n-app"}, self.observer)

    def test_all_bytes_and_original_verifier_are_required(self):
        self.assertEqual(self.check(), self.verified)
        self.verify.assert_called_once()

    def test_other_consumer_or_producer_rejected(self):
        for key in ("observer", "producer_source"):
            previous = copy.deepcopy(self.own)
            self.own[key] = {} if key == "observer" else "0" * 40
            self.persist()
            with self.subTest(key=key), self.assertRaises(ValueError): self.check()
            self.own = previous

    def test_provider_attempt_or_tree_rejected(self):
        self.acquisition["provider"]["attempt"] = 2
        self.persist()
        with self.assertRaises(ValueError): self.check()
        self.acquisition["provider"]["attempt"] = 1
        self.persist()
        self.verified["provider"]["observer_tree"] = "0" * 40
        with self.assertRaises(ValueError): self.check()

    def test_changed_retained_zip_rejected(self):
        with self.archive.open("ab") as stream: stream.write(b"trailing-change")
        with self.assertRaises(ValueError): self.check()

    def test_duplicate_or_extra_archive_member_rejected(self):
        self.write_archive(duplicate=True)
        self.acquisition["artifact"].update(sha256=subject.sha(self.archive), bytes=self.archive.stat().st_size)
        self.persist()
        with mock.patch.object(subject, "PAIR_ARTIFACT", (456, self.archive.stat().st_size, subject.sha(self.archive))):
            with self.assertRaisesRegex(ValueError, "Complete unique"): self.check()

    def test_extracted_member_change_rejected(self):
        (self.payload / "G/native.dll").write_bytes(b"changed")
        with self.assertRaises(ValueError): self.check()

    def test_consumed_original_manifest_directory_change_rejected(self):
        (self.root / "N/native-candidate-windows/extra.json").write_text("{}")
        with self.assertRaises(ValueError): self.check()

    def test_source_specific_actual_original_validator_failure_is_not_ignored(self):
        self.verify.side_effect = ValueError("Original153/full163 refused")
        with self.assertRaisesRegex(ValueError, "Original153/full163"): self.check()


if __name__ == "__main__":
    unittest.main()
