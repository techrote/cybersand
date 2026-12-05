# Independent review of the selected prepared capture

The selected admission successor is `0fc8029ba0b0b3def5fd0e0316d7cdba0761b2a6`.
Its complete native subtree, including the independent fingerprint witnesses,
matches principal integration checkpoint
`d9782280cdfc90e8e251c37a9374b012642b70cb` after applying unchanged test/tooling
commit `23b5fdf38b3b536604e9f8bb6f1a8d18a849c5a6`. The resulting detached
qualification source is `3600339e99279518b2978fd4ac5b05f10061fdbd`.
The principal subsequently prepared remote source object
`c673c1b5226ce1892cad4049785c518d6198b12f` from that integration checkpoint.

[The compact receipt](capture-only-independent-review.json) binds source,
compiler inputs, objects, executable, executed results and original logs.
Raw logs and temporary qualification objects remain outside Git.

## Source boundaries and exactness

Only two production native headers differ from the cumulative union. The
`PreparedWorldBuilder` header is byte-identical after substituting its one
capture call back to the original function. All native implementation files and
`World` layout remain identical. The generic two-pass capture is unchanged.
The bulk installer, writer extraction and forced-inline prototype are excluded.

The new prepared capture uses the immutable setup's canonical count for the
existing payload header, then scans **every actual stored cell in the domain**.
It independently counts the actual canonical cells and refuses a count mismatch.
For equal counts, it emits the same row-major tuple stream as generic capture.
The builder still compares that digest with the immutable prepared payload.
Consequently, removing the preliminary count traversal does not permit missing,
extra or substituted actual state. The code retains stored authority under
transient masks and treats non-ambient Empty cells as canonical cells.

The independent source review found no semantic defect. Existing retained-World
fingerprints, final admission guards, normalization, receipt formats, native
mutation order and persistence behavior are unchanged. No new persistent field,
derived cache or whole-domain tuple copy is introduced; the existing bounded row
buffer remains the capture allocation.

## Executed selected-source qualification

All 15 translation units from the current `TEST_SOURCES` inventory were rebuilt
with GCC 14.2, O0 test fixtures, O2 native core, enabled assertions and the
per-byte physical hash oracle. Compiler garbage-collection settings limited
build memory; they do not change runtime optimization flags. Reuse of the six
original native core objects was independently justified by compiler identity,
object digests and all **53 compiler-derived transitive local input digests**.
Neither changed capture header is a dependency of those core objects. Callers
that include them were freshly compiled.

The build completed in 246.15 seconds with a 334,376 KiB compiler peak. Executable
SHA-256 is `169f705397a1b5d6e9ef9243fa5876b8774bedc96b1bd344c10fd9d987a12d4b`.
These build measurements are local execution metadata, not production performance.

Two monolithic attempts were killed by SIGKILL after 74 passing cases and no
assertion failures, on the unchanged `extended material families` case. The
second attempt bounded allocator arenas and trimming; it reached the same
resource boundary. Both failed attempts are retained. An initial runner refusal
also remains recorded: its source-inventory check mistook an issue-number `#`
inside a test name for a preprocessor directive, before executing the binary.

The original source inventory was then partitioned into **191 disjoint substring
filters covering all 197 cases exactly once**, using the existing test executable
interface and default allocator environment. **196 cases completed successfully**;
the same six-World fixture was resource-killed even in isolation. No fixture,
World configuration or tested budget was changed.

All **43,592 production physical hashes** in the isolated campaign were compared
with the literal per-byte oracle with **zero differences**. The focused case
included 426 direct World comparisons and 3,702 checked production hashes.
The selected receipt case passed 91 assertions, including the new actual-count
and equal-count substitution guards. The inherited SHA-256 known-answer and
accelerated/portable differential tests passed and reported
`x86_sha_extensions (dual-path parity)`.

This is **not a complete selected-source native pass**. The earlier union
campaign's complete 197/197 result remains separately identified in
[native-local-qualification.json](native-local-qualification.json). Its
`test_world.o`, which contains the resource-limited fixture, and all six native
core objects are byte-identical to this selected build. That establishes an
unchanged-code control; it does not convert a killed execution into a pass.
Hosted monolithic normal, verifier, sanitizer and MSVC qualification remains
mandatory.

## Memory attribution and isolated follow-up

The resource-limited case retains six `World({16, 3, 200})` instances. They keep
the default activity block size 32, scheduling core size 64, radius 2 and active
core capacity 4,096. The inherited nonaligned geometry bound in
`JobEffects::activity_slot_capacity` uses an axis of 68 because 16 is not divisible
by 32. `ParallelState` therefore allocates flag/deadline element storage of:

`4,096 × 68² × (1 + 8) = 170,459,136 bytes per World`.

Six Worlds require **1,022,754,816 bytes (975.375 MiB)** for those two arrays alone,
before `JobResult` storage, native chunks, allocator overhead and other state.
The ordinary default geometry (chunk 128, activity block 32, core 64) uses only
589,824 bytes for these same arrays. This source-derived attribution concerns
an unusual supported single-worker geometry; it is not a graphical Workbench
memory-equivalence result.

A tighter proof based on the number of intersected chunks and their activity
blocks is a useful isolated follow-up. It must retain negative-coordinate seam
behavior, checked capacity refusal and 32-bit arithmetic safety. The principal
keeps this research outside the frozen primary foundation. No such capacity
change is adopted by the selected capture-only source.

The new capture review does not recover the predecessor's approximately 1.5%
combustion cost, establish the owner's 250 ms admission target, or qualify a
Windows runtime or portable evaluator. Those remain separately measured gates.
