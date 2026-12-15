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
Select a scene with `CYBERSAND_OWNER_BOAT_SCENE` (`mechanical_basin`,
`neutral_flotation` or `long_coast`), a vessel/model with the variables above, native workers with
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

## Explicit calm control and owner route

**World / vessel → Neutral flotation / original Water** is an additional authored
control. It retains the Mechanical Basin's real geometry and vessel owners but
selects original FreeMass Water and disables impact spray. This matches the
successful ordinary Amphibian's default transport family; the boat retains its existing
ballistic substrate, with no active spray. The owner also reports successful
Amphibian traversal under selected Wave Flow, Fast Lip and PressureFlow controls.
The independently recorded default run is one positive control; this configuration
difference does not explain the full owner comparison. Existing Wave boating starts, solver
choices, Fast Lip controls and Water Lab placement are unchanged.

Select Inlet Runner or Floating Engineering Platform, create the world and press
P. Let it settle without motor, Pump, Unweight or Brace. Open F9 → Measurements to
compare whole-assembly weight and full displacement reserve. F9 → Experiments →
Neutral Flotation records 1200 actual physical intervals at neutral weight and
zero added ballast. Restore the authored start before each comparison; a wet or
actively depth-assisted vessel is refused with a specific reason. The recorder
now exports assembly COM, displacement, lift/resistance, flotation reserve,
Water-relative velocity and actual coupled delta to CSV.

The matched native baseline comparison used 1200 real native/Rapier intervals,
with the final 240 intervals used for the motion range below. Both versions kept
the same mass, geometry and physical delta and conserved all 18,500,760 Water
quanta. The table is a Water/coupling comparison, not a default Wave repair.

| Vessel, original hull model | Gameplay Wave + spray: late vertical range | Original Water, spray off: late vertical range |
| --- | ---: | ---: |
| Inlet Runner | 9.342 cells | 0.008 cells |
| Floating Engineering Platform | 11.058 cells | 0.274 cells |

Real graphical runs of the new authored control completed 720 neutral intervals,
90 intervals of W and 180 release intervals. Inlet advanced 20.36 cells under W;
Platform advanced 18.09 cells. Both remained afloat, the surface was visually
quiet, and the whole Water ledger stayed exact. These runs completed 54 and 55
checks with no failures and saved 11 framebuffers each. They used the integrated
M5-development native runtime `8e26cbd4ca7e7fb4c57059706d1d6e6db74a2db0f228fd7c20fe5ab6aa39475d`;
the earlier matched headless comparison used foundation runtime
`e8ba4c7b494f7f977dd79472052b61c61f670b24857aafb4394cbe7090f3c885`.
The actual runtime identity is recorded in every artifact.

The expanded readback/CSV regression passes 22 checks. The ordinary Lab UI and
Neutral Flotation preset and ordinary scene picker pass 17 additional headless checks; a separate real
framebuffer confirms the selectable Measurements section. These numbers qualify
those controls and their observations. Default gameplay Wave neutral heave and
uncommanded drift remain unresolved pending a successful physical correction.

## Physical neutral qualification

Set `CYBERSAND_OWNER_REQUIRE_NEUTRAL=1` on the ordinary Workbench observer to
require physical stability. The observer reads the existing production callback
after each actual Rapier completion and session commit. It leaves the base
callback intact and supplies no poses, forces, Water values or controls. This
additional sampling is off for the matched Long Coast performance population.

The same preregistered limits apply to both vessels and all operating systems:
720 or more consecutive completed intervals, actual delta 1/60 second, unchanged
dry mass and exact native Water quantity, no motor/steering/weight or trim
assistance, and a final window of 240 intervals with partial native immersion,
upward buoyancy, no terrain contacts and hull origin within 12 cells of the
initial waterline. Average native hydrostatic support must be between 0.5 and
1.5 times effective weight. That window must have at most 1.5 cells of vertical
travel, peak vertical speed 4 cells per physical second, pitch range 0.08 radians,
and total neutral horizontal drift at most 10 cells.

Initial actual foundation-runtime results for these unchanged physical bounds:

| Authored route / vessel | Late heave range | Peak vertical speed | Pitch range | Neutral drift | Physical result |
| --- | ---: | ---: | ---: | ---: | --- |
| Original Water control / Inlet Runner | 0.0372 cells | 1.212 cells/s | 0.00162 rad | 2.731 cells | Pass |
| Original Water control / Engineering Platform | 0.3614 cells | 2.129 cells/s | 0.00736 rad | 4.593 cells | Pass |
| Existing Wave Mechanical Basin / Inlet Runner | 9.461 cells | 17.289 cells/s | 0.49982 rad | 42.003 cells | Fail |

The Wave comparison remains an explicit negative control: it completes the
runtime and conserves Water while failing five physical criteria. Its drift
also reaches terrain contact. It is not accepted by a completion-only pass.
The structured `OWNER_NEUTRAL_FLOTATION` marker carries `passed`, `ok`, `checks`,
`failures`, each measured range and the fixed limits. The complete JSON retains
every completed neutral interval. With the flag, expected minimum route totals
are 42 headless checks or 64 graphical checks; selecting the Platform adds one.
Existing observations and timing routes without this flag remain distinct from
physical neutral qualification.

The committed route was then executed graphically with foundation native bytes:
Inlet passed 64 checks and Platform 65, with 11 actual framebuffers per vessel.
Their physical markers each passed all nine criteria (726 and 721 consecutive
neutral intervals, respectively). The graphics produced the same late heave
ranges as the headless runs. Each artifact records source `38d666b40`, the exact
native hash and its actual physical interval population.

Increasing drag, using a signed normal viscous term, and adding a bounded
free-surface radiation term were investigated in separate native prototypes.
Although some reduced heave, uncommanded drift remained or became worse. These
force changes were rejected and are not part of the proposed correction.
A separate same-binary wake isolation kept both vessels at 1200 actual native/
Rapier turns. Suppressing the approximate hull-to-Water wake pass changed its
observed face count to zero, but v2 late heave worsened: Inlet 9.58 → 13.68 cells,
Platform 11.14 → 13.82 cells. The diagnostic binary was development-only
`7723fd8a064284f07e2d0a832bba9c29d25bcd53c8b6d8b5d7cee33c7a1af740`.
Wake suppression was rejected and the exact foundation runtime restored.

An initial-draft control also used real construction followed by unchanged
native/Rapier ownership: it placed the authored starting hull one cell above
the waterline instead of ten. It did not move any body after construction.
Both retained force models still had roughly 10–11 cells of late heave on both
vessels. The initial drop therefore does not explain the persistent failure by
itself. No start-pose or wake change is included in the proposed correction.

The default Wave cause therefore remains unresolved; the explicitly labelled
original-Water control is the independently qualified usable starting point.
The later [HYDROMECHANICS-002 analysis](pixelboats-hydromechanics-002.md) traces the
heave to self-excitation by the cellular hull boundary and the drift to two separate
mechanisms. It adds opt-in calm and bow-rise controls without changing these routes.

## Matched ordinary Amphibian comparator

`observe_owner_playthrough_amphibian.gd` retains the actual Machinery runtime,
Amphibian, virtual raycast tracks and authored amphibious route. It executes
180 neutral intervals, 1020 driving intervals and 600 released intervals at
1/60 second. `CYBERSAND_OWNER_AMPHIBIAN_WATER` selects `current`, `wave`,
`wave-boating`, `fast-lip` or `pressure-flow`; the latter two expose retained
profiles for observation, not new solver work. `wave-boating` explicitly stages
the boating round count of two. `CYBERSAND_OWNER_AMPHIBIAN_SPRAY=full` stages the
same actual impact settings as boating; omitting it preserves the tank default.
Output uses `CYBERSAND_OWNER_AMPHIBIAN_OUTPUT` and records the exact native hash,
actual settings, native/physical counts, receipts and any failing interval.

Foundation-runtime observations all completed 1800 actual native/Rapier turns,
conserved 9,720,600 Water quanta, and demonstrated supported flotation after
driven Water entry. The final 240 intervals of the released period measured:

| Amphibian Water control | Late vertical range | Peak vertical speed | Pitch range | Terrain contacts |
| --- | ---: | ---: | ---: | ---: |
| Original Water, ordinary settings | 0.4390 cells | 2.658 cells/s | 0.04427 rad | 0 |
| Gameplay Wave, ordinary settings | 7.0223 cells | 19.099 cells/s | 0.22901 rad | 0 |
| Same Wave, boating impact spray enabled | 3.1327 cells | 12.319 cells/s | 0.22234 rad | 0 |

Both Wave observations retain the owner's positive traversal comparison while
also showing that stricter neutral stability is a separate acceptance target.
Their native Wave parameter and construction bundles match the boat observer;
both report two rounds. Boat/tank geometry, initial route, supported entry and
native volume quadrature remain real differences. The successful original-Water
control alone cannot explain the broader owner observations. No tank sampler,
force law or hull geometry was changed by this comparison. Six or seven
completion/conservation checks pass per route; that marker does not assert the
fixed boat neutral-stability criteria.

## Matched Long Coast timing command

Run the same command on isolated, equivalent hosts with `WORKERS=1` and `4`:

```sh
CYBERSAND_OWNER_BOAT_SCENE=long_coast \
CYBERSAND_OWNER_BOAT_VESSEL=pixelboat_motor \
CYBERSAND_OWNER_BOAT_WORKERS="$WORKERS" \
CYBERSAND_SOURCE_REVISION="$SOURCE_REVISION" \
CYBERSAND_PIXELBOATS_OUTPUT="$OUTPUT" \
"$GODOT" --path godot \
  --script tests/observe_owner_playthrough_boats_graphical.gd \
  --rendering-method gl_compatibility --audio-driver Dummy
```

The graphical invocation needs an actual display (Xvfb is sufficient for software
rendering). A matched `--headless` invocation exercises the same native/mechanical
route without graphical captures. Expected terminal marker:
`PIXELBOATS_WORKBENCH_RESULT`, with `passed: true` and an empty `failures` array.
The corresponding `owner-boats-graphical.json` carries requested and observed
workers, actual native/Rapier/presentation measurements and physical progression.
Do not compare differently loaded shared-host runs as a regression ratio.


### Timing identity and overlap

Each frame-sampled row now retains the exact production
`last_native_tick_started_usec`, `last_native_tick_completed_usec`, World
generation, body sample/publication, offered and consumed publication identities,
and physical handoff clocks under `native_completion`. Deduplicate repeated
native completions by these identities before computing a native timing
population. A status-only publication can retain an earlier native completion;
it must not count as another native tick. The render publication has its own
serial, generation, tick and timing values. Hull hydro receipt age is recorded
in actual physical steps, so a delayed flow observation is distinguishable
from a freshly applied one.

`native_tick_ms` is the last native World tick, while `worker_step_ms` is the
last worker turn, which can be a coupling/status turn. Publication, exchange
and copy timings overlap; do not add all columns as independent costs.
Rapier step and flush are CPU measurements. `frame_ms` is the main-loop delta,
including scheduling, rendering and any waits, while `upload_ms` measures CPU
upload work. Neither is a GPU timer. Use matched physical/native tick counts
and phase elapsed wall time to characterize actual progression, and compare
worker counts only with the same scene, route, representation and host class.


### Measured draft and the position reference

The Lab and CSV now expose `hull_mean_draft`, `hull_length` and `hull_depth`
from the current native hull receipt. Mean immersed depth is native wet hull
area divided by the full longitudinal hull span. It excludes attached equipment
and is explicitly distinguished from maximum keel depth on waves. The retained
`depth` field is hull-origin position relative to the authored Water line; it is
not relabelled as a measured local draft. These are read-only observations.

The extended readback/CSV contract passes 23 actual native/Rapier checks, including
comparison against the hull-only native dimensions and wet area.

### Integrated schedule coverage, 14 December 2026

Windows job 152050819045 reached the appended Neutral Flotation preset with
only eleven expected durations. The fixture now checks the inventory before
mounting, requires all twelve schedules and checks 1200 neutral observations
with zero throttle and ordinary weight. With the fixture delta over a5ac570532
and the staged 99419fe7ca Windows runtime, Godot 4.7 headless running
`res://tests/test_pixelboats_lab_campaign.gd` passed 24632 checks in 245 s.
The neutral motor hull ranged from y 287.345 to 302.638 including settling.
The combined Water quantity stayed 18500760. This functional observation
does not establish late heave, frame cost or owner acceptance.
