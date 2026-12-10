#!/usr/bin/env python3
"""Plot already-qualified scheduler bands; this tool performs no admission."""
import argparse
import csv
import json
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--output-prefix", type=Path, required=True)
    args = parser.parse_args()
    data = json.loads(args.report.read_bytes())
    assert data["schema"] == "cybersand.006b.priority-reversal-independent-review.v1" and data["status"] == "PASS"
    assert data["run_id"] == 48582678820 and data["observer_commit"] == "9baa53702a98b09dc86d13b41ce62fc40f83f6e2"
    cases = {row["arm"]: row for row in data["cases"] if row["fixture"] == "wall"}
    assert set(cases) == {"reference", "owner_plus_one"}
    bands = ("pre", "intervention", "post")
    labels = ("Before\n≈2.1 seconds", "Middle\n≈8.0 seconds", "Restored\n≈2.0 seconds")
    colors = {"reference": "#bf6b16", "owner_plus_one": "#1769aa"}
    names = {"reference": "Unchanged reference", "owner_plus_one": "Scoped owner +1"}
    plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 11, "svg.hashsalt": "006b-reversal-48582678820"})
    fig, axes = plt.subplots(1, 2, figsize=(11.6, 5.5))
    for axis in axes:
        axis.axvspan(0.5, 1.5, color="#dbeafa", alpha=0.5, linewidth=0)
        axis.set_xticks(range(3), labels)
        axis.grid(axis="y", alpha=0.22)
        axis.set_axisbelow(True)
        axis.spines[["top", "right"]].set_visible(False)
    table = []
    for arm in ("reference", "owner_plus_one"):
        rows = [cases[arm]["bands"][label] for label in bands]
        p99 = [row["ready_to_running_ms"]["p99"] for row in rows]
        fraction = [100 * row["complete_ready_fraction_of_band"] for row in rows]
        axes[0].plot(range(3), p99, "o-", color=colors[arm], label=names[arm], linewidth=2.1, markersize=6)
        axes[1].plot(range(3), fraction, "o-", color=colors[arm], label=names[arm], linewidth=2.1, markersize=6)
        for label, row in zip(bands, rows):
            table.append({"fixture": "wall", "assignment": arm, "band": label, "seconds": row["seconds"],
                "complete_waiting_chains": row["complete_waiting_ready_running"],
                "ready_to_running_p99_ms": row["ready_to_running_ms"]["p99"],
                "ready_fraction_percent": 100 * row["complete_ready_fraction_of_band"],
                "waiting_to_ready_p50_ms": row["waiting_to_ready_ms"]["p50"],
                "ready_intervals_ge50ms": row["long_ready"]["50"]["count"]})
    axes[0].set_yscale("log"); axes[0].set_ylim(0.01, 140)
    axes[0].set_ylabel("Ready → Running p99 (milliseconds, log scale)")
    axes[0].set_title("Resumption tail disappears and returns", loc="left", fontsize=12)
    axes[1].set_ylim(0, 100); axes[1].set_ylabel("Complete Ready time / band duration (%)")
    axes[1].set_title("Ready time as a fraction of each band", loc="left", fontsize=12)
    for index, text in enumerate(("58.33 ms", "0.0348 ms", "58.41 ms")):
        value = cases["owner_plus_one"]["bands"][bands[index]]["ready_to_running_ms"]["p99"]
        axes[0].annotate(text, (index, value), xytext=(0, -21 if index != 1 else 12),
                         textcoords="offset points", ha="center", color=colors["owner_plus_one"], fontsize=10)
    for index, text in enumerate(("81.62%", "2.53%", "81.05%")):
        value = 100 * cases["owner_plus_one"]["bands"][bands[index]]["complete_ready_fraction_of_band"]
        axes[1].annotate(text, (index, value), xytext=(0, -20 if index != 1 else 12),
                         textcoords="offset points", ha="center", color=colors["owner_plus_one"], fontsize=10)
    handles, legends = axes[0].get_legend_handles_labels()
    fig.legend(handles, legends, loc="upper center", bbox_to_anchor=(0.5, 0.91), ncol=2, frameon=False)
    fig.suptitle("Actual ANGLE Wall: owner scheduling changes ready resumption", x=0.05, ha="left", y=0.985, fontsize=15, weight="bold")
    fig.text(0.05, 0.095, "Waiting → Ready median stays near 0.535 ms; published 250 µs polling and all physical work remain unchanged.", fontsize=10)
    fig.text(0.05, 0.052, "Complete waiting chains: reference 472 / 1,838 / 446; scoped +1 512 / 12,592 / 471. Phases are categorical, not an elapsed-time axis.", fontsize=9)
    fig.text(0.05, 0.015, "Run 48582678820 · exact source 3d15bff1bc6c · separate traced diagnostics · no per-band tick cadence or default-policy admission", fontsize=9, color="#444444")
    fig.subplots_adjust(left=0.08, right=0.975, bottom=0.23, top=0.77, wspace=0.30)
    args.output_prefix.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(args.output_prefix.with_suffix(".svg"), metadata={"Date": None})
    fig.savefig(args.output_prefix.with_suffix(".png"), dpi=160, metadata={"Source": "Qualified reversal bands from run 48582678820"})
    with args.output_prefix.with_suffix(".csv").open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=table[0]); writer.writeheader(); writer.writerows(table)


if __name__ == "__main__":
    main()
