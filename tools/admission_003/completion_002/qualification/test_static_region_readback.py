"""Adverse controls for supplemental source-bound region evidence, not engine credit."""
import copy
import json
import unittest
import static_region_readback as reader


class RegionalReadbackControls(unittest.TestCase):
    def fixture(self):
        summary = {"schema":"cybersand.palette-static-region.render.v1", "expected_rows":34,
            "rows":34, "checks":101, "failures":0, "smoke_only":False, "source_revision":"a"*40,
            "driver":"opengl3_angle", "fixture_sha256":"b"*64, "guarded_return_counts":{"fills":18,"reuse":4}}
        rows = [{"case":name, "comparison":{"valid":True, "format":11, "max_rgba8_code_delta":1,
                "max_relative_rgb":1/512, "max_alpha":1/1024, "direct_sha256":"c"*64,"cached_sha256":"d"*64},
                "region":{"active":not name.endswith("_direct_fallback") and name != "ordinary_grid_startup31",
                    "pending_draw":False, "max_storage_texels":1048576,"halo":8,
                    "guarded_fill_returns":18,"guarded_reuse_returns":4}} for name in reader.REGION_CASES]
        return summary, rows

    def raw(self, summary, rows):
        return "\n".join([*("PALETTE_STATIC_REGION_ROW " + json.dumps(row) for row in rows),
                         "PALETTE_STATIC_REGION_RENDER_RESULT " + json.dumps(summary)])

    def validate(self, summary, rows, control=True):
        return reader.validate_render(self.raw(summary,rows), "a"*40, "windows", {"fixture_sha256":"b"*64}, lambda _:control)

    def test_complete_population_uses_original_numeric_boundary(self):
        summary, rows = self.fixture()
        self.assertEqual(len(self.validate(summary,rows)["rows"]), 34)
        for key, value in (("max_rgba8_code_delta",2),("max_relative_rgb",1/512+1e-9),("max_alpha",1/1024+1e-9),
                           ("max_alpha",float("nan")),("format",5),("valid",False)):
            bad = copy.deepcopy(rows)
            bad[0]["comparison"][key] = value
            with self.subTest(key=key,value=value), self.assertRaises(ValueError): self.validate(summary,bad)

    def test_incomplete_or_wrong_source_cannot_look_green(self):
        summary, rows = self.fixture()
        for key, value in (("rows",8),("checks",100),("failures",1),("smoke_only",True),
                           ("source_revision","e"*40),("fixture_sha256","e"*64),("driver","opengl3")):
            with self.subTest(key=key), self.assertRaises(ValueError): self.validate(summary|{key:value},rows)
        with self.assertRaises(ValueError): self.validate(summary,rows,False)
        with self.assertRaises(ValueError): self.validate(summary,rows[:-1])
        with self.assertRaises(ValueError): self.validate(summary,[*rows[:-1],rows[0]])
        bad = copy.deepcopy(rows); bad[0]["region"]["pending_draw"] = True
        with self.assertRaises(ValueError): self.validate(summary,bad)
        bad = copy.deepcopy(rows); bad[11]["region"]["active"] = True
        with self.assertRaises(ValueError): self.validate(summary,bad)

    def trace(self, owner=11):
        rows = [{"schema":"cybersand.palette-static-region.trace.v1","diagnostic":True,"source":"a"*40,
                 "process_id":99,"owner_id":owner,"row":index+1,"max_rows":128,"interval_usec":10000000,
                 "requested":True,"time_usec":10000000*index,"rendered_frame":index*60,"process_frame":index*60,
                 "dropped":0,"observer_calls":index+1,"observer_elapsed_usec_before_row":index,
                 "previous_emission_elapsed_usec":index,"region":{"active":True,"guarded_reuse_returns":index*50,
                    "guarded_fill_returns":1,"fills":1,"reuse_updates":index*50}} for index in range(2)]
        summary = {"schema":"cybersand.palette-static-region.trace-summary.v1","diagnostic":True,"source":"a"*40,
                   "process_id":99,"owner_id":owner,"max_rows":128,"rows":2,"dropped":0,
                   "observer_calls":120,"observer_elapsed_usec_before_summary":23,"region":rows[-1]["region"]}
        return rows, summary

    def trace_raw(self, rows, summary):
        return "\n".join([*("PALETTE_STATIC_REGION_TRACE "+json.dumps(row) for row in rows),
                         "PALETTE_STATIC_REGION_TRACE_SUMMARY "+json.dumps(summary)])

    def test_trace_joins_actual_main_lifetimes_separately(self):
        a, summary_a = self.trace(11); b, summary_b = self.trace(22)
        raw = self.trace_raw(a,summary_a)+"\n"+self.trace_raw(b,summary_b)
        result = reader.validate_trace(raw,"a"*40,99)
        self.assertEqual(result["actual_main_lifetimes"],2)
        self.assertFalse(result["full_admission"])
        for key,value in (("rows",3),("owner_id",33),("dropped",-1),("source","e"*40)):
            with self.subTest(key=key),self.assertRaises(ValueError):
                reader.validate_trace(self.trace_raw(a,summary_a|{key:value}),"a"*40,99)

    def test_trace_requires_returned_reuse_and_bounded_observation(self):
        rows,summary=self.trace()
        for changed in (rows[:1], [rows[0],rows[1]|{"row":1}], [rows[0],rows[1]|{"time_usec":9999999}],
                        [row|{"region":{"active":False,"guarded_reuse_returns":0}} for row in rows]):
            with self.assertRaises(ValueError): reader.validate_trace(self.trace_raw(changed,summary),"a"*40,99)
        with self.assertRaises(ValueError): reader.validate_trace(self.trace_raw(rows,summary),"a"*40,100)
        for changed in ([rows[0],rows[1]|{"time_usec":float("inf")}],
                        [rows[0],rows[1]|{"region":rows[1]["region"]|{"guarded_reuse_returns":float("inf")}}]):
            with self.assertRaises(ValueError): reader.validate_trace(self.trace_raw(changed,summary),"a"*40,99)
        with self.assertRaises(ValueError): reader.rows('X {"a":1,"a":2}', 'X ')


class JointRegionalReadbackControls(unittest.TestCase):
    def fixture(self):
        hashes = {key:"b"*64 for key in ("shader_sha256", "helper_sha256", "certificate_sha256",
            "selector_sha256", "oracle_sha256", "hdr_reader_sha256", "base_fixture_sha256", "fixture_sha256")}
        summary = {"schema":"cybersand.palette-static-region.render-domain.v1", "expected_rows":12,
            "rows":12, "checks":74, "failures":0, "smoke_only":False, "source_revision":"a"*40,
            "driver":"opengl3_angle", "expected_cases":list(reader.DOMAIN_REGION_CASES),
            "guarded_return_counts":{"fills":7,"reuse":2}, **hashes}
        details = []
        for name in reader.DOMAIN_REGION_CASES:
            chosen = name != "mask7_foreign_same_bytes_direct_fallback"
            def palette(active):
                return {"variant":"angle_bounded_crossfade", "program_specialization":"material_domain" if active else "none",
                    "absent_material_families":7 if active else 0, "source_bound":True, "source_file_bound":True,
                    "source_sha256":"b"*64,"source_file_sha256":"b"*64,"full_history_transport":False,
                    "variant_sha256":reader.MASK7_VARIANT_SHA256 if active else reader.GENERIC_VARIANT_SHA256}
            details.append({"case":name,"comparison":{"valid":True,"format":11,"max_rgba8_code_delta":1,
                "max_relative_rgb":1/512,"max_alpha":1/1024,"direct_sha256":"c"*64,"cached_sha256":"d"*64},
                "region":{"active":not name.endswith("_direct_fallback"),"pending_draw":False,"halo":8,
                    "max_storage_texels":1048576,"guarded_fill_returns":7,"guarded_reuse_returns":2},
                "domain":{"active":chosen,"absent_families":7 if chosen else 0},
                "candidate_palette":palette(chosen),"reference_palette":palette(False)})
        return summary, details, hashes

    def raw(self, summary, details):
        return "\n".join([*("PALETTE_STATIC_REGION_DOMAIN_ROW "+json.dumps(row) for row in details),
                          "PALETTE_STATIC_REGION_DOMAIN_RENDER_RESULT "+json.dumps(summary)])

    def validate(self, summary, details, hashes, hdr=True):
        return reader.validate_domain_render(self.raw(summary,details),"a"*40,"windows",hashes,lambda _:hdr)

    def test_joint_exact_population_and_precise_source_are_required(self):
        summary, details, hashes = self.fixture()
        self.assertEqual(len(self.validate(summary,details,hashes)["rows"]),12)
        for key,value in (("checks",73),("failures",False),("source_revision","e"*40),
                          ("driver","opengl3"),("base_fixture_sha256","e"*64),("selector_sha256","e"*64)):
            with self.subTest(key=key), self.assertRaises(ValueError):self.validate(summary|{key:value},details,hashes)
        with self.assertRaises(ValueError):self.validate(summary,details[:-1],hashes)
        with self.assertRaises(ValueError):self.validate(summary,list(reversed(details)),hashes)
        with self.assertRaises(ValueError):self.validate(summary,details,hashes,False)

    def test_joint_reference_domain_fallback_and_returned_target_cannot_alias(self):
        summary, details, hashes = self.fixture()
        mutations = [
            lambda r:r[0]["candidate_palette"].update(program_specialization="none"),
            lambda r:r[0]["candidate_palette"].update(variant_sha256=reader.GENERIC_VARIANT_SHA256),
            lambda r:r[0]["reference_palette"].update(program_specialization="material_domain"),
            lambda r:r[0]["reference_palette"].update(full_history_transport=True),
            lambda r:r[0]["candidate_palette"].update(source_file_bound=False),
            lambda r:r[0]["domain"].update(absent_families=31),
            lambda r:r[8]["domain"].update(active=True),
            lambda r:r[6]["region"].update(active=True),
            lambda r:r[0]["region"].update(pending_draw=True),
            lambda r:r[0]["region"].update(halo=7),
            lambda r:r[-1]["region"].update(guarded_reuse_returns=3),
        ]
        for index, mutate in enumerate(mutations):
            bad=copy.deepcopy(details);mutate(bad)
            with self.subTest(index=index), self.assertRaises(ValueError):self.validate(summary,bad,hashes)

    def test_joint_original_numeric_bounds_and_strict_json_remain_required(self):
        summary, details, hashes = self.fixture()
        for key,value in (("max_relative_rgb",1/512+1e-9),("max_alpha",1/1024+1e-9),
                          ("max_rgba8_code_delta",2),("max_alpha",float("inf")),("max_alpha",True)):
            bad=copy.deepcopy(details);bad[0]["comparison"][key]=value
            with self.subTest(key=key,value=value),self.assertRaises(ValueError):self.validate(summary,bad,hashes)
        raw=self.raw(summary,details).replace('"failures": 0','"failures": 0, "failures": 0')
        with self.assertRaises(ValueError):reader.validate_domain_render(raw,"a"*40,"windows",hashes,lambda _:True)


if __name__ == "__main__":
    unittest.main()
