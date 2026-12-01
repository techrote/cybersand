# ObjectShard M4 delivery closure 002

Disposition: standalone frozen delivery PASS; integration and owner acceptance HOLD. No production runtime replacement, Ready transition, merge, or default enabling of Structures.

## A. Immutable delivery

- Frozen app: 86294ac0de4c20865a9faea40289db3f21e92c1e; tree e3f4ce2461317cbad89a30b7f14e20b412dc0a64.
- Native build commit: ecc9ed6f2aef8e171b1d36ddcad678080f9470db; source-bound runtime observation confirms the frozen application identity.
- Original PR checkpoint remains 5b24b77d59fca3893a20defb04e50022a4dd036a.
- Standalone replay [run 46766368863](https://github.com/techrote/cybersand/actions/runs/46766368863), job 143068027250: completed success. [Receipts](https://github.com/techrote/cybersand/actions/runs/46766368863/artifacts/15551414292), outer ZIP SHA-256 b6401047392b5f7cfcc324b630cbbe9b86945a38850bf940654c2330d08b125a.
- This session downloaded that receipt ZIP, independently matched its SHA-256, checked all ZIP entry CRCs, matched all eleven focus/import log hashes, matched the runtime-modules JSON SHA-256, and compared the embedded and separate FOCUSED-QUALIFICATION records. EXTRACTED-QUALIFICATION confirms complete_archive, correct commit/tree/archive/manifest, passed, no failures, original authenticated bytes unchanged, physical_owner_evaluated=false.
- Five shipped scene launchers, verifier, and collector each returned 0 without timeout. Ten selected graphical cases plus import completed naturally with no error/skip/timeout. Checks: constraint bridge 710; motion recovery protocol 97 (explicitly value-only); completed sample 110; resilience fire 12805; resilience 4694; coupled recovery 340; small fragment chain 8471; sparse parent motion 6223; same world physical chain 49; disabled input 11. Total 33510; failures 0. Do not substitute the historical updater campaign's count (33514).
- Native Windows PowerShell discovery/hash control passed, actual live process module enumeration errors 0, owned GUI process terminated and environment restored. Exact expected/packaged/observed module digests agree. The independent replay does not constitute owner acceptance.

| Artifact | ID | Inner ZIP / manifest SHA-256 |
|---|---|---|
| [Complete evaluator](https://github.com/techrote/cybersand/actions/runs/46399185005/artifacts/15370195935) | 15370195935 | d1f07d319eb61896a89d34d1cfdd9749807c6afaaa69cf24bfa3fd699648384c |
| [Compact update](https://github.com/techrote/cybersand/actions/runs/46399185005/artifacts/15370255748) | 15370255748 | 1f8382c531650ce267e36f20ec2d6403b90e06c7e8a7ebd3ebddaada1ce2f2c8 |
| [Sequence-17 prerequisite](https://github.com/techrote/cybersand/actions/runs/46302121611/artifacts/15329478878) | 15329478878 | producer 7c247eb927c474c33d4fb7fd9e16697e3b959f67 |
| Target manifest | — | b5eefcdd7b40c394356cc7bca429aab93df0ec5d6e505c4ce8617015e8ec7714 |

Original evaluator/update/prerequisite artifact metadata verified non-expired; source identities match. Complete evaluator outer artifact digest 1ba8c442c95096ef3afcb0a08be15dd4ffd5d064d77b77704c9385005f15471a. Update outer digest 5b3d3c4c36b035172926459a1ff81f5170d3388701692e340a75929d6039407a. Prerequisite outer digest 357f6514d8bab840d143f686b27ee3e116b8a5422a10b5a3e24fe4cd480949a4. Historical updater replay [run 46406432789](https://github.com/techrote/cybersand/actions/runs/46406432789) and [receipts](https://github.com/techrote/cybersand/actions/runs/46406432789/artifacts/15373512892) remain intact. No fresh native compilation was warranted.

| Actual runtime | Verified SHA-256 |
|---|---|
| Godot 4.7 GUI | b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8 |
| Godot 4.7 console (focused engine) | d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c |
| CyberSand native Windows DLL | b35a6104c413db8afea625600f93692c684cadca81fbec6e0157ff34282760d7 |
| Rapier Windows DLL | b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7 |
| App-local VC runtime | d5e4d9a3e835fa679450145d6a7d94e36573a509317111904d9b3712c30d9066 |
| Native provenance JSON | 0ff684b9d4a2f6a475e79b4ae24914170a639fee00300444b01828432692d566 |

## Acid: distinguish chemistry from physics

Frozen source: native/src/world.cpp (KernelReadCursor::visible, approximately L269) makes transient obstacle cells appear Wall; Acid rule (approximately L4162) rejects Wall, Empty and Acid targets. native/src/object_shard_coordinator.cpp::advance_chemistry (approximately L2307) handles limited admitted shard-local transitions; ExposureKind in native/include/cybersand/object_shard_coordinator.hpp has WaterExtinction and FireIgnition, no Acid adapter. This is a demonstrated source-level material-ownership limitation, not evidence of missing Rapier collision. Geometry activation/install and parent/child synchronization explicitly enable collisions, wake changed bodies and order parent geometry acknowledgement before child activation. Actual post-severance contact must still be witnessed.

Isolated test commit dbd4ec4d21065ff91b7fbe2e4ab12d51ae479bef adds godot/tests/test_object_shard_m4_acid_severance.gd. Reconstructed grounded Wood-neck Acid releases use ordinary native material input, record completed physical boundaries, actual collider contacts, geometry/identity and wake, pose progression, post-promotion Acid adjacency, separately authored Cut and native inventory. This is not the exact historical owner specimen nor an active-parent Acid-induced split; no unsupported chemistry success is inferred. Test-only workflow commit a5474f225ca82a299ba96f7f51abffa8e0ce0634 authenticates and reuses the same immutable Windows archive, runs the new probe in a disposable extraction, restores the original test-free payload and retains diagnostic receipts. Push-scoped campaign committed; completed execution not yet independently established. No production chemistry correction attempted. Fixture needs runtime verification and evidence of contact opportunities before admission as a general regression. If actual collider failure is reproduced, isolate its exact transition; do not relax receipts. Post-promotion Acid chemistry requires an explicit owner- and generation-fenced native transfer/reaction contract, not removing the Wall sentinel or mutating the visual raster.

## B. Reconcile only future integration candidate

Current accepted main 164d58671994f3ef797cf9920a4490521cf1bf8f (Gardening #821, Devcruft #822), merge base 2e8d81dd9510657e537e52a6e9e493e9576bf89c. Frozen source diverged 27 main-side / 263 frozen-side commits. Compared 46 main-side changed paths against PR #797's 1713-path changed-file inventory: three intersections. This is a changed-path comparison, not a completed Git merge-tree or semantic qualification.

| Overlap | Base blob | Main blob | Checkpoint blob |
|---|---|---|---|
| tools/build_native_extension.sh | ccf8c7ef9779c6a6eede0181ede1f692a3ab0355 | ee083d56d966afb9b7e0448e3394afbe64bf9737 | 40f4bcb23eb6f5e437a345864e35f756c4f4c79b |
| tools/build_native_extension_windows.sh | 40fe8aecce6c0d9ecb4d6e314e4d283275fb0875 | 4749eb6294dfabed35bc270116f046b3cb684656 | 0ef95a9261354ffb3a3e5c5943a739d10beca2bc |
| docs/operations/local-build-and-validation.md | 10c0fbf0038e04a22a59873fad7244b6bfef9be5 | 31680a2039b31d36f2b51f8063623c7cd17b1ed3 | 8a231bcf29092402c0ffe6d3c94d902f18b7b74a |

Proposed overlapping-path resolution is current-main-reconciliation.patch (1debed04d71325b3f3944bed3475738be041a2d5). Exact unique-context composition and reverse checks against all three source versions passed; generated diff replay matched reconstructed text. Both build scripts preserve all three ObjectShard sources while accepting main's dependency-root .git guard. Documentation preserves both M4 and the updated main build/validation material. Patch not applied, shell-tested or compiled. Future merge should retain all other main-only files and reconcile the new source tree; do not apply only the patch and describe that as full main integration. Re-pin main at actual admission. Pending #845 CI custody and #848 save integrity are not accepted main and were not absorbed.

### #838 and #840 compatibility seams

Respect [#838 handover](https://github.com/techrote/cybersand/issues/838#issuecomment-7328156437) and [#840 handover](https://github.com/techrote/cybersand/issues/840#issuecomment-7328832138). No unfinished donor absorbed.

- World lifecycle (#815/#800/#797): invalidate/publish coherent generation and World epoch, fence motion/poll completion and retire all old structural ownership and main-space colliders before synchronous old-World destruction. Test ordinary replacement and Restore under outstanding physical/native receipts; no duplicate steps or stale worker work. Prepared admission must preserve authored-start vs runtime state boundary and save integrity.
- Transient masks/Wave: compose actor and ObjectShard obstruction without losing either owner; preserve coordinate/resident bounds and correct invalidation on movement, rebuild and retirement; W3/W4 compatibility explicitly revalidated against converged oracle and actual transitions. No globally weakened mask semantics to support Acid.
- Quantity transitions: preserve both donor histories, including #800 world_quantity.inc edge 4ff7dd56d93d389cb3451dae82619edf0934d2bed5703ce673e1a5d95310d489 -> 7c9fe1be85ae43d1be57b144ea631f0832f9bfbf23d2231dcc3e868c431eee97 (source 6fedc4f448fa4bd11c0ff5a3ba445af3d133c2ab). #797 also changes world_quantity.inc/world.cpp; preserve parallel chain/protected ancestry. Record a reviewed, exact new transition anchored to completed combined source in a subsequent commit, not a self-referential commit or flattened chain. Rerun parity, material conservation and compatibility verifiers without lowering acceptance.
- Rapier: Main-owned physics, native World material authority, generation/body generation/geometry revision/digest fencing, exact completed physical receipts, bounded displacement, connected-group recovery and existing-contact departure. Preserve geometry-before-activation ordering and backend shape/mass/wake readback, no synthetic progress. Keep rectangle cap 32768 and Structures OFF.
- Performance: rerun multi-body accepted-step/native-step versus rendered callback measurements after warmup; compare same scenes, settings and hardware. No semantic acceleration by dropping receipt work or retiring live bodies. Preserve actual backend/native custody and report pending/completed work separately.
- Packaging: integrated source will require its own native-input/provenance binding, exact qualified DLLs, Windows and Linux normal/sanitizer/platform regression coverage, feature compatibility, real physical chains and standalone extracted package replay. Reuse binaries only where authenticated inputs justify it. Do not transfer frozen qualification to a new tree. Retain all failed attempts, source ancestry, artifact digests and final receipts.

## C. Owner acceptance

Owner must physically evaluate frozen evaluator on Windows 11, Ryzen 5 5600X, TITAN RTX, 1920x1080: startup, default-off Structures, original tower, creation/editing, Acid severance, Lava fragmentation, dense Water, post-fragmentation interaction, Pause/Resume/Restore, multiple bodies, sticking/corrective motion, responsiveness and shutdown. Record both material erosion and rigid contact separately. Hosted tests are not a substitute. Full integrated candidate requires new qualification after converged source and owner acceptance; PR #797 remains Draft/HOLD.

Next evidence needed: complete/inspect acid investigation, classify actual contact vs material-ownership gap, review the small overlap patch against then-current main, wait for explicitly accepted convergence changes, qualify their exact combined source. No automatic admission or M5.
