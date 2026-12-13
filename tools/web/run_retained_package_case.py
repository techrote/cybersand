#!/usr/bin/env python3
"""Qualify one immutable application with an independently identified UI harness.

Use this only when the application package is unchanged and the browser scenario
has a separate revision. The original same-source campaign remains authoritative
for its own attempts; this runner neither replaces nor relabels those results.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from package_web import verify_export


def git(*args: str) -> str:
    return subprocess.check_output(["git", "-C", str(ROOT), *args],
                                   text=True, timeout=30).strip()


def sha256(path: Path) -> str:
    value = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            value.update(chunk)
    return value.hexdigest()


def external_preview_identity(path: Path, application: Path) -> dict:
    """Bind an optional transport to this harness, independently of its application."""
    if not path.is_absolute():
        raise ValueError("External Windows preview must be an absolute path")
    path = path.resolve(strict=True)
    if not path.is_file() or path.suffix.lower() != ".ps1":
        raise ValueError("External Windows preview must be an existing PowerShell file")
    if path.is_relative_to(application.resolve()):
        raise ValueError("External Windows preview must be outside the sealed application")
    relative = path.relative_to(ROOT.resolve()).as_posix()
    commit = git("rev-parse", "HEAD")
    # Honor the repository's explicit eol=crlf checkout policy while retaining
    # the actual executed bytes' SHA256 as a separate before/after identity.
    committed_blob = git("rev-parse", commit + ":" + relative)
    if git("hash-object", "--path=" + relative, str(path)) != committed_blob:
        raise ValueError("External Windows preview differs from its committed harness source")
    return {"path": str(path), "sha256": sha256(path), "source_commit": commit,
            "source_tree": git("rev-parse", commit + "^{tree}"), "source_path": relative}


def preview_transport_matches(requested: dict | None, observed: dict | None,
                              application: Path, browser_output: Path) -> bool:
    if requested is None:
        return True
    if not isinstance(observed, dict):
        return False
    evidence = observed.get("external_script_evidence")
    if (not isinstance(evidence, dict)
            or evidence.get("path") != "external-preview/Start-WebPreview.ps1"
            or evidence.get("sha256") != requested["sha256"]):
        return False
    retained_script = (browser_output / evidence["path"]).resolve(strict=True)
    if (not retained_script.is_relative_to(browser_output.resolve())
            or not retained_script.is_file() or sha256(retained_script) != requested["sha256"]):
        return False
    return (observed.get("kind") == "external-windows-powershell"
            and observed.get("external_script") == requested
            and observed.get("external_script_unchanged") is True
            and observed.get("sealed_snapshot_unchanged") is True
            and external_preview_identity(Path(requested["path"]), application) == requested)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--expected-commit", required=True)
    parser.add_argument("--expected-tree", required=True)
    parser.add_argument("--expected-profile", choices=("compat", "threaded"), required=True)
    parser.add_argument("--browser", choices=("chromium", "firefox"), required=True)
    parser.add_argument("--chromium-graphics", choices=("swiftshader", "platform-default"),
                        default="swiftshader", help="Explicit Chromium graphics request; actual renderer is observed separately")
    parser.add_argument("--scenario", required=True)
    parser.add_argument("--presentation", choices=("reference", "desktop-angle-experimental"),
                        default="reference")
    parser.add_argument("--headed", action="store_true")
    parser.add_argument("--windows-preview", action="store_true")
    parser.add_argument("--windows-preview-script", type=Path,
                        help="Optional committed external PowerShell transport; sealed application remains unchanged")
    parser.add_argument("--skip-core-interaction", action="store_true")
    parser.add_argument("--timeout-seconds", type=int, default=1200)
    args = parser.parse_args()
    if args.windows_preview_script is not None and not args.windows_preview:
        parser.error("--windows-preview-script requires --windows-preview")
    if args.chromium_graphics != "swiftshader" and args.browser != "chromium":
        parser.error("--chromium-graphics platform-default requires Chromium")
    if not 30 <= args.timeout_seconds <= 1800:
        parser.error("The case budget must remain within the original wrapper's bounds")
    for value in (args.expected_commit, args.expected_tree):
        if len(value) != 40 or any(letter not in "0123456789abcdef" for letter in value):
            parser.error("Expected source identities must be full lowercase Git SHA-1 values")
    if git("status", "--porcelain", "--untracked-files=no"):
        raise ValueError("Independent qualification requires a clean committed harness")
    directory = args.directory.resolve()
    preview_script = external_preview_identity(args.windows_preview_script, directory) if args.windows_preview_script else None
    identity = verify_export(directory)
    if (identity["source_commit"] != args.expected_commit
            or identity["source_tree"] != args.expected_tree
            or identity["profile"] != args.expected_profile
            or identity.get("has_local_changes") is not False):
        raise ValueError("The sealed application is not the requested clean source")
    editor = identity.get("editor_runtime", {})
    native = identity.get("water_runtime", {})
    native_inputs = native.get("native_inputs")
    if (editor.get("kind") != "source-built-linux-editor-extension"
            or editor.get("source_commit") != args.expected_commit
            or editor.get("source_tree") != args.expected_tree
            or native.get("compiled_source_commit") != args.expected_commit
            or not isinstance(native_inputs, dict) or not native_inputs
            or editor.get("native_inputs") != native_inputs):
        raise ValueError("The retained package lacks its matched source-built editor receipt")
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    tracked = git("ls-files", "--", "tools/web", "tools/web_browser_smoke.py",
                  "tools/package_web.py", "tools/build_web.py", "tools/serve_web.py",
                  ".github/workflows/web-retained-package-post976.yml").splitlines()
    harness_files = {name: sha256(ROOT / name) for name in tracked}
    receipt = {
        "schema": "cybersand-retained-package-case-v1",
        "application": {"source_commit": args.expected_commit, "source_tree": args.expected_tree,
                        "profile": identity["profile"], "build_info": identity},
        "harness": {"source_commit": git("rev-parse", "HEAD"),
                    "source_tree": git("rev-parse", "HEAD^{tree}"),
                    "tracked_input_sha256": harness_files, "has_local_changes": False},
        "browser": args.browser, "scenario": args.scenario,
        "presentation_requested": args.presentation,
        "chromium_graphics_requested": args.chromium_graphics if args.browser == "chromium" else None,
        "preview_transport_requested": preview_script,
        "preview_transport_source_blob": git("rev-parse", "HEAD:" + preview_script["source_path"]) if preview_script else None,
        "status": "running", "qualification_pass": False,
        "scope": "This named case only. Original source-bound failures remain separate. "
                 "The immutable application is not relabelled to this harness revision.",
        "run_id": os.environ.get("GITHUB_RUN_ID"),
        "producer_run_id": os.environ.get("PACKAGE_RUN"),
        "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
    }
    receipt_path = output / "case.json"

    def save() -> None:
        receipt_path.write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")

    save()
    command = [sys.executable, str(ROOT / "tools/web_browser_smoke.py"),
               "--directory", str(directory), "--output", str(output / "browser"),
               "--browser", args.browser, "--scenario", args.scenario,
               "--presentation", args.presentation, "--chromium-graphics", args.chromium_graphics,
               "--skip-native-probe",
               "--timeout-seconds", str(args.timeout_seconds),
               "--observation-note", "Retained immutable application, independently identified UI harness; "
               "shared hosted hardware, not owner TITAN RTX evidence"]
    for flag in ("headed", "windows_preview", "skip_core_interaction"):
        if getattr(args, flag):
            command.append("--" + flag.replace("_", "-"))
    if preview_script:
        command += ["--windows-preview-script", preview_script["path"]]
    receipt["command"] = command
    save()
    started = time.monotonic()
    log_path = output / "case.log"
    try:
        with log_path.open("w", encoding="utf-8") as log:
            process = subprocess.Popen(command, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT,
                                       start_new_session=os.name != "nt")
            try:
                code = process.wait(timeout=args.timeout_seconds + 120)
            except subprocess.TimeoutExpired:
                if os.name == "nt":
                    subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"],
                                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                   timeout=20, check=False)
                else:
                    os.killpg(process.pid, signal.SIGTERM)
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    if os.name != "nt":
                        os.killpg(process.pid, signal.SIGKILL)
                    else:
                        process.kill()
                    process.wait(timeout=5)
                code = 124
        receipt["exit_code"] = code
        report_path = output / "browser/report.json"
        report = json.loads(report_path.read_text(encoding="utf-8")) if report_path.exists() else {}
        receipt["report_sha256"] = sha256(report_path) if report_path.exists() else None
        receipt["report_status"] = report.get("status", "no-report")
        receipt["application_identity_matches"] = report.get("build_info") == identity
        receipt["presentation_matches"] = report.get("presentation_requested") == args.presentation
        receipt["chromium_graphics_matches"] = report.get("chromium_graphics_requested") == receipt["chromium_graphics_requested"]
        receipt["graphics_observed"] = [{"label": item.get("label"), "elapsed_ms": item.get("elapsed_ms"),
                                          "renderer": item.get("browser", {}).get("renderer"),
                                          "vendor": item.get("browser", {}).get("vendor")}
                                         for item in report.get("observations", []) if isinstance(item, dict)]
        receipt["graphics_observation_scope"] = "WebGL renderer/vendor readback, separate from the requested mode; absent readback does not establish a backend or hardware acceleration."
        receipt["preview_transport"] = report.get("preview_transport")
        receipt["preview_transport_matches"] = preview_transport_matches(preview_script, report.get("preview_transport"), directory, output / "browser")
        receipt["http_non_success_responses"] = report.get("http_non_success_responses", [])
        receipt["http_response_scope"] = report.get("http_response_scope")
        receipt["failed_checks"] = [item for item in report.get("checks", [])
                                    if isinstance(item, dict) and item.get("ok") is False]
        receipt["failure"] = report.get("failure")
        receipt["checks_completed"] = len(report.get("checks", []))
        receipt["unchanged_application_after_case"] = verify_export(directory) == identity
        passed = (code == 0 and report.get("status") == "passed"
                  and receipt["application_identity_matches"] and receipt["presentation_matches"]
                  and receipt["chromium_graphics_matches"] and receipt["unchanged_application_after_case"]
                  and receipt["preview_transport_matches"]
                  and receipt["checks_completed"] > 0 and not receipt["failed_checks"])
        receipt["status"] = "passed" if passed else "failed"
        receipt["qualification_pass"] = passed
    except (subprocess.SubprocessError, OSError, ValueError, KeyError) as error:
        receipt["status"] = "failed"
        receipt["error"] = str(error)
    finally:
        receipt["elapsed_seconds"] = round(time.monotonic() - started, 3)
        receipt["log_sha256"] = sha256(log_path) if log_path.exists() else None
        receipt["screenshots"] = [{"file": str(path.relative_to(output)), "sha256": sha256(path)}
                                   for path in sorted((output / "browser").glob("**/*.png"))]
        save()
    print("WEB_RETAINED_PACKAGE_CASE " + json.dumps({key: receipt.get(key) for key in
          ("status", "browser", "scenario", "presentation_requested", "chromium_graphics_requested", "qualification_pass",
           "exit_code", "failure", "error", "elapsed_seconds")}), flush=True)
    if receipt["status"] != "passed" and log_path.exists():
        print(log_path.read_text(encoding="utf-8", errors="replace")[-12000:], flush=True)
    return 0 if receipt["qualification_pass"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
