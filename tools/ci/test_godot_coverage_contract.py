"""Adverse controls for assignment-independent execution-contract preservation."""

import copy
import unittest

import godot_coverage_contract as subject


SOURCE = "a" * 40
TREE = "b" * 40


def fixture_plan(*, grouped=False, source=SOURCE, names=("first", "second")):
    result = {}
    for platform in subject.PLATFORMS:
        cases = [{"name": name, "flags": ["--script", "res://tests/" + name + ".gd"],
                  "timeout_seconds": 1200, "estimated_seconds": 15, "requires_display": False} for name in names]
        groups = [cases] if grouped else [[case] for case in cases]
        result[platform] = {"schema": "godot-hosted-job-plan-v2", "platform": platform,
                            "source": {"commit": source, "tree": TREE, "tracked_delta_sha256": None,
                                       "run_id": "1234", "run_attempt": "1"},
                            "execution_policy": {"identity": "unchanged-test-policy"},
                            "shard_count": len(groups), "case_count": len(cases),
                            "matrix": {"shard": list(range(len(groups)))},
                            "shards": [{"index": index, "cases": group} for index, group in enumerate(groups)]}
    return result


class PreservationTests(unittest.TestCase):
    def test_changed_shards_and_estimates_keep_every_original_contract(self):
        original, candidate = fixture_plan(), fixture_plan(grouped=True, source="c" * 40)
        candidate["linux"]["shards"][0]["cases"][0]["estimated_seconds"] = 999
        result = subject.compare(original, candidate, expected_before=SOURCE, expected_after="c" * 40)
        self.assertEqual(result["status"], "preserved")
        self.assertEqual(result["qualification_status"], "not_evaluated")
        self.assertEqual(result["total_case_count"], 4)
        mapping = result["platforms"]["linux"]["mapping"]
        self.assertEqual([(r["original_shard"], r["candidate_shard"]) for r in mapping], [(0, 0), (1, 0)])
        self.assertTrue(all(len(row["contract_sha256"]) == 64 for row in mapping))

    def test_missing_extra_and_duplicate_cases_refuse(self):
        for mutation in ("missing", "extra", "duplicate"):
            with self.subTest(mutation=mutation):
                before, after = fixture_plan(grouped=True), fixture_plan(grouped=True)
                cases = after["linux"]["shards"][0]["cases"]
                if mutation == "missing":
                    cases.pop()
                elif mutation == "extra":
                    extra = copy.deepcopy(cases[0]); extra["name"] = "extra"
                    cases.append(extra)
                else:
                    cases.append(copy.deepcopy(cases[0]))
                after["linux"]["case_count"] = len(cases)
                with self.assertRaises(ValueError):
                    subject.compare(before, after)

    def test_flags_timeout_display_and_policy_changes_refuse(self):
        for key, value in (("flags", ["--headless"]), ("timeout_seconds", 1800),
                           ("requires_display", True), ("timeout_seconds", True)):
            with self.subTest(key=key, value=value):
                before, after = fixture_plan(), fixture_plan()
                after["linux"]["shards"][0]["cases"][0][key] = value
                with self.assertRaises(ValueError):
                    subject.compare(before, after)
        after = fixture_plan(); after["linux"]["execution_policy"] = {"new": "policy"}
        with self.assertRaisesRegex(ValueError, "policy"):
            subject.compare(fixture_plan(), after)

    def test_wrong_source_dirty_checkout_and_platform_substitution_refuse(self):
        with self.assertRaisesRegex(ValueError, "Incorrect plan source"):
            subject.compare(fixture_plan(), fixture_plan(), expected_after="f" * 40)
        after = fixture_plan(); after["linux"]["source"]["tracked_delta_sha256"] = "d" * 64
        with self.assertRaisesRegex(ValueError, "Uncommitted"):
            subject.compare(fixture_plan(), after)
        after = fixture_plan(); after["linux"]["platform"] = "windows"
        with self.assertRaisesRegex(ValueError, "platform"):
            subject.compare(fixture_plan(), after)
        after = fixture_plan(); del after["windows"]
        with self.assertRaisesRegex(ValueError, "platform"):
            subject.compare(fixture_plan(), after)

    def test_source_platform_mix_and_reference_population_changes_refuse(self):
        after = fixture_plan(); after["windows"]["source"]["commit"] = "c" * 40
        with self.assertRaisesRegex(ValueError, "Mixed"):
            subject.compare(fixture_plan(), after)
        with self.assertRaisesRegex(ValueError, "reference population"):
            subject.compare(fixture_plan(), fixture_plan(), reference_counts=subject.REFERENCE_CASE_COUNTS)

    def test_dependency_component_cannot_be_split_or_reordered(self):
        names = ("test_batch_lab_provider", "test_batch_lab_workbench")
        before = fixture_plan(grouped=True, names=names)
        with self.assertRaisesRegex(ValueError, "dependency unit"):
            subject.compare(before, fixture_plan(names=names))
        after = fixture_plan(grouped=True, names=names)
        after["linux"]["shards"][0]["cases"].reverse()
        with self.assertRaisesRegex(ValueError, "producer/reopen order"):
            subject.compare(before, after)

    def test_shard_matrix_and_case_count_must_be_exact(self):
        for change in ("matrix", "count", "index", "empty"):
            with self.subTest(change=change):
                after = fixture_plan()
                if change == "matrix": after["linux"]["matrix"] = {"shard": [0]}
                if change == "count": after["linux"]["case_count"] = 1
                if change == "index": after["linux"]["shards"][0]["index"] = 1
                if change == "empty": after["linux"]["shards"][0]["cases"] = []
                with self.assertRaises(ValueError):
                    subject.compare(fixture_plan(), after)

    def test_boolean_numeric_substitution_and_missing_clean_source_are_rejected(self):
        before, after = fixture_plan(), fixture_plan()
        before["linux"]["execution_policy"] = {"scale": 1.0}
        after["linux"]["execution_policy"] = {"scale": True}
        with self.assertRaisesRegex(ValueError, "policy"):
            subject.compare(before, after)
        after = fixture_plan(); after["linux"]["matrix"]["shard"][0] = False
        with self.assertRaisesRegex(ValueError, "shard plan"):
            subject.compare(fixture_plan(), after)
        after = fixture_plan(); del after["linux"]["source"]["tracked_delta_sha256"]
        with self.assertRaisesRegex(ValueError, "Uncommitted"):
            subject.compare(fixture_plan(), after)


if __name__ == "__main__":
    unittest.main()
