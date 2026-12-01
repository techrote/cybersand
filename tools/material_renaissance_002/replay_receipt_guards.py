#!/usr/bin/env python3
"""Replay original MR002 receipts with isolated hardened guards; execute no simulation."""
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
import subprocess
import sys
import tempfile
import zipfile

REPOSITORY = "techrote/cybersand"
SOURCE = "76d8433f4cb49c8ea0702c97638c51df51d185d1"
TREE = "af08632cf8cbc760dea72b4b1861e58dbe1800e1"
RUN = 46552888724
GUARDS = {
    "tools/material_renaissance_002/qualification.py": "cf62c920cfdaac76418f3da60028bc3f691ccb9c",
    "tools/material_renaissance_002/test_delivery.py": "fc418ae2766bd06b9358a4fcc5242912d9db6e5f",
}
ROLES = {
    "linux": ("linux", "build/renaissance-linux/material-audition-candidate.json",
              ("evidence/headless/renaissance/laboratory/", "evidence/graphical/renaissance/laboratory/")),
    "windows_candidate": ("windows-build", "material-audition-candidate.json", ()),
    "windows_evidence": ("windows-evidence", None,
                         ("windows/renaissance/laboratory/", "relocated-package/renaissance/laboratory/")),
}
MAX_ARCHIVE = 256 * 1024 * 1024
MAX_EXPANDED = 128 * 1024 * 1024
SUFFIXES = {".json", ".log", ".png", ".cypa", ".cypm", ".lock"}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(65536), b""):
            digest.update(block)
    return digest.hexdigest()


def blob(path):
    data = path.read_bytes()
    return hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()


def git(root, *arguments):
    return subprocess.check_output(["git", "-C", str(root), *arguments], text=True, timeout=60).strip()


def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, sort_keys=True, indent=2) + "\n", encoding="utf-8")


def retrieve(role, expected, directory):
    require(isinstance(expected, dict) and type(expected.get("id")) is int and expected["id"] > 0 and
            type(expected.get("bytes")) is int and 0 < expected["bytes"] <= MAX_ARCHIVE and
            re.fullmatch(r"[0-9a-f]{64}", str(expected.get("sha256", ""))) is not None,
            "Invalid bounded artifact request: " + role)
    route = f"repos/{REPOSITORY}/actions/artifacts/{expected['id']}"
    metadata = json.loads(subprocess.check_output(["gh", "api", route], text=True, timeout=60))
    require(metadata.get("id") == expected["id"] and metadata.get("size_in_bytes") == expected["bytes"] and
            metadata.get("digest") == "sha256:" + expected["sha256"] and metadata.get("expired") is False and
            metadata.get("name") == f"material-renaissance-002-{ROLES[role][0]}-{SOURCE}-{RUN}-1" and
            metadata.get("workflow_run", {}).get("id") == RUN and
            metadata["workflow_run"].get("head_sha") == SOURCE,
            "Artifact metadata does not belong to the original source/run: " + role)
    archive = directory / (role + ".zip")
    with archive.open("wb") as destination:
        subprocess.run(["gh", "api", route + "/zip"], stdout=destination, check=True, timeout=180)
    require(archive.stat().st_size == expected["bytes"] and sha(archive) == expected["sha256"],
            "Original ZIP size or digest changed: " + role)
    return archive, metadata


def extract_receipts(archive_path, role, destination):
    candidate, prefixes = ROLES[role][1:]
    members, total = {}, 0
    with zipfile.ZipFile(archive_path) as archive:
        require(len(archive.infolist()) <= 25000, "Excessive original artifact member count")
        require(len(archive.namelist()) == len(set(archive.namelist())), "Duplicate ZIP paths")
        for info in archive.infolist():
            name, relative = info.filename, PurePosixPath(info.filename)
            if name != candidate and not any(name.startswith(prefix) for prefix in prefixes):
                continue
            if info.is_dir() or any("userdata" in part for part in relative.parts):
                continue
            require(not relative.is_absolute() and ".." not in relative.parts and "\\" not in name and
                    not stat.S_ISLNK(info.external_attr >> 16) and relative.suffix in SUFFIXES and
                    info.file_size <= 8 * 1024 * 1024,
                    "Unsafe or oversized receipt member: " + name)
            total += info.file_size
            require(total <= MAX_EXPANDED, "Expanded receipt inventory exceeded bound")
            target = destination / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            with archive.open(info) as source, target.open("wb") as output:
                shutil.copyfileobj(source, output, length=65536)
            require(target.stat().st_size == info.file_size, "Truncated receipt member")
            members[name] = {"bytes": info.file_size, "sha256": sha(target)}
    require(bool(members), "Original artifact has no requested receipts: " + role)
    if candidate:
        require(candidate in members, "Original candidate manifest is absent")
    for prefix in prefixes:
        require(prefix + "execution.json" in members and prefix + "gallery.receipt.json" in members,
                "Original gallery receipt is absent: " + prefix)
    return members


def emit_original_frames(directory, prefix, artifact_id, report):
    """Retain two small authenticated images for review when no executor exists."""
    for name in ("mr002-remembering-arbor-before.png", "mr002-remembering-arbor.png"):
        path = directory / "frames" / name
        record = {"source_commit": SOURCE, "artifact_id": artifact_id,
                  "member": prefix + "frames/" + name, "sha256": sha(path), "bytes": path.stat().st_size}
        if path.stat().st_size > 512 * 1024:
            record["status"] = "NOT_EMITTED_SIZE_BOUND"
            report.setdefault("frame_witnesses", []).append(record)
            continue
        encoded = base64.b64encode(path.read_bytes()).decode("ascii")
        parts = [encoded[index:index + 50000] for index in range(0, len(encoded), 50000)]
        report.setdefault("frame_witnesses", []).append(dict(record, status="EMITTED_ORIGINAL_PNG", parts=len(parts)))
        for index, part in enumerate(parts):
            print("MR002_ORIGINAL_FRAME " + json.dumps(dict(record, part=index, parts=len(parts), base64=part),
                                                      sort_keys=True, separators=(",", ":")))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--request", type=Path, required=True)
    parser.add_argument("--original-source", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    source = args.original_source.resolve()
    guard_root = Path(__file__).resolve().parents[2]
    request = json.loads(args.request.read_text(encoding="utf-8"))
    report = {
        "schema": "cybersand.material-renaissance-002.hosted-guard-replay", "status": "RUNNING",
        "guard_source_commit": git(guard_root, "rev-parse", "HEAD"),
        "executed_runtime_source": SOURCE, "executed_runtime_tree": TREE, "original_run": RUN,
        "guard_blobs": GUARDS, "artifacts": {}, "replays": [], "owner_acceptance": "PENDING",
        "runtime_publication": False, "production_promotion": False,
        "scope": "Pure Python guard tests and read-only replay of original receipts, PNGs and state capsule inventories. "
                 "The original candidate/source identities remain 76d. A separate audit worktree overlays only two "
                 "verifier files. No compiler, native binary, Godot, simulation or benchmark is executed.",
    }
    try:
        require(request.get("schema_version") == 1 and request.get("source_commit") == SOURCE and
                request.get("run_id") == RUN and set(request.get("artifacts", {})) == set(ROLES),
                "Unexpected replay source, run or artifact roles")
        require(git(source, "rev-parse", "HEAD") == SOURCE and git(source, "rev-parse", "HEAD^{tree}") == TREE and
                not git(source, "status", "--porcelain", "--untracked-files=no"),
                "Original 76d checkout is not pristine")
        require(all(blob(guard_root / name) == digest for name, digest in GUARDS.items()),
                "Hardened guard bytes differ from the reviewed objects")
        with tempfile.TemporaryDirectory(prefix="mr002-receipt-audit-") as temporary:
            temporary = Path(temporary)
            module_root = temporary / "audit-modules"
            subprocess.run(["git", "-C", str(source), "worktree", "add", "--detach", str(module_root), SOURCE],
                           check=True, timeout=120)
            for name in GUARDS:
                shutil.copyfile(guard_root / name, module_root / name)
            require(set(git(module_root, "diff", "--name-only").splitlines()) == set(GUARDS),
                    "Audit overlay changed more than the two reviewed Python guards")
            environment = dict(os.environ, PYTHONDONTWRITEBYTECODE="1", GIT_LFS_SKIP_SMUDGE="1")
            result = subprocess.run([sys.executable, str(module_root / "tools/material_renaissance_002/test_delivery.py"), "-v"],
                                    cwd=module_root, env=environment, capture_output=True, text=True, timeout=60)
            log = args.output.with_name("guard-tests.log")
            log.parent.mkdir(parents=True, exist_ok=True)
            log.write_text(result.stdout + result.stderr, encoding="utf-8")
            report["guard_tests"] = {"exit_code": result.returncode, "log_sha256": sha(log), "methods": 39}
            require(result.returncode == 0 and re.search(r"Ran 39 tests in ", result.stderr) is not None,
                    "Hardened 39-method guard suite failed")
            spec = importlib.util.spec_from_file_location("mr002_hardened_guard", module_root / "tools/material_renaissance_002/qualification.py")
            require(spec is not None and spec.loader is not None, "Cannot load isolated guard")
            verifier = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(verifier)
            destinations = {}
            for role in ROLES:
                archive, metadata = retrieve(role, request["artifacts"][role], temporary)
                destination = temporary / role
                members = extract_receipts(archive, role, destination)
                destinations[role] = destination
                report["artifacts"][role] = {
                    "id": metadata["id"], "name": metadata["name"], "bytes": metadata["size_in_bytes"],
                    "sha256": request["artifacts"][role]["sha256"], "workflow_run": metadata["workflow_run"],
                    "members": members,
                }
            candidates = {}
            for role, platform in (("linux", "linux"), ("windows_candidate", "windows")):
                path = destinations[role] / ROLES[role][1]
                candidate = json.loads(path.read_text(encoding="utf-8"))
                require(candidate.get("source_commit") == SOURCE and candidate.get("source_tree") == TREE and
                        candidate.get("platform") == platform, "Original candidate identity changed")
                candidates[platform] = candidate
                report["artifacts"][role]["candidate_manifest_sha256"] = sha(path)
            engines = {}
            for role, platform in (("linux", "linux"), ("windows_evidence", "windows")):
                for prefix in ROLES[role][2]:
                    graphical = "/headless/" not in prefix
                    directory = destinations[role] / prefix
                    verified = verifier.verify_gallery(directory, candidates[platform], graphical, engines.get(platform))
                    engines[platform] = verified["godot_sha256"]
                    completion = verified["process"]["completion"]
                    report["replays"].append({
                        "artifact_role": role, "member_prefix": prefix, "status": "passed", "graphical": graphical,
                        "source_commit": verified["source_commit"], "source_tree": verified["source_tree"],
                        "native_sha256": verified["native_sha256"], "godot_sha256": verified["godot_sha256"],
                        "godot_version": verified["godot_version"],
                        "process": {key: verified["process"][key] for key in ("status", "exit_code", "log_sha256")},
                        "authored_transitions": completion["authored_transitions"],
                        "native_material_witnesses": completion["native_material_witnesses"],
                        "frames": completion.get("frames", []),
                        "comparison_frames": completion.get("comparison_frames", []),
                        "godot": completion["godot"], "os": completion["source_identity"]["os"],
                        "display": completion["display"], "checks": completion["checks"],
                        "test_sha256": completion["test_sha256"],
                        "inherited_test_sha256": completion["source_identity"].get("test_sha256"),
                        "command": verified["process"]["command"],
                        "ramcache_checks": json.loads((directory / "ramcache/readback.json").read_text())["checks"],
                    })
                    if role == "windows_evidence" and prefix == "windows/renaissance/laboratory/":
                        emit_original_frames(directory, prefix, request["artifacts"][role]["id"], report)
            require(len(report["replays"]) == 4, "All original Linux, Windows and extracted galleries are required")
            require(not git(source, "status", "--porcelain", "--untracked-files=no"),
                    "Read-only replay changed the original source checkout")
            report["status"] = "PASS_ORIGINAL_RECEIPTS_WITH_HARDENED_GUARDS"
    except Exception as error:
        report["status"] = "FAILED_GUARD_REPLAY"
        report["error"] = type(error).__name__ + ": " + str(error)
    finally:
        write(args.output, report)
        print("MR002_RECEIPT_GUARD_REPLAY " + json.dumps(report, sort_keys=True, separators=(",", ":")))
    return 0 if report["status"] == "PASS_ORIGINAL_RECEIPTS_WITH_HARDENED_GUARDS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
