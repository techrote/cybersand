# Dependency acquisition and build-reuse boundary

Historical analysis for CI-QUALIFICATION-RENAISSANCE-001, 2 December 2026.

The current GDExtension builders fetch the exact godot-cpp commit
`101ae38034304346a46ea9ea84ae156d3e860496`, install hash-locked SCons 4.10.1,
and preserve the existing Linux GCC/binutils and Windows LLVM-MinGW pins.
Normal/sanitized Native objects remain separate; native candidate artifacts
remain source-bound. This candidate changes none of those dependency identities.

Cross-job or cross-run compiled-artifact caching is not enabled. A safe cache
would need compiler/component and generated-input identity, complete header and
flag binding, corruption detection, source/run custody, trust-boundary review
and measured transfer/verification cost. The accepted local soliding reuse
already implements its bounded configuration guard. A new remote cache cannot
be justified by assuming that downloading a large godot-cpp archive is cheaper
than its roughly three-to-four-minute contemporary hosted build.

The [unmerged #708](https://github.com/techrote/cybersand/pull/708) explored
one same-run official Godot archive preparer per platform, with independent
consumer verification. Current main still acquires official Godot at individual
shards. That donor is historical design evidence, not an accepted runtime or
current-source qualification; its PR explicitly reports missing matched
measurements. This build increment does not silently import that workflow.

The original [fast-contract run 44903909709](https://github.com/techrote/cybersand/actions/runs/44903909709)
has now been recovered beyond its PR summary: its complete one-job inventory,
original raw job log and sole artifact `14707132041` were retained. The ZIP's
SHA-256 is `da80d52477dff1a2b85e638c904eba8f1fdab3da894b1b3e33ce3b279f0aef7a`.
The raw log establishes 24 focused controls, ten scheduling controls, the
93-workflow policy check and pinned actionlint. The artifact contains two Python
source files, not a matched performance packet. The API head is
`11e23b392b63dfb15ea0916c90ca8d9361d3406b`, but checkout actually executed merge
`8973470c9ed9b9ca6f467d0ac193994f91390a56`, tree
`b764e2d058506a48162bde1474dce72e2a62299d`. These distinct identities and the
original scope limits are explicit in
[ci-opt002-original-recovery.json](ci-opt002-original-recovery.json).
The green fast-contract job provides no full behavioural or speedup claim.

The original records are retained in `build-ci-opt002-originals.tar.gz`
(16,790 bytes), SHA-256
`dab02a69be6c8c31679a3a5d37fc7834f5d5301324343f28f63785eaea75a42e`.

The selected build improvements use fresh compilation without cache admission or
dependency republishing. Godot-cpp remains the largest measured build component.
The separate same-host experiment below supports a bounded Linux four-worker
candidate. Sharing compiled products or overlapping dependency and extension
compilation remains outside this increment.

## Contemporary acquisition and distribution costs

The complete 79-job inventory for accepted-main
[run 46772438207](https://github.com/techrote/cybersand/actions/runs/46772438207),
attempt 1, provides these original step intervals. Full rows and source-page
hashes are in [dependency-distribution-observations.json](dependency-distribution-observations.json).
Timestamps have one-second resolution; zero does not mean no work, and combined
steps do not isolate network, hashing and extraction.

| Original step | Observations | Median | Sum |
|---|---:|---:|---:|
| Pinned SCons installation | 2 | 3.5 s | 7 s |
| Exact godot-cpp checkout | 2 | 1.5 s | 3 s |
| Exact LLVM-MinGW preparation | 1 | 5 s | 5 s |
| Official Windows Godot download | 34 | 1 s | 32 s |
| Linux Godot download/hash/extraction/version check | 36 | 2 s | 77 s |
| Existing Windows Rapier artifact download | 34 | 1 s | 47 s |
| Existing Windows extension artifact download | 34 | 1 s | 47 s |

The graphical job adds one separate two-second Godot preparation. Platform runtime
sharing is already accepted; these are not new mission savings. Independent
extraction, archive hashing and actual engine-version checks would remain required
under shared-Godot distribution. Adding a preparer/upload/consumer dependency has
no established net benefit at these costs: **PERFORMANCE HOLD**.

Linux uploads the same `build/linux-runtime` directory under shard-runtime and
owner-review candidate namespaces. Each original API ZIP is 22,397,961 bytes;
upload steps take two and three seconds. Extracted contents were not independently
compared in this review. Removing the candidate namespace or replacing it with an
indirect reference would change a review contract for a small time opportunity;
neither change is selected. Retention and exact artifact-ID custody remain intact.

Checkout and project-import costs belong to the scheduling lane's assessment.
No shared import artifact, partial source staging or additional acquisition cache
is introduced here. The fresh godot-cpp two/four-job experiment instead targets
the substantially larger compilation stage with original source, archive contents
and all qualification obligations preserved.


## Actual Linux dependency parallelism result

The Linux worker of [run 47000118979](https://github.com/techrote/cybersand/actions/runs/47000118979)
completed the registered fresh-source `2, 4, 4, 2` population on one four-CPU
AMD EPYC 9V74 Ubuntu 24.04 worker. Exact execution source is
`ac41be10a748c51001e69922f3ef9ceeadef7990`, tree
`b3afbbf864c9db21db1265e1068310405809ed07`. The godot-cpp source pin, GCC 13.3,
binutils identities, SCons 4.10.1, build mode and flags remained identical.

| Observation | Two jobs | Four jobs |
|---|---:|---:|
| Original build observations | 341.1953 s; 347.8277 s | 265.0164 s; 265.4261 s |
| Mean dependency build wall time | 344.5115 s | 265.2213 s |
| Mean waited-child CPU | 678.0813 s | 975.2905 s |
| Maximum sampled descendant RSS sum | 483,168,256 bytes | 739,332,096 bytes |
| Minimum sampled host memory available | 15,031,640,064 bytes | 14,915,772,416 bytes |
| Maximum sampled `cc1plus` count | 2 | 4 |

The observed dependency stage is **23.0153% shorter**, saving 79.2903 seconds or
**1.32150 unweighted runner-minutes per build**. Waited-child CPU increases
**43.8309%**. The four-job setting therefore reduces occupied VM time while
performing more measured child CPU work on this host. Per-translation-unit CPU
was not recorded; no unsupported attribution to frequency, contention or helper
overhead is made. This is one worker with two observations per setting, with fresh
build roots and unchanged OS cache state, not a multi-host statistical estimate.

All four original inventories are equal: 1,089 object paths, 1,089 archive members
and 2,135 generated-input hashes. The retained 84,962,728-byte archive has SHA-256
`bc5f860471475c745ebad2b45988607a15c9a35c6996b0f08fea37570e6ef666`.
Every retained member's bytes and duplicate-name multiplicity were independently
verified against the original object hashes. The complete original ZIP contains
27 members, SHA-256
`09b3de2cb2569ac4b6ee298ad5901b17a4395f1c088edfca80744ef070141994`.
Readback also authenticates eight raw logs, 267 registered source-file hashes,
source/run/attempt envelopes, original process outcomes and all memory samples.
Full values and limitations are in
[linux-hosted-godot-cpp-comparison.json](linux-hosted-godot-cpp-comparison.json).
Generated source bytes were not separately retained, so their independent
comparison is between the four original path/hash inventories.

This is a demonstrated **PERFORMANCE GO within the observed Linux dependency
build experiment**. Production admission remains **HOLD** pending operating-policy
review and cumulative exact-source qualification. The experiment's original
record predates conditional production wiring; no owner-wide runner or billing
claim is made. Four compiler processes
inside one VM do not consume four hosted job slots. The sampled RSS sum is not a
physical-memory peak and should not be used as one.

The overall original workflow remains failed because its Windows archive
apparatus refused the first completed build. That is preserved as
[an independent invalid-apparatus result](godot-cpp-apparatus-correction.md).
The corrected Windows-only experiment retains the same four-arm population and
adds actual pinned-archiver admission before expensive compilation. Successful
Linux work is not repeated. Neither result qualifies application behaviour or
establishes a full GDExtension/Native required-result turnaround improvement.

## Bounded candidate admission

`tools/ci/native_build_capacity.py` admits only the reviewed values two or four.
The Linux producer supplies maximum four; the Windows cross-build producer
supplies maximum two. Four requires the actual GitHub-hosted Linux environment,
four logical and affinity-available CPUs, at least 4 GiB MemAvailable, and complete
CPU/memory controller observations through the current cgroup's ancestors. The
tightest inherited CPU quota and memory headroom constrain that decision. Unknown
or smaller environments preserve two. Native and sanitizer Make settings remain
unchanged.

The observation must match the exact workflow SHA, full tree, positive run and
attempt, and job identity. Both telemetry and an independent Git diff must show a
clean tracked checkout. The source-bound receipt is retained in the existing
build-timing artifact. Ten focused controls and independent review cover malformed
or incomplete observations, parent constraints and dirty source. See
[dependency-capacity-independent-review.json](dependency-capacity-independent-review.json).
This is pre-build resource admission, not a substitute for peak-memory monitoring,
the successful original process result or complete behavioural qualification.
