#!/usr/bin/env python3
"""Run current Godot regressions, optionally split into deterministic isolated shards."""

import argparse
from collections import Counter
from concurrent.futures import FIRST_COMPLETED, ThreadPoolExecutor, wait
from contextlib import ExitStack, contextmanager
from dataclasses import dataclass, field, replace
import hashlib
import json
import math
import os
from pathlib import Path
import re
import runpy
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
from time import monotonic as _cleanup_clock, sleep as _cleanup_sleep

import godot_timeout_diagnostics as diagnostics
import godot_process_monitor as process_monitor
import execution_policy
import execution_telemetry
import godot_scheduling as scheduling
import godot_shard_resume
import run_art_local_close
import _architecture_campaign_context as architecture_context
import workbench_restart_context as restart_context
import mainline_feature_context
import water_dynamics_context
import creative_gallery_context
import m5_original_context
import pixelboats_historical_context
import verify_checkout_history
from godot_case_process import WindowsCaseProcess
from ci_json import loads_json

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_UNKNOWN_WEIGHT_SECONDS = scheduling.UNKNOWN_SECONDS
# Retain each original registry identity and full inherited population. The
# already-published cumulative adapters replace only the retired donor CYPS8
# identity predicates with actual CYPS4/hash4 and adverse wrong-version checks.
CUMULATIVE_SCRIPT_ROUTES = {
    "test_pixelboats_pressure_checkpoint": "test_pixelboats_cumulative_pressure_checkpoint",
    "test_pixelboats_pressure_voyage": "test_pixelboats_cumulative_pressure_voyage",
}
# The Lab compiler and Art's local HTTP fixture run outside the Godot process.
# Retain their exact inputs in addition to the existing Git/runtime identity.
INPUT_SCOPES = ("tools/material_catalogue", "materials/catalogue", "tools/ci/run_art_local_close.py",
                "tools/ci/_architecture_campaign_context.py", "tools/pubpres_mainline/common.py",
                "tools/ci/workbench_restart_context.py", "tools/wb_ergonomics/qualification_maintenance.py",
                "tools/wb_ergonomics/common.py", "tools/ci/windows_process_reader.py",
                "tools/ci/mainline_feature_context.py", "tools/mainline_feature",
                "tools/ci/water_dynamics_context.py", "tools/water_dynamics",
                "tools/ci/creative_gallery_context.py",
                "tools/ci/pixelboats_historical_context.py",
                "godot/tests/fixtures/pixelboats_cp05_voyage.json",
                "tools/ci/strata_generated_imports.py",
                "tools/ci/verify_checkout_history.py",
                "tools/ci/godot_case_process.py", "tools/ci/bounded_campaign_process.py",
                "tools/ci/ci_json.py", *m5_original_context.INPUT_SCOPES)


def tested_inputs(root: Path, *, timeout: float | None = None) -> dict[str, str]:
    allowance = execution_policy.watchdog_seconds("operation_seconds") if timeout is None else timeout
    paths = subprocess.check_output(
        ["git", "ls-files", "-z", "--", *INPUT_SCOPES], cwd=root, timeout=allowance,
    ).decode("utf-8").split("\0")
    return {relative: hashlib.sha256((root / relative).read_bytes()).hexdigest()
            for relative in sorted(paths) if relative}

def runtime_paths(platform: str = sys.platform) -> tuple[Path, Path]:
    if platform == "win32":
        return (
            ROOT / "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
            ROOT / "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
        )
    if platform.startswith("linux"):
        return (
            ROOT / "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
            ROOT / "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
        )
    raise RuntimeError(f"Unsupported Godot regression host platform: {platform}")


@dataclass(frozen=True)
class Case:
    name: str
    flags: tuple[str, ...]
    timeout: int
    weight: float
    requires_display: bool = False
    # Scheduling facts only, never part of a case's identity. Zero lanes means the case runs alone.
    evidence_mb: float = field(default=0.0, compare=False)
    lanes: float = field(default=0.0, compare=False)


class ShardCapacityError(ValueError):
    """The registered indivisible cases need another shard bin."""


def case_diagnostic_error(name: str, output: str, returncode: int | None) -> bool:
    """Keep strict diagnostics and source-specific completion contracts.

    The Art fixture deliberately asks ConfigFile and JSON to parse invalid bytes.
    Admit those original diagnostics only with their producer stacks, subsequent
    refusal/recovery assertions and complete 345-check successful suite footer.
    Raw logs remain untouched. UI005 additionally requires every original
    graphical assertion; other cases retain their existing error policy.
    """
    if name == "test_play_ui005_session_selection":
        # The historical headless 90-check execution omitted five real-display
        # assertions. Its success must not qualify this complete graphical case.
        if type(returncode) is not int or returncode != 0 or "ERROR:" in output:
            return True
        marker = "PLAY_UI005_RESULT "
        records = [line[len(marker):] for line in output.splitlines() if line.startswith(marker)]
        if len(records) != 1:
            return True
        try:
            receipt = loads_json(records[0])
        except (TypeError, ValueError):
            return True
        if not isinstance(receipt, dict):
            return True
        # Six playground machines since the Gyrocube; each adds its session, reset and layout check.
        counts = {"assertions": 110, "failures": 0, "accepted_sessions": 6,
                  "policy_retaining_resets": 6, "native_refusals": 1,
                  "graphical_layout_assertions": 6}
        if any(type(receipt.get(key)) is not int or receipt[key] != value for key, value in counts.items()):
            return True
        if receipt.get("window_layout_checked") is not True:
            return True
        for key in ("actual_window_size", "actual_viewport_size"):
            dimensions = receipt.get(key)
            if (not isinstance(dimensions, list) or len(dimensions) != 2
                    or any(type(value) not in (int, float) or not math.isfinite(value) or value <= 1
                           for value in dimensions)):
                return True
        return False
    owner_markers = {
        "test_art_owner_evaluator_sessions": "ART_OWNER_EVALUATOR_SESSIONS",
        "test_art_owner_evaluator_transition_close": "ART_OWNER_EVALUATOR_TRANSITION_CLOSE",
        "test_art_owner_evaluator_early_close": "ART_OWNER_EVALUATOR_EARLY_CLOSE",
    }
    if name in owner_markers:
        # The inherited observer may itself request quit(0). Require the actual
        # fixture coroutine to finish its assertions before admitting that exit.
        if type(returncode) is not int or returncode != 0 or "SCRIPT ERROR:" in output or "ERROR:" in output:
            return True
        marker = owner_markers[name]
        footers = [line for line in output.splitlines() if line.startswith(marker + ":")]
        if len(footers) != 1:
            return True
        match = re.fullmatch(re.escape(marker) + r": ([1-9][0-9]*) checks, 0 failures", footers[0])
        if match is None:
            return True
        if name == "test_art_owner_evaluator_early_close":
            return False
        results = [line[len(marker) + 8:] for line in output.splitlines() if line.startswith(marker + "_RESULT ")]
        if len(results) != 1:
            return True
        try:
            receipt = loads_json(results[0])
        except (TypeError, ValueError):
            return True
        if (not isinstance(receipt, dict) or type(receipt.get("checks")) is not int
                or receipt["checks"] != int(match[1]) or type(receipt.get("failures")) is not int
                or receipt["failures"] != 0 or receipt.get("physical_input_qualified") is not False):
            return True
        if name == "test_art_owner_evaluator_sessions":
            return not (type(receipt.get("workbench_instances")) is int and receipt["workbench_instances"] == 3
                        and type(receipt.get("native_workers_retired")) is int and receipt["native_workers_retired"] == 3
                        and receipt.get("owner_observer") == "actual" and receipt.get("routes") == ["menu", "f2"])
        return not (receipt.get("closing_entries") == ["res://main.tscn", "res://feature_launcher.tscn"]
                    and receipt.get("stale_owner_callback_refused") is True
                    and receipt.get("late_scene_injection") == "engine_deferred_observer_only"
                    and type(receipt.get("pending_worker_was_started")) is bool)

    # The owner retired cross-session Art restoration in ART-SESSION-LOG-001.
    # The replacement suite deliberately has no corrupt-profile parser errors;
    # preserve the historical 345-check admission for archived synthetic probes.
    if name == "test_art_history_durability" and "ART_HISTORY_SESSION_RESULT " in output:
        if returncode != 0 or "SCRIPT ERROR:" in output or "ERROR:" in output:
            return True
        marker = "ART_HISTORY_SESSION_RESULT "
        records = [line[len(marker):] for line in output.splitlines() if line.startswith(marker)]
        if len(records) != 1:
            return True
        try:
            receipt = json.loads(records[0])
        except (TypeError, ValueError):
            return True
        return not (isinstance(receipt, dict) and receipt.get("scope") == "session-only"
                    and type(receipt.get("checks")) is int and receipt["checks"] >= 10
                    and receipt.get("failures") == [])

    if name != "test_art_history_durability":
        return "SCRIPT ERROR:" in output or "ERROR:" in output
    if type(returncode) is not int or returncode != 0 or "SCRIPT ERROR:" in output:
        return True
    lines = output.splitlines()
    marker = "ART_HISTORY_DURABILITY_RESULT "
    terminal = [index for index, line in enumerate(lines) if line.startswith(marker)]
    nonempty = [index for index, line in enumerate(lines) if line.strip()]
    if len(terminal) != 1 or not nonempty or terminal[0] != nonempty[-1]:
        return True
    try:
        result = json.loads(lines[terminal[0]][len(marker):])
    except (TypeError, ValueError):
        return True
    if (not isinstance(result, dict)
            or set(result) != {"case", "checks", "failures", "godot", "native_sha256", "os", "test_sha256"}
            or result.get("case") != "suite"
            or type(result.get("checks")) is not int or result["checks"] != 345
            or type(result.get("failures")) is not list or result["failures"]
            or result.get("godot") != "4.7-stable (official)" or result.get("os") not in ("Linux", "Windows")
            or re.fullmatch(r"[0-9a-f]{64}", str(result.get("native_sha256", ""))) is None
            or result.get("test_sha256") != "6659b017334d87f3f63c001caa402e08c6be24bdbb27579875a7d1a3aeb75a7a"):
        return True
    prefix = "ART_HISTORY_DURABILITY_CHECK "
    assertions = [line for line in lines if line.startswith(prefix)]
    if len(assertions) != 345 or any(not line.endswith(" true") for line in assertions):
        return True
    if re.search(r"\bskipped\b|^\s*SKIP\b", output, re.I | re.M):
        return True
    expected = (
        ("ERROR: ConfigFile parse error at user://art-provider.cfg:0: Unexpected EOF while parsing simple tag.",
         (r"at: _parse \(core/io/config_file\.cpp:\d+\)",
          r"\[\d+\] read_history_session \(res://scripts/art_batch_panel\.gd:\d+\)",
          r"\[\d+\] unknown_profile_outage \(res://tests/test_art_history_durability\.gd:\d+\)"),
         ("unknown corrupt profile cannot fabricate a source association",
          "unknown corrupt profile reports actionable persistence failure")),
        ("ERROR: Parse JSON failed. Error at line 0: Expected 'true', 'false', or 'null', got 'not'",
         (r"at: parse_string \(core/io/json\.cpp:\d+\)",
          r"\[\d+\] _read_pending_history_receipts \(res://scripts/art_batch_panel\.gd:\d+\)",
          r"\[\d+\] invalid_journal \(res://tests/test_art_history_durability\.gd:\d+\)"),
         ("invalid malformed journal fails closed before writing valid receipts",
          "invalid malformed preserves exact original archive bytes",
          "valid journal recovers after malformed obstruction removed")),
    )
    admitted = set()
    for headline, producers, witnesses in expected:
        positions = [index for index, line in enumerate(lines) if line == headline]
        if len(positions) != 1:
            return True
        position = positions[0]
        end = position + 1
        while end < len(lines) and (not lines[end].strip() or lines[end].startswith((" ", "\t"))):
            end += 1
        stack = "\n".join(lines[position + 1:end])
        frames = [re.search(r"^\s*" + producer + r"$", stack, re.M) for producer in producers]
        if any(frame is None for frame in frames) or [frame.start() for frame in frames] != sorted(frame.start() for frame in frames):
            return True
        for witness in witnesses:
            matches = [index for index, line in enumerate(lines) if line == prefix + witness + " true"]
            if len(matches) != 1 or matches[0] < end:
                return True
        admitted.add(position)
    if lines.count(prefix + "all thirteen adversarial scenario families executed true") != 1:
        return True
    # Remove only the two independently verified headline lines from the error
    # decision; every unexpected diagnostic (including later shutdown) remains fatal.
    return any("ERROR:" in line for index, line in enumerate(lines) if index not in admitted)


def _weight(name: str, *, profile: dict | None = None, root: Path = ROOT) -> float:
    return scheduling.estimate(name, DEFAULT_UNKNOWN_WEIGHT_SECONDS, profile or scheduling.load_profile(), root=root)[0]


# These scripts share the explicit-profile Main fixture. Bare invocation has
# no durable root; the general suite supplies one per execution.
PERSISTENT_PROFILE_CASES = frozenset({
    "test_persistent_areas_workbench", "test_persistent_area_owner_timeout",
    "test_persistent_area_ramcache", "test_persistent_area_responsiveness",
    "test_persistent_area_recoverable_workbench", "test_persistent_area_hot_recovery",
    "test_persistent_area_resident_storage_recovery", "test_persistent_area_advance_recovery",
    "test_ramcache_strata_boundaries", "test_workbench_persistent_reflow",
})


# These suites exercise a Workbench opened with launch options. Without them they stop at their
# first check. run_workbench_interoperability.py holds the longer desktop campaign.
_PLAYBOOK = ("--pilot-by-instance", "--desk", "--compose", "--playbook", "--panorama")
_MERIDIAN = ("--pilot-by-instance", "--desk", "--compose", "--drive", "--panorama")
_DECKWALKER = ("--pilot-by-instance", "--desk", "--lighting")
WORKBENCH_LAUNCH = {
    "test_pressure_access": ("--map=pressure", *_DECKWALKER),
    "test_pressure_activity": ("--map=pressure", *_DECKWALKER),
    "test_pressure_alternatives": ("--map=pressure", *_DECKWALKER),
    "test_pressure_clearance": ("--map=pressure", *_DECKWALKER),
    "test_pressure_combat": _DECKWALKER,
    "test_pressure_containment": ("--map=pressure", *_DECKWALKER),
    "test_pressure_district": _DECKWALKER,
    "test_pressure_district_release": ("--map=pressure", *_DECKWALKER),
    "test_pressure_encounters": _DECKWALKER,
    "test_pressure_exit": ("--map=pressure", *_DECKWALKER),
    "test_pressure_fleet": _DECKWALKER,
    "test_pressure_fleet_district": ("--map=pressure", *_DECKWALKER),
    "test_pressure_fleet_pilot": _DECKWALKER,
    "test_pressure_fleet_utility": _DECKWALKER,
    "test_pressure_handling": _DECKWALKER,
    "test_pressure_lifts": ("--map=pressure", *_DECKWALKER),
    "test_pressure_pixel": _DECKWALKER,
    "test_pressure_play": ("--map=pressure", *_DECKWALKER),
    "test_pressure_rules": ("--map=pressure", *_DECKWALKER),
    "test_pressure_threats": _DECKWALKER,
    "test_pressure_transit": ("--map=pressure", *_DECKWALKER),
    "test_pressure_watch": ("--map=pressure", *_DECKWALKER),
    "test_industry_authoring": _DECKWALKER,
    "test_industry_breach_district": ("--map=industry", *_DECKWALKER),
    "test_industry_grip": _DECKWALKER,
    "test_industry_grip_belt": _DECKWALKER,
    "test_industry_grip_contact": _DECKWALKER,
    "test_industry_grip_district": ("--map=industry", *_DECKWALKER),
    "test_industry_grip_input": _DECKWALKER,
    "test_industry_hud": _DECKWALKER,
    "test_industry_machine_author": ("--map=industry", *_DECKWALKER),
    "test_industry_impacts": _DECKWALKER,
    "test_industry_service_district": ("--map=industry", *_DECKWALKER),
    "test_industry_machine_belt": _DECKWALKER,
    "test_industry_machine_district": ("--map=industry", *_DECKWALKER),
    "test_industry_machine_workbench": _DECKWALKER,
    "test_industry_play": ("--map=industry", *_DECKWALKER),
    "test_deckwalker_authoring": _DECKWALKER,
    "test_deckwalker_coexistence": _DECKWALKER,
    "test_deckwalker_deck_release": _DECKWALKER,
    "test_deckwalker_equipment_play": ("--map=deckwalker", *_DECKWALKER),
    "test_deckwalker_input": _DECKWALKER,
    "test_deckwalker_play": ("--map=deckwalker", *_DECKWALKER),
    "test_deckwalker_rope": ("--map=deckwalker", *_DECKWALKER),
    "test_deckwalker_rules": _DECKWALKER,
    "test_depth_field": ("--map=depth-lab", *_DECKWALKER),
    "test_depth_air_panel": ("--map=night-garden", *_DECKWALKER),
    "test_deckwalker_workbench_traversal": _DECKWALKER,
    # Cableworks fixtures use the ordinary Main launch, not a substitute
    # map loader. Select the documented district, ride and encounter so
    # the Breakable owner and the intended rig are actually exercised.
    "test_cableworks_braces": ("--map=cableworks", "--lighting", "--pilot-by-instance", "--desk", "--cable-desk"),
    "test_cableworks_chase": ("--map=hanging-city", "--signal-box"),
    "test_cableworks_foundry": ("--map=flooded-foundry", "--lighting"),
    "test_cableworks_free_rope": ("--map=cableworks",),
    "test_cableworks_haul": ("--map=cableworks", "--ride=cw_winchbug"),
    "test_cableworks_impacts": ("--map=cableworks", "--lighting", "--six"),
    "test_cableworks_input": ("--map=cableworks", "--lighting"),
    "test_cableworks_lab": ("--map=cableworks", "--lighting", "--pilot-by-instance", "--desk", "--cable-desk"),
    "test_cableworks_npc": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance"),
    "test_cableworks_npc_landing": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--landing-low"),
    "test_cableworks_npc_trihex": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_trihex"),
    "test_cableworks_npc_trihex_throat": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_trihex", "--throat"),
    "test_cableworks_npc_trihex_staged": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_trihex", "--trihex-stage-step"),
    "test_cableworks_npc_trihex_transfer_obstacle": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_trihex", "--trihex-stage-step"),
    "test_cableworks_npc_trihex_staged_default": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_trihex", "--trihex-stage-step", "--six-ticks"),
    "test_cableworks_npc_trihex_staged_damage": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_trihex", "--trihex-stage-step", "--stage-damage"),
    "test_cableworks_npc_trihex_staged_mirror": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_trihex", "--trihex-stage-step", "--cable-npc-mirror"),
    "test_cableworks_npc_pair": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_trihex", "--cable-npc-pair"),
    "test_cableworks_npc_peer": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_winchbug", "--cable-npc-peer"),
    "test_cableworks_npc_mixed_peer": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_winchbug", "--cable-npc-mixed-peer"),
    "test_cableworks_npc_peer_wait_blocked": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_winchbug", "--cable-npc-mixed-peer"),
    "test_cableworks_npc_pure_deck_walk": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_pure"),
    "test_cableworks_npc_pure_catch_release": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_pure"),
    "test_cableworks_npc_winchbug_stall": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_winchbug"),
    "test_cableworks_npc_winchbug_debris": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_winchbug"),
    "test_cableworks_npc_winchbug_debris_normal": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_winchbug", "--late-cut"),
    "test_cableworks_npc_mixed_peer_active": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_winchbug", "--cable-npc-mixed-peer", "--mixed-active"),
    "test_cableworks_npc_trihex_original_stage": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_trihex", "--trihex-original-stage"),
    "test_cableworks_npc_goal_bounds": ("--map=cableworks",),
    "test_cableworks_npc_cancel_goal": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_pure"),
    "test_cableworks_npc_stopped_goal": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_pure"),
    "test_cableworks_npc_goal_refresh": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_trihex", "--trihex-original-stage", "--six-ticks"),
    "test_cableworks_npc_trihex_original_default": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_trihex", "--trihex-original-stage", "--six-ticks"),
    "test_cableworks_npc_trihex_original_mirror": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_trihex", "--trihex-original-stage", "--cable-npc-mirror"),
    "test_cableworks_npc_trihex_original_damage": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_trihex", "--trihex-original-stage", "--stage-damage"),
    "test_cableworks_npc_winchbug": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--landing-left", "--winchbug", "--ride=cw_winchbug"),
    "test_cableworks_npc_winchbug_lower": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--landing-low", "--winchbug", "--ride=cw_winchbug"),
    "test_cableworks_npc_winchbug_missing": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--landing-low", "--missing-landing", "--winchbug", "--ride=cw_winchbug"),
    "test_cableworks_npc_winchbug_dynamic": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_winchbug"),
    "test_cableworks_npc_hauler": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--landing-right", "--hauler", "--ride=cw_hauler"),
    "test_cableworks_npc_hauler_recovery": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_hauler", "--missing-landing"),
    "test_cableworks_npc_dynamic_landing": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_hauler"),
    "test_cableworks_npc_hanger_recovery": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_hauler"),
    "test_cableworks_npc_hauler_recovery_intact": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_hauler"),
    "test_cableworks_npc_hauler_side_drop": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_hauler"),
    "test_cableworks_npc_hauler_side_drop_damage": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_hauler", "--side-drop-damage"),
    "test_cableworks_npc_hauler_underside": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_hauler", "--cable-npc-mirror"),
    "test_cableworks_npc_hauler_underside_damage": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--ride=cw_hauler", "--cable-npc-mirror", "--underside-floor-loss"),
    "test_cableworks_npc_mirror": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--landing-low", "--cable-npc-mirror"),
    "test_cableworks_npc_missing": ("--map=cableworks", "--cable-desk", "--desk", "--pilot-by-instance", "--landing-low", "--missing-landing"),
    "test_cableworks_npc_sidejet_delayed_clearance": ("--map=cableworks", "--ride=cw_sidejet"),
    "test_cableworks_npc_sidejet_partial_only": ("--map=cableworks", "--ride=cw_sidejet", "--partial-only"),
    "test_cableworks_pivot": ("--map=cableworks", "--ride=cw_trihex", "--desk", "--lighting"),
    "test_cableworks_play": ("--map=cableworks",),
    "test_cableworks_redirect": ("--map=cableworks", "--ride=cw_sidejet"),
    "test_cableworks_save": ("--map=cableworks", "--lighting"),
    "test_cableworks_shunt": ("--map=cableworks", "--shunt", "--ride=cw_winchbug"),
    "test_cableworks_spill": ("--map=flooded-foundry", "--lighting", "--desk", "--pilot-by-instance"),
    "test_cableworks_tripod_play": ("--map=cableworks", "--ride=cw_trihex"),
    "test_workbench_author_pair": ("--pilot-by-instance",),
    "test_workbench_course_return": ("--pilot-by-instance",),
    "test_workbench_display_control": ("--pilot-by-instance", "--independent-simulation"),
    "test_workbench_expedition_studio": ("--pilot-by-instance", "--panorama", "--desk"),
    "test_workbench_fieldwork": ("--pilot-by-instance", "--panorama", "--desk"),
    "test_workbench_glasshouse": ("--map=glasshouse", "--desk", "--pilot-by-instance",
                                  "--lighting", "--picture=balanced", "--proof=all"),
    "test_workbench_harbour_pace": ("--pilot-by-instance", "--arm=plain"),
    "test_workbench_kettle": ("--pilot-by-instance", "--panorama"),
    "test_workbench_kettle_author": ("--pilot-by-instance", "--panorama"),
    "test_workbench_paced_kettle": ("--pilot-by-instance", "--panorama"),
    "test_workbench_meridian": _MERIDIAN,
    "test_workbench_paced_meridian": _MERIDIAN,
    "test_workbench_paced_lock": ("--pilot-by-instance",),
    "test_workbench_paced_relay": ("--pilot-by-instance",),
    "test_workbench_lit_start": ("--lighting",),
    "test_workbench_lockflight": ("--pilot-by-instance", "--desk", "--compose", "--drive", "--panorama", "--playbook"),
    "test_workbench_meridian_start": _PLAYBOOK,
    "test_workbench_overdue": _PLAYBOOK,
    "test_workbench_paced_entry": ("--pilot-by-instance",),
    "test_workbench_playbook": _PLAYBOOK,
    "test_workbench_playbook_roundtrip": _PLAYBOOK,
    "test_workbench_toggle_hold": _PLAYBOOK,
    "test_workbench_workspace_audit": ("--pilot-by-instance",),
}
# Measured or drawn output: the pace meter needs the blit publisher, the others real frames.
WORKBENCH_DISPLAY = frozenset(("test_cableworks_input", "test_workbench_course_return", "test_workbench_display_control",
                               "test_workbench_paced_entry", "test_workbench_paced_kettle", "test_workbench_paced_lock",
                               "test_workbench_paced_meridian",
                               "test_workbench_paced_relay", "test_workbench_render_history"))
# The 8192-cell panorama and the Structures worker thread exist only in the Windows application.
WINDOWS_ONLY = frozenset(("test_structures_worker", "test_workbench_expedition_studio", "test_workbench_fieldwork",
                          "test_workbench_kettle_part1", "test_workbench_kettle_part2", "test_workbench_kettle_part3",
                          "test_workbench_kettle_author", "test_workbench_paced_kettle",
                          "test_workbench_meridian", "test_workbench_meridian_start", "test_workbench_overdue",
                          "test_workbench_paced_meridian", "test_workbench_playbook", "test_workbench_toggle_hold"))


# Independent items of one long fixture, dealt by position (support/case_part.gd). Each part
# is its own case, so the parts run at the same time instead of holding up the whole suite.
SPLIT_CASES = {"test_megaflora002_app": 6, "test_pixelboats_maritime_science": 5, "test_pixelboats_large_world": 3,
               "test_workbench_worlds": 3, "test_workbench_world_reactions": 3,
               "test_workbench_kettle": 3}


def split_cases(cases: list[Case]) -> list[Case]:
    result = []
    for case in cases:
        parts = SPLIT_CASES.get(case.name, 1)
        separator = () if "--" in case.flags else ("--",)
        result += [case] if parts == 1 else [
            replace(case, name=f"{case.name}_part{part}", flags=(*case.flags, *separator, f"--case-part={part}/{parts}"))
            for part in range(1, parts + 1)]
    return result


def whole_name(name: str) -> str:
    """The fixture a split case belongs to."""
    base = re.sub(r"_part[0-9]+$", "", name)
    return base if base in SPLIT_CASES else name


def _case_requires_display(name: str) -> bool:
    return (name == "test_cumulative_vehicle_navigation" or name in WORKBENCH_DISPLAY or name.endswith("_render") or name in architecture_context.GRAPHICAL_CASES
            or name in mainline_feature_context.SCRIPTS.values()
            or name == water_dynamics_context.SCRIPT or name in creative_gallery_context.SCRIPTS.values())


def platform_cases(cases: list[Case], platform: str) -> list[Case]:
    """Use the donor's original gallery watchdog for the intended target host."""
    if platform in ("windows", "win32"):
        timeout = creative_gallery_context.WINDOWS_TIMEOUT_SECONDS
    elif platform.startswith("linux"):
        timeout = creative_gallery_context.LINUX_TIMEOUT_SECONDS
    else:
        raise ValueError("Unsupported Godot regression target platform: " + platform)
    return [replace(case, timeout=timeout) if creative_gallery_context.registered(case.name) else case
            for case in cases]


# Any mention of a skip fails a case, quoted or not. The one exception is the map-writer receipt, which counts
# cells it left alone right after the cells it wrote. A bare "skipped": 3 is still a skipped check.
SKIP_WORD = re.compile(r"\bskipped\b|^\s*SKIP\b", re.IGNORECASE | re.MULTILINE)
CELL_RECEIPT = re.compile(r'"written":\s*\d+,\s*"skipped":\s*\d+')


def skip_notice(text: str) -> bool:
    """Shared with the coverage verifiers, so a shard and its verifier cannot disagree about a log."""
    return SKIP_WORD.search(CELL_RECEIPT.sub("", text)) is not None


def applicable_cases(cases: list[Case], platform: str) -> list[Case]:
    """Discovery lists every case on any host; only planning and execution apply the target platform."""
    if platform in ("windows", "win32"):
        return cases
    return [case for case in cases if case.name not in WINDOWS_ONLY]


def discover_cases(root: Path = ROOT, *, platform: str = sys.platform) -> list[Case]:
    profile = scheduling.load_profile(root / "tools/ci/godot_scheduling_profile.json")
    cases = [
        Case(
            p.stem,
            ("--script", "res://tests/" + CUMULATIVE_SCRIPT_ROUTES.get(p.stem, p.stem) + ".gd"),
            execution_policy.case_seconds(p.stem, _case_requires_display(p.stem),
                complex_fixture="support/ci_execution_policy.gd" in p.read_text(encoding="utf-8")),
            _weight(p.stem, profile=profile, root=root),
            # Actual-pixel fixtures use this suffix so newly added render tests
            # cannot silently inherit the headless server's no-frame shortcut.
            requires_display=_case_requires_display(p.stem),
        )
        for p in sorted((root / "godot/tests").glob("test_*.gd"))
    ]
    cases = [replace(case, flags=(*case.flags, "--", *WORKBENCH_LAUNCH[case.name]))
             if case.name in WORKBENCH_LAUNCH else case for case in cases]
    cases = split_cases(cases)
    cases = mainline_feature_context.expand_cases(cases)
    cases = water_dynamics_context.expand_cases(cases)
    cases = creative_gallery_context.expand_cases(cases)
    cases = m5_original_context.expand_cases(cases, root)
    cases = platform_cases(cases, platform)
    cases += [
        Case(
            name,
            ("--script", "res://tests/" + name + ".gd"),
            execution_policy.case_seconds(name),
            _weight(name, profile=profile, root=root),
        )
        for name in ("profile_native_world", "profile_scheduler")
    ]
    # The original default59 remains unchanged. The additional26 population
    # completed24 exact rows before its historical single-process1200s timeout;
    # five bounded cases now cover every same row with its global inputs intact.
    # Keep each original graphical1200s deadline; do not count the failed former
    # test_palette_material_domain_masks_render identity as a successful batch.
    if (root / "godot/tests/test_palette_material_domain_render.gd").is_file():
        for batch in range(1, 6):
            variant_name = f"test_palette_material_domain_masks_batch{batch}_render"
            cases.append(Case(variant_name,
                ("--script", "res://tests/test_palette_material_domain_render.gd", "--",
                 "--material-domain-mask-coverage", f"--material-domain-mask-batch={batch}"),
                execution_policy.case_seconds(variant_name, True),
                _weight(variant_name, profile=profile, root=root), requires_display=True))
    # The static-region diagnostic's full pixel fixture has a probe_ basename,
    # so register its complete population explicitly. No smoke flag is part of
    # this admission case; the ordinary test_* source control is discovered above.
    if (root / "godot/tests/probe_palette_static_region.gd").is_file():
        name = "test_palette_static_region_cache_render"
        cases.append(Case(name, ("--script", "res://tests/probe_palette_static_region.gd"),
            execution_policy.case_seconds(name, True),
            _weight(name, profile=profile, root=root), requires_display=True))
    # The combined mask7/region population is additive: retain the entire
    # original34 region fixture above and every original material-domain case.
    if (root / "godot/tests/probe_palette_static_region_domain.gd").is_file():
        name = "test_palette_static_region_cache_domain_render"
        cases.append(Case(name, ("--script", "res://tests/probe_palette_static_region_domain.gd"),
            execution_policy.case_seconds(name, True),
            _weight(name, profile=profile, root=root), requires_display=True))
    # Prefix certification has its own complete 16-row pixel population. Keep it
    # additive to the original 34 and joint 12 cases, with the same 1200s deadline.
    if (root / "godot/tests/probe_palette_static_region_prefix.gd").is_file():
        name = "test_palette_static_region_prefix_render"
        cases.append(Case(name, ("--script", "res://tests/probe_palette_static_region_prefix.gd"),
            execution_policy.case_seconds(name, True),
            _weight(name, profile=profile, root=root), requires_display=True))
    cases.append(Case("scene", ("--quit-after", "180"), execution_policy.watchdog_seconds("graphical_case_seconds"), _weight("scene", profile=profile, root=root)))
    # Estimates only: a case without a measurement keeps its conservative default.
    seconds = scheduling.measured("seconds", platform, root)
    evidence = scheduling.measured("evidence_mb", platform, root)
    cases = [replace(case, weight=seconds[case.name] * scheduling.ESTIMATE_MARGIN if case.name in seconds else case.weight,
                     evidence_mb=evidence.get(case.name, scheduling.UNKNOWN_EVIDENCE_MB)) for case in cases]
    lanes, alone = scheduling.lane_estimates(root)
    fixed = architecture_context.registered_names(cases)
    cases = [replace(case, lanes=0.0 if case.requires_display or case.name in fixed or case.name in alone
                     else lanes.get(case.name, 1.0)) for case in cases]
    names = [case.name for case in cases]
    if len(names) != len(set(names)):
        duplicates = sorted(name for name, count in Counter(names).items() if count > 1)
        raise RuntimeError(f"Duplicate Godot regression case names: {duplicates}")
    return cases


def build_shard_plan(cases: list[Case], shard_count: int) -> tuple[list[list[Case]], list[float]]:
    if shard_count < 1:
        raise ValueError("shard_count must be at least 1")
    if not cases:
        return [[] for _ in range(shard_count)], [0.0] * shard_count

    validate_shard_plan(cases, [cases])
    units = architecture_context.scheduling_units(cases)
    canonical_order = {case.name: index for index, case in enumerate(cases)}
    shards: list[list[Case]] = [[] for _ in range(shard_count)]
    totals = [0.0] * shard_count
    # Hosted plans select enough bins for the source-pinned case capacity. Explicit smaller local
    # plans retain complete coverage with a correspondingly larger capacity.
    capacity = max(scheduling.MAX_CASES_PER_SHARD, math.ceil(len(cases) / shard_count))
    if any(not scheduling.finite_positive(case.weight) for case in cases):
        raise ValueError("Scheduling weights must be finite and positive")
    # Longest-processing-time first balances expected cost. Watchdog admission
    # happens at execution time; summing every rare ceiling caused 150+ jobs.
    assigned_units = [[] for _ in range(shard_count)]
    evidence = [0.0] * shard_count
    loads = [scheduling.Load() for _ in range(shard_count)]
    for unit in sorted(units, key=lambda items: (-sum(case.weight for case in items), items[0].name)):
        fitting = [i for i in range(shard_count) if len(shards[i]) + len(unit) <= capacity]
        if not fitting:
            raise ShardCapacityError("Indivisible Architecture component cannot fit shard case capacity")
        size = sum(case.evidence_mb for case in unit)
        added = scheduling.Load().adding(unit)
        # Two cases that each write hundreds of megabytes must not share one upload.
        # This estimate never refuses a plan: with no room left, use the emptiest shard.
        roomy = [i for i in fitting if evidence[i] + size <= scheduling.EVIDENCE_MB_PER_SHARD]
        fitting = roomy or [min(fitting, key=lambda i: (evidence[i], i))]
        index = min(fitting,
                    key=lambda i: (loads[i].seconds_with(added), totals[i], len(shards[i]), i))
        shards[index].extend(unit)
        assigned_units[index].append(unit)
        loads[index] = loads[index].adding(unit)
        totals[index] = loads[index].seconds
        evidence[index] += size

    # Sort units, never their members: alphabetical discovery must not put a
    # consumer before its producer or undo the fresh-process reopen sequence.
    for index, units_in_shard in enumerate(assigned_units):
        units_in_shard.sort(key=lambda unit: min(canonical_order[case.name] for case in unit))
        shards[index] = [case for unit in units_in_shard for case in unit]
    validate_shard_plan(cases, shards)
    return shards, totals


def validate_shard_plan(cases: list[Case], shards: list[list[Case]]) -> None:
    expected = Counter(case.name for case in cases)
    actual = Counter(case.name for shard in shards for case in shard)
    if actual != expected:
        missing = sorted((expected - actual).elements())
        extra = sorted((actual - expected).elements())
        raise RuntimeError(f"Invalid shard plan; missing={missing}, extra={extra}")
    duplicates = sorted(name for name, count in actual.items() if count != 1)
    if duplicates:
        raise RuntimeError(f"Cases must appear exactly once across shards: {duplicates}")


def case_dict(case: Case) -> dict:
    return {
        "name": case.name,
        "timeout_seconds": case.timeout,
        "estimated_seconds": case.weight,
        "flags": list(case.flags),
        "requires_display": case.requires_display,
    }


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def native_qualification_environment(native_sha256: str, source_sha: str) -> dict[str, str]:
    """Forward an independently authenticated runtime pin to the unchanged fixtures.

    The caller must verify build provenance first. Hashing an installed runtime
    and using that observation as its own expected identity is not qualification.
    """
    if not re.fullmatch(r"[0-9a-f]{64}", native_sha256):
        raise RuntimeError("Qualified native runtime SHA256 must be a lowercase hexadecimal digest")
    if not re.fullmatch(r"[0-9a-f]{40}", source_sha):
        raise RuntimeError("Qualified native source must be an exact Git commit")
    return {"MEGAFLORA_EXPECTED_NATIVE_SHA256": native_sha256, "MEGAFLORA_SOURCE_SHA": source_sha}


def verify_source_built_runtime(directory: Path, source_sha: str, runtime: Path, rapier: Path) -> dict:
    """Bind installed Linux bytes to the separate same-run build artifact.

    CI downloads this directory by the immutable artifact ID emitted by its
    fresh build job. Neither its manifest nor its source marker is derived from
    the installed libraries in this execution job.
    """
    if not re.fullmatch(r"[0-9a-f]{40}", source_sha):
        raise RuntimeError("Runtime qualification requires an exact tested Git commit")
    directory = directory.resolve()
    if (directory / "source-sha.txt").read_text(encoding="utf-8").strip() != source_sha:
        raise RuntimeError("Fresh runtime build source differs from the tested Git commit")
    manifest = directory / "runtime.sha256"
    expected: dict[str, str] = {}
    for line in manifest.read_text(encoding="utf-8").splitlines():
        row = re.fullmatch(r"([0-9a-f]{64}) [ *]([^/\\]+)", line)
        if row is None or row[2] in expected:
            raise RuntimeError("Fresh runtime manifest contains a malformed or duplicate entry")
        expected[row[2]] = row[1]
    if set(expected) != {runtime.name, rapier.name}:
        raise RuntimeError("Fresh runtime manifest must identify exactly the native and Rapier libraries")
    for installed in (runtime, rapier):
        for binary in (directory / installed.name, installed):
            with binary.open("rb") as handle:
                if handle.read(4) != b"\x7fELF":
                    raise RuntimeError(f"Fresh Linux runtime is not an ELF binary: {binary}")
            if sha256(binary) != expected[installed.name]:
                raise RuntimeError(f"Runtime differs from the separate fresh build manifest: {binary}")
    return {
        "authority": "same-run-build-artifact",
        "directory": str(directory),
        "source_sha": source_sha,
        "manifest_sha256": sha256(manifest),
        "native_sha256": expected[runtime.name],
        "rapier_sha256": expected[rapier.name],
    }


def write_json(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def first_error(row: dict, directory: Path) -> str:
    reasons = [str(value) for value in (row.get("timeout_kind"), row.get("launch_error"), row.get("capture_error")) if value]
    reasons += [str(value) for value in row.get("skip_messages") or []]
    try:
        text = (directory / row["log"]).read_text(encoding="utf-8", errors="replace")
        reasons += [line.strip() for line in text.splitlines() if "ERROR:" in line][:1]
    except (OSError, KeyError):
        reasons.append("log unavailable")
    return (reasons or ["no error line"])[0][:300]


def failure_summary(report: dict, directory: Path) -> str:
    """Name each case that did not pass, with its first error, so nobody has to open the raw logs first."""
    results = report.get("results", [])
    lines = []
    contended = [row for row in results if row.get("overlapped_attempt") and row.get("status") == "passed"]
    if contended:
        lines += ["### Godot cases that passed only when run alone", "",
                  *(f"- {row['name']}: {row['overlapped_attempt']['first_error']}" for row in contended), ""]
    failed = [row for row in results if row.get("status") != "passed"]
    errors = [str(value) for value in [report.get("error"), *report.get("errors", [])] if value]
    missing = report.get("incomplete_cases") or []
    if failed or errors or missing:
        lines += ["### Godot cases that did not pass", ""]
    if failed:
        lines += ["| Case | Status | Exit | First error |", "|---|---|---|---|"]
    for row in failed:
        reason = first_error(row, directory).replace("|", "\\|").replace("`", "'")
        lines.append(f"| {row.get('name')} | {row.get('status')} | {row.get('returncode')} | {reason} |")
    lines += ["", *(f"- Runner error: {value[:300]}" for value in errors)] if errors else []
    if missing:
        lines += ["", f"- Not run: {len(missing)} assigned cases, first {missing[0]}"]
    return "\n".join(lines) + "\n" if lines else ""


def publish_failure_summary(report: dict, directory: Path) -> None:
    text = failure_summary(report, directory)
    if not text:
        return
    print(text, flush=True)
    target = os.environ.get("GITHUB_STEP_SUMMARY")
    if target:
        try:
            with open(target, "a", encoding="utf-8") as output:
                output.write(text)
        except OSError as error:
            print(f"Job summary unavailable: {error}", flush=True)


CONSOLE_CHARACTERS = 200_000


def console_excerpt(output: str) -> str:
    """The full log is retained as evidence; hundreds of megabytes do not belong on the CI console."""
    if len(output) <= CONSOLE_CHARACTERS:
        return output
    half = CONSOLE_CHARACTERS // 2
    return (output[:half] + f"\n[... {len(output) - 2 * half} characters are only in the retained log ...]\n" + output[-half:])


def mark_incomplete(report: dict, remaining: list[Case], *, reason: str, admission: dict | None = None) -> None:
    report.update(status="failed", completed=False, incomplete_cases=[case.name for case in remaining],
                  incomplete_reason=reason)
    if admission is not None:
        report["aggregate_admission"] = admission


def admit_case(budget: scheduling.ExecutionBudget, case: Case, report: dict,
               remaining: list[Case], path: Path, *, readback: bool = True) -> bool:
    admission = budget.admission(case.timeout, readback=readback)
    if admission["admitted"]:
        return True
    mark_incomplete(report, remaining, reason="aggregate_execution_budget_exhausted", admission=admission)
    write_json(path, report)
    print(f"INCOMPLETE: cannot admit {case.name}'s full watchdog and evidence reserve; "
          f"{len(remaining)} assigned cases remain; {admission}", flush=True)
    return False


def case_command(godot: str, case: Case, platform: str = sys.platform) -> list[str]:
    command = [godot]
    if case.requires_display:
        # Match the project's compatibility renderer. On Linux, Xvfb supplies
        # the display and Mesa supplies software OpenGL in GitHub-hosted CI.
        command += ["--rendering-method", "gl_compatibility", "--audio-driver", "Dummy"]
        if platform.startswith("linux"):
            command += ["--display-driver", "x11"]
        elif platform == "win32" and case.name in architecture_context.GRAPHICAL_CASES:
            # Existing qualification callers carry their own exact driver in
            # Case.flags. Supply ANGLE for the registered Windows graphics cases.
            command += ["--rendering-driver", "opengl3_angle"]
        if (case.name in architecture_context.PUBPRES_STOCK_GRAPHICAL_CASES or restart_context.registered(case.name)
                or case.name == "test_workbench_persistent_reflow"):
            command += ["--render-thread", "safe"]
    else:
        command.append("--headless")
    command = [*command, "--path", str(ROOT / "godot"), *case.flags]
    if case.name == "test_wave_hybrid_canvas":
        command += ["--", "--workbench", "--wave-hybrid"]
    return command


def _bounded_file_tail(handle, byte_limit: int) -> tuple[bytes, bool]:
    handle.seek(0, os.SEEK_END)
    size = handle.tell()
    handle.seek(max(0, size - byte_limit))
    return handle.read(byte_limit), size > byte_limit


def _tail(path: Path, lines: int = 60) -> str:
    """Bound the timeout console excerpt without replacing the retained full log."""
    with path.open("rb") as handle:
        data, truncated = _bounded_file_tail(handle, 256 * 1024)
    prefix = "[tail capped at 262144 bytes]\n" if truncated else ""
    return prefix + "\n".join(data.decode("utf-8", errors="replace").splitlines()[-lines:])


def _snapshot_command(command: list[str], *, timeout: int = 12) -> str:
    heading = f"$ {command!r}\n"
    try:
        # File-backed capture avoids unlimited in-memory output and inherited-pipe
        # waits when a timed-out debugger or PowerShell command has descendants.
        with tempfile.TemporaryFile() as stdout, tempfile.TemporaryFile() as stderr:
            options = (
                {"creationflags": subprocess.CREATE_NEW_PROCESS_GROUP}
                if sys.platform == "win32" else {"start_new_session": True}
            )
            process = subprocess.Popen(command, stdout=stdout, stderr=stderr, **options)
            try:
                process.wait(timeout=timeout)
                status = f"exit={process.returncode}\n"
            except subprocess.TimeoutExpired:
                status = f"SNAPSHOT UNAVAILABLE: TimeoutExpired after {timeout}s\n"
                _kill_process_tree(process, wait_seconds=2)
            out, out_truncated = _bounded_file_tail(stdout, 64000)
            err, err_truncated = _bounded_file_tail(stderr, 16000)
            if out_truncated or err_truncated:
                status += "[snapshot output capped at 64000 stdout / 16000 stderr bytes]\n"
            output = (out + err).decode("utf-8", errors="replace").replace("\r\n", "\n")
            return heading + status + output
    except OSError as error:
        return heading + f"SNAPSHOT UNAVAILABLE: {type(error).__name__}: {error}\n"


def _capture_timeout_snapshot(pid: int, path: Path, log_path: Path, elapsed: float) -> None:
    """Best-effort, bounded and non-fatal: preserve evidence *before* termination."""
    parts = [
        f"PID: {pid}\nElapsed before snapshot: {elapsed:.3f}s\n"
        f"Full test log: {log_path}\nLast 60 lines before termination:\n{_tail(log_path)}\n",
    ]
    if sys.platform == "win32":
        # The official console Godot wrapper owns a kill-on-close job containing
        # its engine child. Capture both wrapper and children before taskkill /T.
        script = (
            "$rootId=" + str(pid) + "; "
            "$procs=Get-CimInstance Win32_Process; "
            "$ids=@($rootId); "
            "for($i=0;$i -lt 5;$i++){"
            "$ids=@($ids + @($procs | Where-Object { $ids -contains $_.ParentProcessId }"
            " | ForEach-Object ProcessId)) | Sort-Object -Unique }; "
            "$procs | Where-Object { $ids -contains $_.ProcessId }"
            " | Format-List ProcessId,ParentProcessId,Name,CommandLine; "
            "foreach($id in $ids){ $p=Get-Process -Id $id -ErrorAction SilentlyContinue; "
            "if($null -eq $p){continue}; "
            "$p | Select-Object Id,ProcessName,CPU,StartTime | Format-List; "
            "try { foreach($thread in $p.Threads){ "
            "$wait='not waiting'; "
            "if($thread.ThreadState -eq [System.Diagnostics.ThreadState]::Wait){ "
            "try {$wait=$thread.WaitReason} catch {$wait='unavailable: '+$_.Exception.Message} }; "
            "[pscustomobject]@{ProcessId=$id;ThreadId=$thread.Id;State=$thread.ThreadState;"
            "WaitReason=$wait;CPU=$thread.TotalProcessorTime} | Format-List "
            "} } catch { Write-Output ('THREAD SNAPSHOT UNAVAILABLE: '+$_.Exception.Message) } }"
        )
        parts.append(_snapshot_command(["powershell", "-NoProfile", "-NonInteractive", "-Command", script]))
        parts.append("Native stack text: unavailable without a preinstalled debugger; process/thread snapshot retained. "
                     "See the separate diagnostic directory for the independent Windows minidump attempt.\n")
    else:
        # run_case starts an owned session, so this includes the engine root and
        # any same-session descendants rather than only the launcher PID.
        parts.append(_snapshot_command([
            "ps", "--forest", "-s", str(pid), "-o", "pid,ppid,pgid,sid,stat,etime,wchan:32,args",
        ]))
        parts.append(_snapshot_command([
            "ps", "-T", "-p", str(pid), "-o", "pid,tid,stat,etime,wchan:32,comm",
        ]))
        # This may fail under Yama ptrace restrictions. Record that refusal;
        # never let evidence collection promote a timeout to a pass.
        if shutil.which("gdb"):
            debugger = ["gdb", "-q", "-n", "-batch", "-p", str(pid),
                        "-ex", "set pagination off", "-ex", "thread apply all bt 12"]
            # GitHub Ubuntu may enable Yama ptrace_scope=1. sudo -n is
            # available on hosted runners; refusal stays explicit evidence.
            if shutil.which("sudo"):
                debugger = ["sudo", "-n", *debugger]
            parts.append(_snapshot_command(debugger))
        else:
            parts.append("Native stack capture: gdb not installed; process wait-channel snapshot retained.\n")
    try:
        path.write_text("\n".join(parts), encoding="utf-8")
    except OSError as error:
        print(f"Cannot write timeout snapshot {path}: {error}", flush=True)


def _kill_process_tree(process: subprocess.Popen, *, wait_seconds: int = 10) -> None:
    if sys.platform == "win32":
        # Windows Godot launches a console wrapper plus an engine child. Its
        # kill-on-close job and taskkill /T cover both processes.
        try:
            killer = subprocess.Popen(
                ["taskkill", "/PID", str(process.pid), "/T", "/F"],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            )
            try:
                killer.wait(timeout=wait_seconds)
            except subprocess.TimeoutExpired:
                killer.kill()
                try:
                    killer.wait(timeout=2)
                except subprocess.TimeoutExpired:
                    print("taskkill did not exit after termination", flush=True)
        except OSError as error:
            print(f"Cannot terminate process tree for PID {process.pid}: {error}", flush=True)
    else:
        try:
            os.killpg(os.getpgid(process.pid), signal.SIGKILL)
        except ProcessLookupError:
            pass
    if process.poll() is None:
        process.kill()
    try:
        process.wait(timeout=wait_seconds)
    except subprocess.TimeoutExpired:
        process.kill()
        try:
            process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            print(f"Timed-out Godot PID {process.pid} did not exit after SIGKILL", flush=True)


def cleanup_case_profile(profile: Path, *, expected_identity: tuple[int, int], wait_seconds: float = 10.0) -> dict:
    """Bound deletion of only this generated profile; retain a real refusal."""
    started = _cleanup_clock()
    target = profile.absolute()
    record = {"path": str(target), "status": "failed", "error": None}
    if target.parent != Path(tempfile.gettempdir()).resolve() or not target.name.startswith("cybersand-godot-profile-"):
        record["error"] = "Refusing cleanup outside the generated Godot profile directory"
        return record
    deadline = started + wait_seconds
    while True:
        try:
            if target.is_symlink() or target.is_junction() or target.resolve() != target:
                record["error"] = "Generated profile became a redirected path; refusing removal"
                break
            current = target.stat()
            if (current.st_dev, current.st_ino) != expected_identity:
                record["error"] = "Generated profile directory identity changed; refusing removal"
                break
            shutil.rmtree(target)
            record.update(status="removed", error=None)
            break
        except OSError as error:
            if isinstance(error, FileNotFoundError) and not target.exists():
                record.update(status="removed", error=None)
                break
            record["error"] = f"{type(error).__name__}: {error}"
            remaining = deadline-_cleanup_clock()
            if remaining <= 0:
                break
            _cleanup_sleep(min(0.02, remaining))
    record["seconds"] = round(_cleanup_clock()-started, 6)
    return record


@dataclass(frozen=True)
class ReadbackContract:
    """Explicit per-fixture requirements for the same bounded parent gate."""

    label: str
    prefix: str
    verifier: str
    result_suffix: str
    required_values: tuple[tuple[str, object], ...]
    control_counts: tuple[tuple[str, int], ...]
    minimum_values: tuple[tuple[str, int], ...] = ()
    arguments: tuple[str, ...] = ()
    embedded_marker: str = ""
    result_digest_field: str = "result_sha256"
    source_inputs: tuple[str, ...] = ()
    consumed_source_fields: tuple[tuple[str, str], ...] = ()
    verifier_digest_field: str = ""


POLICY_READBACK_INPUTS = (
    "tools/ci/execution_policy.py", "tools/ci/play_execution_contract.py",
    "godot/tests/support/ci_execution_policy.json", "godot/tests/support/ci_execution_policy.gd",
)


LIFE010_READBACK = ReadbackContract(
    "LIFE010", "test_play_life010_", "tools/ci/verify_play_life010.py", "life010",
    (("failures", 0), ("real_lifetimes", 2), ("rejected_deliveries", 5),
     ("native_commits", 2), ("lease_valid_cancellations", 1)),
    (("adverse_controls", 21),),
    source_inputs=POLICY_READBACK_INPUTS,
)
INPUT011_READBACK = ReadbackContract(
    "INPUT011", "test_play_input011_", "tools/ci/verify_play_input011.py", "input011",
    (("status", "passed"), ("production_transitions", 6), ("actual_bypass_negatives", 1),
     ("physical_devices_qualified", False), ("graphical_qualification", False)),
    (("adverse_controls", 23), ("process_adverse_controls", 5)),
    minimum_values=(("completed_held_steps", 21), ("completed_fresh_steps", 21)),
    arguments=("--rig", "{rig}"), embedded_marker="PLAY_INPUT011_RESULT ",
    result_digest_field="raw_result_sha256",
    source_inputs=("godot/tests/play_input011_authority_case.gd", "godot/scripts/main.gd",
                   "godot/scripts/microscenario_panel.gd", "godot/tests/test_play_input011_{rig}.gd",
                   "godot/tests/play_life001_shared_host_case.gd") + POLICY_READBACK_INPUTS,
    consumed_source_fields=(("fixture_sha256", "godot/tests/play_input011_authority_case.gd"),
                            ("main_sha256", "godot/scripts/main.gd"),
                            ("panel_sha256", "godot/scripts/microscenario_panel.gd")),
    verifier_digest_field="verifier_sha256",
)
LIFE011_READBACK = ReadbackContract(
    "LIFE011", "test_play_life011_", "tools/ci/verify_play_life011.py", "life011",
    (("failures", 0), ("presets", 8), ("constructions", 8), ("resets", 8),
     ("retired_graphs", 16), ("nonneutral_completed_physical_samples", 72),
     ("old_owner_refusals", 8), ("old_generation_refusals", 8),
     ("fresh_observation_admissions", 8), ("unsupported_oil_refusals", 8),
     ("inertial_radius_refusals", 3), ("waits", 75),
     ("graphical_qualification", False), ("physical_device_qualification", False)),
    # Original 37 controls plus exact envelope length, five new-liquid
    # assignment substitutions and the stale PressureFlow repair-budget control.
    (("adverse_controls", 44),), arguments=("--platform", "{platform}"),
    source_inputs=("godot/tests/play_life011_solver_case.gd",
                   "godot/scripts/liquid_comparison_panel.gd",
                   "godot/tests/test_play_life011_{rig}.gd",
                   "godot/tests/play_life001_shared_host_case.gd",
                   "tools/lcb/policy_contract.py", "tools/lcb/inertial_parameter_contract.py",
                   "docs/reference/liquid-solver-capability-matrix.json",
                   "native/include/cybersand/material.hpp",
                   "native/include/cybersand/interaction_rules.hpp") + POLICY_READBACK_INPUTS,
)
READBACK_RIGS = ("stuntbuggy", "trialsbike", "acrobat", "arcadelander", "jetbarrel")
# A subsequent fixture adds one contract and its explicit source dependencies;
# it does not implement another process runner or weaken the current contracts.
READBACK_CONTRACTS = (LIFE010_READBACK, INPUT011_READBACK, LIFE011_READBACK)


def case_readback_contract(case: Case) -> ReadbackContract | None:
    for contract in READBACK_CONTRACTS:
        if case.name in {contract.prefix + rig for rig in READBACK_RIGS}:
            return contract
    # Keep LIFE010's existing public prefix behavior. INPUT011's separate
    # legacy-controller test is deliberately outside the five-rig contract.
    return LIFE010_READBACK if case.name.startswith(LIFE010_READBACK.prefix) else None


def readback_source_identity(source: str, relative: str, label: str, timeout: float | None = None) -> dict:
    """Bind actual and canonical source bytes without erasing CRLF identity."""
    if not re.fullmatch(r"[0-9a-f]{40}", source):
        raise ValueError(label + " verifier requires an exact source commit")
    timeout = execution_policy.watchdog_seconds("operation_seconds") if timeout is None else timeout
    actual = (ROOT / relative).read_bytes()
    canonical = subprocess.check_output(["git", "show", source + ":" + relative], cwd=ROOT, timeout=timeout)
    # Git's canonical text is LF; a Windows checkout may use CRLF. Keep both
    # identities so permitted checkout conversion never erases actual bytes.
    if actual.replace(b"\r\n", b"\n") != canonical:
        raise ValueError(label + " verifier differs from its source commit: " + relative)
    return {"path": relative, "source_revision": source,
            "actual_sha256": hashlib.sha256(actual).hexdigest(),
            "canonical_sha256": hashlib.sha256(canonical).hexdigest()}


def life010_verifier_identity(source: str) -> dict:
    """Retained LIFE010 API for its source-bound verifier identity."""
    return readback_source_identity(source, LIFE010_READBACK.verifier, "LIFE010")


def verify_case_evidence(case: Case, record: dict, output_dir: Path, source: str,
                         contract: ReadbackContract, *, verifier_identity=None) -> dict:
    """Reduce original evidence within its independently recorded watchdog."""
    started = time.perf_counter()
    allowance = execution_policy.watchdog_seconds("operation_seconds")
    result = {"status": "failed", "timeout_seconds": allowance, "returncode": None,
              "seconds": 0.0, "error": None}
    def remaining() -> float:
        available = allowance - (time.perf_counter() - started)
        if available <= 0:
            raise ValueError(contract.label + " readback exhausted its execution allowance before execution")
        return available

    verifier_log = None
    try:
        directory = output_dir / (case.name + "-readback")
        directory.mkdir(exist_ok=False)
        receipt = directory / "engine-process.json"
        write_json(receipt, record)
        reduced = directory / "verified.json"
        rig = case.name.removeprefix(contract.prefix)
        inputs = {"process": receipt, "log": output_dir / record["log"]}
        if contract.embedded_marker:
            marker = contract.embedded_marker.encode("utf-8")
            payloads = [line[len(marker):] for line in inputs["log"].read_bytes().splitlines()
                        if line.startswith(marker)]
            if len(payloads) != 1:
                raise ValueError(contract.label + " original raw result inventory is incomplete")
            inputs["result"] = directory / "raw-result.json"
            # Retain the exact log payload bytes; no parse/reformat/relabel.
            inputs["result"].write_bytes(payloads[0])
            result["raw_result"] = inputs["result"].relative_to(output_dir).as_posix()
        else:
            inputs["result"] = output_dir / (case.name + "-artifacts") / (rig + "-" + contract.result_suffix + ".json")
        expected_hashes = {name: sha256(path) for name, path in inputs.items()}
        result["input_sha256"] = expected_hashes
        result["verifier_identity"] = (verifier_identity(source) if verifier_identity else
            readback_source_identity(source, contract.verifier, contract.label, remaining()))
        source_inputs = {path.format(rig=rig): readback_source_identity(
            source, path.format(rig=rig), contract.label, remaining()) for path in contract.source_inputs}
        if source_inputs:
            result["source_input_identity"] = source_inputs
        command = [sys.executable, str(ROOT / contract.verifier),
                   "--result", str(inputs["result"].resolve()),
                   "--log", str(inputs["log"].resolve()),
                   "--process-json", str(receipt.resolve()), "--source", source,
                   *(argument.format(rig=rig, platform="Windows" if sys.platform == "win32" else "Linux")
                     for argument in contract.arguments),
                   "--self-test", "--output", str(reduced.resolve())]
        result["command"] = command
        result["receipt"] = receipt.relative_to(output_dir).as_posix()
        result["receipt_sha256"] = sha256(receipt)
        result["output"] = reduced.relative_to(output_dir).as_posix()
        verifier_log = directory / "verifier-output.txt"
        with verifier_log.open("w", encoding="utf-8") as log:
            process = subprocess.run(command, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT, timeout=remaining())
        result["returncode"] = process.returncode
        if process.returncode != 0:
            raise ValueError(contract.label + " raw-evidence verifier failed")
        evidence = json.loads(reduced.read_text(encoding="utf-8"))
        if not isinstance(evidence, dict):
            raise ValueError(contract.label + " independent result is not an object")
        if any(evidence.get(contract.result_digest_field if name == "result" else name + "_sha256") != digest
               for name, digest in expected_hashes.items()):
            raise ValueError(contract.label + " independent input digest mismatch")
        if any(sha256(inputs[name]) != digest for name, digest in expected_hashes.items()):
            raise ValueError(contract.label + " original input changed during readback")
        if sha256(ROOT / contract.verifier) != result["verifier_identity"]["actual_sha256"]:
            raise ValueError(contract.label + " verifier changed during readback")
        if any(sha256(ROOT / path) != identity["actual_sha256"] for path, identity in source_inputs.items()):
            raise ValueError(contract.label + " source input changed during readback")
        if contract.verifier_digest_field and evidence.get(contract.verifier_digest_field) != result["verifier_identity"]["actual_sha256"]:
            raise ValueError(contract.label + " independent verifier digest mismatch")
        if contract.consumed_source_fields:
            consumed = evidence.get("consumed_source_sha256", {})
            if not isinstance(consumed, dict) or consumed != {
                    field: source_inputs[path]["canonical_sha256"] for field, path in contract.consumed_source_fields}:
                raise ValueError(contract.label + " independent consumed source digest mismatch")
        for field, count in contract.control_counts:
            controls = evidence.get(field, [])
            if not isinstance(controls, list) or not all(isinstance(row, dict) for row in controls):
                raise ValueError(contract.label + " independent control inventory is malformed")
            if not (len(controls) == count and len({row["name"] for row in controls}) == count
                    and all(row.get("rejected_for") for row in controls)):
                raise ValueError(contract.label + " independent result/control inventory is incomplete")
        if not (evidence.get("source_revision") == source and evidence.get("rig") == rig
                and all(evidence.get(field) == value for field, value in contract.required_values)
                and all(type(evidence.get(field)) is int and evidence[field] >= value
                        for field, value in contract.minimum_values)):
            raise ValueError(contract.label + " independent result/control inventory is incomplete")
        result["output_sha256"] = sha256(reduced)
        result["status"] = "passed"
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        result["error"] = f"{type(error).__name__}: {error}"
    try:
        if verifier_log is not None and verifier_log.is_file():
            result["verifier_log"] = verifier_log.relative_to(output_dir).as_posix()
            result["verifier_log_sha256"] = sha256(verifier_log)
    except OSError as error:
        result["status"] = "failed"
        result["error"] = result["error"] or f"{type(error).__name__}: {error}"
    result["seconds"] = round(time.perf_counter() - started, 6)
    if result["seconds"] > allowance:
        result["status"] = "failed"
        result["error"] = result["error"] or contract.label + " readback exceeded its execution allowance"
    return result


def verify_life010_case(case: Case, record: dict, output_dir: Path, source: str) -> dict:
    """Retained LIFE010 entry point and original engine-receipt semantics."""
    return verify_case_evidence(case, record, output_dir, source, LIFE010_READBACK,
                                verifier_identity=life010_verifier_identity)


def context_case_kwargs(case: Case, contexts: dict, results: list[dict]) -> dict:
    if case.name not in contexts:
        return {}
    # run_case's env is complete, so preserve PATH and the source/runtime
    # identity before applying the component's isolated evidence/profile paths.
    kwargs = {"env": {**os.environ, **contexts[case.name]},
              "failed_context_producers": tuple(architecture_context.failed_dependencies(case.name, results))}
    if restart_context.registered(case.name):
        kwargs["restart_writer"] = next((row for row in results
            if row.get("name") == restart_context.writer_name(case.name) and row.get("role") == "case"), None)
    if mainline_feature_context.registered(case.name):
        kwargs["observe_process_tree"] = True
        dependencies = mainline_feature_context.DEPENDENCIES.get(case.name, ())
        kwargs["mainline_writer"] = next((row for row in results
            if row.get("name") in dependencies and row.get("role") == "case"), None)
    if water_dynamics_context.registered(case.name):
        kwargs["observe_process_tree"] = True
    if creative_gallery_context.registered(case.name):
        kwargs["observe_process_tree"] = True
        dependencies = creative_gallery_context.DEPENDENCIES.get(case.name, ())
        kwargs["creative_gallery_writer"] = next((row for row in results
            if row.get("name") in dependencies and row.get("role") == "case"), None)
    return kwargs


PROFILE_DIRECTORIES = {"APPDATA": "roaming", "LOCALAPPDATA": "local",
                       "XDG_DATA_HOME": "data", "XDG_CONFIG_HOME": "config",
                       "XDG_CACHE_HOME": "cache"}


def isolated_engine_environment(profile: Path, overrides: dict | None = None) -> dict[str, str]:
    """Fresh defaults, retaining deliberately supplied producer/reopen profiles.

    A complete copy of os.environ is not an explicit profile: inherited owner
    directories are replaced. Registered component overrides share their own
    data/config/cache roots, while independent cases and import remain isolated.
    """
    inherited = os.environ
    result = dict(inherited if overrides is None else overrides)
    for key, name in PROFILE_DIRECTORIES.items():
        explicit = overrides.get(key) if overrides is not None else None
        destination = (Path(explicit) if explicit and explicit != inherited.get(key)
                       else profile / name).resolve()
        destination.mkdir(parents=True, exist_ok=True)
        result[key] = str(destination)
    return result


# Cases may overlap only while their engines run. Everything Python does before and
# after is serial, so fixtures, receipts and evidence adapters never race.
_BOOKKEEPING = threading.RLock()
SHADER_CACHE_VARIABLE = "CYBERSAND_GODOT_SHADER_CACHE"


@contextmanager
def _overlap_allowed():
    _BOOKKEEPING.release()
    try:
        yield
    finally:
        _BOOKKEEPING.acquire()


def _shader_directory(env: dict[str, str]) -> Path:
    project = re.search(r'^config/name="([^"]+)"$', (ROOT / "godot/project.godot").read_text(encoding="utf-8"), re.M)
    if project is None:
        raise RuntimeError("Godot project has no name")
    base = Path(env["APPDATA"]) / "Godot" if sys.platform == "win32" else Path(env["XDG_DATA_HOME"]) / "godot"
    return base / "app_userdata" / project.group(1) / "shader_cache"


def _copy_missing(source: Path, target: Path) -> list[Path]:
    added = []
    for path in source.rglob("*.cache") if source.is_dir() else ():
        destination = target / path.relative_to(source)
        if not destination.exists():
            destination.parent.mkdir(parents=True, exist_ok=True)
            partial = destination.with_suffix(".partial")
            shutil.copyfile(path, partial)
            os.replace(partial, destination)
            added.append(destination)
    return added


def run_case(*args, **kwargs) -> tuple[dict, bool]:
    with _BOOKKEEPING:
        return _run_case(*args, **kwargs)


def _run_case(godot: str, case: Case, output_dir: Path, role: str, *,
             env: dict[str, str] | None = None,
             failed_context_producers: tuple[str, ...] = (),
             restart_writer: dict | None = None,
             mainline_writer: dict | None = None,
             creative_gallery_writer: dict | None = None,
             observe_process_tree: bool = False) -> tuple[dict, bool]:
    log_path = output_dir / (case.name + ".log")
    snapshot_path = output_dir / (case.name + ".timeout-diagnostics.txt")
    command = case_command(godot, case)
    if case.name in ("test_persistent_areas_ordinary_launcher", "test_web_authored_workbench"):
        command.extend(("--", "--workbench"))
    elif case.name == "test_workbench_presentation_submission":
        # This suite ships the official engine. The custom atomic-engine campaign
        # invokes the same fixture with its separate engine admission assertions.
        evidence = (output_dir / (case.name + "-artifacts")).resolve()
        command.extend(("--", "--stock-held-limb-placement", "--submission-evidence=" + str(evidence / "receipt.json")))
    elif case.name in PERSISTENT_PROFILE_CASES:
        # Each child starts with a new isolated profile. The dedicated GEN-006
        # campaign also runs the paired fresh-process reopens and crash matrix.
        evidence = (output_dir / (case.name + "-artifacts")).resolve()
        evidence.mkdir(parents=True, exist_ok=True)
        profile = tempfile.mkdtemp(prefix="profile-", dir=evidence)
        if case.name == "test_workbench_persistent_reflow":
            command.extend(("--", "--persistent-start-paused", "--persistent-profile=" + profile,
                            "--wb-evidence=" + str(evidence)))
        else:
            command.extend(("--", "--persistent-start-paused", "--persistent-test-mode=write",
                            "--persistent-test-workers=1", "--persistent-profile=" + profile,
                            "--persistent-evidence=" + str(evidence)))
        if case.name in {"test_persistent_areas_workbench", "test_persistent_area_owner_timeout"}:
            command.append("--persistent-cache-off")
        if case.name == "test_persistent_area_ramcache":
            command.extend(("--ramcache-hot-samples=2", "--ramcache-warm-samples=2"))
    if restart_context.registered(case.name):
        command.extend(restart_context.prepare(case.name, env, restart_writer))
    print(f"Running {case.name}, timeout {case.timeout}s: {command}", flush=True)
    started = time.perf_counter()
    # Parent admission uses this clock, whose resolution may differ from
    # perf_counter on supported Windows Python versions. Observe both clocks
    # directly; a wall-time report cannot reconstruct missing parent custody.
    started_monotonic = time.monotonic()
    timed_out = False
    returncode = None
    launch_error = None
    pid = None
    timeout_observed = None
    timeout_diagnostic_error = None
    capture_error = None
    timeout_kind = None
    windows_owner = None
    process = None
    process_retirement = None
    profile_cleanup = None
    resources = {"available": False, "scope": "direct_process_only"}
    engine_observer = None
    engine_observer_error = None
    tree_observer = None
    tree_observer_error = None
    tree_interval = None
    tree_case_offset = None
    tree_next_sample = 0.0
    def observe_resources(observed_pid):
        nonlocal resources, tree_next_sample, tree_observer_error
        observation = execution_telemetry.observe_process(observed_pid)
        if observation["available"]:
            resources = observation
        if engine_observer is not None:
            engine_observer.sample(observed_pid)
        if tree_observer is not None:
            now = time.monotonic()
            if now >= tree_next_sample:
                try:
                    tree_observer.sample()
                    tree_next_sample = now + tree_interval
                except Exception as error:
                    # The observer cannot suppress the original monitor or cleanup.
                    tree_observer_error = type(error).__name__ + ": " + str(error)
                    tree_next_sample = math.inf
    # Let graphical fixtures retain their raw captures beside the process log.
    # This is per-process test evidence, never production-frame instrumentation.
    profile = Path(tempfile.mkdtemp(prefix="cybersand-godot-profile-")).resolve()
    profile_stat = profile.stat()
    profile_identity = (profile_stat.st_dev, profile_stat.st_ino)
    process_env = isolated_engine_environment(profile, env)
    process_env["CYBERSAND_TEST_ARTIFACT_DIR"] = str(
        (output_dir / (case.name + "-artifacts")).resolve()
    )
    if case.name == "test_wave_hybrid_canvas":
        # The ordinary Water Lab route loads the permanent exact showcase.
        # Keep the fixture's original 300-tick horizon and per-case captures;
        # inherited diagnostic overrides cannot shorten or replace the case.
        process_env.update(WAVE_HYBRID_CANVASES="wave-hybrid-eval", WAVE_HYBRID_TICKS="300",
                           WAVE_HYBRID_OUTPUT=process_env["CYBERSAND_TEST_ARTIFACT_DIR"])
    historical_input = pixelboats_historical_context.prepare(case.name, process_env, output_dir, ROOT)
    mainline_before = None
    if mainline_feature_context.registered(case.name):
        observe_process_tree = True
        mainline_before = mainline_feature_context.begin(case.name, process_env, output_dir, ROOT)
    water_before = None
    if water_dynamics_context.registered(case.name):
        observe_process_tree = True
        water_before = water_dynamics_context.begin(case.name, process_env, output_dir, ROOT)
    creative_gallery_before = None
    if creative_gallery_context.registered(case.name):
        observe_process_tree = True
        creative_gallery_before = creative_gallery_context.begin(
            case.name, process_env, output_dir, ROOT, writer=creative_gallery_writer)
    m5_original_before = None
    if m5_original_context.registered(case.name):
        m5_original_before = m5_original_context.begin(case.name, process_env, output_dir, ROOT)
    if whole_name(case.name) in {"test_megaflora_app", "test_megaflora002_app",
                     "test_megaflora_performance_app", "test_material_convergence_legacy_app"}:
        # Their source/native pins have already been admitted by the external
        # build provenance check. Retain the fixtures' original observations
        # and rendered captures; do not select shorter scenes or new horizons.
        process_env["MEGAFLORA_APP_EVIDENCE_DIR"] = process_env["CYBERSAND_TEST_ARTIFACT_DIR"]
    if restart_context.registered(case.name):
        restart_context.configure_environment(case.name, process_env)
    if (case.name in {"test_workbench_running_workshop", "test_workbench_water_composition"}
            or case.name in architecture_context.PUBPRES_STOCK_GRAPHICAL_CASES):
        # These standalone scripts bypass the evaluator launcher. Admit the
        # registered owner settings and keep each process's own evidence.
        selectors = runpy.run_path(str(ROOT / "tools/pubpres_mainline/common.py"))["SELECTORS"]
        evidence = Path(process_env["CYBERSAND_TEST_ARTIFACT_DIR"])
        evidence.mkdir(parents=True, exist_ok=True)
        userdata = tempfile.mkdtemp(prefix="userdata-", dir=evidence)
        process_env.update(selectors)
        process_env.update({key: userdata for key in PROFILE_DIRECTORIES})
        if case.name in architecture_context.FULL_IMAGE_HISTORY_SLOTS:
            process_env["CYBERSAND_DIAG_FULL_IMAGE_SLOTS"] = str(architecture_context.FULL_IMAGE_HISTORY_SLOTS[case.name])
        if case.name == "test_workbench_running_workshop":
            process_env["CYBERSAND_WORKSHOP_VISIBILITY_OUTPUT"] = str(evidence / "workshop.json")
        elif case.name == "test_workbench_presentation_submission":
            process_env.update(CYBERSAND_ENGINE_RENDER_LOOKAHEAD="", CYBERSAND_DIAG_WATER_COMPOSITION="0")
        elif case.name == "test_material_staging_reachability":
            # Registered positive algorithm; the shared fixture still honors
            # explicit standalone stage runs with identical pixel assertions.
            process_env["CYBERSAND_DIAG_MATERIAL_RETIREMENT_SOURCE"] = "target"
            process_env["CYBERSAND_MATERIAL_STAGING_REACHABILITY_OUTPUT"] = str(evidence / "receipt.json")
        elif case.name in architecture_context.WORKBENCH_WATER_GRAPHICAL_CASES:
            process_env["CYBERSAND_WATER_COMPOSITION_OUTPUT"] = str(evidence / "receipt.json")
            if case.name == "test_workbench_water_composition_native":
                # Observe the original startup deadline without selecting a new
                # rendering/step route or quitting before the fixture completes.
                process_env.update(
                    CYBERSAND_LAUNCH_READY_RECEIPT=str(evidence / "launch-ready.json"),
                    CYBERSAND_LAUNCH_QUIT_AFTER_READY="0",
                )
    if case.name in WORKBENCH_DISPLAY:
        evidence = Path(process_env["CYBERSAND_TEST_ARTIFACT_DIR"])
        evidence.mkdir(parents=True, exist_ok=True)
        process_env.update(CYBERSAND_MATERIAL_PUBLICATION="blit", CYBERSAND_PACE_FILE=str(evidence / "pace.json"))
    if case.name == "test_workbench_sample_idle":
        # Exercise the experimental worker wait through its real opt-in switch.
        evidence = Path(process_env["CYBERSAND_TEST_ARTIFACT_DIR"])
        evidence.mkdir(parents=True, exist_ok=True)
        process_env.update(CYBERSAND_DIAG_WORKBENCH_SAMPLE_IDLE="1",
                           CYBERSAND_SAMPLE_IDLE_OUTPUT=str(evidence / "receipt.json"))
    if case.name in {"test_strata_owner_preference", "test_strata_optics_configuration"}:
        # The exact preset-count and independent quality assertions require a
        # fresh user profile. The dedicated integration campaign separately
        # reopens this same authored scene in a second process.
        evidence = Path(process_env["CYBERSAND_TEST_ARTIFACT_DIR"])
        evidence.mkdir(parents=True, exist_ok=True)
        userdata = tempfile.mkdtemp(prefix="userdata-", dir=evidence)
        process_env.update({key: userdata for key in PROFILE_DIRECTORIES})
        process_env.update(STRATA_PHASE="install", STRATA_EVIDENCE=str(evidence),
                           STRATA_REPORT=str(evidence / "result.json"),
                           STRATA3_TEST_ISOLATED_USERDATA="1")
    # Every graphical case starts from a private profile, so each one recompiled the same
    # shaders, for minutes on hosted Windows. Compiled programs are Godot's own cache, keyed
    # by exact shader source and driver, and hold no settings. Sharing is opt-in per host.
    shader_store = Path(os.environ[SHADER_CACHE_VARIABLE]) if case.requires_display and os.environ.get(SHADER_CACHE_VARIABLE) else None
    seeded_shaders = _copy_missing(shader_store, _shader_directory(process_env)) if shader_store else []
    with log_path.open("w", encoding="utf-8") as log, ExitStack() as fixtures:
        try:
            # This registered regression requires a real local HTTP service.
            # Keep its original Godot command, watchdog and strict diagnostics;
            # use the same fixture as the dedicated Art qualification runner.
            if case.name == "test_art_local_close":
                process_env["WB_ART_CLOSE_ENDPOINT"] = fixtures.enter_context(
                    run_art_local_close.loopback_fixture()
                )
            if sys.platform == "win32":
                windows_owner = WindowsCaseProcess()
                process = windows_owner.launch(command, ROOT, stdout=log,
                    stderr=subprocess.STDOUT, env=process_env)
            else:
                process = subprocess.Popen(command, cwd=ROOT, stdout=log,
                    stderr=subprocess.STDOUT, env=process_env, start_new_session=True)
            pid = process.pid
            if observe_process_tree:
                # Explicit diagnostic opt-in. Keep the original command,
                # monitor, deadline, termination and acceptance predicates.
                # Bind descendants by OS creation identity; launcher counters
                # never substitute for the actual Windows engine's counters.
                try:
                    import strata_process_metrics as tree_metrics
                    tree_interval = max(tree_metrics.SAMPLE_SECONDS,
                                        case.timeout / (tree_metrics.MAX_SAMPLES - 3))
                    tree_started = time.monotonic()
                    tree_case_offset = time.perf_counter() - started
                    tree_observer = tree_metrics.ProcessTree(pid, tree_started)
                except (OSError, RuntimeError, ValueError, ImportError) as error:
                    tree_observer_error = type(error).__name__ + ": " + str(error)
            if (sys.platform == "win32"
                    and (restart_context.registered(case.name) or creative_gallery_context.registered(case.name))
                    and command[0].casefold().endswith("_console.exe")):
                try:
                    engine_observer = restart_context.WindowsEngineObserver(command[0])
                except (OSError, RuntimeError, ValueError, ImportError) as error:
                    engine_observer_error = type(error).__name__ + ": " + str(error)
            def observe_timeout(now):
                nonlocal timeout_observed
                timeout_observed = now - started

            try:
                with _overlap_allowed():
                    timed_out, timeout_kind, capture_error = process_monitor.wait(
                        process, case.name, case.timeout, started, log_path,
                        output_dir / (case.name + "-diagnostics"),
                        on_timeout=observe_timeout, on_sample=observe_resources,
                    )
                if timed_out:
                    # Snapshot overhead is recorded separately from the time at
                    # which the independent monitor observed the failing limit.
                    log.flush()
                    try:
                        _capture_timeout_snapshot(pid, snapshot_path, log_path, timeout_observed)
                    except Exception as error:
                        timeout_diagnostic_error = f"{type(error).__name__}: {error}"
                        message = f"Timeout evidence unavailable for PID {pid}: {timeout_diagnostic_error}\n"
                        print(message, end="", flush=True)
                        try:
                            snapshot_path.write_text(message, encoding="utf-8")
                        except OSError:
                            pass
                    log.write(f"\nTIMEOUT ({timeout_kind}) after {timeout_observed:.3f}s; case limit {case.timeout}s\n")
                    log.flush()
                else:
                    returncode = process.returncode
            finally:
                # Observation failures and debugger refusal cannot bypass tree
                # cleanup. A timeout always remains a failing result.
                if windows_owner is None and (timed_out or process.poll() is None):
                    _kill_process_tree(process)
        except OSError as error:
            launch_error = str(error)
            log.write(f"\nLAUNCH ERROR: {launch_error}\n")
        finally:
            if windows_owner is not None:
                # Includes failures after creation but before assignment/resume.
                process = windows_owner.process
                if process is not None:
                    pid = process.pid
                process_retirement = windows_owner.retire()
            # Persist the original process outcome before fallible profile
            # removal. Cleanup refusal cannot erase a timed-out case receipt.
            log.flush()
            write_json(output_dir / (case.name + ".process.json"), {
                "name": case.name, "pid": pid, "command": command,
                "timed_out": timed_out, "timeout_kind": timeout_kind,
                "timeout_seconds": case.timeout, "timeout_observed": timeout_observed,
                "returncode": returncode, "launch_error": launch_error,
                "process_retirement": process_retirement, "profile": str(profile),
                "profile_identity": profile_identity,
            })
            if shader_store and returncode == 0:
                _copy_missing(_shader_directory(process_env), shader_store)
                for path in seeded_shaders:
                    path.unlink(missing_ok=True)
            if process_retirement is None or process_retirement["retired"]:
                try:
                    profile_cleanup = cleanup_case_profile(profile, expected_identity=profile_identity)
                except Exception as error:
                    profile_cleanup = {"path": str(profile), "status": "failed",
                        "error": f"{type(error).__name__}: {error}"}
            else:
                profile_cleanup = {"path": str(profile), "status": "retained",
                    "error": "Process retirement was not proven; profile remains untouched"}
    elapsed = time.perf_counter() - started
    elapsed_monotonic = time.monotonic() - started_monotonic
    output = log_path.read_text(encoding="utf-8", errors="replace")
    print(console_excerpt(output), end="", flush=True)
    diagnostic_error = case_diagnostic_error(case.name, output, returncode)
    skip_messages = [
        line for line in output.splitlines()
        if skip_notice(line)
    ]
    cleanup_failed = (profile_cleanup["status"] != "removed"
                      or (process_retirement is not None and (not process_retirement["retired"]
                          or process_retirement["parent_left_live_descendants"])))
    failed = timed_out or returncode != 0 or diagnostic_error or bool(skip_messages) or cleanup_failed
    if timed_out:
        status = "timeout"
    elif returncode != 0 or diagnostic_error or cleanup_failed:
        status = "failed"
    elif skip_messages:
        status = "skipped"
    else:
        status = "passed"
    process_status = status
    if failed_context_producers:
        # Still execute and retain the original consumer command/log. An
        # unsuccessful upstream run cannot qualify its consumer's context,
        # even if that process happens to accept a partial producer artifact.
        failed = True
        if status == "passed":
            status = "failed"
    tree_resources = None
    if observe_process_tree:
        tree_resources = (tree_observer.receipt() if tree_observer is not None else
                          {"available": False, "observation_errors": [tree_observer_error or "process_not_started"]})
        if tree_observer is not None and tree_observer_error:
            tree_resources["observation_errors"].append(tree_observer_error)
        tree_resources.update(schema="cybersand.cumulative-recovery.process-tree-observation.v1",
                              sample_interval_seconds=tree_interval,
                              sample_clock_origin="Sampler construction after subprocess launch",
                              case_elapsed_at_sampler_origin_seconds=tree_case_offset,
                              observer_wall_seconds_scope="Sampling only; excludes import, constructor and receipt construction",
                              original_acceptance_unchanged=True,
                              scope="Observed launched process and OS-bound descendants; CPU lower bounds and sampled working sets, no GPU attribution")
    record = {
        "name": case.name,
        "execution_policy": execution_policy.identity(),
        # Signal deaths and Windows exception statuses are not normal exits,
        # even if earlier assertions printed successfully before termination.
        "natural_completion": not timed_out and returncode is not None and 0 <= returncode <= 255,
        "resources": resources,
        "role": role,
        "status": status,
        "seconds": round(timeout_observed if timeout_observed is not None else elapsed, 3),
        "monotonic_seconds": round(elapsed_monotonic, 3),
        "diagnostic_seconds": round(elapsed - timeout_observed, 3) if timeout_observed is not None else 0.0,
        "timeout_seconds": case.timeout,
        "timeout_kind": timeout_kind,
        "returncode": returncode,
        "diagnostic_error": diagnostic_error,
        "launch_error": launch_error,
        "capture_error": capture_error,
        "process_retirement": process_retirement,
        "profile_cleanup": profile_cleanup,
        "skip_messages": skip_messages,
        "requires_display": case.requires_display,
        "command": command,
        "log": log_path.name,
        "log_sha256": sha256(log_path),
        "pid": pid,
        "engine_process": (engine_observer.result if engine_observer is not None else
                           {"available": False, "errors": [engine_observer_error]} if engine_observer_error else None),
        "application_profile": {key: process_env[key] for key in PROFILE_DIRECTORIES},
        "timeout_diagnostics": snapshot_path.name if timed_out and snapshot_path.exists() else None,
        "timeout_diagnostic_error": timeout_diagnostic_error,
        "last_progress": next(
            (line for line in reversed(output.splitlines()) if line.startswith("REGRESSION_PROGRESS ")),
            diagnostics.last_progress(output),
        ),
        "last_heartbeat": diagnostics.last_progress(output),
        "diagnostics": case.name + "-diagnostics" if (output_dir / (case.name + "-diagnostics")).exists() else None,
    }
    if observe_process_tree:
        record["process_tree_resources"] = tree_resources
    if historical_input is not None:
        record["historical_input"] = historical_input
    if failed_context_producers:
        record.update(process_status=process_status, failed_context_producers=list(failed_context_producers))
    if not failed and restart_context.registered(case.name):
        try:
            record["restart_evidence"] = restart_context.capture(case.name, record, process_env, output_dir, restart_writer)
        except (OSError, ValueError, KeyError, TypeError) as error:
            failed = True
            status = record["status"] = "failed"
            record["restart_error"] = f"{type(error).__name__}: {error}"
            print(record["restart_error"], flush=True)
    if not failed and mainline_before is not None:
        try:
            record["mainline_feature"] = mainline_feature_context.capture(
                case.name, record, output_dir, ROOT, mainline_before, mainline_writer)
        except (OSError, RuntimeError, ValueError, KeyError, TypeError) as error:
            failed = True
            status = record["status"] = "failed"
            record["mainline_feature_error"] = f"{type(error).__name__}: {error}"
            print(record["mainline_feature_error"], flush=True)
    if not failed and m5_original_before is not None:
        try:
            record["m5_original"] = m5_original_context.capture(
                case.name, record, output_dir, ROOT, m5_original_before)
        except (OSError, RuntimeError, ValueError, KeyError, TypeError) as error:
            failed = True
            status = record["status"] = "failed"
            record["m5_original_error"] = f"{type(error).__name__}: {error}"
            print(record["m5_original_error"], flush=True)
    for adapter, before, writer, key in (
            (water_dynamics_context, water_before, None, "water_dynamics"),
            (creative_gallery_context, creative_gallery_before, creative_gallery_writer, "creative_gallery")):
        if failed or before is None:
            continue
        try:
            record[key] = adapter.capture(case.name, record, output_dir, ROOT, before, writer=writer)
        except (OSError, RuntimeError, ValueError, KeyError, TypeError) as error:
            failed = True
            status = record["status"] = "failed"
            record[key + "_error"] = f"{type(error).__name__}: {error}"
            print(record[key + "_error"], flush=True)
    contract = case_readback_contract(case)
    if not failed and contract is not None:
        # The engine footer is necessary but insufficient for this adversarial
        # fixture. Preserve its original receipt, then require independent raw
        # packet/owner/deadline validation and all reason-specific controls.
        source = process_env.get("CYBERSAND_SOURCE_REVISION", "")
        with _overlap_allowed():
            record["independent_evidence"] = (verify_life010_case(case, dict(record), output_dir, source)
                if contract is LIFE010_READBACK else verify_case_evidence(case, dict(record), output_dir, source, contract))
        if record["independent_evidence"]["status"] != "passed":
            failed = True
            status = record["status"] = "failed"
    if failed:
        print(
            f"{case.name} {status}; elapsed={record['seconds']:.3f}s; exit={returncode}; "
            f"log={log_path}; snapshot={record['timeout_diagnostics']}",
            flush=True,
        )
        if timed_out:
            print("Last 60 log lines:\n" + _tail(log_path), flush=True)
    execution_telemetry.record_case(output_dir, record, output, root=ROOT)
    return record, failed


# Added to a finished row by the scheduler; the engine receipt sealed beside it predates them.
SCHEDULING_KEYS = frozenset({"overlapped", "overlapped_attempt", godot_shard_resume.KEY})
CASE_EVIDENCE_SUFFIXES = (".log", ".process.json", ".timeout-diagnostics.txt", "-artifacts", "-diagnostics", "-readback")


def set_aside(case: Case, output: Path) -> dict[str, str]:
    """Keep the overlapped attempt's evidence under its own name before the case runs alone."""
    moved = {}
    for suffix in CASE_EVIDENCE_SUFFIXES:
        source = output / (case.name + suffix)
        if source.exists():
            target = output / (case.name + ".overlapped" + suffix)
            for attempt in range(50):
                try:
                    os.replace(source, target)
                    break
                except PermissionError:  # A closing Windows handle or scanner; bounded.
                    if attempt == 49:
                        raise
                    time.sleep(0.1)
            moved[suffix] = target.name
    return moved


def execute_assigned(godot: str, output: Path, report: dict, path: Path, assigned: list[Case], contexts: dict,
                     budget: scheduling.ExecutionBudget, *, seal=lambda report: None, after_case=lambda case: None,
                     reused: dict[str, dict] | None = None, lanes: int = 1, keep_going: bool = True) -> bool:
    """Run every assigned case once and return whether the whole assignment was attempted.

    With one lane this is the original serial order. With more, headless single-process
    cases overlap up to that many measured cores; graphical, multi-process and
    timing-critical cases still run alone. Overlap may only save time, never decide a
    result: a case that fails while overlapped runs again alone, and that run is its result.
    """
    done = dict(reused or {})
    preflight = report["results"][:1]
    overlapped_failures: dict[str, dict] = {}

    def publish() -> None:
        report["results"] = [*preflight, *(done[case.name] for case in assigned if case.name in done)]
        seal(report)
        write_json(path, report)

    def remaining() -> list[Case]:
        return [case for case in assigned if case.name not in done]

    def execute(case: Case) -> tuple[dict, bool]:
        return run_case(godot, case, output, "case", **context_case_kwargs(case, contexts, report["results"]))

    def retired(case: Case, record: dict) -> bool:
        retirement = record.get("process_retirement")
        if retirement is None or retirement["retired"]:
            return True
        mark_incomplete(report, remaining(), reason="case_process_retirement_failed")
        write_json(path, report)
        return False

    def finish(case: Case, record: dict, failed: bool) -> bool:
        done[case.name] = record
        publish()
        if failed:
            # Annotate at once: nobody should wait for the rest of the shard to see it.
            print(f"::error title=Godot case failed::{case.name}: {first_error(record, output)}", flush=True)
        return retired(case, record)

    def alone(case: Case, overlapped: dict | None = None) -> bool:
        if not admit_case(budget, case, report, remaining(), path):
            return False
        record, failed = execute(case)
        after_case(case)
        if overlapped is not None:
            record["overlapped_attempt"] = overlapped
            print(f"{case.name}: failed while overlapped, {record['status']} alone", flush=True)
        if not finish(case, record, failed):
            return False
        if failed and not keep_going:
            mark_incomplete(report, remaining(), reason="stopped_after_case_failure")
            report["completed"] = not remaining()
            write_json(path, report)
            return False
        return True

    publish()
    overlapping = [case for case in remaining() if lanes > 1 and keep_going and case.lanes]
    names = {case.name for case in overlapping}
    for case in remaining():
        if case.name not in names and not alone(case):
            return False

    stopped = False
    waiting = sorted(overlapping, key=lambda case: -case.weight)
    running: dict = {}
    with ThreadPoolExecutor(max_workers=lanes) as pool:
        while waiting or running:
            for case in list(waiting) if not stopped else ():
                used = sum(other.lanes for other in running.values())
                if len(running) >= lanes or (running and used + case.lanes > lanes):
                    continue
                if not budget.admission(case.timeout)["admitted"]:
                    stopped = not admit_case(budget, case, report, remaining(), path)
                    break
                waiting.remove(case)
                running[pool.submit(execute, case)] = case
            if not running:
                break
            for future in wait(running, return_when=FIRST_COMPLETED).done:
                case = running.pop(future)
                record, failed = future.result()
                record["overlapped"] = True
                if not retired(case, record):
                    done[case.name] = record
                    publish()
                    stopped = True
                elif failed:
                    with _BOOKKEEPING:
                        reason = first_error(record, output)
                        overlapped_failures[case.name] = {
                            **{key: record[key] for key in ("status", "returncode", "seconds", "timeout_kind", "log_sha256")},
                            "first_error": reason, "evidence": set_aside(case, output)}
                else:
                    finish(case, record, failed)
    if stopped:
        return False
    return all(alone(case, overlapped_failures[case.name]) for case in assigned if case.name in overlapped_failures)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--shard-count", type=int, default=1)
    parser.add_argument("--shard-index", type=int, default=0)
    parser.add_argument("--runtime-artifact", type=Path,
                        help="Separate same-run Linux build artifact with source-sha.txt and runtime.sha256")
    parser.add_argument("--verify-checkout-history", action="store_true",
                        help="Verify exact tested source ancestry within the existing metadata allowance")
    parser.add_argument("--execution-seconds", type=float,
                        help="Aggregate runner envelope, separate from every full case watchdog")
    parser.add_argument("--lanes", type=int, default=1,
                        help="Cores that overlapping headless cases may share; 1 keeps the serial order")
    parser.add_argument("--resume-from", type=Path,
                        help="This shard's evidence from an earlier attempt of the same workflow run")
    parser.add_argument(
        "--keep-going", action="store_true",
        help="Run every assigned case after a test failure; import still fails immediately",
    )
    args = parser.parse_args()

    if args.shard_count < 1:
        parser.error("--shard-count must be at least 1")
    if not 0 <= args.shard_index < args.shard_count:
        parser.error("--shard-index must be in [0, shard-count)")

    args.output.mkdir(parents=True, exist_ok=True)
    timing = {"identity": {}, "assigned_cases": [], "status": "running", "completed": False, "results": []}
    write_json(args.output / "timings.json", timing)
    try:
        budget = scheduling.ExecutionBudget(args.execution_seconds)
        return execute(args, timing, budget)
    except (OSError, RuntimeError, ValueError, KeyError, subprocess.SubprocessError) as error:
        timing.update(status="failed", completed=False, error=f"{type(error).__name__}: {error}")
        observed = {row["name"] for row in timing["results"] if row.get("role") == "case"}
        timing["incomplete_cases"] = [name for name in timing["assigned_cases"] if name not in observed]
        write_json(args.output / "timings.json", timing)
        print(timing["error"], flush=True)
        return 1
    finally:
        publish_failure_summary(timing, args.output)


def execute(args, timing: dict, budget: scheduling.ExecutionBudget) -> int:
    cases = applicable_cases(discover_cases(), sys.platform)
    shards, totals = build_shard_plan(cases, args.shard_count)
    assigned = shards[args.shard_index]
    if not assigned:
        raise RuntimeError("A regression shard must contain assigned cases")
    plan = {
        "shard_count": args.shard_count, "scheduling": scheduling.profile_identity(),
        "default_unknown_weight_seconds": DEFAULT_UNKNOWN_WEIGHT_SECONDS,
        "all_case_count": len(cases),
        "shards": [{"index": index, "estimated_seconds": round(totals[index], 3),
                    "cases": [case_dict(case) for case in shard]} for index, shard in enumerate(shards)],
    }
    write_json(args.output / "shard-plan.json", plan)
    timing.update(assigned_cases=[case.name for case in assigned],
                  execution_budget=budget.metadata(), scheduling=plan["scheduling"],
                  shard_estimated_seconds=totals[args.shard_index])
    write_json(args.output / "timings.json", timing)
    runtime, rapier = runtime_paths()
    if not runtime.is_file():
        raise RuntimeError(f"Missing CyberSand runtime: {runtime}")
    if not rapier.is_file():
        raise RuntimeError(f"Missing Rapier runtime: {rapier}")

    metadata_deadline = time.monotonic() + execution_policy.watchdog_seconds("operation_seconds")
    def metadata_remaining():
        remaining = metadata_deadline - time.monotonic()
        if remaining <= 0:
            raise RuntimeError("Source/runtime metadata exhausted its shared operation allowance")
        return remaining

    source_sha = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True, timeout=metadata_remaining()).strip()
    if args.verify_checkout_history:
        verify_checkout_history.verify_to_file(ROOT, os.environ.get("GITHUB_SHA", source_sha),
            args.output / "acquisition/source-history.json", allowance_seconds=min(30, metadata_remaining()))
    os.environ["CYBERSAND_SOURCE_REVISION"] = source_sha
    runtime_qualification = None
    if args.runtime_artifact is not None:
        runtime_qualification = verify_source_built_runtime(args.runtime_artifact, source_sha, runtime, rapier)
        os.environ.update(native_qualification_environment(runtime_qualification["native_sha256"], source_sha))
    with tempfile.TemporaryDirectory(prefix="cybersand-godot-version-") as profile:
        godot_version = subprocess.check_output([args.godot, "--version"], text=True,
            env=isolated_engine_environment(Path(profile)), timeout=metadata_remaining()).strip()
    identity = {
        "source_sha": source_sha,
        "source_tree": subprocess.check_output(["git", "rev-parse", "HEAD^{tree}"], cwd=ROOT, text=True, timeout=metadata_remaining()).strip(),
        "execution_policy": execution_policy.identity(),
        "godot_version": godot_version,
        "run_id": os.environ.get("GITHUB_RUN_ID", "local"),
        "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT", "local"),
        "cybersand_runtime": {
            "path": str(runtime.relative_to(ROOT)),
            "sha256": sha256(runtime),
        },
        "rapier_runtime": {
            "path": str(rapier.relative_to(ROOT)),
            "sha256": sha256(rapier),
        },
        "shard_count": args.shard_count,
        "shard_index": args.shard_index,
        "tested_inputs": tested_inputs(ROOT, timeout=metadata_remaining()),
    }
    if runtime_qualification is not None:
        identity["runtime_qualification"] = runtime_qualification
    metadata_remaining()
    write_json(args.output / "identity.json", identity)
    (args.output / "identity.txt").write_text(
        source_sha + "\n"
        + identity["cybersand_runtime"]["sha256"] + "  " + identity["cybersand_runtime"]["path"] + "\n"
        + identity["rapier_runtime"]["sha256"] + "  " + identity["rapier_runtime"]["path"] + "\n"
        + godot_version + "\n",
        encoding="utf-8",
    )

    print(
        f"Shard {args.shard_index + 1}/{args.shard_count}: "
        f"{len(assigned)}/{len(cases)} cases, estimated {totals[args.shard_index]:.1f}s",
        flush=True,
    )
    for index, shard in enumerate(shards):
        print(
            f"  shard {index}: {totals[index]:.1f}s :: "
            + ", ".join(case.name for case in shard),
            flush=True,
        )

    results = timing["results"]
    timing["identity"] = identity
    reuse = godot_shard_resume.load(args.resume_from, args.output, "linux", timing,
                                    architecture_context.scheduling_units(assigned))
    reused = reuse.rows if reuse else {}
    contexts = architecture_context.prepare_contexts([case for case in assigned if case.name not in reused], args.output)
    if reuse:
        reuse.publish(contexts)
        timing["reused"] = reuse.summary()
    mainline_feature_context.bind_suite_identity(contexts, identity)
    water_dynamics_context.bind_suite_identity(contexts, identity)
    creative_gallery_context.bind_suite_identity(contexts, identity)
    write_json(args.output / "timings.json", timing)

    # Every isolated shard performs a clean import preflight. In unsharded mode
    # this is the same single import that the legacy runner performed.
    import_case = Case("import", ("--editor", "--quit"), execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
    if not admit_case(budget, import_case, timing, assigned, args.output / "timings.json", readback=False):
        return 1
    record, failed = run_case(args.godot, import_case, args.output, "preflight")
    results.append(record)
    write_json(args.output / "timings.json", timing)
    if failed:
        mark_incomplete(timing, assigned, reason="import_failed")
        write_json(args.output / "timings.json", timing)
        return 1

    if not execute_assigned(args.godot, args.output, timing, args.output / "timings.json", assigned, contexts, budget,
                            reused=reused, lanes=args.lanes, keep_going=args.keep_going):
        return 1
    suite_failed = any(row["status"] != "passed" for row in timing["results"])

    if budget.remaining() < budget.terminal_reserve:
        mark_incomplete(timing, [], reason="aggregate_terminal_reserve_exhausted")
        write_json(args.output / "timings.json", timing)
        return 1

    after = tested_inputs(ROOT)
    timing["source_drift"] = sorted(
        relative for relative in identity["tested_inputs"].keys() | after.keys()
        if identity["tested_inputs"].get(relative) != after.get(relative)
    )
    if timing["source_drift"]:
        raise RuntimeError("Material authoring source inputs changed during regression execution")

    timing["status"] = "failed" if suite_failed else "passed"
    timing["completed"] = True
    write_json(args.output / "timings.json", timing)
    print(
        f"{'Failed' if suite_failed else 'Passed'} shard {args.shard_index + 1}/{args.shard_count}: "
        f"import plus {len(assigned)} assigned cases "
        f"({len(cases)} unique suite cases across all shards)",
        flush=True,
    )
    return int(suite_failed)


if __name__ == "__main__":
    raise SystemExit(main())
