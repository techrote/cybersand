#!/usr/bin/env python3
"""Run one already-built native profile and incrementally retain source-bound cases.

Used when compatible cached dependency builds avoid repeated compiler OOM.
This only executes binaries. The caller must supply the actual build graph/command.
run_matrix.py remains the standalone build-and-execute reproduction route.
"""
from __future__ import annotations
import argparse
import datetime as dt
import hashlib
import json
from pathlib import Path
import platform
import subprocess
import time
import tomllib


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--binary-dir", type=Path, required=True)
    p.add_argument("--graph-root", type=Path, required=True)
    p.add_argument("--variant", choices=["released", "zero-dt-join"], required=True)
    p.add_argument("--parallel", action="store_true")
    p.add_argument("--raw-dir", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--build-command", required=True)
    p.add_argument("--core-profile", required=True)
    a = p.parse_args()
    here = Path(__file__).resolve().parent
    a.raw_dir.mkdir(parents=True,exist_ok=True)
    profile = a.variant + ("-parallel" if a.parallel else "-sequential")
    expected_profiles = ["released-sequential", "released-parallel", "zero-dt-join-sequential", "zero-dt-join-parallel"]
    payload = json.loads(a.output.read_text()) if a.output.exists() else {
        "schema":"rapier-backend-kernel-observed-profiles-v1", "profiles":{}, "cases":[],
        "host":{"system":platform.system(),"machine":platform.machine(),"python":platform.python_version()},
        "expected_profiles":expected_profiles}
    if payload.get("schema") != "rapier-backend-kernel-observed-profiles-v1":
        raise ValueError("output belongs to a different evidence schema; preserve it separately")
    if profile in payload["profiles"]:
        raise ValueError("profile already observed; preserve its receipt and choose another output")
    lock = a.graph_root / "Cargo.lock"
    graph = tomllib.loads(lock.read_text())
    suffix = ".exe" if platform.system()=="Windows" else ""
    query_bin = a.binary_dir / ("query-boundaries"+suffix)
    bvh_bin = a.binary_dir / ("bvh-kernels"+suffix)
    payload["profiles"][profile] = {
        "status":"IN_PROGRESS", "build_command":a.build_command, "core_profile":a.core_profile,
        "lock_sha256":digest(lock),
        "graph_versions":[{"name":x["name"],"version":x["version"],"source":x.get("source"),
                           "checksum":x.get("checksum")} for x in graph["package"]],
        "manifests":{str(f.relative_to(a.graph_root)):f.read_text() for f in a.graph_root.rglob("Cargo.toml")},
        "fixture_source_sha256":{str(f.relative_to(here)):digest(f) for f in (here/"src").glob("*.rs")},
        "observer_sha256":digest(Path(__file__)),
        "query_binary_sha256":digest(query_bin),"bvh_binary_sha256":digest(bvh_bin)}

    def save() -> None:
        profiles=payload["profiles"]
        complete=all(x in profiles and profiles[x]["status"]=="COMPLETE" for x in expected_profiles)
        cases=payload["cases"]
        payload["status"]="COMPLETE" if complete else "PARTIAL"
        payload["observed_utc"]=dt.datetime.now(dt.timezone.utc).isoformat()
        payload["summary"]={"cases":len(cases),"oracle_matches":sum(x["oracle_pass"] for x in cases),
            "timeouts":sum(x["timed_out"] for x in cases),
            "retained_expected_negative_controls":sum(x["oracle"]=="released-zero-dt-miss" for x in cases)}
        a.output.parent.mkdir(parents=True,exist_ok=True)
        temporary=a.output.with_suffix(".pending.json")
        temporary.write_text(json.dumps(payload,indent=2)+"\n")
        temporary.replace(a.output)

    def execute(binary: Path, name: str, args: list[str], oracle: str) -> None:
        command=[str(binary),*args]
        start=time.monotonic()
        try:
            r=subprocess.run(command,capture_output=True,timeout=20,check=False)
            out,err,code,timed_out=r.stdout,r.stderr,r.returncode,False
        except subprocess.TimeoutExpired as e:
            out,err,code,timed_out=e.stdout or b"",e.stderr or b"",None,True
        (a.raw_dir/(name+".stdout")).write_bytes(out)
        (a.raw_dir/(name+".stderr")).write_bytes(err)
        item={"name":name,"profile":profile,"command":command,"exit_code":code,"timed_out":timed_out,
              "timeout_seconds":20,"elapsed_seconds":round(time.monotonic()-start,6),"oracle":oracle,
              "stdout_sha256":hashlib.sha256(out).hexdigest(),"stderr_sha256":hashlib.sha256(err).hexdigest(),
              "oracle_pass":False,"observed":None}
        if code==0 and not timed_out:
            data=json.loads(out)
            item["observed"]=data
            if oracle=="released-zero-dt-miss":
                item["oracle_pass"]=(data["rows"][0]["bvh_leaves"]==0 and data["rows"][0]["live_position_hits"]==0
                    and not data["rows"][0]["query_contract_pass"]
                    and all(row["query_contract_pass"] for row in data["rows"][1:]))
            elif oracle=="all-queries-visible":
                item["oracle_pass"]=all(row["query_contract_pass"] for row in data["rows"])
                if data["mode"]=="query-overlay":
                    item["oracle_pass"] &= data["overlay_next_step_snapshot_equal_to_no_query_control"]
            elif oracle=="exact-bvh-and-pair-order":
                item["oracle_pass"]=all(row["serialized_bvh_equal"] and row["pair_sequence_equal"]
                    and row["changed_pair_sequence_equal"] for row in data["rows"])
            elif oracle=="serial-kernel-does-not-help-unrelated":
                item["oracle_pass"]=(not data["unrelated_job_executed_before_serial_kernel_return"]
                    and data["sentinel_completed_after_release"])
            if "parallel_feature" in data:
                item["oracle_pass"] &= data["parallel_feature"]==a.parallel
        if err:item["stderr_excerpt"]=err.decode(errors="replace")[-2000:]
        payload["cases"].append(item)
        save()
        print(name,"ORACLE_MATCH" if item["oracle_pass"] else "UNEXPECTED",flush=True)

    save()
    for threads in ([1,2,4] if a.parallel else [1]):
        for count in [2,640]:
            for kind in ["fixed","kinematic","dynamic"]:
                for mode in (["zero-dt","collision-only","positive-dt","query-overlay"]
                             if a.variant=="released" else ["zero-dt"]):
                    oracle="released-zero-dt-miss" if a.variant=="released" and mode=="zero-dt" else "all-queries-visible"
                    execute(query_bin,f"{profile}-t{threads}-{mode}-n{count}-{kind}",
                            [mode,str(count),str(count//2),kind,"3",str(threads)],oracle)
        if a.variant=="released":
            for count in [1,512,513,2048,2049,8192]:
                execute(bvh_bin,f"{profile}-t{threads}-bvh-n{count}",["compare",str(count),str(threads)],
                        "exact-bvh-and-pair-order")
    if a.variant=="released" and a.parallel:
        for count in [2048,8192]:
            execute(bvh_bin,f"{profile}-serial-queue-n{count}",["queued-job",str(count),"2"],
                    "serial-kernel-does-not-help-unrelated")
    payload["profiles"][profile]["status"]="COMPLETE"
    save()
    print(json.dumps(payload["summary"],sort_keys=True),flush=True)
    if any(not x["oracle_pass"] for x in payload["cases"] if x["profile"]==profile):
        raise SystemExit(1)


if __name__=="__main__":main()
