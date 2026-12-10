#!/usr/bin/env python3
"""Recover every original atlas product and its complete executed input scope.

The one large repository-wide source tar is streamed in full, independently
hashed and indexed member by member. Every input named by either actual source
inventory, all attributes and the complete 006C observer directory are retained.
Other source-archive bytes remain available in the authenticated original ZIP;
their omission here is not a claim that they were unused or unimportant.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import stat
import tarfile
import tempfile
import time
import zipfile

from recover_atlas_index import (ARTIFACT, ATTEMPT, BRANCH, DIGEST, JOB, NAME,
                                 REPOSITORY, RUN, SIZE, SOURCE, download,
                                 github, require, sha)

TAR = "006c-native-atlas/original/executed-source.tar"
TAR_BYTES = 1584168960
TAR_SHA = "56e3653af920a55046fd6d1194769e1b9c998aa18235ca626402e7ad86413806"
INDEX_SHA = "f3238e7612157cdffc4c934371e95b89c258230252af81694626b9fe9b32bad3"
OBSERVER_SHA = "7099491d04f18ecb51b7bc3bc0dad754b413c208e46d4f2b2570bb53d11a6444"
MISSION = "tools/admission_003/graphical_throughput_006c/"


class HashingReader:
    def __init__(self, source):
        self.source = source
        self.count = 0
        self.digest = hashlib.sha256()

    def read(self, size=-1):
        data = self.source.read(size)
        self.count += len(data)
        self.digest.update(data)
        return data


def safe_name(value):
    name = PurePosixPath(value)
    require(value and not name.is_absolute() and ".." not in name.parts
            and "\\" not in value and name.parts and ":" not in name.parts[0],
            "Unsafe archive member name")
    return name


def transfer(source, destination=None):
    digest, count = hashlib.sha256(), 0
    while block := source.read(1024 * 1024):
        count += len(block)
        digest.update(block)
        if destination is not None:
            destination.write(block)
    return count, digest.hexdigest()


def recover_source(zipped, output, required):
    members, seen, copied, copied_bytes = [], set(), set(), 0
    with zipped.open(TAR) as stream:
        reader = HashingReader(stream)
        with tarfile.open(fileobj=reader, mode="r|") as archive:
            for member in archive:
                name = safe_name(member.name)
                require(member.name not in seen, "Duplicate executed-source member")
                seen.add(member.name)
                selected = (member.name in required or member.name == ".gitattributes"
                            or member.name.endswith("/.gitattributes") or member.name.startswith(MISSION))
                row = {"path": member.name, "bytes": member.size, "mode": member.mode,
                       "type": member.type.decode("ascii"), "linkname": member.linkname,
                       "retained": False}
                if member.isfile():
                    source = archive.extractfile(member)
                    require(source is not None, "Regular source member has no readable bytes")
                    if selected:
                        copied_bytes += member.size
                        require(copied_bytes <= 256 * 1024 * 1024, "Required source scope exceeds reviewed bound")
                        destination = output / "executed-inputs" / name
                        destination.parent.mkdir(parents=True, exist_ok=True)
                        with destination.open("xb") as target:
                            count, digest = transfer(source, target)
                        copied.add(member.name)
                        row.update(retained=True, selection_basis=("actual original/outer source inventory" if member.name in required
                                   else "repository attributes or complete 006C observer/source directory"))
                    else:
                        count, digest = transfer(source)
                        row["retention_scope"] = "Outside both recorded executable-input inventories and supplemental observer/attribute scope; fully hashed here, exact bytes remain in original ZIP. No unused-content claim."
                    require(count == member.size, "Executed source member length differs")
                    row["sha256"] = digest
                else:
                    require(not selected or member.isdir(), "Required source is not a regular member")
                members.append(row)
        # Drain padding/trailer too. ZipExtFile then verifies the original CRC.
        while reader.read(1024 * 1024):
            pass
    require(reader.count == TAR_BYTES and reader.digest.hexdigest() == TAR_SHA,
            "Entire executed-source tar bytes/digest differ")
    require(required <= copied, "Required executed input omitted from source archive")
    index = {"schema": "cybersand.006c.complete-executed-source-index.v1", "original_zip_sha256": DIGEST,
             "original_member": TAR, "bytes": reader.count, "sha256": reader.digest.hexdigest(),
             "members": members, "required_source_paths": sorted(required), "required_sources": len(required),
             "retained_files": len(copied), "retained_bytes": copied_bytes,
             "scope": "Entire source tar streamed through EOF/CRC, every regular member independently hashed; all original and outer source inputs plus attributes and 006C sources retained. Other repository-wide bytes remain in the exact original artifact."}
    (output / "complete-executed-source-index.json").write_text(json.dumps(index, indent=2) + "\n")
    return index


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--request", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    request_bytes = args.request.read_bytes()
    request = json.loads(request_bytes)
    expected = {"schema": "cybersand.006c.atlas-recovery-cohort-request.v1", "sequence": 2,
                "repository": REPOSITORY, "run_id": RUN, "attempt": ATTEMPT, "job_id": JOB,
                "source": SOURCE, "artifact_id": ARTIFACT, "artifact_name": NAME,
                "zip_bytes": SIZE, "zip_sha256": DIGEST,
                "mode": "every-non-tar-member-and-complete-executed-inputs",
                "reviewed_index_sha256": INDEX_SHA, "source_tar_bytes": TAR_BYTES,
                "source_tar_sha256": TAR_SHA, "expected_non_tar_members": 226,
                "expected_non_tar_bytes": 146304452, "expected_required_source_paths": 2888}
    require(request == expected, "Only the reviewed complete-cohort recovery request is supported")
    report = {"schema": "cybersand.006c.atlas-cohort-recovery.v1", "status": "running", "errors": [],
              "request": request, "request_sha256": hashlib.sha256(request_bytes).hexdigest(),
              "recovery_source": os.environ.get("GITHUB_SHA"), "recovery_run": os.environ.get("GITHUB_RUN_ID"),
              "script_sha256": sha(Path(__file__)), "download_helper_sha256": sha(Path(__file__).with_name("recover_atlas_index.py")),
              "graphical_execution": False, "original_workloads_rerun": False,
              "original_acceptance_claim": False}
    began = time.monotonic()
    try:
        token = os.environ["GH_TOKEN"]
        artifact = github(f"/actions/artifacts/{ARTIFACT}", token)
        run = github(f"/actions/runs/{RUN}", token)
        job = github(f"/actions/jobs/{JOB}", token)
        require(artifact["id"] == ARTIFACT and artifact["name"] == NAME and artifact["size_in_bytes"] == SIZE
                and artifact["digest"] == "sha256:" + DIGEST and artifact["expired"] is False
                and artifact["workflow_run"]["id"] == RUN and artifact["workflow_run"]["head_sha"] == SOURCE,
                "Original provider artifact identity differs")
        require(run["id"] == RUN and run["run_attempt"] == ATTEMPT and run["head_sha"] == SOURCE
                and run["head_branch"] == BRANCH and run["status"] == "completed"
                and job["id"] == JOB and job["run_id"] == RUN and job["status"] == "completed"
                and job["conclusion"] == "success", "Original source/run/attempt/job identity differs")
        report["provider"] = {"artifact": artifact, "run_conclusion": run["conclusion"],
                              "job_id": job["id"], "job_conclusion": job["conclusion"]}
        with tempfile.TemporaryDirectory(prefix="006c-atlas-cohort-", dir=os.environ.get("RUNNER_TEMP")) as temporary:
            path = Path(temporary) / "original.zip"
            report["verified_original_zip"] = download(path, token)
            with zipfile.ZipFile(path) as zipped:
                names = [item.filename for item in zipped.infolist()]
                require(len(names) == len(set(names)) == 227 and TAR in names, "Complete original ZIP population differs")
                rows = []
                for item in zipped.infolist():
                    name = safe_name(item.filename)
                    require(not item.is_dir() and not stat.S_ISLNK(item.external_attr >> 16)
                            and not item.flag_bits & 1, "Original cohort members must be regular/unencrypted")
                    row = {"path": item.filename, "bytes": item.file_size, "compressed_bytes": item.compress_size,
                           "crc32": f"{item.CRC:08x}", "copied": item.filename != TAR}
                    if item.filename != TAR:
                        destination = output / "cohort" / name
                        destination.parent.mkdir(parents=True, exist_ok=True)
                        with zipped.open(item) as source, destination.open("xb") as target:
                            count, digest = transfer(source, target)
                        require(count == item.file_size, "Original cohort member length differs")
                        row.update(sha256=digest, crc_verified=True)
                    rows.append(row)
                copied = [row for row in rows if row["copied"]]
                require(len(copied) == 226 and sum(row["bytes"] for row in copied) == 146304452,
                        "Every non-tar original member must be retained without selection")
                original = output / "cohort/006c-native-atlas/original"
                outer_path = original.parent / "numerical-observer.json"
                require(sha(outer_path) == OBSERVER_SHA, "Original numerical observer receipt differs")
                outer = json.loads(outer_path.read_text())
                qualification = json.loads((original / "qualification.json").read_text())
                require(qualification["source_commit"] == SOURCE and qualification["source_archive_sha256"] == TAR_SHA
                        and len(qualification["source_inputs"]) == 2799 and outer["source"]["commit"] == SOURCE,
                        "Complete recorded source inventory differs")
                required = set(qualification["source_inputs"]) | set(outer["source"]["inputs"]) | {
                    "tools/admission_003/graphical_throughput_006c/qualification/run_numerical.py",
                    ".github/admission-003-graphical-throughput-006c-request.json"}
                require(len(required) == expected["expected_required_source_paths"], "Executed input union changed")
                source_index = recover_source(zipped, output, required)
                next(row for row in rows if not row["copied"]).update(sha256=TAR_SHA, crc_verified=True,
                    retention_scope="Fully streamed/hash-indexed; complete executable input population retained separately")
                index_path = output / "complete-zip-member-verification.json"
                index_path.write_text(json.dumps({"schema": "cybersand.006c.complete-atlas-cohort-members.v1",
                    "original_zip_sha256": DIGEST, "members": rows}, indent=2) + "\n")
                report.update(original_members=227, retained_original_members=len(copied),
                              retained_original_bytes=sum(row["bytes"] for row in copied),
                              complete_zip_member_index_sha256=sha(index_path),
                              complete_source_index_sha256=sha(output / "complete-executed-source-index.json"),
                              retained_source_files=source_index["retained_files"],
                              retained_source_bytes=source_index["retained_bytes"])
        require(args.request.read_bytes() == request_bytes and sha(Path(__file__)) == report["script_sha256"],
                "Recovery source/request changed during retrieval")
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    report["seconds"] = time.monotonic() - began
    (output / "recovery.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({key: report.get(key) for key in ("status", "seconds", "retained_original_members",
          "retained_original_bytes", "retained_source_files", "retained_source_bytes", "errors")}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
