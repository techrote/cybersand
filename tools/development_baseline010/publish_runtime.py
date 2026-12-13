#!/usr/bin/env python3
"""Prepare and, only when explicitly armed, publish qualified candidate runtimes.

The original publication reducer consumes both original complete application
archives and their original producer archives. Only its existing eight paths
may change. The sole destination is the cumulative candidate branch, protected
by an expected-head lease and a verified single-parent commit.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys

import common as c

sys.path.insert(0, str(c.ROOT / "tools/rapier_production"))
import fetch_builds
import runtime_publication as publication


def require_allowed_paths(paths: list[str]) -> None:
    c.require(bool(paths) and len(paths) == len(set(paths)) and
              set(paths) <= set(publication.PUBLICATION_FILES),
              "Publication index contains missing, duplicate or unreviewed paths")


def remote_head() -> str:
    result = c.git("ls-remote", "--exit-code", "origin", "refs/heads/" + c.BRANCH)
    rows = result.splitlines()
    c.require(len(rows) == 1 and rows[0].split()[1] == "refs/heads/" + c.BRANCH,
              "Authoritative remote ref was not uniquely resolved")
    return rows[0].split()[0]


def require_frontier(expected: str) -> None:
    c.require(re.fullmatch(r"[0-9a-f]{40}", expected) is not None and
              c.git("rev-parse", "HEAD") == expected, "Publication checkout changed")
    c.require(remote_head() == expected, "Authoritative candidate advanced; preserve evidence and refuse publication")


def download_original(metadata: dict, destination: Path) -> None:
    with fetch_builds.request(fetch_builds.API + "/actions/artifacts/" + str(metadata["id"]) + "/zip") as response, \
            destination.open("xb") as stream:
        total = 0
        while chunk := response.read(1024 * 1024):
            total += len(chunk)
            c.require(total <= 512 * 1024 * 1024, "Original application artifact exceeds bounded download")
            stream.write(chunk)
    c.require(destination.stat().st_size == metadata["size_in_bytes"] and
              c.sha(destination) == metadata["digest"][7:], "Original application archive differs from API identity")


def prepare(output: Path, expected: str, context: dict) -> dict:
    c.require(not output.exists(), "Keep previous publication preparation and failed attempts")
    output.mkdir(parents=True)
    c.require(not c.git("status", "--porcelain", "--untracked-files=all"), "Publication requires a clean checkout")
    require_frontier(expected)
    with fetch_builds.request(fetch_builds.API + "/actions/runs/" + context["run_id"] + "/artifacts?per_page=100") as response:
        listing = json.load(response)
    c.require(listing.get("total_count", 101) <= 100, "Artifact inventory needs explicit pagination")
    record = {"schema": "cybersand-development-baseline010-candidate-publication-v1", "status": "PREPARING",
              "qualified_source": expected, "qualified_tree": c.git("rev-parse", "HEAD^{tree}"),
              "context": context, "destination": "refs/heads/" + c.BRANCH,
              "mainline_promotion": False, "owner_physical_acceptance": False,
              "publication_performed": False, "original_registries_unchanged": True,
              "allowed_paths": publication.PUBLICATION_FILES, "platforms": {}, "files": {}}
    c.write(output / "PUBLICATION.json", record)
    for platform in ("linux", "windows"):
        name = "baseline010-canonical-" + platform + "-" + context["run_id"] + "-" + context["run_attempt"]
        matches = [row for row in listing["artifacts"] if row.get("name") == name]
        c.require(len(matches) == 1, "Missing or ambiguous original complete registry: " + name)
        metadata = matches[0]
        publication.original_archive(metadata, expected)
        c.require(str(metadata["workflow_run"]["id"]) == context["run_id"], "Registry came from another run")
        archive_path = output / (platform + "-original-application.zip")
        c.write(output / (platform + "-artifact-api.json"), metadata)
        download_original(metadata, archive_path)
        review = output / (platform + "-review")
        receipt = publication.prepare(c.ROOT, archive_path, metadata, platform, review,
                                      selection_path="tools/cumulative_mechanical/runtime-selection.json")
        outer = publication.OriginalArchive(archive_path)
        original = outer.json("application/application-qualification.json")
        c.require(original["source"] == expected, "Original application was not this candidate")
        acquisition = outer.json("candidates/artifact-custody.json")
        for kind in ("backend", "native"):
            manifest_path = review / (kind + "-" + platform + ".json")
            manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
            inner = publication.OriginalArchive(io.BytesIO(outer.read("candidates/" + kind + "-original.zip")))
            selected = acquisition["archives"][kind]
            member = str(PurePosixPath(selected["manifest_member"]).parent / Path(manifest["artifact"]).name)
            runtime = inner.read(member)
            c.require(len(runtime) == manifest["size"] and hashlib.sha256(runtime).hexdigest() == manifest["sha256"],
                      "Prepared runtime differs from the exact qualified producer")
            if kind == "backend":
                retained = json.loads(subprocess.check_output(["git", "-C", str(c.ROOT), "show",
                    expected + ":" + publication.PROVENANCE[kind][platform]], timeout=180))
                c.require(retained["sha256"] == manifest["sha256"] and retained["size"] == manifest["size"],
                          "This publication must preserve the authenticated selected backend bytes")
            runtime_path = output / "payload" / publication.RUNTIMES[kind][platform]
            provenance_path = output / "payload" / publication.PROVENANCE[kind][platform]
            runtime_path.parent.mkdir(parents=True, exist_ok=True)
            provenance_path.parent.mkdir(parents=True, exist_ok=True)
            runtime_path.write_bytes(runtime)
            provenance_path.write_bytes(manifest_path.read_bytes())
            for path in (runtime_path, provenance_path):
                relative = path.relative_to(output / "payload").as_posix()
                record["files"][relative] = c.sha(path)
        record["platforms"][platform] = receipt
        c.write(output / "PUBLICATION.json", record)
    c.require(set(record["files"]) == set(publication.PUBLICATION_FILES), "Incomplete eight-path publication population")
    require_frontier(expected)
    record["status"] = "PREPARED"
    c.write(output / "PUBLICATION.json", record)
    return record


def publish(output: Path, record: dict) -> None:
    expected = record["qualified_source"]
    c.require(c.request().get("publish_runtime") is True and c.request().get("canonical_registry") is True,
              "Candidate runtime publication was not explicitly armed in its qualified source")
    require_frontier(expected)
    c.verify_inventory(output / "payload", record["files"])
    for relative in publication.PUBLICATION_FILES:
        target = c.ROOT / relative
        c.require(target.is_file() and not target.is_symlink(), "Unexpected destination path")
        target.write_bytes((output / "payload" / relative).read_bytes())
    checked = []
    for platform in ("linux", "windows"):
        for kind, verify in (("backend", publication.verify_backend_provenance),
                             ("native", publication.verify_native_provenance)):
            manifest = json.loads((c.ROOT / publication.PROVENANCE[kind][platform]).read_text())
            result = verify(c.ROOT, manifest, platform)
            c.require(result["application_qualification_matches_current"] is True,
                      "Installed manifest does not qualify the current application")
            checked.append(result)
    c.git("add", "--", *publication.PUBLICATION_FILES)
    require_allowed_paths(c.git("diff", "--cached", "--name-only").splitlines())
    c.git("diff", "--cached", "--check")
    c.require(not c.git("diff", "--name-only"), "Unstaged changes appeared during publication")
    require_frontier(expected)
    c.git("config", "user.name", "github-actions[bot]")
    c.git("config", "user.email", "41898282+github-actions[bot]@users.noreply.github.com")
    c.git("commit", "-m", "build: publish qualified cumulative development runtimes")
    commit = c.git("rev-parse", "HEAD")
    c.require(c.git("rev-list", "--parents", "-n", "1", "HEAD") == commit + " " + expected,
              "Publication commit is not a single append to the qualified source")
    require_allowed_paths(c.git("diff", "--name-only", expected, commit).splitlines())
    record.update(status="COMMITTED_PENDING_LEASE", publication_commit=commit,
                  publication_tree=c.git("rev-parse", "HEAD^{tree}"), installed_verification=checked)
    with (output / "publication.patch").open("wb") as stream:
        subprocess.run(["git", "-C", str(c.ROOT), "format-patch", "--binary", "--stdout", expected + ".." + commit],
                       stdout=stream, check=True, timeout=180)
    c.write(output / "PUBLICATION.json", record)
    c.require(remote_head() == expected, "Remote candidate advanced; retain prepared commit and refuse publication")
    # The verified single parent plus this exact lease can only append to the
    # authorized source. Git LFS's existing hook uploads the new native objects.
    process = subprocess.run(["git", "-C", str(c.ROOT), "push",
        "--force-with-lease=refs/heads/" + c.BRANCH + ":" + expected,
        "origin", "HEAD:refs/heads/" + c.BRANCH], capture_output=True, text=True, timeout=900)
    (output / "push.stdout.log").write_text(process.stdout, encoding="utf-8")
    (output / "push.stderr.log").write_text(process.stderr, encoding="utf-8")
    c.require(process.returncode == 0, "Candidate publication was refused; retain original evidence and prepared commit")
    record.update(status="PUBLISHED", publication_performed=True, observed_remote_head=remote_head())
    c.require(record["observed_remote_head"] == commit, "Published commit is not the observed candidate tip")
    c.write(output / "PUBLICATION.json", record)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--publish", action="store_true")
    args = parser.parse_args()
    context = c.context()
    c.require(c.request().get("canonical_registry") is True, "Original registry request absent")
    output = args.output.resolve()
    record = {}
    try:
        record = prepare(output, os.environ["GITHUB_SHA"], context)
        if args.publish:
            publish(output, record)
    except Exception as error:
        record.update(status="FAIL", error=type(error).__name__ + ": " + str(error))
        c.write(output / "PUBLICATION-FAILURE.json", record)
        raise
    print(json.dumps({key: record.get(key) for key in ("status", "qualified_source", "publication_commit", "publication_performed")}))
    if record.get("status") == "PUBLISHED":
        c.require(record.get("observed_remote_head") == record.get("publication_commit"),
                  "Only a verified published commit may reach the final packaging job")
        with Path(os.environ["GITHUB_OUTPUT"]).open("a", encoding="utf-8") as output_stream:
            output_stream.write("publication_commit=" + record["publication_commit"] + "\n")
            output_stream.write("publication_tree=" + record["publication_tree"] + "\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
