# RAPIER-BACKEND-REPAIR-001 — selected-backend candidate (Draft/HOLD)

## Scope and exact identities

Base accepted main `7b991938a2b66e3d82e062873eac654eada02282`. Architecture authority #825; production admission #840. Donor #836 at `fa3236fffa1688b6f087eba8373586bc7341ea79`.

The selected addon is v0.35.2 / `172c66f5a88bf1164c2b8cf2d775ed889edefd75`, core rapier2d 0.35.1. The immutable selected build lock remains `third_party/rapier-bvh-build.lock.json` and the desktop selection remains `godot/third_party/rapier2d.lock.json`. All four variants use the existing cooperative deferred-BVH join, the same locked dependency graph, Rust 1.98.0, Godot 4.7, features and release overrides. The Web release libraries are unchanged. This is a candidate, not a runtime pin update or a reproduction claim about byte-identical release artifacts.

## Corrective change

Selected addon source [set_shape and remove_shape_idx](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_collision_object_impl.rs) (blob `eb098da26fbeb7df3960926cfe734342b0fa686b`) removes the previous resource's owner, changes the slot ID, then adds the owner to the **previous** ID and constructs the collider from the old copied record. The subsequent transform setter resolves the new slot's shape ID, potentially hiding the error in a one-shot replacement footprint. Resource edits notify the owners of the edited shape; free_rid also enumerates the resource's owners. A replacement resource with no recorded owner therefore cannot reliably notify or retire its attached slot.

Patch `patches/addon-0.35.2-shape-replacement-ownership.patch` re-reads the slot immediately after ID assignment. It changes one file, three lines, no new API. It preserves the previous owner removal, disabled flag, local transform, collider filters, wake and mass-property paths. The source hunk was matched exactly against the pinned upstream blob; The paired Linux/Windows run 46779729934 established 90/102 control and 102/102 repaired, including both new replacement cases and cooperative-join tests.

## Second corrective change: permanent object retirement

Selected source [free_rid](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/servers/rapier_physics_server_impl.rs#L2555) destroys a collision object and removes its logical ID but leaves the shared resource owner references registered. Space detachment intentionally preserves logical attachments; permanent object deletion does not. `patches/addon-0.35.2-retired-object-shape-owners.patch` unregisters one reference per attached slot after physics teardown and before ID retirement, preserving disabled and shared-slot reference counts. The cumulative `ownership-repair` variant applies both source patches; `shape-repair` retains only the first patch for attribution. No map sweeping, schema change or new API. New actual-engine fixture exports one persistent shared shape through the existing `StateManager2D` JSON API, while cycling 32 real bodies/areas (two slots each) through attach, detach, reattach and free. The valid live/detached count is two references for the churn object plus one for the anchor; after permanent retirement only the anchor should remain. Record exact owner maps plus creation/free and step durations. Source-confirmed defect hypothesis. The initial expanded runs exposed an apparatus error: the export format must be a string (Json), not an integer. Those failures are retained; the corrected fixture must establish the actual retirement result.

## Applicability and residual-defect register

| Finding | Selected backend status | Disposition |
| --- | --- | --- |
| 0.36.1 nested compound anchor lost during removal | Selected 0.35.2 uses independent per-slot colliders, already passed donor Linux 90/90 | Do not backport newer compound implementation or cumulative patch; retain original fixture. |
| 0.36.1 excluded-child stale handle and refresh | Different implementation; donor selected runtime passes initial placement, resize and one-shot replacement | Protect original behavior. No transfer of newer compound helper. |
| Selected 0.35.2 replacement ownership | Source-confirmed old-ID registration; new resource edits and retirement not tested by donor | Candidate patch; paired new fixtures. |
| Permanent body/area RID retirement | Owner map references not removed on free in selected source | Second candidate patch; actual StateManager export and repeated resource custody fixture. |
| Immediate queries | Selected space_flush_queries flushes callbacks; it has no space_update_queries API. Queries consume broadphase, and ray fallback only covers empty tree | Retain existing contract. Measure pre-step observations, do not pretend flush or positive step is query-only refresh. Separate overlay investigation required. |
| Pending joint edits | Core 0.35.1 raw snapshot pending queues can be omitted; donor experimental patch changes opaque wire layout | Hold; no application save schema or opaque snapshot changes. |
| CCD cache | Donor reproduces 1→0→1 CCD substep sequence in raw core; selected addon caches settings at startup | No constant-setting addon failure proven. Retain witness, investigate separately before adoption. |
| 0.36.x zero-dt deferred tree | New early return absent in selected core | Not applicable. Preserve selected cooperative receive. |
| Query-only collision step | Donor shows events/contact changes and joint filter divergence | Do not use as neutral query refresh. |
| General coupled liveness, broader workload, mass/inertia, actual Web build, synthesis compatibility | Not established by this first patch | Explicit residual qualification; no promotion. |

## Reproduction

Fresh external workspace and fresh output directory, Python 3.12, Git, Rust 1.98.0 and pinned Godot 4.7 console executable. Use Linux x86_64 or Windows x64. On Windows supply the console executable, not the GUI process. Example:

```sh
python research/rapier-backend-repair-001/build.py --variant selected-control --workspace /tmp/rapier-control-source --output /tmp/rapier-control-build --godot /path/to/godot
python research/rapier-backend-repair-001/build.py --variant shape-repair --workspace /tmp/rapier-repair-source --output /tmp/rapier-repair-build --godot /path/to/godot
python research/rapier-backend-repair-001/run.py --godot /path/to/godot --library /tmp/rapier-control-build/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so --output /tmp/rapier-control-observations --label selected-control --library-origin source-build --expect selected-control
python research/rapier-backend-repair-001/run.py --godot /path/to/godot --library /tmp/rapier-repair-build/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so --output /tmp/rapier-repair-observations --label shape-repair --library-origin source-build --expect shape-repair
```

For the cumulative candidate, use `--variant ownership-repair` and `--expect ownership-repair` with fresh build and observation directories.

The Windows library name is `libgodot_rapier.windows.x86_64-pc-windows-msvc.dll`. The existing builder's exact dependency lock and cooperative-join regression harness are reused in a separate research copy; no changes to its historical provenance inputs. The new runner adapts #836's 15 original cases and adds two new replacement lifecycle cases (enabled/disabled) and one repeated owner-retirement case. The requested worker labels 1/4 are repetitions for the selected addon, which does not expose the newer thread-count setting. They are not worker participation evidence.

The strict matrix gate expects the historical 15 cases positive for all variants, the two replacement cases positive only after patch one, and owner retirement positive only after patch two: 15/18 → 17/18 → 18/18 per request/repetition set. Six repetitions per case per variant. These are **registered expectations, not results**. A runtime failure or missing/malformed receipt is not a passing negative. Preserve raw output, exact built runtime hashes, lock and source identities.

## Integration handoff

#840 may consider the narrowly scoped shape ownership correction only after independent runtime qualification and application compatibility. Do not copy the 0.36.1 cumulative patch into 0.35.2. Do not replace selected libraries, modify ObjectShard, reopen architecture selection or mark the candidate Ready.

## Follow-up boundary campaign

The cumulative fourth variant `boundary-repair` introduces an explicit `space_update_queries` operation. It rebuilds a temporary query-only collider/BVH view outside the serialized PhysicsObjects, without advancing the authoritative space, consuming events, waking bodies or modifying its broadphase. Any mutable world access invalidates the view. This is opt-in; it is not a claim that existing direct-space calls always refresh automatically. Full clone/rebuild cost is a design tradeoff and must be measured before production admission.

The core CCD patch invalidates derived fixed-target state at the scene-edit boundary even when no CCD substep runs. A constant-setting tiny-positive-step witness supplements the donor's setting-switch witness. Both live and restored trajectories are retained; raw-core behavior alone does not prove an addon-level failure.

Pending island events are detected by a read-only core predicate. Serialized StateManager capture is refused while the queue is pending, including serialization of cached state; the caller must capture after an ordinary completed authoritative step. No hidden step, queue drain, opaque wire-layout change or application save schema edit. This is a safe serialized-capture boundary, not arbitrary pending-state snapshot serialization or a guarantee of all other pending-state categories.

Sleeping-body tests compare direct mass/COM/inertia and actual torque response after resize, transform, disable, enable, replacement and removal against freshly constructed equivalent bodies. Do not add a speculative mass patch unless execution demonstrates a defect.

Run 46786815018 launched the four-variant expanded apparatus. New fixtures cover fixed/dynamic immediate queries and snapshot neutrality, pending pin edits, sleeping mass properties and constant-setting CCD. Raw-core failure and malformed apparatus output must remain failures. The subsequent workflow preserves compiled artifacts independently of a raw-core witness failure and runs RID qualification when a build receipt exists.

## Coupled comparative performance

`coupled.py` executes the unchanged #825 workload probe and manifest from detached 98e8bd06eca11b4ef47d6bad99cc9492c37f1d15 using the same-host ABBA order (control, candidate, candidate, control). Every original workload is run at one and four native World workers, plus 32/256-body legacy controls. Two repetitions per variant/profile, full warmup and measured-step census, sampled semantic trace comparison, raw logs and results, phase median/p95/p99/max, semantic transaction throughput, setup and teardown. The build and engine identities, pinned native provenance and donor source custody are verified; the temporary backend is restored before the final custody gate. No production runtime or provenance file is rewritten in Git. A changed trace disqualifies direct timing attribution. No performance improvement, process-RSS retention, actual solver worker occupancy or physical owner acceptance is inferred from this apparatus. Both OS jobs use their own paired host; timings are not compared across OS.

The new campaign is not qualified until the actual jobs finish and their raw evidence is reviewed. Keep Draft/HOLD.

### Measured controls and oracle correction

Linux artifact 15559293862 (run 46786815018, selected control) establishes the original fixed and dynamic query staleness in six observations each, and the raw-core CCD defect even with the substep setting fixed at 1. All three unchanged-target controls blocked the body at -2.565; all six edited-target controls passed through to approximately 0.005 in the live world, while the restored world blocked at -2.565. The Godot addon constant-setting witness also passed through (warm -500 px, gap -499.5 px, final +0.5 px versus target -250 px).

The first extended apparatus retained a negative retirement export diagnostic (transient JSON map keys after detach) and an overstrict immediate public sleeping-state check. The selected source's get_state(SLEEPING) returns cached active state; this is not a proof that the internal shape-change wake failed. The corrected retirement fixture performs an ordinary positive detached step before full JSON serialization and verifies the live, detached, reattached and retired maps, including an exact accumulating negative signature. Mass qualification uses the analytical rectangle mass distribution and parallel-axis inertia plus real torque response and fresh-body parity, both after integration and in an added pre-step impulse test. Immediate wake-report and post-step active state observations remain explicit. No mass patch is justified by the earlier matching values.

The pending capture fixture now also tests cache serialization before and after the live edit is consumed: a cached pending snapshot must still be refused, a completed cache must match the direct binary capture. The core CCD oracle requires exact serialized continuation when the target is correctly blocked. New scaled query cost cases use 32/256/1024 static objects, twelve batched transform/refresh/step iterations each and 32 sampled point/ray/shape triples per iteration. Godot static allocator readings are not process RSS or Rust allocation totals; refresh and integrated physics step timings are distinct operations.

### Source-bound requalification without redundant recompilation

The runtime inputs have not changed since the first four-variant build. The reference `53f66a81b3f59a7a28ad80cc6585b767555673fa` / run 46786815018 is retained with its original negative fixture logs. `reference-builds.json` pins the exact approved current runtime-input blobs; `reuse.py` selects reuse only when every input matches and every platform artifact exists and is unexpired. Manual dispatch always builds fresh. Reuse verifies the original manifest, actual Godot and library bytes, lock, patches, cooperative-join source and raw CCD exact continuation, preserving the original source identity. Current RID fixtures execute anew, with separate current apparatus identity. Any changed input, missing artifact or failed provenance gate cannot masquerade as a fresh successful build. Coupled jobs distinguish build source from apparatus source. Query-scale rows use 80-pixel vertical separation to avoid adjacent ray intersections.
