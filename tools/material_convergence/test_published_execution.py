"""Published execution refuses inherited, edited and incomplete runtime evidence."""
from copy import deepcopy
import re
import unittest
from unittest.mock import patch

import published_execution as subject

SOURCE, PUBLISHED, RUNTIME = "a" * 40, "b" * 40, "c" * 64


def result():
    counts, developed = [0] * 198, [0] * 198
    for material in (167, 181, 190, 197):
        counts[material], developed[material] = 10, 3
    identity = {"source_commit": SOURCE, "runtime_sha256": RUNTIME, "os": "Windows"}
    population = {"cells": 512 * 512, "tuple_sha256": "d" * 64, "counts": counts,
                  "developed": developed, "flora_nutrient_low_byte": 128, "water_quantity": 4096}
    return {"ok": True, "failures": [], "checks": 37, "source_unchanged": True,
            "identity_before": deepcopy(identity), "identity_after": deepcopy(identity),
            "extent": [512, 512], "growth_ticks": 512, "successful_post_install_ticks": 1,
            "before": deepcopy(population), "after": deepcopy(population)}


class PublishedExecution(unittest.TestCase):
    def test_full_native_completion_and_literal_witness_summary(self):
        subject.retained(result(), SOURCE, RUNTIME, "windows")
        for key, replacement in (("ok", False), ("source_unchanged", False), ("growth_ticks", 511),
                                 ("successful_post_install_ticks", 0), ("checks", 0), ("extent", [256, 256])):
            changed = result(); changed[key] = replacement
            with self.subTest(key=key), self.assertRaises(ValueError):
                subject.retained(changed, SOURCE, RUNTIME, "windows")
        for section, key, replacement in (("identity_before", "runtime_sha256", "e" * 64),
                                          ("identity_after", "source_commit", "e" * 40),
                                          ("after", "water_quantity", 4095),
                                          ("after", "flora_nutrient_low_byte", 129),
                                          ("after", "tuple_sha256", "f" * 64),
                                          ("before", "cells", 1)):
            changed = result(); changed[section][key] = replacement
            with self.subTest(section=section, key=key), self.assertRaises(ValueError):
                subject.retained(changed, SOURCE, RUNTIME, "windows")
        changed = result()
        changed["before"]["counts"][181] = changed["after"]["counts"][181] = 1
        with self.assertRaises(ValueError): subject.retained(changed, SOURCE, RUNTIME, "windows")

    def test_source_parent_and_exact_path_boundary_precede_runtime_access(self):
        paths = subject.pub.allowed_paths()
        for changed, parents, dirty in ((paths | {"native/src/world.cpp"}, PUBLISHED + " " + SOURCE, b""),
                                       (paths - {next(iter(paths))}, PUBLISHED + " " + SOURCE, b""),
                                       (paths, PUBLISHED + " " + "d" * 40, b""),
                                       (paths, PUBLISHED + " " + SOURCE, b" M native/src/world.cpp")):
            def git(*args):
                if args == ("rev-parse", "HEAD"): return PUBLISHED.encode()
                if args[0] == "rev-list": return parents.encode()
                if args[0] == "diff-tree": return "\n".join(sorted(changed)).encode()
                if args[0] == "status": return dirty
                self.fail("Runtime inputs must not be accessed after a custody refusal")
            with self.subTest(changed=changed, parents=parents, dirty=dirty), patch.object(subject.pub.engine, "git", git), self.assertRaises(ValueError):
                subject.checkout(SOURCE, PUBLISHED)

    def test_successor_workflow_retains_original_contracts_and_complete_consumers(self):
        old = (subject.ROOT / ".github/workflows/megaflora-performance-001.yml").read_text()
        new = (subject.ROOT / ".github/workflows/material-performance-closure-004.yml").read_text()
        def job(text, name):
            match = re.search(r"(?ms)^  " + re.escape(name) + r":\n(.*?)(?=^  [a-z0-9_-]+:\n|\Z)", text)
            self.assertIsNotNone(match, name)
            return match[1]
        for name in ("botanical-costs", "matched-timing"):
            contract = lambda value: "\n".join(line for line in job(value, name).splitlines()
                                               if not line.startswith(("    if:", "    needs:"))).strip()
            self.assertEqual(contract(old), contract(new))
        publisher = job(new, "material-runtime-publication")
        for gate in ("material-admission-register", "amd-evidence-join", "compact-relocated", "compact-independent",
                     "reciprocal-linux", "reciprocal-windows-build", "reciprocal-windows"):
            self.assertIn("needs." + gate + ".result == 'success'", publisher)
        for target in ("linux", "windows"):
            consumer = job(new, "published-" + target)
            self.assertIn("ref: ${{ needs.material-runtime-publication.outputs.published_commit }}", consumer)
            self.assertIn("published_execution.py", consumer)
            self.assertNotIn("Copy-Item build/", consumer)
        for consumer in ("compact-relocated", "compact-independent"):
            self.assertIn("    needs: [compact-package]\n", job(new, consumer))


if __name__ == "__main__": unittest.main()
