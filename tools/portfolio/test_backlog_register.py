#!/usr/bin/env python3
"""Independent refusal controls for portfolio publication and owner decisions."""
from __future__ import annotations

import contextlib
import copy
import io
import json
from pathlib import Path
import tempfile
import unittest

import backlog_register as subject


MAIN = "1" * 40
MAIN_TREE = "2" * 40
HEAD = "3" * 40
SUCCESSOR = "4" * 40


def pull(number=877):
    return {
        "number": number, "title": "CI bounded compilation admission",
        "html_url": f"https://github.com/techrote/cybersand/pull/{number}",
        "state": "open", "draft": True, "body": "Independent review required.",
        "created_at": f"2026-12-03T01:10:{number % 60:02d}Z",
        "updated_at": "2026-12-04T12:00:00Z", "user": {"login": "techrote"},
        "labels": [],
        "base": {"sha": MAIN, "ref": "main", "repo": {"full_name": subject.REPOSITORY}},
        "head": {"sha": HEAD, "ref": f"admission/{number}", "repo": {"full_name": subject.REPOSITORY}},
    }


def main_capture():
    return {
        "name": "main",
        "commit": {"sha": MAIN, "commit": {"tree": {"sha": MAIN_TREE}}},
        "_links": {"self": "https://api.github.com/repos/techrote/cybersand/branches/main"},
    }


def review():
    return {
        "number": 877, "head": HEAD,
        "classification": "TARGETED CORRECTION REQUIRED",
        "review_scope": "source-inspected", "confidence": "high",
        "classification_reason": "Specific independent reducer obligation is missing.",
        "evidence": [{"url": "https://github.com/techrote/cybersand/commit/" + HEAD,
                      "scope": "Exact source inspected; execution remains outstanding."}],
    }


def retirement():
    return {
        "proof_kind": "exact-retained-source", "successor": 880,
        "successor_head": SUCCESSOR,
        "relevant_scope": "All original non-evidence writer paths; exact blob inventory retained.",
        "unique_residual_disposition": "None within the explicitly reviewed scope.",
        "original_failure_evidence": ["Original failure remains on immutable donor commit."],
        "artifact_retention": "Preserve original package and readback before provider expiry.",
        "acceptance_dependency": "Explicit owner acceptance of successor #880.",
        "closure_rationale": "One accepted writer implementation represents this donor.",
        "branch_retention": "Retain source branch and immutable evidence.",
        "automatic_closure_authorized": False,
    }


def ready_review():
    return {**review(), "classification": "ADMISSION READY", "known_blockers": [],
            "review_scope": "actual-resulting-source-execution", "required_gates": ["Documentation", "Native"],
            "gate_scope_review": "Full source write-set inspected; these are the two applicable synthetic gates.",
            "owner_action": "Owner software admission decision; no automatic Ready or merge.",
            "physical_evaluation_required": False,
            "qualification": [{"name": name, "source": HEAD, "source_relation": "exact-review-head",
                               "conclusion": "success", "url": f"https://github.com/techrote/cybersand/actions/runs/{run}"}
                              for name, run in [("Documentation", 101), ("Native", 102)]]}


class CapturedPortfolioTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)

    def write(self, name, value):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(value), encoding="utf-8")
        return path

    def pages(self, *pages):
        directory = self.root / "pages"
        directory.mkdir(exist_ok=True)
        for index, rows in enumerate(pages, 1):
            self.write(f"pages/open-pr-page-{index:03d}.json", rows)
        return directory

    def records(self):
        return [subject.normalize(pull(), {"commit": MAIN, "tree": MAIN_TREE})]

    def apply(self, item, records=None):
        path = self.write("review.json", [item])
        return subject.apply_reviews(self.records() if records is None else records, [path])

    def test_complete_pagination_retains_every_open_record(self):
        rows, manifest = subject.load_capture(self.pages([pull(876)], [pull(877)], []), 1)
        self.assertEqual([876, 877], [row["number"] for row in rows])
        self.assertEqual([1, 1, 0], [row["count"] for row in manifest])

    def test_empty_portfolio_needs_explicit_terminal_page(self):
        rows, manifest = subject.load_capture(self.pages([]), 30)
        self.assertEqual([], rows)
        self.assertEqual(0, manifest[0]["count"])

    def test_short_page_without_terminal_refuses_completeness(self):
        with self.assertRaises(subject.Refusal):
            subject.load_capture(self.pages([pull()]), 30)

    def test_missing_middle_page_refuses(self):
        pages = self.pages([pull()], [])
        (pages / "open-pr-page-002.json").rename(pages / "open-pr-page-003.json")
        with self.assertRaises(subject.Refusal):
            subject.load_capture(pages, 1)

    def test_duplicate_after_pagination_shift_refuses(self):
        with self.assertRaises(subject.Refusal):
            subject.load_capture(self.pages([pull()], [pull()], []), 1)

    def test_populated_page_after_short_page_refuses(self):
        with self.assertRaises(subject.Refusal):
            subject.load_capture(self.pages([pull(876)], [pull(877)], []), 30)

    def test_population_after_terminal_page_refuses(self):
        with self.assertRaises(subject.Refusal):
            subject.load_capture(self.pages([], [pull()]), 30)

    def test_creation_order_reversal_refuses(self):
        with self.assertRaises(subject.Refusal):
            subject.load_capture(self.pages([pull(877), pull(876)], []), 30)

    def test_wrong_repository_closed_pr_or_bad_sha_refuses(self):
        bad = []
        item = pull(); item["base"]["repo"]["full_name"] = "another/repository"; bad.append(item)
        item = pull(); item["state"] = "closed"; bad.append(item)
        item = pull(); item["head"]["sha"] = "3" * 39; bad.append(item)
        item = pull(); item["draft"] = 1; bad.append(item)
        item = pull(); item["number"] = True; bad.append(item)
        for item in bad:
            with self.subTest(item=item), self.assertRaises(subject.Refusal):
                subject.load_capture(self.pages([item], []), 30)

    def test_duplicate_json_keys_cannot_silently_change_an_identity(self):
        path = self.root / "ambiguous.json"
        path.write_text('{"head":"' + MAIN + '","head":"' + HEAD + '"}')
        with self.assertRaises(subject.Refusal):
            subject.read_json(path)

    def test_nonfinite_json_is_not_valid_evidence(self):
        path = self.root / "invalid.json"
        path.write_text('{"elapsed_seconds":NaN}')
        with self.assertRaises(subject.Refusal):
            subject.read_json(path)

    def test_source_inspection_cannot_imply_product_or_closure_authority(self):
        records = self.records()
        self.apply(review(), records)
        self.assertEqual([], records[0]["qualification"])
        self.assertIsNone(records[0]["retirement"])
        self.assertEqual("TARGETED CORRECTION REQUIRED", records[0]["classification"])

    def test_review_for_another_head_refuses(self):
        item = review(); item["head"] = SUCCESSOR
        with self.assertRaises(subject.Refusal):
            self.apply(item)

    def test_two_specialists_cannot_overwrite_the_same_review(self):
        one = self.write("one.json", [review()]); two = self.write("two.json", [review()])
        with self.assertRaises(subject.Refusal):
            subject.apply_reviews(self.records(), [one, two])

    def test_admission_ready_requires_executed_applicable_gate_evidence(self):
        item = review(); item["classification"] = "ADMISSION READY"
        item["qualification"] = []
        with self.assertRaises(subject.Refusal):
            self.apply(item)

    def test_admission_ready_cannot_use_a_skipped_draft_gate(self):
        item = review(); item["classification"] = "ADMISSION READY"
        item["qualification"] = [{"name": "Native", "source": HEAD, "conclusion": "skipped"}]
        with self.assertRaises(subject.Refusal):
            self.apply(item)

    def test_ready_exact_source_with_every_declared_gate_is_a_recommendation_only(self):
        records = self.records()
        self.apply(ready_review(), records)
        self.assertEqual("ADMISSION READY", records[0]["classification"])
        self.assertEqual(2, len(records[0]["qualification"]))
        self.assertIsNone(records[0]["retirement"])
        self.assertIs(True, records[0]["draft"])

    def test_required_gate_missing_duplicate_or_unsuccessful_refuses_ready(self):
        base = ready_review()
        variants = [base["qualification"][:1], base["qualification"] + [base["qualification"][0]],
                    [{**q, "conclusion": "skipped"} if q["name"] == "Native" else q for q in base["qualification"]]]
        for qualifications in variants:
            item = copy.deepcopy(base); item["qualification"] = qualifications
            with self.subTest(qualification=qualifications), self.assertRaises(subject.Refusal):
                self.apply(item)

    def test_exact_head_gate_cannot_reuse_a_success_from_another_commit(self):
        item = ready_review(); item["qualification"][0]["source"] = SUCCESSOR
        with self.assertRaises(subject.Refusal):
            self.apply(item)

    def test_changed_head_gate_reuse_requires_explicit_input_invariance_proof(self):
        item = ready_review(); item["qualification"][0].update(source=SUCCESSOR, source_relation="unchanged-input-proof")
        with self.assertRaises(subject.Refusal):
            self.apply(item)
        item["qualification"][0]["input_invariance_evidence"] = {
            "execution_source": SUCCESSOR, "review_head": HEAD,
            "evidence": "Exact protected input tree comparison bound to both immutable sources."}
        self.apply(item)

    def test_physical_product_cannot_be_ready_while_owner_evaluation_is_outstanding(self):
        item = ready_review(); item["physical_evaluation_required"] = True
        with self.assertRaises(subject.Refusal):
            self.apply(item)
        item["physical_acceptance_evidence"] = "Explicit owner decision bound to this exact synthetic evaluator source."
        self.apply(item)

    def test_ready_does_not_silently_discard_an_undeclared_failed_gate(self):
        item = ready_review()
        item["qualification"].append({"name": "Windows", "source": HEAD, "source_relation": "exact-review-head",
                                      "conclusion": "failure", "url": "https://github.com/techrote/cybersand/actions/runs/103"})
        with self.assertRaises(subject.Refusal):
            self.apply(item)

    def test_ready_cannot_retain_known_technical_blockers(self):
        item = ready_review(); item["known_blockers"] = ["Independent Windows archive readback failed."]
        with self.assertRaises(subject.Refusal):
            self.apply(item)

    def test_retirement_requires_more_than_ancestry(self):
        item = review(); item["classification"] = "SUPERSEDED — CONDITIONAL RETIREMENT"
        item["retirement"] = retirement(); item["retirement"]["proof_kind"] = "exact-ancestry"
        with self.assertRaises(subject.Refusal):
            self.apply(item)

    def test_retirement_cannot_hide_under_unreviewed_classification(self):
        item = review(); item["classification"] = "INSUFFICIENT EVIDENCE"
        item["retirement"] = {"automatic_closure_authorized": True}
        with self.assertRaises(subject.Refusal):
            self.apply(item)

    def test_each_retirement_custody_field_is_required(self):
        required = ["successor", "successor_head", "relevant_scope", "unique_residual_disposition",
                    "original_failure_evidence", "artifact_retention", "acceptance_dependency",
                    "closure_rationale", "branch_retention"]
        for field in required:
            item = review(); item["classification"] = "SUPERSEDED — CONDITIONAL RETIREMENT"
            item["retirement"] = retirement(); item["retirement"].pop(field)
            with self.subTest(field=field), self.assertRaises(subject.Refusal):
                self.apply(item)

    def test_retirement_never_authorizes_automatic_closure(self):
        item = review(); item["classification"] = "SUPERSEDED — CONDITIONAL RETIREMENT"
        item["retirement"] = retirement(); item["retirement"]["automatic_closure_authorized"] = True
        with self.assertRaises(subject.Refusal):
            self.apply(item)

    def test_already_in_main_must_bind_the_captured_main(self):
        item = review(); item["classification"] = "ALREADY REPRESENTED IN MAIN"
        item["retirement"] = retirement()
        # A valid-but-unaccepted candidate SHA must not stand in for accepted main.
        with self.assertRaises(subject.Refusal):
            self.apply(item)

    def test_exact_main_equivalence_still_requires_owner_controlled_retirement(self):
        item = review(); item["classification"] = "ALREADY REPRESENTED IN MAIN"
        item["retirement"] = {**retirement(), "successor": "main", "successor_head": MAIN,
                              "acceptance_dependency": "Captured main already contains the reviewed scope."}
        records = self.records(); self.apply(item, records)
        self.assertIs(False, records[0]["retirement"]["automatic_closure_authorized"])

    def test_failed_intake_does_not_publish_a_partial_success_report(self):
        pages = self.pages([pull()])
        main = self.write("main.json", main_capture())
        output = self.root / "output"
        with contextlib.redirect_stderr(io.StringIO()), contextlib.redirect_stdout(io.StringIO()):
            rc = subject.main(["--pages", str(pages), "--main", str(main), "--output", str(output)])
        self.assertEqual(2, rc)
        self.assertFalse(output.exists())

    def test_valid_report_explicitly_disclaims_merges_closures_and_gate_skips(self):
        pages = self.pages([pull()], [])
        main = self.write("main.json", main_capture())
        output = self.root / "output"
        with contextlib.redirect_stdout(io.StringIO()):
            rc = subject.main(["--pages", str(pages), "--main", str(main), "--output", str(output)])
        self.assertEqual(0, rc)
        report = json.loads((output / "census-provenance.json").read_text())
        self.assertEqual(0, report["summary"]["actual_prs_closed_by_this_tool"])
        self.assertIs(False, report["summary"]["merge_authorized"])
        self.assertIs(False, report["summary"]["qualification_skip_authorized"])
        self.assertIs(False, report["snapshot_atomic"])
        record = json.loads((output / "open-pr-census.json").read_text())["records"][0]
        self.assertEqual("metadata-only", record["review_scope"])


if __name__ == "__main__":
    unittest.main()
