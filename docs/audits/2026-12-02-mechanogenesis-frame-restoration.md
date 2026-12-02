---
title: Mechanogenesis asynchronous reconstruction qualification
status: Current
document-kind: audit
scope: Historical Linux continuation witness; hosted native bytes with an explicitly identified local GDScript correction
last-reviewed: 2026-12-02
related-documents: [../operations/pixeltanks-runtime-comparison.md, ../operations/pixeltanks-evaluation.md]
---

# Mechanogenesis asynchronous reconstruction qualification

On 2 December 2026, the ordinary PixelTanks file save/reopen path failed across
real scene-tree frame boundaries even though its synchronous continuation
specimens passed. This record retains the failure and the correction witness.
It qualifies semantic continuation for the observed Linux inputs; it does not
claim opaque solver continuation, final Windows qualification or physical owner
acceptance.

## Failure and correction

A physically driven Scout saved away from its constructor depot. Reopening
returned success and its immediate Rapier pose matched the save. The first actual
`process_frame` then replaced the restored backend pose with the constructor
scene-node pose, without a native, Rapier or coupled semantic turn. Synchronous
checks had not allowed this delayed scene publication to occur.

The principal integration correction copies every validated reconstructed body
pose to its corresponding scene node before adoption and flushes that transform.
It preserves semantic linear/angular motion while publishing the scene and
backend state. The first correction exposed a second defect: newly constructed
equipment could retain a sleeping flag alongside restored nonzero motion;
applying that flag erased the motion. The final correction reconstructs such
moving bodies awake. Stationary bodies retain their reconstructed sleep state.
The save format does not claim to preserve Rapier's previous sleep cache.

The focused fixture is
`godot/tests/pixeltanks/test_mechanogenesis_frame_restore.gd`. Its assertions did
not change between the production-native negative and corrected runs. It uses
ordinary file persistence and actual finite driving, supports and powered
excavation. It does not inject transforms, impulses or clock progress.

## Observed cases

| Case | Actual state before save | Continued state checked |
| --- | --- | --- |
| Moving fleet | Scout with two mass units of authored ballast, distant two-section Centipede with 1.5 mass units, independent crate; 480 coupled turns | Four physical bodies, assembly IDs/generations, pose, motion, mass, scene/backend agreement, material custody and soil companion |
| Loaded excavator | Actual articulated excavator with deployed physical supports; 390 coupled turns and 63 native Sand cells captured by its powered bucket | Six physical bodies, exact bucket custody, soil companion, support-body motion and lifecycle |

Each case observes a fresh `process_frame`, `physics_frame` and following
`process_frame` after reopening. All three owner clocks must remain unchanged,
the native cargo dictionary and soil companion bytes must remain exact, and each
reconstructed body must retain its semantic state. Each case then completes one
actual coupled turn near its restored pose. Every old body and each reconstructed
body must retire. The combined fixture performs **872 native ticks, 872 direct
Rapier steps and 872 coupled semantic turns**; its observer frames perform zero.
The new bridge starts its completed-step counter at zero after reconstruction,
while native and semantic clocks retain the saved tick.

| Retained run | Native build | Checks | Failures | Meaning |
| --- | --- | ---: | ---: | --- |
| `beta-frame-restore-negative` | Local GCC 14 diagnostic | 424 | 72 | Original delayed scene overwrite reproduced |
| `beta-frame-restore-corrected` | Local GCC 14 diagnostic | 424 | 10 | Pose publication corrected; equipment motion erased by reconstructed sleep flags |
| `beta-frame-restore-production-negative` | Hosted GCC 13 candidate | 424 | 72 | Original failure independently reproduced with production native bytes |
| `beta-frame-restore-production-corrected` | Same hosted candidate | 424 | 0 | Pose, motion, custody, clocks and lifecycle all passed |

Every run completed both cases and all 872 turns. The failed runs remain negative
receipts, not passes inferred from process completion. The first two fixture
identities differ only in the subsequent addition of available Windows runtime
file hashes to the receipt; they make no Windows execution claim.

## Exact source and runtime identities

The isolated project began at `dbab9d28149bdae0aa6c2eb4fb844592c53ff97a`.
The corrected run changed only `pixeltanks_runtime.gd` by copying the principal
integration file. That file included the reconstruction correction and its
then-current metrics-report deduplication. The latter is not treated as a
separate physical correction. All other product source was unchanged.

| Input | SHA-256 or exact revision |
| --- | --- |
| Original runtime GDScript | `2d4b73cf24c7e296e7eef149273412a44058142f5b79980a5c8e18846d3d3038` |
| Intermediate corrected runtime GDScript | `8f80cceb1706d80137c6683eea5b11a9149e7dd2b06022b215440c70721a8fcc` |
| Final corrected runtime GDScript | `057bf0bdf99f6b119cbc03bafedfe68b7dff3549dd8f9766b5da07d54d2f6e62` |
| Unchanged production-native before/after fixture | `149848d7f332f0fa2c154dc59acca006b214aea1a7a08a47de6652f8cb911bb1` |
| Earlier diagnostic fixture | `1986821f9fa9cf6af4c5393c563f01b963c06831e643507ed836c5089ee56bbf` |
| Hosted native build source | `de91b6a1fcf1630e8168ed3e2f3a05414c1018bd` |
| Hosted Linux native runtime | `b0f1f62a1046dd5d734cdfda0adcea133d5f2e564f491b4b25cfca4521a3c304` |
| Shared repaired Rapier runtime | `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a` |
| Godot `4.7.stable.official.5b4e0cb0f` executable | `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75` |
| Production negative JSON receipt | `c59bb4a79f25fe63e4cd95e46a0d820e527f27a551d6f9f8ba06bec73ddf6ecd` |
| Production corrected JSON receipt | `e3128ce332bcfccfdae46c90442ce5b445532b120356a18146dde22b45270c63` |

The hosted native artifact is `15564747508`; its downloaded ZIP SHA-256 is
`6273bd1efdfbfdbfba7df086d9fd0efc444e9c38821b0575cd61cd56edf41fe8`.
All 136 compiled native input hashes were independently matched against the
isolated project. The receipt's earlier native producer commit remains distinct
from the later runtime GDScript identity. This does not reuse earlier application
qualification or claim that the binary was compiled from the later commit.

## Reproduction and remaining gates

Run the fixture against the frozen project with its matching native runtime and
the pinned Godot executable. Use a fresh isolated application profile:

```sh
XDG_DATA_HOME=/path/to/new-profile \
CYBERSAND_MECHANOGENESIS_FRAME_RESTORE_REPORT=/path/to/new-receipt.json \
/path/to/pinned/Godot --headless --path /path/to/project/godot \
  --script res://tests/pixeltanks/test_mechanogenesis_frame_restore.gd
```

The completion marker is `MECHANOGENESIS_FRAME_RESTORE`; retain its JSON, process
exit status and complete raw log. The optional receipt file adds one checked
file-open assertion. The original fixture recorded 424 checks when supplied and
423 otherwise; the retirement-strengthened fixture below records 538 or 537. The
fixture hashes its source, relevant product files and available runtime files.
A hash recorded for an unused platform is provenance only, not its execution.

The current comparison guide links this continuation gate because a matched
performance receipt cannot establish ordinary save/reopen correctness. Final
source-bound Linux/Windows qualification and the extracted portable evaluator
must consume the integrated runtime correction and fixture. Physical owner
acceptance remains outstanding.

Focused source diff validation passed. Documentation validation found no new local
link or corpus errors and retained six missing companion-workspace fact sources;
the overall documentation gate is therefore not represented as green.


## Windows campaign 3 exit failure and stronger retirement observation

Hosted campaign `46802688807`, source
`ba30caa8ef3dabe0792f20afed63d0058f63e6b2`, completed all 423 original
assertions and all 872 physical turns, printed the receipt, then exited with
Windows access violation `3221225477` (`0xC0000005`). This is a failed execution,
not a Windows continuation pass. The qualification gate correctly refused the
portable package. The log contains no exception stack after the receipt.
The retained raw log SHA-256 is
`029cbf7451902e0c9bcbd7e70fd9b2997f8c3e31c34749db70d20b727143d0c5`.

The original fixture proved body invalidation and an empty scene-owner set, but
had no explicit post-retirement physics boundary. The strengthened fixture keeps
all existing assertions and also records every runtime descendant, including
joint and viewport nodes, and the identities of the native World, terrain
adapter, bridge and World2D resources. It requires their immediate invalidation
on close/free, crosses an actual physics frame and process frame with no runtime
remaining, checks that the same identities remain absent, and requires zero
active physics objects. It uses no timed sleep and performs no extra semantic
step. Engine natural exit remains a separate required qualification result.

On the pinned Linux engine and unchanged hosted native bytes, this fixture
completed 537 checks, zero failures, 872 turns and exited zero. Its moving-fleet
and loaded-excavator cases retired 21 and 27 scene nodes, respectively, plus all
four resource-owner identities in each case; both observed zero active physics
objects after the boundary. The fixture SHA-256 is
`2abcf349d73404211378d5846739e26f9f720fb94d57ce291497d9bb2f8aca43`;
the repeated Linux raw log SHA-256 is
`7e4e8af3421ed3e2758820f713303bd68903af6ca47f4afe3d784027f8eab389`.
These observations strengthen lifecycle coverage. They do not establish the
cause or correction of the Windows access violation. That result remains open
until the exact successor fixture runs and exits normally on hosted Windows.
No runtime/backend change was made based solely on the shutdown hypothesis.
