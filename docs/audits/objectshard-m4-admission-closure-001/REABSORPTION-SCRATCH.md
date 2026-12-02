# Shared destination scratch: return to native matter

## Defect and minimal correction

The overlap optimization uses bounded touched-index lists to avoid clearing two complete World arrays on every motion interval. Final integration review found that `prepare_reabsorption()` also uses the destination array: it performs its existing dense clear and marks every native destination for a settled structural body's return. Those authoring marks bypass the motion helper's touched-index list. A later sparse reconciliation could therefore treat real empty destinations as already reserved.

This is a material-placement correctness defect even when total quantity remains exact. A bounded native witness promotes a 3×3 Wood body, exercises one of three return paths, then moves it one cell into three actual Sand cells. The control uses the former dense clearing policy. Before repair, the sparse candidate sends all three Sand payloads to different destinations and requires 25 probes instead of the control's 12. The problem occurs after a partial refusal at the ninth cell, cancellation of an accepted complete plan, and successful return followed by ordinary rediscovery and promotion. In every case the witness still accounts for exactly three Sand cells and nine Wood cells.

Commit `4e67bd7af` adds one production assignment: `reserved_destinations_dense_=true` immediately before the authoring path's existing full clear. It executes before any possible marked early exit. The next normal reconciliation performs a complete clear, clears the prior touched list and resets the flag. The ordinary sparse motion helper, displacement priority, relocation budget, material laws and allocation limits remain unchanged. The rare explicit authoring boundary pays one correct dense reset.

Independent searches by all three specialists found only constructor zero-initialization, this authoring path, and the existing reconciliation helpers writing the destination array. Ingress exclusion has no additional writer. Initialization is constructor-only; there is no later resize that could invalidate a retained index. Existing dense fallback on exhausted tracking capacity remains intact. No new exception path or material authority is introduced.

## Native causal qualification

| Run | Source and observation | Result |
|---|---|---|
| Initial two-path red | Fresh native build; partial refusal and cancellation against dense control | 13,963 checks; 8 failures. Both actual Worlds differ and all three expected Sand destinations differ. |
| Final three-path red | Final test bytes linked against the exact original red native objects, with every input and object hash retained | 14,080 checks; 15 failures. All three return paths differ; 25 versus 12 probes. |
| Final three-path green | Fresh source build with the minimal correction | 14,080 coordinator checks; no failures. Exact full-World payload and occupancy equality; canonical state/temperature destinations; 12 versus 12 probes. |
| Admission regression | Same fresh corrected source build | 28,092 checks; no failures. |

The final red and green use byte-identical test source. The first native red retained an earlier two-path version; it is preserved separately rather than relabeled. These are actual native World/Coordinator transactions with value pose samples, and make no Godot/Rapier or rendered claim. The corresponding existing actual-engine return and capacity-recovery witnesses are separately included in the final source-bound hosted closure.

The first ASan/UBSan build, using two compile jobs, did not reach tests: GCC reported that `cc1plus` was killed while compiling `world.cpp` after 101.88 seconds. No more specific kill cause was available. That incomplete attempt remains retained. A fresh single-job retry with the identical native input digest and compiler flags completed and passed **14,080 checks with zero failures**. LeakSanitizer was disabled; no leak-sanitizer pass is claimed. The earlier incomplete build is not relabeled as a successful run.

## Custody and performance scope

[The complete review](reabsorption-scratch-review.json) binds source inputs, compiler flags, object and binary hashes, raw logs, process outcomes and the three paired-world receipts. [The original archive](reabsorption-scratch-originals.tar.gz) includes the full source snapshots, all original build/test logs and manifests, the exact source correction, and the final red control driver. Failed attempts remain unchanged. Compiled object and executable bytes are identified by hash; the archive contains the source and commands needed to reproduce them, while the original local test executables remain retained.

Archive: **449 members**, 2,379,100 bytes, SHA-256 `f012f61ec42203bb1065124b6bf39936fb864df79a4e6a588db901e9e84d0218`. Every archived member was reopened in a separate verification pass and checked against its recorded byte length and SHA-256 after sealing.

Earlier native microbenchmarks, actual-engine ABBA, the environmental population matrix and stall traces retain their original source/runtime identities and unfavorable results. They did not exercise this explicit return boundary and are not reassigned to the corrected runtime. The final cumulative candidate requires its fresh native and backend provenance plus its own full hosted qualification. Structures remain disabled by default, the selected backend is unchanged, and the 32,768 rectangle cap remains intact.
