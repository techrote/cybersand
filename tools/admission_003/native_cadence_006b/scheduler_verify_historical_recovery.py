#!/usr/bin/env python3
"""Verify the unchanged intake bundle against complete raw published-B history.

No shallow marker, original archive, repository object or runtime is modified.
Historical leaf blobs remain declared prerequisites; lazy fetching is disabled.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile
import zipfile

MEMBER = "source/Completion005-Q-prerequisite.bundle"
REQUIRED = {
    "baseline_genuine_native": "5feaf97c9bde0525b360bbb3f25a978d75aaddc6",
    "baseline_genuine_rapier": "ec3755372b78ab6929c86492b8e2a9eeeb3cfe52",
    "original_wait_application": "fe27ca412cb9d3dc810e37c44001c60cc7bd88a5",
    "original_wait_observer": "32526d75773fe1e5f78decc159cb3bffaf71da70",
    "original_strict_wait_reader": "383dabb7af51b816136ae92d077003caeefc4cdb",
    "original_scientific_join": "ecb45d4a72bd5f0a914d5271038c37589d5fe016",
}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--archive", type=Path, required=True)
    p.add_argument("--recovery-index", type=Path, required=True)
    p.add_argument("--repo", type=Path, required=True)
    p.add_argument("--verifier", type=Path, required=True)
    p.add_argument("--scratch", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    spec = importlib.util.spec_from_file_location("historical_recovery_verifier", args.verifier)
    m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
    m.require(not args.output.exists(), "Never overwrite historical recovery verification")
    args.scratch.mkdir(parents=True, exist_ok=True)
    repo = args.repo.resolve()
    env = {**os.environ, "GIT_NO_LAZY_FETCH": "1"}
    try:
        before = m.path_digest(args.archive)
        index = m.strict_json(args.recovery_index.read_bytes())
        candidates = [r for r in index["durable_files"] if r.get("name") == args.archive.name]
        m.require(len(candidates) == 1 and m.exact_digest_fields(candidates[0]) == before,
                  "Historical archive differs from the original durable recovery index")
        with tempfile.TemporaryDirectory(prefix="006b-old-bundle-proof-", dir=args.scratch) as temp:
            scratch = Path(temp)
            with zipfile.ZipFile(args.archive) as z:
                members = m.member_index(z)
                m.require(MEMBER in members, "Original prerequisite bundle missing")
                data = z.read(MEMBER)
                m.require(len(data) == members[MEMBER].file_size, "Original bundle member size differs")
            path = scratch / "unchanged-original.bundle"; path.write_bytes(data)
            tree = subprocess.check_output(["git", "rev-parse", m.BASE+"^{tree}"], cwd=repo, text=True, env=env).strip()
            proof = m.verify_bundle(path, repo, m.BASE, tree, scratch)
            bare = scratch / "bundle-object-verification.git"
            required = []
            for role, source in REQUIRED.items():
                in_base = subprocess.run(["git", "merge-base", "--is-ancestor", source, m.BASE],
                    cwd=bare, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE).returncode == 0
                heads = [h for h in proof["heads"] if subprocess.run(
                    ["git", "merge-base", "--is-ancestor", source, h["commit"]],
                    cwd=bare, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE).returncode == 0]
                m.require(in_base or heads, "Required historical source is not recoverable: "+source)
                source_tree = subprocess.check_output(["git", "rev-parse", source+"^{tree}"],
                    cwd=bare, env=env, text=True).strip()
                required.append({"role": role, "source": source, "tree": source_tree,
                                 "in_complete_B_history": in_base, "covering_bundle_heads": heads})
        m.require(m.path_digest(args.archive) == before, "Historical archive changed during verification")
        result = {"schema": "cybersand.006b.historical-recovery-pack-verification.v1", "status": "passed",
            "archive": str(args.archive.resolve()), "bytes": before[0], "sha256": before[1],
            "original_index_sha256": m.path_digest(args.recovery_index)[1],
            "member": MEMBER, "member_bytes": len(data), "member_sha256": hashlib.sha256(data).hexdigest(),
            "actual_pack_proof": proof, "required_sources": required,
            "readme_requirement": "Supply complete published-B commit ancestry and tree/blob history. A depth-1 checkout or unresolved blob:none partial clone alone is insufficient. Import the new006B bundle and the unchanged original prerequisite bundle; neither requires another independent historical lineage once complete B is supplied.",
            "no_additional_non_B_history_prerequisite": True,
            "lazy_fetch_disabled": True, "original_archive_or_shallow_metadata_modified": False,
            "scientific_or_performance_admission_inferred": False,
            "verifier_sha256": m.path_digest(args.verifier)[1],
            "driver_sha256": m.path_digest(Path(__file__))[1],
            "supersedes": "The earlier shallow-graph ancestry/bridge interpretation in recovery-prerequisite-size-estimate.json; its resident measurements are retained as an explicit intermediate observation, not a complete-B result."}
    except Exception as error:
        result = {"schema": "cybersand.006b.historical-recovery-pack-verification.v1", "status": "failed",
                  "archive": str(args.archive), "error": repr(error),
                  "verifier_sha256": m.path_digest(args.verifier)[1], "driver_sha256": m.path_digest(Path(__file__))[1]}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True)+"\n")
    print(json.dumps({k:result[k] for k in ("status", "sha256", "member_sha256", "error") if k in result}))
    raise SystemExit(0 if result["status"] == "passed" else 1)


if __name__ == "__main__":
    main()
