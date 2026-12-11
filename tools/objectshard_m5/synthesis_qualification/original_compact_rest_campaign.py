#!/usr/bin/env python3
"""Source-bound all65 compact admission census and fixed15 original rest pairs.

Complete independently readable execution and physical acceptance are separate.
This campaign preserves every original405 identity and reports zero exact matches.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path

import build_and_run as campaign
from original_motion_campaign import execute_stream, file_sha
from reduce_original_compact_rest import MARKER, reduce_log


def run(args, out, report):
    require = campaign.require
    identity = campaign.source()
    platform = "windows" if os.name == "nt" else "linux"
    qualification = args.qualification.resolve()
    qualified = json.loads(qualification.read_text(encoding="utf-8"))
    require(qualified.get("ok") is True and qualified.get("platform") == platform and
            qualified.get("source") == identity["commit"] and qualified.get("tree") == identity["tree"],
            "Passing exact-source owner campaign required before compact-rest comparison")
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
               "--script", "res://tests/test_object_shard_m5_original_compact_rest.gd", "--", "--rapier-production-owned"]
    process, log = execute_stream(command, out, args.timeout, "original-compact-rest", MARKER)
    report["process"] = process
    require(process.get("joined") is True and not process.get("timed_out") and
            process["returncode"] in (0, 1) and not process["diagnostics"] and process["terminal_count"] == 1,
            "Compact-rest process incomplete or has unregistered engine errors; raw evidence retained")
    reduction = reduce_log(log, run_adverse=True)
    require(reduction.get("campaign_execution_completed") is True and
            reduction.get("original405_matched_executions") == 0 and
            reduction.get("admission_count") == 65 and reduction.get("paired_case_count") == 15,
            "Incomplete comparative population or relabelled original matching")
    expected_exit = 1 if reduction["physical_execution_disposition"] == "FAIL" else 0
    require(process["returncode"] == expected_exit, "Actual process exit contradicts physical trajectory outcomes")
    campaign.write(out / "independent-original-compact-rest.json", reduction)
    require(campaign.source() == identity and file_sha(loaded) == native["runtime_sha256"] and
            file_sha(mechanical) == rapier["sha256"] and file_sha(godot) == rapier["godot_sha256"],
            "Source/runtime moved during original-rest execution")
    report.update(execution_complete=True, evidence_reduction="PASS",
        physical_execution_disposition=reduction["physical_execution_disposition"],
        admission_count=65, paired_case_count=15,
        actual_engine_assertions=reduction["actual_engine_assertions"],
        admission_dispositions=reduction["admission_dispositions"], refusal_reasons=reduction["refusal_reasons"],
        adverse_controls=len(reduction["adverse_rejections"]),
        independent_reduction_sha256=file_sha(out / "independent-original-compact-rest.json"))
    if "admission_contract" in reduction:
        report["admission_contract"]=reduction["admission_contract"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("godot-archive", "qualification", "native-manifest", "output"):
        parser.add_argument("--"+name, type=Path, required=True)
    parser.add_argument("--timeout", type=int, default=2400)
    args = parser.parse_args()
    campaign.require(60 <= args.timeout <= 3600, "Comparative process budget outside admitted range")
    out = args.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.m5.original-compact-rest-campaign.v1", "execution_complete": False,
        "evidence_reduction": "NOT_RUN", "physical_execution_disposition": "NOT_RUN",
        "original405_matched_executions": 0, "original_405_fully_matched": "NOT_RUN",
        "representation_equivalence": "INCONCLUSIVE_NO_TOLERANCE", "accepted": False,
        "disposition": "EXPERIMENTAL_DRAFT_HOLD", "owner_physical_acceptance": False,
        "workflow_success_scope": "Complete readable admission and comparative execution; physical failures remain explicit"}
    try:
        run(args, out, report)
    except Exception as error:
        report.update(evidence_reduction="FAIL", error=type(error).__name__+": "+str(error))
        raise
    finally:
        campaign.write(out / "original-compact-rest-campaign.json", report)
        print("M5_ORIGINAL_COMPACT_REST_CAMPAIGN "+json.dumps(report, sort_keys=True), flush=True)


if __name__ == "__main__":
    main()
