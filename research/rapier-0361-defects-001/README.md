# RAPIER-0361-DEFECTS-001 — corrective variants

Experimental Draft/HOLD. No production source, pin, save schema or dependency
changes. Original exact-artifact mechanical failure run 46783501479 is immutable.

## Hypotheses and scope

* Mass: in 0.36.1 explicit COM + inertia bypass the automatic pending queue.
  The additional properties are set without recomputing the effective mass
  properties; direct-state inverse inertia is not refreshed. Make only the
  explicit 2D branch eager, clear its obsolete pending queue entry, and fence
  deferred detached-input consumption for automatic geometry. Do not insert a
  time step, change an input, or add a dummy impulse. Preserve 3D behavior.
* CCD: core 0.36.1 excludes all other bullet bodies, even a stationary target
  whose CCD option is enabled. Admit CCD-enabled inactive/sleeping targets;
  keep the active-fast/active-fast exclusion and existing end-pose approximation.
  This is a narrow target-admission hypothesis, not general relative-motion CCD.
* Contact: x224 original data witnesses a nonzero normal impulse yet zero
  published contacts. The addon applies a post-solve predictive predicate.
  Preserve a positive finite solver-point impulse only when its actual solver
  contact index is present; otherwise preserve the original filter. No
  threshold or report cap change; no synthetic points.

Four attribution builds on Linux (mass, CCD, contact, combined) and the combined
Windows build share the exact original M0 lineage, lock, features and toolchain.
Every arm retains source/diff/binary hashes and the cooperative helper tests.
Original failure oracles remain unchanged; single-patch arms report residual
failures separately. New mass fixture checks explicit attach/readback, changes,
central/offset/angular impulses, exactly-once detached input and automatic
pending-input delivery. CCD matrix separates relative traversal, momentum
transfer, contact observation and moving-target limitations; not every
observational row is a pass or production requirement.

The new runtime is experimental until actual physical and regression receipts
are reviewed. Full mixed-native and Web qualification remain separate. The
existing owner evaluator contains the earlier M0 candidate, not this correction.
