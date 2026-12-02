#!/usr/bin/env python3
"""Run isolated real-engine continuation fixtures; never upgrade a failed result."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/rapier_synthesis"))
import qualify

CASES = ("moving", "rest", "stack", "slope", "compound", "pins")
FIXTURE = "res://tools/rapier_continuity/continuation_fixture.gd"
PREFIX = "RAPIER_STATE_CONTINUITY "
BAD = re.compile(r"^\s*(?:SCRIPT ERROR:|ERROR:|FATAL:)|Parse Error:", re.M)

def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()

def write(path: Path, obj: dict) -> None:
    path.write_text(json.dumps(obj, indent=2, allow_nan=False) + "\n", encoding="utf-8")

def run(label, command, out, timeout=240):
    log = out / (label + ".log")
    started = time.monotonic()
    with log.open("wb") as f:
        try:
            p = subprocess.run(command, cwd=ROOT, stdout=f, stderr=subprocess.STDOUT, timeout=timeout, check=False)
            code, timed_out = p.returncode, False
        except subprocess.TimeoutExpired:
            code, timed_out = None, True
    content = log.read_text(encoding="utf-8", errors="replace")
    return {"label": label, "command": command, "returncode": code,
            "timeout": timed_out, "seconds": time.monotonic() - started,
            "log": log.name, "log_sha256": sha(log), "diagnostics": BAD.findall(content),
            "process_ok": code == 0 and not timed_out and not BAD.search(content)}, content

def adjudicate(row, content, raw, case):
    """Require complete source receipt, actual progression, checks and marker."""
    marker = [x[len(PREFIX):] for x in content.splitlines() if x.startswith(PREFIX)]
    issues = []
    try:
        data = json.loads(raw.read_text(encoding="utf-8"))
        terminal = json.loads(marker[0]) if len(marker) == 1 else {}
        if data.get("schema") != "continuity-fixture-1" or data.get("case") != case:
            issues.append("identity")
        if terminal.get("case") != case or terminal.get("ok") is not True or data.get("ok") is not True:
            issues.append("terminal_or_fixture_refusal")
        if terminal.get("class") != data.get("classification") or data.get("classification") not in {"EXACT_OBSERVED_PROJECTION", "SEMANTIC_ENVELOPE_ONLY"}:
            issues.append("classification")
        checks = data.get("checks", [])
        if not checks or any(x.get("ok") is not True for x in checks):
            issues.append("failed_or_missing_checks")
        required = {"initial stage", "coherent capture", "restored stage",
                    "rejected candidates preserve active projection",
                    "complete mechanically bounded continuation", "control retirement", "restored retirement"}
        if not required.issubset({x.get("name") for x in checks}):
            issues.append("missing_required_checks")
        trace = data.get("trace", [])
        if len(trace) != 601 or [x.get("turn") for x in trace] != list(range(601)):
            issues.append("trace_length_or_order")
        else:
            baseline = trace[0]["control"]["step"]
            for i, entry in enumerate(trace):
                a, b = entry["control"], entry["restored"]
                if a["step"] != baseline + i or b["step"] != baseline + i or not a["rows"] or not b["rows"]:
                    issues.append("step_or_projection")
                    break
                if a["material_units"] != b["material_units"] or a["material_units"] != trace[0]["control"]["material_units"]:
                    issues.append("material_custody")
                    break
            if data.get("classification") == "EXACT_OBSERVED_PROJECTION" and not all(x["control"]["bits"] == x["restored"]["bits"] for x in trace):
                issues.append("false_exact_claim")
        row["classification"] = data.get("classification")
        row["peaks"] = data.get("peaks")
        row["raw_sha256"] = sha(raw)
        row["raw"] = raw.name
    except (OSError, ValueError, TypeError, KeyError, IndexError) as error:
        issues.append("malformed_or_missing_receipt: " + str(error))
    row["evidence_issues"] = issues
    row["ok"] = row["process_ok"] and not issues
    return row

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    out = args.out.resolve()
    if out.exists() and any(out.iterdir()):
        parser.error("output directory must be fresh")
    out.mkdir(parents=True, exist_ok=True)
    summary = {"schema": "rapier-continuity-campaign-1", "ok": False,
               "expected_source": args.expected_source, "platform": platform.platform(), "runs": []}
    path = out / "summary.json"
    try:
        actual = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
        if actual != args.expected_source:
            raise ValueError("unexpected source")
        binary, acquisition = qualify.prepare_engine(args.godot_archive.resolve(strict=True))
        summary["engine"] = acquisition
        summary["source"] = actual
        summary["rapier"] = qualify.selected_rapier()
        summary["native_provenance"] = qualify.native_sources()
        summary["custody"] = qualify.source_custody(True)
        apparatus = sorted((ROOT / "tools/rapier_continuity").glob("*.py"))
        summary["apparatus_sha256"] = {str(p.relative_to(ROOT)): sha(p) for p in apparatus}
        summary["thresholds_sha256"] = sha(ROOT / "research/rapier-state-continuity-001/thresholds.json")
        base = [str(binary), "--headless", "--audio-driver", "Dummy", "--path", str(ROOT / "godot")]
        row, _ = run("import", base + ["--editor", "--quit"], out, 600)
        summary["runs"].append(row)
        write(path, summary)
        if not row["process_ok"]:
            raise RuntimeError("project import failed")
        for case in CASES:
            raw = out / (case + ".json")
            row, log = run(case, base + ["--script", FIXTURE, "--", case, str(raw)], out)
            result = adjudicate(row, log, raw, case)
            summary["runs"].append(result)
            if raw.exists():
                record = json.loads(raw.read_text(encoding="utf-8"))
                print(json.dumps({"case": case, "ok": result["ok"], "classification": record.get("classification"),
                                  "initial_stage": record.get("initial_stage"), "restored_stage": record.get("restored_stage"),
                                  "failed_checks": [c["name"] for c in record.get("checks", []) if not c.get("ok")],
                                  "peaks": record.get("peaks")}), flush=True)
            write(path, summary)
        row, log = run("lab-smoke", base + ["res://rapier_state_continuity_lab.tscn", "--", "--continuity-smoke"], out, 120)
        row["ok"] = row["process_ok"] and 'CONTINUITY_LAB_SMOKE {"ok":true}' in log
        summary["runs"].append(row)
        summary["source_unchanged"] = summary["custody"]["sha256"] == qualify.source_custody(False)["sha256"]
        summary["ok"] = summary["source_unchanged"] and all(r.get("ok", r["process_ok"]) for r in summary["runs"]) and len(summary["runs"]) == len(CASES) + 2
    except Exception as error:
        summary["error"] = str(error)
    write(path, summary)
    print(json.dumps({"ok": summary["ok"], "summary": str(path)}), flush=True)
    return 0 if summary["ok"] else 1

if __name__ == "__main__":
    sys.exit(main())
