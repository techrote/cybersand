"""Complete hosted envelopes and separation of production/diagnostic custody."""
from pathlib import Path
import sys
import unittest
ROOT=Path(__file__).resolve().parents[4]
sys.path.insert(0,str(ROOT/"tools/ci"))
import yaml
from check_ci_scheduling_policy import WorkflowLoader
import execution_policy as policy
import godot_scheduling as scheduling

class DiagnosticWorkflowControls(unittest.TestCase):
    def setUp(self):
        self.workflow=yaml.load((ROOT/".github/workflows/admission-003-cadence-002.yml").read_text(),Loader=WorkflowLoader)
    def test_every_step_fits_its_complete_hosted_parent(self):
        for name,job in self.workflow["jobs"].items():
            if name=="diagnostic-aggregate": continue
            total=sum(int(step["timeout-minutes"]) for step in job["steps"])
            self.assertLessEqual(total,int(job["timeout-minutes"]),(name,total))
            self.assertLessEqual(int(job["timeout-minutes"]),360)
    def test_original_compilation_and_diagnostic_allowances_are_fully_funded(self):
        steps={s["name"]:s for s in self.workflow["jobs"]["windows-build"]["steps"]}
        native=policy.watchdog_seconds("native_compile_seconds")
        original=2*(native+policy.watchdog_seconds("terminate_grace_seconds"))+policy.watchdog_seconds("aggregate_headroom_seconds")
        self.assertGreaterEqual(int(steps["Build Windows godot-cpp and CyberSand extension"]["timeout-minutes"])*60,original)
        diagnostic=native+180+30+2*900+3*30+policy.watchdog_seconds("aggregate_headroom_seconds")
        self.assertGreaterEqual(int(steps["Build separately identified diagnostic DLL and benchmark"]["timeout-minutes"])*60,diagnostic)
        case=sum(scheduling.case_allowance(t) for t in (1200,1200))+2*900+40+600
        execution=next(s for s in self.workflow["jobs"]["windows-observation"]["steps"] if s["name"].startswith("Observe waits"))
        self.assertGreaterEqual(int(execution["timeout-minutes"])*60,case)
    def test_exact_push_route_and_separate_artifact_ids(self):
        self.assertEqual(self.workflow["on"]["push"]["branches"],["codex/admission-003-cadence-002"])
        build=self.workflow["jobs"]["windows-build"]
        self.assertNotEqual(build["outputs"]["native_id"],build["outputs"]["diagnostic_id"])
        consumer=self.workflow["jobs"]["windows-observation"]
        self.assertEqual(consumer["runs-on"],"windows-2022")
        download=next(s for s in consumer["steps"] if s["name"]=="Fetch distinct same-run diagnostic runtime")
        self.assertIn("needs.windows-build.outputs.diagnostic_id",download["with"]["artifact-ids"])
        self.assertEqual(download["with"]["run-id"],"${{ github.run_id }}")
        aggregate=self.workflow["jobs"]["diagnostic-aggregate"]
        self.assertEqual(set(aggregate["needs"]),{"controls","windows-build","windows-observation"})
        self.assertIn("'admission':False",aggregate["steps"][0]["run"])

if __name__=="__main__":unittest.main()
