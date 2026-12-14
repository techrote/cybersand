#!/usr/bin/env python3
"""Bounded exact-checkout gallery qualification; no previous receipts are reused."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

import strata_process_metrics as metrics
from qualify_workbench_landscapes import case_environment

ROOT = Path(__file__).resolve().parents[2]
SCENES = (
    "industrial-valley", "ancient-mountain-citadel", "flooded-underground-metropolis",
    "coastal-megastructure", "volcanic-foundry", "alpine-viaduct",
    "overgrown-botanical-temple", "deep-geological-cavern", "abandoned-research-city",
    "grand-reservoir-aqueduct", "native-architecture-quarter",
)

NATIVE_SCENES = (
    "industrial-canyon-metropolis", "subterranean-megastructure", "mountainside-transit-arcology",
    "flooded-industrial-underworks", "terraced-coastal-settlement", "suspension-bridge-complex",
)


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--scenes", nargs="+", choices=SCENES + NATIVE_SCENES, required=True)
    parser.add_argument("--native-expansion", action="store_true")
    parser.add_argument("--native-hierarchy", action="store_true",
                        help="Exercise the optional source-built strata_district v1 sampler")
    parser.add_argument("--native-candidate", type=Path,
                        help="Explicit same-source pinned native candidate directory; original donor route remains unchanged")
    args = parser.parse_args()
    hierarchy = args.native_hierarchy or os.environ.get("STRATA_NATIVE_HIERARCHY") == "1"
    require(not hierarchy or args.native_expansion,
            "Native hierarchy requires the complete six-family native expansion")
    require(len(set(args.scenes)) == len(args.scenes), "Duplicate scene")
    expected = NATIVE_SCENES if args.native_expansion else SCENES
    require(set(args.scenes) == set(expected), "Campaign must preserve its complete registered scene population")
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    tree = subprocess.check_output(["git", "rev-parse", "HEAD^{tree}"], cwd=ROOT, text=True).strip()
    require(source == os.environ.get("GITHUB_SHA", source), "Checkout differs from expected workflow source")
    command = [str(args.godot.resolve()), "--audio-driver", "Dummy", "--rendering-method",
               "gl_compatibility", "--rendering-driver", "opengl3", "--path", str(ROOT / "godot")]
    report = {"schema": "strata-worldgen-campaign-v1", "source_commit": source,
              "native_hierarchy": hierarchy,
              "source_tree": tree, "godot_sha256": sha(args.godot.resolve()),
              "scenes": {}, "processes": [], "errors": []}
    custody = None

    def persist():
        (output / "campaign.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")

    def run(label, flags, env):
        env = dict(env, STRATA_NATIVE_HIERARCHY="1" if hierarchy else "0")
        if custody is not None:
            custody.checkpoint("before:" + label)
        result = metrics.execute(command + flags, output / label, env, 600)
        report["processes"].append({"label": label, **result})
        persist()
        if custody is not None:
            custody.checkpoint("after:" + label)
        require(result["status"] == "passed", label + ": process failed")
        return result

    try:
        if args.native_candidate is not None:
            from strata_worldgen_candidate import CandidateCustody
            custody = CandidateCustody(ROOT, args.godot, args.native_candidate, output, source, tree)
            report["candidate_custody"] = custody.receipt
            persist()
        env = case_environment(output / "bootstrap-userdata")
        run("import-project", ["--headless", "--editor", "--quit"], env)
        script = "test_strata_native_districts" if args.native_expansion else "test_strata_worldgen"
        marker = "STRATA_NATIVE_DISTRICTS " if args.native_expansion else "STRATA_WORLDGEN "
        run("source-regression", ["--headless", "--script", f"res://tests/{script}.gd"], env)
        log = (output / "source-regression/process.log").read_text(encoding="utf-8")
        markers = [line.removeprefix(marker) for line in log.splitlines() if line.startswith(marker)]
        require(len(markers) == 1, "Missing or repeated source regression marker")
        source_result = json.loads(markers[0])
        require(not source_result["failures"] and len(source_result["observations"]) == len(expected),
                "Incomplete registered source regression")
        report["source_regression"] = source_result
    except Exception as error:
        report["errors"].append(str(error))
        persist()
        return 1

    for scene in args.scenes:
        env = case_environment(output / scene / "userdata")
        entry = report["scenes"][scene] = {}
        try:
            for phase in ("install", "reopen"):
                evidence = output / scene / "evidence" / phase
                evidence.mkdir(parents=True)
                receipt = evidence / "report.json"
                run(scene + "/" + phase, ["--script", "res://tools/qualify_workbench_strata4.gd"],
                    dict(env, CYBERSAND_SOURCE_REVISION=source, STRATA_SCENE=scene,
                         STRATA_PHASE=phase, STRATA_EVIDENCE=str(evidence), STRATA_REPORT=str(receipt)))
                observed = json.loads(receipt.read_text(encoding="utf-8"))
                require(observed["source_revision"] == source and observed["scene"] == scene and
                        observed["phase"] == phase and observed["completed"] and not observed["failures"],
                        "Incomplete or wrong-source graphical receipt")
                require(observed["display_server"] != "headless" and observed["framebuffers"],
                        "No actual graphical framebuffer")
                require(set(observed["plane_native_hashes"]) == {"play", "scripted", "effects", "background"},
                        "Missing native plane hash")
                saved = Path(observed["save"]["path"]).resolve()
                require(saved.is_relative_to((output / scene / "userdata").resolve()) and
                        sha(saved) == observed["save"]["sha256"], "Save identity or scope mismatch")
                if args.native_expansion and phase == "install":
                    require(observed["composition"]["regions"] and observed["generation_metrics"]["regions"],
                            "Missing native composition execution evidence")
                entry[phase] = observed
                persist()
            require(entry["install"]["process_id"] != entry["reopen"]["process_id"],
                    "Fresh process reopen required")
            for key in ("plane_native_hashes", "save"):
                require(entry["install"][key] == entry["reopen"][key], key + " differs after fresh reopen")
            entry["status"] = "passed"
        except Exception as error:
            entry["status"] = "failed"
            report["errors"].append(scene + ": " + str(error))
        persist()
    return int(bool(report["errors"]))


if __name__ == "__main__":
    sys.exit(main())
