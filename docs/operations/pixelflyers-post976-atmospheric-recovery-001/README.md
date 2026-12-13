---
title: PixelFlyers post-976 atmospheric and aircraft recovery
status: Current
document-kind: guide
scope: Integrated experimental aircraft recovery, exact donor selection, shared ownership, qualification and delivery status
canonical-for: [pixelflyers-post976-recovery]
last-reviewed: 2026-12-13
related-documents: [../pixelflyers-post976-owner-guide.md, atmosphere.md, ../../research/pixelflyers/post976-recovery-intake.md, ../../architecture/workbench-mechanical-material.md, ../../architecture/data-ownership-and-lifetimes.md]
---

# PixelFlyers post-976 atmospheric and aircraft recovery

**Current experimental implementation / Draft / HOLD.** The owner commissioned
this independent recovery on 13 December 2026, based on admitted main
`bd060b2c8da15a69c1f00b68fdb26e88c92591c5`, tree
`2ee4cac36d80d55e6b7292f6ae6b0187cdc51da3`. The assigned branch is
`renaissance/pixelflyers-post976-atmospheric-recovery-001`. Neither passing
component tests nor a new evaluator authorizes merging or changing defaults.
Coordination belongs to [portfolio #997](https://github.com/techrote/cybersand/issues/997).

## Exact recovery and design choices

The admitted PixelFlyers directory contained only `flight_model.gd`. The selected
recovery restores the existing modular aircraft, atmosphere, payload, physical
structure, camera, instrumentation and laboratory implementation, with narrow
adapters into current actors and Workbench. See the
[donor and adverse-result register](../../research/pixelflyers/post976-recovery-intake.md)
for exact checkpoints and genuinely executed historical campaigns. The stable
b0 atmosphere is the comparison reference; latest `9d65055` modules contribute
reviewed source and retain their failed/inconclusive endurance outcomes.

Arcadelander and ordinary STRATA selection remain as admitted. Advanced aircraft
require explicit selection. The dedicated PixelFlyers launcher starts the
compact paused AEROLAB with Wisp; this is a local entry-point choice, not a
replacement of STRATA defaults. The normal Workbench exposes **Flight & Wind
Lab**, alongside accessible Water controls. The [owner guide](../pixelflyers-post976-owner-guide.md)
is the control and assessment authority.

The recovered donor offered an 8192 by 2048 canvas. Current native admission
rejects it. This recovery retains seven admitted dimensions and the
8,388,608-cell ceiling. The historical sixteen-million-cell option is deliberately
excluded rather than changing current native admission. Reversing that choice
requires its own memory/capacity evidence; flight recovery does not justify it.

## Physical and native ownership

`physical_actor_session.gd` retains the current session, epoch, native-generation,
transactional roster, retirement custody and main-thread Rapier ownership. An
`AircraftRig` is selected through the existing actor catalogue. Its bounded
forces and torque reach the existing mechanical step; authored environments do
not drive trajectories through velocity assignment. Aircraft mass, centre of
mass, inertia and material silhouette derive from the native structural owner.

`workbench_physics_bridge.gd` marks only aircraft with immutable
`material_geometry` metadata. Cargo/structure changes preserve the COM-relative
mapping of the compound body. Aircraft admit up to 128 rectangles per body;
ordinary bodies retain their original eight-shape lane and the total
32,768-rectangle bound remains unchanged. Aircraft material sweeps use a bounded
128-cell corner-travel envelope and at most half-cell sample spacing. Ordinary
sweep limits and current boat dynamic-mass/flooding contracts remain separate.

`simulation_worker.gd` owns payload transfers at its existing exclusive native
World boundary. Copied requests and receipts carry actor/session/epoch/generation
identity. Stop cancels a held release request while preserving payload inventory;
a fresh accepted frame re-arms it. World retirement resets the payload owner.
Atmosphere advances once per completed mechanical step. Rendering and queries
cannot advance weather time. See [atmospheric contract and approximations](atmosphere.md).

No obsolete Main, SharedWorkbench, native World, simulation worker or renderer is
wholesale merged. The eight-byte Cell, material identities, Godot 4.7, selected
Rapier 0.35.2 addon / 0.35.1 crate and existing Water solvers remain the foundation.
Unmerged #1005/#1011/#1012/#1009/#1000/#1006/#1004 changes are not consumed.

## Independently reviewable persistence prerequisite

Actual ordinary save/reopen exposed two current-code limits: the material codec
still capped 4M cells while native Workbench admitted 8M, and default JSON rounded
the weather seconds away from its exact companion clock. [Draft PR #1014](https://github.com/techrote/cybersand/pull/1014)
isolates exactly three files directly on admitted main, commit
`bda9db9984d26fcd9982fe864a847af335f84263`. The same reviewed file changes are
included here. They share existing side 8192 / area 8M constants, retain 1 MiB metadata
and 16 MiB LE16 planes, enforce absolute area even with a larger caller budget,
and use full-precision JSON in both length admission and writing. The existing
atomic container/version/material validation remains unchanged.

The patch applies independently without aircraft dependencies. Header/material
checks passed 21 cases and pinned 4.7 reproduced the rounding cause. The rebuilt
native codec subsequently passed 34 assertions, including complete 16 MiB
material planes at both 8192 by 1024 and 4096 by 2048. The actual compact flight
also saved and reopened damaged geometry, cargo, pending removed material and
shared weather successfully. Earlier memory-killed compilation attempts remain
recorded. Full native normal/sanitizer and hosted platform qualification are
separate, still-pending gates at this checkpoint.
This prerequisite is distinct from #1012's authored-reader helper; no unmerged
#1012 implementation is consumed. It does not expand the admitted canvas limit.

## Implementation and qualification register

This checkpoint distinguishes implementation from executed local qualification,
hosted package qualification and owner evaluation. The first integrated run
retains its [19-pass / 10-fail record](../../research/pixelflyers/post976-local-first-pass.json).
The [corrected application record](../../research/pixelflyers/post976-local-repaired.json)
and [native/runtime evidence](../../research/pixelflyers/evidence/post976-local-b/README.md)
identify subsequent source and bytes; they do not rewrite the original results.

| Capability | Disposition | Executed evidence and remaining boundary |
| --- | --- | --- |
| Ten differentiated aircraft, structures, mass/COM/inertia | Implemented; component and local owner checks qualified | Native structure, force comparisons and ten-model startup/input integration passed. Complete resulting hosted application qualification remains separate. |
| Relative airflow, gusts, lift/drag, authored thermals and spatial fields | Implemented; locally qualified in stated scope | Exact 8192-query comparison and 20,032 checks passed. Four-aircraft shared gust operation completed 6000 physical steps without owner faults. Historical sustained-route failures remain open. |
| Payload carriage, native release and changed mass | Implemented; compact ordinary operation qualified locally | Nimbus emitted actual Water with a closed custody ledger and changed body mass. Unpiloted breached-compartment release also executed. Complete destination cargo delivery is not inferred from release. |
| Structural damage, debris and changed flight authority | Implemented; partial physical qualification | Actual native wing/tail removal, fragment ownership, material conservation and Fire contact conversion passed. Controlled recovery after an in-flight collision remains unqualified. |
| Wind Lab, weather controls and input ownership | Implemented; local integration qualified | Panel checks and 303 integration/input assertions passed, including reserved Workbench chords, release-to-rearm and ordinary Ctrl Pump. Rendered discoverability and actual screen capture await hosted execution. |
| Persistent geometry, cargo, weather and material plane | Implemented; local round trips qualified | Complete principal binary planes passed 34 checks; the actual compact damaged-aircraft save/reopen passed within the 179-check application operation. Full principal running-World reopening is a separate host gate. |
| Calm departure and controlled landing | Implemented; focused physical witness qualified locally | Stock manual Wisp uses only ordinary P/W keys over an actual native pad. The strengthened gate passed 7154 checks, with measured support impulse, 90 airborne hold steps and 60 settled landing steps; fixed-wing and weather landings remain separate. |
| Aircraft versus ordinary rigid actor | Implemented; focused physical witness qualified locally | Stock Wisp and selectable passive barrel produced nonzero exact-pair solver impulse, followed by 90 finite physical steps with gravity and aerodynamics enabled. No structural-damage or controlled-recovery claim follows from this encounter. |
| Pelican Water interaction | Experimental; original adverse result retained | Real flotation, load response and powered Water exit execute. Damaged float sits 8.58 cells deeper, but its 0.16595-radian angle change fails the original greater-than-0.2 threshold. No Water law or assertion was relaxed. |
| Arcadelander and simpler flight | Preserved; existing local regressions passed | Six current boat/owner/legacy cases passed 1951 checks. The dedicated Arcadelander input/lifecycle process remains a distinct gate; 4LY tests are not substituted for it. |
| Seventeen authored environments and compact assessment route | Implemented; experimental beyond executed witnesses | Seven admitted canvas sizes remain selectable. Current route arrival, severe-storm continuity and long-route endurance are not established by source recovery or gallery images. |
| Continuous gameplay, renderer FPS and portable Windows evaluator | Implemented delivery pipeline; unresolved execution gates | Exact-source hosted builds, extracted application tests, independent captures and uncaptured performance measurement remain required. No historical binary is relabelled as the new evaluator. |
| Reusable reactive/NPC integration | Existing catalogue and bounded policy hooks retained; experimental | Shared actor ownership is recovered. Autonomous route navigation and advanced NPC planning are deferred. |
| Conserved gas/heat transfer, aircraft wakes, terrain-derived meteorology | Deferred | No competing solver or speculative material coupling introduced. |

B's component verification includes 5,735,730 native structural assertions,
6,019 hydromechanics assertions, 10 compound-capacity cases, 15,615 pinned-engine
force checks and 4,500 exact legacy force comparisons. These are source-level
component witnesses and do not qualify takeoff, landing, collisions or owner
hardware. A's measured isolated atmosphere batches are documented separately;
they are not renderer FPS or full-application performance.

The corrected compact application passed 179 checks with pinned Godot 4.7 and
native SHA-256 `12410b12b406bad710ab6d5f914060ca3f6c89774568959ea5ebb2590fa301a1`.
This is a local original-O3 build with explicitly recorded GCC 14.2 diagnostic
drift. In its 512 by 512 mixed material/aircraft World, four aircraft and one
fragment completed 6000 physical steps (100 simulated seconds) in 104.823486
wall seconds: 57.2391 semantic steps/second. Rapier step p50/p95/p99 was
0.199/0.373/1.080 ms; worker step p50/p95/p99 was 3.735/5.568/7.605 ms. The native
fresh-observation mean was 3.04056 ms across 4984 observed completions, with
1014 missing native ticks explicitly retained. Godot tracked static allocation
was 173,540,501 bytes initially and 177,505,201 bytes finally. These are neither
process RSS nor rendered frame rate; atmospheric cost is measured separately.

The [ground takeoff and landing record](takeoff-landing.md) retains both the first
speculative-contact observation and the strengthened resolved-contact check. In
the final focused trace, the Wisp approached actual positive-impulse touchdown
at 5.131941 cells/second, then remained settled for 60 physical steps. One earlier
unobserved step is disclosed; the approach and touchdown are adjacent completed
steps. No body pose, velocity, sleep, gravity or solver state was written in flight.

## Source-matched execution and portable delivery

The scoped `pixelflyers-post976.yml` workflow runs only after an explicit request
file or its workflow changes on this branch. It builds fresh native libraries
from complete captured source inputs and retained toolchain pins, executes on
GitHub-hosted Ubuntu 24.04 and Windows 2022, and tests the actual extracted
portable Windows application. It imports each clean project before scripting and
rejects parse/script/load errors even when Godot returns zero.

The original 29 application processes, seven current boat/roster/legacy/Arcadelander
preservation processes, additional rigid-actor encounter and takeoff/landing,
native normal/sanitizer population,
rendered Lab/Water/flight witnesses and continuous ordinary-input recording have
separate receipts. Render FPS, native progress, physical steps, weather/mechanical
costs and memory are recorded as distinct quantities. The actual viewport frames
are timed observations; screenshots or compilation are not landing qualification.
A verified package remains downloadable as an explicitly named candidate if a
later independent gameplay gate fails. The Windows-gates evaluator has a distinct
artifact name; Linux qualification remains a separate gate. No old runtime or historical result is relabelled as new evidence.

The archive's `PIXELFLYERS-MANIFEST.json` binds every packaged source/dependency
file, source commit/tree, new native bytes and original Rapier bytes. A companion
SHA-256/size record authenticates the ZIP. A second clean extraction runs the
launcher/import and application witnesses, then rechecks immutable files.
Original committed runtime provenance is retained until a separately reviewed
publication, so repository runtime-admission checks may remain adverse while the
fresh candidate's own source/byte custody is valid. Those are separate claims.

## Continuation boundary

Mission began at 10:40 UTC and must end by 14:40 UTC on 13 December 2026.
At 13:40, prioritize integration, executable qualification and delivery over new
features. Retain failed tests, source identities, runner logs and precise remaining
steps. Do not merge or promote this experimental product automatically. Owner
Windows 11 / TITAN RTX / Compatibility evaluation remains a separate gate.
