---
title: Supported rest for repeatedly arrested owners (OBJECTSHARD-SUPPORTED-REST-001)
status: Current
document-kind: guide
scope: Opt-in rest certificates for ObjectShard owners held on native rubble by repeated Jam arrests; two-phase backend sleep (arm, seal), validation and wake rules, gravity stored by the backend in sleeping bodies, the movable-support limit with support-reaction delivery, measured correctness, kicks, falls, stacked load and quiet-host costs, and the per-claim verdicts
canonical-for: [objectshard-supported-rest-001, supported-rest, rest-certificate]
last-reviewed: 2026-12-18
related-documents: [objectshard-shared-wedge-001.md, objectshard-reciprocal-support-001.md, ../audits/objectshard-supported-rest-2026-12-18/README.md]
---

# Supported rest for repeatedly arrested owners (OBJECTSHARD-SUPPORTED-REST-001)

**Research, opt-in, defaults unchanged.** Branch `claude/objectshard-supported-rest`,
from the shared-wedge donor `05e319e83aa6e508b7cc8c99611e0f7fffe1fe1a`.
Evidence: [dated record](../audits/objectshard-supported-rest-2026-12-18/README.md).

## Why

Native rubble is not a Rapier collider. A body resting on rubble under Jam
response is held by one arrest per substep, and each arrest costs about
1 ms:
- about 0.9 ms of session response recovery (frame read, terrain install,
  constraint);
- about 0.27 ms of native commit.

The backend also wakes a body whose transform changed before the next step,
so the first attempt at simply sleeping such a body failed.

## What it does (`set_supported_rest(1)`; native `Coordinator::set_supported_rest_mode`)

Native certifies an owner when all of these hold:
- it has had `kRestCalls` (6) consecutive persistent, zero-velocity arrests;
- those arrests rewound it to one exact pose;
- its submission is gravity-scale (at most 2 cells/s);
- its proven support is immovable matter, or an owner that did not move.

Then:

1. **Arm.** The arrest response also holds the owner's gravity for one step.
   It is already held by that support.
2. **Seal.** At the next call, if the pose and velocity are exactly
   unchanged, a velocity-only response restores gravity and sleeps the owner.
3. **Validate.** At every call native checks the sealed owner and publishes
   Wake (or Release while armed) through the ordinary response path when
   something changed. It checks:
   - the owner's readback;
   - its identity (body generation and geometry revision, or the compact's
     resource and transaction);
   - a material digest of its box grown by one cell;
   - the displacement of its support at the contact (0.01 cells).

The backend still wakes sealed bodies on contact or impulse. A wake within 24
calls doubles the requirement for the next certificate, up to four doublings.

Native debris contacts on a sealed owner are absorbed, so it stays asleep,
only in these cases:
- the contact leaves its velocity exactly unchanged;
- or it only presses the owner into immovable matter, inside the friction
  cone and with little turning.

The backend also integrates gravity into a sleeping body's velocity without
moving it. The session removes that stored velocity after each solver step,
but only for a sealed body still asleep at its exact sealed transform, and
counts every reset and the removed impulse.

**Limit.** With support-reaction delivery (Deliver, mode 2), an owner whose
support is a movable full body or compact is never certified (`refused_load`).
Its weight keeps reaching that support through Deliver's per-substep
reactions.

## Measured (Linux, Godot 4.7, Rapier2D 0.35.2)

**Trajectory parity.** Rest on is World-hash identical to rest off on the
short Tower for:
- 2, 4 and 8 segments, Jam Arrest and Bounce;
- plain Jam and the paired shared-wedge candidate;
- Jam Off.

With rest on it does less work. Serial ABBA timings on a quiet host, plain
Jam:

| Case | Arrests (off → on) | p50 per step (ms) | Total for 300 steps (s) |
| --- | --- | --- | --- |
| Bounce 4 | 811 → 92 | 11.4 → 8.1 | 3.16 → 2.50 |
| Bounce 8 | 1,629 → 328 | 20.4 → 12.9 | 5.44 → 4.18 |
| Arrest 4 | 466 → 383 | 9.5 → 8.6 | 2.89 → 2.83 |

- p95 and max are unchanged: p95 is 12–21 ms and max 15–25 ms in both arms.
- Plain Arrest 8 is not affected: it has no seals.

**Kicks.** A gameplay kick reaches the solver in full in both arms (Δv
−20.0 cells/s).
- Plain Jam erases it on a resting body through its next persistent arrest:
  0 cells of movement in Arrest 4 and Bounce 8.
- A sealed body keeps it, because its first arrest after a wake is not
  persistent: 1.20 and 1.59 cells.

**Fall.** On the Tower floor-withdrawal witness, rest-on and rest-off
removal arms are identical at every accepted substep. The sham stays
supported.

**Stacked load.** In plain Bounce 8 a body is sealed on movable body 10 for
124 world steps, with zero direct velocity. The two arms are hash-identical.

**Regressions.** Rubble Press (wake, bounce, compact) and the native
rollback, identity and certificate tests pass.

## Verdicts

| Claim | Verdict |
| --- | --- |
| Supported rest in plain Jam (trajectory-neutral, cheaper, keeps kicks) | **Adopt as an opt-in** |
| Supported rest with Deliver or the shared-wedge pair | **HOLD**: never engages on movable supports, by design; no cost benefit there |
| Sustained-fall gate (8/60 s) | **HOLD**: no available geometry leaves a sealed owner unsupported (see the record) |
| Stacked weight on a movable support | **Limited**: plain Jam transmits none through arrests, awake or sealed (incumbent); rest neither adds nor removes any |
