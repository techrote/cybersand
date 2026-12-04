"""Refusal controls for launcher qualification; not Windows execution evidence."""
import json
from pathlib import Path
from types import SimpleNamespace
import tempfile
import unittest
from unittest.mock import patch

import review_owner_launch as owner


class OwnerLaunchControls(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.extracted = self.root / "extracted project"
        self.extracted.mkdir()
        self.evidence = self.root / "evidence"
        self.source = "1" * 40
        self.runtime = {}
        for name, relative in (("native", "godot/native.dll"), ("rapier", "godot/rapier.dll")):
            path = self.extracted / relative
            path.parent.mkdir(exist_ok=True)
            path.write_bytes(name.encode())
            self.runtime[name] = {"path": relative, "sha256": owner.sha(path), "bytes": path.stat().st_size}
        for filename in (owner.GUI, owner.CONSOLE):
            (self.extracted / filename).write_bytes(filename.encode())
        self.engine = {"runtime_sha256": owner.sha(self.extracted / owner.GUI),
                       "console_sha256": owner.sha(self.extracted / owner.CONSOLE)}
        (self.extracted / "salva-workbench-package.json").write_text(json.dumps(
            {"source": self.source, "runtime": self.runtime, "engine": self.engine}))

    def invoke(self, result=None, action=None):
        observations = []
        cleaned = []
        def run(*args, **kwargs):
            observations.append((args, kwargs))
            if action is not None:
                action()
            return result if result is not None else {
                "ok": True, "joined": True, "returncode": 0, "wm_close": [{"message": "WM_CLOSE"}]}
        with patch.object(owner, "os", SimpleNamespace(name="nt", environ={})), \
                patch.object(owner.window_close, "run", side_effect=run):
            rows = owner.review(self.extracted, self.evidence, self.source, self.runtime,
                                cleanup=lambda: cleaned.append(True))
        return rows, observations, cleaned

    def test_four_qualified_runtime_frontiers(self):
        observed = owner.runtime_frontier(self.extracted, self.runtime, self.engine)
        self.assertEqual(set(observed), {"native", "rapier", "gui", "console"})
        self.assertEqual(observed["native"]["sha256"], self.runtime["native"]["sha256"])

    def test_each_changed_runtime_refuses(self):
        for relative in (self.runtime["native"]["path"], self.runtime["rapier"]["path"], owner.GUI, owner.CONSOLE):
            with self.subTest(relative=relative):
                path = self.extracted / relative
                original = path.read_bytes()
                path.write_bytes(original+b"changed")
                with self.assertRaises(ValueError):
                    owner.runtime_frontier(self.extracted, self.runtime, self.engine)
                path.write_bytes(original)

    def test_both_owner_launch_branches_and_cleanup(self):
        rows, observations, cleaned = self.invoke()
        self.assertEqual(len(cleaned), 2)
        self.assertEqual([row["launcher_arguments"] for row in rows], [[], []])
        self.assertEqual([row["salva_selected"] for row in rows], [False, True])
        self.assertEqual([call[1]["launcher"] for call in observations], [case[1] for case in owner.CASES])
        for args, kwargs in observations:
            self.assertEqual(args[3], "res://main.tscn")
            self.assertNotEqual(args[0], args[1])
            self.assertEqual(kwargs["environment"]["CYBERSAND_LAUNCH_QUIT_AFTER_READY"], "0")
            self.assertEqual(kwargs["required_ready"]["source"], self.source)
        self.assertTrue(observations[1][1]["required_ready"]["salva_same_workbench_space"])
        self.assertTrue(observations[1][1]["required_ready"]["salva_mutation_ready"])

    def test_rejected_window_or_readiness_is_not_pass(self):
        with self.assertRaises(ValueError):
            self.invoke({"ok": False, "joined": True, "returncode": 0})

    def test_forced_cleanup_is_not_natural_completion(self):
        with self.assertRaises(ValueError):
            self.invoke({"ok": True, "joined": True, "returncode": 0, "forced_cleanup": True})

    def test_runtime_change_after_window_execution_refuses(self):
        with self.assertRaises(ValueError):
            self.invoke(action=lambda: (self.extracted / self.runtime["native"]["path"]).write_bytes(b"changed"))


if __name__ == "__main__":
    unittest.main()
