#!/usr/bin/env python3
"""Render six source-bound coupling specimens from an actual aggregate receipt.

No series are simulated, invented, resampled or completed here. Stored-cell RLE
is decoded exactly; body outlines and growth geometry come from receipt values.
Requires matplotlib and numpy. Example:
  python3 native/experiments/physics_coupling_lab/render.py \
    --receipt receipt.json --out docs/research/physics-coupling-lab-001/evidence
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import platform
from typing import Any

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import ListedColormap
from matplotlib.patches import Patch, Polygon, Rectangle
import numpy as np


SCHEMA = "physics-coupling-lab-specimens-v1"
COLORS = {
    "ink": "#182b3c", "muted": "#596a75", "grid": "#dde5e9",
    "body": "#235887", "sand": "#d6ad62", "empty": "#f7f7f3",
    "wall": "#536474", "wood": "#93623f", "negative": "#c65b47",
    "water": "#287da1", "heat": "#c16a22", "growth": "#498657",
}


def sha_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def row_sha(rows: list[dict[str, Any]]) -> str:
    return sha_bytes(json.dumps(rows, sort_keys=True, separators=(",", ":"),
                               allow_nan=False).encode())


def finite_values(values: list[Any], label: str) -> np.ndarray:
    result = np.asarray(values, dtype=float)
    if result.ndim != 1 or result.size == 0 or not np.isfinite(result).all():
        raise ValueError(f"{label}: expected nonempty finite one-dimensional data")
    return result


def choose(rows: list[dict[str, Any]], **selector: Any) -> list[dict[str, Any]]:
    selected = [row for row in rows if all(row.get(key) == value for key, value in selector.items())]
    if not selected:
        raise ValueError(f"receipt does not contain required specimen {selector}")
    return selected


def one(rows: list[dict[str, Any]], **selector: Any) -> dict[str, Any]:
    selected = choose(rows, **selector)
    if len(selected) != 1:
        raise ValueError(f"receipt has ambiguous specimen {selector}: {len(selected)} rows")
    return selected[0]


def decode_rle(row: dict[str, Any]) -> np.ndarray:
    width, height = int(row["width"]), int(row["height"])
    if width <= 0 or height <= 0 or width * height > 4096 * 4096:
        raise ValueError("RLE dimensions outside renderer bounds")
    flat: list[int] = []
    for entry in row["rle"]:
        if len(entry) != 2 or any(not isinstance(x, int) for x in entry):
            raise ValueError("invalid native RLE entry")
        material, count = entry
        if material not in {0, 1, 2, 3, 7, 11} or count <= 0 or len(flat) + count > width * height:
            raise ValueError("unsupported native RLE material or run length")
        flat.extend([material] * count)
    if len(flat) != width * height:
        raise ValueError("native RLE does not cover its declared dimensions")
    return np.asarray(flat, dtype=np.uint8).reshape(height, width)


def body_corners(body: dict[str, Any]) -> np.ndarray:
    x, y, hx, hy, angle = (float(body[key]) for key in ("x", "y", "half_x", "half_y", "angle"))
    if not all(math.isfinite(v) for v in (x, y, hx, hy, angle)) or hx <= 0 or hy <= 0:
        raise ValueError("invalid copied body geometry")
    local = np.asarray([[-hx, -hy], [hx, -hy], [hx, hy], [-hx, hy]])
    rotation = np.asarray([[math.cos(angle), -math.sin(angle)],
                           [math.sin(angle), math.cos(angle)]])
    return local @ rotation.T + np.asarray([x, y])


def panel_style(ax: plt.Axes, label: str, title: str, subtitle: str) -> None:
    ax.set_title(f"{label}  {title}", loc="left", fontsize=12, fontweight="bold",
                 color=COLORS["ink"], pad=28)
    ax.text(0, 1.035, subtitle, transform=ax.transAxes, ha="left", va="bottom",
            fontsize=9.0, color=COLORS["muted"])
    ax.tick_params(labelsize=8.5, colors=COLORS["muted"])
    ax.spines[["top", "right"]].set_visible(False)
    for side in ("bottom", "left"):
        ax.spines[side].set_color("#aebdc6")
    ax.set_axisbelow(True)


def note(ax: plt.Axes, text: str, x: float = 0.025, y: float = 0.035) -> None:
    ax.text(x, y, text, transform=ax.transAxes, fontsize=8.4, va="bottom", ha="left",
            color=COLORS["ink"], bbox={"boxstyle": "round,pad=0.35", "fc": "white", "ec": "none", "alpha": 0.93})


def native_frame(ax: plt.Axes, frame: dict[str, Any], *, xlim: tuple[float, float],
                 ylim: tuple[float, float]) -> None:
    data = decode_rle(frame)
    palette = [COLORS["empty"]] * 12
    for material, color in {1: "wall", 2: "sand", 3: "water", 7: "wood", 11: "growth"}.items():
        palette[material] = COLORS[color]
    height, width = data.shape
    ax.imshow(data, cmap=ListedColormap(palette), vmin=-0.5, vmax=11.5,
              interpolation="nearest", origin="upper", extent=(0, width, height, 0))
    # An outline cannot erase the stored matter that remains inside a body.
    ax.add_patch(Polygon(body_corners(frame["body"]), closed=True, fill=False,
                         edgecolor=COLORS["body"], linewidth=2.2, zorder=4))
    ax.set_xlim(*xlim)
    ax.set_ylim(*ylim)
    ax.set_xlabel("x (cells)", fontsize=9, color=COLORS["muted"])
    ax.set_ylabel("y (cells, down)", fontsize=9, color=COLORS["muted"])
    ax.set_aspect("equal", adjustable="box", anchor="N")


def render(receipt_path: Path, out: Path, run_index: int) -> dict[str, Any]:
    raw = receipt_path.read_bytes()
    receipt = json.loads(raw)
    if receipt.get("pass") is not True or receipt.get("source_inputs_unchanged") is not True:
        raise ValueError("rendering requires a complete passing receipt with unchanged source inputs")
    source_head = receipt["source_head"]
    input_digest = receipt["source_input_digest"]
    lanes = receipt["lanes"]
    rows: dict[str, list[dict[str, Any]]] = {}
    runs: dict[str, dict[str, Any]] = {}
    for lane in ("granular", "fluids", "reactive"):
        runs[lane] = lanes[lane]["runs"][run_index]
        if runs[lane]["exit_code"] != 0 or runs[lane].get("unparsed_stdout"):
            raise ValueError(f"{lane}: selected execution is not a clean pass")
        rows[lane] = runs[lane]["rows"]

    granular, fluids, reactive = rows["granular"], rows["fluids"], rows["reactive"]
    sand = one(granular, type="frame", case="body_enters_sand")
    sand_observation = one(granular, type="observation", case="body_enters_sand")
    point = choose(granular, type="trace", case="point_only_rejected")
    band = choose(granular, type="trace", case="light_ground_contact")
    point_negative = one(granular, type="negative_result", case="point_only_support")
    heavy = one(granular, type="frame", case="heavy_ground_proxy")
    heavy_observation = one(granular, type="observation", case="heavy_ground_proxy")
    floating = choose(fluids, trace="float")
    float_observation = one(fluids, fixture="neutral_float_proxy", coupling_hz=60)
    thermal = one(reactive, kind="specimen", name="finite_heat_body")
    growth = one(reactive, kind="specimen", name="growth_around_wreckage")

    matplotlib.rcParams.update({
        "font.family": "DejaVu Sans", "font.size": 9.5,
        "svg.fonttype": "none", "svg.hashsalt": SCHEMA,
        "axes.labelcolor": COLORS["muted"], "figure.facecolor": "white",
        "savefig.facecolor": "white", "axes.facecolor": "white",
    })
    fig, axes = plt.subplots(2, 3, figsize=(15.5, 10.5))
    fig.subplots_adjust(left=0.055, right=0.978, bottom=0.135, top=0.825,
                        wspace=0.29, hspace=0.48)
    fig.suptitle("CYBERSAND  /  Physics coupling specimens", x=0.055, y=0.965,
                 ha="left", fontsize=21, fontweight="bold", color=COLORS["ink"])
    fig.text(0.055, 0.925,
             "Measured native material states and bounded reference models  •  Research / Draft-HOLD",
             ha="left", fontsize=11, color=COLORS["muted"])
    fig.text(0.055, 0.897,
             "No Rapier or rendered-application execution is represented by these panels.",
             ha="left", fontsize=10, color=COLORS["muted"])

    ax = axes[0, 0]
    native_frame(ax, sand, xlim=(0, 64), ylim=(72, 24))
    panel_style(ax, "A", "Sand displaced around a block", "Native stored cells; copied body outline")
    note(ax, f"{sand_observation['moved']} relocations  |  material Δ {sand_observation['material_delta']}\n"
             f"{sand_observation['unresolved']} unresolved overlaps")

    ax = axes[0, 1]
    panel_style(ax, "B", "Support needs an external band", "Same native fixture + scalar body integrator")
    for series, label, color in ((point, "Point-only control", COLORS["negative"]),
                                  (band, "Contact band", COLORS["body"])):
        x = finite_values([row["tick"] for row in series], "granular ticks")
        y = finite_values([row["y"] for row in series], "granular centres")
        ax.plot(x, y, "o-", color=color, linewidth=2.0, markersize=3.6, label=label)
    ax.axhline(float(point_negative["nominal_rest_y"]), linestyle=":", linewidth=1.1,
               color=COLORS["muted"], label="Undeformed rest height")
    ax.invert_yaxis()
    ax.set_xlabel("Recorded tick")
    ax.set_ylabel("Body centre y (cells, down)")
    ax.grid(color=COLORS["grid"], linewidth=0.7)
    ax.legend(fontsize=7.9, loc="lower left", frameon=True, facecolor="white", edgecolor="none")

    ax = axes[0, 2]
    native_frame(ax, heavy, xlim=(20, 84), ylim=(96, 46))
    panel_style(ax, "C", "Heavy load yields through sand", f"Native stored cells at recorded tick {heavy['tick']}")
    note(ax, f"{heavy_observation['moved']} relocations  |  material Δ {heavy_observation['material_delta']}\n"
             f"{heavy_observation['unresolved']} unresolved overlap events", y=0.79)

    ax = axes[1, 0]
    panel_style(ax, "D", "Buoyancy reference trajectory", "Prescribed plane + scalar integrator; no Rapier")
    x = finite_values([row["t"] for row in floating], "float time")
    y = finite_values([row["y"] for row in floating], "float centres")
    ax.plot(x, y, color=COLORS["water"], linewidth=2.1, label="Recorded body centre")
    equilibrium = float(float_observation["equilibrium_y"])
    ax.axhline(equilibrium, color=COLORS["muted"], linestyle=":", linewidth=1.1,
               label=f"Model equilibrium: {equilibrium:g}")
    ax.invert_yaxis()
    ax.set_xlabel("Time (s)")
    ax.set_ylabel("Body centre y (cells, down)")
    ax.grid(color=COLORS["grid"], linewidth=0.7)
    ax.legend(fontsize=7.9, loc="upper right", frameon=True, facecolor="white", edgecolor="none")
    note(ax, f"{len(floating)} recorded samples  |  {float_observation['coupling_hz']:g} Hz coupling\n"
             "Native free-surface feedback is not modeled.", y=0.34)

    ax = axes[1, 1]
    panel_style(ax, "E", "Finite heat exchange", "Body temperature from the recorded thermal specimen")
    temperatures = finite_values(thermal["temperature_samples"], "thermal samples")
    ax.plot(np.arange(len(temperatures)), temperatures, "o-", color=COLORS["heat"],
            linewidth=2.1, markersize=4.3)
    ax.set_xlabel("Recorded sample index")
    ax.set_ylabel("Temperature (laboratory units)")
    ax.grid(color=COLORS["grid"], linewidth=0.7)
    ax.set_ylim(min(temperatures) - 70, max(temperatures) + 140)
    ignition = "observed" if thermal["ignited"] is True else "not observed"
    note(ax, f"Energy residual: {thermal['energy_residual']}  |  proxy ignition {ignition}\n"
             f"Initial source temperature: {thermal['source_temperature_units']:g}")

    ax = axes[1, 2]
    panel_style(ax, "F", "Growth routes around occupancy", "Actual recorded native path; no plant entity")
    path = np.asarray(growth["path"], dtype=float)
    if path.ndim != 2 or path.shape[1] != 2 or not np.isfinite(path).all():
        raise ValueError("growth path must be a finite list of cell coordinates")
    rectangle = finite_values(growth["occupied_rectangle"], "growth obstacle")
    if rectangle.size != 4 or rectangle[2] <= 0 or rectangle[3] <= 0:
        raise ValueError("growth obstacle must be x/y/positive-width/positive-height")
    if len(path) != int(growth["new_cells"]) + 1:
        raise ValueError("growth path must contain its seed and every newly grown cell")
    x0, y0, width, height = rectangle
    ax.add_patch(Rectangle((x0, y0), width, height, facecolor="#e7edf3",
                           edgecolor=COLORS["body"], linewidth=1.8))
    ax.text(x0 + width / 2, y0 + height / 2, "Copied body\noccupancy", ha="center", va="center",
            color=COLORS["body"], fontsize=9)
    for index, (px, py) in enumerate(path):
        ax.add_patch(Rectangle((px, py), 1, 1,
                               facecolor=COLORS["growth"] if index else "#244f30",
                               edgecolor="white", linewidth=0.35))
    ax.scatter(path[[0, -1], 0] + 0.5, path[[0, -1], 1] + 0.5, s=24,
               facecolors="none", edgecolors=COLORS["ink"], linewidths=1.1, zorder=5)
    ax.annotate("seed", xy=path[0] + 0.5, xytext=(-22, 10), textcoords="offset points",
                fontsize=8.3, color=COLORS["muted"])
    ax.annotate("tip", xy=path[-1] + 0.5, xytext=(8, 0), textcoords="offset points",
                fontsize=8.3, color=COLORS["muted"])
    xlo, xhi = min(x0, path[:, 0].min()) - 4, max(x0 + width, path[:, 0].max() + 1) + 8
    ylo, yhi = min(y0, path[:, 1].min()) - 3, max(y0 + height, path[:, 1].max() + 1) + 3
    # Expand display limits to the panel's physical aspect ratio while retaining
    # square cells. Explicit limits avoid matplotlib silently changing an axis.
    position = ax.get_position()
    display_aspect = position.width * fig.get_figwidth() / (position.height * fig.get_figheight())
    xspan = max(xhi - xlo, (yhi - ylo) * display_aspect)
    yspan = max(yhi - ylo, (xhi - xlo) / display_aspect)
    xmid, ymid = (xlo + xhi) / 2, (ylo + yhi) / 2
    ax.set_xlim(xmid - xspan / 2, xmid + xspan / 2)
    ax.set_ylim(ymid + yspan / 2, ymid - yspan / 2)
    ax.set_aspect("equal", adjustable="box")
    ax.set_xlabel("x (cells)")
    ax.set_ylabel("y (cells, down)")
    ax.grid(color=COLORS["grid"], linewidth=0.7)
    note(ax, f"{growth['new_cells']} new cells; budget {growth['budget_spent']}/{growth['budget_initial']}\n"
             f"≤{growth['maximum_probes_per_step']} probes per growth step", x=0.02, y=0.80)

    handles = [Patch(facecolor=COLORS["sand"], edgecolor="none", label="Stored Sand"),
               Patch(facecolor=COLORS["wall"], edgecolor="none", label="Stored Wall"),
               Patch(facecolor="none", edgecolor=COLORS["body"], linewidth=1.8, label="Copied body outline")]
    fig.legend(handles=handles, loc="lower left", bbox_to_anchor=(0.052, 0.064),
                ncol=3, frameon=False, fontsize=9, handlelength=1.5, columnspacing=2)
    receipt_sha = sha_bytes(raw)
    fig.text(0.055, 0.047,
             "A/C show exact stored-cell RLE crops; body outlines do not erase overlap. Lines join recorded samples only.",
             fontsize=8.5, color=COLORS["muted"])
    fig.text(0.055, 0.025,
             f"Source {source_head[:12]}   •   input digest {input_digest[:16]}   •   receipt SHA-256 {receipt_sha[:16]}   •   run {run_index + 1}",
             fontsize=8.0, color=COLORS["muted"])

    out.mkdir(parents=True, exist_ok=True)
    description = f"Recorded coupling experiment specimens; receipt SHA-256 {receipt_sha}; source {source_head}."
    for extension in ("png", "svg"):
        destination = out / f"specimens.{extension}"
        temporary = destination.with_suffix(destination.suffix + ".partial")
        metadata = {"Title": "CyberSand physics coupling specimens", "Description": description}
        if extension == "svg":
            metadata["Date"] = receipt["created_utc"]
            metadata["Creator"] = SCHEMA
        fig.savefig(temporary, format=extension, dpi=170, metadata=metadata)
        temporary.replace(destination)
    plt.close(fig)

    selected = {
        "A": ("granular", [sand, sand_observation], "Exact native stored-cell RLE; copied body outline; crop x0..64/y24..72"),
        "B": ("granular", point + band + [point_negative], "Every recorded point-only/contact-band centre position"),
        "C": ("granular", [heavy, heavy_observation], "Exact native stored-cell RLE; copied body outline; crop x20..84/y46..96"),
        "D": ("fluids", floating + [float_observation], "Every recorded prescribed-plane scalar-body sample; no Rapier or native fluid feedback"),
        "E": ("reactive", [thermal], "Every logged temperature sample; sample index, no invented substep times"),
        "F": ("reactive", [growth], "Every logged growth cell, including the seed; exact copied obstacle rectangle"),
    }
    result: dict[str, Any] = {
        "schema": SCHEMA,
        "receipt_file": receipt_path.name,
        "receipt_sha256": receipt_sha,
        "source_head": source_head,
        "source_input_digest": input_digest,
        "receipt_pass": receipt["pass"],
        "selected_run_index": run_index,
        "renderer_sha256": sha_bytes(Path(__file__).read_bytes()),
        "runtime": {"python": platform.python_version(), "matplotlib": matplotlib.__version__, "numpy": np.__version__},
        "figure": {"inches": [15.5, 10.5], "png_dpi": 170, "panels": 6},
        "panels": {},
        "artifacts": {f"specimens.{ext}": sha_bytes((out / f"specimens.{ext}").read_bytes()) for ext in ("png", "svg")},
        "scope": "Recorded native World values and declared laboratory proxies; no Rapier, application render, vehicle, or owner physical qualification",
    }
    for label, (lane, data, scope) in selected.items():
        result["panels"][label] = {
            "lane": lane, "row_count": len(data), "rows_sha256": row_sha(data), "scope": scope,
            "lane_binary_sha256": lanes[lane]["binary_sha256"],
            "run_log_sha256": runs[lane]["log_sha256"],
        }
    metadata_path = out / "specimens.metadata.json"
    temporary = metadata_path.with_suffix(".json.partial")
    temporary.write_text(json.dumps(result, indent=2, sort_keys=True, allow_nan=False) + "\n")
    temporary.replace(metadata_path)
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--receipt", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--run-index", type=int, default=0)
    args = parser.parse_args()
    if args.run_index < 0:
        parser.error("run-index must be nonnegative")
    metadata = render(args.receipt.resolve(), args.out.resolve(), args.run_index)
    print(json.dumps({"artifacts": metadata["artifacts"], "receipt_sha256": metadata["receipt_sha256"]}, sort_keys=True))


if __name__ == "__main__":
    main()
