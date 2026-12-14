#!/usr/bin/env python3
"""Inventory completeness and conservative retirement controls."""
from __future__ import annotations

import json
from pathlib import Path
import subprocess
import tempfile
import unittest

import workflow_inventory as inventory


class InventoryTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="cybersand-workflow-inventory-")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)

    def write(self, path, content):
        file = self.root / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(content, encoding="utf-8")

    def workflow(self, filename, command="python tools/lab/run.py", trigger="workflow_dispatch:"):
        self.write(".github/workflows/" + filename,
                   f"name: fixture\non:\n  {trigger}\njobs:\n  check:\n    runs-on: ubuntu-24.04\n"
                   f"    steps:\n      - run: {command}\n")

    def test_all_workflows_and_tools_are_inventoried_not_only_references(self):
        self.workflow("one.yml")
        self.workflow("two.yml", "python tools/unknown/other.py")
        self.write("tools/lab/run.py", "print('fixture')\n")
        self.write("tools/unknown/other.py", "print('other')\n")
        self.write("tools/forgotten/retain.py", "print('retain me')\n")
        self.write("tools/lab/request.json", '{"source": "fixture"}\n')
        result = inventory.inventory(self.root)
        self.assertEqual(result["workflow_count"], 2)
        self.assertEqual(result["tool_count"], 3)
        self.assertEqual(result["support_input_count"], 1)
        self.assertEqual(result["support_inputs"][0]["path"], "tools/lab/request.json")
        self.assertEqual(result["support_inputs"][0]["retirement"], "retain")
        unknown = next(row for row in result["tools"] if "forgotten" in row["path"])
        self.assertEqual(unknown["classification"], "unknown-applicability-requiring-investigation")
        self.assertEqual(unknown["retirement"], "retain")

    def test_canonical_reference_propagates_through_literal_python_import(self):
        self.workflow("gdextension.yml")
        self.write("tools/lab/run.py", "import helper\n")
        self.write("tools/lab/helper.py", "VALUE = 1\n")
        result = inventory.inventory(self.root)
        helper = next(row for row in result["tools"] if row["path"].endswith("helper.py"))
        self.assertEqual(helper["classification"], "active-canonical-qualification")
        self.assertEqual(helper["workflow_reference_ids"], [0])
        self.assertEqual(result["workflows"][0]["path"], ".github/workflows/gdextension.yml")

    def test_unittest_directory_discovery_retains_every_matching_module(self):
        self.workflow("tests.yml", "python -m unittest discover -s tools/lab -p 'test_*.py'")
        self.write("tools/lab/test_a.py", "pass\n")
        self.write("tools/lab/test_b.py", "pass\n")
        self.write("tools/lab/not_a_test.py", "pass\n")
        result = inventory.inventory(self.root)
        referenced = result["workflows"][0]["direct_tool_references"]
        self.assertEqual(referenced, ["tools/lab/test_a.py", "tools/lab/test_b.py"])

    def test_identical_bytes_are_candidates_not_authorized_removal(self):
        self.workflow("tests.yml")
        self.write("tools/one/tool.py", "from common import local\n")
        self.write("tools/two/tool.py", "from common import local\n")
        result = inventory.inventory(self.root)
        self.assertEqual(result["identical_tool_bytes_candidates"], [["tools/one/tool.py", "tools/two/tool.py"]])
        self.assertTrue(all(row["retirement"] == "retain" for row in result["tools"]))

    def test_reusable_workflow_reference_is_preserved(self):
        self.write(".github/workflows/caller.yml", "name: caller\non: workflow_dispatch\njobs:\n  child:\n    uses: ./.github/workflows/child.yml\n")
        self.workflow("child.yml", trigger="workflow_call:")
        result = inventory.inventory(self.root)
        child = next(row for row in result["workflows"] if row["path"].endswith("child.yml"))
        self.assertEqual(child["classification"], "useful-reusable-infrastructure")
        self.assertEqual(child["reusable_callers"], [".github/workflows/caller.yml#child"])

    def test_unknown_execution_route_stays_unresolved(self):
        self.workflow("unknown.yml", trigger="future_event:")
        result = inventory.inventory(self.root)
        self.assertEqual(result["workflows"][0]["classification"], "unknown-applicability-requiring-investigation")

    def test_branch_only_historical_name_is_not_assumed_current_or_obsolete(self):
        self.workflow("branch-only.yml", trigger="push:\n    branches: [qualification/old-checkpoint]")
        result = inventory.inventory(self.root)
        self.assertEqual(result["workflows"][0]["classification"], "unknown-applicability-requiring-investigation")
        self.assertIn("retain", result["workflows"][0]["retirement"])

    def test_dynamic_matrix_is_not_reported_as_one_executed_job(self):
        self.write(".github/workflows/dynamic.yml", "name: dynamic\non: workflow_dispatch\njobs:\n  matrix:\n    runs-on: ubuntu-24.04\n    strategy:\n      fail-fast: false\n      max-parallel: 2\n      matrix: ${{ fromJSON(needs.plan.outputs.matrix) }}\n    steps:\n      - run: true\n")
        row = inventory.inventory(self.root)["workflows"][0]
        self.assertEqual(row["unresolved_matrices"], ["matrix"])
        self.assertEqual(row["known_instances_before_conditions"], 0)

    def test_duplicate_yaml_keys_are_rejected_by_canonical_parser(self):
        self.write(".github/workflows/invalid.yml", "name: duplicate\non: push\njobs:\n  a:\n    runs-on: ubuntu-24.04\n    runs-on: windows-2022\n")
        with self.assertRaisesRegex(ValueError, "duplicate YAML key"):
            inventory.inventory(self.root)

    def test_historical_replay_not_relabelled_current_qualification(self):
        self.workflow("gip014-goblin-002-historical.yml")
        result = inventory.inventory(self.root)
        self.assertEqual(result["workflows"][0]["classification"], "historical-evidence-only")

    def test_sparse_or_missing_tracked_sources_stay_in_complete_inventory(self):
        self.workflow("one.yml")
        self.write("tools/lab/run.py", "print('retained')\n")
        def git(*args):
            return subprocess.check_output(["git", "-C", str(self.root), "-c", "commit.gpgsign=false", *args],
                                           stderr=subprocess.PIPE, timeout=30)
        git("init", "-q")
        git("config", "user.name", "Inventory fixture")
        git("config", "user.email", "inventory@example.invalid")
        git("add", ".")
        git("commit", "-qm", "inventory")
        (self.root / "tools/lab/run.py").unlink()
        result = inventory.inventory(self.root)
        self.assertEqual(result["tool_count"], 1)
        self.assertEqual(result["missing_materialized_tool_sources"], ["tools/lab/run.py"])
        self.assertEqual(result["tools"][0]["retirement"], "retain")
        self.assertIsNone(result["tools"][0]["sha256"])
        self.assertEqual(len(result["tools"][0]["git_blob"]), 40)


if __name__ == "__main__":
    unittest.main()
