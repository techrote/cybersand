#!/usr/bin/env python3
"""Registered recovery profile for the unchanged reciprocal renewal apparatus.

The older material-closure profile stays unchanged. This profile binds its own
actual branch, workflow, source, controller bytes and target-OS executions. It
does not publish runtimes or expand reciprocal research/owner acceptance.
"""
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BRANCH = "integration/cumulative-production-admission-recovery-002"
WORKFLOW = ".github/workflows/cumulative-recovery-reciprocal.yml"
QUALIFICATION = "CUMULATIVE-PRODUCTION-ADMISSION-RECOVERY-002-RECIPROCAL-COHERENCE"
EXTRA_INPUTS = (
    "tools/cumulative_recovery/reciprocal_renewal.py",
    "tools/cumulative_recovery/reciprocal_consumer.py",
    "tools/swarm45/shared.py",
    "tools/swarm006/qualify_workbench.py",
    "tools/swarm006/runtime_custody.py",
    "tools/ci/materialize_lfs.py",
    "tools/rapier_synthesis/qualify.py",
    "tools/rapier_synthesis/run_workloads.py",
    "tools/ci/run_windows_godot_regressions.py",
    "third_party/godot-runtime.lock.json",
    WORKFLOW,
)


def load_profile():
    spec = spec_from_file_location("_cumulative_recovery_reciprocal_base",
                                  ROOT / "tools/material_convergence/reciprocal_renewal.py")
    base = module_from_spec(spec)
    spec.loader.exec_module(base)
    original_workflow = base.WORKFLOW
    base.BRANCH, base.WORKFLOW, base.QUALIFICATION = BRANCH, WORKFLOW, QUALIFICATION
    base.BUILD_HELPERS = tuple(dict.fromkeys(
        [name for name in base.BUILD_HELPERS if name != original_workflow] + list(EXTRA_INPUTS)))
    return base


renewal = load_profile()


if __name__ == "__main__":
    renewal.main()
