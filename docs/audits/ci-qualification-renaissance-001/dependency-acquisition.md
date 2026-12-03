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

The selected build improvement is fresh bounded extension compilation. It
reduces a sequential compiler path without cache admission or dependency
republishing. Godot-cpp remains the largest measured build component. Changing
its two-job bound, sharing its compiled products or overlapping its compilation
with the extension would require separate same-host CPU/memory and correctness
evidence under the owner's shared-capacity constraints.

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
