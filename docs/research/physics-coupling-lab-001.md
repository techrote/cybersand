---
title: Physics Coupling Lab 001 — experiments and synthesis handoff
status: Current
document-kind: research
scope: Isolated native coupling experiments, evidence and limits; no production architecture selection
canonical-for: [physics-coupling-lab-001]
last-reviewed: 2026-12-01
related-documents: [../architecture/rigid-body-and-cellular-coupling.md, ../architecture/data-ownership-and-lifetimes.md, ../reference/status-and-roadmap.md]
---

# PHYSICS-COUPLING-LAB-001

**Research / Draft-HOLD.** [Laboratory PR #826](https://github.com/techrote/cybersand/pull/826)
hands empirical requirements to
[RAPIER-RENAISSANCE-SYNTHESIS-001 / #825](https://github.com/techrote/cybersand/pull/825).
The [experiments](../../native/experiments/physics_coupling_lab/) execute native
`World` with neutral body proxies. **No Rapier runtime executes.** Integration,
force laws and thermal coefficients are declared laboratory models; these results
qualify neither the production bridge nor vehicle features, application playfeel
or Windows physics.

## What the physics coupling laboratory established

Bounded local observations can drive useful support, immersion, heat, attachment
and material-transfer experiments. Their successful interface carries evidence
quality and accounting alongside the value: a support fraction without coverage,
a fluid fraction without an exterior-surface premise, or damage without an
acknowledged transfer is insufficient. Native `World` retains cellular storage and
mutation authority; the external body owner retains coherent transforms and motion.
The [World interface](../../native/include/cybersand/world.hpp),
[contract experiments](../../native/experiments/physics_coupling_lab/contract_main.cpp)
and lane sources below establish these requirements.

| Minimum values crossing the boundary | Experimental reason |
| --- | --- |
| Session/world epoch; body identity/generation; geometry revision; sample/native tick | Seven stale-token dimensions and duplicate consumption are rejected; shape changes retire attachments. |
| Prior/current transforms, envelope and unwrapped angular travel or a caller bound | Equal endpoint angles can hide a full turn; endpoint occupancy misses crossings. |
| COM, linear/angular velocity, point velocity, declared mass/inertia, elapsed interval | Drag, attachment torque and debris inherit `v + omega × offset`; force integration must respect cadence. |
| Stored material, quantity, state and temperature; declared density/heat capacity | Masks change visible reads; Water quantity differs from geometric occupancy; deposited thermal energy must match native readback. |
| Local support distance/width/packing; exterior surface/normal, immersion and validity domain; optional explicit current | Packing is not an anchored load path; two columns do not establish hydraulic connectivity. |
| Wrench, application point/torque, raw/admitted/discarded response and residuals | Centroid-only drag loses rotation; impulse caps and environment reactions require explicit accounting. |
| Covered region/paths, probe/read/write budgets, freshness, incomplete/refused outcome | Sparse negatives and exhausted capacity cannot mean Empty or successful displacement. |
| Exclusive transfer receipt: payload, lineage, owners, transform/motion, pending/rejected quantity | Quantity survives promotion, damage and release; unavailable destinations retain ownership. |

These are the smallest demonstrated value requirements, not a proposed production
ABI. Existing [coupling](../architecture/rigid-body-and-cellular-coupling.md) and
[ownership](../architecture/data-ownership-and-lifetimes.md) contracts retain authority.

## Ground contact and fast motion

The [granular specimens](../../native/experiments/physics_coupling_lab/GRANULAR.md)
query native packing while excluding the body's own transient mask. Entering sand
moved **32/32 cells**, using 722 destination tests and 400 path reads, with unchanged
payload inventory. A buried body with one admitted source moved zero, retained one
unresolved encounter and deferred 63 sources. Excavation removed 528 explicitly
accounted cells and changed support fraction from one to zero on the next query.

**Point-only support failed:** sampling `floor(bottom)` missed the immediately
external row during subcell motion. After 180 ticks the body reached y=65.8901,
against nominal surface pose y=46. Adding a narrow external contact band under
the same force law ended at y=47.8848, with **0.01508-cell last-60-tick range**,
32 relocations and no quantity loss. That range includes settling drift. The
deliberately overloaded heavy proxy exceeded the support cap: 650 cumulative
relocations and 523 unresolved encounters over 78 ticks, then a finite-window
stop before unmodeled hard-floor contact. This demonstrates deformation and
capacity reporting, not calibrated tank traction.

Eight sparse probes missed a narrow pillar that 64 probes detected. A packed
floating island initially returned 16 hits, then zero at that height after 12
native ticks. Packing needs fresh local witnesses, not an assumed ground connection.

The [motion controls](../../native/experiments/physics_coupling_lab/contract_main.cpp)
found zero endpoint hits versus ten swept hits through a thin wall: five probes,
48 intervals, 245 reads. A 96-cell crossing required four substeps. Sparse paths
still missed an obstacle between them; a bounded 1,024-read local packet found
one candidate, without claiming contact resolution. A full turn produced zero
hits from shortest-arc endpoints versus two with explicit angular travel.
These are sampling controls, not continuous collision detection qualification.

The connected crash specimen moves a 32-member Wood aggregate at 1,440 cells/s
for one 1/30-second interval. Endpoint occupancy misses the actual SteelPlate
obstacle; 49 sweep samples cover 224 cells and find four hard contacts. That
contact drives a declared finite impulse/damage law, releasing eight native
debris cells and retaining one 24-member child. All source identities and payloads
remain represented once. No-contact and insufficient-budget controls cause no
breakup. Requested arrest impulse is −46,080; only −5,120 is admitted and −40,960
remains explicitly unapplied. Fixed-wall reaction, dissipation, retained motion
and discarded debris motion close the accounting ledgers exactly. The child
still moves at 1,280 cells/s: this one-interval specimen does not qualify exact
time of impact, complete arrest or subsequent collision stability.

## Water, drag and finite containers

The [fluid specimens](../../native/experiments/physics_coupling_lab/fluids/README.md)
separate stored quantity, occupied volume and immersed envelope. Relocating **80
full Water cells / 20,400 units**, followed by 24 native ticks, left zero interior
overlap while the exterior-surface candidate still measured **80 cells of immersed
area**. Quantity residual was zero. `liquid_mass` already returns zero beneath a
body mask: interior occupancy is therefore rejected as buoyancy evidence.

Two exterior columns and clipped rectangular subareas worked within an explicit
vented, connected, column-supported fixture. Missing dry boundaries, fragmented
or blocked columns, excessive slope and exhausted reads are refusals. Overfill
never multiplies geometric volume. Current is prescribed explicitly.

Centroid-only drag gave **zero rotational torque** for a symmetric submerged
spinning rectangle. Four and sixteen sites underestimated the analytic linear-drag
moment by **25% and 6.25%**, with no additional native surface reads. A clamp on
the summed wrench passed 50 combined-motion energy controls. Buoyancy reaction is
booked against a prescribed environment reservoir, not native Water momentum.

At 60/30/15/7.5 Hz coupling, the prescribed-plane reference float settled to y=32;
tail ranges were below 1e-12 cells. Increasing ballast mass from 64 to 112 settled
near y=35. These are reference-integrator results, not a dynamically coupled
native free surface. A Current/FreeMass container accepted and released exactly
**600 units**, balancing native ExternalEdit accounting; internal momentum,
sloshing and changing COM remain unmodeled.

## Heat, reactions and cellular megaflora

The [reactive specimens](../../native/experiments/physics_coupling_lab/reactive/README.md)
settled a capacity-32 body from temperature 200 to **800**, exchanging with 16
finite cells initially at 2000, with **zero energy residual**. Ignition and
weakening are declared proxies. Monotonic heating was rejected: an intermediate
cooling step reached 15.1875 native units. A fresh Fire ID alone supplied no numeric
heat; retained native contact independently ignited/transformed two of 16 Wood
sites over 1,024 ticks, while fleeting contact transformed zero after 256 ticks.

Corrosion spent 240 Acid strength and transferred ten of twenty body units into
native debris, preserving material and thermal accounting. Deposition reported
uninstalled momentum **(20,40)** and maximum raster displacement **sqrt(2) cells**.
An attachment returned equal/opposite impulse accounting and tore one cell;
generation, shape or cell-witness changes invalidated its anchor. Forty-eight
growth-budget units created 48 cells around a 15×9 obstacle. Eight masked crush
writes deferred; after occupancy removal, a three-write budget converted three
and deferred five. Unacknowledged writes beneath masks were an actual failed
approach, corrected by acknowledged mutation.

Megaflora uses the same cellular interface, without plant entities:

| Future workload | Exercised primitive and remaining limit |
| --- | --- |
| Trunks obstructing bodies; roots entering terrain | Local occupancy/support and 20-cell root routing; structural load paths remain unqualified. |
| Branches breaking; vines or adhesive growth tearing | Sparse anchors, wrench, orphan/tear outcomes and debris ownership; branch topology is absent. |
| Heavy bodies crushing foliage; growth around wreckage | Bounded acknowledged conversions, finite growth and regrowth into vacated occupancy. |
| Fire through growth; MorphGel-like repair | Native ignition witness and finite Feed/opposing-anchor proxy; no imported Renaissance kernel or biological claim. |

[Material Renaissance source evidence](../../native/experiments/physics_coupling_lab/reactive/README.md#source-evidence)
motivates these controls; its physical evaluation does not qualify this laboratory.

## Representation transition and explicit losses

The [transition specimen](../../native/experiments/physics_coupling_lab/GRANULAR.md#one-time-representation-transition)
executes **32 native cells → 32-member coherent aggregate → 8 debris + 24-member
child → 32 native cells**. One owner, material/state/temperature, provenance,
transformed positions and point velocities are checked. Child identity/generation
changes and recomputed COM prevent stale reuse. Occupied destinations,
noninjective rasterization and inadmissible child geometry refuse before writes.
A 45° four-member release collides at one raster destination; a tiny rotated
square covers no cell centres. Both are retained refusals.

Partial-release algebraic residuals were approximately **4.3e-14 linear momentum,
5.5e-12 angular momentum and 1.1e-13 kinetic energy**. Actual first-release losses
were **momentum (65.6, −24)** and **306.026666667 kinetic-energy units**: ordinary
native solids do not store rigid velocity. Near-zero ledger residuals therefore
do not establish physical conservation. Thermal payload is removed from the
vacated source rather than duplicated. General fracture connectivity, collider
rebuilding, allocation-failure atomicity and Rapier acknowledgement remain outside
this between-tick transaction; the [soliding contract](../architecture/soliding-lifecycle.md)
owns production requirements.

## Measured costs, budgets and qualification

The [hosted campaign](https://github.com/techrote/cybersand/actions/runs/46553804916)
passed optimized and ASan/UBSan modes on source
`f7edae56aafc2d4d7094738a46a1e80f3cbba7b9`. Each mode ran all four lanes in
three fresh processes: **47 contract / 762 granular / 13,049 fluid / 1,137
reactive checks per process**—14,995 per complete run and 89,970 across both
campaigns. All process exits were zero; semantic rows, including deterministic
benchmark work counters, matched within each mode. Thirteen receipt-acceptance
regression tests passed in each job. ASan/UBSan uses fail-fast, non-recovering
execution; it reported no sanitizer finding.

[Optimized receipt](physics-coupling-lab-001/evidence/optimized-receipt.json) and
[sanitized receipt](physics-coupling-lab-001/evidence/sanitized-receipt.json)
record unchanged inputs with shared digest
`16214ca87ad907281c8882d8822518e18822a07dd0344ce8a13a480b5194c6db`.
Later documentation and figure commits do not change these qualified inputs.
The [evidence manifest and original failures](physics-coupling-lab-001/evidence/README.md)
keep development results and interrupted attempts separate.

The following are ranges across the three optimized process medians on shared
GitHub-hosted Linux x86-64, four allocated CPUs, GCC 13.3, C++20 `-O2` and one
native worker. The host receipt reports architecture rather than a specific CPU
model; these are not target-machine or game frame budgets.

| Operation | Measured work | Median µs range | p95 µs range |
| --- | --- | ---: | ---: |
| Support, 16 probes | 48 packing calls | 3.231–3.256 | 3.286–3.293 |
| Support, 64 probes | 192 packing calls | 12.972–13.145 | 13.215–13.412 |
| 24-cell footprint sweep | 256 affected cells; 1,600 geometry tests | 7.518–7.574 | 7.607–7.624 |
| Conservative displacement | 32 relocations; 722 destination tests; 400 path reads | 15.097–15.193 | 16.035–16.359 |
| Five-probe sweep | 245 native reads/body | 11.888–11.969 | 12.178–12.361 |
| Fluid surface + four-site drag | 64 bodies; at most 80 reads/body | 110.460–111.658 | 117.215–117.502 |
| Fluid surface + sixteen-site drag | Same 64-body native sampling | 205.277–206.205 | 212.841–220.014 |
| Heat capture/validate/apply | 64 bodies × 16 probes/writes | 85.491–86.375 | 91.770–95.641 |
| Attachment validation/wrench | 64 bodies × eight links; zero cell writes | 31.121–32.315 | 32.762–34.225 |

Support excludes masks; footprint costs cover planning; displacement includes
native relocation/wake work. All exclude setup, rendering and rigid solving;
native ticks are excluded except separately reported trajectory counters.
Individual crash timings remain single observations, not a latency distribution.

[Recorded specimen sheet](physics-coupling-lab-001/evidence/specimens.png)
([SVG](physics-coupling-lab-001/evidence/specimens.svg)) uses the optimized
campaign's first run. Its [metadata](physics-coupling-lab-001/evidence/specimens.metadata.json)
binds the receipt, renderer, selected rows and image hashes; it adds no rendered
application or Rapier qualification.

Hard limits reject work before false success: footprint 4,096 output/16,384
scratch cells and 64 intervals; support 128 probes; normal displacement 64 sources
and eight-cell cardinal search; fluid 128 reads and eight polygon vertices;
reactive 32 contacts, eight attachments, eight releases/operation and 64 pending
parcels/body; growth four reads/two writes. Contract paths cap 64 probes,
64 intervals and 4,096 reads. Neither pixel colliders nor whole-world copying
was needed. More probes cannot repair invalid surface premises or global
connectivity assumptions.

The [runner](../../native/experiments/physics_coupling_lab/run.py) preserves exact
inputs, compiler/binary hashes, raw output and failure status. Replay retains
deterministic benchmark work/results and excludes only declared timing fields.
Interrupted and failed attempts remain in the evidence ledger. The original
failed granular receipt is retained byte-for-byte; the lost local sanitizer
compile receipt is represented only by previously captured metadata and diagnostics.

```sh
python3 native/experiments/physics_coupling_lab/test_runner.py
python3 native/experiments/physics_coupling_lab/run.py --out /tmp/coupling-evidence --repeat 3 --trace
python3 native/experiments/physics_coupling_lab/run.py --out /tmp/coupling-sanitized --sanitize --repeat 3
```

Use fresh output directories. Sanitizer success and same-host repetition do not
establish cross-platform determinism or physical acceptance. Synthesis should
select production representations and cadence only after admitting these explicit
coverage, quantity, loss and refusal requirements.
