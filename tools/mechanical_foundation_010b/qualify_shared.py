#!/usr/bin/env python3
"""Run the bounded 010B shared-owner and persistence population.

Reuse the existing pinned runtime, process and source-custody readers. This
population does not stand in for the independent M5 scientific campaigns.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/objectshard_m5/synthesis_qualification"))
import build_and_run as m5
import reduce_persistence_boundaries as persistence


CASES = (
    ("test_mechanical_contact_roster_frontier.gd", "MECHANICAL_CONTACT_ROSTER_FRONTIER", ()),
    ("test_mechanical_member_roster.gd", "MECHANICAL_MEMBER_ROSTER", ()),
    ("test_mechanical_consumer_binding.gd", "MECHANICAL_CONSUMER_BINDING", ()),
    ("test_mechanical_vehicle_consumers.gd", "MECHANICAL_VEHICLE_CONSUMERS", ()),
    ("test_mechanical_consumer_delivery.gd", "MECHANICAL_CONSUMER_DELIVERY", ()),
    ("test_environmental_vehicle_mixed_segmented.gd", "ENVIRONMENTAL_VEHICLE_PREFLIGHT", ()),
    ("test_cumulative_mechanical_worker_lease.gd", "CUMULATIVE_MECHANICAL_WORKER_LEASE", ("--all-segments",)),
    ("test_native_mechanical_interval.gd", "NATIVE_MECHANICAL_INTERVAL", ()),
    ("test_mechanical_interval_lifecycle.gd", "MECHANICAL_INTERVAL_LIFECYCLE", ()),
    ("test_workbench_mechanical_material.gd", "WORKBENCH_MECHANICAL_MATERIAL", ("--cumulative-materials",)),
    ("test_workbench_mechanical_retirement.gd", "WORKBENCH_MECHANICAL_RETIREMENT", ()),
    ("test_mechanical_material_view_isolation.gd", "MECHANICAL_MATERIAL_VIEW_ISOLATION", ()),
    ("test_mechanical_persistence_boundaries.gd", "MECHANICAL_PERSISTENCE_BOUNDARIES", ()),
)

APPARATUS = ("tools/mechanical_foundation_010b/qualify_shared.py",
             "tools/mechanical_foundation_010b/qualify_native.py",
             "tools/mechanical_foundation_010b/campaign-request.json",
             ".github/workflows/cumulative-mechanical-foundation-010b.yml")


def apparatus_identity() -> dict[str, str]:
    hashes = {}
    for path in APPARATUS:
        committed = subprocess.check_output(["git", "show", "HEAD:" + path], cwd=ROOT, timeout=60)
        hashes[path] = m5.digest(ROOT / path)
        m5.require(hashes[path] == hashlib.sha256(committed).hexdigest(),
                   "Qualification apparatus differs from exact HEAD: " + path)
    return hashes


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--platform", choices=("linux", "windows"), required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--native-manifest", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    source = m5.source()
    apparatus = apparatus_identity()
    native = m5.native_runtime.verify(ROOT, args.native_manifest.resolve(), args.platform)
    m5.verify_include_manifest(source, native["manifest"])
    build_dir = args.native_manifest.resolve().parent
    supplemental = json.loads((build_dir / "m5-source-inputs.json").read_text())
    receipt = json.loads((build_dir / "build-custody.json").read_text())
    m5.require(supplemental == source, "Same-build supplemental M5 source differs")
    m5.require(receipt.get("ok") is True and
               receipt.get("native_manifest_sha256") == m5.digest(args.native_manifest) and
               receipt.get("m5_source_inputs_sha256") == m5.digest(build_dir / "m5-source-inputs.json"),
               "Same-build native custody differs")
    godot, engine = m5.qualify.prepare_engine(args.godot_archive.resolve())
    godot = Path(godot).resolve()
    backend = json.loads((ROOT / f"godot/addons/godot-rapier2d/runtime-provenance.{args.platform}.json").read_text())
    m5.require(m5.digest(ROOT / backend["artifact"]) == backend["sha256"] and
               engine["binary_sha256"] == backend["godot_sha256"] and
               engine["version"] == backend["godot_version"], "Selected engine/backend identity differs")
    selected_backend = m5.qualify.selected_rapier()
    shutil.copy2(native["library"], ROOT / "godot" / native["runtime_path"])
    m5.require(m5.digest(ROOT / "godot" / native["runtime_path"]) == native["runtime_sha256"],
               "Native overlay byte readback differs")
    m5.write(out / "source.json", source)
    m5.write(out / "runtime.json", {"native": native, "engine": engine,
             "backend_sha256": backend["sha256"], "backend": selected_backend,
             "apparatus": apparatus, "runtime_publication": False})
    prefix = [str(godot), "--headless", "--audio-driver", "Dummy", "--path", str(ROOT / "godot")]
    m5.execute("import", [*prefix, "--editor", "--quit"], out, 600)
    results, errors = [], []
    for filename, marker, flags in CASES:
        label = Path(filename).stem
        command = [*prefix, "--script", "res://tests/" + filename,
                   "--", "--rapier-production-owned", *flags]
        process = m5.qualify.execute(label, command, out, 1200)
        report = None
        reduction = None
        try:
            m5.require(process["status"] == "pass", "Actual engine process failed")
            report = m5.qualify.terminal_report((out / (label + ".log")).read_text(encoding="utf-8"), marker)
            m5.require(report.get("failures") == [], "Actual engine assertions failed")
            if filename == "test_mechanical_persistence_boundaries.gd":
                reduction = persistence.reduce_report(report)
                m5.write(out / (label + ".independent-reduction.json"), reduction)
            m5.write(out / (label + ".terminal.json"), report)
        except (ValueError, KeyError, TypeError, json.JSONDecodeError) as error:
            errors.append({"test": filename, "reason": str(error)})
        results.append({"test": filename, "marker": marker, "arguments": list(flags),
                        "test_sha256": m5.digest(ROOT / "godot/tests" / filename),
                        "process": process, "report": report, "independent_reduction": reduction})
    m5.require(m5.source() == source and apparatus_identity() == apparatus,
               "Source or apparatus changed during execution")
    summary = {"schema": "cybersand.mechanical-foundation-010b.shared.v1", "source": source["commit"],
               "tree": source["tree"], "platform": args.platform, "ok": not errors,
               "results": results, "errors": errors, "native_runtime_sha256": native["runtime_sha256"],
               "backend_sha256": backend["sha256"], "runtime_publication": False,
               "full_m5_qualification": False, "physical_owner_acceptance": False}
    m5.write(out / "shared-campaign.json", summary)
    print(json.dumps({"ok": not errors, "source": source["commit"], "platform": args.platform,
                      "cases": len(results), "errors": errors}, sort_keys=True))
    m5.require(not errors, "Shared mechanical campaign failed; raw receipts retained")


if __name__ == "__main__":
    main()
