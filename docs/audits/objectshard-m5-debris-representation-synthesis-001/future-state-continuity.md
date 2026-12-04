# Future live-state continuity and material-energy contract

Experimental design handover. **Exact live M5 session continuation is currently
unsupported.** This document defines requirements for a future, separately
versioned experimental capture. It implements no serializer, restore operation,
thermal law, production save migration or new material owner.

## Contents

- **Present boundary:** distinguish native-only persistence, authored starts and a complete live destruction session.
- **Capture inventory:** map required state to actual synthesis fields and interfaces.
- **Frontier and reconstruction:** preserve one completed clock and rebuild resources without reusing old receipts.
- **Partial transfers:** retain exact native prefixes and held suffixes through capture and recovery.
- **Material energy extension:** carry the thermal programme's admitted energy without choosing its laws.
- **Relationships and carriers:** refuse unsupported mechanics or living state and preserve obstructed carrier custody.
- **Qualification:** define the gates needed before an exact-continuation claim.

## Present boundary

Ordinary Workbench saves retain their existing authored-start semantics. A map
from before destruction cannot reconstruct the resulting Registry inventory,
native deposits, moving claims, compact body, or pending transfer.

The native World separately has `physical_state_format_version()`,
`save_physical_state()` and `restore_physical_state()` in
`native/include/cybersand/world.hpp`. Their admitted native format is a possible
component of a future capture. The header expressly excludes host-owned
transient body masks, and a format version of zero signifies unsupported native
continuation. A native-only physical-state export is insufficient for a live
ObjectShard session, even when that export succeeds. Existing format admission
and liquid-policy ownership remain unchanged.

Likewise, `material_snapshot()`, `m5_status()`, rendered images, the canonical
fragment audit payload, and compact detached observations have narrower
purposes. They do not jointly constitute a complete restart image. Current
native debris presentation exposes occupied positions and velocity, not all
internal subcell motion state. Current Rapier observations do not export every
contact, solver or sleep-related internal state needed to guarantee identical
future trajectories.

A future user-facing request for exact M5 continuation must explicitly refuse
until the complete supported capture domain exists. It must not silently export
only the World, omit pending custody, or label reconstructed public poses as
exact mechanical continuation. This requirement changes neither ordinary save
schemas nor the eight-byte persistent Cell layout.

## Required capture inventory

This is a proposed outer contract, not an implemented file format. Its header
must identify its version, supported features, source/tree, native/engine/Rapier
runtime identities, material catalogue, destination policies, declared capacities,
and each component's format version and digest. Unknown required state causes
refusal. Counts, generations, hashes and clock values retain their full integer
range; JSON doubles cannot replace canonical 64-bit encoding.

| Required domain | Implemented anchor | State the future complete capture must preserve |
| --- | --- | --- |
| Native material and lifecycle | `World::save_physical_state`, completed native tick, simulation region, material/state/temperature storage | The admitted native physical payload, scheduler state and configuration. Use the serializer's supported domain; do not reimplement Claude's liquid state or omit native sidecars. |
| Full coherent material | Existing `Registry`, `Handle`, body-local `Payload`, `Role`, `CellSchedule` and bounds | Every authoritative occupied tuple, source/local coordinate, birth/due/incarnation, logical body identity, generation, phase and material/topology/geometry revision. Preserve retained and deferred islands as owned. |
| Capture and reservations | `FragmentCapture`, `FragmentReservation`, `FragmentCandidate` | Canonical atoms/digests, source identity, World incarnation, captured tick, component identity, completed source/proposed poses, mass policy, destination and reserved capacity. Preparation owns zero matter. |
| Committed held material | `FragmentHold::capture`, `committed_atoms`, `world_credited_atoms`, `inventory()` | Actual committed range and uncredited suffix. Count a captured tuple as held only while `inventory()` owns it. Never count credited prefixes again. |
| Native placement progress | `FragmentPlacementReservation`, `FragmentPlacementBarrier`, `FragmentPlacementProgress` | Original target order, known credited cursor, stage, installed source state, World/frontier witnesses, occupancy receipt, `credited_watch_revision` and pending/complete terrain acknowledgement. |
| Compact authoritative material | Registry `MicrofragmentCustody` | Active/quarantined state, exact `capture` inventory, installed mass/shapes, accepted/rejected observations, completed native tick, last completed physical step and segments since tick. Preserve the one-slot/64-atom/16-shape material budget. |
| Native motion claims | `world_v2::Lane`, `Piece`, `Observation` | Lane policy, World/session/generation/frontier, each live claim's serial, exact `Cell`, q256 position `q`, velocity `v` and `parked` state. Preserve lifetime headroom that affects refusal. Claims own no matter. |
| Full and compact mechanics | Selected Main owner, `PoseSample`, `MicrofragmentObservation`, actual PhysicsServer readback | Completed pose, COM velocity/spin, mass/COM/inertia, exact shapes, collision settings, sleep/wake requirements, resource relationships and required solver state. Runtime RIDs are evidence identities, not portable handles. |
| Physical acknowledgement phase | `ObjectShardM5State` and Coordinator barriers | `phase`, reservation/placement bindings, frozen source, completed source motion, launch velocities, known native credits, installed terrain, last credit progress and `micro_resource_retirement`. Old receipts are audit evidence only. |
| Shared interval/commands | `mechanical_native_interval.inc`, selected owner counters | Completed native frontier, interval/segment identity, consumed duration, pending value-command disposition, sustained forces and one-shot impulse consumption. Retain Pause; never replay completed time. |
| Future off-grid carriers | No integrated authoritative carrier exists here | Require a separately qualified carrier record: exact material, destination generation, physical state, deposition cursor, actual credit witnesses and retirement. The donor reference carrier is not this implementation. |
| Derived state | Exact rectangles, native terrain, coherent/compact masks, presentation | Validated specifications and revisions sufficient to rebuild and compare actual installation. These domains own zero matter. |

`Lane::claims_` and published observations may be reconstructed from validated
live records; publishing twice must not duplicate material or integration. An
integer occupied coordinate cannot recover a claim's q256 subcell position.
Timing counters may have a declared reset policy, but lifetime counters affecting
capacity, generation or update limits cannot reset to evade those limits.

Source audit lineage and destination native lifecycle remain distinct.
`FragmentAtom::schedule` retains captured source birth/due/incarnation. Native
placement currently establishes the destination's own lifecycle; it does not
install persistent cross-representation native cell identity. Capture must store
the actual native state, not reconstruct native schedule or lineage from an old
Registry atom after motion or chemistry.

## Frontier and resource reconstruction

The first supported capture should require an exclusive, paused owner boundary:
no `World::tick` in progress, no open `Lane::begin_interval`/`finish_interval`
pair, no mechanical segment/query callback in progress, and a completed native
semantic frontier. One native interval remains 1/60 second with the admitted
1–16 mechanical segments. Capture and reconstruction advance no time.

Pending transactions differ from open physical intervals. A future version may
initially refuse them, but must say so and preserve the running session. If
pending capture is implemented, all custody and phase fields above are required;
dropping them is not a valid simplification.

Physical retirement can also precede material disposal. After the current
`mechanical_owner_retire` path frees an actual compact RID, Registry
`MicrofragmentCustody::active` and its inventory can remain authoritative;
`ObjectShardM5State::micro_resource_retirement` records the physical result and
the mechanical owner is held with
`native_owner_retired_requires_world_replacement`. A complete capture must
represent that physical-retired/material-retained state, or explicitly refuse
it in the first version. A saved `body_freed` receipt is audit evidence, not
permission to manufacture an active resource or silently clear retained atoms.

Reconstruction must validate an isolated candidate before replacing the current
owner. A prepared reconstruction is nonauthoritative; copied bytes and prepared
resources do not credit a second material owner. Activation requires an explicit
supported ownership switch under the existing owner barrier. It must allocate
fresh resources in the selected owner's admitted space,
rebuild exact geometry and masks, read actual installed mass and collision state,
and verify complete material accounting before activation. A supplied nonzero
resource ID or saved `verified=true` cannot prove a new resource exists. The
existing bridge's preparation, frozen-source, geometry, credit and terrain
observations provide the model for fresh checks.

The candidate needs a versioned mapping from captured logical entities to fresh
World/owner/body/destination generations and actual resources. Old queued
commands, reservations and acknowledgements remain stale after replacement. A
saved RID, Godot object ID or old World mutation witness cannot be replayed as
a live permission. Supported pending-transaction rehydration must explicitly
rebind and validate source, destination and World witnesses in the new epoch.

Restoring material, geometry and public motion is a useful narrower result, with
a different disposition from exact future mechanical continuation. The latter
also needs an established policy for Rapier contact manifolds, warm-start state,
sleep state, force accumulators, resource insertion order and all other
future-affecting state. If the selected backend cannot export and restore that
state, exact continuation remains unsupported. Do not reopen backend selection
or add a shadow solver to avoid this requirement.

## Pending transfer and partial-credit continuity

The known 4/9 native-prefix specimen supplies the concrete ownership example:
four atoms are authoritative in the World, five remain in the existing Registry
holder, and none remain in the removed source island. The retained parent has
its actual reduced frozen geometry. No native motion claims are admitted for
the incomplete placement. A snapshot may have rebuilt derived terrain, while
complete physical terrain installation and acknowledgement remain pending.

Capture must preserve that partition and source state together. The existing
`advance_fragment_placement(reservation, expected_credited, max_additional,
progress)` is the forward-completion seam. A future restore must prove the exact
cursor, credited payload at every prefix target, empty/protected suffix witnesses
and installed source geometry before using it. Duplicate/stale cursors remain
no-write refusals. Never repeat the original debit or repaint a credited atom.

Placement stages `Reserved`, `PartiallyCommitted`, `WorldCommitted`, `Retired`
and `Quarantined` have distinct obligations. Precommit cancellation can release
a reservation. Postdebit cancellation cannot recreate the old source. Complete
native credit awaiting terrain acknowledgement preserves the native matter and
requires fresh physical installation/readback. A known partial success can
complete its supported suffix. Unexpected exceptions or unknown commitment
status remain quarantined; successful-prefix tests do not prove crash recovery.

Future durable capture must distinguish an atomically sealed owner snapshot
from an interrupted write or unknown transaction outcome. Keep the previous
valid capture until the candidate file and inventory/digests are complete.
Exactly-once crash recovery additionally needs independently qualified durable
transaction identity and commitment semantics. No persistent journal or
crash-resume guarantee is implemented here.

## Versioned material-bound energy extension

The thermal programme owns energy representation and physical laws. M5 must
consume its future admitted contract, not choose a competing temperature-to-
energy conversion. Current `Payload::temperature` is a numerical state value,
not a conserved energy quantity.

A future extension should be negotiated alongside a new explicitly versioned
canonical transfer/capture contract. Keep today's admission/digest version and
fixtures unchanged. Identify the thermal-owner contract and version, its
material/catalogue and energy-policy identity, declared encoding/units, and exact
admitted material-bound energy/state. Bind each entry to canonical atom ordering
and source incarnation; bind its digest and thermal identity into the new
canonical payload identity. A lane-local hash cannot replace that binding.

The extension may use a bounded transfer/capture sidecar. This permits neither
an enlarged Cell, changed ordinary save formats, another material registry nor
a competing permanent thermal store. The thermal authority determines where
native/body-local energy resides and how its lifecycle continues. This document
admits no universal per-cell division of body energy, inference from empty
storage extent, or temperature-only reconstruction.

Material and admitted energy must remain together: preparation owns neither;
actual debit moves exact supported state to committed custody; destination
credit moves both exactly once; partial prefixes and suffixes remain disjoint;
completed material-transfer retirement leaves no residual transfer energy
owner. Physical resource retirement alone retains energy with any still-owned
Registry material, including the physical-retired/material-retained state
above. A destination lacking the necessary
thermal state, chemistry accounting or lifecycle interface must refuse
preparation or retain committed custody. Do not cool hot material to obtain
admission or silently drop unknown energy fields. Chemical/thermal sources and
sinks need their own versioned authority events. The narrow Acid24/RedBrick
counting oracle (Acid material ID 12, state A 24) supplies no thermodynamic
conservation proof.

## Physical relationships, biological state and carrier replacement

| Required relationship/state | Conservative rule for future capture or demotion |
| --- | --- |
| Joint, actuator, track, vehicle constraint or control dependency | Retain full coherent representation unless the destination preserves and qualifies every relationship. Capture needs the graph, attachment frames, parameters, ownership and relevant live state. Inability to enumerate required relationships causes refusal. |
| Kinematic attachment, collision exception or external body/shape ownership | Occupied geometry alone is insufficient. Require an explicit supported owner contract and fresh resource reconstruction/readback. |
| Living/growing matter, nutrient ownership or biological schedule | Refuse without a versioned biological authority contract. A detached branch is not automatically ambient inert Wood. Fragmentation does not erase biological or nutrient ownership. |
| Unknown hot/stateful material or unsupported native serializer mode | Preserve source/session and report the missing capability. Elapsed time or capacity pressure grants no eligibility. |
| Native deposit after support removal | Preserve deposited material. Motion needs independently admitted fresh native claims; loading introduces no automatic collapse, bonding or reaggregation. |

These are requirements for future adapters, not claims that current bounded
fixture APIs detect every arbitrary external relationship. Current specimens
contain only their declared independent resources and material state.

Off-grid carrier integration remains future work. A later carrier must retain
authoritative material while airborne, blocked or awaiting deposition. An
occupied destination cannot justify deletion. Replacement must preserve the old
carrier/session, or validate a complete successor with exact inventory and fresh
resources before acknowledging old resource retirement. `SourceGeometryInstalled`
alone is not a debit witness; freeing a physical carrier is not proof that its
material reached the World. Explicit whole-owner disposal remains distinct from
natural deposition or retirement. Unsupported carrier capture/replacement must
refuse while retaining live custody.

## Required future qualification

First compare the complete captured/reconstructed material partition, relevant
lifecycle state, installed geometry and completed frontier independently.
Exercise claims with nonzero subcell motion, sleeping/moving bodies, compact
custody, prepared reservations, committed-held state, a known native prefix,
credited terrain pending acknowledgement, stale generations and obstruction.
Retain explicit refusals for states the first version cannot support.

Only a separately qualified branch comparison through continuing contacts,
native interactions and pending one-shot actions can support exact future
behavior. Capture must not replay chemistry, an impulse, a mechanical segment
or a completed native interval. Unsupported solver internals, crash commitment,
energy, relationships and biological state remain visible in the capability
register. Existing native and selected-backend owners and worker pools remain
authoritative; capture/reconstruction creates no second simulation or material
authority.
