#!/usr/bin/env python3
"""Compile the unchanged native oracle and an independent shadow metadata probe.

This is a bounded #353-A tooling check, not a World/physics qualification. No
production consumer imports the shadow, and there is no baseline-refresh mode.
The compiled native implementation, authenticated against the retained Git
checkpoint, is the oracle; neither authored JSON nor compiler output is used to
construct its facts. Reports include measured tool costs and source custody.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
import tempfile
import time
from typing import Any

import compatibility

ROOT = Path(__file__).resolve().parents[2]
SOURCE = Path("materials/catalogue/catalogue.json")
CANDIDATE = Path("materials/catalogue/generated/catalogue.shadow.hpp")
ORACLE = Path("tools/material_catalogue/native_oracle.cpp")
NATIVE_SOURCE = Path("native/src/material_rules.cpp")


class ParityError(ValueError):
    """A source, metadata, compile, or executable comparison failed."""


def _duplicate_keys(pairs: list[tuple[str, Any]]) -> dict:
    result = {}
    for key, value in pairs:
        if key in result:
            raise ParityError(f"duplicate JSON key {key!r}")
        result[key] = value
    return result


def _nonfinite(token: str) -> None:
    raise ParityError(f"non-finite JSON number {token}")


def read_json(text: str, label: str) -> Any:
    try:
        return json.loads(text, object_pairs_hook=_duplicate_keys, parse_constant=_nonfinite)
    except (ValueError, RecursionError) as error:
        raise ParityError(f"{label}: invalid JSON: {error}") from error


def _pointer(path: str, key: str | int) -> str:
    return path + "/" + str(key).replace("~", "~0").replace("/", "~1")


def compare(expected: Any, actual: Any, label: str, pointer: str = "") -> None:
    """Type-strict, path-qualified comparison, with ordered legacy tables.

    In particular True != 1, and a table reorder is not hidden by sorting here.
    """
    location = f"{label}#{pointer or '/'}"
    if type(expected) is not type(actual):
        raise ParityError(f"{location}: expected {type(expected).__name__}, got {type(actual).__name__}")
    if isinstance(expected, dict):
        missing, extra = sorted(set(expected) - set(actual)), sorted(set(actual) - set(expected))
        if missing or extra:
            raise ParityError(f"{location}: field mismatch; missing={missing}, extra={extra}")
        for key in expected:
            compare(expected[key], actual[key], label, _pointer(pointer, key))
    elif isinstance(expected, list):
        if len(expected) != len(actual):
            raise ParityError(f"{location}: expected {len(expected)} rows, got {len(actual)}")
        for index, (left, right) in enumerate(zip(expected, actual)):
            compare(left, right, label, _pointer(pointer, index))
    elif expected != actual:
        raise ParityError(f"{location}: native={expected!r}, candidate={actual!r}")


# Authored lists are sets keyed by explicit identities. Their source ordering
# carries no inheritance or precedence. Compiled candidate tables, however,
# are compared in exact native order by compare(), including legacy slots.
_AUTHORED_KEYS = {
    "/native/identity/aliases": ("namespace", "name"),
    "/native/materials": ("id",), "/native/capabilities": ("id",),
    "/native/appearance": ("id",),
    "/native/interactions/channels": ("channel",),
    "/native/interactions/layer_kinds": ("kind",),
    "/native/interactions/pairs": ("legacy_slot",),
    "/native/interactions/specialized": ("legacy_slot",),
    "/native/interactions/families": ("id",),
    "/native/interactions/memberships": ("family_id", "material"),
    "/native/interactions/coverage": ("subject_id", "channel_id"),
    "/native/interactions/tuning_passes": ("id",),
}


def compare_authored(expected: Any, actual: Any, label: str, pointer: str = "/native") -> None:
    if type(expected) is not type(actual):
        compare(expected, actual, label, pointer)
    elif isinstance(expected, dict):
        missing, extra = sorted(set(expected) - set(actual)), sorted(set(actual) - set(expected))
        if missing or extra:
            raise ParityError(f"{label}#{pointer}: field mismatch; missing={missing}, extra={extra}")
        for key in expected:
            compare_authored(expected[key], actual[key], label, _pointer(pointer, key))
    elif pointer in _AUTHORED_KEYS:
        fields = _AUTHORED_KEYS[pointer]
        if len(expected) != len(actual):
            raise ParityError(f"{label}#{pointer}: expected {len(expected)} rows, got {len(actual)}")

        def identity(row: Any, at: str) -> str:
            if not isinstance(row, dict) or not all(field in row for field in fields):
                raise ParityError(f"{label}#{at}: expected explicit identity fields {fields}")
            # JSON distinguishes boolean, numeric and string identity values.
            return json.dumps([row[field] for field in fields], sort_keys=True, allow_nan=False)

        actual_rows = {}
        for index, row in enumerate(actual):
            key = identity(row, _pointer(pointer, index))
            if key in actual_rows:
                previous = actual_rows[key][0]
                raise ParityError(f"{label}#{pointer}/{index}: duplicate identity {key}; first at {pointer}/{previous}")
            actual_rows[key] = (index, row)
        for row in expected:
            key = identity(row, pointer)
            if key not in actual_rows:
                raise ParityError(f"{label}#{pointer}: missing native identity {key}")
            index, actual_row = actual_rows[key]
            compare(row, actual_row, label, _pointer(pointer, index))
    else:
        compare(expected, actual, label, pointer)


def _shadow_mirrors(native: dict, gdscript: Path, inspection_path: Path) -> dict:
    text = gdscript.read_text(encoding="utf-8")
    marker = "const NATIVE_FACTS: Dictionary = "
    if text.count(marker) != 1:
        raise ParityError(f"{gdscript}: expected exactly one literal NATIVE_FACTS dictionary")
    prefix, _, payload = text.partition(marker)
    for declaration in ("const PRODUCTION_AUTHORITY: bool = false", 'const SCOPE: String = "current-shadow"',
                        'const BACKEND: String = "native"'):
        if declaration not in prefix.splitlines():
            raise ParityError(f"{gdscript}: missing explicit shadow declaration {declaration!r}")
    compare(native, read_json(payload, str(gdscript)), str(gdscript), "/NATIVE_FACTS")
    inspection = read_json(inspection_path.read_text(encoding="utf-8"), str(inspection_path))
    if not isinstance(inspection, dict) or "native" not in inspection:
        raise ParityError(f"{inspection_path}#/: missing native inspection facts")
    compare(native, inspection["native"], str(inspection_path), "/native")
    compare("shadow-only", inspection.get("authority"), str(inspection_path), "/authority")
    compare("native", inspection.get("backend"), str(inspection_path), "/backend")
    return {"gdscript_literal_facts_equal": True, "inspection_facts_equal": True,
            "godot_executed": False,
            "qualification": "The generated GDScript literal is compared as JSON-compatible metadata; no Godot parser or fallback physics execution."}


def run(command: list[str], root: Path, *, timeout: float = 60) -> tuple[str, float]:
    start = time.perf_counter()
    try:
        process = subprocess.run(command, cwd=root, text=True, encoding="utf-8", errors="strict",
                                 stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=timeout,
                                 check=False)
    except (OSError, UnicodeError, subprocess.TimeoutExpired) as error:
        raise ParityError(f"metadata command failed: {shlex.join(command)}: {error}") from error
    elapsed = time.perf_counter() - start
    if process.returncode:
        diagnostic = (process.stderr or process.stdout).strip()
        raise ParityError(f"metadata command exited {process.returncode}: {shlex.join(command)}\n{diagnostic}")
    return process.stdout, elapsed


def file_fact(path: Path, root: Path) -> dict:
    data = path.read_bytes()
    try:
        name = path.relative_to(root).as_posix()
    except ValueError:
        name = str(path)
    return {"path": name, "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()}


def _current_fallback_facts(root: Path, count: int) -> dict:
    """Inspect only authenticated current literals; retain the old lock parser.

    This deliberately recognizes the current bounded match expressions, not
    arbitrary GDScript. Source custody is checked before and after the caller.
    """
    cell = (root / "godot/scripts/cell_world.gd").read_text(encoding="utf-8")
    policy = (root / "godot/scripts/interaction_policy.gd").read_text(encoding="utf-8")
    palette = (root / "godot/scripts/material_appearance_lut.gd").read_text(encoding="utf-8")
    constants = dict((name, int(value)) for name, value in re.findall(
        r"^const ([A-Z][A-Z0-9_]*): int = ([0-9]+)\s*$", cell, re.M))
    identities = dict((name, int(value)) for name, value in re.findall(
        r"^const ([A-Z][A-Z0-9_]*): int = ([0-9]+)\s*$",
        cell.split("const FIRST_BUILDING_MATERIAL:", 1)[0], re.M)
        if name not in {"WORLD_WIDTH", "WORLD_HEIGHT", "LAST_BUILDING_MATERIAL",
                        "FIRST_RENAISSANCE_MATERIAL", "FIRST_LABORATORY_MATERIAL", "FIRST_MEGAFLORA_MATERIAL",
                        "FIRST_EXPANSION_MATERIAL"})
    if (count not in (167, 186, 198, 235, 238, 302, 310, 318, 329)
            or len(identities) != count - 1 or set(identities.values()) != set(range(count)) - {10}
            or constants.get("LAST_MATERIAL") != count - 1 or constants.get("LAST_BUILDING_MATERIAL") != 131
            or constants.get("FIRST_RENAISSANCE_MATERIAL") != 132 or constants.get("FIRST_LABORATORY_MATERIAL") != 161
            or constants.get("FIRST_MEGAFLORA_MATERIAL") != (167 if count >= 186 else None)
            or constants.get("FIRST_EXPANSION_MATERIAL") != (198 if count >= 235 else None)):
        raise ParityError("current fallback: identities must retain Invalid10 and exact append-only bounds")
    density = [0] * max(256, count)
    body = compatibility._function(cell, "_material_density")
    pending, default = None, False
    for line in body.splitlines():
        line = line.split("#", 1)[0].strip()
        if not line or line == "match material_id:":
            continue
        case = re.fullmatch(r"([A-Z][A-Z0-9_]*|_):(?:\s*return ([0-9]+))?", line)
        returned = re.fullmatch(r"return ([0-9]+)", line)
        if case and pending is None:
            pending = case[1]
            value = int(case[2]) if case[2] is not None else None
        elif returned and pending is not None:
            value = int(returned[1])
        else:
            raise ParityError("current fallback: unsupported density expression")
        if value is not None:
            if pending == "_":
                if value != 0:
                    raise ParityError("current fallback: density default changed")
                default = True
            elif pending in identities:
                density[identities[pending]] = value
            else:
                raise ParityError("current fallback: unknown density identity")
            pending = None
    if pending is not None or not default:
        raise ParityError("current fallback: incomplete density expression")
    support = re.fullmatch(r"\tmatch material:\n\t\t([0-9, ]+):\n\t\t\treturn true\n\t\t_:\n\t\t\treturn false",
                           compatibility._function(policy, "supports_load"))
    hard = re.fullmatch(
        r"\tif material_id >= LIMESTONE_BLOCK and material_id <= LAST_BUILDING_MATERIAL:\n\t\treturn true\n"
        r"\tmatch material_id:\n\t\t([A-Z_, ]+):\n\t\t\treturn true\n\t\t_:\n\t\t\treturn false",
        compatibility._function(cell, "_is_hard_surface_material"))
    if support is None or hard is None:
        raise ParityError("current fallback: unsupported capability expression")
    hard_names = [name.strip() for name in hard[1].split(",")]
    if any(name not in identities for name in hard_names):
        raise ParityError("current fallback: unknown hard-surface identity")
    hard_ids = sorted(set(range(identities["LIMESTONE_BLOCK"], constants["LAST_BUILDING_MATERIAL"] + 1)) |
                      {identities[name] for name in hard_names})
    granular = sorted(int(number.strip()) for number in support[1].split(","))
    rgba = re.search(r"const BASE_RGBA8: Array\[int\] = \[(.*?)\n\]", palette, re.S)
    if rgba is None:
        raise ParityError("current fallback: missing palette literals")
    colors = []
    for line in rgba[1].splitlines():
        code = line.split("#", 1)[0].strip()
        if not code:
            continue
        if not re.fullmatch(r"0x[0-9A-Fa-f]{8},", code):
            raise ParityError("current fallback: unsupported palette expression")
        colors.append(int(code[:-1], 16))
    if len(colors) != count:
        raise ParityError("current fallback: palette count differs from current identities")
    return {"identity_constants": dict(sorted(identities.items())), "base_rgba8": colors,
            "density_by_byte_id": density, "hard_surface_ids": hard_ids, "granular_support_ids": granular,
            "slush_density": density[identities["SLUSH"]]}


def _fallback(native: dict, lock: dict, root: Path = ROOT) -> dict:
    retained = lock["fallback_source_facts"]
    materials, capabilities = native["materials"], native["capabilities"]
    facts = _current_fallback_facts(root, len(materials))
    old_count = len(retained["base_rgba8"])
    for name in ("base_rgba8", "density_by_byte_id"):
        compare(retained[name][:old_count], facts[name][:old_count], "fallback/retained-" + name)
    for name in ("hard_surface_ids", "granular_support_ids"):
        compare(retained[name], [value for value in facts[name] if value < old_count], "fallback/retained-" + name)
    compare(retained["identity_constants"], {name: value for name, value in facts["identity_constants"].items()
            if value < old_count}, "fallback/retained-identity-constants")
    native_rgba = []
    for row in materials:
        r, g, b, a = row["rgba"]
        native_rgba.append((r << 24) | (g << 16) | (b << 8) | a)
    compare(native_rgba, facts["base_rgba8"], "fallback/source-palette")
    compare([row["id"] for row in capabilities if row["hard_surface"]],
            facts["hard_surface_ids"], "fallback/hard-surface")
    compare([row["id"] for row in capabilities if row["granular_support"]],
            facts["granular_support_ids"], "fallback/granular-support")
    compare(sorted(row["id"] for row in materials if row["valid"]),
            sorted(facts["identity_constants"].values()), "fallback/identity-id-set")
    native_slush = materials[21]
    compare("slush", native_slush["name"], "native/slush-name")
    compare(1080, native_slush["density"], "native/slush-density")
    compare(1100, facts["slush_density"], "fallback/slush-density")
    compare(1100, facts["density_by_byte_id"][21], "fallback/slush-density-byte-id")
    return {"source_qualified_only": True, "godot_executed": False,
            "retained_fallback_prefix_rows_equal": old_count,
            "palette_rgba8_rows_equal": len(native_rgba),
            "hard_surface_ids_equal": len(facts["hard_surface_ids"]),
            "granular_support_ids_equal": len(facts["granular_support_ids"]),
            "valid_identity_id_set_equal": len(facts["identity_constants"]),
            "retained_slush_density": {"native": native_slush["density"], "fallback": facts["slush_density"]},
            "other_fallback_density_equality_asserted": False}


def admitted_schema(protected: dict) -> int:
    """Select only from compatibility.check's authenticated source succession.

    Neither the authored document nor the generated candidate chooses its own
    expected schema. The native executable independently checks the matching
    descriptor cardinality from the authenticated native implementation.
    """
    successor = protected.get("identity_successor")
    if successor is None:
        return 3  # Preserve the retained no-successor admission boundary.
    if not isinstance(successor, dict):
        raise ParityError("authenticated native catalogue successor must be an object")
    schema = successor.get("to_schema")
    if type(schema) is not int or schema not in (3, 4, 5):
        raise ParityError("unsupported authenticated native catalogue schema")
    return schema


def check(root: Path = ROOT, *, source: Path | None = None, candidate: Path | None = None,
          cxx: str = "c++") -> dict:
    root = root.resolve()
    source = (source or root / SOURCE).resolve()
    candidate = (candidate or root / CANDIDATE).resolve()
    # Authenticate the protected bytes before compiling anything. Editing both
    # the lock and current sources cannot turn them into an accepted baseline.
    protected = compatibility.check(root)
    lock = compatibility.read_lock(root / compatibility.LOCK)
    authored = read_json(source.read_text(encoding="utf-8"), str(source))
    if not isinstance(authored, dict) or "native" not in authored:
        raise ParityError(f"{source}#/: expected an authored object with /native")
    schema = admitted_schema(protected)
    compare({"schema_id": "cybersand.material-catalogue.shadow", "schema_version": schema, "scope": "current-shadow"},
            {key: value for key, value in authored.items() if key != "native"}, str(source))
    if not candidate.is_file():
        raise ParityError(f"{candidate}: missing shadow header; run the compiler explicitly")
    gdscript = candidate.with_name("catalogue_shadow.gd")
    inspection = candidate.with_name("inspection.json")
    compiler = shlex.split(cxx)
    if not compiler:
        raise ParityError("--cxx requires a compiler executable")
    version, _ = run([*compiler, "--version"], root, timeout=10)
    version = version.strip()
    tool_sources = [file_fact(root / ORACLE, root), file_fact(Path(__file__).resolve(), root),
                    file_fact(root / "tools/material_catalogue/compatibility.py", root)]
    input_paths = [source, candidate, gdscript, inspection, root / compatibility.LOCK]
    inputs = [file_fact(path, root) for path in input_paths]
    measurements = {}
    with tempfile.TemporaryDirectory(prefix="cybersand-mat353-parity-") as directory:
        temporary = Path(directory)
        suffix = ".exe" if os.name == "nt" else ""
        native_executable = temporary / ("native-oracle" + suffix)
        candidate_executable = temporary / ("candidate-parity" + suffix)
        common = [*compiler, "-std=c++20", "-O2", "-Wall", "-Wextra", "-Werror", "-I", str(root / "native/include")]
        original_command = [*common, str(root / ORACLE), str(root / NATIVE_SOURCE), "-o", str(native_executable)]
        _, measurements["native_compile_seconds"] = run(original_command, root)
        # The header is actually compiled and interpreted; parsing its text or
        # comparing two Python representations alone would not establish this.
        # Include spelling is a preprocessor string, not shell code.
        include_path = candidate.as_posix()  # C++ accepts forward slashes on Windows.
        if any(character in include_path for character in ('"', '\\', '\n', '\r')):
            raise ParityError("candidate header path cannot contain quotes, backslashes, or newlines")
        include_macro = '-DCYBERSAND_MATERIAL_CANDIDATE_HEADER="' + include_path + '"'
        candidate_command = [*common, include_macro, str(root / ORACLE), str(root / NATIVE_SOURCE),
                             "-o", str(candidate_executable)]
        _, measurements["candidate_compile_seconds"] = run(candidate_command, root)
        original_output, measurements["native_snapshot_seconds"] = run([str(native_executable), "--snapshot"], root)
        original = read_json(original_output, "compiled original native snapshot")
        compare_authored(original, authored["native"], str(source))
        candidate_output, measurements["candidate_snapshot_seconds"] = run([str(candidate_executable), "--candidate-snapshot"], root)
        compiled_candidate = read_json(candidate_output, "compiled candidate snapshot")
        compare(original, compiled_candidate, str(candidate))
        parity_output, measurements["candidate_validation_seconds"] = run([str(candidate_executable), "--parity"], root)
        parity = read_json(parity_output, "compiled candidate parity")
        if not isinstance(parity, dict) or parity.get("status") != "PASS":
            raise ParityError("compiled candidate did not report PASS")
        fallback = _fallback(original, lock, root)
        mirrors = _shadow_mirrors(original, gdscript, inspection)
        measurements["native_executable_bytes"] = native_executable.stat().st_size
        measurements["candidate_executable_bytes"] = candidate_executable.stat().st_size

        def recipe(command: list[str]) -> list[str]:
            return [part.replace(str(temporary), "${BUILD_DIRECTORY}").replace(str(root), "${REPO_ROOT}")
                    .replace(root.as_posix(), "${REPO_ROOT}")
                    for part in command]

        commands = {"native_compile": recipe(original_command), "candidate_compile": recipe(candidate_command),
                    "native_snapshot": ["${BUILD_DIRECTORY}/native-oracle" + suffix, "--snapshot"],
                    "candidate_snapshot": ["${BUILD_DIRECTORY}/candidate-parity" + suffix, "--candidate-snapshot"],
                    "candidate_validation": ["${BUILD_DIRECTORY}/candidate-parity" + suffix, "--parity"]}
    for key, measured in measurements.items():
        if key.endswith("_seconds"):
            measurements[key] = round(measured, 6)
    # Close source custody after all probes, so concurrent source changes do
    # not silently receive a PASS under hashes taken at a different instant.
    compare(protected, compatibility.check(root), "post-check protected source identity")
    compare(tool_sources, [file_fact(root / ORACLE, root), file_fact(Path(__file__).resolve(), root),
                           file_fact(root / "tools/material_catalogue/compatibility.py", root)], "post-check tools")
    compare(inputs, [file_fact(path, root) for path in input_paths], "post-check inputs")
    counts = {"material_slots": len(original["materials"]), "descriptor_fields_per_slot": 15,
              "valid_ids": sum(row["valid"] for row in original["materials"]),
              "hard_surface_ids": sum(row["hard_surface"] for row in original["capabilities"]),
              "granular_support_ids": sum(row["granular_support"] for row in original["capabilities"]),
              "pair_rules": len(original["interactions"]["pairs"]),
              "specialized_mechanisms": len(original["interactions"]["specialized"]),
              "semantic_families": len(original["interactions"]["families"]),
              "memberships": len(original["interactions"]["memberships"]),
              "coverage_records": len(original["interactions"]["coverage"]),
              "tuning_passes": len(original["interactions"]["tuning_passes"])}
    return {"schema_id": "cybersand.material-catalogue.native-parity", "schema_version": 1,
            "status": "PASS", "scope": "Native parity for shadow metadata and authenticated constant consumers; no World execution",
            "source_commit": compatibility.BASELINE, "protected_sources": protected,
            "source_locks": lock["source_locks"], "tool_sources": tool_sources, "inputs": inputs,
            "compiler_version": version, "commands": commands,
            "snapshot_sha256": hashlib.sha256(original_output.encode("utf-8")).hexdigest(),
            "metadata": counts, "native_authored_compiled_shadow_facts_equal": True,
            "compiled_queries": parity, "fallback": fallback, "generated_mirrors": mirrors,
            "measured_tool_costs": measurements,
            "cost_qualification": "One local standalone metadata compile/probe run; not a simulation or performance benchmark. Timings vary by host and load.",
            "world_executed": False, "physics_qualification": False, "godot_executed": False,
            "production_cutover": protected["production_cutover"]}


def _report_output(path: Path, root: Path, *, source: Path | None = None,
                   candidate: Path | None = None) -> Path:
    """Refuse output/input aliases before any probe, including external inputs.

    Resolve both sides: a selected input may itself be a symlink, and a report
    can reach it through a file or parent-directory alias. Existing hard links
    are refused too. The fixed source paths do not depend on a mutable lock's
    claims about what is protected.
    """
    try:
        root = root.resolve()
        destination = path.resolve()
        selected_source = (source or root / SOURCE).resolve()
        selected_candidate = (candidate or root / CANDIDATE).resolve()
        repositories = {root, ROOT.resolve()}
        protected = {
            selected_source, selected_candidate,
            *(selected_candidate.with_name(name) for name in (
                "catalogue_shadow.gd", "inspection.json", "manifest.json")),
            Path(__file__).resolve(), Path(compatibility.__file__).resolve(),
            Path(__file__).with_name("compiler.py").resolve(),
        }
        for repository in repositories:
            protected.update((repository / relative).resolve() for relative in (
                SOURCE, CANDIDATE, compatibility.LOCK, ORACLE,
                Path("tools/material_catalogue/check_native_parity.py"),
                Path("tools/material_catalogue/compatibility.py"),
                Path("tools/material_catalogue/compiler.py"),
                *map(Path, compatibility.MEGAFLORA_SOURCE_ROLES),
                *map(Path, compatibility.NATIVE_CAPABILITY_INPUTS),
            ))
            protected.update((repository / CANDIDATE).with_name(name).resolve() for name in (
                "catalogue_shadow.gd", "inspection.json", "manifest.json"))
        for input_path in sorted(protected):
            if destination == input_path or (
                destination.exists() and input_path.exists() and destination.samefile(input_path)
            ):
                raise ParityError(f"--output aliases an input or protected source: {input_path}")
    except RuntimeError as error:
        raise ParityError(f"--output or input path cannot be resolved: {error}") from error

    # Resolve before applying the repository fence, so a link inside build/
    # cannot redirect a report into a source directory. The tooling checkout
    # remains protected when --root selects a different source checkout.
    for repository in repositories:
        if destination.is_relative_to(repository) and not destination.is_relative_to(repository / "build"):
            raise ParityError("--output inside the repository must be beneath build/; refusing a source overwrite")
    if path.suffix != ".json" or destination.suffix != ".json":
        raise ParityError("--output must name a .json report")
    if destination.exists() and not destination.is_file():
        raise ParityError("--output must name a regular report file, not a directory")
    return destination


def _write_report(path: Path, text: str, root: Path, *, source: Path | None = None,
                  candidate: Path | None = None) -> None:
    # Recheck immediately before publication as well as before check(). A
    # directory or file alias created while a probe ran must not evade custody.
    path = _report_output(path, root, source=source, candidate=candidate)
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, name = tempfile.mkstemp(prefix=".native-parity-", suffix=".tmp", dir=path.parent)
    temporary = Path(name)
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as stream:
            stream.write(text)
        os.replace(temporary, path)
    finally:
        temporary.unlink(missing_ok=True)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT, help="source root to authenticate and inspect")
    parser.add_argument("--source", type=Path, help="authored JSON to compare (default: repository catalogue)")
    parser.add_argument("--candidate", type=Path, help="compiled shadow header to compare (default: generated catalogue.shadow.hpp)")
    parser.add_argument("--cxx", default=os.environ.get("CXX", "c++"), help="C++20 compiler command (no shell execution)")
    parser.add_argument("--output", type=Path, help="optional JSON report; use build/ for repository-local output")
    args = parser.parse_args(argv)
    try:
        output = (_report_output(args.output, args.root, source=args.source, candidate=args.candidate)
                  if args.output else None)
        report = check(args.root, source=args.source, candidate=args.candidate, cxx=args.cxx)
        text = json.dumps(report, sort_keys=True, ensure_ascii=True, indent=2, allow_nan=False) + "\n"
        if output is not None:
            _write_report(output, text, args.root, source=args.source, candidate=args.candidate)
        print(text, end="")
    except (ParityError, compatibility.CompatibilityError, OSError, UnicodeError) as error:
        print(f"native parity: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
