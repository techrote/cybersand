#!/usr/bin/env python3
"""Execute original source-leased workflows or stage verified LFS objects.

This auxiliary branch never edits the principal ref, promotes a PR, or changes
an original oracle. Runtime preparation uses the target checkout's unchanged
publication reader. The complete fresh preflight must pass. The selected
application qualification remains distinct from an authenticated prelaunch
rejection of its non-fresh native producer by the fresh-only portable reader.
A separate, reviewed
eight-path Git commit and original committed-checkout qualification still follow.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys
import tempfile
import time
import zipfile

REPOSITORY = "techrote/cybersand"
BRANCH = "integration/cumulative-foundation-performance-closure-002"
RELAY_BRANCH = "codex/admission-003-exact-source-relay"
WORKFLOW = ".github/workflows/cumulative-runtime-delivery-001.yml"
SELECTION = "tools/cumulative_mechanical/runtime-selection.json"
PHASES = {"candidate", "selection", "published", "full-history", "stage-lfs", "native-science", "fresh-runtime", "wave-checkout", "column-proof", "derived-state", "candidate-spill", "scoped", "palette-backend", "gentek2048", "desktop-packet"}
SCIENTIFIC_WORKFLOWS = ("wave-flow.yml", "simulation-derived-state.yml")
REQUIRED_JOBS = {"linux", "windows", "windows-original-retained-water", "windows-evaluator",
    "windows-independent-archive-review", "windows-independent-registry", "windows-cold-portable-readback"}
NATIVE_JOBS = {"native-build (linux)", "native-build (windows)"}
PORTABLE_JOB = "windows-cold-portable-readback"
PORTABLE_SOURCE_REJECTION = "ValueError: Native build must match the delivered source and tree"
MAX_REJECTION_ARCHIVE = 2 * 1024 * 1024


def require(value, message):
    if not value:
        raise ValueError(message)


def strict_payload(raw):
    def pairs(rows):
        result = {}
        for key, value in rows:
            require(key not in result, "Duplicate JSON key")
            result[key] = value
        return result
    return json.loads(raw, object_pairs_hook=pairs,
        parse_constant=lambda value: (_ for _ in ()).throw(ValueError("Nonfinite JSON")))


def strict_json(path):
    return strict_payload(Path(path).read_text())


def validate_request(value):
    base = {"schema", "repository", "branch", "source", "tree", "phase"}
    extra = {"qualification_run", "qualification_attempt", "fresh_run", "fresh_attempt"}
    require(isinstance(value, dict) and value.get("phase") in PHASES, "Unknown relay phase")
    require(set(value) == base | (extra if value["phase"] == "stage-lfs" else set()), "Unexpected request fields")
    require(value["schema"] == "cybersand.admission003.exact-source-request.v1"
        and value["repository"] == REPOSITORY and value["branch"] == BRANCH, "Request route differs")
    require(all(isinstance(value[k], str) and re.fullmatch(r"[0-9a-f]{40}", value[k])
                for k in ("source", "tree")), "Full source and tree required")
    if value["phase"] == "stage-lfs":
        require(all(type(value[k]) is int and value[k] > 0 for k in extra), "Exact positive run/attempt required")
        require(value["qualification_run"] != value["fresh_run"], "Fresh production and selection qualification are distinct")
    return value


def write(path, value):
    Path(path).write_text(json.dumps(value, indent=2, sort_keys=True) + "\n")


def call(command, *, cwd=None, env=None, data=None, timeout=120):
    process = subprocess.run(command, cwd=cwd, env=env, input=data,
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=timeout)
    require(process.returncode == 0, "Command failed: " + " ".join(map(str, command[:3])) + "; "
        + process.stderr.decode(errors="replace")[-1500:])
    return process.stdout


def git(root, *args):
    return call(["git", "-C", str(root), *args]).decode().strip()


def api(endpoint):
    return json.loads(call(["gh", "api", "repos/" + REPOSITORY + "/" + endpoint]))


def pages(endpoint, key, api_read=None):
    read = api if api_read is None else api_read
    result, total = [], None
    for number in range(1, 31):
        page = read(endpoint + ("&" if "?" in endpoint else "?") + f"per_page=100&page={number}")
        require(total is None or total == page["total_count"], "API inventory moved; no write permitted")
        total = page["total_count"]
        result.extend(page[key])
        if len(page[key]) < 100:
            break
    require(len(result) == total, "Incomplete API inventory")
    require(len({row["id"] for row in result}) == len(result), "Duplicate API identity")
    return result


def lease(request, api_read=None):
    read = api if api_read is None else api_read
    pr, ref = read("pulls/966"), read("git/ref/heads/" + BRANCH)
    require(pr.get("number") == 966 and pr.get("state") == "open" and pr.get("draft") is True
        and pr.get("merged") is False and pr.get("head", {}).get("sha") == request["source"]
        and pr.get("head", {}).get("ref") == BRANCH, "Principal Draft source lease changed")
    require(ref.get("ref") == "refs/heads/" + BRANCH
        and ref.get("object", {}).get("sha") == request["source"], "Principal ref lease changed")
    return {"pr_head": pr["head"]["sha"], "draft": pr["draft"], "ref": ref}


def validate_run(run, jobs, source, run_id, attempt, fresh):
    require(run.get("id") == run_id and run.get("run_attempt") == attempt
        and run.get("head_sha") == source and run.get("head_branch") == BRANCH
        and run.get("path", "").split("@", 1)[0] == WORKFLOW
        and run.get("status") == "completed"
        and run.get("conclusion") in ({"success"} if fresh else {"success", "failure"}),
        "Required complete preflight source/run/attempt differs or is not eligible")
    # This is only a candidate for a separately authenticated narrow rejection.
    # It is NEVER changed into overall success, and cannot authorize a write
    # until its actual original artifact plus selected/fresh native join pass.
    selection_rejection = not fresh and run["conclusion"] == "failure"
    names = [row["name"] for row in jobs]
    require(len(set(names)) == len(names) and REQUIRED_JOBS <= set(names), "Missing/duplicate original preflight job")
    require(set(names) <= REQUIRED_JOBS | NATIVE_JOBS | {"native-build"}, "Unknown preflight population; review first")
    for row in jobs:
        native = row["name"] in NATIVE_JOBS | {"native-build"}
        expected = "success" if fresh or not native else "skipped"
        if selection_rejection and row["name"] == PORTABLE_JOB:
            expected = "failure"
        require(row.get("status") == "completed" and row.get("conclusion") == expected,
                "Original job failed, skipped unexpectedly, or has contradictory terminal state: " + row["name"])
        require(row.get("run_id") == run_id, "Foreign prerequisite job")
    if fresh:
        require(NATIVE_JOBS <= set(names) and "native-build" not in names, "Both actual fresh native producers required")
    else:
        skipped_native = set(names) & (NATIVE_JOBS | {"native-build"})
        require(run.get("event") == "workflow_dispatch"
            and (skipped_native == {"native-build"} or skipped_native == NATIVE_JOBS),
                "Committed selection requires the complete original skipped native population")
    return {"run_id": run_id, "attempt": attempt, "source": source,
        "literal_run_conclusion": run["conclusion"], "overall_preflight_success": run["conclusion"] == "success",
        "selection_portable_prelaunch_receipt_required": selection_rejection,
        "scope": "Complete fresh preflight" if fresh else "Selected application/publication inputs; no fresh-native or cold acceptance inherited"}


def complete_run(request, prefix, fresh, result):
    run_id, attempt = request[prefix + "_run"], request[prefix + "_attempt"]
    run = api(f"actions/runs/{run_id}")
    # Retain the literal response before rejecting a failed, stale or internally
    # contradictory prerequisite. A rejected run must remain visible evidence.
    write(result / (prefix + "-run.json"), run)
    jobs = pages(f"actions/runs/{run_id}/attempts/{attempt}/jobs", "jobs")
    write(result / (prefix + "-jobs.json"), {"total_count": len(jobs), "jobs": jobs})
    adjudication = validate_run(run, jobs, request["source"], run_id, attempt, fresh)
    write(result / (prefix + "-scope.json"), adjudication)
    artifacts = pages(f"actions/runs/{run_id}/artifacts", "artifacts")
    write(result / (prefix + "-artifacts.json"), {"total_count": len(artifacts), "artifacts": artifacts})
    return artifacts, adjudication


def verify_selection_rejection(archive_path, metadata, request):
    """Authenticate exactly one no-launch source rejection, never a failed launch.

    Original runtime_publication.prepare accepts complete selected application
    evidence with exact compiled/build-input reuse. The unchanged portable
    verifier additionally requires a native producer at the delivered commit.
    Its failed selected archive supplies ZERO portable samples; the independently
    successful whole fresh preflight supplies that separate required evidence.
    """
    require(type(metadata.get("id")) is int and metadata["id"] > 0
        and type(metadata.get("size_in_bytes")) is int and 0 < metadata["size_in_bytes"] <= MAX_REJECTION_ARCHIVE
        and metadata.get("name") == f"foundation-cold-portable-{request['qualification_run']}-{request['qualification_attempt']}"
        and metadata.get("workflow_run", {}).get("head_sha") == request["source"]
        and metadata.get("workflow_run", {}).get("id") == request["qualification_run"]
        and metadata.get("expired") is False, "Portable rejection artifact identity/capacity differs")
    expected_url = f"https://api.github.com/repos/{REPOSITORY}/actions/artifacts/{metadata['id']}"
    require(metadata.get("url") == expected_url and metadata.get("archive_download_url") == expected_url + "/zip"
        and re.fullmatch(r"sha256:[0-9a-f]{64}", metadata.get("digest", "")),
        "Portable rejection API repository or digest differs")
    archive_path = Path(archive_path)
    with archive_path.open("rb") as stream:
        raw = stream.read(MAX_REJECTION_ARCHIVE + 1)
    require(len(raw) == metadata["size_in_bytes"] and hashlib.sha256(raw).hexdigest() == metadata["digest"][7:],
            "Portable rejection archive custody differs")
    delivery_name = "download/CyberSand-Cumulative-Production-Admission-Recovery-002-Windows-" + request["source"] + ".json"
    expected = {"review/portable-readback.json", delivery_name}
    # Interpret the same bounded immutable byte snapshot that was hashed.
    with zipfile.ZipFile(io.BytesIO(raw)) as archive:
        rows = archive.infolist()
        require(len(rows) == 2 and {row.filename for row in rows} == expected
            and sum(row.file_size for row in rows) <= 1024 * 1024
            and all(((row.external_attr >> 16) & 0o170000) != 0o120000 for row in rows),
            "Portable rejection artifact population differs or exceeds capacity")
        require(archive.testzip() is None, "Portable rejection artifact CRC failed")
        receipt_raw = archive.read("review/portable-readback.json")
        delivery_raw = archive.read(delivery_name)
    receipt, delivery = strict_payload(receipt_raw), strict_payload(delivery_raw)
    require(set(receipt) == {"schema", "ok", "complete", "paths", "expected_source", "owner_physical_acceptance",
        "disposition", "cold_deadline_seconds", "scope", "error"}, "Portable rejection receipt fields differ")
    require(receipt["schema"] == "cybersand.foundation.qualified-portable-cold-readback.v1"
        and receipt["expected_source"] == request["source"] and receipt["ok"] is False
        and receipt["complete"] is False and receipt["paths"] == []
        and receipt["owner_physical_acceptance"] is False and receipt["disposition"] == "Draft/HOLD"
        and type(receipt["cold_deadline_seconds"]) is int and receipt["cold_deadline_seconds"] == 90
        and receipt["error"] == PORTABLE_SOURCE_REJECTION,
        "Selected portable failure is not the exact retained prelaunch native source rejection")
    require(delivery.get("schema") == "cybersand.rapier-production.evaluator-delivery.v1"
        and delivery.get("source") == request["source"] and delivery.get("tree") == request["tree"]
        and delivery.get("ok") is True and delivery.get("owner_physical_acceptance") is False
        and delivery.get("disposition") == "Draft/HOLD"
        and type(delivery.get("bytes")) is int and delivery["bytes"] > 0
        and re.fullmatch(r"[0-9a-f]{64}", delivery.get("sha256", ""))
        and delivery.get("zip") == Path(delivery_name).stem + ".zip",
        "Selected rejected delivery identity differs")
    return {"literal_status": "failure", "portable_samples": 0,
        "artifact": metadata, "receipt": receipt, "receipt_sha256": hashlib.sha256(receipt_raw).hexdigest(),
        "delivery_sha256": hashlib.sha256(delivery_raw).hexdigest(), "rejected_archive_sha256": delivery["sha256"],
        "scope": "Retained prelaunch source rejection only; this selected archive is not fresh-source cold acceptance"}


def verify_native_join(fresh_identity, selected_manifest, request, platform, rejected_portable=None):
    """Join actual verified bytes while retaining both original source identities."""
    fresh = fresh_identity["manifest"]
    require(fresh.get("source_commit") == request["source"] and fresh.get("source_tree") == request["tree"],
            "Fresh native producer is not this exact source")
    require(fresh_identity["runtime_sha256"] == selected_manifest["sha256"]
        and fresh_identity["runtime_size"] == selected_manifest["size"],
        "Fresh exact-source native bytes differ from selected application runtime")
    if platform == "windows" and rejected_portable is not None:
        require(selected_manifest["source_commit"] != request["source"] or selected_manifest["source_tree"] != request["tree"],
                "Selected native is fresh; the asserted prelaunch source rejection is inconsistent")
        rejected_portable["selected_native_source"] = selected_manifest["source_commit"]
        rejected_portable["selected_native_tree"] = selected_manifest["source_tree"]
        rejected_portable["fresh_native_sha256"] = fresh_identity["runtime_sha256"]


def choose(artifacts, name, request, run_id):
    rows = [row for row in artifacts if row["name"] == name]
    require(len(rows) == 1 and rows[0].get("expired") is False, "Required original artifact absent/ambiguous/expired")
    row = rows[0]
    require(row.get("workflow_run", {}).get("head_sha") == request["source"]
        and row.get("workflow_run", {}).get("id") == run_id
        and re.fullmatch(r"sha256:[0-9a-f]{64}", row.get("digest", ""))
        and type(row.get("size_in_bytes")) is int and row["size_in_bytes"] > 0,
        "Original API artifact source/digest/size absent")
    return row


def download(metadata, directory):
    target = directory / (str(metadata["id"]) + ".zip")
    with target.open("xb") as stream:
        process = subprocess.run(["gh", "api", f"repos/{REPOSITORY}/actions/artifacts/{metadata['id']}/zip"],
            stdout=stream, stderr=subprocess.PIPE, timeout=600)
    require(process.returncode == 0, "Original artifact download failed")
    with target.open("rb") as stream:
        observed = hashlib.file_digest(stream, "sha256").hexdigest()
    require(target.stat().st_size == metadata["size_in_bytes"] and observed == metadata["digest"][7:],
            "Original artifact bytes differ from API custody")
    return target


def stage(request, root, output):
    result = output / "result"; result.mkdir()
    write(result / "request.json", request)
    write(result / "initial-lease.json", lease(request))
    q_artifacts, q_scope = complete_run(request, "qualification", False, result)
    f_artifacts, f_scope = complete_run(request, "fresh", True, result)
    sys.path.insert(0, str(root / "tools/rapier_production"))
    publication = importlib.import_module("runtime_publication")
    native = importlib.import_module("native_runtime")
    require(publication.publication_frontier(root, request["source"])["tree"] == request["tree"], "Application frontier changed")
    entries, objects, proofs = [], {}, {}
    rejected_portable = None
    with tempfile.TemporaryDirectory(prefix="admission003-lfs-") as temporary:
        temporary = Path(temporary)
        if q_scope["selection_portable_prelaunch_receipt_required"]:
            name = f"foundation-cold-portable-{request['qualification_run']}-{request['qualification_attempt']}"
            metadata = choose(q_artifacts, name, request, request["qualification_run"])
            require(metadata["size_in_bytes"] <= MAX_REJECTION_ARCHIVE, "Portable rejection artifact exceeds bounded capacity")
            rejected_portable = verify_selection_rejection(download(metadata, temporary), metadata, request)
            write(result / "selected-portable-rejection.json", rejected_portable)
        for platform in ("linux", "windows"):
            name = f"rapier-production-application-{platform}-{request['qualification_run']}-{request['qualification_attempt']}"
            metadata = choose(q_artifacts, name, request, request["qualification_run"])
            archive = download(metadata, temporary)
            prepared = output / ("prepared-" + platform)
            publication.prepare(root, archive, metadata, platform, prepared, selection_path=SELECTION)
            outer = publication.OriginalArchive(archive)
            acquired = outer.json("candidates/artifact-custody.json")
            fresh_name = f"cumulative-runtime-native-{platform}-{request['fresh_run']}-{request['fresh_attempt']}"
            fresh_meta = choose(f_artifacts, fresh_name, request, request["fresh_run"])
            publication.original_archive(fresh_meta, request["source"])
            fresh_archive = publication.OriginalArchive(download(fresh_meta, temporary))
            fresh_manifest = fresh_archive.json("native-candidate.json")
            require(fresh_manifest.get("source_commit") == request["source"]
                and fresh_manifest.get("source_tree") == request["tree"], "Fresh native producer is not this exact source")
            fresh_root = temporary / ("fresh-" + platform); fresh_root.mkdir()
            for name in ("native-candidate.json", fresh_manifest["artifact"]):
                require(PurePosixPath(name).name == name, "Fresh runtime member is not flat")
                (fresh_root / name).write_bytes(fresh_archive.read(name))
            fresh_identity = native.verify(root, fresh_root / "native-candidate.json", platform)
            for kind in ("backend", "native"):
                manifest_path = prepared / (kind + "-" + platform + ".json")
                manifest = publication.payload(manifest_path.read_bytes())
                row = acquired["archives"][kind]
                inner = publication.OriginalArchive(__import__("io").BytesIO(outer.read("candidates/" + row["zip"])))
                member = str(PurePosixPath(manifest["build_custody"]["original_manifest_member"]).parent
                    / Path(publication.RUNTIMES[kind][platform]).name)
                binary = inner.read(member)
                digest = hashlib.sha256(binary).hexdigest()
                require(digest == manifest["sha256"] and len(binary) == manifest["size"], "Prepared runtime bytes differ")
                if kind == "native":
                    verify_native_join(fresh_identity, manifest, request, platform, rejected_portable)
                relative = publication.RUNTIMES[kind][platform]
                pointer = f"version https://git-lfs.github.com/spec/v1\noid sha256:{digest}\nsize {len(binary)}\n"
                require(call(["git", "lfs", "clean", "--", relative], cwd=root, data=binary).decode() == pointer,
                        "Git LFS content-addressing did not retain the exact original bytes")
                objects[digest] = len(binary)
                entries.append({"path": relative, "mode": "100644", "type": "blob", "content": pointer})
                entries.append({"path": publication.PROVENANCE[kind][platform], "mode": "100644", "type": "blob",
                                "content": manifest_path.read_text()})
            proofs[platform] = {"application_artifact": metadata, "fresh_native_artifact": fresh_meta,
                "fresh_native_source": request["source"], "fresh_native_sha256": fresh_identity["runtime_sha256"]}
        if rejected_portable is not None:
            require("selected_native_source" in rejected_portable, "Selected Windows native rejection was not joined")
            write(result / "selected-portable-rejection.json", rejected_portable)
        require({entry["path"] for entry in entries} == set(publication.PUBLICATION_FILES)
            and len(entries) == 8, "Prepared publication escaped the original eight paths")
        require(publication.publication_frontier(root, request["source"])["tree"] == request["tree"], "Source changed before upload")
        write(result / "pre-upload-lease.json", lease(request))
        receipt = {"schema": "cybersand.admission003.lfs-stage.v1", "source": request["source"], "tree": request["tree"],
            "status": "upload_attempted; outcome not yet known", "objects": objects, "proofs": proofs,
            "fresh_preflight": f_scope, "selected_application_scope": q_scope,
            "selected_portable_failure": rejected_portable,
            "publication_performed": False, "ref_mutation_performed": False, "disposition": "Experimental / Draft / HOLD"}
        write(result / "stage.json", receipt)
        askpass = temporary / "askpass.sh"
        askpass.write_text('#!/bin/sh\ncase "$1" in *Username*) printf "%s\\n" x-access-token ;; *Password*) printf "%s\\n" "$GH_TOKEN" ;; *) exit 1 ;; esac\n')
        askpass.chmod(0o700)
        environment = dict(os.environ, GIT_ASKPASS=str(askpass), GIT_TERMINAL_PROMPT="0")
        for key in tuple(environment):
            if key.startswith(("GIT_TRACE", "GIT_CURL_VERBOSE")):
                environment.pop(key)
        call(["git", "-c", "credential.helper=", "lfs", "push", "--object-id", "origin", *sorted(objects)],
             cwd=root, env=environment, timeout=1200)
        receipt["status"] = "objects_uploaded; principal publication and remote checkout acceptance pending"
        receipt["post_upload_lease"] = lease(request)
        write(result / "stage.json", receipt)
        write(result / "publication-tree.json", {"repository_full_name": REPOSITORY,
            "base_tree_sha": request["tree"], "expected_parent": request["source"], "tree_elements": entries})


def dispatch_scientific(request, root, output):
    """Dispatch only the two existing manual scientific workflows, once each.

    Their actual run heads remain the requested principal source. The separate
    spill jobs belong to the relay run and record their actual D/E checkouts.
    No target workflow, publication rule or original qualification is changed.
    """
    import yaml
    require(request["phase"] in {"native-science", "wave-checkout"}, "Scientific dispatch is not requested")
    wave_only = request["phase"] == "wave-checkout"
    require(not git(root, "status", "--porcelain", "--untracked-files=all"),
            "Scientific checkout must be pristine")
    receipt = {"schema": "cybersand.admission003.scientific-dispatch.v1", "source": request["source"],
        "tree": request["tree"], "rows": [], "disposition": "Experimental / Draft / HOLD",
        "qualification_claimed": False, "scope": ("One unchanged original Wave workflow; all original jobs and failures remain independent"
            if wave_only else "Two unchanged original manual workflows; actual outcomes are independent")}
    path = output / "scientific-dispatch.json"
    write(path, receipt)
    for workflow in (("wave-flow.yml",) if wave_only else SCIENTIFIC_WORKFLOWS):
        relative = ".github/workflows/" + workflow
        raw = (root / relative).read_bytes()
        require(raw == call(["git", "show", request["source"] + ":" + relative], cwd=root),
                "Original scientific workflow differs from requested source")
        parsed = yaml.load(raw, Loader=yaml.BaseLoader)
        require("workflow_dispatch" in parsed.get("on", {}), "Original workflow has no manual route")
        before = api("actions/workflows/" + workflow + "/runs?event=workflow_dispatch&branch=" + BRANCH + "&per_page=100")
        if wave_only:
            before["workflow_runs"] = pages("actions/workflows/" + workflow + "/runs?event=workflow_dispatch&branch=" + BRANCH, "workflow_runs")
            write(output / "wave-prior-runs.json", before["workflow_runs"])
            require(not any(run.get("head_sha") == request["source"] for run in before["workflow_runs"]),
                    "An original Wave dispatch already exists at this source; inspect it without retrying")
        prior = [row["id"] for row in before.get("workflow_runs", [])]
        row = {"workflow": workflow, "workflow_sha256": hashlib.sha256(raw).hexdigest(),
            "prior_run_ids": prior, "lease": lease(request),
            "status": "dispatch_attempted; outcome not yet known; never retry blindly", "new_run_ids": []}
        receipt["rows"].append(row); write(path, receipt)
        # The write boundary is recorded before the command. A timeout or
        # ambiguous result ends this request without issuing a second write.
        response = call(["gh", "workflow", "run", workflow, "--repo", REPOSITORY, "--ref", BRANCH], timeout=120)
        row.update(status="dispatch_accepted; qualification pending", response=response.decode())
        write(path, receipt)
        after = api("actions/workflows/" + workflow + "/runs?event=workflow_dispatch&branch=" + BRANCH + "&per_page=100")
        matches = [run for run in after.get("workflow_runs", []) if run.get("id") not in prior
            and run.get("head_sha") == request["source"] and run.get("head_branch") == BRANCH
            and run.get("event") == "workflow_dispatch" and run.get("path", "").split("@", 1)[0] == relative]
        require(len(matches) <= 1, "Ambiguous scientific dispatch; inspect actual runs without retrying")
        row["new_run_ids"] = [run["id"] for run in matches]
        row["post_dispatch_lease"] = lease(request)
        write(path, receipt)
    receipt["complete_dispatch"] = True
    write(path, receipt)


def dispatch_fresh_runtime(request, root, output):
    """Dispatch only the unchanged original nine-job fresh preflight once."""
    import yaml
    require(request["phase"] == "fresh-runtime", "Fresh-only runtime dispatch is not requested")
    require(not git(root, "status", "--porcelain", "--untracked-files=all"),
            "Fresh-runtime checkout must be pristine")
    relative = WORKFLOW
    workflow = Path(relative).name
    raw = (root / relative).read_bytes()
    require(raw == call(["git", "show", request["source"] + ":" + relative], cwd=root),
            "Original runtime workflow differs from requested source")
    parsed = yaml.load(raw, Loader=yaml.BaseLoader)
    manual = parsed.get("on", {}).get("workflow_dispatch", {})
    parameter = manual.get("inputs", {}).get("use_committed_selection", {}) if isinstance(manual, dict) else {}
    require(parameter.get("type") == "boolean" and parameter.get("default") == "false",
            "Original explicit fresh runtime input is unavailable")
    before = api("actions/workflows/" + workflow + "/runs?event=workflow_dispatch&branch=" + BRANCH + "&per_page=100")
    prior = [run["id"] for run in before.get("workflow_runs", [])]
    receipt = {"schema": "cybersand.admission003.fresh-runtime-dispatch.v1", "source": request["source"],
        "tree": request["tree"], "workflow": workflow, "workflow_sha256": hashlib.sha256(raw).hexdigest(),
        "inputs": {"use_committed_selection": "false"}, "prior_run_ids": prior, "lease": lease(request),
        "status": "dispatch_attempted; outcome not yet known; never retry blindly", "new_run_ids": [],
        "qualification_claimed": False, "runtime_publication_performed": False,
        "scope": "Original nine-job fresh same-source delivery only; selection remains its existing separate original phase"}
    path = output / "fresh-runtime-dispatch.json"
    write(path, receipt)
    command = ["gh", "workflow", "run", workflow, "--repo", REPOSITORY, "--ref", BRANCH,
               "--raw-field", "use_committed_selection=false"]
    response = call(command, timeout=120)
    receipt.update(status="dispatch_accepted; qualification pending", command=command, response=response.decode())
    write(path, receipt)
    after = api("actions/workflows/" + workflow + "/runs?event=workflow_dispatch&branch=" + BRANCH + "&per_page=100")
    matches = [run for run in after.get("workflow_runs", []) if run.get("id") not in prior
        and run.get("head_sha") == request["source"] and run.get("head_branch") == BRANCH
        and run.get("event") == "workflow_dispatch" and run.get("path", "").split("@", 1)[0] == relative]
    require(len(matches) <= 1, "Ambiguous fresh dispatch; inspect actual runs without retrying")
    receipt["new_run_ids"] = [run["id"] for run in matches]
    receipt["post_dispatch_lease"] = lease(request)
    receipt["complete_dispatch"] = True
    write(path, receipt)



# These are the unchanged source-owned workflows at the reviewed native
# candidate and its eight-path runtime publication child. A different workflow
# requires independent review, never a request-controlled command or input.
FIXED_SCIENTIFIC = {
    "palette-backend": ("palette-shader-qualification.yml",
        "20391f7b49095f62afd9b4f8495b5f366510af1d99bd2217260385b057e4949f"),
    "gentek2048": ("gentek2048-qualification.yml",
        "48d044b3b5ce575897ee577bae77647f2858bfd02cb7837814eccba6132d1c91"),
    "desktop-packet": ("play-desktop-packet.yml",
        "2a89936d2f960a7cd4a2e2549853a4ac70e85fa7fadd5722b33a51e8a9f40fba"),
    "scoped": ("admission-003-completion-002.yml",
        "04b4a556fb45232c09a2014e55ae47877e946f38a8a3ead4a348a0d9b154c6f3"),
    "column-proof": ("admission-003-wave-column-qualification.yml",
        "506bdeb72c3b08e2ccde84058039cd27c4d8a3beb6b6637fd8f39568c98ad59a"),
    "derived-state": ("simulation-derived-state.yml",
        "d441d2b724fb1667bbc1b7c26d06a2b0ad802a2c5ef9276871ba40669bcd58b9"),
}


def fixed_scientific_inputs(phase, raw, source):
    import yaml
    require(phase in FIXED_SCIENTIFIC, "Fixed scientific dispatch is not requested")
    require(re.fullmatch(r"[0-9a-f]{40}", source), "Full expected source is required")
    require(hashlib.sha256(raw).hexdigest() == FIXED_SCIENTIFIC[phase][1],
            "Original fixed scientific workflow hash differs")
    parsed = yaml.load(raw, Loader=yaml.BaseLoader)
    require(isinstance(parsed, dict) and isinstance(parsed.get("on"), dict)
        and "workflow_dispatch" in parsed["on"], "Original scientific manual route is absent")
    manual = parsed["on"]["workflow_dispatch"]
    if phase in {"derived-state", "scoped", "palette-backend", "gentek2048", "desktop-packet"}:
        require(manual in (None, "", {}), "Original no-input workflow gained manual inputs")
        return {}
    require(isinstance(manual, dict) and set(manual) == {"inputs"}
        and isinstance(manual["inputs"], dict)
        and set(manual["inputs"]) == {"expected_source"},
        "Original exact-column manual input population differs")
    parameter = manual["inputs"]["expected_source"]
    require(isinstance(parameter, dict) and parameter.get("type") == "string"
        and parameter.get("required") == "true" and "default" not in parameter,
        "Original exact-column required source input differs")
    return {"expected_source": source}


def fixed_scientific_call(deadline, command, **kwargs):
    remaining = deadline - time.monotonic()
    require(remaining > 0, "Fixed scientific shared deadline expired before command")
    timeout = min(float(kwargs.pop("timeout", 120)), remaining)
    raw = call(command, timeout=timeout, **kwargs)
    require(time.monotonic() <= deadline, "Fixed scientific command completed after shared deadline")
    return raw


def validate_scientific_inventory(rows, workflow, workflow_id):
    require(type(workflow_id) is int and workflow_id > 0, "Original workflow ID is invalid")
    ids = []
    for row in rows:
        require(isinstance(row, dict) and type(row.get("id")) is int and row["id"] > 0
            and type(row.get("run_attempt")) is int and row["run_attempt"] > 0
            and row.get("workflow_id") == workflow_id and row.get("event") == "workflow_dispatch"
            and row.get("head_branch") == BRANCH
            and row.get("path", "").split("@", 1)[0] == ".github/workflows/" + workflow
            and isinstance(row.get("head_sha"), str)
            and re.fullmatch(r"[0-9a-f]{40}", row["head_sha"]),
            "Scientific prior-run identity or route differs")
        ids.append(row["id"])
    require(len(set(ids)) == len(ids), "Scientific prior-run identity is duplicated")
    return ids


def dispatch_fixed_scientific(request, root, output):
    """One frozen original dispatch, with two full inventories and exact leases."""
    validate_request(request)
    phase = request["phase"]
    require(phase in FIXED_SCIENTIFIC, "Fixed scientific dispatch is not requested")
    root, output = Path(root).resolve(strict=True), Path(output).resolve(strict=True)
    require(not output.is_relative_to(root), "Scientific relay evidence must remain outside tested source")
    deadline = time.monotonic() + 900
    workflow, expected_hash = FIXED_SCIENTIFIC[phase]
    relative = ".github/workflows/" + workflow
    path = output / "fixed-scientific-dispatch.json"
    receipt = {"schema": "cybersand.admission003.fixed-scientific-dispatch.v1",
        "source": request["source"], "tree": request["tree"], "phase": phase,
        "workflow": workflow, "workflow_sha256": expected_hash,
        "status": "preparing; no write attempted", "new_run_ids": [],
        "shared_deadline_seconds": 900, "qualification_claimed": False,
        "runtime_publication_performed": False, "disposition": "Experimental / Draft / HOLD"}
    write(path, receipt)
    def command(args, **kwargs):
        return fixed_scientific_call(deadline, args, **kwargs)
    def read(endpoint):
        return strict_payload(command(["gh", "api", "repos/" + REPOSITORY + "/" + endpoint]))
    def source_snapshot():
        require(command(["git", "-C", str(root), "rev-parse", "HEAD"]).decode().strip() == request["source"]
            and command(["git", "-C", str(root), "rev-parse", "HEAD^{tree}"]).decode().strip() == request["tree"],
            "Fixed scientific checkout identity differs")
        require(not command(["git", "-C", str(root), "status", "--porcelain", "--untracked-files=all"]).strip(),
                "Fixed scientific checkout is not pristine")
        raw = (root / relative).read_bytes()
        require(raw == command(["git", "show", request["source"] + ":" + relative], cwd=root),
                "Original fixed scientific workflow differs from requested source")
        return raw
    try:
        raw = source_snapshot()
        inputs = fixed_scientific_inputs(phase, raw, request["source"])
        receipt["inputs"] = inputs
        metadata = read("actions/workflows/" + workflow)
        require(metadata.get("path") == relative and metadata.get("state") == "active"
            and type(metadata.get("id")) is int and metadata["id"] > 0,
            "Original scientific workflow registration is unavailable")
        receipt["workflow_metadata"] = metadata
        endpoint = "actions/workflows/" + str(metadata["id"]) + "/runs?event=workflow_dispatch&branch=" + BRANCH
        first = pages(endpoint, "workflow_runs", api_read=read)
        receipt["prior_runs_first"] = first
        prior = validate_scientific_inventory(first, workflow, metadata["id"])
        write(path, receipt)
        require(not any(row["head_sha"] == request["source"] for row in first),
                "An original scientific dispatch already exists at this source; inspect without retrying")
        receipt["first_lease"] = lease(request, api_read=read)
        second = pages(endpoint, "workflow_runs", api_read=read)
        receipt["prior_runs_second"] = second
        second_ids = validate_scientific_inventory(second, workflow, metadata["id"])
        write(path, receipt)
        require(set(prior) == set(second_ids)
            and not any(row["head_sha"] == request["source"] for row in second),
            "Scientific inventory changed before write; no retry is permitted")
        require(source_snapshot() == raw, "Scientific source changed before write")
        receipt["write_lease"] = lease(request, api_read=read)
        argv = ["gh", "workflow", "run", workflow, "--repo", REPOSITORY, "--ref", BRANCH]
        for key, value in inputs.items():
            argv += ["--raw-field", key + "=" + value]
        receipt.update(command=argv,
            status="dispatch_attempted; outcome not yet known; never retry blindly")
        write(path, receipt)
        with path.open("rb") as stream:
            os.fsync(stream.fileno())
        response = command(argv, timeout=60)
        receipt.update(status="dispatch_accepted; qualification pending", response=response.decode())
        write(path, receipt)
        after = pages(endpoint, "workflow_runs", api_read=read)
        receipt["after_runs"] = after
        validate_scientific_inventory(after, workflow, metadata["id"])
        matches = [row for row in after if row["id"] not in prior and row["head_sha"] == request["source"]]
        require(len(matches) <= 1, "Ambiguous scientific dispatch; inspect without retrying")
        receipt["new_run_ids"] = [row["id"] for row in matches]
        receipt["post_dispatch_lease"] = lease(request, api_read=read)
        require(source_snapshot() == raw, "Scientific source changed after write")
        receipt["complete_dispatch"] = True
    except Exception as error:
        receipt["error"] = type(error).__name__ + ": " + str(error)
        raise
    finally:
        receipt["seconds"] = 900 - (deadline - time.monotonic())
        write(path, receipt)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("request", "dispatch", "stage-lfs"))
    parser.add_argument("--request", type=Path, required=True)
    parser.add_argument("--candidate", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.mode == "request" and not args.request.exists():
        with args.output.open("a") as stream: stream.write("phase=none\n")
        print("No exact request; no dispatch or LFS write is armed")
        return 0
    request = validate_request(strict_json(args.request))
    require(os.environ.get("GITHUB_REPOSITORY") == REPOSITORY
        and os.environ.get("GITHUB_REF") == "refs/heads/" + RELAY_BRANCH
        and os.environ.get("GITHUB_EVENT_NAME") == "push", "Auxiliary relay branch/event differs")
    if args.mode == "request":
        with args.output.open("a") as stream:
            stream.write("phase=" + request["phase"] + "\nsource=" + request["source"] + "\ntree=" + request["tree"] + "\n")
        return 0
    root = args.candidate.resolve(strict=True)
    require(git(root, "rev-parse", "HEAD") == request["source"]
        and git(root, "rev-parse", "HEAD^{tree}") == request["tree"], "Target checkout differs")
    args.output.mkdir(parents=True, exist_ok=False)
    if args.mode == "stage-lfs":
        require(request["phase"] == "stage-lfs", "Upload is not requested")
        stage(request, root, args.output)
    elif request["phase"] in {"native-science", "wave-checkout"}:
        dispatch_scientific(request, root, args.output)
    elif request["phase"] == "fresh-runtime":
        dispatch_fresh_runtime(request, root, args.output)
    elif request["phase"] in FIXED_SCIENTIFIC:
        dispatch_fixed_scientific(request, root, args.output)
    else:
        require(request["phase"] in {"candidate", "selection", "published", "full-history"}, "Workflow dispatch is not requested")
        helper = root / "tools/admission_003/completion_002/qualification/workflow_relay.py"
        plan = args.output / "plan"
        call([sys.executable, str(helper), "prepare", "--repo", str(root), "--expected-source", request["source"],
              "--expected-tree", request["tree"], "--output", str(plan)], timeout=180)
        write(args.output / "lease.json", lease(request))
        call([sys.executable, str(helper), "dispatch", "--plan", str(plan / "relay-plan.json"),
              "--phase", request["phase"], "--output", str(args.output / "dispatch")], timeout=900)
        call([sys.executable, str(helper), "readback", "--receipt", str(args.output / "dispatch/dispatch.json"),
              "--output", str(args.output / "initial-readback")], timeout=900)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
