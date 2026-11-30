---
title: PixelFlyers material logistics and experimental environments
status: Current
document-kind: contract
scope: Draft AEROGENESIS material inventory, worker-owned transfer, sparse native environments and bounded Flight Lab apparatus
canonical-for: [pixelflyers-material-inventory, pixelflyers-environment-recipes, pixelflyers-experiment-inputs]
last-reviewed: 2026-11-30
related-documents: [physical-free-flight.md, physical-flight-lab.md, ../reference/invariants.md]
---

# PixelFlyers material logistics and experimental environments

This is an experimental **Draft/HOLD** implementation in
`integration/pixelflyers-aerogenesis-001`. Source capabilities, native apparatus
qualification, integrated Workbench qualification and owner Windows evaluation
remain distinct. Existing material laws and native World ownership are unchanged.

## Material ownership and transfer

`godot/scripts/pixelflyers/payload.gd` owns one bounded compartment of whole
material cells. Configuration specifies material, capacity, initial stock,
authored mass per cell and local centre. Initial supported materials are Sand,
Water, Stone, Dust, Seed, Salt, Coal and Rust. Mass scale is an explicit game
parameter, not a measured SI density.

The ledger is `stock = supplied + collected - released`. Initial stock and
explicit depot/laboratory provisioning increase `supplied`. Collection increases
`collected` only after native removal succeeds. Release debits stock only after a
previously Empty, unmasked destination contains the requested native material.
Blocked, duplicate, out-of-canvas and over-budget destinations leave cargo aboard.
Native edits remain booked by the native World quantity ledger. No ordinary
step silently refills a depleted compartment.

Water uses the native policy's full-cell quantity. Collection refuses partial or
overfilled Water and leaves its exact quantity intact. Local
`inspect_pressure_cell` reads avoid full-world hashing per transferred cell.
Released cells begin at rest. Internal liquid momentum, pressure, temperature
and arbitrary nondefault material-state continuation are not preserved or
claimed. Unsupported classes need a preservation contract before admission.

The compartment contributes mass at its local centre, plus the sum of unit-cell
intrinsic moments. The body owner combines those with structural/ballast
properties. `mass_at_body_origin` includes the parallel-axis term. An empty
compartment contributes zero mass/inertia. An impossible readback or quarantined
World sets `halt_required`; an ambiguous failed write is not reported as success.

## Worker and lifecycle contract

`payload_owner.gd` resides exclusively in the ordinary simulation worker.
Copied `pixelflyers` entries accompany the body sample used for native occupancy:

| Field | Meaning |
|---|---|
| `instance_id`, `generation` | Authored actor identity and current physical epoch |
| `payload` | Initial configuration, or full persisted inventory ledger |
| `operation` | Empty, `release`, `collect`, or explicit `provision` |
| `outlet` | Sampled world-space point for release/collection |
| `count` | One through eight cells per aircraft request |
| `debris` | Optional eight immutable `{serial,material,point}` structure parcels |
| `contacts` | Optional eight copied exterior-cell probes `{cell,point,target,revision}` |

Membership, session, epoch and sample serial checks refuse retired owners and
duplicate/stale requests. Limits are 64 compartments and 64 attempted transfers
per sample, shared by payload and debris. Unprocessed cargo/structure parcels
remain in their source owner. The emission mutex covers native writes, readback
and accounting. Pause/focus and actor lease cancellation fence held transfers.
A pending transfer prevents the interstitial coupling-only path from skipping
its material turn. Ordinary non-PixelFlyers samples produce no new material edits.

Both normal and coupling-only snapshots copy `pixelflyers_payload` into
`lab_context`. Main reads only those values for mass/instrumentation; no mutable
compartment or World crosses ownership. Retained-world graph reconstruction
must carry the latest full payload snapshot. Replaying initial stock would
refill cargo and is forbidden. Snapshot/restore validates the ledger before
replacing live state. Held inputs and runtime object identities are not saved.

Structural debris is settlement of immutable native outbox parcels and may
finish while paused. Worker receipts include `debris_accepted` serials. Duplicate
retries receive the same acknowledgement without another World write, using a
bounded 8,192-entry per-aircraft history. Main must acknowledge those serials in
the native structure outbox **before** replacing the physical session or saving
its continuation. Only still-pending serials may be acknowledged. Source outbox
ownership persists until that receipt. Blocked old body masks prevent transfer;
the edited collider/mask must be installed before expecting its removed cells
to leave the aircraft. The final root transaction owns this ordering.

Native structural containment uses flood connectivity from actual local empty
cells to the exterior. A breached cargo region releases one whole cell per fresh
running sample, including when its aircraft is unselected and has no pilot.
The ordinary worker transfer/readback ledger remains authoritative. A blocked
outlet retains the material aboard; pause stops leakage. This is a bounded
inventory leak, not internal fluid slosh or a pressure-driven orifice model.

## Environmental material contact

Native structure caches its exterior material faces by geometry revision. Main
transforms at most eight copied probes per aircraft; the World owner reads only
those positions. Sampling runs at most once per fifteen fresh body samples and
at most 64 probes across the sample. This read budget is separate from the
64-cell payload/debris transfer budget. No dense world scan is introduced.

The receipt includes actual `environment_material`, target local `cell`, target
material, `structure_revision`, body `sample`, native `world_cell` and a
reproducible probability roll. `contacts_scanned` and `contacts_sample` acknowledge
every attempted probe, including Empty cells. Main advances its face cursor only
after that acknowledgement. A global-budget deferral does not advance the actor's
cooldown, and skipped publications retain the last scan receipt. These rules
avoid starving later aircraft or repeatedly visiting one aliased subset of faces.

The optional `environment_damage` setting allows the main owner to preview only
existing native pair reactions whose environmental source remains unchanged.
Fresh target material and structure revision are rechecked at the acknowledged
pause boundary before local geometry is modified. A reaction that would consume
or transform its environmental source is refused until an atomic two-owner
reaction contract exists. This is bounded material-contact coupling; aircraft
temperature fields and full thermodynamic continuation are not implemented.

ICARUS explicitly contains a fictional GypsumBoard wing specimen (native material
107). With environmental reactions enabled, an observed Fire contact may convert
those occupied cells to Dust under the existing native pair rule. The result
changes native geometry, aerodynamic availability and mechanical mass; Dust stays
in the structure outbox until accepted into the World. This is a fictional
material experiment. Wood ignition requires a different local-state mechanism
and is not claimed by this contact adapter.

## Sparse native environments

`environments.gd` returns native rectangle recipes and small landmark lists.
Eight exact canvases run from 512 high × 512 wide to 2048 high × 8192 wide.
Source values are **width, height**; UI labels explicitly say high and wide.
Recipe construction alone does not qualify runtime creation/render/traversal.

| Environment | Native material and exploration content |
|---|---|
| SKYLINE | Airfield, industrial stacks, smoke, reservoirs, stepped mountain, authored thermal, finite vapour and remote station |
| STRATOS | Valley, ridges, vertically separated platforms, water, vapour and altitude/shear field |
| VELOCITY RANGE | Long corridor, actual terrain towers, twelve gates and turnaround landmark |
| TEMPEST | Finite Steam/Smoke/Dust, Water rain, basin, mountain and analytic turbulent wind |
| AEROLAB | Structure-observation volume, water basin, deposition tray and Wood/Fire fixture |
| ARCHIPELAGO | Three Water basins, island landing areas, collection harbour and crosswind |
| RELAY | Water/Sand depots, deposition pit, landing terrain and cellular woodland Fire |

Clouds/rain are finite native materials governed by existing solver motion,
reactions and lifetime. Analytic fields affect aircraft; they are not a
thermodynamic weather-fluid solver and do not claim to advect native Smoke.
Recipes respect the 32,768-rectangle budget. They create no dense atmospheric
velocity grid or full-resolution per-frame world overview.

## Flight Lab apparatus and observations

`lab_experiments.gd` provides sixteen input presets using the production flight
helper's exact control schema. It owns no alternate integrator. Initial pose and
velocity belong to reset construction; timed forces remain the live runtime's
responsibility. Timed material/structure events require the actual runtime's
handler. An unhandled event is not an implemented or qualified experiment.

The optional recorder retains at most 1,024 copied chronological observations,
refuses stale/duplicate/nonfinite motion and records only supplied finite metrics.
Acceleration requires consecutive semantic samples. Render FPS and semantic
steps per wall-clock second are separate. Missing counts, memory and timings
stay absent. Explicit JSON export is capped at 4 MiB; no continuous disk log is
created automatically.

The integrated `flight_lab_panel.gd` Window exposes the same Workbench operations,
ten aircraft, eight canvases, seven environments and sixteen input presets. It
shows supplied force vectors, local geometry, material accounting, actual
containment state and sparse landmark navigation. It does not invent unavailable
contact-force, memory, collider-cost or atmosphere-fluid measurements. Wind or
density adjustment preserves existing regional fields; staging a weather preset
explicitly replaces the field configuration. The recorder derives its interval
from completed simulation time and starts a new segment after owner reconstruction.

## Qualification and limits

The native suite covers Current/Wave transfer, real body masks, partial-Water
refusal, mass reduction, JSON continuation, retained inventory, worker duplicate/
stale/cancel behavior, native structure-outbox transfer and retry deduplication.
Finite aircraft Water delivered beside native Fire produces Smoke/Steam through
ordinary chemistry; the untreated control retains Fire over the same steps.
This is material-mediated suppression, not a scripted fire-state toggle.

All seven environment recipes validate at eight sizes: 56 recipe-admission cases,
separate from principal-world runtime evidence. Lab apparatus tests use the
production flight helper for input admission and validate bounded logs; they do
not qualify Rapier trajectories. Dated evidence and source/runtime identities
live in `docs/research/pixelflyers/evidence/environment/`.

The actual main-scene harness separately exercises launch routing, force-driven
motion, worker payload receipts, retained mass edits, native structural edits,
fragment creation, material snapshot save/reopen and teardown. Its conservation
checks request immutable full native material copies through the worker mailbox;
they compare World plus aircraft-local structure, pending parcels and cargo before
and after paused edits. They never inspect the live mutable World on main.

Large-world trajectory and environmental failure results must be read from their
dated evidence records; a fixture or interface alone is not a passed witness.
Windows physical operation and the final packaged evaluator remain root/owner
qualification gates. Logistics itself does not implement automatic scooping,
internal slosh, live pressure transfer, tethering or an unlimited emitter. Optional
PELICAN hydromechanics is owned by the separate native coupling implementation.
