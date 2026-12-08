#!/usr/bin/env python3
"""Synthetic custody adversaries; these do not simulate a Windows execution."""
import json
from pathlib import Path
import tempfile
import unittest

import readback_region as reader
from test_readback import valid as domain_fixture, SOURCE, NATIVE, OBSERVER


def valid():
    document = domain_fixture()
    document["schema"] = "cybersand.static-region.abba.v1"
    for cohort in document["cohorts"]:
        active = cohort["arm"] == "on"
        cohort["missing_guard_refused"] = True
        for key in ("controls_before", "controls_after"):
            value = cohort[key]
            value.update(domain_requested=True, domain_policy="startup", region_requested=active,
                         trace_requested=False, content_pixels=[1600., 800.])
            value["domain"] = {"active": False, "absent_families": 0}
            value["palette"] = {
                "variant": "angle_bounded_crossfade", "program_specialization": "none",
                "absent_material_families": 0, "source_bound": True, "source_file_bound": True,
                "source_sha256": "8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349",
                "variant_sha256": "eba0fa886aaa011824cb8d9500fe9b3222ce5352a3a18e32a732253a91525268"}
            value["palette_cache"].update(active=active, reason="static_region_reused" if active else "direct_path_cheaper_or_capacity")
            value["region"] = {"active": active, "pending_draw": False, "halo": 8,
                "max_storage_texels": 1048576, "logical_size": [1024, 468] if active else [0, 0],
                "storage_size": [2048, 468] if active else [968, 274], "fills": int(active),
                "guarded_fill_returns": int(active),
                "guarded_reuse_returns": (1 if key == "controls_before" else 1000) if active else 0}
        for window in cohort["windows"]:
            for row in [window["anchor"], *window["rows"]]:
                calls = row.pop("domain_calls")
                elapsed = row.pop("domain_elapsed_usec")
                row.update(main_guard_calls=calls, main_guard_elapsed_usec=elapsed,
                    main_parameters_calls=calls * 2, main_parameters_elapsed_usec=elapsed * 2,
                    domain_requested=True, domain_policy="startup", region_requested=active,
                    region_active=active, region_pending=False, region_fills=int(active),
                    region_fill_returns=int(active), region_reuse_returns=row["rendered_frame"] if active else 0,
                    cache_active=active, cache_reason="static_region_reused" if active else "direct_path_cheaper_or_capacity",
                    domain_reason="material_domain_policy_refused")
    return document


class RegionReadbackTests(unittest.TestCase):
    def read(self, document):
        return self.read_raw(json.dumps(document))

    def read_raw(self, raw):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "result.json"
            path.write_text(raw)
            return reader.readback(path, expected_source=SOURCE, expected_native=NATIVE, expected_observer=OBSERVER)

    def test_complete_matched_population_and_elapsed_stages(self):
        value = self.read(valid())
        self.assertEqual(value["arms"]["on"], {"intervals": 96, "median_ms": 200., "p95_ms": 200.})
        self.assertEqual(value["arms"]["off"]["intervals"], 96)
        self.assertEqual(value["cohorts"][0]["main_guard_elapsed_per_frame_median_ms"], .01)
        self.assertEqual(value["cohorts"][0]["main_parameters_elapsed_per_frame_median_ms"], .02)
        self.assertFalse(value["admission"])
        self.assertFalse(value["original_mature_qualified"])

    def test_domain_policy_capacity_observer_and_program_adversaries(self):
        changes = [
            lambda x: x.update(source="f" * 40),
            lambda x: x.update(admission=True),
            lambda x: x["source_identity"].update(native_sha256="f" * 64),
            lambda x: x["cohorts"][0].update(missing_guard_refused=False),
            lambda x: x["cohorts"][0].update(natural_host_retirement=False),
            lambda x: x["cohorts"][0]["controls_before"].update(domain_requested=False),
            lambda x: x["cohorts"][0]["controls_after"].update(domain_policy="all"),
            lambda x: x["cohorts"][0]["controls_after"].update(trace_requested=True),
            lambda x: x["cohorts"][0]["controls_after"].update(root_hdr_2d=False),
            lambda x: x["cohorts"][0]["controls_after"].update(content_pixels=[1600, float("nan")]),
            lambda x: x["cohorts"][0]["controls_after"]["region"].update(logical_size=[1024, 512]),
            lambda x: x["cohorts"][0]["controls_after"]["region"].update(storage_size=[4096, 512]),
            lambda x: x["cohorts"][0]["controls_after"]["region"].update(guarded_fill_returns=0),
            lambda x: x["cohorts"][0]["controls_after"]["region"].update(guarded_reuse_returns=1),
            lambda x: x["cohorts"][1]["controls_before"]["region"].update(fills=1),
            lambda x: x["cohorts"][0]["controls_after"]["palette"].update(program_specialization="material_domain"),
            lambda x: x["cohorts"][0]["controls_after"]["palette"].update(variant_sha256="f" * 64),
            lambda x: x["cohorts"][0]["controls_after"]["palette_cache"].update(rendering_contract="canonical_full_history"),
            lambda x: x["cohorts"][0]["controls_after"].update(previous_bytes_sha256="e" * 64),
            lambda x: x["cohorts"][0]["controls_after"].update(vapour_strength=1.),
            lambda x: x["cohorts"][0]["windows"][1]["rows"].pop(),
            lambda x: x["cohorts"][0]["steps"][0].update(new_upload_observed=False),
        ]
        for index, change in enumerate(changes):
            document = valid()
            change(document)
            with self.subTest(index=index), self.assertRaises(ValueError):
                self.read(document)

    def test_actual_returned_reuse_and_publication_identity_adversaries(self):
        changes = {
            "region_requested": False, "region_active": False, "region_pending": True,
            "region_reuse_returns": 999, "region_fill_returns": 2, "region_fills": 2,
            "domain_requested": False, "domain_policy": "all", "domain_reason": "exact_current_previous_domain",
            "cache_active": False, "cache_reason": "world_samples_reused",
            "current_alias_matches": False, "previous_alias_matches": False,
            "uploaded_generation": 4, "uploaded_serial": 999, "tick": 999, "shader_id": 999,
            "rendered_frame": 999, "previous_time_usec": 999, "interval_usec": 0,
            "main_guard_calls": 0, "main_parameters_elapsed_usec": -1, "worker_failed": True,
        }
        for key, value in changes.items():
            document = valid()
            document["cohorts"][0]["windows"][1]["rows"][1][key] = value
            with self.subTest(field=key), self.assertRaises(ValueError):
                self.read(document)

    def test_anchor_and_final_counter_custody(self):
        for mutation in (
            lambda x: x["cohorts"][0]["windows"][1]["anchor"].update(uploaded_generation=4),
            lambda x: x["cohorts"][0]["windows"][1]["anchor"].update(region_reuse_returns=0),
            lambda x: x["cohorts"][2]["windows"][1]["rows"][1].update(region_reuse_returns=1),
        ):
            value = valid()
            mutation(value)
            with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                self.read(value)


    def test_strict_json_rejects_nonfinite_overflow_and_duplicate_keys(self):
        original = json.dumps(valid())
        for token in ("NaN", "Infinity", "-Infinity", "1e999", "-1e999"):
            value = original[:-1] + ', "unexpected_nonfinite": ' + token + '}'
            with self.subTest(token=token), self.assertRaises(ValueError):
                self.read_raw(value)
        for value in (
            original[:-1] + ', "complete": true}',
            original.replace('"main_guard_elapsed_usec": 100', '"main_guard_elapsed_usec": 1, "main_guard_elapsed_usec": 100', 1),
        ):
            with self.subTest(duplicate=value[-80:]), self.assertRaises(ValueError):
                self.read_raw(value)
        document = valid()
        for cohort in document["cohorts"]:
            for window in cohort["windows"]:
                for row in [window["anchor"], *window["rows"]]:
                    row["main_guard_elapsed_usec"] = float("inf")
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
        fields = ("time_usec", "process_frame", "rendered_frame", "main_guard_elapsed_usec",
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
