#!/usr/bin/env python3
"""Compiler experiment over exact Q emitted HLSL, preserving complete bodies.

Share only identical pure coordinate expressions from the authenticated
building body, then independently measure the added flair-body expressions. This is a source-level compiler
mechanism experiment. Neither transformed input was emitted by Godot and no
rendering parity or application admission is claimed. Baseline trials must
reproduce whole actual Q DXBC; altered inputs must retain the original
helper's whole-DXBC refusal against Q. Only subsequent actual-engine emitted
programs, original numerical controls and Main60 may qualify an application.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/ci"))
sys.path.insert(0, str(ROOT / "tools/admission_003/material_domain"))
import angle_program_probe as probe
import compiler_common_terms as building_common
from download_godot_custody import extract
from performance_history import GitHub, strict_json

APPLICATION = "3be9720fdae430086f5cc2b96c4241f6fa57e5d5"
TREE = "20ab9a6ac9f48d7e437bf476e2f62f9fd65105f0"
ARTIFACT = 16288919309
RUN = 48309818274
ARTIFACT_NAME = "completion-002-main-off-r1-" + APPLICATION + "-48309818274-1"
ARCHIVE_SHA256 = "6d20117255c28bb57ac4b76cbbb975dbec5d720cacacc43277169bd8946b3e0e"
ARCHIVE_BYTES = 650617
INPUT_SHA256 = "8dfbd46051f6765c39faf2ed7966eefb2e077f4877fd45bfdbd8d25b04a3f342"
DXBC_SHA256 = "fd9f557c1d95163ebe23927ad637a5b834c43985bf560d61e451ae24b1a50f7f"
COMPILER_SHA256 = "e37a92636c21318c95894fa24d779db124f8923f4e77b2f35714275cf81a32f7"
FUNCTIONS = {
    "building": ("f_m_apply_building_finish_float4_int__m_BuildGeometry",
                 "351a3cad3e89b76e6bdf33f3fb2310dd300d0d12ca940d3487fd3da5f6829f9a"),
    "flair": ("f_m_apply_material_flair_float4_int_int",
              "816ee30c08a7fd58ef47d56672fd352b9227a0a3c8b1a5db55c0044ae0a87236"),
    "structured": ("f_m_apply_structured_fill_float4_int_int_int4_float4",
                   "49a11e1634c32e794ae735d4dbf98d2f8c1089e8ed562bd9243eca88429ee346"),
}
ORDER = ["baseline", "building", "combined", "combined", "building", "baseline"]


def sha(data):
    return hashlib.sha256(data).hexdigest()


def require(condition, message):
    if not condition:
        raise ValueError(message)


# Literal repeated expressions in Q's actual emitted flair body. Inserting the
# prelude immediately inside the original legacy selector keeps all material
# bypasses (132..197) unchanged, including future out-of-range behavior.
FLAIR_TERMS = (
    ("pixel_hash", "f_m_cheap_hash(_m_pixel)", 12,
     "((_m_flair == 3) || (_m_flair == 10) || (_m_flair == 11) || (_m_flair == 12) || (_m_flair == 13) || (_m_flair == 23) || (_m_flair == 25) || (_m_flair == 29) || (_m_flair == 32) || (_m_flair == 40) || ((_m_flair == 45) && (_m_material_id != 61)) || ((_m_flair == 50) && (_m_condition > 0.000500000024)))"),
    ("floor_hash_2", "f_m_cheap_hash(floor((_m_pixel / 2.0)))", 5,
     "((_m_flair == 8) || (_m_flair == 33) || (_m_flair == 44) || (((_m_flair == 4) || (_m_flair == 5)) && (_m_condition > 0.0199999996)))"),
    ("noise_6", "f_m_value_noise((_m_pixel / 6.0))", 2,
     "(((_m_flair == 4) || (_m_flair == 5)) && (_m_condition > 0.0199999996))"),
    ("noise_2_5", "f_m_value_noise(((_m_pixel / 2.5) + float2(13.0, 13.0)))", 2,
     "(((_m_flair == 4) || (_m_flair == 5)) && (_m_condition > 0.0199999996))"),
    ("noise_9", "f_m_value_noise((_m_pixel / 9.0))", 2,
     "((_m_flair == 11) || (_m_flair == 48))"),
)


def diagnostic_input(raw, arm):
    require(sha(raw) == INPUT_SHA256, "Only authenticated exact Q emitted input is admitted")
    if arm == "baseline":
        return raw, None
    require(arm in {"building", "combined"}, "Unknown complete-body factoring arm")
    building, building_proof = building_common.diagnostic_input(raw, "common")
    if arm == "building":
        return building, {"building": building_proof, "flair": None}
    text = building.decode("utf-8")
    function, body_sha = FUNCTIONS["flair"]
    prefix = "float4 " + function + "("
    require(text.count(prefix) == 1, "Missing or duplicate exact flair function")
    begin = text.index("{", text.index(prefix)); depth, end = 1, begin + 1
    while depth and end < len(text):
        depth += (text[end] == "{") - (text[end] == "}")
        end += 1
    original = text[begin:end]
    require(depth == 0 and sha(original.encode()) == body_sha, "Pinned flair body differs")
    require("_c005_flair_" not in text, "Temporary names conflict with original program")
    body, prelude, changes = original, [], []
    for label, expression, count, predicate in FLAIR_TERMS:
        variable = "_c005_flair_" + label
        require(body.count(expression) == count, "Exact repeated flair inventory differs: " + label)
        prelude += ["float %s = 0.0;" % variable,
                    "if (%s) { %s = %s; }" % (predicate, variable, expression)]
        body = body.replace(expression, variable)
        changes.append({"literal_expression": expression, "guard": predicate,
                        "original_calls": count, "shared_calls": 1})
    restored = body
    for label, expression, _, _ in FLAIR_TERMS:
        restored = restored.replace("_c005_flair_" + label, expression)
    require(restored == original, "Original flair body cannot be reconstructed exactly")
    selector = "switch ((_m_flair / 8)) {"
    require(body.count(selector) == 1, "Original legacy selector differs")
    # The insertion is inside the already-proved original legacy else, not at
    # function entry. No bypassed material evaluates additional noise calls.
    replacement = body.replace(selector, "\n".join(prelude) + "\n" + selector)
    result = (text[:begin] + replacement + text[end:]).encode()
    require(result[:begin] == text[:begin].encode()
            and result[begin + len(replacement.encode()):] == text[end:].encode(),
            "Text outside the exact flair body changed")
    return result, {"building": building_proof,
                    "flair": {"function": function, "original_body_sha256": body_sha,
                              "changes": changes, "original_body_reconstruction_exact": True,
                              "guard_scope": "original legacy selector plus exact flair IDs, material61 exclusion and original condition thresholds"},
                    "complete_case_bodies_retained": True,
                    "original_arithmetic_expressions_retained": True,
                    "application_candidate": False, "actual_engine_emitted_candidate": False}


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")


def source_identity(expected):
    observed = probe.source_identity(expected)
    paths = [Path(__file__).relative_to(ROOT).as_posix(),
             ".github/workflows/admission-003-completion-005-common-flair.yml",
             "tools/admission_003/completion_005/compiler_common_terms.py",
             "tools/admission_003/completion_005/compiler_attribution.py"]
    require(subprocess.check_output(["git", "diff", "HEAD", "--", *paths], cwd=ROOT, timeout=30) == b"",
            "Diagnostic implementation has uncommitted changes")
    observed["attribution_inputs"] = {path: probe.identity(ROOT / path) for path in paths}
    return observed


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    require(os.name == "nt", "Actual Windows required")
    source = source_identity(args.expected_source)
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.completion005.compiler-building-flair-common-terms.v1", "status": "running",
              "observer_source": source, "application_source": APPLICATION, "application_tree": TREE,
              "application_admission": False, "rendering_parity": False, "physical_acceptance": False,
              "scope": __doc__, "order": ORDER, "original_api_watchdog_seconds": 180,
              "maximum_trials": probe.MAX_TRIALS, "trials": []}
    receipt = out / "common-flair.json"
    write_json(receipt, report)
    try:
        client = GitHub(os.environ["GITHUB_TOKEN"], timeout=300)
        metadata = client.json(f"/repos/techrote/cybersand/actions/artifacts/{ARTIFACT}")
        require(metadata.get("id") == ARTIFACT and metadata.get("name") == ARTIFACT_NAME
                and metadata.get("size_in_bytes") == ARCHIVE_BYTES and metadata.get("expired") is False
                and metadata.get("digest") == "sha256:" + ARCHIVE_SHA256
                and metadata.get("workflow_run", {}).get("head_sha") == APPLICATION
                and metadata.get("workflow_run", {}).get("id") == RUN,
                "Original Q artifact provider identity differs")
        raw_zip = client.request(f"/repos/techrote/cybersand/actions/artifacts/{ARTIFACT}/zip", limit=2*1024*1024)
        require(len(raw_zip) == ARCHIVE_BYTES and sha(raw_zip) == ARCHIVE_SHA256,
                "Original Q raw artifact differs")
        (out / "original-artifact.zip").write_bytes(raw_zip)
        write_json(out / "original-provider-metadata.json", metadata)
        root = out / "original"
        extract(raw_zip, root)
        original = root / "completion-002-program-off"
        original_stages = strict_json((original / "api/stages.json").read_bytes())
        require(original_stages["source"]["commit"] == APPLICATION
                and original_stages["source"]["tree"] == TREE and original_stages["status"] == "observed",
                "Original actual-program source or stage evidence differs")
        raw = (original / "extracted/program-000/input.hlsl").read_bytes()
        expected = original / "extracted/program-000/pixels-0.dxbc"
        require(sha(raw) == INPUT_SHA256 and sha(expected.read_bytes()) == DXBC_SHA256,
                "Original exact emitted input or complete cached bytecode differs")
        compiler = Path(os.environ["SystemRoot"]) / "System32/D3DCompiler_47.dll"
        compiler_id = probe.identity(compiler)
        require(compiler_id["sha256"] == COMPILER_SHA256
                and original_stages["compiler"]["sha256"] == COMPILER_SHA256,
                "Current diagnostic compiler differs from Q's actual loaded compiler")
        report["compiler"] = compiler_id
        require(probe.build(SimpleNamespace(expected_source=args.expected_source, output=out / "build")) == 0,
                "Actual diagnostic helper did not build")
        build = strict_json((out / "build/build.json").read_bytes())
        executable = Path(build["executable"]["path"])
        require(len(ORDER) <= probe.MAX_TRIALS, "Diagnostic population exceeds original bounded capacity")
        for index, arm in enumerate(ORDER):
            directory = out / f"{index:02d}-{arm}"
            directory.mkdir()
            content, transformation = diagnostic_input(raw, arm)
            input_path = directory / "input.hlsl"
            input_path.write_bytes(content)
            output = directory / "compiled.dxbc"
            log = directory / "stdout.jsonl"
            command = [str(executable), str(input_path), str(expected), str(output), str(compiler), "WARP"]
            trial = {"arm": arm, "input": probe.identity(input_path), "transformation": transformation,
                     "watchdog_seconds": 180, "command": command, "application_candidate": False}
            began = time.perf_counter()
            with log.open("wb") as stream:
                code, timed_out = probe.bounded_process(command, cwd=directory, stdout=stream, timeout=180)
            trial.update(returncode=code, timeout=timed_out, elapsed_seconds=time.perf_counter()-began,
                         log=probe.identity(log))
            report["trials"].append(trial)
            write_json(receipt, report)
            events = [json.loads(line) for line in log.read_text(encoding="utf-8").splitlines()]
            trial["events"] = events
            phases = [event for event in events if event.get("event") == "phase_end"]
            identities = [event for event in events if event.get("event") == "entire_dxbc_identity"]
            configurations = [event for event in events if event.get("event") == "configuration"]
            require(not timed_out and phases and phases[0]["phase"] == "D3DCompile"
                    and phases[0]["hresult"] == 0 and len(identities) == len(configurations) == 1,
                    "Actual bounded compiler trial failed")
            require(Path(configurations[0]["loaded_compiler"]).resolve() == compiler.resolve(),
                    "Actual diagnostic loaded compiler differs")
            if arm == "baseline":
                require(code == 0 and identities[0]["equal"] is True
                        and sha(output.read_bytes()) == DXBC_SHA256,
                        "Baseline failed whole Q bytecode reproduction")
            else:
                failures = [event for event in events if event.get("event") == "failure"]
                require(code == 1 and identities[0]["equal"] is False and len(failures) == 1
                        and failures[0]["reason"] == "Compiler did not reproduce entire actual cache DXBC",
                        "Changed compiler input must retain exact whole-Q bytecode-identity rejection")
            trial["compiled"] = probe.dxbc(output.read_bytes())
            trial["compiler_seconds"] = phases[0]["wall_seconds"]
            require(probe.identity(compiler) == compiler_id and probe.identity(executable) == build["executable"]
                    and input_path.read_bytes() == content, "Diagnostic input changed during execution")
            write_json(receipt, report)
        require(source_identity(args.expected_source) == source, "Observer source changed")
        report["status"] = "observed"
    except Exception as error:
        # Never emit repository tokens or signed URLs in an exception string.
        report.update(status="failed", error_type=type(error).__name__,
                      error=str(error) if isinstance(error, ValueError) else "External operation failed; inspect retained bounded logs")
    write_json(receipt, report)
    print(json.dumps({"status":report["status"],"trials":len(report["trials"]),"receipt":str(receipt)}))
    return int(report["status"] != "observed")


if __name__ == "__main__":
    raise SystemExit(main())
