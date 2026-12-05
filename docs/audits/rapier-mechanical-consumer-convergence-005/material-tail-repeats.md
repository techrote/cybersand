# Bounded material synchronization tail repeats

The original 32-profile material campaign contained a **3,056,620 µs** cold interval for four bodies, one native worker and one solver segment. Its population-synchronization timer was **2,917,289 µs** and its nested solver timer **2,048 µs**. That observation remains valid adverse evidence; it must not be described as a three-second solver step.

Three fresh-process repeats of the unchanged `(4 bodies, 1 worker, 1 segment)` and `(12 bodies, 1 worker, 4 segments)` profiles did not reproduce that multi-second synchronization delay. They did expose smaller tails, including a separate post-mutation **107,196 µs** interval whose nested solver time was **77,819 µs**. The cause of either class of outlier is unresolved. This is a bounded diagnostic, not a complete replay or replacement of the original 32-profile population.

## Method and identity

The wrapper overrides only the original benchmark's `run()` selection. Each process calls the unchanged `profile()` implementation twice, in AB, BA and AB order. Each profile still constructs actual Wood, admits bodies through the production native/material owner, advances gravity/contact, measures 48 cold and 48 settled intervals, performs six material cuts, installs changed geometry, admits the new fragment, delivers the finite wake command and measures 32 post-mutation intervals. All original per-row physical checks remain in place.

The independent material reader is retained with one explicit change to its expected profile census: these two registered profiles replace the full 32-profile expectation for this diagnostic only. The original reader and derived reader are both retained and hashed. Its material, population, duration, finite-value, empirical-quantile, tick/segment and retirement checks are unchanged. Missing profile, incorrect profile identity, material loss, wrong consumed-step count and missing timer controls all failed as intended.

All three processes exited naturally with zero status and clean diagnostics. They passed **13,719 application checks** and **22,158 independent reader checks**, with no source drift. Original and repeated engine-reported hashes match for the benchmark, mechanical owner, interval owner, material adapter, native runtime and backend. The final pinned native runtime is `55b4387e1f62c46f68a0ef0b27fa9509e9c92ca2cb9e4bdaa1d4c824f43f594d`; the selected backend remains `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`. The engine is the pinned official Godot 4.7. The benchmark SHA-256 is `43d7e517cdecae1d44313016f2733211d1178c285617e714135b3df6561a05c4`.

## Retained results

Every value below is in milliseconds. Each worst value is a measured interval; nested timers must not be summed with the inclusive total.

| Profile | Repeat | Cold p50 | Cold worst | Settled p50 | Settled worst | Post-mutation p50 | Post-mutation worst |
|---|---:|---:|---:|---:|---:|---:|---:|
| 4 bodies, 1 segment | 1 | 3.084 | 7.558 | 2.689 | 5.610 | 3.000 | 11.045 |
| 4 bodies, 1 segment | 2 | 3.026 | 5.165 | 2.942 | 9.473 | 3.183 | 6.482 |
| 4 bodies, 1 segment | 3 | 2.589 | 3.928 | 2.622 | 3.561 | 2.903 | 3.959 |
| 12 bodies, 4 segments | 1 | 9.831 | 38.582 | 9.803 | 12.681 | 11.129 | 17.234 |
| 12 bodies, 4 segments | 2 | 10.047 | 13.594 | 10.445 | 17.973 | 11.081 | 16.049 |
| 12 bodies, 4 segments | 3 | 9.516 | 12.451 | 10.080 | 24.124 | 11.079 | 107.196 |

The largest repeated cold interval, 38.582 ms, spent 29.663 ms in population synchronization and 0.429 ms in the solver. The separate 107.196 ms post-mutation interval spent 3.934 ms in population synchronization and 77.819 ms in its nested solver calls. Neither measurement isolates CPU scheduling from backend work. No new backend correction is selected on this evidence.

## Capacity and scheduling limits

The bounded run was from **22:17:18.977 to 22:17:35.654 UTC on 3 December 2026**. Other team Godot/compiler jobs were stopped; host contention outside the team was uncontrolled. Available one-minute load fell from 2.060 to 1.832. The process reported nine logical processors and affinity to nine CPU IDs.

Cgroup quota, throttling and cpuset files were unavailable in the actual child-launch namespace. `/proc/self/cgroup` was exposed, but neither `/sys/fs/cgroup` nor CPU pressure files were available. These absences are recorded individually. Nine allowed CPU IDs do not prove nine cores of usable CPU capacity or exclude hidden ancestor throttling.

The native worker count was one in both diagnostic profiles. The engine settings reported `threading/worker_pool/max_threads = -1` and `physics/2d/run_on_separate_thread = false`; they do not expose the selected Rapier pool's actual size. Sampled total process thread peaks were 30, 30 and 26, including all engine/native/backend threads. They must not be relabelled as mechanical worker counts.

The original complete run overlapped a vehicle glider process during later profiles. Its timestamp context remains separate. These repeats neither prove that overlap caused the original tail nor establish a pinned/GCC14 compiler comparison. Fresh-process and reused-process startup scopes are also recorded. No graphical FPS, owner-machine responsiveness or universal latency bound is claimed.

## Evidence custody

The [machine-readable receipt](../../../tools/rapier_mechanical_consumers/evidence/material-tail-repeats-linux-20261203.json) preserves both original selected rows, the original terminal/process identities, every repeated timing and material population sample, capacity availability, source hashes and the five controls. The external archive `material-tail-repeats-linux-20261203.zip` contains 15 original files plus its immutable inventory, including the complete original material log, original process receipt, unchanged benchmark, wrapper, both readers, repeat commands and all three process logs.

The archive is **454,165 bytes**, SHA-256 **`0582faa88367bd53a1519e22bb2882e19bc917144d9e94844654d3daa3c2efd0`**. It is retained outside Git for the principal's evidence upload. Runtime bytes are identified, not embedded. The observed convergence candidate remains Draft/HOLD.
