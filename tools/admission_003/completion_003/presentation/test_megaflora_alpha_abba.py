"""Refuse altered original clocks, raw evidence, custody and paired controls."""
import copy
import json
from pathlib import Path
import tempfile
import unittest
import run_megaflora_alpha_abba as proof

class PairedMatureTests(unittest.TestCase):
    def context(self):
        return ({"id":int(proof.BASELINE_RUN),"head_sha":proof.BASELINE,"run_attempt":1,
                 "status":"completed","conclusion":"failure","event":"push",
                 "head_branch":proof.BASELINE_BRANCH,"path":proof.BASELINE_WORKFLOW},
                {"id":proof.BASELINE_JOB,"run_id":int(proof.BASELINE_RUN),"run_attempt":1,
                 "head_sha":proof.BASELINE,"name":"windows x86_64","status":"completed","conclusion":"success"})
    def profile(self, arm):
        return {key:"C:\\isolated\\arm"+str(arm)+"\\"+key for key in proof.PROFILE_KEYS}
    def results(self):
        return [{"profile_roots":self.profile(i),"video_adapter":"one actual adapter",
                 "rendering_driver":"opengl3_angle","root_hdr_2d":True,
                 "engine":{"version":"4.7.stable.official.5b4e0cb0f","runtime_sha256":"a"*64}}
                for i in range(4)]
    def fixture(self, *, status="passed", natural=True, watchdog=1200.0, census=True):
        temporary=tempfile.TemporaryDirectory();self.addCleanup(temporary.cleanup)
        directory=Path(temporary.name)
        case_dir=directory/"01-test_megaflora_performance_app";case_dir.mkdir()
        terminal={"ok":True,"failures":[],"checks":1935,"performance":{
            "natural_shutdown":True,"mature_census":{"fixture":1} if census else {},
            "recovered_census":{"fixture":1},"response_steps":1}}
        log=case_dir/"test_megaflora_performance_app.log"
        log.write_text("MEGAFLORA_PERFORMANCE_APP_RESULT "+json.dumps(terminal)+"\n")
        d={"source":{"commit":proof.BASELINE,"tree":proof.BASELINE_TREE},"group":"mature","material_domain_requested":"default","static_region_cache_requested":"off","source_drift":False,"status":status,"errors":[],
           "engine":{"version":"4.7.stable.official.5b4e0cb0f"},"cases":[{
            "case":{"name":"test_megaflora_performance_app"},
            "process":{"timeout_seconds":watchdog,"log":log.name,"status":status,
                       "returncode":0 if status=="passed" else 124,"natural_completion":natural,"seconds":100.0},
            "log_sha256":proof.sha(log),"installed_world":{"source":proof.BASELINE,
                "rendering_driver":"opengl3_angle","root_hdr_2d":True,"video_adapter":"actual adapter"},
            "profile_roots":self.profile(0),"original_mature_terminal":{"terminal_ok":status=="passed"}}]}
        (directory/"scoped-candidate.json").write_text(json.dumps(d))
        return directory,d,log
    def save(self,directory,data):
        (directory/"scoped-candidate.json").write_text(json.dumps(data))
    def test_true_successful_producer_inside_failed_original_run(self):
        run,job=self.context();proof.validate_baseline_context(run,job)
        self.assertEqual(run["conclusion"],"failure")
    def test_wrong_source_attempt_route_and_failed_producer_refused(self):
        run,job=self.context()
        for key,value in [("head_sha","0"*40),("run_attempt",2),("head_branch","main"),("event","workflow_dispatch")]:
            altered=copy.deepcopy(run);altered[key]=value
            with self.subTest(key=key),self.assertRaises(ValueError):
                proof.validate_baseline_context(altered,job)
        job["conclusion"]="failure"
        with self.assertRaises(ValueError):proof.validate_baseline_context(run,job)
    def test_four_distinct_seven_variable_profiles_and_same_host(self):
        proof.validate_comparability(self.results())
    def test_one_reused_profile_variable_refused(self):
        rows=self.results();rows[2]["profile_roots"]["TEMP"]=rows[0]["profile_roots"]["TEMP"]
        with self.assertRaises(ValueError):proof.validate_comparability(rows)
    def test_adapter_engine_or_relative_profile_drift_refused(self):
        for key,value in [("video_adapter","another"),("engine",{"version":"different"})]:
            rows=self.results();rows[1][key]=value
            with self.subTest(key=key),self.assertRaises(ValueError):proof.validate_comparability(rows)
        rows=self.results();rows[1]["profile_roots"]["APPDATA"]="relative"
        with self.assertRaises(ValueError):proof.validate_comparability(rows)
    def test_complete_original_natural_terminal(self):
        directory,_,_=self.fixture()
        result=proof.summarize_arm(directory,proof.BASELINE,proof.BASELINE_TREE)
        self.assertEqual(result["status"],"passed")
        self.assertEqual(result["margin_seconds"],1100.0)
    def test_timeout_is_retained_as_failed(self):
        directory,_,_=self.fixture(status="failed",natural=False)
        result=proof.summarize_arm(directory,proof.BASELINE,proof.BASELINE_TREE)
        self.assertEqual(result["status"],"failed")
        self.assertEqual(result["process"]["returncode"],124)
    def test_non_natural_zero_exit_never_passes(self):
        directory,_,_=self.fixture(natural=False)
        self.assertEqual(proof.summarize_arm(directory,proof.BASELINE,proof.BASELINE_TREE)["status"],"failed")
    def test_changed_original_watchdog_refused(self):
        directory,_,_=self.fixture(watchdog=1201.0)
        with self.assertRaises(ValueError):proof.summarize_arm(directory,proof.BASELINE,proof.BASELINE_TREE)
    def test_different_source_tree_or_requested_controls_refused(self):
        for field,value in (("material_domain_requested","on"),("static_region_cache_requested","on"),("group","main")):
            directory,d,_=self.fixture();d[field]=value;self.save(directory,d)
            with self.subTest(field=field),self.assertRaises(ValueError):
                proof.summarize_arm(directory,proof.BASELINE,proof.BASELINE_TREE)
        directory,d,_=self.fixture();d["source"]["tree"]="0"*40;self.save(directory,d)
        with self.assertRaises(ValueError):proof.summarize_arm(directory,proof.BASELINE,proof.BASELINE_TREE)
    def test_source_drift_or_missing_population_refused(self):
        directory,d,_=self.fixture();d["source_drift"]=True;self.save(directory,d)
        with self.assertRaises(ValueError):proof.summarize_arm(directory,proof.BASELINE,proof.BASELINE_TREE)
        directory,_,_=self.fixture(census=False)
        with self.assertRaises(ValueError):proof.summarize_arm(directory,proof.BASELINE,proof.BASELINE_TREE)
    def test_changed_raw_log_refused(self):
        directory,_,log=self.fixture();log.write_text(log.read_text()+"changed\n")
        with self.assertRaises(ValueError):proof.summarize_arm(directory,proof.BASELINE,proof.BASELINE_TREE)

if __name__=="__main__":unittest.main()
