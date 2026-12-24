---
status: Current
authority: Historical
scope: Recorded source-only boundary; no execution or acceptance authority
---

# COLLAPSE-THEATRE-24 source transition — 2026-12-24

- Mission: **COLLAPSE-THEATRE-24**.
- Predecessor, main's 235-slot source: `9d186e783008304e1f98d405c36815d993c1ede7`.
- Reviewed source checkpoint: `14f2192c0d41a9001534be802b640bfa5833a113`; tree `1d492d1384cef424629a0b5d892ead8a341e4a17`.
- Source checkpoint the predecessor's own gate admits: `079250cdd60e9a80f3bdf7321abdf33cb72f33b0`.

## What is admitted

Eight of the 56 protected inputs change. The other 48 must equal the predecessor's bytes,
so the catalogue, all 235 descriptors, their capabilities, appearance sources and pair
rules, the material identities and the eight-byte cell cannot change here.

The predecessor is read from Git and passes the
[MATERIAL-EXPANSION-23 gate](2026-12-23-material-expansion-23-source-transition.md), and
through it every earlier one, with their own pins. None of those pins or records was edited
to admit this source. The expansion gate's boundary tests now run on the predecessor's
files, because that is the source they describe.

## What changes in play

| Change | On by itself? |
| --- | --- |
| Rubble of a broken-off piece is Stone in a state of its own (2), and such a grain falls and slides like a powder. Painted Stone (0) and Stone made by events (1) keep their rule. | Yes, but only Structures makes it |
| Stone, Rust and Cullet join the powders a piece may shed. Masonry crumbles to Stone, steel to Rust, glass to Cullet, timber and insulation to Ash. | Yes, with Structures |
| Stone is drawn as broken rock instead of cobbles, and a look may shine by itself. | Yes |
| Four looks are appended, 28 to 31: two lit windows, dark blue cladding and signal orange. Looks 0 to 27 are unchanged. | When painted |
| Chosen liquids may fall several cells a tick and find their level through a connected body. [Quick liquids](../architecture/quick-liquids.md) has the law. | Off in the World; the Workbench turns it on for oils, acids, lava and their like |
| Soft growth that touches nothing firm may fall, or cling to a chosen layer. | Off |
| Wave Flow Water walks only the rows around liquid. | Yes; meant to give the same answers faster |
| A moving piece's mask may be renewed in one ordered pass, and workers may be lent between ticks. | Used by Structures |

The first three alter how an existing scene can look or settle. The liquid and growth
choices are neither hashed nor saved in the World; whoever restores one makes them again.

Before it was merged this record was renewed once, from checkpoint `8eed20edf0d9aa021d778439a8137c72e110294b`: the Water walk added
mask coordinates that could overflow at the far edge of the World, and now compares distances.

## What this does not claim

Pins identify reviewed bytes. They are not execution, performance or owner acceptance. The
checks and measurements are in [Collapse Theatre](../operations/collapse-theatre.md).

## Changed inputs

| Protected input | Predecessor LF SHA-256 | Admitted LF SHA-256 |
| --- | --- | --- |
| `godot/scripts/material_finish.gd` | `01212d2d1b701e044c354461f6cf9633714cccecedf442ba45f3363975ea6386` | `37a7997144e2ab75879351a10c2dbe5f7640931928e0a2eb22146a12968ecce9` |
| `godot/shaders/material_palette.gdshader` | `a8a48da3f14ab31a13be5e44eacbc31e73803eb172f37f1129553d62027a1939` | `a4284bd2e3a8cb112620517b6e3edc5651649a653ef0922efd15810910116d63` |
| `native/include/cybersand/material_finish.hpp` | `d78ce0c3b05faa61182915b1d280e29e5d2aec3b5af59ee92c54fa53ee892ebd` | `636ce971b935c34e88903b9de726f983332fd7249f5524eab46d2e30e12478e3` |
| `native/include/cybersand/material_mechanical_compat.hpp` | `a9c1b310c42663d0e42fe32f4aad68905be7ff479d95b8c519b1cd2979f65cd2` | `d0912982e67ec5b04d83d15d686d051971f3b68042ceecb4083c8aaf1dd1e374` |
| `native/include/cybersand/world.hpp` | `95e810fe645c8390e8a34e382735810617b5db3b7ecb3db06829e3d1585709a2` | `0435ce79dc2df485d19491141174304096d4d636f95151bc44d5ea98e6b41c9c` |
| `native/src/world.cpp` | `f2a9a766af9f7b559dcddb58c084cb79b0a448575a0e4543b9bc252bdcbc184c` | `67f784ef2234ffaed06de87821dbb097e5e81b63f25bb82170971c688e93f91b` |
| `native/src/world_base_kernels.inc` | `3b8883510d5c765eadc698c08f99f69a4b89a29a31afa6f79a31697d0893a1bd` | `2fedfe1fee53eff676ee01b4fc1c51450d0659d2b8cf3e105ad99c163930520a` |
| `native/src/world_wave.inc` | `5b9e681a41debafea48fdef628d06ccd93b51ba95466a8221c3c2844b3de8d29` | `96b6d17ee3e9381d59e884588f764eb4d3fd51c1a3f5a9f2a5ca7fed82b92dc8` |
