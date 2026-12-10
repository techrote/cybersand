"""Replay the retained failed emission crossover without granting admission.

The unchanged second attempt1200-second timeout and incomplete twelve-capture population
remain failures. Complete retained rows still have their physical/image and
source custody independently checked. No missing row is synthesized.
"""
from __future__ import annotations

import argparse
import ast
import hashlib
import importlib.util
import json
from pathlib import Path
import re
import subprocess
import sys
import zipfile

import numpy as np

SOURCE = "b34946e568027354f531c725fbdef21d7030779b"
TREE = "3cd25bc2eb57537a2865aa2049ea5b5d5af9257a"
OBSERVER = "e342746978e40df2faee04383f30dc99fcec2808"
OBSERVER_TREE = "4c28964385c9700a1e1c433db3e119a6b4ebdbf2"
RUN = 48424720722
ARTIFACT = 16349975103
OUTER_BYTES = 1054657
OUTER_SHA = "3ef9ee8df89cfddb1712bf5535b47de9010b53e316802ca93cfa2789144e9871"
Q = "3be9720fdae430086f5cc2b96c4241f6fa57e5d5"
BUILD = "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
READER_SOURCE = "5687508bdcc38810a03267d42fb3285b519192ea"
READER_PATH = "tools/admission_003/completion_005/correctness/emission_fixedwork_readback_v2.py"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def load(path):
    return json.loads(Path(path).read_bytes())


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--repository", type=Path, required=True)
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    root, evidence = args.repository.resolve(), args.evidence.resolve()

    def git(*arguments):
        return subprocess.check_output(["git", "-C", str(root), *arguments], timeout=300)

    outer = (evidence / "original-artifact.zip").read_bytes()
    require(len(outer) == OUTER_BYTES and sha(outer) == OUTER_SHA, "Original archive identity differs")
    provider_run = load(evidence / "run.json")
    provider_artifacts = load(evidence / "artifacts.json")
    require(provider_run["id"] == RUN and provider_run["run_attempt"] == 2
            and provider_run["head_sha"] == OBSERVER and provider_run["status"] == "completed"
            and provider_run["conclusion"] == "failure", "Original failed run identity differs")
    require(provider_artifacts["total_count"] == 2 and len(provider_artifacts["artifacts"]) == 2
            and {a["id"] for a in provider_artifacts["artifacts"]} == {16347035661, ARTIFACT},
            "Original artifact inventory differs")
    artifact = next(a for a in provider_artifacts["artifacts"] if a["id"] == ARTIFACT)
    require(artifact["id"] == ARTIFACT and artifact["size_in_bytes"] == OUTER_BYTES
            and artifact["name"] == "completion005-mature-step-boundaries-48424720722-2"
            and artifact["digest"] == "sha256:" + OUTER_SHA
            and artifact["workflow_run"]["id"] == RUN
            and artifact["workflow_run"]["head_sha"] == OBSERVER, "Original artifact association differs")
    jobs = load(evidence / "jobs.json")
    require(jobs["total_count"] == len(jobs["jobs"]) == 1
            and jobs["jobs"][0]["id"] == 148756446711
            and jobs["jobs"][0]["run_id"] == RUN and jobs["jobs"][0]["run_attempt"] == 2
            and jobs["jobs"][0]["head_sha"] == OBSERVER
            and jobs["jobs"][0]["status"] == "completed"
            and jobs["jobs"][0]["conclusion"] == "failure", "Exact failed retry job differs")
    retained = evidence / "extracted"
    members = []
    with zipfile.ZipFile(evidence / "original-artifact.zip") as archive:
        names = [i.filename for i in archive.infolist() if not i.is_dir()]
        require(len(names) == len(set(names)) == 37, "Original member population differs")
        require(set(names) == {p.relative_to(retained).as_posix() for p in retained.rglob("*") if p.is_file()},
                "Retained member inventory is open")
        for name in sorted(names):
            path = retained / name
            require(not path.is_symlink() and path.resolve().is_relative_to(retained)
                    and path.read_bytes() == archive.read(name), "Original member differs: " + name)
            data = path.read_bytes()
            members.append({"path": name, "bytes": len(data), "sha256": sha(data)})
    directory = retained / "mature-step-boundaries"
    report = load(directory / "mature-step-boundaries-run.json")
    require(report["status"] == "failed" and not report["errors"]
            and report["source_expected"] == {"commit": SOURCE, "tree": TREE}
            and report["source"]["commit"] == SOURCE and report["source"]["tree"] == TREE
            and report["observer"] == {"commit": OBSERVER, "tree": OBSERVER_TREE}
            and report["run_id"] == str(RUN) and report["attempt"] == "2"
            and report["original_acceptance"] is False and report["physical_acceptance"] is False,
            "Application/observer or failed disposition differs")
    for commit, tree in [(SOURCE, TREE), (OBSERVER, OBSERVER_TREE)]:
        require(git("rev-parse", commit + "^{tree}").decode().strip() == tree, "Git tree differs")
    for name, expected in report["observer_inputs"].items():
        require(sha(git("show", OBSERVER + ":" + name)) == expected, "Immutable observer source differs")
    probe = directory / "observer-input.gd"
    probe_sha = sha(probe.read_bytes())
    require(probe_sha == report["observer_inputs"]["tools/admission_003/completion_005/performance/probe_emission_fixedwork.gd"]
            == "2735e610d4014ef0d1785754ce3d986be13feee57d6037a1e524fde223fb6875", "Executed probe differs")
    reader_bytes = (root / READER_PATH).read_bytes()
    require(reader_bytes == git("show", READER_SOURCE + ":" + READER_PATH), "Offline reader differs")
    spec = importlib.util.spec_from_file_location("emission_reader_v2", root / READER_PATH)
    reader = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(reader)
    # Only reporting differs from the original immutable producer's reader.
    old_reader = ast.parse(git("show", OBSERVER + ":tools/admission_003/completion_005/performance/emission_fixedwork_readback.py"))
    new_reader = ast.parse(reader_bytes)
    for function in (n for n in old_reader.body if isinstance(n, ast.FunctionDef) and n.name != "validate_captures"):
        other = next(n for n in new_reader.body if isinstance(n, ast.FunctionDef) and n.name == function.name)
        require(ast.dump(function) == ast.dump(other), "Original Step predicate changed")

    # Join every actual checkout-form source hash to its immutable Git input.
    windows_ast = ast.parse(git("show", SOURCE + ":tools/ci/run_windows_godot_regressions.py"))
    scopes = next(ast.literal_eval(n.value) for n in windows_ast.body if isinstance(n, ast.Assign)
                  and any(isinstance(t, ast.Name) and t.id == "INPUT_SCOPES" for t in n.targets))
    expected_paths = sorted(p for p in git("ls-tree", "-r", "--name-only", SOURCE, "--", *scopes).decode().splitlines()
                            if not p.startswith("godot/.godot/"))
    require(expected_paths == sorted(report["source"]["inputs"]) and len(expected_paths) == 2003,
            "Original source input population differs")
    attribute_names = [p for p in git("ls-tree", "-r", "--name-only", SOURCE).decode().splitlines()
                       if p == ".gitattributes" or p.endswith("/.gitattributes")]
    attributes = {p: git("show", SOURCE + ":" + p) for p in attribute_names}
    sys.path.insert(0, str(root / "tools/play"))
    import palette_checkout_custody as checkout
    require(Path(checkout.__file__).read_bytes() == git("show", SOURCE + ":tools/play/palette_checkout_custody.py"),
            "Original checkout-form reader differs")
    materialized = []
    native_eol_forms = []
    lfs_receipt = load(retained / "candidate-lfs/receipt.json")
    require(lfs_receipt["status"] == "passed" and lfs_receipt["source_commit"] == SOURCE
            and len(lfs_receipt["objects"]) == 3, "Original materialization receipt differs")
    for name, raw in attributes.items():
        parent = name.rsplit("/", 1)[0] + "/" if "/" in name else ""
        if not parent or any(path.startswith(parent) for path in expected_paths):
            require((root / name).read_bytes() == raw, "Git checkout attributes differ from immutable source")
    native = report["runtime"]["native_source_inputs"]
    for start in range(0, len(expected_paths), 100):
        batch = expected_paths[start:start + 100]
        packed = subprocess.run(["git", "-C", str(root), "cat-file", "--batch"],
            input="".join(SOURCE + ":" + p + "\n" for p in batch).encode(), stdout=subprocess.PIPE,
            check=True, timeout=300).stdout
        offset = 0
        for name in batch:
            end = packed.index(b"\n", offset)
            header = packed[offset:end].split()
            require(len(header) == 3 and header[1] == b"blob", "Missing source blob")
            size = int(header[2]); offset = end + 1
            raw = packed[offset:offset + size]; offset += size + 1
            allowed = checkout.allowed_checkout_digests(name, raw, attributes)
            pointer = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize (\d+)\n", raw)
            runtime = next((r for r in lfs_receipt["objects"] if r["path"] == name), None)
            if runtime:
                require(pointer is not None and runtime["sha256"] == pointer[1].decode()
                        and runtime["bytes"] == int(pointer[2])
                        and runtime["actual_sha256"] == runtime["sha256"]
                        and runtime["actual_bytes"] == runtime["bytes"], "Runtime LFS input differs")
                allowed = {pointer[1].decode()}; materialized.append(name)
            observed_digest = report["source"]["inputs"][name]
            if observed_digest not in allowed and checkout._attributes(name, attributes) == {"text": "auto"}:
                # This observer sets autocrlf=false, but unlike the original
                # palette cohort it does not set core.eol=lf. Git's native
                # Windows text=auto checkout uses CRLF. Reproduce the actual
                # conversion with Git under the authenticated attributes;
                # never normalize an observed digest or a filtered input.
                native_form = git("-c", "core.autocrlf=false", "-c", "core.eol=crlf",
                                  "cat-file", "--filters", SOURCE + ":" + name)
                require(sha(native_form) == observed_digest, "Native Windows checkout differs: " + name)
                native_eol_forms.append({"path": name, "git_sha256": sha(raw),
                                         "native_windows_sha256": sha(native_form)})
                allowed.add(sha(native_form))
            require(report["source"]["inputs"][name] in allowed, "Original source bytes differ: " + name)
            if name in native:
                require(native[name] == sha(raw), "Actual compiled input differs: " + name)
        require(offset == len(packed), "Unexpected Git batch payload")
    custody_ast = ast.parse(git("show", Q + ":tools/cumulative_runtime_preflight/custody.py"))
    native_scopes = next(ast.literal_eval(n.value) for n in custody_ast.body if isinstance(n, ast.Assign)
                         and any(isinstance(t, ast.Name) and t.id == "SCOPES" for t in n.targets))
    compiled = git("ls-tree", "-r", "-z", BUILD, "--", *native_scopes)
    require(compiled == git("ls-tree", "-r", "-z", SOURCE, "--", *native_scopes)
            and len([v for v in compiled.split(b"\0") if v]) == 163,
            "Complete native build inputs changed")
    require(report["runtime"]["runtime_source_commit"] == report["runtime"]["runtime_build_commit"] == BUILD,
            "Compiled native source relabelled")
    for path, digest in report["publication_frontier"].items():
        require(sha(git("show", SOURCE + ":" + path)) == digest
                and git("show", SOURCE + ":" + path) == git("show", Q + ":" + path), "Publication frontier changed")

    require(len(report["cases"]) == 2, "Original process population differs")
    for index, entry in enumerate(report["cases"]):
        process = entry["process"]
        name = process["name"]
        case_dir = directory / (f"{index:02d}-" + name)
        raw = (case_dir / process["log"]).read_bytes()
        require(sha(raw) == entry["log_sha256"] == process["log_sha256"], "Process log differs")
        require(len(set(entry["profile_roots"].values())) == 7, "Fresh profile inventory differs")
        if index == 0:
            require(process["status"] == "passed" and process["returncode"] == 0
                    and process["natural_completion"] is True, "Import failed")
        else:
            require(entry["failed"] is True and process["status"] == "timeout"
                    and process["seconds"] == 1200.093 and process["timeout_seconds"] == 1200
                    and process["timeout_kind"] == "case_deadline" and process["returncode"] is None
                    and process["natural_completion"] is False, "Original timeout was relabelled")
    entry = report["cases"][1]
    case_dir = directory / "01-completion005_mature_step_boundaries"
    capture_dir = case_dir / "completion005_mature_step_boundaries-artifacts"
    steps = [json.loads(line) for line in (capture_dir / "step-boundaries.jsonl").read_text().splitlines()]
    captures = [json.loads(line) for line in (capture_dir / "emission-fixedwork-captures.jsonl").read_text().splitlines()]
    require(steps == entry["observations"] and len(steps) == 329 and len(captures) == 8,
            "Actual retained fixed-work population differs")
    fixture_sha = sha(git("show", SOURCE + ":godot/tests/test_megaflora_performance_app.gd"))
    step_result = reader.validate_observations(steps, probe_sha, fixture_sha, False, SOURCE)
    require(step_result == entry["diagnostic_readback"], "Independent Step replay differs")
    capture_result = reader.validate_captures(captures, capture_dir, probe_sha, SOURCE, False, steps)
    require(capture_result["status"] == "NOT_ESTABLISHED" and capture_result["missing_capture_count"] == 4
            and not capture_result["byte_exact_hdr"] and not capture_result["complete_inputs_equal_within_each_rest"],
            "Incomplete population gained equality credit")
    refusals = {}
    for name, check in [
        ("incomplete_original_514_steps", lambda: reader.validate_observations(steps, probe_sha, fixture_sha, True, SOURCE)),
        ("incomplete_original_12_captures", lambda: reader.validate_captures(captures, capture_dir, probe_sha, SOURCE, True, steps)),
    ]:
        try:
            check()
        except ValueError as error:
            refusals[name] = str(error)
        else:
            raise ValueError("Incomplete original population accepted: " + name)
    phases = []
    for phase in reader.PHASES:
        selected = [r for r in steps if r["phase"] == phase and r["phase_index"] < 256]
        balanced_complete = len(selected) == 256
        require(len(selected) == (256 if phase == reader.PHASES[0] else 72), "Retained phase population differs")
        arms = {}
        for arm in (False, True):
            arm_rows = [r for r in selected if r["reuse_arm"] is arm]
            require(len(arm_rows) == (128 if balanced_complete else (8 if arm else 64)), "Retained arm population differs")
            arms["reuse" if arm else "literal"] = {
                "steps": len(arm_rows),
                "acknowledgement_ms": reader.distribution([(r["observed_usec"] - r["requested_usec"]) / 1000 for r in arm_rows]),
                "native_ms": reader.distribution([r["after"]["native_ms"] for r in arm_rows]),
                "guarded_reuse_increment": sum(r["after"]["reuse"]["guarded_reuses"] - r["before"]["reuse"]["guarded_reuses"] for r in arm_rows),
                "visited_cells": sum(r["after"]["visited_cells"] for r in arm_rows),
                "scheduled_jobs": sum(r["after"]["scheduled_jobs"] for r in arm_rows),
                "eligible_cores": sum(r["after"]["eligible_cores"] for r in arm_rows),
                "moves": sum(r["after"]["moves"] for r in arm_rows),
                "arm_transition_usec": sum(r["arm_transition_usec"] for r in arm_rows),
            }
        phase_caps = [c for c in captures if c["phase"] == phase]
        first = phase_caps[0]
        raw = (capture_dir / first["raw"]).read_bytes()
        pixels = np.frombuffer(raw, dtype="<f4" if first["format"] == 11 else "<f2")
        inputs = {}
        for history in ("current", "previous"):
            value = first[history + "_input"]
            payload = (capture_dir / value["file"]).read_bytes()
            ids, counts = np.unique(np.frombuffer(payload, dtype=np.uint8)[::2], return_counts=True)
            inputs[history] = {**value, "material_population": {str(int(k)): int(v) for k, v in zip(ids, counts)}}
        phases.append({"phase": phase, "arms": arms,
            "balanced_complete_population": balanced_complete,
            "acknowledgement_sum_change_percent": (100 * (arms["reuse"]["acknowledgement_ms"]["sum"] / arms["literal"]["acknowledgement_ms"]["sum"] - 1)) if balanced_complete else None,
            "performance_comparison_established": balanced_complete,
            "available_capture_boundaries": [c["boundary"] for c in phase_caps],
            "available_captures_byte_exact": True,
            "full_six_boundary_capture_population": len(phase_caps) == 6,
            "complete_immutable_inputs": inputs,
            "hdr": {"format": first["format"], "size": first["size"], "sha256": first["raw_sha256"],
                    "minimum": float(pixels.min()), "maximum": float(pixels.max()),
                    "nonzero_channels": int(np.count_nonzero(pixels))},
            "capture_usec": sum(c["capture_usec"] for c in phase_caps)})
    recorded = {c["raw"] for c in captures}
    unjoined_raw = [{"file": p.name, "bytes": p.stat().st_size, "sha256": sha(p.read_bytes()),
                    "disposition": "NO_CAPTURE_IDENTITY_CREDIT"}
                   for p in sorted(capture_dir.glob("*.rgba")) if p.name not in recorded]
    raw_log = (case_dir / entry["process"]["log"]).read_text()
    checks = [line for line in raw_log.splitlines() if line.startswith("ART_UNDO_CHECK ")]
    require("SCRIPT ERROR" not in raw_log and all(line.endswith("true") for line in checks),
            "Unexpected script or inherited assertion failure")
    result = {
        "schema": "cybersand.completion005.emission-fixedwork-attempt2-independent-adjudication.v1",
        "status": "FAIL", "reason": "Second unchanged attempt also reached original1200-second timeout; only329of514Steps and8of12captures",
        "source": SOURCE, "tree": TREE, "observer": OBSERVER, "observer_tree": OBSERVER_TREE,
        "reader_source": READER_SOURCE, "reader_sha256": sha(reader_bytes),
        "run": RUN, "attempt": 2, "job": 148756446711,
        "artifact": {"id": ARTIFACT, "bytes": OUTER_BYTES, "sha256": OUTER_SHA},
        "custody": {"members": len(members), "bytes": sum(m["bytes"] for m in members), "member_manifest": members,
                    "source_inputs": len(expected_paths), "compiled_inputs": 163,
                    "materialized_runtime_paths": materialized, "native_windows_checkout_forms": native_eol_forms},
        "original_process": entry["process"], "original_art_checks_before_timeout": len(checks),
        "original_failed_art_checks": 0, "script_errors": 0,
        "original_partial_capture_report_preserved": entry["fixed_work_capture_readback"],
        "complete_capture_report": capture_result, "complete_population_refusals": refusals,
        "steps": step_result, "phases": phases, "unjoined_raw_files": unjoined_raw,
        "scientific_scope": "Actual329 exact one-tick Steps. Only the pre-cut256-Step crossover is complete:128 literal plus128 reuse with zero native physical work and completed-image acknowledgement. Post-cut has64 literal plus8 reuse Steps; no balanced post-cut comparison is claimed. Eight available captures are exact within their respective phases, but the two post-cut captures both precede the reuse block. Complete12-boundary proof is not established.",
        "performance_scope": "Only the complete pre-cut same-process A/B/B/A fixed-work rest comparison is interpretable. The unequal post-cut prefix is retained without a gain estimate. Captures and arm transitions are separate overhead; host drift and whole-case timeout remain. No whole-case speedup or original qualification credit.",
        "original_acceptance": False, "full_qualification": False, "physical_acceptance": False,
    }
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"status": result["status"], "steps": len(steps), "captures": len(captures),
        "capture_status": capture_result["status"], "report_sha256": sha(args.output.read_bytes()),
        "phases": [{"phase": p["phase"], "acknowledgement_sum_change_percent": p["acknowledgement_sum_change_percent"],
                    "arms": p["arms"]} for p in phases]}))


if __name__ == "__main__":
    main()
