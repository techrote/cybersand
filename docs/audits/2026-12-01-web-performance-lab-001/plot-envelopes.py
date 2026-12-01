#!/usr/bin/env python3
"""Render the committed source-bound envelope data; no workloads run here."""
from pathlib import Path
import json
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.ticker import FuncFormatter

ROOT = Path(__file__).resolve().parent
data = json.loads((ROOT / "envelope-figure-data.json").read_text())
plt.rcParams.update({"font.size": 10, "axes.spines.top": False,
                     "axes.spines.right": False, "svg.hashsalt": "web-perf-lab-001"})
fig, (workers, cold) = plt.subplots(2, 1, figsize=(10, 9.3), constrained_layout=True,
                                  gridspec_kw={"height_ratios": [1, 1.5]})
colors = ["#20639b", "#00876c", "#bf5b17", "#794da3", "#6c7989", "#bb3c66"]
for row, color in zip(data["workers"], colors):
    times = row["tick_p50_ms"]
    workers.plot(row["worker_counts"], [times[0]/value for value in times],
                 marker="o", linewidth=2, label=row["label"], color=color)
workers.set(title="Useful workers depend on active work",
            ylabel="Tick-time improvement over one worker", xlabel="Requested native workers",
            xticks=[1, 2, 4, 6], ylim=(0.9, 2.5))
workers.grid(axis="y", alpha=.22)
workers.yaxis.set_major_formatter(FuncFormatter(lambda value, _: f"{value:.1f}×"))
workers.legend(ncol=3, frameon=False, loc="upper left", fontsize=9)
workers.text(.01, .02, "Threaded Node WASM, one 4-logical-CPU host; p50 ratios within this campaign.",
             transform=workers.transAxes, fontsize=9, color="#424b57")
labels = [row["label"] for row in data["cold_warm"]]
y = list(range(len(labels)))
cold.barh([v-.19 for v in y], [r["cold_first_tick_p50_ms"] for r in data["cold_warm"]],
          height=.34, label="Cold first tick (two repetitions)", color="#bf5b17")
cold.barh([v+.19 for v in y], [r["warm_tick_p50_ms"] for r in data["cold_warm"]],
          height=.34, label="Warm measured ticks", color="#20639b")
cold.set(yticks=y, yticklabels=labels, xlabel="Native World tick elapsed time, ms (log scale)",
         title="Warm activity and first-use cost are different measurements", xscale="log")
cold.invert_yaxis()
cold.set_ylim(len(labels)+.25, -.6)
cold.set_xticks([.001, .01, .1, 1, 10, 100, 1000])
cold.xaxis.set_major_formatter(FuncFormatter(lambda value, _: f"{value:g}"))
cold.grid(axis="x", alpha=.22)
cold.legend(frameon=False, loc="lower right")
fig.suptitle("CyberSand Web performance laboratory — source 7aa12f43", fontsize=16, weight="bold")
fig.supxlabel("Compatibility cold/warm and threaded worker panels use distinct cloud hosts.\n"
              "Existing counters only; no browser, Rapier, rendering or owner-hardware performance claim.", fontsize=10)
fig.savefig(ROOT / "performance-envelopes.svg", metadata={"Date": None})
fig.savefig("/tmp/cybersand-performance-envelopes.png", dpi=160)
plt.close(fig)
