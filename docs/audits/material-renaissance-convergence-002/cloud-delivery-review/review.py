#!/usr/bin/env python3
"""Recheck frozen hosted application receipts; never execute or publish a runtime."""
from __future__ import annotations
import argparse
import base64
import hashlib
import importlib.util
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import struct
import subprocess
import sys
import urllib.error
import urllib.request
import zipfile

SOURCE = "6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b"
TREE = "b73f3d399a52b0877a0cd9c9733215dea3058cfc"
RUN = 47004333542
WORKFLOW = 438026241
REPOSITORY = "techrote/cybersand"
API = "https://api.github.com/repos/" + REPOSITORY
ENGINES = {"linux": "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75",
           "windows": "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c"}
RUNTIMES = {"linux": "2bf53533107df0d053756ca9aded881d6109e8cbf589b2419c85c6e307c58d56",
            "windows": "0c72ef2bffa9b83cdd85743f9d0dec8535faaeab7d5bfacfb4f642f2be5df7fc"}
JOBS = {
    "linux-build": (143906277431, "Source-bound Linux runtime for cumulative botanical applications", "linux-build"),
    "windows-build": (143906277372, "Pinned Windows native cross-build", "windows-build"),
    "linux-legacy": (143911212398, "Linux original botanical landscape qualification", "linux-legacy-botanical"),
    "windows-legacy": (143911157738, "Windows original botanical landscape qualification", "windows-legacy-botanical"),
    "linux-app": (143911212403, "Native parity, sanitizers and Linux current-scene audition", "linux"),
    "windows-app": (143911157758, "Windows source-bound botanical application qualification", "windows-application"),
}
HEX = re.compile(r"[0-9a-f]{64}\Z")


def require(value, message):
    if not value:
        raise ValueError(message)


def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("x", encoding="utf-8") as stream:
        stream.write(json.dumps(value, indent=2, sort_keys=True) + "\n")


def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def headers():
    token = os.environ.get("GITHUB_TOKEN", "")
    require(bool(token), "The read-only Actions token is missing")
    return {"Authorization": "Bearer " + token, "Accept": "application/vnd.github+json",
            "X-GitHub-Api-Version": "2022-11-28", "User-Agent": "CyberSand-source-bound-delivery-review"}


def api(path):
    require(path.startswith("/actions/"), "Only the registered repository Actions API is permitted")
    with urllib.request.urlopen(urllib.request.Request(API + path, headers=headers()), timeout=60) as response:
        require(response.status == 200, "Actions API did not return a complete observation")
        return json.load(response)


def validate_registration(value):
    require(value.get("schema") == "cybersand.material-convergence.cloud-delivery-review.v1" and
            value.get("source_commit") == SOURCE and value.get("source_tree") == TREE and
            value.get("run_id") == RUN and value.get("run_attempt") == 1,
            "Review registration identifies another source or campaign")
    require(value.get("runtime_publication") is False and value.get("physical_owner_acceptance") is False,
            "Receipt review cannot publish a runtime or accept the candidate")
    entries = value.get("artifacts", {})
    platforms = value.get("platforms", ["linux", "windows"])
    require(platforms in (["linux"], ["windows"], ["linux", "windows"]), "Explicit ordered platform scope is required")
    required = {key for key in JOBS if key.split("-")[0] in platforms}
    require(set(entries) == required, "Complete original build/application/legacy artifacts are required for each selected platform")
    require(len({row.get("id") for row in entries.values()}) == len(required), "Artifact IDs must be unique")
    for key, row in entries.items():
        require(type(row.get("id")) is int and row["id"] > 0 and type(row.get("bytes")) is int and
                0 < row["bytes"] <= 512 * 1024 * 1024 and HEX.fullmatch(str(row.get("sha256"))),
                "Missing bounded original artifact identity: " + key)
    return value


def validate_producer(key, expected, artifact, job):
    job_id, job_name, kind = JOBS[key]
    name = f"megaflora-performance-001-{kind}-{SOURCE}-{RUN}-1"
    require(job.get("id") == job_id and job.get("name") == job_name and job.get("run_id") == RUN and
            job.get("head_sha") == SOURCE and job.get("run_attempt") == 1 and
            job.get("status") == "completed" and job.get("conclusion") == "success",
            "Actual producing job is incomplete, failed or source/attempt mismatched: " + key)
    require(artifact.get("id") == expected["id"] and artifact.get("name") == name and
            artifact.get("size_in_bytes") == expected["bytes"] and artifact.get("digest") == "sha256:" + expected["sha256"] and
            artifact.get("expired") is False, "Artifact identity differs from its registered original: " + key)
    owner = artifact.get("workflow_run", {})
    require(owner.get("id") == RUN and owner.get("head_sha") == SOURCE, "Artifact producer source/run differs: " + key)


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, fp, code, message, headers, url):
        return None


def download(expected, destination):
    request = urllib.request.Request(API + f"/actions/artifacts/{expected['id']}/zip", headers=headers())
    try:
        response = urllib.request.build_opener(NoRedirect()).open(request, timeout=60)
    except urllib.error.HTTPError as error:
        require(error.code in (301, 302, 303, 307, 308), "Artifact API did not issue a download redirect")
        location = error.headers.get("Location", "")
    else:
        response.close()
        raise ValueError("Artifact API did not issue its expected signed redirect")
    require(location.startswith("https://"), "Artifact redirect is not HTTPS")
    # Start a fresh unauthenticated object request; never forward the repository token.
    request = urllib.request.Request(location, headers={"Accept-Encoding": "identity"})
    digest, observed = hashlib.sha256(), 0
    with urllib.request.urlopen(request, timeout=60) as response, destination.open("xb") as stream:
        require(response.status == 200, "Original artifact download is incomplete")
        while chunk := response.read(1024 * 1024):
            observed += len(chunk)
            require(observed <= expected["bytes"], "Artifact exceeded its authenticated byte count")
            stream.write(chunk)
            digest.update(chunk)
    require(observed == expected["bytes"] and digest.hexdigest() == expected["sha256"],
            "Downloaded original artifact bytes do not match the provider digest")
    return {"bytes": observed, "sha256": digest.hexdigest(), "full_original_zip_rehashed": True}


def validate_members(archive):
    names = set()
    for member in archive.infolist():
        path = PurePosixPath(member.filename)
        require(not path.is_absolute() and ".." not in path.parts and "\\" not in member.filename and
                ":" not in member.filename and str(path) == member.filename.rstrip("/") and
                member.filename not in names and not stat.S_ISLNK(member.external_attr >> 16),
                "Unsafe, aliased or duplicate ZIP member")
        names.add(member.filename)


def extract_and_inventory(archive_path, destination):
    result = []
    with zipfile.ZipFile(archive_path) as archive:
        validate_members(archive)
        expanded_bytes = sum(member.file_size for member in archive.infolist())
        require(expanded_bytes <= 4 * 1024 ** 3 and
                shutil.disk_usage(destination.parent).free > expanded_bytes + 128 * 1024 ** 2,
                "Insufficient bounded storage for independent receipt extraction")
        for member in archive.infolist():
            if not member.is_dir():
                with archive.open(member) as stream:
                    digest = hashlib.file_digest(stream, "sha256").hexdigest()
                result.append({"path": member.filename, "bytes": member.file_size, "sha256": digest})
        archive.extractall(destination)
    return result


def private_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    require(spec is not None and spec.loader is not None, "Frozen validator is missing")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def collect_admission(root, output, findings_path, expected_findings_blob):
    findings_path = findings_path.resolve(strict=True)
    observed_blob = subprocess.check_output(["git", "hash-object", "--no-filters", str(findings_path)], cwd=root, text=True).strip()
    require(observed_blob == expected_findings_blob, "Pinned additional findings changed")
    expected_findings_sha = sha(findings_path)
    findings = read_json(findings_path)
    require(isinstance(findings, list), "Pinned additional findings must be a list")
    sys.path.insert(0, str(root / "tools/material_convergence"))
    collector = private_module("frozen_cumulative_collector", root / "tools/material_convergence/collect.py")
    require(len(collector.admission.GATES) == 22, "The original complete 22-gate registry changed")
    snapshots = collector.collect(collector.GitHub(os.environ["GITHUB_TOKEN"]), RUN, 1, SOURCE, output)
    register = collector.admission.build_register(SOURCE, snapshots, findings)
    write(output / "admission-register.json", register)
    write(output / "additional-findings.json", findings)
    return {"register_sha256": sha(output / "admission-register.json"),
        "additional_findings_sha256": expected_findings_sha,
        "scope": "Exact-attempt hosted metadata and explicitly scoped additional findings; not artifact-byte qualification.",
        "hosted_execution_gates_passed": register["hosted_execution_gates_passed"],
        "blocking_requirements": register["blocking_requirements"],
        "requirements": [{"id": row["id"], "status": row["status"],
                          "required_for_hosted_admission": row["required_for_hosted_admission"]}
                         for row in register["requirements"]]}


def verify_frozen_receipts(publication, root, platform, candidate_directory, evidence, legacy):
    """Call the original read-only validators without impersonating a publisher."""
    candidate = publication.custody.verify(root, candidate_directory, platform)
    require(candidate.get("source_commit") == SOURCE and candidate.get("source_tree") == TREE and
            candidate.get("run_id") == str(RUN) and candidate.get("run_attempt") == "1" and
            candidate.get("status") == "built-not-executed" and candidate.get("toolchain_drift") is False,
            "Immutable candidate belongs to another source or original build attempt")
    scenes = evidence / ("windows" if platform == "windows" else "headless")
    graphical = scenes if platform == "windows" else evidence / "graphical"
    renaissance = publication.renaissance
    audition = renaissance.audition_package.verified_execution(scenes / "audition", candidate,
        graphical=platform == "windows", platform=platform,
        additional_frames=publication.captures.AUDITION_SCENES)
    engine_sha = audition["godot_sha256"]
    require(engine_sha == ENGINES[platform], "The actual pinned target engine differs")
    renaissance.verify_execution(scenes / "renaissance", candidate, platform == "windows", engine_sha)
    if platform == "linux":
        renaissance.audition_package.verified_execution(graphical / "audition", candidate,
            graphical=True, platform=platform, godot_digest=engine_sha,
            additional_frames=publication.captures.AUDITION_SCENES)
        renaissance.verify_execution(graphical / "renaissance", candidate, True, engine_sha)
    renaissance.verify_presentation(graphical / "presentation", candidate, engine_sha)
    botanical = evidence / ("windows-botanical" if platform == "windows" else "botanical")
    mature = evidence / ("windows-performance-app" if platform == "windows" else "performance-app")
    publication.botanical.verify_execution(botanical, candidate, engine_sha)
    publication.evaluator.legacy_app.verify_execution(legacy, candidate, engine_sha)
    publication.app.verify_execution(root, mature, candidate, engine_sha)
    binary = candidate_directory / Path(publication.custody.RUNTIMES[platform]).name
    identity = publication.engine.runtime_identity(binary, platform)
    require(identity["sha256"] == RUNTIMES[platform] == candidate["native_sha256"] and
            identity["size"] == candidate["native_bytes"], "Actual retained runtime bytes differ")
    receipts = {
        "audition_validation_sha256": graphical / "audition/execution.json",
        "renaissance_validation_sha256": graphical / "renaissance/execution.json",
        "presentation_validation_sha256": graphical / "presentation/presentation.json",
        "botanical_validation_sha256": botanical / "execution.json",
        "original_botanical_validation_sha256": legacy / "execution.json",
        "mature_application_validation_sha256": mature / "execution.json",
    }
    return {"godot_sha256":engine_sha,
        "original_botanical_scene_identities":list(publication.evaluator.legacy_app.SCENES),
        **{key:sha(path) for key,path in receipts.items()}}, candidate


def summarize_platform(publication, root, expanded, platform, output):
    candidate_path = expanded / (platform + "-build")
    if platform == "linux":
        candidate_path /= "build/renaissance-linux"
    evidence = expanded / (platform + "-app")
    if platform == "linux":
        evidence /= "evidence"
        manifest_name = publication.custody.MANIFEST
        copied = expanded / "linux-app/build/renaissance-linux" / manifest_name
        require(copied.read_bytes() == (candidate_path / manifest_name).read_bytes(),
                "Linux application did not consume the identical shared candidate")
    legacy = expanded / (platform + "-legacy") / "legacy-botanical"
    manifest, candidate = verify_frozen_receipts(publication, root, platform, candidate_path, evidence, legacy)
    require(candidate["run_id"] == str(RUN) and candidate["run_attempt"] == "1" and candidate["toolchain_drift"] is False and
            candidate["native_sha256"] == RUNTIMES[platform] and manifest["godot_sha256"] == ENGINES[platform],
            "Source-bound runtime, engine or original build attempt differs")
    botanical = evidence / ("windows-botanical" if platform == "windows" else "botanical")
    mature = evidence / ("windows-performance-app" if platform == "windows" else "performance-app")
    current_report, mature_report, legacy_report = (read_json(p / "execution.json") for p in (botanical, mature, legacy))
    current, performance = current_report["completion"], mature_report["completion"]["performance"]
    original_scenes = manifest["original_botanical_scene_identities"]
    current_scenes = [row["scene"] for row in current["landscapes"]]
    require(len(original_scenes) == 10 and len(current_scenes) == 13 and len(set(original_scenes + current_scenes)) == 23,
            "The complete 23-scene union is missing or aliased")
    summaries = {}
    for row in current["workbench_frame_observations"]:
        summaries[row["scene"]] = {k: row[k] for k in (
            "target_semantic_ticks", "semantic_ticks", "elapsed_seconds", "timeout_seconds",
            "semantic_ticks_per_second", "frames", "frame_ms_p50", "frame_ms_p95", "frame_ms_max")}
    material_directory = evidence / ("windows" if platform == "windows" else "graphical")
    for label, source in {
        "botanical-execution.json": botanical / "execution.json",
        "mature-application-execution.json": mature / "execution.json",
        "legacy-execution.json": legacy / "execution.json",
        "audition-execution.json": material_directory / "audition/execution.json",
        "renaissance-execution.json": material_directory / "renaissance/execution.json",
        "presentation.json": material_directory / "presentation/presentation.json",
    }.items():
        destination = output / platform / label
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, destination)
    value = {
        "status": "passed", "platform": platform, "source_commit": SOURCE, "source_tree": TREE,
        "native_sha256": RUNTIMES[platform], "godot_sha256": ENGINES[platform],
        "native_input_count": len(candidate["native_inputs"]), "execution_input_count": len(candidate["execution_inputs"]),
        "material_catalogue_slots": 198, "reserved_invalid_id": 10, "botanical_species": 31,
        "original_scene_ids": original_scenes, "current_scene_ids": current_scenes,
        "botanical_checks": current["checks"], "legacy_checks": legacy_report["completion"]["checks"],
        "current_frames": len(current["frames"]) + len(current["comparison_frames"]),
        "legacy_frames": len(legacy_report["required_frames"]),
        "scene_observations": summaries,
        "mature_observations": {key: performance.get(key) for key in
            ("cut_tick", "cut_cells", "response_steps", "regrown_cut_cells", "local_wake_observed", "natural_shutdown")},
        "mature_play_windows": mature_report["completion"]["play_windows"],
        "mature_processes": [{key: row.get(key) for key in ("status", "exit_code", "elapsed_seconds", "timeout_seconds")}
                             for row in mature_report["cases"]],
        "receipt_sha256": {key: value for key, value in manifest.items() if key.endswith("validation_sha256")},
        "full_frozen_application_validator_passed": True,
        "save_reopen_scope": "Authored-start reconstruction, including the retained local Sand edit; exact grown live-state and exact Wave Flow live continuation are not qualified.",
        "source_declared_owner_launchers": ["Open Workbench.cmd", "Verify performance package.cmd", "Compare native performance.cmd", "Collect performance diagnostics.cmd", "Exercise mature forest.cmd"],
        "shipped_archive_execution_status": "separate mandatory consumers; not established by application receipt replay",
        "actual_target_execution_repeated": False, "runtime_publication_performed": False,
        "global_admission_checked": False, "physical_owner_acceptance": False, "disposition": "Draft/HOLD",
    }
    write(output / platform / "summary.json", value)
    return value


def export_original_visuals(expanded, output, registration, platform):
    """Optional bounded export of three already validated original PNGs."""
    evidence = expanded / (platform + "-app")
    if platform == "linux":
        evidence /= "evidence"
    botanical = evidence / ("windows-botanical" if platform == "windows" else "botanical")
    readback = read_json(botanical / "execution.json")["completion"]
    presentation = evidence / ("windows/presentation" if platform == "windows" else "graphical/presentation")
    atlas = read_json(presentation / "presentation.json")["atlas"]
    choices = []
    for name in ("megaflora002-redwood-forest", "megaflora002-tropical-megaforest"):
        row = next(item for item in readback["frames"] if item["name"] == name)
        choices.append((botanical / "frames" / row["file"], row, botanical / "execution.json"))
    choices.append((presentation / atlas["file"], atlas, presentation / "presentation.json"))
    result = []
    for path, frame, receipt in choices:
        if path.stat().st_size > 150 * 1024:
            result.append({"file":path.relative_to(expanded).as_posix(),"exported":False,
                           "reason":"Original PNG exceeds optional 150 KiB log-export bound"})
            continue
        raw = path.read_bytes()
        require(raw[:8] == b"\x89PNG\r\n\x1a\n" and raw[12:16] == b"IHDR" and
                struct.unpack(">II", raw[16:24]) == (frame["width"],frame["height"]) and
                hashlib.sha256(raw).hexdigest() == frame["sha256"], "Optional original frame changed after validation")
        identity = {"source_commit":SOURCE,"source_tree":TREE,"original_run_id":RUN,"original_run_attempt":1,
            "artifact_id":registration["artifacts"][platform + "-app"]["id"],"platform":platform,
            "file":path.relative_to(expanded).as_posix(),"receipt_file":receipt.relative_to(expanded).as_posix(),
            "receipt_sha256":sha(receipt),"width":frame["width"],"height":frame["height"],
            "bytes":len(raw),"sha256":frame["sha256"],"original_bytes_unmodified":True,"exported":True}
        encoded = base64.b64encode(raw).decode("ascii")
        chunks = [encoded[index:index+8192] for index in range(0,len(encoded),8192)]
        for index, chunk in enumerate(chunks):
            print("MATERIAL_ORIGINAL_PNG " + json.dumps({**identity,"index":index,"count":len(chunks),
                "base64":chunk},sort_keys=True,separators=(",",":")),flush=True)
        destination = output / "original-visuals" / path.name
        destination.parent.mkdir(parents=True,exist_ok=True)
        destination.write_bytes(raw)
        result.append(identity)
    return result


def emit_file(prefix, path):
    raw = path.read_bytes()
    require(len(raw) <= 1024 * 1024, "Bounded receipt export exceeds its original byte limit")
    text = raw.decode("utf-8")
    chunks = [text[index:index + 6000] for index in range(0, len(text), 6000)]
    digest = hashlib.sha256(raw).hexdigest()
    for index, text in enumerate(chunks):
        print(prefix + " " + json.dumps({"index": index, "count": len(chunks), "bytes": len(raw),
            "sha256": digest, "text": text}, ensure_ascii=True, separators=(",", ":")), flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--registration", type=Path, required=True)
    parser.add_argument("--findings", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    root, output = args.source_root.resolve(strict=True), args.output.resolve()
    require(not output.exists(), "Use a new immutable independent review directory")
    output.mkdir(parents=True)
    receipt = {"schema": "cybersand.material-convergence.hosted-delivery-receipt-review.v1", "status": "running",
        "source_commit": SOURCE, "source_tree": TREE, "original_run_id": RUN, "original_run_attempt": 1,
        "review_workflow_run_id": os.environ.get("GITHUB_RUN_ID"), "review_workflow_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
        "review_source": os.environ.get("GITHUB_SHA"), "artifacts": {}, "platforms": {},
        "runtime_publication_performed": False, "physical_owner_acceptance": False, "disposition": "Draft/HOLD"}
    try:
        registration = validate_registration(read_json(args.registration))
        require(re.fullmatch(r"[0-9a-f]{40}", str(registration.get("findings_git_blob"))), "Pinned findings Git blob is required")
        for expression, expected in (("HEAD", SOURCE), ("HEAD^{tree}", TREE)):
            require(subprocess.check_output(["git", "-C", str(root), "rev-parse", expression], text=True).strip() == expected,
                    "The validator checkout is not the frozen source")
        receipt["admission_metadata"] = collect_admission(root, output / "admission", args.findings,
                                                        registration["findings_git_blob"])
        run = api(f"/actions/runs/{RUN}")
        require(run.get("head_sha") == SOURCE and run.get("workflow_id") == WORKFLOW and
                run.get("head_branch") == "integration/material-renaissance-convergence-002",
                "The observed producer campaign is not the frozen integration")
        write(output / "producer-run.json", run)
        expanded, downloads = output / "expanded", output / "original-downloads"
        expanded.mkdir()
        downloads.mkdir()
        for key, expected in registration["artifacts"].items():
            artifact, job = api(f"/actions/artifacts/{expected['id']}"), api(f"/actions/jobs/{JOBS[key][0]}")
            validate_producer(key, expected, artifact, job)
            write(output / "producer-metadata" / (key + ".json"), {"artifact": artifact, "job": job})
            original = downloads / (key + ".zip")
            authenticated = download(expected, original)
            inventory = extract_and_inventory(original, expanded / key)
            write(output / "payload-inventories" / (key + ".json"), inventory)
            receipt["artifacts"][key] = {"id": expected["id"], **authenticated, "payload_files": len(inventory)}
        publication = private_module("frozen_cumulative_delivery_review", root / "tools/material_convergence/publication.py")
        selected_platforms = registration.get("platforms", ["linux", "windows"])
        for platform in selected_platforms:
            receipt["platforms"][platform] = summarize_platform(publication, root, expanded, platform, output)
        receipt["complete_both_platform_application_review"] = selected_platforms == ["linux", "windows"]
        receipt["scope"] = "Independent original-byte receipt review for the explicitly registered platforms only; no target application is rerun and no overall admission is granted."
        for key, expected in registration["artifacts"].items():
            require(sha(downloads / (key + ".zip")) == expected["sha256"],
                    "Original downloaded artifact changed during review")
        subprocess.run(["git", "-C", str(root), "diff", "--exit-code", "HEAD"], check=True)
        receipt["original_visual_exports"] = export_original_visuals(expanded, output, registration, selected_platforms[-1])
        receipt["status"] = "passed"
    except BaseException as error:
        receipt["status"] = "failed"
        receipt["error_type"] = type(error).__name__
        receipt["error"] = str(error)
        raise
    finally:
        write(output / "review.json", receipt)
        print("MATERIAL_DELIVERY_REVIEW_STATUS " + json.dumps({
            "status": receipt["status"], "source_commit": SOURCE, "original_run_id": RUN,
            "platforms": {key: value["status"] for key, value in receipt["platforms"].items()},
            "runtime_publication_performed": False, "physical_owner_acceptance": False,
            "admission_metadata_is_separate": True, "disposition": "Draft/HOLD"}, sort_keys=True), flush=True)
        emit_file("MATERIAL_DELIVERY_REVIEW_JSON", output / "review.json")
        register = output / "admission/admission-register.json"
        if register.exists():
            emit_file("MATERIAL_ADMISSION_REGISTER_JSON", register)


if __name__ == "__main__":
    main()
