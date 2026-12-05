---
title: PressureFlow production reconciliation 001 — protected source and prepublication checkpoint
status: Approved design
document-kind: evidence
scope: Owner-authorized PR 920 admission preparation; immutable protected-source transitions, source-backed documentation and prepublication evidence, without a completed merge claim
canonical-for: []
last-reviewed: 2026-12-05
related-documents: [../architecture/pressure-optimization.md, ../reference/configuration-reference.md, ../operations/workbench-water-lab.md, 2026-12-03-pf-renaissance-001.md, 2026-12-04-pf-production-downstream-handover.md]
---

# PressureFlow production reconciliation 001

## Authority and source custody

The owner authorized production admission of PR #920 on 4 December 2026 and
accepted the selected Water feel. Admission remains conditional on protected
source review, source-matched runtime publication and every applicable final-head
gate. This record is a prepublication checkpoint, not a completed merge or fresh
physical owner test. The earlier Draft/HOLD investigation and its adverse results
remain unchanged in [Claude's original audit](2026-12-03-pf-renaissance-001.md).

Authenticated accepted main: `7b991938a2b66e3d82e062873eac654eada02282`, tree
`0b031d490a90845bc3b0fa5c71f26d0eb70d3ec3`. It is the donor's actual merge base;
no accepted-main native conflict exists at this checkpoint. Donor head:
`568159cffe399e75d92832d42d15ff65a6bbbcfe`, tree
`74b2466642aeba425985a94a26490fcfc4cf7b6e`, 36 commits and 45 changed files.
The selected final native implementation is retained.

Authenticated implementation/source-comment checkpoint:
`fac5e44a38f7f2dcef4794e362ba37478fd80e0b`, tree
`81b8a777a133715e6e87c4f5e0c0c6ebd5bb69df`, with donor
`568159cffe399e75d92832d42d15ff65a6bbbcfe` as its sole parent. Its complete
Git tree equals local precursor `cbf128d1181d4129a437743a7d13190da8aa0668`.
Local preparation commits `acb18294b811414f30a00ebf656c256541c72458` and that
precursor only align source comments with current owner authority and the
selected four inertia sweeps, correct the user-facing inertia cap from three
to six, and replace the broad B2 speedup help text with its explicit
approximate-law scope. They change no executable solver law, configuration
value or protected native file.

The initial CLI push could not authenticate, so it advanced no remote branch
and armed no publication request. The authenticated GitHub connector created
the implementation object above with the exact reviewed tree and preserved
donor ancestry. The four transitions bind that actual object; the reviewed
documentation/publication preparation is replayed as its child before a
separate request commit. Local precursor identities in this record describe
actual local preparation or executed evidence, not remote branch ancestry or
transferred final-head qualification. The authenticated implementation source
precedes this transition record and must remain in admitted ancestry.

## Complete protected-source inventory and review

The inventory is derived from current `tools/material_catalogue/compatibility.py`
`SOURCE_ROLES`, not a handwritten subset: four of 27 protected paths differ from
accepted main; none is an `IDENTITY_INPUTS` path. Every admitted before hash equals
accepted-main LF bytes. The immutable catalogue lock, prior transition entries,
material IDs, capability identities and historical hashes are retained.

All four transitions below authenticate bytes at the actual committed source
`fac5e44a38f7f2dcef4794e362ba37478fd80e0b`. Hashes are SHA-256 after CRLF-to-LF
normalization, using the checker's `sha` function. PR/issue reference is #920.

| Protected path | Previously admitted LF SHA-256 | Selected LF SHA-256 |
|---|---|---|
| `native/src/world_quantity.inc` | `4ff7dd56d93d389cb3451dae82619edf0934d2bed5703ce673e1a5d95310d489` | `c1e3666e8c84fdfe13e314a020f97188be86154a6a53134a5fe6833bb20e98d2` |
| `native/src/world.cpp` | `9cdc78a8f14122c68f1d0357d75bf9b40dcb62c9ca563b6f33de2f5a0ddbda10` | `6027f44c6bf9b7ebbbe1df177d0711dbdb5f86128be3e436b10419e3e23e22b5` |
| `native/src/world_pressure.inc` | `70c617cea5556bb6121aba3b09af37ee7774fb6c08719dcf60b7042b72566817` | `86c420d8d8c06c5907a5373792eea6329513baba47be2f1ef7c603489a1208d2` |
| `native/src/world_inertial.inc` | `51fa78b33df7ea5e7e468c670b348ae24a19fd41905e2e78d9e841fa99af1491` | `1f45bca862309f5892ebd3416358fce5b8d7967f9448bf1593e25dacaa65a231` |

Independent native specialist A reviewed the complete native write set and these
four seams; documentation specialist B checked inventory, hashes and ancestry.
The protected changes have the following semantic scope:

- `native/src/world.cpp`: preserves ordinary ownership/kernel reads while adding
  B2 admission/state/dispatch and O2 private inline lookup helpers with public
  wrappers retained. No ordinary material law is substituted.
- `native/src/world_inertial.inc`: equivalent private inline reads replace the
  wrappers; the Inertial law and stored state contract are unchanged.
- `native/src/world_pressure.inc`: O1b execution version 5 and P2a fixed-point
  invalidation narrowing; explicitly opt-in gas/B1/B2 domains; B2 fall/coyote
  physical-state hashing and saving, overpacked retained-apply admission and
  clearing stale fall speed on material changes. The selected landing and
  near-face push corrections in the other native files remain intact.
- `native/src/world_quantity.inc`: applies B2 population and visible/overfill
  shifts through the existing quantity ledger. Ordinary paths remain unchanged.

The transition mechanism requires these source commits to remain reachable.
Final admission must preserve history with a merge commit; squash/rebase would
invalidate that authentication. No lock refresh, checker bypass, acceptance
threshold change or transition-history replacement is introduced.

## Canonical documentation and selected behavior

| Affected claim | Canonical update or unchanged boundary |
|---|---|
| Exact O1/O1b, O2, P2a; B1/B2 and gas approximation; restore limits | `docs/architecture/pressure-optimization.md`; selected six-cell inertia cap and owner-authorized candidate status. |
| Ranges, refusals, construction-only options and independent capacities | `docs/reference/configuration-reference.md`; native B2 defaults remain false/0 and exact gas defaults remain 1/16384/0. |
| Owner controls and explicit launch exception | `docs/operations/workbench-water-lab.md` and root `README.md`; other entry points retain the existing Wave gameplay selection. |
| Candidate, publication custody and downstream route | Documentation index, retrieval index, roadmap and development handover link the scoped contract and this record. |
| Retrieval | Existing corpus paths and all frozen questions/facts stay intact; three separate PF questions cover law, launch/capacity and continuation. |
| Ownership/lifetime, material catalogue, policy wire and Cell ABI | Existing native authority, pool ownership, immutable handoff, stable IDs and format boundaries remain unchanged; no ADR or schema promotion is implied. |
| Build/test/publication | Principal/C own the isolated branch-leased publisher and exact population inventories; final runtime and Ready-head gates remain separate. |
| Historical results | Original audit, rejected experiments and intentional selected-correction costs remain unchanged. |

Fresh explicit `--workbench` construction retains PressureFlow `cached_dormant`,
PF bulk, pour 8, inertia and Ballistic Water with at least 32,768 parcel slots.
Fast PF gas remains off. The ordinary native Ballistic default remains 4,096;
its parcel pool is independent of the unchanged 32,768 terrain-rectangle limit.
The larger O1/O1b derived repair budget is the intended exact execution change,
not activation of an approximate physical law. B2's own Water-kernel reactions,
coherence and flow mixing remain unsupported; B1/Salva are not selected here.

## Reproduced checkout diagnostic

On 4 December, specialist B ran `python tools/ci/check_docs.py` at exact accepted
main `7b991938a2b66e3d82e062873eac654eada02282` in an isolated source checkout.
It reproduced six missing-source messages over Q01/Q04/Q28/Q29/Q30: companion
`SOURCE-PROVENANCE.json`, `docs/WEB_THREADING.md`, `tools/dev.py` (two questions),
`docs/LOCAL_DEVELOPMENT.md` and `validation/browser-results.json`.

The hosted Documentation workflow deliberately checks out companion commit
`6a58311982941b75f46e22109a0829e5acb83c7e` around the nested source checkout.
Extracting those exact companion paths makes accepted main pass: 199 documents,
355 canonical claims, 33 questions, zero errors/warnings. The donor/current
source-comment checkpoint likewise passes with that companion tree. This is an
incomplete local checkout, not a candidate-source defect or waived admission
gate. No expected facts, questions or checker logic were removed or weakened.

## Independent native evidence before publication

Specialist A compiled all current Makefile `TEST_SOURCES` at donor
`568159cffe399e75d92832d42d15ff65a6bbbcfe`, tree
`74b2466642aeba425985a94a26490fcfc4cf7b6e`, with Linux g++ 14.2,
`-O2 -pthread`: **193/193 pass**, with registration count/order independently
verified. Binary SHA-256:
`0d19108586cd58c7afb2e602b7fce42f0efe0a9b06364fd435cff9dcf2c66717`.
The first attempt passed 86 tests before failing because the sparse checkout
omitted `docs/reference/liquid-solver-capability-matrix.json`. Hydrating exact
same-source `docs/reference` and running the unchanged binary completed all
193 tests in 174.65 seconds. Both original failure and successful logs are
preserved; no assertion, timeout or source behavior changed.

A rebuilt `native/bench/pf_renaissance_bench.cpp` used Linux g++ 14.2, C++20,
`-O3 -DNDEBUG -pthread`, and the repository's four native sources. The advanced
owner canvas used six workers, 1,200 ticks, pour 8, inertia on, Ballistic Water
on, capacity 32,768, face release 0, gas 0, verification every ten ticks and
frames every ten ticks. It reproduced the selected reference at its retained
reporting precision:
2.15 surface slits / 38 holes / 2.20 wave metric / 2.1-row drain stalk /
18.9k upper-tank Water. All 120 sampled quantity ledgers closed. Final physical
hash `a3ff370f5d3025c5`, stream `98d61b51103779da`.

Matched one/six-worker controls agree at all 120 hash/quantity checkpoints
through tick 1,200. The gas-on six-worker run also completes 1,200 ticks with
120 closed-ledger checks and no refused launches: final hash
`d133e53b2b793248`, stream `4553b2ce4e945aa7`.

These are fresh local native observations, not a Windows or graphical owner
playtest. Timing under concurrent mission work is not a comparable performance
campaign. The original known cost increases versus the earlier fast-drain law
remain accepted trade-offs. The source-comment cleanup changes no native
executable law; actual publisher-source and final-head hosted results retain
their own identities and cannot be inferred from these donor-native controls.

## Publication and final qualification boundary

Required prepublication commands are `python tools/ci/check_docs.py`,
`python tools/ci/check_m11_consistency.py`,
`python tools/ci/check_repository.py`,
`python tools/docs/retrieval_eval.py --output build/pf-reconciliation-retrieval.json`,
material compatibility/compiler/native-parity checks, applicable provenance and
provider/inventory checks, and `git diff --check`. Executed results are recorded
in the final prepublication checkpoint and PR metadata.

Existing native LFS bytes are stale for #920. No new runtime publication or
mainline merge is claimed by this record. The publisher must freeze this audit
and the original investigation among its exact inputs, verify actual runtime
objects/provenance, and retain its branch lease. Late final-head results should
be recorded in PR metadata without changing frozen build inputs. Ready-head
Documentation/provenance, Native, GDExtension/Godot and every scoped applicable
apparatus remain mandatory; predecessor successes or draft skips do not qualify
new source. See the [downstream register](2026-12-04-pf-production-downstream-handover.md)
for subsequent programmes; their branches and admission authority are unchanged.

## Executed prepublication documentation checkpoint

Specialist B repeated the applicable checks on the clean local combined precursor
`3a08879127b07d99494cf4bf4dd046ce95ea182b` in the nested pinned-companion
layout on Linux/Python 3.12, 4 December 2026, before this evidence addendum.
This evidence-only addendum changes no native implementation or acceptance
predicate. The audit is itself a frozen publisher build input and must be
committed before publication.

| Command or control | Actual result |
|---|---|
| `python tools/ci/check_docs.py` | PASS: 199 documents, 355 canonical claims, 33 frozen questions, 4,712 links and 848 anchors; zero errors/warnings. |
| `python tools/ci/check_m11_consistency.py` | PASS: 18 retained records and 28 audited-source hashes at immutable `05ea45fda7bdd7b0150eb86c4922c202e89e08f4`. No current-runtime acceptance claim. |
| `python tools/material_catalogue/compatibility.py --check` | PASS: all 27 protected sources and 66 retained transitions, including the four #920 entries, authenticated against Git ancestry and committed records. |
| `python tools/material_catalogue/compiler.py --check` | PASS: generated shadow matches authored catalogue; production authority unchanged. |
| `python tools/material_catalogue/check_native_parity.py --output build/pf-material-native-parity-combined.json` | PASS: 132 material slots/131 valid IDs, 56 pair rules, compiled metadata query population and generated mirrors equal the authenticated native oracle. Source/metadata parity only; no World/Godot execution claim. |
| `python tools/ci/check_ci_provider_policy.py` | PASS: active workflows remain GitHub-hosted; no external provider or runner indirection. |
| Frozen retrieval evaluation | PASS execution: 19/33 canonical hits at 1 and 31/33 at 5, MRR 0.7273. Same hit counts as the donor; unchanged frozen fixture/evaluator/corpus manifest. |
| Separate PF retrieval evaluation | PASS execution: 2/3 canonical hits at 1 and 3/3 at 5, MRR 0.8333. Manual source review confirms law/default/capacity/restore qualifiers; this is an additive development set. |
| `git diff --check` | PASS. Original donor audit, compatibility lock, frozen questions and corpus manifest remain byte-identical to the donor. |
| `python tools/ci/check_repository.py` | EXPECTED PREPUBLICATION FAILURE: 32 source-mismatch entries, 16 for each stale Windows/Linux native manifest. Every error requires a real native rebuild. Twenty runtime payloads remain unmaterialized in this source-only local checkout. This gate is not waived and must pass after actual publication/materialization. |

The two retrieval commands used
`--output build/pf-reconciliation-retrieval.json` and
`--queries docs/reference/retrieval-questions-pf-renaissance.json --output build/pf-reconciliation-focused-retrieval.json`.
Their first local output attempt failed because this fresh worktree lacked
`build/`; creating that output directory and repeating the unchanged commands
passed. No query or expected fact was altered to obtain a hit.

For reproduction, A's complete suite build was
`make build/tests CXX=g++ DEBUG_FLAGS='-O2 -pthread'`, followed by `./build/tests`.
The successful full-suite log SHA-256 is
`9d16feabde4a33733399d5e39844a5ac5efc4e8284858372c29b204e49ff3184`; the retained
initial missing-fixture attempt is
`d20a573665cb8bec09d55f69adb839eabac0e1e90add5836127e997b2e3ab3bb`.
The owner-canvas bench binary SHA-256 is
`c6ac12f64ccf1f452848e8891c83f10911185dd7ba3db9857c6ebcd0cd3bf4ec`. Its command
uses `water-silly-adv-canvas variant=b2 inertia=1 ballistic=1 pour=8 bcap=32768
facerel=0 ticks=1200 warmup=0 workers=6 verify=10 ledger=1`, plus `framedir` and
`frameevery=10`; the paired controls change only workers to 1 or add `gas=1`.
These exact checks establish prepublication source readiness. Source-matched
runtimes and the final Ready-head campaign remain outstanding at this checkpoint.

## 4 December sequence 1 publication and bounded apparatus reconciliation

Sequence 1 actually published at
`17795d337ad7de4d34d09a8a2cd7ca908ef02638`, sole parent
`1ea5f570791923786747e4543cee0fff8b6633d4`, publication tree
`05b5cc1aec6f7fed63e73f36d2dd9c42fe4b39e7`.
[Publisher run 47429908791, attempt 1](https://github.com/techrote/cybersand/actions/runs/47429908791)
completed all seven jobs. The independent readback authenticated 116 native
inputs and 1,418 build inputs, the exact two native pointers and two manifests,
and the actual committed LFS bodies:

| Platform | Actual bytes | SHA-256 |
|---|---:|---|
| Linux x86-64 | 5,748,112 | `81eb495389652d8e8807c7fb9ab49b55be5197c2428a0c7fcfd5c52660f8e2a2` |
| Windows x86-64 | 7,020,032 | `cb210e62d75a17d2b156968d31e33021bb7e0d59e63dd325f8be51788b8e83a7` |

The Ready qualification head was
`7b75f73fc37f684d1ee83eb5438cf365579dd9f1`; actual hosted synthetic checkout
`3fc546162edb84498263561ca5e88086556dffde` has accepted main
`7b991938a2b66e3d82e062873eac654eada02282` and that head as its two parents,
with the same publication tree. These are distinct source, publication and
qualification identities; no mainline merge is claimed.

[Documentation run 47433246060, attempt 1](https://github.com/techrote/cybersand/actions/runs/47433246060),
job `145391719556`, completed all 29 steps successfully. Its actual checkout
log independently confirms the synthetic source above and the pinned companion
`6a58311982941b75f46e22109a0829e5acb83c7e`. Readback confirms 20/20 materialized
runtimes, 27 protected sources and 66 transitions, 239/239 material tests
(440.231 seconds), 555 successful unittest cases across 14 populations, and
M11's 18 historical records/28 source hashes. The workflow inventory contains
all 154 tracked workflows. Native catalogue parity retains its metadata-only
scope: 132 slots, 131 valid IDs, 56 pair rules; no World/Godot execution is
claimed by that parity artifact. Frozen retrieval remains 19/33 at 1 and 31/33
at 5 (MRR 0.7273); the existing 165-question challenge set records 127/165 at 1
and 163/165 at 5 (MRR 0.8642). These retrieval hits are not answer correctness.
Git LFS integrity and whitespace pass.

The four authenticated evidence artifacts are workflow inventory `15895766754`,
soliding inventory `15895185651`, material parity `15895807032`, and retrieval
`15894682348`. The decoded job-log SHA-256 is
`77698c426ce2875ce9b105c87cc3a9dc56a2dbe8a522d6ea74cb007d71fe7c92`.
These successes belong to their exact tested source. The following apparatus
corrections make a second publication and fresh final campaign necessary.

### Original failures and corrected owner-launch apparatus

The original donor GDExtension campaign
[47429897126, attempt 1](https://github.com/techrote/cybersand/actions/runs/47429897126)
belongs to donor head `568159cffe399e75d92832d42d15ff65a6bbbcfe`; its actual
synthetic source is `ada791bbdea7b7e5f5db5066393d69731f8660d0`, tree
`74b2466642aeba425985a94a26490fcfc4cf7b6e`. Retained failing jobs
[145383189818](https://github.com/techrote/cybersand/actions/runs/47429897126/job/145383189818)
and [145384301198](https://github.com/techrote/cybersand/actions/runs/47429897126/job/145384301198)
are original failure evidence, not waived or relabeled successes.

`test_persistent_areas_ordinary_launcher.gd` supplies the actual `--workbench`
argument but still required the older Wave launch configuration. This conflicted
with the explicitly accepted owner launch, while the test continued to install
its native World and complete 13 native ticks. The correction now checks the
actual selected PressureFlow `cached_dormant` assignment, PF bulk, pour 8,
inertia, Ballistic Water with exactly 32,768 slots, no Wave overlay and ordinary
exact gas settings. It retains the gameplay-options API's Wave default and all
existing lifecycle, preparation receipt, edit/readback, navigation and control
availability predicates. The ordinary unflagged route remains covered by the
existing `test_workbench_wave.gd` case. No gameplay default or native solver is
changed to satisfy a test.

The two initial apparatus changes are committed at
`a8b22b363e30091327348eb6fd12cd071e51f080`; their exact adverse-population
consumer/fixture follow-up is committed at
`6015e0b68b08dac0fb0eee793f4cc92766f2a5db`, tree
`4aaae06fcec056d5b56e77213efd0b5d2cd1ae7e`. This cumulative four-file checkpoint
changes only the launcher test, `tools/ci/verify_play_life011.py`,
`tools/ci/run_godot_regressions.py`, and
`tools/ci/test_godot_regression_sharding.py`. Specialist A independently reviewed
the committed bytes. The protected native paths and the selected native test
population remain unchanged, so the existing four `fac5e44a...` transition
records remain valid; no additional protected-source transition is introduced.

A's corrected-launcher local diagnostic completes 112 checks with zero failures
and 13 actual native ticks using the published Linux native object above and
pinned Rapier. Its Godot executable was `4.7.2.stable.official.ed1daf0bf`, so this
is diagnostic evidence rather than the required pinned hosted Godot 4.7 gate.
The run-log SHA-256 is
`0abbb8ac43dfc231bb7559512ac1a70be8811082465abf007143144559bd1b56`.
An additional local unflagged-Wave diagnostic was host-killed with exit 137
before test observations; no pass or product failure is inferred from it.
The actual pinned hosted controls remain required after republication.

### LIFE011 independent receipt expectation

The donor Windows shard-3 artifact `15892528423`, archive SHA-256
`01e849846344ba6aff2b64ccd1901dc53c93b7e5a73e7fdbffc287b591a09160`,
retains its original `native_state_extensions` rejection. The independently
reconstructed PressureFlow optimization digest still used the retired repair
budget `4 << 20`, whereas the selected native `PressureOptimizationConfig`
default is `1 << 28`. This is an apparatus expectation mismatch, not a change
to the selected physical law or permission to trust a caller-provided digest.

The corrected reader continues to require exact equality against its own
six-little-endian-u64 reconstruction. It preserves execution version 5,
variant 1/2, index capacity 4,096, gas member capacity `1 << 20`, and gas
invalidation budget `4 << 20`; only the source-backed repair-budget constant
changes to `1 << 28`. The resulting cached and dormant digests match the
retained native build/reset observations:

- Cached: `8c5b8dd9fa36196f5131a2b0657972dc098423003351ddfa04514f24619f6039`.
- Dormant: `5d98cf05119be678333ebadc0d6a0055a511805136f5502f6dd5d80554e3e3d6`.

Re-reading the original Windows trialsbike record now verifies all eight
presets and 591 assertions, including eight constructions/eight resets,
72 completed nonneutral physical samples and the existing owner/generation,
refusal and retirement obligations. All 37 prior adverse controls remain;
the additional stale-repair-budget control raises the exact required population
to 38. Both the runner's consumer and its synthetic test fixture now require
38. A separately substituted the retired digest at cached/dormant build/reset
boundaries: all four substitutions remain strictly rejected for
`native_state_extensions`. These are source-specific record verification and
negative controls, not fresh Windows physical execution.

Further readback of the same original donor campaign classified Windows shard
24, job `145383192995` (`material_lab_workbench_integration`), and Windows
shard 25, job `145383193108` (`material_lab_world`), as the missing
`world.cpp` transition already recorded and validated above. This diagnosis
does not claim that those target-OS cases have passed a fresh campaign.
Linux shard 21, job `145384303698`, retains the same LIFE011 budget mismatch
for jetbarrel. Its actual artifact `15894431621`, archive SHA-256
`93dc1fb3df84aac995366c26ac46228e872cb21949e2d2e1449ce8ba0478af14`,
replays through the corrected strict reader with 591 assertions, eight cohorts
and all 38 adverse controls; the original verifier failure is retained.
No additional native or product correction follows from those three findings.

The helper suite discovers 104 sharding cases: 103 pass and the existing
Windows-only process-observation case is skipped on Linux. All 11 local play
execution tests pass. The platform-specific skip is not a Windows qualification
claim. No thresholds, process-observation obligations, old negative controls,
source identity, native state-extension equality or lifecycle predicates are
weakened.

### Sequence 2 custody boundary

The corrected launcher, changed regression runner and this audit affect the
publisher's exact build-input contract. Sequence 1 remains an authenticated
historical publication for its own source; it cannot qualify the corrected
input set. Its original failures, successful jobs and artifacts remain
available rather than being overwritten by a retry claim. The native solver,
Water selection, ordinary gameplay defaults and four protected transitions
are unchanged by these apparatus corrections.

Request sequence 2 must perform a real rebuild and execution at the new frozen
source, followed by committed LFS/provenance verification and a new Ready-head
qualification event. Identical rebuilt binary hashes, if produced, are valid
only with that new build/execution evidence and updated source-bound manifests.
The full applicable campaign remains mandatory. At this checkpoint sequence 2
and mainline admission are still pending; no sequence 1 success is transferred
to a changed input set.

## Causal sample-idle pause receipt before publication sequence 3

GDExtension run [47441583728](https://github.com/techrote/cybersand/actions/runs/47441583728),
attempt 1, Linux shard 7 job
[145424850377](https://github.com/techrote/cybersand/actions/runs/47441583728/job/145424850377)
failed `test_workbench_sample_idle` at its historical wake-reason assertion.
Artifact `15898442565` preserves the original 41 checks and one failure,
`pause interrupts through ordinary request`. The real requested pause serial was
acknowledged; the subsequent `last_wake` assertion failed. The fixture did not
execute its later no-body/World-retirement/stop phase, so this is incomplete
admission evidence, not an accepted lifecycle result. The principal retained
the original failure and returned the PR to Draft
([status](https://github.com/techrote/cybersand/pull/920#issuecomment-7426949284)).
The original ZIP is 118,776 bytes, SHA-256
`eb9fc47c17e3d9a6c2dfbf55dafe3a270ffe18a89f75f9650a76df272d8458e2`.

The actual checkout was `3891d1ee2d4fcc6e86c27399b5e6c93c047265b0`, tree
`cbbb4296ea0f210373cd77e6e187f3389d67d985`. Final PR head
`c9be78dcd15b8d196ce180e06398891f623d45db` has that same tree. The hosted process used pinned
Godot 4.7 stable, build `5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`, Linux/headless.
The original artifact digest remains in the immutable PR evidence register.

The fixture and worker are byte-identical on accepted main
`7b991938a2b66e3d82e062873eac654eada02282`, donor
`568159cffe399e75d92832d42d15ff65a6bbbcfe`, and the failed candidate:

| Source | SHA-256 on all three revisions |
|---|---|
| `godot/tests/test_workbench_sample_idle.gd` | `08b676ea9010ba84ad4f83ffc1208e446486973643caac0edfd6238f85c9a59b` |
| `godot/scripts/simulation_worker.gd` | `f147a132f331670bfb39dc51a784fd94f18e4b676ec2e216786ea99118c0c5b5` |

Inherited source identity does not exempt a required gate. Source review found
that the worker sets `active` before checking pending owner work, while
`last_wake` and the completed-wait count update only if an actual sleep occurred.
A pause admitted after entry but before the first sleep can therefore be
acknowledged correctly while the previous completed wait's reason remains.
An earlier trace wake or heartbeat can also complete between observing `active`
and posting the pause. Observing `active` does not bind a later historical
`last_wake` to that challenge.
The original artifact does not trace the exact scheduling interleaving; this is
source-established causality, not a newly measured scheduler trace.

The principal selected a fixture-only correction. Authenticated implementation
commit `1d08f66a28785075346d608209d4773392909fa5`, tree `4341b3e42dca373e66362cbb4ef23eb840d8fd17`, exists before this
audit entry. Its exact changed path is
`godot/tests/test_workbench_sample_idle.gd`; production worker and native source
remain unchanged. The pause challenge now requires a fresh request serial, an
exact matching acknowledgement, a newer paused snapshot, and unchanged native
and Rapier ticks. Historical wake information remains an observation. All other
upload/edit/view/trace, paused-paint, resume, no-body evolution, World replacement
and stop/join controls remain strict. The causal pause assertion proves actual
owner command service without extra physical progress; it makes no sub-heartbeat
latency or performance claim. Existing resync `owner_work`, bounded-wait and
heartbeat controls remain unchanged.

Independent review confirms that the correction is confined to this pause
challenge and its recorded observations. The corrected fixture SHA-256 is
`554598e0f9d6ad6894855ce9db82e5fc38a1f9c3a38909ed39a18474a8c0b87b`.
An isolated Linux diagnostic executed all 58 checks with zero failures, including
the later no-body, World-retirement and stop phase. Its pause receipt records
request 1 to 2, exact ACK 2, snapshot serial 426 to 427, paused state true, native
tick 3 to 3, Rapier tick 3 to 3, and idle active true to false.

This local diagnostic used Godot 4.7.2 stable
`ed1daf0bf001b61586d9930840f2f1394092c079`; it does not replace pinned hosted 4.7
qualification. Actual native bytes were SHA-256
`81eb495389652d8e8807c7fb9ab49b55be5197c2428a0c7fcfd5c52660f8e2a2`
(5,748,112 bytes); Rapier was
`566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`
(117,275,416 bytes). The receipt labels its source as
`local-c9be78dc-fixture-554598e0`; this is a local diagnostic label, not a Git
commit. Its fixture bytes independently match the actual committed correction.
The positive receipt SHA-256 is
`b9d7df245f7ed3751d2519819b3d2266dca0d8aa5ee0269215ffb9818569956c`.

A separate real-fixture adverse control replaced only the observed post-service
ACK with prior serial 1 against fresh request 2. The new causal assertion rejected
it with exit 1 and the sole expected failure; production owner state remained
unchanged. This diagnostic mutation is not proposed source. Its receipt SHA-256
is `05e9409a10961c33eb1e0e2d2b11ad3871a7a2984bcd43bd167e969fef1f78e0`.

No unchanged-source rerun was used to bypass the attribution defect. Canonical
release and CI execution policies retain assertion failures and incomplete
readbacks as failures; attempt custody preserves attempts without waiving broken
predicates. No source from another programme was changed, and this correction
changes no PressureFlow law, Water selection, production default or native
physical acceptance threshold.

Scoped prepublication checks on the authenticated correction plus this audit
passed: documentation 199 documents/355 canonical claims/33 frozen questions,
4,712 local links/848 anchors, zero errors or warnings; material compatibility
27 protected paths/66 retained reviewed transitions; historical M11 integrity
18 records/28 hashes. Frozen retrieval remains 19/33 at rank 1, 31/33 within
rank 5, MRR 0.7273; retrieval hits are not answer correctness. The four #920
transitions retain implementation ancestor
`fac5e44a38f7f2dcef4794e362ba37478fd80e0b`. No new protected-source transition
or physical-owner testing is claimed. Whitespace checks passed. The full
repository identity checker also passed with all 20 runtime files materialized;
this does not replace publication equivalence for the changed BUILD_EXACT
inputs described below.

The sample-idle fixture and this audit are `BUILD_EXACT` inputs. Sequence 2
publication remains valid evidence for its immutable build source
`bc9058ec3463dedb2fa211082784ca43b7dbd52e`, not for this later source. The complete
source-sensitive increment must be committed before request sequence 3. Real
rebuilds, target-OS execution, manifests, committed LFS availability and independent
readback remain required even if native payload bytes are unchanged. Final Ready
qualification must execute at the resulting stable source/tree. At this audit
freeze, sequence 3 publication and final qualification are pending; their actual
completion belongs in PR metadata.

## Bounded host-observation fixture alignment before publication sequence 4

Sequence 3 completed a genuine publication: build source
`f88d6ed082ead1ce80aee93b8774e81ee6dc43a9`, publisher
[47446784948](https://github.com/techrote/cybersand/actions/runs/47446784948),
bot `4b5e472ffbd2ff2b42192c65b275e521ebd7d034`, tree
`7a7638b4519b82f2ebcf8787381ab9b882ed1a9a`. Independent readback verified all
116 native/1,418 build inputs, actual committed Linux and Windows payloads,
all 20 materialized runtime objects, and the unchanged 27 protected paths/66
reviewed transitions. Linux remained SHA-256
`81eb495389652d8e8807c7fb9ab49b55be5197c2428a0c7fcfd5c52660f8e2a2`
(5,748,112 bytes); Windows became
`678130942c8f77abe605df22f8bc10fa3deedb212478480bf9d3dee561d16204`
(7,020,032 bytes).

Final head `51c27a4f65020171d0abd4495ea835ff221412a6` and actual synthetic
checkout `73a6d7c46efe2879591dbb5225c28e2a9250e191` share that same tree.
Its original Ready/synchronize Documentation run
[47449060540](https://github.com/techrote/cybersand/actions/runs/47449060540),
attempt 1, job
[145445876509](https://github.com/techrote/cybersand/actions/runs/47449060540/job/145445876509)
passed all 29 steps and 555 unit cases, including 239 material tests. All four
original artifacts were downloaded, their digests verified and their declared
source hashes matched to this exact checkout. The decoded original job log
SHA-256 is `aaa5d05a3f0c3bfc03f1f65f6411e2c9fc6fac599d4ca6c7a7404413a2cccbf6`.
These successes remain bound to source 51c27a4f; they do not qualify the next
changed source. The later Draft-triggered Documentation run is a separate event.

### Observed scope and uncertainty

The long Linux 6 and Windows 16 jobs belonged to the earlier c9be78dc campaign,
[47441583728](https://github.com/techrote/cybersand/actions/runs/47441583728):
jobs `145424850295` and `145422898534`, actual checkout
`3891d1ee2d4fcc6e86c27399b5e6c93c047265b0`, tree
`cbbb4296ea0f210373cd77e6e187f3389d67d985`. Both exact shard plans assign
`test_liquid_host_evidence`. Their active case could not be observed while they
ran; requests for partial logs returned `404 BlobNotFound`. Assignment is not
proof that this case caused either hosted delay. The source-51c27a4f GDExtension
run `47449060727` instantiated no jobs and was cancelled at 23:58:44 UTC after
the principal returned the PR to Draft. It is not an observed host-evidence
fixture failure or successful qualification.

Before the sequence 4 freeze, both earlier jobs completed. Their completed
original logs now prove the exact `test_liquid_host_evidence` stale-capacity and
native-only assertions, missing `native_input_binding` access at line 114, and
registered 3,940-second case watchdog. On each OS import and the other 15 assigned
cases passed; this was the sole failed assigned case. This completed evidence
resolves the earlier active-case uncertainty without rewriting that observation.

| Original evidence | Linux 6 | Windows 16 |
|---|---|---|
| Artifact | `15903270815` | `15903730570` |
| Actual ZIP bytes | 1,295,564 | 434,708 |
| ZIP SHA-256 | `4c491a29017c440ae46f094e6e22f5455bda91616f9c3cc82b8ef1a7eb9eda26` | `201f923a3de23a509f156766fccccd5cd5286a624ee528112f71d231e39c8b00` |
| Failed case log SHA-256 | `07cb55afec067d3a2a0cd4f69433fa58afdff01a2d4524a2bdc0d3214049ff9e` | `753cc29d4445bb780b0b7f40301e53df89a42182d1feb63c3d9c0357a2ecd6ce` |
| Full job log SHA-256 | `c4f3432e0c35450db712d81c7877cc3a0b4613032ae561a9ef8273ef365baa7e` | `eb585dcabefa7b2cccb0995cb3f733b1449a3c3abae151eacdafffb4865cf21d` |

The publication specialist independently downloaded and verified both archives
and all 17 original log hashes per OS. The native specialist separately verified
Linux's complete population. The principal's [status checkpoint](https://github.com/techrote/cybersand/pull/920#issuecomment-7428012089)
retains the correction and qualification disposition.

Source review found two concrete fixture assumptions incompatible with the new
publication family. Its complete manifest declares 1,099 Godot scripts. The
unchanged production helper has `MAX_SCRIPT_INPUTS = 1024` and correctly returns
`capacity_refused` with 1,024 bounded observations, while the old fixture demands
`observed` and all 1,099 entries. Separately, the fixture loads the current Linux
manifest as if it were the historical PUBPRES native-only family. The new
manifest has `build_inputs` and no `native_input_binding`; the mutation loop can
therefore dereference an absent dictionary before `finish()` and `quit()`.

The fixture and production helper bytes are inherited unchanged from accepted
main and donor 568159cf, but the candidate's expanded publication inventory
exposes their incompatibility. No accepted-main runtime failure is inferred.
A bounded 20-second local diagnostic reproduced three stale fixture assertion
failures followed by invalid access to `native_input_binding` at original line
114; its normal finish marker is absent. The original log SHA-256 is
`9ef7952ba180f73fff9ded066231988162652c4f6c2e3ab06dceaba968462458`.
The diagnostic launcher exit status was not retained, so no timeout exit code is
claimed. This local reproduction does not identify the active hosted case.

### Exact bounded correction

Authenticated implementation commit `37e8e79a14db636cfc331443e687dda8c5de1305`, tree
`fb8ebda55a9d56ade37cb10d0e700e7d9cb7b462`, precedes this audit. The change is confined to
`godot/tests/test_liquid_host_evidence.gd` and the added immutable fixture
`godot/tests/fixtures/liquid_host_native_only_manifest.json`. Production helper,
native source, script-observation capacity, mapped-module/executed-script
qualifications and Water behavior are unchanged.

The new JSON exactly preserves accepted-main
`7b991938a2b66e3d82e062873eac654eada02282`'s
`godot/addons/cybersand_native/runtime-provenance.linux.json`: 44,618 bytes,
SHA-256 `d042a3b60ff0b70d37ec27c3456eb499db0b2518738e23cbba2010d28ad2da4e`,
kind `source-matched-pubpres-mainline-draft-runtime`, no `build_inputs`, and
`pubpres-native-identical-input-reuse-v1` binding. It is a historical test input,
not a claim that these prior runtime bytes qualify the candidate.

The corrected fixture requires `capacity_refused` and exactly 1,024 actual
observations when the declared script count exceeds the unchanged bound; every
per-item declared/current-file hash check remains. It pins and validates the
historical native-only JSON before parsing or mutation, so the current runtime
manifest is no longer mistaken for that prior schema. The corrected GDScript
SHA-256 is `18e230e58b280fb57f3ae71bfae7ec2c085a39680839694e0747c8a0d171ed82`.

The complete corrected local fixture exited naturally with 1,084 assertions and
zero failures; parse and process exit codes were both zero. The actual manifest
had 1,099 declared scripts and all 1,024 bounded observations were checked. All
eight native-only adverse mutations and the existing 1,024-positive/1,025-refusal
controls executed. The corrected raw log SHA-256 is
`c8133dd2f7677dd0fb022a6872e2dade31485616b3dab0df6887530f00a62a80`;
the compact diagnostic receipt SHA-256 is
`9547bfbd58fccaefd6e84be52157aa61bd8d0613e48209439f8d5a83cba82feb`.

This diagnostic used Godot 4.7.2 stable `ed1daf0bf` with actual Linux native
SHA-256 `81eb495389652d8e8807c7fb9ab49b55be5197c2428a0c7fcfd5c52660f8e2a2`
and Rapier `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`.
It does not replace pinned hosted 4.7 qualification on the later admitted source.

All eight native-only binding mutations remain required, along with unknown or
malformed input maps, invalid resource paths, the exact 1,024-entry bound and
one-entry overflow, immutable native/host receipts and refusal of fabricated
eligibility. No observation is promoted to mapped-module identity, executed
script identity or full matched host eligibility.

Scoped prepublication checks on the authenticated correction plus this audit
passed: documentation 199 documents/355 canonical claims/33 frozen questions,
zero errors or warnings; compatibility 27 protected paths/66 retained transitions;
historical M11 integrity 18 records/28 source hashes; full repository identity
with all 20 runtime files materialized. Frozen retrieval remains 19/33 at rank 1,
31/33 within rank 5, MRR 0.7273, without question or predicate changes. These
retrieval results are not answer correctness. All four PressureFlow transitions
remain bound to `fac5e44a38f7f2dcef4794e362ba37478fd80e0b`; no new protected
native transition is required for these two fixture paths. Whitespace checks
passed. Runtime identity checks do not substitute for the changed BUILD_EXACT
inventory's required new publication.

The existing publisher automatically includes every tracked file under
`godot/tests/fixtures/`, including this JSON. The expected new inventory is
116 native/1,419 build inputs, with only the corrected fixture, added historical
JSON, this audit and request sequence 4 changing relative to sequence 3. The
principal must verify the actual frozen inventory. A real rebuild/publication
and complete final Ready-head qualification remain required. At this audit
freeze those steps are pending; final results belong in PR metadata, preserving
the immutable sequence 3 evidence and all earlier original failures.
