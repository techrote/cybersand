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


if __name__ == "__main__":
    unittest.main()
