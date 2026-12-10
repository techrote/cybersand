#!/usr/bin/env python3
"""Select an explicitly pinned successful producer; never dispatch or rebuild."""
import argparse
import json
import os
from pathlib import Path
import re
import time

from select_producer_artifacts import fetch


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--run-id", type=int, required=True)
    p.add_argument("--source", required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    if args.run_id <= 0 or not re.fullmatch(r"[a-f0-9]{40}", args.source):
        raise ValueError("Exact positive run and full source identity required")
    report = {"schema": "cybersand.006b.step-producer-selection.v1", "status": "waiting",
              "repository": "techrote/cybersand", "run_id": args.run_id, "run_attempt": 1,
              "application_source": args.source, "errors": []}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    def save(): args.output.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    save(); deadline = time.monotonic() + 1140
    try:
        names = {"native_id": f"native-candidate-windows-{args.run_id}-1",
                 "rapier_id": f"windows-lfs-runtime-{args.run_id}-1"}
        while True:
            run = fetch(f"/actions/runs/{args.run_id}")
            if run["head_sha"] != args.source or run["run_attempt"] != 1 \
                    or run["head_branch"] != "renaissance/admission-003-native-cadence-006b":
                raise ValueError("Exact producer source/attempt/branch changed")
            jobs = fetch(f"/actions/runs/{args.run_id}/jobs?per_page=100")["jobs"]
            matches = [j for j in jobs if j["name"] == "Pinned exact-source Windows candidate"]
            if len(matches) != 1:
                raise ValueError("Ambiguous exact-source Windows producer job")
            job = matches[0]
            report["producer_job"] = {k: job[k] for k in ("id", "name", "status", "conclusion")}
            if job["status"] == "completed" and job["conclusion"] != "success":
                raise ValueError("Pinned producer failed")
            artifacts = fetch(f"/actions/runs/{args.run_id}/artifacts?per_page=100")["artifacts"]
            selected = {}
            for key, name in names.items():
                matches = [a for a in artifacts if a["name"] == name]
                if len(matches) > 1:
                    raise ValueError("Ambiguous immutable producer artifact: " + name)
                if matches:
                    artifact = matches[0]
                    if artifact["expired"] or not re.fullmatch(r"sha256:[a-f0-9]{64}", artifact.get("digest", "")):
                        raise ValueError("Expired or unauthenticated producer artifact")
                    selected[key] = {k: artifact[k] for k in ("id", "name", "size_in_bytes", "digest", "expired")}
            report["artifacts"] = selected; save()
            if job["status"] == "completed" and len(selected) == 2:
                report["status"] = "selected"; save()
                with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as output:
                    for key, artifact in selected.items(): output.write(f"{key}={artifact['id']}\n")
                print(json.dumps({key: artifact["id"] for key, artifact in selected.items()}))
                return 0
            if time.monotonic() >= deadline:
                raise ValueError("Existing producer did not finish within dependency bound")
            time.sleep(5)
    except Exception as error:
        report["status"] = "failed"; report["errors"].append(repr(error)); save()
        raise


if __name__ == "__main__":
    raise SystemExit(main())
