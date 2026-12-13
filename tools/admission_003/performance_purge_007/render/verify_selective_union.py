#!/usr/bin/env python3
"""Exact-source and preprocessor controls; this does not qualify GPU execution."""
import hashlib
import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
DONOR_C = "af87ef98bf09f21efb32b8c0a2ab1c46b77c2634"
LITERAL = "546c6db3127be1846375a1e78c2ddbcdea758bb2"


def git(path, source):
    return subprocess.check_output(["git", "show", source + ":" + path], cwd=ROOT)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def tokens(source, defines):
    command = ["cpp", "-P", "-undef", "-nostdinc", "-x", "c"]
    command += ["-D" + name for name in defines]
    result = subprocess.check_output(command + ["-"], input=source)
    # Preserve every non-whitespace lexical token. Punctuation is separate;
    # exact token sequence equality is stricter than arithmetic equivalence.
    return re.findall(rb'[A-Za-z_][A-Za-z_0-9]*|(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?|"(?:[^"\\]|\\.)*"|[^\s]', result)


shader = (ROOT / "godot/shaders/material_palette.gdshader").read_bytes()
old = git("godot/shaders/material_palette.gdshader", LITERAL)
rows = []
for defines in [[], ["CYBER_BOUNDED_CROSSFADE"],
                ["CYBER_BOUNDED_CROSSFADE", "CYBER_FULL_HISTORY_TRANSPORT"],
                ["CYBER_RGBA_CACHE_WRITE"],
                ["CYBER_BOUNDED_CROSSFADE", "CYBER_RGBA_CACHE_WRITE"]]:
    expected, actual = tokens(old, defines), tokens(shader, defines)
    assert actual == expected, ("literal preprocessing changed", defines)
    rows.append({"defines": defines, "exact_tokens": True, "tokens": len(actual),
                 "token_sha256": digest(b"\0".join(actual))})

files = []
for name in ["main.gd", "palette_material_domain_certificate.gd", "exact_material_upload.gd", "emission_presentation_reuse.gd"]:
    path = "godot/scripts/" + name
    actual = (ROOT / path).read_bytes()
    assert actual == git(path, DONOR_C), ("006C source differs", path)
    files.append({"path": path, "source": DONOR_C, "sha256": digest(actual), "exact": True})

registry = json.loads((Path(__file__).with_name("SELECTIVE-UNION-SOURCE.json")).read_text())
assert registry["programme_sha256"]["canonical"] == digest(shader)
for path, key in [("godot/scripts/palette_material_domain_variant.gd", "SOURCE_SHA256"),
                  ("godot/scripts/palette_presentation_cache.gd", "RGBA_SOURCE_SHA256")]:
    source = (ROOT / path).read_text()
    assert re.search(r'const ' + key + r' := "([0-9a-f]{64})"', source)[1] == digest(shader)
vapour = (ROOT / "godot/scripts/vapour_source_certificate.gd").read_text()
for value in registry["programme_sha256"].values():
    assert value in vapour, ("missing exact vapour palette registration", value)
print(json.dumps({"scope": "literal lexical preprocessing and exact source custody; not rendering or gameplay acceptance",
                  "literal_source": LITERAL, "shader_sha256": digest(shader),
                  "off_preprocessor_controls": rows, "006c_production_sources": files}, indent=2))
