# Current-draw vapour history and palette-cache order

**Mission:** CUMULATIVE-FOUNDATION-PERFORMANCE-CLOSURE-002  
**Disposition:** Draft/HOLD

The initial palette-cache integration created its SubViewport before Main's
production vapour-history targets. This introduced a real dynamic presentation
regression that static ImageTexture comparisons did not exercise. The cache
could sample the selected history target before its current UPDATE_ONCE draw,
while the final direct palette saw the updated history.

Pinned Godot 4.7's
[viewport ordering implementation](https://github.com/godotengine/godot/blob/4.7-stable/servers/rendering/renderer_viewport.cpp)
sorts children before parents and retains sibling activation order. It does not
infer a new dependency graph from the palette's sampler uniforms. Main now
creates the palette cache immediately after `setup_glow_pipeline()`, which also
creates both vapour targets, and before the first shader-parameter update. The
source targets, palette cache and final root canvas therefore execute in their
dependency order. No simulation, publication cadence or history law changes.

## Actual-engine reproduction and correction

`probe_foundation_viewport_history.gd` uses the unchanged production vapour
shader, alternating real HDR UPDATE_ONCE targets, current/previous world images,
moving Steam and Smoke, disappearance, decay and changing snapshot blends. It
compares the first actual drawn frame against the direct palette. A second cache
created in the former order remains a deliberately adverse control. Readback
freezes that first frame before transporting its raw float components; warming
additional frames cannot hide the defect.

The local pinned Godot 4.7 llvmpipe smoke passed 3 cases. The full population passed
12 cases with 11 changing transitions. The former order exceeded the existing
pixel bounds in 11/12 cases, reaching 113 RGBA8 codes. The corrected order remained
within one code, maximum relative RGB error 0.00146484375 and exact alpha. These
are correctness results under possible CPU contention, not performance results.

| Retained input or receipt | SHA-256 |
| --- | --- |
| Corrected Main source | `6817408786b352a39a0350f92e135d7b1bd5fe13df675abc970d0e6552513cc7` |
| P4 palette source | `03a49d5316f232281b479da516aba544826e03e5cc2d5f8176229984e6f7500f` |
| Unchanged production vapour source | `a823c6d8b0561c769006e8bd0aa873725d5e919abeeddedff5f1c8ee54314aa3` |
| Full local 12-case log | `0a54b66020d17b83fef394df0489a229e8c912f7a0e3ea746e88cbef1a1f4fd5` |

The Windows apparatus runs the same 3-case smoke before all 12 cases, checks
exact staged source hashes, actual frame counters, unchanged error bounds,
dynamic output and adverse-control sensitivity. Both actual local receipts were
accepted by its validator; eight deliberately truncated, stale-frame,
missing-control and synthetic-counter mutations were rejected. Whole-application
startup and the original full cumulative campaign remain independent gates.

## Original scrolling diagnostic

P3Q full-campaign Linux shard19 failed its original comparative-pacing source
rewrite after the palette coordinate block gained the cache writer branch. Its
earlier framebuffer predicates had already executed. The correction updates only
the exact current-block matcher and its outer-scope assignments. The legacy
coordinate formula, all other test functions, pixel predicates and tolerances
are unchanged; exactly-one replacement guards remain in force. The corrected
original test passed339 assertions and31 captures on local pinned Godot4.7 with
the fresh P3 input-equivalent native runtime. No timing claim is made from that
contended correctness execution, and the historical failed job remains failed.
