# Exact palette-noise correction — 7 December 2026

**Experimental / Draft / HOLD. The unchanged original four-row sampling smoke
and complete 24-row byte-equality gate pass on physical TITAN RTX / ANGLE.
Startup, the 106 canonical rows, Main, portable and final-source qualification remain
separate and pending for this correction.**

Recoverable branch: `codex/admission-003-sampling-equality`, based on C
`acbd635b01db7312d4c7c497df409754c4bc9213`, tree
`b33b87d7b79389ff9284e5fe18f60985a066d9c5`. The tested shader is copied without
cleanup, SHA-256
`28d5947e26b2169465c9cc1472888b5496737b06cbe5a82140fba5b5f1eb1472`;
the selected ANGLE source is
`8705b08e77346fd2d14acaa88712cd5f8f8dc82beb3ee8dd7211a80696d30bf5`.
The execution source is an explicitly hashed palette overlay on exact C fixture
inputs, not execution of a later joined commit.

## Preserved defect and bounded diagnosis

The authenticated C presentation artifact, run 47715030983 / artifact 16015605810,
has ZIP SHA-256
`849389ae13f04c8b19557773eccf1e3c82c4f4ddf28843bc40d8ad80a28d54a7`.
Its 20 differing hosted pixels map to toxic-sludge ID 32, flair 39, cell (46,25).
The first/steady green difference is 1/2048; alpha and RGBA8 deltas are zero.
Exact equality remains mandatory.

Exact C also fails the unchanged four-row smoke on the physical TITAN RTX:
Water differs at 16 pixels, sludge at 20 pixels, with maximum RGB delta 1/2048.
These first/steady failures are retained. The hosted and physical failing
pixels differ; neither population erases the other.

| Source control | Original 4-row smoke | Original 24-row population |
|---|---|---|
| Exact C |2 exact, 2 failed rows |Not started after failed smoke |
| Restore original swirl callsites only |4 exact |21 exact, 3 failed rows |
| Restore original fBm only |2 exact, 2 failed rows |Not started after failed smoke |
| Restore original swirl; evaluate original three coordinates before the retained loop |4 exact |21 exact, 3 failed rows |
| Restore original fBm and swirl |4 exact |24 exact |

The three wider failures include settled and extrapolated rows, affecting
Fire 6, Oil 16, rusted metal 29 and sludge 32. Their maximum RGB delta is 1/4096,
with alpha/RGBA8 deltas zero. Smoke success alone did not qualify either partial
control. All negative trials, raw float images and original logs are preserved.

These controlled results support withdrawing both procedural-call transforms.
They do not identify a specific compiler instruction, contraction or driver
rounding rule. No tolerance, fixture, population, watchdog or effect is changed.

## Resulting implementation and bounds

`godot/shaders/material_palette.gdshader` restores the original three explicit
`value_noise` samples with the original coordinate expressions, weights and
left-associated expression, plus the original eight legacy `swirl_field`
callsites. The now-unused octave varying/vertex assignment was already absent
from the executed passing source. Shared building-cell evaluation remains.

The effective native-OpenGL source tokens match C. ANGLE retains one full
material evaluator and its bounded previous-side fallback. Full-history RGB/alpha transport,
custom flair routing, F4 emission source, native authority, immutable ownership,
Godot/Rapier and the 32,768 rectangle cap are unaffected.

All 31 original compile-bound assertions remain unchanged. Of the three later
loop-specific checks, the no-mutable-uniform guard remains; the two obsolete
loop/vertex guards are replaced by explicit three-sample and exact original
coordinate/weight/expression guards. No dead loop is retained to satisfy a
source check. The original scientific pixel tests and validators are unchanged.
The actual changed source guard passes all 34 assertions in an isolated
headless Godot execution after fresh import, with the tested shader hash
unchanged and all staged source/executable hashes matching afterward. This is
source/selector evidence, separate from graphical acceptance.

## Actual-engine evidence

Godot 4.7 `stable.official.5b4e0cb0f`, Windows 11, physical NVIDIA TITAN RTX,
ANGLE/D3D11 driver 32.0.15.8180. Pinned GUI/console SHA-256 values are
`b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8` /
`d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c`.
The isolated component project uses no native extension; no native-runtime or
complete-application acceptance is inferred.

Passing smoke: natural exit 0, 122.381 seconds under 180 seconds; all 4 rows exact
in first/steady images. Passing full: natural exit 0, 13.244 seconds under the
original 1,200 seconds; all 24 rows exact, including transitions, extrapolation,
same identity, non-temporal and live-program cases. Both original independent
`sampling_complete` validators return true; all adverse controls differ as
required. All seven source/fixture inputs and both executable hashes match
after the processes terminate.

Both processes use the same fresh isolated project/profile in the original
smoke-then-full order. Shader caches may be reused between those processes;
owner-wide settings/caches are unchanged and driver-cache coldness is unknown.
Draw/sync intervals include CPU submission and forced synchronization from the
original correctness harness; they are neither natural FPS nor GPU-only costs.
No startup performance benefit is inferred from these timings.

## Reproduction and documentation map

External evidence root: `C:/cybersand-admission-003/evidence/sampling-equality`.
`COMPLETED-CONTROL-LEDGER.json` retains populations and shader/log hashes;
`C-original-fbm-and-swirl-owner/receipt.json` retains exact commands, source
overlay identity, profiles, watchdogs, original validation and post-run custody.
`SAMPLING-EQUALITY-INVESTIGATION.md` and raw captures preserve failures.

Reproduction uses the retained external `run_sampling.py` with
`--overlay attribution-shaders/C-original-fbm-and-swirl.gdshader
--smoke-then-full`. It imports exact C sampling inputs, selects actual
`opengl3_angle`, uses original sampling fixture/validator and requires successful
smoke before starting the full population. The runner source is copied into
each new execution directory and hashed in its receipt.

The canonical material-appearance page and this audit index route the corrected
Current/Experimental claim. Historical compile-graph evidence is preserved.
Native interfaces, ownership, scientific laws, capacities, dependency pins,
controls and execution order are unchanged; their canonical contracts and ADRs
require no semantic update. Mainline admission and owner acceptance remain
unestablished. The joined source must refresh original pixel/startup/full and
portable qualification after source identity is frozen.

Checkpoint metadata checks pass on the recorded C plus working-delta snapshot:
documentation, retained-M11 integrity, repository checks in default pointer-aware
mode, and lexical retrieval (31/33 canonical hits at k5, 19/33 at rank1,
MRR0.7348). The changed canonical section was also reviewed for its Experimental
status, actual platform and remaining startup gates. Historical M11 integrity
and metadata checks do not establish new-commit application/runtime provenance.
The final joined source requires fresh source-sensitive qualification.
