---
title: Unaligned botanical cache allocation and reservation evidence
status: Current
document-kind: reference
scope: Actual requested allocation, denied optional allocation, exact state, and retirement for bounded custom chunk geometries
canonical-for: []
last-reviewed: 2026-12-02
related-documents: [fallback-allocation-independent.json, prepared-persistence.md]
---

# Byte-fallback allocation and reservation

The selected native implementation `d504f3811456e3748bf76a4e4f85edca7b32de17`
passed **4,626 independent allocation and state checks** across the six bounded
cases below. This augments the original default-geometry residency probe; those
fixtures and their earlier receipts remain unchanged. No production native
input was modified.

| Chunk/core | Configured workers | Observed participating workers | Representation | Actual requested bytes per cache | Storage difference for 16 populated chunks |
| --- | --- | --- | --- | --- | --- |
| 18/6 | 1 | 1 | Packed | 41 | 656 |
| 18/6 | 2 | 2 | Byte fallback | 324 | 5,184 |
| 18/6 | 4 | 3 | Byte fallback | 324 | 5,184 |
| 18/6 | 6 | 4 | Byte fallback | 324 | 5,184 |
| 24/6 | 4 | 4 | Byte fallback | 576 | 9,216 |
| 30/10 | 4 | 4 | Byte fallback | 900 | 14,400 |

The short 18/6 cases did not observe all four or six configured workers. These
rows qualify reservation and actual allocation behavior for those configurations,
not complete worker scaling. The separate concurrent mutation fixture observed
all one/two/four/six workers with the same 18/6 fallback geometry.

## Independent accounting and refusal controls

The test derives expected bytes from public geometry without calling the cache
helper. It watches actual `operator new` request sizes only during native ticks.
Two equivalent Worlds are prepared at signed coordinates with 64 resident chunks
and 16 unfunded supported botanical structures. Optional allocations are denied
for one owner while the other can allocate normally.

Each case observed exactly 16 real denied cache allocations and 16 successful
requests of the independently predicted size. The total is **96 actual denied
allocations**. Cache allocation was refused without native failure. Every tick
preserved full state hash, physical hash, complete CYPS2 bytes, visited and moved
cell counts, and active-block counts between the literal and cached owners.

The exact storage-estimate difference between the two otherwise equal Worlds
matches the successful cache request bytes. Their declared worst-case reservation
remains identical before and after cache creation. This checks both resident
missing-cache admission and the transition to actual owned capacity: a cache
allocation cannot silently increase the previously declared bound. Actual
combined requested allocations stay below the sum of both declared reservations.
The refusal latch remains effective after memory pressure ends.

A fresh owner restored from the refused World is then allowed to construct its
derived state. Additional support-tissue edits and 16 further ticks preserve
exact state/work/save equality. All three owners are cleared and destroyed in
every case. The **18 World retirements retain zero requested bytes** beyond the
explicit 608-byte process-wide immutable policy bootstrap. These are requested
allocation observations, not OS working-set or allocator-retention measurements.

## Reproduction and scope

The existing `test_botanical_cache_residency` now includes the six cases in its
normal suite. `--fallback-only` runs just this bounded supplement; `--memory-only`
retains its original default-geometry scope. Allocation interposition remains
explicitly unsupported under ASan, where the sanitizer owns allocation hooks.
The normal Linux/MSVC path is required for the real refusal claim.

The test reused the frozen selected native objects with all three independent
botanical no-op, epoch-clear, and resting-metadata oracles enabled. All 98 recorded
native inputs were rechecked against the immutable public implementation before
linking. The original dirty development build metadata is retained, alongside its
proved equal-input mapping; it was not relabelled as a clean source build.

`fallback-allocation-independent.json` retains apparatus/object/binary hashes,
commands, actual CPU affinity, process exits, raw log hashes, and all observations.
No throughput claim is derived from this allocation-instrumented execution.
The cumulative candidate remains **Draft/HOLD** pending the complete admission
campaign and physical owner evaluation.
