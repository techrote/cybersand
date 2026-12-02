"""Boundary checks for independent package evidence, without simulating Windows."""
import copy
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest import mock

import common as c
import extracted as observer


class ExtractionBoundaries(unittest.TestCase):
    def setUp(self):
        self.manifest = {"source_commit": "1" * 40, "files_sha256": {
            observer.GUI: "2" * 64, "source/" + c.NATIVE["windows"]: "3" * 64}}
        self.ready = {"schema": "wb-ergonomics-owner-ready-v1", "ready": True, "scene": "ordinary",
                      "source_commit": "1" * 40, "engine": "4.7-stable (official)",
                      "engine_sha256": "2" * 64, "native_sha256": "3" * 64, "platform": "Windows",
                      "display": "Windows", "native_owner_healthy": True, "netgraph_available": True,
                      "extent": [512, 512], "actors": 8, "world_generation": 1}

    def log(self, value=None):
        return "WB_ERGONOMICS_READY " + json.dumps(value or self.ready) + "\n"

    def test_complete_readiness_only(self):
        self.assertIsNone(observer.readiness(self.log().rstrip("\n"), self.manifest, "ordinary"))
        self.assertEqual(observer.readiness(self.log(), self.manifest, "ordinary"), self.ready)
        with self.assertRaises(ValueError):
            observer.readiness(self.log() * 2, self.manifest, "ordinary")

    def test_wrong_source_runtime_scene_or_graphical_owner_rejected(self):
        for field, value in (("source_commit", "4" * 40), ("engine_sha256", "4" * 64),
                             ("native_sha256", "4" * 64), ("engine", c.VERSION), ("scene", "workshop"),
                             ("native_owner_healthy", False), ("display", "headless"), ("platform", "Linux"),
                             ("netgraph_available", False), ("actors", True), ("world_generation", -1)):
            with self.subTest(field=field):
                data = copy.deepcopy(self.ready)
                data[field] = value
                with self.assertRaises(ValueError):
                    observer.readiness(self.log(data), self.manifest, "ordinary")

    def test_workload_admission_is_not_relabelled(self):
        data = dict(self.ready, scene="water512", extent=[1024, 1024])
        with self.assertRaises(ValueError):
            observer.readiness(self.log(data), self.manifest, "water512")
        data = dict(self.ready, scene="workshop", actors=0)
        with self.assertRaises(ValueError):
            observer.readiness(self.log(data), self.manifest, "workshop")

    def test_workspace_launcher_requires_its_actual_mode(self):
        for scene, preset, mode, blueprint in (("diagnostics", "Diagnostics", "laboratory", False),
                                                ("blueprint", "Architecture", "off", True)):
            data = dict(self.ready, scene=scene, workspace_preset=preset, netgraph_mode=mode,
                        blueprint_enabled=blueprint)
            self.assertEqual(observer.readiness(self.log(data), self.manifest, scene), data)
            for key, wrong in (("workspace_preset", "Classic"), ("netgraph_mode", "micro"),
                               ("blueprint_enabled", not blueprint)):
                changed = dict(data, **{key: wrong})
                with self.subTest(scene=scene, key=key), self.assertRaises(ValueError):
                    observer.readiness(self.log(changed), self.manifest, scene)

    def test_shipped_cmd_quoting_and_persistent_normal_route(self):
        cmd = observer.command_line(r"C:\Windows\System32\cmd.exe", r"D:\Fresh Owner Evaluator",
                                    "Open Workbench.cmd", "ordinary")
        self.assertIn(' /d /s /c ""D:\\Fresh Owner Evaluator\\Open Workbench.cmd" --hosted-smoke ', cmd)
        self.assertNotIn("--quit-after", cmd)
        persistent = observer.command_line(r"C:\Windows\System32\cmd.exe", r"D:\Fresh Owner Evaluator",
                                           "Open Persistent Areas.cmd", "persistent")
        self.assertNotIn("--hosted-smoke", persistent)
        self.assertNotIn("--quit-after", persistent)
        for name in ("C:\\Bad%PATH%", "C:\\Bad&escape", 'C:\\Bad"quote'):
            with self.subTest(path=name), self.assertRaises(ValueError):
                observer.command_line(r"C:\Windows\System32\cmd.exe", name, "Open Workbench.cmd", "ordinary")

    def test_shipped_cmd_bootstraps_without_developer_tools(self):
        poison = {"PATH": r"D:\Developer Git;D:\Developer Python", "CYBERSAND_LAB_CXX": r"D:\Foreign\g++.exe",
                  "CYBERSAND_PORTABLE_TEST": "inherited", "CYBERSAND_MATERIALS_LAB_TEST": "inherited",
                  "CPATH": r"D:\Foreign\headers", "GIT_EXEC_PATH": r"D:\Foreign\git",
                  "PYTHONHOME": r"D:\Foreign\Python", "SystemRoot": r"C:\Windows"}
        with tempfile.TemporaryDirectory() as directory, mock.patch.dict(os.environ, poison):
            environment = observer.command_environment(Path(directory) / "package", Path(directory) / "profile",
                                                       {"source_commit": "1" * 40})
        self.assertEqual(environment["PATH"], r"C:\Windows\System32;C:\Windows")
        self.assertFalse(any(key.startswith(observer.TOOL_SELECTORS) for key in environment))
        for key in ("CPATH", "GIT_EXEC_PATH", "PYTHONHOME"):
            self.assertNotIn(key, environment)


    def test_fresh_source_bootstrap_is_allowed_but_imports_and_user_state_are_not(self):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            manifest = {"files_sha256": {}}
            for name in observer.evaluator.engine_package.BOOTSTRAP:
                path = folder / "source" / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text("committed bootstrap\n", encoding="utf-8")
                manifest["files_sha256"]["source/" + name] = c.digest(path)
            observer.fresh_runtime_state(folder, manifest)
            imported = folder / "source/godot/.godot/imported"
            imported.mkdir()
            with self.assertRaisesRegex(ValueError, "only the three"):
                observer.fresh_runtime_state(folder, manifest)
            imported.rmdir()
            user = folder / "userdata"
            user.mkdir()
            with self.assertRaisesRegex(ValueError, "prior user state"):
                observer.fresh_runtime_state(folder, manifest)
            user.rmdir()
            bootstrap = folder / "source/godot/.godot/extension_list.cfg"
            bootstrap.write_text("changed runtime input\n", encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "authenticated source"):
                observer.fresh_runtime_state(folder, manifest)
            bootstrap.unlink()
            with self.assertRaisesRegex(ValueError, "only the three"):
                observer.fresh_runtime_state(folder, manifest)


if __name__ == "__main__":
    unittest.main()
