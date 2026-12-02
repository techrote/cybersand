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

Fresh bounded-runtime timing, sanitizer results and the actual repeated Acid
and Lava application witnesses must be recorded separately after that runtime
is built. Earlier `ace8` application passes establish the previous cumulative
implementation and cannot qualify this later optimization.
