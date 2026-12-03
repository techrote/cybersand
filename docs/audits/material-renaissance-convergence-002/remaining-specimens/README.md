# Final-source Hanging Epiphyte and Myco specimen custody

Both user-specified achievements were already executed successfully by the original final-source MSVC job. This review authenticates those existing results; no native workload was repeated.

Source: `6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b`, tree `b73f3d399a52b0877a0cd9c9733215dea3058cfc`. Original run [47004333542](https://github.com/techrote/cybersand/actions/runs/47004333542), attempt 1, MSVC job `143906277434`. The complete original artifact `15671333088` was rehashed to `580704d13ea1932b84862d50556f3c43bfcb4dc74bc9228e630a97508181acdd`. Compiler: MSVC 19.44.35230, x64, normal optimized native build.

| Specimen | Original fixture and checkpoint | Final-source result | Original captures retained here |
| --- | --- | --- | --- |
| Hanging Epiphyte | `test_megaflora_colonies.cpp`, `renaissance_surface_and_hanging`, finite-humus World, 512 by 512, one worker, tick 3,072 | **2,774 Epiphyte cells**, aerial height 262, width 50, stored energy 3,720. Original subsequent 256-tick zero-visit rest assertion passed. | `epiphyte-humus-3072.png`, 512 by 512 |
| Myco-seeded fungal specimen | `test_megaflora_fungal.cpp`, `specimens`, 512 by 512, one worker, tick 4,096 | **21,846 botanical cells**, physical hash `c5e799367ea400ee`, stored resource 80,415, zero visits in the final 64 ticks. | Native `fungal-180` frames at ticks 0, 128, 512, 1,536, and 4,096, all 512 by 512 |

The Myco figure counts the complete botanical population grown from its single seed, including locally funded fungal descendants; it is not a count of only material ID 180.

## Original authored conditions

The Epiphyte World uses the original boundary walls, Wood rectangle `(180,76,152,4)`, finite Packed Earth rectangle `(240,77,33,3)`, and one Hanging Epiphyte seed at `(256,80)`. Its unchanged fixture checks finite nutrient potential, rooted holdfasts, foliage, dimensions, and subsequent dormancy. The specimen fixture SHA-256 is `072190f5da839bca7d8e986ca85e44e5996115cdfa2a89a0e3c96ae9598ed136`.

The Myco World uses the original boundary walls, Packed Earth rectangle `(1,430,510,40)`, lower Wall strip `(1,470,510,1)`, and one Myco Network seed at `(256,429)`. Its unchanged fixture checks finite potential every 128 ticks, real fruiting, distinct family silhouettes, and late dormancy. The complete fungal fixture SHA-256 is `e6c3cbeb8e9b4f09db3f5e4df33919b0509c2379b131d292b6519f20eeb754ec`.

Both complete original fixture files are byte-identical in pinned control `867b31fcb3bee9a7b092e74641e30053fe1bb27a` and frozen final source `6571`. Each hash also matches the actual MSVC input ledger. The full original native process logs, source fixtures, six unmodified native PNGs, original qualification receipt, independent review script, and corrected reviewer-premise records are retained in `evidence.tar.gz`; `inventory.json` authenticates every file.

## Evidence boundary

This directly verifies the two final-source specimen achievements, native census, original diagnostic pixels, relevant native assertions, and successful natural process exits. The original entire colony and fungal tests passed 158 and 7,901 assertions respectively. Their individual test executables are identified by the original build receipt but are absent from this artifact, so this review does not claim a new hash of those executable bytes.

This is not a dedicated pinned-control/final-source comparison of complete CYPS or dense tuples for these two specific specimens. It does not extend the separate complete-byte comparison results to a different fixture. It is not a new Windows application run, performance result, runtime publication, or physical owner acceptance. Both native tests and all existing assertions remain unchanged.
