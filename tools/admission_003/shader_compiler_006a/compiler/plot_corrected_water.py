#!/usr/bin/env python3
"""Plot every retained interval from the two exact corrected Water artifacts.

The two panels are separate same-host ABBA comparisons. Their absolute costs
must not be compared across hosts. The SVG is a diagnostic scientific figure,
not gameplay, physical-GPU or original startup acceptance.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import statistics
import zipfile

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

from review_execution_programs import parse, require


COHORTS = (
    ("Water neighbour reuse", "water-reuse-steady-48604079488",
     "b817888d0307ae5036b5bab719af9917f88b7caa681bccca7e179703b2f1469b", 16434846821),
    ("Water byte shift", "water-shift-steady-48604079488",
     "4abf6547ffe89f9b6abb3789b540c4811efd02cd3f8bf4d6a99819b02849c071", 16434358397),
)


def main() -> None:
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--evidence-root", required=True, type=Path)
    cli.add_argument("--output", required=True, type=Path)
    cli.add_argument("--png-output", type=Path, help="Optional raster rendering of the same figure for chat preview")
    args = cli.parse_args()
    require(args.output.suffix == ".svg", "The reproducible figure uses SVG")
    matplotlib.rcParams.update({"svg.hashsalt": "cybersand006a-corrected-water",
                                "svg.fonttype": "none", "font.family": "DejaVu Sans",
                                "axes.spines.top": False, "axes.spines.right": False})
    figure, axes = plt.subplots(1, 2, figsize=(11.3, 5.6), sharey=True)
    metadata = []
    for axis, (title, folder, digest, artifact) in zip(axes, COHORTS):
        archive = args.evidence_root / folder / "original-artifact.zip"
        require(hashlib.sha256(archive.read_bytes()).hexdigest() == digest, "Pinned provider artifact differs")
        with zipfile.ZipFile(archive) as bundle:
            raw = bundle.read("steady-water/frames/observation.json")
            observed = parse(raw)
        require(observed["interval_boundary"] == "frame_post_draw_to_frame_post_draw_v2", "Corrected observer required")
        blocks = observed["blocks"]
        require([block["arm"] for block in blocks] == ["B", "C", "C", "B"], "Original ABBA order required")
        arms = {"B": [], "C": []}
        for index, block in enumerate(blocks):
            values = block["interval_usec"]
            require(block["index"] == index and block["warmup_frames"] == 24
                    and block["begin_boundary"] == "frame_post_draw" and len(values) == 128
                    and all(type(value) is int and value > 0 for value in values)
                    and block["frame_deltas"] == [1] * 128
                    and sum(values) == block["end_usec"] - block["begin_usec"], "Original interval population differs")
            arms[block["arm"]].extend(values)
        for arm, color, label in (("B", "#2563A6", "Published B"), ("C", "#B44918", "Candidate")):
            ordered = sorted(value / 1000 for value in arms[arm])
            # Include the explicit zero and all 256 empirical steps; no smoothing.
            axis.step([ordered[0]] + ordered, [0] + [(i + 1) / len(ordered) for i in range(len(ordered))],
                      where="post", color=color, linewidth=1.8, label=label)
        baseline, candidate = (statistics.mean(arms[arm]) for arm in ("B", "C"))
        medians = [statistics.median(arms[arm]) / 1000 for arm in ("B", "C")]
        change = (candidate / baseline - 1) * 100
        axis.set_title(title, fontsize=12, pad=10)
        axis.set_xlabel("Frame interval (milliseconds)")
        axis.set_ylim(0, 1.01)
        axis.grid(axis="both", color="#D8D8D8", linewidth=.55)
        axis.legend(loc="lower right", frameon=True, fontsize=9)
        axis.text(0, -.25,
                  f"Mean: {baseline / 1000:.3f} → {candidate / 1000:.3f} ms ({change:+.3f}%)\n"
                  f"Median: {medians[0]:.4f} → {medians[1]:.4f} ms\n"
                  f"Provider artifact {artifact}",
                  transform=axis.transAxes, fontsize=9, va="top")
        metadata.append({"title": title, "archive_sha256": digest, "artifact": artifact,
                         "observation_sha256": hashlib.sha256(raw).hexdigest(),
                         "intervals_per_arm": len(arms["B"]), "mean_change_percent": change})
    axes[0].set_ylabel("Cumulative fraction of observed frames")
    figure.suptitle("Corrected full-HD Water frame distributions", fontsize=15, y=.98)
    figure.text(.5, .925, "1920 × 1080 fixed inputs • ANGLE software renderer • separate matched-host comparisons",
                ha="center", fontsize=9.5)
    figure.text(.06, .055,
                "B/C/C/B; 24 warmup frames and 128 measured intervals per block. All intervals retained.\n"
                "All 1,024 observations exceed the 60 Hz budget. GPU timestamps are unavailable; no gameplay or physical-GPU admission.",
                fontsize=8.5)
    figure.subplots_adjust(left=.075, right=.98, top=.84, bottom=.33, wspace=.18)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    figure.savefig(args.output, metadata={"Date": None, "Creator": "CyberSand 006A independent compiler/execution review",
                                         "Description": json.dumps(metadata, sort_keys=True)})
    png_identity = None
    if args.png_output is not None:
        require(args.png_output.suffix == ".png", "Raster preview must be PNG")
        args.png_output.parent.mkdir(parents=True, exist_ok=True)
        figure.savefig(args.png_output, dpi=160,
                       metadata={"Software": "CyberSand 006A, matplotlib " + matplotlib.__version__})
        png_identity = hashlib.sha256(args.png_output.read_bytes()).hexdigest()
    print(json.dumps({"svg_sha256": hashlib.sha256(args.output.read_bytes()).hexdigest(),
                      "png_sha256": png_identity, "matplotlib_version": matplotlib.__version__, "cohorts": metadata}, indent=2))


if __name__ == "__main__":
    main()
