#!/usr/bin/env python3
"""Synthetic adverse reader controls; no synthetic result is execution evidence."""
import copy
import json
from pathlib import Path
import tempfile
import unittest

import readback_mature_rest as reader
from test_readback_region import valid as region_fixture
from test_readback import SOURCE, NATIVE, OBSERVER

SHARED = "d" * 64


def valid():
    document = region_fixture()
    document.update(schema="cybersand.mature-rest-region.abba.v1", shared_observer_sha256=SHARED,
                    population="original32768_growth_then257_literal_rest_same_live_world", process_id=1234,
                    host_id=100, natural_host_retirement=True, physical_acceptance=False)
    document["source_identity"]["performance_fixture_sha256"] = reader.ORIGINAL_FIXTURE_SHA256
    document["preparation"] = {"complete": True, "growth": {"first_tick": 0, "last_tick": 32768,
        "requested_ticks": 32768, "completed_ticks": 32768}, "after_rest": {"tick": 33025},
        "performance": {"generation": 3, "seed_census": {"megaflora_cells": 200}, "mature_census": {"megaflora_cells": 6000}},
        "rest": [{"phase": "mature-before-cut", "tick": 32768+i+1, "world_generation": 3,
                  "visited_cells": 0, "scheduled_jobs": 0, "eligible_cores": 0, "moves": 0} for i in range(257)]}
    for cohort in document["cohorts"]:
        arm, index = cohort["arm"], cohort["index"]
        for key in ("controls_before", "controls_after"):
            controls = cohort[key]
            controls["domain_policy"] = "measured"
            controls["domain"] = {"active": True, "absent_families": 7}
            controls["palette"].update(program_specialization="material_domain", absent_material_families=7,
                variant_sha256="015ef35343196e4f6dab35d0659ddadd659b925dcead0c60dd8f3aa1f968d482")
        cohort["windows"] = cohort["windows"][:2]
        for window in cohort["windows"]:
            for row in [window["anchor"], *window["rows"]]:
                row.update(tick=33025, snapshot_tick=33025, upload_record_tick=30000, uploaded_serial=900,
                    upload_record_serial=900, upload_completed_usec=1000, domain_retained_publications=100,
                    image_id=77, native_visited=0, native_jobs=0, native_eligible=0, native_moves=0,
                    domain_policy="measured", domain_reason="exact_current_previous_domain", observation_elapsed_usec=20)
                for field in ("time_usec", "previous_time_usec"):
                    if field in row: row[field] += index * 100000000
                for field in ("process_frame", "rendered_frame", "main_guard_calls", "main_guard_elapsed_usec",
                              "main_parameters_calls", "main_parameters_elapsed_usec"):
                    row[field] += index * 1000
    return document


class MatureReadbackTests(unittest.TestCase):
    def read(self, value):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "observations.json"
            path.write_text(json.dumps(value))
            return reader.readback(path, expected_source=SOURCE, expected_native=NATIVE,
                expected_observer=OBSERVER, expected_shared_observer=SHARED)

    def test_complete_original_mature_rest_and_returned_intervals(self):
        value = self.read(valid())
        self.assertEqual(value["measured_intervals"], 128)
        self.assertEqual(value["on_over_off_total_interval_ratio"], 1)
        self.assertEqual(value["literal_rest_steps"], 257)
        self.assertFalse(value["original_mature_qualified"])

    def test_real_custody_population_state_and_draw_failures(self):
        mutations = [
            lambda x: x.update(source="f"*40),
            lambda x: x.update(shared_observer_sha256="f"*64),
            lambda x: x.update(original_mature_qualified=True),
            lambda x: x.update(natural_host_retirement=False),
            lambda x: x["source_identity"].update(native_sha256="f"*64),
            lambda x: x["source_identity"].update(performance_fixture_sha256="f"*64),
            lambda x: x["environment"].update(driver="opengl3"),
            lambda x: x["preparation"]["growth"].update(requested_ticks=16384),
            lambda x: x["preparation"]["rest"].pop(),
            lambda x: x["preparation"]["rest"][0].update(moves=1),
            lambda x: x["cohorts"][2].update(arm="on"),
            lambda x: x["cohorts"][0]["windows"][1]["rows"].pop(),
            lambda x: x["cohorts"][0]["controls_after"].update(previous_bytes_sha256="f"*64),
            lambda x: x["cohorts"][0]["controls_after"].update(vapour_strength=1),
            lambda x: x["cohorts"][0]["controls_before"]["region"].update(halo=4),
            lambda x: x["cohorts"][0]["windows"][1]["rows"][0].update(region_reuse_returns=0),
            lambda x: x["cohorts"][0]["windows"][1]["rows"][0].update(domain_publications=1000),
            lambda x: x["cohorts"][0]["windows"][1]["rows"][0].update(native_visited=1),
            lambda x: x["cohorts"][0]["windows"][1]["rows"][0].update(shader_id=99),
            lambda x: x["cohorts"][0]["windows"][1]["rows"][0].update(interval_usec=0),
            lambda x: x["cohorts"][0]["windows"][1]["rows"][0].update(rendered_frame=1),
            lambda x: x["cohorts"][1]["windows"][1]["rows"][0].update(region_active=True),
            lambda x: x["cohorts"][1]["windows"][0]["anchor"].update(time_usec=1),
            lambda x: x["cohorts"][0]["windows"][1]["rows"][0].update(observation_elapsed_usec=-1),
        ]
        for mutate in mutations:
            document = valid()
            mutate(document)
            with self.assertRaises(ValueError): self.read(document)

    def test_stably_wrong_hdr_format_and_publication_are_refused(self):
        for field, wrong in (("root_hdr_2d", False), ("main_hdr_2d", False), ("image_format", 2), ("publication_mode", "tiles")):
            document = valid()
            for cohort in document["cohorts"]:
                for key in ("controls_before", "controls_after"):
                    cohort[key][field] = wrong
            with self.assertRaises(ValueError): self.read(document)


if __name__ == "__main__":
    unittest.main()
