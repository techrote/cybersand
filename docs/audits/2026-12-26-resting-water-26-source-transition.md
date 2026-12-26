---
status: Current
authority: Historical
scope: Recorded source-only boundary; no execution or acceptance authority
---

# RESTING-WATER-26 source transition — 2026-12-26

- Mission: **RESTING-WATER-26**.
- Predecessor, main after the breakable worlds were merged: `69e12a7b99795f09a93ceb2f7376ed291e87e727`.
- Reviewed source checkpoint: `115f0d78a57780ea04aae047dae4d7e9b70b8385`; tree `3cd12a4e1e6175de58c69cffe29da6aa3a9684b5`.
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
| `set_wave_full_solve` solves what rests as well, so that tests can hold one against the other. | No |

Rest means Water that did not change, seen or unseen. Nothing is paused for being out of view.

## What this does not claim

Pins identify reviewed bytes. They are not execution, performance or owner acceptance. How rest
is recognised, and the `CYBERSAND_WAVE_VERIFY_REST` build that solves rested columns anyway and
stops if one moves, are described in [Wave Flow](../architecture/wave-flow-v1.md).

## Changed inputs

| Protected input | Predecessor LF SHA-256 | Admitted LF SHA-256 |
| --- | --- | --- |
| `native/include/cybersand/world.hpp` | `acafcc257dda37e6d7f895b0757d152a2f932c28fc16020c4711dbb9f338c567` | `18df7902445110a0b4ba3545fde8ded2afddbcfc84fb05e62c1b71299239825c` |
| `native/src/world_wave.inc` | `3788005b9ce551263ca9a9140d2ac5bd890a0f2561aacd3b62183bbe95df2d08` | `1aae3122e5e2b1495f98984d2eb6d99ab218c50ab6abdab042b6677e7e849448` |
