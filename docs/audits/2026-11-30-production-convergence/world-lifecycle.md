# Resident World lifecycle production review

**Production candidate / Draft / HOLD.** This record covers LW1–LW3 and LC1 in
PRODUCTION-CONVERGENCE-CLOSEOUT-001. It does not establish owner physical acceptance
or reuse the research programme's performance results as production measurements.

## Final qualification addendum — 2026-12-01

**LW1–LW3 and LC1 passed combined source qualification and remain Draft/HOLD for
owner physical acceptance.** The local attempts below are the original checkpoint
record. Later hosted evidence closes its sanitizer, comparison and application
gaps without changing those historical failures into successful local runs.

| Completed gate | Evidence and scope |
|---|---|
| Combined exactness | [Wave/native evidence](wave-native-results.json): 111 eight-channel comparisons over 37,400 ticks, plus 30 coordinate/epoch comparisons. The wide population includes sleeping Worlds, scheduled wakes, regions, pressure and reactive scenes. |
| Optimized sanitizers | [Corrected campaign](https://github.com/techrote/cybersand/actions/runs/46527829427): 24/24 focused invocations under ASan/UBSan with leak scanning, and 24/24 under TSan. Separate continuation, residency/lifetime and deadline fixtures ran in both modes. Production Wave shortcuts remained enabled with four independent derived-state diagnostics. |
| Full Native | [Run 46535817419](https://github.com/techrote/cybersand/actions/runs/46535817419), source `2bf2edad62f8d2eca96be9c54e81bdfb619f848c`: all six families and the aggregate passed. |
| Windows/Linux application | [Run 46535817442](https://github.com/techrote/cybersand/actions/runs/46535817442), the same source: all 34 Windows and 36 Linux shards, source builds, coverage aggregates and graphical Workbench smoke passed. |
| Durable invariant coverage | [Five-mode receipt record](simulation-derived-state-ci.json): 21 cases in each of normal, verification, forced fallback, ASan/UBSan and TSan; all 105 executions and 171 retained evidence digests verified independently. Native inputs match the combined production implementation. |
| Matched lifecycle/performance | [Qualified performance and memory](native-performance-qualified.json): 378 completion-guarded executions, including bounded Windows and Linux lifecycle comparisons and the fresh reactive confirmation. Exact semantic windows, CPU scope, memory units, negative results and artifact identities are retained. |

The Windows 16,384² full-temperature active World teardown median improved from
1,398.1437 to 335.3540 ms. This is a native synchronous-destruction result.
The Linux 8,192² lifecycle apparatus left approximately 4.2 MiB more immediate
post-destruction process RSS while live RSS differed by at most 0.10 MiB; allocator
retention is an inference, and repeated large-cycle RSS growth was not measured.
The performance record also retains the small repeatable combustion cost.

Source-matched runtime publication completed at
[`566953f0f8d1e800a6a431d2b9e0e9cb409d2203`](https://github.com/techrote/cybersand/commit/566953f0f8d1e800a6a431d2b9e0e9cb409d2203)
from application source `fdd5b1dfade910f7f61eeb70991eea96ce56494b`.
The [mission ledger](README.md) owns final runtime/evaluator identities and later
checkpoint CI. Full graphical cold/settled cadence and memory comparisons,
owner physical acceptance and explicit merge approval remain outstanding.

## Source custody and implementation

| Role | Identity |
|---|---|
| Accepted production base | `2e8d81dd9510657e537e52a6e9e493e9576bf89c` |
| Research closure / PR #804 | `c87b18e870c2428c1216dc3d5ba8f721c97fb833` |
| Independently authored LW/LC source | `e05402a2f` |
| Focused tests, apparatus and domain contracts | `6b34376c2` |
| Combined production source | `06807a3a484738f612015458c3f61bd2a154814a` |

The source changes are confined to `native/src/world.cpp`, private members in
`native/include/cybersand/world.hpp`, and restoration in
`native/src/world_pressure.inc`. The principal owns the consolidated
[protected-source transition](protected-source.md); this lane does not add a
competing intermediate transition or alter the frozen catalogue lock.

The canonical research FINAL, manifest and both 001D/001E handovers were read
before implementation, together with the four candidate specifications and the
complete applicable protected-source transition chains. Production changes retain
their exact invariants while using domain names and explanatory comments.

The resident view reserves capacity when storage is admitted, including bulk
`reserve_region`, instead of allocating during its first tick-boundary rebuild.
Individual growth is geometric and bounded by maximum chunk capacity. Current
resident and growth-reservation estimates include the view's actual capacity and
the per-chunk deadline summary. This changes storage accounting, not configuration,
physical hashes, receipts, serialized fields or material laws.

Destruction builds a descending-address release list and frees each chunk before
normal member cleanup. All preparatory work is within the failure handler; if it
cannot complete, ordinary synchronous member destruction remains intact.
The optimized order applies to the World destructor. Default move assignment is
correctly supported and tested, but destruction of its overwritten map retains
the standard container order and is not included in the LC1 performance claim.

## Activation, deadline and ownership audit

| Surface | Preserved invariant |
|---|---|
| Direct dirty writes, neighbor wakes and keepalive | Every block activation also sets the owning chunk active. |
| Owner merge of job mutations and keepalive | Chunk and block activity are published together after the phase barrier. |
| PressureFlow deferred row wakes | Worker row work is followed by owner publication of chunk activity before `finish_tick`. |
| Wave write reduction | Changed half/block metadata marks its owning chunk active; inert skips preserve the original no-change observations. |
| Transient body masks, ballistic deposits and inertial changes | Existing wake/dirty paths reach the same chunk activity invariant. |
| Direct scheduled-wake writer | A newly earlier block deadline lowers `earliest_interaction_tick` on the owner. |
| Job deadline reduction | The owner barrier lowers the same summary; no worker writes shared summary state. |
| Included deadline consumption | A full `begin_tick` pass consumes due work and recomputes the conservative minimum. |
| Excluded due work | The authoritative deadline remains pending and the summary remains overdue; re-entry is never suppressed. |
| Physical restoration | Restored block state is authoritative; summary value one forces a complete first metadata pass. |
| Chunk membership | `ensure_chunk` is the sole insertion path and invalidates the view after successful insertion. |
| Rehash and clear | Both hash reservations and clear are audited; bulk reserve invalidates even without insertion. |
| Default World moves | Ownership and the cached pointer/coordinate vector move together; construction and replacement are exercised. |
| Failed World retirement | Both pool dispatch modes retire borrowed task access before return. Owner-side failures quarantine the World after dispatched work has drained. |

Repository-wide searches found no other `chunks_` mutation or block-deadline writer.
The view is only read by the three owner passes, and all pointers remain owned by
the map. Member destructors retain no callback that dereferences a released chunk.

The combined Wave/LW source was independently checked after reconciliation:
Wave certificates invalidate on owner edits and positive mass writes, epoch clear
changes only epoch bytes, and active summaries are still published at the existing
owner barriers. No interaction defect was identified by that source review.

## Focused Linux execution

The first optimized compile was killed by the constrained execution environment
without a C++ diagnostic. A bounded GCC 14.2 `-O0 -g0` build with aggressive compiler
garbage collection completed in 59.56 seconds (358,416 KiB compiler maximum RSS).
Both `CYBERSAND_VERIFY_ACTIVITY_SUMMARIES` and
`CYBERSAND_VERIFY_RESIDENT_ORDER` were enabled. These timings describe compilation,
not simulation performance.

The unchanged `settled_world_discovery` object was shared with the Wave lane only
after independently hashing its source and four transitive local headers. All five
inputs matched and none depends on World layout. The changed World, render bridge,
C adapter and fixture translation units were compiled from this lane's source.

| Focused test | Result |
|---|---|
| `test_persistent_area_residency_lifetime` | PASS, 167 checks; independently counted storage, immutable leases, failed-World retirement, and new traversal/lifecycle cases. |
| `test_stage3b_sparse_activity_deadline` | PASS; sparse producer activity and deadline regressions. |
| `test_persistent_area_continuation` | PASS; 288-tick sliced continuation crosses the epoch wrap and agrees at 1/4 workers; refusal atomicity and three-area restoration retained. |
| Sleeping restored deadline | PASS at 1/4/12 workers; capture at tick 1, 64 excluded ticks, identical reaction at tick 149 after re-entry. Physical/state hashes, both liquid projections, quantity ledger, CYPS bytes and activity/dirtiness agree every tick. |
| Resident view lifecycle | PASS at 1/4/12 workers; first tick, reserve without insertion, growth, move construction, move assignment and clear perform no hidden allocation during the reserved tick. |
| Synchronous destruction | PASS across 32 lifetimes, including 16 injected scratch-allocation failures; counted owned allocations return to their pre-World level. |

The residency fixture also independently counts full admitted 128-chunk growth:

| Workers | Reserved bytes | Actual requested allocations | Headroom |
|---:|---:|---:|---:|
| 1 | 52,942,008 | 51,955,930 | 986,078 |
| 4 | 52,942,368 | 51,956,482 | 985,886 |
| 32 | 52,942,816 | 51,958,274 | 984,542 |

These are allocator-requested bytes in the documented Current/FreeMass domain,
excluding allocator metadata and OS stacks. They are not process RSS and do not
establish a graphical retained-memory comparison.

## Combined local sanitizer attempts

The combined source was also submitted to one ASan/UBSan build, one bounded
lower-optimization retry, and one TSan build, with all five Wave, epoch and
resident diagnostic switches enabled. No other heavy native compilation ran
concurrently. Each compiler process was terminated externally before producing
`world.o`; the only diagnostic was `Killed signal terminated program cc1plus`.
Source and header hashes were checked before and after each attempt and remained
unchanged. These attempts did not execute tests and provide no sanitizer pass or
source-level failure evidence.

| Mode | Optimization | Compile time | Compiler maximum RSS | Result |
|---|---|---:|---:|---|
| ASan/UBSan | `-O1 -g0` | 51.37 s | 378,240 KiB | Compiler terminated; no test binary. |
| ASan/UBSan bounded retry | `-O0 -g0` | 22.93 s | 248,516 KiB | Compiler terminated; no test binary. |
| TSan | `-O1 -g0` | 57.74 s | 354,116 KiB | Compiler terminated; no test binary. |

Exact flags, checkout identities and compiler results are retained in
[`world-lifecycle-results.json`](world-lifecycle-results.json). The addendum above records the later hosted combined
sanitizer passes. This local environment limitation remains preserved and does
not count as sanitizer execution.

## Permanent apparatus and subsequent qualification

The separate `persistent-area-test` and `persistent-area-residency-test` Makefile
targets always enable the two resident invariant verifiers. Their ASan/UBSan and
new TSan targets preserve the same fixtures. The ordinary lifetime test injects
allocation failure; ASan builds retain native allocator interception and redzones.

[`world_lifecycle.cpp`](../../../native/bench/world_lifecycle.cpp) provides bounded
construction, reservation, temperature, optional active-island and retirement
measurements. It sets the application's actual parallel threshold of two and
sizes scheduling scratch independently of resident area. `destroy_ms` brackets
only `world.reset()`, excluding accounting, memory observation and sample reduction.
Memory fields distinguish native owned estimates, live/retired RSS, raw OS
high-water and the maximum of observed RSS/high-water. Source identity is supplied
explicitly through `CYBERSAND_BENCH_SOURCE` or the Makefile's
`WORLD_LIFECYCLE_SOURCE` variable; unspecified development builds label that gap.

Local smoke execution passed empty+temperature at 512, an active+temperature
island at 1024, a zero-tick lifetime, and rejection of a negative side. These are
apparatus checks on the bounded development build, not before/after performance
evidence. Later hosted Windows/Linux comparison, combined sanitizers, full Native
and application qualification passed as recorded above. The principal's
[mission ledger](README.md) owns runtime/evaluator delivery and the remaining
owner-acceptance disposition.
