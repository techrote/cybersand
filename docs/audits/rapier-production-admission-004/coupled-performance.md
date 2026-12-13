# Coupled performance: retained measurements and current recovery

The new owner change removes an unnecessary pre-flush transform capture. Local
physical comparisons support its semantic safety. **They do not establish
accepted-main parity or close the full coupled-performance obligation.** The
original numerical thresholds, controls, population and observation windows
remain unchanged.

## First actual refusal in the latest original campaign

Both jobs in [run 46987534939](https://github.com/techrote/cybersand/actions/runs/46987534939)
refuse before executing the coupled population:

```
Backend build input differs from candidate source: research/rapier-backend-repair-001/production-applicability.json
```

The requested application source is `ec3755372b78ab6929c86492b8e2a9eeeb3cfe52`;
the stale selector names backend source
`42bcd6e3167a09e59a39877024dac6d6090f72f8`. The latest applicability input includes
the later one-way hook correction. The complete Linux original artifact
15663891124 was downloaded and authenticated at SHA-256
`bf190aa47e93bcb3c64acf2a0140b13f68dfa0fab888e01359537a269c3bd35b`.

The five-way reducer's `Incomplete or changed coupled campaign` message and the
missing direct/owned/service identities are secondary consequences. The expected
760 coupled processes per platform were **not executed**. This is an input
refusal, not 760 mechanical failures and not a performance pass. Matching newer
native/backend archives already exist; final-source execution must use their
authenticated inputs.

## Latest complete predecessor

The last valid complete five-way campaign is
[46973099518](https://github.com/techrote/cybersand/actions/runs/46973099518) at
`85cefdd76458ec95c3ed47016fd93e1e74dcc8eb`. Each platform has 760 actual
processes, 136,800 measured semantic ticks and 38 exact sampled physical
profiles. Its full original distributions remain in the
[existing independent review](../../../tools/rapier_production/COMPLETION-FIVE-WAY-46973099518.md)
and adjacent JSON; they are not duplicated or superseded by a local microbenchmark.

| Platform | Cumulative/main median throughput | Profiles below 0.95 | Worst profile |
| --- | ---: | ---: | --- |
| Linux | 0.938036 | 25/38 | `w4-terrain_removal`, 0.812676 |
| Windows | 0.938834 | 24/38 | `w1-fragments_settled`, 0.837789 |

The Linux terrain profile's p50/p95/p99/worst changes from
471/610/740.3/1,297 to 593/1,034/1,119.9/1,848 microseconds. Windows settled
fragments changes from 1,046/1,308/1,533.8/1,851 to
1,251.5/1,563/1,646.4/1,871 microseconds. These adverse boundaries remain relevant.
The earlier approximately 0.961 median is not the latest complete result.
Later sparse native preparation is an intended treatment requiring a new full
campaign; its local measurements are not retroactively attributed to these
older hosted bytes.

## New inclusive owner comparison

Reference application: `ec3755372b78ab6929c86492b8e2a9eeeb3cfe52`.
Candidate application/apparatus: `978bc748d7f40325204c2cba6d515aedd3aeeb30`.
Both use the same `ec375537` native and selected backend libraries and exact
Godot `4.7.stable.official.5b4e0cb0f`. The only runtime-script differences are
`rapier_physics_bridge.gd` and `rapier_owned_session.gd`, independently checked
from Git by the reducer under the explicit `completed-transform-capture` scope.

The unchanged workload runs active and sleeping populations 16, 64 and 256,
native worker settings one and four, and no/sampled/every-step observation.
Each of the 36 profiles uses four interleaved ABBA repetitions per source,
60 warmup steps and 180 measured steps. All **288 processes / 51,840 measured
ticks** pass, plus all eight apparatus controls for omitted, stale, excluded-cost
and deliberately delayed observation. Sampled completed trajectories and final
body states agree exactly across variants and observer demand.

Every requested observer call is inside the inclusive clock. Publication-only
time is not used as the throughput result. These are headless semantic
transactions with completed native/mechanical progression, not graphical FPS.
The native worker settings do not select different Rapier pools.

| Observer demand | Median candidate/reference throughput | Profiles below 0.95 |
| --- | ---: | ---: |
| None | 1.023616 | 2/12 |
| Sampled | 1.032935 | 2/12 |
| Every step | 1.003426 | 2/12 |

Host contention was not controlled. Load average changed during the run and
some independent repetitions differ sharply. The six adverse profiles below
remain retained. Latency entries here are medians of the four per-process
quantiles, except worst, which is the maximum recorded latency; they are not
pooled quantiles. Full repeat-specific p50/p95/p99/worst, consumer latency,
publication cost, semantic throughput and process time are in
[performance-results.json](performance-results.json).

| Profile | Throughput ratio | Inclusive p50 µs, reference → candidate | Inclusive p99 µs | Worst µs |
| --- | ---: | --- | --- | --- |
| `w1-active_64_observe_none` | 0.809795 | 1,169.25 → 1,468.25 | 1,599.35 → 2,693.57 | 4,787 → 10,494 |
| `w4-active_16_observe_every_step` | 0.859300 | 524.75 → 529 | 1,528.82 → 2,644.66 | 3,541 → 36,595 |
| `w1-active_16_observe_sampled` | 0.869680 | 493 → 617.5 | 939.705 → 863.41 | 2,374 → 2,988 |
| `w4-sleeping_256_observe_none` | 0.890930 | 3,428 → 4,058 | 8,141.63 → 9,297.68 | 95,317 → 18,701 |
| `w1-sleeping_16_observe_sampled` | 0.919673 | 393.5 → 399.25 | 1,242.865 → 1,500.835 | 7,418 → 11,987 |
| `w1-sleeping_64_observe_every_step` | 0.947206 | 1,050 → 1,083 | 3,170.335 → 3,175.155 | 23,469 → 4,475 |

The worst profile's repeat ratios are approximately 0.982, 1.070, 0.605 and
1.051. Other profiles also retain substantial spread in both directions. This
supports neither a universal slowdown nor a universal speedup claim. The
commander selects the minimal removal on its code-path and physical evidence,
with final performance admission delegated to the complete matched hosted
campaign. No adverse profile is removed to obtain a favorable average.

## Reproduction and custody

[local-evidence-custody.json](local-evidence-custody.json) seals the separately
preserved diagnostic archive `local-mechanical-raw.tar.xz`, including every raw
timing row, process receipt and apparatus control. Repository policy excludes
archives and logs from Git. The final handover must add the durable external
download link; that link is pending at this checkpoint. The archive contains a
small Git bundle preserving the exact local candidate/apparatus commit, plus
the independent retirement-review driver; it contains no engine, runtime binary,
project checkout or development toolchain.

After extracting it and making the bundled commit available in the source
repository, rerun the independent reader:

```sh
python3 tools/rapier_production/inspect_observation_cost.py \
  --campaign EXTRACTED/inclusive-transform-capture \
  --expected-reference ec3755372b78ab6929c86492b8e2a9eeeb3cfe52 \
  --expected-candidate 978bc748d7f40325204c2cba6d515aedd3aeeb30 \
  --expected-apparatus 978bc748d7f40325204c2cba6d515aedd3aeeb30 \
  --expected-causal-scope completed-transform-capture \
  --output NEW_READBACK.json
```

Current native/backend inputs were also compared byte-for-byte with application
source `64da9afab`; all compiled input hashes agree. The full coupled campaign,
source application registry, materialized published checkout and Windows
extracted evaluator still require their own exact final-source execution.
