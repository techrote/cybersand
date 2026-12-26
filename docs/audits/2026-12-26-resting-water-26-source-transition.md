---
status: Current
authority: Historical
scope: Recorded source-only boundary; no execution or acceptance authority
---

# RESTING-WATER-26 source transition — 2026-12-26

- Mission: **RESTING-WATER-26**.
- Predecessor, main after the breakable worlds were merged: `69e12a7b99795f09a93ceb2f7376ed291e87e727`.
- Reviewed source checkpoint: `cc7d7216bca4f2093e862ff11faebc0ce7b4f07b`; tree `5685b53f2924d569571a2d0757d5c06cedd9a230`.
- Source checkpoint the predecessor's own gate admits: `d2497b107509a68dfb7639dac916fb4413a5516c`.

## What is admitted

2 of the 56 protected inputs change. The others must equal the predecessor's bytes, so
the catalogue, all 235 descriptors, their capabilities, appearance sources and pair rules,
the material identities and the eight-byte cell cannot change here.

The predecessor is read from Git and passes the
[OBJECTSHARD-WORLD-25 gate](2026-12-25-objectshard-world-25-source-transition.md), and through
it every earlier one, with their own pins. None of those pins or records was edited to admit
this source. The whole-World gate's boundary tests now run on the predecessor's files,
because that is the source they describe.

## What changes in play

| Change | On by itself? |
| --- | --- |
| Wave Flow leaves a chunk column out of its solve once it and both neighbours changed no cell and carried no flux for two solves in a row. Anything that touches it brings it back the same tick. | Yes; same answers |

Rest means Water that did not change, seen or unseen. Nothing is paused for being out of view.

## What this does not claim

Pins identify reviewed bytes. They are not execution, performance or owner acceptance. How rest
is recognised, and the `CYBERSAND_WAVE_VERIFY_REST` build that solves rested columns anyway and
stops if one moves, are described in [Wave Flow](../architecture/wave-flow-v1.md).

## Changed inputs

| Protected input | Predecessor LF SHA-256 | Admitted LF SHA-256 |
| --- | --- | --- |
| `native/include/cybersand/world.hpp` | `acafcc257dda37e6d7f895b0757d152a2f932c28fc16020c4711dbb9f338c567` | `7fe2024e78322f47ca9d2dbef1ed2299c4230053656494dbc3913c4779a11f92` |
| `native/src/world_wave.inc` | `3788005b9ce551263ca9a9140d2ac5bd890a0f2561aacd3b62183bbe95df2d08` | `0bfa2aef72abc2f180af4f4bdd82f31e1005b560f1d11145d7c2b508e72a1e14` |
