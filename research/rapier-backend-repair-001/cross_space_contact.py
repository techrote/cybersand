#!/usr/bin/env python3
"""Qualify pair-contact World identity without changing historical CCD oracles."""
import argparse
from datetime import datetime, timezone
import hashlib
import importlib.util
import json
import math
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def require(value, message):
    if not value:
        raise ValueError(message)


def near(a, b):
    return len(a) == len(b) and all(math.isfinite(x) and math.isfinite(y)
                                  and math.isclose(x, y, abs_tol=.02, rel_tol=.0001)
                                  for x, y in zip(a, b))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--backend", type=Path, required=True)
    p.add_argument("--expected-build-source", required=True)
    p.add_argument("--output", type=Path, required=True)
    a = p.parse_args()
    out = a.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema":"rapier-contact-space-isolation-evidence/v1", "fixture_valid":False,
              "passed":False, "created_utc":datetime.now(timezone.utc).isoformat(), "cases":[]}
    try:
        admission_path = ROOT / "tools/rapier_production/run_candidate_adversarial.py"
        spec = importlib.util.spec_from_file_location("contact_space_admission", admission_path)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        source = subprocess.check_output(["git","rev-parse","HEAD"], cwd=ROOT, text=True).strip()
        inputs = [HERE / n for n in ("cross_space_contact.py", "cross_space_contact.gd", "probe.gd", "project.godot", "backend.gdextension")]
        inputs.append(admission_path)
        engine_lock = ROOT / "third_party/workbench-godot.lock.json"
        inputs.append(engine_lock)
        for path in inputs:
            relative = path.relative_to(ROOT).as_posix()
            require(path.read_bytes() == subprocess.check_output(["git","show",source+":"+relative], cwd=ROOT), "Uncommitted apparatus: "+relative)
        engine = a.godot.resolve()
        manifest = a.backend.resolve() / "rapier-build.json"
        admitted = module.verify_build(ROOT, manifest, a.expected_build_source, engine)
        require(admitted["variant"] == "production-repair", "Expected selected production backend")
        executed_engine = engine
        if sys.platform == "win32":
            # The official console launcher owns the process tree, but Godot's
            # OS.get_executable_path() identifies its separate GUI executable.
            # Bind both files to committed official hashes before launching.
            official = json.loads(engine_lock.read_text())["official_reference"]
            require(engine.name == official["console"] and sha(engine) == official["console_sha256"],
                    "Expected the pinned official Windows console launcher")
            executed_engine = engine.parent / official["gui"]
            require(sha(executed_engine) == official["gui_sha256"], "Windows process executable identity differs")
        report.update(apparatus_source=source, apparatus_tree=subprocess.check_output(["git","rev-parse","HEAD^{tree}"],cwd=ROOT,text=True).strip(),
                      apparatus_sha256={x.relative_to(ROOT).as_posix():sha(x) for x in inputs},
                      backend_build_source=admitted["backend_build_source"], runtime_sha256=admitted["runtime_sha256"],
                      manifest_sha256=sha(manifest), engine_sha256=sha(engine), engine_filename=engine.name,
                      executed_engine_sha256=sha(executed_engine), executed_engine_filename=executed_engine.name)
        shutil.copy2(manifest,out / "rapier-build.json")
        for path in inputs:
            shutil.copy2(path,out / path.name)
        with tempfile.TemporaryDirectory(prefix="rapier-contact-space-") as tmp:
            stage=Path(tmp)
            for name in ("project.godot","backend.gdextension","cross_space_contact.gd"):
                shutil.copy2(HERE/name,stage/name)
            shutil.copy2(HERE/"probe.gd",stage/"backend_probe_base.gd")
            shutil.copy2(admitted["library"],stage/("godot_rapier.dll" if sys.platform=="win32" else "libgodot_rapier.so"))
            (stage/".godot").mkdir()
            (stage/".godot/extension_list.cfg").write_text("res://backend.gdextension\n",encoding="utf-8")
            with (out/"runtime.log").open("wb") as stream:
                done=subprocess.run([str(engine),"--headless","--audio-driver","Dummy","--path",str(stage),
                                     "--script","res://cross_space_contact.gd","--",str(out/"raw.json")],
                                    stdout=stream,stderr=subprocess.STDOUT,timeout=90)
        log=(out/"runtime.log").read_text(errors="replace")
        require(done.returncode==0 and not any(x in log for x in ("SCRIPT ERROR:","Parse Error:","ERROR:","FATAL:","panicked at")),"Runtime failed")
        raw=json.loads((out/"raw.json").read_text())
        require(raw["schema"]=="rapier-contact-space-isolation/v1" and not raw["failures"] and len(raw["cases"])==6,"Incomplete specimen census")
        require(sha(engine) == report["engine_sha256"] and sha(executed_engine) == report["executed_engine_sha256"], "Engine changed during execution")
        require(raw["engine_sha256"]==report["executed_engine_sha256"] and raw["fixture_sha256"]==sha(HERE/"cross_space_contact.gd"),"Executed fixture identity mismatch")
        for cycle,row in enumerate(raw["cases"]):
            require(row["cycle"]==cycle and row["manual_steps"]==2 and row["retired_resources"]==0 and row["retired_space"] is True,"Lifetime/time census failed")
            require(row["states_unchanged"] is True and row["snapshots_unchanged"] is True and min(row["snapshot_bytes"])>0,"Pair read mutated physical state")
            require(row["memberships"] is True and row["foreign"]==row["repeated"],"World membership or repeatability failed")
            expected=[]
            for suffix in ("a","b"):
                expected.append([row["mass_"+suffix]*(row["completed_"+suffix][i]-row["before_"+suffix][i]) for i in (3,4)])
            require(all(abs(x[0])>=100 for x in expected),"Collision-positive control missed its physical impact")
            require(len(row["local"])==4 and all(near(observed,wanted) for observed,wanted in zip(row["local"],[expected[0],[-x for x in expected[0]],expected[1],[-x for x in expected[1]]])),"Local pair impulse lost analytical response")
            require(len(row["foreign"])==4,"Foreign-pair census failed")
            bad=[i for i,value in enumerate(row["foreign"]) if not near(value,[0.0,0.0])]
            passed=not bad and near(row["detached"],[0.0,0.0]) and near(row["reattached"],[0.0,0.0])
            report["cases"].append({"cycle":cycle,"local_impulses":row["local"],"foreign_impulses":row["foreign"],
                                    "foreign_failures":bad,"detached":row["detached"],"reattached":row["reattached"],"passed":passed})
        report.update(fixture_valid=True,passed=all(x["passed"] for x in report["cases"]),
                      raw_sha256=sha(out/"raw.json"),log_sha256=sha(out/"runtime.log"))
    except Exception as error:
        report["error"]=f"{type(error).__name__}: {error}"
    (out/"evidence.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    print(json.dumps({k:v for k,v in report.items() if k!="cases"},indent=2))
    return 0 if report["passed"] else 1


if __name__=="__main__":
    raise SystemExit(main())
