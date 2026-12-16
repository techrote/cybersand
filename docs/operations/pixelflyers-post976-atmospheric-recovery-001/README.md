---
title: PixelFlyers post-976 atmospheric and aircraft recovery
status: Current
document-kind: guide
scope: Integrated experimental aircraft recovery, exact donor selection, shared ownership, qualification and delivery status
canonical-for: [pixelflyers-post976-recovery]
last-reviewed: 2026-12-15
related-documents: [../pixelflyers-post976-owner-guide.md, atmosphere.md, delivery.md, ../../research/pixelflyers/post976-recovery-intake.md, ../../architecture/workbench-mechanical-material.md, ../../architecture/data-ownership-and-lifetimes.md]
---

# PixelFlyers post-976 atmospheric and aircraft recovery

## Integrated Linux compatibility on 15 December 2026

STRATA run 49657576997 on c496af2d94 failed its Linux runtime floor.
The candidate extension (SHA-256
`0772df296134ea09dedb295925a1e6f07fdbe7fa1da8a710a565c923392886b0`)
imported `std::string::_M_replace_cold` at GLIBCXX_3.4.31. The required
maximum remains 3.4.30. Candidate 0aeabfeeaf11fbff473bcc614339c03e572c22c4
copies region identifiers one byte at a time up to the first excess byte.
The native owner still refuses IDs over 64 bytes. The Godot structure
regression exercises 64 and 65 bytes with multibyte characters.
Run `bash tools/check_linux_runtime_floor.sh` on the installed Linux pair
and `godot --headless --path godot --script res://tests/pixelflyers/test_aircraft_structure.gd`
on an imported project with the selected runtime. Check the publication
receipts for the actual selected source and platform results.

The integrated launcher test scrolls the expedition and legacy controls
into view at 1280 by 720 before pointer input. Earlier checks failed on a
missing atmosphere cache entry (49647987701) and menu navigation (49649087339).
Both platforms passed 49652478549 on 6722d09c5d. That result predates the
Linux compatibility change.

In the 6adb4984 Windows evaluator, use Flight & Wind Lab, Experiments,
Water landing, Prepare preset, Start recording, then Run reproducible inputs.
Stop recording before Export JSON log. Completing the preset alone does
not start a recording despite the completion message. A TITAN RTX repeat
recorded 76 observations over ticks 10 through 760. The 600-step preset
left the Pelican pitched in a narrow basin. Open-water stability remains
unverified.

## Integrated Pelican check on 15 December 2026

The earlier #1013 measurements below describe the original donor. On the
integrated branch the Pelican requests maritime-v2. This excludes legacy Water
contact support so that the displaced-volume response carries the aircraft.
The model field is optional for floatplanes. Other aircraft and global Water
defaults are unchanged. Earlier experimental setups containing the old Pelican
definition fail the existing definition-hash check. Retain the original evaluator
and save for those setups. No migration is attempted.

The first integration runs 49626561012 and 49631350869 retained the original
damage failure. Windows checkout then licence download failed in successive runs.
Linux lacked native Flight Lab focus on bare Xvfb. The hosted workflow now prepares
long paths, fetches the current mirrors under the existing licence hashes and starts
Openbox on the private Xvfb display for the live test. Manual integration workflows
recognize codex/recover-air. Qualification and owner acceptance are separate.

Local Windows 11 headless check of ab5e6a0b60fdc5daad93bc7a0059fa950eebbb34,
including the Pelican code and witness from d172cc7c6fbb56fba9004a049692abb37653dba7.
From a clean Godot project archive with Windows native artifact 16925329574
(run 49637249840, source 3d7ee19f367cd910e6692cf7493157ce7fcc0ad5),
the retained Rapier 0.35.2 DLL and Godot 4.7 stable console, run the headless
editor import and then `godot --headless --path godot --script res://tests/pixelflyers/<case>.gd`
in an isolated profile. No explicit local timeout. SHA-256 in native, Rapier and console order:

- 94d1823fbb3c2744873bf36cdf9532565138dfe8322e2d9e6048b5003cf872de
- 8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22
- d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c

`test_aircraft_hydromechanics` passed 31,732 checks. Intact and damaged
attitudes at 600 steps were 0.1230 and 0.6658 radians. The difference exceeds
the original 0.2 requirement. Depth increased by 12.14 cells.
`test_aircraft_hydrostatic_witness` passed 7,282 checks with zero legacy
contact contribution in both cases. `test_catalogue_flight` passed 55,364
assertions. These measurements do not establish graphical performance or pilot feel.

Run 49637453167 passed the Linux gameplay suite and the live X11 receipt
recorded 110 checks. Its verifier incorrectly demanded Windows even on Linux.
The live runner now selects the expected display from the host. Replaying the
archived log from artifact 16928440178 passed for X11 and failed for a Windows
expectation. Headless is never an admissible display for this test.

## Historical donor status

**Delivered for assessment; Experimental / Draft / HOLD. Do not merge.**

[Implementation PR #1013](https://github.com/techrote/cybersand/pull/1013) recovers
the substantial atmospheric aircraft subsystem on admitted main
`bd060b2c8da15a69c1f00b68fdb26e88c92591c5` (tree
`2ee4cac36d80d55e6b7292f6ae6b0187cdc51da3`). Exactly three actual specialists
owned atmosphere, aircraft and Workbench/qualification, with shared-file
integration supervised separately. The original mission began at 10:40 UTC on
13 December 2026 and has a four-hour ceiling.

The **frozen application and evaluator source** is
`ae8e0fe99842be0162051645bd6e3809d9cc5853`, tree
`6043923cec7a0a11595ce01b38688612365bf2dd`. Subsequent commits contain scoped
qualification workflows and evidence documentation, not changes to this
application. The [delivery register](delivery.md) gives the verified portable
ZIP, direct download, complete source identities and continuation priorities.

Both hosted platforms completed **36 of 37 application processes**. The sole
application failure is the unchanged Pelican damage-attitude threshold.
Windows native-pad takeoff/landing, rendered galleries, native Lab/input and
continuous ordinary-input recording passed. Linux standalone native suites
passed in normal and ASan/UBSan modes. The independent portable archive audit
passed **47 checks**. These scoped results do not establish owner hardware
acceptance, severe-storm endurance or complete aircraft-system admission.

## Exact donor recovery and scope

The admitted PixelFlyers directory contained only `flight_model.gd`. Recovery
restores twenty PixelFlyers modules plus seven atmospheric components, with
aircraft structure, propulsion, payload, progressive damage, instrumentation,
camera and laboratory integration. It uses current shared actors and the
material Workbench.

The [donor and adverse-result register](../../research/pixelflyers/post976-recovery-intake.md)
identifies the original branches, exact commits and historical campaigns.
The requested checkpoint is `a76dcbf993a14251582c9fc86a59ad205bfa5019`.
The stable comparison is `b0acff0546d80acf076e965ea610720314e5f2bc`;
reviewed closure modules are selected from
`9d65055d4f515b40e05c8f0c385404a5360da72d`. Latest-head status was not treated
as proof of the strongest working application.

Historical run 47592741517 passed the original Linux application, Windows build
and Windows evaluator, while both later endurance jobs failed and runtime
publication was skipped. The seven historical Windows timeouts were dependency
parse failures before flight, not seven measured trajectories. The recovered
runner imports a fresh project before scripting and reports startup failure
without consuming all route deadlines. Historical Storm Corridor continuity
failure and Alpine Soaring inconclusiveness remain separate open results.

Arcadelander and ordinary STRATA selection remain as admitted. Advanced aircraft
require explicit selection. The dedicated **Start PixelFlyers.cmd** entry opens
the compact paused 512 by 512 AEROLAB with Wisp; it does not change another
entry point's default. Flight & Wind Lab is accessible from ordinary Workbench
quick actions and Commands. Water Lab, Controls and Stop / Cancel remain
accessible when the control shelf is collapsed. The
[owner operation guide](../pixelflyers-post976-owner-guide.md) documents ordinary
controls and snapshot semantics.

Ten aircraft have different propulsion, loading and aerodynamic arrangements:
Wisp, Albatross, Kestrel, Stratus, Helix, Atlas-Air, Nimbus, Pelican, Icarus and
Zephyr. Most fixed-wing entries have authored initial launch velocity; this is
an initial condition, not continuing velocity steering or a demonstrated runway
takeoff. The Lab explicitly separates manual flight from bounded assistance.
Impact/environmental erosion is an explicit experimental option.

Seventeen authored environments and seventeen repeatable apparatus definitions
are recovered. Seven canvas dimensions respect the current 8,388,608-cell
ceiling. The donor's 8192 by 2048 proposal exceeds that limit and is excluded.
Recovery does not increase native capacity.

## Physical and native ownership

`physical_actor_session.gd` retains current session, epoch, native-generation,
transactional roster, retirement custody and main-thread Rapier ownership.
`AircraftRig` joins the actor catalogue. Its bounded physical forces and torque
reach the current mechanical step. Aircraft material geometry supplies mass,
centre of mass and inertia through the native structural owner.

The physics bridge marks aircraft through immutable `material_geometry`
metadata. Geometry/cargo reconstruction preserves COM-relative compound mapping.
Aircraft use a bounded 128-rectangle per-body lane; ordinary actors retain the
original eight-shape lane and total capacity remains 32,768 rectangles.
Aircraft material sweeps have a 128-cell corner-travel envelope with at most
half-cell sample spacing. Existing ordinary sweep and boat mass/flooding
contracts remain separate. Narrow COM-origin and reconstructed-aircraft wake
corrections were required for real physical execution.

The simulation worker performs payload transfers at its existing exclusive
native World boundary. Copied requests/receipts carry actor, session, epoch and
generation identity. Stop cancels a held request while preserving its inventory;
fresh accepted input re-arms release. Retirement resets the owner. World
material release is a bounded whole-cell transfer, not a claim of conserved
cargo-flight momentum or a new parcel-fluid solver.

Atmosphere advances once per completed mechanical delta; rendering and sampling
cannot advance its clock, and pause freezes it. Wind, gusts, local disturbances,
relative airflow, lift and drag are bounded planar gameplay models. Authored
thermals, ridge/valley fields and cloud/exhaust proxies do not solve conserved
gas, heat, terrain-derived meteorology or aircraft wakes. See the
[atmospheric model and cost contract](atmosphere.md).

No obsolete Main, SharedWorkbench, renderer, simulation worker or native World
is wholesale merged. Godot 4.7, Rapier addon 0.35.2/crate 0.35.1, native gas/liquid
architecture, material IDs and the eight-byte Cell remain the foundation.
Unmerged #1005/#1011/#1012/#1009/#1000/#1006/#1004 changes are not consumed.

## Independently reviewable persistence prerequisite

Ordinary save/reopen found that the material codec still capped 4M cells while
native Workbench admitted 8M. Default JSON precision also rounded weather seconds
away from its companion clock. [Draft PR #1014](https://github.com/techrote/cybersand/pull/1014)
isolates exactly three files on admitted main, commit
`bda9db9984d26fcd9982fe864a847af335f84263`, tree
`d1fafe6785fd6407c61fbf4b379e9e81903d2ab9`. The same patch is integrated here.

The codec uses existing 8192-side/8M-area limits, retains 1 MiB metadata and
16 MiB LE16 material planes, enforces absolute area even with an oversized caller
budget, and uses full-precision JSON for length admission and writing. Atomic
container/version/material validation remains unchanged. This is independent
of #1012's authored-reader prerequisite.

On integrated application ae8e0fe, both hosted Linux and Windows actually saved
and reopened 8192 by 1024 and 4096 by 2048 native Worlds, comparing each complete
16,777,216-byte material plane. The Linux standalone codec passed 262,196 checks
in each normal and ASan/UBSan mode. These are integrated-source witnesses, not a
claim that the standalone #1014 head ran the complete aircraft campaign.

Aircraft snapshots retain material identities, surviving geometry, cargo,
atmosphere and motion. Fractional World liquid quantities restart from material
defaults; flow, pressure, heat/reaction timers restart and airborne World parcels
are not saved. Reopen starts paused and does not retain held control inputs.
This route is not a complete deterministic replay.

## Executed qualification and feature disposition

The complete [Linux record](../../research/pixelflyers/post976-hosted-linux-qualification.md),
[Windows record](../../research/pixelflyers/post976-hosted-windows-qualification.md)
and [visual/focus review](../../research/pixelflyers/post976-final-visual-review.md)
bind execution to source, native bytes, original logs and immutable artifacts.
The [delivery register](delivery.md) distinguishes application, workflow and
documentation commits.

| Capability | Disposition | Executed evidence and boundary |
| --- | --- | --- |
| Ten aircraft and native structure/mass/COM/inertia | Implemented; scoped components and application cases qualified | Ten-model startup/input, force distinctions, actual material geometry and reconstruction execute. All-flight-envelope acceptance remains open. |
| Relative airflow, gusts, lift/drag and spatial fields | Implemented; scoped physical/numerical qualification | 20,032 atmospheric checks, including 8,192 exact-output donor comparisons; live calm/gust input sequence and coupled operation. Not conserved CFD. |
| Native payload release and changed mass | Implemented and witnessed | Actual Nimbus Water transfer, stock and mass changes, custody receipts, breached compartments. Full destination cargo mission and continuous momentum conservation are not established. |
| Structural damage and consequences | Implemented; bounded physical witnesses | Native terrain impact, progressive removal and changed mass/inertia, reconstructed ownership, material conversion and fragment ledgers. The recorded wing cut is a Lab action, not a collision. Its particular cut leaves reported control authority at 1.0. |
| Ordinary rigid actor contact | Implemented and witnessed | Separate Wisp/barrel encounter: 1,302 checks with gravity/aerodynamics, exact pair impulse and finite continuation. Not an emergency recovery witness. |
| Manual calm takeoff and landing | Qualified in this scope on both hosts | Stock Wisp, ordinary P/W input over a native pad, 7,127 checks and 790 consecutive physical observations each. Measured ground support, 90 airborne hold steps and 60 settled steps. Fixed-wing/crosswind/damaged-aircraft landings remain open. |
| Lab, weather controls and ordinary input | Implemented; Windows qualified; Linux follow-up application qualified | Windows native Lab 100 checks. Original bare-Xvfb Linux live attempt failed before input; Openbox follow-up application passed 108 checks, then the unchanged observer rejected its Windows-only display contract. No assertion relaxed. |
| Persistent geometry, cargo, atmosphere and 8M material planes | Implemented; hosted application round trips qualified | Workbench 277 checks on each host, both principal material-plane reopens and three actual native-world traversals. Snapshot limitations above remain. |
| Pelican Water interaction | Experimental; retained failure | Real flotation, load response and powered exit run. Damage angle delta 0.172510 rad Linux / 0.169407 rad Windows fails the unchanged greater-than-0.2 requirement; depth increase passes. |
| Arcadelander and legacy/simple flight | Preserved; scoped current regressions passed | Seven current boat/roster/legacy/Arcadelander processes pass on both hosts. Dedicated Arcadelander input/lifecycle evidence is included. |
| Environments and route traversal | Recovered; partly qualified | Three bounded force-driven routes pass; six expedition galleries render on Windows. Galleries do not establish sustained-route endurance or safe landing. |
| Continuous gameplay and portable evaluator | Delivered with retained visual/measurement limits | Windows 163 original frames, Linux 199, managed-X11 196. Brief all-black child-window captures are preserved. Verified ZIP has 47 independent audit checks; owner acceptance remains separate. |
| Reactive/NPC reuse | Existing catalogue and bounded policy hooks retained | Autonomous navigation and a larger NPC programme are deferred. |
| Conserved gas/heat, wakes and broad speculative material coupling | Deferred | Existing native material ownership and gas/liquid solvers remain authoritative. |

### What the numerical and physical witnesses establish

Linux standalone normal plus ASan/UBSan suites passed 10/10: structure
5,735,730 checks per mode, compound capacity 10, native World admission 24,
hydromechanics 6,019, material baseline 262,196. This is not complete
Godot/shared-library sanitizer qualification.

The application population is 28/29 original cases, 7/7 preservation cases and
1/1 additional rigid-actor encounter on each platform. Actual impact damage
passed 90 checks. Its focused wall fixture disables gravity/aerodynamics/thrust
to attribute geometry removal to contact with the authored initial 240-cell/second
impact velocity and production erosion/reconstruction. The ordinary rigid encounter and calm flight witnesses separately
exercise active gravity and aerodynamics.

Workbench's mixed five-body operation completed 6,000 physical steps
(100 simulated seconds) with finite stable ownership on each host. That is
not 100 seconds of stable airborne flight. Three native Main/worker/Rapier routes
reached their boundaries: calibrated manual SKYLINE Kestrel (thrust 210),
stock-thrust assisted SKYLINE Kestrel (2100, altitude assistance), and STRATOS
Helix (attitude assistance). Authored initial conditions and assistance are
retained in their records.

Both manual Wisp landing traces have 790 consecutive observations, measured
positive support impulses and maximum clearance 88.566 cells. Pre-touchdown
speed is 6.156964 cells/second, below the unchanged 16 limit. Linux positive
touchdown impulse occurs at physical tick 734, Windows at tick 733. These
are physical contact witnesses, not screenshots substituted for landing.

### Prior results remain historical

The first [19-pass / 10-fail integration](../../research/pixelflyers/post976-local-first-pass.json)
and [repaired local component record](../../research/pixelflyers/post976-local-repaired.json)
remain available. The final local diagnostic attempt reached 33/37; three
externally killed cases complete in hosted execution, while Pelican still fails.
Local native GCC14.2 diagnostic bytes are not relabelled as the hosted GCC13.3
Linux library or Windows LLVM-MinGW/Clang build. Earlier speculative-contact and strengthened
local landing records remain in [takeoff and landing](takeoff-landing.md).

The original no-window-manager Linux Lab failure and the later Windows-only
observer rejection remain separate. The Openbox follow-up proves actual native
Lab input/focus at the application level; it does not make the failed wrapper
exit successful. All-black capture frames remain in the original PNGs and encoded
videos: original Linux frame 45, managed Linux frames 44/124, Windows frames
41/118. Their exact timings and hashes are retained in the visual review.

## Practical performance and measurement limits

These are hosted software-rendering measurements at 1920 by 1080, not predictions
for the owner's Windows 11/TITAN RTX. Windows uses ANGLE/D3D11 with Microsoft Basic
Render Driver; Linux uses X11/llvmpipe. Uncaptured continuous-reference windows
exclude PNG readback and precede the captured Nimbus input sequence.

| Separate quantity | Linux, 10.033337 s uncaptured | Windows, 10.080039 s uncaptured |
| --- | ---: | ---: |
| Rendered frames per second | 20.233 | 10.020 |
| Native ticks per second | 20.332 | 28.373 |
| Mechanical steps per second | 20.233 | 28.075 |
| Mechanical step median | 0.092 ms | 0.088 ms |
| Observed native processing median | 5.233 ms | 3.917 ms |
| Weather update median, excluding spatial queries | 0.005 ms | 0.006 ms |
| Godot tracked static allocation median | 177,963,730 B | 183,526,105 B |

During capture, Linux render-FPS samples have median 14 and Windows 6.
PNG/readback medians are 42.774 ms and 105.038 ms respectively; captured FPS is
not an uncaptured performance result. Timings are observational component
samples, not an additive frame budget or an exhaustive profile of every tick.

Linux actual process RSS, including startup, has median 996,556,800 B and peak
1,047,539,712 B. The Windows sampler follows the console wrapper PID; pinned
Godot starts the GUI engine in another process. Its 4,939,776-byte working set
therefore does **not** establish engine RSS. Godot tracked static allocation and
reported render memory remain separate valid counters. Engine/process-tree RSS
on Windows remains unqualified.

Atmospheric sampling is workload-dependent. For 1/4/16 consumers with nine
queries each, calm median costs are 0.052/0.204/0.816 ms; storm costs are
0.421/1.669/6.580 ms, with storm p99 0.466/1.782/7.472 ms. These isolated costs
include spatial queries and cannot be replaced with the much smaller shared
weather-update counter. The bounded model is useful, but dense storm fields
are a real scaling cost. No giant Water ocean is used as the principal flight
performance criterion.

## Delivery and continuation

The archive contains the pinned engine, fresh native DLL, original Rapier bytes,
source manifest, actual controls guide and sixteen command launchers including
**Start PixelFlyers.cmd**, **Verify Package.cmd** and **Collect Diagnostics.cmd**.
Fresh extraction and ordinary launcher/import completed on hosted Windows.
The independent audit verifies all 2,540 archive members, 2,539 manifest files,
2,520 source-map entries, 230 native inputs and three builder inputs.

The Windows campaign remains failed overall because of Pelican; the Linux
campaign remains failed overall because of Pelican and its original live gate.
The independently audited candidate remains usable and downloadable for
assessment. It is not renamed an all-gates-passing release.

Continue with a bounded Pelican physical-response investigation, child-window
capture readiness/classification, explicit platform-specific evidence contracts
and correct Windows engine/process-tree RSS. Then qualify representative manual
fixed-wing, crosswind and actual damaged-aircraft recoveries plus the retained
severe-storm route before broader admission. Preserve the exact evaluator while
the owner assesses it; publish a new immutable candidate if application changes
are necessary. Do not automatically merge.
