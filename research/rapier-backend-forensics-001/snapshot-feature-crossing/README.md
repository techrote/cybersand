# Opaque snapshots across sequential and parallel feature profiles

This standalone research fixture asks a narrower question than general
determinism: can a completed same-version Rapier world snapshot be decoded and
continued by the other execution feature profile? It uses unpatched published
cores 0.35.1 and 0.36.1. It does not define a production save format or test opaque
snapshot interchange between core versions.

## Specimens and comparison

The runner copies the exact seven-body/one-revolute-joint fixture source from
research commit `c19fe8bccb1c69bca792464f5d2d26bcf95c8414`, verifies its SHA-256,
and appends two export functions in the isolated scratch module. Its constructor
and body-observation function are unchanged. Each capture warms up for 96 ordinary
positive steps and records a snapshot plus 240 reference continuation frames.

Each core has three producer/consumer profiles:

- `sequential`: the `parallel` feature is absent.
- `parallel-1`: the feature is present and a process-global Rayon pool has one worker.
- `parallel-4`: the feature is present and a process-global Rayon pool has four workers.

Each of the six producer snapshots is replayed by all three same-version
consumers: **six captures and eighteen replays**. Six replays are same-profile
controls. Each replay checks bounded deserialization, immediate binary
reserialization, initial body observations, and every one of the 240 subsequent
body-observation and full serialized-world frames. Reference traces and raw
snapshots remain in the hosted artifact; only compact reviewed evidence belongs
in the repository. The binary frame envelope is an apparatus recording detail,
not an application codec.

The main thread calls `world.step()` directly, outside any Rayon `install`.
Parallel specimens assert that the caller has no Rayon worker index and that
the physics pipeline has no dedicated pool; actual global worker capacity is
recorded. Both inspected cores have a one-worker inline deferred-BVH path. This
bounded ownership choice isolates feature interchange from foreign jobs,
callbacks or custom-pool reentrancy. Four configured workers do not prove that
four solver workers execute this small scene.

## Exact graph

Both builds retain f32, 2D, the default block solver, `serde-serialize` and
`enhanced-determinism`. Both use Opt0/codegen256 and one Cargo build job. The
Cargo-generated [lockfile](Cargo.lock) preserves every existing package version,
source and checksum from the original fixture. It adds only the already audited
Rayon 1.12.0, Rayon-core 1.13.0 and their three Crossbeam packages. Existing lock
entries gain only the Rayon dependency edge in the two fixture, Rapier and Parry
packages. The runner audits this restriction and saves the activated Cargo
feature graph for each build; merely having an optional package in a lockfile
does not mean it is active in the sequential binary.

[fixture-manifest.json](fixture-manifest.json) binds the frozen source, original
lock and additional package checksums. Source-only preparation and both feature
metadata checks are recorded in [preparation-evidence.json](preparation-evidence.json).
That preparation does not count as a compiled or executed replay.

## Hosted command

Use Python 3.11 or later and Rust 1.100.1 on a hosted Linux runner:

```sh
python3 research/rapier-backend-forensics-001/snapshot-feature-crossing/run.py \
  --work-dir "$RUNNER_TEMP/rapier-feature-work" \
  --output "$RUNNER_TEMP/rapier-feature-results"
```

Both directories must be outside the repository and separate; the work directory
must be new or empty. Upload the result directory even on failure. Each of the
two builds is bounded to 1,200 seconds and each capture/replay to 30 seconds.
`--prepare-only` audits sources and the graph without invoking a build. Process
success means the apparatus completed; `all_replays_exact` records the separate
experimental outcome.

This native fixture can establish bounded feature-profile interchange under
its pinned graph. Actual native/WASM snapshot byte exchange, browser threading,
other insertion orders, pending edits, stale caches and arbitrary scenes remain
separate questions. Earlier same-version and cross-version receipts are retained
unchanged.

## Observed hosted result

[Run 46569375383](https://github.com/techrote/cybersand/actions/runs/46569375383)
completed on Linux x86_64 with Rust 1.100.1 at source commit
`45579f4322a2b24ad8c888f02be0940b1176e9e5`, tree
`cb9e970b3de934b5cae1cec57b6acede4597d851`. All six captures and eighteen
same-version replays completed. **Every replay matched all recorded values:**
decoding succeeded, immediate reserialization reproduced the capture bytes,
initial body observations agreed, and all 240 continuation frames agreed in both
body observations and full serialized-world bytes.

| Core | Producer profiles | Replays | Immediate snapshot and every continuation frame |
|---|---|---|---|
| 0.35.1 | Sequential, parallel with one worker, parallel with four workers | 9 | Exact |
| 0.36.1 | Sequential, parallel with one worker, parallel with four workers | 9 | Exact |

These eighteen replays comprise six same-profile controls and twelve
cross-profile exchanges. The three independent producers within each core also
generated byte-identical `world.bin`, `world-trace.bin` and `body-trace.json`
files. Captured worlds were 7,668 bytes for core 0.35.1 and 7,980 bytes for core
0.36.1. This compares execution feature profiles within each core version; the
opaque snapshots were not passed between versions.

The [compact evidence](evidence-hosted-linux.json) retains all eighteen replay
rows, six capture identities, actual activated Cargo features, process outcomes
and artifact custody. Its compactor independently verifies each capture file and
replay report against the downloaded artifact. The
[source audit](hosted-source-audit.json) matches all ten executed inputs to the
published tree, verifies the generated frozen module and confirms that the
executed Cargo lock is unchanged. The active sequential graph contains no
Rayon; the parallel graph adds the recorded parallel features and Rayon packages
without changing any existing package version, source or checksum.

Artifact **15450295285** contains the raw snapshots, complete reference traces,
replay reports and process records. Its downloaded ZIP is **463,689 bytes**, with
verified SHA-256
`781d6c1d17b8ca6151d755e46a27f01fefd14aa0e0c058fb9297d11ee7023191`.
This result establishes interchange for the completed captures in this pinned
scene and ownership topology. It does not establish actual native/WASM byte
exchange, four-worker solver utilization, or safe capture during the separately
observed pending-joint, zero-time or stale-CCD-cache boundaries.
