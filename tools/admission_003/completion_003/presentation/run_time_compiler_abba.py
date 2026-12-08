#!/usr/bin/env python3
"""Same-host E/C/C/E compilation of two authenticated, actually emitted programs.

This is a compiler implementation discriminator. It does not run Godot, warm an
application cache, change a compiler, rebuild native code, or qualify startup.
The original probe, process owner and 180-second API watchdog are unchanged.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import statistics
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools/ci"))
sys.path.insert(0, str(ROOT / "tools/admission_003/material_domain"))
import angle_program_probe as original
from download_godot_custody import download_artifacts
from performance_history import GitHub, strict_json

REPOSITORY = "techrote/cybersand"
COMPILER_SHA256 = "e37a92636c21318c95894fa24d779db124f8923f4e77b2f35714275cf81a32f7"
PROBE_CPP_SHA256 = "2ddcb54f4cee786cac69ed19fff697e639498c29c9baddec200f66ea1a1b9ff4"
PROBE_PY_SHA256 = "f62d97abde7d1bb2d241e70cf0a007caef836b6cb1ff41ec6003e3c67b86a708"
INPUTS = {
    "E": {
        "source": "c877383205797aab4408250f6c942867d93e702b",
        "tree": "9651c792a4149614e5b85eec6b65c68fe4387d84",
        "run": 48098883610, "job": 147597603674, "attempt": 1,
        "workflow_path": ".github/workflows/admission-003-completion-002.yml",
        "head_branch": "codex/admission-003-completion-002", "event": "push",
        "job_name": "Windows main domain-off repeat-1 region-off",
        "job_conclusion": "failure", "artifact": 16186113395,
        "bytes": 649141,
        "archive_sha256": "7b56867d0a4ff71d201b8990b6e2cff0288222b5aa116a0040874ec394b8cb51",
        "hlsl_sha256": "9b371d69a289d2bc5f45b5408bb7ed8be309b3161bf7e189b5c5c3d9d6c35504",
        "dxbc_sha256": "ba5fc1af77b824e9e5273132f38803121a87402679e36c356fc584dd84ebac38",
    },
    "C": {
        "source": "1de9c98eeadfa5229700cb73ba23b6cee41f67ff",
        "tree": "e9cf5e61c7b05efe5cd567cf954f8909c8d22408",
        "run": 48109589907, "job": 147636022166, "attempt": 1,
        "workflow_path": ".github/workflows/admission-003-completion-003-fragment-time.yml",
        "head_branch": "codex/admission-003-completion-003-fragment-time", "event": "push",
        "job_name": "Windows main domain-off repeat-1 region-off",
        "job_conclusion": "success", "artifact": 16191202753,
        "bytes": 812491,
        "archive_sha256": "60da347556bc95f14f2e71d8f45df0c8cab7a42dbfaf3845fb14a7f0d97563c0",
        "hlsl_sha256": "c44fb0a524f76a0bbb4067f8bae2c0d94c9eb5bf487f3c47acd26896c8a451d5",
        "dxbc_sha256": "eb4fe9cfab75bbee836e368ca1fa22067daca7242a7e08413666d904076e72bf",
    },
}
ORDER = ("E", "C", "C", "E")
OWN_PATHS = (
    "tools/admission_003/completion_003/presentation/run_time_compiler_abba.py",
    ".github/workflows/admission-003-completion-003-time-compiler.yml",
    "tools/ci/download_godot_custody.py", "tools/ci/performance_history.py",
)


def require(value, message):
    if not value:
        raise ValueError(message)


def source_identity(expected):
    source = original.source_identity(expected)
    tracked = subprocess.check_output(["git", "ls-files", "--", *OWN_PATHS], cwd=ROOT, timeout=30).decode().splitlines()
    require(sorted(tracked) == sorted(OWN_PATHS), "Observer input is not committed")
    subprocess.run(["git", "diff", "--exit-code", "HEAD", "--", *OWN_PATHS], cwd=ROOT, timeout=30, check=True)
    require(original.identity(ROOT / "tools/admission_003/material_domain/angle_program_probe.cpp")["sha256"] == PROBE_CPP_SHA256
            and original.identity(ROOT / "tools/admission_003/material_domain/angle_program_probe.py")["sha256"] == PROBE_PY_SHA256,
            "Original compiler probe or builder changed")
    return {"source": source, "observer_inputs": {path: original.identity(ROOT / path) for path in OWN_PATHS}}


def read_json(path):
    return strict_json(Path(path).read_bytes())


class RetainedGitHub(GitHub):
    def __init__(self, token, directory, deadline):
        require(deadline > time.monotonic(), "Combined acquisition deadline expired")
        super().__init__(token, timeout=deadline - time.monotonic())
        self.directory = directory

    def request(self, path, *, limit=16 * 1024 * 1024):
        data = super().request(path, limit=limit)
        if path.endswith("/zip"):
            (self.directory / "original.zip").write_bytes(data)
        return data


def validate_payload(directory, specification):
    p = directory / "completion-002-program-off"
    extraction = read_json(p / "extracted/extraction.json")
    producer = read_json(p / "producer.json")
    compiler = read_json(p / "compiler/compiler.json")
    stages = read_json(p / "api/stages.json")
    run = read_json(p / "run.json")
    source = extraction.get("source", {})
    require(source.get("commit") == specification["source"] and source.get("tree") == specification["tree"],
            "Actual producer source/tree differs")
    require(all(row.get("source") == source for row in (producer, compiler, stages, run)),
            "Producer/compiler/extraction/API source custody differs")
    require(extraction.get("status") == "extracted" and producer.get("status") == "completed"
            and compiler.get("status") == "observed" and stages.get("status") == "observed"
            and run.get("status") == "observed", "Original post-cold program custody is incomplete")
    require(producer.get("material_domain_requested") == "off"
            and producer.get("observed_angle_revision") == original.ANGLE,
            "Captured program is not the original complete ANGLE route")
    require(compiler["observation"]["module"]["sha256"] == COMPILER_SHA256
            and stages["compiler"]["sha256"] == COMPILER_SHA256,
            "Historical compiler differs from the paired compiler")
    require(len(extraction.get("programs", [])) == 1, "Actual palette program population differs")
    program = extraction["programs"][0]
    require(program.get("fragment_flags") == [0, 0, 1, 0, 0, 1] and len(program.get("pixels", [])) == 1,
            "Actual compiled program flags/population differs")
    hlsl = p / "extracted/program-000/input.hlsl"
    dxbc = p / "extracted/program-000/pixels-0.dxbc"
    hi, di = original.identity(hlsl), original.identity(dxbc)
    require(hi["sha256"] == specification["hlsl_sha256"] == program["input"]["sha256"]
            and hi["bytes"] == program["input"]["bytes"], "Actual emitted HLSL differs")
    require(di["sha256"] == specification["dxbc_sha256"] == program["pixels"][0]["sha256"]
            and di["bytes"] == program["pixels"][0]["bytes"], "Actual emitted DXBC differs")
    require(original.dxbc(dxbc.read_bytes())["stage"] == "pixel", "Expected DXBC is not a complete pixel program")
    trials = stages.get("trials", [])
    require(len(trials) == 1 and trials[0].get("returncode") == 0 and trials[0].get("timeout") is False
            and trials[0].get("compiled", {}).get("sha256") == di["sha256"],
            "Original separate API did not reproduce the actual program")
    require(any(event.get("event") == "entire_dxbc_identity" and event.get("equal") is True
                for event in trials[0].get("events", [])), "Original entire-binary equality is missing")
    return {"source": source, "hlsl": hi, "dxbc": di,
            "compiler_sha256": COMPILER_SHA256,
            "receipts": {str(path.relative_to(directory)): original.identity(path)
                         for path in (p / "producer.json", p / "extracted/extraction.json",
                                      p / "compiler/compiler.json", p / "api/stages.json", p / "run.json")}}


def acquire(args):
    require(os.name == "nt", "Actual Windows observer required")
    source = source_identity(args.expected_source)
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.time-compiler.inputs.v1", "status": "running", "observer": source,
              "inputs": {}, "application_acceptance": False}
    original.write_json(out / "inputs.json", report)
    try:
        token = os.environ.get("GH_TOKEN", "")
        require(bool(token) and os.environ.get("GITHUB_REPOSITORY") == REPOSITORY,
                "Read-only repository Actions credential/context required")
        deadline = time.monotonic() + 540
        for label, spec in INPUTS.items():
            directory = out / label
            directory.mkdir()
            client = RetainedGitHub(token, directory, deadline)
            api = {}
            for key, path in {
                "run": f"actions/runs/{spec['run']}/attempts/{spec['attempt']}",
                "job": f"actions/jobs/{spec['job']}",
                "artifact": f"actions/artifacts/{spec['artifact']}",
                "commit": f"git/commits/{spec['source']}",
            }.items():
                api[key] = client.json(f"/repos/{REPOSITORY}/{path}")
                original.write_json(directory / (key + ".json"), api[key])
            job, run, artifact = api["job"], api["run"], api["artifact"]
            require(run.get("id") == spec["run"] and run.get("head_sha") == spec["source"]
                    and run.get("run_attempt") == spec["attempt"] and run.get("path") == spec["workflow_path"]
                    and run.get("head_branch") == spec["head_branch"] and run.get("event") == spec["event"],
                    "Exact historical workflow route/attempt differs")
            require(job.get("id") == spec["job"] and job.get("run_id") == spec["run"]
                    and job.get("run_attempt") == spec["attempt"] and job.get("head_sha") == spec["source"]
                    and job.get("status") == "completed" and job.get("conclusion") == spec["job_conclusion"]
                    and job.get("name") == spec["job_name"], "Original job identity or literal conclusion differs")
            require(api["commit"].get("sha") == spec["source"]
                    and api["commit"].get("tree", {}).get("sha") == spec["tree"], "Provider source tree differs")
            name = f"completion-002-main-off-r1-{spec['source']}-{spec['run']}-{spec['attempt']}"
            require(artifact.get("size_in_bytes") == spec["bytes"] and artifact.get("name") == name,
                    "Original artifact name/size differs")
            log = client.request(f"/repos/{REPOSITORY}/actions/jobs/{spec['job']}/logs", limit=16 * 1024 * 1024)
            (directory / "job.log").write_bytes(log)
            text = log.decode("utf-8-sig", errors="strict")
            require(f"Artifact ID {spec['artifact']}" in text and name in text
                    and f"SHA256 digest of uploaded artifact zip is {spec['archive_sha256']}" in text
                    and f"Final size is {spec['bytes']} bytes. Artifact ID is {spec['artifact']}" in text,
                    "Raw producer upload log does not join the exact archive")
            custody = {"artifact_id": spec["artifact"], "name": name, "api_head_sha": spec["source"],
                       "artifact_digest": "sha256:" + spec["archive_sha256"]}
            receipt = download_artifacts(client, REPOSITORY, [custody], directory / "payload", run_id=str(spec["run"]))
            require(original.identity(directory / "original.zip")["sha256"] == spec["archive_sha256"],
                    "Retained outer archive differs")
            report["inputs"][label] = {"specification": spec, "archive": receipt,
                "job_log": original.identity(directory / "job.log"),
                "payload": validate_payload(directory / "payload", spec), "read_retries": client.read_retries}
            original.write_json(out / "inputs.json", report)
        require(source_identity(args.expected_source) == source, "Observer source changed during custody acquisition")
        report["status"] = "authenticated"
    except Exception as error:
        report.update(status="failed", error=str(error))
    original.write_json(out / "inputs.json", report)
    print(json.dumps({"phase": "acquire", "status": report["status"], "inputs": list(report["inputs"])}))
    return int(report["status"] != "authenticated")


def run(args):
    require(os.name == "nt", "Actual Windows D3D API execution required")
    source = source_identity(args.expected_source)
    out = args.output.resolve()
    acquired = read_json(out / "inputs.json")
    built = read_json(args.build_receipt)
    require(acquired.get("status") == "authenticated" and acquired.get("observer") == source
            and set(acquired["inputs"]) == set(INPUTS), "Authenticated input pair is missing")
    require(built.get("status") == "built" and built.get("source") == source["source"]
            and built.get("cpp", {}).get("sha256") == PROBE_CPP_SHA256,
            "Unchanged original helper build is not bound to this observer source")
    executable = Path(built["executable"]["path"])
    require(original.identity(executable) == built["executable"], "Built original helper changed")
    compiler = Path(os.environ["SystemRoot"]) / "System32/D3DCompiler_47.dll"
    compiler_id = original.identity(compiler)
    require(compiler_id["sha256"] == COMPILER_SHA256, "Current compiler differs from both actual producers")
    inputs = {}
    for label, spec in INPUTS.items():
        inputs[label] = validate_payload(out / label / "payload", spec)
        require(inputs[label] == acquired["inputs"][label]["payload"], "Retained program inputs changed")
    report = {"schema": "cybersand.time-compiler.abba.v1", "status": "running", "observer": source,
        "order": list(ORDER), "compiler": compiler_id, "probe": built["executable"], "inputs": inputs,
        "api_watchdog_seconds": 180, "maximum_api_seconds": 720, "arms": [],
        "scope": "Same-host own-process D3DCompile of exact prior emitted HLSL; no Main, cold-cache, GPU, or application acceptance",
        "startup_acceptance": False, "physical_acceptance": False, "shader_cache_coldness": "unverified and not used"}
    receipt = out / "comparison.json"
    original.write_json(receipt, report)
    try:
        for index, label in enumerate(ORDER):
            directory = out / f"arm-{index + 1}-{label}"
            directory.mkdir()
            hlsl, dxbc = inputs[label]["hlsl"], inputs[label]["dxbc"]
            output = directory / "compiled.dxbc"
            command = [str(executable), hlsl["path"], dxbc["path"], str(output), str(compiler), "WARP"]
            arm = {"ordinal": index + 1, "label": label, "command": command, "watchdog_seconds": 180}
            report["arms"].append(arm)
            began = time.perf_counter()
            with (directory / "stdout.jsonl").open("wb") as log:
                code, timed_out = original.bounded_process(command, cwd=directory, stdout=log, timeout=180)
            arm.update(returncode=code, timeout=timed_out, elapsed_seconds=time.perf_counter() - began,
                       log=original.identity(directory / "stdout.jsonl"))
            original.write_json(receipt, report)
            events = [strict_json(line.encode()) for line in (directory / "stdout.jsonl").read_text().splitlines()]
            arm["events"] = events
            require(code == 0 and not timed_out, "Original API arm did not naturally succeed")
            configuration = [e for e in events if e.get("event") == "configuration"]
            require(len(configuration) == 1, "Missing or duplicate API configuration")
            config = configuration[0]
            require(config.get("entry") == "main" and config.get("target") == "ps_5_0"
                    and config.get("flags1") == 49152 and config.get("flags2") == 0
                    and config.get("loop_flatten_macro") == "1" and config.get("source_name") == "fakepath"
                    and config.get("driver_type") == "WARP"
                    and Path(config["loaded_compiler"]).resolve() == compiler.resolve(), "Paired compiler configuration differs")
            phases = [e for e in events if e.get("event") == "phase_end"]
            require([e.get("phase") for e in phases] == ["D3DCompile", "D3D11CreateDevice", "CreatePixelShader"]
                    and all(e.get("hresult") == 0 for e in phases), "Original phase population failed")
            equality = [e for e in events if e.get("event") == "entire_dxbc_identity"]
            require(len(equality) == 1 and equality[0].get("equal") is True
                    and equality[0].get("bytes") == dxbc["bytes"], "Entire emitted DXBC identity failed")
            arm["compiled"] = original.identity(output)
            require(arm["compiled"]["sha256"] == dxbc["sha256"]
                    and arm["compiled"]["bytes"] == dxbc["bytes"], "Compiled output differs from archived actual output")
            arm["compile"] = phases[0]
            require(original.identity(executable) == built["executable"] and original.identity(compiler) == compiler_id
                    and original.identity(hlsl["path"]) == hlsl and original.identity(dxbc["path"]) == dxbc,
                    "An arm changed shared or program inputs")
            original.write_json(receipt, report)
        metrics = ("wall_seconds", "thread_user_seconds", "thread_kernel_seconds", "process_user_seconds", "process_kernel_seconds")
        report["balanced"] = {}
        for metric in metrics:
            values = {label: [a["compile"][metric] for a in report["arms"] if a["label"] == label] for label in INPUTS}
            require(all(type(v) in (int, float) and math.isfinite(v) and v >= 0 for vs in values.values() for v in vs),
                    "Invalid raw compiler sample")
            means = {label: statistics.fmean(vs) for label, vs in values.items()}
            report["balanced"][metric] = {"samples": values, "means": means,
                "candidate_over_baseline": means["C"] / means["E"] if means["E"] else None}
        require(source_identity(args.expected_source) == source, "Observer source changed during comparison")
        report["status"] = "observed"
    except Exception as error:
        report.update(status="failed", error=str(error))
    original.write_json(receipt, report)
    print(json.dumps({"phase": "run", "status": report["status"], "arms": len(report["arms"]),
                      "balanced": report.get("balanced", {})}))
    return int(report["status"] != "observed")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("phase", choices=("acquire", "run"))
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--build-receipt", type=Path)
    args = parser.parse_args()
    require(args.phase != "run" or args.build_receipt is not None, "Original build receipt is required")
    return acquire(args) if args.phase == "acquire" else run(args)


if __name__ == "__main__":
    raise SystemExit(main())
