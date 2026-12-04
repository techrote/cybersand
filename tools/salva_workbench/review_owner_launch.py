"""Qualify both real shipped no-argument CMD branches in the extracted project.

The existing application readiness path is observational and opt-in. It neither
changes the scene nor creates particles. The retained Windows helper closes only
the launched GUI child's own visible window and requires natural process exit.
"""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/rapier_synthesis"))
import package_window_close as window_close

GUI = "Godot_v4.7-stable_win64.exe"
CONSOLE = "Godot_v4.7-stable_win64_console.exe"
CASES = (
    ("ordinary-owner-launch", "Open CyberSand Workbench.cmd", False),
    ("salva-owner-launch", "Open Workbench - Salva Flow.cmd", True),
)


def sha(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def runtime_frontier(extracted: Path, runtime: dict, engine: dict) -> dict:
    expected = {
        "native": (runtime["native"]["path"], runtime["native"]["sha256"]),
        "rapier": (runtime["rapier"]["path"], runtime["rapier"]["sha256"]),
        "gui": (GUI, engine["runtime_sha256"]),
        "console": (CONSOLE, engine["console_sha256"]),
    }
    result = {}
    for name, (relative, digest) in expected.items():
        path = extracted / relative
        observed = sha(path)
        if observed != digest:
            raise ValueError("Owner-launch runtime differs from qualified bytes: " + name)
        result[name] = {"path": relative, "sha256": observed, "bytes": path.stat().st_size}
        if name in runtime and result[name]["bytes"] != runtime[name]["bytes"]:
            raise ValueError("Owner-launch runtime byte count differs: " + name)
    return result


def review(extracted: Path, evidence: Path, source: str, runtime: dict, *, cleanup=None) -> list[dict]:
    if os.name != "nt":
        raise RuntimeError("Actual owner-window qualification requires Windows")
    extracted = extracted.resolve()
    evidence = evidence.resolve()
    evidence.mkdir(parents=True, exist_ok=True)
    cwd = evidence / "unrelated owner launch cwd"
    cwd.mkdir(exist_ok=False)
    manifest = json.loads((extracted / "salva-workbench-package.json").read_text())
    if manifest["source"] != source or manifest["runtime"] != runtime:
        raise ValueError("Owner-launch manifest differs from downloaded candidate")
    rows = []
    for label, launcher, selected in CASES:
        before = runtime_frontier(extracted, runtime, manifest["engine"])
        environment = os.environ.copy()
        environment.update(
            CYBERSAND_LAUNCH_READY_RECEIPT=str(evidence / (label + "-ready.json")),
            CYBERSAND_LAUNCH_QUIT_AFTER_READY="0",
            CYBERSAND_SOURCE_REVISION=source,
        )
        expected = {
            "source": source, "workbench_installed": True,
            "production_owned_requested": True, "physics_engine": "Rapier2D",
            "salva_requested": selected, "salva_selected": selected,
            "salva_enabled": selected, "particle_count": 0,
            "native_sha256": before["native"]["sha256"],
            "mechanical_sha256": before["rapier"]["sha256"],
            "executable_sha256": before["gui"]["sha256"],
        }
        if selected:
            expected.update(salva_same_workbench_space=True, salva_mutation_ready=True,
                            salva_radius=4.0, rapier_initialized=True)
        result = window_close.run(
            extracted, cwd, GUI, "res://main.tscn", evidence,
            launcher=launcher, ready_marker="WORKBENCH_LAUNCH_READY", label=label,
            environment=environment, required_ready=expected,
        )
        after = runtime_frontier(extracted, runtime, manifest["engine"])
        row = {
            "label": label, "launcher": launcher, "launcher_arguments": [],
            "salva_selected": selected, "process": result,
            "runtime_before": before, "runtime_after": after,
            "natural_completion": result.get("joined") is True
                and result.get("returncode") == 0 and not result.get("forced_cleanup"),
            "owner_physical_acceptance": False,
        }
        (evidence / (label + "-qualification.json")).write_text(
            json.dumps(row, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        rows.append(row)
        if not result["ok"] or not row["natural_completion"] or before != after:
            raise ValueError("Shipped no-argument Workbench launcher failed: " + label)
        if cleanup is not None:
            cleanup()
    return rows
