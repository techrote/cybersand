---
title: ObjectShard M4 accepted-main native integration review
status: Historical record
document-kind: audit
scope: Native conflict resolution, local resulting-source execution and explicitly limited comparison evidence
canonical-for: []
last-reviewed: 2026-11-29
related-documents: [../../research/objectshard-m4-workbench.md, ../objectshard-m4-live-edit-20261128/integration-handover.md, ../pubpres-mainline-convergence-20261128/objectshard-integration-handover.md]
---

# ObjectShard M4 accepted-main native integration review

## Frozen parents and native resolution

The dedicated integration joins accepted main
`ac17b84c269614e161a387eca255b3d8d199de12` with the refreshed M4 branch head
`ccdfbfbe2ba12da2cdb6487efbf74bb3df303b0b`. Both original branches and their
evidence remain intact. The earlier M4 unchanged-native-input reuse proof does
not apply to this union: accepted PUBPRES changed native World, Wave and pool
inputs. The combined runtime requires a new build and qualification.

The sole textual native conflict was the diagnostic-reset commit boundary in
`godot/native_extension/cyber_native_cell_world.cpp`. The resolution first
allocates any missing render exchange and prepares all replacement resources,
then retires the ObjectShard coordinator while its borrowed World is still
alive, then swaps the admitted World and exchange. A preparation exception
therefore preserves the old native owner; the no-throw retirement precedes its
replacement. Both parent protections remain present.

Semantic review of the clean native merges retained:

- PUBPRES task-completion selection and diagnostics, the production pool, and
  exact occupied-mask/derived-Empty Wave paths.
- M4 material lifecycle, mutation journal, atomic composed occupancy, exclusive
  coordinator ownership, exact quantity accounting, acknowledged geometry,
  fragmentation/capacity refusal and stale/foreign witness rejection.
- The existing **16 structural bodies**, 16,384-cell per-body area, 65,536-cell
  total storage ceiling and 512-shape limit. Mutable IDs begin at 4081, above
  ordinary actor IDs; no accepted actor budget was reduced.
- Destruction of the borrowed coordinator before demo, diagnostic, prepared or
  imported World replacement. Native destruction order also retires the
  coordinator before World.
- The two-way persistent-area admission boundary: active residency refuses
  attachment; continuation/residency transfer refuses an attached coordinator.
  Retained-cell preparation and commit still refuse detached inventory. No live
  structural save/restore support is inferred from ordinary authored saves.

No native physical law, debris demotion or broad performance policy was added.

## New compound native regression

`m4_mainline_wave_pool_and_structural_edits_share_one_owner` runs two real
four-worker, phased, Wave Worlds through 48 corresponding native turns, one
under each PUBPRES pool-completion policy. Both attach the actual coordinator,
promote an authored 64-cell body, compose ordinary actor IDs 1 and 64 alongside
the structural mask, retain native Water, move and sleep the body, and execute
two acknowledged eight-cell cuts. A stale pre-motion/pre-cut witness is then
refused without changing retained inventory.

Each corresponding turn requires equal complete physical/state/content hashes,
quantity ledgers and structural payloads. The test requires real actor contact,
actual task-dispatch counters, one completed native tick per admitted turn,
rejection of duplicate completion, conserved Water quantity, exact Wood debit
and complete material accounting. Actual Rapier wake, rendered visibility and
desktop input remain separate integration tests.

## Local execution checkpoint

The unmodified predecessor coordinator suite, extracted with `git archive`
from `ccdfbfbe`, passed **7,100 checks**. The combined-source coordinator suite
passed **9,989 checks**, including **2,889 new compound checks**, zero failures.
Both used GCC 14.2.0, `-O1 -g -pthread -Wall -Wextra -Wpedantic -Werror`, two
compiler jobs and 600-second per-build/per-executable watchdogs.

The full combined ASan/UBSan campaign subsequently passed **141,169 checks
across all six ObjectShard suites and 192 unchanged World test cases**, with
zero failures and no timeouts. The World executable completed in 330.058 seconds;
the whole build/run campaign took 494.830 seconds. All relevant objects were
compiled with `CYBERSAND_WAVE_VERIFY_EMPTY_DERIVED`, so the accepted-main
derived-Empty assertions really executed. The retained driver explicitly sets
`detect_leaks=0`: this establishes address/undefined-behavior sanitizer results,
not LeakSanitizer qualification.

Three unchanged accepted-main fixtures additionally ran against those same
frozen native production objects under ASan/UBSan: the persistent-worker
lifetime fixture passed 509 checks, the five-law task-completion World fixture
passed 124,055 checks, and the empty-derived lifecycle fixture passed with one
and four workers and identical complete checkpoints. Supplemental fixture
sources were copied alongside the frozen snapshot after the original capture;
their separate custody record identifies them and the linked object hashes.
No original captured input was overwritten or reattributed to these fixtures.

The native driver froze all inputs before compiling. Input digests are:

- Predecessor coordinator: `f335d6ce35d5e7193b8fee4a9dbfb6df95330399e2e332dfeef3893300c5dcc4`.
- Combined coordinator: `455ca176f016080a1b5456d3d9543bd57023caacfa6568ac12e298895aee6322`.
- Full combined ASan/UBSan capture: `436382db87664c489489390c5cd84af95286c0f2fc234623094a1afffa347cc8`.

The full sanitizer summary SHA-256 is
`5d9c2e7fafd3a6d7a1bc55606acea1cab9e4fb65df60adfc34c4e27fa7bae50d`;
the supplemental custody record SHA-256 is
`5fcadb7e77fd5406ff11bd0b69cbb36efb7748b5ad40da1444fa81dcadd0e3e8`.
The new coordinator fixture source SHA-256 is
`efff0968552b35d9597e60b5ba64bcc2c24d036915c5fe059e41ce0b698387af`.
The resolved native adapter source SHA-256 is
`480f667b9e791338270de932c89257c12b2323f047ba3944ed20994a9437b22b`.

The combined source inputs were captured while the merge was uncommitted; the
driver's Git HEAD field consequently names the accepted-main parent. These
local results bind the recorded source-input digests, not that parent's tree.
Final hosted exact-application qualification remains independently required.

The diagnostic Linux extension also compiled successfully from the merged
production source with pinned godot-cpp
`101ae38034304346a46ea9ea84ae156d3e860496`. Its SHA-256 is
`afe17109ece8bbefec857946663bda349b347a32a9d31684d2f4dcff5a27f55a`.
The build used GCC 14.2.0 and GNU ld 2.44 under the documented local drift
override; it is **not** the pinned release runtime. Existing narrowing warnings
in prepared-liquid construction were retained, not concealed. The exact local
Godot executable reports `4.7.stable.official.5b4e0cb0f` and SHA-256
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`.

The Workbench specialist executed the actual extension reset regression with
that diagnostic runtime: 77 checks passed, proving refused replacement preserves
native material/hash/tick and borrowed ownership; admitted replacement retires
the old coordinator, publishes actual RG8 material through the PUBPRES exchange,
and rejects the stale identity after a fresh coordinator attaches. The first
fixture run had three real failures because it tried to attach a fresh World
before the required baseline tick. Its original 76-check log is retained;
the fixture was corrected to execute that genuine tick, without relaxing the
production admission rule. The unchanged accepted-main initialization/reset
probe also passed 222 checks, covering allocation of a previously missing render
exchange and actual post-recovery material publication.

## Independent integration boundary review

The resulting worker captures the final immutable actor sample while the M4
motion lease is still held, then prepares that sample once. A real completed
interval requires one native tick, including an already admitted interval when
Pause arrives. PUBPRES interstitial coupling-only turns remain available for
ordinary Workbench operation but cannot discharge an M4 interval. The worker
clears its required-tick state only after an actual successful native tick.

Main's physical actor receipt is bound to the actor session, shared Rapier
bridge, World generation, structural runtime lifetime, completed interval count
and observed solver-step delta. It can present the last completed actor frame
during an incomplete structural interval. The separate M4 material upload still
requires matching native revision, installed geometry and completed native
interval before publishing material and acknowledging patches. Inspection found
no path that substitutes an early physical completion for material coherence.
This review complements, rather than replaces, actual host/runtime regressions.

The scoped M/P/C runtime workflow builds each frozen source with that source's
own native shell script, records the complete native inputs and pinned bindings,
and replays matching compiler/dependency custody. Its four-path publisher retains
the exact source lease and target-OS execution gates. The convergence adapter
also adds the reused build driver, dependency/process helpers and three-role
verifier to the production build ledger, preserving their upstream custody in
the final native manifests.

## Native batching comparison limits

The original benchmark remained unchanged and emitted 15 matched samples per
cohort. Every single-edit/batched pair retained equal payload and geometry.
For the 797-cell radius-16 cut, the three-sample median was 312.360 ms per-cell
versus 0.679 ms batched in the predecessor and 309.322 ms versus 0.601 ms in the
combined source. The parent reconstruction counts remain 797 versus one.

These short local observations ran with other compilation activity present.
They establish reproducible workload/output identity and retained batching
behavior, **not** statistical equivalence, whole-Workbench performance,
renderer cadence or the owner's TITAN RTX experience. The complete prior M4
moving-tower regressions and censored presentation samples remain unresolved
in their original ledgers.

## Outstanding at this recorded checkpoint

Hosted pinned Linux/Windows builds, graphical behavior, complete package provenance,
independent extracted-Windows execution and physical owner acceptance are not
claimed by this native checkpoint. Subsequent results must identify their own
source and actual outcome.
