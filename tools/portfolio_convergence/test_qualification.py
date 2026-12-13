"""Executable custody, refusal and process-environment controls; no app qualification."""
from contextlib import ExitStack, redirect_stdout
from dataclasses import replace
import copy
import importlib.util
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock
from types import SimpleNamespace

spec = importlib.util.spec_from_file_location("portfolio_qualification", Path(__file__).with_name("qualify.py"))
subject = importlib.util.module_from_spec(spec)
spec.loader.exec_module(subject)


def worker(name="test_material_primitives_worker"):
    return subject.runner.Case(name, ("--script", "res://tests/" + name + ".gd"), 1200, 15)


def document():
    return {"schema": "cybersand.portfolio-focused-cases.v1", "scope": "synthetic apparatus control",
        "cases": [
            {"case": "test_window_placement", "label": "window", "extra_user_args": []},
            {"case": "test_material_primitives_worker", "label": "worker-default", "extra_user_args": []},
            {"case": "test_material_primitives_worker", "label": "worker-opt-in", "extra_user_args": list(subject.OPT_IN)},
        ]}


def prepared_receipt(frames=(5, 5, 5, 5, 4), native_present=True):
    terrain = [{"phase": phase, "serial": serial, "frames": count}
        for (phase, serial), count in zip(subject.PREPARED_TERRAIN_PHASES, frames)]
    native = [{"phase": phase, "present": native_present} for phase in subject.PREPARED_NATIVE_PHASES]
    by_terrain = {row["phase"]: row["frames"] for row in terrain}
    by_native = {row["phase"]: int(row["present"]) for row in native}
    phases = [{"id": phase, "fixed_assertions": fixed,
        "native_phase_checks": by_native.get(phase, 0), "terrain_samples": by_terrain.get(phase, 0),
        "assertions": fixed + by_native.get(phase, 0) + by_terrain.get(phase, 0)}
        for phase, fixed in subject.PREPARED_PHASES]
    return {"schema": "cybersand.prepared-admission-coverage.v1", "assertions": sum(row["assertions"] for row in phases),
        "failures": 0, "phases": phases, "native_phase_checks": native, "terrain_samples": terrain}


def prepared_text(receipt, total=None):
    return ("PREPARED_ADMISSION_COVERAGE " + json.dumps(receipt) + "\n"
        + "PREPARED_ADMISSION_DIAGNOSTICS: %d assertions; 0 failures\n" % (receipt["assertions"] if total is None else total))


class PlanAndReadback(unittest.TestCase):
    def test_prepared_coverage_retains_every_phase_with_variable_readiness_samples(self):
        self.assertEqual(sum(fixed for _, fixed in subject.PREPARED_PHASES), 163)
        self.assertEqual(len(subject.PREPARED_PHASES), 15)
        self.assertEqual(len(subject.PREPARED_NATIVE_PHASES), 11)
        self.assertEqual(len(subject.PREPARED_TERRAIN_PHASES), 5)
        for frames, expected in (((5, 5, 5, 5, 4), 198), ((6, 5, 5, 5, 5), 200),
                                 ((6, 6, 5, 5, 5), 201), ((1,) * 5, 179), ((60,) * 5, 474)):
            with self.subTest(frames=frames):
                receipt = prepared_receipt(frames)
                result = subject.completion(worker("test_prepared_admission_diagnostics"), prepared_text(receipt), "a" * 40)
                self.assertEqual(result["checks"], expected)
                self.assertEqual(result["coverage"], receipt)
        # The fixture retains its conditional diagnostics behavior, while this
        # native qualification requires every approved-native observation.
        absent = prepared_receipt((1,) * 5, False)
        with self.assertRaisesRegex(ValueError, "Required native admission diagnostics"):
            subject.prepared_completion(prepared_text(absent), "a" * 40)
        one_absent = prepared_receipt()
        one_absent["native_phase_checks"][0]["present"] = False
        one_absent["phases"][1]["native_phase_checks"] = 0
        one_absent["phases"][1]["assertions"] -= 1
        one_absent["assertions"] -= 1
        with self.assertRaisesRegex(ValueError, "Required native admission diagnostics"):
            subject.prepared_completion(prepared_text(one_absent), "a" * 40)

    def test_prepared_missing_or_fabricated_population_cannot_pass_on_total_alone(self):
        mutations = {
            "missing phase": lambda row: row["phases"].pop(),
            "duplicate phase": lambda row: row["phases"].append(copy.deepcopy(row["phases"][-1])),
            "wrong disposition": lambda row: row["phases"][2].update(id="worker-12-accepted"),
            "reordered phase": lambda row: row["phases"].reverse(),
            "reduced fixed population": lambda row: row["phases"][1].update(fixed_assertions=15, terrain_samples=6),
            "boolean counter": lambda row: row["phases"][0].update(terrain_samples=False),
            "fabricated phase total": lambda row: row["phases"][0].update(assertions=3),
            "missing native observation": lambda row: row["native_phase_checks"].pop(),
            "duplicate native observation": lambda row: row["native_phase_checks"].append(copy.deepcopy(row["native_phase_checks"][-1])),
            "wrong native phase": lambda row: row["native_phase_checks"][0].update(phase="worker-start"),
            "numeric native flag": lambda row: row["native_phase_checks"][0].update(present=1),
            "native presence mismatch": lambda row: row["native_phase_checks"][0].update(present=False),
            "missing terrain loop": lambda row: row["terrain_samples"].pop(),
            "duplicate terrain loop": lambda row: row["terrain_samples"].append(copy.deepcopy(row["terrain_samples"][-1])),
            "wrong terrain serial": lambda row: row["terrain_samples"][0].update(serial=12),
            "zero terrain samples": lambda row: row["terrain_samples"][0].update(frames=0),
            "unbounded terrain samples": lambda row: row["terrain_samples"][0].update(frames=61),
            "boolean terrain samples": lambda row: row["terrain_samples"][0].update(frames=True),
            "terrain sample mismatch": lambda row: row["terrain_samples"][0].update(frames=6),
            "forged total": lambda row: row.update(assertions=200),
            "failed assertions": lambda row: row.update(failures=1),
        }
        for label, mutate in mutations.items():
            receipt = prepared_receipt()
            mutate(receipt)
            with self.subTest(label=label), self.assertRaises(ValueError):
                subject.prepared_completion(prepared_text(receipt), "a" * 40)
        receipt = prepared_receipt()
        lines = prepared_text(receipt).splitlines()
        for text in (lines[1], lines[0] + "\n" + prepared_text(receipt),
                     prepared_text(receipt, 200), prepared_text(receipt).replace('"failures": 0', '"failures": 0, "failures": 0')):
            with self.subTest(text=text[:120]), self.assertRaises(ValueError):
                subject.prepared_completion(text, "a" * 40)

    def test_art_capture_checks_remain_required_after_incomplete_local_probe(self):
        case = worker("test_art_workflow_extension")
        receipt = {"checks": 285, "failures": [], "display": "X11", "frames": list(subject.ART_WORKFLOW_FRAMES)}
        self.assertEqual(subject.completion(case, "ART_WORKFLOW_EXTENSION_RESULT " + json.dumps(receipt), "a" * 40), receipt)
        for count in (278, 284, 286):
            with self.subTest(count=count), self.assertRaisesRegex(ValueError, "Incomplete original assertion"):
                subject.completion(case, "ART_WORKFLOW_EXTENSION_RESULT " + json.dumps({**receipt, "checks": count}), "a" * 40)
        for frames in (None, [], receipt["frames"][:-1], receipt["frames"] + [receipt["frames"][-1]],
                       list(reversed(receipt["frames"])), ["unrelated.png", *receipt["frames"][1:]]):
            with self.subTest(frames=frames), self.assertRaisesRegex(ValueError, "Art graphical capture population"):
                subject.completion(case, "ART_WORKFLOW_EXTENSION_RESULT " + json.dumps({**receipt, "frames": frames}), "a" * 40)
        for display in (None, "", "headless"):
            with self.subTest(display=display), self.assertRaisesRegex(ValueError, "Art graphical population absent"):
                subject.completion(case, "ART_WORKFLOW_EXTENSION_RESULT " + json.dumps({**receipt, "display": display}), "a" * 40)

    def test_complete_original_palette_population_is_required(self):
        case = worker("test_palette_shader_compile_bounds")
        record = {"assertions": 31, "failures": 0}
        self.assertEqual(subject.completion(case, "PALETTE_COMPILE_BOUNDS_RESULT " + json.dumps(record), "a" * 40), record)
        for count in (1, 30, 32):
            with self.subTest(count=count), self.assertRaisesRegex(ValueError, "Incomplete original assertion"):
                subject.completion(case, "PALETTE_COMPILE_BOUNDS_RESULT " + json.dumps({**record, "assertions": count}), "a" * 40)

    def test_manifest_preserves_flags_watchdogs_default_and_opt_in(self):
        discovered = [worker(), worker("test_window_placement")]
        plan = subject.select_plan(discovered, document())
        self.assertEqual([case.timeout for _, case in plan], [1200] * 3)
        self.assertEqual(plan[1][1].flags, worker().flags)
        self.assertEqual(plan[2][1].flags, (*worker().flags, "--", *subject.OPT_IN))
        self.assertEqual(len({row["label"] for row, _ in plan}), 3)
        bad = document()
        bad["cases"].pop()
        with self.assertRaisesRegex(ValueError, "Both original-default"):
            subject.select_plan(discovered, bad)
        for change in ("missing", "duplicate-label", "script", "arguments", "disable-display"):
            bad = document()
            actual = discovered
            if change == "missing": actual = [worker()]
            elif change == "duplicate-label": bad["cases"][1]["label"] = "window"
            elif change == "script": actual = [worker(), replace(discovered[1], flags=("--quit",))]
            elif change == "arguments": bad["cases"][2]["extra_user_args"] = ["--quit"]
            elif change == "disable-display": bad["cases"][0]["graphical"] = False
            with self.subTest(change=change), self.assertRaises(ValueError):
                subject.select_plan(actual, bad)
        pixel = subject.runner.Case("test_material_primitive_render",
            ("--script", "res://tests/test_material_primitive_render.gd"), 1200, 15, True)
        displayed = document()
        displayed["cases"].append({"case": pixel.name, "label": "material-pixels", "extra_user_args": []})
        with mock.patch.object(subject.sys, "platform", "win32"):
            selected = subject.select_plan([*discovered, pixel], displayed)[-1][1]
            command = subject.runner.case_command("godot", selected, "win32")
        self.assertEqual(selected.timeout, pixel.timeout)
        self.assertNotIn("--headless", command)
        self.assertEqual(command[command.index("--rendering-driver") + 1], "opengl3_angle")

    def test_matching_default_and_enabled_receipts_are_distinct(self):
        for enabled in (False, True):
            case = replace(worker(), flags=(*worker().flags, "--", *subject.OPT_IN)) if enabled else worker()
            record = {"checks": 74, "failures": [], "startup_wet": enabled, "startup_mask": 15 if enabled else 0,
                      "startup_profiles": enabled, "workers": 2}
            text = "MATERIAL_PRIMITIVES_WORKER_RESULT " + json.dumps(record) + "\n"
            self.assertEqual(subject.completion(case, text, "a" * 40), record)
            for key, value in (("startup_wet", not enabled), ("startup_mask", 0 if enabled else 15),
                               ("startup_profiles", not enabled), ("workers", True), ("failures", ["refused"]),
                               ("checks", True)):
                bad = {**record, key: value}
                with self.subTest(key=key), self.assertRaises(ValueError):
                    subject.completion(case, "MATERIAL_PRIMITIVES_WORKER_RESULT " + json.dumps(bad), "a" * 40)
            with self.assertRaises(ValueError):
                subject.completion(case, text + text, "a" * 40)
            with self.assertRaises(ValueError):
                subject.completion(case, text.replace('"checks": 74', '"checks": 74, "checks": 74'), "a" * 40)


class RepositoryControls(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.outer = Path(self.temporary.name)
        self.root = self.outer / "repository"
        self.root.mkdir()
        self.git("init", "--quiet")
        self.git("config", "user.name", "Synthetic custody control")
        self.git("config", "user.email", "control@example.invalid")
        files = {
            "godot/project.godot": "config_version=5\n",
            "godot/tests/test_window_placement.gd": "# synthetic source\n",
            "godot/tests/test_material_primitives_worker.gd": "# synthetic source\n",
            "godot/tests/retained.gd.uid": "uid://retained\n",
            "godot/addons/cybersand_native/bin/native.so": "retained pointer\n",
            "godot/addons/godot-rapier2d/bin/rapier.so": "retained pointer\n",
            "third_party/godot-runtime.lock.json": json.dumps({"godot_version": "4.7.stable.official.5b4e0cb0f"}),
            "tools/cases.json": json.dumps(document()),
        }
        for name, contents in files.items():
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(contents)
        self.git("add", ".")
        self.git("commit", "--quiet", "-m", "Synthetic exact source")
        self.source = self.git("rev-parse", "HEAD")

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.root), *args], text=True).strip()

    def test_wrong_source_dirty_bytes_and_new_source_refuse(self):
        before = subject.source_custody(self.root, self.source)
        self.assertEqual(before["source"], self.source)
        with self.assertRaisesRegex(ValueError, "Unexpected source"):
            subject.source_custody(self.root, "a" * 40)
        path = self.root / "godot/project.godot"
        original = path.read_bytes()
        path.write_bytes(original + b"changed\n")
        with self.assertRaisesRegex(ValueError, "Uncommitted tracked"):
            subject.source_custody(self.root, self.source)
        path.write_bytes(original)
        (self.root / "godot/new_authoritative.gd").write_text("new source")
        with self.assertRaisesRegex(ValueError, "Untracked source"):
            subject.source_custody(self.root, self.source)

    def test_stage_uses_committed_source_and_tracks_sidecars_and_libraries(self):
        library = self.outer / "candidate.so"
        library.write_bytes(b"synthetic library bytes")
        build = {"runtime_path": "addons/cybersand_native/bin/native.so", "library": str(library),
                 "runtime_sha256": subject.runner.sha256(library), "runtime_size": library.stat().st_size}
        staged = self.outer / "stage"
        staged.mkdir()
        project = subject.stage_project(self.root, self.source, staged, (build,))
        initial = subject.project_inventory(project)
        (project / "tests/generated.gd.uid").write_text("new generated sidecar")
        self.assertEqual(subject.project_inventory(project, initial), initial)
        (project / "tests/retained.gd.uid").write_text("changed tracked sidecar")
        (project / build["runtime_path"]).write_bytes(b"changed candidate")
        changed = subject.changed(initial, subject.project_inventory(project, initial))
        self.assertEqual(changed, [build["runtime_path"], "tests/retained.gd.uid"])
        self.assertEqual((self.root / build["runtime_path"]).exists(), False)
        self.assertEqual((self.root / "godot/tests/retained.gd.uid").read_text(), "uid://retained\n")

    def test_prior_failure_remains_failed_after_healthy_later_arm_and_profiles_are_isolated(self):
        # Real Python child processes exercise orchestration/profile/exit custody.
        # Production manifest verifiers are deliberately stubbed here; this
        # control never represents Godot or native application qualification.
        fake = self.outer / "synthetic_engine.py"
        capture = self.outer / "profiles.jsonl"
        fake.write_text('''import json, os, pathlib, sys
name=sys.argv[1]
keys=("APPDATA","LOCALAPPDATA","XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME")
with open(os.environ["PROFILE_CAPTURE"],"a") as stream:
    stream.write(json.dumps({"case":name,**{key:os.environ[key] for key in keys}})+"\\n")
for key in keys:
    path=pathlib.Path(os.environ[key]); path.mkdir(parents=True,exist_ok=True); (path/"child-wrote").write_text(name)
if name=="version": print("4.7.stable.official.5b4e0cb0f")
elif name=="test_window_placement": print('WINDOW_PLACEMENT_RESULT {"assertions":32,"failures":0}')
elif name=="test_material_primitives_worker":
    enabled="--sand-wetting" in sys.argv
    if not enabled:
        print("ERROR: deliberate earlier application failure");sys.exit(1)
    print("MATERIAL_PRIMITIVES_WORKER_RESULT "+json.dumps({"checks":74,"failures":[],"startup_wet":True,"startup_mask":15,"startup_profiles":True,"workers":2}))
''')
        native_file, rapier_file = self.outer / "native.so", self.outer / "rapier.so"
        native_file.write_bytes(b"synthetic native")
        rapier_file.write_bytes(b"synthetic backend")
        def build(path, relative):
            return {"library": str(path), "runtime_path": relative, "runtime_sha256": subject.runner.sha256(path),
                    "runtime_size": path.stat().st_size, "variant": "production-repair"}
        native = build(native_file, "addons/cybersand_native/bin/native.so")
        rapier = build(rapier_file, "addons/godot-rapier2d/bin/rapier.so")
        manifests = [self.outer / name for name in ("native.json", "custody.json", "rapier.json")]
        for path in manifests: path.write_text("{}")
        args = SimpleNamespace(output=self.outer / "output", expected_source=self.source,
            expected_build_source=self.source, godot=Path(sys.executable), native_build=manifests[0],
            native_custody=manifests[1], rapier_build=manifests[2], parent_budget=None)
        inherited = {key: str(self.outer / "owner" / key) for key in subject.runner.PROFILE_DIRECTORIES}
        environment = {**os.environ, **inherited, "PROFILE_CAPTURE": str(capture)}
        environment.pop("GITHUB_ACTIONS", None)
        def command(godot, case, platform=sys.platform):
            return [godot, str(fake), case.name, "--path", str(self.root / "godot"), *case.flags]
        with ExitStack() as stack:
            stack.enter_context(mock.patch.dict(os.environ, environment, clear=True))
            stack.enter_context(mock.patch.object(subject, "ROOT", self.root))
            stack.enter_context(mock.patch.object(subject, "MANIFEST", self.root / "tools/cases.json"))
            stack.enter_context(mock.patch.object(subject.runner, "ROOT", self.root))
            stack.enter_context(mock.patch.object(subject.runner, "discover_cases", return_value=[worker(), worker("test_window_placement")]))
            stack.enter_context(mock.patch.object(subject.runner, "case_command", side_effect=command))
            stack.enter_context(mock.patch.object(subject.native_runtime, "verify", return_value=native))
            stack.enter_context(mock.patch.object(subject.custody, "verify", return_value={"build_source": self.source}))
            stack.enter_context(mock.patch.object(subject.admission, "verify_build", return_value=rapier))
            stack.enter_context(redirect_stdout(io.StringIO()))
            self.assertEqual(subject.execute(args), 1)
        report = json.loads((args.output / "portfolio-qualification.json").read_text())
        self.assertTrue(report["complete"])
        self.assertEqual(report["status"], "failed")
        self.assertEqual(report["incomplete_cases"], [])
        statuses = {row["label"]: row["status"] for row in report["results"]}
        self.assertEqual(statuses["worker-default"], "failed")
        self.assertEqual(statuses["worker-opt-in"], "passed")
        self.assertFalse(report["final_join_qualified"])
        self.assertEqual(report["source_drift"], [])
        self.assertEqual(report["runtime_drift"], [])
        rows = [json.loads(line) for line in capture.read_text().splitlines()]
        self.assertEqual(len(rows), 5)
        for key in subject.runner.PROFILE_DIRECTORIES:
            self.assertEqual(len({row[key] for row in rows}), 5)
            self.assertTrue(all(row[key] != inherited[key] for row in rows))
        self.assertFalse((self.outer / "owner").exists())
        self.assertTrue(all(not Path(row["XDG_DATA_HOME"]).exists() for row in rows))


if __name__ == "__main__":
    unittest.main()
