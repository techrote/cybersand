---
status: Experimental / Draft / HOLD
scope: Owner issue 983 physical flotation observations and bounded corrective qualification
owner: PixelBoats specialist, OWNER-PLAYTHROUGH-REFINEMENT-001
---

# PixelBoats owner playthrough refinement

This work responds to [owner issue #983](https://github.com/techrote/cybersand/issues/983)
from cumulative foundation `521cf16d94e16e49811fd4707556b96fcc642c36`.
Neutral flotation remains a physical acceptance question. A finite pose, conserved
Water ledger or completed runtime is necessary evidence, not proof of convincing
flotation. PressureFlow redevelopment remains HOLD under #975.

## Repeatable observation routes

`godot/tests/observe_owner_playthrough_flotation.gd` runs the actual authored
Mechanical Basin through the native World and ordinary Rapier boat owner. It
uses the native gameplay Water option bundle and boating's two Wave rounds,
five real bodies, ten native proxies, neutral input and no imposed poses. It
records hull and whole-assembly displacement, buoyancy, resistance, effective
weight, actual attached mass/COM, Water-relative flow, assistance, physical
1/60-second intervals, exact Water quantity and late motion ranges.

Its default population compares Inlet Runner and Floating Engineering Platform
under both retained hull force models, then a short Pump-and-release control.
`CYBERSAND_OWNER_BOAT_VESSEL`, `CYBERSAND_OWNER_BOAT_MODEL`,
`CYBERSAND_OWNER_BOAT_TICKS` and `CYBERSAND_OWNER_BOAT_SPRAY` permit one-factor
replays. Spray choices `full`, `impact-only` and `disabled` are diagnostic controls,
not promoted product defaults. Output is set by
`CYBERSAND_OWNER_FLOTATION_OUTPUT`.

`godot/tests/observe_owner_playthrough_boats_graphical.gd` enters the ordinary
Workbench and authored scene, then records 720 neutral physical intervals,
90 intervals holding W and 180 intervals after releasing all keys. It captures
real post-draw framebuffers and copied native, mechanical and graphical timings.
Select a scene with `CYBERSAND_OWNER_BOAT_SCENE` (`mechanical_basin` or
`long_coast`), a vessel/model with the variables above, native workers with
`CYBERSAND_OWNER_BOAT_WORKERS`, and an output directory with
`CYBERSAND_PIXELBOATS_OUTPUT`. `CYBERSAND_SOURCE_REVISION` binds each output to
its qualification source; the exact native runtime SHA-256 is also recorded.
A headless run exercises the same route but produces no graphical evidence.

Use Godot 4.7 with the matching native and Rapier runtimes. Local Linux graphical
observations used Mesa llvmpipe software rendering, with concurrent development
processes recorded as a limitation. They do not estimate owner GPU throughput.

## Baseline and rejected hypotheses

The original Mechanical Basin starts with weight multiplier 1, no added ballast,
no flooded Water and no Pump, Unweight or Brace. Its initial assembly mass is
5.37 for Inlet Runner and 10.37 for Floating Engineering Platform. Pump multiplies
effective weight without increasing buoyancy; the owner's recorded Pump values
must therefore be distinguished from an unassisted flotation comparison.

In the initial real Workbench Inlet baseline, 720 neutral intervals produced
approximately 42 cells of uncommanded horizontal drift, continuing heave and
visible surface disturbance. Motors still moved the vessel under recorded W
input. The test completed without an actor or coupling fault; that is not a
flotation acceptance result.

Removing only slow submerged spray lift did not fix this route: approximately
41 cells of neutral drift and continuing heave remained. That intervention was
rejected rather than presented as a correction. Turning on maritime-v2 alone
also failed to improve the earlier native-default comparison. A four-cell gauge
averaging prototype is retained only as an unpromoted local investigation.

Early synchronous observations used native-default Wave options. They must not
be compared numerically with the Workbench gameplay bundle. The current observer
explicitly copies the gameplay bundle and records actual applied Water settings
to prevent this mismatch. Diagnostics and scripts are observation deliverables;
boat physical correction remains open until a matched intervention succeeds.

## Implemented whole-assembly flotation readback

**Physics Lab / F9 → Measurements** now distinguishes measured hull lift from
whole-assembly hydrostatics. The added section reports displaced Water mass,
full displacement capacity, combined buoyancy/resistance from current native
receipts, required submerged fraction, full-immersion lift reserve, actual
Water-relative velocity, fluid gravity and coupled interval. An explicit
message identifies effective weight above the full displacement capacity.

The calculation includes only currently attached real bodies and expires with
stale native samples. Dropped payloads leave both mass and displacement totals;
no Water, force, pose, mass or assistance is changed by a read. Pump changes
weight, while the fluid gravity and displaced capacity remain unchanged. At the
original Inlet dimensions, full attached displacement is 11.1 Water mass units,
compared with 5.37 dry assembly mass. Pump at 2.5 requests the equivalent of
13.425 mass units and therefore cannot produce neutral flotation at full
immersion. The ordinary neutral multiplier is 1.

`test_owner_playthrough_flotation_readback.gd` completed **19 checks, 0 failures**
in actual Godot 4.7 with the exact cumulative baseline native runtime. It covers
fresh versus unsampled observations, all attached geometry, true load, actual
coupled delta, summed native lift, read-only state, Pump and intentional release,
ordinary cargo release, and exact closed Water conservation. This qualifies the
diagnostic improvement; the reported neutral heave remains a separate defect.
