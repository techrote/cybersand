#!/usr/bin/env python3
"""Reconstruct the two original hosted largest-literal artifacts without extraction."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import sys

SOURCE = "6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b"
OBSERVER = "1dd86bcf14e8c57e41be533d204eeb6a5c940650"
LIMIT = 5_000_000
EXPECTED = {
    "control": (15681261683, 21_756_574, "22a82898cc9e94ac19d5a07bedbb0c772be89fcd7a6f57d31afdcddc6b380bfa"),
    "candidate": (15679112176, 21_768_210, "35bc517ffff2fdf0ebcf172387ead0838379a18a319fef5c300fbbccbb614cbe"),
}


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def reconstruct(source: Path, output: Path) -> dict:
    require(not output.exists(), "Choose a new output directory; existing evidence is never overwritten")
    path = source / "parts.json"
    require(path.is_file() and not path.is_symlink(), "Missing or aliased parts manifest")
    manifest = json.loads(path.read_text(encoding="utf-8"))
    require(manifest.get("schema") == "cybersand.material-largest-literal.raw-artifacts.v1", "Wrong manifest schema")
    require(manifest.get("source_commit") == SOURCE and manifest.get("observer_commit") == OBSERVER,
            "Wrong frozen source or observer identity")
    require(manifest.get("run_id") == 47020868305 and manifest.get("run_attempt") == 1,
            "Wrong original workflow execution")
    artifacts = manifest.get("artifacts")
    require(isinstance(artifacts, dict) and set(artifacts) == set(EXPECTED), "Expected exactly control and candidate artifacts")
    validated = {}
    for role, (artifact_id, size, sha) in EXPECTED.items():
        item = artifacts[role]
        require(item.get("artifact_id") == artifact_id and item.get("bytes") == size and item.get("sha256") == sha,
                "Original artifact identity changed: " + role)
        require(item.get("archive") == role + ".zip", "Wrong reconstructed filename: " + role)
        parts = item.get("parts")
        require(isinstance(parts, list) and len(parts) == (size + LIMIT - 1) // LIMIT, "Wrong part count: " + role)
        offset = 0
        validated[role] = []
        for index, part in enumerate(parts, 1):
            name = f"{role}.zip.part{index:02d}"
            expected_size = min(LIMIT, size - offset)
            require(part.get("path") == name and part.get("offset") == offset and part.get("bytes") == expected_size,
                    "Wrong part name, offset, or size: " + name)
            member = source / name
            require(member.is_file() and not member.is_symlink(), "Missing or aliased part: " + name)
            require(member.stat().st_size == expected_size and digest(member) == part.get("sha256"),
                    "Part size or SHA-256 mismatch: " + name)
            validated[role].append(member)
            offset += expected_size
        require(offset == size, "Incomplete part coverage: " + role)
    output.mkdir(parents=True)
    observed = {}
    for role, (_, size, sha) in EXPECTED.items():
        target = output / (role + ".zip")
        hasher = hashlib.sha256()
        count = 0
        with target.open("xb") as destination:
            for part in validated[role]:
                with part.open("rb") as stream:
                    while block := stream.read(1024 * 1024):
                        destination.write(block)
                        hasher.update(block)
                        count += len(block)
        require(count == size and hasher.hexdigest() == sha, "Reconstructed original artifact differs: " + role)
        observed[role] = {"file": target.name, "bytes": count, "sha256": hasher.hexdigest()}
    receipt = {
        "schema": "cybersand.material-largest-literal.raw-reconstruction.v1", "status": "passed",
        "source_commit": SOURCE, "observer_commit": OBSERVER,
        "run_id": 47020868305, "run_attempt": 1,
        "parts_manifest_sha256": digest(path), "artifacts": observed,
        "original_zip_bytes_preserved": True, "recompressed": False, "extracted": False,
        "native_execution": False, "performance_qualification": False,
    }
    (output / "reconstruction.json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    return receipt


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=Path(__file__).resolve().parent)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        result = reconstruct(args.source.resolve(), args.output.resolve())
    except (OSError, ValueError, TypeError, KeyError) as error:
        print(json.dumps({"status": "failed", "error": str(error)}))
        return 1
    print(json.dumps(result, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
