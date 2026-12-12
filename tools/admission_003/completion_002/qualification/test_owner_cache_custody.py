"""Actual filesystem and child-boundary controls; no physical/GPU credit."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch

import isolated_cli
import owner_adjudication
import owner_cache_custody as cache


class CacheCustodyControls(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.project = self.root / "project with spaces"
        self.project.mkdir()
        self.config = self.project / "project.godot"
        self.config.write_text('config_version=5\n[application]\nconfig/name="Cyber Sand Reference Sandbox"\n')
        self.environment = isolated_cli.fresh_environment(self.root / "profiles", "child")
        self.profile = self.root / "profiles/child"
        self.command = ["Godot_v4.7-stable_win64_console.exe", "--path", str(self.project)]

    def observe(self):
        return cache.observe(self.command,self.environment,self.profile,source="a"*40,tree="b"*40,platform="nt")

    def test_fresh_configured_windows_roots_are_empty_only_in_their_scope(self):
        value = self.observe()
        self.assertTrue(value["complete"] and value["configured_roots_empty"])
        self.assertEqual(len(value["roots"]),4)
        self.assertTrue(all(row["complete"] and row["empty"] and not row["exists"] for row in value["roots"]))
        self.assertEqual(value["global_driver_cache_coldness"],"unverified")
        self.assertFalse(value["physical_acceptance"])
        self.assertEqual(value["project"]["sha256"],hashlib.sha256(self.config.read_bytes()).hexdigest())
        self.assertTrue(any("LOCALAPPDATA" in row["path"] for row in value["roots"]))

    def test_existing_shader_cache_is_hashed_and_never_cleared(self):
        path = Path(self.environment["APPDATA"])/"Godot/app_userdata/Cyber Sand Reference Sandbox/shader_cache/EGL/program.cache"
        path.parent.mkdir(parents=True);path.write_bytes(b"actual retained cache fixture")
        value = self.observe()
        self.assertTrue(value["complete"])
        self.assertFalse(value["configured_roots_empty"])
        self.assertEqual(path.read_bytes(),b"actual retained cache fixture")
        egl = next(row for row in value["roots"] if row["kind"]=="angle_egl_blob_cache")
        self.assertEqual(egl["files"],[{"path":"program.cache","bytes":len(path.read_bytes()),
            "sha256":hashlib.sha256(path.read_bytes()).hexdigest()}])

    def test_custom_user_directory_or_override_is_unproved(self):
        for suffix in ('config/use_custom_user_dir=true\n','config/custom_user_dir_name="outside"\n',
                'config/name.windows="Other"\n'):
            with self.subTest(suffix=suffix):
                self.config.write_text('[application]\nconfig/name="Test"\n'+suffix)
                value=self.observe();self.assertFalse(value["complete"] or value["configured_roots_empty"])
        self.config.write_text('[application]\nconfig/name="Test"\n')
        (self.project/"override.cfg").write_text('[application]\nconfig/name="Other"\n')
        self.assertFalse(self.observe()["complete"])

    def test_unsafe_or_transformed_project_names_are_not_guessed(self):
        for name in ("../outside","name/with/slash","CON","LPT1","trailing."," padded ",""):
            with self.subTest(name=name):
                self.config.write_text('[application]\nconfig/name='+json.dumps(name)+'\n')
                self.assertFalse(self.observe()["complete"])

    def test_explicit_cache_override_is_not_assumed_fresh(self):
        self.command.extend(["--shader-cache-path",str(self.root/"foreign")])
        self.assertFalse(self.observe()["complete"])

    @unittest.skipIf(os.name=="nt","Does not assume local Windows symlink privilege")
    def test_symlinked_cache_root_is_not_followed(self):
        outside=self.root/"outside";outside.mkdir();(outside/"private.bin").write_bytes(b"not read")
        appdata=Path(self.environment["APPDATA"]);(appdata/"Godot").symlink_to(outside,target_is_directory=True)
        value=self.observe();self.assertFalse(value["complete"] or value["configured_roots_empty"])
        self.assertTrue(all(not row["files"] for row in value["roots"]))

    def test_file_and_directory_capacity_cannot_be_truncated_into_empty(self):
        path=self.profile/"cache";path.mkdir()
        for i in range(3):(path/str(i)).write_bytes(b"x")
        with patch.object(cache,"MAX_FILES",2):value=cache.inventory(path,self.profile)
        self.assertFalse(value["complete"]);self.assertIsNone(value["empty"])
        with patch.object(cache,"MAX_FILE_BYTES",0):value=cache.inventory(path,self.profile)
        self.assertFalse(value["complete"])
        for i in range(3):(path/("dir"+str(i))).mkdir()
        with patch.object(cache,"MAX_DIRECTORIES",2):value=cache.inventory(path,self.profile)
        self.assertFalse(value["complete"])

    def test_wall_capacity_refuses_incomplete_inventory(self):
        path=self.profile/"cache";path.mkdir();(path/"one").write_bytes(b"x")
        with patch.object(cache,"MAX_OBSERVATION_SECONDS",0):value=cache.inventory(path,self.profile)
        self.assertFalse(value["complete"]);self.assertIsNone(value["empty"])

    def test_arbitrary_child_and_version_do_not_claim_engine_cache_proof(self):
        for command in (["git","status"],["Godot.exe","--version"]):
            value=cache.observe(command,self.environment,self.profile,platform="nt")
            self.assertTrue(value["complete"]);self.assertFalse(value["applicable"])
            self.assertFalse(value["configured_roots_empty"])

    def test_actual_launcher_path_and_project_are_bound(self):
        delivery=self.root/"delivered";delivery.mkdir();(delivery/"godot").mkdir()
        (delivery/"godot/project.godot").write_bytes(self.config.read_bytes())
        launcher=delivery/"Open CyberSand Cumulative Workbench.cmd";launcher.write_text('@echo off\n')
        value=cache.observe(["cmd.exe","/d","/c",str(launcher)],self.environment,self.profile,platform="nt")
        self.assertTrue(value["complete"])
        self.assertEqual(value["launch"]["kind"],"delivered_launcher")
        self.assertEqual(value["launch"]["launcher_sha256"],hashlib.sha256(launcher.read_bytes()).hexdigest())

    def test_seal_exists_before_original_child_creation_and_never_moves_its_clock(self):
        output=self.root/"children";output.mkdir()
        observed=[]
        def original(command,**kwargs):
            seals=list(output.glob('*-cache-before.json'));self.assertEqual(len(seals),1)
            value=json.loads(seals[0].read_text());observed.append(value)
            self.assertEqual(value["boundary"],"immediately_before_original_Popen")
            self.assertTrue(value["configured_roots_empty"])
            self.assertEqual(command,self.command)
            self.assertEqual(kwargs['cwd'],self.root)
            return SimpleNamespace(pid=123)
        adapter=isolated_cli.IsolatedChildren(output,original,"a"*40,"b"*40)
        adapter(self.command,cwd=self.root)
        self.assertEqual(len(observed),1)
        result=owner_adjudication.cache_before_launches(output,"a"*40,"b"*40)
        self.assertTrue(result["ok"]);self.assertEqual(result["rows"][0]["pid"],123)

    def test_seal_write_failure_cannot_create_unowned_child(self):
        output=self.root/"children";output.mkdir();calls=[]
        adapter=isolated_cli.IsolatedChildren(output,lambda *a,**k:calls.append(a))
        with patch.object(cache,"write_seal",side_effect=OSError("full disk")):
            with self.assertRaises(OSError):adapter(self.command)
        self.assertFalse(calls)

    @unittest.skipIf(os.name=="nt","Synthetic executable uses a POSIX shebang; Windows launch remains unexecuted")
    def test_real_process_starts_after_seal_and_creates_only_later_cache_bytes(self):
        output=self.root/"real-children";output.mkdir()
        executable=self.root/"Godot-synthetic-cache-child"
        executable.write_text('#!/usr/bin/env python3\nimport os,pathlib,time\np=pathlib.Path(os.environ["XDG_DATA_HOME"])/"godot/app_userdata/Cyber Sand Reference Sandbox/shader_cache/EGL"\np.mkdir(parents=True)\n(p/"created-after-launch.cache").write_bytes(b"child output")\nprint(time.monotonic_ns())\n')
        executable.chmod(0o755)
        adapter=isolated_cli.IsolatedChildren(output,subprocess.Popen,"a"*40,"b"*40)
        process=adapter([str(executable),"--path",str(self.project)],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
        stdout,stderr=process.communicate(timeout=10)
        self.assertEqual(process.returncode,0,stderr)
        seal=json.loads(next(output.glob('*-cache-before.json')).read_text())
        self.assertTrue(seal["configured_roots_empty"])
        self.assertLess(seal["monotonic_ns"],int(stdout.strip()))
        self.assertEqual(len(list(output.rglob('created-after-launch.cache'))),1)
        self.assertEqual(owner_adjudication.cache_before_launches(output,"a"*40,"b"*40)["rows"][0]["pid"],process.pid)

    def test_portable_cold_proof_joins_actual_launcher_pid_command_and_project(self):
        output=self.root/"portable-children";output.mkdir()
        directory=self.root/"portable";(directory/"execution").mkdir(parents=True)
        pid=[100]
        def original(*args,**kwargs):
            pid[0]+=1;return SimpleNamespace(pid=pid[0])
        adapter=isolated_cli.IsolatedChildren(output,original,"a"*40,"b"*40)
        data={"complete":True,"ok":True,"expected_source":"a"*40,"cold_deadline_seconds":90,"paths":[]}
        for label,scene in [("short-workbench","res://main.tscn"),("spaced-workbench","res://main.tscn"),
                ("physics-workshop","res://rapier_synthesis.tscn")]:
            delivery=self.root/label;(delivery/"godot").mkdir(parents=True)
            (delivery/"godot/project.godot").write_bytes(self.config.read_bytes())
            launcher=delivery/"Open.cmd";launcher.write_text('@echo off\n')
            command=["cmd.exe","/d","/c",str(launcher)];process=adapter(command)
            phases=[{"phase":phase,"elapsed_msec":stamp,"uploaded_world_generation":2,
                "snapshot_world_generation":2,"workbench_installed":True,"pending_apply":False,
                "worker_failed":False,"snapshot_failed":False}
                for phase,stamp in [("first_requested_world_submission",7000),("first_requested_world_return",32500)]]
            log=directory/"execution"/(label+".log");log.write_text(''.join('WORKBENCH_LAUNCH_PROGRESS '+json.dumps(row)+'\n' for row in phases))
            data["paths"].append({"label":label,"scene":scene,"ok":True,"post_integrity":True,"timeout_seconds":90,
                "process":{"pid":process.pid,"command":command,"seconds":45.0,"ok":True,"joined":True,
                    "returncode":0,"timeout_seconds":90,"timed_out":False,"wm_close":[{"pid":1000,"message":"WM_CLOSE"}],
                    "log_sha256":hashlib.sha256(log.read_bytes()).hexdigest(),
                    "ready_report":{"first_requested_world_drawn":True,"first_requested_world_draw_generation":2,
                        "world_generation":2,"source":"a"*40,"project_path":str(delivery/"godot"),
                        "rendering_driver":"synthetic-driver","video_adapter":"synthetic actual-engine field"}}})
        receipt=directory/"portable-readback.json"
        receipt.write_text(json.dumps(data))
        original_bytes=receipt.read_bytes()
        result=owner_adjudication.portable(directory,"a"*40,cache_directory=output,tree="b"*40)
        self.assertEqual(receipt.read_bytes(),original_bytes)
        self.assertTrue(result["ok"])
        self.assertEqual(result["rows"][0]["cache_before"]["actual_video_adapter"],"synthetic actual-engine field")
        self.assertEqual(result["rows"][0]["cache_before"]["global_driver_cache_coldness"],"unverified")
        data["paths"][0]["process"]["pid"]=999;receipt.write_text(json.dumps(data))
        with self.assertRaisesRegex(ValueError,"lacks one"):
            owner_adjudication.portable(directory,"a"*40,cache_directory=output,tree="b"*40)
        data["paths"][0]["process"]["pid"]=101
        data["paths"][0]["process"]["ready_report"]["project_path"]=str(self.root/"foreign")
        receipt.write_text(json.dumps(data))
        with self.assertRaisesRegex(ValueError,"project does not join"):
            owner_adjudication.portable(directory,"a"*40,cache_directory=output,tree="b"*40)

    def test_adjudicator_refuses_changed_or_contradictory_seal(self):
        output=self.root/"children";output.mkdir()
        adapter=isolated_cli.IsolatedChildren(output,lambda *a,**k:SimpleNamespace(pid=123),"a"*40,"b"*40)
        adapter(self.command)
        owner_adjudication.cache_before_launches(output,"a"*40,"b"*40)
        seal=next(output.glob('*-cache-before.json'));seal.write_text(seal.read_text()+'\n')
        with self.assertRaisesRegex(ValueError,"receipt changed"):
            owner_adjudication.cache_before_launches(output,"a"*40,"b"*40)


if __name__ == "__main__":
    unittest.main()
