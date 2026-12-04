#!/usr/bin/env python3
"""Supplemental graphical replay of the original UI005 fixture; not a full gate."""
from __future__ import annotations

import argparse
from copy import deepcopy
import hashlib
import json
import os
from pathlib import Path, PurePosixPath, PureWindowsPath
import re
import subprocess
import sys
import tempfile
import time
import zipfile

import execution_policy
import run_godot_regressions as regression
import run_windows_godot_regressions as windows

ROOT = Path(__file__).resolve().parents[2]
MAIN = "7b991938a2b66e3d82e062873eac654eada02282"
CANDIDATE = "2984294998fe4de5ca42fe2f016890f6706ceb0d"
CANDIDATE_TREE = "6fd7be2be2b98b74c405b44aca14ffbb26eb144d"
FIXTURE = "godot/tests/test_play_ui005_session_selection.gd"
CASE_NAME = "test_play_ui005_session_selection"
FIXTURE_SHA256 = "1fbc609b3396c1d81691995de6dd0fd26b88dc8c776bab36900f63c0e0867ed7"
WORKFLOW = ".github/workflows/mainline-backlog-input-qualification.yml"
DRIVER = "tools/ci/run_backlog_input_fixture.py"
BUDGET_HELPER = "tools/ci/workbench_session_budget.py"
BUDGET_HELPER_BLOB = "44a1b7371cc3ca05035b9d4ebdac5b197de7e467"
PROFILE_KEYS = ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME")
LFS_POINTER = re.compile(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n")
MARKER = "PLAY_UI005_RESULT "
EXPECTED = {"assertions": 95, "failures": 0, "accepted_sessions": 5,
            "policy_retaining_resets": 5, "native_refusals": 1, "retries": 0,
            "window_layout_checked": True, "synthetic_focus_and_device_enumeration": True,
            "physical_gamepad_qualified": False, "rendered_pacing_measured": False,
            "human_feel_qualified": False,
            "real_host": "main.tscn+CyberSimulationWorker+main-thread-Rapier"}
SCOPES = tuple(dict.fromkeys((".gitattributes", "tools/.gitattributes", "materials/.gitattributes",
                              ".github/.gitattributes", ".github/workflows/.gitattributes",
                              "godot", "native", "examples", "third_party", "tools/ci", WORKFLOW,
                              *regression.INPUT_SCOPES)))
NORMALIZED_IMPORTS = frozenset({
    "godot/addons/godot-rapier2d/Radial2D.svg.import",
    "godot/addons/godot-rapier2d/icons/Fluid2D.svg.import",
    "godot/addons/godot-rapier2d/icons/StateManager2D.svg.import",
    "godot/addons/godot-rapier2d/logo_square_2d.png.import",
})


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(path):
    digest = hashlib.sha256()
    with Path(path).open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, timeout=300).decode().strip()


def strict_pairs(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, "Duplicate fixture JSON key")
        result[key] = value
    return result


def committed_files(source):
    """Read committed blobs, including LFS pointer text, without hydrating payloads."""
    raw = subprocess.check_output(["git", "ls-tree", "-r", "-z", source, "--", *SCOPES],
                                  cwd=ROOT, timeout=300)
    paths = {}
    for item in raw.split(b"\0"):
        if not item:
            continue
        metadata, name = item.split(b"\t", 1)
        mode, kind, oid = metadata.decode().split()
        require(kind == "blob" and mode in {"100644", "100755"}, "Unexpected source entry kind")
        name = name.decode()
        if not name.startswith("godot/.godot/"):
            paths[name] = oid
    identifiers = sorted(set(paths.values()))
    result = subprocess.run(["git", "cat-file", "--batch"], cwd=ROOT,
                            input=("\n".join(identifiers) + "\n").encode(),
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True, timeout=300)
    content, cursor = {}, 0
    for oid in identifiers:
        end = result.stdout.index(b"\n", cursor)
        actual, kind, size = result.stdout[cursor:end].decode().split()
        require(actual == oid and kind == "blob", "Incomplete committed source object")
        cursor = end + 1
        content[oid] = result.stdout[cursor:cursor + int(size)]
        cursor += int(size)
        require(result.stdout[cursor:cursor + 1] == b"\n", "Truncated committed source object")
        cursor += 1
    require(cursor == len(result.stdout), "Unexpected committed source output")
    return {name: content[oid] for name, oid in paths.items()}


def checkout_files(files):
    """Reconstruct the exact pinned Git checkout representation, not a loose text comparison."""
    require(git("config", "--get", "core.autocrlf") == "false"
            and git("config", "--get", "core.eol") == "lf", "Checkout must pin autocrlf=false and eol=lf")
    info = Path(git("rev-parse", "--git-path", "info/attributes"))
    info = info if info.is_absolute() else ROOT / info
    require(not info.exists() or not info.read_bytes().strip(), "Uncommitted repository attributes are not permitted")
    names = sorted(files)
    attribute_paths = [p for p in names if Path(p).name == ".gitattributes"]
    require(".gitattributes" in attribute_paths
            and git("diff", "--cached", "--name-only", "HEAD", "--", *attribute_paths) == "",
            "Checkout attributes must match the exact committed source")
    environment = dict(os.environ, GIT_ATTR_NOSYSTEM="1")
    raw = subprocess.check_output(["git", "-c", "core.attributesFile=" + os.devnull,
            "check-attr", "--cached", "-z", "--stdin", "text", "eol", "filter"],
            input=("\0".join(names) + "\0").encode(), cwd=ROOT, env=environment, timeout=300)
    fields = raw.decode().split("\0")
    require(fields.pop() == "" and len(fields) == len(names) * 9, "Incomplete committed attribute inventory")
    attributes = {}
    for index in range(0, len(fields), 3):
        name, key, value = fields[index:index + 3]
        require(name in files and key not in attributes.setdefault(name, {}), "Duplicate or unknown attribute record")
        attributes[name][key] = value
    result, changed = {}, []
    for name, data in files.items():
        row = attributes[name]
        require(set(row) == {"text", "eol", "filter"}
                and row["filter"] in {"unspecified", "unset", "lfs"}, "Unsupported committed checkout filter")
        if row["filter"] == "lfs":
            require(LFS_POINTER.fullmatch(data) is not None, "LFS input must retain its exact committed pointer")
            value = data
        elif row["eol"] == "crlf":
            value = data.replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")
        elif row["eol"] == "lf" or row["text"] == "set":
            value = data.replace(b"\r\n", b"\n")
        else:
            # core.eol=lf leaves the frozen LF/auto population byte-exact.
            # Existing CRLF blobs under text=auto remain indexed as such;
            # binary auto inputs are never normalized by this verifier.
            require(row["eol"] in {"unspecified", "unset"}
                    and row["text"] in {"auto", "unspecified", "unset"}, "Unsupported source checkout attributes")
            value = data
        result[name] = value
        if value != data:
            changed.append({"path": name, "attributes": row,
                            "committed_sha256": hashlib.sha256(data).hexdigest(),
                            "checkout_sha256": hashlib.sha256(value).hexdigest()})
    identity = {"core_autocrlf": "false", "core_eol": "lf",
                "attributes": {p: hashlib.sha256(raw).hexdigest() for p, raw in files.items()
                               if Path(p).name == ".gitattributes"},
                "checkout_transforms": sorted(changed, key=lambda item: item["path"])}
    return result, identity


def committed_contract(source, platform):
    require(platform in {"linux", "win32"}, "Expected an original qualified platform")
    require(re.fullmatch(r"[0-9a-f]{40}", source) is not None, "Expected exact source SHA")
    require(git("rev-parse", "HEAD") == source, "Readback checkout is not exact producer source")
    require(git("rev-parse", CANDIDATE + "^{tree}") == CANDIDATE_TREE, "Frozen candidate tree changed")
    changed = set(filter(None, git("diff", "--name-only", CANDIDATE, source).splitlines()))
    require(changed == {DRIVER, WORKFLOW, BUDGET_HELPER}, "Qualification overlay changed candidate inputs")
    require(git("rev-parse", source + ":" + BUDGET_HELPER) == BUDGET_HELPER_BLOB,
            "Actual parent-clock helper differs from authenticated original")
    files = committed_files(source)
    checkout, checkout_identity = checkout_files(files)
    require(hashlib.sha256(files[FIXTURE]).hexdigest() == FIXTURE_SHA256, "Frozen fixture bytes changed")
    native, rapier = (path.relative_to(ROOT).as_posix() for path in regression.runtime_paths(platform))
    libraries = {}
    for relative in (native, rapier):
        match = LFS_POINTER.fullmatch(files[relative])
        require(match is not None, "Selected runtime lacks a canonical committed LFS identity")
        libraries[relative] = {"sha256": match[1].decode(), "bytes": int(match[2])}
    inputs = {}
    for name, raw in checkout.items():
        if name in libraries:
            inputs[name] = libraries[name]["sha256"]
        else:
            normalized = raw.replace(b"\r\n", b"\n") if name in NORMALIZED_IMPORTS else raw
            inputs[name] = hashlib.sha256(normalized).hexdigest()
    provenance = "godot/addons/cybersand_native/" + (
        "runtime-provenance.json" if platform == "win32" else "runtime-provenance.linux.json")
    manifest = json.loads(files[provenance])
    require(manifest["artifact"] == native and manifest["sha256"] == libraries[native]["sha256"]
            and manifest["size"] == libraries[native]["bytes"], "Committed native provenance differs from LFS identity")
    suffixes = {".c", ".cc", ".cpp", ".cxx", ".h", ".hh", ".hpp", ".hxx", ".inc", ".inl", ".tpp"}
    source_paths = {p for p in files if p.startswith(("native/include/", "native/src/", "godot/native_extension/"))
                    and Path(p).suffix in suffixes}
    require(bool(source_paths) and set(manifest["source_inputs"]) == source_paths,
            "Committed native provenance omits source inputs")
    for name in source_paths:
        require(hashlib.sha256(files[name].replace(b"\r\n", b"\n")).hexdigest() == manifest["source_inputs"][name],
                "Committed native source requires a fresh runtime: " + name)
    policy_path = "godot/tests/support/ci_execution_policy.json"
    policy = {**execution_policy.validate_policy(json.loads(files[policy_path]), "1"),
              "path": policy_path, "sha256": hashlib.sha256(files[policy_path]).hexdigest()}
    require(policy == execution_policy.identity(), "Readback execution policy differs from source")
    return {"identity": {"source_sha": source, "source_tree": git("rev-parse", source + "^{tree}"),
                         "candidate_sha": CANDIDATE, "candidate_tree": CANDIDATE_TREE,
                         "fixture_sha256": FIXTURE_SHA256, "qualification_overlay_paths": sorted(changed),
                         "execution_policy": policy, "driver_sha256": hashlib.sha256(files[DRIVER]).hexdigest()},
            "tested_inputs": inputs, "checkout_identity": checkout_identity,
            "runtime": {"libraries": libraries,
                        "native_provenance_sha256": hashlib.sha256(files[provenance]).hexdigest(),
                        "native_source_inputs": manifest["source_inputs"]},
            "raw_import_descriptors": {p: {hashlib.sha256(files[p].replace(b"\r\n", b"\n")).hexdigest(),
                                          hashlib.sha256(files[p].replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")).hexdigest()}
                                       for p in NORMALIZED_IMPORTS},
            "engine_lock": files["third_party/godot-runtime.lock.json"]}


def self_test():
    raw = (MARKER + json.dumps(EXPECTED) + "\n").encode()
    record = {"status": "passed", "returncode": 0, "natural_completion": True,
              "requires_display": True, "timeout_kind": None,
              "timeout_seconds": execution_policy.complex_process_seconds(),
              "log_sha256": hashlib.sha256(raw).hexdigest()}
    validate_result(record, raw)
    crlf = raw.replace(b"\n", b"\r\n")
    validate_result(record | {"log_sha256": hashlib.sha256(crlf).hexdigest()}, crlf)
    negatives = []
    for change in ({"assertions": 90}, {"window_layout_checked": False}, {"failures": 1},
                   {"accepted_sessions": 4}, {"retries": 1}, {"native_refusals": True},
                   {"physical_gamepad_qualified": True}, {"real_host": "synthetic"}):
        bad = (MARKER + json.dumps(EXPECTED | change) + "\n").encode()
        negatives.append((record | {"log_sha256": hashlib.sha256(bad).hexdigest()}, bad))
    for change in ({"returncode": 1}, {"natural_completion": False}, {"requires_display": False},
                   {"timeout_kind": "wall"}, {"timeout_seconds": 30}, {"log_sha256": "0" * 64}):
        negatives.append((record | change, raw))
    # Raw CRLF is valid, but its LF-normalized hash is not the original log hash.
    negatives.append((record, crlf))
    for bad in (raw + raw, (MARKER + '{"assertions":95,"assertions":90}\n').encode(),
                (MARKER + '{"elapsed":NaN}\n').encode(), b"ERROR: failure\n" + raw,
                b"SCRIPT ERROR: failure\n" + raw, b"SKIP required original case\n" + raw,
                b"\xff\n" + raw):
        negatives.append((record | {"log_sha256": hashlib.sha256(bad).hexdigest()}, bad))
    for bad_record, bad_raw in negatives:
        try:
            validate_result(bad_record, bad_raw)
        except ValueError:
            continue
        raise ValueError("Adverse result control incorrectly passed")
    return {"positive_controls": 2, "negative_controls": len(negatives), "status": "passed",
            "full_receipts": receipt_controls(),
            "scope": "LF/CRLF raw logs and exact-source/platform/runtime/engine/parent/profile controls; no engine execution"}


def receipt_controls():
    import workbench_session_budget as parent
    source = "a" * 40
    policy = execution_policy.identity()
    context = {"repository": "techrote/cybersand", "run_id": 123, "run_attempt": 2}
    positives, negatives, rejected = 0, 0, []
    for platform in ("linux", "win32"):
        contract = {"identity": {"source_sha": source, "source_tree": "b" * 40,
                    "candidate_sha": CANDIDATE, "candidate_tree": CANDIDATE_TREE,
                    "fixture_sha256": FIXTURE_SHA256,
                    "qualification_overlay_paths": sorted((DRIVER, WORKFLOW, BUDGET_HELPER)),
                    "execution_policy": policy, "driver_sha256": "c" * 64},
                    "tested_inputs": {FIXTURE: FIXTURE_SHA256, "app.gd": "d" * 64,
                                      "helper.ps1": hashlib.sha256(b"original\r\n").hexdigest(),
                                      "godot/data/control.png": "6" * 64},
                    "checkout_identity": {"core_autocrlf": "false", "core_eol": "lf",
                        "attributes": {".gitattributes": "5" * 64},
                        "checkout_transforms": [{"path": "helper.ps1", "eol": "crlf"}]},
                    "runtime": {"libraries": {"runtime.so" if platform == "linux" else "runtime.dll":
                                              {"sha256": "e" * 64, "bytes": 1024}},
                                "native_provenance_sha256": "f" * 64, "native_source_inputs": {"native.cpp": "1" * 64}},
                    "raw_import_descriptors": {"icon.import": {"2" * 64, "3" * 64}}}
        engine = {"version": windows.GODOT_VERSION, "archive_size": 4096,
                  "runtime_sha256": "4" * 64, "platform_pin": platform}
        path = PureWindowsPath if platform == "win32" else PurePosixPath
        root = path("C:/actions/source") if platform == "win32" else path("/actions/source")
        binary = path("C:/temp/Godot_v4.7-stable_win64_console.exe") if platform == "win32" else path("/temp/Godot_v4.7-stable_linux.x86_64")
        paths = {"repository": str(root), "output": str(root / "build" / "fixture"), "engine": str(binary)}
        job_key = "windows" if platform == "win32" else "linux"
        job = {"id": 456, "run_id": 123, "run_attempt": 2, "head_sha": source,
               "name": "Original graphical fixture", "status": "in_progress", "runner_name": "original-host",
               "started_at": "2026-12-04T20:00:00Z", "labels": ["windows-2022" if platform == "win32" else "ubuntu-24.04"]}
        api_raw = json.dumps({"jobs": [job], "total_count": 1}).encode()
        environment = {"GITHUB_ACTIONS": "true", "GITHUB_REPOSITORY": "techrote/cybersand", "GITHUB_SHA": source,
                       "GITHUB_RUN_ID": "123", "GITHUB_RUN_ATTEMPT": "2", "GITHUB_JOB": job_key, "RUNNER_NAME": "original-host"}
        document = parent.observation(json.loads(api_raw), "Fri, 04 Dec 2026 20:02:00 GMT", 100.0, 180,
                                      environment=environment, response_sha256=hashlib.sha256(api_raw).hexdigest())
        parent_raw = json.dumps(document).encode()
        raw = (MARKER + json.dumps(EXPECTED) + "\n").encode()
        originals = {"import.log": b"Godot import completed\n", CASE_NAME + ".log": raw,
                     "parent-budget.json": parent_raw, "parent-budget.api-response.json": api_raw}
        sidecars = {FIXTURE + ".uid": b"uid://original123\n",
                    "godot/data/control.png.import": (b'[remap]\nimporter="texture"\ntype="CompressedTexture2D"\n'
                        b'uid="uid://texture123"\npath="res://.godot/imported/control.png-' + b'0' * 32
                        + b'.ctex"\n[deps]\nsource_file="res://data/control.png"\ndest_files=["res://.godot/imported/control.png-'
                        + b'0' * 32 + b'.ctex"]\n[params]\n')}
        generated = {}
        for name, data in sidecars.items():
            owner, kind = generated_resource(name, contract)
            generated[name] = {"source_path": owner, "source_sha256": contract["tested_inputs"][owner],
                               "kind": kind, "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()}
            originals["generated-imports/" + name] = data
        reserve = execution_policy.watchdog_seconds("godot_metadata_seconds")
        report = {"schema_version": 2, "supplemental_only": True, "required_gates_waived": [],
                  "platform": platform, "identity": deepcopy(contract["identity"]), "run_id": "123", "run_attempt": "2",
                  "checkout_identity": deepcopy(contract["checkout_identity"]),
                  "status": "passed", "completed": True, "source_drift": [], "runtime_drift": False,
                  "tested_inputs": deepcopy(contract["tested_inputs"]), "tested_inputs_after": deepcopy(contract["tested_inputs"]),
                  "runtime": deepcopy(contract["runtime"]), "runtime_after": deepcopy(contract["runtime"]),
                  "engine": deepcopy(engine), "engine_after": deepcopy(engine),
                  "generated_imports": deepcopy(generated), "generated_imports_after_case": deepcopy(generated),
                  "raw_import_descriptors_before": {"icon.import": "2" * 64},
                  "raw_import_descriptors_after": {"icon.import": "3" * 64},
                  "source_after": {"source_sha": source, "source_tree": "b" * 40}, "producer_paths": paths,
                  "parent_budget": {"scope": "current-hosted-job", "receipt": document,
                                    "receipt_sha256": hashlib.sha256(parent_raw).hexdigest(),
                                    "api_response": {"file": "parent.api-response.json", "sha256": hashlib.sha256(api_raw).hexdigest()}},
                  "execution_budget": {"execution_seconds": 10679.0, "terminal_reserve_seconds": reserve,
                                       "admission": "full-case-watchdog-plus-readback-cleanup-and-terminal-reserve"},
                  "parent_budget_final_remaining_seconds": 9000.0, "parent_budget_final_monotonic": 1779.0,
                  "admissions": [], "results": [], "fixture_result": deepcopy(EXPECTED)}
        for name, role, timeout, readback, remaining in (("import", "preflight", 1200, False, 10000),
                                                       (CASE_NAME, "case", 3940, True, 9800)):
            profile = str(path(paths["output"]) / (name + "-userdata"))
            report["admissions"].append({"name": name, "admitted": True, "remaining_seconds": remaining,
                    "required_seconds": regression.scheduling.case_allowance(timeout, readback=readback) + reserve,
                    "terminal_reserve_seconds": reserve, "clock_before": 10779.0 - remaining,
                    "clock_after": 10779.0 - remaining})
            start = 10780.0 - remaining
            finish = start + 20.0
            report["results"].append({"name": name, "role": role, "status": "passed", "returncode": 0,
                    "natural_completion": True, "timeout_kind": None, "execution_policy": deepcopy(policy),
                    "seconds": 19.0, "parent_clock": {"started_monotonic": start, "finished_monotonic": finish,
                        "elapsed_seconds": finish - start, "remaining_before": 10679.0 - (start - 100.0),
                        "process_started_monotonic": start + 1, "process_finished_monotonic": finish - 1,
                        "process_monotonic_seconds": 18.0,
                        "remaining_after": 10679.0 - (finish - 100.0)},
                    "timeout_seconds": timeout, "requires_display": readback,
                    "command": expected_command(paths, name, platform), "log": name + ".log",
                    "log_sha256": hashlib.sha256(originals[name + ".log"]).hexdigest(),
                    "profile": {"empty_before_launch": True, "relative_path": name + "-userdata",
                                "environment": {**{key: profile for key in PROFILE_KEYS}, "CYBERSAND_SOURCE_REVISION": source}}})
        validate_receipt(report, originals, contract, engine, platform, context)
        positives += 1
        crlf = deepcopy(originals)
        crlf[CASE_NAME + ".log"] = raw.replace(b"\n", b"\r\n")
        crlf_report = deepcopy(report)
        crlf_report["results"][1]["log_sha256"] = hashlib.sha256(crlf[CASE_NAME + ".log"]).hexdigest()
        validate_receipt(crlf_report, crlf, contract, engine, platform, context)
        positives += 1
        # Windows 3.12 monotonic quantization must never reject a separately
        # recorded performance-clock diagnostic. Only the same-clock ledger gates.
        different_clock = deepcopy(report)
        different_clock["results"][1]["seconds"] = 20.006
        validate_receipt(different_clock, originals, contract, engine, platform, context)
        positives += 1
        changes = [
            ("swapped_platform", lambda x: x.update(platform="win32" if platform == "linux" else "linux")),
            ("same_forged_input_before_after", lambda x: [x[k].update({"app.gd": "0" * 64}) for k in ("tested_inputs", "tested_inputs_after")]),
            ("wrong_explicit_CRLF_checkout", lambda x: [x[k].update({"helper.ps1": hashlib.sha256(b"original\n").hexdigest()}) for k in ("tested_inputs", "tested_inputs_after")]),
            ("changed_checkout_attribute_contract", lambda x: x["checkout_identity"].update(core_eol="native")),
            ("generated_uid_changed_after_import", lambda x: x["generated_imports_after_case"][FIXTURE + ".uid"].update(sha256="0" * 64)),
            ("generated_uid_missing", lambda x: [x[k].pop(FIXTURE + ".uid") for k in ("generated_imports", "generated_imports_after_case")]),
            ("generated_nonfixture_member_missing", lambda x: [x[k].pop("godot/data/control.png.import") for k in ("generated_imports", "generated_imports_after_case")]),
            ("generated_import_wrong_source", lambda x: [x[k]["godot/data/control.png.import"].update(source_path="godot/data/other.png") for k in ("generated_imports", "generated_imports_after_case")]),
            ("generated_import_forged_bytes", lambda x: [x[k]["godot/data/control.png.import"].update(sha256="0" * 64) for k in ("generated_imports", "generated_imports_after_case")]),
            ("untracked_script_not_a_sidecar", lambda x: [x[k].update({"godot/scripts/untracked.gd": {"unsupported": True}}) for k in ("generated_imports", "generated_imports_after_case")]),
            ("untracked_native_not_a_sidecar", lambda x: [x[k].update({"godot/addons/untracked.dll": {"unsupported": True}}) for k in ("generated_imports", "generated_imports_after_case")]),
            ("same_forged_runtime_before_after", lambda x: [x[k].update(native_provenance_sha256="0" * 64) for k in ("runtime", "runtime_after")]),
            ("omitted_committed_input", lambda x: [x[k].pop("app.gd") for k in ("tested_inputs", "tested_inputs_after")]),
            ("forged_engine_hash", lambda x: x["engine"].update(runtime_sha256="0" * 64)),
            ("engine_changed_after_execution", lambda x: x["engine_after"].update(runtime_sha256="0" * 64)),
            ("wrong_engine_version", lambda x: x["engine"].update(version="4.6")),
            ("changed_policy", lambda x: x["identity"]["execution_policy"].update(scale=2)),
            ("changed_source", lambda x: x["identity"].update(source_sha="0" * 40)),
            ("changed_after_source", lambda x: x["source_after"].update(source_tree="0" * 40)),
            ("runtime_drift", lambda x: x.update(runtime_drift=True)),
            ("omitted_process", lambda x: x["results"].pop()),
            ("headless_substitution", lambda x: x["results"][1]["command"].append("--headless")),
            ("different_fixture", lambda x: x["results"][1]["command"].__setitem__(-1, "res://tests/other.gd")),
            ("different_engine_entrypoint", lambda x: x["producer_paths"].update(engine=str(root / "unrelated.exe"))),
            ("shared_profile", lambda x: x["results"][1].update(profile=deepcopy(x["results"][0]["profile"]))),
            ("nonempty_profile", lambda x: x["results"][1]["profile"].update(empty_before_launch=False)),
            ("missing_profile_variable", lambda x: x["results"][1]["profile"]["environment"].pop("XDG_DATA_HOME")),
            ("short_case_watchdog", lambda x: x["results"][1].update(timeout_seconds=30)),
            ("short_import_watchdog", lambda x: x["results"][0].update(timeout_seconds=30)),
            ("different_process_policy", lambda x: x["results"][0]["execution_policy"].update(scale=2)),
            ("restarted_parent_allowance", lambda x: x["execution_budget"].update(execution_seconds=10800)),
            ("changed_parent_api_hash", lambda x: x["parent_budget"]["api_response"].update(sha256="0" * 64)),
            ("changed_parent_receipt_hash", lambda x: x["parent_budget"].update(receipt_sha256="0" * 64)),
            ("wrong_run_attempt", lambda x: x.update(run_attempt="1")),
            ("invented_full_child_admission", lambda x: x["admissions"][1].update(required_seconds=1)),
            ("exhausted_child_allowance", lambda x: x["admissions"][1].update(remaining_seconds=1)),
            ("exhausted_terminal_allowance", lambda x: x.update(parent_budget_final_remaining_seconds=0)),
            ("long_child_zero_parent_consumption", lambda x: x["results"][1]["parent_clock"].update(
                finished_monotonic=x["results"][1]["parent_clock"]["finished_monotonic"] + 6000,
                elapsed_seconds=6020.0)),
            ("restarted_after_child_completion", lambda x: x["admissions"][1].update(
                remaining_seconds=10000.0, clock_before=779.0, clock_after=779.0)),
            ("same_clock_duration_exceeds_parent_interval", lambda x: x["results"][1]["parent_clock"].update(
                process_monotonic_seconds=2000.0,
                process_finished_monotonic=x["results"][1]["parent_clock"]["process_started_monotonic"] + 2000.0)),
            ("restarted_final_parent_clock", lambda x: x.update(parent_budget_final_monotonic=100.0,
                parent_budget_final_remaining_seconds=10679.0)),
            ("altered_raw_descriptor", lambda x: x["raw_import_descriptors_after"].update({"icon.import": "0" * 64})),
        ]
        for name, change in changes:
            adverse = deepcopy(report)
            change(adverse)
            try:
                validate_receipt(adverse, originals, contract, engine, platform, context)
            except ValueError:
                negatives += 1
                rejected.append(platform + ":" + name)
                continue
            raise ValueError("Full-receipt adverse control incorrectly passed: " + platform + ":" + name)
        texture = "godot/data/control.png.import"
        sidecar_changes = [
            ("generated_uid_is_source_code", FIXTURE + ".uid", b"extends Node\n"),
            ("generated_uid_extra_line", FIXTURE + ".uid", b"uid://original123\nextra\n"),
            ("generated_wrong_importer", texture, sidecars[texture].replace(b'importer="texture"', b'importer="script"')),
            ("generated_foreign_source_asset", texture, sidecars[texture].replace(b'res://data/control.png', b'res://data/other.png')),
            ("generated_cache_escape", texture, sidecars[texture].replace(b'res://.godot/imported/', b'res://scripts/')),
            ("generated_duplicate_source_field", texture, sidecars[texture] + b'source_file="res://data/control.png"\n'),
            ("generated_non_utf8_import", texture, b"\xff"),
        ]
        for name, relative, data in sidecar_changes:
            adverse, altered = deepcopy(report), deepcopy(originals)
            altered["generated-imports/" + relative] = data
            for key in ("generated_imports", "generated_imports_after_case"):
                adverse[key][relative].update(bytes=len(data), sha256=hashlib.sha256(data).hexdigest())
            try:
                validate_receipt(adverse, altered, contract, engine, platform, context)
            except ValueError:
                negatives += 1
                rejected.append(platform + ":" + name)
                continue
            raise ValueError("Generated sidecar adverse control incorrectly passed: " + name)
        extra_original = deepcopy(originals)
        extra_original["generated-imports/godot/unexpected.gd"] = b"extends Node\n"
        try:
            validate_receipt(report, extra_original, contract, engine, platform, context)
        except ValueError:
            negatives += 1
            rejected.append(platform + ":unexpected_generated_artifact_member")
        else:
            raise ValueError("Unexpected generated artifact member incorrectly passed")
        with tempfile.TemporaryDirectory(prefix="backlog-input-readback-control-") as temporary:
            folder = Path(temporary)
            for name, data in sidecars.items():
                target = folder / "generated-imports" / name
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(data)
            require(generated_originals(folder, generated, contract)
                    == {"generated-imports/" + name: data for name, data in sidecars.items()},
                    "Complete generated artifact inventory did not read back")
            positives += 1
            missing = deepcopy(generated)
            missing.pop("godot/data/control.png.import")
            for name, manifest in (("artifact_nonfixture_member_omitted", missing),
                                   ("artifact_unexpected_member", generated)):
                if name == "artifact_unexpected_member":
                    (folder / "generated-imports" / "unexpected.txt").write_bytes(b"unexpected\n")
                try:
                    generated_originals(folder, manifest, contract)
                except ValueError:
                    negatives += 1
                    rejected.append(platform + ":" + name)
                    continue
                raise ValueError("Generated artifact inventory adverse control incorrectly passed: " + name)
    return {"positive_controls": positives, "negative_controls": negatives, "rejected_controls": rejected}


def snapshot():
    names = git("ls-files", "-z", "--", *SCOPES).split("\0")
    values = {}
    for name in sorted(names):
        # Match the original Windows runner: generated bootstrap caches are not
        # source; only these four import descriptors may normalize CRLF to LF.
        if not name or name.startswith("godot/.godot/"):
            continue
        if name in NORMALIZED_IMPORTS:
            values[name] = hashlib.sha256((ROOT / name).read_bytes().replace(b"\r\n", b"\n")).hexdigest()
        else:
            values[name] = sha(ROOT / name)
    return values


def runtime_identity():
    native, rapier = regression.runtime_paths()
    values = {}
    for path in (native, rapier):
        relative = path.relative_to(ROOT).as_posix()
        pointer = subprocess.check_output(["git", "show", "HEAD:" + relative], cwd=ROOT, timeout=300)
        match = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n", pointer)
        require(match is not None and path.stat().st_size == int(match[2])
                and sha(path) == match[1].decode(), "Runtime differs from exact accepted LFS object")
        with path.open("rb") as stream:
            magic = stream.read(4)
        require(magic.startswith(b"MZ") if sys.platform == "win32" else magic == b"\x7fELF",
                "Selected runtime is not an actual platform library")
        values[relative] = {"sha256": sha(path), "bytes": path.stat().st_size}
    provenance = ROOT / "godot/addons/cybersand_native" / (
        "runtime-provenance.json" if sys.platform == "win32" else "runtime-provenance.linux.json")
    manifest_bytes = provenance.read_bytes()
    canonical = subprocess.check_output(["git", "show", "HEAD:" + provenance.relative_to(ROOT).as_posix()],
                                        cwd=ROOT, timeout=300)
    require(manifest_bytes == canonical, "Native provenance differs from committed source")
    value = json.loads(manifest_bytes)
    require(value["artifact"] in values and value["sha256"] == values[value["artifact"]]["sha256"]
            and value["size"] == values[value["artifact"]]["bytes"],
            "Native provenance differs from actual runtime")
    require(set(value.get("source_inputs", {})) == windows.native_input_paths(ROOT)
            and bool(value.get("source_inputs")), "Native provenance must cover every source/header")
    for relative, expected in value["source_inputs"].items():
        require(hashlib.sha256((ROOT / relative).read_bytes().replace(b"\r\n", b"\n")).hexdigest() == expected,
                "Native build input changed: " + relative)
    from check_repository import verify_rapier_overrides
    lock = json.loads((ROOT / "godot/third_party/rapier2d.lock.json").read_bytes())
    errors = verify_rapier_overrides(ROOT, lock)
    require(not errors, "Selected Rapier provenance failed: " + "; ".join(errors))
    return {"libraries": values,
            "native_provenance_sha256": hashlib.sha256(manifest_bytes).hexdigest(),
            "native_source_inputs": value["source_inputs"]}


def reject_constant(value):
    raise ValueError("Nonfinite fixture JSON value: " + value)


def validate_result(record, raw):
    require(isinstance(raw, bytes), "Original log readback requires raw bytes")
    require(record.get("status") == "passed" and record.get("returncode") == 0
            and record.get("natural_completion") is True
            and record.get("requires_display") is True and record.get("timeout_kind") is None,
            "Original graphical process did not complete naturally")
    require(record.get("timeout_seconds") == execution_policy.complex_process_seconds(),
            "Original complete fixture watchdog changed")
    require(record.get("log_sha256") == hashlib.sha256(raw).hexdigest(),
            "Original process log changed")
    try:
        text = raw.decode("utf-8")
    except UnicodeDecodeError as error:
        raise ValueError("Original process log is not valid UTF-8") from error
    require(not regression.case_diagnostic_error(CASE_NAME, text, record.get("returncode")),
            "Original engine or script diagnostics reject this result")
    require(not any(re.search(r"\bskipped\b|^\s*SKIP\b", line, flags=re.IGNORECASE)
                    for line in text.splitlines()), "Original required case contains a skip")
    lines = [line[len(MARKER):] for line in text.splitlines() if line.startswith(MARKER)]
    require(len(lines) == 1, "Expected one original UI005 result")
    result = json.loads(lines[0], object_pairs_hook=strict_pairs, parse_constant=reject_constant)
    require(isinstance(result, dict), "Fixture result is not an object")
    for name, expected in EXPECTED.items():
        actual = result.get(name)
        require(type(actual) is type(expected) and actual == expected,
                "Original UI005 obligation failed: " + name)
    return result


def source_identity(contract):
    require(git("status", "--porcelain", "--untracked-files=no") == "",
            "Qualification requires a clean tracked checkout")
    require(git("ls-files", "--others", "--exclude-standard", "--", *SCOPES) == "",
            "Untracked execution input is not source-bound")
    require(sha(ROOT / FIXTURE) == FIXTURE_SHA256, "Original complete fixture bytes changed")
    require(execution_policy.identity()["scale"] == 1
            and execution_policy.complex_process_seconds() == 3940,
            "Registered original 3940-second allowance must remain unchanged")
    require(sha(ROOT / DRIVER) == contract["identity"]["driver_sha256"], "Driver differs from committed source")
    return contract["identity"]


def archive_identity(archive, platform, lock_raw):
    """Derive exact engine member hashes from a pinned ZIP without running it."""
    archive = archive.resolve()
    require(archive.is_file(), "Missing pinned Godot archive")
    lock = json.loads(lock_raw)
    identity = {"version": lock["godot_version"], "archive_size": archive.stat().st_size}
    require(identity["version"] == windows.GODOT_VERSION, "Committed engine version pins disagree")
    if platform == "win32":
        digest = hashlib.sha512()
        with archive.open("rb") as stream:
            for block in iter(lambda: stream.read(1024 * 1024), b""):
                digest.update(block)
        require(digest.hexdigest() == windows.GODOT_SHA512, "Official Windows Godot archive identity mismatch")
        identity["archive_sha512"] = digest.hexdigest()
        members = {"console_sha256": "Godot_v4.7-stable_win64_console.exe",
                   "runtime_sha256": "Godot_v4.7-stable_win64.exe"}
    else:
        require(platform == "linux" and identity["archive_size"] == lock["editor"]["size"]
                and sha(archive) == lock["editor"]["sha256"], "Official Linux Godot archive identity mismatch")
        identity.update(archive_sha256=sha(archive), lock_sha256=hashlib.sha256(lock_raw).hexdigest())
        members = {"runtime_sha256": "Godot_v4.7-stable_linux.x86_64"}
    with zipfile.ZipFile(archive) as bundle:
        require(len(bundle.namelist()) == len(set(bundle.namelist())) and bundle.testzip() is None,
                "Official archive has duplicate entries or failed CRC")
        for key, member in members.items():
            digest = hashlib.sha256()
            with bundle.open(member) as stream:
                for block in iter(lambda: stream.read(1024 * 1024), b""):
                    digest.update(block)
            identity[key] = digest.hexdigest()
    return identity


def prepare_engine(archive):
    archive = archive.resolve()
    require(archive.is_file(), "Missing pinned Godot archive")
    require(not archive.with_suffix("").exists(), "Godot extraction destination must be new")
    if sys.platform == "win32":
        with windows.metadata_budget():
            return windows.prepare_godot(archive)
    require(sys.platform.startswith("linux"), "Only original Linux and Windows qualification is supported")
    lock_path = ROOT / "third_party/godot-runtime.lock.json"
    lock = json.loads(lock_path.read_bytes())
    editor = lock["editor"]
    require(archive.stat().st_size == editor["size"] and sha(archive) == editor["sha256"],
            "Official Linux Godot archive identity mismatch")
    directory = archive.with_suffix("")
    executable_name = "Godot_v4.7-stable_linux.x86_64"
    with zipfile.ZipFile(archive) as bundle:
        require(bundle.testzip() is None, "Official Linux Godot archive CRC failure")
        require(executable_name in bundle.namelist(), "Pinned Linux executable is missing")
        binary = Path(bundle.extract(executable_name, directory))
    binary.chmod(0o755)
    version = subprocess.check_output([str(binary), "--version"], text=True,
                                     timeout=execution_policy.watchdog_seconds("operation_seconds")).strip()
    require(version == lock["godot_version"] == windows.GODOT_VERSION, "Godot version differs from pin")
    return binary, {"version": version, "archive_size": archive.stat().st_size,
                    "archive_sha256": sha(archive), "runtime_sha256": sha(binary),
                    "lock_sha256": sha(lock_path)}


def extracted_engine_identity(binary, identity, platform):
    result = dict(identity)
    if platform == "win32":
        result["console_sha256"] = sha(binary)
        result["runtime_sha256"] = sha(binary.parent / "Godot_v4.7-stable_win64.exe")
    else:
        result["runtime_sha256"] = sha(binary)
    return result


def generated_resource(name, contract):
    require(isinstance(name, str) and name.startswith("godot/") and "\\" not in name
            and ".." not in PurePosixPath(name).parts, "Unexpected generated resource path")
    if name.endswith(".uid"):
        source, kind = name[:-4], "uid"
        require(Path(source).suffix in {".gd", ".gdshader", ".gdextension"}, "Unknown generated UID owner")
    elif name.endswith(".import"):
        source, kind = name[:-7], "image_import"
        require(Path(source).suffix in {".png", ".svg", ".jpg", ".jpeg", ".webp"}, "Unknown generated image import owner")
    else:
        raise ValueError("An untracked script, native library or unknown execution input appeared: " + name)
    require(source in contract["tested_inputs"] and name not in contract["tested_inputs"],
            "Generated sidecar has no exact committed source owner")
    return source, kind


def generated_import_observation(contract, output, *, capture=False):
    names = list(filter(None, git("ls-files", "-z", "--others", "--exclude-standard", "--", *SCOPES).split("\0")))
    observation = {}
    for name in sorted(names):
        try:
            source, kind = generated_resource(name, contract)
        except ValueError as error:
            observation[name] = {"unsupported": str(error)}
            continue
        path = ROOT / name
        if path.is_symlink() or not path.is_file() or path.stat().st_size > 65536:
            observation[name] = {"unsupported": "Generated sidecar is not a bounded regular file"}
            continue
        raw = path.read_bytes()
        observation[name] = {"source_path": source, "source_sha256": contract["tested_inputs"][source],
                             "kind": kind, "bytes": len(raw), "sha256": hashlib.sha256(raw).hexdigest()}
        if capture:
            target = output / "generated-imports" / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(raw)
    return observation


def validate_generated_imports(manifest, originals, contract):
    require(isinstance(manifest, dict) and FIXTURE + ".uid" in manifest,
            "Original import must retain the tested script's generated UID and complete sidecar inventory")
    require({name for name in originals if name.startswith("generated-imports/")}
            == {"generated-imports/" + name for name in manifest},
            "Generated artifact inventory differs from its complete post-import manifest")
    for name, row in manifest.items():
        source, kind = generated_resource(name, contract)
        require(isinstance(row, dict) and set(row) == {"source_path", "source_sha256", "kind", "bytes", "sha256"}
                and row["source_path"] == source and row["source_sha256"] == contract["tested_inputs"][source]
                and row["kind"] == kind and type(row["bytes"]) is int and 0 < row["bytes"] <= 65536,
                "Generated import is not bound to its committed source owner")
        key = "generated-imports/" + name
        require(key in originals, "Generated import bytes are missing from the immutable artifact")
        raw = originals[key]
        require(len(raw) == row["bytes"] and hashlib.sha256(raw).hexdigest() == row["sha256"],
                "Generated import bytes differ from the original post-import input")
        if kind == "uid":
            require(re.fullmatch(rb"uid://[a-z0-9]+\r?\n?", raw) is not None,
                    "Generated UID contains unsupported content")
        else:
            text = raw.decode("utf-8")
            lines = [line.strip() for line in text.splitlines()]
            require([line for line in lines if line.startswith("[") and line.endswith("]")]
                    == ["[remap]", "[deps]", "[params]"], "Unexpected generated texture-import sections")
            fields = {}
            for key in ("importer", "type", "uid", "path", "source_file", "dest_files"):
                values = [line.split("=", 1)[1] for line in lines if line.startswith(key + "=")]
                require(len(values) == 1, "Generated texture-import field is missing or duplicated")
                fields[key] = json.loads(values[0])
            require(fields["importer"] == "texture" and fields["type"] == "CompressedTexture2D"
                    and isinstance(fields["uid"], str) and re.fullmatch(r"uid://[a-z0-9]+", fields["uid"]),
                    "Generated image descriptor is not an ordinary texture import")
            destination = r"res://\.godot/imported/" + re.escape(Path(source).name) + r"-[0-9a-f]{32}\.ctex"
            require(isinstance(fields["path"], str) and re.fullmatch(destination, fields["path"])
                    and fields["dest_files"] == [fields["path"]], "Generated texture import escapes its cache owner")
            require(fields["source_file"] == "res://" + source[len("godot/"):],
                    "Generated import descriptor addresses another source asset")


def generated_originals(output, manifest, contract):
    require(isinstance(manifest, dict), "Missing generated import manifest")
    directory = output / "generated-imports"
    require(directory.is_dir() and not directory.is_symlink(), "Missing or linked generated import directory")
    expected = set()
    for name in manifest:
        generated_resource(name, contract)
        expected.add("generated-imports/" + name)
    actual = set()
    for path in directory.rglob("*"):
        require(not path.is_symlink(), "Generated artifact contains a symbolic link")
        if path.is_file():
            actual.add(path.relative_to(output).as_posix())
        else:
            require(path.is_dir(), "Generated artifact contains a nonregular member")
    require(actual == expected, "Generated artifact regular-file inventory differs from its manifest")
    result = {}
    for name in manifest:
        generated_resource(name, contract)
        path = output / "generated-imports" / name
        require(path.is_file() and not path.is_symlink() and path.stat().st_size <= 65536,
                "Generated artifact member is absent or exceeds its bound")
        result["generated-imports/" + name] = path.read_bytes()
    return result


def profile_environment(output, name, source):
    profile = output / (name + "-userdata")
    profile.mkdir()
    env = dict(os.environ)
    env.update({key: str(profile) for key in PROFILE_KEYS})
    env["CYBERSAND_SOURCE_REVISION"] = source
    require(not any(profile.iterdir()), "Per-process user data must begin empty")
    return env, {"empty_before_launch": True, "relative_path": profile.name,
                 "environment": {key: env[key] for key in (*PROFILE_KEYS, "CYBERSAND_SOURCE_REVISION")}}


def write_report(output, report):
    (output / "receipt.json").write_text(json.dumps(report, indent=2, allow_nan=False) + "\n", encoding="utf-8")


def expected_command(paths, name, platform):
    binary, root = paths["engine"], paths["repository"]
    path = PureWindowsPath if platform == "win32" else PurePosixPath
    require(all(isinstance(value, str) and path(value).is_absolute()
                and ".." not in path(value).parts for value in paths.values()),
            "Producer paths must be absolute and canonical")
    executable = "Godot_v4.7-stable_win64_console.exe" if platform == "win32" else "Godot_v4.7-stable_linux.x86_64"
    require(path(binary).name == executable, "Original pinned engine entrypoint changed")
    project = str(path(root) / "godot")
    if name == "import":
        return [binary, "--headless", "--path", project, "--editor", "--quit"]
    command = [binary, "--rendering-method", "gl_compatibility", "--audio-driver", "Dummy"]
    if platform == "linux":
        command += ["--display-driver", "x11"]
    command += ["--path", project]
    if platform == "win32":
        command += ["--rendering-driver", "opengl3_angle"]
    return command + ["--script", "res://tests/" + Path(FIXTURE).name]


def validate_parent(report, originals, expected_source, platform, run_context):
    import workbench_session_budget as parent
    raw, api_raw = originals["parent-budget.json"], originals["parent-budget.api-response.json"]
    require(len(raw) <= parent.MAX_RECEIPT_BYTES and len(api_raw) <= parent.MAX_API_BYTES,
            "Original parent receipt exceeds its bound")
    document = json.loads(raw, object_pairs_hook=strict_pairs, parse_constant=reject_constant)
    payload = json.loads(api_raw, object_pairs_hook=strict_pairs, parse_constant=reject_constant)
    context = document["context"]
    expected_job = "windows" if platform == "win32" else "linux"
    expected_label = "windows-2022" if platform == "win32" else "ubuntu-24.04"
    require(run_context["repository"] == "techrote/cybersand"
            and context["repository"] == run_context["repository"]
            and context["source_commit"] == expected_source
            and context["run_id"] == run_context["run_id"]
            and context["run_attempt"] == run_context["run_attempt"]
            and context["job_key"] == expected_job,
            "Parent observation belongs to another source, run, attempt or platform job")
    require(report.get("run_id") == str(run_context["run_id"])
            and report.get("run_attempt") == str(run_context["run_attempt"]), "Producer run/attempt mismatch")
    jobs = [job for job in payload["jobs"] if job.get("id") == document["job"]["id"]]
    require(len(jobs) == 1 and expected_label in jobs[0].get("labels", []),
            "Original parent job does not have the required literal hosted platform")
    environment = {"GITHUB_ACTIONS": "true", "GITHUB_REPOSITORY": run_context["repository"],
                   "GITHUB_SHA": expected_source, "GITHUB_RUN_ID": str(run_context["run_id"]),
                   "GITHUB_RUN_ATTEMPT": str(run_context["run_attempt"]), "GITHUB_JOB": expected_job,
                   "RUNNER_NAME": jobs[0]["runner_name"]}
    api_hash = hashlib.sha256(api_raw).hexdigest()
    replayed = parent.observation(payload, document["observation"]["server_date_header"],
                                  document["observation"]["monotonic_before_request"], 180,
                                  environment=environment, response_sha256=api_hash)
    require(replayed == document, "Original API response contradicts parent clock receipt")
    evidence = report.get("parent_budget", {})
    require(evidence.get("scope") == "current-hosted-job" and evidence.get("receipt") == document
            and evidence.get("receipt_sha256") == hashlib.sha256(raw).hexdigest()
            and evidence.get("api_response", {}).get("sha256") == api_hash,
            "Parent observation custody changed")
    elapsed = (parent.utc(document["observation"]["server_utc"]) - parent.utc(document["job"]["started_at"])).total_seconds()
    seconds = min(180 * 60 - elapsed - parent.CLOCK_MARGIN_SECONDS, regression.scheduling.execution_seconds(hosted=True))
    reserve = execution_policy.watchdog_seconds("godot_metadata_seconds")
    require(report.get("execution_budget") == {"execution_seconds": seconds,
            "terminal_reserve_seconds": reserve,
            "admission": "full-case-watchdog-plus-readback-cleanup-and-terminal-reserve"},
            "Parent allowance was restarted or original terminal reserve changed")
    admissions = report.get("admissions", [])
    require(len(admissions) == 2, "Original complete-child admission population is incomplete")
    anchor = document["observation"]["monotonic_before_request"]
    previous_finish = anchor
    records = report.get("results", [])
    require(len(records) == 2, "Original process clock population is incomplete")
    for admission, record, name, timeout, readback in zip(admissions, records, ("import", CASE_NAME),
            (execution_policy.watchdog_seconds("godot_import_seconds"), 3940), (False, True)):
        required = regression.scheduling.case_allowance(timeout, readback=readback) + reserve
        remaining = admission.get("remaining_seconds")
        before, after = admission.get("clock_before"), admission.get("clock_after")
        require(parent.finite_nonnegative(before) and parent.finite_nonnegative(after)
                and previous_finish <= before <= after, "Original parent admissions are out of clock order")
        require(admission.get("name") == name and admission.get("admitted") is True
                and admission.get("required_seconds") == required
                and admission.get("terminal_reserve_seconds") == reserve
                and parent.finite_nonnegative(remaining) and required <= remaining
                and round(seconds - (after - anchor), 3) <= remaining <= round(seconds - (before - anchor), 3),
                "Original child was not admitted with its full watchdog and evidence reserve")
        clock = record.get("parent_clock", {})
        started, finished = clock.get("started_monotonic"), clock.get("finished_monotonic")
        process_started, process_finished = clock.get("process_started_monotonic"), clock.get("process_finished_monotonic")
        require(parent.finite_nonnegative(started) and parent.finite_nonnegative(finished)
                and parent.finite_nonnegative(process_started) and parent.finite_nonnegative(process_finished)
                and after <= started <= finished
                and started <= process_started <= process_finished <= finished
                and clock.get("elapsed_seconds") == finished - started
                and clock.get("process_monotonic_seconds") == process_finished - process_started
                and clock["process_monotonic_seconds"] <= finished - started
                and clock.get("remaining_before") == seconds - (started - anchor)
                and clock.get("remaining_after") == seconds - (finished - anchor)
                and parent.finite_nonnegative(record.get("seconds")),
                "Child execution did not consume the original parent monotonic clock")
        previous_finish = finished
    final = report.get("parent_budget_final_remaining_seconds")
    final_clock = report.get("parent_budget_final_monotonic")
    require(parent.finite_nonnegative(final_clock) and previous_finish <= final_clock
            and parent.finite_nonnegative(final) and final == seconds - (final_clock - anchor) and reserve <= final,
            "Original parent terminal reserve was not retained")


def validate_receipt(report, originals, contract, engine, platform, run_context):
    identity = contract["identity"]
    source = identity["source_sha"]
    require(report.get("schema_version") == 2 and report.get("supplemental_only") is True
            and report.get("required_gates_waived") == [], "Unexpected qualification scope")
    require(report.get("platform") == platform, "Receipt does not belong to the expected platform")
    require(report.get("identity") == identity, "Source-bound receipt identity mismatch")
    require(report.get("checkout_identity") == contract["checkout_identity"],
            "Committed checkout attribute contract changed")
    require(report.get("status") == "passed" and report.get("completed") is True
            and report.get("source_drift") == [] and report.get("runtime_drift") is False,
            "Incomplete or changed-source qualification")
    require(bool(contract["tested_inputs"])
            and report.get("tested_inputs") == contract["tested_inputs"]
            and report.get("tested_inputs_after") == contract["tested_inputs"],
            "Execution inputs differ from exact committed blobs and selected LFS payloads")
    require(report.get("runtime") == contract["runtime"] and report.get("runtime_after") == contract["runtime"],
            "Runtime differs from exact committed LFS/provenance identities")
    require(report.get("engine") == engine and report.get("engine_after") == engine,
            "Engine differs from independently pinned ZIP members or changed during execution")
    require(report.get("generated_imports") == report.get("generated_imports_after_case"),
            "Generated import inputs changed during the original case")
    validate_generated_imports(report.get("generated_imports"), originals, contract)
    for stage in ("before", "after"):
        raw_descriptors = report.get("raw_import_descriptors_" + stage, {})
        require(set(raw_descriptors) == set(contract["raw_import_descriptors"])
                and all(value in contract["raw_import_descriptors"][name] for name, value in raw_descriptors.items()),
                "Unexpected import descriptor bytes")
    require(report.get("source_after") == {"source_sha": source, "source_tree": identity["source_tree"]},
            "Original source commit/tree changed during execution")
    validate_parent(report, originals, source, platform, run_context)
    records = report.get("results", [])
    require(len(records) == 2 and [r.get("name") for r in records] == ["import", CASE_NAME],
            "Original import and case execution population is incomplete")
    paths = report.get("producer_paths", {})
    require(set(paths) == {"repository", "output", "engine"}, "Incomplete original producer path contract")
    path = PureWindowsPath if platform == "win32" else PurePosixPath
    for record, role in zip(records, ("preflight", "case")):
        name = record["name"] + ".log"
        require(record.get("log") == name, "Unexpected original process log path")
        raw = originals[name]
        require(record.get("log_sha256") == hashlib.sha256(raw).hexdigest(), "Original raw log hash mismatch")
        require(record.get("status") == "passed" and record.get("returncode") == 0
                and record.get("natural_completion") is True and record.get("timeout_kind") is None
                and record.get("role") == role and record.get("execution_policy") == identity["execution_policy"],
                "Original process did not complete naturally with the registered policy")
        require(record.get("command") == expected_command(paths, record["name"], platform),
                "Original complete process command changed")
        profile = str(path(paths["output"]) / (record["name"] + "-userdata"))
        require(record.get("profile") == {"empty_before_launch": True,
                "relative_path": record["name"] + "-userdata",
                "environment": {**{key: profile for key in PROFILE_KEYS}, "CYBERSAND_SOURCE_REVISION": source}},
                "Per-process fresh isolated profile contract changed")
        text = raw.decode("utf-8")
        require(not regression.case_diagnostic_error(record["name"], text, record["returncode"])
                and not any(re.search(r"\bskipped\b|^\s*SKIP\b", line, flags=re.IGNORECASE)
                            for line in text.splitlines()), "Original import/case contains errors or a skip")
        if record["name"] == "import":
            require(record.get("timeout_seconds") == execution_policy.watchdog_seconds("godot_import_seconds")
                    and record.get("requires_display") is False, "Original import allowance or mode changed")
        else:
            result = validate_result(record, raw)
    require(result == report.get("fixture_result"), "Stored footer differs from actual raw log")
    return {"status": "passed", "source_sha": source, "candidate_sha": CANDIDATE,
            "platform": platform, "fixture_result": result,
            "scope": "Independent exact-source/runtime/engine/parent/log replay of one supplemental graphical case"}


def verify_output(output, expected_source, platform, archive):
    contract = committed_contract(expected_source, platform)
    require(sha(ROOT / DRIVER) == contract["identity"]["driver_sha256"], "Readback driver is not exact producer source")
    engine = archive_identity(archive, platform, contract["engine_lock"])
    report = json.loads((output / "receipt.json").read_bytes(), object_pairs_hook=strict_pairs,
                        parse_constant=reject_constant)
    originals = {name: (output / name).read_bytes() for name in
                 ("import.log", CASE_NAME + ".log", "parent-budget.json", "parent-budget.api-response.json")}
    originals.update(generated_originals(output, report.get("generated_imports"), contract))
    require(os.environ.get("GITHUB_ACTIONS") == "true", "Readback requires explicit current hosted run identity")
    run_context = {"repository": os.environ.get("GITHUB_REPOSITORY"),
                   "run_id": int(os.environ["GITHUB_RUN_ID"]), "run_attempt": int(os.environ["GITHUB_RUN_ATTEMPT"])}
    return validate_receipt(report, originals, contract, engine, platform, run_context)


def execute(archive, expected_source, output, platform, parent_path):
    import workbench_session_budget as parent
    output = output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    report = {"schema_version": 2, "supplemental_only": True, "required_gates_waived": [],
              "status": "incomplete", "completed": False, "platform": sys.platform,
              "run_id": os.environ.get("GITHUB_RUN_ID", "local"),
              "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT", "local"),
              "stage": "parent_readback", "results": [],
              "scope": "Original UI005 graphical population only; full GDExtension/Documentation gates remain."}
    started = time.monotonic()
    write_report(output, report)
    try:
        require(sys.platform == platform and platform in {"linux", "win32"}, "Unexpected producer platform")
        budget, report["parent_budget"] = parent.load_budget(parent_path)
        require(report["parent_budget"]["scope"] == "current-hosted-job", "Actual hosted parent observation is mandatory")
        (output / "parent-budget.json").write_bytes(parent_path.read_bytes())
        (output / "parent-budget.api-response.json").write_bytes(parent_path.with_suffix(".api-response.json").read_bytes())
        report["execution_budget"] = budget.metadata()
        report["stage"] = "source_runtime_readback"
        contract = committed_contract(expected_source, platform)
        report["identity"] = source_identity(contract)
        report["checkout_identity"] = contract["checkout_identity"]
        before = snapshot()
        report["tested_inputs"] = before
        require(before == contract["tested_inputs"], "Materialized execution inputs differ from exact committed identities")
        report["runtime"] = runtime_identity()
        require(report["runtime"] == contract["runtime"], "Actual runtime differs from committed provenance")
        report["raw_import_descriptors_before"] = {p: sha(ROOT / p) for p in sorted(NORMALIZED_IMPORTS)}
        report["stage"] = "engine_preparation"
        expected_engine = archive_identity(archive, platform, contract["engine_lock"])
        binary, report["engine"] = prepare_engine(archive)
        require(report["engine"] == expected_engine, "Extracted engine differs from pinned archive members")
        report["producer_paths"] = {"repository": str(ROOT), "output": str(output), "engine": str(binary)}
        discovered = [case for case in regression.discover_cases() if case.name == CASE_NAME]
        require(len(discovered) == 1, "Original UI005 case discovery is incomplete")
        original = discovered[0]
        require(original.timeout == 3940 and original.flags == ("--script", "res://tests/" + Path(FIXTURE).name),
                "Original registered case command or allowance changed")
        flags = original.flags
        if sys.platform == "win32":
            # UI005 is normally headless in the full suite. This dedicated
            # graphical invocation preserves it and uses the existing ANGLE path.
            flags = ("--rendering-driver", "opengl3_angle", *flags)
        case = regression.Case(original.name, flags, original.timeout, original.weight, requires_display=True)
        import_case = regression.Case("import", ("--editor", "--quit"),
                                     execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        for current, role in ((import_case, "preflight"), (case, "case")):
            report["stage"] = current.name
            clock_before = time.monotonic()
            admission = budget.admission(current.timeout, readback=role == "case")
            clock_after = time.monotonic()
            report.setdefault("admissions", []).append({"name": current.name, **admission,
                                                        "clock_before": clock_before, "clock_after": clock_after})
            require(admission["admitted"], "Parent cannot admit the full original child allowance")
            write_report(output, report)
            env, profile = profile_environment(output, current.name, expected_source)
            process_started = time.monotonic()
            call_started = time.monotonic()
            record, failed = regression.run_case(str(binary), current, output, role, env=env)
            call_finished = time.monotonic()
            process_finished = time.monotonic()
            record["parent_clock"] = {"started_monotonic": process_started, "finished_monotonic": process_finished,
                                      "elapsed_seconds": process_finished - process_started,
                                      "process_started_monotonic": call_started,
                                      "process_finished_monotonic": call_finished,
                                      "process_monotonic_seconds": call_finished - call_started,
                                      "remaining_before": budget.seconds - (process_started - budget.started),
                                      "remaining_after": budget.seconds - (process_finished - budget.started)}
            record["profile"] = profile
            report["results"].append(record)
            write_report(output, report)
            require(not failed, "Original " + current.name + " process failed")
            if role == "case":
                report["fixture_result"] = validate_result(record, (output / record["log"]).read_bytes())
            after = snapshot()
            report["tested_inputs_after"] = after
            report["source_drift"] = sorted(p for p in before.keys() | after.keys() if before.get(p) != after.get(p))
            require(not report["source_drift"], "Execution inputs changed during original process")
            generated = generated_import_observation(contract, output, capture=role == "preflight")
            if role == "preflight":
                report["generated_imports"] = generated
                write_report(output, report)
                validate_generated_imports(generated, generated_originals(output, generated, contract), contract)
            else:
                report["generated_imports_after_case"] = generated
                write_report(output, report)
                require(generated == report["generated_imports"], "Generated import inputs changed during original case")
        report["runtime_after"] = runtime_identity()
        report["runtime_drift"] = report["runtime_after"] != report["runtime"]
        require(not report["runtime_drift"], "Runtime identity changed during qualification")
        report["engine_after"] = extracted_engine_identity(binary, report["engine"], platform)
        require(report["engine_after"] == expected_engine, "Extracted engine changed during qualification")
        report["raw_import_descriptors_after"] = {p: sha(ROOT / p) for p in sorted(NORMALIZED_IMPORTS)}
        report["source_after"] = {"source_sha": git("rev-parse", "HEAD"),
                                  "source_tree": git("rev-parse", "HEAD^{tree}")}
        require(report["source_after"] == {"source_sha": expected_source,
                                            "source_tree": report["identity"]["source_tree"]},
                "Source commit/tree changed during execution")
        require(generated_import_observation(contract, output) == report["generated_imports"],
                "An untracked execution input changed after the original case")
        require(budget.remaining() >= budget.terminal_reserve, "Terminal evidence allowance exhausted")
        report["parent_budget_final_monotonic"] = time.monotonic()
        report["parent_budget_final_remaining_seconds"] = budget.seconds - (report["parent_budget_final_monotonic"] - budget.started)
        report.update(status="passed", completed=True, stage="complete")
        write_report(output, report)
        report["independent_log_readback"] = verify_output(output, expected_source, platform, archive)
        report["parent_budget_final_monotonic"] = time.monotonic()
        report["parent_budget_final_remaining_seconds"] = budget.seconds - (report["parent_budget_final_monotonic"] - budget.started)
        require(budget.remaining() >= budget.terminal_reserve, "Readback consumed the original terminal reserve")
    except (Exception, KeyboardInterrupt) as error:
        report.update(status="failed", completed=False, failure=type(error).__name__ + ": " + str(error))
    finally:
        report["elapsed_seconds"] = round(time.monotonic() - started, 3)
        write_report(output, report)
    print(json.dumps({"status": report["status"], "stage": report["stage"],
                      "receipt": str(output / "receipt.json"), "failure": report.get("failure")}, sort_keys=True))
    return 0 if report["status"] == "passed" else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--verify-output", type=Path)
    parser.add_argument("--godot-archive", type=Path)
    parser.add_argument("--expected-source-sha")
    parser.add_argument("--expected-platform", choices=("linux", "win32"))
    parser.add_argument("--parent-budget", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    if args.self_test:
        require(not any((args.verify_output, args.godot_archive, args.expected_source_sha, args.output,
                         args.expected_platform, args.parent_budget)),
                "Self-test is a separate apparatus-only mode")
        print(json.dumps(self_test(), sort_keys=True))
        return 0
    require(args.expected_source_sha is not None and args.expected_platform is not None,
            "Explicit expected source and platform are required")
    if args.verify_output is not None:
        require(args.godot_archive is not None and args.output is None and args.parent_budget is None,
                "Readback requires a pinned archive for byte-only verification; it never launches an engine")
        print(json.dumps(verify_output(args.verify_output, args.expected_source_sha,
                                      args.expected_platform, args.godot_archive), sort_keys=True))
        return 0
    require(args.godot_archive is not None and args.output is not None and args.parent_budget is not None,
            "Execution needs a pinned archive, actual parent receipt and new output directory")
    return execute(args.godot_archive, args.expected_source_sha, args.output, args.expected_platform, args.parent_budget)


if __name__ == "__main__":
    raise SystemExit(main())
