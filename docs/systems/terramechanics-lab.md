---
title: Cellular terramechanics laboratory
status: Current
document-kind: reference
scope: Opt-in native contact, conservative terrain deformation, finite history and cloud qualification; Research/Draft-HOLD
canonical-for: [terramechanics-contact-contract, terramechanics-material-response, terramechanics-bounded-work]
last-reviewed: 2026-12-02
related-documents: [../reference/status-and-roadmap.md, ../reference/invariants.md, ../architecture/rigid-body-and-cellular-coupling.md, ../operations/terramechanics-lab-evaluation.md]
---

# Cellular terramechanics laboratory

**Current experimental implementation / Research / Draft-HOLD.**
TERRAMECHANICS-LAB-001 implements a neutral moving-load laboratory over the
authoritative native `World`. It is an opt-in native experiment, not an enabled
Workbench feature or a vehicle. TRACK-LAB owns locomotion architecture;
MACHINERY-LAB owns implements; PixelTanks owns the vehicle. This experiment
supplies ground response and conservative movement of existing cells.

The implementation lives in
[`native/experiments/terramechanics`](../../native/experiments/terramechanics/README.md).
No production material descriptor, ID, cell layout, native kernel, Rapier object,
ordinary World default or GDExtension binary is changed. The owner explicitly
requested cloud-only work; hosted execution does not establish physical Windows
handling, appearance or vehicle acceptance. No automatic merge is authorized.

## Neutral contact contract

`Contact` in `lab.hpp` supplies an x-position, surface-height hint, footprint
width, explicit out-of-plane width, normal load, body velocity, signed relative
slip speed, contact duration and an optional split-direction pivot. This is a
side-view cellular world: effective area is the number of supported x-columns
times the out-of-plane width. Vertical probe depth is never counted as area.

Speeds use cells per abstract simulation tick in Q8 fixed point; duration uses
ticks in Q8. Load, pressure, bearing, resistance and traction are authored
dimensionless proxies. Stationary spinning is represented by zero body velocity
and nonzero relative slip speed. The caller submits discrete contact samples;
high velocity does not expand the queried region or generate hidden catch-up
steps. Swept continuous contact and missed ground between samples belong to a
future caller integration.

`TerrainLab::apply` returns an explicit outcome, supported columns, pressure,
support fraction, mobilized traction, available traction capacity, motion
resistance, measured sinkage, compaction, bounded work and exact move receipts.
Available traction capacity is distinct from mobilized shear: zero slip can
produce zero mobilized shear while retaining substantial available grip.
There is no vehicle-progress or physical-force guarantee.

Pressure/support/traction are sampled at contact entry, before that call's
compaction gain and relocation. Sinkage is re-read from actual cell geometry
after movement. A consumer must respect `metrics_complete`, `history_limited`
and `work_limited`; an incomplete observation is not a zero-cost full answer.
`constitutive_clamped` reports numeric clipping in a constitutive evaluation;
`depth_limited` reports a material depth cap or the owner's 32-cell excavation
floor relative to a retained soil reference. These flags are separate from work
and history exhaustion. Neither requested depth nor requested excavation is
credited as executed work.

## Pressure, sinkage and retained compaction

`pressure.hpp::evaluate_pressure` computes pressure from normal load divided by
supported area, raises bearing with retained compaction, and derives a bounded
equilibrium depth from excess pressure and material stiffness. The target is
relative to the first observed unloaded surface of each registered column.
Normal load therefore approaches a finite target rather than removing another
fixed layer indefinitely. Reaching a numerical depth cap does not manufacture
full support. Rock explicitly uses the rigid response.

Additional sinkage requests are limited to four cells per duration unit and are
executed through conservative relocation. Q8 compaction and a fractional
remainder survive small time steps. The pure pressure test establishes exact
compaction time subdivision at constant load/area/law; coupled cell motion,
geometry changes and clipped durations do not inherit that claim.

`SoilHistory` is 24 bytes on the qualified Linux GCC and Windows Clang builds. The complete fixed-capacity history entry also stores
its column key, shear dose, pressure fraction and owner metadata; report its
actual allocated size with `history_storage_bytes()`. History represents a
location, not particle identity. Different-material replacement resets it;
same-material painting requires `invalidate_history`. Wetting/drying the same
Sand retains road compaction and reference height but resets incompatible shear
continuation. Each owner covers one terrain surface band per x-column; stacked
independent terrain decks require separately owned prepared regions.

## Material interpretation

The table below is the explicit opt-in laboratory interpretation. It does not
claim new native material identities or change ordinary material behavior.

| Laboratory class | Existing authoritative material | Contact/recovery character |
|---|---|---|
| Rock | Brace-aware Stone, Wall and selected masonry | Rigid support; no soil excavation |
| Gravel | Stone with nonzero native `state_b` | Higher bearing, smaller normal sinkage, slower local slumping |
| Sand | Sand without observed adjacent Water | Moderate bearing, easy shear displacement, retained compaction |
| Mud | Paste | Low bearing, low friction, cohesive resistance and finite wet relaxation |
| Snow | PackedSnow | Low virgin bearing, strong compaction gain and deep initial response |
| Clay | RawClay, PackedEarth, RammedEarth | Cohesive response and slow local recovery |
| Wet sediment | Sand with existing Water observed beside or above its surface | Reduced bearing and wet recovery; Water quantity stays native |
| Vegetation cover | Plant or Fungus | Cohesion/cover metadata, conservative biomass displacement |
| Ice | Ice | Rigid support with finite low friction; no compaction, soil excavation or slump |

PackedSnow and RawClay remain hard construction materials under ordinary native
kernels. Stone's native state is rechecked for every excavated layer, so granular
Stone above brace-aware Stone cannot make the latter into gravel. Unknown
materials, Water itself and unsupported carriers do not become soil by fallback.
Ice uses an authored friction coefficient of 20/256, matching the existing
mechanical probe's approximately 0.08 character. Its native material identity,
temperature, phase transitions and fracture remain unchanged. The profile table
is part of the private companion configuration binding.

Moisture is an environmental indicator, not another water store. The model
observes existing native Water without consuming or synthesizing it. A Water
layer can obstruct the required clear displacement route; submerged excavation
is not silently allowed to tunnel through it. Native water laws and native
chemistry remain independently authoritative.

Vegetation movement preserves biomass cells and emits a counted cover-damage
hook. It can expose the underlying soil. This laboratory does not invent root
growth or regrowth; flora implementation remains with Material Renaissance and
MEGAFLORA. Native gravity and chemistry do not read the laboratory compaction
sidecar. Loose granular ruts can consequently slump during ordinary simulation
even while the location retains improved support for later contacts.

## Slip, ruts and material accounting

`shear.hpp::evaluate_shear` integrates signed relative-slip magnitude as bounded
fractional work. Mobilized traction rises initially and softens at large slip;
cohesion and friction define a separate available capacity. Whole requests above
the admitted work ceiling are reported and discarded, never retained as an
unbounded future-work backlog.

`transfer_to_berm` searches a finite margin for an unmasked Empty berth directly
above supporting matter. It verifies the entire up/across/down route before
calling `World::relocate_stored_cell`. Destination order rotates deterministically
to spread material across a local berm rather than stacking one artificial
column. This is bounded parcel redistribution, not a ballistic flight solver.
Normal and shear demand share work fairly. Both directions of pivot and reversal
use the same conservative operation.

Every successful receipt names source, destination and original material.
Removed equals deposited; transformed and lost are zero for these relocation
operations. Full material/state/temperature census and native quantity-ledger
checks independently verify the claim. A blocked route, masked source, full
berm, world edge, depth limit or exhausted budget leaves the source intact.
Refused work is not lost matter. Berms, ruts and exposed soil are actual World
cells, not decals or secondary visual geometry.

## Local work and lifetime

`LabConfig` validates the complete world and prepared-region rectangles before
reserving native chunks and thermal storage. The exclusive World owner invokes
contacts only between native ticks. Failed/ticking/reset Worlds are refused;
copying the laboratory owner is disabled. Preparation, rendering, full census
and checkpoint hashing are separate from timed contact work.

| Bound | Current admission |
|---|---|
| World rectangle | At most 8,388,608 positions, each axis at most 8,192 |
| Contact width / out-of-plane width | 128 / 32; effective area at most 4,096 |
| Normal load / signed speed magnitude | 1,000,000 / 64 cells per tick |
| Contact duration | At most one abstract tick (256 Q8) |
| Scan | At most 32 cells above and 64 below the hint |
| Berm margin / lift | At most 32 / 32 cells |
| Actual relocated cells per call | At most 128; default 64 |
| Examined locations per call | At most 65,536; default 32,768 |
| History | 4,096 column entries, at most 16 probes per lookup |
| Maximum introduced rut depth | 32 cells below each retained soil reference |
| Recovery | At most 128 registered columns and 64 elapsed ticks per column per call |

Every surface, wet-neighbor and path location consumes the shared examination
budget. A location probe can make a fixed number of native accessor reads;
the metric counts examined locations, not CPU instructions. History probes are
reported separately. Neither apply nor recovery scans an entire world because a
single footprint moved. Capacity saturation is explicit; history never grows
without limit or silently evicts an established road. A material transition resets
its local reference: crushing a two-cell vegetation cover and then excavating
soil can therefore exceed 32 cells measured from the original cover surface.
This is not a global before/after depth guarantee across material transitions.

`recover` represents an explicitly unloaded interval. It visits only the bounded
registered roster, including deposited berm columns. It proposes at most one
local move per visited column, prevents diagonal corner cuts and reuses native
conservative relocation. Its elapsed-time input applies to those selected
columns; unvisited or sleeping terrain does not acquire automatic elapsed-time
credit. Deferred time uses a 64-bit aggregate. Native cellular ticks are a
separate recovery/interaction path, exercised by the coexistence tests.

## Persistence and integration boundary

The laboratory companion checkpoint binds its private format, algorithm version,
all soil coefficients, prepared geometry/budgets and exact native physical-state
hash. Restore checks checksum, shape, unique reachable hash-table slots, history
validity, shear residuals and world identity before publishing any state. Save
the native World checkpoint and this companion together. A saved authored map
alone is not an evolved terramechanics checkpoint. Future law changes must
advance the private algorithm version; old evidence remains source-specific.

TRACK-LAB can supply the neutral contact and consume explicitly timed feedback.
MACHINERY-LAB can later reuse the checked source-to-destination transfer for a
blade/bucket and the pressure response for a stabiliser; implement ownership,
force admission and anchor constraints remain with that programme. This lab
does not create a Rapier contact for every cell or prescribe a track mechanism.

## Research basis and validation scope

NASA's [tire-ground modeling overview, NASA/TM-20250006958](https://ntrs.nasa.gov/citations/20250006958)
describes pressure-sinkage relationships and the empirical measurements needed
to calibrate them. Project Chrono's [SCM terrain interface](https://api.projectchrono.org/classchrono_1_1vehicle_1_1_s_c_m_terrain.html)
separates pressure, shear, bulldozing limits and moving active domains. Those
sources informed the decomposition; no equations or coefficients here are
represented as fitted physical soil data, and no upstream code was copied.

The [evaluation guide](../operations/terramechanics-lab-evaluation.md) owns the
reproducible commands, actual campaign outcomes and remaining delivery limits.
Production integration, Godot presentation, vehicle feel, owner Windows testing,
calibrated SI soil properties, hydraulic pore pressure, continuous swept contact
and general implements remain outside this Research/Draft-HOLD result.

## Mechanogenesis fleet and landscape integration — 2 December 2026

**Current candidate implementation / Draft-HOLD:** the ordinary PixelTanks
adapter can configure this same native terrain owner over the complete finite
landscape, including 8192×1024 and 4096×2048. Preparation happens once; contact
steps never copy or scan the whole World. The terrain owner retains a sparse
roster of up to 16,384 column entries, allocated at construction, without road
history eviction. The retained laboratory default remains 4,096 entries and its
capacity-refusal control remains applicable. One surface band per x-column is
still the declared interpretation; independently stacked soil decks require a
successor spatial-key extension. This is full native residency plus local work,
not a streaming/eviction claim.

`fleet.hpp` admits at most four assembly identities and six paired stations per
assembly. `mechanical_terramechanics_fleet_step` receives copied rows containing
assembly ID, generation, then the original 13-value raycast observation. IDs and
generations are positive bounded integers. It validates all pairs, projections,
bounds before mutating native state, then sorts by assembly/generation/station.
Duplicate station/side identities refuse the entire batch. Distinct loaded
stations can overlap in side projection while climbing steps or folding an
articulated chassis; `overlapping_station_pairs` reports those pairs. They and
different assemblies can influence overlapping soil through that deterministic
order. Their soil contributions are a sequential
bounded approximation, not a simultaneous continuum-pressure solve. No returned
observation applies another rigid-body impulse.

All machines share **24,576 location examinations and 48 material moves per
native turn**. Per-contact fair quotas are further capped at 4,096 examinations
and eight moves. Larger fleets reduce each contact's available work and expose
incomplete/work-limited observations; they do not multiply the global budget or
invent deferred work. Receipts retain assembly/generation/station, support,
pressure, traction capacity, resistance, sinkage, compaction and exact aggregate
removed/deposited/lost counts. The signed-Q8 projection and authored load scale
8 remain unchanged; this is not an SI calibration.

When tools are idle, recovery spends only the remainder of that same budget on
at most 64 registered columns. Current native contact footprints protect both
source columns and potential relocation endpoints. Loaded columns receive no
unloaded-time credit while other soil can recover. An active tool conservatively
defers recovery for that turn. The older 13-value single-machine API retains its
explicit global-unloaded witness and is a compatibility wrapper. Both entry
points share the same native tick lease, so a caller cannot apply both during
one turn.

The private companion configuration hash now binds history capacity, binding
mode and algorithm version 3. The retained laboratory default requires the live
native physical-state hash. Mechanogenesis explicitly binds the canonical native
physical-continuation bytes instead: both saving and restoration independently
serialize the actual World and derive the fingerprint locally. Caller-supplied
fingerprints cannot authorize restoration. This distinction is necessary because
CYPS does not serialize transient mechanical occupancy, while the live physical
hash includes it. The application validates the soil companion against the
imported native continuation before rebuilding the semantic mechanical overlay.
An altered native material/state/temperature tuple or a mismatched binding mode
still refuses atomically. Exact soil companion bytes survive the valid native
round-trip. Older companion bytes with another configuration/version refuse;
this does not replace or change the general CyberSand save format.

New native regression groups exercise a full 8192-column route and return,
four-machine input reordering and tuple conservation, complete-batch admission,
overlap semantics and localized recovery endpoint protection. Component passes
remain distinct from combined Godot, Windows package and owner physical evidence;
the Mechanogenesis mission record owns those delivery outcomes.

History telemetry is incremental: each entry caches a derived digest and joins
a constructor-reserved dirty roster when touched. The next diagnostic read hashes
only those entries; a separate ordered roster digest retains the recovery-order
witness. `history_hash_columns` reports actual refreshed entries. Checkpoint
checksums still cover every serialized byte and the selected independently
derived native binding. Local brush and implement invalidation probe only the edited x-columns,
with the same 16-probe bound, instead of revisiting the entire explored road.

Localized-recovery receipts expose the exact committed source/destination and
material for every move (`recovery_moves`, packed stride 5), together with loaded
protected rectangles (`recovery_protected_regions`, packed x/y/width/height).
`recovery_moved_cells` must equal the receipt count; the aggregate refuses a
protection violation. A combined caller can independently intersect every actual
move with every loaded footprint instead of assuming that any recovery while a
machine has contact is unsafe. Native regression also checks that the complete
serialized record of a loaded column is byte-identical while an unloaded column
recovers nearby. No elapsed-time or compaction relaxation is credited to the
loaded column.
