# Owner playthrough refinement 001: PixelTanks checkpoint

Status: **Experimental / Draft / HOLD for owner evaluation**. This checkpoint
addresses the tank and engineering feedback in [issue #983](https://github.com/techrote/cybersand/issues/983).
It delivers independently qualified control corrections and a bounded full-size
Excavator load cycle. The original Scout/Mammoth climbing and drop backlog remains
unresolved, with the failed intervals retained. No owner hardware acceptance
or mainline promotion is claimed. Start with the
[ordinary Workshop owner guide](owner-playthrough-refinement-001-pixeltanks-owner-guide.md)
for the latest literal mouse-and-keyboard route.

## Delivered control correction

Source `5e46b5178792d3232a2dbb29a4541bf756cb1e66`, based on the assigned
`521cf16d94e16e49811fd4707556b96fcc642c36` foundation, adds a visible **Latch brake · H**
button to the ordinary Workshop. H deliberately toggles it; the engaged caption
becomes **Release brake · H**, with a persistent HUD indication. Ordinary held
braking remains available. Equipment-mode S continues to operate the boom and
Down remains the held brake. Both Centipede sections receive the lead brake.

The latch is vehicle state, survives focus and control-mode changes, and is
included in continuation saves. Old saves default to released. A malformed saved
latch is refused before adopting the candidate. Latching supplies the existing
bounded physical brake demand: it does not freeze the chassis, eliminate momentum
or guarantee a hold beyond the available friction.

The visible **Foot friction** setting adjusts the selected machine's real support
foot physics materials immediately. The default remains 0.85; the admitted range
is 0–1. Configuration and continuation preserve the value. Changing it wakes the
feet and chassis so the new contact response can be observed. Ordinary foot
stroke, support force/power limits, winches and equipment configurations remain.

## Executed qualification on 13 December 2026

The controls source was staged separately from unselected geometry candidates.
Both runs used the exact official Godot 4.7 engine and committed foundation
native/Rapier bytes. The ordinary Workshop was instantiated and received actual
input events, physical feet completed 180 coupled turns, and native continuation
was saved and reopened. No chassis freeze or post-start terrain painting was used.

| Run | Result | Evidence scope |
| --- | --- | --- |
| Exact controls source, headless | 208 checks, zero failures | H/Tab/S/Down behavior, deliberate release, focus, physical-material readback, bounded support work, native save/reopen, old-save compatibility and malformed-state refusal. |
| Exact controls source, X11 graphical | 210 checks, zero failures | Same checks plus two actual Workshop screenshots, visually inspected with engaged and released brake captions and deployed supports. |

Engine: `4.7.stable.official.5b4e0cb0f`.
Native SHA-256: `e8ba4c7b494f7f977dd79472052b61c61f670b24857aafb4394cbe7090f3c885`.
Rapier SHA-256: `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`.
The graphical run used Xvfb/OpenGL llvmpipe; its images establish presentation and
contact state, not target GPU performance. Reports contain the complete product
and fixture hashes. A compact evidence manifest accompanies this checkpoint.

Repeat the application case with the pinned engine and qualified extension:

```sh
CYBERSAND_OWNER_TANKS_OUTPUT=/absolute/evidence/directory \
MECHANOGENESIS_SOURCE_SHA=$(git rev-parse HEAD) \
/path/to/Godot_v4.7-stable_linux.x86_64 --headless --path godot \
  --script res://tests/pixeltanks/test_owner_equipment_controls.gd -- \
  --pixeltanks-mechanogenesis --pixeltanks-world=open_sandbox \
  --pixeltanks-canvas=1024x512 --pixeltanks-vehicle=excavator
```

The terminal marker is `OWNER_EQUIPMENT_CONTROLS`; a graphical run additionally
writes `equipment-latched-supports.png` and `equipment-brake-released.png`.

## Original physical failures retained

A separate actual route replay uses the original **Granular Laboratory**, fixed
1/60 coupled timestep, one native worker and a 1024 × 512 canvas. It holds the
brake for 120 turns, drives at 0.65 for 1,140 turns, then brakes for 180 turns.
Native material and Rapier each progress once per completed turn. Position,
physical pitch, station loads, slip, material receipts and the first failing
interval are retained. Finite/custody success is reported separately from useful
travel. The graphical baseline uses the exact foundation product source.

| Original vehicle | Furthest chassis x | Peak absolute pitch | Actual observed outcome |
| --- | ---: | ---: | --- |
| Scout | 149.26 | 3.14 rad | Overturned before crossing the first bank. |
| Mammoth | 146.02 | 0.85 rad | Rear-loaded stall at the first bank; three hull contacts at the first sustained stall. |
| Excavator | 119.89 | 0.32 rad | Extended default tool meets the bank; this is not evidence about a stowed travel pose. |
| Centipede | 419.37 | 0.69 rad | Climbs both bank rises and continues; retained positive comparator. |

The Scout first exceeds 0.85 rad at turn 288. It has lost front support and
concentrated its load on the rear stations, with **zero** hard hull contacts at
that interval. The Mammoth's first one-second stall is turn 494, x=145.01,
pitch −0.832 rad. Its observed virtual slip is about 1.0 and its rear stations
carry most of the reaction. These are physical failures, not display-speed faults.

Unselected trials widened the station span, fitted hard-surface footprint normals,
projected circular support radius and evaluated constant-power gearing. They
improved some first-bank outcomes but did not consistently qualify across the
original stair/drop route. For example, full-span projected radius let Scout pass
the first bank (x=202.37, peak 0.70 rad), while a widened-span/hard-normal variant
worsened its subsequent stair-route landing. No blanket geometry or motor-rating
change is justified by those results. Candidate recipes and receipts remain in
the evidence archive for follow-up rather than being relabelled as passes.

Two final bounded investigations were also rejected. A finite circular-contact
trial completed 2,400 Mammoth turns without a native refusal but remained blocked
at x=146.86, peak pitch 0.382 rad, with no hard hull-contact turns. A separate
soil-slip probe reopened the same real native/Rapier continuation at turn 720,
then held the brake for 600 turns and attempted 360 turns of restart. Replacing
the native contact's solver velocity with completed-pose transport velocity
increased late-hold shear moves from 335 to 419 and reduced restart travel from
9.66 to 1.42 cells. The measured transport was not zero, so this did not establish
a spurious stationary-shear correction. Neither candidate was selected. Their
reports, the matched continuation and unapplied patches accompany the final UI
evidence; native capacities and the original soil policy remain unchanged.

## Short owner check

Open **PixelTanks** from the ordinary launcher. Select **Excavator**, **Open
Sandbox**, and **512 h × 1024 w**, then build. Press H: the button and HUD must
show the latch. Tab into equipment mode; W/S must move the boom while the brake
remains engaged. Press O to deploy supports and inspect the feet-touching count.
Set Foot friction to 1.0 and exercise the equipment. H deliberately releases the
latch; Down still brakes while held. Save/reopen while latched and confirm the
same latch and friction value return.

For the retained physical comparison select Granular Laboratory, rebuild Scout,
Mammoth and Centipede separately, and apply the same approach speed. Keep failures
in the report. Rebuild original Suspension Laboratory for the stair ascent and
ledge landing. Use **Carry pose** before evaluating an excavator travel attempt;
record bucket load, support state, brake state and whether terrain assist was used.
Pose buttons enter Equipment mode; press Tab back to Drive before travelling.

## Issue disposition at this checkpoint

| Owner item | Disposition |
| --- | --- |
| Visible equipment-mode brake latch | **Corrected** in source; headless and graphical execution qualified. Owner physical evaluation pending. |
| Configurable support-foot friction | **Corrected** in source; actual foot materials and persistence qualified. This alone does not establish loaded stability. |
| Stair contact glitches, rear snagging, distributed bearing and granular climbing | **Improved narrowly / unresolved overall**: unreachable suspension reactions and World-edge pressure-pad refusal are corrected. Original Scout/Mammoth bank and ledge failures remain; unqualified contact candidates were not selected. |
| Pitching, grounding and loaded excavation/deposition stability | **Improved** for the full-size Excavator: the latest ordinary UI route collects, lifts, returns and deposits 128 cells in 5,497 turns, peak pitch 7.72 degrees. Full bucket capacity, steep grades and other chassis remain unresolved. |
| Centipede climbing and Amphibian Water behavior | **Preserved comparator requirement**; no Water law or native soil profile promoted by the controls change. |
| Winches, supports and all vehicle configurations | **Retained**; the correction invokes existing physical controls and leaves their force/custody owners intact. |

See the [cumulative tank checkpoint](cumulative-development-baseline-010c-pixeltanks.md)
for the retained original regression corpus and the explicitly failed Bearing V4
held-load restart. That failure is not closed by this control correction.

## Qualified loaded-work correction

Source `8a1973590ed0623bc63bb8efbce1f1f91573ca67` selects the correction only for the ordinary full-size
**Excavator** in the selected virtual-track architecture. Its support stations
cover the chassis footprint, the wheel radius projects along the actual support
normal, finite pad normals also handle hard pixel steps, and damping is 40. A
real two-unit rear counterweight places the loaded assembly within its bearing
span. The cyan overlay cross and **Actual load balance** telemetry now include
all real tools and native cargo in the assembly centre of mass.

The original boom reached its finite torque limit with the collected load and
could not attain its Carry pose. Widening the support geometry alone made the
loaded route worse; geometry plus counterweight stabilized it but still did not
lift the cargo. The selected hydraulic ratio supplies twice the stall torque at
half actuator speed, with the **same 345,600 rated positive power**. Track drive
torque and speed, the 512-cell native bucket ceiling and native material custody
remain unchanged. Front Loader and Precision Excavator retain their independently
authored definitions. No terrain-bearing profile or Water policy is promoted.

The new ordinary **Owner Workyard** course contains a firm receiver, a reachable
native borrow bank, a small ascending/descending stair route and a loose bearing
bed. It appears in the regular environment menu. The original laboratories and
their harder cliff drops are retained. The loaded regression starts from this
constructor-authored course, uses actual bounded equipment inputs and native
cargo, then lifts, holds, stows supports, reverses to the receiver and deposits.
No chassis freeze, pose assignment, direct cargo injection or post-start terrain
painting supplies the outcome.

| Matched real work cycle | Foundation plus identical new course | Selected Excavator |
| --- | ---: | ---: |
| Collected native cells | 130 | 137 |
| Coupled turns | 5,345; return/deposit timeouts reached | 4,040; complete delivery |
| Peak absolute pitch | 40.50 degrees | 6.53 degrees |
| Cargo remaining after deposit attempt | 127 | 0 |
| Final World plus cargo inventory | 2,672 | 2,672 |
| Actual load lift and return | Failed; lowered arm dragged and chassis pitched | Passed; lifted clear and returned upright |

Before/after graphical frames were visually inspected, including the loaded
return and delivered pile. Eleven phase-boundary frames per graphical run make
the sequence reviewable. These are actual Godot frames on llvmpipe, not rendered
illustrations or evidence of owner-GPU frame rate. The earlier baseline fixture's
label `complete World cargo conservation` actually tested final delivery to World;
it failed because 127 cells remained in native cargo. The final fixture separately
checks delivery and complete World-plus-cargo conservation and records exact
operator-input runs. No loss is inferred from that failed-delivery label.

The final fixture passed **11 checks headless and 22 graphical checks**, both with
the same 137-cell / 4,040-turn result. Its recorded ten source hashes match this
committed implementation byte for byte. The report retains source/native/Rapier
hashes, fixed timestep, input runs, actuator load/work, station contacts, actual
combined COM, phase observations and the first terminal native refusal. Its peak
positive work-bound/budget ratio was 0.456 and track-force/rating ratio was 1.0.

A real World-edge continuation exposed a native pressure pad extending beyond
the prepared region despite its support witness remaining inside World. The
pressure footprint is now symmetrically reduced only where necessary, keeping
the witness and rigid reaction unchanged. Outside primary contacts still meet
the native refusal fence. An actual 2,880-turn replay reaches both walls and
passes ten checks; the original failing turn 2,065 remains retained in the probe
archive. No generation, material, capacity or lifecycle gate is relaxed.

The persistent brake also now reaches the Amphibian's existing wet propulsor. An
actual 1,440-turn Water run confirms that continuing to hold drive while latched
brakes Water-relative motion, and deliberate release restores powered travel.
That case passes nine checks and retains the ordinary FreeMass Water policy.

Run the three new cases with the same pinned runtime:

```sh
/path/to/Godot_v4.7-stable_linux.x86_64 --headless --path godot \
  --script res://tests/pixeltanks/test_owner_loaded_work.gd
/path/to/Godot_v4.7-stable_linux.x86_64 --headless --path godot \
  --script res://tests/pixeltanks/test_owner_contact_boundaries.gd
/path/to/Godot_v4.7-stable_linux.x86_64 --headless --path godot \
  --script res://tests/pixeltanks/test_owner_brake_water.gd
```

Markers are `OWNER_LOADED_WORK` (11 headless / 22 graphical),
`OWNER_CONTACT_BOUNDARIES` (10), and `OWNER_BRAKE_WATER` (9). Set
`CYBERSAND_OWNER_TANKS_OUTPUT` for the loaded report/screenshots. Existing
regressions also passed: controls 208, frame restore 537, ballast 241, support feet
47, surface frames 70 and Amphibian 33 checks.

For ordinary evaluation use the
[literal Workshop sequence](owner-playthrough-refinement-001-pixeltanks-owner-guide.md).
It enables the actual Precision drive control and explicitly switches from
Equipment back to Drive after each Carry pose before moving the chassis. The
semantic replay in this section directly supplied bounded drive and actuator
inputs; its 137-cell result is historical evidence for that fixture and source,
not the result of the later literal UI sequence.

This qualifies a useful ordinary load, not the full 512-cell ceiling. Trials
requesting larger loads reached the authored bank's geometric limit at 183 cells;
that does not qualify a full bucket. Steep loaded travel, the original abrupt
cliff drop, universal rear-snag correction and Scout/Mammoth's second granular
bank remain unresolved. Owner physical acceptance remains HOLD.

## Physical reach follow-up

Source `add57507f677662f1f3d8cf2d53b0ef825757280` corrects a contact-admission error exposed by
the actual original ledge replay. A ray extended to find slanted circular-wheel
geometry could observe ground beyond the suspension's real travel. Clamping the
reported extension then allowed a damping reaction at that unreachable witness.
The measured geometric extension now gates the entire normal reaction. A distant
surface remains a diagnostic witness, with `out_of_reach` set, and supplies no
spring or damping load until the wheel reaches it. No longer strut, force budget
increase or body-position correction is introduced.

The new `test_owner_suspension_reach.gd` executes the selected Excavator's normal
spawn fall and a full-span Mammoth candidate on the **original Traction
Laboratory**, including the failing ledge. It independently reconstructs required
wheel extension from each actual pre-step mount, native/Rapier surface witness,
normal and radius. The before/after result is:

| Actual case | Before: reactions beyond reach | After: reactions beyond reach |
| --- | ---: | ---: |
| Excavator spawn, 180 coupled turns | 125 | 0 |
| Original Mammoth route, 1,600 coupled turns | 36 | 0 |

The corrected Mammoth run still encounters 40 distant-ground witnesses during
the actual ledge interval, but those cannot supply support. The ledge still
overturns the Mammoth candidate: this correction is **not** a claim of completed
drop gameplay. Both original and corrected intervals are retained, including
31 consecutive sampled frames at 15 frames per simulated second and a short MP4
assembled from those actual Godot frames. They were visually reviewed; the
unsupported front-wheel marker disappears after the correction.

`OWNER_SUSPENSION_REACH` reports **11 checks**, passing headlessly and graphically.
The pre-correction source fails the two unreachable-reaction assertions. The
qualified real Excavator work cycle was rerun after this correction and passes
11 headless / 22 graphical checks with **129 cells fully delivered in 4,076 turns**,
peak pitch **8.03 degrees**, and complete 2,672-cell World-plus-cargo inventory.
The 137-cell result above describes the prior source, not this latest run.

## Ordinary Workshop work cycle

Source `48dcbd44fa62cc00c7f919bbe0513e6aeae83c3a` adds
`test_owner_workshop_work.gd`, which opens the ordinary Workshop and operates its
real buttons and physical keyboard events. Its mouse clicks reach the visible
Precision drive and Carry/Cut/Place buttons; H, Tab, O, A/D and M/N reach the
production input reader. The actual UI uses drive magnitude 0.25 and pose-axis
magnitude 0.4. The test does not substitute the faster semantic-input fixture's
drive or actuator commands.

The route exposed an important usability detail: every pose button enters
Equipment mode, where A/D operate the stick. **Tab back to Drive after Carry
before approaching or reversing.** The owner guide includes this step explicitly.

The committed graphical fixture completes **12 checks with zero failures**:
**128 native cells fully delivered in 5,497 coupled turns**, peak absolute pitch
**7.72 degrees**, and all **2,672 cells** returned to World with zero cargo
remaining. Every turn completes the one-to-one native/Rapier clock and checks the
unchanged native material budgets and conservation receipts. The report records
every button/key event, run-length encoded production inputs, six observed
phases, exact fixture/product hashes and any terminal refusal. Its five recorded
product hashes and fixture hash match this committed source. The separate
headless replay gives the same physical outcome.

Six full Workshop screenshots show the empty carry pose, deployed feet, collected
load, loaded lift, loaded return and completed deposit. The loaded carry and final
deposit were visually inspected: the arm lifts the real load, the machine stays
upright, the latch remains visible and the final pile exists in World. Deployed
feet can lift the tracks clear; zero wheel contacts with two touching support
feet is valid supported work.

This qualification uses a fixed offline 1/60 coupled clock and only renders at
recorded intervals. The screenshots' rendered-FPS and semantic-throughput values
therefore do not measure ordinary real-time performance. The graphical backend
is llvmpipe. Physical owner acceptance and target-machine performance remain
separate checks. The 129-cell / 4,076-turn replay above remains a separately
labelled semantic-input case, not a contradictory measurement of this UI route.

Run the exact ordinary Workshop case with the compact launch arguments:

```sh
CYBERSAND_OWNER_TANKS_OUTPUT=/absolute/evidence/directory \
MECHANOGENESIS_SOURCE_SHA=$(git rev-parse HEAD) \
/path/to/Godot_v4.7-stable_linux.x86_64 --headless --path godot \
  --script res://tests/pixeltanks/test_owner_workshop_work.gd -- \
  --pixeltanks-mechanogenesis --pixeltanks-world=owner_workyard \
  --pixeltanks-canvas=1024x512 --pixeltanks-vehicle=excavator
```

The marker is `OWNER_UI_WORK`, minimum **12 checks**. A graphical run produces
`ui-work.json` and six `ui-work-*.png` frames. The compact arguments are required
before scene construction so this fixture cannot accidentally allocate the large
default Expedition. The companion UI evidence archive includes the exact fixture,
both reports, logs, screenshots and a hash manifest. This case does not qualify
the full bucket ceiling, steep loaded travel, Scout/Mammoth granular climbing or
their abrupt cliff landings.

## Hosted boundary qualification correction

The candidate-three hosted Linux run
[`49073734840`](https://github.com/techrote/cybersand/actions/runs/49073734840),
source `a3d2189347485cd9ba6aef2a9c72ba1394f9de83`, retained a real failed boundary
case. Its rightward Mammoth completed all 2,400 native/Rapier turns without a
material refusal, but overturned on the original Suspension Laboratory before
reaching the wall: final x=413.57, pitch 1.432 rad. Arrival, narrowed-pad observation
and final uprightness therefore failed. The leftward wall case passed. This is a
physical stair-route failure, not evidence of another native crop refusal.

Inspection found that the fixture requested damping 40 with `Dictionary.merge`
but omitted its overwrite argument. Mammoth already has damping 26, so that value
was silently retained. The new full-span/projected-radius fields did apply.
Source `a0be34727d595740b952f7475aa3261e809c10dd` explicitly applies the intended
boundary specimen and checks its admitted runtime definition: damping **40**,
support span ratio **1.0**, projected radius enabled and unchanged drive rating
**4,600**. It records the complete admitted definition and fixture hash. All ten
original conservation, capacity, crop, turn-completion, arrival and uprightness
predicates remain; the two admitted-definition checks bring the total to **12**.

The exact hosted native binary, SHA-256
`b33836eff856ab6a36237f2008cd04cc2e73ced97a35c1d96ebfaa47f6a0bc85`, was authenticated
against producer artifact `16659234739` and replayed locally with the pinned
Godot engine. The corrected specimen passes 12 checks over 2,880 turns: right
x=989.9976 / pitch 0.000276 rad and left x=34.00404 / pitch 0.000456 rad, with both
native pads narrowing and no terminal refusal. The original damping-26 fixture
also passes on this local host with those same binary bytes. The hosted overturn
is therefore preserved as a host/run-sensitive outcome; it was not reproduced
locally merely by replacing the native binary. Hosted Linux and Windows must
qualify the corrected specimen before publication.

This correction changes the authored qualification specimen, not the factory
Mammoth or production physics. The original damping-26 stair failure remains
open. The reach fixture's historical Mammoth population also retained damping
26, as its recorded definition shows; its witness population and reach predicates
are unchanged. The boundary follow-up evidence archive retains the exact hosted
failure, original and corrected fixtures, local before/after logs, source hashes
and native producer identity. Earlier ten-check edge results remain historical
observations for their recorded source and host.

Repeat with the pinned runtime:

```sh
/path/to/Godot_v4.7-stable_linux.x86_64 --headless --path godot \
  --script res://tests/pixeltanks/test_owner_suspension_reach.gd
```

Set `CYBERSAND_OWNER_TANKS_OUTPUT` to retain `reach.json`; a graphical invocation
also captures the spawn and ledge sequence. The latest actual World-edge case
still passes ten checks and ordinary frame restoration passes 537. The correction
does not select any Scout or Mammoth geometry profile for the product.
