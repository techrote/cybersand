#!/usr/bin/env python3
"""Compare complete engine HLSL with its baseline and direct compiler specimen.

This produces a review inventory, never a rendering-equivalence or startup pass.
Every literal, operator and call target remains visible. A separate comparison
permits only bijective renaming of numeric local suffixes within each function;
ANGLE commonly renumbers these when source introduces a helper or loop. New or
removed functions, modified bodies and the exact first differing tokens are
retained. Any unexpected difference requires inspection of the raw HLSL.
"""
from __future__ import annotations

import argparse
from collections import Counter
import difflib
import hashlib
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools/admission_003/material_domain"))
import angle_program_probe as probe
from specimens import INPUT_SHA256, require

TOKEN = re.compile(
    r"(?P<space>\s+)|(?P<comment>//[^\n]*|/\*[\s\S]*?\*/)"
    r'|(?P<string>"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\')'
    r"|(?P<identifier>[A-Za-z_][A-Za-z0-9_]*)"
    r"|(?P<number>0[xX][0-9a-fA-F]+[uUlL]*|(?:\d+\.\d*|\.\d+|\d+)(?:[eE][+-]?\d+)?[fFuUlL]*)"
    r"|(?P<operator><<=|>>=|\+\+|--|&&|\|\||<<|>>|<=|>=|==|!=|\+=|-=|\*=|/=|%=|&=|\|=|\^=|.)"
)
LOCAL = re.compile(r"(?:(_m_[A-Za-z_][A-Za-z0-9_]*?)(\d+)|(s)([0-9][0-9a-f]*))$")
FUNCTION = re.compile(
    r"(?m)^(?:static\s+)?(?:float[1-4]?(?:x[1-4])?|int[1-4]?|uint[1-4]?|bool[1-4]?|void|_m_[A-Za-z0-9_]+|PS_OUTPUT)\s+"
    r"([A-Za-z_][A-Za-z0-9_]*)\s*\("
)


def tokens(text):
    rows = []
    offset = 0
    for match in TOKEN.finditer(text):
        require(match.start() == offset, "HLSL lexer skipped input")
        offset = match.end()
        if match.lastgroup not in ("space", "comment"):
            rows.append((match.lastgroup, match.group(), match.start(), match.end()))
    require(offset == len(text), "HLSL lexer did not consume complete input")
    return rows


def alpha(values):
    """Scoped one-to-one local suffix mapping; no literal/call-name rewriting."""
    mapping, ordinals, result = {}, Counter(), []
    for kind, value, *_ in values:
        match = LOCAL.fullmatch(value) if kind == "identifier" else None
        if match:
            base = match.group(1) or match.group(3)
            if value not in mapping:
                mapping[value] = base + "@" + str(ordinals[base])
                ordinals[base] += 1
            value = mapping[value]
        result.append(value)
    require(len(set(mapping.values())) == len(mapping), "Local suffix renaming is not bijective")
    return result


def functions(text):
    rows = tokens(text)
    starts = {row[2]: index for index, row in enumerate(rows)}
    found, names = {}, set()
    for match in FUNCTION.finditer(text):
        # A prototype has a semicolon after its matching parameter list. Only
        # definitions are returned, and names must be unique in actual HLSL.
        begin = match.start()
        index = starts.get(begin)
        require(index is not None, "Function header is not token-aligned")
        cursor = index
        while rows[cursor][1] != "(":
            cursor += 1
        depth = 1
        cursor += 1
        while depth:
            require(cursor < len(rows), "Truncated function parameter list")
            value = rows[cursor][1]
            depth += (value == "(") - (value == ")")
            cursor += 1
        if rows[cursor][1] == ";":
            continue
        require(rows[cursor][1] == "{", "Unsupported function signature tail")
        body = cursor
        depth = 1
        cursor += 1
        while depth:
            require(cursor < len(rows), "Truncated function body")
            value = rows[cursor][1]
            depth += (value == "{") - (value == "}")
            cursor += 1
        name = match.group(1)
        # Engine constructors legitimately overload names. The canonical full
        # signature identifies an overload without inferring from its body.
        header = alpha(rows[index:body])
        key = name + "@" + hashlib.sha256("\n".join(header).encode()).hexdigest()[:16]
        require(key not in found, "Duplicate function signature: " + name)
        part = rows[index:cursor]
        calls = Counter(row[1] for i, row in enumerate(rows[body:cursor-1], body)
                        if row[0] == "identifier" and rows[i+1][1] == "("
                        and row[1] not in {"if", "switch", "for", "while"})
        found[key] = {"name": name, "signature": header, "tokens": part, "alpha": alpha(part),
                       "bytes": text[begin:rows[cursor-1][3]].encode("utf-8"),
                       "calls": dict(sorted(calls.items()))}
        names.add(name)
    require(found and "f_m_material_colour_int" in names and "main" in names,
            "Complete original palette and engine entry point required")
    return found


def fingerprint(part):
    return {"function": part["name"], "signature": part["signature"],
            "bytes": len(part["bytes"]), "sha256": hashlib.sha256(part["bytes"]).hexdigest(),
            "token_count": len(part["tokens"]),
            "alpha_tokens_sha256": hashlib.sha256("\n".join(part["alpha"]).encode()).hexdigest(),
            "calls": part["calls"]}


def compare(left, right):
    changed, same, renamed = [], [], []
    for name in sorted(set(left) & set(right)):
        a, b = left[name], right[name]
        raw_a = [row[1] for row in a["tokens"]]
        raw_b = [row[1] for row in b["tokens"]]
        if raw_a == raw_b:
            same.append(name)
        elif a["alpha"] == b["alpha"]:
            renamed.append(name)
        else:
            first = next((i for i, pair in enumerate(zip(a["alpha"], b["alpha"]))
                          if pair[0] != pair[1]), min(len(a["alpha"]), len(b["alpha"])))
            changed.append({"function": name, "first_alpha_token_index": first,
                            "left_context": a["alpha"][max(0, first-12):first+20],
                            "right_context": b["alpha"][max(0, first-12):first+20],
                            "left": fingerprint(a), "right": fingerprint(b)})
    return {"identical_tokens": same, "local_suffix_rename_only": renamed,
            "changed": changed, "removed": sorted(set(left)-set(right)),
            "added": sorted(set(right)-set(left))}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", type=Path, required=True)
    parser.add_argument("--specimen", type=Path, required=True)
    parser.add_argument("--specimen-sha256", required=True)
    parser.add_argument("--actual", type=Path, required=True)
    parser.add_argument("--actual-sha256", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    paths = {key: getattr(args, key).resolve(strict=True) for key in ("baseline", "specimen", "actual")}
    identities = {key: probe.identity(path) for key, path in paths.items()}
    require(identities["baseline"]["sha256"] == INPUT_SHA256, "Original complete HLSL differs")
    require(identities["specimen"]["sha256"] == args.specimen_sha256,
            "Specimen differs from requested exact compiler input")
    require(identities["actual"]["sha256"] == args.actual_sha256,
            "Actual engine emission differs from requested exact extraction input")
    require(all(re.fullmatch(r"[0-9a-f]{64}", value) for value in
                (args.specimen_sha256, args.actual_sha256)), "Exact SHA256 hashes required")
    documents = {key: path.read_text(encoding="utf-8") for key, path in paths.items()}
    parsed = {key: functions(text) for key, text in documents.items()}
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.shader-compiler-006a.emitted-source-review.v1",
              "status": "OBSERVED source comparison only", "scope": __doc__, "inputs": identities,
              "application_admission": False, "rendering_parity": False,
              "baseline_to_actual": compare(parsed["baseline"], parsed["actual"]),
              "specimen_to_actual": compare(parsed["specimen"], parsed["actual"]),
              "inventories": {key: {name: fingerprint(part) for name, part in value.items()}
                              for key, value in parsed.items()}}
    for key in ("baseline", "specimen"):
        diff = difflib.unified_diff(documents[key].splitlines(True), documents["actual"].splitlines(True),
                                    fromfile=key+".hlsl", tofile="actual-engine.hlsl")
        (out / (key+"-to-actual.diff")).write_text("".join(diff), encoding="utf-8")
    require({key: probe.identity(path) for key, path in paths.items()} == identities,
            "Compiler input changed during source comparison")
    (out / "emitted-source-review.json").write_text(json.dumps(report, indent=2, allow_nan=False)+"\n", encoding="utf-8")
    print(json.dumps({"status": report["status"],
                      "changed_from_baseline": [row["function"] for row in report["baseline_to_actual"]["changed"]],
                      "changed_from_specimen": [row["function"] for row in report["specimen_to_actual"]["changed"]]}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
