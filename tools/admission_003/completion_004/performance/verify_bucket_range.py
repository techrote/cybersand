#!/usr/bin/env python3
"""Prove balanced integer wrappers around the original eight-ID case groups.

This experiment retains every original floating-point case and default byte.
Only the outer dispatch topology changes. Runtime qualification is separate.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess

import verify_bucketed_switches as original

R_SOURCE = "413b074f0af3f29bbb08e4787cfdaba2eabc9eff"
R_TREE = "ef3f85bebea620c62587783e8d8e646441df3185"
R_SHADER_SHA = "02351ec1b2cee3f21272c74f6f1952c0152cac1141ec780a00251c7c68fceecf"


def tree_text(groups, selector, left=0, right=None):
    if right is None:
        right = len(groups)
    if right - left == 1:
        return "@@LEAF_" + str(left) + "@@"
    middle = (left + right) // 2
    threshold = groups[middle][0] * 8
    return ("if (" + selector + " < " + str(threshold) + ") {\n\t"
            + tree_text(groups, selector, left, middle)
            + "\n\t} else {\n\t" + tree_text(groups, selector, middle, right)
            + "\n\t}")


def tree_leaf(groups, value, left=0, right=None):
    if right is None:
        right = len(groups)
    if right - left == 1:
        return left
    middle = (left + right) // 2
    if value < groups[middle][0] * 8:
        return tree_leaf(groups, value, left, middle)
    return tree_leaf(groups, value, middle, right)


def partition(code, selector):
    records, default = original.clauses(code)
    groups = []
    for row in records:
        buckets = {value // 8 for value in row["ids"]}
        assert len(buckets) == 1, "Shared case labels may not cross a leaf"
        bucket = buckets.pop()
        if not groups or groups[-1][0] != bucket:
            groups.append((bucket, []))
        groups[-1][1].append(row)
    assert [g[0] for g in groups] == sorted(set(g[0] for g in groups))
    wrapper = tree_text(groups, selector)
    parts = re.split(r"@@LEAF_\d+@@", wrapper)
    assert re.findall(r"@@LEAF_(\d+)@@", wrapper) == [str(i) for i in range(len(groups))]
    assert len(parts) == len(groups) + 1
    copied_default = "\n".join(line.rstrip(" \t") for line in default.splitlines()).rstrip("\n") + "\n"
    assert copied_default.split() == default.split()
    insertions = [(0, "#ifdef CYBER_BOUNDED_CROSSFADE\n\t// Balanced exact integer ranges; all original inner cases remain.\n\t" + parts[0] + "\n#endif\n\t")]
    for index, (_, rows) in enumerate(groups[1:], 1):
        text = ("#ifdef CYBER_BOUNDED_CROSSFADE\n\t// Exact " + selector + " range leaf " + str(index) + ".\n\t\t" + copied_default
                + "\t}\n\t" + parts[index] + "\n\tswitch (" + selector + ") {\n#endif\n\t\t")
        insertions.append((rows[0]["start"], text))
    insertions.append((len(code), "\n#ifdef CYBER_BOUNDED_CROSSFADE\n\t" + parts[-1]
                       + "\n\t// End balanced exact " + selector + " ranges.\n#endif"))
    insertions = [(position, re.sub(r"[ \t]+\n", "\n", text)) for position, text in insertions]
    result = code
    for position, text in reversed(insertions):
        result = result[:position] + text + result[position:]
    restored = result
    for _, text in insertions:
        assert restored.count(text) == 1
        restored = restored.replace(text, "", 1)
    assert restored == code
    old_map = {value: original.sha(row["body"].encode()) for row in records for value in row["ids"]}
    leaf_maps = [{value: original.sha(row["body"].encode()) for row in rows for value in row["ids"]}
                 for _, rows in groups]
    for value, digest in old_map.items():
        assert leaf_maps[tree_leaf(groups, value)].get(value) == digest
    boundaries = [group[0] * 8 for group in groups[1:]]
    samples = set(range(-4096, 4097)) | {-2147483648, -2147483647, 2147483646, 2147483647}
    samples.update(value + offset for value in boundaries for offset in (-1, 0, 1))
    for value in samples:
        assert old_map.get(value) == leaf_maps[tree_leaf(groups, value)].get(value)
    # Every signed integer lies in exactly one interval. If it is not an
    # original case, no inner switch can match it, so the unchanged default is
    # selected. Comparisons alone cannot overflow or divide a negative value.
    edges = [-2147483648, *boundaries, 2147483648]
    assert edges == sorted(set(edges))
    for index in range(len(groups)):
        assert tree_leaf(groups, edges[index]) == index
        assert tree_leaf(groups, edges[index + 1] - 1) == index
    return result, [text for _, text in insertions], {
        "selector": selector, "leaves": len(groups), "thresholds": boundaries,
        "signed_int32_partition": [[edges[i], edges[i + 1] - 1] for i in range(len(groups))],
        "sampled_int32_selections": len(samples), "case_body_sha256": old_map,
        "default_sha256": original.sha(default.encode()),
        "all_original_case_and_default_bytes_retained": True,
        "entire_signed_complement_selects_original_default": True,
        "new_selector_arithmetic": "none; signed less-than comparisons only",
    }


def transform(source):
    result, insertions, proofs = source, [], []
    for name, selector in reversed(original.TARGETS):
        first, last = original.body_range(result, name)
        a, b = original.largest_switch(result[first:last], selector)
        new, added, proof = partition(result[first + a:first + b], selector)
        result = result[:first + a] + new + result[first + b:]
        insertions.extend(added)
        proofs.append({"function": name, **proof})
    return result, insertions, proofs


def prove(root, apply=False):
    def git(ref, path):
        return subprocess.check_output(["git", "-C", str(root), "show", ref + ":" + path]).decode()
    p = git(original.BASE, original.SHADER)
    r = git(R_SOURCE, original.SHADER)
    assert original.sha(p.encode()) == original.BASE_SHA
    assert original.sha(r.encode()) == R_SHADER_SHA
    assert original.transform(p)[0] == r
    candidate, additions, proofs = transform(p)
    restored = candidate
    for text in additions:
        assert re.fullmatch(r"\s*#ifdef CYBER_BOUNDED_CROSSFADE\n[\s\S]*?\n#endif\s*", text)
        assert restored.count(text) == 1
        restored = restored.replace(text, "", 1)
    assert restored == p
    old_hashes, new_hashes = original.hashes(r), original.hashes(candidate)
    if apply:
        (root / original.SHADER).write_text(candidate)
    assert (root / original.SHADER).read_text() == candidate
    for path in original.REGISTRIES:
        expected = git(R_SOURCE, path)
        for key, digest in old_hashes.items():
            expected = expected.replace(digest, new_hashes[key])
        if apply:
            (root / path).write_text(expected)
        assert (root / path).read_text() == expected
    return {
        "schema": "cybersand.completion004.balanced-bucket-ranges.v1",
        "status": "PASS", "baseline_source": R_SOURCE, "baseline_tree": R_TREE,
        "literal_source": original.BASE, "literal_tree": original.BASE_TREE,
        "hashes": new_hashes, "switches": proofs,
        "whole_original_P_shader_reconstructed": True,
        "original_floating_point_bodies_and_defaults_unchanged": True,
        "native_OpenGL_preprocessor_branch_unchanged": True,
        "default_selection_history_effects_and_live_controls_unchanged": True,
        "actual_compiler_renderer_and_workload_qualification": "NOT RUN",
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[4])
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    report = prove(args.root.resolve(), args.apply)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({"status": report["status"], "hashes": report["hashes"]}))


if __name__ == "__main__":
    main()
