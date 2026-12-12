#!/usr/bin/env python3
"""Authenticate the exact native GL endpoint restoration and variant seals."""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import re
import subprocess

BASE = "3be9720fdae430086f5cc2b96c4241f6fa57e5d5"
IMPLEMENTATION = "00f95fbca36142fdedd47ffdde1ee645edf73626"
SHADER = "godot/shaders/material_palette.gdshader"
BEFORE = "02351ec1b2cee3f21272c74f6f1952c0152cac1141ec780a00251c7c68fceecf"
AFTER = "884200e385a08a6d89e54e55fe48f970ff5cfa7d30e3df7e317d080c77abc673"
OLD = b"\t\tinside_view && snapshot_blend != 1.0) {"
NEW = (b"\t\tinside_view\n#ifdef CYBER_BOUNDED_CROSSFADE\n"
       b"\t\t&& snapshot_blend != 1.0\n#endif\n\t) {")


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def transform(raw):
    require(sha(raw) == BEFORE and raw.count(OLD) == 1, "Exact Q endpoint source required")
    result = raw.replace(OLD, NEW)
    require(sha(result) == AFTER and result.count(NEW) == 1, "Exact tested endpoint result required")
    return result


def tokens(raw):
    return re.findall(rb"[A-Za-z_]\w*|(?:\d+\.\d*|\.\d+|\d+)(?:[eE][+-]?\d+)?|\|\||&&|==|!=|<=|>=|<<|>>|\+\+|--|[^\s]", raw)


def prove(root):
    def git(*args):
        return subprocess.check_output(["git", "-C", str(root), *args], timeout=300)

    original = git("show", BASE + ":" + SHADER)
    candidate = transform(original)
    require((root / SHADER).read_bytes() == candidate, "Working shader differs from executed restoration")
    require(git("show", IMPLEMENTATION + ":" + SHADER) == candidate, "Public implementation differs")
    require(candidate.replace(NEW, OLD) == original, "Whole Q shader is not reconstructable")
    helper_path = root / "tools/admission_003/completion_004/performance/verify_bucketed_switches.py"
    spec = importlib.util.spec_from_file_location("completion004_source_hashes", helper_path)
    helper = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(helper)
    old_hashes, new_hashes = helper.hashes(original.decode()), helper.hashes(candidate.decode())
    registry_rows = []
    for path in helper.REGISTRIES:
        before = git("show", BASE + ":" + path).decode()
        expected = before
        counts = {}
        for key, value in old_hashes.items():
            counts[key] = expected.count(value)
            expected = expected.replace(value, new_hashes[key])
        require((root / path).read_text() == expected, "Registry contains unreviewed bytes: " + path)
        registry_rows.append({"path": path, "replacements": counts, "sha256": sha(expected.encode())})
    variants = {}
    for name, prefix in (("ANGLE", b"#define CYBER_BOUNDED_CROSSFADE\n"),
                         ("ANGLE_full_history", b"#define CYBER_BOUNDED_CROSSFADE\n#define CYBER_FULL_HISTORY_TRANSPORT\n")):
        processed = [subprocess.check_output(["cpp", "-P", "-x", "c", "-"], input=prefix + code, timeout=30)
                     for code in (original, candidate)]
        require(tokens(processed[0]) == tokens(processed[1]), "ANGLE executable tokens changed: " + name)
        variants[name] = {"tokens": len(tokens(processed[0])), "noncomment_tokens_unchanged": True}
    refused = 0
    for bad in (original[:-1], original + b"\n", original.replace(OLD, OLD + OLD), original.replace(OLD, b"inside_view) {")):
        try:
            transform(bad)
        except ValueError:
            refused += 1
        else:
            raise ValueError("Incorrect source accepted")
    return {"schema": "cybersand.completion005.native-endpoint-source.v1", "status": "PASS",
            "base_source": BASE, "implementation_source": IMPLEMENTATION,
            "implementation_tree": git("rev-parse", IMPLEMENTATION + "^{tree}").decode().strip(),
            "old_hashes": old_hashes, "new_hashes": new_hashes, "registries": registry_rows,
            "ANGLE_variants": variants, "whole_Q_source_reconstructable": True,
            "original_native_inner_predicates_and_mix_bytes_unchanged": True,
            "incorrect_source_controls_rejected": refused,
            "scope": "Exact source and registry custody only; original final application and backend campaigns remain required"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[4])
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    report = prove(args.root.resolve())
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"status": report["status"], "hashes": report["new_hashes"]}))


if __name__ == "__main__":
    main()
