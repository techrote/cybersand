# OBJECTSHARD-M5-REPRESENTATION-TRANSITIONS-LAB-001

**REPRESENTATION-TRANSITION LAB PARTIAL — TARGETED INTEGRATION REQUIRED.**
Draft/HOLD. No runtime, production defaults, material catalogue, save format,
persistent Cell layout, production capacity or active sibling branch changed.

## Frozen source custody

Working branch originates exactly at b009820be21c2fa82f9e87bf47b659f0f3f3a478
(#886 mechanical source). Published #886 d52688eb2e49079019db66ac81abf7cedc80ed3e
reports tree 0cb9dc8aa289dc51f4b165befa50271ebd5ad1c8 and source-equivalence
except six publication files. Cumulative compatibility only:
9c80df0d4db2a2ce9b74885b5ee097030e82531f and
8e1b46056fdbf30cfc9b2b74c1791f80ab24ecc8 (#895).
All four commit IDs resolved through GitHub. Tree identities were corroborated
from PR metadata, not independently reconstructed locally (no Git clone).
Do not import #896 moving history. PR #754/#797/#851/#850/#852/#863/#886/#894/
#895/#896/#510/#859/#890 metadata was inspected; this is not full donor archaeology.

Programme: https://github.com/techrote/cybersand/issues/795
Canonical handover:
https://github.com/techrote/cybersand/blob/5b24b77d59fca3893a20defb04e50022a4dd036a/docs/audits/objectshard-m4-reliability-20261128/m5-handover.md

## Authenticated ownership map

At the frozen source, native/include/cybersand/object_shard.hpp blob
17e737997724edf9d2ff5c2ab8a77ff3afe6af1b declares Payload (material, state_a,
state_b, numerical temperature), CellSchedule (birth, next_due, incarnation),
Handle (session, id, generation), Geometry revisions/digests and the unit-square
mass model. PrecisionStorage is eight bytes; its traversal epoch is not shard
semantic payload. Keep future sidecars external.

native/src/object_shard.cpp blob 12de7c56a867a7a65e552dacc30ebd4669e9a6a1:
- Registry::prepare_fragment L480-L560 checks active authority and acknowledged
  geometry; picks second-largest structural island using stable row-major
  ties; nearest-island multi-source flood assigns product/cargo; exact payload
  and schedule are copied into a padded, nonauthoritative child.
- Registry::commit_fragment L562-L609 verifies source tuple, role, incarnation,
  birth, due, revisions and post-erase cover before exclusive commitment.
  Exceptional failure quarantines only actually debited child-local indices.
- The material owner is not the colliding body or retained storage extent.

native/src/object_shard_coordinator.cpp blob
073eb39779e01b46e2aba5a1d09931144429bba4:
- capture_fragment L850-L905 checks body slot *before* Registry preparation.
  Pending records bind parent material/geometry/payload/pose, World watch
  and child generation; child COM velocity uses rotated parent COM offset.
- prepare_next L1165-L1183 marks fragment_deferred on Capacity/Unsupported;
  the parent retains material and compound geometry. L1204-L1209 similarly
  defers native World components under the existing roster and area limits.
- L1267-L1298 commits Registry fragment, preserves parent material-point
  velocity, marks parent geometry pending and relocates ingress/exposure
  fences. No extra World debit, terrain mutation or chemistry clock.
- L1300-L1322 records actual debited native cells in quarantine if World
  promotion throws after irreversible writes.
- Header c9cfbe5f1fab3778676100060693311796a8b461 names existing
  PhysicsReserved, GeometryInstalled, BodyRetired and reabsorption acks.
  Reabsorption is freeze -> World credit -> physical removal and geometry
  installation -> Registry retirement. No second source-authority interval.

## Delivered research files

tools/objectshard_m5/representation_transitions/
- transfer_contract.hpp: v1 value-only proposal; identity/fences, exact
  tuple/schedule/lineage, physical reference, reservation and typed receipts.
- reference.cpp: deliberately standalone single-threaded specification
  fixture. One owner per exact stable cell identity. Destination staging
  owns zero material; both simulated physical carriers remain Held until
  separate reference acks. Partial commit records moved prefix and holds.
- native_capture_witness.cpp: read-only candidate extraction on the actual
  Shard/Registry interface; fills 16 native Registry slots, compares full
  capacity refusal and extraction to the legacy child after freeing a slot.
  No actual World, native destination debit/credit or mechanical mutation.
- fixtures.py: v1 deterministic 405-case fractional design generator. The
  full Cartesian matrix is not registered. Material IDs 7/43/62 are taken
  from frozen material.hpp; specified state/temperature are fixture inputs,
  not universal default state. Parent release prescribes parent COM/velocity;
  it does not independently construct a complete physical parent.
- evidence.schema.json: candidate-neutral record schema. Null means not
  measured. Scope and reported verdict are distinct from ledger verdict.
- reduce.py: independent event-level exact replay of CLOSED inventory;
  validates owner generation, retirement, exact tuple and final roster.
  It deliberately refuses sources, sinks and transforms until an approved
  transformation register and chemistry law exist. It is not a full JSON
  Schema validator or physical acknowledgement oracle.

## Executed local evidence

reference.cpp Git blob 39b7fd3d188676546a43fbafe433c8a4a275da41
SHA256 32be5a460977265fb9930841478608fb391d2324d03114d5d014b9b8ba911b7a.
Published file readback matches the local compiled Git blob.
GCC Debian 14.2.0-19, Linux x86_64. Commands:
    g++ -std=c++20 -O2 -Wall -Wextra -Wpedantic -Werror reference.cpp -o reference
    ./reference
    g++ -std=c++20 -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer reference.cpp -o reference-san
    ./reference-san
Both completed 590 checks, zero failures. Initial strict compilation found
a signed/unsigned comparison and was corrected before successful execution.
24 numerical point-field partitions (8 sizes x 3 angular velocities), six
checks each, plus one square intrinsic inertia control. Independent point
sum vs aggregate mass/COM/spin/orbital/kinetic energy. Motion controls are
separate from transfer ledger; not evidence of installed velocities.
The reference model uses a single revision, a value-only occupancy token and
simulated acks; it does not validate physical geometry digest or perform
allocator-failure recovery. Its fixed 16 rigid-owner count is not equivalent
to actual active bodies, aggregate retained area or mechanical shape caps.
It has 32 micro and 64 shared debris/lattice reference slots, 65,536 global
inventory records, max 16,384 captured records/transfer, 128 retained
transactions; terminal history saturation fails closed. This is intentionally
not a production performance claim. Allocation before commit can throw,
there is no durable crash persistence, and the in-memory held quarantine
requires external recovery. No TSAN, batching benchmark, worker parity,
actual World, real physics, Windows evaluator, or full native suite was run
locally. Hosted witness/fixture/reducer tests are separate qualification.

## Proposed integration ordering (do not install unqualified reference Lab)

1. Extract representation-neutral island capture from Registry::prepare_fragment
   so capture does not allocate a rigid slot. Keep exact nearest-island
   assignment, state/schedule, row-major tie and source digest. Compare the
   read-only witness to the legacy result; then remove duplicate extraction
   by factoring one implementation. Do not use a second authority.
2. Coordinator chooses an eligible destination capability and reserves real
   storage/geometry/occupancy under source and destination generation fences.
   The existing rigid path remains a control. No fallback may bypass refusal.
3. At the exclusive existing owner barrier revalidate complete source tuple,
   material/topology/geometry revision, pose/body/world identity, component
   partition and destination reservation. Commit destination only for actual
   debit; record partial successful prefix on exceptional failure. Exactly
   one authoritative inventory at every observable frontier. No retry on
   unknown commitment; quarantine or qualified forward completion.
4. Keep source and destination physical resources inactive/fenced until actual
   source geometry and destination installation are acknowledged; source
   retirement is distinct. Ack must bind transaction, owner generations,
   committed payload/geometry/mask digests and completed frontier. No
   predicted ack values or duplicate stepping. Reuse actual existing
   geometry/reabsorption protocol; do not step chemistry or consume time.
5. Rehome ingress fences, exposure records, local cell schedules, edit
   protection and conservative contact raster only at the real barrier.
   Source geometry is distinct from contact raster and edit footprint.
6. Bind A's native-debris carrier and B's lightweight fragment carrier to this
   one contract. No implicit transformation, no permanent duplicate ledger
   owner, no invented restitution or bonding law. If destination cannot
   preserve the tuple/state/interaction obligation, retain source.
7. Qualify actual World transfer and native/Rapier observations first, then
   deterministic batching with individual acknowledgements. Maintain 8 ms
   Main pump, 1..16 segments, one 1/60 semantic interval. Historical 22.37 ms
   serial round-trip/0.397..0.42 ms Rapier values are specific M4 recordings,
   not timings of this laboratory. Keep 16/16,384/65,536/512/1,024 coherent
   budgets and 32,768 terrain rectangles unchanged.

## Selection and downstream boundary

No final size threshold. #510 was 1..16 RedBrick -> Sand/Rust, an explicit
material transformation, not a general conservation control. Compare exact
rigid, micro and debris under registered shape, mass, pose, contact, chemistry,
capacity and cost domains. Preserve source on unavailable destination. Treat
jointed/constraint/actuator carriers and unsupported living material as
ineligible. Require physical bonding law before independent particles can
promote to a coherent object. Hysteresis/residence may prevent oscillation
but never force physically ineligible conversion. Native material authority
continues chemistry; A/B need actual Acid/Fire/Lava routes. Temperature is a
numerical state, not energy. Future thermal energy extension belongs to the
thermal programme. Preserve current capture/save contracts; refuse unsupported
live multirepresentation continuation. Pending transfers and generation
history must be captured with World and mechanical frontier if future save
support is admitted. Larger-region and vehicle ownership require separate
qualification, no clipping or capacity increases.

## Synthesis readiness

Freeze sibling A and B sources; authenticate adapters and actual physical
domains; run the common corpus and retain all adverse records. Then implement
the shared Registry extraction, bounded real destination reservation and
actual native debit/credit plus physical receipts. Close real 16-body
capacity, mixed split, interruption, repeated destruction and moving-parent
controls. Extend reducer to independently authorized source/sink and
transformation events, schema/receipt validation and physical oracles. Run
full native normal/sanitizer/MSVC/worker parity and actual physical specimens;
measure matched populations and p50/p95/p99/worst. Only then prepare source-
matched extracted Windows evaluator and Astra+3 final synthesis.

This branch is an independently reviewable partial donor, not production
admission or a complete multirepresentation ownership substrate.
