#!/usr/bin/env python3
"""One fixed Linux native build: truthful observer and compiled-source identities.

The original capacity CLI runs at the actual workflow head. The original
builders and both original native provenance CLIs run at the separate, frozen
application checkout. This helper never changes GITHUB_* or writes a manifest
in an original native schema. It only binds their actual outputs.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import time

SOURCE = "fdeaa353aa019c051f385111dea1f028a7e89961"
TREE = "2b18586f759f61e62e3c5a30c4bfef1a2a7b0dd5"
BRANCH = "codex/admission-003-completion-003-emission-linux-producer"
WORKFLOW = ".github/workflows/admission-003-emission-linux-producer.yml"
HELPER = "tools/admission_003/completion_003/performance/linux_native_producer.py"
TEST = "tools/admission_003/completion_003/performance/test_linux_native_producer.py"
FRONTIER = {WORKFLOW, HELPER, TEST}
ORIGINAL_WORKFLOW = ".github/workflows/admission-003-completion-002.yml"
CAPACITY = "tools/ci/native_build_capacity.py"
NATIVE = "libcybersand_native.linux.x86_64.so"
RAPIER = "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"
RAPIER_SHA = "e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e"
SCHEMA = "cybersand.fixed-linux-native-producer.v1"


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


class Metadata:
    def __init__(self, seconds=180):
        self.deadline = time.monotonic() + seconds

    def remaining(self):
        value = self.deadline - time.monotonic()
        require(value > 0, "Shared metadata allowance expired")
        return value

    def git(self, root, *args):
        result = subprocess.run(
            ["git", "-C", str(root), *args], check=True, capture_output=True,
            timeout=min(30.0, self.remaining()))
        self.remaining()
        return result.stdout

    def read(self, path):
        self.remaining()
        require(path.is_file() and not path.is_symlink(), "Missing or linked input: " + str(path))
        data = path.read_bytes()
        self.remaining()
        return data


def validate_source_contract(observer, compiled, environment, changed):
    require(re.fullmatch(r"[a-f0-9]{40}", observer["source"] or "") is not None
            and re.fullmatch(r"[a-f0-9]{40}", observer["tree"] or "") is not None,
            "Malformed actual observer identity")
    require(compiled == {"source": SOURCE, "tree": TREE}, "Foreign compiled checkout")
    require(observer["source"] != SOURCE, "Observer must remain a distinct workflow source")
    require(environment.get("GITHUB_SHA") == observer["source"]
            and environment.get("GITHUB_REF") == "refs/heads/" + BRANCH
            and environment.get("GITHUB_EVENT_NAME") == "push"
            and environment.get("GITHUB_REPOSITORY") == "techrote/cybersand"
            and environment.get("GITHUB_JOB") == "linux-build",
            "Actual provider context differs from observer")
    require(all(re.fullmatch(r"[1-9][0-9]*", environment.get(key, "")) is not None
                for key in ("GITHUB_RUN_ID", "GITHUB_RUN_ATTEMPT")), "Invalid provider run/attempt")
    require(set(changed) == FRONTIER and len(changed) == len(FRONTIER),
            "Observer changes exceed the exact three-path frontier")


def validate_capacity(record, observer, environment, recomputed):
    source = record.get("source", {})
    require(record.get("schema") == "cybersand-native-build-capacity-v1"
            and record.get("target") == "linux"
            and record.get("maximum_admitted_jobs") == 4
            and source.get("commit") == observer["source"]
            and source.get("tree") == observer["tree"]
            and source.get("tracked_delta_sha256") is None
            and source.get("run_id") == environment["GITHUB_RUN_ID"]
            and source.get("run_attempt") == environment["GITHUB_RUN_ATTEMPT"]
            and source.get("job") == "linux-build",
            "Capacity observation is not from the true observer")
    require((record.get("selected_scons_jobs"), record.get("reason")) == recomputed,
            "Original capacity predicate does not reproduce its selection")


def validate_native_join(before, custody, manifest, manifest_sha, files):
    require(before.get("source_commit") == SOURCE and before.get("source_tree") == TREE,
            "Capture is not the fixed application")
    require(manifest.get("source_commit") == SOURCE and manifest.get("source_tree") == TREE
            and manifest.get("platform") == "linux"
            and manifest.get("artifact") == NATIVE
            and manifest.get("accepted_runtime_publication") is False,
            "Native producer manifest is foreign or claims publication")
    extras = {"platform", "native_manifest_sha256", "native_sha256", "accepted_runtime_publication"}
    require({k: v for k, v in custody.items() if k not in extras} == before,
            "Original complete native/build capture changed")
    require(custody.get("platform") == "linux"
            and custody.get("native_manifest_sha256") == manifest_sha
            and custody.get("native_sha256") == manifest.get("sha256")
            and custody.get("accepted_runtime_publication") is False,
            "Original custody/native manifest join failed")
    require(set(files) == {NATIVE, RAPIER}
            and files[NATIVE]["sha256"] == manifest.get("sha256")
            and files[NATIVE]["bytes"] == manifest.get("size")
            and files[RAPIER]["sha256"] == RAPIER_SHA,
            "Generic runtime bytes differ from original custody")
    require(isinstance(before.get("inputs"), dict) and before["inputs"]
            and isinstance(manifest.get("source_inputs"), dict) and manifest["source_inputs"],
            "Complete original input inventories are missing")


def source_record(observer_root, compiled_root, budget, environment):
    observer = {
        "source": budget.git(observer_root, "rev-parse", "HEAD").decode().strip(),
        "tree": budget.git(observer_root, "rev-parse", "HEAD^{tree}").decode().strip(),
    }
    compiled = {
        "source": budget.git(compiled_root, "rev-parse", "HEAD").decode().strip(),
        "tree": budget.git(compiled_root, "rev-parse", "HEAD^{tree}").decode().strip(),
    }
    budget.git(observer_root, "merge-base", "--is-ancestor", SOURCE, observer["source"])
    changed = budget.git(observer_root, "diff", "--name-only", SOURCE, observer["source"]).decode().splitlines()
    validate_source_contract(observer, compiled, environment, changed)
    budget.git(observer_root, "diff", "--exit-code", "HEAD", "--")
    require(not budget.git(observer_root, "ls-files", "--others", "--exclude-standard"),
            "Untracked observer file")
    require(not budget.git(compiled_root, "ls-files", "--others", "--exclude-standard"),
            "Untracked compiled checkout file")
    budget.git(compiled_root, "diff", "--exit-code", "HEAD", "--", ".",
               ":!godot/addons/cybersand_native/bin/" + NATIVE,
               ":!godot/addons/godot-rapier2d/bin/" + RAPIER)
    tracked = {}
    for path in sorted(FRONTIER):
        actual = budget.read(observer_root / path)
        expected = budget.git(observer_root, "show", observer["source"] + ":" + path)
        require(actual == expected, "Uncommitted observer file: " + path)
        tracked[path] = digest(actual)
    source_files = {}
    for path in (ORIGINAL_WORKFLOW, CAPACITY, "tools/ci/execution_telemetry.py",
                 "tools/ci/execution_policy.py", "godot/tests/support/ci_execution_policy.json"):
        original = budget.git(compiled_root, "show", SOURCE + ":" + path)
        require(budget.read(compiled_root / path) == original
                and budget.read(observer_root / path) == original,
                "Original capacity/recipe source differs between checkouts: " + path)
        source_files[path] = digest(original)
    return {
        "schema": SCHEMA, "observer": observer, "compiled": compiled,
        "provider": {k: environment[k] for k in (
            "GITHUB_SHA", "GITHUB_REF", "GITHUB_EVENT_NAME", "GITHUB_REPOSITORY",
            "GITHUB_RUN_ID", "GITHUB_RUN_ATTEMPT", "GITHUB_JOB")},
        "observer_files": tracked, "original_source_files": source_files,
        "github_environment_overridden": False, "accepted_runtime_publication": False,
    }


def write_new(path, record):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("x", encoding="utf-8", newline="\n") as stream:
        json.dump(record, stream, indent=2, sort_keys=True, allow_nan=False)
        stream.write("\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("phase", choices=("before", "after"))
    parser.add_argument("--observer-root", type=Path, required=True)
    parser.add_argument("--compiled-root", type=Path, required=True)
    parser.add_argument("--directory", type=Path, required=True)
    args = parser.parse_args()
    observer, compiled, directory = (p.resolve() for p in
                                     (args.observer_root, args.compiled_root, args.directory))
    require(observer != compiled and not observer.is_relative_to(compiled)
            and not compiled.is_relative_to(observer), "Checkouts must be separate siblings")
    budget = Metadata()
    observed = source_record(observer, compiled, budget, os.environ)
    if args.phase == "before":
        write_new(directory / "producer-before.json", observed)
    else:
        prior = json.loads(budget.read(directory / "producer-before.json"))
        require(observed == prior, "Observer/compiled/provider source changed during build")
        capacity_bytes = budget.read(directory / "observer-capacity.json")
        capacity = json.loads(capacity_bytes)
        spec = importlib.util.spec_from_file_location("original_capacity", observer / CAPACITY)
        module = importlib.util.module_from_spec(spec)
        import sys
        sys.path.insert(0, str(observer / "tools/ci"))
        spec.loader.exec_module(module)
        validate_capacity(capacity, observed["observer"], os.environ,
                          module.select_jobs(capacity["host"], 4))
        capture = json.loads(budget.read(directory / "input-before.json"))
        custody = json.loads(budget.read(directory / "native-input-custody.json"))
        manifest_bytes = budget.read(directory / "native-candidate.json")
        manifest = json.loads(manifest_bytes)
        files = {}
        for name in (NATIVE, RAPIER):
            data = budget.read(directory / name)
            require(data[:4] == b"\x7fELF", "Actual Linux ELF required: " + name)
            files[name] = {"bytes": len(data), "sha256": digest(data)}
        require(budget.read(directory / "source-sha.txt") == (SOURCE + "\n").encode(),
                "Original generic source marker differs")
        lines = budget.read(directory / "runtime.sha256").decode().splitlines()
        require(len(lines) == 2, "Original generic manifest must bind exactly two libraries")
        listed = {}
        for line in lines:
            found = re.fullmatch(r"([a-f0-9]{64})  ([A-Za-z0-9_.-]+)", line)
            require(found and found[2] not in listed, "Malformed/duplicate original runtime hash row")
            listed[found[2]] = found[1]
        require(listed == {name: row["sha256"] for name, row in files.items()},
                "Original generic runtime hash manifest differs from bytes")
        validate_native_join(capture, custody, manifest, digest(manifest_bytes), files)
        budget.remaining()
        observed.update(
            status="passed", runtime=files,
            capacity_observer_sha256=digest(capacity_bytes),
            selected_scons_jobs=capacity["selected_scons_jobs"],
            complete_native_input_count=len(capture["inputs"]),
            compiled_source_input_count=len(manifest["source_inputs"]),
            native_manifest_sha256=digest(manifest_bytes),
            native_input_custody_sha256=digest(budget.read(directory / "native-input-custody.json")),
            original_generic_manifest_sha256=digest(budget.read(directory / "runtime.sha256")),
            scope="Original generic Linux producer plus original full input custody; no application or performance qualification.",
        )
        write_new(directory / "producer-identity.json", observed)
    print(json.dumps(observed, sort_keys=True))


if __name__ == "__main__":
    main()
