#!/usr/bin/env python3
"""Execute the current Windows suite, including registered Architecture/Batch graphics."""

from contextlib import contextmanager
import argparse
from collections import Counter
from dataclasses import replace
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import subprocess
import sys
import tempfile
import time
import zipfile

import run_godot_regressions as runner
import execution_policy
from native_candidate_identity import SOURCE_DIRS

ROOT = runner.ROOT
PROVENANCE = "godot/addons/cybersand_native/runtime-provenance.json"
NATIVE = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
# Selected production-repair runtime at ec375537, authenticated again through
# the committed override manifest and canonical LFS pointer below. Historical
# readback tools retain their original runtime pins.
RAPIER_SHA256 = "8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22"
GODOT_VERSION = "4.7.stable.official.5b4e0cb0f"
GODOT_SHA512 = (
    "41645a908eb3181d6f2d1201ed7b6d6f095f6a23aaed8903d5d255277cc8d142814f3e"
    "6817f865b3cac142c39b8aff99280091d3bbdaa301517730b3ba0522b9"
)
INPUT_SCOPES = (
    *runner.m5_original_context.INPUT_SCOPES,
    "godot", "native/include", "native/src", "tools/ci/run_godot_regressions.py",
    "tools/material_catalogue", "materials/catalogue",
    "tools/ci/run_windows_godot_regressions.py", "tools/ci/godot_timeout_diagnostics.py",
    "tools/ci/run_art_local_close.py",
    "tools/ci/_architecture_campaign_context.py",
    "tools/ci/workbench_restart_context.py", "tools/wb_ergonomics/qualification_maintenance.py",
    "tools/wb_ergonomics/common.py",
    "tools/ci/windows_process_reader.py",
    "tools/ci/mainline_feature_context.py", "tools/mainline_feature", "tools/ci/strata_generated_imports.py",
    "tools/ci/water_dynamics_context.py", "tools/water_dynamics", "tools/ci/creative_gallery_context.py",
    "tools/ci/pixelboats_historical_context.py",
    "tools/ci/native_candidate_identity.py", "tools/ci/materialize_lfs.py", "tools/ci/lfs_runtime_artifact.py",
    "tools/ci/godot_process_monitor.py", "tools/ci/physical_progress_watchdog.py",
    "tools/ci/godot_case_process.py", "tools/ci/bounded_campaign_process.py",
    "tools/ci/execution_policy.py", "tools/ci/execution_telemetry.py",
    "tools/ci/godot_scheduling.py", "tools/ci/godot_scheduling_profile.json",
    "tools/ci/godot_case_seconds.json", "tools/ci/godot_shard_resume.py",
    "tools/ci/performance_history.py",
    "tools/ci/verify_checkout_history.py",
    "tools/ci/play_execution_contract.py",
    "tools/ci/verify_play_life010.py", "tools/ci/verify_play_input011.py",
    "tools/ci/verify_play_life011.py", "tools/lcb/policy_contract.py",
    "tools/lcb/inertial_parameter_contract.py",
    "docs/reference/liquid-solver-capability-matrix.json",
    ".github/workflows/gdextension.yml",
    "third_party/godot-runtime.lock.json", "third_party/native-toolchain.lock.json",
    "third_party/rapier-bvh-build.lock.json", "third_party/patches",
    "tools/ci/build_rapier_bvh_candidate.py", ".github/workflows/rapier-bvh-build.yml",
)
RAPIER_IMPORT_DESCRIPTORS = frozenset({
    "godot/addons/godot-rapier2d/Radial2D.svg.import",
    "godot/addons/godot-rapier2d/icons/Fluid2D.svg.import",
    "godot/addons/godot-rapier2d/icons/StateManager2D.svg.import",
    "godot/addons/godot-rapier2d/logo_square_2d.png.import",
})


_METADATA_DEADLINE = None


def metadata_remaining() -> float:
    allowance = execution_policy.watchdog_seconds("operation_seconds")
    remaining = allowance if _METADATA_DEADLINE is None else _METADATA_DEADLINE - time.monotonic()
    if remaining <= 0:
        raise RuntimeError("Source/runtime metadata exhausted its shared operation allowance")
    return remaining


@contextmanager
def metadata_budget():
    global _METADATA_DEADLINE
    previous = _METADATA_DEADLINE
    _METADATA_DEADLINE = time.monotonic() + execution_policy.watchdog_seconds("operation_seconds")
    try:
        yield
        metadata_remaining()
    finally:
        _METADATA_DEADLINE = previous


def git(root: Path, *arguments: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(root), *arguments], timeout=metadata_remaining())


def native_input_paths(root: Path) -> set[str]:
    suffixes = {".c", ".cc", ".cpp", ".cxx", ".h", ".hh", ".hpp", ".hxx", ".inc", ".inl", ".tpp"}
    return {
        path.relative_to(root).as_posix()
        # Use the publisher's exact source-domain contract; do not admit arbitrary extras.
        for directory in SOURCE_DIRS
        for path in (root / directory).rglob("*")
        if path.is_file() and path.suffix in suffixes
    }


def verify_retained_runtime(root: Path, *, rapier_build: Path | None = None,
                            native_candidate: Path | None = None) -> dict:
    """Reject stale native inputs, unmaterialized LFS pointers and changed bytes."""
    if native_candidate is None:
        manifest_bytes = (root / PROVENANCE).read_bytes()
        if manifest_bytes != git(root, "show", "HEAD:" + PROVENANCE):
            raise RuntimeError("Runtime provenance differs from the tested Git commit")
        manifest = json.loads(manifest_bytes)
    else:
        import native_candidate_identity as identity
        manifest = identity.verify(root, native_candidate)
        manifest_bytes = (native_candidate / identity.NAME).read_bytes()
    if manifest.get("schema_version") != 1 or manifest.get("artifact") != NATIVE:
        raise RuntimeError("Unexpected Windows runtime provenance schema or artifact")
    expected_paths = native_input_paths(root)
    if not expected_paths or set(manifest["source_inputs"]) != expected_paths:
        raise RuntimeError("Runtime provenance must cover every current native source/header exactly")
    for relative, expected in manifest["source_inputs"].items():
        data = (root / relative).read_bytes().replace(b"\r\n", b"\n")
        if hashlib.sha256(data).hexdigest() != expected:
            raise RuntimeError("Retained Windows runtime requires rebuild for source input: " + relative)

    candidate = None
    if rapier_build is not None:
        from rapier_candidate_identity import verify
        candidate = verify(root, rapier_build)
        if candidate["platform"] != "windows":
            raise RuntimeError("Expected a Windows Rapier candidate")
    else:
        from check_repository import verify_rapier_overrides
        rapier_lock = json.loads((root / "godot/third_party/rapier2d.lock.json").read_text(encoding="utf-8"))
        errors = verify_rapier_overrides(root, rapier_lock)
        if errors:
            raise RuntimeError("Selected Rapier runtime provenance failed: " + "; ".join(errors))
    identities = {}
    for relative in (NATIVE, RAPIER):
        pointer = git(root, "show", "HEAD:" + relative)
        match = re.fullmatch(
            rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n",
            pointer,
        )
        if match is None:
            raise RuntimeError("Runtime is not a canonical committed LFS pointer: " + relative)
        path = root / relative
        data = path.read_bytes()
        digest = hashlib.sha256(data).hexdigest()
        expected_hash = candidate["artifacts"][path.name] if candidate and relative == RAPIER else match[1].decode()
        expected_size = len(data) if candidate and relative == RAPIER else int(match[2])
        if native_candidate is not None and relative == NATIVE:
            expected_hash, expected_size = manifest["sha256"], manifest["size"]
        if not data.startswith(b"MZ") or digest != expected_hash or len(data) != expected_size:
            raise RuntimeError("Materialized Windows runtime differs from committed LFS bytes: " + relative)
        identities[relative] = {"path": relative, "sha256": digest, "size": len(data)}
    if identities[NATIVE]["sha256"] != manifest["sha256"] or identities[NATIVE]["size"] != manifest["size"]:
        raise RuntimeError("Retained Windows DLL differs from its runtime provenance")
    if candidate is None and identities[RAPIER]["sha256"] != RAPIER_SHA256:
        raise RuntimeError("Windows Rapier differs from the pinned selected runtime")
    return {
        "runtime_source_commit": manifest["source_commit"],
        "runtime_build_commit": manifest["build_commit"],
        "runtime_provenance": {"path": PROVENANCE if native_candidate is None else "source-built-candidate-provenance.json",
                               "sha256": hashlib.sha256(manifest_bytes).hexdigest()},
        "native_source_inputs": manifest["source_inputs"],
        "cybersand_runtime": identities[NATIVE],
        "rapier_runtime": identities[RAPIER],
    }


def prepare_godot(archive: Path) -> tuple[Path, dict]:
    data = archive.read_bytes()
    digest = hashlib.sha512(data).hexdigest()
    if digest != GODOT_SHA512:
        raise RuntimeError("Official Windows Godot archive SHA-512 mismatch")
    directory = archive.with_suffix("")
    with zipfile.ZipFile(archive) as bundle:
        if bundle.testzip() is not None:
            raise RuntimeError("Official Windows Godot ZIP integrity failure")
        bundle.extractall(directory)
    # Keep the official console command. The shared runner independently owns
    # its live process tree in a Job and waits before deleting the case profile.
    binary = directory / "Godot_v4.7-stable_win64_console.exe"
    with tempfile.TemporaryDirectory(prefix="cybersand-windows-version-") as profile:
        version = subprocess.check_output([str(binary), "--version"], text=True,
            env=runner.isolated_engine_environment(Path(profile)), timeout=metadata_remaining()).strip()
    if version != GODOT_VERSION:
        raise RuntimeError("Windows Godot version mismatch: " + version)
    return binary, {
        "version": version, "archive_size": len(data), "archive_sha512": digest,
        "console_sha256": runner.sha256(binary),
        "runtime_sha256": runner.sha256(directory / "Godot_v4.7-stable_win64.exe"),
    }


def content_digest(root: Path, relative: str) -> str:
    data = (root / relative).read_bytes()
    # Godot re-saves these text descriptors with LF after a CRLF Windows
    # checkout. Every other input, including DLLs and images, stays byte-exact.
    if relative in RAPIER_IMPORT_DESCRIPTORS:
        data = data.replace(b"\r\n", b"\n")
    return hashlib.sha256(data).hexdigest()


def tested_inputs(root: Path) -> dict[str, str]:
    paths = git(root, "ls-files", "-z", "--", *INPUT_SCOPES).decode("utf-8").split("\0")
    # Import may regenerate the portable bootstrap cache; it is not source.
    return {
        relative: content_digest(root, relative)
        for relative in sorted(paths)
        if relative and not relative.startswith("godot/.godot/")
    }


ARCHITECTURE_CASES = (
    "test_architecture_flagships_native", "test_architecture_flagships_render",
    "test_architecture_gameplay", "test_architecture_gameplay_reopen",
)


def select_architecture_cases(cases: list[runner.Case], arm: str) -> list[runner.Case]:
    """Explicit focused scope; never substitute for full Windows coverage."""
    if arm not in {"original", "observed"}:
        raise ValueError("Unknown Architecture arm")
    matched = [case for case in cases if case.name in ARCHITECTURE_CASES]
    if Counter(case.name for case in matched) != Counter(ARCHITECTURE_CASES):
        raise ValueError("Architecture population is missing or duplicated")
    if not all(runner.architecture_context.windows_applicable(case) for case in matched):
        raise ValueError("Architecture population is not fully Windows applicable")
    if arm == "observed":
        matched = [
            replace(case, flags=("--script", "res://tests/probe_cumulative_architecture_recovery.gd"))
            if case.name == "test_architecture_gameplay" else case
            for case in matched
        ]
    return matched


def plan_cases(report: dict, cases: list[runner.Case], *, shard_count: int, shard_index: int) -> list[runner.Case]:
    if shard_count < 1 or not 0 <= shard_index < shard_count:
        raise ValueError("Windows shard index/count must describe one valid shard")
    cases = runner.platform_cases(cases, "windows")
    selected = [case for case in cases if runner.architecture_context.windows_applicable(case)]
    excluded = [case for case in cases if not runner.architecture_context.windows_applicable(case)]
    if not selected or any(count != 1 for count in Counter(case.name for case in cases).values()):
        raise RuntimeError("Windows discovery must contain unique, applicable cases")
    shards, weights = runner.build_shard_plan(selected, shard_count)
    assigned = shards[shard_index]
    if not assigned:
        raise RuntimeError("Windows shard must have at least one applicable case")
    report.update({
        "scope": ("FOCUSED Windows Architecture component; not full regression coverage"
                  if report.get("architecture_arm") else
                  "Actual Windows headless tests, profiles, scene startup and registered Architecture/Batch/palette graphical cases; Linux owns other rendered pixel cases"),
        "all_discovered_case_count": len(cases), "applicable_case_count": len(selected),
        "out_of_scope_graphical_cases": [case.name for case in excluded],
        "applicable_cases": [case.name for case in selected],
        "shard_count": shard_count, "shard_index": shard_index,
        "shard_estimated_seconds": weights[shard_index],
        "assigned_cases": [case.name for case in assigned],
        "case_plan": [runner.case_dict(case) for case in assigned],
        "scheduling": runner.scheduling.profile_identity(),
    })
    return assigned


class DesktopPointer:
    """Return the shared desktop pointer to where the shard started, after every case.

    Cases have separate processes and profiles but one Windows desktop. A case that
    warps the real pointer otherwise leaves it hovering over the next case's window.
    Hosted jobs only: a local run must not fight the person using the mouse.
    """

    def __init__(self, api=None):
        self.api = api
        if api is None and sys.platform == "win32" and os.environ.get("GITHUB_ACTIONS") == "true":
            import ctypes
            self.api = ctypes.windll.user32
        self.home = self.position()

    def position(self) -> tuple[int, int] | None:
        if self.api is None:
            return None
        from ctypes import byref, wintypes
        point = wintypes.POINT()
        return (point.x, point.y) if self.api.GetCursorPos(byref(point)) else None

    def restore(self, name: str) -> None:
        current = self.position()
        if self.home is None or current is None or current == self.home:
            return
        restored = bool(self.api.SetCursorPos(*self.home))
        print(f"Desktop pointer moved by {name}: {self.home} to {current}; restored={restored}", flush=True)


def execute_cases(godot: str, output: Path, report: dict, cases: list[runner.Case],
                  *, shard_count: int = 1, shard_index: int = 0,
                  budget: runner.scheduling.ExecutionBudget | None = None,
                  lanes: int = 1, resume_from: Path | None = None) -> None:
    budget = budget or runner.scheduling.ExecutionBudget()
    assigned = plan_cases(report, cases, shard_count=shard_count, shard_index=shard_index)
    report["execution_budget"] = budget.metadata()
    reuse = runner.godot_shard_resume.load(resume_from, output, "windows", report,
                                           runner.architecture_context.scheduling_units(assigned))
    reused = reuse.rows if reuse else {}
    contexts = runner.architecture_context.prepare_contexts([case for case in assigned if case.name not in reused], output)
    if reuse:
        reuse.publish(contexts)
        report["reused"] = reuse.summary()
    runner.mainline_feature_context.bind_suite_identity(contexts, report)
    runner.water_dynamics_context.bind_suite_identity(contexts, report)
    runner.creative_gallery_context.bind_suite_identity(contexts, report)

    pointer = DesktopPointer()
    path = output / "windows-execution.json"

    def seal(report: dict) -> None:
        report["log_sha256"] = {row["log"]: row.get("log_sha256") or runner.sha256(output / row["log"])
                                for row in report["results"]}
        report["executed_case_count"] = sum(row["role"] == "case" for row in report["results"])
        if any(row["status"] != "passed" for row in report["results"]):
            report["status"] = "failed"

    runner.write_json(path, report)
    import_case = runner.Case("import", ("--editor", "--quit"), execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
    if not runner.admit_case(budget, import_case, report, assigned, path, readback=False):
        return
    record, failed = runner.run_case(godot, import_case, output, "preflight")
    report["results"].append(record)
    seal(report)
    runner.write_json(path, report)
    if failed:
        runner.mark_incomplete(report, assigned, reason="import_failed")
        runner.write_json(path, report)
        return
    # Always finish the applicable scope after a case fails, preserving each
    # original timeout and strict error/skip semantics from the shared runner.
    if not runner.execute_assigned(godot, output, report, path, assigned, contexts, budget, seal=seal,
                                   after_case=lambda case: pointer.restore(case.name), reused=reused, lanes=lanes):
        if report.get("incomplete_reason") == "case_process_retirement_failed":
            raise RuntimeError("Owned Windows case processes did not retire; original case receipt retained")
        return
    if budget.remaining() < budget.terminal_reserve:
        runner.mark_incomplete(report, [], reason="aggregate_terminal_reserve_exhausted")
        runner.write_json(output / "windows-execution.json", report)
        return
    actual = Counter(item["name"] for item in report["results"] if item["role"] == "case")
    if actual != Counter(case.name for case in assigned):
        raise RuntimeError("Windows cases were not executed exactly once")
    report["completed"] = True


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot-archive", required=True, type=Path)
    parser.add_argument("--expected-source-sha", required=True)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--shard-count", type=int, default=1)
    parser.add_argument("--shard-index", type=int, default=0)
    parser.add_argument("--native-candidate", type=Path,
                        help="same-run source-built candidate directory; retained provenance stays unchanged")
    parser.add_argument("--verify-checkout-history", action="store_true",
                        help="Verify exact tested source ancestry within the existing metadata allowance")
    parser.add_argument("--execution-seconds", type=float,
                        help="Aggregate runner envelope, separate from every full case watchdog")
    parser.add_argument("--lanes", type=int, default=1,
                        help="Cores that overlapping headless cases may share; 1 keeps the serial order")
    parser.add_argument("--resume-from", type=Path,
                        help="This shard's evidence from an earlier attempt of the same workflow run")
    parser.add_argument("--architecture-arm", choices=("original", "observed"),
                        help="Focused four-case Architecture component; observed arm uses existing read-only probe")
    args = parser.parse_args()
    if args.architecture_arm and (args.shard_count != 1 or args.shard_index != 0):
        parser.error("Focused Architecture component must stay together")
    if args.shard_count < 1 or not 0 <= args.shard_index < args.shard_count:
        parser.error("--shard-index must be within the positive --shard-count")
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    report = {
        "status": "running", "completed": False, "results": [], "log_sha256": {},
        "executed_case_count": 0, "errors": [],
        "platform": platform.platform(), "python_version": platform.python_version(),
        "run_id": os.environ.get("GITHUB_RUN_ID"), "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
    }
    started = time.monotonic()
    try:
        budget = runner.scheduling.ExecutionBudget(args.execution_seconds, started=started)
        cases = runner.discover_cases(platform="windows")
        if args.architecture_arm:
            report.update(architecture_arm=args.architecture_arm,
                          full_regression_qualification=False,
                          original_discovered_case_count=len(cases))
            cases = select_architecture_cases(cases, args.architecture_arm)
        plan_cases(report, cases, shard_count=args.shard_count, shard_index=args.shard_index)
        report["execution_budget"] = budget.metadata()
        runner.write_json(output / "windows-execution.json", report)
        if sys.platform != "win32":
            raise RuntimeError("This gate requires actual Windows execution")
        with metadata_budget():
            source = git(ROOT, "rev-parse", "HEAD").decode().strip()
            if args.verify_checkout_history:
                runner.verify_checkout_history.verify_to_file(ROOT, args.expected_source_sha,
                    output / "acquisition/source-history.json", allowance_seconds=min(30, metadata_remaining()))
            if source != args.expected_source_sha:
                raise RuntimeError("Windows checkout differs from the workflow's tested Git commit")
            report.update({"source_commit": source, "source_tree": git(ROOT, "rev-parse", "HEAD^{tree}").decode().strip()})
            report.update(verify_retained_runtime(ROOT, native_candidate=args.native_candidate))
            raw_provenance = ROOT / PROVENANCE if args.native_candidate is None else args.native_candidate / "candidate-provenance.json"
            (output / "runtime-provenance.json").write_bytes(raw_provenance.read_bytes())
            exclusions = [":!" + NATIVE] if args.native_candidate is not None else []
            git(ROOT, "diff", "--exit-code", "HEAD", "--", *INPUT_SCOPES, ":!godot/.godot", *exclusions)
            report["tested_inputs"] = tested_inputs(ROOT)
            godot, report["godot_identity"] = prepare_godot(args.godot_archive.resolve())
            report["godot_version"] = report["godot_identity"]["version"]
        os.environ["CYBERSAND_SOURCE_REVISION"] = source
        # verify_retained_runtime above has already authenticated these bytes
        # against the source-built candidate or retained provenance. Preserve
        # that independent expected digest for the original botanical fixtures.
        os.environ.update(runner.native_qualification_environment(report["cybersand_runtime"]["sha256"], source))
        execute_cases(str(godot), output, report, cases,
                      shard_count=args.shard_count, shard_index=args.shard_index, budget=budget,
                      lanes=args.lanes, resume_from=args.resume_from)
        with metadata_budget():
            after = tested_inputs(ROOT)
            report["source_drift"] = sorted(
                relative for relative in report["tested_inputs"].keys() | after.keys()
                if report["tested_inputs"].get(relative) != after.get(relative)
            )
            if report["source_drift"]:
                raise RuntimeError("Tested source or runtime inputs changed during execution")
        if report["completed"] and all(item["status"] == "passed" for item in report["results"]):
            report["status"] = "passed"
        else:
            report["status"] = "failed"
    except (OSError, RuntimeError, ValueError, KeyError, subprocess.SubprocessError, zipfile.BadZipFile) as error:
        report["status"] = "failed"
        report["errors"].append(str(error))
        observed = {row["name"] for row in report["results"] if row.get("role") == "case"}
        report["incomplete_cases"] = [name for name in report.get("assigned_cases", []) if name not in observed]
    report["seconds"] = round(time.monotonic() - started, 3)
    runner.write_json(output / "windows-execution.json", report)
    print("Windows execution:", report["status"], "executed", report["executed_case_count"],
          "/", len(report.get("assigned_cases", [])), "assigned shard cases of",
          report.get("applicable_case_count", 0), "total applicable", flush=True)
    for error in report["errors"]:
        print("ERROR:", error, flush=True)
    runner.publish_failure_summary(report, output)
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
