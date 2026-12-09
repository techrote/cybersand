#!/usr/bin/env python3
"""Owner-request routing cannot rewrite original jobs or publication frontier."""
import hashlib
import json
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[4]
sys.path[:0] = [str(ROOT / "tools/ci"), str(ROOT / "tools/rapier_production"),
               str(ROOT / "tools/rapier_synthesis")]
import yaml
from check_ci_scheduling_policy import WorkflowLoader
from runtime_publication import PUBLICATION_FILES

BRANCH = "integration/cumulative-foundation-performance-closure-002"


def workflow(name):
    return yaml.load((ROOT / ".github/workflows" / name).read_text(), Loader=WorkflowLoader)


def job_digest(data):
    return hashlib.sha256(json.dumps(data["jobs"], sort_keys=True, separators=(",", ":")).encode()).hexdigest()


class OriginalWorkflowRoutes(unittest.TestCase):
    def test_issue49_job_and_all_original_steps_remain_exact(self):
        issue = workflow("issue49-water-apparatus.yml")
        self.assertIn("workflow_call", issue["on"])
        # Original L jobs: runner, draft guard, all commands, watchdogs and
        # retention. Only the event registration is extended.
        self.assertEqual(job_digest(issue), "65aea01585980c936e79a2a907e9e01178e843bcacf4c3232b0aaf4a57468011")
        caller = workflow("cumulative-foundation-full-002.yml")
        self.assertEqual(caller["jobs"]["full-issue49"],
                         {"uses":"./.github/workflows/issue49-water-apparatus.yml"})
        self.assertEqual(caller["on"]["push"]["branches"], [BRANCH])
        self.assertEqual(caller["on"]["push"]["paths"], [".github/foundation-full-002-request.json"])

    def test_published_runtime_route_keeps_exact_eight_path_frontier_and_jobs(self):
        published = workflow("cumulative-production-published-runtime.yml")
        self.assertIn(BRANCH, published["on"]["push"]["branches"])
        self.assertEqual(len(published["on"]["push"]["branches"]), 4)
        self.assertEqual(sorted(published["on"]["push"]["paths"]), PUBLICATION_FILES)
        self.assertEqual(len(PUBLICATION_FILES), 8)
        self.assertEqual(job_digest(published), "d28477b7192abdfe54dcf86252d38a3e58f880b580d40b9e2549551ba7bcf701")
        # There is no request-JSON or wildcard route that creates a ninth
        # permitted publication path or bypasses original frontier validation.
        self.assertFalse(any("request" in name or "*" in name for name in published["on"]["push"]["paths"]))


if __name__ == "__main__":
    unittest.main()
