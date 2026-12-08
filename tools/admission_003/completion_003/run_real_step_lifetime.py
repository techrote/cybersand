#!/usr/bin/env python3
"""Reproduce the supplemental G lifetime witness without selecting a new runtime."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import subprocess
import sys

SOURCE = "42a4b55a0b338343828af2b3d6aa4424dd03cacb"
TREE = "caf3582411574edf0676711acf48a93612afc352"
FIXTURE_SHA = "8e2175bab3427ca00f4b770adcd03b4c46c9bff076709e01f39cd85c6b813581"
ENGINE_SHA = "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75"
RUNTIMES = {
    "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so":
        "dfec66351f1adf664d411ca4d6f3764eeb89d7323ead950fa32ce09c84acbcfa",
    "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so":
        "e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e",
}
ORIGINALS = (
    "godot/tests/test_workbench_step_material_completion.gd",
    "godot/tests/test_workbench_wave.gd",
    "godot/tests/play_life010_live_delivery_worker.gd",
    "godot/scripts/main.gd",
    "godot/scripts/simulation_worker.gd",
)
TARGET = "godot/tests/probe_paused_step_lifetime.gd"


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repository", type=Path, required=True)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--fixture", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--check-only", action="store_true")
    args = parser.parse_args()
    repo, engine, fixture, out = (getattr(args, key).resolve() for key in
                                  ("repository", "godot", "fixture", "output"))
    sys.path[:0] = [str(repo / "tools/ci"), str(repo / "tools/admission_003/completion_002/qualification")]

    def git(*argv):
        return subprocess.check_output(["git", *argv], cwd=repo, text=True, timeout=60).strip()

    def identity():
        if git("rev-parse", "HEAD") != SOURCE or git("rev-parse", "HEAD^{tree}") != TREE:
            raise ValueError("The actual application checkout must be exact G")
        changed = set(git("diff", "--name-only", "HEAD", "--").splitlines())
        if not changed <= set(RUNTIMES):
            raise ValueError("Unexpected tracked source changes: " + repr(sorted(changed - set(RUNTIMES))))
        from coverage_inventory import untracked_source
        unknown = untracked_source(repo)
        if unknown:
            raise ValueError("Untracked application source: " + repr(unknown))
        for relative, expected in RUNTIMES.items():
            if digest(repo / relative) != expected:
                raise ValueError("Unselected or unauthenticated runtime: " + relative)
        if digest(engine) != ENGINE_SHA or digest(fixture) != FIXTURE_SHA:
            raise ValueError("Engine or supplemental fixture bytes do not match")
        return {relative: digest(repo / relative) for relative in ORIGINALS}

    if sys.platform != "linux":
        raise ValueError("This receipt reproducer is bound to the authenticated Linux G runtime")
    original_hashes = identity()
    if (repo / TARGET).exists() or (repo / TARGET).is_symlink():
        raise ValueError("The supplemental target must be absent; existing user files are never replaced")
    if out.exists():
        raise ValueError("Use a new isolated output directory")
    if args.check_only:
        print(json.dumps({"status": "guard-passed", "source": SOURCE, "tree": TREE,
                          "fixture_sha256": FIXTURE_SHA, "execution_claim": False}))
        return 0

    import run_godot_regressions as runner
    from isolated_cli import fresh_environment
    if runner.ROOT.resolve() != repo:
        raise ValueError("Original process supervisor came from another checkout")
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.supplemental-real-step-reproducer.v1", "status": "running",
              "source_revision": SOURCE, "tree": TREE, "original_source_hashes": original_hashes,
              "fixture_sha256": FIXTURE_SHA, "engine_sha256": ENGINE_SHA, "runtime_hashes": RUNTIMES,
              "scope": "Supplemental headless lifetime witness; no graphical, startup, performance or admission credit"}

    def save():
        runner.write_json(out / "receipt.json", report)

    save()
    created = False
    try:
        # Exclusive creation refuses a racing file. Only this unregistered probe is written.
        with (repo / TARGET).open("xb") as target:
            created = True
            target.write(fixture.read_bytes())
        env = fresh_environment(out / "profiles", "step", {
            key: value for key, value in os.environ.items()
            if not key.startswith(("CYBERSAND_", "MEGAFLORA_"))
        })
        env.update(GODOT_SILENCE_ROOT_WARNING="1", CYBERSAND_CI_WATCHDOG_SCALE="1",
                   CYBERSAND_STEP_LIFETIME_OUTPUT=str(out), CYBERSAND_SOURCE_REVISION=SOURCE)
        case = runner.Case("probe_paused_step_lifetime", ("--script", "res://tests/probe_paused_step_lifetime.gd"), 1200, 3.0)
        process, failed = runner.run_case(str(engine), case, out, "case", env=env)
        log_path = out / process["log"]
        summaries = [json.loads(line.split(" ", 1)[1]) for line in log_path.read_text(errors="replace").splitlines()
                     if line.startswith("REAL_STEP_LIFETIME_RESULT ")]
        passed = not failed and len(summaries) == 1 and not summaries[0]["failures"]
        if len(summaries) == 1:
            summary = summaries[0]
            rows = summary["lifetime_observations"]
            passed = passed and summary.get("source_revision") == SOURCE
            passed = passed and summary.get("fixture_sha256") == FIXTURE_SHA
            passed = passed and [row.get("label") for row in rows] == [
                "duplicate_completion_same_world", "cancel_and_replace",
                "late_completion_after_replacement", "stop_join"]
            # The fixed fixture executes additional real assertions when a UI
            # attempt takes its ordinary route. Preserve the literal count;
            # do not require the prior run's67 on a different route schedule.
            passed = passed and isinstance(summary.get("checks"), int) and summary["checks"] > 0
            for row in rows:
                for packet in row.get("packets", []):
                    passed = passed and digest(out / packet["artifact"]) == packet["sha256"]
                    passed = passed and digest(out / packet["json_artifact"]) == packet["json_sha256"]
        report.update(status="passed" if passed else "failed", process=process, summary=summaries,
                      log_sha256=digest(log_path))
    except Exception as error:
        report.update(status="failed", error=type(error).__name__ + ": " + str(error))
    finally:
        if created and (repo / TARGET).is_file() and digest(repo / TARGET) == FIXTURE_SHA:
            (repo / TARGET).unlink()
        report["supplemental_overlay_removed"] = not (repo / TARGET).exists()
        try:
            report["source_and_runtime_unchanged"] = identity() == original_hashes
        except Exception as error:
            report["source_and_runtime_unchanged"] = False
            report["final_identity_error"] = str(error)
        if not report["supplemental_overlay_removed"] or not report["source_and_runtime_unchanged"]:
            report["status"] = "failed"
        save()
    print(json.dumps({key: report[key] for key in ("status", "source_and_runtime_unchanged", "supplemental_overlay_removed")}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
