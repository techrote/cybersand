# Wave and epoch production review

## Scope and source

This review covers the Wave v2 and EP1v2 implementation originating in local component commit `3e0bbf40f9ef279c1939f1406fed2dbf332b0cac`, integrated into published source `06807a3a484738f612015458c3f61bd2a154814a` on accepted main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. Research provenance is PERF-ENGINE-001 closure `c87b18e870c2428c1216dc3d5ba8f721c97fb833`.

The canonical synthesis, machine manifest and both candidate handovers were read before implementation. Research scripts were used as a specification in a disposable reference tree. Production source was reviewed and rewritten with domain names, explanatory invariants, durable diagnostics and focused tests.

**Wave v2 and EP1v2 completed Linux native correctness and sanitizer qualification inside the combined production stack.** The authoritative hosted source is `5d8dc875967b9036a53320f2ba7a03692e423650`; its native inputs are unchanged from the integrated source above. No blocking native source defect was found in source review or completed qualification. The production candidate remains Draft/HOLD for owner physical acceptance.

## Wave and epoch invariants

The inert-column certificate excludes both Water and Oil, requires current zero head and appropriate solid/empty metadata, and is invalidated by owner wakes or positive Water writes. It is non-authoritative: it is neither serialized nor hashed. Occupied body rows are stored as mask-local offsets; clipping avoids forming an unrepresentable signed endpoint. The conservative rectangle path remains available and has a dedicated compile-time qualification mode.

Inert-prefix trimming retains boundary rows and reconstructs the full skipped prefix when upward overfill requires it. The permanent empty-derived lifecycle suite now forces this fallback after constructing and warming an empty World.

Each flux task refreshes its half's zero-flux claim before apply. A row is skipped only with zero incoming transfer as well. The diagnostic build runs the original face calculation and independently checks every face in claimed halves, including clean interiors. Diagnostic-only arrays and sweeps are absent from release code.

The epoch clear keeps the exact eight-bit contract. Directory slices are disjoint, their context remains alive until synchronous dispatch returns, and outlying resident chunks are cleared by the owner. Unsigned membership subtraction handles widely separated legal coordinates. The epoch is reset to one exactly as before.

## Combined resident lifecycle review

The combined source was inspected after integration. Every authoritative block activation sets its owning chunk active before the finish pass. Pressure row workers defer the shared chunk flag to the owner merge, which completes before that pass.

Direct wake scheduling and deferred effects lower nonzero deadline summaries conservatively. The begin pass recomputes remaining deadlines; excluded due blocks retain overdue summaries, so selected-region pause cannot suppress re-entry. Restore forces the first metadata pass to rebuild the summary.

All chunk-map mutations were inspected: constructor reserve, insertion, reserve-region rehash and clear. They admit capacity and invalidate the resident-order cache. Chunk pointees remain stable across rehash. The cache preserves exact map iteration order and refreshes again after events, ballistic deposits, pressure preparation and Wave neighbor admission.

Epoch clearing precedes activity skips and uses the authoritative directory/map independently of the resident-order cache. Wave scheduling remains independent of ordinary chunk activity, and its owner reduction retains block/chunk activation coupling.

LC1 completes allocation and address ordering before resetting any owned chunk. Allocation failure falls back to complete synchronous member destruction. Existing owner rules require pool jobs to be quiescent at World destruction. The default World move assignment still destroys its overwritten map in normal map order; the destructor's speedup must not be advertised as a measured move-assignment speedup.

## Qualification methodology review

The baseline is built from accepted source and linked against the same public-API harness; it contains none of the candidate's certificate classification. The per-tick oracle retains physical hash, state hash, both liquid projections, Water quantity, body/contact impulses, render-dirty state and activity.

The parser rejects missing, malformed, truncated or reordered observations, and subprocess failures cannot pass. Its three negative-control tests passed locally, including a mutation in every one of the eight channels. Boundary controls compare every epoch and coordinate witness row at 1, 4 and 12 workers.

Executable hashes use raw bytes. Source/harness inputs and source identity are checked before and after compilation, and executables are rechecked after campaigns. Fixture environment handling removes inherited benchmark overrides. Gameplay Water tunables and parallel threshold match current application configuration.

The Water quantity scalar observes bulk Water within the authored canvas; the canonical hashes and separate ballistic tests cover global parcel ownership. Most authored differential cases use six workers, with selected additional 1/4/12 variants. Native equal-tick performance measurements do not replace graphical cold/settled or equal-wall-clock memory measurements.

Windows process CPU measurement now uses `GetProcessTimes`. The corrected harness checks the World failure state and completed semantic clock after every requested tick and rejects incomplete work. Current case flags were checked against supported harness switches.

## Completed qualification

Detailed source identities, fixture counts, artifact URLs, digests and preserved failures are in [wave-native-results.json](wave-native-results.json).

| Qualification | Result |
| --- | --- |
| Wave differential against accepted main | 23 cases, 55 comparisons and 19,500 compared ticks; all eight channels exact |
| Wide differential, including pressure, reactive and sleep/wake workloads | 25 cases, 56 comparisons and 17,900 compared ticks; all eight channels exact |
| Signed-coordinate and epoch witnesses against accepted main | 30 comparisons, 19,920 trace rows at 1/4/12 workers; exact |
| Combined focused normal, independent verification and forced-rectangle controls | 24 invocations passed in each mode |
| Optimized focused ASan/UBSan | 24 invocations passed; leak scanning enabled |
| Optimized focused TSan | 24 invocations passed |
| Full Native core | All 192 registered tests passed in normal, ASan/UBSan and TSan families |
| Remaining Native families | Both soliding families and worldgen passed; final aggregate passed |

The corrected Wave and wide jobs are in [run 46527829427](https://github.com/techrote/cybersand/actions/runs/46527829427). They include cold and settled Worlds, moving and relocated masks, delayed Water edits, overfill fallback, clipping, ballistic/spill interaction, extreme legal Wave tunables, multiple wraps, sparse/deadline scenes and the inherited reactive fixtures. Separate persistent-area continuation and residency/lifetime suites were executed explicitly in every focused mode.

Both authoritative oracle ZIPs were downloaded and checked against their published SHA256 digests. All 159 process traces were independently reparsed, checking every tick and all eight fields. Every process completed its requested semantic ticks; all trace bytes also match the original campaign. The 45 coordinate/epoch trace logs were independently reparsed and compared. Eighteen observation-bearing focused logs match normal mode exactly under both optimized sanitizers.

The complete Native source run is [46527830123](https://github.com/techrote/cybersand/actions/runs/46527830123). Worldgen includes sixteen executions in each of its normal and sanitized groups, 774,842 semantic-plane assertions per run with no failures, and 154 CLI material-accounting invocations.

## Preserved apparatus failures and corrections

The original focused builder enabled `CYBERSAND_WAVE_VERIFY_NOWET` under both sanitizers. That macro deliberately executes the original Wave loops and checks skip claims. Those original results are retained as diagnostic-control evidence. Corrected `asan` and `tsan` modes omit only `NOWET`, retain the other four derived-state diagnostics, and execute production shortcuts. Actual artifact manifests confirm these flags and identical native/test source inputs. A permanent regression preprocesses the real Wave source to enforce this distinction.

The original diagnostic TSan job passed twenty-three focused fixtures; spill exceeded its 600-second subprocess allowance. The partial log contains 38 PASS lines and no TSan warning or fatal marker. The unchanged spill test subsequently passed all 47 registered tests in approximately 767 seconds under a bounded 1200-second allowance.

This retry used a byte-identical executable: `c6c8627ca2fa9d06c0689cbf936c464be97193a34862b6fada709d9c167768dc`. Native input hashes and the spill test hash also match exactly. Its completed output digest matches earlier normal and diagnostic controls. This establishes an insufficient timeout as the cause without rewriting the original failed job as successful. The failed artifact and partial log remain in the JSON record.

Standalone Make sanitizer targets were aligned with the same optimized four-diagnostic modes after qualification. The ordinary Make target retains the original-computation control with all five diagnostics. A new regression expands actual Make recipes and compares diagnostic and sanitizer flags with the Python modes. All four mode regressions passed locally; production source and fixture assertions were unchanged. The principal's final readiness checkpoint owns the hosted guard for this tooling change.

## Evidence custody and residual scope

Before the temporary executor was lost, 21 local release invocations and 22 diagnostic invocations passed. The latter included fourteen existing ballistic tests and three existing signed-inertial tests. Eighteen local lifecycle/coordinate/epoch comparisons matched exactly. Original local logs and input/executable manifests could not be recovered; observed counts and comparison digests are retained without inventing missing custody.

A fresh executor was used to inspect independently retained hosted artifacts and validate the Make mode regression. Eight hosted ZIPs were downloaded and verified, including the original timeout, its unchanged-binary retry, both optimized sanitizer runs and both generations of oracle populations.

This record qualifies native simulation changes. Host-worker lifecycle, Windows execution, graphical cold/settled behavior, memory measurements, runtime publication and the evaluator are recorded by their responsible lanes. No graphical performance claim or owner acceptance is inferred from these native results. Combined protected-source history is recorded in [protected-source.md](protected-source.md); the principal retains branch and publication custody. Neither #800 nor #797 was absorbed, and future ObjectShard convergence still requires semantic review of W3 and renewed W4 verification.
