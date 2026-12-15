---
title: Wave Hybrid discharge, plughole jets and the drain slot (DISCHARGE-005)
status: Current
document-kind: guide
scope: Why Wave Hybrid pours a wide curtain but throws upward jets and fans at plugholes and brinks, the opt-in drain slot that removes them, its profile, costs, tradeoffs, rejected alternatives and reproduction
canonical-for: [wave-discharge-005]
last-reviewed: 2026-12-15
related-documents: [../architecture/wave-flow-v1.md, water-dynamics-evaluation.md, wave-hybrid-phase4-admission.md, ../audits/wave-discharge-005/README.md]
---

# Wave Hybrid discharge (DISCHARGE-005)

**Draft/HOLD.** Base `01433319c1e34079f2d46ea3a27ea1d2f4bc7860` (main after
#1027). It is opt-in and off by default. Profile 12, every default and every
existing hash are unchanged. No runtime is published. There is no PressureFlow
change, no #45 implementation and no change to the #95 constraints. Evidence is
in the [DISCHARGE-005 record](../audits/wave-discharge-005/README.md).

## What the owner saw, reproduced

Integrated app 47187adf, Water Lab → *Wave Hybrid showcase · 1024²*:

- **Raw Wave (spill off) ×2:** keeps a steep waterwall and a smooth plughole.
- **Hybrid ×2:** pours a thick curtain with real drawdown, but throws a
  transient upward spike at the lip and a disturbed plughole.

The native bench builds the same 22 authored edits. A headless Workbench
readback confirmed every applied Wave, spill and Hybrid value:
- Raw ×2 is profile 11 with 2 rounds per tick.
- Hybrid is profile 12.

It reproduces both observations. At tick 300 a needle of Water stands up to
120 cells above the reservoir surface beside the brink. Over the plughole a jet
rises up to 178 cells above the tank surface, and feather-shaped fans spray up
to 136 columns wide below the hole.

## Why

The mechanism has two stages, both established with native dumps of mass,
sideways velocity `vx` and the falling flag.

1. **Opposed brink carry at a drain.** Hybrid hands the brink's face velocity
   to Water poured into open air (`carry`). At a 4-cell plughole both sides are
   brinks. The left half of the falling column carries about +16/256 cell per
   round and the right half −8 to −21. Falling Water moves sideways by
   donor-cell transport and only merges momentum where cells meet. So the two
   halves keep opposite speeds, cross below the hole and leave as diverging
   sheets: the fans.
2. **Credited overfill climbs.** A falling receiver moving away from the brink
   may accept up to its own mass again as throughflow credit. The receivers
   hold up to about 2 cells of Water: 300–433 units were seen against 255.
   When that Water lands on the shelf or pool it becomes a supported stack, and
   the column pass carries the excess up the stack. Beside the brink the stack
   grows into the standing needle. Under the plughole it rises through the hole
   into the tank and out of its surface as the jet.

Controls that identify the cause:
- `carry=0` removes every needle and fan, but also the drawdown.
- Strong falling drag (32/256) collapses the fans but chokes the curtain.
- Removing the falling-receiver credit removes the jets but slows both drains.

## The drain slot

`WaveHybridConfig::slot` (0–32, default 0). Brink carry applies only to a pour
into **open air**. The flux pass walks at most `slot` cells along the
receiver's row in the pour direction. If the run meets resting Water, a solid or
an unknown neighbour within that distance, the pour is a drain and keeps no
sideways speed. Without that speed there is neither credit nor crossing, so the
jets and fans disappear, while an open ledge still throws its pour outward.

- **Exact recovery:** slot 0 is the #1015 law byte for byte. It is hashed only
  when nonzero, and all ten reference hashes (fixtures, mirror and variants) are
  unchanged.
- **Determinism:** the walk reads only start-of-round meta. Results are
  identical for 1, 2, 4 and 6 workers, with edits and a paused region.
- **Cost:** one bounded row walk per brink face that pours. No allocation and no
  new pass.
- **Persistence:** Wave tuning is session-only in authored saves, and Hybrid
  remains format 0. Both Hybrid profiles refuse exact live voyage/continuation
  saves; the new option does not make their velocity sidecars serializable.
  Existing voyage files remain intact. Propagating a construction option is not
  proof of a supported voyage format.

### How to use it

- **Profile 13:** Water Lab → Solvers & scenes, profile **Wave Hybrid · smooth
  drains (DISCHARGE-005)**. This is profile 12 with slot 8. Stage, then Load /
  reset scene.
- **Any Hybrid selection:** Wave tuning → **Drain slot** (0–32) beside the
  spill controls. It is staged only while Hybrid transport is on and is read
  back as `hybrid.slot`.
- **Option key:** `workbench_wave_hybrid_slot` (native refuses it without the
  Hybrid).

Slot 8 is the chosen value. The showcase plateaus from 6 to 32; 4 still leaves
a wider stream. Slots wider than a real outlet's lip treat it as a brink again.

### Integrated profile and save boundaries — 15 December 2026

Current UI preparation starts at `codex/admit-drain`
`76cd2ad747058091cce469d36d73ba3c72c64f9b`. The local GDScript delta changes no
native source, extension, default law, save schema or existing deadline. The
current population has 14 distinct profiles, with historical indices 0–12
retained; the original headless profile tape remains 16 executions. The new
transition controls live in the separate drain-slot test rather than replacing
that tape. Graphical receipt/campaign registration is a separate integration
change; historical profile populations and receipts keep their original scope.

PixelTanks consumes the shared profile list. Its adapter now maps profile 13 to
the same Hybrid bundle plus slot 8, with parcels and Ballistic release off. It
admits only an integer slot 0–32 accompanying enabled Wave, Hybrid and Waterwall
spill; unknown options and wrong types still refuse before native construction.
Profile 12 retains its original absent-slot request. Actual applied Hybrid and
slot readback, conservative ticks and unsupported-save flags are required by the
extended PixelTanks configuration regression.

Shared staging treats Fast Lip and non-Wave profiles as complete selections:
they clear the Hybrid toggle and its dormant slot. A profile-13 request cannot
revive when returning through FreeMass/PressureFlow to Fast Lip. Staging still
does not replace the live World. Revert restores the applied slot, and refuses
an enabled-Hybrid readback with a missing, malformed or out-of-range slot before
changing any requested value; an older pinned runtime is not evidence that the
slot is zero. **Reset Wave defaults** retains its original narrower scope: base
Wave tuning only, with spill/Hybrid and its slot separately selected. Revert is
the action that restores all applied values.

The ordinary PixelBoats save action now names the unsupported applied Hybrid
law before pausing, queuing a checkpoint or doing file I/O. It uses applied
native readback, so an unapplied Hybrid draft cannot block a supported ordinary
Wave voyage. The cumulative vehicle control regression requires a previously
written fixture file to remain byte-identical after refusal, with owner
generation, published tick and pause state unchanged. Native format-0 refusal
remains authoritative; no serialization workaround or migration is added.

Feasible local validation uses official Godot
`4.7.stable.official.5b4e0cb0f` console SHA256
`d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c`,
headless in an external minimal project with isolated APPDATA/LOCALAPPDATA and
no native or Rapier extension. Selected production staging/Revert/save methods
and metadata are copied verbatim; native policy admission, gameplay-default
lookup and presentation refresh are explicit stubs. Its 34 controls pass for
profile cleanup, pending-Apply refusal, slot Revert/Reset, incomplete readback,
adapter type/range/dependency refusal and early voyage refusal. This is a
GDScript control check, not native solver, full application or owner acceptance.
Two initial probe-construction failures (a missing stub method and incomplete
stub Workbench) remain retained separately; neither is a product result.
The probe and source-method custody are retained outside the checkout under
`Consolidation-001/drain-ui-readers-20261215`.

The new source-matched extension is not yet available for these local controls.
`test_wave_hybrid_drain_slot`, `test_cumulative_water_configuration` and
`test_cumulative_vehicle_water_controls` still require complete execution with
it, including actual profile-13 native admission, Apply, conservation, Revert,
Fast Lip recovery and file-preserving save refusal. Existing tests, scientific
predicates, default settings and runtime/owner HOLD remain unchanged.

## Off/on comparison (showcase, 900 ticks, 6 workers)

| | Raw ×2 | Hybrid (slot 0) | Hybrid + slot 8 |
|---|---:|---:|---:|
| Reservoir half-drain (ticks) | never | 560 | 530 |
| Lip rise above reservoir surface (max cells) | 0 | 167 | 7 |
| Jet above plughole tank surface (mean / max cells) | 1.4 / 5 | 30.9 / 178 | 1.5 / 7 |
| Plughole surface roughness (RMS cells) | 0.49 | 0.59 | 0.23 |
| Stream and fan width below the hole (columns) | 32 | 136 | 45 |
| Plughole outflow (cells per tick, ticks 100–500) | 11.9 | 26.6 | 14.7 |
| Outflow jitter (tick to tick RMS) | 3.2 | 5.1 | 2.6 |
| Mass drift | 0 | 0 | 0 |

**How it looks.** The wide, thick curtain and reservoir drawdown stay. The
plughole tank stays calm, with a straight stream onto a flat shelf pool, and the
spike at the lip is gone. See `showcase-overview.png` and `plughole-detail.png`.

**Tradeoff.** The plughole drains at about Raw Wave speed (14.7 against 26.6
cells per tick). On the 4-cell drain fixture the half-drain rises from 510 to
910 ticks. Hybrid's faster drain was produced by the same credited sideways
momentum that made the jets. For a lively, exciting drain keep profile 12 or
slot 0; both are a click away. A faster vertical start (`launch=64`) recovers
part of the speed (half-drain 840) and narrows the stream, but thins the curtain,
so it is a documented tweak, not part of profile 13.

**Elsewhere** slot 8 is neutral:
- **Ledges:** deep (430 ticks) and shallow (590) half-drains are unchanged.
- **Tank:** the returning-wave envelope is identical.
- **Communicating vessels:** they still equalise at tick 960.
- **Wedge, ramp:** wedge serration is unchanged and the ramp stays still.
- **Lab ledge and your canvas:** `lab006` moves 320 → 330 ticks and the owner
  canvas 420 → 430.

## Cost

Median of three alternated repeats, ms per completed tick:

| Fixture | Raw ×2 | Gameplay (parcels) | Fast Lip (parcels) | Hybrid | Hybrid + slot 8 |
|---|---:|---:|---:|---:|---:|
| Owner canvas, 6 workers | 7.3 | 7.7 (2,781) | 13.9 (26,064) | 28.6 | **18.4** |
| Owner canvas, 1 worker | 22.6 | — | — | 88.3 | **59.7** |
| Plughole, 6 / 1 workers | 2.35 / 5.24 | 2.42 | 3.70 | 4.24 / 8.60 | **3.63 / 6.98** |
| Showcase, 6 / 1 workers | 8.0 / 26.8 | 9.0 (3,892) | 13.6 (9,790) | 14.4 / 52.1 | 16.1 / 51.7 |
| Tank, 6 / 1 workers | 1.81 / 3.60 | 2.01 | 2.91 | 2.66 / 5.57 | 2.73 / 5.61 |
| Idle ramp | 0 | 0 | 0 | 0 | 0 |

- **Parcels:** shown in brackets as peak parcels. Neither Hybrid variant creates
  any, so its discharge needs no particle amplification.
- **Savings:** the slot cuts 32–36% from the drain-heavy owner canvas and 14–19%
  from the plughole fixture, because falling fans no longer keep chunks active.
- **Showcase and tank:** unchanged within noise. The 6-worker showcase runs
  overlap: 13.7–16.6 against 13.1–17.3.
- **Breakdown:** Hybrid's remaining cost over Gameplay on the showcase is column
  +2.7, flux +1.1 and apply+reconcile +1.7 ms at 6 workers.
- **Scope:** these are native solver ticks only; rendering, snapshot and Godot
  pacing are excluded.

## Rejected and negative results

- **Removing the falling-receiver credit:** jets go, but the plughole drains
  slower (half 750) and the curtain thins.
- **Holding landing overfill one round:** the jets mostly go and drainage stays
  fast, but the fans remain.
- **Forbidding overfill from climbing into falling Water:** the fans remain.
- **Momentum cohesion between converging falling neighbours:** a conservative
  pairwise mean. Faster drain, but no effect on the fans: they do not form
  where neighbours converge.
- **Stream-widening threshold `stream=255`:** fans unchanged, and worse jets.
- **Strong falling drag:** fans collapse, but the drawdown is lost.
- **Exact reconcile fast path** (skipping the credit when inflow fits the free
  room): bit-identical, but no measurable gain on repeated 1-worker runs, so it
  was not kept.
- **Skipping the `vx`/`vy` copy for resting columns:** upper bound only 3.5% of
  the column pass, so not attempted.
- **Pre-existing, unchanged:**
  - The Hybrid law is not mirror-symmetric. The lip needle appears in only one
    orientation, and the drain test's mirrored ledge retains 25% more Water.
  - Falling sheets still spread by diffusion.
  - Surface teeth remain under deep flow.

## Reproduction

```sh
make build/wave_hybrid
build/wave_hybrid showcase variant=hyb open=0 ticks=900 every=10 showcase=s.csv holeflow=h.csv frames=f frameevery=300
build/wave_hybrid showcase variant=hyb h.slot=8 open=0 ticks=900 every=10    # profile 13
build/wave_hybrid showcase variant=raw w.substeps=2 open=0 ticks=900          # Raw x2
make wave-hybrid-test          # 10 tests incl. 3 drain-slot tests
```

Godot: `res://tests/test_wave_hybrid_drain_slot.gd -- --workbench` (headless),
and `test_water_dynamics_profiles.gd`, which covers profiles 12 → 13 → 12.

## Handback

- **Delivered:** native law, extension knob and readback, Workbench control and
  profile, and tests.
- **Ran locally on Linux:** native Wave suites, sanitizers and focused Godot
  tests; the PR lists the results.
- **Outstanding:** hosted Native/GDExtension/Windows gates, a source-matched
  runtime build and publication by the integrator, and an owner replay on the
  Windows TITAN RTX evaluator.
