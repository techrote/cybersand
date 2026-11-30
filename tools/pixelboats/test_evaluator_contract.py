"""Adversarial custody tests: evidence, engine completion and sealed extraction."""
import copy
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch
import zipfile

import qualify
import package


class QualificationEvidence(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.path = self.root / "qualification.json"
        text = {
            "test_pixelboats_hydro_geometry": "PIXELBOATS_HYDRO_GEOMETRY: 50 checks, 0 failures\n",
            "test_pixelboats_rectangle_sweep": "PIXELBOATS_RECTANGLES PASS checks=1000\n",
            "test_pixelboats_large_world_native": "PIXELBOATS_LARGE_WORLD_NATIVE PASS checks=2000 canvases=7 warmup_per_canvas=64 measured_per_canvas=128 no_gpu_fps_claim=true\n",
            "test_pixelboats_flooding_workbench": 'PIXELBOATS_FLOODING_WORKBENCH_RESULT {"passed":true,"checks":50,"failures":[]}\n',
            "test_pixelboats_voyage": 'PIXELBOATS_VOYAGE_RESULT {"passed":true,"checks":50,"failures":[],"fresh_process":true}\n',
            "test_pixelboats_canvas_contract": "PIXELBOATS_CANVAS PASS assertions=47\n",
            "test_pixelboats_checkpoint": "PIXELBOATS_CHECKPOINT PASS checks=200 captured_tick=96 resumed_ticks=96 bytes=1000 exact_native_state=true driver_phase_retained=true\n",
            "test_pixelboats_renaissance_contracts": "{\"suite\":\"pixelboats_renaissance_contracts\",\"checks\":100,\"failures\":0}\n",
            "test_pixelboats_flooding": "{\"suite\":\"pixelboats_flooding\",\"checks\":100,\"failures\":0,\"semantic_ticks\":1200}\n",
            "test_pixelboats_renaissance_mechanics": "PIXELBOATS_RENAISSANCE_MECHANICS: 100 checks, 0 failures, 1800 semantic steps\n",
            "test_pixelboats_large_world": "PIXELBOATS_LARGE_WORLD_RESULT {\"passed\":true,\"checks\":100,\"failures\":[],\"extent\":[8192,1024],\"semantic_ticks\":4000,\"physical_ticks\":4000,\"furthest_x\":7984,\"far_edge_paint_acknowledged\":true,\"headless\":false}\n",
            "import": "Godot engine import complete\n",
            "test_pixelboats_worker": "PIXELBOATS_WORKER: 23 checks, 0 failures\n",
            "test_pixelboats_water_driver": "PIXELBOATS_WATER_DRIVER: PASS (269 checks, 0 failures)\n",
            "test_pixelboats_hydromechanics": "PIXELBOATS_HYDROMECHANICS: 81 checks, 0 failures\n",
            "test_pixelboats_workbench": 'PIXELBOATS_WORKBENCH_RESULT {"checks":128,"failures":[],"passed":true,"headless":false}\n',
        }
        self.report = {"schema":"cybersand-pixelboats-qualification-v1", "status":"passed",
            "development":False,"completed":True,"results":[]}
        for name, output in text.items():
            log = self.root / (name + ".log")
            log.write_text(output)
            self.report["results"].append({"name":name,"status":"passed","returncode":0,
                "natural_completion":True,"log":log.name,"log_sha256":qualify.sha(log),
                "completion":qualify.completion(name,output),"requires_display":name.endswith("workbench"),
                "command":["pinned-godot", "--path", "source-matched-project"]})
        self.save()

    def save(self):
        qualify.write(self.path,self.report)

    def refused(self):
        self.save()
        with self.assertRaises(ValueError):
            qualify.verify_report(self.path,require_graphical=True)

    def test_complete_original_logs_are_required(self):
        self.assertEqual(qualify.verify_report(self.path,require_graphical=True),self.report)

    def test_incomplete_failed_development_and_implicit_statuses_refuse(self):
        baseline=copy.deepcopy(self.report)
        for key,value in (("completed",False),("status","running"),("development",True),("schema","unknown")):
            with self.subTest(key=key):
                self.report=copy.deepcopy(baseline);self.report[key]=value;self.refused()
        self.report=copy.deepcopy(baseline);del self.report["development"];self.refused()

    def test_missing_and_duplicate_cases_refuse(self):
        baseline=copy.deepcopy(self.report)
        self.report["results"].pop(0);self.refused()
        self.report=baseline;self.report["results"].append(self.report["results"][0]);self.refused()

    def test_timeout_and_failure_cannot_appear_as_pass(self):
        baseline=copy.deepcopy(self.report)
        for key,value in (("returncode",1),("natural_completion",False),("status","timeout")):
            self.report=copy.deepcopy(baseline);self.report["results"][1][key]=value;self.refused()

    def test_mutated_original_log_refuses(self):
        (self.root / self.report["results"][1]["log"]).write_text("replacement output")
        self.refused()

    def test_rehashed_missing_assertion_footer_refuses(self):
        row=self.report["results"][1];log=self.root / row["log"]
        log.write_text("Process started but did not complete assertions\n")
        row["log_sha256"]=qualify.sha(log);self.refused()

    def test_runtime_diagnostic_with_success_footer_refuses(self):
        row=self.report["results"][1];log=self.root / row["log"]
        log.write_text(log.read_text()+"ERROR: Native force observation invalid\n")
        row["log_sha256"]=qualify.sha(log);self.refused()

    def test_forged_assertion_count_refuses(self):
        self.report["results"][1]["completion"]["checks"]=999;self.refused()

    def test_graphical_metadata_alone_cannot_hide_headless_runtime(self):
        row=self.report["results"][-1];log=self.root / row["log"]
        output=log.read_text().replace('"headless":false','"headless":true')
        log.write_text(output);row["log_sha256"]=qualify.sha(log)
        row["completion"]=qualify.completion(row["name"],output);self.refused()

    def test_graphical_command_must_use_display(self):
        self.report["results"][-1]["command"].append("--headless");self.refused()

    def test_log_escape_refuses_even_matching_bytes(self):
        outside=self.root / "sub";outside.mkdir()
        row=self.report["results"][1]
        log=outside / "outside.log";log.write_bytes((self.root / row["log"]).read_bytes())
        row["log"]="sub/outside.log";self.refused()

    def test_failed_and_duplicate_footers_refuse(self):
        for name,text in (
            ("test_pixelboats_worker","PIXELBOATS_WORKER: 23 checks, 1 failures\n"),
            ("test_pixelboats_hydromechanics","PIXELBOATS_HYDROMECHANICS: 0 checks, 0 failures\n"),
            ("test_pixelboats_water_driver","PIXELBOATS_WATER_DRIVER: PASS\n"),
            ("test_pixelboats_workbench",'PIXELBOATS_WORKBENCH_RESULT {"checks":1,"passed":true,"failures":["force missing"]}\n'),
            ("test_pixelboats_worker","PIXELBOATS_WORKER: 23 checks, 0 failures\n"*2)):
            with self.subTest(name=name),self.assertRaises(ValueError):qualify.completion(name,text)


class SealedExtraction(unittest.TestCase):
    def setUp(self):
        self.temporary=tempfile.TemporaryDirectory();self.addCleanup(self.temporary.cleanup)
        self.root=Path(self.temporary.name)
        self.candidate={"source_commit":"a"*40,"source_tree":"b"*40,"sha256":"c"*64}
        self.archive=self.root / "evaluator.zip";self.receipt=self.root / "evaluator.json"
        self.args=SimpleNamespace(archive=self.archive,receipt=self.receipt,output=self.root / "extracted",
            expected_source=self.candidate["source_commit"],candidate=self.root / "candidate")
        self.manifest=b'{"complete":"payload"}\n'

    def seal(self,names=()):
        with zipfile.ZipFile(self.archive,"w") as archive:
            archive.writestr("candidate-manifest.json",self.manifest)
            for name in names:archive.writestr(name,b"payload")
        self.record={"schema":"cybersand-pixelboats-package-v1",**self.candidate,
            "native_sha256":self.candidate["sha256"],"archive_sha256":qualify.sha(self.archive),
            "manifest_sha256":qualify.hashlib.sha256(self.manifest).hexdigest()}
        qualify.write(self.receipt,self.record)

    def execute(self):
        with patch.object(package.custody,"candidate",return_value=self.candidate), \
                patch.object(package.custody,"verify_package",return_value={}):package.extract(self.args)

    def test_fresh_exact_archive_extracts(self):
        self.seal();self.execute();self.assertEqual((self.args.output / "candidate-manifest.json").read_bytes(),self.manifest)

    def test_source_mismatch_refuses_before_extraction(self):
        self.seal();self.args.expected_source="d"*40
        with self.assertRaises(ValueError):self.execute()
        self.assertFalse(self.args.output.exists())

    def test_runtime_mismatch_refuses_before_extraction(self):
        self.seal();self.record["native_sha256"]="d"*64;qualify.write(self.receipt,self.record)
        with self.assertRaises(ValueError):self.execute()
        self.assertFalse(self.args.output.exists())

    def test_changed_archive_refuses(self):
        self.seal();self.archive.write_bytes(self.archive.read_bytes()+b"changed")
        with self.assertRaises(ValueError):self.execute()

    def test_existing_extraction_directory_refuses(self):
        self.seal();self.args.output.mkdir()
        with self.assertRaises(ValueError):self.execute()

    def test_parent_absolute_windows_and_duplicate_paths_refuse(self):
        for names in (("../outside",),("/absolute",),("C:/absolute",),("dir\\escape",),("case","CASE")):
            with self.subTest(names=names):
                self.seal(names)
                with self.assertRaises(ValueError):self.execute()
                self.assertFalse(self.args.output.exists())


if __name__=="__main__":unittest.main()
