#!/usr/bin/env python3
"""Explicit 006C observer routes over the unchanged original registration.

This module describes selection only. It never changes a fixture, watchdog,
shader, production workflow predicate, native runtime manifest or Step contract.
"""
from __future__ import annotations

import argparse
from collections import Counter
from dataclasses import replace
import hashlib
import importlib
import json
import os
from pathlib import Path
import subprocess
import sys

BASELINE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
BASELINE_TREE = "907bb921f42375afae6b2b909019b5682c7a3ecc"
BRANCH = "renaissance/admission-003-graphical-throughput-006c"
CONFIGURATION_KEYS = frozenset((
    "CYBERSAND_EXACT_MATERIAL_UPLOAD", "CYBERSAND_VAPOUR_NATIVE_SCAN",
    "CYBERSAND_EXPERIMENTAL_EMISSION_REUSE", "CYBERSAND_EMISSION_REUSE_TRACE",
))
PROTECTED = (
    "godot/tests/test_megaflora_performance_app.gd",
    "godot/tests/fixtures/megaflora_performance_rest_cut.json",
    "tools/ci/run_godot_regressions.py",
    "tools/ci/run_foundation_regressions.py",
    "tools/ci/run_windows_godot_regressions.py",
    "tools/ci/_architecture_campaign_context.py",
    "tools/ci/execution_policy.py",
    "tools/admission_003/completion_002/qualification/run_candidate_controls.py",
    ".github/workflows/cumulative-foundation-001.yml",
    ".github/workflows/admission-003-completion-002.yml",
    "tools/ci/probe_foundation_display_split.py",
    "tools/ci/probe_foundation_full_history_visual.py",
    "tools/play/run_palette_shader_qualification.py",
    "tools/play/palette_qualification_contract.py",
    "godot/tests/probe_foundation_emission_hotpath.gd",
    "godot/tests/probe_foundation_palette_prepass.gd",
    "godot/tests/probe_foundation_palette_sampling.gd",
    "godot/tests/probe_foundation_viewport_history.gd",
    "godot/tests/probe_foundation_palette_full_history.gd",
)
NUMERICAL_ROUTES = {
    "display-emission": {"platform": "windows", "flag": "--emission-probe", "outer_seconds": 4800},
    "display-cache": {"platform": "windows", "flag": "--cache-probe", "outer_seconds": 4800},
    "display-sampling": {"platform": "windows", "flag": "--sampling-probe", "outer_seconds": 4800},
    "display-history": {"platform": "windows", "flag": "--history-probe", "outer_seconds": 4800},
    "full-history-visual": {"platform": "windows", "outer_seconds": 7800},
    "live-body-original23": {"platform": "windows", "outer_seconds": 7680},
    "native-gl-atlas": {"platform": "linux", "group": "visual", "shard_index": 1, "outer_seconds": 12764},
}
ADDITIVE_ROUTES = {"candidate-controls": {"additive": True,
    "scripts": ("test_exact_material_upload_006c", "probe_graphical_006c_emission_reuse"),
    "scope": "New 006C resource controls, not original acceptance fixtures"}}
ROUTES = {
    "mature-default": {"group": "mature", "domain": "default", "region": "off"},
    "mature-domain-off": {"group": "mature", "domain": "off", "region": "off"},
    "mature-domain-on": {"group": "mature", "domain": "on", "region": "off"},
    "mature-region-on": {"group": "mature", "domain": "default", "region": "on"},
    "focused-megaflora": {"focused": "megaflora"},
    "focused-water": {"focused": "water"},
    "main": {"group": "main", "domain": "default", "region": "off"},
    "wave": {"group": "wave", "domain": "default", "region": "off"},
    "liquid": {"group": "liquid", "domain": "off", "region": "off"},
    "source-controls": {"group": "source-controls", "domain": "off", "region": "off"},
    "render-controls": {"group": "render-controls", "domain": "off", "region": "off"},
    "region-controls": {"group": "region-render-controls", "domain": "default", "region": "on"},
    "step": {"names": ["test_workbench_step_material_completion"]},
    "material-lab": {"names": ["test_material_lab_ui", "test_material_lab_world", "test_material_lab_workbench_integration"]},
    "publication-history": {"names": ["test_full_image_ring_publication", "test_full_image_ring_main_recovery",
                                       "test_material_deadline_main_history", "test_material_steps_main_history"]},
    "capture": {"names": ["test_paint_capture_slice", "test_workbench_presentation_submission",
                          "test_workbench_presentation_history", "test_workbench_presentation_member_history"]},
    "architecture": {"architecture": "original"},
    "vapour-source": {"names": ["test_vapour_zero_source_certificate", "test_material_glow_control"]},
    "vapour-render": {"names": ["test_vapour_zero_source_render", "test_material_vapour_pipeline_render"],
                      "explicit_angle_observer": True},
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args], timeout=120)


def load_originals(root: Path):
    """One application root per fresh Python process; original modules own ROOT."""
    root = root.resolve()
    sys.path[:0] = [str(root / "tools/ci"), str(root / "tools/admission_003/completion_002/qualification"),
                   str(root / "tools")]
    runner = importlib.import_module("run_godot_regressions")
    require(runner.ROOT.resolve() == root, "A process cannot mix application roots")
    return (runner, importlib.import_module("run_windows_godot_regressions"),
            importlib.import_module("run_foundation_regressions"),
            importlib.import_module("run_candidate_controls"),
            importlib.import_module("qualify_workbench_landscapes"))


def select(route, platform, originals):
    runner, windows, foundation, controls, _ = originals
    require(route in ROUTES or route in ADDITIVE_ROUTES, "Unknown 006C route: " + str(route))
    if route in ADDITIVE_ROUTES:
        scripts = ADDITIVE_ROUTES[route]["scripts"]
        require(all((runner.ROOT / "godot/tests" / (name + ".gd")).is_file() for name in scripts),
                "The selected source does not contain both additive candidate controls")
        backend = ("--rendering-driver", "opengl3_angle") if platform == "windows" else ()
        return [runner.Case(name, (*backend, "--script", "res://tests/" + name + ".gd"), 1200, 20, True)
                for name in scripts]
    discovered = runner.discover_cases()
    spec = ROUTES[route]
    if "group" in spec:
        return controls.select_cases(spec["group"], platform, discovered)
    if "focused" in spec:
        return foundation.select_cases(discovered, spec["focused"])
    if "architecture" in spec:
        return windows.select_architecture_cases(discovered, spec["architecture"])
    names = spec["names"]
    by_name = {case.name: case for case in discovered}
    require(all(name in by_name for name in names), "Original registered case is missing")
    cases = [by_name[name] for name in names]
    require(Counter(case.name for case in cases) == Counter(names), "Original route population changed")
    if platform == "windows":
        if spec.get("explicit_angle_observer"):
            cases = [replace(case, flags=("--rendering-driver", "opengl3_angle", *case.flags))
                     if case.requires_display and case.name not in runner.architecture_context.GRAPHICAL_CASES
                     else case for case in cases]
        else:
            require(all(runner.architecture_context.windows_applicable(case) for case in cases),
                    "Route includes a graphical case outside the original Windows registration")
    return cases


def protected_inputs(root):
    require(git(root, "rev-parse", BASELINE + "^{tree}").decode().strip() == BASELINE_TREE,
            "Frozen B tree is not authenticated")
    result = {}
    for path in PROTECTED:
        original = git(root, "show", BASELINE + ":" + path)
        actual = (root / path).read_bytes()
        require(actual == original, "006C changed an original fixture, runner or production predicate: " + path)
        result[path] = hashlib.sha256(actual).hexdigest()
    return result


def inventory(root, platform, originals):
    runner = originals[0]
    cases = runner.discover_cases()
    windows = [case for case in cases if runner.architecture_context.windows_applicable(case)]
    return {"schema": "cybersand.006c.original-route-inventory.v1",
            "application_source": git(root, "rev-parse", "HEAD").decode().strip(),
            "application_tree": git(root, "rev-parse", "HEAD^{tree}").decode().strip(),
            "baseline": BASELINE, "baseline_tree": BASELINE_TREE,
            "protected_original_inputs": protected_inputs(root),
            "complete_current_registration": {"linux": [runner.case_dict(c) for c in cases],
                                                "windows": [runner.case_dict(c) for c in windows]},
            "current_case_counts": {"linux": len(cases), "windows": len(windows)},
            "routes": {name: {"selection": spec, "cases": [runner.case_dict(c) for c in select(name, platform, originals)]}
                       for name, spec in ROUTES.items()},
            "separate_original_numerical_routes": NUMERICAL_ROUTES,
            "separate_additive_candidate_routes": ADDITIVE_ROUTES,
            "original_branch_predicates_preserved": True,
            "forwarding_reason": "Original focused workflow restricts recovery jobs to the principal branch. This observer selects unchanged registered cases directly.",
            "complete_109_job_campaign_dispatched": False,
            "execution_claim": False}


def request_matrix(value):
    require(value.get("schema") == "cybersand.006c.request.v1", "Wrong request schema")
    require(value.get("baseline") == BASELINE and value.get("branch") == BRANCH, "Wrong source baseline or branch")
    routes = value.get("routes")
    all_routes = set(ROUTES) | set(NUMERICAL_ROUTES) | set(ADDITIVE_ROUTES)
    require(isinstance(routes, list) and 1 <= len(routes) <= len(all_routes) and len(set(routes)) == len(routes),
            "Request must select a bounded unique route population")
    require(all(route in all_routes for route in routes), "Unknown requested route")
    pair = value.get("balanced_route")
    require(pair == "step", "Unsupported balanced route")
    configured = configuration(value.get("configuration", {}))
    if "candidate-controls" in routes:
        require(all(configured.get(key) == "1" for key in
                    ("CYBERSAND_EXACT_MATERIAL_UPLOAD", "CYBERSAND_EXPERIMENTAL_EMISSION_REUSE")),
                "Candidate resource controls require explicit enabled upload and emission mechanisms")
    windows = [route for route in routes if route not in ("native-gl-atlas", "candidate-controls")]
    require(windows, "At least one bounded Windows original/control is required before the separate native atlas")
    return {"include": [{"route": route, "kind": "numerical" if route in NUMERICAL_ROUTES else "original"}
                        for route in windows]}


def configuration(value):
    require(isinstance(value, dict) and not (set(value) - CONFIGURATION_KEYS),
            "Observer configuration contains an unregistered control")
    require(all(isinstance(item, str) and item in ("0", "1") for item in value.values()),
            "Observer configuration requires explicit string zero/one values")
    return dict(sorted(value.items()))


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[4])
    parser.add_argument("--platform", choices=("windows", "linux"), default="windows")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--request", type=Path)
    args = parser.parse_args(argv)
    result = inventory(args.root, args.platform, load_originals(args.root))
    if args.request:
        request = json.loads(args.request.read_text(encoding="utf-8"))
        result["request"] = request
        result["matrix"] = request_matrix(request)
        if os.environ.get("GITHUB_OUTPUT"):
            with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as handle:
                handle.write("matrix=" + json.dumps(result["matrix"], separators=(",", ":")) + "\n")
                handle.write("balanced_route=" + request["balanced_route"] + "\n")
                handle.write("native_gl_atlas=" + str("native-gl-atlas" in request["routes"]).lower() + "\n")
                handle.write("candidate_controls=" + str("candidate-controls" in request["routes"]).lower() + "\n")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(json.dumps({"counts": result["current_case_counts"], "routes": list(result["routes"]), "execution_claim": False}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
