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
