#!/usr/bin/env python3
"""Same-host G/candidate/candidate/G native comparison of the original selected case.

The observer, original 653 checks, scene, 2048 target ticks and 1200-second
process watchdog are unchanged. This is a selected-workload comparison, not
the complete thirteen-landscape application or admission.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import statistics
import subprocess
import sys
import time
import zipfile

ROOT = Path(__file__).resolve().parents[4]
sys.path[:0] = [str(ROOT / "tools/ci"), str(ROOT / "tools/rapier_production"),
               str(ROOT / "tools/cumulative_runtime_preflight"),
               str(ROOT / "tools/admission_003/completion_002/qualification"),
               str(ROOT / "tools/rapier_synthesis")]
import coverage_inventory as coverage
import bounded_campaign_process
import custody
import download_godot_custody as download
import native_runtime
import performance_history
import qualify as engine_tools
import run_godot_regressions as runner
import run_windows_godot_regressions as windows
import runtime_publication
from isolated_cli import fresh_environment, PROFILE_KEYS

BASE = "42a4b55a0b338343828af2b3d6aa4424dd03cacb"
BASE_TREE = "caf3582411574edf0676711acf48a93612afc352"
NATIVE_N = "1957805834dbd07361e5f68b9ee78f3041d9aa9e"
CANDIDATE = "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
CANDIDATE_RUN = 48140979426
CANDIDATE_JOBS = {"linux": 147742201898, "windows": 147742202335}
CANDIDATE_ARTIFACTS = {
    "linux": {"artifact_id": 16207385641,
              "artifact_digest": "sha256:94d5c7bd89ee4eeaf1e47bc4b8d870e7a743fde211662853e953a6f0a715c05b"},
    "windows": {"artifact_id": 16206755690,
                "artifact_digest": "sha256:faedbcf78468eb5536a10baf5fadd440f276d0ccd8e04fcdd457ff268ae0a08c"},
}
PRODUCER = ".github/workflows/cumulative-runtime-delivery-001.yml"
CANDIDATE_BRANCH = "codex/admission-003-completion-003-wave-integration"
OBSERVER = "tools/admission_003/completion_003/native/megatransect_wave_observer.gd"
OBSERVER_SHA = "d2be42cec3f64c844477d8735e9d16c6580b23c1554310aee069b941713e030e"
WORLD_INPUTS = {
    "native/src/world.cpp": "3288381112cd4ca8e9d89a560e1727935f1b6c08b3960390a4dae40b730f5d58",
    "native/src/world_wave.inc": "29122ed96b1c0d263ae69f8482ca1155175bdee5190a51d9108fa3ef1343e1e1",
}
BASE_ARTIFACTS = {
    "linux": {"artifact_id": 16197366514, "job_id": 147680611309,
              "artifact_digest": "sha256:84f6fd97b8acdf20cb1c02a44f650f5304f877f4ce1c9a79a3f7e8a4f31a5ca5",
              "runtime_sha256": "dfec66351f1adf664d411ca4d6f3764eeb89d7323ead950fa32ce09c84acbcfa"},
    "windows": {"artifact_id": 16196588709, "job_id": 147680611487,
                "artifact_digest": "sha256:cfa3b606e3e4daf1da22258685f8ff6c5ea5c5ed042022318e923737608adaed",
                "runtime_sha256": "dab1e18ffab6b3a28e343f52c3df25d71c49d5379fd2458cc7d85f87a6a85cc4"},
}
RAPIER = {
    "linux": "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
    "windows": "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def save(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(path.suffix + ".tmp")
    temporary.write_text(json.dumps(value, indent=2, allow_nan=False) + "\n", encoding="utf-8")
    temporary.replace(path)


def pages(client, endpoint, field):
    rows, total = [], None
    for page in range(1, 21):
        value = client.json(endpoint + f"?per_page=100&page={page}")
        require(type(value.get("total_count")) is int and isinstance(value.get(field), list), "Provider page shape")
        if total is None:
            total = value["total_count"]
        require(total == value["total_count"], "Provider population changed while paging")
        rows.extend(value[field])
        if len(value[field]) < 100:
            break
    require(len(rows) == total and len({row["id"] for row in rows}) == len(rows), "Incomplete provider pagination")
    return rows


class RetainedGitHub(performance_history.GitHub):
    def __init__(self, token, out):
        super().__init__(token, timeout=540.0)
        self.out = out

    def request(self, path, *, limit=performance_history.MAX_MEMBER_BYTES):
        value = super().request(path, limit=limit)
        match = re.fullmatch(r"/repos/techrote/cybersand/actions/artifacts/([0-9]+)/zip", path)
        if match:
            (self.out / (match.group(1) + "-original.zip")).write_bytes(value)
        return value


def acquire_one(client, out, platform, source, run_id, attempt, baseline):
    endpoint = "/repos/techrote/cybersand"
    run = client.json(endpoint + f"/actions/runs/{run_id}/attempts/{attempt}")
    require(run.get("id") == run_id and run.get("run_attempt") == attempt
            and run.get("head_sha") == source and run.get("path", "").split("@")[0] == PRODUCER
            and run.get("event") == "workflow_dispatch"
            and run.get("head_branch") == ("integration/cumulative-foundation-performance-closure-002" if baseline else CANDIDATE_BRANCH),
            "Exact native producer run/source/attempt/route")
    jobs = pages(client, endpoint + f"/actions/runs/{run_id}/attempts/{attempt}/jobs", "jobs")
    matching = [job for job in jobs if job.get("name") == f"native-build ({platform})"]
    require(len(matching) == 1, "Unique original native producer job")
    job = matching[0]
    require(job.get("head_sha") == source and job.get("run_attempt") == attempt
            and job.get("status") == "completed" and job.get("conclusion") == "success", "Native producer actually succeeded")
    if not baseline:
        require(job["id"] == CANDIDATE_JOBS[platform], "Exact observed N producer job")
    artifacts = pages(client, endpoint + f"/actions/runs/{run_id}/artifacts", "artifacts")
    name = f"cumulative-runtime-native-{platform}-{run_id}-{attempt}"
    matches = [row for row in artifacts if row.get("name") == name]
    require(len(matches) == 1, "Unique exact producer-attempt artifact")
    artifact = matches[0]
    if baseline:
        pin = BASE_ARTIFACTS[platform]
        require(artifact["id"] == pin["artifact_id"] and artifact.get("digest") == pin["artifact_digest"]
                and job["id"] == pin["job_id"], "Frozen G producer identity")
    else:
        pin = CANDIDATE_ARTIFACTS[platform]
        require(artifact["id"] == pin["artifact_id"] and artifact.get("digest") == pin["artifact_digest"],
                "Exact already-produced N artifact")
    raw_log = client.request(endpoint + f"/actions/jobs/{job['id']}/logs", limit=16 * 1024 * 1024)
    log = raw_log.decode("utf-8-sig")
    require(name in log and str(artifact["id"]) in log
            and artifact["digest"].removeprefix("sha256:") in log, "Actual upload log joins immutable artifact")
    prefix = "B" if baseline else "C"
    (out / (prefix + "-producer.log")).write_bytes(raw_log)
    save(out / (prefix + "-provider.json"), {"run": run, "jobs": jobs, "job": job, "artifact": artifact})
    row = {"artifact_id": artifact["id"], "name": name, "api_head_sha": source,
           "artifact_digest": artifact["digest"]}
    receipt = download.download_artifacts(client, "techrote/cybersand", [row], out / prefix, run_id=str(run_id))
    return {"provider": {"run_id": run_id, "attempt": attempt, "source": source,
                         "whole_run_status": run.get("status"), "whole_run_conclusion": run.get("conclusion"),
                         "job_id": job["id"], "job_conclusion": job["conclusion"]},
            "artifact": receipt[0], "producer_log_sha256": hashlib.sha256(raw_log).hexdigest()}


def acquire(args):
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"status": "running", "platform": args.platform, "source": args.expected_source,
              "admission": False, "artifacts": {}}
    try:
        client = RetainedGitHub(os.environ.get("GITHUB_TOKEN", ""), out)
        report["artifacts"]["B"] = acquire_one(client, out, args.platform, BASE, 48123619608, 1, True)
        save(out / "acquisition.json", report)
        report["artifacts"]["C"] = acquire_one(client, out, args.platform, args.candidate_source,
                                               args.candidate_run, args.candidate_attempt, False)
        report["status"] = "passed"
    except Exception as error:
        report.update(status="failed", error=type(error).__name__ + ": " + str(error))
    finally:
        save(out / "acquisition.json", report)
    require(report["status"] == "passed", report.get("error", "acquisition failed"))


def source_guard(expected, original_inputs=None):
    with windows.metadata_budget():
        require(windows.git(ROOT, "rev-parse", "HEAD").decode().strip() == expected, "Observer source changed")
        tree = windows.git(ROOT, "rev-parse", "HEAD^{tree}").decode().strip()
        windows.git(ROOT, "diff", "--exit-code", "HEAD", "--", *coverage.SOURCE_SCOPES,
                    ":!godot/.godot", *[":!" + p for p in coverage.RUNTIME_PATHS])
        require(not coverage.untracked_source(ROOT), "Untracked/ignored source could change the comparison")
        inputs = custody.current(ROOT)
        require(original_inputs is None or inputs == original_inputs, "Complete native/build input identity changed")
        require(sha(ROOT / OBSERVER) == OBSERVER_SHA, "Original reviewed observer changed")
        return {"source": expected, "tree": tree, "native_inputs": inputs}


def selected_readback(directory, observer_sha):
    original = directory / "original/megaflora-app-readback.json"
    stages = directory / "stages.json"
    readback, stage = json.loads(original.read_text()), json.loads(stages.read_text())
    require(readback.get("ok") is True and readback.get("failures") == [] and readback.get("checks") == 653,
            "Original selected 653-check population")
    require(len(readback["landscapes"]) == 1, "One original selected landscape")
    scene = readback["landscapes"][0]
    require(scene["scene"] == "megaflora002-megatransect" and scene["extent"] == [8192, 1024]
            and scene["target_semantic_ticks"] == 2048 and scene["last_tick"] - scene["first_tick"] >= 2048
            and scene["native_backend"] == "CyberNativeCellWorld" and scene["ordinary_workbench"] is True,
            "Original landscape, extent and tick work")
    require(stage["observer_sha256"] == observer_sha and len(stage["windows"]) == 1, "Original observer identity/population")
    window = stage["windows"][0]
    measured = window["original_measurement"]
    require(window["accepted"] is True and measured["completed_window"] is True
            and measured["target_semantic_ticks"] == 2048 and measured["timeout_seconds"] == 1200
            and measured["semantic_ticks"] >= 2048 and 0 < measured["elapsed_seconds"] <= 1200,
            "Original natural completed window")
    samples, joined = window["samples"], []
    keys = ("prepare_ns", "column_ns", "flux_ns", "apply_ns", "merge_ns", "launch_ns")
    for previous, current in zip(samples, samples[1:]):
        before, after = previous["wave_status"]["column_probe"], current["wave_status"]["column_probe"]
        if after["ticks"] - before["ticks"] != 1:
            continue
        require(current["wave_status"]["workers_requested"] == 1 and current["wave_status"]["substeps"] == 2,
                "Original worker/substep configuration")
        phases = {key: (after[key] - before[key]) / 1e6 for key in keys}
        require(all(value >= 0 for value in phases.values()), "Stage counters moved backwards")
        joined.append({"tick": current["tick"], **phases})
    require(len(joined) >= 2000, "Original bounded stage observation coverage")
    save(directory / "joined-wave-stages.json", joined)
    return {"checks": 653, "play_seconds": measured["elapsed_seconds"],
            "first_tick": scene["first_tick"], "last_tick": scene["last_tick"],
            "native_mean_ms": statistics.mean(row["simulation_time_ms"] for row in samples[1:]),
            "render_mean_ms": statistics.mean(row["render_exchange_time_ms"] for row in samples[1:]),
            "snapshot_mean_ms": statistics.mean(row["snapshot_copy_time_ms"] for row in samples[1:]),
            "full_refresh_samples": sum(row["render_full_refresh"] for row in samples), "samples": len(samples),
            "stage_means_ms": {key: statistics.mean(row[key] for row in joined) for key in keys},
            "before_census_sha256": hashlib.sha256(json.dumps(scene["counts_before"], sort_keys=True).encode()).hexdigest(),
            "direct_smoke_hash": readback["direct_native_smoke"]["hash"],
            "readback_sha256": sha(original), "stages_sha256": sha(stages)}


def prepare(args):
    out, acquired = args.output.resolve(), args.acquired.resolve()
    report = {}
    baseline_checkout = Path(os.environ.get("RUNNER_TEMP", str(out.parent))) / ("megatrans-native-G-" + args.platform)
    require(not baseline_checkout.exists(), "Baseline source checkout must be fresh")
    require((args.platform == "windows") == (os.name == "nt"), "Actual operating system differs")
    initial = source_guard(args.expected_source)
    report["source_identity"] = initial
    with windows.metadata_budget():
        windows.git(ROOT, "merge-base", "--is-ancestor", NATIVE_N, args.candidate_source)
        windows.git(ROOT, "merge-base", "--is-ancestor", args.candidate_source, args.expected_source)
        require(windows.git(ROOT, "rev-parse", BASE + "^{tree}").decode().strip() == BASE_TREE, "Frozen G tree")
        changed = windows.git(ROOT, "diff", "--name-only", BASE, "HEAD", "--", "native/include", "native/src", "godot/native_extension").decode().splitlines()
        require(set(changed) == set(WORLD_INPUTS), "Exactly the two reviewed compiled source deltas")
        require(all(sha(ROOT / name) == value for name, value in WORLD_INPUTS.items()), "Reviewed native bytes")
        app_delta = windows.git(ROOT, "diff", "--name-only", BASE, "HEAD", "--", "godot", "materials", "third_party").decode().splitlines()
        require(not app_delta, "Application/history/configuration differs from G")
        # A separate ordinary checkout lets each original validator inspect
        # the source it authenticates; neither runtime manifest is rewritten.
        windows.git(ROOT, "worktree", "add", "--detach", str(baseline_checkout), BASE)
    acquisition = json.loads((acquired / "acquisition.json").read_text())
    require(acquisition["status"] == "passed" and acquisition["platform"] == args.platform
            and acquisition["source"] == args.expected_source, "Exact acquisition receipt")
    for arm, source, run_id, attempt in (("B", BASE, 48123619608, 1), ("C", args.candidate_source, args.candidate_run, args.candidate_attempt)):
        entry = acquisition["artifacts"][arm]
        provider = entry["provider"]
        require(provider["source"] == source and provider["run_id"] == run_id and provider["attempt"] == attempt
                and provider["job_conclusion"] == "success", "Prepared acquisition actual producer join")
        original = acquired / (str(entry["artifact"]["artifact_id"]) + "-original.zip")
        require(sha(original) == entry["artifact"]["sha256"] and original.stat().st_size == entry["artifact"]["bytes"], "Retained original archive hash")
        with zipfile.ZipFile(original) as archive:
            names = {item.filename for item in archive.infolist() if not item.is_dir()}
            actual = {path.relative_to(acquired / arm).as_posix() for path in (acquired / arm).rglob("*") if path.is_file()}
            require(names == actual and archive.testzip() is None, "Complete original payload inventory and CRC")
            require(all(archive.read(name) == (acquired / arm / name).read_bytes() for name in names), "Every consumed byte equals retained immutable archive")
    report["acquisition_sha256"] = sha(acquired / "acquisition.json")
    runtimes, manifests = {}, {}
    for arm, source_root, producer_source in (("B", baseline_checkout, BASE), ("C", ROOT, args.candidate_source)):
        manifest = acquired / arm / "native-candidate.json"
        verified = native_runtime.verify(source_root, manifest, args.platform)
        joined = custody.verify(source_root, acquired / arm / "native-input-custody.json", manifest, args.platform)
        require(verified["manifest"]["source_commit"] == producer_source, "Runtime and actual producer source differ")
        process = json.loads((acquired / arm / "extension-build/receipt.json").read_text())
        require(process.get("status") == "passed" and process.get("natural_completion") is True
                and process.get("returncode") == 0 and process.get("timed_out") is False
                and process["source"]["commit"] == producer_source
                and process["log_sha256"] == sha(acquired / arm / "extension-build/command.log"), "Actual successful pinned extension build")
        report.setdefault("runtime_custody", {})[arm] = {"native": verified, "full_inputs": joined, "build": process}
        manifests[arm] = verified["manifest"]
        runtimes[arm] = Path(verified["library"])
    require(manifests["B"]["sha256"] == BASE_ARTIFACTS[args.platform]["runtime_sha256"], "Frozen G native bytes")
    require(manifests["B"]["toolchain"] == manifests["C"]["toolchain"], "Compiler and static godot-cpp identities must match")
    require(manifests["B"]["build_inputs"] == manifests["C"]["build_inputs"], "Original build flags/tooling must match")
    require(set(manifests["B"]["source_inputs"]) == set(manifests["C"]["source_inputs"]), "Complete compiled source population")
    delta = {name for name, value in manifests["B"]["source_inputs"].items() if manifests["C"]["source_inputs"][name] != value}
    require(delta == set(WORLD_INPUTS), "Only exact World/Wave input changes")
    rapier_manifest = json.loads((ROOT / f"godot/addons/godot-rapier2d/runtime-provenance.{args.platform}.json").read_text())
    report["rapier"] = runtime_publication.verify_backend_provenance(ROOT, rapier_manifest, args.platform)
    rapier_hash = sha(ROOT / RAPIER[args.platform])
    godot, report["engine"] = engine_tools.prepare_engine(args.godot_archive.resolve())
    require(sha(ROOT / OBSERVER) == OBSERVER_SHA, "Exact original observer")
    report["observer_sha256"] = OBSERVER_SHA
    report["runtime_paths"] = {arm: str(path) for arm, path in runtimes.items()}
    report["engine_binary"] = str(godot)
    report["rapier_sha256"] = rapier_hash
    return report


class SynchronousMetadataWaits:
    """Retain actual waits without changing any original metadata operation.

This observer is installed only in the short metadata child. Every admitted
operation is a synchronous Git query/checkout or the pinned engine --version.
It never wraps an application case, changes a command, or supplies retirement
authority for an unobserved historical Windows process handle.
"""
    def __init__(self):
        self.rows, self.processes = [], []
        self.original = subprocess.Popen

    def __enter__(self):
        def create(command, *args, **kwargs):
            require(isinstance(command, (tuple, list)) and command and not kwargs.get("shell"),
                    "Metadata only permits explicit synchronous command arguments")
            executable = Path(str(command[0])).name.lower()
            require(executable in ("git", "git.exe")
                    or (executable.startswith("godot_v4.7-stable_") and list(command[1:]) == ["--version"]),
                    "Unknown metadata subprocess")
            process = self.original(command, *args, **kwargs)
            row = {"command": [str(value) for value in command], "pid": process.pid,
                   "wait_completed": False, "waits": 0, "returncode": None}
            self.rows.append(row)
            self.processes.append(process)
            original_wait = process.wait
            def wait(*values, **options):
                result = original_wait(*values, **options)
                row.update(wait_completed=True, waits=row["waits"] + 1, returncode=result)
                return result
            process.wait = wait
            return process
        subprocess.Popen = create
        return self

    def __exit__(self, kind, value, trace):
        subprocess.Popen = self.original
        for process, row in zip(self.processes, self.rows):
            row["currently_live"] = process.poll() is None
        if kind is None:
            require(self.rows and all(row["wait_completed"] and row["returncode"] == 0
                                     and row["currently_live"] is False for row in self.rows),
                    "Every original metadata subprocess must have an actual successful wait")
        return False


def metadata(args):
    out = args.output.resolve()
    report = {"status": "running"}
    observed = SynchronousMetadataWaits()
    try:
        with observed:
            report.update(prepare(args) if args.mode == "prepare" else {"source_identity": source_guard(args.expected_source)})
        report["status"] = "passed"
    except Exception as error:
        report.update(status="failed", error=type(error).__name__ + ": " + str(error))
    finally:
        report["synchronous_subprocess_waits"] = observed.rows
        save(out / "metadata.json", report)
    require(report["status"] == "passed", report.get("error", "metadata failed"))


def owned_metadata(args, out, label, mode, *, script_path=None):
    directory = out / "metadata" / label
    directory.mkdir(parents=True, exist_ok=False)
    command = [sys.executable, str(script_path or Path(__file__).resolve()), mode,
               "--expected-source", args.expected_source, "--candidate-source", args.candidate_source,
               "--candidate-run", str(args.candidate_run), "--candidate-attempt", str(args.candidate_attempt),
               "--platform", args.platform, "--output", str(directory)]
    if mode == "prepare":
        command += ["--acquired", str(args.acquired.resolve()), "--godot-archive", str(args.godot_archive.resolve())]
    result = bounded_campaign_process.run_campaign(command, cwd=ROOT, timeout=300.0,
                                                    record_path=directory / "process-owner.json")
    owner = json.loads((directory / "process-owner.json").read_text())
    require(result.returncode == 0 and owner.get("timed_out") is False
            and owner.get("parent_left_descendants") is False and owner.get("original_error") == ""
            and owner.get("retirement_error") == ""
            and owner.get("status") in ("retired", "retirement-unproven"), "Original300-second metadata owner refused")
    report = json.loads((directory / "metadata.json").read_text())
    require(report.get("status") == "passed", "Incomplete owned source/runtime proof")
    waits = report.get("synchronous_subprocess_waits")
    require(isinstance(waits, list) and waits and all(row.get("wait_completed") is True
            and row.get("returncode") == 0 and row.get("currently_live") is False for row in waits),
            "Metadata lacks independent synchronous child-wait evidence")
    # The original owner cannot recover handles for historical Windows children
    # that already exited. Keep that distinction literal: metadata acceptance
    # uses successful synchronous waits plus no current live descendants, and
    # never changes a retired=false receipt into a physical-retirement claim.
    report["metadata_owner"] = {"receipt_sha256": sha(directory / "process-owner.json"),
                                "historical_handles_retired": owner.get("retired"),
                                "proof": owner.get("retirement_proof"),
                                "current_live_descendants": False,
                                "scope": "Synchronous source/runtime metadata only; no application owner override"}
    return report


def run(args, *, metadata_owner=None):
    metadata_owner = metadata_owner or owned_metadata
    out, acquired = args.output.resolve(), args.acquired.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.original-megatransect-pinned-native-abba.v1", "status": "running",
              "order": ["B", "C", "C", "B"], "arms": [], "admission": False, "physical_acceptance": False,
              "scope": "Same-host original selected653-check8192x1024/2048-target-tick native comparison; not the complete13-landscape gate. Original Play overshoot remains observable.",
              "platform": args.platform, "run_id": os.environ.get("GITHUB_RUN_ID"),
              "attempt": os.environ.get("GITHUB_RUN_ATTEMPT")}
    target = ROOT / "godot/addons/cybersand_native/bin" / native_runtime.NAMES[args.platform]
    original_native = None
    try:
        prepared = metadata_owner(args, out, "00-prepare", "prepare")
        report["prepared"] = prepared
        initial = prepared["source_identity"]
        manifests = {arm: prepared["runtime_custody"][arm]["native"]["manifest"] for arm in ("B", "C")}
        runtimes = {arm: Path(path) for arm, path in prepared["runtime_paths"].items()}
        godot = Path(prepared["engine_binary"])
        rapier_hash = prepared["rapier_sha256"]
        original_native = target.read_bytes()
        # One ordinary headless import before the measured fresh processes; no
        # shader/GPU cache is prewarmed or claimed cold by this native comparison.
        shutil.copy2(runtimes["B"], target)
        imported = out / "import"
        imported.mkdir()
        import_case = runner.Case("import", ("--editor", "--quit"), 1200.0, 3.0)
        env = fresh_environment(imported / "profiles", "fresh", {k: v for k, v in os.environ.items() if not k.startswith(("CYBERSAND_", "MEGAFLORA_", "MEGATRANSECT_"))})
        env.update(GODOT_SILENCE_ROOT_WARNING="1", CYBERSAND_CI_WATCHDOG_SCALE="1")
        process, failed = runner.run_case(str(godot), import_case, imported, "preflight", env=env)
        report["import"] = {"process": process, "failed": failed, "log_sha256": sha(imported / process["log"])}
        require(not failed and process.get("natural_completion") is True, "Original import did not pass")
        case = runner.Case("original_megatransect_native_abba", ("--script", str(ROOT / OBSERVER)), 1200.0, 240.0, False)
        for index, arm in enumerate(report["order"], 1):
            observed = metadata_owner(args, out, f"{index}-before", "guard")["source_identity"]
            require(observed == initial, "Source and complete native inputs changed before arm")
            directory = out / f"{index}-{arm}"
            directory.mkdir()
            shutil.copy2(runtimes[arm], target)
            require(sha(target) == manifests[arm]["sha256"] and sha(ROOT / RAPIER[args.platform]) == rapier_hash,
                    "Actual installed native/Rapier bytes")
            env = fresh_environment(directory / "profiles", "fresh", {k: v for k, v in os.environ.items() if not k.startswith(("CYBERSAND_", "MEGAFLORA_", "MEGATRANSECT_"))})
            env.update(GODOT_SILENCE_ROOT_WARNING="1", CYBERSAND_CI_WATCHDOG_SCALE="1",
                       MEGAFLORA_SOURCE_SHA=args.expected_source, MEGAFLORA_EXPECTED_NATIVE_SHA256=manifests[arm]["sha256"],
                       MEGAFLORA_APP_SCENES="megaflora002-megatransect", MEGAFLORA_APP_EVIDENCE_DIR=str(directory / "original"),
                       MEGATRANSECT_STAGE_OUTPUT=str(directory / "stages.json"))
            save(out / "receipt.json", report)
            print(json.dumps({"phase": "starting", "index": index, "arm": arm, "native_sha256": manifests[arm]["sha256"]}), flush=True)
            process, failed = runner.run_case(str(godot), case, directory, "case", env=env)
            row = {"index": index, "arm": arm, "process": process, "failed": failed,
                   "log_sha256": sha(directory / process["log"]), "profile_roots": {key: env[key] for key in PROFILE_KEYS}}
            report["arms"].append(row)
            save(out / "receipt.json", report)
            observed = metadata_owner(args, out, f"{index}-after", "guard")["source_identity"]
            require(observed == initial, "Source and complete native inputs changed during arm")
            row["accepted"] = not failed and process.get("natural_completion") is True and process.get("returncode") == 0
            try:
                row.update(selected_readback(directory, OBSERVER_SHA))
                row["readback_status"] = "passed"
            except Exception as error:
                row.update(accepted=False, readback_status="failed", readback_error=type(error).__name__ + ": " + str(error))
            require(sha(target) == manifests[arm]["sha256"] and sha(ROOT / RAPIER[args.platform]) == rapier_hash,
                    "Runtime bytes changed during original process")
            save(out / "receipt.json", report)
            print(json.dumps({key: value for key, value in row.items() if key != "process"}), flush=True)
        report["failed_arms"] = [row["index"] for row in report["arms"] if not row["accepted"]]
        require(not report["failed_arms"], "Original independent arms failed; all remaining safe legs were retained, no balanced pass")
        require(len({row["before_census_sha256"] for row in report["arms"]}) == 1
                and len({row["direct_smoke_hash"] for row in report["arms"]}) == 1, "Same original initial worlds/native smoke")
        report["balanced"] = {}
        for key in ("play_seconds", "native_mean_ms", "render_mean_ms", "snapshot_mean_ms"):
            means = {arm: statistics.mean(row[key] for row in report["arms"] if row["arm"] == arm) for arm in ("B", "C")}
            report["balanced"][key] = {**means, "C_over_B": means["C"] / means["B"]}
        report["status"] = "passed"
    except Exception as error:
        report.update(status="failed", error=type(error).__name__ + ": " + str(error))
    finally:
        if original_native is not None:
            target.write_bytes(original_native)
            report["original_runtime_restored"] = sha(target) == hashlib.sha256(original_native).hexdigest()
            if not report["original_runtime_restored"]:
                report["status"] = "failed"
        save(out / "receipt.json", report)
    print(json.dumps({"status": report["status"], "error": report.get("error"), "balanced": report.get("balanced")}), flush=True)
    require(report["status"] == "passed", report.get("error", "comparison failed"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("acquire", "prepare", "guard", "run"))
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--candidate-source", required=True)
    parser.add_argument("--candidate-run", type=int, required=True)
    parser.add_argument("--candidate-attempt", type=int, required=True)
    parser.add_argument("--platform", choices=("linux", "windows"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--acquired", type=Path)
    parser.add_argument("--godot-archive", type=Path)
    args = parser.parse_args()
    require(all(re.fullmatch("[0-9a-f]{40}", value) for value in (args.expected_source, args.candidate_source)), "Exact source IDs")
    require(args.candidate_run > 0 and args.candidate_attempt > 0, "Exact positive producer run/attempt")
    require(args.candidate_source == CANDIDATE and args.candidate_run == CANDIDATE_RUN
            and args.candidate_attempt == 1, "Exactly the observed N fresh producer")
    if args.mode == "acquire":
        acquire(args)
    elif args.mode in ("prepare", "guard"):
        if args.mode == "prepare":
            require(args.acquired is not None and args.godot_archive is not None, "Original acquired runtimes and pinned engine required")
        metadata(args)
    else:
        require(args.acquired is not None and args.godot_archive is not None, "Original acquired runtimes and pinned engine required")
        run(args)


if __name__ == "__main__":
    main()
