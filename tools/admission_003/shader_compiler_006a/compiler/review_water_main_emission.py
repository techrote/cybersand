#!/usr/bin/env python3
"""Independently join the selected Water shader's post-original Main diagnostic.

The original Main60/cold90 reader remains separate. The module observer records
a live process's compiler file, not API timings. The helper's direct compiler
timing and flags are reported separately and receive no balanced-gain credit.
"""
from __future__ import annotations

import argparse
import gzip
import io
import json
from pathlib import Path
import re
import subprocess
import sys
import zipfile

from review_execution_programs import parse, require, sha

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools/admission_003/material_domain"))
import angle_program_probe as original

SHADER = "93194f3295545a718a388636c09044c3ce2061b188d8f28f0a11f1dde1cb2b0c"
HLSL = "5328a3215673c5eeb1e92971a305db7d5007a6c7281beecb91d0435e84a50b5f"
DXBC = "efb33771359cba1e0f449505e3ca41aed2b4670c7f6e8e5d45348a431f476a1a"
COMPILER = "e37a92636c21318c95894fa24d779db124f8923f4e77b2f35714275cf81a32f7"
NATIVE = "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"


def review(folder: Path, repo: Path, source: str) -> dict:
    custody = parse((folder / "ARTIFACT-CUSTODY.json").read_bytes())
    provider = custody["provider"]
    archive = folder / "original-artifact.zip"
    raw_archive = archive.read_bytes()
    require(provider["workflow_run"]["head_sha"] == source
            and provider["workflow_run"]["head_branch"] == "renaissance/admission-003-shader-compiler-006a",
            "Provider source differs")
    require(sha(raw_archive) == custody["archive_sha256"] == provider["digest"].removeprefix("sha256:")
            and len(raw_archive) == provider["size_in_bytes"], "Provider ZIP differs")
    inputs = {}
    with zipfile.ZipFile(archive) as bundle:
        names = [item.filename for item in bundle.infolist() if not item.is_dir()]
        require(len(names) == len(set(names)) == len(custody["members"])
                and set(names) == {row["path"] for row in custody["members"]}, "ZIP population differs")
        for row in custody["members"]:
            value = bundle.read(row["path"])
            require(len(value) == row["bytes"] and sha(value) == row["sha256"], "ZIP member differs")

        def owned(identity):
            path = re.sub("/+", "/", identity.get("path", identity.get("file", "")).replace("\\", "/"))
            require("/emitted-complete/" in path and ".." not in path.split("/"), "Program outside diagnostic root")
            value = bundle.read("emitted-complete/" + path.split("/emitted-complete/", 1)[1])
            require(len(value) == identity["bytes"] and sha(value) == identity["sha256"], "Owned identity differs")
            return value

        def doc(name):
            return parse(bundle.read("emitted-complete/" + name))

        producer, extraction, api, run, compiler, build, installed = [doc(name) for name in (
            "producer.json", "extracted/extraction.json", "api/stages.json", "run.json",
            "compiler/compiler.json", "build/build.json", "installed-world.json")]
        for document in (producer, extraction, api, run, compiler, build):
            require(document["source"]["commit"] == source, "Diagnostic source differs")
            for path, identity in document["source"]["diagnostic_inputs"].items():
                require(path not in inputs or inputs[path] == identity, "Conflicting diagnostic input")
                inputs[path] = identity
        require(producer["status"] == "completed" and extraction["status"] == "extracted"
                and run["status"] == api["status"] == "observed" and all(value == 0 for value in run["stages"].values()),
                "Diagnostic stage did not naturally complete")
        process = producer["process"]
        require(process["returncode"] == process["returncode_after_join"] == 0 and process["timed_out"] is False
                and process["completed_before_watchdog"] is True and process["tree_closed"] is True
                and process["had_survivors"] is False, "Natural diagnostic closure required")
        require(producer["cache_before"] == [] and producer["profiles_initially_empty"] is True
                and producer["material_domain_requested"] == "off" and producer["cold_acceptance"] is False
                and producer["full_qualification"] is False, "Diagnostic domain/cache/scope differs")
        raw_log = owned(process["log"])
        require(owned(run["producer_manifest"]) == owned(extraction["producer_manifest"])
                == bundle.read("emitted-complete/producer.json"), "Producer manifest join differs")
        require(owned(producer["producer_receipt"]) == owned(extraction["producer_receipt"])
                == bundle.read("emitted-complete/installed-world.json")
                and installed == extraction["producer_installed_world"], "Installed-world join differs")
        require(installed["source"] == source and installed["ok"] is True
                and installed["first_requested_world_drawn"] is True and installed["rendering_driver"] == "opengl3_angle",
                "Actual requested complete world was not witnessed")
        palette = installed["palette_shader"]
        require(palette["program_specialization"] == "none" and palette["absent_material_families"] == 0
                and palette["source_bound"] is True and palette["source_file_bound"] is True
                and palette["source_sha256"] == palette["source_file_sha256"] == SHADER
                and palette["variant_sha256"] == "be855bd4f4fa69e92f316c22d2b615ef1f242e47fb9d41acc9850cfc1f808485",
                "Exact complete Water shader differs")
        require(installed["material_publication"]["palette_material_domain_policy"] == "off"
                and installed["material_publication"]["palette_material_domain"]["active"] is False,
                "Material domain specialization was active")
        runtime = producer["runtime"]
        require(producer["runtime_selection"] == "committed-retained"
                and runtime["runtime_source_commit"] == runtime["runtime_build_commit"] == NATIVE
                and runtime["cybersand_runtime"]["sha256"] == "de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26",
                "Genuine retained runtime differs")
        require(producer["engine"]["version"] == "4.7.stable.official.5b4e0cb0f"
                and producer["engine_executable"]["sha256"] == "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8",
                "Pinned original engine differs")
        require(extraction["palette_program_count"] == len(extraction["programs"]) == 1, "Complete program population differs")
        program = extraction["programs"][0]
        require(len(program["pixels"]) == 1, "Pixel executable population differs")
        hlsl, dxbc = owned(program["input"]), owned(program["pixels"][0])
        require(sha(hlsl) == HLSL and sha(dxbc) == DXBC, "Main executable differs from reviewed standalone Water program")
        cache_programs, expanded_total = 0, 0
        for entry in extraction["entries"]:
            compressed = bundle.read("emitted-complete/profiles/" + entry["relative_path"])
            require(len(compressed) == entry["bytes"] and sha(compressed) == entry["sha256"], "Raw cache differs")
            with gzip.GzipFile(fileobj=io.BytesIO(compressed)) as stream:
                expanded = stream.read(original.MAX_EXPANDED + 1)
            expanded_total += len(expanded)
            require(len(expanded) <= original.MAX_EXPANDED and expanded_total <= original.MAX_TOTAL
                    and len(expanded) == entry["expanded_bytes"] and sha(expanded) == entry["expanded_sha256"],
                    "Expanded cache differs or exceeds original bounds")
            for actual in original.extract_cache(expanded):
                require(actual["reconstructed"] == hlsl and len(actual["pixels"]) == 1
                        and actual["pixels"][0]["binary"] == dxbc, "Independent original cache decode differs")
                cache_programs += 1
        require(cache_programs == 1, "Raw cache complete-program population differs")
        observation = compiler["observation"]
        require(observation["status"] == "observed" and observation["requested_pid"] == installed["process_id"]
                == process["ready_pid"] and process["ready_pid_in_owned_job"] is True, "Live observed process differs")
        module = observation["module"]
        require(module["sha256"] == api["compiler"]["sha256"] == COMPILER
                and module["file_version"] == "10.0.20348.5773" and module["bytes"] == 4575232,
                "Observed/direct D3DCompiler module differs")
        # build.compiler is cl.exe, not D3DCompiler. Keep its identity separate.
        require(owned(api["probe"]) == owned(build["executable"]), "Built direct helper differs")
        require(api["requested_trials"] == len(api["trials"]) == 1, "Expected one separate direct trial")
        trial = api["trials"][0]
        require(trial["returncode"] == 0 and trial["timeout"] is False and trial["watchdog_seconds"] == 180
                and owned(trial["compiled"]) == dxbc, "Direct helper did not reproduce the actual whole executable")
        events = [parse(line) for line in owned(trial["log"]).splitlines()]
        require(events == trial["events"], "Raw direct events differ")
        config = next(event for event in events if event["event"] == "configuration")
        require(config["flags1"] == 49152 and config["flags2"] == 0 and config["entry"] == "main"
                and config["target"] == "ps_5_0" and config["source_name"] == "fakepath"
                and config["loop_flatten_macro"] == "1" and config["source_bytes"] == len(hlsl)
                and next(event for event in events if event["event"] == "entire_dxbc_identity")["equal"] is True,
                "Direct compiler configuration or whole identity differs")
        phases = {event["phase"]: event for event in events if event["event"] == "phase_end"}
        require(all(event["hresult"] == 0 for event in phases.values()), "Direct API stage failed")
        compile_phase = phases["D3DCompile"]
        launch = [parse(line.split(" ", 1)[1]) for line in raw_log.decode().splitlines()
                  if line.startswith("WORKBENCH_LAUNCH_PROGRESS ")]
        timing = {event["phase"]: event["elapsed_msec"] for event in launch}
        interval = (timing["first_requested_world_return"] - timing["first_requested_world_submission"]) / 1000
        host = parse(bundle.read("host-context.json"))
    for path, identity in inputs.items():
        committed = subprocess.check_output(["git", "-C", str(repo), "show", source + ":" + path])
        require(sha(committed) == identity["sha256"] and len(committed) == identity["bytes"], "Committed diagnostic input differs")
    require(sha(Path(original.__file__).read_bytes()) == inputs["tools/admission_003/material_domain/angle_program_probe.py"]["sha256"],
            "Independent original decoder differs from observed source")
    for path, digest in runtime["native_source_inputs"].items():
        require(sha(subprocess.check_output(["git", "-C", str(repo), "show", source + ":" + path])) == digest,
                "Retained native input differs")
    return {"schema": "cybersand.006a.independent-water-original-main-emission-review.v1", "source": source,
            "run": provider["workflow_run"]["id"], "artifact": provider["id"], "archive_sha256": sha(raw_archive),
            "all_zip_members_verified": len(names), "diagnostic_inputs_verified": len(inputs),
            "native_inputs_verified": len(runtime["native_source_inputs"]), "actual_complete_hlsl_sha256": HLSL,
            "actual_complete_dxbc_sha256": DXBC, "same_as_standalone_preflight_and_corrected_steady": True,
            "complete_domain_off": True, "source_shader_sha256": SHADER, "runtime_source_commit": NATIVE,
            "compiler_module": module, "module_observation_scope": observation["scope"],
            "cpp_build_compiler": build["compiler"], "fresh_owned_profiles": True,
            "global_driver_cache_coldness": "unknown",
            "separate_post_original_emission_producer": {"natural_seconds": process["elapsed_seconds"],
                "requested_world_interval_seconds": interval, "original_main60_acceptance": False, "full_qualification": False},
            "direct_compiler_trial": {"wall_seconds": compile_phase["wall_seconds"],
                "thread_cpu_seconds": compile_phase["thread_user_seconds"] + compile_phase["thread_kernel_seconds"],
                "flags1": config["flags1"], "flags2": config["flags2"], "entry": config["entry"],
                "target": config["target"], "source_name": config["source_name"], "loop_flatten_macro": "1",
                "whole_dxbc_equal": True, "D3D11CreateDevice_wall_seconds": phases["D3D11CreateDevice"]["wall_seconds"],
                "CreatePixelShader_wall_seconds": phases["CreatePixelShader"]["wall_seconds"],
                "engine_compile_time": False, "balanced_same_host_gain": False, "gpu_execution_measured": False},
            "host": host, "original_main_cold_results": "Separate original fixture receipts; no original acceptance credit from this diagnostic."}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--folder", type=Path, required=True)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = review(args.folder, args.repo, args.expected_source)
    result["reader_sha256"] = sha(Path(__file__).read_bytes())
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"members": result["all_zip_members_verified"], "direct_trial": result["direct_compiler_trial"]}))
