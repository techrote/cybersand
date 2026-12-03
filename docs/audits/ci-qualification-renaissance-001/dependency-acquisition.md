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

The selected build improvement is fresh bounded extension compilation. It
reduces a sequential compiler path without cache admission or dependency
republishing. Godot-cpp remains the largest measured build component. Changing
its two-job bound, sharing its compiled products or overlapping its compilation
with the extension would require separate same-host CPU/memory and correctness
evidence under the owner's shared-capacity constraints.
