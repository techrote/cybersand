#!/usr/bin/env python3
"""Replay original Q5 evidence without starting any Godot or packaged process."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
import zipfile
sys.dont_write_bytecode = True
SOURCE = "d22128df5ee785d6b08e5515467a26228d8b7da1"
TREE = "589eb82b62f8311a7cb20312a06f3c73a5f9b517"
REPO = "techrote/cybersand"
RUN = 47023753750
PACKAGE_NAME = "CyberSand-Workbench-Production-002-Windows"
INNER_SHA = "691135a6208cb20b7122d9c2a5c4d29f6bf739ee7dadc8ea3931a4d69895f90e"
INNER_BYTES = 99362347
MANIFEST_SHA = "c0370a1f4123e8b7eb67f4bf7ced9ecceb9b3a338b71007d1353c27177666ab8"
ENGINES = {
    "Godot_v4.7-stable_win64.exe": "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8",
    "Godot_v4.7-stable_win64_console.exe": "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c",
}
LFS_PATHS = (
    "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
    "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
    "godot/tools/gentek_reciprocal.exe",
)
LANES = (
    ("persistence", "persistence/qualification.json"),
    ("ergonomics", "ergonomics/qualification.json"),
    ("creative-headless", "creative-headless/summary.json"),
    ("creative-displayed", "creative-displayed/summary.json"),
)
FIXED_ARTIFACTS = {
    "source": (15683107060, 37024422, "5e7afcfc5b84c94f395bb839328d03f70c28c777bfcec0a964db5d2c21bd6204", "Windows"),
    "evaluator": (15682949186, 99363484, "d5a0aaa678add4be3a6b6c46a9391fa3db2f5171445ae7110ef61dfd84a1eec9", "windows"),
}
SHA = re.compile(r"[0-9a-f]{64}")
POINTER = re.compile(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n")


def need(condition, message):
    if not condition:
        raise ValueError(message)


def digest(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def write(path, record):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(record, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def read(path):
    return json.loads(path.read_bytes())


def git(root, *arguments, data=None):
    return subprocess.check_output(["git", "-C", str(root), *arguments], input=data, timeout=180)


def execute(arguments, log):
    with log.open("wb") as stream:
        process = subprocess.run(arguments, stdout=stream, stderr=subprocess.STDOUT,
                                 timeout=300, check=False)
    need(process.returncode == 0, "Read-only preparation failed; see " + str(log))
    return {"argv": [str(x) for x in arguments], "exit_code": process.returncode,
            "log": log.name, "log_sha256": digest(log)}


def api(path):
    token = os.environ.get("GH_TOKEN", "")
    need(bool(token), "Read-only Actions token is unavailable")
    request = urllib.request.Request("https://api.github.com/repos/" + REPO + "/" + path,
                                    headers={"Authorization": "Bearer " + token,
                                             "Accept": "application/vnd.github+json",
                                             "X-GitHub-Api-Version": "2022-11-28"})
    with urllib.request.urlopen(request, timeout=120) as response:
        return json.load(response)


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, fp, code, message, headers, new_url):
        return None


def download_artifact(artifact_id, destination):
    request = urllib.request.Request(
        "https://api.github.com/repos/" + REPO + "/actions/artifacts/" + str(artifact_id) + "/zip",
        headers={"Authorization": "Bearer " + os.environ["GH_TOKEN"],
                 "Accept": "application/vnd.github+json"})
    try:
        with urllib.request.build_opener(NoRedirect).open(request, timeout=120) as response:
            with destination.open("xb") as stream:
                shutil.copyfileobj(response, stream)
            return
    except urllib.error.HTTPError as error:
        need(error.code in (301, 302, 303, 307, 308), "Original artifact download did not redirect")
        location = error.headers.get("Location", "")
        parsed = urllib.parse.urlsplit(location)
        need(parsed.scheme == "https" and parsed.hostname and not parsed.username,
             "Original artifact redirect is not an HTTPS storage location")
    # The signed storage request carries no GitHub Authorization header.
    with urllib.request.urlopen(location, timeout=120) as response:
        with destination.open("xb") as stream:
            shutil.copyfileobj(response, stream)


def extract(archive, destination):
    need(not destination.exists(), "Extraction destination is not fresh")
    with zipfile.ZipFile(archive) as zipped:
        entries = zipped.infolist()
        need(0 < len(entries) <= 100000 and sum(item.file_size for item in entries) <= 3 * 1024**3,
             "Archive exceeds this registered audit's bounds")
        seen = set()
        for item in entries:
            name = item.filename.rstrip("/")
            path = PurePosixPath(name)
            need(name and not path.is_absolute() and "\\" not in name and ":" not in name
                 and all(part not in ("", ".", "..") for part in name.split("/"))
                 and name.casefold() not in seen
                 and ((item.external_attr >> 16) & 0o170000) != 0o120000,
                 "Unsafe, duplicate or ambiguous archive member")
            seen.add(name.casefold())
        need(zipped.testzip() is None, "Original archive CRC failed")
        zipped.extractall(destination)
    return len(entries)


def prepare(args):
    work, report = args.work_root.resolve(), args.output.resolve()
    need(not work.exists() and not report.exists(), "Use fresh audit work and report directories")
    report.mkdir(parents=True)
    work.mkdir(parents=True)
    request = read(args.request)
    audit_root = Path(__file__).resolve().parents[2]
    need(git(audit_root, "rev-parse", "HEAD").decode().strip() == args.audit_commit,
         "Audit dispatcher checkout differs")
    request_relative = args.request.resolve().relative_to(audit_root).as_posix()
    need(git(audit_root, "show", "HEAD:" + request_relative) == args.request.read_bytes(),
         "Audit activation differs from its committed registration")
    need(request.get("schema") == "workbench-production-002-original-replay-request-v1"
         and request.get("epoch") == 1 and request.get("source_commit") == SOURCE
         and request.get("source_tree") == TREE and request.get("run_id") == RUN
         and request.get("run_attempt") == 1, "Unregistered original replay")
    artifacts = request.get("artifacts", {})
    need(set(artifacts) == {"source", "evaluator", "installed"}, "Incomplete artifact registration")
    attempt = api("actions/runs/" + str(RUN) + "/attempts/1")
    need(attempt.get("head_sha") == SOURCE and attempt.get("run_attempt") == 1
         and attempt.get("status") == "completed" and attempt.get("conclusion") == "success",
         "Original Q5 attempt is not completely successful")
    jobs = api("actions/runs/" + str(RUN) + "/attempts/1/jobs?per_page=100")
    expected_jobs = {143971535996, 143971536376, 143992634486}
    need(jobs.get("total_count") == 3 and {job["id"] for job in jobs["jobs"]} == expected_jobs
         and all(job.get("status") == "completed" and job.get("conclusion") == "success"
                 for job in jobs["jobs"]), "Original execution jobs differ or remain incomplete")
    write(report / "original-attempt.json", attempt)
    write(report / "original-jobs.json", jobs)
    custody = {"schema": "workbench-q5-original-artifact-acquisition-v1", "source_commit": SOURCE,
               "source_tree": TREE, "producer_run_id": RUN, "producer_attempt": 1,
               "audit_commit": args.audit_commit, "request_sha256": digest(args.request),
               "driver_sha256": digest(Path(__file__)), "engine_processes_started": 0,
               "audit": {"run_id": os.environ.get("GITHUB_RUN_ID"),
                         "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
                         "job": os.environ.get("GITHUB_JOB"), "repository": os.environ.get("GITHUB_REPOSITORY")},
               "artifacts": {}}
    folders = {"source": "source-evidence", "evaluator": "producer", "installed": "installed-evidence"}
    for role in ("source", "evaluator", "installed"):
        pin = artifacts[role]
        need(type(pin.get("id")) is int and pin["id"] > 0 and type(pin.get("bytes")) is int
             and pin["bytes"] > 0 and isinstance(pin.get("sha256"), str)
             and SHA.fullmatch(pin["sha256"]), "Invalid immutable artifact identity")
        label = "extracted"
        if role in FIXED_ARTIFACTS:
            aid, size, sha, label = FIXED_ARTIFACTS[role]
            need((pin["id"], pin["bytes"], pin["sha256"]) == (aid, size, sha),
                 "Previously authenticated source/evaluator identity differs")
        expected_name = "workbench-production-002-" + label + "-" + SOURCE + "-" + str(RUN) + "-1"
        metadata = api("actions/artifacts/" + str(pin["id"]))
        need(metadata.get("id") == pin["id"] and metadata.get("name") == expected_name
             and metadata.get("size_in_bytes") == pin["bytes"]
             and metadata.get("digest") == "sha256:" + pin["sha256"]
             and metadata.get("expired") is False
             and metadata.get("workflow_run", {}).get("id") == RUN
             and metadata.get("workflow_run", {}).get("head_sha") == SOURCE,
             "Actions metadata differs from the registered original artifact")
        archive = work / (role + ".zip")
        download_artifact(pin["id"], archive)
        need(archive.stat().st_size == pin["bytes"] and digest(archive) == pin["sha256"],
             "Downloaded original artifact differs")
        count = extract(archive, work / folders[role])
        write(report / (role + "-artifact-metadata.json"), metadata)
        custody["artifacts"][role] = {**pin, "name": expected_name, "archive_members": count}
        write(report / "artifact-custody.json", custody)
    producer = work / "producer"
    need({path.name for path in producer.iterdir()} ==
         {PACKAGE_NAME + ".zip", PACKAGE_NAME + ".zip.sha256", "workbench-production-002-producer.json"},
         "The actual producer artifact has an unexpected inventory")
    inner = producer / (PACKAGE_NAME + ".zip")
    need(inner.stat().st_size == INNER_BYTES and digest(inner) == INNER_SHA,
         "The actual produced portable archive differs")
    spaced = work / "Fresh evaluator extraction with spaces"
    extract(inner, spaced)
    package = spaced / PACKAGE_NAME
    need(digest(package / "candidate-manifest.json") == MANIFEST_SHA, "Final manifest differs")
    need(not (package / ".git").exists(), "The real evaluator must remain Git-free")
    for name, sha in ENGINES.items():
        need(digest(package / name) == sha, "The actual packaged engine differs")
    source = args.source_checkout.resolve()
    need(git(source, "rev-parse", "HEAD").decode().strip() == SOURCE
         and git(source, "rev-parse", "HEAD^{tree}").decode().strip() == TREE,
         "Selected source checkout differs")
    need(not git(source, "status", "--porcelain=v1", "--untracked-files=no"),
         "Selected source is not pristine before runtime materialization")
    donor = work / "runtime-donor"
    git(source, "worktree", "add", "--detach", "--no-checkout", str(donor), SOURCE)
    git(donor, "sparse-checkout", "set", "--no-cone", "--stdin",
        data=("".join("/" + path + "\n" for path in LFS_PATHS)).encode())
    # Populate the three committed pointer files explicitly in the new sparse worktree.
    git(donor, "checkout", "HEAD", "--", *LFS_PATHS)
    for relative in LFS_PATHS:
        pointer = git(donor, "show", "HEAD:" + relative)
        parsed = POINTER.fullmatch(pointer)
        payload = package / relative
        need(parsed and payload.is_file() and not payload.is_symlink()
             and digest(payload) == parsed[1].decode()
             and payload.stat().st_size == int(parsed[2]), "Packaged donor is not its committed LFS object")
        target = donor / relative
        need(target.read_bytes() == pointer, "Temporary donor pointer differs before explicit copying")
        shutil.copyfile(payload, target)
    command = [sys.executable, str(source / "tools/ci/reuse_verified_lfs.py"),
               "--source", str(donor), "--destination", str(source), "--expected-source", SOURCE,
               "--output", str(report / "source-lfs-reuse.json")]
    for path in LFS_PATHS:
        command += ["--include", path]
    custody["source_materialization"] = execute(command, report / "source-lfs-reuse.log")
    need(not git(source, "status", "--porcelain=v1", "--untracked-files=no"),
         "Selected source is not clean after normal LFS checkout")
    transfer = read(work / "installed-evidence/archive-transfer.json")
    need(transfer.get("schema") == "workbench-production-002-independent-transfer-v1"
         and str(transfer.get("artifact_id")) == "15682949186"
         and transfer.get("actual_archive_sha256") == INNER_SHA
         and transfer.get("actual_archive_bytes") == INNER_BYTES,
         "Original independent execution used another archive")
    consumer = transfer.get("consumer", {})
    need(str(consumer.get("run_id")) == str(RUN) and str(consumer.get("run_attempt")) == "1"
         and consumer.get("job") == "extracted-windows", "Original installed consumer differs")
    need(transfer.get("producer") == read(producer / "workbench-production-002-producer.json"),
         "Original installed transfer changed its producer receipt")
    custody.update(passed=True, inner_archive_sha256=INNER_SHA, inner_archive_bytes=INNER_BYTES,
                   manifest_sha256=MANIFEST_SHA, package_root=str(package),
                   installed_transfer_sha256=digest(work / "installed-evidence/archive-transfer.json"),
                   scope="Acquisition and existing checkout materialization only; no engine execution")
    write(report / "artifact-custody.json", custody)


def replay(args):
    root, evidence, package = args.reader_root.resolve(), args.evidence.resolve(), args.package_root.resolve()
    output = args.output.resolve()
    need(not output.exists(), "Use a fresh original-reader receipt")
    installed = args.installed
    sys.path.insert(0, str(root / "tools/wb_production"))
    import qualification as q
    c = q.custody
    identity = c.identity(root, installed=installed)
    need(identity == {"source_commit": SOURCE, "source_tree": TREE}, "Original reader source differs")
    need(digest(package / "candidate-manifest.json") == MANIFEST_SHA, "Actual package manifest differs")
    q.package_identity.verify(package)
    if installed:
        need(root == package and not (root / ".git").exists(), "Installed original reader must be Git-free")
    else:
        import run_creative_workflow_003 as creative
        observed = creative.source_identity(False, False)
        need(observed.get("clean") is True and observed.get("commit") == SOURCE
             and observed.get("tree") == TREE, "Original source reader requires a clean selected checkout")
    engine = package / "Godot_v4.7-stable_win64.exe"
    console = package / "Godot_v4.7-stable_win64_console.exe"
    for path in (engine, console):
        need(digest(path) == ENGINES[path.name], "Original reader engine bytes differ")
        q.package_identity.engine_identity(package, path)
    runtime = c.runtime(root, "windows", installed=installed)
    overall = read(evidence / "cumulative-qualification.json")
    need(overall.get("schema") == "workbench-production-completion-002-v1"
         and overall.get("source_commit") == SOURCE and overall.get("source_tree") == TREE
         and overall.get("platform") == "windows"
         and overall.get("scope") == ("independent-extracted" if installed else "source")
         and overall.get("passed") is True and overall.get("runtime") == runtime,
         "Original cumulative receipt does not match its executed scope")
    need([row.get("name") for row in overall.get("components", [])] == [name for name, _path in LANES],
         "The original four-lane population changed")
    result = {"schema": "workbench-q5-original-reader-replay-v1", "source_commit": SOURCE,
              "source_tree": TREE, "scope": overall["scope"], "platform": "windows",
              "engine_processes_started": 0, "new_functional_execution": False,
              "physical_owner_acceptance": False, "runtime": runtime, "passed": False,
              "cumulative_sha256": digest(evidence / "cumulative-qualification.json"),
              "reader_sha256": digest(Path(q.__file__)), "components": []}
    for outer, (name, relative) in zip(overall["components"], LANES):
        receipt_path = evidence / relative
        original = read(receipt_path)
        process = outer.get("process", {})
        need(outer.get("receipt") == relative and outer.get("passed") is True
             and outer.get("status") == "passed" and outer.get("original_evidence_replayed") is True
             and outer.get("cases") == len(original["cases"])
             and outer.get("receipt_sha256") == digest(receipt_path)
             and process.get("exit_code") == 0 and process.get("timed_out") is False
             and process.get("cleanup_confirmed") is True
             and process.get("log_sha256") == digest(evidence / (name + ".log")),
             "Original component process or receipt differs: " + name)
        q.completed_receipt(name, original, identity, directory=receipt_path.parent,
                            engine=engine, console=console, platform="windows",
                            installed=installed, runtime=runtime)
        row = {"name": name, "case_count": len(original["cases"]),
               "receipt_sha256": digest(receipt_path), "original_verifier_replay": "passed",
               "outer_process_log_sha256": process["log_sha256"]}
        if name == "persistence":
            row.update(authored_cases=len(original["authored"]["cases"]),
                       helper_checks=original["authored"]["cases"][0]["result"]["checks"],
                       profile_cases=len(original["profiles"]["cases"]))
        elif name == "ergonomics":
            row.update(payload_count=len(original["files_sha256"]),
                       checks=sum(case["summary"].get("checks", 0) for case in original["cases"]),
                       commands_checks=next(case["summary"]["checks"] for case in original["cases"]
                                            if case["name"] == "commands"))
        else:
            import report_creative_workflow_003 as original_report
            decoded, _logs = original_report.read_summary(receipt_path, SOURCE, TREE)
            row.update(checks=decoded["checks"], decoded_case_count=decoded["case_count"])
        result["components"].append(row)
        write(output, result)
    import retirement
    retired_path = args.retirement.resolve()
    retired = read(retired_path / "qualification.json")
    need(retired.get("schema") == retirement.SCHEMA and retired.get("source_commit") == SOURCE
         and retired.get("source_tree") == TREE and retired.get("platform") == "windows"
         and retired.get("scope") == overall["scope"] and retired.get("passed") is True
         and retired.get("runtime") == runtime
         and retired.get("engine", {}).get("sha256") == ENGINES[console.name]
         and retired.get("input_sha256") == {path: digest(root / path) for path in retirement.INPUTS}
         and retired.get("process", {}).get("log_sha256") == digest(retired_path / "process.log"),
         "Original additive witness source, runtime, inputs or log differ")
    decoded = retirement.read_original((retired_path / "process.log").read_text(encoding="utf-8"),
                                       retired["process"])
    need(decoded == retired.get("original"), "Original additive footer differs from its receipt")
    result["retirement"] = {"checks": decoded["checks"], "failures": decoded["failures"],
                            "normal_cleanup": decoded["normal_cleanup"],
                            "qualification_sha256": digest(retired_path / "qualification.json"),
                            "log_sha256": digest(retired_path / "process.log")}
    q.package_identity.verify(package)
    if not installed:
        observed = creative.source_identity(False, False)
        need(observed.get("clean") is True and observed.get("commit") == SOURCE
             and observed.get("tree") == TREE, "Selected source changed during pure replay")
    result["passed"] = True
    write(output, result)
    print("WB_Q5_ORIGINAL_REPLAY " + json.dumps(
        {"scope": result["scope"], "source_commit": SOURCE, "source_tree": TREE,
         "passed": True, "engine_processes_started": 0,
         "projection_scope": "Compact summary of the unchanged full original-reader replay receipt",
         "replay_receipt_sha256": digest(output), "replay_receipt_bytes": output.stat().st_size,
         "components": result["components"],
         "retirement": result["retirement"]}, sort_keys=True))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    prep = commands.add_parser("prepare")
    for name in ("request", "source-checkout", "work-root", "output"):
        prep.add_argument("--" + name, type=Path, required=True)
    prep.add_argument("--audit-commit", required=True)
    reader = commands.add_parser("replay")
    for name in ("reader-root", "evidence", "package-root", "retirement", "output"):
        reader.add_argument("--" + name, type=Path, required=True)
    reader.add_argument("--installed", action="store_true")
    args = parser.parse_args()
    if args.action == "prepare":
        prepare(args)
    else:
        replay(args)


if __name__ == "__main__":
    main()
