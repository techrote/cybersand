#!/usr/bin/env python3
"""ABBA compilation of actual B and candidate engine-emitted complete programs.

Both arms must reproduce their entire original cached DXBC, with the same
authenticated actual compiler. This is not startup or rendering admission.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import subprocess
import time

import hashlib
import sys

ROOT = Path(__file__).resolve().parents[3]
sys.path[:0] = [str(ROOT / "tools/ci"), str(ROOT / "tools/admission_003/material_domain")]
import angle_program_probe as probe
from download_godot_custody import extract
from performance_history import GitHub, strict_json

require = probe.require
sha = probe.sha
write_json = probe.write_json
APPLICATION = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
TREE = "907bb921f42375afae6b2b909019b5682c7a3ecc"
ARTIFACT = 16349502809
RUN = 48432125478
ARTIFACT_NAME = "completion-002-main-off-r1-" + APPLICATION + "-48432125478-1"
ARCHIVE_SHA256 = "3e2e802d019f2329f5fb838fb98e932f51d111d98e297dbadcac19936ff59f5b"
ARCHIVE_BYTES = 814642
INPUT_SHA256 = "8dfbd46051f6765c39faf2ed7966eefb2e077f4877fd45bfdbd8d25b04a3f342"
DXBC_SHA256 = "fd9f557c1d95163ebe23927ad637a5b834c43985bf560d61e451ae24b1a50f7f"
COMPILER_SHA256 = "e37a92636c21318c95894fa24d779db124f8923f4e77b2f35714275cf81a32f7"
ORDER = ("baseline", "candidate", "candidate", "baseline")


def source_identity(expected):
    value = probe.source_identity(expected)
    paths = [Path(__file__).relative_to(ROOT).as_posix(),
             "tools/admission_003/completion_005/verify_noise_bank.py",
             ".github/workflows/admission-003-completion-005-noise-bank.yml"]
    require(subprocess.check_output(["git", "diff", "HEAD", "--", *paths], cwd=ROOT, timeout=30) == b"",
            "Uncommitted comparison input")
    value["comparison_inputs"] = {path: probe.identity(ROOT / path) for path in paths}
    return value


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--producer", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    receipt = out / "comparison.json"
    report = {"schema": "cybersand.completion005.noise-bank-compiler-comparison.v1",
              "status": "running", "scope": __doc__, "order": ORDER, "trials": [],
              "original_api_watchdog_seconds": 180, "application_admission": False,
              "rendering_parity": False, "physical_acceptance": False,
              "run_id": os.environ.get("GITHUB_RUN_ID"), "attempt": os.environ.get("GITHUB_RUN_ATTEMPT")}
    write_json(receipt, report)
    try:
        require(os.name == "nt", "Actual Windows required")
        source = source_identity(args.expected_source)
        report["candidate_source"] = source
        report["baseline_source"] = {"commit": APPLICATION, "tree": TREE}
        producer = args.producer.resolve(strict=True)
        run = strict_json((producer / "run.json").read_bytes())
        extraction = strict_json((producer / "extracted/extraction.json").read_bytes())
        compiler_observation = strict_json((producer / "compiler/compiler.json").read_bytes())
        build = strict_json((producer / "build/build.json").read_bytes())
        candidate_api = strict_json((producer / "api/stages.json").read_bytes())
        current_source = probe.source_identity(args.expected_source)
        require(run.get("status") == "observed" and run.get("source") == current_source
                and extraction.get("status") == "extracted" and extraction.get("source") == current_source
                and compiler_observation.get("status") == "observed" and compiler_observation.get("source") == current_source
                and build.get("status") == "built" and build.get("source") == current_source
                and candidate_api.get("status") == "observed" and candidate_api.get("source") == current_source,
                "Complete authenticated candidate producer/observer/extraction/build required")
        require(probe.identity(producer / "producer.json") == run["producer_manifest"] == extraction["producer_manifest"]
                and probe.identity(producer / "installed-world.json") == extraction["producer_receipt"] == compiler_observation["producer_receipt"]
                and probe.identity(producer / "extracted/extraction.json") == candidate_api["extraction"],
                "Candidate producer, loaded compiler and extracted program custody differ")
        require(len(extraction["programs"]) == 1 and len(extraction["programs"][0]["pixels"]) == 1,
                "Candidate actual complete-program population differs")
        ready = strict_json((producer / "installed-world.json").read_bytes())
        require(ready["source"] == args.expected_source
                and ready["palette_shader"]["program_specialization"] == "none"
                and ready["palette_shader"]["variant"] == "angle_bounded_crossfade"
                and ready["material_publication"]["palette_material_domain_policy"] == "off",
                "Candidate engine did not execute explicit complete-shader OFF")
        program = extraction["programs"][0]
        candidate_input = Path(program["input"]["path"])
        candidate_dxbc = Path(program["pixels"][0]["file"])
        require(candidate_input.resolve() == producer / "extracted/program-000/input.hlsl"
                and candidate_dxbc.resolve() == producer / "extracted/program-000/pixels-0.dxbc"
                and probe.identity(candidate_input) == program["input"]
                and sha(candidate_dxbc.read_bytes()) == program["pixels"][0]["sha256"],
                "Candidate complete emitted input or cached bytecode differs")
        compiler = Path(compiler_observation["observation"]["module"]["path"])
        compiler_id = probe.identity(compiler)
        require(compiler_id["sha256"] == COMPILER_SHA256
                == compiler_observation["observation"]["module"]["sha256"],
                "Candidate compiler is not B's actual original compiler")
        executable = Path(build["executable"]["path"])
        require(probe.identity(executable) == build["executable"], "Compiler helper changed")
        client = GitHub(os.environ["GITHUB_TOKEN"], timeout=300)
        metadata = client.json(f"/repos/techrote/cybersand/actions/artifacts/{ARTIFACT}")
        require(metadata.get("id") == ARTIFACT and metadata.get("name") == ARTIFACT_NAME
                and metadata.get("size_in_bytes") == ARCHIVE_BYTES and metadata.get("expired") is False
                and metadata.get("digest") == "sha256:" + ARCHIVE_SHA256
                and metadata.get("workflow_run", {}).get("head_sha") == APPLICATION
                and metadata.get("workflow_run", {}).get("id") == RUN,
                "Original B artifact provider identity differs")
        raw_zip = client.request(f"/repos/techrote/cybersand/actions/artifacts/{ARTIFACT}/zip", limit=2*1024*1024)
        require(len(raw_zip) == ARCHIVE_BYTES and sha(raw_zip) == ARCHIVE_SHA256,
                "Original B artifact bytes differ")
        (out / "original-B-artifact.zip").write_bytes(raw_zip)
        write_json(out / "original-B-provider.json", metadata)
        extract(raw_zip, out / "original-B")
        baseline = out / "original-B/completion-002-program-off/extracted/program-000"
        baseline_input, baseline_dxbc = baseline / "input.hlsl", baseline / "pixels-0.dxbc"
        require(sha(baseline_input.read_bytes()) == INPUT_SHA256
                and sha(baseline_dxbc.read_bytes()) == DXBC_SHA256,
                "Original B complete program differs")
        baseline_root = baseline.parent.parent
        baseline_reports = {name: strict_json((baseline_root / name).read_bytes())
            for name in ("run.json", "producer.json", "extracted/extraction.json", "compiler/compiler.json", "api/stages.json")}
        baseline_source = baseline_reports["run.json"]["source"]
        require(baseline_source["commit"] == APPLICATION and baseline_source["tree"] == TREE
                and all(value["source"] == baseline_source for value in baseline_reports.values()),
                "Original B source/producer/extraction/compiler/API identities disagree")
        require([baseline_reports[name]["status"] for name in baseline_reports] ==
                ["observed", "completed", "extracted", "observed", "observed"],
                "Original B complete emitted program was not independently completed")
        baseline_ready = strict_json((baseline_root / "installed-world.json").read_bytes())
        require(baseline_ready["source"] == APPLICATION
                and baseline_ready["palette_shader"]["program_specialization"] == "none"
                and baseline_ready["palette_shader"]["variant"] == "angle_bounded_crossfade"
                and baseline_ready["material_publication"]["palette_material_domain_policy"] == "off",
                "Original B program did not execute complete-shader OFF")
        require(baseline_reports["compiler/compiler.json"]["observation"]["module"]["sha256"] == compiler_id["sha256"],
                "Original B actual compiler differs from current candidate compiler")
        report["baseline_program_custody"] = {"source": baseline_source, "artifact_id": ARTIFACT,
            "archive_sha256": ARCHIVE_SHA256, "actual_input_sha256": INPUT_SHA256,
            "actual_dxbc_sha256": DXBC_SHA256, "byte_identical_to_Q_complete_program": True}
        inputs = {"baseline": (baseline_input, baseline_dxbc), "candidate": (candidate_input, candidate_dxbc)}
        report.update(compiler=compiler_id, probe=build["executable"],
                      candidate_producer=probe.identity(producer / "producer.json"),
                      candidate_extraction=probe.identity(producer / "extracted/extraction.json"),
                      candidate_compiler_observation=probe.identity(producer / "compiler/compiler.json"))
        for index, arm in enumerate(ORDER):
            input_path, expected = inputs[arm]
            input_id, expected_id = probe.identity(input_path), probe.identity(expected)
            directory = out / f"{index:02d}-{arm}"
            directory.mkdir()
            output, log = directory / "compiled.dxbc", directory / "stdout.jsonl"
            command = [str(executable), str(input_path), str(expected), str(output), str(compiler), "WARP"]
            trial = {"arm": arm, "command": command, "input": input_id, "expected_dxbc": expected_id,
                     "watchdog_seconds": 180}
            began = time.perf_counter()
            with log.open("wb") as stream:
                code, timed_out = probe.bounded_process(command, cwd=directory, stdout=stream, timeout=180)
            trial.update(returncode=code, timeout=timed_out, elapsed_seconds=time.perf_counter()-began,
                         log=probe.identity(log))
            report["trials"].append(trial)
            write_json(receipt, report)
            events = [json.loads(line) for line in log.read_text().splitlines()]
            trial["events"] = events
            phases = [event for event in events if event.get("event") == "phase_end"]
            configs = [event for event in events if event.get("event") == "configuration"]
            identities = [event for event in events if event.get("event") == "entire_dxbc_identity"]
            require(code == 0 and not timed_out and len(configs) == len(identities) == 1
                    and identities[0]["equal"] is True
                    and [event["phase"] for event in phases] == ["D3DCompile", "D3D11CreateDevice", "CreatePixelShader"]
                    and all(event["hresult"] == 0 for event in phases)
                    and Path(configs[0]["loaded_compiler"]).resolve() == compiler.resolve(),
                    "Original whole-bytecode compiler contract failed")
            require(sha(output.read_bytes()) == expected_id["sha256"], "Compiled output differs from actual engine cache")
            trial.update(compiler_seconds=phases[0]["wall_seconds"], compiled=probe.dxbc(output.read_bytes()))
            require(probe.identity(input_path) == input_id and probe.identity(expected) == expected_id
                    and probe.identity(compiler) == compiler_id and probe.identity(executable) == build["executable"],
                    "Compiler inputs changed during trial")
            write_json(receipt, report)
        require(source_identity(args.expected_source) == source, "Candidate/observer source changed")
        report["status"] = "observed"
    except Exception as error:
        report.update(status="failed", error_type=type(error).__name__,
                      error=str(error) if isinstance(error, ValueError) else "External operation failed; inspect retained bounded logs")
    write_json(receipt, report)
    print(json.dumps({"status": report["status"], "trials": len(report["trials"]), "receipt": str(receipt)}))
    return int(report["status"] != "observed")


if __name__ == "__main__":
    raise SystemExit(main())
