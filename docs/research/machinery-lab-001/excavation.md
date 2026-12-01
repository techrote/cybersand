---
title: Machinery laboratory excavation and grading
document-kind: research
status: Current
scope: MACHINERY-LAB-001 opt-in command proposals, exact native cargo observation and bounded grading apparatus
canonical-for: [machinery-lab-excavation]
last-reviewed: 2026-12-01
related-documents: [../../systems/pixeltanks-equipment.md, ../../systems/pixeltanks-terrain.md, ../../architecture/rigid-body-and-cellular-coupling.md]
---

# Excavation, custody and profile grading

This experiment consumes the existing PixelTanks native terrain and equipment
contracts. It introduces no material kernel, rigid-body ownership policy, soil
strength law or hydraulic-fluid simulation. It remains **Draft/HOLD**.

The [helper](../../../godot/scripts/machinery_lab/excavation.gd) proposes bounded
commands from the host's actual tool pose and audits copied native cargo values.
The host retains its established order: sample machinery, publish occupancy,
apply native material requests, update cargo mass, publish final coupling, step
native material, then step the selected Rapier owner. The helper never invokes
native mutation or PhysicsServer itself.

## Reusable boundary

| Method | Responsibility |
| --- | --- |
| `configure(terrain, bucket_id)` | Bind one existing terrain facade and one native cargo bank. Pin the native object and World generation. Seed the accounting window from already-carried cargo. |
| `set_grade(points)` | Admit two to eight finite points with increasing x. The horizontal span is at most 512 cells. Profiles can describe a level, ramp or trench. |
| `propose_grade(actual_tip, forward)` | Inspect at most a 13 × 13 local crop and propose at most four one-cell pushes above the desired grade, within six cells of the actual blade tip. |
| `propose_capture(actual_mouth)` / `propose_dump(actual_mouth)` | Produce the inherited bounded bucket command: radius four and at most sixteen transferred cells. |
| `observe_receipts(receipts)` | Validate an ordered batch of at most eight receipts, including each intermediate carried count, then compare its final count with actual native cargo. |
| `manifest()` | Copy material quantities, full tuple multiplicities, thermal range and native model mass. These observations never become another inventory owner. |
| `measure_grade(region)` | Measure cut/fill occupancy and surface error in a crop no larger than 128 × 96 cells. A survey with no profile overlap is unavailable, not a zero-error success. |

The host assigns its existing equipment/global request identities. Observe a
whole native batch after execution, or observe each command immediately after
executing it. Observing early receipts individually after later commands have
already changed the same cargo bank is an invalid observation order.

The native implementation remains authoritative for material eligibility, source
and destination masks, capacity, hard barriers and diagonal corner occlusion.
The grader chooses one-cell footprints so it cannot accidentally include cells
below the requested profile. It does not fill a deficit from nothing. Excess
matter must be pushed to a reachable vacancy; insufficient space produces the
existing blocked result. Captured matter must be explicitly dumped.

## Material accounting and lifecycle

The verified equation for one bound observer is:

`initial carried + collected = current carried + deposited`

Pushing changes positions and does not alter the cargo equation. Pushed counts
measure actual native transfers; moving the same grain on several passes earns
several transfers, not several newly created grains.

The existing native cargo owner retains material, state_a, state_b and raw
temperature. Its eight banks each contain at most 512 tuples. Thermal and
chemical evolution is paused while a tuple is carried. This is a declared
storage approximation; the laboratory does not claim a calibrated heat balance
or continuum momentum conservation.

An accepted receipt must have a new native identity, bounded transfer counts
and a carried count consistent with both the preceding receipts and actual
native storage. A future identity cannot invent a native acknowledgement.
Duplicate and foreign observations earn no accounting credit. A contradictory
receipt stops further proposals. An unavailable audit reports an unavailable
difference rather than a false zero loss.

Replacing or resetting the World invalidates the bound observer. Rebind only
after the host has reconstructed native World and cargo ownership. The helper
does not serialize solver internals, silently copy cargo into a second owner,
or erase cargo during observation failure.

## Executable apparatus

The [Godot apparatus](../../../godot/tests/machinery_lab/excavation.gd) requires
the actual source-matched native mechanical extension. It exercises mixed
Sand/Salt collection and dumping, exact capacity, blocked dumping, receipt
refusal, World-generation replacement, and level/ramp/trench grading.

Each grading witness starts from the same bounded twelve-column bank. Its
script supplies contact samples to isolate the material operation; it does not
claim that a tracked vehicle traversed those samples. It verifies that every
proposal stays near its supplied contact, every cut stops at the desired
profile, all displaced matter appears in the measured berm, and both species
are conserved. It then advances 120 actual native ticks and reports settling
drift separately.

The [native apparatus](../../../native/tests/test_machinery_excavation.cpp)
checks a complete independent multiset of material/state/temperature tuples
across 512 parcels, all admitted powder species and all eight banks. It
reconstructs fresh native and cargo owners, tests masked deposit and all eight
push directions, retains wall/corner/capacity/quarantine failures, and performs
24 World lifetimes with 2,400 actual native ticks.

Powered boom/stick/bucket transport and density-dependent bucket mass continue
to use the inherited
[native-to-actual-Rapier excavation witness](../../../godot/tests/pixeltanks/equipment_native_terrain.gd)
and
[coupled evolving-World excavation witness](../../../godot/tests/pixeltanks/equipment_runtime_excavation.gd).
Those witnesses remain separate default qualification gates through the
[native-terrain wrapper](../../../godot/tests/machinery_lab/inherited_native_terrain.gd)
and [evolving-World wrapper](../../../godot/tests/machinery_lab/inherited_excavation.gd).
The wrappers retain their original assertions and terminal reports. Both passed
on the final delivered source on hosted Linux and Windows, as recorded below.
The profile apparatus cannot substitute for physical articulation or solver cost.

Run the focused Godot witness with:

```text
Godot --headless --path godot --script res://tests/machinery_lab/excavation.gd -- --machinery-output=excavation.json
```

Compile the native apparatus against the repository's ordinary native core
sources in both normal and address/undefined-sanitized builds. Its output
distinguishes native command timing from Rapier solver timing. No numerical
timing is treated as a target-PC performance guarantee.

## Rigid bucket contact and bounded limit impact

The [collision witness](../../../godot/tests/machinery_lab/bucket_collision.gd)
uses the production boom, stick and bucket with the selected Rapier bridge.
Its chassis is a fixed laboratory reaction frame and gravity is zero. This
isolates external rigid contact and articulation limits; loaded operation in an
evolving native World is covered by the separate inherited excavation witness.
It does not measure soil cutting resistance or whole-vehicle tipping.

Matched free and blocked controls each execute 960 controlled fixed steps at
1/60 second. The blocked case approaches a named static rectangle from six
cells of initial clearance and drives for a 600-step phase that includes
sustained contact, then removes only that obstacle and runs another 360 steps. Contact is
read from the bucket's actual physics contacts. The deepest transformed bucket
corner measures penetration throughout the blocked phase. The fixture never
rewrites a measured body transform after the apparatus starts.

At step 540 both controls also receive a reciprocal angular impulse within the
remaining production actuator cap. The free control must already be within
0.03 radians of its actual upper joint stop. The fixed acceptance bounds are
0.75 cells of bucket penetration, two cells of pin error, 0.12 radians of
joint-limit error, and the production torque cap of 24,000 model units. All
body poses and velocities must remain finite. Continued driven contact, travel
after removal, agreement with the free endpoint and complete teardown are
required independently.

The [preserved premature-impact receipt](evidence/integration/bucket-collision-premature-impact.json)
records an earlier development protocol that struck at step 180. Its free
boom was still 0.040704 radians from the stop, so the unchanged 0.03-radian
precondition correctly failed. The final protocol waits longer before the same
bounded impulse. This is a fixture preconditioning failure, not evidence of a
collision or solver failure. The
[development receipt](evidence/integration/bucket-collision-development-receipt.json)
retains the source/runtime scope and exact three-constant reproduction recipe;
it is not relabelled as final hosted qualification.

## Final source qualification of the physical gates

[Run 46567223558, attempt 1](https://github.com/techrote/cybersand/actions/runs/46567223558)
qualified source `b5c04e0796bda6ee32e15f26280cb69f90a448b4` on hosted Linux and
Windows. The original [Linux report](evidence/final/linux-qualification.json)
and [Windows report](evidence/final/windows-qualification.json) have identical
2,908-entry source-input snapshots. The following four suites passed with no
failed assertions; each original process log, terminal JSON and emitted JSON
was checked for agreement.

| Default suite | Linux checks | Windows checks | Completed protocol |
| --- | ---: | ---: | --- |
| `bucket_collision` | 39 | 39 | Free and blocked/removal controls, 960 controlled steps each. |
| `inherited_support` | 47 | 47 | Retracted legs, deployed legs, and deployed legs with the front footing removed. |
| `inherited_native_terrain` | 53 | 53 | Actual blade/bucket transport with the cellular clock paused; 20 blade and 350 excavator physics steps. |
| `inherited_excavation` | 14 | 14 | Evolving World and Rapier, capture, saved reconstruction, powered lift and complete dump; 545 coupled ticks. |

Both platforms recorded 567 named bucket-contact ticks under continued actuator
demand and maximum corner penetration of 0.005417 cells. Removing the obstacle
allowed about 18.30 cells of further powered travel; the final endpoint was
within 0.055 cells of its free control. Maximum pin error stayed below 0.096
cells and maximum joint-limit error below 0.000219 radians. The free stop gap
before impact stayed below 0.000464 radians. These are observations of this
bounded fixture, not universal load ratings or bit-identical replay promises.

The [unchanged physical-support witness](../../../godot/tests/pixeltanks/equipment_outriggers.gd)
remained a separate gate through its
[wrapper](../../../godot/tests/machinery_lab/inherited_support.gd). In its 120-step
measurement window, mean absolute loaded tilt fell from about 0.368 radians
with retracted legs to 0.0345 radians
with deployed legs on both platforms. Removing the front footing raised it to
about 0.990 radians on Linux and 0.983 on Windows. Support loss remains an
explicit negative mechanical result.

In the evolving-World witness both platforms collected 15 Sand cells, retained
all 15 through reconstruction and returned all of them to the World. Final
cargo was zero and the native Sand count returned to its initial 1,250. The
observed 545 ticks comprise 540 fixed protocol ticks and five unloading ticks.
The completeness gate admits the inherited protocol's one-to-360 unloading
ticks and requires the total to equal 540 plus the reported unloading count;
it does not freeze a platform-specific dumping duration. These cloud results
do not establish owner physical machinery feel.

## Findings and disposition

Development execution on 1 December 2026 used Godot 4.7 and the frozen
PixelTanks native source, with the laboratory source delta recorded separately.
Exact-source hosted results belong to the mission evidence bundle.

| Mechanism | Disposition | Reason |
| --- | --- | --- |
| Native bounded powder cargo and conservative relocation | Production candidate inherited from PixelTanks, subject to integration qualification | Single native custody owner, finite capacity and exact preserved tuples. |
| Cargo manifest and receipt accounting observer | Production candidate | Does not alter authority; makes missing, duplicate and contradictory observations explicit. |
| Contact-bounded profile grading proposals | Experimental | Meaningful level/ramp/trench cuts with measured berms, but no force-derived cutting or soil-strength model. |
| Exact graded shape remaining fixed in loose powder | Reject as a claim | Native settling moves the ground after the cut; the profile is a target, not a new material constraint. |
| Arbitrary wall excavation or liquid capture | Outside this candidate | Native admission preserves the existing eligibility boundary. |

The initial actual native profile runs cleared 144, 209 and 216 above-grade
cells for level, ramp and trench respectively. Each cut had zero missing matter
and zero unintended below-grade removal. After 120 native ticks the same loose
material settled, yielding mean surface errors of approximately 13.58, 9.50 and
8.92 cells. This negative result is useful: stable earthworks depend on the
ground owner's eventual support/strength/compaction semantics. The machinery
laboratory must not fake those semantics by freezing the terrain.

Mechanical cutting resistance remains an explicit approximation. The native
terrain command is bounded bulk displacement, not a force-based granular
fracture law. A later TERRAMECHANICS contract can refine support, cutting and
deposition responses through the same narrow boundary. Owner physical Windows
feel, real-machine physics and cross-platform bit-identical trajectories are
not established by these cloud witnesses.
