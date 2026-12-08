#!/usr/bin/env python3
"""Build and authenticate G/N Windows diagnostics against one pinned dependency.

The Actions observer source is deliberately distinct from both compiled source
checkouts. These artifacts never supply same-head publication provenance.
"""
from __future__ import annotations

import argparse
from contextlib import contextmanager
import functools
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time
import zipfile

import run_megatransect_native_abba as original

ROOT = original.ROOT
BASE = original.BASE
CANDIDATE = original.CANDIDATE
SOURCES = {"G": BASE, "N": CANDIDATE}
TREES = {"G": original.BASE_TREE, "N": "93d62fc4cb7436d8690ed5b91daaa82dd3882b71"}
WORKFLOW = ".github/workflows/admission-003-matched-windows-native.yml"
BRANCH = "codex/admission-003-completion-003-matched-windows"
JOB_NAME = "matched Windows native producer"
JOB_KEY = "matched-native-build"
SCHEMA = "cybersand.matched-windows-native-pair.v1"
GODOT_CPP = "101ae38034304346a46ea9ea84ae156d3e860496"
LLVM_ARCHIVE = "cee8d2ce3da5145ce4dc882e70d0b0719a783d53a99752c60948fc0659975a65"
STATIC = "libgodot-cpp.windows.template_debug.x86_64.a"
DLL = original.native_runtime.NAMES["windows"]
HELPERS = (
    "tools/build_pinned_godot_cpp.sh", "tools/build_native_extension_windows.sh",
    "tools/ci/run_timed_command.py", "tools/ci/native_candidate_identity.py",
    "tools/rapier_production/native_runtime.py", "tools/cumulative_runtime_preflight/custody.py",
    "tools/requirements-build.txt", "godot/tests/support/ci_execution_policy.json",
)
require, save = original.require, original.save
_METADATA_DEADLINE = None


def metadata_remaining():
    if _METADATA_DEADLINE is None:
        return None
    remaining = _METADATA_DEADLINE - time.monotonic()
    require(remaining > 0, "New matched metadata exhausted its shared allowance")
    return remaining


@contextmanager
def metadata_budget(seconds, label):
    """Bound new read-only observations; never enclose a compiler or app owner."""
    global _METADATA_DEADLINE
    previous, original_run = _METADATA_DEADLINE, subprocess.run
    started = time.monotonic()
    deadline = started + seconds
    _METADATA_DEADLINE = deadline if previous is None else min(previous, deadline)
    status = "failed"
    def run(command, *arguments, **kwargs):
        require(isinstance(command, (list, tuple)) and command and str(command[0]) == "git"
                and not kwargs.get("shell"), "Only synchronous Git inside new metadata budget")
        remaining = metadata_remaining()
        requested = kwargs.get("timeout")
        kwargs["timeout"] = remaining if requested is None else min(requested, remaining)
        result = original_run(command, *arguments, **kwargs)
        metadata_remaining()
        return result
    subprocess.run = run
    try:
        yield
        metadata_remaining()
        status = "passed"
    finally:
        subprocess.run = original_run
        _METADATA_DEADLINE = previous
        print(json.dumps({"matched_metadata_budget": label, "allowance_seconds": seconds,
                          "elapsed_seconds": time.monotonic() - started, "status": status}), flush=True)


def observation(seconds, label):
    def decorate(function):
        @functools.wraps(function)
        def observed(*args, **kwargs):
            with metadata_budget(seconds, label):
                return function(*args, **kwargs)
        return observed
    return decorate


def sha(path):
    metadata_remaining()
    digest = hashlib.sha256()
    with Path(path).open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            metadata_remaining()
            digest.update(block)
    metadata_remaining()
    return digest.hexdigest()


def git(root, *arguments):
    return subprocess.check_output(["git", "-C", str(root), *arguments], timeout=180).decode().strip()


def source(root, expected):
    require(git(root, "rev-parse", "HEAD") == expected, "Actual compiled checkout changed")
    tree = git(root, "rev-parse", "HEAD^{tree}")
    git(root, "diff", "--exit-code", "HEAD", "--", *original.coverage.SOURCE_SCOPES,
        ":!godot/.godot", *[":!" + p for p in original.coverage.RUNTIME_PATHS])
    require(not original.coverage.untracked_source(root), "Untracked source in actual compiled checkout")
    return {"commit": expected, "tree": tree, "native_inputs": original.custody.current(root)}


def provider(expected):
    require(os.environ.get("GITHUB_SHA") == expected, "Observer GITHUB_SHA must remain actual")
    require(os.environ.get("GITHUB_JOB") == JOB_KEY, "Actual matched producer job")
    require(os.environ.get("GITHUB_REPOSITORY") == "techrote/cybersand"
            and os.environ.get("GITHUB_REF_NAME") == BRANCH, "Exact isolated producer route")
    require(os.environ.get("GITHUB_EVENT_NAME") in ("push", "workflow_dispatch"), "Producer event")
    return {"observer_source": expected, "observer_tree": git(ROOT, "rev-parse", "HEAD^{tree}"),
            "run_id": int(os.environ["GITHUB_RUN_ID"]), "attempt": int(os.environ["GITHUB_RUN_ATTEMPT"]),
            "job_key": JOB_KEY, "job_name": JOB_NAME, "workflow": WORKFLOW,
            "branch": BRANCH, "event": os.environ["GITHUB_EVENT_NAME"],
            "compiled_sources_are_distinct_from_workflow_head": True}


def dependency_identity():
    root = Path(os.environ["GODOT_CPP_ROOT"]).resolve()
    require(git(root, "rev-parse", "HEAD") == GODOT_CPP, "Pinned dependency checkout")
    git(root, "diff", "--exit-code", "HEAD")
    library = root / "bin" / STATIC
    headers = {}
    for directory in ("include", "gen/include", "gdextension"):
        paths = sorted(p for p in (root / directory).rglob("*") if p.is_file())
        require(paths, "Missing built dependency header scope")
        for path in paths:
            require(not path.is_symlink(), "Linked generated dependency input")
            headers[path.relative_to(root).as_posix()] = sha(path)
    compiler = Path(os.environ["WINDOWS_CXX"]).resolve()
    return {"godot_cpp_commit": GODOT_CPP, "library_sha256": sha(library),
            "library_bytes": library.stat().st_size, "header_inputs": headers,
            "compiler_sha256": sha(compiler), "llvm_archive_sha256": LLVM_ARCHIVE}


def read_state(out, expected):
    state = json.loads((out / "producer-state.json").read_text())
    require(state["provider"] == provider(expected), "Producer source/run/attempt changed")
    require(source(ROOT, expected) == state["observer"], "Observer bytes changed")
    for arm in SOURCES:
        root = Path(state["roots"][arm])
        require(source(root, SOURCES[arm]) == state["sources"][arm], "Compiled source/input drift")
    return state


@observation(300, "prepare-sources")
def prepare_sources(args):
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    observed = source(ROOT, args.expected_source)
    roots, sources = {}, {}
    for arm, commit in SOURCES.items():
        root = Path(os.environ["RUNNER_TEMP"]) / ("matched-windows-source-" + arm)
        require(not root.exists(), "Actual source checkout must be fresh")
        git(ROOT, "worktree", "add", "--detach", str(root), commit)
        roots[arm], sources[arm] = str(root), source(root, commit)
        require(sources[arm]["tree"] == TREES[arm], "Exact compiled source tree")
        require(all(sha(root / p) == sha(ROOT / p) for p in HELPERS), "Original helper bytes changed")
    require(not git(ROOT, "diff", "--name-only", BASE, CANDIDATE, "--", "godot", "materials", "third_party"),
            "Original application/history/configuration must be identical")
    delta = set(git(ROOT, "diff", "--name-only", BASE, CANDIDATE, "--", "native/include", "native/src", "godot/native_extension").splitlines())
    require(delta == set(original.WORLD_INPUTS), "Only reviewed World/Wave compiled changes")
    require(all(sha(Path(roots["N"]) / p) == h for p, h in original.WORLD_INPUTS.items()), "Reviewed candidate native bytes")
    state = {"provider": provider(args.expected_source), "observer": observed, "roots": roots,
             "sources": sources, "helper_sha256": {p: sha(ROOT / p) for p in HELPERS}}
    save(out / "producer-state.json", state)


def original_command(root, command, label, directory, policy):
    # The unmodified source-local owner keeps the original command clock,
    # process-tree retirement, source identity and raw compiler output.
    subprocess.run([sys.executable, str(root / "tools/ci/run_timed_command.py"),
                    "--policy-key", policy, "--label", label, "--output-dir", str(directory),
                    "--", *map(str, command)], cwd=root, check=True)
    with metadata_budget(30, "readback-" + label):
        process = json.loads((directory / "receipt.json").read_text())
        require(process.get("status") == "passed" and process.get("returncode") == 0
                and process.get("natural_completion") is True and process.get("timed_out") is False
                and process.get("complete") is True, "Original owned command did not complete")
        require(process["source"]["commit"] == git(root, "rev-parse", "HEAD")
                and process["source"]["run_id"] == os.environ["GITHUB_RUN_ID"]
                and process["source"]["job"] == JOB_KEY
                and process["log_sha256"] == sha(directory / "command.log"), "Actual command/source/provider/log join")
    return process


def build_dependency(args):
    out = args.output.resolve()
    with metadata_budget(60, "dependency-before"):
        state = read_state(out, args.expected_source)
    root = Path(state["roots"]["G"])
    (out / "shared").mkdir()
    original_command(root, [root / "tools/build_pinned_godot_cpp.sh", "windows"],
                     "matched-godot-cpp-windows", out / "shared/dependency-build", "native_compile_seconds")
    with metadata_budget(60, "dependency-after"):
        identity = dependency_identity()
        library = Path(os.environ["GODOT_CPP_ROOT"]) / "bin" / STATIC
        shutil.copy2(library, out / "shared" / STATIC)
        require(sha(out / "shared" / STATIC) == identity["library_sha256"], "Retained shared archive differs")
        # Build helpers consume this same file; no second SCons build is invoked.
        library.chmod(0o444)
        state["shared_dependency"] = identity
        save(out / "shared/dependency-identity.json", identity)
        require(read_state(out, args.expected_source)["sources"] == state["sources"], "Source changed during dependency build")
        save(out / "producer-state.json", state)


def metadata(args):
    out = args.output.resolve()
    state = read_state(out, args.expected_source)
    root, arm_out = Path(state["roots"][args.arm]), out / args.arm
    require(dependency_identity() == state["shared_dependency"], "Shared archive/compiler/headers changed")
    require(sha(out / "shared" / STATIC) == state["shared_dependency"]["library_sha256"], "Retained archive changed")
    def cli(path, *arguments):
        subprocess.run([sys.executable, str(root / path), *map(str, arguments)], cwd=root, check=True)
    if args.phase == "before":
        cli("tools/cumulative_runtime_preflight/custody.py", "capture", "--output", arm_out / "input-before.json")
    else:
        toolchain = {"compiler": subprocess.check_output([os.environ["WINDOWS_CXX"], "--version"], text=True),
                     "godot_cpp_commit": GODOT_CPP, "scons": "4.10.1", "platform": "windows", "toolchain_drift": False,
                     "godot_cpp_library_sha256": state["shared_dependency"]["library_sha256"],
                     "windows_toolchain_archive_sha256": LLVM_ARCHIVE}
        save(arm_out / "toolchain.json", toolchain)
        cli("tools/rapier_production/native_runtime.py", "--create", "--manifest", arm_out / "native-candidate.json",
            "--library", arm_out / DLL, "--platform", "windows", "--toolchain", arm_out / "toolchain.json")
        cli("tools/rapier_production/native_runtime.py", "--manifest", arm_out / "native-candidate.json", "--platform", "windows")
        cli("tools/cumulative_runtime_preflight/custody.py", "seal", "--record", arm_out / "input-before.json",
            "--manifest", arm_out / "native-candidate.json", "--platform", "windows", "--output", arm_out / "native-input-custody.json")
        cli("tools/cumulative_runtime_preflight/custody.py", "verify", "--record", arm_out / "native-input-custody.json",
            "--manifest", arm_out / "native-candidate.json", "--platform", "windows")
        # These are original generic-candidate producer files. The source is
        # the actual checkout, never the outer observer's GITHUB_SHA.
        (arm_out / "source-sha.txt").write_text(SOURCES[args.arm] + "\n", encoding="utf-8")
        (arm_out / "toolchain.txt").write_text("godot_cpp_commit=" + GODOT_CPP + "\nllvm_mingw_sha256=" + LLVM_ARCHIVE
            + "\ngodot_cpp_library_sha256=" + toolchain["godot_cpp_library_sha256"] + "\n", encoding="utf-8")
        (arm_out / "runtime.sha256").write_text(sha(arm_out / DLL) + "  " + DLL + "\n", encoding="utf-8")
        cli("tools/ci/native_candidate_identity.py", arm_out, "--create")
        cli("tools/ci/native_candidate_identity.py", arm_out)
    save(arm_out / (args.phase + "-identity.json"), {"source": source(root, SOURCES[args.arm]),
         "shared_dependency": dependency_identity(), "provider": state["provider"]})


def build_arm(args):
    out = args.output.resolve()
    with metadata_budget(60, args.arm + "-outer-before"):
        state = read_state(out, args.expected_source)
    root, arm_out = Path(state["roots"][args.arm]), out / args.arm
    arm_out.mkdir()
    for phase in ("before", "after"):
        if phase == "after":
            os.environ["CYBERSAND_NATIVE_OUTPUT"] = str(arm_out / DLL)
            os.environ["GODOT_CPP_LIBRARY"] = str(Path(os.environ["GODOT_CPP_ROOT"]) / "bin" / STATIC)
            require(os.environ.get("CYBERSAND_NATIVE_BUILD_JOBS", "1") == "1", "Original fresh serial compiler path")
            original_command(root, [root / "tools/build_native_extension_windows.sh"], "extension-windows-" + args.arm,
                             arm_out / "extension-build", "native_compile_seconds")
        command = [sys.executable, str(Path(__file__).resolve()), "metadata", "--expected-source", args.expected_source,
                   "--output", str(out), "--arm", args.arm, "--phase", phase]
        original_command(root, command, "matched-input-" + phase, arm_out / ("metadata-" + phase), "operation_seconds")
    with metadata_budget(60, args.arm + "-outer-after"):
        require(dependency_identity() == state["shared_dependency"], "Same shared dependency after actual extension build")


def owned_receipt(path, source_commit, source_tree, provider_record, seconds):
    process = json.loads((path / "receipt.json").read_text())
    require(process.get("status") == "passed" and process.get("returncode") == 0
            and process.get("natural_completion") is True and process.get("timed_out") is False
            and process.get("complete") is True and process.get("timeout_seconds") == seconds,
            "Original build/metadata process refused")
    source_row = process["source"]
    require(source_row["commit"] == source_commit and source_row["tree"] == source_tree
            and str(source_row["run_id"]) == str(provider_record["run_id"])
            and str(source_row["run_attempt"]) == str(provider_record["attempt"])
            and source_row["job"] == JOB_KEY and source_row.get("tracked_delta_sha256") is None,
            "Compiled source and actual observer provider identity differ")
    require(process["log_sha256"] == sha(path / "command.log"), "Original command log changed")
    return process


def verify_payload(root, roots, expected, run_id, attempt):
    pair = json.loads((root / "pair.json").read_text())
    p = pair["provider"]
    require(pair.get("schema") == SCHEMA and pair.get("status") == "passed"
            and pair.get("accepted_runtime_publication") is False and pair.get("admission") is False,
            "Matched pair scope/status")
    require(pair.get("compiled_sources") == SOURCES and pair.get("compiled_trees") == TREES
            and expected not in SOURCES.values(), "Frozen independent compiled sources and trees")
    require(p["observer_source"] == expected and p["run_id"] == run_id and p["attempt"] == attempt
            and p["job_key"] == JOB_KEY and p["job_name"] == JOB_NAME and p["workflow"] == WORKFLOW
            and p["branch"] == BRANCH and p["event"] in ("push", "workflow_dispatch")
            and p["compiled_sources_are_distinct_from_workflow_head"] is True,
            "Truthful diagnostic provider/source join")
    require(p["observer_tree"] == git(ROOT, "rev-parse", expected + "^{tree}"), "Actual observer source tree")
    actual = {path.relative_to(root).as_posix(): {"sha256": sha(path), "bytes": path.stat().st_size}
              for path in root.rglob("*") if path.is_file() and path.relative_to(root).as_posix() != "pair.json"}
    require(actual == pair["members"], "Complete matched pair member hashes")
    shared = pair["shared_dependency"]
    require(shared["godot_cpp_commit"] == GODOT_CPP and shared["llvm_archive_sha256"] == LLVM_ARCHIVE
            and sha(root / "shared" / STATIC) == shared["library_sha256"]
            and (root / "shared" / STATIC).stat().st_size == shared["library_bytes"], "Actual shared static archive")
    owned_receipt(root / "shared/dependency-build", BASE, TREES["G"], p, 3600)
    report, manifests = {}, {}
    for arm in SOURCES:
        source_root = Path(roots[arm])
        directory = root / arm
        require(git(source_root, "rev-parse", "HEAD") == SOURCES[arm]
                and git(source_root, "rev-parse", "HEAD^{tree}") == TREES[arm], "Actual independent validation checkout")
        verified = original.native_runtime.verify(source_root, directory / "native-candidate.json", "windows")
        joined = original.custody.verify(source_root, directory / "native-input-custody.json", directory / "native-candidate.json", "windows")
        generic = original.native_runtime.native_candidate_identity.verify(source_root, directory)
        m = verified["manifest"]
        require(m["source_commit"] == SOURCES[arm] and m["source_tree"] == TREES[arm]
                and len(m["source_inputs"]) == 153 and joined["inputs"] == 163
                and m.get("accepted_runtime_publication") is False
                and generic["sha256"] == m["sha256"] and generic["source_inputs"] == m["source_inputs"],
                "Original153/full163 producer-created custody")
        captured = json.loads((directory / "input-before.json").read_text())
        sealed = json.loads((directory / "native-input-custody.json").read_text())
        require(captured == {key: sealed[key] for key in ("schema", "source_commit", "source_tree", "scopes", "inputs")},
                "Original pre-build complete input capture matches sealed native custody")
        require((directory / "source-sha.txt").read_text().strip() == SOURCES[arm]
                and (directory / "runtime.sha256").read_text() == m["sha256"] + "  " + DLL + "\n", "Original generic runtime files")
        expected_tools = "godot_cpp_commit=" + GODOT_CPP + "\nllvm_mingw_sha256=" + LLVM_ARCHIVE + "\ngodot_cpp_library_sha256=" + shared["library_sha256"] + "\n"
        require((directory / "toolchain.txt").read_text() == expected_tools
                and m["toolchain"]["godot_cpp_library_sha256"] == shared["library_sha256"], "Common pinned toolchain and actual archive")
        build = owned_receipt(directory / "extension-build", SOURCES[arm], TREES[arm], p, 3600)
        for phase in ("before", "after"):
            owned_receipt(directory / ("metadata-" + phase), SOURCES[arm], TREES[arm], p, 300)
            identity = json.loads((directory / (phase + "-identity.json")).read_text())
            require(identity["provider"] == p and identity["shared_dependency"] == shared
                    and identity["source"]["commit"] == SOURCES[arm] and identity["source"]["tree"] == TREES[arm]
                    and identity["source"]["native_inputs"] == captured,
                    "Same source/dependency before and after actual compilation")
        report[arm] = {"native": verified, "full_inputs": joined, "generic": generic, "build": build}
        manifests[arm] = m
    require(manifests["G"]["toolchain"] == manifests["N"]["toolchain"]
            and manifests["G"]["build_inputs"] == manifests["N"]["build_inputs"], "Entire pinned toolchain/build inputs match")
    require(set(manifests["G"]["source_inputs"]) == set(manifests["N"]["source_inputs"]), "Complete identical native population")
    delta = {key for key, value in manifests["G"]["source_inputs"].items() if manifests["N"]["source_inputs"][key] != value}
    require(delta == set(original.WORLD_INPUTS)
            and all(manifests["N"]["source_inputs"][key] == value for key, value in original.WORLD_INPUTS.items()),
            "Only two reviewed native source edits")
    return {"pair_sha256": sha(root / "pair.json"), "provider": p, "shared_dependency": shared, "runtime_custody": report}


@observation(300, "seal-pair")
def seal(args):
    out = args.output.resolve()
    state = read_state(out, args.expected_source)
    require(dependency_identity() == state["shared_dependency"], "Shared dependency changed at final seal")
    pair = {"schema": SCHEMA, "status": "passed", "provider": state["provider"], "compiled_sources": SOURCES,
            "compiled_trees": TREES, "shared_dependency": state["shared_dependency"],
            "accepted_runtime_publication": False, "admission": False,
            "scope": "Pinned G/N diagnostic builds against one unchanged dependency; neither is a same-head publication producer.",
            "members": {p.relative_to(out).as_posix(): {"sha256": sha(p), "bytes": p.stat().st_size}
                        for p in out.rglob("*") if p.is_file()}}
    save(out / "pair.json", pair)
    try:
        verify_payload(out, state["roots"], args.expected_source, state["provider"]["run_id"], state["provider"]["attempt"])
    except Exception as error:
        pair.update(status="failed", error=type(error).__name__ + ": " + str(error))
        save(out / "pair.json", pair)
        raise


def acquire(args):
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"status": "running", "source": args.expected_source, "platform": "windows", "admission": False}
    try:
        client = original.RetainedGitHub(os.environ.get("GITHUB_TOKEN", ""), out)
        endpoint = "/repos/techrote/cybersand"
        run = client.json(endpoint + f"/actions/runs/{args.candidate_run}/attempts/{args.candidate_attempt}")
        require(run["head_sha"] == args.expected_source and run["id"] == args.candidate_run
                and run["run_attempt"] == args.candidate_attempt and run["path"].split("@")[0] == WORKFLOW
                and run["head_branch"] == BRANCH and run["event"] in ("push", "workflow_dispatch"), "Exact matched observer run")
        jobs = original.pages(client, endpoint + f"/actions/runs/{args.candidate_run}/attempts/{args.candidate_attempt}/jobs", "jobs")
        matches = [j for j in jobs if j["name"] == JOB_NAME]
        require(len(matches) == 1, "Unique actual matched producer job")
        job = matches[0]
        require(job["head_sha"] == args.expected_source and job["run_attempt"] == args.candidate_attempt
                and job["status"] == "completed" and job["conclusion"] == "success", "Matched producer actually succeeded")
        artifact = client.json(endpoint + f"/actions/artifacts/{args.pair_artifact_id}")
        name = f"matched-native-windows-G-N-{args.candidate_run}-{args.candidate_attempt}"
        require(artifact["name"] == name and artifact["id"] == args.pair_artifact_id
                and artifact["workflow_run"]["id"] == args.candidate_run
                and artifact["workflow_run"]["head_sha"] == args.expected_source, "Exact same-run pair artifact")
        raw_log = client.request(endpoint + f"/actions/jobs/{job['id']}/logs", limit=16 * 1024 * 1024)
        log = raw_log.decode("utf-8-sig")
        require(name in log and str(artifact["id"]) in log and artifact["digest"].removeprefix("sha256:") in log,
                "Actual matched producer upload log")
        (out / "producer.log").write_bytes(raw_log)
        save(out / "provider.json", {"run": run, "jobs": jobs, "job": job, "artifact": artifact})
        row = {"artifact_id": artifact["id"], "name": name, "api_head_sha": args.expected_source,
               "artifact_digest": artifact["digest"]}
        receipts = original.download.download_artifacts(client, "techrote/cybersand", [row], out / "pair", run_id=str(args.candidate_run))
        report.update(status="passed", provider={"observer_source": args.expected_source, "run_id": args.candidate_run,
                      "attempt": args.candidate_attempt, "job_id": job["id"], "job_conclusion": job["conclusion"],
                      "event": run["event"], "branch": run["head_branch"], "workflow": run["path"].split("@")[0],
                      "whole_run_status": run["status"], "whole_run_conclusion": run["conclusion"]}, artifact=receipts[0],
                      producer_log_sha256=hashlib.sha256(raw_log).hexdigest())
    except Exception as error:
        report.update(status="failed", error=type(error).__name__ + ": " + str(error))
    finally:
        save(out / "acquisition.json", report)
    require(report["status"] == "passed", report.get("error", "Matched acquisition failed"))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode", choices=("prepare-sources", "dependency", "arm", "metadata", "seal"))
    p.add_argument("--expected-source", required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--arm", choices=SOURCES)
    p.add_argument("--phase", choices=("before", "after"))
    args = p.parse_args()
    require(re.fullmatch("[0-9a-f]{40}", args.expected_source) is not None, "Exact observer source")
    require(os.name == "posix" and sys.platform.startswith("linux"), "Original Linux cross-compiler process owner")
    require(os.environ.get("CYBERSAND_CI_WATCHDOG_SCALE") == "1"
            and not os.environ.get("CYBERSAND_ALLOW_TOOLCHAIN_DRIFT"), "Original clocks and strict pins")
    if args.mode in ("arm", "metadata"):
        require(args.arm in SOURCES, "Actual compiled arm")
    if args.mode == "metadata":
        require(args.phase is not None, "Metadata phase")
    {"prepare-sources": prepare_sources, "dependency": build_dependency, "arm": build_arm,
     "metadata": metadata, "seal": seal}[args.mode](args)


if __name__ == "__main__":
    main()
