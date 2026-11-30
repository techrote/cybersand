#!/usr/bin/env python3
"""Run bounded accepted-Rapier structural research using frozen public sources.

No Git checkout, compiler or CyberSand native extension is required.  The owner
supplies their existing Godot4.7 and accepted Rapier artifact; this runner checks
their identities and stages an independent temporary project.
"""
from __future__ import annotations
import argparse
import datetime as dt
import gzip
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import shutil
import statistics
import subprocess
import tempfile
import time
import zipfile

from fixture_geometry import PARTITIONS, fixture, oracle, erosion_sequence, cargo_cells
from variant_bridges import generate

VARIANTS = ["unchanged_control", "full_replace_wake", "exact_diff_wake", "full_replace_restore_sleep",
            "staged_full_replace_wake", "reverse_full_replace_wake", "detached_full_replace_wake",
            "detached_full_replace_repin", "exact_diff_refresh_transforms", "exact_diff_filter_hook"]
GODOT_VERSION = "4.7.stable.official.5b4e0cb0f"


def sha(path):
    h = hashlib.sha256()
    with Path(path).open("rb") as stream:
        for block in iter(lambda: stream.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def atomic_bytes(path, raw):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name + ".partial")
    with temporary.open("wb") as stream:
        stream.write(raw)
        stream.flush()
        os.fsync(stream.fileno())
    temporary.replace(path)


def atomic_json(path, value):
    atomic_bytes(path, (json.dumps(value, indent=2) + "\n").encode())


def distribution(values):
    values = sorted(values)
    if not values:
        return None
    return {"median": statistics.median(values), "p95_nearest_rank": values[max(0, math.ceil(.95*len(values))-1)],
            "min": values[0], "max": values[-1], "samples": len(values)}


def summarize(trace):
    result = {"ok": trace.get("ok", False), "errors": trace.get("errors", []),
              "finished_steps": trace.get("finished_steps", 0), "reservation_usec": trace.get("reservation_usec"),
              "shutdown_usec": trace.get("shutdown_usec"), "mutation": trace.get("mutation", {})}
    tick = trace.get("fixture", {}).get("settle_steps", -1)
    post = [row for row in trace.get("timings", []) if tick <= row[0] < tick+8]
    if post:
        result["transition_install_plus_first8_outer_usec"] = trace["mutation"]["install_usec"] + sum(row[3] for row in post)
        result["transition_first8_steps"] = len(post)
        result["first_post_mutation_rapier_step_usec"] = post[0][1]
    for phase in ["settled_control", "post_mutation"]:
        rows = [row for row in trace.get("samples", []) if row["phase"] == phase]
        if not rows:
            continue
        ticks = {row["tick"] for row in rows}
        timing = [row for row in trace["timings"] if row[0] in ticks]
        result[phase] = {"samples": len(rows), "sleeping_fraction": sum(bool(row["sleeping"]) for row in rows)/len(rows),
            "position_range_x": max(row["x"] for row in rows)-min(row["x"] for row in rows),
            "position_range_y": max(row["y"] for row in rows)-min(row["y"] for row in rows),
            "rotation_range": max(row["rotation"] for row in rows)-min(row["rotation"] for row in rows),
            "max_floor_penetration": max(row["floor_penetration"] for row in rows),
            "max_speed": max(math.hypot(row["vx"],row["vy"]) for row in rows),
            "max_abs_omega": max(abs(row["omega"]) for row in rows),
            "reported_contacts_max": max(row["reported_contacts"] for row in rows),
            "first": rows[0], "last": rows[-1],
            "rapier_step_usec": distribution([row[1] for row in timing]),
            "query_flush_usec": distribution([row[2] for row in timing]),
            "bridge_step_outer_usec": distribution([row[3] for row in timing])}
        if "world_anchor_error" in rows[0]:
            result[phase]["world_anchor_error"] = distribution([row["world_anchor_error"] for row in rows])
            result[phase]["joint_type_values"] = sorted({row["joint_type"] for row in rows})
        if trace.get("fixture",{}).get("motion") == "slide" and phase == "post_mutation":
            launched = trace["mutation"]["after"]
            result[phase]["horizontal_com_travel"] = rows[-1]["world_com_x"]-launched["world_com_x"]
            result[phase]["launched_com_velocity"] = [launched["vx"],launched["vy"]]
    return result


def summarize_sequence(trace):
    """Keep per-edit transitions separate; edits inside one process are correlated."""
    result = {"ok":trace.get("ok",False),"errors":trace.get("errors",[]),
              "finished_steps":trace.get("finished_steps",0),"reservation_usec":trace.get("reservation_usec"),
              "shutdown_usec":trace.get("shutdown_usec"),"edits":[]}
    for record in trace.get("mutation_records",[]):
        tick=record["tick"]
        post=[row for row in trace.get("timings",[]) if tick<=row[0]<tick+8]
        out=dict(record)
        out["transition8_usec"]=record["install_usec"]+sum(row[3] for row in post)
        out["transition_step_count"]=len(post)
        out["first_rapier_step_usec"]=post[0][1] if post else None
        result["edits"].append(out)
    result["edit_install_usec"]=distribution([r["install_usec"] for r in result["edits"]])
    result["edit_transition8_usec"]=distribution([r["transition8_usec"] for r in result["edits"]])
    result["max_velocity_continuity_error"]=max((r["velocity_continuity_error"] for r in result["edits"]),default=None)
    rows=[r for r in trace.get("samples",[]) if r["phase"]=="post_mutation"]
    result["post_max_floor_penetration"]=max((r["floor_penetration"] for r in rows),default=None)
    result["last_sample"]=rows[-1] if rows else None
    result["neighbor_last_samples"]=trace.get("neighbor_last_samples",[])
    return result


def capsule(local, generated, target):
    # Owner results commonly live in ./results below the extracted package.
    # Never absorb earlier outputs into the next source identity or recursively
    # grow capsules. Only source files and explicitly frozen source trees enter.
    paths=[p for p in local.iterdir() if p.is_file() and p.suffix in [".py",".gd",".cpp",".hpp"]]
    for name in ["frozen","frozen_main"]:
        root=local/name
        if root.exists():paths.extend(p for p in root.rglob("*") if p.is_file() and p.name!=".gitattributes")
    files = {str(p.relative_to(local)):p.read_bytes() for p in paths}
    if isinstance(generated,dict):
        for name,value in generated.items():files[name]=value.encode() if isinstance(value,str) else value
    else:files["generated/variant_bridge.gd"] = generated.encode()
    manifest = {name: hashlib.sha256(raw).hexdigest() for name, raw in sorted(files.items())}
    digest = hashlib.sha256(json.dumps(manifest, sort_keys=True).encode()).hexdigest()
    path = target / ("apparatus-" + digest[:20] + ".zip")
    if not path.exists():
        temporary = path.with_suffix(".partial")
        with zipfile.ZipFile(temporary, "w", zipfile.ZIP_DEFLATED) as archive:
            for name, raw in sorted(files.items()):
                info = zipfile.ZipInfo(name, date_time=(1980,1,1,0,0,0))
                info.compress_type = zipfile.ZIP_DEFLATED
                archive.writestr(info, raw)
        temporary.replace(path)
    return {"file": path.name, "sha256": sha(path), "content_manifest_sha256": digest,
            "files": manifest, "captured_before_execution": True}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--rapier-library", type=Path, required=True)
    p.add_argument("--experimental-runtime-manifest", type=Path,
                   help="explicit future candidate identity; default remains the frozen accepted runtime")
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--counts", type=int, nargs="+", choices=list(PARTITIONS), default=[1,64,512])
    p.add_argument("--variants", nargs="+", choices=VARIANTS,
                   default=["unchanged_control","full_replace_wake","exact_diff_wake","full_replace_restore_sleep"])
    p.add_argument("--repetitions", type=int, default=3)
    p.add_argument("--settle-steps", type=int, default=600)
    p.add_argument("--after-steps", type=int, default=240)
    p.add_argument("--motion", choices=["rest","free_spin","pinned","slide"], default="rest")
    p.add_argument("--family", choices=["partitioned_solid","canonical_perforated","cargo_shift","cargo_frame"], default="partitioned_solid")
    p.add_argument("--sequence-edits",type=int,default=0,help="0 selects the single-edit control; otherwise8..32 top-edge edits")
    p.add_argument("--between-edit-steps",type=int,default=12)
    p.add_argument("--neighbor-bodies",type=int,choices=[0,1,2],default=0,help="additional source-bridge bodies resting on the subject")
    p.add_argument("--cargo-reverse",action="store_true",help="reverse the prescribed Cargo shift to test the predicted support-error sign")
    p.add_argument("--timeout", type=int, default=90)
    p.add_argument("--keep-stage", type=Path)
    args = p.parse_args()
    if args.output.exists():
        p.error("output already exists; choose a new experiment identity rather than overwrite evidence")
    if not (1 <= args.repetitions <= 20 and 0 <= args.settle_steps <= 7200 and
            1 <= args.after_steps <= 7200 and 1 <= args.timeout <= 600):
        p.error("experiment exceeds bounded repetitions, steps or timeout")
    if args.family == "canonical_perforated" and any(n not in [64,256,512] for n in args.counts):
        p.error("canonical perforated family defines64,256,512 shapes")
    if args.family in ("cargo_shift","cargo_frame"):
        expected_count=512 if args.family=="cargo_shift" else 4
        if args.counts!=[expected_count] or args.motion!="rest" or args.sequence_edits:
            p.error(f"{args.family} is a single unchanged-cover {expected_count}-shape rest publication")
    if args.cargo_reverse and args.family not in ("cargo_shift","cargo_frame"):
        p.error("cargo-reverse requires cargo_shift or cargo_frame")
    if args.sequence_edits and (not 8<=args.sequence_edits<=32 or args.family!="canonical_perforated" or args.motion!="rest"):
        p.error("repeated erosion requires8..32 edits of canonical_perforated in rest mode")
    if not 8<=args.between_edit_steps<=120:p.error("between-edit-steps must be8..120")
    if args.neighbor_bodies and args.motion not in ["rest"]:p.error("loaded contacts are a rest-mode fixture")
    if "detached_full_replace_repin" in args.variants and args.motion!="pinned":
        p.error("explicit pin reconstruction is only defined for the pinned fixture")
    if platform.system() not in ["Linux","Windows"]:
        p.error("frozen accepted artifacts support Linux/Windows x86_64 in this instrument")
    local = Path(__file__).resolve().parent
    frozen = local / "frozen"
    manifest = json.loads((frozen / "manifest.json").read_text())
    for entry in manifest["files"]:
        if sha(frozen / entry["path"]) != entry["sha256"]:
            p.error("frozen source identity mismatch: " + entry["path"])
    host = "windows" if platform.system() == "Windows" else "linux"
    provenance_path = f"godot/addons/godot-rapier2d/runtime-provenance.{host}.json"
    provenance = json.loads((frozen / provenance_path).read_text())
    runtime_classification = "accepted_repaired_runtime"
    if args.experimental_runtime_manifest:
        candidate = json.loads(args.experimental_runtime_manifest.read_text())
        if candidate.get("classification") != "experimental_runtime" or not all(
                candidate.get(key) for key in ["artifact","sha256","build_commit","source_ref","backend_api"]):
            p.error("experimental manifest needs classification,artifact,sha256,build_commit,source_ref,backend_api")
        if candidate["backend_api"] != "RapierPhysicsServer2D":
            p.error("this instrument requires the frozen bridge's RapierPhysicsServer2D interface")
        provenance = candidate
        runtime_classification = "explicit_experimental_runtime"
        provenance_path = str(args.experimental_runtime_manifest.resolve())
    library_sha = sha(args.rapier_library)
    if library_sha != provenance["sha256"]:
        p.error("Rapier artifact differs from the selected explicit provenance")
    version = subprocess.run([str(args.godot),"--version"],check=True,capture_output=True,text=True).stdout.strip()
    if version != GODOT_VERSION:
        p.error("Godot version differs from " + GODOT_VERSION)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    raw_dir = args.output.parent / (args.output.stem + "-traces")
    raw_dir.mkdir()
    generated = generate((frozen / "godot/scripts/object_shard_physics_bridge.gd").read_text())
    source_capsule = capsule(local, generated, args.output.parent)
    records = []
    payload = {"schema":"cybersand.rr002.structural.physics.sequence.v1" if args.sequence_edits else "cybersand.rr002.structural.physics.v2",
        "started_utc":dt.datetime.now(dt.timezone.utc).isoformat(), "finished_utc":None, "complete":False,
        "evidence_class":"measured_isolated_structural_apparatus", "runtime_classification":runtime_classification,
        "outage_reconstruction":True,
        "baseline_source":manifest["baseline"], "bridge_source":manifest["bridge"], "source_manifest":manifest,
        "runtime":{"godot_version":version,"godot_sha256":sha(args.godot),"rapier_sha256":library_sha,
                   "rapier_build_commit":provenance["build_commit"],"provenance_path":provenance_path,
                   "provenance":provenance,"native_extension":None},
        "source_capsule":source_capsule,
        "host":{"platform":platform.platform(),"cpu_count":os.cpu_count(),"processor":platform.processor(),
                "affinity":sorted(os.sched_getaffinity(0)) if hasattr(os,"sched_getaffinity") else None,
                "renderer":"headless","rapier_worker_control":"accepted defaults; no pool override"},
        "method":{"counts":args.counts,"variants":args.variants,"repetitions":args.repetitions,
                  "settle_steps":args.settle_steps,"after_steps":args.after_steps,"motion":args.motion,"family":args.family,
                  "sequence_edits":args.sequence_edits,"between_edit_steps":args.between_edit_steps,"neighbor_bodies":args.neighbor_bodies,
                  "cargo_reverse":args.cargo_reverse,
                  "source_parameters":"gravity156,friction0.78,bounce0,cast-shapeCCD,dt1/60; source bridge settings",
                  "step_timing":"real Rapier call and query flush measured by frozen bridge; sample readback excluded",
                  "limitations":["Isolated physics only; excludes native/cellular/main/presentation costs.",
                      "Reported contacts are capped32; they are not full solver manifold count.",
                      "Retained RIDs do not prove retained contact manifolds.",
                      "Restore-sleep is a deliberately negative historical-policy arm.",
                      "Reverse/delta/detached arms are research variants, not production qualification.",
                      "Detached mutation recreates physics body ownership/contact state; pinned mode measures actual anchor error.",
                      "Hosted runtime measurements are not owner-hardware results."]},
        "results":records,"ok":False}
    atomic_json(args.output, payload)
    with tempfile.TemporaryDirectory(prefix="rr002-structural-physics-") as directory:
        stage = Path(directory)
        shutil.copytree(frozen / "godot", stage, dirs_exist_ok=True)
        (stage / "research").mkdir()
        (stage / ".godot").mkdir()
        (stage / "research/variant_bridge.gd").write_text(generated)
        shutil.copyfile(local / "physics_probe.gd", stage / "research/physics_probe.gd")
        addon = stage / "addons/godot-rapier2d"
        (addon / "bin").mkdir()
        binary = addon / "bin" / Path(provenance["artifact"]).name
        if host == "linux":
            binary.symlink_to(args.rapier_library.resolve())
        else:
            shutil.copyfile(args.rapier_library, binary)
        (stage / ".godot/extension_list.cfg").write_text("res://addons/godot-rapier2d/godot-rapier2d.gdextension\n")
        (stage / "project.godot").write_text('''config_version=5
[application]
config/name="RR002 Structural Research Instrument"
[physics]
2d/physics_engine="Rapier2D"
[rendering]
renderer/rendering_method="gl_compatibility"
''')
        import_command = [str(args.godot),"--headless","--path",str(stage),"--import"]
        imported = subprocess.run(import_command,
                                  capture_output=True,text=True,timeout=args.timeout)
        payload["import"] = {"command":import_command,"returncode":imported.returncode,
                             "stdout":imported.stdout[-4000:],"stderr":imported.stderr[-4000:]}
        atomic_json(args.output, payload)
        if imported.returncode == 0:
            for repeat in range(args.repetitions):
                variants = args.variants if repeat % 2 == 0 else list(reversed(args.variants))
                counts = args.counts if repeat % 2 == 0 else list(reversed(args.counts))
                for count in counts:
                    before, after, dimensions = fixture(count, args.family)
                    for variant in variants:
                        identity = f"r{repeat:02d}-n{count:03d}-{variant}-{args.motion}"
                        spec = {"id":identity,"variant":variant,"before":before,"after":after,
                            "settle_steps":args.settle_steps,"after_steps":args.after_steps,"motion":args.motion,
                            "original_oracle":oracle(before,*dimensions),"changed_oracle":oracle(after,*dimensions),"erased_cell":[0,0],
                            "physical_dimensions":dimensions,"family":args.family,"dt":1/60,"native_cellular_owner":False,
                            "mass_policy":"unit occupied pixel; exact disjoint union; explicit COM/inertia",
                            "runtime_identity":{"godot_version":version,"rapier_sha256":library_sha,
                                "bridge_source":manifest["bridge"],"baseline_source":manifest["baseline"],
                                "classification":runtime_classification},
                            "apparatus_manifest_sha256":source_capsule["content_manifest_sha256"]}
                        spec["neighbor_bodies"]=args.neighbor_bodies
                        if args.family in ("cargo_shift","cargo_frame"):
                            cargo_before,cargo_after=cargo_cells(args.family)
                            if args.cargo_reverse:cargo_before,cargo_after=cargo_after,cargo_before
                            spec["original_oracle"]=oracle(before,*dimensions,extra_mass_cells=cargo_before)
                            spec["changed_oracle"]=oracle(after,*dimensions,extra_mass_cells=cargo_after)
                            spec["material_operation"]=f"{len(cargo_before)} unit-mass noncolliding Sand cargo cells move between empty structural-mask holes; no live World tick"
                            spec["cargo_direction"]="bottom_to_top" if args.cargo_reverse else "top_to_bottom"
                            spec["expected_probe_cell_hit"]=True
                        if args.neighbor_bodies:
                            neighbor=[[0,0,dimensions[0],8]]
                            spec["neighbor_rectangles"]=neighbor
                            spec["neighbor_oracle"]=oracle(neighbor,dimensions[0],8)
                        if args.sequence_edits:
                            changes=erosion_sequence(count,args.family,args.sequence_edits)
                            spec["mutations"]=[dict(change,tick=args.settle_steps+at*args.between_edit_steps,revision=at+2)
                                               for at,change in enumerate(changes)]
                            spec["total_steps"]=args.settle_steps+args.sequence_edits*args.between_edit_steps+args.after_steps
                        inp, out = stage / "input.json", stage / "output.json"
                        inp.write_text(json.dumps(spec))
                        out.unlink(missing_ok=True)
                        command = [str(args.godot),"--headless","--path",str(stage),"--script",
                                   "res://research/physics_probe.gd","--",str(inp),str(out)]
                        started = time.monotonic()
                        try:
                            done = subprocess.run(command,capture_output=True,text=True,timeout=args.timeout)
                            code, stdout, stderr, timeout = done.returncode, done.stdout, done.stderr, False
                        except subprocess.TimeoutExpired as error:
                            code, timeout = None, True
                            stdout = error.stdout.decode(errors="replace") if isinstance(error.stdout,bytes) else error.stdout or ""
                            stderr = error.stderr.decode(errors="replace") if isinstance(error.stderr,bytes) else error.stderr or ""
                        trace = json.loads(out.read_text()) if out.exists() else {}
                        archive = raw_dir / (identity + ".json.gz")
                        atomic_bytes(archive,gzip.compress(json.dumps({"spec":spec,"trace":trace,"returncode":code,
                            "timeout":timeout,"stdout":stdout,"stderr":stderr},separators=(",",":")).encode(),mtime=0))
                        records.append({"id":identity,"repeat":repeat,"initial_shapes":count,"variant":variant,
                            "returncode":code,"timeout":timeout,"elapsed_seconds":time.monotonic()-started,
                            "trace_file":str(archive.relative_to(args.output.parent)),"trace_sha256":sha(archive),
                            "summary":summarize_sequence(trace) if args.sequence_edits else summarize(trace),"stderr":stderr[-4000:]})
                        atomic_json(args.output,payload)
                        print(json.dumps({"id":identity,"ok":trace.get("ok",False),"returncode":code}),flush=True)
        if args.keep_stage:
            if args.keep_stage.exists():
                p.error("keep-stage target exists; refusing overwrite")
            shutil.copytree(stage,args.keep_stage,symlinks=True)
    payload["finished_utc"] = dt.datetime.now(dt.timezone.utc).isoformat()
    payload["complete"] = True
    payload["ok"] = bool(records) and payload["import"]["returncode"] == 0 and all(
        r["returncode"] == 0 and r["summary"].get("ok") for r in records)
    atomic_json(args.output,payload)
    print(json.dumps({"output":str(args.output),"runs":len(records),"ok":payload["ok"]}))
    return 0 if payload["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
