#!/usr/bin/env python3
"""Qualify live one-way metadata/hook coherence and shared-child isolation."""
import argparse
from datetime import datetime, timezone
import hashlib
import importlib.util
import itertools
import json
import math
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OPERATIONS = ("solid", "authored", "late_enable", "late_disable", "toggle", "reenable_shape", "repeat_enable")


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def require(value, message):
    if not value:
        raise ValueError(message)


def near(a, b, tolerance=.001):
    return len(a) == len(b) and all(type(x) in (int, float, bool) and math.isfinite(x)
                                  and math.isclose(x, y, abs_tol=tolerance, rel_tol=0)
                                  for x, y in zip(a, b))


def key(row):
    return row["cycle"], row["dual"], row["operation"], row["direction"], row["delay"]


def inspect(raw):
    require(raw["schema"] == "rapier-one-way-mutation/v1" and not raw["failures"], "Fixture execution failed")
    expected = set(itertools.product(range(2), (False, True), OPERATIONS, (-1.0, 1.0), (0, 5)))
    rows = raw["rows"]
    require(len(rows) == len(expected) == raw["world_lifetimes"] == 112, "World census differs")
    require({key(row) for row in rows} == expected, "Specimen census differs")
    require(raw["semantic_steps"] == sum(row["steps"] for row in rows) == 4872, "Completed-step census differs")
    indexed = {key(row):row for row in rows}
    failures = []
    for row in rows:
        direction, delay = row["direction"], row["delay"]
        require(row["steps"] == 41 + delay and row["retired_resources"] == 0 and row["retired_space"], "Incomplete lifetime")
        require(row["target_index"] == (1 if row["dual"] else 0)
                and row["target_x"] == (100 if row["dual"] else 0), "Authored child identity differs")
        for name, x in (("mover", row["target_x"]), ("free", 100000), ("solid", 0)):
            if name == "solid" and not row["dual"]:
                require(all(row[phase][name] == [] for phase in ("authored", "before", "after")), "Unexpected solid sibling")
                continue
            require(near(row["authored"][name], [x, -30 * direction, 0, 0, 120 * direction, 0, False]), "Authored starting state differs")
            require(near(row["before"][name], [x, (-30 + 2 * delay) * direction, 0, 0, 120 * direction, 0, False]), "Approach setup differs")
        require(row["before"] == row["after"], "Metadata mutation moved a body or advanced a step")
        require(len(row["approach"]) == delay and len(row["trajectory"]) == 40, "Trace length differs")
        passed = True
        for i, frame in enumerate(row["approach"]):
            for name, x in (("mover", row["target_x"]), ("free", 100000), ("solid", 0)):
                if name != "solid" or row["dual"]:
                    require(near(frame[name], [x, (-30 + 2 * (i + 1)) * direction, 0, 0, 120 * direction, 0, False]), "Pre-mutation approach differs")
        for i, frame in enumerate(row["trajectory"]):
            require(frame["step"] == i + 1 and all(math.isfinite(v) for name in ("mover", "free", "solid") for v in frame[name]), "Nonfinite or omitted completed state")
            expected_y = (-30 + 2 * (delay + i + 1)) * direction
            passed &= near(frame["free"], [100000, expected_y, 0, 0, 120 * direction, 0, False])
            passed &= math.isfinite(frame["energy"]) and -.001 <= frame["energy"] <= 7200.01
            if row["dual"]:
                # These ordinary low-speed controls do not enable CCD. The
                # first overlap may span one discrete translation: speed * dt
                # is2px against the combined7px radius/half-height extent.
                passed &= frame["solid"][1] * direction <= -(7 - 120 / 60) + .001 and abs(frame["solid"][0]) < .001
            if row["operation"] not in ("solid", "late_disable") and direction < 0:
                passed &= near(frame["mover"], [row["target_x"], expected_y, 0, 0, -120, 0, False])
                # A filtered, nonblocking geometric overlap may still have a
                # reported contact. Its physical impulse must remain zero.
                passed &= near(frame["contact"]["normal_impulse"], [0, 0]) and abs(frame["contact"]["friction_magnitude"]) < .001
            else:
                passed &= frame["mover"][1] * direction <= -(7 - 120 / 60) + .001
        final = row["trajectory"][-1]
        if row["operation"] in ("solid", "late_disable") or direction > 0:
            passed &= abs(final["mover"][4]) < .001 and abs(final["mover"][1] + 7 * direction) < .05
        if row["dual"]:
            passed &= abs(final["solid"][4]) < .001 and abs(final["solid"][1] + 7 * direction) < .05
        canonical = {"late_enable":"authored", "late_disable":"solid", "toggle":"authored",
                     "reenable_shape":"authored", "repeat_enable":"authored"}.get(row["operation"])
        if canonical:
            reference = indexed[(row["cycle"], row["dual"], canonical, direction, delay)]
            passed &= row["trajectory"] == reference["trajectory"]
        if not passed:
            failures.append(list(key(row)))
    return {"world_lifetimes":112, "semantic_steps":4872, "passed":112 - len(failures), "failed":failures}


def historical_admission(module, manifest, source, godot, temporary):
    """Use the unchanged strict verifier in a sparse view of the historical source.

    Its normal candidate-equality rule still applies: this private checkout's HEAD
    and all materialized build inputs are the exact historical commit. No branch
    or working file in the user's checkout is changed.
    """
    view = temporary / "historical-source"
    subprocess.run(["git", "clone", "--shared", "--no-checkout", "--quiet", str(ROOT), str(view)], check=True)
    subprocess.run(["git", "-C", str(view), "update-ref", "HEAD", source], check=True)
    subprocess.run(["git", "-C", str(view), "read-tree", source], check=True)
    paths = module.source_inputs(ROOT, source, True)
    subprocess.run(["git", "-C", str(view), "checkout-index", "--", *paths], check=True)
    return module.verify_build(view, manifest, source, godot)


def execute_owned(owner_module, command, cwd, log_path, receipt_path, timeout):
    """Require natural retirement of the exact owned tree, including GUI children."""
    record = {"schema":"rapier-owned-runtime-process/v1", "command":command,
              "cwd":str(cwd), "timeout_seconds":timeout, "status":"running",
              "ownership":"Windows suspended-child Job; Linux scoped subreaper"}
    receipt_path.write_text(json.dumps(record, indent=2) + "\n")
    try:
        with log_path.open("wb") as stream:
            with owner_module.OwnedProcess(command, cwd=cwd, stdout=stream, stderr=subprocess.STDOUT) as owner:
                record["pid"] = owner.process.pid
                record["timed_out"] = False
                try:
                    record["returncode"] = owner.process.wait(timeout=timeout)
                except subprocess.TimeoutExpired:
                    record["timed_out"] = True
                finally:
                    record["required_forced_retirement"] = owner.close()
                    record["joined_returncode"] = owner.process.returncode
        record["status"] = "pass" if (record.get("returncode") == 0 and not record["timed_out"]
                                           and not record["required_forced_retirement"]) else "fail"
    except BaseException as error:
        record.update(status="ownership_or_execution_error", error=f"{type(error).__name__}: {error}")
        raise
    finally:
        record["log_sha256"] = sha(log_path) if log_path.exists() else None
        receipt_path.write_text(json.dumps(record, indent=2) + "\n")
    return record


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--backend", type=Path, required=True)
    p.add_argument("--expected-build-source", required=True)
    p.add_argument("--baseline", type=Path)
    p.add_argument("--baseline-source")
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--repeats", type=int, default=2)
    a = p.parse_args()
    if (a.baseline is None) != (a.baseline_source is None) or not 1 <= a.repeats <= 8:
        p.error("A baseline needs its exact source; repeats must be between1 and8")
    out = a.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema":"rapier-one-way-mutation-evidence/v1", "fixture_valid":False, "passed":False,
              "created_utc":datetime.now(timezone.utc).isoformat(), "runs":[], "comparisons":[]}
    try:
        module_path = ROOT / "tools/rapier_production/run_candidate_adversarial.py"
        spec = importlib.util.spec_from_file_location("one_way_admission", module_path)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        owner_path = ROOT / "tools/pubpres_playability_build/process_owner.py"
        owner_spec = importlib.util.spec_from_file_location("one_way_process_owner", owner_path)
        owner_module = importlib.util.module_from_spec(owner_spec)
        owner_spec.loader.exec_module(owner_module)
        source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
        inputs = [HERE / name for name in ("one_way_mutation.py", "one_way_mutation.gd", "probe.gd", "project.godot", "backend.gdextension")]
        inputs += [module_path, owner_path, ROOT / "third_party/workbench-godot.lock.json"]
        for path in inputs:
            require(path.read_bytes() == module.blob(ROOT, source, path.relative_to(ROOT).as_posix()), "Uncommitted fixture input")
            shutil.copy2(path, out / path.name)
        engine = a.godot.resolve()
        executed = engine
        if sys.platform == "win32":
            official = json.loads(inputs[-1].read_text())["official_reference"]
            require(engine.name == official["console"] and sha(engine) == official["console_sha256"], "Wrong official console launcher")
            executed = engine.parent / official["gui"]
            require(sha(executed) == official["gui_sha256"], "Wrong actual Windows executable")
        report.update(apparatus_source=source, apparatus_tree=module.git(ROOT, "rev-parse", "HEAD^{tree}"),
                      apparatus_sha256={x.relative_to(ROOT).as_posix():sha(x) for x in inputs},
                      engine_sha256=sha(engine), executed_engine_sha256=sha(executed),
                      engine_filename=engine.name, executed_engine_filename=executed.name, repeats=a.repeats)
        admitted = {"candidate":module.verify_build(ROOT, a.backend / "rapier-build.json", a.expected_build_source, engine)}
        with tempfile.TemporaryDirectory(prefix="rapier-one-way-") as tmp:
            temp = Path(tmp)
            if a.baseline:
                admitted["baseline"] = historical_admission(module, a.baseline / "rapier-build.json", a.baseline_source, engine, temp)
            report["runtimes"] = {name:{k:v for k,v in value.items() if k not in ("manifest", "library")} for name,value in admitted.items()}
            for name, value in admitted.items():
                shutil.copy2(Path(value["library"]).parent / "rapier-build.json", out / (name + "-rapier-build.json"))
            stage = temp / "stage"
            stage.mkdir()
            for name in ("project.godot", "backend.gdextension", "one_way_mutation.gd"):
                shutil.copy2(HERE / name, stage / name)
            shutil.copy2(HERE / "probe.gd", stage / "backend_probe_base.gd")
            (stage / ".godot").mkdir()
            (stage / ".godot/extension_list.cfg").write_text("res://backend.gdextension\n")
            raw_runs = {}
            for repeat in range(a.repeats):
                order = list(admitted)
                if repeat % 2 == 0:
                    order.reverse()
                for name in order:
                    run_id = f"{name}-r{repeat}"
                    shutil.copy2(admitted[name]["library"], stage / ("godot_rapier.dll" if sys.platform == "win32" else "libgodot_rapier.so"))
                    raw_path, log_path = out / (run_id + ".json"), out / (run_id + ".log")
                    process_path = out / (run_id + ".process.json")
                    process = execute_owned(owner_module,
                        [str(engine), "--headless", "--audio-driver", "Dummy", "--path", str(stage),
                         "--script", "res://one_way_mutation.gd", "--", str(raw_path)],
                        stage, log_path, process_path, 180)
                    log = log_path.read_text(errors="replace")
                    require(process["status"] == "pass" and not any(x in log for x in ("SCRIPT ERROR:", "Parse Error:", "ERROR:", "FATAL:", "panicked at")), "Runtime tree did not retire naturally")
                    raw = module.strict_json(raw_path)
                    require(raw["engine_sha256"] == report["executed_engine_sha256"] and raw["fixture_sha256"] == sha(HERE / "one_way_mutation.gd"), "Executed identity differs")
                    observed = inspect(raw)
                    report["runs"].append({"id":run_id, "variant":name, "repeat":repeat, "raw_sha256":sha(raw_path),
                                           "log_sha256":sha(log_path), "process_sha256":sha(process_path),
                                           "natural_owned_tree_retirement":True, **observed})
                    raw_runs[run_id] = raw
            if a.baseline:
                for repeat in range(a.repeats):
                    left = {key(r):r for r in raw_runs[f"baseline-r{repeat}"]["rows"]}
                    right = {key(r):r for r in raw_runs[f"candidate-r{repeat}"]["rows"]}
                    preserved = [k for k in left if k[2] in ("solid", "authored", "reenable_shape", "repeat_enable")]
                    changed = [list(k) for k in preserved if left[k]["trajectory"] != right[k]["trajectory"]]
                    report["comparisons"].append({"repeat":repeat, "preservation_rows":len(preserved), "changed_preservation_rows":changed})
            require(sha(engine) == report["engine_sha256"] and sha(executed) == report["executed_engine_sha256"], "Engine changed during execution")
            require(all(not r["failed"] for r in report["runs"] if r["variant"] == "candidate"), "Candidate mutation predicate failed")
            require(all(not r["changed_preservation_rows"] for r in report["comparisons"]), "Previously supported behavior changed")
        report.update(fixture_valid=True, passed=True, finished_utc=datetime.now(timezone.utc).isoformat())
    except Exception as error:
        report["error"] = f"{type(error).__name__}: {error}"
    (out / "evidence.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({k:v for k,v in report.items() if k not in ("runtimes", "apparatus_sha256")}, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
