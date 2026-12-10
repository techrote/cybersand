#!/usr/bin/env python3
"""Materialize sealed owner inputs; never build, relabel or qualify a runtime.

This recovery helper is carried beside the single PowerShell entry point. Its
own hash, recipe and packet are sealed by that generated entry point. All final
source/runtime/package admission remains with the repository's original tools.
"""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import time
import urllib.request
import zipfile

REPOSITORY = "techrote/cybersand"
ENGINE_URL = "https://github.com/godotengine/godot-builds/releases/download/4.7-stable/Godot_v4.7-stable_win64.exe.zip"
SCHEMA = "cybersand.admission003.owner-recovery-acquisition.v1"


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(path):
    value = hashlib.sha256()
    with Path(path).open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            value.update(block)
    return value.hexdigest()


def safe_member(name):
    require(isinstance(name, str) and name and "\\" not in name and ":" not in name,
            "Unsafe archive or input member")
    path = PurePosixPath(name)
    require(not path.is_absolute() and path.as_posix() == name and
            all(part not in ("", ".", "..") for part in name.split("/")), "Escaping archive or input member")
    return name


def producer_matches(actual, expected, source):
    require(isinstance(source, str) and re.fullmatch(r"[0-9a-f]{40}", source)
        and all(type(expected.get(key)) is int and expected[key] > 0 for key in ("id", "run_id", "run_attempt"))
        and isinstance(expected.get("name"), str) and expected["name"]
        and all(type(actual.get(key)) is int for key in ("id", "run_id", "run_attempt"))
        and all(actual.get(key) == expected.get(key) for key in ("id", "run_id", "run_attempt", "name"))
        and actual.get("head_sha") == source and actual.get("status") == "completed"
        and actual.get("conclusion") == "success", "Original artifact producer identity or success differs")


def upload_matches(raw, row):
    value = raw.decode("utf-8", errors="replace")
    require(re.search(r"Artifact ID(?: is)? " + str(row["artifact_id"]) + r"\b", value)
        and "SHA256 digest of uploaded artifact zip is " + row["artifact_digest"][7:] in value
        and row["name"] in value, "Original producer log does not authenticate the selected upload")


def prepare_source_dependencies(repo, packet_path, evidence):
    """Run the complete original read-only source guard before measured routes.

    A blob-filtered clone can have every current file but still need historical
    immutable Git inputs. The guard itself determines and authenticates these
    dependencies. This starts no engine, changes no source and refreshes no lock.
    """
    repo, packet_path, evidence = Path(repo).resolve(), Path(packet_path).resolve(), Path(evidence).resolve()
    sys.path[:0] = [str(repo / "tools/admission_003/completion_002/qualification"), str(repo / "tools/ci")]
    import owner_batch
    import execution_policy
    packet = owner_batch.strict_json(packet_path)
    owner_batch.source_identity(repo, packet["source"], packet["tree"])
    require(not evidence.is_relative_to(repo) and not evidence.exists(),
            "Source dependency evidence must be a new directory outside the exact checkout")
    evidence.mkdir(parents=True)
    helper = repo / "tools/material_catalogue/compatibility.py"
    policy_path = repo / "godot/tests/support/ci_execution_policy.json"
    policy = execution_policy.validate_policy(json.loads(policy_path.read_bytes()), "1")
    timeout = policy["watchdogs"]["dependency_prepare_seconds"]
    require(timeout == 1200, "Original source-dependency preparation allowance changed")
    command = [sys.executable, "-B", str(helper), "--root", str(repo), "--check"]
    result = {"schema": "cybersand.admission003.owner-source-dependencies.v1", "ok": False,
        "source": packet["source"], "tree": packet["tree"], "command": command,
        "helper_sha256": digest(helper), "policy_sha256": digest(policy_path),
        "timeout_seconds": timeout, "returncode": None, "timed_out": False,
        "started_utc": datetime.now(timezone.utc).isoformat(), "runtime_execution": False,
        "renderer_started": False, "driver_cache_coldness": "unverified", "physical_acceptance": False,
        "scope": "Full unchanged compatibility.check via its original read-only CLI before every measured owner route; no lock refresh, skip or waiver"}
    receipt = evidence / "source-dependencies.json"
    def save(): receipt.write_text(json.dumps(result, sort_keys=True, indent=2) + "\n")
    save()
    began = time.monotonic()
    stdout, stderr = evidence / "compatibility.stdout.json", evidence / "compatibility.stderr.log"
    try:
        with stdout.open("xb") as out, stderr.open("xb") as error:
            try:
                process = subprocess.run(command, cwd=repo, stdout=out, stderr=error, timeout=timeout, check=False)
                result["returncode"] = process.returncode
            except subprocess.TimeoutExpired:
                result["timed_out"] = True
                raise
        require(result["returncode"] == 0, "Original compatibility.check failed; retain the full raw dependency receipt")
        observed = owner_batch.strict_json(stdout)
        require(observed.get("status") == "PASS" and observed.get("runtime_execution") is False,
                "Original complete compatibility terminal is missing")
        owner_batch.source_identity(repo, packet["source"], packet["tree"])
        require(digest(helper) == result["helper_sha256"] and digest(policy_path) == result["policy_sha256"],
                "Source dependency helper or policy changed during preparation")
        result.update(ok=True, protected_sources=observed["protected_sources"],
                      catalogue_digest=observed["catalogue_digest"], capability_digest=observed["capability_digest"])
        return result
    except BaseException as error:
        result["error"] = type(error).__name__ + ": " + str(error)
        raise
    finally:
        result["seconds"] = time.monotonic() - began
        result["completed_utc"] = datetime.now(timezone.utc).isoformat()
        result["raw_files"] = {p.name: {"bytes": p.stat().st_size, "sha256": digest(p)}
                               for p in (stdout, stderr) if p.is_file()}
        save()


def acquire(repo, packet_path, recipe_path, inputs, evidence, *, client=None, engine_fetch=None):
    repo, packet_path, recipe_path = Path(repo).resolve(), Path(packet_path).resolve(), Path(recipe_path).resolve()
    inputs, evidence = Path(inputs).resolve(), Path(evidence).resolve()
    sys.path[:0] = [str(repo / "tools/admission_003/completion_002/qualification"),
                   str(repo / "tools/ci"), str(repo / "tools/rapier_production"),
                   str(repo / "tools/rapier_synthesis")]
    import owner_batch
    import foundation_portable_readback as portable
    import review_evaluator as review
    import download_godot_custody as downloader
    import performance_history
    import native_candidate_identity
    import run_windows_godot_regressions as windows
    packet, recipe = owner_batch.strict_json(packet_path), owner_batch.strict_json(recipe_path)
    require(recipe.get("schema") == SCHEMA and recipe.get("repository") == REPOSITORY
        and recipe.get("source") == packet["source"] and recipe.get("tree") == packet["tree"]
        and recipe.get("owner_packet_sha256") == digest(packet_path), "Recovery recipe and packet differ")
    require(set(recipe.get("artifacts", {})) == {"evaluator", "native"}
        and set(recipe.get("members", {})) == set(packet["inputs"]) - {"godot-windows.zip"},
        "Recovery input coverage differs")
    owner_batch.source_identity(repo, packet["source"], packet["tree"])
    require(not inputs.is_relative_to(repo) and not evidence.is_relative_to(repo)
        and not inputs.is_relative_to(evidence) and not evidence.is_relative_to(inputs),
        "Recovery inputs and evidence must be separate roots outside the source checkout")
    require(not inputs.exists() and not evidence.exists(), "Recovery input/evidence directories must be new")
    inputs.mkdir(parents=True)
    evidence.mkdir(parents=True)
    result = {"schema": SCHEMA, "ok": False, "source": packet["source"], "tree": packet["tree"],
        "packet_sha256": digest(packet_path), "recipe_sha256": digest(recipe_path), "archives": {},
        "physical_acceptance": False, "scope": "Original downloaded bytes and original validators only; no graphical or physical execution"}
    def save():
        (evidence / "acquisition-receipt.json").write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    save()
    try:
        if client is None:
            token = os.environ.get("GITHUB_TOKEN") or os.environ.get("GH_TOKEN")
            require(token, "Exact GitHub Actions downloads require GITHUB_TOKEN or an existing authenticated gh session")
            client = performance_history.GitHub(token, timeout=1200)
        directories = {}
        for kind, row in recipe["artifacts"].items():
            require(row.get("api_head_sha") == packet["source"], "Original artifact source differs from final packet")
            producer = client.json(f"/repos/{REPOSITORY}/actions/jobs/{row['producer']['id']}")
            producer_matches(producer, row["producer"], packet["source"])
            require(producer["run_id"] == row["run_id"], "Artifact and original producer runs differ")
            log = client.request(f"/repos/{REPOSITORY}/actions/jobs/{producer['id']}/logs", limit=32 * 1024 * 1024)
            upload_matches(log, row)
            (evidence / (kind + "-producer.log")).write_bytes(log)
            (evidence / (kind + "-producer.json")).write_text(json.dumps(producer, indent=2, sort_keys=True) + "\n")
            destination = evidence / (kind + "-original")
            receipts = downloader.download_artifacts(client, REPOSITORY, [row], destination, run_id=str(row["run_id"]))
            directories[kind] = destination
            result["archives"][kind] = {"downloads": receipts, "producer_job_id": producer["id"],
                "producer_attempt": producer["run_attempt"], "producer_log_sha256": hashlib.sha256(log).hexdigest()}
            save()
        for name, selection in recipe["members"].items():
            safe_member(name)
            member = safe_member(selection["member"])
            require(selection["kind"] in directories, "Unknown original archive kind")
            source = directories[selection["kind"]] / member
            expected = packet["inputs"][name]
            require(source.is_file() and not source.is_symlink() and source.stat().st_size == expected["bytes"]
                and digest(source) == expected["sha256"], "Original input member differs: " + name)
            target = inputs / name
            target.parent.mkdir(parents=True, exist_ok=True)
            with source.open("rb") as incoming, target.open("xb") as outgoing:
                shutil.copyfileobj(incoming, outgoing)
        require(recipe.get("engine_url") == ENGINE_URL, "Unapproved engine download origin")
        expected_engine = packet["inputs"]["godot-windows.zip"]
        engine_path = inputs / "godot-windows.zip"
        if engine_fetch is not None:
            engine_fetch(engine_path)
        else:
            # Public official engine fetch carries no GitHub credential.
            class SecureRedirect(urllib.request.HTTPRedirectHandler):
                def redirect_request(self, request, fp, code, message, headers, url):
                    require(url.startswith("https://"), "Engine redirect must retain HTTPS")
                    return super().redirect_request(request, fp, code, message, headers, url)
            opener = urllib.request.build_opener(SecureRedirect())
            with opener.open(ENGINE_URL, timeout=300) as incoming, engine_path.open("xb") as outgoing:
                total = 0
                while block := incoming.read(1024 * 1024):
                    total += len(block)
                    require(total <= expected_engine["bytes"], "Engine archive exceeded its sealed size")
                    outgoing.write(block)
        owner_batch.verify_input_files(inputs, packet["inputs"])
        sha512 = hashlib.sha512()
        with engine_path.open("rb") as stream:
            for block in iter(lambda: stream.read(1024 * 1024), b""):
                sha512.update(block)
        require(sha512.hexdigest() == windows.GODOT_SHA512, "Official engine archive differs from the original pin")
        delivery = owner_batch.strict_json(inputs / "delivery-receipt.json")
        archive = inputs / packet["evaluator_name"]
        manifest = review.validate_archive(archive, delivery, packet["source"], packet["tree"])
        portable.verify_source_manifest(manifest, packet["source"], packet["tree"], windows.GODOT_VERSION)
        native = native_candidate_identity.verify(repo, inputs / "native-candidate")
        require(native["sha256"] == packet["native_sha256"] == manifest["runtime"]["native"]["runtime_sha256"],
                "Original native producer and evaluator differ")
        with zipfile.ZipFile(archive) as sealed:
            for kind, path, expected in (("native", owner_batch.NATIVE, packet["native_sha256"]),
                    ("rapier", owner_batch.RAPIER, packet["rapier_sha256"])):
                require(path == "godot/" + manifest["runtime"][kind]["runtime_path"], "Runtime path differs")
                raw = sealed.read(path)
                require(hashlib.sha256(raw).hexdigest() == expected, "Sealed Windows runtime differs")
                (repo / path).write_bytes(raw)
        windows.verify_retained_runtime(repo, native_candidate=inputs / "native-candidate")
        owner_batch.source_identity(repo, packet["source"], packet["tree"])
        result.update(ok=True, native_sha256=packet["native_sha256"], rapier_sha256=packet["rapier_sha256"],
                      evaluator_sha256=digest(archive), engine_sha256=digest(engine_path),
                      input_files=len(packet["inputs"]))
        save()
        return result
    except BaseException as error:
        result["error"] = type(error).__name__ + ": " + str(error)
        save()
        raise


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("repo", "packet"):
        parser.add_argument("--" + key, type=Path, required=True)
    for key in ("recipe", "inputs", "evidence", "dependency-evidence"):
        parser.add_argument("--" + key, type=Path)
    args = parser.parse_args()
    if args.dependency_evidence is not None:
        require(not any((args.recipe, args.inputs, args.evidence)), "Source dependency and archive acquisition modes are separate")
        result = prepare_source_dependencies(args.repo, args.packet, args.dependency_evidence)
        print(json.dumps({"ok": result["ok"], "source": result["source"], "scope": "Original source dependency preparation"}))
        return
    require(all((args.recipe, args.inputs, args.evidence)), "Archive acquisition needs recipe, inputs and evidence")
    result = acquire(args.repo, args.packet, args.recipe, args.inputs, args.evidence)
    print(json.dumps({"ok": result["ok"], "source": result["source"], "input_files": result["input_files"]}))


if __name__ == "__main__":
    main()
