#!/usr/bin/env python3
"""Focused exact-production-source A/B; reused authenticated native runtime, not delivery.

The same diagnostic airspace witness is overlaid on the historical production
scripts, and the byte-identical original fragment course is repeated on all
three source variants. Failure evidence is retained; no acceptance substitution.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

from compare_coupled_mixed import canonical, committed, git, hash_file, prepare, sha, snapshot, need
from gate_records import json_record, reject_errors
from run_aerogenesis_gallery import identities, frame

OPTIMIZED = "8b579c6a613881380e1f2e5e83d82560c26d1c3a"
QUALIFIED = "b0acff0546d80acf076e965ea610720314e5f2bc"
BOUNDARY = "tests/pixelflyers/test_sustained_expedition.gd"
FRAGMENT = "tests/pixelflyers/test_airframe_coupled_destruction.gd"
ORDER = ("qualified", "optimized", "candidate", "candidate", "optimized", "qualified")
PINNED = {
    "posix": ("18d5e6e45dbe12af48c6721b10d66be97ad3a5372de91148ac50c8136f3263df",
              "566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a",
              "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75"),
    "nt": ("9ef8cd9efef8565e4e2757163290a4550463b003c921f9e980bc628afedbc8d6",
           "b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7",
           "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c"),
}


def isolated_env(directory, revision):
    roots = directory / "user"
    for name in ("data", "config", "cache", "appdata", "localappdata"):
        (roots / name).mkdir(parents=True)
    env = os.environ | {"CYBERSAND_SOURCE_REVISION": revision,
                        "PIXELFLYERS_SOURCE_COMMIT": revision,
                        "XDG_DATA_HOME": str(roots/"data"),
                        "XDG_CONFIG_HOME": str(roots/"config"),
                        "XDG_CACHE_HOME": str(roots/"cache")}
    if os.name == "nt":
        env.update({"APPDATA": str(roots/"appdata"), "LOCALAPPDATA": str(roots/"localappdata")})
    return env


def execute(engine, project, directory, revision, kind, runtime, expected_boundary=None):
    directory.mkdir()
    env = isolated_env(directory, revision)
    log, evidence = directory/"application.log", directory/"receipt.json"
    row = {"source_commit": revision, "kind": kind, "status": "FAIL", "resources_before": snapshot(directory)}
    identity = identities(engine, project)
    start = time.monotonic()
    if kind == "boundary":
        env["PIXELFLYERS_SUSTAINED_EVIDENCE"] = str(evidence)
        env["PIXELFLYERS_WORKBENCH_EVIDENCE"] = str(directory/"partial.json")
        command = [str(engine), "--headless", "--path", str(project), "--script", "res://"+BOUNDARY,
                   "--", "--pixelflyers", "--pixelflyers-route=boundary_witness"]
    else:
        env["PIXELFLYERS_COUPLED_DESTRUCTION_EVIDENCE"] = str(evidence)
        command = [str(engine), "--path", str(project)]
        if os.name == "nt":
            env["PIXELFLYERS_DESTRUCTION_SCREENSHOTS"] = str(directory)
            command += ["--rendering-method", "gl_compatibility", "--rendering-driver",
                        "opengl3_angle", "--render-thread", "safe", "--audio-driver", "Dummy"]
        else:
            command += ["--headless"]
        command += ["--script", "res://"+FRAGMENT, "--", "--pixelflyers", "--fragment-impact-only"]
    try:
        with log.open("w", encoding="utf-8") as stream:
            process = subprocess.run(command, stdout=stream, stderr=subprocess.STDOUT, env=env, timeout=420)
        row["exit_code"] = process.returncode
        data = json.loads(evidence.read_text(encoding="utf-8"))
        text = log.read_text(encoding="utf-8", errors="replace")
        need(data["native_sha256"] == runtime == data["native_sha256_start"], "Native runtime changed")
        need(identities(engine, project) == identity, "Source or runtime changed during focused witness")
        row["receipt_sha256"] = hash_file(evidence)
        if kind == "boundary":
            terminal = json_record(text, ("PIXELFLYERS_SUSTAINED_RESULT ", None, None))
            need(terminal == data and data["source_commit"] == revision, "Boundary receipt identity")
            result = data["result"]
            row["result"] = result
            if expected_boundary == "refused":
                # Genuine old rejection is accepted only as negative evidence,
                # not if the engine failed, stalled elsewhere or lacked a receipt.
                need(process.returncode == 1 and data["status"] == "FAIL"
                     and "finite canvas edge" in result["refusal"]
                     and result["reentry_step"] < 0 and 0 <= result["physical_steps"] < 180,
                     "Original finite-edge refusal not causally reproduced")
                need(not any(x in text for x in ("SCRIPT ERROR", "Parse Error", "Failed to load")), "Invalid baseline execution")
                row["status"] = "EXPECTED_REFUSAL"
            else:
                reject_errors(text)
                need(process.returncode == 0 and data["status"] == "PASS" and not data["failures"]
                     and result["exit_step"] >= 0 and result["reentry_step"] > result["exit_step"]
                     and result["native_steps"] >= result["physical_steps"]-2
                     and result["physical_steps"] >= 180, "Corrected airspace gate")
                row["status"] = "PASS"
        else:
            terminal = json_record(text, ("PIXELFLYERS_COUPLED_DESTRUCTION_RESULT ", None, None))
            need(data["complete"] is True and terminal["complete"] is True and terminal["checks"] == data["checks"]
                 and terminal["failures"] == data["failures"] and terminal["native_sha256"] == runtime
                 and terminal["stages"] == len(data["stages"]), "Fragment receipt identity")
            row["failures"] = data["failures"]
            row["display"] = data["display"]
            row["stages"] = data["stages"]
            if process.returncode == 0:
                reject_errors(text)
                need(not data["failures"] and data["checks"] > 0 and len(data["stages"]) == 1, "Original fragment course failed")
                stage = data["stages"][0]
                need(stage["stage"] == "ordinary_continuing_fragment_impacts"
                     and len(stage["contacts"]) >= 2
                     and all(c["receipt"]["accepted"] and c["receipt"]["changed_cells"] > 0 for c in stage["contacts"])
                     and stage["ledger_before"]["total"] == stage["ledger_after"]["total"], "Original physical predicates")
                if os.name == "nt":
                    need(data["display"] not in ("", "headless") and len(data["rendered_captures"]) == 1, "Rendered fragment evidence missing")
                    cap = data["rendered_captures"][0]
                    need(cap["name"] == "fragment-after-second-impact" and cap["source_commit_declared"] == revision
                         and cap["native_runtime_sha256"] == runtime and cap["engine_binary_sha256"] == identity["engine_sha256"]
                         and cap["rapier_binary_sha256"] == identity["rapier_sha256"]
                         and cap["source_files_sha256"] == identity["source_files_sha256"]
                         and cap["actor_authority"] == "completed_physics" and cap["all_bodies_in_view"] is True,
                         "Rendered fragment identity/ownership mismatch")
                    row["frame"] = frame(directory/(cap["name"]+".png"), cap)
                row["status"] = "PASS"
            else:
                row["reason"] = "Original executed fragment predicate failed; retained negative receipt"
    except (ValueError, KeyError, OSError, subprocess.TimeoutExpired) as error:
        row["reason"] = str(error)
    row["wall_seconds"] = time.monotonic()-start
    row["resources_after"] = snapshot(directory)
    if log.is_file():
        row["log_sha256"] = hash_file(log)
    return row


def main(args):
    output, source, engine = args.output.resolve(), args.project.resolve(), args.godot.resolve()
    output.mkdir(parents=True, exist_ok=False)
    head = git("rev-parse", "HEAD").decode().strip()
    revisions = {"qualified": QUALIFIED, "optimized": OPTIMIZED, "candidate": head}
    need(head == os.environ.get("CYBERSAND_SOURCE_REVISION"), "Checkout source identity")
    manifest = json.loads(args.native_manifest.read_text(encoding="utf-8"))
    runtime, rapier, engine_sha = PINNED[os.name]
    idn = identities(engine, source)
    need(manifest["source_commit"] == OPTIMIZED and manifest["sha256"] == runtime
         and idn["native_sha256"] == runtime and idn["rapier_sha256"] == rapier
         and idn["launcher_sha256"] == engine_sha, "Frozen historical runtime/engine bytes")
    if os.name == "nt":
        need(idn["engine_sha256"] == "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8", "Frozen GUI engine")
    fixture = sha(canonical((source/FRAGMENT).read_bytes()))
    witness = hash_file(source/BOUNDARY)
    for revision in revisions.values():
        need(sha(canonical(committed(revision, "godot/"+FRAGMENT))) == fixture, "Original fragment fixture differs")
        for group in ("source_inputs", "builder_inputs"):
            for path, expected in manifest[group].items():
                need(sha(canonical(committed(revision, path))) == expected, "Native input changed: "+path)
        need(not git("diff", "--name-only", revision, head, "--", "native", "godot/native_extension"), "Native source roster differs")
    report = {"schema": "pixelflyers-closure-focused-v1", "revisions": revisions,
              "reused_runtime_source": OPTIMIZED, "native_sha256": runtime, "rapier_sha256": rapier,
              "engine_sha256": engine_sha, "fragment_fixture_canonical_sha256": fixture,
              "boundary_diagnostic_sha256": witness, "resources_intake": snapshot(output),
              "rows": [], "staging": {},
              "scope": "Historical production scripts; one common diagnostic boundary witness overlay. "
                       "Original fragment fixture bytes unchanged. Reused exact native inputs, not a final-source distribution."}
    def save():
        (output/"comparison.json").write_text(json.dumps(report, indent=2)+"\n", encoding="utf-8")
    save()
    with tempfile.TemporaryDirectory(prefix="pxf-closure-") as scratch:
        variants = {}
        for label, revision in revisions.items():
            project = Path(scratch)/label
            report["staging"][label] = prepare(source, project, revision, head)
            if label == "optimized":
                shutil.copyfile(source/BOUNDARY, project/BOUNDARY)
                need(hash_file(project/BOUNDARY) == witness, "Diagnostic overlay mismatch")
            with (output/(label+"-import.log")).open("w", encoding="utf-8") as stream:
                result = subprocess.run([str(engine), "--headless", "--path", str(project), "--editor", "--quit"],
                                        stdout=stream, stderr=subprocess.STDOUT, timeout=180)
            need(result.returncode == 0, "Variant import failed: "+label)
            variants[label] = project
        save()
        for label, expected in (("optimized", "refused"), ("candidate", "passed")):
            row = execute(engine, variants[label], output/("boundary-"+label), revisions[label], "boundary", runtime, expected)
            row["variant"] = label
            report["rows"].append(row)
            save()
        for index, label in enumerate(ORDER):
            row = execute(engine, variants[label], output/(f"fragment-{index:02d}-"+label), revisions[label], "fragment", runtime)
            row["variant"] = label
            report["rows"].append(row)
            save()
    rows = report["rows"]
    report["boundary_passed"] = [r["status"] for r in rows[:2]] == ["EXPECTED_REFUSAL", "PASS"]
    report["candidate_fragment_passed"] = sum(r["status"] == "PASS" and r["variant"] == "candidate" for r in rows[2:]) == 2
    report["qualified_fragment_repeat_passed"] = sum(r["status"] == "PASS" and r["variant"] == "qualified" for r in rows[2:]) == 2
    report["optimized_fragment_passes"] = sum(r["status"] == "PASS" and r["variant"] == "optimized" for r in rows[2:])
    report["passed"] = all(report[k] for k in ("boundary_passed", "candidate_fragment_passed", "qualified_fragment_repeat_passed"))
    report["resources_final"] = snapshot(output)
    save()
    print(json.dumps({k:v for k,v in report.items() if k not in ("rows", "staging")}))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("godot", "project", "output", "native-manifest"):
        parser.add_argument("--"+key, type=Path, required=True)
    raise SystemExit(main(parser.parse_args()))
