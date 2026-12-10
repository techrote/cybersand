#!/usr/bin/env python3
"""Rejoin all 72 original 02ee executions without changing their retained readers.

The original assertion/Step semantic reader remains imported unchanged. This
addendum handles the new two modes, the added owner preflight, both genuine
producers and complete exact-source/artifact custody. It performs no simulation.
"""
from __future__ import annotations

import argparse
from collections import Counter
import functools
import hashlib
import io
import json
from pathlib import Path, PurePosixPath, PureWindowsPath
import re
import subprocess
import zipfile

import qualification_read_application as original
import qualification_application as application

SOURCE = "02ee99eb882890301af2946c4566ab8b64e587eb"
TREE = "8c3a5229c6ff6a66a7dc719cc52637f182871d10"
RUN = 48586115226
MODES = ("published_poll", "interruptible_remaining_deadline")
TOOLS = original.TOOLS
require, sha, load = original.require, original.sha, original.load
RUNTIME = {
    "windows": {
        "native_path": original.NATIVE, "rapier_path": original.RAPIER,
        "native_artifact": 16425640956, "timing_artifact": 16425576889,
        "native_file": "cybersand_native.windows.x86_64.dll",
        "native_sha256": "f3a0a66e09e1767a74323b354c884cec931160b18be2eb47034c2d87e65e89ad",
        "rapier_sha256": original.RAPIER_SHA,
        "engine": {"archive_sha512": application.windows.GODOT_SHA512, "archive_size": 83764371,
            "console_sha256": "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c",
            "runtime_sha256": "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8",
            "version": application.windows.GODOT_VERSION}},
    "linux": {
        "native_path": "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
        "rapier_path": "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
        "native_artifact": 16424516814, "timing_artifact": 16424621864,
        "native_file": "libcybersand_native.linux.x86_64.so",
        "native_sha256": "f40a3147e54539359e92b10c0c3f914de0cc91f26eac8b246983892e244ec314",
        "rapier_sha256": application.LINUX_RAPIER_SHA256,
        "engine": {"runtime_sha256": application.LINUX_GODOT_SHA256,
            "version": application.windows.GODOT_VERSION}},
}


def source_hashes(repo, scopes, checkout=False):
    names = subprocess.check_output(["git", "-C", str(repo), "ls-tree", "-r", "--name-only", SOURCE,
        "--", *scopes], timeout=60).decode().splitlines()
    names = [name for name in names if not name.startswith("godot/.godot/")]
    attributes = {name:{} for name in names}
    if checkout:
        rows = subprocess.check_output(["git","-C",str(repo),"check-attr","--source="+SOURCE,
            "-z","text","eol","filter","--stdin"], input=b"\0".join(name.encode() for name in names)+b"\0", timeout=60).split(b"\0")
        require(rows[-1] == b"", "Unterminated source Git attributes")
        for at in range(0,len(rows)-1,3):
            name,key,value = [v.decode() for v in rows[at:at+3]]
            require(name in attributes and key not in attributes[name], "Unexpected source Git attribute")
            attributes[name][key] = value
        require(all(set(v) == {"text","eol","filter"} for v in attributes.values()), "Incomplete source Git attributes")
    raw = subprocess.check_output(["git", "-C", str(repo), "cat-file", "--batch"],
        input="".join(SOURCE+":"+name+"\n" for name in names).encode(), timeout=60)
    stream = io.BytesIO(raw)
    hashes = {}
    for name in names:
        fields = stream.readline().split()
        require(len(fields) == 3 and fields[1] == b"blob", "Missing frozen input: "+name)
        data = stream.read(int(fields[2]))
        require(stream.read(1) == b"\n", "Truncated frozen source")
        if name in application.windows.RAPIER_IMPORT_DESCRIPTORS:
            data = data.replace(b"\r\n", b"\n")
        hashes[name] = ({"git_sha256":hashlib.sha256(data).hexdigest(),
            "windows_crlf_sha256":hashlib.sha256(data.replace(b"\n",b"\r\n")).hexdigest(),
            "text":b"\x00" not in data and b"\r\n" not in data,"attributes":attributes[name]}
            if checkout else hashlib.sha256(data).hexdigest())
    require(not stream.read(), "Unexpected frozen source tail")
    return hashes


def archive_custody(root, entry):
    api = entry["artifact"]
    archive = root / (str(api["id"])+".zip")
    require(sha(archive) == api["digest"].removeprefix("sha256:") == entry["zip_sha256"]
        and archive.stat().st_size == api["size_in_bytes"], "Original artifact bytes differ")
    require(api["workflow_run"]["id"] == RUN and api["workflow_run"]["head_sha"] == SOURCE
        and api["workflow_run"]["head_branch"] == "renaissance/admission-003-native-cadence-006b",
        "Original artifact source/run/branch differs")
    files = {row["path"]: row for row in entry["files"]}
    seen = set()
    with zipfile.ZipFile(archive) as z:
        require(z.testzip() is None, "ZIP CRC failed")
        for member in z.infolist():
            path = PurePosixPath(member.filename)
            require(not path.is_absolute() and ".." not in path.parts and member.filename not in seen,
                "Unsafe or duplicated ZIP member")
            seen.add(member.filename)
            if member.is_dir():
                continue
            actual = root / str(api["id"]) / member.filename
            row = files[member.filename]
            require(actual.stat().st_size == row["bytes"] == member.file_size
                and sha(actual) == row["sha256"] == hashlib.sha256(z.read(member)).hexdigest(),
                "Extracted original observation changed")
    require(set(files) == {n for n in seen if not n.endswith("/")}, "Incomplete ZIP member inventory")
    return {"id": api["id"], "zip_sha256": sha(archive), "bytes": archive.stat().st_size,
        "verified_members": len(files)}


def main(args):
    repo, root, producers = args.repo.resolve(), args.artifacts.resolve(), args.producers.resolve()
    require(subprocess.check_output(["git", "-C", str(repo), "rev-parse", SOURCE+"^{tree}"]).decode().strip() == TREE,
        "Frozen candidate tree differs")
    blob_sha = functools.lru_cache(None)(lambda source, path: original.blob_sha(repo, source, path))
    helper_paths = [TOOLS+"qualification_read_application.py", TOOLS+"qualification_application.py",
        "tools/ci/run_godot_regressions.py", "tools/ci/run_windows_godot_regressions.py"]
    for path in helper_paths:
        require(sha(repo/path) == blob_sha(SOURCE, path), "Replay import differs from frozen helper: "+path)
    profile = json.loads(original.blob(repo, SOURCE, TOOLS+"qualification_windows_profile.json"), object_pairs_hook=original.unique)
    groups = {g["name"]: g["cases"] for g in profile["groups"]}
    cases = {row["name"]: row for group in groups.values() for row in group}
    require(len(cases) == 18 and set(cases) == set(original.JSON_CASES) | set(original.TEXT_CASES), "Original18 population differs")
    for row in cases.values():
        require(blob_sha(original.BASELINE, row["original_fixture_path"]) == row["original_fixture_sha256"]
            == blob_sha(SOURCE, row["original_fixture_path"]), "Original case body changed")
    provenance_path = producers / "16425640956/candidate-provenance.json"
    provenance = load(provenance_path)
    native_inputs = provenance["source_inputs"]
    require(len(native_inputs) == 157 and provenance["source_commit"] == provenance["build_commit"] == SOURCE
        and provenance["source_tree"] == TREE, "Genuine compiled source manifest differs")
    suffixes = {".c", ".cc", ".cpp", ".cxx", ".h", ".hh", ".hpp", ".hxx", ".inc", ".inl", ".tpp"}
    all_native = source_hashes(repo, ["native/include", "native/src", "godot/native_extension"])
    require(native_inputs == {p:s for p,s in all_native.items() if Path(p).suffix in suffixes}, "Compiled source population differs")
    compiled = []
    for platform, runtime in RUNTIME.items():
        binary = producers / str(runtime["native_artifact"]) / runtime["native_file"]
        require(sha(binary) == runtime["native_sha256"], "Genuine binary differs")
        directory = producers / str(runtime["timing_artifact"]) / ("extension-"+platform)
        record = load(directory / "compilation/compilation.json")
        require(record["status"] == "passed" and record["returncode"] == 0 and record["complete"] is True
            and record["source_commit"] == SOURCE and str(record["run_id"]) == str(RUN)
            and str(record["run_attempt"]) == "1" and record["output_sha256"] == runtime["native_sha256"]
            and record["cleanup_error"] is None and not record["surviving_descendants"]
            and not record["terminated_descendants"] and len(record["records"]) == 20
            and len(record["source_sha256"]) == 19, "Fresh compile/link or cleanup failed")
        for unit in record["records"]:
            require(unit["returncode"] == 0 and unit.get("cancelled", False) is False
                and sha(directory/"compilation"/unit["log"]) == unit["log_sha256"], "Fresh compiler row differs")
        for path, value in record["source_sha256"].items():
            relative = path.replace("\\", "/").split("/cybersand/cybersand/", 1)[1]
            require(native_inputs[relative] == value, "Compiled translation unit differs")
        compiled.append({"platform":platform, "native_sha256":sha(binary), "compile_record_sha256":sha(directory/"compilation/compilation.json"),
            "fresh_translation_units":19, "successful_link_steps":1})
    expected_inputs = source_hashes(repo, application.windows.INPUT_SCOPES, checkout=True)
    require(len(expected_inputs) == 2010, "Application input population differs")
    recovery = load(root/"recovery-manifest.json")
    require(recovery["status"] == "passed" and recovery["run_id"] == RUN and recovery["source"] == SOURCE
        and recovery["artifact_count"] == len(recovery["artifacts"]) == 16, "Original artifact recovery incomplete")
    report = {"schema":"cybersand.006b.parent-originals-02ee-replay.v1", "status":"READING", "source":SOURCE, "tree":TREE,
        "run_id":RUN, "reader_sha256":sha(__file__), "imported_frozen_readers":{p:blob_sha(SOURCE,p) for p in helper_paths},
        "source_input_count":157, "application_input_count":2010, "producer_receipts":compiled,
        "groups":[], "artifact_custody":[], "original_mature_qualification":False,
        "full_regression_qualification":False, "performance_admission":False}
    seen = set()
    unions = {(p,m):[] for p in RUNTIME for m in MODES}
    for entry in recovery["artifacts"]:
        report["artifact_custody"].append(archive_custody(root, entry))
        aid = entry["artifact"]["id"]
        base = root/str(aid)/"cadence-originals"
        result = load(base/"qualification.json")
        platform, mode, group = result["requested_platform"], result["requested_mode"], result["group"]
        key = platform, mode, group
        require(platform in RUNTIME and mode in MODES and group in groups and key not in seen, "Repeated or unknown cohort")
        seen.add(key)
        owner = "owner_plus_one" if platform == "windows" else "normal"
        runtime = RUNTIME[platform]
        require(result["status"] == "passed" and result["completed"] is True
            and result["errors"] == result["incomplete_cases"] == result["source_drift"] == []
            and result["source_commit"] == SOURCE and result["source_tree"] == TREE
            and str(result["run_id"]) == str(RUN) and str(result["run_attempt"]) == "1"
            and result["requested_owner_policy"] == owner and result["full_regression_qualification"] is False
            and result["original_mature_qualification"] is False, "Original cohort source/status differs")
        require(result["native_input_sha256"] == native_inputs and set(result["tested_inputs"]) == set(expected_inputs),
            "Complete application or compiled input population differs")
        eol = []
        for path,value in result["tested_inputs"].items():
            if path in (runtime["native_path"],runtime["rapier_path"]):
                require(value == runtime["native_sha256" if path == runtime["native_path"] else "rapier_sha256"], "Materialized runtime input differs")
                continue
            expected = expected_inputs[path]
            if value == expected["git_sha256"]:
                continue
            require(platform == "windows" and expected["text"] is True
                and expected["attributes"]["text"] in ("set","auto")
                and expected["attributes"]["eol"] in ("unspecified","crlf")
                and expected["attributes"]["filter"] == "unspecified"
                and value == expected["windows_crlf_sha256"], "Input differs beyond exact authorized checkout EOL: "+path)
            eol.append({"path":path,"git_sha256":expected["git_sha256"],"observed_sha256":value,
                "exact_source_git_attributes":expected["attributes"]})
        require(len(eol) == (110 if platform == "windows" else 0), "Frozen checkout EOL population differs")
        require(all(result["tested_inputs"][p] == value for p,value in native_inputs.items()), "Actual native source/header bytes differ")
        require(result["godot_identity"] == runtime["engine"], "Pinned Godot engine differs")
        if platform == "windows":
            require(result["runtime_source_commit"] == result["runtime_build_commit"] == SOURCE
                and result["native_source_inputs"] == native_inputs and load(base/"candidate-provenance.json") == provenance
                and result["cybersand_runtime"]["sha256"] == runtime["native_sha256"]
                and result["rapier_runtime"]["sha256"] == runtime["rapier_sha256"]
                and result["runtime_provenance"]["sha256"] == sha(provenance_path), "Windows runtime source differs")
        else:
            rt = result["runtime_qualification"]
            require(rt["source_sha"] == SOURCE and rt["native_sha256"] == runtime["native_sha256"]
                and rt["rapier_sha256"] == runtime["rapier_sha256"] and rt["authority"] == "same-run-build-artifact"
                and rt["manifest_sha256"] == sha(producers/"16424516814/runtime.sha256"), "Linux runtime source differs")
        for field, path in (("runner_sha256",TOOLS+"qualification_application.py"),
            ("profile_sha256",TOOLS+"qualification_windows_profile.json"), ("bridge_sha256",TOOLS+"scheduler_bridge_contract.gd"),
            ("owner_contract_sha256",TOOLS+"scheduler_owner_policy_contract.gd"), ("original_supervisor_sha256","tools/ci/run_godot_regressions.py")):
            require(result[field] == blob_sha(SOURCE,path), "Original harness/contract identity differs")
        names = [r["name"] for r in groups[group]]
        require(result["assigned_cases"] == names and result["executed_case_count"] == len(names)
            and result["original_registry_population"] == 705 and result["original_population_count"] == 18
            and [r["name"] for r in result["results"]] == ["import","native_cadence_bridge_contract","native_owner_policy_contract",*names],
            "Original population/order changed")
        cohort = {"artifact_id":aid,"platform":platform,"mode":mode,"owner_policy":owner,"group":group,
            "qualification_sha256":sha(base/"qualification.json"),"source_checkout_eol":eol,"cases":[]}
        first_command = result["results"][0]["command"]
        path_type = PureWindowsPath if platform == "windows" else PurePosixPath
        launcher, project = first_command[0], first_command[3]
        project_path = path_type(project)
        expected_engine = "Godot_v4.7-stable_win64_console.exe" if platform == "windows" else "Godot_v4.7-stable_linux.x86_64"
        require(path_type(launcher).is_absolute() and path_type(launcher).name == expected_engine
            and project_path.is_absolute() and project_path.parts[-3:] == ("cybersand","cybersand","godot"),
            "Actual launcher/project does not join standard frozen checkout")
        command_prefix = [launcher,"--headless","--path",project]
        cohort["actual_project_path"] = project
        cohort["actual_launcher_path"] = launcher
        for record in result["results"]:
            original.process_success(record)
            require(record["execution_policy"] == profile["execution_policy"] and record["requested_cadence_mode"] == mode
                and record["requested_owner_policy"] == owner, "Original execution policy changed")
            require(record["command"][:4] == command_prefix and record["requires_display"] is False,
                "A case or preflight escaped the actual application project or pinned launcher")
            path = base/record["evidence_directory"]/record["log"]
            require(path.resolve().is_relative_to(base.resolve()) and sha(path) == record["log_sha256"]
                == result["log_sha256"][path.relative_to(base).as_posix()], "Original log custody differs")
            log = path.read_text(errors="strict")
            require(not application.runner.case_diagnostic_error(record["name"],log,0)
                and not re.search(r"\bskipped\b|^\s*SKIP\b",log,re.IGNORECASE|re.MULTILINE), "Original diagnostic policy rejects output")
            if record["role"] == "preflight":
                require(record["timeout_seconds"] == (1200 if record["name"] == "import" else 300), "Original preflight bound changed")
                if record["name"] == "import":
                    require(record["command"] == command_prefix+["--editor","--quit"], "Original import command changed")
                else:
                    is_bridge = record["name"] == "native_cadence_bridge_contract"
                    script = "scheduler_bridge_contract.gd" if is_bridge else "scheduler_owner_policy_contract.gd"
                    flag = "--006b-expected-mode="+mode if is_bridge else "--006b-expected-owner-policy="+owner
                    require(len(record["command"]) == 8 and record["command"][4] == "--script"
                        and path_type(record["command"][5]) == project_path.parent/TOOLS/script
                        and record["command"][6:] == ["--",flag], "Original preflight script/selector command changed")
                if record["name"] == "native_cadence_bridge_contract":
                    parsed = application.read_bridge(path,mode,platform)
                    require(parsed == result["actual_bridge_preflight"] and parsed["checks"] == (50 if mode == "published_poll" else 51), "Actual bridge preflight differs")
                    cohort["bridge_checks"] = parsed["checks"]
                elif record["name"] == "native_owner_policy_contract":
                    parsed = application.read_owner_contract(path,owner,platform)
                    require(parsed == result["actual_owner_policy_preflight"] and parsed["checks"] == (87 if platform == "windows" else 54), "Actual owner lifecycle preflight differs")
                    cohort["owner_checks"] = parsed["checks"]
                continue
            authored = cases[record["name"]]
            command = record["command"]
            basename = PureWindowsPath(command[0]).name if platform == "windows" else Path(command[0]).name
            require(record["role"] == "case" and record["timeout_seconds"] == authored["timeout_seconds"]
                and record["requires_display"] is False and command[1:3] == ["--headless","--path"]
                and command == command_prefix+authored["flags"] and basename == expected_engine,
                "Original case command/watchdog differs")
            parsed = original.case_result(record["name"],log,runtime["native_sha256"],"Windows" if platform == "windows" else "Linux")
            cohort["cases"].append({"name":record["name"],"seconds":record["seconds"],"watchdog_seconds":record["timeout_seconds"],
                "natural_completion":True,"log_sha256":sha(path),"original_result":parsed})
            unions[platform,mode].append(record["name"])
        report["groups"].append(cohort)
    require(len(seen) == 16 and all(Counter(names) == Counter(cases.keys()) for names in unions.values()), "Incomplete72 original population")
    report.update(status="PASS",actual_original_cases=72,actual_cohorts=16,original_cases_per_platform_mode=18,
        full_registry_population=705,actual_preflight_processes=48,
        scope="Retained genuine02ee Windows/Linux original18 cases in two modes plus separately counted lifecycle preflights. Original readers, assertion counts, watchdogs and historical scientific results remain unchanged.")
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(report,indent=2,sort_keys=True)+"\n")
    print(json.dumps({k:report[k] for k in ("status","actual_original_cases","actual_cohorts","source_input_count","application_input_count")}))


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--repo",type=Path,required=True)
    p.add_argument("--artifacts",type=Path,required=True)
    p.add_argument("--producers",type=Path,required=True)
    p.add_argument("--output",type=Path,required=True)
    main(p.parse_args())
