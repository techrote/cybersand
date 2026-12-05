---
title: Pixelboats compartments, environments and Physics Lab
status: Current
document-kind: reference
scope: Native compartment ownership and transfer, bounded internal fluid approximation, scene recipes and experimental scheduler
canonical-for: [pixelboats-compartments, pixelboats-environments, pixelboats-physics-lab]
last-reviewed: 2026-11-30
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
and y = -3..3, including the smallest configured hull. It stores native integer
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
cannot delete water. Pressure Flow is not supported by this compartment adapter;
the Pixelboats selectable solvers are Wave, Current and Inertial Water.

Water mass is density times quantity divided by native quantity per full cell.
The adapter recomputes absolute mass, local center of mass and inertia, including
the unit-cell self moment. The ordinary rigid-body system applies that complete
mass receipt; it must not add the same water repeatedly. The unchanged hull
silhouette supplies displacement while the owned Water increases actual mass.
Pump and Unweight remain effective-weight forces, mechanically separate from
ballast and flooding.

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
Brace are transient input, not persisted vessel state.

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

The history ring holds at most 900 observations. is_running() avoids copying
history in the physics loop. snapshot() provides chronological copied data for
the UI. Missing native timing, load or force measurements remain absent.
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

Physical Windows quality, freely moving compound stress, save/reopen, sustained
large-world traversal and a packaged evaluator remain independent integration
gates. Keep Draft/HOLD until the required evidence exists and the owner evaluates
the candidate.
