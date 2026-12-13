# Completed-step scalar sampling and its measured limits

The selected change removes a second population walk from ordinary owned completed-step publication. It preserves the original scalar server reads and all ownership fences. The full unchanged workload matrix passed its physical oracles, and its median candidate/reference semantic throughput ratio was **1.0230804622**. However, **16 of 38 profiles were below 0.95**, including a worst ratio of **0.6607467379** for `w1-population_3`. This evidence supports the narrow implementation; it does not establish universal speedup or legacy equivalence.

The preceding current-source owned/legacy comparison remains adverse: median **0.9536122207**, 18 of 38 profiles below 0.95. It uses a different comparison, and must not be overwritten by the owner-only result. See [that comparison](owned-legacy-comparison.md).

## What changed

The original owner refreshed mass, velocity and sleep values after query flush, then iterated over the same body roster again to read transforms during publication. The selected implementation reads each transform in the existing post-flush scalar loop. A current-turn flag allows publication to reuse that completed sample without repeating the population walk. Initialization, out-of-turn publication and the compatibility route keep their fresh transform reads. Clearing completed values also clears the flag.

This is not a persistent cross-frame cache. Membership validation, owner-thread and generation checks, detached observations, query-flush ordering, scalar authored-mass reads and callback retirement behavior remain in place. The transform read is moved within the same completed owner turn; it is not replaced with a batch backend call. The selected owner source is retained byte-for-byte in the evidence capsule.

The phase diagnostic identified two live-membership walks plus a separate publication walk. Those ownership checks were retained. An earlier direct-state prototype replaced scalar property reads with a direct state object and regressed representative workloads; it was rejected. A historical batch-transform prototype was also rejected and is not part of this change.

## Unchanged workload and independent readback

The full comparison used the original 19 production workload profiles with native workers 1 and 4 and four alternating ABBA repetitions per arm. Both arms used the owned route. Only `godot/scripts/rapier_owned_session.gd` differed between application sources; compiled native and backend inputs were identical. The original workload manifest, probe, thresholds, observation reader and comparison arithmetic were retained.

All **304 workload processes** completed naturally and passed **299,376 physical checks**, covering **54,720 measured ticks** and **73,920 total native/mechanical steps**, including warmup. The independent reader reloaded original attempt/configuration/result files, checked source and log custody, recomputed the original comparisons and compared the literal observation arrays across every repeat and both arms. All physical observation arrays matched exactly.

Before timing, **86 correctness processes** passed: 34 existing focused production fixtures plus nine native/consumer fixtures on each arm. Their terminal records report **82,590 checks/assertions**: 76,310 under `checks`, 6,280 under `assertions`; four processes report no count. They include membership, ownership, reconstruction, properties, queries, native interval lifetime, bounded consumer delivery and finite actuation. These are distinct counts from the workload checks.

| Candidate and scope | Processes | Physical result | Throughput observations |
|---|---:|---|---|
| Rejected direct-state prototype, three focused profiles | 24 | Exact observations; 47,800 checks | Population 256: 0.9964; active Sand: 0.8924; settled 64: 0.8661 |
| Selected scalar fusion, three focused profiles | 24 | Exact observations; 47,800 checks | Population 256: 1.0280; active Sand: 1.0680; settled 64: 1.0244 |
| Selected scalar fusion, all 38 worker/profile combinations | 304 | Exact observations; 299,376 checks | Median 1.0231; 16 adverse profiles below 0.95; minimum 0.6607 |

All original adverse profiles and process records are retained. The three focused profiles are not a substitute for the full matrix.

## Inclusive timing and limits

Moving transform reads from publication into the earlier property refresh mechanically lowers the publication timer while increasing an earlier timer. That redistribution alone is not an optimization result. The comparisons therefore retain inclusive bridge and complete semantic transaction measurements.

A separate per-frame diagnostic subtracts nested solver time from inclusive bridge time. It includes query flush, host assertions and ownership work, so it is not a pure owner cost. Its median profile ratio was **0.9848280669**. Representative p50 ratios were 0.9562 for worker-1 active Sand, 0.9032 for worker-1 settled 64 and 1.0019 for worker-1 population 256. Worker-4 counterparts were adverse at 1.0766, 1.1142 and 1.0308 respectively.

The workload's original timed transaction excludes separately requested observation materialization in its consumer. These figures are neither complete application FPS nor a measure of all vehicle/material adapter costs. No correctness or latency threshold was relaxed. The data do not isolate every scheduling effect: host load changed from 1.35 to 1.54, and host contention was uncontrolled. The team's short native compile ended at 21:43:28.257 UTC, before the full timing stage's first process at 21:44:36 UTC; no compile overlap is attributed to that timed stage.

## Runtime and source custody

These experiments used Godot `4.7.stable.official.5b4e0cb0f`, selected addon 0.35.2 / Rapier2D 0.35.1 with the existing cooperative deferred-BVH correction, and the first pinned native consumer runtime. The final cumulative native runtime supersedes that native build; later cumulative qualification must remain separately attributed.

| Input | Identity |
|---|---|
| Engine SHA-256 | `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75` |
| Selected backend SHA-256 | `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e` |
| Measured native SHA-256 | `0123a1665f2311ce84cb9010aca1dc1c13151aafaab132280c5092bef2131cc0` |
| Original local reference | `19df326225d0df857be8db62b0039d379b28b145` |
| Rejected local direct-state source | `57b8a18fdf4db8fb7ebb29fe81245e081c8a04b0` |
| Original local scalar source | `1a36cfe27972c328f3f78c238f8286af28cfb734` |
| Clean net scalar implementation | `fd41f5afa3dbe0cd0eb758fba935bc3b19237015` |
| Independent reader | `88ed1bd6b0f4dc7b8d15b76c385a0200d49fe3f0` |

The principal adopted the clean net implementation as local cumulative commit `f2c26e01fe`; the owner-only cumulative pair is `b13c59f570` to `f2c26e01fe`. These are local Git identities, not a claim that every experimental commit is remotely reachable. The final integration register must provide the public tree-equivalent mapping. The evidence capsule contains scoped original source bytes, their hashes, and a verified Git bundle requiring production commit `44a31859e10d270505d17a78d099d6088328581c`.

## Evidence and reproduction

The machine-readable [receipt](../../../tools/rapier_mechanical_consumers/evidence/owner-sampling-linux-20261203.json) includes all profile comparisons, original summary digests, independent readbacks, host records, exact source files and the selection decision. The external archive `owner-sampling-linux-20261203.zip` contains 2,001 original files plus its immutable inventory, is **6,746,150 bytes**, and has SHA-256 **`b81abe87074b1a93fd0c5ed009352fd5153d2f67232866ed1e87fdfd78d14c15`**. It is retained outside Git for the principal's evidence upload; this receipt does not claim publication has already occurred.

After extracting the archive, rerun the independent reader against the original full campaign:

```sh
python tools/rapier_mechanical_consumers/inspect_owned_source_workloads.py \
  --campaign campaigns/scalar-fused-full-01 \
  --expected-summary-sha256 34ff4cd369d5807202f55271a99e3395a5b7859684e12497242b8a8343578854 \
  --output fresh-independent-readback.json
```

The source-comparison driver can repeat the original experiment after restoring the prerequisite-bound source bundle and exact runtimes. Future cumulative reproduction should use the principal's published owner-only pair and final native runtime, preserve the complete 19-profile population and record that newer runtime identity separately. The candidate remains Draft/HOLD; these local experiments do not establish physical owner acceptance or mainline admission.
