#!/usr/bin/env python3
"""Fresh 006B source/input join to unchanged original B scientific results.

This inventories one exact source and replays the authenticated original B/Q
raw archives. It never relabels B execution as successor execution, normalizes
worker participation, or turns the dated original failures into passes. New
compiled host inputs and production lifecycle qualification remain explicit.
"""
from __future__ import annotations

import argparse
import ast
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile

BASE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
BASE_TREE = "907bb921f42375afae6b2b909019b5682c7a3ecc"
AUTH_PUBLICATION = "ecb45d4a72bd5f0a914d5271038c37589d5fe016"
REPLAY_PUBLICATION = "77d5b8e1c3ceccbde1751f95a7e413365fd9bf0e"
DIRECTORY = "tools/admission_003/completion_005/correctness/"
AUTH_SHA = "37d98269c4ebb1c9437ecf8e4abc4ddea0a2dccaf07d4b6c87519b3ab356c273"
REPLAY_SHA = "527b14d358d3c0f3930a1f51dfc6670f78cdcc2a180fa1b2cfbb7f02d1e55498"
READERS = {
    "join_q_scientific_evidence.py": "2a3c721153e0894eb9a2bc9e42c7766c03210722ee52aa58d31ea64c8e794315",
    "join_927_scientific_evidence.py": "f698e33c73c885ab82265a63bbe12d238fb0b60c0f4a8e02e55d8b1d15a185a9",
    "replay_B_wave_default_off.py": "7fd5561f03738fe41401256f2130bf622b36ca784636254fb1958e7283407eff",
}
SCIENCE_SCOPES = ("native", "materials/catalogue", "tools/material_catalogue", "tools/wave_mt",
                  "docs/reference/liquid-solver-capability-matrix.json", ".github/workflows/wave-flow.yml")
OWNER_SCOPE = dict(disabled_spill_terminal_pins=12, stream_draw_zero_terminal_pins=4,
                   dated_default_off_policy_equalities=24, dated_checkpoint_physical_hash_equalities=72)
PARTICIPATION = [dict(process_index=i, arm=a, Q=4, B=3)
                 for i, a in [(2, "baseline"), (3, "candidate"), (19, "baseline"), (34, "baseline")]]


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def encoded(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()


def git(root, *arguments):
    return subprocess.check_output(["git", "-C", str(root), *arguments], timeout=180)


def tree_inventory(root, source, scopes):
    rows = {}
    for raw in git(root, "ls-tree", "-r", "-z", source, "--", *scopes).split(b"\0"):
        if not raw:
            continue
        metadata, path = raw.split(b"\t", 1)
        mode, kind, blob = metadata.decode().split()
        path = path.decode()
        require(kind == "blob" and mode in {"100644", "100755"} and path not in rows,
                "Unsupported or duplicate source input: " + path)
        rows[path] = dict(mode=mode, git_blob=blob)
    return rows


def content_inventory(root, source, scopes):
    paths = sorted(tree_inventory(root, source, scopes))
    request = "".join(source + ":" + path + "\n" for path in paths).encode()
    completed = subprocess.run(["git", "-C", str(root), "cat-file", "--batch"],
                               input=request, capture_output=True, timeout=180, check=True)
    data, offset, rows = completed.stdout, 0, {}
    for path in paths:
        end = data.index(b"\n", offset)
        header = data[offset:end].split()
        require(len(header) == 3 and header[1] == b"blob", "Missing exact blob: " + path)
        count = int(header[2]); offset = end + 1
        body = data[offset:offset + count]; offset += count + 1
        rows[path] = dict(git_blob=header[0].decode(), bytes=count, sha256=digest(body))
    require(offset == len(data), "Unexpected Git batch output")
    return rows


def changes(before, after):
    return {path: dict(baseline=before.get(path), successor=after.get(path))
            for path in sorted(set(before) | set(after)) if before.get(path) != after.get(path)}


def main(args):
    root, source = args.repo.resolve(), args.source
    require(re.fullmatch(r"[0-9a-f]{40}", source) is not None, "An exact full source SHA is required")
    require(git(root, "rev-parse", BASE + "^{tree}").decode().strip() == BASE_TREE, "Frozen B tree differs")
    git(root, "merge-base", "--is-ancestor", BASE, source)
    tree = git(root, "rev-parse", source + "^{tree}").decode().strip()
    if args.tree:
        require(tree == args.tree, "Selected source tree differs")
    authorized_raw = git(root, "show", AUTH_PUBLICATION + ":" + DIRECTORY + "B-scientific-application-source-join.json")
    require(digest(authorized_raw) == AUTH_SHA, "Sealed B input/result applicability differs")
    authorized = json.loads(authorized_raw)
    require(authorized["owner_authorization"]["scope"] == OWNER_SCOPE, "Bounded owner scope differs")
    sealed = git(root, "show", REPLAY_PUBLICATION + ":" + DIRECTORY + "B-wave-executed-reconciliation.json")
    require(digest(sealed) == REPLAY_SHA, "Sealed actual B scientific reconciliation differs")
    args.output.mkdir(parents=True, exist_ok=False)
    with tempfile.TemporaryDirectory(prefix="006b-original-science-") as temporary:
        readers = Path(temporary)
        for name, expected in READERS.items():
            raw = git(root, "show", REPLAY_PUBLICATION + ":" + DIRECTORY + name)
            require(digest(raw) == expected, "Original reader bytes differ: " + name)
            (readers / name).write_bytes(raw)
        replay = args.output / "original-B-wave-replay.json"
        command = [sys.executable, str(readers / "replay_B_wave_default_off.py"), "--repo", str(root),
                   "--archive", str(args.b_archive.resolve()), "--Q-archive", str(args.q_archive.resolve()),
                   "--output", str(replay.resolve())]
        result = subprocess.run(command, capture_output=True, text=True, timeout=300)
        (args.output / "original-replay.log").write_text(result.stdout + result.stderr)
        require(result.returncode == 0, "Unchanged original scientific replay failed; inspect original-replay.log")
        require(replay.read_bytes() == sealed, "Fresh original raw replay differs from sealed report")
    actual = json.loads(sealed)
    require(actual["actual_original_processes"] == 48 and actual["actual_paired_configurations"] == 24,
            "Original process population differs")
    require(actual["stronger_historical_all_protected_fields_comparison"]["status"] == "FAIL" and
            actual["stronger_historical_all_protected_fields_comparison"]["differences"] == PARTICIPATION,
            "Four explicit observed-participation differences were lost")
    custody = git(root, "show", BASE + ":tools/cumulative_runtime_preflight/custody.py")
    parsed = ast.parse(custody)
    scopes = next(ast.literal_eval(node.value) for node in parsed.body if isinstance(node, ast.Assign)
                  and any(isinstance(target, ast.Name) and target.id == "SCOPES" for target in node.targets))
    base_compiled = content_inventory(root, BASE, scopes)
    require(base_compiled == authorized["compiled_inputs"] and len(base_compiled) == 163,
            "Original 163 compiled/build input inventory differs")
    next_compiled = content_inventory(root, source, scopes)
    compiled_delta = changes(base_compiled, next_compiled)
    base_direct = content_inventory(root, BASE, list(authorized["scientific_inputs"]))
    require(base_direct == authorized["scientific_inputs"] and len(base_direct) == 85,
            "Original 85 direct scientific inputs differ")
    next_direct = content_inventory(root, source, list(base_direct))
    direct_delta = changes(base_direct, next_direct)
    expanded_before = tree_inventory(root, BASE, SCIENCE_SCOPES)
    require(len(expanded_before) == 481 and digest(encoded(expanded_before)) == authorized["expanded_scientific_inventory_sha256"],
            "Original expanded 481-entry scientific/custody scope differs")
    expanded_after = tree_inventory(root, source, SCIENCE_SCOPES)
    expanded_delta = changes(expanded_before, expanded_after)
    kernel_scopes = ("native/include", "native/src")
    core_delta = changes(tree_inventory(root, BASE, kernel_scopes), tree_inventory(root, source, kernel_scopes))
    runtime_paths = list(authorized["runtime_publication"]["unchanged_binary_pointers"])
    pointers_before = content_inventory(root, BASE, runtime_paths)
    pointers_after = content_inventory(root, source, runtime_paths)
    pointer_delta = changes(pointers_before, pointers_after)
    all_changed = changes(tree_inventory(root, BASE, ()), tree_inventory(root, source, ()))
    # Original result bytes remain identified as B. This source join is an
    # applicability record, not a waiver for scheduling/host or binary changes.
    report = dict(schema="cybersand.006b.fresh-scientific-source-result-join.v1",
                  status="INPUT_AND_ORIGINAL_RESULT_JOIN_COMPLETE",
                  source=dict(commit=source, tree=tree), baseline=dict(commit=BASE, tree=BASE_TREE),
                  reader_sha256=digest(Path(__file__).read_bytes()),
                  original_B_applicability=dict(publication=AUTH_PUBLICATION, sha256=AUTH_SHA),
                  original_B_execution=dict(publication=REPLAY_PUBLICATION, report_sha256=REPLAY_SHA,
                                           freshly_replayed=True, actual_source=actual["actual_source"],
                                           run=actual["run"], attempt=actual["attempt"], job=actual["job"]),
                  original_reader_sha256=READERS,
                  owner_authorization=authorized["owner_authorization"],
                  original_spill_result=authorized["original_spill_result"],
                  original_dated_result=actual["actual_dated_result"],
                  original_same_arm_protected_results=actual["actual_same_arm_original_scientific_predicates"],
                  stronger_historical_equality=actual["stronger_historical_all_protected_fields_comparison"],
                  four_observed_participation_differences=PARTICIPATION,
                  participation_normalized=False, authorization_broadened=False,
                  complete_compiled_input_count=len(next_compiled), complete_compiled_inputs=next_compiled,
                  changed_compiled_inputs=compiled_delta, direct_scientific_inputs=next_direct,
                  changed_direct_scientific_inputs=direct_delta, changed_native_kernel_inputs=core_delta,
                  expanded_scientific_count=len(expanded_after), expanded_scientific_inventory=expanded_after,
                  changed_expanded_scientific_inputs=expanded_delta,
                  unchanged_original_runtime_pointer_inventory=pointers_before,
                  changed_canonical_runtime_pointers=pointer_delta, complete_changed_file_inventory=all_changed,
                  historical_evidence_limitations=authorized["historical_evidence_limitations"],
                  genuine_B_native_source="5feaf97c9bde0525b360bbb3f25a978d75aaddc6",
                  genuine_B_rapier_source="ec3755372b78ab6929c86492b8e2a9eeeb3cfe52",
                  fresh_successor_binary_and_targeted_execution_required=bool(compiled_delta),
                  scientific_domain_input_review_required=bool(direct_delta or core_delta),
                  expanded_input_changes_require_explicit_classification=bool(expanded_delta),
                  new_successor_process_execution_claimed=False,
                  production_qualification=False, physical_acceptance=False, merge_approval=False,
                  scope="Fresh exact source/input and original B/Q result-byte join only. New host scheduling, publication, lifecycle, compiled binary and fixed-work acceptance are separate obligations; every original failure and four participation differences remain explicit.")
    destination = args.output / "scientific-source-result-join.json"
    destination.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n")
    print(json.dumps(dict(status=report["status"], source=source, tree=tree,
                          changed_compiled_inputs=list(compiled_delta), changed_direct_scientific_inputs=list(direct_delta),
                          changed_native_kernel_inputs=list(core_delta), changed_expanded_inputs=list(expanded_delta),
                          original_processes=48, original_failed_dated_pairs=24,
                          retained_participation_differences=4, sha256=digest(destination.read_bytes()))))
    return 0


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--source", required=True)
    parser.add_argument("--tree")
    parser.add_argument("--b-archive", type=Path, required=True)
    parser.add_argument("--q-archive", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    raise SystemExit(main(parser.parse_args()))
