import copy
import unittest

import draw_probe as probe


def fixture(variant="instrumented"):
    observed = variant in ("instrumented", "text_only", "graph_only")
    row = [900000, 100, 5, 2, 10, 2, 3, 4, 2, 3, 4, 2, 3, 4, 20, 0,
           0 if variant == "graph_only" else 5, 0 if variant == "text_only" else 3]
    measured = [row[:], row[:]]
    measured[0][0], measured[1][0] = 1100000, 2100000
    rows = [row] + measured if observed else []
    trace = {"capacity":8192, "total":100, "overwritten":0, "first_retained_usec":500000,
             "last_retained_usec":32000000, "covers_measurement_start":True,
             "measurement_usec":[1100000, 2100000, 3100000, 4100000, 5100000, 6100000]}
    return {"diagnostic_variant":variant, "diagnostic_only":True, "probe_installed":True,
            "production_mode":"off" if variant == "off" else "compact", "diagnostic_disclosure":copy.deepcopy(probe.DISCLOSURE),
            "diagnostic_banner_text":probe.DISCLOSURE["prefix"] + f"{variant:<12}",
            "measurement_started_monotonic_usec":1000000, "measurement_ended_monotonic_usec":31000000,
            "callback_trace":copy.deepcopy(trace), "frame_post_draw_trace":copy.deepcopy(trace),
            "observer_start":{"draw_calls":5}, "observer_end":{"draw_calls":7},
            "draw_probe":{"schema":"wb-draw-regions-v1", "diagnostic_variant":variant, "instrumented":observed,
                "capacity":128, "count":len(rows), "total_records":len(rows), "overwritten_records":0,
                "payload_bytes":128*len(probe.FIELDS)*8 if observed else 0, "fields":list(probe.FIELDS), "records":rows}}


class ProbeCustodyTests(unittest.TestCase):
    def test_forward_reverse_schedule(self):
        values = [a["diagnostic_variant"] for a in probe.schedule()]
        self.assertEqual(values, list(probe.VARIANTS)+list(reversed(probe.VARIANTS)))
        self.assertEqual(len({a["id"] for a in probe.schedule()}), 10)

    def test_all_five_variants_are_separate_diagnostics(self):
        for variant in probe.VARIANTS:
            probe.verify_probe(fixture(variant), variant)

    def test_no_hidden_normal_probe(self):
        data = fixture("normal")
        data["draw_probe"]["records"] = fixture()["draw_probe"]["records"]
        with self.assertRaises(ValueError): probe.verify_probe(data, "normal")

    def test_variant_substitution_refuses(self):
        data = fixture()
        for key, value in (("diagnostic_only",False), ("production_mode","text_only"), ("diagnostic_variant","normal"),
                           ("diagnostic_banner_text","COMPACT ACCEPTED")):
            changed = copy.deepcopy(data); changed[key] = value
            with self.assertRaises(ValueError): probe.verify_probe(changed,"instrumented")
        with self.assertRaises(ValueError): probe.verify_probe(data,"unknown")

    def test_lost_trace_and_draw_coverage_refuse(self):
        data = fixture(); data["callback_trace"]["covers_measurement_start"] = False
        with self.assertRaises(ValueError): probe.verify_probe(data,"instrumented")
        data = fixture(); data["observer_end"]["draw_calls"] += 1
        with self.assertRaises(ValueError): probe.verify_probe(data,"instrumented")

    def test_overlapping_regions_and_false_ablation_refuse(self):
        data = fixture(); data["draw_probe"]["records"][1][2] = 1000
        with self.assertRaises(ValueError): probe.verify_probe(data,"instrumented")
        data = fixture("graph_only"); data["draw_probe"]["records"][1][16] = 5
        with self.assertRaises(ValueError): probe.verify_probe(data,"graph_only")
        data = fixture("text_only"); data["draw_probe"]["records"][1][17] = 3
        with self.assertRaises(ValueError): probe.verify_probe(data,"text_only")

    def test_bounded_record_disclosure_refuses_tamper(self):
        for key,value in (("capacity",129),("overwritten_records",1),("payload_bytes",0)):
            data = fixture(); data["draw_probe"][key] = value
            with self.assertRaises(ValueError): probe.verify_probe(data,"instrumented")


if __name__ == "__main__":
    unittest.main()
