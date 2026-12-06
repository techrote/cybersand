#!/usr/bin/env python3
"""Exercise natural exit, timeout and surviving-child refusal with an unrelated sentinel."""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    executor = load("mutation_process_executor", HERE / "one_way_mutation.py")
    owner_path = ROOT / "tools/pubpres_playability_build/process_owner.py"
    owner = load("mutation_process_controls_owner", owner_path)
    source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    inputs = [Path(__file__), HERE / "one_way_mutation.py", owner_path]
    for path in inputs:
        if path.read_bytes() != subprocess.check_output(["git", "show", source + ":" + path.relative_to(ROOT).as_posix()], cwd=ROOT):
            raise RuntimeError("Uncommitted process-control input")
    report = {"schema":"rapier-owned-runtime-controls/v1", "passed":False,
              "source":source, "input_sha256":{p.relative_to(ROOT).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in inputs},
              "scope":"Actual OS process ownership and refusal; no physics or performance claim", "cases":[]}
    sentinel = subprocess.Popen([sys.executable, "-c", "import time;time.sleep(120)"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        child = "import time;time.sleep(120)"
        for name in ("natural", "timeout", "lingering_child"):
            ready = out / (name + ".child-started.json")
            if name == "natural":
                program = "print('NATURAL_PROCESS_CONTROL')"
            else:
                program = ("import subprocess,sys,time,json;from pathlib import Path;"
                           f"child=subprocess.Popen([sys.executable,'-c',{child!r}]);"
                           f"Path({str(ready)!r}).write_text(json.dumps({{'pid':child.pid}}));")
                if name == "timeout":
                    program += "time.sleep(120)"
            record = executor.execute_owned(owner, [sys.executable, "-c", program], out,
                                            out / (name + ".log"), out / (name + ".process.json"),
                                            1 if name == "timeout" else 15)
            if name == "natural":
                assert record["status"] == "pass" and record["returncode"] == 0
                assert not record["timed_out"] and not record["required_forced_retirement"]
            else:
                assert ready.is_file(), "Descendant control did not create its child"
                assert record["status"] == "fail" and record["required_forced_retirement"]
                assert record["timed_out"] is (name == "timeout")
                if name == "lingering_child":
                    assert record["returncode"] == 0, "Parent-exit-positive control did not exit zero"
            assert sentinel.poll() is None, "Unrelated process was affected"
            report["cases"].append({"name":name, "passed":True, "unrelated_sentinel_alive":True,
                                    "process_sha256":hashlib.sha256((out / (name + ".process.json")).read_bytes()).hexdigest()})
        report["passed"] = len(report["cases"]) == 3
    except BaseException as error:
        report["error"] = f"{type(error).__name__}: {error}"
        raise
    finally:
        sentinel.terminate()
        sentinel.wait(timeout=15)
        report["sentinel_retired_by_its_own_caller"] = sentinel.poll() is not None
        (out / "evidence.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
