# Cumulative native compatibility — auxiliary composition

Historical engineering evidence for the 3 December 2026 admission mission.
This composition is not selected into the principal Material Renaissance evaluator.

## Source custody

The retained auxiliary merge `0900f6088d95d213681f99d895604fb66e18e87b`
combines material source `6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b` and native
foundation `20f7486413eae49c62dc81b59a6f006b1daac6d9`. The latest published
native checkpoint is `ac0c0da661f56ed017243e214742b74e287bd3d5` in Draft #878.
Direct Git tree comparison found no changes between those native checkpoints in
`native/include`, `native/src` or `godot/native_extension`. Their only changed
native file is `native/tests/test_pressure_setup_capacity.cpp`, moving existing
World fixtures onto heap ownership for the Windows main-thread stack limit.

New auxiliary commit `b2ef00fe3edc56726d612bb6f924bdc10927ad40`, tree
`29661c3811034382214946d9661498c40d98c562`, retains ordered parents
`0900f6088d95d213681f99d895604fb66e18e87b` and
`ac0c0da661f56ed017243e214742b74e287bd3d5`. Its tree is the earlier material
composition with exactly that test-file update. Non-native files remain unchanged.
The separate branch is `compatibility/material-native-admission-closure-003`.
The remote branch already contained this exact merge object; its tree and both
ordered parents were authenticated before any additional publication.

## Restored capacity coverage

Independent comparison of the complete test-file replacement found a coverage
gap in `b2ef00fe`: although its existing 83 capacity assertions passed, it had
lost the two material-composition assertions that reject pressure domains
`8192×1088` and `8192×8192`. Those assertions were present in `0900f608`; replacing
the file with the latest foundation fixture had removed them along with the
intended heap-ownership update. The production capacity guard was unchanged.

The exact original assertion loop is now restored, with all upstream heap-owned
World fixtures retained. The only changed file is
`native/tests/test_pressure_setup_capacity.cpp`.

| Identity | Exact value |
| --- | --- |
| Locally executed corrective source | `8bb3277b448bc67047dc078bbb8f4ba8f81c0218` |
| Published corrective source | [`7c998af0472c33bc70ae8823d8d1a30dfcddcd32`](https://github.com/techrote/cybersand/commit/7c998af0472c33bc70ae8823d8d1a30dfcddcd32) |
| Identical complete tree | `7a7a5b29d2ad98682170406e670b60e37fb0fb09` |
| Sole normal parent | `b2ef00fe3edc56726d612bb6f924bdc10927ad40` |

The changed capacity executable was rebuilt with the original configuration and
four byte-verified, unchanged core objects. Its single actual execution completed
with **85 assertions and zero failures**, under the unchanged 600-second build
and process watchdogs. The published commit is an API-authored alias of the
executed tree, not a separate execution. Native production inputs, extension
inputs and the principal `5818657` source remain unchanged. The
[corrective receipt and raw custody](native-compatibility/capacity-coverage-correction/README.md)
retain the original 83-assertion gap, exact source map, compiler, logs, binary and
all native input hashes. No other native population was rerun for this test-only
change.

## Actual focused execution

On Intel Xeon Platinum 8573C/Linux with GCC 14 and CPU affinity 3–4, all four core
translation units compiled and all eight retained tests linked and completed
naturally within their original 600-second functional watchdogs:

| Executable | Result |
| --- | --- |
| `test_material_convergence_prepared` | Passed |
| `test_botanical_cache_mutations` | Passed |
| `test_botanical_cache_residency` | Passed |
| `test_epoch_clear_certificate` | Passed |
| `test_epoch_wrap` | Passed |
| `test_physical_hash_oracle` | Passed |
| `test_wave_mask_extremes` | Passed |
| `test_persistent_worker_pool` | Passed |

The retained epoch, activity, botanical no-op, resting metadata, physical-hash and
resident-order verification macros were enabled. The pool test remained standalone
because its test hooks change header layout. The receipt records all native
include/source/test hashes, compiler, commands, logs, binaries, commit and tree.
The additional changed capacity fixture has a separate execution receipt.
This does not establish Windows execution, performance, application qualification,
Wave spill-timeout closure or runtime publication.

A separate actual quick botanical comparison at `b2ef00fe` against final material
source `58186571629d0eba0cd9616b14b04b60921c77a5` completed 32 processes: sixteen
source and sixteen worker comparisons, 864 literal pairs and 2,688 trace pairs.
All processes returned zero and all recorded work matched. Its original report
SHA-256 is `df0a1f28c628a91f414cb013f879c94f1db5edffe541041e232b0ec12e058a0c`.
The [independently retained witness](https://github.com/techrote/cybersand/blob/31dcf7ed70655d05f45af8f4aaa7e0c9a644a558/docs/audits/material-renaissance-admission-closure-003/science/native-auxiliary/independent-review.json)
includes all 1,219 raw members. This is normal Linux/GCC 14.2 quick exactness,
executed with CPU affinity 0–2. It remains attributed to `b2ef00fe`; it is not
relabeled as a new execution of the later test-only corrective commit. The
complete exactness matrix, sanitizer, Windows, performance, runtime publication
and cumulative application admission remain separate requirements.

## Shared integration requirements

Retain literal epoch authority, mutation invalidation before later native work,
same-job mutation vetoes, earliest-deadline retirement, Capture/Restore and resident
ordering. A final cumulative candidate needs its own complete exactness, worker,
sanitizer, application and performance populations.

Material authority remains native World, with one separate mechanical stepping
owner. Mask changes, material transactions, support removal, prepared replacement
and bulk installation must invalidate the same botanical dependencies. Packed
certificate writes require established worker ownership. Repeated Rapier mask
clear/rebuild operations can wake resting botanical work; standalone rest ratios
cannot be transferred to a busy mechanical world.

The ObjectShard shared deadline-function conflict requires explicit reconciliation:
Acid waiting on masked targets and material MoltenGlass/countdown deadlines must
both survive. Importing either whole donor function loses the other's rule.
ObjectShard topology journals cannot replace botanical invalidation; nutrient and
temperature changes matter without coarse geometry changes. Its structural
allowlist does not authorize moving living botanical tissue as coherent bodies.
No Rapier or ObjectShard feature implementation is imported here.

Preserve all 198 catalogue slots, reserved ID 10 and the source-bound material
picker. Worker comparisons use deterministic authored starting geometry. Save
Setup/Reopen reconstructs authored starting state and supported recorded edits,
not exact live mature-World or Wave continuation. The compact evaluator preserves
the predecessor's unmaterialized optional Reciprocal generator pointer; see its
owner guide for the separate limitation.

The certificate representation, eight-byte cells and allocation fallback remain
requirements for later WASM work. Linux native execution does not qualify browser
compatibility. Optional NetGraph research remains outside scope. For the cumulative
mergedown rehearsal, retain the independently identified native-only composition,
reconcile the shared deadline function, then qualify the actual cumulative source.

## Current programme seams and actionable merge requirements

The read-only [related programme snapshot](native-compatibility/related-programmes.json)
records the current heads, including the newer Rapier admission publication
`44a31859e10d270505d17a78d099d6088328581c`. Its implementation parent is
`8f1ffb77d05aeddfd006a948cf1e08eeafdc1e2d`. Relative to the earlier Rapier
publication `f041acc599ef20703e899c8d0a70b0dff75dde1b`, its new native changes
are in six extension/bridge/prepared-World files, rather than `native/src` or
`native/include`. They remain outside this material candidate. A successful
runtime publication is not a statement that all programme admission requirements
have passed.

| Integration seam | Required treatment in the cumulative rehearsal |
| --- | --- |
| `World::schedule_pending_reaction_wake` | Combine ObjectShard's `is_acid`/`acid_pending` branch with the material `is_molten_glass`/`molten_heat` branch. Preserve visible-neighbour authority, mutable-shard-mask eligibility, the two-tick Acid lane, the original four-tick MoltenGlass countdown lane, and the earliest coalesced deadline. Preserve Hot-180 rest and exclude Spark/stored temperature from MoltenGlass heat eligibility. Do not replace the whole function with either donor. |
| Prepared replacement and retirement | Retain the latest bridge ownership/retirement fixes together with the #878 prepared payload capture. Re-run native installation, restoration, source identity, support removal, mask changes and botanical wake witnesses on the actual union. |
| Mechanical progression | Preserve one production stepping owner. The #865 segmented-interval and changing-RID observations are not interchangeable with a fixed-roster, single-step production receipt. Native material and certificate invalidation must occur at the authoritative mutation boundary. |
| Workbench material lab | #880 still carries the earlier compile-only powder-132 wording and boundary; this material source uses the compile-only sentinel 198. Preserve the material branch's lab/catalogue/compiler changes while adopting Workbench interaction fixes. That sentinel is a definition-test route, not an added or activated production identity. The production catalogue remains IDs 0–197 with ID 10 reserved. |
| Workbench settings and reopening | Preserve #879's owned navigation/request lifecycle and next-launch worker preferences. Keep the material source's generated landscapes, deterministic authored geometry and current picker/capability contracts. Save Setup/Reopen remains authored-start reconstruction plus supported recorded edits. |
| Web picker | Retain #875's exact ordered source-header identity check and native-input digest binding. Never accept the older 131-entry selectable list against the expanded 197-entry source. |

Five unchanged Node test cases from Web scout
`ddceec3955bbb06f8c70e983e6608e1780d4a7c0` were actually executed against the
final `581865` material header. All passed, including the source digest and
malformed/truncated/reordered/reserved-identity refusals. The source header blob
is `4e008599ca597b8fe4ee2fe093ab54007d09169f`. The exact input identities,
Node version and original output are retained in
[web-picker-controls](native-compatibility/web-picker-controls/receipt.json).
These are qualification-apparatus controls using generated option fixtures;
they do not observe a browser picker or establish cumulative WASM execution.

The original `b2ef00fe` capacity-fixture supplement completed 83 assertions.
The later test-only correction `7c998af0472c33bc70ae8823d8d1a30dfcddcd32`, described
above, restores the two lost oversized-domain refusal assertions; its exact
locally executed tree completed 85 assertions. Both results remain scoped to
their actual sources as additional local Linux witnesses. Neither replaces the
pending full cumulative Windows/application/performance programme.
