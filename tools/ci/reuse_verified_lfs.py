#!/usr/bin/env python3
"""Materialize retained LFS objects in a pristine checkout without a network fetch.

This source was reconstructed after executor loss. Its qualification belongs to
these exact bytes; the earlier helper's successful rehearsal remains separate.
"""
from pathlib import Path, PurePosixPath
import argparse
import hashlib
import json
import re
import subprocess


POINTER = re.compile(
    rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n"
)


def git(root: Path, *args: str, **kwargs) -> bytes:
    return subprocess.check_output(
        ["git", *args], cwd=root, stderr=subprocess.PIPE, timeout=120, **kwargs
    )


def digest(path: Path) -> str:
    value = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            value.update(block)
    return value.hexdigest()


def reuse(source: Path, destination: Path, expected_source: str, paths: list[str]) -> dict:
    source = source.resolve()
    destination = destination.resolve()
    if source == destination:
        raise ValueError("Source and destination must be separate checkouts")
    if re.fullmatch(r"[0-9a-f]{40}", expected_source) is None:
        raise ValueError("Expected selected source must be one complete commit ID")
    if not paths or len(paths) != len(set(paths)):
        raise ValueError("Provide a nonempty set of unique literal relative paths")
    for name in paths:
        relative = PurePosixPath(name)
        if (
            not name
            or name.startswith("-")
            or "\\" in name
            or ":" in name
            or relative.is_absolute()
            or relative.as_posix() != name
            or "." in relative.parts
            or ".." in relative.parts
        ):
            raise ValueError("Only literal relative file paths may be reused")
    for root in (source, destination):
        if git(root, "rev-parse", "HEAD").decode("ascii").strip() != expected_source:
            raise ValueError("Both checkouts must match the selected source")

    # Do not write-tree: sparse partial checkouts may lack unrelated tree blobs.
    index_before = git(destination, "ls-files", "--stage", "-z")
    verified = []
    for name in paths:
        pointer = git(source, "show", "HEAD:" + name)
        if pointer != git(destination, "show", "HEAD:" + name):
            raise ValueError("Committed LFS pointers differ: " + name)
        match = POINTER.fullmatch(pointer)
        if match is None:
            raise ValueError("Committed file is not a canonical LFS pointer: " + name)
        donor = source / name
        target = destination / name
        for root, candidate in ((source, donor), (destination, target)):
            if (
                candidate.is_symlink()
                or not candidate.is_file()
                or not candidate.resolve().is_relative_to(root)
            ):
                raise ValueError("Reuse requires regular files inside their checkout: " + name)
        expected_hash = match.group(1).decode("ascii")
        expected_bytes = int(match.group(2))
        if donor.stat().st_size != expected_bytes or digest(donor) != expected_hash:
            raise ValueError("Donor bytes differ from the committed LFS pointer: " + name)
        if target.read_bytes() != pointer:
            raise ValueError("Destination must still contain its pristine LFS pointer: " + name)
        if git(destination, "show", ":" + name) != pointer:
            raise ValueError("Destination staged LFS pointer differs: " + name)
        verified.append((name, donor, target, pointer, expected_hash, expected_bytes))

    # The clean filter stores verified bytes in this checkout's LFS object store.
    # Passing the actual donor filename is required for correct input-size handling.
    git(destination, "lfs", "install", "--local")
    for name, donor, target, pointer, expected_hash, expected_bytes in verified:
        with donor.open("rb") as stream:
            cleaned = git(destination, "lfs", "clean", "--", str(donor), stdin=stream)
        if cleaned != pointer:
            raise ValueError("LFS clean did not return the committed pointer: " + name)

    # Normal LFS checkout records materialization coherently with the Git index.
    git(destination, "lfs", "checkout", *paths)
    objects = []
    for name, donor, target, pointer, expected_hash, expected_bytes in verified:
        if target.stat().st_size != expected_bytes or digest(target) != expected_hash:
            raise ValueError("Materialized destination differs from retained bytes: " + name)
        if git(destination, "show", ":" + name) != pointer:
            raise ValueError("Staged source changed during materialization: " + name)
        objects.append(
            {
                "path": name,
                "sha256": expected_hash,
                "bytes": expected_bytes,
                "pointer_sha256": hashlib.sha256(pointer).hexdigest(),
            }
        )
    if git(destination, "ls-files", "--stage", "-z") != index_before:
        raise ValueError("Materialization changed staged source entries")
    if git(destination, "status", "--porcelain=v1", "--", *paths):
        raise ValueError("Materialized files are not clean against the selected source")
    for root in (source, destination):
        if git(root, "rev-parse", "HEAD").decode("ascii").strip() != expected_source:
            raise ValueError("A checkout changed from the selected source during reuse")

    return {
        "schema": "workbench-verified-lfs-reuse-v1",
        "passed": True,
        "source_commit": expected_source,
        "source_tree": git(destination, "rev-parse", "HEAD^{tree}").decode("ascii").strip(),
        "index_entries_sha256": hashlib.sha256(index_before).hexdigest(),
        "staged_source_unchanged": True,
        "objects": objects,
        "network_fetch": False,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--destination", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--include", action="append", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = reuse(args.source, args.destination, args.expected_source, args.include)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result, sort_keys=True))


if __name__ == "__main__":
    main()
