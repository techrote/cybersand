#!/usr/bin/env python3
"""Restore the retained frontier measurements and exact snapshot payloads."""
import argparse
import base64
import gzip
import hashlib
import json
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    document = json.loads(gzip.decompress(args.archive.read_bytes()))
    if document["schema"] != "cybersand-botanical-frontier-raw-filemap-v2":
        raise ValueError("Unsupported measurement file-map schema")
    destination = args.destination.resolve()
    for name, receipt in document["files"].items():
        path = destination / name
        if not path.resolve().is_relative_to(destination):
            raise ValueError("Measurement path escapes destination")
        blob = document["blobs"][receipt["sha256"]]
        payload = blob["text"].encode("utf-8") if "text" in blob else base64.b64decode(blob["base64"])
        if len(payload) != receipt["bytes"] or hashlib.sha256(payload).hexdigest() != receipt["sha256"]:
            raise ValueError("Measurement payload identity mismatch: " + name)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(payload)
    print("Restored", len(document["files"]), "verified files to", destination)


if __name__ == "__main__":
    main()
