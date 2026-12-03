#!/usr/bin/env python3
"""Source-matched cumulative runtime publication with both donor contracts.

The established production custodian remains private and unchanged. This profile
adds the exact admission, fingerprint and supported continuation witnesses to its
thirteen retained runtime cases. It never establishes physical owner acceptance.
"""
from __future__ import annotations

from importlib.util import module_from_spec, spec_from_file_location
import argparse
from dataclasses import replace
import json
import os
from pathlib import Path
import re
import sys

from mainline_native_publication_view import (
    canonical_bytes, make_native_publication_view, verify_native_publication_view,
)

import mainline_convergence_request as checkpoint
from mainline_convergence_request import REQUIRED_ANCESTORS

_spec = spec_from_file_location(
    "_mainline_private_production_runtime",
    Path(__file__).with_name("production_runtime_publication.py"),
)
production = module_from_spec(_spec)
_spec.loader.exec_module(production)
engine = production.engine
_old_workflow, _old_request, _old_evidence = engine.WORKFLOW, engine.REQUEST, engine.EVIDENCE
engine.BRANCH = "integration/mainline-convergence-002"
engine.WORKFLOW = ".github/workflows/mainline-runtime-publication.yml"
engine.REQUEST = checkpoint.PUBLICATION_REQUEST
engine.EVIDENCE = "docs/audits/mainline-convergence-002/runtime-publication.md"
engine.BUNDLE_PREFIX = "mainline-convergence-runtime"
engine.REQUEST_VALUE = dict(checkpoint.PUBLICATION_VALUE)
engine.CASE_MARKERS = dict(engine.CASE_MARKERS, **{
    "test_liquid_host_evidence": r"(?m)^LIQUID_HOST_EVIDENCE: [1-9][0-9]* assertions, 0 failures\s*$",
    "test_prepared_admission_diagnostics": r"(?m)^PREPARED_ADMISSION_DIAGNOSTICS: [1-9][0-9]* assertions; 0 failures\s*$",
    "test_native_runtime_file_observation": r"(?m)^NATIVE_RUNTIME_FILE_OBSERVATION: [1-9][0-9]* assertions; 0 failures\s*$",
    "test_native_sha256_paths": r"(?m)^NATIVE_SHA256_PATHS: [1-9][0-9]* assertions; 0 failures\s*$",
    "test_workbench_rectangles_memo": r"(?m)^WORKBENCH_RECTANGLES_MEMO checks=[1-9][0-9]* failures=0 cold_us=[0-9]+ warm_us=[0-9]+\s*$",
    "test_liquid_physical_transaction": r"(?m)^LIQUID_PHYSICAL_TRANSACTION: [1-9][0-9]* assertions; 0 failures\s*$",
    "test_hard_surface_incremental_packet": r"(?m)^HARD_SURFACE_INCREMENTAL [1-9][0-9]* checks passed\s*$",
    "test_lcb_inertial_adapter": r"(?m)^LCB_INERTIAL_ADAPTER: [1-9][0-9]* assertions; 0 failures; completed=(\{[^\n]+\})\s*$",
    "test_lcb_pressure_reference": r"(?m)^LCB_PRESSURE_REFERENCE: [1-9][0-9]* assertions; 0 failures; completed=(\{[^\n]+\})\s*$",
})
engine.EXECUTION_SCOPE = (
    "Import and twenty-two headless regressions covering the retained native "
    "Wave/spill, worker, lockstep, pacing and persistent-area lifecycle contracts, "
    "plus prepared admission, exact scoped host provenance, runtime identity, accelerated/portable SHA-256, "
    "terrain memoisation, exact physical transactions, collider extraction and "
    "supported Current pressure/inertial continuation, on the actual target OS "
    "with independent per-case user-data directories. Full cumulative Native, "
    "differential, sanitizer, application, graphical and owner physical "
    "qualification remain separately identified gates."
)
engine.BUILD_EXACT = (set(engine.BUILD_EXACT) - {_old_workflow, _old_request, _old_evidence}) | {
    engine.WORKFLOW, engine.REQUEST, checkpoint.REQUEST, engine.EVIDENCE,
    "tools/ci/mainline_runtime_publication.py", "tools/ci/test_mainline_runtime_publication.py",
    "tools/ci/mainline_native_publication_view.py", "tools/ci/test_mainline_native_publication_view.py",
    "tools/ci/test_mainline_evaluator.py", "tools/package_mainline_convergence.py",
    "tools/ci/mainline_runtime_shards.py", "tools/ci/test_mainline_runtime_shards.py",
    "tools/ci/godot_attempt_custody.py", "tools/ci/performance_history.py",
    "tools/ci/download_godot_custody.py", "tools/ci/test_download_godot_custody.py",
    "tools/ci/test_godot_attempt_custody.py",
    "tools/ci/mainline_convergence_request.py",
    "docs/operations/mainline-convergence-owner.md",
    ".github/workflows/mainline-workbench-observation.yml",
    "tools/mainline_convergence/test_published_runtime.py",
    "tools/mainline_convergence/published_runtime.py",
    "tools/mainline_convergence/prepare_observation_engine.py",
    "tools/mainline_convergence/run_workbench_admission.py",
    "tools/mainline_convergence/native_worker_scaling.py",
    "tools/mainline_convergence/verify_windows_results.py",
    "tools/simulation_qualification/performance.py",
    "tools/pubpres_mainline/common.py", "tools/pubpres_mainline/run_spawn.py",
    "tools/pubpres_mainline/spawn_latency.gd", "tools/pubpres003/run_focus.py",
    "tools/pubpres_recovery_windows/owner_start.gd",
    "tools/pubpres_final_observers/execute_with_resources.py",
    "tools/pubpres_final_observers/execution_contract.py",
    "tools/pubpres_final_observers/resource_sampler.py",
    "tools/pubpres_final_observers/process_discovery.py",
    "tools/pubpres_playability/run_campaign.py", "tools/pubpres_playability/results.py",
    "tools/pubpres_playability/results_same_frame.py", "tools/pubpres_playability/campaign.json",
    "tools/pubpres_playability_build/build_runtime.py", "tools/pubpres_playability_build/process_owner.py",
    "tools/pubpres_playability_build/dependency_custody.py",
    # Imported verifier, scheduler and retained observer dependencies are also
    # implementation inputs. The post-publication adapter checks this complete
    # ledger before running its separately recorded measurement driver closure.
    "tools/ci/godot_job_plan.py", "tools/ci/job_performance.py",
    "tools/ci/rapier_candidate_identity.py", "tools/docs/engineering_history.py",
    "tools/docs/retrieval_policy.py", "tools/pubpres003/audit_traces.py",
    "tools/pubpres003/causal_trace.py", "tools/pubpres_final/runtime_replay.py",
    "tools/pubpres_final_recovery/retained_runtime.py",
}
RUNTIME_SHARD_COUNT = 4
_focused_cases = engine.focused_cases


def focused_cases(discovered):
    cases = _focused_cases(discovered)
    # Retain each registered test watchdog and the current shared import bound.
    cases[0] = replace(cases[0], timeout=engine.runner.execution_policy.watchdog_seconds("godot_import_seconds"))
    return cases


engine.focused_cases = focused_cases
INERTIAL_SECTIONS = {
    "oracle_parameters", "instance_readback", "radius_transaction",
    "mixed_workers", "cyps_continuation", "default_preservation",
}
SHA_LENGTHS = 37  # Twelve boundary lengths, 24 seeded lengths, one large payload.


def verify_case_results(directory: Path, report: dict) -> None:
    # The private production verifier retains complete ordered coverage, exact
    # log digests, process exits, unique summaries, inherited sections and actual
    # successful parent completion. Its globals point at this private engine.
    production.verify_case_results(directory, report)
    output = (directory / "test_lcb_inertial_adapter.log").read_text(encoding="utf-8")
    try:
        sections = json.loads(re.findall(engine.CASE_MARKERS["test_lcb_inertial_adapter"], output)[0])
    except (ValueError, TypeError, IndexError) as exc:
        raise RuntimeError("Malformed inertial continuation helper sections") from exc
    engine.require(isinstance(sections, dict) and set(sections) == INERTIAL_SECTIONS
                   and all(value is True for value in sections.values()),
                   "Incomplete inertial continuation helper sections")
    output = (directory / "test_native_sha256_paths.log").read_text(encoding="utf-8")
    rows = re.findall(r"(?m)^NATIVE_SHA256_PATHS: compression=(x86_sha_extensions|portable) "
                      r"qualification=(accelerated_and_portable|portable_fallback_only) lengths=([0-9]+)\s*$", output)
    engine.require(len(rows) == 1 and int(rows[0][2]) == SHA_LENGTHS
                   and {"x86_sha_extensions": "accelerated_and_portable",
                        "portable": "portable_fallback_only"}[rows[0][0]] == rows[0][1],
                   "Incomplete or mislabelled accelerated/portable SHA-256 qualification")
    if "runtime_shards" in report:
        expected = {f"execution-shard-{index}.json" for index in range(RUNTIME_SHARD_COUNT)}
        expected |= {f"shard-import-{index}.log" for index in range(1, RUNTIME_SHARD_COUNT)}
        expected.add("artifact-custody.json")
        supplemental = report.get("supplemental_files_sha256", {})
        engine.require(report["runtime_shards"].get("count") == RUNTIME_SHARD_COUNT
                       and set(supplemental) == expected, "Incomplete runtime shard provenance inventory")
        for name, expected_digest in supplemental.items():
            engine.require(engine.runner.sha256(directory / name) == expected_digest,
                           "Runtime shard provenance digest mismatch: " + name)


engine.verify_case_results = verify_case_results
_runner = production._runner
_check_source = engine.check_source


def require_publication_request(source):
    path = engine.ROOT / engine.REQUEST
    engine.require(path.is_file() and not path.is_symlink(), "Missing explicit cumulative publish request")
    payload = path.read_bytes().replace(b"\r\n", b"\n")
    engine.require(engine.git("show", source + ":" + engine.REQUEST) == payload,
                   "Cumulative publish request differs from source commit")
    value = json.loads(payload)
    engine.require(isinstance(value, dict) and set(value) == set(engine.REQUEST_VALUE) | {"expected_parent", "request_sequence"},
                   "Invalid cumulative publication request fields")
    engine.require(type(value.get("request_sequence")) is int and value["request_sequence"] > 0
                   and isinstance(value.get("expected_parent"), str)
                   and re.fullmatch(r"[0-9a-f]{40}", value["expected_parent"]), "Invalid cumulative publication request parent or sequence")
    engine.require(value == checkpoint.publication_request_value(value.get("expected_parent", ""), value.get("request_sequence")),
                   "Invalid cumulative publication request identity or sequence")
    engine.require((engine.ROOT / engine.PRESSURE_CASE).is_file()
                   and all((engine.ROOT / "godot/tests" / (name + ".gd")).is_file() for name in engine.CASE_MARKERS),
                   "Required focused native regression is not implemented")
    engine.require((engine.ROOT / engine.EVIDENCE).is_file(), "Cumulative runtime publication evidence file is missing")


def request_parent(source):
    parents = engine.git("rev-list", "--parents", "-n", "1", source).decode().split()
    if len(parents) != 2:
        return None
    changed = engine.git("diff", "--name-only", parents[1], source).decode().splitlines()
    return parents[1] if set(changed) == {engine.REQUEST, checkpoint.REQUEST} else None


def check_source(args):
    engine.context(args.source_sha)
    engine.require_publication_request(args.source_sha)
    parent = request_parent(args.source_sha)
    engine.require(parent is not None, "Runtime publication requires an atomic request-only paired source checkpoint")
    checkpoint.validate(args.source_sha, root=engine.ROOT,
                        allowed_dirty=set(engine.RUNTIMES.values()) | set(engine.MANIFESTS.values()),
                        require_publication=True, required_ancestors=REQUIRED_ANCESTORS)
    _check_source(args)


def admit(args):
    engine.context(args.source_sha)
    armed = request_parent(args.source_sha) is not None and (engine.ROOT / engine.REQUEST).is_file()
    if armed:
        check_source(args)
    with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as output:
        output.write("armed=" + str(armed).lower() + "\n")
    print("Source-matched publication request admitted" if armed else "No new request-only source checkpoint; runtime build/publication disabled")



_stage_full_bundles = engine.stage
_check_full_index = engine.check_index


def stage(args):
    """Verify unchanged full bundles, then publish their exactly bound native view."""
    _stage_full_bundles(args)
    for platform, directory in (("linux", args.linux_bundle), ("windows", args.windows_bundle)):
        raw = engine.manifest_path(directory, platform).read_bytes()
        view = make_native_publication_view(raw)
        verify_native_publication_view(view, raw)
        engine.write_json(engine.ROOT / engine.MANIFESTS[platform], view)


def check_index(args):
    _check_full_index(args)
    expected = engine.context(args.source_sha) | engine.input_ledgers(args.source_sha)
    expected.pop("workflow_attempt")
    for platform, relative in engine.MANIFESTS.items():
        view = json.loads((engine.ROOT / relative).read_bytes())
        full = verify_native_publication_view(view)
        identity = engine.runtime_identity(engine.ROOT / engine.RUNTIMES[platform], platform)
        required = expected | identity | {"schema_version": 1, "platform": platform,
            "status": "validated-development-runtime", "evidence": engine.EVIDENCE}
        engine.require(all(full.get(key) == value for key, value in required.items()),
                       "Published native view changed complete fresh build/application custody: " + platform)


engine.stage = stage
engine.check_index = check_index

engine.require_publication_request = require_publication_request
engine.check_source = check_source
record_build = engine.record_build
verify_bundle = engine.verify_bundle
runtime_identity = engine.runtime_identity
input_ledgers = engine.input_ledgers


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "admit":
        parser = argparse.ArgumentParser(description=__doc__)
        parser.add_argument("command", choices=("admit",))
        parser.add_argument("--source-sha", required=True)
        admit(parser.parse_args())
    else:
        raise SystemExit(engine.main())
