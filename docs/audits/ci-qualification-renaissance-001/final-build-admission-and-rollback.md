# Final build-component admission and rollback review

**Cumulative disposition remains Draft/HOLD; no merge or runtime publication is authorized by this component review.** This component review names candidate ef21476c230d19fe900cec103e13ecbc981e5f1a, tree 872a12562e6bbe7749a3e180b9ad407815046397.

## Source preservation

Independent provider readback compared the candidate with accepted main 7b991938a2b66e3d82e062873eac654eada02282. The complete pinned godot-cpp builder is byte-identical (SHA256 21bc23d818da7b80d89a7d4d9c6a113bdc035f0bab83496ec2c7410640bf58b1). Both complete extension command arrays are identical, retaining all 16 translation units per platform, flags, definitions, includes, dependency archive and link order. The new helper is byte-identical to both published extension experiment sources, SHA256 5bf7f026d8a0986475f81636d930a9466e7e3c00b85703146b0cc4df94b1687c.

The named Linux builder may select SCons 4 only after exact clean source admission and complete hosted Linux resource observations establish four CPUs, affinity and at least 4 GiB available memory, including ancestor cgroup quota/headroom. Unknown or restricted resources retain 2; invalid source fails admission. Windows remains capped at 2. Both extension builds use 2 compiler processes. These settings change computation inside the existing VMs; the 8/8/6 regression/Native runner caps are unchanged.

The Windows wrapper now links to the intended final DLL basename inside a private same-filesystem directory, then atomically replaces the destination. This preserves the PE name identity that the original random temporary basename violated. The helper retains original process exits and diagnostic logs, rejects surviving compiler descendants, and cannot publish an incomplete output.

Source comparison: [accepted main](https://github.com/techrote/cybersand/tree/7b991938a2b66e3d82e062873eac654eada02282), [frozen candidate](https://github.com/techrote/cybersand/tree/ef21476c230d19fe900cec103e13ecbc981e5f1a), machine-readable independent review Git blob a6047cbe633b89086d64b22f6ecc40efb73c79cc.

## Established paired observations

| Component | Control mean | Candidate mean | Stage wall reduction | Unweighted runner-minutes saved/build | Child CPU change |
|---|---:|---:|---:|---:|---:|
| Linux extension, 1 to 2 processes | 87.0866124885 s | 47.6489937075 s | 45.2855% | 0.657294 | +16.1094% |
| Windows extension, 1 to 2 processes | 72.8441191825 s | 43.7237219065 s | 39.9763% | 0.485340 | +37.2465% |
| Linux godot-cpp, 2 to 4 jobs | 344.5115388000 s | 265.2212839345 s | 23.0153% | 1.321504 | +43.8309% |

These fixed, fresh four-arm comparisons preserve original equal runtime/archive bytes. They are stage observations from one worker per comparison. They are not causal whole-workflow or account-wide estimates. Windows compilation was cross-compilation on Ubuntu, so the saved minutes in this table are Linux hosted VM time, not Windows regression billing units.

Originals: Linux extension [46994186488](https://github.com/techrote/cybersand/actions/runs/46994186488), artifact 15665954256, source 598fee78337703965a68debdb2335954e8cabbc3; corrected Windows extension [46997812612](https://github.com/techrote/cybersand/actions/runs/46997812612), artifact 15667748251, source 83a1a61086c1371ad1133ddfdc469b64e7325f9b; Linux dependency component [47000118979](https://github.com/techrote/cybersand/actions/runs/47000118979), artifact 15669558676, source ac41be10a748c51001e69922f3ef9ceeadef7990. The Linux-containing workflows' separate Windows failures remain recorded; a passing component is not an overall workflow pass.

## Scoped admission and reversal

| Component | Recommendation | Limit and reversal |
|---|---|---|
| Two-process extension mechanism and stable Windows basename | **PERFORMANCE GO — CORRECTNESS AND BENEFIT ESTABLISHED**, scoped to the reviewed paired build mechanism | Exact-candidate behavioural gates remain mandatory. Set CYBERSAND_NATIVE_BUILD_JOBS to 1 in the two named builders to restore serial compilation. Retain the stable Windows basename correction so rollback does not revive the original PE identity defect. |
| Resource-admitted Linux SCons 2/4 | **READY WITH IDENTIFIED OPERATIONAL LIMITATIONS** | One-host stage benefit, increased child CPU, and a pre-build snapshot that cannot guarantee future resources. Set the Linux selector maximum to 2 while retaining its source/resource receipt. |
| Windows SCons 4 or the prospective reproducibility option in routine builds | **PERFORMANCE HOLD** | The original full byte gate failed. The tiny option probe qualifies only its small object/archive/link fixture. No routine option or Windows cap change is present. |
| Further Native reuse between families | **PERFORMANCE HOLD** | No identical translation-unit/configuration repetition remains inside a family in the reviewed cold inventory. Potential cross-family reuse requires complete identity and transfer-cost qualification across VMs. No cache was introduced. |
| Separate full Windows option experiment | **PERFORMANCE HOLD** pending independent original-packet readback and applicable downstream qualification | Final source e5f84f57 passed its 20-control/source/graph preflight, then the one-worker four-arm dependency campaign 47022481910 completed with provider success. Its runtime/Windows behavioural obligations remain separate; routine Windows still uses 2 without the option. |

Accepted local soliding reuse, distinct normal/sanitizer configuration, worldgen parallel compilation/showcase execution, source-derived plans and #845 exact-attempt artifact custody were preserved. They are predecessor improvements, not new gains attributed to this mission. No cross-run compiled cache or cached test result was introduced.

Recommended incremental admission is the extension mechanism first, then the independently reversible Linux capacity selector after final exact-source review. Keep Windows dependency options and further caching/reuse work separate.

The small successful option probe is [47013145784](https://github.com/techrote/cybersand/actions/runs/47013145784), artifact 15674872433, source 6def6512960b2d762b7a7e3965e8b216e9c5ca88. Both option arms have zero timestamps and identical original objects/archives; all four linked fixture DLLs are equal. No normalized payload was admitted. This does not establish full godot-cpp behaviour or four-job benefit.

## Final exact-source build readback

[GDExtension 47014910818](https://github.com/techrote/cybersand/actions/runs/47014910818), source ef21476c230d19fe900cec103e13ecbc981e5f1a and attempt 1, completed with provider success. The separate original-only replay [47024063165](https://github.com/techrote/cybersand/actions/runs/47024063165) then authenticated the two original timing packets using the reviewed collector and frozen original build/policy/capacity source. All 30 adverse replay controls passed before collection. No build or behavioural test was rerun by that replay.

| Original producer | Actual dependency jobs | Dependency stage | Extension stage | Whole build-job span |
|---|---:|---:|---:|---:|
| Linux 143941844497 | 4 | 257.509595663 s | 53.142366938 s | 353 s |
| Windows target, Ubuntu producer 143941844480 | 2 | 229.312448995 s | 32.637208293 s | 295 s |

Both original hosts reported AMD EPYC 9V74, four logical CPUs, Ubuntu image 20261122.23.1 and affinity to four CPUs. Linux recorded 15,657,238,528 available memory bytes and three observable cgroup hierarchy nodes with no constraining CPU quota or memory headroom limit. Windows recorded 15,568,580,608 available bytes and the same observed CPU/cgroup shape, but its registered maximum remained 2. These are resource snapshots, not future-resource guarantees.

Both helpers recorded exactly 16 successful, uncancelled compile commands and one ordered link, with maximum two compiler processes and clean descendant retirement. Independent replay rechecked each original compiler/link argv, all 16 source hashes per platform, every child log hash, both outer process outcomes/watchdogs, exact source/tree/run/attempt/job bindings and original telemetry consistency. It re-ran the frozen capacity decision and checked that the actual SCons argv used the selected value.

The Linux helper's recorded output SHA256 is c35f1b936b1bb68a3a386cf7b2f2bb1be71e00e5402908935805a54fdbc62c4d; Windows is 5ba1be05f43750ce1fd157d6104675307a5d515ba28104a731ef35c406a4be7c. Both match the earlier fully inspected extension-pair runtimes. The recorded Linux dependency archive hash bc5f860471475c745ebad2b45988607a15c9a35c6996b0f08fea37570e6ef666 also matches the original dependency proof. These timing packets do not contain the final runtime/archive payloads, so this component readback authenticates the recorded identities and does not claim independent payload extraction.

Standard command telemetry describes the direct wrapper process. Its zero direct-process CPU counters and small resident-set samples are not measurements of total compiler CPU or compiler-tree peak memory. The controlled paired experiments retain the appropriate child-CPU and sampled-tree-memory observations; their scopes must remain explicit.

Original timing artifacts are Linux 15677720063 (25,965 bytes, SHA256 ecbb480ce5d7340a604f1b95074338b6e46e54c74274c676651b81a9bbcba8f0) and Windows 15676745540 (21,586 bytes, SHA256 15520f55916a8a11d4cf2bc4b8a7a99749a9ec2beb814219732489a814e1d2b6). Replay source 90a853e9b4387c4f005709a20b17fe24c643b033 contains exact reviewed adapter blob 3703c848f3c9bfc9e6da0e45944c6475270e83e7. Replay artifact 15680651914 is 10,005,068 bytes, SHA256 4dcb96ecf291ddeec4c48d20b00d4631576800d33dfe0df416ed35f0ff324edd. Independent component readback JSON is Git blob 2f5721e0a5a7eb9c6ac0afa9b75fa3f3d1e7861c.

These final single-run timings are not matched controls. Accepted-main and final hosts differ, so the final-versus-main build-job spans must not be advertised as a causal speedup. The complete final campaign's workflow elapsed time, runner consumption and regression/reducer evidence belong to the cumulative admission record. Separately extracted donor branches also require their own applicable exact-source qualification; shared mechanism evidence does not turn a different donor source into a completed cumulative run.
