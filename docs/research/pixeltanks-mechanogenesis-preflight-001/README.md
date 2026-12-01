---
title: PIXELTANKS-MECHANOGENESIS-PREFLIGHT-001
status: Historical
document-kind: audit
scope: Source reconciliation and authored contact conversion; Draft/HOLD
last-reviewed: 2026-12-01
---

# PixelTanks Mechanogenesis preflight

Successor: #841. This is a preparation union, **not a qualified combined vehicle**.
No mainline merge or owner physical acceptance. No new scheduler, material IDs,
terrain owner or fourth vehicle architecture.

## Pinned ancestry

| Input | Exact revision |
| --- | --- |
| Accepted main (includes #821 and #822) | 164d58671994f3ef797cf9920a4490521cf1bf8f |
| Common donor base | 2e8d81dd9510657e537e52a6e9e493e9576bf89c |
| #818 Genesis | efb81e15cd0924641a8635500d431eaddd5bc838 |
| #829 Track Lab | 27c29d97586a46f79909aaaaec9075670a47b47a |
| #831 Machinery Lab | d21ebc4fcaa43fc83298b4ef7549246d12fe913c |
| #831 actual Genesis merge base | 170a962f5f89a31f16fed8eb39b0db1f69643926 |
| #832 Terramechanics | b0b7afca6c696c4dffa62f9294d906233494bca1 |

The preparation commit retains all four frozen donor heads as additional
parents. Each donor's actual tree delta is applied to main (machinery against
its actual earlier Genesis merge base). Non-overlapping blobs and modes are
retained byte-for-byte. Eight shared paths require explicit resolution:
Makefile, four documentation navigation/corpus paths, two subsystem documents,
and the Genesis runtime. Preserve the Devcruft clean inventory and include the
new mechanical test outputs. Preserve all donor retrieval additions and
historical exclusions. The machinery runtime patch was applied to its original
base to reproduce the exact donor source before applying it to final Genesis.
It retains the default equipment factory, private continuation candidate,
strict native receipt handling and typed retired-array replacement.
No other donor executable source is replaced except the contact seam and tests.

## Interface and migration map

| Responsibility | Existing surface | Integration decision |
| --- | --- | --- |
| Body, per-space scheduler, occupancy | godot/scripts/pixeltanks/pixeltanks_runtime.gd; pixeltanks_physics_bridge.gd | One existing owner; no new Rapier version; preview occupancy, equipment receipts, contact exchange, final sample, native tick, coupling, colliders, one bridge step. |
| Contact arbitration | godot/scripts/pixeltanks/pixeltanks_vehicle.gd::_contact | Preserve nearest valid native/rigid support, native material friction, assembly exclusions, granular bearing suppression and equal/opposite reaction on dynamic support. |
| Selected track law | godot/track_lab/models/raycast_track.gd::step | Capture all pre-step contacts first, unilateral support and finite load/force/power traction; use donor hill-hold and bump stop. Returned rows are observations, NOT additional forces. |
| Existing sampled mode | pixeltanks_vehicle.gd::_sampled_track_tick | Existing inertial belt law retained for reference. Add opt-in adapter first, then promote only after matched tests. Do not map old serialized mode silently. |
| Native terrain | native/experiments/terramechanics/lab.hpp::TerrainLab; native/include/cybersand/mechanical_terrain.hpp | Same World, one owner, between ticks, prepared bounds. Replace legacy apply_track_contacts bulk push only when terrain owner is admitted. Do not run both paths. |
| Implement and cargo | godot/scripts/machinery_lab/machinery_runtime.gd and equipment.gd | Use existing factory seams and generation/bucket request receipts. Retain native material/state/temperature; refresh targets before each owner advances; refuse inadmissible receipts before next clock step. |
| Persistence | Genesis restore_state, machinery subclass, TerrainLab save_state | Private candidate; strict paired native checkpoint + terrain metadata, reject wrong owner/generation. Release external hooks/tethers explicitly, retire constraints first. No opaque solver caches. |

## Executable contact seam

The native Contact struct is moved unchanged into contact.hpp, so the value
conversion can compile independently of World. track_contact_adapter.hpp
accepts up to 24 typed TRACK-LAB rows from a single vehicle (12 stations);
the host supplies the native-support witness from Genesis arbitration.
Both half-load rows become one contact, with summed load and out-of-plane
width; the longitudinal length is projected to world x. The signed
belt_speed-relative_speed, not the dimensionless slip ratio, is converted
from cells/second to Q8 cells/tick at exactly 60 Hz. Direction uses tangent_x.
Load scale is an explicit authored coefficient; there is no SI calibration.
Dynamic or non-native supports do not become soil contacts. Duplicate,
unpaired, discordant, invalid and out-of-range batches fail closed before
mutation. Output order is station order, regardless of row order.

Locally compiled the exact three independent seam files with GCC C++20:
32 checks passed at -O2 -Wall -Wextra -Werror, and 32 checks passed
under ASan/UBSan. These are value-only tests, not Godot/native World qualification.
Verified published Git blob identities:

- contact.hpp: 3a5066c23a61dccbd95894c82557681cbd0b533f
- track_contact_adapter.hpp: 6ccc99a8b4dd355f8632ec6482f7642c5fe794f9
- test_track_contact_adapter.cpp: 5bcc7b30937da69ccac0a8d3babc9529aca43c21

Make target: `make pixeltanks-contact-projection-test`. The native runner includes
the projection test and an additional matched World conservation specimen in
test_lab.cpp (authored; not executed here). The latter compares projected
versus directly authored Contact over 64 calls, actual cell relocation,
bounds, exact material/state/temperature inventories and final geometry.

## Remaining implementation for Astra

1. Adapt the selected raycast law through Genesis _contact, preserving
   native material-bearing arbitration and reaction forces. The Track Lab
   implementation currently queries only its own Rapier proving ground; do
   not plug it directly into the native World. Preserve Pump/Unweight,
   Brace, ride, ballast, trim and payload release; use actual assembly mass.
   Tune explicit finite force/power with donor matched baseline first.
2. Wire typed contact rows into one native TerrainLab owner associated with
   the existing World. Mark source/epoch/step and native-support witness
   before projection; validate prepared region and global per-tick/fleet
   work budget. The seam is not yet a Godot binding. Decide native feedback
   conversion separately; use complete prior-phase feedback only, and do
   not apply returned forces twice. Existing per-contact caps do not by
   themselves bound four-machine aggregate work. Guard overlapping stations
   and multi-vehicle history ordering. Handle tiny loads and footprint
   quantization calibration. Do not recover under loaded contacts, and
   preserve explicit work/history-limited statuses.
3. Integrate the machinery subclass/factory in the real Workshop candidate
   and exercise one tracked excavator on Sand. Keep original Workshop
   defaults until opt-in candidate has qualified. Verify cargo conservation,
   reaction, blade locality, winch refusal and constraint retirement.
4. Produce matched grade, low-speed, brake, slip, moving-support wake and
   native rut specimens; retain all five Track Lab alternatives and known
   failures. Differential side commands in this 2D side profile do not
   establish yaw. Do not promise downhill regulation from prior evidence.
5. Requalify full integrated source: native optimized/sanitized, Linux and
   Windows, generated class cache/source publication, actual combined
   graphical evaluator, both large-world orientations, offscreen fleets,
   exact source and runtime receipts, owner portable Windows package.
   Existing donor evidence remains tied to its own source. Do not claim
   the combined tests have run or a playable combined tracked-terrain-
   machinery specimen exists yet.

No production defaults, material IDs, pinned Rapier binaries or physics
architecture are changed by the new adapter. Genesis and laboratory
workflows are retained; their frozen request/qualification boundaries may
require fresh requests for the combined source.
