# ENVIRONMENTAL-VEHICLE-CONVERGENCE-PREFLIGHT-001

**PREFLIGHT PARTIAL — TARGETED MECHANICAL OR ENVIRONMENTAL ENGINEERING REQUIRED. Draft/HOLD.**
No mainline merge, Ready promotion, runtime publication, or physical owner acceptance. This increment is stacked on the exact #886 publication head, not a union of the three vehicle branches.

## Source custody and baseline

See [source-register.json](source-register.json). Exact Git compare confirms independent ancestry; #886 has 287/255/255 commits since the respective vehicle merge bases. The historical qualified application source is distinct from the boat and tank documentation heads. Candidate003 of #886 reports 82 extracted cases passed; final publication run 47233146435 was still in progress when inspected. Original vehicle qualification is historical, not cumulative. The local environment lacked Godot and direct repository checkout access; the new GDScript is source-authored but **NOT-RUN**. No package or new timing result exists.

## Compatibility atlas

| Family / exact source seam | Existing selected-owner path | Remaining obligation |
|---|---|---|
| #816 `pixelboat_controller.gd::advance`, `pixelboats_persistence.gd` | #886 Forces.boat accepts original controller wrench and resolves body-origin offset vs COM; existing Water specimen | Preserve compartment/flood/ballast and hydro wetness, equipment impulses, actual native displacement; supported reconstruction before migration |
| #860 `pixeltanks_runtime.gd::step`, `pixeltanks_physics_bridge.gd::apply_packet` | #886 Forces.virtual_contacts uses actual ray contacts and bounded reciprocal point impulse; native boom separately | Existing direct crawler/equipment advance and raw native prepare/tick/apply order must be replaced by one authoritative interval, retain exact 24-station / 48-relocation and soil/cargo custody; no second traction reaction |
| #861 `aircraft_rig.gd::advance`, `atmosphere_runtime.gd::advance/sample` | #886 Forces.flight emits individual surface forces plus residual control torque; native material glider supports damage/fragment continuation | Donor sets constant total force/torque and direct body velocity correction: translate, don't add a second delivery. Preserve completed-host weather tick and actual geometry/property updates, full cargo/fragment/cohort identities |
| #886 `mechanical_interval_session.gd`, `mechanical_consumer_adapter.gd` | Existing bounded owner, sample-ticket, private plans, roster/generation and actual native receipt fencing | Native material payload adapter for mixed vehicle kinds; no competing owner |

## New independently selectable increment

- `godot/scripts/environmental_vehicle_batch.gd`: one small value-composition adapter combining existing marine, virtual-contact and flight translations at a single prepared frontier. Unique consumer body identity; whole combined envelope validation; no physics advancement or native mutation. Existing owner/adapter authenticate delivery. No new universal vehicle schema.
- `godot/tests/test_environmental_vehicle_mixed_segmented.gd`: actual-engine intended specimen with three dynamic bodies, one fixed ray support, one native World, one dynamic owner. Cases use 1/2/4/16 solver segments, a dry control, one-time impulse, per-segment actual velocity/angular response ledger, stale ticket/duplicate body refusal, natural retirement. Actual Water supplies wetness; the ray support is authored, atmosphere analytic. The native payload remains empty: NO proof of hull displacement, native terrain support or cross-vehicle material custody. No native save support is asserted.
- `tools/rapier_production/qualify_environmental_preflight.py`: opt-in wrapper for the original production application's source-bound staging, pinned runtime checks, logs and terminal marker validation. It selects only the new case and cannot constitute full package qualification. No changes to original registry, workflows or default application routes.

Run on a clean exact checkout, with materialized retained LFS files, verified selected engine and original backend manifest (optionally exact native candidate manifest) using the same arguments as `qualify_application.py`, except `--cases`:
```sh
python tools/rapier_production/qualify_environmental_preflight.py --godot PATH --rapier-build MANIFEST --expected-build-source ec3755372b78ab6929c86492b8e2a9eeeb3cfe52 --expected-source "$(git rev-parse HEAD)" --output build/environmental-preflight
```
On Windows supply the equivalent exact SHA. Run the original registry separately. Preserve natural exits, raw logs, source/runtime identities, assertions, and negative controls. A parse/import failure is a failure, not a skipped pass.

## Common environmental and lifecycle contract

Native World owns terrain, Water, material and semantic time. Production owner owns mechanical advancement, commands and observations. Each consumer plans only from an adapter sample after prepare; aggregate all plans and submit once per segment. Recompute forces with the actual segment delta, never enqueue the same sustained load at idle and again per segment. Discrete impulses apply only once; finite actuator energy/effort requires explicit supported segment. Completed interval increments the shared weather clock once, while per-segment air samples use consumed time. Support reaction is explicit external or same-point reciprocal, never both. Offset is relative to body origin; torque about captured COM, with residual torque only. Preserve native cell coordinates, velocity in cells/time, mass and inertia in existing model units; no SI calibration claim. Geometry/property revisions and generations fence all effects; a consumed segment cannot be rolled back. Any new partial failure must hold for explicit disposal/replacement, not pretend success.

For native mixed occupancy, require one roster/geometry publisher and one receipt ledger. ObjectShard attachment owns coherent cells; a detached member must be admitted through a dynamic roster before mechanical commands; retire/reabsorb with acknowledged quantity exactly once. Native liquid solver capability differs by family; Salva is separate and future coupling must prevent double reaction/liquid ownership. Terrain/material/atmosphere views must carry World generation and completed time; thermal and botanical state are future read-only compatibility references. Keep material IDs, laws, ordinary save format, Structures-off default, 32,768 rectangle cap, 8,388,608-cell envelope.

## Performance baseline and gates

Historical #816 Long Coast 1024H x 8192W hosted source: native-only 56.157 Linux / 72.510 Windows steps/s, full headless route 11.988 / 14.743 semantic steps/s. These are different workloads. #860 final Windows source: 6,163-turn long route; 48 native Sand cargo cells in ordinary Quarry and 39,943 retained. #861 final source: 29 cases each platform, not a throughput measurement. #886's original 82 rows are a mechanical predecessor, not a new baseline. The mixed test records wall microseconds and both counters, NOT FPS; no new measurements yet. Future matched grid: 0/1/2/4/8 logical vehicles and separate member counts, 512x512 through 8,388,608 cells, 1/2/4/6 native workers, cold/settled/active liquid/vegetation/fragment workloads, p50/p95/p99/worst and RSS. Measure native, mechanical segment, simulation time and graphical frame clocks independently. First optimization candidate is batched sampling/submission; no performance gain claimed before matched run. Keep native/Rapier pools distinct.

## Prioritized obligations / Astra allocation

| Priority | Source and evidence | Correction and required qualification | Owner |
|---|---|---|---|
| P1 | #886 new mixed test not run; #886 final publication pending at inspection | Authenticate final runtime, run mixed case and original registry on Linux/Windows, retain failure and natural exit | Principal |
| P1 | #816 original hydro/flood ownership not carried by force-only translator | Adapt actual native sample/response, distributed point buoyancy, exact compartment Water, cargo/anchors, wet/dry/grounding and original route/save gates | A marine |
| P1 | #860 step directly advances crawler, native raw tick and apply_packet | Single interval and shared dynamic roster; preserve finite traction and native soil/excavation/cargo accounting, original slopes/route/fleet/reopen/537-assertion natural exit | B tracked |
| P1 | #861 rig writes constant wrench, direct velocity corrections | Move to Forces.flight and completed weather; prevent duplicate force; actual geometry/mass/COM/inertia and fragment admission; original 29 case source and extracted gates | C aerial |
| P1 | #886 material owner separate from empty-payload mixed specimen | Unify mixed occupancy and coherent custody; damage/separation/reabsorb with exact material inventory and post-separation contact | Principal + C |
| P1 | Native captures explicitly refused | Supported semantic assembly + native World/weather/cargo capture or explicit save refusal; no invented rollback/replay | Principal |
| P2 | Native boom and fixed-pin actuator already limited | Reuse finite actuator, verify loaded equipment, dynamic cargo, joint/anchor/winch lifecycle | B |
| P2 | No fresh performance campaign | Matched population, extent, worker matrix, instrument shared query/force/solver/native cost; no semantic shortcuts | Principal + all |
| P3 | Existing family workshops differ | Reuse existing catalogue/control/discovery and #886 workshop UI; mixed actual environment only after shared owner works | Principal |
| Deferred | Salva, thermal science, botanical dynamics, continuous streaming | Independently scoped compatibility contracts; no concurrent import | Future programmes |

No proven fundamental P0 blocker; no P0 clearance claim. P1 items are source evidence or unexecuted obligations, not newly reproduced failures. Specialist A/B/C respectively retain marine, terrestrial and aerial responsibility. Principal freezes common contracts first, integrates independently selectable donor commits, owns cross-consumer and structural continuity, runtime identity, performance and portable Windows evaluator. Do not merge donor branches wholesale. Use a future Astra Pro principal with exactly three specialists.

## Refresh and delivery

Resolve accepted main and each PR head with GitHub; record `git rev-parse REF^{tree}`, `git merge-base MECHANICAL VEHICLE`, inspect diff from old exact mechanical source to refreshed one, especially interval/owner/adapter, command frame and native source identity. Reapply only the additive commit onto a separately named new branch; preserve original evidence. Verify selected runtime manifests and original archive identities; run original registry and opt-in runner against new source, then family campaigns. Stop if provenance or ownership changes are unresolved. Never associate historical evidence with untested heads.

Capability disposition: existing separate family apps **implemented with historical qualification**; #886 representatives **implemented with historical qualification**, final publication unresolved at inspection; mixed adapter/specimen **experimental, NOT-RUN**; full vehicle coexistence, native mixed occupancy, actual structural continuity and shared persistence **incomplete**; Salva integration and streaming **deferred**. No unified workshop GUI, fresh performance campaign or Windows evaluator has been built. Packaging must wait for actual native mixed coupling and full source/extracted qualification. The new code provides a deliberately small integration increment and precise remaining P1 gates, not a complete Renaissance substrate.
