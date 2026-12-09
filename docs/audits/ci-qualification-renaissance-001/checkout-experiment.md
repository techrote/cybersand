---
title: CI Renaissance bounded archive checkout experiment
status: Historical evidence
document-kind: audit
scope: Registered input-preparation comparison, retained Git history and narrow archive materialization
last-reviewed: 2026-12-03
---

# Bounded archive checkout experiment

**Disposition: PERFORMANCE HOLD; ordinary GDExtension checkout is unchanged.**
The [registration](checkout-experiment-registration.json) freezes three fresh
full and three fresh sparse checkouts on each of one Linux and one Windows
worker. The experiment excludes exactly 25 historical ZIP-chunk files totaling
226,722,110 working-tree bytes under `docs/research/ambient-002/evidence`.
Every other tracked path remains materialized, including all source, runtime
assets, fixtures, compatibility records, JSON and compressed JSON. This is
input preparation research, not fresh behavioural qualification.

## Completed contemporary observation

The frozen twelve-trial [run 47001251488](https://github.com/techrote/cybersand/actions/runs/47001251488)
completed successfully on source `20be9f151771daa149d08299ac9c51aecfcc54c5`,
tree `2f2e53be3814030dff57970a9d2f50b77e9ef3ec`. Both original platform archives
were SHA-256 verified against API metadata and their IDs were authenticated
against the actual producer job logs. Independent reduction used the exact
tested collector and policy bytes, all twelve original trial receipts, and
matched the original reducer identities, receipt hashes, observations and
medians. The [complete compact observations](checkout-observations.json) retain
every trial, original metadata/log digests, artifact IDs and provider group
timings.

| Three trials per arm per platform | Full median | Sparse median | Observed difference |
|---|---:|---:|---:|
| Linux total validated preparation | 27.902223 s | 27.434616 s | −0.467607 s (−1.68%) |
| Windows total validated preparation | 39.078 s | 37.641 s | −1.437 s (−3.68%) |
| Linux provider working-tree checkout | 1.709 s | 1.433 s | −0.276 s |
| Windows provider working-tree checkout | 4.354 s | 3.409 s | −0.945 s |
| Linux provider object retrieval | 22.218 s | 22.869 s | +0.651 s |
| Windows provider object retrieval | 23.740 s | 23.450 s | −0.290 s |

All arms retained the same 39,947 complete HEAD-reachable Git objects, the
565 Linux/533 Windows source-derived case inventory, 36/34 shards and 45
supplemental protected input hashes. Exact source-tree and materialization
checks cover the other retained tracked inputs. Materialized bytes fell from
631,453,198 to 404,731,088 on Linux, exactly the registered 226,722,110-byte
exclusion. The actual experiment consumed 434 unweighted runner-seconds
(7.233 minutes), finished its last job 440 seconds after the event, and had
observed peak concurrency one. Ordinary workflow runner-minute changes were
not measured; its checkout configuration has not changed.

**Keep production sparse checkout on PERFORMANCE HOLD.** The input-preparation
controls passed, but the modest observed medians do not establish a worthwhile
ordinary-workflow improvement. Fetched-ref hashes changed on both workers;
Linux gained one unrelated fetched ref after its first arm. Shared host caches,
counterbalanced order and different sparse/full fetch filters remain
confounders. The dominant acquisition time remains. No game runtime or
behavioural coverage qualification was replaced by this source-only experiment.

## Measured reason and limits

Current main spends 2,012 runner-seconds in checkout across 70 regression
shards. Original logs in
[run 46772438207](https://github.com/techrote/cybersand/actions/runs/46772438207)
provide a more precise distinction for two actual successful shard jobs:

| Source `7b991938`, original attempt 1 | Object retrieval | Working-tree checkout |
|---|---:|---:|
| Linux job 143092445369 | 17.163 s | 2.545 s |
| Windows job 143091553183 | 19.170 s | 5.243 s |

The [original-step baseline](checkout-original-step-baseline.json) retains
decoded-log hashes and exact provider group clocks. These two jobs are not a
representative distribution of all 70. Retrieval dominates them, so the
complete-object sparse experiment may save only modest materialization time.
Total validated preparation, including all new checks, determines its
performance disposition; no unobserved transfer saving is claimed.

## Pinned action and source/history admission

The pinned checkout
[`11bd71901bbe5b1630ceea73d27597364c9af683`](https://github.com/actions/checkout/blob/11bd71901bbe5b1630ceea73d27597364c9af683/src/git-source-provider.ts)
implicitly uses `blob:none` for sparse patterns unless an explicit filter is
provided. The registered sparse arm instead sets
`filter: blob:limit=1073741824`, retains `fetch-depth: 0`, and rejects **any
missing Git object reachable from HEAD** before compatibility checks. The large
limit is not proof of completeness; the original graph walk must prove that
every source/history object is actually present. Missing or larger future
objects fail the arm rather than becoming silently deferred inputs.

The exact 25-file policy must equal the skip-worktree inventory; every other
tracked path must exist, and both tracked worktree and index must be clean.
An assumed-unchanged flag cannot conceal edited source. Material compatibility
runs in every arm, checking baseline, historical source bytes, committed review
records and ancestry. Both platform execution plans and protected-input
digests must match across all six arms. No source or runtime result is borrowed
from a previous successful test.

The explicit sparse filter can still affect server-side packing. Depth-zero
fetch also includes all branches/tags; per-arm fetched-ref hashes reveal
unrelated branch changes that can affect additional acquisition. The full
control retains the current unfiltered fetch, so the result concerns the whole
registered candidate mechanism, not a pure disk-only microbenchmark. Git LFS
runtime payloads are not downloaded by this source-only experiment; ordinary
runtime acquisition and complete game qualification remain mandatory.

## Bounded execution and evidence

The workflow responds only to the explicit research branch. Literal
`ubuntu-24.04` and `windows-2022` jobs run sequentially, each retaining
`fail-fast: false` and literal `max-parallel: 1`. No provider-policy exception
or account-wide reservation is added. Linux uses full/sparse/sparse/full/full/
sparse; Windows uses the opposite order. Every checkout directory is fresh and
every arm uses the same exact workflow SHA. OS/page/network caches are not reset.

Each arm requires 4 GiB free. Cleanup removes only its exact named checkout
child, even after failure. Original starts, logs, plans and receipts remain in
a sibling evidence directory. The sixth checkout stays through reduction and
upload; at most one experiment repository is retained at a time. The pinned
action's post-cleanup returns when a removed checkout lacks `.git/config`, and
`persist-credentials: false` removes checkout credentials immediately.

The apparatus records checkout envelope, object-completeness check, source
guard, actual compatibility, plan production and total validated preparation.
It records Git/worktree bytes, CPU/logical CPUs, memory availability snapshots
and disk space. Memory snapshots are not process or VM peaks. Original masked
Actions logs separately provide fetch, sparse-configuration and working-tree
checkout intervals; `log-metrics` rejects missing/truncated groups or invalid
clocks and hashes the same bytes it parses. No additional Git tracing is used.
Original experiment observations retain 90-day artifact custody.

## Controls and admission

Twenty local controls cover actual synthetic Git repositories, absent
historical blobs, shallow ancestry, missing fixtures, extra exclusions,
assumed-unchanged edits, dirty source/index, wrong source or arm, broadened
policies, missing/duplicate/failed trials, mixed source/host/run/attempt,
invalid timings, original group completeness and literal workflow registration.
Independent review also supplied matching malformed tree/digest receipts and a
zero validated-preparation envelope despite positive checkout and control
durations. The reducer now binds the recorded tree to the registered commit's
actual Git tree, requires positive complete inventories and matching protected
input counts, and rejects contradictory nested timing envelopes. It permits
only a ten-microsecond rounding tolerance between sequential scopes.
Existing provider/scheduling policy gates and actionlint pass. These controls
validate the apparatus; they do not establish hosted performance or successful
game execution.

Only a separate, independently reviewed production patch would change the two
named regression checkouts after a measured net benefit and complete actual
Linux/Windows coverage. The experiment workflow itself is not proposed for
routine main admission. Rollback at this stage is to retain current full
working-tree checkout while preserving the original experiment evidence.
