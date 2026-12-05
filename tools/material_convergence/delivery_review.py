#!/usr/bin/env python3
"""Replay the complete publication consumer contract without staging runtimes.

The actual independent Windows execution must already have completed. This
read-only join can run while another admission requirement remains on HOLD.
It supplies no waiver, publication permission or new application execution.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import tempfile
import zipfile

import publication as pub


def verify(source: str, archive: Path, evidence: Path, expected_archive: str) -> dict:
    pub.custody.require(isinstance(source, str) and re.fullmatch(r"[0-9a-f]{40}", source),
                        "Full delivery source commit required")
    pub.custody.require(isinstance(expected_archive, str) and
                        re.fullmatch(r"[0-9a-f]{64}", expected_archive),
                        "Exact producer archive SHA-256 required")
    pub.custody.require(archive.is_file() and not archive.is_symlink(),
                        "Delivery archive must be a regular file")
    execution_path = evidence / "independent-execution.json"
    original = pub.read(execution_path)
    pub.custody.require(original.get("source_commit") == source and
                        original.get("archive_sha256") == expected_archive,
                        "Independent execution differs from requested source or producer archive")
    original_digest = pub.custody.sha(execution_path)

    # Read only the existing candidate's bounded, named files. Its source ledger
    # is authenticated against the current clean checkout by custody.verify.
    # The complete raw archive inventory is then checked by verify_independent
    # before its canonical archive-source helper is entered.
    with tempfile.TemporaryDirectory(prefix="material-delivery-candidate-") as temporary:
        candidate_directory = Path(temporary)
        with zipfile.ZipFile(archive) as zipped:
            pub.evaluator.safe_members(zipped)
            manifest_bytes = zipped.read("qualification/candidate/" + pub.custody.MANIFEST)
            manifest = json.loads(manifest_bytes)
            pub.custody.require(isinstance(manifest, dict) and
                                manifest.get("artifact") == pub.custody.RUNTIMES["windows"] and
                                manifest.get("source_commit") == source,
                                "Bundled candidate is not the requested Windows source")
            (candidate_directory / pub.custody.MANIFEST).write_bytes(manifest_bytes)
            names = [Path(pub.custody.RUNTIMES["windows"]).name]
            if "toolchain_sha256" in manifest:
                names.append("toolchain.txt")
            for name in names:
                info = zipped.getinfo("qualification/candidate/" + name)
                pub.custody.require(not info.is_dir(), "Candidate input is a directory: " + name)
                (candidate_directory / name).write_bytes(zipped.read(info))
        candidate = pub.custody.verify(pub.ROOT, candidate_directory, "windows")
        result = pub.verify_independent(evidence, archive, candidate)

    pub.custody.require(result == original and pub.custody.sha(execution_path) == original_digest,
                        "Original independent execution receipt changed during review")
    pub.custody.require(pub.custody.sha(archive) == expected_archive,
                        "Original archive changed during complete consumer review")
    current = pub.custody.source_identity(pub.ROOT)
    pub.custody.require(all(candidate.get(key) == value for key, value in current.items()),
                        "Verification source changed during complete consumer review")
    return {
        "schema": "cybersand.material-closure.complete-consumer-review.v1",
        "status": "passed", "source_commit": source,
        "source_tree": candidate["source_tree"], "native_sha256": candidate["native_sha256"],
        "archive_sha256": expected_archive, "archive_bytes": archive.stat().st_size,
        "package_manifest_sha256": original["package_manifest_sha256"],
        "candidate_manifest_sha256": hashlib.sha256(manifest_bytes).hexdigest(),
        "independent_execution_sha256": original_digest,
        "execution_inputs": len(candidate["execution_inputs"]),
        "native_inputs": len(candidate["native_inputs"]),
        "publication_validator_sha256": pub.custody.sha(Path(pub.__file__)),
        "reviewer_sha256": pub.custody.sha(Path(__file__)),
        "complete_verify_independent_executed": True,
        "runtime_publication_performed": False, "new_application_execution": False,
        "physical_owner_acceptance": False, "disposition": "Draft/HOLD",
        "scope": "Complete unchanged consumer checks after the reviewed source-ledger correction; "
                 "authenticates the original actual Windows execution and archive. "
                 "Other admission requirements and runtime staging remain separate.",
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--archive", type=Path, required=True)
    parser.add_argument("--archive-sha256", required=True)
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    pub.custody.require(not args.output.exists(), "Choose a fresh consumer-review receipt")
    pub.custody.require(not args.output.resolve().is_relative_to(args.evidence.resolve()),
                        "Review receipt must be outside the original execution evidence")
    result = verify(args.source_sha, args.archive, args.evidence, args.archive_sha256)
    pub.custody.write(args.output, result)
    print(json.dumps({"status": result["status"], "source_commit": result["source_commit"],
                      "complete_verify_independent_executed": True,
                      "runtime_publication_performed": False}))


if __name__ == "__main__":
    main()
