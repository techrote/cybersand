---
title: Botanical Renaissance morphology and scale atlas
status: Current
document-kind: guide
scope: MEGAFLORA-002 observed morphology, development windows and visual evidence for all 31 botanical species
canonical-for: [megaflora002-morphology-atlas]
last-reviewed: 2026-12-02
related-documents: [botanical-renaissance-mission.md, botanical-renaissance-woody.md, botanical-renaissance-colonies.md, botanical-renaissance-fungi.md]
---

# Botanical Renaissance morphology and scale atlas

**Draft/HOLD.** This atlas records all 31 native botanical materials, including
12 additions. Every pictured organ grew through the cellular kernel from seeds
and finite habitat resources. The [machine-readable atlas](botanical-renaissance-atlas.json)
contains specimen dimensions, tick windows, maturity qualifications, full-frame
hashes and the underlying evidence paths.

## Reading the measurements

Living counts include roots. Woody width covers all living tissue; colony and
fungal width excludes roots. Colony spans can include many daughter shoots:
a 506-cell Bamboo span is not a 506-cell-wide individual cane. Heights are
vertical aerial or hanging extents. Dimensions are observed results, not
species guarantees; available substrate, nearby organisms, support and local
transport change development.

The native capture input key is
`08b37ec1a5de606252455526256fc2051bd16cd957aee48f0918363409a33139`.
The JSON independently matches the four biological headers and growth kernel
to protected checkpoint `3c5e95ca71f5b4276e2607979ae6d11378b51a32` and later
admission checkpoint `f15bf6dd008192678fbba2e34576e7acba4f19ab`.
Later Workbench admission repairs do not alter those biological bytes. Original
development-build manifests remain intact; these captures are not retroactively
called clean release qualification.

## Woody atlas

All ten observations use **32,768 ticks**. The six established species use
256×768 worlds; the four additions use 512×1024 worlds. Both have finite soil,
but their different habitat sizes prohibit an equal-resource comparison across
those groups. Bole width is the contiguous central wood sample 12 cells above
the seed. Every final sample has zero active blocks and zero visited cells.

| ID | Species and full native frame | Living cells | Width × height | Bole |
|---:|---|---:|---:|---:|
| 167 | [Broad Oak](images/megaflora002-woody/broad-oak-native-32768.png) | 18,799 | 214×249 | 21 |
| 168 | [Spire Tree](images/megaflora002-woody/spire-tree-native-32768.png) | 38,161 | 184×553 | 15 |
| 169 | [Blue Conifer](images/megaflora002-woody/blue-conifer-native-32768.png) | 12,963 | 119×197 | 19 |
| 170 | [Drywood Tree](images/megaflora002-woody/drywood-tree-native-32768.png) | 4,324 | 118×132 | 15 |
| 171 | [Mangrove Tree](images/megaflora002-woody/mangrove-tree-native-32768.png) | 24,003 | 192×187 | 25 |
| 172 | [Lattice Tree](images/megaflora002-woody/lattice-tree-native-32768.png) | 14,988 | 154×215 | 7 |
| 186 | [Giant Redwood](images/megaflora002-woody/giant-redwood-native-32768.png) | 58,323 | 190×744 | 31 |
| 187 | [Banyan Tree](images/megaflora002-woody/banyan-tree-native-32768.png) | 36,214 | 244×210 | 9 |
| 188 | [Weeping Willow](images/megaflora002-woody/weeping-willow-native-32768.png) | 17,950 | 169×146 | 9 |
| 189 | [Umbrella Acacia](images/megaflora002-woody/umbrella-acacia-native-32768.png) | 10,659 | 165×141 | 15 |

Redwood reaches the monumental height target with a 31-cell bole. Banyan and
Mangrove add real paid prop shafts and absorbing root systems; Willow builds
pendant shoots. Computational rest does not mean complete development: Spire
retains 167 unfunded leaf fronts, Redwood 21 and Banyan 17. The
[woody guide](botanical-renaissance-woody.md) explains the exact transport boundary.

## Ground, climbing and aquatic atlas

These fixtures deliberately have different windows. **R256** means zero visits
in a measured 256-tick rest window. **W** means Water accounting is qualified,
without a separate rest-window claim. **Flow** identifies an active finite-fluid
habitat. Vine uses its later 8,192-tick result; its equal-window comparison at
1,024 ticks is separately retained. Epiphyte uses its finite-humus habitat.

| ID | Species and full native frame | Ticks | Living cells | Aerial span | Evidence |
|---:|---|---:|---:|---:|---|
| 173 | [Meadow Grass](images/megaflora002-colonies/successor-grass.png) | 1,280 | 3,545 | 254×61 | R256 |
| 174 | [Marsh Reed](images/megaflora002-colonies/successor-reed.png) | 1,024 | 688 | 9×88 | W |
| 175 | [Bramble Shrub](images/megaflora002-colonies/successor-bramble.png) | 1,280 | 5,607 | 251×51 | R256 |
| 176 | [Climbing Vine](images/megaflora002-colonies/successor-vine-mature.png) | 8,192 | 2,853 | 252×198 | R256 |
| 177 | [Carpet Moss](images/megaflora002-colonies/successor-moss.png) | 1,280 | 1,209 | 254×5 | R256 |
| 178 | [Giant Kelp](images/megaflora002-colonies/successor-kelp.png) | 2,048 | 8,826 | 342×350 | Flow |
| 179 | [Floating Fern](images/megaflora002-colonies/successor-floating-fern.png) | 512 | 122 | 35×4 | W |
| 190 | [Fern Bracken](images/megaflora002-colonies/successor-bracken.png) | 3,072 | 11,001 | 509×73 | R256 |
| 191 | [Bamboo Reed](images/megaflora002-colonies/successor-bamboo.png) | 3,072 | 18,616 | 506×221 | R256 |
| 192 | [Water Lily](images/megaflora002-colonies/successor-lily.png) | 2,048 | 244 | 84×6 | W |
| 193 | [Hanging Epiphyte](images/megaflora002-colonies/successor-epiphyte.png) | 3,072 | 2,774 | 50×262 | R256 |

Grass, Bramble, Moss, Reed, Vine and Floating Fern use 256×256 fixtures; Kelp and
the four additions use 512×512. Dense fans, sheaths, rhizomes and curtains are
actual tissue. Epiphyte support does not supply free food. The
[colony guide](botanical-renaissance-colonies.md) distinguishes the qualified
262-cell humus-fed curtain from the smaller bare-timber experiment.

## Fungal and exotic atlas

All ten rows use **4,096 ticks**, one seed at `(256,429)`, and a finite 510×40
soil bank in a 512×512 world. Every specimen has zero visits during its final
64 ticks. Shelf's small ground result is a different habitat from its deadwood
colonisation experiment, which produces six shelves and a 113-cell host runner.

| ID | Species and full native frame | Living cells | Aerial span | Roots |
|---:|---|---:|---:|---:|
| 180 | [Myco Network](images/megaflora002-fungal/fungal-180-native-tick4096.png) | 21,846 | 498×174 | 1,600 |
| 181 | [Tower Fungus](images/megaflora002-fungal/fungal-181-native-tick4096.png) | 6,236 | 163×340 | 698 |
| 182 | [Fan Coral](images/megaflora002-fungal/fungal-182-native-tick4096.png) | 6,618 | 155×187 | 549 |
| 183 | [Prism Flora](images/megaflora002-fungal/fungal-183-native-tick4096.png) | 5,856 | 84×226 | 333 |
| 184 | [Weave Flora](images/megaflora002-fungal/fungal-184-native-tick4096.png) | 3,635 | 53×179 | 331 |
| 185 | [Lantern Bloom](images/megaflora002-fungal/fungal-185-native-tick4096.png) | 6,088 | 94×181 | 438 |
| 194 | [Shelf Fungus](images/megaflora002-fungal/fungal-194-native-tick4096.png) | 720 | 47×5 | 576 |
| 195 | [Puffball Colony](images/megaflora002-fungal/fungal-195-native-tick4096.png) | 1,356 | 51×39 | 333 |
| 196 | [Spiral Coral](images/megaflora002-fungal/fungal-196-native-tick4096.png) | 5,109 | 82×123 | 520 |
| 197 | [Living Lattice](images/megaflora002-fungal/fungal-197-native-tick4096.png) | 9,215 | 109×232 | 446 |

Tower has a substantial filled cap; Prism forms paid facets, Lantern develops
closed pendants, and Living Lattice creates a porous structural body. These
forms share bounded local primitives. The [fungal guide](botanical-renaissance-fungi.md)
and [native suite log](images/megaflora002-fungal/native-fungal-suite.txt) retain
resource, mirrored-host, support-loss and continuation witnesses.

## Compare development visually

The predecessor authority is `19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d`.
Comparison sheets retain equal fixture windows; mature atlases explicitly use
longer windows. Captured PNGs preserve native pixels. Contact sheets arrange
or declare nearest-neighbor scaling; GIF timing and palette are presentation
choices, not measured simulation speed.

| Evidence | Woody | Colonies | Fungi and exotics |
|---|---|---|---|
| Predecessor comparison | [4,096 ticks](images/megaflora002-woody/woody-predecessor-comparison.png) | [Original seven fixtures](images/megaflora002-colonies/native-colony-comparison.png) | [1,536 ticks](images/megaflora002-fungal/fungal-predecessor-comparison.png) |
| Mature anatomy | [New families](images/megaflora002-woody/woody-new-family-atlas.png), [roots](images/megaflora002-woody/woody-root-cross-sections.png) | [New families](images/megaflora002-colonies/native-new-colonies.png) | [Ten families](images/megaflora002-fungal/fungal-mature-specimens.png), [deadwood](images/megaflora002-fungal/fungal-deadwood-colonies.png) |
| Growth stages | [Redwood](images/megaflora002-woody/giant-redwood-growth.gif), [Banyan](images/megaflora002-woody/banyan-tree-growth.gif) | [Bracken](images/megaflora002-colonies/native-bracken-growth.gif), [Bamboo](images/megaflora002-colonies/native-bamboo-growth.gif) | [Tower](images/megaflora002-fungal/fungal-181-growth.gif), [Lantern](images/megaflora002-fungal/fungal-185-growth.gif) |
| Individual variation | [Three Oaks](images/megaflora002-woody/woody-individual-variation.png) | [Equal-resource colonies](images/megaflora002-colonies/variation/overview.png) | [Eight-position experiments](images/megaflora002-fungal/variation/fungal-individual-variation.png) |
| Native habitats | [Woodlands and giants](images/megaflora002-woody/landscapes/woody-landscape-contact.png) | [Understory, ruins and wetlands](images/megaflora002-colonies/habitats/overview.png) | [Undercity, biosphere and grotto](images/megaflora002-fungal/landscapes/fungal-native-landscapes.png) |

## Landscape scale and remaining limits

The retained Redwood Forest reaches 356,869 living cells, Sanctuary 121,750,
Temperate Woodland 105,624 and Tropical Megaforest 238,129. Fungal Undercity
reaches 166,479, Alien Biosphere 111,013 and Lantern Grotto 128,285. Those final
samples rest. Prehistoric Understory remains active at its 16,384-tick capture;
Shoreline Kelp retains active fluid streams. Their lane ledgers preserve these
qualifications instead of describing every landscape as mature.

Regular branch spacing, a forked Willow crown and underfunded upper leaders
remain visible. Crowding can block establishment or strand nutrient paths.
Fully filled aquatic neighborhoods can refuse growth: dense fully submerged
kelp remains unqualified, and no Water is invented to improve its silhouette.
Supported local regrowth is distinct from rebuilding a complete lost crown.

Physical felling, branch rigidbodies and uprooting are not implemented acceptance
claims. Authored-start save/reopen differs from exact live-state continuation;
Wave Flow continuation remains unresolved. Local software-rendered screenshots
and hosted Windows builds do not establish physical Windows acceptance.
Concurrent capture timings do not replace controlled performance evidence.
The inherited **94.31%** sparse-rest result remains below the unchanged **95%**
criterion. The native suites record 271 woody, 158 colony and 7,901 fungal checks;
visual quality and these wider acceptance limits remain separately reviewable.
