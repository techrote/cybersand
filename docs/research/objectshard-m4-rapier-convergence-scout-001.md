# OBJECTSHARD-M4-RAPIER-CONVERGENCE-SCOUT-001

**2 December 2026 — Draft/HOLD.** Source scouting and synthetic protocol donor, not an integrated runtime. Related #851, #863, #840, #838. The branch is intentionally based on accepted main, rather than making either principal a Git dependency or importing their evidence archives. No principal implementation changes or production publication.

## Exact source identity

| Role | Commit | Tree |
| --- | --- | --- |
| Accepted main / common merge base | 7b991938a2b66e3d82e062873eac654eada02282 | 0b031d490a90845bc3b0fa5c71f26d0eb70d3ec3 |
| ObjectShard #851 | 7d8dee034ef3411e3a45638b2c6488ed09273e9b | 699eca028ee4bd90d5650088af9664f47eacd9c2 |
| Rapier #863 | d95db7c36ece51126450d808ea800e7fa751ff2f | 98f34cd217da8a254d5a8233e450a65eb8ce58e6 |
| Rapier desktop publication | f041acc599ef20703e899c8d0a70b0dff75dde1b | d31bd7b5631db92d46764bfc6d71a6d5ab496cd9 |
| Rapier qualified application | 42d238f01da84b87838061343f34aecb57c8c981 | ec8d84878d6669612637e71e07a1aa924a1aea03 |

GitHub compare reports diverged, ObjectShard 364 unique commits, Rapier 134; common base is the accepted-main pin, not either principal head. Publication is 35 commits behind the Rapier head, application is 36 behind, both ancestor-only comparisons. Full paginated PR lists: 1,914 and 345 paths, 21 shared. Compare REST file list is capped at 300 and was NOT used for overlap count. The two PR heads matched these pins at intake. Recheck before any real integration.

Historical evidence is not transferred: #851 predecessor 3286d564 native PASS, coupled Windows reabsorption input and Linux population observation apparatus failures, ordinary Windows manifest failure, packaging withheld; successor six Python controls passed per PR, hosted gates pending at intake. #863 application 42d238f0 has 38/38 rows each platform, extracted hosted Windows PASS, MSVC 192 tests completed but lifecycle gate failed; published f041acc5 LFS/provenance not a fresh qualification of d95db7c3. No physical owner acceptance. See original PR bodies and exact-source ledgers. Donors #825/#826/#846/#850/#852/#854/#856/#857/#858 remain architectural/evidence references; this scout did not independently reread every historical donor or its artifacts.

## P0 — incompatible turn and roster contracts

ObjectShard [runtime 334–578](https://github.com/techrote/cybersand/blob/7d8dee034ef3411e3a45638b2c6488ed09273e9b/godot/scripts/object_shard_m4_runtime.gd#L334-L578) reserves disabled raw compound RIDs, authenticates native inventory commits and terrain revisions, activates bodies, grants a native motion lease BEFORE effect consumption, then calls Main's existing bridge step_interval(delta) with base 4 and maximum 16 solver segments per 1/60-second semantic interval; each completed segment is copied and native-acknowledged. Final ACK is the semantic/actor completion frontier. A native hold may be asynchronous across callbacks. No second solver owner is needed in the existing route, but the structural adapter independently mutates raw RIDs and terrain.

Production [owned session 92–247](https://github.com/techrote/cybersand/blob/d95db7c36ece51126450d808ea800e7fa751ff2f/godot/scripts/rapier_owned_session.gd#L92-L247) acquires an exclusive per-space lease, admits a nonempty fixed roster of in-tree RigidBody2D nodes and logical IDs, validates strict generation/sequence/target-step value envelopes (4096 records). [advance 248–312](https://github.com/techrote/cybersand/blob/d95db7c36ece51126450d808ea800e7fa751ff2f/godot/scripts/rapier_owned_session.gd#L248-L312) dispatches commands, super.step(), then publishes detached observations. [Main 2693–2750](https://github.com/techrote/cybersand/blob/d95db7c36ece51126450d808ea800e7fa751ff2f/godot/scripts/main.gd#L2693-L2750) performs preflight before native/actor effects and quarantines if exactly one manual step is not completed. ObjectShard [Main 2759–2795](https://github.com/techrote/cybersand/blob/7d8dee034ef3411e3a45638b2c6488ed09273e9b/godot/scripts/main.gd#L2759-L2795) instead starts the segmented interval and returns before actor completion.

Do not equate a semantic turn with a solver invocation, call inherited step_interval() behind the lease, run 4 full fixed steps, turn off ObjectShard displacement bounds, or attach a second owned session to the same World2D. Require principal-approved owner-controlled bounded interval extension: permit before effects, exactly one semantic effects/control admission, each segment time/roster/generation/receipt, independent actual solver step counter, native ACK before next segment, total admitted time 1/60, final semantic completion, sticky quarantine after partial mutation. Ordinary fixed-step route remains the one-segment specialization. Force/torque semantics under subdivided intervals need actual engine measurement; impulse only once, sustained force integrated over the admitted total duration, no blindly replayed wrench. Synthetic witness uses 16 exact integer time quanta solely to exercise the proposed ledger, not a proposed production time representation.

## Mechanical correspondence

| Operation | ObjectShard present owner | Production correspondence | Decision |
| --- | --- | --- | --- |
| Body creation | structural bridge reserve_body, raw inactive compound | initialize_owned fixed scene RigidBody2D roster; reconstruction stage | New live structural reservation seam or explicit whole-world transaction; not a command today |
| Identity and lease | native world/session/id/generation/body_generation + motion lease | per-space lease, session generation and logical ID | Bind both; production lease is exclusive; do not collapse independent epochs |
| Generation | native generation and body_generation | session generation, fixed logical slots | Stable mapping + per-member generation and revision; reject stale/reused mapping |
| Collider construct/replace | reserve_body/install_geometry; exact rectangles/readback | transactional terrain installer; private reconstruction stage | Reuse policy and allocation/readback; dynamic body mutation contract missing |
| Compound geometry | up to 512 rectangles/body; shape digest | rectangle/circle reconstruction, aggregate constraints | Do not silently approximate shape or truncate; preserve 32,768 terrain bound |
| Mass, COM, inertia | native inventory-derived authored values; _set_mass and readback | authored reconstruction, COM-aware native admission | Preserve native mass authority and readback; verify first-wrench readiness |
| Transform | raw body reads, recovery writes | detached observe, semantic reconstruction | completed observation; special guarded owner mutation for recovery |
| Linear/angular velocity | direct activation/rebase/readback | velocity command; published samples | ordinary translation possible only after generation binding |
| Force/impulse | Main native reaction path and structural bridge motion/recovery | impulse, force, velocity, sleep, torque and point commands | translate value effects, no double consumption; structural-native wrench delivery not yet demonstrated |
| Application-point torque | COM motion reference/rebase; native structural interaction | impulse_at/force_at world axes, offset from body origin; aggregate native moment | rebase exactly once; separate game-unit material conservation and approximate reaction |
| Native response | Main existing response, native owner ACK | immutable response receipts; preflight and dispatch | join response ID/owner/tick and segment phase; distinguish dispatched vs physical response |
| Sleep/wake | direct state; changed geometry wakes | sleep command, initialization preserves sleep | keep mutation wake, not ordinary acquisition wake; qualify support-contact refresh |
| Mechanical observation | capture_completed_main_step, raw RID reads | observe() deep detached publication | extend to structural members and per-segment completed receipts; no renderer pose authority |
| Occupancy publication | native accept_motion with exact pose echo and material domain | native COM-relative proxy geometry and body-origin publication | separate stable lattice origin vs COM; keep exact native motion domain; no proxy approximation |
| Shape mutation | install_geometry, parent changes before child, partial mutation quarantine | stage_transaction in private reconstructed World | live shared roster mutation and exact native ACK required; private staging not drop-in |
| Fragment admission | native promotion, disabled child reserve, revised parent, terrain installed, activate | private replacement and fixed slot roster | explicit member transaction preserving custody; no overlapping old parent/child collider step |
| Reabsorption | freeze static/no layer, native return, retire then terrain receipt | retirement and transactional replacement | preserve freeze/native return/removal order and no duplicate inventory |
| Transactional replacement | M4 barriers/worker owner + native inventory | stage_transaction and host-attested capture_frontier | shared host frontier including native pending, response/material pending, active segment |
| Quarantine | _hold, native refusal, motion recovery | Main sticky turn fault | distinguish safe preflight refusal from actual mutation and partial dispatch; no retry of consumed effect |
| Resource retirement | raw compounds/terrain + runtime shutdown | retained World2D, independent custody and retry | move retirement under production owner, retain world until both ledgers zero |
| Shutdown | world_replaced/shutdown and worker lifecycle | main-thread production teardown, retained custody | reject new motion, finish/refuse in-flight native ACK safely, independently drain resources |

[Structural bridge source](https://github.com/techrote/cybersand/blob/7d8dee034ef3411e3a45638b2c6488ed09273e9b/godot/scripts/object_shard_physics_bridge.gd) lines 153–347, 373–450, 477–640, 1199–1345. [Native World bindings](https://github.com/techrote/cybersand/blob/7d8dee034ef3411e3a45638b2c6488ed09273e9b/godot/native_extension/cyber_native_cell_world.cpp#L547-L733), [worker](https://github.com/techrote/cybersand/blob/7d8dee034ef3411e3a45638b2c6488ed09273e9b/godot/scripts/simulation_worker.gd#L1536-L2154), [production architecture](https://github.com/techrote/cybersand/blob/d95db7c36ece51126450d808ea800e7fa751ff2f/docs/architecture/rapier-owned-physics-sessions.md), [private reconstruction](https://github.com/techrote/cybersand/blob/d95db7c36ece51126450d808ea800e7fa751ff2f/godot/scripts/rapier_semantic_reconstruction.gd). Structural bridge install_geometry preserves lattice origin by v_new=v_old+omega cross R(COM_new-COM_old), wakes changed physics, reuses unchanged shapes and quarantines post-mutation invalid mass. Preserve these properties.

## Shared changed-path reconnaissance

All paths below are the full paginated intersection, not necessarily textual conflicts. For five core files the two GitHub PR patches were replayed against the exact common-base text (context and deleted lines verified), reconstructing exact pinned head contents. Main contains three intersecting/boundary-adjacent edit pairs around base lines 2664, 2679–2680; same-boundary insertions at 2664 directly compete, and the stepping replacement spans ObjectShard insertions. No intersecting edit ranges under the conservative insertion-boundary test in the other four exact replays. This is not Git's merge algorithm or compile evidence.

| Path | Resolution / evidence |
| --- | --- |
| .gitattributes | unify LFS/evidence rules, verify pointer handling |
| .github/workflows/gdextension.yml | unify exact-source/native qualification; no prior receipts relabelled |
| docs/README.md | unify index |
| docs/operations/cybersand-codex-development-handover.md | retain both programme boundaries |
| docs/reference/retrieval-corpus.json | regenerate/validate against merged docs |
| docs/reference/status-and-roadmap.md | preserve both HOLD dispositions |
| godot/.godot/global_script_class_cache.cfg | regenerate using exact engine import, don't resolve cache as authority |
| godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll | rebuild; binary from neither branch represents combined native source |
| godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so | rebuild |
| godot/addons/cybersand_native/runtime-provenance.json | publish only actual rebuilt runtime identity |
| godot/addons/cybersand_native/runtime-provenance.linux.json | same |
| godot/native_extension/cyber_native_cell_world.cpp | exact replay 22/10 edit blocks, 0 intersections; unify native extension entrypoints and qualify semantics |
| godot/native_extension/cyber_native_cell_world.hpp | unify binding/state declarations; textual status NOT_RUN |
| godot/native_extension/cyber_prepared_liquid_world.hpp | reconcile transient prepared-input/COM/ownership; textual status NOT_RUN |
| godot/native_extension/workbench_granular_coupling.inc | exact replay 1/11 edits, 0 intersections; qualify mass/COM and angular response with exact custody |
| godot/scripts/main.gd | exact replay 34/14 edit blocks, 3 overlaps; integrate owner turn state machine before effects |
| godot/scripts/physical_actor_session.gd | exact replay 7/9 edits, 0 intersections; adopt production retirement, preserve M4 partial-segment actor completion |
| godot/scripts/rapier_physics_bridge.gd | exact replay 7/45 edits, 0 intersections; adopt terrain allocation and refresh corrections; retire structural raw step access |
| godot/scripts/simulation_worker.gd | ObjectShard patch not returned; compare full exact trees; unify immutable native responses, native ACK and worker fences |
| godot/scripts/workbench_physics_bridge.gd | unavailable per-file patch in attempted replay; preserve production COM/sample rules, test M4 same-world motion |
| tools/ci/run_windows_godot_regressions.py | combine registrations without weakening retained failures; textual status NOT_RUN |

Paths without textual replay are NOT_RUN. No full repository merge-tree executed here: container Git network DNS unavailable, no local checkout or Godot. Use tools/objectshard_rapier_scout/preflight.py in an ordinary clone containing both pinned commits. It runs git merge-tree --write-tree without changing refs/index/worktree (creates unreachable Git objects), reports actual conflicts and identities; it is not run on the target repository in this scout. The API-only patch replay did not create a combined source tree.

Semantic conflicts even with clean textual merge: (1) exclusive lease versus structural raw RID authority, (2) exactly one solver step versus segmented interval/ACK, (3) fixed member roster versus promotion/fragments/zero-body draining, (4) dual terrain lifetime/ownership and old shape cleanup, (5) COM vs storage origin, (6) capture and save attestation, (7) native response replay/corrected motion/partial mutation, (8) actor completion and pause/single-step, (9) runtime provenance and ordinary regression. Principal decisions: owner interval extension and force lifetime; raw vs scene member representation; in-space mutation transaction vs full replacement; shared terrain resource custody; native/physics cross-identity and capture frontier.

## Qualification and performance plan

| Witness family | Required actual-engine evidence |
| --- | --- |
| Acid separation and initial motion | native cell/state/quantity ownership, reserve disabled, terrain revision, active production member, actual step and movement |
| Point reaction and repeated corrosion | actual angular response with mirrored/centred negative controls; no duplicate immutable native response; native/geometry revisions |
| Geometry mutation | mass/COM/inertia, shape readback, lattice-origin velocity continuity, actual wake; inject allocation/readback failure |
| Fragment/reuse | disabled child until parent revision ACK; stale generation rejection, no extra solver step or duplicate inventory |
| Terrain/body collision and Water | terrain revision, exact material accounting, no tunnelling guarantee beyond selected tested envelope, approximate reaction explicitly scoped |
| Sleep/wake and obstruction recovery | actual contact and wake; bounded motion constraints; no step after native refusal; later legitimate recovery with a matching receipt |
| Reabsorb/replace/shutdown | freeze before return, remove then terrain receipt, replacement while pending refuses; retained World2D/RID custody and cleanup controls |
| Ordinary Workbench | Structures disabled, one-step route, current accepted tests, save/readback unchanged, 32,768 rectangle bound |

Run matched legacy #851 and owned experimental route with identical fixture, native workers, backend/runtime and semantic tick count. At 0/1/3/6/12 live bodies (and actual supported caps), active/sleeping mixtures, repeated corrosion, recovery, mutation, retirement and ordinary Workbench, record actual solver segments per tick, native/step/flush/ACK/copy/install durations, p50/p95/p99/worst, timeouts, memory/retained resources, observer cost and semantic ticks/s (not FPS). Capture raw evidence and negative controls; compare native semantic invariants, not unjustified exact Rapier trajectories. Production historical Linux owned/legacy median 0.962160, cumulative/main 0.960684, worst 0.897734; published PR reports reduced publication calls and noisy whole-turn ratios. These are predecessor measurements, NOT intersection data. No new performance, physical or runtime measurement.

Candidates to retire only after real parity: duplicate raw completed-state reads, structural direct step calls, separate terrain collider registry/cleanup, repeated generation/identity lookup and refresh where provably unchanged. Keep native domain refresh even when rigid geometry unchanged; keep all ACK/custody and recoveries until measured equivalence. Other consumer branches are requirements, not imported.

## Synthetic executable witness

`node tools/objectshard_rapier_scout/frontier_witness.mjs`

26/26 assertions/specimens passed in a JavaScript isolate using exactly the functions published in this file. Model only: lease exclusivity, stale/duplicate/late receipts, partial quarantine, ordinary and segmented completion, detached capture, synthetic promotion/reabsorption exact cell ledger, geometry revision and analytical COM/torque controls. No Godot, native World, Rapier, Acid, Water, collision, sleep or hardware executed. Model uses external fixture observations, no claim they are actual engine receipts. It cannot validate true source integration or force lifetime. No claim of production patch or mechanical authority.

## Ordered admission recipe

1. Complete #863 and owner qualification, then separately #851 cumulative qualification; keep both HOLD until explicitly accepted.
2. Refresh pins, verify merge base and complete file overlap, run merge-tree, preserve history and evidence. Start a NEW isolated actual integration branch on accepted production Rapier, not this documentation donor.
3. Implement reviewed exclusive structural-member and interval protocol under owner; retain ordinary single-step path and add actual owner/receipt negative controls before ObjectShard adapter.
4. Port native authoritative transaction/coupling and COM conventions; stage terrain and dynamic geometry, guarantee material ACK and parent-before-child. Reconcile Main/worker/actor scheduling and release custody.
5. Compile exact combined native/backend sources, rebuild manifests and desktop libraries, run intersection and full ordinary/native regressions on Linux/Windows; reject stale LFS and partial evidence. Execute matched performance and save/identity/retirement campaigns.
6. Package separately, independently extract Windows evaluator, record physical owner acceptance (Windows 11 / 5600X / TITAN RTX, 1920×1080). No automatic merge or Ready. Re-audit both programme heads for changes since pins.

Preserve Godot 4.7, addon 0.35.2/Rapier2D 0.35.1 and cooperative deferred-BVH correction; native World authority, explicit material ownership, separate worker pools, Structures off by default, existing material IDs and saves, rectangle limit. No 0.36.1 migration, thermal renaissance, or vehicle imports.
