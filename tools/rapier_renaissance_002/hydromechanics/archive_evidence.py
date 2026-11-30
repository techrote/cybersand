#!/usr/bin/env python3
"""Copy an RR002 evidence directory with deterministic, lossless JSON compression.

Large trajectories are research data explicitly retained by this mission, not
generated runtime binaries. The manifest binds both stored and original bytes.
"""
from __future__ import annotations
import argparse, gzip, hashlib, json, pathlib, shutil


def sha(data):
    return hashlib.sha256(data).hexdigest()


def archive(source, destination):
    destination.mkdir(parents=True, exist_ok=False)
    records = []
    for path in sorted(source.iterdir()):
        if not path.is_file():
            raise ValueError(f"Only flat evidence directories are accepted: {path}")
        original = path.read_bytes()
        compressed = path.suffix in {".jsonl", ".json"} and len(original) > 100_000
        stored = gzip.compress(original, compresslevel=9, mtime=0) if compressed else original
        target = destination / (path.name + ".gz" if compressed else path.name)
        target.write_bytes(stored)
        if compressed:
            assert gzip.decompress(target.read_bytes()) == original
        records.append({"original_name": path.name, "stored_name": target.name,
                        "original_bytes": len(original), "stored_bytes": len(stored),
                        "original_sha256": sha(original), "stored_sha256": sha(stored),
                        "compression": "gzip mtime=0" if compressed else "none"})
    manifest = {"schema": "rr002.lossless-evidence-archive.v1", "source_directory_name": source.name,
                "archiver_sha256": sha(pathlib.Path(__file__).read_bytes()), "files": records}
    (destination / "archive-manifest.json").write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n")
    return {"directory": str(destination), "files": len(records),
            "original_bytes": sum(r["original_bytes"] for r in records),
            "stored_bytes": sum(r["stored_bytes"] for r in records)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=pathlib.Path, required=True)
    parser.add_argument("--destination", type=pathlib.Path, required=True)
    args = parser.parse_args()
    print(json.dumps(archive(args.source.resolve(), args.destination.resolve())))


if __name__ == "__main__":
    main()
