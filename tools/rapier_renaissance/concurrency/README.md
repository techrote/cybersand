# Isolated deferred-BVH concurrency research

This lab belongs to RAPIER-RENAISSANCE-001. It neither replaces a selected game
binary nor qualifies a production physics workload. The registered matrix runs
one operating-system process per observation, with a parent-owned deadline, no
retry, complete raw stdout/stderr, source hashes and final input verification.

## Run

Use Rust 1.98.0 and Python 3.11 or newer. The Cargo lock retains the exact six
registry packages used by the historical addon lock: Rayon 1.12.0,
rayon-core 1.13.0, crossbeam-deque 0.8.7, crossbeam-epoch 0.9.20,
crossbeam-utils 0.8.22 and either 1.17.0.

```sh
python tools/rapier_renaissance/concurrency/test_matrix_contract.py
python tools/rapier_renaissance/concurrency/run_matrix.py \
  --request tools/rapier_renaissance/concurrency/requests/scheduler-v2.json \
  --output build/rapier-renaissance-scheduler-v2 \
  --target-dir build/rapier-renaissance-concurrency-target
```

The output directory must be new. `--toolchain-bin` accepts an isolated compiler
directory. `CARGO_HOME` and `CARGO_TARGET_DIR` may select isolated caches; no
system-wide installation is required. The dedicated research workflow runs the
same request on Linux, Windows and macOS and uploads every original result.

## What each variant means

| Variant | Meaning |
|---|---|
| `blocking` | The original channel `recv()` progress behavior. |
| `exact_cooperative` | The unchanged helper extracted from CyberSand's qualified patch. Preflight compares exact source and the registered patch hash. |
| `instrumented_cooperative` | Equivalent receive/yield branches with counters; a measurement variant rather than the exact compiled helper. |
| `cooperative_backoff` | Experimental 50-microsecond sleep after 32 consecutive idle yields. It remains unselected and requires latency/load evaluation. |

The two saturation cases occupy all other workers before the waiter queues its
producer. Blocking is expected to exceed its bounded deadline; cooperative
variants must return the exact value. FIFO submission alone must also fail when
the caller blocks and all other workers are occupied. The one-worker **helper**
control intentionally bypasses Rapier's existing inline optimization branch;
the separate inline case checks that selection contract.

These controlled failures establish a progress requirement. They do not recreate
the historical capture's sleeping-other-worker scheduler interleaving. Unforced
churn has its own observation population. A deliberate lock dependency cycle
must remain a timeout for every policy: yielding cannot repair a producer that
requires a lock retained by its waiter.

Version 1's original 239 local observations remain retained unchanged. Version 2
registers the receive-point fairness measurement and explicitly accepts either
observed receiver panic or process abort for a default detached-producer panic;
these race during process termination. It preserves the concrete outcome and exit
code. The 4,096 finite unrelated jobs measure queue order, not starvation freedom
under unbounded incoming work. Every invocation builds from its current source;
there is no unattested prebuilt-binary shortcut.

Disconnection, handled detached panic, default detached-panic process failure,
outside-pool fallback, delayed external producer, nested independent jobs,
cross-pool waiting, pool-handle destruction, dropped receivers, FIFO/LIFO order
and a separately registered structured join all have explicit dispositions.
The structured join case is an integration alternative; wrapping an already
detached blocking receiver in a fresh scope would not attach its producer.

## Reading results

`matrix.json` starts incomplete and remains incomplete until every registered
process has a receipt and the final source hashes match. Expected negative
controls remain recorded as `timeout`, `panic` or `process_failure`; their
`expectation_met` flag describes the experiment's oracle, not a successful game
step. `observations.jsonl` and per-trial logs preserve every original observation.
An unexpected disposition makes the script fail after collecting the full
registered matrix.

POSIX process CPU time includes all child threads and process startup. Windows
CPU time is explicitly unavailable in this version. Counts from the exact helper
are zero because that helper is uninstrumented; use the separately named
instrumented variant for yield counts. `unrelated_completed_at_receive` is sampled
on the joining worker immediately when receiving returns. The later
`unrelated_completed_before_release` can also include work the same worker drains
after returning to its scheduler; it must not be used as the receive-order count.

The source dossier and dated receipts are under
[`docs/research/rapier-renaissance-001/concurrency`](../../../docs/research/rapier-renaissance-001/concurrency/)
and [`docs/audits/2026-11-30-rapier-renaissance-001/concurrency`](../../../docs/audits/2026-11-30-rapier-renaissance-001/concurrency/).
