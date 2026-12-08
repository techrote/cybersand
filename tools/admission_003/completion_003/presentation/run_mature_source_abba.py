#!/usr/bin/env python3
"""Four unchanged original Mature populations on one Windows host: B/C/C/B.

The retained successful B producer and same-run C producer authenticate both. Every original child keeps
its literal 1200-second watchdog; this supervisor does not change its workload,
profile creation, renderer, numerical predicates, cleanup or failure handling.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import subprocess
import sys
import time

BASELINE = "3eaefc2ce57816832a5d9854bb4e7adf1126b1f3"
BASELINE_RUN = "48075223531"
BASELINE_JOB = 147508301016
BASELINE_ATTEMPT = 1
BASELINE_NATIVE = {"artifact_id": 16175117247,
    "name": "native-candidate-windows-48075223531-1", "api_head_sha": BASELINE,
    "artifact_digest": "sha256:51d159593f381442767d61d7fb3bdad67dfdabb98af35f681ebdd3a6c707f8be",
    "bytes": 2909384}
BASELINE_RAPIER = {"artifact_id": 16173958923,
    "name": "windows-lfs-runtime-48075223531-1", "api_head_sha": BASELINE,
    "artifact_digest": "sha256:68da836b31588c804c548234e59b960f4c0890e7e26fc2caa8e3714dd5b1f902",
    "bytes": 3204414}
BASELINE_NATIVE_SHA256 = "19f15ed00d0e55ad9f5a7893aa4482dae5a1ac91ad9d61af31839ef98368edb8"
ORDER = ("baseline", "candidate", "candidate", "baseline")
NATIVE = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
ORIGINAL = "tools/admission_003/completion_002/qualification/run_candidate_controls.py"
ALLOWED_DELTA = {
    "godot/shaders/material_palette.gdshader",
    "godot/scripts/palette_material_domain_variant.gd",
    "godot/scripts/vapour_source_certificate.gd",
    "tools/admission_003/completion_002/qualification/static_region_readback.py",
    "tools/admission_003/completion_002/presentation/readback_region.py",
    "tools/admission_003/completion_002/presentation/test_readback_region.py",
    "docs/systems/material-appearance-and-rendering.md",
    "tools/admission_003/completion_003/presentation/MEGAFLORA-DISPATCH.md",
    "tools/admission_003/completion_003/presentation/megaflora-dispatch-controls.json",
    "tools/admission_003/completion_003/presentation/run_mature_source_abba.py",
    ".github/workflows/admission-003-completion-003-megaflora.yml",
}
REQUIRED_CONTROL_FILES = (
    ORIGINAL, "tools/ci/run_godot_regressions.py",
    "tools/ci/run_foundation_regressions.py", "tools/ci/run_windows_godot_regressions.py",
    "tools/ci/native_candidate_identity.py", "tools/ci/execution_policy.py",
    "tools/admission_003/completion_002/qualification/isolated_cli.py",
    "godot/tests/test_megaflora_performance_app.gd",
    "godot/tests/fixtures/megaflora_performance_rest_cut.json",
    "godot/tests/support/ci_execution_policy.json", "godot/project.godot",
    "godot/scripts/main.gd", "godot/scripts/simulation_worker.gd",
    "godot/scripts/palette_shader_selector.gd", "godot/scripts/palette_presentation_cache.gd",
    "third_party/godot-runtime.lock.json",
)


def require(value, message):
    if not value:
        raise ValueError(message)


def sha(path):
    value = hashlib.sha256()
    with Path(path).open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            value.update(chunk)
    return value.hexdigest()


def read(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def save(path, value):
    Path(path).write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def git(root, *arguments):
    return subprocess.check_output(["git", "-C", str(root), *arguments], timeout=60).decode().strip()


def producer(root, directory, source):
    require(git(root, "rev-parse", "HEAD") == source, "Checkout is not its exact source")
    subprocess.run([sys.executable, str(root / "tools/ci/native_candidate_identity.py"), str(directory)],
                   check=True, cwd=root, timeout=300)
    manifest = read(directory / "candidate-provenance.json")
    require(manifest["source_commit"] == manifest["build_commit"] == source,
            "Producer build/source differs")
    require(sha(root / NATIVE) == manifest["sha256"], "Installed native differs from its independent producer")
    require((directory / "source-sha.txt").read_text().strip() == source, "Producer source marker differs")
    return {"source": source, "tree": git(root, "rev-parse", "HEAD^{tree}"),
            "native_sha256": manifest["sha256"], "native_size": manifest["size"],
            "source_inputs": manifest["source_inputs"], "manifest_sha256": sha(directory / "candidate-provenance.json"),
            "toolchain_sha256": sha(directory / "toolchain.txt"), "rapier_sha256": sha(root / RAPIER)}


def summarize_arm(directory, source):
    scoped = read(directory / "scoped-candidate.json")
    require(scoped.get("source", {}).get("commit") == source
            and scoped.get("source_drift") is False, "Original source/runtime custody changed or is incomplete")
    cases = scoped.get("cases", [])
    original = [row for row in cases if row.get("case", {}).get("name") == "test_megaflora_performance_app"]
    require(len(original) == 1, "Original Mature missing or duplicated")
    row = original[0]
    process = row["process"]
    require(process.get("timeout_seconds") == 1200.0, "Original Mature watchdog changed")
    log = directory / "01-test_megaflora_performance_app" / process["log"]
    raw = log.read_text(encoding="utf-8", errors="replace")
    require(sha(log) == row["log_sha256"], "Raw original log differs from process custody")
    ready = row.get("installed_world", {})
    require(ready.get("source") == source and ready.get("rendering_driver") == "opengl3_angle"
            and ready.get("root_hdr_2d") is True and bool(ready.get("video_adapter")),
            "Original requested world adapter/source/HDR missing")
    prefix = "MEGAFLORA_PERFORMANCE_APP_RESULT "
    terminal = [json.loads(line[len(prefix):]) for line in raw.splitlines() if line.startswith(prefix)]
    passed = scoped.get("status") == "passed" and process.get("status") == "passed" \
        and process.get("returncode") == 0 and process.get("natural_completion") is True \
        and row.get("original_mature_terminal", {}).get("terminal_ok") is True
    if passed:
        require(len(terminal) == 1 and terminal[0].get("ok") is True
                and terminal[0].get("failures") == []
                and terminal[0].get("performance", {}).get("natural_shutdown") is True,
                "Original natural terminal missing")
        performance = terminal[0]["performance"]
        require(isinstance(performance.get("mature_census"), dict) and bool(performance["mature_census"])
                and isinstance(performance.get("recovered_census"), dict) and bool(performance["recovered_census"])
                and type(performance.get("response_steps")) is int and performance["response_steps"] > 0,
                "Original mature/recovered populations and damage response observation are missing")
    require(set(row.get("profile_roots", {})) == {"APPDATA", "LOCALAPPDATA", "TEMP", "TMP",
                "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME"}, "Original seven-variable fresh profile missing")
    result = {"status": "passed" if passed else "failed", "seconds": process["seconds"],
              "margin_seconds": 1200.0 - process["seconds"], "process": process,
              "scope_receipt_sha256": sha(directory / "scoped-candidate.json"),
              "log_sha256": sha(log), "video_adapter": ready["video_adapter"],
              "rendering_driver": ready["rendering_driver"], "root_hdr_2d": ready["root_hdr_2d"],
              "engine": scoped["engine"], "profile_roots": row["profile_roots"], "errors": scoped.get("errors", []),
              "original_mature_terminal": row.get("original_mature_terminal")}
    if terminal:
        t = terminal[-1]
        perf = t.get("performance", {})
        result.update(checks=t.get("checks"), source_identity=t.get("source_identity"),
                      play_windows=t.get("play_windows"),
                      phase_scalars={key: value for key, value in perf.items() if isinstance(value, (int, float, bool))},
                      mature_census=perf.get("mature_census"), recovered_census=perf.get("recovered_census"))
    return result


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline-root", type=Path, required=True)
    parser.add_argument("--candidate-root", type=Path, required=True)
    parser.add_argument("--candidate-source", required=True)
    parser.add_argument("--baseline-native", type=Path, required=True)
    parser.add_argument("--candidate-native", type=Path, required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--baseline-acquisition-receipt", type=Path, required=True)
    parser.add_argument("--baseline-native-id", type=int, required=True)
    parser.add_argument("--candidate-native-id", type=int, required=True)
    parser.add_argument("--baseline-rapier-id", type=int, required=True)
    parser.add_argument("--candidate-rapier-id", type=int, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    receipt = out / "mature-source-abba.json"
    report = {"schema": "cybersand.mature-source-abba.v1", "status": "running", "order": list(ORDER),
              "scope": "Same-host four original Mature applications. Fresh profiles each arm; cold GPU caches unverified. Actual growth overshoot, response steps and censuses retained, never normalized or assumed identical.",
              "original_watchdog_seconds": 1200, "full_admission": False, "physical_acceptance": False,
              "baseline_source": BASELINE, "candidate_source": args.candidate_source,
              "run_id": os.environ.get("GITHUB_RUN_ID"), "attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
              "host": {"platform": platform.platform(), "node": platform.node(), "processor": platform.processor(),
                       "logical_processors": os.cpu_count(), "supervisor_pid": os.getpid()},
              "artifact_ids": {key: getattr(args, key) for key in
                               ("baseline_native_id", "candidate_native_id", "baseline_rapier_id", "candidate_rapier_id")},
              "arms": [], "errors": []}
    save(receipt, report)
    began = time.monotonic()
    try:
        require(sys.platform == "win32", "Actual Windows host required")
        require(re.fullmatch(r"[0-9a-f]{40}", args.candidate_source)
                and args.candidate_source != BASELINE, "Exact distinct candidate required")
        acquisition = read(args.baseline_acquisition_receipt)
        require(acquisition.get("status") == "passed" and acquisition.get("source") == BASELINE
                and acquisition.get("producer_job", {}).get("id") == BASELINE_JOB
                and args.baseline_native_id == BASELINE_NATIVE["artifact_id"]
                and args.baseline_rapier_id == BASELINE_RAPIER["artifact_id"],
                "Baseline acquisition is not the authenticated original B producer")
        report["baseline_acquisition"] = acquisition
        report["baseline_acquisition_sha256"] = sha(args.baseline_acquisition_receipt)
        roots = {"baseline": args.baseline_root.resolve(), "candidate": args.candidate_root.resolve()}
        directories = {"baseline": args.baseline_native.resolve(), "candidate": args.candidate_native.resolve()}
        sources = {"baseline": BASELINE, "candidate": args.candidate_source}
        changed = set(git(roots["candidate"], "diff", "--name-only", BASELINE, args.candidate_source).splitlines())
        require(changed <= ALLOWED_DELTA and "godot/shaders/material_palette.gdshader" in changed,
                "Candidate contains unrelated source changes")
        report["changed_paths"] = sorted(changed)
        report["control_hashes"] = {relative: sha(roots["baseline"] / relative) for relative in REQUIRED_CONTROL_FILES}
        require(all(sha(roots["candidate"] / relative) == digest for relative, digest in report["control_hashes"].items()),
                "Original workload, Main, cache or execution controls differ")
        identities = {name: producer(roots[name], directories[name], sources[name]) for name in roots}
        for key in ("native_sha256", "native_size", "source_inputs", "toolchain_sha256", "rapier_sha256"):
            require(identities["baseline"][key] == identities["candidate"][key],
                    "Independent producer bytes, compiled source or toolchain differ: " + key)
        report["producers"] = identities
        report["godot_archive_sha256"] = sha(args.godot_archive)
        save(receipt, report)
        for ordinal, arm in enumerate(ORDER):
            directory = out / f"{ordinal:02d}-{arm}"
            command = [sys.executable, str(roots[arm] / ORIGINAL), "--platform", "windows", "--group", "mature",
                       "--material-domain", "default", "--static-region-cache", "off",
                       "--expected-source", sources[arm], "--native-candidate", str(directories[arm]),
                       "--godot-archive", str(args.godot_archive.resolve()), "--output", str(directory)]
            entry = {"ordinal": ordinal, "arm": arm, "source": sources[arm], "command": command}
            report["arms"].append(entry)
            save(receipt, report)
            # The original runner owns engine processes and all literal child
            # watchdogs. A failed original does not suppress the other arms.
            with (out / f"{ordinal:02d}-{arm}-supervisor.log").open("w", encoding="utf-8") as log:
                completed = subprocess.run(command, cwd=roots[arm], stdout=log, stderr=subprocess.STDOUT)
            entry["runner_returncode"] = completed.returncode
            try:
                entry["result"] = summarize_arm(directory, sources[arm])
                if completed.returncode != 0:
                    require(entry["result"]["status"] == "failed", "Failed original runner had contradictory success receipt")
            except Exception as error:
                entry["readback_error"] = repr(error)
            entry["supervisor_log_sha256"] = sha(out / f"{ordinal:02d}-{arm}-supervisor.log")
            save(receipt, report)
        require(all(entry.get("result", {}).get("status") == "passed"
                    and entry.get("runner_returncode") == 0 for entry in report["arms"]),
                "One or more unchanged original Mature populations failed")
        results = [entry["result"] for entry in report["arms"]]
        profiles = [tuple(sorted(row["profile_roots"].items())) for row in results]
        require(len(set(profiles)) == 4, "Original applications reused a profile")
        for key in ("video_adapter", "rendering_driver", "root_hdr_2d", "engine"):
            require(all(row[key] == results[0][key] for row in results), "Host/render controls differ: " + key)
        # Each unchanged original already seals all tracked Godot/native runtime
        # bytes before and after its child processes. summarize_arm requires that
        # exact source and an explicit False source_drift for every occurrence.
        baseline_mean = (results[0]["seconds"] + results[3]["seconds"]) / 2.0
        candidate_mean = (results[1]["seconds"] + results[2]["seconds"]) / 2.0
        report["comparison"] = {"baseline_mean_seconds": baseline_mean, "candidate_mean_seconds": candidate_mean,
                                "candidate_over_baseline": candidate_mean / baseline_mean,
                                "candidate_max_seconds": max(results[i]["seconds"] for i in (1, 2)),
                                "all_four_natural_completions": True,
                                "mature_censuses_equal": all(row.get("mature_census") == results[0].get("mature_census") for row in results),
                                "response_steps": [row.get("phase_scalars", {}).get("response_steps") for row in results],
                                "scope": "Raw complete application times; no normalization, deadline grace, population reduction or automatic promotion."}
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(repr(error))
    report["supervisor_seconds"] = time.monotonic() - began
    save(receipt, report)
    print(json.dumps({"status": report["status"], "comparison": report.get("comparison"), "errors": report["errors"]}))
    return int(report["status"] != "passed")


def acquire_baseline(argv):
    """Authenticate a deliberately retained producer without changing CI identity."""
    parser = argparse.ArgumentParser(description=acquire_baseline.__doc__)
    parser.add_argument("--destination", type=Path, required=True)
    parser.add_argument("--receipt", type=Path, required=True)
    args = parser.parse_args(argv)
    root = Path(__file__).resolve().parents[4]
    sys.path.insert(0, str(root / "tools/ci"))
    from performance_history import GitHub
    from download_godot_custody import download_artifacts
    client = GitHub(os.environ["GITHUB_TOKEN"], timeout=600)
    repository = os.environ["GITHUB_REPOSITORY"]
    require(repository == "techrote/cybersand", "Baseline belongs to another repository")
    run = client.json(f"/repos/{repository}/actions/runs/{BASELINE_RUN}")
    job = client.json(f"/repos/{repository}/actions/jobs/{BASELINE_JOB}")
    require(str(run.get("id")) == BASELINE_RUN and run.get("head_sha") == BASELINE
            and isinstance(run.get("run_attempt"), int) and run["run_attempt"] >= BASELINE_ATTEMPT,
            "Baseline workflow source/run identity changed")
    require(job.get("id") == BASELINE_JOB and str(job.get("run_id")) == BASELINE_RUN
            and job.get("run_attempt") == BASELINE_ATTEMPT and job.get("head_sha") == BASELINE
            and job.get("name") == "windows x86_64" and job.get("status") == "completed"
            and job.get("conclusion") == "success", "Original B producer did not complete successfully")
    log = client.request(f"/repos/{repository}/actions/jobs/{BASELINE_JOB}/logs", limit=16 * 1024 * 1024)
    text = log.decode("utf-8", errors="strict")
    require(BASELINE + " " + BASELINE_NATIVE_SHA256 in text, "Producer source/native log identity missing")
    receipt = {"schema": "cybersand.mature-baseline-acquisition.v1", "status": "running", "source": BASELINE,
               "producer_run": run, "producer_job": job, "producer_log_sha256": hashlib.sha256(log).hexdigest(),
               "scope": "Explicit retained successful B-head producer; current candidate run/source environment is not overridden.",
               "artifacts": []}
    args.destination.mkdir(parents=True, exist_ok=False)
    args.receipt.parent.mkdir(parents=True, exist_ok=True)
    args.receipt.with_suffix(".producer.log").write_bytes(log)
    for label, expected in (("native", BASELINE_NATIVE), ("rapier", BASELINE_RAPIER)):
        require("Artifact ID " + str(expected["artifact_id"]) in text
                and expected["artifact_digest"][7:] in text, "Expected immutable upload absent from producer log")
        metadata = client.json(f"/repos/{repository}/actions/artifacts/{expected['artifact_id']}")
        require(metadata.get("size_in_bytes") == expected["bytes"], "Baseline archive size changed")
        downloads = download_artifacts(client, repository, [expected], args.destination / label, run_id=BASELINE_RUN)
        receipt["artifacts"].append({"label": label, "metadata": metadata, "download": downloads[0]})
        save(args.receipt, receipt)
    receipt["status"] = "passed"
    save(args.receipt, receipt)
    print(json.dumps({"status": "passed", "baseline_source": BASELINE,
                      "artifacts": [row["download"]["artifact_id"] for row in receipt["artifacts"]]}))
    return 0


if __name__ == "__main__":
    raise SystemExit(acquire_baseline(sys.argv[2:]) if sys.argv[1:2] == ["acquire-baseline"] else main())
