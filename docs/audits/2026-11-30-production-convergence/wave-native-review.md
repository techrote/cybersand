# Wave and epoch production review

## Scope and source

This review covers the Wave v2 and EP1v2 implementation originating in local component commit `3e0bbf40f9ef279c1939f1406fed2dbf332b0cac`, integrated into published source `06807a3a484738f612015458c3f61bd2a154814a` on accepted main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. Research provenance is PERF-ENGINE-001 closure `c87b18e870c2428c1216dc3d5ba8f721c97fb833`.

The canonical synthesis, machine manifest and both candidate handovers were read before implementation. Research scripts were used as a specification in a disposable reference tree. Production source was reviewed and rewritten with domain names, explanatory invariants, durable diagnostics and focused tests.

**No blocking source defect was found in the A review or C's independent Wave/epoch review. This is a source review, not owner acceptance.** The production branch remains Draft/HOLD.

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

A Windows measurement issue was reported to the principal: `std::clock()` must not be assumed to represent process CPU on every Windows CRT. Explicit `GetProcessTimes` is required before making a Windows CPU claim. Current case flags were checked against supported harness switches; rejecting unknown future flags would make apparatus failures clearer.

## Evidence and limits

See [wave-native-results.json](wave-native-results.json) for the exact observed local and hosted results. Locally, 21 release invocations and 22 diagnostic invocations passed. The diagnostic set includes the existing fourteen ballistic and three signed-inertial functions. Eighteen lifecycle/coordinate/epoch comparisons matched optimized release observations exactly.

The temporary executor became unavailable before raw local logs could be uploaded. The JSON record preserves observations already inspected; missing input/executable hashes and raw logs are explicitly not invented. Hosted normal, verification, forced-rectangle and ASan/UBSan jobs independently completed all twenty-four combined focused invocations and retain source-bound artifacts. All eighteen observation-bearing lifecycle, mask and epoch logs match exactly across these four modes.

Local combined sanitizer compilation was killed by the environment without a source diagnostic. Tiny sanitizer apparatus probes are recorded only as environment evidence. The full Native core also passed all 192 registered tests in normal, ASan/UBSan and TSan families; soliding normal and ASan families passed. Focused TSan, accepted-baseline differential completion and the Native worldgen family remain in progress at the recorded checkpoint. Application behavior, published runtime custody, physical Windows measurements and owner acceptance remain separate gates.
