"""Supply all immutable original M5 inputs to the broad regression consumers.

Each original lane is 405 independent engine processes. Its historical reducer
retains experimental refusals and scientific failures without turning complete
apparatus execution into matched-representation or M5 production acceptance.
"""
from __future__ import annotations

from dataclasses import replace
from functools import lru_cache
import hashlib
import importlib
import json
from pathlib import Path
import re
import sys

from ci_json import loads_json

ROOT = Path(__file__).resolve().parents[2]
STEMS = {lane: "test_object_shard_original_exact_" + lane
         for lane in ("full", "compact", "debris")}
MARKERS = {"full": "M5_ORIGINAL_POPULATION_RESULT ",
           "compact": "M5_ORIGINAL_COMPACT_RESULT ",
           "debris": "M5_ORIGINAL_DEBRIS_RESULT "}
PATTERN = re.compile(r"test_object_shard_original_exact_(full|compact|debris)_case(\d{4})\Z")
POPULATION = 405
# Original independent-process wrappers give every original case 240 seconds.
CASE_SECONDS = 240
INPUT_VARIABLE = "CYBERSAND_M5_ORIGINAL_INPUT"
INPUT_SCOPES = ("tools/ci/m5_original_context.py",
                "tools/objectshard_m5/representation_transitions/fixtures.py",
                "tools/objectshard_m5/synthesis_qualification",
                "tools/preflight/objectshard_original_population.py")


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":")).encode()


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def require(ok, message):
    if not ok:
        raise ValueError(message)


def module(root, name):
    directory = root / "tools/objectshard_m5/synthesis_qualification"
    if str(directory) not in sys.path:
        sys.path.insert(0, str(directory))
    result = importlib.import_module(name)
    require(Path(result.__file__).resolve() == directory / (name + ".py"),
            "Foreign M5 original input/reduction module")
    return result


@lru_cache(maxsize=4)
def population(root=ROOT):
    root = Path(root).resolve()
    rows = module(root, "original_initial_precommit").fixtures()
    require(len(rows) == POPULATION and len({f["case_id"] for f, _ in rows}) == POPULATION,
            "Original M5 denominator or unique identities changed")
    return tuple(rows)


def route(name):
    match = PATTERN.fullmatch(name)
    if match is None:
        return None
    ordinal = int(match[2])
    return (match[1], ordinal - 1) if 1 <= ordinal <= POPULATION else None


def registered(name):
    return route(name) is not None


def expand_cases(cases, root=ROOT):
    if not any(case.name in STEMS.values() for case in cases):
        return cases
    rows = population(root)
    expanded = []
    for case in cases:
        if case.name not in STEMS.values():
            expanded.append(case)
            continue
        # No changed fixture parameters, shortened trajectory, or combined
        # engine lifetime: every identity remains an independent Case.
        for index, _ in enumerate(rows, 1):
            expanded.append(replace(case, name=f"{case.name}_case{index:04d}",
                                    flags=case.flags + ("--", "--rapier-production-owned"),
                                    timeout=CASE_SECONDS))
    return expanded


def begin(name, env, output, root=ROOT):
    root = Path(root).resolve()
    selected = route(name)
    require(selected is not None, "Unknown M5 original route")
    lane, index = selected
    fixture, digest = population(root)[index]
    require(hashlib.sha256(canonical(fixture)).hexdigest() == digest,
            "Original M5 input mutated after registration")
    path = (Path(output) / (name + "-artifacts") / "original-input.json").resolve()
    path.parent.mkdir(parents=True, exist_ok=True)
    require(not path.exists(), "Original M5 input evidence already exists")
    payload = canonical({**fixture, "fixture_sha256": digest})
    path.write_bytes(payload)
    env[INPUT_VARIABLE] = str(path)
    before = {"lane": lane, "ordinal": index + 1, "denominator": POPULATION,
              "case_id": fixture["case_id"], "fixture_sha256": digest,
              "execution_input_sha256": hashlib.sha256(payload).hexdigest(),
              "input_path": str(path), "native_intervals": fixture["native_intervals"],
              "segments_per_interval": fixture["segments_per_interval"],
              "script_sha256": sha(root / "godot/tests" / (STEMS[lane] + ".gd")),
              "fixture_generator_sha256": sha(root / INPUT_SCOPES[1])}
    (path.parent / "context.json").write_text(json.dumps(before, indent=2, sort_keys=True) + "\n")
    return before


def reduce_terminal(name, terminal, root=ROOT):
    root = Path(root).resolve()
    lane, index = route(name)
    fixture, digest = population(root)[index]
    require(isinstance(terminal, dict) and type(terminal.get("checks")) is int
            and terminal["checks"] > 0 and terminal.get("failures") == [],
            "Original M5 engine checks failed or were omitted")
    record = terminal.get("record", {})
    representation = "native_debris" if lane == "debris" else lane
    require(record.get("case_id") == fixture["case_id"]
            and record.get("fixture_sha256") == digest
            and record.get("representation") == representation,
            "Original M5 terminal source/fixture identity mismatch")
    reducer = module(root, "original_initial_" + lane + "_engine")
    if lane == "full":
        reduced = reducer.reduce_full(record, fixture, digest)
    elif lane == "compact":
        reduced = reducer.reduce_compact(terminal, fixture, digest)
    else:
        # Preserve the original residual law selected by the unmodified raw
        # script. The distinct ballistic experiment is not silently substituted.
        reduced = reducer.reduce_debris(terminal, fixture, digest, False)
    return reduced


def capture(name, process, output, root, before):
    lane, index = route(name)
    fixture, digest = population(Path(root).resolve())[index]
    require(before["case_id"] == fixture["case_id"] and before["fixture_sha256"] == digest,
            "Original M5 process context changed")
    require(sha(before["input_path"]) == before["execution_input_sha256"],
            "Original M5 execution input changed")
    require(sha(Path(root) / "godot/tests" / (STEMS[lane] + ".gd")) == before["script_sha256"]
            and sha(Path(root) / INPUT_SCOPES[1]) == before["fixture_generator_sha256"],
            "Original M5 execution source changed")
    require(type(process.get("returncode")) is int and process["returncode"] == 0
            and process.get("natural_completion") is True and not process.get("skip_messages"),
            "Original M5 process did not complete normally")
    log = Path(output) / process["log"]
    require(sha(log) == process["log_sha256"], "Original M5 raw log changed")
    marker = MARKERS[lane]
    records = []
    with log.open(encoding="utf-8", errors="strict") as stream:
        for line in stream:
            if line.startswith(marker):
                records.append(loads_json(line[len(marker):]))
    require(len(records) == 1, "Original M5 terminal must be unique")
    reduced = reduce_terminal(name, records[0], root)
    evidence = {**before, "apparatus_complete": True,
                "population_scope": "IMMUTABLE_ORIGINAL_405",
                "exact_original_matched_execution": "NOT_RUN",
                "scientific_reduction": reduced,
                "scope": "Original per-lane evidence, not representation equivalence or M5 admission"}
    (Path(before["input_path"]).parent / "reduction.json").write_text(
        json.dumps(evidence, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return evidence
