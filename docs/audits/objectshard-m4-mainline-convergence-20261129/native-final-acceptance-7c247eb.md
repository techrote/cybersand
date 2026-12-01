# Native acceptance and remaining limits: application 7c247eb

This checklist describes application `7c247eb927c474c33d4fb7fd9e16697e3b959f67`, tree `0ec5027547e506010ce4da909b4dcbeb4a87a594`. It is a source and evidence review, with no new application execution. The later runtime publisher and evidence-only observer commits do not change this application's native or Godot implementation.

## Ownership and integration acceptance

- [x] One existing native World remains the material authority. Attachment borrows that World; it does not paint or create a competing Lab World. World replacement retires the borrowed structural coordinator before the old World is destroyed. The reviewed replacement path prepares fallible resources before committing the ownership swap. [Adapter](https://github.com/techrote/cybersand/blob/7c247eb927c474c33d4fb7fd9e16697e3b959f67/godot/native_extension/cyber_native_cell_world.cpp), [native integration review](https://github.com/techrote/cybersand/blob/7c247eb927c474c33d4fb7fd9e16697e3b959f67/docs/audits/objectshard-m4-mainline-convergence-20261129/native-review.md).
- [x] Main's existing Rapier space owns physical actor and fragment motion. Native inventory, physics body identity, installed geometry and ordinary material publication remain separate authorities. An admitted M4 interval consumes actual Rapier segments and authenticated pose acknowledgements, then authorizes exactly one native semantic tick. Ordinary coupling-only feedback cannot replace the pinned final M4 sample. Actor semantic steps and structural substeps remain separately counted. [Operations contract](https://github.com/techrote/cybersand/blob/7c247eb927c474c33d4fb7fd9e16697e3b959f67/docs/operations/objectshard-mainline-convergence.md).
- [x] The pre-interval handoff gives the matching completed ordinary packet an offer opportunity before acquiring the next interval. It retains exact owner/readiness checks without requiring a changed render serial or successful upload. Early physical actor application remains material-free; structural pixels still need matching native publication and installed geometry. Equipment feedback remains separately authenticated. [Handoff analysis](https://github.com/techrote/cybersand/blob/7c247eb927c474c33d4fb7fd9e16697e3b959f67/docs/audits/objectshard-m4-mainline-convergence-20261129/pre-interval-publication-review.md).
- [x] Structural edits validate owner/session, generation, body, geometry, pose and material witnesses before mutation. Geometry capacity is checked before committing an edit. Sleeping fragments retain inventory and the same authenticated edit path. Diagnostic history and the presented-action latch do not authorize material mutation. [Coordinator](https://github.com/techrote/cybersand/blob/7c247eb927c474c33d4fb7fd9e16697e3b959f67/native/src/object_shard_coordinator.cpp), [storage](https://github.com/techrote/cybersand/blob/7c247eb927c474c33d4fb7fd9e16697e3b959f67/native/src/object_shard.cpp).

## Exact attached-Workbench limits

| Boundary | Current M4 admission |
| --- | --- |
| Structural bodies | At most 16 structural body slots; this is not the ordinary actor count. |
| Per-body storage | At most 16,384 bounding-box cells, including empty cells inside that box. |
| Total body storage | At most min(65,536, attached World area) admitted body bounding-box cells in total. |
| Per-body geometry | At most 512 rectangles in the native local shape cover. More complex geometry can be refused even below the area limit. |
| Owner-local edit batch | 1 through 4,096 requested targets; erase or ignite with a supported selection. A multi-owner gesture uses separate owner receipts. |
| Attachment domain | Each axis 64 through 1,024 cells; area at most 1,048,576 cells; wholly inside the existing healthy Workbench World after at least one completed native tick. |
| Mutable physics IDs | The reserved final 16 IDs start at 4,081. An existing actor occupying that range causes attachment refusal. |

These are the attached adapter's limits. The reusable Registry's larger hard ceilings of 64 shards, 65,536 cells per shard and 4,096 shapes do not enlarge this M4 policy. Sources: [adapter](https://github.com/techrote/cybersand/blob/7c247eb927c474c33d4fb7fd9e16697e3b959f67/godot/native_extension/cyber_native_cell_world.cpp), [storage contract](https://github.com/techrote/cybersand/blob/7c247eb927c474c33d4fb7fd9e16697e3b959f67/native/include/cybersand/object_shard.hpp), [coordinator contract](https://github.com/techrote/cybersand/blob/7c247eb927c474c33d4fb7fd9e16697e3b959f67/native/include/cybersand/object_shard_coordinator.hpp).

The structural allowlist is exactly **Wood, Wall, RedBrick, Concrete, GraniteBlock, IndustrialBrick, ReinforcedConcrete, SteelPlate, PaintedSteel, CorrugatedSteel, SteelGrating, CeramicTile, ChemicalGlass and DarkGlass**. Material appearance or a generic solid-state classification does not admit another material. Separate owned roles permit **Sand as cargo** and **Fire/Smoke as products**; these are not additional structural materials. Water is not an admitted owned-cell role. The mass policy assigns unit mass to structural and lodged Sand cells, and zero rigid mass to products. [Explicit allowlist and mass policy](https://github.com/techrote/cybersand/blob/7c247eb927c474c33d4fb7fd9e16697e3b959f67/native/include/cybersand/object_shard.hpp), [role validation](https://github.com/techrote/cybersand/blob/7c247eb927c474c33d4fb7fd9e16697e3b959f67/native/src/object_shard.cpp).

## Sanitizer acceptance and its precise boundary

- [x] The original current structural ASan/UBSan campaign passed 141,169 checks across six suites. Its structural LeakSanitizer setting was disabled; that original outcome remains unchanged.
- [x] A separate hosted supplement ran the exact seven retained current binaries from artifact `15326858341`, without rebuilding the application or native targets. With actual `detect_leaks=1`, the six structural suites completed **13,672 + 81,255 + 9,989 + 28,092 + 3,689 + 4,472 = 141,169 checks**, and the separate unfiltered World binary completed **192 cases**. All seven naturally exited 0; no timeout or cleanup signal occurred.
- [x] Separate real controls freed a 73-byte allocation and naturally exited 0, then deliberately leaked 73 bytes and naturally exited 23 with the required LeakSanitizer report. The source-bound observer checked the actual per-process ASan/UBSan loaded-library identities against these controls. Original 3,600-second per-case and 7,200-second aggregate budgets were retained.
- [x] A separately labelled process-double self-check exercises observer receipt finalization after timeout and failed TERM/KILL reaping. It supplies no native, compiler, real-signal or leak-detection coverage.
- [ ] Individual uploaded supplemental members have not been independently unpacked during the executor outage. A and C independently read the complete original provider log and exact terminal, source, counts and options. That is stronger than status alone, but does not equal a fresh archive-member audit.

The supplement is [run 46327180098](https://github.com/techrote/cybersand/actions/runs/46327180098), job `141548572470`; evidence artifact `15336233969` has advertised SHA-256 `91aed44f47c04913a5ab09e78935bd8c7c1ef24c7ddb57c6d68024f3aa11d922`. Its complete reviewed log is Git blob `cbbc3a98791c85805a06f96f6e64b0435b8ea25d`; exact terminal is `a829005f89e1fe8dd5a925eb1154e5f1fa1262d1`; the source-bound outcome is `df5c98c243c0bbeebdaac46b25b005762a9213df`. These are retained unreferenced review objects.

This covers those native test processes on the actual hosted Ubuntu environment. It does not establish leak freedom for every workload, Godot/Rapier process lifetime, Windows or GPU code. It does not explain or erase the earlier local LeakSanitizer fatal result, and the elapsed test durations are not performance benchmarks.

## Persistence, exclusions and remaining acceptance

- [x] RAMCACHE/Persistent Areas and live structural ownership mutually refuse unsupported combinations. Active Structures also refuse layered Strata admission, including direct layered-document loading.
- [x] Save/reopen reconstructs the authored structural start. It does not continue moving or sleeping fragment inventory, velocities, in-flight transactions or other live ownership state.
- [ ] A durable structural continuation codec and M5 debris demotion remain outside M4; M5 remains separately owned by [issue 795](https://github.com/techrote/cybersand/issues/795).
- [ ] The current fresh Windows execution and guarded publisher succeeded, but A has not yet independently admitted its original loaded-module JSON or eight retained material inventories. The subsequent supplemental receipt observer failed before admitting any scope; its diagnostic-only report retrieval is separate from application qualification. Current launcher CPU/WorkingSet values remain unadmitted.
- [ ] Hosted cadence, candidate-only Windows profiles and two-repetition matched Linux observations do not establish TITAN RTX performance, unrestricted throughput, fixed equal-awake-body costs or zero CPU while paused.
- [ ] Historical authentic failures remain retained; later successes do not establish their causes. Hosted acceptance does not authorize merge, ordinary default activation or physical owner acceptance. [Persistence and owner-evaluation contract](https://github.com/techrote/cybersand/blob/7c247eb927c474c33d4fb7fd9e16697e3b959f67/docs/operations/objectshard-mainline-convergence.md).

## Exact source binding

The narrow source read used these unchanged application blobs:

| Source | Git blob |
| --- | --- |
| Native adapter | `86d6f79b1bee1f242933e61a46ff4364e3c58591` |
| Storage header / implementation | `17e737997724edf9d2ff5c2ab8a77ff3afe6af1b` / `12de7c56a867a7a65e552dacc30ebd4669e9a6a1` |
| Coordinator header / implementation | `3a399ed4575bffc62c2067d7967e5b6748e16425` / `2be8c5f6d613ad1ad799e1588e1912152039c229` |
| Operations guide | `d853e86295e1f0239a5fe32884873285b127ef66` |
| Native historical integration review | `d5038d70a6c7172891ea0dcf26f8587acb1660bc` |
| Pre-interval handoff analysis | `60482d1fe28f6967cd7a0ef51a3116e76d5422dc` |

Historical source reviews substantiate design decisions, not reassignment of their older test results to 7c. Current successful test populations are separately identified above.
