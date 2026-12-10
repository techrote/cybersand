#!/usr/bin/env python3
"""Run the retained native timer observer with additive worker wait boundaries.

The original producer, original Mature exercise, original reader and literal
1200-second watchdog remain in use. This wrapper adds the existing diagnostic
flag only to fresh application environments. It grants no B admission credit.
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[3]
ORIGINAL = ROOT / "tools/admission_003/completion_002/cadence"
sys.path.insert(0, str(ORIGINAL))
import run_diagnostic


def main() -> int:
    # All original command-line validation and runtime custody remain in main.
    # The additional trace is disabled in normal launches and in helper controls.
    fresh = run_diagnostic.fresh_environment

    def observed_environment(*args, **kwargs):
        environment = fresh(*args, **kwargs)
        environment["CYBERSAND_DIAG_CADENCE_WAIT_BOUNDARIES"] = "1"
        return environment

    run_diagnostic.fresh_environment = observed_environment
    print("006B_TIMER_OBSERVER " + json.dumps({
        "source": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
        "wrapper_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        "original_runner_sha256": hashlib.sha256((ORIGINAL / "run_diagnostic.py").read_bytes()).hexdigest(),
        "worker_sha256": hashlib.sha256((ROOT / "godot/scripts/simulation_worker.gd").read_bytes()).hexdigest(),
        "diagnostic_only": True, "admission": False,
        "clock_domains": "Native QPC and Godot-relative ticks remain distinct; no kernel latency attribution.",
    }), flush=True)
    return run_diagnostic.main()


if __name__ == "__main__":
    raise SystemExit(main())
