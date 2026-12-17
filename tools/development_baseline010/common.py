#!/usr/bin/env python3
"""Exact input and file custody for the 010 development evaluator.

This is a candidate-build record. It neither changes retained production records
nor claims that the original SWARM scientific programme has passed again.
"""
from __future__ import annotations

import hashlib
import importlib.util
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
NAME = "DEVELOPMENT-RUNTIME.json"
SCHEMA = "cybersand-development-baseline010-runtime-v1"
BRANCH = "integration/cumulative-feature-reconciliation-009"
WORKFLOW = ".github/workflows/cumulative-development-baseline010.yml"
REQUEST = ".github/development-baseline010-request.json"
OWNER_BRANCH = "renaissance/owner-playthrough-refinement-001"
OWNER_MANUAL_BRANCHES = ("codex/admit-web", "codex/admit-wave", "codex/admit-assists", "codex/admit-drain", "codex/admit-tracks", "codex/admit-split", "codex/admit-tower", "codex/recover-air", "codex/m5-loaded-support", "codex/m5-tower-tie", "codex/workbench-sky-hud", "codex/boat-driver-phase", "codex/grey-area-recovery", "codex/m5-debris-sleep", "codex/m5-exact-settle", "codex/track-coupling-004", "codex/harbour-controls-004", "codex/m5-awake-dependencies", "codex/m5-sleep-load-001", "codex/m5-lever-holds-001")
OWNER_BRANCHES = (OWNER_BRANCH, "codex/admit-refinement", *OWNER_MANUAL_BRANCHES)
OWNER_WORKFLOW = ".github/workflows/owner-playthrough-refinement-001.yml"
OWNER_REQUEST = ".github/owner-playthrough-refinement-request.json"
SOURCE_DIRS = ("native/include", "native/src", "godot/native_extension",
               "native/experiments/terramechanics", "tools/objectshard_m5/native_debris",
               "native/experiments/gentek_swarm")
SUFFIXES = {".c", ".cc", ".cpp", ".cxx", ".h", ".hh", ".hpp", ".hxx", ".inc", ".inl", ".tpp"}
BUILD_FILES = (
    "tools/build_native_extension.sh", "tools/build_native_extension_windows.sh",
    "tools/build_pinned_godot_cpp.sh", "tools/toolchains/g++",
    "tools/ci/parallel_native_compile.py", "tools/requirements-build.txt",
    "third_party/native-toolchain.lock.json", "third_party/godot-cpp.lock.json",
    "tools/pubpres_playability_build/build_runtime.py",
    "tools/pubpres_playability_build/dependency_custody.py",
    "tools/pubpres_playability_build/process_owner.py",
    "tools/swarm45/runtime_custody.py", "tools/swarm45/prepare_build.sh",
    "tools/ci/native_candidate_identity.py",
    "tools/cumulative_runtime_preflight/custody.py", "tools/rapier_production/native_runtime.py",
    "tools/rapier_production/run_candidate_adversarial.py",
    "native/tests/test_workbench_authoring_patch.cpp",
    "native/tests/test_epoch_clear_certificate.cpp", "Makefile",
    "native/tests/test_object_shard_coordinator.cpp",
    "native/tests/test_object_shard_native_contact.cpp",
    "native/tests/test_object_shard_domain_cache.inc",
    "native/tests/test_object_shard_m5_dynamic.inc",
    "native/tests/test_object_shard_microfragment.inc",
    "native/tests/test_object_shard_microfragment_cover.inc",
    "native/tests/test_object_shard_microfragment_split.inc",
    "native/tests/test_object_shard_native_contact.inc",
    "native/tests/test_object_shard_native_debris.inc",
    "native/tests/test_object_shard_native_edit_with_micro.inc",
    "native/tests/test_object_shard_renaissance.inc",
    "native/tests/test_object_shard_zero_margin.inc",
    "tools/objectshard_m5/test_support_wake_graph.cpp",
    "tools/development_baseline010/build_runtime.py",
    "tools/development_baseline010/common.py",
)
EXTENSIONS = {"linux": "libcybersand_native.linux.x86_64.so", "windows": "cybersand_native.windows.x86_64.dll"}
CLI_PATHS = {"linux": "gentek_reciprocal", "windows": "gentek_reciprocal.exe"}


def require(value: object, message: str) -> None:
    if not value:
        raise ValueError(message)


def sha(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def canonical(data: bytes) -> str:
    return hashlib.sha256(data.replace(b"\r\n", b"\n")).hexdigest()


def write(path: Path, record: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(record, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")


def git(*args: str, root: Path = ROOT) -> str:
    return subprocess.check_output(["git", "-C", str(root), *args], text=True, timeout=180).strip()


def module(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    loaded = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(loaded)
    return loaded


def source(root: Path = ROOT) -> dict:
    commit, tree = git("rev-parse", "HEAD", root=root), git("rev-parse", "HEAD^{tree}", root=root)
    names = git("ls-tree", "-r", "--name-only", commit, "--", *SOURCE_DIRS, *BUILD_FILES, root=root).splitlines()
    names = sorted(name for name in names if Path(name).suffix in SUFFIXES or
                   Path(name).name == "Makefile.reciprocal" or name in BUILD_FILES)
    require(bool(names), "Missing compiled source inventory")
    actual = sorted(p.relative_to(root).as_posix() for directory in SOURCE_DIRS
                    for p in (root / directory).rglob("*") if p.is_file() and
                    (p.suffix in SUFFIXES or p.name == "Makefile.reciprocal"))
    expected = sorted(name for name in names if any(name.startswith(d + "/") for d in SOURCE_DIRS))
    require(actual == expected, "Compiled source population differs from the commit")
    inputs = {}
    for name in names:
        path = root / name
        require(path.is_file() and not path.is_symlink(), "Missing or symlinked build input: " + name)
        committed = subprocess.check_output(["git", "-C", str(root), "show", commit + ":" + name], timeout=180)
        require(canonical(path.read_bytes()) == canonical(committed), "Uncommitted build input: " + name)
        inputs[name] = canonical(committed)
    # Reuse the exact ordered definition used by Makefile.reciprocal. Its
    # historical branch/run checks are not called or modified here.
    custody = module("baseline010_definition", root / "tools/swarm45/runtime_custody.py")
    return {"source_commit": commit, "source_tree": tree, "compiled_inputs_sha256": inputs,
            "native_definition_sha256": custody.definition_hash(root),
            "native_definition_inputs_sha256": custody.definition_inputs(root)}


def context() -> dict:
    require(os.environ.get("GITHUB_REPOSITORY") == "techrote/cybersand", "Hosted repository custody absent")
    branch = os.environ.get("GITHUB_REF", "")
    # A separately authorised corrective candidate has its own real producer
    # identity. It cannot masquerade as the earlier cumulative campaign.
    allowed = {"refs/heads/" + BRANCH: WORKFLOW,
               **{"refs/heads/" + name: OWNER_WORKFLOW for name in OWNER_BRANCHES}}
    require(branch in allowed, "Build must use an explicitly registered evaluator branch")
    workflow = allowed[branch]
    require(os.environ.get("GITHUB_WORKFLOW_REF") == "techrote/cybersand/" + workflow + "@" + branch,
            "Unexpected source-bound producer workflow")
    require(os.environ.get("GITHUB_EVENT_NAME") in ("push", "workflow_dispatch"), "Unsupported build trigger")
    if branch.removeprefix("refs/heads/") in OWNER_MANUAL_BRANCHES:
        require(os.environ.get("GITHUB_EVENT_NAME") == "workflow_dispatch",
                "Integrated Web/Wave corrective producers require explicit manual dispatch")
    run, attempt = os.environ.get("GITHUB_RUN_ID", ""), os.environ.get("GITHUB_RUN_ATTEMPT", "")
    require(run.isdecimal() and attempt.isdecimal() and int(attempt) > 0, "Missing actual run/attempt")
    return {"repository": "techrote/cybersand", "branch": branch.removeprefix("refs/heads/"), "workflow": workflow,
            "run_id": run, "run_attempt": attempt,
            "url": "https://github.com/techrote/cybersand/actions/runs/" + run}


def request(root: Path = ROOT) -> dict:
    owner = os.environ.get("GITHUB_REF") in {"refs/heads/" + name for name in OWNER_BRANCHES}
    record = json.loads((root / (OWNER_REQUEST if owner else REQUEST)).read_text(encoding="utf-8"))
    mission = "OWNER-PLAYTHROUGH-REFINEMENT-001" if owner else "CUMULATIVE-DEVELOPMENT-BASELINE-010A"
    require(record.get("schema") == 1 and record.get("mission") == mission,
            "Invalid development-baseline request")
    if owner:
        require(record.get("mode") == "build", "Corrective evaluator currently requires a fresh pinned producer")
    require(record.get("mode") in ("disabled", "build", "reuse"), "Unknown delivery mode")
    if record["mode"] == "reuse":
        producer = record.get("producer", {})
        require(str(producer.get("run_id", "")).isdecimal() and int(producer["run_id"]) > 0 and
                str(producer.get("run_attempt", "")).isdecimal() and int(producer["run_attempt"]) > 0,
                "Reuse requires the actual producer run and attempt")
        require(re.fullmatch(r"[0-9a-f]{40}", str(producer.get("source_commit", ""))), "Reuse source SHA missing")
        require(set(producer.get("manifest_sha256", {})) == set(EXTENSIONS) and
                all(re.fullmatch(r"[0-9a-f]{64}", value) for value in producer["manifest_sha256"].values()),
                "Reuse requires both original runtime-manifest hashes")
    return record


def inventory(directory: Path) -> dict[str, str]:
    result = {}
    for path in sorted(directory.rglob("*")):
        require(not path.is_symlink(), "Symlinked runtime/package member")
        if path.is_file():
            result[path.relative_to(directory).as_posix()] = sha(path)
    return result


def verify_inventory(directory: Path, records: dict) -> None:
    require(isinstance(records, dict) and bool(records), "Missing immutable file inventory")
    for name, digest in records.items():
        pure = PurePosixPath(name)
        require(not pure.is_absolute() and pure.as_posix() == name and ".." not in pure.parts and
                "\\" not in name and ":" not in name and re.fullmatch(r"[0-9a-f]{64}", str(digest)), "Unsafe member")
        path = directory / name
        require(path.is_file() and not path.is_symlink() and sha(path) == digest, "Immutable file differs: " + name)


def verify_runtime(directory: Path, *, root: Path = ROOT, same_run: bool = True) -> dict:
    receipt = json.loads((directory / NAME).read_text(encoding="utf-8"))
    require(receipt.get("schema") == SCHEMA and receipt.get("status") == "PASS", "Invalid runtime producer receipt")
    current = source(root)
    # Application-only successors reuse actual build bytes and keep the original
    # producer SHA. Every compiled and build-driver input must still match.
    for key in ("compiled_inputs_sha256", "native_definition_sha256", "native_definition_inputs_sha256"):
        require(receipt.get(key) == current[key], "Runtime requires rebuild: " + key)
    require(receipt.get("platform") in EXTENSIONS, "Invalid platform")
    if same_run:
        consumer = context()
        requested = request(root)
        if requested["mode"] == "reuse":
            producer = requested["producer"]
            expected = dict(consumer, run_id=str(producer["run_id"]), run_attempt=str(producer["run_attempt"]),
                            url="https://github.com/techrote/cybersand/actions/runs/" + str(producer["run_id"]))
            require(receipt.get("build_context") == expected and receipt.get("source_commit") == producer["source_commit"] and
                    sha(directory / NAME) == producer["manifest_sha256"][receipt["platform"]],
                    "Reused runtime is not the explicitly authenticated producer")
        else:
            require(requested["mode"] == "build" and receipt.get("build_context") == consumer,
                    "Producer and consumer run/attempt differ")
    verify_inventory(directory, receipt["files_sha256"])
    native = json.loads((directory / "native/PUBPRES-RUNTIME.json").read_text(encoding="utf-8"))
    require(native.get("returncode") == 0 and not native.get("timed_out") and
            native.get("source_commit") == receipt["source_commit"] and
            native.get("source_tree") == receipt["source_tree"] and
            native.get("runtime_sha256") == receipt["native_sha256"] and
            not native.get("toolchain_drift_allowed"), "Native producer/source mismatch")
    require(sha(directory / "native" / EXTENSIONS[receipt["platform"]]) == receipt["native_sha256"], "Native bytes differ")
    require(sha(directory / "cli" / CLI_PATHS[receipt["platform"]]) == receipt["cli_sha256"], "CLI bytes differ")
    return receipt


def extract(archive: Path, destination: Path) -> None:
    require(not destination.exists(), "Extraction destination must be new")
    destination.mkdir(parents=True)
    seen = set()
    with zipfile.ZipFile(archive) as zipped:
        for item in zipped.infolist():
            pure = PurePosixPath(item.filename)
            require(not pure.is_absolute() and ".." not in pure.parts and "\\" not in item.filename and
                    ":" not in item.filename and not stat.S_ISLNK(item.external_attr >> 16), "Unsafe ZIP member")
            require(item.filename.casefold() not in seen, "Duplicate ZIP member")
            seen.add(item.filename.casefold())
            target = destination / pure
            if item.is_dir():
                target.mkdir(parents=True, exist_ok=True)
            else:
                target.parent.mkdir(parents=True, exist_ok=True)
                with zipped.open(item) as src, target.open("xb") as dst:
                    while data := src.read(1024 * 1024):
                        dst.write(data)
        require(zipped.testzip() is None, "ZIP CRC failure")
