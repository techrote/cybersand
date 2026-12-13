import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import qualify_conservative_palette as proof
from test_conservative_palette import raw as render_raw, SHADER


def encode(value):
    return json.dumps(value, sort_keys=True).encode()


class Archive:
    def __init__(self, files):
        self.files = files

    def unique(self, name):
        matches = [path for path in self.files if path == name or path.endswith("/" + name)]
        if len(matches) != 1:
            raise ValueError("missing or duplicate original archive member")
        return matches[0]

    def read(self, name):
        return self.files[name]


class ConservativeArchiveReplay(unittest.TestCase):
    def setUp(self):
        self.source, self.tree, self.native, self.manifest = "a" * 40, "b" * 40, "c" * 64, "d" * 64
        self.prefix = "baseline010-conservative-palette/"
        self.source_files = {"godot/shaders/material_palette.gdshader": b"qualified shader\n",
                             "godot/tests/" + proof.CONTROL + ".gd": b"qualified resource fixture\n",
                             "godot/tests/" + proof.RENDER + ".gd": b"qualified render fixture\n"}
        self.hashes = {name: hashlib.sha256(data).hexdigest() for name, data in self.source_files.items()}
        shader = self.hashes["godot/shaders/material_palette.gdshader"]
        self.join = {"application_source": self.source, "application_tree": self.tree, "native_sha256": self.native,
                     "runtime_manifest_sha256": self.manifest, "compiled_inputs_equal": True,
                     "definition_inputs_equal": True, "source_files_sha256": self.hashes}
        self.report = {"schema": "cybersand-development-baseline010-conservative-palette-v1", "status": "PASS",
            "errors": [], "source_commit": self.source, "source_tree": self.tree, "platform": "windows",
            "native_sha256": self.native, "runtime_manifest_sha256": self.manifest, "immutable_inputs_unchanged": True,
            "fresh_independent_user_data": True, "fresh_project_cache": True, "paint_user_data_or_cache_reused": False,
            "original_palette_populations_unchanged": True, "timing_acceptance": False,
            "rendering_profile": proof.profile.contract(proof.profile.EVALUATOR_POLICY), "shader_sha256": shader,
            "engine_sha256": ["e" * 64], "staged_project": "D:/a/build/baseline010-conservative-source", "cases": []}
        context = {"source_revision": self.source, "fixture": "res://tests/" + proof.RENDER + ".gd",
                   "fixture_sha256": self.hashes["godot/tests/" + proof.RENDER + ".gd"],
                   "engine_sha256": "e" * 64, "cache_state": "fresh-isolated-profile"}
        resource = {"checks": 338, "failures": [], "policy": proof.profile.EVALUATOR_POLICY,
                    "exact_domains": [31, 30, 7], "selected_programs": [30, 7], "source_sha256": shader}
        logs = ("Godot import complete\n", proof.CONTROL_MARKER + json.dumps(resource),
                "PALETTE_QUALIFICATION_CONTEXT " + json.dumps(context) + "\n" + render_raw().replace(SHADER, shader))
        self.files = {}
        for name, ceiling, raw in zip(("project-import", proof.CONTROL, proof.RENDER), (600, 120, 1200), logs):
            command = ["Godot.exe", "--path", self.report["staged_project"] + "/godot"]
            command += ["--rendering-driver", "opengl3_angle"] if name == proof.RENDER else ["--headless"]
            command += ["--editor", "--import", "--quit"] if name == "project-import" else ["--script", "res://tests/" + name + ".gd"]
            process = {"status": "passed", "returncode": 0, "natural_completion": True, "skip_messages": [],
                "timeout_seconds": ceiling, "log": name + ".log", "log_sha256": hashlib.sha256(raw.encode()).hexdigest(),
                "command": command, "application_profile": {key: "D:/a/build/" + self.prefix + "userdata/" + name + "/" + key.lower()
                    for key in ("APPDATA", "LOCALAPPDATA", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME")}}
            row = {"name": name, "deadline_seconds": ceiling, "status": "PASS", "process": process}
            if name == proof.CONTROL:
                row["receipt"] = resource
            elif name == proof.RENDER:
                row.update(context=context, numerical=proof.validate_render(raw, "windows", shader))
            self.report["cases"].append(row)
            self.files[self.prefix + name + "/" + name + ".log"] = raw.encode()

    def validate(self, report=None, files=None, join=None, *, flat=False):
        actual = dict(self.files if files is None else files)
        actual[self.prefix + "CONSERVATIVE-PALETTE.json"] = encode(self.report if report is None else report)
        actual[self.prefix + "APPLICATION-RUNTIME-JOIN.json"] = encode(self.join if join is None else join)
        if flat:
            actual = {key.removeprefix(self.prefix): value for key, value in actual.items()}
        with tempfile.TemporaryDirectory() as folder, patch.object(proof.subprocess, "check_output",
                side_effect=lambda command, **kwargs: self.source_files[command[-1].split(":", 1)[1]]):
            return proof.validate_archive(Archive(actual), source_root=Path(folder), source=self.source, tree=self.tree,
                platform="windows", native_sha=self.native, manifest_sha=self.manifest, output=Path(folder) / "replay")

    def test_replays_raw_source_controls_and_all18_rows(self):
        result = self.validate()
        self.assertTrue(result["raw_logs_replayed"])
        self.assertEqual((result["source_checks"], result["rendered_rows"], result["adverse_rows"]), (338, 18, 18))
        self.assertEqual(len(result["retained_files_sha256"]), 5)
        self.assertTrue(self.validate(flat=True)["raw_logs_replayed"])

    def test_cold_process_source_and_unchanged_deadlines_cannot_be_relabelled(self):
        for key, value in (("source_commit", "f" * 40), ("native_sha256", "f" * 64),
                           ("fresh_project_cache", False), ("paint_user_data_or_cache_reused", True),
                           ("timing_acceptance", True), ("staged_project", "D:/a/build/baseline010-paint-trace-source")):
            changed = copy.deepcopy(self.report)
            changed[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.validate(changed)
        for mutation in ("exit", "deadline", "warmcache", "fixture"):
            changed = copy.deepcopy(self.report)
            row = changed["cases"][2]
            if mutation == "exit":
                row["process"]["natural_completion"] = 1
            elif mutation == "deadline":
                row["deadline_seconds"] = row["process"]["timeout_seconds"] = 2400
            elif mutation == "warmcache":
                row["process"]["application_profile"] = changed["cases"][1]["process"]["application_profile"]
            else:
                row["process"]["command"][-1] = "res://tests/test_other.gd"
            with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                self.validate(changed)

    def test_coherent_raw_log_changes_and_wrong_git_fixture_are_rejected(self):
        name = self.prefix + proof.RENDER + "/" + proof.RENDER + ".log"
        for mutation in ("pixels", "errors", "duplicate"):
            changed, files = copy.deepcopy(self.report), dict(self.files)
            text = files[name].decode()
            if mutation == "pixels":
                text = text.replace('"max_alpha": 0', '"max_alpha": 0.0001', 1)
            elif mutation == "errors":
                text += "\nSCRIPT ERROR: actual source failure\n"
            else:
                text += "\n" + next(line for line in text.splitlines() if line.startswith(proof.RENDER_MARKER))
            files[name] = text.encode()
            changed["cases"][2]["process"]["log_sha256"] = hashlib.sha256(files[name]).hexdigest()
            with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                self.validate(changed, files)
        join = copy.deepcopy(self.join)
        join["source_files_sha256"]["godot/tests/" + proof.RENDER + ".gd"] = "f" * 64
        with self.assertRaises(ValueError):
            self.validate(join=join)


if __name__ == "__main__":
    unittest.main()
