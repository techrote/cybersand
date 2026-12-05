# Native debris Renaissance implementation and qualification boundary

Date: 2026-12-05. Disposition: Experimental / Draft/HOLD.

This successor starts from the actual #917 H implementation and its audit-only
publication 3925554479c106c06c17ac695cdb4c014e7c1755. Historical H results remain
bound to executed source 6c008c411beb9fbfb0fd8546f30850e2c7cecbdf; they do not
qualify the changes described here.

## Material authority and continuing motion

The existing native World remains the only native material owner. The existing
Coordinator already installs one bounded mutation journal. Two read-only World
accessors now expose that journal's actual global and coordinate write witnesses.
The witness includes a watch generation, journal incarnation and revision.
Watch generation increments when the Coordinator attaches a new watch, so a
destroyed/recreated Coordinator in the same World cannot authenticate an older
motion claim using coincidentally equal coordinates, payload and revision.

The sparse debris lane associates each claim with its actual coordinate witness.
Unrelated later native credits and managed edits retain earlier claim identity,
position and velocity. An actual payload or temperature ABA invalidates the old
claim even if its final tuple matches. A changed or protected claimed coordinate
loses its motion claim and retains its material in the World. Relocation refreshes
the claim from the actual destination write witness.

The before_managed_edit method admits only the completed exclusive-owner boundary
and, when claims are active, an available real journal. It does not grant material
write or transfer authority. The reconcile_owner_mutations method observes
subsequent actual writes and republishes the surviving cohort. Native adoption
performs the same reconciliation before adding new claims. The original
before_external_edit method remains an explicit complete motion-revocation control.

The lane owns no second World, material registry or Cell field. Persistent Cell
storage is unchanged. New sparse witness storage is accounted as a lower bound
alongside existing motion vectors and hash-table buckets; allocator/node
overhead is not included in that lower bound.

## Failure and time semantics

One lane interval consists of native motion preparation, the owner's one existing
World tick, and completed publication. The lane never introduces a second native
tick or mechanical clock. A changed World, lost/replaced watched source or
missed native frontier invalidates the old motion authority.

Independent review found that a replaced watch after an actual native tick must
return a failed lane completion even though the tick already completed. The
successor preserves the actual tick and counters, marks the lane held, revokes
the obsolete claims and returns failure. It does not invent rollback. An added
native control exercises this boundary. Foreign-thread mutation calls refuse
before reading or modifying owner state.

Unwatched standalone donor Worlds retain the historical coarse hard-surface
revision fence. They do not acquire simultaneous-edit qualification from the
integrated journal path. Native worker journal effects currently use
conservative dirty rectangles; chemistry may therefore invalidate a local
untouched claim in the same affected rectangle. Exact serial owner edits and
destination credits have per-coordinate witnesses. This change does not claim
perfect motion retention across every native chemical workload.

## Declared material and capacity domain

The integrated moving destination adds ambient, zero-state Wood (7) and
SteelPlate (62) to RedBrick (43). This is a separately selected moving-native
domain. The historical stationary reference and compact destination retain
their own narrower material eligibility. Hot, stateful and living material
remain unsupported.

The experimental application bounds remain 256 atoms per transfer and 4,096
simultaneous sparse claims. Ordinary coherent bodies remain limited to sixteen.
The native motion law remains the finite swept-square/staircase approximation,
with separate point and historical immediate-deposit controls. It is not
general rigid-body CCD, calibrated SI dynamics or a mechanical-equivalence
claim. Exact integer-grid, zero-angle, zero-spin native projection remains the
supported direct-release domain.

Fresh explicit native motion after support removal is exercised in the native
owner probe using current World payload and a new motion identity. It is not
automatic wake, welding, reaggregation or a production Workbench capability
unless separately exposed and executed by the application.

## Executable specimens and independent reduction

The native world_renaissance_probe.cpp exercises:

- Simultaneous actual World motion claims for RedBrick, Wood and SteelPlate,
  with requested workers 1/2/4/6 and distinct observed worker participation.
- Per-coordinate payload and temperature ABA, protected occupancy and retained
  unrelated claim identity.
- Same-World watch reattachment, foreign-thread refusal and a replaced watch
  after an actual completed native tick.
- Natural support deposition followed by fresh explicit native admission.
- Separate loaded 64/256/1,024 native motion populations with unchanged
  complete material inventory, actual relocations and storage measurements.

This native probe explicitly does not generate a Registry debit receipt.

The Godot test_object_shard_m5_renaissance_native.gd supplies the actual
Registry/selected-backend counterpart. It uses sixteen full bodies, actual
managed structural cuts and exact source transfers to all three native material
identities, then executes simultaneous continued motion and natural deposition.
A separate same-parent specimen captures and debits a second component after
the first committed topology change while the earlier claims remain active.
Per-interval evidence includes actual native cell/state/temperature/occupancy
reads, all full-body material arrays and complete native material counts.

The reduce_renaissance_native.py oracle independently checks those observations
against the original canonical source-partition and installed-geometry oracle,
using an explicit versioned material domain. Its ten adverse controls alter
material, prior claims, census, coherent inventory, protected occupancy,
temperature, semantic time, recapture revision and physical identity. The old
reducer's default remains RedBrick only; historical evidence is still read under
its original semantics.

The retained sequential lifecycle control now probes a genuine stale source
generation while earlier native motion remains active. A versioned record
distinguishes this successor from H's former broad active-motion refusal.
The explicit complete-revocation control remains separately exercised.

## Current execution register

At this implementation checkpoint, Python syntax checks and the four original
engine-oracle plus four lifecycle-oracle tests passed. Native probe and actual
engine execution await the shared rebuilt native objects/runtime. This section
must be updated with actual immutable source, command, runtime and result
identities before claiming an executed Renaissance gate.

The original common 405 matched cases remain outside these supplementary
specimens. Exact live continuation, exceptional durable crash recovery,
off-grid carriers, rotating native projection and universal chemistry/thermal
continuity remain unsupported by this native implementation.
