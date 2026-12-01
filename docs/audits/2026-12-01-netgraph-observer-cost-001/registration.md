# NETGRAPH-OBSERVER-COST-001: first corrective increment and registered qualification

**Disposition: REPAIR / Draft / HOLD.** Stacked PR #849 targets the frozen #796 branch, not main. Baseline app 421376abe3ce60b33368c9822f6b25c3d3765edd; archival commit 16ec87059af34637e33e438fa556a6f6792d2689; observed main 164d58671994f3ef797cf9920a4490521cf1bf8f. No native runtime inputs changed. Neither the historical results nor the original admission decision are superseded.

## Causal decomposition (source inspection, not new measurements)

- _process records every real callback interval, and every due 200-ms owner sample enters sample_now. This reads cached Main-owned snapshot/physics counters (not live worker queries), creates a profile-specific dictionary, builds a new model dictionary, performs bounded rate calculation, and can reduce up to 512 callback intervals every second. The earlier five-mode/profile split is retained.
- Previously, a coincident presentation deadline entered _present_now during the same callback. This copies four chronological packed histories, formats all applicable strings, reshapes changed lines, prepares three chart meshes and labels, and requests a redraw. The latter submits cached text and geometry in _draw; elapsed draw submission is separate from processing. Godot can still perform lazy glyph and renderer work during or after submission. The old chart-label localization and graphless Micro adverse case do not prove a font/GPU or graph-only root cause.
- The first corrective commit 8b2218d378015336147418c727c341201d7622fc defers coincident scheduled presentation by one callback, with mandatory fallback on that next callback even if acquisition is due again. Sampling coverage, callback history and mode ceilings remain unchanged. Presentation can lag by one actual callback; no overdue burst, artificial timing or dropped sample is permitted. Explicit captures remain immediate. Source-inspection benefits are hypotheses, not quantified savings.
- Chronological ring copy uses at most two contiguous packed-array spans per field. This preserves exact empty/partial/full/wrapped values, while eliminating the four interpreted assignments per history entry. The bounded rate and peak window uses one traversal; reset no longer reduces an immediately discarded old population.
- Acquisition and model elapsed-wall subtotals are nested within sampling; sampling and presentation are nested in processing for scheduled callbacks. Do not sum nested values. OS scheduling can contribute to wall time; GPU execution is unobserved.
- The measurement commit c0899fcee298119dbd3a1c1a174c92a94f038fbc records the difference of existing cumulative processing and draw counters at each process_frame boundary, including zeros, in both arms. The reducer requires the entire vector to reconcile to the existing aggregate; the raw frame intervals, actual owner/history counts, Main-owned physical steps, presentation/sampling counts and phase counters are retained. This is not monitor scanout or OS CPU utilization.

## Prospective hosted campaign

Use the pinned official Godot, existing source and native manifest verification, original registered 60-second warmup, 12-second measurement, four balanced OFF/ON pairs per ordinary/actor workload and mode, unchanged 96-sample gate, separate 2-Hz cadence control, separate paused/large/active-publication survey and Blueprint pilot, and original Windows draw probe. No acceptance threshold changes: Micro 0.10, Compact 0.25, Expanded 0.50, Laboratory 0.75 ms per callback; paired median frame interval and native loss 5%. Preserve any failed/incomplete arm in its original folder. Original failure-stop policy retained. Off must have zero scheduled activity, including new counters.

Reuse original graphical regression population on Linux/Windows and full portable evaluator builder plus independent extracted execution. This activation tests candidate-vs-Off on each hosted platform; historical #796 results are a separate reference, not a fresh same-host cross-source comparison. The additional callback witness also changes test-harness work symmetrically in both new arms. Do not call historical/candidate differences controlled causal speedups. Fresh same-host interleaved baseline/candidate trials, literal Wave512/Mixed2048 workload qualification, full callback-ring saturation and sustained-duration qualification remain outstanding. Do not infer physical TITAN RTX performance from hosted rendering.

## Before/after disposition

| Metric | Historical Windows #796 | Candidate |
| --- | --- | --- |
| Primary enabled observer-budget failures | 9/32 | Unmeasured |
| Compact actors observer mean | 0.26350–0.29702 ms | Unmeasured |
| Micro actor worst observer mean | 4.73237 ms | Unmeasured |
| Laboratory actor median native loss | 9.18% | Unmeasured |
| Original ordinary Compact p95 effect | +20.80–68.10% | Unmeasured |
| Original ordinary Compact p99 effect | +10.24–49.17% | Unmeasured |
| Repeated Compact actor worst observer mean | 2.53716 ms | Unmeasured |

See the immutable #796 numerical-disposition.md for every original population and limitations. No candidate receipt exists at registration. An artifact or functional CI pass alone cannot close adverse numerical tails.

## Owner evaluation route

After source-bound package and independent extracted execution are available: use the unchanged evaluator verification route and short writable extraction directory. Verify first, then compare Off/Micro/Compact on the same camera and workspace settings, first ordinary then actor-rich; inspect both short and sustained frame pacing. Repeat with expanded/Laboratory, change modes and workspace, freeze and export, replace World, close normally. Use the retained evaluation guide for exact registered measurements. Confirm Windows 11 / Ryzen 5 5600X / TITAN RTX / 1920x1080 settings and save actual raw receipts. The original 1.49 GB portable package remains necessary for this initial full-custody replay; a small verified delta with manifest and launcher continuity is not yet delivered. Do not substitute the historical package for the corrected one. No mainline merge before physical acceptance and final main reconciliation.
