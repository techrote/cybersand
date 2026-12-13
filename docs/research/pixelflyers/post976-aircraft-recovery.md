---
title: Post-976 aircraft recovery
status: Current
document-kind: research
scope: Selective recovery of the native airframe owner, force model, catalogue and payload contracts
canonical-for: [pixelflyers-post976-aircraft-recovery]
last-reviewed: 2026-12-13
related-documents: [../../systems/actor-rigs.md, ../../operations/pixelflyers-post976-owner-guide.md]
---

# Post-976 aircraft recovery

Experimental / Draft / HOLD. This is implementation and local diagnostic evidence,
not ordinary-application, hosted-Windows, physical-owner or merge acceptance.

## Selected source and implementation

The aircraft module is recovered from #952 commit
`9d65055d4f515b40e05c8f0c385404a5360da72d`; its qualified predecessor control is
`b0acff0546d80acf076e965ea610720314e5f2bc`. The initial checkpoint is
`a76dcbf993a14251582c9fc86a59ad205bfa5019`. The latest donor completed its original
Linux/Windows application populations, while later sustained-route and fragment
failures remain separately retained in the mission's donor register.

Recovery starts from admitted main `bd060b2c8da15a69c1f00b68fdb26e88c92591c5`.
Twenty-six intake files were independently checked against their exact donor Git
blob IDs before edits. The aircraft structure core and Godot adapter are additive;
they do not replace World, its worker, material definitions or the rigid backend.

The ten advanced aircraft retain the donor catalogue. Native material geometry
supplies bounded exact collision unions, mass, centre of mass, inertia, structural
support/linkage, propulsion availability, damage receipts, coherent fragments and
an acknowledged removed-material outbox. The rig applies bounded forces/torques;
initial launch motion and reconstruction are explicit lifecycle operations.
Cargo changes mass only after the existing World owner acknowledges transfer.

The retained three flight models are thrust, lumped aerodynamics and distributed
surfaces. Manual dynamic-pressure steering and separate drag centres remain
explicit options whose defaults are zero. The recovered sampler prepares geometry
once per call and retains only revision-fenced structural values. Arcadelander,
the 4LY family and ordinary actor selection remain with current main ownership.

These are planar, game-scale models. Authored lift/drag and impact erosion are not
calibrated aircraft, CFD, a solved rotor wake or a general fracture/fatigue law.
Payload World transfers remain whole-cell operations with the donor's documented
condition-state limits. Long-route arrival, conventional seaplane takeoff and
complete continuing-fragment contact qualification are not established here.

## Current finite-world policy

Main admits at most 8,388,608 cells and an 8192-cell side. Recovery keeps that
contract. The donor's 8192 by 2048 stretch canvas fails current descriptor
admission and is not exposed in recovered environment selection. Seven remaining
canvas choices are retained. The current-source native admission fixture checks
those choices and explicitly rejects the historical stretch size; it does not
increase World capacity or the 32,768 global rectangle limit.

## Local diagnostics on 13 December 2026

These checks ran on Linux with GCC 14.2.0. The first force/compatibility probes
used the host's actual `4.7.2.stable.official.ed1daf0bf`; both were subsequently
repeated successfully with the exact pinned engine
`4.7.stable.official.5b4e0cb0f`, SHA-256
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`.
Component checks do not replace hosted source-matched application/package gates.

| Check | Result | Scope |
|---|---|---|
| Native aircraft structure | PASS, 5,735,730 assertions | Exact cell/mass ledger, support loss, fragments, stale reservations, damaged-state reconstruction, 4,096 mutation attempts |
| Native hydromechanics | PASS, 6,019 checks | Passive resistance and bounded game-scale water response; no aircraft application claim |
| Current-world admission | PASS, 24 checks | Seven supported descriptor/payload sizes and explicit over-capacity refusals |
| Recovered force-model suite | PASS, 15,615 assertions | Forces, actuator continuation, damage inputs, gusts, pressure authority, prepared sampling; no Rapier or Main execution |
| Main-versus-recovered compatibility | PASS, 4,500 exact receipts | Three models, six assistance modes, old profiles; elapsed timing and the new diagnostic control-scale field excluded |
| Native compound capacity | PASS, 10 checks | 128 rectangles, 1,024 contact bins, 2,048 nodes; original eight-shape arithmetic equal with unused expanded slots |

The force-source SHA-256 is
`21e275f6ffb7eb36f9e7d88ca5d549773de9a5869f7d859e529bb9ee5da30ce5`.
The compared atmosphere source is
`919677a3ba80b16fe516197e7c03ecf882568f2af3a6858608caababf53de0e1`.
The native structure stress completed 1,306 mutating edits among 4,096 attempts
with zero capacity refusals in approximately 0.0544 seconds on this shared host;
this measures isolated structure edits, not flight, render FPS or World tickrate.

Native commands use `g++ -std=c++20 -O2 -I native/include`; link
`native/src/material_rules.cpp` for the structure suite. The four source fixtures
are under `native/tests/pixelflyers/`. The Godot force suite is
`godot/tests/pixelflyers/test_flight_model.gd` and emits its own source hashes.

### Retained intake failures

The unmodified donor world fixture failed after 15 checks because it expected
the excluded 16-megacell stretch domain. The initial compound-capacity build
failed its `kCompoundShapes == 128` assertion because main currently supplied
64 shapes. These observations identified integration dependencies; neither was
silently relabelled as a pass. The bounded bridge/capacity reconciliation and
its new execution are recorded separately by the integrated mission.

## Shared coupling reconciliation

The recovered aircraft-only `material_geometry` roster flag admits up to 128
rectangles while ordinary actors retain eight and the global limit stays 32,768.
The one shared-body compound workspace is 147,456 bytes. Existing transactional
roster preparation, generation/lifetime checks, native observation bounds,
maritime response and boat flooding remain intact.

Aircraft cargo may change mass/COM while each body-local rectangle retains its
dimensions and location. This authority is separate from boat `dynamic_mass` and
flooding; mixed claims are rejected. Old response impulses retain current main's
five-percent property-change and quarter-cell COM freshness limits. Their torque
is rebased to current COM only after the complete copied packet validates.

Native material-aircraft sweeps use the donor's bounded 128-cell corner travel
and half-cell sampling spacing; legacy sweeps retain current main's existing
policy. Out-of-envelope aircraft motion is rejected before publication. This is
cell occupancy sampling, not a new rigid collision solver or a CCD guarantee.

The native coupling fixture now supplies main's explicit `local_com` field and
adds a refusal for aircraft claiming boat flooding. Full resulting-runtime
execution, including current boat controls, remains an integrated mission gate.

## Combined local diagnostic runtime

The integrated Linux extension built successfully with a single compiler job and
the production `-O3` settings on 13 December 2026. The compiler is GCC 14.2.0,
explicit diagnostic toolchain drift; godot-cpp is the pinned
`101ae38034304346a46ea9ea84ae156d3e860496` source. Its 9,354,120-byte runtime
has SHA-256
`0cab82c02506e2f8626eb7f01ac0e86bfad59ba920c973138c3cc04d8f4814ba`.
The initial two-job attempt was killed for memory pressure; that failed build
record is retained separately. The successful runtime enables the independent
actual-engine campaign. This compilation is not the pinned hosted release gate.

The follow-up library includes the independently reviewed current-capacity save
prerequisite and has SHA-256
`12410b12b406bad710ab6d5f914060ca3f6c89774568959ea5ebb2590fa301a1`.
It remains 9,354,120 bytes and uses original O3 with one job. Two compiler-killed
attempts under reduced available memory are retained; the successful retry used
explicit GCC compiler-memory parameters `ggc-min-expand=5` and
`ggc-min-heapsize=8192` after redundant local runtime copies were deduplicated.
No lower optimization level or source build-flag change was used. The
[source/runtime summary](evidence/post976-local-b/diagnostic-runtime-persistence-identity.json)
records the input hashes, exact compiler and attempt dispositions.

The [mass-property synchronization contract](../../systems/pixelflyers-mass-properties.md)
retains its exact Rapier source chain, earlier immediate-impulse failures and
physical regression equations. A cached inverse value alone is insufficient
evidence that a changed cargo mass has reached the live solver.

### First ordinary-startup failure and correction

The first independent actual-engine AEROLAB case on integrated commit
`1cfddd99c0a1e1f8486e8605f50e6c136de68d7d` was refused by the current native
prepared-world check: physical pose and compound hull sample disagreed. The
intake had retained a donor-specific override that wrote aircraft COM into the
separate physical bootstrap packet. Current main intentionally expects the
rigid-body origin there and carries custom COM in the compound sample.

The correction removes that override and keeps the current superclass packing
and native validation unchanged. The ten-aircraft integration fixture now
independently compares the actual Rapier origin with this bootstrap packet.
The original failed application log is retained; corrected execution is a
separate result, not a reinterpretation of that run.

## Current-owner compatibility execution

After the origin-contract correction, six existing current-main regressions ran
in separate actual pinned-Godot processes using the diagnostic native runtime
above. Boat hydromechanics passed 143 checks; pending roster bounds passed 88;
provider/body lifetime passed 453; legacy flight profile passed 852; legacy
flight session passed 273; and ordinary legacy selection passed 142. All 1,951
checks/assertions passed with zero engine or script errors. The native roster
witness includes empty, sparse and 4,096-owner boundaries; lifetime cases retain
refusal and recovery after providers or bodies retire during callbacks.

[Witness summaries, commands and identities](evidence/post976-local-b/README.md)
are retained with the pinned pure-force and main-versus-recovered comparison
records. Original generated logs remain available for the mission evidence archive.
These owner/component results preserve existing boat and legacy flight behavior;
they do not replace the independently executed ordinary application and graphical
flight witnesses.

## Fresh-aircraft activation correction

The first corrected Pelican Water fixture initialized all nine cases but retained
eight physical assertion failures. In the dry, intact, damaged and heavy cases,
actual pose and velocity stayed exactly unchanged for all 600 steps. A live
lifecycle probe identified a newly created aircraft reporting `sleeping=true`
even while its authored launch velocity was 170 cells/second. Current main's
shared bridge correctly preserves sleeping state on acquisition; reasserting
that state cleared the launch motion. Immersed bodies moved when real Water
impulses woke them, which distinguished this from a hydrodynamic tuning issue.

The aircraft creator now explicitly activates only its freshly created body.
No velocity, force, Water law or existing shared-owner sleep policy changes.
A control probe that only woke the body produced expected gravity increments
of 2.6, 5.2 and 7.8 cells/second over three steps. The integration fixture checks
awake creation and preserved authored launch motion for all ten aircraft;
corrected physical Water results remain separately recorded from the failures.

## Integration obligations

Register `CyberAircraftStructure` additively. Reconcile aircraft actor/Workbench
registration, material rendering, input, persistence and acknowledged payload
transfer with the current shared owners. Preserve the current transactional
roster, generation/lifetime fences, existing boat flooding/dynamic mass paths,
custom COM semantics and native material custody. The advanced rig must only be
created through explicit aircraft selection; Arcadelander remains the ordinary
STRATA flyer. Whole-application gameplay and portable evaluation remain required.

## Ordinary rigid actor encounter

The bounded follow-up on source `1968f2d2cb45e9ede1ac97e0305ecf46b6d1d7cf`
and diagnostic native `12410b12…` passed 1,302 checks. One stock manual Wisp and
the selectable passive barrel were initially placed in a compact native world.
Ordinary P/W input produced a measured actor-pair collision at physical tick 41.
The largest reported point impulse was 56.6294; the Wisp vertical speed changed
from −104.320 to −51.347 cells/s and the barrel from +56.460 to −54.656 cells/s.
Both remained finite through tick 131 after W was released. Observed thrust
peaked at 759.911 against the stock limit 760, and aerodynamic drag remained
active. No in-flight pose, velocity, sleep or gravity writes occurred. Default
impact erosion was off: this is not damage or controlled recovery qualification.

The first process was SIGKILL while the inherited fixture allocated a second
Main while retaining its retired worker. The single retry released that
observation reference after the existing teardown assertion and completed; no
production code or physical threshold changed. Retired diagnostic source trees
were also cleaned up during this period, so this is not an isolated memory-cost
comparison. The complete identity and
retained failure are in `evidence/post976-local-b/rigid-actor-contact-summary.json`.
