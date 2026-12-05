# Windows lifecycle and readiness synthesis 003 — Experimental / Draft/HOLD

Independent branch from the exact #928 diagnostic source `e23a95ee4d1512bdafff601abffe28948917877d` (tree 5be81e68c0183b02d8a92c5e03d5ee232e4f92fd). No change to #921, #928, #913, #905, #927, main, official production engine selection or deadlines.

## Recovered causal evidence (2026-12-05)

Eight downloaded original ZIPs matched the published SHA-256 and passed ZIP CRC checks. The scope is archived evidence, not a fresh execution. The original artifact IDs, sizes/digests and sources remain attached to their runs.

- [47432105505](https://github.com/techrote/cybersand/actions/runs/47432105505), artifact 15895485917, c3ea90b9211d8ea2a4b4b8bcff999d2a80029feda2f9900a68b1ecb52677495f, 212 members. 192/192 direct controls; 15/15 extension-bearing imports AV; 3/3 empty imports natural zero. Strict import custody refused generated UID/tilde DLL additions; CDB PermissionError. No attribution from this run.
- [47434484977](https://github.com/techrote/cybersand/actions/runs/47434484977), artifact 15901612326, 6bca1bca8a623423c713b240f049dd45552a924598bfc03fa3873296a7ec16d8, 233 members. Independently verified all 224 import/primary log SHA-256s. Baseline 97/100 natural passes, 3 post-footer AV; patched 100/100 natural passes. Both builds 9/9 extension-bearing imports AV and 3/3 empty imports zero. Strict import custody still refused; generated additions separately classified. Source-built diagnostic pair, not official engine equivalent.
- Baseline debugger receipt subject **primary** (historical lifetime-script.gd): second-chance AV at RefCounted::reference+0xf / SafeNumeric<unsigned int>::conditional_increment, called via Ref<GDScript> constructor from GDScriptLanguage::finish+0x75, ScriptServer::finish_languages, Main::cleanup. CDB exit 0 is debugger exit, not a natural application pass. Candidate debugger subject **minimal_import**, timed out at 300.125s; no attributable stack. Do not equate minimal editor AV with this primary causal stack.
- Exact upstream #120976 adapted patch (source-pinned Godot 4.7, no version migration) from [donor b778adce79138d0002dc5abc881d3f29a1efb8bf](https://github.com/techrote/cybersand/commit/b778adce79138d0002dc5abc881d3f29a1efb8bf) is separately adopted as an experimental patch under tools/ci, SHA256 3de8850319203aeb467224ddb1a7a6a99af0d688b734faee3bdf657d4866a579. It makes GDScript shutdown retain references during list traversal, separates clearing and cancellation, and detaches dangling instances. This is the actual existing corrective candidate; no claim that application-specific World retirement is the causal owner. The 3-to-0 result is suggestive, not statistically decisive, and candidate editor failures remain.
- [47421083303](https://github.com/techrote/cybersand/actions/runs/47421083303), original artifact 15893509000, 5c942808685898d6cb873181405f65e49348ed338bfa2223519439f62b3480d5, 1427 members. Historical source 275ce1ec65d49c14a1e04f49f9bb6092b2bd8289/tree 3714d12205a50a876113d2f78d27bc481ca5ca2d. Natural exit 1; one predicate call, 92.817769s elapsed, pending serial 1, consumed serial 1, request 0, generation 1, tick 0. Two assertions failed. Other two original session repeats passed (52.550s / 44.906s first readiness; snapshot serials 3077 / 2624). Not AV, not process watchdog.
- [47421083348](https://github.com/techrote/cybersand/actions/runs/47421083348), original artifact 15893635377, 7aab558faeb5a1c270973062db44d26a183d9e46bf58f99038b154ee2d3c38ea, 1770 members. Windows original deferred paint failed naturally, first readiness 69.401s, one process frame, pending 1 / request 0. Linux original passed. Installed Windows jobs skipped. Preserve both failures.
- [47470564925](https://github.com/techrote/cybersand/actions/runs/47470564925) control, [47470699043](https://github.com/techrote/cybersand/actions/runs/47470699043) traced: both three hosted jobs passed. All 3 deferred paint + 3 Engine Lab processes per arm/platform passed. Windows archives 15912290087 / 15911893436; Linux 15912091381 / 15911491950. No original failure reproduced; diagnostic-only success. Different hosted allocations. No ownership change.
- Windows retained native runtime 0fa95cd8b99501b8f428e659d9ec679fce33e969531b50a74b3d4a58df6ba4e8; Rapier b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7. Historical lifecycle cohort instead native 55c2a2ac2af4acbb4314eb89f7dcba35ff4cc69c8ec87552b0daf1b7d9658bcd. No cross-runtime admission.

## First-request phase reduction

Elapsed seconds from main queue return for first entry. All traces show generation 1/request 0 -> actual native apply request 1/generation 2 -> publish -> Main observes and installs. No trace drops in the six Windows and six Linux traced fixture logs. Windows total per-process trace emission 62.527–109.112 ms; not total process overhead.

| Windows fixture | Dispatch | Applied | Snapshot publication | Main observation | Longest pre-observation Main gap |
|---|---:|---:|---:|---:|---:|
| Paint 1 | .005 | .413 | .425 | 47.982 | 47.959 |
| Paint 2 | .009 | .442 | .458 | 44.415 | 44.397 |
| Paint 3 | .016 | .467 | .480 | 45.000 | 44.982 |
| Session 1 | .008 | .417 | .432 | 44.359 | 44.348 |
| Session 2 | .016 | .466 | .479 | 46.533 | 46.522 |
| Session 3 | .003 | .409 | .424 | 48.433 | 48.414 |

Paint gap is process_return -> physics_enter; Session gap queue_lab_return -> physics_enter. Reopened Windows session observations .689/.709/.690 seconds; Linux first entry observations .491–4.180s. Linux native publication .418–.452s for first entry. Native preparation is not the dominant delay in the successful specimens. Original failed specimens lack these traces; the inter-frame gap is a strong hypothesis, not proof of shader compile or failure causation. No readiness correction is justified yet.

## Independent executable increments

1. Preserve the actual Godot diagnostic corrective patch as a separately adoptable, source-pinned experiment; replay the exact retained EXE/PDB pair on a fresh hosted allocation rather than spending another hour rebuilding it. Authenticate donor, engine source/tree, source blobs, patch, candidate blob hashes, archive and each EXE/PDB. Original 100+100 primary, 24 minimal imports and official historical preflight retained. Separate bounded CDB primary and minimal import captures so one family cannot pre-empt the other. No natural exit waived. Build replay is not new build qualification. Prior failed run remains failed.
2. Add an opt-in eight-pair draw-boundary trace to the inherited #928 scalar traces. Register the new branch for the unchanged focused Windows/Linux fixture populations and watchdogs. Main-thread callbacks only, explicit signal disconnect on exit; no extra sleeps or altered readiness/paint predicates. Under safe rendering mode pre/post boundaries can attribute a gap to draw, but missing markers or a gap outside draw do not establish render causation. New diagnostic fixture identity, not an application correction.
3. No production-native change or engine migration. All new hosted results are NOT RUN until read back; no source-matched installed evaluator or physical acceptance. Further application change requires actual failed trace or verified causal mechanism. Replay is a diagnostic correction experiment, not an owner runtime.

Handover: desktop principals may review the exact engine patch and historical primary stack but must not select the patched diagnostic engine, waive editor imports, or treat the focused readiness runs as full admission. Web principal should preserve its independent renderer/lifecycle qualification. No shared native ownership path is modified here.
