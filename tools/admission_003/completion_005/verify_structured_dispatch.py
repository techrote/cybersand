#!/usr/bin/env python3
"""Bounded, exact-body integer dispatch candidate for Q's structured finish.

This source proof is not rendering, performance or application admission.
Only ANGLE's bounded variant receives switches. Native GL keeps Q's tokens.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import re
import subprocess

BASE = "3be9720fdae430086f5cc2b96c4241f6fa57e5d5"
BASE_TREE = "20ab9a6ac9f48d7e437bf476e2f62f9fd65105f0"
SHADER = "godot/shaders/material_palette.gdshader"
BASE_SHA = "02351ec1b2cee3f21272c74f6f1952c0152cac1141ec780a00251c7c68fceecf"
FIRST_CONDITIONS = (
    ("material_id == 68 || material_id == 69", 9, True),
    ("material_id == 73", 8, True),
    ("material_id == 1 || material_id == 31 || material_id == 28", 15, False),
)


def require(value, reason):
    if not value:
        raise ValueError(reason)


def sha(raw):
    return hashlib.sha256(raw if isinstance(raw, bytes) else raw.encode()).hexdigest()


def masked(code):
    return re.sub(r"//[^\n]*|/\*.*?\*/", lambda m: "".join("\n" if c == "\n" else " " for c in m[0]), code, flags=re.S)


def close_brace(code, start):
    require(code[start] == "{", "Block start differs")
    depth = 0
    for end in range(start, len(code)):
        depth += (code[end] == "{") - (code[end] == "}")
        if depth == 0:
            return end + 1
    raise ValueError("Unclosed block")


def selector_ids(condition):
    """Accept only finite side-effect-free integer equality/range predicates."""
    terms = condition.split(" || ")
    if all(re.fullmatch(r"material_id == \d+", term) for term in terms):
        values = [int(term.rsplit(" ", 1)[1]) for term in terms]
    else:
        match = re.fullmatch(r"material_id >= (\d+) && material_id <= (\d+)", condition)
        require(match is not None, "Selector grammar extends beyond the proved integer domain")
        lo, hi = map(int, match.groups())
        require(0 <= lo <= hi <= 255, "Finite range differs")
        values = list(range(lo, hi + 1))
    require(len(values) == len(set(values)) and all(0 <= value <= 255 for value in values), "Repeated or out-of-domain selector")
    return values


def read_chain(code, start):
    view = masked(code)
    rows = []
    while True:
        match = re.match(r"if\s*\(([^()]+)\)\s*\{", view[start:])
        require(match is not None, "Expected a direct integer chain header")
        first = start + match.end() - 1
        end = close_brace(view, first)
        condition = " ".join(match.group(1).split())
        rows.append({"header": start, "first": first, "end": end,
                     "condition": condition, "ids": selector_ids(condition)})
        following = re.match(r"\s*else\s*", view[end:])
        if following is None:
            return rows, None, end
        cursor = end + following.end()
        if view[cursor] == "{":
            final = close_brace(view, cursor)
            return rows, (cursor, final), final
        require(view[cursor:cursor + 2] == "if", "Unexpected chained else operation")
        start = cursor


def preprocess_guards(code, enabled):
    """Resolve only this transform's added blocks; existing Q directives stay."""
    pattern = re.compile(r"(?m)^#ifdef CYBER_COMPLETION005_STRUCTURED_DISPATCH\n([\s\S]*?)^#endif\n")
    def replacement(match):
        parts = re.split(r"(?m)^#else\n", match.group(1))
        require(len(parts) in (1, 2), "Unexpected candidate directive nesting")
        return parts[0] if enabled else parts[1] if len(parts) == 2 else ""
    resolved = pattern.sub(replacement, code)
    require("CYBER_COMPLETION005_STRUCTURED_DISPATCH" not in resolved, "Unresolved candidate wrapper")
    return resolved


def transform(code):
    require(sha(code) == BASE_SHA, "Exact published Q palette required")
    view = masked(code)
    function_start = code.index("vec4 apply_structured_fill(")
    body_start = view.index("{", function_start)
    body_end = close_brace(view, body_start)
    edits, proofs = [], []
    for condition, expected_count, expected_default in FIRST_CONDITIONS:
        marker = "if (" + condition + ")"
        positions = [m.start() for m in re.finditer(re.escape(marker), view[body_start:body_end])]
        require(len(positions) == 1, "Chain anchor absent or duplicated")
        start = body_start + positions[0]
        rows, default, end = read_chain(code, start)
        require(len(rows) == expected_count and (default is not None) == expected_default, "Original complete chain population differs")
        ids = [value for row in rows for value in row["ids"]]
        require(len(ids) == len(set(ids)), "Ordered predicates overlap; switch replacement refused")
        proof_rows = []
        for index, row in enumerate(rows):
            left = code.rfind("\n", 0, start) + 1 if index == 0 else rows[index - 1]["end"]
            if index == 0:
                require(not code[left:start].strip(), "First chain header must start its own line")
            original = code[left:row["first"]]
            labels = "\n".join("case " + str(value) + ":" for value in row["ids"])
            prefix = "switch (material_id) {\n" if index == 0 else "break;\n"
            replacement = ("" if index == 0 else "\n") + "#ifdef CYBER_COMPLETION005_STRUCTURED_DISPATCH\n" + prefix + labels + "\n#else\n" + original.rstrip(" \t") + "\n#endif\n"
            edits.append((left, row["first"], replacement))
            proof_rows.append({"condition": row["condition"], "case_ids": row["ids"],
                               "original_body_sha256": sha(code[row["first"]:row["end"]])})
        if default is not None:
            left, right = rows[-1]["end"], default[0]
            replacement = "\n#ifdef CYBER_COMPLETION005_STRUCTURED_DISPATCH\nbreak;\ndefault:\n#else\n" + code[left:right].rstrip(" \t") + "\n#endif\n"
            edits.append((left, right, replacement))
        edits.append((end, end, "\n#ifdef CYBER_COMPLETION005_STRUCTURED_DISPATCH\nbreak;\n}\n#endif\n"))
        proofs.append({"first_condition": condition, "branches": proof_rows,
                       "default_block_retained": default is not None,
                       "finite_case_ids": ids, "integer_complement": "same original default block" if default else "same no-op path",
                       "original_default_sha256": sha(code[default[0]:default[1]]) if default else None})
    ordered = sorted(edits)
    require(all(ordered[index][1] <= ordered[index + 1][0] for index in range(len(ordered) - 1)), "Candidate source edits overlap")
    result = code
    for first, end, replacement in reversed(ordered):
        result = result[:first] + replacement + result[end:]
    require(masked(preprocess_guards(result, False)).split() == masked(code).split(), "Original non-comment tokens changed")
    # The added symbol has exactly the same scope as the existing ANGLE guard.
    # Replace its name after independent reconstruction, leaving no extra control.
    result = result.replace("CYBER_COMPLETION005_STRUCTURED_DISPATCH", "CYBER_BOUNDED_CROSSFADE")
    return result, proofs


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[3])
    parser.add_argument("--apply", action="store_true")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    root = args.root.resolve(strict=True)
    original = subprocess.check_output(["git", "-C", str(root), "show", BASE + ":" + SHADER]).decode()
    candidate, proofs = transform(original)
    spec = importlib.util.spec_from_file_location("bucket_proof", root / "tools/admission_003/completion_004/performance/verify_bucketed_switches.py")
    original_proof = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(original_proof)
    before, after = original_proof.hashes(original), original_proof.hashes(candidate)
    if args.apply:
        (root / SHADER).write_text(candidate)
        for name in original_proof.REGISTRIES:
            raw = subprocess.check_output(["git", "-C", str(root), "show", BASE + ":" + name]).decode()
            for key in before:
                raw = raw.replace(before[key], after[key])
            (root / name).write_text(raw)
    require((root / SHADER).read_text() == candidate, "Working shader is not the proved complete candidate")
    report = {"schema": "cybersand.completion005.structured-dispatch-source.v1", "status": "PASS",
              "base_source": BASE, "base_tree": BASE_TREE, "source_hashes": after, "chains": proofs,
              "native_gl_original_noncomment_tokens": True, "original_case_float_operations": "unchanged",
              "rendering_parity": "NOT RUN", "compiler_performance": "NOT RUN", "application_admission": False}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({"status": report["status"], "hashes": after, "chains": len(proofs)}))


if __name__ == "__main__":
    main()
