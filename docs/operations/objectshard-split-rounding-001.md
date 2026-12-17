---
title: Momentum-exact split rounding for ObjectShard chain contacts (OBJECTSHARD-SPLIT-ROUNDING-001)
status: Current
document-kind: guide
scope: The default-on momentum-exact split fallback in native_contact::quantize_chain_response for protected rubble chains, its gates, invariants, cost, controls, application A/B results and the next distinct refusal
canonical-for: [objectshard-split-rounding-001, chain-split-rounding, momentum-exact-split]
last-reviewed: 2026-12-17
related-documents: [objectshard-lever-holds-001.md, ../audits/objectshard-split-rounding-2026-12-17/README.md, ../audits/objectshard-dense-contact-2026-12-17/README.md]
---

# Momentum-exact split rounding (OBJECTSHARD-SPLIT-ROUNDING-001)

**Draft, default on, no setting.** Base `409e81e77e31ac27b0a5d3e80f23146c33b07953`
(`codex/m5-two-owner-frontier-001`). Changes
`native/include/cybersand/object_shard_native_contact.hpp`, its one caller in
`native/src/object_shard_coordinator.cpp`, a coordinator switch and metric, and
tests. `world_lane.hpp` is untouched. Evidence:
[dated record](../audits/objectshard-split-rounding-2026-12-17/README.md);
the preceding analysis is the
[dense-contact research record](../audits/objectshard-dense-contact-2026-12-17/README.md).

## Problem

When a rigid body sweeps into protected rubble, the native response first
solves the chain exactly (`chain_response_axes`), then must express every
carrier's velocity on the lattice (x quantum 60/256 cell/s, y quantum
1/64 cell/s). The incumbent tries nearest rounding and four common floor/ceil
corners (plus an opt-in half-step split with Jam response). When rubble merges
inelastically at an off-lattice common velocity, all of them can fail — one
direction adds energy, the other makes the body pull — and the interval holds
with `contact_quantization_adds_energy`. Loaded Levers at two segments held this
way at native tick 203.

## Fallback

Only after every incumbent candidate refuses for a lattice reason (`Energy`,
`BodyTension` or `ChainTension`, not `Capacity`/`Invalid`), and only when the
caller passes the continuous solver's constraint impulses:

1. Blocks are maximal runs of carriers joined by a positive solver impulse.
   Membership comes from the solver's active constraints, never from comparing
   velocities, so no tolerance is involved.
2. A block's axial lattice total is preserved exactly: its before total (its
   impulse is internal) or, when the body pushes its first member, the nearest,
   floor and ceiling of its desired total in turn (the body receives the exact
   reciprocal impulse).
3. Every member gets the floor of the block's mean and one extra quantum goes to
   the front-most members, so neighbours only separate, never close.
4. The result passes the unchanged gates: no chain tension, no tensile body
   impulse, the binary32/energy certificate. Otherwise the explicit refusal stands.

Fixed storage (one 64-entry array), O(n) per attempt, at most three extra
evaluations. `Coordinator::set_chain_split_rounding(false)` restores the
incumbent; `chain_split_roundings` counts accepted fallbacks.

## Results

- Native: contact suite 1,529 checks (witnesses W1–W6 plus a 100,000-chain
  fuzz: every incumbent acceptance byte-identical; 13,400 refusals rescued with
  exact momentum, no closing neighbours, admissible energy; zero violations),
  coordinator 563,788, Renaissance world 2,476,427, contact and chain-axes
  science oracles unchanged.
- Corpus replay (production path): real Workshop chains 48/48 (incumbent 46),
  200,000 seeded chains 199,999 (incumbent 172,915), no changed acceptance; the
  remaining one is a grazing push that still refuses.
- Cost: refused 64-carrier chains 6.7 µs worst versus 4.8 µs for the incumbent's
  failing candidates; accepted chains never evaluate the fallback.
- Application (rebuilt Linux Godot 4.7 / Rapier 0.35.2, matched fallback-off
  control): Loaded Levers at 4 and 8 segments and Tower late cuts 693/694/701
  complete with World hashes identical to the control (fallback used 0 times).
  Loaded Levers at 2 segments moves past tick 203 (fallback used once) to a
  different refusal at tick 296. Tower jam/sleep 46, lever holds 45, sleeping
  weight 75, lifecycle 114 and Rapier 11 pass.

## Next distinct refusal (not addressed)

Loaded Levers, two segments, native tick 296: `native_contact_quantized_energy`
in the extension's single-carrier owner exchange. Carrier serial 95 at
(234,158), velocity q (−132, 49 + 1/15) (−30.9, 11.5 cells/s), entry 0 at a
same-owner raster corner of lever 2 (mask 4084). That path rounds one carrier to
nearest only; its energy check refuses. It is a separate quantization site from
the chain fallback.
