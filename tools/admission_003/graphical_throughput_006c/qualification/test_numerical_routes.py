"""Prevent partial, skipped or different original numerical populations passing."""
import copy
from pathlib import Path
import unittest

import original_routes as routes
import run_numerical as observer


class NumericalRouteTests(unittest.TestCase):
    def test_full_history_requires_every_original_population_and_natural_exit(self):
        value = {"status": "passed", "cases": [{"name": name, "process": {"natural_completion": True, "returncode": 0}}
                 for name in ["smoke-opaque", "smoke-transparent", "full-opaque", "full-transparent", "full1080-row-wrap"]]}
        observer.validate_original("full-history-visual", value)
        for kind in ("missing", "duplicate", "timeout", "nonzero"):
            bad = copy.deepcopy(value)
            if kind == "missing": bad["cases"].pop()
            if kind == "duplicate": bad["cases"][-1] = bad["cases"][0]
            if kind == "timeout": bad["cases"][2]["process"]["natural_completion"] = False
            if kind == "nonzero": bad["cases"][2]["process"]["returncode"] = 1
            with self.subTest(kind=kind), self.assertRaises(ValueError):
                observer.validate_original("full-history-visual", bad)

    def test_live_body_cannot_relabel_reduced_fixture_as_original23(self):
        value = {"status": "passed", "registered_rows": list(range(23)),
                 "original_observer": {"source": "95ae6500b9df9450da575e2ef7f484b4f4e69304"},
                 "cases": [{"process": {"natural_completion": True, "returncode": 0}} for _ in range(2)]}
        observer.validate_original("live-body-original23", value)
        value["registered_rows"].pop()
        with self.assertRaises(ValueError): observer.validate_original("live-body-original23", value)

    def test_native_atlas_requires_real_original_linux_cohort_and_byte_equality(self):
        value = {"completed": True, "errors": [], "platform": "linux", "group": "visual", "shard_index": 1,
                 "native_parity": {"passed": True}, "import": {"natural_completion": True, "returncode": 0}}
        observer.validate_original("native-gl-atlas", value)
        for changes in ({"shard_index": 0}, {"platform": "win32"}, {"native_parity": {"passed": False}},
                        {"completed": False}, {"errors": ["lost frame"]}):
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                observer.validate_original("native-gl-atlas", {**value, **changes})

    def test_original_commands_and_outer_budget_fit_without_relaxing_children(self):
        root, out, archive = Path("/source"), Path("/evidence"), Path("/engine.zip")
        for name, spec in routes.NUMERICAL_ROUTES.items():
            command, receipt = observer.plan(name, root, "a" * 40, "b" * 40, archive, out, Path("/frozen/body.py"))
            self.assertNotIn("--smoke-only", command)
            self.assertNotIn("--watchdog-scale", command)
            self.assertTrue(receipt.is_relative_to(out))
            extra = 900 + 600 if name == "native-gl-atlas" else 600
            self.assertLess(spec["outer_seconds"] + extra, (250 if name == "native-gl-atlas" else 200) * 60)
        command, _ = observer.plan("native-gl-atlas", root, "a" * 40, "b" * 40, archive, out)
        self.assertEqual(command[-4:], ["--group", "visual", "--shard-index", "1"])


if __name__ == "__main__":
    unittest.main()
