#!/usr/bin/env python3
"""Bounded additive Linux qualification; no fixture or acceptance edits."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time
import uuid


def sha(path: Path) -> str:
    return hashlib.file_digest(path.open("rb"), "sha256").hexdigest()


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--repo", type=Path, required=True)
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--steps", type=int, default=64)
    p.add_argument("--originals-only", action="store_true")
    p.add_argument("--abba-only", action="store_true")
    p.add_argument("--helper-cost", action="store_true")
    args = p.parse_args()
    assert 1 <= args.steps <= 128
    args.output.mkdir(parents=True, exist_ok=False)
    repo = args.repo.resolve()
    def git(*a: str) -> str:
        return subprocess.check_output(["git", *a], cwd=repo, text=True).strip()
    source = git("rev-parse", "HEAD")
    paths = {
        "engine": args.godot,
        "native": repo / "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
        "rapier": repo / "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
        "worker": repo / "godot/scripts/simulation_worker.gd",
        "main": repo / "godot/scripts/main.gd",
        "shared_workbench": repo / "godot/scripts/shared_workbench.gd",
        "snapshot": repo / "godot/scripts/simulation_snapshot.gd",
        "probe": repo / ("godot/tests/probe_native_step_quiescence_cost.gd" if args.helper_cost else "godot/tests/probe_native_step_quiescence_application.gd"),
        "quiescence_probe": repo / "godot/tests/probe_native_step_quiescence_application.gd",
        "inherited_probe": repo / "godot/tests/probe_native_cadence_step_boundaries.gd",
        "observer": repo / ("godot/tests/support/native_step_quiescence_cost_worker.gd" if args.helper_cost else "godot/tests/support/native_cadence_step_worker.gd"),
        "inherited_observer": repo / "godot/tests/support/native_cadence_step_worker.gd",
        "runner": Path(__file__),
    }
    identities = {k: {"path": str(v), "sha256": sha(v), "bytes": v.stat().st_size} for k, v in paths.items()}
    assert identities["native"]["sha256"] == "f40a3147e54539359e92b10c0c3f914de0cc91f26eac8b246983892e244ec314"
    changed = git("diff", "--name-only", "02ee99eb882890301af2946c4566ab8b64e587eb", "--", "godot/native_extension", "native")
    assert changed == "", f"Compiled inputs unexpectedly changed: {changed}"
    rows: list[dict] = []
    def run(label: str, script: str, enabled: bool, extra: list[str], ceiling: int) -> None:
        env = os.environ.copy()
        selected = {"CYBERSAND_NATIVE_CADENCE_MODE": "published_poll", "CYBERSAND_NATIVE_OWNER_POLICY": "normal",
                    "CYBERSAND_NATIVE_STEP_QUIESCENCE": "1" if enabled else "0",
                    "CYBERSAND_SOURCE_REVISION": source, "CYBERSAND_006B_OBSERVER_SOURCE": source}
        env.update(selected)
        command = [str(args.godot.resolve()), "--headless", "--path", str(repo / "godot"), "--script", script]
        if extra:
            command += ["--", *extra]
        log = args.output / f"{label}.log"
        before = {k: sha(v) for k, v in paths.items()}
        started = time.time_ns()
        timeout = False
        with log.open("wb") as out:
            try:
                process = subprocess.run(command, cwd=repo, env=env, stdout=out, stderr=subprocess.STDOUT, timeout=ceiling)
                code = process.returncode
            except subprocess.TimeoutExpired:
                timeout, code = True, None
        content = log.read_text(errors="replace")
        diagnostic_error = bool(re.search(r"(?m)^(?:SCRIPT ERROR|ERROR):", content))
        records = []
        for line in content.splitlines():
            if "RESULT " in line:
                try:
                    records.append(json.loads(line.split("RESULT ", 1)[1]))
                except json.JSONDecodeError:
                    pass
        row = {"label": label, "command": command, "environment": selected,
               "started_unix_ns": started, "elapsed_seconds": (time.time_ns()-started)/1e9,
               "timeout_seconds": ceiling, "timed_out": timeout, "returncode": code,
               "diagnostic_error": diagnostic_error, "log_sha256": sha(log), "records": records,
               "identities_before": before, "identities_after": {k: sha(v) for k, v in paths.items()}}
        row["passed"] = code == 0 and not timeout and not diagnostic_error and row["identities_before"] == row["identities_after"]
        rows.append(row)
        (args.output / "progress.json").write_text(json.dumps(rows, indent=2)+"\n")
        print(json.dumps({"label": label, "passed": row["passed"], "elapsed_seconds": row["elapsed_seconds"]}), flush=True)
    if not args.abba_only:
        run("quiescence-contract", "res://tests/probe_native_step_quiescence_contract.gd", True, [], 60)
        for name in ["test_workbench_paused_step_intent", "test_workbench_paused_step_adoption",
                     "test_workbench_step_completion_admission", "test_workbench_step_material_completion",
                     "test_render_cadence_contract", "test_render_cadence_worker", "test_workbench_wave"]:
            run(name, f"res://tests/{name}.gd", True, [], 300)
    if not args.originals_only:
        for index, enabled in enumerate([False, True, True, False]):
            label = f"step-{index}-{'quiescent' if enabled else 'reference'}"
            raw = args.output / f"{label}.json"
            extra = [f"--006b-output={raw.resolve()}", f"--006b-execution={uuid.uuid4().hex}",
                     f"--006b-step-count={args.steps}", "--006b-workers=1", "--006b-render-hz=1", "--006b-arm=observation"]
            extra += ["--006b-step-worker=res://tests/support/" + paths["observer"].name]
            run(label, "res://tests/" + paths["probe"].name, enabled, extra, 180)
    report = {"schema": "cybersand.006b.step-quiescence-local.v1", "source_revision": source,
              "source_tree": git("rev-parse", "HEAD^{tree}"), "identities": identities,
              "compiled_input_source": "02ee99eb882890301af2946c4566ab8b64e587eb",
              "compiled_input_diff": changed, "rows": rows, "passed": all(r["passed"] for r in rows),
              "scope": "Separate opt-in GDS owner-status candidate with pinned02ee native artifact; Linux headless only, no original Mature acceptance or new compiled-source claim"}
    (args.output / "qualification.json").write_text(json.dumps(report, indent=2)+"\n")
    raise SystemExit(0 if report["passed"] else 1)


if __name__ == "__main__":
    main()
