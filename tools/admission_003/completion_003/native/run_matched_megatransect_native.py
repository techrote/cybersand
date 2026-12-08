#!/usr/bin/env python3
"""Original selected G/N/N/G workload using one matched Windows dependency.

Only artifact preparation differs from the earlier independently built pair.
The original application loop, process owners, work and readback are reused.
"""
from __future__ import annotations

import argparse
import functools
import json
import os
from pathlib import Path
import re
import zipfile

import matched_windows_native_pair as matched
import run_megatransect_native_abba as original

ROOT, require, sha, save = original.ROOT, original.require, matched.sha, original.save


def prepare(args):
    require(os.name == "nt" and args.platform == "windows", "Actual original Windows process owner")
    acquired = args.acquired.resolve()
    initial = original.source_guard(args.expected_source)
    roots = {}
    with original.windows.metadata_budget():
        original.windows.git(ROOT, "merge-base", "--is-ancestor", matched.CANDIDATE, args.expected_source)
        require(not original.windows.git(ROOT, "diff", "--name-only", matched.BASE, "HEAD", "--", "godot", "materials", "third_party").decode().strip(),
                "Original G application/history/configuration changed")
        delta = original.windows.git(ROOT, "diff", "--name-only", matched.BASE, "HEAD", "--", "native/include", "native/src", "godot/native_extension").decode().splitlines()
        require(set(delta) == set(original.WORLD_INPUTS)
                and all(sha(ROOT / p) == h for p, h in original.WORLD_INPUTS.items()), "Exactly reviewed native candidate bytes")
        for arm, source in matched.SOURCES.items():
            root = Path(os.environ["RUNNER_TEMP"]) / ("matched-megatransect-source-" + arm)
            require(not root.exists(), "Actual per-source validation checkout must be fresh")
            original.windows.git(ROOT, "worktree", "add", "--detach", str(root), source)
            roots[arm] = root
    acquisition = json.loads((acquired / "acquisition.json").read_text())
    require(acquisition["status"] == "passed" and acquisition["source"] == args.expected_source
            and acquisition["platform"] == "windows", "Successful exact pair acquisition")
    provider = acquisition["provider"]
    require(provider["observer_source"] == args.expected_source and provider["run_id"] == args.candidate_run
            and provider["attempt"] == args.candidate_attempt and provider["job_conclusion"] == "success", "Actual matched producer identity")
    archive_path = acquired / (str(acquisition["artifact"]["artifact_id"]) + "-original.zip")
    require(sha(archive_path) == acquisition["artifact"]["sha256"]
            and archive_path.stat().st_size == acquisition["artifact"]["bytes"], "Retained original matched archive")
    payload = acquired / "pair"
    with zipfile.ZipFile(archive_path) as archive:
        names = {entry.filename for entry in archive.infolist() if not entry.is_dir()}
        actual = {p.relative_to(payload).as_posix() for p in payload.rglob("*") if p.is_file()}
        require(names == actual and archive.testzip() is None
                and all(archive.read(name) == (payload / name).read_bytes() for name in names),
                "Every consumed byte belongs to the exact retained producer archive")
    pair = matched.verify_payload(payload, roots, args.expected_source, args.candidate_run, args.candidate_attempt)
    require(pair["provider"]["observer_tree"] == initial["tree"], "Observer tree matches actual provider checkout")
    require(all(pair["provider"][key] == provider[key] for key in ("event", "branch", "workflow")),
            "Actual producer event and route match retained build provider")
    rapier_manifest = json.loads((ROOT / "godot/addons/godot-rapier2d/runtime-provenance.windows.json").read_text())
    rapier = original.runtime_publication.verify_backend_provenance(ROOT, rapier_manifest, "windows")
    godot, engine = original.engine_tools.prepare_engine(args.godot_archive.resolve())
    arms = {"B": pair["runtime_custody"]["G"], "C": pair["runtime_custody"]["N"]}
    return {"source_identity": initial, "acquisition_sha256": sha(acquired / "acquisition.json"),
            "matched_dependency": pair, "runtime_custody": arms,
            "runtime_paths": {arm: value["native"]["library"] for arm, value in arms.items()},
            "engine_binary": str(godot), "engine": engine, "rapier": rapier,
            "rapier_sha256": sha(ROOT / original.RAPIER["windows"]), "observer_sha256": original.OBSERVER_SHA,
            "scope": "Actual observer-head diagnostic producer, exact independent G/N compiled checkouts, one unchanged pinned dependency. No same-head publication credit."}


def metadata(args):
    report = {"status": "running"}
    observed = original.SynchronousMetadataWaits()
    try:
        with observed:
            report.update(prepare(args) if args.mode == "prepare" else {"source_identity": original.source_guard(args.expected_source)})
        report["status"] = "passed"
    except Exception as error:
        report.update(status="failed", error=type(error).__name__ + ": " + str(error))
    finally:
        report["synchronous_subprocess_waits"] = observed.rows
        save(args.output.resolve() / "metadata.json", report)
    require(report["status"] == "passed", report.get("error", "Matched metadata failed"))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode", choices=("acquire", "prepare", "guard", "run"))
    p.add_argument("--expected-source", required=True)
    p.add_argument("--candidate-source", required=True)
    p.add_argument("--candidate-run", type=int, required=True)
    p.add_argument("--candidate-attempt", type=int, required=True)
    p.add_argument("--pair-artifact-id", type=int)
    p.add_argument("--platform", choices=("windows",), required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--acquired", type=Path)
    p.add_argument("--godot-archive", type=Path)
    args = p.parse_args()
    require(re.fullmatch("[0-9a-f]{40}", args.expected_source) is not None
            and args.candidate_source == matched.CANDIDATE
            and args.candidate_run > 0 and args.candidate_attempt > 0, "Exact matched observer and compiled candidate identities")
    if args.mode == "acquire":
        require(args.pair_artifact_id is not None and args.pair_artifact_id > 0, "Actual same-run artifact output ID")
        matched.acquire(args)
    elif args.mode in ("prepare", "guard"):
        if args.mode == "prepare":
            require(args.acquired is not None and args.godot_archive is not None, "Original retained pair and pinned engine")
        metadata(args)
    else:
        require(args.acquired is not None and args.godot_archive is not None, "Original retained pair and pinned engine")
        owner = functools.partial(original.owned_metadata, script_path=Path(__file__).resolve())
        original.run(args, metadata_owner=owner)


if __name__ == "__main__":
    main()
