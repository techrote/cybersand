#!/usr/bin/env python3
"""Same-source original Mature: Windows ON/OFF/OFF/ON, Linux default/ON.

Only two explicit opt-in variables enter the unchanged original runner at its
fresh_environment boundary. Source, renderer, runtime, all scientific work,
original process owners, cleanup and literal1200 clocks remain unchanged.
The synchronous original supervisor owns every Godot child. The outer Actions
execution step is the additional hard bound (292 minutes Windows,150 Linux);
provider job cancellation/cleanup is outside the per-case natural-return proof.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
import math
import os
from pathlib import Path, PurePosixPath, PureWindowsPath
import platform
import re
import shutil
import subprocess
import sys
import time
import zipfile

ROOT = Path(__file__).resolve().parents[4]
SELF = "tools/admission_003/completion_003/performance/emission_mature_comparison.py"
TEST = "tools/admission_003/completion_003/performance/test_emission_mature_comparison.py"
INTENT = "tools/admission_003/completion_003/performance/emission_mature_intent.json"
WORKFLOW = ".github/workflows/admission-003-emission-mature-comparison.yml"
ORIGINAL = "tools/admission_003/completion_002/qualification/run_candidate_controls.py"
ORIGINAL_SHA256 = "7a8b2ad34367bb4b6d6dbbf562c3b87bd5aa023fc203a8332235868e7daba9a3"
CORRECTNESS = "tools/admission_003/completion_003/presentation/run_emission_target_controls.py"
SOURCE = "fdeaa353aa019c051f385111dea1f028a7e89961"
TREE = "2b18586f759f61e62e3c5a30c4bfef1a2a7b0dd5"
APP_BRANCH = "codex/admission-003-completion-003-emission-combined"
OBSERVER_BRANCH = "codex/admission-003-completion-003-emission-mature"
CORRECTNESS_WORKFLOW = ".github/workflows/admission-003-emission-target-controls.yml"
CORRECTNESS_WORKFLOW_SHA256 = "896bbe6f1eec3415d12b4002aecbea9faccbb85dacca39151aa8e2894b871e4e"
SCOPED_WORKFLOW = ".github/workflows/admission-003-completion-002.yml"

LINUX_PRODUCER_SOURCE = "a21e645b8464d02bb2aed8d7d629ef789ed30f7c"
LINUX_PRODUCER_TREE = "2ebaa4359b9b9671be25150f9cd89c4adefe3d39"
LINUX_PRODUCER_BRANCH = "codex/admission-003-completion-003-emission-linux-producer"
LINUX_PRODUCER_WORKFLOW = ".github/workflows/admission-003-emission-linux-producer.yml"
LINUX_PRODUCER_JOB = "linux build x86_64 (fixed application, separate observer)"
LINUX_PRODUCER_FILES = {
    "tools/admission_003/completion_003/performance/linux_native_producer.py":
        ("157b55ad8be8667d90f6c2373e2195b3612a4c52", "bcd174d20e1c2946b839c983c52633fa4db4899e80cf7927b3d3c23fcf5c591b"),
    "tools/admission_003/completion_003/performance/test_linux_native_producer.py":
        ("2c4632d8ace5109301820c11be0b1aea257ba01c", "c3fafc5b86afe2d5803fb2c9ffe726102dff3be63b07c296cc8cb983b2b434f5"),
    LINUX_PRODUCER_WORKFLOW:
        ("4ced4e79c522c730a0c5fe5ad0d17e5a23ec217d", "7bea4014476eca9436dca96684187ad149b32b6a82390a6e05d6c826b1202562"),
}
ORDERS = {"windows": ("on", "off", "off", "on"), "linux": ("default", "on")}
PROFILE_KEYS = {"APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"}
ENV_KEY = "CYBERSAND_EXPERIMENTAL_EMISSION_REUSE"
TRACE_KEY = "CYBERSAND_EMISSION_REUSE_TRACE"
NATIVE = {"linux": "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
          "windows": "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"}
RAPIER = {"linux": "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
          "windows": "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"}
CONTROL_FILES = (
    ORIGINAL, CORRECTNESS, "tools/ci/run_godot_regressions.py",
    "tools/ci/run_windows_godot_regressions.py", "tools/ci/run_foundation_regressions.py",
    "tools/ci/native_candidate_identity.py", "tools/ci/lfs_runtime_artifact.py",
    "tools/ci/execution_policy.py", "tools/ci/godot_process_monitor.py",
    "tools/ci/windows_process_reader.py", "tools/ci/godot_timeout_diagnostics.py",
    "tools/admission_003/completion_002/qualification/coverage_inventory.py",
    "tools/admission_003/completion_002/qualification/isolated_cli.py",
    "tools/admission_003/completion_002/qualification/static_region_readback.py",
    "godot/tests/test_megaflora_performance_app.gd",
    "godot/tests/fixtures/megaflora_performance_rest_cut.json",
    "godot/tests/support/ci_execution_policy.json", "godot/project.godot",
    "godot/scripts/main.gd", "godot/scripts/simulation_worker.gd",
    "godot/scripts/emission_presentation_reuse.gd",
    "godot/scripts/palette_material_domain_certificate.gd",
    "godot/shaders/material_palette.gdshader", "godot/shaders/material_emission.gdshader",
    "godot/shaders/glow_composite.gdshader", "third_party/godot-runtime.lock.json",
    "third_party/native-toolchain.lock.json",
)

def require(value, message):
    if not value:
        raise ValueError(message)

def digest(raw):
    return hashlib.sha256(raw).hexdigest()

def sha(path):
    value = hashlib.sha256()
    with Path(path).open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            value.update(block)
    return value.hexdigest()

def read(path):
    def pairs(items):
        value = {}
        for key, item in items:
            require(key not in value, "Duplicate JSON key")
            value[key] = item
        return value
    return json.loads(Path(path).read_text(encoding="utf-8-sig"),
        object_pairs_hook=pairs, parse_constant=lambda _: (_ for _ in ()).throw(ValueError("Nonfinite JSON")))

def save(path, value):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(path.suffix + ".tmp")
    temporary.write_text(json.dumps(value, sort_keys=True, indent=2, allow_nan=False) + "\n", encoding="utf-8")
    temporary.replace(path)

def git(root, *args, timeout=60):
    return subprocess.check_output(["git", "-C", str(root), *args], timeout=timeout).decode().strip()

def observer_identity(expected):
    deadline = time.monotonic() + 60
    def query(*args):
        remaining = deadline - time.monotonic()
        require(remaining > 0, "Observer identity deadline")
        answer = git(ROOT, *args, timeout=remaining)
        require(time.monotonic() <= deadline, "Observer identity completed late")
        return answer
    require(re.fullmatch(r"[0-9a-f]{40}", expected) and query("rev-parse", "HEAD") == expected,
            "Observer checkout differs from actual workflow source")
    query("diff", "--exit-code", "HEAD", "--", SELF, TEST, INTENT, WORKFLOW)
    return {"source": expected, "tree": query("rev-parse", "HEAD^{tree}"),
            "support": {path: sha(ROOT / path) for path in (SELF, TEST, INTENT, WORKFLOW)}}

def intent(armed=True):
    value = read(ROOT / INTENT)
    require(value.get("schema") == "cybersand.emission-mature-intent.v1"
            and value.get("source") == SOURCE and value.get("tree") == TREE
            and value.get("app_branch") == APP_BRANCH and type(value.get("armed")) is bool,
            "Explicit fixed application intent differs")
    require(value.get("production_default") == "off" and value.get("regional_cache") == "off",
            "Original production settings must remain unchanged")
    if armed:
        require(value["armed"] is True and value.get("platforms") in (["windows"], ["linux"], ["windows", "linux"]),
                "Comparison is not armed for an explicit platform population")
    return value

def pages(client, endpoint, field):
    rows, total = [], None
    for page in range(1, 21):
        value = client.json(endpoint + f"?per_page=100&page={page}")
        require(type(value.get("total_count")) is int and isinstance(value.get(field), list), "Provider page shape")
        if total is None:
            total = value["total_count"]
        require(total == value["total_count"], "Provider inventory changed during pagination")
        rows.extend(value[field])
        if len(rows) == total:
            break
        require(len(value[field]) == 100, "Incomplete provider page")
    require(len(rows) == total and len({row["id"] for row in rows}) == len(rows), "Incomplete provider inventory")
    return rows

def load_original(root):
    root = Path(root).resolve(strict=True)
    sys.path[:0] = [str(root / "tools/admission_003/completion_002/qualification"), str(root / "tools/ci")]
    spec = importlib.util.spec_from_file_location("emission_original_candidate", root / ORIGINAL)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    require(module.ROOT.resolve() == root and Path(module.__file__).resolve() == root / ORIGINAL,
            "Original runner import escaped the exact application checkout")
    return module


def validate_run(run, spec, workflow, event):
    require(type(spec.get("run_id")) is int and spec["run_id"] > 0
            and type(spec.get("attempt")) is int and spec["attempt"] > 0,
            "Actual positive provider run/attempt must be pinned")
    require(run.get("id") == spec["run_id"] and run.get("run_attempt") == spec["attempt"]
            and run.get("head_sha") == SOURCE and run.get("head_branch") == APP_BRANCH
            and run.get("event") == event and run.get("path", "").split("@", 1)[0] == workflow,
            "Actual source/workflow/provider route differs")

def validate_job(job, spec, name):
    require(type(spec.get("job_id")) is int and spec["job_id"] > 0 and job.get("id") == spec["job_id"]
            and job.get("run_id") == spec["run_id"] and job.get("run_attempt") == spec["attempt"]
            and job.get("head_sha") == SOURCE and job.get("name") == name
            and job.get("status") == "completed" and job.get("conclusion") == "success",
            "Genuine source-specific producer did not succeed")

def validate_artifact(artifact, pin, run_id, name, expected_source=SOURCE):
    require(set(pin) == {"id", "bytes", "sha256"}
            and type(pin["id"]) is int and pin["id"] > 0 and type(pin["bytes"]) is int and pin["bytes"] > 0
            and re.fullmatch(r"[0-9a-f]{64}", pin["sha256"]), "Archive pin is incomplete")
    require(artifact.get("id") == pin["id"] and artifact.get("name") == name
            and artifact.get("size_in_bytes") == pin["bytes"] and artifact.get("expired") is False
            and artifact.get("digest") == "sha256:" + pin["sha256"]
            and artifact.get("workflow_run", {}).get("id") == run_id
            and artifact["workflow_run"].get("head_sha") == expected_source,
            "Pinned original archive identity changed")


def validate_linux_producer(run, job, spec, commit, comparison):
    require(type(spec.get("run_id")) is int and spec["run_id"] > 0
            and type(spec.get("attempt")) is int and spec["attempt"] > 0
            and type(spec.get("job_id")) is int and spec["job_id"] > 0,
            "Actual positive Linux observer provider IDs must be pinned")
    require(run.get("id") == spec["run_id"] and run.get("run_attempt") == spec["attempt"]
            and run.get("head_sha") == LINUX_PRODUCER_SOURCE
            and run.get("head_branch") == LINUX_PRODUCER_BRANCH and run.get("event") == "push"
            and run.get("path", "").split("@", 1)[0] == LINUX_PRODUCER_WORKFLOW
            and run.get("status") == "completed" and run.get("conclusion") == "success",
            "Actual Linux observer workflow did not succeed")
    require(job.get("id") == spec["job_id"] and job.get("run_id") == spec["run_id"]
            and job.get("run_attempt") == spec["attempt"] and job.get("head_sha") == LINUX_PRODUCER_SOURCE
            and job.get("name") == LINUX_PRODUCER_JOB and job.get("status") == "completed"
            and job.get("conclusion") == "success", "Actual Linux observer producer differs")
    require(commit.get("sha") == LINUX_PRODUCER_SOURCE and commit.get("tree", {}).get("sha") == LINUX_PRODUCER_TREE
            and [row.get("sha") for row in commit.get("parents", [])] == [SOURCE],
            "Linux observer is not the reviewed direct application child")
    files = comparison.get("files", [])
    require(comparison.get("status") == "ahead" and comparison.get("total_commits") == 1
            and comparison.get("base_commit", {}).get("sha") == SOURCE
            and comparison.get("merge_base_commit", {}).get("sha") == SOURCE
            and len(files) == 3
            and {row.get("filename"): row.get("sha") for row in files}
                == {path: row[0] for path, row in LINUX_PRODUCER_FILES.items()}
            and all(row.get("status") == "added" for row in files),
            "Linux observer differs from the exact reviewed three-file frontier")


def validate_linux_identity(directory, producer, source_hashes, recomputed_capacity):
    record = read(directory / "producer-identity.json")
    before = read(directory / "producer-before.json")
    capacity = read(directory / "observer-capacity.json")
    capture = read(directory / "input-before.json")
    custody = read(directory / "native-input-custody.json")
    manifest = read(directory / "native-candidate.json")
    expected_provider = {
        "GITHUB_SHA": LINUX_PRODUCER_SOURCE, "GITHUB_REF": "refs/heads/" + LINUX_PRODUCER_BRANCH,
        "GITHUB_EVENT_NAME": "push", "GITHUB_REPOSITORY": "techrote/cybersand",
        "GITHUB_RUN_ID": str(producer["run_id"]), "GITHUB_RUN_ATTEMPT": str(producer["attempt"]),
        "GITHUB_JOB": "linux-build",
    }
    expected_base = {
        "schema": "cybersand.fixed-linux-native-producer.v1",
        "observer": {"source": LINUX_PRODUCER_SOURCE, "tree": LINUX_PRODUCER_TREE},
        "compiled": {"source": SOURCE, "tree": TREE}, "provider": expected_provider,
        "observer_files": {path: row[1] for path, row in LINUX_PRODUCER_FILES.items()},
        "original_source_files": source_hashes, "github_environment_overridden": False,
        "accepted_runtime_publication": False,
    }
    extra = {"status", "runtime", "capacity_observer_sha256", "selected_scons_jobs",
             "complete_native_input_count", "compiled_source_input_count", "native_manifest_sha256",
             "native_input_custody_sha256", "original_generic_manifest_sha256", "scope"}
    require(before == expected_base and {k:v for k,v in record.items() if k not in extra} == before
            and set(record) == set(before) | extra and record.get("status") == "passed",
            "True observer/fixed compiled source or before/after custody differs")
    cs = capacity.get("source", {})
    require(capacity.get("schema") == "cybersand-native-build-capacity-v1"
            and capacity.get("target") == "linux" and capacity.get("maximum_admitted_jobs") == 4
            and cs.get("commit") == LINUX_PRODUCER_SOURCE and cs.get("tree") == LINUX_PRODUCER_TREE
            and cs.get("tracked_delta_sha256") is None and cs.get("run_id") == str(producer["run_id"])
            and cs.get("run_attempt") == str(producer["attempt"]) and cs.get("job") == "linux-build"
            and (capacity.get("selected_scons_jobs"), capacity.get("reason")) == recomputed_capacity
            and record["selected_scons_jobs"] == capacity["selected_scons_jobs"],
            "Actual observer host-capacity proof differs")
    fields = {"platform", "native_manifest_sha256", "native_sha256", "accepted_runtime_publication"}
    require(capture.get("source_commit") == SOURCE and capture.get("source_tree") == TREE
            and {k:v for k,v in custody.items() if k not in fields} == capture
            and custody.get("platform") == "linux" and custody.get("accepted_runtime_publication") is False
            and manifest.get("source_commit") == SOURCE and manifest.get("source_tree") == TREE
            and manifest.get("accepted_runtime_publication") is False
            and custody.get("native_sha256") == manifest.get("sha256")
            and custody.get("native_manifest_sha256") == sha(directory / "native-candidate.json")
            and record["complete_native_input_count"] == len(capture["inputs"]) > 0
            and record["compiled_source_input_count"] == len(manifest["source_inputs"]) > 0,
            "Original fixed-source native manifests disagree")
    files = {Path(path).name: {"bytes": (directory / Path(path).name).stat().st_size,
                              "sha256": sha(directory / Path(path).name)}
             for path in (NATIVE["linux"], RAPIER["linux"])}
    require(record["runtime"] == files and files[Path(NATIVE["linux"]).name]["sha256"] == manifest["sha256"]
            and files[Path(NATIVE["linux"]).name]["bytes"] == manifest["size"]
            and files[Path(RAPIER["linux"]).name]["sha256"]
                == "e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e"
            and record["capacity_observer_sha256"] == sha(directory / "observer-capacity.json")
            and record["native_manifest_sha256"] == sha(directory / "native-candidate.json")
            and record["native_input_custody_sha256"] == sha(directory / "native-input-custody.json")
            and record["original_generic_manifest_sha256"] == sha(directory / "runtime.sha256"),
            "Actual Linux payload differs from sealed original producer bytes")
    return record


def verify_linux_custody(root, directory, producer, output):
    """Replay original complete custody, including its original native-runtime verifier."""
    output.mkdir(parents=True, exist_ok=False)
    metadata_deadline = time.monotonic() + 180
    def query(*args):
        remaining = metadata_deadline - time.monotonic()
        require(remaining > 0, "Linux custody source metadata allowance expired")
        value = git(root, *args, timeout=remaining)
        require(time.monotonic() <= metadata_deadline, "Linux custody metadata completed late")
        return value
    require(query("rev-parse", "HEAD") == SOURCE and query("rev-parse", "HEAD^{tree}") == TREE,
            "Linux custody checkout differs")
    query("diff", "--exit-code", "HEAD", "--", ".", ":!" + NATIVE["linux"], ":!" + RAPIER["linux"])
    names = (SCOPED_WORKFLOW, "tools/ci/native_build_capacity.py", "tools/ci/execution_telemetry.py",
             "tools/ci/execution_policy.py", "godot/tests/support/ci_execution_policy.json")
    hashes = {name: sha(root / name) for name in names}
    path = root / "tools/ci/native_build_capacity.py"
    spec = importlib.util.spec_from_file_location("emission_original_linux_capacity", path)
    capacity_module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(capacity_module)
    require(capacity_module.ROOT.resolve() == root.resolve(), "Capacity module escaped the fixed source")
    cap = read(directory / "observer-capacity.json")
    record = validate_linux_identity(directory, producer, hashes, capacity_module.select_jobs(cap["host"], 4))
    require(time.monotonic() <= metadata_deadline, "Linux custody metadata completed late")
    receipts = {}
    for name, arguments in (
        ("original-complete-inputs", ["tools/cumulative_runtime_preflight/custody.py", "verify",
             "--record", str(directory / "native-input-custody.json"),
             "--manifest", str(directory / "native-candidate.json"), "--platform", "linux"]),
    ):
        destination = output / name
        command = [sys.executable, str(root / "tools/ci/run_timed_command.py"),
                   "--policy-key", "operation_seconds", "--label", name, "--output-dir", str(destination),
                   "--", sys.executable, str(root / arguments[0]), *arguments[1:]]
        # The unchanged Linux owner bounds and retires the CLI and its descendants.
        # The funded provider preparation step is the outer owner bound.
        result = subprocess.run(command, cwd=root, capture_output=True, text=True)
        save(output / (name + ".wrapper.json"), {"returncode": result.returncode,
             "stdout": result.stdout, "stderr": result.stderr})
        receipt = read(destination / "receipt.json")
        require(result.returncode == 0 and receipt.get("status") == "passed"
                and receipt.get("natural_completion") is True and receipt.get("complete") is True
                and receipt.get("timed_out") is False and receipt.get("returncode") == 0
                and receipt.get("timeout_seconds") == 300
                and type(receipt.get("elapsed_seconds")) in (int, float)
                and math.isfinite(receipt["elapsed_seconds"]) and 0 <= receipt["elapsed_seconds"] <= 300
                and not receipt.get("surviving_descendants") and not receipt.get("terminated_descendants")
                and receipt.get("source", {}).get("commit") == SOURCE
                and receipt["source"].get("tree") == TREE
                and receipt.get("log_sha256") == sha(destination / "command.log"),
                "Original Linux native custody CLI failed or returned late: " + name)
        receipts[name] = {"receipt_sha256": sha(destination / "receipt.json"),
                          "log_sha256": sha(destination / "command.log"), "seconds": receipt["elapsed_seconds"]}
    return {"status": "passed", "true_observer_source": LINUX_PRODUCER_SOURCE,
            "true_observer_tree": LINUX_PRODUCER_TREE, "compiled_source": SOURCE, "compiled_tree": TREE,
            "producer_identity_sha256": sha(directory / "producer-identity.json"),
            "original_readers": receipts, "original_native_runtime_verified_inside_custody": True,
            "complete_native_inputs": record["complete_native_input_count"],
            "compiled_native_inputs": record["compiled_source_input_count"],
            "runtime_publication_claimed": False}

def acquire(args):
    sys.path.insert(0, str(ROOT / "tools/ci"))
    from performance_history import GitHub
    from download_godot_custody import download_artifacts
    requested = intent()
    require(args.platform in requested["platforms"], "Unarmed platform")
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.emission-mature-acquisition.v1", "status": "running",
        "observer": observer_identity(args.expected_source), "platform": args.platform,
        "source": SOURCE, "tree": TREE, "qualification_claimed": False}
    class RetainedGitHub(GitHub):
        def request(self, path, **kwargs):
            value = super().request(path, **kwargs)
            match = re.fullmatch(r"/repos/techrote/cybersand/actions/artifacts/([0-9]+)/zip", path)
            if match:
                (out / (match.group(1) + "-original.zip")).write_bytes(value)
            return value
    try:
        require(os.environ.get("GITHUB_REPOSITORY") == "techrote/cybersand", "Wrong repository")
        client = RetainedGitHub(os.environ["GITHUB_TOKEN"], timeout=780)
        prefix = "/repos/techrote/cybersand"
        correctness = requested["correctness"]
        run = client.json(prefix + f"/actions/runs/{correctness['run_id']}/attempts/{correctness['attempt']}")
        validate_run(run, correctness, CORRECTNESS_WORKFLOW, "push")
        require(run.get("status") == "completed" and run.get("conclusion") == "success",
                "All combined-source correctness prerequisites must genuinely finish first")
        jobs = pages(client, prefix + f"/actions/runs/{correctness['run_id']}/attempts/{correctness['attempt']}/jobs", "jobs")
        names = {"Exact reader adversaries and original provider policy",
            "Original experimental full-history 106-row transport control (visual)",
            "Original Windows 44-row emission population", "windows x86_64",
            "Actual opt-in emission target and Main correctness", "Exact isolated emission correctness aggregate"}
        require(len(jobs) == len(names) and {row["name"] for row in jobs} == names
                and all(row.get("status") == "completed" and row.get("conclusion") == "success"
                        and row.get("head_sha") == SOURCE and row.get("run_id") == correctness["run_id"]
                        and row.get("run_attempt") == correctness["attempt"] for row in jobs),
                "Combined original/correctness job population is incomplete or failed")
        report["correctness_run"], report["correctness_jobs"] = run, jobs
        controls_job = next(row for row in jobs if row["name"] == "Actual opt-in emission target and Main correctness")
        require(controls_job["id"] == correctness["job_id"], "Actual correctness producer changed")
        control_log = client.request(prefix + f"/actions/jobs/{controls_job['id']}/logs", limit=16 * 1024 * 1024)
        (out / "correctness-producer.log").write_bytes(control_log)
        artifacts = pages(client, prefix + f"/actions/runs/{correctness['run_id']}/artifacts", "artifacts")
        control_name = f"emission-target-controls-{SOURCE}-{correctness['run_id']}-{correctness['attempt']}"
        matches = [row for row in artifacts if row["id"] == correctness["artifact"]["id"]]
        require(len(matches) == 1, "Unique actual correctness archive missing")
        control_artifact = matches[0]
        validate_artifact(control_artifact, correctness["artifact"], correctness["run_id"], control_name)
        require(all(value in control_log.decode("utf-8-sig") for value in
                    (control_name, str(control_artifact["id"]), control_artifact["digest"][7:])),
                "Correctness upload log does not join original archive")
        report["correctness_artifact"] = control_artifact
        report["correctness_download"] = download_artifacts(client, "techrote/cybersand", [{
            "artifact_id": control_artifact["id"], "name": control_name, "api_head_sha": SOURCE,
            "artifact_digest": control_artifact["digest"]}], out / "correctness",
            run_id=str(correctness["run_id"]))[0]
        producer = requested["producers"][args.platform]
        run = client.json(prefix + f"/actions/runs/{producer['run_id']}/attempts/{producer['attempt']}")
        job = client.json(prefix + f"/actions/jobs/{producer['job_id']}")
        producer_head = SOURCE
        if args.platform == "windows":
            validate_run(run, producer, CORRECTNESS_WORKFLOW, "push")
            validate_job(job, producer, "windows x86_64")
            require((producer["run_id"], producer["attempt"]) == (correctness["run_id"], correctness["attempt"]),
                    "Windows runtime must be the actual combined correctness producer")
        else:
            commit = client.json(prefix + "/git/commits/" + LINUX_PRODUCER_SOURCE)
            comparison = client.json(prefix + "/compare/" + SOURCE + "..." + LINUX_PRODUCER_SOURCE)
            validate_linux_producer(run, job, producer, commit, comparison)
            producer_head = LINUX_PRODUCER_SOURCE
            report["linux_producer_source"] = {"commit": commit, "comparison": comparison,
                "actual_observer_source": LINUX_PRODUCER_SOURCE, "compiled_source": SOURCE, "compiled_tree": TREE}
        log = client.request(prefix + f"/actions/jobs/{job['id']}/logs", limit=16 * 1024 * 1024)
        (out / "native-producer.log").write_bytes(log)
        artifacts = pages(client, prefix + f"/actions/runs/{producer['run_id']}/artifacts", "artifacts")
        report["producer"] = {"run": run, "job": job, "log_sha256": digest(log), "artifacts": {}}
        labels = ("native-candidate-windows", "windows-lfs-runtime") if args.platform == "windows" else ("linux-runtime",)
        for label in labels:
            name = f"{label}-{producer['run_id']}-{producer['attempt']}"
            pin = producer["artifacts"][label]
            selected = [row for row in artifacts if row["id"] == pin["id"]]
            require(len(selected) == 1, "Unique authentic runtime artifact missing")
            artifact = selected[0]
            validate_artifact(artifact, pin, producer["run_id"], name, producer_head)
            require(all(value in log.decode("utf-8-sig") for value in (name, str(pin["id"]), pin["sha256"])),
                    "Actual source-build upload does not join runtime archive")
            result = download_artifacts(client, "techrote/cybersand", [{
                "artifact_id": pin["id"], "name": name, "api_head_sha": producer_head,
                "artifact_digest": artifact["digest"]}], out / label, run_id=str(producer["run_id"]))[0]
            report["producer"]["artifacts"][label] = {"metadata": artifact, "download": result}
            save(out / "acquisition.json", report)
        require(observer_identity(args.expected_source) == report["observer"], "Observer changed during acquisition")
        report["status"] = "passed"
    except Exception as error:
        report.update(status="failed", error=type(error).__name__ + ": " + str(error))
    save(out / "acquisition.json", report)
    require(report["status"] == "passed", report.get("error", "Acquisition failed"))


def app_guard(root, expected_controls=None):
    root = Path(root).resolve(strict=True)
    deadline = time.monotonic() + 120
    def query(*args):
        remaining = deadline - time.monotonic()
        require(remaining > 0, "Additional source guard deadline")
        value = git(root, *args, timeout=remaining)
        require(time.monotonic() <= deadline, "Additional source guard completed late")
        return value
    require(query("rev-parse", "HEAD") == SOURCE and query("rev-parse", "HEAD^{tree}") == TREE,
            "Application source/tree differs")
    query("diff", "--exit-code", "HEAD", "--", *CONTROL_FILES)
    controls = {path: sha(root / path) for path in CONTROL_FILES}
    require(controls[ORIGINAL] == ORIGINAL_SHA256
            and sha(root / CORRECTNESS_WORKFLOW) == CORRECTNESS_WORKFLOW_SHA256,
            "Original runner or combined correctness workflow changed")
    if expected_controls is not None:
        require(controls == expected_controls, "Application controls changed during comparison")
    return controls

def replay_correctness(root, acquired, output):
    matches = list((acquired / "correctness").rglob("supervisor.json"))
    require(len(matches) == 1 and matches[0].parent.name == "emission-target-controls",
            "Unique original source-bound correctness receipt missing")
    receipt = read(matches[0])
    require(receipt.get("schema") == "cybersand.emission-target.correctness-supervisor.v1"
            and receipt.get("status") == "passed" and receipt.get("errors") == []
            and receipt.get("opt_in") is True and receipt.get("default_changed") is False
            and receipt.get("source", {}).get("commit") == SOURCE
            and receipt["source"].get("tree") == TREE, "Combined opt-in correctness did not pass")
    path = root / CORRECTNESS
    spec = importlib.util.spec_from_file_location("emission_correctness_reader", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    require(module.ROOT.resolve() == root, "Correctness reader belongs to another checkout")
    inputs = receipt["source"]["observer_inputs"]
    require(set(inputs) == set(module.INPUTS) and all(sha(root / name) == value for name, value in inputs.items()),
            "Actual archived correctness inputs differ from application")
    expected = ["import", "parse-emission-target", "parse-emission-main", "parse-emission-step",
                "emission-target", "emission-main", "emission-step", "test_cumulative_mechanical_workbench"]
    clocks = [1200, 300, 300, 300, 1200, 1200, 1200, 600]
    cases = receipt.get("cases", [])
    require(len(cases) == 8 and [row.get("case", {}).get("name") for row in cases] == expected,
            "Combined correctness population changed")
    native = receipt["runtime"]["cybersand_runtime"]["sha256"]
    require(re.fullmatch(r"[0-9a-f]{64}", native), "Actual correctness native identity absent")
    replayed, profiles = {}, []
    for ordinal, (row, name, clock) in enumerate(zip(cases, expected, clocks)):
        process = row.get("process", {})
        require(row.get("failed") is False and process.get("status") == "passed"
                and process.get("natural_completion") is True and process.get("returncode") == 0
                and process.get("timeout_seconds") == float(clock)
                and type(process.get("seconds")) in (int, float) and math.isfinite(process["seconds"])
                and 0 <= process["seconds"] <= clock, "Correctness process/clock did not pass: " + name)
        directory = matches[0].parent / f"{ordinal:02d}-{name}"
        log_name = process["log"]
        require(isinstance(log_name, str) and Path(log_name).name == log_name, "Unsafe original log member")
        log = directory / log_name
        require(sha(log) == row["log_sha256"], "Original raw correctness log changed")
        require(set(row["profile_roots"]) == PROFILE_KEYS, "Original correctness profile population differs")
        profiles.extend(str(PureWindowsPath(value)).casefold() for value in row["profile_roots"].values())
        if name == "emission-target":
            replayed[name] = module.read_component(log, directory / "raw", inputs)
        elif name == "emission-main":
            replayed[name] = module.read_main(log, directory / "raw", inputs, SOURCE, native)
        elif name == "emission-step":
            replayed[name] = module.read_step(log, directory / "raw", inputs, SOURCE, native)
        elif name == "test_cumulative_mechanical_workbench":
            replayed[name] = module.original_main(log, read(directory / "installed-world.json"), SOURCE, native)
    require(len(profiles) == len(set(profiles)) == 56, "Fresh correctness roots were reused")
    result = {"status": "passed", "source": SOURCE, "tree": TREE, "receipt_sha256": sha(matches[0]),
              "actual_windows_native_sha256": native, "reader_sha256": sha(path), "replayed": replayed,
              "scope": "Exact existing correctness readers, original actual ANGLE pixels and held native claims; no new engine run or warming"}
    save(output, result)
    return {"status": "passed", "sha256": sha(output), "source": SOURCE, "tree": TREE}

def compatibility(root, output):
    code = ("import json,sys;from pathlib import Path;"
            "sys.path.insert(0,str(Path(sys.argv[1])/'tools/material_catalogue'));"
            "import compatibility;"
            "value=compatibility.check(root=Path(sys.argv[1]),baseline_repository=Path(sys.argv[1]));"
            "Path(sys.argv[2]).write_text(json.dumps(value,indent=2)+'\\n')")
    began = time.monotonic()
    completed = subprocess.run([sys.executable, "-c", code, str(root), str(output)], cwd=root,
                               capture_output=True, text=True, timeout=300)
    save(output.with_suffix(".process.json"), {"returncode": completed.returncode, "seconds": time.monotonic() - began,
                                              "stdout": completed.stdout, "stderr": completed.stderr})
    require(completed.returncode == 0, "Original full compatibility dependency check failed: " + completed.stderr[-2000:])
    return {"sha256": sha(output), "seconds": time.monotonic() - began, "status": "passed"}

def prepare(args):
    out, acquired, root = args.output.resolve(), args.acquired.resolve(), args.app.resolve()
    out.mkdir(parents=True, exist_ok=False)
    requested = intent()
    report = {"schema": "cybersand.emission-mature-preparation.v1", "status": "running",
              "observer": observer_identity(args.expected_source), "platform": args.platform,
              "source": SOURCE, "tree": TREE}
    try:
        acquisition = read(acquired / "acquisition.json")
        require(acquisition.get("status") == "passed" and acquisition.get("platform") == args.platform
                and acquisition.get("observer") == report["observer"]
                and acquisition.get("source") == SOURCE and acquisition.get("tree") == TREE,
                "Acquisition belongs to another observer/platform/application")
        require(not root.exists(), "Application worktree must be isolated and new")
        subprocess.run(["git", "-C", str(ROOT), "worktree", "add", "--detach", str(root), SOURCE],
                       check=True, timeout=120)
        controls = app_guard(root)
        report["controls"] = controls
        report["acquisition_sha256"] = sha(acquired / "acquisition.json")
        producer = requested["producers"][args.platform]
        directory = acquired / ("native-candidate-windows" if args.platform == "windows" else "linux-runtime")
        shutil.copy2(directory / Path(NATIVE[args.platform]).name, root / NATIVE[args.platform])
        if args.platform == "windows":
            command = [sys.executable, str(root / "tools/ci/lfs_runtime_artifact.py"), "install", "--root", str(root),
                "--expected-source", SOURCE, "--run-id", str(producer["run_id"]), "--attempt", str(producer["attempt"]),
                "--artifact", str(acquired / "windows-lfs-runtime"), "--allowance-seconds", "300",
                "--include", RAPIER["windows"], "--output", str(out / "rapier-install.json")]
            subprocess.run(command, cwd=root, check=True, timeout=310)
        else:
            shutil.copy2(directory / Path(RAPIER["linux"]).name, root / RAPIER["linux"])
        original = load_original(root)
        with original.windows.metadata_budget():
            source = original.source_identity(SOURCE)
            require(source["tree"] == TREE, "Actual original source guard differs")
            if args.platform == "windows":
                runtime = original.windows.verify_retained_runtime(root, native_candidate=directory)
                native = runtime["cybersand_runtime"]["sha256"]
            else:
                runtime = original.runner.verify_source_built_runtime(directory, SOURCE,
                    root / NATIVE["linux"], root / RAPIER["linux"])
                native = runtime["native_sha256"]
        require((directory / "source-sha.txt").read_text().strip() == SOURCE, "Original runtime source marker differs")
        if args.platform == "linux":
            report["auxiliary_linux_custody"] = verify_linux_custody(
                root, directory, producer, out / "original-linux-custody")
        report.update(original_source=source, runtime=runtime, native_sha256=native,
            rapier_sha256=sha(root / RAPIER[args.platform]), runtime_manifest_sha256=sha(directory / "runtime.sha256"),
            toolchain_sha256=sha(directory / "toolchain.txt"),
            generic_linux_compiled_manifest_present=True if args.platform == "linux" else None)
        report["correctness"] = replay_correctness(root, acquired, out / "correctness-replay.json")
        report["compatibility"] = compatibility(root, out / "compatibility.json")
        if args.platform == "linux":
            lock = read(root / "third_party/godot-runtime.lock.json")
            require(args.godot_archive.stat().st_size == lock["editor"]["size"]
                    and sha(args.godot_archive) == lock["editor"]["sha256"], "Official Linux archive differs")
            binary = out / "Godot_v4.7-stable_linux.x86_64"
            with zipfile.ZipFile(args.godot_archive) as bundle:
                member = bundle.getinfo(binary.name)
                require(member.file_size > 0 and len([row for row in bundle.infolist() if row.filename == binary.name]) == 1,
                        "Official engine member is ambiguous")
                with bundle.open(member) as stream, binary.open("xb") as target:
                    shutil.copyfileobj(stream, target)
            binary.chmod(0o755)
            report["godot"] = str(binary)
        report["app"] = str(root)
        report["godot_archive"] = str(args.godot_archive.resolve())
        report["godot_archive_sha256"] = sha(args.godot_archive)
        require(app_guard(root, controls) == controls and observer_identity(args.expected_source) == report["observer"],
                "Source changed during preparation")
        report["status"] = "passed"
    except Exception as error:
        report.update(status="failed", error=type(error).__name__ + ": " + str(error))
    save(out / "prepared.json", report)
    require(report["status"] == "passed", report.get("error", "Preparation failed"))


def inject_environment(environment, state):
    require(state in {"default", "on", "off"} and isinstance(environment, dict), "Unknown explicit cache arm")
    require(ENV_KEY not in environment and TRACE_KEY not in environment, "Original fresh environment was not clean")
    result = dict(environment)
    if state != "default":
        result[ENV_KEY] = "1" if state == "on" else "0"
    result[TRACE_KEY] = "1"
    expected = {TRACE_KEY} | ({ENV_KEY} if state != "default" else set())
    require(set(result) - set(environment) == expected
            and all(result[key] == value for key, value in environment.items()),
            "Only the explicit cache request and identical bounded trace may change")
    return result

def original_arguments(args, root, directory, prepared):
    values = ["--platform", args.platform, "--group", "mature", "--material-domain", "default",
              "--static-region-cache", "off", "--expected-source", SOURCE,
              "--godot-archive", prepared["godot_archive"], "--output", str(directory)]
    if args.platform == "windows":
        values += ["--native-candidate", str(args.acquired.resolve() / "native-candidate-windows")]
    else:
        values += ["--runtime-artifact", str(args.acquired.resolve() / "linux-runtime"), "--godot", prepared["godot"]]
    return values

def child(args):
    requested = intent()
    require(args.platform in requested["platforms"] and args.state in ORDERS[args.platform], "Unarmed original arm")
    root = args.app.resolve(strict=True)
    prepared = read(args.prepared.resolve())
    require(prepared.get("status") == "passed" and prepared.get("source") == SOURCE
            and prepared.get("tree") == TREE and prepared.get("platform") == args.platform
            and prepared.get("observer") == observer_identity(args.expected_source), "Child preparation identity differs")
    app_guard(root, prepared["controls"])
    original = load_original(root)
    fresh = original.fresh_environment
    receipt = {"schema": "cybersand.emission-mature-environment.v1", "source": SOURCE, "tree": TREE,
        "state": args.state, "bounded_trace": True, "original_runner_sha256": sha(root / ORIGINAL),
        "changes": {TRACE_KEY: "1", **({ENV_KEY: "1" if args.state == "on" else "0"} if args.state != "default" else {})},
        "fresh_calls": [], "original_runner_returncode": None, "error": None}
    def with_request(*arguments, **keywords):
        environment = fresh(*arguments, **keywords)
        selected = inject_environment(environment, args.state)
        require(set(PROFILE_KEYS) <= set(selected), "Original seven-variable fresh profile missing")
        receipt["fresh_calls"].append({"ordinal": len(receipt["fresh_calls"]),
            "profile_roots": {key: selected[key] for key in sorted(PROFILE_KEYS)},
            "explicit_emission_value": selected.get(ENV_KEY),
            "explicit_trace_value": selected[TRACE_KEY]})
        save(args.injection, receipt)
        return selected
    save(args.injection, receipt)
    original.fresh_environment = with_request
    try:
        code = original.main(original_arguments(args, root, args.output.resolve(), prepared))
        receipt["original_runner_returncode"] = code
        return code
    except Exception as error:
        receipt["error"] = type(error).__name__ + ": " + str(error)
        raise
    finally:
        original.fresh_environment = fresh
        save(args.injection, receipt)

def log_rows(raw, prefix):
    result = []
    for line in raw.splitlines():
        if line.startswith(prefix):
            value = json.loads(line[len(prefix):],
                parse_constant=lambda _: (_ for _ in ()).throw(ValueError("Nonfinite observation")))
            require(isinstance(value, dict), "Observation must be an object")
            result.append(value)
    return result

def validate_emission_status(value):
    require(isinstance(value, dict) and value.get("default_enabled") is False,
            "Default policy differs in actual target observation")
    require(all(type(value.get(key)) is bool for key in
                ("active", "pending_draw", "program_valid", "retired")), "Emission lifecycle flags are missing")
    require(all(type(value.get(key)) is int and value[key] >= 0 for key in
                ("fills", "guarded_reuses", "invalidations")), "Emission counters are missing or invalid")
    require(isinstance(value.get("reason"), str) and value["reason"], "Emission refusal/reuse reason is missing")

def emission_trace(raw, state, target, pid, natural):
    observations = log_rows(raw, "PALETTE_STATIC_REGION_TRACE ")
    summaries = log_rows(raw, "PALETTE_STATIC_REGION_TRACE_SUMMARY ")
    require(type(pid) is int and pid > 0 and observations, "Actual process and bounded observations are required")
    groups, active, reasons = {}, [], {}
    for row in observations:
        require(row.get("schema") == "cybersand.palette-static-region.trace.v1"
                and row.get("diagnostic") is True and row.get("source") == SOURCE
                and row.get("process_id") == pid and type(row.get("owner_id")) is int and row["owner_id"] > 0,
                "Actual trace source/process/owner differs")
        require(row.get("requested") is False and row.get("emission_requested") is (state == "on"),
                "Regional default or explicit emission request changed")
        require(row.get("max_rows") == 128 and row.get("interval_usec") == 10000000,
                "Original bounded trace capacity or cadence changed")
        require(all(type(row.get(key)) is int and row[key] >= 0 for key in
            ("row", "time_usec", "rendered_frame", "process_frame", "dropped", "observer_calls",
             "observer_elapsed_usec_before_row", "previous_emission_elapsed_usec")),
            "Actual bounded trace counters are invalid")
        group = groups.setdefault(row["owner_id"], [])
        require(row["row"] == len(group) + 1 and len(group) < 128, "Trace row ordinal/capacity differs")
        if group:
            require(row["time_usec"] - group[-1]["time_usec"] >= 10000000
                    and row["rendered_frame"] >= group[-1]["rendered_frame"], "Trace rate/frame order differs")
        value = row.get("emission_reuse")
        validate_emission_status(value)
        if state != "on" or target == "linux":
            require(value["active"] is False and value["fills"] == 0 and value["guarded_reuses"] == 0,
                    "Default/OFF or native-OpenGL fallback unexpectedly reused an emission target")
        if value["active"] is True and value["fills"] > 0 and value["guarded_reuses"] > 0:
            active.append(row)
        reasons[value["reason"]] = reasons.get(value["reason"], 0) + 1
        group.append(row)
    completed = set()
    for row in summaries:
        owner = row.get("owner_id")
        require(row.get("schema") == "cybersand.palette-static-region.trace-summary.v1"
                and row.get("diagnostic") is True and row.get("source") == SOURCE
                and row.get("process_id") == pid and owner in groups and owner not in completed
                and row.get("rows") == len(groups[owner]) and row.get("max_rows") == 128
                and row.get("emission_requested") is (state == "on"), "Retirement summary differs")
        validate_emission_status(row.get("emission_reuse"))
        require(type(row.get("dropped")) is int and row["dropped"] >= 0
                and type(row.get("observer_calls")) is int and row["observer_calls"] >= row["rows"]
                and type(row.get("observer_elapsed_usec_before_summary")) in (int, float)
                and math.isfinite(row["observer_elapsed_usec_before_summary"])
                and row["observer_elapsed_usec_before_summary"] >= 0, "Terminal trace cost/counters missing")
        if state != "on" or target == "linux":
            require(row["emission_reuse"]["active"] is False
                    and row["emission_reuse"]["fills"] == row["emission_reuse"]["guarded_reuses"] == 0,
                    "Default/OFF/fallback terminal target unexpectedly reused")
        completed.add(owner)
    if natural:
        require(completed == set(groups), "Naturally completed original lost a Main retirement summary")
        if target == "windows" and state == "on":
            require(active, "No actual returned emission reuse observed in the complete ON workload")
    return {"observations": observations, "summaries": summaries,
        "sampled_active_reuse_rows": len(active), "reason_histogram": reasons,
        "owners": len(groups), "summarized_owners": len(completed),
        "platform_scope": "actual ANGLE reuse" if target == "windows" else "unchanged conservative native-OpenGL fallback",
        "timing_scope": "Existing bounded elapsed trace includes logging/descheduling; it is not GPU/CPU/ACK attribution"}

def summarize_arm(directory, state, target, producer, controls):
    scoped = read(directory / "scoped-candidate.json")
    require(scoped.get("source", {}).get("commit") == SOURCE
            and scoped.get("source", {}).get("tree") == TREE
            and scoped.get("source_drift") is False, "Original source/runtime custody is incomplete or changed")
    require(scoped.get("group") == "mature" and scoped.get("material_domain_requested") == "default"
            and scoped.get("static_region_cache_requested") == "off"
            and scoped.get("static_region_trace_requested") is False, "Original presentation selection changed")
    cases = scoped.get("cases", [])
    require(len(cases) == 2 and [row.get("case", {}).get("name") for row in cases]
            == ["import", "test_megaflora_performance_app"], "Original import/Mature population differs")
    require(scoped.get("source") == producer["original_source"] and scoped.get("runtime") == producer["runtime"],
            "The exact original source and one installed runtime changed between arms")
    row = cases[1]
    require(row["case"].get("requires_display") is True and row["case"].get("timeout_seconds") == 1200.0
            and row["case"].get("flags") == ["--script", "res://tests/test_megaflora_performance_app.gd"],
            "Original full graphical Mature case changed")
    process = row["process"]
    require(process.get("timeout_seconds") == 1200.0, "Original outer watchdog changed")
    require(type(process.get("seconds")) in (int, float) and math.isfinite(process["seconds"]) and process["seconds"] >= 0,
            "Missing actual process elapsed time")
    log = directory / "01-test_megaflora_performance_app" / process["log"]
    raw = log.read_text(encoding="utf-8", errors="replace")
    require(sha(log) == row.get("log_sha256"), "Raw original log differs from process receipt")
    ready = row.get("installed_world", {})
    driver = "opengl3_angle" if target == "windows" else "opengl3"
    require(ready.get("source") == SOURCE and ready.get("rendering_driver") == driver
            and ready.get("root_hdr_2d") is True and isinstance(ready.get("video_adapter"), str)
            and bool(ready["video_adapter"]), "Actual application source/adapter/driver/HDR missing")
    ready_rows = [json.loads(line.split(" ", 1)[1]) for line in raw.splitlines() if line.startswith("WORKBENCH_LAUNCH_READY ")]
    require(ready_rows and ready_rows[-1] == ready, "Actual raw readiness does not match its receipt")
    prefix = "MEGAFLORA_PERFORMANCE_APP_RESULT "
    terminal = [json.loads(line[len(prefix):]) for line in raw.splitlines() if line.startswith(prefix)]
    passed = (scoped.get("status") == "passed" and row.get("failed") is False
              and process.get("status") == "passed" and process.get("returncode") == 0
              and process.get("natural_completion") is True)
    if passed:
        require(process["seconds"] <= 1200.0, "Original natural result exceeded its literal1200 watchdog")
        imported = cases[0].get("process", {})
        require(cases[0].get("failed") is False and imported.get("status") == "passed"
                and imported.get("natural_completion") is True and imported.get("returncode") == 0
                and imported.get("timeout_seconds") == 1200.0
                and type(imported.get("seconds")) in (int, float) and math.isfinite(imported["seconds"])
                and 0 <= imported["seconds"] <= 1200.0, "Original import result exceeded its literal clock or failed")
        require(len(terminal) == 1 and terminal[0].get("ok") is True and terminal[0].get("failures") == []
                and terminal[0].get("native_backend") is True
                and terminal[0].get("performance", {}).get("natural_shutdown") is True,
                "Original complete natural terminal is missing")
        identity = terminal[0].get("source_identity", {})
        require(identity.get("source_sha") == SOURCE
                and identity.get("native_sha256") == identity.get("expected_native_sha256") == producer["native_sha256"]
                and identity.get("performance_app_sha256") == controls["godot/tests/test_megaflora_performance_app.gd"]
                and identity.get("performance_fixture_sha256") == controls["godot/tests/fixtures/megaflora_performance_rest_cut.json"],
                "Original terminal source/native/fixture identities differ")
        perf = terminal[0]["performance"]
        require(isinstance(perf.get("mature_census"), dict) and bool(perf["mature_census"])
                and isinstance(perf.get("recovered_census"), dict) and bool(perf["recovered_census"])
                and type(perf.get("response_steps")) is int and perf["response_steps"] > 0,
                "Original mature/recovered populations or damage response observation missing")
        if target == "windows":
            require(row.get("original_mature_terminal", {}).get("terminal_ok") is True,
                    "Original Windows terminal validator did not pass")
    require(set(row.get("profile_roots", {})) == PROFILE_KEYS, "Original seven-variable fresh profile missing")
    result = {"status": "passed" if passed else "failed", "seconds": process["seconds"],
              "margin_seconds": 1200.0 - process["seconds"], "process": process,
              "scope_receipt_sha256": sha(directory / "scoped-candidate.json"), "log_sha256": sha(log),
              "video_adapter": ready["video_adapter"], "rendering_driver": ready["rendering_driver"],
              "root_hdr_2d": ready["root_hdr_2d"], "engine": scoped["engine"], "profile_roots": row["profile_roots"],
              "material_domain": ready.get("material_publication", {}).get("palette_material_domain"),
              "errors": scoped.get("errors", []), "reader_error": row.get("reader_error")}
    if terminal:
        value = terminal[-1]
        perf = value.get("performance", {})
        result.update(checks=value.get("checks"), source_identity=value.get("source_identity"),
                      play_windows=value.get("play_windows"), failures=value.get("failures"),
                      phase_scalars={key: item for key, item in perf.items() if isinstance(item, (int, float, bool))},
                      mature_census=perf.get("mature_census"), recovered_census=perf.get("recovered_census"))
    return result



def comparable(results, target):
    count = len(ORDERS[target])
    require(len(results) == count, "Every original occurrence is required")
    paths = []
    path_type = PureWindowsPath if target == "windows" else PurePosixPath
    for row in results:
        roots = row.get("profile_roots", {})
        require(set(roots) == PROFILE_KEYS, "Original seven-variable fresh profile missing")
        for path in roots.values():
            require(isinstance(path, str) and path_type(path).is_absolute(), "Profile path is not absolute")
            paths.append(str(path_type(path)).casefold() if target == "windows" else str(path_type(path)))
    require(len(set(paths)) == 7 * count, "Original applications reused a profile path")
    for key in ("video_adapter", "rendering_driver", "root_hdr_2d", "engine"):
        require(all(row[key] == results[0][key] for row in results), "Same-host controls differ: " + key)

def check_injection(path, scoped, state, code):
    value = read(path)
    require(value.get("source") == SOURCE and value.get("tree") == TREE
            and value.get("state") == state and value.get("bounded_trace") is True
            and value.get("original_runner_sha256") == ORIGINAL_SHA256
            and value.get("error") is None and value.get("original_runner_returncode") == code,
            "Original boundary adapter receipt differs")
    expected = {TRACE_KEY: "1"}
    if state != "default":
        expected[ENV_KEY] = "1" if state == "on" else "0"
    require(value.get("changes") == expected, "Unexpected application environment mutation")
    calls, cases = value.get("fresh_calls", []), scoped.get("cases", [])
    require(len(calls) == len(cases) and 1 <= len(calls) <= 2, "Original fresh-environment call population differs")
    for ordinal, (call, case) in enumerate(zip(calls, cases)):
        require(call.get("ordinal") == ordinal and call.get("profile_roots") == case.get("profile_roots")
                and call.get("explicit_trace_value") == "1"
                and call.get("explicit_emission_value") == expected.get(ENV_KEY), "Original profile/request receipt differs")
    return value

def run(args):
    requested = intent()
    require(args.platform in requested["platforms"], "This platform is not armed")
    out, acquired = args.output.resolve(), args.acquired.resolve()
    out.mkdir(parents=True, exist_ok=False)
    order = ORDERS[args.platform]
    report = {"schema": "cybersand.original-mature-emission-comparison.v1", "status": "running",
        "source": SOURCE, "tree": TREE, "platform": args.platform, "order": list(order),
        "observer_run_id": os.environ.get("GITHUB_RUN_ID"), "observer_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
        "host": {"platform": platform.platform(), "node": platform.node(), "processor": platform.processor(),
                 "logical_processors": os.cpu_count(), "supervisor_pid": os.getpid()},
        "original_watchdog_seconds": 1200, "arms": [], "errors": [], "full_admission": False,
        "production_default_changed": False, "physical_acceptance": False,
        "outer_owner": {"kind":"Actions hard execution step around synchronous original supervisors",
            "minutes":292 if args.platform=="windows" else 150,
            "provider_cleanup_is_case_natural_completion":False},
        "scope": "Complete unchanged original workloads; fresh profiles do not prove cold GPU caches. No automatic performance selection."}
    began = time.monotonic()
    try:
        require((sys.platform == "win32") == (args.platform == "windows"), "Actual requested platform required")
        observer = observer_identity(args.expected_source)
        prepared = read(args.prepared.resolve())
        require(prepared.get("status") == "passed" and prepared.get("observer") == observer
                and prepared.get("platform") == args.platform and prepared.get("source") == SOURCE
                and prepared.get("tree") == TREE
                and prepared.get("acquisition_sha256") == sha(acquired / "acquisition.json"),
                "Preparation/source/runtime custody changed")
        root = Path(prepared["app"]).resolve(strict=True)
        require(root == args.app.resolve(strict=True), "Prepared application checkout differs")
        require(sha(Path(prepared["godot_archive"])) == prepared["godot_archive_sha256"], "Pinned engine archive changed")
        require(prepared.get("correctness", {}).get("status") == "passed"
                and sha(args.prepared.parent / "correctness-replay.json") == prepared["correctness"]["sha256"],
                "Required actual opt-in correctness replay changed")
        report.update(observer=observer, prepared_sha256=sha(args.prepared),
            native_sha256=prepared["native_sha256"], rapier_sha256=prepared["rapier_sha256"],
            control_hashes=prepared["controls"], correctness=prepared["correctness"])
        save(out / "receipt.json", report)
        for ordinal, state in enumerate(order):
            # The child performs the additional120-second source guard immediately
            # before the unchanged original supervisor; its own original guard
            # validates every source/runtime again after return.
            require(sha(root / NATIVE[args.platform]) == prepared["native_sha256"]
                    and sha(root / RAPIER[args.platform]) == prepared["rapier_sha256"], "Installed runtime changed")
            directory = out / f"{ordinal:02d}-{state}"
            injection = out / f"{ordinal:02d}-{state}-environment.json"
            command = [sys.executable, str(ROOT / SELF), "child", "--expected-source", args.expected_source,
                "--platform", args.platform, "--state", state, "--app", str(root),
                "--acquired", str(acquired), "--prepared", str(args.prepared.resolve()),
                "--injection", str(injection), "--output", str(directory)]
            entry = {"ordinal": ordinal, "state": state, "command": command, "source": SOURCE, "tree": TREE}
            report["arms"].append(entry)
            save(out / "receipt.json", report)
            print(json.dumps({"phase": "starting-original", "ordinal": ordinal, "state": state, "source": SOURCE}), flush=True)
            log_path = out / f"{ordinal:02d}-{state}-supervisor.log"
            with log_path.open("w", encoding="utf-8") as log:
                completed = subprocess.run(command, cwd=root, stdout=log, stderr=subprocess.STDOUT)
            entry["runner_returncode"] = completed.returncode
            entry["supervisor_log_sha256"] = sha(log_path)
            require(sha(root / NATIVE[args.platform]) == prepared["native_sha256"]
                    and sha(root / RAPIER[args.platform]) == prepared["rapier_sha256"]
                    and sha(Path(prepared["godot_archive"])) == prepared["godot_archive_sha256"],
                    "Runtime/engine changed during an original arm")
            scoped = read(directory / "scoped-candidate.json")
            require(scoped.get("source_drift") is False
                    and scoped.get("source") == prepared["original_source"]
                    and scoped.get("runtime") == prepared["runtime"],
                    "Original source/runtime guard is absent or changed; later arms cannot run safely")
            entry["environment"] = check_injection(injection, scoped, state, completed.returncode)
            try:
                result = summarize_arm(directory, state, args.platform, prepared, prepared["controls"])
                entry["original_result"] = result
                if completed.returncode != 0:
                    require(result["status"] == "failed", "Nonzero original runner contradicts its receipt")
                row = scoped["cases"][1]
                raw = (directory / "01-test_megaflora_performance_app" / row["process"]["log"]).read_text(
                    encoding="utf-8", errors="replace")
                entry["emission_trace"] = emission_trace(raw, state, args.platform,
                    row.get("installed_world", {}).get("process_id"), result["status"] == "passed")
            except Exception as error:
                entry["readback_error"] = type(error).__name__ + ": " + str(error)
            save(out / "receipt.json", report)
            print(json.dumps({"phase": "original-returned", "ordinal": ordinal, "state": state,
                "runner_returncode": completed.returncode,
                "original_status": entry.get("original_result", {}).get("status", "readback-failed"),
                "seconds": entry.get("original_result", {}).get("seconds"),
                "active_reuse_rows": entry.get("emission_trace", {}).get("sampled_active_reuse_rows"),
                "readback_error": entry.get("readback_error")}), flush=True)
        app_guard(root, prepared["controls"])
        require(observer_identity(args.expected_source) == observer, "Observer source changed")
        require(len(report["arms"]) == len(order) and all(row.get("runner_returncode") == 0
                and row.get("original_result", {}).get("status") == "passed"
                and not row.get("readback_error") for row in report["arms"]),
                "One or more original workloads or actual reuse/fallback controls failed; every safe independent arm is retained")
        results = [row["original_result"] for row in report["arms"]]
        comparable(results, args.platform)
        report["observations"] = {"all_original_natural_completions": True,
            "mature_censuses_equal": all(row["mature_census"] == results[0]["mature_census"] for row in results),
            "recovered_censuses_equal": all(row["recovered_census"] == results[0]["recovered_census"] for row in results),
            "response_steps": [row["phase_scalars"]["response_steps"] for row in results],
            "material_history_byte_equality_observed": False, "same_installed_runtime_and_source": True,
            "raw_seconds": [row["seconds"] for row in results],
            "raw_margins_seconds": [row["margin_seconds"] for row in results]}
        if args.platform == "windows":
            on = (results[0]["seconds"] + results[3]["seconds"]) / 2
            off = (results[1]["seconds"] + results[2]["seconds"]) / 2
            report["comparison"] = {"on_mean_seconds": on, "off_mean_seconds": off,
                "on_over_off": on / off, "on_max_seconds": max(results[0]["seconds"], results[3]["seconds"]),
                "scope": "Raw complete original same-source same-host ON/OFF/OFF/ON. Work differences and caches remain visible; no normalization, grace or automatic promotion.",
                "causal_gain_qualified": False,
                "work_equality_observed": (report["observations"]["mature_censuses_equal"]
                    and report["observations"]["recovered_censuses_equal"]
                    and len(set(report["observations"]["response_steps"])) == 1),
                "interpretation": "Materially unequal observed work prohibits a causal gain claim. Even equal reported counters do not prove unobserved history-byte equality."}
        else:
            report["comparison"] = {"scope": "Two original native-OpenGL natural completions; explicit ON conservatively refuses reuse. No cache-gain ratio or improvement claim."}
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    report["supervisor_seconds"] = time.monotonic() - began
    save(out / "receipt.json", report)
    print(json.dumps({"status": report["status"], "observations": report.get("observations"),
                      "comparison": report.get("comparison"), "errors": report["errors"]}), flush=True)
    return int(report["status"] != "passed")


def audit(args):
    require(os.environ.get("GITHUB_REPOSITORY") == "techrote/cybersand"
            and os.environ.get("GITHUB_SHA") == args.expected_source
            and os.environ.get("GITHUB_REF") == "refs/heads/" + OBSERVER_BRANCH
            and os.environ.get("GITHUB_EVENT_NAME") in {"push", "workflow_dispatch"},
            "Actual observer workflow route differs")
    identity = observer_identity(args.expected_source)
    requested = intent(armed=False)
    if not requested["armed"]:
        require(requested.get("platforms") == [] and requested.get("correctness") == {}
                and requested.get("producers") == {}, "Unarmed draft contains execution inputs")
    else:
        intent()
        require(set(requested["producers"]) == set(requested["platforms"]),
                "Every armed platform needs its own actual producer")
        require(set(requested["correctness"]) == {"run_id", "attempt", "job_id", "artifact"},
                "Actual correctness run/job/archive pins are required")
    value = {"status": "passed", "observer": identity, "armed": requested["armed"],
        "platforms": requested["platforms"], "source": SOURCE, "tree": TREE,
        "performance_execution_performed": False}
    save(args.output, value)
    output = os.environ.get("GITHUB_OUTPUT")
    if output:
        with open(output, "a", encoding="utf-8") as stream:
            for name in ("windows", "linux"):
                stream.write(name + "=" + ("true" if requested["armed"] and name in requested["platforms"] else "false") + "\n")
    print(json.dumps(value, indent=2))

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("audit", "acquire", "prepare", "child", "run"))
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--platform", choices=("linux", "windows"))
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--acquired", type=Path)
    parser.add_argument("--app", type=Path)
    parser.add_argument("--prepared", type=Path)
    parser.add_argument("--godot-archive", type=Path)
    parser.add_argument("--state", choices=("default", "on", "off"))
    parser.add_argument("--injection", type=Path)
    args = parser.parse_args()
    require(re.fullmatch(r"[0-9a-f]{40}", args.expected_source), "Actual observer source is required")
    if args.mode == "audit":
        audit(args)
        return 0
    require(args.platform is not None, "Actual platform is required")
    if args.mode == "acquire":
        acquire(args)
    elif args.mode == "prepare":
        require(all((args.acquired, args.app, args.godot_archive)), "Actual acquired runtime, checkout and engine are required")
        prepare(args)
    elif args.mode == "child":
        require(all((args.acquired, args.app, args.prepared, args.state, args.injection)), "Complete original child bindings are required")
        return child(args)
    else:
        require(all((args.acquired, args.app, args.prepared)), "Complete authenticated preparation is required")
        return run(args)
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
