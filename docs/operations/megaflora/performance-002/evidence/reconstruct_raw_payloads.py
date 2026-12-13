#!/usr/bin/env python3
"""Reconstruct the exact retained archive from authenticated transport segments.

This changes evidence storage only. It does not rerun or relabel native tests.
Existing files are verified and never replaced with different bytes.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path


def sha256(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def blob_sha(raw: bytes) -> str:
    return hashlib.sha1(b"blob " + str(len(raw)).encode("ascii") + b"\0" + raw).hexdigest()


def reconstruct(manifest_path: Path, output: Path | None = None, *, verify_only: bool = False) -> dict:
    if manifest_path.is_symlink():
        raise ValueError("Segment manifest must be a regular source file")
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    if manifest.get("schema") != "cybersand.evidence-segmented-archive.v1":
        raise ValueError("Unsupported segmented evidence contract")
    root, original = manifest_path.parent, manifest["original"]
    parts = manifest["parts"]
    if not isinstance(parts, list) or not parts or [row.get("ordinal") for row in parts] != list(range(1, len(parts) + 1)):
        raise ValueError("Segment order or inventory is incomplete")
    names, pieces = set(), []
    for row in parts:
        name = row.get("file")
        if not isinstance(name, str) or Path(name).name != name or name in (".", "..") or "\\" in name or ":" in name or name in names:
            raise ValueError("Segment filename is unsafe or duplicated")
        names.add(name)
        path = root / name
        if path.is_symlink() or not path.is_file():
            raise ValueError("Segment is missing or aliased: " + name)
        raw = path.read_bytes()
        if len(raw) != row["bytes"] or sha256(raw) != row["sha256"] or blob_sha(raw) != row["git_blob_sha"]:
            raise ValueError("Segment identity differs: " + name)
        pieces.append(raw)
    raw = b"".join(pieces)
    if len(raw) != original["bytes"] or sha256(raw) != original["sha256"] or blob_sha(raw) != original["git_blob_sha"]:
        raise ValueError("Reconstructed archive differs from the original immutable blob")
    destination = output if output is not None else root / Path(original["repository_path"]).name
    created = False
    if not verify_only:
        if destination.is_symlink():
            raise ValueError("Output must not be a symlink")
        if destination.exists():
            if not destination.is_file() or destination.read_bytes() != raw:
                raise ValueError("Existing output differs; it will not be overwritten")
        else:
            destination.parent.mkdir(parents=True, exist_ok=True)
            with destination.open("xb") as stream:
                stream.write(raw)
            created = True
    return {"status": "passed", "source_commit": manifest["original_commit"],
            "original_tree": manifest["original_tree"], "archive_sha256": sha256(raw),
            "archive_git_blob_sha": blob_sha(raw), "archive_bytes": len(raw),
            "ordered_parts": len(parts), "output_created": created,
            "output": None if verify_only else str(destination), "native_execution_repeated": False}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", type=Path, default=Path(__file__).with_name("raw-payloads.segments.json"))
    parser.add_argument("--output", type=Path)
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    print(json.dumps(reconstruct(args.manifest, args.output, verify_only=args.verify_only), indent=2))


if __name__ == "__main__":
    main()
