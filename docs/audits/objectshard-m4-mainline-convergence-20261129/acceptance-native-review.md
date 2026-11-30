---
title: ObjectShard M4 acceptance closure — native correctness and structural integrity
status: Historical record
document-kind: audit
scope: Independent original-backed native acceptance disposition for application 7c247eb; physical and delivery acceptance remain separate
canonical-for: []
last-reviewed: 2026-11-30
related-documents: [acceptance-closure.md]
---

# Pro Specialist 1 — native correctness and structural integrity

**Disposition: NATIVE ACCEPTANCE RECOMMENDED. Structural LeakSanitizer qualification is satisfactorily resolved. No native P0 or acceptance-blocking P1 was found in this review.** This is the specialist's final native disposition, not physical owner acceptance or permission to bypass the other mission gates.

Reviewed application: `7c247eb927c474c33d4fb7fd9e16697e3b959f67`, tree `0ec5027547e506010ce4da909b4dcbeb4a87a594`. Principal branch observed at `0973a8103a671cdf716884f6b88fa296a1a740be`; accepted main observed at `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. Generated runtime publication and later evidence-only commits are separate identities. No native/Godot implementation edits, builds, CI dispatches or branch mutations were performed by this specialist.

## Structural leak qualification: complete supplemental observation

The [retained-binary LSan v3 run 46327180098](https://github.com/techrote/cybersand/actions/runs/46327180098), [job 141548572470](https://github.com/techrote/cybersand/actions/runs/46327180098/job/141548572470), completed successfully at observer commit `8178c6d0bbbc103cf3ddd7dc7430206ce32b2ad0`. Its original [artifact 15336233969](https://github.com/techrote/cybersand/actions/runs/46327180098/artifacts/15336233969) was downloaded. Its 3,121,444 bytes independently hash to `91aed44f47c04913a5ab09e78935bd8c7c1ef24c7ddb57c6d68024f3aa11d922`, matching the original upload log; all 777 ZIP members were retained for review.

This is real execution of the seven exact retained executables from sequence 17's [structural-native artifact 15326858341](https://github.com/techrote/cybersand/actions/runs/46302121611/artifacts/15326858341), not a new application build. The original producer archive has 139,903,084 bytes and SHA-256 `26582a80ab0fe7d07fcd3f3ce7f6be3feb25394623a6de075d8776ebf180e038`. The observer verifies every original source/summary/binary identity before execution. The specialist independently matched all 134 retained source files byte-for-byte against Git blobs at application 7c247eb, rehashed the original input and summary records, checked observer source against its exact commit, and inspected the original per-process stdout/stderr, process receipts and loader receipts.

| Retained executable | Actual complete count | Natural exit | Elapsed seconds | Exact retained SHA-256 |
|---|---:|---:|---:|---|
| storage | 13,672 checks | 0 | 0.116 | `27f3071bdc8e1a17de3c3fb4b0277afa00e666a3230cbae5a55bdc65e3f12602` |
| contact | 81,255 checks | 0 | 0.067 | `767b905085d4010406b562d8a7679234f3786ef3f03bf4d6cf8d6e7111a4303d` |
| coordinator | 9,989 checks | 0 | 22.173 | `9b88feee1d9f3408b7a6a2e74313ced6c87c336207930ece0edf7189647c11e4` |
| admission | 28,092 checks | 0 | 2.072 | `a0991abc474dec963828b4d599d7159e07d3cfd8d5bd4865f49c0e933e15226a` |
| external Fire | 3,689 checks | 0 | 1.220 | `6b583643cc12ece95a1a2b6254ffc05f1c4aab91117733065532f9666d94c18f` |
| chemistry | 4,472 checks | 0 | 1.871 | `ed1e1608a0e2955d012715da502f8ed318a99d539f9d673752aaff51dcc163c9` |
| World | 192 test cases | 0 | 618.940 | `95a88e84335608452f8086c7292449f1ef1605da17a8ffbee31a7c90d781b3d0` |

The six structural populations total **141,169 assertions**, with zero reported failures. Every target was invoked, completed naturally, had no timeout, cleanup attempt or observer error, and retained exact output-byte hashes. Every execution used `ASAN_OPTIONS=detect_leaks=1:strict_string_checks=1:halt_on_error=1:exitcode=23`, `LSAN_OPTIONS=exitcode=23:report_objects=1` and `UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1`. The 3,600-second per-case and 7,200-second aggregate budgets were preserved.

The real clean control freed its 73-byte allocation and exited 0. The real negative control leaked one 73-byte allocation on a joined pthread, emitted the original LeakSanitizer allocation report and exact 73-byte/one-allocation terminal, and exited 23 naturally. This is distinct from the observer-only mocked timeout/reap self-check. The target and control PID-prefixed loader initialization records identify the same admitted libraries: libasan SHA-256 `8d5845bdf056b5db4cfb9fff40ad5eeea8f6da05a8ca6f5935a7d1c138ed2558` and libubsan `f4a999fcf8392a200e9d93fb066ddb9e89daab8cd94a62137f4506472240a2e8`. The verifier checks actual instrumentation imports, prohibits sanitizer-disabling hooks, refuses inherited loader/sanitizer overrides, preserves failed/censored output and rehashes source, binaries, libraries and the source index afterward.

**Scope:** the original sequence-17 structural producer did have leak detection disabled; that historical fact remains unchanged. The successful supplemental observation closes the retained native structural leak question on its actual Ubuntu 24.04/GCC 13.3 sanitizer runtime. Original producer-host library bytes were not captured. This does not claim Godot/Rapier/Windows or owner-hardware leak qualification, nor mathematically exclude every latent leak in every workload.

## Original sanitizer, ownership, pool and accounting evidence

The [sequence-17 structural native job 141469281350](https://github.com/techrote/cybersand/actions/runs/46302121611/job/141469281350) originally passed the same six structural populations and 192 World cases under ASan/UBSan, with exact source capture and derived-Empty verification enabled. Its archived summary preserves `leak_sanitizer:false`. No later observer relabels that run.

The following independent original archives were downloaded and rehashed against their original upload-log digests:

| Evidence | Original job / artifact | Archive SHA-256 |
|---|---|---|
| Normal native, worker parity and accounting | [141469281397](https://github.com/techrote/cybersand/actions/runs/46302121611/job/141469281397) / [15326718844](https://github.com/techrote/cybersand/actions/runs/46302121611/artifacts/15326718844) | `8abb63dda44f38183ee5a1bfa27f877d6713dab0b79b4c93388d1e5478ef4514` |
| Dedicated native sanitizers | [141469281441](https://github.com/techrote/cybersand/actions/runs/46302121611/job/141469281441) / [15326614890](https://github.com/techrote/cybersand/actions/runs/46302121611/artifacts/15326614890) | `ba68d80471d89a03a6223217b5159531472ba021c02de78733e6f94a4c24df9b` |
| Pool ownership ThreadSanitizer | [141469281414](https://github.com/techrote/cybersand/actions/runs/46302121611/job/141469281414) / [15325709516](https://github.com/techrote/cybersand/actions/runs/46302121611/artifacts/15325709516) | `39589c44b0f8436e9ee20d9c50315f31bd83835fdcbc82e90aee2adf8246e1cb` |
| Full Native ASan/UBSan World | [141469456675](https://github.com/techrote/cybersand/actions/runs/46302121583/job/141469456675) / [15326459147](https://github.com/techrote/cybersand/actions/runs/46302121583/artifacts/15326459147) | `f1b4c1c8e425a7fe3b700e6201c26b86fe0b9827739e5459f5b2e3eb832bc84a` |
| Full Native ThreadSanitizer World | [141469456723](https://github.com/techrote/cybersand/actions/runs/46302121583/job/141469456723) / [15327215679](https://github.com/techrote/cybersand/actions/runs/46302121583/artifacts/15327215679) | `a8e56a954be04ac35f871bdf55b4ba07033b1dff368f71498bd14dda43aed8a2` |

The normal and dedicated sanitizer artifacts explicitly identify application 7c247eb. Their independently parsed one-worker/four-worker outputs contain four exactly equal cohorts of **177 checkpoints across all eight fields**: physical, state, content, Water, ballistic, contacts, impulse-x and impulse-y. No field was omitted. The pool lifetime original emits **509 checks with an empty failure list**, including the dedicated `TSAN_OPTIONS=halt_on_error=1` run.

The dedicated sanitizer Makefile log explicitly executes ordinary World with `ASAN_OPTIONS=detect_leaks=1:strict_string_checks=1` and reports 192 cases passed. Full Native's separate ASan wrapper explicitly uses `detect_leaks=0`; it is not credited as leak proof. Full Native ASan/UBSan and TSan command receipts both bind the exact application/tree, report natural exit zero, no timeout, and 192 World cases. Their original command-log digests independently match; no ASan/UBSan/TSan error is present in the reviewed raw logs.

The native artifacts also retain exact Wave/body-boundary parity, capacity-refusal counts, persistent-area continuation/refusal atomicity, native lease retirement and immutable-lease-survives-owner-release witnesses. Earlier failed/censored runs remain historical evidence; they were not converted into current successes.

## Structural ownership and recovery source review

Direct current-source inspection confirms the following boundaries; the test populations above supply execution evidence.

- **Single native World owner:** `CyberNativeCellWorld` retains the unique World; attached ObjectShard borrows it. `initialize_attached_world` creates no competing World or tick, requires a healthy prepared idle World, and refuses another mutation owner. The facade captures its owner thread. `begin_owner_world_tick` admits only an exact idle owner; `after_owner_world_tick` requires exactly one subsequent native tick and rejects duplicate completion. The independent laboratory's private World remains confined to its separate mode.
- **Destruction and replacement:** the borrowed coordinator is destroyed before World by member order and explicit retirement before every relevant replacement. The diagnostic reset stages fallible replacement/render resources before retiring the old coordinator and swapping World. Coordinator destruction removes the borrowed mutation-watch/Fire span even after an exceptional tick.
- **Accepted Rapier owner:** the ordinary worker remains the native caller. Main's M4 runtime installs into `_host.rapier_bridge.shared_space()` and steps through `_host.rapier_bridge.step_interval`. Native geometry installation, mask/shape digests, generation, session and pose serial remain required before motion/publication. No worker-side Rapier step or second simulation owner was introduced.
- **Conservation and identity:** exact cell witnesses are validated before deduplication/selection; batch geometry/storage is preflighted before debit; intentional removal is accounted once. Unexpected partial commits quarantine with actual-prefix accounting. Structural/cargo/product inventories remain owned through geometry failure. Complete body retirement requires zero inventory and the physical acknowledgement protocol. Replayed edits cannot debit twice; stale/foreign owner, incarnation, material, geometry or pose inputs refuse.
- **Capacity recovery:** current native tests include deferred fragmentation at capacity, continued exact inventory, actual body retirement followed by slot reuse, and fragmentation recovery. The 16-body graphical capacity case is separately owned by the Workbench/delivery reviewers. Deliberately smaller native fixture capacities do not change the production cap.
- **Mainline compound:** `m4_mainline_wave_pool_and_structural_edits_share_one_owner` is actually called by the unfiltered coordinator executable. It exercises both PUBPRES pool completion policies with real four-worker Wave Worlds, actor IDs 1 and 64, 48 corresponding native turns each, two eight-cell cuts, sleeping/moving ownership, stale-witness refusal, genuine actor contacts, equal physical/state/content hashes, exact quantity ledgers, and one native tick per admission. This is native evidence, not a substitute for real rendered Rapier/owner motion.
- **Limits remain intact:** production attachment still selects 16 bodies, 16,384 area per body, min(65,536, attached-domain area) total retained storage and 512 shapes. The adapter derives this area from the requested attachment rectangle, which must fit within the authoritative World but need not cover its full extent. Mutable IDs begin at 4081, leaving accepted actor IDs below that range. Broader library safety maxima are not the Workbench's admitted limits.
- **Compatibility remains explicit:** persistent residency refuses attached structural ownership; live detached inventory refuses incompatible continuation/save routes. Authored saves reconstruct authored starts, not live fragment state. Structures remains opt-in; physical acceptance and usability are separate gates.

The nine structural production headers/sources covering storage, contact, coordinator, discovery, mutable adapter, mutation and Fire are **byte-identical to qualified live-edit predecessor ba6d8de45bd4d38717d92bdece7153bff115c0f0**. Existing reliability fixes—occupied-material COM motion bounds, angular/corner limits, exact geometry, sleeping-body wake, no-op revision handling, batched removal and bounded capacity recovery—remain present. Mainline PUBPRES/adapter/worker integration is qualified by fresh 7c source-specific evidence, not by transferring predecessor counts. No native or Godot implementation path changed between application 7c247eb and observed head 0973a810.

## Findings and acceptance recommendation

| Class | Finding | Disposition |
|---|---|---|
| Previously open acceptance gate | Structural native LSan lacked a qualifying enabled run in the original producer. | **CLOSED:** actual source-bound retained binaries passed with real clean/leak controls and independent original-output review. Preserve original leak-disabled producer fact. |
| P0 | No corruption, unsafe ownership, material loss/duplication or native structural authority defect established by this review. | No native P0 blocker. |
| P1 | No demonstrable acceptance-blocking native correctness/reliability defect found in reviewed source/evidence. | No native P1 corrective patch or new native campaign required. |
| P2 scope limitation | Supplemental native LSan does not qualify Godot/Rapier/Windows or all possible workload lifetimes; producer-host sanitizer libraries were not captured. | Document the precise tested scope. Existing actual target/control library custody is sufficient for this retained native gate. |
| P2 documented M4 limits | Fixed body/geometry/storage limits, explicit incompatible persistent/layered routes and authored-only reopen semantics remain. | Preserve; do not disguise as completed live-state persistence or broaden limits. |
| Separate mandatory gate | Physical owner acceptance of the 7c application. | Not supplied or inferred by this native report. Commander and physical specialist must obtain actual owner evidence. |
| Separate delivery gate | Original-Windows-receipt observer correction and exceptional cleanup adjudication. | Delivery specialist/commander owns; native acceptance does not waive them. |

No native implementation correction is recommended. The commander may credit native correctness/structural memory-safety as satisfied for application 7c247eb, subject to preserving its native input identity and all other mission gates. Any later actual native implementation change invalidates this unchanged-input conclusion and requires appropriate fresh qualification.

A reproducible independent reader and machine-readable result accompany this report in the commander's scratch evidence: `verify_original_native.py` and `independent-native-verification.json`. They revalidate originals only; their successful execution is not counted as another native application test.
