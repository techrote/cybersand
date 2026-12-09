#!/usr/bin/env python3
"""Source lease and ambiguous-request controls; no real workflow dispatch."""
import copy
import unittest

import workflow_relay as relay


class RelayControls(unittest.TestCase):
    def setUp(self):
        self.source = "a" * 40
        self.pr = {"number": 966, "state": "open", "head": {"ref": relay.BRANCH, "sha": self.source}}
        self.ref = {"ref": "refs/heads/" + relay.BRANCH, "object": {"sha": self.source}}
        self.run = {"id": 9, "head_sha": self.source, "head_branch": relay.BRANCH,
            "event": "workflow_dispatch", "path": ".github/workflows/cumulative-foundation-full-002.yml"}

    def test_exact_pr_and_branch_lease_required(self):
        relay.validate_remote(self.pr, self.ref, self.source)

    def test_stale_pr_head_refused(self):
        self.pr["head"]["sha"] = "b" * 40
        with self.assertRaises(ValueError):
            relay.validate_remote(self.pr, self.ref, self.source)

    def test_raced_branch_ref_refused(self):
        self.ref["object"]["sha"] = "b" * 40
        with self.assertRaises(ValueError):
            relay.validate_remote(self.pr, self.ref, self.source)

    def test_closed_pr_refused(self):
        self.pr["state"] = "closed"
        with self.assertRaises(ValueError):
            relay.validate_remote(self.pr, self.ref, self.source)

    def test_prior_run_never_mistaken_for_dispatch_result(self):
        self.assertEqual(relay.new_runs([self.run], [9], self.source, "cumulative-foundation-full-002.yml"), [])

    def test_foreign_source_event_branch_or_workflow_refused(self):
        for field, value in (("head_sha", "b" * 40), ("event", "push"), ("head_branch", "other"), ("path", ".github/workflows/other.yml")):
            row = dict(self.run, **{field: value})
            with self.subTest(field=field):
                self.assertEqual(relay.new_runs([row], [], self.source, "cumulative-foundation-full-002.yml"), [])

    def test_multiple_new_runs_remain_ambiguous(self):
        rows = relay.new_runs([self.run, dict(self.run, id=10)], [], self.source, "cumulative-foundation-full-002.yml")
        self.assertEqual([row["id"] for row in rows], [9, 10])

    def test_candidate_requires_fresh_default_delivery(self):
        inputs = dict(relay.PHASES["candidate"])["cumulative-runtime-delivery-001.yml"]
        self.assertEqual(inputs, {"use_committed_selection": "false"})
        self.assertEqual(dict(relay.PHASES["selection"])["cumulative-runtime-delivery-001.yml"], {"use_committed_selection": "true"})

    def test_full_history_supplements_unchanged_complete_candidate_phase(self):
        self.assertEqual(relay.PHASES["full-history"], [("foundation-full-history-cost-002.yml", {})])
        self.assertEqual(relay.PHASES["candidate"], [
            ("cumulative-foundation-full-002.yml", {}),
            ("cumulative-foundation-001.yml", {}),
            ("foundation-presentation-002.yml", {}),
            ("foundation-full-history-cost-002.yml", {}),
            ("cumulative-runtime-delivery-001.yml", {"use_committed_selection": "false"}),
            ("issue49-water-apparatus.yml", {}),
            ("documentation.yml", {}),
        ])
        self.assertIn('"full-history"', relay.POWERSHELL)

    def test_full_history_readback_requires_its_exact_source_owned_workflow(self):
        selected = "foundation-full-history-cost-002.yml"
        row = dict(self.run, path=".github/workflows/" + selected)
        self.assertEqual(relay.new_runs([row], [], self.source, selected), [row])
        for changed in (dict(row, head_sha="b" * 40), dict(row, head_branch="other"),
                        dict(row, event="push"), self.run):
            self.assertEqual(relay.new_runs([changed], [], self.source, selected), [])


if __name__ == "__main__":
    unittest.main()
