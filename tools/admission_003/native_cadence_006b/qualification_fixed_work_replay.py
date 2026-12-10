#!/usr/bin/env python3
"""Independently join retained actual ABBA observations to their outer custody.

No original receipt is rewritten. The current creation-identity addendum reads
the frozen driver's older derived joins and authenticates the missing field
from the original OS process observation. This admits an equal-work comparison,
not a production selection or original Mature qualification.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import itertools
import json
import math
from pathlib import Path, PureWindowsPath
import re
import subprocess
import sys
import zipfile

from qualification_read_application import require, unique, sha, blob, process_success

SOURCE = "3d15bff1bc6cb6c0016a041f552d9fb77f1de0f9"
TREE = "2137678404f1b41ca3b51fca5507aa1cbeb23f57"
TOOLS = "tools/admission_003/native_cadence_006b/"
WINDOWS_NATIVE = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
LINUX_NATIVE = "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"
WINDOWS_RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
LINUX_RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"
WINDOWS_RAPIER_SHA = "8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22"
LINUX_RAPIER_SHA = "e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e"
ENGINES = {
    "windows": {
        "archive_sha512": "41645a908eb3181d6f2d1201ed7b6d6f095f6a23aaed8903d5d255277cc8d142814f3e6817f865b3cac142c39b8aff99280091d3bbdaa301517730b3ba0522b9",
        "archive_size": 83764371,
        "console_sha256": "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c",
        "runtime_sha256": "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8",
        "version": "4.7.stable.official.5b4e0cb0f",
    },
    "linux": {
        "archive_sha256": "0b1a6c54c2c619c12e169fe9241edda4b81080b519451cec2984bf0d2c6cb73c",
        "archive_size": 75664355,
        "runtime_sha256": "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75",
        "version": "4.7.stable.official.5b4e0cb0f",
    },
}
PLAN = {"fixtures": ["wall", "sand_water"], "workers": [1, 4],
        "modes": ["native_inner_poll", "interruptible_sliced_deadline"],
        "ticks": 600, "warmup": 120, "order": ["A", "B", "B", "A"]}
ADDENDUM_FIELDS = {"independent_process_creation_joins", "legacy_derived_join_rows", "process_creation_authority"}


def load(path):
    path = Path(path)
    require(path.stat().st_size <= 32 * 1024 * 1024, "Unbounded evidence JSON")
    def invalid(value):
        raise ValueError("Non-finite JSON constant: " + value)
    return json.loads(path.read_bytes(), object_pairs_hook=unique, parse_constant=invalid)


def canonical_sha(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()).hexdigest()


def artifact(root, row):
    archive = root / (str(row["id"]) + ".zip")
    require(sha(archive) == row["digest"].removeprefix("sha256:")
            and archive.stat().st_size == row["size"], "GitHub artifact ZIP custody differs")
    count = 0
    with zipfile.ZipFile(archive) as z:
        names = set()
        for member in z.infolist():
            require(member.filename not in names, "Duplicate ZIP member")
            names.add(member.filename)
            if member.is_dir():
                continue
            relative = Path(member.filename)
            require(not relative.is_absolute() and ".." not in relative.parts, "Unsafe retained ZIP member")
            path = root / str(row["id"]) / relative
            require(path.is_file() and path.stat().st_size == member.file_size
                    and sha(path) == hashlib.sha256(z.read(member)).hexdigest(), "Extracted member differs: " + str(relative))
            count += 1
    return {**row, "verified_file_members": count, "archive_and_all_extracted_bytes_verified": True}


def git_hashes(repo, scopes):
    names = subprocess.check_output(["git", "-C", str(repo), "ls-tree", "-r", "--name-only", SOURCE,
        "--", *scopes], timeout=60).decode().splitlines()
    names = sorted(p for p in names if not p.startswith("godot/.godot/"))
    require(len(names) == len(set(names)) == 2006, "Frozen application input population changed")
    attribute_rows = subprocess.check_output(["git", "-C", str(repo), "check-attr", "--source=" + SOURCE,
        "-z", "text", "eol", "filter", "--stdin"], input=b"\0".join(p.encode() for p in names) + b"\0", timeout=60).split(b"\0")
    require(attribute_rows[-1] == b"", "Unterminated Git attribute output")
    attributes = {path: {} for path in names}
    for offset in range(0, len(attribute_rows)-1, 3):
        path, key, value = [v.decode() for v in attribute_rows[offset:offset+3]]
        require(path in attributes and key not in attributes[path], "Unexpected Git attribute row")
        attributes[path][key] = value
    require(all(set(value) == {"text", "eol", "filter"} for value in attributes.values()), "Incomplete Git attribute population")
    stream = io.BytesIO(subprocess.check_output(["git", "-C", str(repo), "cat-file", "--batch"],
        input="".join(SOURCE + ":" + path + "\n" for path in names).encode(), timeout=60))
    result = {}
    for path in names:
        meta = stream.readline().split()
        require(len(meta) == 3 and meta[1] == b"blob", "Missing frozen Git input: " + path)
        data = stream.read(int(meta[2]))
        require(stream.read(1) == b"\n", "Truncated Git batch output")
        result[path] = {"git_sha256": hashlib.sha256(data).hexdigest(),
                        "windows_crlf_sha256": hashlib.sha256(data.replace(b"\n", b"\r\n")).hexdigest(),
                        "text": b"\x00" not in data and b"\r\n" not in data,
                        "attributes": attributes[path]}
    require(not stream.read(), "Extra Git batch output")
    return result


def producer_identity(repo, root, index):
    custody = [artifact(root, index[i]) for i in (16415079597, 16417676469, 16415858515, 16415863862)]
    provenance_path = root / "16415079597/candidate-provenance.json"
    provenance = load(provenance_path)
    native = root / "16415079597/cybersand_native.windows.x86_64.dll"
    require(provenance["kind"] == "source-built-windows-candidate"
            and provenance["source_commit"] == provenance["build_commit"] == SOURCE
            and provenance["source_tree"] == TREE and provenance["artifact"] == WINDOWS_NATIVE
            and provenance["size"] == native.stat().st_size and provenance["sha256"] == sha(native),
            "Genuine Windows producer differs")
    source_inputs = provenance["source_inputs"]
    paths = subprocess.check_output(["git", "-C", str(repo), "ls-tree", "-r", "--name-only", SOURCE,
        "--", "native/include", "native/src", "godot/native_extension"], timeout=60).decode().splitlines()
    suffixes = {".c", ".cc", ".cpp", ".cxx", ".h", ".hh", ".hpp", ".hxx", ".inc", ".inl", ".tpp"}
    require(set(source_inputs) == {p for p in paths if Path(p).suffix in suffixes} and len(source_inputs) == 155,
            "Genuine compiled-input inventory changed")
    for path, digest in source_inputs.items():
        require(hashlib.sha256(blob(repo, SOURCE, path)).hexdigest() == digest, "Compiled source differs: " + path)
    linux = root / "16417676469"
    require((linux / "source-sha.txt").read_text().strip() == SOURCE, "Linux producer source differs")
    manifest = {}
    for line in (linux / "runtime.sha256").read_text().splitlines():
        digest, name = line.split()
        require(name not in manifest and sha(linux / name) == digest, "Linux runtime manifest differs")
        manifest[name] = digest
    require(set(manifest) == {"libcybersand_native.linux.x86_64.so", "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"}
            and manifest["libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"] == LINUX_RAPIER_SHA,
            "Linux runtime population or Rapier differs")
    builds = []
    for platform, aid in (("windows", "16415858515"), ("linux", "16415863862")):
        directory = root / aid / ("extension-" + platform)
        receipt = load(directory / "receipt.json")
        compiled = load(directory / "compilation/compilation.json")
        binary = native if platform == "windows" else linux / "libcybersand_native.linux.x86_64.so"
        require(receipt["status"] == "passed" and receipt["complete"] is True and receipt["natural_completion"] is True
                and type(receipt["returncode"]) is int and receipt["returncode"] == 0
                and receipt["timed_out"] is False and receipt["timeout_seconds"] == 3600
                and receipt["source"]["commit"] == SOURCE and receipt["source"]["tree"] == TREE,
                "Genuine producer failed or differs")
        require(sha(directory / receipt["log"]) == receipt["log_sha256"], "Producer log custody differs")
        require(compiled["source_commit"] == SOURCE and compiled["status"] == "passed" and compiled["complete"] is True
                and compiled["returncode"] == 0 and compiled["jobs"] == 2 and compiled["signal"] is None
                and compiled["cleanup_error"] is None and not compiled["surviving_descendants"]
                and not compiled["terminated_descendants"] and len(compiled["records"]) == 20
                and len(compiled["source_sha256"]) == 19 and compiled["output_sha256"] == sha(binary),
                "Actual compilation/link/cleanup or output identity differs")
        for row in compiled["records"]:
            require(row["returncode"] == 0 and row.get("cancelled", False) is False
                    and sha(directory / "compilation" / row["log"]) == row["log_sha256"], "Compiler command/log differs")
        for path, digest in compiled["source_sha256"].items():
            require(source_inputs[path.split("/cybersand/cybersand/", 1)[1]] == digest, "Compiled translation-unit identity differs")
        builds.append({"platform": platform, "receipt_sha256": sha(directory / "receipt.json"),
                       "compilation_sha256": sha(directory / "compilation/compilation.json"),
                       "native_sha256": sha(binary), "compiler": compiled["original_command"][0],
                       "compile_units": 19, "link_steps": 1, "natural_completion": True, "cleanup_confirmed": True})
    return {"artifact_custody": custody, "source_inputs": source_inputs, "builds": builds,
            "windows_native_sha256": sha(native), "windows_native_bytes": native.stat().st_size,
            "windows_manifest_sha256": sha(provenance_path), "linux_manifest_sha256": sha(linux / "runtime.sha256"),
            "linux_native_sha256": sha(linux / "libcybersand_native.linux.x86_64.so"),
            "linux_native_bytes": (linux / "libcybersand_native.linux.x86_64.so").stat().st_size}


def validate_outer(document, platform, graphical, inputs, producer, driver_sha, reader_sha):
    require(document["schema"] == "cybersand.006b.fixed-work-campaign.v1" and document["status"] == "passed"
            and document["errors"] == [] and document["full_qualification"] is False
            and document["original_mature_qualification"] is False and document["production_selection"] is False,
            "Campaign completion/scope differs")
    require(document["run_id"] == "48569329047" and document["run_attempt"] == "1"
            and document["graphical_requested"] is graphical and document["plan"] == PLAN,
            "Campaign assignment/source run differs")
    require(all(type(v) is int for v in document["plan"]["workers"])
            and type(document["plan"]["ticks"]) is int and type(document["plan"]["warmup"]) is int,
            "Campaign plan integer scalar types")
    require(document["source"]["commit"] == SOURCE and document["source"]["tree"] == TREE
            and set(document["source"]) == {"commit", "tree", "inputs"}, "Application source identity differs")
    require(document["driver_sha256"] == driver_sha and document["reader_sha256"] == reader_sha,
            "Frozen collection/reader source differs")
    require(document["engine"] == ENGINES[platform], "Pinned engine identity differs")
    host = document["host"]
    require(type(host["cpu_count"]) is int and host["cpu_count"] == 4 and type(host["process_id"]) is int
            and host["process_id"] > 0 and all(type(host[k]) is str and host[k] for k in ("hostname", "system", "runner_name")),
            "Actual hosted execution identity differs")
    require(document["execution_budget"] == {"admission": "full-case-watchdog-plus-readback-cleanup-and-terminal-reserve",
            "execution_seconds": 16800, "terminal_reserve_seconds": 900.0}, "Original campaign execution budget changed")
    runtime = document["runtime"]
    native_path, rapier_path = (WINDOWS_NATIVE, WINDOWS_RAPIER) if platform == "windows" else (LINUX_NATIVE, LINUX_RAPIER)
    native_sha = producer[platform + "_native_sha256"]
    rapier_sha = WINDOWS_RAPIER_SHA if platform == "windows" else LINUX_RAPIER_SHA
    if platform == "windows":
        require(runtime["runtime_source_commit"] == runtime["runtime_build_commit"] == SOURCE
                and runtime["native_source_inputs"] == producer["source_inputs"]
                and runtime["cybersand_runtime"] == {"path": WINDOWS_NATIVE, "size": producer["windows_native_bytes"], "sha256": native_sha}
                and runtime["rapier_runtime"] == {"path": WINDOWS_RAPIER, "size": 9985536, "sha256": rapier_sha}
                and runtime["runtime_provenance"] == {"path": "source-built-candidate-provenance.json", "sha256": producer["windows_manifest_sha256"]},
                "Actual Windows runtime does not join genuine producer")
    else:
        require(runtime["authority"] == "same-run-build-artifact" and runtime["source_sha"] == SOURCE
                and runtime["native_sha256"] == native_sha and runtime["rapier_sha256"] == rapier_sha
                and runtime["manifest_sha256"] == producer["linux_manifest_sha256"], "Actual Linux runtime does not join genuine producer")
    observed = document["source"]["inputs"]
    require(set(observed) == set(inputs), "Application source-input population changed")
    eol = []
    for path, digest in observed.items():
        if path in (native_path, rapier_path):
            require(digest == (native_sha if path == native_path else rapier_sha), "Materialized runtime source-input differs")
        elif digest != inputs[path]["git_sha256"]:
            require(platform == "windows" and inputs[path]["text"] is True
                    and inputs[path]["attributes"]["text"] in ("set", "auto")
                    and inputs[path]["attributes"]["eol"] in ("unspecified", "crlf")
                    and inputs[path]["attributes"]["filter"] == "unspecified"
                    and digest == inputs[path]["windows_crlf_sha256"], "Application input differs beyond exact checkout EOL: " + path)
            eol.append({"path": path, "git_sha256": inputs[path]["git_sha256"], "observed_sha256": digest,
                        "exact_source_git_attributes": inputs[path]["attributes"]})
    require(len(eol) == (110 if platform == "windows" else 0), "Frozen checkout EOL population differs")
    for path, digest in producer["source_inputs"].items():
        require(observed[path] == digest, "Application native headers differ from compiled inputs")
    binaries = document["binary_identity"]
    require(set(binaries) == {"native", "rapier", "godot_engine", "godot_launcher"}, "Runtime binary population differs")
    expected = {"native": (native_sha, producer[platform + "_native_bytes"]),
                "rapier": (rapier_sha, 9985536 if platform == "windows" else 117219088),
                "godot_engine": (ENGINES[platform]["runtime_sha256"], 178485256 if platform == "windows" else 144186224),
                "godot_launcher": (ENGINES[platform].get("console_sha256", ENGINES[platform]["runtime_sha256"]),
                                   198152 if platform == "windows" else 144186224)}
    path_type = PureWindowsPath if platform == "windows" else Path
    for name, (digest, size) in expected.items():
        row = binaries[name]
        require(set(row) == {"path", "sha256", "bytes"} and row["sha256"] == digest
                and type(row["bytes"]) is int and row["bytes"] == size
                and type(row["path"]) is str and path_type(row["path"]).is_absolute(), "Actual binary pin differs: " + name)
    expected_groups = list(itertools.product(PLAN["fixtures"], PLAN["workers"], PLAN["modes"]))
    require(len(document["groups"]) == len(expected_groups), "Campaign group population changed")
    project = path_type(document["groups"][0]["project_path"])
    require(project.is_absolute() and path_type(binaries["native"]["path"]) == project.parent / native_path
            and path_type(binaries["rapier"]["path"]) == project.parent / rapier_path,
            "Hashed native/Rapier paths differ from the launched actual application project")
    require(len({g["project_path"] for g in document["groups"]}) == 1
            and len({g["evidence_root"] for g in document["groups"]}) == 1, "Campaign application/evidence root changed")
    for number, (group, triple) in enumerate(zip(document["groups"], expected_groups), 1):
        require((group["fixture"], group["workers"], group["candidate_mode"]) == triple
                and type(group["workers"]) is int and type(group["group_index"]) is int and group["group_index"] == number
                and group["ticks"] == 600 and type(group["ticks"]) is int and group["warmup"] == 120
                and type(group["warmup"]) is int and group["platform"] == platform and group["graphical"] is graphical
                and group["status"] == "passed", "Assigned group recipe/order/status differs")
    return {"application_inputs": len(observed), "compiled_inputs": len(producer["source_inputs"]),
            "exact_windows_checkout_crlf_representations": eol,
            "checkout_eol_scope": "Exact whole-file LF-to-CRLF byte representation only; original stored hashes retained; no physical result normalization",
            "materialized_runtime_inputs": [native_path, rapier_path]}


def inspect_process(fixed, record, directory, expected_name, seconds, platform, binaries):
    process_success(record)
    require(record["name"] == expected_name and record["timeout_seconds"] == seconds
            and record["timeout_diagnostic_error"] is None and record["timeout_diagnostics"] is None,
            "Original watchdog/timeout diagnostics differ")
    policy = record["execution_policy"]
    require(policy["scale"] == 1.0 and policy["sha256"] == "9eaec2e6318073bff7cfbac209d2d959a751b85ffd63cb94c147e9be237516dc",
            "Original execution policy differs")
    require(Path(record["log"]).name == record["log"], "Original log escaped assigned directory")
    log = directory / record["log"]
    require(sha(log) == record["log_sha256"], "Actual original-supervisor log changed")
    text = log.read_text(errors="strict")
    require(not fixed.runner.case_diagnostic_error(expected_name, text, record["returncode"])
            and not re.search(r"\bSKIP(?:PED)?\b", text, re.IGNORECASE), "Original diagnostic/skip policy rejected log")
    require("Godot Engine v4.7.stable.official.5b4e0cb0f" in text, "Actual pinned Godot banner missing")
    if expected_name != "import" and platform == "windows":
        engine = record["engine_process"]
        require(engine["available"] is True and engine["errors"] == []
                and engine["schema"] == "cybersand.workbench.engine-process.v1"
                and engine["executable"] == binaries["godot_engine"]["path"]
                and engine["launcher_executable"] == binaries["godot_launcher"]["path"]
                and engine["parent_pid"] == engine["launcher_pid"] == record["pid"]
                and type(engine["start_id"]) is int and type(engine["launcher_start_id"]) is int
                and 0 < engine["launcher_start_id"] <= engine["start_id"], "Actual engine-child binary/creation join differs")
    return {"log_sha256": sha(log), "process_seconds": record["seconds"], "natural_completion": True,
            "timeout_seconds": seconds, "observed_process_tree_cpu_seconds": record.get("process_tree_resources", {}).get("observed_cpu_seconds"),
            "process_tree_cpu_scope": "Whole supervised case including startup and final hash; not aligned to the 600-tick native accounting interval"}


def main(args):
    repo, root = args.repo.resolve(), args.artifacts.resolve()
    require(subprocess.check_output(["git", "-C", str(repo), "rev-parse", SOURCE + "^{tree}"], timeout=60).decode().strip() == TREE,
            "Frozen application tree differs")
    sys.path.insert(0, str(repo / TOOLS))
    import run_fixed_work as fixed
    index = {r["id"]: r for r in load(root / "artifact-index.json")}
    require(len(index) >= 16, "Retained artifact index incomplete")
    producer = producer_identity(repo, root, index)
    inputs = git_hashes(repo, fixed.windows.INPUT_SCOPES)
    driver_sha = hashlib.sha256(blob(repo, SOURCE, TOOLS + "run_fixed_work.py")).hexdigest()
    reader_sha = hashlib.sha256(blob(repo, SOURCE, TOOLS + "read_fixed_work.py")).hexdigest()
    require(sha(fixed.read_fixed_work.__file__) == reader_sha, "Current raw-value reader changed from collection")
    require(sha(fixed.runner.__file__) == hashlib.sha256(blob(repo, SOURCE, "tools/ci/run_godot_regressions.py")).hexdigest(),
            "Original process diagnostic implementation changed")
    report = {"schema": "cybersand.006b.independent-fixed-work-outer-replay.v1", "status": "READING",
              "source": SOURCE, "tree": TREE, "reader_sha256": sha(__file__),
              "shared_original_reader_sha256": sha(Path(__file__).with_name("qualification_read_application.py")),
              "current_group_validator_sha256": sha(fixed.__file__), "original_driver_sha256": driver_sha,
              "raw_value_reader_sha256": reader_sha, "producer": producer, "campaigns": [],
              "production_selection": False, "original_mature_qualification": False,
              "scope": "Independent retained-artifact/source/producer/raw/log/process-creation join; all adverse observations retained",
              "interpretation_limits": ["Only two actual observations per arm per group", "External host contention is not controlled by ABBA",
                  "Windows GetThreadTimes accounting is coarse; no fine CPU or energy guarantee", "No timer-expiration attribution from application wait brackets",
                  "Neither opt-in mode receives original Mature completion credit from this companion"]}
    for aid, platform, graphical in ((16418587066, "windows", False), (16418467629, "linux", False), (16419680535, "windows", True)):
        custody = artifact(root, index[aid])
        base = root / str(aid) / "cadence-fixed-work"
        path = base / "fixed-work-campaign.json"
        document = load(path)
        outer = validate_outer(document, platform, graphical, inputs, producer, driver_sha, reader_sha)
        row = {"artifact": custody, "platform": platform, "graphical": graphical, "host": document["host"],
               "original_campaign_sha256": sha(path), "original_driver_sha256": document["driver_sha256"],
               "outer_identity": outer, "groups": [], "old_records_modified": False}
        row["import"] = inspect_process(fixed, document["import"], base / "00-import", "import", 1200,
                                         platform, document["binary_identity"])
        expected_import = [document["binary_identity"]["godot_launcher"]["path"], "--headless", "--path",
                           document["groups"][0]["project_path"], "--editor", "--quit"]
        require(document["import"]["command"] == expected_import, "Original import command differs")
        executions, process_lifetimes = set(), set()
        for group in document["groups"]:
            comparison = fixed.validate_campaign_group(group, document["source"], document["engine"], document["runtime"],
                document["host"], document["binary_identity"], replay_root=base)
            require({k: v for k, v in comparison.items() if k not in ADDENDUM_FIELDS} == group["comparison"],
                    "Original derived comparison differs on independent replay")
            result = {"fixture": group["fixture"], "workers": group["workers"], "mode": group["candidate_mode"],
                      "comparison": comparison, "executions": []}
            for record, join in zip(group["executions"], comparison["independent_process_creation_joins"]):
                execution = record["execution_id"]
                require(re.fullmatch(r"[0-9a-f]{32}", execution) is not None and execution not in executions,
                        "Repeated/malformed execution identity across campaign")
                executions.add(execution)
                lifetime = (join["native_owner_process_id"], join["native_owner_start_id"])
                require(lifetime not in process_lifetimes, "Reused actual process lifetime across campaign")
                process_lifetimes.add(lifetime)
                raw_name = (PureWindowsPath(record["raw_file"]) if platform == "windows" else Path(record["raw_file"])).parent.name
                directory = base / raw_name
                process = inspect_process(fixed, record["process"], directory, "test_native_cadence_fixed_work", 240,
                                          platform, document["binary_identity"])
                raw = directory / "actual-fixed-work.json"
                rb = record["readback"]
                require(sha(raw) == rb["raw_sha256"], "Original raw bytes changed")
                result["executions"].append({"execution_id": execution, "arm": record["requested_arm"],
                    "raw_sha256": sha(raw), "native_process_join": join, "process": process,
                    **{k: rb[k] for k in ("identity_sha256", "elapsed_seconds", "native_start_cadence_hz",
                        "worker_cpu_ms", "worker_cpu_percent_of_core", "native_computation_ms", "native_start_intervals_ms",
                        "deadline_error_ms", "backlog_resets", "fixed_schedule_drift_ms", "application_frame_intervals_ms",
                        "shutdown_ms", "native_wait_path_witness")}})
            row["groups"].append(result)
        require(len(executions) == len(process_lifetimes) == 32, "Actual campaign process population incomplete")
        row.update(status="PASSED", actual_distinct_processes=32, measured_native_ticks=32*600,
                   warmup_native_ticks=32*120, original_derived_values_reproduced=True)
        report["campaigns"].append(row)
    report.update(status="PASSED", campaigns_replayed=3, balanced_groups_replayed=24, actual_processes_replayed=96,
                  measured_native_ticks=57600, warmup_native_ticks=11520)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    require(not args.output.exists(), "Refusing to overwrite independent evidence")
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n")
    print(json.dumps({"status": report["status"], "groups":24, "processes":96,
                      "output": str(args.output), "sha256":sha(args.output)}))
    return 0


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--repo", type=Path, required=True)
    p.add_argument("--artifacts", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    raise SystemExit(main(p.parse_args()))
