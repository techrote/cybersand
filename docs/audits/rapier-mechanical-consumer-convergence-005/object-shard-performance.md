# Actual coherent-material performance campaign

`godot/tests/benchmark_object_shard_owned.gd` measures the cumulative material
consumer through the supported production owner APIs. It performs no independent
solver advancement and supplies no synthetic native acknowledgement.

## Workloads and measurements

The full campaign has 32 profiles: populations 0, 1, 2, 4, 6, 8 and 12 with
native workers 1, 2, 4 and 6 at four segments per interval, followed by the
four-body/one-native-worker specimen at one, two, eight and sixteen segments.
Each nonempty body contains 90 actual Wood cells. Bodies start above a native
floor and can contact each other; the twelve-body layout forms four three-body
stacks. Native material and mechanics advance through the same owner, with one
native semantic tick and an aggregate mechanical duration of 1/60 second per
completed interval.

Each profile retains 48 measurements from its fresh falling population,
continues ordinary gravity/contact to interval 180, then retains 48 settled
measurements. Actual active/sleeping counts are recorded throughout; sleep is
not forced. Nonempty profiles then remove six witnessed structural cells, apply
and verify each resulting collider/mass/centre-of-mass/inertia update, admit the
separated fragment, deliver a finite upward impulse and retain 32 measurements
of continuing fragment mechanics. Exact material accounting and clock
relationships are checked alongside these operations. Every profile shuts down
its owner and releases its scene/world resources.

The raw rows separate total interval cost, population synchronization, native
preparation, segment delivery and observation, actual solver advancement,
actual query flushing, completed-observation flattening, native completion,
inclusive native occupancy, native contact capture, chemistry, discovery and
terrain generation. Mutation records include witnessed native-edit cost,
actual mechanical geometry installation and terrain reconciliation. Each phase
retains all raw timing samples, population samples and empirical nearest-rank
p50/p95/p99/worst summaries. Native accounted storage and Godot tracked static
memory are labeled separately; neither substitutes for full process RSS.

## Interpretation

Timing scopes are nested. Solver, query and observation costs are inside the
segment method; native contact capture is inside occupancy; geometry/terrain
installation is inside population synchronization. Adding these columns would
double count work. The attached native route does not separately instrument its
geometry rebuild or World-only tick with the standalone `geometry_ns` and
`world_ns` counters. Those values are explicitly unavailable here; actual
native edit and completion methods are measured inclusively instead.

“Cold” refers to a fresh World and material population within a reused process.
It excludes engine startup, library loading and graphical rendering. The
reported interval throughput excludes the campaign's out-of-band diagnostic
snapshots, but includes its light per-method timing instrumentation. It is not
graphical FPS and is not a legacy/owned comparison. No universal performance
improvement can be inferred from these absolute measurements. Native workers
are changed independently; the selected mechanical addon configuration is
retained.

Run the full campaign with:

```text
godot --headless --path godot --script res://tests/benchmark_object_shard_owned.gd
```

`-- --material-performance-quick` selects the zero-body and four-body, one-native-
worker/four-segment profiles for apparatus validation. The original two-profile
diagnostic validation completed 3,796 checks without failures. Full cumulative
measurements are retained separately with exact engine, native library, backend
library and GDScript source hashes. Raw terminal records begin with
`OBJECT_SHARD_OWNED_PERFORMANCE_ROW`; the final process summary is
`OBJECT_SHARD_OWNED_PERFORMANCE`.

## Final pinned Linux campaign

The source-bound campaign at application commit `ff19200f8b` completed all 32 profiles and **76,771 checks**, with natural process exit 0 and no runtime error diagnostics. The separate reader performed **113,892 evidence checks**, including exact profile coverage, finite samples, empirical quantiles, population/material accounting and native-versus-mechanical time. Its complete original positive control and eleven integrity negatives behaved as expected. These reader checks are evidence checks, not additional physical-engine assertions.

The run performed 8,252 native ticks, including 32 initial World boundaries, and 35,751 leased solver segments. All settled samples observed complete natural sleep. Across the nonempty profiles, 168 witnessed structural-cell cuts produced and admitted continuing fragments. The ordinary owner then consumed a finite wake impulse and completed 32 continuing-motion measurements for each changed cohort. Twelve-body specimens ended with thirteen mechanical bodies and exactly 1,074 Wood cells.

The installed native library was `55b4387e1f62c46f68a0ef0b27fa9509e9c92ca2cb9e4bdaa1d4c824f43f594d`, from the pinned native run **47210660408** and source `b13c59f570`. Independent readback matched all 129 compiled inputs and six build inputs. The engine and selected repaired backend identities are retained in the [full receipt](evidence/object-shard-population-performance-receipt.json). No alternate compiler or Rapier migration was used for this campaign.

### Timing disposition and original adverse observations

**These absolute timings are uncontrolled host observations.** A separately running real vehicle glider regression overlapped the latter part of the material campaign. The original material process ran from 22:01:42.937 to 22:04:25.102 UTC; the glider log was opened at 22:02:32.440 and last written at 22:04:26.228 UTC, with a recorded process duration of 114.038 seconds. The glider UTC bounds are filesystem observations, not claimed instrumented launch/exit timestamps. All original values remain retained. Specialist C owns a separately attributable bounded quiet repeat; it must not replace these original observations.

The following one-native-worker/four-segment measurements illustrate the actual population cost on the shared Intel Xeon host. Values are median semantic intervals per second, including synchronization and native completion. They do not represent graphical FPS.

| Initial bodies | Falling ticks/s | Settled ticks/s | After mutation ticks/s | Settled p95, ms | Settled p99, ms |
|---:|---:|---:|---:|---:|---:|
| 0 | 272.26 | 400.80 | — | 3.714 | 13.273 |
| 1 | 278.24 | 284.58 | 242.07 | 4.720 | 4.936 |
| 2 | 231.86 | 243.37 | 211.77 | 12.347 | 15.882 |
| 4 | 175.25 | 178.51 | 169.84 | 6.517 | 7.127 |
| 6 | 141.70 | 143.12 | 133.23 | 8.333 | 10.672 |
| 8 | 119.19 | 117.95 | 105.21 | 12.878 | 14.533 |
| 12 | 73.09 | 80.07 | 77.12 | 19.440 | 24.983 |

Twelve-body/four-segment worker observations were uneven:

| Native workers | Falling ticks/s | Settled ticks/s | After mutation ticks/s |
|---:|---:|---:|---:|
| 1 | 73.09 | 80.07 | 77.12 |
| 2 | 54.61 | 43.31 | 73.77 |
| 4 | 74.99 | 60.35 | 64.34 |
| 6 | 81.43 | 78.41 | 39.34 |

Four-body/one-native-worker segment observations were also uneven:

| Segments per 1/60-second interval | Falling ticks/s | Settled ticks/s | After mutation ticks/s |
|---:|---:|---:|---:|
| 1 | 65.75 | 168.24 | 115.79 |
| 2 | 117.54 | 194.86 | 105.79 |
| 4 | 175.25 | 178.51 | 169.84 |
| 8 | 74.99 | 74.21 | 59.52 |
| 16 | 58.60 | 59.96 | 56.08 |

The largest retained interval was **3,056.620 ms**, in the four-body/one-segment falling phase. Its measured population synchronization accounted for **2,917.289 ms**, while its solver scope was **2.048 ms**. This is an inclusive scope observation, not a demonstrated implementation or scheduler cause. A six-body/two-native-worker settled sample reached 1,252.267 ms, including 853.009 ms in synchronization. Neither outlier is omitted or replaced by a favourable repeat.

Median witnessed native-edit cost across nonempty profiles ranged from 239 to 755 microseconds. The adapter's geometry-installation median ranged from 268 to 1,342 microseconds. For the twelve-body/one-worker settled profile, the medians were 3,266 microseconds for population synchronization, 1,321.318 microseconds for inclusive native occupancy, 696 microseconds for solver advancement, 6 microseconds for query flushing and 30 microseconds for completed-observation flattening. These nested scopes must not be added; the complete raw rows retain every phase, percentile and sample.

The process completed in 162.162 seconds with peak resident memory of 227,831,808 bytes. Godot tracked static memory rose from 30,323,976 to 48,101,056 bytes while the apparatus deliberately retained all raw profile rows until process completion. This growth includes evidence storage and the currently measured World, so it is not a production leak measurement. Native accounted storage remained a separately labelled lower bound; per-profile owner retirement and final empty lease custody passed.

### Independent readback and immutable evidence

`tools/rapier_production/verify_object_shard_performance.py` exposes `verify(raw_text, actual_exit_code, quick=False)`. A caller must supply the actual process outcome. The full campaign requires the exact 32-profile matrix; `quick=True` accepts only the explicit two-profile apparatus control. No latency threshold is imposed. The CLI can additionally bind the log to its process receipt hash:

```text
python3 tools/rapier_production/verify_object_shard_performance.py campaign.log --process-receipt process.json
```

The [immutable evidence capsule](evidence/object-shard-population-performance-20261203.zip) contains the original 2,156,773-byte raw log, unchanged process outcome, all sampled process RSS observations, independent readback, integrity controls, concurrent-process evidence, exact measured GDScript sources, native/build identities and member inventory. Archive size: **387,200 bytes**. SHA-256: `86601a3cc4a044a5715620b588b8fa35701f5f81990221b598bca40db0a59c4d`.

The supported bounded physical sequences are qualified by this run. Universal worker scaling, ordinary graphical latency, legacy-equivalent throughput, full solver-state reconstruction and physical Windows owner acceptance remain separate obligations.
