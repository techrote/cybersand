#!/usr/bin/env python3
"""Read original final-source qualification bytes; start no native processes."""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import hashlib
import importlib.util
import json
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
import sys
import zipfile

SOURCE = "58186571629d0eba0cd9616b14b04b60921c77a5"
TREE = "ded21457c3c6dbdee19a1c0c52032825272bafb5"
ARCHIVE_SHA = "44ddd0819e684090c868ce2f0ecdbc9126b7234d58e1ec5579d4f7c3603a62a6"
ARCHIVE_BYTES = 5818745
ARTIFACT_ID = 15702551448
JOB_ID = 144114772539

def require(value, message):
    if not value:
        raise ValueError(message)

def digest(data):
    return hashlib.sha256(data).hexdigest()

def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")

def git(root, *args):
    return subprocess.check_output(["git", *args], cwd=root)

def module(path, name):
    spec = importlib.util.spec_from_file_location(name, path)
    require(spec is not None and spec.loader is not None, "Missing frozen validator")
    value = importlib.util.module_from_spec(spec)
    sys.modules[name] = value
    spec.loader.exec_module(value)
    return value

def review(root, archive, output):
    root, archive, output = root.resolve(), archive.resolve(), output.resolve()
    require(not output.exists(), "Use a new evidence directory")
    output.mkdir(parents=True)
    report = {
        "schema": "cybersand.material-closure.final-source-artifact-review.v1",
        "observed_utc": datetime.now(timezone.utc).isoformat(),
        "source_commit": SOURCE, "source_tree": TREE, "artifact_id": ARTIFACT_ID,
        "run_id": 47066389080, "run_attempt": 1, "job_id": JOB_ID,
        "status": "running", "new_native_execution": False, "publication_performed": False,
        "reviewer_sha256": digest(Path(__file__).read_bytes()),
    }
    try:
        require(git(root, "rev-parse", "HEAD").decode().strip() == SOURCE, "Wrong frozen checkout")
        require(git(root, "rev-parse", "HEAD^{tree}").decode().strip() == TREE, "Wrong frozen tree")
        require(not git(root, "status", "--porcelain", "--untracked-files=no").strip(), "Dirty frozen checkout")
        require(archive.stat().st_size == ARCHIVE_BYTES, "Original artifact size differs")
        with archive.open("rb") as stream:
            require(hashlib.file_digest(stream, "sha256").hexdigest() == ARCHIVE_SHA, "Original artifact bytes differ")
        qualification = module(root / "tools/material_renaissance_002/qualification.py", "frozen_closure_native_qualification")
        botanical = module(root / "tools/megaflora002/qualify.py", "frozen_closure_botanical_qualification")
        identity = qualification.custody.source_identity(root)
        require(identity["source_commit"] == SOURCE and identity["source_tree"] == TREE, "Source custody differs")
        inventory = {}
        with zipfile.ZipFile(archive) as zipped:
            names = [row.filename for row in zipped.infolist()]
            require(len(names) == len(set(names)) == len({x.casefold() for x in names}), "Duplicate archive member")
            for item in zipped.infolist():
                name = PurePosixPath(item.filename)
                mode = (item.external_attr >> 16) & 0xFFFF
                require(not name.is_absolute() and ".." not in name.parts and "\\" not in item.filename and
                        not stat.S_ISLNK(mode) and not item.flag_bits & 1, "Unsafe or aliased member")
                if item.is_dir():
                    continue
                require(stat.S_IFMT(mode) in (0, stat.S_IFREG), "Nonregular member")
                h, count = hashlib.sha256(), 0
                with zipped.open(item) as stream:
                    while block := stream.read(1024 * 1024):
                        h.update(block)
                        count += len(block)
                require(count == item.file_size, "Truncated raw member")
                inventory[item.filename] = {"bytes": count, "sha256": h.hexdigest()}
            require(len(inventory) == 624, "Incomplete original member population")
            read = lambda name: json.loads(zipped.read(name))
            def raw_hash(name, expected):
                require(name in inventory and inventory[name]["sha256"] == expected, "Original member changed: " + name)
            def committed_hash(name, expected, canonical=False):
                raw = git(root, "show", SOURCE + ":" + name)
                if canonical:
                    raw = raw.replace(b"\r\n", b"\n")
                require(digest(raw) == expected, "Committed source differs: " + name)
            docs = read("evidence/documentation/preflight.json")
            require(docs["status"] == "passed" and docs["qualified_source"] == docs["checked_commit"] == SOURCE and
                    docs["checked_tree"] == TREE and docs["scope"] == "exact-source-documentation", "Documentation source mismatch")
            require([r["name"] for r in docs["checks"]] ==
                    ["documentation", "historical-integrity", "retrieval-frozen", "retrieval-challenges"], "Documentation population differs")
            for row in docs["checks"]:
                require(row["status"] == "passed" and row["exit_code"] == 0 and row["timed_out"] is False,
                        "Documentation check incomplete")
                raw_hash("evidence/documentation/" + row["log"], row["log_sha256"])
            report["documentation"] = docs
            suites = {}
            for name, sanitized in (("native", False), ("sanitized", True)):
                build_path = "build/renaissance-" + name + "/native-build.json"
                build = read(build_path)
                execution_path = "evidence/" + name + "/native-execution.json"
                execution = read(execution_path)
                require(build["status"] == "built-not-executed" and build["sanitizers"] is sanitized and
                        execution["status"] == "passed" and build["platform"] == execution["platform"] == "linux",
                        "Native build/execution phase differs")
                for value in (build, execution):
                    require(value["source_commit"] == SOURCE and value["source_tree"] == TREE, "Native source differs")
                require(build["native_inputs"] == identity["native_inputs"], "Incomplete native input population")
                raw_hash(build_path, execution["build_sha256"])
                expected_tests = set(qualification.legacy.NATIVE_TESTS)
                for rows in (build["tests"], execution["tests"]):
                    require(len(rows) == len(expected_tests) and {r["name"] for r in rows} == expected_tests,
                            "Omitted or duplicated native test")
                builds = {r["name"]: r for r in build["tests"]}
                for row in execution["tests"]:
                    original = builds[row["name"]]
                    require(row["status"] == "passed" and row["exit_code"] == 0 and
                            row["binary_sha256"] == original["binary_sha256"] and row["timeout_seconds"] == 1200,
                            "Native process did not execute the built binary within its original contract")
                    require(original["build"]["status"] == "passed" and original["build"]["exit_code"] == 0,
                            "Native build failed")
                    raw_hash("evidence/" + name + "/" + row["name"] + ".log", row["log_sha256"])
                    raw_hash("build/renaissance-" + name + "/" + row["name"] + ".build.log", original["build"]["log_sha256"])
                    committed_hash("native/tests/" + row["name"] + ".cpp", original["source_sha256"], True)
                    require(("-fsanitize=address,undefined" in original["build"]["command"]) is sanitized,
                            "Sanitizer build flags differ")
                prefix = "evidence/" + name + "/"
                actual = {n.removeprefix(prefix) for n in inventory if n.startswith(prefix) and n != execution_path}
                require(set(execution["files_sha256"]) == actual, "Incomplete native execution inventory")
                for path, expected in execution["files_sha256"].items():
                    raw_hash(prefix + path, expected)
                suites[name] = {"native_inputs": len(build["native_inputs"]), "executed_tests": len(expected_tests),
                    "compiler": build["compiler_version"].splitlines()[0], "build_report_sha256": inventory[build_path]["sha256"],
                    "execution_report_sha256": inventory[execution_path]["sha256"],
                    "binaries": {r["name"]: r["binary_sha256"] for r in execution["tests"]},
                    "actual_archived_binary_bytes": False}
            report["renaissance_native_suites"] = suites
            receipt = read("evidence/botanical-native/receipt.json")
            require(receipt["source"] == SOURCE and receipt["source_tree"] == TREE and
                    receipt["tracked_source_dirty"] is False and receipt["status"] == "PASS" and
                    receipt["verify_local_reads"] is True and receipt["scale_profile"] == "none", "Botanical execution scope differs")
            trees = ("native/include", "native/src", "native/tests", "native/bench", "godot/native_extension",
                     "tools/megaflora", "tools/megaflora002")
            tracked = git(root, "ls-tree", "-rz", "--name-only", SOURCE, "--", *trees).decode().split("\0")
            inputs = {p for p in tracked if p and Path(p).suffix in (".hpp", ".cpp", ".inc", ".h", ".py")}
            require(set(receipt["inputs"]) == inputs, "Incomplete botanical native input population")
            for path, expected in receipt["inputs"].items():
                committed_hash(path, expected)
            process_names = [r["name"] for r in receipt["processes"]]
            require(len(process_names) == len(set(process_names)), "Duplicate botanical process")
            for row in receipt["processes"]:
                require(row["returncode"] == 0 and not row.get("timeout", False), "Incomplete botanical process")
                raw_hash("evidence/botanical-native/" + row["name"] + ".log", row["log_sha256"])
            expected_runs = {"run-" + n for n in botanical.runner.TESTS} | {"run-megaflora-verified"}
            require({n for n in process_names if n.startswith("run-")} == expected_runs, "Botanical run population differs")
            require(any("-DCYBERSAND_VERIFY_LOCAL_NEIGHBOUR" in str(x) for r in receipt["processes"]
                        if r["name"] == "build-world-verified" for x in r["command"]), "Independent local-read oracle not built")
            pngs = {n.removeprefix("evidence/botanical-native/") for n in inventory
                    if n.startswith("evidence/botanical-native/") and n.endswith(".png")}
            require(set(receipt["native_capture_png_sha256"]) == pngs, "Incomplete botanical PNG population")
            for path, expected in receipt["native_capture_png_sha256"].items():
                raw_hash("evidence/botanical-native/" + path, expected)
            report["botanical_native"] = {"native_and_test_inputs": len(inputs), "all_processes": len(process_names),
                "executed_test_processes": len(expected_runs), "built_only": ["megaflora_gallery", "megaflora_scale"],
                "native_pngs": len(pngs), "compiler": receipt["compiler_identity"].splitlines()[0]}
            core = zipped.read("evidence/core-execution.log").decode()
            require(core.rstrip().endswith("192 tests passed") and len(re.findall(r"^\[pass\]", core, re.M)) == 192,
                    "Core execution footer/population differs")
            catalogue = zipped.read("evidence/current-catalogue-tests.log").decode()
            require(re.search(r"Ran 384 tests in [\d.]+s\s+OK\s*$", catalogue), "Catalogue controls incomplete")
            compatibility = read("evidence/compatibility.json")
            require(compatibility["status"] == "passed" and compatibility["identity_successor"]["to_schema"] == 5 and
                    compatibility["identity_successor"]["existing_cell_bytes"] == 8 and
                    compatibility["identity_successor"]["invalid_id"] == 10, "Catalogue/protected-source contract differs")
            report["catalogue"] = {"schema": 5, "slots": 198, "valid_identities": 197, "reserved_id": 10,
                "persistent_cell_bytes": 8, "core_test_cases": 192, "catalogue_control_cases": 384,
                "catalogue_digest": compatibility["catalogue_digest"], "capability_digest": compatibility["capability_digest"]}
            for name in ("native-work-profile.log", "epoch-certificate.log", "epoch-certificate-sanitized.log",
                         "botanical-residency-sanitized.log"):
                require(name and inventory["evidence/" + name]["bytes"] > 0, "Missing native mechanism log")
            normal = zipped.read("evidence/botanical-native/run-test_botanical_cache_residency.log").decode()
            sanitized = zipped.read("evidence/botanical-residency-sanitized.log").decode()
            require(normal.rstrip().endswith("PASS 7652 checks") and sanitized.rstrip().endswith("PASS 972 checks"),
                    "Residency/refusal population did not complete")
            normal_rows = [json.loads(line) for line in normal.splitlines() if line.startswith("{")]
            sanitizer_rows = [json.loads(line) for line in sanitized.splitlines() if line.startswith("{")]
            report["residency_mechanisms"] = {"normal_checks": 7652, "sanitizer_checks": 972,
                "normal_observations": normal_rows, "sanitizer_observations": sanitizer_rows,
                "sanitizer_unsupported": [r for r in sanitizer_rows if str(r.get("status", "")).startswith("unsupported")],
                "scope": "Allocation refusal/fallback claims use the actual normal allocation-counter lane. ASan interceptor-specific unsupported rows remain unsupported."}
            for name in ("evidence/documentation/preflight.json", "evidence/compatibility.json",
                         "evidence/botanical-native/receipt.json", "evidence/native/native-execution.json",
                         "evidence/sanitized/native-execution.json"):
                target = output / "raw-reports" / name
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(zipped.read(name))
        write(output / "original-raw-member-inventory.json", inventory)
        report.update(status="passed", archive_sha256=ARCHIVE_SHA, archive_bytes=ARCHIVE_BYTES,
            original_members=len(inventory), original_member_bytes=sum(r["bytes"] for r in inventory.values()),
            original_raw_member_inventory_sha256=digest((output / "original-raw-member-inventory.json").read_bytes()),
            scope="Independent read-only replay of original hosted source/build/execution receipts, every raw ZIP member, current Git inputs, complete populations and native capture identities. This review starts no engine or native test and does not rehash omitted executable files; their build/run receipt identities are checked.")
        require(qualification.custody.source_identity(root) == identity, "Source changed during review")
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        write(output / "review.json", report)
    print(json.dumps({k: report[k] for k in ("status", "source_commit", "artifact_id", "original_members")}))

if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--root", type=Path, required=True)
    p.add_argument("--archive", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    a = p.parse_args()
    review(a.root, a.archive, a.output)

