#!/usr/bin/env python3
"""Select only completed, exact-source, immutable attempt-one producer artifacts."""
import argparse
import json
import os
from pathlib import Path
import time
import urllib.request

REPOSITORY = "techrote/cybersand"
RUN = 48569329047
SOURCE = "3d15bff1bc6cb6c0016a041f552d9fb77f1de0f9"
NAMES = {"native_id": f"native-candidate-windows-{RUN}-1",
         "rapier_id": f"windows-lfs-runtime-{RUN}-1",
         "linux_id": f"linux-runtime-{RUN}-1"}


def fetch(endpoint):
    request = urllib.request.Request("https://api.github.com/repos/" + REPOSITORY + endpoint,
        headers={"Accept": "application/vnd.github+json", "Authorization": "Bearer " + os.environ["GITHUB_TOKEN"],
                 "X-GitHub-Api-Version": "2022-11-28"})
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--include-linux", action="store_true")
    args = parser.parse_args()
    keys = list(NAMES) if args.include_linux else ["native_id", "rapier_id"]
    deadline = time.monotonic() + 1140
    while True:
        run = fetch(f"/actions/runs/{RUN}")
        if run["head_sha"] != SOURCE or run["run_attempt"] != 1:
            raise RuntimeError("Original exact-source producer/attempt changed")
        jobs = fetch(f"/actions/runs/{RUN}/jobs?per_page=100")["jobs"]
        required = ["Pinned exact-source Windows candidate"]
        if args.include_linux:
            required.append("linux build x86_64")
        selected_jobs = []
        complete = True
        for name in required:
            matches = [job for job in jobs if job["name"] == name]
            if len(matches) != 1:
                raise RuntimeError("Ambiguous original producer job: " + name)
            job = matches[0]
            selected_jobs.append({key: job[key] for key in ("id", "name", "status", "conclusion")})
            if job["status"] == "completed" and job["conclusion"] != "success":
                raise RuntimeError("Original producer failed: " + name)
            complete = complete and job["status"] == "completed"
        artifacts = fetch(f"/actions/runs/{RUN}/artifacts?per_page=100")["artifacts"]
        selection = {}
        for key in keys:
            matches = [artifact for artifact in artifacts if artifact["name"] == NAMES[key]]
            if len(matches) > 1:
                raise RuntimeError("Ambiguous immutable artifact: " + NAMES[key])
            if matches:
                artifact = matches[0]
                if artifact["expired"] or not artifact.get("digest", "").startswith("sha256:"):
                    raise RuntimeError("Missing retained immutable artifact digest")
                selection[key] = {k: artifact[k] for k in ("id", "name", "size_in_bytes", "digest", "expired")}
        if complete and len(selection) == len(keys):
            receipt = {"schema": "cybersand.006b.exact-producer-artifact-selection.v1",
                       "repository": REPOSITORY, "run_id": RUN, "run_attempt": 1,
                       "application_source": SOURCE, "jobs": selected_jobs, "artifacts": selection}
            args.output.parent.mkdir(parents=True, exist_ok=True)
            args.output.write_text(json.dumps(receipt, indent=2, sort_keys=True) + "\n")
            with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as output:
                for key, artifact in selection.items():
                    output.write(f"{key}={artifact['id']}\n")
            print(json.dumps({key: artifact["id"] for key, artifact in selection.items()}))
            return
        if time.monotonic() >= deadline:
            raise RuntimeError("Original producer artifacts did not become available within unchanged dependency bound")
        time.sleep(5)


if __name__ == "__main__":
    main()
