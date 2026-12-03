"""Compare exact callback-statistics implementations in an isolated model fixture.

This is a development microbenchmark, not the registered Workbench observer,
frame-interval, native-throughput, graphical or sustained-use qualification.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[2]
MODEL = "godot/scripts/workbench_netgraph_model.gd"
BASELINE = "8f44c4fda235bdf9b845cc4792b37e524d078694"
SCRIPT = '''extends SceneTree
const Candidate = preload("res://candidate.gd")
const Baseline = preload("res://baseline.gd")
const ITERATIONS: int = @ITERATIONS@
const PAIRS: int = 4

func _initialize() -> void:
    call_deferred("run")

func measure(model: RefCounted, now: int) -> Dictionary:
    var started: int = Time.get_ticks_usec()
    for _index: int in range(ITERATIONS):
        model._refresh_frame_statistics(now)
    var elapsed: int = Time.get_ticks_usec() - started
    return {"elapsed_usec":elapsed,"iterations":ITERATIONS,
        "mean_usec_per_refresh":float(elapsed) / ITERATIONS,
        "retained_count":model.frame_statistics.count,"statistics":model.frame_statistics}

func run() -> void:
    var populations: Array[Dictionary] = []
    for interval: int in [1000, 16667, 33333, 100000, 225000, 1000000]:
        var baseline := Baseline.new()
        var candidate := Candidate.new()
        var now: int = 1000000
        baseline.reset(now)
        candidate.reset(now)
        for index: int in range(2 * Candidate.FRAME_CAPACITY + 7):
            now += interval + index % 3
            baseline.observe_frame(now)
            candidate.observe_frame(now)
        for _index: int in range(100):
            baseline._refresh_frame_statistics(now)
            candidate._refresh_frame_statistics(now)
        var pairs: Array[Dictionary] = []
        for pair: int in range(PAIRS):
            var first: Dictionary = measure(baseline if pair % 2 == 0 else candidate, now)
            var second: Dictionary = measure(candidate if pair % 2 == 0 else baseline, now)
            var before: Dictionary = first if pair % 2 == 0 else second
            var after: Dictionary = second if pair % 2 == 0 else first
            if before.statistics != after.statistics:
                push_error("Statistics diverged")
                quit(1)
                return
            pairs.append({"pair":pair + 1,
                "order":"baseline/candidate" if pair % 2 == 0 else "candidate/baseline",
                "baseline":before,"candidate":after,
                "candidate_over_baseline":after.mean_usec_per_refresh / before.mean_usec_per_refresh})
        populations.append({"interval_usec":interval,"stored_count":candidate._frame_count,"pairs":pairs})
    var output := FileAccess.open("res://measurement.json", FileAccess.WRITE)
    output.store_string(JSON.stringify({"populations":populations}, "\\t") + "\\n")
    output.close()
    print("NETGRAPH_STATISTICS_MICROBENCHMARK_COMPLETE")
    quit()
'''


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def git(*args: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(ROOT), *args], timeout=120)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--iterations", type=int, default=2000)
    args = parser.parse_args()
    if not 100 <= args.iterations <= 10000:
        parser.error("--iterations must be in [100, 10000]")
    output = args.output.resolve()
    if output.exists():
        parser.error("Use a fresh output directory; original attempts are preserved")
    output.mkdir(parents=True)
    engine = args.godot.resolve(strict=True)
    baseline = git("show", BASELINE + ":" + MODEL)
    candidate = (ROOT / MODEL).read_bytes()
    script = SCRIPT.replace("@ITERATIONS@", str(args.iterations))
    record = {
        "schema": "netgraph-statistics-development-microbenchmark-v1",
        "started_utc": datetime.now(timezone.utc).isoformat(),
        "scope": "model-only repeated saturated-ring refresh; not engine callback cost, application frame pacing or production qualification",
        "baseline_commit": BASELINE,
        "source_commit": git("rev-parse", "HEAD").decode().strip(),
        "source_tree": git("rev-parse", "HEAD^{tree}").decode().strip(),
        "source_status": git("status", "--porcelain").decode(),
        "baseline_model_sha256": digest(baseline),
        "candidate_model_sha256": digest(candidate),
        "measurement_script_sha256": digest(script.encode()),
        "engine_sha256": digest(engine.read_bytes()),
        "engine_version": subprocess.check_output([str(engine), "--version"], text=True, timeout=30).strip(),
        "host": platform.platform(), "pairs": 4, "iterations_per_arm": args.iterations,
        "production_admission": False,
    }
    (output / "registration.json").write_text(json.dumps(record, indent=2) + "\n")
    # Keep the fixture on the caller-selected output filesystem, not an
    # implicitly large /tmp copy. No repository native runtime is loaded.
    with tempfile.TemporaryDirectory(prefix="model-fixture-", dir=output) as temporary:
        stage = Path(temporary)
        (stage / "candidate.gd").write_bytes(candidate)
        (stage / "baseline.gd").write_bytes(baseline)
        (stage / "measure.gd").write_text(script)
        (stage / "project.godot").write_text('config_version=5\n[application]\nconfig/name="NetGraph statistics development fixture"\n')
        argv = [str(engine), "--headless", "--path", str(stage), "--script", "res://measure.gd"]
        with (output / "process.log").open("wb") as log:
            try:
                process = subprocess.run(argv, stdout=log, stderr=subprocess.STDOUT, timeout=180, check=False)
                record["exit_code"] = process.returncode
                record["timed_out"] = False
            except subprocess.TimeoutExpired:
                record["exit_code"] = None
                record["timed_out"] = True
        record["command"] = argv
        record["log_sha256"] = digest((output / "process.log").read_bytes())
        if (stage / "measurement.json").is_file():
            shutil.copy2(stage / "measurement.json", output / "measurement.json")
            record["measurement_sha256"] = digest((output / "measurement.json").read_bytes())
        (output / "receipt.json").write_text(json.dumps(record, indent=2) + "\n")
        if record["exit_code"] != 0 or record["timed_out"] or "measurement_sha256" not in record:
            raise SystemExit("Model fixture failed; retained original process log and receipt")
        data = json.loads((output / "measurement.json").read_text())
        assert len(data["populations"]) == 6
        for population in data["populations"]:
            assert population["stored_count"] == 512 and len(population["pairs"]) == 4
            for pair in population["pairs"]:
                assert pair["baseline"]["statistics"] == pair["candidate"]["statistics"]
        print(json.dumps({"status": "development_measurement_complete", "production_admission": False,
                          "output": str(output), "engine_version": record["engine_version"]}))


if __name__ == "__main__":
    main()
