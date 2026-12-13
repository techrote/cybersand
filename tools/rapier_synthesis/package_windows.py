#!/usr/bin/env python3
"""Build a verified Draft/HOLD Windows physics workshop using retained helpers."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import zipfile
import package_artifact_review as artifact

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "tools"), str(ROOT / "tools/ci")]
import package_explore001_candidate as desktop
from package_wave_flow_candidate import omit_regenerated_imports
from run_windows_godot_regressions import prepare_godot, verify_retained_runtime


def sha(path):
    with Path(path).open("rb") as stream: return hashlib.file_digest(stream, "sha256").hexdigest()


def inventory(root):
    return {path.relative_to(root).as_posix(): sha(path) for path in sorted(root.rglob("*"))
            if path.is_file() and path.relative_to(root).as_posix() not in artifact.METADATA and ".godot" not in path.parts}


def clean_generated_products(output, baseline):
    observed = inventory(output)
    if any(observed.get(path) != digest for path, digest in baseline.items()):
        raise ValueError("Packaged immutable input changed during smoke")
    generated = {}
    for path, digest in observed.items():
        if path not in baseline:
            if not path.startswith("godot/") or not path.endswith((".uid", ".import")):
                raise ValueError("Unexpected packaged smoke product: " + path)
            generated[path] = digest
            (output / path).unlink()
    shutil.rmtree(output / "godot/.godot", ignore_errors=True)
    return generated


def checked(command, log, marker=None, timeout=180):
    from qualify import terminal_report
    row = {"command": command, "timeout_seconds": timeout, "ok": False}
    try:
        result = subprocess.run(command, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
        log.write_bytes(result.stdout)
        row["returncode"] = result.returncode
        text = result.stdout.decode("utf-8", errors="replace")
        if result.returncode or re.search(r"^\s*(SCRIPT ERROR:|ERROR:|FATAL:)", text, re.M):
            raise ValueError("Packaged execution returned failure or runtime diagnostics")
        if marker: row["terminal_report"] = terminal_report(text, marker)
        row["ok"] = True
    except subprocess.TimeoutExpired as error:
        log.write_bytes(error.output or b"")
        row.update(timed_out=True, error="Packaged process exhausted its bounded timeout")
    except ValueError as error:
        row["error"] = str(error)
    row["log_sha256"] = sha(log)
    log.with_suffix(".process.json").write_text(json.dumps(row, indent=2) + "\n", encoding="utf-8")
    if not row["ok"]: raise RuntimeError("Packaged execution failed; retained " + str(log))
    return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--qualification", type=Path, required=True)
    parser.add_argument("--engine-notices", type=Path, required=True)
    parser.add_argument("--vc-runtime", type=Path, required=True)
    parser.add_argument("--scene", default="res://rapier_synthesis.tscn", help="committed res:// synthesis scene")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--zip", type=Path, required=True)
    args = parser.parse_args()
    if os.name != "nt": raise RuntimeError("Windows package must be assembled and smoked on Windows")
    if not re.fullmatch(r"res://[A-Za-z0-9_/.-]+\.tscn", args.scene) or ".." in args.scene.split("/"):
        raise ValueError("Expected an ordinary committed project scene")
    scene = "godot/" + args.scene.removeprefix("res://")
    source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    qualification = json.loads(args.qualification.read_text())
    if (not qualification.get("ok") or not qualification.get("complete")
            or qualification.get("scope") != "committed-source"
            or qualification["custody"]["head"] != source
            or not qualification["custody"]["clean_against_head"]
            or scene not in qualification["custody"]["sha256"]):
        raise ValueError("A passing exact-source Windows qualification including the scene is required")
    if not qualification["source"]["host"]["platform"].startswith("Windows"):
        raise ValueError("Linux execution cannot qualify the Windows package")
    from qualify import source_custody
    current = source_custody(True)
    if current["sha256"] != qualification["custody_after"]["sha256"]:
        raise ValueError("Source changed after qualification")
    helpers = ["tools/package_explore001_candidate.py", "tools/package_wave_flow_candidate.py",
               "tools/pubpres_final/prepare_windows_dependencies.ps1"]
    if subprocess.check_output(["git", "diff", "--name-only", "HEAD", "--", *helpers], cwd=ROOT):
        raise ValueError("Package dependency helper differs from HEAD")
    runtime = verify_retained_runtime(ROOT)
    console, engine = prepare_godot(args.godot_archive.resolve())
    gui = console.with_name(console.name.replace("_console.exe", ".exe"))
    if sha(console) != qualification["source"]["engine"]["sha256"]:
        raise ValueError("Packaged engine differs from the qualified engine")
    output = args.output.resolve()
    archive = args.zip.resolve()
    if output.exists() or archive.exists(): raise ValueError("Preserve package evidence: output paths must be new")
    desktop.verify_vc_runtime(args.vc_runtime)
    for name in ["LICENSE.txt", "COPYRIGHT.txt"]:
        if not (args.engine_notices / name).is_file(): raise ValueError("Missing Godot redistribution notice " + name)
    names = ["godot", "tools/rapier_synthesis", "docs/architecture/rapier-owned-physics-sessions.md",
             "docs/research/rapier-renaissance-synthesis-001", "third_party/godot-runtime.lock.json",
             "third_party/native-toolchain.lock.json", "third_party/rapier-bvh-build.lock.json",
             "third_party/patches/rapier-0.35.1-cooperative-bvh-join.patch", "THIRD_PARTY_NOTICES.md", "LICENSE_STATUS.md"]
    output.mkdir(parents=True)
    desktop.stage_project_archive(desktop.committed_archive(names, root=ROOT), None, output, root=ROOT)
    omitted = omit_regenerated_imports(output)
    for file in [console, gui]: shutil.copyfile(file, output / file.name)
    for name in ["LICENSE.txt", "COPYRIGHT.txt"]:
        shutil.copyfile(args.engine_notices / name, output / ("Godot-" + name))
    vc_sha = desktop.stage_vc_runtime(args.vc_runtime, output)
    shutil.copyfile(args.qualification, output / "hosted-qualification.json")
    (output / "READ-ME.md").write_text("""# CyberSand physics workshop

**Draft/HOLD — owner evaluation required.** Extract the entire ZIP into a new directory, then double-click **Open Physics Workshop.cmd**. The launcher verifies the manifest and shipped file hashes, imports this packaged project, and opens the workshop at 1920×1080 with the compatibility renderer. This physics evaluator is silent. No checkout, developer console or installed Godot is needed. Keep both manifest files with the package; an integrity refusal identifies the missing or changed file before starting Godot.

The physical target is Windows 11, Ryzen 5 5600X and TITAN RTX. Hosted qualification does not establish owner GPU acceptance. The source identity is **""" + source + """**.

## Evaluate six specimens

Use the specimen selector at the top of the workshop. Let each case reach at least **180 physics steps**, inspect its behavior, add an optional observation in the notes field, and press **Record PASS** or **Record FAIL**. FAIL is available immediately; PASS also requires no diagnostic failure and the case-specific action below. Every record includes the specimen, source/package identity, runtime, counters and timing diagnostics.

| Specimen | What to observe and try |
| --- | --- |
| Bodies + sand | Watch coherent bodies meet native sand. Try 32 then 256 bodies; use Launch bodies, Pause and Single step. |
| Terrain removal | Press Remove support. The left body should fall while the right body stays supported. This action is required before PASS. |
| Coherent fragments | Let the 64-body pile settle, then launch it. Look for jitter, tunnelling, disappearing bodies or motion that never settles. |
| Articulated mechanism | Watch eight pinned links hang from a fixed anchor. Look for stretching or broken attachment. |
| Vehicle proxy | Watch the hull and two pinned wheels cross native terrain. Check attachment and smooth motion. This is a physics proxy, not a completed vehicle programme. |
| Breakup proxy | Press Release joints. Detached bodies should preserve their motion and collide with terrain. This action is required before PASS. |

## Lifecycle and reports

Use Sleep/Wake, Pause/Single step and Replace World while observing the diagnostics. Replacement should restart the selected specimen cleanly and retire the previous generation. Repeat replacement several times. Press **Open reports** to open the folder containing saved JSON observations; this uses the built-in UI and requires no developer tools. Retain a FAIL report and its notes when behavior is unexpected.

Test **Return to launcher** or **F2**, then close the application window. Reopen this CMD to return directly to the physics workshop. Check that scene transition and process exit finish cleanly. Record any visible error, freeze or process that remains running in your evaluation notes. PASS/FAIL records are individual observations and do not automatically promote this Draft/HOLD candidate.

Architecture and workload reports are under docs/. The separate hosted qualification and artifact-review receipts describe the exact automation performed; they do not substitute for this physical evaluation.
""", encoding="utf-8")
    artifact.write_launchers(output, source, console.name, args.scene)
    baseline = inventory(output)
    smoke_dir = archive.parent / (archive.stem + "-smoke")
    smoke_dir.mkdir(parents=True, exist_ok=False)
    base = [str(output / console.name), "--headless", "--audio-driver", "Dummy", "--path", str(output / "godot")]
    smoke = [checked(base + ["--editor", "--quit"], smoke_dir / "import.log"),
             checked(base + ["--script", "res://tests/test_rapier_owned_session.gd"], smoke_dir / "owned-session.log", "RAPIER_OWNED_SESSION_TEST "),
             checked(base + ["--script", "res://tests/test_rapier_synthesis_evaluator.gd"], smoke_dir / "evaluator.log", "RAPIER_SYNTHESIS_EVALUATOR_TEST ")]
    generated = clean_generated_products(output, baseline)
    manifest = {"schema": "cybersand-rapier-synthesis-windows-package/v1", "source_commit": source,
                "disposition": "Draft/HOLD", "owner_physical_acceptance": False, "scene": args.scene,
                "engine": engine, "runtime": runtime, "vc_runtime_sha256": vc_sha,
                "qualification_sha256": sha(args.qualification), "packaged_smoke": smoke,
                "package_helper_sha256": {name: sha(ROOT / name) for name in helpers},
                "omitted_regenerated_imports_sha256": omitted, "removed_generated_smoke_products": generated,
                "files_sha256": inventory(output)}
    artifact.write_manifest(output, manifest)
    # Exercise the same CMD and manifest-verifying PowerShell entry point that
    # the owner receives. The watchdog owns its entire Windows process tree.
    from qualify import execute
    launcher_command = artifact.launch_command(output)
    launcher_receipt = execute("owner-launcher", launcher_command, smoke_dir, 240, "RAPIER_SYNTHESIS_WORKSHOP_SMOKE")
    if launcher_receipt["status"] != "pass": raise RuntimeError("Actual package launcher smoke failed")
    launcher_generated = clean_generated_products(output, manifest["files_sha256"])
    manifest.update(owner_launcher_smoke=launcher_receipt, removed_launcher_products=launcher_generated,
                    files_sha256=inventory(output))
    artifact.write_manifest(output, manifest)
    archive.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as bundle:
        for path in sorted(output.rglob("*")):
            if path.is_file(): bundle.write(path, path.relative_to(output).as_posix())
    with zipfile.ZipFile(archive) as bundle:
        if bundle.testzip() is not None: raise ValueError("Package ZIP integrity failure")
        for path, digest in manifest["files_sha256"].items():
            if hashlib.sha256(bundle.read(path)).hexdigest() != digest:
                raise ValueError("Package ZIP readback differs: " + path)
        for name in artifact.METADATA:
            if hashlib.sha256(bundle.read(name)).hexdigest() != sha(output / name):
                raise ValueError("Sealed metadata ZIP readback differs: " + name)
    artifact_review = artifact.review(archive, output, manifest, gui.name, smoke_dir, clean_generated_products)
    receipt = {"source": source, "zip": archive.name, "bytes": archive.stat().st_size, "sha256": sha(archive),
               "manifest_sha256": sha(output / "physics-package.json"), "ok": True, "owner_physical_acceptance": False,
               "fresh_artifact_review_sha256": sha(smoke_dir / "fresh-artifact-review.json"),
               "graphical_smoke_qualified": artifact_review["graphical"]["qualified"],
               "default_owner_launch_qualified": artifact_review["default_owner"]["qualified"],
               "graphical_scope": artifact_review["graphical_scope"]}
    archive.with_suffix(".json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(receipt))


if __name__ == "__main__": main()

