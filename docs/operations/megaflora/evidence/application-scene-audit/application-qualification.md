# Local application qualification: thirteen-scene evidence audit

**All thirteen MEGAFLORA-002 demonstration scenes completed their declared
ordinary Workbench Play windows.** This audit reconciles four retained local
application runs, their 26 full-resolution before/after screenshots, and two
original timeout attempts. It performs no new simulation and duplicates no
screenshots. Every original image hash, image size, readback, native publication
witness and application-log result was checked.

This is **complete local scene coverage across two native builds**, not a
single-source thirteen-scene acceptance gate. All runs used Linux, Godot 4.7.2,
GCC 14.2 and Mesa llvmpipe through X11. Pinned hosted qualification, performance
acceptance and physical Windows acceptance are separate. Disposition remains
**Draft/HOLD**.

The [machine-readable scene ledger](scene-ledger.json) records exact frame
hashes, source/runtime identities, counters, timeout history and links to every
original. The [read-only audit](audit.py) passes 633 consistency checks across
82 referenced files. Shared harness checks recur in each application batch;
their counters are not added together as independent scene tests.

## Completed application scenes

“Play” is the semantic-tick increment observed during the requested running
window. “Frame” is the final paused native tick associated with the published
screenshot and census. The small difference records the pause/acknowledgement
boundary; it does not lower the target. All before frames are at native tick
zero. All screenshots are 1600×900; the native world dimensions vary as shown.
The census covers the complete native extent, and each botanical total was
recomputed from material IDs 167–197.

| Scene and final screenshot | Native extent | Target ticks | Observed Play ticks | Frame tick | Botanical cells, before → after | Initial screenshot |
|---|---:|---:|---:|---:|---:|---|
| [Ancient Redwood Forest](../../images/megaflora002-woody/application/megaflora002-redwood-forest.png) | 2048×1024 | 4,096 | 4,096 | 4,097 | 28 → 134,752 | [Before](../../images/megaflora002-woody/application/megaflora002-redwood-forest-before.png) |
| [Temperate Woodland](../../images/megaflora002-woody/application/megaflora002-temperate-woodland.png) | 1024×1024 | 4,096 | 4,102 | 4,102 | 15 → 70,553 | [Before](../../images/megaflora002-woody/application/megaflora002-temperate-woodland-before.png) |
| [Tropical Megaforest](../../images/megaflora002-woody/application/megaflora002-tropical-megaforest.png) | 2048×1024 | 4,096 | 4,096 | 4,097 | 36 → 171,623 | [Before](../../images/megaflora002-woody/application/megaflora002-tropical-megaforest-before.png) |
| [Prehistoric Understory](../../images/megaflora002-colonies/workbench/frames/megaflora002-prehistoric-understory.png) | 2048×1024 | 2,048 | 2,049 | 2,050 | 61 → 61,144 | [Before](../../images/megaflora002-colonies/workbench/frames/megaflora002-prehistoric-understory-before.png) |
| [Wetland Mosaic](../../images/megaflora002-colonies/workbench/frames/megaflora002-wetland-mosaic.png) | 2048×1024 | 2,048 | 2,048 | 2,049 | 108 → 62,510 | [Before](../../images/megaflora002-colonies/workbench/frames/megaflora002-wetland-mosaic-before.png) |
| [Shoreline Kelp Laboratory](../../images/megaflora002-colonies/workbench/frames/megaflora002-shoreline-kelp.png) | 2048×1024 | 2,048 | 2,048 | 2,049 | 28 → 14,187 | [Before](../../images/megaflora002-colonies/workbench/frames/megaflora002-shoreline-kelp-before.png) |
| [Fungal Undercity](../../images/megaflora002-fungal/application/megaflora002-fungal-undercity.png) | 2048×1024 | 2,048 | 2,048 | 2,049 | 84 → 160,134 | [Before](../../images/megaflora002-fungal/application/megaflora002-fungal-undercity-before.png) |
| [Alien Biosphere](../../images/megaflora002-fungal/application/megaflora002-alien-biosphere.png) | 2048×1024 | 2,048 | 2,048 | 2,049 | 48 → 105,556 | [Before](../../images/megaflora002-fungal/application/megaflora002-alien-biosphere-before.png) |
| [Lantern Grotto](../../images/megaflora002-fungal/application/megaflora002-lantern-grotto.png) | 1024×1024 | 2,048 | 2,048 | 2,049 | 76 → 126,623 | [Before](../../images/megaflora002-fungal/application/megaflora002-lantern-grotto-before.png) |
| [Botanical Megatransect](../../images/megaflora002-principal/workbench/megaflora002-megatransect.png) | 8192×1024 | 2,048 | 2,050 | 2,050 | 71 → 216,817 | [Before](../../images/megaflora002-principal/workbench/megaflora002-megatransect-before.png) |
| [Giant Tree Sanctuary](../../images/megaflora002-principal/workbench/megaflora002-tree-sanctuary.png) | 1024×1024 | 4,096 | 4,096 | 4,097 | 7 → 42,976 | [Before](../../images/megaflora002-principal/workbench/megaflora002-tree-sanctuary-before.png) |
| [Overgrown Cloister](../../images/megaflora002-principal/workbench/megaflora002-overgrown-cloister.png) | 2048×1024 | 2,048 | 2,051 | 2,052 | 60 → 113,656 | [Before](../../images/megaflora002-principal/workbench/megaflora002-overgrown-cloister-before.png) |
| [Recovery Nursery](../../images/megaflora002-principal/workbench/megaflora002-recovery-nursery.png) | 1024×512 | 2,048 | 2,049 | 2,050 | 9 → 25,915 | [Before](../../images/megaflora002-principal/workbench/megaflora002-recovery-nursery-before.png) |

The native canvas area agrees with the complete material census in every
before/after record, including the actual 8192×1024 megatransect. Every frame's
uploaded native revision and world generation agree with its publication
witness. This establishes that the retained image belongs to the recorded
native world; a scene label alone was not treated as sufficient evidence.

## Runtime and source identity

| Batch | Scenes | Recorded batch checks | Readback source label | Native runtime | Original readback |
|---|---:|---:|---|---|---|
| Woody | 3 | 647 | `f15bf6dd0081` | `90d393dc9d3e` | [Readback](../../images/megaflora002-woody/application/application-readback.json) |
| Colonies | 3 | 789 | `f15bf6dd0081` | `90d393dc9d3e` | [Readback](../../images/megaflora002-colonies/workbench/frames/megaflora-app-readback.json) |
| Fungal | 3 | 773 | `a7927aad8b09` | `9c5a1913652b` | [Readback](../../images/megaflora002-fungal/application/megaflora-app-readback.json) |
| Principal | 4 | 896 | `edb56fd871d1` | `90d393dc9d3e` | [Readback](../../images/megaflora002-principal/workbench/megaflora-app-readback.json) |

The two complete native extension SHA-256 identities are:

- Woody, colony and principal batches, ten scenes:
  `90d393dc9d3e10f500909c1062fa2984615ba52baa991f4de64d10d9fd7fafb6`.
- Fungal batch, three scenes:
  `9c5a1913652b72f8d10cb94d866803421f6d3ee24db33246912ac0620c9da6d0`.

The later runtime receipts retain 125 native input hashes and identify native
build base `f15bf6dd008192678fbba2e34576e7acba4f19ab` with a dirty development
tree. The principal readback separately labels its capture baseline
`edb56fd871d10da4a0917e08d587c856fd567101`; its provenance records harness and
native input equivalence to checkpoint
`e098bbf679189432328120f0b064029af3fe7bc0`. Those distinct identities remain
separate in the ledger rather than being collapsed into one source claim.

The earlier fungal runtime receipt identifies base
`a7927aad8b0906006a44f928c56a4657d7662f69`, botanical core key
`08b37ec1a5de606252455526256fc2051bd16cd957aee48f0918363409a33139`, and the
bounded extent change. It does not contain the later receipts' complete
125-file native input map. Its screenshots are valid evidence for that
recorded run, but are not reattested as execution of the later adapter or its
retained-state correction.

All four captured authoring-provider hashes agree across the batches. The
harness has three recorded versions of its shared application test and two
versions of the successor wrapper; full hashes are retained in each batch's
source identity. The records also contain the exact engine version and the
same software-renderer string: OpenGL 4.5, Mesa 25.0.7, llvmpipe with LLVM 19.1.7.
The raw fixture's generic “hosted observation” label is preserved unchanged in
the originals. The execution receipts and this report correctly identify
these runs as local development.

## Original timeouts and timing observations

The two failed 240-second attempts remain in the evidence chain. Each retains
its original application log, readback, tick-zero screenshot and failure
messages. Neither attempt is counted as completed scene coverage.

| Original attempt | Target | Ticks before timeout | Elapsed seconds | Later bounded watchdog | Later completed Play window | Original evidence |
|---|---:|---:|---:|---:|---:|---|
| Ancient Redwood Forest | 4,096 | 2,758 | 240.289 | 600 s | 4,096 ticks in 431.885 s | [Failed readback](../../images/megaflora002-woody/application/retained-240s-timeout/application-readback.json) |
| Botanical Megatransect | 2,048 | 836 | 240.387 | 1200 s | 2,050 ticks in 536.312 s | [Failed readback](../../images/megaflora002-principal/workbench/failed-short-window/megaflora-app-readback.json) |

The later runs retained the same tick targets, native extension and authoring
provider hashes. They used a changed harness with longer bounded watchdogs.
The original primary timeout and its downstream missing-coverage/frame
failures remain explicit. Completing under a longer watchdog is not a
performance-threshold pass and does not erase the earlier result.

The following timings are application observations under concurrent local
workloads. Frame times include presentation and are not native tick times.
They should not be used as controlled worker-scaling or predecessor comparisons.

| Scene | Elapsed seconds | Semantic ticks/s | Median frame ms | p95 frame ms | Watchdog seconds |
|---|---:|---:|---:|---:|---:|
| Ancient Redwood Forest | 431.885 | 9.484 | 456.433 | 659.421 | 600 |
| Temperate Woodland | 249.318 | 16.453 | 295.817 | 440.606 | 600 |
| Tropical Megaforest | 461.474 | 8.876 | 283.045 | 503.620 | 600 |
| Prehistoric Understory | 117.566 | 17.428 | 246.469 | 336.782 | 240 |
| Wetland Mosaic | 185.330 | 11.051 | 144.270 | 298.973 | 240 |
| Shoreline Kelp Laboratory | 217.057 | 9.435 | 145.601 | 236.422 | 240 |
| Fungal Undercity | 201.100 | 10.184 | 85.634 | 143.533 | 240 |
| Alien Biosphere | 192.677 | 10.629 | 117.230 | 162.053 | 240 |
| Lantern Grotto | 139.821 | 14.647 | 59.377 | 92.647 | 240 |
| Botanical Megatransect | 536.312 | 3.822 | 306.140 | 409.223 | 1200 |
| Giant Tree Sanctuary | 143.450 | 28.554 | 130.536 | 202.906 | 600 |
| Overgrown Cloister | 170.844 | 12.005 | 150.992 | 239.988 | 480 |
| Recovery Nursery | 46.535 | 44.032 | 94.005 | 143.773 | 480 |

The [registered performance report](../../botanical-renaissance-performance.md)
retains the separate hosted campaigns and their acceptance outcomes. This
application audit does not substitute its scene-completion result for those
measurements or reinterpret the inherited sparse-rest criterion.

## Longer native windows and remaining activity

The [principal native atlas](../../images/megaflora002-principal/README.md)
retains the exact 8192×1024 megatransect at 16,384 ticks and the 1024×512 recovery
nursery at 8,192 ticks. Its [ledger](../../images/megaflora002-principal/ledger.json)
binds the original recipes, full-resolution frames, Water quantities and fresh
native source key
`3ca366b121201a5f06244436c5ed3f6c116b40f6b1dac9e87041b28d0476c1df`.
These are separately authored native replays. They do not extend the application
capture counters or establish exact live continuation with Wave Flow enabled.

The native landscape logs and their associated receipts were also reconciled
for all thirteen environments. All retained native Water census checkpoints
agree within each run. The activity distinction below is intentionally narrow:
a quiet final tick is different from a quiet final quarter. The whole-world
counters may include fluid activity, particularly in the shoreline habitat.

| Separate native landscape | Native ticks | Botanical cells | Final visits / active blocks | Final-quarter visits | Observed activity |
|---|---:|---:|---:|---:|---|
| [Ancient Redwood Forest](../../images/megaflora002-woody/landscapes/redwood-forest/native-census.txt) | 32,768 | 356,869 | 0 / 0 | 767,926 | Final tick quiet; earlier quarter active |
| [Giant Tree Sanctuary](../../images/megaflora002-woody/landscapes/tree-sanctuary/native-census.txt) | 32,768 | 121,750 | 0 / 0 | 21,117,227 | Final tick quiet; earlier quarter active |
| [Temperate Woodland](../../images/megaflora002-woody/landscapes/temperate-woodland/native-census.txt) | 16,384 | 105,624 | 0 / 0 | 0 | Zero visits throughout final quarter |
| [Tropical Megaforest](../../images/megaflora002-woody/landscapes/tropical-megaforest/native-census.txt) | 16,384 | 238,129 | 0 / 0 | 104,511,136 | Final tick quiet; earlier quarter active |
| [Fungal Undercity](../../images/megaflora002-fungal/landscapes/fungal-undercity/native.txt) | 8,192 | 166,479 | 0 / 0 | 0 | Zero visits throughout final quarter |
| [Alien Biosphere](../../images/megaflora002-fungal/landscapes/alien-biosphere/native.txt) | 8,192 | 111,013 | 0 / 0 | 0 | Zero visits throughout final quarter |
| [Lantern Grotto](../../images/megaflora002-fungal/landscapes/lantern-grotto/native.txt) | 8,192 | 128,285 | 0 / 0 | 0 | Zero visits throughout final quarter |
| [Prehistoric Understory](../../images/megaflora002-colonies/habitats/understory/native-capture.txt) | 16,384 | 119,403 | 37,002 / 86 | 150,335,541 | Active at final tick |
| [Overgrown Cloister](../../images/megaflora002-colonies/habitats/cloister/native-capture.txt) | 8,192 | 113,656 | 0 / 0 | 0 | Zero visits throughout final quarter |
| [Wetland Mosaic](../../images/megaflora002-colonies/habitats/wetland/native-capture.txt) | 8,192 | 67,370 | 0 / 0 | 0 | Zero visits throughout final quarter |
| [Shoreline Kelp Laboratory](../../images/megaflora002-colonies/habitats/shoreline/native-capture.txt) | 8,192 | 26,480 | 52,341 / 63 | 113,409,722 | Active at final tick |
| [Botanical Megatransect](../../images/megaflora002-principal/megatransect/native-capture.txt) | 16,384 | 354,445 | 68,207 / 178 | 275,697,653 | Active at final tick |
| [Recovery Nursery](../../images/megaflora002-principal/recovery/native-capture.txt) | 8,192 | 50,250 | 34,292 / 55 | 76,073,282 | Active at final tick |

Four worlds remain active at their final native checkpoint: prehistoric
understory, shoreline kelp, megatransect and recovery nursery. Three woody
worlds are quiet at their final tick but performed work earlier in the final
quarter. Six worlds recorded zero visits across their measured final quarter.
These observations do not, by themselves, adjudicate general mature-state or
performance acceptance.

## Visual findings and limits

The [woody application comparison](../../images/megaflora002-woody/application/woody-workbench-contact.png)
shows substantial lower trunks and developing crowns, with distinct broadleaf,
conifer and tropical layers. At the 4,096-tick window, the Redwoods and some
other giant leaders still have long sparsely filled upper stems. The sanctuary
application frame is likewise developmental. The longer native atlas preserves
the competitive megatransect Oak near x=2200 as a short stump; this outcome is
not omitted or replaced with an isolated specimen.

The [colony comparison](../../images/megaflora002-colonies/workbench/overview.png)
and [principal application contact sheet](../../images/megaflora002-principal/workbench/principal-workbench-contact.png)
show low fern/bamboo layers, reed beds, surface plants, wall vines and substantial
hanging curtains in the cloister. The shoreline's retained water columns remain
visibly artificial. The sealed submerged control remains a refusal case;
these screenshots do not demonstrate a natural fully submerged kelp forest.
The fitted 8192-cell panorama compresses individual anatomy into a narrow strip;
the full-resolution native regional views provide the corresponding detail.

The [fungal application comparison](../../images/megaflora002-fungal/application/fungal-workbench-comparison.png)
shows varied cap sizes, substantial stalks, shelf colonisation, distinct exotic
forms and dense lantern-and-epiphyte gardens. Some tall fungal columns still
have limited caps in the early application frame, and some repeated geometric
motifs remain. A completed tick target is not an aesthetic acceptance claim.

The recovery nursery compares ordinary soil, an authored ash-covered clearing
and deadwood colonisation. Its application frame and longer native replay record
establishment. **Neither capture injects fire, acid or excavation during the
run.** They are interactive starting points for owner experiments; matched
damage/regeneration controls are separate native qualification evidence.

## Reproduce this evidence audit

Run from the repository root with Python 3 and Pillow:

```sh
python3 docs/operations/megaflora/evidence/application-scene-audit/audit.py --check
```

The command reads the existing artifacts, verifies their hashes and metadata,
reconciles every completed and failed application readback with its original
logged result, verifies the native-context records, and refuses a stale ledger
or broken report link. It performs no native compilation, application launch,
scene mutation or image rewriting. The ledger's paths are relative to the
repository root; this report links directly to the retained originals.

No physical Windows acceptance follows from this audit. Authored-start reopening
and native source/capture evidence also remain distinct from exact live-state
continuation with Wave Flow. The owner retains physical evaluation and final
acceptance; disposition remains **Draft/HOLD**.
