#!/usr/bin/env python3
"""Acquire and seal the inputs for the registered PUBPRES M/P/C comparison.

This tool performs no application tests and never dispatches a workflow.  Its
two-step ``prepare`` / ``seal`` path produces a separately reviewable request
that the expensive comparison runner must consume explicitly.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from datetime import datetime, timezone
from typing import Any, Callable, Mapping


ROOT = Path(__file__).resolve().parents[2]
REPOSITORY = "techrote/cybersand"
WORKFLOW_NAME = "PUBPRES mainline convergence and source-exact qualification"
WORKFLOW_PATH = ".github/workflows/pubpres-mainline.yml"
REGISTRATION_PATH = ROOT / "tools/pubpres_mainline/performance-registration.json"
BASELINE_CONTROL_COMMIT = "cc82ceaf38d666233cd24918279dbdbd5e2af4b2"
BASELINE_CONTROL_TREE = "b97f3923bf083a608f547d8e54b203e548a4df6e"
NATIVE_BUILD_CANDIDATE = "b7c79f072d8d389fb3cc0e3ae0e933e9bc5a9d34"
RUNTIME_SCHEMA = "pubpres-playability-native-build-v1"
SUMMARY_SCHEMA = "pubpres-recovery-correctness-v1"
REQUEST_SCHEMA = "pubpres-mainline-measurement-request-v1"
PREPARED_SCHEMA = "pubpres-mainline-measurement-prepared-inputs-v1"
INTENT_SCHEMA = "pubpres-mainline-measurement-intent-v1"
REQUEST_NAME = "SEALED-REQUEST.json"
PREPARED_NAME = "PREPARED-INPUTS.json"
INTENT_PATH = ROOT / ".github/pubpres-measurement-request.json"
MEASUREMENT_BRANCH = "codex/pubpres-measurement"
CONTROL_POPULATIONS = {
    "frozen": [
        ("import", 2, False),
        ("test_workbench_physics_publication", 2, False),
        ("test_workbench_physics_causal_trace", 2, False),
        ("test_workbench_material_world_blend", 2, False),
        ("test_workbench_material_delivery_timing", 2, False),
        ("test_physical_actor_integration", 2, False),
        ("test_render_cadence_worker", 2, False),
        ("test_material_publication_deadline", 2, False),
        ("test_material_deadline_main_identity", 2, False),
        ("test_material_publication_steps", 2, False),
        ("test_material_steps_main_identity", 2, False),
        ("test_full_image_ring_publication", 3, True),
        ("test_full_image_ring_main_recovery", 3, True),
        ("pubpres_full_image_ring_oracle", 3, True),
        ("test_workbench_material_world_blend", 3, True),
        ("test_workbench_material_delivery_timing", 3, True),
        ("test_material_deadline_main_history", 2, True),
        ("test_material_deadline_main_history", 3, True),
        ("test_material_steps_main_history", 2, True),
    ],
    "water": [
        ("import", 2, False),
        ("test_workbench_water_composition", 2, False),
        ("test_workbench_water_composition", 3, True),
        ("test_workbench_water_composition_native", 2, True),
    ],
}

RUNTIME_ARTIFACT = {
    "kind": "m-p-c-windows-runtimes",
    "run_id": 46132881112,
    "attempt": 1,
    "artifact_id": 15258800849,
    "name": "pubpres-mainline-runtimes-windows-46132881112-1",
    "size_in_bytes": 7446214,
    "digest": "sha256:526238d54b20b6b288b314ae22543429bd11984a9c242d64b93a4ed7cca02ded",
    "head_sha": "b7c79f072d8d389fb3cc0e3ae0e933e9bc5a9d34",
    "head_branch": "codex/pubpres-playability-final-001-20261124",
    "producer_job": "runtimes (windows)",
    "producer_runner_labels": ["ubuntu-24.04"],
}
BASELINE_FROZEN_ARTIFACT = {
    "kind": "baseline-frozen-cc82",
    "run_id": 46194007106,
    "attempt": 1,
    "artifact_id": 15283400345,
    "name": "pubpres-mainline-qualified-windows-frozen-46194007106-1",
    "size_in_bytes": 18442452,
    "digest": "sha256:cad27ab6b3ff61a5d00e45f3383ec9bc48496ddff4da799a31f52a8c8a50ba91",
    "head_sha": BASELINE_CONTROL_COMMIT,
    "head_branch": "codex/pubpres-playability-final-001-20261124",
    "focus": "frozen",
    "producer_job": "qualification-windows-frozen",
    "producer_runner_labels": ["windows-2022"],
}
BASELINE_WATER_ARTIFACT = {
    "kind": "baseline-water-cc82",
    "run_id": 46194007106,
    "attempt": 1,
    "artifact_id": 15283865982,
    "name": "pubpres-mainline-qualified-windows-water-46194007106-1",
    "size_in_bytes": 18132122,
    "digest": "sha256:7f0333f1e83c4ea1e7d43dca8bd5446d8f6a66b9a44ab4f4e1a7bbd2cfe6166f",
    "head_sha": BASELINE_CONTROL_COMMIT,
    "head_branch": "codex/pubpres-playability-final-001-20261124",
    "focus": "water",
    "producer_job": "qualification-windows-water",
    "producer_runner_labels": ["windows-2022"],
}

NATIVE_DLL = "cybersand_native.windows.x86_64.dll"
NATIVE_RELATIVE = "godot/addons/cybersand_native/bin/" + NATIVE_DLL
RAPIER_DLL = "libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
RAPIER_RELATIVE = "godot/addons/godot-rapier2d/bin/" + RAPIER_DLL
RUNTIME_FILE = "PUBPRES-RUNTIME.json"
REUSE_FILE = "PUBPRES-NATIVE-INPUT-REUSE.json"
CONTROL_SUMMARY = Path("mainline-qualified/SUMMARY.json")


class InputError(ValueError):
    """An acquisition or request does not satisfy the registered evidence contract."""


def require(condition: bool, message: str) -> None:
    if not condition:
        raise InputError(message)


def sha256_bytes(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def sha256_file(path: Path) -> str:
    return sha256_bytes(path.read_bytes())


def canonical_json(value: Any) -> bytes:
    return json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode("utf-8")


def write_json(path: Path, value: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes((json.dumps(value, indent=2, ensure_ascii=False) + "\n").encode("utf-8"))


def read_json(path: Path) -> dict[str, Any]:
    try:
        value = json.loads(path.read_bytes())
    except (OSError, json.JSONDecodeError) as error:
        raise InputError(f"Cannot read JSON evidence {path}: {error}") from error
    require(isinstance(value, dict), f"Expected JSON object: {path}")
    return value


def request_digest(value: Mapping[str, Any]) -> str:
    unsigned = dict(value)
    unsigned.pop("request_sha256", None)
    return sha256_bytes(canonical_json(unsigned))


def intent_digest(value: Mapping[str, Any]) -> str:
    unsigned = dict(value)
    unsigned.pop("request_sha256", None)
    return sha256_bytes(canonical_json(unsigned))


def portable_request_binding(request: Mapping[str, Any]) -> dict[str, Any]:
    """Return only source/evidence identities, excluding runner-local paths and timestamps."""
    def pin(entry: Mapping[str, Any]) -> dict[str, Any] | None:
        value = entry.get("metadata", entry).get("pin") if isinstance(entry, Mapping) else None
        if not isinstance(value, Mapping):
            return None
        return {key: value.get(key) for key in
                ("kind", "run_id", "attempt", "artifact_id", "name", "size_in_bytes", "digest",
                 "head_sha", "head_branch", "focus", "producer_job", "producer_runner_labels")}

    checkouts = request.get("application_checkouts", {})
    runtime_archive = request.get("source_evidence", {}).get("runtime_artifact", {})
    baseline = request.get("baseline_controls", {})
    candidate = request.get("candidate_controls", {})
    artifact_extractions = request.get("artifact_extractions", {})
    def extracted_files(name: str) -> Mapping[str, Any] | None:
        value = artifact_extractions.get(name, {})
        return value.get("files") if isinstance(value, Mapping) else None

    def reader(value: Mapping[str, Any] | None) -> dict[str, Any] | None:
        if not isinstance(value, Mapping):
            return None
        return {key: value.get(key) for key in
                ("focus", "outcome_count", "sha256", "source_commit", "source_tree",
                 "engine_sha256", "verified", "outcomes") if key in value}

    def reader_bundle(value: Mapping[str, Any] | None) -> dict[str, Any] | None:
        if not isinstance(value, Mapping):
            return None
        return {key: reader(item) for key, item in value.items() if isinstance(item, Mapping)}

    return {
        "candidate": {"commit": request.get("candidate_commit"), "tree": request.get("candidate_tree")},
        "cases": request.get("cases"),
        "registration": {"sha256": request.get("registration", {}).get("sha256"),
                         "order": request.get("registration", {}).get("order"),
                         "registered_cases": request.get("registration", {}).get("registered_cases")},
        "application_checkouts": {role: {"commit": checkouts.get(role, {}).get("commit"),
                                         "tree": checkouts.get(role, {}).get("tree"),
                                         "lfs_inventory_sha256": checkouts.get(role, {}).get("lfs", {}).get("inventory_sha256")}
                                  for role in ("M", "P", "C")},
        "baseline_control_reader": {
            "commit": request.get("baseline_control_reader", {}).get("checkout", {}).get("commit"),
            "tree": request.get("baseline_control_reader", {}).get("checkout", {}).get("tree"),
            "lfs_inventory_sha256": request.get("baseline_control_reader", {}).get("checkout", {}).get("lfs", {}).get("inventory_sha256"),
            "runtime_binding_sha256": request.get("baseline_control_reader", {}).get("runtime_binding_sha256"),
        },
        "measurement_driver": {"commit": request.get("measurement_driver", {}).get("commit"),
                               "tree": request.get("measurement_driver", {}).get("tree"),
                               "files_sha256": request.get("measurement_driver", {}).get("files_sha256")},
        "runtime_artifact": {"pin": pin(runtime_archive),
                             "files": extracted_files("m_p_c_windows_runtimes"),
                             "runtime_identities": request.get("runtime_identities")},
        "baseline_controls": {"source_commit": baseline.get("source_commit"),
                              "source_tree": baseline.get("source_tree"),
                              "frozen_pin": pin(baseline.get("frozen", {})),
                              "frozen_summary_sha256": baseline.get("frozen", {}).get("summary", {}).get("sha256"),
                              "frozen_files": extracted_files("baseline_cc82_frozen"),
                              "water_pin": pin(baseline.get("water", {})),
                              "water_summary_sha256": baseline.get("water", {}).get("summary", {}).get("sha256"),
                              "water_files": extracted_files("baseline_cc82_water"),
                              "raw_readers": reader_bundle(baseline.get("raw_readers"))},
        "candidate_controls": {"mode": candidate.get("mode"),
                               "frozen_summary_sha256": candidate.get("frozen", {}).get("summary_sha256"),
                               "frozen_pin": pin(candidate.get("frozen", {}).get("artifact") or {}),
                               "frozen_files": extracted_files("candidate_frozen"),
                               "frozen_raw_reader": reader(candidate.get("frozen", {}).get("raw_reader")),
                               "frozen_process_log_reader": candidate.get("frozen", {}).get("raw_process_log_reader"),
                               "water_summary_sha256": candidate.get("water", {}).get("summary_sha256"),
                               "water_pin": pin(candidate.get("water", {}).get("artifact") or {}),
                               "water_files": extracted_files("candidate_water"),
                               "water_raw_reader": reader(candidate.get("water", {}).get("raw_reader")),
                               "water_process_log_reader": candidate.get("water", {}).get("raw_process_log_reader")},
        "runtime_identities": request.get("runtime_identities"),
        "runtime_c_reuse": {"sha256": request.get("runtime_c_reuse", {}).get("sha256"),
                             "record": request.get("runtime_c_reuse", {}).get("record")},
        "engine": {"sha256": request.get("engine", {}).get("sha256"),
                   "identity": request.get("engine", {}).get("identity")},
        "raw_readers": request.get("raw_readers"),
    }


def portable_request_digest(request: Mapping[str, Any]) -> str:
    return sha256_bytes(canonical_json(portable_request_binding(request)))


def run(command: list[str], *, cwd: Path | None = None, timeout: int = 120) -> str:
    try:
        result = subprocess.run(command, cwd=cwd, capture_output=True, text=True,
                                encoding="utf-8", errors="replace", timeout=timeout)
    except (OSError, subprocess.TimeoutExpired) as error:
        raise InputError(f"Command could not complete: {command[0]} ({error})") from error
    if result.returncode != 0:
        detail = (result.stderr or result.stdout).strip().splitlines()
        suffix = detail[-1][:500] if detail else f"exit {result.returncode}"
        raise InputError(f"Command failed ({result.returncode}): {command[0]}: {suffix}")
    return result.stdout.strip()


def git(root: Path, *arguments: str) -> str:
    return run(["git", "-C", str(root), *arguments], timeout=180)


def source_snapshot(root: Path, *, detached: bool = True, clean: bool = True) -> dict[str, Any]:
    root = root.resolve()
    require(root.exists(), f"Source checkout is missing: {root}")
    top = Path(git(root, "rev-parse", "--show-toplevel")).resolve()
    require(top == root, f"Source path must be a Git checkout root: {root}")
    commit = git(root, "rev-parse", "--verify", "HEAD^{commit}")
    tree = git(root, "rev-parse", "--verify", "HEAD^{tree}")
    branch = git(root, "rev-parse", "--abbrev-ref", "HEAD")
    status = git(root, "status", "--porcelain=v1", "--untracked-files=all")
    if detached:
        require(branch == "HEAD", f"Application checkout must be detached: {root} is on {branch}")
    if clean:
        require(not status, f"Application checkout is dirty: {root}")
    return {"path": str(root), "commit": commit, "tree": tree, "branch": branch,
            "detached": branch == "HEAD", "clean": not status}


def verify_lfs_worktree(root: Path) -> dict[str, Any]:
    """Require every committed LFS object to be materialized and byte-correct."""
    rows = git(root, "lfs", "ls-files", "--long").splitlines()
    require(rows, f"No Git LFS inventory was available for {root}")
    receipt = {}
    for row in rows:
        parts = row.split(" ", 2)
        require(len(parts) == 3 and parts[1] == "*", f"Required LFS object is not materialized: {row}")
        expected, _, relative = parts
        path = root / Path(relative)
        require(path.is_file(), f"Materialized LFS file is missing: {relative}")
        raw = path.read_bytes()
        require(not raw.startswith(b"version https://git-lfs.github.com/spec/v1\n"),
                f"LFS pointer remains in the application checkout: {relative}")
        observed = sha256_bytes(raw)
        require(observed == expected, f"Materialized LFS object hash differs: {relative}")
        receipt[relative.replace("\\", "/")] = {"sha256": observed, "bytes": len(raw)}
    return {"count": len(receipt), "files": receipt,
            "inventory_sha256": sha256_bytes(canonical_json(receipt))}


def driver_snapshot(root: Path = ROOT) -> dict[str, Any]:
    root = root.resolve()
    snapshot = source_snapshot(root, detached=False, clean=True)
    names = git(root, "ls-tree", "-r", "--name-only", "HEAD", "--", "tools/pubpres_mainline").splitlines()
    files = {}
    for name in names:
        path = root / Path(name)
        require(path.is_file(), f"Committed measurement driver file is missing: {name}")
        try:
            blob = subprocess.check_output(["git", "-C", str(root), "show", "HEAD:" + name], timeout=120)
        except (OSError, subprocess.CalledProcessError, subprocess.TimeoutExpired) as error:
            raise InputError(f"Cannot read committed measurement driver bytes: {name}") from error
        working = path.read_bytes()
        require(working == blob, f"Measurement driver differs from its committed bytes: {name}")
        files[name] = sha256_bytes(working)
    require(files, "Measurement driver source set is empty")
    snapshot["files_sha256"] = files
    snapshot["scope"] = "Measurement code identity is separate from each measured application checkout."
    return snapshot


def registration() -> dict[str, Any]:
    value = read_json(REGISTRATION_PATH)
    require(value.get("schema") == "pubpres-mainline-three-source-v1", "Unexpected M/P/C registration")
    require(value.get("accepted_main") and value.get("owner_reference"), "M/P source registration is incomplete")
    require(value.get("order") == ["M", "P", "C", "C", "P", "M"], "Registered M/P/C order changed")
    return value


def validate_driver_checkout(current: Mapping[str, Any], environment: Mapping[str, str]) -> None:
    if environment.get("GITHUB_ACTIONS") == "true":
        expected = {"GITHUB_REPOSITORY": REPOSITORY, "GITHUB_EVENT_NAME": "push",
                    "GITHUB_REF": "refs/heads/" + MEASUREMENT_BRANCH, "GITHUB_SHA": current["commit"]}
        require(current["branch"] in ("HEAD", MEASUREMENT_BRANCH)
                and all(environment.get(key) == value for key, value in expected.items()),
                "Measurement checkout differs from the triggering source push")
    else:
        require(current["branch"] == MEASUREMENT_BRANCH, "Use the dedicated measurement branch")


def validate_intent(path: Path = INTENT_PATH, *, repository: Path = ROOT) -> dict[str, Any]:
    intent = read_json(path)
    data = registration()
    require(intent.get("schema") == INTENT_SCHEMA and intent.get("phase") == "measure",
            "Source-owned measurement intent has an unexpected phase")
    require(intent.get("request_sha256") == intent_digest(intent),
            "Source-owned measurement intent seal digest differs")
    candidate = intent.get("candidate_commit")
    validate_candidate_ancestry(repository, candidate)
    cases = intent.get("cases")
    require(isinstance(cases, list) and cases and len(cases) == len(set(cases))
            and set(cases) <= set(data["cases"]),
            "Measurement intent cases are empty, duplicated or unregistered")
    pins = intent.get("evidence", {})
    expected_pins = {
        "runtime": {key: RUNTIME_ARTIFACT[key] for key in
                    ("run_id", "attempt", "artifact_id", "name", "digest", "producer_job")},
        "frozen": {key: BASELINE_FROZEN_ARTIFACT[key] for key in
                   ("run_id", "attempt", "artifact_id", "name", "digest", "producer_job")},
        "water": {key: BASELINE_WATER_ARTIFACT[key] for key in
                  ("run_id", "attempt", "artifact_id", "name", "digest", "producer_job")},
    }
    require(pins == expected_pins, "Intent artifact source/run/attempt/evidence pins differ")
    candidate_controls = intent.get("candidate_controls", {})
    if candidate == BASELINE_CONTROL_COMMIT:
        require(candidate_controls == {"mode": "cc82-original-controls"},
                "CC82 must explicitly use its original source-matched frozen/Water controls")
    else:
        require(candidate_controls.get("mode") == "exact-source-controls",
                "A later application head requires exact-source frozen and Water gates")
        for focus in ("frozen", "water"):
            gate = candidate_controls.get(focus, {})
            require(isinstance(gate, dict)
                    and gate.get("head_sha") == candidate
                    and gate.get("producer_job") == f"qualification-windows-{focus}"
                    and gate.get("producer_runner_labels") == ["windows-2022"]
                    and isinstance(gate.get("run_id"), int) and gate["run_id"] > 0
                    and isinstance(gate.get("attempt"), int) and gate["attempt"] > 0
                    and isinstance(gate.get("artifact_id"), int) and gate["artifact_id"] > 0
                    and gate.get("name") == f"pubpres-mainline-qualified-windows-{focus}-{gate.get('run_id')}-{gate.get('attempt')}"
                    and isinstance(gate.get("size_in_bytes"), int) and gate["size_in_bytes"] > 0
                    and re.fullmatch(r"sha256:[0-9a-f]{64}", str(gate.get("digest"))) is not None,
                    f"Intent does not exactly pin the candidate {focus} source gate")
        frozen_gate, water_gate = candidate_controls["frozen"], candidate_controls["water"]
        require(frozen_gate["run_id"] == water_gate["run_id"]
                and frozen_gate["attempt"] == water_gate["attempt"],
                "Candidate frozen and Water gates must share one exact source run attempt")
        _prepare_candidate_gate_pins(candidate, frozen_gate["run_id"], frozen_gate["artifact_id"],
                                     water_gate["run_id"], water_gate["artifact_id"],
                                     expected_pins=candidate_controls)
    repo = repository.resolve()
    current = source_snapshot(repo, detached=False, clean=True)
    validate_driver_checkout(current, os.environ)
    validate_candidate_ancestry(repo, intent["candidate_commit"])
    return {"schema": INTENT_SCHEMA, "phase": "measure", "candidate_commit": candidate,
            "candidate_tree": git(repo, "rev-parse", candidate + "^{tree}"),
            "cases": cases, "evidence": pins, "candidate_controls": candidate_controls,
            "driver": driver_snapshot(repo), "intent_sha256": sha256_file(path),
            "scope": "Source-owned sealed measurement intent; actual work waits for producer, raw-reader, runtime and request revalidation."}


def validate_candidate_ancestry(repository: Path, candidate: str) -> None:
    require(re.fullmatch(r"[0-9a-f]{40}", candidate) is not None, "Candidate must be a full commit ID")
    git(repository, "rev-parse", "--verify", candidate + "^{commit}")
    require(git(repository, "merge-base", "--is-ancestor", BASELINE_CONTROL_COMMIT, candidate) == "",
            "Candidate must descend from the CC82 baseline; its original controls cannot authorize unrelated source")


def gh_json(command: list[str]) -> dict[str, Any]:
    raw = run(command, timeout=120)
    try:
        value = json.loads(raw)
    except json.JSONDecodeError as error:
        raise InputError(f"GitHub CLI did not return JSON for {command[1]}: {error}") from error
    require(isinstance(value, dict), "GitHub evidence must be a JSON object")
    return value


def verify_run_and_artifact(pin: Mapping[str, Any], run_info: Mapping[str, Any], artifact: Mapping[str, Any]) -> dict[str, Any]:
    require(int(run_info.get("databaseId", run_info.get("id", -1))) == int(pin["run_id"]), "Artifact came from another workflow run")
    require(int(run_info.get("attempt", -1)) == int(pin["attempt"]), "Required workflow attempt does not match")
    require(run_info.get("workflowName") == WORKFLOW_NAME, "Artifact came from another workflow")
    require(run_info.get("workflowPath") == WORKFLOW_PATH and run_info.get("event") == "push",
            "Artifact came from another workflow path or event")
    require(run_info.get("headSha") == pin["head_sha"] and run_info.get("headBranch") == pin["head_branch"],
            "Workflow source branch or head differs from the artifact registration")
    require(int(artifact.get("id", -1)) == int(pin["artifact_id"]), "Required artifact ID differs")
    require(artifact.get("name") == pin["name"], "Required artifact name differs")
    require(int(artifact.get("size_in_bytes", -1)) == int(pin["size_in_bytes"]), "Required artifact size differs")
    require(artifact.get("digest") == pin["digest"], "Required artifact archive digest differs")
    require(artifact.get("expired") is False, "Required artifact has expired")
    workflow = artifact.get("workflow_run", {})
    require(int(workflow.get("id", -1)) == int(pin["run_id"]), "Artifact API record names another workflow run")
    require(workflow.get("head_sha") == pin["head_sha"], "Artifact API record names another source head")
    return {"pin": dict(pin), "run": dict(run_info), "artifact": dict(artifact),
            "verified": True,
            "verification": "GitHub API run/attempt and artifact metadata; producer job checked separately"}


def verify_producer_job(pin: Mapping[str, Any], jobs_response: Mapping[str, Any],
                        artifact: Mapping[str, Any]) -> dict[str, Any]:
    """Admit only the exact successful job that produced this artifact.

    The enclosing workflow may contain unrelated diagnostic lanes with an
    independent failure.  The artifact's producer is the execution whose
    conclusion matters for this input.
    """
    rows = jobs_response.get("jobs")
    require(isinstance(rows, list), "GitHub attempt jobs response is malformed")
    matched = [row for row in rows if isinstance(row, dict)
               and row.get("name") == pin.get("producer_job")
               and int(row.get("run_attempt", -1)) == int(pin["attempt"])]
    require(len(matched) == 1,
            f"Expected exactly one {pin.get('producer_job')} producer in the pinned attempt")
    job = matched[0]
    require(int(job.get("run_id", pin["run_id"])) == int(pin["run_id"])
            and int(job.get("run_attempt", -1)) == int(pin["attempt"]),
            "Artifact producer belongs to another workflow attempt")
    require(job.get("head_sha") == pin.get("head_sha"), "Artifact producer source head differs")
    require(job.get("status") == "completed" and job.get("conclusion") == "success",
            "Artifact-producing job did not complete successfully")
    expected_labels = set(pin.get("producer_runner_labels", []))
    actual_labels = set(job.get("labels", []))
    require(expected_labels <= actual_labels, "Artifact producer ran on an unexpected platform")
    created = artifact.get("created_at")
    started = job.get("started_at")
    completed = job.get("completed_at")
    require(isinstance(created, str) and isinstance(started, str) and isinstance(completed, str)
            and started <= created <= completed,
            "Pinned artifact was not created during its successful producer job")
    receipt = {key: job.get(key) for key in
               ("id", "name", "run_id", "run_attempt", "head_sha", "status", "conclusion",
                "labels", "started_at", "completed_at", "check_run_url")}
    return receipt


def _read_producer_job(pin: Mapping[str, Any], artifact: Mapping[str, Any]) -> dict[str, Any]:
    jobs = gh_json(["gh", "api", f"repos/{REPOSITORY}/actions/runs/{pin['run_id']}/attempts/"
                                   f"{pin['attempt']}/jobs?per_page=100"])
    return verify_producer_job(pin, jobs, artifact)


def _read_attempt_info(run_id: int, attempt: int) -> dict[str, Any]:
    raw = gh_json(["gh", "api", f"repos/{REPOSITORY}/actions/runs/{run_id}/attempts/{attempt}"])
    return {"databaseId": raw.get("id"), "headSha": raw.get("head_sha"),
            "headBranch": raw.get("head_branch"), "status": raw.get("status"),
            "conclusion": raw.get("conclusion"), "attempt": raw.get("run_attempt"),
            "workflowName": raw.get("name"), "workflowPath": raw.get("path"),
            "event": raw.get("event"), "url": raw.get("html_url")}


def artifact_summary_path(root: Path) -> Path:
    path = root / CONTROL_SUMMARY
    require(path.is_file(), f"Control artifact is missing {CONTROL_SUMMARY}: {root}")
    return path


def lfs_object_sha(repository: Path, commit: str, relative: str) -> str:
    raw = subprocess.check_output(["git", "-C", str(repository), "show", commit + ":" + relative])
    match = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize [0-9]+\n", raw)
    require(match is not None, f"Expected a committed LFS pointer at {relative}")
    return match.group(1).decode("ascii")


def validate_summary(path: Path, *, focus: str, source: Mapping[str, Any], engine_sha256: str,
                     runtime_sha256: str, repository: Path) -> dict[str, Any]:
    summary = read_json(path)
    require(summary.get("schema") == SUMMARY_SCHEMA, f"Unexpected {focus} control summary schema")
    require(summary.get("focus") == focus, f"Expected {focus} control summary")
    require(summary.get("complete") is True, f"{focus} source gate did not complete")
    require(summary.get("physical_acceptance") == "HOLD", f"{focus} controls overstate physical acceptance")
    require(summary.get("headless_only") is False, f"{focus} controls are headless only")
    require(summary.get("full_qualification") is False, f"{focus} correctness artifact is mislabeled as full qualification")
    host_source = summary.get("source", {})
    require(host_source.get("source_commit") == source["commit"] and host_source.get("source_tree") == source["tree"],
            f"{focus} controls are not bound to the selected application source")
    require(host_source.get("qualified_exact_head") is True and host_source.get("working_tree_changes") == []
            and host_source.get("untracked_source_files") == [], f"{focus} controls do not qualify a clean exact head")
    driver = summary.get("driver", {})
    require(driver.get("source_commit") == source["commit"] and driver.get("source_tree") == source["tree"],
            f"{focus} control driver is not source-matched")
    require(summary.get("engine_sha256") == engine_sha256 and summary.get("import_engine_sha256") == engine_sha256,
            f"{focus} controls used a different Godot engine")
    require(summary.get("rapier_sha256") == lfs_object_sha(repository, source["commit"], RAPIER_RELATIVE),
            f"{focus} controls used a different Rapier runtime")
    require(summary.get("render_thread") == "safe" and summary.get("lookahead") == 0,
            f"{focus} controls used a different renderer treatment")
    native = summary.get("native", {})
    require(native.get("application_commit") == source["commit"]
            and native.get("binary_sha256") == runtime_sha256, f"{focus} control native runtime differs")
    reuse = native.get("native_input_reuse", {})
    record = reuse.get("record", {})
    require(record.get("schema") == "pubpres-native-identical-input-reuse-v1",
            f"{focus} control lacks the explicit native-input reuse record")
    require(record.get("application") == {"source_commit": source["commit"], "source_tree": source["tree"]}
            and record.get("binary_sha256") == runtime_sha256,
            f"{focus} native-input reuse does not bind the selected application and binary")
    require(record.get("platform") == "windows" and record.get("production_runtime_promotion") is False,
            f"{focus} native-input reuse has the wrong platform or promotion scope")
    outcomes = summary.get("outcomes")
    expected_population = CONTROL_POPULATIONS[focus]
    population = [(row.get("test"), row.get("slots"), row.get("graphical"))
                  for row in outcomes] if isinstance(outcomes, list) else []
    require(population == expected_population,
            f"{focus} controls omit, duplicate, reorder or substitute a registered outcome")
    for index, row in enumerate(outcomes):
        require(isinstance(row, dict) and row.get("valid") is True and row.get("returncode") == 0
                and row.get("timed_out") is False, f"{focus} control outcome {index} is failed or incomplete")
    return {"path": str(path.resolve()), "sha256": sha256_file(path), "focus": focus,
            "source_commit": source["commit"], "source_tree": source["tree"],
            "outcome_count": len(outcomes), "native_reuse_sha256": reuse.get("sha256"),
            "control_summary_scope": "Source-matched correctness control; no physical or full-package acceptance."}


def verify_archived_control_summary(source_root: Path, summary_path: Path, runtime_root: Path,
                                    engine: Path, focus: str) -> dict[str, Any]:
    """Run the archived application revision's independent raw correctness reader."""
    source_root = source_root.resolve()
    code = r"""
import json, sys
from pathlib import Path
root, summary, runtime, engine = map(Path, sys.argv[1:5])
focus = sys.argv[5]
sys.path[:0] = [str(root / 'tools/pubpres_mainline'),
                str(root / 'tools/pubpres_playability'),
                str(root / 'tools/pubpres003'),
                str(root / 'tools/pubpres_final_recovery'),
                str(root / 'tools/pubpres_final')]
from run_campaign import source_identity
from retained_runtime import validate_runtime
from identity import driver_identity
from qualification_gate import verify_summary
source = source_identity(root)
source['native_runtime'] = validate_runtime(root, source, runtime, False)
driver = driver_identity()
result = verify_summary(summary, source, driver, engine, focus)
print(json.dumps(result, sort_keys=True, separators=(',', ':')))
"""
    # Construct Path objects inside the child while keeping the child isolated
    # from the runner's site packages and current measurement-driver imports.
    output = run([sys.executable, "-I", "-c", code, str(source_root), str(summary_path.resolve()),
                  str(runtime_root.resolve()), str(engine.resolve()), focus], cwd=source_root, timeout=600)
    try:
        return json.loads(output.splitlines()[-1])
    except (json.JSONDecodeError, IndexError) as error:
        raise InputError(f"Independent {focus} raw control reader returned malformed output") from error


def validate_raw_control_outcomes(root: Path, summary_path: Path, *, focus: str) -> dict[str, Any]:
    """Cross-check every archived correctness outcome against its raw process/log files."""
    summary = read_json(summary_path)
    outcomes = summary.get("outcomes")
    require(isinstance(outcomes, list) and outcomes,
            f"{focus} source gate has no raw outcomes to verify")
    base = root / "mainline-qualified"
    checks = []
    for index, row in enumerate(outcomes):
        require(isinstance(row, dict), f"{focus} raw outcome {index} is malformed")
        test = row.get("test")
        slots = row.get("slots")
        require(isinstance(test, str) and re.fullmatch(r"[a-zA-Z0-9_-]+", test)
                and isinstance(slots, int) and 1 <= slots <= 8,
                f"{focus} raw outcome {index} has an unsafe/missing test identity")
        directory = "import-slots" + str(slots) if test == "import" else f"{test}-slots{slots}"
        evidence_root = base / directory
        process_path = evidence_root / "process.json"
        log_path = evidence_root / "stdout.log"
        require(process_path.is_file() and log_path.is_file(),
                f"{focus} outcome {test}/{slots} is missing retained process or stdout evidence")
        process = read_json(process_path)
        log_sha = sha256_file(log_path)
        require(log_sha == row.get("log_sha256") == process.get("log_sha256"),
                f"{focus} outcome {test}/{slots} stdout bytes differ from the summary receipt")
        require(process.get("returncode") == row.get("returncode") == 0
                and process.get("timed_out") == row.get("timed_out") is False,
                f"{focus} outcome {test}/{slots} raw process result differs or failed")
        require(process.get("timeout_seconds") == row.get("timeout_seconds"),
                f"{focus} outcome {test}/{slots} timeout differs from the raw process receipt")
        checks.append({"test": test, "slots": slots, "process_sha256": sha256_file(process_path),
                       "stdout_sha256": log_sha})
    return {"focus": focus, "outcome_count": len(checks), "outcomes": checks,
            "verified": True, "scope": "Archived process receipts and stdout bytes independently match the source-bound summary."}


def inspect_runtime_folder(folder: Path, *, expected_commit: str | None = None,
                           expected_tree: str | None = None) -> dict[str, Any]:
    folder = folder.resolve()
    manifest_path = folder / RUNTIME_FILE
    binary_path = folder / NATIVE_DLL
    dependency_path = folder / "GODOT-CPP-DEPENDENCY.json"
    require(manifest_path.is_file() and binary_path.is_file() and dependency_path.is_file(),
            f"Native runtime package is incomplete: {folder}")
    manifest = read_json(manifest_path)
    require(manifest.get("schema") == RUNTIME_SCHEMA and manifest.get("platform") == "windows",
            f"Unexpected Windows native runtime manifest: {manifest_path}")
    if expected_commit is not None:
        require(manifest.get("source_commit") == expected_commit, "Native build source commit differs from the archived role")
    if expected_tree is not None:
        require(manifest.get("source_tree") == expected_tree, "Native build source tree differs from the archived role")
    binary_sha = sha256_file(binary_path)
    require(binary_sha == manifest.get("runtime_sha256") and binary_path.stat().st_size == manifest.get("runtime_bytes"),
            f"Native runtime binary bytes disagree with {manifest_path}")
    dependency = read_json(dependency_path)
    return {"path": str(folder), "manifest_path": str(manifest_path),
            "manifest_sha256": sha256_file(manifest_path), "manifest": manifest,
            "binary_path": str(binary_path), "binary_sha256": binary_sha,
            "binary_bytes": binary_path.stat().st_size,
            "dependency_sha256": sha256_file(dependency_path), "dependency": dependency}


def validate_runtime_archive(root: Path, registration_data: Mapping[str, Any]) -> dict[str, Any]:
    custody_path = root / "MAINLINE-NATIVE-CUSTODY.json"
    require(custody_path.is_file(), "M/P/C runtime artifact lacks MAINLINE-NATIVE-CUSTODY.json")
    custody = read_json(custody_path)
    require(custody.get("schema") == "pubpres-mainline-native-custody-v1"
            and custody.get("platform") == "windows" and custody.get("complete") is True
            and custody.get("all_dependency_inputs_identical") is True
            and custody.get("physical_acceptance") == "HOLD", "M/P/C native custody receipt is invalid")
    roles = custody.get("roles", {})
    expected = {"M": registration_data["accepted_main"], "P": registration_data["owner_reference"],
                "C": NATIVE_BUILD_CANDIDATE}
    result = {}
    toolchains = []
    for role, commit in expected.items():
        folder = root / role
        runtime = inspect_runtime_folder(folder, expected_commit=commit)
        receipt = roles.get(role, {})
        source = receipt.get("source", {})
        recorded_runtime = receipt.get("runtime", {})
        require(source.get("source_commit") == commit, f"Archived {role} source receipt differs")
        require(recorded_runtime.get("binary_sha256") == runtime["binary_sha256"],
                f"Archived {role} binary differs from MAINLINE-NATIVE-CUSTODY.json")
        require(runtime["manifest"].get("production_runtime_promotion") is False
                and runtime["manifest"].get("toolchain_drift_allowed") is False,
                f"Archived {role} runtime is not a retained development artifact")
        toolchains.append({key: runtime["manifest"].get(key) for key in custody["matched_toolchain_fields"]})
        result[role] = runtime
    require(all(item == toolchains[0] for item in toolchains[1:]), "M/P/C Windows native builds do not share the registered toolchain")
    return {"path": str(root.resolve()), "custody_sha256": sha256_file(custody_path),
            "roles": result, "matched_toolchain_fields": custody["matched_toolchain_fields"],
            "scope": custody["scope"]}


def validate_checkout_set(checkouts: Mapping[str, Any], expected_commits: Mapping[str, str]) -> dict[str, Any]:
    result = {}
    paths = set()
    for role in ("M", "P", "C"):
        entry = checkouts.get(role)
        require(isinstance(entry, dict), f"Prepared inputs omit detached {role} source checkout")
        path = Path(entry["path"]).resolve()
        require(path not in paths, "M/P/C application checkouts must be distinct")
        paths.add(path)
        actual = source_snapshot(path, detached=True, clean=True)
        require(actual["commit"] == expected_commits[role], f"{role} source checkout commit differs from the sealed role")
        require(actual["tree"] == entry.get("tree"), f"{role} source checkout tree differs from its prepared identity")
        lfs = verify_lfs_worktree(path)
        require(lfs == entry.get("lfs"), f"{role} materialized LFS inventory differs from the sealed request")
        actual["lfs"] = lfs
        result[role] = actual
    return result


def validate_request_file(path: Path) -> dict[str, Any]:
    request = read_json(path)
    require(request.get("schema") == REQUEST_SCHEMA and request.get("state") == "sealed",
            "Measurement request is not a sealed request")
    require(request.get("request_sha256") == request_digest(request), "Sealed measurement request digest changed")
    return request


def _read_run_pin(pin: Mapping[str, Any]) -> tuple[dict[str, Any], dict[str, Any]]:
    run_info = _read_attempt_info(int(pin["run_id"]), int(pin["attempt"]))
    artifact = gh_json(["gh", "api", f"repos/{REPOSITORY}/actions/artifacts/{pin['artifact_id']}"])
    verified = verify_run_and_artifact(pin, run_info, artifact)
    verified["producer"] = _read_producer_job(pin, artifact)
    return run_info, verified


def validate_intent_preflight(path: Path = INTENT_PATH, *, repository: Path = ROOT) -> dict[str, Any]:
    intent = validate_intent(path, repository=repository)
    producers = {}
    for pin in (RUNTIME_ARTIFACT, BASELINE_FROZEN_ARTIFACT, BASELINE_WATER_ARTIFACT):
        _, evidence = _read_run_pin(pin)
        producers[pin["kind"]] = evidence["producer"]
    return {"intent": intent, "producer_jobs": producers, "verified": True,
            "scope": "Exact request and source-attempt producers verified before application tests."}


def acquire_engine(output: Path) -> dict[str, Any]:
    """Download and authenticate the official GUI engine without importing a project."""
    if os.name != "nt":
        raise InputError("The comparison requires the official Windows Godot 4.7 engine")
    output = output.resolve()
    require(not output.is_relative_to(ROOT), "Engine output must be outside the source checkout")
    archive = output / "godot-windows.zip"
    if output.exists():
        require(output.is_dir() and archive.is_file()
                and {path.name for path in output.iterdir()} == {archive.name},
                f"Preserve prior engine files; existing output is not a single untouched archive: {output}")
    else:
        output.mkdir(parents=True)
    try:
        if not archive.exists():
            subprocess.run(["curl.exe", "--fail", "--location", "--retry", "3", "--connect-timeout", "30",
                            "--max-time", "600", "--output", str(archive),
                            "https://github.com/godotengine/godot-builds/releases/download/4.7-stable/Godot_v4.7-stable_win64.exe.zip"],
                           check=True, timeout=900)
        sys.path.insert(0, str(ROOT / "tools/ci"))
        sys.path.insert(0, str(ROOT / "tools/pubpres003"))
        sys.path.insert(0, str(ROOT / "tools/pubpres_final"))
        sys.path.insert(0, str(ROOT / "tools/pubpres_final_recovery"))
        from run_windows_godot_regressions import prepare_godot
        from run_focus import ENGINE_SHA256
        require(not archive.with_suffix("").exists(), "Preserve an earlier extracted engine; use a new output directory")
        wrapper, official = prepare_godot(archive)
        engine = wrapper.parent / "Godot_v4.7-stable_win64.exe"
        require(engine.is_file() and sha256_file(engine) == ENGINE_SHA256["windows"]
                and official.get("runtime_sha256") == ENGINE_SHA256["windows"],
                "Actual official GUI Godot binary SHA-256 differs")
        result = {"engine": str(engine.resolve()), "engine_sha256": sha256_file(engine),
                  "console_wrapper": str(wrapper.resolve()), "console_sha256": sha256_file(wrapper),
                  "archive_sha512": official["archive_sha512"], "version": official["version"],
                  "scope": "Engine bytes only; no application project was imported."}
        write_json(output / "ENGINE-IDENTITY.json", result)
        return result
    except (ImportError, OSError, subprocess.SubprocessError, RuntimeError, ValueError) as error:
        raise InputError(f"Official Godot engine acquisition failed: {error}") from error


def _download_artifact(pin: Mapping[str, Any], destination: Path, *, resume_existing: bool = False) -> dict[str, Any]:
    if destination.exists():
        require(resume_existing and destination.is_dir(),
                f"Preserve prior artifact files; download destination already exists: {destination}")
    else:
        destination.parent.mkdir(parents=True, exist_ok=True)
        run(["gh", "run", "download", str(pin["run_id"]), "--repo", REPOSITORY,
             "--name", str(pin["name"]), "--dir", str(destination)], timeout=600)
    require(destination.is_dir(), f"GitHub CLI did not extract artifact into {destination}")
    return {"path": str(destination.resolve()), "files": hash_required_payload(destination)}


def _verify_saved_pin(entry: Mapping[str, Any], expected: Mapping[str, Any] | None = None) -> dict[str, Any]:
    require(entry.get("verified") is True, "Artifact metadata was not verified at acquisition")
    pin = entry.get("pin", {})
    run_info = entry.get("run", {})
    artifact = entry.get("artifact", {})
    if expected is not None:
        for key in ("run_id", "attempt", "artifact_id", "name", "size_in_bytes", "digest", "head_sha",
                    "head_branch", "producer_job", "producer_runner_labels"):
            require(pin.get(key) == expected.get(key), f"Pinned artifact {key} differs from its required identity")
    require(pin.get("producer_job") and pin.get("producer_runner_labels"),
            "Saved artifact pin omits its source job identity")
    live_run = _read_attempt_info(int(pin["run_id"]), int(pin["attempt"]))
    live_artifact = gh_json(["gh", "api", f"repos/{REPOSITORY}/actions/artifacts/{pin['artifact_id']}"])
    verified = verify_run_and_artifact(pin, live_run, live_artifact)
    producer = _read_producer_job(pin, live_artifact)
    saved_producer = entry.get("producer")
    require(isinstance(saved_producer, dict) and saved_producer.get("id") == producer.get("id")
            and saved_producer.get("name") == producer.get("name")
            and saved_producer.get("run_attempt") == producer.get("run_attempt"),
            "Saved producer receipt differs from the successful exact-attempt producer job")
    verified["producer"] = producer
    return verified


def _validate_control_path(entry: Mapping[str, Any], *, focus: str, source: Mapping[str, Any],
                           engine_sha: str, runtime_sha: str, repository: Path) -> dict[str, Any]:
    summary_info = entry.get("summary", {})
    summary_path = Path(summary_info.get("path", entry.get("summary_path", ""))).resolve()
    require(summary_path.is_file(), f"Sealed {focus} control summary is missing")
    expected_sha = summary_info.get("sha256", entry.get("summary_sha256"))
    require(sha256_file(summary_path) == expected_sha, f"Sealed {focus} control summary bytes changed")
    result = validate_summary(summary_path, focus=focus, source=source, engine_sha256=engine_sha,
                              runtime_sha256=runtime_sha, repository=repository)
    reuse = read_json(summary_path).get("native", {}).get("native_input_reuse", {})
    if "native_reuse_sha256" in summary_info:
        require(reuse.get("sha256") == summary_info.get("native_reuse_sha256"),
                f"Sealed {focus} native reuse hash changed")
    return result


def hash_required_payload(root: Path) -> dict[str, Any]:
    files = {}
    for relative in ("MAINLINE-NATIVE-CUSTODY.json",):
        path = root / relative
        if path.is_file():
            files[relative] = {"sha256": sha256_file(path), "bytes": path.stat().st_size}
    for role in ("M", "P", "C"):
        base = root / role
        if base.is_dir():
            for relative in (RUNTIME_FILE, NATIVE_DLL, "GODOT-CPP-DEPENDENCY.json"):
                path = base / relative
                require(path.is_file(), f"Downloaded M/P/C artifact is missing {role}/{relative}")
                name = f"{role}/{relative}"
                files[name] = {"sha256": sha256_file(path), "bytes": path.stat().st_size}
    if (root / "mainline-qualified").is_dir():
        path = artifact_summary_path(root)
        files[str(CONTROL_SUMMARY)] = {"sha256": sha256_file(path), "bytes": path.stat().st_size}
        for relative in ("mainline-qualified/ring-transition.json",):
            candidate = root / relative
            if candidate.is_file():
                files[relative] = {"sha256": sha256_file(candidate), "bytes": candidate.stat().st_size}
        summary = read_json(path)
        for row in summary.get("outcomes", []):
            test, slots = row.get("test"), row.get("slots")
            if isinstance(test, str) and isinstance(slots, int):
                directory = "import-slots" + str(slots) if test == "import" else f"{test}-slots{slots}"
                for basename in ("process.json", "stdout.log"):
                    evidence = root / "mainline-qualified" / directory / basename
                    require(evidence.is_file(), f"Control artifact omits raw {basename}: {directory}")
                    relative = evidence.relative_to(root).as_posix()
                    files[relative] = {"sha256": sha256_file(evidence), "bytes": evidence.stat().st_size}
    acquisition = root / "runtime-acquisition.json" / "receipt.json"
    if acquisition.is_file():
        files["runtime-acquisition.json/receipt.json"] = {
            "sha256": sha256_file(acquisition), "bytes": acquisition.stat().st_size}
    return files


def _pin_dynamic_control(run_id: int, artifact_id: int, focus: str, candidate: str,
                         run_info: Mapping[str, Any], artifact: Mapping[str, Any]) -> dict[str, Any]:
    attempt = int(run_info.get("attempt", 0))
    expected_name = f"pubpres-mainline-qualified-windows-{focus}-{run_id}-{attempt}"
    return {"kind": f"candidate-{focus}", "run_id": int(run_id), "attempt": attempt,
            "artifact_id": int(artifact_id), "name": expected_name,
            "size_in_bytes": int(artifact.get("size_in_bytes", -1)), "digest": artifact.get("digest"),
            "head_sha": candidate, "head_branch": run_info.get("headBranch"), "focus": focus,
            "producer_job": f"qualification-windows-{focus}", "producer_runner_labels": ["windows-2022"]}


def _prepare_candidate_gate_pins(candidate: str, frozen_run: int | None, frozen_artifact: int | None,
                                 water_run: int | None, water_artifact: int | None,
                                 *, expected_pins: Mapping[str, Any] | None = None) -> dict[str, Any] | None:
    supplied = (frozen_run, frozen_artifact, water_run, water_artifact)
    if not any(value is not None for value in supplied):
        require(candidate == BASELINE_CONTROL_COMMIT,
                "Candidate differs from CC82; exact-candidate frozen and Water application gates are required before sealing")
        require(expected_pins is None or expected_pins.get("mode") == "cc82-original-controls",
                "CC82 controls cannot be relabeled as candidate-run artifacts")
        return None
    require(all(value is not None for value in supplied),
            "Candidate-specific controls require both run IDs and both artifact IDs")
    require(frozen_run == water_run, "Candidate frozen and Water controls must come from the same exact workflow run")
    artifact_metadata = {focus: gh_json(["gh", "api", f"repos/{REPOSITORY}/actions/artifacts/{artifact_id}"])
                         for focus, artifact_id in (("frozen", frozen_artifact), ("water", water_artifact))}
    attempt_strings = {value.get("name", "").rsplit("-", 1)[-1] for value in artifact_metadata.values()}
    require(len(attempt_strings) == 1 and next(iter(attempt_strings)).isdigit(),
            "Candidate gate artifact names do not identify one shared workflow attempt")
    attempt = int(next(iter(attempt_strings)))
    if expected_pins is not None:
        for focus, run_id, artifact_id in (("frozen", frozen_run, frozen_artifact),
                                            ("water", water_run, water_artifact)):
            expected = expected_pins.get(focus, {})
            require(expected.get("run_id") == run_id and expected.get("attempt") == attempt
                    and expected.get("artifact_id") == artifact_id,
                    f"Candidate {focus} intent run/attempt/artifact IDs differ")
    run_info = _read_attempt_info(int(frozen_run), attempt)
    require(run_info.get("headSha") == candidate, "Candidate control run is not bound to the requested candidate commit")
    pins = {}
    for focus, artifact_id in (("frozen", frozen_artifact), ("water", water_artifact)):
        artifact = artifact_metadata[focus]
        pin = _pin_dynamic_control(int(frozen_run), int(artifact_id), focus, candidate, run_info, artifact)
        if expected_pins is not None:
            expected = expected_pins[focus]
            for key in ("run_id", "attempt", "artifact_id", "name", "size_in_bytes", "digest",
                        "head_sha", "head_branch", "producer_job", "producer_runner_labels"):
                require(pin.get(key) == expected.get(key), f"Candidate {focus} intent {key} pin differs")
        verified = verify_run_and_artifact(pin, run_info, artifact)
        verified["producer"] = _read_producer_job(pin, artifact)
        pins[focus] = verified
    return pins


def prepare_workspace(repository: Path, workspace: Path, candidate: str, engine: Path, *,
                      candidate_frozen_run: int | None = None, candidate_frozen_artifact: int | None = None,
                      candidate_water_run: int | None = None, candidate_water_artifact: int | None = None,
                      candidate_gate_expectations: Mapping[str, Any] | None = None,
                      resume_existing: bool = False) -> Path:
    if os.name != "nt":
        raise InputError("This acquisition lane is pinned to Windows artifacts and must be prepared on Windows")
    repository = repository.resolve()
    root = Path(git(repository, "rev-parse", "--show-toplevel")).resolve()
    require(root == repository, "--repository must be the root of the source Git checkout")
    workspace = workspace.resolve()
    require(not workspace.is_relative_to(repository), "Acquisition output must be outside the source/driver checkout")
    if workspace.exists():
        require(resume_existing and workspace.is_dir()
                and not (workspace / PREPARED_NAME).exists()
                and {path.name for path in workspace.iterdir()} <= {"artifacts", "checkouts", "runtimes", "PREPARE-FAILURE.json"},
                f"Preserve prior acquisition state; use --resume-existing only for this incomplete workspace: {workspace}")
    else:
        require(not resume_existing, "Cannot resume a missing acquisition workspace")
    data = registration()
    validate_candidate_ancestry(repository, candidate)
    engine = engine.resolve()
    require(engine.is_file(), f"Pinned Windows Godot executable is missing: {engine}")
    sys.path[:0] = [str(ROOT / "tools/pubpres_playability"), str(ROOT / "tools/pubpres003"),
                    str(ROOT / "tools/pubpres_final"),
                    str(ROOT / "tools/pubpres_final_recovery")]
    from run_focus import ENGINE_SHA256
    engine_sha = sha256_file(engine)
    require(engine_sha == ENGINE_SHA256["windows"], "Engine does not match the pinned official Windows Godot 4.7 executable")

    dynamic = _prepare_candidate_gate_pins(candidate, candidate_frozen_run, candidate_frozen_artifact,
                                           candidate_water_run, candidate_water_artifact,
                                           expected_pins=candidate_gate_expectations)
    fixed_pins = (RUNTIME_ARTIFACT, BASELINE_FROZEN_ARTIFACT, BASELINE_WATER_ARTIFACT)
    fixed_meta = {}
    for pin in fixed_pins:
        _, fixed_meta[pin["kind"]] = _read_run_pin(pin)
    dynamic_meta = {}
    if dynamic:
        dynamic_meta = {f"candidate_{focus}": value for focus, value in dynamic.items()}

    workspace.mkdir(parents=True, exist_ok=True)
    artifacts_root = workspace / "artifacts"
    runtime_archive = artifacts_root / "windows-runtimes-attempt1"
    baseline_frozen_root = artifacts_root / "cc82-frozen-attempt1"
    baseline_water_root = artifacts_root / "cc82-water-attempt1"
    downloaded = {
        "m_p_c_windows_runtimes": _download_artifact(RUNTIME_ARTIFACT, runtime_archive, resume_existing=resume_existing),
        "baseline_cc82_frozen": _download_artifact(BASELINE_FROZEN_ARTIFACT, baseline_frozen_root, resume_existing=resume_existing),
        "baseline_cc82_water": _download_artifact(BASELINE_WATER_ARTIFACT, baseline_water_root, resume_existing=resume_existing),
    }
    candidate_roots = {}
    candidate_artifacts = {}
    if dynamic:
        for focus in ("frozen", "water"):
            entry = dynamic[focus]
            artifact_root = artifacts_root / f"candidate-{focus}-attempt{entry['pin']['attempt']}"
            candidate_artifacts[focus] = _download_artifact(entry["pin"], artifact_root, resume_existing=resume_existing)
            candidate_roots[focus] = artifact_root

    checkouts_root = workspace / "checkouts"
    checkouts_root.mkdir(exist_ok=resume_existing)
    expected_commits = {"M": data["accepted_main"], "P": data["owner_reference"], "C": candidate}
    checkout_ids = {}
    for role in ("M", "P", "C"):
        checkout_path = checkouts_root / role
        if checkout_path.exists():
            require(resume_existing, f"Preserve existing M/P/C checkout: {checkout_path}")
        else:
            run(["git", "-C", str(repository), "lfs", "fetch", "origin", expected_commits[role]], timeout=900)
            run(["git", "-C", str(repository), "worktree", "add", "--detach", str(checkout_path), expected_commits[role]], timeout=600)
            run(["git", "-C", str(checkout_path), "config", "core.longpaths", "true"])
            run(["git", "-C", str(checkout_path), "config", "core.autocrlf", "false"])
            run(["git", "-C", str(checkout_path), "config", "core.eol", "lf"])
            run(["git", "-C", str(checkout_path), "lfs", "fetch", "origin", expected_commits[role]], timeout=900)
            run(["git", "-C", str(checkout_path), "lfs", "checkout"], timeout=600)
        checkout_ids[role] = source_snapshot(checkout_path)
        checkout_ids[role]["lfs"] = verify_lfs_worktree(checkout_path)

    baseline_reader_root = Path(checkout_ids["C"]["path"])
    baseline_reader = checkout_ids["C"]
    if candidate != BASELINE_CONTROL_COMMIT:
        baseline_path = checkouts_root / "control-cc82"
        if not baseline_path.exists():
            run(["git", "-C", str(repository), "lfs", "fetch", "origin", BASELINE_CONTROL_COMMIT], timeout=900)
            run(["git", "-C", str(repository), "worktree", "add", "--detach", str(baseline_path), BASELINE_CONTROL_COMMIT], timeout=600)
            run(["git", "-C", str(baseline_path), "config", "core.longpaths", "true"])
            run(["git", "-C", str(baseline_path), "config", "core.autocrlf", "false"])
            run(["git", "-C", str(baseline_path), "config", "core.eol", "lf"])
            run(["git", "-C", str(baseline_path), "lfs", "fetch", "origin", BASELINE_CONTROL_COMMIT], timeout=900)
            run(["git", "-C", str(baseline_path), "lfs", "checkout"], timeout=600)
        else:
            require(resume_existing, "Preserve the existing detached CC82 raw-reader checkout")
        baseline_reader_root = baseline_path
        baseline_reader = source_snapshot(baseline_path)
        baseline_reader["lfs"] = verify_lfs_worktree(baseline_path)

    runtime_archive_info = validate_runtime_archive(runtime_archive, data)
    baseline_sources = {"commit": BASELINE_CONTROL_COMMIT, "tree": BASELINE_CONTROL_TREE}
    baseline_frozen = validate_summary(artifact_summary_path(baseline_frozen_root), focus="frozen",
                                       source=baseline_sources, engine_sha256=engine_sha,
                                       runtime_sha256=runtime_archive_info["roles"]["C"]["binary_sha256"], repository=repository)
    baseline_water = validate_summary(artifact_summary_path(baseline_water_root), focus="water",
                                      source=baseline_sources, engine_sha256=engine_sha,
                                      runtime_sha256=runtime_archive_info["roles"]["C"]["binary_sha256"], repository=repository)

    runtime_root = workspace / "runtimes"
    runtime_root.mkdir(exist_ok=resume_existing)
    runtime_paths = {}
    for role in ("M", "P", "C"):
        destination = runtime_root / role
        if destination.exists():
            require(resume_existing, f"Preserve the existing {role} runtime copy")
        else:
            shutil.copytree(runtime_archive / role, destination)
        observed = inspect_runtime_folder(destination, expected_commit=runtime_archive_info["roles"][role]["manifest"]["source_commit"],
                                          expected_tree=runtime_archive_info["roles"][role]["manifest"]["source_tree"])
        require(observed["manifest_sha256"] == runtime_archive_info["roles"][role]["manifest_sha256"]
                and observed["binary_sha256"] == runtime_archive_info["roles"][role]["binary_sha256"]
                and observed["dependency_sha256"] == runtime_archive_info["roles"][role]["dependency_sha256"],
                f"Prepared {role} runtime copy differs from its authenticated artifact bytes")
        runtime_paths[role] = str(destination.resolve())
    candidate_source = Path(checkout_ids["C"]["path"])
    baseline_runtime_path = runtime_root / "control-cc82"
    if baseline_runtime_path.exists():
        require(resume_existing, "Preserve the existing CC82 raw-reader runtime copy")
    else:
        shutil.copytree(runtime_archive / "C", baseline_runtime_path)
    sys.path[:0] = [str(ROOT / "tools/pubpres_playability"),
                    str(ROOT / "tools/pubpres_final_recovery")]
    from retained_runtime import make_binding
    from run_campaign import source_identity
    baseline_binding = make_binding(baseline_reader_root, source_identity(baseline_reader_root),
                                    baseline_runtime_path, target_platform="windows")
    baseline_binding_path = baseline_runtime_path / REUSE_FILE
    if baseline_binding_path.exists():
        require(read_json(baseline_binding_path) == baseline_binding,
                "Existing CC82 raw-reader binding differs; refusing to overwrite it")
    else:
        baseline_binding_path.write_text(json.dumps(baseline_binding, indent=2) + "\n", encoding="utf-8")
    baseline_binding_sha = sha256_file(baseline_binding_path)
    raw_baseline_controls = {
        focus: verify_archived_control_summary(baseline_reader_root, artifact_summary_path(root),
                                               baseline_runtime_path, engine, focus)
        for focus, root in (("frozen", baseline_frozen_root), ("water", baseline_water_root))
    }
    raw_baseline_files = {
        focus: validate_raw_control_outcomes(root, artifact_summary_path(root), focus=focus)
        for focus, root in (("frozen", baseline_frozen_root), ("water", baseline_water_root))
    }
    c_binding = make_binding(candidate_source, source_identity(candidate_source), Path(runtime_paths["C"]), target_platform="windows")
    reuse_path = Path(runtime_paths["C"]) / REUSE_FILE
    if reuse_path.exists():
        require(read_json(reuse_path) == c_binding, "Existing C runtime binding differs; refusing to overwrite it")
    else:
        reuse_path.write_text(json.dumps(c_binding, indent=2) + "\n", encoding="utf-8")
    reuse_sha = sha256_file(reuse_path)
    effective_summary_paths = {
        "frozen": artifact_summary_path(baseline_frozen_root),
        "water": artifact_summary_path(baseline_water_root),
    }
    if dynamic:
        effective_summary_paths = {focus: artifact_summary_path(candidate_roots[focus]) for focus in ("frozen", "water")}
        expected_candidate = checkout_ids["C"]
        candidate_gates = {focus: validate_summary(effective_summary_paths[focus], focus=focus,
                                                    source=expected_candidate, engine_sha256=engine_sha,
                                                    runtime_sha256=runtime_archive_info["roles"]["C"]["binary_sha256"],
                                                    repository=repository)
                           for focus in ("frozen", "water")}
        require(all(read_json(effective_summary_paths[focus])["native"]["native_input_reuse"]["record"] == c_binding
                    and read_json(effective_summary_paths[focus])["native"]["native_input_reuse"]["sha256"] == reuse_sha
                    for focus in ("frozen", "water")),
                "Candidate exact-source controls do not use the sealed C native-input reuse binding")
        raw_candidate_controls = {
            focus: verify_archived_control_summary(candidate_source, candidate_roots[focus] / CONTROL_SUMMARY,
                                                   Path(runtime_paths["C"]), engine, focus)
            for focus in ("frozen", "water")
        }
        raw_candidate_files = {
            focus: validate_raw_control_outcomes(candidate_roots[focus], candidate_roots[focus] / CONTROL_SUMMARY,
                                                 focus=focus)
            for focus in ("frozen", "water")
        }
    else:
        candidate_gates = {"frozen": baseline_frozen, "water": baseline_water}
        require(c_binding["application"] == {"source_commit": BASELINE_CONTROL_COMMIT,
                                               "source_tree": BASELINE_CONTROL_TREE},
                "Only CC82 can use its controls as exact-source application gates")
        require(read_json(effective_summary_paths["frozen"])["native"]["native_input_reuse"]["record"] == c_binding
                and read_json(effective_summary_paths["water"])["native"]["native_input_reuse"]["record"] == c_binding
                and read_json(effective_summary_paths["frozen"])["native"]["native_input_reuse"]["sha256"] == reuse_sha
                and read_json(effective_summary_paths["water"])["native"]["native_input_reuse"]["sha256"] == reuse_sha,
                "CC82 controls and archived C runtime do not share the same byte-exact reuse binding")
        raw_candidate_controls = raw_baseline_controls
        raw_candidate_files = raw_baseline_files

    baseline_reader_runtime = inspect_runtime_folder(baseline_runtime_path)
    payload = {
        "schema": PREPARED_SCHEMA,
        "repository": str(repository),
        "candidate_commit": candidate,
        "candidate_tree": checkout_ids["C"]["tree"],
        "candidate_gate_mode": "exact-source-controls",
        "prepared_at_utc": datetime.now(timezone.utc).isoformat(),
        "source_registration": {"path": str(REGISTRATION_PATH), "sha256": sha256_file(REGISTRATION_PATH),
                                "accepted_main": data["accepted_main"], "owner_reference": data["owner_reference"]},
        "source_checkouts": checkout_ids,
        "baseline_control_reader": {"checkout": baseline_reader, "runtime_path": str(baseline_runtime_path.resolve()),
                                    "runtime_binding_sha256": baseline_binding_sha,
                                    "runtime_manifest_sha256": baseline_reader_runtime["manifest_sha256"],
                                    "runtime_binary_sha256": baseline_reader_runtime["binary_sha256"],
                                    "independent_reader": raw_baseline_controls,
                                    "independent_process_log_reader": raw_baseline_files},
        "runtime_archive": {"metadata": fixed_meta["m-p-c-windows-runtimes"],
                            "extracted": downloaded["m_p_c_windows_runtimes"],
                            "runtime_roles": {role: {"source_commit": value["manifest"]["source_commit"],
                                                      "source_tree": value["manifest"]["source_tree"],
                                                      "manifest_sha256": value["manifest_sha256"],
                                                      "binary_sha256": value["binary_sha256"],
                                                      "binary_bytes": value["binary_bytes"],
                                                      "dependency_sha256": value["dependency_sha256"]}
                                              for role, value in runtime_archive_info["roles"].items()},
                            "custody_sha256": runtime_archive_info["custody_sha256"]},
        "baseline_controls": {
            "source_commit": BASELINE_CONTROL_COMMIT, "source_tree": BASELINE_CONTROL_TREE,
            "frozen": {"metadata": fixed_meta["baseline-frozen-cc82"],
                       "extracted": downloaded["baseline_cc82_frozen"], "summary": baseline_frozen},
            "water": {"metadata": fixed_meta["baseline-water-cc82"],
                      "extracted": downloaded["baseline_cc82_water"], "summary": baseline_water},
            "raw_readers": {"independent_source_verification": raw_baseline_controls,
                            "independent_process_log_verification": raw_baseline_files},
        },
        "candidate_controls": {
            "mode": "exact-source-controls",
            "frozen": {"summary_path": str(effective_summary_paths["frozen"].resolve()),
                       "artifact_root": str((candidate_roots.get("frozen", baseline_frozen_root)).resolve()),
                       "summary_sha256": sha256_file(effective_summary_paths["frozen"]),
                       "summary": candidate_gates["frozen"],
                       "artifact": dynamic_meta.get("candidate_frozen"),
                       "raw_reader": raw_candidate_controls["frozen"],
                       "raw_process_log_reader": raw_candidate_files["frozen"]},
            "water": {"summary_path": str(effective_summary_paths["water"].resolve()),
                      "artifact_root": str((candidate_roots.get("water", baseline_water_root)).resolve()),
                      "summary_sha256": sha256_file(effective_summary_paths["water"]),
                      "summary": candidate_gates["water"],
                      "artifact": dynamic_meta.get("candidate_water"),
                      "raw_reader": raw_candidate_controls["water"],
                      "raw_process_log_reader": raw_candidate_files["water"]},
        },
        "runtime_paths": runtime_paths,
        "runtime_c_reuse": {"path": str(reuse_path.resolve()), "sha256": reuse_sha,
                             "record": c_binding,
                             "scope": "Native build input equivalence only; it does not replace exact-candidate application gates."},
        "engine": {"path": str(engine), "sha256": engine_sha,
                   "identity": "Official Windows Godot 4.7, stock rendering, Safe render thread"},
        "artifact_extractions": downloaded | {f"candidate_{k}": v for k, v in candidate_artifacts.items()},
        "status": "prepared-only; no application tests or workflow dispatch were run",
    }
    prepared_path = workspace / PREPARED_NAME
    require(not prepared_path.exists(), f"Preserve existing prepared input record: {prepared_path}")
    write_json(prepared_path, payload)
    return prepared_path


def seal_request(prepared_path: Path, cases: list[str], output: Path | None = None,
                 *, driver_root: Path = ROOT) -> Path:
    prepared_path = prepared_path.resolve()
    prepared = read_json(prepared_path)
    require(prepared.get("schema") == PREPARED_SCHEMA, "Input file is not a prepared measurement acquisition")
    data = registration()
    require(cases and len(cases) == len(set(cases)) and set(cases) <= set(data["cases"]),
            "Request must select one or more distinct registered cases")
    expected_commits = {"M": data["accepted_main"], "P": data["owner_reference"], "C": prepared["candidate_commit"]}
    validate_candidate_ancestry(Path(prepared["repository"]), prepared["candidate_commit"])
    checkouts = validate_checkout_set(prepared.get("source_checkouts", {}), expected_commits)
    require(checkouts["C"]["tree"] == prepared.get("candidate_tree"), "Prepared candidate tree identity changed")
    require(prepared.get("source_registration", {}).get("sha256") == sha256_file(REGISTRATION_PATH),
            "Measurement source registration changed after preparation")
    runtime_paths = {role: Path(path).resolve() for role, path in prepared.get("runtime_paths", {}).items()}
    require(set(runtime_paths) == {"M", "P", "C"}, "Prepared request has incomplete M/P/C runtime folders")
    runtimes = {role: inspect_runtime_folder(runtime_paths[role]) for role in ("M", "P", "C")}
    binding_path = runtime_paths["C"] / REUSE_FILE
    require(binding_path.is_file() and sha256_file(binding_path) == prepared["runtime_c_reuse"]["sha256"],
            "Prepared C runtime reuse binding changed")
    require(json.loads(binding_path.read_bytes()) == prepared["runtime_c_reuse"]["record"],
            "Prepared C runtime reuse binding record changed")
    candidate_gates = prepared.get("candidate_controls", {})
    require(candidate_gates.get("mode") == "exact-source-controls", "Candidate-level exact application gates are required")
    engine = Path(prepared["engine"]["path"]).resolve()
    engine_sha = sha256_file(engine) if engine.is_file() else ""
    require(engine_sha == prepared["engine"]["sha256"], "Pinned Godot executable changed since preparation")
    for focus in ("frozen", "water"):
        control = candidate_gates.get(focus, {})
        summary_path = Path(control.get("summary_path", "")).resolve()
        require(summary_path.is_file() and sha256_file(summary_path) == control.get("summary_sha256"),
                f"Prepared exact-candidate {focus} control changed")
        _validate_control_path(control, focus=focus, source=checkouts["C"], engine_sha=engine_sha,
                               runtime_sha=runtimes["C"]["binary_sha256"],
                               repository=Path(prepared["repository"]))
        artifact_root = Path(control.get("artifact_root", "")).resolve()
        raw_logs = validate_raw_control_outcomes(artifact_root, summary_path, focus=focus)
        require(raw_logs == control.get("raw_process_log_reader"),
                f"Prepared candidate {focus} raw process/log evidence changed")
        raw_reader = verify_archived_control_summary(Path(checkouts["C"]["path"]), summary_path,
                                                     runtime_paths["C"], engine, focus)
        require(raw_reader == control.get("raw_reader"),
                f"Prepared candidate {focus} independent source reader changed")
        if prepared["candidate_commit"] != BASELINE_CONTROL_COMMIT:
            artifact = control.get("artifact")
            require(isinstance(artifact, dict), f"Candidate {focus} gate has no exact-source artifact custody")
            _verify_saved_pin(artifact)
            require(artifact["pin"].get("head_sha") == prepared["candidate_commit"]
                    and artifact["pin"].get("focus") == focus,
                    f"Candidate {focus} artifact does not bind the requested exact source")
    baseline = prepared.get("baseline_controls", {})
    require(baseline.get("source_commit") == BASELINE_CONTROL_COMMIT
            and baseline.get("source_tree") == BASELINE_CONTROL_TREE,
            "Original CC82 controls were not preserved")
    for focus, expected in (("frozen", BASELINE_FROZEN_ARTIFACT),
                            ("water", BASELINE_WATER_ARTIFACT)):
        _verify_saved_pin(baseline[focus]["metadata"], expected)
        _validate_control_path(baseline[focus], focus=focus,
                               source={"commit": BASELINE_CONTROL_COMMIT, "tree": BASELINE_CONTROL_TREE},
                               engine_sha=engine_sha, runtime_sha=runtimes["C"]["binary_sha256"],
                               repository=Path(prepared["repository"]))
        artifact_root = Path(baseline[focus]["extracted"]["path"]).resolve()
        raw_logs = validate_raw_control_outcomes(artifact_root, artifact_summary_path(artifact_root), focus=focus)
        require(raw_logs == baseline.get("raw_readers", {}).get("independent_process_log_verification", {}).get(focus),
                f"Prepared CC82 {focus} raw process/log evidence changed")
    baseline_reader = prepared.get("baseline_control_reader", {})
    baseline_reader_path = Path(baseline_reader.get("checkout", {}).get("path", "")).resolve()
    baseline_reader_identity = source_snapshot(baseline_reader_path)
    require(baseline_reader_identity["commit"] == BASELINE_CONTROL_COMMIT
            and baseline_reader_identity["tree"] == BASELINE_CONTROL_TREE,
            "Independent raw reader checkout is not detached at exact CC82")
    require(verify_lfs_worktree(baseline_reader_path) == baseline_reader["checkout"].get("lfs"),
            "Independent raw reader checkout lost its materialized LFS dependencies")
    baseline_runtime_path = Path(baseline_reader.get("runtime_path", "")).resolve()
    baseline_runtime = inspect_runtime_folder(baseline_runtime_path)
    binding_path = baseline_runtime_path / REUSE_FILE
    require(sha256_file(binding_path) == baseline_reader.get("runtime_binding_sha256")
            and baseline_runtime["manifest_sha256"] == baseline_reader.get("runtime_manifest_sha256")
            and baseline_runtime["binary_sha256"] == baseline_reader.get("runtime_binary_sha256"),
            "Independent CC82 raw reader runtime changed")
    for focus in ("frozen", "water"):
        artifact_root = Path(baseline[focus]["extracted"]["path"]).resolve()
        replay = verify_archived_control_summary(baseline_reader_path, artifact_summary_path(artifact_root),
                                                 baseline_runtime_path, engine, focus)
        require(replay == baseline_reader.get("independent_reader", {}).get(focus),
                f"CC82 {focus} exact-source raw-reader replay changed since preparation")
    _verify_saved_pin(prepared.get("runtime_archive", {}).get("metadata", {}), RUNTIME_ARTIFACT)
    driver = driver_snapshot(driver_root)
    request = {
        "schema": REQUEST_SCHEMA,
        "state": "sealed",
        "sealed_at_utc": datetime.now(timezone.utc).isoformat(),
        "candidate_commit": prepared["candidate_commit"],
        "candidate_tree": prepared["candidate_tree"],
        "cases": cases,
        "registration": {"path": str(REGISTRATION_PATH.resolve()), "sha256": sha256_file(REGISTRATION_PATH),
                         "order": data["order"], "registered_cases": data["cases"]},
        "application_checkouts": checkouts,
        "baseline_control_reader": baseline_reader,
        "measurement_driver": driver,
        "runtime_paths": {role: str(runtime_paths[role]) for role in ("M", "P", "C")},
        "runtime_identities": {role: {"manifest_sha256": runtimes[role]["manifest_sha256"],
                                       "binary_sha256": runtimes[role]["binary_sha256"],
                                       "binary_bytes": runtimes[role]["binary_bytes"],
                                       "dependency_sha256": runtimes[role]["dependency_sha256"],
                                       "source_commit": runtimes[role]["manifest"]["source_commit"],
                                       "source_tree": runtimes[role]["manifest"]["source_tree"],
                                       "toolchain": {key: runtimes[role]["manifest"].get(key) for key in
                                                     ("godot_cpp_commit", "godot_cpp_library_sha256", "godot_cpp_dependency_sha256", "compiler_version")}}
                              for role in ("M", "P", "C")},
        "engine": prepared["engine"],
        "runtime_c_reuse": prepared["runtime_c_reuse"],
        "baseline_controls": baseline,
        "candidate_controls": candidate_gates,
        "source_evidence": {"runtime_artifact": prepared["runtime_archive"],
                            "original_cc82_controls": baseline,
                            "candidate_exact_controls_required": True},
        "raw_readers": {name: driver["files_sha256"]["tools/pubpres_mainline/" + name]
                         for name in ("measurement_observer.py", "measurement_registered_renderer.py",
                                      "measurement_custody.py", "replay_measurement.py", "run_performance.py")
                         if "tools/pubpres_mainline/" + name in driver["files_sha256"]},
        "execution": {"application_tests_run": False, "workflow_dispatched": False,
                      "next_step": "Independent root review of this sealed request before any expensive comparison."},
        "status": "sealed inputs only; no measurement campaign has run",
    }
    request["portable_binding_sha256"] = portable_request_digest(request)
    request["request_sha256"] = request_digest(request)
    target = (output.resolve() if output else prepared_path.parent / REQUEST_NAME)
    require(not target.exists(), f"Preserve existing request; refusing to overwrite {target}")
    write_json(target, request)
    return target


def validate_acquisition(path: Path | str, roots: Mapping[str, Path], runtimes: Mapping[str, Path],
                         engine: Path, candidate: str, *, driver_root: Path = ROOT) -> dict[str, Any]:
    """Validate a sealed request before any expensive campaign process starts.

    ``roots`` and ``runtimes`` are M/P/C dictionaries from the runner.  The
    returned manifest keeps application identities separate from driver identity.
    """
    request_path = Path(path).resolve()
    request = validate_request_file(request_path)
    require(request.get("execution", {}).get("application_tests_run") is False
            and request.get("execution", {}).get("workflow_dispatched") is False,
            "Acquisition request cannot claim tests or workflow dispatch already ran")
    require(candidate == request.get("candidate_commit"), "Requested comparison candidate differs from the sealed request")
    data = registration()
    require(set(roots) == {"M", "P", "C"} and set(runtimes) == {"M", "P", "C"},
            "Runner requires explicit M/P/C application checkouts and runtimes")
    expected_commits = {"M": data["accepted_main"], "P": data["owner_reference"], "C": candidate}
    source_roots = validate_checkout_set({role: {"path": str(Path(roots[role]).resolve()),
                                                  "tree": request.get("application_checkouts", {}).get(role, {}).get("tree"),
                                                  "lfs": request.get("application_checkouts", {}).get(role, {}).get("lfs")}
                                           for role in ("M", "P", "C")}, expected_commits)
    for role in ("M", "P", "C"):
        sealed = request.get("application_checkouts", {}).get(role, {})
        require(source_roots[role]["path"] == sealed.get("path") and source_roots[role]["tree"] == sealed.get("tree"),
                f"Runner {role} application checkout differs from the sealed request")
    sealed_runtime_paths = request.get("runtime_paths", {})
    runtime_identities = request.get("runtime_identities", {})
    runtime_result = {}
    for role in ("M", "P", "C"):
        folder = Path(runtimes[role]).resolve()
        require(str(folder) == sealed_runtime_paths.get(role), f"Runner {role} runtime folder differs from the sealed request")
        observed = inspect_runtime_folder(folder)
        sealed = runtime_identities.get(role, {})
        require(observed["manifest_sha256"] == sealed.get("manifest_sha256")
                and observed["binary_sha256"] == sealed.get("binary_sha256")
                and observed["binary_bytes"] == sealed.get("binary_bytes")
                and observed["dependency_sha256"] == sealed.get("dependency_sha256"),
                f"Runner {role} runtime bytes differ from the sealed request")
        runtime_result[role] = observed
    require(Path(engine).resolve() == Path(request["engine"]["path"]).resolve()
            and Path(engine).is_file() and sha256_file(Path(engine)) == request["engine"]["sha256"],
            "Runner Godot engine differs from the sealed request")
    baseline = request.get("baseline_controls", {})
    require(baseline.get("source_commit") == BASELINE_CONTROL_COMMIT
            and baseline.get("source_tree") == BASELINE_CONTROL_TREE,
            "Original CC82 frozen/Water controls are missing or mislabeled")
    c_app = source_roots["C"]
    c_binary = runtime_result["C"]["binary_sha256"]
    engine_sha = request.get("engine", {}).get("sha256", "")
    for focus, pin in (("frozen", BASELINE_FROZEN_ARTIFACT), ("water", BASELINE_WATER_ARTIFACT)):
        baseline_entry = baseline.get(focus, {})
        _verify_saved_pin(baseline_entry.get("metadata", {}), pin)
        _validate_control_path(baseline_entry, focus=focus,
                               source={"commit": BASELINE_CONTROL_COMMIT, "tree": BASELINE_CONTROL_TREE},
                               engine_sha=engine_sha, runtime_sha=c_binary,
                               repository=Path(roots["C"]))
        baseline_root = Path(baseline_entry.get("extracted", {}).get("path", "")).resolve()
        raw_logs = validate_raw_control_outcomes(baseline_root, artifact_summary_path(baseline_root), focus=focus)
        require(raw_logs == baseline.get("raw_readers", {}).get("independent_process_log_verification", {}).get(focus),
                f"Sealed CC82 {focus} raw process/log evidence changed")
    baseline_reader = request.get("baseline_control_reader", {})
    baseline_reader_root = Path(baseline_reader.get("checkout", {}).get("path", "")).resolve()
    baseline_identity = source_snapshot(baseline_reader_root)
    require(baseline_identity["commit"] == BASELINE_CONTROL_COMMIT
            and baseline_identity["tree"] == BASELINE_CONTROL_TREE
            and verify_lfs_worktree(baseline_reader_root) == baseline_reader.get("checkout", {}).get("lfs"),
            "Independent CC82 raw reader checkout differs from its sealed source/LFS identity")
    baseline_runtime_path = Path(baseline_reader.get("runtime_path", "")).resolve()
    baseline_runtime = inspect_runtime_folder(baseline_runtime_path)
    baseline_binding_path = baseline_runtime_path / REUSE_FILE
    require(sha256_file(baseline_binding_path) == baseline_reader.get("runtime_binding_sha256")
            and baseline_runtime["manifest_sha256"] == baseline_reader.get("runtime_manifest_sha256")
            and baseline_runtime["binary_sha256"] == baseline_reader.get("runtime_binary_sha256"),
            "Independent CC82 raw reader runtime differs from its sealed identity")
    for focus in ("frozen", "water"):
        baseline_root = Path(baseline[focus]["extracted"]["path"]).resolve()
        raw_reader = verify_archived_control_summary(baseline_reader_root, artifact_summary_path(baseline_root),
                                                     baseline_runtime_path, Path(engine), focus)
        require(raw_reader == baseline_reader.get("independent_reader", {}).get(focus),
                f"Sealed CC82 {focus} independent raw reader replay changed")
    runtime_artifact = request.get("source_evidence", {}).get("runtime_artifact", {})
    _verify_saved_pin(runtime_artifact.get("metadata", {}), RUNTIME_ARTIFACT)
    candidate_controls = request.get("candidate_controls", {})
    require(candidate_controls.get("mode") == "exact-source-controls",
            "Native-input compatibility cannot substitute for candidate application gates")
    for focus in ("frozen", "water"):
        entry = candidate_controls.get(focus, {})
        summary_path = Path(entry.get("summary_path", "")).resolve()
        require(summary_path.is_file() and sha256_file(summary_path) == entry.get("summary_sha256"),
                f"Sealed candidate {focus} source gate changed")
        _validate_control_path(entry, focus=focus, source=c_app, engine_sha=engine_sha,
                               runtime_sha=c_binary, repository=Path(roots["C"]))
        artifact_root = Path(entry.get("artifact_root", "")).resolve()
        raw_logs = validate_raw_control_outcomes(artifact_root, summary_path, focus=focus)
        require(raw_logs == entry.get("raw_process_log_reader"),
                f"Sealed candidate {focus} raw process/log evidence changed")
        raw_reader = verify_archived_control_summary(Path(roots["C"]), summary_path,
                                                     Path(runtimes["C"]), Path(engine), focus)
        require(raw_reader == entry.get("raw_reader"),
                f"Sealed candidate {focus} independent source reader changed")
        if candidate != BASELINE_CONTROL_COMMIT:
            artifact = entry.get("artifact")
            require(isinstance(artifact, dict), f"Candidate {focus} gate lacks artifact custody")
            _verify_saved_pin(artifact)
            require(artifact["pin"].get("head_sha") == candidate
                    and artifact["pin"].get("focus") == focus,
                    f"Candidate {focus} artifact does not bind the requested source")
    c_binding_path = Path(runtimes["C"]).resolve() / REUSE_FILE
    require(c_binding_path.is_file(), "C runtime omits the explicit native-input reuse binding")
    c_binding = read_json(c_binding_path)
    sealed_reuse = request.get("runtime_c_reuse", {})
    require(Path(sealed_reuse.get("path", "")).resolve() == c_binding_path
            and sha256_file(c_binding_path) == sealed_reuse.get("sha256")
            and c_binding == sealed_reuse.get("record"),
            "C native-input reuse binding differs from the sealed request")
    baseline_fingerprint = lambda value: {
        key: value.get(key) for key in ("original_build", "platform", "binary_sha256", "build_inputs_sha256",
                                        "dependency_builder_commit")
    }
    for focus in ("frozen", "water"):
        baseline_record = read_json(Path(baseline[focus]["summary"]["path"]))["native"]["native_input_reuse"]["record"]
        require(baseline_fingerprint(baseline_record) == baseline_fingerprint(c_binding),
                "Candidate runtime is not input-compatible with the original CC82 native build")
        candidate_path = Path(candidate_controls[focus]["summary_path"])
        current = read_json(candidate_path)["native"]["native_input_reuse"]
        require(current.get("record") == c_binding
                and current.get("sha256") == sha256_file(c_binding_path),
                f"Candidate {focus} application gate does not use its sealed native runtime binding")
    current_driver = driver_snapshot(driver_root)
    sealed_driver = request.get("measurement_driver", {})
    require(current_driver["commit"] == sealed_driver.get("commit")
            and current_driver["tree"] == sealed_driver.get("tree")
            and current_driver["path"] == sealed_driver.get("path")
            and current_driver["files_sha256"] == sealed_driver.get("files_sha256"),
            "Measurement driver differs from the separately sealed driver identity")
    require(request.get("registration", {}).get("sha256") == sha256_file(REGISTRATION_PATH),
            "Registered workload definition changed after the request was sealed")
    require(request.get("portable_binding_sha256") == portable_request_digest(request),
            "Sealed request portable source/evidence binding differs")
    # GitHub's short-lived token is needed only while authenticating pinned
    # source/artifact metadata. Do not let the graphical application inherit it.
    os.environ.pop("GH_TOKEN", None)
    os.environ.pop("GITHUB_TOKEN", None)
    return {"schema": REQUEST_SCHEMA, "request_path": str(request_path),
            "request_sha256": request["request_sha256"], "candidate_commit": candidate,
            "candidate_tree": source_roots["C"]["tree"], "cases": request["cases"],
            "application_checkouts": source_roots, "measurement_driver": current_driver,
            "runtimes": {role: {"path": str(Path(runtimes[role]).resolve()),
                                "manifest_sha256": runtime_result[role]["manifest_sha256"],
                                "binary_sha256": runtime_result[role]["binary_sha256"]}
                         for role in ("M", "P", "C")},
            "baseline_controls": baseline, "candidate_controls": candidate_controls,
            "engine": request["engine"],
            "scope": "Sealed source/runtime/control inputs only. No application test or workflow dispatch is initiated."}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    intent = commands.add_parser("intent", help="Validate the source-owned seal-only measurement request")
    intent.add_argument("--intent", type=Path, default=INTENT_PATH)
    intent.add_argument("--repository", type=Path, default=ROOT)
    preflight = commands.add_parser("preflight", help="Validate the sealed intent and producing jobs before engine acquisition")
    preflight.add_argument("--intent", type=Path, default=INTENT_PATH)
    preflight.add_argument("--repository", type=Path, default=ROOT)
    engine = commands.add_parser("engine", help="Acquire the exact official Windows Godot executable")
    engine.add_argument("--output", type=Path, required=True)
    prepare = commands.add_parser("prepare", help="Download fixed evidence and create detached application checkouts; run no tests")
    prepare.add_argument("--repository", type=Path, default=ROOT)
    prepare.add_argument("--workspace", type=Path, required=True)
    prepare.add_argument("--candidate-commit", required=True)
    prepare.add_argument("--engine", type=Path, required=True)
    prepare.add_argument("--candidate-frozen-run", type=int)
    prepare.add_argument("--candidate-frozen-artifact", type=int)
    prepare.add_argument("--candidate-water-run", type=int)
    prepare.add_argument("--candidate-water-artifact", type=int)
    prepare.add_argument("--intent", type=Path,
                         help="Optional source-owned intent whose candidate-specific gate pins must match acquisition")
    prepare.add_argument("--resume-existing", action="store_true",
                         help="Reuse only the incomplete acquisition workspace with already verified inputs")
    seal = commands.add_parser("seal", help="Seal a case selection after source, runtime and exact-candidate gates validate")
    seal.add_argument("--prepared", type=Path, required=True)
    seal.add_argument("--case", action="append", required=True, choices=registration()["cases"])
    seal.add_argument("--output", type=Path)
    args = parser.parse_args(argv)
    try:
        if args.command == "intent":
            result = validate_intent(args.intent, repository=args.repository)
            print(json.dumps(result, sort_keys=True))
            return 0
        if args.command == "preflight":
            result = validate_intent_preflight(args.intent, repository=args.repository)
        elif args.command == "engine":
            result = acquire_engine(args.output)
        elif args.command == "prepare":
            gate_expectations = None
            frozen_run, frozen_artifact = args.candidate_frozen_run, args.candidate_frozen_artifact
            water_run, water_artifact = args.candidate_water_run, args.candidate_water_artifact
            if args.intent is not None:
                source_intent = validate_intent(args.intent, repository=args.repository)
                require(source_intent["candidate_commit"] == args.candidate_commit,
                        "Prepare candidate differs from the source-owned intent")
                candidate_gates = source_intent["candidate_controls"]
                if candidate_gates["mode"] == "exact-source-controls":
                    gate_expectations = candidate_gates
                    frozen_run, frozen_artifact = candidate_gates["frozen"]["run_id"], candidate_gates["frozen"]["artifact_id"]
                    water_run, water_artifact = candidate_gates["water"]["run_id"], candidate_gates["water"]["artifact_id"]
            result = prepare_workspace(args.repository, args.workspace, args.candidate_commit, args.engine,
                                       candidate_frozen_run=frozen_run,
                                       candidate_frozen_artifact=frozen_artifact,
                                       candidate_water_run=water_run,
                                       candidate_water_artifact=water_artifact,
                                       candidate_gate_expectations=gate_expectations,
                                       resume_existing=args.resume_existing)
        else:
            result = seal_request(args.prepared, args.case, args.output)
    except InputError as error:
        print(f"measurement inputs refused: {error}", file=sys.stderr)
        return 2
    if isinstance(result, Path):
        print(json.dumps({"path": str(result), "sha256": sha256_file(result),
                          "next": "the approved source intent and exact acquisition are sealed; the workflow may start its registered comparison"}, sort_keys=True))
    else:
        print(json.dumps(result, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
