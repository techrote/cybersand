#!/usr/bin/env python3
"""Compile a geometry lifetime witness in the exact already-built addon graph."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import shutil

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--workspace", type=Path, required=True)
    p.add_argument("--backend", type=Path, required=True)
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--target-cache", type=Path)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    source = args.workspace.resolve() / "addon"
    crate = args.workspace.resolve() / "rapier2d"
    backend, godot, output = (x.resolve() for x in (args.backend, args.godot, args.output))
    target = args.target_cache.resolve() if args.target_cache else source / "target"
    output.mkdir(parents=True, exist_ok=False)
    manifest = json.loads((backend / "rapier-build.json").read_text())
    lock = manifest["build_inputs"]
    report = {"schema": "rapier-core-lifetime-execution/v1", "ok": False,
              "build_source": manifest["source_sha"], "build_tree": manifest["source_tree"],
              "build_manifest_sha256": sha(backend / "rapier-build.json"),
              "apparatus_source": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
              "apparatus_sha256": {name: sha(HERE / name) for name in ("core_lifetime.py", "core_lifetime_probe.rs")},
              "scope": "Exact selected raw core and addon dependency graph. Standalone executable; not actual Godot execution or process memory reclamation evidence."}
    try:
        for name, expected in report["apparatus_sha256"].items():
            relative = str((HERE / name).relative_to(ROOT)).replace(os.sep, "/")
            committed = subprocess.check_output(["git", "show", "HEAD:" + relative], cwd=ROOT)
            if hashlib.sha256(committed).hexdigest() != expected:
                raise ValueError("Uncommitted lifetime apparatus: " + name)
        report["apparatus_committed"] = True
        for name in report["apparatus_sha256"]:
            shutil.copy2(HERE / name, output / name)
        if (lock["crate_version"] != "0.35.1" or lock["addon_tag"] != "v0.35.2" or
            manifest["join_regression_exit"] != 0 or manifest["core_probe_exit"] != 0 or
            sha(godot) != manifest["godot_sha256"] or sha(source / "Cargo.lock") != manifest["resolved_cargo_lock_sha256"]):
            raise ValueError("Selected build identity mismatch")
        for mapping in ("production_addon_result_sha256", "boundary_addon_result_sha256"):
            for path, expected in manifest[mapping].items():
                if sha(source / path) != expected:
                    raise ValueError("Built addon source differs: " + path)
        for path, expected in manifest["boundary_core_result_sha256"].items():
            if sha(crate / path) != expected:
                raise ValueError("Built selected core source differs: " + path)
        experimental = manifest.get("experimental_translated_ccd")
        if experimental is not None:
            if (manifest["variant"] != "experimental-translated-ccd"
                    or experimental["status"] != "EXPERIMENTAL_NOT_ADOPTED"):
                raise ValueError("Undeclared experimental core")
            for path, expected in experimental["core_result_sha256"].items():
                if sha(crate / path) != expected:
                    raise ValueError("Built experimental core source differs: " + path)
            report["experimental_translated_ccd"] = experimental
        if sha(crate / "src/pipeline/physics_pipeline/mod.rs") != manifest["join_source_sha256"]:
            raise ValueError("Cooperative join source differs")
        compiler = subprocess.check_output(["rustc", "+" + lock["rust_toolchain"], "-Vv"], text=True)
        if compiler != manifest["rustc"]:
            raise ValueError("Compiler differs from selected runtime build")
        runtime = target / "release" / ("godot_rapier.dll" if os.name == "nt" else "libgodot_rapier.so")
        runtime_before = sha(runtime)
        manifest_name = ("libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if os.name == "nt"
                         else "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")
        if runtime_before != manifest["artifacts"][manifest_name] or sha(backend / manifest_name) != runtime_before:
            raise ValueError("Built target library differs from original backend artifact")
        example = source / "examples/cybersand_geometry_lifetime_probe.rs"
        example.parent.mkdir(exist_ok=True)
        shutil.copy2(HERE / "core_lifetime_probe.rs", example)
        env = os.environ.copy()
        env.update(lock["release_overrides"])
        env.update(GDRUST_GODOT_BIN=str(godot), CARGO_BUILD_JOBS="2", CARGO_TARGET_DIR=str(target))
        command = ["cargo", "+" + lock["rust_toolchain"], "run", "--locked", "--release", "--features",
                   ",".join(lock["features"]), "--example", "cybersand_geometry_lifetime_probe", "--", str(output / "result.json")]
        report["command"] = command
        with (output / "execution.log").open("wb") as log:
            done = subprocess.run(command, cwd=source, env=env, stdout=log, stderr=subprocess.STDOUT, timeout=600)
        report["returncode"] = done.returncode
        raw = json.loads((output / "result.json").read_text())
        if done.returncode != 0 or not raw["ok"] or len(raw["rows"]) != 12:
            raise ValueError("Core lifetime witness failed or incomplete")
        for population in (32, 128, 256):
            for held in (False, True):
                rows = [r for r in raw["rows"] if r["population"] == population and r["hold_owner_control"] is held]
                if len(rows) != 2 or any(r["retained_owner_detected"] is not held or
                        r["final_body_rows"] != 0 or r["final_collider_rows"] != 0 or
                        r["final_geometry_strong_counts"] != [0, 0, 0, 0, 0] for r in rows):
                    raise ValueError("Core lifetime control or exact retirement census failed")
        if sha(runtime) != runtime_before or sha(source / "Cargo.lock") != manifest["resolved_cargo_lock_sha256"]:
            raise ValueError("Probe changed the built runtime or dependency graph")
        executable = target / "release/examples" / ("cybersand_geometry_lifetime_probe.exe" if os.name == "nt" else "cybersand_geometry_lifetime_probe")
        # Preserve the actual executable alongside its result so an independent
        # archive reader can verify the identity, not only trust a claimed hash.
        shutil.copy2(executable, output / executable.name)
        report.update(ok=True, executable_sha256=sha(executable), result_sha256=sha(output / "result.json"),
                      execution_log_sha256=sha(output / "execution.log"), runtime_sha256=runtime_before,
                      world_lifetimes=len(raw["rows"]), held_owner_controls=sum(r["hold_owner_control"] for r in raw["rows"]))
    except (Exception, SystemExit) as error:
        report["error"] = f"{type(error).__name__}: {error}"
        print(report["error"], flush=True)
    finally:
        (output / "receipt.json").write_text(json.dumps(report, indent=2) + "\n")
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
