#!/usr/bin/env python3
"""Source-matched runtime custody for the production convergence candidate.

Use a private instance of the established four-path publisher. Its exact source,
Git input ledgers, target-OS execution, LFS pointer and source-lease checks stay
intact. This profile owns only its branch, explicit request and focused cases;
it cannot arm any earlier programme or establish owner physical acceptance.
"""
from __future__ import annotations

from importlib.util import module_from_spec, spec_from_file_location
import json
import os
from pathlib import Path
import re
import tempfile
from types import SimpleNamespace

_spec = spec_from_file_location(
    "_production_convergence_private_runtime_engine",
    Path(__file__).with_name("lcb001_shared_contract_runtime_publication.py"),
)
engine = module_from_spec(_spec)
_spec.loader.exec_module(engine)
_old_workflow, _old_request = engine.WORKFLOW, engine.REQUEST
engine.BRANCH = "integration/production-convergence-closeout-001"
engine.WORKFLOW = ".github/workflows/production-runtime-publication.yml"
engine.REQUEST = "tools/ci/production_runtime_publish_request.json"
engine.EVIDENCE = "docs/audits/production-convergence-closeout-001/runtime-publication.md"
engine.PRESSURE_CASE = "godot/tests/test_workbench_owner_deadline.gd"
engine.BUNDLE_PREFIX = "production-convergence-runtime"
engine.REQUEST_VALUE = {
    "schema": "production-convergence-runtime-publish-request-v1",
    "family": "production-convergence-closeout-001",
    "variant": "qualified-production-candidate",
    "scope": "linux-windows-native-wave-worker-lifecycle",
    "intent": "publish-source-matched-runtimes",
}
engine.CASE_MARKERS = {
    "test_coupling_lockstep_semantics": r"(?m)^COUPLING_LOCKSTEP_SEMANTICS ok\s*$",
    "test_coupling_lockstep_desktop": r"(?m)^COUPLING_LOCKSTEP_DESKTOP_RESULT assertions=[1-9][0-9]* failures=0\s*\Z",
    "test_simulation_worker_interest_ownership": r"(?m)^SIMULATION_WORKER_INTEREST_OWNERSHIP: [1-9][0-9]* assertions; 0 failures\s*$",
    "test_workbench_owner_deadline": r"(?m)^WORKBENCH_OWNER_DEADLINE: [1-9][0-9]* checks, 0 failures\s*$",
    "test_workbench_physics_publication": r"(?m)^PHYSICS_PUBLICATION_RESULT (\{[^\n]+\})\s*$",
    "test_workbench_native_rendezvous_integration": r"(?m)^PHYSICS_PUBLICATION_RESULT (\{[^\n]+\})\s*$",
    "test_workbench_physics_pacing": r"(?m)^PHYSICS_PACING_RESULT (\{[^\n]+\})\s*$",
    "test_workbench_failure_recovery": r"(?m)^WORKBENCH_FAILURE_RECOVERY (\{[^\n]+\})\s*$",
    "test_wave_flow": r"(?m)^WAVE_FLOW: [1-9][0-9]* assertions; 0 failures; completed=(\{[^\n]+\})\s*$",
    "test_workbench_wave": r"(?m)^WORKBENCH_WAVE_RESULT (\{[^\n]+\})\s*$",
    "test_workbench_wave_spill": r"(?m)^WORKBENCH_WAVE_SPILL (\{[^\n]+\})\s*$",
    "test_persistent_area_native_bridge": r"(?m)^GEN006_NATIVE_BRIDGE assertions=[1-9][0-9]* failures=0 native_catchup_ticks=65 native_step_us=[0-9]+ checkpoint_bytes=[1-9][0-9]* final_physical=\S+\s*$",
    "test_persistent_area_residency_native": r"(?m)^GEN006_NATIVE_RESIDENCY_RESULT (\{[^\n]+\})\s*$",
}
# Keep each existing case's registered watchdog. The profile does not silently
# extend a failing test or change the shared runner's acceptance policy.
engine.CASE_TIMEOUTS = {}
engine.EXECUTION_SCOPE = (
    "Import and thirteen headless regressions covering native Wave/spill, "
    "lockstep, owner deadlines, publication, rendezvous, pacing, failure recovery, "
    "worker-interest ownership and persistent-area native replacement on the "
    "actual target OS, with independent per-case user-data directories. "
    "Combined differential, sanitizer, full-suite, graphical and owner physical "
    "qualification remain separately identified gates."
)
engine.BUILD_EXACT = (set(engine.BUILD_EXACT) - {_old_workflow, _old_request}) | {
    engine.WORKFLOW, engine.REQUEST, engine.EVIDENCE,
    "tools/ci/production_runtime_publication.py",
    "tools/ci/test_production_runtime_publication.py",
    "tools/ci/test_production_evaluator.py",
    "tools/ci/execution_policy.py", "tools/ci/execution_telemetry.py",
    "tools/ci/godot_scheduling.py", "tools/ci/godot_scheduling_profile.json",
    "tools/ci/_architecture_campaign_context.py", "tools/ci/run_art_local_close.py",
    "tools/package_production_convergence.py", "tools/package_explore001_candidate.py",
    "tools/acceptance/production_convergence_owner.ps1", "tools/acceptance/gentek80_owner.ps1",
    "tools/ci/native_candidate_identity.py", "tools/ci/stage_windows_vc_runtime.ps1",
    "tools/ci/check_repository.py", "tools/ci/check_docs.py", "tools/ci/check_swarm_runtime.py",
    "tools/material_catalogue/compatibility.py", "godot/tools/swarm004-runtime.windows.json",
    "docs/operations/production-convergence-closeout.md",
}

WAVE_SECTIONS = {
    "test_wave_flow": {
        "native_configuration", "mass_readback", "region_pause", "state_identity",
        "save_refusal", "solver_comparison", "fixtures", "rapier_contact", "needle_contact",
    },
    "test_workbench_wave": {
        "activation", "parameters", "workers_substeps", "runtime_apply", "regeneration",
        "scenario_change", "pause_resume", "invalid_recovery", "solver_switch",
        "comparison_scenes", "native_validation", "failure_recovery",
    },
    "test_workbench_wave_spill": {
        "native_admission", "native_conservation", "native_generic_ballistic",
        "native_body_push_reaction", "lab_controls", "workbench_apply", "workbench_generic_ballistic",
    },
}
JSON_COUNTS = {
    "test_workbench_physics_publication": "checks",
    "test_workbench_native_rendezvous_integration": "checks",
    "test_workbench_physics_pacing": "checks",
    "test_workbench_wave": "assertions",
    "test_workbench_wave_spill": "checks",
    "test_persistent_area_residency_native": "assertions",
}
_verify_case_results = engine.verify_case_results

# The CLI child runs three expectations and six check_clean expectations. The
# complete parent exercises all five scenarios and at least one body: at least
# 64 expectations. Captured child stdout must not masquerade as parent completion.
LOCKSTEP_CLI_CHILD_ASSERTIONS = 9
LOCKSTEP_PARENT_MIN_ASSERTIONS = 64
LOCKSTEP_PARENT_PHASES = ("sandbox+actor", "lab", "slow")


def verify_lockstep_desktop_output(output: str) -> None:
    summaries = list(re.finditer(
        r"(?m)^COUPLING_LOCKSTEP_DESKTOP_RESULT assertions=([0-9]+) failures=([0-9]+)\s*$", output))
    engine.require(len(summaries) in (1, 2)
                   and all(int(row[2]) == 0 for row in summaries)
                   and int(summaries[-1][1]) >= LOCKSTEP_PARENT_MIN_ASSERTIONS
                   and (len(summaries) == 1 or int(summaries[0][1]) == LOCKSTEP_CLI_CHILD_ASSERTIONS),
                   "Incomplete or ambiguous lockstep parent/CLI-child receipt")
    positions = []
    for phase in LOCKSTEP_PARENT_PHASES:
        matches = list(re.finditer(r"(?m)^COUPLING_LOCKSTEP_DESKTOP " + re.escape(phase) + r" [^\n]+$", output))
        engine.require(len(matches) == 1, "Missing or duplicate lockstep parent phase: " + phase)
        positions.append(matches[0].start())
    engine.require(positions == sorted(positions) and positions[-1] < summaries[-1].start(),
                   "Lockstep parent phases did not precede final completion")




def verify_case_results(directory: Path, report: dict) -> None:
    # Retain independent log digests, exact ordered coverage, process status,
    # diagnostic rejection and unique summary checks from the shared custodian.
    _verify_case_results(directory, report)
    verify_lockstep_desktop_output((directory / "test_coupling_lockstep_desktop.log").read_text(encoding="utf-8"))
    isolation = [row.get("user_data_isolation", {}) for row in report["results"]]
    directories = [row.get("directory") for row in isolation]
    engine.require(all(row.get("policy") == "fresh-per-case-v1" and row.get("removed_after_exit") is True
                       for row in isolation)
                   and all(isinstance(path, str) and path for path in directories)
                   and len(set(directories)) == len(directories),
                   "Required cases did not use distinct retired user-data directories")
    for name in (*JSON_COUNTS, "test_workbench_failure_recovery", "test_wave_flow"):
        output = (directory / (name + ".log")).read_text(encoding="utf-8")
        try:
            value = json.loads(re.findall(engine.CASE_MARKERS[name], output)[0])
        except (ValueError, TypeError, IndexError) as exc:
            raise RuntimeError("Malformed completed-case receipt: " + name) from exc
        engine.require(isinstance(value, dict), "Case receipt is not an object: " + name)
        if name != "test_wave_flow":
            failures = value.get("failures")
            engine.require(failures == [] or (type(failures) is int and failures == 0),
                           "Case receipt contains failures: " + name)
        if name in JSON_COUNTS:
            count = value.get(JSON_COUNTS[name])
            engine.require(type(count) is int and count > 0, "Vacuous case receipt: " + name)
        if name == "test_workbench_physics_pacing":
            engine.require(type(value.get("phases")) is int and value["phases"] > 0,
                           "Missing completed physical pacing phases")
        if name in WAVE_SECTIONS:
            sections = value if name == "test_wave_flow" else value.get("sections")
            engine.require(isinstance(sections, dict) and set(sections) == WAVE_SECTIONS[name]
                           and all(item is True for item in sections.values()),
                           "Incomplete Wave helper sections: " + name)
    engine.require(report.get("scope") == engine.EXECUTION_SCOPE,
                   "Runtime acceptance scope differs from the registered campaign")


_runner = engine.runner


def isolated_run_case(godot, case, output_dir, role, *, env=None, **kwargs):
    """Give each child process fresh preferences without changing owner defaults."""
    output_dir = Path(output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="userdata-" + case.name + "-", dir=output_dir) as userdata:
        process_env = dict(os.environ if env is None else env)
        process_env.update({key: str(Path(userdata).resolve()) for key in (
            "APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME",
        )})
        process_env["CYBERSAND_SOURCE_REVISION"] = os.environ.get("GITHUB_SHA", "")
        result, failed = _runner.run_case(godot, case, output_dir, role, env=process_env, **kwargs)
    result = dict(result)
    result["user_data_isolation"] = {"policy": "fresh-per-case-v1", "directory": userdata,
                                     "removed_after_exit": not Path(userdata).exists()}
    return result, failed


# Keep this profile's runner policy private as well: importing it alongside an
# older publisher cannot alter that programme's runner or test environment.
engine.runner = SimpleNamespace(**vars(_runner))
engine.runner.run_case = isolated_run_case
engine.verify_case_results = verify_case_results



# Each retained artifact identifies its producer attempt. A downstream rerun may
# consume an earlier successful producer, so verification binds the receipt to
# its recorded attempt, not automatically to the current runner's attempt.
_write_json = engine.write_json
_verify_bundle = engine.verify_bundle


def validation_output(platform: str, workflow_run: str, attempt: str) -> str:
    prefix = "https://github.com/techrote/cybersand/actions/runs/"
    engine.require(platform in engine.RUNTIMES and isinstance(workflow_run, str)
                   and workflow_run.startswith(prefix)
                   and re.fullmatch(r"[1-9][0-9]*", workflow_run[len(prefix):]) is not None
                   and isinstance(attempt, str) and re.fullmatch(r"[1-9][0-9]*", attempt) is not None,
                   "Invalid validation artifact producer identity")
    return (engine.BUNDLE_PREFIX + "-" + platform + "-" + workflow_run[len(prefix):]
            + "-" + attempt + "/validation.json")


def write_execution_json(path: Path, value: object) -> None:
    """Bind newly generated execution receipts before their digests are taken."""
    if isinstance(value, dict) and path.name == "validation.json":
        value = dict(value)
        identity = {
            "workflow_run": "https://github.com/techrote/cybersand/actions/runs/" + os.environ["GITHUB_RUN_ID"],
            "workflow_attempt": os.environ["GITHUB_RUN_ATTEMPT"],
        }
        validation_output(value["platform"], identity["workflow_run"], identity["workflow_attempt"])
        for key, expected in identity.items():
            engine.require(value.get(key, expected) == expected, "Execution producer changed: " + key)
            value[key] = expected
    elif isinstance(value, dict) and value.get("status") == "validated-development-runtime":
        value = dict(value)
        value["validation_output"] = validation_output(
            value["platform"], value["workflow_run"], value["workflow_attempt"])
    _write_json(path, value)


def verify_attempt_provenance(manifest: dict, report: dict, platform: str) -> None:
    expected = validation_output(platform, manifest.get("workflow_run"), manifest.get("workflow_attempt"))
    engine.require(manifest.get("validation_output") == expected,
                   "Validation artifact does not identify its producer attempt")
    engine.require(all(report.get(key) == manifest.get(key)
                       for key in ("workflow_run", "workflow_attempt")),
                   "Execution receipt producer differs from runtime provenance")


def verify_bundle(directory: Path, platform: str, source: str, validated: bool) -> dict:
    manifest = _verify_bundle(directory, platform, source, validated)
    if validated:
        report = json.loads((directory / "validation.json").read_text(encoding="utf-8"))
        verify_attempt_provenance(manifest, report, platform)
    return manifest


engine.write_json = write_execution_json
engine.verify_bundle = verify_bundle

# Public operations retain the established custodian's context checks.
record_build = engine.record_build
verify_bundle = engine.verify_bundle
check_source = engine.check_source
runtime_identity = engine.runtime_identity
input_ledgers = engine.input_ledgers


if __name__ == "__main__":
    raise SystemExit(engine.main())
