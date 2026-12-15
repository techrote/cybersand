---
title: PixelTanks inclined track runs for bank and step climbing (TRACKED-GROUND-003)
status: Current
document-kind: guide
scope: Why raycast crawlers overturn or stall at banks, the opt-in inclined front/rear track runs, their control, budget, persistence and evidence
canonical-for: [pixeltanks-tracked-ground-003]
last-reviewed: 2026-12-15
related-documents: [owner-playthrough-refinement-001.md]
---

# PixelTanks inclined track runs (TRACKED-GROUND-003)

**Draft/HOLD.** Base: #1025 head `a0b19ce5944ef4be9ab6a0dd04d975d7e0b21726`
(tree `67d958b9c47ca6cece075af281172de5f9bdcb05`). The behaviour is GDScript only and
**off by default**. Native runtime, soil laws, motor ratings, station geometry, saves
written with it off, and every existing route are unchanged. The retained #983 Scout and
Mammoth failures are reproduced and kept as the off reference. Evidence:
[record](../audits/pixeltanks-tracked-ground-003/README.md).

> **Superseded in part by [TRACKED-GROUND-002](pixeltanks-tracked-ground-002.md)
> (2026-12-15).** The runs described here applied force in Rapier but never reached the
> native terrain adapter. A loose bank therefore held them without yielding. They also
> skipped the support multiplier and bearing suppression.
> TRACKED-GROUND-002 couples them to the soil within the six-station seam and corrects
> the persistence defect. The results below are kept unchanged as the #1030 record. The
> Scout bank gain here depends on that bypass.

## Measured cause

On the original Granular Laboratory route (1024 × 512, raycast virtual tracks, brake 120,
drive 0.65 for 1,140 and brake 180 turns at 1/60 s, one worker), the baseline reproduces
the retained table: Scout reaches x 148.9 and overturns (3.14 rad), Mammoth stalls at
145.9 (0.85 rad), Centipede reaches 443.7 and Excavator stops at 122.3.

Per-station rows (`godot/track_lab/models/raycast_track.gd`) show why:

* Drive traction acts at ground contacts below the centre of mass. Acceleration squats
  Scout about 4° nose-up and moves load rearward even on flat ground.
* The model's only supports are struts pointing down from the hull. When the nose meets
  the 18-cell sand bank, the front struts hit the face, whose normal is refused as a wall
  (`normal·up < 0.25`). The front stations fall to **zero** load.
* With only the rear stations pushing under full motor torque, Scout pitches at about
  −1 rad/s until it overturns. Mammoth wedges at about −48° with slip ≈ 1.0. A real track
  carries load on its inclined front run against the face.
* Centipede succeeds because its hinged front section can rise onto the bank.

## The control: inclined track runs

`approach_run` (0–1; 0 = the original model) adds one contact per end. A ray leaves the
front (or rear) strut mount at `approach_angle` below the hull axis (default 40°). Its
rest length is `approach_reach` (default 1.0) × the flat-ground distance at the loaded
static ride height:

    e_eq = rest − (m·g / n) / k          d_flat = (e_eq + r) / sin θ          d_rest = reach · d_flat

At reach 1.0 the runs meet level ground with zero load. They take load only when the hull
squats or pitches, or when a bank or step lies ahead or behind. The admitted face must
oppose the ray (vertical banks included, ceilings refused). Load is a passive
spring/damper with stiffness and damping = strength × the station values. Traction runs
along the face: forward-up at the front, and backward-up at the rear, where the belt sign
flips so reversing climbs a face behind.

The runs are resolved inside the **same load-share budget** as the stations: each
contact's force limit is the rated maximum × its share of total load, then the power
limit and friction (μ·load) apply. Total traction therefore cannot exceed the rated track
force. No torque, energy or stabiliser is added, and no pose or terrain is supplied.

**Controls.** The Workshop gains a compact **Track runs** toggle beside Terrain assist,
shown for the raycast architecture. The HUD shows `Track runs · load N`, and the overlay
draws loaded runs in orange (normal and traction arrows). Code:
`vehicle.set_approach_run(0..1)`. Definitions may author `approach_run`, `approach_angle`
(15–75°) and `approach_reach` (0.6–1.25). The live strength is explicit vehicle state:
continuation writes it only when it differs from the authored default, and restore
validates it. Other architectures refuse it.

## Results

Granular Laboratory, Scout (three alternating pairs, plus 4 workers; outcomes bit-identical):

| | Off | Runs 1.0 |
|---|---|---|
| Furthest / final x | 148.9 / 108.5 | **440.0 / 439.3** |
| Peak pitch | 3.14 rad (overturn) | 0.83 rad |
| First 1-second stall | turn 562 | none |
| Wall s per simulated s | 0.072–0.077 | 0.100–0.116 (climbs and moves sand for the whole route) |

Reach sweep at strength 1.0 (furthest x): Scout 215.5 / 440.0 / 524.5 at reach
0.85 / 1.0 / 1.1. Mammoth 157.8 / 205.3 / 212.2. Centipede 435.6 / 465.2 / 475.1.
Excavator 121.3 / 118.5 / 116.5.

Owner Workyard: forward 0.65 for 1,500 turns over the borrow bank, steps and loose bed,
then reverse 1,500.

| Vehicle | Forward max x (off → on) | Reverse back to | Peak pitch | Stalled turns fwd / rev |
|---|---|---|---|---|
| Scout | 254.8 → **745.4** | 244.2 → **49.0** | 98° → 33° | 621/1497 → 3/3 |
| Mammoth | 253.1 → 267.6 | 34.0 → 36.4 | 46° → 29° | 443/756 → 753/619 |
| Centipede | 617.1 → 614.6 | 70.0 → 65.9 | 38.5° → 31° | 3/4 → 3/1 |
| Excavator | 233.4 → 240.6 | 39.8 → 39.6 | 10° → 13° | 537/569 → 236/489 |

Mammoth still stalls at the 20-cell sand bank. That is a **rating** limit, not contact
geometry: its rated track force is 4,600/6 ≈ 767 against an assembly weight of about
2,800, so F/W ≈ 0.27. The bank's ~26° faces need sin θ ≈ 0.45. The runs reduce its pitch
but do not, and should not, supply missing power. Excavator's Granular failure is its
extended tool meeting the bank, so the runs do not change it.

On identical motion before any run engages, the two extra rays cost about 0.004–0.08 ms
per coupled turn (locomotion stage; the step is about 1–2 ms).

## Limits and next steps

* Off remains the default; the original Scout and Mammoth failures are unchanged with it
  off.
* Mammoth's bank needs a rating or ballast decision (owner); it is not a contact defect.
* Loaded excavation is unchanged with runs off. With runs on it was not separately
  qualified (see the record).
* Graphical play, frame cost, Windows and owner acceptance are not covered here. The
  sampled and linked-track architectures are untouched.
