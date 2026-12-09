#!/usr/bin/env python3
"""Synthetic adverse controls for the original-workload boundary adapter.

These controls never execute Godot and confer no application/performance credit.
"""
import contextlib
import copy
import io
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import Mock, patch
import emission_mature_comparison as target


class EnvironmentControls(unittest.TestCase):
    def setUp(self):
        self.environment = {"PATH":"ordinary", "LANG":"C", **{k:"D:\\profiles\\"+k for k in target.PROFILE_KEYS}}

    def test_three_explicit_states_preserve_every_original_value(self):
        for state in ("default","on","off"):
            with self.subTest(state=state):
                value = target.inject_environment(self.environment,state)
                self.assertEqual({k:value[k] for k in self.environment},self.environment)
                self.assertEqual(value[target.TRACE_KEY],"1")
                self.assertEqual(value.get(target.ENV_KEY),None if state=="default" else "1" if state=="on" else "0")
                self.assertNotIn(target.ENV_KEY,self.environment)

    def test_inherited_cache_or_trace_setting_is_not_overridden(self):
        for key in (target.ENV_KEY,target.TRACE_KEY):
            with self.subTest(key=key), self.assertRaisesRegex(ValueError,"not clean"):
                target.inject_environment(dict(self.environment,**{key:"0"}),"on")

    def test_unknown_state_is_refused(self):
        with self.assertRaises(ValueError):
            target.inject_environment(self.environment,"automatic")

    def test_original_population_and_default_policies_are_literal(self):
        args=SimpleNamespace(platform="windows",acquired=Path("/tmp/acquired"))
        words=target.original_arguments(args,Path("/tmp/app"),Path("/tmp/out"),{"godot_archive":"engine.zip"})
        self.assertEqual(words[:8],["--platform","windows","--group","mature","--material-domain","default","--static-region-cache","off"])
        self.assertNotIn("--static-region-trace",words)
        self.assertNotIn("--timeout",words)
        self.assertNotIn("--script",words)
        self.assertEqual(words[words.index("--expected-source")+1],target.SOURCE)

    def test_linux_uses_genuine_generic_runtime_contract(self):
        args=SimpleNamespace(platform="linux",acquired=Path("/tmp/acquired"))
        words=target.original_arguments(args,Path("/tmp/app"),Path("/tmp/out"),{"godot_archive":"engine.zip","godot":"engine"})
        self.assertEqual(words[words.index("--runtime-artifact")+1],"/tmp/acquired/linux-runtime")
        self.assertNotIn("--native-candidate",words)


class ProviderControls(unittest.TestCase):
    def setUp(self):
        self.spec={"run_id":101,"attempt":1,"job_id":202}
        self.run={"id":101,"run_attempt":1,"head_sha":target.SOURCE,"head_branch":target.APP_BRANCH,
                  "event":"push","path":target.CORRECTNESS_WORKFLOW}
        self.job={"id":202,"run_id":101,"run_attempt":1,"head_sha":target.SOURCE,
                  "name":"windows x86_64","status":"completed","conclusion":"success"}
        self.pin={"id":303,"bytes":123,"sha256":"a"*64}
        self.artifact={"id":303,"name":"archive","size_in_bytes":123,"expired":False,
                       "digest":"sha256:"+"a"*64,"workflow_run":{"id":101,"head_sha":target.SOURCE}}

    def test_actual_fixed_provider_and_archive_join(self):
        target.validate_run(self.run,self.spec,target.CORRECTNESS_WORKFLOW,"push")
        target.validate_job(self.job,self.spec,"windows x86_64")
        target.validate_artifact(self.artifact,self.pin,101,"archive")

    def test_source_route_branch_and_attempt_substitution_refused(self):
        for key,value in (("head_sha","0"*40),("head_branch","other"),("run_attempt",2),("event","workflow_dispatch"),("path","other.yml")):
            with self.subTest(field=key),self.assertRaises(ValueError):
                target.validate_run(dict(self.run,**{key:value}),self.spec,target.CORRECTNESS_WORKFLOW,"push")

    def test_nonpositive_or_boolean_provider_ids_refused(self):
        for key in ("run_id","attempt"):
            for value in (0,-1,True):
                with self.subTest(field=key,value=value),self.assertRaises(ValueError):
                    target.validate_run(self.run,dict(self.spec,**{key:value}),target.CORRECTNESS_WORKFLOW,"push")

    def test_wrong_or_failed_native_producer_refused(self):
        for key,value in (("id",203),("run_id",102),("head_sha","0"*40),("conclusion","failure"),("name","linux build x86_64")):
            with self.subTest(field=key),self.assertRaises(ValueError):
                target.validate_job(dict(self.job,**{key:value}),self.spec,"windows x86_64")

    def test_archive_metadata_must_match_exact_id_size_digest_source(self):
        for key,value in (("id",304),("size_in_bytes",124),("digest","sha256:"+"b"*64),("expired",True)):
            with self.subTest(field=key),self.assertRaises(ValueError):
                target.validate_artifact(dict(self.artifact,**{key:value}),self.pin,101,"archive")

    def test_archive_boolean_id_and_unrelated_head_refused(self):
        with self.assertRaises(ValueError):
            target.validate_artifact(self.artifact,dict(self.pin,id=True),101,"archive")
        with self.assertRaises(ValueError):
            target.validate_artifact(dict(self.artifact,workflow_run={"id":101,"head_sha":"0"*40}),self.pin,101,"archive")

    def test_complete_pagination_retains_both_pages(self):
        client=Mock()
        client.json.side_effect=[{"total_count":101,"jobs":[{"id":i} for i in range(100)]},
                                 {"total_count":101,"jobs":[{"id":100}]}]
        self.assertEqual(len(target.pages(client,"/endpoint","jobs")),101)

    def test_incomplete_duplicate_or_shifting_provider_inventory_refused(self):
        alternatives=[
            [{"total_count":2,"jobs":[{"id":1}]}],
            [{"total_count":2,"jobs":[{"id":1},{"id":1}]}],
            [{"total_count":101,"jobs":[{"id":i} for i in range(100)]},{"total_count":100,"jobs":[{"id":100}]}],
        ]
        for rows in alternatives:
            client=Mock();client.json.side_effect=rows
            with self.subTest(rows=len(rows)),self.assertRaises(ValueError):
                target.pages(client,"/endpoint","jobs")


def emission_status(active):
    return {"default_enabled":False,"active":active,"pending_draw":False,"program_valid":active,
            "retired":False,"fills":2 if active else 0,"guarded_reuses":10 if active else 0,
            "invalidations":1,"reason":"retained" if active else "unsupported_or_disabled"}


class TraceControls(unittest.TestCase):
    def make(self,state="on",platform="windows"):
        active=state=="on" and platform=="windows"
        rows=[]
        for ordinal in (1,2):
            rows.append({"schema":"cybersand.palette-static-region.trace.v1","diagnostic":True,"source":target.SOURCE,
                "process_id":10,"owner_id":20,"requested":False,"emission_requested":state=="on",
                "max_rows":128,"interval_usec":10000000,"row":ordinal,"time_usec":ordinal*10000000,
                "rendered_frame":ordinal,"process_frame":ordinal,"dropped":0,"observer_calls":ordinal,
                "observer_elapsed_usec_before_row":0,"previous_emission_elapsed_usec":0,
                "emission_reuse":emission_status(active)})
        summary={"schema":"cybersand.palette-static-region.trace-summary.v1","diagnostic":True,"source":target.SOURCE,
            "process_id":10,"owner_id":20,"rows":2,"max_rows":128,"emission_requested":state=="on",
            "emission_reuse":emission_status(active),"dropped":0,"observer_calls":2,"observer_elapsed_usec_before_summary":0}
        return rows,[summary]

    def read(self,rows,summaries,state="on",platform="windows",natural=True):
        raw="".join("PALETTE_STATIC_REGION_TRACE "+json.dumps(x)+"\n" for x in rows)
        raw+="".join("PALETTE_STATIC_REGION_TRACE_SUMMARY "+json.dumps(x)+"\n" for x in summaries)
        return target.emission_trace(raw,state,platform,10,natural)

    def test_observed_actual_hits_and_pre_retire_summary_are_valid(self):
        rows,summaries=self.make()
        self.assertFalse(summaries[0]["emission_reuse"]["retired"])
        self.assertEqual(self.read(rows,summaries)["sampled_active_reuse_rows"],2)

    def test_default_off_and_linux_on_are_conservative_fallback(self):
        for state,platform in (("off","windows"),("default","linux"),("on","linux")):
            with self.subTest(state=state,platform=platform):
                self.assertEqual(self.read(*self.make(state,platform),state,platform)["sampled_active_reuse_rows"],0)

    def test_on_without_actual_returned_hit_refused(self):
        rows,summaries=self.make()
        for row in rows:row["emission_reuse"]=emission_status(False)
        summaries[0]["emission_reuse"]=emission_status(False)
        with self.assertRaisesRegex(ValueError,"No actual returned"):
            self.read(rows,summaries)

    def test_no_default_or_linux_reuse_is_inferred(self):
        for state,platform in (("off","windows"),("on","linux")):
            rows,summaries=self.make(state,platform);rows[0]["emission_reuse"]=emission_status(True)
            with self.subTest(state=state,platform=platform),self.assertRaises(ValueError):
                self.read(rows,summaries,state,platform)

    def test_regional_setting_or_source_pid_drift_refused(self):
        for key,value in (("requested",True),("source","0"*40),("process_id",11),("emission_requested",False)):
            rows,summaries=self.make();rows[0][key]=value
            with self.subTest(field=key),self.assertRaises(ValueError):
                self.read(rows,summaries)

    def test_original_trace_rate_cap_and_order_are_required(self):
        for key,value in (("interval_usec",9999999),("max_rows",129),("row",3),("time_usec",10000001)):
            rows,summaries=self.make();rows[1][key]=value
            with self.subTest(field=key),self.assertRaises(ValueError):
                self.read(rows,summaries)

    def test_natural_owner_requires_summary_and_failed_owner_may_lack_it(self):
        rows,_=self.make()
        with self.assertRaisesRegex(ValueError,"retirement summary"):
            self.read(rows,[])
        self.assertEqual(self.read(rows,[],natural=False)["summarized_owners"],0)

    def test_duplicate_owner_summary_refused(self):
        rows,summaries=self.make()
        with self.assertRaises(ValueError):self.read(rows,summaries*2)

    def test_invalid_lifecycle_or_counter_types_refused(self):
        for key,value in (("guarded_reuses",True),("fills",-1),("active",1),("retired",None),("default_enabled",True)):
            rows,summaries=self.make();rows[0]["emission_reuse"][key]=value
            with self.subTest(field=key),self.assertRaises(ValueError):self.read(rows,summaries)


class ArmControls(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory();self.root=Path(self.temp.name)
        self.directory=self.root/"arm";self.directory.mkdir()
        self.native="a"*64;self.controls={"godot/tests/test_megaflora_performance_app.gd":"b"*64,
                                       "godot/tests/fixtures/megaflora_performance_rest_cut.json":"c"*64}
        self.source={"commit":target.SOURCE,"tree":target.TREE};self.runtime={"native_sha256":self.native}
        self.producer={"original_source":self.source,"runtime":self.runtime,"native_sha256":self.native}
        self.ready={"source":target.SOURCE,"rendering_driver":"opengl3_angle","root_hdr_2d":True,"video_adapter":"same renderer"}
        self.terminal={"ok":True,"failures":[],"native_backend":True,"checks":1937,
            "performance":{"natural_shutdown":True,"mature_census":{"counts":[1]},"recovered_census":{"counts":[1]},"response_steps":10},
            "source_identity":{"source_sha":target.SOURCE,"native_sha256":self.native,"expected_native_sha256":self.native,
                "performance_app_sha256":self.controls["godot/tests/test_megaflora_performance_app.gd"],
                "performance_fixture_sha256":self.controls["godot/tests/fixtures/megaflora_performance_rest_cut.json"]}}
        self.process={"status":"passed","returncode":0,"natural_completion":True,"timeout_seconds":1200.0,"seconds":1100.0,"log":"case.log"}
        self.imported=dict(self.process,seconds=2.0)
        self.row={"case":{"name":"test_megaflora_performance_app","requires_display":True,"timeout_seconds":1200.0,
                           "flags":["--script","res://tests/test_megaflora_performance_app.gd"]},
                  "process":self.process,"failed":False,"installed_world":self.ready,
                  "original_mature_terminal":{"terminal_ok":True},"profile_roots":{k:"D:\\profiles\\0\\"+k for k in target.PROFILE_KEYS}}
        self.scoped={"source":self.source,"runtime":self.runtime,"source_drift":False,"group":"mature",
            "material_domain_requested":"default","static_region_cache_requested":"off","static_region_trace_requested":False,
            "cases":[{"case":{"name":"import"},"process":self.imported,"failed":False},self.row],"status":"passed","engine":{"version":"4.7"},"errors":[]}

    def tearDown(self):self.temp.cleanup()

    def write(self):
        path=self.directory/"01-test_megaflora_performance_app";path.mkdir(exist_ok=True)
        text="WORKBENCH_LAUNCH_READY "+json.dumps(self.ready)+"\nMEGAFLORA_PERFORMANCE_APP_RESULT "+json.dumps(self.terminal)+"\n"
        (path/"case.log").write_text(text);self.row["log_sha256"]=target.sha(path/"case.log")
        target.save(self.directory/"scoped-candidate.json",self.scoped)

    def read(self):
        self.write();return target.summarize_arm(self.directory,"on","windows",self.producer,self.controls)

    def test_original_natural_case_and_margin_retained(self):
        result=self.read();self.assertEqual((result["status"],result["seconds"],result["margin_seconds"]),("passed",1100,100))

    def test_late_natural_flag_does_not_create_a_pass(self):
        self.process["seconds"]=1200.001
        with self.assertRaisesRegex(ValueError,"literal1200"):self.read()

    def test_late_natural_import_is_also_refused(self):
        self.imported["seconds"]=1200.001
        with self.assertRaisesRegex(ValueError,"import result"):self.read()

    def test_exact_literal_deadline_is_allowed_without_added_grace(self):
        self.process["seconds"]=1200.0;self.assertEqual(self.read()["margin_seconds"],0.0)

    def test_failed_timeout_stays_failed_with_late_terminal(self):
        self.process.update(seconds=1200.1,natural_completion=False,returncode=1,status="failed")
        self.scoped["status"]="failed";self.row["failed"]=True
        self.assertEqual(self.read()["status"],"failed")

    def test_nonfinite_or_boolean_elapsed_is_refused(self):
        for value in (float("nan"),float("inf"),True,-1):
            self.process["seconds"]=value
            with self.subTest(value=value),self.assertRaises(ValueError):self.read()

    def test_missing_census_or_response_work_is_not_equality(self):
        for key,value in (("mature_census",{}),("recovered_census",None),("response_steps",0)):
            old=self.terminal["performance"][key];self.terminal["performance"][key]=value
            with self.subTest(field=key),self.assertRaises(ValueError):self.read()
            self.terminal["performance"][key]=old

    def test_source_native_or_original_fixture_substitution_refused(self):
        for key in ("source_sha","native_sha256","performance_app_sha256","performance_fixture_sha256"):
            old=self.terminal["source_identity"][key];self.terminal["source_identity"][key]="0"*len(old)
            with self.subTest(field=key),self.assertRaises(ValueError):self.read()
            self.terminal["source_identity"][key]=old

    def test_default_policy_and_full_population_cannot_change(self):
        for key,value in (("group","other"),("material_domain_requested","off"),("static_region_cache_requested","on"),("static_region_trace_requested",True)):
            old=self.scoped[key];self.scoped[key]=value
            with self.subTest(field=key),self.assertRaises(ValueError):self.read()
            self.scoped[key]=old

    def test_graphical_real_renderer_and_hdr_are_required(self):
        for key,value in (("rendering_driver","headless"),("root_hdr_2d",False),("video_adapter","")):
            old=self.ready[key];self.ready[key]=value
            with self.subTest(field=key),self.assertRaises(ValueError):self.read()
            self.ready[key]=old

    def test_all_four_fresh_profile_sets_are_required(self):
        row=self.read();rows=[copy.deepcopy(row) for _ in range(4)]
        for index,value in enumerate(rows):value["profile_roots"]={k:f"D:\\profiles\\{index}\\{k}" for k in target.PROFILE_KEYS}
        target.comparable(rows,"windows")
        rows[1]["profile_roots"]=dict(rows[0]["profile_roots"])
        with self.assertRaisesRegex(ValueError,"reused"):target.comparable(rows,"windows")

    def test_adapter_or_engine_drift_is_not_same_host_control(self):
        row=self.read();rows=[copy.deepcopy(row) for _ in range(4)]
        for index,value in enumerate(rows):value["profile_roots"]={k:f"D:\\profiles\\{index}\\{k}" for k in target.PROFILE_KEYS}
        rows[1]["engine"]={"version":"different"}
        with self.assertRaisesRegex(ValueError,"controls differ"):target.comparable(rows,"windows")


class CorrectnessReplayControls(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory();self.base=Path(self.temp.name)
        self.root=self.base/"app";self.root.mkdir();self.acquired=self.base/"acquired"
        self.directory=self.acquired/"correctness/emission-target-controls";self.directory.mkdir(parents=True)
        (self.root/"CONTROL.txt").write_text("source-owned")
        path=self.root/target.CORRECTNESS;path.parent.mkdir(parents=True);path.write_text("# synthetic reader adapter\n")
        inputs={"CONTROL.txt":target.sha(self.root/"CONTROL.txt")}
        self.reader=SimpleNamespace(ROOT=self.root,INPUTS=("CONTROL.txt",),
            read_component=Mock(return_value={"status":"passed"}),read_main=Mock(return_value={"status":"passed"}),
            read_step=Mock(return_value={"status":"passed"}),original_main=Mock(return_value={"status":"passed"}))
        self.names=["import","parse-emission-target","parse-emission-main","parse-emission-step",
                    "emission-target","emission-main","emission-step","test_cumulative_mechanical_workbench"]
        self.clocks=[1200,300,300,300,1200,1200,1200,600]
        self.cases=[]
        for i,(name,clock) in enumerate(zip(self.names,self.clocks)):
            directory=self.directory/f"{i:02d}-{name}";directory.mkdir();(directory/"case.log").write_text("synthetic\n")
            target.save(directory/"installed-world.json",{})
            self.cases.append({"case":{"name":name},"failed":False,
                "process":{"status":"passed","natural_completion":True,"returncode":0,"timeout_seconds":float(clock),"seconds":1.0,"log":"case.log"},
                "log_sha256":target.sha(directory/"case.log"),"profile_roots":{k:f"D:\\profiles\\{i}\\{k}" for k in target.PROFILE_KEYS}})
        self.receipt={"schema":"cybersand.emission-target.correctness-supervisor.v1","status":"passed","errors":[],
            "opt_in":True,"default_changed":False,"source":{"commit":target.SOURCE,"tree":target.TREE,"observer_inputs":inputs},
            "runtime":{"cybersand_runtime":{"sha256":"a"*64}},"cases":self.cases}

    def tearDown(self):self.temp.cleanup()

    def read(self):
        target.save(self.directory/"supervisor.json",self.receipt)
        spec=SimpleNamespace(loader=SimpleNamespace(exec_module=Mock()))
        with patch.object(target.importlib.util,"spec_from_file_location",return_value=spec), \
             patch.object(target.importlib.util,"module_from_spec",return_value=self.reader):
            return target.replay_correctness(self.root,self.acquired,self.base/"replay.json")

    def test_all_eight_clocks_and_four_original_readers_replayed(self):
        self.assertEqual(self.read()["status"],"passed")
        for key in ("read_component","read_main","read_step","original_main"):getattr(self.reader,key).assert_called_once()

    def test_every_late_natural_correctness_child_is_refused(self):
        for case,clock in zip(self.cases,self.clocks):
            case["process"]["seconds"]=clock+0.001
            with self.subTest(case=case["case"]["name"]),self.assertRaisesRegex(ValueError,"process/clock"):self.read()
            case["process"]["seconds"]=1.0

    def test_nonfinite_missing_boolean_correctness_time_is_refused(self):
        for value in (None,True,float("inf"),-1):
            self.cases[0]["process"]["seconds"]=value
            with self.subTest(value=value),self.assertRaises(ValueError):self.read()

    def test_cancellation_child_and_original_main_cannot_be_skipped(self):
        self.receipt["cases"]=[x for x in self.cases if x["case"]["name"]!="emission-step"]
        with self.assertRaisesRegex(ValueError,"population"):self.read()

    def test_failed_or_default_correctness_is_not_an_arming_prerequisite(self):
        for key,value in (("status","failed"),("opt_in",False),("default_changed",True)):
            old=self.receipt[key];self.receipt[key]=value
            with self.subTest(field=key),self.assertRaisesRegex(ValueError,"did not pass"):self.read()
            self.receipt[key]=old

    def test_reused_correctness_profiles_are_refused(self):
        self.cases[1]["profile_roots"]=dict(self.cases[0]["profile_roots"])
        with self.assertRaisesRegex(ValueError,"roots were reused"):self.read()



class ChildBoundaryControls(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory();self.root=Path(self.temp.name);self.app=self.root/"app";self.app.mkdir()
        self.prepared=self.root/"prepared.json";self.injection=self.root/"injection.json"
        self.observer={"source":"e"*40,"tree":"f"*40,"support":{}}
        target.save(self.prepared,{"status":"passed","source":target.SOURCE,"tree":target.TREE,
                                  "platform":"windows","observer":self.observer,"controls":{},"godot_archive":"engine.zip"})
        self.args=SimpleNamespace(platform="windows",state="on",app=self.app,prepared=self.prepared,
             expected_source="e"*40,acquired=self.root/"acquired",injection=self.injection,output=self.root/"out")
        self.environments=[]
        def fresh(*args,**kwargs):
            value={"PATH":"original",**{k:f"D:\\fresh\\{len(self.environments)}\\{k}" for k in target.PROFILE_KEYS}}
            self.environments.append(dict(value));return value
        self.fresh=fresh;self.original=SimpleNamespace(fresh_environment=fresh)
        self.observed=[]
        def main(words):
            self.observed.append((words,self.original.fresh_environment(),self.original.fresh_environment()))
            return 0
        self.original.main=main

    def tearDown(self):self.temp.cleanup()

    def execute(self):
        with patch.object(target,"intent",return_value={"platforms":["windows"]}), \
             patch.object(target,"observer_identity",return_value=self.observer), \
             patch.object(target,"app_guard",return_value={}), \
             patch.object(target,"load_original",return_value=self.original), \
             patch.object(target,"sha",return_value=target.ORIGINAL_SHA256):
            return target.child(self.args)

    def test_only_original_fresh_boundary_receives_the_two_explicit_values(self):
        self.assertEqual(self.execute(),0);self.assertIs(self.original.fresh_environment,self.fresh)
        for environment,observed in zip(self.environments,self.observed[0][1:]):
            self.assertEqual({k:v for k,v in observed.items() if k not in (target.ENV_KEY,target.TRACE_KEY)},environment)
            self.assertEqual(observed[target.ENV_KEY],"1");self.assertEqual(observed[target.TRACE_KEY],"1")
        receipt=target.read(self.injection);self.assertEqual(len(receipt["fresh_calls"]),2)
        self.assertEqual(receipt["original_runner_returncode"],0)

    def test_original_function_is_restored_after_exception(self):
        def fail(words):
            self.original.fresh_environment()
            raise RuntimeError("actual original runner failed")
        self.original.main=fail
        with self.assertRaisesRegex(RuntimeError,"original runner"):self.execute()
        self.assertIs(self.original.fresh_environment,self.fresh)
        self.assertIn("RuntimeError",target.read(self.injection)["error"])

    def test_environment_receipt_joins_actual_original_profiles(self):
        self.execute();value=target.read(self.injection)
        scoped={"cases":[{"profile_roots":x["profile_roots"]} for x in value["fresh_calls"]]}
        self.assertEqual(target.check_injection(self.injection,scoped,"on",0),value)
        scoped["cases"][1]["profile_roots"]=dict(scoped["cases"][0]["profile_roots"])
        with self.assertRaisesRegex(ValueError,"profile/request"):target.check_injection(self.injection,scoped,"on",0)


class OriginalLoopControls(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory();self.root=Path(self.temp.name)
        self.app=self.root/"app";self.app.mkdir();self.acquired=self.root/"acquired";self.acquired.mkdir()
        target.save(self.acquired/"acquisition.json",{"status":"synthetic source-control only"})
        self.prepared_dir=self.root/"prepared";self.prepared_dir.mkdir()
        target.save(self.prepared_dir/"correctness-replay.json",{"status":"synthetic source-control only"})
        self.prepared_path=self.prepared_dir/"prepared.json"
        self.observer={"source":"e"*40,"tree":"f"*40,"support":{}}
        self.native=self.app/target.NATIVE["windows"];self.native.parent.mkdir(parents=True);self.native.write_bytes(b"synthetic-native")
        self.rapier=self.app/target.RAPIER["windows"];self.rapier.parent.mkdir(parents=True);self.rapier.write_bytes(b"synthetic-rapier")
        self.engine=self.root/"engine.zip";self.engine.write_bytes(b"synthetic engine")
        self.source={"commit":target.SOURCE,"tree":target.TREE};self.runtime={"identity":"synthetic"}
        self.prepared={"status":"passed","observer":self.observer,"platform":"windows","source":target.SOURCE,"tree":target.TREE,
            "app":str(self.app),"godot_archive":str(self.engine),"godot_archive_sha256":target.sha(self.engine),
            "acquisition_sha256":target.sha(self.acquired/"acquisition.json"),
            "correctness":{"status":"passed","sha256":target.sha(self.prepared_dir/"correctness-replay.json")},
            "native_sha256":target.sha(self.native),"rapier_sha256":target.sha(self.rapier),
            "controls":{},"original_source":self.source,"runtime":self.runtime}
        target.save(self.prepared_path,self.prepared)
        self.args=SimpleNamespace(platform="windows",app=self.app,acquired=self.acquired,prepared=self.prepared_path,
            expected_source="e"*40,output=self.root/"observed")
        self.executed=[];self.failed=set();self.readback_failed=set();self.drift=None;self.different_work=False

    def tearDown(self):self.temp.cleanup()

    def application(self,command,**kwargs):
        index=len(self.executed);self.executed.append(command)
        directory=Path(command[command.index("--output")+1]);directory.mkdir()
        case=directory/"01-test_megaflora_performance_app";case.mkdir();(case/"case.log").write_text("")
        scoped={"source_drift":index==self.drift,"source":self.source,"runtime":self.runtime,
                "cases":[{},{"process":{"log":"case.log"},"installed_world":{"process_id":10}}]}
        target.save(directory/"scoped-candidate.json",scoped)
        return SimpleNamespace(returncode=1 if index in self.failed else 0)

    def summary(self,directory,state,platform,prepared,controls):
        index=int(directory.name[:2])
        if index in self.readback_failed:raise ValueError("actual original reader failed")
        census={"counts":[2 if self.different_work and index==1 else 1]}
        return {"status":"failed" if index in self.failed else "passed","seconds":1100+index,"margin_seconds":100-index,
            "mature_census":census,"recovered_census":{"counts":[1]},"phase_scalars":{"response_steps":10},
            "profile_roots":{k:f"D:\\profiles\\{index}\\{k}" for k in target.PROFILE_KEYS},
            "video_adapter":"same adapter","rendering_driver":"opengl3_angle","root_hdr_2d":True,"engine":{"version":"4.7"}}

    def execute(self):
        with patch.object(target,"intent",return_value={"platforms":["windows"]}), \
             patch.object(target,"observer_identity",return_value=self.observer), \
             patch.object(target,"app_guard",return_value={}), \
             patch.object(target.sys,"platform","win32"), \
             patch.object(target.platform,"platform",return_value="synthetic Windows source-control"), \
             patch.object(target.platform,"node",return_value="same host"), \
             patch.object(target.platform,"processor",return_value="same processor"), \
             patch.object(target.subprocess,"run",side_effect=self.application), \
             patch.object(target,"check_injection",return_value={"status":"synthetic separate-boundary test"}), \
             patch.object(target,"summarize_arm",side_effect=self.summary), \
             patch.object(target,"emission_trace",return_value={"sampled_active_reuse_rows":1}), \
             contextlib.redirect_stdout(io.StringIO()):
            code=target.run(self.args)
        return code,target.read(self.args.output/"receipt.json")

    def test_balanced_original_order_and_outer_bound_are_retained(self):
        code,receipt=self.execute();self.assertEqual(code,0)
        self.assertEqual([x[x.index("--state")+1] for x in self.executed],["on","off","off","on"])
        self.assertEqual(receipt["outer_owner"]["minutes"],292)
        self.assertFalse(receipt["full_admission"]);self.assertFalse(receipt["comparison"]["causal_gain_qualified"])

    def test_failed_original_does_not_skip_later_safe_arms(self):
        self.failed={0,2};code,receipt=self.execute()
        self.assertEqual((code,len(self.executed)),(1,4));self.assertEqual(receipt["status"],"failed")
        self.assertEqual([r["runner_returncode"] for r in receipt["arms"]],[1,0,1,0])

    def test_failed_readback_does_not_skip_later_safe_arms(self):
        self.readback_failed={1};code,receipt=self.execute()
        self.assertEqual((code,len(self.executed)),(1,4));self.assertIn("readback_error",receipt["arms"][1])

    def test_source_drift_stops_later_execution(self):
        self.drift=1;code,receipt=self.execute()
        self.assertEqual((code,len(self.executed)),(1,2));self.assertIn("source/runtime",receipt["errors"][0])

    def test_unequal_observed_work_is_retained_without_causal_credit(self):
        self.different_work=True;code,receipt=self.execute()
        self.assertEqual(code,0);self.assertFalse(receipt["observations"]["mature_censuses_equal"])
        self.assertFalse(receipt["comparison"]["work_equality_observed"]);self.assertFalse(receipt["comparison"]["causal_gain_qualified"])



class FixedLinuxProviderControls(unittest.TestCase):
    def setUp(self):
        self.spec={"run_id":321,"attempt":1,"job_id":654}
        self.run={"id":321,"run_attempt":1,"head_sha":target.LINUX_PRODUCER_SOURCE,
                  "head_branch":target.LINUX_PRODUCER_BRANCH,"event":"push",
                  "path":target.LINUX_PRODUCER_WORKFLOW,"status":"completed","conclusion":"success"}
        self.job={"id":654,"run_id":321,"run_attempt":1,"head_sha":target.LINUX_PRODUCER_SOURCE,
                  "name":target.LINUX_PRODUCER_JOB,"status":"completed","conclusion":"success"}
        self.commit={"sha":target.LINUX_PRODUCER_SOURCE,"tree":{"sha":target.LINUX_PRODUCER_TREE},
                     "parents":[{"sha":target.SOURCE}]}
        self.comparison={"status":"ahead","total_commits":1,"base_commit":{"sha":target.SOURCE},
                         "merge_base_commit":{"sha":target.SOURCE},
                         "files":[{"filename":p,"sha":v[0],"status":"added"}
                                  for p,v in target.LINUX_PRODUCER_FILES.items()]}

    def check(self):
        target.validate_linux_producer(self.run,self.job,self.spec,self.commit,self.comparison)

    def test_true_observer_and_compiled_sources_remain_distinct(self):
        self.assertNotEqual(target.LINUX_PRODUCER_SOURCE,target.SOURCE)
        self.check()

    def test_compiled_source_cannot_relabel_actual_observer(self):
        self.run["head_sha"]=target.SOURCE
        with self.assertRaises(ValueError): self.check()

    def test_wrong_workflow_or_event_refuses(self):
        for field,value in (("path",target.SCOPED_WORKFLOW),("event","workflow_dispatch"),
                            ("head_branch",target.APP_BRANCH)):
            with self.subTest(field=field):
                old=self.run[field];self.run[field]=value
                with self.assertRaises(ValueError): self.check()
                self.run[field]=old

    def test_incomplete_or_failed_actual_build_refuses(self):
        for row in (self.run,self.job):
            for field,value in (("status","in_progress"),("conclusion","failure")):
                old=row[field];row[field]=value
                with self.assertRaises(ValueError): self.check()
                row[field]=old

    def test_wrong_job_attempt_name_or_identity_refuses(self):
        for field,value in (("id",655),("run_attempt",2),("name","linux build x86_64"),("head_sha",target.SOURCE)):
            old=self.job[field];self.job[field]=value
            with self.assertRaises(ValueError): self.check()
            self.job[field]=old

    def test_nonpositive_or_boolean_pins_refuse(self):
        for field in ("run_id","attempt","job_id"):
            for value in (0,-1,True,"1"):
                old=self.spec[field];self.spec[field]=value
                with self.assertRaises(ValueError): self.check()
                self.spec[field]=old

    def test_unreviewed_observer_tree_or_parent_refuses(self):
        self.commit["tree"]["sha"]="a"*40
        with self.assertRaises(ValueError): self.check()
        self.commit["tree"]["sha"]=target.LINUX_PRODUCER_TREE
        self.commit["parents"].append({"sha":"a"*40})
        with self.assertRaises(ValueError): self.check()

    def test_hidden_production_change_or_changed_producer_blob_refuses(self):
        self.comparison["files"].append({"filename":"native/src/world.cpp","sha":"b"*40,"status":"modified"})
        with self.assertRaises(ValueError): self.check()
        self.comparison["files"].pop()
        self.comparison["files"][0]["sha"]="c"*40
        with self.assertRaises(ValueError): self.check()

    def test_foreign_compare_base_or_history_refuses(self):
        self.comparison["base_commit"]["sha"]="d"*40
        with self.assertRaises(ValueError): self.check()
        self.comparison["base_commit"]["sha"]=target.SOURCE
        self.comparison["total_commits"]=2
        with self.assertRaises(ValueError): self.check()

    def test_auxiliary_archive_requires_explicit_actual_api_head(self):
        pin={"id":987,"bytes":123,"sha256":"a"*64}
        artifact={"id":987,"name":"linux-runtime-321-1","size_in_bytes":123,"expired":False,
                  "digest":"sha256:"+"a"*64,"workflow_run":{"id":321,"head_sha":target.LINUX_PRODUCER_SOURCE}}
        target.validate_artifact(artifact,pin,321,"linux-runtime-321-1",target.LINUX_PRODUCER_SOURCE)
        with self.assertRaises(ValueError):
            target.validate_artifact(artifact,pin,321,"linux-runtime-321-1")
        artifact["workflow_run"]["head_sha"]=target.SOURCE
        with self.assertRaises(ValueError):
            target.validate_artifact(artifact,pin,321,"linux-runtime-321-1",target.LINUX_PRODUCER_SOURCE)


class FixedLinuxPayloadControls(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.directory=Path(self.tmp.name)
        self.producer={"run_id":321,"attempt":1,"job_id":654}
        self.hashes={name:"1"*64 for name in (
            target.SCOPED_WORKFLOW,"tools/ci/native_build_capacity.py",
            "tools/ci/execution_telemetry.py","tools/ci/execution_policy.py",
            "godot/tests/support/ci_execution_policy.json")}
        native=Path(target.NATIVE["linux"]).name
        rapier=Path(target.RAPIER["linux"]).name
        (self.directory/native).write_bytes(b"\x7fELFsynthetic native unit fixture")
        (self.directory/rapier).write_bytes(b"\x7fELFsynthetic backend unit fixture")
        self.native_sha=target.sha(self.directory/native)
        actual_sha=target.sha
        self.addCleanup(patch.stopall)
        self.mock_sha=patch.object(target,"sha",side_effect=lambda p:
            "e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e"
            if Path(p).name==rapier else actual_sha(p)).start()
        self.before={
            "schema":"cybersand.fixed-linux-native-producer.v1",
            "observer":{"source":target.LINUX_PRODUCER_SOURCE,"tree":target.LINUX_PRODUCER_TREE},
            "compiled":{"source":target.SOURCE,"tree":target.TREE},
            "provider":{"GITHUB_SHA":target.LINUX_PRODUCER_SOURCE,
                "GITHUB_REF":"refs/heads/"+target.LINUX_PRODUCER_BRANCH,"GITHUB_EVENT_NAME":"push",
                "GITHUB_REPOSITORY":"techrote/cybersand","GITHUB_RUN_ID":"321",
                "GITHUB_RUN_ATTEMPT":"1","GITHUB_JOB":"linux-build"},
            "observer_files":{p:v[1] for p,v in target.LINUX_PRODUCER_FILES.items()},
            "original_source_files":self.hashes,"github_environment_overridden":False,
            "accepted_runtime_publication":False}
        self.capacity={"schema":"cybersand-native-build-capacity-v1","target":"linux",
            "maximum_admitted_jobs":4,"selected_scons_jobs":2,"reason":"unit fixture",
            "source":{"commit":target.LINUX_PRODUCER_SOURCE,"tree":target.LINUX_PRODUCER_TREE,
                "tracked_delta_sha256":None,"run_id":"321","run_attempt":"1","job":"linux-build"}}
        self.capture={"schema":"cybersand.cumulative-native-input-custody.v1",
            "source_commit":target.SOURCE,"source_tree":target.TREE,
            "scopes":["native"],"inputs":{"native/unit.cpp":{"sha256":"2"*64}}}
        self.manifest={"schema":"cybersand.rapier-production.native-candidate.v1",
            "source_commit":target.SOURCE,"source_tree":target.TREE,"platform":"linux",
            "artifact":native,"accepted_runtime_publication":False,
            "source_inputs":{"native/unit.cpp":"2"*64},"sha256":self.native_sha,
            "size":(self.directory/native).stat().st_size}
        target.save(self.directory/"native-candidate.json",self.manifest)
        self.custody=dict(copy.deepcopy(self.capture),platform="linux",
            native_manifest_sha256=target.sha(self.directory/"native-candidate.json"),
            native_sha256=self.native_sha,accepted_runtime_publication=False)
        for name,row in (("producer-before.json",self.before),("observer-capacity.json",self.capacity),
                         ("input-before.json",self.capture),("native-input-custody.json",self.custody)):
            target.save(self.directory/name,row)
        (self.directory/"runtime.sha256").write_text("synthetic join fixture only\n")
        self.record=dict(copy.deepcopy(self.before),status="passed",
            runtime={name:{"bytes":(self.directory/name).stat().st_size,"sha256":target.sha(self.directory/name)}
                     for name in (native,rapier)},
            capacity_observer_sha256=target.sha(self.directory/"observer-capacity.json"),
            selected_scons_jobs=2,complete_native_input_count=1,compiled_source_input_count=1,
            native_manifest_sha256=target.sha(self.directory/"native-candidate.json"),
            native_input_custody_sha256=target.sha(self.directory/"native-input-custody.json"),
            original_generic_manifest_sha256=target.sha(self.directory/"runtime.sha256"),
            scope="Synthetic join tests; original CLI execution remains independently required.")
        target.save(self.directory/"producer-identity.json",self.record)

    def check(self):
        return target.validate_linux_identity(self.directory,self.producer,self.hashes,(2,"unit fixture"))

    def test_true_distinct_source_join(self):
        self.check()

    def test_environment_relabel_or_before_after_change_refuses(self):
        self.record["provider"]["GITHUB_SHA"]=target.SOURCE
        target.save(self.directory/"producer-identity.json",self.record)
        with self.assertRaises(ValueError): self.check()

    def test_workflow_hash_drift_refuses(self):
        self.record["observer_files"][target.LINUX_PRODUCER_WORKFLOW]="a"*64
        target.save(self.directory/"producer-identity.json",self.record)
        with self.assertRaises(ValueError): self.check()

    def test_native_source_relabel_refuses(self):
        self.capture["source_commit"]=target.LINUX_PRODUCER_SOURCE
        target.save(self.directory/"input-before.json",self.capture)
        with self.assertRaises(ValueError): self.check()

    def test_actual_capacity_from_wrong_source_or_attempt_refuses(self):
        for field,value in (("commit",target.SOURCE),("run_attempt","2")):
            old=self.capacity["source"][field];self.capacity["source"][field]=value
            target.save(self.directory/"observer-capacity.json",self.capacity)
            with self.assertRaises(ValueError): self.check()
            self.capacity["source"][field]=old

    def test_original_capacity_predicate_must_reproduce(self):
        with self.assertRaises(ValueError):
            target.validate_linux_identity(self.directory,self.producer,self.hashes,(4,"other"))

    def test_native_bytes_and_generic_manifest_drift_refuse(self):
        native=self.directory/Path(target.NATIVE["linux"]).name
        raw=native.read_bytes();native.write_bytes(raw+b"x")
        with self.assertRaises(ValueError): self.check()
        native.write_bytes(raw)
        (self.directory/"runtime.sha256").write_text("changed")
        with self.assertRaises(ValueError): self.check()

    def test_original_full_capture_and_manifest_join_are_required(self):
        self.custody["native_manifest_sha256"]="f"*64
        target.save(self.directory/"native-input-custody.json",self.custody)
        with self.assertRaises(ValueError): self.check()

    def test_false_publication_or_runtime_count_claim_refuses(self):
        self.record["accepted_runtime_publication"]=True
        target.save(self.directory/"producer-identity.json",self.record)
        with self.assertRaises(ValueError): self.check()
        self.record["accepted_runtime_publication"]=False
        self.record["compiled_source_input_count"]=0
        target.save(self.directory/"producer-identity.json",self.record)
        with self.assertRaises(ValueError): self.check()


class OriginalLinuxCustodyOwnerControls(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root=Path(self.tmp.name)/"source"
        self.directory=Path(self.tmp.name)/"payload"
        self.root.mkdir();self.directory.mkdir()
        self.directory.joinpath("producer-identity.json").write_text("{}\n")
        self.directory.joinpath("observer-capacity.json").write_text('{"host":{}}\n')
        self.output=Path(self.tmp.name)/"proof"
        self.producer={"run_id":321,"attempt":1,"job_id":654}
        self.record={"complete_native_input_count":163,"compiled_source_input_count":153}
        self.commands=[]
        self.mutation={}
        self.capacity=SimpleNamespace(ROOT=self.root,select_jobs=lambda host,n:(2,"fixture"))
        self.spec=SimpleNamespace(loader=SimpleNamespace(exec_module=lambda m:None))
        self.addCleanup(patch.stopall)
        patch.object(target,"git",side_effect=lambda root,*args,**kw:
                     target.SOURCE if args==("rev-parse","HEAD") else
                     target.TREE if args==("rev-parse","HEAD^{tree}") else "").start()
        patch.object(target.importlib.util,"spec_from_file_location",return_value=self.spec).start()
        patch.object(target.importlib.util,"module_from_spec",return_value=self.capacity).start()
        patch.object(target,"validate_linux_identity",return_value=self.record).start()
        realsha=target.sha
        patch.object(target,"sha",side_effect=lambda p:realsha(p) if Path(p).exists() else "1"*64).start()
        patch.object(target.subprocess,"run",side_effect=self.execute).start()

    def execute(self,command,**kw):
        self.commands.append(command)
        destination=Path(command[command.index("--output-dir")+1])
        destination.mkdir(parents=True)
        destination.joinpath("command.log").write_text('{"ok":true}\n')
        row={"status":"passed","natural_completion":True,"complete":True,"timed_out":False,
             "returncode":0,"timeout_seconds":300,"elapsed_seconds":0.1,
             "source":{"commit":target.SOURCE,"tree":target.TREE},
             "log_sha256":target.sha(destination/"command.log")}
        row.update(self.mutation)
        target.save(destination/"receipt.json",row)
        return SimpleNamespace(returncode=0,stdout="original fixture",stderr="")

    def check(self):
        return target.verify_linux_custody(self.root,self.directory,self.producer,self.output)

    def test_original_custody_cli_and_300_owner_are_literal(self):
        result=self.check()
        self.assertEqual(len(self.commands),1)
        words=self.commands[0]
        self.assertEqual(words[1],str(self.root/"tools/ci/run_timed_command.py"))
        self.assertEqual(words[2:4],["--policy-key","operation_seconds"])
        self.assertIn(str(self.root/"tools/cumulative_runtime_preflight/custody.py"),words)
        self.assertIn("verify",words)
        self.assertNotIn("--timeout-seconds",words)
        self.assertTrue(result["original_native_runtime_verified_inside_custody"])
        self.assertFalse(result["runtime_publication_claimed"])

    def test_late_natural_result_cannot_qualify(self):
        self.mutation={"elapsed_seconds":300.001}
        with self.assertRaises(ValueError):self.check()

    def test_surviving_descendant_or_non_natural_result_refuses(self):
        self.mutation={"surviving_descendants":{"99":{}}}
        with self.assertRaises(ValueError):self.check()

    def test_changed_original_clock_refuses(self):
        self.mutation={"timeout_seconds":301}
        with self.assertRaises(ValueError):self.check()

    def test_foreign_compiled_source_in_cli_receipt_refuses(self):
        self.mutation={"source":{"commit":target.LINUX_PRODUCER_SOURCE,"tree":target.LINUX_PRODUCER_TREE}}
        with self.assertRaises(ValueError):self.check()

    def test_failed_original_custody_receipt_refuses(self):
        self.mutation={"status":"failed","returncode":1,"natural_completion":False}
        with self.assertRaises(ValueError):self.check()

if __name__=="__main__":
    unittest.main()
