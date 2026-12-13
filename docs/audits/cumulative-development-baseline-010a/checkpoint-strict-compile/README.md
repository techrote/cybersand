# Exact checkpoint-loop strict compiler correction

The original Q2 Docs campaign failed five unchanged native World candidate
methods because GCC treats a copied pair in a range loop as an error under the
existing `-Wall -Wextra -Werror` policy. Both failures are in
`World::restore_transient_obstacles_checkpoint`, at the two loops over
`saved.occupied`. The original hosted log is SHA-256
`d5ad10481cfe396f5b9f9e787e6bf4d260ecdad7243d99d896cb9cd60a416735`.

The correction changes exactly two `const auto` structured bindings to
`const auto&`. The source container is immutable and remains alive throughout
both loops. The first loop still fills the same destination arrays in the same
order; the second still calculates the same body high-water value. Validation,
allocation, mutation timing and all refusal predicates are unchanged.

`result.json` and the raw before/after logs retain actual strict GCC compilation
of the complete World translation unit. The original input fails on both
range-loop diagnostics, and the corrected input passes with the same strict
flags. This is a syntax compilation control, not execution of a native module or
a substitute for the five full original candidate cases. The original failure
and the mandatory full cases remain in the repository qualification programme.

The corrected native source is published in
`ae8c4270592be3157af1d0d78b543e71eb26a4e8`, tree
`7343ba1e1027177df7108e6e97ab5167af089d73`. Of the complete 299 compiled/build
inputs, exactly `native/src/world.cpp` differs from producer 83608. All 52 SWARM
definition inputs remain identical. The old runtime is therefore not eligible
for reuse with the corrected native source: a genuine Linux and Windows producer
is requested, with delivery and canonical publication disabled until its actual
bytes and input custody are authenticated. Source-admission registration and
full targeted executions are separate obligations, not claimed by this receipt.

## Actual five original native World controls

The five unchanged `NativeWorldCandidateTests` now pass on this exact corrected
native source. The owned command returned zero naturally in 506.167 seconds,
with no timeout or surviving child report. The raw log and
`native-world-controls.json` retain the command, complete 164-input before/after
source identities and original Q2 test-file hash. Those input digests are equal.
Only unrelated workflow/runtime-selection commits landed during this campaign;
its initial and final Git revisions are both retained, and every file consumed
by the native World experiment remained unchanged.

Every method compiled and executed independent external reference and candidate
Worlds using the original compiler flags, deadlines and assertions. The passing
methods cover density/RGBA changes and exact exported replay sources; the last
Megaflora identity and complete material census; pair products and quantity
accounting; short static persistence with the complete physical owner; and
unchanged generated-table parity with untouched native source. Their shared
original assertions also retain worker-count equality, restored physical-state
hashes, palette bounds, reserved-ID exclusion and full stored-grid accounting.

This closes the five demonstrated local native World failures. The complete
hosted documentation campaign and packaged-runtime qualification remain separate
mandatory observations. No original Q2 failure is relabelled as a pass.

## Raw log custody

Generated `.log` files named by these observations are retained as exact members
of `cybersand-010a-q3-generated-control-logs.zip`, rather than generated source
checkout files. `ARCHIVED-LOGS.json` records each original path, byte count,
SHA-256 and Git blob, together with the durable archive identity. All 25 members
were independently read back and verified before removal from the checkout.
The original failed and successful observations and their result records remain
unchanged; the raw files also remain retrievable at immutable source commit
`11c2e9c24c565f49def6eb471a8c4f982102ab90`. `FILES.json` binds the remaining
tracked evidence and this archive index.
