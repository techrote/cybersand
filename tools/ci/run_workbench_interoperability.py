#!/usr/bin/env python3
"""Run desktop Workbench routes serially against an already prepared Godot project.

Use --list for case names. A source revision labels the selected project. It
does not certify the build provenance of its two measured runtime libraries.
"""
from __future__ import annotations

import argparse
from dataclasses import dataclass
from datetime import datetime, timezone
import hashlib
import json
import math
import os
from pathlib import Path
import re
import signal
import subprocess
import sys
import time


@dataclass(frozen=True)
class Case:
    phase: int
    marker: str = "WB_LIFETIME"
    script: str = ""
    args: tuple[str, ...] = ()
    captures: tuple[str, ...] = ()
    graphical_args: tuple[str, ...] = ()



MECHANICS = "CUMULATIVE_MECHANICAL_WORKBENCH"
ADOPTION = "WORKBENCH_GENERATION_ADOPTION:"
GOAL = "WORKBENCH_GOAL_RESULT"
TRAVEL = "pixeltanks/test_travel_kit"
AVIARY = "WB_AVIARY"
TRACK_REFUSAL = "WORKBENCH_TRACK_REFUSAL"
WIDEWORLD = "WIDEWORLD_RESULT"
LOCKS = "WB_WIDEWORLD_LOCKS"
# One clean profile per source case. A reader gets its own process and log
# directory but needs the source profile and a successful write receipt.
REOPEN = {"fieldwork-reopen": "fieldwork", "patterns-reopen": "patterns", "playtest-pair-reopen": "playtest-pair", "author-pair-reopen": "author-pair", "mixed-reopen": "mixed-document", "aviary-reopen": "aviary"}
OWNERSHIP = {
    "generation-adoption": Case(3, ADOPTION),
    "step-recovery": Case(3, captures=("step-restored",)),
    "step-recovery-owned": Case(3, script="test_workbench_step_recovery", args=("--rapier-production-owned",),
                                captures=("step-refused", "step-restored")),
    "mechanical-cancel": Case(3, captures=("cancel-step",)),
    "mechanical-publication": Case(3, MECHANICS, captures=("publication-accepted", "publication-held",
                                                          "publication-restored")),
}
CASES = {
    "session-lifetime": Case(3),
    "mixed-inlet": Case(3, "MIXED_INLET_RESULT"),
    "mechanical-support": Case(3, MECHANICS),
    "mechanical-shared": Case(3, MECHANICS),
    "mechanical-shared-exit": Case(3, MECHANICS),
    "mechanical-shared-retirement": Case(3, MECHANICS),
    "mechanical-wet": Case(3, "WB_MECHANICAL_WET"),
    "transfer-quay": Case(3),
    "quay-overload": Case(3, script="test_workbench_transfer_quay", args=("--overload",)),
    **OWNERSHIP,
    "instance-pilot": Case(4, args=("--pilot-by-instance",), captures=("twin-pilots", "observer")),
    "model-pilot": Case(4, script="test_workbench_instance_pilot", captures=("model-pilot",)),
    "pilot-experiment": Case(4, args=("--pilot-by-instance",)),
    "pilot-custody": Case(4, script="test_workbench_track_tools", args=("--pilot-by-instance", "--pilot-custody"),
                          captures=("raised", "deposited")),
    "tracked-terrain": Case(4, "WORKBENCH_TRACKED_TERRAIN"),
    "track-course": Case(4),
    "track-fleet": Case(4, args=("--drive",)),
    "fleet-trial": Case(4, script="test_workbench_track_fleet", args=("--drive", "--trial")),
    "track-recovery": Case(4),
    "track-tools": Case(4),
    "track-refusal": Case(4, TRACK_REFUSAL),
    "pause-transfer": Case(4, script="test_workbench_track_tools", args=("--pause-transfer",)),
    "tracks-sand": Case(4),
    "tracks-water": Case(4),
    "travel-kit": Case(4, "TRACK_CHECK", TRAVEL),
    "travel-trial": Case(4, "TRACK_CHECK", TRAVEL),
    "tracked": Case(5, "WB_TRACKED"),
    "structure-authoring": Case(5, MECHANICS),
    "mixed-document": Case(5),
    "author-pair": Case(5, args=("--pilot-by-instance",)),
    "author-pair-reopen": Case(5, script="test_workbench_author_pair", args=("--pilot-by-instance", "--reopen"),
                               captures=("author-pair-reopened",)),
    "tuning-targets": Case(5, args=("--pilot-by-instance",)),
    "scene-composer": Case(5, args=("--pilot-by-instance",),
                           captures=("scene-library", "scene-placement", "scene-small", "scene-kit")),
    "mixed-reopen": Case(5, script="test_workbench_mixed_document", args=("--reopen",)),
    "mixed-yard": Case(6),
    "air-deck": Case(6),
    "ferry": Case(6),
    "lift-dock": Case(6),
    "breach": Case(6, MECHANICS),
    "drive-breach": Case(6, MECHANICS, script="test_workbench_breach", args=("--from-drive",)),
    "lockflight": Case(6, MECHANICS, args=("--pilot-by-instance","--desk","--compose","--drive","--panorama","--playbook"), captures=("loaded","plan","opening","wet","east","crossing","airborne","restored")),
    "lockflight-intact": Case(6, MECHANICS, script="test_workbench_lockflight", args=("--pilot-by-instance","--desk","--compose","--drive","--intact"), captures=("loaded","plan","opening","wet","east","crossing","airborne")),

    "tideworks": Case(6, args=("--pilot-by-instance",), captures=("west-carry", "east-lift", "east-deck", "tideworks")),
    "harbour-tow": Case(6, args=("--pilot-by-instance",), captures=("salvage", "under-tow")),


    "goal": Case(7, GOAL),
    "route-codec": Case(7, "WB_ROUTE_CODEC"),
    "dispatch": Case(7, args=("--pilot-by-instance",), captures=("on-deck", "delivery", "night-shift")),
    "airmail": Case(7, script="test_workbench_dispatch", args=("--pilot-by-instance", "--airmail"), captures=("on-deck", "delivery")),
    "lifeline": Case(7, script="test_workbench_dispatch", args=("--pilot-by-instance", "--lifeline"), captures=("rescue",)),

    "course-authoring": Case(7, GOAL),
    "course-studio": Case(7, args=("--pilot-by-instance",), captures=("order-book", "draw-on-map")),

    "route": Case(7),
    "relay": Case(7),
    "relay-miss": Case(7, script="test_workbench_relay", args=("--miss",)),
    "pace-stock": Case(8, "WB_MIX_PACING", "test_workbench_mix_pacing", ("--stock",)),
    "pace-shared": Case(8, "WB_MIX_PACING", "test_workbench_mix_pacing", ("--shared",)),
    "measure-shared": Case(8, "WB_MIX_PACING", "test_workbench_mix_pacing", ("--shared", "--measure")),

    "playtest-pair": Case(8, args=("--pilot-by-instance",), captures=("custom-airmail",)),
    "playtest-pair-reopen": Case(8, script="test_workbench_playtest_pair",
                                 args=("--pilot-by-instance", "--reopen"), captures=("custom-delivery",)),
    "run-desk": Case(8, args=("--pilot-by-instance",), captures=("running", "compare")),
    **{f"harbour-{arm}": Case(8, script="test_workbench_harbour_pace", args=("--pilot-by-instance", f"--arm={arm}"))
       for arm in ("plain", "scene", "drive", "record")},

    "sim-window": Case(8, "WB_SIM_WINDOW"),
    "scope-whole": Case(8, "WB_SCOPE_DRIVE", "test_workbench_scope_drive", ("--whole",)),
    "scope-tiles": Case(8, "WB_SCOPE_DRIVE", "test_workbench_scope_drive", ("--tiles",)),
    "frontier-writer": Case(8, "WB_FRONTIER_WRITER"),
    "frontier-format": Case(8, "WB_FRONTIER_FORMAT"),

    "frontier-landscape": Case(8, "WB_FRONTIER_LANDSCAPE"),
    **{f"frontier-{arm}": Case(8, "WB_FRONTIER", "test_workbench_frontier", (f"--frontier={arm}",))
       for arm in ("procedural", "tiles", "canvas", "whole")},
    "control-index": Case(9),
    "playbook": Case(9, args=("--pilot-by-instance","--desk","--compose","--playbook","--panorama"), captures=("maps","flight","harbour")),
    "desk": Case(9, args=("--pilot-by-instance",), captures=("desk", "paint", "small", "course", "find")),

    "studio": Case(9, "STUDIO_RESULT"),
    "studio-rulers": Case(9, "STUDIO_RESULT"),
    "maintenance-input": Case(9, "WB_INPUT_ERGONOMICS"),
    "maintenance-commands": Case(9, "WB_COMMANDS"),
    "maintenance-professional": Case(9, "WB_WORKSPACE"),
    "layer-stamp": Case(10, "STUDIO_RESULT"),
    "art-inspector": Case(10, "WB_ART_INSPECTOR"),
    "test-play": Case(10, "STUDIO_RESULT", graphical_args=("--visible-return-test",)),
    "transparent-paste": Case(10, "PAINT_EDITOR_WORKBENCH", "test_paint_transparent_paste"),
    "material-study": Case(10),
    "copperlight": Case(10, script="test_workbench_dispatch", args=("--pilot-by-instance","--copperlight"), captures=("copperlight","play-only","delivery")),
    "skyletter": Case(10, script="test_workbench_dispatch", args=("--pilot-by-instance","--skyletter"), captures=("copperlight","play-only","delivery")),

    "patterns": Case(10, args=("--pilot-by-instance",), captures=("before","preview","placed","batch","exchange")),
    "patterns-reopen": Case(10, script="test_workbench_patterns", args=("--pilot-by-instance","--reopen"), captures=("reopened",)),
    "aviary": Case(10, AVIARY),
    "aviary-reopen": Case(10, AVIARY, "test_workbench_aviary", ("--reopen",)),
    "wideworld": Case(12, WIDEWORLD),
    "wideworld-tiles": Case(12, WIDEWORLD, "test_workbench_wideworld", ("--wideworld-buffered",)),
    "wideworld-locks": Case(12, LOCKS),
    "fieldwork": Case(12, args=("--pilot-by-instance","--panorama","--desk"), captures=("trial","designer")),
    "fieldwork-reopen": Case(12, script="test_workbench_fieldwork", args=("--pilot-by-instance","--panorama","--desk","--reopen"), captures=("stars",)),
    "meridian": Case(12, args=("--pilot-by-instance","--panorama","--signal-tight","--desk"), captures=("coast-0","coast-7","field-3","field-5")),

}
GROUPS = {
    "all": list(CASES),
    "ownership": list(OWNERSHIP),
    "quick": ["session-lifetime", "tracked-terrain", "mixed-document", "ferry", "route-codec"],
    "saves": ["mixed-inlet", "tracked", "mixed-document", "mixed-reopen", "goal", "route-codec", "course-authoring",
              "aviary", "aviary-reopen"],
    "controls": ["session-lifetime", "track-course", "track-fleet", "fleet-trial", "track-recovery",
                 "track-tools", "track-refusal", "pause-transfer", "tracks-water", "air-deck", "ferry", "lift-dock",
                 "route", "relay"],
    "scope": ["mechanical-shared", "mechanical-shared-exit", "mechanical-shared-retirement", "quay-overload",
              "pause-transfer", "mixed-document", "structure-authoring", "route-codec", "route", "relay-miss"],
    "mixed": ["mixed-inlet", "transfer-quay", "mixed-document", "mixed-yard", "air-deck",
              "ferry", "lift-dock", "breach", "route", "relay", "relay-miss"],
    "lock-gates": ["playbook", "lockflight", "lockflight-intact"],
    "pace": ["pace-stock", "pace-shared"],
    "playtest": ["dispatch", "airmail", "lifeline", "course-studio", "playtest-pair", "playtest-pair-reopen",
                 "run-desk", "test-play"],
    "harbour-pace": ["harbour-plain", "harbour-scene", "harbour-drive", "harbour-record"],

    "window": ["sim-window", "scope-whole", "scope-tiles"],
    "streaming": [name for name in CASES if name.startswith("frontier-")],

    **{f"phase{i}": [key for key, case in CASES.items() if case.phase == i]
       for i in sorted({case.phase for case in CASES.values()})},
}
# The capacity test also exercises the original authored-save route.
GROUPS["phase4"].append("tracked")
GROUPS["authoring"] = GROUPS["phase10"]
GROUPS["showcase"] = GROUPS["phase12"]


def select(names):
    wanted = set()
    for name in names:
        for key in name.split(","):
            if key not in CASES and key not in GROUPS:
                raise ValueError(f"unknown case or group {key!r}")
            wanted.update(GROUPS.get(key, [key]))
    for reader, writer in REOPEN.items():
        if reader in wanted or writer in wanted:
            wanted.update((reader, writer))
    return [key for key in CASES if key in wanted]


def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def libraries(project):
    if sys.platform == "win32":
        names = ("cybersand_native.windows.x86_64.dll", "libgodot_rapier.windows.x86_64-pc-windows-msvc.dll")
        signature = b"MZ"
    elif sys.platform.startswith("linux"):
        names = ("libcybersand_native.linux.x86_64.so", "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")
        signature = b"\x7fELF"
    else:
        raise ValueError("Requires a Windows or Linux desktop build")
    result = {}
    for addon, name in zip(("cybersand_native", "godot-rapier2d"), names):
        path = project / "addons" / addon / "bin" / name
        with path.open("rb") as stream:
            if stream.read(len(signature)) != signature:
                raise ValueError(f"Missing binary or unresolved LFS pointer at {path}")
        result[addon] = {"file": str(path), "sha256": digest(path)}
    return result


def environment(profile, folder, revision, name):
    env = {k: v for k, v in os.environ.items() if not k.startswith("CYBERSAND_") or k == "CYBERSAND_CI_WATCHDOG_SCALE"}
    if name == "transparent-paste":
        for key in ("PAINT_REOPEN", "PAINT_STARTUP_OUTPUT", "PAINT_OPERATION_OUTPUT", "PAINT_CAPTURE_DIR"):
            env.pop(key, None)
    for key in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "TMP", "TEMP", "TMPDIR"):
        directory = profile / key.lower()
        directory.mkdir(parents=True, exist_ok=True)
        env[key] = str(directory)
    env.update(CYBERSAND_PIXELBOATS_OUTPUT=str(folder), CYBERSAND_CUMULATIVE_CAPTURE=str(folder),
               CYBERSAND_SOURCE_REVISION=revision, CYBERSAND_TRACK_TRIAL=str(int(name == "travel-trial")))
    return env


def launch(command, project, folder, env, timeout):
    with (folder / "session.log").open("xb") as out, (folder / "errors.log").open("xb") as err:
        if sys.platform == "win32" and Path(command[0]).name.lower().endswith(".console.exe"):
            # This editor wrapper creates a child. Keep it in an owned Job.
            from godot_case_process import WindowsCaseProcess
            job = WindowsCaseProcess()
            try:
                return job.launch(command, project, stdout=out, stderr=err, env=env).wait(timeout)
            finally:
                cleanup = job.retire()
                if not cleanup["retired"] or cleanup["parent_left_live_descendants"]:
                    raise RuntimeError("Godot child retirement failed")
        with subprocess.Popen(command, cwd=project, stdout=out, stderr=err, env=env,
                              start_new_session=os.name == "posix") as process:
            try:
                return process.wait(timeout)
            except BaseException:
                if os.name == "posix":
                    try:
                        os.killpg(process.pid, signal.SIGKILL)
                    except ProcessLookupError:
                        pass
                else:
                    process.kill()
                raise


def unique(pairs):
    record = dict(pairs)
    if len(record) != len(pairs):
        raise ValueError("duplicate JSON key")
    return record


ANSI = re.compile(rb"\x1b\[[0-9;]*m")
DIAGNOSTIC = re.compile(
    rb"\b(?:(?P<script>SCRIPT ERROR\b|(?:Parse|Compile) Error:|Failed to load script|Invalid (?:call|access)\b)"
    rb"|(?P<engine>ERROR:|Failed loading resource:)|(?P<fatal>FATAL:|Program crashed|Segmentation fault))", re.I)


def parse_generations(payload, trace):
    match = re.fullmatch(rb"([1-9][0-9]{0,8}) checks, 0 failures", payload)
    if not match or not trace:
        raise ValueError("failed adoption or missing generation trace")
    try:
        row = json.loads(trace, object_pairs_hook=unique)
    except (ValueError, RecursionError) as exc:
        raise ValueError("invalid generation trace") from exc
    # Each packet reports [snapshot serial, physics generation, render generation].
    if not isinstance(row, dict) or type(row.get("installed")) is not int:
        raise ValueError("missing installed generation")
    generations = [row["installed"]]
    for label in ("withheld", "competing"):
        packet = row.get(label)
        if not isinstance(packet, list) or len(packet) != 3 or any(type(n) is not int for n in packet):
            raise ValueError("invalid generation packet")
        if packet[1] <= generations[-1]:
            raise ValueError("unordered physics generations")
        generations.append(packet[1])
    return {"checks": int(match[1]), "physics_generations": generations}


def parse_result(folder, marker, native, revision, name="", graphical=False):
    # Leave raw process output on disk. Do not echo engine errors, render
    # arbitrary log content, or permit a last matching line to hide a failure.
    prefix = marker.encode() + b" "
    payload = None
    trace = None
    for filename in ("session.log", "errors.log"):
        with (folder / filename).open("rb") as log:
            if os.fstat(log.fileno()).st_size > 64 * 1024 * 1024:
                raise ValueError("process log exceeds 64 MiB")
            for number, line in enumerate(log, 1):
                if b"\x1b" in line:
                    line = ANSI.sub(b"", line)
                fault = DIAGNOSTIC.search(line)
                if fault:
                    raise ValueError(f"{fault.lastgroup} diagnostic in {filename} line {number}")
                if marker == ADOPTION and line.startswith(b"WORKBENCH_GENERATIONS "):
                    if trace is not None or filename != "session.log" or payload is not None:
                        raise ValueError("duplicate or misplaced generation trace")
                    trace = line.removeprefix(b"WORKBENCH_GENERATIONS ").strip()
                if line.startswith(prefix):
                    if payload is not None or filename != "session.log":
                        raise ValueError("duplicate or misplaced footer")
                    payload = line[len(prefix):].strip()
    if not payload:
        raise ValueError("missing result footer")
    if marker == ADOPTION:
        return parse_generations(payload, trace)
    if marker == "TRACK_CHECK":
        match = re.fullmatch(rb"([1-9][0-9]{0,8}) failures 0", payload)
        if not match:
            raise ValueError("failed travel controls")
        return {"checks": int(match[1])}
    try:
        row = json.loads(payload, object_pairs_hook=unique)
    except (ValueError, RecursionError) as exc:
        raise ValueError("invalid JSON footer") from exc
    if marker in ("WB_WORKSPACE", TRACK_REFUSAL):
        if not isinstance(row, dict) or type(row.get("failures")) is not int or row["failures"] != 0:
            raise ValueError("invalid failure count")
        if marker == "WB_WORKSPACE" and row.get("errors") != []:
            raise ValueError("invalid workspace verdict")
        if marker == TRACK_REFUSAL and (row.get("reason") != "tracked_surface_unavailable"
                                      or row.get("stale") != "owner_or_response"
                                      or row.get("generic") != "native_refusal"):
            raise ValueError("incorrect tracked refusal control")
        row["failures"] = []
    if (not isinstance(row, dict) or type(row.get("checks")) is not int or row["checks"] <= 0
            or row.get("failures") != [] or row.get("ok", True) is not True or row.get("passed", True) is not True):
        raise ValueError("missing checks or failed assertions")
    pinned = ("WB_LIFETIME", "WB_MIX_PACING", "WB_SIM_WINDOW", "WB_SCOPE_DRIVE", "WB_FRONTIER", AVIARY, LOCKS)
    if marker in (*pinned, GOAL, "WB_TRACKED") and row.get("native") != native:
        raise ValueError("native hash differs or missing")
    if marker == MECHANICS and (row.get("native_sha256") != native or row.get("ok") is not True):
        raise ValueError("mechanics native hash differs or missing")
    if marker in pinned and row.get("revision") != revision:
        raise ValueError("source label differs or missing")
    if marker in ("MIXED_INLET_RESULT", GOAL, "WB_MIX_PACING", AVIARY, LOCKS, TRACK_REFUSAL) and row.get("passed") is not True:
        raise ValueError("missing completion flag")
    result = {"checks": row["checks"]}
    if name in ("step-recovery", "step-recovery-owned", "mechanical-cancel"):
        labels = ["neutral before W", "powered", "confirmation", "still held", "released", "fresh press", "stepped"]
        if name != "mechanical-cancel":
            owned = name == "step-recovery-owned"
            if row.get("owned") is not owned or row.get("headless") is not (not graphical):
                raise ValueError("incorrect Step owner or display mode")
            faults = (["integration", "actor"] if owned else []) + ["response", "publication", "dispatch"]
            labels = ["original"] + [label for fault in faults for label in (fault, "restored after " + fault)]
        receipts = row.get("receipts")
        if (not isinstance(receipts, list) or not all(isinstance(item, dict) for item in receipts)
                or [item.get("label") for item in receipts] != labels):
            raise ValueError("missing or out-of-order ownership receipts")
        result["stages"] = labels
    if name == "mechanical-publication":
        records = row.get("records")
        if not isinstance(records, list) or len(records) != 1 or not isinstance(records[0], dict):
            raise ValueError("missing publication hold")
        for when in ("before", "after"):
            point = records[0].get(when)
            keys = ("raw", "published", "visible", "accepted", "ack")
            if not isinstance(point, dict) or any(type(point.get(k)) is not int for k in keys):
                raise ValueError("invalid publication counters")
            result[when] = {k: point[k] for k in keys}
        if result["after"] != {**result["before"], "raw": result["before"]["raw"] + 1}:
            raise ValueError("refused turn did not preserve the accepted frontier")
    if marker == WIDEWORLD:
        if row.get("buffered") is not (name == "wideworld-tiles"):
            raise ValueError("incorrect Wideworld simulation area")
        result["buffered"] = row["buffered"]
    if marker == "WB_ART_INSPECTOR" and (type(row.get("http_requests")) is not int or row["http_requests"] != 0):
        raise ValueError("missing or nonzero provider request count")
    if marker == "PAINT_EDITOR_WORKBENCH" and row.get("reopen") != "":
        raise ValueError("transparent paste did not run the author route")
    if name in ("instance-pilot", "model-pilot", "pilot-custody", "pilot-experiment"):
        receipts = row.get("receipts")
        if not isinstance(receipts, list) or not all(isinstance(r, dict) for r in receipts):
            raise ValueError("missing pilot receipts")
        if name == "model-pilot":
            if (len(receipts) != 1 or receipts[0].get("role") != "catalogue"
                    or receipts[0].get("pilot") != 2 or receipts[0].get("entries", 0) <= 5):
                raise ValueError("missing first matching model control")
        elif name == "instance-pilot":
            if (not receipts or receipts[-1].get("role") != "installed" or receipts[-1].get("observer") != 0
                    or not any(r.get("first_commands", 0) > 0 and r.get("second_commands", 0) > 0 for r in receipts)):
                raise ValueError("missing independent drives or pilot removal")
        elif name == "pilot-custody":
            end = receipts[-1] if receipts else {}
            if (end.get("actor") != 7 or end.get("peer") != 1 or end.get("collected", 0) <= 0
                    or end.get("collected") != end.get("released")
                    or end.get("initial_sand") != 3024 or end.get("final_sand") != 3024):
                raise ValueError("unverified two-bucket material balance")
        elif (not receipts or receipts[-1].get("scenario") != "pilot experiment"
              or not any(r.get("history_before", 0) > 0 and r.get("history_before") == r.get("history_after")
                         and r.get("pump") is False for r in receipts)):
            raise ValueError("missing stopped experiment")
    if name in ("fieldwork", "fieldwork-reopen", "patterns", "patterns-reopen", "mixed-document", "mixed-reopen", "author-pair", "author-pair-reopen", "playtest-pair", "playtest-pair-reopen"):
        receipt = row.get("receipts")
        if not isinstance(receipt, list) or not receipt or not all(isinstance(item, dict) for item in receipt):
            raise ValueError("missing save receipts")
        saved = [item.get("sha256") for item in receipt if item.get("phase") == "saved"]
        operation = "author" if name in ("fieldwork", "patterns", "mixed-document", "author-pair", "playtest-pair") else "reopen"
        if (receipt[0].get("operation") != operation or type(receipt[0].get("pid")) is not int
                or len(saved) != 1 or not isinstance(saved[0], str) or not re.fullmatch("[0-9a-f]{64}", saved[0])):
            raise ValueError("missing save digest or wrong process receipt")
        result.update(save_sha256=saved[0], pid=receipt[0]["pid"])
    if marker == AVIARY:
        if (row.get("reopen") is not (name in REOPEN) or type(row.get("pid")) is not int or row["pid"] <= 0
                or any(not isinstance(row.get(key), str) or not re.fullmatch("[0-9a-f]{64}", row[key])
                       for key in ("saved_sha256", "play_sha256"))):
            raise ValueError("invalid Aviary start, Play plane or process receipt")
        result.update(save_sha256=row["saved_sha256"], play_sha256=row["play_sha256"], pid=row["pid"])
    if marker == "WB_FRONTIER":
        if row.get("mode") != name.removeprefix("frontier-") or row.get("live") is not False or not re.fullmatch("[a-f0-9]{64}", str(row.get("digest", ""))):
            raise ValueError("missing or mismatched paused Frontier result")
        result["plane_sha256"] = row["digest"]
    if marker == "WB_SCOPE_DRIVE":
        if row.get("arm") != name.removeprefix("scope-") or not re.fullmatch("[a-f0-9]{64}", str(row.get("recipe_sha256", ""))):
            raise ValueError("incorrect area or missing recipe")
        result["recipe_sha256"] = row["recipe_sha256"]
    if marker == "WB_MIX_PACING":
        phases, recipe = row.get("phases"), row.get("recipe_sha256")
        if (not isinstance(phases, list) or len(phases) != 2 or row.get("arm") != name.removeprefix("pace-").removeprefix("measure-")
                or not isinstance(recipe, str) or not re.fullmatch("[0-9a-f]{64}", recipe)):
            raise ValueError("invalid pacing arm or recipe")
        result["recipe_sha256"] = recipe
        for label, item in zip(("idle", "drive"), phases):
            if not isinstance(item, dict) or item.get("label") != label:
                raise ValueError("invalid pacing window")
            rates = {key: item.get(key) for key in ("actor_hz", "native_hz", "process_fps", "drawn_fps")}
            if any(type(v) not in (float, int) or not math.isfinite(v) or v < 0 for k, v in rates.items()
                   if not (k == "drawn_fps" and v is None and row.get("headless") is True)):
                raise ValueError("invalid rates")
            result[label] = rates
    return result


def execute(args, name, profile, binaries):
    case = CASES[name]
    script = case.script or "test_workbench_" + name.replace("-", "_")
    resource = f"tests/{script}.gd"
    folder = args.output / name
    folder.mkdir()
    flags = ["--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3",
             "--windowed", "--single-window", "--resolution", "1280x720",
             "--audio-driver", "Dummy"] if args.graphical else ["--headless"]
    command = [str(args.godot), "--path", str(args.project), *flags, "--script", "res://" + resource]
    user_args = case.args + (case.graphical_args if args.graphical else ())
    if user_args:
        command.extend(["--", *user_args])
    row = {"name": name, "profile": profile.name, "command": command, "marker": case.marker,
           "status": "failed", "exit_code": None, "timeout_seconds": args.timeout}
    start = time.monotonic()
    try:
        row["script_sha256"] = digest(args.project / resource)
        env = environment(profile, folder, args.source_revision, name)
        row["exit_code"] = launch(command, args.project, folder, env, args.timeout)
        row.update(parse_result(folder, case.marker, binaries["cybersand_native"]["sha256"], args.source_revision,
                                name, args.graphical))
        if row["exit_code"] != 0:
            raise ValueError("nonzero engine exit")
        if args.graphical and case.captures:
            row["captures"] = {}
            for label in case.captures:
                path = folder / (label + ".png")
                with path.open("rb") as image:
                    if image.read(8) != b"\x89PNG\r\n\x1a\n":
                        raise ValueError("invalid capture " + path.name)
                row["captures"][path.name] = digest(path)
        if libraries(args.project) != binaries:
            raise ValueError("library changed during suite")
        row["status"] = "passed"
    except subprocess.TimeoutExpired:
        row["status"] = "timeout"
    except (OSError, RuntimeError, ValueError, ImportError, OverflowError) as exc:
        row["reason"] = str(exc)[:240]
    row["elapsed_seconds"] = round(time.monotonic() - start, 3)
    return row


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--list", action="store_true")
    parser.add_argument("--godot", type=Path, help="Desktop editor executable, without the console wrapper for standalone use")
    parser.add_argument("--project", type=Path, help="Prepared Godot project directory")
    parser.add_argument("--output", type=Path, help="New or empty evidence directory")
    parser.add_argument("--source-revision", help="Declared build revision, recorded verbatim")
    parser.add_argument("--graphical", action="store_true", help="Use OpenGL Compatibility on a real display")
    parser.add_argument("--timeout", type=int, default=1200, help="Per-process watchdog in seconds")
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--quick", action="store_true")
    group.add_argument("--cases", nargs="+", default=["all"], help="Cases or groups separated by spaces or commas")
    args = parser.parse_args(argv)
    if args.list:
        for key, names in GROUPS.items():
            print(key, " ".join(names))
        return 0
    if not all((args.source_revision, args.project, args.godot, args.output)) or args.timeout <= 0:
        parser.error("supply --source-revision, --project, --godot, --output and a positive timeout")
    args.godot, args.project, args.output = (p.resolve() for p in (args.godot, args.project, args.output))
    try:
        names = select(["quick"] if args.quick else args.cases)
        if not (args.project / "project.godot").is_file():
            raise ValueError("--project must contain project.godot")
        binaries = libraries(args.project)
        report = {"source_revision": args.source_revision, "project": str(args.project),
                  "godot": str(args.godot), "godot_sha256": digest(args.godot), "libraries": binaries,
                  "started": datetime.now(timezone.utc).isoformat(), "graphical": args.graphical,
                  "requested": names, "results": {}, "status": "running"}
        args.output.mkdir(parents=True, exist_ok=True)
        if any(args.output.iterdir()):
            raise ValueError("output must be empty")
    except (ValueError, OSError) as exc:
        parser.error(str(exc))
    results = report["results"]
    for name in names:
        writer = REOPEN.get(name)
        profile = args.output / "profiles" / (writer or name)
        if writer and results[writer]["status"] != "passed":
            row = {"status": "blocked", "reason": f"{writer} failed"}
        else:
            row = execute(args, name, profile, binaries)
        if writer and row["status"] == "passed":
            source = results[writer]
            if row["save_sha256"] != source["save_sha256"] or row["pid"] == source["pid"]:
                row.update(status="failed", reason="different save or same process on reopen")
            elif row.get("play_sha256") != source.get("play_sha256"):
                row.update(status="failed", reason="different Play plane on reopen")
        if name == "pace-shared" and row["status"] == "passed" and results.get("pace-stock", {}).get("status") == "passed":
            if row["recipe_sha256"] != results["pace-stock"]["recipe_sha256"]:
                row.update(status="failed", reason="pacing arms used different recipes")
        if row["status"] == "passed" and row.get("plane_sha256"):
            planes = {r["plane_sha256"] for r in results.values() if r.get("plane_sha256")}
            if planes and planes != {row["plane_sha256"]}:
                row.update(status="failed", reason="different material plane across source modes")
        if name == "scope-tiles" and row["status"] == "passed" and results.get("scope-whole", {}).get("status") == "passed":
            if row["recipe_sha256"] != results["scope-whole"]["recipe_sha256"]:
                row.update(status="failed", reason="different driving fixture across scope modes")
        results[name] = row
        print(name, row["status"], row.get("checks", "-"), row.get("reason", ""), flush=True)
        if len(results) == len(names):
            report["status"] = "passed" if all(r["status"] == "passed" for r in results.values()) else "failed"
        temp = args.output / "summary.tmp"
        temp.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
        temp.replace(args.output / "summary.json")
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
