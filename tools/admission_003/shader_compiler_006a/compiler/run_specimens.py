#!/usr/bin/env python3
"""Balanced same-host direct D3DCompile specimens; never startup admission.

Retains the original helper, exact original flags, whole baseline DXBC equality,
raw changed-bytecode refusal and 180-second API bound. No engine, adapter, profile
or driver cache coldness is asserted for direct compiler calls.
"""
from __future__ import annotations

import argparse
import importlib.util
import json
import os
from pathlib import Path
import platform
import subprocess
import sys
import time
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools/ci"))
sys.path.insert(0, str(ROOT / "tools/admission_003/material_domain"))
import angle_program_probe as probe
from download_godot_custody import extract
from performance_history import GitHub, strict_json
from specimens import (B, Q, COMPILER_SHA256, DXBC_SHA256, INPUT_SHA256,
                       generate_hlsl, generate_shader, local_controls, require, sha)
import once_specimens
import structured_guards
import independent_results
import noise_leaf_loop
import whole_function_rgb_alpha
import actual_private_input

ARTIFACT = 16288919309
RUN = 48309818274
ARCHIVE_BYTES = 650617
ARCHIVE_SHA256 = "6d20117255c28bb57ac4b76cbbb975dbec5d720cacacc43277169bd8946b3e0e"
ARTIFACT_NAME = "completion-002-main-off-r1-" + Q + "-48309818274-1"
MATRICES = {
    "primary": ["baseline", "staged", "bucket_both", "burn_suffix",
                "burn_suffix", "bucket_both", "staged", "baseline"],
    "loop-discriminator": ["baseline", "staged", "staged_loop_hint",
                           "staged_loop_hint", "staged", "baseline"],
    "representation": ["baseline", "inout_both", "staged_loop_hint",
                       "staged_loop_hint", "inout_both", "baseline"],
    "structural": ["baseline", "exclusive_building", "fragment_once", "region_once",
                   "region_once", "fragment_once", "exclusive_building", "baseline"],
    "ambient": ["baseline", "ambient_single_exit", "ablate_ambient", "ablate_growth",
                "ablate_growth", "ablate_ambient", "ambient_single_exit", "baseline"],
    "structured": ["baseline", "structured_guards", "structured_results",
                   "structured_results", "structured_guards", "baseline"],
    "leaf-case": ["baseline", "noise_leaf_loop", "noise_leaf_loop_hint", "case_results_both",
                  "case_results_both", "noise_leaf_loop_hint", "noise_leaf_loop", "baseline"],
    "partition-bits": ["baseline", "draw_building", "draw_complement", "case_bits_both",
                       "case_bits_both", "draw_complement", "draw_building", "baseline"],
    "case-confirmation": ["baseline", "case_results_both", "case_results_both", "baseline",
                          "baseline", "case_results_both", "case_results_both", "baseline"],
    "rgb-alpha": ["baseline", "case_results_both", "rgb_alpha_both", "function_rgb_alpha",
                  "function_rgb_alpha", "rgb_alpha_both", "case_results_both", "baseline"],
    "actual-private": ["baseline", "actual_private", "actual_private", "baseline",
                       "baseline", "actual_private", "actual_private", "baseline"],
    "indexed-initialized": ["baseline", "array_initialized_both", "array_initialized_building", "array_initialized_flair",
                            "array_initialized_flair", "array_initialized_building", "array_initialized_both", "baseline"],
    "indexed-result": ["baseline", "case_array_both", "case_array_both", "baseline"],
    "draw-pair-confirmation": ["baseline", "draw_building", "draw_complement",
                              "draw_complement", "draw_building", "baseline"],
    "case-families": ["baseline", "case_results_building", "case_results_flair", "case_results_both",
                      "case_results_both", "case_results_flair", "case_results_building", "baseline"],
}
CASE_RESULT_FAMILIES = {"case_results_building": ("building",), "case_results_flair": ("flair",),
                        "case_results_both": ("building", "flair")}
GENERATOR_PATHS = {
    "bucket_both": ROOT / "tools/admission_003/shader_compiler_006a/build_bucket_specimens.py",
    "inout_both": ROOT / "tools/admission_003/shader_compiler_006a/build_carrier_specimens.py",
    "exclusive_building": ROOT / "tools/admission_003/shader_compiler_006a/build_exclusive_specimen.py",
    "burn_suffix": ROOT / "tools/admission_003/shader_compiler_006a/parent/burn_suffix.py",
    "ambient_single_exit": ROOT / "tools/admission_003/shader_compiler_006a/build_ambient_specimens.py",
    "ablate_ambient": ROOT / "tools/admission_003/shader_compiler_006a/build_ambient_specimens.py",
    "ablate_growth": ROOT / "tools/admission_003/shader_compiler_006a/build_ambient_specimens.py",
    "case_results_both": ROOT / "tools/admission_003/shader_compiler_006a/build_case_result_specimens.py",
    "case_results_building": ROOT / "tools/admission_003/shader_compiler_006a/build_case_result_specimens.py",
    "case_results_flair": ROOT / "tools/admission_003/shader_compiler_006a/build_case_result_specimens.py",
    "case_bits_both": ROOT / "tools/admission_003/shader_compiler_006a/parent/bit_join.py",
    "rgb_alpha_both": ROOT / "tools/admission_003/shader_compiler_006a/parent/rgb_alpha_carrier.py",
    "case_array_both": ROOT / "tools/admission_003/shader_compiler_006a/parent/result_array.py",
    "draw_building": ROOT / "tools/admission_003/shader_compiler_006a/build_draw_partition_specimens.py",
    "draw_complement": ROOT / "tools/admission_003/shader_compiler_006a/build_draw_partition_specimens.py",
}
for _arm in ("array_initialized_both", "array_initialized_building", "array_initialized_flair"):
    GENERATOR_PATHS[_arm] = ROOT / "tools/admission_003/shader_compiler_006a/parent/initialized_result_array.py"

GENERATOR_DEPENDENCIES = {name: [GENERATOR_PATHS["bucket_both"]]
                          for name in ("inout_both", "exclusive_building", "ambient_single_exit", "ablate_ambient", "ablate_growth", "case_results_both", "case_results_building", "case_results_flair", "draw_building", "draw_complement")}
GENERATOR_DEPENDENCIES["case_bits_both"] = [GENERATOR_PATHS["bucket_both"], GENERATOR_PATHS["case_results_both"]]
GENERATOR_DEPENDENCIES["rgb_alpha_both"] = [GENERATOR_PATHS["bucket_both"], GENERATOR_PATHS["case_results_both"]]
GENERATOR_DEPENDENCIES["function_rgb_alpha"] = [GENERATOR_PATHS["bucket_both"]]
GENERATOR_DEPENDENCIES["case_array_both"] = [GENERATOR_PATHS["bucket_both"], GENERATOR_PATHS["case_results_both"]]

for _arm in ("array_initialized_both", "array_initialized_building", "array_initialized_flair"):
    GENERATOR_DEPENDENCIES[_arm] = [GENERATOR_PATHS["bucket_both"], GENERATOR_PATHS["case_results_both"], GENERATOR_PATHS["case_array_both"]]


def generate(raw, arm):
    if arm == "function_rgb_alpha":
        return whole_function_rgb_alpha.generate_hlsl(raw)
    if arm in noise_leaf_loop.ARMS:
        return noise_leaf_loop.generate_hlsl(raw, arm)
    if arm == "structured_guards":
        return structured_guards.generate_hlsl(raw)
    if arm == "structured_results":
        return independent_results.generate_hlsl(raw)
    if arm in once_specimens.ARMS:
        return once_specimens.generate_hlsl(raw, arm)
    if arm not in GENERATOR_PATHS:
        return generate_hlsl(raw, arm)
    require(sha(raw) == INPUT_SHA256, "Parent/specialist specimens require exact original HLSL")
    path = GENERATOR_PATHS[arm]
    spec = importlib.util.spec_from_file_location("compiler_006a_"+arm, path)
    module = importlib.util.module_from_spec(spec)
    # The carrier imports its same-directory token/brace parser. That dependency
    # is separately committed and hashed below, just like the arm constructor.
    import_directories = [str(path.parent), str(ROOT / "tools/admission_003/shader_compiler_006a")]
    sys.path[:0] = import_directories
    try:
        spec.loader.exec_module(module)
    finally:
        del sys.path[:len(import_directories)]
    if arm in ("draw_building", "draw_complement", "array_initialized_both", "array_initialized_building", "array_initialized_flair"):
        return module.generate_hlsl(raw, arm)
    if arm in ("case_bits_both", "rgb_alpha_both", "case_array_both"):
        return module.generate_hlsl(raw)
    if arm == "burn_suffix":
        content = module.transform_hlsl(raw)
        proof = {"mechanism": "identical legacy flair4/5 suffix joined after dispatch"}
    elif arm in ("ambient_single_exit", "ablate_ambient", "ablate_growth"):
        if arm == "ambient_single_exit":
            text, proof = module.transform(raw.decode("utf-8"), True)
        else:
            text, proof = module.ablate(raw.decode("utf-8"), arm)
            require(proof["application_candidate"] is False and proof["preserves_rendering"] is False,
                    "Effect-omitting ablation cannot be an application candidate")
        content = text.encode("utf-8")
    elif arm == "exclusive_building":
        text, proof = module.transform(raw.decode("utf-8"), True)
        content = text.encode("utf-8")
    elif arm in CASE_RESULT_FAMILIES:
        text, proofs = raw.decode("utf-8"), []
        for family in CASE_RESULT_FAMILIES[arm]:
            text, family_proof = module.transform(text, family, True)
            proofs.append(family_proof)
        content = text.encode("utf-8")
        proof = {"mechanism": "private case results inside the retained eight-ID switches", "families": proofs}
    else:
        text = raw.decode("utf-8")
        proofs = []
        for family in ("building", "flair"):
            transform = module.transform_function if arm == "inout_both" else module.extract
            text, proof = transform(text, family, True)
            proofs.append(proof)
        content = text.encode()
        proof = {"mechanism": "whole-dispatch inout result transport" if arm == "inout_both"
                              else "exact eight-ID bucket helper boundaries", "families": proofs}
    return content, {"arm": arm, "engine_emitted": False, "application_candidate": proof.get("application_candidate", True),
                     "generator": probe.identity(path), "proof": proof,
                     "qualification": ("INELIGIBLE effect-omitting compiler attribution only" if proof.get("application_candidate") is False
                                       else "NOT RUN: needs actual emission and original rendering/application gates")}


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False)+"\n", encoding="utf-8")


def source_identity(expected, order):
    source = probe.source_identity(expected)
    paths = set(Path(__file__).parent.glob("*.py"))
    for arm in set(order):
        if arm in GENERATOR_PATHS:
            paths.add(GENERATOR_PATHS[arm])
        paths.update(GENERATOR_DEPENDENCIES.get(arm, []))
    paths = sorted(paths)
    require(subprocess.check_output(["git", "diff", "HEAD", "--", *[p.relative_to(ROOT).as_posix() for p in paths]], cwd=ROOT, timeout=30) == b"",
            "Compiler specimens have uncommitted source changes")
    source["specimen_inputs"] = {p.relative_to(ROOT).as_posix(): probe.identity(p) for p in paths}
    for p in paths:
        require(p.read_bytes() == subprocess.check_output(["git", "show", expected+":"+p.relative_to(ROOT).as_posix()], cwd=ROOT, timeout=30),
                "Compiler specimen source is not committed")
    return source


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--original-archive", type=Path)
    parser.add_argument("--actual-private-archive", type=Path)
    parser.add_argument("--matrix", choices=MATRICES, default="primary")
    args = parser.parse_args()
    require(os.name == "nt", "Actual Windows compiler execution required")
    order = MATRICES[args.matrix]
    source = source_identity(args.expected_source, order)
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.shader-compiler-006a.specimens.v1", "status": "running",
              "observer_source": source, "application_baseline": B, "emitted_source": Q,
              "matrix": args.matrix, "order": order, "api_watchdog_seconds": 180,
              "application_admission": False, "rendering_parity": False,
              "scope": __doc__, "host": {"platform": platform.platform(), "machine": platform.machine(),
              "processor": platform.processor(), "cpu_count": os.cpu_count(),
              "runner": {k: os.environ.get(k) for k in ("RUNNER_NAME", "RUNNER_OS", "RUNNER_ARCH", "ImageOS", "ImageVersion", "GITHUB_RUN_ID", "GITHUB_RUN_ATTEMPT")}},
              "trials": []}
    receipt = out / "specimens.json"
    write_json(receipt, report)
    try:
        if args.original_archive:
            raw_zip = args.original_archive.read_bytes()
        else:
            client = GitHub(os.environ["GITHUB_TOKEN"], timeout=300)
            metadata = client.json(f"/repos/techrote/cybersand/actions/artifacts/{ARTIFACT}")
            require(metadata.get("id") == ARTIFACT and metadata.get("name") == ARTIFACT_NAME
                    and metadata.get("size_in_bytes") == ARCHIVE_BYTES and metadata.get("expired") is False
                    and metadata.get("digest") == "sha256:"+ARCHIVE_SHA256
                    and metadata.get("workflow_run", {}).get("head_sha") == Q
                    and metadata.get("workflow_run", {}).get("id") == RUN,
                    "Original emitted-program artifact identity differs")
            write_json(out / "original-provider.json", metadata)
            raw_zip = client.request(f"/repos/techrote/cybersand/actions/artifacts/{ARTIFACT}/zip", limit=2*1024*1024)
        require(len(raw_zip) == ARCHIVE_BYTES and sha(raw_zip) == ARCHIVE_SHA256,
                "Original emitted-program artifact bytes differ")
        (out / "original-artifact.zip").write_bytes(raw_zip)
        extract(raw_zip, out / "original")
        program = out / "original/completion-002-program-off/extracted/program-000"
        raw = (program / "input.hlsl").read_bytes()
        expected = program / "pixels-0.dxbc"
        require(sha(raw) == INPUT_SHA256 and sha(expected.read_bytes()) == DXBC_SHA256,
                "Original complete HLSL or whole DXBC identity differs")
        actual_raw, actual_custody = None, None
        if "actual_private" in order:
            actual_client = (None if args.actual_private_archive
                             else GitHub(os.environ["GITHUB_TOKEN"], timeout=300))
            actual_raw, actual_custody = actual_private_input.acquire(
                actual_client, out / "actual-private-original", args.actual_private_archive)
            require(sha(actual_raw) == actual_private_input.HLSL_SHA256
                    and actual_custody["expected_output_sha256"] == DXBC_SHA256,
                    "Actual private input or expected whole output differs")
            report["actual_private_input"] = actual_custody
        shader = subprocess.check_output(["git", "show", B+":godot/shaders/material_palette.gdshader"], cwd=ROOT, timeout=30)
        report["source_controls"] = local_controls(raw, shader)
        (out / "prospective-staged-material_palette.gdshader").write_bytes(generate_shader(shader))
        if any(arm in once_specimens.ARMS for arm in order):
            report["once_source_controls"] = once_specimens.local_controls(raw, shader)
            for arm in once_specimens.ARMS:
                (out / ("prospective-"+arm+"-material_palette.gdshader")).write_bytes(
                    once_specimens.generate_shader(shader, arm))
        if any(arm in noise_leaf_loop.ARMS for arm in order):
            report["noise_leaf_source_controls"] = noise_leaf_loop.local_controls(raw, shader)
            prospective, prospective_proof = noise_leaf_loop.generate_shader(shader)
            (out / "prospective-noise-leaf-material_palette.gdshader").write_bytes(prospective)
            write_json(out / "prospective-noise-leaf-proof.json", prospective_proof)
        compiler = Path(os.environ["SystemRoot"]) / "System32/D3DCompiler_47.dll"
        compiler_id = probe.identity(compiler)
        require(compiler_id["sha256"] == COMPILER_SHA256, "Actual compiler module differs from original")
        report["compiler"] = compiler_id
        require(probe.build(SimpleNamespace(expected_source=args.expected_source, output=out/"build")) == 0,
                "Original compiler helper build failed")
        build = strict_json((out / "build/build.json").read_bytes())
        helper = Path(build["executable"]["path"])
        require(len(order) <= probe.MAX_TRIALS, "Compiler population exceeds original bound")
        for i, arm in enumerate(order):
            directory = out / f"{i:02d}-{arm}"
            directory.mkdir()
            if arm == "actual_private":
                require(actual_raw is not None, "Actual input was not authenticated before timing")
                content, transform = actual_raw, {
                    "arm": arm, "engine_emitted": True,
                    "source": actual_private_input.SOURCE,
                    "hlsl_sha256": actual_private_input.HLSL_SHA256,
                    "mechanism": "Exact captured engine input; no synthetic rewrite or scope normalization",
                    "whole_output_must_equal_baseline": True,
                    "application_admission": False,
                }
            else:
                content, transform = generate(raw, arm)
            input_path, output, log = directory/"input.hlsl", directory/"compiled.dxbc", directory/"stdout.jsonl"
            input_path.write_bytes(content)
            command = [str(helper), str(input_path), str(expected), str(output), str(compiler), "WARP"]
            trial = {"ordinal": i, "arm": arm, "input": probe.identity(input_path), "transformation": transform,
                     "watchdog_seconds": 180, "command": command}
            began = time.perf_counter()
            with log.open("wb") as stream:
                code, timed_out = probe.bounded_process(command, cwd=directory, stdout=stream, timeout=180)
            trial.update(returncode=code, timeout=timed_out, elapsed_seconds=time.perf_counter()-began,
                         log=probe.identity(log))
            report["trials"].append(trial)
            write_json(receipt, report)
            try:
                events = [strict_json(line.encode("utf-8")) for line in log.read_text(encoding="utf-8").splitlines()]
                require(all(isinstance(e, dict) for e in events), "Compiler log contains a non-object event")
            except (ValueError, UnicodeError) as error:
                require(arm not in ("baseline", "actual_private"), "Authenticated original-input compiler log is malformed")
                trial.update(status="REJECTED malformed compiler log; raw bytes retained", log_error_type=type(error).__name__)
                write_json(receipt, report)
                continue
            trial["events"] = events
            phases = [e for e in events if e.get("event") == "phase_end" and e.get("phase") == "D3DCompile"]
            identities = [e for e in events if e.get("event") == "entire_dxbc_identity"]
            configs = [e for e in events if e.get("event") == "configuration"]
            complete = (not timed_out and len(phases) == len(identities) == len(configs) == 1
                        and phases[0]["hresult"] == 0)
            if not complete:
                require(arm not in ("baseline", "actual_private"), "Authenticated original-input trial failed before complete bytecode")
                trial["status"] = "REJECTED compiler did not produce complete bytecode"
                write_json(receipt, report)
                continue
            require(configs[0]["flags1"] == 49152 and configs[0]["flags2"] == 0
                    and configs[0]["entry"] == "main" and configs[0]["target"] == "ps_5_0"
                    and configs[0]["loop_flatten_macro"] == "1"
                    and Path(configs[0]["loaded_compiler"]).resolve() == compiler.resolve(),
                    "Original compiler execution flags or module changed")
            if arm in ("baseline", "actual_private"):
                require(code == 0 and identities[0]["equal"] is True and sha(output.read_bytes()) == DXBC_SHA256,
                        "Authenticated original-input trial did not reproduce entire original DXBC")
            elif identities[0]["equal"]:
                require(code == 0 and sha(output.read_bytes()) == DXBC_SHA256,
                        "Claimed unchanged specimen DXBC differs")
                trial["interpretation"] = "Entire output bytecode matches the original; compiler input cost is an independent observation"
            else:
                failures = [e for e in events if e.get("event") == "failure"]
                require(code == 1 and len(failures) == 1 and failures[0]["reason"] == "Compiler did not reproduce entire actual cache DXBC",
                        "Changed program did not retain original whole-DXBC refusal")
            trial["compiled"] = probe.dxbc(output.read_bytes())
            trial["compiler_seconds"] = phases[0]["wall_seconds"]
            trial["compiler_thread_cpu_seconds"] = phases[0]["thread_user_seconds"]+phases[0]["thread_kernel_seconds"]
            trial["status"] = "OBSERVED direct compiler specimen only"
            require(probe.identity(compiler) == compiler_id and probe.identity(helper) == build["executable"]
                    and input_path.read_bytes() == content, "Compiler/helper/input changed during trial")
            write_json(receipt, report)
        report["means"] = {}
        for arm in dict.fromkeys(order):
            trials = [t for t in report["trials"] if t["arm"] == arm and "compiler_seconds" in t]
            expected_trials = order.count(arm)
            report["means"][arm] = ({"wall_seconds": sum(t["compiler_seconds"] for t in trials)/expected_trials,
                                      "thread_cpu_seconds": sum(t["compiler_thread_cpu_seconds"] for t in trials)/expected_trials}
                                     if len(trials) == expected_trials else {"status": "INCOMPLETE compiler population", "completed": len(trials), "required": expected_trials})
        require(source_identity(args.expected_source, order) == source, "Diagnostic source changed during campaign")
        report["status"] = "OBSERVED direct compiler specimens only"
    except Exception as error:
        report.update(status="failed", error_type=type(error).__name__,
                      error=str(error) if isinstance(error, ValueError) else "External operation failed; inspect retained bounded logs")
    write_json(receipt, report)
    print(json.dumps({"status": report["status"], "trials": len(report["trials"]), "receipt": str(receipt)}))
    return int(report["status"] != "OBSERVED direct compiler specimens only")


if __name__ == "__main__":
    raise SystemExit(main())
