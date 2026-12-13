#!/usr/bin/env python3
"""Read the original and compact Git blobs, without trusting prepared reports."""
import hashlib
import json
from decimal import Decimal
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[2]
REPORT = ROOT / "docs/audits/cumulative-production-delivery-closure-003/provenance-compaction-readback.json"
ORIGINAL = "c35778c484d75c5224dd771217566db80700b88b"
TOKEN = re.compile(rb'"(?:[^"\\]|\\[\s\S])*"|[{}\[\],:]|-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?|true|false|null|[ \t\r\n]+')
EXPECTED = {
    "godot/addons/cybersand_native/runtime-provenance.json": (2394096, 957491),
    "godot/addons/cybersand_native/runtime-provenance.linux.json": (2391081, 954476),
    "godot/addons/godot-rapier2d/runtime-provenance.linux.json": (2431247, 990970),
    "godot/addons/godot-rapier2d/runtime-provenance.windows.json": (2434563, 994270),
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, timeout=60)


def parsed(raw):
    def pairs(rows):
        result = {}
        for key, value in rows:
            require(key not in result, "Duplicate key: " + key)
            result[key] = value
        return result
    def nonfinite(value):
        raise ValueError("Nonfinite number: " + value)
    return json.loads(raw, object_pairs_hook=pairs, parse_float=Decimal, parse_constant=nonfinite)


def tokens(raw):
    matches = TOKEN.findall(raw)
    require(b"".join(matches) == raw, "Unexpected or unparsed source bytes")
    return [token for token in matches if token[:1] not in (b" ", b"\t", b"\r", b"\n")]


def main():
    report = json.loads(REPORT.read_bytes())
    require(report["original_source"] == ORIGINAL, "Wrong predecessor")
    require(git("rev-parse", ORIGINAL + "^{tree}").decode().strip() == report["original_tree"], "Wrong original tree")
    rows = report["manifests"]
    require(len(rows) == 4 and {row["path"] for row in rows} == set(EXPECTED), "Missing or extra manifest")
    readback = []
    for row in rows:
        path = row["path"]
        old = git("show", ORIGINAL + ":" + path)
        current = git("show", "HEAD:" + path)
        require((ROOT / path).read_bytes() == current, "Working tree differs: " + path)
        require((len(old), len(current)) == EXPECTED[path], "Unexpected size: " + path)
        require(len(current) <= 2 * 1024 * 1024, "Observer capacity exceeded")
        require(git("rev-parse", ORIGINAL + ":" + path).decode().strip() == row["original_blob"], "Original blob mismatch")
        require(git("rev-parse", "HEAD:" + path).decode().strip() == row["compacted_blob"], "Compacted blob mismatch")
        require(parsed(old) == parsed(current), "Parsed content changed")
        require(tokens(old) == tokens(current), "Literal JSON token sequence changed")
        require(current == b"".join(tokens(old)) + b"\n", "Not whitespace-only compaction")
        readback.append({"path": path, "old_sha256": hashlib.sha256(old).hexdigest(),
                         "new_sha256": hashlib.sha256(current).hexdigest(), "bytes": len(current)})
    print(json.dumps({"status": "passed", "source": git("rev-parse", "HEAD").decode().strip(),
                      "scope": "Four retained historical manifests; not new application admission",
                      "manifests": readback}, sort_keys=True))


if __name__ == "__main__":
    main()
