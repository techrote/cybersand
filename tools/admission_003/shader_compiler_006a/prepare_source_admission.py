#!/usr/bin/env python3
"""Prepare exact 006A source custody after a shader implementation is committed.

This tool does not select a candidate, establish rendering equivalence, change
fixtures, or grant runtime admission. It derives the five current source seals,
appends one source-specific Main registration while preserving Q and B, and
prepares one ordered shader-only transition with a source-custody audit.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess

BASE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
BASE_TREE = "907bb921f42375afae6b2b909019b5682c7a3ecc"
FROZEN = "867b31fcb3bee9a7b092e74641e30053fe1bb27a"
MISSION = "ADMISSION-003-SHADER-COMPILER-RENAISSANCE-006A"
SHADER = "godot/shaders/material_palette.gdshader"
HELPER = "godot/scripts/palette_material_domain_variant.gd"
ADMISSION = "tools/material_catalogue/botanical_optimizations.py"
MAIN = "tools/play/palette_qualification_contract.py"
REGISTRIES = {
    HELPER: ("canonical",),
    "godot/scripts/vapour_source_certificate.gd": ("canonical", "bounded", "full_history"),
    "tools/admission_003/completion_002/presentation/readback_region.py": ("canonical", "bounded"),
    "tools/admission_003/completion_002/presentation/test_readback_region.py": ("canonical", "bounded"),
    "tools/admission_003/completion_002/qualification/static_region_readback.py": ("mask7", "bounded"),
}
FAMILIES = ("apply_building_finish", "apply_exotic_material_finish",
            "apply_living_material_finish", "apply_laboratory_finish", "apply_megaflora_finish")
BODY_REPLACEMENT = "{\n\t// Complete current/previous material-domain proof excludes this call.\n\treturn colour;\n}"
BOUNDED = "#define CYBER_BOUNDED_CROSSFADE\n"
FULL = BOUNDED + "#define CYBER_FULL_HISTORY_TRANSPORT\n"
BASE_HASHES = {
    "canonical": "884200e385a08a6d89e54e55fe48f970ff5cfa7d30e3df7e317d080c77abc673",
    "bounded": "6b9ec844787f8595339ce8067f5addd9b58baaf1aa5387030e82cfae36f5dea4",
    "full_history": "a06aabf219f616083c35887e2031000a2b7993a194d5094536e7ec99f4c4a8e5",
    "mask7": "8af3f89817a58da5ba161713c7a979feb0a70fda12fcc0a67fb3f93c5e377dcf",
    "mask31": "5183825c90944969785061cf8a6e7932bf420a32d28252b6bb765ddc8951c1c3",
}


def require(value: bool, message: str) -> None:
    if not value:
        raise ValueError(message)


def sha(value: bytes | str) -> str:
    return hashlib.sha256(value.encode("utf-8") if isinstance(value, str) else value).hexdigest()


def git(root: Path, *args: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(root), *args], stderr=subprocess.PIPE)


def text(value: bytes) -> str:
    require(b"\r" not in value, "Expected exact LF bytes, not newline-normalized source")
    return value.decode("utf-8")


def once(code: str, old: str, new: str, label: str) -> str:
    require(code.count(old) == 1, "Missing or duplicate source seal: " + label)
    return code.replace(old, new, 1)


def body_range(code: str, name: str) -> tuple[int, int]:
    signature = "vec4 " + name + "("
    require(code.count(signature) == 1, "Missing or duplicate original family wrapper: " + name)
    first = code.index("{", code.index(signature))
    masked = re.sub(r"//[^\n]*|/\*.*?\*/",
                    lambda match: "".join("\n" if char == "\n" else " " for char in match[0]),
                    code, flags=re.S)
    depth = 0
    for index in range(first, len(code)):
        depth += (masked[index] == "{") - (masked[index] == "}")
        if depth == 0:
            return first, index + 1
    raise ValueError("Unclosed original family wrapper: " + name)


def variant(code: str, absent: int) -> str:
    require(absent in (7, 31), "Only the original default masks7/31 are registered here")
    ranges = [body_range(code, name) for index, name in enumerate(FAMILIES) if absent & (1 << index)]
    require(ranges == sorted(ranges), "Original family source order changed")
    result = code
    for first, last in reversed(ranges):
        result = result[:first] + BODY_REPLACEMENT + result[last:]
    return result


def source_hashes(code: str) -> dict[str, str]:
    return {"canonical": sha(code), "bounded": sha(BOUNDED + code),
            "full_history": sha(FULL + code), "mask7": sha(BOUNDED + variant(code, 7)),
            "mask31": sha(BOUNDED + variant(code, 31))}


def staged_epoch(original: str) -> str:
    """The only pre-implementation change allowed in the admission registry."""
    result = once(original,
                  'ASTRA_PALETTE_BACKEND_COMPLETION_MISSION = "ADMISSION-003-ASTRA-PRO-COMPLETION-005"\n',
                  'ASTRA_PALETTE_BACKEND_COMPLETION_MISSION = "ADMISSION-003-ASTRA-PRO-COMPLETION-005"\n'
                  'ASTRA_SHADER_COMPILER_MISSION = "' + MISSION + '"\n', "mission name")
    result = once(result, "    ASTRA_PALETTE_BACKEND_COMPLETION_MISSION: PALETTE_ADMISSION_PATHS,\n}",
                  "    ASTRA_PALETTE_BACKEND_COMPLETION_MISSION: PALETTE_ADMISSION_PATHS,\n"
                  "    # The isolated compiler successor owns only a later exact palette revision.\n"
                  "    # A committed implementation and audit are still required before admission.\n"
                  "    ASTRA_SHADER_COMPILER_MISSION: PALETTE_ADMISSION_PATHS,\n}", "mission scope")
    return once(result, "                 ASTRA_PALETTE_BACKEND_COMPLETION_MISSION: 12}",
                "                 ASTRA_PALETTE_BACKEND_COMPLETION_MISSION: 12,\n"
                "                 ASTRA_SHADER_COMPILER_MISSION: 13}", "mission order")


def prepare(root: Path, implementation: str, expected_sha256: str, record: str) -> tuple[dict[str, bytes], dict]:
    """Return a complete reviewable write plan; no files are changed here."""
    require(re.fullmatch(r"[0-9a-f]{40}", implementation) is not None, "Actual full implementation commit required")
    require(re.fullmatch(r"[0-9a-f]{64}", expected_sha256) is not None, "Exact candidate SHA256 required")
    require(re.fullmatch(r"docs/audits/[A-Za-z0-9._/-]+\.md", record) is not None
            and ".." not in record.split("/"), "Safe committed audit path required")
    require(git(root, "rev-parse", BASE + "^{tree}").decode().strip() == BASE_TREE, "B tree mismatch")
    for ancestor, descendant, label in ((BASE, implementation, "implementation does not descend from B"),
                                         (implementation, "HEAD", "implementation is not in retained ancestry")):
        result = subprocess.run(["git", "-C", str(root), "merge-base", "--is-ancestor", ancestor, descendant],
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        require(result.returncode == 0, label)
    changed = git(root, "diff-tree", "--no-commit-id", "--name-only", "-r", implementation).decode().splitlines()
    require(changed == [SHADER], "Implementation commit must contain only the selected shader")
    baseline = text(git(root, "show", BASE + ":" + SHADER))
    require(source_hashes(baseline) == BASE_HASHES, "B canonical/default-program identities differ")
    before = text(git(root, "show", implementation + "^:" + SHADER))
    require(before == baseline, "Selected implementation must transition directly from B shader bytes")
    candidate = text(git(root, "show", implementation + ":" + SHADER))
    require(candidate != baseline and sha(candidate) == expected_sha256, "No-op or wrong selected implementation")
    require((root / SHADER).read_bytes() == candidate.encode(), "Working shader differs from committed implementation")
    new_hashes = source_hashes(candidate)
    writes: dict[str, bytes] = {}
    before_hashes: dict[str, str | None] = {}
    for path, keys in REGISTRIES.items():
        original = text(git(root, "show", BASE + ":" + path))
        require((root / path).read_bytes() == original.encode(), "Unreviewed current registry drift: " + path)
        updated = original
        for key in keys:
            updated = once(updated, BASE_HASHES[key], new_hashes[key], path + ":" + key)
        writes[path] = updated.encode()
        before_hashes[path] = sha(original)
    helper_sha256 = sha(writes[HELPER])
    original_main = text(git(root, "show", BASE + ":" + MAIN))
    require((root / MAIN).read_bytes() == original_main.encode(), "Unreviewed Main registration drift")
    require(new_hashes["canonical"] not in original_main, "Selected Main registration already exists")
    main_entry = ("    '" + new_hashes["canonical"] + "': {\n"
                  "        'variant_sha256': '" + new_hashes["mask31"] + "',\n"
                  "        'helper_sha256': '" + helper_sha256 + "',\n    },\n")
    writes[MAIN] = once(original_main, "}\n# Runtime preparation is separate", main_entry + "}\n# Runtime preparation is separate", "Main insertion boundary").encode()
    before_hashes[MAIN] = sha(original_main)
    original_admission = text(git(root, "show", BASE + ":" + ADMISSION))
    staged = staged_epoch(original_admission)
    current_admission = (root / ADMISSION).read_bytes()
    require(current_admission in (original_admission.encode(), staged.encode()), "Unreviewed admission registry drift")
    transition = {"path": SHADER, "source_commit": implementation,
                  "from_lf_sha256": BASE_HASHES["canonical"], "to_lf_sha256": new_hashes["canonical"],
                  "record": record, "mission": MISSION}
    addition = ("\n# Exact 006A implementation ancestry; independent runtime gates remain separate.\n"
                "TRANSITIONS += (\n    " + repr(transition) + ",\n)\n")
    writes[ADMISSION] = once(staged, "\ndef admitted(", addition + "\ndef admitted(", "transition insertion boundary").encode()
    before_hashes[ADMISSION] = sha(current_admission)
    require(not (root / record).exists(), "Audit already exists; do not overwrite reviewed evidence")
    audit = ("# 006A exact shader source admission\n\n"
             "Mission: `" + MISSION + "`. Disposition: **Draft/HOLD**.\n\n"
             "This source-custody record authenticates the selected committed bytes only. "
             "Compiler performance, original Main60/cold90, rendering and numerical qualification "
             "remain independently required; this generated record grants no runtime credit.\n\n"
             "- Frozen source inventory: `" + FROZEN + "`.\n"
             "- Published B: `" + BASE + "`, tree `" + BASE_TREE + "`.\n"
             "- Only admitted path: `" + SHADER + "`.\n"
             "- Actual shader-only implementation commit: `" + implementation + "`.\n"
             "- Previous LF SHA256: `" + BASE_HASHES["canonical"] + "`.\n"
             "- Selected LF SHA256: `" + new_hashes["canonical"] + "`.\n\n"
             "The preceding epochs, native inputs, historical source records, original test "
             "predicates, tolerances, fixture parameters, deadlines and producer seals are preserved. "
             "The five current source registries change only their exact source identity literals. "
             "The Main domain registration appends this candidate and retains Q and B.\n\n"
             "## Derived program identities\n\n```json\n" + json.dumps(new_hashes, indent=2) + "\n```\n\n"
             "Original default masks remain 31 and 7. Full complete-domain OFF, explicit ON, "
             "both histories and the separate full-history source remain registered.\n")
    writes[record] = audit.encode()
    before_hashes[record] = None
    report = {"schema": "cybersand.shader-compiler-006a.source-admission-plan.v1", "status": "PREPARED",
              "disposition": "Draft/HOLD", "baseline": BASE, "baseline_tree": BASE_TREE,
              "implementation": implementation, "implementation_tree": git(root, "rev-parse", implementation + "^{tree}").decode().strip(),
              "transition": transition, "hashes": new_hashes, "domain_helper_sha256": helper_sha256,
              "files": [{"path": path, "before_sha256": before_hashes[path], "after_sha256": sha(data)}
                        for path, data in writes.items()],
              "compiler_rendering_numerical_and_application_qualification": "NOT_ESTABLISHED_BY_SOURCE_ADMISSION"}
    return writes, report


def apply(root: Path, writes: dict[str, bytes], report: dict) -> None:
    # All paths are preflighted before the first mutation; stale plans fail closed.
    for item in report["files"]:
        path = root / item["path"]
        actual = sha(path.read_bytes()) if path.exists() else None
        require(actual == item["before_sha256"], "Prepared source changed: " + item["path"])
    for name, data in writes.items():
        path = root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[3])
    parser.add_argument("--implementation", required=True)
    parser.add_argument("--candidate-sha256", required=True)
    parser.add_argument("--record", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    root = args.root.resolve()
    writes, report = prepare(root, args.implementation, args.candidate_sha256, args.record)
    if args.apply:
        apply(root, writes, report)
        report["status"] = "APPLIED_UNCOMMITTED"
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(json.dumps({"status": report["status"], "implementation": args.implementation, "hashes": report["hashes"]}))


if __name__ == "__main__":
    main()
