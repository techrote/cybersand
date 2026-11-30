#!/usr/bin/env python3
"""Run accepted Godot/Rapier bytes in a disposable, bounded research project."""
from __future__ import annotations
import argparse
import datetime as dt
import json
import os
from pathlib import Path
import random
import shutil
import subprocess
import tempfile
from run_worker_pool import host, sha, summary, save

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]

def cases(profile):
    if profile == "smoke":
        return [{"id":"smoke-free4", "scenario":"free", "bodies":4, "warmup":2, "steps":8}]
    if profile == "readback":
        return [{"id":f"{scenario}-{count}-{readback}", "scenario":scenario, "bodies":count, "readback":readback}
                for scenario in ["free", "sleeping"] for count in [32, 128, 512]
                for readback in ["three-state-calls", "direct-state-object"]]
    if profile == "contacts":
        return [{"id":f"pile-{count}", "scenario":"pile", "bodies":count, "warmup":240} for count in [32, 128, 512]]
    if profile == "sleeping":
        return [{"id":f"sleep-{count}-{admission}", "scenario":"sleeping", "bodies":count,
                 "sleep_admission":admission} for count in [128,512]
                for admission in ["before-first-step","after-first-step","natural"]]
    if profile == "lifecycle":
        return [{"id":"retire-with-static-sentinel" if sentinel else "retire-last-body", "scenario":"lifecycle",
                 "bodies":1, "sentinel":sentinel, "warmup":10, "steps":100} for sentinel in [False, True]]
    if profile == "constraints":
        return [{"id":f"chain-{count}", "scenario":"chain", "bodies":count, "warmup":120} for count in [2, 8, 32]] + [
                {"id":"chain32-unconstrained", "scenario":"chain", "bodies":32, "warmup":120, "joints_enabled":False}]
    return [{"id":"empty", "scenario":"empty", "bodies":0},
            {"id":"free32", "scenario":"free", "bodies":32}, {"id":"free128", "scenario":"free", "bodies":128},
            {"id":"free512", "scenario":"free", "bodies":512}, {"id":"sleep128", "scenario":"sleeping", "bodies":128},
            {"id":"free32-compound8", "scenario":"free", "bodies":32, "compound_rects":8},
            {"id":"free128-queries32", "scenario":"free", "bodies":128, "queries":32},
            {"id":"free128-local-mutation", "scenario":"free", "bodies":128, "mutation":"local-transform"},
            {"id":"free128-replace-mutation", "scenario":"free", "bodies":128, "mutation":"remove-add"}]

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--runtime-repo", type=Path, default=ROOT)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--profile", choices=["smoke","baseline","readback","contacts","lifecycle","constraints","sleeping"], default="baseline")
    parser.add_argument("--repetitions", type=int, default=3, choices=range(1,6))
    parser.add_argument("--steps", type=int, default=300)
    parser.add_argument("--rayon-env", type=int)
    parser.add_argument("--case", action="append", dest="selected_cases")
    parser.add_argument("--contention-note", default="Shared hosted environment; unrelated activity is not controlled.")
    args = parser.parse_args()
    if not 1 <= args.steps <= 3600: parser.error("--steps must be within 1..3600")
    registered = cases(args.profile)
    if args.selected_cases:
        unknown = set(args.selected_cases) - {case["id"] for case in registered}
        if unknown: parser.error("Unknown cases: " + ", ".join(sorted(unknown)))
        registered = [case for case in registered if case["id"] in args.selected_cases]
    system = "windows" if os.name == "nt" else "linux"
    provenance_path = args.runtime_repo / f"godot/addons/godot-rapier2d/runtime-provenance.{system}.json"
    provenance = json.loads(provenance_path.read_text(encoding="utf-8"))
    library = args.runtime_repo / provenance["artifact"]
    library_sha = sha(library)
    if library_sha != provenance["sha256"]: parser.error("Selected Rapier library does not match runtime provenance")
    version = subprocess.check_output([args.godot,"--version"], text=True).strip()
    expected = json.loads((args.runtime_repo/"third_party/godot-runtime.lock.json").read_text(encoding="utf-8"))["godot_version"]
    if version != expected: parser.error(f"Godot identity mismatch: expected {expected}, observed {version}")
    data = {"schema":"rr002-server-experiment-v2", "evidence_class":"measured-isolated-accepted-runtime",
            "started_utc":dt.datetime.now(dt.timezone.utc).isoformat(), "host_before":host(),
            "source_commit":subprocess.check_output(["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip(),
            "runtime_repo_commit":subprocess.check_output(["git","rev-parse","HEAD"],cwd=args.runtime_repo,text=True).strip(),
            "apparatus_sha256":{p.name:sha(p) for p in [HERE/"server_probe.gd",Path(__file__),HERE/"run_worker_pool.py"]},
            "godot":{"version":version,"executable_sha256":sha(args.godot)},
            "rapier":{"library_sha256":library_sha,"provenance_sha256":sha(provenance_path),"provenance":provenance},
            "profile":args.profile, "contention_note":args.contention_note,
            "scope":"No native World, Workbench transaction or renderer. Readback variant changes observation only.",
            "runs":[], "failures":[]}
    with tempfile.TemporaryDirectory(prefix="rr002-server-") as temporary:
        project = Path(temporary)
        (project/".godot").mkdir()
        (project/"project.godot").write_text('config_version=5\n\n[application]\nconfig/name="RR002 research"\n\n[physics]\n2d/physics_engine="Rapier2D"\n2d/default_gravity=156.0\n2d/default_linear_damp=0.0\n2d/default_angular_damp=0.0\n\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n',encoding="utf-8")
        (project/".godot/extension_list.cfg").write_text("res://rapier.gdextension\n",encoding="utf-8")
        try: os.link(library,project/library.name)
        except OSError: shutil.copy2(library,project/library.name)
        (project/"rapier.gdextension").write_text('[configuration]\nentry_symbol="rapier_2d_init"\ncompatibility_minimum="4.7"\n\n[libraries]\n'
            f'{system}.debug.x86_64="{library.name}"\n{system}.release.x86_64="{library.name}"\n',encoding="utf-8")
        shutil.copy2(HERE/"server_probe.gd",project/"server_probe.gd")
        randomizer = random.Random(2002)
        for repeat in range(args.repetitions):
            ordered = list(registered)
            randomizer.shuffle(ordered)
            for case in ordered:
                config = {"compound_rects":1,"warmup":120,"steps":args.steps,"readback":"three-state-calls",
                          "mutation":"none","queries":0,**case,"output":str(project/"result.json")}
                (project/"config.json").write_text(json.dumps(config),encoding="utf-8")
                (project/"result.json").unlink(missing_ok=True)
                command = [args.godot,"--headless","--path",str(project),"--script","res://server_probe.gd","--","--config="+str(project/"config.json")]
                environment = os.environ.copy()
                environment["GODOT_SILENCE_ROOT_WARNING"] = "1"
                if args.rayon_env is not None: environment["RAYON_NUM_THREADS"] = str(args.rayon_env)
                row = {"case":case["id"],"repeat":repeat,"command":command}
                try:
                    completed = subprocess.run(command,text=True,capture_output=True,timeout=90,env=environment)
                    row.update(returncode=completed.returncode,stdout=completed.stdout,stderr=completed.stderr)
                    measurement = json.loads((project/"result.json").read_text(encoding="utf-8"))
                    row["measurement"] = measurement
                    row["summary"] = {column:summary([sample[index] for sample in measurement["samples"]])
                                      for index,column in enumerate(measurement["columns"])}
                    if completed.returncode or not measurement["pass"] or "ERROR:" in completed.stderr:
                        data["failures"].append({"case":case["id"],"repeat":repeat,"reason":"runtime or behaviour failure"})
                except (subprocess.TimeoutExpired,OSError,json.JSONDecodeError,KeyError) as error:
                    row["error"] = str(error)
                    data["failures"].append({"case":case["id"],"repeat":repeat,"reason":type(error).__name__})
                data["runs"].append(row)
                save(args.output,data)
                print(case["id"],repeat,"PASS" if row.get("measurement",{}).get("pass") else "FAIL",flush=True)
    data["host_after"] = host()
    data["finished_utc"] = dt.datetime.now(dt.timezone.utc).isoformat()
    data["pass"] = not data["failures"]
    save(args.output,data)
    return int(not data["pass"])

if __name__ == "__main__":
    raise SystemExit(main())
