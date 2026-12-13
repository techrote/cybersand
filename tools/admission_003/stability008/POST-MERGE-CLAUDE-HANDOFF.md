# Post-merge Claude optimisation handoff

**Deferred work.** Start from the consolidated, owner-accepted mainline after
explicit merge authorization. Mission 008 remains Draft/HOLD until its separate
qualification and owner acceptance are complete. This backlog adds no admission
performance requirement and does not authorize another optimisation programme
before merge.

## Established baseline

The owner observed approximately 60 rendering FPS and a partial 12.44 native
ticks/s in the exceptionally large Water stress fixture on Windows 11,
Ryzen 5 5600X, NVIDIA TITAN RTX, 1920x1080, Godot 4.7 Compatibility with
ANGLE/Direct3D11, and six requested/effective native workers. Native simulation
then failed at attempted tick 92 because the fixture explicitly constructed
C1024. The owner considers that native throughput potentially acceptable for
this workload. Rendering FPS and native ticks/s are separate measurements.

Mission 008 uses the existing supported C2048 construction for this stress
fixture. It changes no native physics or global C1024 default. The native
implementation remains source-equivalent to
`7e7eb82e0294cef0bb77d38a621ee171d1de5427`; the previously authenticated Windows
DLL SHA-256 is
`275aaca6e86d6db783e089e7cc3dd9030db19fa52a0fe38aa4f6834b668ce94e`.

The authoritative hosted native reproduction is
[run 48830530193](https://github.com/techrote/cybersand/actions/runs/48830530193),
[artifact 16548525808](https://github.com/techrote/cybersand/actions/runs/48830530193/artifacts/16548525808).
Original artifact ZIP SHA-256:
`b4075d51331caa97a0970ccd5dbc41f542e63375d19f34e7c866cefa8dbccdb8`.
Its application/tool source is
`bdb3eb092b55534f7d7e55917f8d88b13dacb066`, tree
`19cbd335df1d8eba4be6f3f11fb5032338fdb1c7`, compiled with `g++-13 -O2`.
The native probe executable SHA-256 is
`9ff6ceabb1e393dd709c6607df92870b8e9c402f6aad446e88f8fdc6dce5353f`.

The original `native-report.json` and per-case JSONL files establish:

- C1024 fails closed at attempted tick 92, last completed tick 91, for one,
  four and six workers. This is a retained adverse control, never a PASS.
- C2048 completes 900 ticks for all three worker requests. Every compared
  per-tick physical projection is equal across worker counts. The literal
  reference and cached-dormant variants match for 180 ticks.
- Live compartments rise from 991 at tick 91 to 1,040 at tick 92, peak at
  1,082 at tick 141, and finish at 102. At the peak, 187 compartments contain
  one cell and 464 contain at most four cells. Published snapshots show
  159,130 newly live identities and 159,028 retired identities across the run;
  these are distinct from physical creation/split/merge event counters.
- Exact Water remains 227,916,960 quantity units; gas ledgers remain valid
  throughout. C1024/C2048 share the same physical prefix through tick 91.
  The finite-capacity failure is consistent with transient physical
  fragmentation, with no observed accumulation of stale live identities.
- The separate native 320x192 mixed Water/Sand fixture passes 240 ticks on
  one/four/six workers with peak nine gas compartments. The unchanged setup
  capacity tests pass 85 assertions.

See the adjacent [native report](native-results.json) and
[reproduction guide](README.md) for the initial independent investigation.
The hosted archive contains the later reproducible matrix and complete rows.

## Deferred engineering backlog

| Work | Evidence and useful next measurement | Correctness boundary |
|---|---|---|
| Exact-gas topology and derived head/index work | The stress case has substantial valid identity turnover and many small compartments. Measure gas discovery, region replay, derived head/index rebuilding, invalidation reasons and cache hit rates separately. Whole-tick timing does not establish which phase dominates. Start in `world_pressure.inc`, `world_pressure_state.inc` and their existing diagnostic counters. | Retain cadence 1, exact gas amount, atmospheric rules and literal equivalence. Do not discard small compartments or relax retirement rules. |
| Native throughput on representative gameplay | Establish a stable physical baseline on ordinary Workbench mixed-material and mechanical interaction before tuning the large Water case. Retain completed ticks, native timing, pause/step response and frame intervals independently. | No universal 60-native-ticks/s gate. Require a useful measured gain without an ordinary interaction regression. |
| Worker scaling and actual participation | The hosted 900-tick runs recorded mean `World::tick` intervals of about 198.12 ms with one worker, 88.44 ms with four, and 89.46 ms with six. Observed participation reaches the requested maxima but varies by tick. This shared hosted Linux result suggests checking scheduling/serial phases; it does not select the best worker count for the owner's CPU. | Preserve deterministic physical projections for one/four/six workers. Requested capacity, effective pool size and actual participating workers are different fields. |
| Bulk transport and large Water populations | Retain the exact 893,792 authored Water cells and bulk transport/inertia/pour-8 configuration. Profile bulk heads, transport, overfill and ballistic work against tick number and live topology. Use fixed physics for optimisation comparisons. | Do not obtain a speedup by changing the solver, disabling bulk/gas, changing pour settings, removing Water or increasing capacity beyond the existing supported contract. |
| Presentation and native simulation concurrency | Measure worker scheduling, snapshot publication/consumption, stale-frame age, Main transfer/upload work and actual rendering intervals together on the physical GPU. The owner already demonstrated approximately 60 FPS while simulation advanced more slowly. | Preserve ownership, immutable snapshots, pause acknowledgements, 8-byte Cell storage and the 32,768 rectangle cap. Software rendering, shader compilation and GPU execution time must remain separately labelled. |

The hosted timings above were recomputed from every `native_usec` field in
`owner-water-c2048-w{1,4,6}-v2-t900.jsonl`. That field brackets `World::tick`.
Campaign elapsed time additionally includes full per-tick projection hashing
and ledger diagnostics, so dividing 900 by total process elapsed is a different
measurement. Neither measure is the owner's gameplay performance.

## Reproduce before changing code

From the consolidated source, retain the ordinary Workbench construction:
Baseline transport, full temperature reservation `(-128,-128,2304,1280)`, the
original six ordered Water-fixture edits, C2048, cached-dormant PressureFlow,
exact gas cadence 1, atmosphere limit 16,384, recheck 0, bulk transport and
inertia enabled, pour 8, and ballistic storage 32,768. Earlier abbreviated
native construction did not reproduce the owner's C1024 boundary and is not a
valid comparison. Warm-up is followed by a fresh recipe reset to tick zero;
do not add warm-up ticks to the timed failure index.

```sh
python tools/admission_003/stability008/native_regression.py \
  --repo . --output build/claude-native-baseline --compiler g++-13 \
  --workers 1,4,6 --ticks 900 --reference-ticks 180
```

Keep `native-report.json`, all `owner-water-*.jsonl`,
`ordinary-mixed-*.jsonl`, stderr streams and compiler/source identities.
Compare against the authenticated hosted archive above. A failed case retains
its attempted tick, underlying error, process exit and partial population.
Independent subsequent fixtures still run in fresh processes.

## Decision rule for later optimisation

Use the accepted merged application and source-matched runtime as the control,
then make one bounded change at a time. Preserve exact gas/Water accounting,
topology, C1024 historical hashes, explicit C2048 identity, CYPS persistence,
worker determinism, functional controls and the original reference path.
Retained optional 006A, RGBA and 006C graphical features remain independently
selectable; their local software results do not establish physical GPU gains.

Prefer improvements supported by repeatable ordinary gameplay measurements.
Keep a stress-only opportunity deferred when the product is stable and useful.
Any future C2048 exhaustion requires investigation of the actual topology and
construction; it is not permission to introduce C4096, dynamic storage, silent
venting or a changed persistence contract.
