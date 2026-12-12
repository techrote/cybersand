---
title: Original Claude and cumulative native Water comparison 010A
status: Current
document-kind: audit
scope: Ten bounded native apparatus pairs on exact original and cumulative source; independent of Windows application acceptance
canonical-for: []
last-reviewed: 2026-12-12
related-documents: [../water-fidelity-010a.md]
---

# Original-source native Water comparison

This is the retained first campaign. The [corrected-source campaign](corrected-3c976d5f/README.md)
records the subsequent required native build correction, a genuine current
rebuild and ten new current executions against these unchanged original
observations. The freeze reconciliation below applies specifically to `c97ba10d`.

**10/10 bounded pairs pass exact observed physical equality.** Twenty actual
executions compared original Claude #922 against the committed cumulative
World after the mechanical and boat World changes. This is a Linux standalone
native apparatus result. Windows ordinary Workbench launch, owner-canvas Load,
complete configuration, source/runtime identity and physical owner acceptance
remain separate obligations.

| Identity | Original reference | Cumulative candidate |
| --- | --- | --- |
| Commit | `27d41d8b8512bab6220be3e6ae707499a44ba84c` | `6f79c3dceeccee856985f9b649c4064a7860e1bd` |
| Tree | `9bbcecd916194401354f71018fdb64ea80dc0d9f` | `ffa4e5391b15bef26eed99c83510755bc25a9f14` |
| Benchmark executable SHA-256 | `7ca7924be8023cc961b4e9685cd391b96487b428755ae22d24a3f227d5983b88` | `f4e22897eecde5bf816cb7a574d18f3e30adab418f8b93ddfc2095e84b1e6649` |
| Recorded materialized source/build files | 89 | 136 |
| Compiler-emitted project input closure | 50 | 75 |
| Compiler-emitted system header closure | 350 | 457 |

Both executables use the unchanged original `native/bench/wave_waterwall.cpp`,
SHA-256 `897e4244635df35b1028350edd205bfc5b7f217b39369ef7be342a64fe3fdff4`.
The actual build is `make build/wave_waterwall`: GCC 14.2.0, C++20, `-O3`,
`-DNDEBUG` and pthreads. The current build completed in 78.851 seconds with
exit zero. Its command, compiler executable hash and warnings are retained.
The first isolated Make preflight failed because the materialization omitted
the included `native/tests/simulation_optimizations.mk`; the exact committed
file was then materialized and the build succeeded. That failed preflight is
retained, not recast as a simulator failure or silently removed.

## Workload and observations

The workload and observation fields repeat the retained historical #679/#922
driver, blob `abb45ea804482e9c810c4b347b729c4a51f864fe` at carrier
`4f0500608e39fc5380aab05cd5634122eae4ed83`. The original apparatus is not edited.
Each `flat_surge`, `uphill_surge`, `reservoir`, `falls` and `tank` fixture runs
for 600 native ticks with six workers, once at Gameplay and once at Fast Lip.
Lanes alternate order by scene. Gameplay uses two rounds, coast 32, speed 256,
launch budget 128 and 4,096 parcel slots; Fast Lip uses three rounds, coast 256,
speed 512, budget 1,024 and 32,768 slots. The complete command for every run is
retained in the evidence archive.

For every pair, the original comparison's sampled physical rows at ticks
0/60/120/180/240/300/360/420/480/540/600, release counters, all eleven PPM frame
hashes and final `state_hash()` match exactly. Every sampled quantity drift is
zero. No solver values or observed outputs were normalized to obtain equality.
As in the historical apparatus, timing columns and `solved_chunks` are excluded
from physical-row equality; release timing fields are excluded from release
equality. Their raw logs remain intact. This apparatus does not evaluate
`physical_state_hash()` or every hidden native field; the existing two spill
physical-hash failures remain recorded separately.

These five native scenes include synthetic flat/uphill fronts. They are not
the unrecovered original owner ramp or shallow-angle saves, nor the original
1280×1024 owner canvas. The latter belongs to the separate ordinary Workbench
comparison. No vehicle gameplay or owner physical preference is inferred from
the ten native pairs.

## Timing remains a separate observation

These are each run's actual median native tick times in microseconds. They are
single local interleaved measurements during integration work, not a repeated
performance qualification or a claim of performance equivalence.

| Profile / fixture | Original median µs | Cumulative median µs |
| --- | ---: | ---: |
| Gameplay / flat surge | 2279 | 2121 |
| Gameplay / uphill surge | 2029 | 1923 |
| Gameplay / reservoir | 4317 | 4151 |
| Gameplay / falls | 5343 | 5207 |
| Gameplay / tank | 1490 | 1093 |
| Fast Lip / flat surge | 3675 | 3705 |
| Fast Lip / uphill surge | 3328 | 3241 |
| Fast Lip / reservoir | 8005 | 8161 |
| Fast Lip / falls | 7011 | 9421 |
| Fast Lip / tank | 2012 | 1441 |

In particular, the current Fast Lip falls run is slower here; that result is
preserved despite exact observed physical equality.

## Evidence and final-source reconciliation

`comparison.json` retains every paired observed row, release field, frame hash,
timing statistic and source-materialization hash. Its SHA-256 is
`3296fdfc9d9893b06c71d9347c5a8823a26b3207250b96e5371081b2e69c7770`.
The two `*-compilation-inputs.json` files record the compiler's actual project
and system header dependency closure. Build logs and the current build receipt
remain separate from runtime observations.

The complete local evidence archive `water-original-comparison-6f79c3dc.zip`
contains both exact source materializations and benchmark binaries, the strict
runner, twenty command/log/result sets and all 220 PPM frames. It is 4,348,497
bytes with SHA-256
`551f68f87a5f99ae4d912bc272be368ef333ba569f47844679e41253e8b19bd3`.
`evidence-archive.json` records that identity; it is not a hosted artifact ID or
the principal Windows evaluator.

First native/build freeze reconciliation **passes** at published source
`c97ba10d7621ddcd65f3cc085f2255fc451c9d9d`, tree
`df0a63f24a2fc77d304e3b055b9f3556bbf68580`. All 136 materialized source/build
files match that frozen Git source byte-for-byte, including all 75
compiler-emitted project inputs and both Make build inputs. There are zero
differences. `final-input-reconciliation.json`, SHA-256
`06405e0cd9adaf748901e7a0b332aa836ba2d093dcf269b48607fc67bb5ae857`, records
every frozen input hash and the tested executable/result identities. The
published commit's exact Git tree matches local freeze
`f8742373c41f3648f9867e41f2ca60f5511b59cc`. The final extension custody changes
did not change this native apparatus input closure.

This reconciles the ten-pair standalone native result to the frozen native
source; it does not replace GDExtension, Windows or vehicle execution. Any
later change to a compiled input requires rebuilding and repeating these same
bounded cases. Application-only changes with identical native inputs do not
require another native comparison.
