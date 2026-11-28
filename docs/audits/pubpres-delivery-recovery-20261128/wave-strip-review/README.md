# Wave strip selection and Empty certificates

Local independent review on 28 November 2026 of [PR #767 review item 1](https://github.com/techrote/cybersand/pull/767#issuecomment-7246396783). Tested application `cc82ceaf38d666233cd24918279dbdbd5e2af4b2`, tree `b97f3923bf083a608f547d8e54b203e548a4df6e`. The fixture built unchanged native sources with the existing `CYBERSAND_WAVE_VERIFY_EMPTY_DERIVED` verifier. Production runtime objects were reused unchanged.

## Strip invariant

`World::set_simulation_region` converts a single rectangle to an inclusive rectangular range of scheduler cores. `core_for_cell(x,y)` maps each axis independently using floor division. In `advance_wave_flow`, `included_chunk` computes local X bounds from the chunk X origin, global core X bounds and core size. Each chunk entering the sorted array passes this calculation. A task can group successive Y coordinates only when their X chunk coordinate is equal. Consequently every entry in the task has exactly the same local X interval. Vertical clipping can differ between rows. If the first entry excludes columns from a half, each lower entry excludes the same columns, so the full-half precondition refuses a certificate for that half. This applies to both `clean` and `empty_derived`. The no-region path supplies the full X interval to every chunk.

Source locations at the tested commit are [region construction](https://github.com/techrote/cybersand/blob/cc82ceaf38d666233cd24918279dbdbd5e2af4b2/native/src/world.cpp#L2294), [coordinate mapping](https://github.com/techrote/cybersand/blob/cc82ceaf38d666233cd24918279dbdbd5e2af4b2/native/src/scheduler_geometry.cpp#L34), [chunk clipping and strip construction](https://github.com/techrote/cybersand/blob/cc82ceaf38d666233cd24918279dbdbd5e2af4b2/native/src/world_wave.inc#L1400), [column admission](https://github.com/techrote/cybersand/blob/cc82ceaf38d666233cd24918279dbdbd5e2af4b2/native/src/world_wave.inc#L571), and [certificate admission](https://github.com/techrote/cybersand/blob/cc82ceaf38d666233cd24918279dbdbd5e2af4b2/native/src/world_wave.inc#L860).

## Executed controls

The standalone [test](strip_selection_test.cpp) ran 16 Windows x64 native cases with MSVC 19.38.33145, two Wave substeps, one active body mask, three stacked 128-cell chunks and three Water shafts. The top chunk has a partial Y selection and the middle chunk has its full height selected. A 32-cell core splits both horizontal halves. A 64-cell core selects one entire half and excludes the other. The original source verifier reads actual material, weight and meta both when a certificate is created and when it is reused.

Each case ran 100 ticks under partial selection and 110 ticks after full re-entry. The excluded shafts retained their Water while paused, the selected shaft settled, all shafts settled after re-entry, and all 765 Water units remained present throughout. Eight cases had Wall beneath the Stone. In eight additional cases two supported diagonal stones braced the center Stone above an empty aperture. The aperture remained empty at every checked tick. Removing only the center Stone then admitted Water into that aperture during five additional ticks. The two fixture designs executed 3,400 native ticks in total.

| Global origin | Core size | Wall-backed Stone hash | Open-below Stone hash |
|---:|---:|---:|---:|
| 0 | 32 | 16411344292541700920 | 8108286188909697423 |
| 0 | 64 | 17992337511707442556 | 6075189102224951243 |
| -384 | 32 | 5585777754637648499 | 6045786242410759333 |
| -384 | 64 | 15544702996316240135 | 642417240047647249 |

Each table entry is the complete physical-state hash after 210 ticks, identical with one and four workers. All semantic checks passed.

In a separate disposable object build, a deliberate mutation inserted the following line immediately before `if (last.y > region.max_y)` in `included_chunk`. The fixture and all other inputs were identical.

```cpp
if (coord.x == 0 && coord.y == 1) { wave.min_x = 0; wave.max_x = size; }
```

This forces the reviewer's proposed partial-top/full-lower X asymmetry. The first positive fixture then terminated inside native verification with exit 86, distinct from the fixture assertion exception exit 87. The mutation was isolated to the diagnostic object and has no application commit.

To reproduce from the application root in a Visual Studio x64 developer shell, build into a fresh temporary directory. Set `R` to the application root and `TEST` to the absolute path of this fixture, then run these commands from the temporary directory.

```bat
cl /nologo /std:c++20 /EHsc /O2 /DNDEBUG /DCYBERSAND_WAVE_VERIFY_EMPTY_DERIVED /I "%R%\native\include" "%R%\native\src\world.cpp" "%R%\native\src\material_rules.cpp" "%R%\native\src\scheduler_geometry.cpp" "%R%\native\src\settled_world_discovery.cpp" "%TEST%" /Fe:strip_selection_test.exe
strip_selection_test.exe
```
