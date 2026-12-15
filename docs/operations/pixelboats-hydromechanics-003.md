---
title: PixelBoats hull-mask Water transport ledger (HYDROMECHANICS-003)
status: Current
document-kind: guide
scope: What pays for the energy and momentum when the moving hull mask relocates Water, measured on matched paired runs; the read-only mask-transport instrumentation and replay probe; the rejected opt-in energy exchange and its evidence
canonical-for: [pixelboats-hydromechanics-003, mask-transport-ledger]
last-reviewed: 2026-12-15
related-documents: [pixelboats-hydromechanics-002.md, ../audits/pixelboats-hydromechanics-003/README.md]
---

# PixelBoats hull-mask Water transport ledger (HYDROMECHANICS-003)

**Draft/HOLD.** Base: admitted `31eff9fb5c7d815a0daf17fab2c69552552138ad`. This adds
**read-only evidence only**: no Water law, solver default, force model, save field or
owner control changes. With the instrumentation built in, matched v1 and v2 runs
reproduced the committed base runtime's World hash exactly. The 1,200-tick baselines
reproduce HYDROMECHANICS-002's published values to every digit shown. The opt-in exchange that was tried is
**not** in the product (see [Rejected](#rejected-opt-in-mask-exchange)).
Evidence: [record](../audits/pixelboats-hydromechanics-003/README.md).

## Question and answer

**What pays when the moving hull mask relocates Water? Nothing.**

- **No reaction.** In the ordinary Workbench route, `CyberNativeCellWorld::reconcile_overlap`
  moves each swept Water cell to an ejection target or launches it as spray. It books no
  reaction for Water. The legacy per-cell displacement impulse is skipped for granular-load
  materials, which include Water. It was 0 in both v1 and v2 in every run.
- **Unpaid lift.** Relocated Water rises on average **3.25 cells** (v1 Inlet Runner) to its
  target. That is **2,000–4,000/s** of unpaid potential energy late in the run (units: cell,
  s, Rapier mass; Water mass per full cell 0.02, g = 156). This exceeds the hull's own
  mechanical energy, which is a few hundred units.
- **Unpaid spray.** Spray launches add **about 150,000–640,000 kinetic-energy units per
  20 s**, computed from launch speed in cells/tick ×60. Nothing pays for these either, since
  `reaction_gain` is 0.
- **No momentum.** Relocation is a teleport: the moved cell carries no velocity. **The model
  has no momentum for mask transport**, so none is exchanged.

**Relocation lift is not a physical displaced-Water rise.** In real hydrostatics, buoyancy
already pays for displaced Water: buoyancy work equals −ΔPE of the displaced Water. Charging
the hull for relocation lift would therefore double-charge buoyancy. What the cellular route
gets wrong is the *phase*: relocation lift leads the buoyancy response by **22–38 ticks**
(r ≈ 0.6–0.75), and heave leads buoyancy by **6–11 ticks** (HYDROMECHANICS-002 measured
6–14).

## Measured split (matched paired runs, 1,200 ticks at 1/60 s, Mechanical Basin, ordinary Wave Flow)

| Effect | Measurement |
|---|---|
| Static surface noise | Hull parked dry (wet area 0): late gauge std 1.0–1.2 cells. With a floating hull: 1.0–5.3, highest beside the hull. |
| v1 / v2 contact bias | Non-hydro response impulse in v1: (−21.8, +164.5)/s Inlet Runner, (−12.0, +206.1)/s platform → drift −42 / −20. In v2: ≈ (0, 0) → drift +42 / −9 (current). |
| Mask transport | Lift per unit relocated Water: 3.25 cells (Inlet Runner v1). Late relocation ΔPE: 3,840/s (v1), 2,028/s (v2), 3,431/s (platform v1), 1,985/s (Hybrid). Refused targets: 20,000–54,000 per run (Water left overlapped). |
| Feedback latency | Relocation lift → buoyancy 22–38 ticks; heave → buoyancy 6–11 ticks. |
| Hull response (late buoyancy work) | +2,186/s (Inlet Runner v1, negative damping), +513/s (v2), −2,025/s (platform v1), +4/s (Wave Hybrid). Same sign pattern as HYDROMECHANICS-002. |
| Stage cost (median per step) | Native Water tick 6.8 ms of 9.0 ms total; coupling prepare (mask raster and relocation) 0.19–0.29 ms; response apply 0.6 ms; Rapier and controller 0.6 ms. Wave Hybrid: native 12.2 ms. Headless, so no presentation. |

**Water energy ledger.** The stored-Water potential energy summed over the basin is **not a
closed ledger** with spray or spill on. Cell-stored Water quantity varies by 60–330 cells as
parcels leave and return, even in the dry basin. Treat Water ΔPE rates as indicative only.

## Rejected: opt-in mask exchange

One bounded opt-in exchange was implemented and qualified on 186 matched runs:
- 3 start-position seeds per arm;
- Inlet Runner and platform, v1 and v2;
- neutral, throttle and coast;
- Inlet Runner v1 also loaded, offset cargo (ballast 1, trim +0.8), disturbance, Wave Hybrid
  and bow-rise 2.5.

It charged the hull a fraction k of the relocation ΔPE through a passive, capped impulse.

1. **Along the full relative velocity (first form):** it cut throttle travel from 72 to
   55 cells (−25%) and top speed from 30.2 to 22.0. It also dragged the hull along currents,
   giving neutral drift of +108 cells: free motion in the world frame. **Rejected.**
2. **Heave only (second form):**
   - Alone, it was worse than flotation calm 0.4 in every scenario.
   - Combined (calm 0.4 + exchange 0.25), it helped the Inlet Runner (for example throttle:
     heave 1.47, peak 2.91, 94.9 cells against calm 0.4's 2.42, 4.76, 80.9).
   - **Calm 0.8 alone does the same or better** (Inlet Runner throttle 1.65, 3.04, 91.6;
     platform throttle 1.45, 3.84, 112.3; platform neutral 2.66, 4.25 vs 3.24, 6.50).

   It adds no demonstrated value beyond the existing, simpler control. **Not shipped.** The
   exact patch and its 112-check unit contract are retained as
   [rejected evidence](../audits/pixelboats-hydromechanics-003/rejected-mask-exchange.patch.txt).

No arm meets all the preregistered absolute neutral limits: 1.5-cell heave, 4 cells/s peak,
0.08 rad pitch and 10-cell drift. Pitch and v1 drift are never met. Those failures remain
visible.

## What is in this change

- **Native instrumentation (diagnostic only).**
  - Each coupling-packet row gains `mask_transport`:
    - relocations, relocated quantity, lift, shift and distance;
    - refused targets;
    - spray launches, quantity, lift, kinetic energy and momentum;
    - legacy displacement applied or excluded.
  - New `CyberNativeCellWorld.diagnostic_water_moment(region)` returns stored Water
    quantity and its y-moment.
  - Neither changes any state or force. Matched-run hashes are identical to the committed
    base runtime.
- **Probe.** `godot/tests/probe_pixelboat_mask_transport.gd` (observation only) logs per
  tick:
  - hull state;
  - the response wrench split into buoyancy, resistance and displacement;
  - mask transport and work proxies;
  - Water gauges and the Water moment;
  - per-stage wall time.

  It takes `HYDRO3_*` environment inputs (vessel, model, start, mass, ballast/trim, drive
  window, disturbance impulse, native option overrides such as Wave Hybrid, and the existing
  calm, calm-pitch and bow-rise assists).

**Reproduce one arm:**

    HYDRO3_VESSEL=pixelboat_motor HYDRO3_MODEL=wet-surface-v1 HYDRO3_DRIVE=300:600:1 \
      HYDRO3_CALM=0.8 HYDRO3_OUTPUT=out.json \
      godot --headless --path godot --script res://tests/probe_pixelboat_mask_transport.gd

## Next steps (not done)

- **Phase-correct coupling:** an immediate hydrostatic share for Water displaced this tick,
  balanced against the later gauge response. It changes native coupling and needs its own
  review. HYDROMECHANICS-002's lead compensator on the gauge alone did not help.
- **Flotation calm default:** calm 0.8 is the strongest measured lever here. Whether to make
  it a default is an owner feel decision; it reduces heave without throttle loss.
- **Not covered:** an amphibious hull (PixelTanks amphibious uses a different
  terramechanics route), Fast Lip, Windows and GUI frame cost.
