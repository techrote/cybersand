#!/usr/bin/env python3
"""Independent original-child and parent envelope checks for the scoped workflow."""
import copy
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools/ci"))
import yaml
from check_ci_scheduling_policy import WorkflowLoader
import execution_policy as policy
import godot_scheduling as scheduling

WORKFLOW = ROOT / ".github/workflows/admission-003-completion-002.yml"


def execution_seconds(children):
    # Two full original metadata reserves and terminal headroom remain outside
    # every child's unchanged watchdog, process-tree cleanup and readback.
    return (sum(scheduling.case_allowance(timeout) for timeout in children)
            + 2 * policy.watchdog_seconds("godot_metadata_seconds")
            + policy.watchdog_seconds("aggregate_headroom_seconds"))


def step(job, name):
    return next(item for item in job["steps"] if item.get("name") == name)


def validate(workflow):
    jobs, errors = workflow["jobs"], []
    imp = policy.watchdog_seconds("godot_import_seconds")
    ordinary = policy.watchdog_seconds("ordinary_case_seconds")
    graphical = policy.watchdog_seconds("graphical_case_seconds")
    longest_palette = execution_seconds([imp, 180, 180, 1200])
    scopes = (
        ("windows-palette", "Execute unchanged original complete presentation population", longest_palette),
        ("windows-strict", "Qualify the source-matched shader component", execution_seconds([600, 600, 1200, 1200, 1200])),
        ("windows-originals", "Execute original graphical Main before any compiler diagnostic", execution_seconds([imp, 600])),
        ("windows-originals", "Attribute exact post-cold ANGLE compiler and device stages",
         180 + 180 + 8 * 180 + 2 * policy.watchdog_seconds("godot_metadata_seconds")
             + policy.watchdog_seconds("aggregate_headroom_seconds")),
        ("windows-domain-abba", "Observe same-host original seed frames with balanced domain arms", execution_seconds([imp, 1200])),
        ("windows-originals", "Execute original cases with explicit variant selection and full watchdogs",
         max(execution_seconds([imp, *([ordinary] * 7)]), execution_seconds([imp, *([graphical] * 7)]),
             execution_seconds([imp, policy.complex_process_seconds(), policy.complex_process_seconds()]), execution_seconds([imp, 600]),
             execution_seconds([imp, policy.case_seconds("test_workbench_wave"),
                                policy.case_seconds("test_workbench_step_material_completion")]),
             execution_seconds([imp, 1200]), execution_seconds([imp, 180, 1200]))),
        ("linux-originals", "Execute unchanged original graphical Mature first with literal 1200-second case deadline",
         execution_seconds([imp, 1200])),
        ("linux-originals", "Execute original and added Linux controls",
         max(execution_seconds([imp, *([ordinary] * 7)]), execution_seconds([imp, *([graphical] * 7)]),
             execution_seconds([imp, policy.complex_process_seconds(), policy.complex_process_seconds()]))),
    )
    for job_id, name, needed in scopes:
        allowed = int(step(jobs[job_id], name)["timeout-minutes"]) * 60
        if allowed < needed:
            errors.append(f"{job_id}/{name}: step {allowed}s underfunds original children/reserves {needed}s")
    for job_id in ("windows-palette", "windows-strict", "windows-originals", "linux-originals", "windows-domain-abba"):
        job = jobs[job_id]
        if not 0 < int(job["timeout-minutes"]) <= 360:
            errors.append(job_id + ": invalid hosted job ceiling")
        selected = list(job["steps"])
        if job_id == "linux-originals":
            # Its matrix chooses either Mature or controls, never both.
            selected = [item for item in selected if item.get("if") != "${{ matrix.group == 'mature' }}"]
        routes = [selected]
        if job_id == "windows-originals":
            main_names = {"Execute original graphical Main before any compiler diagnostic", "Attribute exact post-cold ANGLE compiler and device stages"}
            require_if = step(job, "Execute original cases with explicit variant selection and full watchdogs").get("if")
            if require_if != "${{ matrix.group != 'main' }}": errors.append("Non-Main route is not exclusive")
            routes = [[item for item in selected if item.get("name") not in main_names],
                      [item for item in selected if item.get("name") != "Execute original cases with explicit variant selection and full watchdogs"]]
        if any("timeout-minutes" not in item for item in selected):
            errors.append(job_id + ": unbudgeted setup or artifact step")
        elif any(sum(int(item["timeout-minutes"]) for item in route) > int(job["timeout-minutes"]) for route in routes):
            errors.append(job_id + ": setup, full execution and retention exceed the parent")
    return errors


class CandidateWorkflowBudgets(unittest.TestCase):
    def setUp(self):
        self.workflow = yaml.load(WORKFLOW.read_text(), Loader=WorkflowLoader)

    def test_all_independent_populations_and_complete_parent_reserves_fit(self):
        self.assertEqual(validate(self.workflow), [])

    def test_original_palette_protocol_has_not_changed_under_budget_assumptions(self):
        text = (ROOT / "tools/ci/probe_foundation_display_split.py").read_text()
        self.assertIn('execution_policy.watchdog_seconds("godot_import_seconds")', text)
        self.assertIn('1200, 30.0, True)', text)
        self.assertIn('smoke = replace(micro, timeout=180,', text)
        self.assertIn('for arm in (reference_arm, "Candidate"):', text)
        rows = self.workflow["jobs"]["windows-palette"]["strategy"]["matrix"]["include"]
        self.assertEqual({row["probe"]:row["flags"] for row in rows}, {
            "palette":"--standalone-palette --candidate-palette", "cache":"--cache-probe",
            "sampling":"--sampling-probe", "emission":"--emission-probe", "history":"--history-probe"})

    def test_original_strict_populations_keep_80_minutes_of_child_allowances(self):
        text = (ROOT / "tools/ci/probe_foundation_full_history_visual.py").read_text()
        for name in ("smoke-opaque", "smoke-transparent", "full-opaque", "full-transparent", "full1080-row-wrap"):
            self.assertIn('"' + name + '"', text)
        self.assertIn('600 if smoke else 1200', text)
        self.assertEqual(execution_seconds([600, 600, 1200, 1200, 1200]), 9900)

    def test_ordinary_default_has_three_distinct_hosts_and_original_mature(self):
        job = self.workflow["jobs"]["windows-originals"]
        rows = job["strategy"]["matrix"]["include"]
        identities = [(row["group"], row["domain"], str(row["repeat"])) for row in rows]
        self.assertEqual(len(identities), len(set(identities)))
        self.assertEqual({repeat for group, domain, repeat in identities if group == "main" and domain == "default"}, {"1", "2", "3"})
        self.assertIn(("mature", "default", "1"), identities)
        self.assertIn("${{ matrix.repeat }}", job["name"])
        artifacts = next(item for item in job["steps"] if "upload-artifact@" in item.get("uses", ""))
        self.assertIn("${{ matrix.repeat }}", artifacts["with"]["name"])

    def test_wave_repair_executes_early_with_both_unchanged_case_watchdogs(self):
        job = self.workflow["jobs"]["windows-originals"]
        rows = job["strategy"]["matrix"]["include"]
        self.assertEqual(rows[0], {"group":"wave", "domain":"default", "repeat":"1", "region":"off"})
        self.assertEqual(sum(row["group"] == "wave" for row in rows), 1)
        import run_candidate_controls as controls
        import run_godot_regressions as runner
        self.assertEqual(controls.GROUPS["wave"],
                         ("test_workbench_wave", "test_workbench_step_material_completion"))
        cases = {case.name:case for case in runner.discover_cases()}
        children = [cases[name].timeout for name in controls.GROUPS["wave"]]
        self.assertEqual(children, [3940.0, 1200.0])
        allowance = execution_seconds([policy.watchdog_seconds("godot_import_seconds"), *children])
        self.assertEqual(allowance, 10360)
        self.assertLessEqual(allowance, 60 * int(step(job,
            "Execute original cases with explicit variant selection and full watchdogs")["timeout-minutes"]))
        self.assertNotIn("wave", self.workflow["jobs"]["linux-originals"]["strategy"]["matrix"]["group"])

    def test_post_cold_probe_is_separate_and_cannot_warm_an_original(self):
        job = self.workflow["jobs"]["windows-originals"]
        cold = step(job, "Execute original graphical Main before any compiler diagnostic")
        diagnostic = step(job, "Attribute exact post-cold ANGLE compiler and device stages")
        self.assertEqual(cold["if"], "${{ matrix.group == 'main' }}")
        self.assertIn("steps.cold.outcome == 'success'", diagnostic["if"])
        self.assertIn("steps.cold.outcome == 'failure'", diagnostic["if"])
        self.assertIn("!cancelled()", diagnostic["if"])
        self.assertNotIn("continue-on-error",cold)
        self.assertIn("matrix.domain != 'default'", diagnostic["if"])
        self.assertLess(job["steps"].index(cold), job["steps"].index(diagnostic))
        self.assertIn("--repetitions 1", diagnostic["run"])
        self.assertIn("--driver-type WARP", diagnostic["run"])
        self.assertEqual(self.workflow["jobs"]["windows-domain-abba"]["needs"], ["windows-build"])

    def test_regional_experiment_keeps_original_default_and_separate_full_graphical_population(self):
        rows = self.workflow["jobs"]["windows-originals"]["strategy"]["matrix"]["include"]
        regional = {(row["group"], row["domain"], int(row["repeat"])) for row in rows if row["region"] == "on"}
        self.assertEqual(regional, {("mature", "default", 2), ("region-render-controls", "default", 1)})
        self.assertIn({"group":"mature", "domain":"default", "repeat":"1", "region":"off"}, rows)
        self.assertIn("region-render-controls", self.workflow["jobs"]["linux-originals"]["strategy"]["matrix"]["group"])
        abba = self.workflow["jobs"]["windows-domain-abba"]
        self.assertEqual(abba["strategy"]["matrix"]["mode"], ["domain", "region"])
        self.assertEqual(int(abba["strategy"]["max-parallel"]), 2)
        self.assertIn("--mode '${{ matrix.mode }}'", step(abba, "Observe same-host original seed frames with balanced domain arms")["run"])
        import run_candidate_controls as controls
        self.assertEqual(len(controls.SOURCE_CONTROLS), 7)
        self.assertEqual(len(controls.RENDER_CONTROLS), 7)
        self.assertEqual(controls.GROUPS["region-render-controls"], ("test_palette_static_region_prefix", "test_palette_static_region_cache_render", "test_palette_static_region_cache_domain_render", "test_palette_static_region_prefix_render"))
        self.assertLess(execution_seconds([policy.watchdog_seconds("godot_import_seconds"),
                                          policy.watchdog_seconds("ordinary_case_seconds"), 1200, 1200, 1200]),
                        60 * int(step(self.workflow["jobs"]["windows-originals"],
                                      "Execute original cases with explicit variant selection and full watchdogs")["timeout-minutes"]))


    def test_historical_small_step_or_missing_retention_cannot_pass(self):
        for job, name, smaller in (
            ("windows-palette", "Execute unchanged original complete presentation population", "30"),
            ("windows-strict", "Qualify the source-matched shader component", "85"),
            ("linux-originals", "Execute unchanged original graphical Mature first with literal 1200-second case deadline", "55")):
            changed = copy.deepcopy(self.workflow)
            step(changed["jobs"][job], name)["timeout-minutes"] = smaller
            self.assertTrue(validate(changed))
        changed = copy.deepcopy(self.workflow)
        changed["jobs"]["windows-palette"]["timeout-minutes"] = "130"
        self.assertTrue(validate(changed))


if __name__ == "__main__":
    unittest.main()
