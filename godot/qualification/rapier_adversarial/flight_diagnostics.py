#!/usr/bin/env python3
"""Run the additive flight probes in an existing pinned project without copying it.

Physical failures retain exit status 1. Controls count only when every registered
failure occurs and no other check fails. The reader independently recomputes the
motion oracles from observed server states, not the GDScript's summary verdict.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys
import time
from typing import Any

SCHEMA = "rapier.flight_diagnostics.v1"
ENGINE_VERSION = "4.7.stable.official.5b4e0cb0f"
DT = 1.0 / 60.0
EPSILON = 0.0001
PENETRATION = 0.25
RESPONSE_FAILURES = ["INPUT_LINEAR_RESPONSE", "INPUT_ANGULAR_RESPONSE"]
CCD_FAILURES = ["CCD_PENETRATION", "CCD_FULL_TRAVERSAL", "CCD_CONTACT_MISSING", "CCD_VELOCITY_NOT_ARRESTED"]
HERE = Path(__file__).resolve().parent
REPOSITORY = HERE.parents[2]
RUNTIME_PATHS = {
    "Linux": [
        "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
        "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
    ],
    "Windows": [
        "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
        "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
    ],
}


def digest(path: Path) -> str:
    value = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            value.update(chunk)
    return value.hexdigest()


def canonical_digest(value: Any) -> str:
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()).hexdigest()


def semantic_digest(receipt: dict[str, Any]) -> str:
    """Same-build reproducibility observation; never a cross-platform guarantee."""
    return canonical_digest(receipt["probes"])


def finite_tree(value: Any) -> bool:
    if isinstance(value, float):
        return math.isfinite(value)
    if isinstance(value, dict):
        return all(finite_tree(item) for item in value.values())
    if isinstance(value, list):
        return all(finite_tree(item) for item in value)
    return True


def expected_properties(spec: dict[str, Any]) -> tuple[float, float, float]:
    mass, inertia, com_x = 2.0, 200.0, 0.0
    if spec.get("mutate"):
        mass, inertia, com_x = 10.0, 1000.0, 2.0
        order = spec.get("mutation_order")
        if order == "mass_only":
            inertia, com_x = 200.0, 0.0
        elif order == "inertia_only":
            mass, com_x = 2.0, 0.0
        elif order == "com_only":
            mass, inertia = 2.0, 200.0
    if spec["properties"] in ("auto_inertia", "auto_both"):
        inertia = mass * (8.0**2 + 4.0**2) / 12.0
    if spec["properties"] in ("auto_com", "auto_both"):
        com_x = 0.0
    return mass, inertia, com_x


def recomputed_checks(probe: dict[str, Any]) -> dict[str, bool]:
    spec, measurement = probe["spec"], probe["measurement"]
    if spec["family"] != "ccd":
        mass, inertia, com_x = expected_properties(spec)
        impulse_y = 120.0 * (float(spec.get("dt", DT)) if spec["input"] == "force" else DT)
        before = measurement["before_input"]
        observed = measurement["immediate_after_input"] if spec["input"] == "impulse" else measurement["after_measurement_step"]
        actual = [float(observed["velocity"][i]) - float(before["velocity"][i]) for i in range(2)]
        actual_angular = float(observed["angular_velocity"]) - float(before["angular_velocity"])
        return {
            "INPUT_LINEAR_RESPONSE": math.hypot(actual[0], actual[1] - impulse_y / mass) <= EPSILON,
            "INPUT_ANGULAR_RESPONSE": abs(actual_angular - (3.0 - com_x) * impulse_y / inertia) <= EPSILON,
        }
    trajectory = probe["trajectory"]
    if len(trajectory) != 12 or [row["step"] for row in trajectory] != list(range(12)):
        raise ValueError("CCD trajectory must contain all 12 ordered post-step samples")
    radius, width = float(spec["radius"]), float(spec["wall_width"])
    max_penetration, max_contacts, traversal = -math.inf, 0, False
    mode_delivered, target_mode_delivered = True, True
    subject_type_delivered, target_type_delivered = True, True
    subject_geometry_delivered, target_geometry_delivered = True, True
    for row in trajectory:
        subject = row["subject"]
        target_x = float(row["target"]["position"][0]) if not spec.get("omit_barrier") else 128.0
        x = float(subject["position"][0])
        max_penetration = max(max_penetration, x + radius - (target_x - width * 0.5))
        max_contacts = max(max_contacts, int(subject["contacts"]))
        traversal |= x - radius > target_x + width * 0.5
        mode_delivered &= bool(subject["ccd_mode"]) == spec["ccd"]
        subject_type_delivered &= subject["mode"] == 2
        subject_geometry_delivered &= subject["shape_count"] == 1 and subject["shape_kind"] == "circle" and subject["shape_data"] == radius
        if not spec.get("omit_barrier"):
            target_mode_delivered &= bool(row["target"]["ccd_mode"]) == spec.get("target_ccd", False)
            target = row["target"]
            target_type_delivered &= target["mode"] == {"static": 0, "kinematic": 1, "dynamic": 2}[spec["target_mode"]]
            target_geometry_delivered &= target["shape_count"] == 1 and target["shape_kind"] == "box" and target["shape_data"] == [width * 0.5, 32.0]
    checks = {"CCD_MODE_DELIVERED": mode_delivered, "SUBJECT_BODY_MODE_DELIVERED": subject_type_delivered,
              "SUBJECT_GEOMETRY_DELIVERED": subject_geometry_delivered}
    if not spec.get("omit_barrier"):
        checks["TARGET_CCD_MODE_DELIVERED"] = target_mode_delivered
        checks["TARGET_BODY_MODE_DELIVERED"] = target_type_delivered
        checks["TARGET_GEOMETRY_DELIVERED"] = target_geometry_delivered
    checks.update({
        "CCD_PENETRATION": max_penetration <= PENETRATION,
        "CCD_FULL_TRAVERSAL": not traversal,
        "CCD_CONTACT_MISSING": max_contacts > 0,
        "CCD_VELOCITY_NOT_ARRESTED": abs(float(trajectory[-1]["subject"]["velocity"][0])) <= 1.0,
    })
    return checks


def classify(checks: dict[str, bool], expected: list[str]) -> str:
    failures = {code for code, passed in checks.items() if not passed}
    if expected:
        return "CONTROL_DETECTED" if failures == set(expected) and len(expected) == len(set(expected)) else "CONTROL_INVALID"
    return "FAIL" if failures else "PASS"


def registered_control_failures(name: str) -> list[str]:
    if re.fullmatch(r"initial_(raw|node)_omitted_force_control|mutation_(raw|node)_input_before_mutation_control", name):
        return RESPONSE_FAILURES
    if re.fullmatch(r"ccd_(raw|node)_((kinematic|dynamic)_disabled|missing_barrier)_control", name):
        return CCD_FAILURES
    return []


def validate_receipt(receipt: dict[str, Any]) -> list[str]:
    errors: list[str] = []
    if receipt.get("schema") != SCHEMA:
        return ["schema mismatch"]
    if not finite_tree(receipt):
        errors.append("non-finite value")
    if not receipt.get("summary", {}).get("selection_complete"):
        errors.append("incomplete probe selection")
    probes = receipt.get("probes", [])
    if not probes or len({probe.get("id") for probe in probes}) != len(probes):
        errors.append("missing or duplicate probe IDs")
    counts = {"FAIL": 0, "CONTROL_DETECTED": 0, "CONTROL_INVALID": 0, "PASS": 0}
    for probe in probes:
        name = str(probe.get("id"))
        try:
            checks = recomputed_checks(probe)
            claimed = {row["code"]: row["passed"] for row in probe["checks"]}
            if len(claimed) != len(probe["checks"]) or claimed != checks:
                errors.append(name + ": checks disagree with independent state oracle")
            expected = registered_control_failures(name)
            if probe["spec"].get("expected_failure_codes", []) != expected:
                errors.append(name + ": control registration differs from fixed reader contract")
            status = classify(checks, expected)
            counts[status] += 1
            if probe["status"] != status:
                errors.append(name + ": incorrect verdict")
            if sorted(probe["failure_codes"]) != sorted(code for code, passed in checks.items() if not passed):
                errors.append(name + ": failure codes disagree")
            events = probe["events"]
            if [event["sequence"] for event in events] != list(range(len(events))):
                errors.append(name + ": incomplete API event sequence")
            if not events or int(events[-1]["manual_step"]) != int(probe["manual_steps"]):
                errors.append(name + ": incomplete manual-step trace")
        except (KeyError, TypeError, ValueError, IndexError, ZeroDivisionError) as error:
            errors.append(name + ": malformed probe: " + str(error))
    summary = receipt.get("summary", {})
    expected_summary = {"probes": len(probes), "failing_treatments": counts["FAIL"],
                        "controls_detected": counts["CONTROL_DETECTED"], "controls_invalid": counts["CONTROL_INVALID"]}
    for key, value in expected_summary.items():
        if summary.get(key) != value:
            errors.append("summary disagrees: " + key)
    if summary.get("manual_steps") != sum(int(probe.get("manual_steps", 0)) for probe in probes):
        errors.append("summary manual-step count disagrees")
    expected_status = "FAIL" if counts["FAIL"] or counts["CONTROL_INVALID"] or not probes else "PASS"
    if receipt.get("status") != expected_status:
        errors.append("overall verdict disagrees")
    return errors


def git(root: Path, *arguments: str) -> str:
    return subprocess.check_output(["git", "-C", str(root), *arguments], text=True).strip()


def engine_binary(launcher: Path, system: str | None = None) -> Path:
    """The official Windows console executable launches a separate engine PE."""
    if (system or platform.system()) == "Windows" and launcher.name.lower().endswith("_console.exe"):
        runtime = launcher.with_name(launcher.name[:-len("_console.exe")] + ".exe")
        if not runtime.is_file():
            raise ValueError("The pinned Windows console wrapper requires its adjacent engine: " + str(runtime))
        return runtime
    return launcher


def bootstrap_identity(project_root: Path, head: str) -> dict[str, Any]:
    """Use the candidate's tracked portable bootstrap; never import or rewrite it."""
    result = {}
    for name in ("extension_list.cfg", "global_script_class_cache.cfg"):
        relative = "godot/.godot/" + name
        path = project_root / relative
        actual = path.read_bytes()
        expected = git(project_root, "show", head + ":" + relative).encode()
        # Windows checkouts may use CRLF. Bind original bytes separately while
        # comparing the text Godot reads with the commit's portable bootstrap.
        normalized = actual.replace(b"\r\n", b"\n").strip()
        if normalized != expected.replace(b"\r\n", b"\n").strip():
            raise ValueError("Portable Godot bootstrap differs from target source: " + relative)
        if name == "extension_list.cfg":
            entries = set(normalized.decode("utf-8").splitlines())
            required = {"res://addons/cybersand_native/cybersand_native.gdextension",
                        "res://addons/godot-rapier2d/godot-rapier2d.gdextension"}
            if not required <= entries:
                raise ValueError("Portable Godot bootstrap does not register both selected extensions")
        result[relative] = {"sha256": digest(path), "normalized_sha256": hashlib.sha256(normalized).hexdigest()}
    return result


def runtime_identity(project_root: Path) -> dict[str, Any]:
    files = RUNTIME_PATHS.get(platform.system())
    if files is None:
        raise ValueError("Only pinned Linux x86_64 and Windows x86_64 are supported")
    if platform.machine().lower() not in ("x86_64", "amd64"):
        raise ValueError("The qualified runtime paths require x86_64")
    head = git(project_root, "rev-parse", "HEAD")
    identities = []
    for relative in files:
        pointer = git(project_root, "show", head + ":" + relative)
        match = re.fullmatch(r"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)", pointer)
        if match is None:
            raise ValueError("Target commit does not contain an LFS pointer: " + relative)
        path = project_root / relative
        actual = {"path": relative, "sha256": digest(path), "size": path.stat().st_size,
                  "pointer_sha256": match[1], "pointer_size": int(match[2])}
        if actual["sha256"] != actual["pointer_sha256"] or actual["size"] != actual["pointer_size"]:
            raise ValueError("Runtime bytes do not match the exact target commit: " + relative)
        identities.append(actual)
    return {"target_commit": head, "target_root": str(project_root), "platform": platform.platform(),
            "runtimes": identities, "bootstrap": bootstrap_identity(project_root, head),
            "tracked_changes": git(project_root, "status", "--short", "--untracked-files=no")}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--project-root", type=Path, default=REPOSITORY)
    parser.add_argument("--output", type=Path, required=True, help="A new evidence directory; never overwritten")
    parser.add_argument("--family", choices=("all", "initial", "mutation", "timing", "ccd"), default="all")
    parser.add_argument("--probes", default="", help="Comma-separated exact probe IDs")
    parser.add_argument("--repeat", type=int, default=2)
    parser.add_argument("--timeout", type=int, default=60)
    args = parser.parse_args(argv)
    if not 1 <= args.repeat <= 10 or not 1 <= args.timeout <= 600:
        parser.error("repeat must be 1..10 and timeout must be 1..600 seconds")
    target = args.project_root.resolve()
    executable = args.godot.resolve()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    summary: dict[str, Any] = {"schema": "rapier.flight_diagnostics.campaign.v1", "status": "APPARATUS_ERROR",
                               "started_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), "runs": []}
    exit_code = 2
    try:
        runtime_executable = engine_binary(executable)
        version = subprocess.check_output([str(executable), "--version"], text=True, timeout=30).strip()
        if version != ENGINE_VERSION:
            raise ValueError("Unexpected Godot version: " + version)
        summary["identity"] = runtime_identity(target)
        summary["identity"].update({"godot_version": version, "godot_sha256": digest(runtime_executable),
                                    "godot_launcher_sha256": digest(executable),
                                    "godot_launcher": str(executable), "godot_runtime_executable": str(runtime_executable),
                                    "lab_commit": git(REPOSITORY, "rev-parse", "HEAD")})
        script = HERE / "flight_diagnostics.gd"
        for source in (script, Path(__file__).resolve()):
            shutil.copy2(source, output / source.name)
        summary["identity"]["probe_source_sha256"] = digest(script)
        summary["identity"]["reader_source_sha256"] = digest(Path(__file__).resolve())
        frozen_script = output / script.name
        request = {"family": args.family, "probe_ids": [item for item in args.probes.split(",") if item]}
        request_path = output / "request.json"
        request_path.write_text(json.dumps(request, indent=2) + "\n", encoding="utf-8")
        for index in range(args.repeat):
            receipt_path = output / f"run-{index + 1:02d}.json"
            log_path = output / f"run-{index + 1:02d}.log"
            command = [str(executable), "--headless", "--path", str(target / "godot"),
                       "--script", str(frozen_script), "--", "--request=" + str(request_path), "--receipt=" + str(receipt_path)]
            row: dict[str, Any] = {"command": command, "timeout_seconds": args.timeout, "log": log_path.name,
                                   "receipt": receipt_path.name, "errors": []}
            started = time.monotonic()
            try:
                with log_path.open("w", encoding="utf-8") as log:
                    process = subprocess.run(command, stdout=log, stderr=subprocess.STDOUT, timeout=args.timeout,
                                             env={**os.environ, "GODOT_SILENCE_ROOT_WARNING": "1"})
                row["exit_code"] = process.returncode
            except subprocess.TimeoutExpired:
                row["exit_code"] = None
                row["errors"].append("process timeout")
            row["elapsed_seconds"] = time.monotonic() - started
            log_text = log_path.read_text(encoding="utf-8", errors="replace")
            if re.search(r"(^|\n)(SCRIPT ERROR|ERROR|USER ERROR):", log_text):
                row["errors"].append("runtime error in log")
            if not receipt_path.exists():
                row["errors"].append("missing receipt")
            else:
                receipt = json.loads(receipt_path.read_text(encoding="utf-8"))
                row["errors"].extend(validate_receipt(receipt))
                if receipt.get("runtime", {}).get("script_sha256") != summary["identity"]["probe_source_sha256"]:
                    row["errors"].append("runtime probe source hash differs")
                if receipt.get("runtime", {}).get("engine_sha256") != summary["identity"]["godot_sha256"]:
                    row["errors"].append("runtime Godot hash differs")
                expected_code = 0 if receipt.get("status") == "PASS" else 1
                if row["exit_code"] != expected_code:
                    row["errors"].append("exit code disagrees with physical verdict")
                row.update({"physical_status": receipt.get("status"), "counts": receipt.get("summary"),
                            "receipt_sha256": digest(receipt_path), "semantic_sha256": semantic_digest(receipt)})
            row["log_sha256"] = digest(log_path)
            summary["runs"].append(row)
        digests = [row.get("semantic_sha256") for row in summary["runs"]]
        if digest(frozen_script) != summary["identity"]["probe_source_sha256"]:
            summary["runs"][-1]["errors"].append("frozen probe source changed during campaign")
        summary["exact_repeat_digest_match"] = len(digests) > 1 and None not in digests and len(set(digests)) == 1
        evidence_errors = any(row["errors"] for row in summary["runs"])
        physical_failures = any(row.get("physical_status") != "PASS" for row in summary["runs"])
        repeat_mismatch = args.repeat > 1 and not summary["exact_repeat_digest_match"]
        summary["status"] = "EVIDENCE_INVALID" if evidence_errors else "FAIL" if physical_failures or repeat_mismatch else "PASS"
        exit_code = 2 if evidence_errors else 1 if physical_failures or repeat_mismatch else 0
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        summary["error"] = str(error)
    finally:
        summary["finished_utc"] = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
        (output / "campaign.json").write_text(json.dumps(summary, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")
    print(json.dumps({"status": summary["status"], "output": str(output), "runs": len(summary["runs"])}, sort_keys=True))
    return exit_code


if __name__ == "__main__":
    sys.exit(main())
