#!/usr/bin/env python3
"""Summarize authenticated ordinary-gameplay observation artifacts.

All values retain their actual execution/source identity. Native, Rapier,
worker-publication and frame measurements have different scopes and are not
added together or relabelled as GPU time. Failed/partial cases remain visible.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import statistics
import zipfile


def distribution(values):
    values = sorted(float(value) for value in values
                    if isinstance(value, (int, float)) and math.isfinite(value))
    if not values:
        return {}
    return {"samples": len(values), "mean": statistics.mean(values),
            "p50": statistics.median(values), "minimum": values[0], "maximum": values[-1]}


def analyze(path: Path, artifact_id: int, expected_digest: str, run_id: int) -> dict:
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    if digest != expected_digest:
        raise ValueError("Downloaded artifact SHA-256 differs from authenticated GitHub metadata")
    with zipfile.ZipFile(path) as archive:
        qualifications = [name for name in archive.namelist() if name.rsplit("/", 1)[-1] == "QUALIFICATION.json"]
        if len(qualifications) != 1:
            raise ValueError("Expected exactly one source/runtime qualification receipt")
        qualification = json.loads(archive.read(qualifications[0]))
        if str(qualification["producer"]["run_id"]) != str(run_id):
            raise ValueError("Artifact producer run differs from supplied authenticated identity")
        prefix = qualifications[0].removesuffix("QUALIFICATION.json")
        output = {"schema": "cybersand-owner-refinement-observation-summary-v1", "artifact_id": artifact_id,
                  "analysis_tool_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
                  "artifact_sha256": digest, "run_id": run_id, "source": qualification["source_commit"],
                  "source_tree": qualification["source_tree"], "native_sha256": qualification["native_sha256"],
                  "platform": qualification["platform"], "population": qualification["population"],
                  "host": qualification.get("host", {}), "aggregate_status": qualification["status"],
                  "qualification_errors": qualification["errors"], "cases": []}
        for case in qualification["cases"]:
            if case["name"] == "import":
                continue
            row = {"case": case["name"], "status": case["status"], "error": case.get("error"),
                   "graphical": case["graphical"], "process_wall_seconds": case["elapsed_seconds"]}
            directory = prefix + case["name"] + "/observations/"
            names = [name for name in archive.namelist() if name.startswith(directory)]
            water = [name for name in names if name.rsplit("/", 1)[-1].startswith("coupled-water-") and name.endswith(".json")]
            cadence = directory + "workshop-cadence.json"
            boat = directory + "owner-boats-graphical.json"
            amphibian = directory + "amphibian.json"
            if water:
                data = json.loads(archive.read(water[0]))
                if data["source"] != output["source"] or data["native_sha256"] != output["native_sha256"]:
                    raise ValueError("Water observer source/runtime differs from staged source")
                row.update(kind="unthrottled-coupled", profile=data["profile_name"], workers=data["requested_workers"],
                           gas=data["gas"], ticks=data["completed_coupled_ticks"], wet_ticks=data["wet_ticks"],
                           actual_fixed_delta=data["actual_fixed_delta"], coupled_hz=data["achieved_unthrottled_coupled_hz"],
                           timing_ms=data["timing_ms_after180_warmup"], worker_participants=data["worker_participant_histogram"])
            elif cadence in names:
                data = json.loads(archive.read(cadence))
                if data["source"] != output["source"]:
                    raise ValueError("Workshop cadence source differs from staged source")
                row.update(kind="ordinary-cadence", profile=data["profile_name"], workers=data["workers"],
                           slow_quarter=data["slow_quarter"], coupled_hz=data["achieved_coupled_hz"],
                           actual_fixed_delta=data["actual_fixed_delta"], physical_seconds=data["physical_seconds_advanced"],
                           drawn_frames_per_second=data["achieved_draws_per_second"], ticks=data["coupled_completed"],
                           wall_seconds=data["elapsed_seconds"])
            elif amphibian in names:
                data = json.loads(archive.read(amphibian))
                if data["source_revision"] != output["source"] or data["native_sha256"] != output["native_sha256"]:
                    raise ValueError("Amphibian comparator source/runtime differs from staged source")
                row.update(kind="amphibian-comparator", profile=data["request"], workers=1,
                           actual_fixed_delta=data["dt"], wet_intervals=data["wet_intervals"],
                           supported_float_intervals=data["supported_float_intervals"], late=data["late"],
                           failure_interval=data["failure_interval"], neutral_acceptance_claimed=False)
            elif boat in names:
                data = json.loads(archive.read(boat))
                if data["source_revision"] != output["source"] or data["native_sha256"] != output["native_sha256"]:
                    raise ValueError("Boat observer source/runtime differs from staged source")
                phases = data["phases"]
                seconds = sum(phase["elapsed_usec"] for phase in phases) / 1_000_000
                physical = sum(phase["physical_steps"] for phase in phases)
                native = sum(phase["native_steps"] for phase in phases)
                # The snapshot can be republished between native turns. Retain
                # one last-completed timing sample per native completion. Old
                # observations lack completion timestamps, so retain their
                # coarser native-tick identity and state that limitation.
                native_samples = {}
                completion_identities = all("native_completion" in sample for sample in data["timings"])
                for sample in data["timings"]:
                    complete = sample.get("native_completion", {})
                    identity = (complete.get("last_native_tick_world_generation"),
                                complete.get("last_native_tick_completed_usec"),
                                complete.get("last_native_tick_body_sample")) if completion_identities else sample["native_tick"]
                    if not completion_identities or complete.get("last_native_tick_completed_usec", 0) > 0:
                        native_samples[identity] = sample
                timing_fields = ("native_tick_ms", "worker_step_ms", "snapshot_copy_ms", "render_exchange_ms",
                                 "publication_ms", "hard_surface_packet_ms", "rapier_step_ms", "rapier_flush_ms", "frame_ms", "upload_ms")
                row.update(kind="long-coast", workers=data["case"]["workers"], extent=data["case"]["extent"],
                           vessel=data["case"]["vessel"], physical_steps=physical, native_steps=native,
                           measured_phase_seconds=seconds, physical_hz=physical / seconds if seconds else None,
                           native_hz=native / seconds if seconds else None, completed_phases=len(phases),
                           native_timing_identity="completion timestamp, world generation, body sample" if completion_identities else "native tick (older observer)",
                           timing_ms={field: distribution([sample.get(field) for sample in
                                      (native_samples.values() if field == "native_tick_ms" else data["timings"])]) for field in timing_fields},
                           worker_participants=distribution([sample.get("workers_observed") for sample in data["timings"]]),
                           phases=[{key: phase[key] for key in ("label", "passed", "physical_steps", "native_steps", "elapsed_usec")} for phase in phases])
            else:
                row["missing_observation"] = True
            output["cases"].append(row)
        output["interpretation"] = [
            "A successful population means complete actual execution, source correspondence and conserved contracts, not owner physical/performance acceptance.",
            "Water headless Hz is unthrottled coupled capacity; ordinary cadence Hz and actual draw counts are separate measurements.",
            "Water stage means exclude the first180 warm-up intervals; achieved Hz measures all900 intervals and need not equal the reciprocal of the later mean.",
            "Amphibian completion and floating support preserve the owner's traversal comparator; they do not assert the boat neutral-idle acceptance thresholds.",
            "Long Coast phases measure the authored start harbour plus neutral/forward/coast inputs, not the entire voyage.",
            "Long Coast native timing uses distinct completion identities when present, otherwise the older observer's coarser native tick. Other stage costs are frame-sampled last-completed readbacks, not exhaustive per-interval CPU totals.",
            "worker_step_ms can describe a coupling/status publication without a new native tick. frame_ms is main-loop delta, not pure render or GPU duration; upload_ms is CPU upload work.",
            "Do not add overlapping stages or attribute all costs to Water. Headless/graphical comparison is descriptive; it does not isolate GPU alone.",
            "One/six and one/four worker requests run on the recorded hosted CPU. Participation is observed task claimants, not CPU utilization or owner-machine scaling.",
            "Fixed limits and failures are retained. PressureFlow solver redevelopment remains HOLD under issue975."]
        return output


def number(value):
    return "—" if value is None else f"{value:.3f}"


def markdown(data: dict) -> str:
    lines = ["# Owner playthrough matched observations", "", f"Source: `{data['source']}`. Platform: **{data['platform']}**.",
             f"Population: `{data['population']}`. Aggregate execution result: **{data['aggregate_status']}**.",
             f"[Authenticated run](https://github.com/techrote/cybersand/actions/runs/{data['run_id']}); artifact `{data['artifact_id']}`, SHA-256 `{data['artifact_sha256']}`.", "",
             "Host: `" + json.dumps(data["host"], sort_keys=True) + "`.", "",
             "| Case | Result | Workers | Actual coupled/physical Hz | Native ms | Rapier ms | Coupled ms |", "| --- | --- | ---: | ---: | ---: | ---: | ---: |"]
    for row in data["cases"]:
        timings = row.get("timing_ms", {})
        long_coast = row.get("kind") == "long-coast"
        fields = ("native_tick_ms", "rapier_step_ms", "missing") if long_coast else ("native", "rapier", "coupled")
        rates = row.get("physical_hz", row.get("coupled_hz"))
        values = [timings.get(field, {}).get("mean") for field in fields]
        lines.append(f"| {row['case']} | {row['status']} | {row.get('workers', '—')} | {number(rates)} | " + " | ".join(number(value) for value in values) + " |")
    lines.extend(["", "## Meaning and limits", "", *["- " + note for note in data["interpretation"]], ""])
    if data["qualification_errors"]:
        lines.extend(["## Retained failures", "", *["- " + error for error in data["qualification_errors"]], ""])
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("artifact", type=Path)
    parser.add_argument("--artifact-id", required=True, type=int)
    parser.add_argument("--run-id", required=True, type=int)
    parser.add_argument("--sha256", required=True)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    data = analyze(args.artifact, args.artifact_id, args.sha256, args.run_id)
    args.output.mkdir(parents=True, exist_ok=True)
    if any((args.output / name).exists() for name in ("summary.json", "summary.md")):
        raise ValueError("Preserve the existing observation summary")
    (args.output / "summary.json").write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    (args.output / "summary.md").write_text(markdown(data), encoding="utf-8")
    print(json.dumps({key: data[key] for key in ("source", "platform", "population", "aggregate_status", "artifact_id")}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
