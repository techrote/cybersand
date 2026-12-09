#!/usr/bin/env python3
"""Compiler experiment over exact Q emitted HLSL, preserving complete bodies.

Measure guarded common evaluation of the nine original flair FBM calls,
after the actual-engine-observed exact building common-expression mechanism. This is a source-level compiler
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
ORDER = ["baseline", "building", "fbm", "fbm", "building", "baseline"]


def sha(data):
    return hashlib.sha256(data).hexdigest()


def require(condition, message):
    if not condition:
        raise ValueError(message)


# Each original argument is copied literally, including decimal constants and
# parentheses. The coordinates depend only on unchanged scalar inputs and pure
# presentation-time values. No coordinate reads or writes colour or a texture.
FIRST = (
    (13, "(_m_condition > 0.0199999996)", "vec2_ctor((_m_pixel.x / 3.0), ((_m_pixel.y / 2.0) + (_m_t3659 * 2.5999999)))"),
    (17, "true", "((_m_pixel / 2.29999995) + float2(11.0, 4.0))"),
    (30, "true", "vec2_ctor((_m_pixel.x / 4.0), ((_m_pixel.y / 2.5999999) + (_m_t3726 * 3.4000001)))"),
    (31, "true", "((_m_pixel / 6.5) + (_m_drift3734 * 0.150000006))"),
    (34, "true", "((_m_pixel / 9.0) + vec2_ctor((_m_t3755 * 0.0500000007), (_m_t3755 * 0.170000002)))"),
    (35, "true", "vec2_ctor(((_m_pixel.x / 6.0) + sin(((_m_t3762 * 0.400000006) + (_m_pixel.y * 0.0799999982)))), ((_m_pixel.y / 5.0) + (_m_t3762 * 0.899999976)))"),
    (39, "true", "((_m_pixel / 3.0) + vec2_ctor(((f_m_presentation_time() * _m_speed3793) * 2.0), 0.0))"),
)
SECOND = (
    (31, "true", "(((_m_pixel / 3.5) - (_m_drift3734 * 0.400000006)) + float2(11.0, 11.0))"),
    (34, "true", "((_m_pixel / 4.0) + vec2_ctor((sin(((_m_t3755 * 0.300000012) + (_m_pixel.y * 0.0500000007))) * 0.800000012), (_m_t3755 * 0.319999993)))"),
)
HOISTS = (
    (13, "float", "_m_t3659", "f_m_presentation_time()"),
    (30, "float", "_m_t3726", "f_m_presentation_time()"),
    (31, "float", "_m_t3732", "f_m_presentation_time()"),
    (31, "float2", "_m_drift3734", "vec2_ctor((_m_t3732 * 0.349999994), (_m_t3732 * 0.119999997))"),
    (34, "float", "_m_t3755", "f_m_presentation_time()"),
    (35, "float", "_m_t3762", "f_m_presentation_time()"),
)
SPEED = """float s10d6 = {0};
if ((_m_material_id == 12))
{
(s10d6 = 0.180000007);
}
else
{
(s10d6 = 0.0949999988);
}
float _m_speed3793 = s10d6;"""


def diagnostic_input(raw, arm):
    require(sha(raw) == INPUT_SHA256, "Only authenticated exact Q emitted input is admitted")
    if arm == "baseline":
        return raw, None
    require(arm in {"building", "fbm"}, "Unknown guarded FBM discriminator arm")
    literal, literal_proof = building_common.diagnostic_input(raw, "common")
    if arm == "building":
        return literal, {"building_common": literal_proof, "guarded_fbm": None}
    text = literal.decode("utf-8")
    function, body_sha = FUNCTIONS["flair"]
    prefix = "float4 " + function + "("
    require(text.count(prefix) == 1, "Missing or duplicate exact flair function")
    begin = text.index("{", text.index(prefix)); depth, end = 1, begin + 1
    while depth and end < len(text):
        depth += (text[end] == "{") - (text[end] == "}")
        end += 1
    original = text[begin:end]
    require(depth == 0 and sha(original.encode()) == body_sha and "_c005_fbm_" not in text,
            "Pinned original flair body or temporary name inventory differs")
    body, prelude, restoration, changes = original, [], [], []
    for index, (flair, kind, variable, expression) in enumerate(HOISTS):
        statement = kind + " " + variable + " = " + expression + ";"
        require(body.count(statement) == 1, "Original parameter evaluation differs: " + variable)
        marker = "/* c005 moved parameter %d */" % index
        body = body.replace(statement, marker); restoration.append((marker, statement))
        initial = "0.0" if kind == "float" else "float2(0.0, 0.0)"
        prelude += [kind + " " + variable + " = " + initial + ";",
                    "if (_m_flair == %d) { %s = %s; }" % (flair, variable, expression)]
    require(body.count(SPEED) == 1, "Original material-bound speed branch differs")
    marker = "/* c005 moved material speed */"
    body = body.replace(SPEED, marker); restoration.append((marker, SPEED))
    prelude += ["float _m_speed3793 = 0.0;", "if (_m_flair == 39) {",
                SPEED.replace("float _m_speed3793 =", "_m_speed3793 ="), "}"]
    for label, operations in (("first", FIRST), ("second", SECOND)):
        argument = "_c005_fbm_" + label + "_argument"
        needed = "_c005_fbm_" + label + "_needed"
        value = "_c005_fbm_" + label
        prelude += ["float2 " + argument + " = float2(0.0, 0.0);", "bool " + needed + " = false;"]
        for flair, predicate, expression in operations:
            call = "f_m_fbm3(" + expression + ")"
            require(body.count(call) == 1, "Original FBM argument differs: flair%d" % flair)
            # Unique restoration marker lets the complete original body replay
            # byte-for-byte even though several sites share one result name.
            marker = "/* c005 original fbm %s %d */" % (label, flair)
            replacement = value + marker
            body = body.replace(call, replacement); restoration.append((replacement, call))
            guard = "(_m_flair == %d) && (%s)" % (flair, predicate)
            prelude += ["if (%s) { %s = true; %s = %s; }" % (guard, needed, argument, expression)]
            changes.append({"flair": flair, "guard": guard, "literal_argument": expression, "result": value})
        prelude += ["float " + value + " = 0.0;", "if (%s) { %s = f_m_fbm3(%s); }" % (needed, value, argument)]
    restored = body
    for replacement, statement in restoration:
        require(restored.count(replacement) == 1, "Lost original body restoration marker")
        restored = restored.replace(replacement, statement)
    require(restored == original, "Complete original body cannot be reconstructed")
    selector = "switch ((_m_flair / 8)) {"
    require(body.count(selector) == 1, "Original legacy selector differs")
    replacement = body.replace(selector, "\n".join(prelude) + "\n" + selector)
    result = (text[:begin] + replacement + text[end:]).encode()
    require(result[:begin] == text[:begin].encode()
            and result[begin + len(replacement.encode()):] == text[end:].encode(),
            "Text outside the exact flair body changed")
    require(replacement.count("f_m_fbm3(") == 2 and original.count("f_m_fbm3(") == 9,
            "Exact nine-to-two FBM source inventory differs")
    return result, {"building_common": literal_proof,
                    "guarded_fbm": {"function": function, "original_body_sha256": sha(original.encode()),
                                    "original_body_reconstruction_exact": True, "changes": changes,
                                    "original_call_count": 9, "common_call_count": 2,
                                    "original_parameter_evaluations_retained": True,
                                    "arithmetic_parentheses_constants_and_per_branch_call_counts_retained": True,
                                    "independent_pure_evaluations_moved_before_colour_only_operations": True,
                                    "original_flair13_burn_guard_retained": True,
                                    "legacy_material_bypass_retained": True},
                    "application_candidate": False, "actual_engine_emitted_candidate": False}


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")


def source_identity(expected):
    observed = probe.source_identity(expected)
    paths = [Path(__file__).relative_to(ROOT).as_posix(),
             ".github/workflows/admission-003-completion-005-flair-fbm.yml",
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
    report = {"schema": "cybersand.completion005.compiler-guarded-flair-fbm.v1", "status": "running",
              "observer_source": source, "application_source": APPLICATION, "application_tree": TREE,
              "application_admission": False, "rendering_parity": False, "physical_acceptance": False,
              "scope": __doc__, "order": ORDER, "original_api_watchdog_seconds": 180,
              "maximum_trials": probe.MAX_TRIALS, "trials": []}
    receipt = out / "flair-fbm.json"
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
