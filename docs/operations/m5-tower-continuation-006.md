---
title: Fragmentation Tower jam response (M5-TOWER-CONTINUATION-006)
status: Current
document-kind: guide
scope: Why the ObjectShard M5 Fragmentation Tower holds at native tick 83-85 for every segment count, the opt-in Jam response (contact arrest, grain arrest and discretization admissions), the unchanged reference, controls, costs and remaining limits
canonical-for: [m5-tower-continuation-006, tower-jam-response, contact-arrest]
last-reviewed: 2026-12-15
related-documents: [owner-playthrough-m5.md, ../audits/m5-tower-continuation-006/README.md]
---

# Fragmentation Tower jam response (M5-TOWER-CONTINUATION-006)

**Draft/HOLD, opt-in.** Base: published combined `be51b82d939682c38842fb4282a94ace60223802`
(#1037). The new **Jam response** setting defaults to Off. With Off, the base and this
branch produce bit-identical Tower results at every segment count. Native source changes are
listed under [protected source changes](#protected-source-changes). Nothing is published or
relabelled, and no Workbench Split file is touched (FRAGMENT-CONTINUITY-005, #1038, is not
in this base). Evidence: [M5-TOWER-CONTINUATION-006 record](../audits/m5-tower-continuation-006/README.md).

## What holds and why

Route: Destruction Workshop > Fragmentation Tower > cut source 2 and release compact,
then cut source 6 and release native. The run holds at the first refused motion segment.

| Segments | Hold tick | First refusal | What actually happened |
|---|---|---|---|
| 1 | 83 | `claim_already_penetrated` | A RedBrick debris grain already overlaps full body 2's *starting* pose by 0.19 px. It was not in body 2's previously accepted occupancy. |
| 2 | 83 | `contact_sweep_budget` | Body 2, spinning at 12 rad/s, grazes a grain. Conservative advancement creeps to a gap of 6×10⁻⁹ px and runs out of its 128 steps. |
| 4, 8, 16 | 85, 84, 83 | `contact_chain_destination_unavailable` | The rotated compact body falls at about 146 px/s onto a heap of moving grains lying on body 2. See below. |

**The packed jam.** The contact normal is (−0.43, 0.90), and a grain may only be pushed
along a cardinal direction facing away from the body.

- **Down:** the push is blocked after 3–5 grains by body 2 underneath.
- **Left:** the push was first blocked by cells reserved by an earlier chain in the same plan.
- **Reordered:** planning this contact first shows that left also ends at body 2.

So reservation order was a secondary effect. The primary cause is a true packed dead end:
the falling block wedges grains against a supported body. The diagnostic `chain` record
(directions, stop reasons, margins and an 11×11 occupancy map) now shows this for every
refusal of this kind.

## Jam response (opt-in)

The setting is in Destruction Workshop > settings > **Jam response**:

- **Off** (default) is the unassisted reference and keeps every refusal.
- **Arrest** stops a jammed body.
- **Bounce** is the same arrest with restitution 0.35, a livelier rebound.

Scripts can call `ObjectShardOwnedSession.set_contact_arrest(enabled, restitution)`. Native
code exposes `Coordinator::set_contact_arrest` and `object_shard_set_contact_arrest`. The
setting changes only between segments.

When the option is on:

1. **Contact arrest.** A protected contact has no admissible chain (packed jam), or its push
   cannot be put on the native velocity lattice without tension or energy gain. In that case
   native code accepts the owner at its **exact previous accepted pose**. It applies a finite
   contact impulse at the grain with the chosen restitution and Coulomb friction (μ 0.6, at most
   0.6 times the normal impulse). It then plans the whole cohort again from scratch under the
   unchanged rules. Limits:
   - At most 4 owners per segment, and each owner at most once.
   - If an owner is arrested again in the very next segment (a persistent jam), it is brought
     fully to rest so it cannot store velocity it cannot use.
   - Velocities are rounded toward zero until stored kinetic energy cannot exceed the
     submitted energy.
2. **Restoring the pose.** The Godot owner restores the transform it recorded before the step
   (compact bodies use the native adapter's previous completed transform). The origin must match
   exactly, and the rotation basis within 1×10⁻⁵ (the backend rebuilds the binary32 basis from
   its stored angle). It then sets the velocity and acknowledges. The receipt is
   `native_motion_response_required` with `pose_rewind: true`, the submitted pose and the arrest
   impulse and energies.
3. **Grain arrest.** During the native tick, a debris grain can be refused in two ways:
   - its sweep meets two different owners at the same instant (`native_contact_incompatible_tie`);
   - its reciprocal impulse would gain energy on the lattice (`native_contact_quantized_energy`).

   In either case the grain stops in its last clear cell through the lane's ordinary static-hit
   response: velocity zero, support derived as usual, and no impulse to any owner.
4. **Discretization admissions.**
   - **Grazing sweep:** conservative advancement may continue up to 1,024 steps (reference 128).
     If it still exhausts within 0.05 cell of contact, the contact is placed at its proven-separated
     frontier. This can only make a contact earlier.
   - **Embedded grain:** a grain embedded at most 0.5 cell in a starting pose becomes a time-zero
     contact along its minimum-overlap normal. The ordinary chain push must still eject it, or the
     cohort is refused.
5. **Reorder.** A contact blocked only by an earlier chain's reservation may be planned first,
   with at most 2 full replans.

It never deletes or overwrites matter, permits penetration, unbinds ownership, bypasses a
refusal it cannot resolve, freezes the scene, special-cases a scene, or raises the shared
probe budget. Anything still unresolvable keeps its explicit native refusal.

## Results (Linux, 360 continuation intervals)

**Off**, the reference, holds at ticks 83 / 83 / 85 / 84 / 83 for segments 1 / 2 / 4 / 8 / 16.

**Arrest and Bounce both complete all 360 intervals at all five segment counts** (to tick 361):

| Segments | Arrest: arrests | Arrest interval p50 / p99 / max | Bounce: arrests | Bounce interval p50 / p99 / max |
|---|---|---|---|---|
| 1 | 561 | 6.1 / 9.1 / 9.6 ms | 263 | 5.8 / 8.7 / 9.0 ms |
| 2 | 5 | 6.1 / 10.1 / 10.9 ms | 19 | 5.8 / 10.8 / 12.6 ms |
| 4 | 1,258 | 12.6 / 18.1 / 25.6 ms | 2 | 8.0 / 13.0 / 15.7 ms |
| 8 | 4,248 | 22.5 / 29.6 / 39.2 ms | 2,057 | 19.5 / 26.4 / 27.5 ms |
| 16 | 2,605 | 26.7 / 45.5 / 51.6 ms | 119 | 19.2 / 34.9 / 36.4 ms |

- **Unchanged before the jam.** Off and on are bit-identical until the first jam (82–84 intervals),
  at the same cost, for example 7.6 vs 8.0 ms p50 at 4 segments.
- **Settles.** Full-body kinetic energy ends at about 0 in every run. The exception is Arrest at
  1 segment, which is still oscillating at the end (0.47).
- **Deterministic.** Repeat runs and 1 vs 4 native workers give identical final state hashes.
- **Comparators unchanged.** Recut commits both receipts at all seven delays (1–600), with the
  option off and on. Footing and Acid give identical final hashes off and on. A perturbed Tower,
  with 20 intervals between the two releases, never jams and gives identical hashes off and on.

**Tradeoff.** A body resting on a jam is re-arrested every segment, costing one extra plan each
time. Intervals that contain arrests cost more, for example 38.0 vs 23.1 ms p50 at 16 segments
in Arrest mode. Bounce usually settles with far fewer arrests and is the cheaper default if the
option is promoted. Arrest is the calm look, Bounce the lively one.

## Physics honesty

- **Energy.** An arrest, grain arrest or absorb never increases kinetic energy. Each arrest
  records its impulse and energy before and after.
- **Momentum.** Arrests are not conserved locally: the supported jam (the heap and the body under
  it) absorbs the impulse. The same holds for grain arrests and absorbs.
- **Position.** The rewind returns the body by at most one segment's motion (≤ 0.6 px at 4
  segments and 146 px/s), plus ≤ 1×10⁻⁵ rad of basis rounding.

## Protected source changes

- **Native core.**
  - `object_shard_coordinator.{hpp,cpp}`: chain trace, arrest, reorder, admissions and metrics.
  - `object_shard_native_contact.hpp`: sweep iteration cap, touch skin, last-gap evidence.
- **Debris lane.**
  - `tools/objectshard_m5/native_debris/world_lane.hpp`: opt-in owner tie arrest, absorb, counters.
  - `owner_contact.hpp`: the `absorb` disposition.
- **Extension.**
  - `mechanical_native_interval.inc`: response rows, arrest-only responses.
  - `object_shard_m5_adapter.inc`: previous compact transform, rewind readback.
  - `object_shard_m5_native_boundary.inc`: split predicates, absorb, lane flag.
  - `cyber_object_shard_m5_state.hpp`, `cyber_native_cell_world.{hpp,cpp}`: setter and status.
  - `cyber_object_shard_lab.cpp`: diagnostics.
- **GDScript.** `object_shard_owned_session.gd`, `mechanical_interval_session.gd` (pre-step hook,
  constraint diagnostics) and `object_shard_m5_destruction_lab.gd` (picker).
- **Tests.**
  - `native/tests/test_object_shard_contact_arrest.inc`
  - `godot/tests/test_object_shard_m5_tower_jam_response.gd`

## Limits

- Windows/MSVC, GUI and hosted CI were not run. No binary is published.
- Persistent jams cost one extra plan per segment while the body rests. A sleep hand-off for
  arrested resting bodies is a possible follow-up.
- Mirrored layouts are not offered by the gallery and were not tested.
- Off remains the default and the reference. Promoting a mode is an owner decision.
