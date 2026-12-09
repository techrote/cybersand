#!/usr/bin/env python3
"""Prepare or independently replay the unchanged original Windows owner kit.

This observer never runs the owner batch, Godot, native compilation, or a physical
acceptance route. The final application checkout and this observer have distinct
immutable source identities. Inputs must be real successful same-source original
producer artifacts; a fresh-runtime archive cannot stand in for a generic native
candidate. Original owner_batch and the b495 acquisition/generation helpers are
loaded byte-for-byte and remain the authority for all eight input files.
"""
from __future__ import annotations

import argparse
import base64
from datetime import datetime, timezone
import hashlib
import importlib.util
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.request
import zipfile

REPOSITORY = "techrote/cybersand"
SCHEMA = "cybersand.admission003.hosted-owner-refresh.v1"
PIN_SCHEMA = "cybersand.admission003.hosted-owner-refresh-pins.v1"
AUXILIARY = "b49578afefe308fd04c450811553d75fb80d396b"
AUXILIARY_ROOT = "tools/admission_003/completion_003/owner_recovery"
ORIGINAL_OWNER = "tools/admission_003/completion_002/qualification/owner_batch.py"
OWNER_SHA256 = "58ef01d1de795c846bf0ac7df9c391e9b8f2273efdf50a22eceec56ccfbc80e9"
HELPERS = {
    "prepare_owner_recovery.py": "7286ed5ac0572a617b57e8565559003b4009091deea43a5228462fbe521f7cbd",
    "recovery_acquire.py": "163e9ba518d798c0a98575d642aea7ad0e469aff01978527fd3ea93095a40a5f",
}
ENGINE_URL = "https://github.com/godotengine/godot-builds/releases/download/4.7-stable/Godot_v4.7-stable_win64.exe.zip"
ENGINE_BYTES = 83764371
ENGINE_SHA512 = (
    "41645a908eb3181d6f2d1201ed7b6d6f095f6a23aaed8903d5d255277cc8d142814f3e"
    "6817f865b3cac142c39b8aff99280091d3bbdaa301517730b3ba0522b9"
)
KIT_FILES = frozenset({
    "owner-packet.json", "owner-acquisition.json", "recovery_acquire.py",
    "Run-Owner-Batch.ps1", "RECOVERY-MANIFEST.json",
})
NATIVE_FILES = frozenset({
    "candidate-provenance.json", "source-sha.txt", "toolchain.txt",
    "runtime.sha256", "cybersand_native.windows.x86_64.dll",
})
SHA40 = re.compile(r"[0-9a-f]{40}")
SHA64 = re.compile(r"[0-9a-f]{64}")
ARTIFACT_NAME = re.compile(r"[A-Za-z0-9_.-]+")
MAX_BYTES = 256 * 1024 * 1024
# One cumulative budget for new observer Git calls, separate from unchanged original validators.
_METADATA_REMAINING = 300.0


def require(ok, message):
    if not ok:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def digest(path):
    value = hashlib.sha256()
    with Path(path).open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            value.update(block)
    return value.hexdigest()


def strict_json(path):
    def pairs(values):
        result = {}
        for key, value in values:
            require(key not in result, "Duplicate JSON key: " + key)
            result[key] = value
        return result
    return json.loads(Path(path).read_text(encoding="utf-8"), object_pairs_hook=pairs,
                      parse_constant=lambda value: (_ for _ in ()).throw(ValueError("Nonfinite JSON")))


def write_json(path, value):
    path = Path(path)
    require(not path.exists(), "Evidence destination already exists: " + str(path))
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")


def positive(value):
    return type(value) is int and value > 0


def safe_member(name):
    require(isinstance(name, str), "Nonstring file path")
    path = PurePosixPath(name)
    require(name and not path.is_absolute() and "\\" not in name and ":" not in name
            and all(part not in ("", ".", "..") for part in name.split("/")), "Unsafe file path")
    return name


def validate_pins(pins):
    require(pins.get("schema") == PIN_SCHEMA and pins.get("repository") == REPOSITORY,
            "Owner refresh pin schema or repository differs")
    source = pins.get("application", {})
    require(isinstance(source.get("source"), str) and SHA40.fullmatch(source["source"])
            and isinstance(source.get("tree"), str) and SHA40.fullmatch(source["tree"]),
            "An actual final published source/tree is required")
    require(pins.get("owner_batch_sha256") == OWNER_SHA256 and pins.get("helpers_commit") == AUXILIARY,
            "Original owner/helper identity differs")
    require(pins.get("engine") == {"url": ENGINE_URL, "bytes": ENGINE_BYTES, "sha512": ENGINE_SHA512},
            "Official engine identity differs")
    require(set(pins.get("artifacts", {})) == {"evaluator", "native"}, "Exactly two original input artifacts are required")
    for kind, row in pins["artifacts"].items():
        require(all(positive(row.get(key)) for key in ("run_id", "run_attempt", "job_id", "artifact_id", "bytes")),
                "Unresolved or invalid original provider identity: " + kind)
        require(0 < row["bytes"] <= MAX_BYTES and isinstance(row.get("sha256"), str)
                and SHA64.fullmatch(row["sha256"]), "Original archive byte identity is required")
        require(all(isinstance(row.get(key), str) and row[key] for key in
                    ("job_name", "name", "workflow_path", "head_branch", "event"))
                and ARTIFACT_NAME.fullmatch(row["name"]), "Original producer route is incomplete")
        require(row["workflow_path"].startswith(".github/workflows/") and row["workflow_path"].endswith(".yml")
                and row["event"] in ("push", "workflow_dispatch"), "Original producer route is unsupported")
        require(row.get("source") == source["source"], "Original producer source differs from final application")
    native = pins["artifacts"]["native"]
    require(native["name"] == "native-candidate-windows-" + str(native["run_id"]) + "-" + str(native["run_attempt"]),
            "The native input must be the actual original generic Windows candidate")
    require(pins["artifacts"]["evaluator"]["artifact_id"] != pins["artifacts"]["native"]["artifact_id"],
            "Evaluator and generic native artifacts alias")
    return pins


def validate_provider(row, application, current, attempt, job, artifact, *, fresh_evaluator=False):
    """Bind actual producer attempt independently of a later current attempt."""
    source = application["source"]
    require(all(positive(value) for value in (current.get("id"), current.get("run_attempt"),
            attempt.get("id"), attempt.get("run_attempt"), job.get("id"), job.get("run_id"),
            job.get("run_attempt"), artifact.get("id"), artifact.get("size_in_bytes"))),
            "Original provider identity must use positive integer fields")
    route = {"id": row["run_id"], "head_sha": source, "path": row["workflow_path"],
             "head_branch": row["head_branch"], "event": row["event"]}
    for key, value in route.items():
        require(current.get(key) == value and attempt.get(key) == value, "Original run route differs: " + key)
    require(positive(current.get("run_attempt")) and current["run_attempt"] >= row["run_attempt"]
            and attempt.get("run_attempt") == row["run_attempt"], "Original/current run attempts differ")
    if fresh_evaluator:
        require(attempt.get("status") == "completed" and attempt.get("conclusion") == "success",
                "Final evaluator must come from a completed successful original fresh attempt")
    require(all(job.get(key) == value for key, value in {
        "id": row["job_id"], "run_id": row["run_id"], "run_attempt": row["run_attempt"],
        "name": row["job_name"], "head_sha": source, "status": "completed", "conclusion": "success",
    }.items()), "Original producer did not successfully execute at the pinned source/attempt")
    workflow = artifact.get("workflow_run") or {}
    require(artifact.get("id") == row["artifact_id"] and artifact.get("name") == row["name"]
            and artifact.get("size_in_bytes") == row["bytes"]
            and artifact.get("digest") == "sha256:" + row["sha256"] and artifact.get("expired") is False
            and workflow.get("id") == row["run_id"] and workflow.get("head_sha") == source,
            "Original artifact metadata differs")
    return {"current_run": current, "producer_attempt": attempt, "producer": job, "artifact": artifact}


def git(repo, *args):
    global _METADATA_REMAINING
    require(_METADATA_REMAINING > 0, "New observer Git metadata allowance exhausted")
    started = time.monotonic()
    try:
        result = subprocess.check_output(["git", "-C", str(repo), *args], timeout=_METADATA_REMAINING)
    finally:
        _METADATA_REMAINING -= time.monotonic() - started
    require(_METADATA_REMAINING > 0, "New observer Git metadata allowance exhausted after command")
    return result


def assert_application(repo, application):
    require(git(repo, "rev-parse", "HEAD").decode().strip() == application["source"]
            and git(repo, "rev-parse", "HEAD^{tree}").decode().strip() == application["tree"],
            "Actual final application checkout differs")
    require(digest(repo / ORIGINAL_OWNER) == OWNER_SHA256, "Original 21-route owner batch changed")


def original_modules(repo):
    sys.path[:0] = [str(repo / "tools/admission_003/completion_002/qualification"),
        str(repo / "tools/ci"), str(repo / "tools/rapier_production"), str(repo / "tools/rapier_synthesis")]
    import owner_batch
    import download_godot_custody
    import performance_history
    import review_evaluator
    import foundation_portable_readback
    import native_candidate_identity
    import run_windows_godot_regressions
    require(Path(owner_batch.__file__).resolve() == (repo / ORIGINAL_OWNER).resolve()
            and digest(Path(owner_batch.__file__)) == OWNER_SHA256, "Original owner module provenance differs")
    require(run_windows_godot_regressions.GODOT_SHA512 == ENGINE_SHA512, "Original official engine pin changed")
    return argparse.Namespace(owner=owner_batch, downloader=download_godot_custody,
        history=performance_history, review=review_evaluator, portable=foundation_portable_readback,
        native=native_candidate_identity, windows=run_windows_godot_regressions)


def original_helpers(observer, destination):
    require(not destination.exists(), "Auxiliary helper staging already exists")
    destination.mkdir(parents=True)
    for name, expected in HELPERS.items():
        raw = git(observer, "show", AUXILIARY + ":" + AUXILIARY_ROOT + "/" + name)
        require(sha(raw) == expected, "Original b495 helper differs: " + name)
        (destination / name).write_bytes(raw)
    sys.path.insert(0, str(destination))
    import recovery_acquire
    import prepare_owner_recovery
    require(Path(recovery_acquire.__file__).resolve() == destination / "recovery_acquire.py"
            and Path(prepare_owner_recovery.__file__).resolve() == destination / "prepare_owner_recovery.py",
            "Original helper import resolved elsewhere")
    return argparse.Namespace(acquire=recovery_acquire, prepare=prepare_owner_recovery)


class RetainClient:
    """Unmodified original HTTP client, with the exact outer ZIP retained."""
    def __init__(self, client, archives):
        self.client, self.archives = client, archives
        self.paths = {}
        archives.mkdir(parents=True, exist_ok=False)

    def json(self, path):
        return self.client.json(path)

    def request(self, path, *, limit=MAX_BYTES):
        data = self.client.request(path, limit=limit)
        match = re.fullmatch(r"/repos/techrote/cybersand/actions/artifacts/([1-9][0-9]*)/zip", path)
        if match:
            destination = self.archives / (match[1] + ".zip")
            require(not destination.exists(), "Original archive was downloaded twice")
            destination.write_bytes(data)
            self.paths[int(match[1])] = destination
        return data


def acquire_originals(pins, modules, helpers, scratch, evidence, client):
    roots, files = {}, {}
    evidence.mkdir(parents=True, exist_ok=False)
    for kind, row in pins["artifacts"].items():
        base = "/repos/" + REPOSITORY + "/actions/"
        current = client.json(base + "runs/" + str(row["run_id"]))
        attempt = client.json(base + "runs/" + str(row["run_id"]) + "/attempts/" + str(row["run_attempt"]))
        job = client.json(base + "jobs/" + str(row["job_id"]))
        artifact = client.json(base + "artifacts/" + str(row["artifact_id"]))
        observations = validate_provider(row, pins["application"], current, attempt, job, artifact, fresh_evaluator=kind == "evaluator")
        for name, value in observations.items():
            path = evidence / (kind + "-" + name + ".json")
            write_json(path, value)
        log = client.request(base + "jobs/" + str(row["job_id"]) + "/logs", limit=32 * 1024 * 1024)
        log_path = evidence / (kind + "-producer.log")
        log_path.write_bytes(log)
        custody = {"artifact_id": row["artifact_id"], "name": row["name"], "api_head_sha": row["source"],
                   "artifact_digest": "sha256:" + row["sha256"]}
        helpers.acquire.upload_matches(log, custody)
        root = scratch / (kind + "-original")
        receipts = modules.downloader.download_artifacts(client, REPOSITORY, [custody], root,
                                                         run_id=str(row["run_id"]))
        roots[kind] = root
        files[kind] = {
            "archive": client.paths[row["artifact_id"]],
            "metadata": evidence / (kind + "-artifact.json"),
            "producer": evidence / (kind + "-producer.json"),
            "log": log_path, "download": receipts,
        }
    return roots, files


def unique_file(root, name):
    matches = [path for path in root.rglob(name) if path.is_file() and not path.is_symlink() and path.name == name]
    require(len(matches) == 1, "Original member missing or ambiguous: " + name)
    return matches[0]


def fetch_engine(destination):
    require(not destination.exists(), "Engine destination already exists")
    class SecureRedirect(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, request, fp, code, message, headers, url):
            require(url.startswith("https://"), "Official engine redirect must retain HTTPS")
            return super().redirect_request(request, fp, code, message, headers, url)
    opener = urllib.request.build_opener(SecureRedirect())
    deadline = time.monotonic() + 600
    with opener.open(ENGINE_URL, timeout=300) as incoming, destination.open("xb") as outgoing:
        total = 0
        while block := incoming.read(1024 * 1024):
            total += len(block)
            require(time.monotonic() < deadline and total <= ENGINE_BYTES, "Official engine acquisition exceeded bound")
            outgoing.write(block)
    require(total == ENGINE_BYTES, "Official engine archive size differs")
    value = hashlib.sha512()
    with destination.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            value.update(block)
    require(value.hexdigest() == ENGINE_SHA512, "Official engine SHA512 differs")


def evaluator_members(root, source):
    basename = "CyberSand-Cumulative-Production-Admission-Recovery-002-Windows-" + source
    delivery = unique_file(root, basename + ".json")
    receipt = strict_json(delivery)
    name = receipt.get("zip", "")
    require(name == basename + ".zip", "Original source-bound evaluator delivery basename differs")
    archive = unique_file(root, name)
    return delivery, receipt, archive


def stage_inputs(repo, pins, modules, roots, inputs):
    inputs.mkdir(parents=True, exist_ok=False)
    delivery, receipt, archive = evaluator_members(roots["evaluator"], pins["application"]["source"])
    name = archive.name
    manifest = modules.review.validate_archive(archive, receipt, pins["application"]["source"], pins["application"]["tree"])
    modules.portable.verify_source_manifest(manifest, pins["application"]["source"],
        pins["application"]["tree"], modules.windows.GODOT_VERSION)
    shutil.copyfile(delivery, inputs / "delivery-receipt.json")
    shutil.copyfile(archive, inputs / name)
    native_root = unique_file(roots["native"], "candidate-provenance.json").parent
    require({path.name for path in native_root.iterdir()} == NATIVE_FILES
            and all(path.is_file() and not path.is_symlink() for path in native_root.iterdir()),
            "Original generic native candidate must contain its five actual files")
    (inputs / "native-candidate").mkdir()
    for member in sorted(NATIVE_FILES):
        shutil.copyfile(native_root / member, inputs / "native-candidate" / member)
    native = modules.native.verify(repo, inputs / "native-candidate")
    require(native["sha256"] == manifest["runtime"]["native"]["runtime_sha256"],
            "Actual generic native producer and delivered evaluator differ")
    # This is the same exact-byte materialization performed by the unchanged
    # recovery_acquire helper. It writes only the two original Windows DLL paths;
    # no manifest, LFS pointer, source, helper or acceptance predicate is edited.
    with zipfile.ZipFile(archive) as sealed:
        for kind, path in (("native", modules.owner.NATIVE), ("rapier", modules.owner.RAPIER)):
            require(path == "godot/" + manifest["runtime"][kind]["runtime_path"], "Delivered runtime path differs")
            raw = sealed.read(path)
            require(sha(raw) == manifest["runtime"][kind]["runtime_sha256"], "Delivered runtime bytes differ")
            (repo / path).write_bytes(raw)
    modules.windows.verify_retained_runtime(repo, native_candidate=inputs / "native-candidate")
    modules.windows.verify_retained_runtime(repo)  # Actual published pointers/provenance, without a candidate override.
    modules.owner.source_identity(repo, pins["application"]["source"], pins["application"]["tree"])
    fetch_engine(inputs / "godot-windows.zip")
    return {"evaluator_name": name, "evaluator_sha256": digest(inputs / name), "native": native,
            "engine_sha256": digest(inputs / "godot-windows.zip"), "manifest": manifest}


def generate_kit(repo, pins, modules, helpers, inputs, files, scratch, output):
    packet_dir = scratch / "original-owner-prepare"
    modules.owner.prepare(argparse.Namespace(repo=repo, inputs=inputs, output=packet_dir,
        expected_source=pins["application"]["source"], expected_tree=pins["application"]["tree"]))
    values = {"repo": repo, "packet": packet_dir / "owner-packet.json", "inputs": inputs, "output": output}
    for kind in ("evaluator", "native"):
        for field in ("archive", "metadata", "producer", "log"):
            values[kind + "_" + field] = files[kind][field]
    helpers.prepare.prepare(argparse.Namespace(**values))
    return verify_kit(output, pins, modules, helpers)


def verify_kit(root, pins, modules, helpers):
    require({path.name for path in root.iterdir()} == KIT_FILES
            and all(path.is_file() and not path.is_symlink() for path in root.iterdir()),
            "Original relocatable owner kit must have exactly five regular files")
    packet = strict_json(root / "owner-packet.json")
    recipe = strict_json(root / "owner-acquisition.json")
    manifest = strict_json(root / "RECOVERY-MANIFEST.json")
    source, tree = pins["application"]["source"], pins["application"]["tree"]
    require(packet.get("source") == source and packet.get("tree") == tree
            and packet.get("physical_acceptance") is False
            and packet.get("disposition") == "Experimental / Draft / HOLD",
            "Original owner packet source or physical disposition differs")
    require(len(packet.get("inputs", {})) == 8 and packet.get("support", {}).get(ORIGINAL_OWNER) == OWNER_SHA256,
            "Original eight inputs or owner support seal differs")
    require(recipe.get("source") == source and recipe.get("tree") == tree
            and recipe.get("owner_packet_sha256") == digest(root / "owner-packet.json")
            and recipe.get("engine_url") == ENGINE_URL and set(recipe.get("artifacts", {})) == {"evaluator", "native"},
            "Original acquisition recipe differs")
    for kind, row in pins["artifacts"].items():
        actual = recipe["artifacts"][kind]
        require(all(actual.get(key) == value for key, value in {
            "artifact_id": row["artifact_id"], "name": row["name"], "api_head_sha": source,
            "artifact_digest": "sha256:" + row["sha256"], "bytes": row["bytes"], "run_id": row["run_id"],
        }.items()) and actual.get("producer") == {"id": row["job_id"], "run_id": row["run_id"],
            "run_attempt": row["run_attempt"], "name": row["job_name"]},
            "Original recipe lost its successful producer identity")
    require(manifest.get("source") == source and manifest.get("tree") == tree
            and set(manifest.get("files", {})) == KIT_FILES - {"RECOVERY-MANIFEST.json"},
            "Original recovery manifest differs")
    for name, expected in manifest["files"].items():
        require(expected == {"bytes": (root / name).stat().st_size, "sha256": digest(root / name)},
                "Original owner kit member differs: " + name)
    require(digest(root / "recovery_acquire.py") == HELPERS["recovery_acquire.py"],
            "Original acquisition helper changed")
    expected_script = helpers.prepare.POWERSHELL.replace("__PACKET_SHA256__", digest(root / "owner-packet.json")).replace(
        "__RECIPE_SHA256__", digest(root / "owner-acquisition.json")).replace(
        "__HELPER_SHA256__", digest(root / "recovery_acquire.py")).encode("utf-8")
    require((root / "Run-Owner-Batch.ps1").read_bytes() == expected_script, "Original executable batch changed")
    commands = modules.owner.commands(source, Path("/inputs"), Path("/output"), Path("/extract"),
                                      packet["evaluator_name"])
    require(len(commands) == 21, "Original physical route population changed")
    return {"source": source, "tree": tree, "files": {
        name: {"bytes": (root / name).stat().st_size, "sha256": digest(root / name)} for name in sorted(KIT_FILES)},
        "routes": len(commands), "physical_acceptance": False}


def parse_powershell(script, output):
    """Parse only: never dot-source, invoke, or execute the acceptance script."""
    parser = output / "parse-owner-powershell.ps1"
    parser.write_text(
        "param([Parameter(Mandatory=$true)][string]$SourceScript)\n"
        "$ErrorActionPreference = 'Stop'\n"
        "$tokens=$null; $errors=$null\n"
        "$ast=[System.Management.Automation.Language.Parser]::ParseFile($SourceScript,[ref]$tokens,[ref]$errors)\n"
        "if($errors.Count -ne 0){$errors | Format-List | Out-String | Write-Error; exit 1}\n"
        "@{parsed=$true; errors=$errors.Count; tokens=$tokens.Count; physicalExecution=$false; "
        "path=$SourceScript} | ConvertTo-Json -Compress\n", encoding="utf-8")
    command = ["pwsh", "-NoLogo", "-NoProfile", "-NonInteractive", "-File", str(parser), "-SourceScript", str(script)]
    process = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=120)
    (output / "powershell-parser.stdout.log").write_bytes(process.stdout)
    (output / "powershell-parser.stderr.log").write_bytes(process.stderr)
    require(process.returncode == 0, "Original PowerShell script parser failed")
    parsed = json.loads(process.stdout.decode("utf-8").strip())
    require(parsed.get("parsed") is True and parsed.get("errors") == 0
            and parsed.get("physicalExecution") is False, "PowerShell parsing receipt differs")
    return {"command": command, "parser_sha256": digest(parser), "returncode": process.returncode, "result": parsed}


def inventory(root, *, omit=()):
    result = {}
    for path in sorted(root.rglob("*")):
        require(not path.is_symlink(), "Evidence symlink refused")
        if path.is_dir():
            continue
        require(path.is_file(), "Nonregular evidence file refused")
        name = safe_member(path.relative_to(root).as_posix())
        if name in omit:
            continue
        result[name] = {"bytes": path.stat().st_size, "sha256": digest(path)}
    return result


def zip_kit(root, target):
    require(not target.exists(), "Owner kit archive already exists")
    with zipfile.ZipFile(target, "x", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for name in sorted(KIT_FILES):
            info = zipfile.ZipInfo(name, date_time=(2026, 12, 8, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = (0o100644 << 16)
            archive.writestr(info, (root / name).read_bytes())
    return {"bytes": target.stat().st_size, "sha256": digest(target), "files": len(KIT_FILES)}


def assert_observer_inputs(observer, pins_path):
    relative = pins_path.relative_to(observer).as_posix()
    expected = {
        "tools/admission_003/completion_003/owner_recovery/hosted_refresh.py",
        "tools/admission_003/completion_003/owner_recovery/test_hosted_refresh.py",
        "tools/admission_003/completion_003/owner_recovery/owner_refresh_pins.json",
        ".github/workflows/admission-003-completion-003-owner-refresh.yml",
    }
    require(relative == "tools/admission_003/completion_003/owner_recovery/owner_refresh_pins.json",
            "Unexpected observer pin-file path")
    require(Path(__file__).resolve() == observer / "tools/admission_003/completion_003/owner_recovery/hosted_refresh.py",
            "Observer helper did not execute from its sealed checkout")
    for name in sorted(expected):
        actual = observer / name
        require(actual.is_file() and not actual.is_symlink(), "Observer source file is not regular")
        git(observer, "ls-files", "--error-unmatch", "--", name)
        require(actual.read_bytes() == git(observer, "show", "HEAD:" + name), "Observer source file differs from Git: " + name)


def observer_identity(observer):
    source = git(observer, "rev-parse", "HEAD").decode().strip()
    tree = git(observer, "rev-parse", "HEAD^{tree}").decode().strip()
    require(source == os.environ.get("GITHUB_SHA") and os.environ.get("GITHUB_REPOSITORY") == REPOSITORY,
            "Observer checkout and actual provider source differ")
    run, attempt = os.environ.get("GITHUB_RUN_ID", ""), os.environ.get("GITHUB_RUN_ATTEMPT", "")
    require(re.fullmatch(r"[1-9][0-9]*", run) and re.fullmatch(r"[1-9][0-9]*", attempt),
            "Actual observer run/attempt required")
    require(not git(observer, "diff", "--name-only", "HEAD").strip(), "Observer tracked source changed")
    return {"source": source, "tree": tree, "run_id": int(run), "run_attempt": int(attempt)}


def prepare(args, pins, modules, helpers, observer, scratch):
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    client = RetainClient(modules.history.GitHub(os.environ["GITHUB_TOKEN"], timeout=1200), scratch / "archives")
    roots, files = acquire_originals(pins, modules, helpers, scratch, output / "provenance", client)
    inputs = scratch / "inputs"
    identities = stage_inputs(args.application, pins, modules, roots, inputs)
    kit_root = scratch / "generated-owner-kit"
    kit = generate_kit(args.application, pins, modules, helpers, inputs, files, scratch, kit_root)
    parsing = parse_powershell(kit_root / "Run-Owner-Batch.ps1", output)
    inner = zip_kit(kit_root, output / "owner-kit.zip")
    # Test the actual archive, not merely its pre-ZIP source files.
    extracted = scratch / "independent-extraction"
    extracted.mkdir()
    modules.downloader.extract((output / "owner-kit.zip").read_bytes(), extracted)
    require(verify_kit(extracted, pins, modules, helpers) == kit, "Extracted owner kit differs")
    require(inventory(extracted) == inventory(kit_root), "Actual owner kit extraction changed bytes")
    (output / "pins.json").write_bytes(args.pins.read_bytes())
    record = {"schema": SCHEMA, "ok": True, "observer": observer, "application": pins["application"],
        "kit": kit, "inner": inner, "parsing": parsing, "pins_sha256": digest(args.pins),
        "inputs": {name: {"downloads": value["download"]} for name, value in files.items()},
        "evaluator_sha256": identities["evaluator_sha256"], "native_sha256": identities["native"]["sha256"],
        "engine_sha256": identities["engine_sha256"], "physical_acceptance": False,
        "scope": "Original 21-route batch preparation and ZIP/PowerShell validation only; no physical route executed"}
    write_json(output / "preparation.json", record)
    write_json(output / "PACKAGE-MANIFEST.json", {"schema": SCHEMA, "observer": observer,
        "application": pins["application"], "files": inventory(output)})
    return record


def self_producer(client, observer):
    rows = []
    for page in range(1, 101):
        response = client.json(f"/repos/{REPOSITORY}/actions/runs/{observer['run_id']}/attempts/"
                               f"{observer['run_attempt']}/jobs?per_page=100&page={page}")
        jobs = response.get("jobs")
        require(isinstance(jobs, list) and len(jobs) <= 100, "Malformed observer job page")
        rows.extend(jobs)
        if len(jobs) < 100:
            break
    else:
        raise ValueError("Observer job pagination exceeded bound")
    matches = [job for job in rows if job.get("name") == "Prepare original owner batch"
               and job.get("head_sha") == observer["source"]
               and job.get("run_id") == observer["run_id"]
               and job.get("run_attempt") == observer["run_attempt"]]
    require(len(matches) == 1 and positive(matches[0].get("id")), "Actual owner-kit producer is missing or ambiguous")
    return matches[0]["id"]


def validate_package_provider(observer, expected, current, attempt, job, artifact):
    require(all(positive(expected.get(key)) for key in ("job_id", "run_attempt", "artifact_id"))
            and expected["run_attempt"] <= observer["run_attempt"]
            and isinstance(expected.get("sha256"), str) and SHA64.fullmatch(expected["sha256"]),
            "Invalid same-run owner-kit producer outputs")
    require(all(positive(value) for value in (current.get("id"), current.get("run_attempt"),
            attempt.get("id"), attempt.get("run_attempt"), job.get("id"), job.get("run_id"),
            job.get("run_attempt"), artifact.get("id"), artifact.get("size_in_bytes"))),
            "Owner-kit provider identity must use positive integer fields")
    name = (f"completion003-owner-kit-{observer['source']}-{observer['run_id']}-"
            f"{expected['run_attempt']}")
    require(expected.get("name") == name, "Owner-kit artifact output name differs")
    route = {"id": observer["run_id"], "head_sha": observer["source"],
             "path": ".github/workflows/admission-003-completion-003-owner-refresh.yml",
             "event": "push", "head_branch": "codex/admission-003-completion-003-owner-refresh"}
    require(all(current.get(key) == value and attempt.get(key) == value for key, value in route.items()),
            "Owner-kit observer run route differs")
    require(current.get("run_attempt") == observer["run_attempt"]
            and attempt.get("run_attempt") == expected["run_attempt"], "Owner-kit actual attempt differs")
    require(all(job.get(key) == value for key, value in {
        "id": expected["job_id"], "run_id": observer["run_id"], "run_attempt": expected["run_attempt"],
        "head_sha": observer["source"], "name": "Prepare original owner batch",
        "status": "completed", "conclusion": "success",
    }.items()), "Owner-kit producer did not succeed at this exact source/run/attempt")
    workflow = artifact.get("workflow_run") or {}
    require(artifact.get("id") == expected["artifact_id"] and artifact.get("name") == name
            and artifact.get("digest") == "sha256:" + expected["sha256"] and artifact.get("expired") is False
            and positive(artifact.get("size_in_bytes")) and artifact["size_in_bytes"] <= MAX_BYTES
            and workflow.get("id") == observer["run_id"] and workflow.get("head_sha") == observer["source"],
            "Owner-kit artifact provider metadata differs")
    return {"current_run": current, "producer_attempt": attempt, "producer": job, "artifact": artifact}


def verify_package(package, expected_observer, application, pins_path):
    manifest = strict_json(package / "PACKAGE-MANIFEST.json")
    require(manifest.get("schema") == SCHEMA and manifest.get("observer") == expected_observer
            and manifest.get("application") == application, "Owner-kit package source identities differ")
    require(manifest.get("files") == inventory(package, omit=("PACKAGE-MANIFEST.json",)),
            "Owner-kit outer package inventory differs")
    require((package / "pins.json").read_bytes() == pins_path.read_bytes(), "Frozen final-source pins changed")
    receipt = strict_json(package / "preparation.json")
    require(receipt.get("schema") == SCHEMA and receipt.get("ok") is True
            and receipt.get("observer") == expected_observer and receipt.get("application") == application
            and receipt.get("pins_sha256") == digest(pins_path) and receipt.get("physical_acceptance") is False,
            "Original owner preparation receipt differs")
    inner = package / "owner-kit.zip"
    require(receipt.get("inner") == {"bytes": inner.stat().st_size, "sha256": digest(inner), "files": 5},
            "Owner kit inner archive identity differs")
    return receipt


def review(args, pins, modules, helpers, observer, scratch):
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    client = RetainClient(modules.history.GitHub(os.environ["GITHUB_TOKEN"], timeout=1200), scratch / "archives")
    expected = {"job_id": args.producer_job, "run_attempt": args.producer_attempt, "artifact_id": args.artifact_id,
                "name": args.artifact_name, "sha256": args.artifact_digest}
    base = "/repos/" + REPOSITORY + "/actions/"
    observations = validate_package_provider(observer, expected,
        client.json(base + "runs/" + str(observer["run_id"])),
        client.json(base + "runs/" + str(observer["run_id"]) + "/attempts/" + str(args.producer_attempt)),
        client.json(base + "jobs/" + str(args.producer_job)), client.json(base + "artifacts/" + str(args.artifact_id)))
    for name, value in observations.items():
        write_json(output / ("kit-" + name + ".json"), value)
    raw_log = client.request(base + "jobs/" + str(args.producer_job) + "/logs", limit=32 * 1024 * 1024)
    (output / "kit-producer.log").write_bytes(raw_log)
    row = {"artifact_id": args.artifact_id, "name": args.artifact_name, "api_head_sha": observer["source"],
           "artifact_digest": "sha256:" + args.artifact_digest}
    helpers.acquire.upload_matches(raw_log, row)
    package = scratch / "owner-package-original"
    download = modules.downloader.download_artifacts(client, REPOSITORY, [row], package,
                                                      run_id=str(observer["run_id"]))
    producer_observer = {**observer, "run_attempt": args.producer_attempt}
    prepared = verify_package(package, producer_observer, pins["application"], args.pins)
    extracted = scratch / "owner-kit-extracted"
    extracted.mkdir()
    modules.downloader.extract((package / "owner-kit.zip").read_bytes(), extracted)
    kit = verify_kit(extracted, pins, modules, helpers)
    require(kit == prepared["kit"], "Extracted kit and original preparation receipt differ")

    # Preserve the exact captured metadata/log bytes used in the recipe. Fresh
    # provider reads independently authenticate their immutable critical fields.
    # Do not serialize a later observation and mislabel it as the earlier bytes.
    provenance = package / "provenance"
    for kind, original in pins["artifacts"].items():
        retained = {name: strict_json(provenance / (kind + "-" + name + ".json"))
                    for name in ("current_run", "producer_attempt", "producer", "artifact")}
        validate_provider(original, pins["application"], retained["current_run"], retained["producer_attempt"],
                          retained["producer"], retained["artifact"], fresh_evaluator=kind == "evaluator")
        now = client.json(base + "runs/" + str(original["run_id"]))
        prior = client.json(base + "runs/" + str(original["run_id"]) + "/attempts/" + str(original["run_attempt"]))
        job = client.json(base + "jobs/" + str(original["job_id"]))
        artifact = client.json(base + "artifacts/" + str(original["artifact_id"]))
        fresh = validate_provider(original, pins["application"], now, prior, job, artifact, fresh_evaluator=kind == "evaluator")
        for name, value in fresh.items():
            write_json(output / (kind + "-fresh-" + name + ".json"), value)
        recipe = strict_json(extracted / "owner-acquisition.json")["artifacts"][kind]
        require(recipe["provider_metadata_sha256"] == digest(provenance / (kind + "-artifact.json"))
                and recipe["original_producer_log_sha256"] == digest(provenance / (kind + "-producer.log")),
                "Captured original provider bytes differ from the recipe")
        helpers.acquire.upload_matches((provenance / (kind + "-producer.log")).read_bytes(), recipe)

    inputs, acquisition = scratch / "replayed-inputs", output / "original-acquisition-replay"
    replay = helpers.acquire.acquire(args.application, extracted / "owner-packet.json",
        extracted / "owner-acquisition.json", inputs, acquisition, client=client, engine_fetch=fetch_engine)
    require(replay.get("ok") is True and replay.get("input_files") == 8
            and replay.get("physical_acceptance") is False, "Original acquisition replay failed")
    modules.windows.verify_retained_runtime(args.application)  # Independently confirm the published selection.
    files = {}
    for kind, original in pins["artifacts"].items():
        fresh_log = acquisition / (kind + "-producer.log")
        require(fresh_log.read_bytes() == (provenance / (kind + "-producer.log")).read_bytes(),
                "Original immutable producer log bytes changed")
        files[kind] = {"archive": client.paths[original["artifact_id"]],
            "metadata": provenance / (kind + "-artifact.json"), "producer": provenance / (kind + "-producer.json"),
            "log": provenance / (kind + "-producer.log")}
    regenerated = scratch / "regenerated-owner-kit"
    regenerated_kit = generate_kit(args.application, pins, modules, helpers, inputs, files, scratch, regenerated)
    require(regenerated_kit == kit and inventory(regenerated) == inventory(extracted),
            "Independent original owner preparation/generation changed any kit byte")
    parsing = parse_powershell(regenerated / "Run-Owner-Batch.ps1", output)
    # Keep compact replay evidence in the reviewer artifact. The original input
    # ZIPs and extracted payloads are scratch acquisitions, not a second kit.
    replay_receipt = strict_json(acquisition / "acquisition-receipt.json")
    replay_files = inventory(acquisition)
    write_json(output / "original-acquisition-members.json", replay_files)
    for kind in ("evaluator", "native"):
        original_root = acquisition / (kind + "-original")
        require(original_root.is_dir(), "Original replay payload missing")
        shutil.rmtree(original_root)
    record = {"schema": SCHEMA, "ok": True, "observer": observer, "producer_observer": producer_observer,
        "application": pins["application"], "outer": download[0], "inner": prepared["inner"],
        "package_manifest_sha256": digest(package / "PACKAGE-MANIFEST.json"),
        "kit": kit, "acquisition": replay_receipt, "parsing": parsing,
        "byte_identical_regeneration": True, "physical_acceptance": False,
        "scope": "Independent same-run artifact acquisition, original eight-input replay, five-file regeneration, ZIP hashes and PowerShell parsing; no physical execution"}
    write_json(output / "independent-owner-review.json", record)
    return record


def print_kit_carrier(path, expected, observer, application):
    """Expose the verified original ZIP unchanged; no archive is regenerated."""
    require(path.is_file() and not path.is_symlink(), "Owner carrier requires the original regular ZIP")
    require(0 < path.stat().st_size <= 256 * 1024, "Owner carrier exceeds the bounded ZIP size")
    raw = path.read_bytes()
    require(0 < len(raw) <= 256 * 1024 and len(raw) == expected["bytes"] and sha(raw) == expected["sha256"],
            "Owner carrier original ZIP identity differs")
    encoded = base64.b64encode(raw).decode("ascii")
    chunks = [encoded[index:index + 4096] for index in range(0, len(encoded), 4096)]
    header = {"schema": "cybersand.owner-kit-log-carrier.v1", "bytes": len(raw),
        "sha256": sha(raw), "chunks": len(chunks), "chunk_characters": 4096,
        "observer": observer, "application": application, "physical_acceptance": False}
    sealed = json.dumps(header, sort_keys=True, allow_nan=False)
    print("OWNER_KIT_CARRIER_BEGIN " + sealed)
    for index, value in enumerate(chunks):
        print("OWNER_KIT_CARRIER_CHUNK " + json.dumps({"index": index, "base64": value},
            sort_keys=True, allow_nan=False))
    print("OWNER_KIT_CARRIER_END " + sealed)
    return header


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("prepare", "review"))
    for name in ("observer", "application", "pins", "work", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    parser.add_argument("--producer-job", type=int)
    parser.add_argument("--producer-attempt", type=int)
    parser.add_argument("--artifact-id", type=int)
    parser.add_argument("--artifact-name")
    parser.add_argument("--artifact-digest")
    args = parser.parse_args(argv)
    for name in ("observer", "application", "pins", "work", "output"):
        setattr(args, name, getattr(args, name).resolve())
    require(args.pins.is_relative_to(args.observer), "Pins must be tracked with the observer")
    require(not args.work.exists() and not args.output.exists()
            and not args.work.is_relative_to(args.observer) and not args.output.is_relative_to(args.observer)
            and not args.work.is_relative_to(args.application) and not args.output.is_relative_to(args.application)
            and not args.output.is_relative_to(args.work) and not args.work.is_relative_to(args.output),
            "Fresh distinct scratch and artifact roots outside both checkouts are required")
    pins = validate_pins(strict_json(args.pins))
    observer = observer_identity(args.observer)
    assert_observer_inputs(args.observer, args.pins)
    assert_application(args.application, pins["application"])
    args.work.mkdir(parents=True, exist_ok=False)
    modules = original_modules(args.application)
    require(not modules.owner.untracked_source(args.observer), "Observer has untracked or ignored source inputs")
    modules.owner.source_identity(args.application, pins["application"]["source"], pins["application"]["tree"])
    helpers = original_helpers(args.observer, args.work / "original-b495-helpers")
    result = (prepare if args.mode == "prepare" else review)(args, pins, modules, helpers, observer, args.work)
    modules.owner.source_identity(args.application, pins["application"]["source"], pins["application"]["tree"])
    require(observer_identity(args.observer) == observer, "Observer changed while preparing owner delivery")
    assert_observer_inputs(args.observer, args.pins)
    require(not modules.owner.untracked_source(args.observer), "Observer gained untracked or ignored source inputs")
    if args.mode == "prepare":
        client = modules.history.GitHub(os.environ["GITHUB_TOKEN"], timeout=120)
        job_id = self_producer(client, observer)
        with Path(os.environ["GITHUB_OUTPUT"]).open("a", encoding="utf-8") as stream:
            stream.write("producer_job_id=" + str(job_id) + "\n")
            stream.write("producer_attempt=" + str(observer["run_attempt"]) + "\n")
    summary = {"schema": SCHEMA, "ok": result["ok"], "observer": observer,
        "application": pins["application"], "owner_kit": result["inner"], "files": result["kit"]["files"],
        "routes": result["kit"]["routes"], "physical_acceptance": False}
    if "outer" in result:
        summary["outer"] = result["outer"]
        summary["package_manifest_sha256"] = result["package_manifest_sha256"]
        summary["byte_identical_regeneration"] = result["byte_identical_regeneration"]
    carrier_path = (args.output if args.mode == "prepare" else args.work / "owner-package-original") / "owner-kit.zip"
    summary["log_carrier"] = print_kit_carrier(carrier_path, result["inner"], observer, pins["application"])
    print("OWNER_REFRESH_RECEIPT " + json.dumps(summary, sort_keys=True, allow_nan=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
