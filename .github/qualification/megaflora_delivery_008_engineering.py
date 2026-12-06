#!/usr/bin/env python3
"""Bind separately scoped delivery archives to immutable 008 producers.

No source, engine, benchmark, graphical predicate or original packager is changed.
The wait uses GitHub-hosted CI; it never compiles or replaces a runtime.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import time
import urllib.request


def need(value, message):
    if not value:
        raise ValueError(message)


def write(path, value):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, sort_keys=True, indent=2)+"\n", encoding="utf-8")


def select(request, run, jobs, artifacts):
    """Return exact completed producer identities, wait, or refuse a failed gate."""
    compact = request["schema"] == "cybersand.megaflora008.compact-request.v1"
    need(compact or request["schema"] == "cybersand.megaflora008.engineering-request.v1", "Unknown delivery request scope")
    if compact:
        need(set(request["required_jobs"]) == {"windows-build", "science-windows"}
             and set(request["artifacts"]) == {"build", "science"}
             and all(not value.get("optional", False) for value in request["artifacts"].values()),
             "Compact producer request must retain complete runtime and science gates")
    need(run["head_sha"] == request["source_commit"], "Qualification run has another source")
    need(run["head_branch"] == request["branch"], "Qualification run has another branch")
    need(run["path"] == request["workflow"], "Qualification run has another workflow")
    expected = request["required_jobs"]
    selected = {}
    for key, name in expected.items():
        matches = [job for job in jobs if job["name"] == name]
        need(len(matches) <= 1, "Ambiguous producer job: "+name)
        if not matches or matches[0]["status"] != "completed":
            continue
        job = matches[0]
        need(job["conclusion"] == "success", "Required engineering producer failed: "+name+" ("+str(job["id"])+")")
        selected[key] = {field:job[field] for field in ("id", "name", "status", "conclusion", "html_url")}
    performance = [] if compact else [job for job in jobs if job["name"] == request["performance_job"]]
    need(len(performance) <= 1, "Ambiguous ordinary performance producer")
    if len(selected) != len(expected) or (not compact and (not performance or performance[0]["status"] != "completed")):
        return None
    if not compact:
        need(performance[0]["conclusion"] in ("success", "failure", "cancelled", "skipped"), "Unsupported performance disposition")
    chosen = {}
    for key, registered in request["artifacts"].items():
        matches = [row for row in artifacts if row["name"] == registered["name"]]
        need(len(matches) <= 1, "Ambiguous immutable input artifact: "+registered["name"])
        if not matches:
            if registered.get("optional", False):
                chosen[key] = None
                continue
            return None
        row = matches[0]
        need(not row["expired"] and re.fullmatch(r"sha256:[0-9a-f]{64}", row["digest"]) is not None,
             "Expired or unauthenticated input artifact: "+row["name"])
        if row.get("workflow_run"):
            need(row["workflow_run"]["id"] == request["run_id"] and
                 row["workflow_run"]["head_sha"] == request["source_commit"], "Artifact run/source differs")
        chosen[key] = {field:row[field] for field in ("id", "name", "size_in_bytes", "digest")}
    return {"schema":"cybersand.megaflora008."+("compact" if compact else "engineering")+"-inputs.v1", "status":"qualified-producer-inputs",
            "scope":("Compact owner archive only; original CI engineering consumers remain independent" if compact
                     else "Original CI engineering archive only; compact owner consumer remains independent"),
            "source_commit":request["source_commit"], "source_run_id":request["run_id"],
            "source_run_attempt":request["attempt"], "required_jobs":selected,
            "performance_job":None if compact else {field:performance[0][field] for field in ("id", "name", "status", "conclusion", "html_url")},
            "artifacts":chosen, "physical_owner_acceptance":False, "runtime_publication_eligible":False}


def api(path):
    token = os.environ.get("GH_TOKEN")
    need(bool(token), "Read-only GitHub Actions token is required")
    request = urllib.request.Request("https://api.github.com"+path, headers={
        "Authorization":"Bearer "+token, "Accept":"application/vnd.github+json",
        "X-GitHub-Api-Version":"2022-11-28", "User-Agent":"cybersand-megaflora008-engineering-custody"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.load(response)


def pages(path, key):
    result = []
    page = 1
    while True:
        body = api(path+("&" if "?" in path else "?")+f"per_page=100&page={page}")
        result.extend(body[key])
        if len(result) >= body["total_count"]:
            return result
        page += 1


def register(args):
    request_path = Path(args.request)
    request = json.loads(request_path.read_text())
    need(re.fullmatch(r"[0-9a-f]{40}", request["source_commit"]) is not None, "Frozen source SHA required")
    need(request["repository"] == "techrote/cybersand", "Unexpected repository")
    output = Path(args.evidence)
    output.mkdir(parents=True, exist_ok=False)
    start = time.monotonic()
    prefix = f"/repos/{request['repository']}/actions/runs/{request['run_id']}"
    try:
        while True:
            run = api(prefix+f"/attempts/{request['attempt']}")
            jobs = pages(prefix+f"/attempts/{request['attempt']}/jobs", "jobs")
            artifacts = pages(prefix+"/artifacts", "artifacts")
            write(output/"observed-run.json", run)
            write(output/"observed-jobs.json", jobs)
            write(output/"observed-artifacts.json", artifacts)
            result = select(request, run, jobs, artifacts)
            if result is not None:
                result["request_sha256"] = hashlib.sha256(request_path.read_bytes()).hexdigest()
                result["apparatus_sha256"] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
                write(output/"qualified-inputs.json", result)
                with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as stream:
                    stream.write("source="+request["source_commit"]+"\n")
                    stream.write("qualification_run="+str(request["run_id"])+"\n")
                    for key, artifact in result["artifacts"].items():
                        stream.write("artifact_"+key+"="+(str(artifact["id"]) if artifact else "")+"\n")
                    if result["performance_job"] is not None:
                        stream.write("performance_conclusion="+result["performance_job"]["conclusion"]+"\n")
                print("Authenticated complete registered delivery producer inputs for", request["source_commit"], flush=True)
                return
            need(run.get("conclusion") not in ("cancelled", "failure", "timed_out", "action_required"),
                 "Qualification campaign completed without required engineering inputs")
            need(time.monotonic()-start < args.timeout_seconds, "Source-bound engineering inputs did not complete within the registered wait")
            print("Waiting for complete original producer inputs; source", request["source_commit"], flush=True)
            time.sleep(30)
    except BaseException as error:
        write(output/"registration-failure.json", {"status":"failed", "reason":str(error), "source_commit":request["source_commit"],
              "source_run_id":request["run_id"], "physical_owner_acceptance":False})
        raise


def performance_status(args):
    root = Path(args.checkout).resolve()
    inputs = json.loads(Path(args.inputs).read_text())
    path = root/"tools/material_renaissance_002/performance_status.py"
    spec = importlib.util.spec_from_file_location("frozen_008_registered_performance_status", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    directory = Path(args.performance).resolve()
    source = inputs["source_commit"]
    registered = module._registered_status(source, directory, inputs["performance_job"]["conclusion"],
                                           str(inputs["source_run_id"]))
    value = module._compose(source, module.evidence_files(directory), registered, str(directory))
    module.verify(value, source, directory)
    need(not Path(args.output).exists(), "Performance status is immutable")
    write(args.output, value)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="mode", required=True)
    register_parser = commands.add_parser("register")
    for key in ("request", "evidence"):
        register_parser.add_argument("--"+key, required=True)
    register_parser.add_argument("--timeout-seconds", type=int, default=10800)
    performance = commands.add_parser("performance-status")
    for key in ("checkout", "inputs", "performance", "output"):
        performance.add_argument("--"+key, required=True)
    args = parser.parse_args()
    register(args) if args.mode == "register" else performance_status(args)


if __name__ == "__main__":
    main()
