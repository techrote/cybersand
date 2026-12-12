"""Reject loss, relabelling or source substitution of the strict Water failure."""
from __future__ import annotations

import copy
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

import water_evidence as evidence


class StrictWaterEvidenceControls(unittest.TestCase):
    def test_actual_exit_and_original_failed_bytes_cannot_be_relabelled(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)

            def git(*args):
                return subprocess.check_output(["git", "-C", str(root), *args], text=True).strip()

            git("init", "-q")
            git("config", "user.name", "fixture")
            git("config", "user.email", "fixture@example.invalid")
            blobs = {evidence.COMPARATOR: b"unchanged strict comparator fixture\n",
                     evidence.PROBE: b"unchanged independent witness fixture\n"}
            for name, raw in blobs.items():
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(raw)
            git("add", ".")
            git("commit", "-qm", "qualified witness bytes")
            source, tree = git("rev-parse", "HEAD"), git("rev-parse", "HEAD^{tree}")
            strict = {"schema": "cumulative-010a-water-fidelity-v1", "pass": False,
                      "modes": {"launch": {"equality": {"config": False, "trajectory": True}}}, "errors": []}
            raw = json.dumps(strict).encode()
            stdout = ("CUMULATIVE_WATER_FIDELITY " +
                      json.dumps({key: strict[key] for key in ("pass", "modes", "errors")}) + "\n").encode()
            report = {"schema": evidence.STRICT_SCHEMA, "source_commit": source, "source_tree": tree,
                      "actual_exit_code": 1, "strict_whole_record_pass": False,
                      "parity_sha256": hashlib.sha256(raw).hexdigest(),
                      "stdout_sha256": hashlib.sha256(stdout).hexdigest(),
                      "comparator_sha256": hashlib.sha256(blobs[evidence.COMPARATOR]).hexdigest(),
                      "probe_sha256": hashlib.sha256(blobs[evidence.PROBE]).hexdigest()}

            def validate(record, payload=raw):
                return evidence.validate_strict_execution(record, payload, stdout, source_root=root,
                                                         candidate_commit=source, candidate_tree=tree)

            self.assertEqual(validate(report)["strict_whole_record_identity"], "FAIL")
            for field, value in (("actual_exit_code", 0), ("actual_exit_code", 2),
                                 ("actual_exit_code", True), ("actual_exit_code", "1"),
                                 ("strict_whole_record_pass", True), ("source_commit", "0" * 40),
                                 ("source_tree", "0" * 40), ("parity_sha256", "0" * 64),
                                 ("stdout_sha256", "0" * 64),
                                 ("comparator_sha256", "0" * 64), ("probe_sha256", "0" * 64)):
                changed = copy.deepcopy(report)
                changed[field] = value
                with self.subTest(field=field, value=value), self.assertRaises(ValueError):
                    validate(changed)
            for field in report:
                changed = copy.deepcopy(report)
                del changed[field]
                with self.subTest(missing=field), self.assertRaises(ValueError):
                    validate(changed)
            changed = copy.deepcopy(report)
            changed["owner_waived"] = True
            with self.assertRaises(ValueError):
                validate(changed)
            duplicate = json.dumps(report).replace('"actual_exit_code": 1',
                                                   '"actual_exit_code": 0, "actual_exit_code": 1').encode()
            with self.assertRaisesRegex(ValueError, "Duplicate"):
                validate(evidence.payload(duplicate))
            for field in ("pass", "trajectory"):
                terminal = {key: copy.deepcopy(strict[key]) for key in ("pass", "modes", "errors")}
                if field == "pass":
                    terminal["pass"] = 0
                else:
                    terminal["modes"]["launch"]["equality"]["trajectory"] = 1
                changed_stdout = ("CUMULATIVE_WATER_FIDELITY " + json.dumps(terminal) + "\n").encode()
                changed = dict(report, stdout_sha256=hashlib.sha256(changed_stdout).hexdigest())
                with self.subTest(coherent_numeric_boolean=field), self.assertRaisesRegex(ValueError, "terminal"):
                    evidence.validate_strict_execution(changed, raw, changed_stdout, source_root=root,
                                                       candidate_commit=source, candidate_tree=tree)
            for raw_report in ({"schema": "cumulative-010a-water-fidelity-v1", "pass": True, "errors": []},
                               {"schema": "cumulative-010a-water-fidelity-v1", "pass": False,
                                "errors": ["source drift"]}):
                payload = json.dumps(raw_report).encode()
                changed = dict(report, parity_sha256=hashlib.sha256(payload).hexdigest())
                with self.subTest(raw_report=raw_report), self.assertRaises(ValueError):
                    validate(changed, payload)


if __name__ == "__main__":
    unittest.main()
