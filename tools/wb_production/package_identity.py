"""Explicit Git-free source/runtime validation for the installed Workbench.

Source checkouts retain Git validation. The evaluator carries immutable files,
canonical runtime inputs and the exact committed LFS pointers. Its externally
verified archive hash remains a separate custody requirement.
"""
from __future__ import annotations
import hashlib
import json
from pathlib import Path, PurePosixPath
import re

PROGRAMME = "WORKBENCH-PRODUCTION-COMPLETION-002"
MANIFEST = "candidate-manifest.json"
SHA256 = re.compile(r"[0-9a-f]{64}")
SHA1 = re.compile(r"[0-9a-f]{40}")
LFS = re.compile(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n")
RUNTIME_MANIFESTS = (
    "godot/addons/cybersand_native/runtime-provenance.json",
    "godot/addons/godot-rapier2d/runtime-provenance.windows.json",
)


def need(condition, message):
    if not condition:
        raise ValueError(message)


def digest(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def declared_path(root, relative):
    need(isinstance(relative, str) and bool(relative), "Empty package inventory path")
    path = PurePosixPath(relative)
    need(not path.is_absolute() and "\\" not in relative and ":" not in relative
         and all(part not in ("", ".", "..") for part in relative.split("/")),
         "Invalid package inventory path: " + relative)
    actual = root / relative
    need(not actual.is_symlink() and actual.resolve().is_relative_to(root.resolve()),
         "Package inventory path leaves its installation: " + relative)
    return actual


def verify(root):
    root = Path(root).resolve()
    need(not (root / MANIFEST).is_symlink(), "Package manifest must be a regular file")
    identity = json.loads((root / MANIFEST).read_bytes())
    need(identity.get("programme") == PROGRAMME
         and identity.get("schema") == "art-workbench-final-evaluator-v1",
         "This qualification requires the production Workbench evaluator")
    need(identity.get("status") == "Draft/HOLD" and identity.get("automatic_model_requests") is False,
         "Unexpected evaluator disposition or model operation")
    for key in ("source_commit", "source_tree"):
        need(isinstance(identity.get(key), str) and SHA1.fullmatch(identity[key]), "Missing exact package " + key)
    files = identity.get("files_sha256")
    need(isinstance(files, dict) and bool(files) and MANIFEST not in files, "Missing immutable package inventory")
    for relative, expected in files.items():
        path = declared_path(root, relative)
        need(isinstance(expected, str) and SHA256.fullmatch(expected), "Invalid package digest: " + relative)
        need(path.is_file() and digest(path) == expected, "Packaged file changed: " + relative)
    source_files = identity.get("source_files_sha256")
    need(isinstance(source_files, dict) and bool(source_files), "Missing committed source input inventory")
    for relative, expected in source_files.items():
        need(files.get(relative) == expected, "Committed source input is not immutable: " + relative)
    return identity


def source_identity(root):
    identity = verify(root)
    return {key: identity[key] for key in ("source_commit", "source_tree")}


def runtime(root, target="windows"):
    need(target == "windows", "The portable Workbench evaluator is a Windows package")
    root = Path(root).resolve()
    identity = verify(root)
    pointers = identity.get("committed_runtime_pointers")
    need(isinstance(pointers, dict), "Missing committed runtime pointers")
    records = {}
    for relative in RUNTIME_MANIFESTS:
        need(relative in identity["files_sha256"], "Runtime manifest is absent from inventory")
        manifest = json.loads(declared_path(root, relative).read_bytes())
        inputs = manifest.get("source_inputs")
        need(isinstance(inputs, dict) and bool(inputs), "Runtime source input perimeter is missing")
        for name, expected in inputs.items():
            path = declared_path(root, name)
            need(name in identity["source_files_sha256"], "Runtime input lacks committed custody: " + name)
            actual = hashlib.sha256(path.read_bytes().replace(b"\r\n", b"\n")).hexdigest()
            need(actual == expected, "Retained runtime input changed: " + name)
        artifact = manifest["artifact"]
        payload = declared_path(root, artifact)
        need(identity["files_sha256"].get(artifact) == manifest["sha256"]
             and payload.stat().st_size == manifest["size"], "Runtime payload differs from retained provenance")
        record = pointers.get(artifact)
        need(isinstance(record, dict) and isinstance(record.get("pointer_utf8"), str),
             "Missing exact committed pointer: " + artifact)
        raw = record["pointer_utf8"].encode("utf-8")
        pointer = LFS.fullmatch(raw)
        need(pointer and hashlib.sha256(raw).hexdigest() == record.get("pointer_sha256")
             and pointer[1].decode() == record.get("oid_sha256") == manifest["sha256"]
             and int(pointer[2]) == record.get("size") == manifest["size"],
             "Runtime no longer matches its recorded committed LFS pointer")
        records[relative] = {"manifest_sha256": digest(root / relative), "artifact": artifact,
                            "sha256": manifest["sha256"], "bytes": manifest["size"],
                            "build_commit": manifest.get("build_commit", manifest.get("source_commit")),
                            "unchanged_source_inputs": len(inputs)}
    return records


def engine_identity(root, engine):
    root, engine = Path(root).resolve(), Path(engine).resolve()
    identity = verify(root)
    need(engine.is_relative_to(root), "Extracted qualification must execute its shipped engine")
    name = engine.relative_to(root).as_posix()
    need(name in ("Godot_v4.7-stable_win64_console.exe", "Godot_v4.7-stable_win64.exe")
         and identity["files_sha256"].get(name) == digest(engine),
         "Extracted qualification engine differs from the immutable package")
    return identity
