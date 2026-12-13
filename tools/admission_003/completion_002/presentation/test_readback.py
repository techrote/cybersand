#!/usr/bin/env python3
"""Adverse custody/control cases for the same-host diagnostic reader."""
import copy
import json
from pathlib import Path
import tempfile
import unittest

import readback

SOURCE, NATIVE, OBSERVER = "a"*40, "b"*64, "c"*64


def valid():
    environment = {"platform": "Windows", "display": "Windows", "driver": "opengl3_angle",
                   "adapter": "test WARP identity", "cpu": "test CPU", "logical_cpus": 4,
                   "window_size": [1600, 900], "physics_ticks": 60, "native_workers": 1,
                   "profiles": {key: "D:/owned/"+key for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP",
                                "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")}}
    cohorts = []
    for index, arm in enumerate(readback.ORDER):
        controls = {"environment": environment, "world_extent": [2048, 1024], "view_size": [2048, 1024],
                    "render_channels": 2, "image_format": 3, "root_hdr_2d": True, "main_hdr_2d": True,
                    "palette_cache": {"reason": "direct_path_cheaper_or_capacity", "active": False, "rendering_contract": "selected_shader"},
                    "palette": {"variant": arm}, "palette_cache_requested": True, "water_presentation_mode": 0.,
                    "structured_detail": 1., "publication_mode": "full", "vapour_enabled": True,
                    "camera": [0., 0.], "vapour_history_possible": False,
                    "vapour_strength": 0., "particle_sources_absent": True,
                    "domain": {"active": arm == "on", "absent_families": 7 if arm == "on" else 0},
                    "image_sha256": "d"*64, "current_bytes_sha256": "d"*64, "previous_bytes_sha256": "d"*64,
                    "material_lut_id": 123, "material_program_id": 124}
        cohort = {"index": index, "arm": arm, "host_id": index*2+1, "worker_id": index*2+2,
                  "complete": True, "natural_host_retirement": True, "pending": {}, "generation": 3,
                  "controls_before": copy.deepcopy(controls), "controls_after": copy.deepcopy(controls),
                  "windows": [], "steps": []}
        serial = 100
        for window_index, (phase, count, measured) in enumerate(readback.WINDOWS):
            tick = max(0, window_index-1)
            anchor = {"time_usec": serial * 1000000, "process_frame": serial, "rendered_frame": serial,
                      "native_generation": 3, "snapshot_render_generation": 3, "uploaded_generation": 3,
                      "upload_record_generation": 3, "tick": tick, "snapshot_tick": tick, "upload_record_tick": tick,
                      "uploaded_serial": 10+tick, "upload_record_serial": 10+tick, "upload_event": "texture_upload",
                      "upload_completed_usec": 1+tick, "uploaded_revision": 2, "texture_id": 30, "previous_texture_id": 31,
                      "texture_rid": 40, "previous_texture_rid": 41, "shader_id": 50, "domain_publications": 2,
                      "domain_classified_bytes": 8388608, "domain_calls": serial, "domain_elapsed_usec": serial,
                      "paused": True, "step_pending": False, "worker_failed": False, "snapshot_failed": False,
                      "world_visible": True, "processing": True, "current_alias_matches": True,
                      "previous_alias_matches": True, "domain_requested": arm == "on",
                      "cache_active": False, "cache_reason": "direct_path_cheaper_or_capacity",
                      "domain_reason": "exact_current_previous_domain" if arm == "on" else "retired"}
            rows = []
            previous = anchor
            for frame in range(count):
                row = copy.deepcopy(previous)
                row.update(index=frame, process_frame=previous["process_frame"]+1,
                           rendered_frame=previous["rendered_frame"]+1, interval_usec=200000,
                           previous_time_usec=previous["time_usec"], time_usec=previous["time_usec"]+200000,
                           domain_calls=previous["domain_calls"]+1, domain_elapsed_usec=previous["domain_elapsed_usec"]+10,
                           observation_elapsed_usec=20)
                rows.append(row)
                previous = row
            cohort["windows"].append({"phase": phase, "requested": count, "measured": measured,
                                      "complete": True, "anchor": anchor, "rows": rows})
            serial += count + 10
        for step in (1, 2):
            cohort["steps"].append({"index": step, "acknowledged": True, "new_upload_observed": True,
                                    "before": {"tick": step-1, "uploaded_serial": 9+step,
                                               "upload_record_tick": step-1, "upload_completed_usec": step},
                                    "after_ack": {"tick": step},
                                    "original_sample": {"tick": step}, "publication": {"submitted_bytes": 4194304}})
        cohorts.append(cohort)
    return {"schema": "cybersand.material-domain.abba.v1", "source": SOURCE, "observer_sha256": OBSERVER,
            "source_identity": {"source_sha": SOURCE, "native_sha256": NATIVE, "expected_native_sha256": NATIVE},
            "environment": environment, "order": readback.ORDER, "cohorts": cohorts, "complete": True, "ok": True,
            "failures": [], "admission": False, "original_mature_qualified": False}


class ReadbackTests(unittest.TestCase):
    def read(self, document):
        return self.read_raw(json.dumps(document))

    def read_raw(self, raw):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "result.json"
            path.write_text(raw)
            return readback.readback(path, expected_source=SOURCE, expected_native=NATIVE, expected_observer=OBSERVER)

    def test_complete_matched_population_and_units(self):
        result = self.read(valid())
        self.assertEqual(result["arms"]["on"], {"intervals": 96, "median_ms": 200., "p95_ms": 200.})
        self.assertEqual(result["arms"]["off"]["intervals"], 96)
        self.assertEqual(result["cohorts"][0]["guard_elapsed_per_frame_median_ms"], .01)
        self.assertEqual(result["cohorts"][0]["observation_elapsed_median_ms"], .02)
        self.assertFalse(result["admission"])

    def test_source_arm_host_history_cadence_and_population_adversaries(self):
        changes = [
            lambda x: x.update(source="f"*40),
            lambda x: x.update(admission=True),
            lambda x: x["source_identity"].update(native_sha256="f"*64),
            lambda x: x["cohorts"][3].update(arm="off"),
            lambda x: x["cohorts"][2].update(host_id=x["cohorts"][0]["host_id"]),
            lambda x: x["cohorts"][0].update(natural_host_retirement=False),
            lambda x: x["cohorts"][0]["windows"][1]["rows"].pop(),
            lambda x: x["cohorts"][0]["controls_before"].update(image_sha256="e"*64),
            lambda x: x["cohorts"][0]["controls_after"]["domain"].update(absent_families=31),
            lambda x: x["cohorts"][0]["controls_after"]["environment"].update(cpu="different host"),
            lambda x: x["cohorts"][0]["steps"][0].update(new_upload_observed=False),
            lambda x: x["cohorts"][0]["steps"][0]["publication"].update(submitted_bytes=0),
            lambda x: x["cohorts"][0]["steps"][0]["before"].update(uploaded_serial=100),
            lambda x: x["cohorts"][0]["controls_after"].update(vapour_strength=1.),
            lambda x: x["cohorts"][0]["controls_after"].update(vapour_history_possible=True),
            lambda x: x["cohorts"][0]["controls_after"].update(camera=[1., 0.]),
            lambda x: x["cohorts"][0]["controls_after"].update(previous_bytes_sha256="e"*64),
            lambda x: x["cohorts"][0]["controls_after"].update(current_bytes_sha256="e"*64),
            lambda x: x["cohorts"][0]["controls_after"].update(previous_bytes_sha256="z"*64),
        ]
        for change in changes:
            document = valid()
            change(document)
            with self.subTest(change=changes.index(change)), self.assertRaises(ValueError):
                self.read(document)

    def test_raw_frame_adversaries(self):
        for field, value in (("current_alias_matches", False), ("previous_alias_matches", False),
                             ("domain_reason", "fallback"), ("uploaded_generation", 4), ("uploaded_serial", 11),
                             ("tick", 1), ("shader_id", 51), ("rendered_frame", 999), ("domain_calls", 0),
                             ("previous_time_usec", 999), ("interval_usec", 0), ("worker_failed", True),
                             ("cache_active", True)):
            document = valid()
            document["cohorts"][0]["windows"][1]["rows"][1][field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                self.read(document)


    def test_strict_json_rejects_nonfinite_overflow_and_duplicate_keys(self):
        original = json.dumps(valid())
        for token in ("NaN", "Infinity", "-Infinity", "1e999", "-1e999"):
            value = original[:-1] + ', "unexpected_nonfinite": ' + token + '}'
            with self.subTest(token=token), self.assertRaises(ValueError):
                self.read_raw(value)
        for value in (
            original[:-1] + ', "complete": true}',
            original.replace('"domain_elapsed_usec": 100', '"domain_elapsed_usec": 1, "domain_elapsed_usec": 100', 1),
        ):
            with self.subTest(duplicate=value[-80:]), self.assertRaises(ValueError):
                self.read_raw(value)
        document = valid()
        for cohort in document["cohorts"]:
            for window in cohort["windows"]:
                for row in [window["anchor"], *window["rows"]]:
                    row["domain_elapsed_usec"] = float("inf")
        with self.assertRaises(ValueError):
            self.read(document)

    def test_signed_godot_resource_identity_remains_valid(self):
        document = valid()
        for cohort in document["cohorts"]:
            cohort["worker_id"] = -(1 << 63) + cohort["worker_id"]
            for window in cohort["windows"]:
                for row in [window["anchor"], *window["rows"]]:
                    for key in ("texture_id", "previous_texture_id", "shader_id"):
                        row[key] = -(1 << 63) + row[key]
        self.assertTrue(self.read(document)["ok"])

    def test_raw_counter_types_are_bounded_nonnegative_integers(self):
        fields = ("time_usec", "process_frame", "rendered_frame", "domain_elapsed_usec",
                  "uploaded_serial", "upload_record_tick", "domain_publications")
        for field in fields:
            for value in (True, -1, 1.0, "1", 1 << 63):
                for location in ("anchor", "row"):
                    document = valid()
                    window = document["cohorts"][0]["windows"][1]
                    record = window["anchor"] if location == "anchor" else window["rows"][0]
                    record[field] = value
                    with self.subTest(field=field, value=value, location=location), self.assertRaises(ValueError):
                        self.read(document)


if __name__ == "__main__":
    unittest.main()
