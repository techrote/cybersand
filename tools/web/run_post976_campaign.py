#!/usr/bin/env python3
"""Run independent post-976 browser cases against one sealed, exact-source export."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from build_web import native_inputs
from web.payload_integrity import verify_payload

GROUPS = {
    "startup": [("workbench", [])],
    "core": [("workbench", []), ("catalogue", []), ("browser-shell", []), ("plain-host", [])],
    "persistence": [("persistence", []), ("persistent-backup", []), ("persistence-adversarial", [])],
    # Current cellular-only exports qualify supported authoring separately from
    # the retained physical/parity population. Core remains its own required group.
    "cellular-features": [("cellular-art", ["--skip-core-interaction"]),
                          ("cellular-generator", ["--skip-core-interaction"]),
                          ("cellular-materials", ["--skip-core-interaction"]),
                          ("cellular-strata", ["--skip-core-interaction"])],
    # Historical full capabilities remain explicit and keep every original check.
    "features": [("tools", ["--skip-core-interaction"]),
                 ("advanced-tools", ["--skip-core-interaction"]),
                 ("envelopes", ["--skip-core-interaction"]),
                 ("launcher-features", []), ("material-corpus", [])],
    "performance": [("workloads", ["--skip-core-interaction"]),
                    ("performance", ["--skip-core-interaction"])],
    "native": [("workbench", ["--native-probe-pacing", "bounded"])],
}

def git(*args: str) -> str:
    return subprocess.check_output(["git", "-C", str(ROOT), *args], text=True, timeout=30).strip()

def digest(path: Path) -> str:
    result = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            result.update(chunk)
    return result.hexdigest()

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--browser", required=True, choices=("chromium", "firefox"))
    parser.add_argument("--presentation", choices=("reference", "desktop-angle-experimental"), default="reference")
    parser.add_argument("--group", required=True, choices=tuple(GROUPS))
    parser.add_argument("--headed", action="store_true")
    parser.add_argument("--windows-preview", action="store_true")
    args = parser.parse_args()
    identity = verify_payload(args.directory)
    if identity["source_commit"] != git("rev-parse", "HEAD"):
        raise ValueError("Evaluator and qualification checkout are different source commits")
    if identity["source_tree"] != git("rev-parse", "HEAD^{tree}") or identity["has_local_changes"] is not False:
        raise ValueError("Qualification requires the clean committed application tree")
    if identity["water_runtime"]["native_inputs"] != native_inputs():
        raise ValueError("Evaluator native inputs differ from this qualification checkout")
    editor = identity.get("editor_runtime", {})
    if (editor.get("kind") != "source-built-linux-editor-extension"
            or editor.get("source_commit") != identity["source_commit"]
            or editor.get("native_inputs") != native_inputs()):
        raise ValueError("Evaluator does not carry its source-matched editor receipt")
    args.output.mkdir(parents=True, exist_ok=False)
    receipt = {
        "schema": "cybersand-web-post976-campaign-v1",
        "source_commit": identity["source_commit"], "source_tree": identity["source_tree"],
        "profile": identity["profile"], "browser": args.browser, "group": args.group,
        "presentation_requested": args.presentation,
        "build_info": identity, "cases": [], "status": "running",
        "scope": "Actual browser execution; private diagnostic time is not interactive gameplay performance",
        "run_id": os.environ.get("GITHUB_RUN_ID"), "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
    }
    destination = args.output / "campaign.json"
    def save() -> None:
        destination.write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    save()
    for index, (scenario, extra) in enumerate(GROUPS[args.group]):
        output = args.output / f"{index + 1:02d}-{scenario}"
        timeout = 1200 if scenario in ("performance", "workloads", "material-corpus", "advanced-tools") else 900
        case_args = ["--scenario", "workbench" if scenario == "plain-host" else scenario]
        if args.group != "native":
            case_args += ["--skip-native-probe"]
        if scenario == "plain-host":
            case_args += ["--without-isolation"]
            if identity["profile"] == "threaded":
                case_args += ["--expect-isolation-refusal"]
                timeout = 120
        elif args.windows_preview:
            case_args += ["--windows-preview"]
        command = [sys.executable, str(ROOT / "tools/web_browser_smoke.py"),
                   "--directory", str(args.directory.resolve()), "--browser", args.browser,
                   "--output", str(output), "--timeout-seconds", str(timeout),
                   "--presentation", args.presentation,
                   "--observation-note", "Independent source-bound post976 case; shared hosted hardware, not owner TITAN RTX evidence",
                   *case_args, *extra]
        if args.headed:
            command += ["--headed"]
        started = time.monotonic()
        result = {"scenario": scenario, "command": command, "status": "failed"}
        log_path = args.output / f"{index + 1:02d}-{scenario}.log"
        try:
            with log_path.open("w", encoding="utf-8") as log:
                process = subprocess.run(command, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT,
                                         timeout=timeout + 120)
            result["exit_code"] = process.returncode
            report_path = output / "report.json"
            if report_path.exists():
                report = json.loads(report_path.read_text(encoding="utf-8"))
                result["report_status"] = report.get("status")
                result["report_sha256"] = digest(report_path)
                result["source_identity_matches"] = report.get("build_info") == identity
                result["qualification_scope"] = report.get("qualification_scope")
                result["presentation_requested"] = report.get("presentation_requested")
                result["presentation_selection"] = report.get("presentation_selection")
                result["presentation_selections"] = report.get("presentation_selections", [])
                result["presentation_applications"] = report.get("presentation_applications", [])
                result["failed_checks"] = [item for item in report.get("checks", [])
                    if isinstance(item, dict) and item.get("ok") is False]
                result["errors"] = report.get("errors", [])
                result["failure"] = report.get("failure")
                result["page_errors"] = report.get("page_errors", [])
                result["request_failures"] = report.get("request_failures", [])
                result["console_diagnostics"] = [
                    {**item, "text": str(item.get("text", ""))[-2000:]}
                    for item in report.get("console", [])
                    if isinstance(item, dict) and item.get("type") in ("error", "warning")][-30:]
                # Retain useful original observations without interpreting diagnostic throughput as FPS.
                for key in ("cold_launcher_ms", "launcher_to_workbench_ms", "running_measurement",
                            "web_performance", "interactive_workloads", "native_probe", "browser_version", "timings",
                            "contender_launch_diagnostics", "persistence_adversarial"):
                    if key in report:
                        result[key] = report[key]
                expected_status = "expected-refusal" if scenario == "plain-host" and identity["profile"] == "threaded" else "passed"
                if (process.returncode == 0 and report.get("status") == expected_status
                        and result["presentation_requested"] == args.presentation
                        and result["source_identity_matches"] and not result["failed_checks"]):
                    result["status"] = "passed"
            else:
                result["errors"] = ["No structured browser report was produced"]
        except (subprocess.TimeoutExpired, OSError, ValueError, KeyError) as exc:
            result["errors"] = [str(exc)]
        result["elapsed_seconds"] = round(time.monotonic() - started, 3)
        result["log_sha256"] = digest(log_path) if log_path.exists() else None
        result["screenshots"] = [{"file": str(p.relative_to(args.output)), "sha256": digest(p)}
                                 for p in sorted(output.glob("**/*.png"))]
        receipt["cases"].append(result)
        save()
        print("WEB_POST976_CASE " + json.dumps(result), flush=True)
        if result["status"] != "passed" and log_path.exists():
            print(log_path.read_text(encoding="utf-8", errors="replace")[-18000:], flush=True)
    receipt["status"] = "passed" if all(x["status"] == "passed" for x in receipt["cases"]) else "failed"
    save()
    print("WEB_POST976_CAMPAIGN " + json.dumps({
        key: receipt[key] for key in ("source_commit", "source_tree", "profile", "browser", "group", "status")
    }), flush=True)
    return 0 if receipt["status"] == "passed" else 1

if __name__ == "__main__":
    raise SystemExit(main())
