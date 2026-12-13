#!/usr/bin/env python3
"""Assess the bounded 010A Water comparison without changing its strict result.

The original full-record comparator deliberately remains FAIL for different
catalogues. This separate claim requires the exact inherited 198-material
catalogue, the complete original Water conditions and finite trajectories,
source-explained readbacks, all eight original processes and immutable inputs.
Unknown differences refuse. It is not owner acceptance or broad solver proof.
"""
from __future__ import annotations

import argparse
import ast
import copy
import hashlib
import json
import math
from pathlib import Path, PurePosixPath, PureWindowsPath
import re
import struct
import subprocess
from typing import Mapping

import run_cumulative_fidelity as strict
import stage_original_reference as original

SCHEMA = "cumulative-010a-development-water-fidelity-v1"
SOURCE_SCHEMA = "cumulative-010a-development-water-source-v1"
REVIEW_PATH = Path(__file__).with_name("development_fidelity_review.json")
REVIEW_SHA256 = "a3dfb9420c9169961a35ae9f573c6ba40a4186065e27d8adfdc82dae2ba8f75f"
BASELINE = "0622eada8ac16ab5d67857ccc27a6a5e482a74b0"
PRODUCER = "ae8c4270592be3157af1d0d78b543e71eb26a4e8"
PRODUCER_TREE = "7343ba1e1027177df7108e6e97ab5167af089d73"
RUNTIME_SHA256 = "06a82de0a1300b75f8d9156638854d061f6da8b596c2165e6803140a370681ad"
ENGINE_SHA256 = "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c"
PROBE_SHA256 = "04b4cf48d45a23f1d58874a52a553296cc9b7824d6d5ba5977a52cdf4b319aa1"
RAPIER_SHA256 = "8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22"
# Exact admission-013 successors, independently authenticated and source-reviewed.
# The historical producer/review above remain valid; all other bytes refuse.
SUCCESSOR_PRODUCER = "5f588bd3814366ba01bdc3ed602711acd4841ceb"
SUCCESSOR_PRODUCER_TREE = "6fcd1dab1d5be7fe8494899a5e603e7fd8e87e6d"
SUCCESSOR_RUNTIME_SHA256 = "d8308ec064907990329e569f2a18dd063934a7109a1ca55ae213157f1db335af"
SUCCESSOR_INPUT_DELTA = {
    "godot/native_extension/object_shard_m5_native_boundary.inc": {
        "before": "a85d3d420c90b025f2bda1d538dddbca59ded8e9911bf86cec29382327fcddd1",
        "after": "e11d75fdb375d477b73f3c46ec1a53a57e9ce14c1bd05015873570a81e4e388a"
    },
    "tools/objectshard_m5/native_debris/owner_contact.hpp": {
        "before": "242c3cc3cbf4040d839b2cff56a9367adc47fcd4079365e872904e6ae9ede1de",
        "after": "b70e10c7841715c0a8c9e39303d36247f5cbdf4a6d2c639abceb4cfc0c6883e2"
    },
    "tools/objectshard_m5/native_debris/owner_contact_qualification.inc": {
        "before": "bdd93a8467072bc914fed95466ce152a612368b51727dcaa0e0db057c5bb3d95",
        "after": "1cfca1d2fdf8cc531e8d6aa1cd681306781042a1ac67d96c7f982fb65b9387b8"
    },
    "tools/objectshard_m5/native_debris/world_lane.hpp": {
        "before": "86b590fa6875711815f4385e4db41cf96647f3c7c21f2249a72c6a3b6db48680",
        "after": "33012d389d27f6ae334de532a89f7e9e9809f82b522c42316ab6a9d5855ce9a0"
    }
}
POSE_SUCCESSOR_SHA256 = "56ecd2282fccb2f2ec58a3cc03e24505c7f672e56be5e1483ade00278e6391ce"
POSE_SUCCESSOR_GIT_BLOB = "9c579d002ec2e172825c08b323978b3ce38ad625"
POSE_BEFORE = "\t\tif initialized and (initial.display_poses[slot] != pose or initial.bodies[slot].instance_id != member.instance_id \\\n"
POSE_AFTER = "\t\t# pack_sample() records a canonical rigid basis reconstructed from the\n\t\t# actual server angle. Compare that same representation exactly; raw\n\t\t# PhysicsServer bases can differ by a float ULP after reconstruction.\n\t\t# The published owner pose below remains the unmodified server readback.\n\t\tif initialized and (initial.display_poses[slot] != Transform2D(pose.get_rotation(),pose.origin) \\\n\t\t\t\tor initial.bodies[slot].instance_id != member.instance_id \\\n"
LABELS = (
    "reference-import", "candidate-import", "reference-original-apply",
    "reference-launch", "candidate-launch", "candidate-pf-return",
    "reference-pf-return", "candidate-pf-default",
)
REQUIRED_COMPARISON_MEMBERS = (
    "parity.json", "input-identities.json", "original-owner-canvas.txt",
    "candidate-runtime.json", "development-fidelity-source.json",
    *(f"{label}/{name}" for label in LABELS for name in ("stdout.log", "result.json")),
)
REQUIRED_STAGING_MEMBERS = (
    "reference-staging.json", "original-run.json", "original-artifact.json",
    "reference-runtime/PUBPRES-RUNTIME.json", "reference-runtime/candidate-provenance.json",
    "reference-runtime/GODOT-CPP-DEPENDENCY.json",
)
COMMON_LIQUIDS = (3, 8, 12, 16, 20, 21, 24, 30, 32, 33, 36)
ADDED_LIQUIDS = {135: "resin", 142: "morph-gel", 144: "repair-gel", 149: "grey-goo", 161: "crystal-solution"}


def require(value: object, message: str) -> None:
    if not value:
        raise ValueError(message)


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def canonical(value: object) -> bytes:
    return json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=False, allow_nan=False).encode()


def equal(a: object, b: object) -> bool:
    # Python's False == 0 must not turn a changed JSON type into equality.
    return canonical(a) == canonical(b)


def payload(data: bytes) -> dict:
    def pairs(items):
        result = {}
        for key, value in items:
            require(key not in result, "Duplicate JSON field: " + key)
            result[key] = value
        return result
    def invalid(value):
        raise ValueError("Non-finite JSON value: " + value)
    value = json.loads(data, object_pairs_hook=pairs, parse_constant=invalid)
    require(type(value) is dict, "Expected a JSON object")
    return value


def keys(value: object, expected, label: str) -> None:
    require(type(value) is dict and set(value) == set(expected), "Unknown or missing fields: " + label)


def review() -> dict:
    raw = REVIEW_PATH.read_bytes()
    require(digest(raw) == REVIEW_SHA256, "Reviewed source/configuration boundary changed")
    return payload(raw)


def git(root: Path, *args: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(root), *args], timeout=120)


def committed(root: Path, revision: str, paths) -> dict[str, bytes]:
    require(re.fullmatch(r"[0-9a-f]{40}", revision), "Invalid source commit")
    names = sorted(set(paths))
    for path in names:
        pure = PurePosixPath(path)
        require(not pure.is_absolute() and pure.as_posix() == path and ".." not in pure.parts and
                not any(x in path for x in ("\\", ":", "\n", "\r", "\0")), "Unsafe source path")
    command = ["git", "-C", str(root), "cat-file", "--batch"]
    result = subprocess.run(command, input="".join(f"{revision}:{p}\n" for p in names).encode(),
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=120, check=True)
    data, pos, values = result.stdout, 0, {}
    for path in names:
        end = data.find(b"\n", pos)
        require(end >= pos, "Truncated Git object response")
        header = data[pos:end].split()
        require(len(header) == 3 and header[1] == b"blob" and header[2].isdigit(), "Source blob missing: " + path)
        size = int(header[2]); pos = end + 1
        raw = data[pos:pos + size]
        require(len(raw) == size and data[pos + size:pos + size + 1] == b"\n", "Truncated source blob")
        require(hashlib.sha1(b"blob " + str(size).encode() + b"\0" + raw).hexdigest().encode() == header[0],
                "Git blob identity mismatch")
        values[path] = raw; pos += size + 1
    require(pos == len(data), "Unexpected Git object response suffix")
    return values


def constants(raw: bytes) -> dict:
    wanted = {"CATALOGUE_SOURCES", "DOMAIN_CATALOGUE", "DOMAIN_CAPABILITY", "FAMILIES", "VARIANTS"}
    result = {}
    for node in ast.parse(raw).body:
        if isinstance(node, ast.Assign) and len(node.targets) == 1 and isinstance(node.targets[0], ast.Name):
            name = node.targets[0].id
            if name in wanted:
                require(name not in result, "Duplicate contract constant")
                result[name] = ast.literal_eval(node.value)
    keys(result, wanted, "policy contract constants")
    return result


def decode_policy(words: object) -> dict:
    require(type(words) is list and all(type(w) is int and -(1 << 31) <= w < (1 << 31) for w in words),
            "Policy must contain exact int32 words")
    require(len(words) >= 22 and words[:3] == [0x4C435057, 1, 1], "Unknown policy wire header")
    to_digest = lambda xs: b"".join((x & 0xFFFFFFFF).to_bytes(4, "big") for x in xs).hex()
    count, pos = words[19], 20
    require(0 <= count <= 198 and pos + count * 3 <= len(words), "Truncated policy assignments")
    rows = [words[pos + i * 3:pos + i * 3 + 3] for i in range(count)]; pos += count * 3
    require(rows == sorted(rows) and len({row[0] for row in rows}) == count, "Unsorted or duplicate policy assignments")
    result = {"catalogue_digest": to_digest(words[3:11]), "capability_matrix_digest": to_digest(words[11:19]),
              "assignments": rows}
    for name in ("family_blocks", "material_blocks"):
        require(pos < len(words) and 0 <= words[pos] <= 198, "Truncated policy block count")
        count = words[pos]; pos += 1; blocks = []
        for _ in range(count):
            require(pos + 3 <= len(words), "Truncated policy block header")
            owner, version, size = words[pos:pos + 3]; pos += 3
            require(0 <= size <= 64 and pos + size <= len(words), "Truncated policy block values")
            blocks.append([owner, version, words[pos:pos + size]]); pos += size
        result[name] = blocks
    require(pos == len(words), "Trailing policy words")
    return result


def derive_catalogue(blobs: Mapping[str, bytes]) -> dict:
    contract = constants(blobs["tools/lcb/policy_contract.py"])
    h = hashlib.sha256(contract["DOMAIN_CATALOGUE"])
    for path in contract["CATALOGUE_SOURCES"]:
        raw = blobs[path].replace(b"\r\n", b"\n")
        h.update(struct.pack("<I", len(path)) + path.encode() + struct.pack("<I", len(raw)) + raw)
    matrix_raw = blobs["docs/reference/liquid-solver-capability-matrix.json"].replace(b"\r\n", b"\n")
    matrix = payload(matrix_raw)
    catalogue = h.hexdigest(); capability = digest(contract["DOMAIN_CAPABILITY"] + matrix_raw)
    header = blobs["native/include/cybersand/liquid_policy_catalogue.hpp"].decode()
    for key, expected in (("kCatalogueDigest", catalogue), ("kCapabilityMatrixDigest", capability)):
        match = re.search(r"\b" + key + r"\{(.*?)\};", header, re.S)
        require(match is not None, "Missing native catalogue identity")
        found = bytes(int(x, 16) for x in re.findall(r"0x([0-9a-f]{2})", match.group(1))).hex()
        require(found == expected, "Derived and native catalogue identities differ")
    matches = re.findall(r'\{(\d+), (\d+), "([^"]+)",\s*\{\{(.*?)\}\},\s*\{\{(.*?)\}\}\}', header, re.S)
    native_rows = {int(i): {"default_family": int(f), "name": n,
                           "status": [x.strip() for x in s.split(",")],
                           "variant_mask": [int(x.strip()) for x in m.split(",")]}
                   for i, f, n, s, m in matches}
    matrix_rows = {row["material_id"]: row for row in matrix["liquid_rows"]}
    assignments = []
    for material, row in matrix_rows.items():
        selected = [name for name, cell in row["families"].items() if cell["status"] == "current_default"]
        require(len(selected) == 1, "Ambiguous default liquid family")
        assignments.append([material, contract["FAMILIES"][selected[0]], contract["VARIANTS"]["reference"]])
    require(assignments == sorted(assignments) and len(native_rows) == len(assignments), "Catalogue population drift")
    require(assignments == [[i, row["default_family"], 0] for i, row in native_rows.items()], "Native/matrix assignments differ")
    words = [0x4C435057, 1, 1]
    for value in (catalogue, capability):
        words.extend(struct.unpack(">8i", bytes.fromhex(value)))
    words += [len(assignments), *(x for row in assignments for x in row), 0, 0]
    return {"material_descriptor_count": matrix["material_descriptor_count"],
            "matrix_rows": {str(k): v for k, v in matrix_rows.items()},
            "native_rows": {str(k): v for k, v in native_rows.items()},
            "policy": decode_policy(words), "wire": words}


def reviewed_main_successor(base: bytes, current: bytes) -> dict:
    """Admit only exact reviewed STRATA and canonical-pose source successors."""
    boundary = review()["application_source_successor"]
    require(boundary["kind"] == "strata-palette-owner-handoff-v1" and
            boundary["path"] == "godot/scripts/main.gd" and
            boundary["base_source_commit"] == review()["reviewed_observation"]["source_commit"] and
            digest(base) == boundary["before_sha256"] == review()["source_sha256"]["candidate"][boundary["path"]],
            "STRATA application source predecessor differs")
    text = base.decode()
    require(text.count(boundary["insert_before"]) == 1 and text.count(boundary["guard_before"]) == 1,
            "STRATA source repair anchors differ")
    expected = text.replace(boundary["insert_before"], boundary["inserted_helpers"] + boundary["insert_before"], 1)
    expected = expected.replace(boundary["guard_before"], boundary["guard_after"], 1).encode()
    require(digest(expected) == boundary["after_sha256"] and
            hashlib.sha1(b"blob " + str(len(expected)).encode() + b"\0" + expected).hexdigest() == boundary["after_git_blob"],
            "STRATA source successor is not the exact reviewed blob")
    require(expected.decode().count(POSE_BEFORE) == 1, "Canonical-pose predecessor anchor differs")
    pose_successor = expected.decode().replace(POSE_BEFORE, POSE_AFTER, 1).encode()
    require(digest(pose_successor) == POSE_SUCCESSOR_SHA256 and
            hashlib.sha1(b"blob " + str(len(pose_successor)).encode() + b"\0" + pose_successor).hexdigest() == POSE_SUCCESSOR_GIT_BLOB,
            "Canonical-pose successor is not the exact reviewed blob")
    require(current in (base, expected, pose_successor), "Unknown Main source outside the bounded reviewed repairs")
    result = {"path": boundary["path"], "before_sha256": boundary["before_sha256"],
            "reviewed_successor_sha256": boundary["after_sha256"], "actual_sha256": digest(current),
            "selected": "original-q3" if current == base else boundary["kind"],
            "scope": boundary["scope"]}
    if current == pose_successor:
        result.update(selected="canonical-rigid-pose-comparison-v1",
                      canonical_pose_successor_sha256=POSE_SUCCESSOR_SHA256,
                      scope="Exact STRATA handoff followed only by the reviewed canonical rigid-basis comparison; raw owner pose and all Water methods remain unchanged.")
    return result


def source_proof(files: Mapping[str, bytes], *, source_root: Path, candidate_commit: str,
                 candidate_tree: str) -> dict:
    approved = review(); pins = approved["source_sha256"]
    runtime_sha = digest(files["candidate-runtime.json"])
    producers = {RUNTIME_SHA256: (PRODUCER, PRODUCER_TREE),
                 SUCCESSOR_RUNTIME_SHA256: (SUCCESSOR_PRODUCER, SUCCESSOR_PRODUCER_TREE)}
    require(runtime_sha in producers, "Candidate producer receipt changed")
    producer, producer_tree = producers[runtime_sha]
    runtime = payload(files["candidate-runtime.json"])
    require(runtime["source_commit"] == producer and runtime["source_tree"] == producer_tree and
            runtime["status"] == "PASS" and runtime["platform"] == "windows", "Wrong genuine Windows producer")
    reference_runtime = payload(files["reference-runtime/PUBPRES-RUNTIME.json"])
    reference_provenance = payload(files["reference-runtime/candidate-provenance.json"])
    for name, expected in original.MEMBERS.items():
        if name.endswith(".json"):
            require(digest(files["reference-runtime/" + name]) == expected, "Original runtime receipt changed: " + name)
    original_inputs = reference_runtime["source_inputs_sha256"]
    require(len(original_inputs) == 116 and original_inputs == reference_provenance["source_inputs"], "Original input population changed")
    require(reference_runtime["source_commit"] == strict.REFERENCE_SHA and reference_runtime["source_tree"] == strict.REFERENCE_TREE and
            reference_runtime["returncode"] == 0 and reference_runtime["timed_out"] is False and
            reference_runtime["toolchain_drift_allowed"] is False, "Original runtime build failed or changed")
    compiled = runtime["compiled_inputs_sha256"]; definition = runtime["native_definition_inputs_sha256"]
    require(len(compiled) == 299 and len(definition) == 52, "Frozen producer input population changed")
    identities = {"reference": strict.REFERENCE_SHA, "baseline": BASELINE, "candidate": candidate_commit, "producer": producer}
    source_files, identities_record = {}, {}
    app_boundary = approved["application_source_successor"]
    original_main = committed(source_root, app_boundary["base_source_commit"], (app_boundary["path"],))[app_boundary["path"]]
    app_review = None
    for label, commit in identities.items():
        tree = git(source_root, "rev-parse", commit + "^{tree}").decode().strip()
        if label == "candidate": require(tree == candidate_tree, "Qualified candidate tree mismatch")
        if label == "reference": require(tree == strict.REFERENCE_TREE, "Original tree mismatch")
        if label == "producer": require(tree == producer_tree, "Producer tree mismatch")
        paths = set(pins.get(label, {}))
        if label in ("candidate", "producer"): paths.update(compiled); paths.update(definition)
        if label == "reference": paths.update(original_inputs)
        if label in ("reference", "candidate"): paths.add(strict.FIXTURE)
        blobs = committed(source_root, commit, paths); source_files[label] = blobs
        for path, expected in pins.get(label, {}).items():
            if label == "candidate" and path == app_boundary["path"]:
                app_review = reviewed_main_successor(original_main, blobs[path])
            else:
                require(digest(blobs[path]) == expected, "Unreviewed source-byte drift: " + label + "/" + path)
        for inventory in ([compiled, definition] if label in ("candidate", "producer") else [original_inputs] if label == "reference" else []):
            for path, expected in inventory.items():
                raw = blobs[path] if label == "reference" else blobs[path].replace(b"\r\n", b"\n")
                require(digest(raw) == expected, "Compiled/source definition input differs: " + label + "/" + path)
        if label in ("reference", "candidate"):
            require(digest(blobs[strict.FIXTURE]) == strict.FIXTURE_SHA256, "Committed owner fixture changed")
        identities_record[label] = {"commit": commit, "tree": tree,
                                    "files_sha256": {path: digest(raw) for path, raw in blobs.items()}}
    producer_delta = None
    if producer == SUCCESSOR_PRODUCER:
        require(git(source_root, "rev-parse", PRODUCER + "^{tree}").decode().strip() == PRODUCER_TREE,
                "Historical producer tree changed")
        input_paths = set(compiled) | set(definition)
        predecessor = committed(source_root, PRODUCER, input_paths)
        producer_delta = {}
        for path in sorted(input_paths):
            before = predecessor[path].replace(b"\r\n", b"\n")
            after = source_files["producer"][path].replace(b"\r\n", b"\n")
            if before != after:
                producer_delta[path] = {"before": digest(before), "after": digest(after)}
        require(producer_delta == SUCCESSOR_INPUT_DELTA, "Unreviewed producer input delta")
    for path in pins["baseline"]:
        require(source_files["baseline"][path] == source_files["candidate"][path], "The mandated cumulative catalogue was changed")
    catalogues = {label: derive_catalogue(source_files[label]) for label in ("reference", "candidate")}
    old, new = catalogues["reference"], catalogues["candidate"]
    require(old["material_descriptor_count"] == 132 and new["material_descriptor_count"] == 198, "Unknown catalogue population")
    require(set(old["matrix_rows"]) == set(map(str, COMMON_LIQUIDS)) and
            set(new["matrix_rows"]) == set(map(str, (*COMMON_LIQUIDS, *ADDED_LIQUIDS))), "Unknown liquid population")
    for material in COMMON_LIQUIDS:
        key = str(material)
        require(equal(old["matrix_rows"][key], new["matrix_rows"][key]) and
                equal(old["native_rows"][key], new["native_rows"][key]), "A complete common liquid row changed")
    for material, name in ADDED_LIQUIDS.items():
        row = new["native_rows"][str(material)]
        require(row == {"default_family": 2, "name": name,
                       "status": ["CellStatus::Rejected", "CellStatus::CurrentDefault", "CellStatus::Rejected", "CellStatus::Rejected"],
                       "variant_mask": [0, 1, 0, 0]}, "Unreviewed added liquid assignment")
    pressure = "native/include/cybersand/pressure_optimization.hpp"
    require(source_files["reference"][pressure] == source_files["candidate"][pressure] and
            b"std::uint64_t head_repair_cell_budget = std::uint64_t{1} << 28U;" in source_files["reference"][pressure],
            "Historical repair budget differs")
    policy = "native/include/cybersand/liquid_solver_policy.hpp"
    require(source_files["reference"][policy] == source_files["candidate"][policy], "Policy implementation changed")
    proof = {"schema": SOURCE_SCHEMA, "review_sha256": REVIEW_SHA256, "sources": identities_record,
            "runtime_manifest_sha256": runtime_sha, "original_runtime_manifest_sha256": original.MEMBERS["PUBPRES-RUNTIME.json"],
            "compiled_input_counts": {"candidate": 299, "definition": 52, "reference": 116},
            "application_source_review": app_review,
            "catalogues": catalogues,
            "three_added_readbacks": {
                "workbench_pressure_bulk": {"value": False, "source": "alias of the existing pressure_bulk_transport=false"},
                "workbench_pressure_large_repair": {"value": True, "source": "the same original/current 1<<28 budget exceeds the new 4Mi readback threshold"},
                "workbench_pressure_voyages": {"value": False, "source": "new optional checkpoint admission is inactive; original did not contain this capability"}},
            "whole_catalogue_inherited_from_0622": True}
    if producer_delta is not None:
        proof["producer_successor_review"] = {"predecessor_commit": PRODUCER,
            "predecessor_tree": PRODUCER_TREE, "exact_input_delta": producer_delta,
            "scope": "Previously reviewed same-owner raster-corner contact qualification; no Water solver/catalogue input changed."}
    return proof


def marker(log: str, prefix: str) -> object:
    found = [line[len(prefix):] for line in log.splitlines() if line.startswith(prefix)]
    require(len(found) == 1, "Missing or duplicate terminal: " + prefix)
    # Values include trajectory arrays. Wrap once to use the strict JSON reader.
    return payload(("{\"value\":" + found[0] + "}").encode())["value"]


def assess_files(files: Mapping[str, bytes], *, source_root: Path, candidate_commit: str,
                 candidate_tree: str) -> dict:
    require(set(files) == set(REQUIRED_COMPARISON_MEMBERS + REQUIRED_STAGING_MEMBERS), "Raw evidence population changed")
    proof = source_proof(files, source_root=source_root, candidate_commit=candidate_commit, candidate_tree=candidate_tree)
    require(equal(payload(files["development-fidelity-source.json"]), proof), "Recorded source proof differs from exact Git inputs")
    approved = review(); parity = payload(files["parity.json"]); staging = payload(files["reference-staging.json"])
    keys(parity, ("schema", "pass", "fixture_sha256", "sources", "runs", "modes", "errors", "godot_file_sha256",
                  "probe_sha256", "pf_default", "sources_after", "godot_file_sha256_after", "fixture_sha256_after"), "strict parity")
    require(parity["schema"] == "cumulative-010a-water-fidelity-v1" and parity["pass"] is False and parity["errors"] == [],
            "Strict report must retain the observed catalogue/configuration FAIL without execution errors")
    expected_modes = {mode: {"equality": {"launch": False, "config": False, "trajectory": True}} for mode in ("launch", "pf-return")}
    require(equal(parity["modes"], expected_modes), "Unknown strict mismatch or trajectory failure")
    require(parity["fixture_sha256"] == parity["fixture_sha256_after"] == digest(files["original-owner-canvas.txt"]) == strict.FIXTURE_SHA256,
            "Owner fixture identity drift")
    require(parity["probe_sha256"] == PROBE_SHA256 and parity["godot_file_sha256"] == parity["godot_file_sha256_after"] == ENGINE_SHA256,
            "Probe or engine identity drift")
    keys(staging, ("schema", "pass", "original_run", "original_artifact", "original_carrier", "candidate", "original_inputs_sha256",
                   "original_lfs", "reference", "original_native_sha256", "original_archive_sha256", "original_members_sha256"), "staging")
    require(staging["schema"] == "cumulative-010a-original-water-reference-v1" and staging["pass"] is True and
            staging["original_run"] == original.RUN and staging["original_artifact"] == original.ARTIFACT and
            staging["original_carrier"] == original.CARRIER and staging["original_archive_sha256"] == original.ARCHIVE_SHA and
            staging["original_members_sha256"] == original.MEMBERS and
            staging["original_native_sha256"] == original.MEMBERS[Path(original.NATIVE).name], "Original staging custody changed")
    original.verify_metadata(payload(files["original-run.json"]), payload(files["original-artifact.json"]))
    reference_runtime = payload(files["reference-runtime/PUBPRES-RUNTIME.json"])
    require(staging["original_inputs_sha256"] == reference_runtime["source_inputs_sha256"], "Staged original source inputs changed")
    runtime = payload(files["candidate-runtime.json"])
    require(equal(staging["candidate"], {"source_commit": candidate_commit, "source_tree": candidate_tree,
                "native_sha256": runtime["native_sha256"], "cli_sha256": runtime["cli_sha256"],
                "runtime_manifest_sha256": proof["runtime_manifest_sha256"], "rapier_sha256": RAPIER_SHA256}), "Candidate source/runtime join changed")
    original_lfs = {}
    pointers = committed(source_root, strict.REFERENCE_SHA, (original.RAPIER, original.CLI))
    for path, pointer in pointers.items():
        match = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n", pointer)
        require(match is not None, "Invalid original backend source pointer")
        original_lfs[path] = {"sha256": match[1].decode(), "bytes": int(match[2])}
    require(equal(staging["original_lfs"], original_lfs), "Original licensed/backend bytes changed")
    keys(parity["sources"], ("reference", "candidate"), "source population")
    keys(parity["sources_after"], ("reference", "candidate"), "final source population")
    for lane, commit, tree, native_sha, size in (
        ("reference", strict.REFERENCE_SHA, strict.REFERENCE_TREE, original.MEMBERS[Path(original.NATIVE).name], 7020032),
        ("candidate", candidate_commit, candidate_tree, runtime["native_sha256"], runtime["native_bytes"]),
    ):
        before, after = parity["sources"][lane], parity["sources_after"][lane]
        identity_keys = ("commit", "tree", "runtime_files", "source_delta", "runtime_identity_scope", "fixture_checkout_sha256")
        keys(before, (*identity_keys, "fixture_checkout_kind"), lane + " identity")
        keys(after, identity_keys, lane + " final identity")
        require(before["commit"] == commit and before["tree"] == tree and before["source_delta"] == [], "Wrong source snapshot or source drift")
        require(before["fixture_checkout_kind"] == "exact" and before["fixture_checkout_sha256"] == strict.FIXTURE_SHA256, "Non-exact fixture checkout")
        require(before["runtime_identity_scope"] == "Files on disk; loaded-module/source coverage is a separate delivery gate.", "Runtime scope changed")
        require(equal({key: before[key] for key in identity_keys}, after), "Before/after source/runtime identity differs")
        native = before["runtime_files"]
        keys(native, ("cybersand_native.windows.x86_64.dll", "libcybersand_native.linux.x86_64.so"), "runtime file population")
        require(equal(native["cybersand_native.windows.x86_64.dll"], {"sha256": native_sha, "bytes": size, "materialized": True}), "Wrong actual Windows DLL")
        pointer_path = "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"
        pointer = committed(source_root, commit, (pointer_path,))[pointer_path]
        require(pointer.startswith(b"version https://git-lfs.github.com/spec/") and
                equal(native["libcybersand_native.linux.x86_64.so"], {"sha256": digest(pointer), "bytes": len(pointer), "materialized": False}),
                "Unmaterialized Linux pointer identity changed or was claimed loaded")
    expected_inputs = {key: parity[key] for key in ("sources", "fixture_sha256", "probe_sha256", "godot_file_sha256")}
    require(equal(payload(files["input-identities.json"]), expected_inputs), "Input receipt disagrees with strict report")
    keys(parity["runs"], LABELS, "eight original process population")
    require(equal(parity["pf_default"], parity["runs"]["candidate-pf-default"]), "Unpaired current PF control changed")
    reference_configs = {"launch": approved["observed_original_launch"], "config": approved["observed_original_config"]}
    candidate_configs = copy.deepcopy(reference_configs)
    for field in ("launch", "config"):
        require(equal(reference_configs[field]["policy"], proof["catalogues"]["reference"]["wire"]), "Original full policy differs from its source")
        candidate_configs[field]["policy"] = proof["catalogues"]["candidate"]["wire"]
        # These are three exact, source-reviewed values. No key is ignored.
        candidate_configs[field]["construction"]["workbench_pressure_bulk"] = False
        candidate_configs[field]["construction"]["workbench_pressure_large_repair"] = True
        candidate_configs[field]["construction"]["workbench_pressure_voyages"] = False
    pf_config = approved["observed_current_pf_default_config"]
    pf_policy = copy.deepcopy(proof["catalogues"]["candidate"]["policy"])
    pf_policy["assignments"][0] = [3, 3, 2]
    require(equal(decode_policy(pf_config["policy"]), pf_policy), "Current default PF policy is not the complete reviewed source policy")
    for label in LABELS:
        run = parity["runs"][label]
        require(type(run) is dict and "command" in run and type(run["command"]) is list and
                len(run["command"]) >= 4 and all(type(arg) is str for arg in run["command"]),
                "Malformed process command: " + label)
    commands = {label: parity["runs"][label]["command"] for label in LABELS}
    engine = commands["reference-import"][0]
    projects = {lane: commands[lane + "-import"][3] for lane in ("reference", "candidate")}
    require(type(engine) is str and PureWindowsPath(engine).name == "Godot_v4.7-stable_win64_console.exe" and
            PureWindowsPath(engine).is_absolute(), "Unknown engine launch path")
    require(projects["reference"] == str(PureWindowsPath(staging["reference"]) / "godot") and
            projects["candidate"] != projects["reference"] and all(PureWindowsPath(p).is_absolute() for p in projects.values()),
            "Reference and candidate launch paths are not separate authentic projects")
    process_records = []
    for label in LABELS:
        run = parity["runs"][label]; lane = label.split("-", 1)[0]
        mode = "" if label.endswith(("-import", "-original-apply")) else "pf-return" if label.endswith("-pf-return") else "pf-default" if label.endswith("-pf-default") else "launch"
        run_keys = ["label", "lane", "mode", "command", "pass", "returncode", "timed_out", "owned_process_tree", "stdout_sha256", "elapsed_seconds"]
        if mode: run_keys += ["config"] if mode == "pf-default" else ["launch", "config", "trajectory"]
        keys(run, run_keys, label)
        require(run["label"] == label and run["lane"] == lane and run["mode"] == mode and run["pass"] is True and
                type(run["returncode"]) is int and run["returncode"] == 0 and run["timed_out"] is False and
                run["owned_process_tree"] is True, "Original process did not complete naturally: " + label)
        elapsed = run["elapsed_seconds"]
        require(type(elapsed) in (int, float) and math.isfinite(elapsed) and 0 < elapsed <= 900, "Invalid process duration")
        tail = ["--editor", "--quit"] if label.endswith("-import") else ["--script", "res://tests/test_wave_fast_lip_workbench_apply.gd", "--"] if label.endswith("-original-apply") else ["--script", "res://tests/claude_fidelity_probe.gd", "--", "--workbench"]
        if lane == "candidate" and mode in ("launch", "pf-return"): tail += ["--claude-fast-lip"]
        require(equal(run["command"], [engine, "--headless", "--path", projects[lane], *tail]), "Launch ordering/arguments changed")
        require(equal(payload(files[label + "/result.json"]), run), "Original per-process receipt differs: " + label)
        raw = files[label + "/stdout.log"]; log = raw.decode("utf-8", errors="strict")
        require(digest(raw) == run["stdout_sha256"] and "ERROR:" not in log and "Parse Error:" not in log, "Actual process log failed or changed")
        if mode:
            require(equal(marker(log, "CLAUDE_FIDELITY_RESULT "), {"failures": [], "mode": mode}), "Probe terminal failed or changed")
            if mode == "pf-default":
                require(equal(run["config"], marker(log, "CLAUDE_FIDELITY_PF_DEFAULT ")) and equal(run["config"], pf_config), "Complete ordinary PF configuration changed")
            else:
                for field, prefix in (("launch", "CLAUDE_FIDELITY_LAUNCH "), ("config", "CLAUDE_FIDELITY_CANVAS_CONFIG ")):
                    expected = reference_configs[field] if lane == "reference" else candidate_configs[field]
                    decode_policy(run[field]["policy"])
                    require(equal(run[field], marker(log, prefix)) and equal(run[field], expected), "Unknown/missing/changed complete configuration: " + label + "/" + field)
                require(equal(run["trajectory"], marker(log, "CLAUDE_FIDELITY_TRAJECTORY ")) and
                        equal(run["trajectory"], approved["observed_original_trajectory"]), "Recorded original/current trajectory differs")
        elif label.endswith("-original-apply"):
            require(log.splitlines().count("WAVE_FAST_LIP: 0 failures") == 1, "Original Apply witness is incomplete")
        process_records.append({"label": label, "returncode": 0, "timed_out": False, "stdout_sha256": digest(raw)})
    return {"schema": SCHEMA, "status": "PASS", "errors": [], "candidate_commit": candidate_commit, "candidate_tree": candidate_tree,
            "reference_commit": strict.REFERENCE_SHA, "reference_tree": strict.REFERENCE_TREE,
            "producer_commit": proof["sources"]["producer"]["commit"], "producer_tree": proof["sources"]["producer"]["tree"],
            "strict_comparison_pass": False, "strict_modes": parity["modes"], "strict_errors": [],
            "owner_physical_acceptance": False, "process_count": 8, "processes": process_records,
            "source_proof_sha256": digest(files["development-fidelity-source.json"]),
            "raw_files_sha256": {name: digest(files[name]) for name in sorted(files)},
            "complete_common_liquids": list(COMMON_LIQUIDS),
            "closed_added_liquids": [{"material": i, "name": name, "family": 2, "variant": 0} for i, name in ADDED_LIQUIDS.items()],
            "three_added_readbacks": proof["three_added_readbacks"],
            "recorded_ticks": [0, 60, 120, 300], "recorded_quantity": "29325255",
            "scope": "Exact recorded original owner-canvas trajectories under both direct Fast Lip and PF-return conditions, complete reviewed configurations and source-derived cumulative catalogue. No hidden-state, PF advancement, vehicle forcing, other-map, performance or owner-acceptance claim. Original strict comparison remains FAIL."}


def validate_recorded_assessment(recorded: dict, files: Mapping[str, bytes], *, source_root: Path,
                                 candidate_commit: str, candidate_tree: str) -> dict:
    try:
        derived = assess_files(files, source_root=source_root, candidate_commit=candidate_commit, candidate_tree=candidate_tree)
    except (KeyError, TypeError, IndexError, AttributeError) as error:
        raise ValueError("Malformed raw development-fidelity evidence") from error
    require(equal(recorded, derived), "Recorded development assessment differs from independent raw/source revalidation")
    return derived


def collect_files(comparison: Path, staging: Path) -> dict[str, bytes]:
    return {**{name: (comparison / name).read_bytes() for name in REQUIRED_COMPARISON_MEMBERS},
            **{name: (staging / name).read_bytes() for name in REQUIRED_STAGING_MEMBERS}}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("candidate", type=Path); parser.add_argument("reference", type=Path)
    parser.add_argument("comparison", type=Path); parser.add_argument("staging_json", type=Path)
    parser.add_argument("output", type=Path); parser.add_argument("--runtime-manifest", type=Path, required=True)
    args = parser.parse_args()
    require(not args.output.exists(), "Retain previous assessment outputs")
    report = {"schema": SCHEMA, "status": "FAIL", "errors": [], "strict_comparison_pass": False, "owner_physical_acceptance": False}
    try:
        candidate = args.candidate.resolve(); reference = args.reference.resolve()
        commit = git(candidate, "rev-parse", "HEAD").decode().strip(); tree = git(candidate, "rev-parse", "HEAD^{tree}").decode().strip()
        require(git(reference, "rev-parse", "HEAD").decode().strip() == strict.REFERENCE_SHA, "Reference checkout is not original #922")
        target = args.comparison / "candidate-runtime.json"
        require(not target.exists(), "Retain prior runtime evidence")
        target.write_bytes(args.runtime_manifest.read_bytes())
        proof_path = args.comparison / "development-fidelity-source.json"
        require(not proof_path.exists(), "Retain prior source proof")
        inputs = {**{name: (args.comparison / name).read_bytes() for name in REQUIRED_COMPARISON_MEMBERS if name != proof_path.name},
                  **{name: (args.staging_json.parent / name).read_bytes() for name in REQUIRED_STAGING_MEMBERS}}
        proof = source_proof(inputs, source_root=candidate, candidate_commit=commit, candidate_tree=tree)
        proof_path.write_bytes(json.dumps(proof, indent=2, sort_keys=True, allow_nan=False).encode() + b"\n")
        inputs[proof_path.name] = proof_path.read_bytes()
        report = assess_files(inputs, source_root=candidate, candidate_commit=commit, candidate_tree=tree)
    except Exception as error:
        report["errors"].append(str(error))
    args.output.write_bytes(json.dumps(report, indent=2, sort_keys=True, allow_nan=False).encode() + b"\n")
    print("CUMULATIVE_DEVELOPMENT_WATER_FIDELITY " + json.dumps({key: report[key] for key in ("schema", "status", "errors", "strict_comparison_pass")}))
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
