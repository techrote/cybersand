#!/usr/bin/env python3
"""Verify complete applicable Windows execution across independent CI shards.

This is a source/coverage/log-byte reducer, not an alternative runtime test.
"""
import argparse
from collections import Counter
import hashlib
import io
import json
import ntpath
import re
from pathlib import Path
import subprocess
import traceback

import execution_policy
import godot_attempt_custody
import verify_godot_shard_command
import _architecture_campaign_context as architecture_context
import run_godot_regressions as runner
from verify_retained_play_readback import same_json
from performance_history import strict_json


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def source_contract(root: Path, source_sha: str, shard_count: int, native_candidate: Path | None = None) -> dict:
    import run_windows_godot_regressions as windows

    # Source discovery, attributes and blob reads share one operation allowance;
    # additional inputs must not create a sequence of per-file watchdogs.
    with windows.metadata_budget():
        return _source_contract(root, source_sha, shard_count, native_candidate)


def source_input_hashes(root: Path, paths: list[str], required_lfs: set[str]) -> dict:
    """Allow only committed bytes or their declared Windows checkout form."""
    import run_windows_godot_regressions as windows

    require(bool(paths) and len(paths) == len(set(paths))
            and all("\n" not in path and "\r" not in path for path in paths),
            "invalid source input paths")
    def git_input(arguments: list[str], payload: bytes) -> bytes:
        return subprocess.check_output(["git", "-C", str(root), *arguments],
            input=payload, timeout=windows.metadata_remaining())

    attributes = git_input(["check-attr", "--source=HEAD", "-z", "--stdin", "text", "eol", "filter"],
        b"\0".join(path.encode("utf-8") for path in paths) + b"\0").split(b"\0")
    require(attributes.pop() == b"" and len(attributes) == 9 * len(paths),
            "incomplete committed source attributes")
    by_path = {path: {} for path in paths}
    for offset in range(0, len(attributes), 3):
        path, name, value = (part.decode("utf-8") for part in attributes[offset:offset + 3])
        require(path in by_path and name not in by_path[path], "duplicate or foreign source attribute")
        by_path[path][name] = value

    blobs = io.BytesIO(git_input(["cat-file", "--batch"],
        b"\n".join(("HEAD:" + path).encode("utf-8") for path in paths) + b"\n"))
    hashes = {}
    for path in paths:
        header = re.fullmatch(rb"[0-9a-f]{40,64} blob ([0-9]+)\n", blobs.readline())
        require(header is not None, "missing committed source blob: " + path)
        size = int(header[1]); data = blobs.read(size)
        require(len(data) == size and blobs.read(1) == b"\n", "truncated source blob: " + path)
        attributes = by_path[path]
        require(set(attributes) == {"text", "eol", "filter"}, "missing source attributes: " + path)
        digest = hashlib.sha256(data).hexdigest()
        permitted = {digest}
        if attributes["filter"] == "lfs":
            pointer = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\n"
                rb"oid sha256:([0-9a-f]{64})\nsize [0-9]+\n", data)
            require(pointer is not None, "noncanonical source LFS input: " + path)
            permitted = {pointer[1].decode()} | (set() if path in required_lfs else {digest})
        elif path in windows.RAPIER_IMPORT_DESCRIPTORS:
            # The execution collector canonicalizes only these regenerated
            # descriptors. Original raw logs and all other hashes stay exact.
            permitted = {hashlib.sha256(data.replace(b"\r\n", b"\n")).hexdigest()}
        elif attributes["text"] != "unset" and b"\0" not in data:
            if attributes["eol"] == "crlf":
                permitted = {hashlib.sha256(data.replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")).hexdigest()}
            elif attributes["eol"] == "unspecified" and b"\r" not in data:
                permitted.add(hashlib.sha256(data.replace(b"\n", b"\r\n")).hexdigest())
        hashes[path] = sorted(permitted)
    require(not blobs.read(), "extra committed source blob output")
    windows.metadata_remaining()
    return hashes


def _source_contract(root: Path, source_sha: str, shard_count: int, native_candidate: Path | None = None) -> dict:
    """Derive authority from the exact checkout, never from shard reports.

    The reducer need not materialize either LFS DLL. Compare committed LFS
    object identities and the original archived manifest, not synthetic bytes.
    Actual runtime execution and artifact/run custody remain separate checks.
    """
    import run_godot_regressions as runner
    import run_windows_godot_regressions as windows

    require(windows.git(root, "rev-parse", "HEAD").decode().strip() == source_sha,
            "coverage checkout differs from expected source")
    windows.git(root, "diff", "--exit-code", "HEAD", "--", *windows.INPUT_SCOPES,
                ":!godot/.godot")
    tree = windows.git(root, "rev-parse", "HEAD^{tree}").decode().strip()
    cases = runner.discover_cases(root)
    selected = [case for case in cases if architecture_context.windows_applicable(case)]
    excluded = [case.name for case in cases if not architecture_context.windows_applicable(case)]
    require(bool(selected), "source discovery has no applicable Windows cases")
    shards, _ = runner.build_shard_plan(selected, shard_count)
    if native_candidate is None:
        raw_manifest = windows.git(root, "show", "HEAD:" + windows.PROVENANCE)
        manifest = json.loads(raw_manifest)
    else:
        import native_candidate_identity as identity
        manifest = identity.verify(root, native_candidate)
        raw_manifest = (native_candidate / identity.NAME).read_bytes()
    require(manifest.get("schema_version") == 1
            and manifest.get("artifact") == windows.NATIVE,
            "unexpected source runtime manifest")
    inputs = manifest.get("source_inputs", {})
    require(bool(inputs) and set(inputs) == windows.native_input_paths(root),
            "source runtime manifest does not cover current native inputs")
    for relative, digest in inputs.items():
        content = (root / relative).read_bytes().replace(b"\r\n", b"\n")
        require(hashlib.sha256(content).hexdigest() == digest,
                "source runtime manifest is stale: " + relative)
    binaries = {}
    for relative in (windows.NATIVE, windows.RAPIER):
        pointer = windows.git(root, "show", "HEAD:" + relative)
        match = re.fullmatch(
            rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n",
            pointer,
        )
        require(match is not None, "noncanonical source LFS pointer: " + relative)
        binaries[relative] = {"path": relative, "sha256": match[1].decode(),
                              "size": int(match[2])}
    if native_candidate is not None:
        binaries[windows.NATIVE] = {"path": windows.NATIVE, "sha256": manifest["sha256"], "size": manifest["size"]}
    require(binaries[windows.NATIVE]["sha256"] == manifest.get("sha256")
            and binaries[windows.NATIVE]["size"] == manifest.get("size"),
            "source native pointer differs from runtime manifest")
    require(binaries[windows.RAPIER]["sha256"] == windows.RAPIER_SHA256,
            "source Rapier pointer differs from selected pin")
    tracked = windows.git(root, "ls-files", "-z", "--", *windows.INPUT_SCOPES).decode().split("\0")
    paths = sorted(p for p in tracked if p and not p.startswith("godot/.godot/"))
    input_hashes = source_input_hashes(root, paths, {windows.NATIVE, windows.RAPIER})
    if native_candidate is not None:
        input_hashes[windows.NATIVE] = [manifest["sha256"]]
    return {
        "execution_policy": execution_policy.identity(),
        "source_tree": tree,
        "all_discovered_case_count": len(cases),
        "applicable_case_count": len(selected),
        "applicable_cases": [case.name for case in selected],
        "out_of_scope_graphical_cases": excluded,
        "plans": [[runner.case_dict(case) for case in shard] for shard in shards],
        "runtime_source_commit": manifest["source_commit"],
        "runtime_build_commit": manifest["build_commit"],
        "runtime_provenance": {"path": windows.PROVENANCE if native_candidate is None else "source-built-candidate-provenance.json",
                               "sha256": hashlib.sha256(raw_manifest).hexdigest()},
        "native_source_inputs": inputs,
        "cybersand_runtime": binaries[windows.NATIVE],
        "rapier_runtime": binaries[windows.RAPIER],
        "godot_version": windows.GODOT_VERSION,
        "godot_archive_sha512": windows.GODOT_SHA512,
        "tested_input_paths": paths,
        "tested_input_sha256": input_hashes,
    }


def verify_source_report(report: dict, directory: Path, expected: dict, index: int) -> None:
    """Bind one report to an independently derived source and test inventory."""
    for key in ("source_tree", "all_discovered_case_count", "applicable_case_count",
                "applicable_cases", "out_of_scope_graphical_cases", "runtime_source_commit",
                "runtime_build_commit", "runtime_provenance", "native_source_inputs",
                "cybersand_runtime", "rapier_runtime", "godot_version"):
        require(key in expected and report.get(key) == expected[key],
                f"source-derived {key} mismatch: {directory}")
    plan = expected["plans"][index]
    require(report.get("case_plan") == plan
            and report.get("assigned_cases") == [case["name"] for case in plan],
            f"source-derived shard plan mismatch: {directory}")
    raw = directory / "runtime-provenance.json"
    require(raw.is_file() and not raw.is_symlink()
            and hashlib.sha256(raw.read_bytes()).hexdigest() == expected["runtime_provenance"]["sha256"],
            f"missing or changed original runtime manifest: {directory}")
    godot = report.get("godot_identity")
    require(isinstance(godot, dict) and godot.get("version") == expected["godot_version"]
            and godot.get("archive_sha512") == expected["godot_archive_sha512"]
            and type(godot.get("archive_size")) is int and godot["archive_size"] > 0
            and all(isinstance(godot.get(k), str) and re.fullmatch(r"[0-9a-f]{64}", godot[k])
                    for k in ("console_sha256", "runtime_sha256")),
            f"missing or wrong pinned Godot identity: {directory}")
    tested = report.get("tested_inputs")
    require(isinstance(tested, dict) and sorted(tested) == expected["tested_input_paths"]
            and set(expected["tested_input_sha256"]) == set(tested)
            and all(isinstance(digest, str) and digest in expected["tested_input_sha256"][path]
                    for path, digest in tested.items()),
            f"missing or changed source input inventory: {directory}")
    results = report.get("results")
    require(isinstance(results, list) and all(isinstance(row, dict) for row in results),
            f"invalid execution records: {directory}")
    preflight = {"name": "import", "flags": ["--editor", "--quit"],
        "timeout_seconds": execution_policy.watchdog_seconds("godot_import_seconds"),
        "requires_display": False}
    planned = [("preflight", preflight), *(("case", case) for case in plan)]
    require(len(results) == len(planned), f"source-derived case result count mismatch: {directory}")
    host_paths = None
    import run_godot_regressions as runner
    for result, (role, case) in zip(results, planned):
        command = result.get("command")
        require(result.get("name") == case["name"] and result.get("role") == role
                and same_json(result.get("timeout_seconds"), case["timeout_seconds"])
                and result.get("requires_display") is case["requires_display"]
                and isinstance(command, list) and len(command) >= 4
                and all(isinstance(part, str) and part for part in command),
                f"source-derived command or watchdog mismatch: {directory}")
        require(command.count("--path") == 1 and command.index("--path") + 1 < len(command),
                f"source-derived command or watchdog mismatch: {directory}")
        project_index = command.index("--path") + 1
        project = command[project_index]
        direct_restart = case["name"] in runner.maintenance_context.NAMES
        executable = "Godot_v4.7-stable_win64.exe" if direct_restart else "Godot_v4.7-stable_win64_console.exe"
        require(ntpath.isabs(command[0]) and ntpath.basename(command[0]) == executable
                and ntpath.isabs(project) and ntpath.basename(project) == "godot"
                and ".." not in command[0].replace("\\", "/").split("/")
                and ".." not in project.replace("\\", "/").split("/"),
                f"source-derived command or watchdog mismatch: {directory}")
        paths = (ntpath.dirname(command[0]), project)
        if direct_restart:
            require(result.get("executable_sha256") == godot["runtime_sha256"],
                    f"direct restart engine differs from pinned archive: {directory}")
        require(host_paths is None or paths == host_paths, f"inconsistent original Windows command roots: {directory}")
        host_paths = paths
        source_case = runner.Case(case["name"], tuple(case["flags"]), case["timeout_seconds"], 0, case["requires_display"])
        expected_command = verify_godot_shard_command.shard_case_command(
            command[0], source_case, "win32", project, index, directory)
        require(command == expected_command, f"source-derived command or watchdog mismatch: {directory}")
        require(same_json(result.get("execution_policy"), expected["execution_policy"]),
                f"source-derived execution policy mismatch: {directory}")
    require(all(type(row.get("returncode")) is int and row["returncode"] == 0
                and row.get("natural_completion") is True
                and not row.get("skip_messages") and not row.get("launch_error")
                and not row.get("diagnostic_error") and not row.get("timeout_kind")
                for row in results), f"nonpassing execution detail: {directory}")
    runner.maintenance_context.verify_pairs(directory, results, "win32")


def verify(root: Path, source_sha: str, run_id: str, attempt: str,
           shard_count: int, *, expected: dict, custody: dict | None = None) -> dict:
    require(shard_count >= 1, "shard count must be positive")
    require(same_json(expected.get("execution_policy"), execution_policy.identity()),
            "coverage source execution policy mismatch")
    require(len(expected["plans"]) == shard_count, "source shard count mismatch")
    manifests = sorted(root.rglob("windows-execution.json"))
    require(len(manifests) == shard_count,
            f"expected {shard_count} original Windows shard reports, found {len(manifests)}")
    seen_indices: set[int] = set()
    observed: list[str] = []
    baseline: dict | None = None
    receipts = []
    for path in manifests:
        payload_bytes = path.read_bytes()
        report = strict_json(payload_bytes)
        require(isinstance(report, dict), f"invalid original Windows report: {path}")
        require(report.get("source_commit") == source_sha, f"wrong source: {path}")
        require(str(report.get("run_id")) == str(run_id), f"wrong run/attempt: {path}")
        index = report.get("shard_index")
        require(report.get("shard_count") == shard_count
                and isinstance(index, int) and not isinstance(index, bool)
                and 0 <= index < shard_count and index not in seen_indices,
                f"duplicate or invalid shard: {path}")
        require(str(report.get("run_attempt")) == str(godot_attempt_custody.shard_attempt(custody, path, root, index, attempt)),
                f"wrong run/attempt: {path}")
        seen_indices.add(index)
        verify_source_report(report, path.parent, expected, index)
        require(report.get("status") == "passed"
                and report.get("completed") is True
                and not report.get("errors") and not report.get("source_drift"),
                f"failed, incomplete or drifted shard: {path}")
        applicable = report.get("applicable_cases")
        assigned = report.get("assigned_cases")
        excluded = report.get("out_of_scope_graphical_cases")
        require(isinstance(applicable, list) and all(isinstance(x, str) for x in applicable)
                and len(applicable) == len(set(applicable))
                and len(applicable) == report.get("applicable_case_count"),
                f"invalid full Windows case inventory: {path}")
        require(isinstance(assigned, list) and len(assigned) > 0
                and len(assigned) == len(set(assigned))
                and set(assigned).issubset(applicable),
                f"invalid shard assignment: {path}")
        require(isinstance(excluded, list) and not (set(applicable) & set(excluded))
                and len(applicable) + len(excluded) == report.get("all_discovered_case_count"),
                f"invalid explicit graphical exclusion: {path}")
        plan = report.get("case_plan", [])
        require(isinstance(plan, list)
                and [x.get("name") for x in plan] == assigned,
                f"case plan disagrees with assignment: {path}")
        records = report.get("results", [])
        require(isinstance(records, list), f"invalid test records: {path}")
        preflight = [x for x in records if x.get("role") == "preflight"]
        tests = [x for x in records if x.get("role") == "case"]
        require(len(preflight) == 1 and preflight[0].get("name") == "import"
                and len(tests) == len(assigned)
                and [x.get("name") for x in tests] == assigned
                and report.get("executed_case_count") == len(assigned)
                and len(preflight) + len(tests) == len(records)
                and all(x.get("status") == "passed" for x in records),
                f"missing, duplicated, unexecuted or failed case: {path}")
        log_hashes = report.get("log_sha256", {})
        require(isinstance(log_hashes, dict)
                and set(log_hashes) == {x.get("log") for x in records}
                and len(log_hashes) == len(records),
                f"missing or extra raw test log seals: {path}")
        for relative, expected_digest in log_hashes.items():
            log_rel = Path(relative)
            require(not log_rel.is_absolute() and ".." not in log_rel.parts
                    and "\\" not in relative and ":" not in relative,
                    f"unsafe raw test path: {relative}")
            log_path = path.parent / log_rel
            require(log_path.is_file() and not log_path.is_symlink()
                    and log_path.resolve().is_relative_to(path.parent.resolve())
                    and hashlib.sha256(log_path.read_bytes()).hexdigest() == expected_digest,
                    f"modified or missing original raw log: {log_path}")
            row = next(row for row in records if row["log"] == relative)
            require(row.get("log_sha256") == expected_digest, f"original Windows row log seal mismatch: {log_path}")
            log_text = log_path.read_text(encoding="utf-8", errors="replace")
            require(not runner.case_diagnostic_error(row["name"], log_text, row.get("returncode"))
                    and not re.search(r"\bskipped\b|^\s*SKIP\b", log_text, re.I | re.M),
                    f"original Windows log contains an error or skipped check: {log_path}")
        import verify_retained_play_readback
        for row, planned in zip(tests, expected["plans"][index]):
            case = runner.Case(planned["name"], tuple(planned["flags"]), planned["timeout_seconds"],
                               planned["estimated_seconds"], planned["requires_display"])
            if runner.case_readback_contract(case) is not None:
                verify_retained_play_readback.verify(case, row, path.parent, source_sha, "Windows",
                    output_dir=root.parent / "windows-play-readback" / case.name)
        identity = {
            name: report.get(name) for name in (
                "source_commit", "source_tree", "runtime_source_commit",
                "runtime_build_commit", "runtime_provenance",
                "native_source_inputs", "cybersand_runtime", "rapier_runtime",
                "godot_identity", "godot_version", "tested_inputs",
                "all_discovered_case_count", "applicable_case_count",
                "applicable_cases", "out_of_scope_graphical_cases",
            )
        }
        if baseline is None:
            baseline = identity
        else:
            require(identity == baseline,
                    f"platform/runtime/source/inventory mismatch between Windows shards: {path}")
        observed.extend(assigned)
        receipts.append({
            "shard_index": index,
            "report_path": str(path),
            "report_sha256": hashlib.sha256(payload_bytes).hexdigest(),
            "case_count": len(assigned),
            "raw_logs_verified": len(records),
            "test_names": assigned,
        })
    require(seen_indices == set(range(shard_count)), "missing Windows shard index")
    assert baseline is not None
    expected_cases = baseline["applicable_cases"]
    require(Counter(observed) == Counter(expected_cases)
            and len(observed) == len(set(observed)),
            "missing or duplicated cases across Windows shards")
    return {
        "schema": "windows-godot-sharded-coverage-v2",
        "run_id": str(run_id),
        "attempt": str(attempt),
        "source_sha": source_sha,
        "source_tree": baseline["source_tree"],
        "execution_policy": expected["execution_policy"],
        "source_inputs_verified": len(expected["tested_input_sha256"]),
        "shard_count": shard_count,
        "applicable_case_count": len(expected_cases),
        "graphical_cases_explicitly_out_of_scope": baseline["out_of_scope_graphical_cases"],
        "unique_case_count": len(set(observed)),
        "raw_logs_verified": sum(x["raw_logs_verified"] for x in receipts),
        "shards": sorted(receipts, key=lambda r: r["shard_index"]),
        "status": "passed",
        **({"artifact_custody": custody} if custody is not None else {}),
    }


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--run-id", required=True)
    parser.add_argument("--attempt", required=True)
    parser.add_argument("--shard-count", type=int, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--native-candidate", type=Path)
    parser.add_argument("--custody", type=Path)
    parser.add_argument("--execution-plan", type=Path)
    args = parser.parse_args(argv)
    stage = "artifact_selection" if args.custody or args.execution_plan else "source_admission"
    result = {"schema": "windows-godot-sharded-coverage-v2", "status": "incomplete",
              "source_sha": args.source_sha, "run_id": args.run_id, "attempt": args.attempt,
              "shard_count": args.shard_count, "stage": stage}
    godot_attempt_custody.write_receipt(args.output, result)
    try:
        require(bool(args.custody) == bool(args.execution_plan), "Custody and execution plan must be supplied together")
        custody = godot_attempt_custody.verify_plan(args.custody, args.execution_plan, platform="windows",
            source=args.source_sha, run_id=args.run_id, attempt=args.attempt, shard_count=args.shard_count) if args.custody else None
        stage = "source_admission"
        result["stage"] = stage
        godot_attempt_custody.write_receipt(args.output, result)
        expected = source_contract(Path(__file__).resolve().parents[2], args.source_sha, args.shard_count, args.native_candidate)
        stage = "coverage_verification"
        result["stage"] = stage
        godot_attempt_custody.write_receipt(args.output, result)
        result = verify(args.root, args.source_sha, args.run_id,
                        args.attempt, args.shard_count, expected=expected, custody=custody)
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        traceback.print_exc()
        result.update(status="failed", **godot_attempt_custody.failure_details(error, stage))
    godot_attempt_custody.write_receipt(args.output, result)
    if result["status"] != "passed":
        print("WINDOWS_SHARD_COVERAGE FAIL: " + result["error"], flush=True)
        return 1
    print(f"WINDOWS_SHARD_COVERAGE PASS: {result['unique_case_count']} "
          f"cases across {args.shard_count} actual Windows shards, "
          f"{result['raw_logs_verified']} hash-verified logs against source-derived coverage", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
