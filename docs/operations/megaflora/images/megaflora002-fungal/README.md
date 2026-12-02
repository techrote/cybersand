---
title: MEGAFLORA-002 fungal and exotic visual evidence
status: Current
document-kind: reference
scope: Source-bound native morphology, variation, growth stages, deadwood hosts and graphical appearance
canonical-for: [megaflora002-fungal-gallery]
last-reviewed: 2026-12-02
related-documents: [../../botanical-renaissance-fungi.md]
---

# Fungal and exotic visual evidence

These are actual native cellular simulations and graphical shader captures.
Every organism grew from an ordinary seed. PNGs preserve the native image
pixels; contact sheets add labels outside those pixels. Enlarged details use
nearest-neighbor sampling. GIFs use actual recorded stages with presentation
palette quantization; exact colors remain in the PNGs.

## Start here

| Figure | What it establishes |
|---|---|
| [Predecessor comparison](fungal-predecessor-comparison.png) | Six original identities at the same 1,536-tick window, seed position and finite soil. Each pair shows MEGAFLORA-001 on the left and MEGAFLORA-002 on the right. |
| [Mature specimen atlas](fungal-mature-specimens.png) | All ten identities at 4,096 ticks. The longer window allows monumental Tower caps to finish and remains separate from the equal-time comparison. |
| [Anatomy close-ups](fungal-anatomy-closeups.png) | Paid coral polyps and tube walls, filled crystal bodies, porous rosettes and unequal Lantern pendants at 2× native pixel size. |
| [Individual variation](variation/fungal-individual-variation.png) | Eight ordinary seeds per species on identical finite soil at different positions; Tower, Prism, Lantern and Puffball at 4,096 ticks. |
| [Deadwood host colonies](fungal-deadwood-colonies.png) | Mirrored Wood hosts, finite consumption and six Shelf brackets over a 113-cell surface runner. |
| [Damage and local regrowth](fungal-damage-and-local-regrowth.png) | Mature Tower at tick 4,096; 768 ticks after severing; another 256 ticks after one finite feed grain and local clearance. |
| [Native landscapes](landscapes/fungal-native-landscapes.png) | Three seed-authored environments at 8,192 ticks, retained at native resolution. |
| [Actual shader swatches](fungal-role-phase-swatches.png) | Sixteen material/role/phase combinations rendered through the application shader on local Linux OpenGL3/llvmpipe. |

## Full landscapes

| Environment | Native size | Living cells at tick 8,192 | Full frame | Recorded growth |
|---|---:|---:|---|---|
| Fungal undercity | 2048×1024 | 166,479 | [PNG](landscapes/fungal-undercity/native-tick-8192.png) | [GIF](landscapes/fungal-undercity/native-growth.gif) |
| Alien biosphere | 2048×1024 | 111,013 | [PNG](landscapes/alien-biosphere/native-tick-8192.png) | [GIF](landscapes/alien-biosphere/native-growth.gif) |
| Lantern grotto | 1024×1024 | 128,285 | [PNG](landscapes/lantern-grotto/native-tick-8192.png) | [GIF](landscapes/lantern-grotto/native-growth.gif) |

Each directory also contains full-resolution frames at ticks 0, 64, 256 and
1,024, its exact rectangle replay, a valid authored-start wrapper and native
census log. All final samples report zero active blocks and zero visited cells.
The biosphere retains 1,976,250 Water quantity units at every recorded census.
These campaigns ran concurrently with other development; their aggregate timing
is not an isolated active-growth benchmark.

The undercity has finite buried Nano Feed deposits. The grotto has finite humus
pockets for its hanging epiphytes. Some crowded or depleted organisms retain
unfinished organs; the gallery preserves those outcomes. Fully packed coral
pools constrain growth because admission must relocate existing Water.

## Qualification and provenance

The [catalogue and measured atlas](../../botanical-renaissance-fungi.md) explain
the anatomy, habitat, resource and lifecycle semantics. The native World suite
passes 7,901 checks; the planner passes 3,438,206 checks under UndefinedBehaviorSanitizer.
All ten isolated specimens have zero visits in their final 64 ticks. The wide
Myco fixture has 79,654 living cells over a 2,046-cell finite bank and zero visits
in its final 128 ticks. Native worker equality and continuation controls are
separate from unqualified exact continuation with Wave Flow.

The predecessor authority is `19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d`.
Native core input digest:
`08b37ec1a5de606252455526256fc2051bd16cd957aee48f0918363409a33139`.
Fungal executable SHA-256:
`d863df83d9a41c7de56bc9ee027763b26715e6127be02e75630052597bd4b25a`.

| Receipt | Contents |
|---|---|
| [Specimen provenance](fungal-image-provenance.json) | Actual input formats/hashes, source manifest, output hashes, exact crops and recorded stages. |
| [Native suite](native-fungal-suite.txt) and [inputs](native-fungal-inputs.json) | Assertions, counts, rest windows, workers and build identity. |
| [Checkpoint binding](source-checkpoint-binding.json) | All 96 native input/test files matched byte-for-byte to committed checkpoint `3c5e95ca71f5b4276e2607979ae6d11378b51a32`. The original development manifest remains unchanged. |
| [Planner sanitizer](planner-ubsan.txt) and [inputs](planner-ubsan-inputs.json) | Exhaustive planner controls and executable/source identity. |
| [Variation provenance](variation/variation-provenance.json) | Four experiments, native census, exact recipe hashes and seed positions. |
| [Landscape provenance](landscapes/landscape-provenance.json) | Full censuses, hashes and byte-identical geometry across the Workbench wrapper repair. |
| [Baseline consolidation](baseline-lossless-consolidation.json) | Verified PNGs and reconstructable original native P6 digests. |
| [Graphical appearance](appearance-graphical.txt) | Godot 4.7.2/OpenGL3/llvmpipe output and the source shader hash. |
| [Rejected authoring route](authoring-route-negative/) | Preserved first Workbench failure and validator diagnosis; negative evidence, not application acceptance. |

The shader SHA-256 is
`fff1610ec555e7a689292f1acc950cee3fbff53f3c9604619cd2099d3cbb8425`.
Local graphical evidence does not establish pinned hosted qualification or
physical Windows acceptance. Complete Workbench screenshots are retained
separately from these native diagnostic renders.

## Reproduction

The native fixture is `native/tests/test_megaflora_fungal.cpp`; its captures feed
`tools/megaflora002/fungal_gallery.py`. The retained rectangle inputs feed
`native/bench/megaflora_gallery.cpp`. Generate individual variation with
`tools/megaflora002/fungal_variation.py`; assemble the three landscapes with
`tools/megaflora002/fungal_landscape_gallery.py`. Each tool verifies its executable
against the build manifest. Consolidated PNG inputs require a receipt that
reconstructs the original native P6 bytes and digest.
