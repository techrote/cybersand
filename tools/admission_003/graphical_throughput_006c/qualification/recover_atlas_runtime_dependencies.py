#!/usr/bin/env python3
"""Recover explicitly named Rapier provenance inputs into a separate addendum."""
import argparse
import hashlib
import json
from pathlib import Path

from original_routes import git
from read_mature_phases import require, strict_json
from recover_atlas_cohort import ARTIFACT, SOURCE, TAR_SHA


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def recover(cohort, root, output):
    require(not output.exists(), "Runtime source addendum must be a new separate directory")
    index_path = cohort / "complete-executed-source-index.json"
    recovery = strict_json((cohort / "recovery.json").read_bytes())
    require(sha(index_path) == recovery["complete_source_index_sha256"], "Actual source index differs")
    index = strict_json(index_path.read_bytes())
    require(index["sha256"] == TAR_SHA and index["original_zip_sha256"] == recovery["verified_original_zip"]["sha256"],
            "Actual executed source archive identity differs")
    members = {row["path"]: row for row in index["members"]}
    input_root = cohort / "executed-inputs"
    provenance_path = input_root / "godot/addons/godot-rapier2d/runtime-provenance.linux.json"
    provenance = strict_json(provenance_path.read_bytes())
    missing = {name: digest for name, digest in provenance["source_inputs"].items() if not (input_root / name).is_file()}
    require(len(missing) == 15 and sum(members[name]["bytes"] for name in missing) == 52202
            and all(name.startswith("research/rapier-backend-repair-001/") and ".." not in Path(name).parts for name in missing),
            "Only the exact reviewed fifteen provenance dependencies may be reconstructed")
    output.mkdir(parents=True)
    rows = []
    for name, expected in sorted(missing.items()):
        data = git(root, "show", SOURCE + ":" + name)
        digest = hashlib.sha256(data).hexdigest()
        require(digest == expected == members[name]["sha256"] and len(data) == members[name]["bytes"],
                "Exact Git, full source-tar index and original compiled provenance disagree")
        path = output / "files" / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        rows.append({"path": name, "bytes": len(data), "sha256": digest,
                     "origin": "exact Git blob at executed application source, independently joined to original tar index and compiled provenance"})
    result = {"schema": "cybersand.006c.atlas-runtime-source-reconstruction.v1", "status": "PASS",
              "source": SOURCE, "original_artifact": ARTIFACT, "executed_tar_sha256": TAR_SHA,
              "original_source_index_sha256": sha(index_path), "original_runtime_provenance_sha256": sha(provenance_path),
              "reconstruction_source_sha256": sha(Path(__file__)), "files": rows, "count": len(rows),
              "bytes": sum(row["bytes"] for row in rows), "original_recovery_artifact_modified": False,
              "scope": "Exact cryptographic reconstruction of fifteen compiled-provenance dependencies outside both direct execution inventories. These are not claimed to have been exported as files in the corrected recovery artifact."}
    (output / "RECOVERY.json").write_text(json.dumps(result, indent=2) + "\n")
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cohort", type=Path)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    value = recover(args.cohort.resolve(), args.source_root.resolve(), args.output.resolve())
    print(json.dumps({key: value[key] for key in ("status", "count", "bytes")}))
