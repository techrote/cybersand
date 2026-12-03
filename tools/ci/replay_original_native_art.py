#!/usr/bin/env python3
"""Read retained Native/Art originals with frozen verifiers; never execute tests.

The outer collector authenticates fixed provider identities, original upload
bindings, archive digests and bounded extraction before this adapter. Original
execution identities remain distinct from the recovery job.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib
import json
import math
from pathlib import Path, PurePosixPath, PureWindowsPath
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
import zipfile

SOURCE = "ef21476c230d19fe900cec103e13ecbc981e5f1a"
TREE = "872a12562e6bbe7749a3e180b9ad407815046397"
NATIVE_RUN, ART_RUN = 47012364228, 47009300296
NATIVE = {
    "tsan": (15675593557, 143933662361),
    "soliding-asan": (15674209136, 143933662385),
    "worldgen": (15675514000, 143933662441),
    "asan-ubsan": (15674403860, 143933662449),
    "soliding-normal": (15673928245, 143933662525),
    "native-normal": (15674883344, 143933662548),
}
ART = {"windows": 15676093135, "linux": 15675190733}
PACKAGE, SCOPE = 15676083113, 15674280032
JSON_LIMIT = 32 * 1024 * 1024
MAX_NESTED_BYTES = 2 * 1024 * 1024 * 1024
MAX_NESTED_MEMBERS = 40000
MAX_MEMBER_BYTES = 512 * 1024 * 1024
STRICT_JSON = None


def require(value, message):
    if not value:
        raise ValueError(message)


def digest(path):
    require(path.is_file() and not path.is_symlink(), "Missing or symlink file: " + str(path))
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def read_json(path):
    require(path.is_file() and not path.is_symlink(), "Missing JSON: " + str(path))
    require(path.stat().st_size <= JSON_LIMIT, "JSON exceeds readback bound")
    raw = path.read_bytes()
    require(len(raw) <= JSON_LIMIT, "JSON changed beyond readback bound")
    return STRICT_JSON(raw)


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("x", encoding="utf-8", newline="\n") as stream:
        json.dump(value, stream, indent=2, sort_keys=True, allow_nan=False)
        stream.write("\n")


def finite_positive(value):
    return type(value) in (int, float) and math.isfinite(value) and value > 0


def check_jobs(run, payload, run_id, required):
    require(run.get("id") == run_id and type(run.get("run_attempt")) is int and run["run_attempt"] == 1,
            "Original run/attempt differs")
    require(run.get("head_sha") == SOURCE and run.get("status") == "completed"
            and run.get("conclusion") == "success", "Original run did not complete successfully")
    jobs = payload.get("jobs")
    require(isinstance(jobs, list) and type(payload.get("total_count")) is int
            and payload["total_count"] == len(jobs), "Original job inventory is incomplete")
    by_id = {}
    for job in jobs:
        key = job.get("id")
        require(type(key) is int and key > 0 and key not in by_id,
                "Invalid or duplicate original producer ID")
        require(job.get("run_id") == run_id and type(job.get("run_attempt")) is int and job["run_attempt"] == 1
                and job.get("head_sha") == SOURCE, "Original job envelope differs")
        by_id[key] = job
    selected = {}
    for key, name in required.items():
        job = by_id.get(key, {})
        require(job.get("name") == name and job.get("status") == "completed"
                and job.get("conclusion") == "success", "Required original job did not pass: " + name)
        selected[key] = job
    return selected


def original_jobs(evidence, run_id, required):
    base = evidence / "runs" / str(run_id) / "attempt-1"
    return check_jobs(read_json(base / "run.json"), read_json(base / "jobs.json"),
                      run_id, required)


def normalized_native(value):
    selected = {key: value.get(key) for key in (
        "schema", "source_sha", "source_tree", "run_id", "run_attempt",
        "expected_suites", "received_suites", "source_fingerprints",
        "expected_native_case_count", "policy_result", "matrix_result",
        "outcomes", "errors", "status")}
    rows = value.get("original_evidence")
    require(isinstance(rows, list), "Native aggregate has no original evidence")
    by_suite = {}
    for row in rows:
        require(isinstance(row, dict) and row.get("suite") not in by_suite,
                "Duplicate Native aggregate suite")
        by_suite[row.get("suite")] = {
            key: item for key, item in row.items() if key not in ("receipt", "log")}
    selected["original_evidence"] = by_suite
    return selected


def replay_native(source_dir, evidence, work):
    verifier = importlib.import_module("verify_native_shards")
    required = {143933172492: "Native evidence and provider policy", 143943531882: "native"}
    required.update({job: "Native family / " + suite for suite, (_, job) in NATIVE.items()})
    jobs = original_jobs(evidence, NATIVE_RUN, required)
    # A dedicated small view excludes unrelated Art receipts from this reducer.
    view = work / "native-originals"
    require(not view.exists(), "Native readback view already exists")
    view.mkdir()
    for suite, (artifact, _) in NATIVE.items():
        original = work / str(artifact)
        require(original.is_dir() and not original.is_symlink(), "Native artifact is absent")
        require(not any(p.is_symlink() for p in original.rglob("*")), "Native extraction has a symlink")
        shutil.copytree(original, view / str(artifact))
    identity = verifier.source_identity(source_dir)
    require(identity.get("source_sha") == SOURCE and identity.get("source_tree") == TREE,
            "Native verifier is not the frozen source")
    policy = jobs[143933172492]["conclusion"]
    matrix = "success" if all(jobs[j]["conclusion"] == "success" for _, j in NATIVE.values()) else "failure"
    result = verifier.verify_evidence(view, identity, SOURCE, NATIVE_RUN, 1, policy, matrix)
    write_json(evidence / "replay-native.json", result)
    require(result.get("status") == "passed" and result.get("errors") == [],
            "Frozen Native verifier rejected the original evidence")
    candidates = list((work / "15677280542").rglob("aggregate.json"))
    require(len(candidates) == 1, "Original Native reducer receipt is missing or duplicated")
    original = read_json(candidates[0])
    require(normalized_native(original) == normalized_native(result),
            "Independent Native replay differs from the original reducer")
    return {"status": "passed", "original_run_id": NATIVE_RUN, "original_attempt": 1,
            "source": SOURCE, "tree": TREE, "families": 6, "command_obligations": 20,
            "original_aggregate_sha256": digest(candidates[0]),
            "qualification_kind": "retained-original-evidence-replay"}


def safe_name(name):
    require(isinstance(name, str) and name and "\x00" not in name and "\\" not in name,
            "Unsafe ZIP member spelling")
    path = PurePosixPath(name)
    require(path.parts and not path.is_absolute() and all(part not in ("", ".", "..") for part in path.parts)
            and not re.match(r"^[A-Za-z]:", name), "Unsafe ZIP member path")
    require(name.rstrip("/") == path.as_posix(), "Noncanonical ZIP member path")
    return path


def extract_nested(archive, destination):
    require(not destination.exists(), "Nested package destination already exists")
    destination.mkdir()
    inventory, seen, total = [], set(), 0
    with zipfile.ZipFile(archive) as packet:
        members = packet.infolist()
        require(0 < len(members) <= MAX_NESTED_MEMBERS, "Nested member count exceeds bound")
        require(sum(row.file_size for row in members) <= MAX_NESTED_BYTES,
                "Nested declared bytes exceed bound")
        for row in members:
            relative = safe_name(row.filename)
            key = relative.as_posix().casefold()
            require(key not in seen, "Duplicate or case-colliding nested member")
            seen.add(key)
            kind = stat.S_IFMT(row.external_attr >> 16)
            require(kind in (0, stat.S_IFREG, stat.S_IFDIR), "Nested special file is forbidden")
            require(not row.flag_bits & 1 and row.compress_type in (zipfile.ZIP_STORED, zipfile.ZIP_DEFLATED),
                    "Unsupported nested encryption/compression")
            require(0 <= row.file_size <= MAX_MEMBER_BYTES, "Nested member exceeds byte bound")
            target = destination.joinpath(*relative.parts)
            if row.is_dir():
                require(kind != stat.S_IFREG and row.file_size == 0, "Contradictory nested directory")
                target.mkdir(parents=True, exist_ok=True)
                continue
            require(kind != stat.S_IFDIR, "Contradictory nested file")
            target.parent.mkdir(parents=True, exist_ok=True)
            hashed, count = hashlib.sha256(), 0
            with packet.open(row) as incoming, target.open("xb") as output:
                while True:
                    chunk = incoming.read(1024 * 1024)
                    if not chunk:
                        break
                    count += len(chunk)
                    total += len(chunk)
                    require(count <= row.file_size and total <= MAX_NESTED_BYTES,
                            "Nested expanded bytes exceed bound")
                    hashed.update(chunk)
                    output.write(chunk)
            require(count == row.file_size, "Nested member size differs")
            inventory.append({"path": relative.as_posix(), "bytes": count,
                              "sha256": hashed.hexdigest(), "crc32": format(row.CRC, "08x")})
    return inventory


def verify_cases(folder, platform_name, graphical, gates):
    summary_path = folder / "summary.json"
    value = read_json(summary_path)
    gates.validate_receipt(value, commit=SOURCE, tree=TREE,
                           platform_name=platform_name, graphical=graphical)
    checked_artifacts = 0
    for case in value["cases"]:
        require(case.get("error") == "" and case.get("timed_out") is False
                and finite_positive(case.get("elapsed_seconds")), "Art case has incomplete original outcome")
        expected_timeout = 1800 if case["name"] == "test_art_collaborative_native" else 600
        require(case.get("timeout_seconds") == expected_timeout, "Art original watchdog differs")
        command = case.get("command")
        require(isinstance(command, list) and command[-2:] == [
            "--script", "res://tests/" + case["name"] + ".gd"], "Art original command differs")
        require(("--headless" in command) is (not graphical), "Art original display command differs")
        case_dir = folder / case["name"]
        log = case_dir / "process.log"
        require(digest(log) == case["log_sha256"], "Art original log hash differs")
        require(gates.parse_case_output(log.read_text(encoding="utf-8", errors="replace"),
                                        gates.TESTS[case["name"]]) == case["result"],
                "Art original assertion output differs")
        expected = case.get("artifacts_sha256")
        require(isinstance(expected, dict), "Art original artifact inventory is absent")
        actual = {p.name: digest(p) for p in case_dir.iterdir()
                  if p.is_file() and p.suffix in (".json", ".png")}
        require(actual == expected, "Art original case artifacts differ")
        checked_artifacts += len(actual)
    if graphical:
        ui = next(row for row in value["cases"] if row["name"] == "test_art_collaboration_workspace")
        require(ui["result"].get("display") not in (None, "", "headless"),
                "Art displayed case has no graphical backend")
    return value, {"summary_sha256": digest(summary_path), "cases": len(value["cases"]),
                   "case_artifact_hashes": checked_artifacts}


def installed_readback(folder, manifest):
    execution = read_json(folder / "installed-execution.json")
    require(execution.get("source_commit") == SOURCE and execution.get("timed_out") is False
            and type(execution.get("exit_code")) is int and execution["exit_code"] == 0
            and execution.get("watchdog_seconds") == 240, "Original installed launcher did not pass naturally")
    result = read_json(folder / "installed-result.json")
    require(result.get("source_commit") == SOURCE and result.get("status") == "passed"
            and result.get("actual_launcher") is True and result.get("automatic_model_requests") is False,
            "Original installed result is incomplete")
    timing = read_json(folder / "art-responsiveness.json")
    require(timing.get("source_commit") == SOURCE and timing.get("display") not in (None, "", "headless")
            and timing.get("teardown_completed") is True
            and any(row.get("event") == "workbench_ready" for row in timing.get("events", [])),
            "Original installed readiness/teardown evidence is incomplete")
    require(result.get("display") == timing["display"], "Installed display receipts contradict")
    log_hashes = {}
    for log in sorted(folder.glob("*.log")):
        raw = log.read_text(encoding="utf-8", errors="replace")
        require("SCRIPT ERROR:" not in raw and "Parse Error:" not in raw,
                "Original installed log contains script failure")
        log_hashes[log.name] = digest(log)
    require(log_hashes, "Original installed logs are absent")
    modules = read_json(folder / "runtime-modules.json")
    require(modules.get("schema") == 1 and modules.get("status") == "passed"
            and modules.get("source_commit") == SOURCE and modules.get("source_tree") == TREE
            and modules.get("error") is None, "Original module observation did not pass")
    cleanup = modules.get("cleanup", {})
    require(cleanup.get("terminated_owned_process") is True
            and cleanup.get("environment_restored") is True and cleanup.get("error") is None,
            "Original module probe retirement is incomplete")
    records = [modules.get("executable")] + modules.get("modules", [])
    expected_names = {"Godot_v4.7-stable_win64.exe", "vcruntime140.dll",
        "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
        "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"}
    require(all(isinstance(row, dict) for row in records)
            and len(records) == 4 and {row.get("relative_path") for row in records} == expected_names,
            "Original module inventory differs")
    for row in records:
        expected = manifest["files_sha256"].get(row["relative_path"])
        require(row.get("status") == "verified" and expected
                and row.get("expected_sha256") == row.get("packaged_sha256")
                == row.get("observed_sha256") == expected, "Original module byte identity differs")
        required_path = str(PureWindowsPath(modules["package"]) / PureWindowsPath(row["relative_path"]))
        require(str(PureWindowsPath(row.get("expected_path", ""))).casefold() == required_path.casefold()
                and str(PureWindowsPath(row.get("observed_path", ""))).casefold() == required_path.casefold(),
                "Original module loader path differs")
    examples = read_json(folder / "installed-examples.json")
    require(examples.get("actual_installer") is True and examples.get("package_local_only") is True,
            "Original evaluated-starts installer evidence is incomplete")
    expected_examples = {label: manifest["files_sha256"]["examples/art-collaborative-evaluated/" + filename]
                         for label, filename in manifest["creative_examples"]["setup_labels"].items()}
    require(examples.get("setups_sha256") == expected_examples, "Installed example identities differ")
    return {"original_execution": execution, "original_result": result,
            "original_log_sha256": log_hashes, "module_probe_cleanup": cleanup,
            "module_probe_note": "The original module inspection intentionally retired its owned process; its cleanup exit is not a natural-success verdict.",
            "installed_examples": examples}


def replay_art(source_dir, evidence, work):
    gates = importlib.import_module("run_art_collaborative_gates")
    package_tool = importlib.import_module("package_art_collaborative")
    scope_tool = importlib.import_module("art_evaluator_qualification_scope")
    original_jobs(evidence, ART_RUN, {
        143923705102: "Verify application qualification source",
        143924241980: "Windows 4.7 collaborative Art and installed evaluator",
        143924242076: "Linux 4.7 native and displayed collaborative Art"})
    scope_path = work / str(SCOPE) / "application-qualification-reuse.json"
    scope = read_json(scope_path)
    scope_tool.validate_completed_decision(scope, SOURCE, TREE)
    require(scope.get("mode") == "full_required" and scope.get("reuse") is False,
            "This replay requires the original full Art scope")
    copied_scope = work / str(ART["windows"]) / "qualification-scope/application-qualification-reuse.json"
    require(digest(scope_path) == digest(copied_scope), "Windows scope differs from original producer")
    receipts, case_reports = {}, {}
    for platform_name, artifact in ART.items():
        pair = []
        for graphical, name in ((False, "headless"), (True, "displayed")):
            folder = work / str(artifact) / ("art-collaborative-" + name)
            value, report = verify_cases(folder, platform_name, graphical, gates)
            pair.append(value)
            case_reports[platform_name + "-" + name] = report
        package_tool.validate_pair(*pair)
        receipts[platform_name] = pair
    archive = work / str(PACKAGE) / "art-workbench-collaborative-002-windows.zip"
    sidecar = archive.with_suffix(".zip.sha256")
    require(sidecar.is_file() and sidecar.stat().st_size <= 1024, "Package checksum sidecar is absent")
    archive_sha = digest(archive)
    # Text-mode Windows writers may emit CRLF; only that line terminator varies.
    require(sidecar.read_bytes() in (
        (archive_sha + "  " + archive.name + "\n").encode("ascii"),
        (archive_sha + "  " + archive.name + "\r\n").encode("ascii")),
        "Original inner package checksum differs")
    unpacked = work / "nested-art-package"
    inventory = extract_nested(archive, unpacked)
    root = unpacked / "art-workbench-collaborative-002-windows"
    manifest = read_json(root / "candidate-manifest.json")
    require(manifest.get("source_commit") == SOURCE and manifest.get("source_tree") == TREE,
            "Nested package source differs")
    expected_paths = {"art-workbench-collaborative-002-windows/" + relative
                      for relative in manifest.get("files_sha256", {})}
    expected_paths.add("art-workbench-collaborative-002-windows/candidate-manifest.json")
    require({row["path"] for row in inventory} == expected_paths, "Nested package file set differs")
    for name, value in zip(("headless", "displayed"), receipts["windows"]):
        immutable = root / ("qualification/collaborative-" + name + ".json")
        require(read_json(immutable) == value, "Packaged collaborative receipt differs from original")
    verified = package_tool.verify(root)
    require(verified == manifest, "Package verifier returned contradictory identity")
    installed = installed_readback(work / str(ART["windows"]) / "installed-evaluator", manifest)
    report = {"status": "passed", "qualification_kind": "retained-original-evidence-replay",
              "original_run_id": ART_RUN, "original_attempt": 1, "source": SOURCE, "tree": TREE,
              "scope_sha256": digest(scope_path), "case_groups": case_reports,
              "cases": sum(row["cases"] for row in case_reports.values()),
              "inner_package_sha256": archive_sha, "inner_package_files": len(inventory),
              "installed": installed,
              "limits": ["No application command was rerun.", "Physical owner acceptance is not established.",
                         "This adapter replays collaborative cases and portable installation evidence; it does not independently reclassify every predecessor Art sub-suite."]}
    write_json(evidence / "replay-art-package-inventory.json", inventory)
    write_json(evidence / "replay-art.json", report)
    return report


class SensitivityControls(unittest.TestCase):
    def test_paths_refuse(self):
        for name in ("../escape", "/absolute", "a/../b", "a//b", "a/./b",
                     "C:/escape", "a\\b", "", ".", "\x00name"):
            with self.subTest(name=name), self.assertRaises(ValueError):
                safe_name(name)
        self.assertEqual(safe_name("package/godot/project.godot").as_posix(),
                         "package/godot/project.godot")

    def test_nested_duplicate_and_symlink_refuse(self):
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            for name, pairs in (("case", [("a", b"one"), ("A", b"two")]),
                                ("traversal", [("../escape", b"bad")])):
                archive = base / (name + ".zip")
                with zipfile.ZipFile(archive, "w") as packet:
                    for path, data in pairs:
                        packet.writestr(path, data)
                with self.assertRaises(ValueError):
                    extract_nested(archive, base / name)
            archive = base / "link.zip"
            with zipfile.ZipFile(archive, "w") as packet:
                info = zipfile.ZipInfo("link")
                info.create_system = 3
                info.external_attr = (stat.S_IFLNK | 0o777) << 16
                packet.writestr(info, b"elsewhere")
            with self.assertRaises(ValueError):
                extract_nested(archive, base / "link")

    def test_streamed_positive_inventory(self):
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            raw = b"retained original\n"
            with zipfile.ZipFile(base / "original.zip", "w", zipfile.ZIP_DEFLATED) as packet:
                packet.writestr("package/original.txt", raw)
            rows = extract_nested(base / "original.zip", base / "out")
            self.assertEqual(rows[0]["sha256"], hashlib.sha256(raw).hexdigest())
            self.assertEqual((base / "out/package/original.txt").read_bytes(), raw)

    def test_original_job_contradictions_refuse(self):
        run = {"id": NATIVE_RUN, "run_attempt": 1, "head_sha": SOURCE,
               "status": "completed", "conclusion": "success"}
        job = {"id": 1, "run_id": NATIVE_RUN, "run_attempt": 1, "head_sha": SOURCE,
               "name": "required", "status": "completed", "conclusion": "success"}
        self.assertEqual(check_jobs(run, {"total_count": 1, "jobs": [job]},
                                    NATIVE_RUN, {1: "required"})[1], job)
        for key, wrong in (("head_sha", "0" * 40), ("run_attempt", 2), ("run_attempt", True),
                           ("conclusion", "failure"), ("status", "queued")):
            with self.subTest(key=key), self.assertRaises(ValueError):
                check_jobs(run, {"total_count": 1, "jobs": [{**job, key: wrong}]},
                           NATIVE_RUN, {1: "required"})
        with self.assertRaises(ValueError):
            check_jobs({**run, "run_attempt": True}, {"total_count": 1, "jobs": [job]},
                       NATIVE_RUN, {1: "required"})
        with self.assertRaises(ValueError):
            check_jobs(run, {"total_count": 2, "jobs": [job]}, NATIVE_RUN, {1: "required"})
        with self.assertRaises(ValueError):
            check_jobs(run, {"total_count": 2, "jobs": [job, job]}, NATIVE_RUN, {1: "required"})

    def test_strict_original_json(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "receipt.json"
            for raw in (b'{"returncode":19,"returncode":0}', b'{"seconds":1e999}',
                        b'{"seconds":NaN}'):
                path.write_bytes(raw)
                with self.assertRaises(ValueError):
                    read_json(path)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, required=True)
    parser.add_argument("--evidence-root", type=Path)
    parser.add_argument("--work-root", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    source_dir = args.source_dir.resolve()
    sys.dont_write_bytecode = True
    sys.path[:0] = [str(source_dir / "tools/ci"), str(source_dir / "tools")]
    global STRICT_JSON
    history = importlib.import_module("performance_history")
    require(Path(history.__file__).resolve().is_relative_to(source_dir), "Wrong strict reader imported")
    STRICT_JSON = history.strict_json
    if args.self_test:
        result = unittest.TextTestRunner(verbosity=2).run(
            unittest.defaultTestLoader.loadTestsFromTestCase(SensitivityControls))
        return int(not result.wasSuccessful())
    require(args.evidence_root is not None and args.work_root is not None,
            "Readback requires original evidence and work roots")
    actual = subprocess.check_output(["git", "-C", str(source_dir), "rev-parse",
                                      "HEAD", "HEAD^{tree}"], text=True, timeout=30).splitlines()
    require(actual == [SOURCE, TREE], "Readback checkout is not the frozen candidate")
    evidence, work = args.evidence_root.resolve(), args.work_root.resolve()
    require(evidence.is_dir() and work.is_dir() and not evidence.is_relative_to(source_dir)
            and not work.is_relative_to(source_dir), "Evidence must remain outside the frozen checkout")
    result = {"schema": "ci-original-semantic-replay-v1", "status": "failed",
              "verifier_source": SOURCE, "verifier_tree": TREE,
              "fresh_behavioral_execution": False, "completed": {}, "errors": []}
    for name, replay in (("native", replay_native), ("art", replay_art)):
        try:
            result["completed"][name] = replay(source_dir, evidence, work)
        except Exception as error:
            result["errors"].append({"scope": name, "type": type(error).__name__, "message": str(error)})
    try:
        identity = importlib.import_module("verify_native_shards").source_identity(source_dir)
        require(identity.get("source_sha") == SOURCE and identity.get("source_tree") == TREE,
                "Frozen source changed during readback")
    except Exception as error:
        result["errors"].append({"scope": "verifier-source", "type": type(error).__name__, "message": str(error)})
    if not result["errors"]:
        result["status"] = "passed"
    result["collection_only"] = {"source_fetch_run": 47014652763,
        "reason": "Its own aa9ef41c exact-source reducer must adjudicate those collected originals separately."}
    write_json(evidence / "replay-summary.json", result)
    print(json.dumps(result, indent=2, sort_keys=True, allow_nan=False))
    return int(result["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
