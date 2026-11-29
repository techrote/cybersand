"""Boundary checks for independent package evidence, without simulating Windows."""
import copy
import json
import unittest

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


if __name__ == "__main__":
    unittest.main()
