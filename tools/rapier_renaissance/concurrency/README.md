# Isolated deferred-BVH concurrency research

This lab belongs to RAPIER-RENAISSANCE-001. Its active execution scope is ordinary
successful completion checks. Historical source and completed observations are
retained for review; they do not authorize new failure-induction or hang-trigger
procedures. No selected game binary or production physics configuration changes.

## Active completion checks

The revised request contains 28 processes across four ordinary scenarios:
cooperative value-delivery churn, a successful operating-system producer with an
outside-pool caller, the same successful producer with a Rayon worker caller, and
the supported one-worker inline selection contract. Every registered disposition
is `success`. The runner rejects other scenario/policy combinations before
building or launching a child. A deadline remains an outer cleanup limit; reaching
it is a failed observation, never an accepted completion.

Use Rust 1.98.0 and Python 3.11 or newer. The exact dependency lock pins Rayon
1.12.0, rayon-core 1.13.0, crossbeam-deque 0.8.7, crossbeam-epoch 0.9.20,
crossbeam-utils 0.8.22 and either 1.17.0.

```sh
python tools/rapier_renaissance/concurrency/test_matrix_contract.py
python tools/rapier_renaissance/concurrency/run_matrix.py \
  --request tools/rapier_renaissance/concurrency/requests/normal-completion-v1.json \
  --output build/rapier-renaissance-normal-completion-v1 \
  --target-dir build/rapier-renaissance-concurrency-target
```

The source-contract tests parse requests and synthetic receipt text; they launch
no scheduler process. The output directory for actual completion checks must be
new. `--toolchain-bin`, `CARGO_HOME` and `CARGO_TARGET_DIR` support isolated
compiler/cache locations. Each actual invocation builds its own executable and
records its hash. The dedicated workflow selects this same normal-completion
request on Linux, Windows and macOS.

## Variant interpretation

| Variant in the active request | Meaning |
|---|---|
| `exact_cooperative` | The unchanged helper from CyberSand's qualified patch, checked against the registered patch and exact helper source. |
| `instrumented_cooperative` | The same receive/yield branches with counters; a separate measurement variant. |
| `blocking` | Used only with a successful independent producer and a caller outside Rayon, where blocking receive is the qualified helper's fallback. |

The one-worker helper-context check uses an independent operating-system
producer. Actual one-worker Rapier selects inline deferred BVH work; this lab does
not execute a Rapier physics step or replace that selection rule. The outside-pool
scenario creates no Rayon pool; its worker field is a schema label rather than an
observed pool size.

## Historical request status

`requests/scheduler-v1.json` and `requests/scheduler-v2.json` are superseded,
non-executable inputs under the revised mandate. Their contents and older source
remain available to interpret already completed evidence. Neither request is
selected by the workflow, and the current runner refuses them. See the
[request history](requests/README.md) for the surviving hosted run and the lost
transient local observation directory.

First hosted V2 run `46437503848` at source
`51b0d30e3605ca818e0cee6c038ce027fbdceba9` completed 239 registered observations on
Linux and 239 on macOS. Each platform recorded 187 successful child processes,
24 timeouts, 24 panics and four process failures under that earlier registration.
Those are 478 observations, not 478 successful child processes. Windows executed
zero scheduler observations because exact-source preflight rejected CRLF helper
bytes. The workflow's overall result remains failure. The dated source/log review
preserves this distinction and does not relabel the earlier campaign.

## Reading current results

`matrix.json` starts incomplete. Completion requires every registered process
receipt and matching final input fingerprints. `observations.jsonl`, per-process
stdout/stderr, source identities, build logs and actual outcomes remain retained.
An unexpected timeout, panic, process failure or malformed completion makes the
normal-completion request fail. There are no accepted negative dispositions in
the active request.

POSIX process CPU time includes all child threads and process startup. Windows
CPU time is unavailable in this apparatus. The exact helper has no yield counters;
counter values belong only to the separately named instrumented variant. These
short completion checks do not establish production incident rates, fairness
under unbounded work, a CPU-performance improvement, or cross-platform physics
determinism.

The [research dossier](../../../docs/research/rapier-renaissance-001/concurrency/)
and [dated evidence review](../../../docs/audits/2026-11-30-rapier-renaissance-001/concurrency/)
own source conclusions and qualification boundaries.
