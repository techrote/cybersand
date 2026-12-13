"""Lossless, bounded multipart storage for immutable research archives.

The original archive SHA-256 remains the authority. If a parts manifest exists,
the reader always requires its parts: a stale local flat file cannot mask a
missing or corrupt published part. This module needs only the standard library.
"""
from __future__ import annotations

from contextlib import contextmanager
import hashlib
import json
from pathlib import Path
import re
import tempfile

SCHEMA = "cybersand.megaflora-performance.multipart-archive.v1"
PART_BYTES = 4 * 1024 * 1024
MAX_ARCHIVE_BYTES = 1024 * 1024 * 1024
MAX_MANIFEST_BYTES = 1024 * 1024


def require(condition, message):
    if not condition:
        raise ValueError("evidence archive: " + message)


def digest(path):
    result = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            result.update(block)
    return result.hexdigest()


def manifest_path(archive):
    return archive.with_name(archive.name + ".parts.json")


def read_manifest(archive):
    path = manifest_path(archive)
    require(path.is_file() and not path.is_symlink(), "parts manifest is not a regular file")
    require(path.stat().st_size <= MAX_MANIFEST_BYTES, "parts manifest exceeds its bound")
    value = json.loads(path.read_text(encoding="utf-8"))
    require(isinstance(value, dict) and value.get("schema") == SCHEMA, "parts schema differs")
    require(value.get("original_name") == archive.name, "manifest belongs to another archive")
    size, part_bytes = value.get("original_bytes"), value.get("part_bytes")
    require(type(size) is int and 0 < size <= MAX_ARCHIVE_BYTES, "invalid original archive size")
    require(type(part_bytes) is int and 0 < part_bytes <= PART_BYTES, "invalid part size bound")
    require(isinstance(value.get("original_sha256"), str) and
            re.fullmatch(r"[0-9a-f]{64}", value["original_sha256"]) is not None,
            "original archive digest is missing")
    parts = value.get("parts")
    require(isinstance(parts, list) and len(parts) == (size + part_bytes - 1) // part_bytes,
            "part coverage differs")
    for index, part in enumerate(parts, 1):
        require(isinstance(part, dict) and part.get("file") == f"{archive.name}.part-{index:04d}",
                "part path or ordering differs")
        require(type(part.get("bytes")) is int and
                part["bytes"] == min(part_bytes, size - (index - 1) * part_bytes),
                "part extent differs")
        require(isinstance(part.get("sha256"), str) and
                re.fullmatch(r"[0-9a-f]{64}", part["sha256"]) is not None,
                "part digest is missing")
    return value


@contextmanager
def open_archive(archive, expected_sha256=None, expected_bytes=None, *, temporary_directory=None):
    """Yield a seekable verified original byte stream; never use a stale fallback."""
    archive = Path(archive)
    descriptor = manifest_path(archive)
    if descriptor.exists() or descriptor.is_symlink():
        value = read_manifest(archive)
        require(expected_sha256 is None or value["original_sha256"] == expected_sha256,
                "original digest differs from the evidence receipt")
        require(expected_bytes is None or value["original_bytes"] == expected_bytes,
                "original size differs from the evidence receipt")
        # Validate every named part before constructing a temporary byte stream.
        for part in value["parts"]:
            path = archive.parent / part["file"]
            require(path.is_file() and not path.is_symlink(), "missing or linked part: " + part["file"])
            require(path.stat().st_size == part["bytes"], "part length differs: " + part["file"])
        with tempfile.TemporaryFile(mode="w+b", dir=temporary_directory) as output:
            whole = hashlib.sha256()
            for part in value["parts"]:
                current = hashlib.sha256()
                count = 0
                with (archive.parent / part["file"]).open("rb") as source:
                    for block in iter(lambda: source.read(1024 * 1024), b""):
                        count += len(block)
                        require(count <= part["bytes"], "part grew while being read")
                        current.update(block)
                        whole.update(block)
                        output.write(block)
                require(count == part["bytes"] and current.hexdigest() == part["sha256"],
                        "part content differs: " + part["file"])
            require(output.tell() == value["original_bytes"] and
                    whole.hexdigest() == value["original_sha256"], "reconstructed original archive differs")
            output.seek(0)
            yield output
        return
    require(archive.is_file() and not archive.is_symlink(), "original archive is missing or linked")
    size = archive.stat().st_size
    require(0 < size <= MAX_ARCHIVE_BYTES and (expected_bytes is None or size == expected_bytes),
            "original archive size differs")
    with archive.open("rb") as source:
        whole = hashlib.sha256()
        count = 0
        for block in iter(lambda: source.read(1024 * 1024), b""):
            count += len(block)
            require(count <= size, "original archive grew while being read")
            whole.update(block)
        require(count == size, "original archive shrank while being read")
        require(expected_sha256 is None or whole.hexdigest() == expected_sha256,
                "original archive digest differs")
        source.seek(0)
        yield source


def segment_archive(archive, *, part_bytes=PART_BYTES):
    """Create immutable parts beside an existing original; do not delete it."""
    archive = Path(archive)
    require(archive.is_file() and not archive.is_symlink(), "original archive must be a regular file")
    require(type(part_bytes) is int and 0 < part_bytes <= PART_BYTES, "part size exceeds the transport bound")
    size = archive.stat().st_size
    require(0 < size <= MAX_ARCHIVE_BYTES, "original archive size exceeds its bound")
    descriptor = manifest_path(archive)
    require(not descriptor.exists(), "existing parts manifest is immutable")
    names = [archive.with_name(f"{archive.name}.part-{index:04d}")
             for index in range(1, (size + part_bytes - 1) // part_bytes + 1)]
    require(not any(path.exists() for path in names), "existing archive parts are immutable")
    parts = []
    whole = hashlib.sha256()
    with archive.open("rb") as source:
        for path in names:
            block = source.read(part_bytes)
            require(bool(block), "original archive changed during segmentation")
            with path.open("xb") as target:
                target.write(block)
            whole.update(block)
            parts.append({"file": path.name, "bytes": len(block),
                          "sha256": hashlib.sha256(block).hexdigest()})
        require(source.read(1) == b"", "original archive grew during segmentation")
    require(sum(part["bytes"] for part in parts) == size, "original archive size changed")
    value = {"schema": SCHEMA, "original_name": archive.name, "original_bytes": size,
             "original_sha256": whole.hexdigest(), "part_bytes": part_bytes, "parts": parts,
             "scope": "Transport representation only; concatenated original archive bytes are unchanged."}
    with descriptor.open("x", encoding="utf-8") as target:
        json.dump(value, target, indent=2, sort_keys=True)
        target.write("\n")
    # This path deliberately prefers the parts, although the original remains.
    with open_archive(archive, value["original_sha256"], size):
        # Opening verifies all parts and the complete digest with bounded reads.
        pass
    return descriptor
