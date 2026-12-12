"""Run the accepted-main ordinary fixtures unchanged on the combined runtime."""
from __future__ import annotations
import hashlib
import json
import os
from pathlib import Path
import re

CASES = (
    ("test_pf_bulk_workbench_apply.gd", "PF_BULK_WORKBENCH: 0 failures"),
    ("test_lcb_pressure_optimization.gd", "LCB_PRESSURE_OPTIMIZATION:"),
    ("test_persistent_areas_ordinary_launcher.gd", "GEN006_ORDINARY_WORKBENCH"),
    ("test_liquid_host_evidence.gd", "LIQUID_HOST_EVIDENCE:"),
    ("test_workbench_sample_idle.gd", "WORKBENCH_SAMPLE_IDLE:"),
)


def read_terminal(filename: str, text: str) -> dict:
    if re.search(r"^\s*(SCRIPT ERROR:|ERROR:|FATAL:)", text, re.MULTILINE):
        raise ValueError("Accepted-foundation process contains engine diagnostics")
    if filename == CASES[0][0]:
        rows = re.findall(r"^PF_BULK_WORKBENCH: (\d+) failures$", text, re.MULTILINE)
        if rows != ["0"]:
            raise ValueError("PF bulk Workbench did not complete exactly once")
        return {"completed": True, "failures": 0}
    if filename == CASES[1][0]:
        rows = re.findall(r"^LCB_PRESSURE_OPTIMIZATION: (\d+) assertions; (\d+) failures; completed=(.+)$", text, re.MULTILINE)
        if len(rows) != 1:
            raise ValueError("Pressure optimization terminal missing or duplicated")
        count, failures, raw = rows[0]
        sections = json.loads(raw)
        required = {"native_variants", "readback_encoding", "exact_parity", "gas_invalidation", "cold_restore", "default_preservation"}
        if int(count) <= 0 or failures != "0" or set(sections) != required or any(v is not True for v in sections.values()):
            raise ValueError("Pressure optimization did not complete every group")
        return {"checks": int(count), "failures": 0, "completed_sections": sections}
    if filename == CASES[2][0]:
        rows = re.findall(r"^GEN006_ORDINARY_WORKBENCH (.+)$", text, re.MULTILINE)
        if len(rows) != 1:
            raise ValueError("Ordinary launcher terminal missing or duplicated")
        result = json.loads(rows[0])
        if result.get("failures") != 0 or result.get("checks", 0) <= 0 or result.get("completed_native_ticks", 0) <= 0 or result.get("native_generation", 0) <= 0:
            raise ValueError("Ordinary launcher lacks completed actual native installation")
        return result
    prefix, unit = ("LIQUID_HOST_EVIDENCE", "assertions") if filename == CASES[3][0] else ("WORKBENCH_SAMPLE_IDLE", "checks")
    rows = re.findall(r"^" + prefix + r": (\d+) " + unit + r", (\d+) failures$", text, re.MULTILINE)
    if len(rows) != 1 or int(rows[0][0]) <= 0 or rows[0][1] != "0":
        raise ValueError("Accepted ordinary fixture incomplete or failed")
    return {"checks": int(rows[0][0]), "failures": 0}


def run(root: Path, prefix: list, out: Path, execute) -> dict:
    records = []
    errors = []
    for filename, marker in CASES:
        label = "accepted-" + Path(filename).stem
        command = [str(x) for x in prefix] + ["--script", "res://tests/" + filename, "--", "--rapier-production-owned"]
        if filename == "test_persistent_areas_ordinary_launcher.gd":
            command.append("--workbench")
        # This selector belongs solely to the existing explicit diagnostic case.
        previous = os.environ.get("CYBERSAND_DIAG_WORKBENCH_SAMPLE_IDLE")
        if filename == CASES[4][0]:
            os.environ["CYBERSAND_DIAG_WORKBENCH_SAMPLE_IDLE"] = "1"
        try:
            process = execute(label, command, out, 600, marker=marker)
        finally:
            if previous is None:
                os.environ.pop("CYBERSAND_DIAG_WORKBENCH_SAMPLE_IDLE", None)
            else:
                os.environ["CYBERSAND_DIAG_WORKBENCH_SAMPLE_IDLE"] = previous
        record = {"test": filename, "process": process,
                  "test_sha256": hashlib.sha256((root / "godot/tests" / filename).read_bytes()).hexdigest()}
        try:
            if process["status"] != "pass":
                raise ValueError("Actual accepted-foundation process failed")
            text = (out / (label + ".log")).read_text(encoding="utf-8", errors="replace")
            record["terminal"] = read_terminal(filename, text)
            controls = []
            for name, changed in (("missing", ""), ("duplicate", text + "\n" + text), ("engine_error", text + "\nERROR: injected adverse diagnostic\n")):
                try:
                    read_terminal(filename, changed)
                except ValueError:
                    controls.append({"case": name, "refused": True})
                else:
                    raise ValueError("Accepted malformed ordinary output: " + name)
            record["adverse_controls"] = controls
        except (ValueError, KeyError, TypeError, json.JSONDecodeError) as error:
            errors.append({"test": filename, "reason": str(error)})
            print("M5_ACCEPTED_FOUNDATION_FAILURE " + json.dumps(errors[-1]), flush=True)
            print((out / (label + ".log")).read_text(encoding="utf-8", errors="replace")[-8000:], flush=True)
        records.append(record)
    result = {"schema": "cybersand.m5.accepted-foundation-engine.v1", "ok": not errors,
              "cases": records, "errors": errors,
              "scope": "Five unchanged accepted ordinary fixtures on the combined runtime; separate from independent destruction physical reductions"}
    (out / "accepted-foundation-engine.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print("M5_ACCEPTED_FOUNDATION " + json.dumps({"ok": result["ok"], "cases": len(records), "errors": errors}), flush=True)
    return result
