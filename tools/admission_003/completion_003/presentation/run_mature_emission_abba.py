#!/usr/bin/env python3
"""Actual Windows Mature-rest shader comparison; original literal1200 supervisor."""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import sys
import time

ROOT = Path(__file__).resolve().parents[4]
HERE = Path(__file__).resolve().parent
SHARED = HERE.parents[1] / "completion_002/presentation"
sys.path[:0] = [str(SHARED), str(SHARED.parent / "qualification")]
import run_candidate_controls as candidate
from isolated_cli import fresh_environment, PROFILE_KEYS
import readback_mature_emission
import probe_foundation_display_split as presentation

runner, windows = candidate.runner, candidate.windows
BASELINE = "3eaefc2ce57816832a5d9854bb4e7adf1126b1f3"
REFERENCE_SHA = "35935a4e0d3793abc5e04bfa9b93eafb8f1e33a6ed55d178ee502ebf770fd62d"
OBSERVER_PATHS = (
    "tools/admission_003/completion_003/presentation/mature_emission_abba.gd",
    "tools/admission_003/completion_003/presentation/readback_mature_emission.py",
    "tools/admission_003/completion_003/presentation/run_mature_emission_abba.py",
    "tools/admission_003/completion_002/presentation/region_abba.gd",
    "tools/admission_003/completion_002/presentation/readback_region.py",
    "tools/admission_003/completion_002/presentation/readback.py",
    "tools/ci/probe_foundation_display_split.py",
    "godot/tests/probe_empty_emission_inputs.gd",
    "godot/tests/probe_foundation_emission_hotpath.gd",
    "godot/tests/hdr_framebuffer_readback.gd",
)


def source_identity(expected):
    value = candidate.source_identity(expected)
    candidate.require(not windows.git(ROOT, "diff", "HEAD", "--", *OBSERVER_PATHS).strip(),
                      "Uncommitted observer changes")
    candidate.require(all(windows.git(ROOT,"ls-files","--",path).decode().strip()==path for path in OBSERVER_PATHS),
                      "Observers must be committed")
    value["observer_inputs"] = {path: runner.sha256(ROOT / path) for path in OBSERVER_PATHS}
    return value


def read_input_controls(path, *, expected_shader, expected_driver="opengl3_angle"):
    with Path(path).open("rb") as handle:
        raw = handle.read(16 * 1024 * 1024 + 1)
    candidate.require(len(raw) <= 16 * 1024 * 1024, "Live-input log exceeds16MiB bound")
    text = raw.decode("utf-8", errors="strict")
    def records(prefix):
        return [readback_mature_emission.strict_json(line[len(prefix):].encode()) for line in text.splitlines() if line.startswith(prefix)]
    hdr = records("EMPTY_EMISSION_HDR_READBACK_CONTROL ")
    candidate.require(len(hdr)==1 and presentation.hdr_readback_control_complete(
        "FOUNDATION_HDR_READBACK_CONTROL "+json.dumps(hdr[0])), "Original lossless HDR control failed")
    footers, rows = records("EMPTY_EMISSION_INPUTS "), records("EMPTY_EMISSION_INPUT_ROW ")
    names = ["default_empty_extremes","in_place_hdr_emission","in_place_curve","in_place_live_flair",
             "projection_disabled","fractional_projection","negative_zero_input_bits","nonfinite_unused_input_bits",
             "infinite_curve_finite_result","replacement_texture","luminous_172_mixed_samples","wrong_size_full_path",
             "rebind_exact_size","in_place_restore"]
    candidate.require(len(footers)==1 and footers[0].get("failures")==0 and footers[0].get("rows")==14
        and footers[0].get("candidate_sha256")==expected_shader and footers[0].get("reference_sha256")==REFERENCE_SHA
        and footers[0].get("reference_source")==BASELINE and footers[0].get("driver")==expected_driver
        and footers[0].get("renderer") and footers[0].get("physical_acceptance") is False
        and [r.get("name") for r in rows]==names, "Additive live-input population/source/actual driver missing")
    for row in rows:
        candidate.require(row.get("program_size")==([8,512] if row["name"]=="wrong_size_full_path" else [4,256])
            and row.get("replaced") is (row["name"] in ("replacement_texture","wrong_size_full_path","rebind_exact_size"))
            and all(isinstance(row.get(key),str) and len(row[key])==64 for key in ("program_sha256","plane_sha256")),
            "Program binding/size or input custody missing")
        a,b = row.get("reference",{}),row.get("candidate",{})
        candidate.require(row.get("exact") is True and row.get("finite") is True
            and a.get("sha256")==a.get("first_draw_sha256")==b.get("sha256")==b.get("first_draw_sha256")
            and isinstance(a.get("sha256"),str) and len(a["sha256"])==64
            and all(v.get("format")==11 and v.get("natural_drawn_frame_delta",0)>0
                    and len(v.get("natural_frame_intervals_usec",[]))==3 and len(v.get("draw_sync_usec",[]))==1 for v in (a,b)),
            "Live-input HDR mismatch or unreturned first frame: "+str(row.get("name")))
    by_name = {r["name"]:r["reference"]["sha256"] for r in rows}
    for a,b in ((names[0],names[1]),(names[1],names[2]),(names[2],names[3]),(names[3],names[10])):
        candidate.require(by_name[a]!=by_name[b], "Adverse live emission/curve/flair/luminous change was invisible")
    candidate.require(by_name[names[0]]==by_name[names[-1]], "Restoration did not return original output")
    return {"status":"passed","rows":14,"shader_sha256":expected_shader,"reference_sha256":REFERENCE_SHA,
            "raw_log_sha256":runner.sha256(Path(path)),"physical_acceptance":False}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--native-candidate", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--controls-only", action="store_true")
    args = parser.parse_args(argv)
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    receipt = out / "supervisor.json"
    report = {"schema":"cybersand.mature-rest-emission.supervisor.v1", "status":"running", "cases":[],
              "errors":[], "admission":False, "original_mature_qualified":False, "physical_acceptance":False,
              "run_id":os.environ.get("GITHUB_RUN_ID"), "attempt":os.environ.get("GITHUB_RUN_ATTEMPT"),
              "scope":"One same-world actual Main candidate/B/B/candidate emission comparison after original growth/rest; no full Mature admission"}
    runner.write_json(receipt, report)
    began = time.monotonic()
    try:
        candidate.require(sys.platform=="win32", "Actual Windows host required")
        with windows.metadata_budget():
            report["source"] = source_identity(args.expected_source)
            report["runtime"] = windows.verify_retained_runtime(ROOT, native_candidate=args.native_candidate.resolve())
            native_sha = report["runtime"]["cybersand_runtime"]["sha256"]
            godot, report["engine"] = windows.prepare_godot(args.godot_archive.resolve())
            reference = out / "frozen-b-emission.gdshader"
            reference.write_bytes(windows.git(ROOT,"show",BASELINE+":godot/shaders/material_emission.gdshader"))
            candidate.require(runner.sha256(reference)==REFERENCE_SHA, "Frozen B emission source differs")
        report["reference_emission"] = {"source":BASELINE,"sha256":REFERENCE_SHA}
        observer = HERE / "mature_emission_abba.gd"
        script = "res://tests/probe_empty_emission_inputs.gd" if args.controls_only else str(observer)
        name = "probe_empty_emission_inputs" if args.controls_only else "mature_rest_emission_abba"
        cases = [runner.Case("import",("--editor","--quit"),1200.0,3.0),
                 runner.Case(name,("--rendering-driver","opengl3_angle","--script",script),
                             1200.0,240.0,requires_display=True)]
        report["controls_only"] = args.controls_only
        for index, case in enumerate(cases):
            directory = out / f"{index:02d}-{case.name}"
            directory.mkdir()
            base = {key:value for key,value in os.environ.items() if not key.startswith(("CYBERSAND_","MEGAFLORA_","ARCHITECTURE_"))}
            env = fresh_environment(out / "profiles",str(index),base)
            env.update(CYBERSAND_SOURCE_REVISION=args.expected_source,CYBERSAND_CI_WATCHDOG_SCALE="1",
                       CYBERSAND_PALETTE_STATIC_REGION_TRACE="0",CYBERSAND_MATURE_EMISSION_REFERENCE=str(reference),
                       CYBERSAND_EMPTY_EMISSION_REFERENCE=str(reference),
                       CYBERSAND_MATURE_EMISSION_ABBA_OUTPUT=str(directory / "observations"),
                       **runner.native_qualification_environment(native_sha,args.expected_source))
            process, failed = runner.run_case(str(godot),case,directory,"preflight" if index==0 else "diagnostic",env=env)
            report["cases"].append({"case":runner.case_dict(case),"process":process,"failed":failed,
                                    "profile_roots":{key:env[key] for key in PROFILE_KEYS},
                                    "log_sha256":runner.sha256(directory / process["log"])})
            runner.write_json(receipt,report)
            candidate.require(not failed and process.get("natural_completion") is True,"Original supervisor rejected "+case.name)
            if index and args.controls_only:
                report["readback"] = read_input_controls(directory / process["log"],
                    expected_shader=runner.sha256(ROOT / "godot/shaders/material_emission.gdshader"))
                runner.write_json(out / "readback.json",report["readback"])
            elif index:
                report["readback"] = readback_mature_emission.readback(directory / "observations/mature-emission-abba.json",
                    expected_source=args.expected_source,expected_native=native_sha,expected_observer=runner.sha256(observer),
                    expected_shared_observer=runner.sha256(SHARED / "region_abba.gd"),
                    expected_emission=runner.sha256(ROOT / "godot/shaders/material_emission.gdshader"))
                runner.write_json(out / "readback.json",report["readback"])
        with windows.metadata_budget():
            candidate.require(source_identity(args.expected_source)==report["source"],"Source/runtime changed during comparison")
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__+": "+str(error))
    report["seconds"] = time.monotonic()-began
    runner.write_json(receipt,report)
    print({"status":report["status"],"errors":report["errors"]})
    return int(report["status"]!="passed")


if __name__=="__main__":
    raise SystemExit(main())
