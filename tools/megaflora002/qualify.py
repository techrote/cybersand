#!/usr/bin/env python3
"""Run the inherited botanical suite plus compact-state and material regressions.

This entry point preserves every predecessor probe. Native evidence and captured
pixels remain separate from application qualification and physical acceptance.
"""
import importlib.util
from pathlib import Path

PATH = Path(__file__).resolve().parents[1] / "megaflora/qualify.py"
spec = importlib.util.spec_from_file_location("megaflora_predecessor_qualification", PATH)
runner = importlib.util.module_from_spec(spec)
spec.loader.exec_module(runner)
runner.TESTS += ["test_megaflora002_state", "test_botanical_cache_mutations", "test_botanical_cache_residency", "test_botanical_noop_cache", "test_material_convergence_prepared", "test_workbench_extent", "test_material_renaissance_quality",
                 "test_material_renaissance_exotic", "test_material_renaissance_persistence",
                 "material_renaissance002_artistic_tests"]
runner.EMBEDDED_WORLD_TESTS.add("test_material_renaissance_quality")

if __name__ == "__main__":
    runner.main()
