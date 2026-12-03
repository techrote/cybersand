#!/usr/bin/env python3
"""Reread twelve actual shipped Windows native observations; execute no binary.

The spec binds two original hosted artifacts: the completed independent Windows
consumer and a read-only archive observer retaining the three shipped native
bundle members. The latter supplies actual archive bytes, not a replacement
build. Both artifacts and every retained member are hashed before use.
"""
from __future__ import annotations

import argparse
from collections import Counter
import csv
import gzip
import hashlib
import io
import json
import math
from pathlib import Path, PurePosixPath, PureWindowsPath
import shutil
import stat
import subprocess
import sys
import tempfile
import zipfile

SOURCE = "58186571629d0eba0cd9616b14b04b60921c77a5"
TREE = "ded21457c3c6dbdee19a1c0c52032825272bafb5"
CONTROL = "867b31fcb3bee9a7b092e74641e30053fe1bb27a"
RUN, ATTEMPT, REPOSITORY_ID = 47066389080, 1, 1350077435
NATIVE = "aaeb1235e94bd8834f1d3a0b40bc1cb94c8078668c1cee628266465ea7f97b40"
ENGINEERING_ARCHIVE_SHA = "b3b63c00c4574dc2a5ef9fe54cf8ba7bec0da738880467e5f831bec7fa205451"
ENGINEERING_ARCHIVE_BYTES = 2196721808
MANIFEST_SHA = "156752fc56ba5433387ad319caf28264751d7f09bea2dfb15b4f5e1b6fd7da4a"
BUNDLE_MEMBERS = {
    "manifest.json": "73d74d13e399764f8a676311ee2624fb8f721d401ab5a0b782cdd98dd36491dc",
    "control-megaflora-scale.exe": "3c34aa8469f4ab5e50ee8ee7064ee369e7aa1c9d617b559bb1e45553e1444d80",
    "candidate-megaflora-scale.exe": "7e53a548ba2e1050060743d62d67e464c92725cd230fdf894743c3e182e1a14e",
}
EXPECTED_TICKS = {
    "botanical-monument-512x512": 32768,
    "botanical-forest-512x512": 32768,
    "botanical-fungal-512x512": 8192,
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def file_sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def unique(names, suffix):
    matches = [name for name in names if name == suffix or name.endswith("/" + suffix)]
    require(len(matches) == 1, "Expected one original member: " + suffix)
    return matches[0]


def authenticate(definition, expected):
    path = Path(definition["archive"]).resolve(strict=True)
    metadata = definition["metadata"]
    run = metadata.get("workflow_run", {})
    require(not path.is_symlink() and path.is_file(), "Missing original regular archive")
    require(run.get("repository_id") == run.get("head_repository_id") == REPOSITORY_ID,
            "Original artifact repository differs")
    require(run.get("id") == expected["run_id"] and run.get("head_sha") == expected["source_commit"] and
            run.get("head_branch") == expected["branch"] and metadata.get("name") == expected["artifact_name"],
            "Original artifact source, run, branch or exact name differs")
    digest = file_sha(path)
    require(metadata.get("digest") == "sha256:" + digest and metadata.get("size_in_bytes") == path.stat().st_size and
            metadata.get("expired") is False, "Original hosted archive identity differs")
    inventory = {}
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        require(len(names) == len(set(names)), "Duplicate archive member")
        for item in archive.infolist():
            name = item.filename
            mode = (item.external_attr >> 16) & 0xffff
            require(name and "\\" not in name and not PurePosixPath(name).is_absolute() and
                    all(part not in ("", ".", "..") for part in name.rstrip("/").split("/")) and
                    not stat.S_ISLNK(mode) and not item.flag_bits & 1, "Unsafe archive member: " + name)
            if item.is_dir():
                continue
            require(stat.S_IFMT(mode) in (0, stat.S_IFREG), "Nonregular archive member: " + name)
            with archive.open(item) as stream:
                member_sha = hashlib.file_digest(stream, "sha256").hexdigest()
            inventory[name] = {"bytes": item.file_size, "sha256": member_sha}
    return path, inventory, {"artifact_id": metadata["id"], "metadata": metadata,
                             "archive_bytes": path.stat().st_size, "archive_sha256": digest,
                             "regular_members_reread": len(inventory),
                             "regular_member_bytes": sum(row["bytes"] for row in inventory.values())}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--spec", type=Path, required=True)
    parser.add_argument("--repository", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    require(not args.output.exists(), "Review output must be new")
    spec = json.loads(args.spec.read_text())
    root = args.repository.resolve(strict=True)
    require(subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=root, text=True).strip() == SOURCE,
            "Use the frozen final-source verification checkout")
    helper_sha = {}
    for name in ("compare.py", "timing.py", "atlas.py", "review.py", "delivery_contract.py", "owner_tools.py"):
        path = "tools/megaflora_performance/" + name
        raw = (root / path).read_bytes()
        require(raw == subprocess.check_output(["git", "show", SOURCE + ":" + path], cwd=root),
                "Frozen native review helper changed: " + path)
        helper_sha[path] = sha(raw)
    sys.path.insert(0, str(root / "tools/megaflora_performance"))
    import delivery_contract
    import review
    import timing

    consumer_expected = {"source_commit": SOURCE, "run_id": RUN,
                         "branch": "integration/material-renaissance-convergence-002",
                         "artifact_name": f"megaflora-performance-001-independent-windows-{SOURCE}-{RUN}-{ATTEMPT}"}
    consumer_zip, consumer_inventory, consumer_identity = authenticate(spec["consumer"], consumer_expected)
    bundle_zip, bundle_inventory, bundle_identity = authenticate(spec["bundle_observer"], spec["bundle_observer_expected"])
    raw_manifest = Path(spec["engineering_manifest"]).read_bytes()
    if spec["engineering_manifest"].endswith(".gz"):
        raw_manifest = gzip.decompress(raw_manifest)
    require(sha(raw_manifest) == MANIFEST_SHA, "Original engineering raw manifest changed")
    manifest = json.loads(raw_manifest)
    require((manifest["source_commit"], manifest["source_tree"], manifest["native_sha256"]) == (SOURCE, TREE, NATIVE),
            "Original engineering source/runtime differs")
    require(set(timing.QUICK) == set(EXPECTED_TICKS), "Frozen quick population differs")
    for path, digest in helper_sha.items():
        require(manifest["files_sha256"].get("source/" + path) == digest,
                "Actual shipped Python helper differs from the frozen native review input: " + path)

    with tempfile.TemporaryDirectory(prefix="shipped-native-read-", dir=args.output.parent) as temp:
        temporary = Path(temp)
        bundle_directory, native_directory = temporary / "bundle", temporary / "native-comparison"
        bundle_directory.mkdir()
        shipped = {}
        with zipfile.ZipFile(bundle_zip) as archive:
            for name, expected_hash in BUNDLE_MEMBERS.items():
                member = unique(bundle_inventory, "native-comparison/" + name)
                raw = archive.read(member)
                require(sha(raw) == expected_hash == manifest["files_sha256"]["native-comparison/" + name],
                        "Actual shipped native member differs: " + name)
                (bundle_directory / name).write_bytes(raw)
                shipped[name] = {"original_observer_member": member, "bytes": len(raw), "sha256": sha(raw)}
        bundle = json.loads((bundle_directory / "manifest.json").read_text())
        delivery_contract.validate_native_bundle(bundle, {role: bundle_directory / (role + "-megaflora-scale.exe")
                                                        for role in ("control", "candidate")}, root, SOURCE)

        with zipfile.ZipFile(consumer_zip) as archive:
            execution_member = unique(consumer_inventory, "independent-windows/independent-execution.json")
            prefix = execution_member.removesuffix("independent-execution.json")
            execution = json.loads(archive.read(execution_member))
            require(execution.get("schema") == "cybersand.megaflora-performance.independent-package.v1" and
                    execution.get("status") == "passed" and execution.get("source_commit") == SOURCE and
                    execution.get("native_sha256") == NATIVE and execution.get("disposition") == "Draft/HOLD" and
                    execution.get("physical_owner_acceptance") is False, "Actual independent consumer is not a complete exact-source receipt")
            require(execution.get("archive_sha256") == ENGINEERING_ARCHIVE_SHA and
                    execution.get("archive_bytes") == ENGINEERING_ARCHIVE_BYTES and
                    execution.get("package_manifest_sha256") == MANIFEST_SHA,
                    "Consumer did not execute the exact original engineering archive")
            require(all(execution.get(key) is True for key in ("fresh_extraction_path_contains_spaces",
                    "unrelated_working_directory", "shipped_launcher_natural_shutdown")), "Original extraction/launcher conditions missing")
            natural = json.loads(archive.read(prefix + "native-comparison.receipt.json"))
            require(natural == execution["processes"]["native_comparison"] and natural.get("status") == "passed" and
                    type(natural.get("exit_code")) is int and natural["exit_code"] == 0 and
                    type(natural.get("process_id")) is int and natural["process_id"] > 0 and
                    natural.get("timeout_seconds") == 7800 and math.isfinite(natural["elapsed_seconds"]) and
                    0 <= natural["elapsed_seconds"] < 7800, "Native shipped launcher lacks its original natural completion")
            require(sha(archive.read(prefix + "native-comparison.log")) == natural["log_sha256"], "Shipped native launcher log changed")
            command = natural["command"]
            require(len(command) == 6 and PureWindowsPath(command[0]).name == "Compare native performance.cmd" and
                    command[1:3] == ["--noninteractive", "--output"] and command[4:] == ["--workers", "1"],
                    "Shipped native comparison command changed")
            package_root, recorded_output = PureWindowsPath(command[0]).parent, PureWindowsPath(command[3])
            require(not recorded_output.is_relative_to(package_root), "Native comparison did not use an unrelated output directory")
            native_prefix = prefix + "native-comparison/"
            selected = [name for name in consumer_inventory if name.startswith(native_prefix)]
            required_bytes = sum(consumer_inventory[name]["bytes"] for name in selected)
            require(required_bytes + 64 * 1024 * 1024 < shutil.disk_usage(temporary).free, "Insufficient bounded native review space")
            for name in selected:
                target = native_directory / name.removeprefix(native_prefix)
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(archive.read(name))
            report_path = native_directory / "report.json"
            report = json.loads(report_path.read_text())
            require(file_sha(report_path) == execution["native_comparison_sha256"], "Executed native report differs")
            require(report.get("status") == "passed" and report.get("cases") == list(timing.QUICK) and
                    report.get("workers") == [1] and report.get("abba_blocks") == 1 and report.get("native_budget_seconds") == 600,
                    "Original twelve-process quick population or budget changed")
            require(report["bundle_manifest_sha256"] == BUNDLE_MEMBERS["manifest.json"] and
                    report["source_inputs"] == bundle["source_inputs"] and report["builds"] == bundle["builds"],
                    "Actual native execution is not bound to the two shipped binaries")
            require(report["hardware"]["platform"].startswith("Windows"), "Native comparison was not actually executed on Windows")
            diagnostics_member = prefix + "owner-diagnostics/diagnostics.json"
            diagnostics = json.loads(archive.read(diagnostics_member))
            require(diagnostics.get("schema") == "cybersand.megaflora-performance.owner-diagnostics.v1" and
                    diagnostics.get("source_commit") == SOURCE and diagnostics.get("native_sha256") == NATIVE and
                    diagnostics.get("manifest_sha256") == MANIFEST_SHA and diagnostics.get("physical_owner_acceptance") is False,
                    "Actual hardware diagnostics belong to another source or package")
            require(all(diagnostics[field] == report["hardware"][field] for field in ("platform", "machine", "logical_cpus")),
                    "Native and original hardware diagnostics disagree")
            diagnostics_receipt = json.loads(archive.read(prefix + "diagnostics.receipt.json"))
            require(diagnostics_receipt == execution["processes"]["diagnostics"] and
                    diagnostics_receipt.get("status") == "passed" and diagnostics_receipt.get("exit_code") == 0 and
                    diagnostics_receipt.get("timeout_seconds") == 1200 and
                    sha(archive.read(prefix + "diagnostics.log")) == diagnostics_receipt["log_sha256"],
                    "Actual source-bound diagnostics process is incomplete")
            # Frozen owner_tools.py calls Path.resolve(strict=True) before
            # invoking timing.py. On this actual Windows receipt that expands
            # RUNNER~1 to runneradmin. Preserve both observed spellings and
            # allow only this bounded profile-component difference; do not
            # rewrite any source or archive byte or normalize arbitrary paths.
            resolved_package = PureWindowsPath(report["groups"][0]["runs"][0]["process"]["command"][0]).parent.parent
            expected_parts, actual_parts = package_root.parts, resolved_package.parts
            require(len(expected_parts) == len(actual_parts) and len(expected_parts) >= 4 and
                    expected_parts[1].casefold() == actual_parts[1].casefold() == "users" and
                    all(left.casefold() == right.casefold() for index, (left, right) in
                        enumerate(zip(expected_parts, actual_parts)) if index != 2),
                    "Resolved native package differs outside the observed Windows profile spelling")
            profile_names = {expected_parts[2].casefold(), actual_parts[2].casefold()}
            require(len(profile_names) == 1 or profile_names == {"runner~1", "runneradmin"},
                    "Unobserved Windows profile spelling change")
            package_paths = {"recorded_launcher_root": str(package_root), "recorded_resolved_native_root": str(resolved_package),
                "identically_spelled": package_root == resolved_package,
                "binding": "All twelve child commands use one resolved bundle root; actual shipped member hashes and the unchanged load_bundle verification bind its bytes. Frozen owner_tools.py resolves the package before invocation.",
                "arbitrary_path_or_source_normalization_performed": False}
            reduced = review.review(report_path, root, SOURCE)
            groups, count, intervals = [], 0, 0
            for original, group in zip(report["groups"], reduced["groups"], strict=True):
                case = group["case"]
                require(group["workers"] == 1 and group["qualified_comparison"] and group["all_tick_biological_scheduling_work_equal"],
                        "Incomplete or unequal actual native comparison: " + case)
                observations = []
                for initial, run in zip(original["runs"], group["runs"], strict=True):
                    role, sequence, process = run["role"], run["sequence"], run["process"]
                    require(process.get("returncode") == 0 and not process.get("timed_out", False) and
                            process.get("timeout_seconds") == 1800 and math.isfinite(process["wall_seconds"]) and
                            0 <= process["wall_seconds"] < 1800, "Native child did not complete naturally within its original watchdog")
                    require(PureWindowsPath(process["command"][0]) == resolved_package / "native-comparison" / (role + "-megaflora-scale.exe") and
                            PureWindowsPath(process["command"][1]) == recorded_output / "runs" / (case + "-w1") / f"{sequence}-{role}",
                            "Recorded native process did not use its actual shipped member or declared output")
                    result = dict(run["result"], directory=initial["result"]["directory"])
                    require(result == initial["result"], "Raw phase/census reduction differs from original execution report")
                    summary = result["summary"]
                    require(result["complete"] and summary["planned_ticks"] == summary["completed_ticks"] == EXPECTED_TICKS[case] and
                            summary["native_budget_seconds"] == 600 and result["all"]["native_seconds"] <= 600 and
                            summary["width"] == summary["height"] == 512 and summary["configured_workers"] == 1,
                            "Original semantic interval, native budget or extent changed")
                    directory = native_directory / "runs" / (case + "-w1") / f"{sequence}-{role}" / case
                    tick_rows = list(csv.DictReader(io.StringIO(timing.text(directory / "ticks.csv"))))
                    require([int(row["tick"]) for row in tick_rows] == list(range(1, EXPECTED_TICKS[case] + 1)), "Missing or duplicate semantic tick")
                    work = [{k: v for k, v in row.items() if k not in ("native_ns", "observed_workers")} for row in tick_rows]
                    observations.append({"role": role, "sequence": sequence, "binary_sha256": shipped[role + "-megaflora-scale.exe"]["sha256"],
                        "process": process, "summary": summary, "work_sha256": sha(json.dumps(work, sort_keys=True).encode()),
                        "observed_worker_distribution": dict(sorted(Counter(int(row["observed_workers"]) for row in tick_rows).items())),
                        "phases": {phase: result[phase] for phase in ("all", "active", "rest", "rest_nonwrap", "rest_epoch_wraps")}})
                    count += 1
                    intervals += len(tick_rows)
                for key in ("qualified_comparison", "equal_visited_work", "failures", "speedups", "damage_speedups"):
                    require(group[key] == original[key], "Recorded group reduction changed: " + case + ":" + key)
                groups.append({"case": case, "workers": 1, "qualified_comparison": True,
                               "complete_non_time_work_equal": True, "speedups": group["speedups"], "observations": observations})
            require(count == 12 and intervals == 294912, "Incomplete original shipped native population")
            output = {"schema": "cybersand.material-closure-003.shipped-native-independent-review.v1", "status": "passed",
                "source_commit": SOURCE, "source_tree": TREE, "control_source_commit": CONTROL,
                "run_id": RUN, "run_attempt": ATTEMPT, "spec_sha256": file_sha(args.spec), "reviewer_sha256": file_sha(Path(__file__)),
                "frozen_helpers_sha256": helper_sha, "artifacts": {"consumer": consumer_identity, "bundle_observer": bundle_identity},
                "shipped_native_members": shipped, "actual_source_inputs": bundle["source_inputs"], "actual_builds": bundle["builds"],
                "engineering_archive_sha256": ENGINEERING_ARCHIVE_SHA, "engineering_archive_bytes": ENGINEERING_ARCHIVE_BYTES,
                "engineering_manifest_sha256": MANIFEST_SHA, "native_report_sha256": file_sha(report_path),
                "consumer_execution_sha256": consumer_inventory[execution_member]["sha256"], "native_launcher": natural,
                "hardware": report["hardware"], "original_hardware_diagnostics": diagnostics,
                "hardware_diagnostics_sha256": consumer_inventory[diagnostics_member]["sha256"],
                "recorded_package_paths": package_paths,
                "groups": groups, "native_processes_reviewed": count, "native_intervals_reviewed": intervals,
                "original_600_native_and_1800_process_budgets_preserved": True, "shipped_launcher_7800_watchdog_preserved": True,
                "new_native_processes_executed": 0, "physical_owner_acceptance": False, "runtime_publication_performed": False,
                "ordinary_material_tail_requirement_replaced": False,
                "scope": "Independent byte and raw-ledger review of the original twelve shipped Windows native processes. Full package, application and publication admission remain separately reviewed."}
    require(file_sha(consumer_zip) == consumer_identity["archive_sha256"] and file_sha(bundle_zip) == bundle_identity["archive_sha256"],
            "Original artifacts changed during review")
    args.output.write_text(json.dumps(output, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"status": "passed", "native_processes_reviewed": count, "native_intervals_reviewed": intervals,
                      "output": str(args.output)}))


if __name__ == "__main__":
    main()
