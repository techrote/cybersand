---
title: Experimental Workbench Water exchange
status: Current
document-kind: reference
scope: Bounded live native/particle quantity custody and nominal volume calibration
canonical-for: [workbench-hybrid-water-contract]
last-reviewed: 2026-12-04
related-documents: [workbench-salva.md, workbench-salva-mechanics.md, ../operations/workbench-salva-evaluation.md]
---

# Experimental Workbench Water exchange

This opt-in contract transfers mass8 FreeMass Water between the actual native
Workbench World and a homogeneous Salva population in its existing adopted
Rapier space. It is separate from externally painted particle Water. The same
native worker and main-thread mechanical owner continue ordinary advancement;
the transfer controller has no timer, physics loop or private World.

The implementation is experimental. Exact transfer accounting and nominal
volume matching are the admitted scientific scope. Physical mass, momentum,
temperature, chemistry, pressure and energy continuity are not qualified.

## Selected source and volume calibration

The selected addon source is
[`172c66f5a88bf1164c2b8cf2d775ed889edefd75`](https://github.com/appsinacup/godot-rapier-physics/tree/172c66f5a88bf1164c2b8cf2d775ed889edefd75).
The runtime selection remains addon 0.35.2, Rapier2D 0.35.1 and Salva2D 0.10.0;
this contract does not migrate the backend.

The authenticated source chain is `src/rapier_wrapper/convert.rs`,
`src/rapier_wrapper/fluid.rs`, `src/rapier_wrapper/physics_world.rs`,
`src/fluids/fluid_impl.rs`, and `src/servers/rapier_project_settings.rs`.
Godot coordinates and velocities pass directly to the corresponding Rapier and
Salva vector components. The 2D `length_unit` setting defaults to 100 and enters
Rapier integration tolerances; these conversion functions do not divide input
coordinates or radius by 100. The pipeline captures the particle radius when
its World is created. Changing a later Fluid2D inspector radius does not retune
that pipeline. Workbench explicitly creates the adopted opt-in World at radius
4, while its native cell pitch remains one coordinate unit.

[Salva2D 0.10.0 Fluid](https://docs.rs/crate/salva2d/0.10.0/source/src/object/fluid.rs)
defines the default 2D particle volume as `radius * radius * (4.0 * 0.8)` and
particle mass as represented volume times reference density. Therefore the
nominal native quantity per particle is

```text
particle_quantity = (16 / 5) × (radius / cell_pitch)² × native_full_cell_quantity
                  = (16 / 5) × 4² × 255
                  = 13,056 native quanta
```

One particle represents 51.2 full native cells at this radius. This is an exact
integer accounting lattice. The C++ calibration helper reduces rational
factors before multiplication, detects overflow, and returns an explicit
numerator/denominator. The initial application adapter refuses a non-integral
quantity lattice instead of silently rounding or discarding a residual. At
Genesis's radius 6 and cell pitch 3, this formula gives 3,264 quanta; its 4,080
convention was not a volume calibration and is not reused. The selected
single-precision solver rounds its volume calculation; exact integer native
accounting is not a claim of bitwise equality to floating-point solver volume.

These are API coordinate units and native quantity units, not an asserted SI
mass measurement. The native material mass law has not been calibrated to the
Salva density parameter. The selected addon also defaults
`physics/rapier/fluid/fluid_boundary_coefficient` to `0.00001`, scaling reaction
transmitted to mechanical boundaries. That setting is preserved. Matching
nominal volumes does not establish equal physical mass or momentum transfer.

## Ownership and transaction boundaries

`HybridWaterExchange` is an opt-in sidecar allocated only when requested. It
does not enlarge the eight-byte persistent native cell or change an accepted
save schema, material identity or native liquid law. The native ledger records
the existing external-edit boundary; this additional journal identifies which
quantity crossed into particle ownership rather than being externally painted.

At every healthy completed transaction frontier:

```text
native_debited − native_credited = particle_quantity + escrow_quantity
pending_retirement_quantity ≤ particle_quantity
```

The native worker executes one copied semantic command at a time. Requests are
fenced by Workbench generation, native instance identity, native generation,
transaction sequence, and the actual completed native tick selected at worker
execution. RefCounted ObjectIDs are opaque 64-bit identities; their high bit is
preserved through Godot's signed integer Variant. A negative signed transport
value is not a stale identity.

Native-to-particle transfer validates a bounded source region, material,
available quantity, body occupancy and supported policy. It debits exact Water
into journal escrow before requesting any particles. Salva admission is
all-or-none for this population. Actual detached count and completed-step
receipts move admitted quantity from escrow to particle ownership. A definite
admission refusal refunds only checked native capacity; ambiguous backend
mutation holds ownership for corrective engineering.

Particle-to-native transfer first checks destination capacity and reserves the
quantity against the exclusively owned population. Native simulation may
continue. The controller selects current particle indices at the actual
retirement submission frontier and locks population mutations for that batch;
it never treats an index as a persistent particle identity. Submitted deletion
does not authorize native credit. The ordinary mechanical owner must complete
an interval and observe the expected count decrement before quantity moves
from particle ownership into retired escrow. Deposition rechecks current
native capacity and excludes foreign materials and body occupancy. Capacity
lost to intervening terrain edits retains exact escrow, including partial
deposits, until explicit recovery succeeds.

The first application contract allows one transaction and at most 64 transferred
particles. Source and destination regions each contain at most 4,096 cells.
Existing external authoring retains its independently bounded population and
ledger. Empty clean journals may rebind a successor generation; a journal with
owned quantity, pending retirement or an ambiguous failure cannot be reused.

## Workbench lifecycle and recovery

The host joins both fluid populations before and after the same authoritative
mechanical interval. The bridge subdivides live fluid intervals as configured
by the qualified mechanical service, while preserving the full simulated
interval. The controller itself never advances a second physics route.

Ordinary authoring and native liquid selections retain their existing default
behavior. Unsupported hybrid native policies refuse binding before any debit;
PressureFlow, Wave Flow, whole-cell Water and Ballistic Water remain available
as ordinary native configurations. They are not silently normalized for transfer.

While transferred particles, escrow or a pending operation exist, ordinary
native saves and World replacement are refused with a useful explanation.
Return particles to valid native capacity, complete their retirement using Play
or Step, and retry retained escrow before replacing the World. A whole unsaved
Workbench shutdown retires both populations with a retained lifecycle receipt;
it is not a save or an assertion that quantity was returned to native cells.

Fixed authored inlets and return regions relocate quantity. Inlet velocity is
an explicit authoring choice, not recovered native momentum; native return
does not retain particle velocity. Relocation can change gravitational
potential energy. These limitations prevent a physical momentum or energy
conservation claim even when the exact quantity journal balances.

## Qualification boundaries

`native/tests/test_hybrid_water_exchange.cpp` exercises the actual native World,
including native ticks, exact debit/admission/retirement accounting, stale or
replayed tokens, occupied destinations, partial deposition, recovery, and
unsupported policies. It does not instantiate the particle backend.

`godot/tests/test_workbench_hybrid_water.gd` exercises the actual Workbench,
selected native extension, ordinary simulation controls, shared-space Salva,
and mutable native terrain through copied application API actions. Its receipt
retains native ticks, actual mechanical time, every important transaction
frontier, runtime hash, failures and qualification scope. This application
fixture complements routed graphical owner-action tests; neither a headless
run nor hosted Windows execution is physical owner acceptance.

Native or backend exceptions and uncertain partial mutation are HOLD results.
They must not be described as balanced conservation or successful recovery.
Adaptive regions, multi-material exchange, pressure transfer, meaningful
hybrid persistence, calibrated physical mass and momentum remain unsupported.

The retained local application qualification and adverse evidence are in
[the live exchange register](../qualification/salva-workbench/hybrid/README.md).
