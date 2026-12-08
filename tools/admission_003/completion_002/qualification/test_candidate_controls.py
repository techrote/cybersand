#!/usr/bin/env python3
"""Reject plausible but incomplete qualification and preserve original bounds."""
import json
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run_candidate_controls as candidate


class ScopeControls(unittest.TestCase):
    def test_vapour_group_executes_all_three_original_registrations(self):
        discovered = candidate.runner.discover_cases()
        selected = candidate.select_cases("vapour-controls", "windows", discovered)
        self.assertEqual([case.name for case in selected], list(candidate.VAPOUR_CONTROLS))
        for case in selected:
            registered = next(row for row in discovered if row.name == case.name)
            self.assertEqual(case.timeout, registered.timeout)
            self.assertEqual(case.requires_display, registered.requires_display)
            self.assertEqual(case.flags[-len(registered.flags):], registered.flags)
        self.assertEqual(len(selected), 3)

    def test_mature_retains_literal_original_population_and_watchdog(self):
        cases = candidate.runner.discover_cases()
        selected = candidate.select_cases("mature", "windows", cases)
        self.assertEqual(selected, candidate.foundation.select_cases(cases, "megaflora"))
        self.assertEqual(selected[0].timeout, 1200.0)

    def test_main_graphical_uses_unchanged_fixture_and_evaluator_bound(self):
        selected = candidate.select_cases("main", "windows", candidate.runner.discover_cases())
        self.assertEqual(selected[0].timeout, 600.0)
        self.assertTrue(selected[0].requires_display)
        self.assertEqual(selected[0].flags, ("--rendering-driver", "opengl3_angle", "--script",
                                            "res://tests/test_cumulative_mechanical_workbench.gd"))

    def test_liquid_keeps_original_extended_natural_exit_bound(self):
        selected = candidate.select_cases("liquid", "windows", candidate.runner.discover_cases())
        self.assertEqual([case.timeout for case in selected], [3940.0, 3940.0])
        self.assertEqual([case.name for case in selected],
                         ["test_liquid_default_resource_lifetime", "test_liquid_desktop_default_host"])
        repeated = candidate.select_cases("liquid-repeat", "windows", candidate.runner.discover_cases())
        self.assertEqual(repeated, [selected[1], selected[1]])

    def test_liquid_assertions_do_not_hide_crash_or_nonzero_exit(self):
        footer = "LIQUID_DESKTOP_DEFAULT_HOST: 86 assertions; 0 failures"
        record = {"returncode":0, "natural_completion":True, "status":"passed"}
        self.assertTrue(candidate.validate_liquid_host(footer, record)["natural_zero_exit"])
        for changed in ({"returncode":0xC0000005}, {"natural_completion":False}, {"status":"timeout"}, {"returncode":17}):
            with self.subTest(changed=changed), self.assertRaises(ValueError):
                candidate.validate_liquid_host(footer, record | changed)
        for raw in (footer.replace("86", "85"), footer.replace("0 failures", "1 failures"), footer + "\n" + footer):
            with self.assertRaises(ValueError): candidate.validate_liquid_host(raw, record)

    def test_59_exact_hdr_rows_need_actual_angle(self):
        row = {"rows":59, "exact_rows":59, "adverse_rows":59, "failures":0,
               "smoke_only":False, "driver":"opengl3_angle"}
        details = [{"name":str(i), "exact":True, "adverse_control_differs":True,
                    "domain":{"active":True, "absent_families":1},
                    "variant":{"variant":"angle_bounded_crossfade", "program_specialization":"material_domain"}}
                   for i in range(59)]
        control = {"ok":True, "pixels":10, "differences":[], "format":11, "error":""}
        def raw(): return ("PALETTE_MATERIAL_DOMAIN_RENDER_RESULT " + json.dumps(row) + "\n"
            + "FOUNDATION_HDR_READBACK_CONTROL " + json.dumps(control) + "\n"
            + "\n".join("PALETTE_MATERIAL_DOMAIN_RENDER_ROW " + json.dumps(item) for item in details))
        self.assertEqual(candidate.validate_domain_render(raw())["summary"], row)
        for field, value in (("rows", 2), ("exact_rows", 58), ("adverse_rows", 0),
                             ("failures", 1), ("smoke_only", True), ("driver", "opengl3")):
            with self.subTest(field=field):
                old = row[field]
                row[field] = value
                with self.assertRaises(ValueError): candidate.validate_domain_render(raw())
                row[field] = old
        with self.assertRaises(ValueError): candidate.validate_domain_render(raw() + "\n" + raw())
        details.pop()
        with self.assertRaises(ValueError): candidate.validate_domain_render(raw())

    def test_missing_or_duplicate_registration_is_a_failure(self):
        cases = candidate.runner.discover_cases()
        name = "test_liquid_default_resource_lifetime"
        with self.assertRaises(ValueError):
            candidate.select_cases("liquid", "windows", [case for case in cases if case.name != name])
        with self.assertRaises(ValueError):
            candidate.select_cases("liquid", "windows", cases + [case for case in cases if case.name == name])

    def test_additional_masks_require_complete_distinct_population_and_real_fallback(self):
        masks = sorted(set(range(32)) - {31, 30, 29, 27, 23, 15})
        details = [{"name":"mask_"+str(mask), "exact":True, "adverse_control_differs":True,
                    "domain":{"active":mask != 0, "absent_families":mask},
                    "variant":{"variant":"angle_bounded_crossfade", "program_specialization":"material_domain" if mask else "none"}}
                   for mask in masks]
        footer = {"rows":26, "exact_rows":26, "adverse_rows":26, "failures":0,
                  "smoke_only":False, "additional_mask_coverage":True, "driver":"opengl3_angle"}
        def raw():
            return ("PALETTE_MATERIAL_DOMAIN_RENDER_RESULT " + json.dumps(footer) + "\n"
                + "FOUNDATION_HDR_READBACK_CONTROL " + json.dumps({"ok":True,"pixels":10,
                    "differences":[],"format":11,"error":""}) + "\n"
                + "\n".join("PALETTE_MATERIAL_DOMAIN_RENDER_ROW " + json.dumps(row) for row in details))
        self.assertEqual(len(candidate.validate_domain_render(raw(), True)["rows"]), 26)
        for index, field, bad in ((1,"program_specialization","none"), (0,"program_specialization","material_domain"),
                                  (1,"variant","angle_material_domain")):
            original = details[index]["variant"][field]
            details[index]["variant"][field] = bad
            with self.assertRaises(ValueError): candidate.validate_domain_render(raw(), True)
            details[index]["variant"][field] = original
        with self.assertRaises(ValueError): candidate.validate_domain_render(raw(), False)
        details[0]["domain"]["active"] = True
        with self.assertRaises(ValueError): candidate.validate_domain_render(raw(), True)
        details[0]["domain"]["active"] = False
        details[1]["domain"]["absent_families"] = 0
        with self.assertRaises(ValueError): candidate.validate_domain_render(raw(), True)

    def test_five_batches_cover_every_original_mask_once_with_unchanged_ordinals(self):
        original=sorted(set(range(32))-{31,30,29,27,23,15})
        combined=[mask for values in candidate.MASK_BATCHES.values() for mask in values]
        self.assertEqual(combined,original)
        self.assertEqual(len(candidate.RENDER_CONTROLS),7)
        self.assertEqual(len(candidate.MASK_CASES),5)
        for batch,masks in candidate.MASK_BATCHES.items():
            footer={"rows":len(masks),"exact_rows":len(masks),"adverse_rows":len(masks),"failures":0,
                "smoke_only":False,"additional_mask_coverage":True,"driver":"opengl3_angle",
                "additional_mask_batch":batch,"additional_mask_population":26,
                "mask_population_indices":[original.index(mask) for mask in masks]}
            details=[{"name":"mask_"+str(mask),"exact":True,"adverse_control_differs":True,
                "domain":{"active":mask!=0,"absent_families":mask},
                "variant":{"variant":"angle_bounded_crossfade","program_specialization":"material_domain" if mask else "none"}}
                for mask in masks]
            def raw():
                return ("PALETTE_MATERIAL_DOMAIN_RENDER_RESULT "+json.dumps(footer)+"\n"
                    +"FOUNDATION_HDR_READBACK_CONTROL "+json.dumps({"ok":True,"pixels":10,"differences":[],"format":11,"error":""})+"\n"
                    +"\n".join("PALETTE_MATERIAL_DOMAIN_RENDER_ROW "+json.dumps(row) for row in details))
            self.assertEqual(len(candidate.validate_domain_render(raw(),True,batch)["rows"]),len(masks))
            with self.assertRaises(ValueError): candidate.validate_domain_render(raw(),True)
            footer["mask_population_indices"]=list(reversed(footer["mask_population_indices"]))
            with self.assertRaises(ValueError): candidate.validate_domain_render(raw(),True,batch)
            footer["mask_population_indices"]=[original.index(mask) for mask in masks]
            footer["additional_mask_population"]=25
            with self.assertRaises(ValueError): candidate.validate_domain_render(raw(),True,batch)
            footer["additional_mask_population"]=26
            footer["additional_mask_batch"]=batch % 5 + 1
            with self.assertRaises(ValueError): candidate.validate_domain_render(raw(),True,batch)
            footer["additional_mask_batch"]=batch
            details[0]["name"]="mask_31"
            details[0]["domain"]={"active":True,"absent_families":31}
            details[0]["variant"]["program_specialization"]="material_domain"
            with self.assertRaises(ValueError): candidate.validate_domain_render(raw(),True,batch)

    def test_default_on_off_cannot_alias_after_startup_policy_change(self):
        self.assertEqual(candidate.material_domain_environment("default"), {})
        self.assertEqual(candidate.material_domain_environment("off"), {"CYBERSAND_PALETTE_MATERIAL_DOMAIN":"0"})
        self.assertEqual(candidate.material_domain_environment("on"), {"CYBERSAND_PALETTE_MATERIAL_DOMAIN":"1"})
        for selection, policy, active, mask in (("default","measured",True,31), ("on","all",True,7), ("off","off",False,0)):
            receipt = {"first_requested_world_drawn":True,
                "palette_shader":{"variant":"angle_bounded_crossfade", "program_specialization":"material_domain" if active else "none"},
                "material_publication":{"palette_material_domain_policy":policy,
                    "palette_material_domain":{"active":active,"absent_families":mask}}}
            self.assertIn("Installed-world", candidate.validate_installed_world(receipt, selection))
            for other in {"default","off","on"} - {selection}:
                with self.assertRaises(ValueError): candidate.validate_installed_world(receipt, other)
            if selection == "default":
                receipt["material_publication"]["palette_material_domain"]["absent_families"] = 7
                with self.assertRaises(ValueError): candidate.validate_installed_world(receipt, selection)

    def test_default_mature_mask_is_distinct_from_default_blank_startup(self):
        receipt = {"first_requested_world_drawn":True,
            "palette_shader":{"variant":"angle_bounded_crossfade", "program_specialization":"material_domain"},
            "material_publication":{"palette_material_domain_policy":"measured",
                "palette_material_domain":{"active":True,"absent_families":7}}}
        candidate.validate_installed_world(receipt, "default", "mature")
        with self.assertRaises(ValueError): candidate.validate_installed_world(receipt, "default", "main")
        raw = "WORKBENCH_LAUNCH_READY " + json.dumps(receipt)
        self.assertEqual(candidate.validate_readiness_log(raw, receipt, "default", "mature"), [receipt])
        stale = json.loads(json.dumps(receipt))
        stale["material_publication"]["palette_material_domain_policy"] = "startup"
        with self.assertRaises(ValueError): candidate.validate_readiness_log(raw, stale, "default", "mature")
        with self.assertRaises(ValueError): candidate.validate_installed_world(stale, "default", "mature")
        for mask in (0, 1, 15, 31):
            stale = json.loads(json.dumps(receipt))
            stale["material_publication"]["palette_material_domain"]["absent_families"] = mask
            with self.subTest(mask=mask), self.assertRaises(ValueError):
                candidate.validate_installed_world(stale, "default", "mature")
        stale = json.loads(json.dumps(receipt))
        stale["palette_shader"]["program_specialization"] = "none"
        stale["material_publication"]["palette_material_domain"] = {"active":False,"absent_families":0,"reason":"material_domain_policy_refused"}
        with self.assertRaises(ValueError): candidate.validate_installed_world(stale, "default", "mature")
        startup = json.loads(json.dumps(receipt))
        startup["material_publication"]["palette_material_domain"]["absent_families"] = 31
        raw = "WORKBENCH_LAUNCH_READY " + json.dumps(startup) + "\nWORKBENCH_LAUNCH_READY " + json.dumps(receipt)
        self.assertEqual(candidate.validate_readiness_log(raw, receipt, "default", "mature"), [startup, receipt])

    def test_mature_footer_requires_original_source_and_natural_shutdown(self):
        row = {"ok":True,"failures":[],"native_backend":True,"performance":{"natural_shutdown":True},
            "source_identity":{"source_sha":"a"*40,
                "performance_app_sha256":candidate.runner.sha256(candidate.ROOT / "godot/tests/test_megaflora_performance_app.gd"),
                "performance_fixture_sha256":candidate.runner.sha256(candidate.ROOT / "godot/tests/fixtures/megaflora_performance_rest_cut.json")}}
        process = {"status":"passed","returncode":0,"natural_completion":True}
        def raw(): return "MEGAFLORA_PERFORMANCE_APP_RESULT " + json.dumps(row)
        self.assertTrue(candidate.validate_mature_terminal(raw(), process, "a"*40)["terminal_ok"])
        with self.assertRaises(ValueError): candidate.validate_mature_terminal(raw(), process | {"natural_completion":False}, "a"*40)
        row["performance"]["natural_shutdown"] = False
        with self.assertRaises(ValueError): candidate.validate_mature_terminal(raw(), process, "a"*40)
if __name__ == "__main__":
    unittest.main()
