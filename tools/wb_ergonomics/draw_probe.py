#!/usr/bin/env python3
"""Opt-in source-bound Windows draw diagnosis. No arm qualifies acceptance."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import time

import benchmark
import common

SCHEMA = "wb-draw-probe-v1"
SCRIPT = "godot/tests/probe_workbench_netgraph_draw.gd"
PROTOCOL = "docs/audits/2026-11-29-wb-ergonomics-002/windows-draw-probe.md"
VARIANTS = ("off", "normal", "instrumented", "text_only", "graph_only")
FIELDS = ("started_usec", "elapsed_usec", "panel_usec", "fallback_shape_usec", "text_usec",
          "frame_panel_usec", "frame_geometry_usec", "frame_label_usec", "native_panel_usec", "native_geometry_usec", "native_label_usec",
          "publication_panel_usec", "publication_geometry_usec", "publication_label_usec", "process_frame",
          "fallback_shape_calls", "body_text_calls", "chart_geometry_calls")
WARMUP = 60.0
DURATION = 30.0
DISCLOSURE = {"position": [20.0, 260.0], "size": [650.0, 24.0], "font_size": 14,
              "prefix": "DIAGNOSTIC ONLY / NOT ACCEPTANCE / "}


def schedule():
    return [{"id": f"{index+1:02d}-{variant}", "diagnostic_variant": variant, "workload": "paused_small",
             "overlay": variant != "off", "presentation_mode": "compact" if variant != "off" else "off",
             "pair": None, "separated": False, "blueprint": False}
            for index, variant in enumerate(VARIANTS + tuple(reversed(VARIANTS)))]


def source_inputs(source):
    result = benchmark.source_inputs(source)
    for relative in (SCRIPT, "tools/wb_ergonomics/draw_probe.py", PROTOCOL):
        data = (source / relative).read_bytes().replace(b"\r\n", b"\n")
        result["files"][relative] = hashlib.sha256(data).hexdigest()
        try:
            committed = common.git(source, "show", "HEAD:" + relative).replace(b"\r\n", b"\n")
        except subprocess.CalledProcessError:
            committed = None
        if data != committed and relative not in result["local_delta_paths"]:
            result["local_delta_paths"].append(relative)
    result["matches_committed_inputs"] = not result["local_delta_paths"]
    result["sha256"] = hashlib.sha256(benchmark.canonical(result["files"])).hexdigest()
    return result


def verify_probe(data, variant):
    common.need(variant in VARIANTS and data.get("diagnostic_variant") == variant, "Unknown/changed diagnostic variant")
    common.need(data.get("diagnostic_only") is True and data.get("probe_installed") is True, "Diagnostic-only apparatus was not installed")
    common.need(data.get("production_mode") == ("off" if variant == "off" else "compact"), "Ablation substituted a production mode")
    common.need(data.get("diagnostic_disclosure") == DISCLOSURE, "Diagnostic banner geometry/content contract changed")
    common.need(data.get("diagnostic_banner_text") == DISCLOSURE["prefix"] + f"{variant:<12}", "Diagnostic banner variant differs")
    first, last = data["measurement_started_monotonic_usec"], data["measurement_ended_monotonic_usec"]
    common.need(last > first, "Invalid measured interval")
    for name in ("callback_trace", "frame_post_draw_trace"):
        trace = data.get(name, {})
        stamps = trace.get("measurement_usec", [])
        common.need(trace.get("capacity") == 8192 and trace.get("covers_measurement_start") is True
                    and trace.get("first_retained_usec", first+1) <= first
                    and trace.get("last_retained_usec", last-1) >= last,
                    name + " misses measured window coverage")
        common.need(5 < len(stamps) <= 8192 and all(type(x) is int and first <= x <= last for x in stamps)
                    and all(a < b for a, b in zip(stamps, stamps[1:])), name + " has invalid timestamps")
        common.need(trace.get("total", -1) >= len(stamps)
                    and trace.get("overwritten") == max(0, trace["total"]-8192), name + " count disclosure differs")
    probe = data.get("draw_probe", {})
    instrumented = variant in ("instrumented", "text_only", "graph_only")
    common.need(probe.get("schema") == "wb-draw-regions-v1" and probe.get("diagnostic_variant") == variant
                and probe.get("instrumented") is instrumented and probe.get("fields") == list(FIELDS), "Draw-probe identity/schema differs")
    records = probe.get("records", [])
    common.need(probe.get("capacity") == 128 and probe.get("count") == len(records) <= 128
                and probe.get("total_records", -1) >= len(records)
                and probe.get("overwritten_records") == max(0, probe["total_records"]-128)
                and probe.get("payload_bytes") == (128*len(FIELDS)*8 if instrumented else 0), "Draw ring bounds/disclosure differ")
    common.need(all(len(row) == len(FIELDS) and all(type(x) is int and x >= 0 for x in row) for row in records), "Invalid draw records")
    common.need(all(a[0] < b[0] for a, b in zip(records, records[1:])), "Draw timestamps are not ordered")
    measured = [row for row in records if first <= row[0] < last]
    if instrumented:
        common.need(records and records[0][0] <= first, "Draw ring lost measured-window coverage")
        expected = data["observer_end"]["draw_calls"] - data["observer_start"]["draw_calls"]
        common.need(len(measured) == expected > 0, "Draw records do not cover every measured submission")
        for row in measured:
            common.need(row[1] >= sum(row[2:14]), "Subregions exceed complete draw region")
            common.need(row[16] == 0 if variant == "graph_only" else row[16] > 0, "Body-text ablation was not applied")
            common.need(row[17] == 0 if variant == "text_only" else row[17] == 3, "Graph ablation was not applied")
    else:
        common.need(not records and probe["total_records"] == 0, "Off/normal performed hidden probe work")
    regions = {field: {"sum_usec": sum(row[index] for row in measured),
                       "max_usec": max((row[index] for row in measured), default=0)}
               for index, field in enumerate(FIELDS) if 1 <= index < 14}
    return {"measured_draw_records": len(measured), "regions": regions,
            "fallback_shape_calls": sum(row[15] for row in measured),
            "scope": "descriptive instrumented/ablated observations only; no acceptance targets"}


def verify(directory):
    directory = Path(directory).resolve()
    reg = benchmark.read_json(directory / "registration.json")
    campaign = benchmark.read_json(directory / "campaign.json")
    common.need(reg.get("schema") == SCHEMA and campaign.get("schema") == SCHEMA, "Wrong probe campaign schema")
    common.need(reg.get("schedule") == schedule() and reg.get("diagnostic_only") is True, "Registered diagnostic schedule changed")
    common.need(reg.get("measurement_seconds") == DURATION and reg.get("warmup_seconds") == WARMUP
                and reg.get("required_on_history_entries") == 96 and reg.get("diagnostic_disclosure") == DISCLOSURE, "Prospective protocol changed")
    common.need(reg.get("engine", {}).get("version") == common.VERSION, "Unpinned engine")
    inputs = reg["source_inputs"]
    common.need(inputs.get("matches_committed_inputs") is True and inputs.get("local_delta_paths") == []
                and inputs["sha256"] == hashlib.sha256(benchmark.canonical(inputs["files"])).hexdigest(), "Source inputs not committed/bound")
    registered_hash = common.digest(directory / "registration.json")
    common.need(campaign.get("registration_sha256") == registered_hash, "Registration bytes changed")
    common.need(campaign.get("source_inputs_after_sha256") == inputs["sha256"]
                and campaign.get("runtime_after") == reg["runtime"]
                and campaign.get("engine_after_sha256") == reg["engine"]["sha256"], "Source/runtime/engine continuity missing or changed")
    entries = campaign.get("arms", [])
    common.need(len(entries) <= len(reg["schedule"]), "Unexpected extra diagnostic arm")
    results, errors = [], []
    for index, item in enumerate(entries):
        arm = reg["schedule"][index]
        folder = directory / arm["id"]
        common.need(item.get("id") == arm["id"] and common.digest(folder / "receipt.json") == item["receipt_sha256"], "Arm order/receipt changed")
        receipt = benchmark.read_json(folder / "receipt.json")
        common.need(receipt.get("arm") == arm and receipt.get("registration_sha256") == registered_hash, "Receipt identity changed")
        for name, expected in receipt.get("files", {}).items():
            common.need(name in ("process.log", "measurement.json", "workload.png") and common.digest(folder / name) == expected, "Original artifact changed")
        row = {"id": arm["id"], "diagnostic_variant": arm["diagnostic_variant"]}
        try:
            common.need(receipt["process"]["exit_code"] == 0 and not receipt["process"]["timed_out"], "Original process failed/timed out")
            common.need(receipt["files"].get("process.log") == receipt["process"]["log_sha256"]
                        and all(x in receipt["files"] for x in ("measurement.json", "workload.png")), "Process/data/screenshot custody missing")
            log = (folder / "process.log").read_text(encoding="utf-8", errors="replace")
            common.need("SCRIPT ERROR:" not in log and "\nERROR:" not in log and "Parse Error:" not in log, "Original engine error")
            data = benchmark.read_json(folder / "measurement.json")
            common.need(data.get("source_commit") == reg["source"]["source_commit"]
                        and data.get("settings", {}).get("requested_measurement_seconds") == DURATION, "Measured source/duration differs")
            row["metrics"] = benchmark._arm_metrics(data, receipt, arm)
            row["probe"] = verify_probe(data, arm["diagnostic_variant"])
            row["identity"] = {key: data[key] for key in ("setup_sha256", "extent", "camera_origin", "camera_size", "viewport", "actors", "bodies", "settings", "engine", "platform", "renderer", "adapter")}
            row["status"] = "pass"
        except (ValueError, KeyError, TypeError) as exc:
            row.update(status="failed", error=str(exc))
            errors.append(arm["id"] + ": " + str(exc))
        results.append(row)
    if len(entries) != len(reg["schedule"]): errors.append("Incomplete diagnostic campaign")
    identities = [row["identity"] for row in results if row["status"] == "pass"]
    if identities and any(x != identities[0] for x in identities[1:]): errors.append("Matched fixture/renderer identity changed between variants")
    return {"schema": SCHEMA, "status": "diagnostic_only_complete" if not errors else "failed_or_incomplete",
            "source": reg["source"], "errors": errors, "arms": results,
            "scope": "All arms are descriptive diagnosis; no mode acceptance or physical hardware claim"}


def run(args):
    source, engine, output = args.source.resolve(), args.godot.resolve(), args.output.resolve()
    common.need(source == common.ROOT.resolve(), "Run the driver from the measured checkout")
    common.need(not output.exists() or not any(output.iterdir()), "Use a new empty output directory; original attempts are immutable")
    output.mkdir(parents=True, exist_ok=True)
    version = subprocess.check_output([str(engine), "--version"], timeout=30).decode().strip()
    common.need(version == common.VERSION, "Exact pinned engine required")
    inputs = source_inputs(source)
    common.need(inputs["matches_committed_inputs"], "Commit the diagnostic inputs before observation")
    identity = common.identity(source)
    reg = {"schema": SCHEMA, "diagnostic_only": True, "registered_unix_seconds": time.time(), "source": identity,
           "source_inputs": inputs, "runtime": common.runtime(source), "engine": {"version": version, "sha256": common.digest(engine), "bytes": engine.stat().st_size},
           "schedule": schedule(), "warmup_seconds": WARMUP, "measurement_seconds": DURATION, "required_on_history_entries": 96,
           "diagnostic_disclosure": DISCLOSURE, "failure_policy": "Stop on first original failure; no retry, no overwrite, no acceptance claim"}
    common.write_json(output / "registration.json", reg)
    registration_hash = common.digest(output / "registration.json")
    campaign = {"schema": SCHEMA, "registration_sha256": registration_hash, "arms": []}
    common.write_json(output / "campaign.json", campaign)
    for arm in reg["schedule"]:
        folder = output / arm["id"]
        folder.mkdir()
        env = common.environment(source, folder / "profile", source_identity=identity)
        argv = common.engine_flags(engine, source) + ["--script", "res://tests/probe_workbench_netgraph_draw.gd", "--",
            "--wb-evidence=" + str(folder), "--wb-workload=paused_small", "--wb-mode=compact", "--wb-duration=30",
            "--wb-overlay=" + ("on" if arm["overlay"] else "off"), "--wb-draw-probe=" + arm["diagnostic_variant"]]
        print(json.dumps({"starting": arm["id"], "diagnostic_only": True}), flush=True)
        process = common.execute(argv, folder / "process.log", env, timeout=300, cwd=source)
        files = {name: common.digest(folder / name) for name in ("process.log", "measurement.json", "workload.png") if (folder / name).is_file()}
        receipt = {"schema": SCHEMA, "registration_sha256": registration_hash, "arm": arm, "process": process, "files": files}
        common.write_json(folder / "receipt.json", receipt)
        campaign["arms"].append({"id": arm["id"], "receipt_sha256": common.digest(folder / "receipt.json")})
        common.write_json(output / "campaign.json", campaign)
        if process["exit_code"] != 0 or process["timed_out"] or "measurement.json" not in files: break
        try:
            data = benchmark.read_json(folder / "measurement.json")
            benchmark._arm_metrics(data, receipt, arm)
            verify_probe(data, arm["diagnostic_variant"])
        except (ValueError, KeyError, TypeError) as exc:
            print(json.dumps({"failed": arm["id"], "error": str(exc)}), flush=True)
            break
    campaign.update(source_inputs_after_sha256=source_inputs(source)["sha256"], runtime_after=common.runtime(source), engine_after_sha256=common.digest(engine))
    common.write_json(output / "campaign.json", campaign)
    result = verify(output)
    common.write_json(output / "summary.json", result)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    launch = commands.add_parser("run")
    launch.add_argument("--source", type=Path, default=common.ROOT)
    launch.add_argument("--godot", type=Path, required=True)
    launch.add_argument("--output", type=Path, required=True)
    commands.add_parser("verify").add_argument("directory", type=Path)
    args = parser.parse_args()
    try:
        result = run(args) if args.command == "run" else verify(args.directory)
        print(json.dumps({"status": result["status"], "errors": result["errors"]}, indent=2))
        return 1 if result["errors"] else 0
    except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError) as exc:
        print("WB_DRAW_PROBE: " + str(exc), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
