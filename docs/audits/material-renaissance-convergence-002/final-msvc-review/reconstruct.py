#!/usr/bin/env python3
"""Verify and reconstruct the exact retained evidence into a fresh directory."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import tarfile


def sha(data):
    return hashlib.sha256(data).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    root = Path(__file__).resolve().parent
    receipt = json.loads((root / "reconstruction.json").read_text())
    manifest_bytes = (root / "manifest.json").read_bytes()
    assert sha(manifest_bytes) == receipt["manifest_sha256"]
    archive = (root / "evidence.tar.gz").read_bytes()
    assert len(archive) == receipt["archive_bytes"]
    assert sha(archive) == receipt["archive_sha256"]
    files = json.loads(manifest_bytes)["files"]
    paths = [row["path"] for row in files]
    assert len(paths) == len(set(paths)) == receipt["reconstructed_files"]
    assert sum(row["bytes"] for row in files) == receipt["reconstructed_bytes"]
    for row in files:
        path = PurePosixPath(row["path"])
        assert path.parts and not path.is_absolute() and ".." not in path.parts
        assert "\\" not in row["path"] and row["payload"] == "payloads/" + row["sha256"]
    payloads = {}
    with tarfile.open(root / "evidence.tar.gz", "r:gz") as bundle:
        members = bundle.getmembers()
        expected = {row["payload"] for row in files}
        assert len(expected) == receipt["unique_payloads"]
        assert len(members) == len(expected) + 1
        assert {member.name for member in members} == expected | {"manifest.json"}
        for member in members:
            assert member.isfile()
            data = bundle.extractfile(member).read()
            if member.name == "manifest.json":
                assert data == manifest_bytes
                continue
            assert sha(data) == member.name.removeprefix("payloads/")
            payloads[member.name] = data
    for row in files:
        assert len(payloads[row["payload"]]) == row["bytes"]
    args.destination.mkdir(parents=True, exist_ok=False)
    for row in files:
        path = args.destination / row["path"]
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(payloads[row["payload"]])
        assert sha(path.read_bytes()) == row["sha256"]
    print(json.dumps({"status": "passed", "files": len(files), "bytes": receipt["reconstructed_bytes"]}))


if __name__ == "__main__":
    main()
