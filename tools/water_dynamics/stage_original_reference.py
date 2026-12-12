#!/usr/bin/env python3
"""Stage the authenticated #922 Windows reference beside a cumulative checkout.

Only reference/runtime files and an isolated Git worktree are written. The
candidate application remains its committed source. GITHUB_TOKEN is used only
for the fixed GitHub API origin, never forwarded to an artifact redirect host.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import subprocess
import sys
import urllib.parse
import urllib.request
import zipfile

from run_cumulative_fidelity import REFERENCE_SHA, REFERENCE_TREE, digest, git, write_json

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "pubpres_playability_build"))
from process_owner import bounded_process

REPOSITORY = "techrote/cybersand"
API = "https://api.github.com/repos/" + REPOSITORY
RUN = 48919013368
ARTIFACT = 16592424712
CARRIER = "03353915dd090f1ed720586bcb1bd26595495ef1"
WORKFLOW = ".github/workflows/admission-001c-claude-fidelity.yml"
ARCHIVE_SHA = "68d43a0a3397b2640536e6d0322606758db4685af7cd7c0ae55137553d75d325"
MEMBER_ROOT = "cybersand/cybersand/source/build/001c-runtime/"
NATIVE = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
CLI = "godot/tools/gentek_reciprocal.exe"
MEMBERS = {
    "cybersand_native.windows.x86_64.dll": "b5b34a7f2c598e025995dd37021952204030975b28a165aa8a0e9f1c6cd15514",
    "PUBPRES-RUNTIME.json": "a0c3f7c969a46b82f8d63ea3d1b5e6442ec6cc9f57015dc8364391f95b02cc92",
    "candidate-provenance.json": "9fdda78eb1fdf980c74216f8eab5d537304dc61af7a1c55cc0e54c75c9908225",
    "GODOT-CPP-DEPENDENCY.json": "d27724d8bb6ceb358925633450209a2d0953c2064b905c160c54c05bf9f99514",
}


def require(ok: object, message: str) -> None:
    if not ok:
        raise ValueError(message)


class ScopedRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, fp, code, msg, headers, newurl):
        require(urllib.parse.urlsplit(newurl).scheme == "https", "Non-HTTPS artifact redirect refused")
        redirected = super().redirect_request(request, fp, code, msg, headers, newurl)
        if redirected is not None and urllib.parse.urlsplit(newurl).hostname != "api.github.com":
            redirected.remove_header("Authorization")
        return redirected


def api_open(path: str, *, archive: bool = False):
    token = os.environ.get("GITHUB_TOKEN", "")
    require(bool(token), "GITHUB_TOKEN is required for the pinned hosted artifact")
    request = urllib.request.Request(API + path, headers={
        "Authorization": "Bearer " + token, "X-GitHub-Api-Version": "2022-11-28",
        # Archive downloads first use GitHub's API redirect endpoint. The
        # storage response is binary; the API request keeps its JSON media type.
        "Accept": "application/vnd.github+json",
        "User-Agent": "CyberSand-original-Water-reference",
    })
    return urllib.request.build_opener(ScopedRedirect()).open(request, timeout=120)


def verify_metadata(run: dict, artifact: dict) -> None:
    require(run.get("id") == RUN and run.get("head_sha") == CARRIER and run.get("path") == WORKFLOW and
            run.get("repository", {}).get("full_name") == REPOSITORY and run.get("status") == "completed" and
            run.get("run_attempt") == 1, "Original producer run identity mismatch")
    # The owner's earlier comparison failed before simulation. Preserve the
    # actual whole-run failure; only the independently built module is reused.
    require(run.get("conclusion") == "failure", "Original retained run conclusion changed")
    produced = artifact.get("workflow_run", {})
    require(artifact.get("id") == ARTIFACT and artifact.get("expired") is False and
            artifact.get("name") == "claude-fidelity-runtime-reference-48919013368-1" and
            artifact.get("size_in_bytes") == 2659140 and artifact.get("digest") == "sha256:" + ARCHIVE_SHA and
            produced.get("id") == RUN and produced.get("head_sha") == CARRIER and
            produced.get("repository_id") == 1350077435 and produced.get("head_repository_id") == 1350077435,
            "Original reference artifact identity mismatch")


def unpack(archive: Path, destination: Path) -> None:
    require(digest(archive.read_bytes()) == ARCHIVE_SHA, "Original reference archive SHA256 mismatch")
    destination.mkdir()
    with zipfile.ZipFile(archive) as zipped:
        seen = set()
        for item in zipped.infolist():
            name = PurePosixPath(item.filename)
            require(not name.is_absolute() and ".." not in name.parts and "\\" not in item.filename and
                    ":" not in item.filename and not stat.S_ISLNK(item.external_attr >> 16) and
                    item.filename.casefold() not in seen, "Unsafe original archive member")
            seen.add(item.filename.casefold())
        require(zipped.testzip() is None, "Original archive CRC failure")
        for member, expected in MEMBERS.items():
            data = zipped.read(MEMBER_ROOT + member)
            require(digest(data) == expected, "Original member SHA256 mismatch: " + member)
            (destination / member).write_bytes(data)


def source_coverage(reference: Path, native: dict, provenance: dict) -> dict:
    require(native.get("source_commit") == REFERENCE_SHA and native.get("source_tree") == REFERENCE_TREE and
            native.get("returncode") == 0 and native.get("timed_out") is False and
            native.get("toolchain_drift_allowed") is False and native.get("runtime_bytes") == 7020032 and
            native.get("runtime_sha256") == MEMBERS["cybersand_native.windows.x86_64.dll"],
            "Original native build receipt mismatch")
    require(provenance.get("source_commit") == REFERENCE_SHA and provenance.get("source_tree") == REFERENCE_TREE and
            provenance.get("build_commit") == REFERENCE_SHA and provenance.get("sha256") == native["runtime_sha256"] and
            provenance.get("size") == native["runtime_bytes"] and provenance.get("artifact") == NATIVE,
            "Original candidate source binding mismatch")
    inputs = native.get("source_inputs_sha256", {})
    require(len(inputs) == 116 and inputs == provenance.get("source_inputs"), "Original 116-input populations differ")
    verified = {}
    for path, expected in inputs.items():
        committed = git(reference, "show", REFERENCE_SHA + ":" + path)
        require(digest(committed) == expected, "Original committed input mismatch: " + path)
        require((reference / path).read_bytes() == committed, "Original checkout input differs: " + path)
        verified[path] = expected
    return verified


def hydrate_checkout(reference: Path, source: str, log: Path, environment: dict) -> None:
    # A newly added --no-checkout worktree has no populated index. Configuring
    # sparse paths alone can return success without materializing any source.
    with log.open("w", encoding="utf-8") as stream:
        code, timed_out = bounded_process(["git", "-C", str(reference), "-c", "core.autocrlf=false",
                                           "-c", "core.eol=lf", "reset", "--hard", source],
                                          env=environment, stdout=stream, timeout=900)
    require(code == 0 and not timed_out, "Original source hydration failed; retain its log")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("runtime", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--package", required=True, type=Path, help="Already built/extracted principal package")
    args = parser.parse_args()
    candidate, runtime, out, package = (p.resolve() for p in
                                        (args.candidate, args.runtime, args.output, args.package))
    require(os.name == "nt", "This staging path is for the actual hosted Windows comparison")
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cumulative-010a-original-water-reference-v1", "pass": False,
              "original_run": RUN, "original_artifact": ARTIFACT, "original_carrier": CARRIER}
    environment = os.environ.copy()
    environment["GIT_LFS_SKIP_SMUDGE"] = "1"

    def execute(label: str, command: list[str], timeout: int = 600) -> None:
        with (out / (label + ".log")).open("w", encoding="utf-8") as stream:
            code, timed_out = bounded_process(command, env=environment, stdout=stream, timeout=timeout)
        require(code == 0 and not timed_out, label + " failed or timed out; retain its log")

    try:
        spec = importlib.util.spec_from_file_location("water_development_runtime", candidate / "tools/development_baseline010/common.py")
        custody = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(custody)
        current = custody.verify_runtime(runtime, root=candidate)
        require(current["platform"] == "windows", "Candidate runtime is not Windows")
        join = json.loads((package / "provenance/APPLICATION-RUNTIME-JOIN.json").read_text(encoding="utf-8"))
        require(join["application_source"] == git(candidate, "rev-parse", "HEAD").decode().strip() and
                join["application_tree"] == git(candidate, "rev-parse", "HEAD^{tree}").decode().strip() and
                join["runtime_manifest_sha256"] == custody.sha(runtime / custody.NAME) and
                join["native_sha256"] == current["native_sha256"] and join["cli_sha256"] == current["cli_sha256"],
                "Candidate comparison does not match the principal packaged source/runtime")
        custody.verify_inventory(package, join["source_files_sha256"])
        require(custody.sha(candidate / RAPIER) == custody.sha(package / RAPIER),
                "Candidate Rapier bytes differ from the principal package; hydrate its committed LFS first")
        for path, origin, expected in ((NATIVE, runtime / "native" / Path(NATIVE).name, current["native_sha256"]),
                                       (CLI, runtime / "cli" / Path(CLI).name, current["cli_sha256"])):
            require(custody.sha(package / path) == expected and custody.sha(origin) == expected,
                    "Candidate module differs from packaged bytes: " + path)
            (candidate / path).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(origin, candidate / path)
            require(custody.sha(candidate / path) == expected, "Candidate runtime installation mismatch")
        report["candidate"] = {"source_commit": join["application_source"], "source_tree": join["application_tree"],
                               "native_sha256": current["native_sha256"], "cli_sha256": current["cli_sha256"],
                               "runtime_manifest_sha256": join["runtime_manifest_sha256"],
                               "rapier_sha256": custody.sha(candidate / RAPIER)}
        with api_open("/actions/runs/" + str(RUN)) as response:
            run = json.load(response)
        with api_open("/actions/artifacts/" + str(ARTIFACT)) as response:
            artifact = json.load(response)
        verify_metadata(run, artifact)
        write_json(out / "original-run.json", run)
        write_json(out / "original-artifact.json", artifact)
        archive = out / "original-reference.zip"
        with api_open("/actions/artifacts/" + str(ARTIFACT) + "/zip", archive=True) as source, archive.open("xb") as target:
            shutil.copyfileobj(source, target)
        bundle = out / "reference-runtime"
        unpack(archive, bundle)
        native = json.loads((bundle / "PUBPRES-RUNTIME.json").read_text(encoding="utf-8"))
        provenance = json.loads((bundle / "candidate-provenance.json").read_text(encoding="utf-8"))
        reference = out / "original-922"
        execute("original-fetch", ["git", "-C", str(candidate), "fetch", "--no-tags", "origin", REFERENCE_SHA])
        execute("original-worktree", ["git", "-C", str(candidate), "worktree", "add", "--detach", "--no-checkout", str(reference), REFERENCE_SHA])
        # Only suppress unrelated historical evidence and non-Windows LFS bytes.
        # All project files and every actual original native build input remain.
        patterns = out / "reference-paths.txt"
        patterns.write_text("\n".join(sorted({"/godot/", "/.gitattributes", "/.gitmodules",
            "/native/bench/data/pf_renaissance/", "/examples/worldgen/", "/materials/catalogue/generated/",
            *("/" + path for path in native["source_inputs_sha256"])})) + "\n", encoding="utf-8")
        # sparse-checkout's --stdin is owned with the same child-tree boundary.
        from process_owner import OwnedProcess
        with patterns.open("rb") as inputs, (out / "original-checkout.log").open("w", encoding="utf-8") as log:
            with OwnedProcess(["git", "-C", str(reference), "-c", "core.autocrlf=false", "-c", "core.eol=lf",
                               "sparse-checkout", "set", "--no-cone", "--stdin"], stdin=inputs,
                              stdout=log, stderr=subprocess.STDOUT, env=environment) as owner:
                code = owner.process.wait(timeout=900)
                survivors = owner.close()
            require(code == 0 and not survivors, "Original LF checkout did not complete normally")
        hydrate_checkout(reference, REFERENCE_SHA, out / "original-hydration.log", environment)
        require(git(reference, "rev-parse", "HEAD").decode().strip() == REFERENCE_SHA and
                git(reference, "rev-parse", "HEAD^{tree}").decode().strip() == REFERENCE_TREE,
                "Original reference checkout identity mismatch")
        report["original_inputs_sha256"] = source_coverage(reference, native, provenance)
        execute("original-lfs-fetch", ["git", "-C", str(reference), "lfs", "fetch", "origin", REFERENCE_SHA,
                                         "--include=" + RAPIER + "," + CLI, "--exclude="])
        execute("original-lfs-checkout", ["git", "-C", str(reference), "lfs", "checkout", RAPIER, CLI])
        report["original_lfs"] = {}
        for path in (RAPIER, CLI):
            pointer = git(reference, "show", REFERENCE_SHA + ":" + path)
            match = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n", pointer)
            require(match is not None, "Original backend is not an exact LFS pointer: " + path)
            actual = (reference / path).read_bytes()
            require(digest(actual) == match[1].decode() and len(actual) == int(match[2]), "Original LFS bytes differ: " + path)
            report["original_lfs"][path] = {"sha256": digest(actual), "bytes": len(actual)}
        shutil.copyfile(bundle / Path(NATIVE).name, reference / NATIVE)
        require(digest((reference / NATIVE).read_bytes()) == MEMBERS[Path(NATIVE).name], "Original DLL installation differs")
        report.update(reference=str(reference), original_native_sha256=MEMBERS[Path(NATIVE).name],
                      original_archive_sha256=ARCHIVE_SHA, original_members_sha256=MEMBERS)
        report["pass"] = True
    except BaseException as error:
        report["error"] = str(error)
        raise
    finally:
        write_json(out / "reference-staging.json", report)
    print(json.dumps({"pass": True, "reference": report["reference"]}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
