#!/usr/bin/env python3
"""Collect original timing inputs across the complete same-run inventory.

Artifact enumeration is not capped at the provider's first page. Exact IDs,
provider digests and ZIP safety are delegated to the existing custody reader.
Failed producers remain visible; this helper never decides test acceptance.
"""
import argparse
import os
from pathlib import Path
import re
import subprocess

from download_godot_custody import download_artifacts
from godot_attempt_custody import actual_jobs, inventory, require, write_receipt
from performance_history import GitHub, error_name


def timing_prefix(name, group, job_prefix):
    if not name.startswith(job_prefix):
        return None
    name = name[len(job_prefix):]
    if group == "godot":
        match = re.fullmatch(r"(linux|windows) regression shard ([0-9]+)", name)
        if match:
            platform, shard = match.groups()
            prefix = "linux-godot-shard" if platform == "linux" else "windows-godot-headless"
            return f"{prefix}-{shard}"
    else:
        return {"linux build x86_64": "godot-build-timing-linux",
                "windows x86_64": "godot-build-timing-windows"}.get(name)
    return None


def select(run, jobs, artifacts, *, run_id, attempt, source, group, job_prefix):
    require(group in ("godot", "compiler") and job_prefix in ("", "full-godot / "),
            "Unregistered timing collection scope")
    require(isinstance(run_id, str) and re.fullmatch(r"[1-9][0-9]*", run_id)
            and type(attempt) is int and attempt > 0
            and isinstance(source, str) and re.fullmatch(r"[0-9a-f]{40}", source),
            "Invalid requested timing identity")
    api_head = run.get("head_sha")
    require(str(run.get("id")) == run_id and type(run.get("run_attempt")) is int
            and run["run_attempt"] == attempt
            and isinstance(api_head, str) and re.fullmatch(r"[0-9a-f]{40}", api_head),
            "Timing workflow run identity changed")
    # A pull request API head and the tested merge checkout are separate real
    # identities, as in the unchanged original producer-custody downloader.
    require(run.get("event") == "pull_request" or api_head == source,
            "Non-PR timing checkout differs from its workflow source")
    require(len({a["id"] for a in artifacts}) == len(artifacts), "Duplicate artifact IDs")
    rows, missing, skipped = [], [], []
    for job in actual_jobs(jobs, run_id, attempt):
        prefix = timing_prefix(job.get("name", ""), group, job_prefix)
        if prefix is None:
            continue
        require(job.get("status") == "completed" and job.get("head_sha") == api_head,
                "Timing prerequisite is unfinished or belongs to another source")
        name = f"{prefix}-{run_id}-{job['run_attempt']}"
        found = [a for a in artifacts if a.get("name") == name]
        require(len(found) <= 1, "Ambiguous timing artifact name")
        identity = {"job_id": job["id"], "job_name": job["name"],
                    "producer_attempt": job["run_attempt"], "conclusion": job.get("conclusion"),
                    "name": name}
        if job.get("conclusion") == "skipped":
            require(not found, "Skipped timing prerequisite has a conflicting artifact")
            skipped.append(identity)
            continue
        if not found:
            missing.append(identity)
            continue
        artifact = found[0]
        workflow = artifact.get("workflow_run") or {}
        require(type(artifact.get("id")) is int and artifact["id"] > 0
                and artifact.get("expired") is False
                and type(artifact.get("size_in_bytes")) is int and artifact["size_in_bytes"] > 0
                and str(workflow.get("id")) == run_id and workflow.get("head_sha") == api_head
                and isinstance(artifact.get("digest"), str)
                and re.fullmatch(r"sha256:[0-9a-f]{64}", artifact["digest"]),
                "Unavailable or foreign timing artifact")
        rows.append({**identity, "artifact_id": artifact["id"],
                     "artifact_digest": artifact["digest"], "api_head_sha": api_head})
    require(rows or missing or skipped, "No original timing prerequisites found")
    require(len({r["artifact_id"] for r in rows}) == len(rows), "Aliased timing artifact IDs")
    return {"schema": "godot-timing-artifact-custody-v1", "run_id": run_id,
            "consumer_attempt": attempt, "source_sha": source, "api_head_sha": api_head,
            "group": group, "job_prefix": job_prefix, "artifacts": rows,
            "missing": missing, "skipped": skipped, "advisory_only": True,
            "functional_status_changed": False}


def collect(client, repository, destination, *, run_id, attempt, source, group, job_prefix):
    require(bool(re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository))
            and isinstance(run_id, str) and re.fullmatch(r"[1-9][0-9]*", run_id),
            "Invalid timing repository or run ID")
    run = client.json(f"/repos/{repository}/actions/runs/{run_id}")
    jobs = inventory(client, repository, run_id, "jobs")
    artifacts = inventory(client, repository, run_id, "artifacts")
    receipt = select(run, jobs, artifacts, run_id=run_id, attempt=attempt,
                     source=source, group=group, job_prefix=job_prefix)
    receipt["inventory"] = {"jobs": len(jobs), "artifacts": len(artifacts)}
    if receipt["artifacts"]:
        receipt["downloads"] = download_artifacts(client, repository, receipt["artifacts"],
            destination, run_id=run_id, separate_directories=True)
    else:
        require(not destination.exists(), "Timing destination already exists")
        destination.mkdir(parents=True)
        receipt["downloads"] = []
    receipt["status"] = "incomplete" if receipt["missing"] else "collected"
    write_receipt(destination / "timing-artifact-custody.json", receipt)
    # Preserve available failed/current evidence before exposing missing input.
    # The existing always() advisory reducer can still read the retained rows.
    require(not receipt["missing"], "Original timing artifacts are missing")
    return receipt


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repository", default=os.environ.get("GITHUB_REPOSITORY", ""))
    parser.add_argument("--run-id", required=True)
    parser.add_argument("--attempt", type=int, required=True)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--group", choices=("godot", "compiler"), required=True)
    parser.add_argument("--job-prefix", default="")
    parser.add_argument("--destination", type=Path, required=True)
    args = parser.parse_args()
    try:
        root = Path(__file__).resolve().parents[2]
        actual = subprocess.check_output(["git", "-C", str(root), "rev-parse", "HEAD"],
                                         timeout=30).decode().strip()
        require(actual == args.source_sha, "Timing downloader checkout drift")
        token = os.environ.get("GITHUB_TOKEN")
        require(bool(token), "Timing artifact token unavailable")
        receipt = collect(GitHub(token), args.repository, args.destination,
            run_id=args.run_id, attempt=args.attempt, source=args.source_sha,
            group=args.group, job_prefix=args.job_prefix)
        print(f"TIMING_ARTIFACTS {receipt['status']}: {len(receipt['artifacts'])} exact IDs; "
              f"complete inventory {receipt['inventory']['artifacts']}")
        return 0
    except Exception as error:
        # The original raw inputs and existing successful custody receipt are
        # never overwritten by a wrapper failure; URLs/tokens are not printed.
        print("TIMING_ARTIFACTS failed: " + error_name(error))
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
