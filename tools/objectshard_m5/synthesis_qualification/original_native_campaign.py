#!/usr/bin/env python3
"""Source-bound execution of the 65 original full/native rest comparisons.

A successful command means complete independently readable evidence. Material
custody, protected occupancy and physical equivalence have separate verdicts.
An observed occupancy failure remains FAIL in a successfully recorded campaign.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path

import build_and_run as campaign
from original_motion_campaign import execute_stream, file_sha
from reduce_original_native import MARKER, reduce_log


def run(args, out, report):
    require = campaign.require
    identity = campaign.source()
    platform = "windows" if os.name == "nt" else "linux"
    qualification = args.qualification.resolve()
    qualified = json.loads(qualification.read_text(encoding="utf-8"))
    require(qualified.get("ok") is True and qualified.get("platform") == platform and
            qualified.get("source") == identity["commit"] and qualified.get("tree") == identity["tree"],
            "Passing exact-source owner campaign required before separate native comparison")
    require(json.loads((qualification.parent / "source.json").read_text(encoding="utf-8")) == identity,
            "Comparative source inventory differs from qualified implementation")
    runtime = json.loads((qualification.parent / "runtime-identity.json").read_text(encoding="utf-8"))
    native = campaign.native_runtime.verify(campaign.ROOT, args.native_manifest.resolve(), platform)
    require(native["runtime_sha256"] == runtime["native"]["runtime_sha256"] == qualified["native_runtime_sha256"],
            "Comparative native artifact differs from qualified execution")
    loaded = campaign.ROOT / "godot" / native["runtime_path"]
    require(file_sha(loaded) == native["runtime_sha256"], "Loaded native bytes differ from verified artifact")
    godot, engine = campaign.qualify.prepare_engine(args.godot_archive.resolve())
    require(engine == runtime["engine"], "Comparative engine differs from qualified runtime")
    require(campaign.qualify.selected_rapier() == runtime["selected_rapier"], "Comparative selected backend differs")
    provenance = campaign.ROOT / "godot/addons/godot-rapier2d" / ("runtime-provenance."+platform+".json")
    rapier = json.loads(provenance.read_text())
    mechanical = campaign.ROOT / rapier["artifact"]
    require(file_sha(provenance) == runtime["rapier_manifest_sha256"] and
            file_sha(mechanical) == rapier["sha256"] == qualified["rapier_runtime_sha256"] and
            mechanical.stat().st_size == rapier["size"] and file_sha(godot) == rapier["godot_sha256"],
            "Comparative selected runtime bytes changed")
    campaign.write(out / "source.json", identity)
    campaign.write(out / "runtime-identity.json", runtime)
    report.update(source=identity["commit"], tree=identity["tree"], platform=platform,
        qualification_sha256=file_sha(qualification), engine=engine,
        native_runtime_sha256=native["runtime_sha256"], rapier_runtime_sha256=rapier["sha256"])
    command = [str(godot), "--headless", "--audio-driver", "Dummy", "--path", str(campaign.ROOT / "godot"),
               "--script", "res://tests/test_object_shard_m5_original_native.gd", "--", "--rapier-production-owned"]
    process, log = execute_stream(command, out, args.timeout, "original-native", MARKER)
    report["process"] = process
    require(process.get("joined") is True and not process.get("timed_out") and
            process["returncode"] == 0 and not process["diagnostics"] and process["terminal_count"] == 1,
            "Comparative process incomplete or has unregistered engine errors; raw evidence retained")
    reduction = reduce_log(log, run_adverse=True)
    require(reduction.get("campaign_execution_completed") is True and reduction.get("matched_executions") == 0 and
            reduction.get("partial_original_ids") == 65 and reduction.get("actual_trajectories") == 130 and
            reduction.get("actual_native_intervals") == 15600 and reduction.get("physical_disposition") == "INCONCLUSIVE",
            "Incomplete comparative population or relabelled original matching")
    require(len(reduction["executions"]) == 130 and
            all(row["material_custody"] == "PASS" for row in reduction["executions"]),
            "Actual material custody did not pass independent review")
    require(all(pair["native_motion_law"]=="original_60_ballistic" and
                pair["native_law_observation"]=="actual_native_metadata" and
                pair["native_q256_gravity_cells_s2"]==60 for pair in reduction["pairs"]),
            "Production comparison did not observe the selected exact-60 ballistic motion law")
    campaign.write(out / "independent-original-native.json", reduction)
    require(campaign.source() == identity and file_sha(loaded) == native["runtime_sha256"] and
            file_sha(mechanical) == rapier["sha256"] and file_sha(godot) == rapier["godot_sha256"],
            "Source/runtime moved during original-ID comparative execution")
    report.update(execution_complete=True, evidence_reduction="PASS", material_custody="PASS",
        physical_execution_disposition=reduction["physical_execution_disposition"],
        occupancy_qualification=reduction["occupancy_qualification"],
        physical_predicate_failures=reduction["physical_predicate_failures"],
        partial_original_ids=65, actual_trajectories=130, actual_native_intervals=15600,
        adverse_controls=len(reduction["adverse_rejections"]),
        maximum_constituent_com_difference_cells=max(
            row["constituent_com_difference_cells"]["maximum"] for row in reduction["pairs"]),
        full_gravity_cells_s2=60, native_q256_gravity_cells_s2=60,
        native_motion_law="original_60_ballistic",historical_input_native_q256_gravity_cells_s2=126.5625,
        independent_reduction_sha256=file_sha(out / "independent-original-native.json"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("godot-archive", "qualification", "native-manifest", "output"):
        parser.add_argument("--"+name, type=Path, required=True)
    parser.add_argument("--timeout", type=int, default=2400)
    args = parser.parse_args()
    campaign.require(60 <= args.timeout <= 3600, "Comparative process budget outside admitted range")
    out = args.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.m5.original-native-campaign.v1", "execution_complete": False,
        "evidence_reduction": "NOT_RUN", "physical_execution_disposition": "NOT_RUN",
        "material_custody": "NOT_RUN", "occupancy_qualification": "NOT_RUN",
        "original_405_fully_matched": "NOT_RUN", "representation_equivalence": "INCONCLUSIVE",
        "accepted": False, "disposition": "EXPERIMENTAL_DRAFT_HOLD", "owner_physical_acceptance": False,
        "workflow_success_scope": "Complete readable comparative execution; protected-occupancy failures remain explicit"}
    try:
        run(args, out, report)
    except Exception as error:
        report.update(evidence_reduction="FAIL", error=type(error).__name__+": "+str(error))
        raise
    finally:
        campaign.write(out / "original-native-campaign.json", report)
        print("M5_ORIGINAL_NATIVE_CAMPAIGN "+json.dumps(report, sort_keys=True), flush=True)


if __name__ == "__main__":
    main()
