#!/usr/bin/env python3
"""Read back one successful original eight-path stage; create immutable Git objects only.

The application checkout, relay producer and observer have separate identities.
This observer never creates a commit, updates a ref, changes the original stage,
or grants admission. All staged manifests use the unchanged original readers.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time
import urllib.request

ROOT = Path(__file__).resolve().parents[4]
PREFIX = "tools/admission_003/completion_003/publication/"
OWN = (PREFIX + "read_staged_publication.py", PREFIX + "test_read_staged_publication.py",
       ".github/workflows/admission-003-publication-readback.yml")
REPOSITORY = "techrote/cybersand"
OBSERVER_BRANCH = "codex/admission-003-completion-003-publication-readback"
APPLICATION_SOURCE = "75d74b9fe66c85b546d4a29d2137280f036b4fdc"
APPLICATION_TREE = "009cde4ce9ccbf78ab95c74090cb088d5d1276bc"
RELAY_BRANCH = "codex/admission-003-exact-source-relay"
RELAY_PATH = "tools/admission_003/completion_002/relay/exact_source_relay.py"
RELAY_SHA256 = "38af684afb2ac9dc859798177047d5376a1ac589623d4d62685473bf0e05be8b"
RELAY_WORKFLOW = ".github/workflows/admission-003-exact-source-relay.yml"
RELAY_WORKFLOW_SHA256 = "e71b10ab5f3105687a3c8f92561e66aa9ab6824c3b8b53869dc1ea38aee344cc"
PUBLICATION_PATH = "tools/rapier_production/runtime_publication.py"
PUBLICATION_SHA256 = "adfa5aeba8c8ac93dcf63a035b3bd9febd4416a30a743ea86d74497e50e51cca"
RUNTIMES = {
    "backend": {"linux": "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
                "windows": "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"},
    "native": {"linux": "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
               "windows": "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"},
}
PROVENANCE = {
    "backend": {"linux": "godot/addons/godot-rapier2d/runtime-provenance.linux.json",
                "windows": "godot/addons/godot-rapier2d/runtime-provenance.windows.json"},
    "native": {"linux": "godot/addons/cybersand_native/runtime-provenance.linux.json",
               "windows": "godot/addons/cybersand_native/runtime-provenance.json"},
}
FRONTIER = sorted(p for group in (RUNTIMES, PROVENANCE) for row in group.values() for p in row.values())
SHA1 = re.compile(r"[0-9a-f]{40}")
SHA256 = re.compile(r"[0-9a-f]{64}")
MAX_STAGE_BYTES = 16 * 1024 * 1024
STAGE_STATUS = "objects_uploaded; principal publication and remote checkout acceptance pending"


def require(ok, message):
    if not ok:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def blob_oid(data):
    return hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()


def strict_json(data):
    def pairs(items):
        result = {}
        for key, value in items:
            require(key not in result, "Duplicate JSON key")
            result[key] = value
        return result
    return json.loads(data, object_pairs_hook=pairs,
                      parse_constant=lambda _: (_ for _ in ()).throw(ValueError("Nonfinite JSON")))


def encode(value):
    return (json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n").encode()


def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_name(path.name + ".pending")
    with temp.open("xb") as stream:
        stream.write(encode(value))
    temp.replace(path)


class Deadline:
    def __init__(self, seconds):
        require(type(seconds) in (int, float) and 0 < seconds <= 600, "Invalid metadata allowance")
        self.until = time.monotonic() + seconds
    def remaining(self, cap=60):
        result = self.until - time.monotonic()
        require(result > 0, "Metadata allowance exhausted")
        return min(result, cap)


def git(root, deadline, *args, data=None, env=None):
    result = subprocess.run(["git", "-C", str(root), *args], input=data, stdout=subprocess.PIPE,
                            stderr=subprocess.PIPE, timeout=deadline.remaining(), env=env)
    require(result.returncode == 0, "Git metadata operation failed: " + args[0])
    deadline.remaining()
    return result.stdout


def observer_guard(source):
    require(SHA1.fullmatch(source) and os.environ.get("GITHUB_SHA") == source and
            os.environ.get("GITHUB_REPOSITORY") == REPOSITORY and
            os.environ.get("GITHUB_REF_NAME") == OBSERVER_BRANCH and
            os.environ.get("GITHUB_EVENT_NAME") == "workflow_dispatch", "Actual observer identity differs")
    budget = Deadline(30)
    require(git(ROOT, budget, "rev-parse", "HEAD").decode().strip() == source, "Observer HEAD changed")
    require(git(ROOT, budget, "diff", "--name-only", "HEAD").strip() == b"", "Observer tracked files changed")
    seals = {}
    for path in OWN:
        raw = (ROOT / path).read_bytes()
        require(raw == git(ROOT, budget, "show", source + ":" + path), "Observer support changed")
        seals[path] = sha(raw)
    return {"commit": source, "tree": git(ROOT, budget, "rev-parse", "HEAD^{tree}").decode().strip(),
            "run_id": int(os.environ["GITHUB_RUN_ID"]), "run_attempt": int(os.environ["GITHUB_RUN_ATTEMPT"]),
            "support_sha256": seals}


def application_guard(root):
    budget = Deadline(30)
    require(git(root, budget, "rev-parse", "HEAD").decode().strip() == APPLICATION_SOURCE and
            git(root, budget, "rev-parse", "HEAD^{tree}").decode().strip() == APPLICATION_TREE,
            "Application checkout source/tree differs")
    changes = set(git(root, budget, "diff", "--name-only", "HEAD").decode().splitlines())
    require(changes <= set(FRONTIER), "Application source changed outside publication frontier")
    require(sha((root / PUBLICATION_PATH).read_bytes()) == PUBLICATION_SHA256, "Original publication reader changed")


def load_originals(candidate, relay, stage_source):
    application_guard(candidate)
    budget = Deadline(30)
    require(SHA1.fullmatch(stage_source) and
            git(relay, budget, "rev-parse", "HEAD").decode().strip() == stage_source,
            "Stage relay checkout differs")
    for relative, expected in ((RELAY_PATH, RELAY_SHA256), (RELAY_WORKFLOW, RELAY_WORKFLOW_SHA256)):
        raw = (relay / relative).read_bytes()
        require(sha(raw) == expected and raw == git(relay, budget, "show", stage_source + ":" + relative),
                "Original stage helper/workflow changed")
    request = strict_json((relay / ".github/admission-003-exact-source-request.json").read_bytes())
    spec = importlib.util.spec_from_file_location("original_stage_relay", relay / RELAY_PATH)
    original = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(original)
    original.validate_request(request)
    require(request["phase"] == "stage-lfs" and request["source"] == APPLICATION_SOURCE and
            request["tree"] == APPLICATION_TREE, "Stage is not the fixed application source/tree")
    sys.path[:0] = [str(candidate / "tools/ci"), str(candidate / "tools/rapier_production"),
                   str(candidate / "tools/rapier_synthesis")]
    import runtime_publication as publication
    require(publication.PUBLICATION_FILES == FRONTIER and publication.RUNTIMES == RUNTIMES and
            publication.PROVENANCE == PROVENANCE, "Original eight-path frontier differs")
    return original, publication, request


def pages(client, endpoint, key):
    rows, total = [], None
    for page in range(1, 31):
        document = client.json(endpoint + ("&" if "?" in endpoint else "?") + "per_page=100&page=" + str(page))
        require(type(document.get("total_count")) is int and isinstance(document.get(key), list),
                "Malformed provider inventory")
        if total is None:
            total = document["total_count"]
        require(document["total_count"] == total and total <= 3000, "Provider inventory moved")
        rows.extend(document[key])
        require(len(rows) <= total, "Provider inventory exceeded total")
        if len(rows) == total:
            require(len({row["id"] for row in rows}) == len(rows), "Duplicate provider identity")
            return rows
        require(document[key], "Incomplete provider inventory")
    raise ValueError("Provider pagination exceeded bound")


def provider_join(run, jobs, artifact, log, *, run_id, attempt, stage_source, artifact_id):
    require(run.get("id") == run_id and run.get("run_attempt") == attempt and
            run.get("head_sha") == stage_source and run.get("head_branch") == RELAY_BRANCH and
            run.get("event") == "push" and run.get("path", "").split("@", 1)[0] == RELAY_WORKFLOW and
            run.get("status") == "completed" and run.get("conclusion") == "success",
            "Stage workflow is foreign, premature or unsuccessful")
    selected = [row for row in jobs if row.get("name") == "stage-lfs"]
    request_jobs = [row for row in jobs if row.get("name") == "request"]
    require(len(selected) == len(request_jobs) == 1, "Missing or ambiguous original stage/request job")
    for row in selected + request_jobs:
        require(row.get("run_id") == run_id and row.get("run_attempt") == attempt and
                row.get("head_sha") == stage_source and row.get("status") == "completed" and
                row.get("conclusion") == "success", "Original stage/request job did not succeed")
    name = "exact-source-lfs-stage-" + str(run_id) + "-" + str(attempt)
    workflow = artifact.get("workflow_run") or {}
    digest = artifact.get("digest", "")
    require(artifact.get("id") == artifact_id and artifact.get("name") == name and
            artifact.get("expired") is False and workflow.get("id") == run_id and
            workflow.get("head_sha") == stage_source and
            re.fullmatch(r"sha256:[0-9a-f]{64}", digest) and
            type(artifact.get("size_in_bytes")) is int and 0 < artifact["size_in_bytes"] <= MAX_STAGE_BYTES,
            "Original stage artifact identity differs")
    require(name in log and re.search(r"Artifact ID:?\s+" + str(artifact_id) + r"\b", log) and
            re.search(r"SHA256 digest of uploaded artifact zip is\s+" + digest[7:] + r"\b", log),
            "Stage upload log does not join exact artifact")
    return {"artifact_id": artifact_id, "name": name, "api_head_sha": stage_source, "artifact_digest": digest}


def validate_payload(payload, stage, prepared, request):
    require(stage.get("schema") == "cybersand.admission003.lfs-stage.v1" and
            stage.get("source") == request["source"] and stage.get("tree") == request["tree"] and
            stage.get("status") == STAGE_STATUS and stage.get("publication_performed") is False and
            stage.get("ref_mutation_performed") is False and stage.get("disposition") == "Experimental / Draft / HOLD" and
            stage.get("selected_portable_failure") is None, "Stage outcome is premature, uncertain or foreign")
    require(payload.get("repository_full_name") == REPOSITORY and
            payload.get("base_tree_sha") == request["tree"] and payload.get("expected_parent") == request["source"],
            "Publication payload source/tree differs")
    entries = payload.get("tree_elements")
    require(isinstance(entries, list) and len(entries) == 8 and
            {row.get("path") for row in entries} == set(FRONTIER), "Publication frontier differs")
    mapped = {}
    for entry in entries:
        require(set(entry) == {"path", "mode", "type", "content"} and entry["mode"] == "100644" and
                entry["type"] == "blob" and isinstance(entry["content"], str) and "\0" not in entry["content"],
                "Unsupported prepared Git entry")
        require(entry["path"] not in mapped, "Duplicate prepared path")
        mapped[entry["path"]] = entry["content"].encode()
    objects, manifests = {}, {}
    for platform in ("linux", "windows"):
        receipt = prepared[platform]["receipt"]
        require(receipt.get("schema") == "cybersand.rapier-production.publication-preparation.v1" and
                receipt.get("ok") is True and receipt.get("platform") == platform and
                receipt.get("runtime_paths_modified") is False and receipt.get("publication_performed") is False and
                receipt.get("frontier", {}).get("source") == request["source"] and
                receipt.get("frontier", {}).get("tree") == request["tree"] and
                receipt["frontier"].get("qualified_source") == request["source"] and
                receipt["frontier"].get("allowed_files") == FRONTIER, "Original preparation receipt differs")
        require(set(receipt.get("manifests_sha256", {})) == {"backend-" + platform + ".json", "native-" + platform + ".json"},
                "Prepared manifest population differs")
        for kind in ("backend", "native"):
            raw = prepared[platform][kind]
            path = PROVENANCE[kind][platform]
            require(mapped[path] == raw and sha(raw) == receipt["manifests_sha256"][kind + "-" + platform + ".json"],
                    "Prepared provenance bytes were changed")
            manifest = strict_json(raw)
            require(manifest.get("artifact") == RUNTIMES[kind][platform] and
                    SHA256.fullmatch(manifest.get("sha256", "")) and type(manifest.get("size")) is int and
                    1024 < manifest["size"] <= 128 * 1024 * 1024, "Prepared runtime identity differs")
            pointer = ("version https://git-lfs.github.com/spec/v1\noid sha256:" + manifest["sha256"] +
                       "\nsize " + str(manifest["size"]) + "\n").encode()
            require(mapped[RUNTIMES[kind][platform]] == pointer, "Prepared LFS pointer differs from original runtime")
            objects[manifest["sha256"]] = manifest["size"]
            manifests[(platform, kind)] = manifest
        proof = stage.get("proofs", {}).get(platform, {})
        require(proof.get("fresh_native_source") == request["source"] and
                proof.get("fresh_native_sha256") == manifests[(platform, "native")]["sha256"],
                "Fresh native byte join differs")
        for key, run_id in (("application_artifact", request["qualification_run"]), ("fresh_native_artifact", request["fresh_run"])):
            artifact = proof.get(key, {})
            require((artifact.get("workflow_run") or {}).get("id") == run_id and
                    (artifact.get("workflow_run") or {}).get("head_sha") == request["source"],
                    "Stage proof has foreign original producer")
    require(stage.get("objects") == objects and len(objects) == 4, "Staged LFS object set differs")
    return mapped, manifests


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, fp, code, message, headers, new_url):
        raise ValueError("Immutable API redirect refused")


class ImmutableWriter:
    """Exactly one attempted POST per object; no uncertain retry, commits or refs."""
    def __init__(self, token, directory, *, opener=None):
        self.token, self.directory = token, directory
        self.opener = opener or urllib.request.build_opener(NoRedirect())
        self.count = 0

    def post(self, endpoint, body, expected):
        require(endpoint in ("git/blobs", "git/trees"), "Remote mutation outside immutable objects")
        require(SHA1.fullmatch(expected), "Expected immutable object is absent")
        self.count += 1
        record = self.directory / ("%02d-write.json" % self.count)
        write(record, {"endpoint": endpoint, "expected_sha": expected, "body_sha256": sha(encode(body)),
                       "status": "attempted; outcome unknown", "retry_permitted": False})
        request = urllib.request.Request("https://api.github.com/repos/" + REPOSITORY + "/" + endpoint,
            data=encode(body), method="POST", headers={"Authorization": "Bearer " + self.token,
            "Accept": "application/vnd.github+json", "Content-Type": "application/json",
            "X-GitHub-Api-Version": "2022-11-28", "User-Agent": "CyberSand-immutable-publication-readback"})
        with self.opener.open(request, timeout=60) as response:
            raw = response.read(1024 * 1024 + 1)
            require(len(raw) <= 1024 * 1024, "Immutable API response exceeds bound")
        result = strict_json(raw)
        require(result.get("sha") == expected, "Remote immutable object differs from locally computed identity")
        write(record, {"endpoint": endpoint, "expected_sha": expected, "body_sha256": sha(encode(body)),
                       "status": "created_or_already_present", "response": result, "retry_permitted": False})
        return result


def verify_one(candidate, platform, kind, output):
    application_guard(candidate)
    sys.path[:0] = [str(candidate / "tools/ci"), str(candidate / "tools/rapier_production"),
                   str(candidate / "tools/rapier_synthesis")]
    import runtime_publication as publication
    before = publication.publication_frontier(candidate, APPLICATION_SOURCE)
    result = publication.verify_provenance(candidate, candidate / PROVENANCE[kind][platform], platform, kind)
    require(result["qualified_application_source"] == APPLICATION_SOURCE and
            result["application_qualification_matches_current"] is True and
            result["materialization"] == "materialized and hash-verified", "Original provenance did not verify actual staged runtime")
    require(publication.publication_frontier(candidate, APPLICATION_SOURCE) == before, "Source changed during original reader")
    write(output, {"status": "passed", "original_reader": result, "frontier": before})


def readback(args):
    candidate, relay, out = args.candidate.resolve(), args.relay.resolve(), args.output.resolve()
    require(sys.platform.startswith("linux") and os.getpid() == os.getpgrp(),
            "Readback requires its original supervised Linux process group")
    require(not out.exists(), "Readback output already exists")
    out.mkdir(parents=True)
    require(type(args.stage_run) is int and args.stage_run > 0 and
            type(args.stage_attempt) is int and args.stage_attempt > 0 and
            type(args.artifact_id) is int and args.artifact_id > 0, "Actual positive stage identities required")
    observer = observer_guard(args.expected_source)
    original, publication, request = load_originals(candidate, relay, args.stage_source)
    from performance_history import GitHub
    from download_godot_custody import download_artifacts
    from bounded_campaign_process import _LinuxGroup
    token = os.environ.get("GH_TOKEN", "")
    require(token, "GitHub token is absent")
    prefix = "/repos/" + REPOSITORY
    raw_zip = out / "original-stage.zip"
    class RetainedGitHub(GitHub):
        def request(self, path, *, limit=16 * 1024 * 1024):
            raw = super().request(path, limit=limit)
            if path == prefix + "/actions/artifacts/" + str(args.artifact_id) + "/zip":
                require(not raw_zip.exists(), "Original stage archive downloaded twice")
                raw_zip.write_bytes(raw)
            return raw
    client = RetainedGitHub(token, timeout=540)
    report = {"schema": "cybersand.completion003.immutable-publication-readback.v1",
              "status": "preparing", "observer": observer, "request": request,
              "stage_run": args.stage_run, "stage_attempt": args.stage_attempt, "stage_source": args.stage_source,
              "artifact_id": args.artifact_id, "commit_created": False, "ref_mutated": False,
              "admission": False, "owner_physical_acceptance": False}
    try:
        report["initial_lease"] = original.lease(request)
        run = client.json(prefix + "/actions/runs/" + str(args.stage_run))
        jobs = pages(client, prefix + "/actions/runs/" + str(args.stage_run) + "/attempts/" +
                     str(args.stage_attempt) + "/jobs", "jobs")
        stage_jobs = [row for row in jobs if row.get("name") == "stage-lfs"]
        require(len(stage_jobs) == 1, "Original stage job is missing or ambiguous")
        log = client.request(prefix + "/actions/jobs/" + str(stage_jobs[0]["id"]) + "/logs", limit=32 * 1024 * 1024)
        artifact = client.json(prefix + "/actions/artifacts/" + str(args.artifact_id))
        row = provider_join(run, jobs, artifact, log.decode("utf-8-sig"), run_id=args.stage_run,
                            attempt=args.stage_attempt, stage_source=args.stage_source, artifact_id=args.artifact_id)
        write(out / "provider.json", {"run": run, "jobs": jobs, "artifact": artifact})
        (out / "original-stage-job.log").write_bytes(log)
        downloaded = download_artifacts(client, REPOSITORY, [row], out / "stage", run_id=str(args.stage_run))
        require(raw_zip.stat().st_size == artifact["size_in_bytes"] and
                sha(raw_zip.read_bytes()) == artifact["digest"][7:], "Retained stage ZIP differs")
        root = out / "stage"
        expected_files = {"result/" + name for name in ("request.json", "initial-lease.json",
            "qualification-run.json", "qualification-jobs.json", "qualification-scope.json", "qualification-artifacts.json",
            "fresh-run.json", "fresh-jobs.json", "fresh-scope.json", "fresh-artifacts.json",
            "pre-upload-lease.json", "stage.json", "publication-tree.json")}
        expected_files |= {"prepared-" + platform + "/" + name for platform in ("linux", "windows")
            for name in ("backend-" + platform + ".json", "native-" + platform + ".json", "preparation-receipt.json")}
        require({path.relative_to(root).as_posix() for path in root.rglob("*") if path.is_file()} == expected_files,
                "Original stage archive file population differs")
        request_copy = strict_json((root / "result/request.json").read_bytes())
        require(request_copy == request, "Artifact request differs from actual stage checkout")
        scopes = {}
        for prefix_name, fresh in (("qualification", False), ("fresh", True)):
            run_id, attempt = request[prefix_name + "_run"], request[prefix_name + "_attempt"]
            captured_run = strict_json((root / ("result/" + prefix_name + "-run.json")).read_bytes())
            captured_jobs = strict_json((root / ("result/" + prefix_name + "-jobs.json")).read_bytes())["jobs"]
            captured = original.validate_run(captured_run, captured_jobs, APPLICATION_SOURCE, run_id, attempt, fresh)
            actual_run = client.json(prefix + "/actions/runs/" + str(run_id))
            actual_jobs = pages(client, prefix + "/actions/runs/" + str(run_id) + "/attempts/" + str(attempt) + "/jobs", "jobs")
            actual = original.validate_run(actual_run, actual_jobs, APPLICATION_SOURCE, run_id, attempt, fresh)
            require(captured_run["conclusion"] == actual_run["conclusion"] == "success" and
                    captured == actual and {j["id"] for j in captured_jobs} == {j["id"] for j in actual_jobs},
                    "Whole original preflight success is absent or changed")
            require(all(j.get("head_sha") == APPLICATION_SOURCE and j.get("run_attempt") == attempt for j in actual_jobs),
                    "Original prerequisite job source/attempt differs")
            require(strict_json((root / ("result/" + prefix_name + "-scope.json")).read_bytes()) == captured,
                    "Original preflight adjudication changed")
            scopes[prefix_name] = {"run": actual_run, "jobs": actual_jobs, "scope": actual}
        stage = strict_json((root / "result/stage.json").read_bytes())
        payload = strict_json((root / "result/publication-tree.json").read_bytes())
        require(stage.get("fresh_preflight") == scopes["fresh"]["scope"] and
                stage.get("selected_application_scope") == scopes["qualification"]["scope"],
                "Stage preflight scope changed")
        for recorded in (strict_json((root / "result/initial-lease.json").read_bytes()),
                         strict_json((root / "result/pre-upload-lease.json").read_bytes()),
                         stage.get("post_upload_lease", {})):
            require(recorded.get("pr_head") == APPLICATION_SOURCE and recorded.get("draft") is True and
                    recorded.get("ref", {}).get("ref") == "refs/heads/" + original.BRANCH and
                    recorded["ref"].get("object", {}).get("sha") == APPLICATION_SOURCE,
                    "Original stage lease receipt changed")
        prepared = {p: {"receipt": strict_json((root / ("prepared-" + p + "/preparation-receipt.json")).read_bytes()),
                        **{k: (root / ("prepared-" + p + "/" + k + "-" + p + ".json")).read_bytes()
                           for k in ("backend", "native")}} for p in ("linux", "windows")}
        entries, manifests = validate_payload(payload, stage, prepared, request)
        report.update(original_artifact=artifact, archive_sha256=sha(raw_zip.read_bytes()),
                      downloads=downloaded, preflights=scopes, staged_payload_sha256=sha((root / "result/publication-tree.json").read_bytes()))
        # Temporary source overlay is confined to the exact original eight paths.
        for relative, raw in entries.items():
            destination = candidate / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            destination.write_bytes(raw)
        application_guard(candidate)
        report["before_lfs_lease"] = original.lease(request)
        lfs = []
        with tempfile.TemporaryDirectory(prefix="publication-lfs-") as temporary:
            askpass = Path(temporary) / "askpass.sh"
            askpass.write_text('#!/bin/sh\ncase "$1" in *Username*) printf "%s\\n" x-access-token ;; *Password*) printf "%s\\n" "$GH_TOKEN" ;; *) exit 1 ;; esac\n')
            askpass.chmod(0o700)
            env = dict(os.environ, GIT_ASKPASS=str(askpass), GIT_TERMINAL_PROMPT="0")
            for key in tuple(env):
                if key.startswith(("GIT_TRACE", "GIT_CURL_VERBOSE")) or key == "GIT_LFS_SKIP_SMUDGE":
                    env.pop(key)
            for (platform, kind), manifest in manifests.items():
                relative = RUNTIMES[kind][platform]
                command = ["git", "-C", str(candidate), "-c", "credential.helper=", "-c",
                           "lfs.skipdownloaderrors=false", "lfs", "smudge", "--", relative]
                # The isolated Linux runner is owned by the outer original
                # campaign supervisor. No application or native code executes.
                result = subprocess.run(command, input=entries[relative], stdout=subprocess.PIPE,
                                        stderr=subprocess.PIPE, timeout=300, env=env)
                require(result.returncode == 0 and len(result.stdout) == manifest["size"] and
                        sha(result.stdout) == manifest["sha256"], "Remote LFS object does not match original stage")
                (candidate / relative).write_bytes(result.stdout)
                lfs.append({"platform": platform, "kind": kind, "bytes": len(result.stdout), "sha256": sha(result.stdout),
                            "stderr_sha256": sha(result.stderr), "remote_object_verified": True})
        report["lfs_objects"] = lfs
        readers = {}
        for platform in ("linux", "windows"):
            for kind in ("backend", "native"):
                result_path = out / ("original-" + platform + "-" + kind + ".json")
                owner = out / ("original-" + platform + "-" + kind + "-owner.json")
                command = [sys.executable, "-B", str(ROOT / OWN[0]), "verify-one",
                    "--candidate", str(candidate), "--platform", platform, "--kind", kind,
                    "--output", str(result_path)]
                started = time.monotonic()
                # Keep synchronous metadata children in the enclosing original
                # Linux process group; a nested detached group would escape it.
                completed = subprocess.run(command, cwd=candidate, timeout=300,
                    stdout=subprocess.PIPE, stderr=subprocess.PIPE)
                write(owner, {"command": command, "returncode": completed.returncode,
                    "elapsed_seconds": time.monotonic() - started, "timeout_seconds": 300,
                    "stdout_sha256": sha(completed.stdout), "stderr_sha256": sha(completed.stderr),
                    "synchronous_wait_completed": True, "ownership": "enclosing original Linux process group"})
                require(completed.returncode == 0, "Original provenance reader failed")
                readers[platform + "-" + kind] = strict_json(result_path.read_bytes())
        report["original_readers"] = readers
        # Write raw pointer/provenance blobs through a private index. Binary LFS
        # contents are never placed in the Git tree or sent to the blob API.
        budget = Deadline(180)
        with tempfile.TemporaryDirectory(prefix="publication-index-") as temporary:
            env = dict(os.environ, GIT_INDEX_FILE=str(Path(temporary) / "index"))
            git(candidate, budget, "read-tree", APPLICATION_SOURCE, env=env)
            rows = []
            for path in sorted(entries):
                raw = entries[path]
                oid = git(candidate, budget, "hash-object", "-w", "--stdin", data=raw).decode().strip()
                require(oid == blob_oid(raw), "Local Git blob identity differs")
                git(candidate, budget, "update-index", "--add", "--cacheinfo", "100644," + oid + "," + path, env=env)
                rows.append({"path": path, "mode": "100644", "type": "blob", "sha": oid, "bytes": len(raw), "sha256": sha(raw)})
            expected_tree = git(candidate, budget, "write-tree", env=env).decode().strip()
        require(SHA1.fullmatch(expected_tree), "Computed publication tree is absent")
        report.update(tree_elements=rows, expected_tree=expected_tree)
        report["prewrite_lease"] = original.lease(request)
        require(observer_guard(args.expected_source) == observer, "Observer source changed")
        application_guard(candidate)
        ownership = _LinuxGroup()
        ownership.pid = os.getpgrp()
        require(ownership.active() == [os.getpid()], "Metadata descendants remain before immutable writes")
        write(out / "readback.json", report)
        writer = ImmutableWriter(token, out / "immutable-writes")
        for row in rows:
            writer.post("git/blobs", {"encoding": "utf-8", "content": entries[row["path"]].decode("utf-8")}, row["sha"])
        writer.post("git/trees", {"base_tree": APPLICATION_TREE,
            "tree": [{k: row[k] for k in ("path", "mode", "type", "sha")} for row in rows]}, expected_tree)
        report["final_lease"] = original.lease(request)
        report.update(status="passed", immutable_posts=writer.count,
                      scope="Authenticated preparation only; parent must independently read blobs/tree and perform any separately authorized eight-path commit.")
        write(out / "readback.json", report)
        print("IMMUTABLE_PUBLICATION_READBACK " + json.dumps({key: report[key] for key in
              ("status", "request", "stage_run", "stage_attempt", "stage_source", "artifact_id",
               "archive_sha256", "staged_payload_sha256", "tree_elements", "expected_tree",
               "commit_created", "ref_mutated", "admission")}, sort_keys=True))
        return 0
    except BaseException as error:
        report.update(status="failed", error_type=type(error).__name__)
        write(out / "readback.json", report)
        raise


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("supervise", "readback", "verify-one"))
    parser.add_argument("--candidate", type=Path, required=True)
    parser.add_argument("--relay", type=Path)
    parser.add_argument("--expected-source")
    parser.add_argument("--stage-source")
    parser.add_argument("--stage-run", type=int)
    parser.add_argument("--stage-attempt", type=int)
    parser.add_argument("--artifact-id", type=int)
    parser.add_argument("--platform", choices=("linux", "windows"))
    parser.add_argument("--kind", choices=("backend", "native"))
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.mode == "verify-one":
        verify_one(args.candidate.resolve(), args.platform, args.kind, args.output.resolve())
        return 0
    if args.mode == "supervise":
        sys.path.insert(0, str(args.candidate.resolve() / "tools/ci"))
        from bounded_campaign_process import run_campaign
        command = [sys.executable, "-B", str(ROOT / OWN[0]), "readback", *sys.argv[2:]]
        owner_path = args.output.resolve().with_name(args.output.name + "-outer-owner.json")
        owner_path.parent.mkdir(parents=True, exist_ok=True)
        result = run_campaign(command, cwd=ROOT, timeout=4800, record_path=owner_path)
        require(result.returncode == 0, "Publication readback failed")
        owner = strict_json(owner_path.read_bytes())
        require(owner.get("retired") is True and owner.get("status") == "retired" and
                owner.get("returncode") == 0 and owner.get("timed_out") is False and
                not owner.get("parent_left_descendants") and not owner.get("original_error") and
                not owner.get("retirement_error"), "Readback process did not retire")
        return 0
    return readback(args)


if __name__ == "__main__":
    raise SystemExit(main())
