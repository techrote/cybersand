#!/usr/bin/env python3
"""Authenticate retained performance evidence and optionally materialize a campaign.

The shared payload archive stores identical file bytes once. Every original
logical path, size and SHA-256 remains in its campaign inventory. This utility
checks all outer archives and all payloads before writing a requested campaign.
It is an evidence reader, not native runtime or application qualification.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import re
import tarfile


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def relative_file(value: object) -> str:
    if not isinstance(value, str) or not value or "\\" in value or ":" in value or "\x00" in value:
        raise ValueError("Invalid evidence path")
    path = PurePosixPath(value)
    if not path.parts or path.is_absolute() or ".." in path.parts or path.as_posix() != value:
        raise ValueError("Evidence path is not a canonical relative file")
    return value


def authenticated_archive(root: Path, row: dict) -> bytes:
    name = relative_file(row["path"])
    raw = (root / name).read_bytes()
    if len(raw) != row["bytes"] or digest(raw) != row["sha256"]:
        raise ValueError("Outer evidence identity differs: " + name)
    return raw


def regular_members(raw: bytes) -> dict[str, bytes]:
    result = {}
    with tarfile.open(fileobj=io.BytesIO(raw), mode="r:gz") as archive:
        for member in archive:
            name = relative_file(member.name)
            if not member.isfile() or name in result:
                raise ValueError("Evidence archive contains a non-file or duplicate")
            stream = archive.extractfile(member)
            if stream is None:
                raise ValueError("Missing evidence member stream")
            data = stream.read()
            if len(data) != member.size:
                raise ValueError("Incomplete evidence member")
            result[name] = data
    return result


def authenticate(root: Path) -> tuple[dict, dict[str, bytes], dict[str, list[dict]]]:
    manifest = json.loads((root / "manifest.json").read_text())
    payload_row = manifest["payload_archive"]
    members = regular_members(authenticated_archive(root, payload_row))
    payloads = {}
    for name, raw in members.items():
        if not re.fullmatch(r"blobs/[0-9a-f]{64}", name):
            raise ValueError("Invalid shared payload identity")
        expected = name.removeprefix("blobs/")
        if digest(raw) != expected:
            raise ValueError("Shared payload bytes differ from identity")
        payloads[expected] = raw
    if len(payloads) != payload_row["unique_files"] or sum(map(len, payloads.values())) != payload_row["uncompressed_file_bytes"]:
        raise ValueError("Shared payload inventory differs")
    campaigns = {}
    used = set()
    for row in manifest["archives"]:
        name = relative_file(row["path"])
        if name in campaigns or row.get("requires") != payload_row["path"]:
            raise ValueError("Duplicate campaign or unsupported payload dependency")
        files = regular_members(authenticated_archive(root, row))
        if set(files) != {"archive-inventory.json", "shared-payloads.json"}:
            raise ValueError("Campaign metadata inventory differs")
        dependency = json.loads(files["shared-payloads.json"])
        if dependency["archive"] != payload_row["path"]:
            raise ValueError("Campaign refers to another payload archive")
        inventory = json.loads(files["archive-inventory.json"])
        seen = set()
        for entry in inventory:
            path = relative_file(entry["path"])
            if path in seen:
                raise ValueError("Duplicate logical evidence path")
            seen.add(path)
            key = entry["sha256"]
            if key not in payloads or len(payloads[key]) != entry["bytes"]:
                raise ValueError("Missing or incomplete logical evidence payload")
            used.add(key)
        if len(inventory) != row["files"]:
            raise ValueError("Campaign file count differs")
        campaigns[name] = inventory
    if used != set(payloads):
        raise ValueError("Unlisted shared payload")
    return manifest, payloads, campaigns


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("evidence", type=Path)
    parser.add_argument("--archive", help="Campaign archive filename from manifest.json")
    parser.add_argument("--output", type=Path, help="New directory for the selected campaign")
    args = parser.parse_args()
    if bool(args.archive) != bool(args.output):
        parser.error("--archive and --output must be supplied together")
    manifest, payloads, campaigns = authenticate(args.evidence.resolve(strict=True))
    if args.archive:
        if args.archive not in campaigns:
            parser.error("archive is not present in the authenticated manifest")
        output = args.output.resolve()
        if output.exists():
            parser.error("output must be a new directory")
        output.mkdir(parents=True)
        for entry in campaigns[args.archive]:
            path = output / entry["path"]
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(payloads[entry["sha256"]])
        print("Materialized", len(campaigns[args.archive]), "authenticated files into", output)
    print("Verified", len(campaigns), "campaigns and", len(payloads), "unique payloads for",
          manifest["selected_native_source"])


if __name__ == "__main__":
    main()
