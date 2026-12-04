# Independent review of the unselected dispatch-value experiment

This bounded development witness compares experimental source
`eec95775ec44283f4aae5f31cf0c01913cc97fef`, tree
`fd0bd2674828b732b3fc1371345619e8de89800f`, against its exact parent and
frozen principal `58186571629d0eba0cd9616b14b04b60921c77a5`. The experiment
is **unselected**. It does not move the principal, replace its qualification,
establish AMD tail closure or claim physical owner acceptance.

## Static review

The exact two-file change introduces a private transient `RuleDispatch`
aggregate containing the existing `RuleKernel` and `Material` enum values.
Both enum underlying types remain `std::uint8_t`. The aggregate is a value
argument; no World member or persistent cell field is added.

All three call sites preserve their original classifications. In particular,
the Plant/Fungus recursion keeps the explicit `Combustible` kernel override,
the same material and the original default null botanical-observer argument.
The cache-hit literal verification call retains its actual observer pointer,
and the ordinary call retains its conditional botanical observer. The new
local constants are read only: the kernel is used for quantity tagging,
dispatch and the existing Plant/Fungus tests; the material retains the
original descriptor check and local material value.

The authoritative reaction prelude, native rule bodies, temporal lanes,
finite-resource accounting, literal mutation paths, certificate allocation,
same-job mutation vetoes and invalidation code are unchanged. Direct Git byte
comparison also confirms that `world_megaflora.inc`, the certificate header,
the three-oracle native apparatus and its Python controller are unchanged.
No semantic blocker was found in this review. Any computational benefit is
an experimental question for the separately registered timings.

## Actual original quick population

The retained `tools/megaflora_performance/compare.py` executed its original
quick matrix with no development subset or additional compiler define:
six scenarios (`species`, `woody`, `fungal`, `wetland`, `dormant-wake`, `mixed`),
requested workers 1 and 4, 1,024 semantic ticks, trace interval 16, chunk size
128, plus the original species and dormant-wake chunk-size-48 populations.
Both sources were freshly built using GCC 14.2, C++20, O2 and the original
normal flags. Build and native processes used the shared development host
with controller/process affinity restricted to CPUs 0–2.

All **32 native processes** completed naturally with return code zero.
All **16 source comparisons**, **16 worker comparisons**, **864 literal
pairs** and **2,688 trace pairs** passed. Observed work also matches throughout.
The three retained oracles include literal dense cell tuples, supported CYPS
bytes and the original native image/trace observations; these are native
functional checks, not Godot application screenshots.

The original report SHA-256 is
`4edaa9460187e641d36b9247072736cb93d9246c1bc22f65de8b59da4749d13f`.
The actual built control executable has SHA-256
`4634de7ebdaa7ed78f4719c8d181c4792e48ef531d10ff8be05a2ee8173650af`;
the experimental executable is
`2d4d8a1b1474db5f73c6fcddb8edaa30381edbbf435fff7c730dc2a6d6b5344d`.
The command, complete source/build inputs and scoped findings are in
`independent-review.json`.

All 1,216 raw members are retained, including actual executables, compiler
objects/logs, staged native inputs, every trace, sealed original snapshot,
controller bytes and process log. The 4,798,052-byte archive is split into
two parts; concatenation, decompression and every original member's bytes
and hash were checked. `raw-evidence.inventory.json` declares no exclusions.

This is a normal-build Linux development comparison. No sanitizer, Windows,
largest-world, full-matrix or original performance admission population for
this experimental source is claimed by this witness.
