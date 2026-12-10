#!/usr/bin/env python3
"""Give each original eight-ID switch case an immutable input/private result.

Both existing switch levels, labels, scopes, original default paths and all
arithmetic stay in place. Each inner case copies the chain's original incoming
colour, executes its unchanged body under a bijective private-colour rename,
and joins its result immediately before its original break. This tests a colour
dataflow representation independently of the rejected helper partition and
inout return-carrier approaches; it adds no function, uniform, or float math.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re

import build_bucket_specimens as common

SHARED_LABELS = {"building": ((84, 85), (114, 119)), "flair": ((14, 15),)}


def rename_colour(code: str, old: str, new: str) -> str:
    if re.search(r"\b" + re.escape(new) + r"\b", common.masked(code)):
        raise ValueError("Private case identifier already exists")
    matches = list(re.finditer(r"\b" + re.escape(old) + r"\b", common.masked(code)))
    result = code
    for match in reversed(matches):
        result = result[:match.start()] + new + result[match.end():]
    if result.replace(new, old) != code:
        raise ValueError("Colour inverse rename did not reconstruct the original body")
    return result


def case_blocks(code: str) -> list[dict]:
    clean = common.masked(code)
    first = clean.index("{")
    depth, levels = 0, {}
    for position in range(first, len(clean)):
        levels[position] = depth
        depth += (clean[position] == "{") - (clean[position] == "}")
    labels = [m for m in re.finditer(r"\bcase\s*\(?\s*(-?\d+)\s*\)?\s*:|\bdefault\s*:", clean)
              if levels.get(m.start()) == 1]
    if not labels or labels[-1].group(1) is not None:
        raise ValueError("Original final default label missing")
    pending, result = [], []
    for index, label in enumerate(labels):
        pending.append(int(label.group(1)) if label.group(1) is not None else None)
        limit = labels[index + 1].start() if index + 1 < len(labels) else len(code) - 1
        position = label.end()
        while position < limit and clean[position].isspace():
            position += 1
        if position == limit:
            continue
        if clean[position] != "{":
            raise ValueError("Original switch case does not retain an explicit scope")
        end = common.end_brace(code, position)
        # ANGLE duplicates shared-label bodies and can retain an empty scope
        # before the duplicated nonempty body (original flair14/15). Preserve
        # that empty prefix literally, changing only the actual scoped body.
        while not clean[position + 1:end - 1].strip() and clean[end:limit].strip():
            position = end
            while position < limit and clean[position].isspace():
                position += 1
            if clean[position] != "{":
                raise ValueError("Unsupported statement after original empty case scope")
            end = common.end_brace(code, position)
        if clean[end:limit].strip():
            raise ValueError("Unsupported statements between original case scopes")
        block = code[position:end]
        masked = common.masked(block)
        matches = list(re.finditer(r"\bbreak\s*;(?=\s*\}(?:\s*\})*\s*$)", masked))
        if len(matches) != 1 or re.search(r"\breturn\b", masked):
            raise ValueError("Original case must finish with one unconditional switch break")
        terminator = matches[0].start()
        leading = re.match(r"(?:\s*\{\s*)+", masked)
        wrapper_depth = leading[0].count("{")
        break_depth = masked[:terminator].count("{") - masked[:terminator].count("}")
        if wrapper_depth != break_depth:
            raise ValueError("Final break belongs to an inner conditional/loop")
        result.append({"ids": pending, "start": position, "end": end, "body": block, "break": terminator})
        pending = []
    if pending or sum(None in row["ids"] for row in result) != 1:
        raise ValueError("Original case/default grouping changed")
    return result


def transform(text: str, family: str, hlsl: bool) -> tuple[str, dict]:
    if family not in ("building", "flair"):
        raise ValueError("Unknown original eight-ID family")
    name = (("f_m_apply_building_finish_float4_int__m_BuildGeometry" if family == "building" else "f_m_apply_material_flair_float4_int_int")
            if hlsl else "apply_" + ("building_finish" if family == "building" else "material_flair"))
    selector = ("_m_" if hlsl else "") + ("id" if family == "building" else "flair")
    colour, vector = ("_m_colour", "float4") if hlsl else ("colour", "vec4")
    prefix = "_c006a_" if hlsl else "c006a_"
    incoming, output = prefix + "case_input_" + family, prefix + "case_result_" + family
    if incoming in text or output in text:
        raise ValueError("Repeated private case-result transform")
    _, brace, stop = common.function(text, name)
    body = text[brace:stop]
    buckets = common.split_buckets(body, selector)
    edits, evidence = [], []
    for bucket in buckets:
        rows = case_blocks(bucket["text"])
        for index, row in enumerate(rows):
            representative = row["ids"][0]
            for shared in SHARED_LABELS[family]:
                if representative in shared:
                    representative = shared[0]
            # ANGLE duplicates a shared-label body. Retain one logical local
            # name for those copied scopes, matching the source declaration.
            label = "default" if representative is None else str(representative)
            private = prefix + "case_colour_" + family + "_" + str(bucket["bucket"]) + "_" + label
            # Insert relative to the original break, then rename only original
            # colour tokens. The two added copy statements remain outside that
            # inverse mapping and are separately authenticated below.
            before, after = row["body"][:row["break"]], row["body"][row["break"]:]
            renamed_before, renamed_after = rename_colour(before, colour, private), rename_colour(after, colour, private)
            initialization = "\n" + vector + " " + private + " = " + incoming + ";\n"
            join = output + " = " + private + ";\n"
            changed = renamed_before[:1] + initialization + renamed_before[1:] + join + renamed_after
            restored = changed.replace(initialization, "", 1).replace(join, "", 1).replace(private, colour)
            if restored != row["body"]:
                raise ValueError("Original case arithmetic did not reconstruct")
            edits.append((bucket["start"] + row["start"], bucket["start"] + row["end"], changed))
            evidence.append({"outer_bucket": bucket["bucket"], "case_ids": row["ids"],
                             "original_body_sha256": common.digest(row["body"]),
                             "changed_body_sha256": common.digest(changed),
                             "original_arithmetic_reconstructed_by_inverse_colour_rename": True,
                             "original_final_break_retained": True})
    clean = common.masked(body)
    pattern = r"\bswitch\s*\(\s*\(?\s*" + re.escape(selector) + r"\s*/\s*8\s*\)?\s*\)\s*\{"
    match = re.search(pattern, clean)
    start, end = match.start(), common.end_brace(body, match.end() - 1)
    edits.append((start, start, "{\n" + vector + " " + incoming + " = " + colour + ";\n"
                  + vector + " " + output + " = " + incoming + ";\n"))
    edits.append((end, end, "\n" + colour + " = " + output + ";\n}"))
    changed_body = body
    for a, b, replacement in sorted(edits, reverse=True):
        changed_body = changed_body[:a] + replacement + changed_body[b:]
    result = text[:brace] + changed_body + text[stop:]
    return result, {"family": family, "function": name, "buckets": len(buckets), "case_groups": evidence,
                    "original_outer_and_inner_switches_retained": True, "default_labels_retained": True,
                    "no_additional_function_uniform_float_arithmetic_or_sample": True,
                    "source_dataflow": "Every case reads the same immutable incoming colour; only the selected case joins before its original break",
                    "scope": "Source representation only; numerical and compiler qualification required"}


def shader_variant(original: str, families: tuple[str, ...]) -> tuple[str, list[dict]]:
    angle = common.preprocess(original, True)
    changed, proofs = angle, []
    for family in families:
        changed, proof = transform(changed, family, False)
        proofs.append(proof)
    candidate = original
    for family in families:
        name = "apply_" + ("building_finish" if family == "building" else "material_flair")
        _, brace, stop = common.function(candidate, name)
        _, new_brace, new_stop = common.function(changed, name)
        old_body, new_body = candidate[brace + 1:stop - 1], changed[new_brace + 1:new_stop - 1]
        tail = "\n\treturn colour;\n"
        if not old_body.endswith(tail) or not new_body.rstrip().endswith("return colour;"):
            raise ValueError("Public original return changed")
        old_body, new_body = old_body[:-len(tail)], new_body[:new_body.rindex("return colour;")].rstrip()
        shared = ""
        if family == "building":
            original_burn = "\n\tif (burn_finish) colour = apply_burn(colour, pixel, condition);"
            new_burn = "if (burn_finish) colour = apply_burn(colour, pixel, condition);"
            if not old_body.endswith(original_burn) or not new_body.endswith(new_burn):
                raise ValueError("Original shared building burn tail changed")
            old_body, new_body = old_body[:-len(original_burn)], new_body[:-len(new_burn)].rstrip()
            shared = original_burn + "\n"
        body = ("{\n#if defined(CYBER_BOUNDED_CROSSFADE)\n"
                "// Isolate each original switch case's input and result without changing its arithmetic.\n"
                + new_body.lstrip() + "\n#else" + old_body + "\n#endif\n" + shared + "\treturn colour;\n}")
        candidate = candidate[:brace] + body + candidate[stop:]
    if common.tokens(common.preprocess(candidate, False)) != common.tokens(common.preprocess(original, False)):
        raise ValueError("Native GL effective tokens changed")
    if common.tokens(common.preprocess(candidate, True)) != common.tokens(changed):
        raise ValueError("ANGLE differs from reviewed private-case transformation")
    return candidate, proofs


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--shader", type=Path, required=True)
    parser.add_argument("--hlsl", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    shader, emitted = args.shader.read_bytes().decode("utf-8"), args.hlsl.read_bytes().decode("utf-8")
    if common.digest(shader) != common.SHADER_SHA256 or common.digest(emitted) != common.HLSL_SHA256:
        raise ValueError("Requires exact B source and authentic complete Q/B HLSL")
    args.output.mkdir(parents=True, exist_ok=True)
    report = {"schema": "cybersand.006a.case-results-specimens.v1", "base": common.BASE,
              "scope": "Independent compiler/source hypotheses; no runtime qualification", "variants": []}
    for label, families in (("flair", ("flair",)), ("building", ("building",)), ("both", ("building", "flair"))):
        source, source_proofs = shader_variant(shader, families)
        hlsl, hlsl_proofs = emitted, []
        for family in families:
            hlsl, proof = transform(hlsl, family, True)
            hlsl_proofs.append(proof)
        name = "case-results-" + label
        (args.output / (name + ".gdshader")).write_bytes(source.encode("utf-8"))
        (args.output / (name + ".hlsl")).write_bytes(hlsl.encode("utf-8"))
        report["variants"].append({"name": name, "shader_sha256": common.digest(source), "hlsl_sha256": common.digest(hlsl),
                                   "source_proofs": source_proofs, "hlsl_proofs": hlsl_proofs})
    (args.output / "case-results-specimens.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(json.dumps([{k: v for k, v in row.items() if k in ("name", "shader_sha256", "hlsl_sha256")} for row in report["variants"]]))


if __name__ == "__main__":
    main()
