#!/usr/bin/env python3
"""Flatten only proven disjoint structured material guards, retaining each body.

The actual complete DXBC contains 35 nested if blocks. Three original structured
fill chains contribute 9, 8 and 15 mutually disjoint material predicates. This
specimen replaces those else-if chains with independent original if blocks.
Each default block keeps an explicit complement of its original chain, so its
shared setup and unknown/negative/future-ID behaviour remain unchanged.

This is distinct from a structured switch, range tree, helper partition, or
early-return rewrite. Existing eight-ID building/flair dispatch is untouched.
"""
from __future__ import annotations

import ast
import re

from compare_emission import tokens
from once_specimens import SHADER_SHA256, closing_brace
from specimens import INPUT_SHA256, require, sha

INT_MIN, INT_MAX = -(2**31), 2**31-1
CHAINS = ((frozenset((1, 28, 31)), 15), (frozenset((73,)), 8), (frozenset((68, 69)), 9))


class Predicate:
    """Small integer/boolean grammar; never execute source text as Python."""
    def __init__(self, values, variable):
        permitted = {variable, "(", ")", "==", "!=", "<", "<=", ">", ">=", "&&", "||", "!"}
        require(all(value in permitted or re.fullmatch(r"[0-9]+", value) for value in values),
                "Material predicate is not an integer-only selector")
        expression = " ".join({"&&": "and", "||": "or", "!": "not"}.get(value, value) for value in values)
        self.tree = ast.parse(expression.strip(), mode="eval").body
        self.variable = variable
        self.constants = set()
        allowed = (ast.BoolOp, ast.And, ast.Or, ast.UnaryOp, ast.Not,
                   ast.Compare, ast.Eq, ast.NotEq, ast.Lt, ast.LtE, ast.Gt, ast.GtE,
                   ast.Name, ast.Load, ast.Constant)
        for node in ast.walk(self.tree):
            require(isinstance(node, allowed), "Unregistered integer predicate node")
            if isinstance(node, ast.Name):
                require(node.id == variable, "Predicate reads another variable")
            if isinstance(node, ast.Constant):
                require(type(node.value) is int and INT_MIN <= node.value <= INT_MAX,
                        "Predicate constant is not a signed integer")
                self.constants.add(node.value)
            if isinstance(node, ast.Compare):
                require(len(node.ops) == 1, "Chained comparisons have a different source-language meaning")
        require(type(self.evaluate(0)) is bool, "Predicate does not produce a boolean")

    def evaluate(self, material_id):
        def visit(node):
            if isinstance(node, ast.Name):
                return material_id
            if isinstance(node, ast.Constant):
                return node.value
            if isinstance(node, ast.UnaryOp):
                return not visit(node.operand)
            if isinstance(node, ast.BoolOp):
                if isinstance(node.op, ast.And):
                    return all(visit(value) for value in node.values)
                return any(visit(value) for value in node.values)
            if isinstance(node, ast.Compare):
                values = [visit(node.left), *[visit(v) for v in node.comparators]]
                for a, op, b in zip(values, node.ops, values[1:]):
                    equal = (a == b if isinstance(op, ast.Eq) else a != b if isinstance(op, ast.NotEq)
                             else a < b if isinstance(op, ast.Lt) else a <= b if isinstance(op, ast.LtE)
                             else a > b if isinstance(op, ast.Gt) else a >= b)
                    if not equal:
                        return False
                return True
            raise ValueError("Unsupported predicate evaluation")
        return visit(self.tree)


def partition_proof(predicates):
    # Equality/ordered comparisons to constants change truth only at a constant
    # or immediately after it. These intervals exhaust every signed int32 value.
    constants = sorted({value for predicate in predicates for value in predicate.constants})
    cuts = {INT_MIN, INT_MAX+1}
    for value in constants:
        cuts.update(point for point in (value, value+1) if INT_MIN <= point <= INT_MAX+1)
    cuts = sorted(cuts)
    intervals = []
    for low, high in zip(cuts, cuts[1:]):
        selected = [index for index, predicate in enumerate(predicates) if predicate.evaluate(low)]
        require(len(selected) <= 1, "Material guards overlap: " + str((low, high-1, selected)))
        # Guard against a parser/proof implementation accidentally overlooking
        # either side of a boundary; the algebraic partition remains exhaustive.
        require(selected == [i for i, p in enumerate(predicates) if p.evaluate(high-1)],
                "Predicate truth changes within an alleged constant interval")
        intervals.append({"low": low, "high": high-1, "original_first_match": selected[0] if selected else None,
                          "independent_matches": selected, "default_runs": not selected})
    require(sum(row["high"]-row["low"]+1 for row in intervals) == 2**32,
            "Signed integer partition is incomplete")
    return {"all_signed_int32_values": 2**32, "constants": constants, "intervals": intervals,
            "disjoint": True, "default_complement_preserved": True}


class ChainParser:
    def __init__(self, text, variable):
        self.text, self.rows, self.variable = text, tokens(text), variable
        self.values = [row[1] for row in self.rows]

    def balanced(self, start, left, right):
        require(self.values[start] == left, "Expected balanced region start")
        depth = 0
        for index in range(start, len(self.values)):
            depth += (self.values[index] == left) - (self.values[index] == right)
            if depth == 0:
                return index
        raise ValueError("Truncated structured-fill region")

    def parse_if(self, start):
        require(self.values[start:start+2] == ["if", "("], "Expected original if selector")
        condition_end = self.balanced(start+1, "(", ")")
        begin = condition_end+1
        require(self.values[begin] == "{", "Selected material body must retain its scope")
        end = self.balanced(begin, "{", "}")+1
        node = {"start": start, "condition_begin": start+2, "condition_end": condition_end,
                "body_begin": begin, "body_end": end, "end": end, "else_begin": None}
        if end < len(self.values) and self.values[end] == "else":
            alternate = end+1
            if self.values[alternate] == "if":
                alternate_end = self.parse_if(alternate)["end"]
            else:
                require(self.values[alternate] == "{", "Unsupported original else statement")
                alternate_end = self.balanced(alternate, "{", "}")+1
            node.update(else_begin=alternate, else_end=alternate_end, end=alternate_end)
        return node

    def predicate(self, node):
        return Predicate(self.values[node["condition_begin"]:node["condition_end"]], self.variable)

    def chained_child(self, node):
        if node["else_begin"] is None:
            return None
        a, b = node["else_begin"], node["else_end"]
        while a < b and self.values[a] == "{" and self.balanced(a, "{", "}") == b-1:
            a, b = a+1, b-1
        if a < b and self.values[a] == "if":
            child = self.parse_if(a)
            if child["end"] == b:
                try:
                    self.predicate(child)
                except (ValueError, SyntaxError):
                    return None
                return child
        return None

    def chain(self, start):
        nodes, predicates = [], []
        node = self.parse_if(start)
        overall_end = node["end"]
        while True:
            nodes.append(node)
            predicates.append(self.predicate(node))
            child = self.chained_child(node)
            if child is None:
                return nodes, predicates, overall_end
            node = child

    def locate(self, selector_ids, expected):
        found = []
        for index, value in enumerate(self.values):
            if value != "if":
                continue
            try:
                node = self.parse_if(index)
                predicate = self.predicate(node)
                ids = frozenset(i for i in range(-1, 257) if predicate.evaluate(i))
                if ids == selector_ids:
                    nodes, predicates, end = self.chain(index)
                    if len(nodes) == expected:
                        found.append((nodes, predicates, end))
            except (ValueError, SyntaxError, IndexError):
                continue
        require(len(found) == 1, "Missing or duplicated exact structured material chain")
        return found[0]

    def raw(self, a, b):
        return self.text[self.rows[a][2]:self.rows[b-1][3]]


def function_region(text, hlsl):
    name = "f_m_apply_structured_fill_float4_int_int_int4_float4" if hlsl else "apply_structured_fill"
    match = list(re.finditer(r"\b(?:float4|vec4)\s+"+name+r"\s*\(", text))
    require(len(match) == 1, "Original structured-fill function changed")
    a = match[0].start()
    brace = text.index("{", match[0].end())
    b = closing_brace(text, brace)+1
    return a, b


def transform_text(text, hlsl):
    variable = "_m_material_id" if hlsl else "material_id"
    a, b = function_region(text, hlsl)
    original = text[a:b]
    initial = ChainParser(original, variable)
    for index, value in enumerate(initial.values):
        if value == variable:
            require(initial.values[index+1] not in {"=", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=", "++", "--"}
                    and initial.values[index-1] not in {"++", "--"}, "Material selector is mutated by original body")
    outer, _, outer_end = initial.locate(frozenset((68, 69)), 9)
    old_a = initial.rows[outer[0]["start"]][2]
    old_b = initial.rows[outer_end-1][3]
    changed, proofs = original, []
    for selector_ids, expected in CHAINS:
        parser = ChainParser(changed, variable)
        nodes, predicates, end = parser.locate(selector_ids, expected)
        proof = partition_proof(predicates)
        blocks = [parser.raw(node["start"], node["body_end"]) for node in nodes]
        conditions = [parser.raw(node["condition_begin"], node["condition_end"]) for node in nodes]
        default = ""
        tail = nodes[-1]
        if tail["else_begin"] is not None:
            default_body = parser.raw(tail["else_begin"], tail["else_end"])
            # Preserve the exact original block and its variable scopes.
            require(default_body.lstrip().startswith("{"), "Default is not a scoped original block")
            default = "\nif (!(" + " || ".join("("+condition+")" for condition in conditions) + "))\n" + default_body
        begin_char = parser.rows[nodes[0]["start"]][2]
        end_char = parser.rows[end-1][3]
        replacement = "\n".join(blocks) + default
        changed = changed[:begin_char] + replacement + changed[end_char:]
        proofs.append({"chain_root_ids": sorted(selector_ids), "branches": len(nodes),
                       "literal_guarded_blocks_sha256": [sha(block.encode()) for block in blocks],
                       "default_present": bool(default), "partition": proof})
    new_b = old_b + len(changed)-len(original)
    require(changed[:old_a] == original[:old_a] and changed[new_b:] == original[old_b:],
            "Shared geometry, burn tail or return changed outside selector chains")
    if not hlsl:
        changed = (changed[:old_a] + "#if defined(CYBER_BOUNDED_CROSSFADE)\n" + changed[old_a:new_b] +
                   "\n#else\n" + original[old_a:old_b] + "\n#endif\n" + changed[new_b:])
    result = text[:a] + changed + text[b:]
    return result, {"mechanism": "independent disjoint integer structured-material guards",
                    "chains": proofs, "shared_geometry_and_burn_tail_literal": True,
                    "all_original_guarded_arithmetic_blocks_literal": True,
                    "eight_id_building_and_flair_unchanged": True,
                    "negative_and_future_ids_in_partition": True}


def generate_hlsl(raw):
    require(sha(raw) == INPUT_SHA256, "Only exact complete Q/B emitted HLSL admitted")
    text, proof = transform_text(raw.decode("utf-8"), True)
    return text.encode("utf-8"), {"arm": "structured_guards", "engine_emitted": False,
        "application_candidate": True, "proof": proof,
        "qualification": "NOT RUN: actual compiler, emission, numerical and original application gates required"}


def generate_shader(raw):
    require(sha(raw) == SHADER_SHA256, "Only exact published B shader admitted")
    text, proof = transform_text(raw.decode("utf-8"), False)
    return text.encode("utf-8"), proof


def local_controls(raw, shader):
    hlsl, hlsl_proof = generate_hlsl(raw)
    source, source_proof = generate_shader(shader)
    refusals = []
    variable = "material_id"
    overlap = [Predicate([variable, "==", "69"], variable)] * 2
    for label, call in (("overlapping guards", lambda: partition_proof(overlap)),
                        ("float selector", lambda: Predicate([variable, "<", "1.0"], variable)),
                        ("changed baseline", lambda: generate_hlsl(raw+b"\n")),
                        ("duplicate source transform", lambda: generate_shader(source))):
        try:
            call()
        except (ValueError, SyntaxError):
            refusals.append(label)
        else:
            raise ValueError("Invalid structured guard control accepted: " + label)
    return {"status": "PASS source partition controls only", "hlsl_sha256": sha(hlsl),
            "shader_sha256": sha(source), "hlsl": hlsl_proof, "source": source_proof,
            "refusals": refusals, "rendering_parity": False, "application_admission": False}
