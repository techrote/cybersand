"""Replay the timed physical intervals and displayed contact poses from hosted artifact 15284551299."""

from pathlib import Path
import argparse, json, math, hashlib

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument(
    "artifact_root",
    type=Path,
    help="Extracted contents of the original Fire-on artifact",
)
args = parser.parse_args()
t = args.artifact_root
if not __debug__:
    raise SystemExit("Run the audit with Python assertions enabled.")
sha = "cc82ceaf38d666233cd24918279dbdbd5e2af4b2"
root = Path(__file__).resolve().parent
report = dict(
    schema="pubpres-owner-fire-physical-observations-v1",
    application=sha,
    tree="b97f3923bf083a608f547d8e54b203e548a4df6e",
    artifact=15284551299,
    run=46194007106,
    platform="Windows hosted ANGLE; original 90-second Fire-on patrol and separate prescribed contact course",
    cases={},
)


def digest(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()


def gaps(values):
    assert min(values) > 0
    ordered = sorted(values)
    quant = lambda p: round(ordered[math.ceil(p * len(ordered)) - 1] / 1000, 3)
    result = {
        "n": len(values),
        "p50_ms": quant(0.5),
        "p95_ms": quant(0.95),
        "p99_ms": quant(0.99),
        "max_ms": quant(1),
    }
    for target in (100, 250, 500, 1000):
        n = chain = longest = 0
        for g in values:
            chain = chain + 1 if g > target * 1000 else 0
            if chain:
                n += 1
            longest = max(chain, longest)
        result[str(target)] = {"above": n, "longest_consecutive": longest}
    return result


for case in ("wave512", "mixed2048"):
    base = t / f"mainline-fire-patrol/{case}"
    receipt = base / "flight.json"
    seg = base / "segment-0.jsonl"
    contact = t / f"mainline-fire-contact/{case}/fire-contact.json"
    f = json.loads(receipt.read_bytes())
    s = f["timed_start_usec"]
    end = s + f["elapsed_usec"]
    sec = f["elapsed_usec"] / 1e6
    rows = list(map(json.loads, seg.read_bytes().splitlines()))
    assert (
        f["scene"] == case
        and f["source"] == rows[0]["source_commit"] == sha
        and rows[-1][0] == "close"
    )

    def typed(kind):
        fields = rows[1]["fields"][kind]
        return [
            dict(zip(fields, r, strict=True))
            for r in rows
            if isinstance(r, list) and r[0] == kind
        ]

    steps = typed("step")
    pre = [r for r in steps if r["usec"] < s][-1]
    window = [r for r in steps if s <= r["usec"] <= end]
    assert len(window) == f["physical_steps"] and all(
        r["step"] == r["manual_steps"]
        and (r["session"], r["epoch"], r["physics_world"])
        == (pre["session"], pre["epoch"], pre["physics_world"])
        for r in window
    )
    assert all(
        b["step"] == a["step"] + 1
        and b["usec"] - a["usec"] == b["gap_usec"]
        and b["native_tick"] >= a["native_tick"]
        and b["fixed_delta_sec"] == a["fixed_delta_sec"]
        for a, b in zip([pre, *window], window)
    )
    assert (
        f["hidden_draws"] == 0
        and len(f["samples"]) == f["sampled_draws"]
        and all(r["visible"] for r in f["samples"])
    )
    draw = [r for r in typed("draw") if s <= r["usec"] <= end]
    c = json.loads(contact.read_bytes())
    assert (
        c["source"] == sha and c["pass"] and all(v == 0 for v in c["missing"].values())
    )
    last = first = None
    repeats = []
    for ray in c["trace"]:
        r = dict(zip(c["trace_columns"], ray, strict=True))
        assert (
            r["presented"]
            and r["reason"] == "completed_physics"
            and r["shown_step"] <= r["step"]
        )
        if last is None or math.dist(r["shown_xy"], last["shown_xy"]) > 0.01:
            first = r
        elif (
            r["step"] > first["step"]
            and (dist := math.dist((r["x"], r["y"]), (first["x"], first["y"]))) > 0.1
        ):
            repeats.append(
                dict(
                    physical_step=r["step"],
                    shown_step=r["shown_step"],
                    previous_shown_step=last["shown_step"],
                    elapsed_usec=r["clock_usec"] - first["clock_usec"],
                    body_travel_cells=round(dist, 6),
                )
            )
        last = r
    assert (
        len(repeats) == c["timing"]["repeat_while_moving"]
        and all(r["shown_step"] == r["previous_shown_step"] for r in repeats)
        and c["timing"]["stale_moving_draws"] == 0
        and c["timing"]["catchups"] == 0
    )
    report["cases"][case] = {
        "hashes": {p.name: digest(p) for p in (receipt, seg, contact)},
        "patrol": {
            "elapsed_usec": f["elapsed_usec"],
            "steps": len(window),
            "steps_per_second": round(len(window) / sec, 3),
            "sim_seconds_per_second": round(
                len(window) * window[0]["fixed_delta_sec"] / sec, 4
            ),
            "native_tick_delta_across_step_samples": window[-1]["native_tick"]
            - pre["native_tick"],
            "draws_with_visible_pilot": f["sampled_draws"],
            "physical_intervals_ending_in_patrol": gaps(
                [r["gap_usec"] for r in window]
            ),
            "draw_intervals_entirely_in_patrol": gaps(
                [b["usec"] - a["usec"] for a, b in zip(draw, draw[1:])]
            ),
        },
        "contact": {
            "draws": c["draws"],
            "missing": c["missing"],
            "timing": c["timing"],
            "repeated_accepted_step": repeats,
        },
    }
report["scope"] = (
    "Each completed Rapier interval ends inside the original timed patrol. Renderer gaps use strictly internal delivered draw callbacks. Contact repeats compare the displayed completed pose with the live body sampled after the draw. The trace does not establish ordering within each inter-callback interval or display scanout. These single-source observations do not establish comparative non-regression."
)
expected = json.loads((root / "cc82-fire-and-contact.json").read_bytes())
if report != expected:
    raise SystemExit(
        "Fire-on results or raw input digests differ from the published audit."
    )
print("Both patrols and both contact courses match the published measurements.")
