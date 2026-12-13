#!/usr/bin/env python3
"""Render scientific figures from retained native receipts and real captures.

The atlas rereads original tick ledgers and compares physical snapshot bytes.
It never promotes an incomplete campaign or observer-bearing diagnostic time
to a performance result. Matplotlib/Pillow are research-only dependencies.
"""
from __future__ import annotations
import argparse
import gzip
import hashlib
import io
import json
from pathlib import Path
import shutil
import statistics

import compare
import timing


def raw_custody(directory):
    inventory = json.loads((directory / "raw-inventory.json").read_text())
    for row in inventory:
        path = directory / row["retained_as"]
        if path.parent != directory or compare.digest(path) != row["retained_sha256"]:
            raise ValueError("Retained raw atlas input differs: " + str(path))
        original = gzip.decompress(path.read_bytes())
        if len(original) != row["bytes"] or hashlib.sha256(original).hexdigest() != row["sha256"]:
            raise ValueError("Original raw atlas input differs: " + str(path))


def matched_report(path):
    report = json.loads(path.read_text())
    if report.get("schema") != "cybersand.megaflora-performance.timing.v1" or report.get("status") not in ("passed", "failed"):
        raise ValueError("Atlas requires a terminal native timing report")
    groups = []
    for group in report["groups"]:
        runs = []
        for original in group["runs"]:
            directory = (path.parent / "runs" / f"{group['case']}-w{group['workers']}" /
                         f"{original['sequence']}-{original['role']}" / group["case"])
            if directory.is_dir():
                raw_custody(directory)
            observed = timing.analyze(directory)
            if observed.get("summary") != original["result"].get("summary"):
                raise ValueError("Native summary differs from retained report")
            runs.append(dict(original, result=observed))
        result = timing.compare_group(runs)
        if result["qualified_comparison"] != group["qualified_comparison"]:
            raise ValueError("Recomputed native qualification differs")
        groups.append(dict(result, case=group["case"], workers=group["workers"]))
    return report, groups


def figures(output, name, figure):
    figure.savefig(output / (name + ".png"), dpi=180, facecolor="white")
    figure.savefig(output / (name + ".svg"), facecolor="white")


def timing_figure(path, output, index):
    import matplotlib.pyplot as plt
    import numpy as np
    report, groups = matched_report(path)
    labels = [row["case"].removeprefix("botanical-") + f"\n{row['workers']} worker(s)" for row in groups]
    figure, axes = plt.subplots(2, 2, figsize=(max(10, len(groups) * 1.3), 8), constrained_layout=True)
    for column, phase in enumerate(("active", "rest")):
        axis = axes[0, column]
        ratios = [row["speedups"].get(phase) if row["qualified_comparison"] else None for row in groups]
        values = [row["candidate_over_control"] if row and row.get("comparable") else float("nan") for row in ratios]
        axis.bar(range(len(groups)), values, width=.42, color="#167d8d")
        axis.axhline(1, color="#555555", linewidth=1)
        axis.set_ylabel("Candidate / control throughput")
        axis.set_title(phase.capitalize() + " phase: complete matched ABBA")
        for i, value in enumerate(values):
            if np.isfinite(value):
                axis.text(i, value, f"{value:.2f}×", ha="center", va="bottom", fontsize=9)
            else:
                axis.text(i, .04, "NO CLAIM", ha="center", rotation=90, color="#a73737")
        axis = axes[1, column]
        for shift, role, color in ((-.18, "control", "#536785"), (.18, "candidate", "#167d8d")):
            values = [statistics.median(item[role + "_p99_ms"]) if item and item.get("comparable") else float("nan")
                      for item in ratios]
            axis.scatter(np.arange(len(groups)) + shift, values, s=60, label=role, color=color)
            for x, value in zip(np.arange(len(groups)) + shift, values):
                if np.isfinite(value):
                    axis.annotate(f"{value:.4g}", (x, value), xytext=(0, 8), textcoords="offset points", ha="center", fontsize=9)
        axis.set_yscale("log"); axis.set_ylabel("Median of observed p99 tick latency (ms)")
        axis.set_title(phase.capitalize() + " phase tail latency"); axis.legend()
    for axis in axes.flat:
        axis.set_xticks(range(len(labels)), labels, rotation=25, ha="right", fontsize=8)
        axis.set_xlim(-.65, len(groups) - .35)
        axis.spines[["top", "right"]].set_visible(False)
    sources = report["source_inputs"]
    figure.suptitle("Native botanical performance" + (" (development subset)" if report.get("development_subset") else "") +
                    " — " + sources["candidate"]["commit"][:12] +
                    " versus " + sources["control"]["commit"][:12] + "\n" + report["hardware"].get("cpu_model", "CPU unspecified"))
    name = "timing-" + str(index)
    figures(output, name, figure); plt.close(figure)
    return {"input": str(path), "sha256": compare.digest(path), "sources": sources,
            "hardware": report["hardware"], "host_note": report.get("host_note"),
            "figure": name + ".png", "groups": groups}


def diagnostic_morphology(path, output):
    import matplotlib.pyplot as plt
    from PIL import Image
    report = json.loads(path.read_text())
    if report.get("status") != "passed":
        raise ValueError("Diagnostic morphology requires a passed exact comparison")
    figure, axes = plt.subplots(len(compare.SCENARIOS), 2, figsize=(12, 15), constrained_layout=True)
    records = []
    originals = output / "original-captures"; originals.mkdir()
    for index, scenario in enumerate(compare.SCENARIOS):
        case = scenario + "-c128-w1"
        left, right = (path.parent / "runs" / role / case for role in ("control", "candidate"))
        equality = compare.compare_directories(left, right)
        if not equality["passed"]:
            raise ValueError("Native morphology physical states differ: " + case)
        records.append(dict(equality, case=case))
        for column, (role, directory) in enumerate((("control", left), ("candidate", right))):
            original = directory / "final.ppm.gz"
            shutil.copyfile(original, originals / (case + "-" + role + ".ppm.gz"))
            pixels = Image.open(io.BytesIO(gzip.decompress(original.read_bytes())))
            axes[index, column].imshow(pixels, interpolation="nearest")
            axes[index, column].set_title(scenario + " · " + role + " · exact bytes equal", fontsize=10)
            axes[index, column].axis("off")
    figure.suptitle("Native diagnostic morphology at tick 1,024\n"
                    "512 × 256 bounded fixtures; original PPM captures retained. This is not the monumental landscape atlas.")
    figures(output, "diagnostic-morphology", figure); plt.close(figure)
    return {"input": str(path), "sha256": compare.digest(path), "figure": "diagnostic-morphology.png",
            "source_inputs": report["source_inputs"], "comparisons": records,
            "scope": "Actual native renders plus physical/canonical byte parity; no Godot FPS or mature landscape claim"}


def preservation_figure(path, output):
    import matplotlib.pyplot as plt
    from PIL import Image
    import preservation
    report = json.loads(path.read_text())
    if report.get("schema") != "cybersand.megaflora-performance.preservation.v1" or report.get("status") != "passed":
        raise ValueError("Colony preservation atlas requires a completed exact native comparison")
    records = []
    originals = output / "original-colony-captures"; originals.mkdir()
    groups = {}
    for group in report["groups"]:
        name = group["group"]
        directories = {role: path.parent / "runs" / name / role for role in ("control", "candidate")}
        equality = preservation.compare_captures(directories["control"], directories["candidate"])
        if not equality["passed"]:
            raise ValueError("Original colony full-state comparison differs: " + name)
        for role, directory in directories.items():
            for capture in equality["captures"]:
                shutil.copyfile(directory / (capture + ".ppm.gz"), originals / (name + "-" + role + "-" + capture + ".ppm.gz"))
        records.append(dict(equality, group=name)); groups[name] = directories
    pages = {"colony-morphology": [
        ("surface-hanging", "epiphyte-humus-3072", "Hanging Epiphyte · original finite humus · 3,072 ticks"),
        ("surface-hanging", "water-lily-2048", "Water Lily · original water/finite feed · 2,048 ticks"),
        ("kelp", "kelp-waterfall-mature", "Giant Kelp · original finite streams · 2,048 ticks"),
        ("wet", "wet-reed", "Marsh Reed · original shallow water · 1,024 ticks")],
        "damage-morphology": [
        ("surface-hanging", "epiphyte-cut", "Hanging Epiphyte · 512 ticks after original severing"),
        ("recovery", "grass-recovered", "Meadow Grass · original root-preserving clipping and recovery"),
        ("recovery", "reed-recovered", "Marsh Reed · original root-preserving clipping and recovery")]}
    rendered = []
    for page, selections in pages.items():
        selected = [row for row in selections if row[0] in groups]
        if not selected:
            continue
        figure, axes = plt.subplots(len(selected), 2, figsize=(11, len(selected) * 4.5), constrained_layout=True, squeeze=False)
        for row, (group, name, title) in enumerate(selected):
            for column, role in enumerate(("control", "candidate")):
                packed = groups[group][role] / (name + ".ppm.gz")
                pixels = Image.open(io.BytesIO(gzip.decompress(packed.read_bytes())))
                axes[row, column].imshow(pixels, interpolation="nearest")
                axes[row, column].set_title(title + "\n" + role + " · physical and canonical bytes equal", fontsize=9)
                axes[row, column].axis("off")
        figure.suptitle("Original colony morphology preserved · " + report["source_inputs"]["candidate"]["commit"][:12] +
                        "\nFull original native captures retained; no observer-bearing timing claim")
        figures(output, page, figure); plt.close(figure); rendered.append(page + ".png")
    return {"input": str(path), "sha256": compare.digest(path), "figures": rendered,
            "source_inputs": report["source_inputs"], "comparisons": records,
            "scope": "Original colony fixtures, full physical/canonical snapshot byte equality at every original capture"}


def scale_morphology(path, output, index):
    import matplotlib.pyplot as plt
    from PIL import Image
    report, groups = matched_report(path)
    admitted = [group for group in groups if group["qualified_comparison"]]
    if not admitted:
        return {"input": str(path), "sha256": compare.digest(path), "figures": [],
                "scope": "No complete matched capture comparison available"}
    group = min(admitted, key=lambda row: row["workers"])
    originals = output / ("original-scale-captures-" + str(index)); originals.mkdir()
    selections = {role: next(row for row in group["runs"] if row["role"] == role)
                  for role in ("control", "candidate")}
    directories = {role: path.parent / "runs" / f"{group['case']}-w{group['workers']}" /
                   f"{run['sequence']}-{role}" / group["case"] for role, run in selections.items()}
    captures = {role: sorted(item.name for item in directory.glob("*.ppm.gz"))
                for role, directory in directories.items()}
    if not captures["control"] or captures["control"] != captures["candidate"]:
        raise ValueError("Complete scale morphology capture set missing or different")
    records = []
    for name in captures["control"]:
        values = {role: gzip.decompress((directory / name).read_bytes()) for role, directory in directories.items()}
        if values["control"] != values["candidate"]:
            raise ValueError("Original scale capture pixels differ: " + name)
        records.append({"capture": name, "original_sha256": hashlib.sha256(values["control"]).hexdigest(),
                        "bytes_equal": True})
        for role, directory in directories.items():
            shutil.copyfile(directory / name, originals / (role + "-" + name))
    summary = selections["control"]["result"]["summary"]
    final = "tick-" + str(summary["completed_ticks"]) + ".ppm.gz"
    wide = summary["width"] > 2 * summary["height"]
    figure, axes = plt.subplots(2 if wide else 1, 2, figsize=(14, 8 if wide else 7),
                                constrained_layout=True, squeeze=False)
    for column, role in enumerate(("control", "candidate")):
        pixels = Image.open(io.BytesIO(gzip.decompress((directories[role] / final).read_bytes())))
        axes[0, column].imshow(pixels, interpolation="nearest")
        axes[0, column].set_title(role + " · complete original native capture", fontsize=10)
        axes[0, column].axis("off")
        if wide:
            x = (pixels.width - min(1024, pixels.width)) // 2
            crop = (x, 0, x + min(1024, pixels.width), pixels.height)
            axes[1, column].imshow(pixels.crop(crop), interpolation="nearest")
            axes[1, column].set_title(f"Same capture detail · x={crop[0]}…{crop[2]-1}, y=0…{pixels.height-1}", fontsize=9)
            axes[1, column].axis("off")
    figure.suptitle(group["case"].removeprefix("botanical-") +
                    f" · tick {summary['completed_ticks']:,} · {summary['final_flora']:,} botanical cells\n" +
                    "Original pixels and intermediate content census equal; full-state byte proof is recorded separately")
    name = "scale-morphology-" + str(index)
    figures(output, name, figure); plt.close(figure)
    return {"input": str(path), "sha256": compare.digest(path), "figures": [name + ".png"],
            "source_inputs": report["source_inputs"], "case": group["case"], "workers": group["workers"],
            "final_flora": summary["final_flora"], "completed_ticks": summary["completed_ticks"],
            "captures": records, "original_captures": originals.name,
            "scope": "Full unchanged scale recipes; actual native pixel-byte and content-census equality. No scale CYPS byte or graphical FPS claim"}


def woody_preservation_figure(path, output):
    import matplotlib.pyplot as plt
    from PIL import Image
    import preservation
    report = json.loads(path.read_text())
    if report.get("schema") != "cybersand.megaflora-performance.woody-preservation.v1" or report.get("status") != "passed":
        raise ValueError("Original woody atlas requires completed exact preservation evidence")
    originals = output / "original-woody-captures"; originals.mkdir()
    specimens = report["specimens"]
    figure, axes = plt.subplots(len(specimens), 2, figsize=(12, 4.7 * len(specimens)), constrained_layout=True, squeeze=False)
    records = []
    for row, specimen in enumerate(specimens):
        name = specimen["name"]
        directories = {role: path.parent / "runs" / name / role for role in ("control", "candidate")}
        equality = preservation.compare_captures(directories["control"], directories["candidate"])
        if not equality["passed"]:
            raise ValueError("Original woody full physical state differs: " + name)
        observations = specimen["observations"]
        final = observations["control"][-1]
        records.append(dict(equality, specimen=name, final_flora=final["cells"], aerial_height=final["aerial_height"]))
        capture = str(final["id"]) + "-tick" + str(report["ticks"]) + ".ppm.gz"
        for column, role in enumerate(("control", "candidate")):
            for original in equality["captures"]:
                shutil.copyfile(directories[role] / (original + ".ppm.gz"), originals / (name + "-" + role + "-" + original + ".ppm.gz"))
            pixels = Image.open(io.BytesIO(gzip.decompress((directories[role] / capture).read_bytes())))
            axes[row, column].imshow(pixels, interpolation="nearest")
            axes[row, column].set_title(f"{name.title()} · {role} · {final['cells']:,} cells · {final['aerial_height']:,} aerial height\n"
                                       "Original 32,768-tick fixture; full physical and canonical bytes equal", fontsize=10)
            axes[row, column].axis("off")
    figure.suptitle("Monumental woody morphology preserved · " + report["source_inputs"]["candidate"]["commit"][:12] +
                    "\nAll 28 original image checkpoints retained with exact physical/canonical state comparisons")
    figures(output, "woody-morphology", figure); plt.close(figure)
    return {"input": str(path), "sha256": compare.digest(path), "figure": "woody-morphology.png",
            "source_inputs": report["source_inputs"], "comparisons": records,
            "scope": "Original monumental woody recipes and horizons; exact captured physical/canonical bytes, no observer-bearing speed claim"}


def historical_figure(path, output):
    import matplotlib.pyplot as plt
    import numpy as np
    report = json.loads(path.read_text())
    rows = report["registered_platform_sensitivity"]
    figure, axes = plt.subplots(1, 2, figsize=(13, 5.5), constrained_layout=True)
    labels = [row["hardware"]["cpu_model"].replace("AMD EPYC ", "AMD ").replace(" 64-Core Processor", "")
              .replace(" 80-Core Processor", "").replace("Intel(R) Xeon(R) ", "Intel ") for row in rows]
    retention = [100 * row["original_retention"] for row in rows]
    axes[0].scatter(range(len(rows)), retention, s=150, marker="s", zorder=2,
                    color=["#536785" if row["gate_pass"] else "#ba4d38" for row in rows], label="Original aggregate")
    axes[0].axhline(95, color="#a73737", linestyle="--", label="Registered 95% gate")
    for index, row in enumerate(rows):
        repeats = [100 * item["candidate_over_baseline"] for item in row["paired_repeats"]]
        axes[0].scatter([index] * len(repeats), repeats, color="black", s=20, zorder=3)
        axes[0].text(index, max(repeats) + .5, f"{retention[index]:.2f}%", ha="center")
    axes[0].set_xticks(range(len(rows)), labels, rotation=15, ha="right", fontsize=9)
    axes[0].set_ylim(85, max(retention) + 8); axes[0].set_ylabel("Original candidate throughput retention (%)")
    axes[0].set_title("Registered active-liquid 512² / four workers\nSeparate hosted machines; no cross-host causal claim")
    axes[0].legend(loc="lower right")
    tails = report["current_source_rest_tails"]
    x = np.arange(len(tails))
    axes[1].bar(x - .18, [100 * row["rest_epoch_wraps"]["ticks"] / row["rest"]["ticks"] for row in tails],
                width=.34, color="#536785", label="Share of resting ticks")
    axes[1].bar(x + .18, [100 * row["wrap_share_of_rest_native_time"] for row in tails],
                width=.34, color="#ba4d38", label="Share of resting native time")
    axes[1].set_xticks(x, [row["case"].removeprefix("botanical-") + f"\n{row['workers']} worker(s)" for row in tails])
    axes[1].set_ylabel("Percentage of the original resting window")
    axes[1].set_title("Historical e098bbf6 epoch-reset cost\nFirst wrap at tick 256; then every 255 ticks")
    axes[1].legend()
    for axis in axes:
        axis.spines[["top", "right"]].set_visible(False)
    figure.suptitle("Original adverse evidence retained — not relabelled by later optimization")
    figures(output, "historical-adverse-evidence", figure); plt.close(figure)
    return {"input": str(path), "sha256": compare.digest(path), "figure": "historical-adverse-evidence.png",
            "registered_platform_sensitivity": rows, "current_source_rest_tails": tails,
            "interpretation": report["interpretation"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--timing", type=Path, action="append", default=[])
    parser.add_argument("--exact", type=Path)
    parser.add_argument("--historical", type=Path)
    parser.add_argument("--preservation", type=Path)
    parser.add_argument("--woody", type=Path)
    parser.add_argument("--scale-morphology", action="store_true", help="Retain original scale captures and render matched final landscapes")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if not (args.timing or args.exact or args.historical or args.preservation or args.woody):
        parser.error("At least one original evidence input is required")
    if args.output.exists():
        parser.error("Atlas output must be new; original and generated evidence are immutable")
    inputs = [*args.timing, *([args.exact] if args.exact else []), *([args.historical] if args.historical else []),
              *([args.preservation] if args.preservation else []), *([args.woody] if args.woody else [])]
    identities = {str(path): compare.digest(path) for path in inputs}
    args.output.mkdir(parents=True)
    report = {"schema": "cybersand.megaflora-performance.atlas.v1", "status": "running",
              "physical_owner_acceptance": False, "input_sha256": identities,
              "scope": "Scientific views of retained evidence; existing performance gates remain unchanged"}
    try:
        import matplotlib
        matplotlib.use("Agg")
        report["timing"] = [timing_figure(path, args.output, index) for index, path in enumerate(args.timing)]
        if args.scale_morphology:
            report["scale_morphology"] = [scale_morphology(path, args.output, index) for index, path in enumerate(args.timing)]
        if args.exact:
            report["diagnostic_morphology"] = diagnostic_morphology(args.exact, args.output)
        if args.historical:
            report["historical"] = historical_figure(args.historical, args.output)
        if args.preservation:
            report["preservation"] = preservation_figure(args.preservation, args.output)
        if args.woody:
            report["woody"] = woody_preservation_figure(args.woody, args.output)
        if identities != {str(path): compare.digest(path) for path in inputs}:
            raise ValueError("Original evidence changed while rendering atlas")
        text = ["# Native botanical performance evidence atlas", "",
                "Draft/HOLD. This atlas preserves original failure labels and does not establish physical Windows acceptance.", "",
                "Native timing figures use complete matched ABBA windows; incomplete groups receive no speed claim. "
                "Diagnostic rendering uses original native pixels and independent physical/canonical snapshot byte comparisons. "
                "It does not replace the monumental landscape or ordinary Workbench qualification.", ""]
        for item in [*report["timing"], *report.get("scale_morphology", []), *([report["diagnostic_morphology"]] if args.exact else []),
                     *([report["historical"]] if args.historical else []), *([report["preservation"]] if args.preservation else []),
                     *([report["woody"]] if args.woody else [])]:
            for name in item.get("figures", [item.get("figure")]):
                text += ["![" + name + "](" + name + ")", ""]
            text += ["Input receipt SHA-256: `" + item["sha256"] + "`.", ""]
        (args.output / "README.md").write_text("\n".join(text))
        report["outputs_sha256"] = {path.relative_to(args.output).as_posix(): compare.digest(path)
                                     for path in args.output.rglob("*") if path.is_file()}
        report["status"] = "passed"
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        compare.write(args.output / "atlas.json", report)
    print("Retained-evidence atlas written:", args.output)


if __name__ == "__main__":
    main()
