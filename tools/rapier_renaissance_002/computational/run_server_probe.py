#!/usr/bin/env python3
"""Run accepted Godot/Rapier bytes in a disposable, bounded research project."""
from __future__ import annotations
import argparse
import datetime as dt
import json
import os
import platform
from pathlib import Path
import random
import shutil
import subprocess
import tempfile
from run_worker_pool import host, sha, summary, save

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
ACCEPTED_GODOT = {
    "linux":{"f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75"},
    "windows":{"d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c",
               "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8"}}
ACCEPTED_RAPIER = {
    "linux":"566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a",
    "windows":"b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7"}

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
    if profile == "energy":
        definitions = [(2,60,4,True,1),(32,30,4,True,1),(32,60,4,True,1),(32,120,4,True,1),
                       (32,60,8,True,1),(32,30,8,True,1),
                       (32,60,4,True,16),(32,60,8,True,16),
                       (32,30,4,False,1),(32,60,4,False,1),(32,120,4,False,1),(32,60,8,False,1)]
        return [{"id":f"{'chain' if connected else 'freefall'}{count}-hz{hz}-iterations{iterations}-tip{tip}",
                 "scenario":"chain","bodies":count,"warmup":2*hz,"steps":5*hz,"fixed_dt":1/hz,
                 "joints_enabled":connected,"solver_iterations":iterations,"tip_mass":tip,"observe_energy":True,"can_sleep":False}
                for count,hz,iterations,connected,tip in definitions]
    if profile == "spaces":
        return [{"id":f"sequential-spaces-{count}","scenario":"multiple-spaces","spaces":count,
                 "bodies":count,"warmup":20,"steps":120} for count in [1,2,4,8]]
    if profile == "space-layouts":
        return [{"id":f"eight-bodies-{count}-spaces","scenario":"multiple-spaces","spaces":count,
                 "bodies":8,"bodies_per_space":8//count,"global_position_identity":True,
                 "warmup":20,"steps":120} for count in [1,2,4,8]]
    if profile == "energy-pgs":
        definitions=[(4,1,1,True),(4,2,1,True),(4,4,1,True),(8,1,1,True),
                     (4,1,16,True),(4,4,16,True),(8,1,16,True),(4,4,1,False)]
        return [{"id":f"{'chain' if connected else 'freefall'}32-hz60-iterations{iterations}-pgs{pgs}-tip{tip}",
                 "scenario":"chain","bodies":32,"warmup":120,"steps":300,"fixed_dt":1/60,
                 "joints_enabled":connected,"solver_iterations":iterations,"internal_pgs_iterations":pgs,
                 "tip_mass":tip,"observe_energy":True,"can_sleep":False}
                for iterations,pgs,tip,connected in definitions]
    if profile == "constraint-topology":
        return [{"id":f"128-bodies-{128//links}-chains","scenario":"chain","bodies":128,
                 "links_per_chain":links,"warmup":120,"steps":300,"fixed_dt":1/60,
                 "joints_enabled":True,"solver_iterations":4,"internal_pgs_iterations":1,
                 "tip_mass":1,"observe_energy":True,"can_sleep":False} for links in [2,8,128]]
    if profile == "allocator-spaces":
        return [{"id":"eight-spaces-default-allocator" if limit is None else "eight-spaces-glibc-arena2",
                 "scenario":"multiple-spaces","spaces":8,"bodies":8,"warmup":20,"steps":120,
                 "glibc_arena_limit":limit,"variant_scope":"Linux allocator resource diagnostic; same accepted runtime bytes"}
                for limit in [None,2]]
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
    parser.add_argument("--profile", choices=["smoke","baseline","readback","contacts","lifecycle","constraints","sleeping","energy","spaces","space-layouts","energy-pgs","constraint-topology","allocator-spaces"], default="baseline")
    parser.add_argument("--repetitions", type=int, default=3, choices=range(1,6))
    parser.add_argument("--steps", type=int, default=300)
    parser.add_argument("--rayon-env", type=int)
    parser.add_argument("--case", action="append", dest="selected_cases")
    parser.add_argument("--contention-note", default="Shared hosted environment; unrelated activity is not controlled.")
    parser.add_argument("--runtime-role", choices=["accepted-control","experimental-candidate"], default="accepted-control")
    parser.add_argument("--candidate-label", default="")
    args = parser.parse_args()
    if args.output.exists(): parser.error("Output already exists; use a new evidence filename")
    if args.profile=="allocator-spaces" and (platform.system()!="Linux" or platform.libc_ver()[0]!="glibc"):
        parser.error("Allocator-space control is explicitly Linux/glibc only")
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
    godot_sha = sha(args.godot)
    version = subprocess.check_output([args.godot,"--version"], text=True).strip()
    expected = json.loads((args.runtime_repo/"third_party/godot-runtime.lock.json").read_text(encoding="utf-8"))["godot_version"]
    if args.runtime_role == "accepted-control":
        if version != expected: parser.error(f"Godot identity mismatch: expected {expected}, observed {version}")
        if godot_sha not in ACCEPTED_GODOT[system]: parser.error("Godot bytes differ from the accepted pinned executable")
        if library_sha != ACCEPTED_RAPIER[system]: parser.error("Rapier bytes differ from the accepted pinned library")
    elif not args.candidate_label: parser.error("Experimental candidate requires --candidate-label and its own provenance")
    data = {"schema":"rr002-server-experiment-v3", "evidence_class":"measured-isolated-"+args.runtime_role,
            "started_utc":dt.datetime.now(dt.timezone.utc).isoformat(), "host_before":host(),
            "libc":platform.libc_ver(),
            "source_commit":subprocess.check_output(["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip(),
            "runtime_repo_commit":subprocess.check_output(["git","rev-parse","HEAD"],cwd=args.runtime_repo,text=True).strip(),
            "apparatus_sha256":{p.name:sha(p) for p in [HERE/"server_probe.gd",Path(__file__),HERE/"run_worker_pool.py"]},
            "godot":{"version":version,"executable_sha256":godot_sha},
            "rapier":{"library_sha256":library_sha,"provenance_sha256":sha(provenance_path),"provenance":provenance},
            "profile":args.profile, "contention_note":args.contention_note,
            "runtime_role":args.runtime_role,"candidate_label":args.candidate_label,
            "scope":"No native World, Workbench transaction or renderer. Readback changes observation only; energy cases explicitly label dt, iteration and payload changes.",
            "runs":[], "failures":[]}
    with tempfile.TemporaryDirectory(prefix="rr002-server-") as temporary:
        project = Path(temporary)
        (project/".godot").mkdir()
        project_template = 'config_version=5\n\n[application]\nconfig/name="RR002 research"\n\n[physics]\n2d/physics_engine="Rapier2D"\n2d/default_gravity=156.0\n2d/default_linear_damp=0.0\n2d/default_angular_damp=0.0\n{settings}\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n'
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
                          "mutation":"none","queries":0,"runtime_role":args.runtime_role,"candidate_label":args.candidate_label,
                          **case,"output":str(project/"result.json")}
                overrides = f'rapier/solver/num_iterations={int(config["solver_iterations"])}\n' if "solver_iterations" in config else ""
                if "internal_pgs_iterations" in config:
                    overrides += f'rapier/solver/num_internal_pgs_iterations={int(config["internal_pgs_iterations"])}\n'
                (project/"project.godot").write_text(project_template.format(settings=overrides),encoding="utf-8")
                (project/"config.json").write_text(json.dumps(config),encoding="utf-8")
                (project/"result.json").unlink(missing_ok=True)
                command = [args.godot,"--headless","--path",str(project),"--script","res://server_probe.gd","--","--config="+str(project/"config.json")]
                environment = os.environ.copy()
                environment["GODOT_SILENCE_ROOT_WARNING"] = "1"
                environment.update(XDG_DATA_HOME=str(project/"private-data"),XDG_CONFIG_HOME=str(project/"private-config"),
                                   APPDATA=str(project/"private-roaming"),LOCALAPPDATA=str(project/"private-local"))
                if args.rayon_env is not None: environment["RAYON_NUM_THREADS"] = str(args.rayon_env)
                if config.get("glibc_arena_limit") is not None: environment["MALLOC_ARENA_MAX"] = str(config["glibc_arena_limit"])
                row = {"case":case["id"],"repeat":repeat,"command":command,"config":config}
                row["allocator_environment"] = {key:environment.get(key,"") for key in ["MALLOC_ARENA_MAX","GLIBC_TUNABLES"]}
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
