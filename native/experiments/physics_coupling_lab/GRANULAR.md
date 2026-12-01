# Granular matter, solid transitions and neutral ground proxies

**PHYSICS-COUPLING-LAB-001 · Research/Draft-HOLD · 1 December 2026.**

This executable uses the real native `World` for packing, Sand transport,
temperature/state storage, occupancy, relocation and ticks. Its moving rectangle
uses a small declared scalar host integrator. It does **not** execute Rapier,
qualify a production coupling law, implement a tank or change the application.
The integration decision belongs to RAPIER-RENAISSANCE-SYNTHESIS-001.

## Reproduce and interpret the receipt

From the repository root:

```sh
python3 native/experiments/physics_coupling_lab/run.py \
  --lanes granular --repeat 2 --out /tmp/coupling-granular-new
```

The output directory must be new. The runner records compiler flags, native and
experiment input hashes, executable hash, raw JSONL, timings and same-host
semantic repetition. The fixture is a 128 × 96 native World with one worker,
64-cell chunks and a 60 Hz ground-proxy caller cadence. The connected ballistic
specimen uses one 1/30-second interval. Native material laws are unchanged.

The lane qualification on 1 December completed **762 checks across nine cases
in each of two fresh processes, with zero failures and equal semantic rows**.
The executed experiment files had these SHA-256 values:

| Input | SHA-256 |
|---|---|
| `granular_solid.hpp` | `043966f04a057d3f547297aba7fa56bfa2824e5a72cd35e930c3c6a474de096a` |
| `granular_solid_main.cpp` | `170e27ea9aa50a9f89138808a98d1246b25c27fcb22e4bc5c1f2283a71d2fa5e` |

The complete input digest was
`a4359cc285c19759e5dbc32c274903845e2966b86de310988af0aa3779396456`
(`granular-impact-qualified-02`).
The receipt's Git checkpoint was `58cb6aae5e60f29f68ebd1760a5d21d30ea1dd3b`
with the explicitly hashed local lane delta; the checkpoint alone does not
identify these tested files. Aggregate qualification binds the later combined
source separately. These local results give no Windows, cross-platform,
sanitizer, live-Rapier or owner-playfeel credit.

The earlier 710- and 711-check two-process runs passed their captured inputs.
Independent review then required nonwrapping child generations and derived
parent/child geometry admission before writes. A 720-check run added those no-loss
controls and a tiny-fragment raster refusal. The 762-check run connects swept
native obstacle contact to impact and partial release. Its first attempt passed
all native assertions twice but failed the receipt's equality gate because a new
`coupling_us` timing field remained in comparison. The corrected runner removes
that declared timing field, retains benchmark work counters, and the fresh run
passes exact same-host semantic comparison. Earlier receipts remain evidence
for their original inputs, not substitutes for the corrected run.

## What crossed the boundary

The experiment needed copied body identity/generation, prior/current position,
angle, rectangle extent, COM velocity, angular velocity and a declared mass.
The cellular side returned local packing witnesses with probe coordinates,
surface distance, represented width and sample coverage. It accepted a bounded
independent occupancy field and conservative relocation requests. No cellular
pixels were turned into rigid colliders and no World copy was sent to a solver.

The granular support primitive queries
[`World::granular_support_at`](../../src/world.cpp). This existing predicate
requires stable, support-capable stored material and a sufficiently packed
3 × 3 neighborhood. The new lane passes `include_transient_obstacles=false`,
so a body's own obstacle proxy cannot become evidence that sand supports it.
The [current granular policy](../../../docs/systems/granular-interaction-policy.md)
explains why local packing is not a connectivity proof.

The normal response deliberately borrows the ordinary rectangle adapter's
bounded yielding envelope from
[`accumulate_granular_bearing`](../../../godot/native_extension/cyber_native_cell_world.cpp).
It adds a capped friction-like tangential impulse for the neutral proxy. These
are declared laboratory units, not a density or SI calibration. The current
Workbench's more extensive granular/arrival mechanisms remain unmodified and
are not equated with this isolated scalar experiment.

## Measurements and retained failures

| Specimen | Measured result | What it establishes |
|---|---|---|
| Packed-bed support | All 8/16/32/64 probes find the flat bed | Bounded native packing queries work in the broad flat case |
| Excavation | Support fraction changes from 1 to 0 on the next query; 528 explicitly removed cells | No hidden support cache is needed to retain obsolete bearing |
| Thin three-cell pillar | 8 sparse probes miss; 64 dense probes find one packed support location | Sparse negative evidence cannot certify absence of narrow support |
| Floating packed island | 16 initial hits; zero at the original height after 12 real native ticks | Local packing alone must not be called an anchored load path |
| Single body entering sand | 32 sources, 32 actual relocations, 722 candidate tests, 400 path reads; exact count and payload inventory | Conservative local displacement is possible without deleting grains |
| Fully buried body with one admitted source | 0 moves, 1 unresolved encounter, 63 deferred sources; unchanged quantity | Capacity and lack of space need explicit retained outcomes |
| Fast crossing of a one-cell hard wall | Endpoint footprint sees 0 hard cells; 25-sample local sweep sees 4; 112 affected cells | Endpoint occupancy alone misses a concrete contact; this is not a Rapier CCD result |
| One-cell square at 45° around an integer grid corner | Physical area 1; no covered cell centres; explicit `NoCoverage` refusal | Cell-centre rasterization cannot silently admit a tiny body with no cellular occupancy |
| 45° four-member release | Two members quantize to one destination; complete preflight refuses | Nearest-cell rasterization is not a quantity-preserving transition by itself |

The first moving-light-body candidate was a real negative result: querying
only `floor(bottom)` skipped the immediately external occupancy row during
subcell phases. The body reached centre `y=65.8901153` after 180 ticks, versus
the nominal `y=46` surface pose. This original failure is retained, and the
same executable repeats it as the `point_only_rejected` matched control.
The initial failing header/main exactly match the recoverable lane files at
`58cb6aae5e60f29f68ebd1760a5d21d30ea1dd3b`.

The contact-band candidate includes the next external row, then admits response
only when the geometric surface gap is at most 0.5 cells. The normal impulse,
displacement algorithm, gravity, timestep and body parameters are unchanged.
Its separate observations are:

| Quantity | Ordinary load | Deliberately overloaded heavy proxy |
|---|---:|---:|
| Executed native ticks | 180 | 78 |
| Final centre y | 47.8848292 | 86.5888889 at the finite-window stop |
| Bottom depth below initial y=50 surface | 1.8848292 cells | Not a supported terminal depth |
| Last 60-tick y range | 0.0150778 cells | No standing interval |
| Granular relocation operations | 32 | 650 |
| Unresolved grain encounters | 0 | 523 |
| Deferred grain encounters | 0 | 0 |
| Material quantity delta | 0 | 0 |

The ordinary y range includes residual settling drift; it is not a detrended
jitter spectrum or zero-drift proof. The heavy proxy's 650 relocations and 523
unresolved encounters are cumulative operations, not distinct grains. Its mass
was selected so gravity exceeds the normal impulse cap; sinking is the declared
capacity response, not a physical soil calibration. The run stops before an
unmodelled hard-floor interaction, rather than inventing contact outside the
experiment. Excavating beneath the ordinary proxy produces more than five cells
of further downward travel with an explicit removed-material ledger.

## Connected fast impact and breakup

A promoted 32-member Wood rectangle approaches a real native SteelPlate wall at
1,440 cells/second. Its 1/30-second interval covers 48 cells. Endpoint occupancy
misses the wall; the bounded 49-sample sweep finds four hard cells in a 224-cell
local region. The next stage samples the first occupied pose, counts 704 native
reads during contact search, and places the proxy at the last clear sample.
Endpoint/sweep classification and face checks add reads outside that search
counter. Placement has at most one cell of sampling uncertainty in this fixture;
it is not exact time-of-impact resolution.

Contact then drives an explicitly authored law: requested arrest impulse
`-46080` is limited to `-5120`, leaving `-40960` unapplied. The fixed obstacle
reservoir receives reaction `+5120`. The resulting kinetic-energy reduction is
`6963200`; one debris unit per `500000` dissipated units, capped at eight, selects
the front eight members for release. This is a declared finite damage policy,
not a material-strength calibration. The native obstacle, rather than an elapsed
time event, is the trigger: the same motion in an empty corridor releases nothing.
An eight-interval sweep budget refuses before either owner or material changes.

The contact-driven transition leaves eight native Wood cells and 24 coherent
members, preserves all 32 payload/provenance entries exactly once, retires owner
`5001/1`, and creates child `5002/2`. The surviving child still travels at
1,280 cells/second: this finite experiment does not pretend its capped response
stopped the body. The debris has explicitly discarded momentum `10240` and
kinetic energy `6553600`; linear, angular and energy accounting residuals are
all zero after including that loss and the obstacle/dissipation reservoirs.
No impulse or heat is silently installed into native SteelPlate or Wood cells.
Subsequent collision steps, oblique impact, arbitrary fracture topology and
Rapier integration remain unqualified.

## Cost and bounds

Linux x86-64, GCC 14.2, `-O2`, one native worker. The ranges below are the two
independent process medians. They are microbenchmarks from a shared cloud host,
not application frame budgets or owner-machine predictions.

| Operation | Work in this specimen | Median microseconds |
|---|---|---:|
| 8 support probes | 24 packing calls | 1.22–1.23 |
| 16 support probes | 48 packing calls | 2.44–2.52 |
| 32 support probes | 96 packing calls | 4.88–4.88 |
| 64 support probes | 192 packing calls | 9.55–9.74 |
| Stationary 8 × 8 occupancy planning | 64 cells, 64 geometry tests | 1.93–1.95 |
| 8-cell sweep planning | 128 affected cells, 576 geometry tests | 3.42–3.47 |
| 24-cell sweep planning | 256 affected cells, 1,600 geometry tests | 6.43–7.12 |
| 32-cell conservative displacement | 722 destination tests, 400 path reads | 15.09–15.15 |

Support rows exclude mask work, native ticks, setup and any rigid solver.
Footprint rows measure planning only. Displacement includes native lookup,
relocation and wake work but excludes fixture setup and ticks. The ordinary
moving proxy separately measured approximately 12.7–13.2 microseconds of
coupling and 89.4–91.4 microseconds of native World work per executed tick.
The heavy proxy measured 19.5–44.2 and 196.1–219.3 microseconds respectively.
The connected crash's two individual executions took 58.5 and 60.6 microseconds
for footprint/sweep/contact/impact/release work; these are two observations,
not a statistical latency distribution. Fixture creation, its one native tick,
frame serialization and postcondition checks are outside that timing scope.
These tiny-world costs must not be scaled into a full-game performance claim.

The local footprint caps output at 4,096 cells, scratch area at 16,384 cells
and motion at 64 interpolation intervals. Oversized work is refused before
publishing a partial footprint. A support call accepts at most 128 probes and
eight cells of search on each side; the normal trajectory uses 16 probes and
the narrow contact band. Displacement normally considers 64 source grains,
at most eight cells in each cardinal direction and at most 16 half-cell path
samples per candidate. Hard terrain and foreign masks block the path. The
native `relocate_stored_cell` transfers state/temperature; the lane supplies
the path witness that the low-level relocation primitive itself does not.
Sweeps interpolate the shortest endpoint rotation. Those endpoints cannot
distinguish no rotation from one or more complete turns; unwrapped angular
travel or a caller-owned angular bound is needed before wider motion claims.
The nonempty cell-centre raster is still an approximation of shape area, not a
conservative continuous-shape collision proof.

## One-time representation transition

The authored 32-member Wood specimen follows:

`32 native cells → one 32-member aggregate → 8 cellular debris + one 24-member child → 32 native cells`.

This is an exclusive, between-tick laboratory transaction, not per-tick
erase/simulate/restore. Material ID, byte state, temperature, original membership
provenance and one owner are checked through the whole cycle. The old empty
source's temperature is reset to its actual World ambient (200 in the main specimen) so thermal payload
is not duplicated. The damaged child receives a fresh identity and a recomputed
COM; its point velocities inherit `v + omega × offset`. Every coherent child
advances the parent's generation without wrapping. Reusing an ancestor's ID
therefore cannot resurrect its old handle; generation exhaustion refuses before
writes. Both the initial derived body and a retained child's derived body must
pass the same geometry admission before material can change owner. Retired handles,
duplicate members, excessive capacity, occupied destinations, non-injective
rasterization and overlap with retained member geometry are refused.

The declared per-member laboratory mass is one unit, with square inertia 1/6.
The quarter-turn specimen lands exactly on cell centres. Partial-release
accounting residuals are approximately `4.3e-14` linear momentum,
`5.5e-12` angular momentum and `1.1e-13` kinetic energy. Ordinary native cells
do not carry the body's rigid velocity: the first eight debris members discard
momentum `(65.6, -24)` and kinetic energy `306.026666667` in declared laboratory
units, explicitly recorded instead of presented as physical conservation.

The transition domain admits only explicitly selected Wall/Wood/Metal payloads;
it is not a new cohesion policy or discovery mechanism. Liquid/parcel/gas
sidecars, arbitrary fracture connectivity, collider reconstruction, native/main
thread rendezvous, allocation fault atomicity, persistent identity allocation
and live Rapier acknowledgement are unqualified. The production
[soliding lifecycle contract](../../../docs/architecture/soliding-lifecycle.md)
already owns those requirements. Released identity remains an audit provenance
record; this experiment does not add a durable identity to every moving grain.

## Narrow handoff to synthesis

Keep explicit coverage and distance with packing/occupancy observations; a
scalar support fraction alone hides the demonstrated sparse and subcell misses.
Preserve distinct counters for requested work, accepted transfers, unresolved
overlap and deferred capacity. Return no false success when material has no
legal destination. For representation changes, require complete membership,
fresh body identity, exact payload admission, transformed point velocities,
destination uniqueness and an explicit policy for motion that ordinary cells
cannot retain. The empirical primitives are reusable; this lane selects no
production scheduler, bridge, vehicle or persistence architecture.
