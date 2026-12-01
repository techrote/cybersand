---
title: World laboratory instrumentation source transition
status: Current
document-kind: evidence
scope: Exact per-file compatibility admission for optional World phase clocks; Draft-HOLD
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [native-lane.md, ../../operations/material-catalogue-shadow.md]
---

# WEB-PERFORMANCE-LAB-001 World instrumentation source transition

**Research / Draft-HOLD.** This record admits the exact optional instrumentation
edit to one protected, non-identity consumer under the user's performance-lab
implementation mandate. It follows the established
[reviewed per-file transition procedure](../../operations/material-catalogue-shadow.md#reviewed-per-file-transitions).
It records the mission's native-lane source review and retained execution
evidence; it does not assert an external human review, owner browser acceptance,
or permission to merge. PR #830 is also GitHub issue resource 830.

## Exact source custody

| Field | Retained value |
|---|---|
| Protected consumer | `native/src/world.cpp` |
| Previously admitted LF SHA-256 | `9cdc78a8f14122c68f1d0357d75bf9b40dcb62c9ca563b6f33de2f5a0ddbda10` |
| Reviewed new LF SHA-256 | `2ff18e09248647d3f98fd48d1af5accac3cdf71d715400501e20d6277edd128f` |
| Commit introducing these exact bytes | `f70455b50cf54e7caaa85b82b343cb11b9b4b26c` |
| Mission intake comparison | `83f68cca90dc3b221eed54a39c63d74be24ebdf4` |
| Previous admitted World source commit | `378c478b800a87075f8f35fa24df9c3860720300` |

The intake contains the previously admitted World bytes. The new source commit
descends from both the previous admitted commit and the intake and is retained
in this branch's history. Its World bytes match the current working file. The
compatibility lock, `BASELINE`, material identities, catalogue/capability
digests, retained vectors, and validation logic are unchanged. The only checker
edit is the append-only entry carrying the values above.

The GitHub commit comparison independently reports the retained source as 117
commits ahead, zero behind the previous World transition, with
`378c478b800a87075f8f35fa24df9c3860720300` as the merge base. The local partial
checkout lacks the old compatibility baseline objects, so its full guard
attempt correctly fails historical authentication. Full-history CI must
authenticate the committed record; neither that missing history nor an
uncommitted audit file is treated as a passing check.

The first hosted provenance check correctly refused the unregistered World
bytes. This follow-up supplies the explicit review record and source-custody
chain instead of refreshing the lock. A future merge must retain the named
source commit with a merge commit; squashing or rebasing it away would break
the established checker contract. The mission remains Draft-HOLD.

## Reviewed change and ordinary path

Every added statement in `world.cpp` is inside an explicit
`#if defined(CYBERSAND_PERFORMANCE_LAB)` block. The additions read a steady
clock, write laboratory timing fields, or expose a copy of completed pool
timing. They do not read the clock to choose simulation work. The existing
tick index, epoch reset, event admission, pressure preparation, Wave advance,
material traversal, phased job ordering, effect merge, sleeping/activity
bookkeeping, settled discovery, and pressure-certificate calls retain their
original statements and order.

The companion World header includes a laboratory header whose contents are
entirely macro-guarded, and its extra accessors/storage have the same guard.
The persistent pool uses guarded task-span accounting; its ordinary branch
calls the original task function directly. In the instrumented branch, all
worker accounting writes finish before the existing completion edge in both
pool modes. Owner readback happens after that edge. No new timing value enters
material logic, persistence, physical hashes, scheduling admission, or Rapier.
All translation units in a laboratory executable must use the same macro
setting; this instrumentation is not an ABI-mixed production toggle.

The retained [default-path audit](default-path-audit.json) compares the intake
and modified `world.cpp`, `world.hpp`, and `persistent_worker_pool.hpp` after
excluding only the explicit laboratory blocks, their empty guarded-header
include, and empty lines. All three ordinary paths match. Its protected World
hashes are exactly the two hashes above. Inspection of the source diff confirms
that no existing World statement was deleted or replaced. This is a textual
source proof for the disabled path, not a claim of compiler binary identity or
universal runtime equivalence. Ordinary product build commands do not define
`CYBERSAND_PERFORMANCE_LAB`; the dedicated laboratory builder explicitly opts
in with `--instrumented`.

The separate, default-off `CYBERSAND_PERFORMANCE_DRY_COLUMN` experiment lives
in `world_wave.inc` and was introduced after this retained source commit. This
World transition authenticates the phase-clock edit only; the experiment has
its own [proof obligations and qualification record](dry-column-experiment.md).

## Bounded execution evidence

[Hosted run 46552376103](https://github.com/techrote/cybersand/actions/runs/46552376103),
[native job 142318751391](https://github.com/techrote/cybersand/actions/runs/46552376103/job/142318751391),
compiled ordinary and instrumented executables from the exact retained
`f70455b50cf54e7caaa85b82b343cb11b9b4b26c` source using GCC 13.3:

- All 144 ordinary and 144 instrumented corpus rows passed: 12 registered
  workloads, worker counts 1/2/4/6, and three repetitions per combination.
- All 48 equal-work comparison groups preserved the complete terminal
  versioned physical, state, and content hash tuple. The campaigns also
  enforced per-fixture worker/repetition parity.
- Twelve additional instrumented sparse 512/1024/2048 rows, with worker counts
  1/4 and two repetitions, covered 300 measured ticks including epoch rollover.
  These are additional lifecycle observations, not 12 extra ordinary/instrumented
  pairs.
- The strengthened finite-number, exact-type, runtime, phase-clock and pool
  validator accepted all 300 retained native rows after the initial run.

Native artifact `15441574711` retains the compiler/build manifests, binary
hashes, complete raw receipts and comparison. Its ZIP SHA-256 is
`7fceb53e5e8f04ede3357d502581a44a51b0cbfaa07a5e472bf2d72aa39262ca`.
The archived `instrumentation-comparison.json` SHA-256 is
`e068bb4ebbc80a6a3477bcd48f099ed0a00f8c19e420b68e34d37cc10c235f99`.
The [native-lane report](native-lane.md) preserves the measured observer cost,
phase interpretation and limitations. These are cloud native-core measurements,
not browser or owner-hardware acceptance. Exact terminal hashes cover the
registered workloads and horizons, not every possible future interaction.

The independent pool-lifetime and timing-bound checks are retained in
[pool-validation.json](pool-validation.json): 509 lifetime checks and 19,944
timing-bound checks passed with both original completion modes exercised.
That earlier local receipt identifies its dirty intake source explicitly and
hashes the exact pool/header dependencies; it is not relabeled as a clean
hosted commit.

## Reproduction and admission boundary

Review the exact edit and custody before running the guard:

```sh
git diff 83f68cca90dc3b221eed54a39c63d74be24ebdf4 \
  f70455b50cf54e7caaa85b82b343cb11b9b4b26c -- native/src/world.cpp
git merge-base --is-ancestor 378c478b800a87075f8f35fa24df9c3860720300 \
  f70455b50cf54e7caaa85b82b343cb11b9b4b26c
git merge-base --is-ancestor f70455b50cf54e7caaa85b82b343cb11b9b4b26c HEAD
python3 tools/material_catalogue/compatibility.py --check
```

The last command requires this review record to be committed at `HEAD`; it
must continue to refuse a missing/uncommitted record, missing retained source,
an incorrect chain, identity changes, or any subsequent unregistered World
edit. The source-custody admission does not change those checks or extend this
bounded execution evidence into product convergence or owner acceptance.
