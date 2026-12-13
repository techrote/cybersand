#!/usr/bin/env python3
"""Replay unchanged production mechanics on exact-source staged runtimes.

This focused baseline is deliberately separate from the complete application or
portable evaluator gate. An optional staged one-method candidate is qualified
without changing the checkout, runtime publication, or retained test assertions.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/rapier_production"))
import application_cases
import native_runtime
import qualify_application as application
import run_candidate_adversarial as admission
import run_coupled_matrix as matrix
import run_owned_comparison as original

LABELS = {
    "owned-contract", "leases", "shared-space-retirement", "compatibility-retirement",
    "continuity-controls", "reconstruction-frontiers", "structural-transactions", "structural-native-continuation",
    "semantic-cleanup", "configuration-capture", "publication-frontier", "observation-demand", "membership",
    "native-property-frontier", "prepared-roster-frontier", "native-roster-admission", "native-roster-lifetime",
    "native-space-authority", "mass-publication", "native-application-points", "native-geometry-admission",
    "native-com-response", "native-replacement-owned", "native-origin-precision", "consumed-origin-identity",
    "application-retirement-owned", "preparation-retirement-owned", "ownership", "actual-wrench", "semantic",
    "workbench-owned", "response-retirement-owned", "material-delivery-owned", "publication-owned",
}
OLD = """func _exact_keys(value: Dictionary, keys: Array) -> bool:
\tif value.size() != keys.size():
\t\treturn false
\tfor key: String in keys:
\t\tif not value.has(key):
\t\t\treturn false
\treturn true"""
NEW = """func _exact_keys(value: Dictionary, keys: Array) -> bool:
\treturn value.size() == keys.size() and value.has_all(keys)"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--rapier-build", type=Path, required=True)
    parser.add_argument("--expected-build-source", required=True)
    parser.add_argument("--native-build", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--variants", choices=("reference", "candidate"), nargs="+", default=["reference", "candidate"])
    args = parser.parse_args()
    output, engine = args.output.resolve(), args.godot.resolve()
    admission.require(not output.exists(), "Choose a new directory; retain prior evidence")
    admission.require(len(set(args.variants)) == len(args.variants), "Duplicate implementation variant")
    source = matrix.tracked_identity(ROOT)
    admission.require(source["head"] == args.source and bool(admission.SHA1.fullmatch(args.source)), "Exact current source required")
    backend = admission.verify_build(ROOT, args.rapier_build.resolve(), args.expected_build_source, engine)
    native = native_runtime.verify(ROOT, args.native_build.resolve(), backend["platform"])
    apparatus = matrix.apparatus_identity(ROOT)
    for relative in (Path(__file__).relative_to(ROOT).as_posix(), "tools/rapier_production/qualify_application.py",
                     "tools/rapier_production/application_cases.py", "tools/rapier_synthesis/qualify.py"):
        raw = (ROOT / relative).read_bytes()
        admission.require(raw == admission.blob(ROOT, source["head"], relative), "Uncommitted regression apparatus")
        apparatus["source_sha256"][relative] = admission.sha(raw)
    plan = [row for row in application.CASES if row[0] in LABELS]
    admission.require({row[0] for row in plan} == LABELS, "Original regression registry changed")
    output.mkdir(parents=True)
    report = {"schema": "cybersand.mechanical-005.core-regression.v1", "source": source, "apparatus": apparatus,
              "engine_sha256": admission.digest(engine), "engine_version": subprocess.check_output([str(engine), "--version"], text=True).strip(),
              "backend": {key: value for key, value in backend.items() if key != "library"},
              "native": {key: value for key, value in native.items() if key != "library"},
              "complete": False, "ok": False, "rows": [], "preparation": [], "staging": {}, "source_drift": {},
              "variants": args.variants, "plan": plan, "expected_processes": len(plan) * len(args.variants),
              "candidate_patch": {"old": OLD, "new": NEW}, "physical_owner_acceptance": False,
              "disposition": "Draft/HOLD", "scope": "Unchanged retained production fixtures on selected runtime; focused headless regression, not complete application or package admission"}
    path = output / "summary.json"
    unrelated = output / "unrelated working directory"
    unrelated.mkdir()
    try:
        with tempfile.TemporaryDirectory(prefix="cybersand-mechanical-core-") as temporary:
            for variant in args.variants:
                destination = Path(temporary) / variant
                destination.mkdir()
                original.stage(ROOT, args.source, destination, backend, native)
                owner = destination / original.OWNER
                if variant == "candidate":
                    text = owner.read_text()
                    admission.require(text.count(OLD) == 1, "Production key predicate differs from registered reference")
                    owner.write_text(text.replace(OLD, NEW))
                inventory = matrix.project_inventory(destination)
                report["staging"][variant] = inventory
                directory = output / variant
                directory.mkdir()
                base = [str(engine), "--headless", "--audio-driver", "Dummy", "--path", str(destination / "godot")]
                imported = application.qualify.execute("import", base + ["--editor", "--quit"], directory, 180, cwd=unrelated)
                report["preparation"].append(dict(imported, variant=variant))
                matrix.write(path, report)
                admission.require(imported["status"] == "pass", "Staged regression import failed")
                for label, entry, marker, owned in plan:
                    row = application.qualify.execute(label, base + application_cases.arguments(entry, owned),
                                                      directory, 240, marker, cwd=unrelated)
                    if marker and row["status"] == "pass":
                        try:
                            terminal = application.qualify.terminal_report((directory / (label + ".log")).read_text(errors="replace"), marker)
                            admission.require(terminal.get("failures", []) == [], "Retained terminal reports physical failures")
                            row["terminal_report"] = terminal
                        except ValueError as error:
                            row.update(status="fail", terminal_error=str(error))
                    row.update(variant=variant, fixture_sha256=admission.digest(destination / application_cases.source_path(entry)))
                    matrix.write(directory / (label + ".process.json"), row)
                    report["rows"].append(row)
                    matrix.write(path, report)
                report["source_drift"][variant] = matrix.project_inventory(destination) != inventory
        report["complete"] = len(report["rows"]) == report["expected_processes"] and not any(report["source_drift"].values())
        report["ok"] = report["complete"] and all(row["status"] == "pass" for row in report["rows"])
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        report["error"] = type(error).__name__ + ": " + str(error)
    finally:
        matrix.write(path, report)
    print(json.dumps({"ok": report["ok"], "complete": report["complete"], "rows": len(report["rows"]), "error": report.get("error")}))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
