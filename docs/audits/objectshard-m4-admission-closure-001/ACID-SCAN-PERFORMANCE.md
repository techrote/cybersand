# ObjectShard M4: bounded Acid source scanning

2 December 2026. Development investigation; Draft/HOLD. This native component
profile does not measure Rapier, rendering, graphical FPS or the owner's machine.

## Measured cause

The accepted Acid adapter visited every cell of the configured World whenever
any coherent body and any native Acid existed. Even an Acid source trapped far
from all bodies therefore triggered 1,048,576 empty observation lookups per tick
in a 1024×1024 World.

The retained baseline uses fresh cumulative runtime SHA-256
`ace8bda8dd874ce2c0318e966f829af345ff83e7fd51b7eb94356056786f2fd8`,
source `a7285e8a594f71c8efb3d3b89d418fbcdef1c134`, GCC 14.2/O3, pinned
Godot/godot-cpp/Rapier inputs, and CPU affinity 0–3. The probe links that exact
runtime and checks all native header hashes against its build receipt before
compilation. Each cohort executes 1,200 real serial World ticks, discards 200
warmup samples, and measures 1,000. It preserves one remote Acid and nine Wood
cells per coherent native owner. Native ownership acknowledgements use value
poses; no Rapier RID is created by this probe.

| Coherent owners | Acid scan p50 | p95 | p99 | Worst |
| --- | ---: | ---: | ---: | ---: |
| 0 | 0.030 µs | 0.041 µs | 0.070 µs | 1.082 µs |
| 1 | 2,975.132 µs | 5,096.998 µs | 5,451.263 µs | 7,531.539 µs |
| 6 | 2,914.164 µs | 5,090.540 µs | 5,452.203 µs | 15,853.442 µs |
| 12 | 2,655.611 µs | 4,434.750 µs | 5,315.312 µs | 8,008.233 µs |

The corresponding native World median is 4.166–8.783 µs in this deliberately
settled sparse fixture. This identifies avoidable owner service, rather than
Rapier integration, as the measured cost. Unfavourable transients are retained:
the twelve-owner World sample itself reaches 32,463.479 µs. The component probe
does not attribute host scheduling stalls to a specific simulation subsystem.
Full retained measurements and identities are in
[acid-scan-baseline.json](evidence/acid-scan-baseline.json).

## Implementation boundary

`Coordinator::acid_scan_bounds()` encloses every eligible installed owner in
one transformed axis-aligned rectangle, expands by one Moore cell, and clips
to the existing World bounds. An exact sampled target must be inside that
rectangle. Cells outside it cannot satisfy the unchanged target resolver.

The transaction still visits sources in global row-major order. Separate scans
per body would be incorrect: overlapping contact envelopes could cause a later
source to consume a target before an earlier source. Geometry eligibility,
exact target centre, mask ID, immutable occupancy, material law, source identity,
quantity debit and stale refusal predicates remain unchanged. No semantic tick,
collision step or legitimate exposure is skipped.

No eligible/intersecting body means no scan. Invalid or unrepresentable bounds
retain the previous complete World scan. The initial bounded journal clear is
unchanged; the optimization adds no allocation or per-World storage. Acid service
is now included in the existing `chemistry_ns` timing, including bounds work.

## Transaction and fallback evidence

Eight actual native controls cross serial/phased execution, horizontal/vertical
competition and both native body-slot orders. Two Acid cells sample the same
installed target in the same genuine kernel tick. A separate body's envelope
includes only the later source, specifically exposing a per-body iteration
ordering error. Every case preserves the original outcome: the earlier Acid
strength is 24 after its debit, the later source remains 72, one exact target
Wood is consumed, and the other owner is unchanged.

The original full-scan runtime and new bounded native objects pass 2,080 checks
each and produce byte-identical raw receipts. Their digests include the entire
native World payload grid, owned payload/state/temperature, incarnations,
material/geometry revisions, geometry digests and quantity accounting. Both
raw files have SHA-256
`16f61bc5f0faeb02c7cb21a20eb7ce4ab46c774423a41e6eb46f1b2e9dff964f`:

- [Full-scan receipts](evidence/acid-full-scan-order.txt)
- [Bounded-scan receipts](evidence/acid-bounded-order.txt)
- [Independent runtime-linkable control source](evidence/acid-order-reference.cpp)

The new production test additionally checks absent owners, clipped bounds,
non-intersecting bounds and invalid-pose dense fallback. The complete native
coordinator suite passes 18,317 checks, zero failures, input digest
`287839873e57e1f7caba09544e0b6d89e14b96cde52ee956140425075755668f`.
This first run preceded the addition of receipt digest printing; the underlying
native implementation and transaction assertions are identical. The independent
comparison above includes those exact printed receipts.

The final coordinator snapshot, including the printed digest controls, also
passes ASan/UBSan: 18,317 checks, zero failures, input digest
`a010e4088f8c0f5586717e945034c5d3d9911e655af3334f3e838a75e9f2c31f`.
LeakSanitizer remains disabled by the existing runner and is not claimed.

## Fresh-runtime A/B/B/A component comparison

The bounded implementation was rebuilt from principal source
`143efa63636497039c700d6c4a7782abddd123c4`, producing native runtime SHA-256
`95eba2fd7d8e3ff609dfa920ef8d4cd0f0ee1f6b42a2404a3d7c64ed511d2081`.
Compared with the cumulative `a7285e8a` baseline, the only production native
changes are the bounded Acid scan and its existing-metric timing attribution.
Compiler, dependency inputs, O3 settings and CPU affinity 0–3 are matched.

The registered probe executes A1, B1, B2, A2, where A is `ace8` and B is `95eba`.
Every run independently checks runtime receipt, native header identity and actual
dynamic-loader resolution. All sixteen population cases preserve exactly 1,200
real World ticks, their original owned Wood, and the unchanged distant Acid.
Each percentile uses 1,000 samples after the declared 200 warmup ticks.

| Owners | Full-scan p50 range | Bounded p50 range | Bounded p99 range | Worst bounded sample |
| --- | ---: | ---: | ---: | ---: |
| 0 | 0.030–0.040 µs | 0.030 µs | 0.041–0.070 µs | 0.801 µs |
| 1 | 2,861.646–3,072.527 µs | 0.381–0.691 µs | 0.961–1.052 µs | 32.608 µs |
| 6 | 2,799.685–3,008.012 µs | 3.495–3.515 µs | 7.011–8.282 µs | 177.902 µs |
| 12 | 2,769.650–2,832.663 µs | 16.204 µs | 45.928–61.250 µs | 530.868 µs |

These are ranges of the two independently measured percentiles, not pooled
percentiles. All p95 values and other component distributions are retained in
[acid-scan-abba.json](evidence/acid-scan-abba.json). The original full scan's
worst Acid sample reaches 30,543.807 µs. The twelve-owner bounded scan still has
a 530.868 µs outlier; neither transient is discarded. Host scheduling and native
component cost remain distinct from owner-machine performance.

The cause is the removed traversal of irrelevant resident coordinates. The
zero-owner control retains its original early exit, while increasing owner
spread still increases the bounded rectangle. The result does not establish
equivalent improvement in total native tick time, simulation rate or rendering.

## Actual coupled application comparison

`profile_object_shard_m4_acid_service.gd` extends the current population
apparatus with one ordinary native Acid cell trapped against the existing
World border, far from the planks. The first exploratory enclosure was floating
Wall. It legitimately promoted another coherent body and failed the exact
population assertions. That failed result is retained; the corrected enclosure
joins the existing border and never becomes an extra owner. No admission law or
population assertion was changed.

Sixteen headless application cases execute A1/B1/B2/A2 with 0, 1, 6 and 12 actual
Main Rapier bodies. The last two runs reverse population order. All 3,048 checks
pass. Every case has the same authored recipe, Acid command digest, application
harness hashes, engine, Rapier, worker policy, camera and CPU affinity. Each
process independently records its actual loaded native and Rapier modules and
exits naturally. Native runtime build source is recorded separately from the
shared current application harness.

The three-second cold, naturally sleeping and post-mutation windows retain all
observed samples. Each body then receives one exact paused geometry edit, with
the same body RID, a newer installed geometry revision and no semantic tick
advance. Source Acid and the expected Wood inventory remain exact. Warmup runs
120–122 semantic ticks; cold admission and observation timing are asynchronous,
so these are matched authored starts rather than bit-identical motion replays.

| Actual sleeping bodies | Full-scan native tick p50 | Bounded native tick p50 | Full-scan semantic ticks/s | Bounded semantic ticks/s |
| --- | ---: | ---: | ---: | ---: |
| 0 | 0.044–0.046 ms | 0.038–0.045 ms | 49.51–59.60 | 52.85–59.63 |
| 1 | 2.971–3.475 ms | 2.081–2.173 ms | 56.18–56.99 | 48.45–53.25 |
| 6 | 4.502–4.889 ms | 4.389–5.344 ms | 44.63–51.44 | 38.86–47.23 |
| 12 | 4.337–5.447 ms | 3.535–4.703 ms | 31.97–41.65 | 35.00–39.29 |

These ranges preserve mixed and unfavorable results. The one-owner native
median improves, but its observed semantic rate is lower in these candidate
runs; six-owner native distributions overlap and semantic rate also declines.
No total application throughput gain is claimed. The component measurement
isolates removed Acid work, while the coupled result retains scheduling,
physical-handshake, observation and host effects. The zero-owner control itself
varies substantially in observed rate despite almost unchanged native compute.

Candidate twelve-body cold native time reaches 52.948 ms. Baseline twelve-body
settled native time reaches 53.958 ms, and one paused mutation takes 302.658 ms.
The corresponding candidate mutation worst is 20.895 ms, but the small mutation
sample is insufficient for a general improvement claim. All p50/p95/p99/worst
costs, cohort durations and semantic/physical clocks are retained in
[acid-coupled-abba.json](evidence/acid-coupled-abba.json). Raw samples, logs,
module observations, raw inventories, historical replay drivers and the failed
floating-Wall fixture are preserved in
[acid-application-originals.tar.gz](evidence/acid-application-originals.tar.gz),
with independently reread member hashes in
[acid-application-originals.json](evidence/acid-application-originals.json).

The new `chemistry_ns` instrumentation includes Acid, whereas the baseline
counter did not. It is therefore **not** used as an A/B comparator. The native
component comparison uses an external steady clock around the same actual
function. Application native cost comes from the copied simulation snapshot;
semantic rate comes from observed ticks and external elapsed time.

The independent eight-case transaction control was also relinked against the
fresh `95eba` runtime with matching principal headers. It again passes 2,080
checks and produces exactly the retained full-scan output hash
`16f61bc5f0faeb02c7cb21a20eb7ce4ab46c774423a41e6eb46f1b2e9dff964f`.

## Reproduction and remaining gates

The registered probe is `tools/objectshard/profile_acid_scan.py`, using
`native/tests/benchmark_object_shard_acid_scan.cpp`. Supply a successful native
runtime build receipt and a source checkout/archive with exactly matching
native headers:

```sh
taskset -c 0-3 python3 tools/objectshard/profile_acid_scan.py \
  --runtime /path/to/libcybersand_native.linux.x86_64.so \
  --receipt /path/to/PUBPRES-RUNTIME.json \
  --headers-root /path/to/exact-runtime-source \
  --output build/acid-scan-profile
```

It retains the compiler command/version, header identities, copied runtime,
loader resolution, raw output, process outcomes and percentile report. A first
probe compile caught misleading indentation under `-Werror`; that apparatus
formatting error was corrected without changing production code or assertions.

Actual repeated Acid and Lava application witnesses on the new runtime remain
separate from timing. Both now pass on `95eba`, as recorded in
[CHEMISTRY-IMPLEMENTATION.md](CHEMISTRY-IMPLEMENTATION.md). Earlier `ace8`
application passes remain preserved as their own historical runtime evidence.
Pinned hosted, graphical, Windows package and physical owner gates remain
separate; this development campaign establishes none of those by inference.
