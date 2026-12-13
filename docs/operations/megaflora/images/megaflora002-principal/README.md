# Principal native living landscapes

These captures replay the **exact validated, seed-only Workbench rectangles**
for the Botanical Megatransect and Recovery Nursery through the ordinary native
`World`. Both runs completed with four observed workers and no native failure
inside the declared 45-minute outer bound. No finished vegetation was painted.

The [overview](overview.png) shows both complete final frames, and the
[regional atlas](megatransect-regions.png) divides the wide world into eight
contiguous views. Original native frames retain every pixel at their full
8192×1024 and 1024×512 resolutions. They are native diagnostic renders, not
application screenshots. The [actual colony Workbench gallery](../megaflora002-colonies/workbench/README.md)
is separate evidence of application operation.

## Captured worlds

| Scene | Native extent | Authored rectangles | Initial botanical cells | Duration | Final botanical cells |
|---|---:|---:|---:|---:|---:|
| Botanical megatransect | 8192×1024 | 121 | 71 | 16,384 ticks | 354,445 |
| Recovery nursery | 1024×512 | 21 | 9 | 8,192 ticks | 50,250 |

The megatransect contains giant woody forms, spreading and pendant crowns,
temperate trees, fern and bamboo understory, a real shallow pool, fungal
ledges, exotic organisms and a constructed conservatory. Thirty botanical
material types are present in its final census; Giant Kelp is exercised in
the separate shoreline habitat. Individual morphology is visibly affected by
competition and the placement of finite soil and food.

The nursery compares an ordinary soil bed, an authored ash-covered clearing,
and deadwood colonisation. Its two Oak crowns fill substantially between
the retained 4,096- and 8,192-tick frames. **This capture records establishment;
it does not inject fire, acid or excavation during the run.** It is an
interactive starting point for damage experiments, not a substitute for the
separate matched damage/regrowth controls.

## Visual findings and limits

The final megatransect shows substantial lower Redwood and Spire crowns,
thick supporting boles, a filled Blue Conifer, uneven broadleaf forms, a
continuous fern/bamboo layer, varied fungal cap sizes, and distinct lattice,
crystal, lantern and coral forms. The exact source images also retain the
unsuccessful outcomes: the Oak near x=2200 remains a short stump, and the giant
trees retain long, sparsely filled upper leaders. These competitive starts
are not equivalent to isolated finite-resource giant-tree fixtures. The
limited drapes below the conservatory lintels also remain visible; no extra
humus or energy was added to improve a finished frame.

Both worlds remain computationally active at the end of their declared
windows. The gallery does **not** claim that either complete landscape has
reached mature rest, nor that increasing tree height alone has resolved
canopy quality. Full initial and intermediate frames are retained so the
developmental trajectory can be inspected without relying on a selected final
crop.

## Water, activity and storage

| Native observation | Megatransect | Recovery nursery |
|---|---:|---:|
| Water quantity at every captured checkpoint | 19,702,320 | 0 |
| Last tick visited cells | 68,207 | 34,292 |
| Last active blocks / chunks | 178 / 24 | 55 / 12 |
| Visited cells in the final quarter | 275,697,653 | 76,073,282 |
| Total visited cells | 1,557,888,193 | 216,919,286 |
| Native tick time, accumulated seconds | 609.769 | 132.853 |
| Aggregate semantic ticks/second | 26.869 | 61.662 |
| Resident cell bytes | 67,239,936 | 4,202,496 |
| Owned storage estimate, bytes | 111,669,680 | 48,523,568 |

Water is measured by summing the native quantity carrier, not by counting
occupied blue cells. The megatransect's seven capture checkpoints retain
exactly the same quantity; all six nursery checkpoints remain dry. These
worlds contain finite authored pools and deposits and have no water emitter.

Timing was collected while other development and graphical jobs shared the
machine. It is **concurrent development evidence**, not a controlled
predecessor comparison. This gallery probe records aggregate native time; it
does not supply median or tail tick times. Storage values are explicit native
estimates, not measured process RSS, and include the probe's common
2048-chunk capacity configuration. Mature-rest acceptance and worker scaling
belong to their separately recorded qualification fixtures.

## Source and pixel custody

The freshly built native input key is
`3ca366b121201a5f06244436c5ed3f6c116b40f6b1dac9e87041b28d0476c1df`.
The gallery executable SHA-256 is
`8631fc514762927f23f095e6d4bc3423def9271e2c75bd86bf8f9c6172f59ea2`.
The [source manifest](source-inputs.json) records GCC 14.2, compiler flags,
all native input hashes, target hash and base commit
`6068139fcbc54ca597b064832946d1482f8dee6e`. The build is explicitly marked
as development execution with a dirty working tree; it is not relabelled as
clean-source release qualification.

The [execution receipt](execution.json) confirms that all 95 recorded native
inputs, the gallery target and the frozen executable still matched at
retention. The [ledger](ledger.json) binds recipes, durations, Water census,
species populations, anatomy bounds and each image. The [retention receipt](retention.json)
records **89 checks**, 23 byte-identical evidence files and both contact-sheet
transforms. Authored JSON and normalized rectangle streams match exactly.

Every completed PPM was converted immediately to a lossless PNG, reopened,
and compared byte-for-byte in RGB before the duplicate PPM was removed.
Each case's `pixel-consolidation.json` preserves the original PPM hash, PNG
hash and RGB hash. Full frames remain unmodified. The overview uses a 25%
nearest-neighbor reduction of the transect and the complete nursery at 100%;
the regional atlas uses eight adjacent 1024×1024 crops at 50%. Botanical pixels
come from native simulation; the sheets only crop, scale, arrange and label
the captured frames.

## Reproduction

Export the ordinary starts through the existing validated Workbench start
test, then build and capture the native target:

```sh
python3 tools/megaflora002/build.py \
  --target native/bench/megaflora_gallery.cpp \
  --output build/megaflora002-principal-native

timeout --kill-after=30s 45m \
  python3 tools/megaflora002/capture_colony_landscapes.py \
  --gallery build/megaflora002-principal-native/megaflora_gallery \
  --inputs build/megaflora002-principal-native/megaflora_gallery.inputs.json \
  --recipes build/megaflora002-starts-validated \
  --output build/megaflora002-principal-captures \
  --kind principal --workers 4

python3 tools/megaflora002/principal_gallery.py \
  build/megaflora002-principal-captures \
  docs/operations/megaflora/images/megaflora002-principal \
  --recipes build/megaflora002-starts-validated
```

The retained `authored-start.json` and `authored.rects` files in each case
also provide the exact inputs independently of future authoring changes.
`--only megatransect` or `--only recovery` captures one diagnostic case;
the final principal retention helper requires the complete two-case ledger.
The outer `timeout` command shown is the Linux invocation used here.

Disposition remains **Draft/HOLD**. These renders establish neither exact
live continuation with Wave Flow enabled nor physical Windows acceptance.
The inherited 94.31% sparse-rest observation remains below its unchanged
95% acceptance threshold.
