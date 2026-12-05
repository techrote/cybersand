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

ObjectShard [runtime 334–578](https://github.com/techrote/cybersand/blob/7d8dee034ef3411e3a45638b2c6488ed09273e9b/godot/scripts/object_shard_m4_runtime.gd#L334-L578) reserves disabled raw compound RIDs, authenticates native inventory commits and terrain revisions, activates bodies, grants a native motion lease BEFORE effect consumption, then calls Main's existing bridge step_interval(delta) with base 4 and maximum 16 solver segments per 1/60-second semantic interval; each completed segment is copied and native-acknowledged. Final segment ACK completes the physical interval and permits exactly one actor completion; it does **not** yet complete the coupled native tick. Main publishes the final actor/equipment sample, submits `complete_motion` under the exact lease, receives that ACK, then waits for the required native tick publication before another interval. A native hold may be asynchronous across callbacks. No second solver owner is needed in the existing route, but the structural adapter independently mutates raw RIDs and terrain.

Production [owned session 92–247](https://github.com/techrote/cybersand/blob/d95db7c36ece51126450d808ea800e7fa751ff2f/godot/scripts/rapier_owned_session.gd#L92-L247) acquires an exclusive per-space lease, admits a nonempty fixed roster of in-tree RigidBody2D nodes and logical IDs, validates strict generation/sequence/target-step value envelopes (4096 records). [advance 248–312](https://github.com/techrote/cybersand/blob/d95db7c36ece51126450d808ea800e7fa751ff2f/godot/scripts/rapier_owned_session.gd#L248-L312) dispatches commands, super.step(), then publishes detached observations. [Main 2693–2750](https://github.com/techrote/cybersand/blob/d95db7c36ece51126450d808ea800e7fa751ff2f/godot/scripts/main.gd#L2693-L2750) performs preflight before native/actor effects and quarantines if exactly one manual step is not completed. ObjectShard [Main 2759–2795](https://github.com/techrote/cybersand/blob/7d8dee034ef3411e3a45638b2c6488ed09273e9b/godot/scripts/main.gd#L2759-L2795) instead starts the segmented interval and returns before actor completion.

Do not equate a semantic turn with a solver invocation, call inherited step_interval() behind the lease, run 4 full fixed steps, turn off ObjectShard displacement bounds, or attach a second owned session to the same World2D. Require principal-approved owner-controlled bounded interval extension: permit before effects, exactly one semantic effects/control admission, each segment time/roster/generation/receipt, independent actual solver step counter, native ACK before next segment, total admitted time 1/60, final actor completion, lease-bound complete-motion receipt, independently observed native tick, and sticky quarantine after unproved partial mutation. Preserve the existing exception for a proved reversible native displacement refusal: a bounded swept recovery may correct the already-completed segment and submit a native correction under the same lease with no additional solver time; only the exact accepted corrected pose and committed contact-history receipt can continue. Recovery is not replay of commands or physics. An acquired native permit whose mechanical preflight later changes also needs a reviewed cancellation/release seam proving zero effect and zero physical consumption; the existing leased control list has no explicit cancel-motion operation. Never use complete_motion to forge a no-work completion. Ordinary fixed-step route remains the one-segment specialization. Force/torque semantics under subdivided intervals need actual engine measurement; impulse only once, sustained force integrated over the admitted total duration, no blindly replayed wrench. Synthetic witness uses 16 exact integer time quanta solely to exercise the proposed ledger, not a proposed production time representation.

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

Paths without textual replay are NOT_RUN. The Git merge-tree command was separately exercised on two disposable synthetic repositories/scenarios using Git 2.47.3: conflicting edit returns 1, disjoint edit returns 0, HEAD and working tree unchanged in both. These are CLI controls only, not a run of the full Python preflight on CyberSand. No full repository merge-tree executed here: container Git network DNS unavailable, no local checkout or Godot. Use tools/objectshard_rapier_scout/preflight.py in an ordinary clone containing both pinned commits. It runs git merge-tree --write-tree without changing refs/index/worktree (creates unreachable Git objects), reports actual conflicts and identities; it is not run on the target repository in this scout. The API-only patch replay did not create a combined source tree.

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

34/34 synthetic specimens passed in a JavaScript isolate, including re-execution of the exact published updated module function bodies at 1c7edc2b1a369d47d47bbea4a9a23eb7d13ab1d5. The first 26-specimen model is retained in f9bf21fc21b9b4d00b352404b81aa7b8da3505d2; successor distinguishes pre-dispatch planning, actual receipt, bounded proved recovery, final actor completion, complete-motion ACK and later native tick. Model only: lease exclusivity, stale/duplicate/late receipts, partial quarantine, ordinary and segmented completion, detached capture, synthetic promotion/reabsorption exact cell ledger, geometry revision and analytical COM/torque controls. No Godot, native World, Rapier, Acid, Water, collision, sleep or hardware executed. Model uses external fixture observations, no claim they are actual engine receipts. It cannot validate true source integration or force lifetime. No claim of production patch or mechanical authority. Synthetic proof flags and integer time quanta are deliberately not implementations of real swept geometry, native contact history or floating time integration.

## Ordered admission recipe

1. Complete #863 and owner qualification, then separately #851 cumulative qualification; keep both HOLD until explicitly accepted.
2. Refresh pins, verify merge base and complete file overlap, run merge-tree, preserve history and evidence. Start a NEW isolated actual integration branch on accepted production Rapier, not this documentation donor.
3. Implement reviewed exclusive structural-member and interval protocol under owner; retain ordinary single-step path and add actual owner/receipt negative controls before ObjectShard adapter.
4. Port native authoritative transaction/coupling and COM conventions; stage terrain and dynamic geometry, guarantee material ACK and parent-before-child. Reconcile Main/worker/actor scheduling and release custody.
5. Compile exact combined native/backend sources, rebuild manifests and desktop libraries, run intersection and full ordinary/native regressions on Linux/Windows; reject stale LFS and partial evidence. Execute matched performance and save/identity/retirement campaigns.
6. Package separately, independently extract Windows evaluator, record physical owner acceptance (Windows 11 / 5600X / TITAN RTX, 1920×1080). No automatic merge or Ready. Re-audit both programme heads for changes since pins.

Preserve Godot 4.7, addon 0.35.2/Rapier2D 0.35.1 and cooperative deferred-BVH correction; native World authority, explicit material ownership, separate worker pools, Structures off by default, existing material IDs and saves, rectangle limit. No 0.36.1 migration, thermal renaissance, or vehicle imports.

## Supplemental exact API and donor ancestry evidence

The M4 same-world runtime [lines 159–310](https://github.com/techrote/cybersand/blob/7d8dee034ef3411e3a45638b2c6488ed09273e9b/godot/scripts/object_shard_m4_runtime.gd#L159-L310) supports an **empty actor roster** by initializing the base Main bridge, then adopts the shared space with 16-body/256-terrain-chunk limits. Production `initialize_owned` explicitly refuses an empty RigidBody2D roster. The production Workbench bridge extends the owned session and configures only existing actor-rig members. No actor rig means Main may retain a plain base bridge even when the owned flag is specified; a structural-only space must have an explicit owned admission, not a dummy actor.

Exact function-set comparisons (both pinned full texts):
- ObjectShard-only on base bridge: initialize_empty_workbench, shared_space, current_physical_collision_roster, release_hard_surface_shapes_to_material_owner, step_interval, manual_step_seconds.
- Rapier-only on base bridge: hard_surface_install_failure, terrain_resource_accounting, _retire_terrain_resource, _release_terrain_resource, _valid_terrain_rectangles, _create_hard_surface_shape.
- ObjectShard-only on Workbench bridge: pack_material_motion_sample.
- Rapier-only on Workbench bridge: initialize, production_owner_active, step.

Thus adding M4's step_interval to the merged base would create an inherited stepping seam outside current owned advance/publication unless deliberately owner-fenced. Do not replace it with several full fixed_delta() calls. The native worker [lines 1839–1925](https://github.com/techrote/cybersand/blob/7d8dee034ef3411e3a45638b2c6488ed09273e9b/godot/scripts/simulation_worker.gd#L1839-L1925) increments a monotonic lease under its mutex and only accepts matching leased motion, constrain and complete controls. Complete-motion admission binds the final actor sample and cutoff effects, not simply a boolean. The model uses a scalar monotonic lease high-water mark, not an unbounded replay set.

All related donor PR heads were queried, then compared against their principal. Ahead/behind refer to principal relative to donor.

| Donor | Exact donor head | Relationship | Ahead / behind |
| --- | --- | --- | --- |
| #825 | 98e8bd06eca11b4ef47d6bad99cc9492c37f1d15 | diverged from #863 | 166 / 6 |
| #826 | 396396da9728e91a994d0881b568bd3eb600d3b8 | diverged from #863 | 166 / 4 |
| #846 | 78ebe913ffc90481b4dd3771a5215ef00e3ad599 | diverged from #863 | 139 / 4 |
| #850 | 58fd48665d9af24c09a448087f8ab44a20047f3c | ancestor of #851 | 109 / 0 |
| #852 | 9698891ebf902cbacf8adff538f3752b347084d0 | ancestor of #851 | 117 / 0 |
| #854 | c6c5a7c50bf7ec787e2fbf28c8facc0e4809e16e | diverged from #863 | 166 / 12 |
| #856 | 9a34a2041fe9dd3b0f72eb8a0c7fc2df5458f520 | diverged from #863 | 134 / 15 |
| #857 | e0e67d195b9773f8afc9db8e2a734d27c72fd027 | diverged from #863 | 166 / 12 |
| #858 | dc6ddb39eab889b654915554e05e80f66926aa25 | diverged from #863 | 166 / 61 |

Rapier donor adoption is not the same as Git ancestry; do not merge these complete donor heads again on the assumption that they're missing. The diverged counts are source-history facts, not an assertion that equivalent transplanted code is absent. The #825/#826/#854/#857/#858 comparison base is 2e8d81dd9510657e537e52a6e9e493e9576bf89c, #846 base 164d58671994f3ef797cf9920a4490521cf1bf8f, #856 base accepted main. #850/#852 are actual ancestors as expected.

## Runtime pointer and manifest inventory

Read actual LFS pointer text at the two principal pins and Rapier publication. ObjectShard and Rapier differ in **all four desktop library OIDs**, even though both specify the same selected backend version line. All four Rapier pointer OIDs are unchanged between f041acc5 and d95db7c3. Native OIDs and byte sizes agree with their respective committed JSON manifests; binary bytes were not downloaded or hashed here.

| Library | #851 pointer SHA-256 / bytes | #863 pointer SHA-256 / bytes |
| --- | --- | --- |
| Native Windows | 43867b3772f3095639f04a0ba6c803bcd071179bcaabfa6ee291c120b0e37ad2 / 7363584 | c8d97999ef811e5f589d50e065f986502e7db1bf12cf9914c3a6cc41b69af99d / 6904832 |
| Native Linux | 9e1d895197132a4c9ab440e57c866380e1289a2c8f43aacf367b31ec21ba5f56 / 6179216 | dec571b820bdb921c879e4936e58df041307b05745d9ce9b3c30f1692ec5103c / 5633856 |
| Rapier Windows | b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7 / 9987072 | 8bf9958cee3d5eeaa57ed7ffce3f49f45f0dfd425f33acb06d44a8952dce46bf / 9985536 |
| Rapier Linux | 566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a / 117275416 | e6649698c9be4d1f137026b83244c7527e9671150fc95c06f8853f3d75724778 / 117217976 |

ObjectShard committed native manifests still refer to source/build 7c247eb927c474c33d4fb7fd9e16697e3b959f67 (tree 0ec5027547e506010ce4da909b4dcbeb4a87a594, historical run 46302121611). Rapier native manifests refer to 8ff43e35fb03c53ec469dced2e7cd9b66a006e41 (tree f8eacf2d23da53dbe12a66c1996602acea505a00). Current Rapier manifests at d95db7c3 additionally reference application source **994b5fcdfe7b2ca43ae21211fae38a1dc8956c35**, hosted run [46863998301](https://github.com/techrote/cybersand/actions/runs/46863998301), reported ok, whereas the original publication manifests reference 42d238f0/run 46849176866. These are manifest claims bound to their recorded application source, not fresh final-head or physical validation by this scout. The older source qualification stays historical. Exact combined-source native builds and actual selected backend provenance are mandatory.

## Actual-engine negative boundary probe (NOT_RUN)

`tools/objectshard_rapier_scout/probe_pinned_owned_roster.gd` is an independent GDScript fixture for the pinned Rapier checkout. It stages a private World2D with one real registered scene body; probes empty roster rejection; adds an isolated raw compound-like RID intentionally outside the registered roster; uses ONLY the production owner.advance() to integrate; compares raw body motion against detached publication IDs; and verifies unknown-member commands refuse without consuming a step. Checks absence of step_interval at the pinned production base. This is a negative capability witness, not a proposed production bypass, and never attaches to a live application space. Exit 0 means expected current gap reproduced; it is not an integration PASS. All cleanup is local to the fixture. No Godot available here; script syntax/engine execution NOT_RUN.

In a disposable clone/worktree with exact Rapier source, materialized selected runtimes and an imported Godot project, copy the probe to godot/tests/probe_pinned_owned_roster.gd and run:
```sh
godot --headless --path godot --script res://tests/probe_pinned_owned_roster.gd
```
Do not register as an ordinary passing production test. A successor owner may legitimately invalidate these expected-gap assertions. Record engine/runtime hashes and exact checkout identity independently; probe prints bridge/owner/test SHA-256 values and actual diagnostic facts. Remove the copied script after the experiment.


## End-of-scout drift and qualification receipt correction

During this independent scout, #863 advanced by two commits from the experimental pin d95db7c36ece51126450d808ea800e7fa751ff2f to **86499bdab5bb281b8eae8b338675f9d3fcb87b26**, tree **addabd20237401dba4802dd509dbb89e65f9ec54**. #851 stayed at 7d8dee034ef3411e3a45638b2c6488ed09273e9b at the recheck. GitHub compare of the updated principal still reports diverged from common accepted main, 136/364 unique commits. Full PR changed paths 348/1914, still 21 shared. No experimental source pin was silently advanced.

Nine changed paths in the two-commit delta: owned session, architecture/operations docs, observation-demand regression and its development receipt, application test registry, MSVC retirement documentation, MSVC runner and test. No M4 shared file changed. The substantive consumer impact is demand-driven flattening: the owner copies completed value arrays at each frontier, builds the flat ten-field representation on first observe(), and retains detached copies. New observation_statistics() counts actual materializations. The development ledger records the first aliasing attempt FAIL (three assertions) and corrected 236-check observation-demand and 321-check publication-frontier PASS, plus other local focused passes, not fresh final-head hosted qualification. A segmented consumer needs a real observation per acknowledged segment or an equivalent detached per-member observation; measure actual read cadence and first materialization in the transaction cost. Do not claim skipped flattening benefits a consumer that necessarily reads every segment. The single-step and fixed-roster gaps are not resolved by this delta. Re-run the negative boundary probe and interface mapping when principal completion settles.

The second commit tightens explicit current Job retirement seals in MSVC process custody. Windows execution is required, as its commit says.

Independent metadata check of [46863998301](https://github.com/techrote/cybersand/actions/runs/46863998301), the newer application run embedded in both current native manifests, showed Linux job success; Windows job **FAIL** at step 15 "Assemble and execute the exact-source portable Windows evaluator"; independent archive review **SKIPPED**. Earlier Windows actual-engine registry, graphical workshop/Workbench, committed runtime verification and custody steps succeeded. Thus a manifest's application_qualification.ok is not full evaluator qualification; do not reinterpret this run as a successful new portable delivery. The earlier 42d238f0 application/extraction result remains its own scope. No fresh full-system or intersection qualification inferred.
