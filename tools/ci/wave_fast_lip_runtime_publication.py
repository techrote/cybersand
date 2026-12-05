#!/usr/bin/env python3
"""Source-bound Wave Fast lip #922 preflight runtime publication; never pushes.

The accepted shared four-path engine provides native/build-input ledgers, target
OS execution, actual runtime inspection and exact source/branch leases. This
private profile leaves every historical publisher unchanged. The workflow owns
the single-parent append to the isolated Draft/HOLD preflight branch.
"""
from importlib.util import module_from_spec, spec_from_file_location
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import sys

_spec = spec_from_file_location(
    "_wave_fast_lip_publication_engine",
    Path(__file__).with_name("lcb001_shared_contract_runtime_publication.py"),
)
engine = module_from_spec(_spec)
_spec.loader.exec_module(engine)
_historical_workflow = engine.WORKFLOW
_historical_request = engine.REQUEST
_shared_markers = dict(engine.CASE_MARKERS)
engine.BRANCH = "preflight/wave-fast-lip-production-admission-001"
engine.WORKFLOW = ".github/workflows/wave-fast-lip-runtime-publication.yml"
engine.REQUEST = "tools/ci/wave_fast_lip_publish_request.json"
engine.EVIDENCE = "docs/audits/2026-12-05-wave-fast-lip-production-admission-preflight-001.md"
engine.BUNDLE_PREFIX = "wave-fast-lip-runtime-attempt-" + os.environ.get("GITHUB_RUN_ATTEMPT", "1")
engine.REQUEST_VALUE = {
    "schema": "wave-fast-lip-runtime-publish-request-v1",
    "family": "wave_flow_v1",
    "variant": "gameplay-fast-lip-with-selectable-pf-bulk",
    "scope": "wave-fast-lip-production-admission-preflight-001",
    "intent": "publish-source-matched-runtimes",
}

engine.CASE_MARKERS = {
    "test_wave_fast_lip_workbench_apply": r"(?m)^WAVE_FAST_LIP: 0 failures\s*$",
    "test_workbench_wave_spill": r"(?m)^WORKBENCH_WAVE_SPILL (\{.+\})\s*$",
    "test_persistent_areas_ordinary_launcher": r"(?m)^GEN006_ORDINARY_WORKBENCH (\{.+\})\s*$",
    "test_pf_bulk_workbench_apply": r"(?m)^PF_BULK_WORKBENCH: 0 failures\s*$",
    "test_lcb_pressure_optimization":
        r"(?m)^LCB_PRESSURE_OPTIMIZATION: [1-9][0-9]* assertions; 0 failures; completed=(.+)$",
    "test_pf_c2048_prepared": r"(?m)^PF_C2048_PREPARED: [1-9][0-9]* checks; 0 failures\s*$",
    "test_liquid_pressure_rapier": r"(?m)^LIQUID_PRESSURE_RAPIER: [1-9][0-9]* assertions; 0 failures\s*$",
    "test_lcb_pressure_reference": _shared_markers["test_lcb_pressure_reference"],
    "test_liquid_solver_policy": _shared_markers["test_liquid_solver_policy"],
    "test_microscenario_workbench":
        r"(?m)^MICROSCENARIO_WORKBENCH: [1-9][0-9]* assertions; 0 failures; display=headless\s*$",
}
engine.PRESSURE_CASE = "godot/tests/test_pf_bulk_workbench_apply.gd"
engine.CASE_TIMEOUTS = {}
engine.EXECUTION_SCOPE = (
    "Godot 4.7 import and ten focused controls on actual Linux/Windows: Fast lip native configuration, 120-tick progress, staged/applied Wave-PF-Wave and ordinary pool replacement, native spill capacity/refusal/cancellation and explicit owner launcher; "
    "PF bulk and Fast PF gas Workbench Apply/120-tick progress/return to exact PF, "
    "reference/cached/cached_dormant exact parity and gas invalidation, C2048 prepared "
    "admission, real Rapier coupling, pressure-reference quantity/restore/default/worker "
    "controls, liquid-policy refusals and the MicroScenario Workbench. "
    "Opt-in B2 and approximate gas are distinct from exact PressureFlow. "
    "Full Ready PR admission and fresh physical-PC execution remain separate."
)
engine.BUILD_EXACT = (set(engine.BUILD_EXACT) - {_historical_workflow, _historical_request}) | {
    engine.WORKFLOW, engine.REQUEST, engine.EVIDENCE,
    "docs/audits/2026-12-03-pf-renaissance-001.md",
    "docs/audits/2026-12-04-pf-production-reconciliation-001.md",
    ".github/workflows/pf-renaissance-runtime-publication.yml",
    "tools/ci/pf_renaissance_runtime_publication.py",
    "tools/ci/test_pf_renaissance_runtime_publication.py",
    "tools/ci/pf_renaissance_publish_request.json",
    "native/bench/pf_renaissance_bench.cpp",
    "native/bench/data/pf_renaissance/water-silly-adv2-canvas.txt",
    ".github/workflows/wave-flow.yml", ".github/workflows/documentation.yml",
    "tools/ci/check_docs.py", "tools/docs/retrieval_eval.py",
    "tools/material_catalogue/compatibility.py",
    "docs/architecture/wave-flow-v1.md", "docs/architecture/pressure-optimization.md",
    "docs/operations/workbench-water-lab.md", "docs/reference/configuration-reference.md",
    "docs/reference/retrieval-questions-pf-renaissance.json",
    "README.md", "docs/README.md", "docs/reference/status-and-roadmap.md",
    "docs/reference/retrieval-index.md", "docs/operations/cybersand-codex-development-handover.md",
    "tools/ci/wave_fast_lip_runtime_publication.py",
    "tools/ci/test_wave_fast_lip_runtime_publication.py",
    ".github/workflows/pf-gas-exact-windows-native.yml", "build_windows_msvc.bat",
    "tools/ci/execution_policy.py", "tools/ci/godot_scheduling.py",
    "tools/ci/godot_scheduling_profile.json", "godot/tests/support/ci_execution_policy.json",
}
# The GDExtension regression must report every completed group; a green process
# or a positive assertion count alone cannot replace them.
OPTIMIZATION_SECTIONS = {
    "native_variants": True, "readback_encoding": True, "exact_parity": True,
    "gas_invalidation": True, "cold_restore": True, "default_preservation": True,
}
# Native groups that must pass before any runtime build, each with the named
# controls this branch changed or relies on.
NATIVE_REQUIRED = {
    "PF renaissance": ("PF renaissance warm fixed-point gas and approximate gas modes",),
    "LCB-002": ("LCB-002 P1 wake summaries skip quiet scans and stay exact",),
    "LCB-001 pressure": (),
    "Workbench parallel": ("Workbench parallel PressureFlow heads match serial (all variants)",),
    "Pair reaction": ("Pair reaction tables match the authored resolver",),
}
NATIVE_FILTERS = tuple(NATIVE_REQUIRED)
_verify_bundle = engine.verify_bundle
_verify_shared = engine.verify_case_results


def focused_cases(discovered):
    """Preserve the current runner's complete flags, display bits and watchdogs."""
    engine.require(set(engine.CASE_MARKERS).issubset(discovered), "Required focused regression is missing")
    return [engine.runner.Case(
        "import", ("--editor", "--quit"),
        engine.runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0,
    )] + [discovered[name] for name in engine.CASE_MARKERS]


def verify_case_results(directory: Path, report: dict) -> None:
    _verify_shared(directory, report)
    output = (directory / "test_lcb_pressure_optimization.log").read_text(encoding="utf-8")
    summaries = re.findall(engine.CASE_MARKERS["test_lcb_pressure_optimization"], output)
    engine.require(len(summaries) == 1, "Incomplete pressure-optimization helper sections")
    try:
        sections = json.loads(summaries[0])
    except (ValueError, TypeError) as exc:
        raise RuntimeError("Malformed pressure-optimization helper sections") from exc
    engine.require(sections == OPTIMIZATION_SECTIONS
                   and all(type(sections[key]) is bool for key in OPTIMIZATION_SECTIONS),
                   "Incomplete pressure-optimization helper sections")
    # This helper predates assertion counts. Require its real execution stages,
    # exact construction readback and a positive completed tick as independent
    # witnesses; the final zero-failure line alone cannot establish execution.
    output = (directory / "test_pf_bulk_workbench_apply.log").read_text(encoding="utf-8")
    for stage in ("launched", "applying"):
        engine.require(len(re.findall(r"(?m)^PF_BULK_WORKBENCH stage: " + stage + r"\s*$", output)) == 1,
                       "Missing or duplicate PF bulk Workbench stage: " + stage)
    construction = re.findall(r"(?m)^PF_BULK_WORKBENCH stage: construction (.+)$", output)
    progress = re.findall(r"(?m)^PF_BULK_WORKBENCH stage: advanced to tick ([0-9]+)\s*$", output)
    engine.require(len(construction) == 1 and len(progress) == 1 and int(progress[0]) >= 120,
                   "Incomplete PF bulk Workbench native execution")
    try:
        options = json.loads(construction[0])
    except (ValueError, TypeError) as exc:
        raise RuntimeError("Malformed PF bulk Workbench construction readback") from exc
    expected = {"pressure_bulk_transport": True, "pressure_bulk_ballistic_pour": 8,
                "pressure_bulk_inertia": True, "pressure_gas_cadence": 4,
                "pressure_gas_atmosphere_recheck": 8}
    engine.require(isinstance(options, dict) and all(
        type(options.get(key)) is type(value) and options[key] == value
        for key, value in expected.items()), "PF bulk Workbench construction readback differs")


    # Independently require actual new generations and execution, not merely
    # a successful process or the test's final summary line.
    output = (directory / "test_wave_fast_lip_workbench_apply.log").read_text(encoding="utf-8")
    def single(pattern, source_text=output):
        matches = re.findall(pattern, source_text)
        engine.require(len(matches) == 1, "Missing or duplicate Wave evidence: " + pattern)
        return matches[0]
    config = json.loads(single(r"(?m)^WAVE_FAST_LIP stage: configuration (\{.+\})$"))
    expected_wave = {"coast": 256, "rounds": 3, "speed": 512, "budget": 1024, "capacity": 32768}
    engine.require(isinstance(config, dict) and all(type(config.get(k)) is int and config[k] == v
                   for k, v in expected_wave.items()), "Wave native configuration differs")
    generations = [config.get("generation")] + [
        int(single(r"(?m)^WAVE_FAST_LIP stage: " + label + r" generation ([0-9]+)$"))
        for label in ("pf", "returned", "ordinary")]
    engine.require(all(type(g) is int and g > 0 for g in generations)
                   and all(a < b for a, b in zip(generations, generations[1:])),
                   "Wave/PF replacement generations did not advance")
    engine.require(int(single(r"(?m)^WAVE_FAST_LIP stage: advanced ticks ([0-9]+)$")) >= 120,
                   "Insufficient Fast lip execution")
    output = (directory / "test_workbench_wave_spill.log").read_text(encoding="utf-8")
    summary = json.loads(single(engine.CASE_MARKERS["test_workbench_wave_spill"], output))
    sections = {"native_admission", "native_conservation", "native_generic_ballistic",
                "native_body_push_reaction", "lab_controls", "workbench_apply", "workbench_generic_ballistic"}
    engine.require(type(summary.get("checks")) is int and summary["checks"] > 0
                   and summary.get("failures") == [] and set(summary.get("sections", {})) == sections
                   and all(summary["sections"][k] is True for k in sections), "Incomplete spill controls")
    capacity = json.loads(single(r"(?m)^WAVE_FAST_LIP_CAPACITY (\{.+\})$", output))
    engine.require(type(capacity.get("capacity")) is int and capacity["capacity"] == 32768
                   and type(capacity.get("ticks")) is int and capacity["ticks"] == 120
                   and type(capacity.get("launched")) is int and capacity["launched"] > 0
                   and type(capacity.get("peak")) is int and 0 < capacity["peak"] <= 32768
                   and type(capacity.get("capacity_skips")) is int and capacity["capacity_skips"] >= 0
                   and type(capacity.get("in_flight")) is int and capacity["in_flight"] >= 0
                   and isinstance(capacity.get("quantity"), str) and capacity["quantity"].isdigit()
                   and int(capacity["quantity"]) > 0, "Incomplete native high-capacity witness")
    output = (directory / "test_persistent_areas_ordinary_launcher.log").read_text(encoding="utf-8")
    launcher = json.loads(single(engine.CASE_MARKERS["test_persistent_areas_ordinary_launcher"], output))
    engine.require(type(launcher.get("checks")) is int and launcher["checks"] > 0
                   and type(launcher.get("failures")) is int and launcher["failures"] == 0
                   and type(launcher.get("native_generation")) is int and launcher["native_generation"] > 0
                   and type(launcher.get("completed_native_ticks")) is int
                   and launcher["completed_native_ticks"] > 0, "Incomplete explicit owner launcher evidence")


def verify_bundle(directory, platform, source, validated):
    manifest = _verify_bundle(directory, platform, source, validated)
    if validated:
        expected = ("wave-fast-lip-runtime-attempt-" + manifest["workflow_attempt"]
                    + "-" + platform + "-" + os.environ["GITHUB_RUN_ID"] + "/validation.json")
        engine.require(manifest.get("validation_output") == expected,
                       "Wave Fast lip #922 preflight artifact identity differs from validated attempt")
        report = json.loads((directory / "validation.json").read_text(encoding="utf-8"))
        engine.require(report.get("scope") == engine.EXECUTION_SCOPE, "Wave Fast lip #922 preflight execution scope differs")
    return manifest


def verify_native(log, output, source, name_filter):
    """Fail closed on absent, failing, skipped or zero-work native group output."""
    engine.context(source)
    engine.require(name_filter in NATIVE_FILTERS, "Unregistered native filter")
    data = log.read_bytes()
    text = data.decode("utf-8")
    passed = re.findall(r"(?m)^\[pass\] (.+?)\s*$", text)
    totals = re.findall(r"(?m)^([0-9]+) tests passed\s*$", text)
    engine.require(len(totals) == 1 and int(totals[0]) == len(passed) and passed,
                   "Missing or inconsistent native pass summary")
    engine.require(len(set(passed)) == len(passed) and all(name_filter in name for name in passed),
                   "Duplicate or foreign native test result")
    engine.require(re.search(r"(?im)^\[fail\]|\b(?:runtime error|AddressSanitizer|UndefinedBehaviorSanitizer|skipped)\b",
                             text) is None, "Native log contains a failure or skip")
    engine.require(all(name in passed for name in NATIVE_REQUIRED[name_filter]),
                   "Required native control did not run")
    receipt = engine.context(source) | {
        "schema": "wave-fast-lip-native-publication-gate-v1", "filter": name_filter, "passed": passed,
        "log_sha256": hashlib.sha256(data).hexdigest(), "log_bytes": len(data),
    }
    engine.write_json(output, receipt)
    return receipt


engine.focused_cases = focused_cases
engine.verify_bundle = verify_bundle
engine.verify_case_results = verify_case_results


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "verify-native":
        parser = argparse.ArgumentParser(description=verify_native.__doc__)
        parser.add_argument("command", choices=["verify-native"])
        parser.add_argument("--source-sha", required=True)
        parser.add_argument("--filter", required=True, choices=NATIVE_FILTERS)
        parser.add_argument("--log", type=Path, required=True)
        parser.add_argument("--output", type=Path, required=True)
        args = parser.parse_args()
        verify_native(args.log, args.output, args.source_sha, args.filter)
        return 0
    return engine.main()


if __name__ == "__main__":
    raise SystemExit(main())
