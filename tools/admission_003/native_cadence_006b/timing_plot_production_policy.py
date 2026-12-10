#!/usr/bin/env python3
"""Plot the admitted immutable ANGLE policy-only observations, not new admission.

The input is the retained numerical replay, already separately joined to the
genuine producer and original campaign by the independent qualifier. Both
observations per arm are plotted. No pooled percentile or confidence interval
is inferred from two observations. Cycle normalization is descriptive only.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
from pathlib import Path

SOURCE = "02ee99eb882890301af2946c4566ab8b64e587eb"
INPUT_SHA256 = "523c52bdc5bf56611bdead5d40d6a5ada0b3214089fb3aabf2415447dc1ac564"
GROUPS = [("wall", 1), ("wall", 4), ("sand_water", 1), ("sand_water", 4)]
FIELDS = ["fixture", "workers", "order", "assigned_arm", "elapsed_seconds",
          "cadence_hz", "native_start_intervals_ms_p95", "deadline_error_ms_p95",
          "worker_cpu_ms", "worker_cycles", "owner_cycles_percent_reference_pair_mean",
          "application_frame_intervals_ms_p95", "backlog_resets", "shutdown_ms"]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True, type=Path)
    parser.add_argument("--output-prefix", required=True, type=Path)
    args = parser.parse_args()
    raw = args.input.read_bytes()
    digest = hashlib.sha256(raw).hexdigest()
    if digest != INPUT_SHA256:
        raise ValueError("This chart is bound to the immutable admitted ANGLE replay")
    document = json.loads(raw)
    if (document["status"] != "PASS" or document["source"] != SOURCE
            or document["actual_processes"] != 48
            or document["actual_measured_ticks"] != 28800):
        raise ValueError("Unexpected input scope")
    rows = []
    for fixture, workers in GROUPS:
        group = sorted([dict(row) for row in document["metrics"]
                        if row["fixture"] == fixture and row["workers"] == workers
                        and row["experiment"] == "owner_priority"], key=lambda row: row["order"])
        if [row["assigned_arm"] for row in group] != ["reference", "candidate", "candidate", "reference"]:
            raise ValueError("Unexpected policy-only ABBA group")
        reference_mean = (group[0]["worker_cycles"] + group[3]["worker_cycles"]) / 2
        for row in group:
            row["owner_cycles_percent_reference_pair_mean"] = row["worker_cycles"] * 100 / reference_mean
            rows.append({field: row[field] for field in FIELDS})
    prefix = args.output_prefix.resolve()
    prefix.parent.mkdir(parents=True, exist_ok=True)
    with prefix.with_suffix(".csv").open("w", encoding="utf-8", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=FIELDS, lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)

    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    from matplotlib.lines import Line2D

    plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 10,
                         "axes.titlesize": 12, "axes.titleweight": "bold",
                         "svg.hashsalt": "cybersand-006b-production-policy-02ee"})
    fig, axes = plt.subplots(2, 2, figsize=(12.4, 8.8))
    colors = {"reference": "#A65B20", "candidate": "#086A9F"}
    labels = ["Wall\n1 worker", "Wall\n4 workers", "SandWater\n1 worker", "SandWater\n4 workers"]
    metrics = [
        ("native_start_intervals_ms_p95", "Native start-gap p95", "Milliseconds", (0, 70), 16.667),
        ("cadence_hz", "Actual native cadence", "Native starts / second", (53, 61.2), 60),
        ("owner_cycles_percent_reference_pair_mean", "Owner CPU cycles: costs remain", "% of reference pair's mean cycles", (60, 185), 100),
        ("application_frame_intervals_ms_p95", "Application frame p95: mixed outcome", "Milliseconds", (60, 122), None),
    ]
    offsets = {0: -0.23, 3: -0.08, 1: 0.08, 2: 0.23}
    for ax, (metric, title, ylabel, limits, guide) in zip(axes.flat, metrics):
        ax.set_title(title, loc="left", pad=11)
        ax.set_ylabel(ylabel)
        ax.set_xticks(range(4), labels)
        ax.set_xlim(-0.55, 3.55)
        ax.set_ylim(*limits)
        ax.grid(axis="y", color="#DBE2E8", linewidth=0.7)
        ax.set_axisbelow(True)
        for spine in ("top", "right"):
            ax.spines[spine].set_visible(False)
        if guide is not None:
            ax.axhline(guide, color="#68747D", linestyle="--", linewidth=0.9, alpha=0.7)
        for row in rows:
            x = GROUPS.index((row["fixture"], row["workers"])) + offsets[row["order"]]
            ax.scatter(x, row[metric], s=48, color=colors[row["assigned_arm"]],
                       marker="x" if row["assigned_arm"] == "reference" else "o",
                       linewidth=1.7 if row["assigned_arm"] == "reference" else 0,
                       zorder=3)
    fig.suptitle("Native timing improves; CPU and frame tradeoffs remain", x=0.055,
                 ha="left", y=0.985, fontsize=18, fontweight="bold")
    fig.text(0.055, 0.94, "Actual Windows ANGLE · scoped owner +1 · original 250 µs helper in every arm",
             fontsize=12, color="#334654")
    fig.legend(handles=[
        Line2D([], [], color=colors["reference"], marker="x", linestyle="None", markersize=7,
               label="Reference A1 and A2: normal owner policy"),
        Line2D([], [], color=colors["candidate"], marker="o", linestyle="None", markersize=7,
               label="Candidate B1 and B2: scoped owner +1"),
    ], loc="upper left", bbox_to_anchor=(0.048, 0.925), ncol=2, frameon=False)
    fig.text(0.055, 0.085,
             "Each point is one process: 120 warmup + 600 measured authoritative ticks. ABBA within each group; physical work equal.\n"
             "Frames include warmup/observation; owner cycles cover the recorded owner accounting window. These scopes differ.\n"
             "Two observations per arm; no statistical confidence interval. Cycles are not elapsed CPU time or energy.\n"
             "Source 02ee99eb · genuine DLL f3a0a66e · run 48586115226 · artifact 16426648801 · default OFF / HOLD.",
             fontsize=9, color="#465561", va="top")
    fig.subplots_adjust(left=0.08, right=0.98, bottom=0.16, top=0.83, hspace=0.42, wspace=0.23)
    fig.savefig(prefix.with_suffix(".svg"), metadata={"Date": None})
    fig.savefig(prefix.with_suffix(".png"), dpi=180)
    plt.close(fig)
    receipt = {"schema": "cybersand.006b.production-policy-chart.v1", "source": SOURCE,
               "input_sha256": digest, "rows": len(rows), "observations_per_arm_per_group": 2,
               "experiment": "owner_priority", "new_admission": False,
               "files": {suffix: hashlib.sha256(prefix.with_suffix(suffix).read_bytes()).hexdigest()
                         for suffix in (".csv", ".svg", ".png")}}
    prefix.with_suffix(".json").write_text(json.dumps(receipt, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(json.dumps(receipt, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
