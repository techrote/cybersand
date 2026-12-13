"""Refusal gates for cross-browser native authority qualification."""
from __future__ import annotations

import copy
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest


SPEC = importlib.util.spec_from_file_location("compare_native_probes", Path(__file__).with_name("compare_native_probes.py"))
assert SPEC and SPEC.loader
parity = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(parity)


def report(browser: str, platform: str, profile: str) -> dict:
    samples = []
    for wave in (False, True):
        for workers in (1, 4 if profile == "threaded" else 1):
            samples.append({"wave":wave, "wave_enabled":wave, "ok":True,
                "ticks":24, "hashes":[f"{tick + int(wave)*100:064x}" for tick in range(24)],
                "physical_hashes":[f"{tick + int(wave)*100:016x}" for tick in range(24)],
                "moves":100, "hash_payload":"material-grid" if wave else "CYSD1-cell-state",
                "actual_workers":workers, "global_setting_unchanged":True})
    return {"browser":browser, "host":{"platform":platform},
        "build_info":{"profile":profile, "source_commit":"a"*40, "source_tree":"b"*40,
            "godot":"4.7", "emscripten":"4.0.20",
            "water_runtime":{"native_inputs":{"native/src/world.cpp":"c"*64}}},
        "native_probe":{"schema":"cybersand-web-native-probe-v1", "terminal":True, "ok":True,
            "web":True, "threaded":profile == "threaded", "failures":[],
            "checks":[{"passed":True}], "rapier":{"ok":True}, "samples":samples}}


class NativeParityTests(unittest.TestCase):
    def evaluate(self, reports: list[dict], matrix: bool = False) -> dict:
        with tempfile.TemporaryDirectory() as folder:
            paths = []
            for index, value in enumerate(reports):
                path = Path(folder) / f"report-{index}.json"
                path.write_text(json.dumps(value))
                paths.append(path)
            return parity.compare(paths, matrix)

    def matrix(self) -> list[dict]:
        return [report(browser, platform, profile) for browser, platform, profile in sorted(parity.EXPECTED_MATRIX)]

    def test_complete_cross_browser_matrix_passes(self) -> None:
        result = self.evaluate(self.matrix(), True)
        self.assertTrue(result["passed"], result["failures"])
        self.assertEqual([row["samples"] for row in result["laws"]], [8, 8])

    def test_one_changed_interior_tick_refuses_even_with_same_final_tick(self) -> None:
        reports = self.matrix()
        reports[-1]["native_probe"]["samples"][3]["physical_hashes"][7] = "f"*16
        result = self.evaluate(reports, True)
        self.assertFalse(result["passed"])
        self.assertTrue(any("physical_hashes differs" in failure for failure in result["failures"]))

    def test_missing_tick_observation_refuses(self) -> None:
        reports = self.matrix()
        reports[0]["native_probe"]["samples"][0]["hashes"].pop()
        self.assertFalse(self.evaluate(reports, True)["passed"])

    def test_successful_but_different_native_source_inventory_refuses(self) -> None:
        reports = self.matrix()
        reports[-1]["build_info"]["water_runtime"]["native_inputs"]["native/src/world.cpp"] = "d"*64
        self.assertFalse(self.evaluate(reports, True)["passed"])

    def test_missing_platform_profile_and_duplicate_reports_refuse(self) -> None:
        reports = self.matrix()
        self.assertFalse(self.evaluate(reports[:-1], True)["passed"])
        self.assertFalse(self.evaluate([reports[0], copy.deepcopy(reports[0])])["passed"])

    def test_disabled_private_probe_cannot_be_reported_as_parity(self) -> None:
        reports = self.matrix()
        del reports[0]["native_probe"]
        self.assertFalse(self.evaluate(reports, True)["passed"])


if __name__ == "__main__":
    unittest.main()
