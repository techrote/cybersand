#!/usr/bin/env python3
"""Lossless transport for oversized raw CI logs, without changing their seals.

Original files and case receipts remain untouched. A fresh upload directory
contains bounded log parts; the authenticated downloader restores the original
bytes before the existing qualification readers run. This is not qualification.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
from pathlib import Path, PurePosixPath
import re
import stat
import tempfile
import time

MAX_ARCHIVE = 256 * 1024 * 1024
MAX_EXPANDED = 1024 * 1024 * 1024
MAX_MEMBERS = 65536
CHUNK_BYTES = 64 * 1024 * 1024
BUFFER_BYTES = 64 * 1024
MAX_MANIFEST = 1024 * 1024
MANIFEST = "cybersand-log-chunks.json"
PARTS = "cybersand-log-chunks"
SCHEMA = "cybersand-lossless-log-chunks-v1"


def require(value, message):
    if not value:
        raise ValueError(message)


def check_deadline(until):
    if until is not None:
        require(type(until) in (int, float) and math.isfinite(until), "Invalid transport deadline")
        require(time.monotonic() < until, "Artifact transport exhausted its shared deadline")


def safe_path(name):
    require(isinstance(name, str) and bool(name), "Missing transport member path")
    path = PurePosixPath(name)
    require(not path.is_absolute() and path.as_posix() == name and
            not any(value in name for value in ("\\", ":", "\0")) and
            all(part not in ("", ".", "..") for part in path.parts), "Unsafe transport member path")
    for part in path.parts:
        device = part.split(".", 1)[0].rstrip(" .").upper()
        require(not part.endswith((".", " ")) and
                not any(ord(char) < 32 or char in '<>"|?*' for char in part) and
                device not in {"CON", "PRN", "AUX", "NUL", "CONIN$", "CONOUT$"} and
                not re.fullmatch(r"(?:COM|LPT)[0-9¹²³]", device), "Nonportable transport path component")
    return path


def reserved(name):
    first = PurePosixPath(name).parts[0].casefold()
    return first in (MANIFEST.casefold(), PARTS.casefold())


def validate_namespace(names, directories=(), until=None):
    aliases = {}
    files = {name.casefold() for name in names}
    directories = set(directories)
    require(len(files) == len(names), "Aliased transport file paths")
    for name in (*names, *sorted(directories)):
        check_deadline(until)
        path = safe_path(name)
        if name in directories:
            require(name.casefold() not in files, "Transport file/directory path collision")
        for current in (path, *path.parents):
            check_deadline(until)
            if current.as_posix() == ".":
                continue
            key, value = current.as_posix().casefold(), current.as_posix()
            require(key not in aliases or aliases[key] == value, "Aliased transport directory path")
            aliases[key] = value
        require(all(parent.as_posix().casefold() not in files for parent in path.parents
                    if parent.as_posix() != "."), "Transport file/directory path collision")


def signature(info):
    return (info.st_dev, info.st_ino, info.st_mode, info.st_size, info.st_mtime_ns, info.st_ctime_ns)


def require_source_signature(expected, observed_info, path, phase):
    """Retain bounded mismatch facts without relaxing the source guard."""
    observed = signature(observed_info)
    if observed == expected:
        return
    fields = ("st_dev", "st_ino", "st_mode", "st_size", "st_mtime_ns", "st_ctime_ns")
    detail = {"name": path.name, "expected": dict(zip(fields, expected)),
              "observed": dict(zip(fields, observed)),
              "observed_birthtime_ns": getattr(observed_info, "st_birthtime_ns", None)}
    try:
        current = path.lstat()
        detail.update(current_path=dict(zip(fields, signature(current))),
                      current_path_birthtime_ns=getattr(current, "st_birthtime_ns", None))
    except OSError as error:
        detail["current_path_error"] = {"type": type(error).__name__, "errno": error.errno}
    raise ValueError("Upload input " + phase + "; signature_diagnostic=" +
                     json.dumps(detail, sort_keys=True, separators=(",", ":")))


def require_same_file(path_info, handle_info):
    require(stat.S_ISREG(path_info.st_mode) and stat.S_ISREG(handle_info.st_mode),
            "Nonregular upload input")
    require(os.path.samestat(path_info, handle_info), "Upload path and handle identities differ")


def collect(root, includes, until):
    """Select exactly the original upload roots; refuse links and aliases."""
    require(includes and len(includes) <= 64, "Select explicit upload paths")
    files, aliases = {}, set()
    for relative in includes:
        path = root if relative == "." else root.joinpath(*safe_path(relative).parts)
        require(path.exists() and not path.is_symlink(), "Missing or symlinked upload input")
        for parent in path.parents:
            if parent == root:
                break
            require(not parent.is_symlink(), "Symlinked upload input parent")
        pending = [path]
        while pending:
            check_deadline(until)
            current = pending.pop()
            info = current.lstat()
            require(not stat.S_ISLNK(info.st_mode), "Symlinked upload input")
            if stat.S_ISDIR(info.st_mode):
                pending.extend(sorted(current.iterdir(), reverse=True))
                continue
            require(stat.S_ISREG(info.st_mode), "Nonregular upload input")
            name = current.relative_to(root).as_posix()
            safe_path(name)
            require(not reserved(name), "Upload input occupies reserved log transport namespace")
            require(name.casefold() not in aliases, "Overlapping or aliased upload inputs")
            require(len(files) < MAX_MEMBERS, "Upload member count exceeds bound")
            aliases.add(name.casefold())
            # Keep both complete signatures. CPython 3.12 on Windows exposes birth
            # time through lstat().st_ctime_ns and change time through fstat().
            # Compare each API with itself; bind both to the same regular file.
            with current.open("rb") as source:
                handle_info = os.fstat(source.fileno())
                require_same_file(info, handle_info)
                require_source_signature(signature(handle_info), os.fstat(source.fileno()), current,
                                         "handle changed during collection")
            path_info = current.lstat()
            require_source_signature(signature(info), path_info, current, "path changed during collection")
            require_same_file(path_info, handle_info)
            files[name] = {"path": signature(info), "handle": signature(handle_info)}
    require(files, "Upload selection contains no files")
    validate_namespace(list(files), until=until)
    return dict(sorted(files.items()))


def copy_exact(source, target, size, until, whole=None):
    """Copy a declared byte span with bounded memory and a shared deadline."""
    digest = hashlib.sha256()
    remaining = size
    while remaining:
        check_deadline(until)
        data = source.read(min(BUFFER_BYTES, remaining))
        require(data and len(data) <= remaining, "Transport input ended before its declared size")
        require(target.write(data) == len(data), "Incomplete transport output write")
        digest.update(data)
        if whole is not None:
            whole.update(data)
        remaining -= len(data)
    check_deadline(until)
    return digest.hexdigest()


def part_name(log, index):
    key = hashlib.sha256(log.encode("utf-8")).hexdigest()
    return f"{PARTS}/{key}/{index:06d}.part"


def pack(root, includes, output, *, until):
    """Atomically publish new transport files, preserving every source file."""
    check_deadline(until)
    root, output = Path(root), Path(output)
    require(root.is_dir() and not root.is_symlink(), "Upload root must be a real directory")
    root = root.resolve()
    require(not output.exists() and not output.is_symlink(), "Transport output already exists")
    output = output.resolve()
    for relative in includes:
        selected = root if relative == "." else root.joinpath(*safe_path(relative).parts)
        require(not output.is_relative_to(selected), "Transport output overlaps selected source inputs")
    original = collect(root, includes, until)
    original_bytes = sum(value["handle"][3] for value in original.values())
    require(original_bytes <= MAX_EXPANDED, "Expanded artifact exceeds bound before transport")
    for name, facts in original.items():
        require(facts["handle"][3] <= MAX_ARCHIVE or name.endswith(".log"), "Oversized non-log input cannot be segmented")
        if facts["handle"][3] > MAX_ARCHIVE:
            # The existing uploader excludes hidden files. Visible transport
            # parts must not promote a previously excluded private log.
            require(all(not part.startswith(".") for part in PurePosixPath(name).parts),
                    "Oversized hidden logs require explicit upload-policy review")
    output.parent.mkdir(parents=True, exist_ok=True)
    logs, physical_files = [], 0
    manifest_raw = b""
    with tempfile.TemporaryDirectory(prefix=".log-transport-", dir=output.parent) as temporary:
        stage = Path(temporary) / "payload"
        stage.mkdir()
        for name, facts in original.items():
            path = root.joinpath(*PurePosixPath(name).parts)
            check_deadline(until)
            path_info = path.lstat()
            require_source_signature(facts["path"], path_info, path, "path changed before transport")
            with path.open("rb") as source:
                handle_info = os.fstat(source.fileno())
                require_same_file(path_info, handle_info)
                require_source_signature(facts["handle"], handle_info, path, "handle changed before transport")
                size = facts["handle"][3]
                if size > MAX_ARCHIVE:
                    whole, chunks = hashlib.sha256(), []
                    for index, offset in enumerate(range(0, size, CHUNK_BYTES)):
                        member = part_name(name, index)
                        target = stage / member
                        target.parent.mkdir(parents=True, exist_ok=True)
                        count = min(CHUNK_BYTES, size - offset)
                        with target.open("xb") as stream:
                            digest = copy_exact(source, stream, count, until, whole)
                        chunks.append({"path": member, "bytes": count, "sha256": digest})
                    logs.append({"path": name, "bytes": size, "sha256": whole.hexdigest(), "chunks": chunks})
                    physical_files += len(chunks)
                else:
                    target = stage / name
                    target.parent.mkdir(parents=True, exist_ok=True)
                    with target.open("xb") as stream:
                        copy_exact(source, stream, size, until)
                    physical_files += 1
                require(not source.read(1), "Upload input changed during transport")
                handle_info = os.fstat(source.fileno())
                require_source_signature(facts["handle"], handle_info, path, "handle changed during transport")
            path_info = path.lstat()
            require_source_signature(facts["path"], path_info, path, "path was replaced during transport")
            require_same_file(path_info, handle_info)
        if logs:
            manifest_raw = (json.dumps({"schema": SCHEMA, "chunk_bytes": CHUNK_BYTES, "logs": logs},
                                       sort_keys=True, separators=(",", ":")) + "\n").encode()
            require(len(manifest_raw) <= min(MAX_MANIFEST, MAX_ARCHIVE), "Log transport manifest exceeds bound")
            (stage / MANIFEST).write_bytes(manifest_raw)
            physical_files += 1
        require(original_bytes + len(manifest_raw) <= MAX_EXPANDED, "Expanded artifact including manifest exceeds bound")
        require(physical_files <= MAX_MEMBERS, "Transport member count exceeds bound")
        require(collect(root, includes, until) == original, "Upload input inventory changed during transport")
        check_deadline(until)
        require(not output.exists(), "Transport output appeared during publication")
        stage.rename(output)
    return {"schema": SCHEMA, "status": "packed", "source_files": len(original),
            "source_bytes": original_bytes, "transport_files": physical_files,
            "transport_bytes": original_bytes + len(manifest_raw), "segmented_logs": len(logs),
            "manifest_sha256": hashlib.sha256(manifest_raw).hexdigest() if logs else None,
            "scope": "Lossless transport only; original case receipts, logs and qualification predicates unchanged"}


def strict_json(raw):
    def pairs(values):
        result = {}
        for key, value in values:
            require(key not in result, "Duplicate log transport manifest key")
            result[key] = value
        return result
    def constant(value):
        raise ValueError("Nonfinite log transport manifest value")
    return json.loads(raw.decode("utf-8"), object_pairs_hook=pairs, parse_constant=constant)


def restore(archive, destination, *, until=None, max_member=None, max_expanded=None):
    """Restore validated ZIP parts directly to logs, without a second part tree.

    The caller validates the complete ZIP directory with its original limits
    first, and owns unpublished staging. Return None for a legacy plain archive.
    """
    check_deadline(until)
    max_member = MAX_ARCHIVE if max_member is None else max_member
    max_expanded = MAX_EXPANDED if max_expanded is None else max_expanded
    members = archive.infolist()
    files = {member.filename: member for member in members if not member.is_dir()}
    reserved_members = [member.filename for member in members if reserved(member.filename.rstrip("/"))]
    if not reserved_members:
        return None
    require(MANIFEST in files, "Log transport parts have no exact manifest")
    require(files[MANIFEST].file_size <= min(MAX_MANIFEST, max_member), "Log transport manifest exceeds bound")
    manifest = strict_json(archive.read(files[MANIFEST]))
    check_deadline(until)
    require(isinstance(manifest, dict) and set(manifest) == {"schema", "chunk_bytes", "logs"} and
            manifest["schema"] == SCHEMA and type(manifest["chunk_bytes"]) is int and
            manifest["chunk_bytes"] == CHUNK_BYTES, "Invalid log transport schema or chunk bound")
    logs = manifest["logs"]
    require(isinstance(logs, list) and bool(logs), "Missing segmented log inventory")
    chunks, targets, target_names = {}, set(), []
    for row in logs:
        require(isinstance(row, dict) and set(row) == {"path", "bytes", "sha256", "chunks"}, "Invalid segmented log record")
        name = row["path"]
        safe_path(name)
        require(name.endswith(".log") and not reserved(name), "Only ordinary raw log paths may be restored")
        require(name.casefold() not in targets, "Duplicate or aliased restored log path")
        targets.add(name.casefold())
        target_names.append(name)
        require(type(row["bytes"]) is int and max_member < row["bytes"] <= max_expanded,
                "Invalid restored log size")
        require(isinstance(row["sha256"], str) and re.fullmatch(r"[0-9a-f]{64}", row["sha256"]), "Invalid original log SHA256")
        parts = row["chunks"]
        require(isinstance(parts, list) and len(parts) == (row["bytes"] + CHUNK_BYTES - 1) // CHUNK_BYTES,
                "Incomplete segmented log part count")
        for index, part in enumerate(parts):
            require(isinstance(part, dict) and set(part) == {"path", "bytes", "sha256"}, "Invalid log part record")
            expected = part_name(name, index)
            count = min(CHUNK_BYTES, row["bytes"] - index * CHUNK_BYTES)
            require(part["path"] == expected and expected in files and expected not in chunks,
                    "Missing, reordered or aliased log part")
            require(type(part["bytes"]) is int and part["bytes"] == count and count <= max_member and
                    files[expected].file_size == count, "Log part size differs")
            require(isinstance(part["sha256"], str) and re.fullmatch(r"[0-9a-f]{64}", part["sha256"]), "Invalid log part SHA256")
            chunks[expected] = part
    require(target_names == sorted(target_names), "Segmented log inventory is not canonical")
    require({name for name in files if reserved(name)} == {MANIFEST, *chunks}, "Undeclared log transport member")
    allowed_directories = {parent.as_posix() for name in chunks for parent in PurePosixPath(name).parents
                           if parent.as_posix() != "."}
    require(all(not member.is_dir() or member.filename.rstrip("/") in allowed_directories
                for member in members if reserved(member.filename.rstrip("/"))), "Undeclared log transport directory")
    ordinary = {name: member for name, member in files.items() if not reserved(name)}
    logical = list(ordinary) + target_names
    ordinary_directories = [member.filename.rstrip("/") for member in members
                            if member.is_dir() and not reserved(member.filename.rstrip("/"))]
    validate_namespace(logical, ordinary_directories, until=until)
    require(sum(member.file_size for member in members) <= max_expanded and
            sum(member.file_size for member in ordinary.values()) + sum(row["bytes"] for row in logs) <= max_expanded,
            "Expanded artifact or restored logical inventory exceeds bound")
    destination = Path(destination)
    destination.mkdir(parents=True, exist_ok=True)
    for name in ordinary_directories:
        (destination / name).mkdir(parents=True, exist_ok=True)
    for name, member in ordinary.items():
        target = destination / name
        target.parent.mkdir(parents=True, exist_ok=True)
        with archive.open(member) as source, target.open("xb") as output:
            copy_exact(source, output, member.file_size, until)
            require(not source.read(1), "ZIP member exceeds declared bytes")
    for row in logs:
        check_deadline(until)
        target = destination / row["path"]
        target.parent.mkdir(parents=True, exist_ok=True)
        whole = hashlib.sha256()
        with target.open("xb") as output:
            for part in row["chunks"]:
                with archive.open(files[part["path"]]) as source:
                    digest = copy_exact(source, output, part["bytes"], until, whole)
                    require(not source.read(1), "ZIP log part exceeds declared bytes")
                require(digest == part["sha256"], "Log part SHA256 differs")
        require(target.stat().st_size == row["bytes"] and whole.hexdigest() == row["sha256"],
                "Original log size or SHA256 differs after restoration")
    check_deadline(until)
    return len(logical)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", required=True, type=Path)
    parser.add_argument("--include", dest="includes", required=True, action="append")
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--allowance-seconds", required=True, type=float)
    args = parser.parse_args()
    try:
        require(math.isfinite(args.allowance_seconds) and args.allowance_seconds > 0, "Invalid transport allowance")
        result = pack(args.root, args.includes, args.output, until=time.monotonic() + args.allowance_seconds)
    except (OSError, ValueError) as error:
        print("Log transport refused: " + str(error))
        return 1
    print(json.dumps(result, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
