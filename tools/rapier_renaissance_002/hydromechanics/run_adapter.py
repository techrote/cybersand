#!/usr/bin/env python3
"""Run isolated supplementary native hydro observations with exact identities."""
from __future__ import annotations
import argparse, datetime, hashlib, json, os, pathlib, platform, shutil, subprocess, tempfile

SOURCE = "59913b22bfd2bd653718c95fc203d3cb18967d03"
LIBRARY = "1f970638adc33fcb8cd15d4d288d908d20ef6bb1f1f9b45f2c16b903c3d521dc"
RAPIER = "566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a"
HERE = pathlib.Path(__file__).resolve().parent

def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()

def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--repo", type=pathlib.Path, default=HERE.parents[2])
    ap.add_argument("--godot", type=pathlib.Path, required=True)
    ap.add_argument("--library", type=pathlib.Path, required=True)
    ap.add_argument("--rapier", type=pathlib.Path)
    ap.add_argument("--probe", type=pathlib.Path, default=HERE / "hydro_adapter_probe.gd")
    ap.add_argument("--probe-arg",action="append",default=[],help="Explicit user argument passed to the research probe after --")
    ap.add_argument("--output", type=pathlib.Path, required=True)
    ap.add_argument("--timeout", type=int, default=180)
    args = ap.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    def git(path: str) -> bytes:
        return subprocess.check_output(["git", "show", f"{SOURCE}:{path}"], cwd=args.repo)
    lib_hash = sha(args.library.read_bytes())
    if lib_hash != LIBRARY:
        raise SystemExit("Refusing an unrecorded diagnostic native library")
    ledger_bytes = git("docs/audits/2026-11-30-pixelboats-001/development-native-inputs.json")
    ledger = json.loads(ledger_bytes)
    inputs = {path: {"recorded": expected, "actual": sha(git(path))} for path, expected in ledger["files"].items()}
    mismatches = [path for path, value in inputs.items() if value["recorded"] != value["actual"]]
    if mismatches:
        raise SystemExit("Source manifest mismatch: " + repr(mismatches))
    probe = args.probe.resolve()
    snapshots = {"adapter-probe.gd":probe.read_bytes(), "adapter-runner.py":pathlib.Path(__file__).read_bytes(),
        "adapter-common.gd":(HERE / "hydro_adapter_probe.gd").read_bytes()}
    for name, data in snapshots.items(): (out / name).write_bytes(data)
    meta = {"schema":"rr002.native-adapter-run.v2", "classification":"accepted Rapier plus supplementary diagnostic native" if args.rapier else "supplementary diagnostic native runtime; no Rapier",
        "source_commit":SOURCE, "source_input_checks":inputs, "source_input_count":len(inputs), "source_mismatches":mismatches,
        "ledger_sha256":sha(ledger_bytes), "native_sha256":lib_hash, "godot_sha256":sha(args.godot.read_bytes()),
        "godot_version":subprocess.check_output([str(args.godot),"--version"], text=True).strip(),
        "probe_sha256":sha(snapshots["adapter-probe.gd"]), "runner_sha256":sha(snapshots["adapter-runner.py"]),
        "snapshot_sha256":{name:sha(data) for name,data in snapshots.items()},"probe_arguments":args.probe_arg,
        "host":platform.platform(),"machine":platform.machine(),"cpu_affinity":sorted(os.sched_getaffinity(0)) if hasattr(os,"sched_getaffinity") else None,
        "started_utc":datetime.datetime.now(datetime.timezone.utc).isoformat(),"owner_hardware":False,
        "runtime_qualification":"Toolchain drift diagnostic donor; source-manifest match is not reproduced-build qualification"}
    with tempfile.TemporaryDirectory(prefix="rr002-hydro-adapter-") as temp:
        project = pathlib.Path(temp)
        addon = project / "addons/cybersand_native"
        (addon / "bin").mkdir(parents=True)
        (addon / "cybersand_native.gdextension").write_bytes(git("godot/addons/cybersand_native/cybersand_native.gdextension"))
        shutil.copy2(args.library, addon / "bin/libcybersand_native.linux.x86_64.so")
        (project / "transport_profiles.gd").write_bytes(git("godot/scripts/transport_profiles.gd"))
        (project / "probe.gd").write_bytes(snapshots["adapter-probe.gd"])
        (project / "adapter_common.gd").write_bytes(snapshots["adapter-common.gd"])
        project_text = 'config_version=5\n[application]\nconfig/name="RR002 native adapter research"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n'
        extensions = ["res://addons/cybersand_native/cybersand_native.gdextension"]
        if args.rapier:
            rapier_hash = sha(args.rapier.read_bytes())
            if rapier_hash != RAPIER: raise SystemExit("Refusing an unrecorded Rapier library")
            meta["rapier_sha256"] = rapier_hash
            rapier_addon = project / "addons/godot-rapier2d"
            (rapier_addon / "bin").mkdir(parents=True)
            (rapier_addon / "godot-rapier2d.gdextension").write_bytes(git("godot/addons/godot-rapier2d/godot-rapier2d.gdextension"))
            shutil.copy2(args.rapier, rapier_addon / "bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")
            extensions.append("res://addons/godot-rapier2d/godot-rapier2d.gdextension")
            project_text += '[physics]\n2d/physics_engine="Rapier2D"\n2d/default_gravity=156.0\n2d/default_linear_damp=0.0\n2d/default_angular_damp=0.0\n'
        (project / "project.godot").write_text(project_text)
        (project / ".godot").mkdir()
        (project / ".godot/extension_list.cfg").write_text("\n".join(extensions)+"\n")
        command = [str(args.godot), "--headless", "--path", str(project), "--script", "res://probe.gd"]
        if args.probe_arg: command += ["--",*args.probe_arg]
        meta["command"] = command
        try:
            completed = subprocess.run(command,capture_output=True,text=True,timeout=args.timeout)
            stdout,stderr,code = completed.stdout,completed.stderr,completed.returncode
        except subprocess.TimeoutExpired as error:
            stdout = error.stdout.decode() if isinstance(error.stdout,bytes) else error.stdout or ""
            stderr = error.stderr.decode() if isinstance(error.stderr,bytes) else error.stderr or ""
            code = 124
            meta["timeout"] = True
    rows,terminal,diagnostics = [],{},[]
    for line in stdout.splitlines():
        if line.startswith("RR002_RESULT "): rows.append(json.loads(line.removeprefix("RR002_RESULT ")))
        elif line.startswith("RR002_TERMINAL "): terminal = json.loads(line.removeprefix("RR002_TERMINAL "))
        else: diagnostics.append(line)
    (out / "adapter-results.jsonl").write_text("".join(json.dumps(row,sort_keys=True)+"\n" for row in rows))
    (out / "adapter-diagnostics.txt").write_text("\n".join(diagnostics)+"\n"+stderr)
    meta.update({"return_code":code,"result_count":len(rows),"terminal":terminal,"finished_utc":datetime.datetime.now(datetime.timezone.utc).isoformat()})
    meta["passed"] = code==0 and terminal.get("failures",1)==0 and len(rows)==terminal.get("fixtures",-1)
    (out / "adapter-metadata.json").write_text(json.dumps(meta,indent=2,sort_keys=True)+"\n")
    print(json.dumps({k:meta[k] for k in ["passed","return_code","result_count","terminal","native_sha256","source_input_count"]}))
    return 0 if meta["passed"] else 1

if __name__ == "__main__":
    raise SystemExit(main())
