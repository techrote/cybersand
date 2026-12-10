#!/usr/bin/env python3
"""Discriminate the known observer refusal from altered actual Step evidence."""
import argparse
import copy
import json
from pathlib import Path

import timing_step_refusal_addendum as replay


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--application-root", type=Path, required=True)
    parser.add_argument("--observer-root", type=Path, required=True)
    parser.add_argument("--repository-root", type=Path, required=True)
    parser.add_argument("--campaign", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    original = replay.load(args.campaign)
    fixed, scope, step, _ = replay.helpers(args.application_root.resolve(), args.observer_root.resolve(),
                                         args.repository_root.resolve(), original)
    def read(document):
        return replay.replay_known_refusal(document, args.campaign.resolve().parent, fixed, scope, step)
    positive = read(original)
    controls = []
    def control(label, mutation):
        document = copy.deepcopy(original)
        mutation(document)
        try:
            read(document)
        except (ValueError, KeyError, TypeError) as error:
            controls.append({"name": label, "rejected": True, "reason": str(error)})
        else:
            controls.append({"name": label, "rejected": False})
    control("outer-status-passed", lambda d: d.update(status="passed"))
    control("outer-errors-empty", lambda d: d.update(errors=[]))
    control("outer-errors-additional", lambda d: d["errors"].append("Source changed"))
    control("outer-unrelated-refusal", lambda d: d.update(errors=["ValueError('Actual image differs')"]))
    control("unexpected-existing-comparison", lambda d: d.update(comparison={}))
    control("wrong-source", lambda d: d["source"].update(commit="a" * 40))
    control("wrong-observer", lambda d: d["observer"].update(commit="b" * 40))
    control("wrong-observer-driver", lambda d: d["observer"]["files"].update({replay.DRIVER: "c" * 64}))
    control("wrong-run", lambda d: d.update(run_id="48589240924"))
    control("wrong-attempt", lambda d: d.update(run_attempt="2"))
    control("missing-fourth-process", lambda d: d["executions"].pop())
    for index in range(4):
        def row_control(label, mutation):
            control(f"arm{index}-{label}", lambda d: mutation(d["executions"][index]))
        row_control("derived-flag-unexpected", lambda r: r.update(failed=False))
        row_control("unrelated-reader-refusal", lambda r: r.update(error="ValueError('Different image')"))
        row_control("unexpected-completed-validation", lambda r: r.update(validation={}))
        row_control("supervisor-failed", lambda r: r["process"].update(status="failed"))
        row_control("diagnostic-null", lambda r: r["process"].update(diagnostic_error=None))
        row_control("diagnostic-true", lambda r: r["process"].update(diagnostic_error=True))
        row_control("diagnostic-integer-zero", lambda r: r["process"].update(diagnostic_error=0))
        row_control("exit-bool-false", lambda r: r["process"].update(returncode=False))
        row_control("timeout-evidence", lambda r: r["process"].update(timeout_diagnostics={"timed_out": True}))
        row_control("not-natural", lambda r: r["process"].update(natural_completion=False))
        row_control("missing-phase-readback", lambda r: r.pop("phase_policy_joins"))
        row_control("changed-raw-digest", lambda r: r.update(raw_sha256="f" * 64))
        row_control("changed-log-digest", lambda r: r.update(log_sha256="e" * 64))
        row_control("changed-owner-scope", lambda r: r.update(owner_scope_trace={}))
        row_control("changed-actual-work", lambda r: r["readback"].update(actual_work_identity_sha256="d" * 64))
    result = {"schema": "cybersand.006b.step-known-refusal-controls.v1",
        "status": "PASS" if all(c["rejected"] for c in controls) else "FAIL",
        "actual_positive_steps": positive["corrected_comparison"]["actual_steps"],
        "positive_source_sha256": replay.digest(args.campaign), "adverse_controls": len(controls),
        "rejected": sum(c["rejected"] for c in controls), "controls": controls,
        "addendum_sha256": replay.digest(Path(replay.__file__)), "controls_sha256": replay.digest(Path(__file__)),
        "scope": "Portable reader controls using retained actual Step records; no new application execution"}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps({k: result[k] for k in ("status", "actual_positive_steps", "adverse_controls", "rejected")}))
    return int(result["status"] != "PASS")


if __name__ == "__main__":
    raise SystemExit(main())
