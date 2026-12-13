#!/usr/bin/env python3
"""Observe path/handle stat correspondence on owned small files; no qualification."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile
import time

import artifact_log_chunks as chunks

FIELDS = ("device", "inode", "mode", "size", "mtime_ns", "ctime_ns")


def named(signature):
    return dict(zip(FIELDS, signature))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError("Preserve existing signature observations")
    started = time.monotonic()
    until = started + 100
    report = {"schema": "cybersand-file-signature-observation-v1", "qualification": "not_evaluated",
              "platform": platform.platform(), "python": platform.python_version(),
              "source": subprocess.check_output(["git", "rev-parse", "HEAD"], timeout=10).decode().strip(),
              "cohorts": "Fresh files and one file appended 20 ms before initial sealing; no writes after collection",
              "iterations": 0, "files_observed": 0, "mismatches": [], "errors": []}
    try:
        with tempfile.TemporaryDirectory(prefix="cybersand-signature-") as temporary:
            base = Path(temporary)
            for iteration in range(1024):
                if time.monotonic() + 2 >= until or len(report["mismatches"]) >= 20:
                    break
                root = base / "source"
                root.mkdir()
                payloads = {"nested/case.log": bytes(range(251)) * 91,
                            "linux-regressions.json": b'{"status":"failed"}\n',
                            "performance.jsonl": b'{"status":"failed"}\n',
                            "unfinished.log": b"physical work before parent termination\n" * 800}
                for name, data in payloads.items():
                    path = root / name
                    path.parent.mkdir(parents=True, exist_ok=True)
                    path.write_bytes(data)
                prepared = root / "pre_modified.log"
                prepared.write_bytes(b"created")
                time.sleep(0.02)
                with prepared.open("ab") as stream:
                    stream.write(b" modified before collection")
                payloads["pre_modified.log"] = b"created modified before collection"
                # Match the original adverse control's inventory read before
                # the production packer gathers its initial path signatures.
                hashes = {name: hashlib.sha256((root / name).read_bytes()).hexdigest() for name in payloads}
                original = {name: chunks.signature((root / name).lstat()) for name in sorted(payloads)}
                with tempfile.TemporaryDirectory(prefix=".log-transport-", dir=base):
                    for name, expected in original.items():
                        path = root / name
                        before_stat = path.lstat()
                        before = chunks.signature(before_stat)
                        with path.open("rb") as reader:
                            opened_stat = os.fstat(reader.fileno())
                            opened = chunks.signature(opened_stat)
                            digest = hashlib.sha256(reader.read()).hexdigest()
                            final_handle = chunks.signature(os.fstat(reader.fileno()))
                        after = chunks.signature(path.lstat())
                        report["files_observed"] += 1
                        if any(observed != expected for observed in (before, opened, final_handle, after)):
                            report["mismatches"].append({"iteration": iteration, "path": name,
                                "expected_path": named(expected), "path_before_open": named(before),
                                "opened_handle": named(opened), "final_handle": named(final_handle),
                                "path_after_close": named(after), "unchanged_bytes": digest == hashes[name],
                                "path_birthtime_ns": getattr(before_stat, "st_birthtime_ns", None),
                                "handle_birthtime_ns": getattr(opened_stat, "st_birthtime_ns", None),
                                "sha256": digest})
                shutil.rmtree(root)
                report["iterations"] += 1
        report["observation"] = "mismatch_observed" if report["mismatches"] else "no_mismatch_in_bounded_sample"
    except Exception as error:
        report["errors"].append(type(error).__name__ + ": " + str(error))
    report["elapsed_seconds"] = round(time.monotonic() - started, 6)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(json.dumps({key: report.get(key) for key in ("qualification", "observation", "iterations", "files_observed", "elapsed_seconds", "errors")}))
    return int(bool(report["errors"]))


if __name__ == "__main__":
    raise SystemExit(main())
