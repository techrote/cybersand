---
title: PixelTanks native terrain and cargo
status: Current
document-kind: contract
scope: PIXELTANKS-GENESIS-001 opt-in terrain adapter, material custody, bounded support probes and qualification limits
canonical-for: [pixeltanks-terrain-coupling]
last-reviewed: 2026-12-02
related-documents: [../architecture/rigid-body-and-cellular-coupling.md, ../architecture/simulation-tick-and-threading.md, ../reference/level-saves-and-replay.md]
---

# PixelTanks native terrain and cargo

[MACHINERY-LAB-001](machinery-lab.md) consumes this native material contract for bounded cargo and local blade work. Its accounting observer adds no competing soil law or material inventory; [grading limitations](../research/machinery-lab-001/excavation.md) preserve ordinary native settling.

**Implementation candidate / Draft-HOLD.** This contract describes source in the
PixelTanks integration branch. Actual native, Godot and Windows qualification
must be recorded against the exact integrated source; authored tests are not
execution evidence.

**Latest executed checkpoint:** native and Linux/Windows application gates pass at
`0d33fd5cf9f9712f3e9b56de972a3df4680d7bb8`; see
[final source qualification](#final-source-qualification-0d33fd5) and its
[compact evidence record](../../evidence/pixeltanks/genesis-terrain-final-0d33fd5.json).
Historical failed gates below remain attributed to their earlier source.

## Ownership and native integration

The PixelTanks Workshop owns one exclusive CyberNativeCellWorld. It calls
terrain operations between native ticks on the same owner. The ordinary native
World retains all cells and executes the existing material kernels. Godot owns
rigid bodies, constraints, controls, display and copied telemetry. No second
cellular simulator, per-cell rigid body or alternate paint authority is added.

[Native mechanics](../../native/include/cybersand/mechanical_terrain.hpp) implement
bounded material operations using existing World accessors. The
[GDExtension adapter](../../godot/native_extension/pixeltanks_terrain_adapter.inc)
and [Godot facade](../../godot/scripts/pixeltanks/pixeltanks_terrain.gd) expose
copied requests and receipts.

The current Workshop uses a separate exclusive native World. Its interface can
later be carried through the ordinary simulation-worker request mailbox, but
direct calls into an ordinary worker-owned World are not admitted.

## Material response and support

The native probe samples a segment no longer than 192 cells at half-cell
intervals. It reports the nearest actual hard-surface cell or existing native
granular_support_at witness. Transient vehicle masks do not become support.
The hit contains material identity, position, local normal, density and
displaceability. `native_granular_bearing` is true only for an admitted granular
support hit; hard surfaces and misses return false. A sampled suspension uses
this distinction when its contact reaches into the hull: soft native bearing
must not be duplicated, while hard contact must still permit spring extension
after bottoming out. This is separate from cargo eligibility.

Friction and support multipliers are **model parameters**, not measurements or
material science calibration. Defaults are hard support 1.0, packed granular
support 0.72, hard friction 0.9 and granular friction 0.62. Ice uses 0.08,
Wet Asphalt/Wet Cobblestone 0.32, Dust 0.38 and movable Stone 0.78.
These values are used by the actual suspension/drivetrain; the laboratory does
not substitute its own mechanics.

The probe reads bounded neighborhoods. It does not scan the whole canvas and
does not create permanent granular terrain colliders. Moving or removing grains
changes subsequent support witnesses immediately. This is a bounded
terramechanical approximation, not a continuum soil model, calibrated ground
pressure or independent compaction law.

## Conservative material operations

A request has kind, origin, optional direction, radius, reach, max_cells,
bucket_id and a strictly increasing request_id. The Godot facade allocates
native request IDs and returns the equipment-local identity separately as
equipment_request_id. Duplicate or older native IDs are refused without
repeating material transfer. Equipment-local IDs are also checked before the
facade allocates a native ID: each of the eight bucket owners admits only
strictly increasing positive integer IDs for its current equipment lifetime.
Replaying a collected request cannot transfer a second set of cells. The bounded
ordinary fleet now admits four explicit owners by slot and `assembly_generation`.
Requests and receipts carry that generation; withdrawn and previous generations
are refused before any global native command ID is allocated. Empty-slot reuse
starts its local sequence at one under a strictly newer generation. Semantic
continuation retains generation counters for both active and retired slots and
reconstructs their admission. A fresh World resets the facade lifetime. Legacy
standalone facade callers without registered fleet owners retain generation-one
request behavior; they do not gain access to an unadmitted ordinary fleet slot.

| Bound | Value |
| --- | ---: |
| Tool radius | 0–12 cells |
| Straight displacement reach | 1–12 cells |
| Changes per native command | 1–64 cells |
| Candidate footprint | At most 625 cells |
| Native cargo buckets | 8 |
| Admitted ordinary fleet owners | 4 |
| Cells per bucket | 512 |
| Facade batch | At most 8 commands |
| Recorded receipt history | 240 |

Push selects movable native Powder cells and uses
World::relocate_stored_cell. That existing path carries state and temperature,
updates native dirtiness/activity and maintains native sidecars where relevant.
Sources under body masks are protected. Destinations must be empty and unmasked.

The bounded path may pass through other movable grains. This represents bulk
redistribution within loose soil; it is not a trajectory of an individually
resolved grain. Hard terrain, non-powder materials, transient masks, world
boundaries and diagonal hard-corner cuts stop the path. A leading-first scan
prevents the same transferred parcel from being pushed twice in one command.

Collection transfers a Powder cell to one native-owned cargo record containing
material, state A, state B and temperature, then leaves Empty at the original
position. Release writes that record into a valid empty unmasked cell and
retires the cargo record. Capacity exhaustion and blocked release retain cargo.

Cargo deliberately excludes Water and every other liquid, gas, agent and hard
building material. Liquid flux, pressure and inertial sidecars therefore cannot
be silently lost in cargo. Stored Powder reactions are paused while held; the
same ordinary material resumes simulation after release. Collection is not a
chemically active moving bucket volume.

World plus cargo cell counts are conserved by these operations. The native
World quantity ledger records cargo transfers across its external boundary;
cargo has separate explicit custody. Thermal/state metadata is preserved.
No change is called compaction, and no material is deleted to create a rut.

## Ruts and engineering equipment

Blade and bucket commands use the same native operations. A tool offers contact
points outside protected transient masks; no ordinary material edit is
authorized to erase a foreign body footprint.

The material transfer is bounded engineering work at the actual tool pose.
It does not calculate a cutting-energy budget or an equal and opposite tool
impulse for each transferred grain. Powered joint dynamics and nearby native
contacts remain physical; force-limited cutting and a closed momentum exchange
belong to the continuing terramechanics work.

The optional track facade requests a small rearward/upward displacement only
for a displaceable contact with positive load and nontrivial slip. It acts every
six native ticks, with at most four commands and one to three cells per contact.
Effective loading changes this finite displacement budget. Displaced grains
remain in the native World; any resulting depression and accumulation continue
to evolve under the same cellular rules.

This model does not assign a downward chassis teleport, preserve a fictitious
soil depression texture, or alter global gravity. Support changes feed the same
runtime suspension probes. Detailed sinkage laws, cohesive soil, effective
stress, pore pressure and true compaction remain future work.

## Cargo mass, lifecycle and persistence

Receipts include carried_density, the sum of the admitted native material
densities, plus carried_mass. The latter is a documented conversion to Godot
model mass: one Sand cell contributes 0.025 mass units. This is not an SI
measurement. The equipment owner applies it to the bucket assembly.

Native cargo persists independently of transient button state. Switching or
removing equipment must either retain its bucket ownership or release its
contents into available space; failed release does not silently discard the
remaining inventory. A deliberate whole-world reset discards that entire
experimental world, including its cargo.

Save uses the existing full physical-state codec, with cargo and articulated
configuration retained separately. Wave Flow is unsupported by that codec on
accepted main, so evolved PixelTanks checkpoints use Current/FreeMass unless
a separately qualified codec is integrated.

Loading is staged into a new adapter of the saved extent/configuration:
import native physical bytes, call mechanical_refresh_coupling, restore
cargo once, reconstruct mechanical bodies, publish their masks, then adopt the
new session. A malformed cargo record or failed native import preserves the
previous live session. Cargo import is single-use and refused after ordinary
native ticking or mechanical commands.

The physical codec preserves authoritative cells and supported native
sidecars. Live Rapier body handles, joints and transient obstacle masks are
reconstructed, not deserialized. This is playable checkpoint restoration, not
a promise of bit-identical multi-engine trajectory replay.

`get_physical_state_hash()` includes the current transient obstacle mask as well
as cellular authority. CYPS excludes that live mask. A post-step hash therefore
need not equal a fresh reopened hash before occupancy is rebuilt. Worker-budget
comparisons should hash the same live phase; continuation checks compare full
CYPS bytes, cargo and mechanical poses. They must not discard authoritative
cell state merely to obtain a matching reduced hash.

## Large canvases and cropped observation

Existing diagnostic construction remains limited to 2048 cells on each
axis unless the explicit mechanical_world=true option is supplied.
Mechanical construction admits width up to 8192, height up to 2048 and at most
16,777,216 cells. Existing extent-derived native chunk capacities are retained.

mechanical_terrain_snapshot returns copied material IDs and RGBA pixels for
a crop no larger than 1024×768. It never computes a full-world state hash.
Rendering can refresh a camera crop without traversing every offscreen cell.
This observation path does not suspend offscreen physics.

Existing Workbench construction reserves substantial occupancy/raster storage.
At 8,388,608 cells the full occupancy reservation alone can cost 64 MiB on a
64-bit runtime, and the raster-index reservation is 32 MiB, alongside native
cells and the 16 MiB body-ID mask. These are reservations, not observed peak-RSS
measurements. Performance and practical traversal require actual integrated
measurements.

## Reproducible qualification

Native gates:

~~~sh
make pixeltanks-terrain-test
make pixeltanks-terrain-sanitize
~~~

The [native suite](../../native/tests/test_mechanical_terrain.cpp) exercises actual
World tuple/thermal transport, independent World-plus-cargo conservation, mask
and hard-wall refusal, diagonal corner blocking, fractional Water protection,
exact bucket capacity, reconstruction, repeated deformation and 3,600 successful
semantic ticks.

Godot gate, after building and loading the source-matched extension:

~~~sh
godot --headless --path godot --script res://tests/pixeltanks/test_terrain.gd
~~~

The [Godot suite](../../godot/tests/pixeltanks/test_terrain.gd) exercises real
bindings, material-dependent support, copied crops, native collection/release,
request deduplication, native physical save/reload, single-use cargo restoration
and actual principal-canvas allocation/far-edge material readback at 8192×1024
and 4096×2048.

A successful allocation/crop test is not a large-world traversal, rendering
performance, machine stability or physical owner acceptance result. Those
claims require the integrated Workshop and packaged Windows evaluator.


## Mechanical body sampling

The ordinary Workbench roster remains immutable. Only a World explicitly
constructed with `mechanical_world=true` accepts changes to mass, inertia,
bounded material-dependent friction and COM-relative proxy centers at a native
tick boundary. Dimensions, body ownership, proxy count and relative physical
proxy placement stay fixed. A roster
rebuild still requires `mechanical_refresh_coupling()` before publishing the new
session.

The owner uses this order:

1. Advance controls and powered equipment; sample actual Rapier body states.
2. Call `mechanical_prepare_occupancy` with COM-relative local geometry. This
   publishes a current occupancy mask but does not move cells, consume the sample
   serial, alter previous body poses or measure forces.
3. Apply bounded terrain requests and acknowledge actual bucket mass receipts.
4. Repack the same unpublished sample serial with the updated actual mass.
5. Call `prepare_workbench_coupling` once. It reconciles overlap and measures
   cellular response using the final mass and current material state.
6. Execute the native tick, apply its accepted response, then step Rapier.

This prevents repeating an overlap displacement to correct a stale mass sample.
A body-origin proxy center is invalid when the COM has moved: the adapter must
publish `rectangle.center - direct.center_of_mass_local`. Native validation
checks the reconstructed world-space center. Staging is refused after final
physical preparation for the same native tick.

The Godot terrain witness checks staged occupancy without material movement,
source-mask protection, changed cargo mass on the same unpublished serial,
trimmed COM on the next tick, exact conservation and continued refusal of dynamic
mass in an ordinary Workbench World.

CYPS import into a mechanical Workbench World reconstructs granular arrival
observation on the unexposed candidate before its saved tick is restored. This
keeps LA-SELECTIVE event sampling active after reopen. Transient contact history
starts cold; it is not a claim of bit-identical Rapier continuation. Ordinary
native imports retain their previous observer configuration by default.


## Executed native evidence

The compact native suite passed on source
[6a31959a36bd1ca06c203bd30eac463cc70a929a](https://github.com/techrote/cybersand/commit/6a31959a36bd1ca06c203bd30eac463cc70a929a)
in [GitHub Actions job 142233678668](https://github.com/techrote/cybersand/actions/runs/46527883219/job/142233678668).
Both release and AddressSanitizer/UndefinedBehaviorSanitizer builds passed
4,183 assertions, including the 3,600 successful-tick checks.

| Native fixture | Release | ASan/UBSan |
| --- | ---: | ---: |
| Successful semantic ticks | 3,600 | 3,600 |
| Stress elapsed time | 0.591880 s | 4.50119 s |
| Semantic steps per second | 6,082.31 | 799.788 |
| Actual material transfer events | 1,477 | 1,477 |
| Initial / final World plus cargo Sand | 3,000 / 3,000 | 3,000 / 3,000 |
| Resident storage chunks | 2 | 2 |
| Assertions passed | 4,183 | 4,183 |

The fixture uses one native worker and a 256×128 domain. Transfer events count
operations, so a grain moved on different ticks contributes more than once.
No sanitizer finding was emitted. These numbers measure the isolated cellular
workload on the hosted Linux runner; they do not measure rendering, articulated
bodies, a large-world traverse, Windows, or the owner's Ryzen/TITAN hardware.

The [machine-readable record](../../evidence/pixeltanks/genesis-native-terrain-6a31959.json)
pins source, commands, job, limits and the
[original log artifact](https://github.com/techrote/cybersand/actions/runs/46527883219/artifacts/15430042662).
Its archive SHA-256 is
`40de0d5ca4917accaa98399a4719e13f92afd4ad8e15e8e30680f0e32a4c763e`.
GDExtension integration and physical owner qualification are separate gates.

## Excavation and actual Water drainage

Source
[33b6d0c1d258f8e25c596798307b26d3b095d6d0](https://github.com/techrote/cybersand/commit/33b6d0c1d258f8e25c596798307b26d3b095d6d0)
passed 4,192 native assertions in both release and ASan/UBSan builds in
[job 142240401015](https://github.com/techrote/cybersand/actions/runs/46529800396/job/142240401015).
Its paired reservoir witness starts from identical native physical state.
One copy retains a supported Sand gate; the other collects its ten actual
Sand cells through the same mechanical cargo API.

After 240 ticks in each World, the closed reservoir has zero downstream Water,
while the excavated reservoir has 3,472 fixed-point Water quantity units
downstream. Both still contain exactly 1,070,490 Water quantity units. All ten
collected Sand cells can subsequently be released elsewhere, with exact total
sediment custody. These are native quantity units, not liters or a calibrated
flow-rate measurement.

The [original artifact](https://github.com/techrote/cybersand/actions/runs/46529800396/artifacts/15431076451)
has archive SHA-256
`8dd021ccf01ac6d924a3d4f97952291586ec395de44df3bab9f7d1cbf3b38695`.
This fixture qualifies actual terrain editing changing actual Water flow. The
integrated excavator reach, operator controls and final Windows package remain
separate qualification gates.

## Population and matched surfaces

[The population witness](../../godot/tests/pixeltanks/test_population.gd)
constructs the actual runtime vehicle, powered equipment, native terrain and
COM-aware bridge components. It compares one and four Terraformers in an
identical bounded cellular scene, with the same eight-command global tool
budget. It records native, material, Rapier and complete-step timing
distributions, conserved grains, actual native displacement, body/collider/joint
counts and lifecycle teardown. Rendering and process RSS are explicitly outside
this fixture.

Its single-Scout surface comparison uses actual Wall (material 1), Sand (2),
Ice (9) and Raw Clay (103), with equal top elevation. Raw Clay currently uses an
immobile native solid rule; this does not implement cohesive soil or mud.
Workshop worlds predominantly use Reinforced Concrete (58) as the authored hard
structure material. Both Wall and Reinforced Concrete receive the current hard
support response, despite their different native density descriptors.

The population fixture disables the optional track-rut facade because its phase
currently advances per caller. Powered blades and native moving-body
reconciliation still modify real cells. This isolates an honest shared-world
material workload with explicit work bounds. The executed shared-component
results below precede the separately qualified player-selectable fleet runtime.


## Executed shared-world and material-response evidence

Source
[d49069896560f245ce54fa89461550f4afffbe5d](https://github.com/techrote/cybersand/commit/d49069896560f245ce54fa89461550f4afffbe5d)
passed all 44 population/surface assertions and all 67 terrain-binding assertions
in [Linux job 142252420673](https://github.com/techrote/cybersand/actions/runs/46533249856/job/142252420673).
The six population/surface cases completed 2,880 actual coupled semantic ticks
in 3.986206 seconds including fixture construction and teardown. Godot was
4.7.stable.official.5b4e0cb0f, with Rapier2D 0.35.2 and one native worker on a
GitHub-hosted Ubuntu 24.04.5 runner. Rendering was excluded from these fixtures.

Each surface case settles the same SCOUT for 180 ticks, then commands the same
drive input for 180 ticks. Native surfaces share the same top elevation.

| Actual native surface | Model friction / support | Driven distance | Final model slip ratio | Explicit grain moves |
| --- | --- | ---: | ---: | ---: |
| Wall 1 | 0.90 / 1.00 | 115.310 cells | 0.00161 | 0 |
| Sand 2 | 0.62 / 0.72 | 109.761 cells | 0.00158 | 16 |
| Ice 9 | 0.08 / 1.00 | 51.507 cells | 0.23510 | 0 |
| Raw Clay 103 | 0.90 / 1.00 | 115.310 cells | 0.00161 | 0 |

The lower Ice distance and higher final slip are measured outcomes of the
declared model under this input. They are not material calibration. Raw Clay
matches Wall because its current native rule is an immobile solid; this result
does not establish a deformable-clay model. Sand counts remained exact.

The population cases place identical Sand banks in the same 1024×512 World,
then operate actual TERRAFORMER chassis and powered blades. Both execute 720
coupled ticks: 120 settling and 600 driven/tool ticks.

| Shared population measurement | One TERRAFORMER | Four TERRAFORMERs |
| --- | ---: | ---: |
| Rigid bodies / joints | 2 / 1 | 8 / 4 |
| Hard terrain colliders | 26 | 26 |
| Maximum tool commands in one tick | 1 | 4 |
| Explicit blade grain-transfer events | 303 | 1,072 |
| Native overlap-displacement events | 31 | 169 |
| Cumulative native contact observations | 3,926 | 16,829 |
| Initial / final World plus cargo Sand | 5,120 / 5,120 | 5,120 / 5,120 |
| Complete semantic-step p50 | 1.019 ms | 2.580 ms |
| Complete semantic-step p95 | 1.130 ms | 2.844 ms |
| Complete semantic-step p99 | 1.787 ms | 2.990 ms |
| Native tick p50 / p95 | 0.107 / 0.247 ms | 0.346 / 0.618 ms |
| Material command p50 / p95 | 0.005 / 0.056 ms | 0.009 / 0.168 ms |
| Rapier step p50 / p95 | 0.051 / 0.067 ms | 0.068 / 0.258 ms |

Transfer/contact counts are cumulative events; they do not identify unique
grains or unique contacts. Sampled suspension support is reported separately
from direct native cell/body contacts. These fixtures retain real suspension
forces on actual Rapier bodies even when the direct native contact counter is
zero. No latency percentile is relabeled as render FPS. Peak process RSS and
owner-hardware performance were not measured, and each case has one retained
runner repetition.

The [machine-readable evidence](../../evidence/pixeltanks/genesis-terrain-population-d490698.json)
pins all measurements, scope and archive hashes. The
[original Linux artifact](https://github.com/techrote/cybersand/actions/runs/46533249856/artifacts/15433747042)
has SHA-256
`270c14907d76c68f09332cdbb471f58538228ae39ed29438dd70e278ee102e4a`.
That broader Linux job retained unrelated integration failures; the positive
terrain/population gates do not convert it into an overall programme pass.

On the same source, [native job 142252421165](https://github.com/techrote/cybersand/actions/runs/46533249856/job/142252421165)
passed 4,328 focused assertions in both release and ASan/UBSan builds, plus all
192 retained core tests. The observer regression now proves identical CYPS
bytes and physical hashes after restoring tick 30, followed by 24 identical
native continuation ticks with observation disabled/enabled. All nine admitted
Powder species preserve material, both state fields and temperature across 27
actual relocation/collection/release operations. Their descriptor-density sum
is 16,480, and none of those Powder operations changes hard-collider revision.

The paired Water gate retains its exact 1,070,490 quantity units, with zero
downstream quantity when closed and 3,472 after excavation. The 3,600-tick native
stress retains all 3,000 grains after 1,477 transfers. Its release duration is
0.663388 seconds (5,426.69 semantic steps/s); the sanitizer duration is 6.85564
seconds (525.115 steps/s). These are isolated native timings. The
[native artifact](https://github.com/techrote/cybersand/actions/runs/46533249856/artifacts/15433631403)
SHA-256 is
`1e74c77cb589e901c94ad4e0a6265f8e087b591618c54a09eaecfce6581182aa`.


### Hosted Windows comparison

The source-matched [Windows job 142261393241](https://github.com/techrote/cybersand/actions/runs/46533249856/job/142261393241)
also passes all 67 terrain-binding and all 44 population/surface assertions.
Its 2,880 coupled ticks complete in 5.236941 seconds on GitHub's Windows Server
2022 image `20261123.376.1`. This is automated Windows execution, separate from
physical evaluation on the owner's Ryzen 5 5600X and TITAN RTX.

| Windows shared population measurement | One TERRAFORMER | Four TERRAFORMERs |
| --- | ---: | ---: |
| Explicit blade / native displacement events | 305 / 31 | 1,066 / 170 |
| Initial / final World plus cargo Sand | 5,120 / 5,120 | 5,120 / 5,120 |
| Complete semantic-step p50 | 1.348 ms | 3.145 ms |
| Complete semantic-step p95 | 1.512 ms | 3.500 ms |
| Complete semantic-step p99 | 1.846 ms | 3.625 ms |

The four matched surface distances equal the Linux results to the reported
precision. The machine-contact workloads have small trajectory/event differences,
so these observations do not establish general cross-platform trajectory
determinism. Each platform independently retains exact material custody and
passes the same assertions. The [Windows source evidence artifact](https://github.com/techrote/cybersand/actions/runs/46533249856/artifacts/15435615053)
has SHA-256
`9a1032664423c7fab1d0b10edfd2a28abfa6a9939a13778e9da7402d8395f5c0`.
That broader Windows job has the same two root runtime failures and four
outrigger failures retained by the Linux run. Package sealing did not execute;
this artifact is execution evidence, not an owner evaluator.

## Experimental amphibious component

Mechanical owners may opt into the retained Pixelboats displaced-volume and
wet-surface component. The pure
[hydromechanical accumulator](../../native/include/cybersand/hydromechanics.hpp)
is reused from source
[13b63bd868f63c13fa109b9868dae105249ae80e](https://github.com/techrote/cybersand/commit/13b63bd868f63c13fa109b9868dae105249ae80e).
The bounded
[native observation adapter](../../godot/native_extension/workbench_hydromechanics.inc)
reads actual Water beside the body's current masked silhouette. It reconstructs
a local cross-section for volume quadrature, measures wet exterior surfaces and
samples a three-by-three external propulsor footprint. It owns no fluid cells.

This is an explicit model approximation. Unknown or obstructed side gauges are
dry; the model does not implement trapped air, flooding, sealed compartments,
cargo-water ownership or a replacement pressure solver. It retains a maximum
192 sampled rows, at most 64 by 64 volume nodes per rectangle, and the existing
eight-rectangle owner bound.

An opted-in owner supplies `hydromechanics` with exactly `density`, `drag` and
`slam`, plus a COM-relative `hydromechanical_probe` and optional
`hydromechanical_com_offset`. Density lies in 0.002–0.08 model mass per cell area;
drag and slam lie in 0–4. The probe is bounded to 128 cells and COM offset to
32 cells. Configuration remains fixed for that physical owner lifetime.
Ballast trim may shift the COM-relative probe only while preserving its authored
mount and matching the common collision-geometry shift.

The native row adds one bounded buoyancy/resistance wrench and publishes its
components, wet area, sampled counts, wet propulsor fraction and any numerical
capacity scaling. The old Water boundary-pressure approximation is suppressed
only for that opted-in owner; actual conservative overlap displacement remains.
Fluid gravity is fixed at 156 model acceleration units, so Pump and Unweight
change the assembly's effective loading without also changing buoyancy.
The hydro wrench is a modeled body response: Current/FreeMass Water has no
continuous velocity field receiving an equal and opposite drag or propulsor
impulse. Material ownership remains conserved, but total coupled rigid/fluid
momentum conservation is not claimed. Flow velocity is sampled only when the
selected existing Water solver exposes it; otherwise this model uses zero.
Ordinary Workbench owners cannot silently enable this experimental component.

The binding witness constructs dry, partly immersed, fully immersed and Pump
cases from actual native Water, checks exact unchanged Water ownership, compares
the declared full-volume force, validates COM-relative probe continuity and
preserves ordinary Workbench refusal.


## Executed hydromechanics and fleet custody

Source
[797d72b4341bec2b1a8e122191d004664a9aba5e](https://github.com/techrote/cybersand/commit/797d72b4341bec2b1a8e122191d004664a9aba5e)
passes all 117 terrain-binding assertions in
[Linux job 142265941923](https://github.com/techrote/cybersand/actions/runs/46537128064/job/142265941923).
The actual native Water fixtures report displaced areas 0, 32 and 64 for dry,
partial and full immersion. A fully immersed 8×8 test hull receives the declared
upward buoyancy impulse 3.328 model units at density 0.02, fluid gravity 156 and
one-sixtieth-second timestep. Pump produces the same buoyancy while changing
vehicle loading. Water counts remain exact and no second legacy Water wrench is
added. These validate this implemented model, not a calibrated fluid solver.

The real runtime AMPHIBIAN course passes 33 assertions across 2,547 native/Rapier
ticks in 11.469881 seconds. The vehicle enters Water at tick 327, becomes
buoyancy-supported at tick 419, and returns to dry terrain at tick 2,513.
The witness records 588 supported-floating ticks, 1,928 wet-thrust ticks, zero
dry thrust, final position approximately (951.84, 343.06), and unchanged native
Water quantity 9,720,600. It also exercises ballast release, adding another
machine and reopening without changing that Water quantity. The complete
trajectory and final state remain in the original execution artifact.

The [loaded fleet witness](../../godot/tests/pixeltanks/test_fleet_cargo.gd)
passes 74 assertions across 720 actual shared-world ticks in 2.134981 seconds.
Both excavators use production articulated equipment and the same global native
terrain facade.

| Loaded fleet custody | First excavator | Second excavator | Combined World plus cargo |
| --- | ---: | ---: | ---: |
| Collected Sand cells | 52 | 50 | 1,413 cells |
| Loaded model mass | 1.300 | 1.250 | Not an SI measure |
| Cells retained through save/reopen | 52 | 50 | 1,413 cells |
| Cargo after both native releases | 0 | 0 | 1,413 cells |

The 12 physical bodies are reconstructed once and retired at teardown. The
test refuses an actual equipment-local request replay before material mutation.
It also rejects a corrupted secondary equipment mass transactionally, preserving
the live native bytes, all parcels and prior ownership. Selecting one excavator
never spends the parked peer's cargo. The final World contains all 1,413 Sand
cells after both buckets release.

[Native job 142265942473](https://github.com/techrote/cybersand/actions/runs/46537128064/job/142265942473)
passes 4,328 terrain assertions in release and ASan/UBSan, all 192 retained core
tests and 117 pure hydromechanics checks. The observer, nine-Powder custody and
paired drainage results remain exact. The full
[Documentation and provenance job](https://github.com/techrote/cybersand/actions/runs/46537134280/job/142265966019)
passes, including the explicit reviewed observer-restoration source transition.

The [source-specific evidence record](../../evidence/pixeltanks/genesis-terrain-hydro-cargo-797d72b.json)
retains numerical results and artifact identities. Its
[Linux archive](https://github.com/techrote/cybersand/actions/runs/46537128064/artifacts/15435129940)
has SHA-256
`abce0dbb893953b6cd4efbe181912a575ccd36b07e6f73bad9f58da48296eaf4`.
The broader Linux qualifier still fails a Physics Lab anchor-load witness;
these passing material and hydromechanics gates do not override that failure
or the owner physical Windows requirement.


### Windows execution of the same material and hydro source

[Windows job 142273091857](https://github.com/techrote/cybersand/actions/runs/46537128064/job/142273091857)
also passes all 117 binding, 74 loaded-fleet and 33 amphibian assertions.
The binding reports the same 0/32/64 displaced areas and -3.328 full/Pump
buoyancy impulse. The two excavators collect 53 and 21 Sand cells, retain their
respective native model masses 1.325 and 0.525 through reopening, then release
all 74. Their authored World plus cargo total remains exactly 1,415 cells
through the 720-tick run, which takes 2.431552 seconds.

The Windows amphibian reaches dry return at tick 2,500 and finishes the complete
2,534-tick witness in 11.527985 seconds, again retaining 9,720,600 native Water
quantity units and zero dry thrust. Physical trajectories, tool-mouth positions
and resulting collection counts differ across platforms; each platform checks
its own exact material ledger. General cross-platform trajectory determinism
has not been established.

The [Windows source archive](https://github.com/techrote/cybersand/actions/runs/46537128064/artifacts/15435776902)
has SHA-256
`9ebd4eaa229cf42693ff29a2b610921edf1b779843eb0614314965fd042227b7`.
The same Physics Lab anchor-load assertion fails on Windows, so source3 package
sealing and independent extraction are skipped. The passing subsystem results
remain automated hosted evidence, separate from owner physical qualification.

## Measured loading and repeated granular traversal

The source-matched Linux qualification of
`3cc2881d744ca4e4e1ad0e4d6bda86c66b0e9403` executes
[the loading and repeated-traverse witness](../../godot/tests/pixeltanks/test_terramechanics.gd)
through the same native/Rapier component harness used by the population test.
[Job 142276860632](https://github.com/techrote/cybersand/actions/runs/46539914702/job/142276860632)
passes all 81 assertions over 3,540 actual coupled ticks in 4.176126 seconds.
Each loading case settles for 180 ticks, drives for 180 and reverses for 60.
Every case preserves its complete 4,064-cell Sand ledger.

| Configuration | Actual mass | Moment of inertia | Settled suspension load estimate | Mean compression, cells | Forward travel, cells | Grain transfer events |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| SCOUT, normal | 3 | 425 | 467.912 | 2.128 | 109.761 | 44 |
| SCOUT, Pump | 3 | 425 | 935.825 | 4.255 | 104.868 | 52 |
| SCOUT, Unweight | 3 | 425 | 93.582 | 0.426 | 25.614 | 155 |
| SCOUT, Pump and Unweight together | 3 | 425 | 467.912 | 2.128 | 109.761 | 44 |
| SCOUT, four added ballast units | 7 | 545.381 | 1,090.503 | 5.217 | 66.860 | 76 |
| MAMMOTH | 12 | 3,856 | 1,871.648 | 3.235 | 70.911 | 60 |

These are simulation mass, inertia and force units. Reported pressure is force
divided by two-dimensional contact length, **not pascals**. Normal SCOUT,
Pump and Unweight report settled estimates of 16.247, 32.494 and 3.249
respectively. Pump changes force balance without changing inertial properties;
ballast changes both mass and inertia. MAMMOTH uses its actual heavy geometry,
drivetrain and suspension, so its compression is not a same-spring mass
comparison.

The Unweight result is particularly informative: lower normal load reduces
available traction in this bed. At the end of the forward phase its slip ratio
is approximately 0.712, compared with 0.00158 for normal loading, and it advances
only 25.614 cells. More grains are relocated by the slip-driven bounded tool.
This fixture does **not** show that Unweight reliably improves recovery.
The simultaneous-input case matches neutral loading.

The repeated-traverse case makes four 180-tick passes, alternating direction.
Measured travel is +109.761, -49.859, +22.608 and -50.965 cells, with 16, 40,
64 and 40 grain-transfer events. After a further 120 braking ticks, two native
occupancy cells remain different from the settled starting surface: one
one-cell depression and one one-cell accumulation. The complete Sand count
remains 4,064. Most earlier displacements settle back; this is a **modest
persistent redistribution witness**, not evidence of a mature rut or soil
compaction model. The ballast case leaves four changed occupancy cells, with
two one-cell depressions and two one-cell accumulations.

The [source-specific numerical record](../../evidence/pixeltanks/genesis-terramechanics-loading-3cc2881.json)
contains configuration, loads, travel, phase results and timing distributions.
The same source's native job passes 4,328 release and 4,328 ASan/UBSan terrain
assertions, 192 core tests and 117 pure hydromechanics checks. Its 3,600-tick
native custody stress run retains exactly 3,000 grains while making 1,477
transfers.

The wider source4 Linux qualifier still fails a distant-machine support
assertion and the previous outrigger support-removal fixture. Those failures
are retained separately from the passing terrain results. The same two broader failures occur on hosted Windows. Sealing and independent
package extraction are skipped for this source, so the passing subsystem
measurements do not qualify an owner evaluator.

### Windows loading and persistent redistribution

[Windows job 142287826837](https://github.com/techrote/cybersand/actions/runs/46539914702/job/142287826837)
passes the same 81 loading assertions and 3,540 coupled ticks in 3.069707 seconds.
The tabulated masses, inertias, suspension loads, compression, forward travel,
grain-transfer counts and final two-cell redistribution match the Linux record
in this fixture. General cross-platform trajectory determinism is not claimed.
Windows semantic-step medians range from 0.730 to 0.873 ms for these individual
cases; Linux medians range from 0.954 to 1.233 ms. These hosted workloads exclude
rendered frame-rate qualification.

The [Linux source archive](https://github.com/techrote/cybersand/actions/runs/46539914702/artifacts/15437168412)
has SHA-256
`61e7dc4850668ba0a05368a2df7a33affb94b1c1c0bcde187b7d0b1b730be603`.
The [Windows source archive](https://github.com/techrote/cybersand/actions/runs/46539914702/artifacts/15437791702)
has SHA-256
`4e91fc97dc7092cf5fb6ae4de2c60c2e9abbea7acfe487481fcc670c7fdc5651`.
Neither source archive is a sealed, independently extracted owner evaluator.

## Sustained four-machine material and custody workload

[Source 547930a](https://github.com/techrote/cybersand/commit/547930a08182243fb66dfdd9daf76551ec786a68)
executes the corrected [longrun witness](../../godot/tests/pixeltanks/test_longrun.gd)
through the actual production runtime. The
[Linux job](https://github.com/techrote/cybersand/actions/runs/46549185983/job/142310580098)
passes all **400 assertions** over **18,240 native/Rapier ticks** in **65.173610
seconds**. The run comprises 240 warmup ticks and 18,000 controlled ticks,
equivalent to 304 seconds of simulated time, on a 1024-wide by 512-high World.
It retains two articulated excavators, MAMMOTH and TERRAFORMER throughout.

| Observation | Executed result |
| --- | ---: |
| Actual collect events | 196 cells |
| Actual release events | 196 cells |
| Conservative push/rut transfer events | 5,187 cells |
| World plus all cargo banks | Exactly 7,058 Sand cells |
| Periodic checkpoints / full-canvas material scans | 31 / 33 |
| Owned physical body count | 15, then 16 after one deliberate payload release |
| Owned joints | 15 throughout |
| Maximum runtime / material history | 600 / 240 entries |
| Measured step p50 / p95 / p99 | 3.358 / 3.712 / 3.938 ms |

These are transfer events, not a count of unique grains. Material scans occur
at bounded checkpoints, not every tick. Selection rotates across all four
machines; parked and offscreen parts remain physically active. The workload
includes driving, ballast, one physical payload release, Pump, Unweight,
powered bucket motions, collection, release and conservative displacement.

At native tick 9,240 the witness saves and reopens the World. All 3,814,692 CYPS
bytes and the cargo tuples match, all 16 previous physical parts retire, the
complete fleet is reconstructed once, and operation continues to the final
tick. This run's 600-tick checkpoints occur after dumping, so the cargo is empty
at the midpoint; the separate loaded-fleet witness establishes continuation of
two nonempty buckets. Final teardown also retires every physical part.

Godot's tracked static allocations rise from 35,805,576 to 38,976,496 bytes.
That 3,170,920-byte increase includes telemetry and this test's accumulated,
bounded report data. It is not a measurement of complete native allocations,
process RSS or GPU memory, and no arbitrary memory or performance pass threshold
is used. Rendering is excluded from this workload.

The first longrun fixture, on source 438711b, correctly failed both physical
effect gates despite completing all 18,240 ticks. Its unsupported seed clouds
fell below the cutting mouths before selection, and the parked blade moved
away from its isolated seed. The correction authors actual native support
shelves and retained Sand banks before establishing the fixed conservation
ledger, places TERRAFORMER on the existing granular bed, and selects it first.
It does not reseed during the run, inject cargo or weaken either effect gate.
The equipment lane separately checked that the shelves clear the bucket and
outrigger colliders.

The [complete source-pinned record](../../evidence/pixeltanks/genesis-longrun-547930a.json)
retains every checkpoint, pose, cargo ledger and continuation receipt.
The broader source7 Linux qualifier still fails two newly added worker-reopen
hash comparisons: the live hash includes transient occupancy, while CYPS
intentionally does not. Same-phase one/four-worker initial and final hashes,
chassis positions and worker-budget admission pass. That comparison error
does not change the passing longrun evidence or qualify the complete evaluator.
Owner physical Windows evaluation remains required.

### Windows sustained material and custody execution

[Windows job 142318798553](https://github.com/techrote/cybersand/actions/runs/46549185983/job/142318798553)
also passes all 400 longrun assertions and 18,240 actual ticks, in 59.032670
seconds. It records 200 collect events, 200 releases and 3,884 conservative
relocations while preserving exactly 7,051 Sand cells. All 31 checkpoints,
15-to-16 body ownership, 15 joints, bounded histories, exact midpoint CYPS and
cargo tuples, and teardown pass. Its step p50/p95/p99 is
3.060/3.289/3.520 ms.

The fixtures are authored at actual evolved tool poses before the conservation
baseline. Those poses can differ across platforms, so initial counts and
transfer totals differ. Each platform retains its own exact ledger; general
cross-platform trajectory determinism is not claimed.

Windows tracked static allocations rise from 35,919,916 to 39,091,660 bytes.
The external observer identifies the actual engine child and reads its
operating-system peak working set as 231,239,680 bytes. Its separately sampled
aggregate peak is 182,611,968 bytes; sampled aggregates can miss brief peaks,
and shared pages can be counted twice. Neither statistic measures GPU memory.
These scopes remain explicit in the original evidence.

The [Windows source archive](https://github.com/techrote/cybersand/actions/runs/46549185983/artifacts/15441913608)
has SHA-256
`d470c2832d1bfe364b3801a26f72527855f201edd6f7b209d786ca506f4c6613`.
The same two worker-reopen hash-phase assertions fail outside the longrun,
so source7 sealing and independent extraction are skipped. Later corrected
qualification must establish the complete evaluator.


## Final source qualification 0d33fd5

The final native/material source checkpoint is
[0d33fd5cf9f9712f3e9b56de972a3df4680d7bb8](https://github.com/techrote/cybersand/commit/0d33fd5cf9f9712f3e9b56de972a3df4680d7bb8).
Its [native job](https://github.com/techrote/cybersand/actions/runs/46553340580/job/142324160122),
[Linux application job](https://github.com/techrote/cybersand/actions/runs/46553340580/job/142324160507)
and [Windows application/sealing job](https://github.com/techrote/cybersand/actions/runs/46553340580/job/142336135941)
all pass. The [final native/terrain record](../../evidence/pixeltanks/genesis-terrain-final-0d33fd5.json)
retains exact test blobs, checkpoint projections, complete worker rows, platform
measurements and artifact-container digests. Independent evaluator extraction
and owner physical acceptance remain separate programme gates.

The native campaign passes 4,328 terrain assertions in both release and
ASan/UBSan, 192 retained core tests, 117 pure hydro checks and 14,405,631
pressure-head checks. The observer, nine-Powder tuple, paired drainage and
3,600-tick conservative stress witnesses pass unchanged. Both application
platforms pass 123 native-binding checks, 74 loaded-fleet custody checks,
81 loading/repeated-traverse checks and 44 material/population checks.

### Sustained shared-world result

| Measurement | Linux | Windows |
| --- | ---: | ---: |
| Assertions / actual ticks | 400 / 18,240 | 400 / 18,240 |
| Controlled ticks after warmup | 18,000 | 18,000 |
| Collected / released transfer events | 196 / 196 | 200 / 200 |
| Conservative relocation events | 5,187 | 3,884 |
| Exact World-plus-bank Sand count | 7,058 | 7,051 |
| Wall seconds | 83.882521 | 58.568547 |
| Step p50 / p95 / p99, ms | 4.316 / 4.889 / 5.674 | 3.038 / 3.260 / 3.426 |
| Godot tracked-static increase, bytes | 3,170,920 | 3,171,744 |

Each platform retains its own exact ledger at all 31 checkpoints, with 33 full
material scans across the entire run. Body ownership changes from 15 to 16 only
for the deliberate independent payload; joints remain 15. Runtime history stays
at or below 600 entries and material history at or below 240. Midpoint save/reopen
preserves all 3,814,692 native bytes, cargo tuples, request identity and tick 9,240,
retires the old 16 physical owners, and continues the same workload.

The scheduled dumps leave cargo empty at these checkpoints and at the midpoint.
Nonempty custody continuation is separately established by the two-loaded-
excavator witness: Linux carries 52+50 Sand parcels and conserves 1,413 total;
Windows carries 53+21 and conserves 1,415. Both reconstruct 12 physical bodies,
release their own inventories and refuse replay or corrupted loaded mass.

These counts are transfer events, not unique grains. The different platform
fixture poses are retained rather than normalized. The native drainage witness
also retains 1,070,490 Current/FreeMass Water inventory units while downstream
inventory changes from zero behind the closed bank to 3,472 after excavation;
those units are not occupied-cell counts or SI volume.

The Linux longrun observer obtains a 275,017,728-byte direct-process RSS peak.
The Windows engine child's operating-system peak working set is 229,429,248
bytes; the independently sampled parent-plus-child peak is 206,757,888 bytes.
Godot static counters include telemetry and bounded test-report arrays and omit
some native allocations. Sampled process aggregates can miss brief peaks and
double-count shared pages; none measures GPU memory. The Linux broad-runtime
RSS is unavailable and remains null in the record.

### Worker equivalence and continuation

The corrected witness passes all 29 assertions on each platform, across 1,380
actual ticks. One and four native workers start and finish with equal live
physical hashes at matching coupling phases and with the same measured chassis
pose. Both preserve exactly 50,455,172 CYPS bytes, separate cargo and the selected
worker budget across fresh-owner reopen, then advance another 30 actual ticks.

| Hosted platform | Native p50, 1 / 4 workers (ms) | Complete step p50, 1 / 4 workers (ms) | Measured steps/s, 1 / 4 workers |
| --- | --- | --- | --- |
| Linux | 13.668256 / 8.538754 | 15.008 / 10.005 | 65.3788 / 96.3066 |
| Windows | 7.9924 / 4.8517 | 8.894 / 5.821 | 109.3716 / 165.5688 |

The paired trials have identical initial native state and input, 56 active
blocks, 31,978 scanned cells and 56 scheduler jobs. Four workers execute four
parallel phases; one executes none. These are hosted comparisons, not target-
hardware predictions or rendered FPS. One worker remains the default.

Source7's two failing reopen comparisons tested different authority phases.
The full live hash contains transient body occupancy, which CYPS deliberately
does not serialize. Source8 compares complete CYPS/cargo bytes for continuation
and retains the full live hashes for the same-phase worker comparison. No
native physical law or serialized cell field was removed from qualification.

### Principal canvases

Both platforms complete 7,440 actual coupled ticks in each principal canvas:
180 settling ticks, 7,200 uninterrupted driven ticks and 60 after full reopen.
A distant MAMMOTH remains physically active and supported for all 60 measured
tail ticks in both geometries. The far-edge crop, collider bound, exact canvas
extent and both machine owners survive complete saved-world reconstruction.

| Canvas, width × height | Linux initial-drive step p50 (ms) | Windows initial-drive step p50 (ms) | Complete continuation envelope (bytes) |
| --- | ---: | ---: | ---: |
| 8192 × 1024 | 15.706 | 9.332 | 51,249,188 |
| 4096 × 2048 | 1.802 | 1.337 | 50,462,756 |

Each timing column covers the original 2,400 driven-step interval; the evidence
also retains the later 4,800-step distribution. The ordinary SCOUT reaches about
x=1,480 in Traverse and x=979 in Ascent, then makes negligible progress over the
last 600 driven ticks. Complete routes remain unqualified.

These principal-world tests establish full saved-world reconstruction and
continued operation. The worker witness additionally establishes exact full
CYPS byte equality for the horizontal eight-million-position canvas. The
principal Ascent test does not separately count every material species or
assert a full byte comparison, and this record does not claim that stronger
check.

### Retained interpretation

The final checkpoint confirms useful material-dependent mobility, conserved
machinery custody, bounded multi-machine operation and native worker equivalence.
The earlier loading result remains informative: Unweight reduces support and
traction on the matched level Sand bed, while most redistributed grains settle
again. Four repeated passes leave two changed cells after braking, including
one one-cell depression and one one-cell accumulation. Neither that evidence
nor the sustained blade transfers establish calibrated compaction or sinkage.
Hard-surface spring recovery uses the explicit granular-bearing discriminator.

The remaining force-limited cutting, cohesive soil, reciprocal fluid momentum,
full-route and owner-hardware work remains described above. Draft/HOLD and
physical owner evaluation are unchanged.
