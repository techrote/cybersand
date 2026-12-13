#!/usr/bin/env python3
"""Reopen immutable Linux controls and completed observations; diagnose code generation."""
from __future__ import annotations
import argparse
from datetime import datetime
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
import urllib.error
import urllib.parse
import urllib.request
import zipfile
import summarize_performance as reduction
ROOT = Path(__file__).resolve().parents[2]
SOURCE = "20f7486413eae49c62dc81b59a6f006b1daac6d9"
PUBLICATION = "a21e66ddc63c26546677da8a2476bd41674adccd"
BRANCH = "qualification/mainline-convergence-002-linux-analysis-001"
REQUEST = ".github/mainline-linux-analysis-request.json"
ORIGINS = {
    "controls": {"run": 47003623589, "job": 143903862674, "job_name": "linux-controls",
        "artifact": 15671831677, "size": 11756454,
        "sha256": "1ada675d8f3900f47ce4bd04412399f81016a5670a071b4f5476cc1c3a687854",
        "name": "mainline-linux-controls-" + SOURCE + "-47003623589-1"},
    "performance": {"run": 47003623589, "job": 143906639407, "job_name": "linux-performance",
        "artifact": 15673732762, "size": 46160,
        "sha256": "d248f8c52197006c396b45469b448f9fa9bff1e4025d1dc508a904c4370d5b3f",
        "name": "mainline-performance-linux-47003623589-1"}}
ALLOWED = {REQUEST, ".github/workflows/mainline-linux-control-audit.yml",
    "tools/mainline_convergence/audit_linux_controls.py",
    "tools/mainline_convergence/test_linux_control_audit.py",
    "tools/mainline_convergence/summarize_performance.py",
    "tools/mainline_convergence/test_summarize_performance.py"}

def require(value, message):
    if not value:
        raise ValueError(message)

def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args], text=True, timeout=60).strip()

def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()

def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")

def check_request(checkpoint):
    require(os.environ.get("GITHUB_REF") == "refs/heads/" + BRANCH, "Wrong auxiliary branch")
    require(git("rev-parse", "HEAD") == checkpoint, "Wrong auxiliary checkout")
    parents = git("show", "-s", "--format=%P", checkpoint).split()
    require(len(parents) == 1, "Request must have one code parent")
    expected = {"schema": "mainline-linux-control-audit-v1", "sequence": 1,
        "expected_parent": parents[0], "native_source": SOURCE, "publication": PUBLICATION,
        "purpose": "reduce-complete-linux-campaign-and-investigate-observed-regressions"}
    require(json.loads((ROOT / REQUEST).read_text()) == expected, "Request identity differs")
    require(git("diff", "--name-only", parents[0], checkpoint).splitlines() == [REQUEST],
            "Request is not an isolated final commit")
    require(git("merge-base", PUBLICATION, checkpoint) == PUBLICATION, "Publication ancestry differs")
    require(set(git("diff", "--name-only", PUBLICATION, checkpoint).splitlines()) <= ALLOWED,
            "Audit altered application, runtime, native or measurement inputs")
    require(not git("diff", "--name-only") and not git("diff", "--cached", "--name-only"),
            "Tracked audit checkout is modified")

def api(path):
    token = os.environ.get("GH_TOKEN")
    require(bool(token), "Read-only Actions token missing")
    req = urllib.request.Request("https://api.github.com/repos/techrote/cybersand/" + path,
        headers={"Authorization": "Bearer " + token, "Accept": "application/vnd.github+json",
                 "X-GitHub-Api-Version": "2022-11-28"})
    with urllib.request.urlopen(req, timeout=60) as response:
        return json.load(response)

def validate_origin(spec, run, job, artifact):
    require(run.get("id") == spec["run"] and run.get("head_sha") == SOURCE, "Foreign source run")
    require(job.get("id") == spec["job"] and job.get("run_id") == spec["run"]
            and job.get("run_attempt") == 1 and job.get("head_sha") == SOURCE
            and job.get("name") == spec["job_name"] and job.get("status") == "completed"
            and job.get("conclusion") == "success", "Producer did not complete successfully")
    require(artifact.get("id") == spec["artifact"] and artifact.get("name") == spec["name"]
            and artifact.get("expired") is False and artifact.get("size_in_bytes") == spec["size"]
            and artifact.get("digest") == "sha256:" + spec["sha256"]
            and artifact.get("workflow_run", {}).get("id") == spec["run"]
            and artifact.get("workflow_run", {}).get("head_sha") == SOURCE, "Artifact identity differs")
    stamp = lambda value: datetime.fromisoformat(value.replace("Z", "+00:00"))
    require(stamp(job["started_at"]) <= stamp(artifact["created_at"]) <= stamp(job["completed_at"]),
            "Artifact is outside the pinned producer's execution window")

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None

def download(spec, target):
    req = urllib.request.Request(
        "https://api.github.com/repos/techrote/cybersand/actions/artifacts/" + str(spec["artifact"]) + "/zip",
        headers={"Authorization": "Bearer " + os.environ["GH_TOKEN"], "Accept": "application/vnd.github+json"})
    try:
        urllib.request.build_opener(NoRedirect).open(req, timeout=60)
    except urllib.error.HTTPError as error:
        require(error.code in (302, 303, 307), "Artifact redirect unavailable")
        location = error.headers["Location"]
    else:
        raise ValueError("Expected a signed artifact redirect")
    parsed = urllib.parse.urlparse(location)
    require(parsed.scheme == "https" and parsed.hostname and not parsed.username and not parsed.password,
            "Artifact redirect is not HTTPS")
    # The signed URL is retrieved without the API credential and never printed.
    with urllib.request.urlopen(location, timeout=120) as response, target.open("xb") as output:
        received = 0
        while block := response.read(1024 * 1024):
            received += len(block)
            require(received <= spec["size"], "Artifact exceeds declared size")
            output.write(block)
    require(target.stat().st_size == spec["size"] and digest(target) == spec["sha256"],
            "Downloaded archive differs from pinned bytes")

def extract(archive, output):
    require(not output.exists(), "Extraction must use a new directory")
    with zipfile.ZipFile(archive) as zipped:
        names = set()
        for member in zipped.infolist():
            name = member.filename
            path = PurePosixPath(name)
            require(bool(path.parts) and not path.is_absolute() and ".." not in path.parts
                    and "\\" not in name and ":" not in name
                    and name.casefold() not in names, "Unsafe or duplicate artifact path")
            require(not stat.S_ISLNK(member.external_attr >> 16), "Artifact contains a symlink")
            names.add(name.casefold())
        require(zipped.testzip() is None, "Archive CRC differs")
        zipped.extractall(output)

def symbols(executable):
    result = subprocess.check_output(["nm", "-S", "--defined-only", str(executable)], text=True, timeout=60)
    selected = {}
    for line in result.splitlines():
        match = re.fullmatch(r"([0-9a-f]+)\s+([0-9a-f]+)\s+([tTwW])\s+(.+)", line)
        if match and "cybersand5World" in match[4]:
            require(match[4] not in selected, "Duplicate mangled symbol")
            selected[match[4]] = {"address": int(match[1], 16), "bytes": int(match[2], 16)}
    require(bool(selected), "No World function symbols")
    readable = subprocess.check_output(["c++filt"], input="\n".join(selected)+"\n", text=True, timeout=60).splitlines()
    require(len(readable) == len(selected), "Incomplete symbol decoding")
    for name, display in zip(selected, readable):
        selected[name]["function"] = display
    return result, selected

def assembly(executable):
    raw = subprocess.check_output(["objdump", "-d", "--no-show-raw-insn", str(executable)],
                                  text=True, timeout=120)
    functions = {}
    current = None
    for line in raw.splitlines():
        label = re.fullmatch(r"([0-9a-f]+) <(.+)>:", line)
        if label:
            current = int(label[1], 16)
            require(current not in functions, "Duplicate assembly function address")
            functions[current] = []
            continue
        if current is None:
            continue
        instruction = re.match(r"\s*[0-9a-f]+:\s*(.*)", line)
        if not instruction:
            continue
        value = " ".join(instruction[1].split())
        # Diagnostic instruction text only, not proof of machine-code equality.
        value = re.sub(r"\b[0-9a-f]+ (<[^>]+>)", r"\1", value)
        if "#" in value and "<" in value:
            value = re.sub(r"-?0x[0-9a-f]+\(%rip\)", "SYMBOL(%rip)", value)
        functions[current].append(value)
    return raw, {address: {"sha256": hashlib.sha256(("\n".join(lines)+"\n").encode()).hexdigest(),
                          "instructions": len(lines), "text": lines}
                 for address, lines in functions.items()}

def code_generation(controls, output):
    result = {}
    for role in ("accepted_main", "native_donor", "admission_donor", "cumulative"):
        executable = controls / role / "engine_bench"
        before = digest(executable)
        names, sizes = symbols(executable)
        disassembly, instructions = assembly(executable)
        (output / (role + ".nm.txt")).write_text(names)
        (output / (role + ".assembly.txt")).write_text(disassembly)
        selected = {name: instructions.get(value["address"]) for name, value in sizes.items()}
        require(all(value is not None for value in selected.values()), "World symbol lacks disassembly")
        write(output / (role + ".world-instructions.json"), selected)
        require(before == digest(executable), "Control changed during inspection")
        result[role] = {"executable_sha256": before, "symbols": sizes, "instructions": selected}
    comparisons = {}
    for role in ("accepted_main", "native_donor", "admission_donor"):
        left, right = result[role], result["cumulative"]
        shared = set(left["symbols"]) & set(right["symbols"])
        changed = []
        for name in sorted(shared):
            a, b = left["symbols"][name], right["symbols"][name]
            ia, ib = left["instructions"][name], right["instructions"][name]
            if a["bytes"] != b["bytes"] or ia["sha256"] != ib["sha256"]:
                changed.append({"symbol": name, "function": a["function"], "baseline_bytes": a["bytes"],
                    "cumulative_bytes": b["bytes"], "delta_bytes": b["bytes"]-a["bytes"],
                    "normalized_instructions_equal": ia["sha256"] == ib["sha256"]})
        comparisons[role] = {"shared_functions": len(shared), "changed_functions": changed,
            "baseline_only": sorted(set(left["symbols"])-set(right["symbols"])),
            "cumulative_only": sorted(set(right["symbols"])-set(left["symbols"]))}
    return {"schema": "mainline-native-code-generation-audit-v1", "source_sha": SOURCE,
        "executables": {role: value["executable_sha256"] for role, value in result.items()},
        "comparisons": comparisons,
        "scope": "Actual preserved executable instruction-text and function-size diagnostics; no causal, semantic or machine-code-equivalence claim"}

def compact(summary):
    metrics = ("tick_p50_ms", "tick_p95_ms", "tick_p99_ms", "process_cpu_seconds", "peak_mb", "destroy_ms")
    native = {}
    for role, groups in summary["native_comparisons"].items():
        native[role] = [{**{k:v for k,v in group.items() if k != "metrics"},
            "metrics": {field: {"before": group["metrics"][field]["baseline"]["median"],
                                "after": group["metrics"][field]["candidate"]["median"],
                                "change_percent": group["metrics"][field]["candidate_change_percent_of_medians"]}
                        for field in metrics}} for group in groups]
    return {"source_sha": SOURCE, "platform": "linux", "qualification": summary["qualification"],
            "worker_observations": summary["worker_observations"], "host": summary["host"],
            "native_comparisons": native, "lifecycle": summary["lifecycle"],
            "worker_scaling": summary["worker_scaling"]}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    check_request(args.source_sha)
    require(not args.output.exists(), "Analysis output must be fresh")
    args.output.mkdir(parents=True)
    custody = {"native_source": SOURCE, "analysis_source": args.source_sha, "origins": {}}
    for role, spec in ORIGINS.items():
        run = api("actions/runs/" + str(spec["run"]))
        job = api("actions/jobs/" + str(spec["job"]))
        artifact = api("actions/artifacts/" + str(spec["artifact"]))
        validate_origin(spec, run, job, artifact)
        custody["origins"][role] = {"pinned": spec, "run": run, "job": job, "artifact": artifact}
        archive = args.output / (role + ".zip")
        download(spec, archive)
        extract(archive, args.output / role)
    write(args.output / "origin-custody.json", custody)
    identity_path = args.output / "verified-identity.json"
    subprocess.run(["python3", str(ROOT / "tools/ci/mainline_control_manifest.py"),
        str(args.output / "controls"), "--source-sha", SOURCE, "--platform", "linux",
        "--include-verify", "--output", str(identity_path)], check=True, timeout=300)
    identity = json.loads(identity_path.read_text())
    require(identity == json.loads((args.output/"performance/identity.json").read_text()),
            "Observed controls differ from independently verified actual binaries")
    summary = reduction.summarize(args.output / "performance", SOURCE, "linux")
    write(args.output / "native-performance-summary.json", summary)
    write(args.output / "native-performance-compact.json", compact(summary))
    print("MAINLINE_LINUX_COMPLETED_POPULATIONS " + json.dumps(compact(summary), sort_keys=True), flush=True)
    diagnostics = code_generation(args.output / "controls", args.output)
    write(args.output / "code-generation.json", diagnostics)
    print("MAINLINE_LINUX_CODE_GENERATION " + json.dumps(diagnostics, sort_keys=True), flush=True)
    print("MAINLINE_LINUX_AUDIT_COMPLETE " + json.dumps({
        "native_source": SOURCE, "analysis_source": args.source_sha,
        "summary_sha256": digest(args.output / "native-performance-summary.json"),
        "code_generation_sha256": digest(args.output / "code-generation.json")}, sort_keys=True))

if __name__ == "__main__":
    main()
