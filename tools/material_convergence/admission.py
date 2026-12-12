"""Reduce source-bound hosted evidence; skipped and prior-source work never pass."""
from __future__ import annotations
import argparse
from copy import deepcopy
from dataclasses import dataclass
import hashlib
import json
from pathlib import Path
import re
import sys
from typing import Any

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'ci'))
from godot_attempt_custody import execution_key

SCHEMA = "cybersand.material-convergence.admission.v1"
STATES = {"passed", "failed", "incomplete", "skipped", "invalid", "unsupported"}
SHA = re.compile(r"[0-9a-f]{40}\Z")
PREFIX = "megaflora-performance-001-"

@dataclass(frozen=True)
class Gate:
    key: str
    job: str
    steps: tuple[str, ...]
    artifacts: tuple[str, ...]

GATES = (
    Gate("registration", "Authenticate campaign scope and unchanged native timing inputs",
         ("Bind execution source separately from delivery source",), ("registration",)),
    Gate("native-materials", "Integrated botanical and retained material invariants",
         ("Validate source and delivery contracts",), ("source",)),
    Gate("material-retention", "Registered baseline and candidate material performance",
         ("Enforce registered unchanged-workload throughput gate",), ("performance",)),
    Gate("native-exactness", "Exact botanical trajectories, worker parity and sanitizers",
         ("Compare frozen control and complete candidate", "Run independent ASan and UBSan trajectory campaign"),
         ("exact",)),
    Gate("windows-build", "Pinned Windows native cross-build",
         ("Build and attest the Windows candidate",), ("windows-build",)),
    Gate("windows-msvc", "MSVC native botanical and material regressions",
         ("Compile and execute with the actual Windows compiler",
          "Compare exact Windows trajectories and build ready native controls"),
         ("msvc", "native-comparison")),
    Gate("linux-build", "Source-bound Linux runtime for cumulative botanical applications",
         ("Build the source-matched Linux runtime",), ("linux-build",)),
    Gate("linux-application", "Native parity, sanitizers and Linux current-scene audition",
         ("Execute Linux native and graphical current-scene evidence",
          "Exercise all thirteen native botanical landscapes on Linux",
          "Exercise ordinary mature rest and local damage on Linux",
          "Exercise all 198 material slots on a real Linux display"), ("linux",)),
    Gate("windows-application", "Windows source-bound botanical application qualification",
         ("Execute target-OS native and graphical current-scene tests",
          "Exercise all thirteen native botanical landscapes on Windows",
          "Exercise ordinary mature rest, cutting, live paint and authored reopening",
          "Exercise all 198 material slots on the Windows renderer"), ("windows-application",)),
    Gate("linux-legacy-application", "Linux original botanical landscape qualification",
         ("Exercise all ten original botanical landscapes on Linux",), ("linux-legacy-botanical",)),
    Gate("windows-legacy-application", "Windows original botanical landscape qualification",
         ("Exercise all ten original botanical landscapes on Windows",), ("windows-legacy-botanical",)),
    Gate("botanical-original-costs", "Botanical active growth, maturity and predecessor comparison",
         ("Exercise all six required extents and controlled predecessor worlds",), ("botanical-costs",)),
    Gate("windows-package", "Assemble immutable cumulative Windows evaluator",
         ("Seal source-bound cumulative Windows evaluator",), ("owner-windows",)),
    Gate("windows-assembly", "Qualified Windows assembly and relocated offline evaluator",
         ("Verify the immutable archive in a relocated directory",), ("windows-evidence",)),
    Gate("windows-independent-extraction", "Independently downloaded Windows archive and shipped commands",
         ("Verify and execute the exact published archive from a new machine",
          "Replay complete publication consumer contract against the actual archive"), ("independent-windows",)),
) + tuple(
    Gate("matched-" + case, "Matched ABBA " + case,
         ("Compare complete unchanged workloads on the same host",), ("matched-" + case,))
    for case in (
        "botanical-monument-512x512", "botanical-forest-512x512", "botanical-fungal-512x512",
        "botanical-forest-2048x1024", "botanical-forest-8192x1024", "botanical-fungal-8192x1024",
        "botanical-rested-cut-recovery-2048x1024",
    )
)


def positive_int(value: Any) -> bool:
    return type(value) is int and value > 0


def snapshot_errors(snapshot: dict) -> list[str]:
    run = snapshot.get("run", {})
    errors = []
    if not positive_int(run.get("id")) or not positive_int(run.get("run_attempt")):
        errors.append("Missing exact run/attempt identity")
    if not isinstance(run.get("head_sha"), str) or not SHA.fullmatch(run["head_sha"]):
        errors.append("Missing full execution source")
    endpoint = f"/repos/techrote/cybersand/actions/runs/{run.get('id')}/attempts/{run.get('run_attempt')}/jobs"
    if snapshot.get("jobs_endpoint") != endpoint:
        errors.append("Jobs were not collected from the declared exact-attempt endpoint")
    for key in ("jobs", "artifacts"):
        response = snapshot.get(key, {})
        items = response.get(key)
        if not isinstance(items, list) or type(response.get("total_count")) is not int or response["total_count"] != len(items):
            errors.append(f"Incomplete {key} pagination")
            continue
        ids = [item.get("id") for item in items]
        if any(not positive_int(value) for value in ids) or len(set(ids)) != len(ids):
            errors.append(f"Invalid or duplicated {key} identities")
    return errors


def classify_job(job: dict) -> tuple[str, str]:
    if job.get("status") != "completed":
        return "incomplete", "Job has not completed"
    conclusion = job.get("conclusion")
    if conclusion == "success":
        return "passed", "Job completed successfully"
    if conclusion in ("failure", "timed_out", "startup_failure"):
        return "failed", f"Job concluded {conclusion}"
    if conclusion == "skipped":
        return "skipped", "Job was skipped; no execution is established"
    if conclusion in ("cancelled", "neutral", "action_required", "stale", None):
        return "incomplete", f"Job concluded {conclusion}"
    return "invalid", f"Unknown job conclusion {conclusion!r}"


def observation(snapshot: dict, gate: Gate, job: dict, peers: list[dict] | None = None) -> dict:
    run = snapshot["run"]
    record = {
        "run_id": run["id"], "run_attempt": run["run_attempt"],
        "source_commit": run["head_sha"], "job_id": job.get("id"),
        "job_url": job.get("html_url") or f"https://github.com/techrote/cybersand/actions/runs/{run['id']}/job/{job.get('id')}",
        "observed_at": snapshot.get("observed_at"), "artifacts": [],
    }
    errors = snapshot_errors(snapshot)
    if job.get("run_id") != run["id"] or job.get("run_attempt") != run["run_attempt"] or job.get("head_sha") != run["head_sha"]:
        errors.append("Job source/run/attempt differs from the enclosing snapshot")
    if sum(item.get('name') == job.get('name') for item in snapshot['jobs']['jobs']) != 1:
        errors.append('Ambiguous represented job identity')
    if errors:
        return dict(record, status="invalid", reason="; ".join(errors))
    # #845: GitHub may re-expose a retained execution under a new job ID and
    # attempt number. Its original clocks identify the producer; no result or
    # artifact is relabelled as having run again.
    key = execution_key(job)
    eligible = [item for item in peers or [] if item.get('run_id') == run['id']
                and item.get('head_sha') == run['head_sha'] and item.get('name') == job.get('name')
                and positive_int(item.get('run_attempt')) and item['run_attempt'] <= run['run_attempt']]
    original = job
    if key[0] == 'execution':
        matching = [item for item in eligible if execution_key(item) == key]
        original = min(matching, key=lambda item: item['run_attempt'], default=job)
        later = [item for item in eligible if item['run_attempt'] > original['run_attempt']
                 and execution_key(item) != key]
        if later:
            return dict(record, status='invalid', reason='Older execution restored over a newer distinct execution')
    record.update(represented_run_attempt=run['run_attempt'], represented_job_id=job['id'],
                  run_attempt=original['run_attempt'], job_id=original['id'])
    record['job_url'] = original.get('html_url') or f"https://github.com/techrote/cybersand/actions/runs/{run['id']}/job/{original['id']}"
    job = original
    status, reason = classify_job(job)
    if status != "passed":
        return dict(record, status=status, reason=reason)
    steps = job.get("steps") or []
    for required in gate.steps:
        found = [step for step in steps if step.get("name") == required]
        if len(found) != 1:
            return dict(record, status="invalid", reason="Missing or ambiguous executed step: " + required)
        if found[0].get("status") != "completed" or found[0].get("conclusion") != "success":
            return dict(record, status="invalid", reason="A required step did not execute successfully: " + required)
    for prefix in gate.artifacts:
        expected = f"{PREFIX}{prefix}-{run['head_sha']}-{run['id']}-{original['run_attempt']}"
        found = [item for item in snapshot["artifacts"]["artifacts"] if item.get("name") == expected]
        if len(found) != 1:
            return dict(record, status="invalid", reason="Missing or ambiguous exact-attempt artifact: " + expected)
        item = found[0]
        if item.get("expired") is not False or not positive_int(item.get("size_in_bytes")):
            return dict(record, status="invalid", reason="Required evidence artifact is expired or empty: " + expected)
        producer = item.get("workflow_run") or {}
        if producer.get("id") != run["id"] or producer.get("head_sha") != run["head_sha"]:
            return dict(record, status="invalid", reason="Artifact producer differs from execution source/run: " + expected)
        record["artifacts"].append({key: item.get(key) for key in ("id", "name", "digest", "size_in_bytes")})
    return dict(record, status="passed", reason="Exact-source job, required steps and retained producer artifacts agree")


def apply_extended_forest(requirement: dict, source: str, receipt: dict) -> dict:
    """Account for the explicitly authorized complete predecessor observation.

    The caller must replay the retained archives before supplying this receipt.
    Publication performs that raw replay again. The original job and requirement
    remain verbatim below the separately identified composite observation.
    """
    identity = 'matched-botanical-forest-8192x1024'
    if requirement['id'] != identity or receipt.get('source_commit') != source:
        raise ValueError('Extended forest observation must bind this requirement and current source')
    status = receipt.get('status')
    if status not in STATES:
        raise ValueError('Extended forest observation needs an explicit admission state')
    original = deepcopy(requirement)
    observed = original.get('selected_observation')
    current = receipt.get('current', {})
    original_receipt = current.get('original_observation', {})
    artifact = current.get('original_artifact', {})
    if status == 'passed':
        keys = ('source_commit', 'run_id', 'run_attempt', 'job_id', 'status')
        if not observed or any(observed.get(key) != original_receipt.get(key) for key in keys):
            raise ValueError('Composite original producer differs from current execution metadata')
        if observed['status'] not in ('passed', 'failed'):
            raise ValueError('A missing, invalid or skipped original execution cannot be completed by a supplement')
        expected_name = (f'{PREFIX}{identity}-{source}-'
                         f'{observed["run_id"]}-{observed["run_attempt"]}')
        producer = artifact.get('workflow_run', {})
        if (artifact.get('name') != expected_name or not positive_int(artifact.get('id')) or
                not positive_int(artifact.get('size_in_bytes')) or artifact.get('expired') is not False or
                producer.get('id') != observed['run_id'] or producer.get('head_sha') != source or
                not re.fullmatch(r'sha256:[0-9a-f]{64}', str(artifact.get('digest', '')))):
            raise ValueError('Composite lacks the authenticated original timing archive')
    reason = ('User-authorized extended predecessor comparison passed; original job outcome and censoring are retained'
              if status == 'passed' else
              'Extended predecessor comparison remains ' + status + '; original and supplementary outcomes are retained')
    result = deepcopy(requirement)
    result.update(status=status, reason=reason, source_commit=source,
                  original_execution_requirement=original,
                  extended_predecessor_observation=deepcopy(receipt))
    if observed is not None:
        selected = deepcopy(observed)
        selected.update(status=status, reason=reason,
                        observation_kind='authorized-extended-predecessor-composite',
                        original_job_observation=deepcopy(observed),
                        composite_receipt_sha256=hashlib.sha256(json.dumps(
                            receipt, sort_keys=True, separators=(',', ':')).encode()).hexdigest())
        if status == 'passed':
            selected['artifacts'] = [{key: artifact[key] for key in ('id', 'name', 'digest', 'size_in_bytes')}]
        result['selected_observation'] = selected
    else:
        result['evidence'] = ['Retained extended predecessor observation receipt']
    return result


def build_register(source: str, snapshots: list[dict], findings: list[dict] | None = None,
                   extended_forest: dict | None = None) -> dict:
    if not SHA.fullmatch(source):
        raise ValueError("A full final candidate source SHA is required")
    requirements = []
    peers = [job for snapshot in snapshots if not snapshot_errors(snapshot)
             for job in snapshot['jobs']['jobs']
             if job.get('run_id') == snapshot['run']['id']
             and job.get('run_attempt') == snapshot['run']['run_attempt']
             and job.get('head_sha') == snapshot['run']['head_sha']]
    for gate in GATES:
        observations = []
        for snapshot in snapshots:
            for job in snapshot.get("jobs", {}).get("jobs", []):
                if job.get("name") == gate.job:
                    observations.append(observation(snapshot, gate, job, peers))
                elif gate.key.startswith("matched-") and job.get("name") == "Matched ABBA ${{ matrix.case }}":
                    observations.append(observation(snapshot, gate, job, peers))
        current = [item for item in observations if item["source_commit"] == source]
        latest = max(current, key=lambda item: (item["run_id"], item.get('represented_run_attempt', item['run_attempt']), item["observed_at"] or ""), default=None)
        requirements.append({"id": gate.key, "required_for_hosted_admission": True,
                             "status": latest["status"] if latest else "incomplete",
                             "reason": latest["reason"] if latest else "No execution for the selected final source",
                             "selected_observation": latest, "observations": observations})
    if extended_forest is not None:
        requirements = [apply_extended_forest(row, source, extended_forest)
                        if row['id'] == 'matched-botanical-forest-8192x1024' else row
                        for row in requirements]
    for finding in findings or []:
        if finding.get("status") not in STATES or not isinstance(finding.get("id"), str):
            raise ValueError("Finding requires an ID and an explicit admission state")
        if finding.get("source_commit") != source:
            raise ValueError("Current findings must bind the selected final source")
        if not finding.get("evidence") or not finding.get("reason"):
            raise ValueError("Findings require evidence locations and a reason")
        if type(finding.get("required_for_hosted_admission")) is not bool:
            raise ValueError("Finding must explicitly declare its gate scope")
        requirements.append(dict(finding))
    ids = [item["id"] for item in requirements]
    if len(set(ids)) != len(ids):
        raise ValueError("Duplicate requirement identity")
    blocking = [item["id"] for item in requirements if item["required_for_hosted_admission"] and item["status"] != "passed"]
    return {
        "schema": SCHEMA, "mission": "MATERIAL-RENAISSANCE-CONVERGENCE-002",
        "source_commit": source, "disposition": "Draft/HOLD",
        "hosted_execution_gates_passed": not blocking,
        "blocking_requirements": blocking, "requirements": requirements,
        "physical_owner_acceptance": "incomplete", "automatic_promotion_authorized": False,
        "scope": "Hosted execution register only. Artifact bytes, performance data, final runtime publication and physical owner assessment require separate authenticated receipts. Prior-source observations are retained without result transfer.",
        "snapshot_sha256": [hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":")).encode()).hexdigest() for value in snapshots],
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True)
    parser.add_argument("--snapshot", type=Path, action="append", default=[])
    parser.add_argument("--findings", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--enforce", action="store_true")
    args = parser.parse_args()
    snapshots = [json.loads(path.read_text(encoding="utf-8")) for path in args.snapshot]
    findings = json.loads(args.findings.read_text(encoding="utf-8")) if args.findings else []
    result = build_register(args.source, snapshots, findings)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"source": args.source, "blocking_requirements": result["blocking_requirements"], "disposition": "Draft/HOLD"}))
    if args.enforce and not result["hosted_execution_gates_passed"]:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
