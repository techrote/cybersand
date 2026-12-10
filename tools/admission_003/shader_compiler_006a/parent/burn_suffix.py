#!/usr/bin/env python3
"""Generate an unselected, exact-operation burn-suffix compiler specimen.

The two legacy flair cases 4/5 have byte-identical burn suffixes. On ANGLE
only, move that suffix after the existing eight-ID dispatch and execute it
under the same case/domain/condition predicates. Native GL keeps its literal
preprocessed program. This proves source construction, not GPU equivalence.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess

BASE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
SHADER_SHA256 = "884200e385a08a6d89e54e55fe48f970ff5cfa7d30e3df7e317d080c77abc673"
HLSL_SHA256 = "8dfbd46051f6765c39faf2ed7966eefb2e077f4877fd45bfdbd8d25b04a3f342"
SHADER = "godot/shaders/material_palette.gdshader"


def require(ok: bool, message: str) -> None:
    if not ok:
        raise ValueError(message)


def digest(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def balanced_end(source: str, start: int) -> int:
    opening = source.index("{", start)
    depth = 1
    pos = opening + 1
    while depth:
        require(pos < len(source), "Unclosed source region")
        depth += (source[pos] == "{") - (source[pos] == "}")
        pos += 1
    return pos


def transform_shader(raw: bytes) -> bytes:
    require(digest(raw) == SHADER_SHA256, "Exact published B shader required")
    source = raw.decode()
    start = source.index("vec4 apply_material_flair(")
    end = source.index("\nvec2 sampled_cell(", start)
    body = source[start:end]
    marker = "\t\tif (condition > 0.02) { // burn progress: ember cracks and char"
    require(body.count(marker) == 2, "Expected exactly the two legacy burn suffixes")
    first = body.index(marker)
    block = body[first:balanced_end(body, first)]
    second = body.index(marker, first + len(block))
    require(body[second:balanced_end(body, second)] == block, "Burn suffix arithmetic differs")
    wrapped = "#ifndef CYBER_BOUNDED_CROSSFADE\n" + block + "\n#endif"
    changed = body.replace(block, wrapped)
    terminal = "\treturn colour;\n}"
    require(changed.count(terminal) == 1, "Single-exit flair contract required")
    suffix = ("#ifdef CYBER_BOUNDED_CROSSFADE\n"
              "\t// Shared exact suffix of legacy flair 4 and 5; no family finish changes.\n"
              "\tif ((material_id < 132 || material_id > 197) && (flair == 4 || flair == 5)) {\n"
              + block + "\n\t}\n#endif\n")
    changed = changed.replace(terminal, suffix + terminal)
    return (source[:start] + changed + source[end:]).encode()


def transform_hlsl(raw: bytes) -> bytes:
    """Discriminating specimen from authenticated actual B/Q emitted HLSL.

    Actual engine-emitted candidate HLSL remains separately mandatory. Variable
    names differ between the two copies; normalize names only to prove the
    second block's complete floating expression/predicate sequence is identical.
    """
    require(digest(raw) == HLSL_SHA256, "Exact B/Q emitted complete HLSL required")
    source = raw.decode()
    start = source.index("float4 f_m_apply_material_flair_")
    end = balanced_end(source, start)
    body = source[start:end]
    marker = "if ((_m_condition > 0.0199999996))"
    positions = [m.start() for m in re.finditer(re.escape(marker), body)
                 if "_m_char_colour" in body[m.start():balanced_end(body, m.start())]]
    require(len(positions) == 2, "Expected two exact emitted burn suffixes")
    blocks = [body[p:balanced_end(body, p)] for p in positions]
    normalize = lambda s: re.sub(r"(_m_[A-Za-z_]+)\d+\b", r"\1", s)
    require(normalize(blocks[0]) == normalize(blocks[1]), "Emitted suffix expressions differ")
    changed = body
    for block in blocks:
        require(changed.count(block) == 1, "Ambiguous emitted block")
        changed = changed.replace(block, "", 1)
    terminal = "return _m_colour;"
    require(changed.count(terminal) == 1, "Single-exit emitted flair required")
    suffix = ("if (((_m_material_id < 132) || (_m_material_id > 197)) && "
              "((_m_flair == 4) || (_m_flair == 5)))\n{\n"
              + blocks[0] + "\n}\n")
    changed = changed.replace(terminal, suffix + terminal)
    return (source[:start] + changed + source[end:]).encode()


def executable_tokens(raw: bytes) -> list[bytes]:
    return re.findall(rb"[A-Za-z_]\w*|(?:\d+\.\d*|\.\d+|\d+)(?:[eE][+-]?\d+)?|\|\||&&|==|!=|<=|>=|<<|>>|\+\+|--|[^\s]", raw)


def source_controls(original: bytes, candidate: bytes) -> dict:
    projected = [subprocess.check_output(["cpp", "-P", "-x", "c", "-"], input=s, timeout=30)
                 for s in (original, candidate)]
    require(executable_tokens(projected[0]) == executable_tokens(projected[1]),
            "Native GL executable token stream changed")
    refused = 0
    for bad in (original[:-1], original + b"\n", original.replace(b"burn progress", b"different progress", 1)):
        try:
            transform_shader(bad)
        except ValueError:
            refused += 1
        else:
            raise ValueError("Stale or edited source accepted")
    return {"native_gl_executable_tokens_equal": True,
            "native_gl_tokens": len(executable_tokens(projected[0])),
            "incorrect_source_refusals": refused,
            "gpu_numerical_equivalence": "NOT_RUN",
            "main60": "NOT_RUN", "cold90": "NOT_RUN"}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--hlsl", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    original = subprocess.check_output(["git", "-C", str(args.root), "show", BASE + ":" + SHADER])
    candidate = transform_shader(original)
    args.output.mkdir(parents=True, exist_ok=False)
    (args.output / "material_palette.gdshader").write_bytes(candidate)
    report = {"schema": "cybersand.006a.burn-suffix-specimen.v1", "status": "UNSELECTED",
              "baseline": BASE, "source_sha256": digest(original),
              "candidate_sha256": digest(candidate), "controls": source_controls(original, candidate),
              "mechanism": "Factor two identical guarded legacy burn suffixes after unchanged eight-ID dispatch",
              "native_or_renderer_changes": False, "compiler_speedup": "NOT_MEASURED"}
    if args.hlsl:
        raw = args.hlsl.read_bytes()
        hlsl = transform_hlsl(raw)
        (args.output / "specimen.hlsl").write_bytes(hlsl)
        report.update(hlsl_baseline_sha256=digest(raw), hlsl_specimen_sha256=digest(hlsl),
                      actual_candidate_emitted_hlsl="NOT_YET_ACQUIRED")
    (args.output / "source-controls.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
