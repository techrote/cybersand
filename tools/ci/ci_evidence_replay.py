#!/usr/bin/env python3
"""Recover fixed original CI artifacts without manufacturing behavioural success."""
from __future__ import annotations
import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import subprocess
import sys
import time
import zipfile

REPOSITORY = "techrote/cybersand"
VERIFIER_SOURCE = "ef21476c230d19fe900cec103e13ecbc981e5f1a"
VERIFIER_TREE = "872a12562e6bbe7749a3e180b9ad407815046397"
MAX_ARCHIVE = 256 * 1024 * 1024
MAX_TOTAL = 2 * 1024 * 1024 * 1024
MAX_EXPANDED = 8 * 1024 * 1024 * 1024
MAX_MEMBERS = 20000
MAX_LOG = 32 * 1024 * 1024
SHA = re.compile(r"[0-9a-f]{40}\Z")
DIGEST = re.compile(r"sha256:[0-9a-f]{64}\Z")
TERMINAL = {"success", "failure", "cancelled", "timed_out"}

def require(condition, code):
    if not condition:
        raise ValueError(code)

def positive(value):
    return type(value) is int and value > 0

def exact_keys(value, names, code):
    require(isinstance(value, dict) and set(value) == set(names), code)

def validate_registry(value):
    exact_keys(value, ("schema", "repository", "verifier_source", "verifier_tree", "scope", "runs", "limitations"), "registry_shape")
    require(value["repository"] == REPOSITORY, "registry_repository")
    require(isinstance(value["scope"], str) and 0 < len(value["scope"]) <= 4096, "registry_scope")
    require(isinstance(value["limitations"], list) and len(value["limitations"]) <= 20 and
            all(isinstance(x, str) and len(x) <= 4096 for x in value["limitations"]), "registry_limitations")
    require(value["schema"] == "ci-original-evidence-replay-v1", "registry_schema")
    require(value["verifier_source"] == VERIFIER_SOURCE and value["verifier_tree"] == VERIFIER_TREE,
            "verifier_identity")
    require(isinstance(value["runs"], list) and 1 <= len(value["runs"]) <= 16, "run_bound")
    runs, artifacts, total = set(), set(), 0
    for row in value["runs"]:
        exact_keys(row, ("run_id", "attempt", "api_head", "tree", "conclusion", "artifacts"), "run_shape")
        require(positive(row["run_id"]) and positive(row["attempt"]), "run_identity")
        key = (row["run_id"], row["attempt"])
        require(key not in runs, "run_identity")
        runs.add(key)
        require(isinstance(row["api_head"], str) and SHA.fullmatch(row["api_head"]) and
                isinstance(row["tree"], str) and SHA.fullmatch(row["tree"]), "run_source")
        require(row["conclusion"] in TERMINAL, "run_conclusion")
        require(isinstance(row["artifacts"], list) and row["artifacts"], "artifact_population")
        for item in row["artifacts"]:
            exact_keys(item, ("id", "name", "size_in_bytes", "digest", "producer_job_id",
                             "producer_job_name", "producer_conclusion"), "artifact_shape")
            require(positive(item["id"]) and item["id"] not in artifacts, "artifact_alias")
            artifacts.add(item["id"])
            require(isinstance(item["name"], str) and re.fullmatch(r"[A-Za-z0-9_.-]{1,240}", item["name"]),
                    "artifact_name")
            require(positive(item["size_in_bytes"]) and item["size_in_bytes"] <= MAX_ARCHIVE, "archive_bound")
            require(isinstance(item["digest"], str) and DIGEST.fullmatch(item["digest"]), "artifact_digest")
            require(positive(item["producer_job_id"]) and isinstance(item["producer_job_name"], str)
                    and 0 < len(item["producer_job_name"]) <= 500, "producer_identity")
            require(item["producer_conclusion"] in TERMINAL, "producer_conclusion")
            total += item["size_in_bytes"]
    require(len(artifacts) <= 128 and total <= MAX_TOTAL, "total_archive_bound")
    return value

def stamp(value):
    require(isinstance(value, str) and value.endswith("Z"), "missing_clock")
    return datetime.datetime.fromisoformat(value[:-1] + "+00:00").timestamp()

def verify_metadata(expected, run, jobs, artifacts):
    require(positive(run.get("id")) and positive(run.get("run_attempt")) and
            run.get("id") == expected["run_id"] and run.get("run_attempt") == expected["attempt"],
            "run_attempt_mismatch")
    require(run.get("status") == "completed" and run.get("conclusion") == expected["conclusion"],
            "run_not_registered_terminal")
    require(run.get("head_sha") == expected["api_head"] and
            (run.get("head_commit") or {}).get("tree_id") == expected["tree"], "run_source_mismatch")
    require(len({x.get("id") for x in jobs}) == len(jobs), "duplicate_job")
    require(len({x.get("id") for x in artifacts}) == len(artifacts), "duplicate_artifact")
    by_job, by_artifact = {x.get("id"): x for x in jobs}, {x.get("id"): x for x in artifacts}
    for selected in expected["artifacts"]:
        job, artifact = by_job.get(selected["producer_job_id"]), by_artifact.get(selected["id"])
        require(isinstance(job, dict) and isinstance(artifact, dict), "missing_original")
        require(positive(job.get("run_id")) and positive(job.get("run_attempt")) and
                job.get("run_id") == expected["run_id"] and job.get("run_attempt") == expected["attempt"]
                and job.get("head_sha") == expected["api_head"] and
                job.get("name") == selected["producer_job_name"], "producer_mismatch")
        require(job.get("status") == "completed" and
                job.get("conclusion") == selected["producer_conclusion"], "producer_not_registered_terminal")
        require(stamp(job.get("completed_at")) >= stamp(job.get("started_at")), "producer_clock")
        require(artifact.get("expired") is False, "artifact_expired")
        require(all(artifact.get(k) == selected[k] for k in ("id", "name", "size_in_bytes", "digest")),
                "artifact_metadata_mismatch")
        origin = artifact.get("workflow_run") or {}
        require(origin.get("id") == expected["run_id"] and origin.get("head_sha") == expected["api_head"],
                "artifact_origin_mismatch")

def verify_upload_log(data, selected):
    text = data.decode("utf-8-sig")
    lines = [re.sub(r"^\d{4}-\d{2}-\d{2}T\S+Z\s+", "", x) for x in text.splitlines()]
    finish = (f"Artifact {selected['name']} has been successfully uploaded! Final size is "
              f"{selected['size_in_bytes']} bytes. Artifact ID is {selected['id']}")
    matches = [n for n, line in enumerate(lines) if line == finish]
    require(len(matches) == 1, "upload_receipt_ambiguous")
    end = matches[0]
    start = max([n + 1 for n in range(end) if "has been successfully uploaded! Final size is" in lines[n]] or [0])
    block = lines[start:end + 1]
    digests = [x.removeprefix("SHA256 digest of uploaded artifact zip is ")
               for x in block if x.startswith("SHA256 digest of uploaded artifact zip is ")]
    require(digests and digests[-1] == selected["digest"].removeprefix("sha256:"), "upload_digest_mismatch")
    finalized = f"Artifact {selected['name']}.zip successfully finalized. Artifact ID {selected['id']}"
    require(block.count(finalized) == 1, "upload_id_mismatch")

def safe_member(info, seen):
    name = info.filename
    require(isinstance(name, str) and name and "\\" not in name and ":" not in name
            and not any(ord(c) < 32 for c in name), "unsafe_member_name")
    clean = name[:-1] if name.endswith("/") else name
    require(clean and not PurePosixPath(clean).is_absolute() and
            all(x not in ("", ".", "..") for x in clean.split("/")), "unsafe_member_path")
    folded = clean.casefold()
    require(folded not in seen, "duplicate_member")
    seen.add(folded)
    mode = stat.S_IFMT(info.external_attr >> 16)
    require(mode in (0, stat.S_IFREG, stat.S_IFDIR), "special_member")
    require(not (info.flag_bits & 1) and info.compress_type in (zipfile.ZIP_STORED, zipfile.ZIP_DEFLATED),
            "unsupported_member")
    require(0 <= info.file_size <= MAX_ARCHIVE * 4, "member_bound")
    if info.is_dir():
        require(info.file_size == 0 and info.CRC == 0, "directory_payload")
    return clean

def inspect_extract(archive, destination, deadline, expanded_left):
    require(not destination.exists(), "extraction_destination_exists")
    rows, seen = [], set()
    with zipfile.ZipFile(archive) as value:
        infos = value.infolist()
        require(0 < len(infos) <= MAX_MEMBERS, "member_count")
        names = [safe_member(info, seen) for info in infos]
        expanded = sum(info.file_size for info in infos)
        require(expanded <= expanded_left, "expanded_bound")
        destination.parent.mkdir(parents=True, exist_ok=True)
        require(shutil.disk_usage(destination.parent).free >= expanded + 256 * 1024 * 1024, "disk_headroom")
        destination.mkdir()
        for info, name in zip(infos, names):
            require(time.monotonic() < deadline, "operation_deadline")
            target = destination / name
            if info.is_dir():
                with value.open(info) as original:
                    require(original.read(1) == b"", "directory_payload")
                require(time.monotonic() < deadline, "operation_deadline")
                target.mkdir(parents=True, exist_ok=True)
                rows.append({"path": info.filename, "directory": True, "size": 0})
                continue
            target.parent.mkdir(parents=True, exist_ok=True)
            digest, size = hashlib.sha256(), 0
            with value.open(info) as original, target.open("xb") as output:
                while chunk := original.read(65536):
                    require(time.monotonic() < deadline, "operation_deadline")
                    size += len(chunk)
                    require(size <= info.file_size, "expanded_size_mismatch")
                    digest.update(chunk)
                    output.write(chunk)
            require(time.monotonic() < deadline, "operation_deadline")
            require(size == info.file_size, "expanded_size_mismatch")
            rows.append({"path": info.filename, "directory": False, "size": size,
                         "compressed_size": info.compress_size, "compression": info.compress_type,
                         "sha256": digest.hexdigest(), "crc32": f"{info.CRC:08x}"})
    return {"members": rows, "expanded_bytes": expanded, "member_count": len(rows)}

def save_bytes(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("xb") as stream:
        stream.write(data)

def save_json(path, value):
    save_bytes(path, (json.dumps(value, sort_keys=True, indent=2) + "\n").encode("utf-8"))

def write_receipt(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(".tmp")
    temporary.write_text(json.dumps(value, sort_keys=True, indent=2) + "\n", encoding="utf-8")
    temporary.replace(path)

def collect_inventory(client, prefix, kind, output, strict_json):
    rows, total = [], None
    for page in range(1, 31):
        body = client.request(f"{prefix}?per_page=100&page={page}", limit=16 * 1024 * 1024)
        save_bytes(output / f"{kind}-page-{page}.json", body)
        value = strict_json(body)
        require(isinstance(value, dict) and type(value.get("total_count")) is int and
                isinstance(value.get(kind), list), "inventory_shape")
        require(total is None or total == value["total_count"], "changing_inventory")
        total = value["total_count"]
        rows.extend(value[kind])
        if len(value[kind]) < 100:
            require(len(rows) == total and len({x.get("id") for x in rows}) == len(rows), "incomplete_inventory")
            save_json(output / f"{kind}.json", {"total_count": total, kind: rows})
            return rows
    raise ValueError("inventory_page_bound")

def collect(args):
    source = args.source_dir.resolve()
    def git(*command):
        return subprocess.run(["git", "-C", str(source), *command], check=True, capture_output=True,
                              text=True, timeout=30).stdout.strip()
    require(git("rev-parse", "HEAD") == VERIFIER_SOURCE and git("rev-parse", "HEAD^{tree}") == VERIFIER_TREE,
            "checkout_identity")
    require(not git("status", "--porcelain", "--untracked-files=no"), "dirty_verifier")
    sys.path.insert(0, str(source / "tools/ci"))
    from performance_history import GitHub, strict_json
    registry_bytes = args.registry.read_bytes()
    require(len(registry_bytes) <= 1024 * 1024, "registry_byte_bound")
    registry = validate_registry(strict_json(registry_bytes))
    token = os.environ.get("GH_TOKEN", "")
    require(bool(token), "missing_read_token")
    require(not args.output.exists() and not args.work.exists(), "output_must_be_new")
    args.output.mkdir(parents=True)
    args.work.mkdir(parents=True)
    require(shutil.disk_usage(args.output).free > sum(a["size_in_bytes"] for r in registry["runs"]
            for a in r["artifacts"]) + 512 * 1024 * 1024, "original_archive_disk_headroom")
    save_bytes(args.output / "registry.json", registry_bytes)
    save_json(args.output / "source.json", {"verifier_source": VERIFIER_SOURCE, "verifier_tree": VERIFIER_TREE,
              "recovery_source": os.environ.get("GITHUB_SHA"), "recovery_run": os.environ.get("GITHUB_RUN_ID"),
              "recovery_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
              "fresh_behavioural_execution": False})
    report = {"schema": "ci-original-evidence-replay-receipt-v1", "status": "incomplete",
              "fresh_behavioural_execution": False, "archives": [], "stage": "registration"}
    receipt_path = args.output / "receipt.json"
    write_receipt(receipt_path, report)
    deadline = time.monotonic() + 1200
    client, logs, expanded = GitHub(token, timeout=900), {}, 0
    try:
        for expected in registry["runs"]:
            run_id = expected["run_id"]
            report["stage"], report["run_id"] = "provider_metadata", run_id
            root = args.output / "runs" / str(run_id) / f"attempt-{expected['attempt']}"
            body = client.request(f"/repos/{REPOSITORY}/actions/runs/{run_id}/attempts/{expected['attempt']}")
            save_bytes(root / "run.json", body)
            run = strict_json(body)
            jobs = collect_inventory(client, f"/repos/{REPOSITORY}/actions/runs/{run_id}/attempts/{expected['attempt']}/jobs",
                                     "jobs", root, strict_json)
            artifacts = collect_inventory(client, f"/repos/{REPOSITORY}/actions/runs/{run_id}/artifacts",
                                          "artifacts", root, strict_json)
            verify_metadata(expected, run, jobs, artifacts)
            for selected in expected["artifacts"]:
                require(time.monotonic() < deadline, "operation_deadline")
                job_id, artifact_id = selected["producer_job_id"], selected["id"]
                report["stage"], report["artifact_id"] = "producer_upload_binding", artifact_id
                if job_id not in logs:
                    data = client.request(f"/repos/{REPOSITORY}/actions/jobs/{job_id}/logs", limit=MAX_LOG)
                    require(token.encode() not in data, "credential_in_provider_log")
                    require(not re.search(rb"(?i)[?&](?:sig|access_token|token)=[A-Za-z0-9_%+/-]{12,}", data),
                            "signed_credential_in_provider_log")
                    logs[job_id] = data
                    save_bytes(args.output / "jobs" / f"{job_id}.log", data)
                verify_upload_log(logs[job_id], selected)
                report["stage"] = "original_archive"
                data = client.request(f"/repos/{REPOSITORY}/actions/artifacts/{artifact_id}/zip", limit=selected["size_in_bytes"])
                require(len(data) == selected["size_in_bytes"] and
                        "sha256:" + hashlib.sha256(data).hexdigest() == selected["digest"], "original_zip_digest")
                original = args.output / "originals" / f"{artifact_id}.zip"
                save_bytes(original, data)
                del data
                report["stage"] = "crc_and_member_readback"
                inventory = inspect_extract(original, args.work / str(artifact_id), deadline, MAX_EXPANDED - expanded)
                expanded += inventory["expanded_bytes"]
                save_json(args.output / "inventories" / f"{artifact_id}.json", inventory)
                report["archives"].append({"artifact_id": artifact_id, "run_id": run_id,
                    "attempt": expected["attempt"], "producer_job_id": job_id, "digest": selected["digest"],
                    "size_in_bytes": selected["size_in_bytes"], "expanded_bytes": inventory["expanded_bytes"],
                    "members": inventory["member_count"], "crc_and_member_hash_readback": True})
                write_receipt(receipt_path, report)
        report["status"], report["stage"] = "collected-originals", "complete"
        report["transport_retries"] = client.read_retries
        report["expanded_bytes"] = expanded
        write_receipt(receipt_path, report)
        print(json.dumps({"status": report["status"], "archives": len(report["archives"]),
                          "expanded_bytes": expanded, "fresh_behavioural_execution": False}, sort_keys=True))
        return 0
    except Exception as error:
        report["status"] = "failed"
        report["failure_type"] = type(error).__name__
        if isinstance(error, ValueError) and re.fullmatch(r"[a-z_]{3,80}", str(error)):
            report["failure_code"] = str(error)
        report["transport_retries"] = client.read_retries
        write_receipt(receipt_path, report)
        print(json.dumps({"status": "failed", "stage": report["stage"], "failure_type": type(error).__name__}))
        return 1

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--registry", required=True, type=Path)
    parser.add_argument("--source-dir", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--work", required=True, type=Path)
    return collect(parser.parse_args())

if __name__ == "__main__":
    raise SystemExit(main())
