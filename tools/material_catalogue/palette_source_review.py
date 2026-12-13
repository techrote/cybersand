"""Independent, bounded source review for admission shader transformations.

These checks compare every significant token outside the named transformations.
They do not claim driver execution, visual equivalence or startup performance.
Exact committed source custody remains enforced by botanical_optimizations.
"""
from __future__ import annotations

import re


class ReviewError(ValueError):
    pass


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ReviewError(message)


def tokens(source: bytes | str) -> list[str]:
    text = source.decode("utf-8") if isinstance(source, bytes) else source
    pattern = r"//[^\n]*|/\*.*?\*/|\s+|[A-Za-z_]\w*|(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?|."
    return [match.group() for match in re.finditer(pattern, text, re.S)
            if not match.group().isspace() and not match.group().startswith(("//", "/*"))]


def locate(values: list[str], needle: list[str]) -> int:
    matches = [index for index in range(len(values) - len(needle) + 1)
               if values[index:index + len(needle)] == needle]
    require(len(matches) == 1, "expected one exact source boundary: " + " ".join(needle))
    return matches[0]


def block(values: list[str], start: int, opening="{", closing="}") -> tuple[list[str], int]:
    require(start < len(values) and values[start] == opening, "missing balanced source block")
    depth = 1
    for index in range(start + 1, len(values)):
        if values[index] == opening:
            depth += 1
        if values[index] == closing:
            depth -= 1
            if not depth:
                return values[start + 1:index], index + 1
    raise ReviewError("unterminated source block")


def if_chain(values: list[str], start: int, selector: str):
    index = start
    branches = []
    while True:
        require(values[index] == "if", "expected constant equality branch")
        condition, index = block(values, index + 1, "(", ")")
        ids = []
        while condition:
            require(len(condition) >= 4 and condition[:3] == [selector, "=", "="]
                    and condition[3].isdigit(), "nonconstant dispatch predicate")
            ids.append(int(condition[3]))
            condition = condition[4:]
            if condition:
                require(condition[:2] == ["|", "|"], "dispatch must be equality alternatives")
                condition = condition[2:]
                require(bool(condition), "empty dispatch alternative")
        body, index = block(values, index)
        branches.append((ids, body))
        require(values[index] == "else", "dispatch must retain an explicit default")
        index += 1
        if values[index] != "if":
            default, index = block(values, index)
            return branches, default, index


def switch_chain(values: list[str], start: int, selector: str):
    require(values[start:start + 4] == ["switch", "(", selector, ")"], "wrong switch selector")
    switch, end = block(values, start + 4)
    index = 0
    branches = []
    while index < len(switch) and switch[index] == "case":
        ids = []
        while switch[index] == "case":
            require(switch[index + 1].isdigit() and switch[index + 2] == ":", "nonconstant case")
            ids.append(int(switch[index + 1]))
            index += 3
        body, index = block(switch, index)
        require(body[-2:] == ["break", ";"], "case can fall through")
        branches.append((ids, body[:-2]))
    require(switch[index:index + 2] == ["default", ":"], "missing switch default")
    default, index = block(switch, index + 2)
    require(index == len(switch), "extra switch statements")
    require(default[-2:] == ["break", ";"], "default must explicitly terminate")
    return branches, default[:-2], end


def review_dispatch(original: bytes | str, candidate: bytes | str) -> dict:
    before, after = tokens(original), tokens(candidate)
    reviewed = []
    for selector, first in (("id", 81), ("flair", 0)):
        left = locate(before, tokens(f"if ({selector} == {first})"))
        right = locate(after, tokens(f"switch ({selector})"))
        old, old_default, left_end = if_chain(before, left, selector)
        new, new_default, right_end = switch_chain(after, right, selector)
        require(old == new and old_default == new_default,
                selector + " dispatch changes IDs, branch operations or default")
        ids = [number for branch, _ in old for number in branch]
        require(len(set(ids)) == len(ids), selector + " contains overlapping conditions")
        marker = ["REVIEWED_DISPATCH_" + selector]
        before[left:left_end] = marker
        if selector == "flair":
            require(after[right - 2:right] == ["else", "{"] and after[right_end] == "}",
                    "flair dispatch must preserve its enclosing else")
            after[right - 1:right_end + 1] = marker
        else:
            after[right:right_end] = marker
        reviewed.append({"selector": selector, "case_ids": ids, "branch_count": len(old)})
    require(before == after, "source changes outside the two reviewed dispatches")
    return {"dispatches": reviewed, "all_other_tokens_identical": True, "runtime_execution": False}


def review_cell_field(original: bytes | str, candidate: bytes | str) -> dict:
    before, after = tokens(original), tokens(candidate)
    # The selected nine branches are deliberately closed; a new material or
    # different kernel needs another review instead of being silently admitted.
    ids = (90, 101, 106, 108, 111, 112, 113, 122, 126)
    selection = tokens("vec2 field_pixel = pixel; float field_size = 0.0; float field_seed = 0.0; switch (id) {")
    substitutions = []
    reviewed = []
    for number in ids:
        start = locate(before, tokens(f"case {number}: {{"))
        body, _ = block(before, start + 3)
        call = locate(body, ["cell_field", "("])
        require(body[call - 3] == "vec3" and body[call - 1] == "=", "field must initialize a local vec3")
        variable = body[call - 2]
        arguments, call_end = block(body, call + 1, "(", ")")
        parts = [[]]
        depth = 0
        for token in arguments:
            if token == "," and depth == 0:
                parts.append([])
            else:
                parts[-1].append(token)
                depth += (token == "(") - (token == ")")
        require(len(parts) == 3 and depth == 0, "field argument arity changed")
        pixel, size, seed = parts
        require(len(size) == len(seed) == 1 and float(size[0]) > 0, "field size/seed must remain constants")
        selection += tokens(f"case {number}:")
        if pixel != ["pixel"]:
            selection += ["field_pixel", "="] + pixel + [";"]
        selection += ["field_size", "="] + size + [";", "field_seed", "="] + seed + [";", "break", ";"]
        original_declaration = body[call - 3:call_end + 1]
        require(original_declaration[-1] == ";", "field declaration must terminate")
        replacement = tokens(f"vec3 {variable} = field;")
        substitutions.append((replacement, original_declaration))
        reviewed.append({"id": number, "local": variable, "arguments": [" ".join(part) for part in parts]})
    selection += tokens("} vec3 field = vec3(0.0); if (field_size > 0.0) field = cell_field(field_pixel, field_size, field_seed);")
    start = locate(after, selection)
    boundary = tokens("bool exposed = g.edge < 0.5;")
    require(after[start - len(boundary):start] == boundary, "selection moved outside reviewed location")
    del after[start:start + len(selection)]
    for replacement, original_declaration in substitutions:
        start = locate(after, replacement)
        after[start:start + len(replacement)] = original_declaration
    require(before == after, "source changes outside exact field argument selection and aliases")
    return {"calls": reviewed, "kernel_and_other_tokens_identical": True, "runtime_execution": False}


def review_angle_loop(original: bytes | str, candidate: bytes | str) -> dict:
    """Check only the default-one ANGLE loop bound; this does not admit it."""
    before, after = tokens(original), tokens(candidate)
    declaration = tokens("""#ifdef CYBER_BOUNDED_CROSSFADE
        uniform int cell_field_last_offset = 1;
        #define CYBER_CELL_FIELD_LAST_OFFSET cell_field_last_offset
        #else
        #define CYBER_CELL_FIELD_LAST_OFFSET 1
        #endif""")
    inserted = locate(after, declaration)
    boundary = tokens("const int LAST_MATERIAL_ID = 131;")
    require(after[inserted - len(boundary):inserted] == boundary,
            "ANGLE bound declaration moved outside the reviewed boundary")
    del after[inserted:inserted + len(declaration)]
    signature = tokens("vec3 cell_field(vec2 pixel, float size, float seed)")
    original_start = locate(before, signature) + len(signature)
    candidate_start = locate(after, signature) + len(signature)
    old_body, _ = block(before, original_start)
    new_body, candidate_end = block(after, candidate_start)
    for axis in ("y", "x"):
        old_loop = tokens(f"for (int {axis} = -1; {axis} <= 1; {axis}++)")
        new_loop = tokens(f"for (int {axis} = -1; {axis} <= CYBER_CELL_FIELD_LAST_OFFSET; {axis}++)")
        locate(old_body, old_loop)
        position = locate(new_body, new_loop)
        new_body[position:position + len(new_loop)] = old_loop
    require(old_body == new_body, "cell-field traversal, body or arithmetic changed")
    after[candidate_start + 1:candidate_end - 1] = new_body
    require(before == after, "source changes outside the two exact ANGLE loop bounds")
    return {"loop_order": ["y", "x"], "first_offset": -1,
            "angle_default_last_offset": 1, "native_opengl_last_offset": 1,
            "sites_at_default": 9, "kernel_and_other_tokens_identical": True,
            "requires_unchanged_uniform_default": True, "runtime_execution": False,
            "admission_granted": False}


def review_angle_noise(original: bytes | str, candidate: bytes | str) -> dict:
    """Review corner expressions only; changed GPU rounding remains possible."""
    before, after = tokens(original), tokens(candidate)
    declaration = tokens("#ifdef CYBER_BOUNDED_CROSSFADE uniform int value_noise_last_corner = 3; #endif")
    inserted = locate(after, declaration)
    boundary = tokens("const int LAST_MATERIAL_ID = 131;")
    require(after[inserted - len(boundary):inserted] == boundary, "noise bound declaration moved")
    del after[inserted:inserted + len(declaration)]
    original_corners = tokens("""float a = cheap_hash(i);
        float b = cheap_hash(i + vec2(1.0, 0.0));
        float c = cheap_hash(i + vec2(0.0, 1.0));
        float d = cheap_hash(i + vec2(1.0, 1.0));""")
    locate(before, original_corners)
    replacement = tokens("""#ifdef CYBER_BOUNDED_CROSSFADE
        vec4 corners = vec4(0.0);
        for (int corner = 0; corner <= value_noise_last_corner; corner++) {
            vec2 point = i;
            if (corner == 1) point = i + vec2(1.0, 0.0);
            else if (corner == 2) point = i + vec2(0.0, 1.0);
            else if (corner == 3) point = i + vec2(1.0, 1.0);
            corners[corner] = cheap_hash(point);
        }
        float a = corners.x; float b = corners.y;
        float c = corners.z; float d = corners.w;
        #else""") + original_corners + tokens("#endif")
    start = locate(after, replacement)
    after[start:start + len(replacement)] = original_corners
    require(before == after, "source changes outside exact ANGLE noise corner selection")
    return {"default_corners": 4, "corner_order": [[0, 0], [1, 0], [0, 1], [1, 1]],
            "original_opengl_tokens_identical": True, "hash_arguments_and_mix_tokens_identical": True,
            "floating_point_byte_equivalence": "NOT-PROVEN; driver code generation can change rounding",
            "runtime_execution": False, "admission_granted": False}


def main() -> int:
    import argparse
    import hashlib
    import json
    import subprocess
    from pathlib import Path

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--kind", choices=("dispatch", "cell-field", "angle-loop", "angle-noise"), required=True)
    parser.add_argument("--original-source", required=True)
    parser.add_argument("--candidate-source", required=True)
    parser.add_argument("--repo", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    for value in (args.original_source, args.candidate_source):
        require(re.fullmatch(r"[0-9a-f]{40}", value) is not None, "full committed source identity required")
    name = "godot/shaders/material_palette.gdshader"
    original, candidate = [subprocess.check_output(["git", "show", source + ":" + name], cwd=args.repo)
                           for source in (args.original_source, args.candidate_source)]
    reviews = {"dispatch": review_dispatch, "cell-field": review_cell_field, "angle-loop": review_angle_loop,
               "angle-noise": review_angle_noise}
    review = reviews[args.kind](original, candidate)
    result = {"schema": "cybersand.cumulative-admission.palette-source-review.v1", "kind": args.kind,
              "original_source": args.original_source, "candidate_source": args.candidate_source,
              "original_lf_sha256": hashlib.sha256(original.replace(b"\r\n", b"\n")).hexdigest(),
              "candidate_lf_sha256": hashlib.sha256(candidate.replace(b"\r\n", b"\n")).hexdigest(),
              "review": review, "disposition": "Draft/HOLD"}
    output = json.dumps(result, indent=2) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(output, encoding="utf-8")
    print(output, end="")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
