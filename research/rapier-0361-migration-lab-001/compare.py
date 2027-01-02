#!/usr/bin/env python3
"""Paired immutable desktop processes, retained raw logs, optional profiling."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time
import zipfile

from build import HERE, ROOT, LOCK, PLATFORM, digest, require, save

def stage(target, binary, label):
    target.mkdir(parents=True, exist_ok=False)
    for name in ("project.godot", "probe.gd", "workshop.gd", "workshop.tscn"):
        shutil.copy2(HERE / name, target / name)
    shutil.copy2(binary, target / binary.name)
    (target / "runtime-label.txt").write_text(label + " " + digest(binary)[:12] + "\n", encoding="utf-8")
    os_tag = "windows" if PLATFORM == "windows" else "linux"
    (target / "backend.gdextension").write_text(
        '[configuration]\nentry_symbol="rapier_2d_init"\ncompatibility_minimum="4.7"\nreloadable=false\n'
        f'\n[libraries]\n{os_tag}.debug.x86_64="res://{binary.name}"\n'
        f'{os_tag}.release.x86_64="res://{binary.name}"\n', encoding="utf-8")
    (target / ".godot").mkdir()
    (target / ".godot/extension_list.cfg").write_text("res://backend.gdextension\n", encoding="utf-8")
    return target

def execute(godot, project, label, workers, mode, out):
    env = os.environ.copy()
    env.pop("GODOT_RAPIER_NUM_THREADS", None)
    if workers:
        env["GODOT_RAPIER_NUM_THREADS"] = str(workers)
    cmd = [str(godot), "--headless", "--path", str(project)]
    marker = "R03_RID_PROBE " if mode == "rid" else "MIGRATION_WORKSHOP_RESULT "
    cmd += ["--script","res://probe.gd"] if mode == "rid" else ["--fixed-fps","60","--","--bench"]
    log = out / (label + ".log")
    start = time.monotonic()
    row = {"label":label,"workers_requested":workers,"mode":mode,"exit":None,"timeout":False}
    with log.open("wb") as stream:
        try:
            child = subprocess.run(cmd, cwd=out, env=env, stdout=stream, stderr=subprocess.STDOUT, timeout=600)
            row["exit"] = child.returncode
        except subprocess.TimeoutExpired:
            row["timeout"] = True
    row["elapsed_seconds"] = time.monotonic() - start
    text = log.read_text(encoding="utf-8", errors="replace")
    entries = [line.split(marker,1)[1] for line in text.splitlines() if line.startswith(marker)]
    try:
        row["report"] = json.loads(entries[0]) if len(entries) == 1 else None
    except (ValueError, TypeError):
        row["report"] = None
    row["profile_lines"] = [line for line in text.splitlines() if line.startswith("[rapier]")]
    # Upstream's log reports the resolved configured pool count, NOT participation.
    row["reported_configured_workers"] = sorted({int(n) for n in re.findall(r"\bthreads=(\d+)", "\n".join(row["profile_lines"]))})
    row["ok"] = row["exit"] == 0 and not row["timeout"] and bool(row["report"] and row["report"].get("ok"))
    row["log_sha256"] = digest(log)
    save(out / (label + ".json"), row)
    print(label, "PASS" if row["ok"] else "FAIL", flush=True)
    return row

def package_windows(godot, projects, output, receipt, vc_dir=None):
    bundle = output / "portable"
    bundle.mkdir()
    for name in LOCK["godot"]["windows"]["members"]:
        shutil.copy2(godot.parent / name, bundle / name)
    if vc_dir is not None:
        for path in vc_dir.rglob("*.dll"):
            shutil.copy2(path, bundle / path.name)
    for key, target in projects.items():
        shutil.copytree(target, bundle / key)
        for workers in ([0] if key == "control" else [0,1,2,4,6]):
            suffix = "auto" if workers == 0 else str(workers)
            launcher = bundle / f"Start-{key}-{suffix}.cmd"
            launch = '@echo off\r\nsetlocal\r\nset "GODOT_RAPIER_NUM_THREADS=' + (str(workers) if workers else "") + '"\r\n'
            launch += '"%~dp0Godot_v4.7-stable_win64.exe" --path "%~dp0' + key + '"\r\nexit /b %errorlevel%\r\n'
            launcher.write_bytes(launch.encode("ascii"))
    save(bundle / "qualification-source.json", receipt)
    # Preserve the bootstrap registry, which is required when launching without an editor.
    manifest = {p.relative_to(bundle).as_posix():digest(p) for p in bundle.rglob("*") if p.is_file()}
    save(bundle / "manifest.json", manifest)
    archive = output / "windows-experimental-unaccepted.zip"
    with zipfile.ZipFile(archive,"w",compression=zipfile.ZIP_DEFLATED,compresslevel=3) as z:
        for p in bundle.rglob("*"):
            if p.is_file():
                z.write(p,p.relative_to(bundle).as_posix())
    fresh = output / "fresh extracted evaluator"
    with zipfile.ZipFile(archive) as z:
        z.extractall(fresh)
    require(all(digest(fresh / p) == h for p,h in manifest.items()), "Extracted byte mismatch")
    extracted_godot = fresh / LOCK["godot"]["windows"]["console"]
    smoke = [execute(extracted_godot,fresh / key,"extracted-" + key,0,"rid",output)
             for key in projects]
    result = {"archive_sha256":digest(archive),"headless_extracted":smoke,
              "graphical_smoke":"not performed","physical_owner":"not performed",
              "passed":all(x["ok"] for x in smoke)}
    save(output / "extracted-smoke.json",result)
    # The ZIP is not changed after extraction.
    return result["passed"]

def main():
    p = argparse.ArgumentParser()
    p.add_argument("--build", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--vc-dir", type=Path)
    a = p.parse_args()
    build, out = a.build.resolve(), a.output.resolve()
    out.mkdir(parents=True,exist_ok=False)
    b = json.loads((build / "build-receipt.json").read_text())
    require(b["status"] == "built-not-qualified", "No source-bound build")
    source = subprocess.check_output(["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip()
    require(b["source"] == source, "Build source mismatch")
    candidate = build / b["binary"]
    require(digest(candidate) == b["binary_sha256"], "Candidate binary mismatch")
    control_spec = LOCK["control"][PLATFORM]
    control = ROOT / control_spec["path"]
    require(digest(control) == control_spec["sha256"], "Selected control identity mismatch")
    godot = Path(b["godot_binary"])
    require(digest(godot) == LOCK["godot"][PLATFORM]["members"][godot.name], "Engine drift")
    receipt = {"schema":1,"source":source,"profile":b["profile"],"platform":PLATFORM,
               "control_sha256":digest(control),"candidate_sha256":digest(candidate),
               "fixture_sha256":{n:digest(HERE / n) for n in ("project.godot","probe.gd","workshop.gd","workshop.tscn")},
               "status":"incomplete","runs":[]}
    save(out / "comparison.json",receipt)
    # Every arm uses a fresh project and process; no in-place backend replacement.
    specs = [("control",control),("candidate",candidate)]
    cases = [("control",0,"rid"),("candidate",0,"rid")]
    if b["profile"] == "ordinary":
        cases += [(arm,0,"dense") for arm in ("control","candidate","candidate","control")]
    else:
        cases += [("candidate",n,"dense") for n in (1,2,4,6,0)]
    for i,(arm,workers,mode) in enumerate(cases):
        name = f"{i:02d}-{arm}-{workers or 'auto'}-{mode}"
        target = stage(out / "projects" / name,dict(specs)[arm],arm)
        row = execute(godot,target,name,workers,mode,out)
        receipt["runs"].append(row)
        save(out / "comparison.json",receipt)
        # Retain logs and receipts; temporary runtime copies are not evidence artifacts.
        shutil.rmtree(target)
    rid = [r for r in receipt["runs"] if r["mode"] == "rid" and r["ok"]]
    if len(rid) == 2:
        receipt["rid_trace_match"] = (rid[0]["report"]["repeats"][0]["trace_sha256"] ==
                                      rid[1]["report"]["repeats"][0]["trace_sha256"])
    receipt["status"] = "observed" if all(r["ok"] for r in receipt["runs"]) else "failed"
    if b["profile"] == "profiling":
        receipt["profile_coverage"] = all(r["reported_configured_workers"] and
            (not r["workers_requested"] or r["reported_configured_workers"] == [r["workers_requested"]])
            for r in receipt["runs"] if r["mode"] == "dense")
        if not receipt["profile_coverage"]:
            receipt["status"] = "failed"
    save(out / "comparison.json",receipt)
    if PLATFORM == "windows" and b["profile"] == "ordinary" and receipt["status"] == "observed":
        projects = {k:stage(out / "projects" / ("portable-" + k),v,k) for k,v in specs}
        passed = package_windows(godot, projects, out, receipt, a.vc_dir)
        if not passed:
            receipt["status"] = "failed-extracted"
        save(out / "comparison.json",receipt)
        shutil.rmtree(out / "portable")
        shutil.rmtree(out / "fresh extracted evaluator")
        shutil.rmtree(out / "projects")
    return int(receipt["status"] != "observed")

if __name__ == "__main__":
    raise SystemExit(main())
