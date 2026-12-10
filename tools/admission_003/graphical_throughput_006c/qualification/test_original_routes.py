#!/usr/bin/env python3
"""Adverse route/source controls for the 006C exact-source observer."""
from __future__ import annotations

import copy
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import original_routes as routes

ROOT = Path(__file__).resolve().parents[4]


class OriginalRouteTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.originals = routes.load_originals(ROOT)

    def test_five_graphical_routes_keep_the_same_original_fixture_and_deadline(self):
        for name in ("mature-default", "mature-domain-off", "mature-domain-on", "mature-region-on", "focused-megaflora"):
            cases = routes.select(name, "windows", self.originals)
            self.assertEqual(len(cases), 1)
            self.assertEqual(cases[0].name, "test_megaflora_performance_app")
            self.assertEqual(cases[0].timeout, 1200.0)
            self.assertTrue(cases[0].requires_display)
            self.assertEqual(cases[0].flags, ("--script", "res://tests/test_megaflora_performance_app.gd"))

    def test_architecture_keeps_original_producer_reopen_order(self):
        cases = routes.select("architecture", "windows", self.originals)
        self.assertEqual(tuple(case.name for case in cases), self.originals[1].ARCHITECTURE_CASES)

    def test_missing_or_duplicate_original_is_not_a_successful_selection(self):
        original = self.originals[0].discover_cases()
        without = [case for case in original if case.name != "test_megaflora_performance_app"]
        selected = next(case for case in original if case.name == "test_megaflora_performance_app")
        for population in (without, [*original, selected]):
            with self.subTest(length=len(population)):
                with patch.object(self.originals[0], "discover_cases", return_value=population):
                    with self.assertRaises(ValueError):
                        routes.select("focused-megaflora", "windows", self.originals)

    def test_original_watchdog_cannot_be_relaxed(self):
        from dataclasses import replace
        original = self.originals[0].discover_cases()
        changed = [replace(case, timeout=1201) if case.name == "test_megaflora_performance_app" else case for case in original]
        with patch.object(self.originals[0], "discover_cases", return_value=changed):
            with self.assertRaises(ValueError):
                routes.select("mature-domain-off", "windows", self.originals)

    def test_original_fixture_or_production_predicate_mutation_refused(self):
        originals = {path: (ROOT / path).read_bytes() for path in routes.PROTECTED}
        def git(_root, *args):
            return (routes.BASELINE_TREE + "\n").encode() if args[0] == "rev-parse" else originals[args[1].split(":", 1)[1]]
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for path, data in originals.items():
                (root / path).parent.mkdir(parents=True, exist_ok=True)
                (root / path).write_bytes(data)
            with patch.object(routes, "git", side_effect=git):
                self.assertEqual(len(routes.protected_inputs(root)), len(originals))
                for path in (routes.PROTECTED[0], routes.PROTECTED[-1]):
                    (root / path).write_bytes(originals[path] + b"\n# changed\n")
                    with self.assertRaisesRegex(ValueError, "changed an original"):
                        routes.protected_inputs(root)
                    (root / path).write_bytes(originals[path])

    def test_request_rejects_unbounded_or_wrong_scope(self):
        request = {"schema": "cybersand.006c.request.v1", "branch": routes.BRANCH, "baseline": routes.BASELINE,
                   "balanced_route": "step", "routes": ["mature-domain-off", "focused-megaflora"]}
        self.assertEqual(len(routes.request_matrix(request)["include"]), 2)
        changes = ({"branch": "main"}, {"baseline": "0" * 40}, {"routes": []},
                   {"routes": ["focused-megaflora", "focused-megaflora"]}, {"routes": ["complete-109"]},
                   {"balanced_route": "publication-history"})
        for change in changes:
            with self.subTest(change=change):
                with self.assertRaises(ValueError):
                    routes.request_matrix({**copy.deepcopy(request), **change})

    def test_actual_request_uses_bounded_same_host_control_and_known_routes(self):
        request = json.loads((ROOT / ".github/admission-003-graphical-throughput-006c-request.json").read_text())
        routes.request_matrix(request)
        # Four independent Step arms each retain full import/case/cleanup budgets.
        runner = self.originals[0]
        case = routes.select(request["balanced_route"], "windows", self.originals)[0]
        cleanup = runner.execution_policy.godot_process_cleanup_seconds()
        maximum = 4 * (runner.execution_policy.watchdog_seconds("godot_import_seconds") + case.timeout + 2 * cleanup + 120)
        self.assertLess(maximum, 220 * 60, "ABBA control cannot fit the workflow execution envelope")
        for name in request["routes"]:
            cases = routes.select(name, "windows", self.originals)
            maximum = runner.execution_policy.watchdog_seconds("godot_import_seconds") + sum(case.timeout for case in cases)
            maximum += (len(cases) + 1) * cleanup + 120
            self.assertLess(maximum, 200 * 60, "Original route cannot fit its workflow execution envelope")

    def test_config_cannot_disable_other_effects_or_change_watchdog(self):
        expected = {name: "1" for name in routes.CONFIGURATION_KEYS}
        self.assertEqual(routes.configuration(expected), expected)
        for value in ({"CYBERSAND_CI_WATCHDOG_SCALE": "2"}, {"CYBERSAND_EXACT_MATERIAL_UPLOAD": 1},
                      {"CYBERSAND_VAPOUR_NATIVE_SCAN": "true"}, {"CYBERSAND_PALETTE_STATIC_REGION_CACHE": "1"}):
            with self.subTest(value=value), self.assertRaises(ValueError):
                routes.configuration(value)


if __name__ == "__main__":
    unittest.main()
