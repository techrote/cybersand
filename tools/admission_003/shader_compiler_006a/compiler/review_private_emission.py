#!/usr/bin/env python3
"""Inventory the exact synthetic-to-engine private-case HLSL differences.

Permitted normalization is deliberately narrow: generated local identifiers,
parentheses around identifier-only copy statements, and the observed115 private
declaration moves into an immediately following inner case block. The latter
is a real compiler-input difference, not a reason to reuse synthetic timings.
No arithmetic grouping, literal, operator, call or selector is normalized away.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re

import compare_emission as common
from actual_private_input import HLSL_SHA256

SPECIMEN_SHA256 = "b30774f53894bd935b0c5b877f6a431277475d12629d6f328087f63f1098f185"
BASELINE_SHA256 = "8dfbd46051f6765c39faf2ed7966eefb2e077f4877fd45bfdbd8d25b04a3f342"


def require(value, message):
    if not value:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def values(rows):
    return [row[1] for row in rows]


def private_mapping(left, right):
    permitted = {row[1] for row in left if row[0] == "identifier" and row[1].startswith("_c006a_")}
    mapping = {}
    for row in right:
        kind, value = row[:2]
        if kind != "identifier" or not value.startswith("_m_c006a_"):
            continue
        matches = [name for name in permitted if value.startswith("_m" + name)
                   and re.fullmatch(r"[0-9]+", value[len("_m" + name):])]
        require(len(matches) == 1, "Actual private local has an ambiguous/unregistered logical source name")
        mapping[value] = matches[0]
    require(set(mapping.values()) == permitted and len(mapping) == len(permitted),
            "Actual private identifier mapping is not complete and bijective")
    return [(row[0], mapping.get(row[1], row[1])) for row in right], mapping


def relocate_declarations(rows):
    """Reproduce only observed declaration scope changes; retain their audit."""
    rows = list(rows)
    moves = []
    index = 0
    while index + 5 < len(rows):
        v = values(rows[index:index + 6])
        if not (v[0] == "float4" and v[1].startswith("_c006a_case_colour_") and v[2] == "="
                and v[3].startswith("_c006a_case_input_") and v[4:] == [";", "{"]):
            index += 1
            continue
        require(index > 0 and rows[index - 1][1] == "{", "Private declaration is not first in its original outer case scope")
        depth, end = 1, index + 6
        while depth:
            require(end < len(rows), "Truncated original inner case scope")
            depth += (rows[end][1] == "{") - (rows[end][1] == "}")
            end += 1
        require(end < len(rows) and rows[end][1] == "}", "Original private declaration has uses after the inner case block")
        require(not any(row[1] == v[3] for row in rows[index + 6:end]),
                "Initializer input unexpectedly appears/rebinds inside its narrowed scope")
        moves.append({"local": v[1], "initializer": v[3], "token_index": index,
                      "old_scope": "outer case block", "actual_scope": "immediately nested original case block",
                      "outer_scope_has_no_statements_after_inner_block": True,
                      "initializer_input_binding_unchanged": True})
        rows[index:index + 6] = [rows[index + 5], *rows[index:index + 5]]
        index += 6
    return rows, moves


def copy_parentheses(rows, permitted):
    """Only `(identifier = identifier);` may lose its statement parentheses."""
    result, removed = [], 0
    index = 0
    while index < len(rows):
        v = values(rows[index:index + 6])
        if len(v) == 6 and v[0] == "(" and v[2] == "=" and v[4:] == [")", ";"] \
                and v[1] in permitted and v[3] in permitted:
            result.extend(rows[index + 1:index + 4])
            result.append(rows[index + 5])
            removed += 1
            index += 6
        else:
            result.append(rows[index])
            index += 1
    return result, removed


def engine_local_mapping(left, right):
    """Exact name-only normalization for the engine main function's locals."""
    a, b = common.alpha(left), common.alpha(right)
    require(len(a) == len(b), "Engine main changed token count")
    declarations = {left[i][1] for i in range(1, len(left))
                    if re.fullmatch(r"(?:float|int|uint|bool)[1-4]?(?:x[1-4])?", left[i - 1][1])
                    and left[i][0] == "identifier"}
    mapping, offsets = {}, set()
    for old, actual in zip(a, b):
        if old == actual:
            continue
        old_match, new_match = re.fullmatch(r"(_[A-Za-z_][A-Za-z0-9_]*?)([0-9]+)", old), re.fullmatch(r"(_[A-Za-z_][A-Za-z0-9_]*?)([0-9]+)", actual)
        require(old in declarations and old_match and new_match and old_match[1] == new_match[1],
                "Engine main differs beyond declared local renumbering")
        require(actual not in mapping or mapping[actual] == old, "Engine local mapping is inconsistent")
        mapping[actual] = old
        offsets.add(int(new_match[2]) - int(old_match[2]))
    require(len(mapping) == len(set(mapping.values())) and len(offsets) == 1, "Engine local suffix offsets are not bijective/consistent")
    return [(row[0], mapping.get(row[1], row[1])) for row in right], mapping, sorted(offsets)


def globals_only(text, parts):
    for part in parts.values():
        function = part["bytes"].decode()
        require(text.count(function) == 1, "Function body is not uniquely bound in complete HLSL")
        text = text.replace(function, "\n", 1)
    return values(common.tokens(text))


def review(baseline, specimen, actual):
    require(sha(baseline) == BASELINE_SHA256 and sha(specimen) == SPECIMEN_SHA256 and sha(actual) == HLSL_SHA256,
            "Exact original/synthetic/actual private inputs required")
    texts = [value.decode() for value in (baseline, specimen, actual)]
    parsed = [common.functions(text) for text in texts]
    require(set(parsed[0]) == set(parsed[1]) == set(parsed[2]), "Actual function population/signatures differ")
    require(globals_only(texts[0], parsed[0]) == globals_only(texts[1], parsed[1]) == globals_only(texts[2], parsed[2]),
            "Nonfunction engine HLSL tokens differ")
    details = []
    for name in parsed[1]:
        left, right = parsed[1][name]["tokens"], parsed[2][name]["tokens"]
        row = {"function": name, "specimen_sha256": sha(parsed[1][name]["bytes"]),
               "actual_sha256": sha(parsed[2][name]["bytes"])}
        if values(left) == values(right):
            row["difference"] = "none"
        elif common.alpha(left) == common.alpha(right):
            row["difference"] = "ordinary scoped numeric local suffixes only"
        elif name.startswith("main@"):
            right, mapping, offsets = engine_local_mapping(left, right)
            require(common.alpha(left) == common.alpha(right), "Engine main still differs after exact local mapping")
            row.update(difference="declared engine-local renumbering", actual_to_specimen_locals=mapping, suffix_offsets=offsets)
        else:
            require(name.startswith(("f_m_apply_building_finish_", "f_m_apply_material_flair_")),
                    "Unexpected changed engine-emitted function")
            right, mapping = private_mapping(left, right)
            permitted = set(mapping.values()) | {"_m_colour"}
            left, moves = relocate_declarations(left)
            left, left_copies = copy_parentheses(left, permitted)
            right, right_copies = copy_parentheses(right, permitted)
            require(common.alpha(left) == common.alpha(right), "Actual private arithmetic/control differs after explicit reviewed mappings")
            row.update(difference="private mangling, identifier-copy parentheses, and lexical declaration position",
                       actual_to_specimen_locals=mapping, lexical_declaration_moves=moves,
                       copy_statement_parentheses={"synthetic": left_copies, "actual": right_copies},
                       normalized_all_literals_operators_calls_selectors_and_grouping_equal=True)
        details.append(row)
    moves = sum(len(row.get("lexical_declaration_moves", [])) for row in details)
    require(moves == 115, "Observed private declaration scope population differs")
    return {"schema": "cybersand.006a.actual-private-emission-mapping.v1", "status": "verified explicit source differences",
            "baseline_sha256": BASELINE_SHA256, "synthetic_sha256": SPECIMEN_SHA256, "actual_sha256": HLSL_SHA256,
            "function_count": len(details), "globals_tokens_exact": True, "lexical_declaration_moves": moves,
            "functions": details, "synthetic_input_is_actual_input": False,
            "synthetic_balanced_timings_qualify_actual_input": False,
            "application_admission": False, "rendering_qualification": False,
            "conclusion": "Actual emitted private source preserves the reviewed operations under explicit mapping, but115 narrowed declaration scopes make its compiler input distinct. Measure actual bytes directly; do not transfer synthetic compile timings."}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("baseline", "specimen", "actual", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args(argv)
    require(not args.output.exists(), "Refusing to overwrite emitted-source review")
    result = review(args.baseline.read_bytes(), args.specimen.read_bytes(), args.actual.read_bytes())
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True, allow_nan=False) + "\n")
    print(json.dumps({key: result[key] for key in ("status", "function_count", "lexical_declaration_moves")}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
