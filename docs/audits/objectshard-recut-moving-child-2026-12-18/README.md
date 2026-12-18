# Recut of a still-moving child after a representation transfer (2026-12-18)

Bounded qualification pass. No production source, default, CI, merge or publication change.

## Identity

| Item | Value |
| --- | --- |
| Source | `c641a3b06` (`origin/qualification/m5-1063-1064-combined-06db879`), exact archive copy |
| Godot project | that commit's own `godot/` |
| Runtime | built from that source: `d7e5b625932c816121a231a14f4d750a5db948156ecc0ae9870b302caeeee2fb` (no scratch timers) |
| Rapier2D 0.35.2 | `e2be5d38…` |
| Godot | 4.7-stable official `5b4e0cb0…`, Linux WSL2, headless |
| Probe | `godot/tests/probe_object_shard_recut_gap.gd` (script `fd040fd5…`) |

The probe is an independent copy of that commit's `test_owner_playthrough_m5.gd`
`--case=recut` route, with two additions:
- `--recut-gap=N`: intervals between the first and second recut. The authored route uses 120.
- A bounded retry of a refused second cut: up to 24 attempts, 5 intervals apart, each refusal
  recorded.

The probe also records the second source's actual motion and the source/child pose and velocity
continuity. The original qualification gate is kept, with its tick expectation counting the
extra intervals.

## What was already covered (read first, not rerun)

The authored recut gate covers the first cut at a moving (tick 31), contacting (tick 301) and
sleeping (tick 901) compact frontier, with recut delays 1 to 600. In every case the second
recut happens 120 intervals after the first. A separate route recuts on a sleeping full-body
support.

The first uncovered boundary is **the second recut of a first-generation child that is still
moving** shortly after the first recut.

## Run

`--case=recut --recut-delay=30 --recut-gap=1 --require-corrected`, twice
(`recut-gap1-a.json`, `recut-gap1-b.json`).

1. Full body to compact transfer, then the first recut of the moving compact at tick 31. It is
   accepted and completes (39 → 19 + 9 + 9 path as authored).
2. The second recut of the 19-atom child at tick 32 (|v| about 5.4 cells/s, ω 0.97 rad/s) is
   **refused** with `micro_split_contact_report_capacity`.
   - The backend reports 32 or more contacts for the source, so not every partner can be
     certified.
   - No material is committed and nothing is left pending. This is the designed guard, and the
     UI guidance is "let the contact group separate, then retry".
3. The retry after 5 intervals (tick 37) is **accepted** on a still-moving child (14.8 cells/s,
   awake). Custody completes, the source is retired (body freed, slot released, references
   released) and the bounded survivor wake is acknowledged.
4. 120 further intervals follow. Final tick 157, physics step 624 (= 4 × 156).

Qualification: **PASS** in both runs.
- Two genuine cuts.
- Exact partition: one 39-cell full body plus 19 + 9 + 9 compacts, 76 RedBrick in all.
- Every custody stage within one process frame at unchanged tick and physics step.
- Children in the exact source frame.

## Continuity

| Generation | Source v (x, y, ω) | Child velocities | Mean of children |
| --- | --- | --- | --- |
| 0 | (1.956, 8.464, 0.988) | (2.283, 4.527, 0.988) and (1.630, 12.402, 0.988) | (1.956, 8.464): exact |
| 1 | (1.614, 14.666, 0.894) | (1.929, 12.906, 0.894) and (1.299, 16.426, 0.894) | (1.614, 14.666): exact |

- Each child keeps the source pose and angular velocity exactly.
- Its linear velocity is the rigid source's point velocity at the child's centre of mass. That
  is the explicit, documented split rule, not a discontinuity.

## Matched replay

The second run is identical to the first in:
- every cut receipt and custody witness;
- the inputs and the refusal;
- continuity and the second source's state;
- every observation, including the final tick, physics step and material census.

## Result

At this boundary a moving child can be recut, with exact custody and continuity, but only after
the contact report stops being saturated. The immediate second cut is an explicit,
side-effect-free refusal. There is no hold and nothing is committed.

The smallest remaining question is how long the saturation persists across other gaps and
fragment shapes. This bounded pass did not sweep it.

## Windows evaluator smoke (matched bits)

The same route was run headless on the Windows combined evaluator, scripted rather than human
play. Owner route: [handoff](../../operations/objectshard-recut-owner-handoff-001.md).

| Item | Value |
| --- | --- |
| Artifact | 17188242094 (run 50206906938) |
| Zip | `f78ad233…`, matching its [delivery receipt](windows-evaluator-delivery-receipt.json) |
| DLL | `7b140143…`, from `7adacc8c` with native trees identical to `c641a3b0` |

- **Package gate at delay 30:** PASS
  ([windows-evaluator-gate-delay30.json](windows-evaluator-gate-delay30.json)).
- **Gap-1 probe:** PASS ([windows-evaluator-gap1.json](windows-evaluator-gap1.json)). Its
  refusal, retry, receipts, continuity and observations are identical to the Linux
  source-built run.
