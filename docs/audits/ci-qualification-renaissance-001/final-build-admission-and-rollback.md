# Final build-component admission and rollback review

**Cumulative admission remains Draft/HOLD until the exact frozen candidate's mandatory results and original artifacts have been reviewed.** This component review names candidate ef21476c230d19fe900cec103e13ecbc981e5f1a, tree 872a12562e6bbe7749a3e180b9ad407815046397.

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
| Reconstructed full Windows option experiment | **NOT RUN — ENVIRONMENT OR CAPACITY LIMITATION** until reviewed source and fresh preflight execute | Initial local draft controls and a pinned 1,089-action dry-run graph completed before the outage. The reconstructed source, including its added preflight path, is explicitly new, unexecuted source. |

Accepted local soliding reuse, distinct normal/sanitizer configuration, worldgen parallel compilation/showcase execution, source-derived plans and #845 exact-attempt artifact custody were preserved. They are predecessor improvements, not new gains attributed to this mission. No cross-run compiled cache or cached test result was introduced.

Recommended incremental admission is the extension mechanism first, then the independently reversible Linux capacity selector after final exact-source review. Keep Windows dependency options and further caching/reuse work separate.

The small successful option probe is [47013145784](https://github.com/techrote/cybersand/actions/runs/47013145784), artifact 15674872433, source 6def6512960b2d762b7a7e3965e8b216e9c5ca88. Both option arms have zero timestamps and identical original objects/archives; all four linked fixture DLLs are equal. No normalized payload was admitted. This does not establish full godot-cpp behaviour or four-job benefit.

## Final campaign observations and pending extraction

Original producer logs for [GDExtension 47014910818](https://github.com/techrote/cybersand/actions/runs/47014910818) identify candidate ef21476c230d19fe900cec103e13ecbc981e5f1a, attempt 1.

| Producer | Dependency jobs | Dependency stage | Extension stage | Whole build-job span |
|---|---:|---:|---:|---:|
| Linux 143941844497 | 4, resource floor observed | 257.510 s | 53.142 s, 2 processes | 353 s |
| Windows 143941844480 | 2, four not admitted | 229.312 s | 32.637 s, 2 processes | 295 s |

Stage values are rounded original wrapper output. Both jobs concluded successfully. Timing artifacts are Linux 15677720063 (25,965 bytes, SHA256 ecbb480ce5d7340a604f1b95074338b6e46e54c74274c676651b81a9bbcba8f0) and Windows 15676745540 (21,586 bytes, SHA256 15520f55916a8a11d4cf2bc4b8a7a99749a9ec2beb814219732489a814e1d2b6).

The Windows producer printed DLL SHA256 5ba1be05f43750ce1fd157d6104675307a5d515ba28104a731ef35c406a4be7c, equal to the earlier full paired extension result. This remains a producer-log observation until extracted runtime/manifest verification is complete.

At this checkpoint the unavailable executor prevents independent extraction of the final timing artifacts. Detailed cgroup observations, compiler child receipts and runtime manifests therefore remain pending. Do not label artifact-level verification complete. Original decoded producer logs are retained in tool storage and recoverable from the provider: Linux UTF-8 SHA256 abc5e91a3687e39309c4dc03386a35bd49e0e45aa6a95eaec1d50c5ca6918360 (173,707 bytes); Windows cd9bd6ad492e1dc8f354d578a9f792c7509c442f233a9c4ce19ac33fed995847 (138,845 bytes).

These final single-run timings are not matched controls. Whole-workflow elapsed time, runner consumption, regression results and independent coverage reduction require the complete final campaign record.
