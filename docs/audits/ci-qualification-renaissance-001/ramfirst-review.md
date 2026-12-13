---
title: CI Renaissance original RAM and RAM-first experiment recovery
status: Historical evidence
document-kind: audit
scope: Original four-host storage observations, source custody and production disposition
last-reviewed: 2026-12-02
---

# RAM-first assessment

**Production disposition: PERFORMANCE HOLD.** Both historical campaigns completed
successfully, and their underlying originals are available. The corrected
RAM-first campaign shows no median execution improvement in any of its four
selected shards. Its preparation results are mixed. This mission therefore
does not introduce a production tmpfs path or spend another full hosted campaign
repeating that small historical population.

The machine-readable [original observations](ramfirst-observations.json) retain
all 48 individual trial measurements, original member hashes, downloaded
artifact IDs and archive SHA-256 digests. Every downloaded archive matches the
digest in its original complete Actions artifact inventory. The complete job
inventories, both aggregate reports and all eight original paired-host artifacts
were recovered, rather than relying on PR prose.

## The two methods answer different questions

[#732](https://github.com/techrote/cybersand/pull/732), source
`a7a8c90bc1c876d8d6e667b580dda7ae34a2486c`, ran
[44976089046](https://github.com/techrote/cybersand/actions/runs/44976089046).
It built/prepared the source and runtime first, then copied them into a fresh
ordinary or real `/dev/shm` tmpfs workspace for each trial. It redirected the
controlled working directory, Godot binary, temporary and user/cache directories
into the selected arm. Every trial used a fresh copy and retained its original
logs, process timings and independent readback. This measures execution after
staging; it does not measure first-step direct checkout or compilation in RAM.

[#733](https://github.com/techrote/cybersand/pull/733), source
`ffc4d1a65b7f1ce85a840948f250ebb330b5f33d`, ran
[44976706404](https://github.com/techrote/cybersand/actions/runs/44976706404).
The first user-controlled step mounts an 8 GiB `tmpfs` with `noswap`, before
either checkout. Both arms receive direct full-history source checkouts. Each
then acquires dependencies, builds godot-cpp and the extension, acquires Godot,
imports the project and runs its three trials in place. The source, Git objects,
project, generated build inputs and experiment outputs of the RAM arm are
resident under that mount. The hosted agent, OS and host toolchain executables
remain outside it. This is the clarified RAM-first method, without an SSD-to-RAM
source copy disguised as direct preparation.

Both designs use shards 2, 6, 12 and 19, containing 11, 13, 16 and 16 cases:
56 unique Linux cases, three trials per arm per host and 336 complete case
executions per campaign. They use counterbalanced stock/RAM/RAM/stock/stock/RAM
or RAM/stock/stock/RAM/RAM/stock orders. The corrected experiment also reverses
preparation order between the two pairs of hosts. Its later trials reuse each
arm's project cache; its first trial is a cold project import, not a guarantee
that OS caches or network paths are cold.

## Original measured results

Positive change below means the RAM median was shorter. These are matched
within-host observations, not a full-current-CI speedup estimate.

| Campaign | Shard | Stock median | RAM median | RAM change |
|---|---:|---:|---:|---:|
| Staged #732 | 2 | 89.478 s | 88.944 s | +0.596% |
| Staged #732 | 6 | 132.317 s | 132.335 s | -0.014% |
| Staged #732 | 12 | 216.874 s | 216.394 s | +0.221% |
| Staged #732 | 19 | 191.071 s | 186.984 s | +2.139% |
| Direct RAM-first #733 | 2 | 107.729 s | 108.276 s | -0.508% |
| Direct RAM-first #733 | 6 | 120.692 s | 121.238 s | -0.452% |
| Direct RAM-first #733 | 12 | 209.020 s | 209.107 s | -0.042% |
| Direct RAM-first #733 | 19 | 137.503 s | 137.761 s | -0.188% |

The four corrected preparation pairs were 480.800/475.265,
372.192/387.079, 396.082/379.716 and 367.581/387.532 seconds
(stock/RAM, shards 2/6/12/19). The corresponding first-trial pairs were
111.841/110.129, 121.975/137.306, 221.255/213.958 and 140.146/146.767
seconds. Preparation and cold-import results therefore do not establish a
consistent advantage hidden by the three-trial medians.

Godot-cpp dominates corrected preparation: its eight arm builds take
268.667–359.707 seconds; extension builds take 77.263–101.171 seconds.
Network acquisition and compression also vary across arms. Moving storage
does not establish that these CPU/network costs become materially cheaper.

The staged workflow consumed 4,518 observed runner-seconds (75.300 unweighted
runner-minutes) and completed in 32m25s. The corrected workflow consumed 6,911
runner-seconds (115.183 minutes) and completed in 36m57s. They perform different
preparation work on different hosts, so their difference is not a measured RAM
penalty. Those totals are experimental cost, not projected production cost.

## Exactness and memory observations

All original case/import telemetry was independently re-read. Each trial has
the expected case sequence, exact experiment commit/tree/run/attempt,
`result: passed`, natural completion and no watchdog reach. All 48 GNU-time
receipts report exit status zero. The staged trials also retain explicit zero
process and independent-readback exits. The direct method's per-arm manifests
and original successful commands bind equal source trees, expected case lists
and Godot/native/Rapier hashes across both arms. No cached success is substituted
for the repeated executions.

The corrected hosts all expose four logical CPUs and approximately 15.61 GiB
physical memory. Shard 2 uses Xeon Platinum 8573C; shards 6/12/19 use Xeon
6975P-C. The staged shard 19 instead uses EPYC 7763, another reason not to
compare medians between campaigns as a storage effect.

| Corrected shard | Lowest sampled available RAM | Highest sampled Shmem | Maximum GNU-time process RSS |
|---|---:|---:|---:|
| 2 | 13.064 GiB | 1.284 GiB | 717.512 MiB |
| 6 | 12.886 GiB | 1.290 GiB | 717.574 MiB |
| 12 | 13.014 GiB | 1.293 GiB | 898.055 MiB |
| 19 | 12.746 GiB | 1.411 GiB | 971.633 MiB |

These are snapshots and GNU-time maximum-process observations, not a measured
simultaneous VM-wide compilation peak. All recorded swap snapshots show no
used swap and all trial GNU-time receipts report zero swaps. This does not
establish continuous VM-wide absence of swapping. The corrected prepared
workspaces were about 482 MB in the recorded byte count; the historical memory
headroom cannot establish that current, much larger source/evidence and future
qualification workloads fit safely in 8 GiB.

## Admission and possible future work

Keep ordinary storage and the existing complete evidence contract. No
experiment-only workflow is proposed for main. All historical source/runtime
identities and originals remain distinguishable; current main has 565 Linux
cases, substantially more than this 56-case sample.

A new RAM-first campaign is justified only if contemporary phase attribution
identifies a material filesystem bottleneck and a predeclared representative
sample includes the enlarged workload. It must preserve first-step mount,
direct checkout, fail-closed capacity checks, complete preparation, original
natural exits and external artifact retention. It must record actual mount
capacity, available memory, storage occupancy, compilation/process peaks and
failures. An arm that cannot finish remains failed; falling back to disk cannot
be reported as RAM performance. Current evidence provides no reason to accept
that operational complexity now.
