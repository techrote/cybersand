---
title: PixelFlyers Aerogenesis II integration
status: Current
document-kind: report
scope: Source-bound integration choices, intake evidence and qualification of atmospheric cellular flight; Draft/HOLD
canonical-for: []
last-reviewed: 2026-12-02
related-documents: [../../systems/pixelflyers.md, ../../systems/pixelflyers-flight.md, ../../operations/pixelflyers-programme.md, ../../operations/pixelflyers-evaluation.md, aerogenesis-preflight-001.md]
---

# PixelFlyers Aerogenesis II

Issue [#842](https://github.com/techrote/cybersand/issues/842) integrates the
ordinary PixelFlyers application, spatial atmosphere and native structural
support. The candidate remains Draft/HOLD pending physical owner Windows
acceptance. No backend upgrade, mainline merge or Ready promotion is authorized.

## Intake on 2 December 2026

| Source | Frozen identity | Adoption |
|---|---|---|
| Accepted main | `7b991938a2b66e3d82e062873eac654eada02282` | Gardening, build maintenance and rerun artifact custody merged without conflicts |
| #820 Aerogenesis | `807b1756fbacfca257a6ee7120e61f70b06b3bf7` | Preserved ancestor; qualified application source `1e7a15181c68348c081015ee47a1e123494d92b3` |
| #844 preflight | `32ed89dbc178ee402b84eaa68f14ca0d87d9d7f0` | Integration starting head; implementation `9c200488980481aa3cd864c8a7e26815ed1527f9` |
| #828 atmosphere | `0de20eb8f9fe10a4347bb39a6935f4e1b6f2db78` | Selective bounded field, transport and presentation adoption |
| #833 airframe | `91bf50c5aacf6b1bb03afe262fd7c210b0fee6b4` | Selective topology and custody value contracts; executable checkpoint `0bc0b6e9d70fe225113280188385c3a494a1f6b8` |

The actual [preflight run 46763512029](https://github.com/techrote/cybersand/actions/runs/46763512029)
was inspected at intake. Linux qualification (`143058000115`), the Windows source
build (`143058000768`) and the extracted Windows evaluator (`143060725920`) each
completed successfully. Runtime publication (`143066754535`) was skipped by its
branch guard. Those results qualify that preflight source only, not this union.

## Integration choices

The existing native AircraftStructure remains the sole aircraft-cell authority.
The airframe donor's bounded support/linkage connectivity is adapted into its
revision cache; a parallel material store is not introduced. The existing
ordinary Workbench retains world transfers, physical adoption and presentation.

The ordinary physical session owns advancement of one shared weather object.
Every aircraft samples that environment, including local aerodynamic application
points. There is no render-driven or per-aircraft weather clock. Native thermal
laws remain separate from atmospheric humidity and heat proxies.

The original three force models, ten aircraft, exact local colliders and native
cargo mechanisms remain the foundation. Uniform explicit surface samples must
reproduce the earlier force/torque result. Point rotation and COM handling were
already implemented and are retained.

## Lifecycle correction

Experiment continuation is bound to an admitted scripted structural replacement
request and the same aircraft instance/model. An arbitrary epoch change stops
the script. Manual world, aircraft and pilot replacement revoke the script and
held-input lease. Refused Prepare requests do not leave staged metadata.
Retained rigid motion seeds the acceleration derivative after restoration.

## Qualification boundary

The local environment supplies pinned Godot 4.7 (`5b4e0cb0f`) and the selected
repaired Rapier 0.35.2 dependency. Local native compilation uses the available
compiler with explicit toolchain-drift labeling; release evidence must come from
the original pinned hosted Linux and Windows build paths. The dedicated Draft
workflow now also admits this integration branch, while runtime publication
remains guarded to the original Aerogenesis branch.

The integration is published as [Draft/HOLD PR #861](https://github.com/techrote/cybersand/pull/861).
Qualification attaches to exact source checkpoints. Failed intermediate campaigns
remain failures; final extracted-archive acceptance is recorded separately from
local development evidence.


## Implemented application

The principal owns ordinary Main/Workbench/physical-session integration. Exactly
three continuing specialists own flight mechanics, weather and native structure.
Their contributions remain individually reviewable. There is no second game
shell, World authority, aircraft scheduler or physics backend. The selected
repaired Godot Rapier 0.35.2 / Rapier2D 0.35.1 runtime and cooperative-join
correction remain in place.

### Flight and controls

All ten established aircraft and their three force models remain. Distributed
surfaces sample shared air at their actual world application points. Their
relative velocity includes angular point motion around the actual COM. Uniform
explicit samples reproduce the original uniform force result. Attached material
and supported lifting area are distinct: retained unsupported material can add
drag without retaining its original lift or control authority.

A demonstrated rotating off-centre drag case originally increased actual Rapier
kinetic energy from 9.0000 to 66.5983 in one step. Its drag budget now uses effective
point mass, `1 / (1/m + cross(r,d)^2/I)`, retaining the authored area budget. The
corrected case falls to 2.0880. Recorded catalogue and material-flight endpoints
remain unchanged; reference coefficients and thresholds were not relaxed. See the
[drag-budget evidence](evidence/flight/aerogenesis-002-drag-budget.json).

Glide assistance applies pressure-scaled bounded pitch torque with surviving
control authority. Assistance strength is adjustable from zero to one; manual
controls and passive damping remain separate. Targets and cooldowns survive
compatible reconstruction; held keys and active boosts are revoked. Restored
motion reseeds acceleration instrumentation. Manual world, aircraft or pilot
replacement cancels inappropriate scripted continuation.

Compact Flight view keeps pilot, pause/step/reset, camera/zoom, Lab and instruments
visible; Workbench view restores painting/composition. The HUD reports observed
ground speed, available airspeed, altitude above the canvas bottom, climb rate,
pitch, applied throttle, trim, cargo, mass, structural cells, controls, propulsion
and weather time. An unpowered sailplane is identified as unpowered. Missing
force samples remain unavailable before the first completed step.

### Weather and landscapes

One weather object advances from completed host physical steps. Aircraft creation
and replacement within a retained World do not reset it. New-World replacement
starts the new environment clock. Pause freezes it; single-step advances that same
clock. Finite-source lifecycle and plume transport use shared 30 Hz semantic ticks;
clouds use a bounded 10 Hz cadence. Aircraft sample analytical/interpolated wind
at the current shared seconds on each physical step; legacy analytical wind is
not quantized to 30 Hz. Active cloud buffers, puff ages and source
credits can reconstruct with shared time.

Moving engine sources derive from actual thrust, engine-point motion and local
wind and admit finite transported bursts. They do not create native material or
leave emitters at obsolete positions. The adapter subtracts wind once before
transport adds it; its 320 cells/s residual cap and discarded velocity are
explicit proxy limits. A small existing-renderer texture displays cloud banks.
Cloud/puff pixels are cropped to world content; optional field vectors remain
separate. Native Smoke, Steam, Dust and Water retain authoritative cell ownership.

There are eleven material environments. SKYLINE retains 1024 high × 8192 wide
horizontal exploration; STRATOS retains 2048 high × 4096 wide vertical travel.
CANYON RUN adds lower passages and upper bypasses; THERMAL FRONTIER adds long
ridges, admitted thermal navigation and an unpowered launch; FIREWATCH extends
native Water logistics around woodland; AIRFRAME RANGE exposes progressive
contact damage. ARCHIPELAGO, AEROLAB, TEMPEST, VELOCITY RANGE and RELAY remain.
The optional 2048 × 8192 canvas is not a new performance guarantee.

Direct expedition launchers select these environments in the same application.
The Windows archive contains the exact engine, native DLL, selected Rapier,
required VC runtime, project, package verifier, diagnostics and owner guide. It
requires no Python, development installation or earlier evaluator.

### Structural damage and continuing matter

The existing native aircraft store now carries authored material/support/control
connectivity. Revision-cached mass, COM, inertia, regional observations and exact
collider rectangles remain one compatible representation. A control linkage can
fail while the visible tail remains; engine support can disappear independently
of retained engine cells. Each stock aircraft starts with its intended support.

Progressive contact damage uses actual copied Rapier impulse and bounded local
cell removal. It starts enabled in the four new environments and remains opt-in
for retained reference scenarios. The strongest contact removes at most 24 cells
within a bounded radius; a 0.2 semantic-second actor cooldown survives retained
reconstruction. This is an explicit game-scale impact mechanism, not universal
fatigue or calibrated fracture.

Breakup is generation/revision/signature bound. Native reservation does not mutate
live custody. The ordinary host validates the complete proposed cohort and
prepares physical bodies before adoption. Refused preparation retains the parent.
Children inherit translation and angular point motion using their changed COM.
Obsolete bodies retire. Fragments continue ordinary collision and can undergo
further damage/reconstruction. Tiny matter remains in a bounded outbox until
actual native placement is acknowledged; blocked destinations retain ownership.

The ordinary Water witness uses stock PELICAN in actual native Water for 120
physical steps, with 98 wet samples and observed upward native buoyancy. A
separate NIMBUS specimen releases 68 acknowledged Water cargo units through the
ordinary V input, debits the same stock and reduces installed mass by 0.544.
Its 102 additional occupied Water cells reflect native fractional spreading,
not 102 created cargo units. For transfer isolation that carrier disables
gravity and aerodynamic loading; it is not a demonstrated airborne fire mission.

The ordinary-host destruction witness covers a native wall impact, refused native
return, reserved coherent separation and two subsequent fragment impacts. One
wall event removed fourteen cells and changed mass/inertia. A cooldown-qualified
child went from 28 to 5 cells and mass 1.25988 to 0.224978 while per-material totals
remained equal; one parcel remained retained when placement was blocked. These
are particular reproducible witnesses, not universal collision or conservation
claims. See [structural support](../../systems/pixelflyers-structural-support.md).

## Checkpoint evidence and retained failures

| Checkpoint | Actual outcome | Scope |
|---|---|---|
| `8b7cffc59b75fc0762b307fc533416f07dae29a3`, run 46793470684 | Linux and Windows passed; Windows 19 cases, ordinary host 263 checks, extracted evaluator and rendered/live UI gates passed | Module adoption before ordinary shared-weather integration |
| `e674930620a5dd132f3c5e01f5320dd4db44dedf`, run 46796566725 | Linux and Windows failed: older Drop Weight planner fixture supplied no physical generation | Windows 24/25 cases passed; combined host 266 checks passed; downstream rendering/package publication were not passes |
| `14df15b87cd3c46fcb2a2599ed5c1ecdbd63110f`, run 46803561491 | Linux passed 29 application and 10 native optimized/sanitizer cases; Windows passed 29 application cases and the original eight rendered frames, then failed the new gallery executable-identity wrapper | All three atmospheric specimens reported success; the wrapper confused the Windows console forwarder with the running engine; live input and evaluator upload were skipped |
| Corrected local planner | 271 checks, zero failures | Missing owner fails closed; fixture supplies one actual Rapier-space incarnation; full host stays independently exercised |
| Local combined continuity | 42 checks, zero failures | Ordinary Main/native World/Rapier, staggered aircraft, shared weather, pause/step, exact active-state JSON reopen and teardown |
| Local coupled destruction | 90 checks, zero failures; two actual inspected rendered captures separately | Real native return, reserved child custody and repeated impacts across reconstruction |
| Local atmospheric gallery | Three real scenes, each 60 physical / 61 native steps; inspected Compatibility PNGs | Visible transported clouds and powered exhaust; unpowered glider has no exhaust; unchanged letterboxes |

Receipts, source scopes, runtime hashes and negative results are retained in
[checkpoint evidence](evidence/checkpoints/aerogenesis-002-development.json),
[flight](evidence/flight/aerogenesis-002-alpha-development.json),
[handling](evidence/flight/aerogenesis-002-handling-addendum.json),
[structure](evidence/structures/aerogenesis-002-coupled-destruction-development.json)
and [weather captures](evidence/weather/beta-rendered-2026-12-02.json).
Local native compilation uses explicitly labeled GCC 14 drift. Hosted source
builds remain the platform release gates.

A development full run correctly rejected an aircraft script edit during its
Water witness. No Water-force assertion failed. The frozen repeat passed 31,702
checks. The Drop Weight failure was corrected without removing its tiny-material
witness or weakening a threshold: missing owner now returns a reviewable refusal.
The full local host passed 266 checks, including all three principal traversals,
but that development full-suite invocation remains failed because of its retained
planner and source-stability negatives.

The Windows gallery failure is an executable-role error in its strict checker.
The supplied console launcher has SHA-256 `d8055fb8…c34161c`, whereas Godot reports
the separately executed engine with SHA-256 `b2ca888d…8a6bf8`. Both exact files
were independently checked in the prior qualified package. Source, native DLL,
test and file/terminal JSON identities match. The correction records and checks
both executable roles; it does not remove an equality or weaken a scene gate.
See [platform identity and performance evidence](evidence/checkpoints/aerogenesis-002-platform-identity.json).

## Retained rendered Water observation failure

[Campaign 46806863098](https://github.com/techrote/cybersand/actions/runs/46806863098)
at `d7b89012480f1d0e3046427753829e37968d8d2c` passed all 29 application cases
on both platforms, all ten Linux native optimized/sanitized modes, eight Windows
reference captures and the strict atmospheric and destruction galleries. The
Windows Water scene correctly failed its observation-coverage gate: 120 physical
and 121 native steps yielded 52 unique copied observations, below the retained
minimum of 60. Of these, 44 observed actual Water contact; measured positive wet
area and impulses do not erase the failed coverage requirement. Final live-GUI
and evaluator publication steps were therefore skipped.

The fixture polled a latest-observation slot once per rendered frame. Several
completed physical steps could occur between those polls. The corrected test
observer reads the copied hydromechanics after Main's completed physical
callback while preserving ordinary continuous execution. It neither applies
forces nor owns simulation scheduling. The original 60-second, 120-step,
60-unique-observation, 20-wet-observation, positive-force and custody requirements
remain. An actual X11 Compatibility run limited to 20 rendered frames/s passes
all 74 checks and two framebuffer captures: 120 contiguous owner observations,
120 unique native samples and 99 wet samples, within 26.05 seconds. A prior
paused-Step attempt exceeded the unchanged deadline and was superseded. The
frozen successor must still pass the full campaign separately.

See the [retained Water failure and comparative measurements](evidence/checkpoints/aerogenesis-002-water-observation.json).

## Comparative pacing

These Windows receipts measure completed semantic progress, not rendering FPS.
The authored aircraft/world workloads match. The first integrated mixed run
unintentionally enabled full cloud transport absent from the module checkpoint,
so its total atmospheric work differs; corrected Windows recovery remains to be
measured at the final source.

| Matched workload | Module checkpoint steps/s | First integrated checkpoint steps/s |
|---|---:|---:|
| Mixed 512 × 512, four aircraft + one fragment, 6000 steps | 52.69 | 37.51 |
| SKYLINE reduced thrust, 1812 steps | 27.90 | 27.91 |
| SKYLINE stock high speed, 561 steps | 21.65 | 22.27 |
| STRATOS vertical, 270 steps | 16.60 | 17.24 |

The mixed regression is retained. Observed native mean was 6.235 → 6.366 ms;
native observed p95 remained in (6.75, 7.00] ms. Sampling coverage is explicitly
incomplete. Separate native/worker/Rapier timings, cold/later intervals, physical
populations and Godot allocations remain in receipts. Shared hosts and changed
physical trajectories prevent a simple causal hardware claim. A subsequent
explicit-transport default correction receives its own matched run. At the
`14df15b87` checkpoint, Windows measures 41.72 / 26.84 / 20.91 / 15.85 steps/s for
the same four authored scenarios; Linux measures 59.91 / 44.86 / 35.74 / 26.88.
The Windows mixed result improves over checkpoint 02 but remains below the module
checkpoint. Its graphical-wrapper failure prevents complete package acceptance.
At `d7b890124`, Windows records 39.33 / 26.45 / 20.82 / 15.78, and Linux records
39.66 / 27.30 / 20.82 / 15.48 for the same four scenarios. The Linux native binary
is byte-identical to the preceding campaign despite the substantial timing
variation. These retained values further limit causal claims from shared hosts.

Two opposite-order local GCC14 comparisons retain the negative result: the
original source measures 35.09 steps/s in each pair, while the candidate measures
25.30 and 32.45. Native and Rapier latency tails also vary. Both versions complete
all required steps and custody checks; candidate weather is explicitly
analytical-only in this workload. These results do not establish a single causal
overhead figure or a general performance recovery. All four local runs, hashes
and timing scopes remain in the platform-identity evidence above.

## Residual limits and convergence handoff

- Physical owner Windows acceptance remains outstanding. Automated campaigns do
  not certify interactive feel, display pacing or TITAN RTX performance.
- Terrain airflow is an authored local approximation. Newly painted terrain does
  not regenerate all wind primitives. Remote transported clouds/puffs retire;
  persistence covers only the supported active region plus analytical fields.
- Automatic environmental plume polling is not established: ordinary source
  wiring demonstrates applied-engine exhaust and powered partial-support smoke.
  Generic fire, spray, evaporation and dust adapters remain available experiments.
  Dense 32-disturbance specimens retain approximately 22–24.5 ms p95 weather
  update tails. The one-second atmospheric gallery is a presentation witness;
  sustained thermal benefit is separately measured by 600-step/10-second matched
  native-airframe/Rapier fixtures that exclude Main native World and rendering.
- Planar lift/stall/drag, propulsion and assistance are bounded game models.
  Three-dimensional roll/yaw, CFD and calibrated meteorology are not implemented.
- Impulse erosion currently reconstructs the bounded physical cohort; repeated
  damage can hitch. A final cell remains as an outbox carrier. Automatic complete
  settled-fragment return is absent. The 32,768 native rectangle cap remains.
- Default native condition bytes, absent parcel momentum/thermal history and
  donor paired-store atomicity limits remain. Material identity/custody evidence
  does not establish exact total mechanical-energy or thermal continuation.
- Aircraft snapshots retain topology, cargo, motion, actuator targets and active
  weather. World snapshots preserve material IDs, excluding fractional Water,
  velocity, heat, reaction history and airborne native parcels. Owner saves are
  not deleted.
- PELICAN retains actual Water buoyancy/resistance. Flooding, conventional water
  takeoff, articulated gear, rotor-wash material momentum, aerostats and variable
  geometry remain successor work.
- Graphical structural experiments provide selected region cuts, material loss,
  reconstruction and before/after measurements, not a general airframe CAD tool.
- The documentation retrieval checker retains pre-existing missing companion
  references: `SOURCE-PROVENANCE.json`, `docs/WEB_THREADING.md`, `tools/dev.py`,
  `docs/LOCAL_DEVELOPMENT.md`, `validation/browser-results.json`. Missing files
  were not fabricated and acceptance rules were not weakened.

Future Rapier convergence must preserve generation fences, completed-body
publication, COM velocity correction, native geometry revisions, the pinned
contact coordinate convention and acknowledged material-return path. Backend
migration, joint machinery, Material Renaissance, ObjectShard chemistry and
unrelated held programmes remain independent. This branch stays Draft/HOLD:
no mainline merge or Ready promotion before explicit owner Windows acceptance.
