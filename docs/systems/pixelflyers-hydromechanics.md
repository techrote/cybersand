---
title: PixelFlyers native Water coupling
status: Current
document-kind: contract
scope: Opt-in bounded aircraft hydromechanics, actual Water ownership and qualification limits
canonical-for: [pixelflyers-hydromechanics]
last-reviewed: 2026-12-01
related-documents: [pixelflyers.md, ../operations/pixelflyers-programme.md]
---

# PixelFlyers air–Water coupling

**Status:** opt-in implementation and diagnostic qualification candidate; Draft/HOLD pending owner Windows evaluation. This is a displaced-solid-volume and wet-surface approximation. It does not model trapped air, flooding, a pressure field, or real aircraft damage.

## Source and ownership

The pure force core in `native/include/cybersand/hydromechanics.hpp` and the read-only native adapter in `godot/native_extension/workbench_hydromechanics.inc` were selectively reviewed and ported from the Pixelboats companion commit `59913b22bfd2bd653718c95fc203d3cb18967d03`. Boat controls, boat UI, Water drivers and wave-generation hooks were not imported. The initial native port is commit `6aa0e3d8e4787a6924067dd9af0f7f8e838348a0`.

The existing Workbench owner still owns the physical body, the prepared World owns cellular Water, and the native aircraft structure owns the exact local material grid. The adapter reads the current admitted rectangle union, actual mass, centre of mass, inertia and velocity. Removed float material therefore changes the volume that can displace Water. No aircraft integrity percentage enters the calculation.

The catalogue's optional `hydromechanics` record is accepted only for the `floatplane` geometry. Its three required finite numbers are `density` (0.002–0.08), `drag` (0–4) and `slam` (0–4). PELICAN opts in; other aircraft retain the existing Water response. The Workbench bridge publishes this record and a COM-relative `hydromechanical_probe` with the immutable prepared owner. Changing these fields requires a fresh prepared owner rather than an unannounced live configuration change.

## Force and material semantics

For each midpoint of the actual nonoverlapping solid rectangle union, the hydrostatic impulse is upward with magnitude `density × wet area × fluid gravity × physical dt`. Each contribution also produces torque about the actual COM. Fluid density remains distinct from aircraft mass. Adding ballast changes acceleration and equilibrium immersion without multiplying buoyancy. Pump and Unweight modify the aircraft's effective load through the existing flight-force compensation; they do not change Water gravity.

Local wetness comes from actual unmasked Water beside each row of the complete compound silhouette. Exterior left and right gauges interpolate across the shape, then between cell-centred rows. This is a bounded reconstruction of displaced Water, not a dense pressure solve. Hard terrain, foreign masks and out-of-world gauges are dry/unknown. Hidden or unresolved Water retained under the body mask is never used as an extra authoritative fluid field. Empty spaces between aircraft pieces are not added to displaced volume.

The adapter samples volume on a grid no coarser than two cells per axis and samples exposed rectangle faces at similar spacing. Shared internal rectangle seams are excluded from surface resistance. Native admission already limits the complete compound envelope to 128 by 128 cells; even its rotated diagonal and sampling border fit the adapter's 192-row limit. Material aircraft additionally retain their existing 128-rectangle admission and bounded geometry sweep contract.

Surface resistance uses local relative velocity, including angular velocity about the actual COM. It includes normal drag, a stronger downward-facing entry term, and smaller tangential skin resistance. The result is limited against the body's generalized kinetic energy in the sampled mean-flow frame and a separate reported numerical impulse capacity. No upright orientation or zero velocity is imposed.

The native body receipt already includes this hydro impulse and torque in `row.impulse` and `row.torque`. Apply that row **once** through the existing Workbench bridge. The nested `row.hydromechanics` dictionary is copied instrumentation, not a second actuation command. The legacy constant Water boundary push is disabled for an opted-in owner to avoid duplicate buoyancy. Existing bounded ejection/contact and spray momentum bookkeeping remains in the ordinary cellular coupling path.

The adapter does not create, delete, move or debit Water. Existing material displacement and contact protocols continue to own those actions. It does not add a reciprocal hydrodynamic momentum field to CurrentWater. Consequently, exact Water quantity conservation and exact fluid/body momentum conservation are different claims; only the former is asserted by the current integrated basin witness.

## Instrumentation and approximation limits

The copied receipt reports total hydro impulse/torque, buoyancy and resistance components, immersed solid area, total solid area, wet surface extent, sampled mean flow, numerical capacity scales, and actual quadrature counts. The compatible `propulsor_wetness` field samples a small actual-Water neighbourhood; for aircraft it is informational and does not gate air propulsion.

CurrentWater has no persistent velocity field, so the adapter uses zero background fluid velocity. When an existing World uses inertial Water, the adapter reads its retained velocity. Existing wave face flux can supply a bounded horizontal flow approximation. Neither path creates a second velocity state. Only exercised Water modes may be described as qualified.

Aerodynamic forces are presently independent of wet fraction. The isolated Water tests explicitly set effective air density to zero to measure the hydromechanical contribution. They do not establish a fully coupled aerodynamic/fluid interface or a conventional seaplane takeoff envelope. Material removal remains in the native transfer outbox until the existing delivery protocol settles it; the water test does not silently discard those parcels.

## Qualification entry points

`native/tests/pixelflyers/test_hydromechanics.cpp` retains the companion's analytic force cases and adds ballast, exact float-volume loss, timestep scaling, nonfinite configuration rejection, and 2,000 randomized distributed resistance cases. It checks generalized kinetic energy, both force and torque capacity, and finite copied telemetry.

`godot/tests/pixelflyers/test_aircraft_hydromechanics.gd` uses the actual AircraftRig, native material geometry, native cellular Water and Rapier in a 512 by 256 basin. It compares the absent-config legacy response with the opted-in response and exercises dry motion, float removal, ballast, full immersion, Unweight, and an entry/exit sequence driven through bounded ordinary aircraft controls. It records Water quantity before and after, semantic tick counts, physical motion, hydro receipts and measured readback duration. A native artifact hash is checked at both ends of the run.

Evidence belongs under `docs/research/pixelflyers/evidence/flight/`. Linux diagnostic builds explicitly record any compiler drift from the pinned release toolchain. They do not substitute for an exact packaged Windows run or the required owner physical evaluation.
