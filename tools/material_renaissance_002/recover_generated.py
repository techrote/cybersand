#!/usr/bin/env python3
"""Regenerate owned metadata and emit reviewable recovery evidence.

No Git writes, remote access, source admission or runtime qualification.
Failures and the immutable compatibility lock are retained.
"""
from __future__ import annotations
import argparse
import copy
import difflib
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import traceback

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/material_catalogue"))
import compatibility
import lab

GENERATORS = (
    ("tools/material_catalogue/compiler.py",),
    ("tools/material_catalogue/native_capabilities.py",),
    ("tools/lcb/derive_capability_matrix.py",),
    ("tools/lcb/policy_contract.py",),
    ("tools/lcb/native_policy_artifacts.py",),
    ("tools/lcb/inertial_parameter_contract.py",),
    ("tools/lcb/lcb_registry.py", "build"),
)
GENERATED = (
    "materials/catalogue/generated/catalogue.shadow.hpp",
    "materials/catalogue/generated/catalogue_shadow.gd",
    "materials/catalogue/generated/inspection.json",
    "materials/catalogue/generated/manifest.json",
    "native/include/cybersand/material_capabilities.hpp",
    "docs/reference/liquid-solver-capability-matrix.json",
    "docs/reference/liquid-policy-wire-vectors.json",
    "native/include/cybersand/liquid_policy_catalogue.hpp",
    "native/tests/liquid_policy_vectors.inc",
    "docs/reference/inertial-parameter-vectors.json",
    "native/tests/inertial_parameter_vectors.inc",
    "godot/tests/fixtures/lcb/inertial-adapter-parameters.json",
    "godot/tests/fixtures/lcb/lcb-scenario-registry.json",
)
FROZEN = (
    "materials/catalogue/compatibility-lock.json",
    "docs/reference/water-normalization-vectors.json",
    "native/tests/water_normalization_vectors.inc",
    "docs/reference/liquid-run-receipt-vectors.json",
    "native/tests/liquid_run_receipt_vectors.inc",
    "docs/reference/liquid-run-receipt-renaissance-vectors.json",
    "native/tests/liquid_run_receipt_renaissance_vectors.inc",
)


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True)


def lf_sha256(data: bytes) -> str:
    return hashlib.sha256(data.replace(b"\r\n", b"\n")).hexdigest()


def blob_sha(data: bytes | None) -> str | None:
    if data is None:
        return None
    return hashlib.sha1(b"blob " + str(len(data)).encode("ascii") + b"\0" + data).hexdigest()


def read_optional(relative: str) -> bytes | None:
    path = ROOT / relative
    if path.is_symlink():
        raise ValueError(f"refusing generated symlink: {relative}")
    return path.read_bytes() if path.exists() else None


def run(command: list[str], result: dict) -> None:
    row = {"command": command}
    try:
        process = subprocess.run(command, cwd=ROOT, capture_output=True, text=True, timeout=300)
        row.update(returncode=process.returncode, stdout=process.stdout, stderr=process.stderr)
    except subprocess.TimeoutExpired as error:
        def text(value):
            return value.decode("utf-8", errors="replace") if isinstance(value, bytes) else value or ""
        row.update(returncode=None, timed_out=True, stdout=text(error.stdout), stderr=text(error.stderr))
        result["commands"].append(row)
        raise RuntimeError(f"generator timed out: {command}") from error
    result["commands"].append(row)
    if row["returncode"] != 0:
        raise RuntimeError(f"generator failed ({row['returncode']}): {command}")


def reconcile_current_fixtures(paths: list[str], result: dict) -> None:
    """Approved schema normalization of six existing presets; no admission."""
    source_digest = lab.digest(lab.baseline())
    rows = []
    for relative in paths:
        path = ROOT / relative
        document = json.loads(path.read_text(encoding="utf-8"))
        if document.get("schema_id") != lab.EXPORT_SCHEMA:
            raise ValueError(f"not an existing exported preset: {relative}")
        candidate = copy.deepcopy(document["candidate"])
        before = candidate["source_catalogue_sha256"]
        candidate["source_catalogue_sha256"] = source_digest
        normalized, _full, changes = lab.expand_candidate(candidate)
        path.write_bytes(lab.canonical({
            "schema_id": lab.EXPORT_SCHEMA, "schema_version": lab.SCHEMA_VERSION,
            "digest": lab.digest(normalized), "candidate": normalized}))
        rows.append({"path": relative, "old_source_catalogue_sha256": before,
                     "new_source_catalogue_sha256": source_digest,
                     "candidate_change_count": len(changes)})
    result["fixture_reconciliation"] = {
        "method": "lab.expand_candidate + lab.canonical; existing six current presets only",
        "source_admission": False, "runtime_execution": False, "presets": rows}


def changed_record(relative: str, before: bytes | None, after: bytes | None) -> dict:
    if after is None:
        raise ValueError(f"canonical generator deleted output: {relative}")
    text = after.decode("utf-8")
    row = {"path": relative, "mode": "100644", "old_git_blob_sha": blob_sha(before),
           "new_git_blob_sha": blob_sha(after), "lf_sha256": lf_sha256(after), "bytes": len(after)}
    if before is None:
        row["full_utf8"] = text
    else:
        row["unified_diff"] = "".join(difflib.unified_diff(
            before.decode("utf-8").splitlines(keepends=True), text.splitlines(keepends=True),
            fromfile="a/" + relative, tofile="b/" + relative, n=3))
    return row


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    output = args.output if args.output.is_absolute() else ROOT / args.output
    output = output.resolve()
    if not output.is_relative_to((ROOT / "evidence").resolve()) or output.exists():
        parser.error("--output must be a new artifact beneath the repository evidence directory")

    result = {
        "schema_id": "cybersand.material-renaissance-002.canonical-recovery.v1",
        "qualification": "metadata regeneration only; no runtime or source-admission claim",
        "remote_writes": False, "lock_refresh": False,
        "commands": [], "errors": [], "changed_generated_files": [],
    }
    before, protected_before, allowed = {}, {}, set()
    try:
        result["base_commit"] = git("rev-parse", "HEAD").strip()
        if git("diff", "--name-only", "HEAD").strip():
            raise ValueError("recovery requires a clean tracked checkout of the authored recovery commit")
        fixtures = sorted(path.relative_to(ROOT).as_posix() for path in
                          (ROOT / "materials/catalogue/fixtures/renaissance-002").glob("*.json"))
        if len(fixtures) != 6:
            raise ValueError(f"expected the six existing current presets, got {len(fixtures)}")
        allowed = set(GENERATED) | set(fixtures)
        before = {name: read_optional(name) for name in sorted(allowed)}
        old_fixtures = {path.relative_to(ROOT).as_posix() for path in
                        (ROOT / "materials/catalogue/fixtures").rglob("*.json")} - set(fixtures)
        protected = set(FROZEN) | old_fixtures | (set(compatibility.LABORATORY_INPUTS) - allowed)
        protected_before = {name: hashlib.sha256((ROOT / name).read_bytes()).hexdigest()
                            for name in sorted(protected)}
        for command in GENERATORS:
            run([sys.executable, *command], result)
        reconcile_current_fixtures(fixtures, result)
        for command in GENERATORS:
            run([sys.executable, *command, "--check"], result)
        run([sys.executable, "tools/lcb/water_normalization_contract.py", "--check"], result)
        run([sys.executable, "tools/lcb/liquid_run_receipt_contract.py", "--check"], result)
    except Exception as error:
        result["errors"].append({"type": type(error).__name__, "message": str(error),
                                 "traceback": traceback.format_exc()})
    finally:
        for name, original in before.items():
            try:
                current = read_optional(name)
                if current != original:
                    result["changed_generated_files"].append(changed_record(name, original, current))
            except Exception as error:
                result["errors"].append({"path": name, "message": str(error)})
        violations = []
        for name, expected in protected_before.items():
            try:
                actual = hashlib.sha256((ROOT / name).read_bytes()).hexdigest()
            except OSError:
                actual = None
            if actual != expected:
                violations.append({"path": name, "expected_sha256": expected, "actual_sha256": actual})
        result["protected_files"] = {"count": len(protected_before), "byte_identical": not violations,
                                     "violations": violations}
        if violations:
            result["errors"].append({"message": "a protected input/archive changed"})
        try:
            unexpected = sorted(set(git("diff", "--name-only", "HEAD").splitlines()) - allowed)
            if unexpected:
                result["errors"].append({"message": "unexpected tracked modifications", "paths": unexpected})
            inputs = {name: lf_sha256((ROOT / name).read_bytes())
                      for name in sorted(compatibility.LABORATORY_INPUTS)}
            result["guarded_input_lf_sha256"] = inputs
            if len(inputs) != 36:
                result["errors"].append({"message": f"expected 36 guarded inputs, got {len(inputs)}"})
        except Exception as error:
            result["errors"].append({"message": str(error)})
        result["status"] = "PASS_METADATA_REGENERATION" if not result["errors"] else "FAILED"
        compact = json.dumps(result, sort_keys=True, separators=(",", ":"), ensure_ascii=True, allow_nan=False)
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(compact + "\n", encoding="utf-8", newline="\n")
        print("MR002_CANONICAL_RECOVERY " + compact)
    return 0 if not result["errors"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
