#!/usr/bin/env python3
"""Exact complement of the source-proven unused-neighbour material set.

The original union guard survives FXC but adds a long per-fragment predicate.
This representation keeps that guard's identical work boundaries and replaces
only its pure boolean eligibility expression. Actual emission and sustained
rendering are required; no timing or numerical qualification is inferred.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re
import sys

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE.parent), str(HERE.parent / "parent")]
import build_bucket_specimens as common
import predicate_guards as union
from compare_emission import tokens
from structured_guards import Predicate, INT_MIN, INT_MAX

ARM = "neighbor_complement"
CANONICAL_SHA256 = "7798ed1bc97628af13cafa4484c96706d315b4a3382d9ff6b12ec915db76eaca"
OLD = """\tbool c006a_needs_neighbours = !local_finish_only && (
\t\tmaterial_id < 0 || material_id > 197 || material_id == 0
\t\t|| is_relief_solid(material_id) || is_liquid_surface(material_id)
\t\t|| uses_structured_fill(material_id) || is_water_like(material_id)
\t\t|| material_id == 2 || material_id == 4 || material_id == 6
\t\t|| material_id == 22 || material_id == 23 || material_id == 37);"""
NEW = """\tbool c006a_needs_neighbours = !local_finish_only && !(
\t\t(material_id >= 10 && material_id <= 11)
\t\t|| (material_id >= 14 && material_id <= 15)
\t\t|| (material_id >= 17 && material_id <= 19)
\t\t|| (material_id >= 25 && material_id <= 27)
\t\t|| material_id == 34
\t\t|| (material_id == 5 && structured_detail < 0.5));"""


def require(value, message):
    if not value:
        raise ValueError(message)


def source_predicate(text, name):
    matches = list(re.finditer(r"\bbool\s+" + re.escape(name) + r"\s*\(", common.masked(text)))
    require(len(matches) == 1, "Original consumer predicate missing or duplicated")
    start = text.index("{", matches[0].end())
    end = common.end_brace(text, start)
    body = text[start:end]
    if name == "uses_structured_fill":
        require("if (structured_detail < 0.5) return false;" in body,
                "Original detail gate differs")
        body = body.replace("if (structured_detail < 0.5) return false;", "")
    values = re.findall(r"\breturn\s+([^;]+);", body)
    require(len(values) == 1, "Original consumer predicate shape differs")
    expression = re.sub(r"\bid\b", "material_id", values[0])
    expression = expression.replace("LAST_MATERIAL_ID", "131")
    return expression, common.digest(text[start:end])


def prove_equivalence(original):
    """Finite comparison partition exhausts all signed IDs, both detail states."""
    names = ("is_relief_solid", "is_liquid_surface", "uses_structured_fill", "is_water_like")
    functions = {name: source_predicate(original, name) for name in names}
    original_expression = OLD.split("=", 1)[1].rsplit(";", 1)[0]
    replacement_expression = NEW.split("=", 1)[1].rsplit(";", 1)[0]
    local = "(material_id >= 132 && material_id <= 197)"
    proofs = []
    for detail_disabled in (False, True):
        expanded = original_expression.replace("local_finish_only", local)
        for name, (expression, _) in functions.items():
            value = "(0 == 1)" if name == "uses_structured_fill" and detail_disabled else "(" + expression + ")"
            expanded = expanded.replace(name + "(material_id)", value)
        candidate = replacement_expression.replace("local_finish_only", local).replace(
            "structured_detail < 0.5", "(0 == 0)" if detail_disabled else "(0 == 1)")
        predicates = [Predicate([row[1] for row in tokens(expression)], "material_id")
                      for expression in (expanded, candidate)]
        constants = sorted(set().union(*(p.constants for p in predicates)))
        cuts = sorted({INT_MIN, INT_MAX + 1, *constants, *(value + 1 for value in constants)})
        intervals = []
        for low, stop in zip(cuts, cuts[1:]):
            a, b = predicates[0].evaluate(low), predicates[1].evaluate(low)
            require(a == b and a == predicates[0].evaluate(stop - 1)
                    and b == predicates[1].evaluate(stop - 1), "Neighbour predicate changes a signed-ID interval")
            intervals.append({"low": low, "high": stop - 1, "eligible": a})
        require(sum(row["high"] - row["low"] + 1 for row in intervals) == 2**32,
                "Signed material domain partition incomplete")
        proofs.append({"structured_detail_less_than_half": detail_disabled,
                       "all_signed_int32_values": 2**32, "intervals": intervals})
    return {"source_consumer_predicate_sha256": {name: value[1] for name, value in functions.items()},
            "detail_partition": proofs,
            "float_detail_semantics": "Use the original strict detail<0.5 predicate; NaN and +Inf are false, -Inf true, and exact0.5 false.",
            "unknown_negative_and_future_ids_preserved": True,
            "floating_point_arithmetic_changed": 0}


def construct(raw):
    require(common.digest(raw.decode()) == common.SHADER_SHA256, "Exact B source required")
    original = raw.decode()
    intermediate, inherited = union.neighbour_guard(original)
    require(common.digest(intermediate) == union.PROVEN_SHADER_SHA256["neighbor_consumers"],
            "Independently reviewed original union guard differs")
    require(intermediate.count(OLD) == 1 and NEW not in intermediate, "Missing, duplicate or repeated predicate")
    changed = intermediate.replace(OLD, NEW, 1)
    require(changed.replace(NEW, OLD, 1) == intermediate, "Complete union-guard inverse failed")
    return changed.encode(), {"arm": ARM, "source_proof": prove_equivalence(original),
                              "inherited_work_boundary_proof": inherited,
                              "entire_union_guard_inverse_exact": True,
                              "unchanged_gather_and_material_expression_bytes": True,
                              "application_admission": False, "performance_credit": False}


def generate_shader(raw, arm=ARM):
    require(arm == ARM, "Registered neighbour complement arm required")
    changed, proof = construct(raw)
    for prefix in ("", "#define CYBER_FULL_HISTORY_TRANSPORT\n"):
        require(common.tokens(common.preprocess(prefix + changed.decode(), False))
                == common.tokens(common.preprocess(prefix + raw.decode(), False)),
                "Protected native source changed")
    proof["native_ordinary_and_full_history_tokens_equal_B"] = True
    return changed, proof


def generate_runtime_shader(raw, arm):
    require(arm == ARM, "Registered neighbour complement arm required")
    changed, proof = construct(raw)
    require(common.digest(changed.decode()) == CANONICAL_SHA256, "Reviewed complete shader identity differs")
    proof.update(exact_reviewed_shader_sha256=CANONICAL_SHA256, native_source_projection_recomputed_here=False)
    return changed, proof


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    shader, proof = generate_shader(args.baseline.read_bytes())
    args.output.mkdir(parents=True, exist_ok=False)
    (args.output / "neighbor-complement.gdshader").write_bytes(shader)
    (args.output / "constructor.json").write_text(json.dumps(proof, indent=2, sort_keys=True) + "\n")
    print(common.digest(shader.decode()))
