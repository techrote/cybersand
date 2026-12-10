#!/usr/bin/env python3
"""Separate each disjoint structured branch's colour input and output.

This parent investigation builds on the independently proved integer partition.
Every original branch receives the immutable colour at entry to its own chain.
Only the selected branch publishes its private result; all other branches are
skipped. Thus independent guards cannot introduce an inter-branch colour
dependency in the source. Original arithmetic tokens change only by a bijective
rename of the colour identifier. Native GL retains the literal original region.

This is a compiler hypothesis. Neither source algebra nor fewer control-flow
levels establishes byte-exact GPU results or application startup performance.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from compare_emission import tokens
from once_specimens import SHADER_SHA256
from specimens import INPUT_SHA256, require, sha
from structured_guards import CHAINS, ChainParser, function_region, partition_proof


def rename_colour(body, original, private):
    rows = tokens(body)
    require(private not in [row[1] for row in rows], "Private identifier already exists")
    result = body
    count = 0
    for kind, value, start, end in reversed(rows):
        if kind == "identifier" and value == original:
            result = result[:start] + private + result[end:]
            count += 1
    before = [(kind, value) for kind, value, *_ in rows]
    after = [(kind, original if value == private else value) for kind, value, *_ in tokens(result)]
    require(before == after, "A branch changed beyond its private colour identifier")
    return result, count


def transform_text(text, hlsl):
    variable, colour, vector = ("_m_material_id", "_m_colour", "float4") if hlsl else ("material_id", "colour", "vec4")
    first, last = function_region(text, hlsl)
    original = text[first:last]
    require("c006a_result_" not in original and "c006a_input_" not in original,
            "Private result transformation already present")
    initial = ChainParser(original, variable)
    outer, _, outer_end = initial.locate(frozenset((68, 69)), 9)
    old_a, old_b = initial.rows[outer[0]["start"]][2], initial.rows[outer_end-1][3]
    changed, proofs = original, []
    for selector_ids, expected in CHAINS:
        parser = ChainParser(changed, variable)
        nodes, predicates, end = parser.locate(selector_ids, expected)
        proof = partition_proof(predicates)
        prefix = "_c006a_" if hlsl else "c006a_"
        incoming, output = prefix + "input_" + str(expected), prefix + "result_" + str(expected)
        branches, evidence = [], []
        conditions = [parser.raw(node["condition_begin"], node["condition_end"]) for node in nodes]

        def branch(condition, body, index, default=False):
            private = prefix + "colour_" + str(expected) + "_" + str(index)
            renamed, count = rename_colour(body, colour, private)
            evidence.append({"index": index, "default": default, "body_sha256": sha(body.encode()),
                             "renamed_body_sha256": sha(renamed.encode()), "identifier_replacements": count,
                             "arithmetic_tokens_equal_after_inverse_rename": True})
            return ("if (" + condition + ")\n{\n" + vector + " " + private + " = " + incoming + ";\n"
                    + renamed + "\n" + output + " = " + private + ";\n}\n")

        for index, node in enumerate(nodes):
            body = parser.raw(node["body_begin"], node["body_end"])
            branches.append(branch(conditions[index], body, index))
        tail = nodes[-1]
        if tail["else_begin"] is not None:
            body = parser.raw(tail["else_begin"], tail["else_end"])
            require(body.lstrip().startswith("{"), "Original default must keep its variable scope")
            complement = "!(" + " || ".join("("+condition+")" for condition in conditions) + ")"
            branches.append(branch(complement, body, len(nodes), True))
        replacement = ("{\n" + vector + " " + incoming + " = " + colour + ";\n"
                       + vector + " " + output + " = " + incoming + ";\n" + "".join(branches)
                       + colour + " = " + output + ";\n}\n")
        begin_char, end_char = parser.rows[nodes[0]["start"]][2], parser.rows[end-1][3]
        changed = changed[:begin_char] + replacement + changed[end_char:]
        proofs.append({"root_ids": sorted(selector_ids), "branches": len(nodes),
                       "partition": proof, "private_results": evidence,
                       "input_colour_immutable_within_chain": True})
    new_b = old_b + len(changed)-len(original)
    require(changed[:old_a] == original[:old_a] and changed[new_b:] == original[old_b:],
            "Original shared geometry, burn tail or return changed")
    if not hlsl:
        changed = (changed[:old_a] + "#if defined(CYBER_BOUNDED_CROSSFADE)\n"
                   + changed[old_a:new_b] + "\n#else\n" + original[old_a:old_b]
                   + "\n#endif\n" + changed[new_b:])
    result = text[:first] + changed + text[last:]
    return result, {"mechanism": "disjoint branches with independent colour inputs and joined private results",
                    "chains": proofs, "original_arithmetic_preserved_by_identifier_bijection": True,
                    "shared_geometry_burn_tail_and_return_literal": True,
                    "eight_id_building_and_flair_unchanged": True,
                    "new_float_operations": "value copies only; no arithmetic or texture operations added"}


def generate_hlsl(raw):
    require(sha(raw) == INPUT_SHA256, "Requires exact authentic complete Q/B HLSL")
    text, proof = transform_text(raw.decode(), True)
    return text.encode(), {"arm": "structured_results", "engine_emitted": False,
                          "application_candidate": True, "proof": proof,
                          "qualification": "NOT RUN: actual emission and original numerical/application gates required"}


def generate_shader(raw):
    require(sha(raw) == SHADER_SHA256, "Requires exact published B shader")
    text, proof = transform_text(raw.decode(), False)
    return text.encode(), proof


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--shader", required=True, type=Path)
    parser.add_argument("--hlsl", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    shader, source_proof = generate_shader(args.shader.read_bytes())
    hlsl, compiler_proof = generate_hlsl(args.hlsl.read_bytes())
    refusals = []
    for label, call in (("duplicate transform", lambda: generate_shader(shader)),
                        ("changed compiler baseline", lambda: generate_hlsl(args.hlsl.read_bytes()+b"\n"))):
        try:
            call()
        except ValueError:
            refusals.append(label)
        else:
            raise ValueError("Invalid input accepted: " + label)
    args.output.mkdir(parents=True, exist_ok=False)
    (args.output / "structured-results.gdshader").write_bytes(shader)
    (args.output / "structured-results.hlsl").write_bytes(hlsl)
    report = {"schema": "cybersand.006a.structured-independent-results.v1", "source": source_proof,
              "compiler_specimen": compiler_proof, "shader_sha256": sha(shader), "hlsl_sha256": sha(hlsl),
              "refusals": refusals, "rendering_parity": False, "application_admission": False}
    (args.output / "source-controls.json").write_text(json.dumps(report, indent=2)+"\n")
    print(json.dumps({"shader_sha256": sha(shader), "hlsl_sha256": sha(hlsl), "refusals": refusals}))


if __name__ == "__main__":
    main()
