#!/usr/bin/env python3
"""Adverse controls for matched scope, unchanged cases and terminal evidence."""
import copy
import hashlib
from pathlib import Path
import tempfile
import unittest

import godot_schedule_probe as probe


class ProbeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.document = probe.strict_json(probe.CASES.read_bytes())
        cls.discovered = probe.runner.discover_cases()
        cls.cases = probe.select_cases(cls.document, cls.discovered)

    def report(self, root, capacity=32):
        contracts = [probe.contracts.execution_contract(probe.runner.case_dict(case)) for case in self.cases]
        result = {"schema": probe.SCHEMA, "full_regression_qualification": False, "capacity": capacity,
                  "case_contracts": contracts, "case_contracts_sha256": probe.contracts.canonical_digest(contracts),
                  "source_inputs_before_sha256": "1" * 64, "source_inputs_after_sha256": "1" * 64,
                  "engine_path": "locked-godot", "project_path": str(probe.ROOT / "godot"),
                  "platform": "linux", "groups": []}
        for index, cases in enumerate(probe.layout(self.cases, capacity)):
            folder = root / ("group-" + str(index)); folder.mkdir()
            group = {"directory": folder.name, "completed": True, "assigned_cases": [case.name for case in cases], "results": []}
            imported = probe.runner.Case("import", ("--editor", "--quit"), 1200, 3)
            for case in [imported, *cases]:
                log = folder / (case.name + ".log"); log.write_text("original terminal receipt\n")
                group["results"].append({"name": case.name, "role": "preflight" if case.name == "import" else "case",
                    "status": "passed", "returncode": 0, "natural_completion": True, "skip_messages": [],
                    "diagnostic_error": False,
                    "timeout_seconds": case.timeout, "requires_display": case.requires_display,
                    "command": probe.runner.case_command("locked-godot", case),
                    "log": log.name, "log_sha256": hashlib.sha256(log.read_bytes()).hexdigest()})
            result["groups"].append(group)
        return result

    def test_same_32_original_cases_and_independent_process_plan(self):
        production = probe.runner.scheduling.MAX_CASES_PER_SHARD
        with tempfile.TemporaryDirectory() as directory:
            for capacity in (16, 32):
                root = Path(directory) / str(capacity); root.mkdir()
                report = self.report(root, capacity)
                self.assertEqual(probe.validate_terminal(report, root), 32)
                self.assertEqual(sum(len(g["results"]) for g in report["groups"]), 32 + 32 // capacity)
                self.assertEqual(probe.runner.scheduling.MAX_CASES_PER_SHARD, production)

    def test_missing_duplicate_or_modified_original_scope_rejected(self):
        for change in ("missing", "duplicate", "deadline", "flags", "display"):
            with self.subTest(change=change):
                document = copy.deepcopy(self.document)
                if change == "missing": document["cases"].pop()
                elif change == "duplicate": document["cases"][1] = document["cases"][0]
                elif change == "deadline": document["cases"][0]["timeout_seconds"] += 1
                elif change == "flags": document["cases"][0]["flags"].append("--quit")
                else: document["cases"][0]["requires_display"] = True
                with self.assertRaises(ValueError): probe.select_cases(document, self.discovered)

    def test_failed_skipped_missing_corrupt_and_wrong_command_evidence_rejected(self):
        for change in ("failed", "skip", "unnatural", "missing", "duplicate", "deadline", "display", "command", "log", "drift", "group", "scope"):
            with self.subTest(change=change), tempfile.TemporaryDirectory() as directory:
                root = Path(directory); report = self.report(root)
                row = report["groups"][0]["results"][1]
                if change == "failed": row["status"] = "failed"
                elif change == "skip": row["skip_messages"] = ["SKIP"]
                elif change == "unnatural": row["natural_completion"] = False
                elif change == "missing": report["groups"][0]["results"].pop()
                elif change == "duplicate": report["groups"][0]["results"][2] = copy.deepcopy(row)
                elif change == "deadline": row["timeout_seconds"] += 1
                elif change == "display": row["requires_display"] = True
                elif change == "command": row["command"] = ["different-script"]
                elif change == "log": (root / "group-0" / row["log"]).write_text("corrupt")
                elif change == "drift": report["source_inputs_after_sha256"] = "2" * 64
                elif change == "group": report["groups"][0]["directory"] = "../outside"
                else: report["full_regression_qualification"] = True
                with self.assertRaises(ValueError): probe.validate_terminal(report, root)

    def test_capacity_override_restores_production_setting_on_failure(self):
        previous = probe.runner.scheduling.MAX_CASES_PER_SHARD
        with self.assertRaises(ValueError): probe.layout(self.cases, 0)
        self.assertEqual(probe.runner.scheduling.MAX_CASES_PER_SHARD, previous)

    def test_resealed_raw_error_and_skip_logs_are_not_success(self):
        for text in ("ERROR: original fixture failed\n", "SCRIPT ERROR: invalid operation\n", "SKIP unsupported fixture\n",
                     "original fixture skipped its assertions\n"):
            with self.subTest(text=text), tempfile.TemporaryDirectory() as directory:
                root = Path(directory); report = self.report(root)
                row = report["groups"][0]["results"][1]
                log = root / "group-0" / row["log"]
                log.write_text(text)
                row["log_sha256"] = hashlib.sha256(log.read_bytes()).hexdigest()
                self.assertEqual(row["status"], "passed")
                with self.assertRaisesRegex(ValueError, "raw log"):
                    probe.validate_terminal(report, root)

    def test_import_command_deadline_and_order_cannot_be_rewritten(self):
        for mutation in ("command", "deadline", "order", "duplicate"):
            with self.subTest(mutation=mutation), tempfile.TemporaryDirectory() as directory:
                root = Path(directory); report = self.report(root)
                rows = report["groups"][0]["results"]
                if mutation == "command": rows[0]["command"] = ["locked-godot", "--version"]
                elif mutation == "deadline": rows[0]["timeout_seconds"] += 1
                elif mutation == "order": rows[0], rows[1] = rows[1], rows[0]
                else: rows.append(copy.deepcopy(rows[0]))
                with self.assertRaises(ValueError):
                    probe.validate_terminal(report, root)

    def test_boolean_exit_and_nonboolean_completion_do_not_forge_success(self):
        for mutation in ("exit", "capacity", "completion", "diagnostic"):
            with self.subTest(mutation=mutation), tempfile.TemporaryDirectory() as directory:
                root = Path(directory); report = self.report(root)
                if mutation == "exit": report["groups"][0]["results"][1]["returncode"] = False
                elif mutation == "capacity": report["capacity"] = True
                elif mutation == "completion": report["groups"][0]["completed"] = 1
                else: report["groups"][0]["results"][1]["diagnostic_error"] = None
                with self.assertRaises(ValueError):
                    probe.validate_terminal(report, root)

    def test_symlinked_group_is_not_an_original_evidence_directory(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory); report = self.report(root)
            group = root / "group-0"; real = root / "elsewhere"
            group.rename(real)
            try:
                group.symlink_to(real, target_is_directory=True)
            except (OSError, NotImplementedError) as error:
                self.skipTest("This host cannot create the required real directory symlink: " + str(error))
            with self.assertRaisesRegex(ValueError, "symlink"):
                probe.validate_terminal(report, root)

    def test_resealed_report_contract_cannot_replace_registered_source(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory); report = self.report(root)
            report["case_contracts"][0]["flags"] = ["--script", "res://tests/different.gd"]
            report["case_contracts_sha256"] = probe.contracts.canonical_digest(report["case_contracts"])
            with self.assertRaisesRegex(ValueError, "original registered"):
                probe.validate_terminal(report, root)

    def test_unknown_execution_role_cannot_add_unmatched_work(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory); report = self.report(root)
            extra = copy.deepcopy(report["groups"][0]["results"][1])
            extra["role"] = "auxiliary"
            report["groups"][0]["results"].append(extra)
            with self.assertRaises(ValueError):
                probe.validate_terminal(report, root)

    def test_resealed_group_assignment_order_must_match_source_layout(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory); report = self.report(root, capacity=16)
            group = report["groups"][0]
            group["results"][1], group["results"][2] = group["results"][2], group["results"][1]
            group["assigned_cases"][0], group["assigned_cases"][1] = group["assigned_cases"][1], group["assigned_cases"][0]
            with self.assertRaisesRegex(ValueError, "deterministic source plan"):
                probe.validate_terminal(report, root)


if __name__ == "__main__":
    unittest.main()
