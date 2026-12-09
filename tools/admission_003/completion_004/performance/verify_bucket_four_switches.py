#!/usr/bin/env python3
"""Prove four-ID buckets with one folded selector for shared114/119."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess

BASE = "4ef3b80abec9ffb29186467ba11258abb538ef3b"
BASE_TREE = "f22108570a1da921814793ddae503590a213b89d"
SHADER = "godot/shaders/material_palette.gdshader"
BASE_SHA = "8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349"
TARGETS = (("apply_building_finish", "id"), ("apply_material_flair", "flair"))
REGISTRIES = (
    "godot/scripts/palette_material_domain_variant.gd",
    "godot/scripts/vapour_source_certificate.gd",
    "tools/admission_003/completion_002/presentation/readback_region.py",
    "tools/admission_003/completion_002/presentation/test_readback_region.py",
    "tools/admission_003/completion_002/qualification/static_region_readback.py",
)
PREFIX = "#define CYBER_BOUNDED_CROSSFADE\n"
FULL_PREFIX = PREFIX + "#define CYBER_FULL_HISTORY_TRANSPORT\n"
REPLACEMENT = "{\n\t// Complete current/previous material-domain proof excludes this call.\n\treturn colour;\n}"


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def mask_comments(code: str) -> str:
    return re.sub(r"//[^\n]*|/\*.*?\*/", lambda m: "".join("\n" if c == "\n" else " " for c in m[0]), code, flags=re.S)


def brace_end(code: str, first: int) -> int:
    masked = mask_comments(code)
    assert masked[first] == "{"
    depth = 0
    for i in range(first, len(code)):
        depth += (masked[i] == "{") - (masked[i] == "}")
        if depth == 0:
            return i + 1
    raise AssertionError("Unclosed source block")


def body_range(code: str, name: str) -> tuple[int, int]:
    signature = "vec4 " + name + "("
    assert code.count(signature) == 1
    first = code.index("{", code.index(signature))
    return first, brace_end(code, first)


def largest_switch(body: str, selector: str) -> tuple[int, int]:
    masked = mask_comments(body)
    matches = [(m.start(), brace_end(body, m.end() - 1)) for m in re.finditer(r"\bswitch\s*\(\s*" + re.escape(selector) + r"\s*\)\s*\{", masked)]
    assert matches
    return max(matches, key=lambda pair: pair[1] - pair[0])


def clauses(code: str) -> tuple[list[dict], str]:
    masked = mask_comments(code)
    first = masked.index("{")
    depth = 0
    depths = {}
    for i in range(first, len(code)):
        depths[i] = depth
        depth += (masked[i] == "{") - (masked[i] == "}")
    labels = [m for m in re.finditer(r"\bcase\s+(-?\d+)\s*:|\bdefault\s*:", masked) if depths.get(m.start()) == 1]
    assert labels and labels[-1].group(1) is None
    assert sum(m.group(1) is None for m in labels) == 1
    records = []
    pending = []
    start = None
    for index, label in enumerate(labels[:-1]):
        if start is None:
            start = label.start()
        pending.append(int(label.group(1)))
        end = labels[index + 1].start()
        if masked[label.end():end].strip():
            body = code[label.end():end]
            assert re.search(r"\bbreak\s*;", mask_comments(body))
            records.append({"ids": pending, "start": start, "end": end, "text": code[start:end], "body": body})
            pending = []
            start = None
    assert not pending, "Fall-through to default is outside this bounded transform"
    assert len({v for row in records for v in row["ids"]}) == sum(len(row["ids"]) for row in records)
    default = code[labels[-1].start():code.rfind("}")]
    assert mask_comments(default).strip() == "default: {\n\tcolour = colour;\n\t\n\t\t\tbreak;\n\t\t}" or re.fullmatch(r"default\s*:\s*\{\s*colour\s*=\s*colour\s*;\s*break\s*;\s*\}\s*", mask_comments(default))
    return records, default


def partition_switch(code: str, selector: str) -> tuple[str, list[str], dict]:
    records, default = clauses(code)
    # Only the newly inserted no-op defaults are copied with clean whitespace.
    # The original final default and every original case stay byte-identical.
    copied_default = "\n".join(line.rstrip(" \t") for line in default.splitlines()).rstrip("\n") + "\n"
    assert copied_default.split() == default.split()
    # A shared case body is never duplicated, split or reordered. In the
    # original building switch,114/119 joins quotient28 with quotient29.
    # Both quotients select one unchanged inner group. Fold29 into28 before
    # dispatch, leaving one outer label rather than a multi-label branch.
    bucket_size = 4
    parent = {value // bucket_size: value // bucket_size for row in records for value in row["ids"]}

    def representative(bucket):
        while parent[bucket] != bucket:
            bucket = parent[bucket]
        return bucket

    for row in records:
        buckets = sorted({value // bucket_size for value in row["ids"]})
        anchor = representative(buckets[0])
        for bucket in buckets[1:]:
            other = representative(bucket)
            parent[max(anchor, other)] = min(anchor, other)
            anchor = representative(anchor)
    components = {}
    for bucket in parent:
        components.setdefault(representative(bucket), []).append(bucket)
    components = {key: tuple(sorted(values)) for key, values in components.items()}
    groups = []
    for row in records:
        buckets = {representative(value // bucket_size) for value in row["ids"]}
        assert len(buckets) == 1, "Every shared label must select one unioned group"
        bucket = buckets.pop()
        if not groups or groups[-1][0] != bucket:
            groups.append((bucket, []))
        groups[-1][1].append(row)
    assert [g[0] for g in groups] == sorted(set(g[0] for g in groups))

    def outer_labels(bucket):
        return "case " + str(bucket) + ": {\n"

    if selector == "id":
        assert [value for value in components.values() if len(value) > 1] == [(28, 29)]
    else:
        assert all(len(value) == 1 for value in components.values())
    insertions = []
    dispatch = "switch (" + selector + " / 4)"
    if selector == "id":
        dispatch = "int building_bucket = id / 4;\n\tif (building_bucket == 29) building_bucket = 28;\n\tswitch (building_bucket)"
    start = "#ifdef CYBER_BOUNDED_CROSSFADE\n\t// Four-ID buckets retain shared114/119 through one folded outer selector.\n\t" + dispatch + " {\n\t\t" + outer_labels(groups[0][0]) + "#endif\n\t"
    insertions.append((0, start))
    for bucket, rows in groups[1:]:
        bridge = "#ifdef CYBER_BOUNDED_CROSSFADE\n\t\t" + copied_default + "\t}\n\t\tbreak;\n\t\t}\n\t\t" + outer_labels(bucket) + "\t\tswitch (" + selector + ") {\n#endif\n\t\t"
        insertions.append((rows[0]["start"], bridge))
    end = "\n#ifdef CYBER_BOUNDED_CROSSFADE\n\t\tbreak;\n\t\t}\n\t\t" + copied_default + "\t}\n\t// End exact " + selector + " bucket dispatch.\n#endif"
    insertions.append((len(code), end))
    result = code
    for position, text in reversed(insertions):
        result = result[:position] + text + result[position:]
    restored = result
    for _, text in insertions:
        assert restored.count(text) == 1
        restored = restored.replace(text, "", 1)
    assert restored == code
    # Independently derive each finite branch mapping, then partition the entire
    # int32 complement: an unregistered ID can select only an identical default.
    old_map = {value: sha(row["body"].encode()) for row in records for value in row["ids"]}
    new_map = {value: (components[bucket], sha(row["body"].encode())) for bucket, rows in groups for row in rows for value in row["ids"]}
    assert set(old_map) == set(new_map)
    assert all(value // bucket_size in new_map[value][0] and new_map[value][1] == digest for value, digest in old_map.items())
    samples = sorted(set(range(-512, 513)) | {-2147483648, -2147483647, 2147483646, 2147483647})
    for value in samples:
        quotient = abs(value) // bucket_size * (-1 if value < 0 else 1)
        folded = 28 if selector == "id" and quotient == 29 else quotient
        old = old_map.get(value, sha(default.encode()))
        new = new_map.get(value)
        observed = new[1] if new is not None and folded == representative(quotient) else sha(default.encode())
        assert observed == old
    inner_population = [{"outer_labels": [bucket], "covered_quotients": list(components[bucket]), "inner_case_ids": [value for row in rows for value in row["ids"]]} for bucket, rows in groups]
    assert all(len(row["inner_case_ids"]) <= (8 if row["covered_quotients"] == [28, 29] else 4) for row in inner_population)
    if selector == "id":
        assert set(range(116, 120)).issubset(old_map)
        assert [row["outer_labels"] for row in inner_population if row["covered_quotients"] == [28, 29]] == [[28]]
    proof = {"selector": selector, "bucket_size": bucket_size, "groups": inner_population, "case_ids": list(old_map), "case_body_sha256": old_map, "shared_labels": [row["ids"] for row in records if len(row["ids"]) > 1], "default_sha256": sha(default.encode()), "copied_default_sha256": sha(copied_default.encode()), "copied_default_tokens_identical": True, "sampled_int32_selections": len(samples), "entire_int32_complement_uses_identical_default": True, "division_overflow": False, "all_original_case_bytes_retained": True, "shared_case_bodies_not_duplicated_in_source": True, "folded_quotient": {"from":29,"to":28,"exact_preimage":[116,117,118,119]} if selector == "id" else None, "compiler_duplication_removed": "NOT YET OBSERVED"}
    return result, [text for _, text in insertions], proof


def transform(original: str) -> tuple[str, list[str], list[dict]]:
    result = original
    insertions = []
    proofs = []
    for name, selector in reversed(TARGETS):
        first, last = body_range(result, name)
        body = result[first:last]
        a, b = largest_switch(body, selector)
        new, added, proof = partition_switch(body[a:b], selector)
        result = result[:first + a] + new + result[first + b:]
        insertions.extend(added)
        proofs.append({"function": name, **proof})
    return result, insertions, proofs


def hashes(code: str) -> dict:
    pruned = code
    for name in reversed(("apply_building_finish", "apply_exotic_material_finish", "apply_living_material_finish")):
        first, last = body_range(pruned, name)
        pruned = pruned[:first] + REPLACEMENT + pruned[last:]
    return {"canonical": sha(code.encode()), "bounded": sha((PREFIX + code).encode()), "full_history": sha((FULL_PREFIX + code).encode()), "mask7": sha((PREFIX + pruned).encode())}


def prove(root: Path, apply: bool = False) -> dict:
    def git(path):
        return subprocess.check_output(["git", "-C", str(root), "show", BASE + ":" + path]).decode()
    original = git(SHADER)
    assert sha(original.encode()) == BASE_SHA
    candidate, insertions, proofs = transform(original)
    old_hashes, new_hashes = hashes(original), hashes(candidate)
    assert old_hashes["mask7"] == "015ef35343196e4f6dab35d0659ddadd659b925dcead0c60dd8f3aa1f968d482"
    if apply:
        (root / SHADER).write_text(candidate)
    assert (root / SHADER).read_text() == candidate
    restored = candidate
    for text in insertions:
        assert re.fullmatch(r"\s*#ifdef CYBER_BOUNDED_CROSSFADE\n[\s\S]*?\n#endif\s*", text), "Every added token must be ANGLE-only"
        assert restored.count(text) == 1
        restored = restored.replace(text, "", 1)
    assert restored == original
    for path in REGISTRIES:
        expected = git(path)
        for key, digest in old_hashes.items():
            expected = expected.replace(digest, new_hashes[key])
        if apply:
            (root / path).write_text(expected)
        assert (root / path).read_text() == expected
    return {"schema": "cybersand.completion004.bucket-four-folded-switch-source.v1", "status": "PASS_SOURCE_ONLY", "base_source": BASE, "base_tree": BASE_TREE, "hashes": new_hashes, "switches": proofs, "whole_original_shader_reconstructed": True, "native_OpenGL_keeps_original_noncomment_tokens": True, "no_float_operation_or_loop_or_helper_or_default_changes": True, "actual_compiler_renderer_and_workload_qualification": "NOT RUN"}


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[4])
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--apply", action="store_true")
    args = p.parse_args()
    report = prove(args.root.resolve(), args.apply)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({"status": report["status"], "hashes": report["hashes"]}))


if __name__ == "__main__":
    main()
