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
checks passed 21 cases and pinned 4.7 reproduced the rounding cause. The original
full native fixture compilation was killed by the diagnostic host memory limit;
its result remains unqualified until the new native build and hosted execution.
This prerequisite is distinct from #1012's authored-reader helper; no unmerged
#1012 implementation is consumed. It does not expand the admitted canvas limit.

## Implementation and qualification register

| Capability | Implementation | Qualification at first integrated checkpoint |
| --- | --- | --- |
| Ten differentiated aircraft, material structures, mass/COM/inertia | Recovered native header and current actor adapters | Native structure and pure force checks passed; integrated runtime pending. |
| Relative airflow, gusts, lift/drag, authored thermals and spatial fields | Recovered bounded atmosphere | Pinned 4.7 exact 8192-query comparison and 20,032 checks passed; coupled gameplay pending. |
| Payload carriage, release/collection and changed mass | Recovered and generation-fenced | Original ownership tests recovered, including stop cancellation; integrated execution pending. |
| Progressive damage, debris and damage-dependent flight | Recovered material owner and force paths | Native structural checks passed; actual impacts and post-impact handling pending. |
| Wind Lab, weather controls, configuration, save/reopen | Adapted into current SharedWorkbench | Original controls/lifecycle/persistence witnesses recovered; actual execution pending. |
| Seventeen authored environments and compact assessment route | Recovered; seven current canvases | Source available; original route failures remain open. |
| Continuous ordinary input and actual screen capture | Scoped witness and hosted pipeline | Pending resulting-source execution. |
| Reusable NPC/reactive actors | Existing actor catalogue and policy hooks retained | No comprehensive autonomous aircraft navigation programme claimed. |
| Conserved gas/heat transfer, aircraft wakes, terrain-derived meteorology | Deferred | No competing solver or speculative material coupling introduced. |

B's component verification includes 5,735,730 native structural assertions,
6,019 hydromechanics assertions, 10 compound-capacity cases, 15,615 pinned-engine
force checks and 4,500 exact legacy force comparisons. These are source-level
component witnesses and do not qualify takeoff, landing, collisions or owner
hardware. A's measured isolated atmosphere batches are documented separately;
they are not renderer FPS or full-application performance.

## Source-matched execution and portable delivery

The scoped `pixelflyers-post976.yml` workflow runs only after an explicit request
file or its workflow changes on this branch. It builds fresh native libraries
from complete captured source inputs and retained toolchain pins, executes on
GitHub-hosted Ubuntu 24.04 and Windows 2022, and tests the actual extracted
portable Windows application. It imports each clean project before scripting and
rejects parse/script/load errors even when Godot returns zero.

The original 29 application processes, seven current boat/roster/legacy/Arcadelander
preservation processes, native normal/sanitizer population,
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
