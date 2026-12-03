#!/usr/bin/env python3
"""Custody controls using the authenticated sequence-2 expected specification."""
import copy
import importlib.util
import json
from pathlib import Path
import unittest

ROOT=Path(__file__).resolve().parents[2]
SPEC=ROOT/"docs/audits/mainline-convergence-002/sequence-2-evaluator-expected.json"
module_spec=importlib.util.spec_from_file_location(
    "evaluator_reader",ROOT/"tools/mainline_convergence/verify_evaluator_execution.py")
reader=importlib.util.module_from_spec(module_spec)
module_spec.loader.exec_module(reader)

class ExpectedCustody(unittest.TestCase):
    def setUp(self):
        self.expected=json.loads(SPEC.read_bytes())

    def test_actual_external_provider_spec(self):
        self.assertEqual(reader.validate_expected(self.expected)["source"],
                         "1d92833f4429a88b2e798f54a9c3758193657da2")

    def refuses(self,mutate):
        value=copy.deepcopy(self.expected)
        mutate(value)
        with self.assertRaises((ValueError,KeyError,TypeError)):
            reader.validate_expected(value)

    def test_foreign_application_source(self):
        self.refuses(lambda value:value.update(source="0"*40))

    def test_missing_graphical_phase(self):
        self.refuses(lambda value:value["executions"].pop("graphical"))

    def test_missing_required_case(self):
        self.refuses(lambda value:value["executions"]["headless"]["cases"].pop())

    def test_provider_archive_digest_differs(self):
        self.refuses(lambda value:value["executions"]["headless"].update(sha256="0"*64))

    def test_wrong_producer_attempt(self):
        self.refuses(lambda value:value["executions"]["graphical"]["provider_job"].update(run_attempt=2))

    def test_artifact_outside_producer_window(self):
        self.refuses(lambda value:value["executions"]["graphical"]["provider_artifact"].update(
            created_at="2000-01-01T00:00:00Z"))

    def test_failed_original_producer(self):
        self.refuses(lambda value:value["executions"]["headless"]["provider_job"].update(conclusion="failure"))

    def test_receipt_derived_pins_are_unregistered(self):
        self.refuses(lambda value:value["provenance"].update(expected_values_origin="tested receipt"))

    def test_duplicate_json_member(self):
        with self.assertRaises(ValueError):
            reader.strict_json('{"source":"one","source":"two"}')

    def test_nonfinite_json(self):
        with self.assertRaises(ValueError):
            reader.strict_json('{"seconds":NaN}')

if __name__=="__main__":
    unittest.main()
