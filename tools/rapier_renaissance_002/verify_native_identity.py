#!/usr/bin/env python3
"""Reverify retained native manifests against an exact application Git tree.

This checks source-input equivalence. It does not claim that an older binary was
built at the application commit, rerun its qualification, or change provenance.
"""
from __future__ import annotations
import argparse
import datetime as dt
import hashlib
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
BASE = "2e8d81dd9510657e537e52a6e9e493e9576bf89c"


def blob(root: Path, revision: str, path: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(root), "show", f"{revision}:{path}"])


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def verify(root: Path, revision: str) -> dict:
    records = []
    failures = []
    for platform, filename in (("linux", "runtime-provenance.linux.json"),
                               ("windows", "runtime-provenance.json")):
        path = "godot/addons/cybersand_native/" + filename
        raw = blob(root, revision, path)
        manifest = json.loads(raw)
        binding = manifest["native_input_binding"]
        inputs = binding["build_inputs_sha256"]
        rows = []
        for source, expected in sorted(inputs.items()):
            data = blob(root, revision, source)
            # Manifests identify canonical LF source rather than checkout EOLs.
            actual = digest(data.replace(b"\r\n", b"\n"))
            working = root / source
            local_hash = digest(working.read_bytes().replace(b"\r\n", b"\n")) if working.exists() else None
            passed = actual == expected and local_hash == expected
            rows.append({"path": source, "expected_sha256": expected,
                         "git_canonical_lf_sha256": actual,
                         "working_canonical_lf_sha256": local_hash, "passed": passed})
            if not passed:
                failures.append(platform + ":" + source)
        records.append({"platform": platform, "manifest_path": path,
                        "manifest_sha256": digest(raw), "input_count": len(rows),
                        "input_hash_kind": manifest.get("source_input_hash_kind"),
                        "original_build": binding["original_build"],
                        "retained_application_binding": binding["application"],
                        "native_binary_sha256": binding["binary_sha256"],
                        "toolchain": manifest.get("toolchain"), "inputs": rows})
    return {"schema": "rr002-native-input-equivalence-v1",
            "observed_at_utc": dt.datetime.now(dt.timezone.utc).isoformat(),
            "application_source": revision,
            "application_tree": subprocess.check_output(
                ["git", "-C", str(root), "rev-parse", revision + "^{tree}"], text=True).strip(),
            "scope": "Exact Git and working-tree canonical source inputs; binary bytes are checked by each executed runtime runner.",
            "not_claimed": "A new build at this application commit or inherited whole-application qualification.",
            "platforms": records, "failures": failures, "passed": not failures}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--source", default=BASE)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    result = verify(args.root, args.source)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"passed": result["passed"], "failures": result["failures"],
                      "platform_input_counts": {p["platform"]: p["input_count"] for p in result["platforms"]}}))
    return 0 if result["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
