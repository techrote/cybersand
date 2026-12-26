---
status: Current
authority: Historical
scope: Recorded source-only boundary; no execution or acceptance authority
---

# OBJECTSHARD-WORLD-25 source transition — 2026-12-25

- Mission: **OBJECTSHARD-WORLD-25**.
- Predecessor, main after the Collapse Theatre was merged: `b7b9a0092d76926319fb8d2716094d4ab42ddc23`.
- Reviewed source checkpoint: `d2497b107509a68dfb7639dac916fb4413a5516c`; tree `b1c5b6a78e2c06049446ab56c4e7efc1cc191076`.
- Source checkpoint the predecessor's own gate admits: `14f2192c0d41a9001534be802b640bfa5833a113`.

## What is admitted

5 of the 56 protected inputs change. The others must equal the predecessor's bytes, so
the catalogue, all 235 descriptors, their capabilities, appearance sources and pair rules,
the material identities and the eight-byte cell cannot change here.

The predecessor is read from Git and passes the
[COLLAPSE-THEATRE-24 gate](2026-12-24-collapse-theatre-24-source-transition.md), and through
it every earlier one, with their own pins. None of those pins or records was edited to admit
this source. The theatre gate's boundary tests now run on the predecessor's files, because
that is the source they describe.

## What changes in play

| Change | On by itself? |
| --- | --- |
| Every hard material that stays where it is put can break loose as a piece, 148 instead of 15. What grows and what copies cannot. | Only with Structures |
| Crumbs: metal to Rust, glass to Cullet, what burns or grew to Ash, earth, plaster and ice to Dust, the rest to Stone. | Only with Structures |
| The World can be read in blocks for general strength, and says which blocks are awake or covered by pieces. | Used when strength is on |
| Wave Flow leaves a chunk alone when it and its neighbours hold no Water, and a dry chunk stirs its neighbours' Water only from within two cells. | Yes; Water at rest may fall asleep sooner next to moving dry matter |
| Heavy liquids keep last tick's runs of sleeping chunks. | Yes; same answers |
| A piece that covers what it covered wakes nothing but Lava, Acid and Fire beside it. | Yes, with Structures; Water and powders beside a resting piece fall asleep |
| Water no piece has moved through for a while loses its waves (`set_wave_settling`). | No; the collapse settings ask for three seconds |
| A visit to a cell that could do nothing is left out (`at_rest`). | Only in a World that does not count events: the collapse settings, and bare Worlds without the event meters; same answers |
| Wave Flow walks each water level of a column by itself, and passes over rows it knows to be dry. | Yes; same answers |
| The picture for the screen is copied by the idle workers, and only changed looks are copied. | Yes; same bytes |
| The mask of the pieces is composed in bands of rows by idle workers; rows with nothing to run are passed over; growth is looked for only where something that grows was written. | Yes; same answers |

## What this does not claim

Pins identify reviewed bytes. They are not execution, performance or owner acceptance. The
checks and measurements are in [Breakable worlds](../operations/breakable-worlds.md).

## Changed inputs

| Protected input | Predecessor LF SHA-256 | Admitted LF SHA-256 |
| --- | --- | --- |
| `native/include/cybersand/material_mechanical_compat.hpp` | `d0912982e67ec5b04d83d15d686d051971f3b68042ceecb4083c8aaf1dd1e374` | `0a71452598013b89f4632d5cc984184545b82132220908fa00808a1124606b66` |
| `native/include/cybersand/world.hpp` | `0435ce79dc2df485d19491141174304096d4d636f95151bc44d5ea98e6b41c9c` | `acafcc257dda37e6d7f895b0757d152a2f932c28fc16020c4711dbb9f338c567` |
| `native/src/world.cpp` | `67f784ef2234ffaed06de87821dbb097e5e81b63f25bb82170971c688e93f91b` | `91666346cf903f1fc5c9c1958e6c92a670bdc63b2210b9420f523aa912f9ad1e` |
| `native/src/world_wave.inc` | `96b6d17ee3e9381d59e884588f764eb4d3fd51c1a3f5a9f2a5ca7fed82b92dc8` | `3788005b9ce551263ca9a9140d2ac5bd890a0f2561aacd3b62183bbe95df2d08` |
| `native/tests/test_material_mechanical_descriptor.cpp` | `6283714dce3e15cc1f6133a32fb93487a89b13fa1545091778c80e8cb043e469` | `5737a385101d1648b4e48b9c0f4277ec0269226310c7d986b35c010c2561c8d7` |
