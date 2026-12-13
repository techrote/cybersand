# Owner playthrough refinement 001: PixelTanks checkpoint

Status: **Experimental / Draft / HOLD for owner evaluation**. This checkpoint
addresses the tank and engineering feedback in [issue #983](https://github.com/techrote/cybersand/issues/983).
It is an independently useful control correction; the original climbing and
loaded stability backlog is still being evaluated. No owner hardware acceptance
or mainline promotion is claimed.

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

## Issue disposition at this checkpoint

| Owner item | Disposition |
| --- | --- |
| Visible equipment-mode brake latch | **Corrected** in source; headless and graphical execution qualified. Owner physical evaluation pending. |
| Configurable support-foot friction | **Corrected** in source; actual foot materials and persistence qualified. This alone does not establish loaded stability. |
| Stair contact glitches, rear snagging, distributed bearing and granular climbing | **Unresolved / reproduced**; first failing intervals retained; per-vehicle contact candidates under evaluation. |
| Pitching, grounding and loaded excavation/deposition stability | **Unresolved**; candidate support geometry must be matched against travel, drop and real cargo work. |
| Centipede climbing and Amphibian Water behavior | **Preserved comparator requirement**; no Water law or native soil profile promoted by the controls change. |
| Winches, supports and all vehicle configurations | **Retained**; the correction invokes existing physical controls and leaves their force/custody owners intact. |

See the [cumulative tank checkpoint](cumulative-development-baseline-010c-pixeltanks.md)
for the retained original regression corpus and the explicitly failed Bearing V4
held-load restart. That failure is not closed by this control correction.
