"""Adversarial boundaries for the new candidate custody and extraction path."""
from __future__ import annotations

import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import common as c


class CustodyRefusals(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)

    def fixture(self):
        runtime = self.root / "runtime"
        (runtime / "native").mkdir(parents=True)
        (runtime / "cli").mkdir()
        native = runtime / "native" / c.EXTENSIONS["windows"]
        cli = runtime / "cli" / c.CLI_PATHS["windows"]
        native.write_bytes(b"test-native-bytes")
        cli.write_bytes(b"test-cli-bytes")
        compiled = {"native/include/material.hpp": "1" * 64}
        definition = {"native/include/material.hpp": "2" * 64}
        source = {"source_commit": "a" * 40, "source_tree": "b" * 40,
                  "compiled_inputs_sha256": compiled,
                  "native_definition_sha256": "3" * 64,
                  "native_definition_inputs_sha256": definition}
        context = {"repository": "techrote/cybersand", "branch": c.BRANCH,
                   "workflow": c.WORKFLOW, "run_id": "123", "run_attempt": "1",
                   "url": "https://github.com/techrote/cybersand/actions/runs/123"}
        c.write(runtime / "native/PUBPRES-RUNTIME.json", {
            "returncode": 0, "timed_out": False, "source_commit": source["source_commit"],
            "source_tree": source["source_tree"], "runtime_sha256": c.sha(native),
            "toolchain_drift_allowed": False})
        record = {"schema": c.SCHEMA, "status": "PASS", "platform": "windows", **source,
                  "build_context": context, "native_sha256": c.sha(native), "cli_sha256": c.sha(cli),
                  "files_sha256": c.inventory(runtime)}
        c.write(runtime / c.NAME, record)
        return runtime, source, context, record

    def test_application_successor_preserves_explicit_original_producer(self):
        runtime, original, context, record = self.fixture()
        current = dict(original, source_commit="c" * 40, source_tree="d" * 40)
        consumer = dict(context, run_id="456", url=context["url"].replace("123", "456"))
        request = {"mode": "reuse", "producer": {"run_id": "123", "run_attempt": "1",
                   "source_commit": original["source_commit"],
                   "manifest_sha256": {"windows": c.sha(runtime / c.NAME)}}}
        with patch.object(c, "source", return_value=current), patch.object(c, "context", return_value=consumer), \
                patch.object(c, "request", return_value=request):
            result = c.verify_runtime(runtime)
            self.assertEqual(result["source_commit"], original["source_commit"])
            self.assertNotEqual(result["source_commit"], current["source_commit"])
            request["producer"]["run_attempt"] = "2"
            with self.assertRaisesRegex(ValueError, "explicitly authenticated producer"):
                c.verify_runtime(runtime)

    def test_one_changed_native_input_forces_rebuild(self):
        runtime, source, _, _ = self.fixture()
        changed = copy.deepcopy(source)
        changed["compiled_inputs_sha256"]["native/include/material.hpp"] = "9" * 64
        with patch.object(c, "source", return_value=changed):
            with self.assertRaisesRegex(ValueError, "requires rebuild"):
                c.verify_runtime(runtime, same_run=False)

    def test_corrective_integration_cannot_relabel_original_branch_runtime(self):
        runtime, source, context, record = self.fixture()
        producer = dict(context, branch=c.OWNER_BRANCH, workflow=c.OWNER_WORKFLOW)
        record['build_context'] = producer
        c.write(runtime / c.NAME, record)
        consumer = dict(producer, branch='codex/admit-refinement')
        with patch.object(c, 'source', return_value=source), patch.object(c, 'context', return_value=consumer), \
                patch.object(c, 'request', return_value={'mode': 'build'}):
            with self.assertRaisesRegex(ValueError, 'Producer and consumer run/attempt differ'):
                c.verify_runtime(runtime)
            record['build_context'] = consumer
            c.write(runtime / c.NAME, record)
            self.assertEqual(c.verify_runtime(runtime)['build_context']['branch'], 'codex/admit-refinement')

    def test_one_changed_definition_input_forces_rebuild(self):
        runtime, source, _, _ = self.fixture()
        changed = copy.deepcopy(source)
        changed["native_definition_inputs_sha256"]["native/include/material.hpp"] = "9" * 64
        with patch.object(c, "source", return_value=changed):
            with self.assertRaisesRegex(ValueError, "requires rebuild"):
                c.verify_runtime(runtime, same_run=False)

    def test_post_receipt_binary_mutation_is_rejected(self):
        runtime, source, _, _ = self.fixture()
        (runtime / "cli" / c.CLI_PATHS["windows"]).write_bytes(b"different bytes")
        with patch.object(c, "source", return_value=source):
            with self.assertRaisesRegex(ValueError, "Immutable file differs"):
                c.verify_runtime(runtime, same_run=False)

    def test_relabelled_native_source_is_rejected_even_with_updated_inventory(self):
        runtime, source, _, record = self.fixture()
        path = runtime / "native/PUBPRES-RUNTIME.json"
        native = json.loads(path.read_text())
        native["source_commit"] = "f" * 40
        c.write(path, native)
        record["files_sha256"]["native/PUBPRES-RUNTIME.json"] = c.sha(path)
        c.write(runtime / c.NAME, record)
        with patch.object(c, "source", return_value=source):
            with self.assertRaisesRegex(ValueError, "producer/source mismatch"):
                c.verify_runtime(runtime, same_run=False)

    def test_zip_traversal_and_windows_case_collisions_are_rejected(self):
        for index, names in enumerate((("../outside",), ("C:/outside",), ("a\\outside",),
                                       ("Runtime.dll", "runtime.dll"))):
            with self.subTest(names=names):
                archive = self.root / (str(index) + ".zip")
                with zipfile.ZipFile(archive, "w") as zipped:
                    for name in names:
                        zipped.writestr(name, b"payload")
                with self.assertRaisesRegex(ValueError, "Unsafe ZIP member|Duplicate ZIP member"):
                    c.extract(archive, self.root / ("extracted" + str(index)))
        self.assertFalse((self.root / "outside").exists())

    def test_verified_fresh_extraction_detects_subsequent_corruption(self):
        archive = self.root / "clean.zip"
        with zipfile.ZipFile(archive, "w") as zipped:
            zipped.writestr("godot/source.gd", b"exact source\n")
        destination = self.root / "Independent extraction"
        c.extract(archive, destination)
        inventory = {"godot/source.gd": hashlib.sha256(b"exact source\n").hexdigest()}
        c.verify_inventory(destination, inventory)
        (destination / "godot/source.gd").write_bytes(b"other source\n")
        with self.assertRaisesRegex(ValueError, "Immutable file differs"):
            c.verify_inventory(destination, inventory)


if __name__ == "__main__":
    unittest.main()
