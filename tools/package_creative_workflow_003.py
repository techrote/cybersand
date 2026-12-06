#!/usr/bin/env python3
"""Thin workflow evaluator extension of the retained Art package custody path."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import sys
import zipfile

import package_art_workbench_final as retained

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools/ci"))
from run_creative_workflow_003 import validate_summary, validate_cross_proof, parse_result

PROGRAMME = "ART-WORKBENCH-WORKFLOW-003"
GUIDE = "docs/operations/art-architecture-workflow-003-evaluation.md"
EXTRA = (
    GUIDE, "docs/systems/creative-workflow-modes.md",
    "tools/package_creative_workflow_003.py", "tools/ci/run_creative_workflow_003.py",
    "tools/ci/report_creative_workflow_003.py",
    # Retained verifier imports must resolve from the extracted installation,
    # including the build-time validators imported by its shared package code.
    "tools/ci/native_candidate_identity.py", "tools/ci/check_docs.py",
    "tools/ci/check_swarm_runtime.py", "tools/ci/execution_policy.py",
    "tools/docs/retrieval_policy.py", "tools/docs/engineering_history.py",
    "docs/systems/art-native-context-proposals.md",
    "docs/systems/architecture-staged-construction.md",
    "docs/operations/world-steer-collaborative-architecture.md",
    "docs/operations/art-workbench-collaborative-evaluation.md",
)


def verify(package: Path, *, expected_programme: str = PROGRAMME) -> dict:
    identity = json.loads((package / retained.MANIFEST).read_text(encoding="utf-8"))
    if identity.get("programme") != expected_programme:
        raise ValueError("Unexpected evaluator programme")
    if not all("qualification/" + mode + ".json" in identity.get("files_sha256", {})
               for mode in ("headless", "displayed")):
        raise ValueError("Qualification proofs must be in the immutable inventory")
    for relative in identity["files_sha256"]:
        path = Path(relative)
        if path.is_absolute() or ".." in path.parts or "\\" in relative or ":" in relative:
            raise ValueError("Unsafe immutable inventory path")
        target = package / path
        if target.is_symlink() or not target.resolve().is_relative_to(package.resolve()):
            raise ValueError("Inventory path escapes package")
    retained.verify(package)
    proofs, original_bytes = {}, {}
    for graphical, name in ((False, "headless"), (True, "displayed")):
        original_bytes[name] = (package / "qualification" / (name + ".json")).read_bytes()
        proof = json.loads(original_bytes[name])
        proofs[name] = validate_summary(proof, identity["source_commit"], identity["source_tree"], graphical)
    validate_cross_proof(proofs["headless"], proofs["displayed"],
                         hashlib.sha256(original_bytes["headless"]).hexdigest())
    return identity


def build(args: argparse.Namespace) -> dict:
    source = retained.git("rev-parse", "HEAD")
    tree = retained.git("rev-parse", "HEAD^{tree}")
    proofs, original_bytes = {}, {}
    for graphical, name, path in ((False, "headless", args.headless), (True, "displayed", args.displayed)):
        original_bytes[name] = path.read_bytes()
        proof = json.loads(original_bytes[name])
        proofs[name] = validate_summary(proof, source, tree, graphical)
        for case in proof["cases"]:
            log = path.parent / case["name"] / "process.log"
            if not log.is_file() or retained.sha(log) != case["log_sha256"]:
                raise ValueError("Original qualification process log is missing or modified")
            if parse_result(log.read_text(encoding="utf-8", errors="replace")) != case["result"]:
                raise ValueError("Original log differs from the reported assertions")
        console = args.engine.with_name("Godot_v4.7-stable_win64_console.exe")
        if proof["runtime"]["engine_sha256"] != retained.sha(console):
            raise ValueError("Executed engine differs from package engine")
        for relative, expected in proof["runtime"]["payloads"].items():
            if retained.sha(ROOT / relative) != expected:
                raise ValueError("Executed runtime differs from package runtime")
    validate_cross_proof(proofs["headless"], proofs["displayed"],
                         hashlib.sha256(original_bytes["headless"]).hexdigest())
    retained.check_source_inputs(list(EXTRA))
    # Reuse native provenance, canonical Git export, official engine, dependency
    # notices and the SAME ordinary interactive launcher. No new native engine.
    identity = retained.build(args)
    output = args.output.resolve()
    for relative in EXTRA:
        target = output / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(__import__("subprocess").check_output(["git", "show", "HEAD:" + relative], cwd=ROOT))
    shutil.copyfile(output / GUIDE, output / "READ-ME.md")
    (output / "qualification").mkdir()
    for name, proof in proofs.items():
        # Preserve the exact checked summary bytes, including original line endings.
        (output / "qualification" / (name + ".json")).write_bytes(original_bytes[name])
    identity.update({"programme": PROGRAMME, "workflow_guide": GUIDE,
                     "qualification_scope": "Targeted Art/Architecture keyless source campaign; independent extracted execution is a subsequent gate",
                     "owner_acceptance": "pending: genuine models, visual preference and physical Windows input",
                     "workflow_extension": "2026-12-01",
                     "whole_plan_authorization": {"art": True, "architecture": False,
                         "scope": "Explicit session-bound immutable remaining stages",
                         "execution": "Incremental; fresh native admission and exact readback between stages",
                         "provider_authority": False}})
    identity["files_sha256"] = {p.relative_to(output).as_posix(): retained.sha(p)
        for p in sorted(output.rglob("*")) if p.is_file() and p != output / retained.MANIFEST}
    (output / retained.MANIFEST).write_text(json.dumps(identity, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    verify(output)
    return identity


def archive(package: Path) -> Path:
    identity = verify(package)
    output = package.with_suffix(".zip")
    with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for relative in sorted([*identity["files_sha256"], retained.MANIFEST]):
            z.write(package / relative, Path(package.name) / relative)
    output.with_suffix(".zip.sha256").write_text(retained.sha(output) + "  " + output.name + "\n", encoding="utf-8")
    return output


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("build", "verify", "zip", "smoke"))
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--engine", type=Path)
    parser.add_argument("--engine-notices", type=Path)
    parser.add_argument("--vc-runtime", type=Path)
    parser.add_argument("--headless", type=Path)
    parser.add_argument("--displayed", type=Path)
    parser.add_argument("--evidence", type=Path)
    parser.add_argument("--launch-cwd", type=Path,
                        help="Independent existing working directory for the actual CMD launcher")
    args = parser.parse_args()
    args.qualification_source = None
    if args.command == "build":
        result = build(args)
        print(json.dumps({key: result[key] for key in ("programme", "source_commit", "source_tree", "status")}, indent=2))
    elif args.command == "verify":
        result = verify(args.output)
        print("Verified", len(result["files_sha256"]), "immutable payload files", result["source_commit"])
    elif args.command == "zip":
        print(archive(args.output))
    else:
        verify(args.output)
        retained.smoke(args)
        verify(args.output)


if __name__ == "__main__":
    main()
