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
