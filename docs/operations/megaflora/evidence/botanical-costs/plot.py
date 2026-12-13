#!/usr/bin/env python3
"""Plot observed advisory windows; retain incomplete prefixes as incomplete."""
import argparse
import csv
import hashlib
import json
from pathlib import Path
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("directory", type=Path)
args = parser.parse_args()
root = args.directory
analysis = json.loads((root / "analysis.json").read_text())
rows = list(csv.DictReader((root / "all-windows.csv").open()))
extents = ["512x512", "1024x512", "1024x1024", "2048x1024", "4096x1024", "8192x1024"]
colours = {"monument": "#366c52", "forest": "#c46728", "fungal": "#7560a6"}
lookup = {(r["case"], int(r["workers"])): r for r in rows if r["version"] == "candidate"}
plt.rcParams.update({"font.size": 10, "axes.spines.top": False, "axes.spines.right": False,
                     "axes.titleweight": "bold", "figure.facecolor": "white"})
fig, axes = plt.subplots(2, 2, figsize=(15, 9), constrained_layout=True)
x = np.arange(6)
ax = axes[0, 0]
for kind, colour in colours.items():
    values = [lookup[(f"botanical-{kind}-{extent}", 1)] for extent in extents]
    ms = [1000 / float(row["active_tps"]) for row in values]
    ax.plot(x, ms, color=colour, marker="o", label=kind.title(), linewidth=2)
    for i, row in enumerate(values):
        if row["complete"] != "True":
            ax.scatter([i], [ms[i]], s=110, facecolors="white", edgecolors=colour,
                       linewidths=2, zorder=5)
            ax.annotate("partial", (i, ms[i]), xytext=(0, 10), textcoords="offset points",
                        ha="center", fontsize=8, color=colour)
ax.set(title="Active growth: mean native cost", ylabel="Milliseconds per active tick (log scale)")
ax.set_yscale("log")
ax.legend(frameon=False)

ax = axes[0, 1]
values = [lookup[(f"botanical-fungal-{extent}", 1)] for extent in extents]
for field, title, marker in (("rest_p95_ms", "Rest p95", "o"), ("rest_max_ms", "Worst rest tick", "s")):
    ax.plot(x, [float(row[field]) for row in values], marker=marker, linewidth=2, label=title)
ax.set(title="Mature fungal worlds: usual and worst rest cost",
       ylabel="Native milliseconds (log scale)")
ax.set_yscale("log")
ax.legend(frameon=False)

ax = axes[1, 0]
for k, (kind, colour) in enumerate(colours.items()):
    values = [lookup[(f"botanical-{kind}-{extent}", 1)] for extent in extents]
    bars = ax.bar(x+(k-1)*.24, [float(row["final_flora"])/1000 for row in values],
                  width=.23, color=colour, label=kind.title())
    for bar, row in zip(bars, values):
        if row["complete"] != "True":
            bar.set_facecolor("white")
            bar.set_edgecolor(colour)
            bar.set_hatch("///")
ax.set(title="Population at the observed endpoint", ylabel="Botanical cells (thousands)")
ax.legend(frameon=False)
ax.text(.01, .96, "Hatched = unfinished growth window", transform=ax.transAxes, va="top", fontsize=9)

ax = axes[1, 1]
for j, case in enumerate(("botanical-forest-2048x1024", "botanical-fungal-8192x1024")):
    variants = [row for row in analysis["worker_scaling"] if row["case"] == case]
    eligible = [row for row in variants if row["complete_content_equal"]]
    positions = [row["workers"] + (j-.5)*.25 for row in eligible]
    ax.bar(positions, [row["active_speedup_over_w1"] for row in eligible], width=.24,
           color=colours["forest" if j == 0 else "fungal"], label=case.removeprefix("botanical-"))
ax.set(title="Active throughput scaling for complete matching runs",
       xlabel="Configured workers", ylabel="Speedup over one worker", xticks=[1, 2, 4], ylim=(0, 2.45))
ax.legend(frameon=False)
ax.text(.01, .96, "8192 forest omitted: incomplete one-worker pair", transform=ax.transAxes, va="top", fontsize=9)

for ax in (axes[0, 0], axes[0, 1], axes[1, 0]):
    ax.set_xticks(x, [e.replace("x", "×") for e in extents], rotation=25, ha="right")
    ax.set_xlabel("World extent; one worker")
for ax in axes.flat:
    ax.grid(axis="y", alpha=.18)
    ax.set_axisbelow(True)
fig.suptitle("MEGAFLORA-002: active growth, mature rest and bounded scale\n"
             + analysis["source_commit"][:8] + " · hosted Linux / GCC 13.3 / O2 · advisory campaign "
             + analysis["original_campaign_status"].upper(),
             fontsize=15, fontweight="bold")
destination = root / "costs.png"
fig.savefig(destination, dpi=150)
plt.close(fig)
sha = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
(root / "plot-provenance.json").write_text(json.dumps({
    "source_commit": analysis["source_commit"], "plot": destination.name,
    "plot_sha256": sha(destination), "script_sha256": sha(Path(__file__)),
    "analysis_sha256": sha(root / "analysis.json"), "interval_table_sha256": sha(root / "all-windows.csv"),
    "native_simulation_image": False, "kind": "Derived scientific cost chart from original hosted timing intervals",
    "incomplete_windows_marked": True, "registered_95_percent_gate_evaluated": False}, indent=2)+"\n")
print(destination)
