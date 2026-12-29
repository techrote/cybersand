"""Expected-cost planning preserves inventory and full individual allowances."""

from collections import Counter
import copy
import math
from pathlib import Path
import re
import unittest
from unittest import mock

import execution_policy
import godot_job_plan as subject
import godot_scheduling as scheduling
import run_godot_regressions as runner


class HostedBudgetTests(unittest.TestCase):
    def test_original_linux_and_windows_inventory_is_complete_and_fits(self):
        all_cases = runner.discover_cases()
        for platform in ("linux", "windows"):
            cases = [case for case in all_cases if platform == "linux" or runner.architecture_context.windows_applicable(case)]
            if platform == "windows":
                self.assertLessEqual(runner.WINDOWS_ONLY, {case.name for case in cases})
            else:
                # Exactly the registered Windows-only cases leave the Linux plan.
                cases = [case for case in cases if case.name not in runner.WINDOWS_ONLY]
                self.assertEqual({case.name for case in all_cases} - {case.name for case in cases}, runner.WINDOWS_ONLY)
            result = subject.plan(cases, platform=platform)
            with self.subTest(platform=platform):
                self.assertEqual(Counter(row["name"] for shard in result["shards"] for row in shard["cases"]),
                                 Counter(case.name for case in cases))
                # The matrix grows with the discovered suite; 24 was a historical
                # observation, not a safety boundary. Preserve the planner's
                # expected-cost target, per-shard case cap and hosted matrix limit.
                largest_unit = max(scheduling.Load().adding(unit).seconds
                                   for unit in runner.architecture_context.scheduling_units(cases))
                self.assertEqual(result["planning_target_seconds"], max(300, 0.7 * largest_unit))
                self.assertEqual(result["largest_unit_estimate_seconds"], largest_unit)
                minimum = max(math.ceil(len(cases) / scheduling.MAX_CASES_PER_SHARD),
                              min(scheduling.PARALLEL_JOBS[platform],
                                  math.ceil(scheduling.Load().adding(cases).work / result["planning_target_seconds"])))
                self.assertGreaterEqual(result["shard_count"], min(len(cases), minimum))
                self.assertLessEqual(result["shard_count"], min(len(cases), 256))
                self.assertEqual(result["matrix"]["shard"], list(range(result["shard_count"])))
                self.assertEqual(len(result["shards"]), result["shard_count"])
                self.assertLessEqual(result["job_minutes"], 360)
                for shard in result["shards"]:
                    self.assertTrue(shard["cases"])
                    self.assertLessEqual(len(shard["cases"]), scheduling.MAX_CASES_PER_SHARD)
                    self.assertLessEqual(shard["estimated_seconds"], result["execution_seconds"]
                        - result["import_with_cleanup_seconds"] - result["metadata_seconds"])
                    self.assertLessEqual(shard["largest_case_allowance_seconds"] + result["import_with_cleanup_seconds"]
                        + result["metadata_seconds"], result["execution_seconds"])
                    self.assertFalse(shard["watchdog_sum_is_execution_deadline"])
                self.assertGreater(max(shard["case_budget_seconds"] for shard in result["shards"]),
                                   result["execution_seconds"], "Planning must not sum exceptional watchdog ceilings")
                self.assertLessEqual(result["execution_minutes"] * 60 + result["setup_artifact_seconds"]
                    + result["aggregate_headroom_seconds"], result["job_minutes"] * 60)

    def test_growing_inventory_can_require_more_than_one_wave(self):
        # Case capacity, not expected cost, is what may exceed the parallel limit.
        cap = mock.patch.object(scheduling, "MAX_CASES_PER_SHARD", 20)
        cap.start()
        self.addCleanup(cap.stop)
        cases = [runner.Case(str(i), (), 1200, 15) for i in range(40 * 20)]
        result = subject.plan(cases, platform="linux")
        self.assertEqual(result["shard_count"], 40)
        self.assertEqual(Counter(row["name"] for shard in result["shards"] for row in shard["cases"]),
                         Counter(case.name for case in cases))
        self.assertTrue(all(0 < len(shard["cases"]) <= scheduling.MAX_CASES_PER_SHARD
                            for shard in result["shards"]))
        self.assertTrue(all(shard["largest_case_allowance_seconds"] == subject.case_allowance(cases[0])
                            for shard in result["shards"]))
        for shard in result["shards"]:
            self.assertEqual(len(shard["cases"]), scheduling.MAX_CASES_PER_SHARD)
            self.assertTrue(all(row["timeout_seconds"] == 1200 for row in shard["cases"]))

    def test_cannot_shorten_a_child_to_fit_a_small_parent(self):
        huge = runner.Case("large", (), 21600, 1)
        with self.assertRaisesRegex(ValueError, "child watchdog"):
            subject.plan([huge], platform="linux")

    def test_policy_scale_cannot_claim_more_than_hosted_limit(self):
        value = copy.deepcopy(execution_policy.identity())
        value["watchdogs"]["godot_job_minutes"] = 361
        with mock.patch.object(execution_policy, "identity", return_value=value):
            with self.assertRaisesRegex(ValueError, "six-hour"):
                subject.plan([runner.Case("small", (), 1, 1)], platform="linux")

    def test_planning_is_deterministic_and_weights_are_only_estimates(self):
        cases = [runner.Case(str(i), (), 3600, i + 1) for i in range(12)]
        first = subject.plan(cases, platform="linux")
        second = subject.plan(cases, platform="linux")
        self.assertEqual(first, second)
        self.assertEqual(sum(s["case_budget_seconds"] for s in first["shards"]), 12 * 4140)
        self.assertEqual(first["import_with_cleanup_seconds"], 1440)

    def test_typical_work_is_balanced_by_expected_cost_not_watchdog(self):
        cases = [runner.Case(str(i), (), 1200 if i % 2 else 3940, 15) for i in range(240)]
        result = subject.plan(cases, platform="linux")
        estimates = [shard["estimated_seconds"] for shard in result["shards"]]
        self.assertLessEqual(max(estimates) - min(estimates), 15)
        self.assertEqual(result["shard_count"], 12)

    def test_indivisible_component_sets_target_not_largest_single_case(self):
        cases = [runner.Case("test_batch_lab_provider", ("provider",), 3940, 200),
                 runner.Case("test_batch_lab_workbench", ("consumer",), 3940, 200)]
        cases += [runner.Case("ordinary_" + str(i), (str(i),), 1200, 100) for i in range(8)]
        result = subject.plan(cases, platform="linux")
        self.assertEqual(result["largest_unit_estimate_seconds"], 400)
        self.assertEqual(result["planning_target_seconds"], 300)
        self.assertEqual(result["shard_count"], 4)
        self.assertEqual(result["expected_case_seconds"], 1200)
        containing = [s for s in result["shards"] if any(c["name"] == "test_batch_lab_provider" for c in s["cases"])]
        self.assertEqual(len(containing), 1)
        group = [c for c in containing[0]["cases"] if c["name"].startswith("test_batch_lab_")]
        self.assertEqual([c["name"] for c in group], ["test_batch_lab_provider", "test_batch_lab_workbench"])
        self.assertEqual([c["flags"] for c in group], [["provider"], ["consumer"]])
        self.assertEqual([c["timeout_seconds"] for c in group], [3940, 3940])

    def test_long_atomic_case_does_not_count_as_several_parallel_jobs(self):
        cases = [runner.Case("long", (), 3940, 1200)]
        cases += [runner.Case("short_" + str(i), (), 1200, 1) for i in range(scheduling.MAX_CASES_PER_SHARD - 1)]
        result = subject.plan(cases, platform="linux")
        self.assertEqual(result["shard_count"], 2)
        self.assertEqual(result["expected_case_seconds"], 1200 + scheduling.MAX_CASES_PER_SHARD - 1)
        self.assertEqual(sorted(len(shard["cases"]) for shard in result["shards"]), [1, scheduling.MAX_CASES_PER_SHARD - 1])
        self.assertEqual(result["expected_critical_shard_seconds"], 1200)
        self.assertEqual(sum(c["timeout_seconds"] for s in result["shards"] for c in s["cases"]), 3940 + (scheduling.MAX_CASES_PER_SHARD - 1) * 1200)
        # Fill the ordinary bin; the next case must not collect behind the long
        # fixture, even though that bin's numerical case capacity is unused.
        cases.append(runner.Case("new_unknown", (), 1200, 1))
        extended = subject.plan(cases, platform="linux")
        self.assertEqual(extended["shard_count"], 2)
        cases.append(runner.Case("next_unknown", (), 1200, 1))
        extended = subject.plan(cases, platform="linux")
        self.assertEqual(extended["shard_count"], 3)
        self.assertEqual(sum(len(s["cases"]) for s in extended["shards"]), scheduling.MAX_CASES_PER_SHARD + 2)
        self.assertTrue(all(len(s["cases"]) <= scheduling.MAX_CASES_PER_SHARD for s in extended["shards"]))

    def test_indivisible_estimate_cannot_overrun_execution_boundary(self):
        cases = [runner.Case("test_batch_lab_provider", (), 3940, 8000),
                 runner.Case("test_batch_lab_workbench", (), 3940, 8000)]
        with self.assertRaisesRegex(ValueError, "indivisible unit"):
            subject.plan(cases, platform="linux")
        with self.assertRaisesRegex(RuntimeError, "Incomplete Architecture context"):
            subject.plan(cases[:1], platform="linux")

    def test_measured_seconds_preserve_actual_commands_watchdogs_and_dependency_units(self):
        with mock.patch.object(scheduling, "measured", return_value={}):
            before = runner.discover_cases()
        after = runner.discover_cases()
        def obligations(cases):
            return [(c.name, c.flags, c.timeout, c.requires_display) for c in cases]
        self.assertEqual(obligations(before), obligations(after))
        for platform in ("linux", "win32"):
            self.assertEqual([runner.case_command("godot", c, platform) for c in before],
                             [runner.case_command("godot", c, platform) for c in after])
        def units(cases):
            return [[c.name for c in unit] for unit in runner.architecture_context.scheduling_units(cases)]
        self.assertEqual(units(before), units(after))
        self.assertTrue(any(a.weight != b.weight for a, b in zip(after, before)))

    def test_large_evidence_is_spread_below_the_upload_limit(self):
        # Equal cost would otherwise put the two large writers wherever time balances.
        cases = [runner.Case("big" + str(i), (), 1200, 1, evidence_mb=700) for i in range(3)]
        cases += [runner.Case("small" + str(i), (), 1200, 300, evidence_mb=1) for i in range(6)]
        shards, _ = runner.build_shard_plan(cases, 3)
        self.assertEqual([sum(case.name.startswith("big") for case in shard) for shard in shards], [1, 1, 1])
        # An estimate never refuses a plan, even when nothing has room.
        shards, _ = runner.build_shard_plan(cases, 2)
        self.assertEqual(sum(map(len, shards)), len(cases))
        for platform in ("linux", "windows"):
            evidence = {case.name: case.evidence_mb for case in runner.discover_cases(platform=platform)}
            for shard in subject.platform_plan(platform)["shards"]:
                self.assertLessEqual(sum(evidence[row["name"]] for row in shard["cases"]), scheduling.EVIDENCE_MB_PER_SHARD)

    def test_platform_plan_does_not_depend_on_the_planning_host(self):
        def shards(platform):
            return [[(row["name"], row["estimated_seconds"]) for row in shard["cases"]]
                    for shard in subject.platform_plan(platform)["shards"]]
        for platform in ("linux", "windows"):
            with self.subTest(platform=platform):
                with mock.patch("sys.platform", "win32"):
                    windows_host = shards(platform)
                with mock.patch("sys.platform", "linux"):
                    self.assertEqual(shards(platform), windows_host)

    def test_expected_cost_never_plans_a_second_wave_of_jobs(self):
        cases = [runner.Case(str(i), (), 1200, 300) for i in range(4 * 26)]
        self.assertEqual(subject.plan(cases, platform="windows")["shard_count"], scheduling.PARALLEL_JOBS["windows"])
        # Work that cannot fit one wave inside the hosted boundary still gets more jobs.
        cases = [runner.Case(str(i), (), 1200, 7000) for i in range(3 * 26)]
        self.assertGreater(subject.plan(cases, platform="windows")["shard_count"], scheduling.PARALLEL_JOBS["windows"])
        source = (execution_policy.ROOT / ".github/workflows/gdextension.yml").read_text(encoding="utf-8")
        self.assertEqual(re.findall(r"^      max-parallel: ([0-9]+)$", source, re.M), [str(scheduling.PARALLEL_JOBS[name]) for name in ("windows", "linux")])

    def test_committed_case_seconds_balance_each_platform(self):
        for platform in ("linux", "windows"):
            with self.subTest(platform=platform):
                cases = runner.applicable_cases(runner.discover_cases(platform=platform), platform)
                if platform == "windows":
                    cases = [case for case in cases if runner.architecture_context.windows_applicable(case)]
                measured = scheduling.measured("seconds", platform)
                known = [case for case in cases if case.name in measured]
                self.assertTrue(known)
                for case in known:
                    self.assertEqual(case.weight, measured[case.name] * scheduling.ESTIMATE_MARGIN)
                estimates = [s["estimated_seconds"] for s in subject.plan(cases, platform=platform)["shards"]]
                largest = max(scheduling.Load().adding(unit).seconds
                              for unit in runner.architecture_context.scheduling_units(cases))
                average = sum(estimates) / len(estimates)
                self.assertLessEqual(max(estimates), max(largest, average * 1.15))

    def test_many_cheap_cases_cannot_all_collect_behind_expensive_bins(self):
        cases = [runner.Case("heavy" + str(i), (), 3940, 300) for i in range(16)]
        cases += [runner.Case("cheap" + str(i), (), 1200, 1) for i in range(240)]
        result = subject.plan(cases, platform="linux")
        self.assertLessEqual(max(len(shard["cases"]) for shard in result["shards"]), scheduling.MAX_CASES_PER_SHARD)
        self.assertEqual(sum(len(shard["cases"]) for shard in result["shards"]), 256)

    def test_expensive_case_keeps_watchdog_and_others_are_distributed(self):
        cases = [runner.Case("outlier", (), 3940, 1200)] + [runner.Case(str(i), (), 1200, 15) for i in range(240)]
        result = subject.plan(cases, platform="linux")
        containing = next(shard for shard in result["shards"] if any(c["name"] == "outlier" for c in shard["cases"]))
        self.assertEqual(len(containing["cases"]), 1)
        self.assertEqual(containing["cases"][0]["timeout_seconds"], 3940)
        self.assertEqual(sum(len(s["cases"]) for s in result["shards"]), len(cases))

    def test_expected_work_cannot_silently_exceed_hosted_boundary(self):
        with self.assertRaisesRegex(ValueError, "estimated case"):
            subject.plan([runner.Case("oversized", (), 3940, 20000)], platform="linux")
        with self.assertRaisesRegex(ValueError, "matrix limit"):
            subject.plan([runner.Case(str(i), (), 1200, 10000) for i in range(257)], platform="linux")

    def test_invalid_weights_and_duplicate_inventory_fail(self):
        for weight in (0, -1, float("inf"), float("nan"), True):
            with self.subTest(weight=weight), self.assertRaises(ValueError):
                subject.plan([runner.Case("invalid", (), 1200, weight)], platform="linux")
        with self.assertRaisesRegex(RuntimeError, "exactly once"):
            subject.plan([runner.Case("duplicate", (), 1200, 5)] * 2, platform="linux")

    def test_zero_cases_and_setup_consuming_parent_are_errors(self):
        with self.assertRaisesRegex(ValueError, "contain cases"):
            subject.plan([], platform="linux")
        value = copy.deepcopy(execution_policy.identity())
        value["watchdogs"]["godot_setup_seconds"] = 21600
        with mock.patch.object(execution_policy, "identity", return_value=value):
            with self.assertRaisesRegex(ValueError, "Setup"):
                subject.plan([runner.Case("small", (), 1200, 5)], platform="linux")

    def test_actual_workflow_setup_steps_fit_the_reserved_budget(self):
        source = (execution_policy.ROOT / ".github/workflows/gdextension.yml").read_text()
        for name, following in (("windows-regression", "windows-coverage"), ("linux-regression", "linux-regression-gate")):
            block = source.split("  " + name + ":\n", 1)[1].split("  " + following + ":\n", 1)[0]
            steps = re.findall(r"^      - name: (.+)$", block, re.M)
            allowances = [int(value) for value in re.findall(r"^        timeout-minutes: ([0-9]+)$", block, re.M)]
            with self.subTest(job=name):
                self.assertEqual(len(allowances), len(steps) - 1, "Every preparation/retention step needs a declared allowance")
                self.assertLessEqual(sum(allowances) * 60, execution_policy.watchdog_seconds("godot_setup_seconds"))


if __name__ == "__main__":
    unittest.main()
