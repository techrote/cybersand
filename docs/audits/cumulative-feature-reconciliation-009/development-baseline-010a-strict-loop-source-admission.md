# 010A strict checkpoint loop: exact source registration

Mission: `CUMULATIVE-DEVELOPMENT-BASELINE-010A`.

Disposition: **Draft/HOLD**. This is a single append-only source transition for
an observed strict-build failure. It does not reset a historical source hash,
change a compiler flag, authorize a mainline merge or claim runtime/scientific
qualification. The frozen botanical control remains
`867b31fcb3bee9a7b092e74641e30053fe1bb27a`.

## Observed failure and exact correction

Q2 documentation run `48934619412`, job `150504901722`, failed five original
native World controls because GCC rejected both range-loop value bindings in
`World::restore_transient_obstacles_checkpoint` with the retained
`-Werror=range-loop-construct` setting. The complete failure and the other
thirteen independently classified tooling failures remain in
`material-tools-recovery-010a/q2-docs-failed.json` and its adjoining review.

The production correction was authored as
`bb70d678c13be526f98d23034b71d22d7342bdeb` and is published at
`ae8c4270592be3157af1d0d78b543e71eb26a4e8`, tree
`7343ba1e1027177df7108e6e97ab5167af089d73`. Exactly two loops change
`const auto [index,id]` to `const auto& [index,id]`. The saved container is a
const reference and neither loop modifies it. Each loop observes the same
index and body ID in the same order. The existing prevalidation, bounded
allocations, destination writes, vector moves, wrench assignment and maximum
body-ID accumulation are unchanged. No World numerical step or payload
serialization bytes are changed by these two source statements.

## Literal successor

The prior 86 transition records, their order, source IDs, review files and
before/after hashes remain unchanged. Their canonical JSON SHA-256 is
`0a08d24a9e68211dd5bf33182e7b37220379b9c78ed400ceef8ced8b0c9d354a`.
Only this 87th row is appended, within the already approved 010A path scope:

| Path | Source commit | Previous LF SHA-256 | Exact target LF SHA-256 |
| --- | --- | --- | --- |
| `native/src/world.cpp` | `ae8c4270592be3157af1d0d78b543e71eb26a4e8` | `0fc7f7d50468eb50f4c9142118897eea3ee6b9a5cf5f1c764304445f04d70572` | `b8ae8a8c963af75e27fddf23953ac464b5ff45fc49623fdb1ea242940e5c1889` |

The ordinary checker still authenticates complete committed bytes, retained
ancestry, linked hashes, mission scope/order and committed review facts. It
receives no new exception or matching rule. The M5 reader source and exact
three-consumer inventory remain at their original admitted identities.

## Historical test scope and added complete control

The original source-history test used `TRANSITIONS[82:]` when the four initial
010A transitions were the end of the sequence. Its selection is now the fixed
historical interval `[82:86]`. All original 82-record hashes, four-record
assertions, `83608c95362ca6bd174b482b0ef62c6ccf25acbb` source assertions and prior
mission-scope hashes are unchanged. This selector change was reviewed
specifically for the legitimate appended record; it is not an open suffix
waiver.

A new independent control requires exactly 87 records, pins the complete
unchanged 86-record prefix to the canonical digest above, and requires the
single exact appended dictionary. A second control reads both committed
World versions, proves the complete new file is exactly the two approved
binding replacements, verifies both hashes and checks the materialized
current source. Every original adverse source-checker predicate remains.

The native/build input map changes only this World file; all 52 SWARM
definition inputs remain unchanged. Genuine new Linux and Windows producers,
the bounded current-side Water comparison and the original native World and
endpoint-effect controls must still execute against this source. Their
success cannot be inferred from this source-only registration.
