---
status: Current
authority: Historical
scope: World and Wave source review for Busy Worlds on 29 December 2026
---

# BUSY-WORLDS-30 source transition

The [Destruction at Scale II source](2026-12-29-destruction-source-transition.md)
at `c52a8c5b285fb2e25c0f47cd4328d9da7e442c51` and the measured baseline
at `d27811353e2aeb5f4c91e14baecaa2c5e9ce5152` agree on all 57 protected inputs.
[Busy Worlds](https://github.com/techrote/cybersand/commit/95c608deea7308ab6745e7c029e50e959ca5b18d)
at `95c608deea7308ab6745e7c029e50e959ca5b18d` changes three of them.

| Protected input | Baseline LF SHA-256 | Successor LF SHA-256 |
| --- | --- | --- |
| `native/include/cybersand/world.hpp` | `23806f0d873d3d14a1c059feb61eff704e0dcadac6c801910a1dddbe24a7f863` | `d43a71b1b17621ef880893bff188d00f16f256d17fbed61d7829a08e062bb419` |
| `native/src/world.cpp` | `907318882968d5cf395a408e89842020b0e7e6d43cc2f138d0afd9842f07462e` | `99fadfc95a0d2204ddcaf0f83897da4d0187d631b68cea827c51b501ac3b1141` |
| `native/src/world_wave.inc` | `1aae3122e5e2b1495f98984d2eb6d99ab218c50ab6abdab042b6677e7e849448` | `7d8747d829003fb79aa40944a4c71c280ec7811109408045422107985214e371` |

The World header declares a private ObjectShard debit operation and an
owner switch for Wave task timings. The debit consumes a validated structural
row in journal order, copying each finish and recording each cell mutation.
It shares wake and hard-surface tile work within the row and falls back to
individual writes for pressure, inertial state, settled discovery or a live tick.

Wave shares the cell reset with that operation. A complete vertical group
can reuse a settled water column only while its membership, coverage and
inputs remain valid. Body contacts, oil and falling water require fresh work.
Lateral transfers remain live. Eight internal faces can retire together when
all nine cells are dry or all nine are wet outside the responding band with
hybrid flow disabled. Transfer application can skip a zero run only with no
incoming transfer. The optional worker clocks measure overlapping jobs.

The [catalogue gate](../../tools/material_catalogue/reaction_successor.py)
checks ancestry and all 57 inputs at each checkpoint, then requires the full
new set in the working tree. This preserves the 329 material slots, rules,
capabilities, cell format and liquid assignments. The inventory authenticates
these source bytes. [Performance evidence](../operations/destruction-at-scale.md)
covers execution separately.
