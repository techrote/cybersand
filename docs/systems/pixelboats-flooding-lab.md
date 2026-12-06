---
title: Pixelboats compartments, environments and Physics Lab
status: Current
document-kind: reference
scope: Native compartment ownership and transfer, bounded internal fluid approximation, scene recipes and experimental scheduler
canonical-for: [pixelboats-compartments, pixelboats-environments, pixelboats-physics-lab]
last-reviewed: 2026-12-06
related-documents: [pixelboats.md, pixelboats-large-worlds.md, ../operations/pixelboats-evaluation.md, rigid-body-hydromechanics.md]
---

# Pixelboats compartments, environments and Physics Lab

**Implemented candidate / Draft/HOLD.** Native authority is implemented by
`native/include/cybersand/pixelboat_compartments.hpp` and
`godot/native_extension/pixelboat_flooding.inc`. The scene and laboratory adapters
are `pixelboats_scenes.gd` and `pixelboats_lab.gd`; the mechanical consumer is
`pixelboat_runtime.gd`. Source behavior and source-matched runtime results are
separate claims.

## Ownership and forces

Each hull carries two finite vessel-local Water grids, each 14 columns × 6 rows.
The entire 168-cell compartment representation fits within local x = -14..14
and y = -3..3, including the smallest configured hull. Renaissance-004 uses these
same two reservoirs as the fore/aft flood and Water-ballast tanks; it creates no
additional tank volume. A breach therefore compromises the corresponding ballast
space too. At density 0.02 their combined full Water mass is 3.36. It stores native integer
Water quantities; it is not a damage counter or an independent decorative fluid.

An inlet removes quantity from a real external Water cell before assigning the
same quantity to a compartment. Bilge discharge adds quantity to a valid external
Empty or Water cell before removing the same amount from the compartment.
Blocked or refused transfers leave ownership unchanged. The conservation
quantity is external World Water plus all compartment Water. Native external-edit
accounting records the exchange boundary; the compartment receipt records
cumulative ingress and discharge. No sample reads hidden water under a body mask.

Two independently selectable external ports (bits 0–1) permit asymmetric flooding.
Experimental #940 adds bit 2 (value 4), the internal equalization manifold.
When open, this actuated plumbing transfers integer quantity from the more
filled compartment toward equal inventory at up to 12 full cells per physical
second (quantized, at most one full cell per semantic step). Both local grids
are staged together before commit. The external World, ingress/discharge
ledgers and total owned mass are unchanged. Closing the manifold isolates the
compartments again. This is not passive pressure equilibrium, damage-linked
permeation, or resolved slosh. Existing masks 0–3 and the saved grid schema
retain their behavior. Older runtimes refuse the new bit.

Total configured
ingress is split equally between ports. One open port therefore receives half the
configured maximum rate. Actual flow is limited by local Water, compartment room
and accumulated bounded per-tick credit. Intake and discharge inspect at most
3 × 3 cells per port; no search scales with world area. Bilge pickup represents
distributed installed plumbing. An outlet blocked by a foreign material or body
cannot delete Water. The solver-specific transfer boundary now supports Wave,
Current, PressureFlow and Inertial Water. PressureFlow withdrawal includes real
overfill and preserves the surviving flow; discharge uses visible receiving
capacity and quantity-weighted horizontal outlet flow. It cannot manufacture
compressed capacity in a full deep cell. A submerged PF bilge can consequently
remain blocked until receiving volume becomes available. CP07 additionally
admits the qualified PressureFlow B2 bulk representation: occupancy is visible
state divided by 255, while custody includes authoritative PF overfill. Its
horizontal retained flow uses the PF scale of 1024 per native step, and its
downward carrier uses the B2 scale of 16 per native step. Velocity observations
are bounded to two horizontal and six downward cells per native step.
Withdrawal consumes overfill first and preserves the surviving carrier. Deposit
uses only visible free capacity; its zero incoming vertical carrier mixes by
quantity with integer flooring, with less than 1/16 cell per native step of
explicit quantization damping. Full receiving cells still block discharge.
This isolated B2 admission does not enable B1, inertia, pour, or approximate gas
paths. Native CYPS8/hash8 persistence covers the B2 owner. Explicit maritime
PressureFlow and B2 starts now use the separate
`pixelboats-pressure-voyage-v1` contract, with native capsule schema 2, C1024 gas
capacity and exact host-mask/body-roster restoration. Independent processes
retain the same custody and continue the actual coupled voyage. Wave retains
capsule schema 1, its existing
voyage envelope and the historical v1 migration. Current and Inertial application
voyages remain unadmitted, and sustained PF deep-ballast recovery is not claimed.
The [Water adapter reference](pixelboats-water-adapters.md#solver-specific-voyages)
defines the solver-specific boundary and qualification evidence.

Water mass is density times quantity divided by native quantity per full cell.
The adapter recomputes absolute mass, local center of mass and inertia, including
the unit-cell self moment. The ordinary rigid-body system applies that complete
mass receipt; it must not add the same water repeatedly. The unchanged hull
silhouette supplies displacement while the owned Water increases actual mass.
The legacy Ctrl Pump and Space Unweight manoeuvres remain effective-weight
forces, mechanically separate from ballast and flooding. The F9 bilge and new
Water-ballast controls transfer real Water and alter inertial mass. Authored
solid ballast is separately identified as solid loading; the Water tanks never
substitute a gravity multiplier for mass.

Hydrostatic redistribution sorts each 84-cell compartment by gravitational
potential and moves at most two full-cell volumes per semantic tick. It
conserves integer quantity and permits trim-dependent free-surface center-of-mass
changes. Renaissance-003 bypasses redistribution for exactly empty and saturated
compartments and computes each cell potential once per nontrivial relaxation.
This changes neither the sort order nor the movement budget, state schema,
compartment dimensions, or external transfer law. A frozen reference witness
compares every integer cell across 36,000 relaxation ticks and 12,000 exchange
ledgers, retaining the original 78,020 checks. It does not model resolved internal fluid velocity, slosh momentum,
temperature, solutes or pressure. Native Wave retained flux supplies an explicitly
estimated inlet velocity; skipped observations cannot recover an exact historic
velocity field. Momentum accounting must use cumulative transfer deltas, including
simultaneous equal ingress and discharge, rather than only net final mass.

## Damage, ballast and depth control

Renaissance-004 adds an explicit version-2 marine configuration. Each compartment
has a persistent breach severity and a hull-local opening. Its external head is
measured through contiguous real Water above that opening, with a 16-cell
ceiling. Each observed positive occupied fraction contributes to that head;
a partially filled cell does not terminate the column when actual Water
continues above it. Empty, zero wet occupancy, a mask, a solid or an unavailable
coordinate still ends the observation. A blocked exact aperture closes both
passive flow directions: unknown exterior pressure cannot become an air drain
through adjacent receiving cells. A dry opening cannot draw Water from a
different wet part of the hull.
The internal head comes from the actual occupied reservoir cells projected along
gravity. The signed head difference drives a bounded square-root conductance:
maximum 32 full cells/second per fully damaged opening. Flow reverses when
internal head exceeds external head, provided actual receiving capacity exists.
This is a finite orifice approximation, without trapped-air pressure or resolved
interior velocity.

Authored scenarios may supply bounded `initial_breach_a_x/y` and
`initial_breach_b_x/y` coordinates in the existing boat profile. They initialize
the same persistent v2 hull-local openings; they neither seed Water nor change
the saved reservoir format. Missing fields keep the existing opening defaults.
Both the authoring values and evolved live openings survive voyage capture and
independent-process reopening. The Reef casualty uses a fore-plate opening
clear of its carried anchor, actual solid ballast and its original negatively
buoyant salvage object. The 1024×512 Main witness qualifies actual breach
filling, seabed contact, F9 repair and bilge-driven refloating over unchanged
1,200-tick phases, with the same eleven bodies and exact all-owner Water.
The large continuous Reef route has its own independent qualification.

When enabled, damage consumes completed Rapier contact impulses from other bodies
or terrain. Own carried equipment contacts are excluded. An impulse above
32 times current hull mass increments the struck compartment severity by at most
0.35 per completed step. The contact point and normal are transformed into hull
coordinates; an exterior check against the actual compound rectangle union
prevents an internal shape seam from becoming an invented opening. The pinned
Rapier backend returns a world normal despite the API name. The oblique-wall
witness checks the actual backend. This is seal damage: the collider does not
fracture, and bilge recovery does not repair a breach.

`tank_fill` selects a finite fraction of the shared 168-cell capacity; `tank_trim`
distributes that requested total between the two reservoirs without changing its
total. `tank_rate` bounds one shared actuator budget. The pump first transfers
existing inventory directly between the two real reservoirs. Only the net
difference between requested and current total can require exterior intake or
discharge. Re-trimming therefore works even with full PF cells around both
exterior outlets. The two external branches share the remaining budget in
proportion to their inventory error; one side does not arbitrarily fill first.
Zero pump rate stops and clears outstanding demand credit. Emergency blow selects a 64-cell/second
installed discharge path; it retains every quantity whose outlet is blocked.
The explicit equalisation manifold remains independent. A damaged tank can keep
admitting Water while its pump runs, with both directions booked.

Depth hold uses a target world Y, completed physical vertical velocity and an
estimate of neutral inventory from actual attached collision area, dry mass and
solid ballast. A bounded proportional/integral/velocity governor changes only the
metered `tank_fill` demand. It never changes pose, velocity, gravity or supplies a
separate depth force. Its integral is clamped to [-1,1], stops winding up against
saturated demand, resets when target or depth mode changes, and is retained in a
marine voyage. Impossible neutral loading saturates normally; finite tank
capacity, exterior Water, damage, loading and pump rate still determine motion.
The depth target refers to hull origin, not a pressure-derived seabed clearance.

The optional `level_trim` boat switch operates the same internal pump from actual
pitch and angular velocity. Its bounded demand is
`tank_trim = clamp(-1.5*sin(pitch) - 0.8*pitch_rate, -1, 1)`; no pitch torque,
pose adjustment, extra Water or additional tank capacity is supplied. Depth and
trim share one metered pumping budget. The setting is explicit in the Flooding
tab and saved boat parameters; an absent field retains manual behavior in old
profiles and voyages. Disabling it leaves the requested manual tank trim in
control. Bilge and emergency emptying override the governor. Empty or saturated
tanks, damage, an open equalizer or excessive loading can defeat the requested
attitude. Powered internal transfers are an installed actuator; hydraulic motor
efficiency and a finite onboard energy store are not modeled.

The Trench's authored solid loading is selected from actual displacement, dry
mass and available Water capacity. Its initial rail position balances the
fully submerged static longitudinal moments within the real rail length.
This calculation alone does not guarantee level stability: retained actual-engine
trials found that partly filled tanks shift their center of mass and can settle
near -0.71 radians, progressing to -1.03 radians under propulsion. Those adverse
trials motivate controllable internal trim machinery rather than an automatic
righting force. Capsized behavior remains a result of actual ballast, Water,
hull geometry, available pump authority and player control.

The sustained-navigation witness uses a finite deep basin. Early Survey runs
completed powered travel, ascent and emergency recovery but failed the unchanged
minimum hull-immersion requirement above 0.9. Their minima of 0.7061, 0.8714 and
0.8798, full raw runs, source/runtime hashes and exact surrounding Water samples
are retained in the
[local machinery audit](../audits/pixelboats-maritime-004/marine-machinery-local.json).
The final observed-enclosure correction includes the actual same-owner bow roof
as a geometric boundary without reading masked cells as Water. The original
Survey then passed all 6,506 checks on cumulative native source `56bc3a1a2`:
217.89 cells of powered travel in 20 seconds, minimum immersion 0.9665, maximum
pitch 0.1204 radians, controlled ascent and emergency recovery with empty tanks.
The tank settings, throttle, durations and acceptance thresholds are unchanged.

The earlier envelope-only trial also completed for the Tug with every physical
bound passing: 317.28 cells in 20 powered seconds, minimum immersion 0.9158, world Y
153.66–157.28, maximum pitch 0.4012 radians, then controlled ascent and emergency
surfacing with empty tanks. It uses 3.5778 solid ballast mass at trim -0.5332,
the actual geometry-derived Trench loading. The combined two-vessel run has
13,010 checks and retains the Survey's single failure; it is not reported as a
passing whole population. The Tug result qualifies the machinery subsystem,
while traversal of the authored Trench remains a separate scenario witness.

The explicit `test_pixelboats_trench_navigation.gd` selector subsequently passed
all 6,506 unchanged checks on cumulative native source `56bc3a1a2` (SHA-256
`3f475ef1d5f5e61a9774adb9247cc066da471919aae0b96e1f4725c0eba7f04d`).
That selected local diagnostic run traversed 315.91 cells, retained minimum
immersion 0.9572 and maximum pitch 0.4413 radians, ascended to a settled mean
world Y of 112.69 for target 120, and completed emergency surfacing with zero
owned Water. It changes only the vessel selector; the original Survey fixture,
both-vessel option, durations, force paths and physical thresholds remain intact.

Actual Main/Workbench Coastal Trench trials also passed on this runtime. The
authored 1024-by-512 World contains the Tug and two original cargo bodies. F9
tank controls drive 1,800 physical ticks of descent, ordinary W/Shift controls
drive 1,200 ticks of underwater travel, then 1,800 ascent ticks and 900 emergency
recovery ticks complete the voyage. The initial runs traversed 159.73 cells with
minimum powered immersion 0.9821, retained all seven original bodies and exactly
41,633,340 Water quanta, and emptied the tanks. This demonstrates that measured
authored reach; a full traversal of the largest Trench canvas remains separate.

These ordinary UI runs exposed an unrelated precision defect: applying depth
fields also rounded untouched ballast and trim to displayed control steps. The
raw results retain that actual loading. Lab Apply now sends changed controls
while preserving untouched exact runtime values, including geometry-derived
ballast, trim, shaft rating and live tank demands; the first explicit marine
enable still sends its complete version-2 configuration. The authored witness
checks exact loading before and after both F9 depth edits. Its corrected run
passes 5,734 checks with unchanged ballast 3.5778003, trim -0.5331677 and shaft
rating 19,200. It travels 174.25 cells with minimum powered immersion 0.9827,
holds the ascent target 317 at mean Y 317.41, and recovers with zero tank Water.
Both native and physical phase clocks retain exactly 1,800/1,200/1,800/900 ticks;
all seven body identities and 41,633,340 Water quanta remain exact.

## Contracts

The per-hull native input is:

```text
pixelboat_flood = {
  version: 1,
  valve_mask: 0..7,
  bilge: boolean,
  ingress_per_second: 0..32 full cells / physical second,
  bilge_per_second: 0..64 full cells / physical second
}
```

The marine input has `version: 2`, retains those four controls, and adds exactly
these thirteen fields. Both schemas are validated before any owner mutation.

| Field | Admitted value | Mechanical role |
| --- | --- | --- |
| `breach_a`, `breach_b` | 0..1 | Persistent seal loss for each compartment |
| `breach_a_x`, `breach_a_y`, `breach_b_x`, `breach_b_y` | -64..64 | Actual hull-local exterior opening |
| `tank_fill` | -1 or 0..1 | Dormant control, or requested total Water fraction |
| `tank_trim` | -1..1 | Requested fore/aft inventory distribution |
| `tank_rate` | 0..64 cells/second | Finite Water actuator rate |
| `emergency_blow` | Boolean | Override normal tank demand with discharge |
| `damage_enabled` | Boolean | Admit completed-contact seal damage |
| `depth_hold` | Boolean | Run the physical tank-demand governor |
| `depth_target` | 0..16384 | Target hull-origin world Y |

Depth fields are validated at the native boundary; the runtime owns the depth
governor and submits its resulting Water demand. Authored options may select
`initial_breach_a`, `initial_breach_b`, `initial_tank_fill` and
`initial_tank_trim`. These specify reproducible start configuration. They do not
prefill reservoirs: the first live ticks must withdraw actual exterior Water.
Existing default definitions remain unchanged until marine controls are selected.

The owner must advertise dynamic_mass and hydromechanics. Local COM is transmitted
as hydromechanical_com_offset. Density remains the existing hydromechanical density.
The same semantic tick cannot transfer twice. Getters do not advance transfer.

The flooding receipt exposes generation, revision, instance_id, mass,
center_of_mass_local, inertia, quantity, capacity, quantity_per_cell,
compartment_quantities, occupancy, compartment_columns, compartment_rows,
grid_origin, valve_mask, bilge, configured rates, dry_intakes, blocked_outlets,
last_ingress, last_discharge, cumulative_ingress, cumulative_discharge,
ingress_total, discharge_total, water_density, incoming_velocity,
incoming_velocity_estimated and transfer_cells_per_second. The total aliases
exist for the mechanical mass-transfer consumer. Occupancy is a normalized
visualization; exact persistence uses the integer cells field instead.
Marine observations add breach severities, requested/actual fill, trim, actuator
rate and emergency state. Local flow sampling is solver-specific: Wave provides
retained horizontal face-flux estimates, PressureFlow uses its finite flow
sidecar, and unavailable velocity components remain explicitly unobserved.

`transfer_ledger` identifies valve intake, ballast intake/discharge, bilge,
emergency discharge, breach ingress/discharge, internal trim transfer and the
equalisation manifold. External mechanism sums must exactly match cumulative
ingress/discharge; neither internal circuit enters those sums. Restoring an old
checkpoint preserves its historical totals in explicit legacy fields instead
of inventing a retrospective split. The shared fractional `tank_credit` and
all per-mechanism counts survive the same prepared native save boundary.

## Persistence and lifecycle

External native state and internal reservoir grids must be captured at the same
paused owner boundary. Restoring a reservoir snapshot over unrelated external
water would duplicate or remove total water and is not an admitted user action.
Prepared restore validates every row and stages all owners before World adoption.
It rejects missing, duplicate or mismatched owners, invalid quantities and
non-finite credits. It recomputes mass, center of mass and inertia from the exact
cells and immutable admitted Water density, then checks the saved loading fields
against those independent values. Only a fresh dry owner roster accepts a
snapshot. Checkpoint host installation adopts the restored native completed tick;
the ordinary strict one-tick boundary guard remains in force after Play.

A preserve-world actor deletion or vessel replacement must refuse while that actor
owns internal water, until it has been pumped into the world. Full world reset
explicitly resets both external and internal state. The rebuilt integration must
qualify this guard across every roster-replacement path. Held Pump, Unweight and
Brace and held reel are transient input, not persisted vessel state.

The version axes are distinct. Native exact-grid checkpoints retain their
version-1 envelope and add signed fractional `breach_credit`; an old checkpoint
without that field initializes it to zero. A legacy runtime state retains its
five-field version-1 dictionary. A marine runtime state uses version 2 and adds
the bounded `depth_integral` needed for controller continuation. Restoring an old
runtime state initializes that bias to zero. New outer voyages use
`pixelboats-voyage-v2`; the explicit historical Wave migration preserves the old
hydrodynamic model and exact external World and internal integer-cell state. Different solver
formats remain refused until independently qualified.

The session owns each tow manager. Saved lines retain target instance/part,
actual local fittings, finite length, actuator work and break state. Restore
resolves endpoints against the fresh roster, verifies authored fitting positions,
and creates no replacement body. Epoch, rig identity and body identity fence
every subsequent force application. The held reel always restores neutral.
The line joins existing hull or released payload bodies with equal-and-opposite
finite forces and corresponding moments; neither attachment nor restoration
changes a body pose. Cable terrain wrapping is not modeled.

For close cargo lifting, approach with the bow toward the object so the nearest
real fitting is the bow attachment. The completed tow view identifies the
selected source fitting. A short stern cable can pull a barrel directly across
the stern propeller foot: actual wetness then falls to zero and throttle cannot
produce thrust. Pay out or release and recast from a clear bow approach instead
of assuming a propulsion fault. Keep the propeller and the load's route clear,
and lift cargo above the receiving cradle's rim before attempting transport or
unloading. These clearances are physical; no attachment or delivery script
moves the cargo into place.

For a harbour rescue, the authored Archipelago supplies the original breached
Survey vessel and a separate cargo body. A Tug can approach it, cast with T,
adjust clearance with Z/Y and tow back with reverse thrust, Brace and independent
pitch controls. Selecting the casualty opens its own Flooding tab: seal repair
changes the actual breach state, and the bilge returns its existing Water to
accepting exterior cells. A cable can remain attached during this work; changing
selection neutralizes held helm and reel controls. The rescue witness uses this
ordinary path, returns the casualty more than 120 cells into the start harbour,
then runs 1,200 actual recovery ticks under the rough-inlet driver. It verifies
the original eleven bodies and the sum of all vessel reservoirs plus exterior
Water, including spray custody. No position, velocity or successful arrival is
assigned by the scenario.

## Environments

Existing historical scene dimensions remain available. Modern recipes accept any
shared admitted extent and default Long Coast to width 8192, height 1024.
Long Coast contains ten named reaches: Start Harbour, Calm Reach, Needle Channel,
Shoal Bank, Outer Sound, Skerry Passage, Rough Reach, Old Waterworks, Stone Narrows
and Far Harbour. Depth changes, docks, submerged obstacles, a finite elevated
reservoir and overhead structures are real authored materials. The sea is native
Water. A finite reservoir can spill; no hidden painting replenishes it.

Mechanical Basin, Wave Laboratory, Constraint Laboratory, Flooding Laboratory and
Channel Run use the same setup, material editing, solver and actor contracts.
The native wave driver remains bounded to 16 × 128 faces independent of canvas
size. The authored route's continuous surface band is tested as geometry; that
is distinct from physical end-to-end traversal qualification.

## Experiments and instrumentation

The laboratory scheduler issues ordinary input and bounded parameter commands on
real physics ticks. Eleven presets cover equilibrium, Pump oscillation, Unweight
re-entry, anchored thrust, overload, ballast redistribution, payload release,
drogue stability, progressive flooding, recovery and compound excitation.
Reset equipment and the experiment before comparisons; toggles intentionally
operate on the same actual runtime equipment as normal play.
Flooding and recovery presets select 0.5 ballast explicitly. Their help asks for
the Flooding Test Vessel when sinking is desired, because maximum displacement
can support a fully flooded lighter configuration.

The history ring holds at most 900 observations. An active experiment records
one observation at each completed physical step through the ordinary shared
Workbench owner, using actual PhysicsServer pose and motion plus the accepted
native receipt. Panel refresh does not set the scientific sampling cadence.
The record includes external, internally owned and combined Water quantities;
the original CSV prefix is retained. is_running() avoids copying history in
the physics loop. snapshot() provides chronological copied data for the UI.
Missing native timing, load or force measurements remain absent.
Buoyancy force derived from native impulse divided by physical delta is labeled
an estimate. Export writes an explicit per-session CSV; no background persistent
logging occurs.

## Qualification and recovery provenance

The first executor implementation's isolated compartment core passed 66,015
assertions, including 12,600 tilted relaxation ticks and 10,000 transfer cycles.
The first scene/lab contract run exercised 33,522 assertions but exposed 84
catalog admission failures due to the new multipart boat conflicting with the
historical single-part equipment contract. That defect was assigned to mechanics.
Neither finding by itself qualifies freely moving flooding vessels or Windows.

The execution environment then became unavailable. This cloud recovery was
reconstructed against immutable predecessor
99a28299703b94bb4403b27c2cfcd88852e134f1 from retained contracts and source.
It is not represented as byte-identical to the lost uncommitted implementation.
All recovered blobs require fresh build, parser, conservation, compound mechanics
and packaging qualification before acceptance.

Executable witnesses are supplied:

- native/tests/test_pixelboat_compartments.cpp: finite capacity, independent
  rectangle inertia, asymmetric COM, 12,600 redistribution ticks, 10,000
  conservative transfer cycles and malformed numerical inputs.
- godot/tests/test_pixelboats_flooding.gd: actual native closed-pool quantity,
  asymmetric and full flooding, exact bilge recovery, dry intake and rejected
  malformed configuration. The prescribed fixed hull is deliberately not
  reported as a freely moving Rapier experiment.
- godot/tests/test_pixelboats_renaissance_contracts.gd: all scene/canvas recipes,
  bounded driver regions, historic dimensions, authored route geometry, complete
  input schedules, duplicate-tick behavior and bounded explicit telemetry export.
- godot/tests/test_pixelboats_flooding_workbench.gd: ordinary Workbench, actual
  freely moving Rapier mass, asymmetric ingress under anchored Pump, Unweight,
  wet-owner replacement refusal and bilge recovery.
- godot/tests/test_pixelboats_large_world.gd: actual piloting and far-edge
  painting in the principal world, with semantic ticks and region crossings.
- godot/tests/test_pixelboats_voyage.gd: actual wet vessel save, separate-process
  reopen, exact compartment comparison, apparatus topology, refusal of an
  inconsistent saved loading row and continued ticks. Qualification runs creator
  and reopener sequentially, retains their original logs and saved bytes, and
  verifies file hashes, source/runtime identity and process-lifetime nonces.
- godot/tests/test_pixelboats_marine_flooding.gd: prescribed native Wave and PF
  tanks, fill/trim targets, signed damage flow, emergency discharge, finite
  receiving capacity and exact external-plus-internal Water accounting.
- godot/tests/test_pixelboats_marine_operations.gd: actual maritime-model Rapier
  depth hold, descent/ascent/emergency recovery, rough-water damage and bilge,
  and oblique contact-created seal damage. Retained failing runs exposed a
  duplicate empirical Water support force; their thresholds are not reduced to
  turn that defect into an accepted sinking demonstration.
- godot/tests/test_pixelboats_towing.gd: actual session-owned controls, isolated
  momentum residuals, finite winch work, Water-coupled towing, genuine foreign
  payload salvage, breakaway, nearest real deck fittings and generation fences.
- godot/tests/test_pixelboats_marine_voyage.gd: two ordinary Main/Workbench
  processes retain ten real bodies, exact native World and internal cells,
  breaches, active ballast and finite trim controllers, pump credit, per-mechanism
  custody and an attached tow. The ordinary Flooding tab controls the optional
  trim governor. Reopening neutralizes held reel, retains actual local cable
  fittings while paused and continues pulling the same unpowered casualty.
- godot/tests/test_pixelboats_harbour_rescue.gd: continuous authored Archipelago
  rescue with the rough-inlet driver, ordinary T/Z/Y and helm keys, original
  casualty identity, F9 repair/bilge controls, 1,200 recovery ticks and exact
  exterior-plus-all-reservoir Water at observed native completions. It reports
  native and coupled clocks independently; a headless run has no rendered FPS.

Renaissance-004 source and local diagnostic results must be distinguished from
the pinned hosted campaigns. The fixed-hull marine Water test first passed 19,360
checks across Wave and PF; production towing first passed 44 checks; the full
two-vessel voyage passed 34 creator and 51 independent reopener checks. These
counts identify populations, not owner-platform or cross-platform acceptance.
The finite shared pump and mechanism ledger extend the fixed-hull population to
24,896 checks. A local cumulative CP08-native run passed the optional trim-mode
voyage at 37 creator and 56 independent reopener checks, retained exact native
bytes, compartment cells and machinery state, and continued towing the original
casualty for 38.80 cells. The final selected source must rerun these populations
with source-matched pinned runtimes. Historical populations and adverse logs
remain retained.

Long submerged operation exposed float rotation-basis drift in the pinned
Rapier transform. Previously the packet used that basis for proxy centers but
published only its angle; native reconstruction eventually disagreed beyond its
unchanged tolerance. The bridge now admits only the existing bounded rigid-basis
contract, then uses one angle-and-origin transform for copied COM, proxies,
display and response history. It never changes the PhysicsServer transform or
momentum and still rejects scale, shear, reflections and nonfinite transforms.
The targeted pose-publication fixture retains the original mismatch refusal and
completed 3,780 actual steps, with exact Water custody, in a local diagnostic
CP07-native run: 3,800 checks passed. Observed basis error reached 8.23e-6 and
the old mixed-basis packet would have refused 489 frames. This is a publication
representation correction, not a relaxed physical or native admission limit.

Physical Windows quality, freely moving compound stress, save/reopen, sustained
large-world traversal and a packaged evaluator remain independent integration
gates. Keep Draft/HOLD until the required evidence exists and the owner evaluates
the candidate.
