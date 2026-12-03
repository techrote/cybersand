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


class ExactLauncherCustody(unittest.TestCase):
    def setUp(self):
        self.report={"package_path":r"D:\a\_temp\Independent cumulative evaluator with spaces",
            "launcher_working_directory":r"D:\a\cybersand\cybersand\build\unrelated-working-directory"}
        self.row={"command":["cmd.exe","/d","/c","call",
            r"D:\a\_temp\Independent cumulative evaluator with spaces\Open Workbench.cmd","--headless"],
            "working_directory":self.report["launcher_working_directory"]}

    def test_exact_shipped_modes(self):
        reader.verify_launcher_command(self.row,self.report,"headless")
        self.row["command"][-1]="--graphical-smoke"
        reader.verify_launcher_command(self.row,self.report,"graphical")

    def test_package_subdirectory_is_not_unrelated(self):
        self.report["launcher_working_directory"]=self.report["package_path"]+r"\child"
        with self.assertRaises(ValueError):
            reader.verify_launcher_locations(self.report)

    def test_package_ancestor_is_not_unrelated(self):
        self.report["launcher_working_directory"]=r"D:\a\_temp"
        with self.assertRaises(ValueError):
            reader.verify_launcher_locations(self.report)

    def test_relative_paths_refused(self):
        self.report["package_path"]=r"relative package"
        with self.assertRaises(ValueError):
            reader.verify_launcher_locations(self.report)

    def test_external_same_basename_launcher_refused(self):
        self.row["command"][4]=r"D:\unrelated\Open Workbench.cmd"
        with self.assertRaises(ValueError):
            reader.verify_launcher_command(self.row,self.report,"headless")

    def test_wrong_mode_refused(self):
        self.row["command"][-1]="--graphical-smoke"
        with self.assertRaises(ValueError):
            reader.verify_launcher_command(self.row,self.report,"headless")

    def test_missing_call_token_refused(self):
        self.row["command"].remove("call")
        with self.assertRaises(ValueError):
            reader.verify_launcher_command(self.row,self.report,"headless")

if __name__=="__main__":
    unittest.main()
