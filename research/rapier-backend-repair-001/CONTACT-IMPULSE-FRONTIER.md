# Public contact impulse frontier

**Adopted production backend limitation; separate correction experiment.** The
selected addon exposes `body_get_total_contact_impulse`,
`bodies_get_contact_impulse`, `body_get_max_contact_impulse` and
`body_get_total_friction_impulse` through `RapierPhysicsServer2D`. They are
pre-existing addon extensions, present at addon commit
`172c66f5a88bf1164c2b8cf2d775ed889edefd75`; they are neither standard Godot
methods nor programme-added diagnostic exports. The selected comments promise
step contact impulses without requiring contact reporting. The implementation
reads current narrow-phase solver manifolds through
`PhysicsEngine::body_get_contact_impulse`.

## Reproduced completed-step failure

Fixture `contact_impulse_frontier.gd` uses one box and one thin fixed wall,
zero gravity, zero friction, zero restitution, no joints and no authored changes
inside each explicit physical step. The authoritative analytical witness is
`mass * (completed_velocity - previous_velocity)`. Six consecutive steps retain
pose, velocity, aggregate getters before and after query flush, repeated getters,
per-contact observations and complete binary snapshot equality around reads.

Source `7ba8200d3b50306b4216ee49c7f109620588f4f5` was executed against adopted
backend source `8ff43e35fb03c53ec469dced2e7cd9b66a006e41`, runtime
`e6649698c9be4d1f137026b83244c7527e9671150fc95c06f8853f3d75724778`, with
Godot 4.7. The raw receipt is
`backend-artifacts/contact-impulse-frontier-8ff/raw.json`, SHA256
`159a65828cf9ced516abf896fe443454a36f16da72c4204adef753aa54af5f56`.

| Speed | Mass | Reporting limit | Physical response | Aggregate and pair contract |
| ---: | ---: | ---: | --- | --- |
| 120 | 1 or 2 | 0 or 32 | Correct arrest on step 0 | Four PASS |
| 12000 | 1 or 2 | 0 or 32 | Correct arrest on step 1 | Four FAIL: zero despite nonzero momentum change |

At high speed the actual impulse is −12000 or −24000 along X. With reporting
enabled, published per-contact impulse magnitudes sum to 12000 or 24000, while
the aggregate and pair getter return zero. Reporting disabled produces the same
physical and aggregate traces. Missing-wall and omitted-step controls both
detect absence of mechanical delivery. All reads and flushes preserve physical
state and complete authoritative snapshot bytes. No warmup or hidden step is
used. Per-contact vector direction is not qualified by this magnitude witness;
it must not be substituted for a verified signed reciprocal momentum ledger.

The selected default allows two CCD substeps. A later substep replaces current
manifold impulses even when an earlier substep applied a nonzero impulse. The
existing optional contact event path retains a clone from the earlier solve,
which explains why capped per-contact reporting can retain evidence while the
final narrow-phase aggregate loses it. The failure is reporting loss, not loss
of the physical response. The four original failures remain production failures.

## Separate corrective seam

`experimental-completed-contact-impulses` is a distinct build variant. It does
not contain the translated-CCD refinement and cannot pass ordinary production
runtime admission. Its core patch adds an optional read-only callback after
velocity solve, traversing exactly the solver's selected manifold graph. The
default callback opts out without traversing manifolds. Addon collection is
independent of contact-reporting flags, force-event thresholds and contact caps.

The addon records only currently selected solver points. It sums completed
substep observations into maps for each body and ordered body pair, using full
Rapier handle generations. The maps are cleared at the next step and retain
capacity; queries use direct lookup and do not step or mutate physical state.
Retired handles cannot resolve through the current body set. Empty-World reset
clears observations. World import creates a fresh observation ledger: an opaque
solver-state snapshot does not recreate the prior completed-step observation.
This distinction must remain explicit in any eventual supported contract.

Existing per-contact publication, optional event generation, velocities,
collision geometry, CCD behavior, solver settings, physical serialization and
production runtime pins are unchanged by the proposed seam. Full equivalence
and lifecycle qualification are required before adoption. In particular,
gravity/friction, sleeping contacts, multiple manifolds, joints, compound
geometry, reconstruction and contact-heavy cost need executable evidence; a
passing one-box witness alone cannot establish those contracts.

Until a separately qualified repair is adopted, downstream impact damage,
stress, traction, cargo impulse and momentum accounting must treat these public
aggregate methods as final-manifold diagnostics. They are unsuitable as complete
step-wide contact impulse totals. Normal Workbench production code has no call
sites to these four extensions in the audited candidate; the retained machinery
diagnostics are affected.
