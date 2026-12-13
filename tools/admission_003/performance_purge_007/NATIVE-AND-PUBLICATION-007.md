# CYBERSAND 007 — native and publication specialist checkpoint

**Disposition: experimental, Draft/HOLD. No merge or main advancement.**

This checkpoint reports implemented changes, exact runtime custody and the limits of the measurements. Physical Windows 11 / Ryzen 5 5600X / TITAN RTX acceptance remains pending. Software rendering and Linux CPU measurements support hypotheses and comparison profiles; they do not reject features on the owner's hardware.

## Selected publication simplification

Commit `a88f1ac3261f6645af51a0662cc069588e5ba9e3` replaces the zero-vapour certificate's RG8→R8 image duplication/conversion with the already compiled exact native material-domain bitmap. The two source IDs are Smoke 4 and Steam 22. The bitmap covers all 256 first-channel material identities, ignores condition bytes, validates shape/length and has the same bounded input budget. R8 retains its original scan. An absent or refusing native helper uses the original conversion implementation. `CYBERSAND_VAPOUR_SEED_SCAN=literal` selects that original path explicitly.

The existing complete-plane, mutable-image, immutable-payload, exact-byte, texture-custody, source-code, synchronous-epoch and reentrant-callback checks are unchanged. No certificate is granted from a scene label, native-world statistic, approximate dirty rectangle or hash comparison. There is no native source change and no native rebuild.

The original full-plane scan was introduced by `51e591b1d0e26e8fc6b20f52a06d1d9586268f6e`. Accepted main `05e8049054bc3b7ef8c87a809ffd1c57fcba972e` has no corresponding vapour publication certificate. B classifies the complete CPU plane and independently rechecks the actual immutable upload. Both RG8 scans previously converted a complete image to ask whether either seed material occurs.

Same-process CPU ABBA, twenty measured observations per arm and size after warmup:

| RG8 plane | Original conversion mean | Existing native bitmap mean | Original / selected |
|---|---:|---:|---:|
| 512×512 | 377.6 µs | 141.9 µs | 2.661× |
| 1024×1024 | 1,484.9 µs | 544.6 µs | 2.727× |
| 2048×2048 | 6,187.1 µs | 2,215.8 µs | 2.792× |

These are per-scan CPU observations, not complete texture-publication or displayed-frame timings. They cannot establish a TITAN RTX gain or explain the whole historical 121–138 ms Windows upload boundary. The two-scan difference is approximately 1.88 ms at 1024² and 7.94 ms at 2048², calculated from these means rather than measured as an application gain.

Controls: 1,084 assertions over 541 exact cases pass, including all 256 material bytes crossed with all 256 condition bytes, source positions at edges and lane boundaries, R8, RG8 and a 1025×1023 mixed plane. The same 1,084 assertions pass in an isolated project without the native helper. The original certificate test passes 62 assertions. The original rendered zero-source test passes all 59 assertions with the ordinary policy and selected scan on the pinned Godot 4.7 Compatibility renderer using Linux llvmpipe. Raw evidence is in `native-evidence/seed-scan-*`, `original-vapour-certificate.log` and `vapour-original-published/` in the mission workspace.

## Step status simplification remains optional

Commit `522210f43d8a803570e9b14239154c97ad7e88c6` adds `CYBERSAND_NATIVE_STEP_STATUS=completed_owner`, default OFF. It reports the current idle paused owner through the existing private `paint_state()` copy after the original exact completion ticket and all control, generation, tick, revision, work, cancellation and retirement fences hold. It does not copy or replace the immutable completed ticking snapshot; its timestamps, native work, render identity and publication serial stay unchanged. It does not advance an image ACK or manufacture a pause ACK. The next Step still uses the completion-origin admission path and its unchanged owner revalidation.

The original gallery conjunction is `host.paused && paint_state().paused`. The original Step-admission unit test also intentionally expects a completed ticking packet's copied paint state to remain false. This optional proposal changes that latter UI-status interpretation. The original tests have not been rewritten. The default policy passes the original 268-check Step-admission test; the new status control passes 171 assertions including 29 adverse ticket, input, lifecycle and failure conditions. Owner scope adjudication is required before changing this default.

Two independent ABBA populations each contain four actual Main processes, each completing the original 64 Wall and 64 falling-Water Steps at 2048×1024, one native worker and requested 60 Hz. All eight processes, totalling 1,024 Steps, have the same strict physical/work/image identity SHA256:

`5d661e3de3e318bd64f5374e2b85605035ed1bbdbe06d825f6ffa5b33a9b84ef`

The final physical hashes are Wall `56fda037337c7311` and Water `0cbd5c7f48b2614d`, physical-hash version 6. Full per-Step image identities, Water quantity, native work counters, admitted tokens, native timestamps, publication/handoff, image upload and ACK intervals are retained. The first population's original gallery conjunction passed 57/256 literal observations and 256/256 optional observations; the second passed 31/256 literal and 256/256 optional. The optional marker supplements current owner status and never relabels the retained ticking packet.

Performance is mixed. In the first ABBA, pooled Water request-to-ACK upper-bound mean changed 21.687→22.481 ms, p99 36.386→52.086 ms. A candidate upload-call outlier of 50.899 ms remains in the raw population. In the second ABBA, whole-process CPU mean changed 12.4950→12.8407 seconds (+2.77%) and wall mean 13.1956→13.4651 seconds (+2.04%). This CPU accounting includes startup and substantial image-hash observer work; the B runtime has no owner-thread CPU accounting binding. No exclusive native CPU or continuous-play FPS improvement is claimed.

The separate `read_completed_step_status.py` reuses the original donor reader's strict physical, work and timing joins. Its only policy adaptation admits B's exact absent-cadence-binding fallback shape, which has no `requested_mode` field. The original 006B reader remains unchanged and is not reported as passing against that older API. Raw data, per-process CPU values, commands, hashes and strict readbacks are in `native-evidence/step-status-abba/` and `native-evidence/step-status-process-cpu-abba/`.

The eleven historical unticketed observations remain unresolved because their exact failing hosted operands were not recorded. The ten additional 006B participation differences across seven requested widths remain explicit and unadjudicated. The new one-worker observations do not resolve either historical limitation.

The unchanged `native/src/persistent_worker_pool.hpp` independently establishes what participation measures: a worker sets its bit only after successfully claiming a real task using the shared atomic task index. OS scheduling and task duration determine which workers claim tasks; the all-workers completion barrier still waits for workers that claimed none. `World` reduces the maximum observed count rather than using it as a physical-state input. Existing `test_persistent_worker_pool.cpp` controls require a positive count bounded by capacity, and deliberately delayed idle workers are not counted. These are scheduling-dependent observations in the implementation. That source-level finding does not waive the scientific campaign's stricter protected-field equality: `all_protected_fields_equal=false` remains recorded and the ten new differences still need owner adjudication.

## Disabled-consumer proof experiment

Commit `d12b43948` adds the small default-OFF selector `CYBERSAND_VAPOUR_PROOF_POLICY=consumer_needed`; `2e0f93a2b` corrects the new rendered control to use the original full-intensity gas fixture. The policy refuses vapour certificate construction while the trail consumer is disabled. Ordinary publication and texture custody remain intact. Re-enable uses the original literal trail until an eligible full publication and reset restore the shortcut. It creates no proof, additional texture epoch or hidden republish at the quality toggle.

The new actual-pixel control passes 21/21 assertions: disabled full/patch publications perform zero seed scans, stale certification is refused, gas-free re-enable produces zero pixels, real gas re-enable seeds normally, a fresh enabled publication restores the shortcut after reset, and unsupported submission refuses reuse. The original rendered test retains its one failure at the quality-toggle skipped-state assertion: 58/59 pass with this optional policy. The original message says “revived old vapour”; the separate pixel control establishes zero output for that scenario, while the internal state now follows the literal path. This distinction is reported, not hidden by changing the original assertion.

The first version of the new test used low condition intensity but expected the original full-intensity gas peak; that failed run remains preserved. Its fixture was corrected to match the original reference; production code did not change. This experiment is not selected as an ordinary-play default. The consumer is normally enabled and the selected bitmap scan already removes much of the avoidable cost. No physical-hardware performance conclusion is drawn.

## Native regression attribution and genuine 006B evaluator arm

Accepted main and B retain the basic two-history full-image publication and previous-occupancy machinery. The historical 121–138 ms interval is an application call boundary including possible CPU work, submission, descheduling and driver waits. It is not demonstrated GPU execution time and was not introduced by 006C. Earlier detached-Main headless measurements disable presentation certificates and therefore do not explain the graphical boundary. Two initial graphical microprofile attempts were killed under severe host memory pressure; those raw attempts remain preserved and have no performance result.

Parent comparisons identified initially adverse four-worker Wave observations, then a longer isolated repeat did not reproduce a stable loss: 512² B mean 1.789 ms versus main 1.988 ms; 1024² B 5.663 ms versus main 5.675 ms, with substantial run variation. Every physical/work identity matched. No native change or rebuild was selected to fix an unproven regression. The initial adverse evidence remains retained.

Source families for further physical-target attribution are `06807a3a484738f612015458c3f61bd2a154814a` (inert columns / zero-flux proofs), `c877383205797aab4408250f6c942867d93e702b` (fresh no-Water/no-Oil gather shortcut), and `1957805834dbd07361e5f68b9ee78f3041d9aa9e` (bounded dry-column invalidation). The persistent worker-pool source is identical between accepted main and B. Botanical invalidation returns immediately while its cache has never been populated, so untouched pure Water does not scan botanical caches. A conditional store to an already-zero inert-column certificate is a hypothesis for later measured work, not a selected optimization.

Both genuine main and B binaries already accumulate Wave stage counters. Set `ProjectSettings["cybersand/pubpres_wave_column_probe"] = true` before construction, then read `get_wave_flow_status().column_probe` before/after a fixed-work interval. Identical keys are `prepare_ns`, `column_ns`, `flux_ns`, `apply_ns`, `merge_ns`, `launch_ns`, `ticks` and `storage_bytes`. The flag exposes existing counters and does not require enabling native telemetry or adding per-tick instrumentation.

The optional 006B physical evaluator overlay is staged in `native-evidence/006b-arm/`. It contains the exact B→`02ee99eb882890301af2946c4566ab8b64e587eb` production patch (one worker script and five native input files), original producer manifests, authenticated binaries and complete input custody. All 157 native inputs also match final donor `940f9b4e5731da2df3831e94fc73f01db6d38406`; the complete native source diff is empty. Final donor's stale committed B pointers/provenance must remain identified as such. The installed binary is an explicit authenticated override, still compiled from `02ee99eb…`.

| Runtime | Genuine producer | SHA256 |
|---|---|---|
| 006B Windows DLL, 7,984,640 bytes | run 48586115226, artifact 16425640956 | `f3a0a66e09e1767a74323b354c884cec931160b18be2eb47034c2d87e65e89ad` |
| 006B Linux SO, 6,827,600 bytes | run 48586115226, artifact 16424516814 | `f40a3147e54539359e92b10c0c3f914de0cc91f26eac8b246983892e244ec314` |

Compare `CYBERSAND_NATIVE_OWNER_POLICY=normal` and `owner_plus_one` with `CYBERSAND_NATIVE_CADENCE_MODE=published_poll` in the same 006B application/runtime. Explicitly keep `CYBERSAND_NATIVE_STEP_QUIESCENCE=0`. The selective overlay excludes the optional `33617b3f…` successor-copy implementation. The bounded 007 owner-status option is a separate B-runtime profile. Entry/exit owner-policy receipts and effective wait mode must be captured on Windows; a Linux refusal is not a successful Windows priority test. Existing increased CPU, frame-tail and participation evidence remains attached to the optional arm.

## Historical Windows upload boundary is localized, not attributed to GPU execution

Reanalysis of original run `48589240923`, ANGLE artifact `16425858355`, retains all four 64-Step falling-Water populations. Original source is genuine `02ee99eb882890301af2946c4566ab8b64e587eb`; observer source is `60796d925e60df6277e57a572af7ef815262a221`. No new execution or qualification waiver was performed. The exact raw populations, original artifact receipts, runtime provenance and acquisition records are copied under `native-evidence/historical-upload-partition/`; the reducer and output inventory authenticate them independently.

| Original ANGLE arm | Entire upload mean | Backend call mean | Backend fraction | CPU image patch mean | Nested domain classification mean |
|---|---:|---:|---:|---:|---:|
| 01 reference | 138.3467 ms | 137.0814 ms | 99.085% | 0.8464 ms | 1.8893 ms |
| 02 candidate | 130.3603 ms | 129.1331 ms | 99.059% | 0.8261 ms | 1.8581 ms |
| 03 candidate | 121.8990 ms | 120.6716 ms | 98.993% | 0.8240 ms | 1.8453 ms |
| 04 reference | 132.8442 ms | 131.5754 ms | 99.045% | 0.8554 ms | 1.8671 ms |

`backend_submit_usec` times the whole `_palette_domain_certificate.publish(texture, image, vapour)` call. Its scope includes proof/retention checks, immutable payload custody, native classification, synchronous resource notifications, `ImageTexture.update` and any resulting CPU waits/descheduling. The table does not isolate which of those operations accounts for the remainder. Domain classification is nested inside the backend and its two status dictionary names are aliases; neither is added again. The recorded backend mode submits a 4 MiB RG8 image through two full-image history slots. This is inherited presentation code in 006B, not evidence that 006C introduced the bottleneck.

The paired original headless artifact `16425947632` has backend mean 0.0141–0.0166 ms and whole upload mean 0.7684–0.9018 ms, with material-domain admission refused. Headless and ANGLE therefore take different presentation paths; their difference is not a controlled feature ablation. These hosted observations do not establish a duration on the owner's TITAN RTX. Original collector refusal/addendum limitations remain intact.

## Genuine padded native packets support a bounded CPU copy simplification

The parent is separately evaluating replacing Main's GDScript per-byte padded-row compaction with native `PackedByteArray.slice` plus `append_array`, retaining literal loops for narrow rows. Independent source review confirms `RenderSnapshotExchange::publish` first emits compact dirty rectangles; `CyberNativeCellWorld::take_render_snapshot` subsequently clips those rectangles to the finite Workbench canvas while preserving the original row stride. The inherited path is therefore exercised by actual native packets, not only synthetic metadata.

A genuine B native observer at authored extent 317×259, one worker and eight active Water ticks produced two padded RG8 patches among four on every tick. These patches have visible width 61 cells (122 row bytes), heights 73–88 and original strides 124, 126 or 128 bytes. The other bounded fixture extents 513×259, 575×259 and 640×384 produced no padded patches during their eight ticks. This establishes reachability; it does not estimate frequency across ordinary gameplay. Raw metadata for all 40 packets, physical hashes and runtime/source identities are preserved in `native-evidence/native-patch-shapes.json`.

The existing validator admits nonzero offsets and allows the final row to end after its visible bytes without trailing padding. A replacement must slice exactly `[source_row, source_row + row_bytes)`, append into an initially empty destination, preserve full prevalidation before any image mutation, preserve patch ordering/overlap and leave source packed arrays unchanged. It must not slice full stride bytes from the final row. Existing padded full-upload, truncated RG8 payload and immutable worker-publication controls remain applicable. The first diagnostic observer incorrectly tried to free a RefCounted world; that observer error was corrected, its failed log retained, and the final genuine run completed with 40 records and zero failures in 0.40 seconds. No native source change or rebuild was involved.

## Runtime custody and recovery

All 007 specialist tests use pinned Godot 4.7 official `5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`, engine SHA256 `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`. The B-based runtime is the genuine `5feaf97c9bde0525b360bbb3f25a978d75aaddc6` native SO, SHA256 `4972dd5a2addc801bf7fe35f35e168ca23aa9aa5bbe3e8faa56d1849d560bf0c`. Native sources, extension inputs and native build scripts remain identical through these 007 changes. Rapier is the genuine `ec3755372b78ab6929c86492b8e2a9eeeb3cfe52` SO, SHA256 `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`. Materialized binaries are not committed over LFS pointers.

Recoverable branch: `mission007/native`. The selected scanner, optional Step status and optional disabled-consumer guard have separate commits and environment selectors. All removed conversion code remains available as the literal function and in B. The exact 006B producer sources and optional quiescence donor remain independent and recoverable. The supervising parent owns final cumulative integration, owner-visible Windows packages, durable archive publication, feature decisions and the final recovery index.
